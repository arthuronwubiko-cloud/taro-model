--!strict
-- Rotating 25-Minute (1,500s) 100% Humanoid Server Flashpoint Service.
-- Three rotating flashpoint encounters across canonical trade lanes & fortresses:
--   1. convoy: Grand-Admiral 3-Ship Treasure Convoy (Chain-Shot sail crippling + Admiral boarding)
--   2. siege:  Fortress Armory Siege (opens FortressSiegeGate on #3 Iron Foundry or #13 Ash Crater Isle for 10m)
--   3. hunter: High-Aura Syndicate Hunter Skiffs (elite Humanoid ambush skiffs tracking high-Aura sailors)
-- Syncs live state to SeaMapBoardService.setFlashpoint(...) and WorldPulseSync remote
-- (4h Spirit Herb Stock countdown, active Sea Weather cell, active Flashpoint & Event countdown).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ServerFlashpointService = {}

export type FlashpointKind = "convoy" | "siege" | "hunter"

export type ConvoyVesselState = {
	shipIndex: number,
	name: string,
	role: string,
	hp: number,
	maxHp: number,
	sailHp: number,
	maxSailHp: number,
	crippled: boolean,
	boarded: boolean,
	defeated: boolean,
	x: number,
	z: number,
}

export type ActiveFlashpoint = {
	id: string,
	kind: FlashpointKind,
	name: string,
	summary: string,
	islandId: string?,
	islandIndex: number?,
	targetUserId: number?,
	targetPlayerName: string?,
	x: number,
	z: number,
	startX: number,
	startZ: number,
	endX: number,
	endZ: number,
	startedAt: number,
	durationSec: number,
	remainingSec: number,
	completed: boolean,
	hostileArchetype: string,
	hostileCount: number,
	wave: number,
	maxWaves: number,
	bossDefeated: boolean,
	vessels: { ConvoyVesselState }?,
	contributions: { [number]: number },
}

export type FlashpointSnapshot = {
	kind: string,
	active: boolean,
	flashpoint: {
		id: string,
		kind: FlashpointKind,
		name: string,
		summary: string,
		islandId: string?,
		islandIndex: number?,
		x: number,
		z: number,
		remainingSec: number,
		durationSec: number,
		wave: number,
		maxWaves: number,
		vesselsAlive: number,
		vesselsCrippled: number,
		targetPlayerName: string?,
		hostileArchetype: string,
	}?,
	nextFlashpointSec: number,
	herbStockRemainingSec: number,
	weatherCell: string,
	weatherDisplayName: string,
	weatherStormBonusPct: number,
	eventName: string,
	eventRemainingSec: number,
	dayRemainingSec: number,
	isNight: boolean,
	timestamp: number,
}

export type Deps = {
	players: any?,
	remotes: any?,
	seaMapBoardService: any?,
	playerDataService: any?,
	phenomenaClockService: any?,
	weatherConfig: any?,
	bossAccessoryRegistry: any?,
	herbRegistry: any?,
	islands: any?,
	collectionService: any?,
	workspace: any?,
	rng: (() -> number)?,
	nowFn: (() -> number)?,
}

-- Canonical timing & reward constants
ServerFlashpointService.FLASHPOINT_INTERVAL_SEC = 1500 -- 25 minutes
ServerFlashpointService.CONVOY_DURATION_SEC = 900 -- 15 minutes active lane transit
ServerFlashpointService.SIEGE_DURATION_SEC = 600 -- 10 minutes vault gate open
ServerFlashpointService.HUNTER_DURATION_SEC = 600 -- 10 minutes hunter ambush window
ServerFlashpointService.STOCK_WINDOW_SEC = 14400 -- 4 hours Spirit Herb stock rotation
ServerFlashpointService.HERB_CHEST_DROP_CHANCE = 0.175 -- 17.5% Spirit Herb chest roll
ServerFlashpointService.CONVOY_TAROT_REWARD = 650
ServerFlashpointService.CONVOY_SPIRIT_CORES = 3
ServerFlashpointService.SIEGE_REAGENT_ID = "SpiritCore"
ServerFlashpointService.SIEGE_REAGENT_COUNT = 4
ServerFlashpointService.SIEGE_PITY_INCREMENT = 1
ServerFlashpointService.HUNTER_TAROT_REWARD = 450
ServerFlashpointService.HUNTER_SPIRIT_CORES = 2
ServerFlashpointService.PULSE_INTERVAL_SEC = 5.0

local ROTATION_ORDER: { FlashpointKind } = { "convoy", "siege", "hunter" }

type TradeLaneDef = {
	name: string,
	fromId: string,
	toId: string,
	fallbackStartX: number,
	fallbackStartZ: number,
	fallbackEndX: number,
	fallbackEndZ: number,
}

local TRADE_LANES: { TradeLaneDef } = {
	{
		name = "North Docks - Compass Atoll Lane",
		fromId = "north_docks",
		toId = "compass_atoll",
		fallbackStartX = -7500,
		fallbackStartZ = 4000,
		fallbackEndX = 5600,
		fallbackEndZ = -5200,
	},
	{
		name = "Iron Foundry - Stone Turtle Lane",
		fromId = "iron_foundry",
		toId = "stone_turtle_isle",
		fallbackStartX = 3850,
		fallbackStartZ = 6050,
		fallbackEndX = 13900,
		fallbackEndZ = 1300,
	},
	{
		name = "Wrecked Galley - Storm Cathedral Lane",
		fromId = "wrecked_galley",
		toId = "storm_cathedral",
		fallbackStartX = -3400,
		fallbackStartZ = -6700,
		fallbackEndX = 11900,
		fallbackEndZ = -9000,
	},
}

local SIEGE_FORTS = {
	{ islandId = "iron_foundry", islandIndex = 3, label = "Iron Foundry Armory", x = 3850, z = 6050 },
	{ islandId = "ash_crater_isle", islandIndex = 13, label = "Ash Crater Armory", x = 2000, z = -14100 },
}

-- Runtime dependencies & state
local initialized = false
local depsPlayers: any = Players
local depsRemotes: any = nil
local depsMapBoard: any = nil
local depsPds: any = nil
local depsClock: any = nil
local depsWeather: any = nil
local depsBossAcc: any = nil
local depsHerbs: any = nil
local depsIslands: any = nil
local depsCollection: any = CollectionService
local depsWorkspace: any = Workspace
local rngFn: () -> number = function(): number return math.random() end
local nowFn: () -> number = function()
	local ok, t = pcall(function() return depsWorkspace:GetServerTimeNow() end)
	if ok and type(t) == "number" then return t end
	return os.time()
end

local rotationIndex = 0
local siegeFortIndex = 0
local laneIndex = 0
local flashpointSeq = 0
local activeFlashpoint: ActiveFlashpoint? = nil
local timeUntilNextFlashpoint = ServerFlashpointService.FLASHPOINT_INTERVAL_SEC
local pulseAccum = 0
local lastHistory: { { id: string, kind: FlashpointKind, completedAt: number, rewardsIssued: number } } = {}

local function safeRequireChild(parent: Instance?, childName: string): any
	if not parent then return nil end
	local mod = parent:FindFirstChild(childName)
	if not mod then return nil end
	local ok, loaded = pcall(require, mod)
	if ok then return loaded end
	return nil
end

local function resolveDefaultDeps()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local serverFolder = if script and script.Parent then script.Parent else nil
	if not depsRemotes then depsRemotes = safeRequireChild(shared, "Remotes") end
	if not depsWeather then depsWeather = safeRequireChild(shared, "SeaWeatherConfig") end
	if not depsBossAcc then depsBossAcc = safeRequireChild(shared, "BossAccessoryRegistry") end
	if not depsIslands then depsIslands = safeRequireChild(shared, "Islands") end
	if not depsHerbs and shared then
		local herbsFolder = shared:FindFirstChild("Herbs")
		depsHerbs = safeRequireChild(herbsFolder, "SpiritHerbRegistry")
	end
	if not depsMapBoard then depsMapBoard = safeRequireChild(serverFolder, "SeaMapBoardService") end
	if not depsPds then depsPds = safeRequireChild(serverFolder, "PlayerDataService") end
	if not depsClock then depsClock = safeRequireChild(serverFolder, "PhenomenaClockService") end
end

local function getAllPlayers(): { any }
	if depsPlayers and type(depsPlayers.GetPlayers) == "function" then
		local ok, list = pcall(function() return depsPlayers:GetPlayers() end)
		if ok and type(list) == "table" then return list end
	end
	return {}
end

local function findPlayerByUserId(userId: number): any
	for _, p in ipairs(getAllPlayers()) do
		if p and p.UserId == userId then return p end
	end
	return nil
end

local function getIslandCoords(islandId: string, fallbackX: number, fallbackZ: number): (number, number)
	if depsIslands and type(depsIslands.getById) == "function" then
		local ok, isl = pcall(depsIslands.getById, islandId)
		if ok and isl and isl.center then return isl.center.X, isl.center.Z end
	end
	return fallbackX, fallbackZ
end

type MockGateLike = {
	GetAttribute: (MockGateLike, string) -> unknown,
	SetAttribute: (MockGateLike, string, unknown) -> (),
	IsA: (MockGateLike, string) -> boolean,
	Name: string,
	CanCollide: boolean?,
	Transparency: number?,
}

local function setSiegeGateOpen(islandId: string, isOpen: boolean, remainingSec: number)
	if not depsCollection or type(depsCollection.GetTagged) ~= "function" then return end
	local ok, tagged = pcall(function() return depsCollection:GetTagged("FortressSiegeGate") end)
	if not ok or type(tagged) ~= "table" then return end
	local stateStr = if isOpen then "Open" else "Sealed"
	local clampedSec = math.max(0, math.floor(remainingSec))
	for _, rawInst in ipairs(tagged) do
		if typeof(rawInst) == "Instance" then
			local inst: Instance = rawInst
			if inst:GetAttribute("IslandId") == islandId then
				pcall(function()
					inst:SetAttribute("GateState", stateStr)
					inst:SetAttribute("SiegeRemainingSec", clampedSec)
					if inst:IsA("BasePart") and inst.Name == "VaultDoorSlab" then
						inst.CanCollide = not isOpen
						inst.Transparency = if isOpen then 0.65 else 0
					end
				end)
			end
		elseif type(rawInst) == "table" then
			local gate = rawInst :: MockGateLike
			if type(gate.GetAttribute) == "function" and gate:GetAttribute("IslandId") == islandId then
				pcall(function()
					gate:SetAttribute("GateState", stateStr)
					gate:SetAttribute("SiegeRemainingSec", clampedSec)
					if type(gate.IsA) == "function" and gate:IsA("BasePart") and gate.Name == "VaultDoorSlab" then
						gate.CanCollide = not isOpen
						gate.Transparency = if isOpen then 0.65 else 0
					end
				end)
			end
		end
	end
end

local function notifyAll(text: string, color: Color3)
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	local safeCol = Color3.fromRGB(math.min(217, math.floor(color.R * 255 + 0.5)), math.min(217, math.floor(color.G * 255 + 0.5)), math.min(217, math.floor(color.B * 255 + 0.5)))
	pcall(function()
		depsRemotes.getEvent("ServerTicker"):FireAllClients({
			kind = "Flashpoint",
			text = string.sub(text, 1, 180),
			color = safeCol,
		})
	end)
end

local function notifyPlayer(player: any, text: string, color: Color3)
	if depsPds and type(depsPds.notify) == "function" then
		pcall(depsPds.notify, player, text, color)
		return
	end
	if depsRemotes and type(depsRemotes.getEvent) == "function" then pcall(function()
		depsRemotes.getEvent("ToastMessage"):FireClient(player, {
			text = text,
			color = color,
		})
	end) end
end

local function pickHighestAuraTarget(): (number?, string?, number, number)
	local bestUserId: number? = nil
	local bestName: string? = nil
	local bestAura = -1
	local bestX = 1600
	local bestZ = -2200

	for _, player in ipairs(getAllPlayers()) do
		local aura = 0
		if depsPds and type(depsPds.getSession) == "function" then
			local ok, sess = pcall(depsPds.getSession, player)
			if ok and sess and sess.profile then aura = tonumber(sess.profile.aura) or 0 end
		end
		local px: number = bestX
		local pz: number = bestZ
		local char = player.Character
		if typeof(char) == "Instance" then
			local charInst: Instance = char
			local hrp = charInst:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				px = hrp.Position.X
				pz = hrp.Position.Z
			end
		elseif type(char) == "table" then
			local charTbl = char :: { FindFirstChild: ((any, string) -> any)? }
			if type(charTbl.FindFirstChild) == "function" then
				local hrp = charTbl.FindFirstChild(char, "HumanoidRootPart")
				if hrp and hrp.Position and type(hrp.Position.X) == "number" and type(hrp.Position.Z) == "number" then
					px = hrp.Position.X
					pz = hrp.Position.Z
				end
			end
		end
		if aura > bestAura then
			bestAura = aura
			bestUserId = player.UserId
			bestName = player.DisplayName or player.Name
			bestX = px + 260
			bestZ = pz + 180
		end
	end

	return bestUserId, bestName, bestX, bestZ
end

local function sampleActiveWeather(): (string, string, number)
	local now = nowFn()
	if depsWeather and type(depsWeather.sampleWeatherAt) == "function" then
		local probePos = Vector3.new(2200, 0, -2400)
		if activeFlashpoint then probePos = Vector3.new(activeFlashpoint.x, 0, activeFlashpoint.z) end
		local ok, sample = pcall(depsWeather.sampleWeatherAt, probePos, now)
		if ok and sample and sample.cell then
			local cellId = tostring(sample.cell.id or "Calm")
			local disp = tostring(sample.cell.displayName or "Calm Seas")
			local bonusPct = math.floor((tonumber(sample.cell.stormLootBonus) or 0) * 100 + 0.5)
			return cellId, disp, bonusPct
		end
	end
	return "Calm", "Calm Seas", 0
end

local function getClockInfo(): (string, number, number, boolean)
	local now = nowFn()
	local dayLength = 2400
	local secInDay = now % dayLength
	local dayRemaining = math.max(0, math.floor(dayLength - secInDay))
	local isNight = secInDay >= (dayLength * 0.5)
	if depsClock and type(depsClock.getSnapshot) == "function" then
		local ok, snap = pcall(depsClock.getSnapshot)
		if ok and type(snap) == "table" then
			local evName = if typeof(snap.activePhenomenonName) == "string" and snap.activePhenomenonName ~= "" then snap.activePhenomenonName else "Quiet Tide"
			local evRem = math.max(0, math.floor(tonumber(snap.secondsRemainingInDay) or dayRemaining))
			return evName, evRem, evRem, snap.isNight == true
		end
	end
	return "Quiet Tide", dayRemaining, dayRemaining, isNight
end

local function pushMapBoardMarker()
	if not depsMapBoard or type(depsMapBoard.setFlashpoint) ~= "function" then return end
	local fp = activeFlashpoint
	if not fp or fp.completed then
		pcall(depsMapBoard.setFlashpoint, nil)
		return
	end
	pcall(depsMapBoard.setFlashpoint, {
		id = fp.id,
		name = fp.name,
		kind = fp.kind,
		x = fp.x,
		z = fp.z,
		remainingSec = math.max(0, math.floor(fp.remainingSec)),
		islandId = fp.islandId,
	})
end

function ServerFlashpointService.getRotationOrder(): { FlashpointKind } return table.clone(ROTATION_ORDER) end

function ServerFlashpointService.getSnapshot(): FlashpointSnapshot
	local now = nowFn()
	local stockWindow = ServerFlashpointService.STOCK_WINDOW_SEC
	local stockRem = math.max(0, math.floor(stockWindow - (now % stockWindow)))
	local weatherCell, weatherDisp, weatherBonus = sampleActiveWeather()
	local eventName, eventRem, dayRem, isNight = getClockInfo()

	local fpOut = nil
	local fp = activeFlashpoint
	if fp and not fp.completed then
		local alive = 0
		local crippled = 0
		if fp.vessels then
			for _, v in ipairs(fp.vessels) do
				if not v.defeated then
					alive += 1
				end
				if v.crippled then
					crippled += 1
				end
			end
		end
		fpOut = {
			id = fp.id,
			kind = fp.kind,
			name = fp.name,
			summary = fp.summary,
			islandId = fp.islandId,
			islandIndex = fp.islandIndex,
			x = math.floor(fp.x + 0.5),
			z = math.floor(fp.z + 0.5),
			remainingSec = math.max(0, math.floor(fp.remainingSec)),
			durationSec = fp.durationSec,
			wave = fp.wave,
			maxWaves = fp.maxWaves,
			vesselsAlive = alive,
			vesselsCrippled = crippled,
			targetPlayerName = fp.targetPlayerName,
			hostileArchetype = fp.hostileArchetype,
		}
	end

	return {
		kind = "WorldPulse",
		active = fpOut ~= nil,
		flashpoint = fpOut,
		nextFlashpointSec = math.max(0, math.floor(timeUntilNextFlashpoint)),
		herbStockRemainingSec = stockRem,
		weatherCell = weatherCell,
		weatherDisplayName = weatherDisp,
		weatherStormBonusPct = weatherBonus,
		eventName = eventName,
		eventRemainingSec = eventRem,
		dayRemainingSec = dayRem,
		isNight = isNight,
		timestamp = math.floor(now),
	}
end

local function broadcastWorldPulse()
	if not depsRemotes or type(depsRemotes.getEvent) ~= "function" then return end
	local snap = ServerFlashpointService.getSnapshot()
	pcall(function() depsRemotes.getEvent("WorldPulseSync"):FireAllClients(snap) end)
end

local function grantReagentSafe(player: any, profile: any, reagentId: string, count: number)
	if count <= 0 then return end
	if depsPds and type(depsPds.addReagent) == "function" then
		local ok = pcall(depsPds.addReagent, player, reagentId, count)
		if ok then return end
	end
	if typeof(profile.alchemyReagents) ~= "table" then profile.alchemyReagents = {} end
	profile.alchemyReagents[reagentId] = (profile.alchemyReagents[reagentId] or 0) + count
end

local function grantBossPityProgress(profile: any, islandIndex: number, increment: number): string?
	if typeof(profile.bossAccessoryPity) ~= "table" then profile.bossAccessoryPity = {} end
	local accId: string? = nil
	if depsBossAcc and type(depsBossAcc.getForFirstSeaIsland) == "function" then
		local ok, list = pcall(depsBossAcc.getForFirstSeaIsland, islandIndex)
		if ok and type(list) == "table" and list[1] and typeof(list[1].id) == "string" then accId = list[1].id end
	elseif depsBossAcc and type(depsBossAcc.BY_FIRST_SEA_ISLAND) == "table" then
		local bucket = depsBossAcc.BY_FIRST_SEA_ISLAND[islandIndex]
		if type(bucket) == "table" and bucket[1] and typeof(bucket[1].id) == "string" then accId = bucket[1].id end
	end
	if not accId then accId = string.format("fortress_siege_island_%d", islandIndex) end
	profile.bossAccessoryPity[accId] = (profile.bossAccessoryPity[accId] or 0) + increment
	return accId
end

local function rollHerbChest(profile: any): string?
	if rngFn() > ServerFlashpointService.HERB_CHEST_DROP_CHANCE then return nil end
	local herbId = "tide_blade"
	if depsHerbs and type(depsHerbs.rollGacha) == "function" then
		local ok, herbDef = pcall(depsHerbs.rollGacha)
		if ok and herbDef and typeof(herbDef.id) == "string" then herbId = herbDef.id end
	end
	if typeof(profile.herbStorageBag) ~= "table" then profile.herbStorageBag = {} end
	profile.herbStorageBag[herbId] = (profile.herbStorageBag[herbId] or 0) + 1
	return herbId
end

type ContribEntry = { userId: number, dmg: number }

local function sortContributors(contribMap: { [number]: number }): { ContribEntry }
	local out: { ContribEntry } = {}
	for uid, dmg in pairs(contribMap) do
		if dmg > 0 then table.insert(out, { userId = uid, dmg = dmg }) end
	end
	table.sort(out, function(a: ContribEntry, b: ContribEntry): boolean
		if a.dmg ~= b.dmg then return a.dmg > b.dmg end
		return a.userId < b.userId
	end)
	return out
end

function ServerFlashpointService.triggerFlashpoint(forcedKind: FlashpointKind?): ActiveFlashpoint
	-- Close any previous siege gate cleanly
	if activeFlashpoint and activeFlashpoint.kind == "siege" and activeFlashpoint.islandId then setSiegeGateOpen(activeFlashpoint.islandId, false, 0) end

	local kind: FlashpointKind
	if forcedKind == "convoy" or forcedKind == "siege" or forcedKind == "hunter" then
		kind = forcedKind
	else
		rotationIndex = (rotationIndex % #ROTATION_ORDER) + 1
		kind = ROTATION_ORDER[rotationIndex]
	end

	flashpointSeq += 1
	local now = nowFn()
	local fpId = string.format("fp_%s_%d", kind, flashpointSeq)
	local fpName = ""
	local fpSummary = ""
	local fpIslandId: string? = nil
	local fpIslandIndex: number? = nil
	local fpTargetUserId: number? = nil
	local fpTargetPlayerName: string? = nil
	local fpX = 0
	local fpZ = 0
	local fpEndX = 0
	local fpEndZ = 0
	local fpDuration = ServerFlashpointService.CONVOY_DURATION_SEC
	local fpHostileCount = 6
	local fpMaxWaves = 1
	local fpVessels: { ConvoyVesselState }? = nil

	if kind == "convoy" then
		laneIndex = (laneIndex % #TRADE_LANES) + 1
		local lane = TRADE_LANES[laneIndex]
		local sx, sz = getIslandCoords(lane.fromId, lane.fallbackStartX, lane.fallbackStartZ)
		local ex, ez = getIslandCoords(lane.toId, lane.fallbackEndX, lane.fallbackEndZ)
		fpVessels = {
			{
				shipIndex = 1,
				name = "Vanguard Escort Brig",
				role = "HumanoidEscort",
				hp = 1800,
				maxHp = 1800,
				sailHp = 450,
				maxSailHp = 450,
				crippled = false,
				boarded = false,
				defeated = false,
				x = sx - 120,
				z = sz + 60,
			},
			{
				shipIndex = 2,
				name = "Grand-Admiral Flagship",
				role = "HumanoidFlagship",
				hp = 3600,
				maxHp = 3600,
				sailHp = 750,
				maxSailHp = 750,
				crippled = false,
				boarded = false,
				defeated = false,
				x = sx,
				z = sz,
			},
			{
				shipIndex = 3,
				name = "Rearguard Treasury Sloop",
				role = "HumanoidEscort",
				hp = 1800,
				maxHp = 1800,
				sailHp = 450,
				maxSailHp = 450,
				crippled = false,
				boarded = false,
				defeated = false,
				x = sx + 120,
				z = sz - 60,
			},
		}
		fpName = "Grand-Admiral 3-Ship Convoy"
		fpSummary = "Cripple sails with Chain-Shot & board the Humanoid Flagship for Tarots, Spirit Cores & 17.5% Herb Chest."
		fpIslandId = lane.fromId
		fpX = sx
		fpZ = sz
		fpEndX = ex
		fpEndZ = ez
		fpDuration = ServerFlashpointService.CONVOY_DURATION_SEC
		fpHostileCount = 12
		fpMaxWaves = 1
		notifyAll(string.format("FLASHPOINT: Grand-Admiral 3-Ship Convoy entered %s! (Chain-Shot sails!)", lane.name), Color3.fromRGB(214, 178, 72))
	elseif kind == "siege" then
		siegeFortIndex = (siegeFortIndex % #SIEGE_FORTS) + 1
		local fort = SIEGE_FORTS[siegeFortIndex]
		local fx, fz = getIslandCoords(fort.islandId, fort.x, fort.z)
		fpName = "Fortress Armory Siege"
		fpSummary = string.format("%s vault gate open 10m! Defeat Humanoid Wardens & Armored Chief for Boss Pity.", fort.label)
		fpIslandId = fort.islandId
		fpIslandIndex = fort.islandIndex
		fpX = fx
		fpZ = fz
		fpEndX = fx
		fpEndZ = fz
		fpDuration = ServerFlashpointService.SIEGE_DURATION_SEC
		fpHostileCount = 9
		fpMaxWaves = 3
		setSiegeGateOpen(fort.islandId, true, ServerFlashpointService.SIEGE_DURATION_SEC)
		notifyAll(string.format("FLASHPOINT: FortressSiegeGate opened at %s for 10m! (Humanoid Wardens)", fort.label), Color3.fromRGB(204, 118, 68))
	else
		local tgtUid, tgtName, hx, hz = pickHighestAuraTarget()
		local label = if tgtName then string.format("Syndicate Hunters (%s)", tgtName) else "Syndicate Hunter Skiffs"
		fpName = label
		fpSummary = "Elite Humanoid Syndicate Hunter skiffs ambushing high-Aura sailors on open water."
		fpTargetUserId = tgtUid
		fpTargetPlayerName = tgtName
		fpX = hx
		fpZ = hz
		fpEndX = hx + 420
		fpEndZ = hz - 320
		fpDuration = ServerFlashpointService.HUNTER_DURATION_SEC
		fpHostileCount = 6
		fpMaxWaves = 2
		notifyAll(string.format("FLASHPOINT: %s sighted on open water! Intercept for Tarots & Spirit Cores.", label), Color3.fromRGB(186, 86, 94))
	end

	local fp: ActiveFlashpoint = {
		id = fpId,
		kind = kind,
		name = fpName,
		summary = fpSummary,
		islandId = fpIslandId,
		islandIndex = fpIslandIndex,
		targetUserId = fpTargetUserId,
		targetPlayerName = fpTargetPlayerName,
		x = fpX,
		z = fpZ,
		startX = fpX,
		startZ = fpZ,
		endX = fpEndX,
		endZ = fpEndZ,
		startedAt = now,
		durationSec = fpDuration,
		remainingSec = fpDuration,
		completed = false,
		hostileArchetype = "Humanoid",
		hostileCount = fpHostileCount,
		wave = 1,
		maxWaves = fpMaxWaves,
		bossDefeated = false,
		vessels = fpVessels,
		contributions = {},
	}

	activeFlashpoint = fp
	timeUntilNextFlashpoint = ServerFlashpointService.FLASHPOINT_INTERVAL_SEC
	pushMapBoardMarker()
	broadcastWorldPulse()
	return fp
end

function ServerFlashpointService.applyChainShotDamage(shipIndex: number, sailDamage: number): (boolean, string)
	local fp = activeFlashpoint
	if not fp or fp.completed or fp.kind ~= "convoy" or not fp.vessels then return false, "No active convoy flashpoint." end
	if type(sailDamage) ~= "number" or sailDamage <= 0 or sailDamage ~= sailDamage then return false, "Invalid Chain-Shot damage." end
	local vessel = fp.vessels[shipIndex]
	if not vessel or vessel.defeated then return false, "Vessel not found." end
	vessel.sailHp = math.max(0, vessel.sailHp - sailDamage)
	if vessel.sailHp <= 0 and not vessel.crippled then
		vessel.crippled = true
		notifyAll(string.format("%s sails crippled by Chain-Shot! Ready to board!", vessel.name), Color3.fromRGB(214, 192, 98))
		return true, "Sails crippled!"
	end
	return true, "Sail damaged."
end

function ServerFlashpointService.recordContribution(userId: number, dmg: number)
	local fp = activeFlashpoint
	if not fp or fp.completed then return end
	if type(userId) ~= "number" or type(dmg) ~= "number" or dmg <= 0 or dmg ~= dmg or dmg == math.huge then return end
	fp.contributions[userId] = (fp.contributions[userId] or 0) + dmg
end

function ServerFlashpointService.completeFlashpoint(): {
	awardedUsers: { number },
	herbDrops: { [number]: string },
	kind: FlashpointKind?,
}
	local fp = activeFlashpoint
	if not fp or fp.completed then return { awardedUsers = {}, herbDrops = {}, kind = nil } end
	fp.completed = true
	fp.remainingSec = 0

	if fp.kind == "siege" and fp.islandId then setSiegeGateOpen(fp.islandId, false, 0) end

	local ranked = sortContributors(fp.contributions)
	local awardedUsers: { number } = {}
	local herbDrops: { [number]: string } = {}
	local maxAwarded = if fp.kind == "siege" then 5 else 8

	for rank, entry in ipairs(ranked) do
		if rank > maxAwarded then break end
		local player = findPlayerByUserId(entry.userId)
		local sess: any = nil
		if player and depsPds and type(depsPds.getSession) == "function" then
			local ok, s = pcall(depsPds.getSession, player)
			if ok then sess = s end
		end
		if sess and sess.profile then
			local p = sess.profile
			if fp.kind == "convoy" then
				p.tarots = (p.tarots or 0) + ServerFlashpointService.CONVOY_TAROT_REWARD
				grantReagentSafe(player, p, "SpiritCore", ServerFlashpointService.CONVOY_SPIRIT_CORES)
				local droppedHerb = rollHerbChest(p)
				if droppedHerb then
					herbDrops[entry.userId] = droppedHerb
					notifyPlayer(
						player,
						string.format("Convoy Chest! +%d Tarots, +%d Spirit Cores & [%s] Spirit Herb!", ServerFlashpointService.CONVOY_TAROT_REWARD, ServerFlashpointService.CONVOY_SPIRIT_CORES, droppedHerb),
						Color3.fromRGB(214, 178, 72)
					)
				else
					notifyPlayer(player, string.format("Convoy Cleared! +%d Tarots & +%d Spirit Cores.", ServerFlashpointService.CONVOY_TAROT_REWARD, ServerFlashpointService.CONVOY_SPIRIT_CORES), Color3.fromRGB(214, 192, 98))
				end
			elseif fp.kind == "siege" then
				grantReagentSafe(player, p, ServerFlashpointService.SIEGE_REAGENT_ID, ServerFlashpointService.SIEGE_REAGENT_COUNT)
				local pityAcc = grantBossPityProgress(p, fp.islandIndex or 3, ServerFlashpointService.SIEGE_PITY_INCREMENT)
				notifyPlayer(player, string.format("Fortress Siege Victory (#%d)! +%d Spirit Cores & +1 Boss Accessory Pity (%s).", rank, ServerFlashpointService.SIEGE_REAGENT_COUNT, tostring(pityAcc)), Color3.fromRGB(204, 136, 78))
			else
				p.tarots = (p.tarots or 0) + ServerFlashpointService.HUNTER_TAROT_REWARD
				grantReagentSafe(player, p, "SpiritCore", ServerFlashpointService.HUNTER_SPIRIT_CORES)
				notifyPlayer(player, string.format("Syndicate Skiff Repelled! +%d Tarots & +%d Spirit Cores.", ServerFlashpointService.HUNTER_TAROT_REWARD, ServerFlashpointService.HUNTER_SPIRIT_CORES), Color3.fromRGB(192, 118, 124))
			end
			sess.dirty = true
			if depsPds and type(depsPds.syncClient) == "function" then pcall(depsPds.syncClient, player) end
			table.insert(awardedUsers, entry.userId)
		end
	end

	table.insert(lastHistory, {
		id = fp.id,
		kind = fp.kind,
		completedAt = math.floor(nowFn()),
		rewardsIssued = #awardedUsers,
	})
	while #lastHistory > 20 do
		table.remove(lastHistory, 1)
	end

	local finishedKind = fp.kind
	notifyAll(string.format("FLASHPOINT COMPLETE: %s (%d sailors rewarded).", fp.name, #awardedUsers), Color3.fromRGB(132, 198, 152))
	activeFlashpoint = nil
	pushMapBoardMarker()
	broadcastWorldPulse()

	return {
		awardedUsers = awardedUsers,
		herbDrops = herbDrops,
		kind = finishedKind,
	}
end

function ServerFlashpointService.tick(dt: number)
	if type(dt) ~= "number" or dt <= 0 or dt ~= dt or dt == math.huge then return end
	local safeDt = math.min(dt, 1800)

	local fp = activeFlashpoint
	if fp and not fp.completed then
		fp.remainingSec = math.max(0, fp.remainingSec - safeDt)
		local progress = math.clamp(1 - (fp.remainingSec / math.max(1, fp.durationSec)), 0, 1)

		if fp.kind == "convoy" and fp.vessels then
			local allCrippled = true
			for _, v in ipairs(fp.vessels) do
				if not v.crippled and not v.defeated then
					allCrippled = false
					break
				end
			end
			if not allCrippled then
				fp.x = fp.startX + (fp.endX - fp.startX) * progress
				fp.z = fp.startZ + (fp.endZ - fp.startZ) * progress
				for idx, v in ipairs(fp.vessels) do
					local offset = (idx - 2) * 120
					v.x = fp.x + offset
					v.z = fp.z - offset * 0.5
				end
			end
		elseif fp.kind == "siege" and fp.islandId then
			local nextWave = math.min(fp.maxWaves, math.floor(progress * fp.maxWaves) + 1)
			fp.wave = nextWave
			setSiegeGateOpen(fp.islandId, true, fp.remainingSec)
		elseif fp.kind == "hunter" then
			fp.x = fp.startX + (fp.endX - fp.startX) * progress
			fp.z = fp.startZ + (fp.endZ - fp.startZ) * progress
		end

		if fp.remainingSec <= 0 then
			if fp.kind == "siege" and fp.islandId then setSiegeGateOpen(fp.islandId, false, 0) end
			activeFlashpoint = nil
			pushMapBoardMarker()
			broadcastWorldPulse()
		end
	else
		timeUntilNextFlashpoint -= safeDt
		if timeUntilNextFlashpoint <= 0 then ServerFlashpointService.triggerFlashpoint(nil) end
	end

	pulseAccum += safeDt
	if pulseAccum >= ServerFlashpointService.PULSE_INTERVAL_SEC then
		pulseAccum = 0
		pushMapBoardMarker()
		broadcastWorldPulse()
	end
end

function ServerFlashpointService.getHistory() return table.clone(lastHistory) end

function ServerFlashpointService.clearPlayer(userId: number)
	if activeFlashpoint and activeFlashpoint.contributions then activeFlashpoint.contributions[userId] = nil end
	if activeFlashpoint and activeFlashpoint.targetUserId == userId then activeFlashpoint.targetUserId = nil end
end

function ServerFlashpointService.init(deps: Deps?)
	if deps then
		if deps.players then depsPlayers = deps.players end
		if deps.remotes then depsRemotes = deps.remotes end
		if deps.seaMapBoardService then depsMapBoard = deps.seaMapBoardService end
		if deps.playerDataService then depsPds = deps.playerDataService end
		if deps.phenomenaClockService then depsClock = deps.phenomenaClockService end
		if deps.weatherConfig then depsWeather = deps.weatherConfig end
		if deps.bossAccessoryRegistry then depsBossAcc = deps.bossAccessoryRegistry end
		if deps.herbRegistry then depsHerbs = deps.herbRegistry end
		if deps.islands then depsIslands = deps.islands end
		if deps.collectionService then depsCollection = deps.collectionService end
		if deps.workspace then depsWorkspace = deps.workspace end
		if deps.rng then rngFn = deps.rng end
		if deps.nowFn then nowFn = deps.nowFn end
	else
		resolveDefaultDeps()
	end

	if initialized then return end
	initialized = true
	timeUntilNextFlashpoint = ServerFlashpointService.FLASHPOINT_INTERVAL_SEC
	pulseAccum = 0
	broadcastWorldPulse()
end

return ServerFlashpointService
