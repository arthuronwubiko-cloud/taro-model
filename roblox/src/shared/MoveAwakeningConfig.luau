--!strict
-- Thematic Open-World Move Awakening Trials ([Move ★])
-- Leaf module (zero internal requires). Players awaken capstone moves through
-- Rank V Move Proficiency (100%) plus thematic open-world feats across the sea.

export type AwakeningSourceType = "herb" | "pathway"

export type AwakeningTrialDef = {
	moveKey: string,
	sourceType: AwakeningSourceType,
	sourceId: string,
	slotKey: string,
	moveName: string,
	awakenedTitle: string,
	proficiencyRank: number,
	proficiencyPctReq: number,
	featKey: string,
	featTarget: number,
	featLabel: string,
	dmgMult: number,
	cdMult: number,
	labelSuffix: string,
}

export type AwakenedMoveBonus = {
	awakened: boolean,
	dmgMult: number,
	cdMult: number,
	labelSuffix: string,
}

local MoveAwakeningConfig = {}

MoveAwakeningConfig.LABEL_SUFFIX = " ★"
MoveAwakeningConfig.REQUIRED_PROFICIENCY_RANK = 5
MoveAwakeningConfig.RANK_V_PCT_THRESHOLD = 100

local DEFAULT_BONUS: AwakenedMoveBonus = {
	awakened = false,
	dmgMult = 1.0,
	cdMult = 1.0,
	labelSuffix = "",
}
MoveAwakeningConfig.DEFAULT_BONUS = DEFAULT_BONUS

-- 18 Thematic Open-World Move Awakening Trials spanning key Spirit Herbs & Pathways.
-- Every trial requires Rank V Move Proficiency + a distinct open-world feat.
MoveAwakeningConfig.TRIALS = {
	-- === SPIRIT HERB TRIALS (11) ===
	{
		moveKey = "herb:surge_field:G",
		sourceType = "herb",
		sourceId = "surge_field",
		slotKey = "G",
		moveName = "Chain Swap",
		awakenedTitle = "Chain Swap ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "defeat_boss_unbroken_foresight",
		featTarget = 1,
		featLabel = "Defeat a main island boss without breaking Foresight dodges.",
		dmgMult = 1.18,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:gate:G",
		sourceType = "herb",
		sourceId = "gate",
		slotKey = "G",
		moveName = "Instant Leap",
		awakenedTitle = "Instant Leap ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "complete_riddle_scrolls",
		featTarget = 2,
		featLabel = "Solve 2 ancient riddle scrolls across distant islands.",
		dmgMult = 1.16,
		cdMult = 0.88,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:golden_giant:G",
		sourceType = "herb",
		sourceId = "golden_giant",
		slotKey = "G",
		moveName = "Sovereign Palm Shockwave",
		awakenedTitle = "Sovereign Palm Shockwave ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "survive_tide_trial",
		featTarget = 1,
		featLabel = "Survive a high-tide gauntlet at the coastal sanctum above 40% HP.",
		dmgMult = 1.18,
		cdMult = 0.92,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:blue_dragon:G",
		sourceType = "herb",
		sourceId = "blue_dragon",
		slotKey = "G",
		moveName = "Blazing Drum Dragon",
		awakenedTitle = "Blazing Drum Dragon ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "land_weather_finishers",
		featTarget = 3,
		featLabel = "Land 3 finisher strikes during active storm or fog weather cells.",
		dmgMult = 1.20,
		cdMult = 0.92,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:quake:G",
		sourceType = "herb",
		sourceId = "quake",
		slotKey = "G",
		moveName = "Dual Tsunami Shatter",
		awakenedTitle = "Dual Tsunami Shatter ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "breach_fortress_gate",
		featTarget = 1,
		featLabel = "Help breach an Iron Foundry or sea fortress armory vault gate.",
		dmgMult = 1.18,
		cdMult = 0.92,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:gravity:G",
		sourceType = "herb",
		sourceId = "gravity",
		slotKey = "G",
		moveName = "Weight Collapse",
		awakenedTitle = "Weight Collapse ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "collect_wreckage_buoys",
		featTarget = 3,
		featLabel = "Salvage 3 floating wreckage buoys during salt-fog or tempest squalls.",
		dmgMult = 1.17,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:dough:G",
		sourceType = "herb",
		sourceId = "dough",
		slotKey = "G",
		moveName = "Heavy Dough Slam",
		awakenedTitle = "Heavy Dough Slam ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "win_sparring_duels",
		featTarget = 3,
		featLabel = "Win 3 consensual matches inside the Sanctuary sparring ring.",
		dmgMult = 1.16,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:leopard:G",
		sourceType = "herb",
		sourceId = "leopard",
		slotKey = "G",
		moveName = "Hunter Roar",
		awakenedTitle = "Hunter Roar ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "clear_flashpoint_elites",
		featTarget = 3,
		featLabel = "Defeat 3 elite targets during a live open-sea flashpoint event.",
		dmgMult = 1.19,
		cdMult = 0.89,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:phoenix:G",
		sourceType = "herb",
		sourceId = "phoenix",
		slotKey = "G",
		moveName = "Blue Bird Supernova",
		awakenedTitle = "Blue Bird Supernova ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "complete_storm_cargo",
		featTarget = 2,
		featLabel = "Complete 2 harbor cargo runs through turbulent sea routes.",
		dmgMult = 1.15,
		cdMult = 0.88,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:lightning:G",
		sourceType = "herb",
		sourceId = "lightning",
		slotKey = "G",
		moveName = "Storm Sphere",
		awakenedTitle = "Storm Sphere ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "land_weather_finishers",
		featTarget = 4,
		featLabel = "Land 4 finisher strikes beneath active Tempest Choir skies.",
		dmgMult = 1.17,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "herb:ocean:G",
		sourceType = "herb",
		sourceId = "ocean",
		slotKey = "G",
		moveName = "Great Deluge",
		awakenedTitle = "Great Deluge ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "survive_tide_trial",
		featTarget = 2,
		featLabel = "Complete 2 coastal tide trials without returning to harbor.",
		dmgMult = 1.16,
		cdMult = 0.91,
		labelSuffix = " ★",
	},

	-- === PATHWAY TRIALS (7) ===
	{
		moveKey = "pathway:chronos_weaver:G",
		sourceType = "pathway",
		sourceId = "chronos_weaver",
		slotKey = "G",
		moveName = "Twelfth-Hour Guillotine",
		awakenedTitle = "Twelfth-Hour Guillotine ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "chain_perfect_parries",
		featTarget = 5,
		featLabel = "Land 5 clean parry counters before striking back.",
		dmgMult = 1.16,
		cdMult = 0.88,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:rift_walker:G",
		sourceType = "pathway",
		sourceId = "rift_walker",
		slotKey = "G",
		moveName = "Star-Seam Collapse",
		awakenedTitle = "Star-Seam Collapse ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "discover_sea_landmarks",
		featTarget = 5,
		featLabel = "Chart 5 distinct island or phenomenon landmarks across the sea.",
		dmgMult = 1.17,
		cdMult = 0.89,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:shadow_sovereign:G",
		sourceType = "pathway",
		sourceId = "shadow_sovereign",
		slotKey = "G",
		moveName = "Nightfall Decree",
		awakenedTitle = "Nightfall Decree ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "defeat_night_bosses",
		featTarget = 2,
		featLabel = "Claim victory over 2 island bosses during the night cycle.",
		dmgMult = 1.18,
		cdMult = 0.91,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:star_magistrate:G",
		sourceType = "pathway",
		sourceId = "star_magistrate",
		slotKey = "G",
		moveName = "Astral Verdict",
		awakenedTitle = "Astral Verdict ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "complete_riddle_scrolls",
		featTarget = 3,
		featLabel = "Decipher 3 star-charted riddle scrolls across the archipelago.",
		dmgMult = 1.17,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:tempest_sovereign:G",
		sourceType = "pathway",
		sourceId = "tempest_sovereign",
		slotKey = "G",
		moveName = "Thunder Sovereign's Toll",
		awakenedTitle = "Thunder Sovereign's Toll ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "complete_storm_cargo",
		featTarget = 3,
		featLabel = "Deliver 3 storm cargo consignments between harbor brokers.",
		dmgMult = 1.19,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:solar_herald:G",
		sourceType = "pathway",
		sourceId = "solar_herald",
		slotKey = "G",
		moveName = "Dawn Pillar Judgment",
		awakenedTitle = "Dawn Pillar Judgment ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "clear_flashpoint_elites",
		featTarget = 2,
		featLabel = "Purge 2 flashpoint vanguard foes with daylight strikes.",
		dmgMult = 1.17,
		cdMult = 0.90,
		labelSuffix = " ★",
	},
	{
		moveKey = "pathway:seer_of_fog:G",
		sourceType = "pathway",
		sourceId = "seer_of_fog",
		slotKey = "G",
		moveName = "Cathedral of Silver Mist",
		awakenedTitle = "Cathedral of Silver Mist ★",
		proficiencyRank = 5,
		proficiencyPctReq = 100,
		featKey = "defeat_boss_unbroken_foresight",
		featTarget = 1,
		featLabel = "Defeat a main island boss without breaking Foresight dodges.",
		dmgMult = 1.16,
		cdMult = 0.89,
		labelSuffix = " ★",
	},
} :: { AwakeningTrialDef }

MoveAwakeningConfig.BY_MOVE_KEY = {} :: { [string]: AwakeningTrialDef }
MoveAwakeningConfig.BY_SOURCE_ID = {} :: { [string]: { AwakeningTrialDef } }
MoveAwakeningConfig.BY_FEAT_KEY = {} :: { [string]: { AwakeningTrialDef } }

for _, trial in ipairs(MoveAwakeningConfig.TRIALS) do
	MoveAwakeningConfig.BY_MOVE_KEY[trial.moveKey] = trial

	local srcBucket = MoveAwakeningConfig.BY_SOURCE_ID[trial.sourceId]
	if not srcBucket then
		srcBucket = {}
		MoveAwakeningConfig.BY_SOURCE_ID[trial.sourceId] = srcBucket
	end
	table.insert(srcBucket, trial)

	local featBucket = MoveAwakeningConfig.BY_FEAT_KEY[trial.featKey]
	if not featBucket then
		featBucket = {}
		MoveAwakeningConfig.BY_FEAT_KEY[trial.featKey] = featBucket
	end
	table.insert(featBucket, trial)
end

-- Maps 0..100 moveProficiency percentage into Ranks I..V:
--   0..24% => 1, 25..49% => 2, 50..74% => 3, 75..99% => 4, 100% => 5 (Rank V)
function MoveAwakeningConfig.getProficiencyRank(proficiencyPct: number?): number
	local pct = tonumber(proficiencyPct)
	if pct == nil or pct ~= pct then
		return 1
	end
	local clamped = math.clamp(pct, 0, 100)
	if clamped >= MoveAwakeningConfig.RANK_V_PCT_THRESHOLD then
		return 5
	end
	return math.clamp(1 + math.floor(clamped / 25), 1, 4)
end

function MoveAwakeningConfig.getTrial(moveKey: string?): AwakeningTrialDef?
	if type(moveKey) ~= "string" or moveKey == "" then
		return nil
	end
	return MoveAwakeningConfig.BY_MOVE_KEY[moveKey]
end

function MoveAwakeningConfig.getTrialsForSource(sourceType: AwakeningSourceType?, sourceId: string?): { AwakeningTrialDef }
	if type(sourceId) ~= "string" or sourceId == "" then
		return {}
	end
	local bucket = MoveAwakeningConfig.BY_SOURCE_ID[sourceId]
	if not bucket then
		return {}
	end
	if not sourceType then
		return bucket
	end
	local out: { AwakeningTrialDef } = {}
	for _, trial in ipairs(bucket) do
		if trial.sourceType == sourceType then
			table.insert(out, trial)
		end
	end
	return out
end

function MoveAwakeningConfig.getTrialsForFeat(featKey: string?): { AwakeningTrialDef }
	if type(featKey) ~= "string" or featKey == "" then
		return {}
	end
	return MoveAwakeningConfig.BY_FEAT_KEY[featKey] or {}
end

function MoveAwakeningConfig.formatMoveLabel(baseName: string, awakened: boolean): string
	if awakened then
		return baseName .. MoveAwakeningConfig.LABEL_SUFFIX
	end
	return baseName
end

function MoveAwakeningConfig.getBonusForProfile(profile: any, moveKey: string?): AwakenedMoveBonus
	if typeof(profile) ~= "table" or type(moveKey) ~= "string" then
		return MoveAwakeningConfig.DEFAULT_BONUS
	end
	local awakenedMap = profile.awakenedMoves
	if typeof(awakenedMap) ~= "table" or awakenedMap[moveKey] ~= true then
		return MoveAwakeningConfig.DEFAULT_BONUS
	end
	local trial = MoveAwakeningConfig.BY_MOVE_KEY[moveKey]
	if not trial then
		return MoveAwakeningConfig.DEFAULT_BONUS
	end
	return {
		awakened = true,
		dmgMult = trial.dmgMult,
		cdMult = trial.cdMult,
		labelSuffix = trial.labelSuffix,
	}
end

return MoveAwakeningConfig
