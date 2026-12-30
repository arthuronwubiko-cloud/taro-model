--!strict
-- Boat Runtime Service (14 Bespoke Niche Vessels — Core Lifecycle, Buoyancy & Remotes):
--   * Delegates boarding/combat/repairs/mods/berth/wake/weak-points to BoatBoardingAndCombat
--   * Permanent profile.ownedBoats unlocks, 0 V| dock launch/recall, 0 V| OOC (12.0s) deck repair + 5.0s recall lock
--   * 15s sink dock respawn cooldown (zero permanent ship loss)
--   * 6-point GerstnerWaveField buoyancy + SeaWeatherConfig swell/crosswind + #16 90-deg waterfall spline lock
--   * Unified Workspace.SpawnedBoats container + DockedHull Safe-Zone collision group
--   * Wake repulsion (> 65% speed & > 40% HP) + live wave-Y dock-berth AABB shift spawn
--   * Per-player atomic tx mutex (RemoteSanitizer.withPlayerTxLock) on BuyBoat + full remote sanitization

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local GerstnerWaveField = require(Shared:WaitForChild("GerstnerWaveField"))
local SeaWeatherConfig = require(Shared:WaitForChild("SeaWeatherConfig"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local BinaryPacketCodec = require(Shared:WaitForChild("BinaryPacketCodec"))

local BoatBuilder = require(script.Parent:WaitForChild("BoatBuilder"))
local BoatBoardingAndCombat = require(script.Parent:WaitForChild("BoatBoardingAndCombat"))
local ParallelWorkerPool = require(script.Parent:WaitForChild("ParallelWorkerPool"))

local RemoteSanitizer: any = nil
do
	local rsMod = Shared:FindFirstChild("RemoteSanitizer")
	if rsMod then
		local ok, mod = pcall(require, rsMod)
		if ok then RemoteSanitizer = mod end
	end
end

local function isFinite(v: any): boolean
	local fn: any = if RemoteSanitizer then RemoteSanitizer.isFiniteNumber else nil
	if type(fn) == "function" then return (fn :: (any) -> boolean)(v) end
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function cleanStr(v: any, maxBytes: number): string?
	local fn: any = if RemoteSanitizer then RemoteSanitizer.cleanString else nil
	if type(fn) == "function" then return (fn :: (any, number) -> string?)(v, maxBytes) end
	if type(v) ~= "string" or #v == 0 or #v > maxBytes or utf8.len(v) == nil then return nil end
	return v
end

local function intInRange(v: any, minVal: number, maxVal: number): number?
	local fn: any = if RemoteSanitizer then RemoteSanitizer.intRange else nil
	if type(fn) == "function" then return (fn :: (any, number, number) -> number?)(v, minVal, maxVal) end
	if not isFinite(v) then return nil end
	local n = math.floor(v :: number)
	return if n >= minVal and n <= maxVal then n else nil
end

local function safeTable(t: any): boolean
	local fn: any = if RemoteSanitizer then RemoteSanitizer.assertSafeTable else nil
	if type(fn) == "function" then return (fn :: (any, number, number) -> boolean)(t, 3, 24) end
	return type(t) == "table"
end

local function checkRate(bucket: string, userId: number, maxCalls: number, windowSec: number): boolean
	local fn: any = if RemoteSanitizer then RemoteSanitizer.checkRateLimit else nil
	if type(fn) == "function" then return (fn :: (string, number, number, number) -> boolean)(bucket, userId, maxCalls, windowSec) end
	return true
end

local function assertBinaryBuf(buf: any, maxBytes: number): boolean
	local fn: any = if RemoteSanitizer then RemoteSanitizer.assertBinaryBuffer else nil
	if type(fn) == "function" then return (fn :: (any, number) -> boolean)(buf, maxBytes) end
	if typeof(buf) ~= "buffer" then return false end
	local ok, n = pcall(buffer.len, buf)
	return ok and type(n) == "number" and n > 0 and n <= maxBytes
end

local function checkUnrelRate(channel: string, userId: number, maxPerSec: number): boolean
	local fn: any = if RemoteSanitizer then RemoteSanitizer.checkUnreliableLimit else nil
	if type(fn) == "function" then return (fn :: (string, number, number) -> boolean)(channel, userId, maxPerSec) end
	return checkRate(channel, userId, maxPerSec, 1.0)
end

local function withTxLock(userId: number, txName: string, fn: () -> (boolean, string)): (boolean, string)
	local lockFn: any = if RemoteSanitizer then RemoteSanitizer.withPlayerTxLock else nil
	if type(lockFn) == "function" then
		local okLock, a, b = (lockFn :: (number, string, () -> (boolean, string)) -> (boolean, any, any))(userId, txName, fn)
		if not okLock then return false, "Transaction busy" end
		return a == true, if type(b) == "string" then b else ""
	end
	return fn()
end

local MAX_BOATS = 14
local REPAIR_OUT_OF_COMBAT_SEC = BoatBoardingAndCombat.REPAIR_OUT_OF_COMBAT_SEC -- 12.0s
local RECALL_COMBAT_LOCK_SEC = BoatBoardingAndCombat.RECALL_COMBAT_LOCK_SEC -- 5.0s
local SINK_DURATION_SEC = 6.0
local SINK_RESPAWN_COOLDOWN_SEC = 15.0
local PHASE_SLIP_DURATION_SEC = 2.5
local PHASE_SLIP_COOLDOWN_SEC = 18.0

local BoatService = {}

local activeBoats: { Model } = {}
local lastDriver: { [Model]: Player? } = {}
local cannonCooldowns: { [number]: number } = {}
local phaseSlipCooldowns: { [number]: number } = {}
local damagedModels: { [Model]: number } = {}
local waterfallActiveBoats: { [Model]: boolean } = {}
local boatsFolder: Folder? = nil
local initialized = false
local getSessionFn: ((Player) -> any)? = nil

local function lazyService(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	return if ok then svc else nil
end

local function notify(player: Player, text: string, color: Color3?)
	local pds = lazyService("PlayerDataService")
	local notifyFn: any = if pds then pds.notify else nil
	if type(notifyFn) == "function" then
		(notifyFn :: (Player, string, Color3?) -> ())(player, text, color)
		return
	end
	local remotes = ReplicatedStorage:FindFirstChild("TarosRemotes")
	local toast = remotes and remotes:FindFirstChild("ToastMessage") :: RemoteEvent?
	if toast then toast:FireClient(player, { text = text, color = color or Color3.fromRGB(214, 186, 98) }) end
end

local function getSession(player: Player): any?
	if getSessionFn then return getSessionFn(player) end
	local pds = lazyService("PlayerDataService")
	local getFn: any = if pds then pds.getSession else nil
	if type(getFn) == "function" then return (getFn :: (Player) -> any)(player) end
	return nil
end

local function syncPlayer(player: Player)
	local pds = lazyService("PlayerDataService")
	if not pds then return end
	local syncClientFn: any = pds.syncClient
	local syncPlayerFn: any = pds.syncPlayer
	if type(syncClientFn) == "function" then
		(syncClientFn :: (Player) -> ())(player)
	elseif type(syncPlayerFn) == "function" then
		(syncPlayerFn :: (Player) -> ())(player)
	end
end

local function resetWaterfallOrientation(boat: Model, zeroVelocity: boolean)
	waterfallActiveBoats[boat] = nil
	if boat.Parent then boat:SetAttribute("InWaterfallClimb", false) end
	local hull = boat.PrimaryPart
	if not hull then return end
	local _, yaw, _ = hull.CFrame:ToOrientation()
	local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
	if align then align.CFrame = CFrame.Angles(0, yaw, 0) end
	if zeroVelocity then
		local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then lv.VectorVelocity = Vector3.zero end
	end
end

local function cleanupBoatState(boat: Model)
	if waterfallActiveBoats[boat] then resetWaterfallOrientation(boat, true) end
	lastDriver[boat] = nil
	waterfallActiveBoats[boat] = nil
	damagedModels[boat] = nil
end

local function cleanupPlayerState(userId: number)
	cannonCooldowns[userId] = nil
	phaseSlipCooldowns[userId] = nil
	BoatBoardingAndCombat.clearDeckhandState(userId)

	for m in pairs(damagedModels) do
		if not m.Parent or m:GetAttribute("OwnerUserId") == userId then damagedModels[m] = nil end
	end
	for boat, drv in pairs(lastDriver) do
		if drv and drv.UserId == userId then
			lastDriver[boat] = nil
			if waterfallActiveBoats[boat] then resetWaterfallOrientation(boat, true) end
			local hull = boat.PrimaryPart
			if hull and not hull.Anchored then pcall(function() hull:SetNetworkOwner(nil) end) end
		end
	end
	if RemoteSanitizer and type(RemoteSanitizer.clearPlayer) == "function" then pcall(RemoteSanitizer.clearPlayer, userId) end
end

local function beginSink(boat: Model, attacker: Player?, inSafeHarbor: boolean)
	if boat:GetAttribute("Sinking") == true then return end
	boat:SetAttribute("Sinking", true)
	resetWaterfallOrientation(boat, true)
	cleanupBoatState(boat)
	BoatBoardingAndCombat.ejectAllSeatsSafely(boat)

	local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0
	local vesselId = (boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy"
	local vessel = NavalVesselRegistry.get(vesselId)

	if ownerId ~= 0 then
		local cargoSvc = lazyService("NavalCargoAndScrollService")
		if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, boat, "sunk") end
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			local s = getSession(owner)
			if s then s.lastShipSinkTime = os.clock() end
			notify(owner, string.format("%s sunk! Safe recall ready in %ds (0 V| — permanently owned).", vessel.name, SINK_RESPAWN_COOLDOWN_SEC), Color3.fromRGB(214, 152, 76))
		end
	end

	if attacker and ownerId ~= 0 and ownerId ~= attacker.UserId and not inSafeHarbor then
		local atkSession = getSession(attacker)
		if atkSession and atkSession.profile then
			local auraReward = if vessel.seaId >= 3 then 4500 elseif vessel.veritPrice >= 32000 then 3000 elseif vessel.veritPrice >= 4000 then 2200 else 1500
			atkSession.profile.aura = math.min(2500000, (atkSession.profile.aura or 0) + auraReward)
			atkSession.dirty = true
			notify(attacker, string.format("NAVAL VICTORY: Sunk %s! +%d Aura", vessel.name, auraReward), Color3.fromRGB(108, 212, 148))
			syncPlayer(attacker)
		end
	end

	local hull = boat.PrimaryPart
	if hull then
		pcall(function() hull:SetNetworkOwner(nil) end)
		local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
		if align then align.Enabled = false end
		local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then lv.Enabled = false end
		hull.Anchored = true
		local startCF = hull.CFrame
		local startTick = os.clock()
		task.spawn(function()
			while boat.Parent and (os.clock() - startTick) < SINK_DURATION_SEC do
				local alpha = (os.clock() - startTick) / SINK_DURATION_SEC
				boat:PivotTo(startCF * CFrame.new(0, -alpha * 18, 0) * CFrame.Angles(math.rad(alpha * 22), 0, math.rad(alpha * 12)))
				task.wait(0.05)
			end
			if boat.Parent then boat:Destroy() end
		end)
	else
		boat:Destroy()
	end

	for i = #activeBoats, 1, -1 do
		if activeBoats[i] == boat then table.remove(activeBoats, i) end
	end
end

function BoatService.applyHullDamage(boat: Model, amount: number, attacker: Player?, isChain: boolean?, _isStorm: boolean?): boolean
	if boat:GetAttribute("Sinking") == true or not isFinite(amount) or amount <= 0 then return false end
	local hull = boat.PrimaryPart
	if not hull then return false end
	local slipUntil = (boat:GetAttribute("PhaseSlipUntil") :: number?) or 0
	if os.clock() < slipUntil then return false end

	local t = Workspace:GetServerTimeNow()
	local weather = SeaWeatherConfig.sampleWeatherAt(hull.Position, t)
	local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0

	if attacker and ownerId ~= 0 and ownerId ~= attacker.UserId then
		if weather.inSafeHarbor then
			notify(attacker, "Safe Harbor Shield active — sail offshore (Danger 1+) for naval combat!", Color3.fromRGB(118, 198, 214))
			return false
		end
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner and owner.Character and not BoatBoardingAndCombat.canDamageTarget(attacker, owner.Character) then return false end
	end

	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	local armorPct = (boat:GetAttribute("ArmorPct") :: number?) or vessel.armorPct
	local mitigated = math.max(1, amount * (1.0 - math.clamp(armorPct, 0, 0.5)))

	local hp = (boat:GetAttribute("HullHp") :: number?) or 0
	local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or vessel.maxHullHp
	local newHp = math.max(0, hp - mitigated)
	boat:SetAttribute("HullHp", newHp)
	boat:SetAttribute("LastDamageTick", os.clock())
	damagedModels[boat] = os.clock()

	if isChain then boat:SetAttribute("RudderSlowUntil", os.clock() + 4.0) end

	BoatBoardingAndCombat.updateHullBillboard(boat, newHp, maxHp, vessel.name)
	if newHp <= 0 then beginSink(boat, attacker, weather.inSafeHarbor) end
	return true
end

function BoatService.damageBoatsInRadius(center: Vector3, radius: number, amount: number, attacker: Player?): boolean
	local hitAny = false
	for _, boat in ipairs(activeBoats) do
		if boat.Parent and boat.PrimaryPart and boat:GetAttribute("Sinking") ~= true then
			local ownerId = (boat:GetAttribute("OwnerUserId") :: number?) or 0
			if not attacker or ownerId ~= attacker.UserId then
				local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
				if (boat.PrimaryPart.Position - center).Magnitude <= (radius + math.max(6, vessel.hullLength * 0.45)) then
					local wpMult = BoatBoardingAndCombat.computeHullWeakPointMult(boat, center)
					if BoatService.applyHullDamage(boat, amount * wpMult, attacker, false, false) then hitAny = true end
				end
			end
		end
	end
	return hitAny
end

local function ensureBoatsFolder(): Folder
	if boatsFolder and boatsFolder.Parent then return boatsFolder end
	local existing = Workspace:FindFirstChild("SpawnedBoats") :: Folder?
	if existing then
		boatsFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "SpawnedBoats"
	f.Parent = Workspace
	boatsFolder = f
	return f
end

local function evictPlayerPreviousBoat(owner: Player?)
	if not owner then return end
	for i = #activeBoats, 1, -1 do
		local b = activeBoats[i]
		if not b.Parent or b:GetAttribute("OwnerUserId") == owner.UserId then
			if b:GetAttribute("OwnerUserId") == owner.UserId then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then pcall(cargoSvc.onBoatDestroyedOrRecalled, owner.UserId, b, "recalled") end
			end
			cleanupBoatState(b)
			if b.Parent then b:Destroy() end
			table.remove(activeBoats, i)
		end
	end
end

local function evictOldestBoatIfNeeded()
	for i = #activeBoats, 1, -1 do
		local b = activeBoats[i]
		if not b.Parent then
			cleanupBoatState(b)
			table.remove(activeBoats, i)
		end
	end
	while #activeBoats >= MAX_BOATS do
		local oldest = table.remove(activeBoats, 1)
		if oldest then
			local ownerId = tonumber(oldest:GetAttribute("OwnerUserId")) or 0
			if ownerId ~= 0 then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, oldest, "recalled") end
			end
			cleanupBoatState(oldest)
			if oldest.Parent then oldest:Destroy() end
		end
	end
end

function BoatService.buyVessel(player: Player, boatId: string): (boolean, string)
	local cleanId = cleanStr(boatId, 64)
	if not cleanId then return false, "Invalid vessel ID." end
	return withTxLock(player.UserId, "BuyBoat", function(): (boolean, string)
		local session = getSession(player)
		if not session or not session.profile then return false, "Profile unavailable." end
		local vessel = NavalVesselRegistry.get(cleanId)
		local profile = session.profile
		profile.ownedBoats = profile.ownedBoats or { Ship_Dinghy = true }
		profile.ownedBoats.Ship_Dinghy = true

		if profile.ownedBoats[vessel.id] then return true, vessel.name .. " is already permanently owned!" end
		if vessel.seaId > (profile.currentSeaId or 1) then
			notify(player, string.format("Unlocks in Sea %d! Reach Sea %d to purchase %s.", vessel.seaId, vessel.seaId, vessel.name), Color3.fromRGB(214, 148, 76))
			return false, "Sea locked"
		end
		if profile.verits < vessel.veritPrice then
			notify(player, string.format("Need %d V| to unlock %s!", vessel.veritPrice, vessel.name), Color3.fromRGB(208, 92, 92))
			return false, "Insufficient Verits"
		end
		if vessel.tarotPrice > 0 and profile.tarots < vessel.tarotPrice then
			notify(player, string.format("Need %d Tarots to unlock %s!", vessel.tarotPrice, vessel.name), Color3.fromRGB(208, 92, 92))
			return false, "Insufficient Tarots"
		end

		profile.verits -= vessel.veritPrice
		local tel = lazyService("TelemetryService")
		local logEcoFn: any = if tel then tel.logEconomy else nil
		if vessel.veritPrice > 0 and type(logEcoFn) == "function" then (logEcoFn :: (...any) -> ())(player, "Sink", "Verits", vessel.veritPrice, profile.verits, "Shop", "boat_" .. vessel.id) end
		if vessel.tarotPrice > 0 then
			profile.tarots -= vessel.tarotPrice
			if type(logEcoFn) == "function" then (logEcoFn :: (...any) -> ())(player, "Sink", "Tarots", vessel.tarotPrice, profile.tarots, "Shop", "boat_" .. vessel.id) end
		end
		profile.ownedBoats[vessel.id] = true
		session.dirty = true

		local titleSvc = lazyService("TitleService")
		if titleSvc then
			local unlockFn: any = titleSvc.unlock
			local checkFn: any = titleSvc.checkFeatureUnlocks
			if vessel.veritPrice >= 15000 and type(unlockFn) == "function" then (unlockFn :: (Player, any, string) -> ())(player, profile, "t071") end
			if type(checkFn) == "function" then
				local ownedCount = 0
				for _, owned in pairs(profile.ownedBoats) do
					if owned then
						ownedCount += 1
					end
				end
				(checkFn :: (Player, any, any) -> ())(player, profile, {
					ownedShipsCount = ownedCount,
					launchedArmedShip = vessel.isArmed == true,
				})
			end
		end
		notify(player, string.format("UNLOCKED: %s! Launch & repair free (0 V|) at every dock.", vessel.name), Color3.fromRGB(108, 212, 148))
		syncPlayer(player)
		return true, "Unlocked " .. vessel.id
	end)
end

-- Forwarded public API wrappers (preserves exact BoatService contracts)
function BoatService.findBoatFolder(): Folder?
	local existing = Workspace:FindFirstChild("SpawnedBoats")
	return if existing and existing:IsA("Folder") then existing else nil
end

BoatService.getShipModStats = BoatBoardingAndCombat.getShipModStats
BoatService.applyShipMod = BoatBoardingAndCombat.applyShipMod
BoatService.getTimberPatchKits = BoatBoardingAndCombat.getTimberPatchKits
BoatService._clearDeckhandState = BoatBoardingAndCombat.clearDeckhandState
BoatService.isSwimmingNonMorphLocked = BoatBoardingAndCombat.isSwimmingNonMorphLocked
BoatService.computeHullWeakPointMult = BoatBoardingAndCombat.computeHullWeakPointMult

function BoatService.clearShipMod(boatModel: Model, slot: string): boolean return BoatBoardingAndCombat.applyShipMod(boatModel, slot, nil) end

function BoatService.claimTimberPatchKit(player: Player): (boolean, string) return BoatBoardingAndCombat.claimTimberPatchKit(player, notify) end

function BoatService.deckhandPatchPlank(player: Player, boat: Model): (boolean, string) return BoatBoardingAndCombat.deckhandPatchPlank(player, boat, notify) end

function BoatService.applyRamImpact(attackerBoat: Model, targetBoat: Model, impactSpeed: number, attacker: Player?): (boolean, number)
	return BoatBoardingAndCombat.applyRamImpact(attackerBoat, targetBoat, impactSpeed, attacker, BoatService.applyHullDamage)
end

function BoatService.spawnBoat(tierId: string, spawnCFrame: CFrame, owner: Player?): Model?
	if owner then
		local podSvc = lazyService("HerbPodAndAwakeningService")
		if podSvc and type(podSvc.enforceSafeZonePodGuard) == "function" then pcall(podSvc.enforceSafeZonePodGuard, owner, "boat_seat") end
		BoatBoardingAndCombat.ensureStarterKits(owner)
	end
	evictPlayerPreviousBoat(owner)
	evictOldestBoatIfNeeded()
	local vessel = NavalVesselRegistry.get(tierId)
	local tier = Islands.getBoatTier(vessel.id)

	-- Dock-berth OverlapParams AABB shift + live wave-Y spawn
	local safeSpawnCF = BoatBoardingAndCombat.findClearDockBerth(spawnCFrame, vessel.hullLength, vessel.hullBeam, activeBoats)

	local maxHp = vessel.maxHullHp
	local speedMult = 1.0
	local cannonMult = 1.0
	local ammoType = "Iron"
	local savedMods: { [string]: string }? = nil
	if owner then
		local session = getSession(owner)
		if session and session.profile then
			local equip = EquipmentStatAggregator.recalculate(session.profile, {
				isNight = Workspace:GetAttribute("IsNight") == true,
			})
			maxHp = math.floor(vessel.maxHullHp * equip.shipHullMult + 0.5)
			speedMult = equip.shipSpeedMult
			cannonMult = equip.cannonDmgMult
			ammoType = session.profile.selectedAmmoType or "Iron"
			if type(session.profile.shipMods) == "table" then savedMods = session.profile.shipMods end
		end
	end

	local model = BoatBuilder.buildBoat(tier, safeSpawnCF, owner, maxHp)
	model:SetAttribute("BaseMaxHullHp", maxHp)
	model:SetAttribute("ShipSpeedMult", speedMult)
	model:SetAttribute("CannonDmgMult", cannonMult)
	model:SetAttribute("AmmoType", ammoType)
	model:SetAttribute("InWaterfallClimb", false)
	if savedMods then
		for slot, modId in pairs(savedMods) do
			if type(slot) == "string" and type(modId) == "string" and modId ~= "" then BoatBoardingAndCombat.applyShipMod(model, slot, modId) end
		end
	end
	local socSvc = lazyService("SocialCodexService")
	local tintFn: any = if socSvc then socSvc.applyHeraldryTintToShip else nil
	if owner and type(tintFn) == "function" then (tintFn :: (Player, Model) -> ())(owner, model) end
	local samplePos = if safeSpawnCF and safeSpawnCF.Position ~= nil then safeSpawnCF.Position else spawnCFrame.Position
	local wSample = SeaWeatherConfig.sampleWeatherAt(samplePos, Workspace:GetServerTimeNow())
	BoatBoardingAndCombat.applyDockedHullCollisionGroup(model, wSample.inSafeHarbor)
	model.Parent = ensureBoatsFolder()

	pcall(function()
		model.Destroying:Connect(function()
			local ownerId = tonumber(model:GetAttribute("OwnerUserId")) or 0
			if ownerId ~= 0 then
				local cargoSvc = lazyService("NavalCargoAndScrollService")
				if cargoSvc and type(cargoSvc.onBoatDestroyedOrRecalled) == "function" then pcall(cargoSvc.onBoatDestroyedOrRecalled, ownerId, model, if model:GetAttribute("Sinking") == true then "sunk" else "recalled") end
			end
			cleanupBoatState(model)
			for i = #activeBoats, 1, -1 do
				if activeBoats[i] == model then table.remove(activeBoats, i) end
			end
		end)
	end)

	local spawnedHull = model.PrimaryPart
	if spawnedHull then
		local mass = math.max(1, spawnedHull.AssemblyMass)
		local lv = spawnedHull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
		if lv then lv.MaxForce = math.max(360000, mass * 140) end
		local align = spawnedHull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
		if align then align.MaxTorque = math.max(260000, mass * 240) end
	end

	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("ProximityPrompt") then
			if inst.Name == "FireCannonPrompt" then
				inst.Triggered:Connect(function(player: Player)
					local barrel = inst.Parent :: BasePart?
					local primary = model.PrimaryPart
					if not barrel or not primary then return end
					local turretId = (barrel:GetAttribute("TurretArchetype") :: string?) or "OperaCulverin"
					local tDef = NavalVesselRegistry.getTurret(turretId)
					local haste = if BoatBoardingAndCombat.isPlayerInGunnerSeat(player, model) then 0.75 else 1.0
					local cdSvc = lazyService("AbilityCooldownService")
					local beginUseFn: any = if cdSvc then cdSvc.beginUse else nil
					local commitFn: any = if cdSvc then cdSvc.commitPostUse else nil
					if type(beginUseFn) == "function" and type(commitFn) == "function" then
						if not (beginUseFn :: (Player, string) -> boolean)(player, "Naval_FireTurret") then return end
						(commitFn :: (Player, string, number) -> ())(player, "Naval_FireTurret", tDef.cooldownSec * haste)
					else
						local now = os.clock()
						if (now - (cannonCooldowns[player.UserId] or 0)) < (tDef.cooldownSec * haste) then return end
						cannonCooldowns[player.UserId] = now
					end
					local side = (barrel:GetAttribute("CannonSide") :: number?) or 0
					local dir = if side ~= 0 then (primary.CFrame.RightVector * side + Vector3.new(0, 0.12, 0)).Unit else (primary.CFrame.LookVector + Vector3.new(0, 0.12, 0)).Unit
					BoatBoardingAndCombat.launchTurretProjectile(
						player,
						barrel.Position + dir * 2.4,
						dir,
						model,
						turretId,
						(model:GetAttribute("AmmoType") :: string?) or "Iron",
						activeBoats,
						damagedModels,
						getSession,
						BoatService.applyHullDamage
					)
				end)
			elseif inst.Name == "BoatRepairPrompt" then
				inst.Triggered:Connect(function(player: Player) BoatBoardingAndCombat.handleRepair(player, model, damagedModels, notify) end)
			end
		end
	end

	table.insert(activeBoats, model)
	return model
end

function BoatService.spawnOwnedBoat(player: Player, boatId: string, islandId: string): (boolean, string)
	local cleanId = cleanStr(boatId, 64)
	if not cleanId then return false, "Invalid vessel ID." end
	local session = getSession(player)
	if not session or not session.profile then return false, "Profile unavailable." end
	local vessel = NavalVesselRegistry.get(cleanId)
	session.profile.ownedBoats = session.profile.ownedBoats or { Ship_Dinghy = true }
	session.profile.ownedBoats.Ship_Dinghy = true

	if not session.profile.ownedBoats[vessel.id] then
		notify(player, string.format("Unlock %s first before launching!", vessel.name), Color3.fromRGB(214, 152, 76))
		return false, "Not owned"
	end

	local rem = SINK_RESPAWN_COOLDOWN_SEC - (os.clock() - (session.lastShipSinkTime or 0))
	if rem > 0 then
		notify(player, string.format("Dock recall recharging (%.1fs after sink)!", rem), Color3.fromRGB(214, 152, 76))
		return false, "Sink cooldown"
	end

	-- 5.0s OOC recall lock so players cannot recall damaged hulls mid-combat
	for _, b in ipairs(activeBoats) do
		if b.Parent and b:GetAttribute("OwnerUserId") == player.UserId and b:GetAttribute("Sinking") ~= true then
			local lastDmg = (b:GetAttribute("LastDamageTick") :: number?) or 0
			local combatRem = RECALL_COMBAT_LOCK_SEC - (os.clock() - lastDmg)
			if lastDmg > 0 and combatRem > 0 then
				notify(player, string.format("Cannot recall vessel in combat (wait %.1fs out of combat)!", combatRem), Color3.fromRGB(214, 152, 76))
				return false, "Combat lock"
			end
		end
	end

	local isl = Islands.getById(islandId) or Islands.getByIndex(1)
	if not isl then return false, "Invalid dock" end
	BoatService.spawnBoat(vessel.id, CFrame.new(Islands.getBoatSpawnPosition(isl)), player)
	notify(player, string.format("Launched %s (0 V| Recall) at %s!", vessel.name, isl.name), Color3.fromRGB(108, 206, 214))
	syncPlayer(player)
	return true, "Launched " .. vessel.id
end

function BoatService.getActiveBoats(): { Model } return activeBoats end

local function handleFireSalvo(player: Player, aimDir: Vector3?, sideFilter: string?)
	if BoatBoardingAndCombat.isSwimmingNonMorphLocked(player) then return end
	local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
	if not boat or not boat.PrimaryPart or boat:GetAttribute("Sinking") == true then return end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	if not vessel.isArmed or #vessel.turrets == 0 then
		notify(player, vessel.name .. " is unarmed!", Color3.fromRGB(214, 176, 98))
		return
	end
	local haste = if BoatBoardingAndCombat.isPlayerInGunnerSeat(player, boat) then 0.75 else 1.0
	local cdSvc = lazyService("AbilityCooldownService")
	local effSalvoCd = 1.25 * haste
	local beginUseFn: any = if cdSvc then cdSvc.beginUse else nil
	local commitFn: any = if cdSvc then cdSvc.commitPostUse else nil
	if type(beginUseFn) == "function" then
		if not (beginUseFn :: (Player, string) -> boolean)(player, "Naval_FireSalvo") then return end
	else
		local now = os.clock()
		if (now - (cannonCooldowns[player.UserId] or 0)) < effSalvoCd then return end
		cannonCooldowns[player.UserId] = now
	end
	local selectedTurrets: { any } = {}
	if sideFilter == "Bow" or sideFilter == "Port" or sideFilter == "Starboard" then
		for _, spec in ipairs(vessel.turrets) do
			local sign = spec.sideSign or 0
			if (sideFilter == "Bow" and sign == 0) or (sideFilter == "Port" and sign < 0) or (sideFilter == "Starboard" and sign > 0) then table.insert(selectedTurrets, spec) end
		end
	end
	if #selectedTurrets == 0 then selectedTurrets = vessel.turrets end
	local ammo = (boat:GetAttribute("AmmoType") :: string?) or "Iron"
	local baseDir = if aimDir and isFinite(aimDir.X) and isFinite(aimDir.Y) and isFinite(aimDir.Z) and aimDir.Magnitude > 0.01 then aimDir.Unit else boat.PrimaryPart.CFrame.LookVector
	local salvoCount = math.min(4, #selectedTurrets)

	for i = 1, salvoCount do
		local spec = selectedTurrets[i]
		task.delay((i - 1) * 0.08, function()
			if boat.Parent and boat.PrimaryPart and boat:GetAttribute("Sinking") ~= true then
				local origin = boat.PrimaryPart.CFrame:PointToWorldSpace(spec.localOffset) + baseDir * 3.0
				BoatBoardingAndCombat.launchTurretProjectile(player, origin, baseDir, boat, spec.archetype, ammo, activeBoats, damagedModels, getSession, BoatService.applyHullDamage)
			end
		end)
	end
	if type(commitFn) == "function" then
		local cFn = commitFn :: (Player, string, number) -> ()
		task.delay(math.max(0, (salvoCount - 1) * 0.08), function()
			if player.Parent then cFn(player, "Naval_FireSalvo", effSalvoCd) end
		end)
	end
end

local function handleFireTurret(player: Player, turretIndex: number, aimDir: Vector3?)
	if BoatBoardingAndCombat.isSwimmingNonMorphLocked(player) then return end
	local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
	if not boat or not boat.PrimaryPart or boat:GetAttribute("Sinking") == true then return end
	local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
	if not vessel.isArmed or #vessel.turrets == 0 then return end
	local spec = vessel.turrets[math.clamp(turretIndex, 1, #vessel.turrets)]
	local tDef = NavalVesselRegistry.getTurret(spec.archetype)
	local haste = if BoatBoardingAndCombat.isPlayerInGunnerSeat(player, boat) then 0.75 else 1.0
	local cdSvc = lazyService("AbilityCooldownService")
	local beginUseFn: any = if cdSvc then cdSvc.beginUse else nil
	local commitFn: any = if cdSvc then cdSvc.commitPostUse else nil
	if type(beginUseFn) == "function" and type(commitFn) == "function" then
		if not (beginUseFn :: (Player, string) -> boolean)(player, "Naval_FireTurret") then return end
		(commitFn :: (Player, string, number) -> ())(player, "Naval_FireTurret", tDef.cooldownSec * haste)
	else
		local now = os.clock()
		if (now - (cannonCooldowns[player.UserId] or 0)) < (tDef.cooldownSec * haste) then return end
		cannonCooldowns[player.UserId] = now
	end
	local dir = if aimDir and isFinite(aimDir.X) and isFinite(aimDir.Y) and isFinite(aimDir.Z) and aimDir.Magnitude > 0.01 then aimDir.Unit else boat.PrimaryPart.CFrame.LookVector
	local origin = boat.PrimaryPart.CFrame:PointToWorldSpace(spec.localOffset) + dir * 2.8
	BoatBoardingAndCombat.launchTurretProjectile(player, origin, dir, boat, spec.archetype, (boat:GetAttribute("AmmoType") :: string?) or "Iron", activeBoats, damagedModels, getSession, BoatService.applyHullDamage)
end

local function handleNavalAction(player: Player, payload: any)
	if not checkRate("NavalAction", player.UserId, 16, 1.0) then return end
	if typeof(payload) == "buffer" then
		if not assertBinaryBuf(payload, BinaryPacketCodec.TURRET_FIRE_SIZE or 24) then return end
		local pkt = BinaryPacketCodec.unpackTurretFire(payload)
		if pkt and isFinite(pkt.aimX) and isFinite(pkt.aimY) and isFinite(pkt.aimZ) then
			local tIdx = intInRange(pkt.turretIdx, 1, 32)
			if tIdx then handleFireTurret(player, tIdx, Vector3.new(pkt.aimX, pkt.aimY, pkt.aimZ)) end
		end
		return
	end
	if not safeTable(payload) then return end
	local action = cleanStr(payload.action, 32)
	if not action then return end
	local session = getSession(player)
	if not session or not session.profile then return end

	if action == "BuyBoat" then
		local boatId = cleanStr(payload.boatId, 64)
		if not boatId then return end
		local ok = BoatService.buyVessel(player, boatId)
		if ok then
			local islId = cleanStr(payload.islandId, 64)
			if islId then BoatService.spawnOwnedBoat(player, boatId, islId) end
		end
	elseif action == "SpawnBoat" then
		local boatId = cleanStr(payload.boatId, 64)
		if not boatId then return end
		BoatService.spawnOwnedBoat(player, boatId, cleanStr(payload.islandId, 64) or "north_docks")
	elseif action == "SwitchAmmo" then
		local reqAmmo = cleanStr(payload.ammoType, 16)
		local nextAmmo = if reqAmmo == "Iron" or reqAmmo == "Chain" or reqAmmo == "Grape" then reqAmmo else NavalVesselRegistry.nextAmmo(session.profile.selectedAmmoType)
		session.profile.selectedAmmoType = nextAmmo
		session.dirty = true
		local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if boat then boat:SetAttribute("AmmoType", nextAmmo) end
		local spec = NavalVesselRegistry.getAmmo(nextAmmo)
		notify(player, string.format("Ammo: %s — %s", spec.name, spec.desc), spec.accentColor)
		syncPlayer(player)
	elseif action == "SetCruiseMode" then
		local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if boat then
			local mode = if payload.mode ~= nil and isFinite(payload.mode) then GamepadComfortConfig.sanitizeCruiseMode(payload.mode) else GamepadComfortConfig.nextCruiseMode(tonumber(boat:GetAttribute("CruiseThrottle")) or 0)
			boat:SetAttribute("CruiseThrottle", mode)
			notify(player, GamepadComfortConfig.CRUISE_LABELS[mode] or "CRUISE: OFF", Color3.fromRGB(214, 186, 98))
		end
	elseif action == "FireSalvo" then
		handleFireSalvo(player, if typeof(payload.aimDir) == "Vector3" then payload.aimDir else nil, cleanStr(payload.sideFilter, 16))
	elseif action == "FireTurret" then
		local tIdx = intInRange(payload.turretIndex or 1, 1, 32)
		if tIdx then handleFireTurret(player, tIdx, if typeof(payload.aimDir) == "Vector3" then payload.aimDir else nil) end
	elseif action == "RepairHull" then
		local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if boat then BoatBoardingAndCombat.handleRepair(player, boat, damagedModels, notify) end
	elseif action == "ClaimPatchKit" then
		BoatService.claimTimberPatchKit(player)
	elseif action == "DeckhandPatch" then
		local targetBoat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if targetBoat then BoatService.deckhandPatchPlank(player, targetBoat) end
	elseif action == "ActivatePhaseSlip" then
		local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if not boat then return end
		local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
		if not vessel.hasPhaseSlip then return end
		local now = os.clock()
		local cdSvc = lazyService("AbilityCooldownService")
		local beginUseFn: any = if cdSvc then cdSvc.beginUse else nil
		local canStartFn: any = if cdSvc then cdSvc.canStart else nil
		local commitFn: any = if cdSvc then cdSvc.commitPostUse else nil
		if type(beginUseFn) == "function" and type(canStartFn) == "function" and type(commitFn) == "function" then
			local allowed, rem = (canStartFn :: (Player, string) -> (boolean, number))(player, "Naval_PhaseSlip")
			if not allowed then
				if rem > 0 then notify(player, string.format("Wake Phase-Slip recharging (%.1fs)!", rem), Color3.fromRGB(172, 148, 214)) end
				return
			end
			local bFn = beginUseFn :: (Player, string) -> boolean
			local cFn = commitFn :: (Player, string, number) -> ()
			bFn(player, "Naval_PhaseSlip")
			cFn(player, "Naval_PhaseSlip", PHASE_SLIP_COOLDOWN_SEC)
		else
			local readyAt = phaseSlipCooldowns[player.UserId] or 0
			if now < readyAt then
				notify(player, string.format("Wake Phase-Slip recharging (%.1fs)!", readyAt - now), Color3.fromRGB(172, 148, 214))
				return
			end
			phaseSlipCooldowns[player.UserId] = now + PHASE_SLIP_COOLDOWN_SEC
		end
		boat:SetAttribute("PhaseSlipUntil", now + PHASE_SLIP_DURATION_SEC)
		notify(player, "MIST-VEIL WAKE PHASE-SLIP ACTIVE (2.5s hull immunity)!", Color3.fromRGB(172, 148, 214))
	end
end

local function handleTurretAimUnreliable(player: Player, payload: any)
	if not checkUnrelRate("TurretAimUnreliable", player.UserId, 20) then return end
	if not assertBinaryBuf(payload, BinaryPacketCodec.TURRET_FIRE_SIZE or 24) then return end
	local pkt = BinaryPacketCodec.unpackTurretFire(payload)
	if not pkt or not isFinite(pkt.aimX) or not isFinite(pkt.aimY) or not isFinite(pkt.aimZ) then return end
	local tIdx = intInRange(pkt.turretIdx, 1, 32)
	if not tIdx then return end
	local aimDir = Vector3.new(pkt.aimX, pkt.aimY, pkt.aimZ)
	if pkt.ammoType == 15 then
		local boat = BoatBoardingAndCombat.getSeatedOrNearbyBoat(player, activeBoats)
		if boat and boat:GetAttribute("Sinking") ~= true then boat:SetAttribute("LastTurretAimDir", aimDir) end
		return
	end
	handleFireTurret(player, tIdx, aimDir)
end

function BoatService.init(sessionGetter: ((Player) -> any)?)
	if initialized then return end
	initialized = true
	getSessionFn = sessionGetter
	ensureBoatsFolder()
	pcall(function() ParallelWorkerPool.init() end)
	pcall(function()
		Players.PlayerRemoving:Connect(function(player: Player) cleanupPlayerState(player.UserId) end)
	end)

	Remotes.getEvent("NavalAction").OnServerEvent:Connect(handleNavalAction)
	local getUnrelFn = (Remotes :: any).getUnreliableEvent
	if type(getUnrelFn) == "function" then
		local okUnrel, unrelEv = pcall(getUnrelFn, "TurretAimUnreliable")
		if okUnrel and unrelEv and unrelEv.OnServerEvent then unrelEv.OnServerEvent:Connect(handleTurretAimUnreliable) end
	end

	Remotes.getEvent("FireCannon").OnServerEvent:Connect(function(player: Player, boatModel: any, aimDir: any)
		if not checkRate("FireCannon", player.UserId, 10, 1.0) then return end
		if typeof(boatModel) ~= "Instance" or not (boatModel :: Instance):IsA("Model") then return end
		handleFireSalvo(player, if typeof(aimDir) == "Vector3" then aimDir else nil)
	end)

	Remotes.getEvent("BoatRepair").OnServerEvent:Connect(function(player: Player, boatModel: any)
		if not checkRate("BoatRepair", player.UserId, 4, 1.0) then return end
		if typeof(boatModel) ~= "Instance" or not (boatModel :: Instance):IsA("Model") then return end
		local boat = boatModel :: Model
		local hull = boat.PrimaryPart
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hull or not hrp or (hrp.Position - hull.Position).Magnitude > 52 then return end
		BoatBoardingAndCombat.handleRepair(player, boat, damagedModels, notify)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local safeDt = math.clamp(dt, 0.001, 0.1)
		local t = Workspace:GetServerTimeNow()
		local isNight = Workspace:GetAttribute("IsNight") == true
		local clockNow = os.clock()

		for m, tickAt in pairs(damagedModels) do
			if not m.Parent or (clockNow - tickAt) > 120 then damagedModels[m] = nil end
		end

		local buoyancySpecs: { ParallelWorkerPool.ShipBuoyancySpec } = {}
		local liveEntries: { { boat: Model, hull: BasePart, vessel: any, weather: any, isCrystal: boolean } } = {}
		for i = #activeBoats, 1, -1 do
			local boat = activeBoats[i]
			local hull = boat.PrimaryPart
			if not boat.Parent or not hull then
				cleanupBoatState(boat)
				table.remove(activeBoats, i)
				continue
			end
			if boat:GetAttribute("Sinking") == true then continue end
			local vessel = NavalVesselRegistry.get((boat:GetAttribute("BoatTierId") :: string?) or "Ship_Dinghy")
			local isCrystal = vessel.hasSkyTrenchCrystal
			local weather = SeaWeatherConfig.sampleWeatherAt(hull.Position, t)
			table.insert(buoyancySpecs, {
				id = boat,
				cf = hull.CFrame,
				halfL = vessel.hullLength * 0.44,
				halfW = math.max(2.6, vessel.hullBeam * 0.46),
				serverTime = t,
				maxTiltRad = math.rad(if isCrystal then 3.5 else 12),
				swellMult = weather.cell.swellMult,
			})
			table.insert(liveEntries, { boat = boat, hull = hull, vessel = vessel, weather = weather, isCrystal = isCrystal })
		end

		local buoyancyResults = ParallelWorkerPool.runBatchBuoyancy(buoyancySpecs)

		for idx = 1, #liveEntries do
			local entry = liveEntries[idx]
			local boat, hull, vessel, weather, isCrystal = entry.boat, entry.hull, entry.vessel, entry.weather, entry.isCrystal
			local bRes = buoyancyResults[idx]
			local avgY = if bRes then bRes.avgY else Islands.OCEAN_Y
			local pitch = if bRes then bRes.pitch else 0
			local roll = if bRes then bRes.roll else 0

			-- Safe-zone DockedHull collision group sync
			local desiredGroup = if weather.inSafeHarbor then BoatBoardingAndCombat.DOCKED_HULL_GROUP else "Default"
			if boat:GetAttribute("CollisionGroupState") ~= desiredGroup then BoatBoardingAndCombat.applyDockedHullCollisionGroup(boat, weather.inSafeHarbor) end

			local hp = (boat:GetAttribute("HullHp") :: number?) or vessel.maxHullHp
			local maxHp = (boat:GetAttribute("MaxHullHp") :: number?) or vessel.maxHullHp
			local lastDmg = (boat:GetAttribute("LastDamageTick") :: number?) or 0
			if vessel.oocRegenPctPerSec > 0 and (clockNow - lastDmg) >= REPAIR_OUT_OF_COMBAT_SEC and hp < maxHp then
				local healed = math.min(maxHp, hp + maxHp * vessel.oocRegenPctPerSec * safeDt)
				boat:SetAttribute("HullHp", healed)
				BoatBoardingAndCombat.updateHullBillboard(boat, healed, maxHp, vessel.name)
				hp = healed
			end

			local cf = hull.CFrame
			local lv = hull:FindFirstChild("BuoyancyVelocity") :: LinearVelocity?
			local align = hull:FindFirstChild("BuoyancyAlign") :: AlignOrientation?
			local helm = boat:FindFirstChild("HelmSeat") :: VehicleSeat?

			local forwardSpeed, steer, throttle = 0, 0, 0
			local driver: Player? = nil
			if helm then
				local occ = helm.Occupant
				local occParent = occ and occ.Parent
				if occParent and occParent:IsA("Model") then driver = Players:GetPlayerFromCharacter(occParent) end
				throttle = helm.ThrottleFloat
				local cruise = tonumber(boat:GetAttribute("CruiseThrottle")) or 0
				if not driver or throttle < -0.15 then
					if cruise ~= 0 then
						boat:SetAttribute("CruiseThrottle", 0)
						cruise = 0
					end
				elseif cruise > 0 and math.abs(throttle) <= 0.1 then
					throttle = cruise
				end
				local equipSpd = (boat:GetAttribute("ShipSpeedMult") :: number?) or 1.0
				local nightMult = if isNight then (1.0 + vessel.nightSpeedBonus) else 1.0
				local stormBonusMod = (boat:GetAttribute("StormSpeedBonusMod") :: number?) or 0
				local stormMult = if weather.cell.swellMult >= 1.35 then (1.0 + vessel.stormSpeedBonus + stormBonusMod) else 1.0
				local slowMult = if clockNow < ((boat:GetAttribute("RudderSlowUntil") :: number?) or 0) then 0.60 else 1.0
				forwardSpeed = throttle * vessel.speed * equipSpd * nightMult * stormMult * slowMult
				steer = -helm.SteerFloat * 1.5 * vessel.rudderAgilityMult
			end

			-- Wake repulsion (> 65% speed & > 40% HP) against nearby active vessels
			local speedRatio = math.abs(forwardSpeed) / math.max(1.0, vessel.speed)
			local hpRatio = hp / math.max(1.0, maxHp)
			if speedRatio > BoatBoardingAndCombat.WAKE_SPEED_RATIO_THRESHOLD and hpRatio > BoatBoardingAndCombat.WAKE_HP_RATIO_THRESHOLD then
				for j = 1, #liveEntries do
					if j ~= idx then BoatBoardingAndCombat.applyWakeRepulsion(boat, liveEntries[j].boat, speedRatio, hpRatio) end
				end
			end

			if driver ~= lastDriver[boat] then
				local prevDriver = lastDriver[boat]
				lastDriver[boat] = driver
				if driver then
					local podSvc = lazyService("HerbPodAndAwakeningService")
					if podSvc and type(podSvc.enforceSafeZonePodGuard) == "function" then pcall(podSvc.enforceSafeZonePodGuard, driver, "boat_seat") end
				end
				if prevDriver and not driver and waterfallActiveBoats[boat] then resetWaterfallOrientation(boat, true) end
				if not hull.Anchored then pcall(function() hull:SetNetworkOwner(driver) end) end
			end

			local _, yaw, _ = cf:ToOrientation()
			local nextYaw = yaw + steer * safeDt

			local inWaterfall, wfAlpha, _wfPos, wfTan = GerstnerWaveField.evaluateWaterfallSpline(hull.Position)
			if inWaterfall and driver and math.abs(throttle) > 0.1 then
				waterfallActiveBoats[boat] = true
				boat:SetAttribute("InWaterfallClimb", true)
				local climbDir = if throttle > 0 then 1 else -1
				local climbSpeed = math.max(36, math.abs(forwardSpeed) * 0.65)
				if align then
					local climbPitch = math.rad(if climbDir > 0 then (68 - wfAlpha * 18) else -48)
					align.CFrame = CFrame.Angles(0, nextYaw, 0) * CFrame.Angles(climbPitch, 0, 0)
				end
				if lv then lv.VectorVelocity = wfTan * (climbSpeed * climbDir) end
				continue
			elseif waterfallActiveBoats[boat] then
				resetWaterfallOrientation(boat, not driver)
			end

			local hydroLift = if vessel.hullStyle == "ClockworkHydroVane" and math.abs(forwardSpeed) > 40 then 1.1 else 0
			local targetY = avgY + 1.4 + vessel.hoverOffset + hydroLift
			if align then align.CFrame = CFrame.Angles(0, nextYaw, 0) * CFrame.Angles(pitch, 0, roll) end
			if lv then
				local look = CFrame.Angles(0, nextYaw, 0).LookVector
				local vy = math.clamp((targetY - hull.Position.Y) * 6.5, -28, 28)
				local driftVel = Vector3.zero
				if not isCrystal then
					local attr = boat:GetAttribute("CurrentDriftVel")
					if typeof(attr) == "Vector3" then driftVel = attr end
					local crosswindDragMult = (boat:GetAttribute("CrosswindDragMult") :: number?) or 1.0
					driftVel += weather.crosswindVec * (0.45 * crosswindDragMult)
				end
				lv.VectorVelocity = Vector3.new(look.X * forwardSpeed + driftVel.X, vy, look.Z * forwardSpeed + driftVel.Z)
			end
		end
	end)
end

return BoatService
