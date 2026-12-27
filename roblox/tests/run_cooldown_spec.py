#!/usr/bin/env python3
"""Headless Luau runner for roblox/tests/AbilityCooldownService.spec.luau."""
from __future__ import annotations

import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> pathlib.Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return pathlib.Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return pathlib.Path(found)
    return pathlib.Path(fallback)

TESTS_DIR = pathlib.Path(__file__).resolve().parent
SRC_ROOT = TESTS_DIR.parent / "src"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")


def strip_directives(src: str) -> str:
    lines = src.splitlines(keepends=True)
    out = []
    header = True
    for ln in lines:
        if header and re.match(r"^\s*--!(?:strict|nonstrict|native|optimize)", ln):
            continue
        if header and ln.strip() == "":
            continue
        header = False
        out.append(ln)
    return "".join(out)


def collect_modules() -> dict[str, tuple[str, pathlib.Path]]:
    mods: dict[str, tuple[str, pathlib.Path]] = {}
    for tag, d in [
        ("shared", SRC_ROOT / "shared"),
        ("Pathways", SRC_ROOT / "shared" / "Pathways"),
        ("server", SRC_ROOT / "server"),
    ]:
        if not d.exists():
            continue
        for p in sorted(d.glob("*.luau")):
            key = p.stem
            if key == "Main":
                continue
            mods[key] = (tag, p)
    return mods


def main() -> int:
    mods = collect_modules()
    chunks = ["local __SANDBOX_MODULES = {}"]
    dirs = ["local __SANDBOX_MODULE_DIRS = {"]
    needed = {
        "CombatConfig",
        "CooldownConfig",
        "CooldownCalculator",
        "DevArsenalConfig",
        "BinaryPacketCodec",
        "BoundRelicRegistry",
        "RemoteSanitizer",
        "PathwayRegistry",
        "Pathways_01_10",
        "Pathways_11_20",
        "Pathways_21_30",
        "AdminWhitelist",
        "AdminRBACService",
        "TelemetryService",
        "AllyService",
        "PresenceSuppressionService",
        "AbilityCooldownService",
    }
    for key in sorted(needed):
        tag, p = mods[key]
        body = strip_directives(p.read_text(encoding="utf-8"))
        chunks.append(f"__SANDBOX_MODULES[{key!r}] = function()\n{body}\nend")
        dirs.append(f"\t[{key!r}] = {tag!r},")
    dirs.append("}")

    spec_src = strip_directives((TESTS_DIR / "AbilityCooldownService.spec.luau").read_text(encoding="utf-8"))
    bundle = f"""--!nonstrict
{chr(10).join(chunks)}
{chr(10).join(dirs)}
local __env = getfenv(0)
__env.__SANDBOX_MODULES = __SANDBOX_MODULES
__env.__SANDBOX_MODULE_DIRS = __SANDBOX_MODULE_DIRS
{spec_src}
"""
    with tempfile.NamedTemporaryFile("w", suffix="_cooldown_spec.luau", prefix="taros_cd_", delete=False, encoding="utf-8") as tf:
        tf.write(bundle)
        tmp_path = pathlib.Path(tf.name)
    try:
        proc = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True, timeout=30)
        print(proc.stdout, end="")
        if proc.stderr:
            print(proc.stderr, end="", file=sys.stderr)
        return proc.returncode
    finally:
        tmp_path.unlink(missing_ok=True)


if __name__ == "__main__":
    sys.exit(main())
