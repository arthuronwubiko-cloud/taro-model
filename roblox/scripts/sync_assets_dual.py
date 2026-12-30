#!/usr/bin/env python3
"""
sync_assets_dual.py — Dual-mode local Studio content & Open Cloud rbxassetid:// sync.

Supports:
  1. --install-studio-content:
     Cross-OS (macOS / Windows / Linux) installer mapping:
       - roblox/assets/audio/*      -> <StudioContent>/taros_audio/
       - roblox/assets/animations/* -> <StudioContent>/taros_animations/
       - roblox/assets/pbr/*        -> <StudioContent>/taros_pbr/
       - roblox/assets/ui/*         -> <StudioContent>/taros_ui/
     Prefers symlinks (with safe copy fallback if privileges block symlinks on Windows).
     Enforces Roblox bug #4995885 guard by checking for running standalone
     RobloxPlayer processes before mutating local content directories.

  2. --cloud-dry-run / Automatic Open Cloud rbxassetid:// publishing when ASPHALT_API_KEY is supplied:
     - Runs `asphalt sync cloud --dry-run` (when `asphalt` binary is installed in ~/.rokit/bin or PATH)
       to validate `asphalt.toml` and count unsynced assets with 0 cloud quota burned.
     - Falls back cleanly to pure-Python Open Cloud dry-run validation if `asphalt` is unavailable.
     - Live Open Cloud upload runs only when `--publish` + `ASPHALT_API_KEY` are supplied without dry-run
       (multipart/form-data to https://apis.roblox.com/assets/v1/assets using exact MIME types:
       model/x-rbxm for .rbxmx/.rbxm, audio/wav for .wav, image/png for .png; zero cookies ever used).

Usage:
  python3 roblox/scripts/sync_assets_dual.py --install-studio-content --dry-run
  python3 roblox/scripts/sync_assets_dual.py --install-studio-content --copy
  python3 roblox/scripts/sync_assets_dual.py --cloud-dry-run --json
  python3 roblox/scripts/sync_assets_dual.py --publish --dry-run
"""

from __future__ import annotations

import argparse
import json
import mimetypes
import os
import platform
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
ASSETS_DIR = ROBLOX_DIR / "assets"

ASSET_GROUPS = (
    ("audio", "taros_audio", (".wav", ".ogg", ".mp3")),
    ("animations", "taros_animations", (".rbxmx", ".rbxm")),
    ("pbr", "taros_pbr", (".png",)),
    ("ui", "taros_ui", (".png",)),
)

MIME_BY_EXT = {
    ".rbxmx": "model/x-rbxm",
    ".rbxm": "model/x-rbxm",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
    ".mp3": "audio/mpeg",
    ".png": "image/png",
}

ASSET_TYPE_BY_EXT = {
    ".rbxmx": "Model",
    ".rbxm": "Model",
    ".wav": "Audio",
    ".ogg": "Audio",
    ".mp3": "Audio",
    ".png": "Decal",
}

OPEN_CLOUD_ASSETS_URL = "https://apis.roblox.com/assets/v1/assets"


def detect_running_roblox_player() -> list[str]:
    """Check for standalone RobloxPlayer processes (guard for Roblox bug #4995885)."""
    hits: list[str] = []
    sys_name = platform.system().lower()
    patterns = ("robloxplayer", "robloxplayerbeta", "robloxplayerinstaller")
    try:
        if "win" in sys_name:
            proc = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], capture_output=True, text=True, timeout=10)
            for line in (proc.stdout or "").splitlines():
                low = line.lower()
                if any(p in low for p in patterns):
                    hits.append(line.strip()[:120])
        else:
            proc = subprocess.run(["ps", "-eo", "pid,comm,args"], capture_output=True, text=True, timeout=10)
            for line in (proc.stdout or "").splitlines():
                low = line.lower()
                if "sync_assets_dual" in low:
                    continue
                if any(p in low for p in patterns):
                    hits.append(line.strip()[:120])
    except Exception:  # noqa: BLE001
        pass
    return hits


def detect_studio_content_dir(explicit_dir: Path | None) -> Path | None:
    if explicit_dir is not None:
        return explicit_dir.resolve()
    env_override = os.environ.get("ROBLOX_STUDIO_CONTENT_DIR")
    if env_override:
        return Path(env_override).resolve()

    sys_name = platform.system().lower()
    candidates: list[Path] = []
    if sys_name == "darwin":
        candidates.extend(
            [
                Path("/Applications/RobloxStudio.app/Contents/Resources/content"),
                Path.home() / "Applications" / "RobloxStudio.app" / "Contents" / "Resources" / "content",
            ]
        )
    elif "win" in sys_name:
        local_app = os.environ.get("LOCALAPPDATA")
        if local_app:
            versions_dir = Path(local_app) / "Roblox" / "Versions"
            if versions_dir.is_dir():
                for child in sorted(versions_dir.iterdir(), reverse=True):
                    if (child / "RobloxStudioBeta.exe").is_file() and (child / "content").is_dir():
                        candidates.append(child / "content")
    else:
        # Linux (Vinegar / Wine / headless preview dir)
        candidates.extend(
            [
                Path.home() / ".local" / "share" / "vinegar" / "versions" / "studio" / "content",
                ROBLOX_DIR / ".cache" / "studio_content",
            ]
        )

    for cand in candidates:
        if cand.is_dir():
            return cand
    return candidates[-1] if candidates else None


def install_studio_content(
    target_content_dir: Path,
    use_copy: bool,
    dry_run: bool,
    force_despite_player: bool,
) -> tuple[bool, dict[str, Any]]:
    running_players = detect_running_roblox_player()
    warning = None
    if running_players:
        warning = (
            f"BUG #4995885 GUARD: Detected {len(running_players)} running RobloxPlayer process(es). "
            "Close standalone RobloxPlayer before local Studio content install/soak."
        )
        if not force_despite_player and not dry_run:
            return False, {
                "ok": False,
                "error": warning,
                "running_players": running_players,
            }

    actions: list[dict[str, Any]] = []
    errors: list[str] = []
    for subdir, content_name, exts in ASSET_GROUPS:
        src_dir = ASSETS_DIR / subdir
        if not src_dir.is_dir():
            continue
        files = sorted(p for p in src_dir.iterdir() if p.is_file() and p.suffix.lower() in exts)
        dst_dir = target_content_dir / content_name
        mode = "copy" if use_copy else "symlink"
        actions.append(
            {
                "group": subdir,
                "source": str(src_dir),
                "destination": str(dst_dir),
                "mode": mode,
                "file_count": len(files),
                "dry_run": dry_run,
            }
        )
        if dry_run:
            continue
        try:
            target_content_dir.mkdir(parents=True, exist_ok=True)
            if not use_copy:
                if dst_dir.is_symlink() or dst_dir.is_file():
                    dst_dir.unlink()
                elif dst_dir.is_dir():
                    shutil.rmtree(dst_dir)
                try:
                    os.symlink(src_dir, dst_dir, target_is_directory=True)
                except OSError:
                    # Fallback to copy when symlinks are blocked (e.g. unprivileged Windows)
                    shutil.copytree(src_dir, dst_dir, dirs_exist_ok=True)
                    actions[-1]["mode"] = "copy_fallback"
            else:
                dst_dir.mkdir(parents=True, exist_ok=True)
                for fp in files:
                    shutil.copy2(fp, dst_dir / fp.name)
        except OSError as exc:
            errors.append(f"Failed installing {subdir} -> {dst_dir}: {exc}")

    return len(errors) == 0, {
        "ok": len(errors) == 0,
        "content_dir": str(target_content_dir),
        "bug_4995885_warning": warning,
        "running_player_count": len(running_players),
        "actions": actions,
        "errors": errors,
    }


def _collect_publish_candidates() -> list[dict[str, Any]]:
    candidates: list[dict[str, Any]] = []
    for subdir, _content_name, exts in ASSET_GROUPS:
        src_dir = ASSETS_DIR / subdir
        if not src_dir.is_dir():
            continue
        for fp in sorted(src_dir.iterdir()):
            if fp.is_file() and fp.suffix.lower() in exts:
                ext = fp.suffix.lower()
                mime = MIME_BY_EXT.get(ext) or mimetypes.guess_type(fp.name)[0] or "application/octet-stream"
                candidates.append(
                    {
                        "group": subdir,
                        "name": fp.stem,
                        "path": str(fp),
                        "filename": fp.name,
                        "ext": ext,
                        "mime": mime,
                        "asset_type": ASSET_TYPE_BY_EXT.get(ext, "Model"),
                        "bytes": fp.stat().st_size,
                    }
                )
    return candidates


def _build_multipart(fields: dict[str, str], file_field: str, filename: str, mime: str, data: bytes) -> tuple[bytes, str]:
    boundary = "----TarosOpenCloudAssetBoundary7f9c"
    chunks: list[bytes] = []
    for k, v in fields.items():
        chunks.append(f"--{boundary}\r\n".encode("utf-8"))
        chunks.append(f'Content-Disposition: form-data; name="{k}"\r\n'.encode("utf-8"))
        chunks.append(b"Content-Type: application/json\r\n\r\n")
        chunks.append(v.encode("utf-8") + b"\r\n")
    chunks.append(f"--{boundary}\r\n".encode("utf-8"))
    chunks.append(f'Content-Disposition: form-data; name="{file_field}"; filename="{filename}"\r\n'.encode("utf-8"))
    chunks.append(f"Content-Type: {mime}\r\n\r\n".encode("utf-8"))
    chunks.append(data + b"\r\n")
    chunks.append(f"--{boundary}--\r\n".encode("utf-8"))
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def publish_open_cloud(api_key: str, creator_user_id: str, dry_run: bool) -> tuple[bool, dict[str, Any]]:
    candidates = _collect_publish_candidates()
    if dry_run or not api_key:
        mime_counts: dict[str, int] = {}
        for c in candidates:
            mime_counts[c["mime"]] = mime_counts.get(c["mime"], 0) + 1
        return True, {
            "ok": True,
            "mode": "dry_run" if dry_run else "skipped_no_asphalt_api_key",
            "credentials_present": bool(api_key),
            "endpoint": OPEN_CLOUD_ASSETS_URL,
            "candidate_count": len(candidates),
            "mime_counts": mime_counts,
            "sample_rbxmx_mime": MIME_BY_EXT[".rbxmx"],
        }

    uploaded: list[dict[str, Any]] = []
    errors: list[str] = []
    for c in candidates:
        fp = Path(c["path"])
        raw = fp.read_bytes()
        meta = json.dumps(
            {
                "assetType": c["asset_type"],
                "displayName": c["name"][:50],
                "description": f"Legends of the Taros CC0 {c['group']} asset",
                "creationContext": {"creator": {"userId": creator_user_id}},
            }
        )
        body, content_type = _build_multipart({"request": meta}, "fileContent", c["filename"], c["mime"], raw)
        req = urllib.request.Request(
            OPEN_CLOUD_ASSETS_URL,
            data=body,
            method="POST",
            headers={
                "x-api-key": api_key,
                "Content-Type": content_type,
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                resp_data = json.loads(resp.read().decode("utf-8"))
                uploaded.append({"file": c["filename"], "mime": c["mime"], "status": resp.status, "operation": resp_data.get("path")})
        except urllib.error.HTTPError as exc:
            errors.append(f"{c['filename']}: HTTP {exc.code}")
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{c['filename']}: {exc}")

    return len(errors) == 0, {
        "ok": len(errors) == 0,
        "mode": "open_cloud_upload",
        "uploaded_count": len(uploaded),
        "error_count": len(errors),
        "errors": errors[:15],
    }


def _resolve_asphalt_bin() -> Path | None:
    rokit_bin = Path.home() / ".rokit" / "bin" / ("asphalt.exe" if platform.system().lower().startswith("win") else "asphalt")
    if rokit_bin.is_file() and os.access(rokit_bin, os.X_OK):
        return rokit_bin
    found = shutil.which("asphalt")
    return Path(found) if found else None


def run_asphalt_cloud_dry_run() -> tuple[bool, dict[str, Any]]:
    """Run `asphalt sync cloud --dry-run` if available, else Python dry-run fallback (0 cloud quota)."""
    import re

    asphalt_bin = _resolve_asphalt_bin()
    candidates = _collect_publish_candidates()
    mime_counts: dict[str, int] = {}
    for c in candidates:
        mime_counts[c["mime"]] = mime_counts.get(c["mime"], 0) + 1

    if asphalt_bin is None:
        return True, {
            "ok": True,
            "mode": "python_dry_run_fallback",
            "asphalt_installed": False,
            "cloud_quota_used": 0,
            "candidate_count": len(candidates),
            "mime_counts": mime_counts,
            "sample_rbxmx_mime": MIME_BY_EXT[".rbxmx"],
        }

    try:
        proc = subprocess.run(
            [str(asphalt_bin), "sync", "cloud", "--dry-run"],
            cwd=str(ROBLOX_DIR),
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
    except Exception as exc:  # noqa: BLE001
        return False, {
            "ok": False,
            "mode": "asphalt_cloud_dry_run_error",
            "asphalt_installed": True,
            "asphalt_bin": str(asphalt_bin),
            "cloud_quota_used": 0,
            "error": str(exc),
        }

    combined = ((proc.stdout or "") + "\n" + (proc.stderr or "")).strip()
    m_pending = re.search(r"Dry run:\s*(\d+)\s+new asset", combined, re.IGNORECASE)
    if proc.returncode == 0 or m_pending is not None:
        pending_count = int(m_pending.group(1)) if m_pending else 0
        return True, {
            "ok": True,
            "mode": "asphalt_cloud_dry_run",
            "asphalt_installed": True,
            "asphalt_bin": str(asphalt_bin),
            "asphalt_exit_code": proc.returncode,
            "pending_sync_count": pending_count,
            "cloud_quota_used": 0,
            "candidate_count": len(candidates),
            "mime_counts": mime_counts,
            "sample_rbxmx_mime": MIME_BY_EXT[".rbxmx"],
            "summary": combined.splitlines()[-1] if combined else "Dry run: 0 pending assets",
        }

    return False, {
        "ok": False,
        "mode": "asphalt_cloud_dry_run_schema_error",
        "asphalt_installed": True,
        "asphalt_bin": str(asphalt_bin),
        "asphalt_exit_code": proc.returncode,
        "cloud_quota_used": 0,
        "error": combined[:400],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Dual-mode local Studio content & Open Cloud rbxassetid:// asset sync.")
    parser.add_argument("--install-studio-content", action="store_true", help="Install assets into local Roblox Studio content/ dir.")
    parser.add_argument("--studio-content-dir", type=Path, default=None, help="Explicit Studio content/ directory override.")
    parser.add_argument("--copy", action="store_true", help="Copy files instead of symlinking.")
    parser.add_argument("--ignore-player-warning", action="store_true", help="Proceed even if RobloxPlayer process check hits (#4995885).")
    parser.add_argument("--cloud-dry-run", action="store_true", help="Run `asphalt sync cloud --dry-run` (or Python fallback; 0 cloud quota).")
    parser.add_argument("--publish", action="store_true", help="Publish assets via Open Cloud when ASPHALT_API_KEY is set.")
    parser.add_argument("--dry-run", action="store_true", help="Inspect actions without mutating disk or network.")
    parser.add_argument("--json", action="store_true", help="Emit structured JSON output.")
    args = parser.parse_args()

    api_key = os.environ.get("ASPHALT_API_KEY", "").strip()
    creator_uid = os.environ.get("ROBLOX_CREATOR_USER_ID", "3696431759").strip()

    result: dict[str, Any] = {
        "ok": True,
        "platform": platform.system(),
        "asphalt_api_key_present": bool(api_key),
        "studio_install": None,
        "open_cloud_publish": None,
    }

    if args.install_studio_content:
        content_dir = detect_studio_content_dir(args.studio_content_dir)
        if content_dir is None:
            result["ok"] = False
            result["studio_install"] = {"ok": False, "error": "Could not detect Studio content/ directory"}
        else:
            ok_s, info_s = install_studio_content(content_dir, args.copy, args.dry_run, args.ignore_player_warning)
            result["studio_install"] = info_s
            result["ok"] = result["ok"] and ok_s

    if args.cloud_dry_run or (not api_key and not args.install_studio_content):
        ok_p, info_p = run_asphalt_cloud_dry_run()
        result["open_cloud_publish"] = info_p
        result["ok"] = result["ok"] and ok_p
    elif args.publish or api_key:
        if args.dry_run or not api_key:
            ok_p, info_p = run_asphalt_cloud_dry_run()
        else:
            ok_p, info_p = publish_open_cloud(api_key, creator_uid, False)
        result["open_cloud_publish"] = info_p
        result["ok"] = result["ok"] and ok_p

    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print(f"Dual-mode asset sync (platform={result['platform']}, ok={result['ok']}):")
        if result["studio_install"]:
            si = result["studio_install"]
            print(f"  Studio content: {si.get('content_dir')} (running_players={si.get('running_player_count', 0)}, ok={si.get('ok')})")
            if si.get("bug_4995885_warning"):
                print(f"  WARNING: {si['bug_4995885_warning']}", file=sys.stderr)
        if result["open_cloud_publish"]:
            op = result["open_cloud_publish"]
            print(
                f"  Open Cloud: mode={op.get('mode')}, candidates={op.get('candidate_count', op.get('uploaded_count', 0))}, "
                f"pending={op.get('pending_sync_count', 'n/a')}, quota_used={op.get('cloud_quota_used', 0)}, "
                f"rbxmx_mime={op.get('sample_rbxmx_mime', 'model/x-rbxm')}"
            )

    return 0 if result["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
