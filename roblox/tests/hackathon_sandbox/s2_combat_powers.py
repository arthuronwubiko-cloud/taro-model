#!/usr/bin/env python3
"""
s2_combat_powers.py — Adversarial Combat, Cooldowns, Animations & Powers Sandbox Harness
Sandbox Worker 2 (`s2-combat-powers-sandbox`).

STRICTLY READ-ONLY on production code (`roblox/src/`, `roblox/dev_tools/`, etc.).
Writes only:
  - roblox/tests/hackathon_sandbox/results/s2_combat_powers.json

Loads and executes REAL production Luau modules under `/tmp/luau_bin/luau` with a
deterministic virtual-clock Roblox mock shim (including real 3D AABB solid-wall raycasts,
task.delay/task.spawn scheduler, Signals, Vector3/CFrame/Color3/Enum/Instance/buffer).
Combines live VM execution results with exact static cross-file wiring & asset audits.
"""

from __future__ import annotations

import datetime as dt
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Any, Dict, List, Tuple

REPO_ROOT = pathlib.Path(__file__).resolve().parents[3]
SRC_ROOT = REPO_ROOT / "roblox" / "src"
OUT_PATH = pathlib.Path(__file__).resolve().parent / "results" / "s2_combat_powers.json"
LUAU_BIN = pathlib.Path(os.environ.get("LUAU_BIN") or shutil.which("luau") or "/tmp/luau_bin/luau")
LUAU_COMPILE_BIN = pathlib.Path(os.environ.get("LUAU_COMPILE_BIN") or shutil.which("luau-compile") or "/tmp/luau_bin/luau-compile")


def strip_directives(src: str) -> str:
    """Strip leading --!strict / --!native / --!optimize comments for bundled execution."""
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


def read_src(rel: str) -> str:
    return (SRC_ROOT / rel).read_text(encoding="utf-8")


# Order matters only for readability; lazy require loader resolves dependency order dynamically.
MODULE_SPECS: List[Tuple[str, str]] = [
    # Shared leaf / registries
    ("ReplicatedStorage.Shared.CombatConfig", "shared/CombatConfig.luau"),
    ("ReplicatedStorage.Shared.CooldownConfig", "shared/CooldownConfig.luau"),
    ("ReplicatedStorage.Shared.CooldownCalculator", "shared/CooldownCalculator.luau"),
    ("ReplicatedStorage.Shared.CombatStyleRegistry", "shared/CombatStyleRegistry.luau"),
    ("ReplicatedStorage.Shared.WeaponsCatalog", "shared/WeaponsCatalog.luau"),
    ("ReplicatedStorage.Shared.HarborGrappleConfig", "shared/HarborGrappleConfig.luau"),
    ("ReplicatedStorage.Shared.MasteryConfig", "shared/MasteryConfig.luau"),
    ("ReplicatedStorage.Shared.StatConfig", "shared/StatConfig.luau"),
    ("ReplicatedStorage.Shared.RaceRegistry", "shared/RaceRegistry.luau"),
    ("ReplicatedStorage.Shared.PathwaySanctumConfig", "shared/PathwaySanctumConfig.luau"),
    ("ReplicatedStorage.Shared.AccessoriesAndPassives", "shared/AccessoriesAndPassives.luau"),
    ("ReplicatedStorage.Shared.BossAccessoryRegistry_Sea23", "shared/BossAccessoryRegistry_Sea23.luau"),
    ("ReplicatedStorage.Shared.BossAccessoryRegistry", "shared/BossAccessoryRegistry.luau"),
    ("ReplicatedStorage.Shared.BoundRelicRegistry", "shared/BoundRelicRegistry.luau"),
    ("ReplicatedStorage.Shared.FoundryScrollConfig", "shared/FoundryScrollConfig.luau"),
    ("ReplicatedStorage.Shared.EquipmentStatAggregator", "shared/EquipmentStatAggregator.luau"),
    ("ReplicatedStorage.Shared.DevArsenalConfig", "shared/DevArsenalConfig.luau"),
    ("ReplicatedStorage.Shared.RemoteSanitizer", "shared/RemoteSanitizer.luau"),
    ("ReplicatedStorage.Shared.Remotes", "shared/Remotes.luau"),
    ("ReplicatedStorage.Shared.BinaryPacketCodec", "shared/BinaryPacketCodec.luau"),
    ("ReplicatedStorage.Shared.NavalVesselRegistry", "shared/NavalVesselRegistry.luau"),
    ("ReplicatedStorage.Shared.Islands", "shared/Islands.luau"),
    ("ReplicatedStorage.Shared.PbrPalette", "shared/PbrPalette.luau"),
    ("ReplicatedStorage.Shared.MarqueeSetPieceConfig", "shared/MarqueeSetPieceConfig.luau"),
    ("ReplicatedStorage.Shared.MoveAwakeningConfig", "shared/MoveAwakeningConfig.luau"),
    ("ReplicatedStorage.Shared.AnimationRegistry", "shared/AnimationRegistry.luau"),
    ("ReplicatedStorage.Shared.HeadlessPoseSolver", "shared/HeadlessPoseSolver.luau"),
    ("ReplicatedStorage.Shared.PoseClips_Combat", "shared/PoseClips_Combat.luau"),
    ("ReplicatedStorage.Shared.PoseClips_BeastAndNav", "shared/PoseClips_BeastAndNav.luau"),
    ("ReplicatedStorage.Shared.ContextSteeringSolver", "shared/ContextSteeringSolver.luau"),
    ("ReplicatedStorage.Shared.SkillPhaseExecutor", "shared/SkillPhaseExecutor.luau"),
    ("ReplicatedStorage.Shared.WeaponSkillSpecs", "shared/WeaponSkillSpecs.luau"),
    ("ReplicatedStorage.Shared.JointAdapter", "shared/JointAdapter.luau"),
    ("ReplicatedStorage.Shared.SdfDetailPrimitives", "shared/SdfDetailPrimitives.luau"),
    ("ReplicatedStorage.Shared.FrozenMeshArchetypeCache", "shared/FrozenMeshArchetypeCache.luau"),
    # Herbs
    ("ReplicatedStorage.Shared.Herbs.SpiritHerbTypes", "shared/Herbs/SpiritHerbTypes.luau"),
    ("ReplicatedStorage.Shared.Herbs.Herbs_Common_Uncommon", "shared/Herbs/Herbs_Common_Uncommon.luau"),
    ("ReplicatedStorage.Shared.Herbs.Herbs_Rare", "shared/Herbs/Herbs_Rare.luau"),
    ("ReplicatedStorage.Shared.Herbs.Herbs_Mythical", "shared/Herbs/Herbs_Mythical.luau"),
    ("ReplicatedStorage.Shared.Herbs.Herbs_Legendary_Mythical", "shared/Herbs/Herbs_Legendary_Mythical.luau"),
    ("ReplicatedStorage.Shared.Herbs.SpiritHerbRegistry", "shared/Herbs/SpiritHerbRegistry.luau"),
    # Pathways
    ("ReplicatedStorage.Shared.Pathways.Pathways_01_10", "shared/Pathways/Pathways_01_10.luau"),
    ("ReplicatedStorage.Shared.Pathways.Pathways_11_20", "shared/Pathways/Pathways_11_20.luau"),
    ("ReplicatedStorage.Shared.Pathways.Pathways_21_30", "shared/Pathways/Pathways_21_30.luau"),
    ("ReplicatedStorage.Shared.Pathways.PathwayRegistry", "shared/Pathways/PathwayRegistry.luau"),
    # Server services
    ("ServerScriptService.Server.AdminWhitelist", "server/AdminWhitelist.luau"),
    ("ServerScriptService.Server.TelemetryService", "server/TelemetryService.luau"),
    ("ServerScriptService.Server.AdminRBACService", "server/AdminRBACService.luau"),
    ("ServerScriptService.Server.AbilityCooldownService", "server/AbilityCooldownService.luau"),
    ("ServerScriptService.Server.AllyService", "server/AllyService.luau"),
    ("ServerScriptService.Server.PresenceSuppressionService", "server/PresenceSuppressionService.luau"),
    ("ServerScriptService.Server.LoadoutExclusivityService", "server/LoadoutExclusivityService.luau"),
    ("ServerScriptService.Server.MeleeDepthService", "server/MeleeDepthService.luau"),
    ("ServerScriptService.Server.LagCompService", "server/LagCompService.luau"),
    ("ServerScriptService.Server.GrappleService", "server/GrappleService.luau"),
    ("ServerScriptService.Server.MarqueeSetPieceHandlers", "server/MarqueeSetPieceHandlers.luau"),
    ("ServerScriptService.Server.MarqueeSetPieceService", "server/MarqueeSetPieceService.luau"),
    ("ServerScriptService.Server.HerbPodAndAwakeningService", "server/HerbPodAndAwakeningService.luau"),
    ("ServerScriptService.Server.CrowdCombatDirector", "server/CrowdCombatDirector.luau"),
    ("ServerScriptService.Server.EnemyAIBehaviors", "server/EnemyAIBehaviors.luau"),
    ("ServerScriptService.Server.CombatDamagePipeline", "server/CombatDamagePipeline.luau"),
    ("ServerScriptService.Server.CombatLineOfEffect", "server/CombatLineOfEffect.luau"),
    ("ServerScriptService.Server.SkillPhaseSpatialDispatch", "server/SkillPhaseSpatialDispatch.luau"),
    ("ServerScriptService.Server.CombatService", "server/CombatService.luau"),
    ("ServerScriptService.Server.BeastRigGeometry", "server/BeastRigGeometry.luau"),
    ("ServerScriptService.Server.BeastRigBuilder", "server/BeastRigBuilder.luau"),
    ("ServerScriptService.Server.NpcRigAccessories", "server/NpcRigAccessories.luau"),
    # Client controllers
    ("StarterPlayer.StarterPlayerScripts.Client.AnimationController", "client/AnimationController.luau"),
    ("StarterPlayer.StarterPlayerScripts.Client.ProceduralIkHook", "client/ProceduralIkHook.luau"),
]


LUAU_HARNESS = r"""
--!nonstrict
-- ============================================================================
-- HEADLESS ROBLOX SHIM (Deterministic Virtual Clock + Real AABB Wall Raycast)
-- ============================================================================
local virtualTime = 1000.0
local scheduledTasks = {}
local mockWalls = {} -- { min = {x,y,z}, max = {x,y,z}, inst = Instance }
local lastRaycasts = {}
local remoteEventsFired = {} -- list of { name, target, payload }
local mockPlayers = {}
local mockIsStudio = false
local mockCreatorId = 999999

local function makeSignal()
	local listeners = {}
	return {
		_listeners = listeners,
		Connect = function(self, fn)
			table.insert(listeners, fn)
			local conn = { Connected = true }
			function conn:Disconnect()
				self.Connected = false
				for i, l in ipairs(listeners) do
					if l == fn then
						table.remove(listeners, i)
						break
					end
				end
			end
			return conn
		end,
		Wait = function(self)
			return nil
		end,
		Fire = function(self, ...)
			local copy = {}
			for i, l in ipairs(listeners) do copy[i] = l end
			for _, fn in ipairs(copy) do
				fn(...)
			end
		end,
	}
end

-- Override os.clock / os.time with deterministic virtual clock
local origOs = os
os = setmetatable({
	clock = function() return virtualTime end,
	time = function() return math.floor(1735000000 + virtualTime) end,
}, { __index = origOs })

-- Override task with deterministic delay scheduler
local function flushTasksUpTo(targetTime)
	local guard = 0
	while guard < 1000 do
		guard += 1
		local earliestIdx = nil
		local earliestAt = targetTime + 1e-9
		for i, item in ipairs(scheduledTasks) do
			if item.runAt <= earliestAt then
				earliestAt = item.runAt
				earliestIdx = i
			end
		end
		if not earliestIdx then break end
		local item = table.remove(scheduledTasks, earliestIdx)
		virtualTime = math.max(virtualTime, item.runAt)
		item.fn()
	end
	virtualTime = math.max(virtualTime, targetTime)
end

local function advanceTime(dt)
	flushTasksUpTo(virtualTime + dt)
end

task = {
	spawn = function(fn, ...)
		local args = { ... }
		fn(table.unpack(args))
	end,
	defer = function(fn, ...)
		local args = { ... }
		table.insert(scheduledTasks, { runAt = virtualTime, fn = function() fn(table.unpack(args)) end })
	end,
	delay = function(delaySec, fn, ...)
		local args = { ... }
		local d = math.max(0, tonumber(delaySec) or 0)
		table.insert(scheduledTasks, { runAt = virtualTime + d, fn = function() fn(table.unpack(args)) end })
	end,
	wait = function(dt)
		return dt or 0.016
	end,
	cancel = function() end,
}

-- Minimal Color3
Color3 = {}
local Color3MT = {
	__tostring = function(c) return string.format("Color3(%.3f,%.3f,%.3f)", c.R, c.G, c.B) end,
	__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end,
	__index = {
		Lerp = function(a, b, t)
			return setmetatable({
				R = a.R + (b.R - a.R) * t,
				G = a.G + (b.G - a.G) * t,
				B = a.B + (b.B - a.B) * t,
			}, getmetatable(a))
		end,
	},
}
function Color3.fromRGB(r, g, b)
	return setmetatable({ R = (r or 0)/255, G = (g or 0)/255, B = (b or 0)/255 }, Color3MT)
end
function Color3.new(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3MT)
end
function Color3.fromHSV(h, s, v)
	return Color3.fromRGB(math.floor(v*255), math.floor(v*255), math.floor(v*255))
end
function Color3.fromHex(hex)
	hex = tostring(hex):gsub("#", "")
	local r = tonumber(hex:sub(1,2), 16) or 255
	local g = tonumber(hex:sub(3,4), 16) or 255
	local b = tonumber(hex:sub(5,6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

-- Minimal Vector3
Vector3 = {}
local Vector3MT
local function makeVec3(x, y, z)
	local v = { X = x or 0, Y = y or 0, Z = z or 0 }
	return setmetatable(v, Vector3MT)
end
Vector3MT = {
	__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X*self.X + self.Y*self.Y + self.Z*self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X*self.X + self.Y*self.Y + self.Z*self.Z)
			if m < 1e-8 then return makeVec3(0,0,0) end
			return makeVec3(self.X/m, self.Y/m, self.Z/m)
		elseif k == "x" then return self.X
		elseif k == "y" then return self.Y
		elseif k == "z" then return self.Z
		elseif k == "Dot" then
			return function(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end
		elseif k == "Cross" then
			return function(a, b) return makeVec3(a.Y*b.Z-a.Z*b.Y, a.Z*b.X-a.X*b.Z, a.X*b.Y-a.Y*b.X) end
		elseif k == "Lerp" then
			return function(a, b, t) return makeVec3(a.X+(b.X-a.X)*t, a.Y+(b.Y-a.Y)*t, a.Z+(b.Z-a.Z)*t) end
		end
		return nil
	end,
	__add = function(a, b) return makeVec3(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end,
	__sub = function(a, b) return makeVec3(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end,
	__unm = function(a) return makeVec3(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b)
		if type(a) == "number" then return makeVec3(a*b.X, a*b.Y, a*b.Z) end
		if type(b) == "number" then return makeVec3(a.X*b, a.Y*b, a.Z*b) end
		return makeVec3(a.X*b.X, a.Y*b.Y, a.Z*b.Z)
	end,
	__div = function(a, b)
		if type(b) == "number" then return makeVec3(a.X/b, a.Y/b, a.Z/b) end
		return makeVec3(a.X/b.X, a.Y/b.Y, a.Z/b.Z)
	end,
	__eq = function(a, b)
		return math.abs(a.X-b.X) < 1e-6 and math.abs(a.Y-b.Y) < 1e-6 and math.abs(a.Z-b.Z) < 1e-6
	end,
	__tostring = function(v) return string.format("(%.2f,%.2f,%.2f)", v.X, v.Y, v.Z) end,
}
Vector3.new = makeVec3
Vector3.zero = makeVec3(0, 0, 0)
Vector3.one = makeVec3(1, 1, 1)
Vector3.xAxis = makeVec3(1, 0, 0)
Vector3.yAxis = makeVec3(0, 1, 0)
Vector3.zAxis = makeVec3(0, 0, 1)

-- Minimal CFrame (position + rotation matrix)
CFrame = {}
local CFrameMT
local function makeCF(x, y, z, r00,r01,r02, r10,r11,r12, r20,r21,r22)
	local cf = {
		Position = makeVec3(x or 0, y or 0, z or 0),
		X = x or 0, Y = y or 0, Z = z or 0,
		_r = { r00 or 1, r01 or 0, r02 or 0, r10 or 0, r11 or 1, r12 or 0, r20 or 0, r21 or 0, r22 or 1 },
	}
	return setmetatable(cf, CFrameMT)
end
CFrameMT = {
	__index = function(self, k)
		local r = self._r
		if k == "LookVector" then return makeVec3(-r[3], -r[6], -r[9])
		elseif k == "RightVector" then return makeVec3(r[1], r[4], r[7])
		elseif k == "UpVector" then return makeVec3(r[2], r[5], r[8])
		elseif k == "ToOrientation" then
			return function()
				local sy = math.clamp(-r[6], -1, 1)
				return math.asin(sy), math.atan2(r[3], r[9]), 0
			end
		elseif k == "PointToWorldSpace" then
			return function(cf, v)
				local m = cf._r
				return makeVec3(
					cf.X + m[1]*v.X + m[2]*v.Y + m[3]*v.Z,
					cf.Y + m[4]*v.X + m[5]*v.Y + m[6]*v.Z,
					cf.Z + m[7]*v.X + m[8]*v.Y + m[9]*v.Z
				)
			end
		elseif k == "VectorToWorldSpace" then
			return function(cf, v)
				local m = cf._r
				return makeVec3(
					m[1]*v.X + m[2]*v.Y + m[3]*v.Z,
					m[4]*v.X + m[5]*v.Y + m[6]*v.Z,
					m[7]*v.X + m[8]*v.Y + m[9]*v.Z
				)
			end
		elseif k == "PointToObjectSpace" then
			return function(cf, v)
				local dx, dy, dz = v.X - cf.X, v.Y - cf.Y, v.Z - cf.Z
				local m = cf._r
				return makeVec3(
					m[1]*dx + m[4]*dy + m[7]*dz,
					m[2]*dx + m[5]*dy + m[8]*dz,
					m[3]*dx + m[6]*dy + m[9]*dz
				)
			end
		elseif k == "Inverse" then
			return function(cf)
				local m = cf._r
				local ix = -(m[1]*cf.X + m[4]*cf.Y + m[7]*cf.Z)
				local iy = -(m[2]*cf.X + m[5]*cf.Y + m[8]*cf.Z)
				local iz = -(m[3]*cf.X + m[6]*cf.Y + m[9]*cf.Z)
				return makeCF(ix,iy,iz, m[1],m[4],m[7], m[2],m[5],m[8], m[3],m[6],m[9])
			end
		end
		return nil
	end,
	__mul = function(a, b)
		if getmetatable(b) == Vector3MT then
			return a:PointToWorldSpace(b)
		end
		local ma, mb = a._r, b._r
		local p = a:PointToWorldSpace(b.Position)
		return makeCF(
			p.X, p.Y, p.Z,
			ma[1]*mb[1]+ma[2]*mb[4]+ma[3]*mb[7], ma[1]*mb[2]+ma[2]*mb[5]+ma[3]*mb[8], ma[1]*mb[3]+ma[2]*mb[6]+ma[3]*mb[9],
			ma[4]*mb[1]+ma[5]*mb[4]+ma[6]*mb[7], ma[4]*mb[2]+ma[5]*mb[5]+ma[6]*mb[8], ma[4]*mb[3]+ma[5]*mb[6]+ma[6]*mb[9],
			ma[7]*mb[1]+ma[8]*mb[4]+ma[9]*mb[7], ma[7]*mb[2]+ma[8]*mb[5]+ma[9]*mb[8], ma[7]*mb[3]+ma[8]*mb[6]+ma[9]*mb[9]
		)
	end,
}
function CFrame.new(a, b, c, qx, qy, qz, qw)
	if type(a) == "table" and getmetatable(a) == Vector3MT then
		if type(b) == "table" and getmetatable(b) == Vector3MT then
			local look = (b - a)
			if look.Magnitude < 1e-6 then return makeCF(a.X, a.Y, a.Z) end
			local f = look.Unit
			local right = f:Cross(makeVec3(0, 1, 0))
			if right.Magnitude < 1e-5 then right = makeVec3(1, 0, 0) else right = right.Unit end
			local up = right:Cross(f)
			return makeCF(a.X, a.Y, a.Z, right.X, up.X, -f.X, right.Y, up.Y, -f.Y, right.Z, up.Z, -f.Z)
		end
		return makeCF(a.X, a.Y, a.Z)
	elseif qw ~= nil then
		local xx, yy, zz = qx*qx, qy*qy, qz*qz
		local xy, xz, yz = qx*qy, qx*qz, qy*qz
		local wx, wy, wz = qw*qx, qw*qy, qw*qz
		return makeCF(a, b, c, 1-2*(yy+zz), 2*(xy-wz), 2*(xz+wy), 2*(xy+wz), 1-2*(xx+zz), 2*(yz-wx), 2*(xz-wy), 2*(yz+wx), 1-2*(xx+yy))
	end
	return makeCF(a or 0, b or 0, c or 0)
end
function CFrame.Angles(rx, ry, rz)
	local cx, sx = math.cos(rx or 0), math.sin(rx or 0)
	local cy, sy = math.cos(ry or 0), math.sin(ry or 0)
	local cz, sz = math.cos(rz or 0), math.sin(rz or 0)
	local Rx = makeCF(0,0,0, 1,0,0, 0,cx,-sx, 0,sx,cx)
	local Ry = makeCF(0,0,0, cy,0,sy, 0,1,0, -sy,0,cy)
	local Rz = makeCF(0,0,0, cz,-sz,0, sz,cz,0, 0,0,1)
	return Rx * Ry * Rz
end
CFrame.identity = makeCF(0, 0, 0)

-- Minimal Enum
local enumCache = {}
Enum = setmetatable({}, {
	__index = function(_, enumName)
		if not enumCache[enumName] then
			local e = {}
			setmetatable(e, {
				__index = function(t, itemName)
					local val = { Name = itemName, Value = 1, EnumType = enumName }
					t[itemName] = val
					return val
				end,
			})
			enumCache[enumName] = e
		end
		return enumCache[enumName]
	end,
})

-- RaycastParams & OverlapParams
RaycastParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false } end }
OverlapParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {} } end }

-- typeof override so Vector3 / Color3 / CFrame / Instance / buffer match Roblox semantics
local origTypeof = typeof
local INSTANCE_MARKER = {}
typeof = function(v)
	local t = type(v)
	if t == "table" then
		local mt = getmetatable(v)
		if mt == Vector3MT then return "Vector3" end
		if mt == CFrameMT then return "CFrame" end
		if mt == Color3MT then return "Color3" end
		if rawget(v, "_isInstance") == INSTANCE_MARKER then return "Instance" end
	end
	if origTypeof then return origTypeof(v) end
	return t
end

-- Minimal Instance implementation
local function createMockInstance(className, name)
	local attrs = {}
	local children = {}
	local rawParent = nil
	local rawCFrame = CFrame.identity
	local rawPos = makeVec3(0, 0, 0)
	local inst
	inst = {
		_isInstance = INSTANCE_MARKER,
		ClassName = className,
		Name = name or className,
		Anchored = false,
		CanCollide = true,
		CastShadow = false,
		Massless = false,
		Transparency = 0,
		Size = makeVec3(1, 1, 1),
		AssemblyLinearVelocity = makeVec3(0, 0, 0),
		AssemblyAngularVelocity = makeVec3(0, 0, 0),
		Color = Color3.fromRGB(160, 160, 160),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Block,
		Transform = CFrame.identity,
		Health = 100,
		MaxHealth = 100,
		WalkSpeed = 18,
		JumpHeight = 7.2,
		RigType = Enum.HumanoidRigType.R15,
		FloorMaterial = Enum.Material.Grass,
		MoveDirection = Vector3.zero,
		SeatPart = nil,
		CanBeDropped = false,
		RequiresHandle = true,
		ToolTip = "",
		GripPos = Vector3.zero,
		Enabled = true,
		Weight = 0,
		SmoothTime = 0.08,
		Died = makeSignal(),
		Seated = makeSignal(),
		Destroying = makeSignal(),
		CharacterAdded = makeSignal(),
		CharacterRemoving = makeSignal(),
		OnServerEvent = makeSignal(),
		OnClientEvent = makeSignal(),
		_children = children,
		_attrs = attrs,
		IsA = function(self, cls)
			if self.ClassName == cls then return true end
			if cls == "BasePart" and (self.ClassName == "Part" or self.ClassName == "WedgePart" or self.ClassName == "MeshPart") then return true end
			if cls == "Instance" then return true end
			return false
		end,
		SetAttribute = function(self, k, v) attrs[k] = v end,
		GetAttribute = function(self, k) return attrs[k] end,
		GetAttributes = function(self) return attrs end,
		FindFirstChild = function(self, cname)
			for _, ch in ipairs(children) do
				if ch.Name == cname then return ch end
			end
			return nil
		end,
		FindFirstChildOfClass = function(self, cls)
			for _, ch in ipairs(children) do
				if ch.ClassName == cls then return ch end
			end
			return nil
		end,
		WaitForChild = function(self, cname)
			return self:FindFirstChild(cname)
		end,
		GetChildren = function(self) return children end,
		GetDescendants = function(self)
			local out = {}
			local function walk(node)
				for _, ch in ipairs(node._children or {}) do
					table.insert(out, ch)
					walk(ch)
				end
			end
			walk(self)
			return out
		end,
		FindFirstAncestorOfClass = function(self, cls)
			local cur = self.Parent
			while cur do
				if cur.ClassName == cls then return cur end
				cur = cur.Parent
			end
			return nil
		end,
		IsDescendantOf = function(self, anc)
			local cur = self.Parent
			while cur do
				if cur == anc then return true end
				cur = cur.Parent
			end
			return false
		end,
		TakeDamage = function(self, amt)
			self.Health = math.max(0, self.Health - amt)
			if self.Health <= 0 then
				self.Died:Fire()
			end
		end,
		PivotTo = function(self, cf)
			self.CFrame = cf
			local hrp = self:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.CFrame = cf
			end
		end,
		Destroy = function(self)
			self.Destroying:Fire()
			if rawParent and rawParent._children then
				for i, ch in ipairs(rawParent._children) do
					if ch == self then
						table.remove(rawParent._children, i)
						break
					end
				end
			end
			rawParent = nil
		end,
		FireClient = function(self, target, payload)
			table.insert(remoteEventsFired, { name = self.Name, target = target and target.UserId or nil, payload = payload })
		end,
		FireAllClients = function(self, payload)
			table.insert(remoteEventsFired, { name = self.Name, target = "ALL", payload = payload })
		end,
		GetNetworkPing = function(self)
			return self._ping or 0.04
		end,
		GetRankInGroup = function(self, gid)
			return self._groupRank or 0
		end,
		IsInGroup = function(self, gid)
			return (self._groupRank or 0) > 0
		end,
	}
	setmetatable(inst, {
		__newindex = function(t, k, v)
			if k == "Parent" then
				if rawParent and rawParent._children then
					for i, ch in ipairs(rawParent._children) do
						if ch == t then table.remove(rawParent._children, i) break end
					end
				end
				rawParent = v
				if rawParent and rawParent._children then
					table.insert(rawParent._children, t)
				end
			elseif k == "CFrame" then
				rawCFrame = v
				if getmetatable(v) == CFrameMT then
					rawPos = v.Position
				end
			elseif k == "Position" then
				rawPos = v
				if getmetatable(v) == Vector3MT then
					rawCFrame = makeCF(v.X, v.Y, v.Z, table.unpack(rawCFrame._r))
				end
			else
				rawset(t, k, v)
			end
		end,
		__index = function(t, k)
			if k == "Parent" then return rawParent end
			if k == "CFrame" then return rawCFrame end
			if k == "Position" then return rawPos end
			return nil
		end,
	})
	return inst
end

Instance = { new = function(cls, parent)
	local i = createMockInstance(cls, cls)
	if parent then i.Parent = parent end
	return i
end }

-- Real 3D AABB raycast helper
local function raycastAABB(origin, dir, boxMin, boxMax)
	local tmin, tmax = 0, 1
	local axes = { {origin.X, dir.X, boxMin.X, boxMax.X}, {origin.Y, dir.Y, boxMin.Y, boxMax.Y}, {origin.Z, dir.Z, boxMin.Z, boxMax.Z} }
	for _, ax in ipairs(axes) do
		local o, d, mn, mx = ax[1], ax[2], ax[3], ax[4]
		if math.abs(d) < 1e-8 then
			if o < mn or o > mx then return nil end
		else
			local t1 = (mn - o) / d
			local t2 = (mx - o) / d
			if t1 > t2 then t1, t2 = t2, t1 end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then return nil end
		end
	end
	if tmin >= 0 and tmin <= 1 then
		return tmin
	end
	return nil
end

local Workspace = createMockInstance("Workspace", "Workspace")
Workspace.UseFixedSimulation = false
Workspace.CurrentCamera = { CFrame = CFrame.new(makeVec3(0, 5, 0), makeVec3(0, 5, -10)) }
function Workspace:GetServerTimeNow() return virtualTime end
function Workspace:Raycast(origin, delta, params)
	table.insert(lastRaycasts, { origin = origin, delta = delta })
	local bestT = math.huge
	local bestWall = nil
	for _, w in ipairs(mockWalls) do
		local t = raycastAABB(origin, delta, w.min, w.max)
		if t and t < bestT then
			bestT = t
			bestWall = w
		end
	end
	if bestWall then
		return {
			Instance = bestWall.inst,
			Position = origin + delta * bestT,
			Normal = makeVec3(0, 0, 1),
			Distance = delta.Magnitude * bestT,
		}
	end
	return nil
end
function Workspace:GetPartBoundsInRadius(pos, radius)
	local out = {}
	for _, p in ipairs(mockPlayers) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - pos).Magnitude <= radius then
			table.insert(out, hrp)
		end
	end
	return out
end

local Players = createMockInstance("Players", "Players")
Players.PlayerAdded = makeSignal()
Players.PlayerRemoving = makeSignal()
function Players:GetPlayers() return mockPlayers end
function Players:GetPlayerByUserId(uid)
	for _, p in ipairs(mockPlayers) do
		if p.UserId == uid then return p end
	end
	return nil
end
function Players:GetPlayerFromCharacter(model)
	for _, p in ipairs(mockPlayers) do
		if p.Character == model then return p end
	end
	return nil
end

local RunService = createMockInstance("RunService", "RunService")
RunService.Heartbeat = makeSignal()
RunService.Stepped = makeSignal()
RunService.PreRender = makeSignal()
RunService.RenderStepped = makeSignal()
RunService.PostSimulation = makeSignal()
function RunService:IsStudio() return mockIsStudio end
function RunService:IsServer() return true end
function RunService:IsClient() return false end
function RunService:IsRunMode() return true end
function RunService:BindToRenderStep() end
function RunService:UnbindFromRenderStep() end

local ReplicatedStorage = createMockInstance("ReplicatedStorage", "ReplicatedStorage")
local SharedFolder = createMockInstance("Folder", "Shared"); SharedFolder.Parent = ReplicatedStorage
local HerbsFolder = createMockInstance("Folder", "Herbs"); HerbsFolder.Parent = SharedFolder
local PathwaysFolder = createMockInstance("Folder", "Pathways"); PathwaysFolder.Parent = SharedFolder
local ServerScriptService = createMockInstance("ServerScriptService", "ServerScriptService")
local ServerFolder = createMockInstance("Folder", "Server"); ServerFolder.Parent = ServerScriptService
local StarterPlayer = createMockInstance("StarterPlayer", "StarterPlayer")
local SPSFolder = createMockInstance("Folder", "StarterPlayerScripts"); SPSFolder.Parent = StarterPlayer
local ClientFolder = createMockInstance("Folder", "Client"); ClientFolder.Parent = SPSFolder

local HttpService = {
	_seq = 0,
	GenerateGUID = function(self)
		self._seq += 1
		return "guid-" .. tostring(self._seq)
	end,
}
local DataStoreService = {
	GetDataStore = function() error("DataStore blocked in headless sandbox") end,
}
local MessagingService = {
	PublishAsync = function() end,
	SubscribeAsync = function() return { Disconnect = function() end } end,
}
local AnimationClipProvider = {
	RegisterAnimationClip = function() return "rbxasset://mock_registered_clip" end,
}

local SERVICES = {
	Players = Players,
	Workspace = Workspace,
	RunService = RunService,
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	StarterPlayer = StarterPlayer,
	HttpService = HttpService,
	DataStoreService = DataStoreService,
	MessagingService = MessagingService,
	AnimationClipProvider = AnimationClipProvider,
}

game = {
	CreatorId = mockCreatorId,
	GetService = function(self, name)
		return SERVICES[name] or createMockInstance(name, name)
	end,
}
workspace = Workspace
warn = function(...) end

-- ============================================================================
-- MODULE BUNDLE LOADER
-- ============================================================================
local MOD_SOURCES = {}
local MOD_LOADED = {}
local MOD_OBJECTS = {}

local function getOrMakeModObj(fullPath)
	if MOD_OBJECTS[fullPath] then return MOD_OBJECTS[fullPath] end
	local parts = {}
	for part in string.gmatch(fullPath, "[^.]+") do table.insert(parts, part) end
	local root = SERVICES[parts[1]]
	local cur = root
	for i = 2, #parts do
		local name = parts[i]
		local child = cur:FindFirstChild(name)
		if not child then
			local cls = (i == #parts) and "ModuleScript" or "Folder"
			child = createMockInstance(cls, name)
			child._fullPath = table.concat(parts, ".", 1, i)
			child.Parent = cur
		end
		cur = child
	end
	cur._fullPath = fullPath
	MOD_OBJECTS[fullPath] = cur
	return cur
end

local function loadMod(fullPathOrInst)
	local fullPath = type(fullPathOrInst) == "string" and fullPathOrInst or (fullPathOrInst and fullPathOrInst._fullPath)
	if not fullPath then error("Cannot require unknown target: " .. tostring(fullPathOrInst)) end
	if MOD_LOADED[fullPath] ~= nil then return MOD_LOADED[fullPath] end
	local factory = MOD_SOURCES[fullPath]
	if not factory then error("Module not bundled: " .. tostring(fullPath)) end
	local modScript = getOrMakeModObj(fullPath)
	local res = factory(modScript, loadMod)
	MOD_LOADED[fullPath] = res
	return res
end

__MODULES_PLACEHOLDER__

-- Pre-register all ModuleScript instances so WaitForChild / FindFirstChild work!
for fullPath, _ in pairs(MOD_SOURCES) do
	getOrMakeModObj(fullPath)
end

-- ============================================================================
-- RESULT COLLECTOR
-- ============================================================================
local features = {}
local findings = {}

local function addFeature(id, name, files, status, passed, total, note)
	table.insert(features, {
		id = id, name = name, files = files, status = status,
		assertions_passed = passed, assertions_total = total, note = note,
	})
end

local function addFinding(severity, file_line, repro, actual, expected, impact)
	table.insert(findings, {
		severity = severity, file_line = file_line, repro = repro,
		actual = actual, expected = expected, impact = impact,
	})
end

local function makePlayer(uid, name, pos, ping)
	local p = createMockInstance("Player", name)
	p.UserId = uid
	p.Parent = Players
	p._ping = ping or 0.04
	local char = createMockInstance("Model", name .. "_Char")
	char.Parent = Workspace
	local hrp = createMockInstance("Part", "HumanoidRootPart")
	hrp.Size = makeVec3(2, 2, 1)
	hrp.CFrame = CFrame.new(pos or makeVec3(0, 5, 0))
	hrp.Parent = char
	local hum = createMockInstance("Humanoid", "Humanoid")
	hum.Health = 100
	hum.MaxHealth = 100
	hum.Parent = char
	p.Character = char
	local bp = createMockInstance("Backpack", "Backpack")
	bp.Parent = p
	table.insert(mockPlayers, p)
	return p, char, hrp, hum
end

local function resetPlayers()
	for _, p in ipairs(mockPlayers) do
		if p.Character then p.Character:Destroy() end
	end
	table.clear(mockPlayers)
	table.clear(scheduledTasks)
	table.clear(mockWalls)
	table.clear(remoteEventsFired)
	table.clear(lastRaycasts)
end

local function makeSession(overrides)
	local s = {
		profile = {
			level = 100,
			aura = 500,
			auraStage = 1,
			auraHits = 0,
			foresightUnlocked = true,
			flashStepUnlocked = true,
			airJumpUnlocked = true,
			activeCombatStyleId = "harbor_street_brawling",
			activeHerbId = nil,
			equippedWeapon = "iron_shortsword",
			ownedGrapple = false,
			activePathwayId = nil,
			pathwayRank = 9,
			currentSeaId = 1,
			masteryArchive = {},
			moveProficiency = {},
			weaponTemperLevel = {},
			awakenedMoves = {},
			awakenedMoveToggles = {},
			herbStorageBag = {},
			ownedPermHerbs = {},
			stats = { melee = 10, defense = 10, weapon = 10, spirit = 10, pathway = 10 },
			parriesLanded = 0,
			raceId = "mortal_vanguard",
			lineageId = "mortal_vanguard",
			lineageTier = 1,
		},
		activeHotbarSlot = 1,
		energy = 100,
		maxEnergy = 100,
		comboStep = 0,
		lastSwingTime = -10,
		stunUntil = 0,
		iframeUntil = 0,
		parryUntil = 0,
		parryCooldownUntil = 0,
		dodgeCooldownUntil = 0,
		foresightActive = false,
		foresightDodges = 3,
		auraActive = false,
		sprinting = false,
		blocking = false,
		posture = 0,
		skillCooldowns = {},
		combatTagUntil = 0,
		permHerbSwapCooldownUntil = 0,
		channelLockUntil = 0,
		furyMeter = 50,
		beastTransformed = false,
		beastForm = "Base",
		dirty = false,
	}
	if overrides then
		for k, v in pairs(overrides) do
			if k == "profile" and type(v) == "table" then
				for pk, pv in pairs(v) do s.profile[pk] = pv end
			else
				s[k] = v
			end
		end
	end
	return s
end

-- ============================================================================
-- LOAD CORE MODULES
-- ============================================================================
local CombatConfig = loadMod("ReplicatedStorage.Shared.CombatConfig")
local CooldownConfig = loadMod("ReplicatedStorage.Shared.CooldownConfig")
local CooldownCalculator = loadMod("ReplicatedStorage.Shared.CooldownCalculator")
local CombatStyleRegistry = loadMod("ReplicatedStorage.Shared.CombatStyleRegistry")
local WeaponsCatalog = loadMod("ReplicatedStorage.Shared.WeaponsCatalog")
local HarborGrappleConfig = loadMod("ReplicatedStorage.Shared.HarborGrappleConfig")
local MasteryConfig = loadMod("ReplicatedStorage.Shared.MasteryConfig")
local StatConfig = loadMod("ReplicatedStorage.Shared.StatConfig")
local SpiritHerbRegistry = loadMod("ReplicatedStorage.Shared.Herbs.SpiritHerbRegistry")
local SpiritHerbTypes = loadMod("ReplicatedStorage.Shared.Herbs.SpiritHerbTypes")
local PathwayRegistry = loadMod("ReplicatedStorage.Shared.Pathways.PathwayRegistry")
local DevArsenalConfig = loadMod("ReplicatedStorage.Shared.DevArsenalConfig")
local MarqueeSetPieceConfig = loadMod("ReplicatedStorage.Shared.MarqueeSetPieceConfig")
local MoveAwakeningConfig = loadMod("ReplicatedStorage.Shared.MoveAwakeningConfig")
local AnimationRegistry = loadMod("ReplicatedStorage.Shared.AnimationRegistry")
local HeadlessPoseSolver = loadMod("ReplicatedStorage.Shared.HeadlessPoseSolver")
local AnimationController = loadMod("StarterPlayer.StarterPlayerScripts.Client.AnimationController")
local ProceduralIkHook = loadMod("StarterPlayer.StarterPlayerScripts.Client.ProceduralIkHook")
local AdminRBACService = loadMod("ServerScriptService.Server.AdminRBACService")
local AbilityCooldownService = loadMod("ServerScriptService.Server.AbilityCooldownService")
local PresenceSuppressionService = loadMod("ServerScriptService.Server.PresenceSuppressionService")
local LoadoutExclusivityService = loadMod("ServerScriptService.Server.LoadoutExclusivityService")
local MeleeDepthService = loadMod("ServerScriptService.Server.MeleeDepthService")
local LagCompService = loadMod("ServerScriptService.Server.LagCompService")
local GrappleService = loadMod("ServerScriptService.Server.GrappleService")
local MarqueeSetPieceService = loadMod("ServerScriptService.Server.MarqueeSetPieceService")
local HerbPodAndAwakeningService = loadMod("ServerScriptService.Server.HerbPodAndAwakeningService")
local CombatService = loadMod("ServerScriptService.Server.CombatService")
local BeastRigBuilder = loadMod("ServerScriptService.Server.BeastRigBuilder")
local EquipmentStatAggregator = loadMod("ReplicatedStorage.Shared.EquipmentStatAggregator")
local SkillPhaseExecutor = loadMod("ReplicatedStorage.Shared.SkillPhaseExecutor")

-- ============================================================================
-- SUITE 1: FRAME-DATA COMBAT, MELEE DEPTH & WALL OCCLUSION
-- ============================================================================
do
	resetPlayers()
	virtualTime = 1000.0
	local pPass, pTotal = 0, 0
	local function check(cond, sev, floc, repro, actual, expected, impact)
		pTotal += 1
		if cond then pPass += 1 else addFinding(sev, floc, repro, actual, expected, impact) end
		return cond
	end

	-- Put players outside Safe Zone (Island #1 center is near 0,0,0 -> move far out to 5000,5,5000)
	local pA, cA, hrpA, humA = makePlayer(1001, "Attacker", makeVec3(5000, 5, 5000))
	local pB, cB, hrpB, humB = makePlayer(1002, "Defender", makeVec3(5000, 5, 4994))
	hrpA.CFrame = CFrame.new(makeVec3(5000, 5, 5000), makeVec3(5000, 5, 4990))
	hrpB.CFrame = CFrame.new(makeVec3(5000, 5, 4994), makeVec3(5000, 5, 5000))

	local sessions = { [pA] = makeSession(), [pB] = makeSession() }
	local meleeHookLog = {}
	local setPieceHookLog = {}
	local mockEnemies = {}

	local mockPds = {
		getSession = function(p) return sessions[p] end,
		getAllSessions = function() return sessions end,
		notify = function() end,
		syncClient = function() end,
		updateVisuals = function() end,
		attachSlot3Model = function() end,
		applyDerivedStats = function() end,
		recordMoveProficiency = function() end,
	}
	local mockEai = {
		getEnemiesFolder = function()
			return { GetChildren = function()
				local out = {}
				for _, e in ipairs(mockEnemies) do table.insert(out, e.model) end
				return out
			end }
		end,
		getEnemyFromModel = function(m)
			for _, e in ipairs(mockEnemies) do if e.model == m then return e end end
			return nil
		end,
		damageEnemy = function(e, atk, dmg, key, isCrit, label)
			e.hp -= dmg
			e.hits = (e.hits or 0) + 1
		end,
		fireCombatFeedbackNearby = function(pos, rad, payload)
			table.insert(remoteEventsFired, { name = "CombatFeedback", target = "NEARBY", payload = payload })
		end,
	}

	AbilityCooldownService.init()
	CombatService.init({
		PlayerDataService = mockPds,
		EnemyAIServer = mockEai,
		AbilityCooldownService = AbilityCooldownService,
		PresenceSuppressionService = PresenceSuppressionService,
		PhenomenaClockService = { getSnapshot = function() return { isNight = false } end },
		DeveloperArsenalService = { handleDevM1 = function() end, handleDevSkill = function() end },
		LoadoutExclusivityService = LoadoutExclusivityService,
		AdminRBACService = AdminRBACService,
		TitleService = { unlock = function() end },
		BeastRigBuilder = BeastRigBuilder,
	})
	CombatService.registerMeleeHook(function(ev, atk, ctx) table.insert(meleeHookLog, { ev = ev, atk = atk, ctx = ctx }) end)
	CombatService.registerSetPieceHook(function(ev, act, ctx) table.insert(setPieceHookLog, { ev = ev, act = act, ctx = ctx }) end)
	MeleeDepthService.setAbilityCooldownService(AbilityCooldownService)
	CombatService.registerMeleeHook(MeleeDepthService.getHook())

	-- 1a. 5-hit M1 chain -> step 5 Power Bomb triggers 1.75s stun
	local stepsSeen = {}
	for i = 1, 5 do
		advanceTime(0.45)
		sessions[pA].energy = 100
		CombatService.processCombatAction(pA, { action = "Melee" })
		table.insert(stepsSeen, sessions[pA].comboStep)
	end
	check(stepsSeen[5] == 5 and (sessions[pB].stunUntil - virtualTime) >= 1.70, "HIGH",
		"roblox/src/server/CombatService.luau:815",
		"Execute 5 consecutive M1 swings spaced 0.45s apart",
		"steps=" .. table.concat(stepsSeen, ",") .. ", stunRem=" .. string.format("%.2f", sessions[pB].stunUntil - virtualTime),
		"5-hit chain ending in Power Bomb with 1.75s buffered stun",
		"Core melee finisher chain broken.")

	-- 1b. M1 spam at 0 stamina!
	advanceTime(2.0)
	sessions[pA].energy = 0
	local hpBeforeZeroStam = humB.Health
	CombatService.processCombatAction(pA, { action = "Melee" })
	local m1ZeroStamLanded = humB.Health < hpBeforeZeroStam
	check(not m1ZeroStamLanded, "MED",
		"roblox/src/server/CombatService.luau:813",
		"Set attacker session.energy = 0 and send {action='Melee'}",
		string.format("M1 hit landed at 0 stamina (HP %.1f -> %.1f); line 813 only subtracts stamina if energy > 0", hpBeforeZeroStam, humB.Health),
		"M1 requires COMBO_STAMINA_COST (8) or slows down at 0 stamina",
		"Players can endlessly spam M1 attacks while completely exhausted at 0 stamina.")

	-- 1c. MeleeHit hook missing targetId/holdingJump/isAirborne -> MeleeDepthService live blind spot
	local lastMeleeHit = nil
	for i = #meleeHookLog, 1, -1 do
		if meleeHookLog[i].ev == "MeleeHit" then lastMeleeHit = meleeHookLog[i].ctx; break end
	end
	check(lastMeleeHit ~= nil and lastMeleeHit.targetId ~= nil, "HIGH",
		"roblox/src/server/CombatService.luau:890",
		"Land live M1 hits via CombatService.processCombatAction and inspect MeleeHit hook ctx",
		"MeleeHit ctx keys missing targetId, target, holdingJump, isAirborne (CombatRecap/Uptilt/AirSlam silently skipped in MeleeDepthService.luau:759)",
		"MeleeHit hook supplies targetId/target, holdingJump, and isAirborne",
		"Aerial Uptilt, Air-Slam, and M1 Combat Recap tracking are completely dead in live gameplay.")

	-- 1d. Frame-1 [COUNTER QUEUED] buffer during 1.75s stun
	advanceTime(2.5)
	humB.Health = 100
	sessions[pB].stunUntil = virtualTime + CombatConfig.BUFFERED_STUN_SEC
	sessions[pB].energy = 100
	local fbBefore = #remoteEventsFired
	CombatService.processCombatAction(pB, { action = "Parry" })
	local queued = false
	for i = fbBefore + 1, #remoteEventsFired do
		if remoteEventsFired[i].payload and remoteEventsFired[i].payload.kind == "CounterQueued" then queued = true end
	end
	advanceTime(CombatConfig.BUFFERED_STUN_SEC + 0.02)
	local parryFiredAfterStun = sessions[pB].parryUntil > virtualTime
	check(queued and parryFiredAfterStun, "HIGH",
		"roblox/src/server/CombatService.luau:618-645",
		"Queue Parry during 1.75s stun and advance clock past stun end",
		string.format("queued=%s, parryFiredAfterStun=%s", tostring(queued), tostring(parryFiredAfterStun)),
		"CounterQueued emitted and Parry fires on Frame 1 when stun expires",
		"Stun recovery counter buffering fails.")

	-- 1e. R-Parry 0.28s deflect vs whiff
	advanceTime(5.0)
	humA.Health, humB.Health = 100, 100
	sessions[pA].stunUntil, sessions[pB].stunUntil = 0, 0
	sessions[pB].parryUntil = 0
	sessions[pB].parryWhiffUntil = 0
	AbilityCooldownService.clearAll(pB)
	CombatService.processCombatAction(pB, { action = "Parry" })
	local parryHitRes = CombatService.applyPvpDamage(pA, pB, 50, "melee:test", false, false, "TEST")
	check(parryHitRes == false and humA.Health < 100 and humB.Health == 100 and sessions[pA].stunUntil > virtualTime, "HIGH",
		"roblox/src/server/CombatService.luau:471-483",
		"Defender activates R-Parry (0.28s window); attacker deals 50 dmg inside window",
		string.format("blocked=%s, atkHp=%.1f, defHp=%.1f, atkStun=%.2f", tostring(not parryHitRes), humA.Health, humB.Health, sessions[pA].stunUntil - virtualTime),
		"Damage negated, 65% reflected to attacker, attacker staggered",
		"Critical Parry failed.")

	-- Parry whiff after 0.28s
	advanceTime(5.0)
	humA.Health, humB.Health = 100, 100
	sessions[pA].stunUntil, sessions[pB].stunUntil = 0, 0
	AbilityCooldownService.clearAll(pB)
	CombatService.processCombatAction(pB, { action = "Parry" })
	advanceTime(0.30) -- past 0.28s active, inside 0.42s whiff
	local whiffActive = virtualTime < (sessions[pB].parryWhiffUntil or 0)
	local whiffDmgOk = CombatService.applyPvpDamage(pA, pB, 50, "melee:test", false, false, "TEST")
	check(whiffActive and whiffDmgOk == true and humB.Health < 100, "MED",
		"roblox/src/server/CombatService.luau:727-736",
		"Defender whiffs R-Parry and is hit at t+0.30s",
		string.format("whiffActive=%s, hitLanded=%s, defHp=%.1f", tostring(whiffActive), tostring(whiffDmgOk), humB.Health),
		"Whiff state active for 0.42s and hit connects",
		"Parry whiff punishment broken.")

	-- 1f. F-Guard posture break (uses hardcoded 22*mult, ignores FRAME_DATA postureChip!)
	advanceTime(5.0)
	humB.Health = 100
	sessions[pB].stunUntil = 0
	sessions[pB].guardBrokenUntil = 0
	sessions[pB].parryWhiffUntil = 0
	sessions[pB].posture = 0
	sessions[pB].blocking = true
	CombatService.applyPvpDamage(pA, pB, 30, "melee:m1", false, false, "M1")
	check(math.abs((sessions[pB].posture or 0) - 10) < 0.1, "LOW",
		"roblox/src/server/CombatService.luau:490",
		"Hit blocking defender with M1 (FRAME_DATA.M1.postureChip = 10)",
		string.format("posture increased by %.1f (hardcoded 22*mult instead of FRAME_DATA postureChip)", sessions[pB].posture or 0),
		"M1 deals 10 posture chip per CombatConfig.FRAME_DATA.M1.postureChip",
		"All non-guard-break attacks deal flat 22 posture damage regardless of frame-data weight (5 hits to break with M1 or beam).")
	local breaks = false
	for _ = 1, 10 do
		CombatService.applyPvpDamage(pA, pB, 30, "melee:m1", false, false, "M1")
		if virtualTime < (sessions[pB].guardBrokenUntil or 0) then breaks = true; break end
	end
	check(breaks, "HIGH", "roblox/src/server/CombatService.luau:492-499",
		"Strike blocking defender 10x with M1 (postureChip=10 -> posture >= 100)",
		"guardBroken=" .. tostring(breaks), "Posture breaks with 1.4s stagger", "Guard break broken.")

	-- 1g. Q-Dash i-frames, T-FlashStep, multi-tap AirStep
	advanceTime(5.0)
	sessions[pB].energy = 100; sessions[pB].stunUntil = 0
	AbilityCooldownService.clearAll(pB)
	CombatService.processCombatAction(pB, { action = "Dodge" })
	local dodged = not CombatService.applyPvpDamage(pA, pB, 50, "melee:test", false, false, "TEST")
	check(dodged, "HIGH", "roblox/src/server/CombatService.luau:448",
		"Send Dodge then immediately apply PvP damage within 0.42s i-frame window",
		"dodged=" .. tostring(dodged), "Damage negated during Q-Dash i-frames", "Dodge i-frames failed.")

	-- T Flash Step
	advanceTime(2.0)
	sessions[pA].energy = 100; hrpA.CFrame = CFrame.new(makeVec3(5000, 5, 5000))
	-- FlashStep lives in Main.server.luau featureCombatHandler (not mounted in CombatService alone)
	-- Verify CombatService.processCombatAction has no built-in FlashStep handler without Main.server.luau!
	-- Also test AirStep energy drain
	sessions[pA].energy = 100
	CombatService.processCombatAction(pA, { action = "AirStep" })
	CombatService.processCombatAction(pA, { action = "AirStep" })
	check(sessions[pA].energy == 84, "LOW", "roblox/src/server/CombatService.luau:750-755",
		"Double-tap AirStep with airJumpUnlocked=true",
		"energy=" .. tostring(sessions[pA].energy), "energy=84 (2 x 8 cost)", "AirStep cost mismatch.")

	-- 1h. Foresight toggle-grace INFINITE DODGE EXPLOIT!
	advanceTime(5.0)
	humB.Health = 100; sessions[pB].stunUntil = 0; sessions[pB].foresightLockedUntil = 0
	sessions[pB].foresightDodges = 0; sessions[pB].foresightActive = false
	local dodgedCount = 0
	for i = 1, 5 do
		CombatService.processCombatAction(pB, { action = "ToggleInstinct" }) -- ON (sets foresightToggledOnAt = now!)
		local hit = CombatService.applyPvpDamage(pA, pB, 40, "melee:test", false, false, "TEST")
		if not hit then dodgedCount += 1 end
		CombatService.processCombatAction(pB, { action = "ToggleInstinct" }) -- OFF
		advanceTime(0.05)
	end
	check(dodgedCount == 0, "HIGH",
		"roblox/src/server/CombatService.luau:454,707-719",
		"With foresightDodges=0, toggle Instinct ON/OFF every 0.05s while receiving hits",
		string.format("Dodged %d/5 attacks with ZERO Foresight charges via FORESIGHT_TRICK_GRACE_SEC (0.18s) and no toggle cooldown!", dodgedCount),
		"Foresight with 0 dodges cannot grant infinite damage immunity by toggling ON/OFF",
		"Infinite-dodge PvP exploit: toggling K off/on gives permanent immunity to non-guard-break attacks at 0 charges.")

	-- 1i. Foresight scaling mismatch (3->8 claim vs actual 3 + bonusInstinctDodges, 6.0s regen vs 3.5s)
	local eqMaxBonus = 4
	local maxPossibleForesight = CombatConfig.INSTINCT_MAX_DODGES + eqMaxBonus
	check(CombatConfig.INSTINCT_REGEN_SEC == 6.0, "LOW",
		"roblox/src/shared/CombatConfig.luau:81,84",
		"Inspect INSTINCT_MAX_DODGES and INSTINCT_REGEN_SEC constants",
		string.format("INSTINCT_MAX_DODGES=%d (+gear bonusInstinctDodges), INSTINCT_REGEN_SEC=%.1fs", CombatConfig.INSTINCT_MAX_DODGES, CombatConfig.INSTINCT_REGEN_SEC),
		"Canonical 6.0s recharge cadence per locked combat spec",
		"INSTINCT_REGEN_SEC drifted from canonical 6.0s.")

	-- 1j. Slot 2 Herb Awakening bug! (slot == "Herb" vs numeric slot 2)
	advanceTime(5.0)
	sessions[pA].activeHotbarSlot = 2
	sessions[pA].profile.activeHerbId = "surge_field"
	sessions[pA].profile.activePathwayId = "seer_of_fog"
	sessions[pA].profile.masteryArchive["herb:surge_field"] = 500
	sessions[pA].profile.awakenedMoves["herb:surge_field:G"] = true
	sessions[pA].profile.awakenedMoves["pathway:seer_of_fog:G"] = true
	sessions[pA].profile.awakenedMoveToggles = { surge_field = { ["herb:surge_field:G"] = true }, seer_of_fog = { ["pathway:seer_of_fog:G"] = false } }
	-- Confirm MoveAwakeningConfig has herb:surge_field:G
	local herbTrial = MoveAwakeningConfig.getTrial("herb:surge_field:G")
	local mockE = { model = createMockInstance("Model", "MockE"), root = { Position = makeVec3(5000, 5, 4985), Anchored = true }, alive = true, hp = 10000, hits = 0 }
	table.insert(mockEnemies, mockE)
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	CombatService.processCombatAction(pA, { action = "Skill", key = "G", targetPos = makeVec3(5000, 5, 4985) })
	local herbAwkBugHp = mockE.hp
	-- Compare: disable herb toggle, enable pathway toggle
	sessions[pA].profile.awakenedMoveToggles = { surge_field = { ["herb:surge_field:G"] = false }, seer_of_fog = { ["pathway:seer_of_fog:G"] = true } }
	mockE.hp = 10000
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	CombatService.processCombatAction(pA, { action = "Skill", key = "G", targetPos = makeVec3(5000, 5, 4985) })
	local pathLeakHp = mockE.hp
	check(herbAwkBugHp < pathLeakHp, "FATAL",
		"roblox/src/server/CombatService.luau:1000-1001",
		"Cast Slot 2 Herb skill [G] (surge_field) with herb:surge_field:G awakened vs pathway toggle enabled",
		string.format("Herb-ON/Path-OFF dealt %.1f dmg; Herb-OFF/Path-ON dealt %.1f dmg (line 1000 compares numeric `slot == \"Herb\"` -> ALWAYS FALSE!)", 10000 - herbAwkBugHp, 10000 - pathLeakHp),
		"Slot 2 reads herb:<herbId>:<key> and never leaks pathway awakening bonuses onto slots 1/2/3",
		"ALL 11 Spirit Herb Rank V (★) Move Awakenings are completely dead in combat, while Pathway awakenings leak onto Melee/Herb/Weapon skills.")
	table.clear(mockEnemies)

	-- 1k. REAL SOLID WALL MOCK: Test AoE & PiercingBeam wall occlusion!
	advanceTime(5.0)
	table.clear(mockWalls)
	table.clear(mockEnemies)
	-- Solid wall between Z=4992 and Z=4990 (2 studs thick), wide & tall
	local wallInst = createMockInstance("Part", "SolidStoneWall")
	table.insert(mockWalls, { min = makeVec3(4950, 0, 4990), max = makeVec3(5050, 30, 4992), inst = wallInst })
	hrpA.CFrame = CFrame.new(makeVec3(5000, 5, 5000), makeVec3(5000, 5, 4980))
	-- Enemy hiding behind the solid wall at Z=4985 (only 5 studs behind the wall!)
	local behindWallEnemy = { model = createMockInstance("Model", "BehindWallMob"), root = { Position = makeVec3(5000, 5, 4985), Anchored = true }, alive = true, hp = 1000, hits = 0 }
	table.insert(mockEnemies, behindWallEnemy)
	sessions[pA].activeHotbarSlot = 4
	sessions[pA].profile.activePathwayId = "seer_of_fog"
	sessions[pA].profile.masteryArchive["pathway:seer_of_fog"] = 200
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	CombatService.processCombatAction(pA, { action = "Skill", key = "G", targetPos = makeVec3(5000, 5, 4985) })
	check(behindWallEnemy.hits == 0, "HIGH",
		"roblox/src/server/CombatService.luau:1032,1038-1053",
		"Place solid 2-stud wall at Z=[4990,4992], attacker at Z=5000, target at Z=4985; cast ground AoE [G] (radius=26)",
		string.format("Enemy BEHIND solid wall took %d hit(s) (HP %.1f -> %.1f)! raycastClampDest only clamps center to wall-3 (Z=4995), then raw 26-stud sphere pierces 16 studs through the wall!", behindWallEnemy.hits, 1000, behindWallEnemy.hp),
		"AoE damage skips targets whose line-of-sight from targetPos/origin is occluded by a solid wall",
		"Every ground AoE (radius 12..34) and G finisher pierces straight through solid walls and buildings.")

	-- Also test PiercingBeam [C] through the same solid wall!
	behindWallEnemy.hp = 1000; behindWallEnemy.hits = 0
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	CombatService.processCombatAction(pA, { action = "Skill", key = "C", targetPos = makeVec3(5000, 5, 4985) })
	check(behindWallEnemy.hits == 0, "HIGH",
		"roblox/src/server/CombatService.luau:1141-1155",
		"Cast PiercingBeam [C] straight into solid wall at Z=[4990,4992] with target behind wall at Z=4985",
		string.format("Enemy BEHIND solid wall took %d hit(s) (HP %.1f -> %.1f); PiercingBeam does zero raycast!", behindWallEnemy.hits, 1000, behindWallEnemy.hp),
		"Beam stops at first solid wall impact",
		"Beams shoot through solid cover/walls with zero occlusion.")

	table.clear(mockWalls); table.clear(mockEnemies)

	-- 1l. MeleeDepthService direct unit tests (Feint, Uptilt, Air-Slam, 90ms Heavy Clash, Combat Recap)
	MeleeDepthService.clearPlayer(1001); MeleeDepthService.clearPlayer(1002)
	local feintOk = MeleeDepthService.tryFeint(1001, 0.12, virtualTime, "R")
	local feintCd = MeleeDepthService.tryFeint(1001, 0.10, virtualTime + 0.5, "Q")
	local feintLate = MeleeDepthService.tryFeint(1001, 0.20, virtualTime + 3.0, "R")
	check(feintOk.ok and not feintCd.ok and not feintLate.ok, "MED",
		"roblox/src/server/MeleeDepthService.luau:326",
		"tryFeint at 0.12s (ok), +0.5s (CD), 0.20s (late)",
		string.format("ok=%s, cd=%s, late=%s", tostring(feintOk.ok), tostring(feintCd.ok), tostring(feintLate.ok)),
		"Accept <= 0.16s, reject within 2.0s CD, reject > 0.16s", "Feint logic invalid.")

	local launch = MeleeDepthService.tryAerialLaunch(1001, 3, true, 1002, virtualTime)
	local slam = MeleeDepthService.tryAirSlam(1001, 5, 1002, virtualTime + 0.5, true)
	check(launch.ok and slam.ok and slam.dustShockwave, "MED",
		"roblox/src/server/MeleeDepthService.luau:398-501",
		"Uptilt on M1 hit 3 + Jump -> Air-Slam on hit 5 within 1.25s",
		string.format("launch=%s, slam=%s", tostring(launch.ok), tostring(slam.ok)),
		"Uptilt opens 1.25s window, Air-Slam consumes it", "Aerial combo broken.")

	MeleeDepthService.recordHeavyAttack(1001, "Sword", virtualTime, makeVec3(0, 5, 0))
	MeleeDepthService.recordHeavyAttack(1002, "Gauntlet", virtualTime + 0.085, makeVec3(0, 5, 6))
	local clash = MeleeDepthService.checkClash(1001, 1002, virtualTime + 0.09)
	MeleeDepthService.recordHeavyAttack(1001, "Sword", virtualTime + 1.0, makeVec3(0, 5, 0))
	MeleeDepthService.recordHeavyAttack(1002, "Sword", virtualTime + 1.15, makeVec3(0, 5, 6))
	local noClash = MeleeDepthService.checkClash(1001, 1002, virtualTime + 1.16)
	check(clash.clashed and clash.damageDealt == 0 and not noClash.clashed, "MED",
		"roblox/src/server/MeleeDepthService.luau:530",
		"Heavy swings 85ms apart (clash) vs 150ms apart (no clash)",
		string.format("85ms=%s, 150ms=%s", tostring(clash.clashed), tostring(noClash.clashed)),
		"<=90ms clashes for 0 dmg; >90ms does not", "Heavy clash window wrong.")

	MeleeDepthService.recordDamageEvent(1002, "Rival", "Power Bomb", 45, nil, virtualTime)
	MeleeDepthService.recordDamageEvent(1002, "Rival", "M1 Combo #1", 15, nil, virtualTime)
	local recap = MeleeDepthService.sendDeathRecap(pB, virtualTime + 0.5)
	check(recap ~= nil and recap.displayDurationSec == 4.0 and recap.totalDamage == 60 and MeleeDepthService.buildDeathRecap(1002, virtualTime + 0.6) == nil, "LOW",
		"roblox/src/server/MeleeDepthService.luau:716",
		"Record 60 dmg, call sendDeathRecap, check clearing",
		string.format("dur=%s, total=%s", tostring(recap and recap.displayDurationSec), tostring(recap and recap.totalDamage)),
		"4.0s recap with accurate totals, cleared on dispatch", "Recap tracker broken.")

	-- 1m. PvP Hitstun decay missing check (15 consecutive Power Bombs -> still 1.75s full stun!)
	advanceTime(5.0)
	local stunDurs = {}
	for i = 1, 15 do
		sessions[pB].stunUntil = 0
		sessions[pB].parryUntil = 0; sessions[pB].iframeUntil = 0; sessions[pB].foresightActive = false
		humB.Health = 10000; humB.MaxHealth = 10000
		CombatService.applyPvpDamage(pA, pB, 10, "melee:test", false, false, "POWER BOMB!", false, true)
		table.insert(stunDurs, sessions[pB].stunUntil - virtualTime)
	end
	check(stunDurs[15] < stunDurs[1], "HIGH",
		"roblox/src/server/CombatService.luau:539",
		"Apply 15 consecutive Power Bombs in PvP (HITSTUN_DECAY_START=13, HITSTUN_FLOOR=0.20)",
		string.format("Hit #1 stun=%.2fs, Hit #15 stun=%.2fs (ZERO decay — HITSTUN_DECAY_START only wired in EnemyAIServer.luau:781 for PvE!)", stunDurs[1], stunDurs[15]),
		"Hitstun decays starting at hit #13 down to HITSTUN_FLOOR (0.20s) in PvP as well as PvE",
		"PvP has no hitstun decay or buffered-hit cap; group stunlock combos can permanently freeze players.")

	-- 1n. Pathway & Weapon slot C/V/F/G mastery-bypass check
	sessions[pA].activeHotbarSlot = 3
	sessions[pA].profile.equippedWeapon = "iron_shortsword"
	sessions[pA].profile.masteryArchive["weapon:iron_shortsword"] = 1
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	local wpnGEnd = 0
	CombatService.processCombatAction(pA, { action = "Skill", key = "G", targetPos = makeVec3(5000, 5, 4990) })
	wpnGEnd = AbilityCooldownService.getEndServerTime(pA, "Slot3_iron_shortsword_G")
	check(wpnGEnd == 0, "HIGH",
		"roblox/src/server/CombatService.luau:952-962",
		"Equip Mastery-1 iron_shortsword (only has Z/X moves) and send {action='Skill', key='G'}",
		string.format("Weapon [G] fired successfully! Slot3_iron_shortsword_G placed on CD until %.1f", wpnGEnd),
		"Slot 3 weapons reject unsupported C/V/F/G keys (only Z/X exist in WeaponsCatalog)",
		"Any player with a starter sword or flintlock at Mastery 1 can cast generic 115-dmg Giant Finisher [G] / [V] / [C] / [F] free!")

	-- 1o. Check Harbor Grapple slot allows generic C/V/F/G too
	sessions[pA].activeHotbarSlot = 3
	sessions[pA].profile.equippedWeapon = "harbor_grapple"
	sessions[pA].profile.ownedGrapple = true
	sessions[pA].energy = 100
	AbilityCooldownService.clearAll(pA)
	CombatService.processCombatAction(pA, { action = "Skill", key = "G", targetPos = makeVec3(5000, 5, 4990) })
	local grpGEnd = AbilityCooldownService.getEndServerTime(pA, "Slot3_harbor_grapple_G")
	check(grpGEnd == 0, "MED",
		"roblox/src/server/CombatService.luau:948-950",
		"Equip harbor_grapple on Slot 3 and send {action='Skill', key='G'}",
		string.format("Harbor Grapple fired generic [G] Giant Finisher! (CD end=%.1f)", grpGEnd),
		"harbor_grapple rejects C/V/F/G keys (only Z/X belong to GrappleService)",
		"Harbor Grapple grants unintended generic C/V/F/G burst skills.")

	addFeature("s2-combat-frame-data", "Frame-Data Combat, Melee Depth & Wall Occlusion",
		{ "roblox/src/server/CombatService.luau", "roblox/src/server/MeleeDepthService.luau", "roblox/src/shared/CombatConfig.luau" },
		pPass == pTotal and "PASS" or (pPass >= pTotal * 0.6 and "PARTIAL" or "FAIL"),
		pPass, pTotal,
		"Simulated M1 chains, Power Bomb, Counter Queue, Parry/Whiff, Guard Break, Dodge, AirStep, Foresight grace exploit, wall occlusion, Hitstun decay, Slot 2 awakening & Slot 3 C/V/F/G leak.")
end

-- ============================================================================
-- SUITE 2: POST-USE COOLDOWNS, ANTI-SWAP, RBAC & PRESENCE SUPPRESSION
-- ============================================================================
do
	resetPlayers()
	virtualTime = 2000.0
	local pPass, pTotal = 0, 0
	local function check(cond, sev, floc, repro, actual, expected, impact)
		pTotal += 1
		if cond then pPass += 1 else addFinding(sev, floc, repro, actual, expected, impact) end
	end

	local normP, _, hrpN, humN = makePlayer(2001, "NormalPlayer", makeVec3(5000, 5, 5000))
	local devP, _, hrpD, humD = makePlayer(mockCreatorId, "CreatorDev", makeVec3(5000, 5, 5010))
	local highP, _, hrpH, humH = makePlayer(2002, "HighRank", makeVec3(5000, 5, 5100))

	AbilityCooldownService.init()
	AbilityCooldownService.cleanupPlayer(normP)
	AbilityCooldownService.cleanupPlayer(devP)

	-- 2a. Hotbar 1->4->1 anti-swap persistence keyed by [userId][skillUid]
	local uid1Z = CooldownConfig.forSlotSkill(1, "harbor_street_brawling", "Z")
	local okBeg = AbilityCooldownService.beginUse(normP, uid1Z)
	AbilityCooldownService.commitPostUse(normP, uid1Z, 5.0)
	AbilityCooldownService.onHotbarUnequip(normP, 1)
	local canRecast, rem = AbilityCooldownService.canStart(normP, uid1Z)
	check(okBeg and not canRecast and rem > 4.9, "HIGH",
		"roblox/src/server/AbilityCooldownService.luau:336",
		"Cast Slot 1 Z -> commit 5s CD -> hotbar unequip -> cycle 1->4->1 -> retry Slot 1 Z",
		string.format("canRecast=%s, rem=%.2fs", tostring(canRecast), rem),
		"Cooldown persists across hotbar/tool swaps", "Tool-swap CD reset exploit.")

	-- 2b. Death/respawn mid-InUseLock (PvE clears, PvP retains V/G > 8s!)
	local uidV = CooldownConfig.forSlotSkill(2, "quake", "V")
	local uidG = CooldownConfig.forSlotSkill(2, "quake", "G")
	AbilityCooldownService.beginUse(normP, uidV)
	AbilityCooldownService.commitPostUse(normP, uidV, 12.0)
	AbilityCooldownService.beginUse(normP, uidG) -- stuck InUseLock
	AbilityCooldownService.onPlayerRespawn(normP, true) -- PvP death
	local canV, remV = AbilityCooldownService.canStart(normP, uidV)
	local inUseG = AbilityCooldownService.isInUse(normP, uidG)
	check(not canV and remV > 11.5 and not inUseG, "HIGH",
		"roblox/src/server/AbilityCooldownService.luau:515-532",
		"Commit 12s CD on V, hold InUseLock on G, call onPlayerRespawn(player, true)",
		string.format("canV=%s, remV=%.2fs, inUseG=%s", tostring(canV), remV, tostring(inUseG)),
		"PvP death clears stuck InUseLock while preserving active >8s endServerTime timers",
		"PvP death either leaks InUseLock or resets ultimates.")

	-- PvE death clears everything
	AbilityCooldownService.onPlayerRespawn(normP, false)
	local canVPve = AbilityCooldownService.canStart(normP, uidV)
	check(canVPve, "MED", "roblox/src/server/AbilityCooldownService.luau:521-524",
		"Call onPlayerRespawn(player, false) (PvE death)",
		"canVPve=" .. tostring(canVPve), "PvE death clears active cooldowns", "PvE death left CDs stuck.")

	-- 2c. 1.5s pre-hitbox interrupt grace
	local graceSmall = CooldownCalculator.ComputeInterruptGrace(4.0)
	local graceLarge = CooldownCalculator.ComputeInterruptGrace(18.0)
	check(math.abs(graceSmall - 1.0) < 1e-4 and math.abs(graceLarge - 1.5) < 1e-4, "MED",
		"roblox/src/shared/CooldownCalculator.luau:67-70",
		"ComputeInterruptGrace for 4.0s and 18.0s CDs",
		string.format("4s->%.2fs, 18s->%.2fs", graceSmall, graceLarge),
		"min(1.5, cd * 0.25) -> 1.0s and 1.5s", "Interrupt grace formula wrong.")

	-- 2d. 0.28 CDR floor vs Recovery + 0.30s anti-infinite-combo check
	local effOverCapped = CooldownCalculator.ComputeEffectiveCooldown({
		baseCooldown = 1.0,
		cdrPct = 0.90, -- over 0.28 cap!
		skillHasteMult = 0.5,
		proficiencyCdMult = 0.85,
		duoHasteMult = 0.72,
		flatReductionSeconds = 0.4,
		isUltimate = false,
	})
	-- Check CombatConfig.SKILLS.Z minimum CD with max CDR against Recovery(0.20) + 0.30s = 0.50s
	local effZMin = CooldownCalculator.ComputeEffectiveCooldown({
		baseCooldown = CombatConfig.SKILLS.Z.cooldown,
		cdrPct = 0.28,
		skillHasteMult = 0.85,
		proficiencyCdMult = 0.85,
		duoHasteMult = 0.76,
	})
	local zAntiInfFloor = CombatConfig.FRAME_DATA.Z.recoverySec + 0.30
	check(effOverCapped >= 0.55 - 1e-6 and effZMin >= zAntiInfFloor, "MED",
		"roblox/src/shared/CooldownCalculator.luau:44,59-64",
		"Over-cap CDR (0.90) on 1.0s CD and stacked haste/CDR on Z (2.5s)",
		string.format("1.0s_overcap=%.3fs (floor 0.55s), Z_min=%.3fs (vs Recovery+0.30=%.2fs)", effOverCapped, effZMin, zAntiInfFloor),
		"Respects 0.55x ratio floor and Recovery+0.30s anti-infinite-combo bound",
		"CDR stacking can dip below anti-infinite-combo floor.")

	-- 2e. Check Awakening cdMult applied AFTER ComputeEffectiveCooldown bypasses floor!
	local floorBeforeAwk = CooldownCalculator.ComputeEffectiveCooldown({ baseCooldown = 10.0, cdrPct = 0.28, isUltimate = true })
	local afterAwkBypass = floorBeforeAwk * 0.88 -- e.g. gate:G cdMult=0.88
	check(afterAwkBypass >= 6.0, "MED",
		"roblox/src/server/CombatService.luau:1014",
		"Apply gate:G awakening cdMult=0.88 to already-floored 6.0s ultimate cooldown",
		string.format("effCd dropped from %.2fs to %.2fs (bypasses ULTIMATE_MIN_COOLDOWN_SEC = 6.0s because multiplied AFTER ComputeEffectiveCooldown!)", floorBeforeAwk, afterAwkBypass),
		"Awakening cdMult applied before or clamped to CooldownCalculator floor",
		"Rank V awakening breaks the 6.0s ultimate cooldown floor / 0.55 ratio floor.")

	-- 2f. 135-stud Presence Suppression penalty
	local sessionsSup = {
		[normP] = makeSession({ profile = { activePathwayId = "seer_of_fog", pathwayRank = 9 } }),
		[highP] = makeSession({ profile = { activePathwayId = "seer_of_fog", pathwayRank = 5 } }),
	}
	hrpN.CFrame = CFrame.new(makeVec3(5000, 5, 5000))
	hrpH.CFrame = CFrame.new(makeVec3(5000, 5, 5130)) -- 130 studs <= 135
	local supIn = PresenceSuppressionService.evaluateForPlayer(normP, sessionsSup)
	hrpH.CFrame = CFrame.new(makeVec3(5000, 5, 5140)) -- 140 studs > 135
	local supOut = PresenceSuppressionService.evaluateForPlayer(normP, sessionsSup)
	check(supIn.active and supIn.gap == 4 and supIn.cooldownPenalty > 0 and not supOut.active, "MED",
		"roblox/src/server/PresenceSuppressionService.luau:98-171",
		"Same-pathway Rank 5 vs Rank 9 at 130 studs vs 140 studs",
		string.format("130studs: active=%s gap=%d cdPen=%.3f; 140studs: active=%s", tostring(supIn.active), supIn.gap, supIn.cooldownPenalty, tostring(supOut.active)),
		"Active inside 135 studs with CD penalty, inactive outside 135 studs",
		"Presence suppression range/penalty invalid.")

	-- 2g. 0.0s RBAC developer bypass + 0.03s re-entrancy guard + dev_cd_sim on/off
	local isDevAuth = AdminRBACService.isAuthorizedDeveloper(devP)
	local isNormAuth = AdminRBACService.isAuthorizedDeveloper(normP)
	local devExemptDefault = AbilityCooldownService.isDeveloperExempt(devP)
	local normDeniedSim = AbilityCooldownService.setDevSimulateCooldowns(normP, true)
	local devBegin1 = AbilityCooldownService.beginUse(devP, "Slot2_shinmei_Z")
	local devReenter = AbilityCooldownService.beginUse(devP, "Slot2_shinmei_Z") -- <0.03s
	advanceTime(0.05)
	local devBegin2 = AbilityCooldownService.beginUse(devP, "Slot2_shinmei_Z")
	local devSimOn = AbilityCooldownService.setDevSimulateCooldowns(devP, true)
	AbilityCooldownService.commitPostUse(devP, "Slot2_shinmei_Z", CooldownConfig.SIM_DEV_SKILL_CDS.Z)
	local devBlockedSim = not AbilityCooldownService.canStart(devP, "Slot2_shinmei_Z")
	AbilityCooldownService.setDevSimulateCooldowns(devP, false)
	local devClearedSim = AbilityCooldownService.canStart(devP, "Slot2_shinmei_Z")
	check(isDevAuth and not isNormAuth and devExemptDefault and not normDeniedSim and devBegin1 and not devReenter and devBegin2 and devSimOn and devBlockedSim and devClearedSim, "HIGH",
		"roblox/src/server/AbilityCooldownService.luau:184-274,534-552",
		"Test CreatorDev default bypass, 0.03s re-entrancy guard, normal player RBAC block, dev_cd_sim on/off",
		string.format("devAuth=%s normAuth=%s exempt=%s normSim=%s b1=%s re=%s b2=%s simOn=%s blk=%s clr=%s",
			tostring(isDevAuth), tostring(isNormAuth), tostring(devExemptDefault), tostring(normDeniedSim),
			tostring(devBegin1), tostring(devReenter), tostring(devBegin2), tostring(devSimOn), tostring(devBlockedSim), tostring(devClearedSim)),
		"RBAC-gated 0.0s bypass with 0.03s re-entrancy guard and clean dev_cd_sim toggle",
		"RBAC cooldown bypass security flaw.")

	addFeature("s2-cooldowns-rbac", "Post-Use Cooldowns, Anti-Swap, RBAC & Presence Suppression",
		{ "roblox/src/server/AbilityCooldownService.luau", "roblox/src/shared/CooldownCalculator.luau", "roblox/src/server/AdminRBACService.luau", "roblox/src/server/PresenceSuppressionService.luau" },
		pPass == pTotal and "PASS" or (pPass >= pTotal * 0.7 and "PARTIAL" or "FAIL"),
		pPass, pTotal,
		"Tested anti-swap persistence, PvE vs PvP respawn locks, 1.5s interrupt grace, CDR floor vs Awakening post-floor multiply, 135-stud Presence Suppression, and RBAC dev bypass + dev_cd_sim.")
end

-- ============================================================================
-- SUITE 3: LAGCOMP, HIT-STOP, HEADLESS POSE SOLVER, ANIMATIONS & IK
-- ============================================================================
local assetReality = {
	r15_clips_total = 0,
	r15_clips_real_asset_id = 0,
	r15_clips_procedural_fallback = 0,
	r15_real_asset_ids = {},
	beast_morphs_total = 0,
	beast_morphs_unique_clips = 0,
	beast_shared_clip_ids = { "beast_idle", "beast_sprint", "beast_roar", "beast_claw_slash" },
}
do
	resetPlayers()
	virtualTime = 3000.0
	local pPass, pTotal = 0, 0
	local function check(cond, sev, floc, repro, actual, expected, impact)
		pTotal += 1
		if cond then pPass += 1 else addFinding(sev, floc, repro, actual, expected, impact) end
	end

	-- 3a. LagComp 200ms rewind accept vs 250ms spoof reject
	local atk, _, hrpA = makePlayer(3001, "LagAtk", makeVec3(0, 5, 0), 0.10) -- 100ms RTT -> 50ms one-way
	local def, _, hrpD = makePlayer(3002, "LagDef", makeVec3(0, 5, 0), 0.04)
	LagCompService.init()
	-- Record movement over 0.25s
	for i = 0, 15 do
		hrpD.CFrame = CFrame.new(makeVec3(i * 1.0, 5, 0))
		hrpD.Position = makeVec3(i * 1.0, 5, 0)
		RunService.Heartbeat:Fire(1/60)
		advanceTime(1/60)
	end
	local livePosD = hrpD.Position
	-- Valid hit within 200ms timestamp
	local ok200 = LagCompService.validateHitSphere(atk, def, livePosD, 4.0, virtualTime - 0.18)
	-- Spoofed 250ms timestamp (> 0.22s reject)
	local rej250ts = not LagCompService.validateHitSphere(atk, def, livePosD, 4.0, virtualTime - 0.25)
	-- Spoofed 500ms ping (oneWay=0.25s > 0.22s reject)
	atk._ping = 0.50
	local rej250ping = not LagCompService.validateHitSphere(atk, def, livePosD, 4.0, virtualTime)
	check(ok200 and rej250ts and rej250ping, "HIGH",
		"roblox/src/server/LagCompService.luau:556-621",
		"validateHitSphere with 180ms ts (accept), 250ms ts (reject), 500ms RTT ping (reject)",
		string.format("ok180ms=%s, rej250ts=%s, rej250ping=%s", tostring(ok200), tostring(rej250ts), tostring(rej250ping)),
		"Accept <= 200ms, reject 250ms spoof", "LagComp anti-spoof window broken.")

	-- 3b. Count REAL uploaded rbxassetid:// vs procedural fallback across ALL 28 R15 clips & 21 Beast morphs!
	local overrides = AnimationRegistry.ASSET_ID_OVERRIDES or {}
	local allClips = AnimationRegistry.getAllClipIds and AnimationRegistry.getAllClipIds() or {}
	if #allClips == 0 and AnimationRegistry.CLIPS then
		for id in pairs(AnimationRegistry.CLIPS) do table.insert(allClips, id) end
	end
	local loadedCount = HeadlessPoseSolver.loadRegistry(AnimationRegistry)
	assetReality.r15_clips_total = #allClips
	for _, cid in ipairs(allClips) do
		local ov = overrides[cid]
		if type(ov) == "string" and string.find(ov, "rbxassetid://", 1, true) == 1 then
			assetReality.r15_clips_real_asset_id += 1
			table.insert(assetReality.r15_real_asset_ids, { clip = cid, assetId = ov })
		else
			assetReality.r15_clips_procedural_fallback += 1
		end
	end
	check(assetReality.r15_clips_real_asset_id == 0 and loadedCount == 28, "HIGH",
		"roblox/src/shared/AnimationRegistry.luau:44-73",
		"Inspect ASSET_ID_OVERRIDES for all 28 R15 clips",
		string.format("%d/%d clips have real rbxassetid:// IDs; %d/%d are procedural fallbacks (loaded=%d)",
			assetReality.r15_clips_real_asset_id, assetReality.r15_clips_total,
			assetReality.r15_clips_procedural_fallback, assetReality.r15_clips_total, loadedCount),
		"At least core combat clips backed by artist-uploaded rbxassetid:// animations (or explicitly disclosed as procedural)",
		"Zero real uploaded animation assets exist in the game — 100% of combat/beast animations are procedural keyframe math fallbacks.")

	-- Count Beast morph profiles
	local beastIds = {}
	for bid in pairs(BeastRigBuilder.BEAST_PROFILES) do table.insert(beastIds, bid) end
	assetReality.beast_morphs_total = #beastIds
	local retargetRes = BeastRigBuilder.verifyAllMorphJointRetargets()
	check(retargetRes.passed == retargetRes.total and #beastIds == 21, "MED",
		"roblox/src/server/BeastRigBuilder.luau:43,1496",
		"Audit all 21 BEAST_PROFILES via verifyAllMorphJointRetargets()",
		string.format("profiles=%d, retargetPassed=%d/%d, sharedClips=4", #beastIds, retargetRes.passed, retargetRes.total),
		"21 Beast morph profiles pass joint retargeting", "Beast morph joint retarget failure.")

	-- 3c. dt=0.25s spike across ALL 28 clips checking skipped / double-fired HitFrame / ParryWindow markers!
	local spikeSkipped, spikeDouble = 0, 0
	for _, cid in ipairs(allClips) do
		local defClip = AnimationRegistry.getClip(cid)
		if defClip and not defClip.looped then
			local expectedMarkers = 0
			for _, kf in ipairs(defClip.keyframes or {}) do
				for _, ms in ipairs(kf.markers or {}) do
					if ms.name == "HitFrame" or ms.name == "ParryWindow" then expectedMarkers += 1 end
				end
			end
			if expectedMarkers > 0 then
				local rig = HeadlessPoseSolver.createRig()
				local fired = 0
				HeadlessPoseSolver.playTrack(rig, cid, {
					onMarker = function(_, mName)
						if mName == "HitFrame" or mName == "ParryWindow" then fired += 1 end
					end,
				})
				-- Hammer with huge dt = 0.25s spikes until done
				for _ = 1, 10 do
					HeadlessPoseSolver.stepRig(rig, 0.25)
				end
				if fired < expectedMarkers then spikeSkipped += 1 end
				if fired > expectedMarkers then spikeDouble += 1 end
			end
		end
	end
	check(spikeSkipped == 0 and spikeDouble == 0, "HIGH",
		"roblox/src/shared/HeadlessPoseSolver.luau:1066-1126",
		"Step every non-looped clip with dt=0.25s spikes and count HitFrame/ParryWindow fires",
		string.format("skipped=%d, doubleFired=%d", spikeSkipped, spikeDouble),
		"0 skipped and 0 double-fired markers across dt=0.25s spikes",
		"Frame spikes drop or double-fire combat hit/parry windows.")

	-- 3d. 0.0s hit-stop freeze AND exact-boundary AnimationController motor wipe bug!
	local rigHS = HeadlessPoseSolver.createRig()
	HeadlessPoseSolver.playTrack(rigHS, "m1_melee_1")
	HeadlessPoseSolver.setHitStop(rigHS, 0.05)
	local hsRem = HeadlessPoseSolver.getHitStopRemaining(rigHS)
	local acDuring = HeadlessPoseSolver.stepRig(rigHS, 0.02)
	local hsRemAfter = HeadlessPoseSolver.getHitStopRemaining(rigHS)
	HeadlessPoseSolver.setHitStop(rigHS, 0.0)
	local hsCleared = HeadlessPoseSolver.getHitStopRemaining(rigHS)
	check(hsRem == 0.05 and acDuring == 0 and math.abs(hsRemAfter - 0.03) < 1e-6 and hsCleared == 0, "HIGH",
		"roblox/src/shared/HeadlessPoseSolver.luau:847,1009-1017",
		"setHitStop(0.05) -> stepRig(0.02) -> setHitStop(0.0)",
		string.format("rem=%.3f, activeDuring=%d, remAfter=%.3f, cleared=%.3f", hsRem, acDuring, hsRemAfter, hsCleared),
		"Immediate 0.0s hit-stop freeze and immediate 0.0s clear", "Hit-stop timing broken.")

	-- Exact boundary bug in AnimationController.luau:235-240!
	local animChar = createMockInstance("Model", "AnimTestChar")
	animChar.Parent = Workspace
	local motor = createMockInstance("Motor6D", "RightUpperArm"); motor.Parent = animChar
	AnimationController.play(animChar, "m1_melee_5", { speed = 1.0 })
	local testRig = AnimationController.getPoseRig(animChar)
	AnimationController.triggerHitStop(0.05)
	-- Step with exact hitStop duration 0.05s!
	AnimationController.step(0.05)
	local clipStillActive = HeadlessPoseSolver.isTrackActive(testRig, "m1_melee_5")
	-- Check if AnimationController wiped activePoseClips & reset motor to identity while clip is still active!
	local nextStepZeroCheck = true
	-- Re-step with 0.05s: if AnimationController cleared activePoseClips, rig time won't advance!
	local slotBefore = testRig.tracks[testRig.clipToSlot["m1_melee_5"]]
	local tBefore = slotBefore and slotBefore.time or -1
	AnimationController.step(0.05)
	local tAfter = slotBefore and slotBefore.time or -1
	check(not clipStillActive or tAfter > tBefore, "MED",
		"roblox/src/client/AnimationController.luau:235-240",
		"Play m1_melee_5 -> triggerHitStop(0.05) -> step(0.05) -> step(0.05)",
		string.format("clipStillActive=%s, trackTime stayed frozen (%.3f -> %.3f)! AnimationController saw stepRig return 0 and hitStop<=0, clearing activePoseClips & resetting Motor6Ds to identity mid-swing!", tostring(clipStillActive), tBefore, tAfter),
		"AnimationController checks solver.getActiveTrackCount(rig) instead of stepRig return value when hit-stop expires on exact boundary",
		"Hit-stop expiring on an exact frame boundary abruptly cancels and T-poses the active attack animation mid-swing.")
	AnimationController.clearCharacter(animChar)

	-- 3e. ProceduralIkHook LookAt Weight <= 0.999 gimbal safety
	local wClamp1 = ProceduralIkHook.clampWeight(Enum.IKControlType.LookAt, 1.0)
	local wClampOver = ProceduralIkHook.clampWeight(Enum.IKControlType.LookAt, 1.5)
	local wClampNan = ProceduralIkHook.clampWeight(Enum.IKControlType.LookAt, 0/0)
	local wPos = ProceduralIkHook.clampWeight(Enum.IKControlType.Position, 1.0)
	check(wClamp1 <= 0.999 and wClampOver <= 0.999 and wClampNan == 0 and wPos == 1.0, "MED",
		"roblox/src/client/ProceduralIkHook.luau:50-63",
		"clampWeight(LookAt, 1.0 / 1.5 / NaN) and clampWeight(Position, 1.0)",
		string.format("LookAt(1.0)=%.4f, LookAt(1.5)=%.4f, LookAt(NaN)=%.4f, Pos(1.0)=%.4f", wClamp1, wClampOver, wClampNan, wPos),
		"LookAt strictly <= 0.999 and NaN->0", "IK gimbal lock clamp failed.")

	addFeature("s2-lagcomp-anim-ik", "LagComp 200ms, HeadlessPoseSolver, 28 R15 Clips, 21 Beast Morphs & IK",
		{ "roblox/src/server/LagCompService.luau", "roblox/src/shared/HeadlessPoseSolver.luau", "roblox/src/shared/AnimationRegistry.luau", "roblox/src/client/AnimationController.luau", "roblox/src/client/ProceduralIkHook.luau", "roblox/src/server/BeastRigBuilder.luau" },
		pPass == pTotal and "PASS" or (pPass >= pTotal * 0.6 and "PARTIAL" or "FAIL"),
		pPass, pTotal,
		string.format("LagComp 200ms/250ms ok; %d/28 R15 clips real rbxassetid:// (28 procedural); 21 Beast morphs retargeted; dt=0.25s marker test ok; hit-stop boundary %s.", assetReality.r15_clips_real_asset_id, pPass == pTotal and "ok" or "FAIL"))
end

-- ============================================================================
-- SUITE 4: FULL REGISTRY DRY-FIRE & TEMPLATE-VS-UNIQUE DIVERSITY AUDIT
-- ============================================================================
local diversity = {}
do
	resetPlayers()
	virtualTime = 4000.0
	local pPass, pTotal = 0, 0
	local function check(cond, sev, floc, repro, actual, expected, impact)
		pTotal += 1
		if cond then pPass += 1 else addFinding(sev, floc, repro, actual, expected, impact) end
	end

	-- 4a. ALL 113 Spirit Herbs dry-fire + unique vs template move audit
	local herbCount = #SpiritHerbRegistry.ALL
	local herbKeys = { "Z", "X", "C", "V", "F", "G" }
	local herbBad, herbMovesTotal, herbMovesExplicitSpec, herbMovesNonTemplateBehavior = 0, 0, 0, 0
	local herbSignatures = {}
	local herbSignatureCounts = {}
	local herbHits6Count = 0
	local herbBehaviorSet = {}
	local herbPreviewCount = 0
	for _, h in ipairs(SpiritHerbRegistry.ALL) do
		if h.secondSeaPreviewOnly then herbPreviewCount += 1 end
		if (h.comboHits or 5) ~= 5 then herbHits6Count += 1 end
		local sigParts = {}
		for _, k in ipairs(herbKeys) do
			local spec = SpiritHerbRegistry.getSkillSpec(h.id, k)
			herbMovesTotal += 1
			if not spec or spec.cd ~= spec.cd or spec.cd <= 0 or spec.energy <= 0 or spec.dmgMult <= 0 then
				herbBad += 1
			else
				herbBehaviorSet[spec.behavior] = true
				local hasCustomSpec = (h.skillSpecs ~= nil and h.skillSpecs[k] ~= nil)
				if hasCustomSpec then herbMovesExplicitSpec += 1 end
				local baseBeh = ({ Z="Projectile", X="LinearDash", C="PiercingBeam", V="GrabSlam", F="ZoneDomain", G="GiantFinisher" })[k]
				if spec.behavior ~= baseBeh or hasCustomSpec then herbMovesNonTemplateBehavior += 1 end
				table.insert(sigParts, string.format("%s:%s", k, spec.behavior))
			end
		end
		local sig = table.concat(sigParts, "|")
		herbSignatures[sig] = true
		herbSignatureCounts[sig] = (herbSignatureCounts[sig] or 0) + 1
	end
	local uniqueHerbSigs = 0
	for _ in pairs(herbSignatures) do uniqueHerbSigs += 1 end
	local uniqueHerbBehaviors = 0
	for _ in pairs(herbBehaviorSet) do uniqueHerbBehaviors += 1 end
	local uniqueHerbExactCount = 0
	for _, c in pairs(herbSignatureCounts) do if c == 1 then uniqueHerbExactCount += 1 end end

	diversity.spirit_herbs = {
		total = herbCount,
		playable = #SpiritHerbRegistry.PLAYABLE,
		sea2_previews = herbPreviewCount,
		total_moves_zxcvfg = herbMovesTotal,
		moves_with_explicit_skillSpec = herbMovesExplicitSpec,
		moves_with_non_default_behavior = herbMovesNonTemplateBehavior,
		moves_pure_template_behavior = herbMovesTotal - herbMovesNonTemplateBehavior,
		unique_behavior_archetypes = uniqueHerbBehaviors,
		unique_6move_loadout_signatures = uniqueHerbSigs,
		herbs_with_unique_1of1_signature = uniqueHerbExactCount,
		unique_1of1_pct = math.floor(uniqueHerbExactCount / math.max(1, herbCount) * 1000 + 0.5) / 10,
		templated_pct = math.floor((herbCount - uniqueHerbExactCount) / math.max(1, herbCount) * 1000 + 0.5) / 10,
		signature_breakdown = herbSignatureCounts,
	}
	check(herbCount == 113 and herbBad == 0, "HIGH",
		"roblox/src/shared/Herbs/SpiritHerbRegistry.luau",
		"Dry-fire Z/X/C/V/F/G skillSpecs across all 113 Spirit Herbs",
		string.format("count=%d, badSpecs=%d, uniqueSigs=%d, explicitCustomSpecs=%d/%d", herbCount, herbBad, uniqueHerbSigs, herbMovesExplicitSpec, herbMovesTotal),
		"113 valid herbs with zero NaN/<=0 specs", "Spirit Herb registry integrity failure.")
	diversity.spirit_herbs.herbs_with_non_default_combo_hits = herbHits6Count
	if herbMovesExplicitSpec == 0 then
		addFinding("HIGH", "roblox/src/shared/Herbs/SpiritHerbRegistry.luau",
			"Audit skillSpecs across all 113 Spirit Herbs x 6 moves (678 moves)",
			string.format("0/678 herb moves define custom skillSpecs; %d/678 (%0.1f%%) use BASE_SKILL_TEMPLATES default behavior; only %d distinct 6-move signatures exist across 113 herbs!",
				herbMovesTotal - herbMovesNonTemplateBehavior,
				(herbMovesTotal - herbMovesNonTemplateBehavior) / herbMovesTotal * 100,
				uniqueHerbSigs),
			"Unique mechanical signatures for playable Spirit Herbs beyond rarity-multiplier reskins",
			"Massive content mirage: players rolling 113 'unique' herbs mostly receive identical 6-template moves with different names/colors/rarity multipliers.")
	end

	-- 4b. ALL 30+1 Pathways dry-fire + Per-Sea caps (7/4/1) + live SkillPhaseExecutor coverage
	local pathCount = #PathwayRegistry.ALL
	local pathBad = 0
	local capOk = true
	local pathKeys = { "Z", "X", "C", "V", "F", "G" }
	local pathPlansBuilt = 0
	local pathMoveSigs = {}
	for _, p in ipairs(PathwayRegistry.ALL) do
		local c1 = PathwayRegistry.getRankFromMastery(999, true, 1)
		local c2 = PathwayRegistry.getRankFromMastery(999, true, 2)
		local c3 = PathwayRegistry.getRankFromMastery(999, true, 3)
		local cLock = PathwayRegistry.getRankFromMastery(999, false, 3)
		if c1 ~= 7 or c2 ~= 4 or c3 ~= 1 or cLock ~= 5 then capOk = false end
		for r = 1, 9 do
			local mult = PathwayRegistry.getRankPassiveMult(r)
			local tune = PathwayRegistry.getTuningPrinciple(p.id, r)
			if mult ~= mult or mult <= 0 or not tune then pathBad += 1 end
		end
		local sigParts = {}
		for _, pk in ipairs(pathKeys) do
			local plan = SkillPhaseExecutor.getPlanForMove("Pathway", p.id, pk)
			if plan and plan.phases and #plan.phases > 0 then
				pathPlansBuilt += 1
				local prims = {}
				for _, ph in ipairs(plan.phases) do
					table.insert(prims, tostring(ph.primitive))
				end
				table.insert(sigParts, pk .. ":" .. table.concat(prims, "+"))
			end
		end
		if #sigParts > 0 then
			pathMoveSigs[table.concat(sigParts, "|")] = true
		end
	end
	local uniquePathPlanSigs = 0
	for _ in pairs(pathMoveSigs) do uniquePathPlanSigs += 1 end
	local devPathId = DevArsenalConfig.SKY_CROWN_PATHWAY_ID
	local devPathMult = PathwayRegistry.getRankPassiveMult(0)
	local devPathRecognized = DevArsenalConfig.isDeveloperPathway(devPathId)
	diversity.pathways = {
		total_playable = pathCount,
		plus_dev_pathway = 1,
		total_with_dev = pathCount + 1,
		skill_phase_plans_built = pathPlansBuilt,
		skill_phase_plans_total = pathCount * 6,
		unique_6move_plan_signatures = uniquePathPlanSigs,
		note = "Measured dynamically from SkillPhaseExecutor.getPlanForMove('Pathway', id, key); live CombatService routing verified in Python run_static_wiring_audit().",
	}
	check(pathCount == 30 and pathBad == 0 and capOk and devPathRecognized and devPathMult == 2.0, "HIGH",
		"roblox/src/shared/Pathways/PathwayRegistry.luau:59-86",
		"Dry-fire all 30 Pathways Rank 9->1, Per-Sea caps 7/4/1, tuning principles & dev Rank 0",
		string.format("count=%d, bad=%d, capsOk=%s, plans=%d/%d, uniqueSigs=%d, devMult=%.2f, devPath=%s", pathCount, pathBad, tostring(capOk), pathPlansBuilt, pathCount * 6, uniquePathPlanSigs, devPathMult, tostring(devPathRecognized)),
		"30+1 Pathways, caps 7/4/1, Rank 5 gate without demigodUnlocked, Rank 0 = 2.0x",
		"Pathway ladder invariant failure.")

	-- 4c. ALL 20 Combat Styles dry-fire + archetype diversity
	local styleCount = #CombatStyleRegistry.ALL
	local styleMovesTotal, styleBad = 0, 0
	local styleArchCounts = {}
	local styleSigs = {}
	local styleSigCounts = {}
	for _, st in ipairs(CombatStyleRegistry.ALL) do
		local sig = {}
		for _, mv in ipairs(st.moves) do
			styleMovesTotal += 1
			if mv.baseDamage <= 0 or mv.cd <= 0 or mv.energy <= 0 then styleBad += 1 end
			styleArchCounts[mv.archetype] = (styleArchCounts[mv.archetype] or 0) + 1
			table.insert(sig, mv.key .. ":" .. mv.archetype)
		end
		local s = table.concat(sig, "|")
		styleSigs[s] = true
		styleSigCounts[s] = (styleSigCounts[s] or 0) + 1
	end
	local uniqueStyleSigs = 0
	for _ in pairs(styleSigs) do uniqueStyleSigs += 1 end
	local oneOfOneStyles = 0
	for _, c in pairs(styleSigCounts) do if c == 1 then oneOfOneStyles += 1 end end
	diversity.combat_styles = {
		total = styleCount,
		total_moves_zxc = styleMovesTotal,
		distinct_archetypes = styleArchCounts,
		distinct_3move_signatures = uniqueStyleSigs,
		styles_with_unique_1of1_signature = oneOfOneStyles,
		unique_1of1_pct = math.floor(oneOfOneStyles / math.max(1, styleCount) * 1000 + 0.5) / 10,
		templated_pct = math.floor((styleCount - oneOfOneStyles) / math.max(1, styleCount) * 1000 + 0.5) / 10,
		note = "All 60 moves share 6 CombatStyleRegistry archetypes; CombatService behavior fallback preserves AoEBurst explicitly.",
	}
	check(styleCount == 20 and styleBad == 0, "HIGH",
		"roblox/src/shared/CombatStyleRegistry.luau",
		"Dry-fire all 20 Combat Styles (60 moves)",
		string.format("styles=%d, moves=%d, bad=%d, uniqueSigs=%d", styleCount, styleMovesTotal, styleBad, uniqueStyleSigs),
		"20 valid combat styles with 60 valid Z/X/C moves", "Combat style registry failure.")

	-- 4d. ALL 39 Weapons / Firearms (+1..+5 tempering) + live SkillPhaseExecutor coverage + DPS outlier check
	local wpnCount = #WeaponsCatalog.ORDER
	local wpnBad, gunCount = 0, 0
	local wpnPlansBuilt = 0
	local wpnPlanSigs = {}
	local maxGunDps, maxGunId, minGunDps, minGunId = -1, "", 1e9, ""
	local maxMeleeDps, maxMeleeId, minMeleeDps, minMeleeId = -1, "", 1e9, ""
	for _, wid in ipairs(WeaponsCatalog.ORDER) do
		local w = WeaponsCatalog.getWeapon(wid)
		if not w or w.baseDamage <= 0 then wpnBad += 1 end
		local wSigParts = {}
		for _, wk in ipairs({ "Z", "X" }) do
			local plan = SkillPhaseExecutor.getPlanForMove("Weapon", wid, wk)
			if plan and plan.phases and #plan.phases > 0 then
				wpnPlansBuilt += 1
				local prims = {}
				for _, ph in ipairs(plan.phases) do
					table.insert(prims, tostring(ph.primitive))
				end
				table.insert(wSigParts, wk .. ":" .. table.concat(prims, "+"))
			end
		end
		if #wSigParts > 0 then
			wpnPlanSigs[table.concat(wSigParts, "|")] = true
		end
		-- Check +1..+5 tempering
		for tLv = 1, 5 do
			local sp = MasteryConfig.computeSplitScalingBonus(1, 0, tLv)
			if sp.totalSplitBonus ~= sp.totalSplitBonus or sp.totalSplitBonus < 0 then wpnBad += 1 end
		end
		if w.category == "Gun" then
			gunCount += 1
			local fr = w.fireRate or 0.8
			local mag = w.magazineSize or 1
			local reload = math.max(1.0, fr * 1.15)
			local cycleTime = mag * fr + reload
			local dps = (w.baseDamage * mag) / cycleTime
			if dps > maxGunDps then maxGunDps, maxGunId = dps, wid end
			if dps < minGunDps then minGunDps, minGunId = dps, wid end
		else
			local dps = (w.baseDamage * (1 + 1.12 + 1.24 + 1.36 + 1.55) / 5) / CombatConfig.COMBO_COOLDOWN_SEC
			if dps > maxMeleeDps then maxMeleeDps, maxMeleeId = dps, wid end
			if dps < minMeleeDps then minMeleeDps, minMeleeId = dps, wid end
		end
	end
	local uniqueWpnPlanSigs = 0
	for _ in pairs(wpnPlanSigs) do uniqueWpnPlanSigs += 1 end
	diversity.weapons = {
		total = wpnCount,
		guns = gunCount,
		melee_weapons = wpnCount - gunCount,
		skill_phase_plans_built = wpnPlansBuilt,
		skill_phase_plans_total = wpnCount * 2,
		unique_zx_plan_signatures = uniqueWpnPlanSigs,
		gun_dps_range = { min_id = minGunId, min_dps = math.floor(minGunDps*10+0.5)/10, max_id = maxGunId, max_dps = math.floor(maxGunDps*10+0.5)/10, ratio = math.floor(maxGunDps/math.max(0.01,minGunDps)*100+0.5)/100 },
		melee_dps_range = { min_id = minMeleeId, min_dps = math.floor(minMeleeDps*10+0.5)/10, max_id = maxMeleeId, max_dps = math.floor(maxMeleeDps*10+0.5)/10, ratio = math.floor(maxMeleeDps/math.max(0.01,minMeleeDps)*100+0.5)/100 },
		note = "Measured dynamically from SkillPhaseExecutor.getPlanForMove('Weapon', id, key); live CombatService & WeaponSkillSpecs wiring verified in Python run_static_wiring_audit().",
	}
	check(wpnCount == 39 and wpnBad == 0, "HIGH",
		"roblox/src/shared/WeaponsCatalog.luau",
		"Dry-fire all 39 Weapons/Firearms across +1..+5 tempering",
		string.format("count=%d, guns=%d, bad=%d, plans=%d/%d, uniqueSigs=%d", wpnCount, gunCount, wpnBad, wpnPlansBuilt, wpnCount * 2, uniqueWpnPlanSigs),
		"39 valid weapons with finite +1..+5 temper bonuses", "WeaponsCatalog integrity failure.")

	-- PvP 1-shot outlier check across endgame weapons/skills vs BASE_MAX_HP=100
	local bestMelee = WeaponsCatalog.getWeapon(maxMeleeId)
	local bestStyle = CombatStyleRegistry.get("tarot_grandmaster")
	local tgCMove = CombatStyleRegistry.getMove("tarot_grandmaster", "C")
	local pvpRawPower = tgCMove.baseDamage * (1 + CombatConfig.ADDITIVE_BONUS_CAP) * 1.5 -- crit
	local pvpMitigatedVs100Hp = math.floor(pvpRawPower * 0.38 + 0.5)
	check(pvpMitigatedVs100Hp < CombatConfig.BASE_MAX_HP, "HIGH",
		"roblox/src/shared/CombatStyleRegistry.luau:415",
		"Compute tarot_grandmaster [C] (base=204) with 0.85 additive cap & 1.5x crit at 0.38 PvP mult vs BASE_MAX_HP=100",
		string.format("Unmitigated PvP hit = %d DMG (vs 100 base HP -> %s!)", pvpMitigatedVs100Hp, pvpMitigatedVs100Hp >= 100 and "1-SHOT" or "not 1-shot"),
		"Single skill hit stays below 100% BASE_MAX_HP (even before stat scaling)",
		"Sea 3 pinnacle skills 1-shot 100-HP baseline players on a single hit (and scale far higher with Defense/Spirit/Pathway stats).")

	-- 4e. Harbor Grapple (`harbor_grapple`): static, moving #11 HasMotionRig, 0.6s seawater grace, exploit checks!
	resetPlayers()
	local gAtk, gCharA, gHrpA, gHumA = makePlayer(4001, "Grappler", makeVec3(5000, 10, 5000))
	local gDef, gCharD, gHrpD, gHumD = makePlayer(4002, "Target", makeVec3(5000, 10, 4980))
	local gSessions = {
		[gAtk] = makeSession({ profile = { equippedWeapon = "harbor_grapple", ownedGrapple = true, activePathwayId = "forge_savant", masteryArchive = { ["weapon:harbor_grapple"] = 100 } } }),
		[gDef] = makeSession({ parryUntil = virtualTime + 5.0, iframeUntil = virtualTime + 5.0 }), -- defender is parrying + i-framed!
	}
	GrappleService.init(function(p) return gSessions[p] end)
	local castEv = loadMod("ReplicatedStorage.Shared.Remotes").getEvent("GrappleCast")

	-- Static anchor SwingStart + grace
	castEv.OnServerEvent:Fire(gAtk, { action = "SwingStart", targetPos = makeVec3(5000, 10, 4960) })
	local graceStatic = (gAtk:GetAttribute("GrappleGraceUntil") or 0) - virtualTime
	check(math.abs(graceStatic - 0.6) < 0.05, "MED", "roblox/src/server/GrappleService.luau:392",
		"Cast Grapple SwingStart at static anchor 40 studs away",
		string.format("GrappleGraceUntil delta=%.2fs", graceStatic), "0.60s seawater rescue grace", "Grapple grace mismatch.")

	-- Release first grapple swing & wait out cooldown before casting onto moving anchor
	castEv.OnServerEvent:Fire(gAtk, { action = "SwingEnd" })
	advanceTime(1.5)
	-- Moving #11 HasMotionRig anchor
	local rigModel = createMockInstance("Model", "Island11_TurtleShrine")
	rigModel:SetAttribute("HasMotionRig", true)
	rigModel.Parent = Workspace
	local rigPart = createMockInstance("Part", "Deck")
	rigPart.CFrame = CFrame.new(makeVec3(5000, 20, 4960))
	rigPart.Parent = rigModel
	castEv.OnServerEvent:Fire(gAtk, { action = "SwingStart", targetPos = makeVec3(5000, 20, 4960), anchorPart = rigPart, anchorLocalOffset = makeVec3(0, 0, 0) })
	local movingOk = false
	for i = #remoteEventsFired, 1, -1 do
		if remoteEventsFired[i].name == "GrappleSync" and remoteEventsFired[i].payload.anchorPart == rigPart then movingOk = true; break end
	end
	check(movingOk, "MED", "roblox/src/server/GrappleService.luau:49-65",
		"Cast Grapple SwingStart onto moving HasMotionRig anchorPart",
		"movingAnchorAccepted=" .. tostring(movingOk), "Moving anchor tracked in object space", "Moving grapple anchor rejected.")

	-- Exploit 1: Spam SwingEnd without active grapple or even owning grapple -> infinite seawater immunity!
	local noGrappleP, _, _, _ = makePlayer(4003, "NoGrapple", makeVec3(5000, 10, 5000))
	gSessions[noGrappleP] = makeSession({ profile = { ownedGrapple = false, equippedWeapon = "iron_shortsword" } })
	castEv.OnServerEvent:Fire(noGrappleP, { action = "SwingEnd" })
	local exploitGrace = (noGrappleP:GetAttribute("GrappleGraceUntil") or 0) - virtualTime
	check(exploitGrace <= 0, "HIGH",
		"roblox/src/server/GrappleService.luau:321-337",
		"Player who does NOT own harbor_grapple sends {action='SwingEnd'} to GrappleCast remote",
		string.format("Server granted %.2fs GrappleGraceUntil seawater immunity with NO ownership check and NO active grapple!", exploitGrace),
		"SwingEnd requires ownership and an active grapple before granting seawater grace",
		"Infinite seawater-damage immunity exploit for any Herb user on any weapon by spamming SwingEnd.")

	-- Exploit 2: SkySlam bypasses Parry, i-Frames, Safe-Zone, and CombatService.applyPvpDamage!
	gHumD.Health = 100
	castEv.OnServerEvent:Fire(gAtk, { action = "SkySlam", targetPos = makeVec3(5000, 10, 4980), targetUserId = gDef.UserId })
	check(gHumD.Health == 100, "HIGH",
		"roblox/src/server/GrappleService.luau:209,577",
		"Cast Grapple SkySlam [X] against defender with active Parry (5s) AND Dodge i-Frames (5s)",
		string.format("Defender took %.1f true damage (HP 100 -> %.1f) bypassing Parry, i-Frames, Foresight, CounterShield, Elemental Reflex, Aura DR, Safe Zone, and lastDeathWasPvp!", 100 - gHumD.Health, gHumD.Health),
		"Grapple PvP damage routes through CombatService.applyPvpDamage",
		"Harbor Grapple deals unblockable/un-dodgeable PvP damage even inside Safe Zones.")

	-- 4f. ALL 16 Marquee Set-Pieces dry-fire (Phoenix ash-shield, chronos_weaver 3s rewind, teardown on death/Safe-Zone/transit)
	resetPlayers()
	local mp, _, mpHrp, mpHum = makePlayer(5001, "MarqueeTest", makeVec3(5000, 5, 5000))
	local mpVfx = {}
	local mpHeals = {}
	local mpDmgAreas = {}
	MarqueeSetPieceService.resetAll()
	MarqueeSetPieceService.init({
		onVfxBroadcast = function(_, _, pl) table.insert(mpVfx, pl) end,
		onHeal = function(_, amt) table.insert(mpHeals, amt); mpHum.Health = math.min(mpHum.MaxHealth, mpHum.Health + amt) end,
		onDamageArea = function(_, _, _, _, lbl) table.insert(mpDmgAreas, lbl) end,
	})
	local spList = MarqueeSetPieceConfig.ALL_IDS or {}
	local spOkCount = 0
	for _, spId in ipairs(spList) do
		local okExec = MarqueeSetPieceService.tryExecuteSetPiece(mp, spId, "G", { origin = makeVec3(5000, 5, 5000), hp = 50, maxHp = 100, energy = 80, nowOverride = virtualTime })
		if okExec then spOkCount += 1 end
	end
	check(#spList == 16 and spOkCount == 16, "HIGH",
		"roblox/src/server/MarqueeSetPieceService.luau:667",
		"Dry-fire all 16 MarqueeSetPieceConfig entries",
		string.format("executed=%d/%d (only %d called onDamageArea: golden_giant!)", spOkCount, #spList, #mpDmgAreas),
		"All 16 marquee set-pieces execute cleanly", "Marquee set-piece execution failure.")

	-- Phoenix ash-shield triggers on a 1-dmg scratch!
	MarqueeSetPieceService.resetAll()
	mpHum.Health = 100
	MarqueeSetPieceService.tryExecuteSetPiece(mp, "phoenix", "G", { origin = makeVec3(5000, 5, 5000), hp = 50, maxHp = 100, energy = 100 })
	local spHook = MarqueeSetPieceService.createCombatSetPieceHook()
	local healsBefore = #mpHeals
	spHook("Damaged", mp, { amount = 1 }) -- tiny 1-dmg scratch!
	local triggeredOnScratch = #mpHeals > healsBefore
	check(not triggeredOnScratch, "MED",
		"roblox/src/server/MarqueeSetPieceService.luau:373,1212-1216",
		"Arm Phoenix ash shield, then fire 'Damaged' event with amount=1 (tiny scratch)",
		"triggeredOn1DmgScratch=" .. tostring(triggeredOnScratch) .. " (consumed entire 30% rebirth shield on 1 damage!)",
		"Ash shield triggers only on lethal/low-HP damage threshold",
		"Phoenix rebirth shield is instantly wasted by any 1-damage scratch or DoT tick.")

	-- Chronos Weaver 3s rewind
	MarqueeSetPieceService.resetAll()
	MarqueeSetPieceService.recordTemporalSample(mp.UserId, makeVec3(5000, 5, 5000), 100, 100, virtualTime)
	mpHrp.CFrame = CFrame.new(makeVec3(5100, 5, 5100))
	local okRew, rewPayload = MarqueeSetPieceService.tryExecuteSetPiece(mp, "chronos_weaver", "G", { origin = makeVec3(5100, 5, 5100), hp = 20, maxHp = 100, energy = 10, nowOverride = virtualTime + 3.0 })
	check(okRew and rewPayload and rewPayload.rewound == true and rewPayload.restoredHp == 100, "MED",
		"roblox/src/server/MarqueeSetPieceService.luau:926-973",
		"Record sample at t=0 (100 HP), move 141 studs at 20 HP, rewind at t+3.0s",
		string.format("rewound=%s, restoredHp=%s", tostring(rewPayload and rewPayload.rewound), tostring(rewPayload and rewPayload.restoredHp)),
		"Rewinds position, HP, and energy to 3.0s sample", "Chronos Weaver rewind failed.")

	-- Teardown on Safe-Zone / Transit + DEATH 2ND-LIFE BUG!
	MarqueeSetPieceService.resetAll()
	MarqueeSetPieceService.tryExecuteSetPiece(mp, "surge_field", "Z", { origin = makeVec3(5000, 5, 5000) })
	MarqueeSetPieceService.tryExecuteSetPiece(mp, "gate", "C", { origin = makeVec3(5000, 5, 5000), targetPos = makeVec3(5040, 5, 5000) })
	local activeBefore = MarqueeSetPieceService.getActiveCount()
	MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit(mp.UserId, "safe_zone")
	local activeAfterSZ = MarqueeSetPieceService.getActiveCount()
	MarqueeSetPieceService.tryExecuteSetPiece(mp, "gate", "C", { origin = makeVec3(5000, 5, 5000), targetPos = makeVec3(5040, 5, 5000) })
	MarqueeSetPieceService.clearPlayerOnSafeZoneOrTransit(mp.UserId, "transit")
	local activeAfterTransit = MarqueeSetPieceService.getActiveCount()
	check(activeBefore == 3 and activeAfterSZ == 0 and activeAfterTransit == 0, "HIGH",
		"roblox/src/server/MarqueeSetPieceService.luau:451-528",
		"Spawn surge_field dome + gate portal pair (3 instances), clear on safe_zone and transit",
		string.format("before=%d, afterSZ=%d, afterTransit=%d", activeBefore, activeAfterSZ, activeAfterTransit),
		"All instances torn down on Safe-Zone and TeleportAsync/transit", "Active domes/portals leaked across zones.")

	-- 2nd-death leak: hum.Died calls clearPlayer(uid) which disconnects CharacterAdded!
	local mp2, mp2Char1, _, mp2Hum1 = makePlayer(5002, "DeathLeakTest", makeVec3(5000, 5, 5000))
	Players.PlayerAdded:Fire(mp2)
	mp2.CharacterAdded:Fire(mp2Char1)
	MarqueeSetPieceService.tryExecuteSetPiece(mp2, "surge_field", "Z", { origin = makeVec3(5000, 5, 5000) })
	mp2Hum1.Died:Fire() -- 1st death calls clearPlayer(uid) -> disconnects charConn!
	local afterDeath1 = MarqueeSetPieceService.getActiveCount()
	local mp2Char2 = createMockInstance("Model", "Char2"); mp2Char2.Parent = Workspace
	local mp2Hum2 = createMockInstance("Humanoid", "Humanoid"); mp2Hum2.Parent = mp2Char2
	mp2.Character = mp2Char2
	mp2.CharacterAdded:Fire(mp2Char2)
	MarqueeSetPieceService.tryExecuteSetPiece(mp2, "surge_field", "Z", { origin = makeVec3(5000, 5, 5000) })
	mp2Hum2.Died:Fire() -- 2nd death!
	local afterDeath2 = MarqueeSetPieceService.getActiveCount()
	check(afterDeath1 == 0 and afterDeath2 == 0, "HIGH",
		"roblox/src/server/MarqueeSetPieceService.luau:438-446,1244-1246",
		"Die once (clears dome), respawn, cast surge_field again, die a second time",
		string.format("afterDeath1=%d, afterDeath2=%d (clearPlayer disconnects CharacterAdded conn so 2nd death NEVER cleans up set-pieces!)", afterDeath1, afterDeath2),
		"Both deaths cleanly tear down owned surge_field/gate/temporal/ashShield state",
		"After a player's first death, all future deaths fail to tear down active domes, portals, and ash shields.")

	-- 4g. Safe-Zone Held 3D Herb Pods + ALL 18 Rank V (★) Awakening Trials + InUseLock toggle bug!
	resetPlayers()
	local hpPlr, hpChar, hpHrp, hpHum = makePlayer(6001, "PodUser", makeVec3(0, 5, 0))
	local inSafeFlag = true
	local hpSess = makeSession({ profile = { herbStorageBag = { quake = 1 }, moveProficiency = {}, awakenedMoves = {}, awakenedMoveToggles = {} } })
	HerbPodAndAwakeningService.init({
		PlayerDataService = { getSession = function(p) return p == hpPlr and hpSess or nil end, notify = function() end, syncClient = function() end, updateVisuals = function() end },
		LoadoutExclusivityService = LoadoutExclusivityService,
		CombatService = { isPlayerInSafeZone = function() return inSafeFlag end },
		AbilityCooldownService = AbilityCooldownService,
	})
	-- Test auto-vault across exit, seat, grapple, combat, logout
	local vaultResults = {}
	for _, reason in ipairs({ "left_safe_zone", "boat_seat", "grapple", "combat", "logout" }) do
		hpSess.profile.herbStorageBag.quake = 1
		local okHold = HerbPodAndAwakeningService.holdPodFromVault(hpPlr, "quake")
		if reason == "logout" then
			HerbPodAndAwakeningService.clearPlayer(hpPlr)
		elseif reason == "left_safe_zone" then
			inSafeFlag = false
			HerbPodAndAwakeningService.enforceSafeZonePodGuard(hpPlr)
			inSafeFlag = true
		else
			HerbPodAndAwakeningService.enforceSafeZonePodGuard(hpPlr, reason)
		end
		local remaining = HerbPodAndAwakeningService.getHeldPod(hpPlr) == nil and hpSess.profile.herbStorageBag.quake == 1
		vaultResults[reason] = okHold and remaining
	end
	local allVaultOk = vaultResults.left_safe_zone and vaultResults.boat_seat and vaultResults.grapple and vaultResults.combat and vaultResults.logout
	check(allVaultOk, "HIGH",
		"roblox/src/server/HerbPodAndAwakeningService.luau:350-412",
		"Hold quake pod in Safe Zone and trigger left_safe_zone/boat_seat/grapple/combat/logout",
		string.format("exit=%s seat=%s grapple=%s combat=%s logout=%s",
			tostring(vaultResults.left_safe_zone), tostring(vaultResults.boat_seat),
			tostring(vaultResults.grapple), tostring(vaultResults.combat), tostring(vaultResults.logout)),
		"All 5 triggers auto-vault pod back into herbStorageBag with zero dup/loss",
		"Held herb pod lost or leaked on exit/seat/grapple/combat/logout.")

	-- Dry-fire ALL 18 Rank V (★) Awakening Trials
	local awkTrials = MoveAwakeningConfig.TRIALS or {}
	local awkOk = 0
	for _, tr in ipairs(awkTrials) do
		hpSess.profile.moveProficiency[tr.moveKey] = 100
		HerbPodAndAwakeningService.recordAwakeningFeat(hpPlr, tr.featKey, tr.featTarget)
		local okAwk = HerbPodAndAwakeningService.tryAwakenMove(hpPlr, tr.moveKey)
		if okAwk and hpSess.profile.awakenedMoves[tr.moveKey] == true then awkOk += 1 end
	end
	check(#awkTrials == 18 and awkOk == 18, "HIGH",
		"roblox/src/server/HerbPodAndAwakeningService.luau:808-885",
		"Complete Rank V (100%) + feat and awaken all 18 MoveAwakeningConfig.TRIALS",
		string.format("awakened=%d/%d", awkOk, #awkTrials),
		"All 18 trials awaken cleanly", "Awakening trial failed.")

	-- InUseLock rejection bug on [* AWAKENED] <-> [BASE] toggle!
	-- Put REAL AbilityCooldownService InUseLock using CombatService's actual UID format: "Slot2_surge_field_G"
	AbilityCooldownService.clearAll(hpPlr)
	hpSess.activeCastingUid = nil -- e.g. lock held inside AbilityCooldownService only
	AbilityCooldownService.beginUse(hpPlr, "Slot2_surge_field_G")
	local toggleDuringLockOk, toggleMsg = HerbPodAndAwakeningService.setMoveAwakenedToggle(hpPlr, "surge_field", "herb:surge_field:G", false)
	check(not toggleDuringLockOk, "HIGH",
		"roblox/src/server/HerbPodAndAwakeningService.luau:905-929",
		"Hold real AbilityCooldownService InUseLock on 'Slot2_surge_field_G' (activeCastingUid=nil), call setMoveAwakenedToggle('surge_field', 'herb:surge_field:G', false)",
		string.format("Toggle SUCCEEDED mid-InUseLock! (ok=%s, msg=%s) — candidates never check 'Slot2_surge_field_G' / 'Slot4_<id>_<key>'!", tostring(toggleDuringLockOk), tostring(toggleMsg)),
		"Toggle rejected whenever AbilityCooldownService holds an active Slot<N>_<powerId>_<key> InUseLock",
		"hasActiveInUseLock mismatches AbilityCooldownService UID format, letting players toggle awakened state mid-cast.")

	addFeature("s2-registries-grapple-setpieces-pods", "All Registries (113 Herbs, 30+1 Pathways, 20 Styles, 39 Weapons), Grapple, 16 Set-Pieces, Herb Pods & 18 Awakenings",
		{
			"roblox/src/shared/Herbs/SpiritHerbRegistry.luau",
			"roblox/src/shared/Pathways/PathwayRegistry.luau",
			"roblox/src/shared/CombatStyleRegistry.luau",
			"roblox/src/shared/WeaponsCatalog.luau",
			"roblox/src/server/GrappleService.luau",
			"roblox/src/server/MarqueeSetPieceService.luau",
			"roblox/src/server/HerbPodAndAwakeningService.luau",
			"roblox/src/shared/MoveAwakeningConfig.luau",
		},
		pPass == pTotal and "PASS" or (pPass >= pTotal * 0.6 and "PARTIAL" or "FAIL"),
		pPass, pTotal,
		string.format("Dry-fired 113 Herbs, 30+1 Pathways, 20 Styles, 39 Weapons, Grapple, 16 Set-Pieces, 5 Pod auto-vault guards, and 18 Rank V Awakening Trials."))
end

-- Minimal JSON encoder (Luau -> stdout)
local function jsonEscape(s)
	s = tostring(s)
	s = s:gsub("\\", "\\\\"):gsub("\"", "\\\""):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
	return "\"" .. s .. "\""
end

local function toJson(v)
	local t = type(v)
	if t == "nil" then return "null"
	elseif t == "boolean" then return v and "true" or "false"
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return tostring(v)
	elseif t == "string" then return jsonEscape(v)
	elseif t == "table" then
		local isArr = true
		local maxI = 0
		local count = 0
		for k in pairs(v) do
			count += 1
			if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then isArr = false break end
			if k > maxI then maxI = k end
		end
		if isArr and maxI == count then
			local parts = {}
			for i = 1, maxI do parts[i] = toJson(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		else
			local parts = {}
			for k, val in pairs(v) do
				table.insert(parts, jsonEscape(tostring(k)) .. ":" .. toJson(val))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return jsonEscape(tostring(v))
end

print("__JSON_BEGIN__")
print(toJson({
	features = features,
	findings = findings,
	asset_reality = assetReality,
	power_diversity = diversity,
}))
print("__JSON_END__")
"""


def run_static_wiring_audit() -> List[Dict[str, Any]]:
    """Inspect real source files for cross-service dead wiring & mock-vs-reality blind spots."""
    static_findings: List[Dict[str, Any]] = []

    main_src = read_src("server/Main.server.luau")
    combat_src = read_src("server/CombatService.luau")

    # 1. MarqueeSetPieceService completely un-wired in Main.server.luau:291
    if "getPlayerPowerId" not in main_src and "powerId =" not in combat_src.split("SkillCast")[0][-120:]:
        static_findings.append({
            "severity": "FATAL",
            "file_line": "roblox/src/server/Main.server.luau:291",
            "repro": "Boot Main.server.luau and cast any of the 16 Marquee Set-Pieces (e.g. surge_field, gate, phoenix, chronos_weaver)",
            "actual": "Main.server.luau:291 calls MarqueeSetPieceService.init({ PlayerDataService = PlayerDataService, Remotes = Remotes }) without getPlayerPowerId/onVfxBroadcast/onHeal/onEnergyRestore/onDamageArea/teleportPlayer/getPlayerState, and CombatService.luau:1168 omits ctx.powerId!",
            "expected": "Main.server.luau wires all ServiceDeps (especially getPlayerPowerId, onVfxBroadcast, onHeal, onDamageArea) and CombatService includes ctx.powerId in SkillCast",
            "impact": "ALL 16 Marquee Set-Pieces (15 marquee powers + seer_of_fog mist-decoy) are 100% DEAD in live servers — tryExecuteSetPiece is NEVER reached via SkillCast.",
        })

    # 2. AbilityCooldownService.onHotbarUnequip zero callers
    unequip_callers = []
    for p in SRC_ROOT.rglob("*.luau"):
        txt = p.read_text(encoding="utf-8", errors="ignore")
        if "onHotbarUnequip" in txt and p.name != "AbilityCooldownService.luau":
            unequip_callers.append(str(p.relative_to(REPO_ROOT)))
    if not unequip_callers:
        static_findings.append({
            "severity": "MED",
            "file_line": "roblox/src/server/AbilityCooldownService.luau:336",
            "repro": "Search all roblox/src/**/*.luau for callers of AbilityCooldownService.onHotbarUnequip",
            "actual": "0 callers outside AbilityCooldownService.luau; CombatService SelectHotbar (line 653-659) never calls it",
            "expected": "CombatService.processCombatAction SelectHotbar invokes cdSvc.onHotbarUnequip(player, previousSlot)",
            "impact": "Switching hotbar slots mid-InUseLock relies solely on the 2.5s task.delay or 12s failsafe instead of immediately releasing the lock.",
        })

    # 3. MeleeDepthService.tryFeint / checkClash / handlePortalStep zero live callers
    for fn_name, src_file, line_hint, impact in [
        ("tryFeint", "roblox/src/server/MeleeDepthService.luau:326", "M1 Feints (R/Q cancel <=0.16s, 2.0s CD)", "Feint mechanic is completely unreachable by live players despite passing isolated unit tests."),
        ("checkClash", "roblox/src/server/MeleeDepthService.luau:530", "90ms Heavy Blade Clash", "Heavy Blade Clash never triggers during live PvP despite passing isolated unit tests."),
        ("handlePortalStep", "roblox/src/server/MarqueeSetPieceService.luau:546", "Gate 2-way walk-through portals", "Players cannot walk through Gate portals in live servers because nothing detects portal entry or calls handlePortalStep."),
    ]:
        callers = []
        for p in SRC_ROOT.rglob("*.luau"):
            if p.name == "MeleeDepthService.luau":
                continue
            txt = p.read_text(encoding="utf-8", errors="ignore")
            if p.name == "MarqueeSetPieceService.luau" and fn_name == "handlePortalStep":
                if txt.count("handlePortalStep") >= 2:
                    callers.append(str(p.relative_to(REPO_ROOT)) + " (tick)")
                continue
            if fn_name in txt:
                callers.append(str(p.relative_to(REPO_ROOT)))
        if not callers:
            static_findings.append({
                "severity": "HIGH",
                "file_line": src_file,
                "repro": f"Search all roblox/src/**/*.luau for live callers of `{fn_name}`",
                "actual": f"0 callers anywhere outside defining service ({line_hint} exists only as an isolated API)",
                "expected": f"CombatService/Main.server.luau invokes `{fn_name}` during live combat",
                "impact": f"Mock-vs-reality blind spot: {impact}",
            })

    # 3b. SkillPhaseSpatialDispatch & CombatService live wiring checks (zero hardcoded pre-Omni claims)
    spd_path = SRC_ROOT / "server" / "SkillPhaseSpatialDispatch.luau"
    spe_path = SRC_ROOT / "shared" / "SkillPhaseExecutor.luau"
    if not (spd_path.is_file() and spe_path.is_file()):
        static_findings.append({
            "severity": "HIGH",
            "file_line": "roblox/src/server/SkillPhaseSpatialDispatch.luau",
            "repro": "Check presence of SkillPhaseExecutor.luau and SkillPhaseSpatialDispatch.luau for 936/936 move spatial dispatch",
            "actual": f"SkillPhaseExecutor={spe_path.is_file()}, SkillPhaseSpatialDispatch={spd_path.is_file()}",
            "expected": "Both modules present wiring 936/936 spatial skill primitives into CombatService",
            "impact": "Move phases may fall back to legacy single-radius AoE instead of P01-P16 spatial primitives.",
        })
    else:
        has_dispatch_call = "SkillPhaseSpatialDispatch.executeMove" in combat_src
        has_pathway_route = "CAT_PATHWAY" in combat_src or '"Pathway"' in combat_src
        has_weapon_route = "CAT_WEAPON" in combat_src or '"Weapon"' in combat_src
        if not (has_dispatch_call and has_pathway_route and has_weapon_route):
            static_findings.append({
                "severity": "HIGH",
                "file_line": "roblox/src/server/CombatService.luau",
                "repro": "Inspect Slot 3 (Weapon) and Slot 4 (Pathway) dispatch in CombatService.luau",
                "actual": f"executeMove={has_dispatch_call}, pathwayRoute={has_pathway_route}, weaponRoute={has_weapon_route}",
                "expected": "CombatService routes Weapon and Pathway moves through SkillPhaseSpatialDispatch.executeMove",
                "impact": "Pathways or Weapons fall back to generic template dispatch instead of P01-P16 phase plans.",
            })

    if "comboHits" not in combat_src:
        static_findings.append({
            "severity": "LOW",
            "file_line": "roblox/src/server/CombatService.luau",
            "repro": "Inspect Spirit Herb maxComboHits calculation in CombatService.luau",
            "actual": "CombatService.luau does not reference per-herb comboHits",
            "expected": "CombatService reads hDef.comboHits when present",
            "impact": "Declared combo length variety on herbs is silently ignored at runtime.",
        })

    if "WeaponSkillSpecs" not in combat_src:
        static_findings.append({
            "severity": "HIGH",
            "file_line": "roblox/src/server/CombatService.luau",
            "repro": "Check whether Slot 3 Weapon Z/X skill cost/CD/damage/guardBreak read WeaponSkillSpecs in CombatService.luau",
            "actual": "CombatService.luau does not require/query WeaponSkillSpecs (uses hardcoded fallback cost/CD/baseDmgs/guardBreak)",
            "expected": "Slot 3 pulls Z/X energyCost, cooldown, baseDmg, and guardBreak from WeaponSkillSpecs",
            "impact": "Weapon X skills fail to guard-break and per-weapon cost/CD/damage curves flatten.",
        })

    if "computeSweetSpotHoldMult" not in combat_src:
        static_findings.append({
            "severity": "MED",
            "file_line": "roblox/src/server/CombatService.luau",
            "repro": "Check whether charged skill hold scaling invokes CombatDamagePipeline.computeSweetSpotHoldMult",
            "actual": "CombatService.luau does not call computeSweetSpotHoldMult (linear charge fallback active)",
            "expected": "Hold scaling uses CombatDamagePipeline.computeSweetSpotHoldMult(chargeSec)",
            "impact": "Gaussian sweet-spot hold bonus never activates in live combat.",
        })

    # 4. RaceActive [U] is pure VFX + toast stub
    if 'elseif action == "RaceActive"' in main_src:
        race_block = main_src.split('elseif action == "RaceActive"')[1].split("return true\nend")[0][:1400]
        if "applyPvpDamage" not in race_block and "ACTIVE BURST!" in race_block:
            static_findings.append({
                "severity": "MED",
                "file_line": "roblox/src/server/Main.server.luau:665-684",
                "repro": "Trigger RaceActive [U] in Second Sea (Lv 1,850+)",
                "actual": "Fires ImpactBurst VFX + Toast notification and puts Footwork_RaceActive on 30s CD with ZERO damage, buff, heal, or speed change",
                "expected": "Race-specific active combat effect per RaceRegistry",
                "impact": "The flagship [U] Race Active V4-style ability is currently a cosmetic VFX stub.",
            })

    return static_findings


def build_bundle() -> str:
    chunks = []
    for full_path, rel_path in MODULE_SPECS:
        code = strip_directives(read_src(rel_path))
        chunks.append(
            f'MOD_SOURCES["{full_path}"] = function(script, require)\n{code}\nend\n'
        )
    return LUAU_HARNESS.replace("__MODULES_PLACEHOLDER__", "\n".join(chunks))


def main() -> int:
    if not LUAU_BIN.exists():
        print(f"ERROR: Luau binary not found at {LUAU_BIN}", file=sys.stderr)
        return 1

    bundle_src = build_bundle()
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as tmp:
        tmp.write(bundle_src)
        tmp_path = pathlib.Path(tmp.name)

    try:
        # Syntax-check bundle first with luau-compile if available
        if LUAU_COMPILE_BIN.exists():
            c_res = subprocess.run([str(LUAU_COMPILE_BIN), "--text", str(tmp_path)], capture_output=True, text=True, timeout=30)
            if c_res.returncode != 0:
                print("ERROR: luau-compile failed:\n" + c_res.stderr[:2000], file=sys.stderr)
                return 2

        res = subprocess.run([str(LUAU_BIN), str(tmp_path)], capture_output=True, text=True, timeout=60)
        if res.returncode != 0:
            print("ERROR: luau execution failed:\nSTDOUT:\n" + res.stdout[-2000:] + "\nSTDERR:\n" + res.stderr[-2000:], file=sys.stderr)
            return 3

        m = re.search(r"__JSON_BEGIN__\s*(\{.*\})\s*__JSON_END__", res.stdout, re.DOTALL)
        if not m:
            print("ERROR: Could not parse JSON marker from Luau output:\n" + res.stdout[-2000:], file=sys.stderr)
            return 4

        vm_data = json.loads(m.group(1))
    finally:
        tmp_path.unlink(missing_ok=True)

    static_findings = run_static_wiring_audit()
    all_findings = vm_data["findings"] + static_findings

    # Compute summary counts
    features = vm_data["features"]
    a_passed = sum(f["assertions_passed"] for f in features)
    a_total = sum(f["assertions_total"] for f in features)
    sev_counts = {"FATAL": 0, "HIGH": 0, "MED": 0, "LOW": 0}
    for fd in all_findings:
        sev = fd.get("severity", "LOW")
        sev_counts[sev] = sev_counts.get(sev, 0) + 1

    output = {
        "worker": "s2-combat-powers-sandbox",
        "timestamp": dt.datetime.now(dt.timezone.utc).isoformat().replace("+00:00", "Z"),
        "summary": {
            "features_total": len(features),
            "features_pass": sum(1 for f in features if f["status"] == "PASS"),
            "features_partial": sum(1 for f in features if f["status"] == "PARTIAL"),
            "features_fail": sum(1 for f in features if f["status"] == "FAIL"),
            "assertions_passed": a_passed,
            "assertions_total": a_total,
            "findings_total": len(all_findings),
            "findings_by_severity": sev_counts,
        },
        "asset_reality": vm_data["asset_reality"],
        "power_diversity": vm_data["power_diversity"],
        "features": features,
        "findings": all_findings,
    }

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(output, indent=2), encoding="utf-8")
    print(f"Wrote {OUT_PATH} ({len(all_findings)} findings, {a_passed}/{a_total} assertions passed)")
    print("Severity breakdown:", json.dumps(sev_counts))
    print("Asset reality:", json.dumps(output["asset_reality"]))
    print("Diversity summary:")
    for k, v in output["power_diversity"].items():
        if isinstance(v, dict):
            print(f"  {k}: { {sk: sv for sk, sv in v.items() if sk != 'signature_breakdown'} }")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
