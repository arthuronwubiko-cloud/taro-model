--!nonstrict
-- Wave 5 Headless Luau VM Sandbox Test Suite:
--   Naval Architecture, Sea Weather/Danger, Secret Orders, Bounty/Mercy Shield,
--   #0 DPS Dummy, 8-Tab Discovery Codex, 158-Title Registry/Service,
--   Zero-Trust RBAC, Developer Arsenal (Shinmei + Pathway #31 Seq 0), TelemetryService.
--
-- Execution: /tmp/luau_bin/luau tests/sandbox/w5_naval_social_sandbox.luau
-- Non-destructive: zero edits to roblox/src/, zero DataStore writes.

local passed = 0
local failed = 0
local failures = {}
local auditFindings = {}

local function isFinite(n)
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function check(cond, label, detail)
	if cond then
		passed += 1
	else
		failed += 1
		local msg = if detail then (label .. " -- " .. tostring(detail)) else label
		table.insert(failures, msg)
		print("[FAIL] " .. msg)
	end
end

local function noteFinding(severity, id, detail)
	table.insert(auditFindings, { severity = severity, id = id, detail = detail })
	print(string.format("[FINDING][%s] %s: %s", severity, id, detail))
end

local function section(name)
	print("\n=== " .. name .. " ===")
end

-- =========================================================================
-- 0. Headless Roblox API Mock Shim (Zero DataStore Writes)
-- =========================================================================
local _origType = type
local _mockServerTime = 1000.0
local _mockIsStudio = false
local _mockCreatorId = 900001
local _promptKeyboardCodeWrites = {}
local _dataStoreWriteCount = 0
local _analyticsEvents = {}
local _firedEvents = {}
local _kickLog = {}
local _banLog = {}
local _unbanLog = {}
local _tradeCancels = {}
local _savedSessions = {}
local _heartbeatCallbacks = {}

local makeColor3
local Color3MT = {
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
	__eq = function(a, b)
		return math.abs(a.R - b.R) < 1e-4 and math.abs(a.G - b.G) < 1e-4 and math.abs(a.B - b.B) < 1e-4
	end,
	__tostring = function(self)
		return string.format("Color3.fromRGB(%d,%d,%d)", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
	end,
}

makeColor3 = function(r, g, b)
	return setmetatable({ R = r, G = g, B = b, __rbxType = "Color3" }, Color3MT)
end

Color3 = {
	new = function(r, g, b) return makeColor3(r or 0, g or 0, b or 0) end,
	fromRGB = function(r, g, b) return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
}

local Vector3MT
local function makeVec3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __rbxType = "Vector3" }, Vector3MT)
end
Vector3MT = {
	__add = function(a, b) return makeVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return makeVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__unm = function(a) return makeVec3(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b)
		if _origType(b) == "number" then
			return makeVec3(a.X * b, a.Y * b, a.Z * b)
		elseif _origType(a) == "number" then
			return makeVec3(b.X * a, b.Y * a, b.Z * a)
		end
		return makeVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end,
	__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m == 0 then return makeVec3(0, 0, 0) end
			return makeVec3(self.X / m, self.Y / m, self.Z / m)
		elseif k == "Dot" then
			return function(s, o) return s.X * o.X + s.Y * o.Y + s.Z * o.Z end
		end
		return nil
	end,
	__tostring = function(self)
		return string.format("Vector3(%.2f,%.2f,%.2f)", self.X, self.Y, self.Z)
	end,
}
Vector3 = {
	new = makeVec3,
	zero = makeVec3(0, 0, 0),
}

local CFrameMT
local function makeCF(pos, rx, ry, rz)
	local p = pos or makeVec3(0, 0, 0)
	local yaw = ry or 0
	local look = makeVec3(-math.sin(yaw), 0, -math.cos(yaw))
	local right = makeVec3(math.cos(yaw), 0, -math.sin(yaw))
	return setmetatable({
		Position = p,
		X = p.X, Y = p.Y, Z = p.Z,
		LookVector = look,
		RightVector = right,
		UpVector = makeVec3(0, 1, 0),
		_rx = rx or 0, _ry = yaw, _rz = rz or 0,
		__rbxType = "CFrame",
	}, CFrameMT)
end
CFrameMT = {
	__mul = function(a, b)
		if b.__rbxType == "CFrame" then
			return makeCF(a.Position + b.Position, a._rx + b._rx, a._ry + b._ry, a._rz + b._rz)
		end
		return a.Position + b
	end,
	__index = {
		PointToWorldSpace = function(self, v)
			local c = math.cos(self._ry)
			local s = math.sin(self._ry)
			local wx = v.X * c + v.Z * s
			local wz = -v.X * s + v.Z * c
			return makeVec3(self.Position.X + wx, self.Position.Y + v.Y, self.Position.Z + wz)
		end,
		ToOrientation = function(self)
			return self._rx, self._ry, self._rz
		end,
		ToObjectSpace = function(self, other)
			local op = (other and other.Position) or makeVec3(0, 0, 0)
			return makeCF(op - self.Position, (other and other._rx or 0) - self._rx, (other and other._ry or 0) - self._ry, (other and other._rz or 0) - self._rz)
		end,
		ToWorldSpace = function(self, other)
			local op = (other and other.Position) or makeVec3(0, 0, 0)
			return makeCF(self.Position + op, self._rx + (other and other._rx or 0), self._ry + (other and other._ry or 0), self._rz + (other and other._rz or 0))
		end,
		PointToObjectSpace = function(self, pt)
			return pt - self.Position
		end,
		Inverse = function(self)
			return makeCF(makeVec3(-self.Position.X, -self.Position.Y, -self.Position.Z), -self._rx, -self._ry, -self._rz)
		end,
	},
}
CFrame = {
	new = function(a, b, c)
		if _origType(a) == "table" and a.__rbxType == "Vector3" then
			return makeCF(a, 0, 0, 0)
		end
		return makeCF(makeVec3(a or 0, b or 0, c or 0), 0, 0, 0)
	end,
	Angles = function(rx, ry, rz)
		return makeCF(makeVec3(0, 0, 0), rx or 0, ry or 0, rz or 0)
	end,
	lookAt = function(at, target)
		local d = target - at
		local yaw = math.atan2(-d.X, -d.Z)
		return makeCF(at, 0, yaw, 0)
	end,
	identity = makeCF(makeVec3(0, 0, 0), 0, 0, 0),
}

UDim = { new = function(s, o) return { Scale = s or 0, Offset = o or 0 } end }
UDim2 = {
	new = function(xs, xo, ys, yo) return { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } } end,
	fromOffset = function(x, y) return { X = { Scale = 0, Offset = x }, Y = { Scale = 0, Offset = y } } end,
	fromScale = function(x, y) return { X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } } end,
}
ColorSequence = { new = function(c) return { Keypoints = { c } } end }
NumberSequence = { new = function(n) return { Keypoints = { n } } end }
PhysicalProperties = { new = function(...) return { ... } end }
RaycastParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {} } end }
OverlapParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {}, MaxParts = 0, RespectCanCollide = false } end }

local enumMT = { __index = function(self, k) local v = { Name = k }; rawset(self, k, v); return v end }
Enum = setmetatable({}, { __index = function(self, k) local sub = setmetatable({}, enumMT); rawset(self, k, sub); return sub end })

function typeof(x)
	if _origType(x) == "table" and x.__rbxType then
		return x.__rbxType
	end
	return _origType(x)
end

warn = function(...) end
tick = function() return os.clock() end
task = {
	spawn = function(fn, ...)
		if _origType(fn) == "function" then
			-- Avoid infinite while-true background loops during synchronous sandbox runs
			local info = debug.info(fn, "sl")
			if info and string.find(tostring(info), "SeaDangerService", 1, true) then
				return
			end
			pcall(fn, ...)
		end
	end,
	delay = function(_sec, fn, ...)
		if _origType(fn) == "function" then
			pcall(fn, ...)
		end
	end,
	defer = function(fn, ...)
		if _origType(fn) == "function" then
			pcall(fn, ...)
		end
	end,
	wait = function() return 0.016 end,
}

local function makeSignal()
	local listeners = {}
	return {
		_listeners = listeners,
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return {
				Disconnect = function()
					for i = #listeners, 1, -1 do
						if listeners[i] == fn then table.remove(listeners, i) end
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, fn in ipairs(listeners) do
				fn(...)
			end
		end,
	}
end

local function isAClass(className, query)
	if className == query or query == "Instance" then return true end
	if query == "BasePart" then
		return className == "Part" or className == "WedgePart" or className == "MeshPart" or className == "Seat" or className == "VehicleSeat"
	end
	if query == "GuiObject" then
		return className == "Frame" or className == "TextLabel"
	end
	return false
end

local function makeInstance(className, name)
	local inst
	local props = {
		ClassName = className,
		Name = name or className,
		Parent = nil,
		_children = {},
		_attrs = {},
		__rbxType = "Instance",
	}
	if isAClass(className, "BasePart") then
		props.Size = makeVec3(2, 2, 2)
		props._cframe = CFrame.new(0, 0, 0)
		props._position = makeVec3(0, 0, 0)
		props.Color = Color3.fromRGB(128, 128, 128)
		props.Material = Enum.Material.SmoothPlastic
		props.Transparency = 0
		props.Anchored = false
		props.CanCollide = true
		props.Massless = false
		props.AssemblyMass = 100
		props.AssemblyLinearVelocity = makeVec3(0, 0, 0)
		props.AssemblyAngularVelocity = makeVec3(0, 0, 0)
		props.SetNetworkOwner = function() end
	end
	if className == "VehicleSeat" then
		props.ThrottleFloat = 0
		props.SteerFloat = 0
		props.MaxSpeed = 60
		props.Torque = 10
		props.TurnSpeed = 2
		props.Occupant = nil
		props.Disabled = false
	elseif className == "Seat" then
		props.Occupant = nil
		props.Disabled = false
	elseif className == "Humanoid" then
		props.Health = 100
		props.MaxHealth = 100
		props.WalkSpeed = 16
		props.JumpHeight = 7.2
		props.Sit = false
		props.SeatPart = nil
		props.DisplayName = ""
		props.TakeDamage = function(self, dmg)
			self.Health = math.max(0, self.Health - dmg)
		end
	elseif className == "Model" then
		props.PrimaryPart = nil
		props.PivotTo = function(self, cf)
			if self.PrimaryPart then
				self.PrimaryPart.CFrame = cf
				self.PrimaryPart.Position = cf.Position
			end
		end
	elseif className == "ProximityPrompt" then
		props.Triggered = makeSignal()
	elseif className == "RemoteEvent" then
		props.OnServerEvent = makeSignal()
		props.FireClient = function(self, plr, payload)
			table.insert(_firedEvents, { remote = self.Name, player = plr, payload = payload })
		end
		props.FireAllClients = function(self, payload)
			table.insert(_firedEvents, { remote = self.Name, player = "ALL", payload = payload })
		end
	elseif className == "RemoteFunction" then
		props.OnServerInvoke = nil
	end

	local methods = {
		IsA = function(self, q) return isAClass(self.ClassName, q) end,
		SetAttribute = function(self, k, v) self._attrs[k] = v end,
		GetAttribute = function(self, k) return self._attrs[k] end,
		GetChildren = function(self)
			local out = {}
			for i, c in ipairs(self._children) do out[i] = c end
			return out
		end,
		GetDescendants = function(self)
			local out = {}
			local function walk(node)
				for _, c in ipairs(node._children) do
					table.insert(out, c)
					walk(c)
				end
			end
			walk(self)
			return out
		end,
		FindFirstChild = function(self, n)
			for _, c in ipairs(self._children) do
				if c.Name == n then return c end
			end
			return nil
		end,
		WaitForChild = function(self, n)
			return self:FindFirstChild(n)
		end,
		FindFirstChildOfClass = function(self, cls)
			for _, c in ipairs(self._children) do
				if isAClass(c.ClassName, cls) then return c end
			end
			return nil
		end,
		FindFirstAncestorOfClass = function(self, cls)
			local cur = self.Parent
			while cur do
				if isAClass(cur.ClassName, cls) then return cur end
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
		Destroy = function(self)
			if self.Parent and self.Parent._children then
				for i = #self.Parent._children, 1, -1 do
					if self.Parent._children[i] == self then
						table.remove(self.Parent._children, i)
					end
				end
			end
			self.Parent = nil
		end,
	}

	inst = setmetatable(props, {
		__index = function(self, k)
			if k == "CFrame" then return rawget(self, "_cframe") end
			if k == "Position" then return rawget(self, "_position") end
			return methods[k]
		end,
		__newindex = function(self, k, v)
			if k == "Parent" then
				local oldP = rawget(self, "Parent")
				if oldP and oldP._children then
					for i = #oldP._children, 1, -1 do
						if oldP._children[i] == self then
							table.remove(oldP._children, i)
						end
					end
				end
				rawset(self, "Parent", v)
				if v and v._children then
					table.insert(v._children, self)
				end
				return
			elseif k == "CFrame" and v and v.Position then
				rawset(self, "_cframe", v)
				rawset(self, "_position", v.Position)
				return
			elseif k == "Position" and v then
				rawset(self, "_position", v)
				rawset(self, "_cframe", CFrame.new(v))
				return
			elseif k == "KeyboardCode" and rawget(self, "ClassName") == "ProximityPrompt" then
				table.insert(_promptKeyboardCodeWrites, {
					promptName = rawget(self, "Name"),
					actionText = rawget(self, "ActionText"),
					value = v and v.Name or tostring(v),
				})
			end
			rawset(self, k, v)
		end,
	})
	return inst
end

Instance = {
	new = function(className, parent)
		local obj = makeInstance(className)
		if parent then obj.Parent = parent end
		return obj
	end,
}

-- Tags tracking
local _tags = {}
local CollectionService = {
	AddTag = function(_, inst, tag)
		_tags[tag] = _tags[tag] or {}
		_tags[tag][inst] = true
	end,
	HasTag = function(_, inst, tag)
		return _tags[tag] ~= nil and _tags[tag][inst] == true
	end,
	GetTagged = function(_, tag)
		local out = {}
		if _tags[tag] then
			for inst in pairs(_tags[tag]) do table.insert(out, inst) end
		end
		return out
	end,
}

-- AssetService mock (nil EditableMesh to test 8GB-RAM pcall fallback)
local AssetService = {
	CreateEditableMesh = function() return nil end,
}

local _mockPlayers = {}
local _playerAddedSig = makeSignal()
local _playerRemovingSig = makeSignal()
Players = makeInstance("Folder", "Players")
Players.PlayerAdded = _playerAddedSig
Players.PlayerRemoving = _playerRemovingSig
Players.GetPlayers = function()
	local out = {}
	for i, p in ipairs(_mockPlayers) do out[i] = p end
	return out
end
Players.GetPlayerByUserId = function(_, uid)
	for _, p in ipairs(_mockPlayers) do
		if p.UserId == uid then return p end
	end
	return nil
end
Players.GetPlayerFromCharacter = function(_, char)
	for _, p in ipairs(_mockPlayers) do
		if p.Character == char then return p end
	end
	return nil
end
Players.BanAsync = function(_, cfg)
	table.insert(_banLog, cfg)
end
Players.UnbanAsync = function(_, cfg)
	table.insert(_unbanLog, cfg)
end
Players.GetBanHistoryAsync = function()
	error("GetBanHistoryAsync unavailable in headless mock")
end

local function makeMockPlayer(userId, name, pos, groupRank)
	local p = makeInstance("Player", name)
	p.UserId = userId
	p.Parent = Players
	p._groupRank = groupRank or 0
	p.GetRankInGroup = function(self, _gid) return self._groupRank end
	p.Kick = function(self, msg)
		table.insert(_kickLog, { userId = self.UserId, name = self.Name, msg = msg })
	end
	local char = makeInstance("Model", name)
	local hrp = makeInstance("Part", "HumanoidRootPart")
	hrp.Position = pos or makeVec3(0, 10, 0)
	hrp.Parent = char
	char.PrimaryPart = hrp
	local hum = makeInstance("Humanoid", "Humanoid")
	hum.Health = 1000
	hum.MaxHealth = 1000
	hum.Parent = char
	p.Character = char
	table.insert(_mockPlayers, p)
	return p
end

Workspace = makeInstance("Folder", "Workspace")
Workspace.GetServerTimeNow = function() return _mockServerTime end
Workspace.Raycast = function() return nil end
Workspace.GetPartBoundsInRadius = function() return {} end

local RunService = {
	IsStudio = function() return _mockIsStudio end,
	IsServer = function() return true end,
	Heartbeat = {
		Connect = function(_, fn)
			table.insert(_heartbeatCallbacks, fn)
			return { Disconnect = function() end }
		end,
	},
}

local guidCounter = 0
local HttpService = {
	GenerateGUID = function()
		guidCounter += 1
		return string.format("00000000-0000-4000-8000-%012d", guidCounter)
	end,
}

-- Zero DataStore writes mock!
local DataStoreService = {
	GetDataStore = function()
		return {
			UpdateAsync = function()
				_dataStoreWriteCount += 1
				error("DataStore writes disabled in headless sandbox")
			end,
			SetAsync = function()
				_dataStoreWriteCount += 1
				error("DataStore writes disabled in headless sandbox")
			end,
			GetAsync = function() return nil end,
		}
	end,
}

local MessagingService = {
	PublishAsync = function() end,
	SubscribeAsync = function() end,
}

local AnalyticsService = {
	LogEconomyEvent = function(_, player, flow, currency, amount, endingBalance, txType, sku)
		table.insert(_analyticsEvents, { kind = "Economy", userId = player.UserId, flow = flow.Name, currency = currency, amount = amount, endingBalance = endingBalance, txType = txType, sku = sku })
	end,
	LogProgressionStartEvent = function(_, player, pathName, level, levelName)
		table.insert(_analyticsEvents, { kind = "ProgStart", userId = player.UserId, pathName = pathName, level = level, levelName = levelName })
	end,
	LogProgressionCompleteEvent = function(_, player, pathName, level, levelName)
		table.insert(_analyticsEvents, { kind = "ProgComplete", userId = player.UserId, pathName = pathName, level = level, levelName = levelName })
	end,
	LogFunnelStepEvent = function(_, player, funnelName, _sid, step, stepName)
		table.insert(_analyticsEvents, { kind = "Funnel", userId = player.UserId, funnelName = funnelName, step = step, stepName = stepName })
	end,
	LogCustomEvent = function(_, player, eventName, val)
		table.insert(_analyticsEvents, { kind = "Custom", userId = player.UserId, eventName = eventName, val = val })
	end,
}

local MaterialService = { FindFirstChild = function() return nil end }

-- Module path resolver so require(script.Parent:WaitForChild(...)) and ReplicatedStorage:WaitForChild("Shared")
-- resolve directly to live files under roblox/src/ with ZERO modifications!
local SHARED_MAP = {
	NavalTypes = "../../src/shared/NavalTypes",
	NavalVesselRegistry = "../../src/shared/NavalVesselRegistry",
	GerstnerWaveField = "../../src/shared/GerstnerWaveField",
	SeaWeatherConfig = "../../src/shared/SeaWeatherConfig",
	ProceduralShipBuilder = "../../src/shared/ProceduralShipBuilder",
	Islands = "../../src/shared/Islands",
	PbrPalette = "../../src/shared/PbrPalette",
	Remotes = "../../src/shared/Remotes",
	SecretOrderConfig = "../../src/shared/SecretOrderConfig",
	DiscoveryCodexConfig = "../../src/shared/DiscoveryCodexConfig",
	TitleRegistry_Part2 = "../../src/shared/TitleRegistry_Part2",
	TitleRegistry = "../../src/shared/TitleRegistry",
	DevArsenalConfig = "../../src/shared/DevArsenalConfig",
	MasteryConfig = "../../src/shared/MasteryConfig",
	EquipmentStatAggregator = "../../src/shared/EquipmentStatAggregator",
	BossAccessoryRegistry_Sea23 = "../../src/shared/BossAccessoryRegistry_Sea23",
	BossAccessoryRegistry = "../../src/shared/BossAccessoryRegistry",
	BoundRelicRegistry = "../../src/shared/BoundRelicRegistry",
	AccessoriesAndPassives = "../../src/shared/AccessoriesAndPassives",
	ItemEffectCatalog = "../../src/shared/ItemEffectCatalog",
	RaceRegistry = "../../src/shared/RaceRegistry",
	StatConfig = "../../src/shared/StatConfig",
	CombatConfig = "../../src/shared/CombatConfig",
	MobScalingFormula = "../../src/shared/MobScalingFormula",
	WeaponsCatalog = "../../src/shared/WeaponsCatalog",
	HarborGrappleConfig = "../../src/shared/HarborGrappleConfig",
	PathwaySanctumConfig = "../../src/shared/PathwaySanctumConfig",
	SpiritHerbTypes = "../../src/shared/Herbs/SpiritHerbTypes",
	Herbs_Common_Uncommon = "../../src/shared/Herbs/Herbs_Common_Uncommon",
	Herbs_Rare = "../../src/shared/Herbs/Herbs_Rare",
	Herbs_Mythical = "../../src/shared/Herbs/Herbs_Mythical",
	Herbs_Legendary_Mythical = "../../src/shared/Herbs/Herbs_Legendary_Mythical",
	SpiritHerbRegistry = "../../src/shared/Herbs/SpiritHerbRegistry",
	Pathways_01_10 = "../../src/shared/Pathways/Pathways_01_10",
	Pathways_11_20 = "../../src/shared/Pathways/Pathways_11_20",
	Pathways_21_30 = "../../src/shared/Pathways/Pathways_21_30",
	PathwayRegistry = "../../src/shared/Pathways/PathwayRegistry",
}

local SERVER_MAP = {
	BoatBuilder = "../../src/server/BoatBuilder",
	BoatService = "../../src/server/BoatService",
	SeaDangerService = "../../src/server/SeaDangerService",
	SocialCodexService = "../../src/server/SocialCodexService",
	TitleService = "../../src/server/TitleService",
	AdminWhitelist = "../../src/server/AdminWhitelist",
	AdminRBACService = "../../src/server/AdminRBACService",
	DeveloperArsenalService = "../../src/server/DeveloperArsenalService",
	TelemetryService = "../../src/server/TelemetryService",
	AllyService = "../../src/server/AllyService",
}

-- Mocked server-side stubs for services outside our 17-file audit scope
local _mockSessions = {}
local _mockToasts = {}
local _mockVisualUpdates = 0
local _mockSyncs = 0
local _mockVfxEvents = {}

local MockPlayerDataService = {
	getSession = function(plr) return _mockSessions[plr.UserId] end,
	notify = function(plr, text, color)
		table.insert(_mockToasts, { userId = plr.UserId, text = text, color = color })
	end,
	syncClient = function(_plr) _mockSyncs += 1 end,
	updateVisuals = function(_plr) _mockVisualUpdates += 1 end,
	applyDerivedStats = function(plr, _heal)
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 16
			hum.JumpHeight = 7.2
		end
	end,
	addReagent = function(plr, id, count)
		local s = _mockSessions[plr.UserId]
		if s and s.profile then
			s.profile.reagents = s.profile.reagents or {}
			s.profile.reagents[id] = (s.profile.reagents[id] or 0) + count
		end
	end,
	addSpecialItem = function(plr, id, count)
		local s = _mockSessions[plr.UserId]
		if s and s.profile then
			s.profile.specialItems = s.profile.specialItems or {}
			s.profile.specialItems[id] = (s.profile.specialItems[id] or 0) + count
		end
	end,
	endSessionAndSave = function(plr)
		table.insert(_savedSessions, plr.UserId)
	end,
	saveAll = function()
		table.insert(_savedSessions, "ALL")
	end,
}

local MockEnemyAIServer = {
	_enemiesFolder = makeInstance("Folder", "Enemies"),
	getEnemiesFolder = function() return makeInstance("Folder", "Enemies") end,
	getEnemyFromModel = function() return nil end,
	fireCombatFeedbackNearby = function(pos, rad, payload)
		table.insert(_mockVfxEvents, { pos = pos, rad = rad, payload = payload })
	end,
	purgeNear = function() return 3 end,
	freezeDome = function() return 2 end,
}

local MockTradingService = {
	cancelActiveTradeFor = function(plr, reason)
		table.insert(_tradeCancels, { userId = plr.UserId, reason = reason })
	end,
}

local MOCK_SERVICES = {
	PlayerDataService = MockPlayerDataService,
	EnemyAIServer = MockEnemyAIServer,
	TradingService = MockTradingService,
}

local _nativeRequire = require
local _modCache = {}

local SharedFolder
SharedFolder = {
	WaitForChild = function(_, name)
		if name == "Herbs" or name == "Pathways" or name == "Shared" then
			return SharedFolder
		end
		return name
	end,
	FindFirstChild = function(_, name)
		if name == "Herbs" or name == "Pathways" or name == "Shared" then
			return SharedFolder
		end
		if SHARED_MAP[name] or SERVER_MAP[name] or MOCK_SERVICES[name] then
			return name
		end
		return nil
	end,
}

local ServerFolder = {
	WaitForChild = function(_, name)
		return name
	end,
	FindFirstChild = function(_, name)
		if SERVER_MAP[name] or MOCK_SERVICES[name] then
			return name
		end
		return nil
	end,
}

local function sandboxRequire(target)
	if _origType(target) == "table" and target.__mockMod then
		return target.__mockMod
	end
	if _origType(target) == "string" then
		if MOCK_SERVICES[target] then
			return MOCK_SERVICES[target]
		end
		if _modCache[target] ~= nil then
			return _modCache[target]
		end
		local g = getfenv(0)
		local bundled = if g then g.__SANDBOX_MODULES else nil
		if type(bundled) == "table" and type(bundled[target]) == "function" then
			local prevScript = script
			local isServer = SERVER_MAP[target] ~= nil
			script = {
				Name = target,
				Parent = if isServer then ServerFolder else SharedFolder,
			}
			local fn = bundled[target]
			setfenv(fn, g)
			local res = fn()
			script = prevScript
			_modCache[target] = res
			return res
		end
		local path = SHARED_MAP[target] or SERVER_MAP[target] or target
		local res = _nativeRequire(path)
		_modCache[target] = res
		return res
	end
	return _nativeRequire(target)
end
require = sandboxRequire

local ReplicatedStorage = makeInstance("Folder", "ReplicatedStorage")
local origFindFirstChild = ReplicatedStorage.FindFirstChild
ReplicatedStorage.WaitForChild = function(self, name)
	if name == "Shared" then return SharedFolder end
	return origFindFirstChild(self, name)
end

script = { Parent = SharedFolder }

game = setmetatable({}, {
	__index = function(_, k)
		if k == "CreatorId" then return _mockCreatorId end
		if k == "GetService" then
			return function(_, svcName)
				if svcName == "Workspace" then return Workspace end
				if svcName == "Players" then return Players end
				if svcName == "ReplicatedStorage" then return ReplicatedStorage end
				if svcName == "RunService" then return RunService end
				if svcName == "CollectionService" then return CollectionService end
				if svcName == "AssetService" then return AssetService end
				if svcName == "HttpService" then return HttpService end
				if svcName == "DataStoreService" then return DataStoreService end
				if svcName == "MessagingService" then return MessagingService end
				if svcName == "AnalyticsService" then return AnalyticsService end
				if svcName == "MaterialService" then return MaterialService end
				return {}
			end
		end
		return nil
	end,
})

-- =========================================================================
-- Load All 17 Target Modules (+ Direct Dependencies)
-- =========================================================================
local NavalTypes = require("NavalTypes")
local NavalVesselRegistry = require("NavalVesselRegistry")
local SeaWeatherConfig = require("SeaWeatherConfig")
local GerstnerWaveField = require("GerstnerWaveField")
local ProceduralShipBuilder = require("ProceduralShipBuilder")
local BoatService = require("BoatService")
local SeaDangerService = require("SeaDangerService")
local SecretOrderConfig = require("SecretOrderConfig")
local DiscoveryCodexConfig = require("DiscoveryCodexConfig")
local SocialCodexService = require("SocialCodexService")
local TitleRegistry = require("TitleRegistry")
local TitleService = require("TitleService")
local AdminWhitelist = require("AdminWhitelist")
local AdminRBACService = require("AdminRBACService")
local DevArsenalConfig = require("DevArsenalConfig")
local DeveloperArsenalService = require("DeveloperArsenalService")
local TelemetryService = require("TelemetryService")
local AllyService = require("AllyService")
local Islands = require("Islands")
local SpiritHerbRegistry = require("SpiritHerbRegistry")
local PathwayRegistry = require("PathwayRegistry")
local Remotes = require("Remotes")

-- =========================================================================
-- Helper: RGB <= 217 check
-- =========================================================================
local function rgbMax(c)
	return math.floor(math.max(c.R, c.G, c.B) * 255 + 0.5)
end

-- =========================================================================
-- SECTION 1: Naval Architecture (14 Vessels, 7 Turrets, 3 Ammo, ShipBuilder)
-- =========================================================================
section("1. Naval Architecture & ProceduralShipBuilder")

check(type(NavalTypes) == "table", "NavalTypes loads cleanly")
check(#NavalVesselRegistry.ALL == 14, "Exact 14 bespoke niche vessels", tostring(#NavalVesselRegistry.ALL))

local seaCounts = { [1] = 0, [2] = 0, [3] = 0 }
local unarmedCount, armedCount = 0, 0
local seenVesselIds, seenStyles, usedTurrets = {}, {}, {}
local dupVesselIds, dupStyles = 0, 0
local maxVesselRgb = 0
local badRepairCost = 0
local badUnarmedTurrets = 0
local badArmedTurrets = 0

for idx, v in ipairs(NavalVesselRegistry.ALL) do
	seaCounts[v.seaId] = (seaCounts[v.seaId] or 0) + 1
	if v.category == "Unarmed" and not v.isArmed then
		unarmedCount += 1
		if #v.turrets ~= 0 or v.gunnerSeatCount ~= 0 then badUnarmedTurrets += 1 end
	elseif v.category == "Armed" and v.isArmed then
		armedCount += 1
		if #v.turrets == 0 or v.gunnerSeatCount <= 0 then badArmedTurrets += 1 end
	end
	if seenVesselIds[v.id] then dupVesselIds += 1 end
	seenVesselIds[v.id] = true
	if seenStyles[v.hullStyle] then dupStyles += 1 end
	seenStyles[v.hullStyle] = true
	check(v.order == idx, "Vessel order matches index for " .. v.id, tostring(v.order) .. " vs " .. tostring(idx))

	for _, c in ipairs({ v.hullColor, v.trimColor, v.sailColor, v.accentColor }) do
		local m = rgbMax(c)
		if m > maxVesselRgb then maxVesselRgb = m end
	end
	for _, t in ipairs(v.turrets) do
		usedTurrets[t.archetype] = (usedTurrets[t.archetype] or 0) + 1
	end
	local tier = NavalVesselRegistry.toBoatTier(v)
	if tier.repairCostPer100Hp ~= 0 then badRepairCost += 1 end
end

check(seaCounts[1] == 9 and seaCounts[2] == 3 and seaCounts[3] == 2, "Sea distribution 9 Sea 1 + 3 Sea 2 + 2 Sea 3", string.format("%d/%d/%d", seaCounts[1], seaCounts[2], seaCounts[3]))
check(unarmedCount == 5 and armedCount == 9, "Armament split 5 Unarmed + 9 Armed", string.format("%d Unarmed / %d Armed", unarmedCount, armedCount))
check(dupVesselIds == 0 and dupStyles == 0, "0 duplicate vessel IDs & 14 unique hullStyles")
check(maxVesselRgb <= 217, "All 14 vessels RGB channels <= 217", "max=" .. tostring(maxVesselRgb))
check(badRepairCost == 0, "All 14 vessels have 0 V| repairCostPer100Hp", tostring(badRepairCost))
check(badUnarmedTurrets == 0 and badArmedTurrets == 0, "Unarmed=0 turrets/gunnerSeats; Armed>=1 turret & gunnerSeat")

-- 7 Turret Archetypes
check(#NavalVesselRegistry.TURRET_ORDER == 7, "Exact 7 turret archetypes", tostring(#NavalVesselRegistry.TURRET_ORDER))
local allTurretsMounted = true
for _, tid in ipairs(NavalVesselRegistry.TURRET_ORDER) do
	local td = NavalVesselRegistry.TURRET_ARCHETYPES[tid]
	check(td ~= nil and td.baseDamage > 0 and td.cooldownSec > 0 and td.projectileSpeed > 0 and td.range > 0, "Turret valid: " .. tid)
	if not usedTurrets[tid] or usedTurrets[tid] <= 0 then
		allTurretsMounted = false
	end
end
check(allTurretsMounted, "All 7 turret archetypes mounted across the 9 Armed vessels")
check(NavalVesselRegistry.TURRET_ARCHETYPES.TeslaRailLance.rudderStallSec == 1.5, "TeslaRailLance 1.5s rudder stall")
check(NavalVesselRegistry.TURRET_ARCHETYPES.HarpoonBallista.grapplePull == true, "HarpoonBallista grapplePull == true")

-- 3 Free Ammo Modes
check(#NavalVesselRegistry.AMMO_ORDER == 3, "Exact 3 free ammo modes", tostring(#NavalVesselRegistry.AMMO_ORDER))
check(NavalVesselRegistry.AMMO_MODES.Iron.hullDmgMult == 1.0 and NavalVesselRegistry.AMMO_MODES.Iron.crewDmgMult == 1.0, "Iron ammo balanced 1.0x/1.0x")
check(NavalVesselRegistry.AMMO_MODES.Chain.rudderSlowPct == 0.40 and NavalVesselRegistry.AMMO_MODES.Chain.slowDurationSec == 4.0, "Chain ammo -40% slow / 4.0s")
check(NavalVesselRegistry.AMMO_MODES.Grape.crewDmgMult == 1.85 and NavalVesselRegistry.AMMO_MODES.Grape.pelletBonus == 4, "Grape ammo 1.85x crew / +4 pellets")
check(NavalVesselRegistry.nextAmmo("Iron") == "Chain" and NavalVesselRegistry.nextAmmo("Chain") == "Grape" and NavalVesselRegistry.nextAmmo("Grape") == "Iron", "nextAmmo cycles Iron->Chain->Grape->Iron")
for _, aid in ipairs(NavalVesselRegistry.AMMO_ORDER) do
	check(rgbMax(NavalVesselRegistry.AMMO_MODES[aid].accentColor) <= 217, "Ammo RGB <= 217: " .. aid)
end

-- Build all 14 ship models via ProceduralShipBuilder
_promptKeyboardCodeWrites = {}
local allBuiltOk = true
for _, v in ipairs(NavalVesselRegistry.ALL) do
	local m = ProceduralShipBuilder.buildShipModel(v, CFrame.new(0, 5, 0), nil, nil)
	local hasHull = m.PrimaryPart ~= nil and m.PrimaryPart.Name == "Hull"
	local hasHelm = m:FindFirstChild("HelmSeat") ~= nil
	local hasHeraldry = m:FindFirstChild("OrderHeraldryPanel") ~= nil
	local hasRepair = false
	local promptKeyCodesOk = true
	local barrelCount = 0
	local gunnerSeats = 0
	local kineticCount = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d.Name == "BoatRepairPrompt" then
			hasRepair = true
			if d.KeyboardKeyCode ~= Enum.KeyCode.G then promptKeyCodesOk = false end
		end
		if d.Name == "FireCannonPrompt" and d.KeyboardKeyCode ~= Enum.KeyCode.F then
			promptKeyCodesOk = false
		end
		if d:GetAttribute("IsBoatCannon") == true then barrelCount += 1 end
		if d:GetAttribute("IsGunnerSeat") == true then gunnerSeats += 1 end
		if CollectionService:HasTag(d, "TarosKineticShipPart") then kineticCount += 1 end
	end
	local bb = m.PrimaryPart and m.PrimaryPart:FindFirstChild("HullHpBillboard")
	local hpLbl = bb and bb:FindFirstChild("HpLabel")
	local nonGlowingBb = hpLbl ~= nil and hpLbl.TextStrokeTransparency == 1
	if not (hasHull and hasHelm and hasHeraldry and hasRepair and promptKeyCodesOk and barrelCount == #v.turrets and gunnerSeats == v.gunnerSeatCount and kineticCount >= 1 and nonGlowingBb) then
		allBuiltOk = false
		print("  [diag] Ship build mismatch: " .. v.id)
	end
end
check(allBuiltOk, "ProceduralShipBuilder builds all 14 vessels with Hull/Helm/Heraldry/Repair/Turrets/GunnerSeats/Kinetics/Non-Glowing Billboard")

check(
	#_promptKeyboardCodeWrites == 0,
	"ProceduralShipBuilder performs 0 invalid ProximityPrompt.KeyboardCode writes (uses KeyboardKeyCode)",
	tostring(#_promptKeyboardCodeWrites)
)

-- =========================================================================
-- SECTION 2: SeaWeatherConfig, GerstnerWaveField, BoatService, SeaDangerService
-- =========================================================================
section("2. Weather, GerstnerWaveField, BoatService & SeaDangerService")

check(#SeaWeatherConfig.ORDER == 5, "Exact 5 Sea Weather cells", tostring(#SeaWeatherConfig.ORDER))
check(SeaWeatherConfig.SAFE_HARBOR_MARGIN == 450, "Safe-Harbor margin == 450 studs", tostring(SeaWeatherConfig.SAFE_HARBOR_MARGIN))
for _, wid in ipairs(SeaWeatherConfig.ORDER) do
	local cell = SeaWeatherConfig.CELLS[wid]
	check(cell ~= nil and rgbMax(cell.ambientColor) <= 217, "Weather cell valid & RGB <= 217: " .. wid)
end

-- Safe-Harbor 450-stud shield check
local isl1 = Islands.getByIndex(1)
local insideHarborPos = isl1.center + makeVec3(isl1.radius + 200, 0, 0)
local safeSample = SeaWeatherConfig.sampleWeatherAt(insideHarborPos, 1000)
check(safeSample.inSafeHarbor == true and safeSample.cell.id == "Calm" and safeSample.crosswindVec.Magnitude == 0, "Safe Harbor (<450st) returns Calm + inSafeHarbor=true")

local offshorePos = makeVec3(25000, 0, 25000)
local offSample = SeaWeatherConfig.sampleWeatherAt(offshorePos, 1000)
check(offSample.inSafeHarbor == false, "Far offshore (>450st) returns inSafeHarbor=false")

-- Sample across grid to confirm all 5 weather cells are reachable
local seenWeather = {}
for t = 0, 5000, 125 do
	for _, dist in ipairs({ 0, 900, 2000, 5000 }) do
		local p = isl1.center + makeVec3(isl1.radius + dist, 0, t * 2)
		local s = SeaWeatherConfig.sampleWeatherAt(p, t)
		seenWeather[s.cell.id] = true
	end
end
local weatherReachCount = 0
for _ in pairs(seenWeather) do weatherReachCount += 1 end
check(weatherReachCount == 5, "All 5 Sea Weather cells reachable across distance bands", tostring(weatherReachCount))

-- GerstnerWaveField 4-octave & 6-point hull buoyancy + #16 waterfall spline
local wy, wnorm, wfoam = GerstnerWaveField.samplePoint(5000, 5000, 123.4, 1.5)
check(isFinite(wy) and isFinite(wfoam) and wfoam >= 0 and wfoam <= 1, "GerstnerWaveField.samplePoint returns finite height & foam in [0,1]")
check(math.abs(wnorm.Magnitude - 1.0) < 1e-4 and wnorm.Y > 0, "GerstnerWaveField.samplePoint returns upward unit normal")
check(math.abs(GerstnerWaveField.getHarborDamping(isl1.center.X, isl1.center.Z) - 0.22) < 1e-6, "Harbor damping == 0.22 inside island harbor")
check(math.abs(GerstnerWaveField.getHarborDamping(30000, 30000) - 1.0) < 1e-6, "Open-sea damping == 1.0 far from islands")

local avgY, pitch, roll, avgFoam = GerstnerWaveField.sample6PointHull(CFrame.new(10000, 0, 10000), 15, 5, 42.0, math.rad(3.5), 2.05)
check(isFinite(avgY) and math.abs(pitch) <= math.rad(3.5) + 1e-6 and math.abs(roll) <= math.rad(3.5) + 1e-6 and isFinite(avgFoam), "6-point hull sampler respects maxTiltRad=3.5 deg for Crystal vessels")

local wfEntry = GerstnerWaveField.getSkyTrenchEntry()
local inWf, wfAlpha, wfPos, wfTan = GerstnerWaveField.evaluateWaterfallSpline(wfEntry + makeVec3(0, 6, 0))
check(inWf == true and wfAlpha > 0 and wfAlpha < 1 and wfTan.Y > 0.5 and math.abs(wfTan.Magnitude - 1) < 1e-4, "#16 Shattered Sky-Trench 90-deg vertical waterfall spline lock active & upward tangent")
local outWf = GerstnerWaveField.evaluateWaterfallSpline(makeVec3(0, 0, 0))
check(outWf == false, "#16 waterfall spline returns false outside 58-stud lock radius")

-- BoatService runtime tests
BoatService.init(MockPlayerDataService.getSession)
local captain = makeMockPlayer(101, "CaptainA", offshorePos)
local rival = makeMockPlayer(102, "RivalB", offshorePos + makeVec3(15, 0, 0))
_mockSessions[101] = {
	profile = {
		verits = 50000, tarots = 50, aura = 10000, currentSeaId = 1,
		ownedBoats = { Ship_Dinghy = true }, selectedAmmoType = "Iron",
		equippedAccessories = {}, equippedArtifacts = {},
		unlockedTitles = {},
	},
	dirty = false,
}
_mockSessions[102] = {
	profile = {
		verits = 10000, tarots = 0, aura = 25000, currentSeaId = 1,
		ownedBoats = { Ship_Dinghy = true }, selectedAmmoType = "Iron",
		equippedAccessories = {}, equippedArtifacts = {},
		unlockedTitles = {},
	},
	dirty = false,
}

-- Sea 2 vessel blocked in Sea 1
local okSea2, msgSea2 = BoatService.buyVessel(captain, "Ship_SteamPinnace")
check(okSea2 == false and msgSea2 == "Sea locked", "Sea 2 vessel blocked in Sea 1", tostring(msgSea2))

-- Buy Sea 1 Armed vessel (Ship_FoundryGunboat = 1200 V|)
local okBuy, _ = BoatService.buyVessel(captain, "Ship_FoundryGunboat")
check(okBuy == true and _mockSessions[101].profile.verits == 48800 and _mockSessions[101].profile.ownedBoats.Ship_FoundryGunboat == true, "buyVessel deducts 1,200 V| and permanently unlocks Ship_FoundryGunboat")

-- Free 0 V| recall via spawnOwnedBoat
local veritsBeforeSpawn = _mockSessions[101].profile.verits
local okSpawn = BoatService.spawnOwnedBoat(captain, "Ship_FoundryGunboat", isl1.id)
check(okSpawn == true and _mockSessions[101].profile.verits == veritsBeforeSpawn, "spawnOwnedBoat launches permanently owned ship for 0 V|")

-- Safe-Harbor PvP shield blocks offshore attacker inside <450st
local harborBoat = BoatService.getActiveBoats()[1]
local hpBefore = harborBoat:GetAttribute("HullHp")
local dmgInHarbor = BoatService.applyHullDamage(harborBoat, 500, rival, false, false)
check(dmgInHarbor == false and harborBoat:GetAttribute("HullHp") == hpBefore, "Safe-Harbor 450-stud shield blocks PvP hull damage")

-- Move boat offshore -> damage applies with 5% armor + Chain shot 4s rudder slow
harborBoat:PivotTo(CFrame.new(offshorePos))
local dmgOffshore = BoatService.applyHullDamage(harborBoat, 1000, rival, true, false)
check(dmgOffshore == true and math.abs(harborBoat:GetAttribute("HullHp") - (hpBefore - 950)) < 1, "Offshore hull damage applies 5% armor mitigation (1000 -> 950)")
check((harborBoat:GetAttribute("RudderSlowUntil") or 0) > os.clock(), "Chain shot applies 4.0s RudderSlowUntil")

-- Phase-Slip immunity on Hornacis Escher-Glass Dhow
local dhow = BoatService.spawnBoat("Ship_MirrorGlassDhow", CFrame.new(offshorePos), captain)
dhow:SetAttribute("PhaseSlipUntil", os.clock() + 2.5)
local slipHit = BoatService.applyHullDamage(dhow, 500, rival, false, false)
check(slipHit == false, "Hornacis Escher-Glass Dhow Phase-Slip grants 2.5s hull immunity")

-- Sink ship -> 15s dock respawn cooldown + rival Aura reward (+4500 for Sea 3)
dhow:SetAttribute("PhaseSlipUntil", 0)
local rivalAuraBefore = _mockSessions[102].profile.aura
BoatService.applyHullDamage(dhow, 99999, rival, false, false)
check(dhow:GetAttribute("Sinking") == true, "Ship transitions to Sinking at 0 HP")
check(_mockSessions[102].profile.aura == rivalAuraBefore + 4500, "Open-sea Sea 3 ship sink grants +4,500 Aura", tostring(_mockSessions[102].profile.aura - rivalAuraBefore))
local okCooldown, msgCooldown = BoatService.spawnOwnedBoat(captain, "Ship_FoundryGunboat", isl1.id)
check(okCooldown == false and msgCooldown == "Sink cooldown", "15s dock respawn cooldown enforced after sink (zero permanent loss)")

-- SeaDangerService vortex current + humanoid-only fleet verification
local curSafe = SeaDangerService.sampleCurrentVelocity(offshorePos, 2, 100)
local curDanger = SeaDangerService.sampleCurrentVelocity(offshorePos, 5, 100)
check(curSafe.Magnitude == 0 and curDanger.Magnitude > 0 and isFinite(curDanger.X) and isFinite(curDanger.Z), "SeaDangerService vortex current: 0 at Danger<3, non-zero finite at Danger 5")

-- =========================================================================
-- SECTION 3: Secret Orders, Mercy Shield, Aura Bounty, #0 DPS Dummy & Codex
-- =========================================================================
section("3. Secret Orders, Mercy Shield, Bounty, DPS Dummy & 8-Tab Codex")

check(SecretOrderConfig.CREATION_FEE_VERITS == 5000, "Secret Order creation fee == 5,000 V|")
check(SecretOrderConfig.MAX_MEMBERS == 30, "Secret Order max members == 30")
check(SecretOrderConfig.PVP_MERCY_SHIELD_SEC == 900, "PvP Mercy Shield == 900s (15m)")
check(SecretOrderConfig.BOUNTY_AURA_BONUS_PCT == 0.10, "Aura Bounty bonus == 10%")
check(SecretOrderConfig.BOUNTY_BASE_VERITS == 1800, "Aura Bounty Verits payout == 1,800 V|")
check(#SecretOrderConfig.HERALDRY_COLORS == 8, "Exact 8 Secret Order Heraldry colors")
local maxHeraldryRgb = 0
for _, h in ipairs(SecretOrderConfig.HERALDRY_COLORS) do
	local m = rgbMax(h.color)
	if m > maxHeraldryRgb then maxHeraldryRgb = m end
end
check(maxHeraldryRgb <= 217, "All 8 Heraldry colors RGB <= 217", "max=" .. tostring(maxHeraldryRgb))
check(SecretOrderConfig.sanitizeOrderName("  Crimson Tarot!  ") == "Crimson Tarot", "sanitizeOrderName strips symbols & trims")
check(SecretOrderConfig.sanitizeOrderName("ab") == nil, "sanitizeOrderName rejects < 3 chars")
check(#SecretOrderConfig.DUMMY_MODE_ORDER == 3, "3 DPS Dummy modes (Unarmored/BossArmor/Blocking)")
check(SecretOrderConfig.DUMMY_MODES.Unarmored.damageReduction == 0 and SecretOrderConfig.DUMMY_MODES.BossArmor.damageReduction == 0.30 and SecretOrderConfig.DUMMY_MODES.Blocking.damageReduction == 0.70 and SecretOrderConfig.DUMMY_MODES.Blocking.postureMax == 100, "DPS Dummy mode stats match spec")

-- Initialize SocialCodexService & AllyService
SocialCodexService.init()
AllyService.init()
local socialActionEv = Remotes.getEvent("SocialCodexAction")

-- Spawn captain's ship so we can test live OrderHeraldryPanel tinting
local orderShip = BoatService.spawnBoat("Ship_FoundryGunboat", CFrame.new(offshorePos), captain)

-- CreateOrder: 5,000 V| fee + ship tinting + Title #133/#134
local vBeforeOrder = _mockSessions[101].profile.verits
socialActionEv.OnServerEvent:Fire(captain, { action = "CreateOrder", name = "Tarot Vanguard", colorId = "crimson_moon" })
check(_mockSessions[101].profile.verits == vBeforeOrder - 5000, "CreateOrder deducts 5,000 V|")
check(_mockSessions[101].profile.secretOrderName == "Tarot Vanguard", "CreateOrder sets profile.secretOrderName")
check(_mockSessions[101].profile.unlockedTitles.t133 == true and _mockSessions[101].profile.unlockedTitles.t134 == true, "CreateOrder unlocks Titles #133 & #134")
local heraldryPanel = orderShip:FindFirstChild("OrderHeraldryPanel")
check(heraldryPanel ~= nil and heraldryPanel.Color == SecretOrderConfig.HERALDRY_BY_ID.crimson_moon.color, "CreateOrder tints active ship OrderHeraldryPanel to Crimson Moon")

-- InviteOrder + AcceptOrder -> Auto-Ally via AllyService!
local allyMate = makeMockPlayer(103, "OrderMate", offshorePos + makeVec3(10, 0, 0))
_mockSessions[103] = {
	profile = { verits = 1000, tarots = 0, aura = 5000, unlockedTitles = {}, ownedBoats = { Ship_Dinghy = true } },
	dirty = false,
}
socialActionEv.OnServerEvent:Fire(captain, { action = "InviteOrder", targetUserId = 103 })
socialActionEv.OnServerEvent:Fire(allyMate, { action = "AcceptOrder" })
check(SocialCodexService.areOrderMembers(captain, allyMate) == true, "Secret Order members recognized by SocialCodexService.areOrderMembers")
check(AllyService.areAllies(captain, allyMate) == true and AllyService.canDamage(captain, allyMate) == false, "Secret Order members are auto-allied in AllyService (friendly-fire blocked)")

-- SetOrderColor -> updates ship tinting & unlocks #135
socialActionEv.OnServerEvent:Fire(captain, { action = "SetOrderColor", colorId = "night_violet" })
check(heraldryPanel.Color == SecretOrderConfig.HERALDRY_BY_ID.night_violet.color, "SetOrderColor re-tints OrderHeraldryPanel to Evernight Violet")
check(_mockSessions[101].profile.unlockedTitles.t135 == true, "SetOrderColor unlocks Title #135")

-- 15m (900s) PvP Mercy Shield + auto-clear + 10% Aura Bounty Contract (+1,800 V|)
socialActionEv.OnServerEvent:Fire(captain, { action = "AcceptBounty" })
check(_mockSessions[101].profile.unlockedTitles.t136 == true, "AcceptBounty unlocks Title #136")
local capAuraBefore = _mockSessions[101].profile.aura
local capVeritsBefore = _mockSessions[101].profile.verits
local rivalCurAura = _mockSessions[102].profile.aura
local expectedBaseAura = math.max(500, math.floor(math.min(25000, rivalCurAura * 0.02)))
local expectedBonusAura = math.max(250, math.floor(expectedBaseAura * 0.10 + 0.5))
local expectedTotalAura = expectedBaseAura + expectedBonusAura
SocialCodexService.onPvpKill(captain, rival)
check(SocialCodexService.hasMercyShield(rival) == true, "PvP victim receives 15m (900s) PvP Mercy Shield")
check((_mockSessions[102].profile.pvpMercyUntil - os.time()) >= 895 and (_mockSessions[102].profile.pvpMercyUntil - os.time()) <= 901, "Mercy Shield duration == 900s")
check(_mockSessions[101].profile.aura == capAuraBefore + expectedTotalAura, "Aura Bounty Contract grants base + 10% Aura bonus (min 250)", string.format("got=%d expected=%d rivalAura=%d", _mockSessions[101].profile.aura - capAuraBefore, expectedTotalAura, rivalCurAura))
check(_mockSessions[101].profile.verits == capVeritsBefore + 1800, "Aura Bounty Contract grants +1,800 V|")
check(_mockSessions[101].profile.unlockedTitles.t137 == true, "Completing Bounty Contract unlocks Title #137")

-- Voluntary/Attack clear of Mercy Shield
socialActionEv.OnServerEvent:Fire(rival, { action = "ClearMercyShield" })
check(SocialCodexService.hasMercyShield(rival) == false, "ClearMercyShield clears Mercy Shield early")
check(_mockSessions[102].profile.unlockedTitles.t140 == true, "ClearMercyShield unlocks Title #140")

-- #0 Sanctuary DPS Training Dummy (3 modes)
local dummyFolder = makeInstance("Folder", "Sanctuary")
local kbBeforeDummy = #_promptKeyboardCodeWrites
local dummy = SocialCodexService.spawnTrainingDummy(dummyFolder, makeVec3(0, 5, 0))
check(dummy ~= nil and dummy:GetAttribute("IsDpsDummy") == true, "#0 DPS Training Dummy spawns with IsDpsDummy=true")
local dummyPrompt = dummy.PrimaryPart and dummy.PrimaryPart:FindFirstChild("DummyModePrompt")
check(
	#_promptKeyboardCodeWrites == kbBeforeDummy
		and dummyPrompt ~= nil
		and dummyPrompt.KeyboardKeyCode == Enum.KeyCode.E,
	"SocialCodexService.spawnTrainingDummy uses ProximityPrompt.KeyboardKeyCode = E (0 invalid KeyboardCode writes)",
	string.format("badWrites=%d key=%s", #_promptKeyboardCodeWrites - kbBeforeDummy, tostring(dummyPrompt and dummyPrompt.KeyboardKeyCode and dummyPrompt.KeyboardKeyCode.Name))
)

local function countTitleUnlockedEvents(plr)
	local n = 0
	for _, ev in ipairs(_firedEvents) do
		if ev.remote == "TitleUnlocked" and ev.player == plr then
			n += 1
		end
	end
	return n
end

-- Mode 1: Unarmored (0% DR) -> combo = 1,000 unlocks #138 only
_mockVfxEvents = {}
_mockSessions[101].dirty = false
local titleEvBeforeDummy = countTitleUnlockedEvents(captain)
local syncsBeforeDummy = _mockSyncs
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 1000, false, false, "M1")
local d1 = _mockVfxEvents[#_mockVfxEvents]
check(d1 ~= nil and d1.payload.amount == 1000, "DPS Dummy Unarmored (0% DR): 1000 -> 1000")
check(
	_mockSessions[101].profile.unlockedTitles.t138 == true
		and _mockSessions[101].profile.unlockedTitles.t139 ~= true
		and _mockSessions[101].dirty == true
		and countTitleUnlockedEvents(captain) == titleEvBeforeDummy + 1
		and _mockSyncs == syncsBeforeDummy + 1,
	"DPS Dummy hit > 0 unlocks Title #138 once (marks dirty & syncs; does not prematurely unlock #139)"
)

-- Mode 2: BossArmor (30% DR) -> combo = 1,700 (no redundant TitleUnlocked/sync spam)
socialActionEv.OnServerEvent:Fire(captain, { action = "ToggleDummyMode" })
_mockSessions[101].dirty = false
local titleEvBeforeHit2 = countTitleUnlockedEvents(captain)
local syncsBeforeHit2 = _mockSyncs
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 1000, false, false, "M1")
local d2 = _mockVfxEvents[#_mockVfxEvents]
check(d2 ~= nil and d2.payload.amount == 700, "DPS Dummy BossArmor (30% DR): 1000 -> 700", tostring(d2 and d2.payload.amount))
check(
	countTitleUnlockedEvents(captain) == titleEvBeforeHit2
		and _mockSyncs == syncsBeforeHit2
		and _mockSessions[101].dirty == false,
	"Subsequent DPS Dummy hit below 10,000 combo emits 0 duplicate TitleUnlocked/syncClient calls"
)

-- Mode 3: Blocking (70% DR, 100 Posture, Guard Break bypasses DR) -> combo = 2,000 then 3,000
socialActionEv.OnServerEvent:Fire(captain, { action = "ToggleDummyMode" })
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 1000, false, false, "M1")
local d3 = _mockVfxEvents[#_mockVfxEvents]
check(d3 ~= nil and d3.payload.amount == 300 and d3.payload.label == "BLOCKED", "DPS Dummy Blocking (70% DR): 1000 -> 300 BLOCKED")
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 1000, false, true, "PowerBomb")
local d4 = _mockVfxEvents[#_mockVfxEvents]
check(d4 ~= nil and d4.payload.amount == 1000 and d4.payload.label == "GUARD BREAK!", "DPS Dummy Blocking + Guard Break: 1000 -> 1000 GUARD BREAK!")
check(_mockSessions[101].profile.unlockedTitles.t139 ~= true, "DPS Dummy combo 3,000 (< 10,000) keeps Title #139 locked")

-- Cross 10,000 combo threshold -> combo = 10,500 unlocks #139 once, then subsequent hits do not spam
_mockSessions[101].dirty = false
local titleEvBefore139 = countTitleUnlockedEvents(captain)
local syncsBefore139 = _mockSyncs
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 7500, true, true, "GiantHeavy")
check(
	_mockSessions[101].profile.unlockedTitles.t139 == true
		and _mockSessions[101].dirty == true
		and countTitleUnlockedEvents(captain) == titleEvBefore139 + 1
		and _mockSyncs == syncsBefore139 + 1,
	"DPS Dummy combo >= 10,000 unlocks Title #139 once via SocialCodexService.damageDummyInRadius"
)
_mockSessions[101].dirty = false
local titleEvAfter139 = countTitleUnlockedEvents(captain)
local syncsAfter139 = _mockSyncs
SocialCodexService.damageDummyInRadius(captain, makeVec3(0, 5, 0), 10, 1000, false, true, "M1")
check(
	countTitleUnlockedEvents(captain) == titleEvAfter139
		and _mockSyncs == syncsAfter139
		and _mockSessions[101].dirty == false,
	"Subsequent DPS Dummy hits after #138/#139 unlock emit 0 duplicate TitleUnlocked/syncClient calls"
)

-- 8-Tab Discovery Codex (418 public entries & 25/50/75/100% milestones)
check(#DiscoveryCodexConfig.TAB_ORDER == 8, "Discovery Codex has 8 tabs")
check(#DiscoveryCodexConfig.MILESTONES == 4, "Discovery Codex has 4 Tarot milestones (25/50/75/100%)")
local emptySummary = DiscoveryCodexConfig.computeSummary({})
check(emptySummary.totalEntries == 420, "Discovery Codex totalEntries == 420 (21+20+60+12+108+30+14+155 public titles)", tostring(emptySummary.totalEntries))
check(emptySummary.byId.Islands.total == 21 and emptySummary.byId.Bosses.total == 20 and emptySummary.byId.Accessories.total == 60 and emptySummary.byId.Relics.total == 12 and emptySummary.byId.Herbs.total == 108 and emptySummary.byId.Pathways.total == 30 and emptySummary.byId.Ships.total == 14 and emptySummary.byId.Titles.total == 155, "All 8 Codex tab totals verified (155 public titles)")
local adminOnlySummary = DiscoveryCodexConfig.computeSummary({
	unlockedTitles = { t_admin_creator = true, t_admin_seq0 = true, t_admin_shinmei = true },
})
check(adminOnlySummary.byId.Titles.unlocked == 0, "Discovery Codex ignores adminOnly title IDs in unlockedTitles", tostring(adminOnlySummary.byId.Titles.unlocked))

-- Test non-admin max unlock (all 418 public entries, excluding 3 adminOnly titles)
local maxPublicProfile = {
	discoveredIslands = {}, defeatedBossIslands = {}, ownedAccessories = {},
	ownedRelics = {}, discoveredHerbs = {}, discoveredPathways = {},
	ownedBoats = {}, unlockedTitles = {}, claimedCodexMilestones = {}, tarots = 0,
}
for _, isl in ipairs(Islands.LIST) do maxPublicProfile.discoveredIslands[isl.id] = true end
for i = 1, 20 do maxPublicProfile.defeatedBossIslands["boss_" .. i] = true end
local BossAcc = require("BossAccessoryRegistry")
for _, a in ipairs(BossAcc.ALL) do maxPublicProfile.ownedAccessories[a.id] = true end
local SealedRelic = require("BoundRelicRegistry")
for _, r in ipairs(SealedRelic.ALL) do maxPublicProfile.ownedRelics[r.id] = true end
for _, f in ipairs(SpiritHerbRegistry.PLAYABLE) do maxPublicProfile.discoveredHerbs[f.id] = true end
for _, p in ipairs(PathwayRegistry.ALL) do maxPublicProfile.discoveredPathways[p.id] = true end
for _, s in ipairs(NavalVesselRegistry.ALL) do maxPublicProfile.ownedBoats[s.id] = true end
for _, t in ipairs(TitleRegistry.LIST) do
	if not t.adminOnly then maxPublicProfile.unlockedTitles[t.id] = true end
end
local nonAdminMax = DiscoveryCodexConfig.computeSummary(maxPublicProfile)
check(
	nonAdminMax.totalUnlocked == 420 and nonAdminMax.totalEntries == 420 and nonAdminMax.overallPct == 100.0,
	"Non-admin max Codex unlock reaches 420/420 (100.0%)",
	string.format("%d/%d (%.1f%%)", nonAdminMax.totalUnlocked, nonAdminMax.totalEntries, nonAdminMax.overallPct)
)

sandboxRequire("RemoteSanitizer").clearPlayer(101)
-- Claim 25/50/75/100% milestones & verify double-claim blocked
_mockSessions[101].profile = maxPublicProfile
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_25" })
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_50" })
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_75" })
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_75" }) -- dup attempt
check(maxPublicProfile.tarots == 850, "Codex 25/50/75% milestones award 100+250+500=850 Tarots (no double-claim)", tostring(maxPublicProfile.tarots))
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_100" })
socialActionEv.OnServerEvent:Fire(captain, { action = "ClaimCodexMilestone", milestoneId = "codex_100" }) -- dup attempt
check(
	maxPublicProfile.claimedCodexMilestones.codex_100 == true and maxPublicProfile.tarots == 2050,
	"Non-admin at 420/420 (100.0%) claims codex_100 for +1,200 Tarots (2,050 total, no double-claim)",
	string.format("claimed=%s tarots=%d", tostring(maxPublicProfile.claimedCodexMilestones.codex_100), maxPublicProfile.tarots)
)

-- =========================================================================
-- SECTION 4: 158-Title Registry & TitleService
-- =========================================================================
section("4. 158-Title Registry & TitleService")

check(#TitleRegistry.LIST == 158, "TitleRegistry has exact 158 titles (#001-#153 + 3 Admin)", tostring(#TitleRegistry.LIST))
local publicTitleCount, adminTitleCount, dupTitles = 0, 0, 0
local seenTIds = {}
for _, td in ipairs(TitleRegistry.LIST) do
	if seenTIds[td.id] then dupTitles += 1 end
	seenTIds[td.id] = true
	if td.adminOnly then adminTitleCount += 1 else publicTitleCount += 1 end
end
check(publicTitleCount == 155 and adminTitleCount == 3 and dupTitles == 0, "155 public + 3 adminOnly titles, 0 duplicates", string.format("%d/%d/%d", publicTitleCount, adminTitleCount, dupTitles))

local slice = { unlockedTitles = {}, equippedTitleId = nil, titlePlainWhite = false }
-- Normal player cannot unlock adminOnly title
check(TitleService.unlock(rival, slice, "t_admin_shinmei") == false, "Normal player blocked from unlocking adminOnly title")
-- Unlock public title & verify Safe-Zone equip gate
check(TitleService.unlock(rival, slice, "t001") == true, "Normal player unlocks public title t001")
-- Rival is offshore -> Equip rejected!
local eqFarOk, _ = TitleService.handleAction(rival, slice, { action = "Equip", titleId = "t001" })
check(eqFarOk == false, "TitleService.handleAction rejects Equip outside Safe-Zone Title Specialist")
-- Move rival next to #0 Sanctuary Title Specialist
local hub = Islands.getByIndex(0)
rival.Character.PrimaryPart.Position = hub.center + makeVec3(0, 3, -30)
local eqNearOk, _ = TitleService.handleAction(rival, slice, { action = "Equip", titleId = "t001" })
check(eqNearOk == true and rival:GetAttribute("EquippedTitleText") == "North Docks Hand", "TitleService equips unlocked title at #0 Sanctuary Title Specialist & replicates attributes")
local pwOk, _ = TitleService.handleAction(rival, slice, { action = "TogglePlainWhite" })
check(pwOk == true and rival:GetAttribute("EquippedTitleHex") == "#FFFFFF" and rival:GetAttribute("EquippedTitlePlainWhite") == true, "TogglePlainWhite replicates #FFFFFF")
-- Check feature unlock hooks + 50/100 meta titles + codex_100 #144 unlock
TitleService.checkFeatureUnlocks(rival, slice, { raceId = "Sanguine", triTagActive = true, relicCount = 12, temperStars = 5, ownedShipsCount = 14, launchedArmedShip = true, dummyComboTotal = 10000, codexMilestoneId = "codex_100" })
check(slice.unlockedTitles.t106 and slice.unlockedTitles.t107 and slice.unlockedTitles.t114 and slice.unlockedTitles.t117 and slice.unlockedTitles.t119 and slice.unlockedTitles.t129 and slice.unlockedTitles.t139 and slice.unlockedTitles.t144, "TitleService.checkFeatureUnlocks unlocks race/tri-tag/relic/temper/ship/dummy/codex_100 (#144) titles")

-- =========================================================================
-- SECTION 5: Zero-Trust RBAC, Developer Arsenal & TelemetryService
-- =========================================================================
section("5. Zero-Trust RBAC, Developer Arsenal & TelemetryService")

-- Locked AdminWhitelist defaults (Owner UserId = 3696431759 locked)
local ownerCount = 0
for uid, flag in pairs(AdminWhitelist.OWNER_USER_IDS) do
	if flag == true then ownerCount += 1 end
	check(uid == 3696431759 and flag == true, "AdminWhitelist OWNER_USER_IDS contains only locked Owner 3696431759", tostring(uid))
end
check(AdminWhitelist.OWNER_USER_IDS[3696431759] == true and ownerCount == 1 and next(AdminWhitelist.LEAD_DEV_USER_IDS) == nil and next(AdminWhitelist.ROLE_BY_USER_ID) == nil, "AdminWhitelist OWNER[3696431759]==true; LEAD_DEV/ROLE empty (locked default)")
check(AdminWhitelist.STUDIO_LOCAL_OWNER_FALLBACK == true, "AdminWhitelist STUDIO_LOCAL_OWNER_FALLBACK == true (locked default)")

-- Live server mode (_mockIsStudio == false)
_mockIsStudio = false
local creatorPlr = makeMockPlayer(_mockCreatorId, "UniverseCreator", makeVec3(0, 10, 0))
local leadDevPlr = makeMockPlayer(800002, "LeadDevTest", makeVec3(10, 10, 0))
local modPlr = makeMockPlayer(800003, "ModTest", makeVec3(20, 10, 0))
local qaPlr = makeMockPlayer(800004, "QATest", makeVec3(30, 10, 0))
local normPlr = makeMockPlayer(800005, "NormalPlayer", makeVec3(40, 10, 0))

AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[800002] = "LeadDev"
AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[800003] = "GameModerator"
AdminRBACService.RBAC_CONFIG.ROLE_BY_USER_ID[800004] = "QA"

check(AdminRBACService.getRole(creatorPlr) == "Owner", "game.CreatorId auto-authorized as Owner")
check(AdminRBACService.getRole(leadDevPlr) == "LeadDev", "Configured LeadDev resolves to LeadDev")
check(AdminRBACService.getRole(modPlr) == "GameModerator", "Configured GameModerator resolves to GameModerator")
check(AdminRBACService.getRole(qaPlr) == "QA", "Configured QA resolves to QA")
check(AdminRBACService.getRole(normPlr) == "None", "Unlisted player resolves to None on live server")
check(AdminRBACService.isAuthorizedDeveloper(creatorPlr) and AdminRBACService.isAuthorizedDeveloper(leadDevPlr), "Owner & LeadDev are Authorized Developers")
check(not AdminRBACService.isAuthorizedDeveloper(modPlr) and not AdminRBACService.isAuthorizedDeveloper(qaPlr) and not AdminRBACService.isAuthorizedDeveloper(normPlr), "GameModerator, QA, and None are NOT Authorized Developers")

-- Studio solo fallback check
_mockIsStudio = true
check(AdminRBACService.getRole(normPlr) == "Owner", "Studio solo fallback grants Owner when RunService:IsStudio() == true")
_mockIsStudio = false

-- Creator/Admin self-ban guard + BanAsync validation
check(AdminRBACService.isProtectedFromBan(_mockCreatorId) == true, "CreatorId protected from ban")
check(AdminRBACService.isProtectedFromBan(800002) == true, "Staff ROLE_BY_USER_ID protected from ban")
check(AdminRBACService.isProtectedFromBan(0) == true and AdminRBACService.isProtectedFromBan(0/0) == true, "Invalid/NaN UserIds protected from ban")
local banCreatorOk = AdminRBACService.banPlayer(modPlr, _mockCreatorId, 3600, "test", "test", true)
check(banCreatorOk == false, "Moderator cannot ban Universe Creator (Self-Ban Guard)")
local banZeroDurOk = AdminRBACService.banPlayer(modPlr, 800005, 0, "test", "test", true)
check(banZeroDurOk == false, "banPlayer rejects Duration == 0")
local banValidOk = AdminRBACService.banPlayer(modPlr, 800005, 3600, "exploit", "audit", true)
check(banValidOk == true and #_banLog == 1, "Moderator can BanAsync normal player with valid duration >= 60s")
local unbanByModOk = AdminRBACService.unbanPlayer(modPlr, 800005)
check(unbanByModOk == false, "GameModerator blocked from UnbanAsync (requires LeadDev+)")
local unbanByLeadOk = AdminRBACService.unbanPlayer(leadDevPlr, 800005)
check(unbanByLeadOk == true and #_unbanLog == 1, "LeadDev allowed to UnbanAsync")

-- Profile-safe Server Kick immunity (canEvictTarget)
check((AdminRBACService.canEvictTarget(leadDevPlr, creatorPlr)) == false, "LeadDev CANNOT evict Universe Creator")
check((AdminRBACService.canEvictTarget(creatorPlr, creatorPlr)) == false, "Owner CANNOT evict self")
check((AdminRBACService.canEvictTarget(leadDevPlr, normPlr)) == true, "LeadDev CAN evict normal player")
check((AdminRBACService.canEvictTarget(modPlr, normPlr)) == false, "GameModerator CANNOT use Developer Kick")

-- Zero public pool leaks for DevFruit_Shinmei & DevPathway_SkyCrown
check(SpiritHerbRegistry.get(DevArsenalConfig.SHINMEI_FRUIT_ID) == nil, "DevFruit_Shinmei NOT in SpiritHerbRegistry public pool")
check(PathwayRegistry.get(DevArsenalConfig.SKY_CROWN_PATHWAY_ID) == nil, "DevPathway_SkyCrown (#31) NOT in PathwayRegistry public pool")
check(DevArsenalConfig.SKY_CROWN_PATHWAY_DEF.number == 31 and DevArsenalConfig.SKY_CROWN_PATHWAY_DEF.rank == 0, "Pathway #31 is Sequence 0")
check(DevArsenalConfig.RANK0_PASSIVE_MULT == 2.0 and PathwayRegistry.getRankPassiveMult(0) == 2.0, "Sequence 0 passive scaling == 2.00x")
check(DevArsenalConfig.TRUE_STUN_DURATION_SEC == 30.0, "DeveloperTrueStun duration == 30.0s")
check(rgbMax(DevArsenalConfig.SHINMEI_FRUIT_DEF.primaryColor) <= 217 and rgbMax(DevArsenalConfig.SHINMEI_FRUIT_DEF.accentColor) <= 217, "Shinmei PBR colors <= 217 RGB")

-- DeveloperArsenalService runtime tests
_mockSessions[_mockCreatorId] = {
	profile = { activeHerbId = "Flame", activePathwayId = "Seer", pathwayRank = 7, currentSeaId = 1, masteryArchive = {}, unlockedTitles = {} },
	devFlags = DevArsenalConfig.createDefaultDevFlags(),
	skillCooldowns = {}, energy = 500, maxEnergy = 500,
}
_mockSessions[800005] = {
	profile = { activeHerbId = "Smoke", activePathwayId = "Seer", pathwayRank = 8, currentSeaId = 1, masteryArchive = {}, unlockedTitles = {} },
	devFlags = DevArsenalConfig.createDefaultDevFlags(),
	bufferedCounterKey = "Z",
	skillCooldowns = {}, energy = 500, maxEnergy = 500,
}

-- Unauthorized player blocked from equipping Shinmei / Pathway #31 / Seq 0
check((DeveloperArsenalService.equipShinmei(normPlr, normPlr)) == false, "Normal player blocked from equipShinmei")
check((DeveloperArsenalService.equipShinmei(creatorPlr, normPlr)) == false, "Owner blocked from granting Shinmei to non-developer")
check((DeveloperArsenalService.equipDevPathway(creatorPlr, normPlr)) == false, "Owner blocked from granting Pathway #31 to non-developer")
check((DeveloperArsenalService.setRank(creatorPlr, normPlr, 0)) == false, "Owner blocked from setting Sequence 0 on non-developer")

-- Creator equips & toggles Shinmei + Pathway #31 (archives & restores previous loadout)
local eqShinOk = DeveloperArsenalService.equipShinmei(creatorPlr, creatorPlr)
check(eqShinOk == true and _mockSessions[_mockCreatorId].profile.activeHerbId == "DevFruit_Shinmei" and _mockSessions[_mockCreatorId].profile.archivedDevPrevHerbId == "Flame", "Owner equips Shinmei & archives previous Fruit (Flame)")
check(_mockSessions[_mockCreatorId].profile.unlockedTitles.t_admin_shinmei == true, "Equipping Shinmei unlocks t_admin_shinmei (#000)")
DeveloperArsenalService.equipShinmei(creatorPlr, creatorPlr)
check(_mockSessions[_mockCreatorId].profile.activeHerbId == "Flame", "Toggling Shinmei OFF restores archived Flame fruit")

local eqPathOk = DeveloperArsenalService.equipDevPathway(creatorPlr, creatorPlr)
check(eqPathOk == true and _mockSessions[_mockCreatorId].profile.activePathwayId == "DevPathway_SkyCrown" and _mockSessions[_mockCreatorId].profile.pathwayRank == 0, "Owner equips Pathway #31 at Sequence 0")
DeveloperArsenalService.equipDevPathway(creatorPlr, creatorPlr)
check(_mockSessions[_mockCreatorId].profile.activePathwayId == "Seer" and _mockSessions[_mockCreatorId].profile.pathwayRank == 7, "Toggling Pathway #31 OFF restores archived Seer Seq 7")

-- 30.0s DeveloperTrueStun + counter-buffer clear + recast early release + Creator immunity
local stunSelfOk = DeveloperArsenalService.applyDeveloperTrueStun(creatorPlr, 30.0, leadDevPlr)
check(stunSelfOk == false, "LeadDev cannot apply 30s DeveloperTrueStun to Universe Creator")
local stunOk = DeveloperArsenalService.applyDeveloperTrueStun(normPlr, 30.0, creatorPlr)
check(stunOk == true and normPlr:GetAttribute("DevTrueStunned") == true and _mockSessions[800005].bufferedCounterKey == nil and normPlr.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "30s DeveloperTrueStun locks WalkSpeed=0, sets DevTrueStunned=true, clears bufferedCounterKey")
local releaseOk = DeveloperArsenalService.applyDeveloperTrueStun(normPlr, 30.0, creatorPlr)
check(releaseOk == true and normPlr:GetAttribute("DevTrueStunned") == false and normPlr.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16, "Recasting DeveloperTrueStun acts as early-release toggle")

-- Profile-safe [C] Server Kick via handleDevSkill
normPlr.Character.PrimaryPart.Position = makeVec3(0, 10, 50)
_kickLog = {}
_tradeCancels = {}
_savedSessions = {}
DeveloperArsenalService.handleDevSkill(creatorPlr, _mockSessions[_mockCreatorId], 2, "C", { targetPos = makeVec3(0, 10, 50) }, function() end)
check(#_tradeCancels == 1 and #_savedSessions == 1 and #_kickLog == 1 and _kickLog[1].userId == 800005, "[C] Server Kick cancels active trade, saves session, audits, and kicks target")

-- TelemetryService sanity (pcall-guarded, zero throws, ignores <=0 economy)
_analyticsEvents = {}
TelemetryService.logEconomy(normPlr, "Sink", "Verits", 0, 1000, "Shop", "ignored_zero")
TelemetryService.logEconomy(normPlr, "Sink", "Verits", 5000, 5000, "Shop", "create_secret_order")
TelemetryService.logProgressionStart(normPlr, "FirstSea", 1, "Island1")
TelemetryService.logProgressionComplete(normPlr, "FirstSea", 1, "Island1")
TelemetryService.logFunnelStep(normPlr, "Onboarding", 1, "Spawn")
TelemetryService.logJourney(normPlr, "Naval", "LaunchBoat")
TelemetryService.logCustom(normPlr, "TestMetric", 42)
check(#_analyticsEvents == 6, "TelemetryService emits all 6 valid event types & skips 0-amount economy event", tostring(#_analyticsEvents))

-- Zero DataStore writes invariant
check(_dataStoreWriteCount == 0, "ZERO DataStore writes executed during entire sandbox run", tostring(_dataStoreWriteCount))
check(#auditFindings == 0, "Zero unresolved Wave 5 audit findings", tostring(#auditFindings))

-- =========================================================================
-- Summary
-- =========================================================================
print(string.format("\n=== WAVE 5 SANDBOX SUMMARY: %d PASSED, %d FAILED, %d AUDIT FINDINGS ===", passed, failed, #auditFindings))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAIL: " .. f)
	end
	error("Wave 5 sandbox test had " .. tostring(failed) .. " failure(s)")
end
