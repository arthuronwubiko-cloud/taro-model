--!strict
-- 10-Stat Character Leveling System: 9 Stat Points / Level (Lv 1 -> Lv 1,850)
-- 5 Classic Core Stats + 5 Unique Stats + Single Merged Blue Energy Pool

export type StatKey = "Melee" | "Defense" | "Sword" | "Gun" | "SpiritHerb" | "PathwaySpirituality" | "AuraResonance" | "TempoAgility" | "TenacityWillpower" | "PrecisionFerocity"

export type StatAllocation = {
	Melee: number,
	Defense: number,
	Sword: number,
	Gun: number,
	SpiritHerb: number,
	PathwaySpirituality: number,
	AuraResonance: number,
	TempoAgility: number,
	TenacityWillpower: number,
	PrecisionFerocity: number,
}

export type StatMeta = {
	key: StatKey,
	label: string,
	category: "Core" | "Unique",
	color: Color3,
	desc: string,
}

export type DerivedCombatStats = {
	maxHealth: number,
	maxEnergy: number,
	meleeMult: number,
	swordMult: number,
	gunMult: number,
	herbMult: number,
	pathwayMult: number,
	pathwayM1Potency: number,
	auraArmorPierce: number,
	auraCoatingBonus: number,
	instinctRadiusBonus: number,
	dashVelocityMult: number,
	m1RecoveryMult: number,
	skillHasteMult: number,
	knockbackResist: number,
	debuffDurationMult: number,
	critChance: number,
	critDamageMult: number,
}

local StatConfig = {}

StatConfig.MAX_LEVEL = 1850
StatConfig.SEA1_MAX_LEVEL = 1850
StatConfig.SEA2_MAX_LEVEL = 3250
StatConfig.SEA3_MAX_LEVEL = 4650
StatConfig.GLOBAL_MAX_LEVEL = 4650
StatConfig.POINTS_PER_LEVEL = 9
StatConfig.STAT_CAP = 2500
StatConfig.GLOBAL_STAT_CAP = 4650
StatConfig.MAX_STAT_POINTS = StatConfig.GLOBAL_MAX_LEVEL * StatConfig.POINTS_PER_LEVEL
StatConfig.REFUND_TAROT_COST = 2500

function StatConfig.getMaxLevelForSea(seaId: number?): number
	if seaId == 2 then
		return StatConfig.SEA2_MAX_LEVEL
	elseif seaId == 3 then
		return StatConfig.SEA3_MAX_LEVEL
	end
	return StatConfig.SEA1_MAX_LEVEL
end

function StatConfig.getStatCapForSea(seaId: number?): number
	if seaId == 2 then
		return 3600
	elseif seaId == 3 then
		return StatConfig.GLOBAL_STAT_CAP
	end
	return StatConfig.STAT_CAP
end

StatConfig.BASE_HEALTH = 100
StatConfig.BASE_ENERGY = 100

-- Segmented soft-cap tiers (applied to invested points = rawPoints - 1)
StatConfig.SOFT_CAP_TIER1 = 800
StatConfig.SOFT_CAP_TIER2 = 2000
StatConfig.SOFT_CAP_MULT1 = 1.00
StatConfig.SOFT_CAP_MULT2 = 0.72
StatConfig.SOFT_CAP_MULT3 = 0.48

StatConfig.ORDER = {
	"Melee",
	"Defense",
	"Sword",
	"Gun",
	"SpiritHerb",
	"PathwaySpirituality",
	"AuraResonance",
	"TempoAgility",
	"TenacityWillpower",
	"PrecisionFerocity",
}

StatConfig.META = {
	-- 5 Classic Core Stats
	Melee = {
		key = "Melee",
		label = "Melee",
		category = "Core",
		color = Color3.fromRGB(214, 92, 92),
		desc = "Fighting Style damage + Max Blue Energy.",
	},
	Defense = {
		key = "Defense",
		label = "Defense",
		category = "Core",
		color = Color3.fromRGB(78, 152, 214),
		desc = "Max Green Health & base resilience.",
	},
	Sword = {
		key = "Sword",
		label = "Sword",
		category = "Core",
		color = Color3.fromRGB(92, 212, 118),
		desc = "Preserved Standard Swords & Sword Seller blade damage.",
	},
	Gun = {
		key = "Gun",
		label = "Gun",
		category = "Core",
		color = Color3.fromRGB(214, 186, 72),
		desc = "Ranged firearm & flintlock damage.",
	},
	SpiritHerb = {
		key = "SpiritHerb",
		label = "Spirit Herb",
		category = "Core",
		color = Color3.fromRGB(192, 102, 214),
		desc = "Active Spirit Herb M1 & Z-G skill damage.",
	},
	-- 5 Unique Stats
	PathwaySpirituality = {
		key = "PathwaySpirituality",
		label = "Pathway Spirituality",
		category = "Unique",
		color = Color3.fromRGB(102, 206, 216),
		desc = "Active Pathway Z-G damage, Rank buffs & M1 Modifier potency.",
	},
	AuraResonance = {
		key = "AuraResonance",
		label = "Aura Resonance",
		category = "Unique",
		color = Color3.fromRGB(214, 132, 48),
		desc = "Armoring Aura pierce, coating bonus & Foresight radius.",
	},
	TempoAgility = {
		key = "TempoAgility",
		label = "Tempo / Agility",
		category = "Unique",
		color = Color3.fromRGB(88, 212, 192),
		desc = "Dash velocity, M1 recovery speed & skill haste (balanced cap).",
	},
	TenacityWillpower = {
		key = "TenacityWillpower",
		label = "Tenacity / Willpower",
		category = "Unique",
		color = Color3.fromRGB(212, 178, 112),
		desc = "Knockback resistance, environmental drain resist & shorter M1 debuffs.",
	},
	PrecisionFerocity = {
		key = "PrecisionFerocity",
		label = "Precision / Ferocity",
		category = "Unique",
		color = Color3.fromRGB(214, 78, 132),
		desc = "Crit chance & Crit damage on direct skill hits & Power Bombs.",
	},
}

function StatConfig.createDefaultAllocation(): StatAllocation
	return {
		Melee = 1,
		Defense = 1,
		Sword = 1,
		Gun = 1,
		SpiritHerb = 1,
		PathwaySpirituality = 1,
		AuraResonance = 1,
		TempoAgility = 1,
		TenacityWillpower = 1,
		PrecisionFerocity = 1,
	}
end

function StatConfig.getXpForNextLevel(level: number): number
	-- Balanced XP curve from Lv 1 to Lv 1,850 (exp 1.42 avoids endgame 7.9B grind wall)
	return math.floor(75 + (level ^ 1.42) * 28)
end

-- 3-band piecewise DR: 1-800 @ 1.00, 801-2,000 @ 0.72, 2,001-4,650 @ 0.48 (2,936 eff. units at 4,650 invested)
function StatConfig.getEffectiveStatPoints(rawPoints: number): number
	local invested = math.max(0, math.floor(rawPoints) - 1)
	local seg1 = math.min(invested, StatConfig.SOFT_CAP_TIER1)
	local seg2 = math.clamp(invested - StatConfig.SOFT_CAP_TIER1, 0, StatConfig.SOFT_CAP_TIER2 - StatConfig.SOFT_CAP_TIER1)
	local seg3 = math.max(0, invested - StatConfig.SOFT_CAP_TIER2)
	return seg1 * StatConfig.SOFT_CAP_MULT1 + seg2 * StatConfig.SOFT_CAP_MULT2 + seg3 * StatConfig.SOFT_CAP_MULT3
end

function StatConfig.getEffectiveMaxUnits(rawCap: number?): number
	local cap = math.max(1, math.floor(rawCap or StatConfig.GLOBAL_STAT_CAP))
	local seg1 = math.min(cap, StatConfig.SOFT_CAP_TIER1)
	local seg2 = math.clamp(cap - StatConfig.SOFT_CAP_TIER1, 0, StatConfig.SOFT_CAP_TIER2 - StatConfig.SOFT_CAP_TIER1)
	local seg3 = math.max(0, cap - StatConfig.SOFT_CAP_TIER2)
	return seg1 * StatConfig.SOFT_CAP_MULT1 + seg2 * StatConfig.SOFT_CAP_MULT2 + seg3 * StatConfig.SOFT_CAP_MULT3
end

function StatConfig.computeDerived(alloc: StatAllocation): DerivedCombatStats
	local effMelee = StatConfig.getEffectiveStatPoints(alloc.Melee or 1)
	local effDef = StatConfig.getEffectiveStatPoints(alloc.Defense or 1)
	local effSword = StatConfig.getEffectiveStatPoints(alloc.Sword or 1)
	local effGun = StatConfig.getEffectiveStatPoints(alloc.Gun or 1)
	local effHerb = StatConfig.getEffectiveStatPoints(alloc.SpiritHerb or 1)
	local effSpirit = StatConfig.getEffectiveStatPoints(alloc.PathwaySpirituality or 1)
	local effAura = StatConfig.getEffectiveStatPoints(alloc.AuraResonance or 1)
	local effTempo = StatConfig.getEffectiveStatPoints(alloc.TempoAgility or 1)
	local effTenacity = StatConfig.getEffectiveStatPoints(alloc.TenacityWillpower or 1)
	local effPrecision = StatConfig.getEffectiveStatPoints(alloc.PrecisionFerocity or 1)

	-- Segmented soft-capped utility ratios scaling smoothly all the way to STAT_CAP (2,500)
	local effCap = math.max(1, StatConfig.getEffectiveStatPoints(StatConfig.STAT_CAP))
	local tempoRatio = math.clamp(effTempo / effCap, 0, 1.0)
	local tenacityRatio = math.clamp(effTenacity / effCap, 0, 1.0)
	local precRatio = math.clamp(effPrecision / effCap, 0, 1.0)
	local auraRatio = math.clamp(effAura / effCap, 0, 1.0)

	return {
		maxHealth = StatConfig.BASE_HEALTH + math.floor(effDef * 12 + 0.5),
		maxEnergy = StatConfig.BASE_ENERGY + math.floor(effMelee * 5 + 0.5),
		meleeMult = 1.0 + effMelee * 0.012,
		swordMult = 1.0 + effSword * 0.012,
		gunMult = 1.0 + effGun * 0.012,
		herbMult = 1.0 + effHerb * 0.012,
		pathwayMult = 1.0 + effSpirit * 0.012,
		pathwayM1Potency = 1.0 + math.min(0.60, effSpirit * 0.00035),
		auraArmorPierce = auraRatio * 0.35,
		auraCoatingBonus = auraRatio * 0.28,
		instinctRadiusBonus = auraRatio * 80,
		dashVelocityMult = 1.0 + tempoRatio * 0.28,
		m1RecoveryMult = 1.0 - tempoRatio * 0.20,
		skillHasteMult = 1.0 - tempoRatio * 0.18,
		knockbackResist = tenacityRatio * 0.45,
		debuffDurationMult = 1.0 - tenacityRatio * 0.38,
		critChance = 0.05 + precRatio * 0.30,
		critDamageMult = 1.35 + precRatio * 0.45,
	}
end

function StatConfig.computeMaxHp(level: number, defPoints: number): number
	local effDef = StatConfig.getEffectiveStatPoints(defPoints or 1)
	local safeLevel = math.max(1, math.floor(level or 1))
	return math.round(250 + 1.2 * safeLevel + 4.8 * effDef)
end

return StatConfig
