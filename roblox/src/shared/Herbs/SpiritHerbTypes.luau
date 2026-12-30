--!strict
-- Shared Types, Rarity Odds, M1 Bonuses, 10-Archetype Skill Specs & Mastery Curves
-- for all 108 playable + 5 Second-Sea previews (113 total) Spirit Herbs

export type HerbRarity = "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythical"
export type HerbFamily = "Special" | "Elemental" | "Beast"
export type M1Style = "Martial" | "ElementalSword" | "ElementalSpear" | "ElementalBigFist" | "BeastClaw" | "BeastPaw"
export type MobilityType = "None" | "WaterWalk" | "Flight" | "DomainTeleport"

export type SkillBehaviorType = "Projectile" | "PiercingBeam" | "LinearDash" | "GrabSlam" | "ZoneDomain" | "SureHitTeleport" | "ToggleTransform" | "FlightChannel" | "CounterShield" | "GiantFinisher"

export type SkillSpec = {
	behavior: SkillBehaviorType,
	energy: number,
	cd: number,
	dmgMult: number,
	range: number,
	radius: number,
	duration: number?,
	windup: number?,
	guardBreak: boolean?,
	vfxPreset: string,
	masteryReq: number,
}

export type HerbMoveSet = {
	m1Name: string,
	z: string,
	x: string,
	c: string,
	v: string,
	f: string,
	g: string,
	awakenedPreview: {
		z: string,
		x: string,
		c: string,
		v: string,
		f: string,
		g: string,
		tarotCost: number,
	},
}

export type SpiritHerbDef = {
	num: string,
	id: string,
	name: string,
	rarity: HerbRarity,
	family: HerbFamily,
	m1Style: M1Style,
	comboHits: number, -- 5 (Standard/Heavy) or 6 (Fast/Feral)
	veritPrice: number,
	robuxPrice: number,
	color: Color3,
	accentColor: Color3,
	mobility: MobilityType,
	flightSpeed: number?, -- Studs/sec for Flyers (Light #1 ~210, Lightning #2 ~198, Phoenix #3 ~188)
	domainRange: number?, -- Studs for Gate (95-130), Surge Field (190-260), Mirror (95-130)
	secondSeaPreviewOnly: boolean?,
	masteryTier: "Standard" | "Heavy" | "Apex",
	moves: HerbMoveSet,
	skillSpecs: { [string]: SkillSpec }?,
}

local SpiritHerbTypes = {}

SpiritHerbTypes.GACHA_WEIGHTS = {
	Common = 55.3,
	Uncommon = 27.0,
	Rare = 14.0,
	Legendary = 3.2,
	Mythical = 0.5,
}

SpiritHerbTypes.M1_RARITY_BONUS = {
	Common = 0.35,
	Uncommon = 0.45,
	Rare = 0.60,
	Legendary = 0.75,
	Mythical = 0.90,
} :: { [string]: number }

-- Early-game viability tuning: Common/Uncommon herbs cast faster and cheaper
SpiritHerbTypes.RARITY_CD_MULT = {
	Common = 0.85,
	Uncommon = 0.85,
	Rare = 0.92,
	Legendary = 0.96,
	Mythical = 1.00,
} :: { [string]: number }

SpiritHerbTypes.RARITY_ENERGY_MULT = {
	Common = 0.80,
	Uncommon = 0.80,
	Rare = 0.90,
	Legendary = 0.95,
	Mythical = 1.00,
} :: { [string]: number }

SpiritHerbTypes.LOW_HP_FLIGHT_FLOOR = 0.65

SpiritHerbTypes.MASTERY_UNLOCKS = {
	Standard = { Z = 10, X = 25, C = 50, V = 70, F = 80, G = 110 },
	Heavy = { Z = 10, X = 30, C = 55, V = 75, F = 85, G = 115 },
	Apex = { Z = 10, X = 35, C = 60, V = 80, F = 90, G = 120 },
} :: { [string]: { [string]: number } }

-- Helper to construct a complete HerbMoveSet cleanly with named M1, Z-G, and Second-Sea Awakened Preview
function SpiritHerbTypes.makeMoves(baseName: string, m1: string, z: string, x: string, c: string, v: string, f: string, g: string, tarotCost: number): HerbMoveSet
	return {
		m1Name = m1,
		z = z,
		x = x,
		c = c,
		v = v,
		f = f,
		g = g,
		awakenedPreview = {
			z = "Awakened " .. z,
			x = "Awakened " .. x,
			c = "Awakened " .. c,
			v = "Awakened " .. v,
			f = "Awakened " .. f,
			g = "Sovereign " .. g .. " (" .. baseName .. ")",
			tarotCost = tarotCost,
		},
	}
end

return SpiritHerbTypes
