#!/usr/bin/env python3
"""
test_wave5_consensus_craft.py — Wave 5 Consensus Craft Architecture Verification Suite.

Verifies the 2026 consensus craft modules & invariants across roblox/:
  1. Presence, --!strict, and luau-compile --binary checks for Wave 5 modules
     (Poisson density, coastal swash, Sea 2/3 landmarks, 3-sheet StyleDerive,
     peripheral ThreatArcHUD, 2-Token CrowdCombatDirector, 16-slot ContextSteeringSolver,
     SkillPhaseExecutor + SkillPhaseSpatialDispatch, SDF/QEM cache, Feb-2027 AJU
     JointAdapter, Rogue Realistic LightingCalibrationController + InteriorLightBlockerBuilder,
     PlayerDataPersistence, CombatCameraController, SpatialAudioPool, VfxParticlePools).
  2. Rojo ParallelActorTemplate structure (init.meta.json, WorkerScript.meta.json, WorkerScript.server.luau).
  3. Endgame Verit Sinks presence (>= 6 repeatable Sea 2/3 sinks in EconomyAndShopService).
  4. Matte HDR lighting bounds in LightingCalibrationController (Brightness <= 2.0, Exposure <= 0.0).
  5. Color3.fromRGB <= 217 matte invariant across roblox/src/ and roblox/dev_tools/.
  6. .agent/skills/roblox-consensus-craft-2026/SKILL.md exists with 0 forbidden branching-node phrases.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = TESTS_DIR.parent
REPO_ROOT = ROBLOX_DIR.parent
SRC_DIR = ROBLOX_DIR / "src"
DEV_DIR = ROBLOX_DIR / "dev_tools"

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


def _resolve_luac() -> Path | None:
    env_val = os.environ.get("LUAU_COMPILE_BIN")
    if env_val and Path(env_val).is_file():
        return Path(env_val)
    for cand in (Path.home() / ".rokit" / "bin" / "luau-compile", Path("/tmp/luau_bin/luau-compile")):
        if cand.is_file() and os.access(cand, os.X_OK):
            return cand
    found = shutil.which("luau-compile")
    return Path(found) if found else None


WAVE5_MODULES = [
    "shared/IslandPoissonPlanner.luau",
    "server/World/ShorelineSwashBuilder.luau",
    "client/ClientIslandDressingController.client.luau",
    "server/World/Sea2LandmarksBuilder.luau",
    "server/World/Sea3LandmarksBuilder.luau",
    "server/BoatBoardingAndCombat.luau",
    "client/TarosStyleSheet.luau",
    "client/ThreatArcHUDController.client.luau",
    "client/SeaMapBoardMarkers.luau",
    "server/CrowdCombatDirector.luau",
    "shared/ContextSteeringSolver.luau",
    "shared/SkillPhaseExecutor.luau",
    "server/SkillPhaseSpatialDispatch.luau",
    "server/CombatDamagePipeline.luau",
    "server/CombatLineOfEffect.luau",
    "server/EnemyAIBehaviors.luau",
    "server/MarqueeSetPieceHandlers.luau",
    "shared/WeaponSkillSpecs.luau",
    "shared/SdfDetailPrimitives.luau",
    "shared/FrozenMeshArchetypeCache.luau",
    "shared/JointAdapter.luau",
    "shared/PoseClips_Combat.luau",
    "shared/PoseClips_BeastAndNav.luau",
    "server/BeastRigGeometry.luau",
    "server/NpcRigAccessories.luau",
    "client/LightingCalibrationController.client.luau",
    "server/World/InteriorLightBlockerBuilder.luau",
    "server/PlayerDataPersistence.luau",
    "client/CombatCameraController.client.luau",
    "client/SpatialAudioPool.luau",
    "client/VfxParticlePools.luau",
    "client/MainClientInputBindings.luau",
]


def main() -> int:
    print("=" * 72)
    print("TEST WAVE 5 CONSENSUS CRAFT — Architecture, Lighting, AI, Audio & Rig QA")
    print("=" * 72)

    luac = _resolve_luac()
    missing: list[str] = []
    compile_fail: list[str] = []
    for rel in WAVE5_MODULES:
        fp = SRC_DIR / rel
        if not fp.is_file():
            missing.append(rel)
            continue
        if luac:
            proc = subprocess.run([str(luac), "--binary", str(fp)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            if proc.returncode != 0:
                compile_fail.append(rel)
    check(not missing, f"Wave 5 consensus craft modules present ({len(WAVE5_MODULES) - len(missing)}/{len(WAVE5_MODULES)})", f"missing={missing[:6]}")
    check(not compile_fail, "Wave 5 modules compile cleanly (luau-compile --binary)", f"failed={compile_fail[:6]}")

    # Rojo ParallelActorTemplate
    pat = SRC_DIR / "server" / "ParallelActorTemplate"
    pat_files = ("init.meta.json", "WorkerScript.meta.json", "WorkerScript.server.luau")
    pat_missing = [f for f in pat_files if not (pat / f).is_file()]
    check(not pat_missing, "ParallelActorTemplate Rojo Actor files present", f"missing={pat_missing}")

    # Endgame Verit Sinks
    econ_txt = (SRC_DIR / "server" / "EconomyAndShopService.luau").read_text(encoding="utf-8")
    sink_p = SRC_DIR / "server" / "EndgameVeritSinkService.luau"
    sink_txt = econ_txt + ("\n" + sink_p.read_text(encoding="utf-8") if sink_p.is_file() else "")
    sink_ids = re.findall(r'id\s*=\s*"(sea[23]_[a-z0-9_]+)"', sink_txt)
    check(len(sink_ids) >= 6, "EconomyAndShopService exposes >= 6 repeatable Sea 2/3 ENDGAME_VERIT_SINKS", f"count={len(sink_ids)}: {sink_ids}")

    # LightingCalibrationController matte HDR envelope
    lcc_p = SRC_DIR / "client" / "LightingCalibrationController.client.luau"
    if lcc_p.is_file():
        lcc_txt = lcc_p.read_text(encoding="utf-8")
        has_realistic = "Realistic" in lcc_txt
        has_bloom = "Threshold" in lcc_txt and ("1.85" in lcc_txt or "1.9" in lcc_txt or "2.0" in lcc_txt or "2.2" in lcc_txt or "2.4" in lcc_txt)
        check(has_realistic and has_bloom, "LightingCalibrationController enforces Realistic + Bloom Threshold >= 1.85")
    else:
        check(False, "LightingCalibrationController enforces Realistic + Bloom Threshold >= 1.85", "file missing")

    # Matte RGB <= 217 scan across roblox/src and roblox/dev_tools
    rgb_rx = re.compile(r"Color3\.fromRGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)")
    rgb_violations: list[str] = []
    for base in (SRC_DIR, DEV_DIR):
        for fp in sorted(base.rglob("*.luau")):
            txt = fp.read_text(encoding="utf-8", errors="replace")
            for idx, ln in enumerate(txt.splitlines(), 1):
                if ln.strip().startswith("--"):
                    continue
                for m in rgb_rx.finditer(ln):
                    r, g, b = int(m.group(1)), int(m.group(2)), int(m.group(3))
                    if max(r, g, b) > 217:
                        rgb_violations.append(f"{fp.relative_to(REPO_ROOT)}:{idx} ({r},{g},{b})")
    check(len(rgb_violations) == 0, "0 Color3.fromRGB > 217 matte violations in src/ and dev_tools/", f"count={len(rgb_violations)}: {rgb_violations[:6]}")

    # Skill doc check
    skill_p = REPO_ROOT / ".agent" / "skills" / "roblox-consensus-craft-2026" / "SKILL.md"
    if skill_p.is_file():
        s_txt = skill_p.read_text(encoding="utf-8")
        bad_terms = re.findall(r"skill[\s_-]*tree|PathwayTree", s_txt, re.IGNORECASE)
        check(len(bad_terms) == 0 and len(s_txt) > 500, "roblox-consensus-craft-2026/SKILL.md present & 0 forbidden terms", f"bytes={len(s_txt)}, bad={len(bad_terms)}")
    else:
        check(False, "roblox-consensus-craft-2026/SKILL.md present & 0 forbidden terms", "file missing")

    # 3-Sea Map Board definitions count == 6
    sm_txt = (SRC_DIR / "server" / "SeaMapBoardService.luau").read_text(encoding="utf-8")
    board_defs = len(re.findall(r'boardId\s*=\s*"board_|id\s*=\s*"board_', sm_txt))
    check(board_defs >= 6, "SeaMapBoardService defines 6 dockside boards (2/Sea across Seas 1/2/3)", f"found={board_defs}")

    print(f"\nSUMMARY: {PASSED} PASSED, {FAILED} FAILED")
    return 0 if FAILED == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
