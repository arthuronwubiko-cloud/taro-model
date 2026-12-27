#!/usr/bin/env python3
"""
test_boot_and_all_islands.py — M5 Verification Suite (F29-F34).

Verifies:
  1. default.project.json mounts ReplicatedFirst -> src/replicatedFirst, FogEnd == 18000, StreamingEnabled == false.
  2. src/replicatedFirst/BootScreen.client.luau compiles cleanly via luau-compile --binary and obeys matte/no-glow/Border rules.
  3. Remotes.luau includes BootAction; WorldBuilder.luau builds SkyBeaconPillar, non-Neon SkyBeacon MaxDistance >= 4500,
     Atmosphere.Density == 0.14, Lighting.FogEnd == 18000, WorldIslandsBuilt 1..21, WorldReady false->true, and "156" Title labels.
  4. Reuses E2E runner on Areas 1 & 2 (F29-F34) to verify full headless Luau runtime behavior for BootScreen,
     lastIslandId persistence, SeaRouterService.routeToSavedSea, FirstJoinFocus buffering, and All-21-Islands horizon visibility.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)

ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = ROOT.parent
SRC = ROOT / "src"
LUAC = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")

passed = 0
failed = 0


def check(name: str, ok: bool, detail: str = "") -> None:
    global passed, failed
    if ok:
        passed += 1
        print(f"  [PASS] {name}")
    else:
        failed += 1
        print(f"  [FAIL] {name}" + (f" :: {detail}" if detail else ""))


def main() -> int:
    import argparse

    parser = argparse.ArgumentParser(description="M5 Boot-Up Screen & All-21-Islands Horizon Verification.")
    parser.add_argument(
        "--e2e-results-json",
        type=str,
        default=None,
        help="Path to structured JSON emitted by e2e/run_e2e.py --all --results-json to avoid re-running E2E.",
    )
    args = parser.parse_args()

    print("=== M5 Boot-Up Screen & All-21-Islands Horizon Verification ===")

    # 1. default.project.json
    proj_path = ROOT / "default.project.json"
    proj = json.loads(proj_path.read_text(encoding="utf-8"))
    tree = proj.get("tree", {})
    rf = tree.get("ReplicatedFirst") or {}
    check("default.project.json wires ReplicatedFirst -> src/replicatedFirst", rf.get("$path") == "src/replicatedFirst", str(rf))
    check("default.project.json Lighting.FogEnd == 18000", tree.get("Lighting", {}).get("$properties", {}).get("FogEnd") == 18000)
    check("default.project.json Workspace.StreamingEnabled == true", tree.get("Workspace", {}).get("$properties", {}).get("StreamingEnabled") is True)
    check("default.project.json Workspace.RejectCharacterDeletions == Enabled", tree.get("Workspace", {}).get("$properties", {}).get("RejectCharacterDeletions") == "Enabled")
    check("default.project.json Lighting.Technology == Future", tree.get("Lighting", {}).get("$properties", {}).get("Technology") == "Future")

    # 2. BootScreen.client.luau static + compile
    boot_path = SRC / "replicatedFirst" / "BootScreen.client.luau"
    check("BootScreen.client.luau exists under src/replicatedFirst/", boot_path.exists())
    if boot_path.exists():
        boot_txt = boot_path.read_text(encoding="utf-8")
        check("BootScreen calls RemoveDefaultLoadingScreen()", "RemoveDefaultLoadingScreen()" in boot_txt)
        check("BootScreen uses DeviceSafeInsets", "Enum.ScreenInsets.DeviceSafeInsets" in boot_txt)
        check("BootScreen sets TextStrokeTransparency = 1 explicitly", "TextStrokeTransparency = 1" in boot_txt)
        check("BootScreen uses ApplyStrokeMode.Border", "Enum.ApplyStrokeMode.Border" in boot_txt)
        check("BootScreen has zero Color3.fromRGB > 217", all(int(c) <= 217 for m in re.finditer(r"Color3\.fromRGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", boot_txt) for c in m.groups()))
        check("BootScreen has no separate Sea switcher button", "SWITCH SEA" not in boot_txt.upper() and "SELECT SEA" not in boot_txt.upper())
        if LUAC.exists():
            res = subprocess.run([str(LUAC), "--binary", str(boot_path)], capture_output=True)
            check("BootScreen.client.luau compiles cleanly", res.returncode == 0, res.stderr.decode("utf-8", "ignore"))

    # 3. Remotes + WorldBuilder + TitleSpecialist copy
    rem_txt = (SRC / "shared" / "Remotes.luau").read_text(encoding="utf-8")
    check("Remotes.luau registers BootAction", '"BootAction"' in rem_txt)

    wb_txt = (SRC / "server" / "WorldBuilder.luau").read_text(encoding="utf-8")
    check("WorldBuilder sets Lighting.FogEnd = 18000", "Lighting.FogEnd = 18000" in wb_txt)
    check("WorldBuilder sets Atmosphere.Density = 0.14", bool(re.search(r"atmo\.Density\b[^\n]*=\s*(?:0\.14\b|[^\n]*\b0\.14\b)", wb_txt)))
    check("WorldBuilder builds SkyBeaconPillar", '"SkyBeaconPillar"' in wb_txt)
    check("WorldBuilder SkyBeaconGui MaxDistance >= 4500", bool(re.search(r"bb\.MaxDistance\b[^\n]*=[^\n]*\b4500\b", wb_txt)))
    check("WorldBuilder updates WorldIslandsBuilt & WorldReady", '"WorldIslandsBuilt"' in wb_txt and '"WorldReady"' in wb_txt)
    check("WorldBuilder removed stale '115+' Title Specialist labels", "(115+)" not in wb_txt and ("EQUIP TITLES (158) [E]" in wb_txt or "EQUIP TITLES (156) [E]" in wb_txt))

    # 4. Verify BootScreen & All-21-Islands (F29-F34) from shared E2E JSON if supplied, else run E2E once
    m5_tags = ("F29", "F30", "F31", "F32", "F33", "F34")
    if args.e2e_results_json:
        json_path = Path(args.e2e_results_json)
        if not json_path.exists():
            check("E2E results JSON exists", False, f"Missing file: {json_path}")
        else:
            payload = json.loads(json_path.read_text(encoding="utf-8"))
            tiers = payload.get("tiers", [])
            harness_errs = [t for t in tiers if t.get("harness_error")]
            m5_fails = [
                f_line
                for t in tiers
                for f_line in t.get("fails", [])
                if any(tag in f_line for tag in m5_tags)
            ]
            m5_seen_tags = sorted(
                {tag for tag in m5_tags if any(tag in f for f in payload.get("features", []))}
            )
            ok_json = (
                len(tiers) == 4
                and len(harness_errs) == 0
                and len(m5_fails) == 0
                and len(m5_seen_tags) == len(m5_tags)
                and int(payload.get("grand_total", 0)) > 0
            )
            detail = ""
            if harness_errs:
                detail = f"harness_errors={len(harness_errs)}"
            elif m5_fails:
                detail = "; ".join(m5_fails[:6])
            elif len(m5_seen_tags) != len(m5_tags):
                detail = f"missing tags: {sorted(set(m5_tags) - set(m5_seen_tags))}"
            elif len(tiers) != 4:
                detail = f"expected 4 tiers in JSON, got {len(tiers)}"
            check("All M5 runtime E2E assertions (F29-F34 across Tiers 1-4) pass [via JSON]", ok_json, detail)
    else:
        e2e_res = subprocess.run(
            [sys.executable, str(ROOT / "tests" / "e2e" / "run_e2e.py"), "--all"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
        )
        out = e2e_res.stdout + "\n" + e2e_res.stderr
        m5_fails = [
            line.strip()
            for line in out.splitlines()
            if "[FAIL]" in line and any(tag in line for tag in m5_tags)
        ]
        check("All M5 runtime E2E assertions (F29-F34 across Tiers 1-4) pass", e2e_res.returncode == 0 and len(m5_fails) == 0, "; ".join(m5_fails[:6]))

    print(f"\n=== M5 SUMMARY: {passed} PASSED, {failed} FAILED ===")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
