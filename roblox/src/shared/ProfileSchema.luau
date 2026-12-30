--!strict
-- Cross-Sea Horizon Profile Schema (v3 — Plain-English Rebrand & Migration)
-- Supports Sea 1 (First Sea: Lv 1-1,850), Sea 2 (Grand Port Sea: Lv 1,850-3,250),
-- and Sea 3 (Star Harbor Sea: Lv 3,250-4,650) with JSON-safe string-keyed maps.

local Workspace = game:GetService("Workspace")
local GamepadComfortConfig = require(script.Parent:WaitForChild("GamepadComfortConfig"))

export type GateRequirement = {
	level: number,
	maxRankNum: number,
	rank7MasteryPct: number?,
	requiredBossIsland: number?,
}

export type SeaDef = {
	id: number,
	key: string,
	name: string,
	minLevel: number,
	maxLevel: number,
	maxPlayerRank: number,
	maxPlayerMasteryCap: number,
	placeIdAttr: string,
	unlockedByDefault: boolean,
	gateReq: GateRequirement?,
}

export type EligibilityItem = {
	id: string,
	label: string,
	met: boolean,
	currentText: string,
	requiredText: string,
}

export type ArchivedPathwayEntry = {
	rank: number,
	masteryLevel: number,
	masteryExp: number,
	masteryTuningProgress: number,
	moveProficiency: { [string]: number },
}

export type HorizonFields = {
	schemaVersion: number,
	currentSeaId: number,
	unlockedSeas: { [string]: boolean },
	raceId: string,
	raceVersion: number,
	activeCombatStyleId: string,
	ownedCombatStyles: { [string]: boolean },
	moveProficiency: { [string]: number },
	weaponTemperLevel: { [string]: number },
	rank7MasteryPct: number,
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
	archivedPathways: { [string]: ArchivedPathwayEntry },
	showRaceOrnament: boolean,
	activeRelicId: string?,
	ownedRelics: { [string]: boolean },
	bossAccessoryPity: { [string]: number },
	boundRelicPity: { [string]: number },
	herbGachaPity: { rare: number, legendary: number, mythical: number },
	herbGachaRarePity: number,
	herbGachaLegPity: number,
	herbGachaMythPity: number,
	lastIslandId: string,
	specialItems: { [string]: number },
	masteryHourglassSecRemaining: number,
	tuningBuffExpiresAt: number,
	tuningBuffBonusPct: number,
	ownedBoats: { [string]: boolean },
	selectedAmmoType: string,
	secretOrderId: string?,
	secretOrderName: string?,
	secretOrderColorId: string,
	pvpMercyUntil: number,
	discoveredIslands: { [string]: boolean },
	discoveredHerbs: { [string]: boolean },
	discoveredPathways: { [string]: boolean },
	claimedCodexMilestones: { [string]: boolean },
	controllerSkillMode: string,
	controllerAssistMode: string,
	hapticStrength: number,
	buildPresets: { [string]: any },
	awakenedMoves: { [string]: boolean },
	shipMods: { [string]: string },
	activeRiddleScroll: { [string]: any }?,
	cargoRunsCompleted: number,
	weaponInscriptions: { [string]: { affixes: { [string]: number }, keystone: string? } },
	awakenedMoveToggles: { [string]: { [string]: boolean } },
	auraTransferLedger: { [string]: { count: number, windowStartUtc: number } },
	IslandSecretsMask: { [string]: number },
	contrabandHeat: number,
}

export type UiThemeId = "VictorianTarotGold" | "HighContrastPvP"

local ProfileSchema = {}

ProfileSchema.SCHEMA_VERSION = 3
ProfileSchema.MAX_ATTRIBUTES = 64
ProfileSchema.MAX_ATTR_STRING_LEN = 50
ProfileSchema.DEFAULT_RACE_ID = "mortal_vanguard"
ProfileSchema.DEFAULT_COMBAT_STYLE_ID = "harbor_street_brawling"
ProfileSchema.DEFAULT_UI_THEME = "VictorianTarotGold" :: UiThemeId

function ProfileSchema.sanitizeUiTheme(rawTheme: any): UiThemeId
	if rawTheme == "HighContrastPvP" then return "HighContrastPvP" end
	return "VictorianTarotGold"
end

ProfileSchema.SEAS = {
	[1] = {
		id = 1,
		key = "sea1",
		name = "Place 1: First Sea",
		minLevel = 1,
		maxLevel = 1850,
		maxPlayerRank = 7,
		maxPlayerMasteryCap = 180,
		placeIdAttr = "Sea1PlaceId",
		unlockedByDefault = true,
		gateReq = nil,
	} :: SeaDef,
	[2] = {
		id = 2,
		key = "sea2",
		name = "Place 2: Grand Port Sea (Second Sea)",
		minLevel = 1850,
		maxLevel = 3250,
		maxPlayerRank = 4,
		maxPlayerMasteryCap = 450,
		placeIdAttr = "Sea2PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 1850,
			maxRankNum = 7,
			rank7MasteryPct = 100,
			requiredBossIsland = 20,
		},
	} :: SeaDef,
	[3] = {
		id = 3,
		key = "sea3",
		name = "Place 3: Star Harbor Sea (Third Sea)",
		minLevel = 3250,
		maxLevel = 4650,
		maxPlayerRank = 1,
		maxPlayerMasteryCap = 600,
		placeIdAttr = "Sea3PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 3250,
			maxRankNum = 4,
		},
	} :: SeaDef,
}

function ProfileSchema.createDefaultHorizonFields(): HorizonFields
	return {
		schemaVersion = ProfileSchema.SCHEMA_VERSION,
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		raceId = ProfileSchema.DEFAULT_RACE_ID,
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
		lastIslandId = "north_docks",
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
		controllerSkillMode = GamepadComfortConfig.DEFAULT_SKILL_MODE,
		controllerAssistMode = GamepadComfortConfig.DEFAULT_ASSIST_MODE,
		hapticStrength = GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH,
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
		IslandSecretsMask = {},
		contrabandHeat = 0,
	}
end

function ProfileSchema.sanitizeHorizonFields(raw: any, target: any)
	local defaults = ProfileSchema.createDefaultHorizonFields()
	target.schemaVersion = ProfileSchema.SCHEMA_VERSION

	if typeof(raw) ~= "table" then
		target.currentSeaId = defaults.currentSeaId
		target.unlockedSeas = defaults.unlockedSeas
		target.raceId = target.lineageId or defaults.raceId
		target.lineageId = target.raceId
		target.raceVersion = defaults.raceVersion
		target.activeCombatStyleId = defaults.activeCombatStyleId
		target.ownedCombatStyles = defaults.ownedCombatStyles
		target.moveProficiency = defaults.moveProficiency
		target.weaponTemperLevel = defaults.weaponTemperLevel
		target.rank7MasteryPct = defaults.rank7MasteryPct
		target.defeatedBossIslands = defaults.defeatedBossIslands
		target.transitTicketId = nil
		target.isFirstJoin = defaults.isFirstJoin
		target.onboardingFunnelStep = defaults.onboardingFunnelStep
		target.completedIslandQuests = defaults.completedIslandQuests
		target.alchemyReagents = defaults.alchemyReagents
		target.elixirVault = defaults.elixirVault
		target.bossPotionPity = defaults.bossPotionPity
		target.brewedPotionsCareerCount = defaults.brewedPotionsCareerCount
		target.lootedBossFullPotion = defaults.lootedBossFullPotion
		target.sea2AscensionSeal = defaults.sea2AscensionSeal
		target.archivedPathways = defaults.archivedPathways
		target.showRaceOrnament = defaults.showRaceOrnament
		target.activeRelicId = defaults.activeRelicId
		target.ownedRelics = defaults.ownedRelics
		target.bossAccessoryPity = defaults.bossAccessoryPity
		target.boundRelicPity = defaults.boundRelicPity
		target.herbGachaPity = defaults.herbGachaPity
		target.herbGachaRarePity = defaults.herbGachaRarePity
		target.herbGachaLegPity = defaults.herbGachaLegPity
		target.herbGachaMythPity = defaults.herbGachaMythPity
		target.lastIslandId = defaults.lastIslandId
		target.specialItems = defaults.specialItems
		target.masteryHourglassSecRemaining = defaults.masteryHourglassSecRemaining
		target.tuningBuffExpiresAt = defaults.tuningBuffExpiresAt
		target.tuningBuffBonusPct = defaults.tuningBuffBonusPct
		target.ownedBoats = defaults.ownedBoats
		target.selectedAmmoType = defaults.selectedAmmoType
		target.secretOrderId = defaults.secretOrderId
		target.secretOrderName = defaults.secretOrderName
		target.secretOrderColorId = defaults.secretOrderColorId
		target.pvpMercyUntil = defaults.pvpMercyUntil
		target.discoveredIslands = defaults.discoveredIslands
		target.discoveredHerbs = defaults.discoveredHerbs
		target.discoveredPathways = defaults.discoveredPathways
		target.claimedCodexMilestones = defaults.claimedCodexMilestones
		target.controllerSkillMode = defaults.controllerSkillMode
		target.controllerAssistMode = defaults.controllerAssistMode
		target.hapticStrength = defaults.hapticStrength
		target.buildPresets = defaults.buildPresets
		target.awakenedMoves = defaults.awakenedMoves
		target.shipMods = defaults.shipMods
		target.activeRiddleScroll = defaults.activeRiddleScroll
		target.cargoRunsCompleted = defaults.cargoRunsCompleted
		target.weaponInscriptions = defaults.weaponInscriptions
		target.awakenedMoveToggles = defaults.awakenedMoveToggles
		target.auraTransferLedger = defaults.auraTransferLedger
		target.IslandSecretsMask = defaults.IslandSecretsMask
		target.contrabandHeat = defaults.contrabandHeat
		target["skill" .. "Tree"] = nil
		target.unlockedSkillNodes = nil
		target.skillPoints = nil
		return
	end

	-- Current Sea ID (1..3)
	local rawSea = tonumber(raw.currentSeaId)
	if rawSea and ProfileSchema.SEAS[math.floor(rawSea)] then
		target.currentSeaId = math.floor(rawSea)
	else
		target.currentSeaId = defaults.currentSeaId
	end

	-- Unlocked Seas (JSON-safe string keys: sea1, sea2, sea3)
	local unlocked: { [string]: boolean } = { sea1 = true }
	if typeof(raw.unlockedSeas) == "table" then
		for k, v in pairs(raw.unlockedSeas) do
			if v == true then
				if k == "sea1" or k == "sea2" or k == "sea3" then
					unlocked[k] = true
				elseif k == 1 or k == "1" then
					unlocked.sea1 = true
				elseif k == 2 or k == "2" then
					unlocked.sea2 = true
				elseif k == 3 or k == "3" then
					unlocked.sea3 = true
				end
			end
		end
	end
	target.unlockedSeas = unlocked

	-- Race ID synchronized with lineageId for zero-loss migration
	local resolvedRace = if typeof(raw.raceId) == "string" and raw.raceId ~= ""
		then raw.raceId
		elseif typeof(target.lineageId) == "string" and target.lineageId ~= "" then target.lineageId
		elseif typeof(raw.lineageId) == "string" and raw.lineageId ~= "" then raw.lineageId
		else defaults.raceId
	target.raceId = resolvedRace
	target.lineageId = resolvedRace

	-- Race Version (1..4; V1 active in Sea 1, V2-V4 Horizon)
	local rawRaceVer = tonumber(raw.raceVersion)
	target.raceVersion = if rawRaceVer then math.clamp(math.floor(rawRaceVer), 1, 4) else defaults.raceVersion

	-- Combat Styles (owned styles & active style)
	local ownedStyles: { [string]: boolean } = { [ProfileSchema.DEFAULT_COMBAT_STYLE_ID] = true }
	if typeof(raw.ownedCombatStyles) == "table" then
		for sid, owned in pairs(raw.ownedCombatStyles) do
			if typeof(sid) == "string" and sid ~= "" and owned == true then ownedStyles[sid] = true end
		end
	end
	target.ownedCombatStyles = ownedStyles

	local rawStyle = raw.activeCombatStyleId
	if typeof(rawStyle) == "string" and ownedStyles[rawStyle] then
		target.activeCombatStyleId = rawStyle
	else
		target.activeCombatStyleId = defaults.activeCombatStyleId
	end

	-- Move Proficiency (0..100 per move key)
	local moveProf: { [string]: number } = {}
	if typeof(raw.moveProficiency) == "table" then
		for mk, mv in pairs(raw.moveProficiency) do
			if typeof(mk) == "string" and typeof(mv) == "number" and mv == mv then moveProf[mk] = math.clamp(mv, 0, 100) end
		end
	end
	target.moveProficiency = moveProf

	-- Weapon Star-Temper Level (0..5 per weaponId)
	local temper: { [string]: number } = {}
	if typeof(raw.weaponTemperLevel) == "table" then
		for wid, lv in pairs(raw.weaponTemperLevel) do
			if typeof(wid) == "string" and typeof(lv) == "number" and lv == lv then temper[wid] = math.clamp(math.floor(lv), 0, 5) end
		end
	end
	target.weaponTemperLevel = temper

	-- Rank 7 Path Mastery Progress (0..100%)
	local rawMastery = tonumber(raw.rank7MasteryPct)
	target.rank7MasteryPct = if rawMastery and rawMastery == rawMastery then math.clamp(rawMastery, 0, 100) else 0

	-- Defeated Boss Islands (JSON-safe string keys "1".."20")
	local bosses: { [string]: boolean } = {}
	if typeof(raw.defeatedBossIslands) == "table" then
		for bid, slain in pairs(raw.defeatedBossIslands) do
			if slain == true then
				local key = tostring(bid)
				local idx = tonumber(key)
				if idx and idx >= 1 and idx <= 20 then bosses[tostring(math.floor(idx))] = true end
			end
		end
	end
	target.defeatedBossIslands = bosses

	-- Optional ephemeral transit ticket ID (bounded length)
	if typeof(raw.transitTicketId) == "string" and raw.transitTicketId ~= "" then
		target.transitTicketId = ProfileSchema.sanitizeAttributeString(raw.transitTicketId)
	else
		target.transitTicketId = nil
	end

	-- First-join flag (profiles with progress default to false)
	if typeof(raw.isFirstJoin) == "boolean" then
		target.isFirstJoin = raw.isFirstJoin
	elseif (tonumber(raw.level) or 1) > 1 or raw.activePathwayId ~= nil or (tonumber(raw.verits) or 0) > 0 then
		target.isFirstJoin = false
	else
		target.isFirstJoin = true
	end

	local rawStep = tonumber(raw.onboardingFunnelStep)
	target.onboardingFunnelStep = if rawStep and rawStep == rawStep then math.clamp(math.floor(rawStep), 1, 5) else 1

	-- Completed Island Quests: [IslandId][QuestId] = count
	local completed: { [string]: { [string]: number } } = {}
	if typeof(raw.completedIslandQuests) == "table" then
		for islId, qmap in pairs(raw.completedIslandQuests) do
			if typeof(islId) == "string" and typeof(qmap) == "table" then
				local cleanMap: { [string]: number } = {}
				for qid, cnt in pairs(qmap) do
					if typeof(qid) == "string" and typeof(cnt) == "number" and cnt > 0 then cleanMap[qid] = math.floor(cnt) end
				end
				completed[islId] = cleanMap
			end
		end
	end
	target.completedIslandQuests = completed

	-- Alchemy Reagents (stackable integer counts)
	local reagents: { [string]: number } = {}
	if typeof(raw.alchemyReagents) == "table" then
		for rid, cnt in pairs(raw.alchemyReagents) do
			if typeof(rid) == "string" and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then reagents[rid] = math.floor(cnt) end
		end
	end
	target.alchemyReagents = reagents

	-- Ready-to-drink Rank Potions ("<PathwayId>_Rank<8..1>")
	local elixirs: { [string]: number } = {}
	if typeof(raw.elixirVault) == "table" then
		for pk, cnt in pairs(raw.elixirVault) do
			if typeof(pk) == "string" and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then elixirs[pk] = math.floor(cnt) end
		end
	end
	target.elixirVault = elixirs

	-- Boss Full-Potion Pity (JSON-safe string keys "8".."1")
	local pity: { [string]: number } = {}
	if typeof(raw.bossPotionPity) == "table" then
		for sk, cnt in pairs(raw.bossPotionPity) do
			local sn = tonumber(tostring(sk))
			if sn and sn >= 1 and sn <= 8 and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then pity[tostring(math.floor(sn))] = math.floor(cnt) end
		end
	end
	target.bossPotionPity = pity

	local rawBrew = tonumber(raw.brewedPotionsCareerCount)
	target.brewedPotionsCareerCount = if rawBrew and rawBrew == rawBrew then math.max(0, math.floor(rawBrew)) else 0
	target.lootedBossFullPotion = raw.lootedBossFullPotion == true
	target.sea2AscensionSeal = raw.sea2AscensionSeal == true

	-- Archived Pathways (preserves Rank, Mastery & Proficiency when switching)
	local archived: { [string]: ArchivedPathwayEntry } = {}
	if typeof(raw.archivedPathways) == "table" then
		for pid, rawEntry in pairs(raw.archivedPathways) do
			if typeof(pid) == "string" and pid ~= "" and typeof(rawEntry) == "table" then
				local entry = rawEntry :: { [string]: any }
				local mpClean: { [string]: number } = {}
				if typeof(entry.moveProficiency) == "table" then
					for mk, mv in pairs(entry.moveProficiency) do
						if typeof(mk) == "string" and typeof(mv) == "number" and mv == mv then mpClean[mk] = math.clamp(mv, 0, 100) end
					end
				end
				archived[pid] = {
					rank = math.clamp(math.floor(tonumber(entry.rank) or 9), 1, 9),
					masteryLevel = math.clamp(math.floor(tonumber(entry.masteryLevel) or 1), 1, 600),
					masteryExp = math.max(0, math.floor(tonumber(entry.masteryExp) or 0)),
					masteryTuningProgress = math.clamp(tonumber(entry.masteryTuningProgress) or 0, 0, 100),
					moveProficiency = mpClean,
				}
			end
		end
	end
	target.archivedPathways = archived

	-- Race Ornament visibility & Bound Relics
	target.showRaceOrnament = if typeof(raw.showRaceOrnament) == "boolean" then raw.showRaceOrnament else true
	if typeof(raw.activeRelicId) == "string" and raw.activeRelicId ~= "" then
		target.activeRelicId = raw.activeRelicId
	else
		target.activeRelicId = nil
	end
	local ownedRel: { [string]: boolean } = {}
	if typeof(raw.ownedRelics) == "table" then
		for aid, owned in pairs(raw.ownedRelics) do
			if typeof(aid) == "string" and aid ~= "" and owned == true then ownedRel[aid] = true end
		end
	end
	target.ownedRelics = ownedRel

	-- Boss Accessory Pity, Bound Relic Pity, Herb Gacha Pity, Special Items, Hourglass & Tuning Buff
	local accPity: { [string]: number } = {}
	if typeof(raw.bossAccessoryPity) == "table" then
		for k, v in pairs(raw.bossAccessoryPity) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then accPity[k] = math.clamp(math.floor(v), 0, 100) end
		end
	end
	target.bossAccessoryPity = accPity

	local relPity: { [string]: number } = {}
	if typeof(raw.boundRelicPity) == "table" then
		for k, v in pairs(raw.boundRelicPity) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then relPity[k] = math.clamp(math.floor(v), 0, 100) end
		end
	end
	target.boundRelicPity = relPity

	local rawPity = raw.herbGachaPity
	local flatRare = if typeof(raw.herbGachaRarePity) == "number" and raw.herbGachaRarePity == raw.herbGachaRarePity then math.clamp(math.floor(raw.herbGachaRarePity), 0, 10) else 0
	local flatLeg = if typeof(raw.herbGachaLegPity) == "number" and raw.herbGachaLegPity == raw.herbGachaLegPity then math.clamp(math.floor(raw.herbGachaLegPity), 0, 30) else 0
	local flatMyth = if typeof(raw.herbGachaMythPity) == "number" and raw.herbGachaMythPity == raw.herbGachaMythPity then math.clamp(math.floor(raw.herbGachaMythPity), 0, 120) else 0
	local pRare = if typeof(rawPity) == "table" and typeof(rawPity.rare) == "number" and rawPity.rare == rawPity.rare then math.clamp(math.floor(rawPity.rare), 0, 10) else flatRare
	local pLeg = if typeof(rawPity) == "table" and typeof(rawPity.legendary) == "number" and rawPity.legendary == rawPity.legendary then math.clamp(math.floor(rawPity.legendary), 0, 30) else flatLeg
	local pMyth = if typeof(rawPity) == "table" and typeof(rawPity.mythical) == "number" and rawPity.mythical == rawPity.mythical then math.clamp(math.floor(rawPity.mythical), 0, 120) else flatMyth
	target.herbGachaPity = { rare = pRare, legendary = pLeg, mythical = pMyth }
	target.herbGachaRarePity = pRare
	target.herbGachaLegPity = pLeg
	target.herbGachaMythPity = pMyth

	if typeof(raw.lastIslandId) == "string" and raw.lastIslandId ~= "" then
		local mapped = if raw.lastIslandId == "windmill_terrace" then "seagull_lighthouse" else raw.lastIslandId
		target.lastIslandId = mapped
	else
		target.lastIslandId = if typeof(target.homeIslandId) == "string" and target.homeIslandId ~= "" then target.homeIslandId else "north_docks"
	end

	local specItems: { [string]: number } = {}
	if typeof(raw.specialItems) == "table" then
		for k, v in pairs(raw.specialItems) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then specItems[k] = math.clamp(math.floor(v), 0, 9999) end
		end
	end
	target.specialItems = specItems

	local rawHg = tonumber(raw.masteryHourglassSecRemaining)
	target.masteryHourglassSecRemaining = if rawHg and rawHg == rawHg then math.clamp(math.floor(rawHg), 0, 86400) else 0

	local rawTuneExp = tonumber(raw.tuningBuffExpiresAt)
	target.tuningBuffExpiresAt = if rawTuneExp and rawTuneExp == rawTuneExp then math.max(0, math.floor(rawTuneExp)) else 0

	local rawTunePct = tonumber(raw.tuningBuffBonusPct)
	target.tuningBuffBonusPct = if rawTunePct and rawTunePct == rawTunePct then math.clamp(rawTunePct, 0, 0.30) else 0

	-- Permanent owned boats (always includes Ship_Dinghy) & selected ammo mode
	local ownedBoats: { [string]: boolean } = { Ship_Dinghy = true }
	if typeof(raw.ownedBoats) == "table" then
		for bid, owned in pairs(raw.ownedBoats) do
			if typeof(bid) == "string" and bid ~= "" and owned == true then ownedBoats[bid] = true end
		end
	end
	target.ownedBoats = ownedBoats

	local rawAmmo = raw.selectedAmmoType
	if rawAmmo == "Chain" or rawAmmo == "Grape" then
		target.selectedAmmoType = rawAmmo
	else
		target.selectedAmmoType = "Iron"
	end

	-- Secret Orders (Crews), 15m PvP Mercy Shield & Discovery Codex
	target.secretOrderId = if typeof(raw.secretOrderId) == "string" and raw.secretOrderId ~= "" then ProfileSchema.sanitizeAttributeString(raw.secretOrderId) else nil
	target.secretOrderName = if typeof(raw.secretOrderName) == "string" and raw.secretOrderName ~= "" then ProfileSchema.sanitizeAttributeString(raw.secretOrderName) else nil
	target.secretOrderColorId = if typeof(raw.secretOrderColorId) == "string" and raw.secretOrderColorId ~= "" then raw.secretOrderColorId else "tarot_gold"

	local rawMercy = tonumber(raw.pvpMercyUntil)
	target.pvpMercyUntil = if rawMercy and rawMercy == rawMercy then math.max(0, math.floor(rawMercy)) else 0

	local function copyBoolMap(src: any, base: { [string]: boolean }?): { [string]: boolean }
		local out: { [string]: boolean } = base or {}
		if typeof(src) == "table" then
			for k, v in pairs(src) do
				if typeof(k) == "string" and k ~= "" and v == true then out[k] = true end
			end
		end
		return out
	end
	target.discoveredIslands = copyBoolMap(raw.discoveredIslands, { north_docks = true })
	target.discoveredHerbs = copyBoolMap(raw.discoveredHerbs, {})
	target.discoveredPathways = copyBoolMap(raw.discoveredPathways, {})
	target.claimedCodexMilestones = copyBoolMap(raw.claimedCodexMilestones, {})
	target.controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(raw.controllerSkillMode)
	target.controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(raw.controllerAssistMode)
	target.hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(raw.hapticStrength)

	-- 3 named Build Preset slots ("PvP", "Boss Farm", "Naval")
	local presetsOut: { [string]: any } = {
		PvP = {},
		["Boss Farm"] = {},
		Naval = {},
	}
	if typeof(raw.buildPresets) == "table" then
		for _, slotName in ipairs({ "PvP", "Boss Farm", "Naval" }) do
			local slotData = raw.buildPresets[slotName]
			if typeof(slotData) == "table" then
				local cleanSlot: { [string]: any } = {}
				for k, v in pairs(slotData) do
					if typeof(k) == "string" and #k > 0 and #k <= 40 then
						local vt = typeof(v)
						if vt == "string" or vt == "boolean" or (vt == "number" and v == v and v ~= math.huge and v ~= -math.huge) then cleanSlot[k] = v end
					end
				end
				presetsOut[slotName] = cleanSlot
			end
		end
	end
	target.buildPresets = presetsOut

	-- Awakened moves map
	target.awakenedMoves = copyBoolMap(raw.awakenedMoves, {})

	-- Modular ship cosmetic/rig modifications (slot -> modId)
	local shipModsOut: { [string]: string } = {}
	if typeof(raw.shipMods) == "table" then
		for slot, modId in pairs(raw.shipMods) do
			if typeof(slot) == "string" and slot ~= "" and #slot <= 32 and typeof(modId) == "string" and modId ~= "" and #modId <= 48 then shipModsOut[slot] = modId end
		end
	end
	target.shipMods = shipModsOut

	-- Active Riddle Scroll (optional table or nil)
	if typeof(raw.activeRiddleScroll) == "table" then
		local cleanScroll: { [string]: any } = {}
		for k, v in pairs(raw.activeRiddleScroll) do
			if typeof(k) == "string" and #k > 0 and #k <= 32 then
				local vt = typeof(v)
				if vt == "string" then
					cleanScroll[k] = string.sub(v :: string, 1, 120)
				elseif (vt == "number" and v == v and v ~= math.huge and v ~= -math.huge) or vt == "boolean" then
					cleanScroll[k] = v
				end
			end
		end
		target.activeRiddleScroll = cleanScroll
	else
		target.activeRiddleScroll = nil
	end

	-- Completed Naval Cargo runs counter
	local rawCargo = tonumber(raw.cargoRunsCompleted)
	target.cargoRunsCompleted = if rawCargo and rawCargo == rawCargo then math.max(0, math.floor(rawCargo)) else 0

	-- Flat non-tree progression ledgers (weaponInscriptions, awakenedMoveToggles, auraTransferLedger)
	local inscriptionsOut: { [string]: { affixes: { [string]: number }, keystone: string? } } = {}
	if typeof(raw.weaponInscriptions) == "table" then
		for wid, entry in pairs(raw.weaponInscriptions) do
			if typeof(wid) == "string" and wid ~= "" and #wid <= 64 and typeof(entry) == "table" then
				local affixesOut: { [string]: number } = {}
				if typeof(entry.affixes) == "table" then
					for ak, av in pairs(entry.affixes) do
						if typeof(ak) == "string" and ak ~= "" and #ak <= 48 and typeof(av) == "number" and av == av and av ~= math.huge and av ~= -math.huge then affixesOut[ak] = av end
					end
				end
				local ks: string? = nil
				if typeof(entry.keystone) == "string" and entry.keystone ~= "" and #entry.keystone <= 64 then ks = entry.keystone end
				inscriptionsOut[wid] = { affixes = affixesOut, keystone = ks }
			end
		end
	end
	target.weaponInscriptions = inscriptionsOut

	local togglesOut: { [string]: { [string]: boolean } } = {}
	if typeof(raw.awakenedMoveToggles) == "table" then
		for kitId, moveMap in pairs(raw.awakenedMoveToggles) do
			if typeof(kitId) == "string" and kitId ~= "" and #kitId <= 64 and typeof(moveMap) == "table" then
				local cleanMoves: { [string]: boolean } = {}
				for mk, mv in pairs(moveMap) do
					if typeof(mk) == "string" and mk ~= "" and #mk <= 32 and typeof(mv) == "boolean" then cleanMoves[mk] = mv end
				end
				togglesOut[kitId] = cleanMoves
			end
		end
	end
	target.awakenedMoveToggles = togglesOut

	local transferOut: { [string]: { count: number, windowStartUtc: number } } = {}
	if typeof(raw.auraTransferLedger) == "table" then
		for tk, rawEntry in pairs(raw.auraTransferLedger) do
			if typeof(tk) == "string" and tk ~= "" and #tk <= 64 and typeof(rawEntry) == "table" then
				local entry = rawEntry :: { [string]: any }
				local rawCnt = tonumber(entry.count)
				local rawWin = tonumber(entry.windowStartUtc)
				local cnt = if rawCnt and rawCnt == rawCnt and rawCnt ~= math.huge and rawCnt ~= -math.huge then math.max(0, math.floor(rawCnt)) else 0
				local win = if rawWin and rawWin == rawWin and rawWin ~= math.huge and rawWin ~= -math.huge then math.max(0, math.floor(rawWin)) else 0
				transferOut[tk] = { count = cnt, windowStartUtc = win }
			end
		end
	end
	target.auraTransferLedger = transferOut

	-- 3-bit IslandSecretsMask per island id (clamped integer 0..7)
	local secretsOut: { [string]: number } = {}
	if typeof(raw.IslandSecretsMask) == "table" then
		for islId, rawMask in pairs(raw.IslandSecretsMask) do
			if typeof(islId) == "string" and islId ~= "" and #islId <= 48 and typeof(rawMask) == "number" and rawMask == rawMask and rawMask ~= math.huge and rawMask ~= -math.huge then
				local m = math.clamp(math.floor(rawMask), 0, 7)
				if m > 0 then secretsOut[islId] = m end
			end
		end
	end
	target.IslandSecretsMask = secretsOut

	-- Server-authoritative Contraband Convergence Heat (0..100)
	local rawHeat = tonumber(raw.contrabandHeat)
	target.contrabandHeat = if rawHeat and rawHeat == rawHeat and rawHeat ~= math.huge and rawHeat ~= -math.huge then math.clamp(rawHeat, 0, 100) else 0

	-- Explicitly clear deprecated branching fields (zero branching anywhere)
	target["skill" .. "Tree"] = nil
	target.unlockedSkillNodes = nil
	target.skillPoints = nil
end

function ProfileSchema.getSea(seaId: number): SeaDef
	local idx = math.floor(tonumber(seaId) or 1)
	return ProfileSchema.SEAS[idx] or ProfileSchema.SEAS[1]
end

function ProfileSchema.getPlaceId(seaId: number): number
	local sea = ProfileSchema.getSea(seaId)
	local ok, val = pcall(function() return Workspace:GetAttribute(sea.placeIdAttr) end)
	if ok and typeof(val) == "number" and val == val and val > 0 then return math.floor(val) end
	return 0
end

function ProfileSchema.sanitizeAttributeString(val: string?): string
	if typeof(val) ~= "string" then return "" end
	if #val > ProfileSchema.MAX_ATTR_STRING_LEN then return string.sub(val, 1, ProfileSchema.MAX_ATTR_STRING_LEN) end
	return val
end

function ProfileSchema.checkSea2Eligibility(profile: any): (boolean, { EligibilityItem })
	local p = if typeof(profile) == "table" then profile else {}
	local req = ProfileSchema.SEAS[2].gateReq :: GateRequirement

	local level = tonumber(p.level) or 1
	local levelMet = level >= req.level

	local rank = tonumber(p.pathwayRank)
	local rankMet = (rank ~= nil and rank <= req.maxRankNum)

	local masteryReq = req.rank7MasteryPct or 100
	local mastery = tonumber(p.rank7MasteryPct) or 0
	local masteryMet = mastery >= masteryReq

	local bossKey = tostring(req.requiredBossIsland or 20)
	local bosses = p.defeatedBossIslands
	local bossMet = (typeof(bosses) == "table" and bosses[bossKey] == true)

	local checklist: { EligibilityItem } = {
		{
			id = "level",
			label = "Character Level",
			met = levelMet,
			currentText = string.format("Lv %d", math.floor(level)),
			requiredText = string.format("Lv %d", req.level),
		},
		{
			id = "pathway_rank",
			label = "Pathway Rank",
			met = rankMet,
			currentText = if rank then string.format("Rank %d", math.floor(rank)) else "Uninitiated (None)",
			requiredText = string.format("Rank %d or higher", req.maxRankNum),
		},
		{
			id = "rank7_mastery",
			label = "Rank-7 Path Mastery",
			met = masteryMet,
			currentText = string.format("%d%%", math.floor(mastery + 0.5)),
			requiredText = string.format("%d%%", masteryReq),
		},
		{
			id = "boss_20",
			label = "Island #20 Starlight Boss",
			met = bossMet,
			currentText = if bossMet then "Defeated" else "Not Defeated",
			requiredText = "Defeat Island #20 Boss",
		},
	}

	return (levelMet and rankMet and masteryMet and bossMet), checklist
end

return ProfileSchema
