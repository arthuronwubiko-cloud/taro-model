--!nonstrict
-- Wave 2 Combat, Scaling, LagComp, Grapple, Weapons, Styles & VFX Headless Sandbox Suite
-- Executes directly under `/tmp/luau_bin/luau tests/sandbox/w2_combat_sandbox.luau`
-- Zero DataStore writes. Zero modifications to roblox/src/.

-- =========================================================================
-- 0. HEADLESS ROBLOX API MOCK SHIM (ZERO DATASTORE WRITES)
-- =========================================================================
local virtualClock = 100.0
local scheduledTasks: { { runAt: number, fn: () -> () } } = {}
local dataStoreWriteAttempts = 0

local function advanceClock(dt: number)
	virtualClock += dt
	local i = 1
	while i <= #scheduledTasks do
		local item = scheduledTasks[i]
		if item.runAt <= virtualClock then
			table.remove(scheduledTasks, i)
			item.fn()
		else
			i += 1
		end
	end
end

local function makeSignal()
	local listeners: { (...any) -> () } = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return {
				Disconnect = function()
					for idx, l in ipairs(listeners) do
						if l == fn then
							table.remove(listeners, idx)
							break
						end
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, fn in ipairs(table.clone(listeners)) do
				fn(...)
			end
		end,
	}
end

-- Override os.clock with deterministic virtual clock for ring-buffer / cooldown testing
local origOs = os
os = setmetatable({
	clock = function()
		return virtualClock
	end,
	time = function()
		return math.floor(1700000000 + virtualClock)
	end,
}, { __index = origOs })

tick = function()
	return virtualClock
end

task = {
	spawn = function(fn, ...)
		return fn(...)
	end,
	delay = function(sec, fn, ...)
		local args = { ... }
		table.insert(scheduledTasks, {
			runAt = virtualClock + (tonumber(sec) or 0),
			fn = function()
				fn(table.unpack(args))
			end,
		})
	end,
	wait = function(sec)
		virtualClock += (tonumber(sec) or 0.016)
		return sec or 0.016
	end,
}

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
			return string.format("Color3(%.3f,%.3f,%.3f)", self.R, self.G, self.B)
		end,
	})
end
Color3 = {
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
}

-- Vector2 & UDim2
Vector2 = {
	new = function(x, y) return { X = x or 0, Y = y or 0, __type = "Vector2" } end,
}
UDim2 = {
	new = function(xs, xo, ys, yo) return { xs = xs, xo = xo, ys = ys, yo = yo, __type = "UDim2" } end,
	fromScale = function(xs, ys) return { xs = xs, xo = 0, ys = ys, yo = 0, __type = "UDim2" } end,
	fromOffset = function(xo, yo) return { xs = 0, xo = xo, ys = 0, yo = yo, __type = "UDim2" } end,
}

-- Vector3
local Vector3MT
local function makeVec3(x: number, y: number, z: number)
	return setmetatable({ X = x, Y = y, Z = z, __type = "Vector3" }, Vector3MT)
end
Vector3MT = {
	__add = function(a, b) return makeVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return makeVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__unm = function(a) return makeVec3(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b)
		if type(b) == "number" then
			return makeVec3(a.X * b, a.Y * b, a.Z * b)
		elseif type(a) == "number" then
			return makeVec3(b.X * a, b.Y * a, b.Z * a)
		end
		return makeVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end,
	__div = function(a, b)
		if type(b) == "number" then
			return makeVec3(a.X / b, a.Y / b, a.Z / b)
		end
		return makeVec3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
	end,
	__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m == 0 then return makeVec3(0, 0, 0) end
			return makeVec3(self.X / m, self.Y / m, self.Z / m)
		elseif k == "Lerp" then
			return function(s, other, alpha)
				local a = math.clamp(alpha or 0, 0, 1)
				return makeVec3(
					s.X + (other.X - s.X) * a,
					s.Y + (other.Y - s.Y) * a,
					s.Z + (other.Z - s.Z) * a
				)
			end
		elseif k == "Dot" then
			return function(s, other)
				return s.X * other.X + s.Y * other.Y + s.Z * other.Z
			end
		end
		return nil
	end,
	__tostring = function(self)
		return string.format("Vector3(%.2f,%.2f,%.2f)", self.X, self.Y, self.Z)
	end,
}
Vector3 = {
	new = function(x, y, z) return makeVec3(x or 0, y or 0, z or 0) end,
	zero = makeVec3(0, 0, 0),
	yAxis = makeVec3(0, 1, 0),
}

-- CFrame
local CFrameMT
local function makeCF(pos, look)
	return setmetatable({
		Position = pos or makeVec3(0, 0, 0),
		LookVector = look or makeVec3(0, 0, -1),
		__type = "CFrame",
	}, CFrameMT)
end
CFrameMT = {
	__index = {
		ToOrientation = function(self)
			local look = self.LookVector
			if type(look) == "table" and look.X ~= nil and look.Y ~= nil and look.Z ~= nil then
				local rx = math.asin(math.clamp(look.Y, -1, 1))
				local ry = math.atan2(-look.X, -look.Z)
				return rx, ry, 0
			end
			return 0, 0, 0
		end,
	},
	__mul = function(a, b)
		if type(b) == "table" and b.__type == "CFrame" then
			return makeCF(a.Position + b.Position, a.LookVector)
		end
		return a
	end,
	__sub = function(a, v)
		if type(v) == "table" and v.__type == "Vector3" then
			return makeCF(a.Position - v, a.LookVector)
		end
		return a
	end,
	__add = function(a, v)
		if type(v) == "table" and v.__type == "Vector3" then
			return makeCF(a.Position + v, a.LookVector)
		end
		return a
	end,
}
CFrame = {
	new = function(a, b, c)
		if type(a) == "table" and a.__type == "Vector3" then
			local look = if type(b) == "table" and b.__type == "Vector3" then (b - a).Unit else makeVec3(0, 0, -1)
			return makeCF(a, look)
		end
		return makeCF(makeVec3(a or 0, b or 0, c or 0), makeVec3(0, 0, -1))
	end,
	Angles = function() return makeCF(makeVec3(0, 0, 0), makeVec3(0, 0, -1)) end,
	lookAt = function(from, to) return makeCF(from, (to - from).Unit) end,
}

-- Enum, TweenInfo, FloatCurveKey, RaycastParams
local enumMT = {
	__index = function(self, k)
		local v = { Name = k, Value = 1 }
		rawset(self, k, v)
		return v
	end,
}
Enum = setmetatable({}, {
	__index = function(self, k)
		local sub = setmetatable({}, enumMT)
		rawset(self, k, sub)
		return sub
	end,
})

TweenInfo = {
	new = function(t, style, dir) return { Time = t or 0.1, Style = style, Direction = dir } end,
}
FloatCurveKey = {
	new = function(t, v) return { Time = t, Value = v } end,
}
RaycastParams = {
	new = function() return { FilterType = nil, FilterDescendantsInstances = {} } end,
}

-- typeof supporting custom __type
local _origType = type
function typeof(x: any): string
	if _origType(x) == "table" and _origType(x.__type) == "string" then
		return x.__type
	end
	return _origType(x)
end

-- Mock Instance tree
local function makeInstance(className: string, name: string?)
	local inst: any = {
		Died = makeSignal(),
		Destroying = makeSignal(),
		CharacterRemoving = makeSignal(),
		ClassName = className,
		Name = name or className,
		Parent = nil,
		_children = {},
		_attrs = {},
		_type = "Instance",
		__type = "Instance",
		Position = makeVec3(0, 0, 0),
		CFrame = makeCF(makeVec3(0, 0, 0)),
		Size = makeVec3(1, 1, 1),
		Transparency = 0,
		Health = 100,
		MaxHealth = 100,
		WalkSpeed = 18,
		AssemblyLinearVelocity = makeVec3(0, 0, 0),
		SoundId = "",
		Volume = 0,
		PlaybackSpeed = 1,
		TimePosition = 0,
		Enabled = false,
		Visible = true,
		Text = "",
		TextTransparency = 0,
		TextStrokeTransparency = 0,
		Value = 0,
		OnServerEvent = makeSignal(),
		OnClientEvent = makeSignal(),
		_firedAllClients = {},
	}
	function inst:IsA(cls: string): boolean
		if self.ClassName == cls then return true end
		if cls == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart") then return true end
		return false
	end
	function inst:GetChildren() return self._children end
	function inst:FindFirstChild(childName: string)
		for _, c in ipairs(self._children) do
			if c.Name == childName then return c end
		end
		return nil
	end
	function inst:WaitForChild(childName: string)
		return self:FindFirstChild(childName)
	end
	function inst:FindFirstChildOfClass(cls: string)
		for _, c in ipairs(self._children) do
			if c.ClassName == cls or c:IsA(cls) then return c end
		end
		return nil
	end
	function inst:FindFirstAncestorOfClass(cls: string)
		local cur = self.Parent
		while cur do
			if cur.ClassName == cls or (cur.IsA and cur:IsA(cls)) then return cur end
			cur = cur.Parent
		end
		return nil
	end
	function inst:SetAttribute(k: string, v: any) self._attrs[k] = v end
	function inst:GetAttribute(k: string) return self._attrs[k] end
	function inst:Destroy()
		if self.Parent and self.Parent._children then
			for idx, c in ipairs(self.Parent._children) do
				if c == self then
					table.remove(self.Parent._children, idx)
					break
				end
			end
		end
		self.Parent = nil
	end
	function inst:Clone()
		local c = makeInstance(self.ClassName, self.Name)
		c.Position = self.Position
		c.Size = self.Size
		return c
	end
	function inst:TakeDamage(amt: number)
		self.Health = math.max(0, self.Health - amt)
	end
	function inst:Play() self._played = true end
	function inst:Stop() self._played = false end
	function inst:SetWaveformKeys(keys) self._waveform = keys end
	function inst:FireAllClients(payload) table.insert(self._firedAllClients, payload) end
	function inst:FireClient(_, payload) table.insert(self._firedAllClients, payload) end
	function inst:GetPlayingAnimationTracks() return {} end
	return setmetatable(inst, {
		__newindex = function(t, k, v)
			if k == "Parent" then
				local old = rawget(t, "Parent")
				if old and old._children then
					for idx, c in ipairs(old._children) do
						if c == t then table.remove(old._children, idx) break end
					end
				end
				rawset(t, "Parent", v)
				if v and v._children then
					table.insert(v._children, t)
				end
			else
				rawset(t, k, v)
			end
		end,
	})
end

Instance = {
	new = function(cls: string, parent: any?)
		local obj = makeInstance(cls, cls)
		if parent then obj.Parent = parent end
		return obj
	end,
}

-- Mock Roblox Services
local mockPlayersList: { any } = {}
local playerRemovingSig = makeSignal()
local PlayersService: any = {
	LocalPlayer = nil,
	PlayerRemoving = playerRemovingSig,
	GetPlayers = function() return mockPlayersList end,
	GetPlayerByUserId = function(_, uid: number)
		for _, p in ipairs(mockPlayersList) do
			if p.UserId == uid then return p end
		end
		return nil
	end,
	GetPlayerFromCharacter = function(_, char: any)
		for _, p in ipairs(mockPlayersList) do
			if p.Character == char then return p end
		end
		return nil
	end,
}

local heartbeatSig = makeSignal()
local renderStepBindings: { [string]: (number) -> () } = {}
local RunServiceMock: any = {
	Heartbeat = heartbeatSig,
	BindToRenderStep = function(_, name: string, _prio: number, fn: (number) -> ())
		renderStepBindings[name] = fn
	end,
	IsStudio = function() return true end,
	IsServer = function() return true end,
	IsClient = function() return false end,
}

local mockRaycastResult: any = nil
local mockBoundsParts: { any } = {}
local WorkspaceMock: any = makeInstance("Workspace", "Workspace")
WorkspaceMock.UseFixedSimulation = false
WorkspaceMock.CurrentCamera = makeInstance("Camera", "Camera")
function WorkspaceMock:GetServerTimeNow() return virtualClock end
function WorkspaceMock:Raycast() return mockRaycastResult end
function WorkspaceMock:GetPartBoundsInRadius(_pos, _rad) return mockBoundsParts end

local SoundServiceMock = makeInstance("SoundService", "SoundService")
local LightingMock = makeInstance("Lighting", "Lighting")
local taggedObjects: { [string]: { any } } = {}
local CollectionServiceMock = {
	GetTagged = function(_, tag: string) return taggedObjects[tag] or {} end,
}
local TweenServiceMock = {
	Create = function(_, target, _info, goal)
		local completedSig = makeSignal()
		return {
			Completed = completedSig,
			Play = function()
				for k, v in pairs(goal) do
					target[k] = v
				end
				completedSig:Fire()
			end,
			Cancel = function() end,
		}
	end,
}
local AssetServiceMock = {}

-- Zero DataStore writes guard
local DataStoreServiceMock = {
	GetDataStore = function()
		return {
			SetAsync = function() dataStoreWriteAttempts += 1 error("FORBIDDEN DataStore SetAsync in sandbox!") end,
			UpdateAsync = function() dataStoreWriteAttempts += 1 error("FORBIDDEN DataStore UpdateAsync in sandbox!") end,
			RemoveAsync = function() dataStoreWriteAttempts += 1 error("FORBIDDEN DataStore RemoveAsync in sandbox!") end,
			GetAsync = function() return nil end,
		}
	end,
}

-- Virtual ReplicatedStorage & Module Router
local ReplicatedStorageMock = makeInstance("ReplicatedStorage", "ReplicatedStorage")
local SharedFolder = makeInstance("Folder", "Shared")
SharedFolder.Parent = ReplicatedStorageMock
local ServerFolder = makeInstance("Folder", "Server")

-- Map virtual ModuleScript instances -> real Luau relative paths
local modulePathByName: { [string]: string } = {
	CombatConfig = "../../src/shared/CombatConfig",
	MasteryConfig = "../../src/shared/MasteryConfig",
	StatConfig = "../../src/shared/StatConfig",
	CombatStyleRegistry = "../../src/shared/CombatStyleRegistry",
	WeaponsCatalog = "../../src/shared/WeaponsCatalog",
	HarborGrappleConfig = "../../src/shared/HarborGrappleConfig",
	PathwaySanctumConfig = "../../src/shared/PathwaySanctumConfig",
	BossAccessoryRegistry = "../../src/shared/BossAccessoryRegistry",
	BoundRelicRegistry = "../../src/shared/BoundRelicRegistry",
	AccessoriesAndPassives = "../../src/shared/AccessoriesAndPassives",
	RaceRegistry = "../../src/shared/RaceRegistry",
	EquipmentStatAggregator = "../../src/shared/EquipmentStatAggregator",
	Remotes = "../../src/shared/Remotes",
	LagCompService = "../../src/server/LagCompService",
	GrappleService = "../../src/server/GrappleService",
	StatService = "../../src/server/StatService",
	VfxController = "../../src/client/VfxController",
	PathwayRegistry = "../../src/shared/Pathways/PathwayRegistry",
	Pathways_01_10 = "../../src/shared/Pathways/Pathways_01_10",
	Pathways_11_20 = "../../src/shared/Pathways/Pathways_11_20",
	Pathways_21_30 = "../../src/shared/Pathways/Pathways_21_30",
	RemoteSanitizer = "../../src/shared/RemoteSanitizer",
	BinaryPacketCodec = "../../src/shared/BinaryPacketCodec",
	LegacyIdMigrationService = "../../src/shared/LegacyIdMigrationService",
}

local PathwaysFolder = makeInstance("Folder", "Pathways")
PathwaysFolder.Parent = SharedFolder

for modName in pairs(modulePathByName) do
	local m = makeInstance("ModuleScript", modName)
	if modName == "PathwayRegistry" or string.match(modName, "^Pathways_") then
		m.Parent = PathwaysFolder
	else
		m.Parent = SharedFolder
	end
end

-- Override require so both string paths and mock ModuleScript instances load live src/ files
-- Supports __SANDBOX_REQUIRE closure injection (for Luau safeenv bundling with live src/ files)
local _origRequire = require
local _loadedCache: { [string]: any } = {}
local function _resolveModName(target: any): string?
	if type(target) == "table" and type(target.Name) == "string" then
		return target.Name
	end
	if type(target) == "string" then
		local leaf = string.match(target, "([^/]+)$")
		return leaf
	end
	return nil
end

function require(target: any): any
	local g: any = getfenv(0)
	local leaf = _resolveModName(target)
	if g and type(g.__SANDBOX_REQUIRE) == "function" and leaf then
		return g.__SANDBOX_REQUIRE(leaf)
	end
	if type(target) == "string" then
		return _origRequire(target)
	end
	if leaf and modulePathByName[leaf] then
		local path = modulePathByName[leaf]
		if _loadedCache[path] == nil then
			_loadedCache[path] = _origRequire(path)
		end
		return _loadedCache[path]
	end
	error("Sandbox require: unknown target " .. tostring(target))
end

-- Expose shim globals to bundled live modules via __SANDBOX_SHIM_READY
script = { Parent = SharedFolder }

game = {
	GetService = function(_, name: string)
		if name == "Players" then return PlayersService end
		if name == "ReplicatedStorage" then return ReplicatedStorageMock end
		if name == "RunService" then return RunServiceMock end
		if name == "Workspace" then return WorkspaceMock end
		if name == "SoundService" then return SoundServiceMock end
		if name == "Lighting" then return LightingMock end
		if name == "CollectionService" then return CollectionServiceMock end
		if name == "TweenService" then return TweenServiceMock end
		if name == "AssetService" then return AssetServiceMock end
		if name == "DataStoreService" then return DataStoreServiceMock end
		return makeInstance("Folder", name)
	end,
}

-- =========================================================================
-- TEST RUNNER HELPERS
-- =========================================================================
local passed = 0
local failed = 0
local specDrifts = 0
local results: { string } = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function check(cond: boolean, label: string, detail: string?)
	if cond then
		passed += 1
		table.insert(results, "[PASS] " .. label)
	else
		failed += 1
		local msg = if detail then ("[FAIL] " .. label .. " -- " .. detail) else ("[FAIL] " .. label)
		table.insert(results, msg)
		print(msg)
	end
end

local function flagDrift(cond: boolean, label: string, detail: string)
	if cond then
		passed += 1
		table.insert(results, "[PASS] " .. label)
	else
		specDrifts += 1
		local msg = "[DRIFT] " .. label .. " -- " .. detail
		table.insert(results, msg)
		print(msg)
	end
end

local function section(title: string)
	print("\n=== " .. title .. " ===")
end

local function makeMockPlayer(userId: number, name: string, pos: any, pingSec: number?)
	local plr = makeInstance("Player", name)
	plr.UserId = userId
	plr.Parent = PlayersService
	local char = makeInstance("Model", name)
	local hum = makeInstance("Humanoid", "Humanoid")
	hum.Health = 100
	hum.MaxHealth = 100
	hum.Parent = char
	local hrp = makeInstance("Part", "HumanoidRootPart")
	hrp.Position = pos
	hrp.CFrame = CFrame.new(pos)
	hrp.Parent = char
	local head = makeInstance("Part", "Head")
	head.Position = pos + Vector3.new(0, 2, 0)
	head.Parent = char
	plr.Character = char
	local playerGui = makeInstance("Folder", "PlayerGui")
	playerGui.Parent = plr
	function plr:GetNetworkPing()
		return pingSec or 0
	end
	table.insert(mockPlayersList, plr)
	return plr, char, hum, hrp
end

-- =========================================================================
-- LOAD LIVE MODULES
-- =========================================================================
local CombatConfig = require("../../src/shared/CombatConfig")
local MasteryConfig = require("../../src/shared/MasteryConfig")
local StatConfig = require("../../src/shared/StatConfig")
local CombatStyleRegistry = require("../../src/shared/CombatStyleRegistry")
local WeaponsCatalog = require("../../src/shared/WeaponsCatalog")
local HarborGrappleConfig = require("../../src/shared/HarborGrappleConfig")
local PathwaySanctumConfig = require("../../src/shared/PathwaySanctumConfig")
local EquipmentStatAggregator = require("../../src/shared/EquipmentStatAggregator")
local Remotes = require("../../src/shared/Remotes")
local StatService = require("../../src/server/StatService")
local LagCompService = require("../../src/server/LagCompService")

-- Ensure GrappleService script.Parent points to ServerFolder (no AllyService/EnemyAIServer crash)
script = { Parent = ServerFolder }
local GrappleService = require("../../src/server/GrappleService")

-- =========================================================================
-- SUITE 1: M1 STRINGS, 1.75s POWER BOMB HIT-STUN & [COUNTER QUEUED] REVERSAL
-- =========================================================================
section("1. M1 Strings, 1.75s Hit-Stun & Frame-1 [COUNTER QUEUED] Reversal")

check(CombatConfig.COMBO_HITS == 5, "COMBO_HITS == 5", tostring(CombatConfig.COMBO_HITS))
check(CombatConfig.POWER_BOMB_STEP == 5, "POWER_BOMB_STEP == 5", tostring(CombatConfig.POWER_BOMB_STEP))
check(#CombatConfig.COMBO_MULTIPLIERS == 5 and CombatConfig.COMBO_MULTIPLIERS[5] == 1.55,
	"COMBO_MULTIPLIERS 5-hit curve ends at 1.55x", tostring(CombatConfig.COMBO_MULTIPLIERS[5]))
check(CombatConfig.BUFFERED_STUN_SEC == 1.75, "BUFFERED_STUN_SEC == 1.75s", tostring(CombatConfig.BUFFERED_STUN_SEC))
check(CombatConfig.HITSTUN_DECAY_START == 13 and CombatConfig.HITSTUN_FLOOR == 0.20 and CombatConfig.HITSTUN_BUFFERED_HIT_CAP == 16,
	"Hit-stun decay (start=13, floor=0.20, cap=16)")
check(CombatConfig.ADDITIVE_BONUS_CAP == 0.85, "ADDITIVE_BONUS_CAP == 0.85", tostring(CombatConfig.ADDITIVE_BONUS_CAP))

-- Simulate 1.75s stun + mid-stun [COUNTER QUEUED] Frame-1 reversal matching Main.server.luau:930-956
do
	local stunUntil = virtualClock + CombatConfig.BUFFERED_STUN_SEC
	local bufferedKey: string? = nil
	local replayedAt: number? = nil
	local replayedAction: string? = nil

	local function submitAction(action: string, isReplay: boolean)
		if not isReplay and virtualClock < stunUntil then
			if action == "Dodge" or action == "Parry" or action == "Z" then
				bufferedKey = action
				local scheduledFor = stunUntil
				local delaySec = math.max(0.01, stunUntil - virtualClock)
				task.delay(delaySec, function()
					if stunUntil == scheduledFor and bufferedKey == action then
						bufferedKey = nil
						submitAction(action, true)
					end
				end)
			end
			return
		end
		replayedAt = virtualClock
		replayedAction = action
	end

	-- Mid-stun at +0.60s: queue "Parry"
	advanceClock(0.60)
	submitAction("Parry", false)
	check(bufferedKey == "Parry" and replayedAction == nil, "Mid-stun Parry queues [COUNTER QUEUED] without firing early")

	-- Advance to stun expiry (+1.15s => total 1.75s)
	advanceClock(1.15)
	check(replayedAction == "Parry" and replayedAt ~= nil and math.abs(replayedAt - stunUntil) < 1e-6,
		"Frame-1 [COUNTER QUEUED] Parry replays immediately at stunUntil (1.75s)",
		string.format("replayed=%s delta=%.4f", tostring(replayedAction), (replayedAt or 0) - stunUntil))
end

-- =========================================================================
-- SUITE 2: LagCompService 200ms (12-Tick) RING-BUFFER & >220ms SPOOF CHECK
-- =========================================================================
section("2. LagCompService 200ms (12-Tick) Ring-Buffer & >220ms Spoof Rejection")

check(CombatConfig.LAG_COMP_WINDOW_SEC == 0.20, "LAG_COMP_WINDOW_SEC == 0.20s")
check(CombatConfig.LAG_COMP_TICKS == 12, "LAG_COMP_TICKS == 12")
check(CombatConfig.LAG_COMP_MAX_REWIND_STUDS == 18, "LAG_COMP_MAX_REWIND_STUDS == 18")

LagCompService.init()
check(LagCompService.getSimulationMode() == "Heartbeat", "LagCompService boots in Heartbeat mode when UseFixedSimulation=false", LagCompService.getSimulationMode())

local attackerPlr, _, _, attackerHrp = makeMockPlayer(101, "Attacker", Vector3.new(0, 10, 0), 0.20)
local targetPlr, _, _, targetHrp = makeMockPlayer(102, "Target", Vector3.new(0, 10, 0), 0.05)

-- Step 15 ticks at 1/60s moving target at +60 studs/s along X (1 stud/tick)
-- After 15 ticks: livePos.X = 15.0; 6 ticks ago (100ms) -> X ~ 9.0; 12 ticks ago (200ms) -> X ~ 3.0
for tickIdx = 1, 15 do
	targetHrp.Position = Vector3.new(tickIdx, 10, 0)
	advanceClock(1 / 60)
	heartbeatSig:Fire(1 / 60)
end

local rewound100 = LagCompService.getRewoundPosition(targetPlr, 0.10)
check(rewound100 ~= nil and math.abs(rewound100.X - 9.0) <= 1.2,
	"LagCompService 100ms rewind brackets ring-buffer accurately (~X=9.0)",
	if rewound100 then string.format("X=%.2f", rewound100.X) else "nil")

-- Attacker has 200ms RTT -> 100ms one-way latency -> hitting X=9.0 with radius 2.5 should PASS
local hitValid = LagCompService.validateHitSphere(attackerPlr, targetPlr, Vector3.new(9.0, 10, 0), 2.5)
check(hitValid == true, "LagCompService validateHitSphere accepts valid 100ms-rewound hit")

-- Max rewind clamp test: move target 50 studs in 1 tick (teleport/dash) -> rewind must clamp to <= 18 studs from livePos
targetHrp.Position = Vector3.new(65, 10, 0)
local rewoundClamped = LagCompService.getRewoundPosition(targetPlr, 0.20)
local dev = if rewoundClamped then (rewoundClamped - targetHrp.Position).Magnitude else 999
check(math.abs(dev - 18.0) <= 0.05, "LagCompService clamps max rewind deviation to 18 studs", string.format("dev=%.2f", dev))

-- Restore target to X=15 for >220ms spoof rejection probe
targetHrp.Position = Vector3.new(15, 10, 0)
local spoofAttacker = makeMockPlayer(103, "SpoofAttacker", Vector3.new(0, 10, 0), 0.60) -- 600ms RTT => 300ms one-way (> 220ms!)
local spoofAccepted = LagCompService.validateHitSphere(spoofAttacker, targetPlr, Vector3.new(4.0, 10, 0), 2.5)
flagDrift(spoofAccepted == false,
	"LagCompService rejects >220ms ping spoof (600ms RTT / 300ms one-way)",
	"P1 SPEC DRIFT: LagCompService.luau:196 clamps ping*0.5 to 0.20s instead of rejecting >0.22s spoof (returned " .. tostring(spoofAccepted) .. ")")

-- =========================================================================
-- SUITE 3: DEFENSIVE & MOVEMENT GRAMMAR (B BLOCK, R-PARRY, Q DASH, GEPPO, FLASH-STEP, HAKI)
-- =========================================================================
section("3. Defensive & Movement Grammar (Parry, Block, Dash, Geppo, Flash-Step, Haki)")

flagDrift(CombatConfig.PARRY_ACTIVE_SEC == 0.28 and CombatConfig.PARRY_WINDOW_SEC == 0.28,
	"R-Parry active window == 0.28s",
	string.format("P1 SPEC DRIFT: CombatConfig.luau:28,30 has PARRY_ACTIVE_SEC=%.2fs, PARRY_WINDOW_SEC=%.2fs (spec 0.28s)",
		CombatConfig.PARRY_ACTIVE_SEC, CombatConfig.PARRY_WINDOW_SEC))

check(CombatConfig.PARRY_KEY == "R" and CombatConfig.PARRY_WHIFF_SEC == 0.42 and CombatConfig.PARRY_REFLECT_RATIO == 0.65,
	"R-Parry key, 0.42s whiff & 0.65 reflect ratio")
check(CombatConfig.HOLD_BLOCK_POSTURE_MAX == 100 and CombatConfig.GUARD_BREAK_STAGGER_SEC == 1.4,
	"HoldBlock Posture max=100 & Guard Break stagger=1.4s")
check(CombatConfig.DODGE_IFRAME_SEC == 0.42 and CombatConfig.DODGE_COOLDOWN_SEC == 0.95 and CombatConfig.DODGE_STAMINA_COST == 22,
	"Q Dash iFrames=0.42s, CD=0.95s, cost=22")
check(CombatConfig.AIR_STEP_ENERGY_COST == 8 and PathwaySanctumConfig.AIR_STEP_TEACHER_COST_VERITS == 10000,
	"Space Geppo energyCost=8 & teacher price=10,000 V|")
check(CombatConfig.FLASH_STEP_ENERGY_COST == 12 and CombatConfig.FLASH_STEP_COOLDOWN_SEC == 5.5 and CombatConfig.FLASH_STEP_MAX_RANGE == 78,
	"T Flash-Step cost=12, CD=5.5s, range=78")
check(CombatConfig.AURA_BASE_DAMAGE_BONUS == 0.12 and CombatConfig.AURA_STAGE_BONUS == 0.04 and CombatConfig.AURA_BASE_DR == 0.15,
	"Buso Haki (J) baseDmg=+12%, stage=+4%, baseDR=15%")
check(CombatConfig.ELEMENTAL_BAR_MAX == 10 and CombatConfig.ELEMENTAL_BAR_MAX_SCALED == 20,
	"Logia Elemental Reflex bar 10..20 (bypassed by Buso Haki)")

flagDrift(CombatConfig.INSTINCT_MAX_DODGES == 3,
	"Instinct (K) base dodges == 3 (3->8 scale)",
	string.format("P1 SPEC DRIFT: CombatConfig.luau:81 sets INSTINCT_MAX_DODGES=%d (+%d cap => %d..%d instead of 3..8)",
		CombatConfig.INSTINCT_MAX_DODGES, EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP,
		CombatConfig.INSTINCT_MAX_DODGES, CombatConfig.INSTINCT_MAX_DODGES + EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP))

-- =========================================================================
-- SUITE 4: 100 V| TINGEN HARBOR GRAPPLE (SLOT [3]) LIVE GrappleService TEST
-- =========================================================================
section("4. 100 V| Tingen Harbor Grapple (Slot [3]) Live GrappleService Execution")

check(HarborGrappleConfig.veritPrice == 100, "Tingen Harbor Grapple price == 100 V|", tostring(HarborGrappleConfig.veritPrice))
check(HarborGrappleConfig.slot == 3, "Tingen Harbor Grapple equips in Slot [3]", tostring(HarborGrappleConfig.slot))
check(HarborGrappleConfig.m1.maxRange == 240 and HarborGrappleConfig.serverMaxRange == 245, "240-stud swing (245 server tolerance)")
check(HarborGrappleConfig.m1.seawaterRescueGraceSec == 0.6, "0.6s seawater rescue grace")
check(HarborGrappleConfig.zMove.baseDamage == 34 and HarborGrappleConfig.zMove.zipSpeed == 175, "[Z] Zip-Blitz 34 dmg, 175 speed")
check(HarborGrappleConfig.xMove.antiAirYankRange == 110 and HarborGrappleConfig.xMove.baseDamage == 52 and HarborGrappleConfig.xMove.guardChip == true,
	"[X] Sky-Slam 110-stud anti-air yank, 52 dmg, guardChip=true")

-- Boot live GrappleService with mocked sessions
local grappleSessions: { [any]: any } = {}
local grappleCaster, _, _, grappleHrp = makeMockPlayer(201, "Grappler", Vector3.new(0, 20, 0), 0.02)
local grappleVictim, victimChar, victimHum, victimHrp = makeMockPlayer(202, "Victim", Vector3.new(0, 60, 80), 0.02)

grappleSessions[grappleCaster] = {
	energy = 100,
	profile = {
		ownedGrapple = true,
		equippedWeapon = HarborGrappleConfig.id,
		activePathwayId = "forge_savant",
		masteryArchive = { ["weapon:harbor_grapple"] = 1 },
	},
}

GrappleService.init(function(p) return grappleSessions[p] end)
local castEv = Remotes.getEvent("GrappleCast")
local syncEv = Remotes.getEvent("GrappleSync")

-- 4a. Valid 240-stud SwingStart -> sets 0.6s seawater grace & broadcasts GrappleSync
mockRaycastResult = nil -- clear LOS
local syncBefore = #syncEv._firedAllClients
castEv.OnServerEvent:Fire(grappleCaster, { action = "SwingStart", targetPos = Vector3.new(0, 20, 240) })
local graceUntil = grappleCaster:GetAttribute("GrappleGraceUntil")
check(#syncEv._firedAllClients == syncBefore + 1 and syncEv._firedAllClients[#syncEv._firedAllClients].action == "SwingStart",
	"GrappleService SwingStart accepts 240-stud swing & fires GrappleSync")
check(type(graceUntil) == "number" and math.abs((graceUntil - virtualClock) - 0.6) < 1e-6,
	"GrappleService sets 0.6s GrappleGraceUntil on SwingStart", tostring(graceUntil))

-- 4b. Reject >245-stud SwingStart
advanceClock(2.0)
local syncBeforeReject = #syncEv._firedAllClients
castEv.OnServerEvent:Fire(grappleCaster, { action = "SwingStart", targetPos = Vector3.new(0, 20, 260) })
check(#syncEv._firedAllClients == syncBeforeReject, "GrappleService rejects 260-stud swing (>245 serverMaxRange)")

-- 4c. [Z] Zip-Blitz with Forge Savant (+15% synergy * (1 + 0.12 Armor Sunder m1Mod) => 34 * 1.15 * 1.12 = 43.792 dmg)
victimHrp.Position = Vector3.new(0, 20, 50)
victimHum.Health = 100
grappleHrp.Position = Vector3.new(0, 20, 45) -- within 22 studs on arrival
castEv.OnServerEvent:Fire(grappleCaster, {
	action = "ZipBlitz",
	targetPos = Vector3.new(0, 20, 50),
	targetUserId = grappleVictim.UserId,
})
check(grappleSessions[grappleCaster].energy == 82, "Zip-Blitz deducts 18 energy", tostring(grappleSessions[grappleCaster].energy))
advanceClock(0.50)
local expectedZipDmg = 34 * 1.15 * (1 + 0.12)
check(math.abs((100 - victimHum.Health) - expectedZipDmg) < 0.05,
	"Zip-Blitz deals 34 * 1.15 * 1.12 (Forge Savant + Armor Sunder m1Mod) = 43.79 dmg after travel delay",
	string.format("dealt=%.2f expected=%.2f", 100 - victimHum.Health, expectedZipDmg))

-- 4d. Check Mastery Lv 15 gate on [X] Sky-Slam (caster currently has Mastery 1 -> must reject!)
advanceClock(1.0)
grappleHrp.Position = Vector3.new(0, 20, 0)
victimHrp.Position = Vector3.new(0, 20, 110)
victimChar:SetAttribute("IsBlocking", true)
victimHum.Health = 100
local energyBeforeLockedSlam = grappleSessions[grappleCaster].energy
castEv.OnServerEvent:Fire(grappleCaster, {
	action = "SkySlam",
	targetPos = Vector3.new(0, 20, 110),
	targetUserId = grappleVictim.UserId,
})
check(victimHum.Health == 100 and grappleSessions[grappleCaster].energy == energyBeforeLockedSlam and victimHrp.AssemblyLinearVelocity.Y == 0,
	"GrappleService enforces [X] Sky-Slam masteryUnlock == 15 (rejects Mastery 1)",
	string.format("hp=%.2f energy=%d velY=%.1f", victimHum.Health, grappleSessions[grappleCaster].energy, victimHrp.AssemblyLinearVelocity.Y))

-- 4e. Elevate to Mastery 15 & verify [X] Whiplash Sky-Slam at 110 studs: anti-air yank (-88 Y) + guard chip (35%)
grappleSessions[grappleCaster].profile.masteryArchive["weapon:harbor_grapple"] = 15
castEv.OnServerEvent:Fire(grappleCaster, {
	action = "SkySlam",
	targetPos = Vector3.new(0, 20, 110),
	targetUserId = grappleVictim.UserId,
})
local mas15Split = MasteryConfig.computeSplitScalingBonus(15, 0, 0).totalSplitBonus
local expectedSlamChip = 52 * 1.15 * (1 + mas15Split + 0.12) * 0.35
check(victimHrp.AssemblyLinearVelocity.Y == -88, "Sky-Slam applies -88 downward anti-air yank velocity", tostring(victimHrp.AssemblyLinearVelocity.Y))
check(math.abs((100 - victimHum.Health) - expectedSlamChip) < 0.05,
	"Sky-Slam deals 35% guard-chip dmg (52 * 1.15 * (1 + mas15Split + 0.12) * 0.35) through block",
	string.format("dealt=%.2f expected=%.2f", 100 - victimHum.Health, expectedSlamChip))

-- Reject [X] Sky-Slam beyond 110+8 = 118 studs
advanceClock(8.0)
victimHum.Health = 100
castEv.OnServerEvent:Fire(grappleCaster, {
	action = "SkySlam",
	targetPos = Vector3.new(0, 20, 130),
	targetUserId = grappleVictim.UserId,
})
check(victimHum.Health == 100, "Sky-Slam rejects 130-stud target (>118 anti-air yank cap)")

-- =========================================================================
-- SUITE 5: 4-PILLAR 3-LAYER SPLIT SCALING & SEGMENTED STAT SOFT-CAPS (800/2000)
-- =========================================================================
section("5. 4-Pillar 3-Layer Split Scaling & Segmented Stat Soft-Caps (800/2000)")

-- Intentional override: POINTS_PER_LEVEL = 9 is PASSED per locked /grill-me decision
check(StatConfig.POINTS_PER_LEVEL == 9, "StatConfig.POINTS_PER_LEVEL == 9 (PASSED intentional override)")
check(StatConfig.MAX_LEVEL == 1850 and StatConfig.STAT_CAP == 2500 and StatConfig.REFUND_TAROT_COST == 2500,
	"StatConfig MAX_LEVEL=1850, STAT_CAP=2500, REFUND_TAROT_COST=2500")
check(StatConfig.SOFT_CAP_TIER1 == 800 and StatConfig.SOFT_CAP_TIER2 == 2000, "Segmented soft-cap tiers 800 / 2000")
check(math.abs(StatConfig.getEffectiveStatPoints(1) - 0) < 1e-6, "eff(1) == 0")
check(math.abs(StatConfig.getEffectiveStatPoints(801) - 800.0) < 1e-6, "eff(801) == 800.0 (1.00x)")
check(math.abs(StatConfig.getEffectiveStatPoints(2001) - 1664.0) < 1e-6, "eff(2001) == 1664.0 (800 + 1200*0.72)")
check(math.abs(StatConfig.getEffectiveStatPoints(2500) - 1903.52) < 1e-6, "eff(2500) == 1903.52 (+499*0.48)")

-- StatService allocate & refundAll
local alloc = StatConfig.createDefaultAllocation()
local okAlloc, remPts = StatService.allocate(alloc, 18, "Melee", 10)
check(okAlloc and alloc.Melee == 11 and remPts == 8, "StatService.allocate updates stat & remaining points")
local freshAlloc, refundPts = StatService.refundAll(10, alloc)
check(freshAlloc.Melee == 1 and refundPts == 81, "StatService.refundAll(Lv10) returns 9*9=81 points", tostring(refundPts))

-- MasteryConfig 3-Layer Split Scaling & PvP vs PvE cap
check(MasteryConfig.SEA_MASTERY_CAPS[1] == 180 and MasteryConfig.SEA_MASTERY_CAPS[2] == 450 and MasteryConfig.SEA_MASTERY_CAPS[3] == 600,
	"MasteryConfig SEA_MASTERY_CAPS == {180, 450, 600}")

local s1Max = MasteryConfig.computeSplitScalingBonus(180, 100, 3)
check(math.abs(s1Max.masteryBonus - 0.14) < 1e-6, "Sea 1 Mastery 180 bonus == +14%", string.format("%.4f", s1Max.masteryBonus))
check(math.abs(s1Max.proficiencyBonus - 0.12) < 1e-6 and math.abs(s1Max.proficiencyCdMult - 0.92) < 1e-6,
	"100% Move Proficiency == +12% dmg, -8% CD (0.92x)")
check(math.abs(s1Max.temperBonus - 0.09) < 1e-6, "computeSplitScalingBonus(+3) == +9% (TEMPER_RECIPES[3].bonusPct)")

local s3Max = MasteryConfig.computeSplitScalingBonus(600, 100, 5)
check(math.abs(s3Max.masteryBonus - 0.32) < 1e-6, "Sea 3 Mastery 600 bonus == +32%", string.format("%.4f", s3Max.masteryBonus))

local pvpRes = MasteryConfig.resolveAdditiveBonus(0.75, s1Max.totalSplitBonus, true, CombatConfig.ADDITIVE_BONUS_CAP)
local pveRes = MasteryConfig.resolveAdditiveBonus(0.75, s1Max.totalSplitBonus, false, CombatConfig.ADDITIVE_BONUS_CAP)
check(math.abs(pvpRes - 0.85) < 1e-6, "PvP additive bonus strictly capped at 0.85", string.format("%.4f", pvpRes))
check(math.abs(pveRes - (0.75 + s1Max.totalSplitBonus)) < 1e-6, "PvE split bonus stacks above 0.85 cap", string.format("%.4f", pveRes))

-- Check Blacksmith +1..+5 Star-Tempering consistency
check(MasteryConfig.SEA_WEAPON_TEMPER_CAP[1] == 3 and MasteryConfig.SEA_WEAPON_TEMPER_CAP[2] == 4 and MasteryConfig.SEA_WEAPON_TEMPER_CAP[3] == 5,
	"Blacksmith SEA_WEAPON_TEMPER_CAP == {3, 4, 5}")
check(MasteryConfig.TEMPER_RECIPES[1].tarots == 0 and MasteryConfig.TEMPER_RECIPES[2].tarots == 0,
	"+1 and +2 Star-Tempering are Verits-only (0 Tarots)")
check(MasteryConfig.TEMPER_RECIPES[3].tarots == 75 and MasteryConfig.TEMPER_RECIPES[4].tarots == 250 and MasteryConfig.TEMPER_RECIPES[5].tarots == 750,
	"+3/+4/+5 Star-Tempering Tarot costs (75/250/750)")

-- Drift check 1: +3 Masterwork masteryReq (200) > Sea 1 cap (180)
local r3 = MasteryConfig.TEMPER_RECIPES[3]
flagDrift(r3.masteryReq <= MasteryConfig.SEA_MASTERY_CAPS[1],
	"#3 Blacksmith +3 Masterwork masteryReq <= Sea 1 Mastery Cap (180)",
	string.format("P1 SPEC DRIFT: MasteryConfig.luau:65 sets +3 masteryReq=%d (seaReq=%d) > SEA_MASTERY_CAPS[1]=%d",
		r3.masteryReq, r3.seaReq, MasteryConfig.SEA_MASTERY_CAPS[1]))

-- Drift check 2: TEMPER_RECIPES.bonusPct (3/6/9/11/13) vs computeSplitScalingBonus (6/12/18/24/30)
local temperParityOk = true
for star = 1, 5 do
	local rec = MasteryConfig.TEMPER_RECIPES[star]
	local split = MasteryConfig.computeSplitScalingBonus(1, 0, star)
	if math.abs((rec.bonusPct / 100) - split.temperBonus) > 1e-6 then
		temperParityOk = false
	end
end
flagDrift(temperParityOk,
	"TEMPER_RECIPES[1..5].bonusPct matches computeSplitScalingBonus.temperBonus",
	"P1 SPEC DRIFT: MasteryConfig.luau:63-67 bonusPct={3,6,9,11,13}% conflicts with line 125 stars*6%={6,12,18,24,30}%")

-- =========================================================================
-- SUITE 6: ALL 20 COMBAT STYLES (SLOT [1]) & ALL 39 WEAPONS/GUNS (SLOT [3])
-- =========================================================================
section("6. All 20 Combat Styles (Slot [1]) & All 39 Weapons/Guns (Slot [3])")

check(#CombatStyleRegistry.ALL == 20, "CombatStyleRegistry.ALL has exactly 20 styles", tostring(#CombatStyleRegistry.ALL))
local sea1Styles = 0
local horizonStyles = 0
local sea1ZeroTarotOk = true
local sea1PrereqOk = true
local sea1MovesOk = true
local horizonEmptyMoves = 0

for _, st in ipairs(CombatStyleRegistry.ALL) do
	if not st.lockedInSea1 then
		sea1Styles += 1
		if st.tarotPrice ~= 0 then sea1ZeroTarotOk = false end
		if st.prereqMastery > MasteryConfig.SEA_MASTERY_CAPS[1] then sea1PrereqOk = false end
		if #st.moves ~= 3 then sea1MovesOk = false end
		for _, mv in ipairs(st.moves) do
			if not isFinite(mv.baseDamage) or mv.baseDamage <= 0 or mv.masteryReq > MasteryConfig.SEA_MASTERY_CAPS[1] then
				sea1MovesOk = false
			end
		end
	else
		horizonStyles += 1
		if #st.moves == 0 then horizonEmptyMoves += 1 end
	end
end

check(sea1Styles == 7 and horizonStyles == 13, "7 Sea-1 styles (1 starter + 6 Tier-1) + 13 Sea 2/3 Horizon styles",
	string.format("sea1=%d horizon=%d", sea1Styles, horizonStyles))
check(sea1ZeroTarotOk, "All 7 Sea-1 Combat Styles have tarotPrice == 0 (Verits-only)")
check(sea1PrereqOk, "All Sea-1 Combat Style prereqMastery <= 180")
check(sea1MovesOk, "All 7 Sea-1 Combat Styles have 3 valid Z/X/C moves within Sea-1 cap")
print(string.format("  [info] Sea 2/3 Horizon styles with stub moves={}: %d/13", horizonEmptyMoves))

-- Weapons & Guns Catalog
check(#WeaponsCatalog.ORDER == 39, "WeaponsCatalog.ORDER has 39 weapons & guns", tostring(#WeaponsCatalog.ORDER))
local guns = WeaponsCatalog.getGuns()
check(#guns == 10, "WeaponsCatalog.getGuns() returns 10 guns", tostring(#guns))

local allWeaponsValid = true
local gunsValid = true
local preservedCount = 0
local overCapWeapons: { string } = {}

for _, wid in ipairs(WeaponsCatalog.ORDER) do
	local w = WeaponsCatalog.WEAPONS[wid]
	if not w or not isFinite(w.baseDamage) or w.baseDamage <= 0 then
		allWeaponsValid = false
	else
		if w.preservedOriginal then preservedCount += 1 end
		if w.category == "Gun" then
			if not isFinite(w.fireRate) or not isFinite(w.magazineSize) or not isFinite(w.range) then
				gunsValid = false
			end
		end
		if w.xMastery > MasteryConfig.SEA_MASTERY_CAPS[1] then
			table.insert(overCapWeapons, string.format("%s(xMastery=%d)", w.id, w.xMastery))
		end
	end
end

check(allWeaponsValid, "All 39 WeaponsCatalog entries exist with finite positive baseDamage")
check(preservedCount == 9, "9 preserved original weapons present", tostring(preservedCount))
check(gunsValid, "All 10 Guns define finite fireRate, magazineSize, and range")
flagDrift(#overCapWeapons == 0,
	"All First Sea WeaponsCatalog xMastery <= Sea 1 Mastery Cap (180)",
	"P1 SPEC DRIFT: Exceeds Sea 1 cap 180: " .. table.concat(overCapWeapons, ", "))

-- =========================================================================
-- SUITE 7: VfxController LIVE LOAD, POOLS, FAKEWALL <= 8 CAP & ZERO DATASTORE WRITES
-- =========================================================================
section("7. VfxController Live Load, Pools, FakeWall <= 8 Cap & Zero DataStore Writes")

local localPlr = makeMockPlayer(301, "LocalTester", Vector3.new(0, 10, 0), 0.02)
PlayersService.LocalPlayer = localPlr

local VfxController = require("../../src/client/VfxController")
check(type(VfxController.handleFeedback) == "function" and type(VfxController.updateFakeWallShimmer) == "function",
	"VfxController loads cleanly in headless VM")

-- Exercise combat feedback payloads (M1, Power Bomb step 5, Parry, Dodge, Z-G skills, DamageNumber)
local vfxOk, vfxErr = pcall(function()
	VfxController.handleFeedback({ kind = "MeleeSwing", position = Vector3.new(0, 10, 5), comboStep = 1 })
	VfxController.handleFeedback({ kind = "MeleeSwing", position = Vector3.new(0, 10, 5), comboStep = 5, shockwave = true })
	VfxController.handleFeedback({ kind = "ParryStance", position = Vector3.new(0, 10, 0) })
	VfxController.handleFeedback({ kind = "ParryFlash", position = Vector3.new(0, 10, 0) })
	VfxController.handleFeedback({ kind = "DodgeFlash", position = Vector3.new(0, 10, 0) })
	VfxController.handleFeedback({ kind = "DamageNumber", position = Vector3.new(0, 12, 5), amount = 420, isCrit = true, label = "POWER BOMB!" })
	for _, key in ipairs({ "Z", "X", "C", "V", "F", "G" }) do
		VfxController.handleFeedback({
			kind = "PathwaySkill",
			skillKey = key,
			origin = Vector3.new(0, 10, 0),
			targetPos = Vector3.new(0, 10, 20),
			radius = 12,
			color = Color3.fromRGB(168, 112, 255),
		})
	end
	VfxController.handleFeedback({ kind = "GrappleWinch" })
	VfxController.handleFeedback({ kind = "GeppoPop" })
	VfxController.handleFeedback({ kind = "HakiHum" })
end)
check(vfxOk, "VfxController.handleFeedback handles all combat/skill/foley payloads without error", tostring(vfxErr))

-- FakeWall Instinct Shimmer strict <= 8 nearest cap test (place 12 FakeWalls within 180 studs)
local fakeWalls: { any } = {}
for i = 1, 12 do
	local fw = makeInstance("Part", "FakeWall_" .. tostring(i))
	fw.Position = Vector3.new(i * 10, 10, 0)
	fw.Parent = WorkspaceMock
	table.insert(fakeWalls, fw)
end
taggedObjects["FakeWall"] = fakeWalls
VfxController.updateFakeWallShimmer(true)
local highlightedCount = 0
for _, fw in ipairs(fakeWalls) do
	if fw:FindFirstChild("TarosFakeWallShimmer") then
		highlightedCount += 1
	end
end
check(highlightedCount == 8, "VfxController Instinct FakeWall shimmer strictly capped at <= 8 nearest", tostring(highlightedCount))
VfxController.updateFakeWallShimmer(false)
local afterOffCount = 0
for _, fw in ipairs(fakeWalls) do
	if fw:FindFirstChild("TarosFakeWallShimmer") then
		afterOffCount += 1
	end
end
check(afterOffCount == 0, "VfxController Instinct OFF cleans up all FakeWall highlights", tostring(afterOffCount))

-- Zero DataStore writes invariant
check(dataStoreWriteAttempts == 0, "Zero DataStore write attempts during entire sandbox run", tostring(dataStoreWriteAttempts))

-- =========================================================================
-- FINAL SUMMARY
-- =========================================================================
print(string.format("\n========================================"))
print(string.format("W2 COMBAT SANDBOX SUMMARY: %d PASSED | %d FAILED | %d SPEC DRIFTS DETECTED", passed, failed, specDrifts))
print(string.format("========================================"))

if failed > 0 then
	error("W2 Combat Sandbox had " .. tostring(failed) .. " hard assertion failures!")
end
