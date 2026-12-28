--!strict
-- Master Island Coordinate Atlas for First Sea (27), Second Sea (19), and Third Sea (17) = 63 islands.
-- Leaf module: zero internal requires.
-- Every island uses plain-English canonical names and maintains >= MIN_SAILING_CLEARANCE edge-to-edge.

export type IslandSilhouette =
	"sanctuary"
	| "harbor"
	| "lighthouse"
	| "foundry"
	| "marsh"
	| "atoll"
	| "galley"
	| "dunes"
	| "fortress"
	| "woods"
	| "stage"
	| "turtle"
	| "cathedral"
	| "crater"
	| "glacier"
	| "reef"
	| "waterfall"
	| "prison"
	| "pagoda"
	| "trench"
	| "throne"
	| "market"
	| "graveyard"
	| "saltflats"
	| "ribs"
	| "iceribbon"
	| "clocktower"
	| "citadel"
	| "colosseum"
	| "fjord"
	| "library"
	| "airship"
	| "shipwreck"
	| "eclipse"

export type AtlasIslandEntry = {
	id: string,
	name: string,
	seaId: number,
	index: number,
	center: Vector3,
	radius: number,
	minLevel: number,
	maxLevel: number,
	silhouette: IslandSilhouette,
	isStarter: boolean,
	isHub: boolean,
	isPhenomenon: boolean,
	roleHint: string,
}

local IslandCoordinateAtlas = {}

IslandCoordinateAtlas.SEA_LEVEL_Y = 0
IslandCoordinateAtlas.PIER_DECK_Y = 6.5
IslandCoordinateAtlas.SEABED_SKIRT_DEPTH = 85
IslandCoordinateAtlas.MIN_SAILING_CLEARANCE = 1500

local ALL_ISLANDS: { AtlasIslandEntry } = {
	-- =====================================================================
	-- FIRST SEA (27 Entries: #0 Hub + #1..#20 Permanent + #21..#26 Timed Events)
	-- =====================================================================
	{
		id = "tarot_sanctuary", name = "Tarot Sanctuary", seaId = 1, index = 0,
		center = Vector3.new(0, 0, 0), radius = 135, minLevel = 0, maxLevel = 0,
		silhouette = "sanctuary", isStarter = false, isHub = true, isPhenomenon = false,
		roleHint = "Peaceful Center Hub · Herb Exchange · Titles · Sea Map Board",
	},
	{
		id = "north_docks", name = "North Docks", seaId = 1, index = 1,
		center = Vector3.new(-7500, 0, 4000), radius = 115, minLevel = 1, maxLevel = 25,
		silhouette = "harbor", isStarter = true, isHub = false, isPhenomenon = false,
		roleHint = "Starter Port · Captain Cole · Harbor Grapple · Sea Map Board",
	},
	{
		id = "seagull_lighthouse", name = "Seagull Lighthouse", seaId = 1, index = 2,
		center = Vector3.new(-3500, 0, 6400), radius = 118, minLevel = 25, maxLevel = 55,
		silhouette = "lighthouse", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Path Sanctum · Madam Clara · Alchemist Reid · Air Step",
	},
	{
		id = "iron_foundry", name = "Iron Foundry", seaId = 1, index = 3,
		center = Vector3.new(3850, 0, 6050), radius = 118, minLevel = 55, maxLevel = 95,
		silhouette = "foundry", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Blacksmith Forge · Weapon Tempering · Flash Step",
	},
	{
		id = "whisper_marsh", name = "Whisper Marsh", seaId = 1, index = 4,
		center = Vector3.new(7300, 0, 2100), radius = 122, minLevel = 95, maxLevel = 145,
		silhouette = "marsh", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Combat Style Alcove · Bound Relic Lore",
	},
	{
		id = "compass_atoll", name = "Compass Atoll", seaId = 1, index = 5,
		center = Vector3.new(5600, 0, -5200), radius = 126, minLevel = 145, maxLevel = 205,
		silhouette = "atoll", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Foresight Master · Sea Caves · Scholar Archives",
	},
	{
		id = "wrecked_galley", name = "Wrecked Galley", seaId = 1, index = 6,
		center = Vector3.new(-3400, 0, -6700), radius = 115, minLevel = 205, maxLevel = 275,
		silhouette = "galley", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Safe Harbor · Chef Brann · Cook Miller · Titles",
	},
	{
		id = "white_sand_dunes", name = "White Sand Dunes", seaId = 1, index = 7,
		center = Vector3.new(-11900, 0, -3100), radius = 132, minLevel = 275, maxLevel = 355,
		silhouette = "dunes", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Desert Caverns · Hidden Blade Trader",
	},
	{
		id = "stonewall_fort", name = "Stonewall Fort", seaId = 1, index = 8,
		center = Vector3.new(-11200, 0, 7500), radius = 128, minLevel = 355, maxLevel = 440,
		silhouette = "fortress", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "High-Gravity Garrison · Twin-Blade Armory",
	},
	{
		id = "hanging_woods", name = "Hanging Woods", seaId = 1, index = 9,
		center = Vector3.new(-1800, 0, 12800), radius = 124, minLevel = 440, maxLevel = 530,
		silhouette = "woods", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Skyward Canopy · Style Trainer · Relic Plaque",
	},
	{
		id = "puppet_stage_isle", name = "Puppet Stage Isle", seaId = 1, index = 10,
		center = Vector3.new(9500, 0, 9700), radius = 130, minLevel = 530, maxLevel = 625,
		silhouette = "stage", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Masked Playhouse · Hidden Blade Curtain",
	},
	{
		id = "stone_turtle_isle", name = "Stone Turtle Isle", seaId = 1, index = 11,
		center = Vector3.new(13900, 0, 1300), radius = 134, minLevel = 625, maxLevel = 725,
		silhouette = "turtle", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Moving Shrine · Carapace Caves · Heavy Polearms",
	},
	{
		id = "storm_cathedral", name = "Storm Cathedral", seaId = 1, index = 12,
		center = Vector3.new(11900, 0, -9000), radius = 132, minLevel = 725, maxLevel = 830,
		silhouette = "cathedral", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Thunder Nave · Tempest Prelate Arena",
	},
	{
		id = "ash_crater_isle", name = "Ash Crater Isle", seaId = 1, index = 13,
		center = Vector3.new(2000, 0, -14100), radius = 136, minLevel = 830, maxLevel = 940,
		silhouette = "crater", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Basalt Caves · Heavy Forge Blade · War Marshal",
	},
	{
		id = "crystal_glacier", name = "Crystal Glacier", seaId = 1, index = 14,
		center = Vector3.new(-9250, 0, -11900), radius = 132, minLevel = 940, maxLevel = 1055,
		silhouette = "glacier", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Frost Caves · Glacial Vault · Ice Blade",
	},
	{
		id = "red_moon_reef", name = "Red Moon Reef", seaId = 1, index = 15,
		center = Vector3.new(-20200, 0, -5700), radius = 136, minLevel = 1055, maxLevel = 1175,
		silhouette = "reef", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Coral Caves · Crimson Lagoon · Duelist Rapier",
	},
	{
		id = "skyfall_trench", name = "Skyfall Trench", seaId = 1, index = 16,
		center = Vector3.new(-16300, 0, 13600), radius = 130, minLevel = 1175, maxLevel = 1300,
		silhouette = "waterfall", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Vertical Waterfall Lock · Dual Upper/Lower Docks",
	},
	{
		id = "iron_lock_prison", name = "Iron Lock Prison", seaId = 1, index = 17,
		center = Vector3.new(5700, 0, 20200), radius = 136, minLevel = 1300, maxLevel = 1430,
		silhouette = "prison", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "High-Gravity Citadel · Warden Armory",
	},
	{
		id = "sky_pagodas", name = "Sky Pagodas", seaId = 1, index = 18,
		center = Vector3.new(21100, 0, 7000), radius = 142, minLevel = 1430, maxLevel = 1565,
		silhouette = "pagoda", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Blossom Ridges · Waterfall Curtain · Tri-Blade",
	},
	{
		id = "glow_trench_isle", name = "Glow Trench Isle", seaId = 1, index = 19,
		center = Vector3.new(18000, 0, -15000), radius = 140, minLevel = 1565, maxLevel = 1705,
		silhouette = "trench", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Deep Fungal Caverns · Secret Martial Master",
	},
	{
		id = "starlight_throne", name = "Starlight Throne", seaId = 1, index = 20,
		center = Vector3.new(0, 0, -23800), radius = 155, minLevel = 1705, maxLevel = 1850,
		silhouette = "throne", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "First Sea Apex · Second Sea Passage Gate",
	},
	-- Dedicated Reserved Ocean Sectors for First Sea Timed Events (#21..#26)
	{
		id = "floating_market", name = "Floating Market", seaId = 1, index = 21,
		center = Vector3.new(0, 0, 30000), radius = 110, minLevel = 100, maxLevel = 1850,
		silhouette = "market", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event (Days 0/5/10/15) · Safe Auctions",
	},
	{
		id = "sunken_graveyard", name = "Sunken Graveyard", seaId = 1, index = 22,
		center = Vector3.new(-35000, 0, -35000), radius = 135, minLevel = 300, maxLevel = 1850,
		silhouette = "graveyard", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event (Day 2 · NW Rim) · Path Reset",
	},
	{
		id = "boiling_salt_flats", name = "Boiling Salt Flats", seaId = 1, index = 23,
		center = Vector3.new(0, 0, 44000), radius = 140, minLevel = 450, maxLevel = 1850,
		silhouette = "saltflats", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event (Day 7 · South Rim) · Steam Vents",
	},
	{
		id = "sunken_sea_ribs", name = "Sunken Sea Ribs", seaId = 1, index = 24,
		center = Vector3.new(35500, 0, 35500), radius = 145, minLevel = 700, maxLevel = 1850,
		silhouette = "ribs", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event (Day 12 · SE Rim) · Herb Reset",
	},
	{
		id = "northern_ice_ribbon", name = "Northern Ice Ribbon", seaId = 1, index = 25,
		center = Vector3.new(33000, 0, -33000), radius = 135, minLevel = 900, maxLevel = 1850,
		silhouette = "iceribbon", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event (Day 17 · NE Rim) · Sky Highway",
	},
	{
		id = "grand_clock_isle", name = "Grand Clock Isle", seaId = 1, index = 26,
		center = Vector3.new(-36500, 0, 36500), radius = 150, minLevel = 1100, maxLevel = 1850,
		silhouette = "clocktower", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Apex Timed Event (Days 4/9/14/19 · SW Rim)",
	},

	-- =====================================================================
	-- SECOND SEA (19 Entries: Sea2_00 Hub + Sea2_01..14 + Sea2_P1..P4 Events)
	-- =====================================================================
	{
		id = "Sea2_00", name = "Grand Port Hub", seaId = 2, index = 0,
		center = Vector3.new(0, 0, 0), radius = 150, minLevel = 1850, maxLevel = 1850,
		silhouette = "sanctuary", isStarter = false, isHub = true, isPhenomenon = false,
		roleHint = "Second Sea Hub · Trade Square · Sea Map Board",
	},
	{
		id = "Sea2_01", name = "Grand Port", seaId = 2, index = 1,
		center = Vector3.new(-7200, 0, 3800), radius = 135, minLevel = 1850, maxLevel = 1945,
		silhouette = "harbor", isStarter = true, isHub = false, isPhenomenon = false,
		roleHint = "Second Sea Starter · King Victor · Sea Map Board",
	},
	{
		id = "Sea2_02", name = "Copper Docks", seaId = 2, index = 2,
		center = Vector3.new(-2800, 0, 7200), radius = 130, minLevel = 1945, maxLevel = 2040,
		silhouette = "foundry", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Industrial Canal · Riveted Drydocks",
	},
	{
		id = "Sea2_03", name = "Mist Canal Isle", seaId = 2, index = 3,
		center = Vector3.new(4200, 0, 6800), radius = 130, minLevel = 2040, maxLevel = 2135,
		silhouette = "lighthouse", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Lantern Locks · Fogbound Bridges",
	},
	{
		id = "Sea2_04", name = "Red Reed Quay", seaId = 2, index = 4,
		center = Vector3.new(8200, 0, 1800), radius = 132, minLevel = 2135, maxLevel = 2235,
		silhouette = "marsh", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Estuary Wetlands · Smuggler Wharves",
	},
	{
		id = "Sea2_05", name = "Lantern Reef", seaId = 2, index = 5,
		center = Vector3.new(6400, 0, -5600), radius = 132, minLevel = 2235, maxLevel = 2335,
		silhouette = "atoll", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Coral Ring · Night Signal Towers",
	},
	{
		id = "Sea2_06", name = "Iron Sea Rig", seaId = 2, index = 6,
		center = Vector3.new(-3200, 0, -7800), radius = 136, minLevel = 2335, maxLevel = 2435,
		silhouette = "fortress", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Offshore Steel Platform · Storm Salvage",
	},
	{
		id = "Sea2_07", name = "Glass Sky Citadel", seaId = 2, index = 7,
		center = Vector3.new(-13200, 0, -3400), radius = 140, minLevel = 2435, maxLevel = 2540,
		silhouette = "citadel", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Elevated Spires · Clockwork Guards",
	},
	{
		id = "Sea2_08", name = "Mirage Colosseum", seaId = 2, index = 8,
		center = Vector3.new(-12400, 0, 8800), radius = 138, minLevel = 2540, maxLevel = 2645,
		silhouette = "colosseum", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Sun-Baked Arena · Duelist Trials",
	},
	{
		id = "Sea2_09", name = "Black Ice Fjord", seaId = 2, index = 9,
		center = Vector3.new(-1600, 0, 14800), radius = 136, minLevel = 2645, maxLevel = 2750,
		silhouette = "fjord", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Frozen Sea Cliffs · Icebreaker Pier",
	},
	{
		id = "Sea2_10", name = "Floating Library", seaId = 2, index = 10,
		center = Vector3.new(10800, 0, 11400), radius = 138, minLevel = 2750, maxLevel = 2860,
		silhouette = "library", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Archive Towers · Tuned Ink Vaults",
	},
	{
		id = "Sea2_11", name = "Ash War Trench", seaId = 2, index = 11,
		center = Vector3.new(15800, 0, 1600), radius = 140, minLevel = 2860, maxLevel = 2970,
		silhouette = "crater", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Iron Bunkers · Siege Ridge",
	},
	{
		id = "Sea2_12", name = "Cloud Mirror Atoll", seaId = 2, index = 12,
		center = Vector3.new(13600, 0, -11200), radius = 136, minLevel = 2970, maxLevel = 3085,
		silhouette = "pagoda", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "High Mist Terrace · Silk Piers",
	},
	{
		id = "Sea2_13", name = "Thorn Vault Isle", seaId = 2, index = 13,
		center = Vector3.new(2200, 0, -16800), radius = 140, minLevel = 3085, maxLevel = 3170,
		silhouette = "woods", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Iron-Briar Cloister · Relic Chamber",
	},
	{
		id = "Sea2_14", name = "Sunken Crown Court", seaId = 2, index = 14,
		center = Vector3.new(-10800, 0, -14800), radius = 152, minLevel = 3170, maxLevel = 3250,
		silhouette = "throne", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Second Sea Apex · Third Sea Passage Gate",
	},
	-- Dedicated Reserved Ocean Sectors for Second Sea Timed Events (Sea2_P1..P4)
	{
		id = "Sea2_P1", name = "Grand Sky Airship", seaId = 2, index = 21,
		center = Vector3.new(0, 0, 32000), radius = 125, minLevel = 1850, maxLevel = 3250,
		silhouette = "airship", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Merchant Zeppelin",
	},
	{
		id = "Sea2_P2", name = "Sunken Warship", seaId = 2, index = 22,
		center = Vector3.new(-32000, 0, -32000), radius = 140, minLevel = 2100, maxLevel = 3250,
		silhouette = "shipwreck", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Flooded Hull Salvage",
	},
	{
		id = "Sea2_P3", name = "Star Crater Flats", seaId = 2, index = 23,
		center = Vector3.new(32000, 0, 32000), radius = 142, minLevel = 2400, maxLevel = 3250,
		silhouette = "saltflats", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Glass Basin Vents",
	},
	{
		id = "Sea2_P4", name = "Brass Gear Tower", seaId = 2, index = 24,
		center = Vector3.new(-33000, 0, 33000), radius = 148, minLevel = 2800, maxLevel = 3250,
		silhouette = "clocktower", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Apex Timed Event · Pendulum Vault",
	},

	-- =====================================================================
	-- THIRD SEA (17 Entries: Sea3_00 Hub + Sea3_01..12 + Sea3_P1..P4 Events)
	-- =====================================================================
	{
		id = "Sea3_00", name = "Star Harbor Hub", seaId = 3, index = 0,
		center = Vector3.new(0, 0, 0), radius = 155, minLevel = 3250, maxLevel = 3250,
		silhouette = "sanctuary", isStarter = false, isHub = true, isPhenomenon = false,
		roleHint = "Third Sea Hub · Julian · Nolan · Owen · Sea Map Board",
	},
	{
		id = "Sea3_01", name = "Star Harbor", seaId = 3, index = 1,
		center = Vector3.new(-7800, 0, 4200), radius = 142, minLevel = 3250, maxLevel = 3365,
		silhouette = "harbor", isStarter = true, isHub = false, isPhenomenon = false,
		roleHint = "Third Sea Starter · General Colin · Sea Map Board",
	},
	{
		id = "Sea3_02", name = "Scale Forge Isle", seaId = 3, index = 2,
		center = Vector3.new(-2400, 0, 8200), radius = 138, minLevel = 3365, maxLevel = 3480,
		silhouette = "foundry", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Obsidian Crucible · High-Rank Forges",
	},
	{
		id = "Sea3_03", name = "Thunder Ring Isle", seaId = 3, index = 3,
		center = Vector3.new(5400, 0, 7200), radius = 140, minLevel = 3480, maxLevel = 3595,
		silhouette = "cathedral", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Supercell Basin · Storm Pylons",
	},
	{
		id = "Sea3_04", name = "Pale River Delta", seaId = 3, index = 4,
		center = Vector3.new(9200, 0, 1200), radius = 140, minLevel = 3595, maxLevel = 3710,
		silhouette = "marsh", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Ferryman Jetty · Misty Shoals",
	},
	{
		id = "Sea3_05", name = "Silver Ring Atoll", seaId = 3, index = 5,
		center = Vector3.new(6800, 0, -6800), radius = 142, minLevel = 3710, maxLevel = 3825,
		silhouette = "atoll", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Mercury Lagoon · Cycle Sanctum",
	},
	{
		id = "Sea3_06", name = "Black Trench Isle", seaId = 3, index = 6,
		center = Vector3.new(-3600, 0, -9000), radius = 144, minLevel = 3825, maxLevel = 3940,
		silhouette = "trench", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Deep Obsidian Rim · Warden Keep",
	},
	{
		id = "Sea3_07", name = "Red Moon Cathedral", seaId = 3, index = 7,
		center = Vector3.new(-14400, 0, -4000), radius = 146, minLevel = 3940, maxLevel = 4060,
		silhouette = "reef", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Scarlet Belfry · Chalice Hall",
	},
	{
		id = "Sea3_08", name = "Sky Ring Forge", seaId = 3, index = 8,
		center = Vector3.new(-13600, 0, 10200), radius = 146, minLevel = 4060, maxLevel = 4180,
		silhouette = "citadel", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Brass Turbine Citadel · Rail Docks",
	},
	{
		id = "Sea3_09", name = "Night Veil Cloister", seaId = 3, index = 9,
		center = Vector3.new(-800, 0, 16600), radius = 144, minLevel = 4180, maxLevel = 4300,
		silhouette = "stage", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Starless Courtyard · Quiet Keep",
	},
	{
		id = "Sea3_10", name = "Red Sky Caldera", seaId = 3, index = 10,
		center = Vector3.new(12400, 0, 12800), radius = 148, minLevel = 4300, maxLevel = 4420,
		silhouette = "crater", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Iron Banner Ridge · Siege Crater",
	},
	{
		id = "Sea3_11", name = "Silver Fog Peak", seaId = 3, index = 11,
		center = Vector3.new(17200, 0, -400), radius = 146, minLevel = 4420, maxLevel = 4540,
		silhouette = "waterfall", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Upper Mist Cliff · Stone Stairway",
	},
	{
		id = "Sea3_12", name = "Crown of Stars", seaId = 3, index = 12,
		center = Vector3.new(10200, 0, -15800), radius = 160, minLevel = 4540, maxLevel = 4700,
		silhouette = "throne", isStarter = false, isHub = false, isPhenomenon = false,
		roleHint = "Third Sea Apex · High Throne Gate",
	},
	-- Dedicated Reserved Ocean Sectors for Third Sea Timed Events (Sea3_P1..P4)
	{
		id = "Sea3_P1", name = "Star Caravan Isle", seaId = 3, index = 21,
		center = Vector3.new(0, 0, 34000), radius = 132, minLevel = 3250, maxLevel = 4700,
		silhouette = "market", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Safe Trade Fleet",
	},
	{
		id = "Sea3_P2", name = "Deep Sea Rift", seaId = 3, index = 22,
		center = Vector3.new(-34000, 0, -34000), radius = 146, minLevel = 3500, maxLevel = 4700,
		silhouette = "trench", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Sealed Ocean Chasm",
	},
	{
		id = "Sea3_P3", name = "Fallen Star Crater", seaId = 3, index = 23,
		center = Vector3.new(34000, 0, 34000), radius = 148, minLevel = 3800, maxLevel = 4700,
		silhouette = "glacier", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Timed Event · Star-Glass Basin",
	},
	{
		id = "Sea3_P4", name = "Sun Eclipse Temple", seaId = 3, index = 24,
		center = Vector3.new(-35000, 0, 35000), radius = 154, minLevel = 4200, maxLevel = 4700,
		silhouette = "eclipse", isStarter = false, isHub = false, isPhenomenon = true,
		roleHint = "Apex Timed Event · Eclipse Vault",
	},
}

local BY_ID: { [string]: AtlasIslandEntry } = {}
local BY_SEA: { [number]: { AtlasIslandEntry } } = {
	[1] = {},
	[2] = {},
	[3] = {},
}

IslandCoordinateAtlas.ISLAND_SIZE_MULTIPLIER = 5

for _, entry in ipairs(ALL_ISLANDS) do
	entry.radius = entry.radius * IslandCoordinateAtlas.ISLAND_SIZE_MULTIPLIER
	BY_ID[entry.id] = entry
	if not BY_SEA[entry.seaId] then
		BY_SEA[entry.seaId] = {}
	end
	table.insert(BY_SEA[entry.seaId], entry)
end

IslandCoordinateAtlas.ALL_ISLANDS = ALL_ISLANDS
IslandCoordinateAtlas.BY_ID = BY_ID
IslandCoordinateAtlas.BY_SEA = BY_SEA

function IslandCoordinateAtlas.getById(id: string): AtlasIslandEntry?
	return BY_ID[id]
end

function IslandCoordinateAtlas.getBySea(seaId: number): { AtlasIslandEntry }
	return BY_SEA[seaId] or {}
end

function IslandCoordinateAtlas.getDockCFrame(entry: AtlasIslandEntry): CFrame
	local toOrigin = Vector3.new(-entry.center.X, 0, -entry.center.Z)
	local dir = if toOrigin.Magnitude > 1 then toOrigin.Unit else Vector3.new(0, 0, -1)
	local pos = Vector3.new(
		entry.center.X + dir.X * (entry.radius + 8),
		IslandCoordinateAtlas.PIER_DECK_Y,
		entry.center.Z + dir.Z * (entry.radius + 8)
	)
	return CFrame.lookAt(pos, pos + dir)
end

function IslandCoordinateAtlas.assertNoIslandAABBOverlap(): (boolean, string)
	for seaId = 1, 3 do
		local list = BY_SEA[seaId] or {}
		for i = 1, #list do
			local a = list[i]
			for j = i + 1, #list do
				local b = list[j]
				local dx = math.abs(a.center.X - b.center.X)
				local dz = math.abs(a.center.Z - b.center.Z)
				local dist = math.sqrt(dx * dx + dz * dz)
				local edgeGap = dist - a.radius - b.radius
				if dx <= (a.radius + b.radius) and dz <= (a.radius + b.radius) then
					return false, string.format(
						"AABB overlap in Sea %d between %s and %s (dist=%.1f, rSum=%.1f)",
						seaId, a.id, b.id, dist, a.radius + b.radius
					)
				end
				if edgeGap < IslandCoordinateAtlas.MIN_SAILING_CLEARANCE then
					return false, string.format(
						"Clearance violation in Sea %d between %s and %s (gap=%.1f < %d)",
						seaId, a.id, b.id, edgeGap, IslandCoordinateAtlas.MIN_SAILING_CLEARANCE
					)
				end
			end
		end
	end
	return true, string.format("OK: %d islands validated across 3 seas (all gaps >= %d studs)", #ALL_ISLANDS, IslandCoordinateAtlas.MIN_SAILING_CLEARANCE)
end

return IslandCoordinateAtlas
