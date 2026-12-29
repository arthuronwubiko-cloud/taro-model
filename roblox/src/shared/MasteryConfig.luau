--!strict
-- Universal Per-Sea Progression Limits, 3-Layer Split Ability Scaling (Mastery 1..600)
-- & Deterministic #3 Iron Foundry Blacksmith Star-Tempering Recipes (+1..+3 Sea 1, +4/+5 Horizon)
-- Leaf module: zero internal requires.

export type SplitScalingResult = {
	masteryBonus: number,
	proficiencyBonus: number,
	temperBonus: number,
	totalSplitBonus: number,
	proficiencyCdMult: number,
}

export type TemperRecipe = {
	star: number,
	gradeName: string,
	masteryReq: number,
	verits: number,
	tarots: number,
	seaReq: number,
	bonusPct: number,
	postureChipPct: number,
	speedBonusPct: number,
}

local MasteryConfig = {}

-- Universal Per-Sea Caps across ALL 4 Pillars (Combat Style, Spirit Herb, Weapon/Grapple, Pathway)
MasteryConfig.SEA_MASTERY_CAPS = {
	[1] = 180, -- Place 1: First Sea (Lv 1 - 1,850)
	[2] = 450, -- Place 2: Second Sea (Lv 1,850 - 3,250)
	[3] = 600, -- Place 3: Third Sea (Lv 3,250 - 4,650)
}

-- Lower Rank number == stronger Pathway tier
MasteryConfig.SEA_PLAYER_MIN_RANK = {
	[1] = 7, -- First Sea players capped at Rank 7
	[2] = 4, -- Second Sea players capped at Rank 4 (Awakened)
	[3] = 1, -- Third Sea players unlock Rank 3..1
}

MasteryConfig.SEA_MOB_MIN_RANK = {
	[1] = 7,
	[2] = 5,
	[3] = 3,
}

MasteryConfig.SEA_BOSS_MIN_RANK = {
	[1] = 6,
	[2] = 4,
	[3] = 2,
}

MasteryConfig.SEA_WEAPON_TEMPER_CAP = {
	[1] = 3,
	[2] = 4,
	[3] = 5,
}

-- Deterministic #3 Iron Foundry Blacksmith Star-Tempering (100% success, zero weapon breaking / zero RNG fail)
-- +1/+2 stay Verits-only (0 Tarots); +3/+4/+5 require Verits + Tarots.
MasteryConfig.TEMPER_RECIPES = {
	[1] = {
		star = 1,
		gradeName = "Tempered",
		masteryReq = 50,
		verits = 15000,
		tarots = 0,
		seaReq = 1,
		bonusPct = 3,
		postureChipPct = 0,
		speedBonusPct = 0,
	},
	[2] = {
		star = 2,
		gradeName = "Honed",
		masteryReq = 125,
		verits = 45000,
		tarots = 0,
		seaReq = 1,
		bonusPct = 6,
		postureChipPct = 5,
		speedBonusPct = 0,
	},
	[3] = {
		star = 3,
		gradeName = "Masterwork",
		masteryReq = 150,
		verits = 120000,
		tarots = 75,
		seaReq = 1,
		bonusPct = 9,
		postureChipPct = 8,
		speedBonusPct = 0,
	},
	[4] = {
		star = 4,
		gradeName = "Ascendant-Forged",
		masteryReq = 350,
		verits = 450000,
		tarots = 250,
		seaReq = 2,
		bonusPct = 11,
		postureChipPct = 10,
		speedBonusPct = 4,
	},
	[5] = {
		star = 5,
		gradeName = "Starlight-Sovereign",
		masteryReq = 525,
		verits = 1500000,
		tarots = 750,
		seaReq = 3,
		bonusPct = 13,
		postureChipPct = 14,
		speedBonusPct = 6,
	},
}

function MasteryConfig.getMasteryCap(seaId: number?): number
	local idx = math.floor(tonumber(seaId) or 1)
	return MasteryConfig.SEA_MASTERY_CAPS[idx] or 180
end

function MasteryConfig.clampMasteryForSea(mastery: number, seaId: number?): number
	local cap = MasteryConfig.getMasteryCap(seaId)
	local m = math.floor(tonumber(mastery) or 1)
	return math.clamp(m, 1, cap)
end

function MasteryConfig.getWeaponTemperCap(seaId: number?): number
	local idx = math.floor(tonumber(seaId) or 1)
	return MasteryConfig.SEA_WEAPON_TEMPER_CAP[idx] or 3
end

function MasteryConfig.getTemperRecipe(targetStar: number): TemperRecipe?
	local s = math.floor(tonumber(targetStar) or 0)
	return MasteryConfig.TEMPER_RECIPES[s]
end

-- Enforces hard per-sea NPC Pathway Rank limits (Sea 1 Mobs >= Rank 7, Bosses >= Rank 6)
function MasteryConfig.assertNPCPassSeaLimits(seaId: number, isBoss: boolean, requestedRank: number): number
	local idx = math.floor(tonumber(seaId) or 1)
	local minAllowed = if isBoss then (MasteryConfig.SEA_BOSS_MIN_RANK[idx] or 6) else (MasteryConfig.SEA_MOB_MIN_RANK[idx] or 7)
	local req = math.floor(tonumber(requestedRank) or 9)
	return math.clamp(req, minAllowed, 9)
end

-- 3-Layer Split Ability Scaling:
--   Layer 1: Global Mastery (1..180: +0..+14%, 181..450: +14..+24%, 451..600: +24..+32%)
--   Layer 2: Per-Move Proficiency (0..100%: +0..+12% dmg, -0..-8% CD)
--   Layer 3: #3 Blacksmith Star-Tempering (unified with TEMPER_RECIPES[star].bonusPct / 100)
function MasteryConfig.computeSplitScalingBonus(mastery: number, proficiencyPct: number, temperLevel: number): SplitScalingResult
	local m = math.clamp(tonumber(mastery) or 1, 1, 600)
	local masteryBonus = 0
	if m <= 180 then
		masteryBonus = ((m - 1) / 179) * 0.14
	elseif m <= 450 then
		masteryBonus = 0.14 + ((m - 180) / 270) * 0.10
	else
		masteryBonus = 0.24 + ((m - 450) / 150) * 0.08
	end

	local pct = math.clamp(tonumber(proficiencyPct) or 0, 0, 100)
	local proficiencyBonus = (pct / 100) * 0.12
	local proficiencyCdMult = 1.0 - (pct / 100) * 0.08

	local stars = math.clamp(math.floor(tonumber(temperLevel) or 0), 0, 5)
	local recipe = MasteryConfig.TEMPER_RECIPES[stars]
	local temperBonus = if recipe then recipe.bonusPct / 100 else 0

	return {
		masteryBonus = masteryBonus,
		proficiencyBonus = proficiencyBonus,
		temperBonus = temperBonus,
		totalSplitBonus = masteryBonus + proficiencyBonus + temperBonus,
		proficiencyCdMult = proficiencyCdMult,
	}
end

-- PvP vs PvE Additive Cap Split:
--   PvP (isPvp == true):  feeds splitBonus strictly INSIDE pvpCap (0.85) so ~7-9s TTK holds.
--   PvE (isPvp == false): caps baseAdditive at pvpCap, then stacks splitBonus ABOVE 0.85.
function MasteryConfig.resolveAdditiveBonus(baseAdditive: number, splitBonus: number, isPvp: boolean, pvpCap: number): number
	local base = math.max(0, tonumber(baseAdditive) or 0)
	local split = math.max(0, tonumber(splitBonus) or 0)
	local cap = math.max(0, tonumber(pvpCap) or 0.85)
	if isPvp then return math.min(cap, base + split) end
	return math.min(cap, base) + split
end

return MasteryConfig
