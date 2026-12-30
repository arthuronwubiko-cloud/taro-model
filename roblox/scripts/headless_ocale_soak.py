#!/usr/bin/env python3
"""
headless_ocale_soak.py — Open Cloud v2 Luau Execution (OCALE) staging soak runner.

Pure Python 3.10+ stdlib with optional delegation to `rbxoc` / `rocale-cli`.
- Bounded `.env` lookup stopping strictly at the git repository root.
- Never prints or echoes API keys / secret values.
- Enforces 300s task timeout and <= 4 MB script payload guard.
- Refuses live Sea 1/2/3 publish targets unless BOTH --publish-live and --yes are supplied.
- Exits 2 with {"status": "skipped_no_credentials", ...} when unconfigured (non-dry-run).
- --dry-run exits 0 emitting the exact Open Cloud v2 request contract.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
DEFAULT_SCRIPT = ROBLOX_DIR / "tests" / "headless_datastore_fault_sim.luau"

OPEN_CLOUD_BASE = "https://apis.roblox.com/cloud/v2"
TASK_TIMEOUT_SEC = 300
MAX_SCRIPT_BYTES = 4 * 1024 * 1024  # 4 MB hard Open Cloud guard

LIVE_SEA_TARGETS = {"sea1", "sea2", "sea3", "live", "prod", "production"}


def _find_git_root(start: Path) -> Path:
    cur = start.resolve()
    while True:
        if (cur / ".git").exists():
            return cur
        if cur.parent == cur:
            return start.resolve()
        cur = cur.parent


def _parse_dotenv_file(path: Path) -> dict[str, str]:
    parsed: dict[str, str] = {}
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return parsed
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip().strip('"').strip("'")
        if key and key.replace("_", "").isalnum():
            parsed[key] = val
    return parsed


def _load_bounded_env(start_dir: Path) -> tuple[dict[str, str], list[str]]:
    """Load `.env` from start_dir upward, stopping strictly at git root. Never leaks above repo."""
    git_root = _find_git_root(start_dir)
    merged: dict[str, str] = {}
    scanned_files: list[str] = []

    dirs_to_check: list[Path] = []
    cur = start_dir.resolve()
    while True:
        dirs_to_check.append(cur)
        if cur == git_root or cur.parent == cur:
            break
        cur = cur.parent

    # Lowest precedence (git root) -> highest precedence (start_dir), os.environ always wins.
    for directory in reversed(dirs_to_check):
        env_file = directory / ".env"
        if env_file.is_file():
            merged.update(_parse_dotenv_file(env_file))
            try:
                scanned_files.append(str(env_file.relative_to(git_root)))
            except ValueError:
                scanned_files.append(env_file.name)

    for key, val in os.environ.items():
        merged[key] = val

    return merged, scanned_files


def _resolve_cli(name: str) -> Path | None:
    rokit_cand = Path.home() / ".rokit" / "bin" / name
    if rokit_cand.is_file() and os.access(rokit_cand, os.X_OK):
        return rokit_cand
    found = shutil.which(name)
    return Path(found) if found else None


def _emit(payload: dict[str, Any], exit_code: int) -> int:
    sys.stdout.write(json.dumps(payload, indent=2) + "\n")
    return exit_code


def _build_contract(universe_id: str, place_id: str, script_path: Path, script_bytes: int, api_key_env: str) -> dict[str, Any]:
    endpoint = f"{OPEN_CLOUD_BASE}/universes/{universe_id}/places/{place_id}/luau-execution-session-tasks"
    return {
        "method": "POST",
        "url": endpoint,
        "headers": {
            "x-api-key": f"<REDACTED:{api_key_env}>",
            "Content-Type": "application/json",
        },
        "body": {
            "script": f"<contents of {script_path.name} ({script_bytes} bytes)>",
            "timeout": f"{TASK_TIMEOUT_SEC}s",
        },
        "timeout_sec": TASK_TIMEOUT_SEC,
        "max_script_bytes": MAX_SCRIPT_BYTES,
        "script_bytes": script_bytes,
    }


def _submit_open_cloud(universe_id: str, place_id: str, api_key: str, script_text: str) -> tuple[bool, dict[str, Any]]:
    endpoint = f"{OPEN_CLOUD_BASE}/universes/{universe_id}/places/{place_id}/luau-execution-session-tasks"
    payload = json.dumps({"script": script_text, "timeout": f"{TASK_TIMEOUT_SEC}s"}).encode("utf-8")
    req = urllib.request.Request(
        endpoint,
        data=payload,
        method="POST",
        headers={
            "x-api-key": api_key,
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=TASK_TIMEOUT_SEC) as resp:
            body = json.loads(resp.read().decode("utf-8"))
            task_path = body.get("path")
            return True, {"http_status": resp.status, "task_path": task_path, "state": body.get("state")}
    except urllib.error.HTTPError as exc:
        err_body = exc.read().decode("utf-8", errors="replace")[:500]
        return False, {"http_status": exc.code, "error": err_body}
    except Exception as exc:  # noqa: BLE001
        return False, {"error": str(exc)}


def _escape_ascii_logs(val: Any, max_len: int = 1500) -> str:
    """Force ASCII-only output with hex escapes for control/non-ASCII bytes (OCALE safety)."""
    text = str(val or "")
    out: list[str] = []
    for ch in text:
        code = ord(ch)
        if ch in ("\n", "\r", "\t") or 32 <= code <= 126:
            out.append(ch)
        elif code <= 0xFF:
            out.append(f"\\x{code:02x}")
        else:
            out.append(f"\\u{code:04x}")
    joined = "".join(out)
    return joined[-max_len:] if len(joined) > max_len else joined


def _poll_open_cloud_task(task_path: str, api_key: str, max_wait_sec: int = TASK_TIMEOUT_SEC) -> tuple[bool, dict[str, Any]]:
    poll_url = f"{OPEN_CLOUD_BASE}/{task_path.lstrip('/')}"
    deadline = time.monotonic() + max_wait_sec
    last_state = "UNKNOWN"
    while time.monotonic() < deadline:
        req = urllib.request.Request(poll_url, method="GET", headers={"x-api-key": api_key})
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = json.loads(resp.read().decode("utf-8"))
        except Exception as exc:  # noqa: BLE001
            return False, {"error": f"poll_failed: {_escape_ascii_logs(exc, 500)}", "last_state": last_state}

        state = str(data.get("state", "UNKNOWN"))
        last_state = state
        if state == "COMPLETE":
            out_raw = data.get("output")
            return True, {"state": state, "output_ascii": _escape_ascii_logs(json.dumps(out_raw) if out_raw is not None else "", 4000)}
        if state in {"FAILED", "CANCELLED"}:
            return False, {"state": state, "error": _escape_ascii_logs(data.get("error"), 1500)}
        time.sleep(3.0)

    return False, {"state": last_state, "error": f"Timed out waiting after {max_wait_sec}s"}


def main() -> int:
    parser = argparse.ArgumentParser(description="Headless OCALE staging soak runner (Open Cloud v2).")
    parser.add_argument("--dry-run", action="store_true", help="Emit Open Cloud v2 request contract without sending.")
    parser.add_argument("--target", default="staging", help="Target place alias (default: staging).")
    parser.add_argument("--script", type=Path, default=DEFAULT_SCRIPT, help="Luau script to execute in OCALE.")
    parser.add_argument("--publish-live", action="store_true", help="Explicit opt-in flag required for Sea 1/2/3.")
    parser.add_argument("--yes", action="store_true", help="Confirmation flag paired with --publish-live.")
    args = parser.parse_args()

    target = str(args.target).strip().lower()
    env_map, scanned_env_files = _load_bounded_env(ROBLOX_DIR)

    api_key = env_map.get("RBXOC_API_KEY", "").strip()
    api_key_env = "RBXOC_API_KEY"
    if not api_key:
        fallback_key = env_map.get("ROBLOX_API_KEY", "").strip()
        if fallback_key:
            api_key = fallback_key
            api_key_env = "ROBLOX_API_KEY"

    universe_id = env_map.get("STAGING_UNIVERSE_ID", "").strip()
    place_id = env_map.get("STAGING_PLACE_ID", "").strip()

    live_place_ids = {
        env_map.get(k, "").strip()
        for k in ("SEA1_PLACE_ID", "SEA2_PLACE_ID", "SEA3_PLACE_ID")
        if env_map.get(k, "").strip()
    }
    targets_live = target in LIVE_SEA_TARGETS or (bool(place_id) and place_id in live_place_ids)

    if (targets_live or args.publish_live) and not (args.publish_live and args.yes):
        return _emit(
            {
                "status": "refused_live_guard",
                "target": target,
                "reason": "Refusing live Sea 1/2/3 target without both --publish-live and --yes flags.",
            },
            3,
        )

    script_path = args.script.resolve()
    if not script_path.is_file():
        return _emit(
            {
                "status": "error",
                "reason": f"Script file not found: {script_path}",
            },
            1,
        )

    script_raw = script_path.read_bytes()
    script_bytes = len(script_raw)
    if script_bytes > MAX_SCRIPT_BYTES:
        return _emit(
            {
                "status": "error",
                "reason": f"Script payload exceeds 4 MB Open Cloud limit ({script_bytes} > {MAX_SCRIPT_BYTES}).",
                "script_bytes": script_bytes,
                "max_script_bytes": MAX_SCRIPT_BYTES,
            },
            1,
        )

    missing: list[str] = []
    if not api_key:
        missing.append("RBXOC_API_KEY (or ROBLOX_API_KEY)")
    if not universe_id:
        missing.append("STAGING_UNIVERSE_ID")
    if not place_id:
        missing.append("STAGING_PLACE_ID")

    rbxoc_bin = _resolve_cli("rbxoc")
    rocale_bin = _resolve_cli("rocale-cli")

    if args.dry_run:
        u_display = universe_id if universe_id else "{universe_id}"
        p_display = place_id if place_id else "{place_id}"
        return _emit(
            {
                "status": "dry_run",
                "target": target,
                "credentials_configured": len(missing) == 0,
                "missing": missing,
                "env_files_scanned": scanned_env_files,
                "delegated_cli": str(rbxoc_bin or rocale_bin) if (rbxoc_bin or rocale_bin) else None,
                "request": _build_contract(u_display, p_display, script_path, script_bytes, api_key_env),
            },
            0,
        )

    if missing:
        return _emit(
            {
                "status": "skipped_no_credentials",
                "target": target,
                "missing": missing,
                "env_files_scanned": scanned_env_files,
                "timeout_sec": TASK_TIMEOUT_SEC,
                "max_script_bytes": MAX_SCRIPT_BYTES,
            },
            2,
        )

    # Optional delegation to installed rocale-cli (rbxoc@0.8.0 has no `run` subcommand; fall through to pure-Python REST v2)
    cli = rocale_bin
    if cli is not None:
        child_env = os.environ.copy()
        child_env["RBXOC_API_KEY"] = api_key
        child_env["ROBLOX_API_KEY"] = api_key
        child_env["STAGING_UNIVERSE_ID"] = universe_id
        child_env["STAGING_PLACE_ID"] = place_id
        proc = subprocess.run(
            [str(cli), "run", "--universe-id", universe_id, "--place-id", place_id, "--timeout", str(TASK_TIMEOUT_SEC), str(script_path)],
            cwd=str(ROBLOX_DIR),
            env=child_env,
            capture_output=True,
            text=True,
            timeout=TASK_TIMEOUT_SEC + 30,
        )
        return _emit(
            {
                "status": "passed" if proc.returncode == 0 else "failed",
                "executor": str(cli),
                "target": target,
                "returncode": proc.returncode,
                "stdout_tail": (proc.stdout or "").strip()[-1500:],
                "stderr_tail": (proc.stderr or "").strip()[-1500:],
            },
            0 if proc.returncode == 0 else 1,
        )

    # Direct Open Cloud v2 HTTPS submission + polling fallback
    ok_sub, sub_info = _submit_open_cloud(universe_id, place_id, api_key, script_raw.decode("utf-8"))
    if not ok_sub:
        return _emit(
            {
                "status": "failed",
                "executor": "open_cloud_v2_stdlib",
                "target": target,
                "stage": "submit",
                "detail": sub_info,
            },
            1,
        )

    task_path = sub_info.get("task_path")
    if not isinstance(task_path, str) or not task_path:
        return _emit(
            {
                "status": "failed",
                "executor": "open_cloud_v2_stdlib",
                "target": target,
                "stage": "submit",
                "detail": {"error": "missing task path in response", "raw": sub_info},
            },
            1,
        )

    ok_poll, poll_info = _poll_open_cloud_task(task_path, api_key, max_wait_sec=TASK_TIMEOUT_SEC)
    return _emit(
        {
            "status": "passed" if ok_poll else "failed",
            "executor": "open_cloud_v2_stdlib",
            "target": target,
            "stage": "poll",
            "task_path": task_path,
            "detail": poll_info,
        },
        0 if ok_poll else 1,
    )


if __name__ == "__main__":
    sys.exit(main())
