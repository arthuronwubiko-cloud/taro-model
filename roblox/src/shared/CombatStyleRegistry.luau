--!strict
-- Complete 20-Combat-Style Registry:
--   * 1 Starter (Island #1, Free)
--   * 6 First-Sea Tier-1 Styles (Islands #2, #4, #6, #9, #13, #17 — VERITS (V|) ONLY, 0 Tarots!)
--   * 13 Sea 2 / Sea 3 Horizon Styles (lockedInSea1 = true)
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
		id = "tingen_street_brawling",
		name = "Tingen Street Brawling",
		sea = 1,
		tier = 0,
		trainerIsland = 1,
		veritPrice = 0,
		tarotPrice = 0,
		prereqStyleId = nil,
		prereqMastery = 0,
		baseDamage = 18,
		m1SpeedMult = 1.0,
		color = Color3.fromRGB(204, 184, 152),
		accentColor = Color3.fromRGB(224, 174, 48),
		lockedInSea1 = false,
		desc = "Balanced harbor pugilism taught on Island #1 Tethered Docks of Tingen.",
		moves = {
			{ key = "Z", name = "Cobble Jab", masteryReq = 1, baseDamage = 30, energy = 14, cd = 2.6, range = 20, radius = 10, archetype = "Projectile" },
			{ key = "X", name = "Dockside Haymaker", masteryReq = 35, baseDamage = 46, energy = 22, cd = 4.5, range = 18, radius = 12, archetype = "LinearDash", guardBreak = false },
			{ key = "C", name = "Tingen Uppercut", masteryReq = 75, baseDamage = 62, energy = 30, cd = 6.5, range = 14, radius = 15, archetype = "GrabSlam", guardBreak = true },
		},
	},

	-- === 6 FIRST-SEA TIER-1 STYLES (VERITS V| ONLY — tarotPrice = 0 ON ALL 6!) ===
	{
		id = "iron_knuckle_boxing",
		name = "Iron-Knuckle Boxing",
		sea = 1,
		tier = 1,
		trainerIsland = 2,
		veritPrice = 18000,
		tarotPrice = 0,
		prereqStyleId = "tingen_street_brawling",
		prereqMastery = 35,
		baseDamage = 21,
		m1SpeedMult = 1.04,
		color = Color3.fromRGB(168, 176, 188),
		accentColor = Color3.fromRGB(218, 132, 68),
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
		tier = 1,
		trainerIsland = 4,
		veritPrice = 45000,
		tarotPrice = 0,
		prereqStyleId = "iron_knuckle_boxing",
		prereqMastery = 65,
		baseDamage = 23,
		m1SpeedMult = 1.08,
		color = Color3.fromRGB(198, 152, 72),
		accentColor = Color3.fromRGB(248, 212, 112),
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
		tier = 1,
		trainerIsland = 6,
		veritPrice = 95000,
		tarotPrice = 0,
		prereqStyleId = "clockwork_piston_fu",
		prereqMastery = 95,
		baseDamage = 26,
		m1SpeedMult = 1.12,
		color = Color3.fromRGB(218, 86, 48),
		accentColor = Color3.fromRGB(255, 178, 72),
		lockedInSea1 = false,
		desc = "Blazing galley-master heel sweeps mastered aboard Island #6 Baratie Wreck Galley.",
		moves = {
			{ key = "Z", name = "Ember Heel", masteryReq = 1, baseDamage = 42, energy = 17, cd = 2.6, range = 24, radius = 12, archetype = "LinearDash" },
			{ key = "X", name = "Cyclone Roundhouse", masteryReq = 45, baseDamage = 62, energy = 26, cd = 4.7, range = 18, radius = 16, archetype = "AoEBurst" },
			{ key = "C", name = "Tempest Guillotine", masteryReq = 95, baseDamage = 82, energy = 35, cd = 7.0, range = 20, radius = 17, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "electro_coil_palm",
		name = "Electro-Coil Palm",
		sea = 1,
		tier = 1,
		trainerIsland = 9,
		veritPrice = 175000,
		tarotPrice = 0,
		prereqStyleId = "black_leg_tempest",
		prereqMastery = 120,
		baseDamage = 28,
		m1SpeedMult = 1.15,
		color = Color3.fromRGB(68, 192, 248),
		accentColor = Color3.fromRGB(168, 238, 255),
		lockedInSea1 = false,
		desc = "Capacitor-charged palm strikes taught in the lightning spires of Island #9.",
		moves = {
			{ key = "Z", name = "Arc Pulse", masteryReq = 1, baseDamage = 46, energy = 18, cd = 2.6, range = 30, radius = 11, archetype = "Projectile" },
			{ key = "X", name = "Static Blink-Palm", masteryReq = 45, baseDamage = 68, energy = 27, cd = 4.5, range = 28, radius = 13, archetype = "LinearDash" },
			{ key = "C", name = "Tesla Discharge", masteryReq = 95, baseDamage = 90, energy = 36, cd = 6.9, range = 22, radius = 19, archetype = "PiercingBeam", guardBreak = true },
		},
	},
	{
		id = "abyssal_tide_karate",
		name = "Abyssal Tide Karate",
		sea = 1,
		tier = 1,
		trainerIsland = 13,
		veritPrice = 290000,
		tarotPrice = 0,
		prereqStyleId = "electro_coil_palm",
		prereqMastery = 145,
		baseDamage = 31,
		m1SpeedMult = 1.14,
		color = Color3.fromRGB(36, 138, 186),
		accentColor = Color3.fromRGB(98, 238, 212),
		lockedInSea1 = false,
		desc = "Hydro-shockwave martial art drawing moisture from the air on Island #13.",
		moves = {
			{ key = "Z", name = "Riptide Palm", masteryReq = 1, baseDamage = 50, energy = 18, cd = 2.8, range = 32, radius = 13, archetype = "Projectile" },
			{ key = "X", name = "Maelstrom Surge", masteryReq = 45, baseDamage = 74, energy = 28, cd = 4.9, range = 24, radius = 16, archetype = "PiercingBeam" },
			{ key = "C", name = "Abyssal Undertow", masteryReq = 95, baseDamage = 98, energy = 38, cd = 7.2, range = 20, radius = 20, archetype = "GrabSlam", guardBreak = true },
		},
	},
	{
		id = "crimson_dragon_claw",
		name = "Crimson Dragon Claw",
		sea = 1,
		tier = 1,
		trainerIsland = 17,
		veritPrice = 460000,
		tarotPrice = 0,
		prereqStyleId = "abyssal_tide_karate",
		prereqMastery = 170,
		baseDamage = 34,
		m1SpeedMult = 1.18,
		color = Color3.fromRGB(218, 42, 62),
		accentColor = Color3.fromRGB(255, 198, 72),
		lockedInSea1 = false,
		desc = "First-Sea apex claw art carved into the obsidian bastions of Island #17.",
		moves = {
			{ key = "Z", name = "Dragon Talon Rend", masteryReq = 1, baseDamage = 56, energy = 19, cd = 2.7, range = 26, radius = 13, archetype = "LinearDash" },
			{ key = "X", name = "Cinder Fang Thrust", masteryReq = 45, baseDamage = 82, energy = 29, cd = 4.8, range = 28, radius = 15, archetype = "PiercingBeam" },
			{ key = "C", name = "Sovereign Core-Burst", masteryReq = 95, baseDamage = 108, energy = 40, cd = 7.4, range = 20, radius = 22, archetype = "GiantFinisher", guardBreak = true },
		},
	},

	-- === 13 SEA 2 & SEA 3 HORIZON STUBS (lockedInSea1 = true) ===
	{ id = "smog_piston_v2", name = "Smog Piston V2", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 1200000, tarotPrice = 1500, prereqStyleId = "clockwork_piston_fu", prereqMastery = 250, baseDamage = 40, m1SpeedMult = 1.18, color = Color3.fromRGB(162, 134, 92), accentColor = Color3.fromRGB(245, 206, 98), lockedInSea1 = true, desc = "[SEA 2] Evolved steam-hydraulic combat style.", moves = {} },
	{ id = "diable_tempest", name = "Diable Tempest Step", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 1500000, tarotPrice = 2500, prereqStyleId = "black_leg_tempest", prereqMastery = 300, baseDamage = 42, m1SpeedMult = 1.22, color = Color3.fromRGB(255, 92, 32), accentColor = Color3.fromRGB(255, 212, 72), lockedInSea1 = true, desc = "[SEA 2] Superheated aerial kick discipline.", moves = {} },
	{ id = "tesla_step", name = "Tesla Claw V2", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 1800000, tarotPrice = 2500, prereqStyleId = "electro_coil_palm", prereqMastery = 300, baseDamage = 44, m1SpeedMult = 1.24, color = Color3.fromRGB(72, 224, 255), accentColor = Color3.fromRGB(255, 255, 255), lockedInSea1 = true, desc = "[SEA 2] High-voltage lunge chains.", moves = {} },
	{ id = "shark_vortex_karate", name = "Maelstrom Karate V2", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 2000000, tarotPrice = 3000, prereqStyleId = "abyssal_tide_karate", prereqMastery = 320, baseDamage = 45, m1SpeedMult = 1.22, color = Color3.fromRGB(22, 112, 186), accentColor = Color3.fromRGB(112, 248, 224), lockedInSea1 = true, desc = "[SEA 2] Pressure-vortex strikes.", moves = {} },
	{ id = "dragon_talon_v2", name = "Dragon Talon Sovereign", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 2400000, tarotPrice = 3500, prereqStyleId = "crimson_dragon_claw", prereqMastery = 350, baseDamage = 48, m1SpeedMult = 1.24, color = Color3.fromRGB(218, 28, 48), accentColor = Color3.fromRGB(255, 168, 42), lockedInSea1 = true, desc = "[SEA 2] Upgraded ember talon arts.", moves = {} },
	{ id = "sanguine_art", name = "Sanguine Chalice Art", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 3200000, tarotPrice = 4000, prereqStyleId = "dragon_talon_v2", prereqMastery = 380, baseDamage = 50, m1SpeedMult = 1.24, color = Color3.fromRGB(178, 18, 52), accentColor = Color3.fromRGB(255, 82, 128), lockedInSea1 = true, desc = "[SEA 2] Crimson vitality-siphoning arts.", moves = {} },
	{ id = "fog_palm_mantra", name = "Fog-Palm Mantra", sea = 2, tier = 2, trainerIsland = 0, veritPrice = 2800000, tarotPrice = 3500, prereqStyleId = "iron_knuckle_boxing", prereqMastery = 320, baseDamage = 46, m1SpeedMult = 1.20, color = Color3.fromRGB(186, 198, 212), accentColor = Color3.fromRGB(168, 212, 255), lockedInSea1 = true, desc = "[SEA 2] Phantom-step palm counters.", moves = {} },
	{ id = "astral_godhuman", name = "Astral Godhuman", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 5000000, tarotPrice = 5000, prereqStyleId = "sanguine_art", prereqMastery = 400, baseDamage = 56, m1SpeedMult = 1.28, color = Color3.fromRGB(245, 206, 98), accentColor = Color3.fromRGB(255, 255, 255), lockedInSea1 = true, desc = "[SEA 3] Pinnacle unified astral hand-to-hand discipline.", moves = {} },
	{ id = "chronos_monk", name = "Chronos Bell-Monk", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 4800000, tarotPrice = 4500, prereqStyleId = "fog_palm_mantra", prereqMastery = 400, baseDamage = 54, m1SpeedMult = 1.26, color = Color3.fromRGB(212, 175, 55), accentColor = Color3.fromRGB(186, 248, 255), lockedInSea1 = true, desc = "[SEA 3] Time-delayed echo punches.", moves = {} },
	{ id = "abyssal_sovereign_fist", name = "Abyssal Sovereign Fist", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 5200000, tarotPrice = 5000, prereqStyleId = "shark_vortex_karate", prereqMastery = 400, baseDamage = 58, m1SpeedMult = 1.25, color = Color3.fromRGB(24, 186, 178), accentColor = Color3.fromRGB(128, 255, 224), lockedInSea1 = true, desc = "[SEA 3] Crushing deep-trench shockwaves.", moves = {} },
	{ id = "solar_dawn_kenpo", name = "Solar Dawn Kenpo", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 5400000, tarotPrice = 5000, prereqStyleId = "diable_tempest", prereqMastery = 400, baseDamage = 57, m1SpeedMult = 1.28, color = Color3.fromRGB(255, 186, 28), accentColor = Color3.fromRGB(255, 248, 198), lockedInSea1 = true, desc = "[SEA 3] Blinding noon-zenith martial art.", moves = {} },
	{ id = "void_grasp", name = "Astral Void-Grasp", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 5600000, tarotPrice = 5500, prereqStyleId = "tesla_step", prereqMastery = 400, baseDamage = 59, m1SpeedMult = 1.26, color = Color3.fromRGB(132, 68, 224), accentColor = Color3.fromRGB(224, 168, 255), lockedInSea1 = true, desc = "[SEA 3] Spatial-pull grapple pugilism.", moves = {} },
	{ id = "tarot_grandmaster", name = "Tarot Grandmaster", sea = 3, tier = 3, trainerIsland = 0, veritPrice = 6500000, tarotPrice = 6000, prereqStyleId = "astral_godhuman", prereqMastery = 500, baseDamage = 64, m1SpeedMult = 1.30, color = Color3.fromRGB(255, 215, 0), accentColor = Color3.fromRGB(186, 112, 255), lockedInSea1 = true, desc = "[SEA 3] Sovereign pinnacle synthesis of all 22 Arcana stances.", moves = {} },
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
	return CombatStyleRegistry.BY_ID.tingen_street_brawling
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
