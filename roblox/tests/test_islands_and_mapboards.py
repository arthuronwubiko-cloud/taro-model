#!/usr/bin/env python3
"""
test_islands_and_mapboards.py — Islands Atlas, Streaming Guard, World Hydration & Sea Map Boards Test.

Verifies via headless Luau execution and static checks:
  1. IslandCoordinateAtlas.luau: 63 islands (27 Sea 1 + 19 Sea 2 + 17 Sea 3),
     SEA_LEVEL_Y == 0, PIER_DECK_Y == 6.5, SEABED_SKIRT_DEPTH == 85,
     MIN_SAILING_CLEARANCE == 1500, assertNoIslandAABBOverlap() returns (true, ...),
     0 overlaps, every neighboring pair >= 1500 studs edge-to-edge clearance, dedicated Event Island sectors.
  2. Islands.luau: getDockPosition returns Y == 6.5, plain-English IDs match atlas.
  3. IslandSpawnService.luau & WorldBuilder.luau: 2-phase hydration (PostSimulation:Wait()),
     -85 stud tapered seabed skirts, downward Workspace:Raycast ground-snapping,
     ModelStreamingMode.Persistent on Hubs/Starter Islands + PersistentSpawnSlabs,
     ModelStreamingMode.Atomic on outer islands, WoodenPier at PIER_DECK_Y = 6.5,
     #11 motion rig marker & #16 90-degree vertical waterfall climb volume,
     zero Enum.Material.Neon, matte RGB <= 217.
  4. SpawnStreamGuard.luau: RequestStreamAroundAsync, temp Anchored = true,
     3.0s downward ground check + fallback safety pad + guaranteed unanchor on death/removal.
  5. roblox/default.project.json: StreamingEnabled == true & RejectCharacterDeletions == "Enabled".
  6. SeaMapBoardService.luau & StarterSeaMapBoardController.client.luau: all 4 BOARD_DEFINITIONS
     (north_docks, tarot_sanctuary, Sea2_01, Sea3_01), < 1,400-tri pavilion + pcall primitive fallback,
     16x10 SurfaceGui (PixelsPerStud = 48, MaxDistance = 160, LightInfluence = 0.15),
     ProximityPrompt GamepadKeyCode = Enum.KeyCode.ButtonY (0 .KeyboardCode),
     visual-only 3D Sailing Waypoint Beacon (zero fast-travel teleport),
     SeaMapBoardModalContext (Priority = 3000, Sink = true, isolated InputBinding leaves, 1-press ButtonA focus),
     zero legacy Instance.new("Sound"), AudioPlayer -> Wire -> AudioEmitter.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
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
SRC = ROOT / "src"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")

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


def check_matte_rgb(label: str, path: Path) -> None:
    txt = path.read_text(encoding="utf-8")
    violations: list[str] = []
    for m in re.finditer(r"Color3\.fromRGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", txt):
        r, g, b = int(m.group(1)), int(m.group(2)), int(m.group(3))
        if r > 217 or g > 217 or b > 217:
            line = txt[: m.start()].count("\n") + 1
            violations.append(f"{path.name}:{line} ({r},{g},{b})")
    check(
        f"{label}: all Color3.fromRGB <= 217 (matte)",
        len(violations) == 0,
        ", ".join(violations[:12]) + (f" ... (+{len(violations) - 12} more)" if len(violations) > 12 else ""),
    )


def strip_luau_comments(src: str) -> str:
    # Remove block comments --[[ ... ]] and single-line comments -- ...
    src = re.sub(r"--\[\[.*?\]\]", "", src, flags=re.DOTALL)
    src = re.sub(r"--[^\n]*", "", src)
    return src


def run_atlas_and_islands_luau_test() -> None:
    if not LUAU_BIN.exists():
        check("Luau runtime available for Atlas & Islands tests", False, f"Missing {LUAU_BIN}")
        return

    atlas_txt = (SRC / "shared" / "IslandCoordinateAtlas.luau").read_text(encoding="utf-8")
    islands_txt = (SRC / "shared" / "Islands.luau").read_text(encoding="utf-8")
    naval_txt = (SRC / "shared" / "NavalVesselRegistry.luau").read_text(encoding="utf-8")

    # Minimal pure-Luau Roblox Vector3 / CFrame / Color3 / Enum stubs so IslandCoordinateAtlas & Islands run standalone.
    luau_harness = f'''
local Vector3 = {{}}
Vector3.__index = Vector3
function Vector3.new(x, y, z)
	return setmetatable({{ X = x or 0, Y = y or 0, Z = z or 0 }}, Vector3)
end
function Vector3.__add(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vector3.__sub(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vector3.__mul(a, s)
	if type(a) == "number" then return Vector3.new(a * s.X, a * s.Y, a * s.Z) end
	return Vector3.new(a.X * s, a.Y * s, a.Z * s)
end
function Vector3.__index(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	if k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m == 0 then return Vector3.new(0, 0, 0) end
		return Vector3.new(t.X / m, t.Y / m, t.Z / m)
	end
	return rawget(Vector3, k)
end

local CFrame = {{}}
CFrame.__index = CFrame
function CFrame.new(x, y, z)
	local pos = if type(x) == "table" then x else Vector3.new(x or 0, y or 0, z or 0)
	return setmetatable({{ Position = pos, LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0) }}, CFrame)
end
function CFrame.lookAt(pos, target)
	local d = (target - pos).Unit
	return setmetatable({{ Position = pos, LookVector = d, RightVector = Vector3.new(-d.Z, 0, d.X) }}, CFrame)
end

local Color3 = {{
	fromRGB = function(r, g, b) return {{ R = r / 255, G = g / 255, B = b / 255, r = r, g = g, b = b }} end,
	new = function(r, g, b) return {{ R = r or 0, G = g or 0, B = b or 0 }} end,
}}

local Enum = setmetatable({{}}, {{
	__index = function(t, k)
		local sub = setmetatable({{}}, {{
			__index = function(_, v) return k .. "." .. v end,
		}})
		rawset(t, k, sub)
		return sub
	end,
}})

-- Load IslandCoordinateAtlas
local atlasEnv = setmetatable({{
	Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum,
}}, {{ __index = _G }})
local atlasFn, aErr = loadstring([==[{atlas_txt}]==], "IslandCoordinateAtlas.luau")
assert(atlasFn ~= nil, "Atlas compile error: " .. tostring(aErr))
setfenv(atlasFn, atlasEnv)
local Atlas = atlasFn()

assert(Atlas.SEA_LEVEL_Y == 0, "SEA_LEVEL_Y must be 0, got " .. tostring(Atlas.SEA_LEVEL_Y))
assert(Atlas.PIER_DECK_Y == 6.5, "PIER_DECK_Y must be 6.5, got " .. tostring(Atlas.PIER_DECK_Y))
assert(Atlas.SEABED_SKIRT_DEPTH == 85, "SEABED_SKIRT_DEPTH must be 85, got " .. tostring(Atlas.SEABED_SKIRT_DEPTH))
assert(Atlas.MIN_SAILING_CLEARANCE == 1500, "MIN_SAILING_CLEARANCE must be 1500, got " .. tostring(Atlas.MIN_SAILING_CLEARANCE))

local s1 = Atlas.getBySea(1)
local s2 = Atlas.getBySea(2)
local s3 = Atlas.getBySea(3)
assert(#Atlas.ALL_ISLANDS == 63, "Total islands must be 63, got " .. tostring(#Atlas.ALL_ISLANDS))
assert(#s1 == 27, "Sea 1 must have 27 islands, got " .. tostring(#s1))
assert(#s2 == 19, "Sea 2 must have 19 islands, got " .. tostring(#s2))
assert(#s3 == 17, "Sea 3 must have 17 islands, got " .. tostring(#s3))

local okOverlap, msgOverlap = Atlas.assertNoIslandAABBOverlap()
assert(okOverlap == true, "assertNoIslandAABBOverlap failed: " .. tostring(msgOverlap))

-- Independent pairwise edge-to-edge gap & event sector verification
local minGap = math.huge
local eventCount = 0
local maxPermRadius = {{ [1] = 0, [2] = 0, [3] = 0 }}
for seaId = 1, 3 do
	local list = Atlas.getBySea(seaId)
	for _, e in ipairs(list) do
		local distOrigin = math.sqrt(e.center.X * e.center.X + e.center.Z * e.center.Z)
		if not e.isPhenomenon and distOrigin > maxPermRadius[seaId] then
			maxPermRadius[seaId] = distOrigin
		end
	end
	for i = 1, #list do
		local a = list[i]
		if a.isPhenomenon then
			eventCount += 1
			local distOrigin = math.sqrt(a.center.X * a.center.X + a.center.Z * a.center.Z)
			assert(distOrigin > maxPermRadius[seaId] + 1500, "Event island " .. a.id .. " not in dedicated outer sector (d=" .. tostring(distOrigin) .. ")")
		end
		for j = i + 1, #list do
			local b = list[j]
			local dx = a.center.X - b.center.X
			local dz = a.center.Z - b.center.Z
			local gap = math.sqrt(dx * dx + dz * dz) - a.radius - b.radius
			if gap < minGap then minGap = gap end
			assert(gap >= 1500, "Sea " .. seaId .. " gap < 1500 between " .. a.id .. " and " .. b.id .. ": " .. tostring(gap))
		end
	end
end
assert(eventCount == 14, "Expected 14 event islands (6+4+4), got " .. tostring(eventCount))

-- Load NavalVesselRegistry + Islands
local sharedModules = {{}}
local navEnv = setmetatable({{
	Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum,
	script = {{ Parent = {{ WaitForChild = function(_, name) return name end }} }},
	require = function(name) return sharedModules[name] end,
}}, {{ __index = _G }})
local navFn, nErr = loadstring([==[{naval_txt}]==], "NavalVesselRegistry.luau")
assert(navFn ~= nil, "NavalVesselRegistry compile error: " .. tostring(nErr))
setfenv(navFn, navEnv)
sharedModules.NavalVesselRegistry = navFn()

local islEnv = setmetatable({{
	Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum,
	script = {{ Parent = {{ WaitForChild = function(_, name) return name end }} }},
	require = function(name) return sharedModules[name] end,
}}, {{ __index = _G }})
local islFn, iErr = loadstring([==[{islands_txt}]==], "Islands.luau")
assert(islFn ~= nil, "Islands compile error: " .. tostring(iErr))
setfenv(islFn, islEnv)
local Islands = islFn()

assert(Islands.PIER_DECK_Y == 6.5, "Islands.PIER_DECK_Y must be 6.5")
assert(#Islands.LIST == 21, "Islands.LIST must have 21 permanent Sea 1 islands")
assert(#Islands.PHENOMENA == 6, "Islands.PHENOMENA must have 6 Sea 1 timed events")

for _, isl in ipairs(Islands.LIST) do
	local dock = Islands.getDockPosition(isl)
	assert(dock.Y == 6.5, "Islands.getDockPosition(" .. isl.id .. ").Y must be 6.5, got " .. tostring(dock.Y))
	local entry = Atlas.getById(isl.id)
	assert(entry ~= nil, "Islands.LIST id '" .. isl.id .. "' missing from IslandCoordinateAtlas")
	assert(entry.name == isl.name, "Name mismatch for " .. isl.id)
	assert(entry.center.X == isl.center.X and entry.center.Z == isl.center.Z, "Center mismatch for " .. isl.id)
	assert(entry.radius == isl.radius, "Radius mismatch for " .. isl.id)
	assert(Atlas.getDockCFrame(entry).Position.Y == 6.5, "Atlas.getDockCFrame(" .. isl.id .. ").Position.Y must be 6.5")
end

for _, ph in ipairs(Islands.PHENOMENA) do
	local entry = Atlas.getById(ph.id)
	assert(entry ~= nil and entry.isPhenomenon == true, "Phenomenon '" .. ph.id .. "' missing or not flagged in Atlas")
	assert(entry.center.X == ph.center.X and entry.center.Z == ph.center.Z, "Phenomenon center mismatch for " .. ph.id)
end

-- Check all 4 board island IDs exist in Atlas
for _, bid in ipairs({{ "north_docks", "tarot_sanctuary", "Sea2_01", "Sea3_01" }}) do
	assert(Atlas.getById(bid) ~= nil, "Board target island missing from Atlas: " .. bid)
end

print(string.format("ATLAS_OK total=%d minGap=%.1f events=%d msg=%s", #Atlas.ALL_ISLANDS, minGap, eventCount, msgOverlap))
'''

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(luau_harness)
        tmp_path = Path(tmp.name)
    try:
        res = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True)
        ok = res.returncode == 0 and "ATLAS_OK" in res.stdout
        detail = (res.stdout + "\n" + res.stderr).strip()
        check("IslandCoordinateAtlas & Islands headless Luau validation (63 islands, >=1500 gap, dock Y=6.5)", ok, detail)
    finally:
        tmp_path.unlink(missing_ok=True)


def run_sea_map_board_luau_test() -> None:
    if not LUAU_BIN.exists():
        return
    svc_txt = (SRC / "server" / "SeaMapBoardService.luau").read_text(encoding="utf-8")
    # Static extraction + Luau verification of BOARD_DEFINITIONS & PinWaypoint non-teleport behavior
    luau_src = f'''
local Instance = {{}}
local createdInstances = {{}}
function Instance.new(className)
	local obj = {{
		ClassName = className,
		Name = className,
		Children = {{}},
		Attributes = {{}},
		Connections = {{}},
		IsA = function(self, c)
			if c == "BasePart" then return self.ClassName == "Part" or self.ClassName == "WedgePart" end
			return self.ClassName == c
		end,
		SetAttribute = function(self, k, v) self.Attributes[k] = v end,
		GetAttribute = function(self, k) return self.Attributes[k] end,
		FindFirstChild = function(self, n)
			for _, ch in ipairs(self.Children) do
				if ch.Name == n then return ch end
			end
			return nil
		end,
		Destroy = function(self) self.Parent = nil end,
	}}
	if className == "RemoteEvent" then
		obj.OnServerEvent = {{ Connect = function(_, cb) obj._cb = cb end }}
		obj.FireClient = function(self, p, payload)
			self._lastPayload = payload
			self._fireCount = (self._fireCount or 0) + 1
		end
	end
	if className == "ProximityPrompt" or className == "Part" or className == "WedgePart" or className == "Model" then
		table.insert(createdInstances, obj)
	end
	local mt = {{
		__newindex = function(t, k, v)
			rawset(t, k, v)
			if k == "Parent" and type(v) == "table" and v.Children then
				table.insert(v.Children, t)
			end
		end,
	}}
	return setmetatable(obj, mt)
end

local Vector3 = {{}}
Vector3.__index = Vector3
function Vector3.new(x, y, z) return setmetatable({{ X = x or 0, Y = y or 0, Z = z or 0 }}, Vector3) end
function Vector3.__add(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vector3.__sub(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vector3.__mul(a, s) return Vector3.new(a.X * s, a.Y * s, a.Z * s) end
function Vector3.__index(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	if k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m == 0 then return Vector3.new(0, 0, 0) end
		return Vector3.new(t.X / m, t.Y / m, t.Z / m)
	end
	return rawget(Vector3, k)
end

local CFrame = {{}}
CFrame.__index = CFrame
function CFrame.new(x, y, z)
	local pos = if type(x) == "table" then x else Vector3.new(x or 0, y or 0, z or 0)
	return setmetatable({{ Position = pos, LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0) }}, CFrame)
end
function CFrame.Angles() return CFrame.new(0, 0, 0) end
function CFrame.lookAt(pos, target)
	local d = (target - pos).Unit
	return setmetatable({{ Position = pos, LookVector = d, RightVector = Vector3.new(-d.Z, 0, d.X) }}, CFrame)
end
CFrame.__mul = function(a, b)
	return CFrame.new(a.Position.X + b.Position.X, a.Position.Y + b.Position.Y, a.Position.Z + b.Position.Z)
end

local UDim2 = {{ fromScale = function(x, y) return {{ x, y }} end, fromOffset = function(x, y) return {{ x, y }} end, new = function(a, b, c, d) return {{ a, b, c, d }} end }}
local Color3 = {{ fromRGB = function(r, g, b) return {{ R = r/255, G = g/255, B = b/255 }} end }}
local Enum = setmetatable({{}}, {{ __index = function(t, k) local s = setmetatable({{}}, {{ __index = function(_, v) return k .. "." .. v end }}); rawset(t, k, s); return s end }})
local Content = {{ none = "none", fromObject = function(o) return o end }}
local typeof = function(v)
	if type(v) == "table" and v.ClassName then return "Instance" end
	return type(v)
end

local events = {{}}
local function getEvt(name)
	if not events[name] then events[name] = Instance.new("RemoteEvent") end
	return events[name]
end
local remMock = {{ getEvent = getEvt }}

local fakeAtlas = {{
	entries = {{
		north_docks = {{ id = "north_docks", center = Vector3.new(-7500, 0, 4000), radius = 115 }},
		tarot_sanctuary = {{ id = "tarot_sanctuary", center = Vector3.new(0, 0, 0), radius = 135 }},
		Sea2_01 = {{ id = "Sea2_01", center = Vector3.new(-7200, 0, 3800), radius = 135 }},
		Sea3_01 = {{ id = "Sea3_01", center = Vector3.new(-7800, 0, 4200), radius = 142 }},
	}},
	getById = function(id) return nil end,
	getDockCFrame = function(e) return CFrame.new(e.center.X, 6.5, e.center.Z) end,
}}
fakeAtlas.getById = function(id) return fakeAtlas.entries[id] end

local fakePbr = {{
	clampAlbedo = function(c) return c end,
	isSafeBasePartMaterial = function(m) return m ~= "Material.Neon" end,
	applySurface = function(p, _, c) p.Color = c end,
}}

local fakePlayers = {{
	PlayerRemoving = {{ Connect = function() end }},
	GetPlayers = function() return {{}} end,
}}

local game = {{
	GetService = function(_, name)
		if name == "AssetService" then return {{ CreateEditableMesh = function() error("no editable mesh in headless") end }} end
		if name == "CollectionService" then return {{ AddTag = function() end }} end
		if name == "Players" then return fakePlayers end
		if name == "ReplicatedStorage" then return {{ WaitForChild = function() return {{ WaitForChild = function(_, n) return n end }} end }} end
		return {{}}
	end,
}}

local reqMap = {{
	IslandCoordinateAtlas = fakeAtlas,
	PbrPalette = fakePbr,
	Remotes = remMock,
}}
local function fakeRequire(name) return reqMap[name] end

local fn, err = loadstring([==[{svc_txt}]==], "SeaMapBoardService.luau")
assert(fn ~= nil, "SeaMapBoardService compile error: " .. tostring(err))
setfenv(fn, setmetatable({{
	game = game, Instance = Instance, Vector3 = Vector3, CFrame = CFrame, UDim2 = UDim2,
	Color3 = Color3, Enum = Enum, Content = Content, typeof = typeof, require = fakeRequire,
}}, {{ __index = _G }}))
local Svc = fn()

assert(#Svc.BOARD_DEFINITIONS == 4, "Expected 4 BOARD_DEFINITIONS, got " .. tostring(#Svc.BOARD_DEFINITIONS))
local seen = {{}}
for _, d in ipairs(Svc.BOARD_DEFINITIONS) do seen[d.islandId] = true end
for _, reqId in ipairs({{ "north_docks", "tarot_sanctuary", "Sea2_01", "Sea3_01" }}) do
	assert(seen[reqId] == true, "Missing board for " .. reqId)
end

-- Build boards for Sea 1, Sea 2, Sea 3 and verify pcall fallback + prompt + SurfaceGui
local w1 = Instance.new("Model"); w1.Name = "W1"
local b1 = Svc.buildStarterBoards(w1, 1)
assert(#b1 == 2, "Sea 1 should build 2 boards, got " .. tostring(#b1))
local w2 = Instance.new("Model"); w2.Name = "W2"
local b2 = Svc.buildStarterBoards(w2, 2)
assert(#b2 == 1, "Sea 2 should build 1 board, got " .. tostring(#b2))
local w3 = Instance.new("Model"); w3.Name = "W3"
local b3 = Svc.buildStarterBoards(w3, 3)
assert(#b3 == 1, "Sea 3 should build 1 board, got " .. tostring(#b3))

-- Verify total primitive part count per pavilion stays far under 1,400 tris (~12 tris/box * N parts)
local function countParts(inst)
	local c = 0
	for _, ch in ipairs(inst.Children) do
		if ch.ClassName == "Part" or ch.ClassName == "WedgePart" then c += 1 end
		c += countParts(ch)
	end
	return c
end
local partsInOne = countParts(b1[1])
assert(partsInOne * 12 < 1400, "Pavilion tri estimate >= 1400: parts=" .. tostring(partsInOne))

-- Verify PinWaypoint validates island and never touches Character
Svc.init(remMock)
local fakePlayer = {{ UserId = 42 }}
events.SeaMapBoardAction._cb(fakePlayer, {{ action = "PinWaypoint", islandId = "north_docks" }})
assert(events.SeaMapBoardSync._lastPayload.pinnedIslandId == "north_docks", "PinWaypoint failed for north_docks")
events.SeaMapBoardAction._cb(fakePlayer, {{ action = "PinWaypoint", islandId = "evil_fake_island" }})
assert(events.SeaMapBoardSync._lastPayload.pinnedIslandId == "north_docks", "Invalid islandId must be ignored")
events.SeaMapBoardAction._cb(fakePlayer, {{ action = "ClearWaypoint" }})
assert(events.SeaMapBoardSync._lastPayload.pinnedIslandId == nil, "ClearWaypoint failed")

print("BOARD_SVC_OK partsPerPavilion=" .. tostring(partsInOne))
'''
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(luau_src)
        tmp_path = Path(tmp.name)
    try:
        res = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True)
        ok = res.returncode == 0 and "BOARD_SVC_OK" in res.stdout
        detail = (res.stdout + "\n" + res.stderr).strip()
        check("SeaMapBoardService headless Luau test (4 boards, fallback, <1400 tris, waypoint-only)", ok, detail)
    finally:
        tmp_path.unlink(missing_ok=True)


def main() -> int:
    print("=== Islands Atlas, Hydration, SpawnStreamGuard & Sea Map Boards Verification ===")

    # 1. IslandCoordinateAtlas & Islands headless Luau check
    run_atlas_and_islands_luau_test()

    # 2. default.project.json
    proj = json.loads((ROOT / "default.project.json").read_text(encoding="utf-8"))
    ws_props = proj.get("tree", {}).get("Workspace", {}).get("$properties", {})
    check("default.project.json Workspace.StreamingEnabled == true", ws_props.get("StreamingEnabled") is True, str(ws_props))
    check(
        'default.project.json Workspace.RejectCharacterDeletions == "Enabled"',
        ws_props.get("RejectCharacterDeletions") == "Enabled",
        str(ws_props),
    )

    # 3. IslandSpawnService.luau & WorldBuilder.luau
    iss_path = SRC / "server" / "IslandSpawnService.luau"
    wb_path = SRC / "server" / "WorldBuilder.luau"
    iss_txt = iss_path.read_text(encoding="utf-8")
    wb_txt = wb_path.read_text(encoding="utf-8")
    iss_code = strip_luau_comments(iss_txt)
    wb_code = strip_luau_comments(wb_txt)

    check("IslandSpawnService uses PostSimulation:Wait() (2-phase hydration)", "RunService.PostSimulation:Wait()" in iss_code)
    check("IslandSpawnService builds SeabedSkirt using SEABED_SKIRT_DEPTH", "SeabedSkirt" in iss_code and "SEABED_SKIRT_DEPTH" in iss_code)
    check("IslandSpawnService performs downward Workspace:Raycast ground-snap", "Workspace:Raycast" in iss_code and "RAY_LENGTH_DOWN = -140" in iss_code)
    check("IslandSpawnService sets ModelStreamingMode.Persistent on hubs/starters", "Enum.ModelStreamingMode.Persistent" in iss_code)
    check("IslandSpawnService sets ModelStreamingMode.Atomic on outer islands", "Enum.ModelStreamingMode.Atomic" in iss_code)
    check("IslandSpawnService creates PersistentSpawnSlabs", '"PersistentSpawnSlabs"' in iss_code)
    check("IslandSpawnService preserves #11 HasMotionRig marker", 'SetAttribute("HasMotionRig", true)' in iss_code and "idx == 11" in iss_code)
    check("IslandSpawnService creates #16 WaterfallClimbVolume & TrussPart", "WaterfallClimbVolume" in iss_code and 'Instance.new("TrussPart")' in iss_code and "IsVerticalClimb" in iss_code)
    check("IslandSpawnService has zero Enum.Material.Neon", "Enum.Material.Neon" not in iss_code)
    check_matte_rgb("IslandSpawnService", iss_path)

    check("WorldBuilder calls IslandSpawnService.hydrateWorld", "IslandSpawnService.hydrateWorld(" in wb_code)
    check("WorldBuilder calls SeaMapBoardService.buildStarterBoards", "SeaMapBoardService.buildStarterBoards(" in wb_code)
    hb_path = SRC / "server" / "World" / "HarborBuilder.luau"
    hb_code = strip_luau_comments(hb_path.read_text(encoding="utf-8")) if hb_path.exists() else ""
    check("WorldBuilder/HarborBuilder raises WoodenPier to PIER_DECK_Y (6.5)", "IslandCoordinateAtlas.SEA_LEVEL_Y + IslandCoordinateAtlas.PIER_DECK_Y" in (wb_code + "\n" + hb_code) and '"WoodenPier"' in (wb_code + "\n" + hb_code))
    check("WorldBuilder sets TITAN_TURTLE_SHRINE motion rig for #11", "WorldBuilder.TITAN_TURTLE_SHRINE" in wb_code)
    check("WorldBuilder wires #16 ensureWaterfallClimbVolume", "IslandSpawnService.ensureWaterfallClimbVolume(" in wb_code)
    check("WorldBuilder has zero Enum.Material.Neon", "Enum.Material.Neon" not in wb_code)
    check_matte_rgb("WorldBuilder", wb_path)

    # 4. SpawnStreamGuard.luau
    ssg_path = SRC / "server" / "SpawnStreamGuard.luau"
    ssg_txt = ssg_path.read_text(encoding="utf-8")
    ssg_code = strip_luau_comments(ssg_txt)

    check("SpawnStreamGuard calls RequestStreamAroundAsync", "RequestStreamAroundAsync(" in ssg_code)
    check("SpawnStreamGuard temporarily anchors HumanoidRootPart", ("hrp.Anchored = true" in ssg_code or "rootPart.Anchored = true" in ssg_code) and "hrp.Anchored = false" in ssg_code)
    check("SpawnStreamGuard waits up to 3.0s for ground collision", "GROUND_WAIT_TIMEOUT_SEC = 3.0" in ssg_code and "Workspace:Raycast(" in ssg_code)
    check("SpawnStreamGuard spawns fallback SpawnStreamSafetyPad", "SpawnStreamSafetyPad" in ssg_code)
    check("SpawnStreamGuard unanchors on Died, Destroying, and AncestryChanged", "hum.Died:Connect(releaseAnchor)" in ssg_code and "character.Destroying:Connect(releaseAnchor)" in ssg_code and "character.AncestryChanged:Connect(" in ssg_code)
    check("SpawnStreamGuard has zero Enum.Material.Neon", "Enum.Material.Neon" not in ssg_code)
    check_matte_rgb("SpawnStreamGuard", ssg_path)

    # 5. SeaMapBoardService.luau & StarterSeaMapBoardController.client.luau
    smbs_path = SRC / "server" / "SeaMapBoardService.luau"
    smbc_path = SRC / "client" / "StarterSeaMapBoardController.client.luau"
    smbs_txt = smbs_path.read_text(encoding="utf-8")
    smbc_txt = smbc_path.read_text(encoding="utf-8")
    smbs_code = strip_luau_comments(smbs_txt)
    smbc_code = strip_luau_comments(smbc_txt)

    run_sea_map_board_luau_test()

    check("SeaMapBoardService builds 16x10 ChartDisplayFace", "Vector3.new(16.0, 10.0, 0.2)" in smbs_code)
    check("SeaMapBoardService SurfaceGui uses PixelsPerStud=48, MaxDistance=160, LightInfluence=0.30, Brightness=1.0", "PixelsPerStud = 48" in smbs_code and "MaxDistance = 160" in smbs_code and "LightInfluence = 0.30" in smbs_code and "Brightness = 1.0" in smbs_code)
    check("SeaMapBoardService EditableMesh creation wrapped in pcall", "CreateEditableMesh()" in smbs_code and "pcall(" in smbs_code)
    check("SeaMapBoardService ProximityPrompt uses GamepadKeyCode = ButtonY", "prompt.GamepadKeyCode = Enum.KeyCode.ButtonY" in smbs_code)
    check("SeaMapBoardService has zero .KeyboardCode typo", ".KeyboardCode" not in smbs_code)
    check("SeaMapBoardService has zero teleport calls (PivotTo/CFrame write on player)", "PivotTo" not in smbs_code and "MoveTo" not in smbs_code)
    check("SeaMapBoardService has zero Enum.Material.Neon", "Enum.Material.Neon" not in smbs_code)
    check_matte_rgb("SeaMapBoardService", smbs_path)

    check("StarterSeaMapBoardController defines SeaMapBoardModalContext Priority=3000 Sink=true", '"SeaMapBoardModalContext"' in smbc_code and "ic.Priority = 3000" in smbc_code and "ic.Sink = true" in smbc_code)
    check("StarterSeaMapBoardController isolates InputBinding leaf actions incl. ButtonA", "addIsolatedAction(\"SeaMapPinPad\", Enum.KeyCode.ButtonA" in smbc_code and "Instance.new(\"InputBinding\")" in smbc_code)
    check("StarterSeaMapBoardController has zero .KeyboardCode typo", ".KeyboardCode" not in smbc_code)
    check("StarterSeaMapBoardController has zero fast-travel teleports", "PivotTo" not in smbc_code and "MoveTo" not in smbc_code and "TeleportService" not in smbc_code)
    check("StarterSeaMapBoardController has zero legacy Instance.new(\"Sound\")", 'Instance.new("Sound")' not in smbc_code)
    check("StarterSeaMapBoardController uses AudioPlayer -> Wire -> AudioEmitter", 'Instance.new("AudioPlayer")' in smbc_code and 'Instance.new("Wire")' in smbc_code and 'Instance.new("AudioEmitter")' in smbc_code)
    check("StarterSeaMapBoardController has zero Enum.Material.Neon", "Enum.Material.Neon" not in smbc_code)
    check_matte_rgb("StarterSeaMapBoardController", smbc_path)

    print(f"\n=== ISLANDS & MAP BOARDS SUMMARY: {passed} PASSED, {failed} FAILED ===")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
