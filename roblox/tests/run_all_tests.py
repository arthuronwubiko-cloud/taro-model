#!/usr/bin/env python3
"""
run_all_tests.py — One-Command Local Terminal Test Runner for Legends of the Taros (Roblox/Luau).

Verifies `luau` and `luau-compile` availability (via LUAU_BIN / LUAU_COMPILE_BIN env vars,
system PATH, or /tmp/luau_bin fallback), then runs all 19 verification suites from the repo root.
Deduplicates `e2e/run_e2e.py --all` via `--results-json` passed into `test_boot_and_all_islands.py`.

Usage:
    python3 roblox/tests/run_all_tests.py          # Run all 19 full suites (E2E runs ONCE)
    python3 roblox/tests/run_all_tests.py --fast   # Skip full E2E run (17 fast suites)
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_ROOT = TESTS_DIR.parent
REPO_ROOT = ROBLOX_ROOT.parent


def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)


def check_luau_tools() -> tuple[Path, Path] | None:
    luau_bin = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
    luac_bin = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")
    missing = []
    if not luau_bin.exists():
        missing.append(("luau", "LUAU_BIN", luau_bin))
    if not luac_bin.exists():
        missing.append(("luau-compile", "LUAU_COMPILE_BIN", luac_bin))
    if not missing:
        return luau_bin, luac_bin

    print("ERROR: Missing required Luau CLI binaries:", file=sys.stderr)
    for name, env_var, resolved in missing:
        print(f"  - {name} (set {env_var} or add to PATH; checked: {resolved})", file=sys.stderr)
    print(
        "\nInstall Luau CLI from https://github.com/luau-lang/luau/releases:\n"
        "  macOS (Homebrew):  brew install luau\n"
        "  macOS/Linux:       Extract luau + luau-compile to a folder on PATH (or /tmp/luau_bin)\n"
        "  Windows (PowerShell): Download luau-windows.zip, extract, then set:\n"
        '    $env:LUAU_BIN = "C:\\path\\to\\luau.exe"\n'
        '    $env:LUAU_COMPILE_BIN = "C:\\path\\to\\luau-compile.exe"',
        file=sys.stderr,
    )
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Run Legends of the Taros Roblox verification suites.")
    parser.add_argument(
        "--fast",
        action="store_true",
        help="Skip full E2E suite and M5 E2E runtime check (runs 13 fast suites).",
    )
    args = parser.parse_args()

    resolved = check_luau_tools()
    if resolved is None:
        return 2
    luau_bin, luac_bin = resolved
    print(f"Using luau:         {luau_bin}")
    print(f"Using luau-compile: {luac_bin}")
    print(f"Repository root:    {REPO_ROOT}\n")

    env = os.environ.copy()
    env["LUAU_BIN"] = str(luau_bin)
    env["LUAU_COMPILE_BIN"] = str(luac_bin)

    results: list[tuple[str, int, float, str]] = []
    overall_start = time.monotonic()

    with tempfile.TemporaryDirectory(prefix="taros_suite_") as tmp_dir:
        e2e_json = str(Path(tmp_dir) / "e2e_results.json")
        suites: list[tuple[str, list[str]]] = [
            ("1. Easy Gamepad UX", [sys.executable, str(TESTS_DIR / "test_easy_gamepad_ux.py")]),
            ("2. Ability Cooldown Spec", [sys.executable, str(TESTS_DIR / "run_cooldown_spec.py")]),
            ("3. Runtime Safety Audit", [sys.executable, str(TESTS_DIR / "sandbox_runtime_audit.py")]),
            ("4. Playtest Contract & Beta Flows", [sys.executable, str(TESTS_DIR / "sandbox_playtest_sim.py")]),
            ("5. Sandbox Mechanics", [sys.executable, str(TESTS_DIR / "run_sandbox_mechanics.py")]),
            ("6. W1-W6 Sandboxes & UI/UX Audit", [sys.executable, str(TESTS_DIR / "sandbox" / "run_all_sandboxes.py")]),
        ]
        if not args.fast:
            suites.append(
                (
                    "7. Opaque-Box E2E (Tiers 1-4)",
                    [sys.executable, str(TESTS_DIR / "e2e" / "run_e2e.py"), "--all", "--results-json", e2e_json],
                )
            )
            suites.append(
                (
                    "8. Boot & All-21-Islands Horizon",
                    [sys.executable, str(TESTS_DIR / "test_boot_and_all_islands.py"), "--e2e-results-json", e2e_json],
                )
            )
        suites.extend(
            [
                ("9. IP Cleanroom & Migration Audit", [sys.executable, str(TESTS_DIR / "ip_cleanroom_audit.py")]),
                ("10. Islands Atlas & Sea Map Boards", [sys.executable, str(TESTS_DIR / "test_islands_and_mapboards.py")]),
                ("11. Power Balance & Outliers", [sys.executable, str(TESTS_DIR / "test_power_balance_outliers.py")]),
                ("12. Economy Monte-Carlo (10k)", [sys.executable, str(TESTS_DIR / "test_economy_montecarlo.py")]),
                ("13. Studio Soak Diagnostics", [sys.executable, str(TESTS_DIR / "test_studio_soak_diagnostics.py")]),
                ("14. Edge-Case Hardening & Binary Fuzz", [sys.executable, str(TESTS_DIR / "test_edge_cases_and_fuzz.py")]),
                ("15. Headless DataStore Fault Sim", [str(luau_bin), str(TESTS_DIR / "headless_datastore_fault_sim.luau")]),
                ("16. Wave 4 Forensic & CC0 Assets", [sys.executable, str(TESTS_DIR / "test_wave4_forensic.py")]),
                ("17. Wave 5 Consensus Craft", [sys.executable, str(TESTS_DIR / "test_wave5_consensus_craft.py")]),
                ("18. Admin Spawn Loadout (Q21)", [sys.executable, str(TESTS_DIR / "test_admin_spawn_loadout.py")]),
                ("19. Definitive Omni-Architecture", [sys.executable, str(TESTS_DIR / "test_definitive_omni_craft.py")]),
            ]
        )

        for label, cmd in suites:
            print("=" * 72)
            print(f"RUNNING: {label}")
            print("=" * 72)
            t0 = time.monotonic()
            proc = subprocess.run(cmd, cwd=str(REPO_ROOT), env=env, capture_output=True, text=True)
            elapsed = time.monotonic() - t0
            out = (proc.stdout or "") + (proc.stderr or "")
            tail_lines = [ln for ln in out.strip().splitlines() if ln.strip()][-6:]
            summary_line = tail_lines[-1] if tail_lines else ""
            if proc.returncode == 0:
                print(f"  [PASS] {label} ({elapsed:.1f}s)")
                for ln in tail_lines:
                    print(f"    {ln}")
            else:
                print(f"  [FAIL] {label} (rc={proc.returncode}, {elapsed:.1f}s)")
                print(out)
            results.append((label, proc.returncode, elapsed, summary_line))

    total_elapsed = time.monotonic() - overall_start
    passed_count = sum(1 for _, rc, _, _ in results if rc == 0)
    failed_count = len(results) - passed_count

    print("\n" + "=" * 72)
    print(f"OVERALL SUMMARY: {passed_count}/{len(results)} suites passed ({total_elapsed:.1f}s total)")
    print("=" * 72)
    for label, rc, elapsed, _ in results:
        status = "PASS" if rc == 0 else f"FAIL(rc={rc})"
        print(f"  [{status:>10}] {label:<36} {elapsed:5.1f}s")

    return 0 if failed_count == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
