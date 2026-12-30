#!/usr/bin/env python3
"""
headless_check.py — Unified headless CI / local verification runner for Legends of the Taros.

Pure Python 3.10+ stdlib. Works both on Rokit-enabled machines (Rojo, luau-lsp, selene,
stylua, lune) and in lightweight Linux containers with only luau / luau-compile installed.

Emits ONE structured JSON object to stdout:
  {
    "ok": bool,
    "checks": {...},
    "durations": {...},
    "suite_counts": {"passed": int, "failed": int, "total": int, "skipped": bool},
    "metrics": {...},
    "errors": [str, ...]
  }
Exit code: 0 on pass, 1 on fail.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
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
            while (val_buf.count("[") > val_buf.count("]") or val_buf.count("{") > val_buf.count("}")) and i < len(lines):
                val_buf += " " + _strip_toml_comment(lines[i]).strip()
                i += 1
            cur[key] = _parse_toml_val(val_buf)
        return root

    class _TomllibFallback:
        TOMLDecodeError = _TomlDecodeError
        load = staticmethod(_toml_load)

    tomllib = _TomllibFallback()  # type: ignore[assignment]

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
REPO_ROOT = ROBLOX_DIR.parent

ROJO_PROJECTS = (
    "default.project.json",
    "sea1.project.json",
    "sea2.project.json",
    "sea3.project.json",
    "dev.project.json",
)


def _resolve_tool(name: str, env_override: str | None = None) -> Path | None:
    """Resolve a CLI binary from env override, ~/.rokit/bin, /tmp/luau_bin, or PATH (cross-OS)."""
    is_win = os.name == "nt"
    exe_names = [f"{name}.exe", name] if is_win else [name]
    if env_override:
        raw = os.environ.get(env_override)
        if raw:
            p = Path(raw)
            if p.is_file() and (is_win or os.access(p, os.X_OK)):
                return p
    search_dirs = [
        Path.home() / ".rokit" / "bin",
        Path("/tmp/luau_bin"),
    ]
    if is_win:
        local_app = os.environ.get("LOCALAPPDATA")
        if local_app:
            search_dirs.append(Path(local_app) / "Rokit" / "bin")
    for base_dir in search_dirs:
        for exe in exe_names:
            cand = base_dir / exe
            if cand.is_file() and (is_win or os.access(cand, os.X_OK)):
                return cand
    for exe in exe_names:
        found = shutil.which(exe)
        if found:
            return Path(found)
    return None


def _run_capture(
    cmd: list[str],
    cwd: Path,
    env: dict[str, str] | None = None,
    timeout: int = 600,
    discard_stdout: bool = False,
) -> tuple[int, str, str, float]:
    t0 = time.monotonic()
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(cwd),
            env=env,
            stdout=subprocess.DEVNULL if discard_stdout else subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        return proc.returncode, proc.stdout or "", proc.stderr or "", time.monotonic() - t0
    except subprocess.TimeoutExpired:
        return 124, "", f"Command timed out after {timeout}s: {' '.join(cmd)}", time.monotonic() - t0
    except OSError as exc:
        return 127, "", str(exc), time.monotonic() - t0


def _collect_paths(node: Any, out: list[str]) -> None:
    if isinstance(node, dict):
        if "$path" in node and isinstance(node["$path"], str):
            out.append(node["$path"])
        for val in node.values():
            _collect_paths(val, out)
    elif isinstance(node, list):
        for item in node:
            _collect_paths(item, out)


def _validate_rojo_json(project_path: Path) -> list[str]:
    errs: list[str] = []
    if not project_path.is_file():
        return [f"Missing Rojo descriptor: {project_path.relative_to(REPO_ROOT)}"]
    try:
        data = json.loads(project_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"Invalid JSON in {project_path.name}: {exc}"]
    if not isinstance(data, dict):
        return [f"{project_path.name}: root must be a JSON object"]
    if not isinstance(data.get("name"), str) or not data["name"].strip():
        errs.append(f"{project_path.name}: missing or empty 'name'")
    tree = data.get("tree")
    if not isinstance(tree, dict) or tree.get("$className") != "DataModel":
        errs.append(f"{project_path.name}: tree.$className must be 'DataModel'")
    rel_paths: list[str] = []
    _collect_paths(tree, rel_paths)
    for rel in rel_paths:
        target = (project_path.parent / rel).resolve()
        if not target.exists():
            errs.append(f"{project_path.name}: $path target does not exist: {rel}")
    return errs


def _count_loc(path: Path) -> int:
    try:
        with path.open("rb") as fh:
            return sum(1 for _ in fh)
    except OSError:
        return 0


def _measure_metrics() -> dict[str, Any]:
    subtrees: dict[str, dict[str, int]] = {}
    src_dir = ROBLOX_DIR / "src"
    src_files = 0
    src_loc = 0
    if src_dir.is_dir():
        for child in sorted(src_dir.iterdir()):
            if child.is_dir():
                luau_files = sorted(child.rglob("*.luau"))
                loc = sum(_count_loc(p) for p in luau_files)
                subtrees[child.name] = {"files": len(luau_files), "loc": loc}
                src_files += len(luau_files)
                src_loc += loc
        for top_file in sorted(src_dir.glob("*.luau")):
            src_files += 1
            src_loc += _count_loc(top_file)

    dev_dir = ROBLOX_DIR / "dev_tools"
    dev_luau = sorted(dev_dir.rglob("*.luau")) if dev_dir.is_dir() else []
    dev_loc = sum(_count_loc(p) for p in dev_luau)

    tests_dir = ROBLOX_DIR / "tests"
    test_luau = sorted(tests_dir.rglob("*.luau")) if tests_dir.is_dir() else []
    test_py = sorted(tests_dir.rglob("*.py")) if tests_dir.is_dir() else []
    test_luau_loc = sum(_count_loc(p) for p in test_luau)
    test_py_loc = sum(_count_loc(p) for p in test_py)

    return {
        "src_files": src_files,
        "src_loc": src_loc,
        "dev_tools_files": len(dev_luau),
        "dev_tools_loc": dev_loc,
        "tests_files": len(test_luau) + len(test_py),
        "tests_loc": test_luau_loc + test_py_loc,
        "tests_luau_files": len(test_luau),
        "tests_luau_loc": test_luau_loc,
        "tests_py_files": len(test_py),
        "tests_py_loc": test_py_loc,
        "subtrees": subtrees,
    }


def _compile_luau_files(luac_bin: Path, files: list[Path]) -> tuple[list[str], float]:
    t0 = time.monotonic()
    errs: list[str] = []
    for fp in files:
        rc, stdout, stderr, _ = _run_capture(
            [str(luac_bin), "--binary", str(fp)],
            REPO_ROOT,
            timeout=30,
            discard_stdout=True,
        )
        if rc != 0:
            msg = (stderr or stdout).strip().splitlines()
            detail = msg[0] if msg else f"exit {rc}"
            errs.append(f"luau-compile failed: {fp.relative_to(REPO_ROOT)}: {detail}")
    return errs, time.monotonic() - t0


def _check_toml_configs(errors: list[str]) -> dict[str, Any]:
    details: dict[str, Any] = {}
    all_ok = True
    for name in ("rokit.toml", "asphalt.toml", "selene.toml"):
        fp = ROBLOX_DIR / name
        if not fp.is_file():
            details[name] = "missing"
            errors.append(f"Missing config: roblox/{name}")
            all_ok = False
            continue
        try:
            with fp.open("rb") as fh:
                parsed = tomllib.load(fh)
            details[name] = {"ok": True, "sections": sorted(parsed.keys())}
        except (OSError, tomllib.TOMLDecodeError) as exc:
            details[name] = {"ok": False, "error": str(exc)}
            errors.append(f"Invalid TOML in roblox/{name}: {exc}")
            all_ok = False
    return {"status": "passed" if all_ok else "failed", "files": details}


def _check_rojo_and_compile(
    rojo_bin: Path | None,
    luac_bin: Path | None,
    errors: list[str],
) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    json_errs: list[str] = []
    validated: list[str] = []
    for name in ROJO_PROJECTS:
        proj_path = ROBLOX_DIR / name
        errs = _validate_rojo_json(proj_path)
        if errs:
            json_errs.extend(errs)
        else:
            validated.append(name)

    if json_errs:
        errors.extend(json_errs)

    if rojo_bin is not None:
        build_dir = ROBLOX_DIR / "build"
        build_dir.mkdir(parents=True, exist_ok=True)
        built: list[str] = []
        build_errs: list[str] = []

        sm_out = ROBLOX_DIR / "sourcemap.json"
        sm_rc, _, sm_stderr, _ = _run_capture(
            [str(rojo_bin), "sourcemap", "dev.project.json", "--output", str(sm_out)],
            ROBLOX_DIR,
            timeout=120,
        )
        if sm_rc != 0:
            build_errs.append(f"rojo sourcemap failed: {sm_stderr.strip()}")

        for name in ROJO_PROJECTS:
            stem = name.replace(".project.json", "")
            out_rbxl = build_dir / f"{stem}.rbxl"
            rc, _, stderr, _ = _run_capture(
                [str(rojo_bin), "build", name, "--output", str(out_rbxl)],
                ROBLOX_DIR,
                timeout=120,
            )
            if rc != 0:
                build_errs.append(f"rojo build {name} failed: {stderr.strip()}")
            else:
                built.append(f"roblox/build/{stem}.rbxl")

        if build_errs:
            errors.extend(build_errs)

        ok = not json_errs and not build_errs
        return (
            {
                "status": "passed" if ok else "failed",
                "mode": "rojo_full",
                "tool": str(rojo_bin),
                "descriptors_validated": validated,
                "sourcemap": "roblox/sourcemap.json" if sm_rc == 0 else None,
                "built_rbxl": built,
                "error_count": len(json_errs) + len(build_errs),
            },
            time.monotonic() - t0,
        )

    # Fallback mode when rojo is unavailable in lightweight headless container.
    if luac_bin is None:
        errors.append("Neither rojo nor luau-compile is installed")
        return (
            {
                "status": "failed",
                "mode": "fallback_luau_compile",
                "tool": None,
                "descriptors_validated": validated,
                "compiled_files": 0,
                "error_count": len(json_errs) + 1,
            },
            time.monotonic() - t0,
        )

    src_files = sorted((ROBLOX_DIR / "src").rglob("*.luau")) if (ROBLOX_DIR / "src").is_dir() else []
    dev_files = sorted((ROBLOX_DIR / "dev_tools").rglob("*.luau")) if (ROBLOX_DIR / "dev_tools").is_dir() else []
    all_files = src_files + dev_files
    compile_errs, _ = _compile_luau_files(luac_bin, all_files)
    if compile_errs:
        errors.extend(compile_errs)

    ok = not json_errs and not compile_errs
    return (
        {
            "status": "passed" if ok else "failed",
            "mode": "fallback_luau_compile",
            "tool": str(luac_bin),
            "descriptors_validated": validated,
            "descriptors_total": len(ROJO_PROJECTS),
            "compiled_files": len(all_files) - len(compile_errs),
            "compiled_total": len(all_files),
            "error_count": len(json_errs) + len(compile_errs),
        },
        time.monotonic() - t0,
    )


def _check_bedrock_config(luac_bin: Path | None, errors: list[str]) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    cfg = ROBLOX_DIR / "bedrock.config.luau"
    if not cfg.is_file():
        errors.append("Missing roblox/bedrock.config.luau")
        return {"status": "failed", "error": "missing"}, time.monotonic() - t0
    if luac_bin is None:
        return {"status": "skipped_missing", "tool": "luau-compile"}, time.monotonic() - t0
    rc, stdout, stderr, _ = _run_capture(
        [str(luac_bin), "--binary", str(cfg)],
        REPO_ROOT,
        timeout=30,
        discard_stdout=True,
    )
    if rc != 0:
        detail = (stderr or stdout).strip()
        errors.append(f"bedrock.config.luau compile failed: {detail}")
        return {"status": "failed", "tool": str(luac_bin), "error": detail}, time.monotonic() - t0
    return {"status": "passed", "tool": str(luac_bin)}, time.monotonic() - t0


def _find_global_types() -> Path | None:
    for cand in (
        ROBLOX_DIR / ".cache" / "types" / "globalTypes.d.luau",
        ROBLOX_DIR / "globalTypes.d.luau",
        ROBLOX_DIR / ".luau-lsp" / "globalTypes.d.luau",
        REPO_ROOT / "globalTypes.d.luau",
    ):
        if cand.is_file():
            return cand
    return None


def _check_luau_lsp(luau_lsp_bin: Path | None, errors: list[str]) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    if luau_lsp_bin is None:
        return {"status": "skipped_missing", "tool": "luau-lsp"}, time.monotonic() - t0
    global_types = _find_global_types()
    if global_types is None:
        return (
            {
                "status": "skipped_missing_global_types",
                "tool": str(luau_lsp_bin),
                "note": "globalTypes.d.luau not found; skipping luau-lsp analyze",
            },
            time.monotonic() - t0,
        )
    cmd = [
        str(luau_lsp_bin),
        "analyze",
        f"--definitions:@roblox={global_types}",
    ]
    sourcemap = ROBLOX_DIR / "sourcemap.json"
    if sourcemap.is_file():
        cmd.append(f"--sourcemap={sourcemap}")
    cmd.extend(["src", "dev_tools"])
    rc, stdout, stderr, dt = _run_capture(cmd, ROBLOX_DIR, timeout=180)
    if rc != 0:
        lines = [ln for ln in (stdout + stderr).strip().splitlines() if ln.strip()]
        tail = "\n".join(lines[-15:])
        errors.append(f"luau-lsp analyze failed (rc={rc}, lines={len(lines)})")
        return {
            "status": "failed",
            "tool": str(luau_lsp_bin),
            "definitions": str(global_types),
            "sourcemap": str(sourcemap) if sourcemap.is_file() else None,
            "returncode": rc,
            "line_count": len(lines),
            "tail": tail,
        }, dt
    return {
        "status": "passed",
        "tool": str(luau_lsp_bin),
        "definitions": str(global_types),
        "sourcemap": str(sourcemap) if sourcemap.is_file() else None,
    }, dt


def _check_selene(selene_bin: Path | None, errors: list[str]) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    if selene_bin is None:
        return {"status": "skipped_missing", "tool": "selene"}, time.monotonic() - t0
    rc, stdout, stderr, dt = _run_capture([str(selene_bin), "src", "dev_tools"], ROBLOX_DIR, timeout=120)
    if rc != 0:
        lines = [ln for ln in (stdout + stderr).strip().splitlines() if ln.strip()]
        tail = "\n".join(lines[-15:])
        errors.append(f"selene failed (rc={rc})")
        return {"status": "failed", "tool": str(selene_bin), "returncode": rc, "tail": tail}, dt
    return {"status": "passed", "tool": str(selene_bin), "config": "roblox/selene.toml"}, dt


def _check_stylua(stylua_bin: Path | None, errors: list[str]) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    if stylua_bin is None:
        return {"status": "skipped_missing", "tool": "stylua"}, time.monotonic() - t0
    rc, stdout, stderr, dt = _run_capture([str(stylua_bin), "--check", "src", "dev_tools"], ROBLOX_DIR, timeout=120)
    if rc != 0:
        lines = [ln for ln in (stdout + stderr).strip().splitlines() if ln.strip()]
        tail = "\n".join(lines[-15:])
        errors.append(f"stylua --check failed (rc={rc})")
        return {"status": "failed", "tool": str(stylua_bin), "returncode": rc, "tail": tail}, dt
    return {"status": "passed", "tool": str(stylua_bin)}, dt


def _check_max_loc(errors: list[str], limit: int = 1200) -> tuple[dict[str, Any], float]:
    t0 = time.monotonic()
    offenders: list[dict[str, Any]] = []
    scanned = 0
    for root_name in ("src", "dev_tools"):
        root = ROBLOX_DIR / root_name
        if not root.is_dir():
            continue
        for fp in sorted(root.rglob("*.luau")):
            scanned += 1
            loc = _count_loc(fp)
            if loc >= limit:
                rel = str(fp.relative_to(REPO_ROOT))
                offenders.append({"file": rel, "loc": loc})
    offenders.sort(key=lambda item: item["loc"], reverse=True)
    if offenders:
        errors.append(f"{len(offenders)} Luau files >= {limit} LOC (top: {offenders[0]['file']}={offenders[0]['loc']})")
    return (
        {
            "status": "passed" if not offenders else "failed",
            "limit": limit,
            "scanned_files": scanned,
            "offender_count": len(offenders),
            "offenders": offenders,
        },
        time.monotonic() - t0,
    )


def _run_test_suites(skip_tests: bool, luau_bin: Path | None, luac_bin: Path | None, errors: list[str]) -> tuple[dict[str, Any], dict[str, Any], float]:
    if skip_tests:
        return (
            {"status": "skipped", "reason": "--skip-tests"},
            {"passed": 0, "failed": 0, "total": 0, "skipped": True},
            0.0,
        )
    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    if luau_bin is not None:
        env["LUAU_BIN"] = str(luau_bin)
    if luac_bin is not None:
        env["LUAU_COMPILE_BIN"] = str(luac_bin)

    runner = ROBLOX_DIR / "tests" / "run_all_tests.py"
    rc, stdout, stderr, dt = _run_capture([sys.executable, str(runner)], REPO_ROOT, env=env, timeout=900)
    combined = stdout + stderr
    m = re.search(r"OVERALL SUMMARY:\s*(\d+)/(\d+)\s+suites passed", combined)
    if m:
        passed = int(m.group(1))
        total = int(m.group(2))
        failed = total - passed
    else:
        passed = 0
        total = 0
        failed = 0 if rc == 0 else 1

    if rc != 0:
        errors.append(f"run_all_tests.py failed (rc={rc}, passed={passed}/{total})")
    counts = {"passed": passed, "failed": failed, "total": total, "skipped": False}
    check = {
        "status": "passed" if rc == 0 else "failed",
        "returncode": rc,
        "runner": "roblox/tests/run_all_tests.py",
    }
    return check, counts, dt


def main() -> int:
    parser = argparse.ArgumentParser(description="Headless CI/local verification for Legends of the Taros.")
    parser.add_argument(
        "--skip-tests",
        action="store_true",
        help="Skip executing roblox/tests/run_all_tests.py (validate descriptors, configs, and compile only).",
    )
    args = parser.parse_args()

    overall_t0 = time.monotonic()
    errors: list[str] = []
    checks: dict[str, Any] = {}
    durations: dict[str, float] = {}

    luau_bin = _resolve_tool("luau", "LUAU_BIN")
    luac_bin = _resolve_tool("luau-compile", "LUAU_COMPILE_BIN")
    rojo_bin = _resolve_tool("rojo", "ROJO_BIN")
    luau_lsp_bin = _resolve_tool("luau-lsp", "LUAU_LSP_BIN")
    selene_bin = _resolve_tool("selene", "SELENE_BIN")
    stylua_bin = _resolve_tool("stylua", "STYLUA_BIN")
    lune_bin = _resolve_tool("lune", "LUNE_BIN")

    checks["toolchain"] = {
        "luau": str(luau_bin) if luau_bin else None,
        "luau_compile": str(luac_bin) if luac_bin else None,
        "rojo": str(rojo_bin) if rojo_bin else None,
        "luau_lsp": str(luau_lsp_bin) if luau_lsp_bin else None,
        "selene": str(selene_bin) if selene_bin else None,
        "stylua": str(stylua_bin) if stylua_bin else None,
        "lune": str(lune_bin) if lune_bin else None,
    }

    t_toml = time.monotonic()
    checks["configs_toml"] = _check_toml_configs(errors)
    durations["configs_toml"] = round(time.monotonic() - t_toml, 4)

    checks["bedrock_config"], dt_bedrock = _check_bedrock_config(luac_bin, errors)
    durations["bedrock_config"] = round(dt_bedrock, 4)

    checks["rojo_and_compile"], dt_rojo = _check_rojo_and_compile(rojo_bin, luac_bin, errors)
    durations["rojo_and_compile"] = round(dt_rojo, 4)

    checks["max_loc_1200"], dt_loc = _check_max_loc(errors, limit=1200)
    durations["max_loc_1200"] = round(dt_loc, 4)

    checks["luau_lsp"], dt_lsp = _check_luau_lsp(luau_lsp_bin, errors)
    durations["luau_lsp"] = round(dt_lsp, 4)

    checks["selene"], dt_selene = _check_selene(selene_bin, errors)
    durations["selene"] = round(dt_selene, 4)

    checks["stylua"], dt_stylua = _check_stylua(stylua_bin, errors)
    durations["stylua"] = round(dt_stylua, 4)

    checks["test_suites"], suite_counts, dt_tests = _run_test_suites(args.skip_tests, luau_bin, luac_bin, errors)
    durations["test_suites"] = round(dt_tests, 4)

    t_metrics = time.monotonic()
    metrics = _measure_metrics()
    durations["metrics"] = round(time.monotonic() - t_metrics, 4)
    durations["total_sec"] = round(time.monotonic() - overall_t0, 4)

    payload: dict[str, Any] = {
        "ok": len(errors) == 0,
        "checks": checks,
        "durations": durations,
        "suite_counts": suite_counts,
        "metrics": metrics,
        "errors": errors,
    }
    sys.stdout.write(json.dumps(payload, indent=2) + "\n")
    return 0 if payload["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
