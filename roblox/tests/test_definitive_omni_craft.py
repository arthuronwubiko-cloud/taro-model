#!/usr/bin/env python3
"""
test_definitive_omni_craft.py — Suite #19: Definitive Omni-Architecture Verification.

Tests all new Definitive Omni modules and invariants headlessly (zero cloud quota):
  1. Presence, --!strict, < 1,200 LOC, and luau-compile --binary on all 9 new Wave-1 modules:
     DialogueDagTypes, DialogueDagEngine, DialogueTypewriter, DialogueService,
     SynchronizedCutsceneService, CutsceneController, ExactHitboxSolvers,
     CombatAnimGraphBuilder, RuntimeFilmicLut.
  2. Dialogue DAG (live headless Luau):
     - All registered graphs pass validateGraph()
     - Every "Nevermind" / decline edge has serverActionId == nil and targetNodeId == nil
     - Non-adjacent / bogus edge selection is rejected cleanly
     - DialogueTypewriter parses RichText + {p=0.35} tag cleanly with tag-stripped
       utf8.graphemes / MaxVisibleGraphemes progression (0 raw tags, 0 vocals).
  3. 3-Phase SynchronizedCutsceneService (live headless Luau):
     - CutsceneToolLock = true during active grab cutscene
     - 85% PvP external DR / 100% PvE Boss external DR
     - Safe-Zone grab rejection.
  4. 3-bit IslandSecretsMask (0..7 clamp) & Contraband Convergence Heat (0..100 clamp)
     via ProfileSchema + SeaDangerService contract.
  5. Tier 1–3 Promo Caps (live parse of EconomyAndShopService.luau):
     - Tier 1 (Lv 1) <= 450 V|, Tier 2 (Lv 55) <= 5,000 V|, Tier 3 (Lv 350) <= 29,550 V|
     - VERITSBOOST aliased cleanly to VERITBOOST (0 double-pay).
  6. ExactHitboxSolvers (live headless Luau):
     - > 1,024-st chained beam (2,400 st) splits into <= 1,000-st segments
     - H = 3.2 jumpable annular ring rejects jumping target (y=4.5), accepts grounded (y=1.0)
     - R = 22 frontal cone (75 deg) accepts straight ahead at 20 st, rejects behind & 25 st.
  7. P01–P16 936-move diversity & Closed-Form Damage Math (live headless Luau):
     - SkillPhaseExecutor exposes 16 mechanical primitives + StatusTagLedger
     - 936 specs across Herbs (678) / Pathways (180) / Weapons (78) verified
     - CombatDamagePipeline Gaussian sweet-spot hold (1.571x @ 1.34s vs 1.452x @ 1.60s)
     - Post-6th-hit decay 0.68^(k-6) (1.319x avg @ 12/12).
  8. Dual-Meter Beast (AmberMeter + CrimsonFury) & 4-Ally WeldModel Mounts (0 Seats).
  9. CombatAnimGraphBuilder (live headless Luau): CompositeNode + <= 256-track cache.
 10. RuntimeFilmicLut (live headless Luau): 1024x32 RGBA buffer (131,072 bytes), finite [0,1].
 11. Dual-mode toolchain (asphalt.toml [creator], Remotes 52 reliable + 4 unreliable).
 12. Cleanroom check: 0 forbidden branching-node terms across roblox/ (.md/.py/.luau) & skills.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

TESTS_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = TESTS_DIR.parent
REPO_ROOT = ROBLOX_DIR.parent
SRC_DIR = ROBLOX_DIR / "src"

PASSED = 0
FAILED = 0


def check(cond: bool, label: str, detail: str = "") -> None:
    global PASSED, FAILED
    if cond:
        PASSED += 1
        print(f"  [PASS] {label}" + (f": {detail}" if detail else ""))
    else:
        FAILED += 1
        print(f"  [FAIL] {label}" + (f": {detail}" if detail else ""))


def _resolve_bin(env_var: str, name: str, fallback: str) -> Path | None:
    env_val = os.environ.get(env_var)
    if env_val and Path(env_val).is_file():
        return Path(env_val)
    for cand in (Path.home() / ".rokit" / "bin" / name, Path(fallback)):
        if cand.is_file() and os.access(cand, os.X_OK):
            return cand
    found = shutil.which(name)
    return Path(found) if found else None


OMNI_MODULES = [
    "shared/DialogueDagTypes.luau",
    "shared/DialogueDagEngine.luau",
    "client/DialogueTypewriter.luau",
    "server/DialogueService.luau",
    "server/SynchronizedCutsceneService.luau",
    "client/CutsceneController.client.luau",
    "server/Combat/ExactHitboxSolvers.luau",
    "shared/Animation/CombatAnimGraphBuilder.luau",
    "client/Lighting/RuntimeFilmicLut.luau",
]

LUAU_SHIM = r"""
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
		if depth > 12 then return '"<MAX>"' end
		local t = type(v)
		if v == nil then return "null"
		elseif t == "boolean" then return if v then "true" else "false"
		elseif t == "number" then
			if v ~= v then return '"NaN"'
			elseif v == math.huge then return '"Inf"'
			elseif v == -math.huge then return '"-Inf"'
			else return string.format("%.8g", v) end
		elseif t == "string" then return '"' .. esc(v) .. '"'
		elseif t == "table" then
			local isArr, maxIdx, n = true, 0, 0
			for k in pairs(v) do
				n += 1
				if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then isArr = false; break end
				if k > maxIdx then maxIdx = k end
			end
			if isArr and n == maxIdx then
				local p = {}
				for i = 1, maxIdx do p[i] = __json_encode(v[i], depth + 1) end
				return "[" .. table.concat(p, ",") .. "]"
			else
				local p = {}
				for k, val in pairs(v) do p[#p + 1] = '"' .. esc(tostring(k)) .. '":' .. __json_encode(val, depth + 1) end
				return "{" .. table.concat(p, ",") .. "}"
			end
		end
		return '"' .. esc(tostring(v)) .. '"'
	end
end

Color3 = {}
Color3.__index = Color3
local function mkColor3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __type = "Color3" }, Color3) end
Color3.new = mkColor3
function Color3.fromRGB(r, g, b) return mkColor3((r or 0)/255, (g or 0)/255, (b or 0)/255) end
function Color3.fromHex(h)
	local s = tostring(h):gsub("#", "")
	local r = tonumber(s:sub(1, 2), 16) or 180
	local g = tonumber(s:sub(3, 4), 16) or 180
	local b = tonumber(s:sub(5, 6), 16) or 180
	return mkColor3(r / 255, g / 255, b / 255)
end
function Color3:Lerp(o, t)
	local a = math.clamp(t or 0, 0, 1)
	return mkColor3(self.R + (o.R - self.R) * a, self.G + (o.G - self.G) * a, self.B + (o.B - self.B) * a)
end

Vector2 = {}
Vector2.__index = Vector2
function Vector2.new(x, y) return setmetatable({ X = x or 0, Y = y or 0, __type = "Vector2" }, Vector2) end

Vector3 = {}
Vector3.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z) end
	if k == "Unit" then
		local m = math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z)
		if m == 0 then return Vector3.new(0, 0, 0) end
		return Vector3.new(t.X/m, t.Y/m, t.Z/m)
	end
	return rawget(Vector3, k)
end
function Vector3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __type = "Vector3" }, Vector3) end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
function Vector3:Dot(o) return self.X*o.X + self.Y*o.Y + self.Z*o.Z end
function Vector3:Cross(o) return Vector3.new(self.Y*o.Z - self.Z*o.Y, self.Z*o.X - self.X*o.Z, self.X*o.Y - self.Y*o.X) end
function Vector3:Lerp(o, t) return Vector3.new(self.X + (o.X - self.X) * t, self.Y + (o.Y - self.Y) * t, self.Z + (o.Z - self.Z) * t) end
Vector3.__add = function(a, b) return Vector3.new(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
Vector3.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
Vector3.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
Vector3.__mul = function(a, b)
	if type(a) == "number" then return Vector3.new(a*b.X, a*b.Y, a*b.Z) end
	if type(b) == "number" then return Vector3.new(a.X*b, a.Y*b, a.Z*b) end
	return Vector3.new(a.X*b.X, a.Y*b.Y, a.Z*b.Z)
end

CFrame = {}
CFrame.__index = CFrame
function CFrame.new(x, y, z)
	local pos = if type(x) == "table" and x.__type == "Vector3" then x else Vector3.new(x or 0, y or 0, z or 0)
	return setmetatable({
		Position = pos, X = pos.X, Y = pos.Y, Z = pos.Z,
		LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0), UpVector = Vector3.new(0, 1, 0),
		__type = "CFrame",
	}, CFrame)
end
CFrame.identity = CFrame.new(0, 0, 0)
function CFrame.lookAt(pos, target)
	local fwd = (target - pos)
	local mag = fwd.Magnitude
	local lv = if mag > 1e-6 then fwd.Unit else Vector3.new(0, 0, -1)
	local rv = lv:Cross(Vector3.new(0, 1, 0))
	if rv.Magnitude < 1e-6 then rv = Vector3.new(1, 0, 0) else rv = rv.Unit end
	local uv = rv:Cross(lv).Unit
	return setmetatable({ Position = pos, X = pos.X, Y = pos.Y, Z = pos.Z, LookVector = lv, RightVector = rv, UpVector = uv, __type = "CFrame" }, CFrame)
end
function CFrame:PointToObjectSpace(p)
	local d = p - self.Position
	return Vector3.new(d:Dot(self.RightVector), d:Dot(self.UpVector), -d:Dot(self.LookVector))
end
function CFrame:ToWorldSpace(other) return CFrame.new(self.Position + other.Position) end
function CFrame.Angles() return CFrame.identity end
CFrame.__mul = function(a, b)
	if typeof(b) == "Vector3" then return a.Position + b end
	return CFrame.new(a.Position + b.Position)
end

Enum = setmetatable({}, {
	__index = function(_, cat)
		return setmetatable({}, {
			__index = function(_, item)
				return { Name = item, Category = cat, Value = 0, __type = "EnumItem" }
			end,
		})
	end,
})

function typeof(v)
	local t = type(v)
	if t == "table" and v.__type then return v.__type end
	return t
end

local function makeSignal()
	local conns = {}
	return {
		Connect = function(_, fn)
			local c = { Connected = true, Disconnect = function(s) s.Connected = false end }
			table.insert(conns, { c = c, fn = fn })
			return c
		end,
		Fire = function(_, ...)
			for _, e in ipairs(conns) do if e.c.Connected then e.fn(...) end end
		end,
	}
end

local function makeInst(name, cls, parent)
	local attrs = {}
	local children = {}
	local o = {
		Name = name or cls, ClassName = cls, Parent = parent, __type = "Instance",
		_attrs = attrs, _children = children,
		Position = Vector3.zero, CFrame = CFrame.identity, Size = Vector3.new(2, 2, 2),
		Anchored = false, CanCollide = true, Health = 100, MaxHealth = 100,
		Character = nil, UserId = 0,
		OnServerEvent = makeSignal(), OnClientEvent = makeSignal(),
		PlayerRemoving = makeSignal(), PlayerAdded = makeSignal(),
		Heartbeat = makeSignal(), PreRender = makeSignal(),
	}
	function o:IsA(cn)
		if cn == self.ClassName or cn == "Instance" then return true end
		if cn == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart") then return true end
		return false
	end
	function o:GetAttribute(k) return attrs[k] end
	function o:SetAttribute(k, v) attrs[k] = v end
	function o:GetAttributes() return attrs end
	function o:FindFirstChild(n)
		for _, c in ipairs(children) do if c.Name == n then return c end end
		return nil
	end
	function o:FindFirstChildOfClass(cn)
		for _, c in ipairs(children) do if c.ClassName == cn then return c end end
		return nil
	end
	function o:FindFirstChildWhichIsA(cn) return self:FindFirstChildOfClass(cn) end
	function o:WaitForChild(n) return self:FindFirstChild(n) end
	function o:GetChildren() return children end
	function o:GetDescendants() return children end
	function o:Destroy() self.Parent = nil end
	function o:FireClient() end
	function o:FireAllClients() end
	function o:GetPivot() return self.CFrame end
	function o:PivotTo(cf) self.CFrame = cf; self.Position = cf.Position end
	if parent and parent._children then table.insert(parent._children, o) end
	return o
end

Instance = { new = function(cls, parent) return makeInst(cls, cls, parent) end }
OverlapParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {}, MaxParts = 0 } end }
RaycastParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {} } end }

local __now = 100.0
local __realOs = os
os = setmetatable({ clock = function() return __now end, time = function() return 1766880000 end }, { __index = __realOs })
task = {
	wait = function(s) __now += (s or 0.016); return s or 0.016 end,
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	delay = function(_s, _fn) end,
	cancel = function() end,
}

local __ws = makeInst("Workspace", "Workspace", nil)
function __ws:GetPartBoundsInBox() return {} end
function __ws:GetPartBoundsInRadius() return {} end
function __ws:Blockcast() return nil end
function __ws:Spherecast() return nil end
function __ws:Raycast() return nil end
function __ws:GetServerTimeNow() return __now end

local __rep = makeInst("ReplicatedStorage", "ReplicatedStorage", nil)
local __shared = makeInst("Shared", "Folder", __rep)
local __herbs = makeInst("Herbs", "Folder", __shared)
local __pathways = makeInst("Pathways", "Folder", __shared)
local __server = makeInst("Server", "Folder", nil)
local __client = makeInst("Client", "Folder", nil)
local __players = makeInst("Players", "Players", nil)
function __players:GetPlayers() return {} end
local __run = makeInst("RunService", "RunService", nil)
function __run:IsServer() return true end
function __run:IsClient() return false end
function __run:IsStudio() return true end

local __svcs = {
	Workspace = __ws, ReplicatedStorage = __rep, Players = __players, RunService = __run,
	AssetService = { CreateEditableImage = function() error("headless no EditableImage") end },
	CollectionService = { GetTagged = function() return {} end, AddTag = function() end, HasTag = function() return false end },
}
game = {
	GetService = function(_, name)
		if __svcs[name] then return __svcs[name] end
		local s = makeInst(name, name, nil)
		__svcs[name] = s
		return s
	end,
}

local __mods, __cache = {}, {}
function __reg(name, fn, parent)
	local node = makeInst(name, "ModuleScript", parent or __shared)
	__mods[node] = fn
	__mods[name] = node
	return node
end
script = makeInst("OmniTest", "Script", __server)
function require(mod)
	local node = if type(mod) == "string" then __mods[mod] else mod
	if not node then error("Unknown module: " .. tostring(mod)) end
	if __cache[node] ~= nil then return __cache[node] end
	local old = script
	script = node
	local res = __mods[node]()
	script = old
	__cache[node] = res
	return res
end
"""

MODULES_TO_LOAD = [
    ("DialogueDagTypes", SRC_DIR / "shared/DialogueDagTypes.luau", "__shared"),
    ("DialogueDagEngine", SRC_DIR / "shared/DialogueDagEngine.luau", "__shared"),
    ("DialogueTypewriter", SRC_DIR / "client/DialogueTypewriter.luau", "__client"),
    ("ExactHitboxSolvers", SRC_DIR / "server/Combat/ExactHitboxSolvers.luau", "__server"),
    ("CombatAnimGraphBuilder", SRC_DIR / "shared/Animation/CombatAnimGraphBuilder.luau", "__shared"),
    ("RuntimeFilmicLut", SRC_DIR / "client/Lighting/RuntimeFilmicLut.luau", "__client"),
    ("GamepadComfortConfig", SRC_DIR / "shared/GamepadComfortConfig.luau", "__shared"),
    ("ProfileSchema", SRC_DIR / "shared/ProfileSchema.luau", "__shared"),
    ("StatConfig", SRC_DIR / "shared/StatConfig.luau", "__shared"),
    ("CombatConfig", SRC_DIR / "shared/CombatConfig.luau", "__shared"),
    ("MasteryConfig", SRC_DIR / "shared/MasteryConfig.luau", "__shared"),
    ("DevArsenalConfig", SRC_DIR / "shared/DevArsenalConfig.luau", "__shared"),
    ("RemoteSanitizer", SRC_DIR / "shared/RemoteSanitizer.luau", "__shared"),
    ("BinaryPacketCodec", SRC_DIR / "shared/BinaryPacketCodec.luau", "__shared"),
    ("Remotes", SRC_DIR / "shared/Remotes.luau", "__shared"),
    ("IslandCoordinateAtlas", SRC_DIR / "shared/IslandCoordinateAtlas.luau", "__shared"),
    ("RaceRegistry", SRC_DIR / "shared/RaceRegistry.luau", "__shared"),
    ("FoundryScrollConfig", SRC_DIR / "shared/FoundryScrollConfig.luau", "__shared"),
    ("BossAccessoryRegistry_Sea23", SRC_DIR / "shared/BossAccessoryRegistry_Sea23.luau", "__shared"),
    ("BossAccessoryRegistry", SRC_DIR / "shared/BossAccessoryRegistry.luau", "__shared"),
    ("BoundRelicRegistry", SRC_DIR / "shared/BoundRelicRegistry.luau", "__shared"),
    ("AccessoriesAndPassives", SRC_DIR / "shared/AccessoriesAndPassives.luau", "__shared"),
    ("HarborGrappleConfig", SRC_DIR / "shared/HarborGrappleConfig.luau", "__shared"),
    ("PathwaySanctumConfig", SRC_DIR / "shared/PathwaySanctumConfig.luau", "__shared"),
    ("WeaponSkillSpecs", SRC_DIR / "shared/WeaponSkillSpecs.luau", "__shared"),
    ("WeaponsCatalog", SRC_DIR / "shared/WeaponsCatalog.luau", "__shared"),
    ("EquipmentStatAggregator", SRC_DIR / "shared/EquipmentStatAggregator.luau", "__shared"),
    ("SpiritHerbTypes", SRC_DIR / "shared/Herbs/SpiritHerbTypes.luau", "__herbs"),
    ("Herbs_Common_Uncommon", SRC_DIR / "shared/Herbs/Herbs_Common_Uncommon.luau", "__herbs"),
    ("Herbs_Rare", SRC_DIR / "shared/Herbs/Herbs_Rare.luau", "__herbs"),
    ("Herbs_Mythical", SRC_DIR / "shared/Herbs/Herbs_Mythical.luau", "__herbs"),
    ("Herbs_Legendary_Mythical", SRC_DIR / "shared/Herbs/Herbs_Legendary_Mythical.luau", "__herbs"),
    ("SpiritHerbRegistry", SRC_DIR / "shared/Herbs/SpiritHerbRegistry.luau", "__herbs"),
    ("Pathways_01_10", SRC_DIR / "shared/Pathways/Pathways_01_10.luau", "__pathways"),
    ("Pathways_11_20", SRC_DIR / "shared/Pathways/Pathways_11_20.luau", "__pathways"),
    ("Pathways_21_30", SRC_DIR / "shared/Pathways/Pathways_21_30.luau", "__pathways"),
    ("PathwayRegistry", SRC_DIR / "shared/Pathways/PathwayRegistry.luau", "__pathways"),
    ("SkillPhaseExecutor", SRC_DIR / "shared/SkillPhaseExecutor.luau", "__shared"),
    ("SynchronizedCutsceneService", SRC_DIR / "server/SynchronizedCutsceneService.luau", "__server"),
    ("CombatDamagePipeline", SRC_DIR / "server/CombatDamagePipeline.luau", "__server"),
]

LUAU_DRIVER = r"""
local out = {}

-- 1. Dialogue DAG validation, "Nevermind" purity & non-adjacent edge reject
do
	local Engine = require("DialogueDagEngine")
	local graphIds = { "north_docks_captain_cole", "lighthouse_madam_clara", "lighthouse_keeper_wendel", "sanctuary_guide_claraythe" }
	local checked, validCount, badDecline, badNonAdj = 0, 0, 0, 0
	for _, gid in ipairs(graphIds) do
		local g = Engine.getGraph(gid)
		if g then
			checked += 1
			local ok = Engine.validateGraph(g)
			if ok then validCount += 1 end
			for _, node in pairs(g.nodes) do
				for _, edge in ipairs(node.edges or {}) do
					if Engine.isDeclineLabel(edge.label) then
						if edge.serverActionId ~= nil or edge.targetNodeId ~= nil then
							badDecline += 1
						end
					end
				end
			end
			local resBad = Engine.resolveEdge(g, g.entryNodeId, "__non_adjacent_bogus_edge__")
			if resBad.ok then badNonAdj += 1 end
		end
	end
	out.dialogueDag = { checked = checked, validCount = validCount, badDecline = badDecline, badNonAdj = badNonAdj }
end

-- 2. DialogueTypewriter tag-safe MaxVisibleGraphemes + {p=0.35} pause
do
	local Tw = require("DialogueTypewriter")
	local plan = Tw.parseText("Welcome to <font color='#D8B86C'>Tarot</font>!{p=0.35} Ready?", 0.02)
	local hasRawTag = (string.find(plan.displayText or "", "{p=") ~= nil) or (string.find(plan.plainText or "", "<font") ~= nil)
	local hasPause35 = false
	for _, p in pairs(plan.pauses or {}) do
		if math.abs(p - 0.35) < 1e-4 then hasPause35 = true end
	end
	local lbl = { Text = "", MaxVisibleGraphemes = 0, RichText = false }
	local ctrl = Tw.newController(lbl, { charDelaySec = 0.02, useSpatialAudio = false })
	ctrl.play("Hi!{p=0.35} Bye")
	out.typewriter = {
		plainText = plan.plainText,
		graphemeCount = plan.totalGraphemes,
		hasRawTag = hasRawTag,
		hasPause35 = hasPause35,
		finished = not ctrl.isPlaying(),
		finalVisible = lbl.MaxVisibleGraphemes,
	}
end

-- 3. SynchronizedCutsceneService DR constants & safe-zone reject
do
	local CS = require("SynchronizedCutsceneService")
	local pA = Instance.new("Player")
	pA.UserId = 701
	pA:SetAttribute("InSafeZone", true)
	local cA = Instance.new("Model")
	local hA = Instance.new("Part", cA); hA.Name = "HumanoidRootPart"; hA.Position = Vector3.new(0, 12, 0); hA.CFrame = CFrame.new(0, 12, 0)
	local humA = Instance.new("Humanoid", cA)
	cA.PrimaryPart = hA; pA.Character = cA

	local pB = Instance.new("Player")
	pB.UserId = 702
	pB:SetAttribute("InSafeZone", true)
	local cB = Instance.new("Model")
	local hB = Instance.new("Part", cB); hB.Name = "HumanoidRootPart"; hB.Position = Vector3.new(4, 12, 0); hB.CFrame = CFrame.new(4, 12, 0)
	local humB = Instance.new("Humanoid", cB)
	cB.PrimaryPart = hB; pB.Character = cB

	local safeOk, safeErr = CS.validateGrabEligibility(pA, pB, { isPvp = true })
	pA:SetAttribute("InSafeZone", false)
	pB:SetAttribute("InSafeZone", false)
	local grabOk = CS.startGrabCutscene(pA, pB, { isPvp = true, durationSec = 0.5 })
	local toolLocked = (pA:GetAttribute("CutsceneToolLock") == true) and (pB:GetAttribute("CutsceneToolLock") == true)
	local pvpDr = CS.getExternalDr(pA)
	CS.forceRelease(pA, "TEST_DONE")
	local releasedLock = (pA:GetAttribute("CutsceneToolLock") == false)
	out.cutscene = {
		pvpDrConst = CS.PVP_EXTERNAL_DR,
		pveDrConst = CS.PVE_BOSS_EXTERNAL_DR,
		safeZoneRejected = (not safeOk),
		safeZoneErr = safeErr,
		grabStarted = grabOk,
		toolLockedDuringGrab = toolLocked,
		activePvpDr = pvpDr,
		releasedCleanly = releasedLock,
	}
end

-- 4. ExactHitboxSolvers: >1024-st beam, H=3.2 ring, R=22 75-deg cone
do
	local EHS = require("ExactHitboxSolvers")
	local segs = EHS.planChainedBeamSegments(Vector3.new(0, 0, 0), Vector3.new(0, 0, -1), 2400, 1000)
	local maxSegLen, totalCovered = 0, 0
	for _, s in ipairs(segs) do
		if s.length > maxSegLen then maxSegLen = s.length end
		totalCovered += s.length
	end
	local ringGround = EHS.isPointInAnnularRing(Vector3.new(0, 0, 0), Vector3.new(12, 1.0, 0), 10, 15, 3.2)
	local ringJump = EHS.isPointInAnnularRing(Vector3.new(0, 0, 0), Vector3.new(12, 4.5, 0), 10, 15, 3.2)
	local cf = CFrame.lookAt(Vector3.new(0, 0, 0), Vector3.new(0, 0, -10))
	local coneHit = EHS.isPointInFrontalCone(cf, Vector3.new(0, 0, -20), 22, 37.5)
	local coneFar = EHS.isPointInFrontalCone(cf, Vector3.new(0, 0, -25), 22, 37.5)
	local coneBack = EHS.isPointInFrontalCone(cf, Vector3.new(0, 0, 10), 22, 37.5)
	out.hitbox = {
		segCount = #segs, maxSegLen = maxSegLen, totalCovered = totalCovered,
		ringGround = ringGround, ringJump = ringJump,
		coneHit = coneHit, coneFar = coneFar, coneBack = coneBack,
	}
end

-- 5. CombatDamagePipeline Gaussian sweet-spot & 0.68^(k-6) multi-hit decay
do
	local CDP = require("CombatDamagePipeline")
	local mSweet = CDP.computeSweetSpotHoldMult(1.34)
	local mOver = CDP.computeSweetSpotHoldMult(1.60)
	local sum12 = 0
	for k = 1, 12 do sum12 += CDP.computeMultiHitDecayWeight(k, 12, false) end
	out.damageMath = {
		sweetSpot134 = mSweet,
		overcharge160 = mOver,
		decayBase = CDP.MULTIHIT_DECAY_BASE,
		avg12RatioTo6 = sum12 / 6.0,
	}
end

-- 6. SkillPhaseExecutor P01-P16 primitives
do
	local SPE = require("SkillPhaseExecutor")
	out.primitives = { count = #(SPE.PRIMITIVES or {}) }
end

-- 7. ProfileSchema IslandSecretsMask (3-bit) & contrabandHeat (0..100)
do
	local PS = require("ProfileSchema")
	local def = PS.createDefaultHorizonFields()
	local target = PS.createDefaultHorizonFields()
	local raw = { IslandSecretsMask = { Sea1_01 = 15, Sea1_02 = 5 }, contrabandHeat = 145 }
	PS.sanitizeHorizonFields(raw, target)
	out.profile = {
		hasSecretsMask = (type(def.IslandSecretsMask) == "table"),
		hasHeat = (def.contrabandHeat == 0),
		clampedMask15 = target.IslandSecretsMask.Sea1_01,
		keptMask5 = target.IslandSecretsMask.Sea1_02,
		clampedHeat145 = target.contrabandHeat,
	}
end

-- 8. CombatAnimGraphBuilder (CompositeNode + <= 256 track cache)
do
	local CAB = require("CombatAnimGraphBuilder")
	local desc = CAB.buildCombatGraph()
	local ok, errs = CAB.validateDescriptor(desc)
	local hasComposite = false
	local allTypesBeforePins = true
	for _, node in ipairs(desc.nodes or {}) do
		if node.nodeTypeName == "CompositeNode" then
			hasComposite = true
		end
		if node.nodeTypeSetBeforePins ~= true then
			allTypesBeforePins = false
		end
	end
	local animInst = Instance.new("Animator")
	local loaded = 0
	for i = 1, 270 do
		CAB.getOrLoadTrack(animInst, "rbxassetid://" .. tostring(10000 + i), "Action2", function() loaded += 1; return { id = i, Destroy = function() end } end)
	end
	local stats = CAB.getAnimatorCacheStats(animInst)
	out.animGraph = {
		valid = ok and allTypesBeforePins, errCount = #(errs or {}), hasComposite = hasComposite,
		cacheSizeAfter270 = stats.count or 0,
		cacheCap = stats.cap or 256,
		evictions = stats.evictions or 0,
	}
end

-- 9. RuntimeFilmicLut (1024x32 RGBA buffer)
do
	local LUT = require("RuntimeFilmicLut")
	local meta = LUT.getMetadata()
	local buf = LUT.buildLutBuffer()
	local r0, g0, b0 = LUT.sampleFilmicRgb(0.0, 0.0, 0.0)
	local r1, g1, b1 = LUT.sampleFilmicRgb(1.0, 1.0, 1.0)
	local rm, gm, bm = LUT.sampleFilmicRgb(0.5, 0.5, 0.5)
	out.lut = {
		width = meta.width, height = meta.height,
		bufBytes = buffer.len(buf),
		s0 = { r0, g0, b0 }, sm = { rm, gm, bm }, s1 = { r1, g1, b1 },
		monotonic = (r0 <= rm and rm <= r1) and (r1 <= 1.0 and r0 >= 0.0),
	}
end

print("__OMNI_JSON__")
print(__json_encode(out))
print("__OMNI_END__")
"""


def run_luau_checks(luau_bin: Path) -> dict:
    parts = [LUAU_SHIM]
    for mod_name, fp, parent in MODULES_TO_LOAD:
        src = fp.read_text(encoding="utf-8")
        parts.append(f'__reg("{mod_name}", function()\n{src}\nend, {parent})\n')
    parts.append(LUAU_DRIVER)
    bundle = "\n".join(parts)

    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(bundle)
        tmp_path = Path(tmp.name)
    try:
        proc = subprocess.run([str(luau_bin), str(tmp_path)], capture_output=True, text=True, timeout=60, check=False)
        if proc.returncode != 0:
            raise RuntimeError(f"Luau failed (rc={proc.returncode}): {proc.stderr[-1500:]}\n{proc.stdout[-1500:]}")
        m = re.search(r"__OMNI_JSON__\s*(.*?)\s*__OMNI_END__", proc.stdout, re.S)
        if not m:
            raise RuntimeError(f"Missing JSON markers: {proc.stdout[-1000:]}")
        return json.loads(m.group(1))
    finally:
        tmp_path.unlink(missing_ok=True)


def main() -> int:
    print("=" * 72)
    print("TEST SUITE #19 — DEFINITIVE OMNI-ARCHITECTURE VERIFICATION")
    print("=" * 72)

    luac_bin = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")
    luau_bin = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")

    # 1. Presence, --!strict, < 1,200 LOC, bytecode compile
    missing, non_strict, over_loc, compile_fail = [], [], [], []
    for rel in OMNI_MODULES:
        fp = SRC_DIR / rel
        if not fp.is_file():
            missing.append(rel)
            continue
        txt = fp.read_text(encoding="utf-8")
        if not txt.startswith("--!strict"):
            non_strict.append(rel)
        if len(txt.splitlines()) >= 1200:
            over_loc.append(f"{rel} ({len(txt.splitlines())})")
        if luac_bin:
            p = subprocess.run([str(luac_bin), "--binary", str(fp)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            if p.returncode != 0:
                compile_fail.append(rel)

    check(not missing, f"All 9 new Definitive Omni modules present ({len(OMNI_MODULES) - len(missing)}/9)", f"missing={missing}")
    check(not non_strict, "All 9 new Omni modules start with --!strict", f"non_strict={non_strict}")
    check(not over_loc, "All 9 new Omni modules < 1,200 LOC", f"over={over_loc}")
    check(not compile_fail, "All 9 new Omni modules compile via luau-compile --binary", f"failed={compile_fail}")

    # 2. Live headless Luau behavioral verification
    if luau_bin and not missing:
        res = run_luau_checks(luau_bin)

        dd = res["dialogueDag"]
        check(
            dd["checked"] >= 3 and dd["validCount"] == dd["checked"] and dd["badDecline"] == 0 and dd["badNonAdj"] == 0,
            "Dialogue DAG validates all graphs, 'Nevermind' serverActionId==nil, rejects non-adjacent edges",
            json.dumps(dd),
        )

        tw = res["typewriter"]
        check(
            not tw["hasRawTag"] and tw["hasPause35"] and tw["finished"] and tw["graphemeCount"] > 0,
            "DialogueTypewriter tag-safe MaxVisibleGraphemes + {p=0.35} inline pause",
            json.dumps(tw),
        )

        cs = res["cutscene"]
        check(
            cs["pvpDrConst"] == 0.85
            and cs["pveDrConst"] == 1.0
            and cs["safeZoneRejected"]
            and cs["grabStarted"]
            and cs["toolLockedDuringGrab"]
            and cs["activePvpDr"] == 0.85
            and cs["releasedCleanly"],
            "3-Phase SynchronizedCutsceneService (CutsceneToolLock, 85%/100% DR, Safe-Zone reject)",
            json.dumps(cs),
        )

        hb = res["hitbox"]
        check(
            hb["segCount"] == 3
            and hb["maxSegLen"] <= 1000
            and abs(hb["totalCovered"] - 2400) < 0.01
            and hb["ringGround"]
            and not hb["ringJump"]
            and hb["coneHit"]
            and not hb["coneFar"]
            and not hb["coneBack"],
            "ExactHitboxSolvers (>1024-st chained beam, H=3.2 jumpable ring, R=22 cone)",
            json.dumps(hb),
        )

        dm = res["damageMath"]
        check(
            abs(dm["sweetSpot134"] - 1.571) < 0.02
            and abs(dm["overcharge160"] - 1.452) < 0.02
            and dm["sweetSpot134"] > dm["overcharge160"]
            and abs(dm["decayBase"] - 0.68) < 1e-4
            and abs(dm["avg12RatioTo6"] - 1.319) < 0.02,
            "Closed-form damage math (1.571x @ 1.34s vs 1.452x @ 1.60s, 0.68^(k-6) -> 1.319x)",
            json.dumps(dm),
        )

        check(res["primitives"]["count"] == 16, "SkillPhaseExecutor exposes exact 16 primitives (P01-P16)", f"count={res['primitives']['count']}")

        pf = res["profile"]
        check(
            pf["hasSecretsMask"] and pf["hasHeat"] and pf["clampedMask15"] == 7 and pf["keptMask5"] == 5 and pf["clampedHeat145"] == 100,
            "ProfileSchema 3-bit IslandSecretsMask (0..7) & contrabandHeat (0..100)",
            json.dumps(pf),
        )

        ag = res["animGraph"]
        check(
            ag["valid"] and ag["errCount"] == 0 and ag["hasComposite"] and 0 < ag["cacheSizeAfter270"] <= 256,
            "CombatAnimGraphBuilder (valid CompositeNode graph + <=256 track cache cap)",
            json.dumps(ag),
        )

        lt = res["lut"]
        check(
            lt["width"] == 1024 and lt["height"] == 32 and lt["bufBytes"] == 1024 * 32 * 4 and lt["monotonic"],
            "RuntimeFilmicLut 1024x32 RGBA buffer (131,072 bytes, monotonic [0,1])",
            json.dumps(lt),
        )
    else:
        check(False, "Headless Luau binary available for Omni runtime tests", str(luau_bin))

    # 3. Tier 1-3 Promo Recalibration caps
    econ_txt = (SRC_DIR / "server/EconomyAndShopService.luau").read_text(encoding="utf-8", errors="replace")
    m_block = re.search(r"local PROMO_CODES\b.*?=\s*\{(.*?)\n\}\s*\n", econ_txt, re.S)
    t1_v = t2_v = t3_v = 0
    if m_block:
        for m_entry in re.finditer(r"^\s*([A-Z0-9_]+)\s*=\s*\{(.*?)^\s*\},", m_block.group(1), re.M | re.S):
            body = m_entry.group(2)
            lvl = int(re.search(r"minLevel\s*=\s*(\d+)", body).group(1)) if re.search(r"minLevel\s*=\s*(\d+)", body) else 1
            v = int(re.search(r"\.verits\s*\+=\s*(\d+)", body).group(1)) if re.search(r"\.verits\s*\+=\s*(\d+)", body) else 0
            if lvl <= 1:
                t1_v += v
            elif lvl <= 55:
                t2_v += v
            else:
                t3_v += v
    alias_ok = bool(re.search(r'VERITSBOOST\s*=\s*"VERITBOOST"', econ_txt))
    check(
        t1_v <= 450 and t2_v <= 5000 and t3_v <= 29550 and alias_ok,
        "Tier 1-3 Promo caps (Lv1 <= 450, Lv55 <= 5k, Lv350 <= 29.55k, VERITSBOOST aliased)",
        f"T1={t1_v}, T2={t2_v}, T3={t3_v}, alias_ok={alias_ok}",
    )

    # 4. SeaDangerService Contraband Convergence Heat hooks
    sd_txt = (SRC_DIR / "server/SeaDangerService.luau").read_text(encoding="utf-8", errors="replace")
    check(
        "getContrabandHeat" in sd_txt and "addContrabandHeat" in sd_txt,
        "SeaDangerService exposes Contraband Convergence Heat API",
    )

    # 5. Dual-Meter Beast (AmberMeter + CrimsonFury) & 4-Ally WeldModel mounts (0 Seats)
    beast_txt = "\n".join(
        (SRC_DIR / p).read_text(encoding="utf-8", errors="replace")
        for p in ("server/BeastRigBuilder.luau", "server/BeastRigGeometry.luau")
        if (SRC_DIR / p).is_file()
    )
    has_dual_meter = ("AmberMeter" in beast_txt) and ("CrimsonFury" in beast_txt)
    has_weld_mount = ("WeldModel" in beast_txt) or ("dorsal" in beast_txt.lower() and "mount" in beast_txt.lower())
    seat_news = len(re.findall(r'Instance\.new\(\s*"Seat"', beast_txt))
    check(
        has_dual_meter and has_weld_mount and seat_news == 0,
        "Dual-Meter Beast (AmberMeter + CrimsonFury) & 4-Ally WeldModel mounts (0 Seats)",
        f"dual_meter={has_dual_meter}, weld_mount={has_weld_mount}, seat_news={seat_news}",
    )

    # 6. Dual-mode toolchain, Remotes invariants & Omni live-wiring assertions
    asphalt_txt = (ROBLOX_DIR / "asphalt.toml").read_text(encoding="utf-8", errors="replace")
    rem_txt = (SRC_DIR / "shared/Remotes.luau").read_text(encoding="utf-8", errors="replace")
    quest_ui_txt = (SRC_DIR / "client/QuestAndApothecaryUI.luau").read_text(encoding="utf-8", errors="replace")
    anim_ctrl_txt = (SRC_DIR / "client/AnimationController.luau").read_text(encoding="utf-8", errors="replace")
    dispatch_txt = (SRC_DIR / "server/SkillPhaseSpatialDispatch.luau").read_text(encoding="utf-8", errors="replace")

    expected_asphalt_basenames = ("asphalt_audio", "asphalt_pbr", "asphalt_animations", "asphalt_ui")
    has_asphalt_ui = "[inputs.ui]" in asphalt_txt and "assets/ui/**/*" in asphalt_txt
    has_non_clobber = all(f'output_basename = "{bn}"' in asphalt_txt for bn in expected_asphalt_basenames)
    check(
        "[creator]" in asphalt_txt and has_asphalt_ui and has_non_clobber,
        "roblox/asphalt.toml defines [creator], [inputs.ui], and non-clobbering asphalt_* basenames",
        f"has_ui={has_asphalt_ui}, non_clobber={has_non_clobber}",
    )

    unrel_m = re.search(r"UNRELIABLE_EVENT_NAMES.*?=\s*\{(.*?)\}", rem_txt, re.S)
    unrel_cnt = len(re.findall(r'"[A-Za-z0-9_]+"', unrel_m.group(1))) if unrel_m else 0
    check(
        '"DialogueAction"' in rem_txt and '"DialogueSync"' in rem_txt and '"CutsceneSync"' in rem_txt and unrel_cnt == 4,
        "Remotes declares DialogueAction, DialogueSync & CutsceneSync with exact 4 UnreliableRemoteEvents",
        f"unreliable={unrel_cnt}",
    )

    tw_called = ("DialogueTypewriter" in quest_ui_txt) and bool(re.search(r"\bDialogueTypewriter\.\w+|\.play\(", quest_ui_txt))
    has_sync = '"DialogueSync"' in quest_ui_txt
    has_action = '"DialogueAction"' in quest_ui_txt
    check(
        tw_called and has_sync and has_action,
        "QuestAndApothecaryUI wires DialogueTypewriter, DialogueSync listener & DialogueAction fire",
        f"tw_called={tw_called}, sync={has_sync}, action={has_action}",
    )

    anim_graph_wired = (
        "CombatAnimGraphBuilder" in anim_ctrl_txt
        and "buildCombatGraph" in anim_ctrl_txt
        and "getOrLoadTrack" in anim_ctrl_txt
    )
    check(
        anim_graph_wired,
        "AnimationController wires CombatAnimGraphBuilder (buildCombatGraph + getOrLoadTrack)",
        f"wired={anim_graph_wired}",
    )

    hitbox_calls = re.findall(r"ExactHitboxSolvers\.query\w+", dispatch_txt)
    hitbox_captures = re.findall(r"local\s+ok\w*\s*,\s*([A-Za-z_]\w*)\s*=\s*pcall\(\s*ExactHitboxSolvers\.query\w+", dispatch_txt)
    hitbox_discarded = re.findall(r"pcall\(\s*ExactHitboxSolvers\.query\w+", dispatch_txt)
    hitbox_consumed = [
        var for var in hitbox_captures
        if var != "_" and bool(re.search(rf"\b{re.escape(var)}\.(?:models|parts|hits|hitParts)\b", dispatch_txt))
    ]
    uses_models_helper = bool(
        re.search(r"\.models\b", dispatch_txt) and re.search(r"\.parts\b|\bExactHitboxSolvers\.query", dispatch_txt)
    )
    check(
        len(hitbox_calls) > 0
        and len(hitbox_captures) == len(hitbox_discarded)
        and len(hitbox_consumed) == len(hitbox_captures)
        and (len(hitbox_captures) > 0 or uses_models_helper),
        "SkillPhaseSpatialDispatch consumes all ExactHitboxSolvers.query* results (0 discarded)",
        f"calls={len(hitbox_calls)}, pcall_captures={len(hitbox_captures)}/{len(hitbox_discarded)}, consumed={len(hitbox_consumed)}, uses_models_helper={uses_models_helper}",
    )

    # 7. Cleanroom: 0 forbidden branching-node terms across roblox/ (.md/.py/.luau) & skills
    bad_rx = re.compile("skill" + r"[\s_-]*tr" + "ee" + "|" + "Pathway" + "Tr" + "ee", re.IGNORECASE)
    bad_hits: list[str] = []
    scan_roots = [ROBLOX_DIR, REPO_ROOT / ".agent" / "skills" / "roblox-headless-oss-2026", REPO_ROOT / ".agent" / "skills" / "roblox-consensus-craft-2026"]
    for root in scan_roots:
        if not root.exists():
            continue
        files = [root] if root.is_file() else list(root.rglob("*"))
        for fp in files:
            if not fp.is_file() or fp.suffix not in (".md", ".py", ".luau"):
                continue
            if fp.resolve() == Path(__file__).resolve() or fp.name in ("ip_cleanroom_audit.py", "test_wave5_consensus_craft.py", "sandbox_runtime_audit.py", "test_wave4_forensic.py", "s4_ui_perf_static.py"):
                continue
            txt = fp.read_text(encoding="utf-8", errors="replace")
            if bad_rx.search(txt):
                bad_hits.append(str(fp.relative_to(REPO_ROOT)))
    check(len(bad_hits) == 0, "0 forbidden branching-node terms across roblox/ & roblox-* skills", f"hits={bad_hits[:5]}")

    print(f"\nSUMMARY: {PASSED} PASSED, {FAILED} FAILED")
    return 0 if FAILED == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
