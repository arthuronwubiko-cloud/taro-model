--!strict
-- Naval Cargo Runs, Compass Riddle Treasure Scrolls, Wreckage Buoy Salvage & Ship Mod Service
-- Hooks cleanly into QuestService (awardRiddleScroll), SeaDangerService (registerWreckageCollectCallback),
-- BoatService (applyShipMod), and Remotes.GenreAction dispatcher.
-- All mutations guarded by RemoteSanitizer.withPlayerTxLock; matte PBR RGB <= 217; 0 Neon.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IslandCoordinateAtlas = require(Shared:WaitForChild("IslandCoordinateAtlas"))
local NavalCargoAndModsConfig = require(Shared:WaitForChild("NavalCargoAndModsConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

export type ActiveCargoState = {
	cargoId: string,
	crateId: string,
	originIslandId: string,
	originIndex: number,
	buyPriceVerits: number,
	hp: number,
	maxHp: number,
	boughtAt: number,
	delivered: boolean,
	crateModel: Model?,
	boatModel: Model?,
	totalSamples: number,
	onShipSamples: number,
	lastSampleAt: number,
}
export type RiddleSourceInfo = { questId: string?, islandId: string?, seaId: number? }
export type ServiceDeps = {
	PlayerDataService: any?,
	BoatService: any?,
	SeaDangerService: any?,
	TelemetryService: any?,
	rng: (() -> number)?,
}

local MAX_CLAIMED_BUOYS = 256
local BREADCRUMB_INTERVAL_SEC = 2.0 -- 0.5 Hz sampling
local BREADCRUMB_MIN_ONSHIP_RATIO = 0.80
local SCHEMATIC_ITEM_PREFIX = "schematic_"
local PHIAL_REAGENT_ID = "sea1_spirit_phial"
local TOAST_GOLD = Color3.fromRGB(214, 182, 92)
local TOAST_VERDIGRIS = Color3.fromRGB(98, 186, 168)
local TOAST_WARN = Color3.fromRGB(212, 118, 92)

local NavalCargoAndScrollService = {}
local injectedDeps: ServiceDeps = {}
local activeCargoByUser: { [number]: ActiveCargoState } = {}
local claimedBuoySet: { [string]: boolean } = {}
local claimedBuoyRing: { string } = {}
local cargoSeq = 0
local initialized = false

local function getService(name: string): any?
	local injected = (injectedDeps :: any)[name]
	if injected ~= nil then return injected end
	local mod = script.Parent and script.Parent:FindFirstChild(name)
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	return if ok then svc else nil
end

local function nextRand(): number
	local fn = injectedDeps.rng
	if type(fn) == "function" then
		local v = fn()
		if RemoteSanitizer.isFiniteNumber(v) then return math.clamp(v, 0, 0.999999) end
	end
	return math.random()
end

local function randInt(minVal: number, maxVal: number): number
	if maxVal <= minVal then return math.floor(minVal) end
	return math.floor(minVal + nextRand() * (maxVal - minVal + 1))
end

local function notifyPlayer(pds: any, player: Player, text: string, color: Color3?)
	if pds and type(pds.notify) == "function" then pcall(pds.notify, player, text, color or TOAST_GOLD) end
end
local function syncPlayer(pds: any, player: Player)
	if pds and type(pds.syncClient) == "function" then pcall(pds.syncClient, player) end
end
local function logEconomy(player: Player, flow: "Source" | "Sink", currency: "Verits" | "Tarots", amount: number, endingBalance: number, txType: string, sku: string)
	local tel = getService("TelemetryService")
	if tel and type(tel.logEconomy) == "function" and amount > 0 then pcall(tel.logEconomy, player, flow, currency, amount, endingBalance, txType, sku) end
end
local function addPhials(pds: any, player: Player, profile: any, count: number)
	if count <= 0 then return end
	if pds and type(pds.addReagent) == "function" then
		pcall(pds.addReagent, player, PHIAL_REAGENT_ID, count)
	else
		profile.alchemyReagents = profile.alchemyReagents or {}
		profile.alchemyReagents[PHIAL_REAGENT_ID] = (profile.alchemyReagents[PHIAL_REAGENT_ID] or 0) + count
	end
end
local function addSpecial(pds: any, player: Player, profile: any, itemId: string, count: number)
	if count <= 0 then return end
	if pds and type(pds.addSpecialItem) == "function" then
		pcall(pds.addSpecialItem, player, itemId, count)
	else
		profile.specialItems = profile.specialItems or {}
		profile.specialItems[itemId] = (profile.specialItems[itemId] or 0) + count
	end
end
local function getSchematicKey(modId: string): string return SCHEMATIC_ITEM_PREFIX .. modId end

function NavalCargoAndScrollService.hasUnlockedSchematic(profile: any, modId: string): boolean
	if type(profile) ~= "table" or type(profile.specialItems) ~= "table" then return false end
	local count = tonumber(profile.specialItems[getSchematicKey(modId)]) or 0
	return count >= 1
end

local function getPlayerSession(player: Player): (any?, any?)
	local pds = getService("PlayerDataService")
	local getSessionFn = if type(pds) == "table" then (pds :: { getSession: ((Player) -> any)? }).getSession else nil
	if type(getSessionFn) ~= "function" then return nil, nil end
	local session = getSessionFn(player)
	if not session or type(session.profile) ~= "table" then return pds, nil end
	return pds, session
end

local function ensureProfileDefaults(profile: any)
	if type(profile.shipMods) ~= "table" then profile.shipMods = {} end
	if type(profile.specialItems) ~= "table" then profile.specialItems = {} end
	if type(profile.cargoRunsCompleted) ~= "number" or not RemoteSanitizer.isFiniteNumber(profile.cargoRunsCompleted) then profile.cargoRunsCompleted = 0 end
	if type(profile.verits) ~= "number" or not RemoteSanitizer.isFiniteNumber(profile.verits) then profile.verits = 0 end
	if type(profile.tarots) ~= "number" or not RemoteSanitizer.isFiniteNumber(profile.tarots) then profile.tarots = 0 end
end

local function markBuoyClaimed(buoyKey: string)
	if claimedBuoySet[buoyKey] then return end
	claimedBuoySet[buoyKey] = true
	table.insert(claimedBuoyRing, buoyKey)
	if #claimedBuoyRing > MAX_CLAIMED_BUOYS then
		local oldest = table.remove(claimedBuoyRing, 1)
		if oldest then claimedBuoySet[oldest] = nil end
	end
end

local function destroyCrateModel(model: Model?)
	if not model then return end
	pcall(function()
		if model.Parent ~= nil then model:Destroy() end
	end)
end

local function attachCrateVisual(boatModel: Model?, crateDef: NavalCargoAndModsConfig.CargoCrateDef, cargoId: string): Model?
	if not boatModel then return nil end
	local ok, result = pcall(function(): Model?
		local hull = boatModel.PrimaryPart
		if not hull then return nil end
		local crateModel = Instance.new("Model")
		crateModel.Name = "HarborCargoCrate_" .. crateDef.id
		crateModel:SetAttribute("CargoId", cargoId)
		crateModel:SetAttribute("CrateId", crateDef.id)

		local baseColor = PbrPalette.clampAlbedo(Color3.fromRGB(crateDef.colorRgb.r, crateDef.colorRgb.g, crateDef.colorRgb.b), false)
		local trimColor = PbrPalette.clampAlbedo(Color3.fromRGB(crateDef.trimRgb.r, crateDef.trimRgb.g, crateDef.trimRgb.b), false)

		local deckOffset = CFrame.new(0, hull.Size.Y * 0.5 + 1.15, hull.Size.Z * 0.16)
		local body = Instance.new("Part")
		body.Name = "CrateBody"
		body.Size = Vector3.new(2.6, 2.2, 2.6)
		body.CFrame = hull.CFrame * deckOffset
		body.Material = Enum.Material.WoodPlanks
		body.Color = baseColor
		body.Anchored = false
		body.CanCollide = false
		body.Massless = true
		body.CastShadow = false
		PbrPalette.applySurface(body, "TarosAgedTimber", baseColor)
		body.Parent = crateModel
		crateModel.PrimaryPart = body

		local strap = Instance.new("Part")
		strap.Name = "CrateBrassStrap"
		strap.Size = Vector3.new(2.74, 0.34, 2.74)
		strap.CFrame = body.CFrame * CFrame.new(0, 0.35, 0)
		strap.Material = Enum.Material.Metal
		strap.Color = trimColor
		strap.Anchored = false
		strap.CanCollide = false
		strap.Massless = true
		strap.CastShadow = false
		PbrPalette.applySurface(strap, "TarosBrushedBrass", trimColor)
		strap.Parent = crateModel

		local weldBody = Instance.new("WeldConstraint")
		weldBody.Part0 = hull
		weldBody.Part1 = body
		weldBody.Parent = body

		local weldStrap = Instance.new("WeldConstraint")
		weldStrap.Part0 = body
		weldStrap.Part1 = strap
		weldStrap.Parent = strap

		crateModel.Parent = boatModel
		pcall(function() CollectionService:AddTag(crateModel, "HarborCargoCrate") end)
		return crateModel
	end)
	return if ok then result else nil
end

local function findPlayerBoat(player: Player): Model?
	local ok, found = pcall(function(): Model?
		local char = player.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			if seat then
				local mdl = seat:FindFirstAncestorOfClass("Model")
				if mdl then return mdl end
			end
		end
		local boatsFolder = Workspace:FindFirstChild("SpawnedBoats")
		if boatsFolder then
			for _, child in ipairs(boatsFolder:GetChildren()) do
				if child:IsA("Model") and child:GetAttribute("OwnerUserId") == player.UserId then return child end
			end
		end
		return nil
	end)
	return if ok then found else nil
end

local function rollLockedSchematic(profile: any, preferredModId: string?): string?
	local locked: { string } = {}
	if preferredModId and NavalCargoAndModsConfig.SHIP_MODS[preferredModId] then
		if not NavalCargoAndScrollService.hasUnlockedSchematic(profile, preferredModId) then return preferredModId end
	end
	for _, modId in ipairs(NavalCargoAndModsConfig.SHIP_MOD_ORDER) do
		if not NavalCargoAndScrollService.hasUnlockedSchematic(profile, modId) then table.insert(locked, modId) end
	end
	if #locked == 0 then return nil end
	local idx = randInt(1, #locked)
	return locked[idx]
end

local function extractCoords(pos: any): (number?, number?, number?)
	local vType = typeof(pos)
	if vType == "Vector3" then
		if RemoteSanitizer.isFiniteNumber(pos.X) and RemoteSanitizer.isFiniteNumber(pos.Y) and RemoteSanitizer.isFiniteNumber(pos.Z) then return pos.X, pos.Y, pos.Z end
		return nil, nil, nil
	end
	if type(pos) == "table" then
		local x = pos.X or pos.x
		local y = pos.Y or pos.y or 0
		local z = pos.Z or pos.z
		if RemoteSanitizer.isFiniteNumber(x) and RemoteSanitizer.isFiniteNumber(y) and RemoteSanitizer.isFiniteNumber(z) then return x, y, z end
	end
	return nil, nil, nil
end

function NavalCargoAndScrollService.setDependencies(deps: ServiceDeps)
	if type(deps) == "table" then injectedDeps = deps end
end

function NavalCargoAndScrollService.getActiveCargo(userId: number): ActiveCargoState? return activeCargoByUser[userId] end

function NavalCargoAndScrollService.clearPlayer(userId: number)
	local existing = activeCargoByUser[userId]
	if existing then
		destroyCrateModel(existing.crateModel)
		activeCargoByUser[userId] = nil
	end
end

function NavalCargoAndScrollService.onBoatDestroyedOrRecalled(userId: number, boatModel: Model?, reason: string?): boolean
	if not RemoteSanitizer.isFiniteNumber(userId) then return false end
	local state = activeCargoByUser[userId]
	if not state or state.delivered then return false end
	if boatModel ~= nil and state.boatModel ~= nil and state.boatModel ~= boatModel then return false end

	destroyCrateModel(state.crateModel)
	state.crateModel = nil
	state.boatModel = nil
	activeCargoByUser[userId] = nil

	if reason == "sunk" or reason == "recalled" or reason == "phenomenon_evacuation" then
		local player: Player? = nil
		if Players and type(Players.GetPlayerByUserId) == "function" then
			local ok, found = pcall(Players.GetPlayerByUserId, Players, userId)
			if ok then player = found end
		end
		if player then
			local pds = getService("PlayerDataService")
			local msg = if reason == "sunk"
				then "Your ship sank — active cargo crate was lost at sea."
				elseif reason == "recalled" then "Ship recalled — active cargo crate was cleared from deck."
				else "Phenomenon evacuated — active cargo crate was cleared."
			notifyPlayer(pds, player, msg, TOAST_WARN)
			syncPlayer(pds, player)
		end
	end
	return true
end

-- Clears active cargo crates (seated or unseated) owned by players inside the given world radius,
-- or attached to boats parked inside that radius (used on Phenomenon despawn).
function NavalCargoAndScrollService.clearCargoInRadius(center: Vector3, radius: number, reason: string?): number
	local cleared = 0
	local toClear: { { userId: number, boatModel: Model? } } = {}
	for userId, state in pairs(activeCargoByUser) do
		if not state.delivered then
			local shouldClear = false
			if state.boatModel and state.boatModel.PrimaryPart then
				local bp = state.boatModel.PrimaryPart.Position
				local dx = bp.X - center.X
				local dz = bp.Z - center.Z
				if math.sqrt(dx * dx + dz * dz) <= radius then shouldClear = true end
			end
			if not shouldClear and Players and type(Players.GetPlayerByUserId) == "function" then
				local okP, plr = pcall(Players.GetPlayerByUserId, Players, userId)
				local hrp = if okP and plr and plr.Character then plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local hp = hrp.Position
					local dx = hp.X - center.X
					local dz = hp.Z - center.Z
					if math.sqrt(dx * dx + dz * dz) <= radius then shouldClear = true end
				end
			end
			if shouldClear then table.insert(toClear, { userId = userId, boatModel = state.boatModel }) end
		end
	end
	for _, entry in ipairs(toClear) do
		if NavalCargoAndScrollService.onBoatDestroyedOrRecalled(entry.userId, entry.boatModel, reason or "phenomenon_evacuation") then
			cleared += 1
		end
	end
	return cleared
end

local BUY_DOCK_PROXIMITY_STUDS = 40
local DELIVER_DOCK_PROXIMITY_STUDS = 55

local function isPlayerWithinIslandDock(player: Player, entry: IslandCoordinateAtlas.AtlasIslandEntry, maxDockDist: number): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local pos = hrp.Position
	local dx = pos.X - entry.center.X
	local dz = pos.Z - entry.center.Z
	if math.sqrt(dx * dx + dz * dz) <= (entry.radius + maxDockDist) then return true end
	local islandsMod = Shared:FindFirstChild("Islands")
	if islandsMod then
		local okI, islands = pcall(require, islandsMod)
		if okI and type(islands) == "table" and type((islands :: any).getById) == "function" and type((islands :: any).getDockPosition) == "function" then
			local islDef = (islands :: any).getById(entry.id)
			if islDef then
				local dockPos = (islands :: any).getDockPosition(islDef)
				if typeof(dockPos) == "Vector3" and (pos - dockPos).Magnitude <= maxDockDist then return true end
			end
		end
	end
	return false
end

-- =========================================================================
-- 1. Physical Naval Cargo Runs
-- =========================================================================
function NavalCargoAndScrollService.buyCargoCrate(player: Player, crateIdRaw: any, originIslandIdRaw: any, boatModel: Model?): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local crateId = RemoteSanitizer.cleanString(crateIdRaw, 40)
	local originIslandId = RemoteSanitizer.cleanString(originIslandIdRaw, 48)
	if not crateId or not originIslandId then return false, "INVALID_ARGS" end

	local crateDef = NavalCargoAndModsConfig.getCargoCrate(crateId)
	if not crateDef then return false, "UNKNOWN_CRATE" end
	local originEntry = IslandCoordinateAtlas.getById(originIslandId)
	if not originEntry then return false, "UNKNOWN_ORIGIN_ISLAND" end
	if not isPlayerWithinIslandDock(player, originEntry, BUY_DOCK_PROXIMITY_STUDS) then return false, "PLAYER_TOO_FAR_FROM_ORIGIN_DOCK" end

	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "BuyCargo", function()
		if activeCargoByUser[userId] ~= nil then return false, "CARGO_ALREADY_ACTIVE" end
		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		if profile.verits < crateDef.buyPriceVerits then return false, "INSUFFICIENT_VERITS" end

		profile.verits -= crateDef.buyPriceVerits
		session.dirty = true
		logEconomy(player, "Sink", "Verits", crateDef.buyPriceVerits, profile.verits, "Gameplay", "cargo_buy_" .. crateId)

		cargoSeq += 1
		local cargoId = string.format("cargo_%d_%d", userId, cargoSeq)
		local targetBoat = boatModel or findPlayerBoat(player)
		local crateModel = attachCrateVisual(targetBoat, crateDef, cargoId)

		local state: ActiveCargoState = {
			cargoId = cargoId,
			crateId = crateId,
			originIslandId = originIslandId,
			originIndex = originEntry.index,
			buyPriceVerits = crateDef.buyPriceVerits,
			hp = crateDef.maxIntactHp,
			maxHp = crateDef.maxIntactHp,
			boughtAt = os.clock(),
			delivered = false,
			crateModel = crateModel,
			boatModel = targetBoat,
			totalSamples = 0,
			onShipSamples = 0,
			lastSampleAt = 0,
		}
		activeCargoByUser[userId] = state

		local heatDelta = if crateDef.riskRating == "Extreme" then 42 elseif crateDef.riskRating == "High" then 28 elseif crateDef.riskRating == "Medium" then 18 else 8
		local seaDanger = getService("SeaDangerService")
		local addHeatFn = if type(seaDanger) == "table" then (seaDanger :: { addContrabandHeat: ((Player, number, string?) -> number)? }).addContrabandHeat else nil
		local nextHeat = 0
		if type(addHeatFn) == "function" then
			local okHeat, h = pcall(addHeatFn, player, heatDelta, "cargo_" .. crateId)
			if okHeat and type(h) == "number" then nextHeat = h end
		else
			profile.contrabandHeat = math.clamp((tonumber(profile.contrabandHeat) or 0) + heatDelta, 0, 100)
			nextHeat = profile.contrabandHeat
			player:SetAttribute("ContrabandHeat", nextHeat)
		end

		local heatNote = if nextHeat >= 35 then " [Inquisitors Alerted!]" else ""
		notifyPlayer(pds, player, string.format("Cargo Loaded: %s (%d V|). Sail 2+ islands to deliver for 2.2x-3.0x payout!%s", crateDef.displayName, crateDef.buyPriceVerits, heatNote), TOAST_GOLD)
		syncPlayer(pds, player)

		return true,
			{
				cargoId = state.cargoId,
				crateId = state.crateId,
				originIslandId = state.originIslandId,
				buyPriceVerits = state.buyPriceVerits,
				hp = state.hp,
				maxHp = state.maxHp,
				hasPhysicalCrate = crateModel ~= nil,
				contrabandHeat = nextHeat,
			}
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

function NavalCargoAndScrollService.recordCargoBreadcrumb(userId: number, onShip: boolean, nowSec: number?): boolean
	local state = activeCargoByUser[userId]
	if not state or state.delivered then return false end
	local now = nowSec or os.clock()
	if state.lastSampleAt > 0 and (now - state.lastSampleAt) < (BREADCRUMB_INTERVAL_SEC - 0.1) then return false end
	state.lastSampleAt = now
	state.totalSamples += 1
	if onShip then
		state.onShipSamples += 1
	end
	return true
end

function NavalCargoAndScrollService.verifyShipBreadcrumbs(state: ActiveCargoState): (boolean, number)
	if state.totalSamples < 2 then return true, 1.0 end
	local ratio = state.onShipSamples / state.totalSamples
	return ratio >= BREADCRUMB_MIN_ONSHIP_RATIO, ratio
end

function NavalCargoAndScrollService.damageCargo(player: Player, amount: number): (boolean, number)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) or not RemoteSanitizer.isFiniteNumber(amount) then return false, 0 end
	local state = activeCargoByUser[player.UserId]
	if not state or state.delivered then return false, 0 end
	local dmg = math.max(0, amount)
	state.hp = math.max(0, state.hp - dmg)
	if state.hp <= 0 then
		destroyCrateModel(state.crateModel)
		state.crateModel = nil
		activeCargoByUser[player.UserId] = nil
		local pds = getService("PlayerDataService")
		notifyPlayer(pds, player, "Your cargo crate was destroyed! (0 V| payout)", TOAST_WARN)
		syncPlayer(pds, player)
	end
	return true, state.hp
end

function NavalCargoAndScrollService.deliverCargo(player: Player, destIslandIdRaw: any): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local destIslandId = RemoteSanitizer.cleanString(destIslandIdRaw, 48)
	if not destIslandId then return false, "INVALID_DEST" end
	local destEntry = IslandCoordinateAtlas.getById(destIslandId)
	if not destEntry then return false, "UNKNOWN_DEST_ISLAND" end
	if not isPlayerWithinIslandDock(player, destEntry, DELIVER_DOCK_PROXIMITY_STUDS) then return false, "PLAYER_TOO_FAR_FROM_DEST_DOCK" end

	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "DeliverCargo", function()
		local state = activeCargoByUser[userId]
		if not state or state.delivered then return false, "NO_ACTIVE_CARGO" end
		if state.hp <= 0 then
			destroyCrateModel(state.crateModel)
			state.crateModel = nil
			activeCargoByUser[userId] = nil
			return false, "CARGO_DESTROYED"
		end

		local hops = NavalCargoAndModsConfig.computeIslandHopDistance(state.originIslandId, destIslandId, state.originIndex, destEntry.index)
		if hops <= 0 or hops < NavalCargoAndModsConfig.MIN_CARGO_HOPS then return false, "HOP_TOO_SHORT" end
		local crumbOk = NavalCargoAndScrollService.verifyShipBreadcrumbs(state)
		if not crumbOk then return false, "CARGO_BREADCRUMB_FAIL" end

		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		-- Mark delivered and clear active state BEFORE payout to guarantee anti-dupe
		state.delivered = true
		activeCargoByUser[userId] = nil
		destroyCrateModel(state.crateModel)
		state.crateModel = nil

		local intactRatio = if state.maxHp > 0 then math.clamp(state.hp / state.maxHp, 0, 1) else 1.0
		local payoutVerits, bonusTarots, mult = NavalCargoAndModsConfig.computeCargoPayout(state.crateId, hops, intactRatio)

		profile.verits += payoutVerits
		profile.tarots += bonusTarots
		profile.cargoRunsCompleted = (profile.cargoRunsCompleted or 0) + 1
		session.dirty = true

		logEconomy(player, "Source", "Verits", payoutVerits, profile.verits, "Gameplay", "cargo_deliver_" .. state.crateId)
		logEconomy(player, "Source", "Tarots", bonusTarots, profile.tarots, "Gameplay", "cargo_deliver_" .. state.crateId)

		local seaDanger = getService("SeaDangerService")
		local addHeatFn = if type(seaDanger) == "table" then (seaDanger :: { addContrabandHeat: ((Player, number, string?) -> number)? }).addContrabandHeat else nil
		if type(addHeatFn) == "function" then
			pcall(addHeatFn, player, -18, "cargo_delivered")
		else
			profile.contrabandHeat = math.clamp((tonumber(profile.contrabandHeat) or 0) - 18, 0, 100)
			player:SetAttribute("ContrabandHeat", profile.contrabandHeat)
		end

		notifyPlayer(pds, player, string.format("Cargo Delivered (%d hops, %.2fx)! +%d V| · +%d Tarots (Runs: %d)", hops, mult, payoutVerits, bonusTarots, profile.cargoRunsCompleted), TOAST_VERDIGRIS)
		syncPlayer(pds, player)

		return true,
			{
				cargoId = state.cargoId,
				crateId = state.crateId,
				originIslandId = state.originIslandId,
				destIslandId = destIslandId,
				hops = hops,
				multiplier = mult,
				intactRatio = intactRatio,
				payoutVerits = payoutVerits,
				bonusTarots = bonusTarots,
				cargoRunsCompleted = profile.cargoRunsCompleted,
			}
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

-- =========================================================================
-- 2. Compass Riddle Treasure Scrolls
-- =========================================================================
function NavalCargoAndScrollService.awardRiddleScroll(player: Player, sourceInfo: RiddleSourceInfo?): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "AwardRiddleScroll", function()
		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		local candidates: { NavalCargoAndModsConfig.RiddleScrollDef } = {}
		local srcIsland = if sourceInfo then sourceInfo.islandId else nil
		for _, r in ipairs(NavalCargoAndModsConfig.RIDDLE_SCROLLS) do
			if r.islandId ~= srcIsland then table.insert(candidates, r) end
		end
		if #candidates == 0 then candidates = NavalCargoAndModsConfig.RIDDLE_SCROLLS end

		local pick = candidates[randInt(1, #candidates)]
		local islandEntry = IslandCoordinateAtlas.getById(pick.islandId)
		local cx = if islandEntry then islandEntry.center.X else 0
		local cy = if islandEntry then islandEntry.center.Y else 0
		local cz = if islandEntry then islandEntry.center.Z else 0

		local scrollRecord: { [string]: any } = {
			id = pick.id,
			islandId = pick.islandId,
			islandName = pick.islandName,
			title = string.sub(pick.title, 1, 64),
			riddleText = string.sub(pick.riddleText, 1, 120),
			hint = string.sub(pick.hint, 1, 120),
			targetX = cx + pick.offsetX,
			targetY = cy + pick.offsetY,
			targetZ = cz + pick.offsetZ,
			rewardVerits = pick.reward.verits,
			rewardTarots = pick.reward.tarots,
			phialCount = pick.reward.phialCount,
			schematicChance = pick.reward.schematicChance,
			preferredModId = pick.reward.preferredModId or "",
			sourceQuestId = string.sub(tostring(sourceInfo and sourceInfo.questId or ""), 1, 48),
			claimed = false,
		}

		profile.activeRiddleScroll = scrollRecord
		session.dirty = true

		notifyPlayer(pds, player, string.format("Compass Riddle Scroll Found: %s (%s)", pick.title, pick.islandName), TOAST_GOLD)
		syncPlayer(pds, player)
		return true, scrollRecord
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

function NavalCargoAndScrollService.claimRiddleDig(player: Player, digPos: any): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local dx, dy, dz = extractCoords(digPos)
	if dx == nil or dy == nil or dz == nil then return false, "INVALID_DIG_POS" end

	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "ClaimRiddleDig", function()
		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		local scroll = profile.activeRiddleScroll
		if type(scroll) ~= "table" or scroll.claimed == true then return false, "NO_ACTIVE_SCROLL" end

		local tx = tonumber(scroll.targetX)
		local ty = tonumber(scroll.targetY) or 0
		local tz = tonumber(scroll.targetZ)
		if tx == nil or tz == nil then return false, "CORRUPT_SCROLL" end

		local ox = dx - tx
		local oy = dy - ty
		local oz = dz - tz
		local dist = math.sqrt(ox * ox + oy * oy + oz * oz)
		if dist > NavalCargoAndModsConfig.RIDDLE_DIG_RADIUS_STUDS then return false, "TOO_FAR" end

		-- If player has a live Character HRP, prevent spoofing a remote dig position
		local char = player.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local pPos = hrp.Position
				local pDist = math.sqrt((pPos.X - tx) ^ 2 + (pPos.Y - ty) ^ 2 + (pPos.Z - tz) ^ 2)
				if pDist > (NavalCargoAndModsConfig.RIDDLE_DIG_RADIUS_STUDS + 16) then return false, "PLAYER_TOO_FAR" end
			end
		end

		-- Clear scroll BEFORE payout to guarantee anti-dupe
		profile.activeRiddleScroll = nil
		scroll.claimed = true

		local verits = math.max(0, math.floor(tonumber(scroll.rewardVerits) or 500))
		local tarots = math.max(0, math.floor(tonumber(scroll.rewardTarots) or 15))
		local phials = math.max(0, math.floor(tonumber(scroll.phialCount) or 1))
		local schChance = math.clamp(tonumber(scroll.schematicChance) or 0.10, 0, 1)
		local preferred = if type(scroll.preferredModId) == "string" and scroll.preferredModId ~= "" then scroll.preferredModId else nil

		profile.verits += verits
		profile.tarots += tarots
		addPhials(pds, player, profile, phials)

		local unlockedModId: string? = nil
		if nextRand() <= schChance then
			local pickedMod = rollLockedSchematic(profile, preferred)
			if pickedMod then
				addSpecial(pds, player, profile, getSchematicKey(pickedMod), 1)
				unlockedModId = pickedMod
			end
		end

		session.dirty = true
		logEconomy(player, "Source", "Verits", verits, profile.verits, "Gameplay", "riddle_dig_" .. tostring(scroll.id or "unknown"))
		logEconomy(player, "Source", "Tarots", tarots, profile.tarots, "Gameplay", "riddle_dig_" .. tostring(scroll.id or "unknown"))

		local modNote = if unlockedModId then (" + Schematic: " .. unlockedModId) else ""
		notifyPlayer(pds, player, string.format("Treasure Unearthed! +%d V| · +%d Tarots · +%dx Phial%s", verits, tarots, phials, modNote), TOAST_VERDIGRIS)
		syncPlayer(pds, player)

		return true, {
			scrollId = scroll.id,
			distanceStuds = dist,
			verits = verits,
			tarots = tarots,
			phials = phials,
			unlockedModId = unlockedModId,
		}
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

-- =========================================================================
-- 3. Floating Wreckage Buoy Salvage
-- =========================================================================
local WRECKAGE_COLLECT_RANGE_STUDS = 32

local function findLiveWreckageBuoy(buoyId: string): (Model?, Vector3?)
	local ok, foundModel, foundPos = pcall(function(): (Model?, Vector3?)
		local buoysFolder = Workspace:FindFirstChild("SeaWreckageBuoys")
		if buoysFolder then
			for _, child in ipairs(buoysFolder:GetChildren()) do
				if child:IsA("Model") and child:GetAttribute("BuoyId") == buoyId then
					local pivotPos = if child.PrimaryPart then child.PrimaryPart.Position else child:GetPivot().Position
					return child, pivotPos
				end
			end
		end
		for _, tagged in ipairs(CollectionService:GetTagged("WreckageBuoy")) do
			if tagged:IsA("Model") and tagged:IsDescendantOf(Workspace) and tagged:GetAttribute("BuoyId") == buoyId then
				local pivotPos = if tagged.PrimaryPart then tagged.PrimaryPart.Position else tagged:GetPivot().Position
				return tagged, pivotPos
			end
		end
		return nil, nil
	end)
	if ok then return foundModel, foundPos end
	return nil, nil
end

function NavalCargoAndScrollService.collectWreckageBuoy(player: Player, buoyIdRaw: any, weatherCellIdRaw: any?): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local buoyId = RemoteSanitizer.cleanString(buoyIdRaw, 80)
	if not buoyId then return false, "INVALID_BUOY_ID" end
	local weatherCellId = RemoteSanitizer.cleanString(weatherCellIdRaw, 40)

	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "CollectWreckage", function()
		if claimedBuoySet[buoyId] then return false, "ALREADY_COLLECTED" end

		local liveBuoy, buoyPos = findLiveWreckageBuoy(buoyId)
		if not liveBuoy or not buoyPos then return false, "BUOY_NOT_FOUND" end

		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return false, "NO_CHARACTER" end
		if (hrp.Position - buoyPos).Magnitude > WRECKAGE_COLLECT_RANGE_STUDS then return false, "BUOY_TOO_FAR" end

		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		-- Consume buoy and mark claimed BEFORE awarding loot
		markBuoyClaimed(buoyId)
		local serverWeatherAttr = liveBuoy:GetAttribute("WeatherCellId")
		local effectiveWeatherCell = if type(serverWeatherAttr) == "string" and serverWeatherAttr ~= "" then serverWeatherAttr else weatherCellId
		pcall(function()
			if liveBuoy.Parent then liveBuoy:Destroy() end
		end)

		local tier = NavalCargoAndModsConfig.getWreckageLootTier(effectiveWeatherCell)
		local verits = randInt(tier.veritsMin, tier.veritsMax)
		local tarots = randInt(tier.tarotsMin, tier.tarotsMax)
		local phials = tier.phialCount

		profile.verits += verits
		profile.tarots += tarots
		addPhials(pds, player, profile, phials)

		local unlockedModId: string? = nil
		if nextRand() <= tier.schematicChance then
			local pickedMod = rollLockedSchematic(profile, nil)
			if pickedMod then
				addSpecial(pds, player, profile, getSchematicKey(pickedMod), 1)
				unlockedModId = pickedMod
			end
		end

		session.dirty = true
		logEconomy(player, "Source", "Verits", verits, profile.verits, "Gameplay", "wreckage_buoy")
		logEconomy(player, "Source", "Tarots", tarots, profile.tarots, "Gameplay", "wreckage_buoy")

		local modNote = if unlockedModId then (" + Schematic: " .. unlockedModId) else ""
		notifyPlayer(pds, player, string.format("Wreckage Salvaged! +%d V| · +%d Tarots · +%dx Phial%s", verits, tarots, phials, modNote), TOAST_GOLD)
		syncPlayer(pds, player)

		return true, {
			buoyId = buoyId,
			weatherCellId = tier.weatherCellId,
			verits = verits,
			tarots = tarots,
			phials = phials,
			unlockedModId = unlockedModId,
		}
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

-- =========================================================================
-- 4. Modular Ship Schematic Unlocks & Equip
-- =========================================================================
function NavalCargoAndScrollService.unlockOrEquipShipMod(player: Player, slotRaw: any, modIdRaw: any, boatModelOverride: Model?): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	local slot = RemoteSanitizer.cleanString(slotRaw, 24)
	if not slot or not NavalCargoAndModsConfig.MOD_SLOTS[slot] then return false, "INVALID_SLOT" end

	local clearing = modIdRaw == nil or modIdRaw == ""
	local modId: string? = nil
	local modDef: NavalCargoAndModsConfig.ShipModDef? = nil
	if not clearing then
		local cleanMod = RemoteSanitizer.cleanString(modIdRaw, 48)
		if not cleanMod or not NavalCargoAndModsConfig.isValidSlotAndMod(slot, cleanMod) then return false, "INVALID_MOD" end
		modId = cleanMod
		modDef = NavalCargoAndModsConfig.getShipMod(cleanMod)
	end

	local userId = player.UserId
	local lockOk, okResult, payload = RemoteSanitizer.withPlayerTxLock(userId, "EquipShipMod", function()
		local pds, session = getPlayerSession(player)
		if not session then return false, "NO_SESSION" end
		local profile = session.profile
		ensureProfileDefaults(profile)

		local targetBoat = boatModelOverride or findPlayerBoat(player)
		local boatSvc = getService("BoatService")

		local activeModId = modId
		local activeModDef = modDef
		if clearing or not activeModId or not activeModDef then
			profile.shipMods[slot] = nil
			session.dirty = true
			if targetBoat and boatSvc and type(boatSvc.applyShipMod) == "function" then pcall(boatSvc.applyShipMod, targetBoat, slot, nil) end
			syncPlayer(pds, player)
			return true, { slot = slot, modId = "", newlyUnlocked = false }
		end

		local newlyUnlocked = false
		if not NavalCargoAndScrollService.hasUnlockedSchematic(profile, activeModId) then
			if profile.verits < activeModDef.costVerits then return false, "INSUFFICIENT_VERITS" end
			if profile.tarots < activeModDef.costTarots then return false, "INSUFFICIENT_TAROTS" end
			profile.verits -= activeModDef.costVerits
			profile.tarots -= activeModDef.costTarots
			addSpecial(pds, player, profile, getSchematicKey(activeModId), 1)
			newlyUnlocked = true
			logEconomy(player, "Sink", "Verits", activeModDef.costVerits, profile.verits, "Gameplay", "ship_mod_" .. activeModId)
			logEconomy(player, "Sink", "Tarots", activeModDef.costTarots, profile.tarots, "Gameplay", "ship_mod_" .. activeModId)
		end

		profile.shipMods[slot] = activeModId
		session.dirty = true

		local appliedToBoat = false
		if targetBoat and boatSvc and type(boatSvc.applyShipMod) == "function" then
			local okApply, resApply = pcall(boatSvc.applyShipMod, targetBoat, slot, activeModId)
			appliedToBoat = okApply and resApply == true
		end

		local verb = if newlyUnlocked then "Unlocked & Equipped" else "Equipped"
		notifyPlayer(pds, player, string.format("%s %s (%s slot)", verb, activeModDef.displayName, slot), TOAST_VERDIGRIS)
		syncPlayer(pds, player)

		return true, {
			slot = slot,
			modId = activeModId,
			newlyUnlocked = newlyUnlocked,
			appliedToBoat = appliedToBoat,
			statDelta = activeModDef.statDelta,
		}
	end)

	if not lockOk then return false, okResult end
	return okResult == true, payload
end

-- =========================================================================
-- 5. GenreAction Dispatcher
-- =========================================================================
function NavalCargoAndScrollService.handleGenreAction(player: Player, payload: any): (boolean, any)
	if not player or not RemoteSanitizer.isFiniteNumber(player.UserId) then return false, "INVALID_PLAYER" end
	if not RemoteSanitizer.assertSafeTable(payload, 3, 24) then return false, "UNSAFE_PAYLOAD" end
	if not RemoteSanitizer.checkRateLimit("GenreCargo", player.UserId, 10, 2.0) then return false, "RATE_LIMITED" end

	local action = RemoteSanitizer.cleanString(payload.action, 32)
	if not action then return false, "MISSING_ACTION" end

	if action == "BuyCargo" then
		return NavalCargoAndScrollService.buyCargoCrate(player, payload.crateId, payload.originIslandId, nil)
	elseif action == "DeliverCargo" then
		return NavalCargoAndScrollService.deliverCargo(player, payload.destIslandId)
	elseif action == "ClaimRiddleDig" then
		return NavalCargoAndScrollService.claimRiddleDig(player, payload.digPos or payload.pos)
	elseif action == "CollectWreckage" then
		return NavalCargoAndScrollService.collectWreckageBuoy(player, payload.buoyId, payload.weatherCellId)
	elseif action == "EquipShipMod" then
		return NavalCargoAndScrollService.unlockOrEquipShipMod(player, payload.slot, payload.modId, nil)
	end

	return false, "UNKNOWN_ACTION"
end

function NavalCargoAndScrollService.init(deps: ServiceDeps?)
	if deps then NavalCargoAndScrollService.setDependencies(deps) end
	if initialized then return end
	initialized = true

	-- Register Floating Wreckage Buoy callback with SeaDangerService
	local seaDanger = getService("SeaDangerService")
	local regCb = if type(seaDanger) == "table" then (seaDanger :: { registerWreckageCollectCallback: (((Player, Model, string, Vector3) -> boolean?) -> ())? }).registerWreckageCollectCallback else nil
	if type(regCb) == "function" then
		regCb(function(player: Player, buoyModel: Model, weatherCellId: string, pos: Vector3): boolean?
			local attrId = if buoyModel then buoyModel:GetAttribute("BuoyId") else nil
			local buoyId = if type(attrId) == "string" and attrId ~= "" then attrId else string.format("%s_%d_%d", if buoyModel then buoyModel.Name else "buoy", math.floor(pos.X), math.floor(pos.Z))
			local ok = NavalCargoAndScrollService.collectWreckageBuoy(player, buoyId, weatherCellId)
			return ok
		end)
	end

	-- Cleanup player cargo state on leave
	pcall(function()
		if Players.PlayerRemoving then Players.PlayerRemoving:Connect(function(leaving: Player) NavalCargoAndScrollService.clearPlayer(leaving.UserId) end) end
	end)

	-- 0.5 Hz Harbor Cargo ship-breadcrumb verification sampler
	task.spawn(function()
		while true do
			task.wait(BREADCRUMB_INTERVAL_SEC)
			local now = os.clock()
			for userId, state in pairs(activeCargoByUser) do
				if not state.delivered then
					local onShip = false
					local okP, plr = pcall(Players.GetPlayerByUserId, Players, userId)
					if okP and plr and plr.Character then
						local hrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local hum = plr.Character:FindFirstChildOfClass("Humanoid")
						if hum and hum.SeatPart then
							onShip = true
						elseif hrp and state.boatModel and state.boatModel.PrimaryPart then
							onShip = (hrp.Position - state.boatModel.PrimaryPart.Position).Magnitude <= 56
						end
					end
					NavalCargoAndScrollService.recordCargoBreadcrumb(userId, onShip, now)
				end
			end
		end
	end)

	local _ = ProfileSchema.SCHEMA_VERSION -- assert schema module linkage
	local _ = TOAST_WARN
end

return NavalCargoAndScrollService
