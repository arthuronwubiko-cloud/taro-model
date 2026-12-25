--!strict
-- 10-Stat Character Leveling System: 9 Stat Points / Level (Lv 1 -> Lv 1,850)
-- 5 Classic Core Stats + 5 Unique Stats + Single Merged Blue Energy Pool

export type StatKey =
	"Melee"
	| "Defense"
	| "Sword"
	| "Gun"
	| "DevilFruit"
	| "PathwaySpirituality"
	| "HakiResonance"
	| "TempoAgility"
	| "TenacityWillpower"
	| "PrecisionFerocity"

export type StatAllocation = {
	Melee: number,
	Defense: number,
	Sword: number,
	Gun: number,
	DevilFruit: number,
	PathwaySpirituality: number,
	HakiResonance: number,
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
	fruitMult: number,
	pathwayMult: number,
	pathwayM1Potency: number,
	hakiArmorPierce: number,
	hakiCoatingBonus: number,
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
StatConfig.POINTS_PER_LEVEL = 9
StatConfig.STAT_CAP = 2500
StatConfig.REFUND_TAROT_COST = 2500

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
	"DevilFruit",
	"PathwaySpirituality",
	"HakiResonance",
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
		color = Color3.fromRGB(242, 92, 92),
		desc = "Fighting Style damage + Max Blue Energy.",
	},
	Defense = {
		key = "Defense",
		label = "Defense",
		category = "Core",
		color = Color3.fromRGB(78, 152, 248),
		desc = "Max Green Health & base resilience.",
	},
	Sword = {
		key = "Sword",
		label = "Sword",
		category = "Core",
		color = Color3.fromRGB(92, 224, 118),
		desc = "Preserved Standard Swords & Sword Seller blade damage.",
	},
	Gun = {
		key = "Gun",
		label = "Gun",
		category = "Core",
		color = Color3.fromRGB(238, 198, 72),
		desc = "Ranged firearm & flintlock damage.",
	},
	DevilFruit = {
		key = "DevilFruit",
		label = "Devil Fruit",
		category = "Core",
		color = Color3.fromRGB(192, 102, 255),
		desc = "Active Devil Fruit M1 & Z-G skill damage.",
	},
	-- 5 Unique Stats
	PathwaySpirituality = {
		key = "PathwaySpirituality",
		label = "Pathway Spirituality",
		category = "Unique",
		color = Color3.fromRGB(102, 232, 248),
		desc = "Active Pathway Z-G damage, Sequence buffs & M1 Modifier potency.",
	},
	HakiResonance = {
		key = "HakiResonance",
		label = "Haki Resonance",
		category = "Unique",
		color = Color3.fromRGB(255, 132, 48),
		desc = "Busoshoku armor piercing, Haki coating bonus & Observation radius.",
	},
	TempoAgility = {
		key = "TempoAgility",
		label = "Tempo / Agility",
		category = "Unique",
		color = Color3.fromRGB(88, 242, 192),
		desc = "Dash velocity, M1 recovery speed & skill haste (balanced cap).",
	},
	TenacityWillpower = {
		key = "TenacityWillpower",
		label = "Tenacity / Willpower",
		category = "Unique",
		color = Color3.fromRGB(224, 178, 112),
		desc = "Knockback resistance, environmental drain resist & shorter M1 debuffs.",
	},
	PrecisionFerocity = {
		key = "PrecisionFerocity",
		label = "Precision / Ferocity",
		category = "Unique",
		color = Color3.fromRGB(255, 78, 132),
		desc = "Crit chance & Crit damage on direct skill hits & Power Bombs.",
	},
}

function StatConfig.createDefaultAllocation(): StatAllocation
	return {
		Melee = 1,
		Defense = 1,
		Sword = 1,
		Gun = 1,
		DevilFruit = 1,
		PathwaySpirituality = 1,
		HakiResonance = 1,
		TempoAgility = 1,
		TenacityWillpower = 1,
		PrecisionFerocity = 1,
	}
end

function StatConfig.getXpForNextLevel(level: number): number
	-- Balanced XP curve from Lv 1 to Lv 1,850 (exp 1.42 avoids endgame 7.9B grind wall)
	return math.floor(75 + (level ^ 1.42) * 28)
end

function StatConfig.getEffectiveStatPoints(rawPoints: number): number
	local invested = math.max(0, math.floor(rawPoints) - 1)
	local seg1 = math.min(invested, StatConfig.SOFT_CAP_TIER1)
	local seg2 = math.clamp(invested - StatConfig.SOFT_CAP_TIER1, 0, StatConfig.SOFT_CAP_TIER2 - StatConfig.SOFT_CAP_TIER1)
	local seg3 = math.max(0, invested - StatConfig.SOFT_CAP_TIER2)
	return seg1 * StatConfig.SOFT_CAP_MULT1 + seg2 * StatConfig.SOFT_CAP_MULT2 + seg3 * StatConfig.SOFT_CAP_MULT3
end

function StatConfig.computeDerived(alloc: StatAllocation): DerivedCombatStats
	local effMelee = StatConfig.getEffectiveStatPoints(alloc.Melee or 1)
	local effDef = StatConfig.getEffectiveStatPoints(alloc.Defense or 1)
	local effSword = StatConfig.getEffectiveStatPoints(alloc.Sword or 1)
	local effGun = StatConfig.getEffectiveStatPoints(alloc.Gun or 1)
	local effFruit = StatConfig.getEffectiveStatPoints(alloc.DevilFruit or 1)
	local effSpirit = StatConfig.getEffectiveStatPoints(alloc.PathwaySpirituality or 1)
	local effHaki = StatConfig.getEffectiveStatPoints(alloc.HakiResonance or 1)
	local effTempo = StatConfig.getEffectiveStatPoints(alloc.TempoAgility or 1)
	local effTenacity = StatConfig.getEffectiveStatPoints(alloc.TenacityWillpower or 1)
	local effPrecision = StatConfig.getEffectiveStatPoints(alloc.PrecisionFerocity or 1)

	-- Segmented soft-capped utility ratios scaling smoothly all the way to STAT_CAP (2,500)
	local effCap = math.max(1, StatConfig.getEffectiveStatPoints(StatConfig.STAT_CAP))
	local tempoRatio = math.clamp(effTempo / effCap, 0, 1.0)
	local tenacityRatio = math.clamp(effTenacity / effCap, 0, 1.0)
	local precRatio = math.clamp(effPrecision / effCap, 0, 1.0)
	local hakiRatio = math.clamp(effHaki / effCap, 0, 1.0)

	return {
		maxHealth = StatConfig.BASE_HEALTH + math.floor(effDef * 12 + 0.5),
		maxEnergy = StatConfig.BASE_ENERGY + math.floor(effMelee * 5 + 0.5),
		meleeMult = 1.0 + effMelee * 0.012,
		swordMult = 1.0 + effSword * 0.012,
		gunMult = 1.0 + effGun * 0.012,
		fruitMult = 1.0 + effFruit * 0.012,
		pathwayMult = 1.0 + effSpirit * 0.012,
		pathwayM1Potency = 1.0 + math.min(0.60, effSpirit * 0.00035),
		hakiArmorPierce = hakiRatio * 0.35,
		hakiCoatingBonus = hakiRatio * 0.28,
		instinctRadiusBonus = hakiRatio * 80,
		dashVelocityMult = 1.0 + tempoRatio * 0.28,
		m1RecoveryMult = 1.0 - tempoRatio * 0.20,
		skillHasteMult = 1.0 - tempoRatio * 0.18,
		knockbackResist = tenacityRatio * 0.45,
		debuffDurationMult = 1.0 - tenacityRatio * 0.38,
		critChance = 0.05 + precRatio * 0.30,
		critDamageMult = 1.35 + precRatio * 0.45,
	}
end

return StatConfig
