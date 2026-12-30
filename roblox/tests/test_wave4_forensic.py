#!/usr/bin/env python3
"""
test_wave4_forensic.py — Wave 4 Forensic Hardening, CC0 Assets, Toolchain & 14-Check Soak Suite.

Verifies:
  1. Rokit toolchain manifests (rokit.toml, asphalt.toml, selene.toml), core Linux x86_64
     binaries (~/.rokit/bin or PATH), and globalTypes.d.luau presence.
  2. CC0 asset integrity: 8 WAV sprite sheets (64 cues w/ PlaybackRegion),
     49 .rbxmx CubicV2 clips (28 combat/nav + 21 Beast morphs, markers strictly before final KF),
     5 512x512 OpenGL (+Y) PBR trim-sheet PNGs (albedo 35..217, binary metalness 0/255, R >= 0.36).
  3. GeneratedAssets/{init,audio,animations,pbr}.luau --!strict compilation.
  4. sync_assets_dual.py --install-studio-content --dry-run & headless_ocale_soak.py --dry-run.
  5. Split 14-check StudioSoakRunner (< 850 LOC) + StudioSoakVisualChecks (< 550 LOC)
     + StudioSoakHUD (TargetSeaId 1/2/3 switcher).
  6. Repo-wide static invariants across roblox/src/ and roblox/dev_tools/:
     100% --!strict, 0 Enum.Material.Neon, 0 legacy Instance.new("Sound"),
     0 InvokeClient, 0 non-guardrail branching-node terms in .luau/.py/.md.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import struct
import subprocess
import sys
import wave
import xml.etree.ElementTree as ET
import zlib
from pathlib import Path
from typing import Any

try:
    import tomllib  # type: ignore[import-not-found]
except ImportError:
    class _TomlDecodeError(ValueError):
        pass

    def _strip_toml_comment(line: str) -> str:
        in_str: str | None = None
        escaped = False
        for i, ch in enumerate(line):
            if escaped:
                escaped = False
                continue
            if ch == "\\" and in_str == '"':
                escaped = True
                continue
            if ch in ('"', "'"):
                if in_str == ch:
                    in_str = None
                elif in_str is None:
                    in_str = ch
                continue
            if ch == "#" and in_str is None:
                return line[:i]
        return line

    def _split_toml_top(text: str, sep: str) -> list[str]:
        parts: list[str] = []
        buf: list[str] = []
        in_str: str | None = None
        escaped = False
        depth = 0
        for ch in text:
            if escaped:
                buf.append(ch)
                escaped = False
                continue
            if ch == "\\" and in_str == '"':
                buf.append(ch)
                escaped = True
                continue
            if ch in ('"', "'"):
                if in_str == ch:
                    in_str = None
                elif in_str is None:
                    in_str = ch
                buf.append(ch)
                continue
            if in_str is None:
                if ch in "[{":
                    depth += 1
                elif ch in "]}":
                    depth -= 1
                elif ch == sep and depth == 0:
                    parts.append("".join(buf))
                    buf = []
                    continue
            buf.append(ch)
        if depth != 0 or in_str is not None:
            raise _TomlDecodeError(f"Unbalanced delimiter in TOML value: {text!r}")
        parts.append("".join(buf))
        return parts

    def _parse_toml_val(raw: str) -> Any:
        val = raw.strip()
        if not val:
            raise _TomlDecodeError("Empty TOML value")
        if val[0] == '"' and val[-1] == '"' and len(val) >= 2:
            return json.loads(val)
        if val[0] == "'" and val[-1] == "'" and len(val) >= 2:
            return val[1:-1]
        if val == "true":
            return True
        if val == "false":
            return False
        if val.startswith("[") and val.endswith("]"):
            inner = val[1:-1].strip()
            if not inner:
                return []
            return [_parse_toml_val(item) for item in _split_toml_top(inner, ",") if item.strip()]
        if val.startswith("{") and val.endswith("}"):
            inner = val[1:-1].strip()
            tbl: dict[str, Any] = {}
            if not inner:
                return tbl
            for entry in _split_toml_top(inner, ","):
                if not entry.strip():
                    continue
                if "=" not in entry:
                    raise _TomlDecodeError(f"Invalid inline table entry: {entry!r}")
                k, v = entry.split("=", 1)
                tbl[k.strip().strip('"').strip("'")] = _parse_toml_val(v)
            return tbl
        try:
            return int(val.replace("_", ""))
        except ValueError:
            pass
        try:
            return float(val.replace("_", ""))
        except ValueError as exc:
            raise _TomlDecodeError(f"Unsupported TOML value: {val!r}") from exc

    def _toml_load(fh: Any) -> dict[str, Any]:
        raw_text = fh.read()
        if isinstance(raw_text, bytes):
            raw_text = raw_text.decode("utf-8")
        root: dict[str, Any] = {}
        cur = root
        lines = raw_text.splitlines()
        i = 0
        while i < len(lines):
            line = _strip_toml_comment(lines[i]).strip()
            i += 1
            if not line:
                continue
            if line.startswith("[") and line.endswith("]"):
                sec_name = line[1:-1].strip()
                if not sec_name:
                    raise _TomlDecodeError("Empty TOML section header")
                target = root
                for part in sec_name.split("."):
                    key = part.strip().strip('"').strip("'")
                    nxt = target.setdefault(key, {})
                    if not isinstance(nxt, dict):
                        raise _TomlDecodeError(f"Section conflict at {sec_name!r}")
                    target = nxt
                cur = target
                continue
            if "=" not in line:
                raise _TomlDecodeError(f"Invalid TOML line: {line!r}")
            k_raw, v_raw = line.split("=", 1)
            key = k_raw.strip().strip('"').strip("'")
            val_buf = v_raw.strip()
            # Handle multiline [...] or {...}
            while (val_buf.count("[") > val_buf.count("]") or val_buf.count("{") > val_buf.count("}")) and i < len(lines):
                val_buf += " " + _strip_toml_comment(lines[i]).strip()
                i += 1
            cur[key] = _parse_toml_val(val_buf)
        return root

    class _TomllibFallback:
        TOMLDecodeError = _TomlDecodeError
        load = staticmethod(_toml_load)

    tomllib = _TomllibFallback()  # type: ignore[assignment]

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = TESTS_DIR.parent
REPO_ROOT = ROBLOX_DIR.parent
SRC_DIR = ROBLOX_DIR / "src"
DEV_DIR = ROBLOX_DIR / "dev_tools"

PASSED = 0
FAILED = 0
FAILURES: list[str] = []


def check(cond: bool, label: str, detail: str = "") -> None:
    global PASSED, FAILED
    if cond:
        PASSED += 1
        print(f"  [PASS] {label}" + (f": {detail}" if detail else ""))
    else:
        FAILED += 1
        msg = f"{label}: {detail}" if detail else label
        FAILURES.append(msg)
        print(f"  [FAIL] {msg}")


def _resolve_tool(name: str, env_var: str | None = None) -> Path | None:
    if env_var and os.environ.get(env_var):
        p = Path(os.environ[env_var])
        if p.is_file():
            return p
    for d in (Path.home() / ".rokit" / "bin", Path("/tmp/luau_bin")):
        cand = d / name
        if cand.is_file() and os.access(cand, os.X_OK):
            return cand
    found = shutil.which(name)
    return Path(found) if found else None


def _read_png_pixels(path: Path) -> tuple[int, int, int, bytearray]:
    raw = path.read_bytes()
    if raw[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"Invalid PNG header: {path}")
    off = 8
    idat = bytearray()
    ihdr = None
    while off < len(raw):
        ln = struct.unpack(">I", raw[off : off + 4])[0]
        ct = raw[off + 4 : off + 8]
        dt = raw[off + 8 : off + 8 + ln]
        off += 12 + ln
        if ct == b"IHDR":
            ihdr = struct.unpack(">IIBBBBB", dt)
        elif ct == b"IDAT":
            idat.extend(dt)
    assert ihdr is not None
    w, h, _bd, ctype, *_ = ihdr
    dec = zlib.decompress(bytes(idat))
    bpp = 3 if ctype == 2 else 1
    stride = 1 + w * bpp
    vals = bytearray()
    for y in range(h):
        vals.extend(dec[y * stride + 1 : (y + 1) * stride])
    return w, h, ctype, vals


def main() -> int:
    print("=" * 72)
    print("TEST WAVE 4 FORENSIC — Toolchain, CC0 Assets, 14-Check Soak & Invariants")
    print("=" * 72)

    # 1. Config TOMLs & Toolchain
    for cfg in ("rokit.toml", "asphalt.toml", "selene.toml"):
        p = ROBLOX_DIR / cfg
        ok = False
        detail = "missing"
        if p.is_file():
            try:
                with p.open("rb") as fh:
                    data = tomllib.load(fh)
                ok = True
                detail = f"sections={sorted(data.keys())}"
            except Exception as exc:  # noqa: BLE001
                detail = str(exc)
        check(ok, f"Config TOML valid: {cfg}", detail)

    selene_txt = (ROBLOX_DIR / "selene.toml").read_text(encoding="utf-8") if (ROBLOX_DIR / "selene.toml").is_file() else ""
    check('std = "roblox"' in selene_txt, 'selene.toml sets std = "roblox"')

    core_tools = ("rojo", "stylua", "luau-lsp", "selene", "lune")
    found_tools = {t: str(_resolve_tool(t)) for t in core_tools if _resolve_tool(t)}
    check(len(found_tools) == len(core_tools), "All 5 core Linux x86_64 binaries available", f"{len(found_tools)}/5: {sorted(found_tools.keys())}")

    gt_path = ROBLOX_DIR / ".cache" / "types" / "globalTypes.d.luau"
    check(gt_path.is_file() and gt_path.stat().st_size > 100_000, "globalTypes.d.luau cached", f"{gt_path.stat().st_size if gt_path.is_file() else 0:,} bytes")

    # 2. CC0 Audio Sprite Sheets (8 WAVs / 64 cues)
    wavs = sorted((ROBLOX_DIR / "assets" / "audio").glob("*.wav"))
    wav_ok = len(wavs) == 8
    for w in wavs:
        try:
            with wave.open(str(w), "rb") as wf:
                if wf.getnchannels() != 1 or wf.getsampwidth() != 2 or wf.getnframes() < 1000:
                    wav_ok = False
        except Exception:  # noqa: BLE001
            wav_ok = False
    check(wav_ok, "8 CC0 non-vocal WAV sprite sheets valid", f"count={len(wavs)}")

    audio_luau = SRC_DIR / "shared" / "GeneratedAssets" / "audio.luau"
    audio_txt = audio_luau.read_text(encoding="utf-8") if audio_luau.is_file() else ""
    cue_count = len(re.findall(r'startSec\s*=\s*[0-9.]+,\s*endSec\s*=\s*[0-9.]+', audio_txt))
    check(cue_count == 64, "GeneratedAssets/audio.luau maps 64 PlaybackRegion cues", f"cues={cue_count}")

    # 3. 49 CubicV2 .rbxmx Animation Clips
    clips = sorted((ROBLOX_DIR / "assets" / "animations").glob("*.rbxmx"))
    bad_clips: list[str] = []
    beast_clips = [c for c in clips if c.name.startswith("beast_morph_")]
    for c in clips:
        try:
            root = ET.parse(str(c)).getroot()
            kfs = root.findall(".//Item[@class='Keyframe']")
            if len(kfs) < 2:
                bad_clips.append(f"{c.name}:<2kf")
                continue
            times = [float(kf.find("./Properties/float[@name='Time']").text) for kf in kfs]
            max_t = max(times)
            for kf, t in zip(kfs, times):
                if kf.findall("./Item[@class='KeyframeMarker']") and t >= max_t - 1e-4:
                    bad_clips.append(f"{c.name}:marker_at_end")
            for pose in root.findall(".//Item[@class='Pose']"):
                es = pose.find("./Properties/token[@name='EasingStyle']")
                if es is None or es.text != "5":
                    bad_clips.append(f"{c.name}:non_CubicV2")
                    break
        except Exception as exc:  # noqa: BLE001
            bad_clips.append(f"{c.name}:{exc}")
    check(len(clips) == 49 and len(beast_clips) == 21 and not bad_clips, "49 CubicV2 .rbxmx clips (28 combat/nav + 21 Beast, markers before final KF)", f"total={len(clips)}, beast={len(beast_clips)}, bad={bad_clips[:3]}")

    # 4. 5-map 512x512 OpenGL (+Y) PBR Trim Sheets
    pbr_dir = ROBLOX_DIR / "assets" / "pbr"
    pngs = sorted(pbr_dir.glob("*.png"))
    pbr_ok = len(pngs) == 5
    pbr_detail = f"maps={len(pngs)}"
    if pbr_ok:
        w, h, ct, alb = _read_png_pixels(pbr_dir / "trim_albedo.png")
        _, _, ct_m, met = _read_png_pixels(pbr_dir / "trim_metalness.png")
        _, _, ct_r, rgh = _read_png_pixels(pbr_dir / "trim_roughness.png")
        pbr_ok = (
            (w, h, ct) == (512, 512, 2)
            and min(alb) >= 35
            and max(alb) <= 217
            and ct_m == 0
            and set(met).issubset({0, 255})
            and ct_r == 0
            and min(rgh) >= 92
        )
        pbr_detail = f"512x512, albedo={min(alb)}..{max(alb)}, metal={sorted(set(met))}, rough_min={min(rgh)/255:.3f}"
    check(pbr_ok, "5-map 512x512 PBR trim sheets (matte 35..217, binary metalness, R>=0.36)", pbr_detail)

    # 5. GeneratedAssets Luau manifests compile + --!strict
    luac_bin = _resolve_tool("luau-compile", "LUAU_COMPILE_BIN")
    gen_files = [SRC_DIR / "shared" / "GeneratedAssets" / n for n in ("init.luau", "audio.luau", "animations.luau", "pbr.luau")]
    gen_ok = all(f.is_file() and f.read_text(encoding="utf-8").startswith("--!strict") for f in gen_files)
    if gen_ok and luac_bin:
        for f in gen_files:
            r = subprocess.run([str(luac_bin), "--binary", str(f)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            if r.returncode != 0:
                gen_ok = False
    check(gen_ok, "GeneratedAssets/{init,audio,animations,pbr}.luau --!strict & compile OK")

    # 6. Dual-mode sync & OCALE dry-run
    sync_p = subprocess.run(
        [sys.executable, str(ROBLOX_DIR / "scripts" / "sync_assets_dual.py"), "--install-studio-content", "--dry-run", "--json"],
        capture_output=True, text=True, cwd=str(REPO_ROOT), timeout=30,
    )
    sync_ok = sync_p.returncode == 0
    if sync_ok:
        sd = json.loads(sync_p.stdout)
        sync_ok = sd.get("ok") is True and sd.get("studio_install", {}).get("ok") is True
    check(sync_ok, "sync_assets_dual.py --install-studio-content --dry-run OK")

    oc_p = subprocess.run(
        [sys.executable, str(ROBLOX_DIR / "scripts" / "headless_ocale_soak.py"), "--dry-run"],
        capture_output=True, text=True, cwd=str(REPO_ROOT), timeout=30,
    )
    oc_ok = oc_p.returncode == 0 and "luau-execution-session-tasks" in oc_p.stdout
    check(oc_ok, "headless_ocale_soak.py --dry-run contract OK (0 quota burned)")

    # 7. Split 14-check StudioSoakRunner + StudioSoakVisualChecks + StudioSoakHUD
    runner_p = DEV_DIR / "StudioSoakRunner.server.luau"
    visual_p = DEV_DIR / "StudioSoakVisualChecks.luau"
    hud_p = DEV_DIR / "StudioSoakHUD.client.luau"
    r_loc = len(runner_p.read_text(encoding="utf-8").splitlines()) if runner_p.is_file() else 9999
    v_loc = len(visual_p.read_text(encoding="utf-8").splitlines()) if visual_p.is_file() else 9999
    r_txt = runner_p.read_text(encoding="utf-8") if runner_p.is_file() else ""
    v_txt = visual_p.read_text(encoding="utf-8") if visual_p.is_file() else ""
    h_txt = hud_p.read_text(encoding="utf-8") if hud_p.is_file() else ""
    checks_10_14 = (
        "poisson_density_and_plinths",
        "rogue_lighting_and_caves",
        "crowd_director_and_actors",
        "camera_audio_and_aju",
        "mobile_800x360_hud_check",
    )
    miss_10_14 = [c for c in checks_10_14 if c not in (r_txt + v_txt) or c not in h_txt]
    check(
        r_loc < 850 and v_loc < 550 and "TOTAL_CHECKS = 14" in r_txt and "TargetSeaSwitcher" in h_txt and not miss_10_14,
        "14-check StudioSoak split (<850/<550 LOC) + TargetSeaId switcher",
        f"runner={r_loc}, visual={v_loc}, missing={miss_10_14}",
    )

    # 8. Core static invariants across roblox/src + roblox/dev_tools
    luau_files = sorted(list(SRC_DIR.rglob("*.luau")) + list(DEV_DIR.rglob("*.luau")))
    non_strict = []
    neon_hits = []
    legacy_sound_hits = []
    invoke_client_hits = []
    for fp in luau_files:
        txt = fp.read_text(encoding="utf-8", errors="replace")
        rel = str(fp.relative_to(REPO_ROOT))
        if not txt.lstrip().startswith("--!strict"):
            non_strict.append(rel)
        for ln in txt.splitlines():
            stripped = ln.strip()
            if stripped.startswith("--"):
                continue
            if "Enum.Material.Neon" in ln and not re.search(r"[=~]=\s*Enum\.Material\.Neon", ln):
                neon_hits.append(rel)
            if 'Instance.new("Sound")' in ln or "Instance.new('Sound')" in ln:
                legacy_sound_hits.append(rel)
            if ":InvokeClient(" in ln:
                invoke_client_hits.append(rel)
    check(len(non_strict) == 0, "100% --!strict across src/ and dev_tools/", f"non_strict={len(non_strict)}: {non_strict[:3]}")
    check(len(neon_hits) == 0, "0 Enum.Material.Neon in src/ and dev_tools/", f"hits={neon_hits[:5]}")
    check(len(legacy_sound_hits) == 0, '0 legacy Instance.new("Sound")', f"hits={legacy_sound_hits[:5]}")
    check(len(invoke_client_hits) == 0, "0 InvokeClient calls", f"hits={invoke_client_hits[:5]}")

    # 9. Zero forbidden branching-node terms in non-guardrail .luau/.py/.md
    rx = re.compile(r"skill[\s_-]*tree|PathwayTree", re.IGNORECASE)
    guardrail_names = {
        "sandbox_runtime_audit.py",
        "s4_ui_perf_static.py",
        "test_wave4_forensic.py",
        "test_wave5_consensus_craft.py",
        "OMNI_MASTER_EXECUTION_PLAN.md",
        "HACKATHON_CRITIQUE.md",
        "HACKATHON_JUDGE_RATING.md",
        "ROBLOX_FEATURES_LIST.md",
    }
    bad_branch_hits = []
    for base in (ROBLOX_DIR, REPO_ROOT / ".agent" / "skills"):
        if not base.is_dir():
            continue
        for ext in ("*.luau", "*.py", "*.md"):
            for fp in sorted(base.rglob(ext)):
                if fp.name in guardrail_names or ".cache" in str(fp) or fp.suffix == ".json":
                    continue
                if "roblox-consensus-craft-2026" in str(fp) or "roblox-headless-oss-2026" in str(fp):
                    # Even our skill docs must have ZERO literal forbidden phrases!
                    pass
                txt = fp.read_text(encoding="utf-8", errors="replace")
                for i, ln in enumerate(txt.splitlines(), 1):
                    if rx.search(ln):
                        bad_branch_hits.append(f"{fp.relative_to(REPO_ROOT)}:{i}")
    check(len(bad_branch_hits) == 0, "0 forbidden branching-node terms across .luau/.py/.md", f"hits={bad_branch_hits[:5]}")

    print(f"\nSUMMARY: {PASSED} PASSED, {FAILED} FAILED")
    return 0 if FAILED == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
