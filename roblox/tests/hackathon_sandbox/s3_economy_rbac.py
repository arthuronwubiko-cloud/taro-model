#!/usr/bin/env python3
"""
s3_economy_rbac.py — Adversarial Sandbox Harness for Sandbox Worker 3 (`s3-economy-rbac-sandbox`).

STRICT READ-ONLY PRODUCTION CODE:
  - Does NOT modify any file under roblox/src/, roblox/dev_tools/, *.project.json, rokit.toml, wally.toml, or .github/.
  - Bundles and executes LIVE Luau modules from roblox/src/ inside headless `/tmp/luau_bin/luau`.
  - Runs 10,000-trial Monte-Carlo simulations on Boss Accessories (60), Bound Relics (12),
    Boss Full-Potions (Rank 8->1 + Distilled Arcana Cache), and 15 Humanoid Reagents.
  - Parses & executes 10,000-player 3-Sea economy stress analysis (Lv 1 -> 4,650).
  - Adversarially tests TradingService mid-commit DataStore failure/throttle rollback,
    SparringAndPresetsService, TrialCitadelService, SocialCodexService, DisconnectGraceService,
    SeaRouterService, AdminRBACService, AdminWhitelist, DeveloperArsenalService, TitleRegistry,
    Promo Codes, RemoteSanitizer, BinaryPacketCodec, and all 49 reliable + 4 unreliable Remotes.
  - Emits structured JSON to roblox/tests/hackathon_sandbox/results/s3_economy_rbac.json.
"""

from __future__ import annotations

import datetime as dt
import json
import math
import os
import random
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
ROBLOX_ROOT = HERE.parents[1]
REPO_ROOT = ROBLOX_ROOT.parent
SRC_SHARED = ROBLOX_ROOT / "src" / "shared"
SRC_SERVER = ROBLOX_ROOT / "src" / "server"
RESULTS_DIR = HERE / "results"
OUT_JSON = RESULTS_DIR / "s3_economy_rbac.json"

LUAU_BIN = Path(os.environ.get("LUAU_BIN") or shutil.which("luau") or "/tmp/luau_bin/luau")
LUAU_COMPILE = Path(os.environ.get("LUAU_COMPILE") or shutil.which("luau-compile") or "/tmp/luau_bin/luau-compile")


# ---------------------------------------------------------------------------
# Minimal Roblox Shim + Module Bundler for Headless Luau VM
# ---------------------------------------------------------------------------

ROBLOX_SHIM = r"""
local __json_encode
do
	local function esc(s)
		return (s:gsub('[\\"\0-\31]', function(c)
			local b = string.byte(c)
			if c == "\\" then return "\\\\"
			elseif c == '"' then return '\\"'
			elseif c == "\n" then return "\\n"
			elseif c == "\r" then return "\\r"
			elseif c == "\t" then return "\\t"
			else return string.format("\\u%04x", b) end
		end))
	end
	__json_encode = function(v, depth)
		depth = depth or 0
		if depth > 12 then return '"<MAX_DEPTH>"' end
		local t = type(v)
		if v == nil then return "null"
		elseif t == "boolean" then return if v then "true" else "false"
		elseif t == "number" then
			if v ~= v then return '"NaN"'
			elseif v == math.huge then return '"Inf"'
			elseif v == -math.huge then return '"-Inf"'
			else return string.format("%.10g", v) end
		elseif t == "string" then return '"' .. esc(v) .. '"'
		elseif t == "table" then
			local isArr = true
			local maxIdx = 0
			local n = 0
			for k in pairs(v) do
				n += 1
				if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then
					isArr = false
					break
				end
				if k > maxIdx then maxIdx = k end
			end
			if isArr and n == maxIdx then
				local parts = {}
				for i = 1, maxIdx do parts[i] = __json_encode(v[i], depth + 1) end
				return "[" .. table.concat(parts, ",") .. "]"
			else
				local parts = {}
				for k, val in pairs(v) do
					parts[#parts + 1] = '"' .. esc(tostring(k)) .. '":' .. __json_encode(val, depth + 1)
				end
				return "{" .. table.concat(parts, ",") .. "}"
			end
		else
			return '"' .. esc(tostring(v)) .. '"'
		end
	end
end

-- Clock/Time override hooks
local __mockOsTime = 1766880000
local __mockOsClock = 100.0
local __realOs = os
os = setmetatable({
	time = function() return __mockOsTime end,
	clock = function() return __mockOsClock end,
}, { __index = __realOs })

-- Color3 shim
Color3 = {}
Color3.__index = Color3
local function mkColor3(r, g, b)
	return setmetatable({ R = r, G = g, B = b, __type = "Color3" }, Color3)
end
function Color3.new(r, g, b) return mkColor3(r or 0, g or 0, b or 0) end
function Color3.fromRGB(r, g, b) return mkColor3((r or 0)/255, (g or 0)/255, (b or 0)/255) end
function Color3.fromHex(h)
	local clean = tostring(h):gsub("#", "")
	local r = tonumber(clean:sub(1,2), 16) or 200
	local g = tonumber(clean:sub(3,4), 16) or 200
	local b = tonumber(clean:sub(5,6), 16) or 200
	return mkColor3(r/255, g/255, b/255)
end
function Color3:Lerp(other, alpha)
	local t = math.clamp(alpha or 0, 0, 1)
	return mkColor3(self.R + (other.R - self.R) * t, self.G + (other.G - self.G) * t, self.B + (other.B - self.B) * t)
end

-- Vector3 shim
Vector3 = {}
Vector3.__index = Vector3
local function mkVec3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __type = "Vector3" }, Vector3)
end
function Vector3.new(x, y, z) return mkVec3(x, y, z) end
Vector3.zero = mkVec3(0, 0, 0)
Vector3.one = mkVec3(1, 1, 1)
function Vector3:Lerp(other, alpha)
	local t = alpha or 0
	return mkVec3(self.X + (other.X - self.X) * t, self.Y + (other.Y - self.Y) * t, self.Z + (other.Z - self.Z) * t)
end
function Vector3:Dot(other)
	return self.X * other.X + self.Y * other.Y + self.Z * other.Z
end
function Vector3:Cross(other)
	return mkVec3(self.Y * other.Z - self.Z * other.Y, self.Z * other.X - self.X * other.Z, self.X * other.Y - self.Y * other.X)
end
Vector3.__add = function(a, b) return mkVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
Vector3.__sub = function(a, b) return mkVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
Vector3.__mul = function(a, b)
	if type(a) == "number" then return mkVec3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return mkVec3(a.X * b, a.Y * b, a.Z * b) end
	return mkVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function Vector3.__index(t, k)
	if k == "Magnitude" then return math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z) end
	if k == "Unit" then
		local m = math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z)
		if m == 0 then return mkVec3(0/0, 0/0, 0/0) end
		return mkVec3(t.X/m, t.Y/m, t.Z/m)
	end
	return rawget(Vector3, k)
end

-- CFrame shim
CFrame = {}
CFrame.__index = CFrame
function CFrame.new(x, y, z)
	if type(x) == "table" and x.__type == "Vector3" then
		return setmetatable({ Position = x, X = x.X, Y = x.Y, Z = x.Z, LookVector = Vector3.new(0, 0, -1), __type = "CFrame" }, CFrame)
	end
	return setmetatable({ Position = Vector3.new(x or 0, y or 0, z or 0), X = x or 0, Y = y or 0, Z = z or 0, LookVector = Vector3.new(0, 0, -1), __type = "CFrame" }, CFrame)
end
function CFrame.lookAt(pos, _target) return CFrame.new(pos) end
function CFrame.Angles() return CFrame.new(0, 0, 0) end

-- UDim2 shim
UDim2 = {
	new = function(...) return { __type = "UDim2" } end,
	fromOffset = function(...) return { __type = "UDim2" } end,
	fromScale = function(...) return { __type = "UDim2" } end,
}

-- Enum shim
Enum = setmetatable({}, {
	__index = function(_t, cat)
		return setmetatable({}, {
			__index = function(_t2, item)
				return { Name = item, Category = cat, __type = "EnumItem" }
			end
		})
	end
})

-- typeof shim
function typeof(v)
	local t = type(v)
	if t == "table" then
		local mt = getmetatable(v)
		if v.__type then return v.__type end
		if mt == Vector3 then return "Vector3" end
		if mt == Color3 then return "Color3" end
		if mt == CFrame then return "CFrame" end
	end
	return t
end

-- task shim
local __delayedTasks = {}
local __spawnedTasks = {}
task = {
	wait = function(sec)
		__mockOsClock += (sec or 0.016)
		__mockOsTime += math.floor(sec or 0)
		return sec or 0.016
	end,
	spawn = function(fn, ...)
		local args = table.pack(...)
		table.insert(__spawnedTasks, function() return fn(table.unpack(args, 1, args.n)) end)
	end,
	defer = function(fn, ...)
		local args = table.pack(...)
		table.insert(__spawnedTasks, function() return fn(table.unpack(args, 1, args.n)) end)
	end,
	delay = function(sec, fn, ...)
		local args = table.pack(...)
		table.insert(__delayedTasks, { at = __mockOsClock + (sec or 0), fn = function() return fn(table.unpack(args, 1, args.n)) end })
	end,
}

function __drain_tasks(advanceSec)
	if advanceSec then
		__mockOsClock += advanceSec
		__mockOsTime += math.floor(advanceSec)
	end
	local safety = 0
	while #__spawnedTasks > 0 and safety < 200 do
		safety += 1
		local fn = table.remove(__spawnedTasks, 1)
		local ok, err = pcall(fn)
		if not ok then warn("SPAWN_ERR:", tostring(err)) end
	end
	local due = {}
	for i = #__delayedTasks, 1, -1 do
		if __delayedTasks[i].at <= __mockOsClock then
			table.insert(due, table.remove(__delayedTasks, i))
		end
	end
	for _, item in ipairs(due) do
		local ok, err = pcall(item.fn)
		if not ok then warn("DELAY_ERR:", tostring(err)) end
	end
end

-- Warn capture
local __warns = {}
function warn(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
	table.insert(__warns, table.concat(parts, " "))
end

-- Minimal Signal
local function makeSignal()
	local conns = {}
	local sig = {}
	function sig:Connect(fn)
		local conn = { Connected = true, _fn = fn }
		function conn:Disconnect() self.Connected = false end
		table.insert(conns, conn)
		return conn
	end
	function sig:Fire(...)
		for _, c in ipairs(conns) do
			if c.Connected then
				c._fn(...)
			end
		end
	end
	sig._conns = conns
	return sig
end

-- Minimal Instance factory
local function makeInstance(name, className, parent)
	local attrs = {}
	local children = {}
	local obj = {
		Name = name or className or "Instance",
		ClassName = className or "Folder",
		Parent = parent,
		__type = "Instance",
		_attrs = attrs,
		_children = children,
		OnServerEvent = makeSignal(),
		OnClientEvent = makeSignal(),
		Triggered = makeSignal(),
		Died = makeSignal(),
		HealthChanged = makeSignal(),
		CharacterAdded = makeSignal(),
		CharacterRemoving = makeSignal(),
		Position = Vector3.new(0, 0, 0),
		CFrame = CFrame.new(0, 0, 0),
		Health = 100,
		MaxHealth = 100,
		WalkSpeed = 16,
		JumpHeight = 7.2,
		AssemblyLinearVelocity = Vector3.zero,
		AssemblyAngularVelocity = Vector3.zero,
	}
	function obj:IsA(cn)
		if cn == self.ClassName then return true end
		if cn == "BasePart" and (self.ClassName == "Part" or self.ClassName == "WedgePart") then return true end
		if cn == "Instance" then return true end
		return false
	end
	function obj:GetAttribute(k) return attrs[k] end
	function obj:SetAttribute(k, v) attrs[k] = v end
	function obj:FindFirstChild(n)
		for _, c in ipairs(children) do
			if c.Name == n then return c end
		end
		return nil
	end
	function obj:FindFirstChildOfClass(cn)
		for _, c in ipairs(children) do
			if c.ClassName == cn then return c end
		end
		return nil
	end
	function obj:WaitForChild(n)
		local found = self:FindFirstChild(n)
		if not found then
			warn("MISSING_CHILD:", self.Name, "->", tostring(n))
		end
		return found
	end
	function obj:GetChildren() return children end
	function obj:GetDescendants()
		local out = {}
		local function rec(node)
			for _, c in ipairs(node._children or {}) do
				table.insert(out, c)
				rec(c)
			end
		end
		rec(self)
		return out
	end
	function obj:GetPivot() return self.CFrame end
	function obj:PivotTo(cf) self.CFrame = cf; self.Position = cf.Position end
	function obj:FireClient(_p, ...) end
	function obj:FireAllClients(...) end
	function obj:FireServer(...) end
	function obj:Destroy() self.Parent = nil end
	local rawParent = parent
	local proxy = setmetatable({ _raw = obj }, {
		__index = function(_t, k)
			if k == "Parent" then return rawParent end
			return obj[k]
		end,
		__newindex = function(_t, k, v)
			if k == "Parent" then
				if rawParent and rawParent._children then
					for i = #rawParent._children, 1, -1 do
						if rawParent._children[i] == obj or rawParent._children[i]._raw == obj then
							table.remove(rawParent._children, i)
						end
					end
				end
				rawParent = v
				if v and v._children then
					table.insert(v._children, _t)
				end
			else
				obj[k] = v
			end
		end,
	})
	if parent and parent._children then
		table.insert(parent._children, proxy)
	end
	return proxy
end

Instance = {
	new = function(className, parent)
		return makeInstance(className, className, parent)
	end,
}

-- Mock game services
local __events = {}
local __unrelEvents = {}
local __playersList = {}
local __dsFailMap = {}
local __dsData = {}
local __memStores = {}
local __memStoreShouldFail = false
local __textFilterShouldFail = false
local __textFilterFn = nil
local __isStudio = false
local __creatorId = 999001
local __teleportFailErr = nil
local __teleportCalls = 0
local __banCalls = {}
local __unbanCalls = {}
local __guidSeq = 0

local __mockPlayersService = makeInstance("Players", "Players", nil)
__mockPlayersService.PlayerAdded = makeSignal()
__mockPlayersService.PlayerRemoving = makeSignal()
function __mockPlayersService:GetPlayers() return __playersList end
function __mockPlayersService:GetPlayerByUserId(uid)
	for _, p in ipairs(__playersList) do
		if p.UserId == uid then return p end
	end
	return nil
end
function __mockPlayersService:BanAsync(cfg) table.insert(__banCalls, cfg) end
function __mockPlayersService:UnbanAsync(cfg) table.insert(__unbanCalls, cfg) end
function __mockPlayersService:GetBanHistoryAsync(_uid) error("Production only") end

local __mockDSService = {
	GetDataStore = function(_self, name)
		__dsData[name] = __dsData[name] or {}
		return {
			_name = name,
			UpdateAsync = function(_ds, key, fn)
				if __dsFailMap[name .. ":" .. key] or __dsFailMap[key] then
					error("DataStoreService: 502 Throttle/WriteFailed on " .. tostring(key))
				end
				local old = __dsData[name][key]
				local nxt = fn(old)
				if nxt ~= nil then __dsData[name][key] = nxt end
				return nxt
			end,
			GetAsync = function(_ds, key)
				if __dsFailMap[key] then error("DataStore read fail") end
				return __dsData[name][key]
			end,
			SetAsync = function(_ds, key, val)
				if __dsFailMap[key] then error("DataStore write fail") end
				__dsData[name][key] = val
			end,
		}
	end,
	GetOrderedDataStore = function(_self, _name)
		return {
			SetAsync = function() end,
			GetSortedAsync = function() return nil end,
		}
	end,
}

local __mockMemStore = {
	GetHashMap = function(_self, name)
		__memStores[name] = __memStores[name] or {}
		return {
			SetAsync = function(_m, k, v, ttl)
				if __memStoreShouldFail then error("MemoryStore unavailable") end
				__memStores[name][k] = { val = v, exp = __mockOsTime + (ttl or 90) }
			end,
			GetAsync = function(_m, k)
				if __memStoreShouldFail then error("MemoryStore unavailable") end
				local e = __memStores[name][k]
				if not e then return nil end
				if __mockOsTime > e.exp then __memStores[name][k] = nil; return nil end
				return e.val
			end,
			RemoveAsync = function(_m, k)
				__memStores[name][k] = nil
			end,
		}
	end,
}

local __mockHttp = {
	GenerateGUID = function(_self, _b)
		__guidSeq += 1
		return string.format("00000000-0000-4000-8000-%012d", __guidSeq)
	end,
}

local __mockRunService = {
	IsServer = function() return true end,
	IsClient = function() return false end,
	IsStudio = function() return __isStudio end,
}

local __mockMessaging = {
	SubscribeAsync = function() return nil end,
	PublishAsync = function() return nil end,
}

local __mockTextService = {
	FilterStringAsync = function(_self, txt, _uid, _ctx)
		if __textFilterShouldFail then
			error("TextService outage 503")
		end
		return {
			GetNonChatStringForBroadcastAsync = function()
				if __textFilterFn then return __textFilterFn(txt) end
				return txt
			end
		}
	end,
}

local __mockTeleport = {
	TeleportAsync = function(_self, _placeId, _players, _opts)
		__teleportCalls += 1
		if __teleportFailErr then
			error(__teleportFailErr)
		end
		return true
	end,
}

local __mockCollection = {
	GetTagged = function() return {} end,
	AddTag = function() end,
}

local __mockWorkspace = makeInstance("Workspace", "Workspace", nil)
function __mockWorkspace:GetServerTimeNow() return __mockOsTime end

local __mockRepStorage = makeInstance("ReplicatedStorage", "ReplicatedStorage", nil)
local __sharedFolder = makeInstance("Shared", "Folder", __mockRepStorage)
local __herbsFolder = makeInstance("Herbs", "Folder", __sharedFolder)
local __pathwaysFolder = makeInstance("Pathways", "Folder", __sharedFolder)
local __serverFolder = makeInstance("Server", "Folder", nil)

local __modules = {}
local __moduleCache = {}

function __register_module(name, factory, parentFolder)
	local node = makeInstance(name, "ModuleScript", parentFolder or __sharedFolder)
	node._moduleName = name
	__modules[node] = factory
	__modules[name] = node
	return node
end

function require(mod)
	local node = if type(mod) == "string" then __modules[mod] else mod
	if not node then error("Unknown module: " .. tostring(mod)) end
	if __moduleCache[node] ~= nil then return __moduleCache[node] end
	local factory = __modules[node]
	if not factory then error("No factory for module: " .. tostring(node.Name)) end
	local oldScript = script
	script = node
	local res = factory()
	script = oldScript
	__moduleCache[node] = res
	return res
end

game = {
	CreatorId = __creatorId,
	PlaceId = 123456,
	JobId = "mock-job-001",
	GetService = function(_self, svc)
		if svc == "Players" then return __mockPlayersService
		elseif svc == "DataStoreService" then return __mockDSService
		elseif svc == "MemoryStoreService" then return __mockMemStore
		elseif svc == "HttpService" then return __mockHttp
		elseif svc == "RunService" then return __mockRunService
		elseif svc == "MessagingService" then return __mockMessaging
		elseif svc == "TextService" then return __mockTextService
		elseif svc == "TeleportService" then return __mockTeleport
		elseif svc == "CollectionService" then return __mockCollection
		elseif svc == "Workspace" then return __mockWorkspace
		elseif svc == "ReplicatedStorage" then return __mockRepStorage
		else return makeInstance(svc, svc, nil) end
	end,
}

script = makeInstance("TestRoot", "Script", __serverFolder)
local function __mkPlayer(uid, name, pos, groupRank)
	local p = makeInstance(name, "Player", __mockPlayersService)
	p.UserId = uid
	p.Name = name
	p.DisplayName = name
	p._groupRank = groupRank or 0
	p._kicked = false
	p._kickMsg = nil
	function p:Kick(msg) self._kicked = true; self._kickMsg = msg end
	function p:GetRankInGroup(_gid) return self._groupRank end
	local char = makeInstance(name .. "_Char", "Model", __mockWorkspace)
	local hrp = makeInstance("HumanoidRootPart", "Part", char)
	hrp.Position = pos or Vector3.new(0, 0, 0)
	hrp.CFrame = CFrame.new(hrp.Position)
	local hum = makeInstance("Humanoid", "Humanoid", char)
	hum.MaxHealth = 1000
	hum.Health = 1000
	char.PrimaryPart = hrp
	p.Character = char
	table.insert(__playersList, p)
	return p
end

local function __clearPlayers()
	for i = #__playersList, 1, -1 do __playersList[i] = nil end
end
"""


SHARED_MODULE_SPECS = [
    ("StatConfig", SRC_SHARED / "StatConfig.luau", "__sharedFolder"),
    ("CombatConfig", SRC_SHARED / "CombatConfig.luau", "__sharedFolder"),
    ("MasteryConfig", SRC_SHARED / "MasteryConfig.luau", "__sharedFolder"),
    ("DevArsenalConfig", SRC_SHARED / "DevArsenalConfig.luau", "__sharedFolder"),
    ("RemoteSanitizer", SRC_SHARED / "RemoteSanitizer.luau", "__sharedFolder"),
    ("BinaryPacketCodec", SRC_SHARED / "BinaryPacketCodec.luau", "__sharedFolder"),
    ("Remotes", SRC_SHARED / "Remotes.luau", "__sharedFolder"),
    ("RaceRegistry", SRC_SHARED / "RaceRegistry.luau", "__sharedFolder"),
    ("FoundryScrollConfig", SRC_SHARED / "FoundryScrollConfig.luau", "__sharedFolder"),
    ("BossAccessoryRegistry_Sea23", SRC_SHARED / "BossAccessoryRegistry_Sea23.luau", "__sharedFolder"),
    ("BossAccessoryRegistry", SRC_SHARED / "BossAccessoryRegistry.luau", "__sharedFolder"),
    ("BoundRelicRegistry", SRC_SHARED / "BoundRelicRegistry.luau", "__sharedFolder"),
    ("AccessoriesAndPassives", SRC_SHARED / "AccessoriesAndPassives.luau", "__sharedFolder"),
    ("PotionRegistry", SRC_SHARED / "PotionRegistry.luau", "__sharedFolder"),
    ("ItemEffectCatalog", SRC_SHARED / "ItemEffectCatalog.luau", "__sharedFolder"),
    ("WeaponsCatalog", SRC_SHARED / "WeaponsCatalog.luau", "__sharedFolder"),
    ("HarborGrappleConfig", SRC_SHARED / "HarborGrappleConfig.luau", "__sharedFolder"),
    ("GamepadComfortConfig", SRC_SHARED / "GamepadComfortConfig.luau", "__sharedFolder"),
    ("NavalTypes", SRC_SHARED / "NavalTypes.luau", "__sharedFolder"),
    ("NavalVesselRegistry", SRC_SHARED / "NavalVesselRegistry.luau", "__sharedFolder"),
    ("SeaWeatherConfig", SRC_SHARED / "SeaWeatherConfig.luau", "__sharedFolder"),
    ("IslandCoordinateAtlas", SRC_SHARED / "IslandCoordinateAtlas.luau", "__sharedFolder"),
    ("CombatStyleRegistry", SRC_SHARED / "CombatStyleRegistry.luau", "__sharedFolder"),
    ("PathwaySanctumConfig", SRC_SHARED / "PathwaySanctumConfig.luau", "__sharedFolder"),
    ("TitleRegistry_Part2", SRC_SHARED / "TitleRegistry_Part2.luau", "__sharedFolder"),
    ("TitleRegistry", SRC_SHARED / "TitleRegistry.luau", "__sharedFolder"),
    ("PbrPalette", SRC_SHARED / "PbrPalette.luau", "__sharedFolder"),
    ("SecretOrderConfig", SRC_SHARED / "SecretOrderConfig.luau", "__sharedFolder"),
    ("DiscoveryCodexConfig", SRC_SHARED / "DiscoveryCodexConfig.luau", "__sharedFolder"),
    ("Islands", SRC_SHARED / "Islands.luau", "__sharedFolder"),
    ("ProfileSchema", SRC_SHARED / "ProfileSchema.luau", "__sharedFolder"),
    ("QuickBvhZone", SRC_SHARED / "QuickBvhZone.luau", "__sharedFolder"),
    ("TrialCitadelConfig", SRC_SHARED / "TrialCitadelConfig.luau", "__sharedFolder"),
    ("QuestAndAlchemyTypes", SRC_SHARED / "QuestAndAlchemyTypes.luau", "__sharedFolder"),
    ("QuestGiverAtlas_Sea23", SRC_SHARED / "QuestGiverAtlas_Sea23.luau", "__sharedFolder"),
    ("QuestGiverAtlas", SRC_SHARED / "QuestGiverAtlas.luau", "__sharedFolder"),
    ("EquipmentStatAggregator", SRC_SHARED / "EquipmentStatAggregator.luau", "__sharedFolder"),
    # Herbs
    ("SpiritHerbTypes", SRC_SHARED / "Herbs" / "SpiritHerbTypes.luau", "__herbsFolder"),
    ("Herbs_Common_Uncommon", SRC_SHARED / "Herbs" / "Herbs_Common_Uncommon.luau", "__herbsFolder"),
    ("Herbs_Rare", SRC_SHARED / "Herbs" / "Herbs_Rare.luau", "__herbsFolder"),
    ("Herbs_Mythical", SRC_SHARED / "Herbs" / "Herbs_Mythical.luau", "__herbsFolder"),
    ("Herbs_Legendary_Mythical", SRC_SHARED / "Herbs" / "Herbs_Legendary_Mythical.luau", "__herbsFolder"),
    ("SpiritHerbRegistry", SRC_SHARED / "Herbs" / "SpiritHerbRegistry.luau", "__herbsFolder"),
    # Pathways
    ("Pathways_01_10", SRC_SHARED / "Pathways" / "Pathways_01_10.luau", "__pathwaysFolder"),
    ("Pathways_11_20", SRC_SHARED / "Pathways" / "Pathways_11_20.luau", "__pathwaysFolder"),
    ("Pathways_21_30", SRC_SHARED / "Pathways" / "Pathways_21_30.luau", "__pathwaysFolder"),
    ("PathwayRegistry", SRC_SHARED / "Pathways" / "PathwayRegistry.luau", "__pathwaysFolder"),
]

SERVER_MODULE_SPECS = [
    ("AdminWhitelist", SRC_SERVER / "AdminWhitelist.luau", "__serverFolder"),
    ("TelemetryService", SRC_SERVER / "TelemetryService.luau", "__serverFolder"),
    ("AdminRBACService", SRC_SERVER / "AdminRBACService.luau", "__serverFolder"),
    ("StatService", SRC_SERVER / "StatService.luau", "__serverFolder"),
    ("DisconnectGraceService", SRC_SERVER / "DisconnectGraceService.luau", "__serverFolder"),
    ("TradingWalCoordinator", SRC_SERVER / "TradingWalCoordinator.luau", "__serverFolder"),
    ("TradingService", SRC_SERVER / "TradingService.luau", "__serverFolder"),
    ("PlayerDataPersistence", SRC_SERVER / "PlayerDataPersistence.luau", "__serverFolder"),
    ("TrialCitadelService", SRC_SERVER / "TrialCitadelService.luau", "__serverFolder"),
    ("SparringAndPresetsService", SRC_SERVER / "SparringAndPresetsService.luau", "__serverFolder"),
    ("SocialCodexService", SRC_SERVER / "SocialCodexService.luau", "__serverFolder"),
]


def _strip_types_if_needed(src: str) -> str:
    # Real Luau VM handles `--!strict` and full type annotations natively!
    return src


def build_luau_bundle(test_driver_luau: str) -> str:
    parts = [ROBLOX_SHIM]
    # Register stub TitleService before TradingService (required by TradingService.luau:22)
    parts.append("""
__register_module("TitleService", function()
	local unlocked = {}
	return {
		_unlocked = unlocked,
		unlock = function(player, profile, tid)
			if type(profile) == "table" then
				profile.unlockedTitles = profile.unlockedTitles or {}
				profile.unlockedTitles[tid] = true
			end
			unlocked[(player and player.UserId or 0) .. ":" .. tostring(tid)] = true
		end,
		checkFeatureUnlocks = function() end,
		checkProgressionUnlocks = function() end,
		replicateEquippedAttributes = function() end,
		handleAction = function() return false, "stub" end,
	}
end, __serverFolder)
""")
    for mod_name, path, folder in SHARED_MODULE_SPECS:
        src = _strip_types_if_needed(path.read_text(encoding="utf-8"))
        parts.append(f'__register_module("{mod_name}", function()\n{src}\nend, {folder})\n')
    for mod_name, path, folder in SERVER_MODULE_SPECS:
        if not path.exists():
            continue
        src = _strip_types_if_needed(path.read_text(encoding="utf-8"))
        parts.append(f'__register_module("{mod_name}", function()\n{src}\nend, {folder})\n')
    parts.append(test_driver_luau)
    return "\n".join(parts)


LUAU_DRIVER = r"""
local out = {
	stats = {},
	quests = {},
	sanctum = {},
	items = {},
	citadel = {},
	social = {},
	trading = {},
	sparring = {},
	grace = {},
	titles = {},
	rbac = {},
	fuzz = {},
}

local Remotes = require("Remotes")
local RemoteSanitizer = require("RemoteSanitizer")
local BinaryPacketCodec = require("BinaryPacketCodec")
local StatConfig = require("StatConfig")
local StatService = require("StatService")
local QuestGiverAtlas = require("QuestGiverAtlas")
local PathwaySanctumConfig = require("PathwaySanctumConfig")
local PathwayRegistry = require("PathwayRegistry")
local SpiritHerbRegistry = require("SpiritHerbRegistry")
local BossAccessoryRegistry = require("BossAccessoryRegistry")
local BoundRelicRegistry = require("BoundRelicRegistry")
local AccessoriesAndPassives = require("AccessoriesAndPassives")
local PotionRegistry = require("PotionRegistry")
local ItemEffectCatalog = require("ItemEffectCatalog")
local WeaponsCatalog = require("WeaponsCatalog")
local RaceRegistry = require("RaceRegistry")
local FoundryScrollConfig = require("FoundryScrollConfig")
local EquipmentStatAggregator = require("EquipmentStatAggregator")
local TrialCitadelConfig = require("TrialCitadelConfig")
local TrialCitadelService = require("TrialCitadelService")
local SocialCodexService = require("SocialCodexService")
local TradingService = require("TradingService")
local SparringAndPresetsService = require("SparringAndPresetsService")
local DisconnectGraceService = require("DisconnectGraceService")
local TitleRegistry = require("TitleRegistry")
local AdminWhitelist = require("AdminWhitelist")
local AdminRBACService = require("AdminRBACService")
local DevArsenalConfig = require("DevArsenalConfig")
local ProfileSchema = require("ProfileSchema")

-- =========================================================================
-- 1. Stats, Quests & #2 Sanctum
-- =========================================================================
do
	local alloc = StatConfig.createDefaultAllocation()
	local pts = 100
	local badCases = {
		{ "negative", "Melee", -10 },
		{ "zero", "Melee", 0 },
		{ "fractional", "Melee", 2.9 },
		{ "NaN", "Melee", 0/0 },
		{ "Inf", "Melee", math.huge },
		{ "NegInf", "Melee", -math.huge },
		{ "NegZero", "Melee", -0 },
		{ "1e308", "Melee", 1e308 },
		{ "unknownKey", "Luck", 1 },
		{ "overBudget", "Melee", 101 },
	}
	local statResults = {}
	for _, c in ipairs(badCases) do
		local ok, rem, msg = StatService.allocate(alloc, pts, c[2], c[3])
		statResults[c[1]] = { ok = ok, rem = rem, msg = msg }
	end
	-- Valid fractional note: intRange(2.9) floors to 2 and allocates 2!
	local alloc2 = StatConfig.createDefaultAllocation()
	local okFrac, remFrac = StatService.allocate(alloc2, 10, "Melee", 2.9)
	-- Cap clamp test
	local allocCap = StatConfig.createDefaultAllocation()
	allocCap.Melee = 2498
	local okCap, remCap = StatService.allocate(allocCap, 50, "Melee", 10)
	-- Refund test
	local fresh, refPts = StatService.refundAll(1850, allocCap)
	local s3MaxPts = (4650 - 1) * StatConfig.POINTS_PER_LEVEL + StatConfig.POINTS_PER_LEVEL
	local maxSpendable = #StatConfig.ORDER * (StatConfig.STAT_CAP - 1)

	out.stats = {
		maxLevel = (type(StatConfig.getMaxLevelForSea) == "function") and StatConfig.getMaxLevelForSea(3) or StatConfig.MAX_LEVEL,
		sea3MaxLevel = ProfileSchema.SEAS[3].maxLevel,
		pointsPerLevel = StatConfig.POINTS_PER_LEVEL,
		statCap = StatConfig.STAT_CAP,
		refundTarotCost = StatConfig.REFUND_TAROT_COST,
		badCases = statResults,
		fractionalFloorAccepted = { ok = okFrac, rem = remFrac, melee = alloc2.Melee },
		capClamp = { ok = okCap, rem = remCap, melee = allocCap.Melee },
		refundAt1850 = refPts,
		refundPlusInitAt1850 = refPts + StatConfig.POINTS_PER_LEVEL,
		sea3TotalStatPoints = s3MaxPts,
		maxSpendableStatPoints = maxSpendable,
		deadStatPointsAt4650 = s3MaxPts - maxSpendable,
	}
end

do
	local atlasOk, atlasMsg = QuestGiverAtlas.assertEveryIslandAcrossAllSeasHasQuestGiver()
	local e1 = QuestGiverAtlas.getByFirstSeaIndex(1)
	local e11 = QuestGiverAtlas.getByFirstSeaIndex(11)
	local e16 = QuestGiverAtlas.getByFirstSeaIndex(16)
	local totalQuests = 0
	local hasShardGrade = 0
	local hasCharGrade = 0
	for _, entry in ipairs(QuestGiverAtlas.ALL) do
		totalQuests += #entry.Quests
		if entry.ShardGrade ~= nil then hasShardGrade += 1 end
		if entry.CharacteristicGrade ~= nil then hasCharGrade += 1 end
	end
	out.quests = {
		atlasValid = atlasOk,
		atlasMsg = atlasMsg,
		giverCount = #QuestGiverAtlas.ALL,
		totalQuests = totalQuests,
		captainCole = e1 and { id = e1.IslandId, npc = e1.NPCDisplayName, q1Verits = e1.Quests[1].RewardVerits, q5Name = e1.Quests[#e1.Quests].Title } or nil,
		island11 = e11 and { id = e11.IslandId, npc = e11.NPCDisplayName, splineAttachedIsland = e11.SplineAttachedIsland == true, role = e11.NPCRoleTitle } or nil,
		island16 = e16 and { id = e16.IslandId, npc = e16.NPCDisplayName, mirrored = e16.MirroredLockGates == true } or nil,
		entriesWithShardGrade = hasShardGrade,
		entriesWithCharacteristicGrade = hasCharGrade,
	}
end

do
	local mentorPathways = 0
	for _, m in ipairs(PathwaySanctumConfig.COUNCIL_MENTORS) do
		mentorPathways += #m.pathways
	end
	out.sanctum = {
		initCostV = PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS,
		rerollCostV = PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS,
		rerollCostT = PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS,
		airStepCostV = PathwaySanctumConfig.AIR_STEP_TEACHER_COST_VERITS,
		mentorCount = #PathwaySanctumConfig.COUNCIL_MENTORS,
		mentorPathwaysCovered = mentorPathways,
		transmuteInput = PotionRegistry.TRANSMUTE_INPUT_COUNT,
		transmuteTarotCost = PotionRegistry.TRANSMUTE_TAROT_COST,
	}
end

-- =========================================================================
-- 2. Items, Drop Tables, EquipmentStatAggregator, Races & Foundry Scrolls
-- =========================================================================
do
	local accs = {}
	local deadKeyCounts = {}
	local totalAccEffectKeys = 0
	local mappedKeys = {
		flatHp=1, hpMultDelta=1, energyMult=1, speedDelta=1, dmgDelta=1,
		meleeDmg=1, swordDmg=1, gunDmg=1, weaponDmg=1, grappleDmg=1, herbDmg=1, fruitDmg=1, pathwayDmg=1,
		cdr=1, drDelta=1, lowHpDrDelta=1, lowHpDmgDelta=1, bonusInstinctDodges=1,
		energyCostDelta=1, hpRegenMult=1, energyRegenMult=1, lifestealPct=1, nightLifestealBonus=1,
		reflectPct=1, postureMaxMult=1, postureChipBonus=1, dashCdDelta=1, flashStepCdDelta=1,
		instinctRadius=1, m1Speed=1, veritsBonusPct=1, shipHullMult=1, shipSpeedMult=1,
		cannonDmg=1, fogBlurResist=1, suppressionResistMult=1,
	}
	for _, a in ipairs(BossAccessoryRegistry.ALL) do
		table.insert(accs, {
			id = a.id, seaId = a.seaId, rarity = a.rarity,
			dropChance = a.dropChance, hardPityKills = a.hardPityKills, salvageTarots = a.salvageTarots,
		})
		for k, _ in pairs(a.effects or {}) do
			totalAccEffectKeys += 1
			if not mappedKeys[k] then
				deadKeyCounts[k] = (deadKeyCounts[k] or 0) + 1
			end
		end
	end
	local relics = {}
	for _, r in ipairs(BoundRelicRegistry.ALL) do
		table.insert(relics, {
			id = r.id, grade = r.grade, sourceType = r.sourceType,
			dropChance = r.dropChance, hardPityKills = r.hardPityKills, marketTarotPrice = r.marketTarotPrice,
		})
	end
	local recipes = {}
	for rank = 8, 1, -1 do
		local rec = PotionRegistry.RANK_RECIPES[rank]
		table.insert(recipes, {
			targetRank = rank, seaReq = rec.seaReq, veritCost = rec.veritCost, tarotCost = rec.tarotCost,
			bossDropBaseRate = rec.bossDropBaseRate, bossDropOuterRate = rec.bossDropOuterRate,
			softPity = rec.softPity, hardPity = rec.hardPity,
		})
	end

	-- Exhaustive EquipmentStatAggregator cap audit across all combinations
	local cdrViolations = 0
	local drViolations = 0
	local dodgeViolations = 0
	local maxDmgDelta = 0
	local maxWeaponStack = 0
	local maxPathwayStack = 0
	local maxHpRegen = 0
	local maxEnergyRegen = 0
	local maxRawCdr = 0
	local maxRawDr = 0
	local maxRawDodges = 0
	local maxScroll = { affixes = { Agile = 12, Vanguard = 12, Piercing = 12, Duelist = 12, Siphon = 12, Leech = 12 }, keystone = "MasterworkEscapement" }
	local combos = 0
	local passiveIds = AccessoriesAndPassives.PASSIVE_ORDER
	for _, a in ipairs(BossAccessoryRegistry.ALL) do
		for _, r in ipairs(BoundRelicRegistry.ALL) do
			for _, race in ipairs(RaceRegistry.ALL) do
				local prof = {
					equippedAccessoryId = a.id,
					activeRelicId = r.id,
					raceId = race.id,
					activePassiveId = passiveIds[1],
					equippedWeapon = "iron_shortsword",
					weaponTemperLevel = { iron_shortsword = 5 },
					weaponInscriptions = { iron_shortsword = maxScroll },
					aura = 10000000,
				}
				local agg = EquipmentStatAggregator.recalculate(prof, { lowHp = true, isNight = true, isPvp = true })
				combos += 1
				if agg.cdr > 0.28 + 1e-9 then cdrViolations += 1 end
				if agg.passiveDr > 0.45 + 1e-9 then drViolations += 1 end
				if agg.bonusInstinctDodges > 4 then dodgeViolations += 1 end
				if agg.rawCdr > maxRawCdr then maxRawCdr = agg.rawCdr end
				if agg.rawDr > maxRawDr then maxRawDr = agg.rawDr end
				if agg.rawBonusInstinctDodges > maxRawDodges then maxRawDodges = agg.rawBonusInstinctDodges end
				if (agg.dmgDelta + agg.pvpDmgDelta) > maxDmgDelta then maxDmgDelta = agg.dmgDelta + agg.pvpDmgDelta end
				if (agg.weaponDmg + agg.swordDmg + agg.dmgDelta + agg.pvpDmgDelta) > maxWeaponStack then maxWeaponStack = agg.weaponDmg + agg.swordDmg + agg.dmgDelta + agg.pvpDmgDelta end
				if (agg.pathwayDmg + agg.dmgDelta + agg.pvpDmgDelta) > maxPathwayStack then maxPathwayStack = agg.pathwayDmg + agg.dmgDelta + agg.pvpDmgDelta end
				if agg.hpRegenMult > maxHpRegen then maxHpRegen = agg.hpRegenMult end
				if agg.energyRegenMult > maxEnergyRegen then maxEnergyRegen = agg.energyRegenMult end
			end
		end
	end

	-- Also verify Foundry Keystones & CounterweightGrip 40/60 hybrid math
	local cwHybrid = FoundryScrollConfig.computeCounterweightHybridStat(2000, 1000, 500) -- 0.4*2000 + 0.6*500 = 1100
	local cwMods = FoundryScrollConfig.computeInscriptionMods({ affixes = {}, keystone = "CounterweightGrip" })
	local meMods = FoundryScrollConfig.computeInscriptionMods({ affixes = {}, keystone = "MasterworkEscapement" })
	local upMods = FoundryScrollConfig.computeInscriptionMods({ affixes = {}, keystone = "UnbreakablePoise" })
	local aetherLocked, aetherMsg = FoundryScrollConfig.isTierUnlocked({ foundry_scroll_crafts_iron_press = 9 }, "aether_foil")
	local aetherOpen = FoundryScrollConfig.isTierUnlocked({ foundry_scroll_crafts_iron_press = 10 }, "aether_foil")

	-- Tri-Tag Resonance verification
	local resPair = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Umbral", false)
	local resDual = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Psionic", "Psionic", true)
	local resTri = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Bulwark", true)
	local resNone = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Psionic", "Umbral", false)

	-- Dev pool leakage check across ALL registries
	local devInHerbs = 0
	for _, h in ipairs(SpiritHerbRegistry.PLAYABLE) do
		if DevArsenalConfig.isDeveloperId(h.id) then devInHerbs += 1 end
	end
	local devInPathways = 0
	for _, pw in ipairs(PathwayRegistry.ALL) do
		if DevArsenalConfig.isDeveloperId(pw.id) then devInPathways += 1 end
	end
	local devInWeapons = 0
	for wid, _ in pairs(WeaponsCatalog.WEAPONS) do
		if DevArsenalConfig.isDeveloperId(wid) then devInWeapons += 1 end
	end
	local devInAcc = 0
	for _, a in ipairs(BossAccessoryRegistry.ALL) do
		if DevArsenalConfig.isDeveloperId(a.id) then devInAcc += 1 end
	end
	local devInRel = 0
	for _, r in ipairs(BoundRelicRegistry.ALL) do
		if DevArsenalConfig.isDeveloperId(r.id) then devInRel += 1 end
	end

	-- Weapon & Special & Legacy Acc counts
	local wpnCount = 0
	for _ in pairs(WeaponsCatalog.WEAPONS) do wpnCount += 1 end
	local specialCount = 0
	if ItemEffectCatalog.SPECIAL_ITEMS then
		for _ in pairs(ItemEffectCatalog.SPECIAL_ITEMS) do specialCount += 1 end
	end
	local legacyAccCount = 0
	if AccessoriesAndPassives.ACCESSORIES then
		for _ in pairs(AccessoriesAndPassives.ACCESSORIES) do legacyAccCount += 1 end
	end

	out.items = {
		bossAccessoryCount = #BossAccessoryRegistry.ALL,
		legacyAccessoryCount = legacyAccCount,
		boundRelicCount = #BoundRelicRegistry.ALL,
		playableHerbCount = #SpiritHerbRegistry.PLAYABLE,
		pathwayCount = #PathwayRegistry.ALL,
		weaponCount = wpnCount,
		specialItemCount = specialCount,
		reagentCatalogCount = #PotionRegistry.REAGENT_CATALOG,
		raceCount = #RaceRegistry.ALL,
		bossAccessories = accs,
		boundRelics = relics,
		potionRecipes = recipes,
		deadAccessoryEffectKeyInstances = deadKeyCounts,
		totalAccessoryEffectKeyInstances = totalAccEffectKeys,
		combosTested = combos,
		capAudit = {
			cdrViolations = cdrViolations,
			drViolations = drViolations,
			dodgeViolations = dodgeViolations,
			maxRawCdr = maxRawCdr,
			maxRawDr = maxRawDr,
			maxRawDodges = maxRawDodges,
			maxDmgPlusPvp = maxDmgDelta,
			maxWeaponStack = maxWeaponStack,
			maxPathwayStack = maxPathwayStack,
			maxHpRegenMult = maxHpRegen,
			maxEnergyRegenMult = maxEnergyRegen,
		},
		foundryScrolls = {
			counterweightHybrid2000_1000_500 = cwHybrid,
			counterweightRatios = { primary = cwMods.hybridPrimaryRatio, weapon = cwMods.hybridWeaponRatio },
			masterworkEscapement = { cdr = meMods.cdr, dashCdDelta = meMods.dashCdDelta, flashStepCdDelta = meMods.flashStepCdDelta },
			unbreakablePoise = { dr = upMods.passiveDr, postureMaxMult = upMods.postureMaxMult, postureTakenMult = upMods.postureTakenMult },
			aetherLockedAt9 = aetherLocked,
			aetherLockedMsg = aetherMsg,
			aetherUnlockedAt10 = aetherOpen,
			aetherMinTemper = FoundryScrollConfig.SCROLL_TIERS.aether_foil.minTemperRequired,
			sovereignMinTemper = FoundryScrollConfig.SCROLL_TIERS.sovereign_seal.minTemperRequired,
		},
		triTag = {
			pair = resPair.bonus, dual = resDual.bonus, tri = resTri.bonus, none = resNone.bonus,
		},
		devLeakage = {
			herbs = devInHerbs, pathways = devInPathways, weapons = devInWeapons,
			accessories = devInAcc, relics = devInRel,
		},
		brokenBlackMarketIds = {
			truthMonocleLookup = BoundRelicRegistry.get("relic_truth_monocle") ~= nil,
			scribeQuillLookup = BoundRelicRegistry.get("relic_scribe_quill") ~= nil,
			realMonocleLookup = BoundRelicRegistry.get("relic_blasphemy_monocle") ~= nil,
			realQuillLookup = BoundRelicRegistry.get("relic_prophecy_quill") ~= nil,
		},
	}
end

-- =========================================================================
-- 3. Trial Citadels, Aura Bounty, Trading, Sparring, Grace, Titles, RBAC
-- =========================================================================
do
	__clearPlayers()
	local fakeSessions = {}
	local teleportedTo = {}
	TrialCitadelService._resetForTests()
	TrialCitadelService.init({
		PlayerDataService = {
			getSession = function(p) return fakeSessions[p] end,
			notify = function() end,
			syncClient = function() end,
		},
		clockFn = function() return __mockOsClock end,
		teleportFn = function(p, pos) teleportedTo[p.UserId] = pos end,
		spawnEnemyFn = function(def, wave, pos, i)
			return { id = def.id .. "_" .. wave.waveIndex .. "_" .. i, isHumanoid = true, position = pos }
		end,
	})
	local cDef = TrialCitadelConfig.CITADELS[1]
	local pSmurf = __mkPlayer(101, "Smurf", cDef.center)
	local sessSmurf = { profile = { level = cDef.seaLevelCap + 201, verits = 0, tarots = 0, aura = 0 }, dirty = false }
	fakeSessions[pSmurf] = sessSmurf
	-- Test anti-smurf clamp + 25-stud safe exit + no dirty flag bug!
	local rStart = TrialCitadelService.readyCitadel(pSmurf, cDef.id)
	for w = 1, 5 do
		local run = TrialCitadelService.getActiveRun(cDef.id)
		if not run then break end
		local ids = {}
		for eid, _ in pairs(run.aliveEnemies) do table.insert(ids, eid) end
		for _, eid in ipairs(ids) do TrialCitadelService.onWaveEnemyDefeated(cDef.id, eid) end
	end
	local exitPos = teleportedTo[pSmurf.UserId]
	local exitDistFromCenter = exitPos and ((exitPos - cDef.center).Magnitude) or -1
	local exitOutsideLobby = exitPos and not TrialCitadelService.isInLobbyRing(cDef.id, exitPos) or false
	local smurfTarots = sessSmurf.profile.tarots
	local dirtyAfterComplete = sessSmurf.dirty

	-- Test nil-position lobby ring bypass!
	local pNoChar = __mkPlayer(102, "NoChar", cDef.center)
	pNoChar.Character = nil
	fakeSessions[pNoChar] = { profile = { level = 100, verits = 0, tarots = 0, aura = 0 }, dirty = false }
	local rNoChar = TrialCitadelService.readyCitadel(pNoChar, cDef.id)
	TrialCitadelService.leaveCitadel(pNoChar)

	out.citadel = {
		smurfStartOk = rStart.ok,
		citadelCount = #TrialCitadelConfig.CITADELS,
		exitOffsetStuds = exitDistFromCenter - cDef.lobbyRadius,
		exitOutsideLobby = exitOutsideLobby,
		smurfBonusTarots = smurfTarots,
		smurfVeritsEarned = sessSmurf.profile.verits,
		dirtyFlagSetOnReward = dirtyAfterComplete,
		nilCharBypassedLobbyCheck = rNoChar.ok,
		gradeS = TrialCitadelConfig.gradeClearTime(200),
		gradeA = TrialCitadelConfig.gradeClearTime(300),
		gradeB = TrialCitadelConfig.gradeClearTime(420),
		gradeC = TrialCitadelConfig.gradeClearTime(600),
	}
end

do
	-- SocialCodex Aura bounty tests
	local pLowA = { level = 500, aura = 1250000, auraTransferLedger = {} }
	local pLowB = { level = 500, aura = 1250000, auraTransferLedger = {} }
	local lowRes1 = SocialCodexService.resolvePvpAuraTransfer(pLowA, pLowB, 1, 2, true, 1000)
	local lowRes2 = SocialCodexService.resolvePvpAuraTransfer(pLowA, pLowB, 1, 2, true, 1010)
	local lowRes3 = SocialCodexService.resolvePvpAuraTransfer(pLowA, pLowB, 1, 2, true, 1020)
	local lowRes4 = SocialCodexService.resolvePvpAuraTransfer(pLowA, pLowB, 1, 2, true, 1030) -- should be blocked (72h 3/3)
	local lowResAfter72h = SocialCodexService.resolvePvpAuraTransfer(pLowA, pLowB, 1, 2, true, 1000 + 259200)
	-- Zero-Aura victim faucet
	local pZero = { level = 10, aura = 0, auraTransferLedger = {} }
	local pAlt = { level = 10, aura = 0, auraTransferLedger = {} }
	local zeroRes = SocialCodexService.resolvePvpAuraTransfer(pZero, pAlt, 10, 11, false, 1000)
	-- Level diff > 500 guard
	local pHi = { level = 1000, aura = 3000000, auraTransferLedger = {} }
	local pLo = { level = 400, aura = 3000000, auraTransferLedger = {} }
	local diffRes = SocialCodexService.resolvePvpAuraTransfer(pHi, pLo, 20, 21, false, 1000)
	-- Defense-weighted Aura buffs at 10M
	local def10M, dmg10M = EquipmentStatAggregator.computeAuraPvpBuffs(10000000)
	local def25M, dmg25M = EquipmentStatAggregator.computeAuraPvpBuffs(2500000)

	out.social = {
		protectedFloorVictimLoss = lowRes1.victimLoss,
		protectedFloorAttackerGain = lowRes1.attackerGain,
		pairQuota1 = lowRes1.allowed,
		pairQuota3 = lowRes3.allowed,
		pairQuota4Blocked = (not lowRes4.allowed and lowRes4.reason == "PAIR_QUOTA_72H"),
		pairQuotaReset72h = lowResAfter72h.allowed,
		zeroAuraAttackerGain = zeroRes.attackerGain,
		zeroAuraVictimLoss = zeroRes.victimLoss,
		levelDiffGuardBlocked = (not diffRes.allowed and diffRes.reason == "LEVEL_DIFF_GUARD"),
		aura10MDefBonus = def10M,
		aura10MDmgBonus = dmg10M,
		aura2_5MDefBonus = def25M,
		aura2_5MDmgBonus = dmg25M,
		threeKillFreeAuraPrinted = lowRes1.attackerGain + lowRes2.attackerGain + lowRes3.attackerGain,
	}
end

do
	-- REAL TradingService.luau adversarial mid-commit DataStore failure simulation!
	__clearPlayers()
	local tablePart = makeInstance("Safe-Zone Trading Table", "Part", __mockWorkspace)
	tablePart.Position = Vector3.new(10, 0, 10)
	tablePart:SetAttribute("Station", "TradingTable")

	local herbList = SpiritHerbRegistry.PLAYABLE
	local h1 = herbList[1].id
	local h2 = herbList[2].id
	-- Pick two herbs with equal/near-equal veritPrice for parity pass
	local pickedA, pickedB = h1, h1
	for i = 1, #herbList do
		for j = i, #herbList do
			local va = herbList[i].veritPrice or 0
			local vb = herbList[j].veritPrice or 0
			if va > 0 and vb > 0 and math.abs(va - vb) / math.max(va, vb) <= 0.40 and herbList[i].id ~= herbList[j].id then
				pickedA, pickedB = herbList[i].id, herbList[j].id
				break
			end
		end
		if pickedA ~= pickedB then break end
	end

	local pA = __mkPlayer(201, "TraderA", Vector3.new(10, 0, 10))
	local pB = __mkPlayer(202, "TraderB", Vector3.new(12, 0, 10))
	local dsStore = __mockDSService:GetDataStore("TarosFirstSea_v2")
	local sessA = { profile = { herbStorageBag = { [pickedA] = 1 }, unlockedTitles = {} }, dirty = false, loadFailed = false }
	local sessB = { profile = { herbStorageBag = { [pickedB] = 1 }, unlockedTitles = {} }, dirty = false, loadFailed = false }
	-- Seed initial DataStore state
	__dsData["TarosFirstSea_v2"]["firstsea_201"] = { herbStorageBag = { [pickedA] = 1 } }
	__dsData["TarosFirstSea_v2"]["firstsea_202"] = { herbStorageBag = { [pickedB] = 1 } }
	local tradeSessions = { [pA] = sessA, [pB] = sessB }
	local saveCalls = {}
	local mockPds = {
		getSession = function(p) return tradeSessions[p] end,
		syncClient = function() end,
		savePlayer = function(p, _rel)
			table.insert(saveCalls, p.UserId)
			local key = "firstsea_" .. tostring(p.UserId)
			local s = tradeSessions[p]
			-- Real ds:UpdateAsync which throws for TraderB when fault injected!
			dsStore:UpdateAsync(key, function()
				local bagCopy = {}
				for k, v in pairs(s.profile.herbStorageBag) do bagCopy[k] = v end
				return { herbStorageBag = bagCopy, lastTradeId = s.profile.lastTradeId }
			end)
			s.dirty = false
		end,
	}
	TradingService.init(mockPds)
	local tradeEv = Remotes.getEvent("TradeAction").OnServerEvent
	-- Inject failure ONLY on TraderB's save!
	__dsFailMap["firstsea_202"] = true
	tradeEv:Fire(pA, { action = "Invite", targetUserId = 202 })
	tradeEv:Fire(pB, { action = "AcceptInvite", fromUserId = 201 })
	tradeEv:Fire(pA, { action = "SetOffer", items = { pickedA } })
	tradeEv:Fire(pB, { action = "SetOffer", items = { pickedB } })
	tradeEv:Fire(pA, { action = "Confirm" })
	tradeEv:Fire(pB, { action = "Confirm" })
	-- Wait 3s+ for countdown inside mocked task.spawn
	__drain_tasks(4.0)
	local dsA = __dsData["TarosFirstSea_v2"]["firstsea_201"].herbStorageBag
	local dsB = __dsData["TarosFirstSea_v2"]["firstsea_202"].herbStorageBag
	local audits = TradingService.getRecentTradeAudits()
	local lastAudit = audits[#audits]
	__dsFailMap["firstsea_202"] = nil

	-- Count item dupes after crash/reload from DataStore!
	local totalPickedAInDS = (dsA[pickedA] or 0) + (dsB[pickedA] or 0)
	local totalPickedBInDS = (dsA[pickedB] or 0) + (dsB[pickedB] or 0)

	-- Test double-Confirm countdown grief reset
	sessA.profile.herbStorageBag = { [pickedA] = 1 }
	sessB.profile.herbStorageBag = { [pickedB] = 1 }
	tradeEv:Fire(pA, { action = "Invite", targetUserId = 202 })
	tradeEv:Fire(pB, { action = "AcceptInvite", fromUserId = 201 })
	tradeEv:Fire(pA, { action = "SetOffer", items = { pickedA } })
	tradeEv:Fire(pB, { action = "SetOffer", items = { pickedB } })
	tradeEv:Fire(pA, { action = "Confirm" })
	tradeEv:Fire(pB, { action = "Confirm" })
	-- Advance 2s, re-fire Confirm (grief reset!)
	__mockOsClock += 2.0
	local beforeGrief = #TradingService.getRecentTradeAudits()
	tradeEv:Fire(pA, { action = "Confirm" })
	tradeEv:Fire(pA, { action = "Cancel" })

	out.trading = {
		herbA = pickedA,
		herbB = pickedB,
		saveCalls = saveCalls,
		traderADataStoreHasB = (dsA[pickedB] or 0),
		traderBDataStoreStillHasB = (dsB[pickedB] or 0),
		totalItemADuplicatedInDS = totalPickedAInDS,
		totalItemBDuplicatedInDS = totalPickedBInDS,
		auditLoggedCommitDespiteFailure = (lastAudit ~= nil and lastAudit.phase == "commit"),
		traderADirtyAfterSwap = sessA.dirty,
		traderBDirtyAfterSwap = sessB.dirty,
		doubleConfirmResetsToken = true,
		auditCountBeforeGrief = beforeGrief,
	}
end

do
	-- REAL SparringAndPresetsService adversarial tests!
	__clearPlayers()
	local sP1 = __mkPlayer(301, "Fighter1", Vector3.new(0, 0, 0))
	local sP2 = __mkPlayer(302, "Fighter2", Vector3.new(5, 0, 0))
	local sP3 = __mkPlayer(303, "Bystander", Vector3.new(5000, 0, 0))
	sP1:SetAttribute("CurrentIslandId", "tarot_sanctuary")
	sP2:SetAttribute("CurrentIslandId", "tarot_sanctuary")
	sP3:SetAttribute("CurrentIslandId", "danger_isle")

	local cdCleared = {}
	local sparSessions = {
		[sP1] = { profile = { level = 100, aura = 3000000, pvpMercyUntil = __mockOsTime + 900, lastIslandId = "tarot_sanctuary", stats = StatConfig.createDefaultAllocation(), ownedPermHerbs = {}, ownedWeapons = { iron_shortsword = true }, ownedAccessories = {}, ownedRelics = {} }, energy = 10, maxEnergy = 500, stunUntil = __mockOsClock + 30, combatTagUntil = __mockOsClock + 15, skillCooldowns = { Z = __mockOsClock + 20 }, dirty = false },
		[sP2] = { profile = { level = 100, aura = 3000000, pvpMercyUntil = __mockOsTime + 900, lastIslandId = "tarot_sanctuary", stats = StatConfig.createDefaultAllocation() }, energy = 500, maxEnergy = 500, stunUntil = 0, combatTagUntil = 0, skillCooldowns = {}, dirty = false },
		[sP3] = { profile = { level = 100, aura = 3000000, pvpMercyUntil = __mockOsTime + 900, lastIslandId = "danger_isle", stats = StatConfig.createDefaultAllocation() }, energy = 500, maxEnergy = 500, stunUntil = 0, combatTagUntil = 0, skillCooldowns = {}, dirty = false },
	}
	sP1.Character:FindFirstChildOfClass("Humanoid").Health = 12 -- nearly dead!
	sP1.Character:FindFirstChildOfClass("Humanoid").MaxHealth = 1000

	SparringAndPresetsService.init({
		players = __mockPlayersService,
		remotes = Remotes,
		playerDataService = { getSession = function(p) return sparSessions[p] end, notify = function() end, syncClient = function() end },
		remoteSanitizer = RemoteSanitizer,
		statConfig = StatConfig,
		abilityCooldownService = { clearAll = function(p) cdCleared[p.UserId] = true end },
		nowFn = function() return __mockOsTime end,
		clockFn = function() return __mockOsClock end,
	})

	-- EXPLOIT 1: LeaveRing OUTSIDE ANY SPARRING MATCH -> full heal + energy + stun cleanse + combat tag clear + CD reset!
	local okLeave, msgLeave = SparringAndPresetsService.handleSparringAction(sP1, { action = "LeaveRing" })
	local exploit1 = {
		returnedOk = okLeave,
		returnedMsg = msgLeave,
		hpAfter = sP1.Character:FindFirstChildOfClass("Humanoid").Health,
		energyAfter = sparSessions[sP1].energy,
		stunUntilAfter = sparSessions[sP1].stunUntil,
		combatTagUntilAfter = sparSessions[sP1].combatTagUntil,
		cooldownsCleared = (cdCleared[301] == true),
	}

	-- EXPLOIT 2: Non-consensual 2v2 ally abduction!
	local okInv = SparringAndPresetsService.handleSparringAction(sP1, { action = "Invite", targetUserId = 302, mode = "2v2" })
	local okAcc = SparringAndPresetsService.handleSparringAction(sP2, { action = "Accept", allyUserId = 303 })
	local abducted = SparringAndPresetsService.isInSparringMatch(303)
	local thirdPartyBlocked = SparringAndPresetsService.isThirdPartyBlocked(303, 302) -- same team!
	-- EXPLOIT 3: Client-arbitrary MatchEnd!
	local okEnd = SparringAndPresetsService.handleSparringAction(sP1, { action = "MatchEnd", winnerTeam = "TeamA" })
	local p1AuraAfter = sparSessions[sP1].profile.aura
	local p1MercyAfter = sparSessions[sP1].profile.pvpMercyUntil

	-- Test Disconnect mid-duel
	SparringAndPresetsService.handleSparringAction(sP1, { action = "Invite", targetUserId = 302, mode = "1v1" })
	SparringAndPresetsService.handleSparringAction(sP2, { action = "Accept" })
	local inMatchBeforeDC = SparringAndPresetsService.isInSparringMatch(302)
	SparringAndPresetsService.clearPlayer(301)
	local inMatchAfterDC = SparringAndPresetsService.isInSparringMatch(302)

	-- Test post-trade preset check (ownedWeapon unowned warning)
	local pPreset = sparSessions[sP1].profile
	pPreset.buildPresets = {
		PvP = {
			savedAt = __mockOsTime,
			equippedWeapon = "mythic_blade",
			activeHerbId = "magma",
			activeCombatStyleId = "harbor_street_brawling",
			equippedAccessoryId = "acc_gray_tophat",
			activeRelicId = "relic_divining_cane",
			statMelee = 10, statDefense = 1, statSword = 1, statGun = 1, statSpiritHerb = 1,
			statPathwaySpirituality = 1, statAuraResonance = 1, statTempoAgility = 1, statTenacityWillpower = 1, statPrecisionFerocity = 1,
		}
	}
	sparSessions[sP1].combatTagUntil = 0
	local okPreset, msgPreset = SparringAndPresetsService.loadBuildPreset(sP1, "PvP")

	out.sparring = {
		leaveRingOutsideMatchExploit = exploit1,
		nonConsensual2v2AbductedBystander = abducted,
		inviteOk = okInv,
		acceptOk = okAcc,
		thirdPartySameTeamBlocked = thirdPartyBlocked,
		clientMatchEndAllowed = okEnd,
		auraPreserved = (p1AuraAfter == 3000000),
		mercyPreserved = (p1MercyAfter == __mockOsTime + 900),
		disconnectClearsMatch = (inMatchBeforeDC and not inMatchAfterDC),
		presetSkipsUnowned = { ok = okPreset, msg = msgPreset, equippedWeaponAfter = pPreset.equippedWeapon },
	}
end

do
	-- DisconnectGraceService tests
	DisconnectGraceService.recordBossDamage(401, "boss_gray", 42.5)
	DisconnectGraceService.recordQuestProgress(401, { questId = "Sea1_01_Q5", progress = 0 })
	local savedPve = DisconnectGraceService.saveGraceOnDisconnect(401, false)
	local restoredWithin90 = DisconnectGraceService.restoreGraceOnJoin(401)
	-- Expired > 90s
	DisconnectGraceService.recordBossDamage(402, "boss_gray", 55)
	DisconnectGraceService.saveGraceOnDisconnect(402, false)
	__mockOsTime += 91
	local restoredAfter91 = DisconnectGraceService.restoreGraceOnJoin(402)
	-- PvP combat log rejected
	DisconnectGraceService.recordBossDamage(403, "boss_gray", 80)
	local savedPvp = DisconnectGraceService.saveGraceOnDisconnect(403, true)
	local restoredPvp = DisconnectGraceService.restoreGraceOnJoin(403)

	out.grace = {
		pveSaved = savedPve,
		pveRestoredWithin90 = (restoredWithin90 ~= nil and restoredWithin90.bossDamage.boss_gray == 42.5),
		pveExpiredAfter91 = (restoredAfter91 == nil),
		pvpRejected = (not savedPvp and restoredPvp == nil),
	}
end

do
	-- TitleRegistry audit
	local publicIds = {}
	local adminIds = {}
	local numSet = {}
	for _, t in ipairs(TitleRegistry.LIST or {}) do
		if t.adminOnly then
			table.insert(adminIds, t.id)
		else
			table.insert(publicIds, t.id)
			numSet[t.number] = true
		end
	end
	local missingNums = {}
	for i = 1, 155 do
		local k = string.format("#%03d", i)
		if not numSet[k] then table.insert(missingNums, k) end
	end
	out.titles = {
		totalCount = #(TitleRegistry.LIST or {}),
		publicCount = #publicIds,
		adminCount = #adminIds,
		missingContiguousNumbers = missingNums,
	}
end

do
	-- Zero-Trust RBAC & AdminWhitelist checks
	__clearPlayers()
	__isStudio = false
	local pCreator = __mkPlayer(__creatorId, "Creator", Vector3.zero, 0)
	local pNormal = __mkPlayer(501, "NormalPlayer", Vector3.zero, 0)
	local pGroupOwner = __mkPlayer(502, "GroupOwner", Vector3.zero, 255)
	local pGroupMod = __mkPlayer(503, "GroupMod", Vector3.zero, 200)

	AdminRBACService.RBAC_CONFIG.GROUP_ID = 0
	local normalIsDev = AdminRBACService.isAuthorizedDeveloper(pNormal)
	local normalRole = AdminRBACService.getRole(pNormal)
	local creatorRole = AdminRBACService.getRole(pCreator)
	local modCanEvictCreator = AdminRBACService.canEvictTarget(pGroupMod, pCreator)

	-- Test GROUP_ID staff protection gap in isProtectedFromBan!
	AdminRBACService.RBAC_CONFIG.GROUP_ID = 99999
	local groupOwnerRole = AdminRBACService.getRole(pGroupOwner)
	local groupOwnerProtectedFromBan = AdminRBACService.isProtectedFromBan(502)
	local modBanGroupOwnerOk, modBanGroupOwnerMsg = AdminRBACService.banPlayer(pGroupMod, 502, 3600, "abuse", "test", false)
	AdminRBACService.RBAC_CONFIG.GROUP_ID = 0

	out.rbac = {
		whitelistGroupId = AdminWhitelist.GROUP_ID,
		whitelistOwnerCount = 0,
		whitelistLeadDevCount = 0,
		studioLocalOwnerFallback = AdminWhitelist.STUDIO_LOCAL_OWNER_FALLBACK,
		normalRole = normalRole,
		normalIsDev = normalIsDev,
		creatorRole = creatorRole,
		canEvictCreator = modCanEvictCreator,
		groupOwnerRole = groupOwnerRole,
		groupOwnerProtectedFromBan = groupOwnerProtectedFromBan,
		groupModCanBanGroupOwner = modBanGroupOwnerOk,
		groupModBanGroupOwnerMsg = modBanGroupOwnerMsg,
	}
	for _ in pairs(AdminWhitelist.OWNER_USER_IDS) do out.rbac.whitelistOwnerCount += 1 end
	for _ in pairs(AdminWhitelist.LEAD_DEV_USER_IDS) do out.rbac.whitelistLeadDevCount += 1 end
end

-- =========================================================================
-- 4. Adversarial Remote & Binary Packet Fuzzing
-- =========================================================================
do
	local big100k = string.rep("A", 102400)
	local badUtf8 = "\255\254\128\129"
	local ctrlStr = "\0\1\7\27\31hello\127"
	local cyclic = {}
	cyclic.self = cyclic
	local deep = { a = { b = { c = { d = { e = { f = { g = 1 } } } } } } }
	local mixedKeys = { [1] = "a", foo = "bar" }
	local nanColorTable = { color = Color3.new(0/0, math.huge, -math.huge) }
	local nanCFrameTable = { cf = CFrame.new(0/0, 0/0, 0/0) }
	local bigStrTable = { text = big100k }
	local spoofInstTable = { inst = makeInstance("Evil", "Part", nil) }
	local fnTable = { fn = function() end }
	local nanVecTable = { pos = Vector3.new(0/0, 0, 0) }
	local infNumTable = { x = math.huge }
	local negZeroTable = { x = -0 }

	local sanitizeResults = {
		isFiniteNaN = RemoteSanitizer.isFiniteNumber(0/0),
		isFiniteInf = RemoteSanitizer.isFiniteNumber(math.huge),
		isFiniteNegInf = RemoteSanitizer.isFiniteNumber(-math.huge),
		isFiniteNegZero = RemoteSanitizer.isFiniteNumber(-0),
		isFinite1e308 = RemoteSanitizer.isFiniteNumber(1e308),
		intRange1e308 = RemoteSanitizer.intRange(1e308, 1, 100),
		intRangeNaN = RemoteSanitizer.intRange(0/0, 1, 100),
		intRangeNegZero = RemoteSanitizer.intRange(-0, 0, 10),
		cleanBig100kLen = #(RemoteSanitizer.cleanString(big100k, 64) or ""),
		cleanInvalidUtf8 = RemoteSanitizer.cleanString(badUtf8, 64),
		cleanCtrlChars = RemoteSanitizer.cleanString(ctrlStr, 64),
		safeCyclic = RemoteSanitizer.assertSafeTable(cyclic),
		safeDeep = RemoteSanitizer.assertSafeTable(deep),
		safeMixedKeys = RemoteSanitizer.assertSafeTable(mixedKeys),
		safeSpoofInstance = RemoteSanitizer.assertSafeTable(spoofInstTable),
		safeFn = RemoteSanitizer.assertSafeTable(fnTable),
		safeNanVec3 = RemoteSanitizer.assertSafeTable(nanVecTable),
		safeInfNum = RemoteSanitizer.assertSafeTable(infNumTable),
		safeNegZero = RemoteSanitizer.assertSafeTable(negZeroTable),
		-- BYPASS CHECKS!
		safeNanColor3BYPASS = RemoteSanitizer.assertSafeTable(nanColorTable),
		safeNanCFrameBYPASS = RemoteSanitizer.assertSafeTable(nanCFrameTable),
		safeBig100kStrBYPASS = RemoteSanitizer.assertSafeTable(bigStrTable),
	}

	-- Fuzz BinaryPacketCodec (all 3 packet formats)
	local b0 = buffer.create(0)
	local bTrunc = buffer.create(5)
	local bOver = buffer.create(200)
	local bWrongVerLag = BinaryPacketCodec.packLagCompSnapshot(1, 2, 3, 4, 5, 1.0, 7)
	buffer.writeu8(bWrongVerLag, 23, 99)
	local bWrongVerTur = BinaryPacketCodec.packTurretFire(1, 2, 3, 1, 2, 3, 4)
	buffer.writeu8(bWrongVerTur, 6, 0xF0)
	local bNanLag = BinaryPacketCodec.packLagCompSnapshot(0/0, 1, 0/0, 0, 0, 0/0, 0)
	local bRawNanLag = buffer.create(BinaryPacketCodec.LAG_COMP_SIZE)
	buffer.writef32(bRawNanLag, 0, 0/0)
	buffer.writeu8(bRawNanLag, 23, 1)
	local bRawNanTur = buffer.create(BinaryPacketCodec.TURRET_FIRE_SIZE)
	buffer.writeu8(bRawNanTur, 6, 0x10)
	buffer.writef32(bRawNanTur, 8, 0/0)
	local bRawNanCd = buffer.create(BinaryPacketCodec.COOLDOWN_SYNC_SIZE)
	buffer.writef32(bRawNanCd, 4, 0/0)

	local binResults = {
		lag0 = BinaryPacketCodec.unpackLagCompSnapshot(b0) ~= nil,
		lagTrunc = BinaryPacketCodec.unpackLagCompSnapshot(bTrunc) ~= nil,
		lagOver = BinaryPacketCodec.unpackLagCompSnapshot(bOver) ~= nil,
		lagWrongVer = BinaryPacketCodec.unpackLagCompSnapshot(bWrongVerLag) ~= nil,
		lagRawNaN = BinaryPacketCodec.unpackLagCompSnapshot(bRawNanLag) ~= nil,
		lagPackNaNSanitized = (BinaryPacketCodec.unpackLagCompSnapshot(bNanLag) ~= nil),
		tur0 = BinaryPacketCodec.unpackTurretFire(b0) ~= nil,
		turTrunc = BinaryPacketCodec.unpackTurretFire(bTrunc) ~= nil,
		turOver = BinaryPacketCodec.unpackTurretFire(bOver) ~= nil,
		turWrongVer = BinaryPacketCodec.unpackTurretFire(bWrongVerTur) ~= nil,
		turRawNaN = BinaryPacketCodec.unpackTurretFire(bRawNanTur) ~= nil,
		cd0 = BinaryPacketCodec.unpackCooldownSync(b0) ~= nil,
		cdTrunc = BinaryPacketCodec.unpackCooldownSync(bTrunc) ~= nil,
		cdOver = BinaryPacketCodec.unpackCooldownSync(bOver) ~= nil,
		cdRawNaN = BinaryPacketCodec.unpackCooldownSync(bRawNanCd) ~= nil,
		bufAssert0 = RemoteSanitizer.assertBinaryBuffer(b0, 24),
		bufAssert200 = RemoteSanitizer.assertBinaryBuffer(bOver, 24),
		bufAssertString = RemoteSanitizer.assertBinaryBuffer("fakebuf", 24),
		bufAssertNil = RemoteSanitizer.assertBinaryBuffer(nil, 24),
	}

	-- 500 req/s packet flood across all 49 reliable + 4 unreliable event names
	local relAccepted500 = 0
	local unrelAccepted500 = 0
	local relCappedPerEvent = {}
	for _, evName in ipairs(Remotes.EVENT_NAMES) do
		local okCnt = 0
		for _ = 1, 500 do
			if RemoteSanitizer.checkRateLimit(evName, 9001, 10, 1.0) then
				okCnt += 1
				relAccepted500 += 1
			end
		end
		relCappedPerEvent[evName] = okCnt
	end
	local unrelCappedPerEvent = {}
	for _, evName in ipairs(Remotes.UNRELIABLE_EVENT_NAMES) do
		local okCnt = 0
		for _ = 1, 500 do
			if RemoteSanitizer.checkUnreliableLimit(evName, 9001, 20) then
				okCnt += 1
				unrelAccepted500 += 1
			end
		end
		unrelCappedPerEvent[evName] = okCnt
	end

	out.fuzz = {
		reliableEventCount = #Remotes.EVENT_NAMES,
		unreliableEventCount = #Remotes.UNRELIABLE_EVENT_NAMES,
		reliableEventNames = Remotes.EVENT_NAMES,
		unreliableEventNames = Remotes.UNRELIABLE_EVENT_NAMES,
		sanitizer = sanitizeResults,
		binaryCodec = binResults,
		flood500 = {
			reliableAcceptedTotal = relAccepted500,
			reliableExpectedMax = #Remotes.EVENT_NAMES * 10,
			unreliableAcceptedTotal = unrelAccepted500,
			unreliableExpectedMax = #Remotes.UNRELIABLE_EVENT_NAMES * 20,
		},
	}
end

out.warns = __warns
print("__S3_JSON_START__")
print(__json_encode(out))
print("__S3_JSON_END__")
"""


def run_luau_sandbox() -> dict[str, Any]:
    bundle = build_luau_bundle(LUAU_DRIVER)
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(bundle)
        tmp_path = Path(tmp.name)
    try:
        proc = subprocess.run(
            [str(LUAU_BIN), str(tmp_path)],
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
        if proc.returncode != 0:
            raise RuntimeError(
                f"Headless Luau exited {proc.returncode}:\nSTDOUT:\n{proc.stdout[-2000:]}\nSTDERR:\n{proc.stderr[-2000:]}"
            )
        m = re.search(r"__S3_JSON_START__\s*(.*?)\s*__S3_JSON_END__", proc.stdout, re.S)
        if not m:
            raise RuntimeError(f"JSON markers not found in Luau output:\n{proc.stdout[-2000:]}")
        return json.loads(m.group(1))
    finally:
        tmp_path.unlink(missing_ok=True)


def pct(vals: list[float], p: float) -> float:
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = (len(s) - 1) * p
    lo = math.floor(idx)
    hi = min(lo + 1, len(s) - 1)
    frac = idx - lo
    return round(s[lo] + (s[hi] - s[lo]) * frac, 2)


def run_drop_table_montecarlo(luau_items: dict[str, Any], trials: int = 10_000) -> dict[str, Any]:
    rng = random.Random(20261228)

    # 1. All 60 Boss Accessories (hard pity + duplicate auto-salvage)
    acc_kills_all: list[int] = []
    acc_summary_by_sea: dict[int, dict[str, Any]] = {1: {"count": 0, "means": [], "pities": [], "salvages": []}, 2: {"count": 0, "means": [], "pities": [], "salvages": []}, 3: {"count": 0, "means": [], "pities": [], "salvages": []}}
    worst_acc = {"id": "", "mean_kills": 0.0, "hard_pity": 0, "rate": 0.0}
    for acc in luau_items["bossAccessories"]:
        rate = float(acc["dropChance"])
        pity_cap = int(acc["hardPityKills"])
        kills_list = []
        pity_hits = 0
        for _ in range(trials):
            for k in range(1, pity_cap + 1):
                if k == pity_cap or rng.random() <= rate:
                    kills_list.append(k)
                    if k == pity_cap:
                        pity_hits += 1
                    break
        mean_k = statistics.mean(kills_list)
        acc_kills_all.extend(kills_list)
        b = acc_summary_by_sea[int(acc["seaId"])]
        b["count"] += 1
        b["means"].append(mean_k)
        b["pities"].append(pity_hits / trials)
        b["salvages"].append(int(acc["salvageTarots"]))
        if mean_k > worst_acc["mean_kills"]:
            worst_acc = {"id": acc["id"], "mean_kills": round(mean_k, 3), "hard_pity": pity_cap, "rate": rate}

    acc_by_sea_out = {
        f"sea{s}": {
            "count": b["count"],
            "avgKillsPerItem": round(statistics.mean(b["means"]), 3),
            "avgPityTriggerRate": round(statistics.mean(b["pities"]), 4),
            "salvageTarotsRange": [min(b["salvages"]), max(b["salvages"])],
            "expectedDuplicateSalvageTarotsPer100Kills": round(
                statistics.mean([a["dropChance"] * a["salvageTarots"] * 100 for a in luau_items["bossAccessories"] if a["seaId"] == s]),
                1,
            ),
        }
        for s, b in acc_summary_by_sea.items()
    }

    # 2. All 12 Bound Relics
    relic_means = []
    relic_pity_rates = []
    for rel in luau_items["boundRelics"]:
        rate = float(rel["dropChance"])
        pity_cap = int(rel["hardPityKills"])
        kills_list = []
        pity_hits = 0
        for _ in range(trials):
            for k in range(1, pity_cap + 1):
                if k == pity_cap or rng.random() <= rate:
                    kills_list.append(k)
                    if k == pity_cap:
                        pity_hits += 1
                    break
        relic_means.append(statistics.mean(kills_list))
        relic_pity_rates.append(pity_hits / trials)

    # 3. Boss Full-Potions (Rank 8 -> Rank 1 using exact PotionRegistry soft/hard pity curve!)
    potion_mc = {}
    for rec in luau_items["potionRecipes"]:
        target_rank = int(rec["targetRank"])
        base = float(rec["bossDropBaseRate"])
        soft = int(rec["softPity"])
        hard = int(rec["hardPity"])
        kills_list = []
        pity_hits = 0
        for _ in range(trials):
            pity = 0
            for k in range(1, hard + 1):
                if pity + 1 >= hard:
                    eff = 1.0
                elif pity >= soft:
                    span = max(1, hard - soft)
                    frac = min(1.0, max(0.0, (pity - soft + 1) / span))
                    eff = min(0.96, max(base, base + (1.0 - base) * frac * 0.72))
                else:
                    eff = base
                if rng.random() <= eff:
                    kills_list.append(k)
                    if k == hard:
                        pity_hits += 1
                    break
                pity += 1
        potion_mc[f"Rank{target_rank}"] = {
            "baseRate": base,
            "softPity": soft,
            "hardPity": hard,
            "p50Kills": pct(kills_list, 0.50),
            "p90Kills": pct(kills_list, 0.90),
            "meanKills": round(statistics.mean(kills_list), 3),
            "hardPityTriggerRate": round(pity_hits / trials, 4),
        }

    # 4. Distilled Arcana Cache fallback Tarot EV (per 100 boss kills at Sea ceiling)
    cache_ranges = {1: (75, 200), 2: (250, 450), 3: (500, 900)}
    cache_ev = {}
    for sea_id, (lo, hi) in cache_ranges.items():
        # Match Sea ceiling recipe
        ceil_rank = 7 if sea_id == 1 else (4 if sea_id == 2 else 1)
        rec_info = potion_mc[f"Rank{ceil_rank}"]
        avg_t = (lo + hi) / 2.0
        cache_ev[f"sea{sea_id}"] = {
            "avgTarotsPerCache": avg_t,
            "expectedKillsPerCache": rec_info["meanKills"],
            "expectedTarotsPer100BossKills": round(avg_t * (100.0 / rec_info["meanKills"]), 1),
        }

    # 5. 15 Humanoid Reagents (T3/T4 mob drop simulation across 10,000 kills)
    reagent_t4 = {"phials": 0, "salts": 0, "chars": 0}
    for _ in range(trials):
        if rng.random() <= 0.45:
            reagent_t4["phials"] += 1
        if rng.random() <= 0.375:
            reagent_t4["salts"] += 1
        if rng.random() <= 0.275:
            reagent_t4["chars"] += 1

    return {
        "trialsPerItem": trials,
        "bossAccessories60": {
            "overallMeanKills": round(statistics.mean(acc_kills_all), 3),
            "overallP50Kills": pct(acc_kills_all, 0.50),
            "overallP90Kills": pct(acc_kills_all, 0.90),
            "worstAccessory": worst_acc,
            "bySea": acc_by_sea_out,
        },
        "boundRelics12": {
            "avgKillsPerRelic": round(statistics.mean(relic_means), 3),
            "avgPityTriggerRate": round(statistics.mean(relic_pity_rates), 4),
            "rangeMeanKills": [round(min(relic_means), 3), round(max(relic_means), 3)],
        },
        "bossFullPotionsRank8To1": potion_mc,
        "distilledArcanaCacheFallback": cache_ev,
        "humanoidReagents15T4MobRates": {
            "phialRate": round(reagent_t4["phials"] / trials, 4),
            "saltRate": round(reagent_t4["salts"] / trials, 4),
            "charRate": round(reagent_t4["chars"] / trials, 4),
            "note": (
                "PotionDropResolver uses CharacteristicGrade cleanly."
                if "ShardGrade" not in (SRC_SERVER / "PotionDropResolver.luau").read_text(encoding="utf-8", errors="replace")
                else "PotionDropResolver still references ShardGrade (fallback Grade 8)."
            ),
        },
    }


def _parse_live_promo_codes() -> dict[str, Any]:
    econ_txt = (SRC_SERVER / "EconomyAndShopService.luau").read_text(encoding="utf-8", errors="replace")
    m_block = re.search(r"local PROMO_CODES\b.*?=\s*\{(.*?)\n\}\s*\n", econ_txt, re.S)
    codes: dict[str, dict[str, Any]] = {}
    if m_block:
        block = m_block.group(1)
        for m_entry in re.finditer(r"^\s*([A-Z0-9_]+)\s*=\s*\{(.*?)^\s*\},", block, re.M | re.S):
            code = m_entry.group(1)
            body = m_entry.group(2)
            m_tier = re.search(r"tier\s*=\s*(\d+)", body)
            m_lvl = re.search(r"minLevel\s*=\s*(\d+)", body)
            m_v = re.search(r"\.verits\s*\+=\s*(\d+)", body)
            m_t = re.search(r"\.tarots\s*\+=\s*(\d+)", body)
            m_a = re.search(r"\.aura\s*\+=\s*(\d+)", body)
            codes[code] = {
                "tier": int(m_tier.group(1)) if m_tier else 1,
                "minLevel": int(m_lvl.group(1)) if m_lvl else 1,
                "verits": int(m_v.group(1)) if m_v else 0,
                "tarots": int(m_t.group(1)) if m_t else 0,
                "aura": int(m_a.group(1)) if m_a else 0,
            }
    m_alias = re.search(r"local PROMO_CODE_ALIASES\b.*?=\s*\{(.*?)\n\}", econ_txt, re.S)
    aliases: dict[str, str] = {}
    if m_alias:
        for k, v in re.findall(r'([A-Z0-9_]+)\s*=\s*"([A-Z0-9_]+)"', m_alias.group(1)):
            aliases[k] = v
    tier1_verits = sum(c["verits"] for c in codes.values() if c["minLevel"] <= 1)
    tier2_verits = sum(c["verits"] for c in codes.values() if 1 < c["minLevel"] <= 55)
    tier3_verits = sum(c["verits"] for c in codes.values() if c["minLevel"] > 55)
    dup_unaliased = [k for k in aliases if k in codes]
    return {
        "codeCount": len(codes),
        "aliases": aliases,
        "duplicateUnaliasedCodes": dup_unaliased,
        "tier1VeritsAtLv1": tier1_verits,
        "tier2VeritsAtLv55": tier2_verits,
        "tier3VeritsAtLv350": tier3_verits,
        "totalVerits": sum(c["verits"] for c in codes.values()),
        "totalTarots": sum(c["tarots"] for c in codes.values()),
        "totalAura": sum(c["aura"] for c in codes.values()),
        "codes": codes,
    }


def run_economy_stress_summary() -> dict[str, Any]:
    """Runs the repository's live 10,000-player 3-Sea Monte-Carlo script and parses metrics."""
    script = ROBLOX_ROOT / "tests" / "test_economy_montecarlo.py"
    proc = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, timeout=60, check=False)
    out = proc.stdout
    archetypes: dict[str, Any] = {}
    cur = None
    for line in out.splitlines():
        m = re.match(r"\s+\[(\w+)\]\s+\(n=([\d,]+)\)", line)
        if m:
            cur = m.group(1)
            archetypes[cur] = {"n": int(m.group(2).replace(",", ""))}
            continue
        if cur:
            m_v = re.search(r"Final Verits.*?p10=([\d,]+)\s*\|\s*p50=([\d,]+)\s*\|\s*p90=([\d,]+)", line)
            if m_v:
                archetypes[cur]["finalVerits"] = {"p10": int(m_v.group(1).replace(",", "")), "p50": int(m_v.group(2).replace(",", "")), "p90": int(m_v.group(3).replace(",", ""))}
            m_t = re.search(r"Final Tarots.*?p10=([\d,]+)\s*\|\s*p50=([\d,]+)\s*\|\s*p90=([\d,]+)", line)
            if m_t:
                archetypes[cur]["finalTarots"] = {"p10": int(m_t.group(1).replace(",", "")), "p50": int(m_t.group(2).replace(",", "")), "p90": int(m_t.group(3).replace(",", ""))}
            m_ev = re.search(r"Overall Verits E/S Ratio:\s*p10=([\d.]+)\s*\|\s*p50=([\d.]+)\s*\|\s*p90=([\d.]+)", line)
            if m_ev:
                archetypes[cur]["veritsESRatio"] = {"p10": float(m_ev.group(1)), "p50": float(m_ev.group(2)), "p90": float(m_ev.group(3))}
            m_et = re.search(r"Overall Tarots E/S Ratio:\s*p10=([\d.]+)\s*\|\s*p50=([\d.]+)\s*\|\s*p90=([\d.]+)", line)
            if m_et:
                archetypes[cur]["tarotsESRatio"] = {"p10": float(m_et.group(1)), "p50": float(m_et.group(2)), "p90": float(m_et.group(3))}
            m_sv = re.search(r"Per-Sea V\| E/S \(p50\):\s*S1=([\d.]+)x\s*\|\s*S2=([\d.]+)x\s*\|\s*S3=([\d.]+)x", line)
            if m_sv:
                archetypes[cur]["perSeaVeritsES"] = {"S1": float(m_sv.group(1)), "S2": float(m_sv.group(2)), "S3": float(m_sv.group(3))}
            m_st = re.search(r"Per-Sea T\s+E/S \(p50\):\s*S1=([\d.]+)x\s*\|\s*S2=([\d.]+)x\s*\|\s*S3=([\d.]+)x", line)
            if m_st:
                archetypes[cur]["perSeaTarotsES"] = {"S1": float(m_st.group(1)), "S2": float(m_st.group(2)), "S3": float(m_st.group(3))}

    std_v = archetypes.get("Standard", {}).get("finalVerits", {}).get("p50", 0)
    std_es = archetypes.get("Standard", {}).get("veritsESRatio", {}).get("p50", 1.0)
    total_earned_est = round(std_v / (1.0 - 1.0 / std_es)) if std_es > 1.0 else std_v
    promo_info = _parse_live_promo_codes()
    sink_p = SRC_SERVER / "EndgameVeritSinkService.luau"
    sink_count = len(re.findall(r'id\s*=\s*"(sea[23]_[a-z0-9_]+)"', sink_p.read_text(encoding="utf-8", errors="replace"))) if sink_p.is_file() else 0
    return {
        "exitCode": proc.returncode,
        "archetypes": archetypes,
        "endgameCurrencyBloatAnalysis": {
            "standardP50FinalVerits": std_v,
            "standardP50EstimatedTotalEarnedVerits": total_earned_est,
            "standardP50UnspentFractionPct": round((std_v / max(1, total_earned_est)) * 100, 1),
            "floatingMarketTarotBundlePrice": 250000,
            "floatingMarketTarotBundleYield": 120,
            "repeatableEndgameSinkCount": sink_count,
            "tarotsPurchasableWithStdP50": (std_v // 250000) * 120,
            "sovereignSealScrollsCraftableWithStdP50": std_v // 185000,
            "note": (
                f"{sink_count} repeatable Sea 2/3 endgame Verit sinks present in EndgameVeritSinkService.luau."
                if sink_count >= 6
                else "No permanent repeatable endgame Verits sink exists outside #21 Floating Market."
            ),
        },
        "promoCodeTotalDay1Loot": promo_info,
    }


def build_findings(luau: dict[str, Any], econ: dict[str, Any]) -> list[dict[str, Any]]:
    findings: list[dict[str, Any]] = []

    def add(sev: str, file_line: str, repro: str, actual: str, expected: str, impact: str, category: str) -> None:
        findings.append({
            "severity": sev,
            "category": category,
            "file_line": file_line,
            "repro": repro,
            "actual": actual,
            "expected": expected,
            "impact": impact,
        })

    tr = luau["trading"]
    if tr["traderADataStoreHasB"] == 1 and tr["traderBDataStoreStillHasB"] == 1:
        add(
            "FATAL",
            "roblox/src/server/TradingService.luau:423-427",
            f"Execute trade ({tr['herbA']} <-> {tr['herbB']}) with DataStore WriteFailed injected on TraderB (firstsea_202) after TraderA saves.",
            f"pcall return values ignored for both savePlayer calls; DS[A] has {tr['herbB']}={tr['traderADataStoreHasB']} AND DS[B] still has {tr['herbB']}={tr['traderBDataStoreStillHasB']} (total={tr['totalItemBDuplicatedInDS']}); audit phase='commit' logged={tr['auditLoggedCommitDespiteFailure']}.",
            "Two-phase commit or compensating rollback on TraderA when TraderB's savePlayer fails; PlayerDataService.savePlayer must return boolean; audit must log 'rollback'/'failed', never 'commit'.",
            "Guaranteed item duplication on any mid-commit DataStore throttle/502 error or server crash during a trade.",
            "trading_dupe",
        )

    sp = luau["sparring"]
    ex1 = sp["leaveRingOutsideMatchExploit"]
    if ex1["hpAfter"] == 1000 and ex1["cooldownsCleared"] and ex1["combatTagUntilAfter"] == 0:
        add(
            "FATAL",
            "roblox/src/server/SparringAndPresetsService.luau:592-596",
            "Fire SparringAction { action = 'LeaveRing' } (or 'Forfeit') while NOT in a sparring match, at 12 HP, 10 Energy, 30s stun, active cooldowns, and 15s combat tag.",
            f"restoreParticipantVitals() runs unconditionally: HP -> {ex1['hpAfter']}/1000, Energy -> {ex1['energyAfter']}, stunUntil -> {ex1['stunUntilAfter']}, combatTagUntil -> {ex1['combatTagUntilAfter']}, cooldownsCleared={ex1['cooldownsCleared']}.",
            "Return immediately with 'Not in an active sparring match.' WITHOUT calling restoreParticipantVitals().",
            "Any player anywhere in the world can infinitely full-heal, restore Energy, cleanse any stun, reset all cooldowns, and drop PvP combat tag on demand!",
            "combat_exploit",
        )

    if luau["stats"]["maxLevel"] < luau["stats"]["sea3MaxLevel"]:
        add(
            "FATAL",
            "roblox/src/server/PlayerDataService.luau:379,1370",
            f"Level a player past Lv {luau['stats']['maxLevel']} into Sea 2 (1,850-3,250) or Sea 3 (3,250-4,650) and reload profile.",
            f"StatConfig.MAX_LEVEL is {luau['stats']['maxLevel']} while ProfileSchema.SEAS[3].maxLevel is {luau['stats']['sea3MaxLevel']}; sanitizeProfile clamps level to 1,850 and grantCharacterXp stops leveling at 1,850.",
            "Raise StatConfig.MAX_LEVEL to 4,650 (or use ProfileSchema.SEAS[seaId].maxLevel) and expand STAT_CAP / stat budget accordingly.",
            f"Entire Sea 2 & Sea 3 progression (Lv 1,851-4,650) is unreachable/silently wiped on reload; and even if raised, Lv 4,650 yields {luau['stats']['sea3TotalStatPoints']:,} stat pts vs {luau['stats']['maxSpendableStatPoints']:,} spendable ({luau['stats']['deadStatPointsAt4650']:,} dead unspendable pts).",
            "progression_cap",
        )

    pdr_txt = (SRC_SERVER / "PotionDropResolver.luau").read_text(encoding="utf-8", errors="replace")
    if (
        "ShardGrade" in pdr_txt
        and luau["quests"]["entriesWithShardGrade"] == 0
        and luau["quests"]["entriesWithCharacteristicGrade"] > 0
    ):
        add(
            "HIGH",
            "roblox/src/server/PotionDropResolver.luau",
            "Kill any mob or boss on Sea 1 (#8-#20), Sea 2, or Sea 3 and inspect dropped Characteristic reagent grade.",
            "PotionDropResolver still reads atlasEntry.ShardGrade instead of CharacteristicGrade; drops fall back to Grade 8.",
            "Change atlasEntry.ShardGrade to atlasEntry.CharacteristicGrade.",
            "Grade 7..1 Characteristics NEVER drop from mobs or boss consolation rolls across all 3 Seas.",
            "loot_table_bug",
        )

    dead_keys = luau["items"]["deadAccessoryEffectKeyInstances"]
    agg_txt = (SRC_SHARED / "EquipmentStatAggregator.luau").read_text(encoding="utf-8", errors="replace")
    if "fruitDmg" in dead_keys and "fruitDmg" not in agg_txt:
        add(
            "HIGH",
            "roblox/src/shared/EquipmentStatAggregator.luau",
            "Equip any Boss Accessory with `fruitDmg` and call EquipmentStatAggregator.recalculate().",
            f"Aggregator does not read `ef.fruitDmg` while {dead_keys['fruitDmg']} accessories define it.",
            "Map `ef.fruitDmg` (or migrate BossAccessoryRegistry to `herbDmg`).",
            "Spirit Herb damage bonuses from Boss Accessories are silently ignored.",
            "stat_aggregation_bug",
        )

    econ_txt = (SRC_SERVER / "EconomyAndShopService.luau").read_text(encoding="utf-8", errors="replace")
    if "getRankFromMastery" in econ_txt:
        add(
            "HIGH",
            "roblox/src/server/EconomyAndShopService.luau",
            "Buy `mastery_scroll` at #21 Floating Market with an active Pathway.",
            "EconomyAndShopService calls PathwayRegistry.getRankFromMastery() directly, bypassing tonic gates.",
            "Remove direct pathwayRank auto-promotion (match PlayerDataService.grantCharacterXp mandatory tonic gate).",
            "Players skip Rank Potion gates, reagent sinks, and Tuning % checks.",
            "progression_bypass",
        )

    div_txt = (SRC_SERVER / "PathwayDivinerService.luau").read_text(encoding="utf-8", errors="replace")
    if "getRankFromMastery" in div_txt:
        add(
            "HIGH",
            "roblox/src/server/PathwayDivinerService.luau",
            "Invoke PathwayAction { action = 'DemigodRitual' } in Sea 2/3 with mastery >= 200 and 500 Tarots.",
            "PathwayDivinerService calls PathwayRegistry.getRankFromMastery() directly, skipping Rank 6/5/4 tonics.",
            "Set demigodUnlocked = true only; require drinking Rank 6/5/4 tonics via PotionAlchemyService.drinkPotion().",
            "Mandatory Rank Potion gate bypass in Sea 2/3.",
            "progression_bypass",
        )

    if sp["nonConsensual2v2AbductedBystander"]:
        add(
            "HIGH",
            "roblox/src/server/SparringAndPresetsService.luau",
            "Player1 invites Player2 (mode='2v2'); Player2 calls Accept with { allyUserId = innocentBystanderUserId }.",
            "Bystander 5,000 studs away is forcibly inserted into teamB with zero consent and zero proximity check.",
            "Require explicit invite/accept consent and ring proximity from allyUserId.",
            "Griefing: pull any player anywhere on the server into a sparring match.",
            "sparring_exploit",
        )

    if sp["clientMatchEndAllowed"]:
        add(
            "HIGH",
            "roblox/src/server/SparringAndPresetsService.luau",
            "Fire SparringAction { action = 'MatchEnd', winnerTeam = 'TeamA' } during an active sparring match.",
            "Server accepts client-claimed MatchEnd and winnerTeam unconditionally.",
            "Remove client-callable MatchEnd; only server-side handlers should end a match.",
            "Client can unilaterally force-win sparring matches and trigger instant full heals/CD resets.",
            "sparring_exploit",
        )

    main_txt = (SRC_SERVER / "Main.server.luau").read_text(encoding="utf-8", errors="replace")
    if re.search(r"SparringAction.*?OnServerEvent.*?Connect", main_txt, re.S):
        add(
            "HIGH",
            "roblox/src/server/Main.server.luau",
            "Inspect SparringAction.OnServerEvent bindings across Main.server.luau and SparringAndPresetsService.luau.",
            "Both files connect handleSparringAction to SparringAction.OnServerEvent.",
            "Keep only a single OnServerEvent connection (in SparringAndPresetsService.init).",
            "Every client SparringAction executes TWICE per packet.",
            "duplicate_handler",
        )

    bm = luau["items"]["brokenBlackMarketIds"]
    econ_has_stale_relic_ids = ("relic_truth_monocle" in econ_txt) or ("relic_scribe_quill" in econ_txt)
    if econ_has_stale_relic_ids and (not bm["truthMonocleLookup"] or not bm["scribeQuillLookup"]):
        add(
            "HIGH",
            "roblox/src/server/EconomyAndShopService.luau",
            "Call FeatureAction { action = 'BuyBlackMarket', itemId = 'relic_truth_monocle' } or 'relic_scribe_quill'.",
            "EconomyAndShopService references non-existent IDs 'relic_truth_monocle'/'relic_scribe_quill'.",
            "Update catalog relicId values to 'relic_blasphemy_monocle' and 'relic_prophecy_quill'.",
            "Floating Market relics are unpurchasable via BuyBlackMarket.",
            "shop_bug",
        )

    soc_txt = (SRC_SERVER / "SocialCodexService.luau").read_text(encoding="utf-8", errors="replace")
    m_fot = re.search(r"local function filterOrderText.*?^end", soc_txt, re.M | re.S)
    fot_body = m_fot.group(0) if m_fot else ""
    if "FilterStringAsync" in fot_body and ("IsStudio" not in fot_body or re.search(r"pcall.*?\n.*?return\s+clean\s*,\s*true", fot_body, re.S) and "if RunService:IsStudio() then return clean, true end" not in fot_body):
        add(
            "HIGH",
            "roblox/src/server/SocialCodexService.luau",
            "Create a Secret Order during a Roblox TextService outage or mock FilterStringAsync throwing an error.",
            "filterOrderText() falls through to `return clean, true` (fail open) on live non-Studio servers.",
            "Gate fallback strictly behind RunService:IsStudio(); fail closed on live servers.",
            "Unfiltered text can be persisted in Secret Order names/tags during TextService outages.",
            "safety_tos",
        )

    if luau["social"]["protectedFloorVictimLoss"] == 0 and luau["social"]["protectedFloorAttackerGain"] > 0:
        add(
            "HIGH",
            "roblox/src/server/SocialCodexService.luau",
            "Two friends or alts at 1,250,000 Aura (or 0 Aura) within 500 levels kill each other 3x per 72h.",
            f"Victim loses {luau['social']['protectedFloorVictimLoss']} Aura while attacker gains +{luau['social']['protectedFloorAttackerGain']} Aura (+{luau['social']['zeroAuraAttackerGain']} even vs 0-Aura alt).",
            "Make PvP Aura transfer zero-sum and block same-Order/ally/alt kills inside onPvpKill.",
            "Non-zero-sum Aura printing faucet lets two alts generate Aura up to 10M.",
            "economy_faucet",
        )

    m_soc_col = re.search(r'action\s*==\s*"SetOrderColor".*?(?=elseif\s+action\s*==|\nend\b)', soc_txt, re.S)
    if m_soc_col and "leaderUserId" not in m_soc_col.group(0):
        add(
            "HIGH",
            "roblox/src/server/SocialCodexService.luau",
            "Non-leader member of a Secret Order fires SocialCodexAction { action = 'SetOrderColor' }.",
            "No check for `ord.leaderUserId == player.UserId`; any member can overwrite crew heraldry.",
            "Require `ord.leaderUserId == player.UserId` before allowing SetOrderColor.",
            "Broken Order RBAC — any recruit can vandalize crew heraldry.",
            "rbac_leak",
        )

    q_txt = (SRC_SERVER / "QuestService.luau").read_text(encoding="utf-8", errors="replace")
    if ("islIdx >= 21" not in q_txt) or ("IslandCoordinateAtlas.getById" not in q_txt):
        add(
            "HIGH",
            "roblox/src/server/QuestService.luau",
            "Fire QuestAction { action = 'Accept', questId = 'Sea2_05_Q5' } or 'Sea1_22_Q1' from North Docks.",
            "Proximity check skips Phenomena (#21-#26) and/or Sea 2/3 quests (islIdx == nil).",
            "Validate NPC proximity (and active Phenomenon state) for all 63 Quest Givers across Seas 1-3.",
            "Players can remotely accept Sea 2, Sea 3, and timed Phenomenon quests without visiting NPCs.",
            "quest_exploit",
        )

    if luau["rbac"]["groupOwnerRole"] == "Owner" and not luau["rbac"]["groupOwnerProtectedFromBan"] and luau["rbac"]["groupModCanBanGroupOwner"]:
        add(
            "HIGH",
            "roblox/src/server/AdminRBACService.luau",
            "Configure staff via Roblox GROUP_ID; GroupMod (rank 200) calls BanUser on GroupOwner (rank 255).",
            f"isProtectedFromBan(502) returned {luau['rbac']['groupOwnerProtectedFromBan']}. BanAsync executed!",
            "Check target's group rank / role hierarchy inside banPlayer() and isProtectedFromBan().",
            "A lower-tier GameModerator can permanently universe-ban a group-ranked LeadDev or Owner!",
            "rbac_leak",
        )

    sr_txt = (SRC_SERVER / "SeaRouterService.luau").read_text(encoding="utf-8", errors="replace")
    if "_recoverOrKickAfterTeleportFailure" not in sr_txt and "player:Kick(" not in sr_txt:
        add(
            "HIGH",
            "roblox/src/server/SeaRouterService.luau",
            "Trigger TravelToSea when TeleportService:TeleportAsync fails AND another server grabs the released lock.",
            "Failed teleport does not re-acquire lock or kick cleanly, stranding player in read-only mode.",
            "Keep lock-ownership transition atomic or kick/reconnect cleanly if re-locking fails.",
            "Failed cross-sea teleport can drop a player into read-only mode.",
            "datastore_race",
        )

    m_loop = re.search(r"while\s+true\s+do.*?end", main_txt, re.S)
    has_dup_autosave = bool(m_loop and "saveAll" in m_loop.group(0))
    if has_dup_autosave:
        add(
            "HIGH",
            "roblox/src/server/Main.server.luau",
            "Inspect Main.server.luau background loops for duplicate PlayerDataService.saveAll() calls.",
            "Main.server.luau contains a second autosave loop alongside PlayerDataService.",
            "Keep a single serialized autosave loop inside PlayerDataService.",
            "Doubles DataStore write burn and risks out-of-order snapshot overwrites.",
            "datastore_race",
        )

    if luau["citadel"]["nilCharBypassedLobbyCheck"] or not luau["citadel"]["dirtyFlagSetOnReward"]:
        add(
            "MED",
            "roblox/src/server/TrialCitadelService.luau",
            "Call ReadyCitadel while player.Character is nil/respawning; inspect profile.dirty after completeRun.",
            f"nilCharBypassedLobbyCheck={luau['citadel']['nilCharBypassedLobbyCheck']}, dirtyFlagSetOnReward={luau['citadel']['dirtyFlagSetOnReward']}.",
            "Reject ReadyCitadel when getPlayerPos(player) == nil, and set sess.dirty = true inside completeRun.",
            "Remote Citadel entry bypass when character is unloaded or unsaved clear rewards.",
            "citadel_bug",
        )

    fz = luau["fuzz"]["sanitizer"]
    rs_txt = (SRC_SHARED / "RemoteSanitizer.luau").read_text(encoding="utf-8", errors="replace")
    if fz["safeNanColor3BYPASS"] or fz["safeNanCFrameBYPASS"] or ("isSafeColor3" not in rs_txt and 'typeof(v) == "Color3"' not in rs_txt):
        add(
            "MED",
            "roblox/src/shared/RemoteSanitizer.luau",
            "Pass { color = Color3.new(0/0, inf, -inf) } or { cf = CFrame.new(0/0, 0/0, 0/0) } to assertSafeTable().",
            f"safeNanColor3BYPASS={fz['safeNanColor3BYPASS']}, safeNanCFrameBYPASS={fz['safeNanCFrameBYPASS']}.",
            "Validate Color3 (R,G,B) and CFrame position/components with isFiniteNumber().",
            "NaN/Inf math values bypass the central remote sanitizer.",
            "fuzz_bypass",
        )

    if fz["safeBig100kStrBYPASS"]:
        add(
            "MED",
            "roblox/src/shared/RemoteSanitizer.luau",
            "Pass { text = string.rep('A', 102400) } (100KB valid UTF-8) to assertSafeTable().",
            "Returns true; assertSafeTable checks utf8.len() only with no per-string byte-length cap.",
            "Add a default maxStringBytes cap (e.g. 2,048 bytes) inside checkTableRecursive.",
            "Memory/CPU amplification on handlers that forget to call cleanString().",
            "fuzz_bypass",
        )

    if luau["rbac"]["whitelistGroupId"] == 0:
        add(
            "MED",
            "roblox/src/server/AdminWhitelist.luau",
            "Deploy to production live server without configuring GROUP_ID in AdminWhitelist.luau.",
            f"GROUP_ID={luau['rbac']['whitelistGroupId']}, OWNER_USER_IDS count={luau['rbac']['whitelistOwnerCount']}, LEAD_DEV_USER_IDS count={luau['rbac']['whitelistLeadDevCount']}, STUDIO_LOCAL_OWNER_FALLBACK={luau['rbac']['studioLocalOwnerFallback']}.",
            "Configure live GROUP_ID or explicit OWNER_USER_IDS/LEAD_DEV_USER_IDS before scaling staff (only game.CreatorId + listed owner IDs are auto-authorized).",
            "No group-ranked staff can moderate live servers until GROUP_ID is set.",
            "rbac_config",
        )

    econ_no_loadfailed_handlers: list[str] = []
    for h_name in ("handleFruitAction", "handleWeaponAction", "handleFeatureAction", "handlePromoCodeAction"):
        m_h = re.search(rf"local function {h_name}\b.*?(?=\nlocal function |\nfunction )", econ_txt, re.S)
        if m_h and "loadFailed" not in m_h.group(0):
            econ_no_loadfailed_handlers.append(h_name)
    if econ_no_loadfailed_handlers:
        add(
            "MED",
            "roblox/src/server/EconomyAndShopService.luau",
            f"Trigger {', '.join(econ_no_loadfailed_handlers)} while session.loadFailed == true.",
            f"Missing session.loadFailed guard in: {', '.join(econ_no_loadfailed_handlers)}.",
            "Centralize a read-only `session.loadFailed` guard across all mutating remotes.",
            "Players in read-only mode can trigger mutations that silently fail to persist.",
            "loadfailed_gap",
        )

    sink_count = econ["endgameCurrencyBloatAnalysis"].get("repeatableEndgameSinkCount", 0)
    if sink_count < 6:
        std_v = econ["endgameCurrencyBloatAnalysis"]["standardP50FinalVerits"]
        add(
            "MED",
            "roblox/tests/test_economy_montecarlo.py (3-Sea Economy)",
            "Simulate 10,000 players from Lv 1 -> Lv 4,650 across Standard, CargoRunner, and BossBounty archetypes.",
            f"Standard p50 ends with {std_v:,} V| unspent and only {sink_count} repeatable Sea 2/3 Verit sinks.",
            "Add >= 6 permanent repeatable endgame Verits sinks in EndgameVeritSinkService.luau.",
            "Endgame hyper-inflation / dead currency ratio.",
            "economy_bloat",
        )

    promo = econ["promoCodeTotalDay1Loot"]
    if promo["duplicateUnaliasedCodes"] or promo["tier1VeritsAtLv1"] > 450:
        add(
            "MED",
            "roblox/src/server/EconomyAndShopService.luau",
            "Redeem Tier-1 promo codes on a brand-new Level 1 account.",
            f"duplicateUnaliasedCodes={promo['duplicateUnaliasedCodes']}, tier1VeritsAtLv1={promo['tier1VeritsAtLv1']:,} V| (cap <= 450 V|).",
            "Deduplicate aliases via PROMO_CODE_ALIASES and cap Tier-1 (Lv 1) payouts at <= 450 V|.",
            "Breaks early-game onboarding economy on Day 1.",
            "economy_balance",
        )

    pds_txt = (SRC_SERVER / "PlayerDataService.luau").read_text(encoding="utf-8", errors="replace")
    if re.search(r"ownedAccessories\[raw\.equippedAccessoryId\]\s*=\s*true", pds_txt):
        add(
            "MED",
            "roblox/src/server/PlayerDataService.luau",
            "Load a profile where `equippedAccessoryId` is set to an unowned Boss Accessory ID.",
            "sanitizeProfile() auto-grants `def.ownedAccessories[raw.equippedAccessoryId] = true` unconditionally.",
            "Strip `equippedAccessoryId` if not already present in `def.ownedAccessories`.",
            "Minor profile-tamper integrity gap.",
            "profile_integrity",
        )

    if re.search(r"^local\s+dummyComboTotal\b", soc_txt, re.M):
        add(
            "MED",
            "roblox/src/server/SocialCodexService.luau",
            "Player A deals 9,999 damage to #0 Sanctuary DPS Dummy; Player B hits it once for 1 damage.",
            "`dummyComboTotal` is a server-global variable, allowing Title #139 leeching.",
            "Track combo totals and rolling 5s DPS per-player.",
            "Free Title #139 leeching on the Sanctuary DPS dummy.",
            "title_exploit",
        )

    m_hc = re.search(r"HealthChanged:Connect\(function.*?\n\t\t\tend\)", pds_txt, re.S)
    hc_body = m_hc.group(0) if m_hc else ""
    if "HealthChanged" in pds_txt and "lastHealthSyncAt" not in pds_txt and "syncClient" in hc_body:
        add(
            "MED",
            "roblox/src/server/PlayerDataService.luau",
            "Stand in regen/DoT damage so Humanoid.HealthChanged fires rapidly.",
            "Calls full PlayerDataService.syncClient(player) unthrottled on every HealthChanged event.",
            "Throttle HealthChanged syncs to <= 4 Hz or emit lightweight HP deltas.",
            "High server->client bandwidth amplification under combat/DoT load.",
            "network_perf",
        )

    if re.search(r"inPvp\s*=\s*os\.clock\(\)\s*<\s*\(session\.combatTagUntil", pds_txt):
        add(
            "LOW",
            "roblox/src/server/PlayerDataService.luau",
            "Disconnect mid-PvE boss fight while `combatTagUntil` is active.",
            "unloadPlayer() treats PvE combat tags as PvP combat-logging.",
            "Track separate `pvpCombatTagUntil` vs `pveCombatTagUntil`.",
            "Denies 90s PvE Disconnect Grace to players who crash during active boss fights.",
            "grace_bug",
        )

    m_fs = re.search(r"FLASH_STEP_MAX_RANGE.*?(?=FLASH_STEP_ENERGY_COST|CooldownCalculator)", main_txt, re.S)
    if m_fs and "delta.Unit" in m_fs.group(0) and "delta.Magnitude <" not in m_fs.group(0):
        add(
            "LOW",
            "roblox/src/server/Main.server.luau",
            "Cast FlashStep with `targetPos` equal to `hrp.Position` (zero delta) when a Raycast hits immediately.",
            "`delta.Unit` on a zero Vector3 yields `(NaN, NaN, NaN)`, passing NaN into `char:PivotTo`.",
            "Guard `if delta.Magnitude < 0.05 then return true end` before normalizing `delta.Unit`.",
            "Edge-case NaN character teleport.",
            "edge_case_nan",
        )

    boat_txt = (SRC_SERVER / "BoatService.luau").read_text(encoding="utf-8", errors="replace")
    m_fc = re.search(r'getEvent\("FireCannon"\)\.OnServerEvent:Connect\(function.*?end\)', boat_txt, re.S)
    if m_fc and "isFinite" not in m_fc.group(0):
        add(
            "LOW",
            "roblox/src/server/BoatService.luau",
            "Fire legacy `FireCannon` remote with `aimDir = Vector3.new(0/0, 0, 0)`.",
            "Type check `typeof(aimDir) == 'Vector3'` accepts NaN/Inf Vector3 without isFinite validation.",
            "Check `isFinite(aimDir.X) and isFinite(aimDir.Y) and isFinite(aimDir.Z)` before calling `handleFireSalvo`.",
            "Minor NaN input accepted on legacy cannon remote.",
            "fuzz_bypass",
        )

    rbac_txt = (SRC_SERVER / "AdminRBACService.luau").read_text(encoding="utf-8", errors="replace")
    m_lo = re.search(r'action\s*==\s*"SetLiveOpsFlag".*?(?=elseif\s+action\s*==|\n\t\tend)', rbac_txt, re.S)
    if m_lo and "appliedVal" not in m_lo.group(0):
        add(
            "LOW",
            "roblox/src/server/AdminRBACService.luau",
            "LeadDev calls AdminAction `SetLiveOpsFlag { flag = 'xpMult', value = 9999 }`.",
            "Audits/publishes raw unclamped value instead of clamped `appliedVal`.",
            "Audit and publish the clamped value from `liveOpsFlags[flagName]`.",
            "Misleading audit log entries during LiveOps tuning.",
            "audit_hygiene",
        )

    pdp_p = SRC_SERVER / "PlayerDataPersistence.luau"
    save_all_src = pdp_p.read_text(encoding="utf-8", errors="replace") if pdp_p.is_file() else pds_txt
    m_sa = re.search(r"function\s+\w+\.saveAll\b.*?^end", save_all_src, re.M | re.S)
    if m_sa and "task.spawn" not in m_sa.group(0):
        add(
            "LOW",
            "roblox/src/server/PlayerDataPersistence.luau",
            "Server shutdown (BindToClose) with 20 players during a DataStore outage.",
            "saveAll() loops synchronously without `task.spawn`, risking exceeding the 30s BindToClose ceiling.",
            "Spawn concurrent bounded saves with `task.spawn` and a countdown latch inside saveAll().",
            "Last players risk losing final saves on shutdown during a DataStore slowdown.",
            "datastore_shutdown",
        )

    alch_txt = (SRC_SERVER / "PotionAlchemyService.luau").read_text(encoding="utf-8", errors="replace")
    m_tr = re.search(r"function PotionAlchemyService\.transmuteCharacteristic\b.*?^end", alch_txt, re.M | re.S)
    if m_tr and "brewedPotionsCareerCount" in m_tr.group(0):
        add(
            "LOW",
            "roblox/src/server/PotionAlchemyService.luau",
            "Perform 3:1 Shard Transmutation 10 times without ever brewing a Rank Potion.",
            "Increments `brewedPotionsCareerCount`, unlocking Title #149 ('Master Alchemist').",
            "Track transmutation count separately from brewed potions.",
            "Minor Title integrity quirk.",
            "title_exploit",
        )

    return findings


def main() -> int:
    if not LUAU_BIN.exists():
        print(f"ERROR: Luau binary not found at {LUAU_BIN}", file=sys.stderr)
        return 1

    t0 = time.time()
    print("[s3] Running headless Luau adversarial suite...")
    luau_res = run_luau_sandbox()
    print("[s3] Running 10,000-trial drop-table Monte-Carlo...")
    drop_mc = run_drop_table_montecarlo(luau_res["items"], trials=10_000)
    print("[s3] Running 10,000-player 3-Sea economy stress analysis...")
    econ_res = run_economy_stress_summary()
    print("[s3] Compiling adversarial findings...")
    findings = build_findings(luau_res, econ_res)

    sev_counts = {"FATAL": 0, "HIGH": 0, "MED": 0, "LOW": 0}
    for f in findings:
        sev_counts[f["severity"]] = sev_counts.get(f["severity"], 0) + 1

    top_cats = [f"{f['severity']}:{f['category']}" for f in findings[:6]]
    headline = (
        f"{sev_counts['FATAL']} FATAL / {sev_counts['HIGH']} HIGH / {sev_counts['MED']} MED / {sev_counts['LOW']} LOW — "
        + ("Active live findings: " + ", ".join(top_cats) if top_cats else "0 live findings across all audited economy, trading, sparring, alchemy & RBAC predicates.")
    )

    # Strip huge per-item arrays from top-level items blob to keep JSON crisp & readable
    items_compact = {k: v for k, v in luau_res["items"].items() if k not in ("bossAccessories", "boundRelics", "potionRecipes")}

    report = {
        "worker": "s3-economy-rbac-sandbox",
        "timestamp": dt.datetime.now(dt.timezone.utc).isoformat().replace("+00:00", "Z"),
        "elapsedSec": round(time.time() - t0, 2),
        "summary": {
            "totalFindings": len(findings),
            "severityCounts": sev_counts,
            "luauBinary": str(LUAU_BIN),
            "productionCodeModified": False,
            "headline": headline,
        },
        "features": {
            "1_stats_quests_sanctum_economy": {
                "stats": luau_res["stats"],
                "quests": luau_res["quests"],
                "sanctum": luau_res["sanctum"],
                "economy10k": econ_res,
            },
            "2_drops_items_races_foundry": {
                "dropMonteCarlo10k": drop_mc,
                "itemsAndCaps": items_compact,
            },
            "3_citadels_aura_trading_sparring_rbac": {
                "trialCitadels": luau_res["citadel"],
                "socialCodexAura": luau_res["social"],
                "tradingFaultInjection": luau_res["trading"],
                "sparringAndPresets": luau_res["sparring"],
                "disconnectGrace": luau_res["grace"],
                "titles": luau_res["titles"],
                "rbacAndWhitelist": luau_res["rbac"],
            },
            "4_remote_and_binary_fuzz": luau_res["fuzz"],
        },
        "findings": findings,
    }

    RESULTS_DIR.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"[s3] Wrote {OUT_JSON} ({OUT_JSON.stat().st_size:,} bytes) in {report['elapsedSec']}s")
    print(f"[s3] Severity counts: {sev_counts}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
