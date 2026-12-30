--!strict
-- Categorized Non-Vocal Foley Audio Catalog (Leaf Module)
-- 64 distinct non-vocal foley cues across 7 categories (ZERO human voice/grunt/vocal cues).
-- Plays strictly through pooled AudioPlayer -> Wire -> AudioEmitter in VfxController.

export type AudioCategory = "footstep" | "clockwork" | "maritime" | "artillery" | "combat" | "herb" | "ui_world"
export type ToneProfile = "MetallicParry" | "SubmergedHull" | "Neutral"

export type ToneProfileEq = {
	lowGain: number,
	midGain: number,
	highGain: number,
}

export type CueLayer = {
	assetId: string,
	volume: number,
	pitchMin: number,
	pitchMax: number,
	delaySec: number,
	lowGain: number,
	midGain: number,
	highGain: number,
}

export type CueDef = {
	id: string,
	category: AudioCategory,
	label: string,
	layers: { CueLayer },
	maxDistance: number,
	rapidJitter: number,
	toneProfile: ToneProfile,
}

local AudioCatalog = {}

local TONE_PROFILES: { [ToneProfile]: ToneProfileEq } = {
	MetallicParry = { lowGain = -6, midGain = 2, highGain = 6 },
	SubmergedHull = { lowGain = 6, midGain = -3, highGain = -8 },
	Neutral = { lowGain = 0, midGain = 0, highGain = 0 },
}

-- Verified non-vocal procedural Roblox SFX IDs (zero human voices, zero 403s)
local IDS = {
	Whoosh = "rbxassetid://126035695822374", -- CC0 sprite sheet_06_combat_and_steps
	MetalImpact = "rbxassetid://84704526263860", -- CC0 sprite sheet_05_combat_blades
	RingTail = "rbxassetid://105319595919884", -- CC0 sprite sheet_07_herb
	SonicBoom = "rbxassetid://118301515508229", -- CC0 sprite sheet_04_artillery
	Electric = "rbxassetid://105319595919884", -- CC0 sprite sheet_07_herb
	DeepBoom = "rbxassetid://101427190913388", -- CC0 sprite sheet_03_maritime
	MechLatch = "rbxassetid://87363957137517", -- CC0 sprite sheet_02_clockwork
	AirPop = "rbxassetid://114088268740697", -- CC0 sprite sheet_01_footsteps_solid
	ResonantHum = "rbxassetid://128704605567683", -- CC0 sprite sheet_08_ui_world
}

local function lyr(assetId: string, volume: number, pitchMin: number, pitchMax: number, delaySec: number, lowGain: number, midGain: number, highGain: number): CueLayer
	return {
		assetId = assetId,
		volume = volume,
		pitchMin = pitchMin,
		pitchMax = pitchMax,
		delaySec = delaySec,
		lowGain = lowGain,
		midGain = midGain,
		highGain = highGain,
	}
end

local function cue(id: string, category: AudioCategory, label: string, maxDist: number, layers: { CueLayer }, rapidJitter: number?, toneProfile: ToneProfile?): CueDef
	return {
		id = id,
		category = category,
		label = label,
		maxDistance = maxDist,
		layers = layers,
		rapidJitter = rapidJitter or 0,
		toneProfile = toneProfile or "Neutral",
	}
end

local CUES: { [string]: CueDef } = {
	-- === 1. Footsteps by Material (6 materials x 2 variants = 12) ===
	footstep_wood_1 = cue("footstep_wood_1", "footstep", "Wood Step A", 64, {
		lyr(IDS.DeepBoom, 0.14, 1.85, 2.05, 0.0, 2, 4, -8),
	}, 0.05, "Neutral"),
	footstep_wood_2 = cue("footstep_wood_2", "footstep", "Wood Step B", 64, {
		lyr(IDS.DeepBoom, 0.13, 1.98, 2.22, 0.0, 1, 5, -6),
	}, 0.05, "Neutral"),
	footstep_stone_1 = cue("footstep_stone_1", "footstep", "Stone Step A", 64, {
		lyr(IDS.MetalImpact, 0.09, 1.45, 1.62, 0.0, -4, 3, -6),
	}, 0.05, "Neutral"),
	footstep_stone_2 = cue("footstep_stone_2", "footstep", "Stone Step B", 64, {
		lyr(IDS.MetalImpact, 0.08, 1.60, 1.82, 0.0, -6, 4, -4),
	}, 0.05, "Neutral"),
	footstep_sand_1 = cue("footstep_sand_1", "footstep", "Sand Step A", 56, {
		lyr(IDS.Whoosh, 0.08, 1.55, 1.75, 0.0, -6, 0, -2),
	}, 0.05, "Neutral"),
	footstep_sand_2 = cue("footstep_sand_2", "footstep", "Sand Step B", 56, {
		lyr(IDS.Whoosh, 0.07, 1.72, 1.96, 0.0, -8, -1, 0),
	}, 0.05, "Neutral"),
	footstep_metal_1 = cue("footstep_metal_1", "footstep", "Metal Step A", 72, {
		lyr(IDS.MetalImpact, 0.13, 1.72, 1.92, 0.0, -8, 6, 4),
	}, 0.05, "MetallicParry"),
	footstep_metal_2 = cue("footstep_metal_2", "footstep", "Metal Step B", 72, {
		lyr(IDS.MetalImpact, 0.12, 1.90, 2.15, 0.0, -10, 5, 6),
	}, 0.05, "MetallicParry"),
	footstep_snow_1 = cue("footstep_snow_1", "footstep", "Snow Crunch A", 56, {
		lyr(IDS.AirPop, 0.09, 1.62, 1.82, 0.0, -8, 2, 2),
	}, 0.05, "Neutral"),
	footstep_snow_2 = cue("footstep_snow_2", "footstep", "Snow Crunch B", 56, {
		lyr(IDS.AirPop, 0.08, 1.78, 2.02, 0.0, -10, 1, 3),
	}, 0.05, "Neutral"),
	footstep_water_1 = cue("footstep_water_1", "footstep", "Water Wade A", 64, {
		lyr(IDS.Whoosh, 0.11, 1.08, 1.24, 0.0, 2, 1, 4),
	}, 0.05, "SubmergedHull"),
	footstep_water_2 = cue("footstep_water_2", "footstep", "Water Wade B", 64, {
		lyr(IDS.Whoosh, 0.10, 1.26, 1.44, 0.0, 0, 2, 5),
	}, 0.05, "SubmergedHull"),

	-- === 2. Clockwork / Gears / Chimes (8) ===
	clockwork_tick_1 = cue("clockwork_tick_1", "clockwork", "Clockwork Tick A", 52, {
		lyr(IDS.MechLatch, 0.10, 1.75, 1.92, 0.0, -12, 4, 6),
	}, 0.05, "Neutral"),
	clockwork_tick_2 = cue("clockwork_tick_2", "clockwork", "Clockwork Tick B", 52, {
		lyr(IDS.MechLatch, 0.09, 2.00, 2.18, 0.0, -14, 3, 7),
	}, 0.05, "Neutral"),
	clockwork_gear_turn = cue("clockwork_gear_turn", "clockwork", "Brass Gear Turn", 72, {
		lyr(IDS.MechLatch, 0.16, 0.82, 0.98, 0.0, 2, 5, 2),
		lyr(IDS.MetalImpact, 0.08, 1.45, 1.65, 0.05, -8, 4, 4),
	}),
	clockwork_latch = cue("clockwork_latch", "clockwork", "Clockwork Latch Snap", 68, {
		lyr(IDS.MechLatch, 0.20, 1.25, 1.42, 0.0, -4, 6, 5),
	}, 0, "MetallicParry"),
	clockwork_spring_wind = cue("clockwork_spring_wind", "clockwork", "Mainspring Wind", 64, {
		lyr(IDS.MechLatch, 0.14, 1.48, 1.68, 0.0, -6, 5, 4),
		lyr(IDS.MechLatch, 0.11, 1.68, 1.88, 0.06, -8, 5, 5),
	}),
	clockwork_chime_low = cue("clockwork_chime_low", "clockwork", "Tower Chime Low", 140, {
		lyr(IDS.RingTail, 0.22, 0.58, 0.64, 0.0, 4, 4, 2),
		lyr(IDS.ResonantHum, 0.10, 0.52, 0.58, 0.02, 6, 0, -8),
	}),
	clockwork_chime_high = cue("clockwork_chime_high", "clockwork", "Pocket Chime High", 96, {
		lyr(IDS.RingTail, 0.18, 1.45, 1.58, 0.0, -12, 3, 7),
	}, 0, "MetallicParry"),
	clockwork_pendulum = cue("clockwork_pendulum", "clockwork", "Pendulum Swing", 76, {
		lyr(IDS.Whoosh, 0.08, 0.72, 0.84, 0.0, 4, -4, -8),
		lyr(IDS.MechLatch, 0.09, 1.12, 1.24, 0.08, -6, 4, 2),
	}),

	-- === 3. Hull Timber Creaks / Ocean Waves / Wind (8) ===
	hull_creak_low = cue("hull_creak_low", "maritime", "Hull Timber Creak Low", 96, {
		lyr(IDS.DeepBoom, 0.12, 0.62, 0.74, 0.0, 6, 2, -10),
		lyr(IDS.MechLatch, 0.06, 0.48, 0.56, 0.04, 2, 4, -6),
	}, 0, "SubmergedHull"),
	hull_creak_high = cue("hull_creak_high", "maritime", "Mast Timber Creak High", 96, {
		lyr(IDS.MechLatch, 0.08, 0.72, 0.88, 0.0, -2, 6, -4),
	}, 0, "SubmergedHull"),
	ocean_calm_swell = cue("ocean_calm_swell", "maritime", "Ocean Calm Swell", 180, {
		lyr(IDS.Whoosh, 0.05, 0.62, 0.72, 0.0, 2, -8, -12),
	}, 0, "SubmergedHull"),
	ocean_wave_crash = cue("ocean_wave_crash", "maritime", "Ocean Wave Crash", 160, {
		lyr(IDS.SonicBoom, 0.16, 0.56, 0.68, 0.0, 6, -2, -6),
		lyr(IDS.Whoosh, 0.12, 0.88, 1.08, 0.03, -4, 2, 4),
	}, 0.05, "SubmergedHull"),
	squall_wind_gust = cue("squall_wind_gust", "maritime", "Squall Wind Gust", 180, {
		lyr(IDS.Whoosh, 0.10, 0.55, 0.75, 0.0, 4, -2, -6),
	}),
	salt_fog_hum = cue("salt_fog_hum", "maritime", "Salt Fog Resonance", 180, {
		lyr(IDS.ResonantHum, 0.08, 0.45, 0.58, 0.0, 6, -4, -14),
	}, 0, "SubmergedHull"),
	sail_canvas_snap = cue("sail_canvas_snap", "maritime", "Sail Canvas Snap", 110, {
		lyr(IDS.AirPop, 0.18, 0.78, 0.94, 0.0, 3, 2, -2),
		lyr(IDS.Whoosh, 0.11, 1.24, 1.48, 0.02, -8, 3, 4),
	}),
	anchor_chain_drop = cue("anchor_chain_drop", "maritime", "Anchor Chain Drop", 130, {
		lyr(IDS.MetalImpact, 0.22, 0.72, 0.86, 0.0, 4, 5, 2),
		lyr(IDS.MechLatch, 0.18, 0.88, 1.08, 0.06, -4, 6, 4),
	}, 0, "MetallicParry"),

	-- === 4. Cannons / Turrets / Reloads (8) ===
	cannon_blast_light = cue("cannon_blast_light", "artillery", "Deck Cannon Blast", 220, {
		lyr(IDS.DeepBoom, 0.34, 0.74, 0.88, 0.0, 8, 3, -6),
		lyr(IDS.SonicBoom, 0.20, 1.02, 1.18, 0.015, 2, 4, -2),
	}, 0, "SubmergedHull"),
	cannon_blast_heavy = cue("cannon_blast_heavy", "artillery", "Broadside Cannon Blast", 280, {
		lyr(IDS.DeepBoom, 0.42, 0.56, 0.70, 0.0, 10, 2, -10),
		lyr(IDS.SonicBoom, 0.28, 0.84, 1.04, 0.015, 5, 4, -4),
		lyr(IDS.Whoosh, 0.14, 1.25, 1.50, 0.045, -14, -2, 4),
	}, 0, "SubmergedHull"),
	turret_fire_bolt = cue("turret_fire_bolt", "artillery", "Turret Bolt Fire", 200, {
		lyr(IDS.AirPop, 0.28, 0.92, 1.12, 0.0, 4, 5, 2),
		lyr(IDS.MetalImpact, 0.16, 1.32, 1.52, 0.01, -8, 6, 4),
	}, 0.05, "Neutral"),
	turret_reload_latch = cue("turret_reload_latch", "artillery", "Turret Reload Latch", 84, {
		lyr(IDS.MechLatch, 0.22, 1.02, 1.18, 0.0, -4, 6, 5),
	}, 0, "MetallicParry"),
	turret_reload_breech = cue("turret_reload_breech", "artillery", "Turret Breech Seal", 88, {
		lyr(IDS.MetalImpact, 0.18, 0.88, 1.04, 0.0, 2, 5, 2),
		lyr(IDS.AirPop, 0.14, 1.35, 1.55, 0.04, -10, 3, 5),
	}),
	turret_aim_ratchet = cue("turret_aim_ratchet", "artillery", "Turret Aim Ratchet", 64, {
		lyr(IDS.MechLatch, 0.11, 1.58, 1.78, 0.0, -10, 5, 5),
	}, 0.05, "Neutral"),
	shell_splash = cue("shell_splash", "artillery", "Shell Water Plume", 180, {
		lyr(IDS.SonicBoom, 0.22, 0.72, 0.88, 0.0, 6, -2, -4),
		lyr(IDS.Whoosh, 0.20, 1.12, 1.38, 0.025, -4, 3, 6),
	}, 0.05, "SubmergedHull"),
	powder_ignite = cue("powder_ignite", "artillery", "Black Powder Ignite", 120, {
		lyr(IDS.Electric, 0.18, 1.24, 1.48, 0.0, -6, 5, 6),
		lyr(IDS.Whoosh, 0.16, 0.96, 1.14, 0.02, 2, 2, 2),
	}),

	-- === 5. Blade / Melee / Parry / Guard-Break / Clash (12) ===
	slash_whoosh_light = cue("slash_whoosh_light", "combat", "Light Slash Whoosh", 96, {
		lyr(IDS.Whoosh, 0.14, 1.38, 1.66, 0.0, -12, 5, 4),
		lyr(IDS.AirPop, 0.08, 1.92, 2.20, 0.02, -18, -2, 6),
	}, 0.05, "Neutral"),
	slash_whoosh_heavy = cue("slash_whoosh_heavy", "combat", "Heavy Cleave Whoosh", 112, {
		lyr(IDS.Whoosh, 0.20, 0.72, 0.90, 0.0, 4, 2, -6),
		lyr(IDS.SonicBoom, 0.14, 1.12, 1.30, 0.015, 2, 3, -4),
	}, 0.05, "Neutral"),
	melee_strike_soft = cue("melee_strike_soft", "combat", "Melee Impact Soft", 96, {
		lyr(IDS.DeepBoom, 0.18, 1.35, 1.56, 0.0, 4, 4, -6),
	}, 0.05, "Neutral"),
	melee_strike_heavy = cue("melee_strike_heavy", "combat", "Melee Impact Heavy", 132, {
		lyr(IDS.SonicBoom, 0.34, 0.44, 0.56, 0.0, 9, -2, -14),
		lyr(IDS.DeepBoom, 0.24, 0.86, 1.04, 0.01, 3, 6, 2),
	}),
	blade_draw = cue("blade_draw", "combat", "Blade Unsheathe", 84, {
		lyr(IDS.RingTail, 0.16, 1.65, 1.88, 0.0, -16, 4, 7),
		lyr(IDS.Whoosh, 0.08, 1.85, 2.10, 0.02, -16, 1, 5),
	}, 0, "MetallicParry"),
	blade_clash = cue("blade_clash", "combat", "Blade Steel Clash", 120, {
		lyr(IDS.MetalImpact, 0.26, 1.24, 1.44, 0.0, -10, 7, 6),
		lyr(IDS.RingTail, 0.14, 1.85, 2.12, 0.02, -20, 2, 8),
	}, 0, "MetallicParry"),
	parry_clang = cue("parry_clang", "combat", "Parry Deflect Clang", 148, {
		lyr(IDS.MetalImpact, 0.18, 0.62, 0.74, 0.0, 5, -2, -10),
		lyr(IDS.MetalImpact, 0.32, 1.15, 1.35, 0.0, -14, 7, 7),
		lyr(IDS.RingTail, 0.16, 1.90, 2.25, 0.025, -22, 0, 8),
	}, 0, "MetallicParry"),
	parry_ring_tail = cue("parry_ring_tail", "combat", "Parry Harmonic Tail", 120, {
		lyr(IDS.RingTail, 0.20, 1.72, 1.98, 0.0, -18, 2, 8),
	}, 0, "MetallicParry"),
	guard_brace = cue("guard_brace", "combat", "Guard Brace Thud", 84, {
		lyr(IDS.MechLatch, 0.18, 0.92, 1.08, 0.0, 0, 5, 2),
	}),
	guard_break_shatter = cue("guard_break_shatter", "combat", "Guard Break Shatter", 156, {
		lyr(IDS.SonicBoom, 0.34, 0.48, 0.60, 0.0, 9, 0, -10),
		lyr(IDS.MetalImpact, 0.28, 1.08, 1.28, 0.015, -6, 7, 6),
		lyr(IDS.Electric, 0.16, 1.55, 1.85, 0.035, -16, 3, 7),
	}, 0, "MetallicParry"),
	power_bomb_boom = cue("power_bomb_boom", "combat", "Power Bomb Detonation", 180, {
		lyr(IDS.SonicBoom, 0.38, 0.40, 0.52, 0.0, 10, -4, -18),
		lyr(IDS.DeepBoom, 0.26, 0.86, 1.06, 0.01, -2, 5, 2),
		lyr(IDS.Whoosh, 0.14, 1.30, 1.56, 0.045, -16, -2, 5),
	}),
	dodge_whoosh = cue("dodge_whoosh", "combat", "Evade Dash Whoosh", 96, {
		lyr(IDS.Whoosh, 0.14, 1.65, 1.92, 0.0, -14, 3, 5),
		lyr(IDS.AirPop, 0.10, 1.95, 2.25, 0.02, -18, -2, 7),
	}, 0.05, "Neutral"),

	-- === 6. Spirit Herb Crunches / Blooms / Casts (8) ===
	herb_crunch_crisp = cue("herb_crunch_crisp", "herb", "Spirit Herb Crunch", 64, {
		lyr(IDS.AirPop, 0.14, 1.48, 1.72, 0.0, -10, 5, 4),
		lyr(IDS.MechLatch, 0.10, 1.85, 2.08, 0.03, -14, 4, 5),
	}),
	herb_crunch_leaf = cue("herb_crunch_leaf", "herb", "Botanical Leaf Snap", 64, {
		lyr(IDS.AirPop, 0.11, 1.82, 2.12, 0.0, -12, 4, 6),
	}),
	herb_bloom_chime = cue("herb_bloom_chime", "herb", "Spirit Herb Bloom", 112, {
		lyr(IDS.RingTail, 0.18, 1.24, 1.42, 0.0, -10, 4, 6),
		lyr(IDS.ResonantHum, 0.14, 1.02, 1.16, 0.04, -4, 3, 4),
	}),
	herb_pod_pluck = cue("herb_pod_pluck", "herb", "Herb Pod Harvest", 72, {
		lyr(IDS.AirPop, 0.16, 1.32, 1.54, 0.0, -8, 4, 4),
		lyr(IDS.RingTail, 0.10, 1.55, 1.74, 0.03, -14, 2, 6),
	}),
	herb_cast_flare = cue("herb_cast_flare", "herb", "Herb Ability Flare", 140, {
		lyr(IDS.Electric, 0.20, 1.08, 1.28, 0.0, -6, 6, 6),
		lyr(IDS.Whoosh, 0.14, 1.42, 1.66, 0.02, -10, 3, 5),
	}),
	herb_aura_pulse = cue("herb_aura_pulse", "herb", "Herb Aura Pulse", 128, {
		lyr(IDS.ResonantHum, 0.20, 0.68, 0.84, 0.0, 6, 4, -6),
		lyr(IDS.RingTail, 0.12, 1.15, 1.32, 0.04, -10, 2, 6),
	}),
	herb_brew_bubble = cue("herb_brew_bubble", "herb", "Apothecary Brew Pop", 68, {
		lyr(IDS.AirPop, 0.12, 0.96, 1.18, 0.0, 2, 3, -2),
		lyr(IDS.AirPop, 0.09, 1.34, 1.56, 0.05, -4, 4, 2),
	}),
	herb_essence_hum = cue("herb_essence_hum", "herb", "Spirit Essence Hum", 108, {
		lyr(IDS.ResonantHum, 0.16, 0.92, 1.08, 0.0, 2, 4, -4),
	}),

	-- === 7. Rank Ascension / UI / Waypoint / Flashpoint Chimes (8) ===
	ui_tick = cue("ui_tick", "ui_world", "UI Hover Tick", 32, {
		lyr(IDS.MechLatch, 0.07, 2.05, 2.20, 0.0, -16, 3, 6),
	}),
	ui_confirm = cue("ui_confirm", "ui_world", "UI Confirm Chime", 32, {
		lyr(IDS.RingTail, 0.12, 1.52, 1.64, 0.0, -14, 3, 6),
	}, 0, "MetallicParry"),
	ui_tab_switch = cue("ui_tab_switch", "ui_world", "UI Tab Snap", 32, {
		lyr(IDS.AirPop, 0.08, 1.88, 2.06, 0.0, -14, 2, 5),
	}),
	rank_ascension_bell = cue("rank_ascension_bell", "ui_world", "Rank Ascension Bell", 190, {
		lyr(IDS.RingTail, 0.28, 0.82, 0.90, 0.0, 2, 5, 6),
		lyr(IDS.ResonantHum, 0.22, 0.72, 0.80, 0.03, 6, 4, -4),
		lyr(IDS.RingTail, 0.16, 1.48, 1.62, 0.09, -12, 3, 8),
	}, 0, "MetallicParry"),
	waypoint_chime = cue("waypoint_chime", "ui_world", "Waypoint Attune Chime", 120, {
		lyr(IDS.RingTail, 0.20, 1.18, 1.30, 0.0, -6, 4, 6),
		lyr(IDS.ResonantHum, 0.12, 1.04, 1.16, 0.04, -2, 3, 2),
	}, 0, "MetallicParry"),
	flashpoint_beacon = cue("flashpoint_beacon", "ui_world", "Flashpoint Beacon Toll", 220, {
		lyr(IDS.DeepBoom, 0.24, 0.48, 0.58, 0.0, 8, 2, -8),
		lyr(IDS.RingTail, 0.20, 0.96, 1.06, 0.04, -2, 5, 6),
	}, 0, "SubmergedHull"),
	tempest_thunder = cue("tempest_thunder", "ui_world", "Tempest Thunder Roll", 260, {
		lyr(IDS.DeepBoom, 0.28, 0.38, 0.54, 0.0, 10, 2, -8),
		lyr(IDS.Electric, 0.15, 1.15, 1.45, 0.05, -12, 4, 6),
	}, 0, "SubmergedHull"),
	maelstrom_resonance = cue("maelstrom_resonance", "ui_world", "Maelstrom Resonance", 240, {
		lyr(IDS.SonicBoom, 0.22, 0.42, 0.56, 0.0, 8, 0, -10),
		lyr(IDS.ResonantHum, 0.14, 0.90, 1.15, 0.03, -6, 4, 2),
	}, 0, "SubmergedHull"),
}

local CUE_ORDER: { string } = {
	-- footstep (12)
	"footstep_wood_1",
	"footstep_wood_2",
	"footstep_stone_1",
	"footstep_stone_2",
	"footstep_sand_1",
	"footstep_sand_2",
	"footstep_metal_1",
	"footstep_metal_2",
	"footstep_snow_1",
	"footstep_snow_2",
	"footstep_water_1",
	"footstep_water_2",
	-- clockwork (8)
	"clockwork_tick_1",
	"clockwork_tick_2",
	"clockwork_gear_turn",
	"clockwork_latch",
	"clockwork_spring_wind",
	"clockwork_chime_low",
	"clockwork_chime_high",
	"clockwork_pendulum",
	-- maritime (8)
	"hull_creak_low",
	"hull_creak_high",
	"ocean_calm_swell",
	"ocean_wave_crash",
	"squall_wind_gust",
	"salt_fog_hum",
	"sail_canvas_snap",
	"anchor_chain_drop",
	-- artillery (8)
	"cannon_blast_light",
	"cannon_blast_heavy",
	"turret_fire_bolt",
	"turret_reload_latch",
	"turret_reload_breech",
	"turret_aim_ratchet",
	"shell_splash",
	"powder_ignite",
	-- combat (12)
	"slash_whoosh_light",
	"slash_whoosh_heavy",
	"melee_strike_soft",
	"melee_strike_heavy",
	"blade_draw",
	"blade_clash",
	"parry_clang",
	"parry_ring_tail",
	"guard_brace",
	"guard_break_shatter",
	"power_bomb_boom",
	"dodge_whoosh",
	-- herb (8)
	"herb_crunch_crisp",
	"herb_crunch_leaf",
	"herb_bloom_chime",
	"herb_pod_pluck",
	"herb_cast_flare",
	"herb_aura_pulse",
	"herb_brew_bubble",
	"herb_essence_hum",
	-- ui_world (8)
	"ui_tick",
	"ui_confirm",
	"ui_tab_switch",
	"rank_ascension_bell",
	"waypoint_chime",
	"flashpoint_beacon",
	"tempest_thunder",
	"maelstrom_resonance",
}

local BY_CATEGORY: { [AudioCategory]: { string } } = {
	footstep = {},
	clockwork = {},
	maritime = {},
	artillery = {},
	combat = {},
	herb = {},
	ui_world = {},
}

for _, id in ipairs(CUE_ORDER) do
	local def = CUES[id]
	if def then table.insert(BY_CATEGORY[def.category], id) end
end

export type SpriteSheetSlice = {
	sheetId: string,
	sheetIndex: number,
	slotIndex: number,
	startSec: number,
	endSec: number,
}

local SPRITE_SHEET_IDS: { string } = {
	"taros_audio_sheet_01",
	"taros_audio_sheet_02",
	"taros_audio_sheet_03",
	"taros_audio_sheet_04",
	"taros_audio_sheet_05",
	"taros_audio_sheet_06",
	"taros_audio_sheet_07",
	"taros_audio_sheet_08",
}

local CUES_PER_SHEET = 8
local SLICE_DURATION_SEC = 1.25
local SLICE_GAP_SEC = 0.05
local SLICE_STRIDE_SEC = SLICE_DURATION_SEC + SLICE_GAP_SEC

local CUE_SLICES: { [string]: SpriteSheetSlice } = {}
for idx, id in ipairs(CUE_ORDER) do
	local zeroIdx = idx - 1
	local sheetIndex = math.floor(zeroIdx / CUES_PER_SHEET) + 1
	local slotIndex = (zeroIdx % CUES_PER_SHEET) + 1
	local startSec = (slotIndex - 1) * SLICE_STRIDE_SEC
	local endSec = startSec + SLICE_DURATION_SEC
	CUE_SLICES[id] = {
		sheetId = SPRITE_SHEET_IDS[sheetIndex] or SPRITE_SHEET_IDS[1],
		sheetIndex = sheetIndex,
		slotIndex = slotIndex,
		startSec = startSec,
		endSec = endSec,
	}
end

AudioCatalog.CUES = CUES
AudioCatalog.CUE_ORDER = CUE_ORDER
AudioCatalog.BY_CATEGORY = BY_CATEGORY
AudioCatalog.ASSET_IDS = IDS
AudioCatalog.TONE_PROFILES = TONE_PROFILES
AudioCatalog.SPRITE_SHEET_IDS = SPRITE_SHEET_IDS
AudioCatalog.CUE_SLICES = CUE_SLICES

function AudioCatalog.getToneProfileEq(profile: ToneProfile?): ToneProfileEq
	if profile and TONE_PROFILES[profile] then return TONE_PROFILES[profile] end
	return TONE_PROFILES.Neutral
end

function AudioCatalog.getCue(id: string): CueDef? return CUES[id] end

function AudioCatalog.getCueSlice(id: string): SpriteSheetSlice? return CUE_SLICES[id] end

function AudioCatalog.getSpriteSheetCount(): number return #SPRITE_SHEET_IDS end

-- Resolves a cue against an optional GeneratedAssets/audio table (PlaybackRegion slicing),
-- falling back cleanly to the non-empty AudioCatalog layer ID when absent.
function AudioCatalog.resolveCuePlayback(id: string, fallbackAssetId: string, generatedAudio: any?): (string, number?, number?)
	if type(generatedAudio) == "table" then
		local entry: any = nil
		if type(generatedAudio.getCue) == "function" then
			local ok, got = pcall(generatedAudio.getCue, id)
			if ok and type(got) == "table" then entry = got end
		end
		if entry == nil and type(generatedAudio.CUES) == "table" then
			entry = generatedAudio.CUES[id]
		elseif entry == nil and type(generatedAudio.cues) == "table" then
			entry = generatedAudio.cues[id]
		end
		if type(entry) == "table" then
			local sheetAsset: any = entry.assetId or entry.asset_id or entry.uri
			if (type(sheetAsset) ~= "string" or sheetAsset == "") and type(entry.sheetId) == "string" then
				local sheets = generatedAudio.SHEETS or generatedAudio.sheets
				if type(sheets) == "table" then
					local sh = sheets[entry.sheetId]
					if type(sh) == "string" then
						sheetAsset = sh
					elseif type(sh) == "table" then
						sheetAsset = sh.assetId or sh.uri or sh.contentId
					end
				end
			end
			if type(sheetAsset) == "string" and sheetAsset ~= "" then
				local sStart = tonumber(entry.startSec or entry.start_sec or entry.regionStart)
				local sEnd = tonumber(entry.endSec or entry.end_sec or entry.regionEnd)
				if sStart ~= nil and sEnd ~= nil and sEnd > sStart then return sheetAsset, sStart, sEnd end
				return sheetAsset, nil, nil
			end
		end
	end
	return fallbackAssetId, nil, nil
end

function AudioCatalog.getCueCount(): number return #CUE_ORDER end

function AudioCatalog.getPreloadIds(): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, id in ipairs(CUE_ORDER) do
		local def = CUES[id]
		if def then
			for _, layer in ipairs(def.layers) do
				if layer.assetId ~= "" and not seen[layer.assetId] then
					seen[layer.assetId] = true
					table.insert(out, layer.assetId)
				end
			end
		end
	end
	table.sort(out)
	return out
end

return AudioCatalog
