#!/usr/bin/env python3
"""
build_all_places.py — Builds all 5 Rojo .rbxl place binaries + sourcemap.json.

Cross-platform (Linux / macOS / Windows). Resolves `rojo` from ROJO_BIN,
~/.rokit/bin, or PATH. Emits structured JSON to stdout on --json.

Places built into roblox/build/:
  - default.rbxl
  - sea1.rbxl
  - sea2.rbxl
  - sea3.rbxl
  - dev.rbxl
"""

from __future__ import annotations

import argparse
import json
import os
import platform
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
BUILD_DIR = ROBLOX_DIR / "build"

PROJECTS = (
    "default.project.json",
    "sea1.project.json",
    "sea2.project.json",
    "sea3.project.json",
    "dev.project.json",
)


def _exe_names(base: str) -> list[str]:
    if platform.system().lower().startswith("win") or os.name == "nt":
        return [f"{base}.exe", base]
    return [base]


def resolve_rojo() -> Path | None:
    env_raw = os.environ.get("ROJO_BIN")
    if env_raw:
        p = Path(env_raw)
        if p.is_file():
            return p
    for name in _exe_names("rojo"):
        cand = Path.home() / ".rokit" / "bin" / name
        if cand.is_file() and (os.name == "nt" or os.access(cand, os.X_OK)):
            return cand
        found = shutil.which(name)
        if found:
            return Path(found)
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Build all 5 Legends of the Taros .rbxl places.")
    parser.add_argument("--json", action="store_true", help="Emit JSON result summary to stdout.")
    parser.add_argument("--no-sourcemap", action="store_true", help="Skip generating roblox/sourcemap.json.")
    parser.add_argument("--out-dir", type=Path, default=BUILD_DIR, help="Output directory for .rbxl files.")
    args = parser.parse_args()

    rojo_bin = resolve_rojo()
    if rojo_bin is None:
        msg = "rojo binary not found (checked ROJO_BIN, ~/.rokit/bin, PATH)"
        if args.json:
            print(json.dumps({"ok": False, "error": msg, "built": []}, indent=2))
        else:
            print(f"ERROR: {msg}", file=sys.stderr)
        return 2

    out_dir: Path = args.out_dir.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    t0 = time.monotonic()
    errors: list[str] = []
    built: list[dict[str, Any]] = []
    sourcemap_info: dict[str, Any] | None = None

    if not args.no_sourcemap:
        sm_path = ROBLOX_DIR / "sourcemap.json"
        st = time.monotonic()
        proc = subprocess.run(
            [str(rojo_bin), "sourcemap", "default.project.json", "--output", str(sm_path)],
            cwd=str(ROBLOX_DIR),
            capture_output=True,
            text=True,
            timeout=120,
        )
        dt = time.monotonic() - st
        if proc.returncode == 0 and sm_path.is_file():
            sourcemap_info = {
                "path": str(sm_path.relative_to(ROBLOX_DIR.parent)),
                "bytes": sm_path.stat().st_size,
                "duration_sec": round(dt, 3),
            }
        else:
            errors.append(f"rojo sourcemap failed (rc={proc.returncode}): {(proc.stderr or proc.stdout).strip()}")

    for proj in PROJECTS:
        proj_path = ROBLOX_DIR / proj
        stem = proj.replace(".project.json", "")
        rbxl_path = out_dir / f"{stem}.rbxl"
        if not proj_path.is_file():
            errors.append(f"Missing project descriptor: {proj}")
            continue
        pt0 = time.monotonic()
        proc = subprocess.run(
            [str(rojo_bin), "build", proj, "--output", str(rbxl_path)],
            cwd=str(ROBLOX_DIR),
            capture_output=True,
            text=True,
            timeout=180,
        )
        dt = time.monotonic() - pt0
        if proc.returncode == 0 and rbxl_path.is_file():
            size_bytes = rbxl_path.stat().st_size
            built.append(
                {
                    "project": proj,
                    "output": str(rbxl_path),
                    "bytes": size_bytes,
                    "duration_sec": round(dt, 3),
                }
            )
            if not args.json:
                print(f"  [OK] {stem}.rbxl ({size_bytes:,} bytes, {dt:.2f}s)")
        else:
            err_msg = (proc.stderr or proc.stdout).strip().splitlines()
            detail = err_msg[-1] if err_msg else f"rc={proc.returncode}"
            errors.append(f"rojo build {proj} failed: {detail}")
            if not args.json:
                print(f"  [FAIL] {proj}: {detail}", file=sys.stderr)

    ver_proc = subprocess.run([str(rojo_bin), "--version"], capture_output=True, text=True, timeout=15)
    rojo_version = (ver_proc.stdout or ver_proc.stderr).strip().splitlines()[0] if ver_proc.returncode == 0 else "unknown"

    payload: dict[str, Any] = {
        "ok": len(errors) == 0 and len(built) == len(PROJECTS),
        "rojo_bin": str(rojo_bin),
        "rojo_version": rojo_version,
        "sourcemap": sourcemap_info,
        "built_count": len(built),
        "expected_count": len(PROJECTS),
        "built": built,
        "duration_sec": round(time.monotonic() - t0, 3),
        "errors": errors,
    }
    if args.json:
        print(json.dumps(payload, indent=2))
    else:
        print(f"\nBuilt {len(built)}/{len(PROJECTS)} places with {rojo_version} in {payload['duration_sec']:.2f}s.")
        if errors:
            for e in errors:
                print(f"  ERROR: {e}", file=sys.stderr)
    return 0 if payload["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
