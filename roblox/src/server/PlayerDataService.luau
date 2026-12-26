--!strict
-- Unified First Sea DataStore Persistence (TarosFirstSea_v2)
-- Persists: Verits (V|), Tarots (auto-migrating/purging any legacy Carrots key), Aura,
-- 10 Stats (9 pts/level), Strict 1-Fruit & 1-Pathway, Persistent Home Island Anchor (#1 default),
-- Mastery Archive, 105 Titles, Promo Codes, and Mobile UI Scale / Fast Mode.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local EquipmentStatAggregator = require(Shared:WaitForChild("EquipmentStatAggregator"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local TingenHarborGrapple = require(Shared:WaitForChild("TingenHarborGrapple"))
local Fruits = Shared:WaitForChild("Fruits")
local DevilFruitRegistry = require(Fruits:WaitForChild("DevilFruitRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PathwaySanctumConfig = require(Shared:WaitForChild("PathwaySanctumConfig"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local SealedArtifactRegistry = require(Shared:WaitForChild("SealedArtifactRegistry"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local ProfileSchema_v2 = require(Shared:WaitForChild("ProfileSchema_v2"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))
local AllyService = require(script.Parent:WaitForChild("AllyService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local TelemetryService = require(script.Parent:WaitForChild("TelemetryService"))
local TitleService = require(script.Parent:WaitForChild("TitleService"))
local ZoanRigBuilder = require(script.Parent:WaitForChild("ZoanRigBuilder"))

export type ActiveQuest = {
	questId: string?,
	islandId: string?,
	islandIndex: number,
	kind: string,
	targetName: string,
	title: string?,
	required: number,
	progress: number,
	acceptedAt: number?,
}

export type PlayerProfile = {
	level: number,
	xp: number,
	verits: number,
	tarots: number,
	aura: number,
	statPoints: number,
	stats: StatConfig.StatAllocation,
	-- Strict 1-Fruit & 1-Pathway Exclusivity
	activeDevilFruitId: string?,
	ownedPermFruits: { [string]: boolean },
	fruitStorageBag: { [string]: number },
	activePathwayId: string?,
	pathwaySequence: number?,
	demigodUnlocked: boolean,
	masteryArchive: { [string]: number },
	-- Weapons & Single 100 V| Grapple
	ownedWeapons: { [string]: boolean },
	equippedWeapon: string,
	ownedGrapple: boolean,
	-- Persistent Home Anchor (#1 Tethered Docks of Tingen default — NEVER #0!)
	homeIslandId: string,
	lastIslandId: string,
	-- Haki & Mobility Unlocks
	busoHakiStage: number, -- 0..5
	busoHakiHits: number,
	observationUnlocked: boolean,
	airJumpUnlocked: boolean,
	flashStepUnlocked: boolean,
	-- 115 Titles & Promo Codes
	unlockedTitles: { [string]: boolean },
	equippedTitleId: string?,
	titlePlainWhite: boolean,
	redeemedCodes: { [string]: boolean },
	wildFruitsClaimed: number,
	parriesLanded: number,
	-- Accessories, Passives, Lineages, Aura Colors & Daily Streak
	equippedAccessoryId: string?,
	ownedAccessories: { [string]: boolean },
	activeAuraColorId: string,
	lineageId: string,
	activePassiveId: string?,
	dailyStreak: number,
	lastDailyClaimDay: number,
	-- Active Quest & Client UX Settings
	activeQuest: ActiveQuest?,
	mobileUiScale: number,
	fastMode: boolean,
	uiTheme: string,
	processedReceipts: { [string]: boolean },
	-- Cross-Sea Horizon & Checkpoint 2B Schema (ProfileSchema_v2)
	schemaVersion: number,
	currentSeaId: number,
	unlockedSeas: { [string]: boolean },
	raceId: string,
	raceVersion: number,
	activeCombatStyleId: string,
	ownedCombatStyles: { [string]: boolean },
	moveProficiency: { [string]: number },
	weaponTemperLevel: { [string]: number },
	seq7DigestionPct: number,
	defeatedBossIslands: { [string]: boolean },
	transitTicketId: string?,
	isFirstJoin: boolean,
	onboardingFunnelStep: number,
	completedIslandQuests: { [string]: { [string]: number } },
	alchemyReagents: { [string]: number },
	elixirVault: { [string]: number },
	bossPotionPity: { [string]: number },
	brewedPotionsCareerCount: number,
	lootedBossFullPotion: boolean,
	sea2AscensionSeal: boolean,
	archivedPathways: { [string]: ProfileSchema_v2.ArchivedPathwayEntry },
	showRaceOrnament: boolean,
	activeArtifactId: string?,
	ownedArtifacts: { [string]: boolean },
	bossAccessoryPity: { [string]: number },
	sealedRelicPity: { [string]: number },
	fruitGachaPity: { rare: number, legendary: number, mythical: number },
	fruitGachaRarePity: number,
	fruitGachaLegPity: number,
	fruitGachaMythPity: number,
	specialItems: { [string]: number },
	masteryHourglassSecRemaining: number,
	digestionBuffExpiresAt: number,
	digestionBuffBonusPct: number,
	archivedDevPrevFruitId: string?,
	archivedDevPrevPathwayId: string?,
	archivedDevPrevSeq: number?,
	ownedBoats: { [string]: boolean },
	selectedAmmoType: string,
	secretOrderId: string?,
	secretOrderName: string?,
	secretOrderColorId: string,
	pvpMercyUntil: number,
	discoveredIslands: { [string]: boolean },
	discoveredFruits: { [string]: boolean },
	discoveredPathways: { [string]: boolean },
	claimedCodexMilestones: { [string]: boolean },
	controllerSkillMode: string,
	controllerAssistMode: string,
	hapticStrength: number,
}

export type RuntimeSession = {
	profile: PlayerProfile,
	energy: number, -- Single Merged Blue Energy Pool (Stamina + Spirituality)
	maxEnergy: number,
	activeHotbarSlot: number, -- 1..4 ONLY
	busoActive: boolean,
	instinctActive: boolean,
	instinctDodges: number,
	sprinting: boolean,
	zoanTransformed: boolean,
	zoanForm: ZoanRigBuilder.ZoanForm,
	comboStep: number,
	lastSwingTime: number,
	parryUntil: number,
	parryCooldownUntil: number,
	iframeUntil: number,
	dodgeCooldownUntil: number,
	stunUntil: number,
	bufferedCounterKey: string?,
	devTrueStunUntil: number,
	devTrueStunCasterId: number?,
	devFlags: DevArsenalConfig.DevFlags,
	combatTagUntil: number,
	permFruitSwapCooldownUntil: number,
	channelLockUntil: number,
	skillCooldowns: { [string]: number },
	dirty: boolean,
	loadFailed: boolean,
	sessionLockId: string,
	lastLockRefresh: number,
	lastShipSinkTime: number,
	bootEntered: boolean,
}

local DATASTORE_NAME = "TarosFirstSea_v2"
local SERVER_LOCK_ID = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
local LOCK_STALE_SEC = 600 -- 10m stale lock recovery if a server crashes hard
local LOCK_RETRY_ATTEMPTS = 3
local LOCK_RETRY_BASE_SEC = 0.6
local LOCK_REFRESH_INTERVAL_SEC = 180 -- Refresh lock every 3m so long sessions never hit 600s stale window
local dataStore: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = result
	else
		warn("[Taros] DataStore unavailable (unpublished Studio place?) — running in-memory session fallback.")
	end
end

local PlayerDataService = {}
local sessions: { [Player]: RuntimeSession } = {}

local PLAYABLE_FRUIT_IDS: { string } = {}
for _, f in ipairs(DevilFruitRegistry.PLAYABLE) do
	table.insert(PLAYABLE_FRUIT_IDS, f.id)
end

local function createDefaultProfile(): PlayerProfile
	return {
		level = 1,
		xp = 0,
		verits = 0, -- Q1 on Island #1 pays 150 V| immediately to afford the 100 V| Tingen Harbor Grapple!
		tarots = 0,
		aura = 0,
		statPoints = StatConfig.POINTS_PER_LEVEL, -- Start with 9 Stat Points immediately!
		stats = StatConfig.createDefaultAllocation(),
		activeDevilFruitId = nil,
		ownedPermFruits = {},
		fruitStorageBag = {},
		activePathwayId = nil,
		pathwaySequence = nil,
		demigodUnlocked = false,
		masteryArchive = { ["weapon:iron_shortsword"] = 1, ["melee:combat"] = 1 },
		ownedWeapons = { iron_shortsword = true },
		equippedWeapon = "iron_shortsword",
		ownedGrapple = false,
		homeIslandId = "tingen_docks", -- Island #1 Tethered Docks of Tingen
		lastIslandId = "tingen_docks",
		busoHakiStage = 1,
		busoHakiHits = 0,
		observationUnlocked = false,
		airJumpUnlocked = false,
		flashStepUnlocked = false,
		unlockedTitles = {},
		equippedTitleId = nil,
		titlePlainWhite = false,
		redeemedCodes = {},
		wildFruitsClaimed = 0,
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
		uiTheme = ProfileSchema_v2.DEFAULT_UI_THEME,
		processedReceipts = {},
		schemaVersion = ProfileSchema_v2.SCHEMA_VERSION,
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		raceId = "mortal_vanguard",
		raceVersion = 1,
		activeCombatStyleId = ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID,
		ownedCombatStyles = { [ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID] = true },
		moveProficiency = {},
		weaponTemperLevel = {},
		seq7DigestionPct = 0,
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
		activeArtifactId = nil,
		ownedArtifacts = {},
		bossAccessoryPity = {},
		sealedRelicPity = {},
		fruitGachaPity = { rare = 0, legendary = 0, mythical = 0 },
		fruitGachaRarePity = 0,
		fruitGachaLegPity = 0,
		fruitGachaMythPity = 0,
		specialItems = {},
		masteryHourglassSecRemaining = 0,
		digestionBuffExpiresAt = 0,
		digestionBuffBonusPct = 0,
		ownedBoats = { Ship_Dinghy = true },
		selectedAmmoType = "Iron",
		secretOrderId = nil,
		secretOrderName = nil,
		secretOrderColorId = "tarot_gold",
		pvpMercyUntil = 0,
		discoveredIslands = { tingen_docks = true },
		discoveredFruits = {},
		discoveredPathways = {},
		claimedCodexMilestones = {},
		controllerSkillMode = "Diamond",
		controllerAssistMode = "Assisted",
		hapticStrength = 1.0,
	}
end

local function sanitizeProfile(raw: any): PlayerProfile
	local def = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return def
	end
	def.level = if typeof(raw.level) == "number" then math.clamp(math.floor(raw.level), 1, StatConfig.MAX_LEVEL) else def.level
	def.xp = if typeof(raw.xp) == "number" then math.max(0, math.floor(raw.xp)) else def.xp
	def.verits = if typeof(raw.verits) == "number" then math.max(0, math.floor(raw.verits)) else def.verits
	-- Migrate/purge any legacy Carrots key cleanly into Tarots
	local rawTarots = if typeof(raw.tarots) == "number" then raw.tarots elseif typeof(raw.carrots) == "number" then raw.carrots else def.tarots
	def.tarots = math.max(0, math.floor(rawTarots))
	def.aura = if typeof(raw.aura) == "number" then math.max(0, math.floor(raw.aura)) else def.aura
	def.statPoints = if typeof(raw.statPoints) == "number" then math.max(0, math.floor(raw.statPoints)) else def.statPoints

	if typeof(raw.stats) == "table" then
		for _, k in ipairs(StatConfig.ORDER) do
			local v = raw.stats[k]
			if typeof(v) == "number" then
				(def.stats :: any)[k] = math.clamp(math.floor(v), 1, StatConfig.STAT_CAP)
			end
		end
	end

	if typeof(raw.activeDevilFruitId) == "string" then
		if DevArsenalConfig.isDeveloperFruit(raw.activeDevilFruitId) then
			-- Retained strictly when verified at session load in onPlayerAdded
			def.activeDevilFruitId = raw.activeDevilFruitId
		elseif DevilFruitRegistry.get(raw.activeDevilFruitId) then
			def.activeDevilFruitId = raw.activeDevilFruitId
		end
	end
	if typeof(raw.ownedPermFruits) == "table" then
		for fid, owned in pairs(raw.ownedPermFruits) do
			if owned == true and not DevArsenalConfig.isDeveloperId(fid) and DevilFruitRegistry.get(fid) then
				def.ownedPermFruits[fid] = true
			end
		end
	end
	if typeof(raw.fruitStorageBag) == "table" then
		for fid, cnt in pairs(raw.fruitStorageBag) do
			if typeof(cnt) == "number" and cnt > 0 and not DevArsenalConfig.isDeveloperId(fid) and DevilFruitRegistry.get(fid) then
				def.fruitStorageBag[fid] = math.floor(cnt)
			end
		end
	end
	local rawPity = raw.fruitGachaPity
	local flatRare = if typeof(raw.fruitGachaRarePity) == "number" and raw.fruitGachaRarePity == raw.fruitGachaRarePity then math.clamp(math.floor(raw.fruitGachaRarePity), 0, 10) else 0
	local flatLeg = if typeof(raw.fruitGachaLegPity) == "number" and raw.fruitGachaLegPity == raw.fruitGachaLegPity then math.clamp(math.floor(raw.fruitGachaLegPity), 0, 30) else 0
	local flatMyth = if typeof(raw.fruitGachaMythPity) == "number" and raw.fruitGachaMythPity == raw.fruitGachaMythPity then math.clamp(math.floor(raw.fruitGachaMythPity), 0, 120) else 0
	local pRare = if typeof(rawPity) == "table" and typeof(rawPity.rare) == "number" and rawPity.rare == rawPity.rare then math.clamp(math.floor(rawPity.rare), 0, 10) else flatRare
	local pLeg = if typeof(rawPity) == "table" and typeof(rawPity.legendary) == "number" and rawPity.legendary == rawPity.legendary then math.clamp(math.floor(rawPity.legendary), 0, 30) else flatLeg
	local pMyth = if typeof(rawPity) == "table" and typeof(rawPity.mythical) == "number" and rawPity.mythical == rawPity.mythical then math.clamp(math.floor(rawPity.mythical), 0, 120) else flatMyth
	def.fruitGachaPity = { rare = pRare, legendary = pLeg, mythical = pMyth }
	def.fruitGachaRarePity = pRare
	def.fruitGachaLegPity = pLeg
	def.fruitGachaMythPity = pMyth
	local resolvedSeaId = if typeof(raw.currentSeaId) == "number" and ProfileSchema_v2.SEAS[math.floor(raw.currentSeaId)]
		then math.floor(raw.currentSeaId)
		else 1
	if typeof(raw.masteryArchive) == "table" then
		for k, v in pairs(raw.masteryArchive) do
			if typeof(k) == "string" and typeof(v) == "number" and v >= 1 then
				def.masteryArchive[k] = MasteryConfig.clampMasteryForSea(v, resolvedSeaId)
			end
		end
	end
	if typeof(raw.archivedDevPrevFruitId) == "string" and DevilFruitRegistry.get(raw.archivedDevPrevFruitId) then
		def.archivedDevPrevFruitId = raw.archivedDevPrevFruitId
	end
	if typeof(raw.archivedDevPrevPathwayId) == "string" and PathwayRegistry.get(raw.archivedDevPrevPathwayId) then
		def.archivedDevPrevPathwayId = raw.archivedDevPrevPathwayId
	end
	if typeof(raw.archivedDevPrevSeq) == "number" then
		def.archivedDevPrevSeq = math.clamp(math.floor(raw.archivedDevPrevSeq), 1, 9)
	end
	if typeof(raw.activePathwayId) == "string" then
		if DevArsenalConfig.isDeveloperPathway(raw.activePathwayId) then
			def.activePathwayId = raw.activePathwayId
			def.pathwaySequence = 0
		elseif PathwayRegistry.get(raw.activePathwayId) then
			def.activePathwayId = raw.activePathwayId
			def.demigodUnlocked = raw.demigodUnlocked == true
			local seaMinSeq = MasteryConfig.SEA_PLAYER_MIN_SEQ[resolvedSeaId] or 7
			local savedSeq = tonumber(raw.pathwaySequence)
			if savedSeq and savedSeq == savedSeq then
				-- Preserve 0 temporarily so onPlayerAdded can distinguish authorized dev vs audit-strip
				if math.floor(savedSeq) == 0 then
					def.pathwaySequence = 0
				else
					def.pathwaySequence = math.clamp(math.floor(savedSeq), seaMinSeq, 9)
				end
			else
				local m = def.masteryArchive["pathway:" .. raw.activePathwayId] or 1
				def.pathwaySequence = math.max(seaMinSeq, PathwayRegistry.getSequenceFromMastery(m, def.demigodUnlocked, resolvedSeaId))
			end
		end
	end
	if typeof(raw.ownedWeapons) == "table" then
		for wid, owned in pairs(raw.ownedWeapons) do
			if owned == true and WeaponsCatalog.WEAPONS[wid] then
				def.ownedWeapons[wid] = true
			end
		end
	end
	if typeof(raw.equippedWeapon) == "string" and (def.ownedWeapons[raw.equippedWeapon] or (raw.equippedWeapon == TingenHarborGrapple.id and raw.ownedGrapple == true)) then
		def.equippedWeapon = raw.equippedWeapon
	end
	def.ownedGrapple = raw.ownedGrapple == true
	if typeof(raw.homeIslandId) == "string" then
		local mapped = if raw.homeIslandId == "windmill_terrace" then "gull_cry_lighthouse" else raw.homeIslandId
		if Islands.getById(mapped) then
			def.homeIslandId = mapped
		end
	end
	def.busoHakiStage = if typeof(raw.busoHakiStage) == "number" then math.clamp(math.floor(raw.busoHakiStage), 0, 5) else def.busoHakiStage
	def.busoHakiHits = if typeof(raw.busoHakiHits) == "number" then math.max(0, math.floor(raw.busoHakiHits)) else 0
	def.observationUnlocked = raw.observationUnlocked == true
	def.airJumpUnlocked = raw.airJumpUnlocked == true
	def.flashStepUnlocked = raw.flashStepUnlocked == true
	if typeof(raw.unlockedTitles) == "table" then
		for tid, v in pairs(raw.unlockedTitles) do
			if v == true then def.unlockedTitles[tid] = true end
		end
	end
	if typeof(raw.equippedTitleId) == "string" and def.unlockedTitles[raw.equippedTitleId] then
		def.equippedTitleId = raw.equippedTitleId
	end
	def.titlePlainWhite = raw.titlePlainWhite == true
	if typeof(raw.redeemedCodes) == "table" then
		for code, v in pairs(raw.redeemedCodes) do
			if v == true then def.redeemedCodes[code] = true end
		end
	end
	def.wildFruitsClaimed = if typeof(raw.wildFruitsClaimed) == "number" then math.floor(raw.wildFruitsClaimed) else 0
	def.parriesLanded = if typeof(raw.parriesLanded) == "number" then math.floor(raw.parriesLanded) else 0
	-- Preserve all 6 Blox-Fruits / King-Legacy progression fields + 60 Boss Wearable Accessories
	local ownedAcc: { [string]: boolean } = {}
	if typeof(raw.ownedAccessories) == "table" then
		for aid, owned in pairs(raw.ownedAccessories) do
			if owned == true and typeof(aid) == "string" and (BossAccessoryRegistry.get(aid) ~= nil or AccessoriesAndPassives.getAccessory(aid) ~= nil) then
				ownedAcc[aid] = true
			end
		end
	end
	def.ownedAccessories = ownedAcc
	if typeof(raw.equippedAccessoryId) == "string" and (BossAccessoryRegistry.get(raw.equippedAccessoryId) ~= nil or AccessoriesAndPassives.getAccessory(raw.equippedAccessoryId) ~= nil) then
		def.equippedAccessoryId = raw.equippedAccessoryId
		def.ownedAccessories[raw.equippedAccessoryId] = true
	end
	if typeof(raw.activeAuraColorId) == "string" and AccessoriesAndPassives.AURA_COLORS[raw.activeAuraColorId] then
		def.activeAuraColorId = raw.activeAuraColorId
	end
	if typeof(raw.lineageId) == "string" and (AccessoriesAndPassives.LINEAGES[raw.lineageId] or RaceRegistry.isValid(raw.lineageId)) then
		def.lineageId = raw.lineageId
	end
	if typeof(raw.activePassiveId) == "string" and AccessoriesAndPassives.getPassive(raw.activePassiveId) then
		def.activePassiveId = raw.activePassiveId
	end
	def.dailyStreak = if typeof(raw.dailyStreak) == "number" then math.clamp(math.floor(raw.dailyStreak), 0, 7) else 0
	def.lastDailyClaimDay = if typeof(raw.lastDailyClaimDay) == "number" then math.max(0, math.floor(raw.lastDailyClaimDay)) else 0
	def.mobileUiScale = if typeof(raw.mobileUiScale) == "number" then math.clamp(raw.mobileUiScale, 0.75, 1.25) else 1.0
	def.fastMode = raw.fastMode == true
	def.uiTheme = ProfileSchema_v2.sanitizeUiTheme(raw.uiTheme)
	if typeof(raw.processedReceipts) == "table" then
		local kept = 0
		for rid, v in pairs(raw.processedReceipts) do
			if typeof(rid) == "string" and #rid > 0 and #rid <= 80 and v == true then
				def.processedReceipts[rid] = true
				kept += 1
				if kept >= 500 then
					break
				end
			end
		end
	end
	-- Sanitize Cross-Sea Horizon fields (syncing raceId <-> lineageId cleanly)
	ProfileSchema_v2.sanitizeHorizonFields(raw, def)
	if typeof(raw.lastIslandId) == "string" and raw.lastIslandId ~= "" then
		local mappedLast = if raw.lastIslandId == "windmill_terrace" then "gull_cry_lighthouse" else raw.lastIslandId
		def.lastIslandId = if Islands.getById(mappedLast) then mappedLast else def.homeIslandId
	else
		def.lastIslandId = def.homeIslandId
	end
	if not RaceRegistry.isValid(def.raceId) then
		def.raceId = ProfileSchema_v2.DEFAULT_RACE_ID
		def.lineageId = def.raceId
	end
	local validArtifacts: { [string]: boolean } = {}
	for aid, owned in pairs(def.ownedArtifacts or {}) do
		if owned == true and SealedArtifactRegistry.get(aid) ~= nil then
			validArtifacts[aid] = true
		end
	end
	def.ownedArtifacts = validArtifacts
	if def.activeArtifactId and (not validArtifacts[def.activeArtifactId] or SealedArtifactRegistry.get(def.activeArtifactId) == nil) then
		def.activeArtifactId = nil
	end
	return def
end

function PlayerDataService.getSession(player: Player): RuntimeSession?
	return sessions[player]
end

function PlayerDataService.getAllSessions(): { [Player]: RuntimeSession }
	return sessions
end

-- Attach PBR weapon or 100 V| Tingen Harbor Grapple to player's own R15/R6 Roblox avatar hand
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

local function buildGauntletGeometry(
	model: Model,
	handle: BasePart,
	wpn: any,
	bladePreset: string,
	guardPreset: string,
	bladeCol: Color3,
	guardCol: Color3,
	bladeMat: Enum.Material
)
	local bracer = addWeaponPart(model, handle, "Bracer", Vector3.new(0.72, 0.65, 1.15), CFrame.new(0, 0.05, 0.1), bladeCol, Enum.Material.Metal)
	PbrPalette.applySurface(bracer, bladePreset, bladeCol)
	local kGuard = addWeaponPart(model, handle, "KnuckleGuard", Vector3.new(0.76, 0.26, 0.36), CFrame.new(0, 0.12, -0.52), guardCol, Enum.Material.Metal)
	PbrPalette.applySurface(kGuard, guardPreset, guardCol)
	for _, xOff in ipairs({ -0.22, 0, 0.22 }) do
		local claw = addWeaponPart(model, handle, "RazorClaw", Vector3.new(0.08, 0.18, 1.25), CFrame.new(xOff, 0.08, -1.25) * CFrame.Angles(math.rad(-8), 0, 0), bladeCol, bladeMat, nil, true)
		PbrPalette.applySurface(claw, bladePreset, bladeCol)
		if wpn.glowing then
			local clawGlow = addWeaponPart(model, claw, "BladeFullerGlow", Vector3.new(0.03, 0.05, 0.96), CFrame.new(0, 0.04, 0.04), wpn.accentColor, Enum.Material.Neon)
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
	isHakiCoated: boolean,
	doubleEnded: boolean?
)
	local isKatana = string.find(idLower, "katana") ~= nil or string.find(idLower, "wano") ~= nil
	local isGreat = string.find(idLower, "great") ~= nil or len >= 4.4
	local bladeW = if isGreat then 0.16 else 0.10
	local bladeH = if isGreat then 0.58 elseif isKatana then 0.28 else 0.36

	local function buildOneEnd(dir: number, suffix: string, endLen: number)
		-- Crossguard / Katana Tsuba
		if isKatana then
			local tsuba = addWeaponPart(model, handle, "Tsuba" .. suffix, Vector3.new(0.62, 0.62, 0.14), CFrame.new(0, 0, dir * 0.55), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(tsuba, guardPreset, guardCol)
		else
			local guard = addWeaponPart(model, handle, "Crossguard" .. suffix, Vector3.new(0.28, 1.15, 0.22), CFrame.new(0, 0, dir * 0.55), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(guard, guardPreset, guardCol)
		end

		-- Main Metallic Blade Body (NEVER full-blade Neon; Haki -> TarosObsidianHaki)
		local mainLen = endLen * 0.82
		local mainBlade = addWeaponPart(model, handle, "Blade" .. suffix, Vector3.new(bladeW, bladeH, mainLen), CFrame.new(0, 0, dir * (0.64 + mainLen * 0.5)), bladeCol, bladeMat)
		PbrPalette.applySurface(mainBlade, bladePreset, bladeCol)
		CollectionService:AddTag(mainBlade, "PbrHeroMetal")

		-- Razor Edge Highlight Strip (thin luminous fuller ONLY on wpn.glowing weapons)
		if wpn.glowing then
			local fullerGlow = addWeaponPart(model, handle, "BladeFullerGlow" .. suffix, Vector3.new(bladeW + 0.02, math.max(0.05, bladeH * 0.16), mainLen * 0.88), CFrame.new(0, 0.02, dir * (0.64 + mainLen * 0.5)), if isHakiCoated then Color3.fromRGB(168, 86, 216) else wpn.accentColor, Enum.Material.Neon)
			PbrPalette.applySurface(fullerGlow, "TarosEmissiveCore", if isHakiCoated then Color3.fromRGB(168, 86, 216) else wpn.accentColor)
		else
			local edge = addWeaponPart(model, handle, "BladeEdge" .. suffix, Vector3.new(bladeW + 0.02, bladeH * 0.24, mainLen * 0.96), CFrame.new(0, -bladeH * 0.38, dir * (0.64 + mainLen * 0.5)), if isHakiCoated then Color3.fromRGB(148, 82, 206) else Color3.fromRGB(204, 210, 217), Enum.Material.Metal)
			PbrPalette.applySurface(edge, if isHakiCoated then "TarosObsidianHaki" else "TarosForgedSteel", if isHakiCoated then Color3.fromRGB(148, 82, 206) else Color3.fromRGB(204, 210, 217))
		end

		-- Pointed Wedge Tip oriented outward along dir
		local tipLen = endLen * 0.22
		local tipRot = if dir < 0 then CFrame.Angles(0, math.rad(180), 0) else CFrame.new()
		local tip = addWeaponPart(model, handle, "BladeTip" .. suffix, Vector3.new(bladeW, bladeH, tipLen), CFrame.new(0, 0, dir * (0.64 + mainLen + tipLen * 0.5)) * tipRot, bladeCol, bladeMat, nil, true)
		PbrPalette.applySurface(tip, bladePreset, bladeCol)
	end

	if doubleEnded then
		-- Twin opposing blades for dual_headed_blade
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

function PlayerDataService.attachSlot3Model(player: Player)
	local session = sessions[player]
	local char = player.Character
	if not session or not char then return end

	for _, oldName in ipairs({ "TarosEquippedWeapon", "TarosOffhandWeapon", "TarosMouthWeapon" }) do
		local old = char:FindFirstChild(oldName)
		if old then old:Destroy() end
	end

	if session.activeHotbarSlot ~= 3 then
		return
	end

	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then return end

	local model = Instance.new("Model")
	model.Name = "TarosEquippedWeapon"

	local isHakiCoated = session.busoActive and session.profile.busoHakiStage >= 1
	local isGrapple = (session.profile.equippedWeapon == TingenHarborGrapple.id and session.profile.ownedGrapple)

	-- CRITICAL: Position & orient handle in the player's hand FIRST before welding any sub-parts!
	local handOffset = if hand.Name == "RightHand"
		then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
		else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = hand.CFrame * handOffset

	if isGrapple then
		-- Sculpted Victorian Tingen Harbor Grapple (Gunmetal forearm housing + brass spool + 3-prong claw)
		handle.Size = Vector3.new(0.55, 0.50, 1.25)
		PbrPalette.applySurface(handle, if isHakiCoated then "TarosObsidianHaki" else "TarosForgedSteel", if isHakiCoated then nil else TingenHarborGrapple.gauntletColor)
		handle.Parent = model

		local spool = addWeaponPart(model, handle, "BrassSpool", Vector3.new(0.45, 0.68, 0.68), CFrame.new(0, 0.25, 0.1), TingenHarborGrapple.spoolAccentColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		PbrPalette.applySurface(spool, "TarosBrushedBrass", TingenHarborGrapple.spoolAccentColor)
		local gBarrel = addWeaponPart(model, handle, "Barrel", Vector3.new(0.32, 0.32, 0.85), CFrame.new(0, 0.05, -0.95), Color3.fromRGB(52, 56, 64), Enum.Material.Metal)
		PbrPalette.applySurface(gBarrel, "TarosForgedSteel", Color3.fromRGB(52, 56, 64))
		for _, ang in ipairs({ 0, 120, 240 }) do
			local prongCF = CFrame.new(0, 0.05, -1.45) * CFrame.Angles(0, 0, math.rad(ang)) * CFrame.new(0, 0.24, -0.25) * CFrame.Angles(math.rad(28), 0, 0)
			local prong = addWeaponPart(model, handle, "ClawProng", Vector3.new(0.10, 0.14, 0.55), prongCF, if isHakiCoated then Color3.fromRGB(32, 18, 48) else Color3.fromRGB(194, 202, 212), Enum.Material.Metal, nil, true)
			PbrPalette.applySurface(prong, if isHakiCoated then "TarosObsidianHaki" else "TarosForgedSteel", if isHakiCoated then Color3.fromRGB(30, 20, 44) else Color3.fromRGB(194, 202, 212))
		end
	else
		local wpn = WeaponsCatalog.getWeapon(session.profile.equippedWeapon)
		local idLower = string.lower(wpn.id)
		local catLower = string.lower(wpn.category or "sword")
		local bladePreset = if isHakiCoated then "TarosObsidianHaki" else "TarosForgedSteel"
		local guardPreset = if isHakiCoated then "TarosObsidianHaki" else "TarosBrushedBrass"
		local bladeCol = if isHakiCoated then Color3.fromRGB(22, 18, 32) else PbrPalette.clampAlbedo(wpn.bladeColor, true)
		local bladeMat = Enum.Material.Metal
		local guardCol = if isHakiCoated then Color3.fromRGB(48, 26, 78) else PbrPalette.clampAlbedo(wpn.accentColor, true)
		local len = math.clamp(wpn.bladeLength or 3.4, 2.4, 5.8)

		local isGauntletOrClaw = string.find(idLower, "gauntlet") ~= nil
			or string.find(idLower, "claw") ~= nil
			or catLower == "gauntlet"
			or catLower == "claw"
			or catLower == "fists"
		local isDualHeaded = (idLower == "dual_headed_blade")
		local isDualSword = (string.find(idLower, "dual_") ~= nil and not isDualHeaded)
		local isTripleSword = (string.find(idLower, "triple_") ~= nil or string.find(idLower, "wano") ~= nil)

		handle.Size = Vector3.new(0.22, 0.24, 1.05)
		PbrPalette.applySurface(handle, "TarosLeatherWrap")
		handle.Parent = model

		-- Metallic Pommel Cap (skip rear pommel on double-ended poleblade)
		if not isDualHeaded then
			local pommel = addWeaponPart(model, handle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(pommel, guardPreset, guardCol)
		end

		if isGauntletOrClaw then
			-- Sculpted Armored Gauntlet + 3 Razor Claws on BOTH hands
			buildGauntletGeometry(model, handle, wpn, bladePreset, guardPreset, bladeCol, guardCol, bladeMat)
			local leftHand = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) :: BasePart?
			if leftHand then
				local lOffset = if leftHand.Name == "LeftHand"
					then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
					else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
				local offModel, offHandle = makeSecondaryHandle("TarosOffhandWeapon", leftHand, lOffset, Vector3.new(0.22, 0.24, 1.05), "TarosLeatherWrap")
				local offPommel = addWeaponPart(offModel, offHandle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal)
				PbrPalette.applySurface(offPommel, guardPreset, guardCol)
				buildGauntletGeometry(offModel, offHandle, wpn, bladePreset, guardPreset, bladeCol, guardCol, bladeMat)
				local lw = Instance.new("WeldConstraint")
				lw.Part0 = leftHand
				lw.Part1 = offHandle
				lw.Parent = offHandle
				offModel.Parent = char
			end
		elseif string.find(idLower, "mace") or string.find(idLower, "hammer") then
			-- Sculpted War Mace / Warhammer (Long braced timber shaft + heavy forged head + brass collar)
			local shaft = addWeaponPart(model, handle, "Shaft", Vector3.new(0.22, 0.22, len * 0.78), CFrame.new(0, 0, -0.45 - len * 0.39), Color3.fromRGB(84, 58, 38), Enum.Material.WoodPlanks)
			PbrPalette.applySurface(shaft, "TarosAgedTimber", Color3.fromRGB(84, 58, 38))
			local headZ = -0.45 - len * 0.78
			local maceHead = addWeaponPart(model, handle, "MaceHead", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 0, headZ), bladeCol, bladeMat, Enum.PartType.Ball)
			PbrPalette.applySurface(maceHead, bladePreset, bladeCol)
			local maceRing = addWeaponPart(model, handle, "MaceRing", Vector3.new(1.35, 0.28, 1.35), CFrame.new(0, 0, headZ), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(maceRing, guardPreset, guardCol)
		elseif catLower == "spear" or string.find(idLower, "bisento") or string.find(idLower, "polearm") or string.find(idLower, "spear") or string.find(idLower, "cane") or string.find(idLower, "pipe") then
			-- Sculpted Spear / Polearm / Bisento / Soul Cane / Pipe (includes nguni_assegai via catLower == "spear")
			local pShaft = addWeaponPart(model, handle, "PoleShaft", Vector3.new(0.20, 0.20, len * 0.95), CFrame.new(0, 0, -0.35 - len * 0.40), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(pShaft, guardPreset, guardCol)
			local tipZ = -0.35 - len * 0.85
			local collar = addWeaponPart(model, handle, "Collar", Vector3.new(0.42, 0.42, 0.35), CFrame.new(0, 0, tipZ + 0.3), guardCol, Enum.Material.Metal)
			PbrPalette.applySurface(collar, guardPreset, guardCol)
			if string.find(idLower, "cane") then
				-- Soul Cane: small luminous spirit gem encased inside a metallic collar
				local orb = addWeaponPart(model, handle, "SoulOrb", Vector3.new(0.58, 0.58, 0.58), CFrame.new(0, 0, tipZ - 0.35), wpn.bladeColor, Enum.Material.Neon, Enum.PartType.Ball)
				PbrPalette.applySurface(orb, "TarosEmissiveCore", wpn.bladeColor)
			else
				local gBlade = addWeaponPart(model, handle, "GlaiveBlade", Vector3.new(0.14, 0.56, 1.65), CFrame.new(0, 0.14, tipZ - 0.75), bladeCol, bladeMat)
				PbrPalette.applySurface(gBlade, bladePreset, bladeCol)
				CollectionService:AddTag(gBlade, "PbrHeroMetal")
				local gTip = addWeaponPart(model, handle, "GlaiveTip", Vector3.new(0.14, 0.56, 0.65), CFrame.new(0, 0.14, tipZ - 1.90) * CFrame.Angles(0, math.rad(180), 0), bladeCol, bladeMat, nil, true)
				PbrPalette.applySurface(gTip, bladePreset, bladeCol)
				if wpn.glowing then
					local fuller = addWeaponPart(model, gBlade, "BladeFullerGlow", Vector3.new(0.16, 0.08, 1.48), CFrame.new(0, 0.08, 0), wpn.accentColor, Enum.Material.Neon)
					PbrPalette.applySurface(fuller, "TarosEmissiveCore", wpn.accentColor)
				end
			end
		elseif catLower == "gun" then
			-- Dedicated 3D sculpted firearm branch for all 5 First Sea guns
			local isRevolver = idLower == "tingen_revolver"
			local isBlunderbuss = idLower == "harbor_blunderbuss"
			local isAstral = idLower == "astral_rifle"
			local isLongGun = (idLower == "musket" or isBlunderbuss or isAstral)
			local barrelLen = math.clamp(len * 0.78, 1.5, 4.0)
			local barrelThick = if isBlunderbuss then 0.34 elseif isLongGun then 0.22 else 0.20
			local woodCol = Color3.fromRGB(98, 66, 42)
			local gunMetalCol = if isHakiCoated then Color3.fromRGB(22, 18, 32) else PbrPalette.clampAlbedo(wpn.bladeColor, true)
			local trimCol = if isHakiCoated then Color3.fromRGB(48, 28, 72) else PbrPalette.clampAlbedo(wpn.accentColor, true)
			local gunMetalMat = Enum.Material.Metal

			-- Wooden pistol grip / rifle stock
			handle.Size = Vector3.new(0.24, 0.52, 0.38)
			PbrPalette.applySurface(handle, "TarosAgedTimber", woodCol)

			if isLongGun then
				local stock = addWeaponPart(model, handle, "WoodStock", Vector3.new(0.24, 0.36, 1.35), CFrame.new(0, -0.02, 0.78), woodCol, Enum.Material.WoodPlanks)
				PbrPalette.applySurface(stock, "TarosAgedTimber", woodCol)
				local butt = addWeaponPart(model, stock, "ButtPlate", Vector3.new(0.26, 0.40, 0.10), CFrame.new(0, 0, 0.70), trimCol, gunMetalMat)
				PbrPalette.applySurface(butt, guardPreset, trimCol)
				local forend = addWeaponPart(model, handle, "ForendStock", Vector3.new(0.26, 0.22, barrelLen * 0.55), CFrame.new(0, 0.08, -0.45 - barrelLen * 0.24), woodCol, Enum.Material.WoodPlanks)
				PbrPalette.applySurface(forend, "TarosAgedTimber", woodCol)
			end

			-- Iron/brass receiver frame + hammer + trigger guard
			local receiver = addWeaponPart(model, handle, "GunReceiver", Vector3.new(0.28, 0.30, 0.68), CFrame.new(0, 0.28, -0.18), trimCol, gunMetalMat)
			PbrPalette.applySurface(receiver, guardPreset, trimCol)
			local hammer = addWeaponPart(model, receiver, "Hammer", Vector3.new(0.10, 0.26, 0.18), CFrame.new(0, 0.22, 0.24) * CFrame.Angles(math.rad(-25), 0, 0), gunMetalCol, gunMetalMat)
			PbrPalette.applySurface(hammer, bladePreset, gunMetalCol)
			local trigGuard = addWeaponPart(model, handle, "TriggerGuard", Vector3.new(0.10, 0.22, 0.36), CFrame.new(0, 0.04, -0.34), trimCol, gunMetalMat)
			PbrPalette.applySurface(trigGuard, guardPreset, trimCol)
			local trig = addWeaponPart(model, handle, "Trigger", Vector3.new(0.06, 0.18, 0.06), CFrame.new(0, 0.08, -0.28) * CFrame.Angles(math.rad(18), 0, 0), gunMetalCol, gunMetalMat)
			PbrPalette.applySurface(trig, bladePreset, gunMetalCol)

			-- Cylindrical iron/brass barrel oriented along -Z
			local barrelZ = -0.50 - barrelLen * 0.5
			local barrel = addWeaponPart(model, handle, "GunBarrel", Vector3.new(barrelLen, barrelThick, barrelThick), CFrame.new(0, 0.30, barrelZ) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, gunMetalMat, Enum.PartType.Cylinder)
			PbrPalette.applySurface(barrel, bladePreset, gunMetalCol)
			CollectionService:AddTag(barrel, "PbrHeroMetal")
			-- Front iron sight post
			local fSight = addWeaponPart(model, handle, "FrontSight", Vector3.new(0.06, 0.14, 0.10), CFrame.new(0, 0.30 + barrelThick * 0.72, -0.50 - barrelLen + 0.14), trimCol, gunMetalMat)
			PbrPalette.applySurface(fSight, guardPreset, trimCol)

			if isRevolver then
				-- Six-chamber brass cylinder drum + under-barrel ejector rod
				local drum = addWeaponPart(model, receiver, "RevolverDrum", Vector3.new(0.42, 0.44, 0.44), CFrame.new(0, -0.02, -0.08) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(drum, bladePreset, gunMetalCol)
				local ejector = addWeaponPart(model, handle, "EjectorRod", Vector3.new(barrelLen * 0.65, 0.08, 0.08), CFrame.new(0, 0.16, -0.50 - barrelLen * 0.35) * CFrame.Angles(0, math.rad(90), 0), trimCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(ejector, guardPreset, trimCol)
			elseif isBlunderbuss then
				-- Wide flared cannon muzzle cone (stepped flared cylinders + brass lip ring)
				local muzzleZ = -0.50 - barrelLen
				local flareMid = addWeaponPart(model, handle, "BlunderbussFlareMid", Vector3.new(0.36, 0.52, 0.52), CFrame.new(0, 0.30, muzzleZ + 0.08) * CFrame.Angles(0, math.rad(90), 0), gunMetalCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(flareMid, bladePreset, gunMetalCol)
				local flareLip = addWeaponPart(model, handle, "BlunderbussFlare", Vector3.new(0.28, 0.76, 0.76), CFrame.new(0, 0.30, muzzleZ - 0.16) * CFrame.Angles(0, math.rad(90), 0), trimCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(flareLip, guardPreset, trimCol)
				local band = addWeaponPart(model, handle, "BarrelBand", Vector3.new(0.14, barrelThick + 0.12, barrelThick + 0.12), CFrame.new(0, 0.30, muzzleZ + 0.75) * CFrame.Angles(0, math.rad(90), 0), trimCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(band, guardPreset, trimCol)
			elseif isAstral then
				-- Glowing crystal chamber (preserved luminous even when Haki-coated) + brass scope
				local chamber = addWeaponPart(model, receiver, "CrystalChamber", Vector3.new(0.30, 0.32, 0.48), CFrame.new(0, 0.06, -0.10), Color3.fromRGB(152, 198, 217), Enum.Material.Neon)
				PbrPalette.applySurface(chamber, "TarosEmissiveCore", Color3.fromRGB(152, 198, 217))
				chamber.Transparency = 0.16
				local scope = addWeaponPart(model, receiver, "AstralScope", Vector3.new(1.05, 0.18, 0.18), CFrame.new(0, 0.30, -0.25) * CFrame.Angles(0, math.rad(90), 0), trimCol, gunMetalMat, Enum.PartType.Cylinder)
				PbrPalette.applySurface(scope, guardPreset, trimCol)
				local rail = addWeaponPart(model, handle, "AstralRail", Vector3.new(0.06, 0.05, barrelLen * 0.85), CFrame.new(0, 0.30, barrelZ), Color3.fromRGB(152, 198, 217), Enum.Material.Neon)
				PbrPalette.applySurface(rail, "TarosEmissiveCore", Color3.fromRGB(152, 198, 217))
			elseif idLower == "musket" then
				for _, frac in ipairs({ 0.35, 0.72 }) do
					local band = addWeaponPart(model, handle, "BarrelBand", Vector3.new(0.12, barrelThick + 0.09, barrelThick + 0.09), CFrame.new(0, 0.30, -0.50 - barrelLen * frac) * CFrame.Angles(0, math.rad(90), 0), trimCol, gunMetalMat, Enum.PartType.Cylinder)
					PbrPalette.applySurface(band, guardPreset, trimCol)
				end
			end
		else
			-- Sculpted Sword / Katana / Greatsword / Dual-Headed Blade / Dual / Triple Katana
			buildSwordGeometry(model, handle, wpn, idLower, len, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isHakiCoated, isDualHeaded)

			if isDualSword or isTripleSword then
				local leftHand = (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) :: BasePart?
				if leftHand then
					local lOffset = if leftHand.Name == "LeftHand"
						then CFrame.new(0, -0.15, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
						else CFrame.new(0, -0.95, -0.35) * CFrame.Angles(math.rad(-10), 0, 0)
					local offModel, offHandle = makeSecondaryHandle("TarosOffhandWeapon", leftHand, lOffset, Vector3.new(0.22, 0.24, 1.05), "TarosLeatherWrap")
					local offPommel = addWeaponPart(offModel, offHandle, "Pommel", Vector3.new(0.34, 0.34, 0.26), CFrame.new(0, 0, 0.58), guardCol, Enum.Material.Metal)
					PbrPalette.applySurface(offPommel, guardPreset, guardCol)
					buildSwordGeometry(offModel, offHandle, wpn, idLower, len * 0.96, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isHakiCoated, false)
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
					local mOffset = CFrame.new(0, -0.22, -0.58) * CFrame.Angles(0, math.rad(90), 0)
					local mouthModel, mouthHandle = makeSecondaryHandle("TarosMouthWeapon", head, mOffset, Vector3.new(0.20, 0.20, 0.95), "TarosLeatherWrap")
					local mPommel = addWeaponPart(mouthModel, mouthHandle, "Pommel", Vector3.new(0.30, 0.30, 0.24), CFrame.new(0, 0, 0.52), guardCol, Enum.Material.Metal)
					PbrPalette.applySurface(mPommel, guardPreset, guardCol)
					buildSwordGeometry(mouthModel, mouthHandle, wpn, idLower, len * 0.92, bladePreset, guardPreset, bladeCol, guardCol, bladeMat, isHakiCoated, false)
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

function PlayerDataService.updateVisuals(player: Player)
	local session = sessions[player]
	local char = player.Character
	if not session or not char then return end

	PlayerDataService.attachSlot3Model(player)

	-- #10 Wearable 3D Boss-Drop Accessory (60 Compendium + 11 legacy)
	local oldAcc = char:FindFirstChild("TarosEquippedAccessory")
	if oldAcc then oldAcc:Destroy() end
	local accId = (session.profile :: any).equippedAccessoryId
	local bossAccDef = if typeof(accId) == "string" then BossAccessoryRegistry.get(accId) else nil
	local legacyAccDef = if not bossAccDef and typeof(accId) == "string" then AccessoriesAndPassives.getAccessory(accId) else nil
	if bossAccDef or legacyAccDef then
		local slotKind: string = if bossAccDef then bossAccDef.attachmentSlot elseif legacyAccDef then legacyAccDef.slot else "Back"
		local isHeadSlot = (slotKind == "Head" or slotKind == "HatAttachment" or slotKind == "FaceFrontAttachment")
		local accColor = if bossAccDef then bossAccDef.color else (legacyAccDef :: any).color
		local attachPart = if isHeadSlot
			then (char:FindFirstChild("Head") :: BasePart?)
			else ((char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?)
		if attachPart then
			local accPart = Instance.new("Part")
			accPart.Name = "TarosEquippedAccessory"
			accPart.CanCollide = false
			accPart.Massless = true
			accPart.TopSurface = Enum.SurfaceType.Smooth
			accPart.BottomSurface = Enum.SurfaceType.Smooth
			local useMetal = isHeadSlot or slotKind == "RightShoulderAttachment"
			PbrPalette.applySurface(accPart, if useMetal then "TarosBrushedBrass" else "TarosSailCanvas", PbrPalette.clampAlbedo(accColor, useMetal))
			if slotKind == "HatAttachment" or slotKind == "Head" then
				accPart.Size = Vector3.new(1.55, 0.42, 1.55)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.72, 0)
			elseif slotKind == "FaceFrontAttachment" then
				accPart.Size = Vector3.new(1.18, 0.34, 0.24)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.14, -0.58)
			elseif slotKind == "NeckAttachment" or slotKind == "Neck" then
				accPart.Size = Vector3.new(1.75, 0.48, 1.45)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.78, 0)
			elseif slotKind == "RightShoulderAttachment" then
				accPart.Size = Vector3.new(2.35, 0.56, 1.05)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, 0.65, 0)
			elseif slotKind == "WaistCenterAttachment" then
				accPart.Size = Vector3.new(2.15, 0.38, 1.15)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, -0.82, 0)
			else
				accPart.Size = Vector3.new(2.1, 2.7, 0.22)
				accPart.CFrame = attachPart.CFrame * CFrame.new(0, -0.35, 0.65) * CFrame.Angles(math.rad(8), 0, 0)
			end
			accPart.Parent = char
			local aw = Instance.new("WeldConstraint")
			aw.Part0 = attachPart
			aw.Part1 = accPart
			aw.Parent = accPart
		end
	end

	-- Checkpoint 3: Subtle toggleable V1 Race Ornament (Head / UpperTorso / Torso)
	local oldOrn = char:FindFirstChild("TarosRaceOrnament")
	if oldOrn then oldOrn:Destroy() end
	if session.profile.showRaceOrnament ~= false then
		local rDef = RaceRegistry.get(session.profile.raceId or session.profile.lineageId)
		local isHeadOrn = (rDef.id == "astral_elf" or rDef.id == "umbral_wraith" or rDef.id == "tideborn")
		local ornTarget = if isHeadOrn
			then (char:FindFirstChild("Head") :: BasePart?)
			else ((char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?)
		if ornTarget then
			local orn = Instance.new("Part")
			orn.Name = "TarosRaceOrnament"
			orn.CanCollide = false
			orn.Massless = true
			orn.TopSurface = Enum.SurfaceType.Smooth
			orn.BottomSurface = Enum.SurfaceType.Smooth
			PbrPalette.applySurface(orn, "TarosBrushedBrass", rDef.color)
			if rDef.id == "seraphic" then
				orn.Size = Vector3.new(1.85, 0.22, 0.22)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 1.05, 0.58)
			elseif rDef.id == "clockwork_automaton" then
				orn.Shape = Enum.PartType.Cylinder
				orn.Size = Vector3.new(0.20, 1.30, 1.30)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.15, 0.62) * CFrame.Angles(0, math.rad(90), 0)
			elseif rDef.id == "mortal_vanguard" then
				orn.Size = Vector3.new(2.25, 0.26, 0.65)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.68, 0)
			elseif isHeadOrn then
				orn.Size = Vector3.new(1.38, 0.18, 1.38)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.56, 0)
			else
				orn.Size = Vector3.new(1.25, 0.45, 0.18)
				orn.CFrame = ornTarget.CFrame * CFrame.new(0, 0.20, 0.58)
			end
			orn.Parent = char
			local ow = Instance.new("WeldConstraint")
			ow.Part0 = ornTarget
			ow.Part1 = orn
			ow.Parent = orn
		end
	end

	-- Remove legacy duplicate highlight so each character has strictly <= 1 Highlight (TarosCharacterHighlight via ZoanRigBuilder)
	local legacyHl = char:FindFirstChild("TarosHakiHighlight")
	if legacyHl then
		legacyHl:Destroy()
	end

	-- P0 Zoan form pass-through ("Base" | "Hybrid" | "FullBeast")
	local activeFruitDef = if session.profile.activeDevilFruitId then DevilFruitRegistry.get(session.profile.activeDevilFruitId) else nil
	local targetForm: ZoanRigBuilder.ZoanForm = if session.zoanTransformed and activeFruitDef and activeFruitDef.family == "Zoan"
		then (if session.zoanForm == "FullBeast" or session.zoanForm == "Hybrid" then session.zoanForm else "Hybrid")
		else "Base"
	if targetForm ~= "Base" and activeFruitDef then
		session.zoanForm = targetForm
		ZoanRigBuilder.applyTransformation(char, activeFruitDef.id, targetForm)
	else
		session.zoanForm = "Base"
		ZoanRigBuilder.clearTransformation(char)
	end

	-- Logia Elemental Weapon Limbs (with Buso obsidian coating when busoActive == true)
	local busoStage = if session.busoActive then session.profile.busoHakiStage else 0
	local isBusoActive = session.busoActive and session.profile.busoHakiStage >= 1
	if activeFruitDef and activeFruitDef.family == "Logia" and session.activeHotbarSlot ~= 3 then
		ZoanRigBuilder.applyLogiaWeaponLimb(char, activeFruitDef, isBusoActive)
	else
		ZoanRigBuilder.clearLogiaWeaponLimb(char)
	end

	-- Single-Highlight Priority Reconciliation & Progressive Buso Limb Coating (Buso Stage 5 > Zoan > Default)
	local customAura = AccessoriesAndPassives.getAuraColor(session.profile.activeAuraColorId)
	local auraOutlineCol = customAura.color
	local pathHex: string? = nil
	if session.profile.activePathwayId then
		local pDef = PathwayRegistry.get(session.profile.activePathwayId)
		if pDef and pDef.hex and pDef.hex[1] then
			pathHex = pDef.hex[1]
			if customAura.id == "obsidian" then
				auraOutlineCol = PathwayRegistry.hexToColor3(pDef.hex[1])
			end
		end
	end
	ZoanRigBuilder.applyBusoCoating(char, busoStage, auraOutlineCol)
	ZoanRigBuilder.applyPathwayAura(char, session.profile.pathwaySequence or 9, pathHex)
end

function PlayerDataService.applyDerivedStats(player: Player, healDelta: boolean?)
	local session = sessions[player]
	if not session then return end

	local derived = StatConfig.computeDerived(session.profile.stats)
	session.maxEnergy = derived.maxEnergy
	session.energy = math.min(session.energy, session.maxEnergy)

	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			local prevMax = hum.MaxHealth
			hum.MaxHealth = derived.maxHealth
			if healDelta and derived.maxHealth > prevMax then
				hum.Health = math.min(derived.maxHealth, hum.Health + (derived.maxHealth - prevMax))
			elseif hum.Health > derived.maxHealth then
				hum.Health = derived.maxHealth
			end
			local sprintMult = if session.sprinting then CombatConfig.SPRINT_SPEED_MULT else 1.0
			hum.WalkSpeed = CombatConfig.BASE_WALK_SPEED * derived.dashVelocityMult * sprintMult
		end
	end

	-- Replicate server-authoritative attributes & Roblox leaderstats (<= 64 attrs, <= 50 chars)
	player:SetAttribute("Verits", session.profile.verits)
	player:SetAttribute("Tarots", session.profile.tarots)
	player:SetAttribute("Aura", session.profile.aura)
	player:SetAttribute("CurrentSeaId", session.profile.currentSeaId)
	player:SetAttribute("LastIslandId", ProfileSchema_v2.sanitizeAttributeString(session.profile.lastIslandId))
	player:SetAttribute("RaceVersion", session.profile.raceVersion)
	StatService.ensureLeaderstats(player, session.profile.level, session.profile.aura, session.profile.verits)
	TitleService.replicateEquippedAttributes(player, {
		unlockedTitles = session.profile.unlockedTitles,
		equippedTitleId = session.profile.equippedTitleId,
		titlePlainWhite = session.profile.titlePlainWhite,
	})
end

function PlayerDataService.syncClient(player: Player)
	local session = sessions[player]
	if not session then return end

	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local hp = if hum then hum.Health else StatConfig.BASE_HEALTH
	local maxHp = if hum then hum.MaxHealth else StatConfig.BASE_HEALTH
	local dualRes = PathwayRegistry.hasDualTagResonance(session.profile.activePathwayId, session.profile.activeDevilFruitId)
	local duoState = AllyService.computeDuoResonance(player, function(other: Player): string?
		local s = sessions[other]
		return if s then s.profile.activePathwayId else nil
	end)

	local sAny: any = session
	local char = player.Character
	local isFlying = sAny.isFlying == true
		or player:GetAttribute("IsFlying") == true
		or (char ~= nil and char:GetAttribute("IsFlying") == true)
	local baseFlightSpeed = tonumber(sAny.baseFlightSpeed)
		or tonumber(player:GetAttribute("BaseFlightSpeed"))
		or (if char then tonumber(char:GetAttribute("BaseFlightSpeed")) else nil)
		or 0
	local fruitStock, fruitStockResetIn = AccessoriesAndPassives.getRotatingFruitStock(os.time(), PLAYABLE_FRUIT_IDS)
	player:SetAttribute("ActiveDevilFruitId", ProfileSchema_v2.sanitizeAttributeString(session.profile.activeDevilFruitId))
	local activeRaceId = session.profile.raceId or session.profile.lineageId or ProfileSchema_v2.DEFAULT_RACE_ID
	player:SetAttribute("RaceId", ProfileSchema_v2.sanitizeAttributeString(activeRaceId))

	local activeFDef = if session.profile.activeDevilFruitId and not DevArsenalConfig.isDeveloperFruit(session.profile.activeDevilFruitId)
		then DevilFruitRegistry.get(session.profile.activeDevilFruitId)
		else nil
	local fruitFam = if activeFDef then RaceRegistry.getFruitAffinityFamily(activeFDef) else nil
	local pathFam = if session.profile.activePathwayId and not DevArsenalConfig.isDeveloperPathway(session.profile.activePathwayId)
		then PathwaySanctumConfig.getFamilyForPathway(session.profile.activePathwayId)
		else nil
	local triTag = RaceRegistry.computeTriTagResonance(activeRaceId, fruitFam, pathFam, dualRes)
	local supState = sAny.presenceSuppressionState or {
		active = false,
		gap = 0,
		speedPenalty = 0,
		postureRegenPenalty = 0,
		sourceName = nil,
	}

	local potionReady = false
	if session.profile.activePathwayId then
		local curSeq = session.profile.pathwaySequence or 9
		local targetSeq = curSeq - 1
		local seaId = session.profile.currentSeaId or 1
		if targetSeq >= PotionRegistry.getSeaSequenceCeiling(seaId) then
			local potKey = PotionRegistry.getPotionKey(session.profile.activePathwayId, targetSeq)
			local recipe = PotionRegistry.getRecipe(targetSeq)
			local curMas = session.profile.masteryArchive["pathway:" .. session.profile.activePathwayId] or 1
			if recipe and (session.profile.elixirVault[potKey] or 0) > 0 and curMas >= recipe.masteryReq then
				if (recipe.digestionReq or 0) <= 0 or (session.profile.seq7DigestionPct or 0) >= recipe.digestionReq then
					potionReady = true
				end
			end
		end
	end
	player:SetAttribute("PotionReady", potionReady)
	local isAuthDev = AdminRBACService.isAuthorizedDeveloper(player)
	local devStunRem = math.max(0, (session.devTrueStunUntil or 0) - os.clock())
	player:SetAttribute("DevTrueStunned", devStunRem > 0)
	player:SetAttribute("AirJumpUnlocked", session.profile.airJumpUnlocked == true)
	player:SetAttribute("FlashStepUnlocked", session.profile.flashStepUnlocked == true)
	local aggregatedEquip = EquipmentStatAggregator.recalculate(session.profile, {
		lowHp = (hp / math.max(1, maxHp)) <= 0.45,
		isNight = player:GetAttribute("IsNight") == true,
	})
	local maxInstinctDodges = CombatConfig.INSTINCT_MAX_DODGES + aggregatedEquip.bonusInstinctDodges

	Remotes.getEvent("StateSync"):FireClient(player, {
		profile = session.profile,
		hp = math.floor(hp + 0.5),
		maxHp = math.floor(maxHp + 0.5),
		energy = math.floor(session.energy + 0.5),
		maxEnergy = math.floor(session.maxEnergy + 0.5),
		activeHotbarSlot = session.activeHotbarSlot,
		busoActive = session.busoActive,
		instinctActive = session.instinctActive,
		instinctDodges = session.instinctDodges,
		maxInstinctDodges = maxInstinctDodges,
		sprinting = session.sprinting,
		blocking = sAny.blocking == true,
		zoanTransformed = session.zoanTransformed,
		zoanForm = session.zoanForm,
		furyMeter = math.floor((tonumber(sAny.furyMeter) or 0) + 0.5),
		posture = math.floor((tonumber(sAny.posture) or 0) + 0.5),
		postureMax = math.floor(CombatConfig.HOLD_BLOCK_POSTURE_MAX * (1 + aggregatedEquip.postureMaxMult) + 0.5),
		logiaCharges = math.floor(tonumber(sAny.logiaBar) or 0),
		logiaMax = math.floor(tonumber(sAny.logiaBarMax) or 0),
		bufferedCounterKey = session.bufferedCounterKey,
		stunRemaining = math.max(0, (session.stunUntil or 0) - os.clock()),
		devTrueStunRemaining = devStunRem,
		isFlying = isFlying,
		baseFlightSpeed = baseFlightSpeed,
		observationUnlocked = session.profile.observationUnlocked == true,
		airJumpUnlocked = session.profile.airJumpUnlocked == true,
		flashStepUnlocked = session.profile.flashStepUnlocked == true,
		demigodUnlocked = session.profile.demigodUnlocked == true,
		ownedPermFruits = session.profile.ownedPermFruits,
		fruitStock = fruitStock,
		fruitStockResetIn = fruitStockResetIn,
		dualTagResonance = dualRes,
		triTagResonance = triTag,
		presenceSuppression = supState,
		showRaceOrnament = session.profile.showRaceOrnament ~= false,
		activeArtifactId = session.profile.activeArtifactId,
		ownedArtifacts = session.profile.ownedArtifacts,
		aggregatedEquip = aggregatedEquip,
		specialItems = session.profile.specialItems,
		bossAccessoryPity = session.profile.bossAccessoryPity,
		sealedRelicPity = session.profile.sealedRelicPity,
		masteryHourglassSecRemaining = session.profile.masteryHourglassSecRemaining,
		digestionBuffBonusPct = session.profile.digestionBuffBonusPct,
		digestionBuffExpiresAt = session.profile.digestionBuffExpiresAt,
		ownedBoats = session.profile.ownedBoats,
		selectedAmmoType = session.profile.selectedAmmoType,
		shipRespawnCooldownSec = math.max(0, 15.0 - (os.clock() - (session.lastShipSinkTime or 0))),
		selfDuoResonance = duoState.active,
		duoSelfBonus = duoState.selfBonus,
		duoRadiatedBonus = duoState.radiatedBonus,
		duoRadiatedStacks = duoState.radiatedStacks,
		duoTotalBonus = duoState.totalBonus,
		mobileUiScale = session.profile.mobileUiScale,
		fastMode = session.profile.fastMode,
		uiTheme = session.profile.uiTheme,
		potionReady = potionReady,
		isAuthorizedDev = isAuthDev,
		devRole = AdminRBACService.getRole(player),
		devFlags = if isAuthDev then session.devFlags else nil,
		xpForNext = StatConfig.getXpForNextLevel(session.profile.level),
	})
end

function PlayerDataService.notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(245, 206, 98),
	})
end

function PlayerDataService.addReagent(player: Player, reagentId: string, count: number)
	local session = sessions[player]
	if not session or typeof(reagentId) ~= "string" or count <= 0 then return end
	session.profile.alchemyReagents[reagentId] = (session.profile.alchemyReagents[reagentId] or 0) + math.floor(count)
	session.dirty = true
end

function PlayerDataService.addElixir(player: Player, potionKey: string, count: number)
	local session = sessions[player]
	if not session or typeof(potionKey) ~= "string" or count <= 0 then return end
	session.profile.elixirVault[potionKey] = (session.profile.elixirVault[potionKey] or 0) + math.floor(count)
	session.dirty = true
end

function PlayerDataService.addSpecialItem(player: Player, itemId: string, count: number): boolean
	local session = sessions[player]
	if not session or not ItemEffectCatalog.getSpecial(itemId) or count <= 0 then return false end
	session.profile.specialItems = session.profile.specialItems or {}
	session.profile.specialItems[itemId] = (session.profile.specialItems[itemId] or 0) + math.floor(count)
	session.dirty = true
	return true
end

local soulReadyNotified: { [Player]: number } = {}

function PlayerDataService.grantCharacterXp(player: Player, xpGain: number, masteryKey: string?, masteryGain: number?)
	local session = sessions[player]
	if not session then return end

	session.profile.xp += math.max(0, math.floor(xpGain))
	local leveledUp = false
	while session.profile.level < StatConfig.MAX_LEVEL and session.profile.xp >= StatConfig.getXpForNextLevel(session.profile.level) do
		session.profile.xp -= StatConfig.getXpForNextLevel(session.profile.level)
		session.profile.level += 1
		session.profile.statPoints += StatConfig.POINTS_PER_LEVEL
		leveledUp = true
	end

	-- Item-Specific Kill Mastery (Universal Per-Sea Cap: Sea 1 = 180, Sea 2 = 450, Sea 3 = 600)
	-- Mandatory Sequence Potion Gate: NEVER auto-promote pathwaySequence on mastery alone!
	if masteryKey and masteryGain and masteryGain > 0 then
		local seaId = session.profile.currentSeaId or 1
		local hgMult = if (session.profile.masteryHourglassSecRemaining or 0) > 0 then 2.0 else 1.0
		local effectiveGain = math.floor(masteryGain * hgMult + 0.5)
		local cur = session.profile.masteryArchive[masteryKey] or 1
		local nextVal = MasteryConfig.clampMasteryForSea(cur + effectiveGain, seaId)
		session.profile.masteryArchive[masteryKey] = nextVal
		if string.sub(masteryKey, 1, 6) == "melee:" and nextVal >= 180 then
			TitleService.unlock(player, session.profile :: any, "t007")
		elseif string.sub(masteryKey, 1, 7) == "weapon:" and nextVal >= 180 then
			TitleService.unlock(player, session.profile :: any, "t008")
		end
		if session.profile.activePathwayId and masteryKey == ("pathway:" .. session.profile.activePathwayId) then
			local curSeq = session.profile.pathwaySequence or 9
			local targetSeq = curSeq - 1
			local seaCeiling = PotionRegistry.getSeaSequenceCeiling(seaId)
			if targetSeq >= seaCeiling then
				local recipe = PotionRegistry.getRecipe(targetSeq)
				if recipe and nextVal >= recipe.masteryReq and soulReadyNotified[player] ~= targetSeq then
					soulReadyNotified[player] = targetSeq
					PlayerDataService.notify(
						player,
						string.format("[SOUL READY] Mastery Lv %d reached! Visit Old Neil on #2 Gull-Cry Lighthouse or drink your Seq %d Potion!", nextVal, targetSeq),
						Color3.fromRGB(102, 232, 248)
					)
				end
			end
		end
	end

	session.dirty = true
	if leveledUp then
		PlayerDataService.notify(
			player,
			string.format("LEVEL UP! Level %d (+%d Stat Points!)", session.profile.level, StatConfig.POINTS_PER_LEVEL),
			Color3.fromRGB(255, 222, 92)
		)
	end
	TitleService.checkProgressionUnlocks(player, session.profile :: any, session.profile.level, session.profile.aura, session.profile.verits, session.profile.tarots)
	PlayerDataService.applyDerivedStats(player, leveledUp)
	PlayerDataService.syncClient(player)
end

function PlayerDataService.recordMoveProficiency(player: Player, moveKey: string, gainPct: number)
	local session = sessions[player]
	if not session or typeof(moveKey) ~= "string" or moveKey == "" then
		return
	end
	local gain = math.max(0, tonumber(gainPct) or 0)
	if gain <= 0 then
		return
	end
	session.profile.moveProficiency = session.profile.moveProficiency or {}
	local cur = session.profile.moveProficiency[moveKey] or 0
	if cur >= 100 then
		return
	end
	local nextPct = math.clamp(cur + gain, 0, 100)
	session.profile.moveProficiency[moveKey] = nextPct
	session.dirty = true
end

-- Teleport player to their Persistent Home Point Anchor (both fresh join & death respawn!)
local function teleportToHomeAnchor(player: Player, character: Model)
	local session = sessions[player]
	if not session then return end
	local homeIsl = Islands.getById(session.profile.homeIslandId) or Islands.getByIndex(1)
	if homeIsl then
		local spawnPos = Islands.getHomeSpawnPosition(homeIsl)
		pcall(function()
			player:RequestStreamAroundAsync(spawnPos, 4)
		end)
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lookTarget = Vector3.new(homeIsl.center.X, spawnPos.Y, homeIsl.center.Z)
		if hrp then
			hrp.Anchored = true
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
			hrp.AssemblyLinearVelocity = Vector3.zero
			task.delay(0.55, function()
				if hrp and hrp.Parent then
					hrp.Anchored = false
				end
			end)
		else
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
		end
	end
end

function PlayerDataService.teleportToIsland(player: Player, islandId: string?): Islands.IslandDef?
	local session = sessions[player]
	if not session then return nil end
	local isl = (if typeof(islandId) == "string" and islandId ~= "" then Islands.getById(islandId) else nil)
		or Islands.getById(session.profile.homeIslandId)
		or Islands.getByIndex(1)
	if not isl then return nil end
	local character = player.Character
	if character then
		local spawnPos = Islands.getHomeSpawnPosition(isl)
		pcall(function()
			player:RequestStreamAroundAsync(spawnPos, 4)
		end)
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lookTarget = Vector3.new(isl.center.X, spawnPos.Y, isl.center.Z)
		if hrp then
			hrp.Anchored = true
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
			hrp.AssemblyLinearVelocity = Vector3.zero
			task.delay(0.55, function()
				if hrp and hrp.Parent then
					hrp.Anchored = false
				end
			end)
		else
			character:PivotTo(CFrame.lookAt(spawnPos, lookTarget))
		end
	end
	player:SetAttribute("LastIslandId", ProfileSchema_v2.sanitizeAttributeString(isl.id))
	return isl
end

function PlayerDataService.loadPlayer(player: Player)
	local loaded: any = nil
	local loadFailed = false
	if dataStore then
		local ds = dataStore :: DataStore
		local key = "firstsea_" .. tostring(player.UserId)
		local acquired = false
		local lastErr: any = nil

		for attempt = 1, LOCK_RETRY_ATTEMPTS do
			local nowUnix = os.time()
			local lockedByOther = false
			local ok, data = pcall(function()
				return ds:UpdateAsync(key, function(old: any)
					if typeof(old) == "table" then
						local lockId = old._sessionLockId
						local lockTime = tonumber(old._sessionLockTime) or 0
						if typeof(lockId) == "string" and lockId ~= "" and lockId ~= SERVER_LOCK_ID and (nowUnix - lockTime) < LOCK_STALE_SEC then
							-- Another live server currently holds the session lock; do not steal/overwrite
							lockedByOther = true
							return nil
						end
						old._sessionLockId = SERVER_LOCK_ID
						old._sessionLockTime = nowUnix
						return old
					end
					local fresh: any = createDefaultProfile()
					fresh._sessionLockId = SERVER_LOCK_ID
					fresh._sessionLockTime = nowUnix
					return fresh
				end)
			end)

			if ok and not lockedByOther then
				loaded = data
				acquired = true
				break
			end

			lastErr = if lockedByOther then "session locked by another active server" else data
			if attempt < LOCK_RETRY_ATTEMPTS then
				task.wait(LOCK_RETRY_BASE_SEC * attempt)
			end
		end

		if not acquired then
			loadFailed = true
			warn("[Taros] DataStore load failed for", player.Name, lastErr, "— write-guard enabled after", LOCK_RETRY_ATTEMPTS, "attempts.")
		end
	end

	local profile = sanitizeProfile(loaded)
	local isAuthDev = AdminRBACService.isAuthorizedDeveloper(player)
	local strippedReasons: { string } = {}
	if isAuthDev then
		if DevArsenalConfig.isDeveloperId(profile.activeDevilFruitId) or DevArsenalConfig.isDeveloperId(profile.activePathwayId) or profile.pathwaySequence == 0 then
			profile.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = true
		end
	else
		if DevArsenalConfig.isDeveloperFruit(profile.activeDevilFruitId) then
			table.insert(strippedReasons, "fruit=" .. tostring(profile.activeDevilFruitId))
			profile.activeDevilFruitId = profile.archivedDevPrevFruitId
		end
		if DevArsenalConfig.isDeveloperPathway(profile.activePathwayId) then
			table.insert(strippedReasons, "pathway=" .. tostring(profile.activePathwayId))
			profile.activePathwayId = profile.archivedDevPrevPathwayId
			local seaMinSeq = MasteryConfig.SEA_PLAYER_MIN_SEQ[profile.currentSeaId or 1] or 7
			profile.pathwaySequence = math.max(seaMinSeq, profile.archivedDevPrevSeq or 9)
		elseif profile.pathwaySequence == 0 then
			table.insert(strippedReasons, "seq=0")
			local seaMinSeq = MasteryConfig.SEA_PLAYER_MIN_SEQ[profile.currentSeaId or 1] or 7
			profile.pathwaySequence = seaMinSeq
		end
		profile.unlockedTitles[DevArsenalConfig.SHINMEI_TITLE_ID] = nil
	end

	local derived = StatConfig.computeDerived(profile.stats)
	local session: RuntimeSession = {
		profile = profile,
		energy = derived.maxEnergy,
		maxEnergy = derived.maxEnergy,
		activeHotbarSlot = 1,
		busoActive = false,
		instinctActive = false,
		instinctDodges = CombatConfig.INSTINCT_MAX_DODGES,
		sprinting = false,
		zoanTransformed = false,
		zoanForm = "Base",
		comboStep = 0,
		lastSwingTime = 0,
		parryUntil = 0,
		parryCooldownUntil = 0,
		iframeUntil = 0,
		dodgeCooldownUntil = 0,
		stunUntil = 0,
		bufferedCounterKey = nil,
		devTrueStunUntil = 0,
		devTrueStunCasterId = nil,
		devFlags = DevArsenalConfig.createDefaultDevFlags(),
		combatTagUntil = 0,
		permFruitSwapCooldownUntil = 0,
		channelLockUntil = 0,
		skillCooldowns = {},
		dirty = #strippedReasons > 0,
		loadFailed = loadFailed,
		sessionLockId = SERVER_LOCK_ID,
		lastLockRefresh = os.time(),
		lastShipSinkTime = 0,
		bootEntered = false,
	}
	sessions[player] = session

	if #strippedReasons > 0 then
		AdminRBACService.recordAudit(player, "None", "ProfileDevStrip", player.UserId, "stripped: " .. table.concat(strippedReasons, ", "))
	end

	if loadFailed then
		PlayerDataService.notify(player, "Cloud save temporarily locked/unavailable — session is read-only to protect your progress.", Color3.fromRGB(255, 168, 92))
	end

	local function onCharacterAdded(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
		task.defer(function()
			local cdMod = script.Parent and script.Parent:FindFirstChild("AbilityCooldownService")
			local okCd, cdSvc = false, nil
			if cdMod then
				okCd, cdSvc = pcall(require, cdMod)
			end
			if okCd and cdSvc and type(cdSvc.onPlayerRespawn) == "function" then
				cdSvc.onPlayerRespawn(player, (session :: any).lastDeathWasPvp == true)
			end
			(session :: any).lastDeathWasPvp = false
			teleportToHomeAnchor(player, character)
			PlayerDataService.applyDerivedStats(player, false)
			hum.Health = hum.MaxHealth
			PlayerDataService.updateVisuals(player)
			if session.profile.isFirstJoin == true then
				local isl1 = Islands.getByIndex(1)
				if isl1 then
					local spawnPos = Islands.getHomeSpawnPosition(isl1)
					local dunnTarget = Vector3.new(isl1.center.X, spawnPos.Y, isl1.center.Z)
					local dir = Vector3.new(dunnTarget.X - spawnPos.X, 0, dunnTarget.Z - spawnPos.Z)
					local fwd = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
					local dunnPos = spawnPos + fwd * 18
					Remotes.getEvent("OnboardingSync"):FireClient(player, {
						kind = "FirstJoinFocus",
						spawnPos = spawnPos,
						targetPos = dunnPos,
						showPierBeam = true,
					})
				end
				session.profile.isFirstJoin = false
				session.profile.onboardingFunnelStep = math.max(session.profile.onboardingFunnelStep or 1, 1)
				session.dirty = true
				TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 1, "SpawnedTingenPier")
			end
			PlayerDataService.syncClient(player)
		end)
		hum.HealthChanged:Connect(function()
			PlayerDataService.syncClient(player)
		end)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
	PlayerDataService.applyDerivedStats(player, false)
	PlayerDataService.syncClient(player)
end

local function buildSaveSnapshot(profile: PlayerProfile, releaseLock: boolean): { [string]: any }
	local snap: { [string]: any } = {}
	for k, v in pairs(profile :: any) do
		snap[k] = v
	end
	if releaseLock then
		snap._sessionLockId = nil
		snap._sessionLockTime = nil
	else
		snap._sessionLockId = SERVER_LOCK_ID
		snap._sessionLockTime = os.time()
	end
	return snap
end

function PlayerDataService.savePlayer(player: Player, releaseLock: boolean?)
	local session = sessions[player]
	if not session or not dataStore then return end
	if session.loadFailed then
		warn("[Taros] Write-guard blocked save for", player.Name, "(load failed or session locked by another server).")
		return
	end
	local shouldRelease = releaseLock == true
	local ds = dataStore :: DataStore
	local key = "firstsea_" .. tostring(player.UserId)
	local lostLock = false
	local saved = false
	local lastErr: any = nil

	for attempt = 1, LOCK_RETRY_ATTEMPTS do
		lostLock = false
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(old: any)
				if typeof(old) == "table" then
					local lockId = old._sessionLockId
					local lockTime = tonumber(old._sessionLockTime) or 0
					if typeof(lockId) == "string" and lockId ~= "" and lockId ~= session.sessionLockId and (os.time() - lockTime) < LOCK_STALE_SEC then
						-- Lost session lock to a newer server; refuse to overwrite
						lostLock = true
						return nil
					end
				end
				return buildSaveSnapshot(session.profile, shouldRelease)
			end)
		end)
		if lostLock then
			session.loadFailed = true
			warn("[Taros] Save aborted for", player.Name, "— session lock owned by another server.")
			return
		end
		if ok then
			saved = true
			break
		end
		lastErr = err
		if attempt < LOCK_RETRY_ATTEMPTS then
			task.wait(LOCK_RETRY_BASE_SEC * attempt)
		end
	end

	if saved then
		session.dirty = false
		session.lastLockRefresh = os.time()
	else
		warn("[Taros] Save skipped/failed for", player.Name, lastErr)
	end
end

function PlayerDataService.needsLockRefresh(player: Player): boolean
	local session = sessions[player]
	if not session or session.loadFailed then
		return false
	end
	return (os.time() - session.lastLockRefresh) >= LOCK_REFRESH_INTERVAL_SEC
end

-- Periodic session lock timestamp heartbeat so long clean/idle play sessions never hit the 600s stale-lock window
task.spawn(function()
	while true do
		task.wait(60)
		for _, p in ipairs(Players:GetPlayers()) do
			local s = sessions[p]
			if s and not s.loadFailed and (s.dirty or (os.time() - s.lastLockRefresh) >= LOCK_REFRESH_INTERVAL_SEC) then
				PlayerDataService.savePlayer(p, false)
			end
		end
	end
end)

function PlayerDataService.endSessionAndSave(player: Player)
	PlayerDataService.savePlayer(player, true)
end

function PlayerDataService.unloadPlayer(player: Player)
	PlayerDataService.savePlayer(player, true)
	sessions[player] = nil
	soulReadyNotified[player] = nil
end

function PlayerDataService.saveAll()
	for _, p in ipairs(Players:GetPlayers()) do
		PlayerDataService.savePlayer(p, false)
	end
end

return PlayerDataService
