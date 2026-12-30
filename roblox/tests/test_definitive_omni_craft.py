#!/usr/bin/env python3
"""test_definitive_omni_craft.py — Verification gate for Definitive Master Omni Plan toolchain & modules."""

from __future__ import annotations

import json
import sys
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = TESTS_DIR.parent
REPO_ROOT = ROBLOX_DIR.parent

PASSED = 0
FAILED = 0


def check(cond: bool, label: str, detail: str = "") -> None:
    global PASSED, FAILED
    if cond:
        PASSED += 1
        print(f"  [PASS] {label}" + (f": {detail}" if detail else ""))
    else:
        FAILED += 1
        print(f"  [FAIL] {label}" + (f": {detail}" if detail else ""))


def main() -> int:
    print("=" * 72)
    print("TEST DEFINITIVE OMNI CRAFT — Toolchain, Asphalt, AutoCapture & 4-Pillar Pipeline")
    print("=" * 72)

    # 1. .mcp.json
    mcp_path = REPO_ROOT / ".mcp.json"
    required_mcps = {
        "playwright-browser",
        "headless-blender",
        "soundza-sfx",
        "particlefx-vfx",
        "cc0-3d-pbr-assets",
        "headless-ffmpeg-vfx",
    }
    if mcp_path.is_file():
        data = json.loads(mcp_path.read_text(encoding="utf-8"))
        servers = set(data.get("mcpServers", {}).keys())
        missing = sorted(required_mcps - servers)
        check(len(missing) == 0, ".mcp.json wires all 6 required MCP servers", f"missing={missing}")
    else:
        check(False, ".mcp.json exists")

    # 2. asphalt.toml
    asphalt_path = ROBLOX_DIR / "asphalt.toml"
    asphalt_txt = asphalt_path.read_text(encoding="utf-8") if asphalt_path.is_file() else ""
    check(
        'type = "user"' in asphalt_txt and "3696431759" in asphalt_txt,
        "asphalt.toml defines [creator] user 3696431759",
    )
    check(
        "[inputs.ui]" in asphalt_txt
        and 'output_basename = "asphalt_audio"' in asphalt_txt
        and 'output_basename = "asphalt_pbr"' in asphalt_txt
        and 'output_basename = "asphalt_animations"' in asphalt_txt
        and 'output_basename = "asphalt_ui"' in asphalt_txt,
        "asphalt.toml uses [inputs.ui] and non-clobbering asphalt_* output basenames",
    )

    # 3. GeneratedAssets lazy merge hooks
    gen_dir = ROBLOX_DIR / "src" / "shared" / "GeneratedAssets"
    for fname, token in (
        ("audio.luau", "asphalt_audio"),
        ("pbr.luau", "asphalt_pbr"),
        ("animations.luau", "asphalt_animations"),
        ("ui_atlases.luau", "asphalt_ui"),
    ):
        txt = (gen_dir / fname).read_text(encoding="utf-8")
        check(
            "FindFirstChild" in txt and token in txt and "pcall(require" in txt,
            f"GeneratedAssets/{fname} lazily merges {token}",
        )

    # 4. StudioAutoCaptureRig.luau
    rig_path = ROBLOX_DIR / "dev_tools" / "StudioAutoCaptureRig.luau"
    if rig_path.is_file():
        rig_txt = rig_path.read_text(encoding="utf-8")
        rig_loc = len(rig_txt.splitlines())
        check(rig_loc < 500, "StudioAutoCaptureRig.luau < 500 LOC", f"loc={rig_loc}")
        check(
            "--!strict" in rig_txt
            and "RunService:IsStudio()" in rig_txt
            and 'GetAttribute("DevTestingMode") ~= true' in rig_txt,
            "StudioAutoCaptureRig.luau is --!strict and Studio+DevTestingMode guarded",
        )
        check(
            all(m in rig_txt for m in ('"Islands"', '"Fruits"', '"VFX_Suites"', '"Transformations"')),
            "StudioAutoCaptureRig.luau supports all 4 capture modes",
        )
    else:
        check(False, "StudioAutoCaptureRig.luau exists")

    # 5. Dev tools LOC ceilings
    for fname, cap in (
        ("StudioSoakRunner.server.luau", 850),
        ("StudioSoakVisualChecks.luau", 550),
    ):
        p = ROBLOX_DIR / "dev_tools" / fname
        loc = len(p.read_text(encoding="utf-8").splitlines()) if p.is_file() else 99999
        check(loc < cap, f"{fname} < {cap} LOC", f"loc={loc}")

    # 6. 4-pillar export + render scripts
    scripts_dir = ROBLOX_DIR / "scripts"
    required_scripts = (
        "export_all_63_islands_json.luau",
        "render_all_63_islands.py",
        "export_all_114_fruits_json.luau",
        "render_all_114_fruits.py",
        "export_all_32_vfx_suites_json.luau",
        "render_all_32_vfx_suites.py",
        "export_all_21_transformations_json.luau",
        "render_all_21_transformations.py",
        "_taros_soft3d.py",
    )
    for sname in required_scripts:
        sp = scripts_dir / sname
        check(sp.is_file(), f"scripts/{sname} exists")
        if sname.startswith("render_") and sp.is_file():
            stxt = sp.read_text(encoding="utf-8")
            check(
                "blender_available" in stxt and "_taros_soft3d" in stxt,
                f"scripts/{sname} supports blender auto-select + Python 3D fallback",
            )

    # 7. atlas_herbs.png target in render_all_114_fruits.py
    rf_txt = (scripts_dir / "render_all_114_fruits.py").read_text(encoding="utf-8")
    check(
        "atlas_herbs.png" in rf_txt and "01_pedestal_turntable" in rf_txt,
        "render_all_114_fruits.py packs 01_pedestal_turntable into atlas_herbs.png",
    )

    print(f"\nSUMMARY: {PASSED} PASSED, {FAILED} FAILED")
    return 0 if FAILED == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
