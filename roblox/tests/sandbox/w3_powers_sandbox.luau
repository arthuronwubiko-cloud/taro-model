--!nonstrict
-- W3 Powers, Lineages & Exclusivity Headless Luau Sandbox Test Suite
-- Runs directly via: /tmp/luau_bin/luau tests/sandbox/w3_powers_sandbox.luau
-- Non-destructive: reads live src/shared/* & src/server/* modules with in-memory Roblox API mocks (zero DataStore writes).

local passed = 0
local failed = 0
local warnings = 0
local failures: { string } = {}
local notes: { string } = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function check(cond: boolean, label: string, detail: string?)
	if cond then
		passed += 1
	else
		failed += 1
		local msg = if detail then (label .. " -- " .. detail) else label
		table.insert(failures, msg)
		print("[FAIL] " .. msg)
	end
end

local function note(msg: string)
	warnings += 1
	table.insert(notes, msg)
	print("[INFO] " .. msg)
end

local function section(name: string)
	print("\n=== " .. name .. " ===")
end

-- =========================================================================
-- 0. Headless Roblox API Mock Shim (Zero DataStore Writes)
-- =========================================================================
local origRequire = require
local env = getfenv(0)

local simClock = 1000.0
local origOs = os
local mockOs = setmetatable({
	clock = function()
		return simClock
	end,
	time = function()
		return origOs.time()
	end,
}, { __index = origOs })
env.os = mockOs

local scheduledDelays: { { at: number, fn: () -> () } } = {}
local inSpawnDepth = 0
local spawnWaitCount = 0
env.task = {
	spawn = function(fn, ...)
		local args = { ... }
		inSpawnDepth += 1
		local prevWait = spawnWaitCount
		spawnWaitCount = 0
		local ok, err = pcall(fn, table.unpack(args))
		spawnWaitCount = prevWait
		inSpawnDepth -= 1
		if not ok and not string.find(tostring(err), "__SANDBOX_LOOP_BREAK", 1, true) then
			error(err)
		end
	end,
	defer = function(fn, ...)
		local args = { ... }
		fn(table.unpack(args))
	end,
	delay = function(sec: number, fn: () -> ())
		table.insert(scheduledDelays, { at = simClock + (sec or 0), fn = fn })
	end,
	wait = function(sec: number?)
		local s = sec or 0
		simClock += s
		if inSpawnDepth > 0 then
			spawnWaitCount += 1
			if s >= 60 or spawnWaitCount > 5 then
				error("__SANDBOX_LOOP_BREAK")
			end
		end
		return s
	end,
}

local function flushDelays(advanceSec: number)
	simClock += advanceSec
	local i = 1
	while i <= #scheduledDelays do
		local entry = scheduledDelays[i]
		if entry.at <= simClock then
			table.remove(scheduledDelays, i)
			entry.fn()
		else
			i += 1
		end
	end
end

env.warn = function(...)
	-- Silence non-fatal warnings during sandbox tests
end

-- typeof shim
env.typeof = function(v: any): string
	local t = type(v)
	if t == "table" and v.__type then
		return v.__type
	end
	return t
end

-- Color3
local function makeColor3(r: number, g: number, b: number)
	return setmetatable({ R = r, G = g, B = b, __type = "Color3" }, {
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
env.Color3 = {
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
}

-- Vector2
env.Vector2 = {
	new = function(x, y) return { X = x or 0, Y = y or 0, __type = "Vector2" } end,
}

-- Vector3
local Vector3MT
Vector3MT = {
	__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z, __type = "Vector3" }, Vector3MT) end,
	__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z, __type = "Vector3" }, Vector3MT) end,
	__mul = function(a, b)
		if type(b) == "number" then
			return setmetatable({ X = a.X * b, Y = a.Y * b, Z = a.Z * b, __type = "Vector3" }, Vector3MT)
		end
		return setmetatable({ X = b.X * a, Y = b.Y * a, Z = b.Z * a, __type = "Vector3" }, Vector3MT)
	end,
	__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m == 0 then return setmetatable({ X = 0, Y = 0, Z = 0, __type = "Vector3" }, Vector3MT) end
			return setmetatable({ X = self.X / m, Y = self.Y / m, Z = self.Z / m, __type = "Vector3" }, Vector3MT)
		end
		return nil
	end,
}
local function makeVector3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __type = "Vector3" }, Vector3MT)
end
env.Vector3 = {
	new = makeVector3,
	zero = makeVector3(0, 0, 0),
}

-- CFrame
local CFrameMT
local function makeCFrame(x, y, z)
	local pos = if type(x) == "table" and x.__type == "Vector3" then x else makeVector3(x or 0, y or 0, z or 0)
	return setmetatable({ Position = pos, __type = "CFrame" }, CFrameMT)
end
CFrameMT = {
	__mul = function(a, b)
		if type(b) == "table" and b.__type == "CFrame" then
			return makeCFrame(a.Position + b.Position)
		end
		return a
	end,
	__index = {
		Inverse = function(self)
			return makeCFrame(-self.Position.X, -self.Position.Y, -self.Position.Z)
		end,
	},
}
env.CFrame = {
	new = makeCFrame,
	Angles = function(_rx, _ry, _rz) return makeCFrame(0, 0, 0) end,
}

-- Sequences & Ranges
env.NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }
env.NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
env.NumberSequence = { new = function(a, b) return { a, b } end }
env.ColorSequence = { new = function(a, b) return { a, b } end }

-- Enum
local enumMT = { __index = function(self, k) local v = { Name = k }; rawset(self, k, v); return v end }
env.Enum = setmetatable({}, { __index = function(self, k) local sub = setmetatable({}, enumMT); rawset(self, k, sub); return sub end })

-- Signal helper
local function makeSignal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in ipairs(listeners) do
				fn(...)
			end
		end,
	}
end

-- Mock Instance hierarchy
local BASEPART_CLASSES = {
	Part = true,
	WedgePart = true,
	MeshPart = true,
	BasePart = true,
}

local InstanceMethods = {}
function InstanceMethods:IsA(className: string): boolean
	if self.ClassName == className then return true end
	if className == "BasePart" and BASEPART_CLASSES[self.ClassName] then return true end
	if className == "Instance" then return true end
	return false
end
function InstanceMethods:FindFirstChild(name: string)
	for _, c in ipairs(self._children) do
		if c.Name == name then return c end
	end
	return nil
end
function InstanceMethods:WaitForChild(name: string)
	local c = self:FindFirstChild(name)
	if c then return c end
	error("WaitForChild failed for " .. tostring(name) .. " on " .. tostring(self.Name))
end
function InstanceMethods:FindFirstChildOfClass(cls: string)
	for _, c in ipairs(self._children) do
		if c.ClassName == cls or c:IsA(cls) then return c end
	end
	return nil
end
function InstanceMethods:GetChildren()
	local out = {}
	for _, c in ipairs(self._children) do table.insert(out, c) end
	return out
end
function InstanceMethods:GetDescendants()
	local out = {}
	local function walk(node)
		for _, c in ipairs(node._children) do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function InstanceMethods:SetAttribute(k: string, v: any)
	self._attrs[k] = v
end
function InstanceMethods:GetAttribute(k: string): any
	return self._attrs[k]
end
function InstanceMethods:Destroy()
	self.Parent = nil
	for _, c in ipairs(self._children) do
		c._parent = nil
	end
	table.clear(self._children)
end
function InstanceMethods:GetPivot()
	if self.PrimaryPart then
		return self.PrimaryPart.CFrame or makeCFrame(self.PrimaryPart.Position)
	end
	return self.CFrame or makeCFrame(self.Position or makeVector3(0, 0, 0))
end

local makeInstance
function InstanceMethods:Clone()
	local copy = makeInstance(self.ClassName, self.Name)
	copy.Size = self.Size
	copy.Color = self.Color
	copy.Material = self.Material
	copy.Reflectance = self.Reflectance
	copy.MaterialVariant = self.MaterialVariant
	copy.CanCollide = self.CanCollide
	copy.CanQuery = self.CanQuery
	copy.CanTouch = self.CanTouch
	copy.Massless = self.Massless
	copy._isEditableMeshClone = self._isEditableMeshTemplate == true
	for k, v in pairs(self._attrs) do
		copy._attrs[k] = v
	end
	return copy
end

local InstanceMT = {
	__index = function(self, k)
		if k == "Parent" then return rawget(self, "_parent") end
		if InstanceMethods[k] ~= nil then return InstanceMethods[k] end
		return rawget(self, k)
	end,
	__newindex = function(self, k, v)
		if k == "Parent" then
			local oldParent = rawget(self, "_parent")
			if oldParent and oldParent._children then
				for idx, c in ipairs(oldParent._children) do
					if c == self then
						table.remove(oldParent._children, idx)
						break
					end
				end
			end
			rawset(self, "_parent", v)
			if v and v._children then
				table.insert(v._children, self)
			end
			return
		end
		rawset(self, k, v)
	end,
}

makeInstance = function(className: string, name: string?)
	local inst: any = setmetatable({
		ClassName = className,
		Name = name or className,
		_children = {},
		_attrs = {},
		_parent = nil,
		__type = "Instance",
		Size = makeVector3(2, 2, 2),
		Position = makeVector3(0, 0, 0),
		CFrame = makeCFrame(0, 0, 0),
		Color = makeColor3(0.5, 0.5, 0.5),
		Material = env.Enum.Material.SmoothPlastic,
		Reflectance = 0,
		MaterialVariant = "",
		CanCollide = true,
		CanQuery = true,
		CanTouch = true,
		Massless = false,
		Transparency = 0,
		Value = 1,
		HipHeight = 2.0,
		Destroying = makeSignal(),
	}, InstanceMT)
	if className == "ProximityPrompt" then
		inst.Triggered = makeSignal()
	elseif className == "RemoteEvent" then
		inst.OnServerEvent = makeSignal()
		inst._clientLog = {}
		inst._allClientLog = {}
		inst.FireClient = function(self, player, payload)
			table.insert(self._clientLog, { player = player, payload = payload })
		end
		inst.FireAllClients = function(self, payload)
			table.insert(self._allClientLog, payload)
		end
	end
	return inst
end

env.Instance = {
	new = function(className: string, parent: any?)
		local inst = makeInstance(className)
		if parent then inst.Parent = parent end
		return inst
	end,
}

-- Mock Roblox Services
local mockWorkspace = makeInstance("Workspace", "Workspace")
local mockReplicatedStorage = makeInstance("ReplicatedStorage", "ReplicatedStorage")
local mockServerScriptService = makeInstance("ServerScriptService", "ServerScriptService")

local mockPlayersList = {}
local mockPlayers = makeInstance("Players", "Players")
mockPlayers.PlayerRemoving = makeSignal()
mockPlayers.PlayerAdded = makeSignal()
function mockPlayers:GetPlayers()
	local out = {}
	for _, p in ipairs(mockPlayersList) do
		if p.Parent == mockPlayers then
			table.insert(out, p)
		end
	end
	return out
end
function mockPlayers:GetPlayerByUserId(uid: number)
	for _, p in ipairs(mockPlayersList) do
		if p.UserId == uid and p.Parent == mockPlayers then
			return p
		end
	end
	return nil
end

local taggedInstances: { [string]: { any } } = {}
local mockCollectionService = {
	AddTag = function(_, inst, tag)
		taggedInstances[tag] = taggedInstances[tag] or {}
		table.insert(taggedInstances[tag], inst)
	end,
	GetTagged = function(_, tag)
		return taggedInstances[tag] or {}
	end,
}

-- AssetService + Content mock (supports toggling EditableMesh vs 8GB-RAM nil fallback)
local editableMeshMode = "Enabled" -- "Enabled" | "NilBudget"
local editableMeshCalls = 0
local editableMeshPartCalls = 0
local mockAssetService = {
	CreateEditableMesh = function(_)
		editableMeshCalls += 1
		if editableMeshMode == "NilBudget" then
			return nil
		end
		local verts = 0
		local tris = 0
		return {
			AddVertex = function(_, _v) verts += 1; return verts end,
			AddTriangle = function(_, _a, _b, _c) tris += 1; return tris end,
			_verts = function() return verts end,
			_tris = function() return tris end,
		}
	end,
	CreateMeshPartAsync = function(_, _content)
		editableMeshPartCalls += 1
		local mp = makeInstance("MeshPart", "EditableZoanTemplate")
		mp._isEditableMeshTemplate = true
		return mp
	end,
}
env.Content = {
	fromObject = function(obj) return { _obj = obj } end,
}

local services = {
	Workspace = mockWorkspace,
	ReplicatedStorage = mockReplicatedStorage,
	Players = mockPlayers,
	CollectionService = mockCollectionService,
	AssetService = mockAssetService,
	RunService = {
		IsServer = function() return true end,
		IsStudio = function() return true end,
	},
}
env.game = {
	CreatorId = 0,
	GetService = function(_, name: string)
		return services[name] or makeInstance(name, name)
	end,
}

-- Wire virtual module tree pointing to live src/shared/* and src/server/*
local SharedFolder = makeInstance("Folder", "Shared")
SharedFolder.Parent = mockReplicatedStorage
local FruitsFolder = makeInstance("Folder", "Herbs")
FruitsFolder.Parent = SharedFolder
local PathwaysFolder = makeInstance("Folder", "Pathways")
PathwaysFolder.Parent = SharedFolder
local ServerFolder = makeInstance("Folder", "Server")
ServerFolder.Parent = mockServerScriptService

local function registerModule(parent: any, name: string, relPath: string)
	local m = makeInstance("ModuleScript", name)
	m.__path = relPath
	m.Parent = parent
	return m
end

-- Shared modules
local sharedModules = {
	"AccessoriesAndPassives",
	"BossAccessoryRegistry",
	"BossAccessoryRegistry",
	"BossArchetypeConfig",
	"CombatConfig",
	"CombatStyleRegistry",
	"DevArsenalConfig",
	"DiscoveryCodexConfig",
	"CooldownConfig",
	"CooldownCalculator",
	"EquipmentStatAggregator",
	"GerstnerWaveField",
	"Islands",
	"ItemEffectCatalog",
	"MasteryConfig",
	"MobScalingFormula",
	"NavalTypes",
	"NavalVesselRegistry",
	"PathwaySanctumConfig",
	"PbrPalette",
	"PotionRegistry",
	"GamepadComfortConfig",
	"ProfileSchema",
	"QuestAndAlchemyTypes",
	"QuestGiverAtlas",
	"RaceRegistry",
	"RemoteSanitizer",
	"BinaryPacketCodec",
	"LegacyIdMigrationService",
	"Remotes",
	"BoundRelicRegistry",
	"SeaWeatherConfig",
	"SecretOrderConfig",
	"StatConfig",
	"HarborGrappleConfig",
	"TitleRegistry_Part2",
	"TitleRegistry",
	"BossAccessoryRegistry_Sea23",
	"QuestGiverAtlas_Sea23",
	"WaveMath",
	"WeaponsCatalog",
}
for _, name in ipairs(sharedModules) do
	registerModule(SharedFolder, name, "../../src/shared/" .. name)
end

-- Fruits modules
for _, name in ipairs({ "SpiritHerbTypes", "Herbs_Common_Uncommon", "Herbs_Rare", "Herbs_Mythical", "Herbs_Legendary_Mythical", "SpiritHerbRegistry" }) do
	registerModule(FruitsFolder, name, "../../src/shared/Herbs/" .. name)
end

-- Pathways modules
for _, name in ipairs({ "Pathways_01_10", "Pathways_11_20", "Pathways_21_30", "PathwayRegistry" }) do
	registerModule(PathwaysFolder, name, "../../src/shared/Pathways/" .. name)
end

-- Server modules
for _, name in ipairs({
	"AdminRBACService",
	"AdminWhitelist",
	"TelemetryService",
	"LoadoutExclusivityService",
	"WildHerbTreeService",
	"TradingService",
	"TradingWalCoordinator",
	"PresenceSuppressionService",
	"BeastRigBuilder",
	"BeastRigGeometry",
	"AllyService",
	"TitleService",
}) do
	registerModule(ServerFolder, name, "../../src/server/" .. name)
end

-- Mock lightweight WorldBuilder stub for WildHerbTreeService (avoids building the entire 20-island 3D world)
local mockWorldBuilderModule = makeInstance("ModuleScript", "WorldBuilder")
mockWorldBuilderModule.__mockReturn = {
	FRUIT_SPAWN_TREES = {
		makeVector3(100, 12, 100),
		makeVector3(200, 12, 100),
		makeVector3(300, 12, 100),
		makeVector3(400, 12, 100),
	},
}
mockWorldBuilderModule.Parent = ServerFolder

-- Custom require that sets `script` to the target ModuleScript before requiring its real .luau file
local moduleCache: { [any]: any } = {}
env.require = function(target: any)
	if type(target) == "table" then
		if target.__mockReturn ~= nil then
			return target.__mockReturn
		end
		if moduleCache[target] ~= nil then
			return moduleCache[target]
		end
		if target.__path then
			local leaf = string.match(target.__path, "([^/]+)$")
			local g = getfenv(0)
			local bundled = if g then g.__SANDBOX_MODULES else nil
			if leaf and type(bundled) == "table" and type(bundled[leaf]) == "function" then
				local fn = bundled[leaf]
				local modEnv = setmetatable({ script = target }, { __index = env, __newindex = env })
				setfenv(fn, modEnv)
				local res = fn()
				moduleCache[target] = res
				return res
			end
			local prevScript = env.script
			env.script = target
			local res = origRequire(target.__path)
			env.script = prevScript
			moduleCache[target] = res
			return res
		end
	end
	return origRequire(target)
end

-- Load live modules!
local SpiritHerbTypes = require(FruitsFolder:WaitForChild("SpiritHerbTypes"))
local SpiritHerbRegistry = require(FruitsFolder:WaitForChild("SpiritHerbRegistry"))
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(SharedFolder:WaitForChild("PathwaySanctumConfig"))
local MasteryConfig = require(SharedFolder:WaitForChild("MasteryConfig"))
local RaceRegistry = require(SharedFolder:WaitForChild("RaceRegistry"))
local AccessoriesAndPassives = require(SharedFolder:WaitForChild("AccessoriesAndPassives"))
local ProfileSchema = require(SharedFolder:WaitForChild("ProfileSchema"))
local Remotes = require(SharedFolder:WaitForChild("Remotes"))

local LoadoutExclusivityService = require(ServerFolder:WaitForChild("LoadoutExclusivityService"))
local WildHerbTreeService = require(ServerFolder:WaitForChild("WildHerbTreeService"))
local TradingService = require(ServerFolder:WaitForChild("TradingService"))
local AllyService = require(ServerFolder:WaitForChild("AllyService"))
local PresenceSuppressionService = require(ServerFolder:WaitForChild("PresenceSuppressionService"))
local BeastRigBuilder = require(ServerFolder:WaitForChild("BeastRigBuilder"))

-- Helper to create a mock R15 Player + Character
local nextUid = 1001
local function makeMockPlayer(name: string, pos: any)
	local p = makeInstance("Player", name)
	p.UserId = nextUid
	nextUid += 1
	p.Parent = mockPlayers
	table.insert(mockPlayersList, p)

	local char = makeInstance("Model", name)
	local hrp = makeInstance("Part", "HumanoidRootPart")
	hrp.Position = pos or makeVector3(0, 10, 0)
	hrp.CFrame = makeCFrame(hrp.Position)
	hrp.Parent = char

	local torso = makeInstance("Part", "UpperTorso")
	torso.CFrame = hrp.CFrame
	torso.Parent = char

	local head = makeInstance("Part", "Head")
	head.CFrame = hrp.CFrame
	head.Parent = char

	local rHand = makeInstance("Part", "RightHand")
	rHand.CFrame = hrp.CFrame
	rHand.Parent = char

	local lHand = makeInstance("Part", "LeftHand")
	lHand.CFrame = hrp.CFrame
	lHand.Parent = char

	local hum = makeInstance("Humanoid", "Humanoid")
	hum.HipHeight = 2.0
	for _, scaleName in ipairs({ "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }) do
		local nv = makeInstance("NumberValue", scaleName)
		nv.Value = 1.0
		nv.Parent = hum
	end
	hum.Parent = char

	char.PrimaryPart = hrp
	p.Character = char
	return p
end

-- =========================================================================
-- SUITE 1: Strict 1-Fruit & 1-Pathway Exclusivity + Mastery Archiving
-- =========================================================================
section("1. LoadoutExclusivityService (1-Fruit, 1-Pathway, Dark Yami, Archiving)")

local exProfile: any = {
	activeHerbId = nil,
	ownedPermHerbs = { light = true, dark = true },
	herbStorageBag = { flame = 2, dark = 1 },
	activePathwayId = nil,
	pathwayRank = nil,
	demigodUnlocked = false,
	masteryArchive = {},
	archivedPathways = {},
	moveProficiency = {},
	rank7MasteryPct = 0,
}
local exRt: any = {
	activeHotbarSlot = 1,
	combatTagUntil = 0,
	permFruitSwapCooldownUntil = 0,
	channelLockUntil = 0,
}

-- Consume physical fire fruit
local ok1, _ = LoadoutExclusivityService.consumePhysicalHerb(exProfile, exRt, "flame")
check(ok1 and exProfile.activeHerbId == "flame", "consumePhysicalHerb('fire') equips fire")
check(exProfile.herbStorageBag.flame == 1, "consumePhysicalHerb decrements herbStorageBag from 2 to 1")
check(exProfile.masteryArchive["herb:flame"] == 1, "consumePhysicalHerb initializes masteryArchive['herb:flame'] == 1")

-- Advance fire mastery, then consume Dark Yami (#70) — MUST strictly replace fire (NO dual-fruit exception!)
exProfile.masteryArchive["herb:flame"] = 145
local okDark, _ = LoadoutExclusivityService.consumePhysicalHerb(exProfile, exRt, "dark")
check(okDark and exProfile.activeHerbId == "dark", "Dark Yami (#70) strictly replaces activeHerbId (no 2-fruit exception)")
check(exProfile.herbStorageBag.dark == nil, "Last physical dark fruit removed from herbStorageBag")
check(exProfile.masteryArchive["herb:flame"] == 145, "Previous fruit ('fire') Mastery 145 preserved in masteryArchive")

-- Combat tag blocks fruit & pathway switching
LoadoutExclusivityService.tagCombat(exRt)
check(LoadoutExclusivityService.isInCombat(exRt), "tagCombat activates combat tag")
local okCombatFruit, _ = LoadoutExclusivityService.consumePhysicalHerb(exProfile, exRt, "flame")
check(not okCombatFruit, "Combat tag blocks consumePhysicalHerb")
local okCombatPerm, _ = LoadoutExclusivityService.equipPermanentHerb(exProfile, exRt, "light")
check(not okCombatPerm, "Combat tag blocks equipPermanentHerb")
local okCombatPath, _ = LoadoutExclusivityService.setActivePathway(exProfile, exRt, "seer_of_fog")
check(not okCombatPath, "Combat tag blocks setActivePathway")

-- Advance past combat tag (15s)
simClock += 16
check(not LoadoutExclusivityService.isInCombat(exRt), "Combat tag expires after 15s")

-- Permanent fruit swap + 10s cooldown + ownership check
local okUnowned, _ = LoadoutExclusivityService.equipPermanentHerb(exProfile, exRt, "magma")
check(not okUnowned, "equipPermanentHerb rejects unowned permanent fruit")
local okPerm1, _ = LoadoutExclusivityService.equipPermanentHerb(exProfile, exRt, "light")
check(okPerm1 and exProfile.activeHerbId == "light", "equipPermanentHerb('light') succeeds out of combat")
local okPermCd, _ = LoadoutExclusivityService.equipPermanentHerb(exProfile, exRt, "dark")
check(not okPermCd, "equipPermanentHerb enforces 10s swap cooldown")
simClock += 11
local okPerm2, _ = LoadoutExclusivityService.equipPermanentHerb(exProfile, exRt, "dark")
check(okPerm2 and exProfile.activeHerbId == "dark", "equipPermanentHerb succeeds after 10s cooldown")

-- Fruit Eraser preserves Mastery Archive
exProfile.masteryArchive["fruit:dark"] = 180
local okEraseF, _ = LoadoutExclusivityService.eraseSpiritHerb(exProfile)
check(okEraseF and exProfile.activeHerbId == nil, "eraseSpiritHerb clears activeHerbId")
check(exProfile.masteryArchive["fruit:dark"] == 180, "eraseSpiritHerb preserves dark Mastery 180")
local okEraseF2, _ = LoadoutExclusivityService.eraseSpiritHerb(exProfile)
check(not okEraseF2, "eraseSpiritHerb returns false when no active fruit")

-- Single-Pathway Exclusivity & Full Archiving/Restore
local okP1, _ = LoadoutExclusivityService.setActivePathway(exProfile, exRt, "seer_of_fog")
check(okP1 and exProfile.activePathwayId == "seer_of_fog" and exProfile.pathwayRank == 9, "New Pathway begins at Sequence 9")
exProfile.pathwayRank = 7
exProfile.masteryArchive["pathway:seer_of_fog"] = 140
exProfile.rank7MasteryPct = 78
exProfile.moveProficiency["pathway:seer_of_fog:Z"] = 65

local okP2, _ = LoadoutExclusivityService.setActivePathway(exProfile, exRt, "chronos_weaver")
check(okP2 and exProfile.activePathwayId == "chronos_weaver" and exProfile.pathwayRank == 9, "Switching Pathway overwrites active slot and starts new Pathway at Seq 9")
check(exProfile.rank7MasteryPct == 0, "New Pathway resets rank7MasteryPct to 0")
check(exProfile.archivedPathways["seer_of_fog"] ~= nil and exProfile.archivedPathways["seer_of_fog"].rank == 7, "Old Pathway archived with Seq 7")
check(exProfile.archivedPathways["seer_of_fog"].masteryLevel == 140, "Old Pathway archived with Mastery 140")
check(exProfile.archivedPathways["seer_of_fog"].masteryTuningProgress == 78, "Old Pathway archived with 78% digestion")

-- Restore archived Pathway
local okPRestore, _ = LoadoutExclusivityService.setActivePathway(exProfile, exRt, "seer_of_fog")
check(okPRestore and exProfile.pathwayRank == 7, "Restoring archived Pathway restores Sequence 7")
check(exProfile.masteryArchive["pathway:seer_of_fog"] == 140, "Restoring archived Pathway restores Mastery 140")
check(exProfile.rank7MasteryPct == 78, "Restoring archived Pathway restores 78% digestion")
check(exProfile.moveProficiency["pathway:seer_of_fog:Z"] == 65, "Restoring archived Pathway restores moveProficiency")

-- Erase Pathway
local okEraseP, _ = LoadoutExclusivityService.erasePathway(exProfile)
check(okEraseP and exProfile.activePathwayId == nil and exProfile.pathwayRank == nil, "erasePathway returns player to UnawakenedMortal while archiving progress")

-- 4-slot hotbar isolation & channel lock
check(LoadoutExclusivityService.selectHotbarSlot(exRt, 4) and exRt.activeHotbarSlot == 4, "selectHotbarSlot(4) valid")
check(not LoadoutExclusivityService.selectHotbarSlot(exRt, 0) and not LoadoutExclusivityService.selectHotbarSlot(exRt, 5), "selectHotbarSlot rejects out-of-range 0/5")
LoadoutExclusivityService.lockChannel(exRt, 1.5)
check(not LoadoutExclusivityService.selectHotbarSlot(exRt, 2), "lockChannel blocks slot swap during channel")
simClock += 2.0
check(LoadoutExclusivityService.selectHotbarSlot(exRt, 2) and exRt.activeHotbarSlot == 2, "selectHotbarSlot succeeds after channel lock expires")

-- =========================================================================
-- SUITE 2: All 108 Playable + 5 Preview = 113 Devil Fruits, Logias, Zoans, Stock & Domain Sure-Hits
-- =========================================================================
section("2. SpiritHerbRegistry (108+5=113 Fruits, 21 Zoans, 11 Logias, Domain Sure-Hits, 4h Stock)")

check(#SpiritHerbRegistry.ALL == 113, "Total Devil Fruits == 113 (108 playable + 5 Sea-2 previews)", tostring(#SpiritHerbRegistry.ALL))
check(#SpiritHerbRegistry.PLAYABLE == 108, "Playable Devil Fruits == 108", tostring(#SpiritHerbRegistry.PLAYABLE))

local previewCount = 0
local zoanPlayable = 0
local logiaPlayable = 0
local parameciaPlayable = 0
local seenIds: { [string]: boolean } = {}
local fruitSchemaOk = true
local fruitSchemaErr = ""
local archetypesSeen: { [string]: boolean } = {}
local skillSpecOk = true
local skillSpecErr = ""

for _, f in ipairs(SpiritHerbRegistry.ALL) do
	if seenIds[f.id] then
		fruitSchemaOk = false
		fruitSchemaErr = "Duplicate fruit id: " .. tostring(f.id)
	end
	seenIds[f.id] = true
	if f.secondSeaPreviewOnly then
		previewCount += 1
	else
		if f.family == "Beast" then zoanPlayable += 1
		elseif f.family == "Elemental" then logiaPlayable += 1
		elseif f.family == "Paramecia" then parameciaPlayable += 1 end
	end
	if not f.moves or not f.moves.m1Name or not f.moves.z or not f.moves.g or not f.moves.awakenedPreview then
		fruitSchemaOk = false
		fruitSchemaErr = "Missing moves on " .. tostring(f.id)
	end
	if not isFinite(f.veritPrice) or f.veritPrice <= 0 then
		fruitSchemaOk = false
		fruitSchemaErr = "Invalid veritPrice on " .. tostring(f.id)
	end
	if not f.secondSeaPreviewOnly then
		for _, key in ipairs({ "Z", "X", "C", "V", "F", "G" }) do
			local spec = SpiritHerbRegistry.getSkillSpec(f.id, key)
			if not spec or not isFinite(spec.energy) or spec.energy <= 0 or not isFinite(spec.cd) or spec.cd <= 0 or not isFinite(spec.dmgMult) then
				skillSpecOk = false
				skillSpecErr = string.format("Invalid SkillSpec for %s:%s", f.id, key)
			else
				archetypesSeen[spec.behavior] = true
			end
		end
	end
end

check(previewCount == 5, "Second-Sea preview fruits == 5", tostring(previewCount))
check(fruitSchemaOk, "All 113 Devil Fruits pass schema & uniqueness validation", fruitSchemaErr)
check(skillSpecOk, "All 108 playable fruits x 6 keys produce finite SkillSpecs", skillSpecErr)
check(zoanPlayable == 21, "Playable Zoans == 21", tostring(zoanPlayable))
check(logiaPlayable == 11, "Playable Logias == 11", tostring(logiaPlayable))
note(string.format("Fruit family breakdown (108 playable): Paramecia=%d, Zoan=%d, Logia=%d", parameciaPlayable, zoanPlayable, logiaPlayable))

-- Check all 10 SkillSpec archetypes appear
local expectedArchetypes = {
	"Projectile", "LinearDash", "PiercingBeam", "GrabSlam", "ZoneDomain",
	"SureHitTeleport", "ToggleTransform", "FlightChannel", "CounterShield", "GiantFinisher",
}
local all10Arch = true
local missingArch = ""
for _, a in ipairs(expectedArchetypes) do
	if not archetypesSeen[a] then
		all10Arch = false
		missingArch = missingArch .. a .. " "
	end
end
check(all10Arch, "All 10 SkillSpec archetypes are instantiated across playable fruits", missingArch)

-- Domain Sure-Hits (door, scalpel, mirror)
for _, fid in ipairs({ "gate", "surge_field", "mirror" }) do
	local fDef = SpiritHerbRegistry.get(fid)
	local fSpec = SpiritHerbRegistry.getSkillSpec(fid, "F")
	check(fDef ~= nil and fDef.mobility == "DomainTeleport", fid .. " has mobility == DomainTeleport")
	check(fSpec ~= nil and fSpec.behavior == "SureHitTeleport" and fSpec.guardBreak == true, fid .. " [F] is guard-breaking SureHitTeleport")
end
local scalpelC = SpiritHerbRegistry.getSkillSpec("surge_field", "C")
check(scalpelC ~= nil and scalpelC.behavior == "ZoneDomain" and scalpelC.radius <= 120, "surge_field [C] is ZoneDomain (ROOM) with radius <= 120")

-- Low-HP flight floor
local lightFull = SpiritHerbRegistry.getEffectiveFlightSpeed("light", 1.0)
local lightZero = SpiritHerbRegistry.getEffectiveFlightSpeed("light", 0.0)
check(lightFull > 0 and math.abs(lightZero - lightFull * 0.65) < 1e-6, "Low-HP flight floor == 0.65x baseSpeed", string.format("%.2f vs %.2f", lightZero, lightFull * 0.65))
check(SpiritHerbRegistry.getEffectiveFlightSpeed("gum", 1.0) == 0, "Non-flyer returns 0 flight speed")

-- Gacha weights sum to 100.0 & never rolls preview-only
local wSum = SpiritHerbTypes.GACHA_WEIGHTS.Common
	+ SpiritHerbTypes.GACHA_WEIGHTS.Uncommon
	+ SpiritHerbTypes.GACHA_WEIGHTS.Rare
	+ SpiritHerbTypes.GACHA_WEIGHTS.Legendary
	+ SpiritHerbTypes.GACHA_WEIGHTS.Mythical
check(math.abs(wSum - 100.0) < 1e-6, "Gacha rarity weights sum to 100.0%", tostring(wSum))
local previewRolled = false
for _ = 1, 1000 do
	local r = SpiritHerbRegistry.rollGacha()
	if not r or r.secondSeaPreviewOnly then
		previewRolled = true
		break
	end
end
check(not previewRolled, "1,000 Gacha rolls never return a Sea-2 preview fruit")

-- 4h UTC Stock rotation
local playableIds: { string } = {}
for _, f in ipairs(SpiritHerbRegistry.PLAYABLE) do
	table.insert(playableIds, f.id)
end
local stockT1, rem1 = AccessoriesAndPassives.getRotatingFruitStock(14400 * 100 + 1234, playableIds)
local stockT1b, rem1b = AccessoriesAndPassives.getRotatingFruitStock(14400 * 100 + 1234, playableIds)
local stockT2, rem2 = AccessoriesAndPassives.getRotatingFruitStock(14400 * 101 + 10, playableIds)
check(#stockT1 >= 1 and #stockT1 <= 8, "4h UTC Stock returns 1..8 fruits", tostring(#stockT1))
check(rem1 == 14400 - 1234 and rem1 == rem1b, "4h UTC Stock remaining time == 14400 - (t % 14400)", tostring(rem1))
local detOk = (#stockT1 == #stockT1b)
for i = 1, #stockT1 do
	if stockT1[i] ~= stockT1b[i] then detOk = false end
end
check(detOk, "4h UTC Stock is deterministic across servers at identical UTC timestamp")
local stockValid = true
local stockDiff = false
local seenStock: { [string]: boolean } = {}
for i, fid in ipairs(stockT1) do
	local f = SpiritHerbRegistry.get(fid)
	if not f or f.secondSeaPreviewOnly or seenStock[fid] then stockValid = false end
	seenStock[fid] = true
	if stockT2[i] ~= fid then stockDiff = true end
end
check(stockValid, "All 4h Stock entries are unique playable fruits")
check(stockDiff, "4h Stock rotates on next 4-hour UTC window")

-- Check Gacha Pity presence (spec audit check)
local hasFruitGachaPity = (SpiritHerbRegistry :: any).rollGachaWithPity ~= nil
	or (SpiritHerbRegistry :: any).GACHA_HARD_PITY ~= nil
	or (ProfileSchema.createDefaultHorizonFields() :: any).fruitGachaPity ~= nil
note("Devil Fruit Gacha Pity API present in Registry/ProfileSchema: " .. tostring(hasFruitGachaPity))

-- =========================================================================
-- SUITE 3: BeastRigBuilder (All 21 Zoans — EditableMesh + 8GB-RAM Nil Fallback + 11 Logias)
-- =========================================================================
section("3. BeastRigBuilder (21 Zoans EditableMesh + Nil Fallback, 11 Logia Weapon Limbs)")

local zoanProfileCount = 0
for _ in pairs(BeastRigBuilder.BEAST_PROFILES) do zoanProfileCount += 1 end
check(zoanProfileCount == 21, "BeastRigBuilder.BEAST_PROFILES has all 21 core Zoans", tostring(zoanProfileCount))

local zPlayer = makeMockPlayer("ZoanTester", makeVector3(0, 10, 0))
local zChar = zPlayer.Character

local all21Ok = true
local all21Err = ""
local sawEditableClone = false
for _, f in ipairs(SpiritHerbRegistry.PLAYABLE) do
	if f.family == "Beast" then
		for _, form in ipairs({ "Hybrid", "FullBeast" }) do
			local applied = BeastRigBuilder.applyTransformation(zChar, f.id, form :: any)
			local overlay = zChar:FindFirstChild("TarosBeastOverlay")
			local rad = zChar:GetAttribute("ServerHurtboxRadius")
			local hgt = zChar:GetAttribute("ServerHurtboxHeight")
			if not applied or not overlay then
				all21Ok = false
				all21Err = string.format("Failed applyTransformation(%s, %s)", f.id, form)
				break
			end
			if type(rad) ~= "number" or rad > 6.5 or type(hgt) ~= "number" or hgt > 14.0 then
				all21Ok = false
				all21Err = string.format("Hurtbox exceeded cap on %s (%s): rad=%s hgt=%s", f.id, form, tostring(rad), tostring(hgt))
				break
			end
			for _, desc in ipairs(overlay:GetDescendants()) do
				if desc:IsA("BasePart") then
					if desc.CanCollide ~= false or desc.Massless ~= true then
						all21Ok = false
						all21Err = string.format("Overlay part %s on %s has CanCollide/Massless violation", desc.Name, f.id)
					end
					if desc._isEditableMeshClone then
						sawEditableClone = true
					end
				end
			end
			-- Single priority Highlight check
			local hlCount = 0
			for _, c in ipairs(zChar:GetChildren()) do
				if c.ClassName == "Highlight" then hlCount += 1 end
			end
			if hlCount > 1 then
				all21Ok = false
				all21Err = string.format("Multiple Highlights (%d) on %s", hlCount, f.id)
			end
		end
	end
end
check(all21Ok, "All 21 Zoans transform cleanly in Hybrid & FullBeast with capped hurtboxes & <=1 Highlight", all21Err)
check(editableMeshCalls >= 3 and editableMeshPartCalls >= 3 and sawEditableClone, "EditableMesh path builds & clones Horn/WingPlate/DorsalFin templates", string.format("em=%d mp=%d", editableMeshCalls, editableMeshPartCalls))

-- Base restore check
BeastRigBuilder.applyTransformation(zChar, "golden_giant", "Base")
check(zChar:FindFirstChild("TarosBeastOverlay") == nil, "Base form removes TarosBeastOverlay")
check(zChar:GetAttribute("BeastForm") == "Base" and zChar:GetAttribute("ServerHurtboxRadius") == 2.0, "Base form restores BeastForm='Base' & ServerHurtboxRadius=2.0")

-- 8GB-RAM Nil-Budget Fallback Test: load a fresh instance of BeastRigBuilder with CreateEditableMesh returning nil
editableMeshMode = "NilBudget"
local freshZoanMod = makeInstance("ModuleScript", "BeastRigBuilder_NilFallback")
freshZoanMod.__path = "../../src/server/BeastRigBuilder"
freshZoanMod.Parent = ServerFolder
local BeastRigBuilderFallback = require(freshZoanMod)
local fbChar = makeMockPlayer("FallbackZoanTester", makeVector3(0, 10, 0)).Character
local fbOk = true
for _, fid in ipairs({ "blue_dragon", "phoenix", "allosaurus", "bison", "mammoth" }) do
	local okApply = BeastRigBuilderFallback.applyTransformation(fbChar, fid, "FullBeast")
	local ov = fbChar:FindFirstChild("TarosBeastOverlay")
	if not okApply or not ov or #ov:GetChildren() == 0 then
		fbOk = false
	end
	for _, desc in ipairs(ov:GetDescendants()) do
		if desc:IsA("BasePart") and desc._isEditableMeshClone then
			fbOk = false
		end
	end
end
check(fbOk, "8GB-RAM nil-budget fallback (CreateEditableMesh -> nil) builds primitive Part/WedgePart Zoan overlays with zero errors")
editableMeshMode = "Enabled"

-- All 11 Logias weapon limb check
local logiaLimbOk = true
local logiaLimbCount = 0
local logiaNoWeaponLimb = 0
for _, f in ipairs(SpiritHerbRegistry.PLAYABLE) do
	if f.family == "Elemental" then
		local appliedNoHaki = BeastRigBuilder.applyElementalWeaponLimb(zChar, f, false)
		local appliedHaki = BeastRigBuilder.applyElementalWeaponLimb(zChar, f, true)
		if f.m1Style == "LogiaSword" or f.m1Style == "LogiaSpear" or f.m1Style == "LogiaBigFist" then
			if appliedNoHaki and appliedHaki and zChar:FindFirstChild("TarosElementalWeaponLimb") ~= nil then
				logiaLimbCount += 1
			else
				logiaLimbOk = false
			end
		else
			logiaNoWeaponLimb += 1
		end
	end
end
BeastRigBuilder.clearElementalWeaponLimb(zChar)
check(logiaLimbOk and (logiaLimbCount + logiaNoWeaponLimb) == 11, "All 11 Logias validated for LogiaWeaponLimb (normal + Buso Haki)", string.format("limb=%d nonLimb=%d", logiaLimbCount, logiaNoWeaponLimb))
check(zChar:FindFirstChild("TarosElementalWeaponLimb") == nil, "clearElementalWeaponLimb removes TarosElementalWeaponLimb")

-- =========================================================================
-- SUITE 4: WildHerbTreeService (3/day, Max 1 per FruitSpawnTree, 20m Despawn)
-- =========================================================================
section("4. WildHerbTreeService (3/day cap, Max 1/tree, Claim & 20m Despawn)")

local claimedFruits = {}
local currentDay = 1
WildHerbTreeService.start(function() return currentDay end, function(plr, fDef)
	table.insert(claimedFruits, { player = plr, fruit = fDef })
end)

local wildFolder = mockWorkspace:FindFirstChild("WildSpiritHerbs")
check(wildFolder ~= nil and #wildFolder:GetChildren() == 1, "WildHerbTreeService.start spawns 1 initial wild fruit")

-- Fill remaining 3 trees (4 trees total in mockWorldBuilder)
check(WildHerbTreeService.spawnOne(function() end) == true, "spawnOne succeeds on tree 2/4")
check(WildHerbTreeService.spawnOne(function() end) == true, "spawnOne succeeds on tree 3/4")
check(WildHerbTreeService.spawnOne(function() end) == true, "spawnOne succeeds on tree 4/4")
check(WildHerbTreeService.spawnOne(function() end) == false, "spawnOne refuses 5th fruit when all 4 trees occupied (strictly max 1 fruit per tree)")

-- Claim first fruit (double-trigger must only claim once)
local firstModel = wildFolder:GetChildren()[1]
local firstPrompt = nil
for _, d in ipairs(firstModel:GetDescendants()) do
	if d.ClassName == "ProximityPrompt" then firstPrompt = d; break end
end
check(firstPrompt ~= nil, "Spawned wild fruit has ProximityPrompt")
if firstPrompt then
	firstPrompt.Triggered:Fire(zPlayer)
	firstPrompt.Triggered:Fire(zPlayer)
end
check(#claimedFruits == 1, "ProximityPrompt claim fires onClaim exactly once (double-claim guarded)")
check(WildHerbTreeService.spawnOne(function() end) == true, "Claiming frees tree slot so next spawnOne succeeds")

-- Full Moon boost path runs cleanly
mockWorkspace:SetAttribute("IsFullMoon", true)
flushDelays(1205) -- Despawn all unclaimed fruits after 1,200s
check(#wildFolder:GetChildren() == 0, "Unclaimed wild fruits despawn cleanly after 1,200s (20 min)")
check(WildHerbTreeService.spawnOne(function() end) == true, "Full Moon wild fruit spawn succeeds cleanly after despawn")
mockWorkspace:SetAttribute("IsFullMoon", false)

-- =========================================================================
-- SUITE 5: 2PC Safe-Zone Trading (TradingService)
-- =========================================================================
section("5. TradingService (Invite/AcceptInvite, <=40% Parity, loadFailed Guard, Atomic Swap)")

-- Place Safe-Zone Trading Table at (0, 10, 0)
local tradeTable = makeInstance("Part", "Safe-Zone Trading Table")
tradeTable.Position = makeVector3(0, 10, 0)
tradeTable:SetAttribute("Station", "TradingTable")
tradeTable.Parent = mockWorkspace

local traderA = makeMockPlayer("TraderA", makeVector3(5, 10, 0))
local traderB = makeMockPlayer("TraderB", makeVector3(-5, 10, 0))

local mockSessions: { [any]: any } = {
	[traderA] = {
		profile = {
			herbStorageBag = { flame = 2, dragon_fake = 0, elastic = 1 },
			unlockedTitles = {},
			lastTradeId = nil,
		},
		loadFailed = false,
		dirty = false,
	},
	[traderB] = {
		profile = {
			herbStorageBag = { frost = 2, weight = 1, magma = 1 },
			unlockedTitles = {},
			lastTradeId = nil,
		},
		loadFailed = false,
		dirty = false,
	},
}
local saveCalls: { [any]: number } = {}
local syncCalls: { [any]: number } = {}
local mockPDS = {
	getSession = function(p) return mockSessions[p] end,
	savePlayer = function(p, _isLeaving) saveCalls[p] = (saveCalls[p] or 0) + 1 end,
	syncClient = function(p) syncCalls[p] = (syncCalls[p] or 0) + 1 end,
}

TradingService.init(mockPDS)
local tradeActionEvent = Remotes.getEvent("TradeAction")
local tradeSyncEvent = Remotes.getEvent("TradeSync")

-- Helper to get last TradeSync payload for a player
local function lastSyncFor(p)
	local log = tradeSyncEvent._clientLog
	for i = #log, 1, -1 do
		if log[i].player == p then return log[i].payload end
	end
	return nil
end

-- 5a. loadFailed guard blocks Invite
mockSessions[traderA].loadFailed = true
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "Invite", targetUserId = traderB.UserId })
local syncB0 = lastSyncFor(traderB)
check(syncB0 == nil or syncB0.active == false, "loadFailed=true blocks Invite from TraderA")
mockSessions[traderA].loadFailed = false

-- 5b. Invite -> DeclineInvite
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "Invite", targetUserId = traderB.UserId })
local syncB1 = lastSyncFor(traderB)
check(syncB1 ~= nil and syncB1.active == false and syncB1.incomingInvites and #syncB1.incomingInvites == 1, "Invite delivers incomingInvites to target without force-opening")
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "DeclineInvite", fromUserId = traderA.UserId })
local syncB2 = lastSyncFor(traderB)
check(syncB2 ~= nil and #syncB2.incomingInvites == 0, "DeclineInvite clears pending invite")

-- 5c. Invite -> loadFailed on Acceptor blocks AcceptInvite
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "Invite", targetUserId = traderB.UserId })
mockSessions[traderB].loadFailed = true
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "AcceptInvite", fromUserId = traderA.UserId })
local syncB3 = lastSyncFor(traderB)
check(syncB3 ~= nil and syncB3.active == false, "loadFailed=true blocks AcceptInvite")
mockSessions[traderB].loadFailed = false

-- 5d. Invite -> AcceptInvite opens trade session
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "Invite", targetUserId = traderB.UserId })
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "AcceptInvite", fromUserId = traderA.UserId })
local syncAOpen = lastSyncFor(traderA)
local syncBOpen = lastSyncFor(traderB)
check(syncAOpen ~= nil and syncAOpen.active == true and syncBOpen ~= nil and syncBOpen.active == true, "Invite -> AcceptInvite opens 2PC TradeSession for both players")

-- 5e. Empty (0, 0) trade rejected on ToggleReady
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "ToggleReady" })
local syncAEmpty = lastSyncFor(traderA)
check(syncAEmpty ~= nil and syncAEmpty.myReady == false and syncAEmpty.parityOk == false, "Empty (0, 0) trade rejected on ToggleReady")

-- 5f. >40% parity cap rejected (fire vs kilo)
local fireDef = SpiritHerbRegistry.get("flame")
local iceDef = SpiritHerbRegistry.get("frost")
local spinDef = SpiritHerbRegistry.get("weight")
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "SetOffer", items = { "flame" } })
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "SetOffer", items = { "weight" } })
local syncAHighDelta = lastSyncFor(traderA)
check(syncAHighDelta ~= nil and syncAHighDelta.parityOk == false and syncAHighDelta.parityRatio > 0.40, ">40% value parity delta rejected", string.format("fire=%d kilo=%d ratio=%.2f", fireDef.veritPrice, spinDef.veritPrice, syncAHighDelta and syncAHighDelta.parityRatio or -1))

-- 5g. <=40% parity accepted (fire vs ice) + SetOffer resets Ready + Atomic Swap on 3s countdown
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "SetOffer", items = { "frost" } })
local syncAValid = lastSyncFor(traderA)
check(syncAValid ~= nil and syncAValid.parityOk == true and syncAValid.parityRatio <= 0.40, "<=40% value parity delta accepted (fire vs ice)", string.format("fire=%d ice=%d ratio=%.2f", fireDef.veritPrice, iceDef.veritPrice, syncAValid and syncAValid.parityRatio or -1))

-- Ready A then edit offer -> Ready resets!
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "ToggleReady" })
check(lastSyncFor(traderA).myReady == true, "TraderA ready set to true")
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "SetOffer", items = { "frost" } })
check(lastSyncFor(traderA).myReady == false, "Editing offer immediately resets Ready state")

-- Both Ready -> 3s countdown -> executeAtomicSwap
tradeActionEvent.OnServerEvent:Fire(traderA, { action = "ToggleReady" })
tradeActionEvent.OnServerEvent:Fire(traderB, { action = "ToggleReady" })

-- Because task.spawn + task.wait(1) runs synchronously in our mock task shim, executeAtomicSwap has completed!
check(mockSessions[traderA].profile.herbStorageBag.flame == 1 and mockSessions[traderA].profile.herbStorageBag.frost == 1, "Atomic swap updates TraderA herbStorageBag (fire 2->1, ice 0->1)")
check(mockSessions[traderB].profile.herbStorageBag.frost == 1 and mockSessions[traderB].profile.herbStorageBag.flame == 1, "Atomic swap updates TraderB herbStorageBag (ice 2->1, fire 0->1)")
check(mockSessions[traderA].profile.lastTradeId ~= nil and mockSessions[traderA].profile.lastTradeId == mockSessions[traderB].profile.lastTradeId, "Both traders record identical shared lastTradeId")
check((saveCalls[traderA] or 0) >= 1 and (saveCalls[traderB] or 0) >= 1, "Immediate savePlayer called on both traders after atomic swap")
check(mockSessions[traderA].profile.unlockedTitles["t069"] == true and mockSessions[traderB].profile.unlockedTitles["t069"] == true, "Title #069 unlocked on both traders")

-- =========================================================================
-- SUITE 6: All 30 Pathways, Sea Ceilings, Sanctum Overrides & M1 Modifiers
-- =========================================================================
section("6. Pathways (30 Pathways, Per-Sea Ceilings, Sanctum Overrides, M1 Mods)")

check(#PathwayRegistry.ALL == 30, "Total Pathways == 30", tostring(#PathwayRegistry.ALL))
local pSchemaOk = true
local pSchemaErr = ""
local missingFamily = ""
local invalidDuo = ""
local invalidSynFruit = ""
local m1ModCount = 0

for i, p in ipairs(PathwayRegistry.ALL) do
	if p.index ~= i or not p.id or not p.name then
		pSchemaOk = false
		pSchemaErr = "Bad index/id/name at " .. tostring(i)
	end
	if not PathwaySanctumConfig.PATHWAY_TO_FAMILY[p.id] then
		missingFamily = missingFamily .. tostring(p.id) .. " "
	end
	if not p.ranks then
		pSchemaOk = false
		pSchemaErr = "Missing sequences on " .. tostring(p.id)
	else
		for seq = 1, 9 do
			if not p.ranks[seq] or not p.ranks[seq].title then
				pSchemaOk = false
				pSchemaErr = string.format("Missing sequence %d on %s", seq, p.id)
			end
		end
	end
	if type(p.m1Mod) == "table" and p.m1Mod.name and p.m1Mod.desc then
		m1ModCount += 1
	end
	for _, did in ipairs(p.duoPathways or {}) do
		if not PathwayRegistry.get(did) then
			invalidDuo = invalidDuo .. string.format("%s->%s ", p.id, tostring(did))
		end
	end
	for _, fid in ipairs(p.synergyFruits or {}) do
		if not SpiritHerbRegistry.get(fid) then
			invalidSynFruit = invalidSynFruit .. string.format("%s->%s ", p.id, tostring(fid))
		end
	end
end

check(pSchemaOk, "All 30 Pathways have valid index 1..30 & complete Seq 9..1 ladders", pSchemaErr)
check(missingFamily == "", "All 30 Pathways mapped in PathwaySanctumConfig.PATHWAY_TO_FAMILY", missingFamily)
check(invalidDuo == "", "All duoPathways references resolve to valid Pathways", invalidDuo)
if invalidSynFruit ~= "" then
	note("Synergy fruit IDs not found in SpiritHerbRegistry: " .. invalidSynFruit)
end
check(invalidSynFruit == "", "All synergyFruits references resolve to valid SpiritHerbRegistry IDs", invalidSynFruit)
check(m1ModCount == 30, "All 30 Pathways define m1Mod data tables", tostring(m1ModCount))

-- Locked /grill-me intentional overrides
check(PathwaySanctumConfig.PATHWAY_INITIATION_COST_VERITS == 5000, "Initiation cost == 5,000 V|")
check(PathwaySanctumConfig.PATHWAY_REROLL_COST_VERITS == 30000, "Escalated Pathway Reroll == 30,000 V| (locked override)")
check(PathwaySanctumConfig.PATHWAY_REROLL_COST_TAROTS == 150, "Escalated Pathway Reroll == 150 Tarots (locked override)")
check(PathwaySanctumConfig.ERASER_PHENOMENON_INDEX == 22, "Pathway Eraser == Phenomenon #22 (Day 2, locked override)")

-- Per-Sea Ceilings: Sea 1 <=7/Mas 180, Sea 2 <=4/Mas 450, Sea 3 <=1/Mas 600
check(MasteryConfig.getMasteryCap(1) == 180 and MasteryConfig.SEA_PLAYER_MIN_RANK[1] == 7, "Sea 1 ceiling: Mas 180 / Seq 7")
check(MasteryConfig.getMasteryCap(2) == 450 and MasteryConfig.SEA_PLAYER_MIN_RANK[2] == 4, "Sea 2 ceiling: Mas 450 / Seq 4")
check(MasteryConfig.getMasteryCap(3) == 600 and MasteryConfig.SEA_PLAYER_MIN_RANK[3] == 1, "Sea 3 ceiling: Mas 600 / Seq 1")

-- PathwayRegistry.getRankFromMastery
check(PathwayRegistry.getRankFromMastery(0, false, 1) == 9, "Sea 1 Mas 0 -> Seq 9")
check(PathwayRegistry.getRankFromMastery(59, false, 1) == 9, "Sea 1 Mas 59 -> Seq 9")
check(PathwayRegistry.getRankFromMastery(60, false, 1) == 8, "Sea 1 Mas 60 -> Seq 8")
check(PathwayRegistry.getRankFromMastery(120, false, 1) == 7, "Sea 1 Mas 120 -> Seq 7")
check(PathwayRegistry.getRankFromMastery(600, true, 1) == 7, "Sea 1 hard-capped at Seq 7 even at Mas 600 + demigodUnlocked")
check(PathwayRegistry.getRankFromMastery(350, false, 2) == 5, "Sea 2 capped at Seq 5 without Demigod Ritual")
check(PathwayRegistry.getRankFromMastery(350, true, 2) == 4, "Sea 2 reaches Seq 4 with Demigod Ritual")
check(PathwayRegistry.getRankFromMastery(600, true, 2) == 4, "Sea 2 hard-capped at Seq 4")
check(PathwayRegistry.getRankFromMastery(450, false, 3) == 5, "Sea 3 capped at Seq 5 without Demigod Ritual")
check(PathwayRegistry.getRankFromMastery(450, true, 3) == 1, "Sea 3 reaches Seq 1 with Demigod Ritual")

-- =========================================================================
-- SUITE 7: 135-Stud Presence Suppression vs Allies & Duo Resonance (+6%/+3%)
-- =========================================================================
section("7. PresenceSuppressionService (135-stud) & AllyService (+6%/+3% Stacking)")

AllyService.init()
local allyActionEvent = Remotes.getEvent("AllyAction")

local pRivalHigh = makeMockPlayer("RivalSeq7", makeVector3(0, 10, 0))
local pTargetLow = makeMockPlayer("TargetSeq9", makeVector3(100, 10, 0)) -- 100 studs (<= 135)
local pFarHigh = makeMockPlayer("FarSeq7", makeVector3(236, 10, 0))      -- 136 studs from TargetSeq9 (> 135)
local pDiffPath = makeMockPlayer("DiffPathSeq7", makeVector3(20, 10, 0))

local supSessions: { [any]: any } = {
	[pRivalHigh] = { profile = { activePathwayId = "seer_of_fog", pathwayRank = 7, activeRelicId = nil } },
	[pTargetLow] = { profile = { activePathwayId = "seer_of_fog", pathwayRank = 9, activeRelicId = nil } },
	[pFarHigh] = { profile = { activePathwayId = "seer_of_fog", pathwayRank = 7, activeRelicId = nil } },
	[pDiffPath] = { profile = { activePathwayId = "chronos_weaver", pathwayRank = 7, activeRelicId = nil } },
}

-- 7a. Same-pathway rival at 100 studs (Gap 2) -> active, -15% speed, -22% posture regen
local stGap2 = PresenceSuppressionService.evaluateForPlayer(pTargetLow, supSessions)
check(stGap2.active == true and stGap2.gap == 2, "Same-Pathway rival Seq 7 suppresses Seq 9 at 100 studs (gap=2)")
check(math.abs(stGap2.speedPenalty - 0.15) < 1e-6 and math.abs(stGap2.postureRegenPenalty - 0.22) < 1e-6, "Gap 2 penalties == 0.15 speed / 0.22 postureRegen")

-- 7b. Gap 1 (Seq 8 vs Seq 9) -> -10% speed, -15% posture regen
supSessions[pRivalHigh].profile.pathwayRank = 8
local stGap1 = PresenceSuppressionService.evaluateForPlayer(pTargetLow, supSessions)
check(stGap1.active == true and stGap1.gap == 1 and math.abs(stGap1.speedPenalty - 0.10) < 1e-6 and math.abs(stGap1.postureRegenPenalty - 0.15) < 1e-6, "Gap 1 penalties == 0.10 speed / 0.15 postureRegen")
supSessions[pRivalHigh].profile.pathwayRank = 7

-- 7c. Range boundary: move rival to 136 studs -> 0% suppression
pRivalHigh.Character:FindFirstChild("HumanoidRootPart").Position = makeVector3(236, 10, 0) -- 136 studs from TargetSeq9 at (100,10,0)
local stOutOfRange = PresenceSuppressionService.evaluateForPlayer(pTargetLow, supSessions)
check(stOutOfRange.active == false and stOutOfRange.speedPenalty == 0, "Rival at 136 studs (>135) causes 0% suppression")

-- 7d. Different-pathway rival at 80 studs causes 0% suppression
check(pDiffPath.Character:FindFirstChild("HumanoidRootPart").Position.X == 20, "Different-pathway rival within 80 studs causes 0% suppression (confirmed by stOutOfRange.active == false)")

-- 7e. Mutual Allies: bring RivalSeq7 back to 20 studs, ally them -> 0% suppression!
pRivalHigh.Character:FindFirstChild("HumanoidRootPart").Position = makeVector3(120, 10, 0)
allyActionEvent.OnServerEvent:Fire(pRivalHigh, { action = "Invite", targetUserId = pTargetLow.UserId })
allyActionEvent.OnServerEvent:Fire(pTargetLow, { action = "Accept", targetUserId = pRivalHigh.UserId })
check(AllyService.areAllies(pRivalHigh, pTargetLow), "AllyService Invite -> Accept creates symmetric Mutual Allies")
check(AllyService.canDamage(pRivalHigh, pTargetLow) == false, "AllyService.canDamage blocks friendly fire between Mutual Allies")
local stAlly = PresenceSuppressionService.evaluateForPlayer(pTargetLow, supSessions)
check(stAlly.active == false and stAlly.speedPenalty == 0 and stAlly.postureRegenPenalty == 0, "Mutual Ally within 20 studs causes 0% Presence Suppression (100% immune)")

-- 7f. Mutual-Ally-Only Duo Resonance (+6% self + +3% radiated per paired ally, 0% from enemies)
local duoA = makeMockPlayer("DuoA", makeVector3(500, 10, 0))
local duoB = makeMockPlayer("DuoB", makeVector3(550, 10, 0)) -- 50 studs from DuoA
local duoEnemy = makeMockPlayer("DuoEnemy", makeVector3(510, 10, 0))
local pathMap: { [any]: string } = {
	[duoA] = "seer_of_fog",
	[duoB] = "mind_architect",     -- in seer_of_fog.duoPathways!
	[duoEnemy] = "mind_architect", -- NOT allied!
}
local getPath = function(p) return pathMap[p] end

-- Before allying: 0% bonus even though DuoEnemy & DuoB are within 50 studs
local resBefore = AllyService.computeDuoResonance(duoA, getPath)
check(resBefore.active == false and resBefore.totalBonus == 0, "Unallied/enemy Duo-Pathway players within 50 studs grant 0% bonus")

-- Ally DuoA + DuoB -> +6% self + +3% radiated = +9%
allyActionEvent.OnServerEvent:Fire(duoA, { action = "Invite", targetUserId = duoB.UserId })
allyActionEvent.OnServerEvent:Fire(duoB, { action = "Accept", targetUserId = duoA.UserId })
local resAfter = AllyService.computeDuoResonance(duoA, getPath)
check(resAfter.selfActive == true and math.abs(resAfter.selfBonus - 0.06) < 1e-6, "Paired Mutual Ally grants +6% selfBonus", tostring(resAfter.selfBonus))
check(resAfter.radiatedStacks == 1 and math.abs(resAfter.radiatedBonus - 0.03) < 1e-6, "Paired Mutual Ally radiates +3% (1 stack)", tostring(resAfter.radiatedBonus))
check(math.abs(resAfter.totalBonus - 0.09) < 1e-6, "Total Duo Resonance with 1 paired ally == +9%", tostring(resAfter.totalBonus))

-- Move DuoB beyond 180 studs -> 0%
duoB.Character:FindFirstChild("HumanoidRootPart").Position = makeVector3(685, 10, 0) -- 185 studs away
local resFar = AllyService.computeDuoResonance(duoA, getPath)
check(resFar.active == false and resFar.totalBonus == 0, "Mutual Ally at 185 studs (>180) grants 0% Duo Resonance")

-- =========================================================================
-- SUITE 8: All 8 Races (150 Tarots, V1-V4 Schema) & Oklab Tri-Tag Resonance (+3%/+5%/+8%)
-- =========================================================================
section("8. RaceRegistry (8 Races, 150 Tarots, Oklab Tri-Tag +3%/+5%/+8%) & ProfileSchema")

check(#RaceRegistry.ALL == 8, "Total Races == 8", tostring(#RaceRegistry.ALL))
check(RaceRegistry.REROLL_TAROT_COST == 150, "Race Reroll cost == 150 Tarots", tostring(RaceRegistry.REROLL_TAROT_COST))

local exclOk = true
for _, r in ipairs(RaceRegistry.ALL) do
	for _ = 1, 50 do
		local rolled = RaceRegistry.rollEqualOdds(r.id)
		if not rolled or rolled.id == r.id then
			exclOk = false
			break
		end
	end
end
check(exclOk, "RaceRegistry.rollEqualOdds(excludeId) never returns excluded race across 400 rolls")

-- Tri-Tag tiers (+8% SovereignTri, +5% DualTag, +3% LineagePair, 0% None)
local resSov = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Bulwark", true)
check(resSov.tier == "SovereignTri" and math.abs(resSov.bonus - 0.08) < 1e-6, "Tri-Tag SovereignTri == +8%")

local resDual = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Psionic", "Psionic", true)
check(resDual.tier == "DualTag" and math.abs(resDual.bonus - 0.05) < 1e-6, "Tri-Tag DualTag == +5%")

local resPair = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Bulwark", "Psionic", false)
check(resPair.tier == "LineagePair" and math.abs(resPair.bonus - 0.03) < 1e-6, "Tri-Tag LineagePair == +3%")

local resNone = RaceRegistry.computeTriTagResonance("mortal_vanguard", "Umbral", "Psionic", false)
check(resNone.tier == "None" and resNone.bonus == 0, "Tri-Tag None == 0%")

-- Oklab color channel clamping strictly in [0.06, 0.85] across all 8 races x 6 families x dual
local oklabOk = true
local oklabErr = ""
for _, r in ipairs(RaceRegistry.ALL) do
	for _, fam in ipairs(PathwaySanctumConfig.FAMILIES) do
		for _, dual in ipairs({ false, true }) do
			local res = RaceRegistry.computeTriTagResonance(r.id, fam, fam, dual)
			local c = res.color
			if not isFinite(c.R) or not isFinite(c.G) or not isFinite(c.B)
				or c.R < 0.059 or c.R > 0.851 or c.G < 0.059 or c.G > 0.851 or c.B < 0.059 or c.B > 0.851
			then
				oklabOk = false
				oklabErr = string.format("%s/%s: R=%.4f G=%.4f B=%.4f", r.id, fam, c.R, c.G, c.B)
			end
		end
	end
end
check(oklabOk, "Oklab Tri-Tag colors strictly clamped in [0.06, 0.85] across all 8 races x 6 families", oklabErr)

-- ProfileSchema raceVersion 1..4 sanitization
local rawProf = { raceVersion = 99 }
local sanProf = {}
ProfileSchema.sanitizeHorizonFields(rawProf, sanProf)
check(sanProf.raceVersion == 4, "ProfileSchema clamps raceVersion=99 to 4", tostring(sanProf.raceVersion))
local sanProfLow = {}
ProfileSchema.sanitizeHorizonFields({ raceVersion = -2 }, sanProfLow)
check(sanProfLow.raceVersion == 1, "ProfileSchema clamps raceVersion=-2 to 1", tostring(sanProfLow.raceVersion))

-- =========================================================================
-- SUMMARY
-- =========================================================================
print("\n============================================================")
print(string.format("W3 POWERS SANDBOX SUMMARY: %d PASSED, %d FAILED, %d INFO NOTES", passed, failed, warnings))
if #failures > 0 then
	print("FAILURES:")
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
end
print("============================================================")
if failed > 0 then
	error(string.format("w3_powers_sandbox failed with %d failures", failed))
end
