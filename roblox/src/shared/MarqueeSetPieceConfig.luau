--!strict
-- Marquee Set-Piece Configuration (Leaf Module)
-- Defines all 15 Marquee Powers (9 Spirit Herbs + 6 Pathways) plus the
-- Seer of Fog mist-decoy swap bonus hook (16 entries total).
-- Zero internal requires; matte RGB <= 217 across all primary/accent colors.

export type SetPieceCategory = "Herb" | "Pathway"

export type SetPieceKind =
	"SpatialDome"
	| "TwoWayPortal"
	| "GiantShockwave"
	| "SplineFlight"
	| "FractureTidal"
	| "GravityMeteor"
	| "WheelBarrage"
	| "AfterimagePounce"
	| "HealGlideRebirth"
	| "TemporalRewind"
	| "CorridorStarCage"
	| "StealthDomain"
	| "LawPillarsBeam"
	| "CycloneChainLightning"
	| "SunPillarLance"
	| "MistDecoySwap"

export type SetPieceSpec = {
	id: string,
	displayName: string,
	kind: SetPieceKind,
	category: SetPieceCategory,
	key: string,
	durationSec: number,
	radius: number,
	cooldownSec: number,
	energyCost: number,
	damageMult: number,
	color: Color3,
	accentColor: Color3,
	cueId: string,
	impactCueId: string,
	mechanicalSummary: string,
	isBonusHook: boolean,
	params: { [string]: number },
}

local MarqueeSetPieceConfig = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(math.min(217, r), math.min(217, g), math.min(217, b))
end

local SET_PIECES: { [string]: SetPieceSpec } = {
	-- =========================================================================
	-- 9 SPIRIT HERBS
	-- =========================================================================
	surge_field = {
		id = "surge_field",
		displayName = "Surge Field",
		kind = "SpatialDome",
		category = "Herb",
		key = "Z",
		durationSec = 12.0,
		radius = 42,
		cooldownSec = 14.0,
		energyCost = 28,
		damageMult = 1.15,
		color = rgb(72, 194, 210),
		accentColor = rgb(164, 212, 217),
		cueId = "herb_aura_pulse",
		impactCueId = "slash_whoosh_heavy",
		mechanicalSummary = "Persistent spatial operating dome with target swap and arc slice.",
		isBonusHook = false,
		params = {
			domeRadius = 42,
			arcLength = 34,
			swapCooldownSec = 1.5,
		},
	},
	gate = {
		id = "gate",
		displayName = "Gate",
		kind = "TwoWayPortal",
		category = "Herb",
		key = "C",
		durationSec = 14.0,
		radius = 8,
		cooldownSec = 16.0,
		energyCost = 26,
		damageMult = 0.0,
		color = rgb(68, 178, 212),
		accentColor = rgb(186, 206, 217),
		cueId = "waypoint_chime",
		impactCueId = "dodge_whoosh",
		mechanicalSummary = "Walk-through 2-way spatial portals (PortalA <-> PortalB) with TTL and per-traverser cooldown.",
		isBonusHook = false,
		params = {
			portalTtlSec = 14.0,
			portalCooldownSec = 1.25,
			maxLinkDist = 140,
			portalRadius = 6.5,
		},
	},
	golden_giant = {
		id = "golden_giant",
		displayName = "Golden Giant",
		kind = "GiantShockwave",
		category = "Herb",
		key = "V",
		durationSec = 8.0,
		radius = 30,
		cooldownSec = 18.0,
		energyCost = 34,
		damageMult = 1.55,
		color = rgb(208, 176, 62),
		accentColor = rgb(217, 204, 146),
		cueId = "rank_ascension_bell",
		impactCueId = "power_bomb_boom",
		mechanicalSummary = "Colossal golden shockwave form with ScaleMult and radial ground slam impulse.",
		isBonusHook = false,
		params = {
			scaleMult = 2.4,
			impulseForce = 68,
			shockRings = 3,
		},
	},
	blue_dragon = {
		id = "blue_dragon",
		displayName = "Blue Dragon",
		kind = "SplineFlight",
		category = "Herb",
		key = "V",
		durationSec = 4.5,
		radius = 18,
		cooldownSec = 18.0,
		energyCost = 38,
		damageMult = 1.65,
		color = rgb(44, 168, 208),
		accentColor = rgb(172, 204, 217),
		cueId = "tempest_thunder",
		impactCueId = "cannon_blast_heavy",
		mechanicalSummary = "Articulated Catmull-Rom spline flight and sweeping breath strafe.",
		isBonusHook = false,
		params = {
			splineSegments = 12,
			strafeLength = 72,
			arcHeight = 22,
			breathWidth = 10,
		},
	},
	quake = {
		id = "quake",
		displayName = "Quake",
		kind = "FractureTidal",
		category = "Herb",
		key = "X",
		durationSec = 4.0,
		radius = 36,
		cooldownSec = 15.0,
		energyCost = 32,
		damageMult = 1.48,
		color = rgb(192, 202, 212),
		accentColor = rgb(118, 152, 178),
		cueId = "guard_break_shatter",
		impactCueId = "ocean_wave_crash",
		mechanicalSummary = "Air-crack fracture planes followed by a sweeping tidal wave line.",
		isBonusHook = false,
		params = {
			fracturePlanes = 5,
			waveLength = 64,
			waveWidth = 28,
			waveSpeed = 38,
		},
	},
	gravity = {
		id = "gravity",
		displayName = "Gravity",
		kind = "GravityMeteor",
		category = "Herb",
		key = "C",
		durationSec = 5.5,
		radius = 32,
		cooldownSec = 17.0,
		energyCost = 36,
		damageMult = 1.58,
		color = rgb(132, 68, 198),
		accentColor = rgb(186, 150, 212),
		cueId = "maelstrom_resonance",
		impactCueId = "power_bomb_boom",
		mechanicalSummary = "Orbital meteor descent paired with a persistent radial pull gravity well.",
		isBonusHook = false,
		params = {
			dropHeight = 88,
			descentSec = 0.85,
			pullStrength = 44,
			wellRadius = 32,
		},
	},
	dough = {
		id = "dough",
		displayName = "Dough",
		kind = "WheelBarrage",
		category = "Herb",
		key = "X",
		durationSec = 3.2,
		radius = 22,
		cooldownSec = 13.0,
		energyCost = 28,
		damageMult = 1.38,
		color = rgb(208, 198, 184),
		accentColor = rgb(164, 152, 138),
		cueId = "slash_whoosh_heavy",
		impactCueId = "melee_strike_heavy",
		mechanicalSummary = "Spinning rolling wheel dash terminating in a radial barrage ring burst.",
		isBonusHook = false,
		params = {
			dashDistance = 42,
			wheelSamples = 8,
			barrageCount = 12,
		},
	},
	leopard = {
		id = "leopard",
		displayName = "Leopard",
		kind = "AfterimagePounce",
		category = "Herb",
		key = "Z",
		durationSec = 1.8,
		radius = 16,
		cooldownSec = 12.0,
		energyCost = 26,
		damageMult = 1.42,
		color = rgb(208, 168, 62),
		accentColor = rgb(118, 92, 48),
		cueId = "dodge_whoosh",
		impactCueId = "melee_strike_heavy",
		mechanicalSummary = "Three-dash rapid afterimage pounce chain with lock-on trail.",
		isBonusHook = false,
		params = {
			pounceCount = 3,
			dashStepDist = 20,
			afterimageTtlSec = 0.65,
		},
	},
	phoenix = {
		id = "phoenix",
		displayName = "Phoenix",
		kind = "HealGlideRebirth",
		category = "Herb",
		key = "F",
		durationSec = 10.0,
		radius = 24,
		cooldownSec = 20.0,
		energyCost = 34,
		damageMult = 1.12,
		color = rgb(52, 188, 210),
		accentColor = rgb(212, 168, 86),
		cueId = "herb_bloom_chime",
		impactCueId = "herb_essence_hum",
		mechanicalSummary = "Heal-glide wing arc restoring vitality and arming a rebirth ash-shield trigger.",
		isBonusHook = false,
		params = {
			glideDist = 36,
			healPct = 0.22,
			ashShieldPct = 0.30,
			shieldTtlSec = 10.0,
		},
	},

	-- =========================================================================
	-- 6 PATHWAYS
	-- =========================================================================
	chronos_weaver = {
		id = "chronos_weaver",
		displayName = "Chronos Weaver",
		kind = "TemporalRewind",
		category = "Pathway",
		key = "C",
		durationSec = 3.0,
		radius = 14,
		cooldownSec = 20.0,
		energyCost = 35,
		damageMult = 0.0,
		color = rgb(198, 174, 108),
		accentColor = rgb(120, 172, 198),
		cueId = "clockwork_chime_low",
		impactCueId = "clockwork_spring_wind",
		mechanicalSummary = "3.0s temporal anchor rewind restoring captured position, HP, and Energy snapshot.",
		isBonusHook = false,
		params = {
			rewindSec = 3.0,
			maxWindowSec = 3.4,
			minSampleAgeSec = 0.12,
		},
	},
	rift_walker = {
		id = "rift_walker",
		displayName = "Rift Walker",
		kind = "CorridorStarCage",
		category = "Pathway",
		key = "C",
		durationSec = 5.0,
		radius = 22,
		cooldownSec = 16.0,
		energyCost = 32,
		damageMult = 1.24,
		color = rgb(104, 128, 206),
		accentColor = rgb(190, 204, 217),
		cueId = "waypoint_chime",
		impactCueId = "clockwork_latch",
		mechanicalSummary = "Corridor blink-tunnel coupled with a star-cage containment ring.",
		isBonusHook = false,
		params = {
			corridorLength = 46,
			corridorSteps = 5,
			cageRadius = 18,
			cagePosts = 8,
		},
	},
	shadow_sovereign = {
		id = "shadow_sovereign",
		displayName = "Shadow Sovereign",
		kind = "StealthDomain",
		category = "Pathway",
		key = "V",
		durationSec = 6.5,
		radius = 28,
		cooldownSec = 17.0,
		energyCost = 34,
		damageMult = 1.32,
		color = rgb(62, 58, 78),
		accentColor = rgb(146, 128, 188),
		cueId = "salt_fog_hum",
		impactCueId = "blade_clash",
		mechanicalSummary = "Spawns stealth decoy clones inside a persistent umbral domain zone.",
		isBonusHook = false,
		params = {
			cloneCount = 2,
			domainRadius = 28,
			stealthAlpha = 0.65,
		},
	},
	star_magistrate = {
		id = "star_magistrate",
		displayName = "Star Magistrate",
		kind = "LawPillarsBeam",
		category = "Pathway",
		key = "V",
		durationSec = 5.2,
		radius = 30,
		cooldownSec = 18.0,
		energyCost = 36,
		damageMult = 1.46,
		color = rgb(148, 162, 208),
		accentColor = rgb(212, 198, 140),
		cueId = "flashpoint_beacon",
		impactCueId = "guard_break_shatter",
		mechanicalSummary = "Orbiting gravity pillars paired with a sweeping celestial law beam.",
		isBonusHook = false,
		params = {
			pillarCount = 4,
			orbitRadius = 18,
			orbitSpeedRad = 1.9,
			beamLength = 52,
		},
	},
	tempest_sovereign = {
		id = "tempest_sovereign",
		displayName = "Tempest Sovereign",
		kind = "CycloneChainLightning",
		category = "Pathway",
		key = "X",
		durationSec = 6.0,
		radius = 26,
		cooldownSec = 16.0,
		energyCost = 34,
		damageMult = 1.40,
		color = rgb(68, 146, 198),
		accentColor = rgb(186, 208, 217),
		cueId = "squall_wind_gust",
		impactCueId = "tempest_thunder",
		mechanicalSummary = "Traveling cyclone eye discharging bounded chain lightning hops.",
		isBonusHook = false,
		params = {
			cycloneSpeed = 14,
			hopCount = 4,
			hopRange = 28,
			ringCount = 5,
		},
	},
	solar_herald = {
		id = "solar_herald",
		displayName = "Solar Herald",
		kind = "SunPillarLance",
		category = "Pathway",
		key = "V",
		durationSec = 5.5,
		radius = 26,
		cooldownSec = 17.0,
		energyCost = 35,
		damageMult = 1.44,
		color = rgb(214, 178, 76),
		accentColor = rgb(217, 210, 168),
		cueId = "rank_ascension_bell",
		impactCueId = "herb_cast_flare",
		mechanicalSummary = "Sun-pillar sanctuary dome firing a piercing dawn lance.",
		isBonusHook = false,
		params = {
			domeRadius = 22,
			lanceLength = 68,
			lanceWidth = 5.5,
		},
	},

	-- =========================================================================
	-- BONUS HOOK (SEER OF FOG)
	-- =========================================================================
	seer_of_fog = {
		id = "seer_of_fog",
		displayName = "Seer of Fog",
		kind = "MistDecoySwap",
		category = "Pathway",
		key = "Q",
		durationSec = 3.5,
		radius = 16,
		cooldownSec = 11.0,
		energyCost = 20,
		damageMult = 0.0,
		color = rgb(166, 174, 186),
		accentColor = rgb(206, 212, 217),
		cueId = "salt_fog_hum",
		impactCueId = "dodge_whoosh",
		mechanicalSummary = "Mist-decoy clone swap that leaves a matte veil silhouette at the previous position.",
		isBonusHook = true,
		params = {
			swapDistance = 24,
			decoyTtlSec = 3.5,
		},
	},
}

local HERB_IDS: { string } = {
	"surge_field",
	"gate",
	"golden_giant",
	"blue_dragon",
	"quake",
	"gravity",
	"dough",
	"leopard",
	"phoenix",
}

local PATHWAY_IDS: { string } = {
	"chronos_weaver",
	"rift_walker",
	"shadow_sovereign",
	"star_magistrate",
	"tempest_sovereign",
	"solar_herald",
}

local MARQUEE_IDS: { string } = {
	"surge_field",
	"gate",
	"golden_giant",
	"blue_dragon",
	"quake",
	"gravity",
	"dough",
	"leopard",
	"phoenix",
	"chronos_weaver",
	"rift_walker",
	"shadow_sovereign",
	"star_magistrate",
	"tempest_sovereign",
	"solar_herald",
}

local BONUS_HOOK_IDS: { string } = {
	"seer_of_fog",
}

local ALL_IDS: { string } = {}
for _, id in ipairs(MARQUEE_IDS) do
	table.insert(ALL_IDS, id)
end
for _, id in ipairs(BONUS_HOOK_IDS) do
	table.insert(ALL_IDS, id)
end

local MARQUEE_LOOKUP: { [string]: boolean } = {}
for _, id in ipairs(MARQUEE_IDS) do
	MARQUEE_LOOKUP[id] = true
end

MarqueeSetPieceConfig.SET_PIECES = SET_PIECES
MarqueeSetPieceConfig.HERB_IDS = HERB_IDS
MarqueeSetPieceConfig.PATHWAY_IDS = PATHWAY_IDS
MarqueeSetPieceConfig.MARQUEE_IDS = MARQUEE_IDS
MarqueeSetPieceConfig.BONUS_HOOK_IDS = BONUS_HOOK_IDS
MarqueeSetPieceConfig.ALL_IDS = ALL_IDS

function MarqueeSetPieceConfig.getSetPiece(id: string): SetPieceSpec?
	if type(id) ~= "string" then
		return nil
	end
	return SET_PIECES[id]
end

function MarqueeSetPieceConfig.isMarqueePower(id: string): boolean
	if type(id) ~= "string" then
		return false
	end
	return MARQUEE_LOOKUP[id] == true
end

function MarqueeSetPieceConfig.hasSetPiece(id: string): boolean
	if type(id) ~= "string" then
		return false
	end
	return SET_PIECES[id] ~= nil
end

return MarqueeSetPieceConfig
