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
	if pct == nil or pct ~= pct then return 1 end
	local clamped = math.clamp(pct, 0, 100)
	if clamped >= MoveAwakeningConfig.RANK_V_PCT_THRESHOLD then return 5 end
	return math.clamp(1 + math.floor(clamped / 25), 1, 4)
end

function MoveAwakeningConfig.getTrial(moveKey: string?): AwakeningTrialDef?
	if type(moveKey) ~= "string" or moveKey == "" then return nil end
	return MoveAwakeningConfig.BY_MOVE_KEY[moveKey]
end

function MoveAwakeningConfig.getTrialsForSource(sourceType: AwakeningSourceType?, sourceId: string?): { AwakeningTrialDef }
	if type(sourceId) ~= "string" or sourceId == "" then return {} end
	local bucket = MoveAwakeningConfig.BY_SOURCE_ID[sourceId]
	if not bucket then return {} end
	if not sourceType then return bucket end
	local out: { AwakeningTrialDef } = {}
	for _, trial in ipairs(bucket) do
		if trial.sourceType == sourceType then table.insert(out, trial) end
	end
	return out
end

function MoveAwakeningConfig.getTrialsForFeat(featKey: string?): { AwakeningTrialDef }
	if type(featKey) ~= "string" or featKey == "" then return {} end
	return MoveAwakeningConfig.BY_FEAT_KEY[featKey] or {}
end

function MoveAwakeningConfig.formatMoveLabel(baseName: string, awakened: boolean): string
	if awakened then return baseName .. MoveAwakeningConfig.LABEL_SUFFIX end
	return baseName
end

function MoveAwakeningConfig.getBonusForProfile(profile: any, moveKey: string?): AwakenedMoveBonus
	if typeof(profile) ~= "table" or type(moveKey) ~= "string" then return MoveAwakeningConfig.DEFAULT_BONUS end
	local awakenedMap = profile.awakenedMoves
	if typeof(awakenedMap) ~= "table" or awakenedMap[moveKey] ~= true then return MoveAwakeningConfig.DEFAULT_BONUS end
	local trial = MoveAwakeningConfig.BY_MOVE_KEY[moveKey]
	if not trial then return MoveAwakeningConfig.DEFAULT_BONUS end
	return {
		awakened = true,
		dmgMult = trial.dmgMult,
		cdMult = trial.cdMult,
		labelSuffix = trial.labelSuffix,
	}
end

-- ============================================================
-- MECHANICAL AWAKENING PREDICATES (Anti-Cheese Server Checks)
-- ============================================================

export type MechanicalPredicateKey = "horizontal_flight_8000" | "boss_combo_2skill_5s" | "zero_ko_boss_latch" | "blindfolded_r_parry_drill"

export type PredicateEvalResult = {
	passed: boolean,
	predicateKey: MechanicalPredicateKey,
	progress: number,
	target: number,
	reason: string?,
}

export type FlightTelemetry = {
	horizontalStuds: number?,
	waypoints: { Vector3 }?,
	startPos: Vector3?,
	endPos: Vector3?,
}

export type BossComboSkillHit = {
	skillKey: string,
	timestamp: number,
	damage: number,
}

export type BossComboTelemetry = {
	bossMaxHp: number,
	hits: { BossComboSkillHit },
	windowSec: number?,
	minDamageShare: number?,
}

export type ZeroKoBossTelemetry = {
	bossDefeated: boolean,
	koCount: number,
	latched: boolean,
	damageShare: number?,
}

export type BlindfoldParryTelemetry = {
	blindfolded: boolean,
	consecutiveParries: number,
	missedGuards: number?,
	requiredParries: number?,
}

MoveAwakeningConfig.HORIZONTAL_FLIGHT_TARGET_STUDS = 8000.0
MoveAwakeningConfig.BOSS_COMBO_WINDOW_SEC = 5.0
MoveAwakeningConfig.BOSS_COMBO_MIN_SKILLS = 2
MoveAwakeningConfig.BOSS_COMBO_MIN_SHARE = 0.05
MoveAwakeningConfig.ZERO_KO_MIN_SHARE = 0.05
MoveAwakeningConfig.BLINDFOLD_PARRY_REQUIRED = 3

MoveAwakeningConfig.TRIAL_PREDICATE_MAP = {
	["herb:blue_dragon:G"] = "horizontal_flight_8000",
	["herb:phoenix:G"] = "horizontal_flight_8000",
	["herb:leopard:G"] = "boss_combo_2skill_5s",
	["pathway:solar_herald:G"] = "boss_combo_2skill_5s",
	["herb:surge_field:G"] = "zero_ko_boss_latch",
	["pathway:seer_of_fog:G"] = "zero_ko_boss_latch",
	["pathway:chronos_weaver:G"] = "blindfolded_r_parry_drill",
} :: { [string]: MechanicalPredicateKey }

-- Computes strictly horizontal (XZ) flight distance with vertical dy excluded.
function MoveAwakeningConfig.measureHorizontalFlightStuds(telemetry: FlightTelemetry): number
	local total = 0.0
	if type(telemetry.horizontalStuds) == "number" and telemetry.horizontalStuds == telemetry.horizontalStuds then
		total += math.max(0, telemetry.horizontalStuds)
	end
	if telemetry.waypoints and #telemetry.waypoints >= 2 then
		for i = 2, #telemetry.waypoints do
			local a = telemetry.waypoints[i - 1]
			local b = telemetry.waypoints[i]
			local dx = b.X - a.X
			local dz = b.Z - a.Z
			total += math.sqrt(dx * dx + dz * dz)
		end
	elseif telemetry.startPos and telemetry.endPos then
		local dx = telemetry.endPos.X - telemetry.startPos.X
		local dz = telemetry.endPos.Z - telemetry.startPos.Z
		total += math.sqrt(dx * dx + dz * dz)
	end
	return total
end

function MoveAwakeningConfig.evaluateHorizontalFlight8000(telemetry: FlightTelemetry): PredicateEvalResult
	local distXZ = MoveAwakeningConfig.measureHorizontalFlightStuds(telemetry)
	local target = MoveAwakeningConfig.HORIZONTAL_FLIGHT_TARGET_STUDS
	local passed = distXZ >= target
	return {
		passed = passed,
		predicateKey = "horizontal_flight_8000",
		progress = distXZ,
		target = target,
		reason = if passed then nil else "HorizontalFlightShortfall",
	}
end

-- Verifies >= 2 distinct skills hit the boss within <= 5.0s dealing >= 5% boss MaxHP share.
function MoveAwakeningConfig.evaluateBossCombo2Skill5s(telemetry: BossComboTelemetry): PredicateEvalResult
	local maxHp = math.max(1, telemetry.bossMaxHp or 0)
	local windowSec = telemetry.windowSec or MoveAwakeningConfig.BOSS_COMBO_WINDOW_SEC
	local minShare = telemetry.minDamageShare or MoveAwakeningConfig.BOSS_COMBO_MIN_SHARE
	local hits = telemetry.hits or {}
	local bestShare = 0.0
	local passed = false

	for i = 1, #hits do
		local anchorTime = hits[i].timestamp
		local windowDmg = 0.0
		local distinctSkills: { [string]: boolean } = {}
		local distinctCount = 0
		for j = 1, #hits do
			local h = hits[j]
			if h.timestamp >= anchorTime and (h.timestamp - anchorTime) <= windowSec and h.damage > 0 then
				windowDmg += h.damage
				if not distinctSkills[h.skillKey] then
					distinctSkills[h.skillKey] = true
					distinctCount += 1
				end
			end
		end
		local share = windowDmg / maxHp
		if distinctCount >= MoveAwakeningConfig.BOSS_COMBO_MIN_SKILLS and share > bestShare then bestShare = share end
		if distinctCount >= MoveAwakeningConfig.BOSS_COMBO_MIN_SKILLS and share >= minShare then
			passed = true
			break
		end
	end

	return {
		passed = passed,
		predicateKey = "boss_combo_2skill_5s",
		progress = bestShare,
		target = minShare,
		reason = if passed then nil else "BossComboWindowOrShareNotMet",
	}
end

-- Verifies zero-KO boss encounter latch with >= 5% participation share.
function MoveAwakeningConfig.evaluateZeroKoBossLatch(telemetry: ZeroKoBossTelemetry): PredicateEvalResult
	local share = telemetry.damageShare or 0
	local passed = telemetry.bossDefeated == true and telemetry.latched == true and telemetry.koCount == 0 and share >= MoveAwakeningConfig.ZERO_KO_MIN_SHARE
	local reason: string? = nil
	if not passed then
		if not telemetry.latched then
			reason = "BossEncounterNotLatched"
		elseif telemetry.koCount ~= 0 then
			reason = "PlayerWasKOd"
		elseif not telemetry.bossDefeated then
			reason = "BossNotDefeated"
		else
			reason = "InsufficientBossShare"
		end
	end
	return {
		passed = passed,
		predicateKey = "zero_ko_boss_latch",
		progress = if passed then 1 else 0,
		target = 1,
		reason = reason,
	}
end

-- Verifies blindfolded R-Parry drill (audio-only cue, 0 missed guards, consecutive streak).
function MoveAwakeningConfig.evaluateBlindfoldedParryDrill(telemetry: BlindfoldParryTelemetry): PredicateEvalResult
	local req = math.max(1, telemetry.requiredParries or MoveAwakeningConfig.BLINDFOLD_PARRY_REQUIRED)
	local missed = telemetry.missedGuards or 0
	local count = math.max(0, telemetry.consecutiveParries or 0)
	local passed = telemetry.blindfolded == true and missed == 0 and count >= req
	local reason: string? = nil
	if not passed then
		if telemetry.blindfolded ~= true then
			reason = "BlindfoldNotActive"
		elseif missed > 0 then
			reason = "GuardMissedDuringDrill"
		else
			reason = "ParryStreakIncomplete"
		end
	end
	return {
		passed = passed,
		predicateKey = "blindfolded_r_parry_drill",
		progress = count,
		target = req,
		reason = reason,
	}
end

function MoveAwakeningConfig.evaluateMechanicalPredicate(predicateKey: MechanicalPredicateKey, telemetry: any): PredicateEvalResult
	if predicateKey == "horizontal_flight_8000" then
		return MoveAwakeningConfig.evaluateHorizontalFlight8000(telemetry)
	elseif predicateKey == "boss_combo_2skill_5s" then
		return MoveAwakeningConfig.evaluateBossCombo2Skill5s(telemetry)
	elseif predicateKey == "zero_ko_boss_latch" then
		return MoveAwakeningConfig.evaluateZeroKoBossLatch(telemetry)
	else
		return MoveAwakeningConfig.evaluateBlindfoldedParryDrill(telemetry)
	end
end

return MoveAwakeningConfig
