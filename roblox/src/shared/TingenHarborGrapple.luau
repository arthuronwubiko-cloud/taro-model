--!strict
-- Single Ultra-Cheap High-Effectiveness Grapple: "Tingen Harbor Grapple" (100 Verits V| in Hotbar Slot [3])
-- Sold on #1 Tethered Docks of Tingen & #0 Sanctuary of the Tarot (no multi-tier grapples, no crafting bench!)

export type GrappleM1Config = {
	name: string,
	energyCostTerrain: number,
	cooldown: number,
	clawSpeed: number,
	maxRange: number,
	crosshairMagnetRadius: number,
	slingshotMinSpeed: number,
	slingshotMaxSpeed: number,
	seawaterRescueGraceSec: number,
}

export type GrappleZConfig = {
	name: string,
	masteryUnlock: number,
	cooldown: number,
	energyCost: number,
	zipSpeed: number,
	baseDamage: number,
	inheritsPathwayM1: boolean,
	forgeSavantBonus: number,
}

export type GrappleXConfig = {
	name: string,
	masteryUnlock: number,
	cooldown: number,
	energyCost: number,
	antiAirYankRange: number,
	baseDamage: number,
	guardChip: boolean,
	inheritsPathwayM1: boolean,
	forgeSavantBonus: number,
}

export type GrappleConfig = {
	id: string,
	name: string,
	slot: number,
	veritPrice: number,
	sellerIslands: { number },
	gauntletColor: Color3,
	spoolAccentColor: Color3,
	metalness: number,
	roughness: number,
	pooledCableSegments: number,
	serverMaxRange: number,
	m1: GrappleM1Config,
	zMove: GrappleZConfig,
	xMove: GrappleXConfig,
}

export type GrappleCastAction = "SwingStart" | "SwingEnd" | "ZipBlitz" | "SkySlam"

export type GrappleCastPayload = {
	action: GrappleCastAction,
	targetPos: Vector3?,
	targetUserId: number?,
	targetModelName: string?,
}

export type GrappleSyncPayload = {
	casterUserId: number,
	action: GrappleCastAction,
	originPos: Vector3,
	targetPos: Vector3,
	active: boolean,
}

local TingenHarborGrapple: GrappleConfig = {
	id = "tingen_harbor_grapple",
	name = "Tingen Harbor Grapple",
	slot = 3, -- Equips into Slot [3] Auxiliary (Sword / Gun / Tingen Harbor Grapple)
	veritPrice = 100,
	sellerIslands = { 0, 1 }, -- #0 Sanctuary of the Tarot & #1 Tethered Docks of Tingen

	-- PBR Victorian Gunmetal & Brass Winch Gauntlet
	gauntletColor = Color3.fromRGB(58, 62, 72),
	spoolAccentColor = Color3.fromRGB(224, 159, 62),
	metalness = 0.92,
	roughness = 0.24,
	pooledCableSegments = 7, -- 6-to-8 pooled 3D braided steel segments (8GB-RAM friendly)
	serverMaxRange = 245, -- Server-authoritative distance check (240 + 5 tolerance)

	-- M1 Swing / Grapple (0 Energy on Terrain, 1.2s CD)
	m1 = {
		name = "Harbor Talon Swing",
		energyCostTerrain = 0,
		cooldown = 1.2,
		clawSpeed = 320,
		maxRange = 240,
		crosshairMagnetRadius = 3.5,
		slingshotMinSpeed = 135,
		slingshotMaxSpeed = 155,
		seawaterRescueGraceSec = 0.6,
	},

	-- [Z] Pneumatic Zip-Blitz (Mastery Lv 1, 4s CD)
	zMove = {
		name = "Pneumatic Zip-Blitz",
		masteryUnlock = 1,
		cooldown = 4.0,
		energyCost = 18,
		zipSpeed = 175,
		baseDamage = 34,
		inheritsPathwayM1 = true,
		forgeSavantBonus = 0.15,
	},

	-- [X] Whiplash Sky-Slam (Mastery Lv 15, 7.5s CD)
	xMove = {
		name = "Whiplash Sky-Slam",
		masteryUnlock = 15,
		cooldown = 7.5,
		energyCost = 28,
		antiAirYankRange = 110,
		baseDamage = 52,
		guardChip = true,
		inheritsPathwayM1 = true,
		forgeSavantBonus = 0.15,
	},
}

return TingenHarborGrapple
