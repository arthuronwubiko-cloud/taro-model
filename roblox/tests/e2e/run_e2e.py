#!/usr/bin/env python3
"""Requirement-Driven Opaque-Box 4-Tier E2E Test Runner for Legends of the Taros (Roblox/Luau).

Non-destructive: NEVER modifies roblox/src/ or roblox/default.project.json.
Zero leftover temporary files: all generated Luau bundles live strictly inside
tempfile.TemporaryDirectory() and are removed automatically on exit.

Usage:
    python3 roblox/tests/e2e/run_e2e.py --tier 1
    python3 roblox/tests/e2e/run_e2e.py --tier 2
    python3 roblox/tests/e2e/run_e2e.py --tier 3
    python3 roblox/tests/e2e/run_e2e.py --tier 4
    python3 roblox/tests/e2e/run_e2e.py --all
    python3 roblox/tests/e2e/run_e2e.py --tier 1 --verbose
"""
from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
from typing import Any

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> pathlib.Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return pathlib.Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return pathlib.Path(found)
    return pathlib.Path(fallback)

E2E_DIR = pathlib.Path(__file__).resolve().parent
ROBLOX_ROOT = E2E_DIR.parents[1]
SRC_ROOT = ROBLOX_ROOT / "src"
PROJECT_JSON_PATH = ROBLOX_ROOT / "default.project.json"

LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
LUAU_COMPILE = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")

TIER_FILES: dict[int, tuple[str, str]] = {
    1: ("Tier 1 — Happy-Path Feature Tests", "tier1_features.luau"),
    2: ("Tier 2 — Boundary & Negative Tests", "tier2_boundaries.luau"),
    3: ("Tier 3 — Cross-Feature Interactions", "tier3_interactions.luau"),
    4: ("Tier 4 — End-to-End Player Workloads", "tier4_workloads.luau"),
}

DIRECTIVE_LINE_RE = re.compile(
    r"^(\s*)--!(strict|nonstrict|native|optimize[^\n]*)", re.MULTILINE
)


def strip_directives(src: str) -> str:
    """Comment out Luau file directives while preserving line numbers."""
    return DIRECTIVE_LINE_RE.sub(r"\1-- [e2e stripped directive: \2]", src)


def strip_luau_comments(src: str) -> str:
    """Strip Luau line and block comments while preserving string literals and newlines."""
    out: list[str] = []
    i = 0
    n = len(src)
    while i < n:
        ch = src[i]
        # String literals: "...", '...', `...`
        if ch in ('"', "'", "`"):
            quote = ch
            out.append(ch)
            i += 1
            while i < n:
                c = src[i]
                out.append(c)
                if c == "\\" and i + 1 < n:
                    out.append(src[i + 1])
                    i += 2
                    continue
                i += 1
                if c == quote:
                    break
            continue
        # Long bracket string literal: [=[ ... ]=]
        if ch == "[":
            j = i + 1
            while j < n and src[j] == "=":
                j += 1
            if j < n and src[j] == "[":
                eq_len = j - (i + 1)
                close_seq = "]" + ("=" * eq_len) + "]"
                end_idx = src.find(close_seq, j + 1)
                if end_idx == -1:
                    out.append(src[i:])
                    break
                end_idx += len(close_seq)
                out.append(src[i:end_idx])
                i = end_idx
                continue
        # Comments: --[[ ... ]] or -- ...
        if ch == "-" and i + 1 < n and src[i + 1] == "-":
            if i + 2 < n and src[i + 2] == "[":
                j = i + 3
                while j < n and src[j] == "=":
                    j += 1
                if j < n and src[j] == "[":
                    eq_len = j - (i + 3)
                    close_seq = "]" + ("=" * eq_len) + "]"
                    end_idx = src.find(close_seq, j + 1)
                    if end_idx == -1:
                        # Preserve newline count
                        out.append("\n" * src[i:].count("\n"))
                        break
                    end_idx += len(close_seq)
                    out.append("\n" * src[i:end_idx].count("\n"))
                    i = end_idx
                    continue
            # Single-line comment
            nl = src.find("\n", i)
            if nl == -1:
                break
            i = nl
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def lua_escape(s: str) -> str:
    return (
        s.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
        .replace("\0", "\\0")
    )


def to_lua_literal(val: Any, indent: int = 0) -> str:
    if val is None:
        return "nil"
    if isinstance(val, bool):
        return "true" if val else "false"
    if isinstance(val, (int, float)):
        return repr(val)
    if isinstance(val, str):
        return f'"{lua_escape(val)}"'
    if isinstance(val, list):
        if not val:
            return "{}"
        items = ", ".join(to_lua_literal(x, indent + 1) for x in val)
        return "{ " + items + " }"
    if isinstance(val, dict):
        if not val:
            return "{}"
        pad = "\t" * (indent + 1)
        end_pad = "\t" * indent
        parts = []
        for k, v in val.items():
            if isinstance(k, str):
                key_expr = f'["{lua_escape(k)}"]'
            else:
                key_expr = f"[{k}]"
            parts.append(f"{pad}{key_expr} = {to_lua_literal(v, indent + 1)},")
        return "{\n" + "\n".join(parts) + f"\n{end_pad}}}"
    return f'"{lua_escape(str(val))}"'


def parse_project_json() -> dict[str, Any]:
    if not PROJECT_JSON_PATH.exists():
        return {"exists": False}
    raw = json.loads(PROJECT_JSON_PATH.read_text(encoding="utf-8"))
    tree = raw.get("tree", {})
    ws_props = tree.get("Workspace", {}).get("$properties", {})
    lighting_props = tree.get("Lighting", {}).get("$properties", {})
    rep_first = tree.get("ReplicatedFirst")
    return {
        "exists": True,
        "name": raw.get("name"),
        "streamingEnabled": ws_props.get("StreamingEnabled"),
        "fogEnd": lighting_props.get("FogEnd"),
        "technology": lighting_props.get("Technology"),
        "brightness": lighting_props.get("Brightness"),
        "clockTime": lighting_props.get("ClockTime"),
        "globalShadows": lighting_props.get("GlobalShadows"),
        "hasReplicatedFirst": rep_first is not None,
        "replicatedFirstPath": rep_first.get("$path") if isinstance(rep_first, dict) else None,
    }


def collect_modules() -> tuple[list[dict[str, Any]], dict[str, bool]]:
    """Scan all 8 Rojo trees under roblox/src/ (incl. client/Tabs and server/World)."""
    trees = [
        ("shared", SRC_ROOT / "shared"),
        ("shared/Herbs", SRC_ROOT / "shared" / "Herbs"),
        ("shared/Pathways", SRC_ROOT / "shared" / "Pathways"),
        ("server", SRC_ROOT / "server"),
        ("server/World", SRC_ROOT / "server" / "World"),
        ("client", SRC_ROOT / "client"),
        ("client/Tabs", SRC_ROOT / "client" / "Tabs"),
        ("replicatedFirst", SRC_ROOT / "replicatedFirst"),
    ]
    modules: list[dict[str, Any]] = []
    manifest: dict[str, bool] = {}

    for dir_tag, folder in trees:
        if not folder.exists():
            continue
        for p in sorted(folder.glob("*.luau")):
            rel = p.relative_to(ROBLOX_ROOT).as_posix()
            manifest[rel] = True
            fname = p.name
            if fname.endswith(".server.luau"):
                name = fname[: -len(".server.luau")]
                kind = "Script"
            elif fname.endswith(".client.luau"):
                name = fname[: -len(".client.luau")]
                kind = "LocalScript"
            else:
                name = p.stem
                kind = "ModuleScript"
            mod_key = f"{dir_tag}/{name}"
            modules.append(
                {
                    "key": mod_key,
                    "dir": dir_tag,
                    "name": name,
                    "kind": kind,
                    "rel": rel,
                    "path": p,
                }
            )
    for extra_rel in (
        "tests/test_boot_and_all_islands.py",
        "tests/sandbox/w6_ui_ux_audit.luau",
    ):
        manifest[extra_rel] = (ROBLOX_ROOT / extra_rel).exists()
    return modules, manifest


def run_compile_checks(modules: list[dict[str, Any]]) -> dict[str, Any]:
    failures: list[dict[str, str]] = []
    passed = 0
    for mod in modules:
        p: pathlib.Path = mod["path"]
        proc = subprocess.run(
            [str(LUAU_COMPILE), "--binary", str(p)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
            timeout=15,
        )
        if proc.returncode == 0:
            passed += 1
        else:
            failures.append(
                {
                    "file": mod["rel"],
                    "err": (proc.stderr or "compile failed").strip()[:300],
                }
            )
    return {
        "totalFiles": len(modules),
        "passedFiles": passed,
        "failedCount": len(failures),
        "failures": failures,
    }


def run_static_scans(modules: list[dict[str, Any]]) -> dict[str, Any]:
    keyboard_code_hits: list[dict[str, Any]] = []
    text_stroke_hits: list[dict[str, Any]] = []
    lighting_tech_hits: list[dict[str, Any]] = []
    basepart_mat_hits: list[dict[str, Any]] = []
    color3_hex_shared_hits: list[dict[str, Any]] = []
    numeric_union_hits: list[dict[str, Any]] = []
    carrots_hits: list[dict[str, Any]] = []
    slash_cmd_hits: list[dict[str, Any]] = []
    microchip_hits: list[dict[str, Any]] = []
    gameplay_explosion_hits: list[dict[str, Any]] = []

    re_kb = re.compile(r"\.KeyboardCode\b")
    re_stroke = re.compile(r"TextStrokeTransparency\s*=\s*([0-9]*\.?[0-9]+)")
    re_ltech = re.compile(r"Lighting\s*\.\s*Technology\s*=(?!=)")
    re_bp_mat = re.compile(
        r"\.Material\s*=\s*Enum\.Material\.(Rock|Mud|Ground|Water)\b"
    )
    re_from_hex = re.compile(r"Color3\.fromHex\b")
    re_num_union = re.compile(r"(?::|\btype\b[^=\n]*=)\s*\d+\s*\|\s*\d+")
    re_carrots = re.compile(r"""["']Carrots["']""")
    re_slash_cmd = re.compile(r"""string\.sub\([^,\n]+,\s*1,\s*1\)\s*==\s*["']/["']""")
    re_microchip = re.compile(r"microchip\s*raid", re.IGNORECASE)
    re_gexp = re.compile(r"""["']GameplayExplosion["']""")

    for mod in modules:
        rel: str = mod["rel"]
        dir_tag: str = mod["dir"]
        raw = mod["path"].read_text(encoding="utf-8")
        cleaned = strip_luau_comments(raw)
        lines = cleaned.splitlines()

        for lineno, line in enumerate(lines, start=1):
            if re_kb.search(line):
                keyboard_code_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )
            for m in re_stroke.finditer(line):
                try:
                    val = float(m.group(1))
                except ValueError:
                    continue
                if val < 1.0:
                    text_stroke_hits.append(
                        {
                            "file": rel,
                            "line": lineno,
                            "value": val,
                            "snippet": line.strip()[:120],
                        }
                    )
            if re_ltech.search(line):
                lighting_tech_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )
            if re_bp_mat.search(line):
                basepart_mat_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )
            if dir_tag in ("shared", "shared/Herbs", "shared/Pathways"):
                if re_from_hex.search(line):
                    color3_hex_shared_hits.append(
                        {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                    )
            if re_num_union.search(line):
                numeric_union_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )
            if rel not in (
                "src/shared/LegacyIdMigrationService.luau",
                "src/server/PlayerDataService.luau",
                "src/shared/ProfileSchema.luau",
            ):
                if re_carrots.search(line):
                    carrots_hits.append(
                        {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                    )
            if rel != "src/server/AdminRBACService.luau":
                if re_slash_cmd.search(line):
                    slash_cmd_hits.append(
                        {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                    )
            if re_microchip.search(line):
                microchip_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )
            if re_gexp.search(line):
                gameplay_explosion_hits.append(
                    {"file": rel, "line": lineno, "snippet": line.strip()[:120]}
                )

    return {
        "keyboardCodeHits": keyboard_code_hits,
        "textStrokeHits": text_stroke_hits,
        "lightingTechnologyHits": lighting_tech_hits,
        "basePartForbiddenMatHits": basepart_mat_hits,
        "color3FromHexSharedHits": color3_hex_shared_hits,
        "numericSingletonUnionHits": numeric_union_hits,
        "carrotsCurrencyHits": carrots_hits,
        "slashCommandHits": slash_cmd_hits,
        "microchipRaidHits": microchip_hits,
        "gameplayExplosionHits": gameplay_explosion_hits,
    }


def build_modules_lua(modules: list[dict[str, Any]]) -> str:
    lines: list[str] = [
        "local __E2E_MODULES: { [string]: () -> any } = {}",
        "local __E2E_MODULE_META: { [string]: { dir: string, name: string, kind: string, rel: string } } = {}",
    ]
    for mod in modules:
        body = strip_directives(mod["path"].read_text(encoding="utf-8"))
        k_lit = to_lua_literal(mod["key"])
        meta_lit = to_lua_literal(
            {
                "dir": mod["dir"],
                "name": mod["name"],
                "kind": mod["kind"],
                "rel": mod["rel"],
            }
        )
        lines.append(f"__E2E_MODULE_META[{k_lit}] = {meta_lit}")
        lines.append(f"__E2E_MODULES[{k_lit}] = function()\n{body}\nend")
    return "\n".join(lines)


def build_bundle(
    tier_num: int,
    verbose: bool,
    project_json: dict[str, Any],
    manifest: dict[str, bool],
    compile_check: dict[str, Any],
    static_scan: dict[str, Any],
    modules_lua: str,
) -> str:
    mock_src = strip_directives((E2E_DIR / "mock_roblox_e2e.luau").read_text(encoding="utf-8"))
    helpers_src = strip_directives((E2E_DIR / "e2e_helpers.luau").read_text(encoding="utf-8"))
    tier_file = TIER_FILES[tier_num][1]
    tier_src = strip_directives((E2E_DIR / tier_file).read_text(encoding="utf-8"))

    parts = [
        "--!nonstrict",
        f"local __E2E_PROJECT_JSON = {to_lua_literal(project_json)}",
        f"local __E2E_FILE_MANIFEST = {to_lua_literal(manifest)}",
        f"local __E2E_COMPILE_CHECK = {to_lua_literal(compile_check)}",
        f"local __E2E_STATIC_SCAN = {to_lua_literal(static_scan)}",
        f"local __E2E_VERBOSE = {'true' if verbose else 'false'}",
        modules_lua,
        "local __rootEnv = getfenv(0)",
        "__rootEnv.__E2E_PROJECT_JSON = __E2E_PROJECT_JSON",
        "__rootEnv.__E2E_FILE_MANIFEST = __E2E_FILE_MANIFEST",
        "__rootEnv.__E2E_COMPILE_CHECK = __E2E_COMPILE_CHECK",
        "__rootEnv.__E2E_STATIC_SCAN = __E2E_STATIC_SCAN",
        "__rootEnv.__E2E_VERBOSE = __E2E_VERBOSE",
        "__rootEnv.__E2E_MODULES = __E2E_MODULES",
        "__rootEnv.__E2E_MODULE_META = __E2E_MODULE_META",
        "local __mockFactory = function()\n" + mock_src + "\nend",
        "__rootEnv.MockEnv = __mockFactory()",
        "local __helpersFactory = function()\n" + helpers_src + "\nend",
        "__rootEnv.E2E = __helpersFactory()",
        "local __tierFn = function()\n" + tier_src + "\nend",
        "__tierFn()",
    ]
    return "\n".join(parts)


SUMMARY_RE = re.compile(
    r"^E2E_TIER_SUMMARY:\s*tier=(\d+)\s+total=(\d+)\s+passed=(\d+)\s+failed=(\d+)\s*$"
)
AREA_RE = re.compile(
    r"^E2E_AREA_SUMMARY:\s*tier=(\d+)\s+area=(.+?)\s+total=(\d+)\s+passed=(\d+)\s+failed=(\d+)\s*$"
)
FEATURES_RE = re.compile(r"^E2E_FEATURES_COVERED:\s*(.*)$")


def _execute_bundle_worker(
    tier_num: int,
    title: str,
    fname: str,
    bundle_path_str: str,
    luau_bin_str: str,
) -> dict[str, Any]:
    """Top-level picklable worker executing a pre-built Luau E2E tier bundle."""
    t_start = time.perf_counter()
    try:
        proc = subprocess.run(
            [luau_bin_str, bundle_path_str],
            capture_output=True,
            text=True,
            timeout=120,
        )
        rc = proc.returncode
        stdout = proc.stdout or ""
        stderr = proc.stderr or ""
    except subprocess.TimeoutExpired:
        return {
            "tier": tier_num,
            "title": title,
            "harness_error": f"TIMEOUT after 120s executing {fname}",
            "total": 0,
            "passed": 0,
            "failed": 0,
            "areas": [],
            "fails": [],
            "passes": [],
            "features": [],
            "elapsed_sec": round(time.perf_counter() - t_start, 2),
        }

    summary = None
    areas: list[dict[str, Any]] = []
    fails: list[str] = []
    passes: list[str] = []
    features: list[str] = []

    for line in stdout.splitlines():
        m_sum = SUMMARY_RE.match(line.strip())
        if m_sum:
            summary = {
                "tier": int(m_sum.group(1)),
                "total": int(m_sum.group(2)),
                "passed": int(m_sum.group(3)),
                "failed": int(m_sum.group(4)),
            }
            continue
        m_area = AREA_RE.match(line.strip())
        if m_area:
            areas.append(
                {
                    "area": m_area.group(2),
                    "total": int(m_area.group(3)),
                    "passed": int(m_area.group(4)),
                    "failed": int(m_area.group(5)),
                }
            )
            continue
        m_feat = FEATURES_RE.match(line.strip())
        if m_feat:
            features = [x.strip() for x in m_feat.group(1).split(",") if x.strip()]
            continue
        if line.startswith("E2E_TEST_FAIL:"):
            fails.append(line[len("E2E_TEST_FAIL:") :].strip())
        elif line.startswith("E2E_TEST_PASS:"):
            passes.append(line[len("E2E_TEST_PASS:") :].strip())

    harness_error = None
    if rc != 0 or summary is None:
        tail_err = (stderr.strip() or "\n".join(stdout.splitlines()[-25:])).strip()
        harness_error = f"Luau VM exited rc={rc} without clean E2E_TIER_SUMMARY.\n{tail_err}"

    return {
        "tier": tier_num,
        "title": title,
        "harness_error": harness_error,
        "total": summary["total"] if summary else 0,
        "passed": summary["passed"] if summary else 0,
        "failed": summary["failed"] if summary else 0,
        "areas": areas,
        "fails": fails,
        "passes": passes,
        "features": features,
        "elapsed_sec": round(time.perf_counter() - t_start, 2),
    }


def execute_tier(
    tier_num: int,
    verbose: bool,
    tmpdir: pathlib.Path,
    project_json: dict[str, Any],
    manifest: dict[str, bool],
    compile_check: dict[str, Any],
    static_scan: dict[str, Any],
    modules_lua: str,
) -> dict[str, Any]:
    title, fname = TIER_FILES[tier_num]
    bundle_text = build_bundle(
        tier_num, verbose, project_json, manifest, compile_check, static_scan, modules_lua
    )
    bundle_path = tmpdir / f"bundle_tier{tier_num}.luau"
    bundle_path.write_text(bundle_text, encoding="utf-8")
    return _execute_bundle_worker(tier_num, title, fname, str(bundle_path), str(LUAU_BIN))


def parse_args(argv: list[str]) -> argparse.Namespace:
    default_workers = max(1, min(4, os.cpu_count() or 1))
    parser = argparse.ArgumentParser(
        prog="run_e2e.py",
        description="Requirement-Driven Opaque-Box 4-Tier E2E Runner (Legends of the Taros).",
    )
    group = parser.add_mutually_exclusive_group()
    group.add_argument(
        "--tier",
        type=int,
        help="Run a single E2E tier (valid values: 1, 2, 3, 4).",
    )
    group.add_argument(
        "--all",
        action="store_true",
        help="Run all 4 E2E tiers concurrently (default if --tier is not given).",
    )
    parser.add_argument(
        "--workers",
        type=int,
        default=default_workers,
        help=f"Max parallel worker processes for tier execution (default: {default_workers}).",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="Print individual PASS lines in addition to FAIL diagnostics.",
    )
    parser.add_argument(
        "--results-json",
        type=str,
        default=None,
        help="Optional path to write structured per-tier/per-tag pass/fail JSON results.",
    )
    args = parser.parse_args(argv)
    if args.tier is not None and args.tier not in TIER_FILES:
        parser.error(
            f"Invalid --tier value {args.tier!r}; valid tiers are: 1, 2, 3, 4."
        )
    if args.workers < 1:
        parser.error(f"Invalid --workers value {args.workers!r}; must be >= 1.")
    return args


def main(argv: list[str] | None = None) -> int:
    wall_start = time.perf_counter()
    args = parse_args(sys.argv[1:] if argv is None else argv)

    if not LUAU_BIN.exists() or not LUAU_COMPILE.exists():
        print(
            f"[E2E_HARNESS_ERROR] Missing Luau CLI binaries at {LUAU_BIN.parent}",
            file=sys.stderr,
        )
        return 1

    tiers = [args.tier] if args.tier is not None else [1, 2, 3, 4]
    max_workers = max(1, min(args.workers, len(tiers)))

    project_json = parse_project_json()
    modules, manifest = collect_modules()
    compile_check = run_compile_checks(modules)
    static_scan = run_static_scans(modules)
    modules_lua = build_modules_lua(modules)

    print("========================================================================")
    print("LEGENDS OF THE TAROS — OPAQUE-BOX E2E SUITE (HEADLESS LUAU VM)")
    print(
        f"Bundled modules: {len(modules)} | luau-compile: "
        f"{compile_check['passedFiles']}/{compile_check['totalFiles']} OK | "
        f"Workers: {max_workers}"
    )
    print("========================================================================")

    results_by_tier: dict[int, dict[str, Any]] = {}
    with tempfile.TemporaryDirectory(prefix="taros_e2e_") as tmp_str:
        tmpdir = pathlib.Path(tmp_str)
        # Pre-write tier bundles inside TemporaryDirectory so worker processes incur zero string-pickling overhead.
        jobs: list[tuple[int, str, str, str, str]] = []
        for t in tiers:
            title, fname = TIER_FILES[t]
            bundle_text = build_bundle(
                t, args.verbose, project_json, manifest, compile_check, static_scan, modules_lua
            )
            bundle_path = tmpdir / f"bundle_tier{t}.luau"
            bundle_path.write_text(bundle_text, encoding="utf-8")
            jobs.append((t, title, fname, str(bundle_path), str(LUAU_BIN)))

        if max_workers > 1 and len(jobs) > 1:
            with concurrent.futures.ProcessPoolExecutor(max_workers=max_workers) as executor:
                future_to_tier = {
                    executor.submit(_execute_bundle_worker, *job): job[0] for job in jobs
                }
                for fut in concurrent.futures.as_completed(future_to_tier):
                    t_num = future_to_tier[fut]
                    try:
                        results_by_tier[t_num] = fut.result()
                    except Exception as exc:
                        title, _ = TIER_FILES[t_num]
                        results_by_tier[t_num] = {
                            "tier": t_num,
                            "title": title,
                            "harness_error": f"Worker exception: {exc}",
                            "total": 0,
                            "passed": 0,
                            "failed": 0,
                            "areas": [],
                            "fails": [],
                            "passes": [],
                            "features": [],
                            "elapsed_sec": 0.0,
                        }
        else:
            for job in jobs:
                results_by_tier[job[0]] = _execute_bundle_worker(*job)

    # Emit tier reports strictly in deterministic order 1 -> 2 -> 3 -> 4.
    results: list[dict[str, Any]] = [results_by_tier[t] for t in tiers]
    for res in results:
        t = res["tier"]
        elapsed_lbl = f" ({res.get('elapsed_sec', 0.0):.2f}s)"
        print(f"\n--- {res['title']}{elapsed_lbl} ---")
        if res["harness_error"]:
            print(f"[E2E_HARNESS_ERROR] Tier {t}: {res['harness_error']}")
            continue

        if args.verbose:
            for p_line in res["passes"]:
                print(f"  [PASS] {p_line}")
        for f_line in res["fails"]:
            print(f"  [FAIL] {f_line}")

        if res["areas"]:
            print("  Per-Area Breakdown:")
            for a in res["areas"]:
                print(
                    f"    {a['area']:<44} "
                    f"total={a['total']:<3} passed={a['passed']:<3} failed={a['failed']:<3}"
                )
        print(
            f"E2E_TIER_SUMMARY: tier={res['tier']} total={res['total']} "
            f"passed={res['passed']} failed={res['failed']}"
        )

    wall_elapsed = time.perf_counter() - wall_start
    print(f"\nTotal E2E wall-clock: {wall_elapsed:.2f}s (workers={max_workers})")

    print("\n========================================================================")
    print("FINAL E2E SUMMARY TABLE")
    print("========================================================================")
    grand_total = 0
    grand_passed = 0
    grand_failed = 0
    harness_errors = 0
    all_features: set[str] = set()

    for r in results:
        if r["harness_error"]:
            harness_errors += 1
            print(f"  Tier {r['tier']}: [E2E_HARNESS_ERROR]")
        else:
            grand_total += r["total"]
            grand_passed += r["passed"]
            grand_failed += r["failed"]
            all_features.update(r["features"])
            status = "PASS" if r["failed"] == 0 else "FAIL"
            print(
                f"  Tier {r['tier']} [{status}]: "
                f"{r['passed']}/{r['total']} passed ({r['failed']} failed)"
            )

    print(
        f"  TOTAL: {grand_passed}/{grand_total} passed, "
        f"{grand_failed} failed, {harness_errors} harness errors"
    )
    if all_features:
        f_tags = sorted(f for f in all_features if f.startswith("F"))
        print(f"  Feature Tags Covered ({len(f_tags)}): {', '.join(f_tags)}")
    print("========================================================================")

    if args.results_json:
        out_path = pathlib.Path(args.results_json)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        tag_stats: dict[str, dict[str, int]] = {}
        tag_re = re.compile(r"\b(F\d+)\b")
        for r in results:
            for p_line in r.get("passes", []):
                for t in set(tag_re.findall(p_line)):
                    st = tag_stats.setdefault(t, {"passed": 0, "failed": 0})
                    st["passed"] += 1
            for f_line in r.get("fails", []):
                for t in set(tag_re.findall(f_line)):
                    st = tag_stats.setdefault(t, {"passed": 0, "failed": 0})
                    st["failed"] += 1
        payload = {
            "modules_bundled": len(modules),
            "compile_passed": compile_check["passedFiles"],
            "compile_total": compile_check["totalFiles"],
            "grand_total": grand_total,
            "passed": grand_passed,
            "failed": grand_failed,
            "harness_errors": harness_errors,
            "features": sorted(all_features),
            "tag_stats": tag_stats,
            "tiers": [
                {
                    "tier": r["tier"],
                    "title": r["title"],
                    "total": r["total"],
                    "passed": r["passed"],
                    "failed": r["failed"],
                    "harness_error": r["harness_error"],
                    "areas": r["areas"],
                    "fails": r["fails"],
                    "passes": r["passes"],
                    "features": r["features"],
                }
                for r in results
            ],
        }
        out_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")

    return 0 if (harness_errors == 0 and grand_failed == 0 and grand_total > 0) else 1


if __name__ == "__main__":
    raise SystemExit(main())
