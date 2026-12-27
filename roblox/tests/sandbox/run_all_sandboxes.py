#!/usr/bin/env python3
"""Unified Headless Luau Sandbox Runner (W1-W6).

Non-destructive: NEVER modifies roblox/src/, zero DataStore writes.
Collects all roblox/src/{shared,shared/Fruits,shared/Pathways,server,client}/*.luau
modules as inline closures so each sandbox test can execute real source code against
its own mocked Roblox globals inside /tmp/luau_bin/luau.
"""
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

SANDBOX_DIR = pathlib.Path(__file__).resolve().parent
ROBLOX_ROOT = SANDBOX_DIR.parents[1]
SRC_ROOT = ROBLOX_ROOT / "src"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
LUAU_COMPILE = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")

DIRECTIVE_RE = re.compile(r"^\s*--!(?:strict|nonstrict|native|optimize[^\n]*)\s*\n", re.MULTILINE)


def strip_directives(src: str) -> str:
    # Remove only leading directive comments so line content stays clean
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
    """Map module leaf name -> (dir_tag, path)."""
    mods: dict[str, tuple[str, pathlib.Path]] = {}
    subdirs = [
        ("shared", SRC_ROOT / "shared"),
        ("Herbs", SRC_ROOT / "shared" / "Herbs"),
        ("Pathways", SRC_ROOT / "shared" / "Pathways"),
        ("server", SRC_ROOT / "server"),
        ("server/World", SRC_ROOT / "server" / "World"),
        ("client", SRC_ROOT / "client"),
        ("client/Tabs", SRC_ROOT / "client" / "Tabs"),
    ]
    for tag, d in subdirs:
        if not d.exists():
            continue
        for p in sorted(d.glob("*.luau")):
            name = p.name
            # Strip trailing .server/.client/.luau for module lookup keys
            if name.endswith(".server.luau"):
                key = name[: -len(".server.luau")]
            elif name.endswith(".client.luau"):
                key = name[: -len(".client.luau")]
            else:
                key = p.stem
            if key not in mods:
                mods[key] = (tag, p)
    return mods


def build_module_table_lua(mods: dict[str, tuple[str, pathlib.Path]]) -> tuple[str, str]:
    chunks = ["local __SANDBOX_MODULES: { [string]: () -> any } = {}"]
    dirs = ["local __SANDBOX_MODULE_DIRS: { [string]: string } = {"]
    for key, (tag, p) in sorted(mods.items()):
        body = strip_directives(p.read_text(encoding="utf-8"))
        # Skip Main.server / Main.client because they are top-level entry scripts
        if key == "Main":
            continue
        chunks.append(f"__SANDBOX_MODULES[{key!r}] = function()\n{body}\nend")
        dirs.append(f"\t[{key!r}] = {tag!r},")
    dirs.append("}")
    return "\n".join(chunks), "\n".join(dirs)


def run_bundled(name: str, harness_path: pathlib.Path, mode: str, mods_lua: str, dirs_lua: str) -> tuple[int, str]:
    harness_src = strip_directives(harness_path.read_text(encoding="utf-8"))
    if mode == "w2":
        # w2 checks getfenv(0).__SANDBOX_REQUIRE(leaf)
        wrapper = f"""--!nonstrict
{mods_lua}
{dirs_lua}
local __env = getfenv(0)
__env.__SANDBOX_MODULES = __SANDBOX_MODULES
__env.__SANDBOX_MODULE_DIRS = __SANDBOX_MODULE_DIRS
local __w2Cache = {{}}
__env.__SANDBOX_REQUIRE = function(leaf)
	if __w2Cache[leaf] ~= nil then return __w2Cache[leaf] end
	local fn = __SANDBOX_MODULES[leaf]
	if fn then
		local prev = __env.script
		local d = __SANDBOX_MODULE_DIRS[leaf]
		__env.script = {{
			Name = leaf,
			Parent = {{
				Name = d,
				WaitForChild = function(_, n) return {{ Name = n, __mockDir = n }} end,
				FindFirstChild = function(_, n) return {{ Name = n, __mockDir = n }} end,
			}},
		}}
		setfenv(fn, __env)
		local res = fn()
		__env.script = prev
		__w2Cache[leaf] = res
		return res
	end
	error("W2 __SANDBOX_REQUIRE missing: " .. tostring(leaf))
end
{harness_src}
"""
    else:
        wrapper = f"""--!nonstrict
{mods_lua}
{dirs_lua}
local __env = getfenv(0)
__env.__SANDBOX_MODULES = __SANDBOX_MODULES
__env.__SANDBOX_MODULE_DIRS = __SANDBOX_MODULE_DIRS
{harness_src}
"""
    with tempfile.NamedTemporaryFile("w", suffix=f"_{name}.luau", prefix="taros_sw_", delete=False, encoding="utf-8") as tf:
        tf.write(wrapper)
        tmp_path = pathlib.Path(tf.name)
    try:
        proc = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True, timeout=60)
        return proc.returncode, (proc.stdout or "") + (proc.stderr or "")
    except subprocess.TimeoutExpired:
        return 124, "TIMEOUT after 60s"
    finally:
        tmp_path.unlink(missing_ok=True)


def main() -> int:
    print("========================================================================")
    print("UNIFIED SANDBOX RUNNER (W1-W6) — Non-Destructive Headless Luau VM")
    print("========================================================================")

    mods = collect_modules()
    mods_lua, dirs_lua = build_module_table_lua(mods)
    results: list[tuple[str, str, int, str]] = []

    # W1: compile check for Studio-runnable scanner
    w1_path = SANDBOX_DIR / "w1_static_scan.luau"
    p1 = subprocess.run([str(LUAU_COMPILE), "--binary", str(w1_path)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    out1 = "COMPILE OK" if p1.returncode == 0 else (p1.stderr or "COMPILE FAIL")
    results.append(("w1_static_scan", "compile", p1.returncode, out1.strip()))

    # W2-W5: bundled headless Luau VM execution
    for label, fname, mode in [
        ("w2_combat_sandbox", "w2_combat_sandbox.luau", "w2"),
        ("w3_powers_sandbox", "w3_powers_sandbox.luau", "direct"),
        ("w4_progression_sandbox", "w4_progression_sandbox.luau", "direct"),
        ("w5_naval_social_sandbox", "w5_naval_social_sandbox.luau", "direct"),
    ]:
        rc, out = run_bundled(label, SANDBOX_DIR / fname, mode, mods_lua, dirs_lua)
        tail = "\n".join([ln for ln in out.splitlines() if ln.strip()][-12:])
        results.append((label, "vm", rc, out))
        status = "PASS" if rc == 0 else "FAIL"
        print(f"\n--- [{status}] {label} (rc={rc}) ---")
        print(tail)

    # W6: live bundled UI/UX runtime layout & interactive audit
    rc6, out6 = run_bundled("w6_ui_ux_audit", SANDBOX_DIR / "w6_ui_ux_audit.luau", "direct", mods_lua, dirs_lua)
    results.append(("w6_ui_ux_audit", "vm", rc6, out6))
    status6 = "PASS" if rc6 == 0 else "FAIL"
    print(f"\n--- [{status6}] w6_ui_ux_audit (rc={rc6}) ---")
    print("\n".join([ln for ln in out6.splitlines() if ln.strip()][-26:]))

    print("\n========================================================================")
    print("SUMMARY TABLE")
    print("========================================================================")
    fails = 0
    for label, kind, rc, _ in results:
        st = "PASS" if rc == 0 else "FAIL"
        if rc != 0:
            fails += 1
        print(f"  [{st}] {label:<26} ({kind}, rc={rc})")
    return 1 if fails > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
