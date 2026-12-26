--!strict
-- Cross-Sea Horizon Profile Schema (v2)
-- Supports Sea 1 (First Sea: Lv 1-1,850), Sea 2 (Fog-Shattered Archipelago: Lv 1,850-3,250),
-- and Sea 3 (Astral Rim & Abyssal Crown: Lv 3,250-4,650) with JSON-safe string-keyed maps.

local Workspace = game:GetService("Workspace")
local GamepadComfortConfig = require(script.Parent:WaitForChild("GamepadComfortConfig"))

export type GateRequirement = {
	level: number,
	maxSequenceNum: number,
	seq7DigestionPct: number?,
	requiredBossIsland: number?,
}

export type SeaDef = {
	id: number,
	key: string,
	name: string,
	minLevel: number,
	maxLevel: number,
	maxPlayerSequence: number,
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
	sequence: number,
	masteryLevel: number,
	masteryExp: number,
	digestionProgress: number,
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
	archivedPathways: { [string]: ArchivedPathwayEntry },
	showRaceOrnament: boolean,
	activeArtifactId: string?,
	ownedArtifacts: { [string]: boolean },
	bossAccessoryPity: { [string]: number },
	sealedRelicPity: { [string]: number },
	fruitGachaPity: { rare: number, legendary: number, mythical: number },
	fruitGachaRarePity: number,
	fruitGachaLegPity: number,
	fruitGachaMythPity: number,
	lastIslandId: string,
	specialItems: { [string]: number },
	masteryHourglassSecRemaining: number,
	digestionBuffExpiresAt: number,
	digestionBuffBonusPct: number,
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

export type UiThemeId = "VictorianTarotGold" | "HighContrastPvP"

local ProfileSchema_v2 = {}

ProfileSchema_v2.SCHEMA_VERSION = 2
ProfileSchema_v2.MAX_ATTRIBUTES = 64
ProfileSchema_v2.MAX_ATTR_STRING_LEN = 50
ProfileSchema_v2.DEFAULT_RACE_ID = "mortal_vanguard"
ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID = "tingen_street_brawling"
ProfileSchema_v2.DEFAULT_UI_THEME = "VictorianTarotGold" :: UiThemeId

function ProfileSchema_v2.sanitizeUiTheme(rawTheme: any): UiThemeId
	if rawTheme == "HighContrastPvP" then
		return "HighContrastPvP"
	end
	return "VictorianTarotGold"
end

ProfileSchema_v2.SEAS = {
	[1] = {
		id = 1,
		key = "sea1",
		name = "Place 1: Unified Horizon (First Sea)",
		minLevel = 1,
		maxLevel = 1850,
		maxPlayerSequence = 7,
		maxPlayerMasteryCap = 180,
		placeIdAttr = "Sea1PlaceId",
		unlockedByDefault = true,
		gateReq = nil,
	} :: SeaDef,
	[2] = {
		id = 2,
		key = "sea2",
		name = "Place 2: The Fog-Shattered Archipelago (Second Sea)",
		minLevel = 1850,
		maxLevel = 3250,
		maxPlayerSequence = 4,
		maxPlayerMasteryCap = 450,
		placeIdAttr = "Sea2PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 1850,
			maxSequenceNum = 7,
			seq7DigestionPct = 100,
			requiredBossIsland = 20,
		},
	} :: SeaDef,
	[3] = {
		id = 3,
		key = "sea3",
		name = "Place 3: The Astral Rim & Abyssal Crown (Third Sea)",
		minLevel = 3250,
		maxLevel = 4650,
		maxPlayerSequence = 1,
		maxPlayerMasteryCap = 600,
		placeIdAttr = "Sea3PlaceId",
		unlockedByDefault = false,
		gateReq = {
			level = 3250,
			maxSequenceNum = 4,
		},
	} :: SeaDef,
}

function ProfileSchema_v2.createDefaultHorizonFields(): HorizonFields
	return {
		schemaVersion = ProfileSchema_v2.SCHEMA_VERSION,
		currentSeaId = 1,
		unlockedSeas = { sea1 = true },
		raceId = ProfileSchema_v2.DEFAULT_RACE_ID,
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
		lastIslandId = "tingen_docks",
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
		controllerSkillMode = GamepadComfortConfig.DEFAULT_SKILL_MODE,
		controllerAssistMode = GamepadComfortConfig.DEFAULT_ASSIST_MODE,
		hapticStrength = GamepadComfortConfig.DEFAULT_HAPTIC_STRENGTH,
	}
end

function ProfileSchema_v2.sanitizeHorizonFields(raw: any, target: any)
	local defaults = ProfileSchema_v2.createDefaultHorizonFields()
	target.schemaVersion = ProfileSchema_v2.SCHEMA_VERSION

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
		target.seq7DigestionPct = defaults.seq7DigestionPct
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
		target.activeArtifactId = defaults.activeArtifactId
		target.ownedArtifacts = defaults.ownedArtifacts
		target.bossAccessoryPity = defaults.bossAccessoryPity
		target.sealedRelicPity = defaults.sealedRelicPity
		target.specialItems = defaults.specialItems
		target.masteryHourglassSecRemaining = defaults.masteryHourglassSecRemaining
		target.digestionBuffExpiresAt = defaults.digestionBuffExpiresAt
		target.digestionBuffBonusPct = defaults.digestionBuffBonusPct
		target.ownedBoats = defaults.ownedBoats
		target.selectedAmmoType = defaults.selectedAmmoType
		target.secretOrderId = defaults.secretOrderId
		target.secretOrderName = defaults.secretOrderName
		target.secretOrderColorId = defaults.secretOrderColorId
		target.pvpMercyUntil = defaults.pvpMercyUntil
		target.discoveredIslands = defaults.discoveredIslands
		target.discoveredFruits = defaults.discoveredFruits
		target.discoveredPathways = defaults.discoveredPathways
		target.claimedCodexMilestones = defaults.claimedCodexMilestones
		return
	end

	-- Current Sea ID (1..3)
	local rawSea = tonumber(raw.currentSeaId)
	if rawSea and ProfileSchema_v2.SEAS[math.floor(rawSea)] then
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

	-- Race ID synchronized with legacy lineageId for zero-loss migration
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
	local ownedStyles: { [string]: boolean } = { [ProfileSchema_v2.DEFAULT_COMBAT_STYLE_ID] = true }
	if typeof(raw.ownedCombatStyles) == "table" then
		for sid, owned in pairs(raw.ownedCombatStyles) do
			if typeof(sid) == "string" and sid ~= "" and owned == true then
				ownedStyles[sid] = true
			end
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
			if typeof(mk) == "string" and typeof(mv) == "number" and mv == mv then
				moveProf[mk] = math.clamp(mv, 0, 100)
			end
		end
	end
	target.moveProficiency = moveProf

	-- Weapon Star-Temper Level (0..5 per weaponId)
	local temper: { [string]: number } = {}
	if typeof(raw.weaponTemperLevel) == "table" then
		for wid, lv in pairs(raw.weaponTemperLevel) do
			if typeof(wid) == "string" and typeof(lv) == "number" and lv == lv then
				temper[wid] = math.clamp(math.floor(lv), 0, 5)
			end
		end
	end
	target.weaponTemperLevel = temper

	-- Sequence 7 Acting Digestion Progress (0..100%)
	local rawDig = tonumber(raw.seq7DigestionPct)
	target.seq7DigestionPct = if rawDig and rawDig == rawDig then math.clamp(rawDig, 0, 100) else 0

	-- Defeated Boss Islands (JSON-safe string keys "1".."20")
	local bosses: { [string]: boolean } = {}
	if typeof(raw.defeatedBossIslands) == "table" then
		for bid, slain in pairs(raw.defeatedBossIslands) do
			if slain == true then
				local key = tostring(bid)
				local idx = tonumber(key)
				if idx and idx >= 1 and idx <= 20 then
					bosses[tostring(math.floor(idx))] = true
				end
			end
		end
	end
	target.defeatedBossIslands = bosses

	-- Optional ephemeral transit ticket ID (bounded length)
	if typeof(raw.transitTicketId) == "string" and raw.transitTicketId ~= "" then
		target.transitTicketId = ProfileSchema_v2.sanitizeAttributeString(raw.transitTicketId)
	else
		target.transitTicketId = nil
	end

	-- Checkpoint 2B: First-join flag (legacy profiles with progress default to false)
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
					if typeof(qid) == "string" and typeof(cnt) == "number" and cnt > 0 then
						cleanMap[qid] = math.floor(cnt)
					end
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
			if typeof(rid) == "string" and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then
				reagents[rid] = math.floor(cnt)
			end
		end
	end
	target.alchemyReagents = reagents

	-- Ready-to-drink Sequence Potions ("<PathwayId>_Seq<8..1>")
	local elixirs: { [string]: number } = {}
	if typeof(raw.elixirVault) == "table" then
		for pk, cnt in pairs(raw.elixirVault) do
			if typeof(pk) == "string" and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then
				elixirs[pk] = math.floor(cnt)
			end
		end
	end
	target.elixirVault = elixirs

	-- Boss Full-Potion Pity (JSON-safe string keys "8".."1")
	local pity: { [string]: number } = {}
	if typeof(raw.bossPotionPity) == "table" then
		for sk, cnt in pairs(raw.bossPotionPity) do
			local sn = tonumber(tostring(sk))
			if sn and sn >= 1 and sn <= 8 and typeof(cnt) == "number" and cnt == cnt and cnt > 0 then
				pity[tostring(math.floor(sn))] = math.floor(cnt)
			end
		end
	end
	target.bossPotionPity = pity

	local rawBrew = tonumber(raw.brewedPotionsCareerCount)
	target.brewedPotionsCareerCount = if rawBrew and rawBrew == rawBrew then math.max(0, math.floor(rawBrew)) else 0
	target.lootedBossFullPotion = raw.lootedBossFullPotion == true
	target.sea2AscensionSeal = raw.sea2AscensionSeal == true

	-- Archived Pathways (preserves Sequence, Mastery & Proficiency when switching)
	local archived: { [string]: ArchivedPathwayEntry } = {}
	if typeof(raw.archivedPathways) == "table" then
		for pid, entry in pairs(raw.archivedPathways) do
			if typeof(pid) == "string" and pid ~= "" and typeof(entry) == "table" then
				local mpClean: { [string]: number } = {}
				if typeof(entry.moveProficiency) == "table" then
					for mk, mv in pairs(entry.moveProficiency) do
						if typeof(mk) == "string" and typeof(mv) == "number" and mv == mv then
							mpClean[mk] = math.clamp(mv, 0, 100)
						end
					end
				end
				archived[pid] = {
					sequence = math.clamp(math.floor(tonumber(entry.sequence) or 9), 1, 9),
					masteryLevel = math.clamp(math.floor(tonumber(entry.masteryLevel) or 1), 1, 600),
					masteryExp = math.max(0, math.floor(tonumber(entry.masteryExp) or 0)),
					digestionProgress = math.clamp(tonumber(entry.digestionProgress) or 0, 0, 100),
					moveProficiency = mpClean,
				}
			end
		end
	end
	target.archivedPathways = archived

	-- Checkpoint 3: Race Ornament visibility & Sealed Artifacts
	target.showRaceOrnament = if typeof(raw.showRaceOrnament) == "boolean" then raw.showRaceOrnament else true
	if typeof(raw.activeArtifactId) == "string" and raw.activeArtifactId ~= "" then
		target.activeArtifactId = raw.activeArtifactId
	else
		target.activeArtifactId = nil
	end
	local ownedArt: { [string]: boolean } = {}
	if typeof(raw.ownedArtifacts) == "table" then
		for aid, owned in pairs(raw.ownedArtifacts) do
			if typeof(aid) == "string" and aid ~= "" and owned == true then
				ownedArt[aid] = true
			end
		end
	end
	target.ownedArtifacts = ownedArt

	-- Checkpoint 3B: Boss Accessory Pity, Sealed Relic Pity, Special Utility Items, Hourglass & Digestion Buff
	local accPity: { [string]: number } = {}
	if typeof(raw.bossAccessoryPity) == "table" then
		for k, v in pairs(raw.bossAccessoryPity) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then
				accPity[k] = math.clamp(math.floor(v), 0, 100)
			end
		end
	end
	target.bossAccessoryPity = accPity

	local relPity: { [string]: number } = {}
	if typeof(raw.sealedRelicPity) == "table" then
		for k, v in pairs(raw.sealedRelicPity) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then
				relPity[k] = math.clamp(math.floor(v), 0, 100)
			end
		end
	end
	target.sealedRelicPity = relPity
	local rawPity = raw.fruitGachaPity
	local flatRare = if typeof(raw.fruitGachaRarePity) == "number" and raw.fruitGachaRarePity == raw.fruitGachaRarePity then math.clamp(math.floor(raw.fruitGachaRarePity), 0, 10) else 0
	local flatLeg = if typeof(raw.fruitGachaLegPity) == "number" and raw.fruitGachaLegPity == raw.fruitGachaLegPity then math.clamp(math.floor(raw.fruitGachaLegPity), 0, 30) else 0
	local flatMyth = if typeof(raw.fruitGachaMythPity) == "number" and raw.fruitGachaMythPity == raw.fruitGachaMythPity then math.clamp(math.floor(raw.fruitGachaMythPity), 0, 120) else 0
	local pRare = if typeof(rawPity) == "table" and typeof(rawPity.rare) == "number" and rawPity.rare == rawPity.rare then math.clamp(math.floor(rawPity.rare), 0, 10) else flatRare
	local pLeg = if typeof(rawPity) == "table" and typeof(rawPity.legendary) == "number" and rawPity.legendary == rawPity.legendary then math.clamp(math.floor(rawPity.legendary), 0, 30) else flatLeg
	local pMyth = if typeof(rawPity) == "table" and typeof(rawPity.mythical) == "number" and rawPity.mythical == rawPity.mythical then math.clamp(math.floor(rawPity.mythical), 0, 120) else flatMyth
	target.fruitGachaPity = { rare = pRare, legendary = pLeg, mythical = pMyth }
	target.fruitGachaRarePity = pRare
	target.fruitGachaLegPity = pLeg
	target.fruitGachaMythPity = pMyth

	if typeof(raw.lastIslandId) == "string" and raw.lastIslandId ~= "" then
		local mapped = if raw.lastIslandId == "windmill_terrace" then "gull_cry_lighthouse" else raw.lastIslandId
		target.lastIslandId = mapped
	else
		target.lastIslandId = if typeof(target.homeIslandId) == "string" and target.homeIslandId ~= "" then target.homeIslandId else "tingen_docks"
	end

	local specItems: { [string]: number } = {}
	if typeof(raw.specialItems) == "table" then
		for k, v in pairs(raw.specialItems) do
			if typeof(k) == "string" and k ~= "" and typeof(v) == "number" and v == v and v > 0 then
				specItems[k] = math.clamp(math.floor(v), 0, 9999)
			end
		end
	end
	target.specialItems = specItems

	local rawHg = tonumber(raw.masteryHourglassSecRemaining)
	target.masteryHourglassSecRemaining = if rawHg and rawHg == rawHg then math.clamp(math.floor(rawHg), 0, 86400) else 0

	local rawDigExp = tonumber(raw.digestionBuffExpiresAt)
	target.digestionBuffExpiresAt = if rawDigExp and rawDigExp == rawDigExp then math.max(0, math.floor(rawDigExp)) else 0

	local rawDigPct = tonumber(raw.digestionBuffBonusPct)
	target.digestionBuffBonusPct = if rawDigPct and rawDigPct == rawDigPct then math.clamp(rawDigPct, 0, 0.30) else 0

	-- Checkpoint 4: Permanent owned boats (always includes Ship_Dinghy) & selected ammo mode
	local ownedBoats: { [string]: boolean } = { Ship_Dinghy = true }
	if typeof(raw.ownedBoats) == "table" then
		for bid, owned in pairs(raw.ownedBoats) do
			if typeof(bid) == "string" and bid ~= "" and owned == true then
				ownedBoats[bid] = true
			end
		end
	end
	target.ownedBoats = ownedBoats

	local rawAmmo = raw.selectedAmmoType
	if rawAmmo == "Chain" or rawAmmo == "Grape" then
		target.selectedAmmoType = rawAmmo
	else
		target.selectedAmmoType = "Iron"
	end

	-- Checkpoint 5: Secret Orders (Crews), 15m PvP Mercy Shield & Discovery Codex
	target.secretOrderId = if typeof(raw.secretOrderId) == "string" and raw.secretOrderId ~= ""
		then ProfileSchema_v2.sanitizeAttributeString(raw.secretOrderId)
		else nil
	target.secretOrderName = if typeof(raw.secretOrderName) == "string" and raw.secretOrderName ~= ""
		then ProfileSchema_v2.sanitizeAttributeString(raw.secretOrderName)
		else nil
	target.secretOrderColorId = if typeof(raw.secretOrderColorId) == "string" and raw.secretOrderColorId ~= ""
		then raw.secretOrderColorId
		else "tarot_gold"

	local rawMercy = tonumber(raw.pvpMercyUntil)
	target.pvpMercyUntil = if rawMercy and rawMercy == rawMercy then math.max(0, math.floor(rawMercy)) else 0

	local function copyBoolMap(src: any, base: { [string]: boolean }?): { [string]: boolean }
		local out: { [string]: boolean } = base or {}
		if typeof(src) == "table" then
			for k, v in pairs(src) do
				if typeof(k) == "string" and k ~= "" and v == true then
					out[k] = true
				end
			end
		end
		return out
	end
	target.discoveredIslands = copyBoolMap(raw.discoveredIslands, { tingen_docks = true })
	target.discoveredFruits = copyBoolMap(raw.discoveredFruits, {})
	target.discoveredPathways = copyBoolMap(raw.discoveredPathways, {})
	target.claimedCodexMilestones = copyBoolMap(raw.claimedCodexMilestones, {})
	target.controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(raw.controllerSkillMode)
	target.controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(raw.controllerAssistMode)
	target.hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(raw.hapticStrength)
end

function ProfileSchema_v2.getSea(seaId: number): SeaDef
	local idx = math.floor(tonumber(seaId) or 1)
	return ProfileSchema_v2.SEAS[idx] or ProfileSchema_v2.SEAS[1]
end

function ProfileSchema_v2.getPlaceId(seaId: number): number
	local sea = ProfileSchema_v2.getSea(seaId)
	local ok, val = pcall(function()
		return Workspace:GetAttribute(sea.placeIdAttr)
	end)
	if ok and typeof(val) == "number" and val == val and val > 0 then
		return math.floor(val)
	end
	return 0
end

function ProfileSchema_v2.sanitizeAttributeString(val: string?): string
	if typeof(val) ~= "string" then
		return ""
	end
	if #val > ProfileSchema_v2.MAX_ATTR_STRING_LEN then
		return string.sub(val, 1, ProfileSchema_v2.MAX_ATTR_STRING_LEN)
	end
	return val
end

function ProfileSchema_v2.checkSea2Eligibility(profile: any): (boolean, { EligibilityItem })
	local p = if typeof(profile) == "table" then profile else {}
	local req = ProfileSchema_v2.SEAS[2].gateReq :: GateRequirement

	local level = tonumber(p.level) or 1
	local levelMet = level >= req.level

	local seq = tonumber(p.pathwaySequence)
	local seqMet = (seq ~= nil and seq <= req.maxSequenceNum)

	local digReq = req.seq7DigestionPct or 100
	local dig = tonumber(p.seq7DigestionPct) or 0
	local digMet = dig >= digReq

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
			id = "pathway_seq",
			label = "Pathway Sequence",
			met = seqMet,
			currentText = if seq then string.format("Seq %d", math.floor(seq)) else "Mortal (None)",
			requiredText = string.format("Seq %d or higher", req.maxSequenceNum),
		},
		{
			id = "seq7_digestion",
			label = "Seq-7 Acting Digestion",
			met = digMet,
			currentText = string.format("%d%%", math.floor(dig + 0.5)),
			requiredText = string.format("%d%%", digReq),
		},
		{
			id = "boss_20",
			label = "Island #20 Sefirah Boss",
			met = bossMet,
			currentText = if bossMet then "Defeated" else "Not Defeated",
			requiredText = "Defeat Island #20 Boss",
		},
	}

	return (levelMet and seqMet and digMet and bossMet), checklist
end

return ProfileSchema_v2
