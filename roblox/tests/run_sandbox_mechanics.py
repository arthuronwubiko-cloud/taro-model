#!/usr/bin/env python3
"""Bundles live roblox/src/shared/*.luau modules + Roblox mock shim + tests/sandbox_mechanics_test.luau
and executes the bundle inside the real Luau VM binary (/tmp/luau_bin/luau).
Zero modifications to roblox/src/.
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

ROOT = pathlib.Path(__file__).resolve().parents[1]
SRC_SHARED = ROOT / "src" / "shared"
SRC_TRADING = ROOT / "src" / "server" / "TradingService.luau"
TEST_FILE = ROOT / "tests" / "sandbox_mechanics_test.luau"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")

MODULE_MAP = {
    "StatConfig": SRC_SHARED / "StatConfig.luau",
    "MobScalingFormula": SRC_SHARED / "MobScalingFormula.luau",
    "CombatConfig": SRC_SHARED / "CombatConfig.luau",
    "DevilFruitTypes": SRC_SHARED / "Fruits" / "DevilFruitTypes.luau",
    "Fruits_Common_Uncommon": SRC_SHARED / "Fruits" / "Fruits_Common_Uncommon.luau",
    "Fruits_Rare": SRC_SHARED / "Fruits" / "Fruits_Rare.luau",
    "Fruits_Legendary_Mythical": SRC_SHARED / "Fruits" / "Fruits_Legendary_Mythical.luau",
    "DevilFruitRegistry": SRC_SHARED / "Fruits" / "DevilFruitRegistry.luau",
    "Pathways_01_10": SRC_SHARED / "Pathways" / "Pathways_01_10.luau",
    "Pathways_11_20": SRC_SHARED / "Pathways" / "Pathways_11_20.luau",
    "Pathways_21_30": SRC_SHARED / "Pathways" / "Pathways_21_30.luau",
    "PathwayRegistry": SRC_SHARED / "Pathways" / "PathwayRegistry.luau",
    "NavalTypes": SRC_SHARED / "NavalTypes.luau",
    "NavalVesselRegistry": SRC_SHARED / "NavalVesselRegistry.luau",
    "Islands": SRC_SHARED / "Islands.luau",
    "SeaWeatherConfig": SRC_SHARED / "SeaWeatherConfig.luau",
    "GerstnerWaveField": SRC_SHARED / "GerstnerWaveField.luau",
    "WaveMath": SRC_SHARED / "WaveMath.luau",
    "WeaponsCatalog": SRC_SHARED / "WeaponsCatalog.luau",
    "TingenHarborGrapple": SRC_SHARED / "TingenHarborGrapple.luau",
    "AccessoriesAndPassives": SRC_SHARED / "AccessoriesAndPassives.luau",
    "TitleRegistry": SRC_SHARED / "TitleRegistry.luau",
    "PbrPalette": SRC_SHARED / "PbrPalette.luau",
    "GamepadComfortConfig": SRC_SHARED / "GamepadComfortConfig.luau",
    "ProfileSchema_v2": SRC_SHARED / "ProfileSchema_v2.luau",
    "MasteryConfig": SRC_SHARED / "MasteryConfig.luau",
    "CombatStyleRegistry": SRC_SHARED / "CombatStyleRegistry.luau",
    "QuestAndAlchemyTypes": SRC_SHARED / "QuestAndAlchemyTypes.luau",
    "PathwaySanctumConfig": SRC_SHARED / "PathwaySanctumConfig.luau",
    "PotionRegistry": SRC_SHARED / "PotionRegistry.luau",
    "QuestGiverAtlas": SRC_SHARED / "QuestGiverAtlas.luau",
    "DevArsenalConfig": SRC_SHARED / "DevArsenalConfig.luau",
    "RaceRegistry": SRC_SHARED / "RaceRegistry.luau",
    "BossAccessoryRegistry": SRC_SHARED / "BossAccessoryRegistry.luau",
    "SealedRelicRegistry": SRC_SHARED / "SealedRelicRegistry.luau",
    "SealedArtifactRegistry": SRC_SHARED / "SealedArtifactRegistry.luau",
    "ItemEffectCatalog": SRC_SHARED / "ItemEffectCatalog.luau",
    "EquipmentStatAggregator": SRC_SHARED / "EquipmentStatAggregator.luau",
    "BossArchetypeConfig": SRC_SHARED / "BossArchetypeConfig.luau",
    "SecretOrderConfig": SRC_SHARED / "SecretOrderConfig.luau",
    "DiscoveryCodexConfig": SRC_SHARED / "DiscoveryCodexConfig.luau",
}

ROBLOX_SHIM = r"""
-- Lightweight Roblox mock shim for headless Luau VM execution
local function makeColor3(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, {
		__index = {
			Lerp = function(self, other, alpha)
				local a = math.clamp(alpha or 0, 0, 1)
				return makeColor3(
					self.R + (other.R - self.R) * a,
					self.G + (other.G - self.G) * a,
					self.B + (other.B - self.B) * a
				)
			end,
		},
		__tostring = function(self)
			return string.format("Color3(%.3f, %.3f, %.3f)", self.R, self.G, self.B)
		end,
	})
end
Color3 = {
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
}

local Vector3MT
Vector3MT = {
	__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, Vector3MT) end,
	__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, Vector3MT) end,
	__mul = function(a, b)
		if type(b) == "number" then
			return setmetatable({ X = a.X * b, Y = a.Y * b, Z = a.Z * b }, Vector3MT)
		end
		return setmetatable({ X = b.X * a, Y = b.Y * a, Z = b.Z * a }, Vector3MT)
	end,
	__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m == 0 then return setmetatable({ X = 0, Y = 0, Z = 0 }, Vector3MT) end
			return setmetatable({ X = self.X / m, Y = self.Y / m, Z = self.Z / m }, Vector3MT)
		end
		return nil
	end,
}
Vector3 = {
	new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3MT) end,
}
CFrame = {
	new = function(x, y, z) return { Position = Vector3.new(x or 0, y or 0, z or 0) } end,
}
local enumMT = { __index = function(self, k) local v = { Name = k }; rawset(self, k, v); return v end }
Enum = setmetatable({}, { __index = function(self, k) local sub = setmetatable({}, enumMT); rawset(self, k, sub); return sub end })

local fakeScriptParent
fakeScriptParent = {
	WaitForChild = function(_, name)
		if name == "Shared" or name == "Fruits" or name == "Pathways" then
			return fakeScriptParent
		end
		return name
	end,
	FindFirstChild = function(_, name)
		if name == "Shared" or name == "Fruits" or name == "Pathways" then
			return fakeScriptParent
		end
		return name
	end,
}
script = { Parent = fakeScriptParent }
Workspace = { GetServerTimeNow = function() return os.clock() end, GetDescendants = function() return {} end, GetAttribute = function() return nil end }
local _origType = type
function typeof(x)
	return _origType(x)
end
Players = { GetPlayerByUserId = function() return nil end, GetPlayers = function() return {} end }
ReplicatedStorage = {
	WaitForChild = function(_, name)
		if name == "Shared" or name == "Fruits" or name == "Pathways" then
			return fakeScriptParent
		end
		return name
	end,
}
MaterialService = { FindFirstChild = function() return nil end }
game = {
	GetService = function(_, name)
		if name == "Workspace" then return Workspace end
		if name == "Players" then return Players end
		if name == "ReplicatedStorage" then return ReplicatedStorage end
		if name == "MaterialService" then return MaterialService end
		return {}
	end,
}
tick = function() return os.clock() end
task = { spawn = function(fn, ...) return fn(...) end, delay = function(_, fn, ...) return fn(...) end, wait = function() end }

local __SANDBOX_MODULES = {}
local __SANDBOX_CACHE = {}
__SANDBOX_REQUIRE = function(name)
	local key = tostring(name)
	if __SANDBOX_CACHE[key] ~= nil then
		return __SANDBOX_CACHE[key]
	end
	local loader = __SANDBOX_MODULES[key]
	if not loader then
		error("Sandbox module not registered: " .. key)
	end
	local res = loader()
	__SANDBOX_CACHE[key] = res
	return res
end
require = __SANDBOX_REQUIRE
"""


def extract_trading_parity_module() -> str:
    text = SRC_TRADING.read_text(encoding="utf-8")
    max_items = re.search(r"local MAX_ITEMS_PER_SIDE\s*=\s*(\d+)", text)
    max_parity = re.search(r"local MAX_PARITY_DIFF\s*=\s*([0-9.]+)", text)
    max_items_val = max_items.group(1) if max_items else "0"
    max_parity_val = max_parity.group(1) if max_parity else "0"
    # Extract computeParityRatio verbatim to test exact live logic
    parity_fn = re.search(
        r"(local function computeParityRatio\(.*?^end)", text, flags=re.S | re.M
    )
    parity_body = parity_fn.group(1) if parity_fn else (
        "local function computeParityRatio(valA, valB) return 1.0 end"
    )
    return f"""
__SANDBOX_MODULES["TradingParity"] = function()
	local MAX_ITEMS_PER_SIDE = {max_items_val}
	local MAX_PARITY_DIFF = {max_parity_val}
	{parity_body}
	local function isParityValidValues(valA: number, valB: number): boolean
		if valA == 0 and valB == 0 then return false end
		return computeParityRatio(valA, valB) <= MAX_PARITY_DIFF
	end
	local function isParityValid(offerA: {{ string }}, offerB: {{ string }}): boolean
		if #offerA == 0 and #offerB == 0 then return false end
		return isParityValidValues(#offerA * 1000, #offerB * 1000)
	end
	return {{
		MAX_ITEMS_PER_SIDE = MAX_ITEMS_PER_SIDE,
		MAX_PARITY_DIFF = MAX_PARITY_DIFF,
		computeParityRatio = computeParityRatio,
		isParityValidValues = isParityValidValues,
		isParityValid = isParityValid,
	}}
end
"""


def main() -> int:
    if not LUAU_BIN.exists():
        print(f"ERROR: Luau VM binary not found at {LUAU_BIN}", file=sys.stderr)
        return 2

    parts = [ROBLOX_SHIM]
    for mod_name, path in MODULE_MAP.items():
        src = path.read_text(encoding="utf-8")
        parts.append(f'__SANDBOX_MODULES["{mod_name}"] = function()\n{src}\nend\n')
    parts.append(extract_trading_parity_module())
    parts.append("do\n" + TEST_FILE.read_text(encoding="utf-8") + "\nend\n")

    bundle = "\n".join(parts)
    with tempfile.NamedTemporaryFile(
        mode="w", suffix=".luau", prefix="taros_sandbox_", delete=False, encoding="utf-8"
    ) as tf:
        tf.write(bundle)
        bundle_path = pathlib.Path(tf.name)

    try:
        proc = subprocess.run(
            [str(LUAU_BIN), str(bundle_path)],
            cwd=str(ROOT),
            capture_output=True,
            text=True,
            timeout=30,
        )
        if proc.stdout:
            print(proc.stdout, end="")
        if proc.stderr:
            print(proc.stderr, end="", file=sys.stderr)
        return proc.returncode
    finally:
        bundle_path.unlink(missing_ok=True)


if __name__ == "__main__":
    raise SystemExit(main())
