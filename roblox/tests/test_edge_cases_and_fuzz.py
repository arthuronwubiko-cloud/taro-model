#!/usr/bin/env python3
"""
test_edge_cases_and_fuzz.py — Suite #14: Edge-Case Hardening & Binary Fuzz.

Executes real headless Luau VM tests verifying ALL 10 Wave 1 hardening fixes (B1–B10):
  - B1: HerbPodAndAwakeningService.clearPlayer accepts both Player & raw number userId; Main.server passes leaving
  - B2: SparringAndPresetsService.loadBuildPreset blocks mid-combat swaps via clockFn() (os.clock semantics)
  - B3: Sparring Ring Safe-Zone opponent damage allowed, third-party blocked, 0 Aura/Mercy Shield mutation,
        AbilityCooldownService.resetCooldownsForSpar + MarqueeSetPieceService.clearPlayer on end/exit/KO/disconnect
  - B4: loadBuildPreset validates ownership (incl. ownedBossAccessories) & rejects NaN/Inf/negative/over-budget stats
  - B5: HerbPodAndAwakeningService.enforceSafeZonePodGuard auto-vaults held 3D pods on left_safe_zone/combat/grapple/boat_seat
  - B6: NavalCargoAndScrollService.onBoatDestroyedOrRecalled destroys welded crates & clears cargo on sunk/recalled/phenomenon_evacuation
  - B7: MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit clears domes, portals, temporal anchors, flight flags, ash-shield & mist decoys
  - B8: MeleeDepthService tryFeint/checkClash/clearPlayer release AbilityCooldownService InUseLock without fake full cooldowns;
        tryAirSlam preserves 1.75s Power Bomb stun buffer
  - B9: Binary fuzz of BinaryPacketCodec (unpackLagCompSnapshot, unpackTurretFire, unpackCooldownSync) &
        RemoteSanitizer.assertBinaryBuffer (nil, tables, strings, 0B, truncated, oversized, bad version, NaN/+inf/-inf, non-finite pack)
  - B10: TitleRegistry has 158 titles with contiguous #001..#155 + 3 admin titles, zero #157/#158 jumps, t035/t040/t046/t048 updated

Usage:
    python3 roblox/tests/test_edge_cases_and_fuzz.py
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_ROOT = TESTS_DIR.parent
SRC_SHARED = ROBLOX_ROOT / "src" / "shared"
SRC_SERVER = ROBLOX_ROOT / "src" / "server"


def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return Path(found)
    return Path(fallback)


def _escape_luau_long_bracket(src: str) -> str:
    level = 1
    while True:
        eq = "=" * level
        if f"]{eq}]" not in src and f"[{eq}[" not in src:
            return f"[{eq}[\n{src}\n]{eq}]"
        level += 1


def _build_luau_harness(modules: dict[str, str], body: str) -> str:
    reg_lines = []
    for key, src in modules.items():
        # Strip leading --!strict? No, load via loadstring or wrap inside function
        reg_lines.append(f"_MOD_SRC[{key!r}] = {_escape_luau_long_bracket(src)}")
    mod_block = "\n".join(reg_lines)

    return f"""
-- Headless Luau VM Stub Harness for Suite #14 (Edge-Case Hardening & Binary Fuzz)
local function makeSignal()
	local conns = {{}}
	return {{
		Connect = function(_, fn)
			local c = {{ Connected = true, _fn = fn }}
			function c:Disconnect() self.Connected = false end
			table.insert(conns, c)
			return c
		end,
		Fire = function(_, ...)
			for _, c in ipairs(conns) do
				if c.Connected then c._fn(...) end
			end
		end,
	}}
end

local Vector3 = {{}}
Vector3.__index = Vector3
local function newVec3(x, y, z)
	x, y, z = x or 0, y or 0, z or 0
	return setmetatable({{
		X = x, Y = y, Z = z,
		x = x, y = y, z = z,
	}}, Vector3)
end
function Vector3.__index(t, k)
	if k == "Magnitude" then
		return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
	elseif k == "Unit" then
		local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
		if m < 1e-9 then return newVec3(0, 0, 0) end
		return newVec3(t.X / m, t.Y / m, t.Z / m)
	end
	return rawget(Vector3, k)
end
function Vector3.__add(a, b) return newVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vector3.__sub(a, b) return newVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vector3.__mul(a, b)
	if type(a) == "number" then return newVec3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return newVec3(a.X * b, a.Y * b, a.Z * b) end
	return newVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function Vector3.__div(a, b)
	return newVec3(a.X / b, a.Y / b, a.Z / b)
end
Vector3.new = newVec3
Vector3.zero = newVec3(0, 0, 0)
Vector3.one = newVec3(1, 1, 1)
function Vector3:Dot(other)
	return self.X * other.X + self.Y * other.Y + self.Z * other.Z
end

local CFrame = {{}}
CFrame.__index = CFrame
local function newCFrame(x, y, z)
	local pos = newVec3(x or 0, y or 0, z or 0)
	return setmetatable({{
		Position = pos,
		LookVector = newVec3(0, 0, -1),
		RightVector = newVec3(1, 0, 0),
		UpVector = newVec3(0, 1, 0),
	}}, CFrame)
end
CFrame.new = function(a, b, c)
	if type(a) == "table" then return newCFrame(a.X, a.Y, a.Z) end
	return newCFrame(a, b, c)
end
CFrame.lookAt = function(pos, _target)
	return newCFrame(pos.X, pos.Y, pos.Z)
end
CFrame.Angles = function() return newCFrame(0, 0, 0) end
CFrame.identity = newCFrame(0, 0, 0)
function CFrame.__mul(a, b)
	if type(b) == "table" and b.Position then
		return newCFrame(a.Position.X + b.Position.X, a.Position.Y + b.Position.Y, a.Position.Z + b.Position.Z)
	end
	if type(b) == "table" and b.X then
		return newVec3(a.Position.X + b.X, a.Position.Y + b.Y, a.Position.Z + b.Z)
	end
	return a
end
function CFrame:ToObjectSpace(other) return other end

local Color3 = {{}}
Color3.__index = Color3
function Color3:Lerp(other, alpha)
	local t = alpha or 0
	local r = self.R + ((other.R or 0) - self.R) * t
	local g = self.G + ((other.G or 0) - self.G) * t
	local b = self.B + ((other.B or 0) - self.B) * t
	return setmetatable({{ R = r, G = g, B = b, r = math.floor(r * 255 + 0.5), g = math.floor(g * 255 + 0.5), b = math.floor(b * 255 + 0.5) }}, Color3)
end
Color3.fromRGB = function(r, g, b)
	return setmetatable({{ R = (r or 0)/255, G = (g or 0)/255, B = (b or 0)/255, r = r or 0, g = g or 0, b = b or 0 }}, Color3)
end
Color3.new = function(r, g, b)
	return setmetatable({{ R = r or 0, G = g or 0, B = b or 0, r = math.floor((r or 0)*255+0.5), g = math.floor((g or 0)*255+0.5), b = math.floor((b or 0)*255+0.5) }}, Color3)
end
Color3.fromHex = function(h)
	return setmetatable({{ R = 0.5, G = 0.5, B = 0.5, hex = tostring(h) }}, Color3)
end

local Enum = setmetatable({{}}, {{
	__index = function(_, cat)
		return setmetatable({{}}, {{
			__index = function(_, val) return tostring(cat) .. "." .. tostring(val) end,
		}})
	end,
}})

local _origTypeof = typeof
local function typeof(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if mt == Vector3 then return "Vector3" end
		if mt == CFrame then return "CFrame" end
		if rawget(v, "__isInstance") then return "Instance" end
	end
	if _origTypeof then return _origTypeof(v) end
	return type(v)
end

local function makeInstance(className, name)
	local attrs = {{}}
	local children = {{}}
	local inst
	inst = {{
		__isInstance = true,
		ClassName = className,
		Name = name or className,
		Parent = nil,
		Destroyed = false,
		Size = Vector3.new(1, 1, 1),
		Position = Vector3.new(0, 0, 0),
		CFrame = CFrame.new(0, 0, 0),
		Health = 100,
		MaxHealth = 100,
		SeatPart = nil,
		Anchored = false,
		CanCollide = false,
		CanBeDropped = false,
		Died = makeSignal(),
		Seated = makeSignal(),
		CharacterAdded = makeSignal(),
		OnServerEvent = makeSignal(),
		_firedClient = {{}},
		_firedAll = {{}},
	}}
	function inst:GetAttribute(k) return attrs[k] end
	function inst:SetAttribute(k, v) attrs[k] = v end
	function inst:GetAttributes()
		local c = {{}}
		for k, v in pairs(attrs) do c[k] = v end
		return c
	end
	function inst:IsA(cls)
		if self.ClassName == cls then return true end
		if cls == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart" or self.ClassName == "WedgePart") then return true end
		return false
	end
	function inst:FindFirstChild(n, recursive)
		for _, ch in ipairs(children) do
			if ch.Name == n then return ch end
		end
		if recursive then
			for _, ch in ipairs(children) do
				local found = ch:FindFirstChild(n, true)
				if found then return found end
			end
		end
		return nil
	end
	function inst:WaitForChild(n)
		local f = self:FindFirstChild(n)
		if f then return f end
		local stub = makeInstance("Folder", n)
		stub.Parent = self
		table.insert(children, stub)
		return stub
	end
	function inst:FindFirstChildOfClass(cls)
		for _, ch in ipairs(children) do
			if ch.ClassName == cls then return ch end
		end
		return nil
	end
	function inst:FindFirstChildWhichIsA(cls, recursive)
		for _, ch in ipairs(children) do
			if ch:IsA(cls) then return ch end
		end
		if recursive then
			for _, ch in ipairs(children) do
				local f = ch:FindFirstChildWhichIsA(cls, true)
				if f then return f end
			end
		end
		return nil
	end
	function inst:GetChildren() return children end
	function inst:GetDescendants()
		local out = {{}}
		local function walk(node)
			for _, ch in ipairs(node:GetChildren()) do
				table.insert(out, ch)
				walk(ch)
			end
		end
		walk(self)
		return out
	end
	function inst:Destroy()
		self.Destroyed = true
		self.Parent = nil
	end
	function inst:TakeDamage(amt)
		self.Health = math.max(0, self.Health - (amt or 0))
	end
	function inst:FireClient(player, ...)
		table.insert(self._firedClient, {{ player = player, args = {{ ... }} }})
	end
	function inst:FireAllClients(...)
		table.insert(self._firedAll, {{ args = {{ ... }} }})
	end
	function inst:AddChild(ch)
		ch.Parent = self
		table.insert(children, ch)
		return ch
	end
	return setmetatable(inst, {{
		__newindex = function(t, k, v)
			if k == "Parent" then
				local old = rawget(t, "Parent")
				if old and old.GetChildren then
					local oc = old:GetChildren()
					for i, ch in ipairs(oc) do
						if ch == t then table.remove(oc, i); break end
					end
				end
				rawset(t, "Parent", v)
				if v and v.GetChildren then
					local vc = v:GetChildren()
					local exists = false
					for _, ch in ipairs(vc) do if ch == t then exists = true; break end end
					if not exists then table.insert(vc, t) end
				end
			else
				rawset(t, k, v)
			end
		end,
	}})
end

local Instance = {{ new = function(cls) return makeInstance(cls, cls) end }}

local _delayedTasks = {{}}
local task = {{
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	delay = function(sec, fn, ...) table.insert(_delayedTasks, {{ sec = sec, fn = fn, args = {{ ... }} }}) end,
	wait = function() return 0 end,
}}

local _playersList = {{}}
local _playersById = {{}}
local PlayersService = makeInstance("Players", "Players")
PlayersService.PlayerRemoving = makeSignal()
PlayersService.PlayerAdded = makeSignal()
function PlayersService:GetPlayers() return _playersList end
function PlayersService:GetPlayerByUserId(uid) return _playersById[uid] end
local function registerPlayer(p)
	_playersById[p.UserId] = p
	p.Parent = PlayersService
	local found = false
	for _, x in ipairs(_playersList) do if x == p then found = true; break end end
	if not found then table.insert(_playersList, p) end
end
local function unregisterPlayer(p)
	_playersById[p.UserId] = nil
	for i, x in ipairs(_playersList) do
		if x == p then table.remove(_playersList, i); break end
	end
end

local _tags = {{}}
local CollectionService = {{
	GetTagged = function(_, tag) return _tags[tag] or {{}} end,
	HasTag = function(_, inst, tag)
		local l = _tags[tag] or {{}}
		for _, x in ipairs(l) do if x == inst then return true end end
		return false
	end,
	AddTag = function(_, inst, tag)
		_tags[tag] = _tags[tag] or {{}}
		table.insert(_tags[tag], inst)
	end,
	RemoveTag = function(_, inst, tag)
		local l = _tags[tag]
		if not l then return end
		for i, x in ipairs(l) do if x == inst then table.remove(l, i); break end end
	end,
}}

local ReplicatedStorage = makeInstance("ReplicatedStorage", "ReplicatedStorage")
local SharedFolder = makeInstance("Folder", "Shared")
ReplicatedStorage:AddChild(SharedFolder)
local HerbsFolder = makeInstance("Folder", "Herbs")
SharedFolder:AddChild(HerbsFolder)
local PathwaysFolder = makeInstance("Folder", "Pathways")
SharedFolder:AddChild(PathwaysFolder)
local Workspace = makeInstance("Workspace", "Workspace")
Workspace.CurrentCamera = makeInstance("Camera", "CurrentCamera")
Workspace.CurrentCamera.CFrame = CFrame.new(0, 10, 0)

local _services = {{
	Players = PlayersService,
	ReplicatedStorage = ReplicatedStorage,
	CollectionService = CollectionService,
	Workspace = Workspace,
	RunService = {{
		IsServer = function() return true end,
		IsClient = function() return false end,
		IsStudio = function() return true end,
		Heartbeat = makeSignal(),
		Stepped = makeSignal(),
	}},
	HttpService = {{
		GenerateGUID = function() return "guid-test-0001" end,
	}},
}}

local game = {{
	CreatorId = 999999,
	PlaceId = 1,
	GetService = function(_, name)
		if not _services[name] then _services[name] = makeInstance(name, name) end
		return _services[name]
	end,
}}

local _MOD_SRC = {{}}
local _MOD_CACHE = {{}}
local _MOD_NODES = {{}}

local function _ensureModNode(name, parent)
	local node = makeInstance("ModuleScript", name)
	node.Parent = parent or SharedFolder
	_MOD_NODES[name] = node
	return node
end

{mod_block}

-- Pre-register ModuleScript nodes so WaitForChild/FindFirstChild resolves properly
local ServerFolder = makeInstance("Folder", "Server")
for key, _ in pairs(_MOD_SRC) do
	local parent = SharedFolder
	if string.find(key, "Herb", 1, true) and not string.match(key, "Service$") and key ~= "HerbsRegistry" then
		parent = HerbsFolder
	elseif string.match(key, "^Pathways_") or key == "PathwayRegistry" or key == "PathwayTypes" then
		parent = PathwaysFolder
	elseif string.match(key, "Service$") then
		parent = ServerFolder
	end
	local node = makeInstance("ModuleScript", key)
	parent:AddChild(node)
	_MOD_NODES[key] = node
end

local function _loadModule(key)
	if _MOD_CACHE[key] ~= nil then return _MOD_CACHE[key] end
	local src = _MOD_SRC[key]
	assert(src ~= nil, "Missing module source: " .. tostring(key))
	local fn, err = loadstring(src, "=" .. key)
	assert(fn ~= nil, "Compile error in " .. tostring(key) .. ": " .. tostring(err))
	local scriptNode = _MOD_NODES[key] or makeInstance("ModuleScript", key)
	local env = setmetatable({{
		game = game,
		Instance = Instance,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = Color3,
		Enum = Enum,
		typeof = typeof,
		task = task,
		script = scriptNode,
		workspace = Workspace,
		require = function(target)
			if type(target) == "table" and target.Name and _MOD_SRC[target.Name] then
				return _loadModule(target.Name)
			elseif type(target) == "string" and _MOD_SRC[target] then
				return _loadModule(target)
			end
			if type(target) == "table" and target.Name then
				-- Optional sibling module not mounted in this unit test
				error("Optional module not mounted: " .. tostring(target.Name))
			end
			error("Cannot require: " .. tostring(target))
		end,
	}}, {{ __index = _G }})
	setfenv(fn, env)
	local mod = fn()
	_MOD_CACHE[key] = mod
	return mod
end

local passed = 0
local failed = 0
local function check(cond, label, detail)
	if cond then
		passed += 1
		print("[PASS] " .. label .. (detail and (": " .. tostring(detail)) or ""))
	else
		failed += 1
		print("[FAIL] " .. label .. (detail and (": " .. tostring(detail)) or ""))
	end
end

local function makeMockPlayer(uid, name, pos)
	local p = makeInstance("Player", name or ("Player" .. tostring(uid)))
	p.UserId = uid
	p.DisplayName = name or ("Player" .. tostring(uid))
	local char = makeInstance("Model", p.Name)
	char.Parent = Workspace
	local hrp = makeInstance("Part", "HumanoidRootPart")
	hrp.Position = pos or Vector3.new(0, 10, 0)
	hrp.CFrame = CFrame.new(hrp.Position)
	char:AddChild(hrp)
	local hum = makeInstance("Humanoid", "Humanoid")
	hum.MaxHealth = 100
	hum.Health = 100
	char:AddChild(hum)
	p.Character = char
	local bp = makeInstance("Backpack", "Backpack")
	p:AddChild(bp)
	registerPlayer(p)
	return p, char, hrp, hum, bp
end

-- Test Body
{body}

print(string.format("SUMMARY|%d|%d", passed, failed))
if failed > 0 then
	error("Suite #14 had " .. tostring(failed) .. " failure(s)")
end
"""


def _load_src(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _collect_shared_modules(overrides: dict[str, str] | None = None) -> dict[str, str]:
    mods: dict[str, str] = {}
    for p in sorted(SRC_SHARED.rglob("*.luau")):
        mods[p.stem] = _load_src(p)
    if overrides:
        mods.update(overrides)
    return mods


_STUB_REMOTES = """
local M = {}
local function makeEv()
	return {
		FireClient = function() end,
		FireAllClients = function() end,
		OnServerEvent = { Connect = function() return { Disconnect = function() end } end },
	}
end
local cache = {}
function M.getEvent(name)
	if not cache[name] then cache[name] = makeEv() end
	return cache[name]
end
function M.getUnreliableEvent(name)
	if not cache["u:" .. tostring(name)] then cache["u:" .. tostring(name)] = makeEv() end
	return cache["u:" .. tostring(name)]
end
return M
"""

_STUB_ADMIN_RBAC = """
local M = {}
function M.isAuthorizedDeveloper() return false end
function M.isDeveloperExempt() return false end
function M.hasRole() return false end
function M.getRole() return "Player" end
function M.init() end
return M
"""


def _run_luau(code: str, luau_bin: Path, label: str) -> tuple[int, int, str]:
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as f:
        f.write(code)
        tmp_path = Path(f.name)
    try:
        proc = subprocess.run([str(luau_bin), str(tmp_path)], text=True, capture_output=True, timeout=30)
    finally:
        tmp_path.unlink(missing_ok=True)
    out = (proc.stdout or "") + (proc.stderr or "")
    print(f"\n--- {label} ---")
    for ln in out.splitlines():
        if ln.startswith("[PASS]") or ln.startswith("[FAIL]"):
            print(" ", ln)
    if proc.returncode != 0:
        print(out, file=sys.stderr)
        return 0, 1, out
    m = re.search(r"SUMMARY\|(\d+)\|(\d+)", out)
    if not m:
        print(f"Missing SUMMARY line in {label}:\n{out}", file=sys.stderr)
        return 0, 1, out
    return int(m.group(1)), int(m.group(2)), out


def main() -> int:
    print("=" * 72)
    print("SUITE #14: EDGE-CASE HARDENING (B1-B10) & BINARY FUZZ")
    print("=" * 72)

    luau_bin = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
    luac_bin = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")
    if not luau_bin.exists():
        print(f"ERROR: luau binary not found at {luau_bin}", file=sys.stderr)
        return 2
    if not luac_bin.exists():
        print(f"ERROR: luau-compile binary not found at {luac_bin}", file=sys.stderr)
        return 2

    total_pass = 0
    total_fail = 0

    # =========================================================================
    # Group 1: B1 & B5 — HerbPodAndAwakeningService.clearPlayer + SafeZone guard
    # =========================================================================
    main_srv_txt = _load_src(SRC_SERVER / "Main.server.luau")
    if "HerbPodAndAwakeningService.clearPlayer(leaving)" in main_srv_txt:
        total_pass += 1
        print("\n--- B1 Static Wiring Check ---")
        print("  [PASS] B1 Main.server.luau passes leaving (Player) to HerbPodAndAwakeningService.clearPlayer")
    else:
        total_fail += 1
        print("\n--- B1 Static Wiring Check ---")
        print("  [FAIL] B1 Main.server.luau does NOT pass leaving (Player) to HerbPodAndAwakeningService.clearPlayer")

    b1_b5_modules = {
        "RemoteSanitizer": _load_src(SRC_SHARED / "RemoteSanitizer.luau"),
        "MoveAwakeningConfig": _load_src(SRC_SHARED / "MoveAwakeningConfig.luau"),
        "PbrPalette": _load_src(SRC_SHARED / "PbrPalette.luau"),
        "SpiritHerbRegistry": """
local M = {}
local HERBS = {
	flame_herb = { id = "flame_herb", name = "Cinder Leaf", rarity = "Common", family = "Elemental", rgb = {180, 90, 60} },
	frost_herb = { id = "frost_herb", name = "Frost Lotus", rarity = "Rare", family = "Elemental", rgb = {90, 150, 190} },
}
function M.get(id) return HERBS[id] end
M.BY_ID = HERBS
return M
""",
        "Remotes": """
local M = {}
local ev = { FireClient = function() end, FireAllClients = function() end, OnServerEvent = { Connect = function() return { Disconnect = function() end } end } }
function M.getEvent() return ev end
function M.getUnreliableEvent() return ev end
return M
""",
        "HerbPodAndAwakeningService": _load_src(SRC_SERVER / "HerbPodAndAwakeningService.luau"),
    }
    b1_b5_body = r"""
local HerbPod = _loadModule("HerbPodAndAwakeningService")
local sessions = {}
local inSafeZone = true
local inCombat = false
local notifications = {}

local mockPds = {
	getSession = function(p) return sessions[p.UserId] end,
	syncClient = function() end,
	notify = function(p, msg) table.insert(notifications, { uid = p.UserId, msg = msg }) end,
}
local mockLoadout = {
	isInCombat = function() return inCombat end,
}
local mockCombat = {
	isPlayerInSafeZone = function() return inSafeZone end,
}
HerbPod.init({
	PlayerDataService = mockPds,
	LoadoutExclusivityService = mockLoadout,
	CombatService = mockCombat,
})

local function setupPlayer(uid)
	local p, char, hrp, hum, bp = makeMockPlayer(uid, "HerbP" .. uid, Vector3.new(0, 10, 0))
	sessions[uid] = {
		dirty = false,
		profile = {
			activeHerbId = nil,
			herbStorageBag = { flame_herb = 1 },
			moveProficiency = {},
			awakenedMoves = {},
		},
	}
	return p, hum
end

-- B1a: clearPlayer accepts Player object & auto-vaults held pod cleanly
local p1 = setupPlayer(101)
local okG1 = HerbPod.grantHeldPod(p1, "flame_herb")
check(okG1 and HerbPod.getHeldPod(p1) ~= nil, "B1 grantHeldPod equips pod for Player 101")
local tool1 = HerbPod.getHeldPod(p1).tool
sessions[101].profile.herbStorageBag.flame_herb = 0
local okClearObj = pcall(HerbPod.clearPlayer, p1)
check(okClearObj and HerbPod.getHeldPod(p1) == nil, "B1 clearPlayer(Player) succeeds and clears held pod")
check(sessions[101].profile.herbStorageBag.flame_herb == 1, "B1 clearPlayer(Player) vaults herb back without loss")
check(tool1 == nil or tool1.Destroyed == true, "B1 clearPlayer(Player) destroys 3D pod tool")

-- B1b: clearPlayer accepts raw number userId (even after Player left registry)
local p2 = setupPlayer(102)
local okG2 = HerbPod.grantHeldPod(p2, "flame_herb")
check(okG2 and HerbPod.getHeldPod(p2) ~= nil, "B1 grantHeldPod equips pod for Player 102")
local tool2 = HerbPod.getHeldPod(p2).tool
unregisterPlayer(p2)
local okClearNum = pcall(HerbPod.clearPlayer, 102)
check(okClearNum and HerbPod.getHeldPod(p2) == nil, "B1 clearPlayer(number userId) succeeds safely without crash")
check(tool2 == nil or tool2.Destroyed == true, "B1 clearPlayer(number userId) destroys orphaned pod tool")

-- B1c: clearPlayer safely ignores nil / wrong types
local okNil = pcall(HerbPod.clearPlayer, nil)
local okStr = pcall(HerbPod.clearPlayer, "not_a_player")
check(okNil and okStr, "B1 clearPlayer safely ignores nil and string inputs")

-- B5: enforceSafeZonePodGuard auto-vaults on all 4 explicit reasons without herb loss
local reasons = { "left_safe_zone", "combat", "grapple", "boat_seat" }
for idx, rsn in ipairs(reasons) do
	local uid = 200 + idx
	local p = setupPlayer(uid)
	sessions[uid].profile.herbStorageBag.flame_herb = 0
	local okG = HerbPod.grantHeldPod(p, "flame_herb")
	local held = HerbPod.getHeldPod(p)
	local tool = held and held.tool
	local vaulted, msg = HerbPod.enforceSafeZonePodGuard(p, rsn)
	check(
		okG and vaulted == true and HerbPod.getHeldPod(p) == nil
			and sessions[uid].profile.herbStorageBag.flame_herb == 1
			and (tool == nil or tool.Destroyed == true)
			and type(msg) == "string" and string.find(msg, rsn, 1, true) ~= nil,
		"B5 enforceSafeZonePodGuard auto-vaults on reason='" .. rsn .. "'",
		tostring(msg)
	)
end

-- B5 implicit checks: outside safe zone, in combat, seated
local pImp, humImp = setupPlayer(250)
sessions[250].profile.herbStorageBag.flame_herb = 0
inSafeZone = true; inCombat = false
HerbPod.grantHeldPod(pImp, "flame_herb")
local vNoop = HerbPod.enforceSafeZonePodGuard(pImp)
check(vNoop == false and HerbPod.getHeldPod(pImp) ~= nil, "B5 guard does NOT vault when safely standing in Safe Zone")

inSafeZone = false
local vZone = HerbPod.enforceSafeZonePodGuard(pImp)
check(vZone == true and sessions[250].profile.herbStorageBag.flame_herb == 1, "B5 guard auto-vaults implicitly when outside Safe Zone")

inSafeZone = true; inCombat = true
sessions[250].profile.herbStorageBag.flame_herb = 0
HerbPod.grantHeldPod(pImp, "flame_herb")
local vCombat = HerbPod.enforceSafeZonePodGuard(pImp)
check(vCombat == true and sessions[250].profile.herbStorageBag.flame_herb == 1, "B5 guard auto-vaults implicitly when in combat")

inCombat = false; humImp.SeatPart = makeInstance("VehicleSeat", "Helm")
sessions[250].profile.herbStorageBag.flame_herb = 0
HerbPod.grantHeldPod(pImp, "flame_herb")
local vSeat = HerbPod.enforceSafeZonePodGuard(pImp)
check(vSeat == true and sessions[250].profile.herbStorageBag.flame_herb == 1, "B5 guard auto-vaults implicitly when seated in boat")
"""
    p, f, _ = _run_luau(_build_luau_harness(b1_b5_modules, b1_b5_body), luau_bin, "B1 & B5: HerbPodAndAwakeningService")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 2: B2, B3, B4 — SparringAndPresetsService + CombatService.canPvpDamage
    # =========================================================================
    b234_modules = _collect_shared_modules({
        "Remotes": _STUB_REMOTES,
        "AdminRBACService": _STUB_ADMIN_RBAC,
        "SparringAndPresetsService": _load_src(SRC_SERVER / "SparringAndPresetsService.luau"),
        "CombatService": _load_src(SRC_SERVER / "CombatService.luau"),
    })
    b234_body = r"""
local Spar = _loadModule("SparringAndPresetsService")
local Combat = _loadModule("CombatService")
local Sanitizer = _loadModule("RemoteSanitizer")
local StatCfg = _loadModule("StatConfig")

local fakeClock = 100.0   -- os.clock()-scale timestamp
local fakeWall = 1766810000 -- os.time()-scale timestamp
local sessions = {}
local resetCalls = {}
local marqueeClearCalls = {}
local mercyCleared = {}
local pvpKills = 0

local mockPds = {
	getSession = function(p) return sessions[p.UserId] end,
	syncClient = function() end,
	applyDerivedStats = function() end,
	notify = function() end,
	getAllSessions = function() return sessions end,
}
local mockCooldown = {
	resetCooldownsForSpar = function(target)
		local uid = type(target) == "number" and target or target.UserId
		resetCalls[uid] = (resetCalls[uid] or 0) + 1
	end,
	isDeveloperExempt = function() return false end,
	isInUse = function() return false end,
}
local mockMarquee = {
	clearPlayer = function(uid)
		marqueeClearCalls[uid] = (marqueeClearCalls[uid] or 0) + 1
	end,
}
local mockRemotes = {
	getEvent = function()
		return {
			OnServerEvent = makeSignal(),
			FireClient = function() end,
			FireAllClients = function() end,
		}
	end,
}
local mockIslands = {
	getById = function(id)
		if id == "tarot_sanctuary" then
			return { id = "tarot_sanctuary", center = Vector3.new(0, 0, 0), radius = 120, isSafeZone = true }
		end
		return nil
	end,
	getSafeZoneRadius = function() return 120 end,
	LIST = {
		{ id = "tarot_sanctuary", center = Vector3.new(0, 0, 0), radius = 120, isSafeZone = true },
	},
}
local mockSocial = {
	hasMercyShield = function(p)
		local s = sessions[p.UserId]
		return s ~= nil and (s.profile.pvpMercyUntil or 0) > fakeWall
	end,
	clearMercyShield = function(p)
		mercyCleared[p.UserId] = true
		sessions[p.UserId].profile.pvpMercyUntil = 0
	end,
	onPvpKill = function() pvpKills += 1 end,
}

Spar.init({
	players = game:GetService("Players"),
	remotes = mockRemotes,
	playerDataService = mockPds,
	remoteSanitizer = Sanitizer,
	islands = mockIslands,
	statConfig = StatCfg,
	collectionService = game:GetService("CollectionService"),
	abilityCooldownService = mockCooldown,
	marqueeSetPieceService = mockMarquee,
	nowFn = function() return fakeWall end,
	clockFn = function() return fakeClock end,
})
Combat.init({
	PlayerDataService = mockPds,
	AbilityCooldownService = mockCooldown,
	SocialCodexService = mockSocial,
	SparringAndPresetsService = Spar,
	LoadoutExclusivityService = { tagCombat = function() end, isInCombat = function() return false end },
	EnemyAIServer = { getEnemiesFolder = function() return makeInstance("Folder", "Enemies") end, fireCombatFeedbackNearby = function() end },
	PresenceSuppressionService = { evaluateForPlayer = function() return { active = false, cooldownPenalty = 0 } end },
	PhenomenaClockService = { getSnapshot = function() return { isNight = false } end },
	Islands = mockIslands,
})

local function makeFighter(uid, name, pos)
	local p, char, hrp, hum = makeMockPlayer(uid, name, pos)
	p:SetAttribute("InSafeZone", true)
	p:SetAttribute("CurrentIslandId", "tarot_sanctuary")
	sessions[uid] = {
		dirty = false,
		inSafeZone = true,
		currentIslandId = "tarot_sanctuary",
		energy = 40,
		maxEnergy = 100,
		combatTagUntil = 0,
		activeCastingUid = "skill_z",
		skillCooldowns = { z = 999 },
		profile = {
			level = 50,
			lastIslandId = "tarot_sanctuary",
			aura = 123456,
			pvpMercyUntil = fakeWall + 900,
			activeHerbId = "flame_herb",
			ownedPermHerbs = { flame_herb = true },
			activeCombatStyleId = "harbor_street_brawling",
			ownedCombatStyles = { harbor_street_brawling = true },
			equippedWeapon = "rusty_cutlass",
			ownedWeapons = { rusty_cutlass = true },
			equippedAccessoryId = "brass_locket",
			ownedAccessories = { brass_locket = true },
			ownedBossAccessories = { boss_crown = true },
			activeRelicId = "silver_compass",
			ownedRelics = { silver_compass = true },
			statPoints = 20,
			stats = {
				Melee = 11, Defense = 11, Sword = 1, Gun = 1, SpiritHerb = 1,
				PathwaySpirituality = 1, AuraResonance = 1, TempoAgility = 1,
				TenacityWillpower = 1, PrecisionFerocity = 1,
			},
			buildPresets = {},
		},
	}
	hum.Health = 35
	hum.MaxHealth = 100
	return p, hum
end

-- Place a SparringRingPad tag inside Safe Zone
local pad = makeInstance("Part", "SparringRingPad")
pad.Position = Vector3.new(0, 10, 0)
game:GetService("CollectionService"):AddTag(pad, "SparringRingPad")

local pA, humA = makeFighter(301, "FighterA", Vector3.new(2, 10, 0))
local pB, humB = makeFighter(302, "FighterB", Vector3.new(4, 10, 0))
local pC, humC = makeFighter(303, "BystanderC", Vector3.new(6, 10, 0))

-- B2: loadBuildPreset uses clockFn() (os.clock), NOT nowFn() (os.time)
local savedOk = Spar.saveBuildPreset(pA, "PvP")
check(savedOk == true, "B2 saveBuildPreset succeeds in Safe Zone")
sessions[301].combatTagUntil = fakeClock + 5.0 -- 105.0 (far below os.time()!)
local blockedOk, blockedMsg = Spar.loadBuildPreset(pA, "PvP")
check(blockedOk == false and string.find(blockedMsg, "combat", 1, true) ~= nil,
	"B2 loadBuildPreset blocks mid-combat swap when combatTagUntil > clockFn() despite os.time() >> combatTagUntil",
	tostring(blockedMsg))
fakeClock = 106.0
local unblockedOk = Spar.loadBuildPreset(pA, "PvP")
check(unblockedOk == true, "B2 loadBuildPreset succeeds once clockFn() >= combatTagUntil")

-- B3: Sparring Ring Safe-Zone opponent allowed, third-party blocked, 0 Aura/Mercy mutation, reset+clear on end/exit/KO/disconnect
local function startDuel(a, b)
	local okI = Spar.handleSparringAction(a, { action = "Invite", targetUserId = b.UserId, mode = "1v1" })
	local okA = Spar.handleSparringAction(b, { action = "Accept" })
	return okI and okA
end

local auraA_before, mercyA_before = sessions[301].profile.aura, sessions[301].profile.pvpMercyUntil
local auraB_before, mercyB_before = sessions[302].profile.aura, sessions[302].profile.pvpMercyUntil

check(startDuel(pA, pB), "B3 1v1 sparring duel starts inside Safe Zone")
check(Spar.areSparringOpponents(301, 302) == true, "B3 areSparringOpponents(A, B) == true")
check(Spar.isThirdPartyBlocked(303, 301) == true and Spar.isThirdPartyBlocked(301, 303) == true,
	"B3 isThirdPartyBlocked blocks bystander C -> A and A -> C")
check(Combat.canPvpDamage(pA, pB) == true, "B3 CombatService.canPvpDamage allows sparring opponents inside Safe Zone even with Mercy Shield")
check(Combat.canPvpDamage(pC, pA) == false and Combat.canPvpDamage(pA, pC) == false,
	"B3 CombatService.canPvpDamage blocks third-party bystander damage")

-- Apply lethal sparring hit via real CombatService.applyPvpDamage
humB.Health = 10
local hitOk = Combat.applyPvpDamage(pA, pB, 500, "Melee", false, false, "TEST_KO", false, false)
check(hitOk == true, "B3 CombatService.applyPvpDamage applies sparring hit")
check(Spar.isInSparringMatch(301) == false and Spar.isInSparringMatch(302) == false,
	"B3 lethal sparring hit ends match cleanly via finishMatchForKnockout")
check(humB.Health == humB.MaxHealth and sessions[302].energy == sessions[302].maxEnergy,
	"B3 match end restores HP/Energy without killing target")
check(sessions[301].profile.aura == auraA_before and sessions[302].profile.aura == auraB_before,
	"B3 0 Aura risked/mutated on sparring KO")
check(sessions[301].profile.pvpMercyUntil == mercyA_before and sessions[302].profile.pvpMercyUntil == mercyB_before
	and not mercyCleared[301] and not mercyCleared[302],
	"B3 Mercy Shield completely untouched by sparring duel")
check((resetCalls[301] or 0) >= 1 and (resetCalls[302] or 0) >= 1
	and sessions[301].activeCastingUid == nil and sessions[302].activeCastingUid == nil,
	"B3 AbilityCooldownService.resetCooldownsForSpar called & activeCastingUid cleared on KO")
check((marqueeClearCalls[301] or 0) >= 1 and (marqueeClearCalls[302] or 0) >= 1,
	"B3 MarqueeSetPieceService.clearPlayer called on KO")
check(pvpKills == 0, "B3 SocialCodexService.onPvpKill NOT called on sparring KO")

-- Check LeaveRing & Disconnect (clearPlayer) also invoke cooldown reset & marquee clear
local r301, m301 = resetCalls[301] or 0, marqueeClearCalls[301] or 0
check(startDuel(pA, pB), "B3 duel #2 started for LeaveRing test")
local okLeave = Spar.handleSparringAction(pA, { action = "LeaveRing" })
check(okLeave and (resetCalls[301] or 0) > r301 and (marqueeClearCalls[301] or 0) > m301,
	"B3 LeaveRing invokes resetCooldownsForSpar & MarqueeSetPieceService.clearPlayer")

local r302, m302 = resetCalls[302] or 0, marqueeClearCalls[302] or 0
check(startDuel(pA, pB), "B3 duel #3 started for disconnect test")
Spar.clearPlayer(301)
check((resetCalls[302] or 0) > r302 and (marqueeClearCalls[302] or 0) > m302
	and Spar.isInSparringMatch(302) == false,
	"B3 clearPlayer (disconnect) ends match and invokes resetCooldownsForSpar & MarqueeSetPieceService.clearPlayer")

-- Check non-sparring pair is NOT third-party blocked
check(Spar.isThirdPartyBlocked(301, 303) == false, "B3 isThirdPartyBlocked returns false when neither player is sparring")

-- B4: Ownership checks (incl. ownedBossAccessories) & NaN/Inf/negative/over-budget stat rejection
local profA = sessions[301].profile
profA.buildPresets["Boss Farm"] = {
	slotName = "Boss Farm",
	savedAt = fakeWall,
	activeHerbId = "traded_perm_herb",          -- unowned -> skip
	activeCombatStyleId = "traded_style",       -- unowned -> skip
	equippedWeapon = "traded_sword",            -- unowned -> skip
	equippedAccessoryId = "boss_crown",         -- owned in ownedBossAccessories -> ALLOW!
	activeRelicId = "traded_relic",             -- unowned -> skip
	statMelee = 5, statDefense = 5, statSword = 1, statGun = 1, statSpiritHerb = 1,
	statPathwaySpirituality = 1, statAuraResonance = 1, statTempoAgility = 1,
	statTenacityWillpower = 1, statPrecisionFerocity = 1,
}
local b4Ok1, b4Msg1 = Spar.loadBuildPreset(pA, "Boss Farm")
check(b4Ok1 == true
	and profA.activeHerbId == "flame_herb"
	and profA.activeCombatStyleId == "harbor_street_brawling"
	and profA.equippedWeapon == "rusty_cutlass"
	and profA.activeRelicId == "silver_compass"
	and profA.equippedAccessoryId == "boss_crown",
	"B4 loadBuildPreset skips unowned herb/style/weapon/relic & accepts ownedBossAccessories",
	tostring(b4Msg1))

-- Unowned accessory skipped too
profA.buildPresets["Naval"] = {
	slotName = "Naval",
	savedAt = fakeWall,
	equippedAccessoryId = "traded_accessory",
	statMelee = 1, statDefense = 1, statSword = 1, statGun = 1, statSpiritHerb = 1,
	statPathwaySpirituality = 1, statAuraResonance = 1, statTempoAgility = 1,
	statTenacityWillpower = 1, statPrecisionFerocity = 1,
}
local _, b4MsgAcc = Spar.loadBuildPreset(pA, "Naval")
check(profA.equippedAccessoryId == "boss_crown" and string.find(b4MsgAcc, "accessory unowned", 1, true) ~= nil,
	"B4 loadBuildPreset skips unowned accessory", tostring(b4MsgAcc))

-- Reject NaN, +inf, -inf, negative, fractional, over-cap, and over-budget stats
local badStatCases = {
	{ name = "NaN", val = 0 / 0 },
	{ name = "+inf", val = math.huge },
	{ name = "-inf", val = -math.huge },
	{ name = "negative", val = -10 },
	{ name = "zero", val = 0 },
	{ name = "fractional", val = 3.5 },
	{ name = "over_cap", val = (StatCfg.STAT_CAP or 2500) + 1 },
	{ name = "over_budget", val = 100 },
}
for _, bc in ipairs(badStatCases) do
	profA.stats.Melee = 5
	profA.stats.Defense = 5
	profA.statPoints = 32
	profA.buildPresets["PvP"] = {
		slotName = "PvP",
		savedAt = fakeWall,
		statMelee = bc.val,
		statDefense = 5,
		statSword = 1, statGun = 1, statSpiritHerb = 1,
		statPathwaySpirituality = 1, statAuraResonance = 1, statTempoAgility = 1,
		statTenacityWillpower = 1, statPrecisionFerocity = 1,
	}
	local okBad, msgBad = Spar.loadBuildPreset(pA, "PvP")
	check(okBad == true and profA.stats.Melee == 5 and profA.statPoints == 32
		and (string.find(msgBad, "stats invalid", 1, true) ~= nil or string.find(msgBad, "stats exceed budget", 1, true) ~= nil),
		"B4 rejects bad stat allocation: " .. bc.name,
		tostring(msgBad))
end
"""
    p, f, _ = _run_luau(_build_luau_harness(b234_modules, b234_body), luau_bin, "B2, B3 & B4: SparringAndPresetsService + CombatService")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 3: B6 — NavalCargoAndScrollService.onBoatDestroyedOrRecalled
    # =========================================================================
    b6_modules = _collect_shared_modules({
        "Remotes": _STUB_REMOTES,
        "NavalCargoAndScrollService": _load_src(SRC_SERVER / "NavalCargoAndScrollService.luau"),
    })
    b6_body = r"""
local Cargo = _loadModule("NavalCargoAndScrollService")
local Cfg = _loadModule("NavalCargoAndModsConfig")
local Atlas = _loadModule("IslandCoordinateAtlas")

local crateId = (Cfg.CARGO_CRATE_ORDER and Cfg.CARGO_CRATE_ORDER[1]) or "StandardCrate"
local originId = "north_docks"
local sessions = {}
local toasts = {}

local mockPds = {
	getSession = function(p) return sessions[p.UserId] end,
	syncClient = function() end,
	notify = function(p, msg) table.insert(toasts, msg) end,
}
Cargo.setDependencies({
	PlayerDataService = mockPds,
	BoatService = {},
})

local function makeShip(name)
	local ship = makeInstance("Model", name)
	ship.Parent = Workspace
	local hull = makeInstance("Part", "Hull")
	hull.Size = Vector3.new(10, 4, 24)
	hull.Position = Vector3.new(0, 2, 0)
	hull.CFrame = CFrame.new(0, 2, 0)
	ship:AddChild(hull)
	ship.PrimaryPart = hull
	return ship
end

local pShip = makeMockPlayer(401, "Captain401", Vector3.new(0, 6, 0))
sessions[401] = {
	dirty = false,
	profile = { verits = 1000000, tarots = 500, cargoRunsCompleted = 0, inventory = {} },
}

for _, reason in ipairs({ "sunk", "recalled", "phenomenon_evacuation" }) do
	local ship = makeShip("Ship_" .. reason)
	local okBuy, stateOrErr = Cargo.buyCargoCrate(pShip, crateId, originId, ship)
	check(okBuy == true and Cargo.getActiveCargo(401) ~= nil, "B6 buyCargoCrate succeeds for reason=" .. reason, tostring(stateOrErr))
	local active = Cargo.getActiveCargo(401)
	local crateModel = active and active.crateModel

	-- Mismatched boatModel must NOT clear active cargo
	local otherShip = makeShip("OtherShip_" .. reason)
	local ignored = Cargo.onBoatDestroyedOrRecalled(401, otherShip, reason)
	check(ignored == false and Cargo.getActiveCargo(401) ~= nil, "B6 ignores mismatched boatModel for reason=" .. reason)

	local cleared = Cargo.onBoatDestroyedOrRecalled(401, ship, reason)
	check(cleared == true and Cargo.getActiveCargo(401) == nil, "B6 clears active cargo on reason=" .. reason)
	check(crateModel == nil or crateModel.Destroyed == true, "B6 destroys welded crateModel on reason=" .. reason)
end

check(Cargo.onBoatDestroyedOrRecalled(401, nil, "sunk") == false, "B6 returns false when no active cargo exists")
"""
    p, f, _ = _run_luau(_build_luau_harness(b6_modules, b6_body), luau_bin, "B6: NavalCargoAndScrollService")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 4: B7 — MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit
    # =========================================================================
    b7_modules = {
        "RemoteSanitizer": _load_src(SRC_SHARED / "RemoteSanitizer.luau"),
        "MarqueeSetPieceConfig": _load_src(SRC_SHARED / "MarqueeSetPieceConfig.luau"),
        "MarqueeSetPieceService": _load_src(SRC_SERVER / "MarqueeSetPieceService.luau"),
    }
    b7_body = r"""
local Marquee = _loadModule("MarqueeSetPieceService")
local vfxEvents = {}
Marquee.init({
	onVfxBroadcast = function(_origin, _rad, payload)
		table.insert(vfxEvents, payload)
	end,
	getPlayerState = function(p)
		return Vector3.new(10, 10, 10), 100, 100, 100
	end,
	teleportPlayer = function() return true end,
})

local pM = makeMockPlayer(501, "Caster501", Vector3.new(10, 10, 10))
pM:SetAttribute("BlueDragonFlightActive", true)
pM:SetAttribute("MarqueeFlightActive", true)

-- Spawn surge_field dome, gate portal, phoenix ash-shield, mist decoy, and temporal anchor samples
local okDome = Marquee.tryExecuteSetPiece(pM, "surge_field", "Z", { targetPos = Vector3.new(20, 10, 10) })
local okGate = Marquee.tryExecuteSetPiece(pM, "gate", "C", { targetPos = Vector3.new(30, 10, 10) })
local okMist = Marquee.triggerMistDecoySwap(pM, { targetPos = Vector3.new(14, 10, 10) })
Marquee.tryExecuteSetPiece(pM, "phoenix", "V", { mode = "ash_shield" })
Marquee.recordTemporalSample(501, Vector3.new(10, 10, 10), 100, 100, os.clock() - 0.5)
Marquee.recordTemporalSample(501, Vector3.new(12, 10, 10), 95, 90, os.clock())

local activeBefore = Marquee.getActiveInstancesForPlayer(501)
check(okDome and okGate and okMist and #activeBefore >= 2,
	"B7 spawned dome + portal + mist decoy active instances",
	"count=" .. tostring(#activeBefore))

Marquee.clearPlayerOnSafeZoneOrTransit(501, "safe_zone")

check(#Marquee.getActiveInstancesForPlayer(501) == 0 and Marquee.getActiveCount() == 0,
	"B7 clearPlayerOnSafeZoneOrTransit removes all domes, portals & mist decoys")
local ashArmed = Marquee.triggerAshShieldIfArmed(501)
check(ashArmed == false, "B7 ash-shield cleared on safe-zone/transit")
check(pM:GetAttribute("BlueDragonFlightActive") == false and pM:GetAttribute("MarqueeFlightActive") == false,
	"B7 flight flags reset to false on safe-zone/transit")

-- Verify second pass for sea_transit with NaN userId safety
local okNan = pcall(Marquee.clearPlayerOnSafeZoneOrTransit, 0 / 0, "sea_transit")
check(okNan, "B7 clearPlayerOnSafeZoneOrTransit safely ignores NaN userId")
"""
    p, f, _ = _run_luau(_build_luau_harness(b7_modules, b7_body), luau_bin, "B7: MarqueeSetPieceService")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 5: B8 — MeleeDepthService + AbilityCooldownService InUseLock & 1.75s stun
    # =========================================================================
    b8_modules = _collect_shared_modules({
        "Remotes": _STUB_REMOTES,
        "AdminRBACService": _STUB_ADMIN_RBAC,
        "AbilityCooldownService": _load_src(SRC_SERVER / "AbilityCooldownService.luau"),
        "MeleeDepthService": _load_src(SRC_SERVER / "MeleeDepthService.luau"),
    })
    b8_body = r"""
local CombatCfg = _loadModule("CombatConfig")
local CdSvc = _loadModule("AbilityCooldownService")
local Melee = _loadModule("MeleeDepthService")

Melee.init({
	abilityCooldownService = CdSvc,
})

local p1 = makeMockPlayer(601, "Duelist1", Vector3.new(0, 10, 0))
local p2 = makeMockPlayer(602, "Duelist2", Vector3.new(2, 10, 0))

-- Helper to confirm InUseLock released WITHOUT starting a fake full cooldown
local function testLockRelease(label, player, uid, actionFn)
	CdSvc.clearAll(player)
	local started = CdSvc.beginUse(player, "Melee:Z")
	check(started == true and CdSvc.isInUse(player, "Melee:Z") == true, label .. " setup acquires InUseLock")
	actionFn()
	local stillInUse = CdSvc.isInUse(player, "Melee:Z")
	local onCd = CdSvc.getRemainingAtTime(player, "Melee:Z") > 0
	check(stillInUse == false and onCd == false, label .. " releases InUseLock with zero fake cooldown")
end

testLockRelease("B8 tryFeint", p1, 601, function()
	local res = Melee.tryFeint(601, 0.05, 10.0, "R")
	check(res.ok == true, "B8 tryFeint succeeds within startup window")
end)

testLockRelease("B8 checkClash (attacker & defender)", p1, 601, function()
	CdSvc.clearAll(p2)
	CdSvc.beginUse(p2, "Melee:Z")
	Melee.recordHeavyAttack(601, "Heavy", 20.00, Vector3.new(0, 10, 0))
	Melee.recordHeavyAttack(602, "Heavy", 20.04, Vector3.new(2, 10, 0))
	local res = Melee.checkClash(601, 602, 20.05)
	check(res.clashed == true, "B8 checkClash triggers within 90ms window")
	check(CdSvc.isInUse(p2, "Melee:Z") == false and CdSvc.getRemainingAtTime(p2, "Melee:Z") <= 0,
		"B8 checkClash releases defender InUseLock with zero fake cooldown")
end)

testLockRelease("B8 clearPlayer", p1, 601, function()
	Melee.clearPlayer(601)
end)

-- Preserve 1.75s Power Bomb stun buffer on Air-Slam
local launchRes = Melee.tryAerialLaunch(601, Melee.AERIAL_LAUNCH_STEP, true, 602, 30.0)
check(launchRes.ok == true, "B8 tryAerialLaunch opens aerial window")
local slamRes = Melee.tryAirSlam(601, CombatCfg.POWER_BOMB_STEP, 602, 30.1, true)
check(slamRes.ok == true and slamRes.stunSec >= 1.75 and slamRes.stunSec == CombatCfg.BUFFERED_STUN_SEC,
	"B8 tryAirSlam preserves 1.75s Power Bomb stun buffer",
	"stunSec=" .. tostring(slamRes.stunSec))
"""
    p, f, _ = _run_luau(_build_luau_harness(b8_modules, b8_body), luau_bin, "B8: MeleeDepthService + AbilityCooldownService")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 6: B9 — BinaryPacketCodec & RemoteSanitizer.assertBinaryBuffer Fuzz
    # =========================================================================
    b9_modules = {
        "BinaryPacketCodec": _load_src(SRC_SHARED / "BinaryPacketCodec.luau"),
        "RemoteSanitizer": _load_src(SRC_SHARED / "RemoteSanitizer.luau"),
    }
    b9_body = r"""
local Codec = _loadModule("BinaryPacketCodec")
local San = _loadModule("RemoteSanitizer")

-- 1. Valid round-trip baselines
local lcBuf = Codec.packLagCompSnapshot(12.5, 424242, 100.25, 20.5, -35.75, 1.5, 0xA5)
local lcOut = Codec.unpackLagCompSnapshot(lcBuf)
check(lcOut ~= nil and lcOut.userId == 424242 and lcOut.flags == 0xA5, "B9 LagComp round-trip OK")

local tfBuf = Codec.packTurretFire(99, 3, 7, 1.0, 2.0, 3.0, 50.0)
local tfOut = Codec.unpackTurretFire(tfBuf)
check(tfOut ~= nil and tfOut.shipId == 99 and tfOut.turretIdx == 3 and tfOut.ammoType == 7, "B9 TurretFire round-trip OK")

local csBuf = Codec.packCooldownSync(0x12345678, 99.5, 0x0305)
local csOut = Codec.unpackCooldownSync(csBuf)
check(csOut ~= nil and csOut.skillHash == 0x12345678 and csOut.flags == 0x0305, "B9 CooldownSync round-trip OK")

-- 2. Malformed type & length fuzz corpus
local badInputs = {
	{ name = "nil", v = nil },
	{ name = "empty_table", v = {} },
	{ name = "array_table", v = { 1, 2, 3, 4 } },
	{ name = "empty_string", v = "" },
	{ name = "short_string", v = "hello" },
	{ name = "24b_string", v = string.rep("A", 24) },
	{ name = "number", v = 12345 },
	{ name = "boolean", v = true },
	{ name = "buf_0B", v = buffer.create(0) },
	{ name = "buf_1B", v = buffer.create(1) },
	{ name = "buf_9B", v = buffer.create(9) },
	{ name = "buf_11B", v = buffer.create(11) },
	{ name = "buf_23B", v = buffer.create(23) },
	{ name = "buf_25B", v = buffer.create(25) },
	{ name = "buf_64B", v = buffer.create(64) },
}

local fuzzRejectFails = 0
for _, item in ipairs(badInputs) do
	local ok1, r1 = pcall(Codec.unpackLagCompSnapshot, item.v)
	if not ok1 or r1 ~= nil then fuzzRejectFails += 1; print("  BAD LC: " .. item.name) end

	local ok2, r2 = pcall(Codec.unpackTurretFire, item.v)
	if not ok2 or r2 ~= nil then fuzzRejectFails += 1; print("  BAD TF: " .. item.name) end

	-- Note: CooldownSync expects 10B; all listed buffer sizes != 10
	local ok3, r3 = pcall(Codec.unpackCooldownSync, item.v)
	if not ok3 or r3 ~= nil then fuzzRejectFails += 1; print("  BAD CS: " .. item.name) end
end
check(fuzzRejectFails == 0, "B9 all 15 bad type/length inputs safely return nil across all 3 unpackers",
	"fails=" .. tostring(fuzzRejectFails))

-- 3. RemoteSanitizer.assertBinaryBuffer fuzz
local sanBad = { nil, {}, "abc", 123, false, buffer.create(0), buffer.create(1), buffer.create(9), buffer.create(25), buffer.create(64) }
local sanFails = 0
for idx, v in ipairs(sanBad) do
	local okS, res = pcall(San.assertBinaryBuffer, v, 24, 10)
	if not okS or res ~= false then sanFails += 1; print("  BAD SAN idx=" .. idx) end
end
check(sanFails == 0
	and San.assertBinaryBuffer(buffer.create(10), 24, 10) == true
	and San.assertBinaryBuffer(buffer.create(24), 24, 10) == true
	and San.assertBinaryBuffer(buffer.create(10), 0 / 0, 1) == false
	and San.assertBinaryBuffer(buffer.create(10), 24, -1) == false,
	"B9 RemoteSanitizer.assertBinaryBuffer rejects all invalid types/sizes/bounds")

-- 4. Bad version byte fuzz (0x00, 0x02, 0xFF)
local badVers = { 0x00, 0x02, 0xFF }
local verFails = 0
for _, ver in ipairs(badVers) do
	local b1 = Codec.packLagCompSnapshot(1, 2, 3, 4, 5, 0, 0)
	buffer.writeu8(b1, 23, ver)
	local ok1, r1 = pcall(Codec.unpackLagCompSnapshot, b1)
	if not ok1 or r1 ~= nil then verFails += 1 end

	local b2 = Codec.packTurretFire(1, 2, 3, 4, 5, 6, 7)
	-- High nibble of byte 6 stores version
	buffer.writeu8(b2, 6, bit32.bor(0x03, bit32.lshift(bit32.band(ver, 0x0F), 4)))
	local ok2, r2 = pcall(Codec.unpackTurretFire, b2)
	if not ok2 or r2 ~= nil then verFails += 1 end
end
check(verFails == 0, "B9 bad version bytes (0x00, 0x02, 0xFF) rejected cleanly with nil")

-- 5. NaN / +inf / -inf injected into EVERY f32 payload field
local nonFinites = { 0 / 0, math.huge, -math.huge }
local nanFails = 0
for _, nf in ipairs(nonFinites) do
	for _, off in ipairs({ 0, 8, 12, 16 }) do
		local b = Codec.packLagCompSnapshot(1, 2, 3, 4, 5, 0, 0)
		buffer.writef32(b, off, nf)
		local ok, r = pcall(Codec.unpackLagCompSnapshot, b)
		if not ok or r ~= nil then nanFails += 1 end
	end
	for _, off in ipairs({ 8, 12, 16, 20 }) do
		local b = Codec.packTurretFire(1, 2, 3, 4, 5, 6, 7)
		buffer.writef32(b, off, nf)
		local ok, r = pcall(Codec.unpackTurretFire, b)
		if not ok or r ~= nil then nanFails += 1 end
	end
	local bc = Codec.packCooldownSync(123, 45.0, 1)
	buffer.writef32(bc, 4, nf)
	local okc, rc = pcall(Codec.unpackCooldownSync, bc)
	if not okc or rc ~= nil then nanFails += 1 end
end
check(nanFails == 0, "B9 NaN/+inf/-inf float payloads rejected cleanly across all 3 codecs")

-- 6. Non-finite pack inputs sanitized without crashing and unpack as finite values
local packFails = 0
for _, nf in ipairs(nonFinites) do
	local ok1, b1 = pcall(Codec.packLagCompSnapshot, nf, nf, nf, nf, nf, nf, nf)
	local r1 = ok1 and Codec.unpackLagCompSnapshot(b1)
	if not ok1 or r1 == nil then packFails += 1 end

	local ok2, b2 = pcall(Codec.packTurretFire, nf, nf, nf, nf, nf, nf, nf)
	local r2 = ok2 and Codec.unpackTurretFire(b2)
	if not ok2 or r2 == nil then packFails += 1 end

	local ok3, b3 = pcall(Codec.packCooldownSync, nf, nf, nf)
	local r3 = ok3 and Codec.unpackCooldownSync(b3)
	if not ok3 or r3 == nil then packFails += 1 end
end
check(packFails == 0, "B9 non-finite pack inputs (NaN/+inf/-inf) sanitize to finite safe packets")
"""
    p, f, _ = _run_luau(_build_luau_harness(b9_modules, b9_body), luau_bin, "B9: BinaryPacketCodec & RemoteSanitizer Fuzz")
    total_pass += p
    total_fail += f

    # =========================================================================
    # Group 7: B10 — TitleRegistry Contiguous #001..#155 + 3 Admin & Renamed Titles
    # =========================================================================
    b10_modules = {
        "TitleRegistry": _load_src(SRC_SHARED / "TitleRegistry.luau"),
    }
    b10_body = r"""
local Reg = _loadModule("TitleRegistry")
check(#Reg.LIST == 158, "B10 TitleRegistry has exactly 158 titles", "got=" .. tostring(#Reg.LIST))

local normalCount = 0
local adminCount = 0
local badNumbers = {}
local seenNumbers = {}
for i, def in ipairs(Reg.LIST) do
	if def.adminOnly then
		adminCount += 1
	else
		normalCount += 1
		local expectedNum = string.format("#%03d", normalCount)
		if def.number ~= expectedNum then
			table.insert(badNumbers, string.format("%s=%s(exp %s)", def.id, tostring(def.number), expectedNum))
		end
	end
	if def.number == "#157" or def.number == "#158" then
		table.insert(badNumbers, "jump:" .. def.id .. "=" .. def.number)
	end
	if seenNumbers[def.number] then
		table.insert(badNumbers, "dup:" .. def.number)
	end
	seenNumbers[def.number] = true
end

check(normalCount == 155 and adminCount == 3 and #badNumbers == 0,
	"B10 contiguous #001..#155 + 3 admin titles with zero #157/#158 jumps or duplicates",
	string.format("normal=%d admin=%d bad=[%s]", normalCount, adminCount, table.concat(badNumbers, ",")))

local t035 = Reg.get("t035")
local t040 = Reg.get("t040")
local t046 = Reg.get("t046")
local t048 = Reg.get("t048")
local t154 = Reg.get("t154")
local t155 = Reg.get("t155")

check(t035 ~= nil and t035.name == "Starlight Keybearer", "B10 t035 renamed to Starlight Keybearer", t035 and t035.name)
check(t040 ~= nil and t040.name == "Warden of Bad Omen", "B10 t040 updated to Warden of Bad Omen", t040 and t040.name)
check(t046 ~= nil and t046.name == "Grand Archivist", "B10 t046 updated to Grand Archivist", t046 and t046.name)
check(t048 ~= nil and t048.name == "Quicksilver Oracle", "B10 t048 updated to Quicksilver Oracle", t048 and t048.name)
check(t154 ~= nil and t154.number == "#154" and t154.name == "Herb Collector", "B10 t154 is #154 Herb Collector")
check(t155 ~= nil and t155.number == "#155" and t155.name == "Storm Sailor", "B10 t155 is #155 Storm Sailor")
"""
    p, f, _ = _run_luau(_build_luau_harness(b10_modules, b10_body), luau_bin, "B10: TitleRegistry Contiguity & Renames")
    total_pass += p
    total_fail += f

    print("\n" + "=" * 72)
    print(f"SUITE #14 SUMMARY: {total_pass} PASSED | {total_fail} FAILED")
    print("=" * 72)
    return 0 if total_fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
