--!strict
-- Complete 20-Combat-Style Registry:
--   * 1 Starter (Island #1, Free)
--   * 6 First-Sea Tier-1 Styles (Islands #2, #4, #6, #9, #13, #17 — VERITS (V|) ONLY, 0 Tarots!)
--   * 13 Sea 2 / Sea 3 Horizon Styles (seaRequired = 2 / 3, lockedInSea1 = true, FULL Z/X/C moves!)
-- Leaf module: zero internal requires.

export type CombatStyleMove = {
	key: "Z" | "X" | "C",
	name: string,
	masteryReq: number,
	baseDamage: number,
	energy: number,
	cd: number,
	range: number,
	radius: number,
	archetype: string,
	guardBreak: boolean?,
}

export type CombatStyleDef = {
	id: string,
	name: string,
	sea: number,
	seaRequired: number,
	tier: number,
	trainerIsland: number,
	veritPrice: number,
	tarotPrice: number,
	prereqStyleId: string?,
	prereqMastery: number,
	baseDamage: number,
	m1SpeedMult: number,
	color: Color3,
	accentColor: Color3,
	lockedInSea1: boolean,
	desc: string,
	moves: { CombatStyleMove },
}

local CombatStyleRegistry = {}

local LIST: { CombatStyleDef } = {
	-- === STARTER (SEA 1, TIER 0) ===
	{
		id = "harbor_street_brawling",
		name = "Harbor Street Brawling",
		sea = 1,
		seaRequired = 1,
		tier = 0,
		trainerIsland = 1,
		veritPrice = 0,
		tarotPrice = 0,
		prereqStyleId = nil,
		prereqMastery = 0,
		baseDamage = 18,
		m1SpeedMult = 1.0,
		color = Color3.fromRGB(204, 184, 152),
		accentColor = Color3.fromRGB(214, 174, 48),
		lockedInSea1 = false,
		desc = "Balanced harbor boxing taught on Island #1 North Docks.",
		moves = {
			{ key = "Z", name = "Cobble Jab", masteryReq = 1, baseDamage = 30, energy = 14, cd = 2.6, range = 20, radius = 10, archetype = "Projectile" },
			{ key = "X", name = "Dockside Haymaker", masteryReq = 35, baseDamage = 46, energy = 22, cd = 4.5, range = 18, radius = 12, archetype = "LinearDash", guardBreak = false },
			{ key = "C", name = "Harbor Uppercut", masteryReq = 75, baseDamage = 62, energy = 30, cd = 6.5, range = 14, radius = 15, archetype = "GrabSlam", guardBreak = true },
		},
	},

	-- === 6 FIRST-SEA TIER-1 STYLES (VERITS V| ONLY — tarotPrice = 0 ON ALL 6!) ===
	{
		id = "iron_knuckle_boxing",
		name = "Iron-Knuckle Boxing",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 2,
		veritPrice = 18000,
		tarotPrice = 0,
		prereqStyleId = "harbor_street_brawling",
		prereqMastery = 35,
		baseDamage = 21,
		m1SpeedMult = 1.04,
		color = Color3.fromRGB(168, 176, 188),
		accentColor = Color3.fromRGB(214, 132, 68),
		lockedInSea1 = false,
		desc = "Heavy brass-wrapped hooks forged for shattering guard posture on Island #2.",
		moves = {
			{ key = "Z", name = "Rivet Straight", masteryReq = 1, baseDamage = 34, energy = 15, cd = 2.8, range = 22, radius = 10, archetype = "LinearDash" },
			{ key = "X", name = "Foundry Body-Blow", masteryReq = 45, baseDamage = 52, energy = 24, cd = 4.8, range = 16, radius = 13, archetype = "GrabSlam", guardBreak = true },
			{ key = "C", name = "Bell-Ringer Flurry", masteryReq = 95, baseDamage = 68, energy = 32, cd = 6.8, range = 20, radius = 15, archetype = "AoEBurst" },
		},
	},
	{
		id = "clockwork_piston_fu",
		name = "Clockwork Piston-Fu",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 4,
		veritPrice = 45000,
		tarotPrice = 0,
		prereqStyleId = "iron_knuckle_boxing",
		prereqMastery = 65,
		baseDamage = 23,
		m1SpeedMult = 1.08,
		color = Color3.fromRGB(198, 152, 72),
		accentColor = Color3.fromRGB(216, 194, 108),
		lockedInSea1 = false,
		desc = "Steam-pressurized elbow drives learned behind Island #4 clock-towers.",
		moves = {
			{ key = "Z", name = "Escapement Snap", masteryReq = 1, baseDamage = 38, energy = 16, cd = 2.7, range = 26, radius = 11, archetype = "Projectile" },
			{ key = "X", name = "Piston Drive", masteryReq = 45, baseDamage = 56, energy = 25, cd = 4.6, range = 24, radius = 12, archetype = "LinearDash" },
			{ key = "C", name = "Overpressure Valve", masteryReq = 95, baseDamage = 74, energy = 34, cd = 6.8, range = 16, radius = 18, archetype = "AoEBurst", guardBreak = true },
		},
	},
	{
		id = "black_leg_tempest",
		name = "Black-Leg Tempest Kick",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 6,
		veritPrice = 95000,
		tarotPrice = 0,
		prereqStyleId = "clockwork_piston_fu",
		prereqMastery = 95,
		baseDamage = 26,
		m1SpeedMult = 1.12,
		color = Color3.fromRGB(214, 86, 48),
		accentColor = Color3.fromRGB(216, 168, 72),
		lockedInSea1 = false,
		desc = "Blazing galley-chef heel sweeps mastered aboard Island #6 Wrecked Galley.",
		moves = {
			{ key = "Z", name = "Ember Heel", masteryReq = 1, baseDamage = 42, energy = 17, cd = 2.6, range = 24, radius = 12, archetype = "LinearDash" },
			{ key = "X", name = "Cyclone Roundhouse", masteryReq = 45, baseDamage = 62, energy = 26, cd = 4.7, range = 18, radius = 16, archetype = "AoEBurst" },
			{ key = "C", name = "Tempest Guillotine", masteryReq = 95, baseDamage = 82, energy = 35, cd = 7.0, range = 20, radius = 17, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "storm_coil_palm",
		name = "Storm-Coil Palm",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 9,
		veritPrice = 175000,
		tarotPrice = 0,
		prereqStyleId = "black_leg_tempest",
		prereqMastery = 120,
		baseDamage = 28,
		m1SpeedMult = 1.15,
		color = Color3.fromRGB(68, 186, 216),
		accentColor = Color3.fromRGB(168, 212, 217),
		lockedInSea1 = false,
		desc = "Static-charged palm strikes taught in the lightning spires of Island #9.",
		moves = {
			{ key = "Z", name = "Arc Pulse", masteryReq = 1, baseDamage = 46, energy = 18, cd = 2.6, range = 30, radius = 11, archetype = "Projectile" },
			{ key = "X", name = "Static Blink-Palm", masteryReq = 45, baseDamage = 68, energy = 27, cd = 4.5, range = 28, radius = 13, archetype = "LinearDash" },
			{ key = "C", name = "Coil Discharge", masteryReq = 95, baseDamage = 90, energy = 36, cd = 6.9, range = 22, radius = 19, archetype = "PiercingBeam", guardBreak = true },
		},
	},
	{
		id = "abyssal_tide_martial",
		name = "Deep Tide Martial Art",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 13,
		veritPrice = 290000,
		tarotPrice = 0,
		prereqStyleId = "storm_coil_palm",
		prereqMastery = 145,
		baseDamage = 31,
		m1SpeedMult = 1.14,
		color = Color3.fromRGB(36, 138, 186),
		accentColor = Color3.fromRGB(98, 214, 202),
		lockedInSea1 = false,
		desc = "Water-shockwave martial art drawing moisture from the air on Island #13.",
		moves = {
			{ key = "Z", name = "Riptide Palm", masteryReq = 1, baseDamage = 50, energy = 18, cd = 2.8, range = 32, radius = 13, archetype = "Projectile" },
			{ key = "X", name = "Whirlpool Surge", masteryReq = 45, baseDamage = 74, energy = 28, cd = 4.9, range = 24, radius = 16, archetype = "PiercingBeam" },
			{ key = "C", name = "Deep Undertow", masteryReq = 95, baseDamage = 98, energy = 38, cd = 7.2, range = 20, radius = 20, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "crimson_ember_claw",
		name = "Crimson Dragon Claw",
		sea = 1,
		seaRequired = 1,
		tier = 1,
		trainerIsland = 17,
		veritPrice = 460000,
		tarotPrice = 0,
		prereqStyleId = "abyssal_tide_martial",
		prereqMastery = 170,
		baseDamage = 34,
		m1SpeedMult = 1.18,
		color = Color3.fromRGB(214, 42, 62),
		accentColor = Color3.fromRGB(216, 182, 72),
		lockedInSea1 = false,
		desc = "First-Sea apex claw art carved into the dark bastions of Island #17.",
		moves = {
			{ key = "Z", name = "Dragon Talon Rend", masteryReq = 1, baseDamage = 56, energy = 19, cd = 2.7, range = 26, radius = 13, archetype = "LinearDash" },
			{ key = "X", name = "Cinder Fang Thrust", masteryReq = 45, baseDamage = 82, energy = 29, cd = 4.8, range = 28, radius = 15, archetype = "PiercingBeam" },
			{ key = "C", name = "Sovereign Core-Burst", masteryReq = 95, baseDamage = 108, energy = 40, cd = 7.4, range = 20, radius = 22, archetype = "GiantFinisher", guardBreak = true },
		},
	},

	-- === 13 SEA 2 & SEA 3 HORIZON STYLES (lockedInSea1 = true, FULL Z/X/C moves!) ===
	{
		id = "boiler_piston_v2",
		name = "Boiler Piston V2",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 1200000, tarotPrice = 1500,
		prereqStyleId = "clockwork_piston_fu", prereqMastery = 250,
		baseDamage = 40, m1SpeedMult = 1.18,
		color = Color3.fromRGB(162, 134, 92), accentColor = Color3.fromRGB(214, 186, 98),
		lockedInSea1 = true,
		desc = "[SEA 2] Evolved steam-hydraulic combat style.",
		moves = {
			{ key = "Z", name = "Twin Valve Shot", masteryReq = 100, baseDamage = 64, energy = 22, cd = 2.6, range = 30, radius = 12, archetype = "Projectile" },
			{ key = "X", name = "Boiler Rush", masteryReq = 175, baseDamage = 92, energy = 30, cd = 4.6, range = 26, radius = 14, archetype = "LinearDash" },
			{ key = "C", name = "Furnace Shockwave", masteryReq = 260, baseDamage = 122, energy = 40, cd = 7.0, range = 22, radius = 20, archetype = "AoEBurst", guardBreak = true },
		},
	},
	{
		id = "flame_tempest",
		name = "Flame Step Kick",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 1500000, tarotPrice = 2500,
		prereqStyleId = "black_leg_tempest", prereqMastery = 300,
		baseDamage = 42, m1SpeedMult = 1.22,
		color = Color3.fromRGB(214, 92, 32), accentColor = Color3.fromRGB(216, 186, 72),
		lockedInSea1 = true,
		desc = "[SEA 2] Superheated aerial kick discipline.",
		moves = {
			{ key = "Z", name = "Flame Step Snap", masteryReq = 100, baseDamage = 68, energy = 22, cd = 2.5, range = 28, radius = 12, archetype = "LinearDash" },
			{ key = "X", name = "Blazing Heel Spin", masteryReq = 180, baseDamage = 98, energy = 32, cd = 4.5, range = 22, radius = 17, archetype = "AoEBurst" },
			{ key = "C", name = "Meteor Drop Kick", masteryReq = 270, baseDamage = 130, energy = 42, cd = 7.1, range = 24, radius = 19, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "voltaic_claw_v2",
		name = "Thunder Claw V2",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 1800000, tarotPrice = 2500,
		prereqStyleId = "storm_coil_palm", prereqMastery = 300,
		baseDamage = 44, m1SpeedMult = 1.24,
		color = Color3.fromRGB(72, 198, 216), accentColor = Color3.fromRGB(208, 214, 217),
		lockedInSea1 = true,
		desc = "[SEA 2] High-voltage lunge chains.",
		moves = {
			{ key = "Z", name = "Volt Spike", masteryReq = 100, baseDamage = 72, energy = 23, cd = 2.5, range = 34, radius = 12, archetype = "Projectile" },
			{ key = "X", name = "Lightning Lunge", masteryReq = 180, baseDamage = 102, energy = 32, cd = 4.4, range = 32, radius = 14, archetype = "LinearDash" },
			{ key = "C", name = "Storm Claw Lance", masteryReq = 270, baseDamage = 136, energy = 42, cd = 6.9, range = 28, radius = 20, archetype = "PiercingBeam", guardBreak = true },
		},
	},
	{
		id = "tide_vortex_martial",
		name = "Whirlpool Fist V2",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 2000000, tarotPrice = 3000,
		prereqStyleId = "abyssal_tide_martial", prereqMastery = 320,
		baseDamage = 45, m1SpeedMult = 1.22,
		color = Color3.fromRGB(22, 112, 186), accentColor = Color3.fromRGB(112, 214, 206),
		lockedInSea1 = true,
		desc = "[SEA 2] Pressure-vortex strikes.",
		moves = {
			{ key = "Z", name = "Hydro Bullet", masteryReq = 100, baseDamage = 74, energy = 23, cd = 2.6, range = 36, radius = 13, archetype = "Projectile" },
			{ key = "X", name = "Current Breaker", masteryReq = 190, baseDamage = 106, energy = 33, cd = 4.7, range = 26, radius = 18, archetype = "PiercingBeam" },
			{ key = "C", name = "Whirlpool Slam", masteryReq = 280, baseDamage = 140, energy = 44, cd = 7.2, range = 24, radius = 22, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "ember_talon_sovereign",
		name = "Dragon Talon Sovereign",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 2400000, tarotPrice = 3500,
		prereqStyleId = "crimson_ember_claw", prereqMastery = 350,
		baseDamage = 48, m1SpeedMult = 1.24,
		color = Color3.fromRGB(214, 28, 48), accentColor = Color3.fromRGB(216, 168, 42),
		lockedInSea1 = true,
		desc = "[SEA 2] Upgraded ember talon arts.",
		moves = {
			{ key = "Z", name = "Talon Blitz", masteryReq = 110, baseDamage = 78, energy = 24, cd = 2.6, range = 28, radius = 14, archetype = "LinearDash" },
			{ key = "X", name = "Ash Claw Barrage", masteryReq = 200, baseDamage = 112, energy = 34, cd = 4.8, range = 26, radius = 17, archetype = "AoEBurst" },
			{ key = "C", name = "Ember Crown Crash", masteryReq = 300, baseDamage = 148, energy = 46, cd = 7.4, range = 24, radius = 23, archetype = "GiantFinisher", guardBreak = true },
		},
	},
	{
		id = "sanguine_art",
		name = "Crimson Chalice Art",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 3200000, tarotPrice = 4000,
		prereqStyleId = "ember_talon_sovereign", prereqMastery = 380,
		baseDamage = 50, m1SpeedMult = 1.24,
		color = Color3.fromRGB(178, 18, 52), accentColor = Color3.fromRGB(214, 82, 128),
		lockedInSea1 = true,
		desc = "[SEA 2] Crimson vitality-siphoning arts.",
		moves = {
			{ key = "Z", name = "Crimson Fang", masteryReq = 120, baseDamage = 82, energy = 25, cd = 2.7, range = 30, radius = 14, archetype = "Projectile" },
			{ key = "X", name = "Vital Pull", masteryReq = 220, baseDamage = 118, energy = 35, cd = 4.9, range = 28, radius = 16, archetype = "GrabSlam" },
			{ key = "C", name = "Chalice Drain Nova", masteryReq = 320, baseDamage = 156, energy = 48, cd = 7.5, range = 24, radius = 22, archetype = "AoEBurst", guardBreak = true },
		},
	},
	{
		id = "fog_palm_mantra",
		name = "Fog-Palm Stance",
		sea = 2, seaRequired = 2, tier = 2, trainerIsland = 0,
		veritPrice = 2800000, tarotPrice = 3500,
		prereqStyleId = "iron_knuckle_boxing", prereqMastery = 320,
		baseDamage = 46, m1SpeedMult = 1.20,
		color = Color3.fromRGB(186, 198, 212), accentColor = Color3.fromRGB(168, 206, 217),
		lockedInSea1 = true,
		desc = "[SEA 2] Phantom-step palm counters.",
		moves = {
			{ key = "Z", name = "Mist Palm Thrust", masteryReq = 110, baseDamage = 76, energy = 24, cd = 2.7, range = 28, radius = 13, archetype = "LinearDash" },
			{ key = "X", name = "Veil Counter", masteryReq = 210, baseDamage = 108, energy = 33, cd = 4.7, range = 22, radius = 16, archetype = "GrabSlam" },
			{ key = "C", name = "Whiteout Palm Blast", masteryReq = 300, baseDamage = 142, energy = 44, cd = 7.2, range = 26, radius = 21, archetype = "PiercingBeam", guardBreak = true },
		},
	},
	{
		id = "astral_godhuman",
		name = "Starlight Grand Fist",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 5000000, tarotPrice = 5000,
		prereqStyleId = "sanguine_art", prereqMastery = 400,
		baseDamage = 56, m1SpeedMult = 1.28,
		color = Color3.fromRGB(214, 186, 98), accentColor = Color3.fromRGB(212, 212, 212),
		lockedInSea1 = true,
		desc = "[SEA 3] Pinnacle unified hand-to-hand discipline.",
		moves = {
			{ key = "Z", name = "Comet Jab", masteryReq = 150, baseDamage = 92, energy = 26, cd = 2.6, range = 36, radius = 14, archetype = "Projectile" },
			{ key = "X", name = "Starfall Dash", masteryReq = 260, baseDamage = 134, energy = 38, cd = 4.8, range = 32, radius = 18, archetype = "LinearDash" },
			{ key = "C", name = "Sixth Realm Burst", masteryReq = 380, baseDamage = 178, energy = 52, cd = 7.6, range = 26, radius = 24, archetype = "GiantFinisher", guardBreak = true },
		},
	},
	{
		id = "chronos_monk",
		name = "Clock Bell Monk",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 4800000, tarotPrice = 4500,
		prereqStyleId = "fog_palm_mantra", prereqMastery = 400,
		baseDamage = 54, m1SpeedMult = 1.26,
		color = Color3.fromRGB(212, 175, 55), accentColor = Color3.fromRGB(186, 212, 217),
		lockedInSea1 = true,
		desc = "[SEA 3] Time-delayed echo punches.",
		moves = {
			{ key = "Z", name = "Chime Knuckle", masteryReq = 150, baseDamage = 88, energy = 25, cd = 2.7, range = 32, radius = 13, archetype = "Projectile" },
			{ key = "X", name = "Echo Step Strike", masteryReq = 250, baseDamage = 128, energy = 36, cd = 4.8, range = 28, radius = 17, archetype = "LinearDash" },
			{ key = "C", name = "Twelfth Toll Slam", masteryReq = 360, baseDamage = 170, energy = 50, cd = 7.5, range = 24, radius = 23, archetype = "AoEBurst", guardBreak = true },
		},
	},
	{
		id = "abyssal_sovereign_fist",
		name = "Deep Trench Fist",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 5200000, tarotPrice = 5000,
		prereqStyleId = "tide_vortex_martial", prereqMastery = 400,
		baseDamage = 58, m1SpeedMult = 1.25,
		color = Color3.fromRGB(24, 186, 178), accentColor = Color3.fromRGB(128, 214, 206),
		lockedInSea1 = true,
		desc = "[SEA 3] Crushing deep-trench shockwaves.",
		moves = {
			{ key = "Z", name = "Trench Pulse", masteryReq = 150, baseDamage = 94, energy = 27, cd = 2.8, range = 34, radius = 15, archetype = "Projectile" },
			{ key = "X", name = "Abyssal Clamp", masteryReq = 260, baseDamage = 136, energy = 38, cd = 4.9, range = 26, radius = 18, archetype = "GrabSlam" },
			{ key = "C", name = "Ocean Floor Break", masteryReq = 380, baseDamage = 182, energy = 54, cd = 7.8, range = 26, radius = 25, archetype = "GiantFinisher", guardBreak = true },
		},
	},
	{
		id = "solar_dawn_kenpo",
		name = "Dawn Sun Martial Art",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 5400000, tarotPrice = 5000,
		prereqStyleId = "flame_tempest", prereqMastery = 400,
		baseDamage = 57, m1SpeedMult = 1.28,
		color = Color3.fromRGB(214, 174, 28), accentColor = Color3.fromRGB(216, 212, 186),
		lockedInSea1 = true,
		desc = "[SEA 3] Blinding noon-zenith martial art.",
		moves = {
			{ key = "Z", name = "Sunbeam Palm", masteryReq = 150, baseDamage = 94, energy = 26, cd = 2.6, range = 36, radius = 14, archetype = "PiercingBeam" },
			{ key = "X", name = "High-Noon Sweep", masteryReq = 260, baseDamage = 136, energy = 38, cd = 4.7, range = 28, radius = 18, archetype = "LinearDash" },
			{ key = "C", name = "Zenith Flare Crash", masteryReq = 380, baseDamage = 180, energy = 52, cd = 7.6, range = 26, radius = 24, archetype = "GiantFinisher", guardBreak = true },
		},
	},
	{
		id = "void_grasp",
		name = "Star Void-Grasp",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 5600000, tarotPrice = 5500,
		prereqStyleId = "voltaic_claw_v2", prereqMastery = 400,
		baseDamage = 59, m1SpeedMult = 1.26,
		color = Color3.fromRGB(132, 68, 212), accentColor = Color3.fromRGB(204, 168, 217),
		lockedInSea1 = true,
		desc = "[SEA 3] Space-pull grapple boxing.",
		moves = {
			{ key = "Z", name = "Rift Snatch", masteryReq = 160, baseDamage = 96, energy = 27, cd = 2.7, range = 38, radius = 14, archetype = "Projectile" },
			{ key = "X", name = "Gravity Fold Slam", masteryReq = 270, baseDamage = 140, energy = 39, cd = 4.9, range = 28, radius = 18, archetype = "GrabSlam" },
			{ key = "C", name = "Void Collapse", masteryReq = 390, baseDamage = 186, energy = 55, cd = 7.8, range = 28, radius = 25, archetype = "AoEBurst", guardBreak = true },
		},
	},
	{
		id = "tarot_grandmaster",
		name = "Tarot Grandmaster",
		sea = 3, seaRequired = 3, tier = 3, trainerIsland = 0,
		veritPrice = 6500000, tarotPrice = 6000,
		prereqStyleId = "astral_godhuman", prereqMastery = 500,
		baseDamage = 64, m1SpeedMult = 1.30,
		color = Color3.fromRGB(214, 186, 48), accentColor = Color3.fromRGB(186, 112, 214),
		lockedInSea1 = true,
		desc = "[SEA 3] Sovereign pinnacle synthesis of all 22 Arcana stances.",
		moves = {
			{ key = "Z", name = "Arcana Lance", masteryReq = 180, baseDamage = 104, energy = 28, cd = 2.5, range = 40, radius = 15, archetype = "PiercingBeam" },
			{ key = "X", name = "Star-Wheel Surge", masteryReq = 300, baseDamage = 152, energy = 40, cd = 4.7, range = 34, radius = 19, archetype = "LinearDash" },
			{ key = "C", name = "Grand Tarot Verdict", masteryReq = 420, baseDamage = 204, energy = 58, cd = 7.9, range = 30, radius = 26, archetype = "GiantFinisher", guardBreak = true },
		},
	},
}

CombatStyleRegistry.ALL = LIST
CombatStyleRegistry.BY_ID = {} :: { [string]: CombatStyleDef }
CombatStyleRegistry.SEA1_TRAINERS = {} :: { [number]: CombatStyleDef }

for _, def in ipairs(LIST) do
	CombatStyleRegistry.BY_ID[def.id] = def
	if def.sea == 1 and def.tier == 1 and def.trainerIsland >= 1 then
		CombatStyleRegistry.SEA1_TRAINERS[def.trainerIsland] = def
	end
end

function CombatStyleRegistry.get(id: string?): CombatStyleDef
	if id and CombatStyleRegistry.BY_ID[id] then
		return CombatStyleRegistry.BY_ID[id]
	end
	return CombatStyleRegistry.BY_ID.harbor_street_brawling
end

function CombatStyleRegistry.getByTrainerIsland(islandIndex: number): CombatStyleDef?
	return CombatStyleRegistry.SEA1_TRAINERS[islandIndex]
end

function CombatStyleRegistry.getMove(styleId: string?, key: string): CombatStyleMove?
	local style = CombatStyleRegistry.get(styleId)
	local k = string.upper(key)
	for _, mv in ipairs(style.moves) do
		if mv.key == k then
			return mv
		end
	end
	return nil
end

return CombatStyleRegistry
