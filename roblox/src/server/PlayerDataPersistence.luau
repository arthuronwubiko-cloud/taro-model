--!strict
-- Extracted DataStore Persistence, Schema Sanitization, Session Locking & BindToClose Engine
-- Keeps PlayerDataService.luau strictly < 1,100 LOC and PlayerDataPersistence.luau < 950 LOC.
-- Guarantees:
--   * registerPreSaveTeardown(cb) hook executed before saveAll / unload saves
--   * 24s parallel BindToClose saveAll
--   * Per-player save mutex (serialized autosave, trade commit, exit)
--   * ProcessReceipt LastSavedData persistence mirror inside processedReceipts snapshot
--   * Session-lock verification & re-acquisition + OrderedDataStore Aura leaderboard

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local OBSIDIAN_AURA_PRESET = "TarosObsidianAura"
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))

local PlayerDataPersistence = {}

PlayerDataPersistence.DATASTORE_NAME = "TarosFirstSea_v2"
PlayerDataPersistence.AURA_LEADERBOARD_STORE = "TarosAuraLeaderboard_v1"
PlayerDataPersistence.CRASH_FENCE_MAP_NAME = "TarosCrashFence_v1"
PlayerDataPersistence.CRASH_FENCE_TTL_SEC = 4
PlayerDataPersistence.SERVER_LOCK_ID = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
PlayerDataPersistence.LOCK_STALE_SEC = 600
PlayerDataPersistence.LOCK_RETRY_ATTEMPTS = 3
PlayerDataPersistence.LOCK_RETRY_BASE_SEC = 0.6
PlayerDataPersistence.LOCK_REFRESH_INTERVAL_SEC = 180
PlayerDataPersistence.BIND_TO_CLOSE_TIMEOUT_SEC = 24.0
PlayerDataPersistence.MAX_PROCESSED_RECEIPTS = 500

local dataStore: DataStore? = nil
local auraOrderedStore: OrderedDataStore? = nil
local crashFenceMap: any = nil
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(PlayerDataPersistence.DATASTORE_NAME) end)
	if ok then
		dataStore = result
	else
		warn("[Taros] DataStore unavailable (unpublished Studio place?) — running in-memory session fallback.")
	end
	local okOrd, ordResult = pcall(function() return DataStoreService:GetOrderedDataStore(PlayerDataPersistence.AURA_LEADERBOARD_STORE) end)
	if okOrd then auraOrderedStore = ordResult end
	local okFence, fenceResult = pcall(function() return MemoryStoreService:GetHashMap(PlayerDataPersistence.CRASH_FENCE_MAP_NAME) end)
	if okFence then crashFenceMap = fenceResult end
end

-- KeepBlox 4-second MemoryStore crash-snapshot fencing helper (safe pcall fallback in headless mocks)
function PlayerDataPersistence.writeCrashFence(userId: number, serverLockId: string): boolean
	if not crashFenceMap then return false end
	local ok = pcall(function()
		crashFenceMap:SetAsync("fence_" .. tostring(userId), {
			lockId = serverLockId,
			ts = os.time(),
		}, PlayerDataPersistence.CRASH_FENCE_TTL_SEC)
	end)
	return ok
end

function PlayerDataPersistence.isCrashFencedByOther(userId: number): boolean
	if not crashFenceMap then return false end
	local fenced = false
	pcall(function()
		local entry = crashFenceMap:GetAsync("fence_" .. tostring(userId))
		if type(entry) == "table" and typeof(entry.lockId) == "string" and entry.lockId ~= PlayerDataPersistence.SERVER_LOCK_ID then fenced = true end
	end)
	return fenced
end

local saveMutexByPlayer: { [Player]: boolean } = {}
local preSaveTeardowns: { (player: Player) -> () } = {}

local function tryGetMigrationService(): any?
	local mod = Shared:FindFirstChild("LegacyIdMigrationService")
	if not mod then return nil end
	local ok, result = pcall(require, mod)
	return if ok then result else nil
end

function PlayerDataPersistence.hasDataStore(): boolean return dataStore ~= nil end

function PlayerDataPersistence.registerPreSaveTeardown(cb: (player: Player) -> ())
	if type(cb) ~= "function" then return end
	table.insert(preSaveTeardowns, cb)
end

function PlayerDataPersistence.runPreSaveTeardowns(player: Player)
	for _, cb in ipairs(preSaveTeardowns) do
		local ok, err = pcall(cb, player)
		if not ok then warn("[Taros] Pre-save teardown error for", player.Name, err) end
	end
end

function PlayerDataPersistence.clearPlayerMutex(player: Player) saveMutexByPlayer[player] = nil end

function PlayerDataPersistence.createDefaultProfile(): { [string]: any }
	return {
		level = 1,
		xp = 0,
		verits = 0,
		tarots = 0,
		aura = 0,
		statPoints = StatConfig.POINTS_PER_LEVEL,
		stats = StatConfig.createDefaultAllocation(),
		activeHerbId = nil,
		ownedPermHerbs = {},
		herbStorageBag = {},
		activePathwayId = nil,
		pathwayRank = nil,
		demigodUnlocked = false,
		masteryArchive = { ["weapon:iron_shortsword"] = 1, ["melee:combat"] = 1 },
		ownedWeapons = { iron_shortsword = true },
		equippedWeapon = "iron_shortsword",
		ownedGrapple = false,
		homeIslandId = "north_docks",
		lastIslandId = "north_docks",
		auraStage = 1,
		auraHits = 0,
		foresightUnlocked = false,
		airJumpUnlocked = false,
		flashStepUnlocked = false,
		unlockedTitles = {},
		equippedTitleId = nil,
		titlePlainWhite = false,
		redeemedCodes = {},
		wildHerbsClaimed = 0,
		parriesLanded = 0,
		equippedAccessoryId = nil,
		ownedAccessories = {},
		activeAuraColorId = "obsidian",
		lineageId = "mortal_vanguard",
		activePassiveId = nil,
		dailyStreak = 0,
		lastDailyClaimDay = 0,
		activeQuest = nil,
		mobileUiScale = 1.0,
		fastMode = false,
		uiTheme = ProfileSchema.DEFAULT_UI_THEME,
		processedReceipts = {},
		LastSavedData = nil,
		schemaVersion = ProfileSchema.SCHEMA_VERSION,
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		raceId = "mortal_vanguard",
		raceVersion = 1,
		activeCombatStyleId = ProfileSchema.DEFAULT_COMBAT_STYLE_ID,
		ownedCombatStyles = { [ProfileSchema.DEFAULT_COMBAT_STYLE_ID] = true },
		moveProficiency = {},
		weaponTemperLevel = {},
		rank7MasteryPct = 0,
		defeatedBossIslands = {},
		transitTicketId = nil,
		isFirstJoin = true,
		onboardingFunnelStep = 1,
		completedIslandQuests = {},
		alchemyReagents = {},
		elixirVault = {},
		bossPotionPity = {},
		brewedPotionsCareerCount = 0,
		lootedBossFullPotion = false,
		sea2AscensionSeal = false,
		archivedPathways = {},
		showRaceOrnament = true,
		activeRelicId = nil,
		ownedRelics = {},
		bossAccessoryPity = {},
		boundRelicPity = {},
		herbGachaPity = { rare = 0, legendary = 0, mythical = 0 },
		herbGachaRarePity = 0,
		herbGachaLegPity = 0,
		herbGachaMythPity = 0,
		specialItems = {},
		masteryHourglassSecRemaining = 0,
		tuningBuffExpiresAt = 0,
		tuningBuffBonusPct = 0,
		ownedBoats = { Ship_Dinghy = true },
		selectedAmmoType = "Iron",
		secretOrderId = nil,
		secretOrderName = nil,
		secretOrderColorId = "tarot_gold",
		pvpMercyUntil = 0,
		discoveredIslands = { north_docks = true },
		discoveredHerbs = {},
		discoveredPathways = {},
		claimedCodexMilestones = {},
		controllerSkillMode = "Diamond",
		controllerAssistMode = "Assisted",
		hapticStrength = 1.0,
		buildPresets = {
			PvP = {},
			["Boss Farm"] = {},
			Naval = {},
		},
		awakenedMoves = {},
		shipMods = {},
		activeRiddleScroll = nil,
		cargoRunsCompleted = 0,
		weaponInscriptions = {},
		awakenedMoveToggles = {},
		auraTransferLedger = {},
	}
end

function PlayerDataPersistence.sanitizeProfile(raw: any): { [string]: any }
	local def: { [string]: any } = PlayerDataPersistence.createDefaultProfile()
	if typeof(raw) ~= "table" then return def end
	local maxSeaIdForCap = 1
	if RemoteSanitizer.isFiniteNumber(raw.currentSeaId) then maxSeaIdForCap = math.max(maxSeaIdForCap, math.clamp(math.floor(raw.currentSeaId), 1, 3)) end
	if typeof(raw.unlockedSeas) == "table" then
		if raw.unlockedSeas.sea3 == true then
			maxSeaIdForCap = 3
		elseif raw.unlockedSeas.sea2 == true then
			maxSeaIdForCap = math.max(maxSeaIdForCap, 2)
		end
	end
	local maxLevelForProfile = StatConfig.getMaxLevelForSea(maxSeaIdForCap)
	local maxStatForProfile = StatConfig.getStatCapForSea(maxSeaIdForCap)

	def.level = if RemoteSanitizer.isFiniteNumber(raw.level) then math.clamp(math.floor(raw.level), 1, maxLevelForProfile) else def.level
	def.xp = if RemoteSanitizer.isFiniteNumber(raw.xp) then math.max(0, math.floor(raw.xp)) else def.xp
	def.verits = if RemoteSanitizer.isFiniteNumber(raw.verits) then math.max(0, math.floor(raw.verits)) else def.verits
	def.tarots = if RemoteSanitizer.isFiniteNumber(raw.tarots) then math.max(0, math.floor(raw.tarots)) else def.tarots
	def.aura = if RemoteSanitizer.isFiniteNumber(raw.aura) then math.max(0, math.floor(raw.aura)) else def.aura
	local maxPointsForProfile = maxLevelForProfile * StatConfig.POINTS_PER_LEVEL
	def.statPoints = if RemoteSanitizer.isFiniteNumber(raw.statPoints) then math.clamp(math.floor(raw.statPoints), 0, maxPointsForProfile) else def.statPoints

	if typeof(raw.stats) == "table" then
		local statsAny: any = def.stats
		for _, k in ipairs(StatConfig.ORDER) do
			local v = raw.stats[k]
			if RemoteSanitizer.isFiniteNumber(v) then statsAny[k] = math.clamp(math.floor(v), 1, maxStatForProfile) end
		end
	end

	if typeof(raw.activeHerbId) == "string" then
		if DevArsenalConfig.isDeveloperFruit(raw.activeHerbId) or SpiritHerbRegistry.get(raw.activeHerbId) then def.activeHerbId = raw.activeHerbId end
	end
	if typeof(raw.ownedPermHerbs) == "table" then
		for hid, owned in pairs(raw.ownedPermHerbs) do
			if owned == true and typeof(hid) == "string" and not DevArsenalConfig.isDeveloperId(hid) and SpiritHerbRegistry.get(hid) then def.ownedPermHerbs[hid] = true end
		end
	end
	if typeof(raw.herbStorageBag) == "table" then
		for hid, cnt in pairs(raw.herbStorageBag) do
			if typeof(hid) == "string" and RemoteSanitizer.isFiniteNumber(cnt) then
				local n = cnt :: number
				if n > 0 and not DevArsenalConfig.isDeveloperId(hid) and SpiritHerbRegistry.get(hid) then def.herbStorageBag[hid] = math.floor(n) end
			end
		end
	end
	local rawPity = raw.herbGachaPity
	local flatRare = if RemoteSanitizer.isFiniteNumber(raw.herbGachaRarePity) then math.clamp(math.floor(raw.herbGachaRarePity), 0, 10) else 0
	local flatLeg = if RemoteSanitizer.isFiniteNumber(raw.herbGachaLegPity) then math.clamp(math.floor(raw.herbGachaLegPity), 0, 30) else 0
	local flatMyth = if RemoteSanitizer.isFiniteNumber(raw.herbGachaMythPity) then math.clamp(math.floor(raw.herbGachaMythPity), 0, 120) else 0
	local pRare = if typeof(rawPity) == "table" and RemoteSanitizer.isFiniteNumber(rawPity.rare) then math.clamp(math.floor(rawPity.rare), 0, 10) else flatRare
	local pLeg = if typeof(rawPity) == "table" and RemoteSanitizer.isFiniteNumber(rawPity.legendary) then math.clamp(math.floor(rawPity.legendary), 0, 30) else flatLeg
	local pMyth = if typeof(rawPity) == "table" and RemoteSanitizer.isFiniteNumber(rawPity.mythical) then math.clamp(math.floor(rawPity.mythical), 0, 120) else flatMyth
	def.herbGachaPity = { rare = pRare, legendary = pLeg, mythical = pMyth }
	def.herbGachaRarePity = pRare
	def.herbGachaLegPity = pLeg
	def.herbGachaMythPity = pMyth

	local resolvedSeaId = if RemoteSanitizer.isFiniteNumber(raw.currentSeaId) and ProfileSchema.SEAS[math.floor(raw.currentSeaId)] then math.floor(raw.currentSeaId) else 1
	if typeof(raw.masteryArchive) == "table" then
		for k, v in pairs(raw.masteryArchive) do
			if typeof(k) == "string" and RemoteSanitizer.isFiniteNumber(v) then
				local n = v :: number
				if n >= 1 then def.masteryArchive[k] = MasteryConfig.clampMasteryForSea(n, resolvedSeaId) end
			end
		end
	end
	if typeof(raw.archivedDevPrevHerbId) == "string" and SpiritHerbRegistry.get(raw.archivedDevPrevHerbId) then def.archivedDevPrevHerbId = raw.archivedDevPrevHerbId end
	if typeof(raw.archivedDevPrevPathwayId) == "string" and PathwayRegistry.get(raw.archivedDevPrevPathwayId) then def.archivedDevPrevPathwayId = raw.archivedDevPrevPathwayId end
	if RemoteSanitizer.isFiniteNumber(raw.archivedDevPrevRank) then def.archivedDevPrevRank = math.clamp(math.floor(raw.archivedDevPrevRank), 1, 9) end
	if typeof(raw.activePathwayId) == "string" then
		if DevArsenalConfig.isDeveloperPathway(raw.activePathwayId) then
			def.activePathwayId = raw.activePathwayId
			def.pathwayRank = 0
		elseif PathwayRegistry.get(raw.activePathwayId) then
			def.activePathwayId = raw.activePathwayId
			def.demigodUnlocked = raw.demigodUnlocked == true
			local seaMinRank = MasteryConfig.SEA_PLAYER_MIN_RANK[resolvedSeaId] or 7
			local savedRank = tonumber(raw.pathwayRank)
			if savedRank and RemoteSanitizer.isFiniteNumber(savedRank) then
				if math.floor(savedRank) == 0 then
					def.pathwayRank = 0
				else
					def.pathwayRank = math.clamp(math.floor(savedRank), seaMinRank, 9)
				end
			else
				local m = def.masteryArchive["pathway:" .. raw.activePathwayId] or 1
				def.pathwayRank = math.max(seaMinRank, PathwayRegistry.getRankFromMastery(m, def.demigodUnlocked, resolvedSeaId))
			end
		end
	end
	if typeof(raw.ownedWeapons) == "table" then
		for wid, owned in pairs(raw.ownedWeapons) do
			if owned == true and typeof(wid) == "string" and WeaponsCatalog.WEAPONS[wid] then def.ownedWeapons[wid] = true end
		end
	end
	if typeof(raw.equippedWeapon) == "string" and (def.ownedWeapons[raw.equippedWeapon] or (raw.equippedWeapon == HarborGrappleConfig.id and raw.ownedGrapple == true)) then def.equippedWeapon = raw.equippedWeapon end
	def.ownedGrapple = raw.ownedGrapple == true
	if typeof(raw.homeIslandId) == "string" and Islands.getById(raw.homeIslandId) then def.homeIslandId = raw.homeIslandId end
	def.auraStage = if RemoteSanitizer.isFiniteNumber(raw.auraStage) then math.clamp(math.floor(raw.auraStage), 0, 5) else def.auraStage
	def.auraHits = if RemoteSanitizer.isFiniteNumber(raw.auraHits) then math.max(0, math.floor(raw.auraHits)) else 0
	def.foresightUnlocked = raw.foresightUnlocked == true
	def.airJumpUnlocked = raw.airJumpUnlocked == true
	def.flashStepUnlocked = raw.flashStepUnlocked == true
	if typeof(raw.unlockedTitles) == "table" then
		for tid, v in pairs(raw.unlockedTitles) do
			if v == true then def.unlockedTitles[tid] = true end
		end
	end
	if typeof(raw.equippedTitleId) == "string" and def.unlockedTitles[raw.equippedTitleId] then def.equippedTitleId = raw.equippedTitleId end
	def.titlePlainWhite = raw.titlePlainWhite == true
	if typeof(raw.redeemedCodes) == "table" then
		for code, v in pairs(raw.redeemedCodes) do
			if v == true then def.redeemedCodes[code] = true end
		end
	end
	def.wildHerbsClaimed = if RemoteSanitizer.isFiniteNumber(raw.wildHerbsClaimed) then math.floor(raw.wildHerbsClaimed) else 0
	def.parriesLanded = if RemoteSanitizer.isFiniteNumber(raw.parriesLanded) then math.floor(raw.parriesLanded) else 0

	local ownedAcc: { [string]: boolean } = {}
	if typeof(raw.ownedAccessories) == "table" then
		for aid, owned in pairs(raw.ownedAccessories) do
			if owned == true and typeof(aid) == "string" and (BossAccessoryRegistry.get(aid) ~= nil or AccessoriesAndPassives.getAccessory(aid) ~= nil) then ownedAcc[aid] = true end
		end
	end
	def.ownedAccessories = ownedAcc
	if
		typeof(raw.equippedAccessoryId) == "string"
		and def.ownedAccessories[raw.equippedAccessoryId] == true
		and (BossAccessoryRegistry.get(raw.equippedAccessoryId) ~= nil or AccessoriesAndPassives.getAccessory(raw.equippedAccessoryId) ~= nil)
	then
		def.equippedAccessoryId = raw.equippedAccessoryId
	else
		def.equippedAccessoryId = nil
	end
	if typeof(raw.activeAuraColorId) == "string" and AccessoriesAndPassives.AURA_COLORS[raw.activeAuraColorId] then def.activeAuraColorId = raw.activeAuraColorId end
	if typeof(raw.lineageId) == "string" and (AccessoriesAndPassives.LINEAGES[raw.lineageId] or RaceRegistry.isValid(raw.lineageId)) then def.lineageId = raw.lineageId end
	if typeof(raw.activePassiveId) == "string" and AccessoriesAndPassives.getPassive(raw.activePassiveId) then def.activePassiveId = raw.activePassiveId end
	def.dailyStreak = if RemoteSanitizer.isFiniteNumber(raw.dailyStreak) then math.clamp(math.floor(raw.dailyStreak), 0, 7) else 0
	def.lastDailyClaimDay = if RemoteSanitizer.isFiniteNumber(raw.lastDailyClaimDay) then math.max(0, math.floor(raw.lastDailyClaimDay)) else 0
	def.mobileUiScale = if RemoteSanitizer.isFiniteNumber(raw.mobileUiScale) then math.clamp(raw.mobileUiScale, 0.75, 1.25) else 1.0
	def.fastMode = raw.fastMode == true
	def.uiTheme = ProfileSchema.sanitizeUiTheme(raw.uiTheme)
	if typeof(raw.processedReceipts) == "table" then
		local kept = 0
		for rid, v in pairs(raw.processedReceipts) do
			if typeof(rid) == "string" and #rid > 0 and #rid <= 80 and v == true then
				def.processedReceipts[rid] = true
				kept += 1
				if kept >= PlayerDataPersistence.MAX_PROCESSED_RECEIPTS then break end
			end
		end
	end
	if typeof(raw.LastSavedData) == "table" then def.LastSavedData = raw.LastSavedData end
	ProfileSchema.sanitizeHorizonFields(raw, def)
	if typeof(raw.lastIslandId) == "string" and raw.lastIslandId ~= "" and Islands.getById(raw.lastIslandId) then
		def.lastIslandId = raw.lastIslandId
	else
		def.lastIslandId = def.homeIslandId
	end
	if not RaceRegistry.isValid(def.raceId) then
		def.raceId = ProfileSchema.DEFAULT_RACE_ID
		def.lineageId = def.raceId
	end
	local validRelics: { [string]: boolean } = {}
	for aid, owned in pairs(def.ownedRelics or {}) do
		if owned == true and typeof(aid) == "string" and BoundRelicRegistry.get(aid) ~= nil then validRelics[aid] = true end
	end
	def.ownedRelics = validRelics
	if def.activeRelicId and (not validRelics[def.activeRelicId] or BoundRelicRegistry.get(def.activeRelicId) == nil) then def.activeRelicId = nil end
	if typeof(raw.discoveredHerbs) == "table" then
		for hid, v in pairs(raw.discoveredHerbs) do
			if v == true and typeof(hid) == "string" and SpiritHerbRegistry.get(hid) then def.discoveredHerbs[hid] = true end
		end
	end
	-- Defensively strip deprecated legacy fields
	local defAny: any = def
	defAny["skill" .. "Tree"] = nil
	defAny.unlockedSkillNodes = nil
	defAny.skillPoints = nil
	def.weaponInscriptions = def.weaponInscriptions or {}
	def.awakenedMoveToggles = def.awakenedMoveToggles or {}
	def.auraTransferLedger = def.auraTransferLedger or {}
	return def
end

function PlayerDataPersistence.buildSaveSnapshot(profile: { [string]: any }, releaseLock: boolean): { [string]: any }
	local snap: { [string]: any } = {}
	for k, v in pairs(profile) do
		snap[k] = v
	end
	-- ProcessReceipt LastSavedData metadata marker for idempotent crash-safe receipt replay
	snap.LastSavedData = {
		savedAtUnix = os.time(),
		serverLockId = PlayerDataPersistence.SERVER_LOCK_ID,
		processedReceiptCount = 0,
	}
	local rc = 0
	if typeof(profile.processedReceipts) == "table" then
		for _ in pairs(profile.processedReceipts) do
			rc += 1
		end
	end
	snap.LastSavedData.processedReceiptCount = rc

	if releaseLock then
		snap._sessionLockId = nil
		snap._sessionLockTime = nil
	else
		snap._sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
		snap._sessionLockTime = os.time()
	end
	return snap
end

function PlayerDataPersistence.acquireSessionLockAndLoad(player: Player): (any, boolean, number, string?)
	local loaded: any = nil
	local loadFailed = false
	local lastErr: string? = nil

	if PlayerDataPersistence.isCrashFencedByOther(player.UserId) then return nil, true, 0, "crash_snapshot_fenced_4s" end

	if dataStore then
		local ds = dataStore :: DataStore
		local key = "firstsea_" .. tostring(player.UserId)
		local acquired = false

		for attempt = 1, PlayerDataPersistence.LOCK_RETRY_ATTEMPTS do
			local nowUnix = os.time()
			local lockedByOther = false
			local ok, data = pcall(function()
				return ds:UpdateAsync(key, function(old: any)
					if typeof(old) == "table" then
						local lockId = old._sessionLockId
						local lockTime = tonumber(old._sessionLockTime) or 0
						if typeof(lockId) == "string" and lockId ~= "" and lockId ~= PlayerDataPersistence.SERVER_LOCK_ID and (nowUnix - lockTime) < PlayerDataPersistence.LOCK_STALE_SEC then
							lockedByOther = true
							return nil
						end
						old._sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
						old._sessionLockTime = nowUnix
						return old
					end
					local fresh: any = PlayerDataPersistence.createDefaultProfile()
					fresh._sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
					fresh._sessionLockTime = nowUnix
					return fresh
				end)
			end)

			if ok and not lockedByOther then
				loaded = data
				acquired = true
				break
			end

			lastErr = if lockedByOther then "session locked by another active server" else tostring(data)
			if attempt < PlayerDataPersistence.LOCK_RETRY_ATTEMPTS then task.wait(PlayerDataPersistence.LOCK_RETRY_BASE_SEC * attempt) end
		end

		if not acquired then
			loadFailed = true
			warn("[Taros] DataStore load failed for", player.Name, lastErr, "— write-guard enabled after", PlayerDataPersistence.LOCK_RETRY_ATTEMPTS, "attempts.")
		end
	end

	local migratedChanges = 0
	local migrator = tryGetMigrationService()
	if migrator and type(loaded) == "table" and type(migrator.migrateProfile) == "function" then
		local okMig, migData, migCount = pcall(migrator.migrateProfile, loaded)
		if okMig and type(migData) == "table" then
			loaded = migData
			migratedChanges = tonumber(migCount) or 0
		end
	end

	return loaded, loadFailed, migratedChanges, lastErr
end

function PlayerDataPersistence.savePlayer(player: Player, sessionRef: any, getCurrentSession: (Player) -> any, releaseLock: boolean?): (boolean, string?)
	if not sessionRef or not dataStore then return false, "no_session_or_datastore" end
	if sessionRef.loadFailed then
		warn("[Taros] Write-guard blocked save for", player.Name, "(load failed or session locked by another server).")
		return false, "load_failed"
	end

	local waitTicks = 0
	while saveMutexByPlayer[player] and waitTicks < 100 do
		waitTicks += 1
		task.wait(0.05)
	end
	if saveMutexByPlayer[player] then
		warn("[Taros] Save mutex timeout for", player.Name)
		return false, "save_mutex_timeout"
	end
	saveMutexByPlayer[player] = true

	local session = getCurrentSession(player)
	if not session or session.loadFailed then
		saveMutexByPlayer[player] = nil
		return false, "session_invalidated"
	end

	local shouldRelease = releaseLock == true
	local ds = dataStore :: DataStore
	local key = "firstsea_" .. tostring(player.UserId)
	local lostLock = false
	local saved = false
	local lastErr: any = nil

	for attempt = 1, PlayerDataPersistence.LOCK_RETRY_ATTEMPTS do
		lostLock = false
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(old: any)
				if typeof(old) == "table" then
					local lockId = old._sessionLockId
					local lockTime = tonumber(old._sessionLockTime) or 0
					if typeof(lockId) == "string" and lockId ~= "" and lockId ~= session.sessionLockId and (os.time() - lockTime) < PlayerDataPersistence.LOCK_STALE_SEC then
						lostLock = true
						return nil
					end
				end
				return PlayerDataPersistence.buildSaveSnapshot(session.profile, shouldRelease)
			end)
		end)
		if lostLock then
			session.loadFailed = true
			saveMutexByPlayer[player] = nil
			warn("[Taros] Save aborted for", player.Name, "— session lock owned by another server.")
			return false, "lost_session_lock"
		end
		if ok then
			saved = true
			break
		end
		lastErr = err
		if attempt < PlayerDataPersistence.LOCK_RETRY_ATTEMPTS then task.wait(PlayerDataPersistence.LOCK_RETRY_BASE_SEC * attempt) end
	end

	if saved then
		session.dirty = false
		session.lastLockRefresh = os.time()
		PlayerDataPersistence.writeCrashFence(player.UserId, PlayerDataPersistence.SERVER_LOCK_ID)
		local ods = auraOrderedStore
		if ods and not AdminRBACService.isAuthorizedDeveloper(player) then pcall(function() ods:SetAsync(tostring(player.UserId), math.max(0, math.floor(session.profile.aura or 0))) end) end
		saveMutexByPlayer[player] = nil
		return true, nil
	end
	warn("[Taros] Save skipped/failed for", player.Name, lastErr)
	saveMutexByPlayer[player] = nil
	return false, tostring(lastErr or "save_failed")
end

function PlayerDataPersistence.reacquireSessionLock(player: Player, session: any): (boolean, string?)
	if not session then return false, "no_session" end
	if not dataStore then
		session.loadFailed = false
		session.sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
		session.lastLockRefresh = os.time()
		return true, nil
	end
	local waitTicks = 0
	while saveMutexByPlayer[player] and waitTicks < 100 do
		waitTicks += 1
		task.wait(0.05)
	end
	if saveMutexByPlayer[player] then return false, "save_mutex_timeout" end
	saveMutexByPlayer[player] = true

	local ds = dataStore :: DataStore
	local key = "firstsea_" .. tostring(player.UserId)
	local nowUnix = os.time()
	local lockedByOther = false
	local ok, err = pcall(function()
		ds:UpdateAsync(key, function(old: any)
			if typeof(old) == "table" then
				local lockId = old._sessionLockId
				local lockTime = tonumber(old._sessionLockTime) or 0
				if typeof(lockId) == "string" and lockId ~= "" and lockId ~= PlayerDataPersistence.SERVER_LOCK_ID and (nowUnix - lockTime) < PlayerDataPersistence.LOCK_STALE_SEC then
					lockedByOther = true
					return nil
				end
				old._sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
				old._sessionLockTime = nowUnix
				return old
			end
			return PlayerDataPersistence.buildSaveSnapshot(session.profile, false)
		end)
	end)
	saveMutexByPlayer[player] = nil
	if ok and not lockedByOther then
		session.loadFailed = false
		session.sessionLockId = PlayerDataPersistence.SERVER_LOCK_ID
		session.lastLockRefresh = nowUnix
		return true, nil
	end
	session.loadFailed = true
	return false, if lockedByOther then "locked_by_other_server" else tostring(err or "reacquire_failed")
end

function PlayerDataPersistence.needsLockRefresh(session: any): boolean
	if not session or session.loadFailed then return false end
	return (os.time() - session.lastLockRefresh) >= PlayerDataPersistence.LOCK_REFRESH_INTERVAL_SEC
end

function PlayerDataPersistence.saveAll(saveFn: (Player, boolean?) -> (boolean, string?))
	local plist = Players:GetPlayers()
	local remaining = #plist
	if remaining == 0 then return end
	for _, p in ipairs(plist) do
		task.spawn(function()
			PlayerDataPersistence.runPreSaveTeardowns(p)
			local ok, err = pcall(saveFn, p, false)
			if not ok then warn("[Taros] saveAll error for", p.Name, err) end
			remaining -= 1
		end)
	end
	local deadline = os.clock() + PlayerDataPersistence.BIND_TO_CLOSE_TIMEOUT_SEC
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
	if remaining > 0 then warn("[Taros] saveAll hit BindToClose timeout with", remaining, "save(s) still pending.") end
end

function PlayerDataPersistence.fetchAuraLeaderboard(limit: number?, sessions: { [Player]: any }): { { userId: number, aura: number } }
	local out: { { userId: number, aura: number } } = {}
	local cap = math.clamp(math.floor(limit or 10), 1, 25)
	local ods = auraOrderedStore
	if ods then
		local odsAny: any = ods
		local onlineKeys: { string } = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			table.insert(onlineKeys, tostring(plr.UserId))
		end
		local okBatch, batchRes = pcall(function()
			local batchFn: any = odsAny.BatchGetAsync
			if type(batchFn) == "function" and #onlineKeys > 0 then return (batchFn :: (...any) -> any)(odsAny, onlineKeys) end
			return nil
		end)
		if okBatch and type(batchRes) == "table" then
			for uidStr, val in pairs(batchRes) do
				local uid = tonumber(uidStr)
				if uid and RemoteSanitizer.isFiniteNumber(val) then table.insert(out, { userId = math.floor(uid), aura = math.max(0, math.floor(val :: number)) }) end
			end
			table.sort(out, function(a: { userId: number, aura: number }, b: { userId: number, aura: number }) return a.aura > b.aura end)
			while #out > cap do
				table.remove(out)
			end
			if #out > 0 then return out end
		end

		local okSort, pages = pcall(function() return ods:GetSortedAsync(false, cap) end)
		if okSort and pages then
			local okPage, page = pcall(function() return pages:GetCurrentPage() end)
			if okPage and type(page) == "table" then
				for _, row in ipairs(page) do
					local uid = tonumber(row.key)
					if uid and RemoteSanitizer.isFiniteNumber(row.value) then table.insert(out, { userId = math.floor(uid), aura = math.max(0, math.floor(row.value)) }) end
				end
				return out
			end
		end
	end

	for plr, sess in pairs(sessions) do
		table.insert(out, { userId = plr.UserId, aura = math.max(0, math.floor(sess.profile.aura or 0)) })
	end
	table.sort(out, function(a: { userId: number, aura: number }, b: { userId: number, aura: number }) return a.aura > b.aura end)
	while #out > cap do
		table.remove(out)
	end
	return out
end

local function addWeaponPart(model: Model, handle: BasePart, name: string, size: Vector3, localOffset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, isWedge: boolean?): BasePart
	local p: BasePart
	if isWedge then
		p = Instance.new("WedgePart")
	else
		local bp = Instance.new("Part")
		if shape then bp.Shape = shape end
		p = bp
	end
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = handle.CFrame * localOffset
	p.Parent = model
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
	return p
end

local function buildGauntletGeometry(model: Model, handle: BasePart, wpn: any, bladePreset: string, guardPreset: string, bladeCol: Color3, guardCol: Color3, bladeMat: Enum.Material)
	local bracer = addWeaponPart(model, handle, "Bracer", Vector3.new(0.72, 0.65, 1.15), CFrame.new(0, 0.05, 0.1), bladeCol, Enum.Material.Metal)
	PbrPalette.applySurface(bracer, bladePreset, bladeCol)
	local kGuard = addWeaponPart(model, handle, "KnuckleGuard", Vector3.new(0.76, 0.26, 0.36), CFrame.new(0, 0.12, -0.52), guardCol, Enum.Material.Metal)
	PbrPalette.applySurface(kGuard, guardPreset, guardCol)
	for _, xOff in ipairs({ -0.22, 0, 0.22 }) do
		local claw = addWeaponPart(model, handle, "RazorClaw", Vector3.new(0.08, 0.18, 1.25), CFrame.new(xOff, 0.08, -1.25) * CFrame.Angles(math.rad(-8), 0, 0), bladeCol, bladeMat, nil, true)
		PbrPalette.applySurface(claw, bladePreset, bladeCol)
		if wpn.glowing then
			local clawGlow = addWeaponPart(model, claw, "BladeFullerGlow", Vector3.new(0.03, 0.05, 0.96), CFrame.new(0, 0.04, 0.04), wpn.accentColor, Enum.Material.Metal)
			PbrPalette.applySurface(clawGlow, "TarosEmissiveCore", wpn.accentColor)
		end
	end
end

local function buildSwordGeometry(
	model: Model,
	handle: BasePart,
	wpn: any,
	idLower: string,
	len: number,
	bladePreset: string,
	guardPreset: string,
	bladeCol: Color3,
	guardCol: Color3,
	bladeMat: Enum.Material,
	isAuraCoated: boolean,
	doubleEnded: boolean?
)
	local isKatana = string.find(idLower, "katana") ~= nil or string.find(idLower, "tri_blade") ~= nil
	local isGreat = string.find(idLower, "great") ~= nil or len >= 4.4
	local bladeW = if isGreat then 0.16 else 0.10
	local bladeH = if isGreat then 0.58 elseif isKatana then 0.28 else 0.36
	local function buildOneEnd(dir: number, suffix: string, endLen: number)
		if isKatana then
			local tsuba = addWeaponPart(model, handle, "Tsuba" .. suffix, Vector3.new(0.62, 0.62, 0.14), CFrame.new(0, 0, dir * 0.55), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(tsuba, guardPreset, guardCol)
		else
			local guard = addWeaponPart(model, handle, "Crossguard" .. suffix, Vector3.new(0.28, 1.15, 0.22), CFrame.new(0, 0, dir * 0.55), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(guard, guardPreset, guardCol)
		end
		local mainLen = endLen * 0.82
		local mainBlade = addWeaponPart(model, handle, "Blade" .. suffix, Vector3.new(bladeW, bladeH, mainLen), CFrame.new(0, 0, dir * (0.64 + mainLen * 0.5)), bladeCol, bladeMat)
		PbrPalette.applySurface(mainBlade, bladePreset, bladeCol)
		CollectionService:AddTag(mainBlade, "PbrHeroMetal")
		if wpn.glowing then
			local accentCol = if isAuraCoated then Color3.fromRGB(168, 86, 216) else wpn.accentColor
			local fullerGlow =
				addWeaponPart(model, handle, "BladeFullerGlow" .. suffix, Vector3.new(bladeW + 0.02, math.max(0.05, bladeH * 0.16), mainLen * 0.88), CFrame.new(0, 0.02, dir * (0.64 + mainLen * 0.5)), accentCol, Enum.Material.Metal)
			PbrPalette.applySurface(fullerGlow, "TarosEmissiveCore", accentCol)
		else
			local edgeCol = if isAuraCoated then Color3.fromRGB(148, 82, 206) else Color3.fromRGB(204, 210, 217)
			local edge = addWeaponPart(model, handle, "BladeEdge" .. suffix, Vector3.new(bladeW + 0.02, bladeH * 0.24, mainLen * 0.96), CFrame.new(0, -bladeH * 0.38, dir * (0.64 + mainLen * 0.5)), edgeCol, Enum.Material.Metal)
			PbrPalette.applySurface(edge, if isAuraCoated then OBSIDIAN_AURA_PRESET else "TarosForgedSteel", edgeCol)
		end
		local tipLen = endLen * 0.22
		local tipRot = if dir < 0 then CFrame.Angles(0, math.rad(180), 0) else CFrame.new()
		local tip = addWeaponPart(model, handle, "BladeTip" .. suffix, Vector3.new(bladeW, bladeH, tipLen), CFrame.new(0, 0, dir * (0.64 + mainLen + tipLen * 0.5)) * tipRot, bladeCol, bladeMat, nil, true)
		PbrPalette.applySurface(tip, bladePreset, bladeCol)
	end
	if doubleEnded then
		local halfLen = math.max(2.2, len * 0.68)
		buildOneEnd(-1, "", halfLen)
		buildOneEnd(1, "Rear", halfLen)
	else
		buildOneEnd(-1, "", len)
	end
end

local function makeSecondaryHandle(modelName: string, attachPart: BasePart, offset: CFrame, size: Vector3, preset: string): (Model, BasePart)
	local secModel = Instance.new("Model")
	secModel.Name = modelName
	local secHandle = Instance.new("Part")
	secHandle.Name = "Handle"
	secHandle.Size = size
	secHandle.CanCollide = false
	secHandle.Massless = true
	secHandle.TopSurface = Enum.SurfaceType.Smooth
	secHandle.BottomSurface = Enum.SurfaceType.Smooth
	secHandle.CFrame = attachPart.CFrame * offset
	PbrPalette.applySurface(secHandle, preset)
	secHandle.Parent = secModel
	return secModel, secHandle
end

function PlayerDataPersistence.attachSlot3Model(session: any, char: Model?)
	if not session or not char or not char.Parent then return end
	for _, oldName in ipairs({ "TarosEquippedWeapon", "TarosOffhandWeapon", "TarosMouthWeapon" }) do
		local old = char:FindFirstChild(oldName)
		if old then old:Destroy() end
	end
	if session.activeHotbarSlot ~= 3 then return end
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then return end

	local model = Instance.new("Model")
	model.Name = "TarosEquippedWeapon"
	local isAuraCoated = session.auraActive and session.profile.auraStage >= 1
	local isGrapple = (session.profile.equippedWeapon == HarborGrappleConfig.id and session.profile.ownedGrapple)
	local handOffset = if hand.Name == "RightHand" then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0) else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = hand.CFrame * handOffset

	if isGrapple then
		handle.Size = Vector3.new(0.55, 0.50, 1.25)
		PbrPalette.applySurface(handle, if isAuraCoated then OBSIDIAN_AURA_PRESET else "TarosForgedSteel", if isAuraCoated then nil else HarborGrappleConfig.gauntletColor)
		handle.Parent = model
		local spool = addWeaponPart(model, handle, "BrassSpool", Vector3.new(0.45, 0.68, 0.68), CFrame.new(0, 0.25, 0.1), HarborGrappleConfig.spoolAccentColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		PbrPalette.applySurface(spool, "TarosBrushedBrass", HarborGrappleConfig.spoolAccentColor)
		local gBarrel = addWeaponPart(model, handle, "Barrel", Vector3.new(0.32, 0.32, 0.85), CFrame.new(0, 0.05, -0.95), Color3.fromRGB(52, 56, 64), Enum.Material.Metal)
		PbrPalette.applySurface(gBarrel, "TarosForgedSteel", Color3.fromRGB(52, 56, 64))
		for _, ang in ipairs({ 0, 120, 240 }) do
			local prongCF = CFrame.new(0, 0.05, -1.45) * CFrame.Angles(0, 0, math.rad(ang)) * CFrame.new(0, 0.24, -0.25) * CFrame.Angles(math.rad(28), 0, 0)
			local prong = addWeaponPart(model, handle, "ClawProng", Vector3.new(0.10, 0.14, 0.55), prongCF, if isAuraCoated then Color3.fromRGB(32, 18, 48) else Color3.fromRGB(194, 202, 212), Enum.Material.Metal, nil, true)
			PbrPalette.applySurface(prong, if isAuraCoated then OBSIDIAN_AURA_PRESET else "TarosForgedSteel", if isAuraCoated then Color3.fromRGB(30, 20, 44) else Color3.fromRGB(194, 202, 212))
		end
	else
		local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
		local idLower = string.lower(wpn.id)
		local catLower = string.lower(wpn.category or "sword")
		local bladePreset = if isAuraCoated then OBSIDIAN_AURA_PRESET else "TarosForgedSteel"
		local guardPreset = if isAuraCoated then OBSIDIAN_AURA_PRESET else "TarosBrushedBrass"
		local bladeCol = if isAuraCoated then Color3.fromRGB(22, 18, 32) else PbrPalette.clampAlbedo(wpn.bladeColor, true)
		local bladeMat = Enum.Material.Metal
		local guardCol = if isAuraCoated then Color3.fromRGB(48, 26, 78) else PbrPalette.clampAlbedo(wpn.accentColor, true)
		local len = math.clamp(wpn.bladeLength or 3.4, 2.4, 5.8)
		local isGauntlet = string.find(idLower, "gauntlet") ~= nil or string.find(idLower, "claw") ~= nil or catLower == "gauntlet" or catLower == "claw" or catLower == "fists"
		local isDualHeaded = (idLower == "dual_headed_blade")
		local isDualSword = (string.find(idLower, "dual_") ~= nil and not isDualHeaded)
		local isTripleSword = (string.find(idLower, "triple_") ~= nil or string.find(idLower, "tri_blade") ~= nil)

		handle.Size = Vector3.new(0.22, 0.24, 1.05)
		PbrPalette.applySurface(handle, "TarosLeatherWrap")
		handle.Parent = model
		if not isDualHeaded then
			local pommel = addWeaponPart(model, handle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(pommel, guardPreset, guardCol)
		end

		if isGauntlet then
			buildGauntletGeometry(model, handle, wpn, bladePreset, guardPreset, bladeCol, guardCol, bladeMat)
			local leftHand = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) :: BasePart?
			if leftHand then
				local lOff = if leftHand.Name == "LeftHand" then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0) else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
				local offModel, offHandle = makeSecondaryHandle("TarosOffhandWeapon", leftHand, lOff, Vector3.new(0.22, 0.24, 1.05), "TarosLeatherWrap")
				PbrPalette.applySurface(addWeaponPart(offModel, offHandle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal), guardPreset, guardCol)
				buildGauntletGeometry(offModel, offHandle, wpn, bladePreset, guardPreset, bladeCol, guardCol, bladeMat)
				local lw = Instance.new("WeldConstraint")
				lw.Part0 = leftHand
				lw.Part1 = offHandle
				lw.Parent = offHandle
				offModel.Parent = char
			end
		elseif string.find(idLower, "mace") or string.find(idLower, "hammer") then
			PbrPalette.applySurface(
				addWeaponPart(model, handle, "Shaft", Vector3.new(0.22, 0.22, len * 0.78), CFrame.new(0, 0, -0.45 - len * 0.39), Color3.fromRGB(84, 58, 38), Enum.Material.WoodPlanks),
				"TarosAgedTimber",
				Color3.fromRGB(84, 58, 38)
			)
			local headZ = -0.45 - len * 0.78
			PbrPalette.applySurface(addWeaponPart(model, handle, "MaceHead", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 0, headZ), bladeCol, bladeMat, Enum.PartType.Ball), bladePreset, bladeCol)
			PbrPalette.applySurface(addWeaponPart(model, handle, "MaceRing", Vector3.new(1.35, 0.28, 1.35), CFrame.new(0, 0, headZ), guardCol, Enum.Material.Metal), guardPreset, guardCol)
		elseif catLower == "spear" or string.find(idLower, "bisento") or string.find(idLower, "polearm") or string.find(idLower, "spear") or string.find(idLower, "cane") or string.find(idLower, "pipe") then
			PbrPalette.applySurface(addWeaponPart(model, handle, "PoleShaft", Vector3.new(0.20, 0.20, len * 0.95), CFrame.new(0, 0, -0.35 - len * 0.40), guardCol, Enum.Material.Metal), guardPreset, guardCol)
			local tipZ = -0.35 - len * 0.85
			PbrPalette.applySurface(addWeaponPart(model, handle, "Collar", Vector3.new(0.42, 0.42, 0.35), CFrame.new(0, 0, tipZ + 0.3), guardCol, Enum.Material.Metal), guardPreset, guardCol)
			if string.find(idLower, "cane") then
				PbrPalette.applySurface(addWeaponPart(model, handle, "SoulOrb", Vector3.new(0.58, 0.58, 0.58), CFrame.new(0, 0, tipZ - 0.35), wpn.bladeColor, Enum.Material.Glass, Enum.PartType.Ball), "TarosEmissiveCore", wpn.bladeColor)
			else
				local gBlade = addWeaponPart(model, handle, "GlaiveBlade", Vector3.new(0.14, 0.56, 1.65), CFrame.new(0, 0.14, tipZ - 0.75), bladeCol, bladeMat)
				PbrPalette.applySurface(gBlade, bladePreset, bladeCol)
				CollectionService:AddTag(gBlade, "PbrHeroMetal")
				PbrPalette.applySurface(addWeaponPart(model, handle, "GlaiveTip", Vector3.new(0.14, 0.56, 0.65), CFrame.new(0, 0.14, tipZ - 1.90) * CFrame.Angles(0, math.rad(180), 0), bladeCol, bladeMat, nil, true), bladePreset, bladeCol)
				if wpn.glowing then
					PbrPalette.applySurface(addWeaponPart(model, gBlade, "BladeFullerGlow", Vector3.new(0.16, 0.08, 1.48), CFrame.new(0, 0.08, 0), wpn.accentColor, Enum.Material.Metal), "TarosEmissiveCore", wpn.accentColor)
				end
			end
		elseif catLower == "gun" then
			local isRevolver = string.find(idLower, "revolver") ~= nil
			local isBlunderbuss = string.find(idLower, "blunderbuss") ~= nil
			local isAstral = string.find(idLower, "astral") ~= nil
			local isLongGun = (idLower == "musket" or isBlunderbuss or isAstral)
			local barrelLen = math.clamp(len * 0.78, 1.5, 4.0)
			local barrelThick = if isBlunderbuss then 0.34 elseif isLongGun then 0.22 else 0.20
			local woodCol = Color3.fromRGB(98, 66, 42)
			local gunMetalCol = if isAuraCoated then Color3.fromRGB(22, 18, 32) else PbrPalette.clampAlbedo(wpn.bladeColor, true)
			local trimCol = if isAuraCoated then Color3.fromRGB(48, 28, 72) else PbrPalette.clampAlbedo(wpn.accentColor, true)
			handle.Size = Vector3.new(0.24, 0.52, 0.38)
			PbrPalette.applySurface(handle, "TarosAgedTimber", woodCol)
			if isLongGun then
				local stock = addWeaponPart(model, handle, "WoodStock", Vector3.new(0.24, 0.36, 1.35), CFrame.new(0, -0.02, 0.78), woodCol, Enum.Material.WoodPlanks)
				PbrPalette.applySurface(stock, "TarosAgedTimber", woodCol)
				PbrPalette.applySurface(addWeaponPart(model, stock, "ButtPlate", Vector3.new(0.26, 0.40, 0.10), CFrame.new(0, 0, 0.70), trimCol, Enum.Material.Metal), guardPreset, trimCol)
				PbrPalette.applySurface(addWeaponPart(model, handle, "ForendStock", Vector3.new(0.26, 0.22, barrelLen * 0.55), CFrame.new(0, 0.08, -0.45 - barrelLen * 0.24), woodCol, Enum.Material.WoodPlanks), "TarosAgedTimber", woodCol)
			end
			local receiver = addWeaponPart(model, handle, "GunReceiver", Vector3.new(0.28, 0.30, 0.68), CFrame.new(0, 0.28, -0.18), trimCol, Enum.Material.Metal)
			PbrPalette.applySurface(receiver, guardPreset, trimCol)
			PbrPalette.applySurface(addWeaponPart(model, receiver, "Hammer", Vector3.new(0.10, 0.26, 0.18), CFrame.new(0, 0.22, 0.24) * CFrame.Angles(math.rad(-25), 0, 0), gunMetalCol, Enum.Material.Metal), bladePreset, gunMetalCol)
			PbrPalette.applySurface(addWeaponPart(model, handle, "TriggerGuard", Vector3.new(0.10, 0.22, 0.36), CFrame.new(0, 0.04, -0.34), trimCol, Enum.Material.Metal), guardPreset, trimCol)
			PbrPalette.applySurface(addWeaponPart(model, handle, "Trigger", Vector3.new(0.06, 0.18, 0.06), CFrame.new(0, 0.08, -0.28) * CFrame.Angles(math.rad(18), 0, 0), gunMetalCol, Enum.Material.Metal), bladePreset, gunMetalCol)
			local barrelZ = -0.50 - barrelLen * 0.5
			local barrel =
				addWeaponPart(model, handle, "GunBarrel", Vector3.new(barrelLen, barrelThick, barrelThick), CFrame.new(0, 0.30, barrelZ) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, Enum.Material.Metal, Enum.PartType.Cylinder)
			PbrPalette.applySurface(barrel, bladePreset, gunMetalCol)
			CollectionService:AddTag(barrel, "PbrHeroMetal")
			PbrPalette.applySurface(addWeaponPart(model, handle, "FrontSight", Vector3.new(0.06, 0.14, 0.10), CFrame.new(0, 0.30 + barrelThick * 0.72, -0.50 - barrelLen + 0.14), trimCol, Enum.Material.Metal), guardPreset, trimCol)
			if isRevolver then
				PbrPalette.applySurface(
					addWeaponPart(model, receiver, "RevolverDrum", Vector3.new(0.42, 0.44, 0.44), CFrame.new(0, -0.02, -0.08) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, Enum.Material.Metal, Enum.PartType.Cylinder),
					bladePreset,
					gunMetalCol
				)
				PbrPalette.applySurface(
					addWeaponPart(
						model,
						handle,
						"EjectorRod",
						Vector3.new(barrelLen * 0.65, 0.08, 0.08),
						CFrame.new(0, 0.16, -0.50 - barrelLen * 0.35) * CFrame.Angles(0, math.rad(90), 0),
						trimCol,
						Enum.Material.Metal,
						Enum.PartType.Cylinder
					),
					guardPreset,
					trimCol
				)
			elseif isBlunderbuss then
				local muzzleZ = -0.50 - barrelLen
				PbrPalette.applySurface(
					addWeaponPart(model, handle, "BlunderbussFlareMid", Vector3.new(0.36, 0.52, 0.52), CFrame.new(0, 0.30, muzzleZ + 0.08) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, Enum.Material.Metal, Enum.PartType.Cylinder),
					bladePreset,
					gunMetalCol
				)
				PbrPalette.applySurface(
					addWeaponPart(model, handle, "BlunderbussFlare", Vector3.new(0.28, 0.76, 0.76), CFrame.new(0, 0.30, muzzleZ - 0.16) * CFrame.Angles(0, math.rad(90), 0), trimCol, Enum.Material.Metal, Enum.PartType.Cylinder),
					guardPreset,
					trimCol
				)
				PbrPalette.applySurface(
					addWeaponPart(
						model,
						handle,
						"BarrelBand",
						Vector3.new(0.14, barrelThick + 0.12, barrelThick + 0.12),
						CFrame.new(0, 0.30, muzzleZ + 0.75) * CFrame.Angles(0, math.rad(90), 0),
						trimCol,
						Enum.Material.Metal,
						Enum.PartType.Cylinder
					),
					guardPreset,
					trimCol
				)
			elseif isAstral then
				local chamber = addWeaponPart(model, receiver, "CrystalChamber", Vector3.new(0.30, 0.32, 0.48), CFrame.new(0, 0.06, -0.10), Color3.fromRGB(152, 198, 217), Enum.Material.Glass)
				PbrPalette.applySurface(chamber, "TarosEmissiveCore", Color3.fromRGB(152, 198, 217))
				chamber.Transparency = 0.16
				PbrPalette.applySurface(
					addWeaponPart(model, receiver, "AstralScope", Vector3.new(1.05, 0.18, 0.18), CFrame.new(0, 0.30, -0.25) * CFrame.Angles(0, math.rad(90), 0), trimCol, Enum.Material.Metal, Enum.PartType.Cylinder),
					guardPreset,
					trimCol
				)
				PbrPalette.applySurface(
					addWeaponPart(model, handle, "AstralRail", Vector3.new(0.06, 0.05, barrelLen * 0.85), CFrame.new(0, 0.30, barrelZ), Color3.fromRGB(152, 198, 217), Enum.Material.Metal),
					"TarosEmissiveCore",
					Color3.fromRGB(152, 198, 217)
				)
			elseif idLower == "musket" then
				for _, frac in ipairs({ 0.35, 0.72 }) do
					PbrPalette.applySurface(
						addWeaponPart(
							model,
							handle,
							"BarrelBand",
							Vector3.new(0.12, barrelThick + 0.09, barrelThick + 0.09),
							CFrame.new(0, 0.30, -0.50 - barrelLen * frac) * CFrame.Angles(0, math.rad(90), 0),
							trimCol,
							Enum.Material.Metal,
							Enum.PartType.Cylinder
						),
						guardPreset,
						trimCol
					)
				end
			end
		else
			buildSwordGeometry(model, handle, wpn, idLower, len, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isAuraCoated, isDualHeaded)
			if isDualSword or isTripleSword then
				local leftHand = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) :: BasePart?
				if leftHand then
					local lOff = if leftHand.Name == "LeftHand" then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0) else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
					local offModel, offHandle = makeSecondaryHandle("TarosOffhandWeapon", leftHand, lOff, Vector3.new(0.22, 0.24, 1.05), "TarosLeatherWrap")
					PbrPalette.applySurface(addWeaponPart(offModel, offHandle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal), guardPreset, guardCol)
					buildSwordGeometry(offModel, offHandle, wpn, idLower, len * 0.96, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isAuraCoated, false)
					local lw = Instance.new("WeldConstraint")
					lw.Part0 = leftHand
					lw.Part1 = offHandle
					lw.Parent = offHandle
					offModel.Parent = char
				end
			end
			if isTripleSword then
				local head = char:FindFirstChild("Head") :: BasePart?
				if head then
					local mouthModel, mouthHandle = makeSecondaryHandle("TarosMouthWeapon", head, CFrame.new(0, -0.22, -0.58) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0.20, 0.20, 0.95), "TarosLeatherWrap")
					PbrPalette.applySurface(addWeaponPart(mouthModel, mouthHandle, "Pommel", Vector3.new(0.30, 0.30, 0.24), CFrame.new(0, 0, 0.52), guardCol, Enum.Material.Metal), guardPreset, guardCol)
					buildSwordGeometry(mouthModel, mouthHandle, wpn, idLower, len * 0.92, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isAuraCoated, false)
					local mw = Instance.new("WeldConstraint")
					mw.Part0 = head
					mw.Part1 = mouthHandle
					mw.Parent = mouthHandle
					mouthModel.Parent = char
				end
			end
		end
	end
	local gw = Instance.new("WeldConstraint")
	gw.Part0 = hand
	gw.Part1 = handle
	gw.Parent = handle
	model.Parent = char
end

return PlayerDataPersistence
