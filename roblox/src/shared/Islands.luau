--!strict
-- First Sea Master Archipelago: #0 Sanctuary of the Tarot + #1..#20 Progression Islands (Lv 1 -> Lv 1,850)
-- + #21..#26 Vaulted Timed Phenomena (20-Day Master Clock) + 6-Tier Boat Catalog

export type IslandShape =
	"CrescentLagoon"
	| "ChainedIslets"
	| "JaggedPeninsula"
	| "SplitGorge"
	| "RingAtoll"
	| "FloatingArchipelago"

export type IslandDef = {
	index: number,
	id: string,
	name: string,
	minLevel: number,
	maxLevel: number,
	center: Vector3,
	radius: number,
	shape: IslandShape,
	hasCaves: boolean,
	isSafeZone: boolean,
	bossPathway: string?,
	bossName: string?,
	fakeWallSecret: string?,
	sanctuaryId: number?,
	topColor: Color3,
	shoreColor: Color3,
	topMaterial: Enum.Material,
	accentColor: Color3,
	gravityMult: number,
	seed: number,
}

export type PhenomenonDef = {
	index: number,
	id: string,
	name: string,
	center: Vector3,
	radius: number,
	activeDays: { number },
	isSafeZone: boolean,
	specialNpc: string?,
	accentColor: Color3,
	desc: string,
}

export type BoatTier = {
	id: string,
	name: string,
	veritPrice: number,
	speed: number,
	hullLength: number,
	hullColor: Color3,
	sailColor: Color3,
	hasSkyTrenchCrystal: boolean,
	gamepassOptional: boolean,
	maxHullHp: number,
	passengerSeats: number,
	cannonPairs: number,
	mastCount: number,
	repairCostPer100Hp: number,
	hoverOffset: number,
}

local Islands = {}

Islands.OCEAN_Y = -4
Islands.TOTAL_PERMANENT = 21 -- #0..#20

-- 6-Tier Blox-Fruits-Mirrored Boat Catalog (Available at EVERY island dock #0..#20)
Islands.BOAT_TIERS = {
	{
		id = "dinghy",
		name = "Dinghy / Rowboat",
		veritPrice = 0,
		speed = 55,
		hullLength = 12,
		hullColor = Color3.fromRGB(122, 82, 48),
		sailColor = Color3.fromRGB(238, 232, 218),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 300,
		passengerSeats = 1,
		cannonPairs = 0,
		mastCount = 1,
		repairCostPer100Hp = 15,
		hoverOffset = 0,
	},
	{
		id = "sloop",
		name = "Sloop",
		veritPrice = 300,
		speed = 70,
		hullLength = 16,
		hullColor = Color3.fromRGB(108, 70, 40),
		sailColor = Color3.fromRGB(246, 240, 224),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 700,
		passengerSeats = 2,
		cannonPairs = 0,
		mastCount = 1,
		repairCostPer100Hp = 25,
		hoverOffset = 0,
	},
	{
		id = "brigantine",
		name = "Brigantine",
		veritPrice = 1500,
		speed = 85,
		hullLength = 22,
		hullColor = Color3.fromRGB(88, 56, 36),
		sailColor = Color3.fromRGB(235, 224, 198),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 1600,
		passengerSeats = 4,
		cannonPairs = 1,
		mastCount = 2,
		repairCostPer100Hp = 40,
		hoverOffset = 0,
	},
	{
		id = "grand_brigade",
		name = "Grand Brigade",
		veritPrice = 4000,
		speed = 95,
		hullLength = 28,
		hullColor = Color3.fromRGB(68, 46, 34),
		sailColor = Color3.fromRGB(245, 206, 98),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 3200,
		passengerSeats = 6,
		cannonPairs = 2,
		mastCount = 2,
		repairCostPer100Hp = 60,
		hoverOffset = 0,
	},
	{
		id = "cannon_galleon",
		name = "Cannon Galleon",
		veritPrice = 5000,
		speed = 102,
		hullLength = 34,
		hullColor = Color3.fromRGB(52, 38, 34),
		sailColor = Color3.fromRGB(186, 46, 54),
		hasSkyTrenchCrystal = true,
		gamepassOptional = false,
		maxHullHp = 5000,
		passengerSeats = 8,
		cannonPairs = 3,
		mastCount = 3,
		repairCostPer100Hp = 85,
		hoverOffset = 2.5,
	},
	{
		id = "sentinel_speedboat",
		name = "Sentinel Luxury Speedboat",
		veritPrice = 1000000,
		speed = 145,
		hullLength = 24,
		hullColor = Color3.fromRGB(224, 230, 242),
		sailColor = Color3.fromRGB(72, 212, 255),
		hasSkyTrenchCrystal = true,
		gamepassOptional = true,
		maxHullHp = 4000,
		passengerSeats = 4,
		cannonPairs = 1,
		mastCount = 1,
		repairCostPer100Hp = 120,
		hoverOffset = 2.5,
	},
}

-- 21 Permanent First Sea Islands (#0 Center Safe Hub + #1..#20 Progression Islands)
Islands.LIST = {
	-- #0 Peaceful Center Hub (NOT Starter Spawn!)
	{
		index = 0, id = "sanctuary_tarot", name = "Sanctuary of the Tarot",
		minLevel = 0, maxLevel = 0, center = Vector3.new(0, 0, 0), radius = 135,
		shape = "CrescentLagoon", hasCaves = false, isSafeZone = true,
		bossPathway = nil, bossName = nil, fakeWallSecret = nil, sanctuaryId = nil,
		topColor = Color3.fromRGB(228, 224, 214), shoreColor = Color3.fromRGB(232, 214, 170),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(245, 206, 98),
		gravityMult = 1.0, seed = 100,
	},
	-- #1 True Level 1 Starter Spawn (Lv 1-25)
	{
		index = 1, id = "tingen_docks", name = "Tethered Docks of Tingen",
		minLevel = 1, maxLevel = 25, center = Vector3.new(-7500, 0, 4000), radius = 115,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = true,
		bossPathway = "Seer of Fog", bossName = "Gray Fog Diviner",
		fakeWallSecret = "Starter Sword Seller (Cutlass, Katana, Dual Katana)", sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 86, 96), shoreColor = Color3.fromRGB(168, 158, 134),
		topMaterial = Enum.Material.Cobblestone, accentColor = Color3.fromRGB(207, 216, 220),
		gravityMult = 0.85, seed = 101,
	},
	-- #2 (Lv 25-55)
	{
		index = 2, id = "windmill_terrace", name = "Windmill Gale-Terrace",
		minLevel = 25, maxLevel = 55, center = Vector3.new(-3500, 0, 6400), radius = 110,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Ash Nomad", bossName = "Cinder Gale Raider",
		fakeWallSecret = "Air-Jump & Buso Haki Teacher", sanctuaryId = nil,
		topColor = Color3.fromRGB(74, 138, 76), shoreColor = Color3.fromRGB(218, 198, 146),
		topMaterial = Enum.Material.Grass, accentColor = Color3.fromRGB(255, 118, 52),
		gravityMult = 1.0, seed = 102,
	},
	-- #3 (Lv 55-95)
	{
		index = 3, id = "smog_foundry", name = "Ironclad Smog-Foundry",
		minLevel = 55, maxLevel = 95, center = Vector3.new(3850, 0, 6050), radius = 118,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Forge Savant", bossName = "Foundry Savant Overseer",
		fakeWallSecret = "Fake Boiler Wall: Pipe, Gauntlets & Flash-Step Teacher", sanctuaryId = nil,
		topColor = Color3.fromRGB(72, 66, 68), shoreColor = Color3.fromRGB(58, 54, 56),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(224, 159, 62),
		gravityMult = 1.0, seed = 103,
	},
	-- #4 (Lv 95-145)
	{
		index = 4, id = "mangrove_fen", name = "Whispering Mangrove Fen",
		minLevel = 95, maxLevel = 145, center = Vector3.new(7300, 0, 2100), radius = 122,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Verdant Matron", bossName = "Briar Matron",
		fakeWallSecret = "Fake Root Wall: Awakener Sanctuary I", sanctuaryId = 1,
		topColor = Color3.fromRGB(48, 98, 66), shoreColor = Color3.fromRGB(88, 76, 58),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(149, 213, 178),
		gravityMult = 1.0, seed = 104,
	},
	-- #5 (Lv 145-205) [HAS CAVES]
	{
		index = 5, id = "astrolabe_atoll", name = "Brass Astrolabe Atoll",
		minLevel = 145, maxLevel = 205, center = Vector3.new(5600, 0, -5200), radius = 126,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Ivory Scholar", bossName = "Grand Astrolabe Magister",
		fakeWallSecret = "Fake Library Wall: Observation Haki Master (750k V|) & Sanctuary II", sanctuaryId = 2,
		topColor = Color3.fromRGB(224, 214, 184), shoreColor = Color3.fromRGB(186, 156, 92),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(201, 162, 39),
		gravityMult = 1.0, seed = 105,
	},
	-- #6 (Lv 205-275)
	{
		index = 6, id = "baratie_galley", name = "Baratie Wreck Galley",
		minLevel = 205, maxLevel = 275, center = Vector3.new(-3400, 0, -6700), radius = 115,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = true,
		bossPathway = "Gilded Miser", bossName = "Auric Buccaneer Baron",
		fakeWallSecret = "Fake Galley Wall: Tier-1 Style Master & Dual-Blade Seller", sanctuaryId = nil,
		topColor = Color3.fromRGB(122, 86, 56), shoreColor = Color3.fromRGB(192, 172, 132),
		topMaterial = Enum.Material.WoodPlanks, accentColor = Color3.fromRGB(255, 215, 0),
		gravityMult = 1.0, seed = 106,
	},
	-- #7 (Lv 275-355) [HAS CAVES]
	{
		index = 7, id = "alabaster_dunes", name = "Shattered Alabaster Dunes",
		minLevel = 275, maxLevel = 355, center = Vector3.new(-11900, 0, -3100), radius = 132,
		shape = "SplitGorge", hasCaves = true, isSafeZone = false,
		bossPathway = "Mirage Dancer", bossName = "Fata Morgana Queen",
		fakeWallSecret = "Fake Sandstone Mural: Awakener Sanctuary III", sanctuaryId = 3,
		topColor = Color3.fromRGB(232, 206, 156), shoreColor = Color3.fromRGB(218, 186, 128),
		topMaterial = Enum.Material.Sand, accentColor = Color3.fromRGB(244, 162, 97),
		gravityMult = 0.78, seed = 107,
	},
	-- #8 (Lv 355-440)
	{
		index = 8, id = "aegis_bastion", name = "Aegis Bastion Fortress",
		minLevel = 355, maxLevel = 440, center = Vector3.new(-11200, 0, 7500), radius = 128,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Law Arbiter", bossName = "High Disciplinary Paladin",
		fakeWallSecret = "Master Sword Seller (Dual-Headed Blade)", sanctuaryId = nil,
		topColor = Color3.fromRGB(98, 104, 122), shoreColor = Color3.fromRGB(72, 76, 88),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(255, 183, 3),
		gravityMult = 1.15, seed = 108,
	},
	-- #9 (Lv 440-530)
	{
		index = 9, id = "inverted_canopy", name = "The Inverted Canopy",
		minLevel = 440, maxLevel = 530, center = Vector3.new(-1800, 0, 12800), radius = 124,
		shape = "FloatingArchipelago", hasCaves = false, isSafeZone = false,
		bossPathway = "Thorn Penitent", bossName = "Iron-Rose Flagellant",
		fakeWallSecret = "Fake Bark Wall: Awakener Sanctuary IV", sanctuaryId = 4,
		topColor = Color3.fromRGB(62, 94, 62), shoreColor = Color3.fromRGB(76, 56, 44),
		topMaterial = Enum.Material.Grass, accentColor = Color3.fromRGB(229, 56, 59),
		gravityMult = 0.9, seed = 109,
	},
	-- #10 (Lv 530-625)
	{
		index = 10, id = "marionette_theatre", name = "Marionette Theatre of Balam",
		minLevel = 530, maxLevel = 625, center = Vector3.new(9500, 0, 9700), radius = 130,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Fate Spinner", bossName = "Quicksilver Conductor",
		fakeWallSecret = "Fake Curtain: Style Master & Awakener Sanctuary V", sanctuaryId = 5,
		topColor = Color3.fromRGB(92, 42, 54), shoreColor = Color3.fromRGB(62, 54, 68),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(229, 231, 235),
		gravityMult = 1.0, seed = 110,
	},
	-- #11 (Lv 625-725) [HAS CAVES]
	{
		index = 11, id = "titan_turtle", name = "Petrified Titan-Turtle",
		minLevel = 625, maxLevel = 725, center = Vector3.new(13900, 0, 1300), radius = 134,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Arcane Hermit", bossName = "Constellation Sage",
		fakeWallSecret = "Fake Carapace Wall: Bisento Seller & Awakener Sanctuary VI", sanctuaryId = 6,
		topColor = Color3.fromRGB(84, 96, 86), shoreColor = Color3.fromRGB(64, 72, 68),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(76, 201, 240),
		gravityMult = 0.85, seed = 111,
	},
	-- #12 (Lv 725-830)
	{
		index = 12, id = "cathedral_leodero", name = "Forsaken Cathedral of Leodero",
		minLevel = 725, maxLevel = 830, center = Vector3.new(11900, 0, -9000), radius = 132,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Tempest Sovereign", bossName = "Leodero Storm Prelate",
		fakeWallSecret = nil, sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 62, 86), shoreColor = Color3.fromRGB(38, 48, 68),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(0, 119, 182),
		gravityMult = 0.92, seed = 112,
	},
	-- #13 (Lv 830-940) [HAS CAVES]
	{
		index = 13, id = "bone_caldera", name = "Bone-Forge Caldera",
		minLevel = 830, maxLevel = 940, center = Vector3.new(2000, 0, -14100), radius = 136,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "War Marshal", bossName = "Iron-Blooded War Marshal",
		fakeWallSecret = "Fake Basalt Wall: Obsidian Greatsword & Awakener Sanctuary VII", sanctuaryId = 7,
		topColor = Color3.fromRGB(62, 42, 40), shoreColor = Color3.fromRGB(44, 34, 34),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(217, 4, 41),
		gravityMult = 1.0, seed = 113,
	},
	-- #14 (Lv 940-1,055) [HAS CAVES]
	{
		index = 14, id = "cryo_glacier", name = "Cryo-Prism Glacier",
		minLevel = 940, maxLevel = 1055, center = Vector3.new(-9250, 0, -11900), radius = 132,
		shape = "SplitGorge", hasCaves = true, isSafeZone = false,
		bossPathway = "Waking Dreamer", bossName = "Lucid Glacier Architect",
		fakeWallSecret = "Fake Frost Wall: Tier-2 Fighting Style Master", sanctuaryId = nil,
		topColor = Color3.fromRGB(186, 224, 248), shoreColor = Color3.fromRGB(142, 192, 232),
		topMaterial = Enum.Material.Ice, accentColor = Color3.fromRGB(205, 180, 219),
		gravityMult = 1.0, seed = 114,
	},
	-- #15 (Lv 1,055-1,175) [HAS CAVES]
	{
		index = 15, id = "moonlit_reef", name = "Moonlit Blood-Reef",
		minLevel = 1055, maxLevel = 1175, center = Vector3.new(-20200, 0, -5700), radius = 136,
		shape = "CrescentLagoon", hasCaves = true, isSafeZone = false,
		bossPathway = "Crimson Lunar", bossName = "Scarlet Moon Sovereign",
		fakeWallSecret = "Fake Coral Wall: Awakener Sanctuary VIII", sanctuaryId = 8,
		topColor = Color3.fromRGB(82, 34, 48), shoreColor = Color3.fromRGB(128, 52, 68),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(255, 10, 84),
		gravityMult = 1.0, seed = 115,
	},
	-- #16 (Lv 1,175-1,300)
	{
		index = 16, id = "sky_trench", name = "Shattered Sky-Trench",
		minLevel = 1175, maxLevel = 1300, center = Vector3.new(-16300, 0, 13600), radius = 130,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Rift Walker", bossName = "Horizon Planeswalker",
		fakeWallSecret = nil, sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 38, 76), shoreColor = Color3.fromRGB(68, 56, 102),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(0, 245, 212),
		gravityMult = 0.85, seed = 116,
	},
	-- #17 (Lv 1,300-1,430)
	{
		index = 17, id = "impel_spire", name = "Impel Spire Sea-Prison",
		minLevel = 1300, maxLevel = 1430, center = Vector3.new(5700, 0, 20200), radius = 136,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Soul Broker", bossName = "Grand Contract Warden",
		fakeWallSecret = "Warden Seller (Eclipse Katana & Shadow-Reaper Claws)", sanctuaryId = nil,
		topColor = Color3.fromRGB(44, 48, 58), shoreColor = Color3.fromRGB(36, 38, 46),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(0, 245, 212),
		gravityMult = 1.2, seed = 117,
	},
	-- #18 (Lv 1,430-1,565)
	{
		index = 18, id = "wano_crag", name = "Emerald Scale Wano-Crag",
		minLevel = 1430, maxLevel = 1565, center = Vector3.new(21100, 0, 7000), radius = 142,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Dusk Colossus", bossName = "Silver-Dusk Giant King",
		fakeWallSecret = "Fake Waterfall Curtain: Mythical Wano Tri-Blade, Dragonsteel Blade & Sanctuary IX", sanctuaryId = 9,
		topColor = Color3.fromRGB(54, 118, 78), shoreColor = Color3.fromRGB(96, 86, 76),
		topMaterial = Enum.Material.Grass, accentColor = Color3.fromRGB(247, 127, 0),
		gravityMult = 1.0, seed = 118,
	},
	-- #19 (Lv 1,565-1,705) [HAS CAVES]
	{
		index = 19, id = "biolume_abyss", name = "Aberrant Biolume Abyss",
		minLevel = 1565, maxLevel = 1705, center = Vector3.new(18000, 0, -15000), radius = 140,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Shadow Sovereign", bossName = "True Umbral Monarch",
		fakeWallSecret = "Fake Mycelium Wall: Secret Martial Master", sanctuaryId = nil,
		topColor = Color3.fromRGB(36, 30, 56), shoreColor = Color3.fromRGB(28, 22, 42),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(224, 170, 255),
		gravityMult = 0.95, seed = 119,
	},
	-- #20 (Lv 1,705-1,850)
	{
		index = 20, id = "sefirah_throne", name = "Sefirah Astral Throne",
		minLevel = 1705, maxLevel = 1850, center = Vector3.new(0, 0, -23800), radius = 155,
		shape = "FloatingArchipelago", hasCaves = false, isSafeZone = false,
		bossPathway = "Star Magistrate", bossName = "Chronos & Star Magistrate",
		fakeWallSecret = "Fake Astral Pillar: Awakener Sanctuary X & Second-Sea Awakening Preview Chamber", sanctuaryId = 10,
		topColor = Color3.fromRGB(218, 214, 228), shoreColor = Color3.fromRGB(168, 154, 192),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(255, 170, 0),
		gravityMult = 0.82, seed = 120,
	},
}

-- 6 Vaulted Timed Phenomena (#21..#26) — Locked in ServerStorage.VaultedPhenomena when closed!
Islands.PHENOMENA = {
	{
		index = 21, id = "floating_bazaar", name = "Floating Black-Market Bazaar",
		center = Vector3.new(0, 0, 30000), radius = 110,
		activeDays = { 0, 5, 10, 15 }, isSafeZone = true,
		specialNpc = "Black-Market Auctioneer (Verits & Tarots)",
		accentColor = Color3.fromRGB(255, 215, 0),
		desc = "Every 5 Days (Days 0, 5, 10, 15): Safe-Zone Verit & Tarot Auctions.",
	},
	{
		index = 22, id = "calderon_graveyard", name = "Calderon's Drifting Graveyard",
		center = Vector3.new(-35000, 0, -35000), radius = 135,
		activeDays = { 2 }, isSafeZone = false,
		specialNpc = "PATHWAY ERASER NPC",
		accentColor = Color3.fromRGB(82, 183, 136),
		desc = "Day 2 (Extreme NW Rim): Ghost-ship Tarot chests & Pathway Eraser NPC.",
	},
	{
		index = 23, id = "boiling_salt_flats", name = "The Boiling Salt-Flats & Mirage Geysers",
		center = Vector3.new(0, 0, 44000), radius = 140,
		activeDays = { 7 }, isSafeZone = false,
		specialNpc = "Salt-Flat Tarot Crystal Vents",
		accentColor = Color3.fromRGB(255, 180, 92),
		desc = "Day 7 (Far South Rim): Gravity-inverting steam pillars & Tarot crystal vents.",
	},
	{
		index = 24, id = "leviathan_carcass", name = "The Leviathan Carcass",
		center = Vector3.new(35500, 0, 35500), radius = 145,
		activeDays = { 12 }, isSafeZone = false,
		specialNpc = "FRUIT ERASER NPC",
		accentColor = Color3.fromRGB(255, 78, 102),
		desc = "Day 12 (Extreme SE Rim): Zero-G blood orbs, Tarot marrow nodes & Fruit Eraser NPC.",
	},
	{
		index = 25, id = "aurora_ice_ribbon", name = "The Aurora Borealis Ice-Ribbon",
		center = Vector3.new(33000, 0, -33000), radius = 135,
		activeDays = { 17 }, isSafeZone = false,
		specialNpc = "Aurora Sky-Highway Crystals",
		accentColor = Color3.fromRGB(98, 245, 212),
		desc = "Day 17 (Far NE Rim): Corkscrew aurora sky-highway & high-altitude Tarot caches.",
	},
	{
		index = 26, id = "grand_clock_chronos", name = "The Grand Clock of Chronos",
		center = Vector3.new(-36500, 0, 36500), radius = 150,
		activeDays = { 4, 9, 14, 19 }, isSafeZone = false,
		specialNpc = "Chronos Apex Clocktower Vault",
		accentColor = Color3.fromRGB(255, 224, 112),
		desc = "48h/27h Apex Event snapped to quiet Days 4/9/14/19: 1,200-stud rising clocktower.",
	},
}

function Islands.getDockPosition(isl: IslandDef): Vector3
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	return isl.center + dir * (isl.radius + 8) + Vector3.new(0, 2, 0)
end

function Islands.getBoatSpawnPosition(isl: IslandDef): Vector3
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	return isl.center + dir * (isl.radius + 32) + Vector3.new(0, Islands.OCEAN_Y + 1.5, 0)
end

function Islands.getHomeSpawnPosition(isl: IslandDef): Vector3
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	-- Spawn cleanly on solid ground inside the town plaza (facing the dock & NPCs, never on water)
	return isl.center + dir * (isl.radius * 0.48) + Vector3.new(0, 6.5, 0)
end

function Islands.getById(id: string): IslandDef?
	for _, isl in ipairs(Islands.LIST) do
		if isl.id == id then
			return isl
		end
	end
	return nil
end

function Islands.getByIndex(idx: number): IslandDef?
	for _, isl in ipairs(Islands.LIST) do
		if isl.index == idx then
			return isl
		end
	end
	return nil
end

function Islands.getNearestIsland(pos: Vector3): IslandDef
	local best = Islands.LIST[1]
	local bestDist = math.huge
	for _, isl in ipairs(Islands.LIST) do
		local d = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(isl.center.X, 0, isl.center.Z)).Magnitude
		if d < bestDist then
			bestDist = d
			best = isl
		end
	end
	return best
end

function Islands.getBoatTier(boatId: string): BoatTier
	for _, b in ipairs(Islands.BOAT_TIERS) do
		if b.id == boatId then
			return b
		end
	end
	return Islands.BOAT_TIERS[1]
end

return Islands
