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
	tarotPrice: number?,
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
	desc: string?,
}

local Islands = {}

Islands.OCEAN_Y = -4
Islands.TOTAL_PERMANENT = 21 -- #0..#20

-- 6-Tier Compendium Section 7A Boat Catalog (Available at EVERY island dock #0..#20)
Islands.BOAT_TIERS = {
	{
		id = "dinghy",
		name = "Dinghy / Rowboat",
		veritPrice = 0,
		tarotPrice = 0,
		speed = 55,
		hullLength = 12,
		hullColor = Color3.fromRGB(112, 76, 46),
		sailColor = Color3.fromRGB(214, 208, 196),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 450,
		passengerSeats = 1,
		cannonPairs = 0,
		mastCount = 1,
		repairCostPer100Hp = 15,
		hoverOffset = 0,
		desc = "Free wooden rowboat for calm harbor hops between #0 and #1.",
	},
	{
		id = "sloop",
		name = "Sloop",
		veritPrice = 300,
		tarotPrice = 0,
		speed = 80,
		hullLength = 16,
		hullColor = Color3.fromRGB(102, 68, 40),
		sailColor = Color3.fromRGB(216, 210, 196),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 1100,
		passengerSeats = 2,
		cannonPairs = 1,
		mastCount = 1,
		repairCostPer100Hp = 25,
		hoverOffset = 0,
		desc = "Agile single-mast sloop carrying 1 broadside cannon pair and 2 seats.",
	},
	{
		id = "brigantine",
		name = "Brigantine",
		veritPrice = 2500,
		tarotPrice = 0,
		speed = 105,
		hullLength = 22,
		hullColor = Color3.fromRGB(86, 56, 36),
		sailColor = Color3.fromRGB(210, 200, 178),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 2600,
		passengerSeats = 3,
		cannonPairs = 2,
		mastCount = 2,
		repairCostPer100Hp = 40,
		hoverOffset = 0,
		desc = "Mid-ring patrol brigantine with twin broadsides for early naval sweeps.",
	},
	{
		id = "iron_galleon",
		name = "Iron Galleon",
		veritPrice = 15000,
		tarotPrice = 0,
		speed = 115,
		hullLength = 30,
		hullColor = Color3.fromRGB(68, 56, 48),
		sailColor = Color3.fromRGB(212, 182, 92),
		hasSkyTrenchCrystal = false,
		gamepassOptional = false,
		maxHullHp = 5800,
		passengerSeats = 5,
		cannonPairs = 4,
		mastCount = 3,
		repairCostPer100Hp = 65,
		hoverOffset = 0,
		desc = "Reinforced ironclad warship with 4 broadside cannon pairs & 5 crew seats.",
	},
	{
		id = "striker_cutter",
		name = "Striker Cutter",
		veritPrice = 50000,
		tarotPrice = 0,
		speed = 150,
		hullLength = 25,
		hullColor = Color3.fromRGB(52, 68, 86),
		sailColor = Color3.fromRGB(86, 178, 214),
		hasSkyTrenchCrystal = true,
		gamepassOptional = false,
		maxHullHp = 3800,
		passengerSeats = 3,
		cannonPairs = 2,
		mastCount = 1,
		repairCostPer100Hp = 90,
		hoverOffset = 2.5,
		desc = "Crystal-keel sky-trench skiff hovering 2.5 studs over storm waves.",
	},
	{
		id = "tarot_clipper",
		name = "Tarot Sovereign Clipper",
		veritPrice = 250000,
		tarotPrice = 200,
		speed = 175,
		hullLength = 34,
		hullColor = Color3.fromRGB(186, 176, 152),
		sailColor = Color3.fromRGB(168, 62, 74),
		hasSkyTrenchCrystal = true,
		gamepassOptional = true,
		maxHullHp = 8500,
		passengerSeats = 5,
		cannonPairs = 5,
		mastCount = 3,
		repairCostPer100Hp = 120,
		hoverOffset = 2.5,
		desc = "Apex crystal-hovering flagship with 5 broadside cannon pairs (250k V| + 200 Tarots).",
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
		topColor = Color3.fromRGB(212, 206, 194), shoreColor = Color3.fromRGB(206, 190, 152),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(216, 184, 108),
		gravityMult = 1.0, seed = 100,
	},
	-- #1 True Level 1 Starter Spawn (Lv 1-25)
	{
		index = 1, id = "tingen_docks", name = "Tethered Docks of Tingen",
		minLevel = 1, maxLevel = 25, center = Vector3.new(-7500, 0, 4000), radius = 115,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = true,
		bossPathway = "Seer of Fog", bossName = "Inspector Klein",
		fakeWallSecret = "Starter Sword Seller (Cutlass, Katana, Flintlock)", sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 86, 96), shoreColor = Color3.fromRGB(156, 148, 128),
		topMaterial = Enum.Material.Cobblestone, accentColor = Color3.fromRGB(186, 196, 204),
		gravityMult = 0.85, seed = 101,
	},
	-- #2 Gull-Cry Lighthouse — Consolidated First-Sea Pathway & Apothecary Sanctum (Lv 25-55)
	{
		index = 2, id = "gull_cry_lighthouse", name = "Gull-Cry Lighthouse",
		minLevel = 25, maxLevel = 55, center = Vector3.new(-3500, 0, 6400), radius = 118,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Iron Orator", bossName = "Warden Marrow",
		fakeWallSecret = "Gull-Cry Lighthouse Sanctum & Spiral Stair Air-Walk Teacher (10,000 V|)", sanctuaryId = nil,
		topColor = Color3.fromRGB(72, 126, 72), shoreColor = Color3.fromRGB(198, 180, 136),
		topMaterial = Enum.Material.Grass, accentColor = Color3.fromRGB(212, 174, 82),
		gravityMult = 1.0, seed = 102,
	},
	-- #3 (Lv 55-95)
	{
		index = 3, id = "smog_foundry", name = "Ironclad Smog-Foundry",
		minLevel = 55, maxLevel = 95, center = Vector3.new(3850, 0, 6050), radius = 118,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Forge Savant", bossName = "Foundry Savant Overseer",
		fakeWallSecret = "Fake Boiler Wall: Pipe, Gauntlets & Flash-Step Teacher", sanctuaryId = nil,
		topColor = Color3.fromRGB(68, 64, 66), shoreColor = Color3.fromRGB(54, 50, 52),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(198, 148, 62),
		gravityMult = 1.0, seed = 103,
	},
	-- #4 (Lv 95-145)
	{
		index = 4, id = "mangrove_fen", name = "Whispering Mangrove Fen",
		minLevel = 95, maxLevel = 145, center = Vector3.new(7300, 0, 2100), radius = 122,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Verdant Matron", bossName = "Briar Matron",
		fakeWallSecret = "Fake Root Wall: Combat Style Alcove & Sealed Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 92, 62), shoreColor = Color3.fromRGB(84, 72, 56),
		topMaterial = Enum.Material.LeafyGrass, accentColor = Color3.fromRGB(132, 188, 158),
		gravityMult = 1.0, seed = 104,
	},
	-- #5 (Lv 145-205) [HAS CAVES]
	{
		index = 5, id = "astrolabe_atoll", name = "Brass Astrolabe Atoll",
		minLevel = 145, maxLevel = 205, center = Vector3.new(5600, 0, -5200), radius = 126,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Ivory Scholar", bossName = "Grand Astrolabe Magister",
		fakeWallSecret = "Fake Library Wall: Observation Haki Master (750k V|) & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(208, 198, 172), shoreColor = Color3.fromRGB(174, 146, 88),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(194, 154, 48),
		gravityMult = 1.0, seed = 105,
	},
	-- #6 (Lv 205-275)
	{
		index = 6, id = "baratie_galley", name = "Baratie Wreck Galley",
		minLevel = 205, maxLevel = 275, center = Vector3.new(-3400, 0, -6700), radius = 115,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = true,
		bossPathway = "Gilded Miser", bossName = "Auric Buccaneer Baron",
		fakeWallSecret = "Fake Galley Wall: Tier-1 Style Master & Dual-Blade Seller", sanctuaryId = nil,
		topColor = Color3.fromRGB(112, 78, 52), shoreColor = Color3.fromRGB(178, 160, 124),
		topMaterial = Enum.Material.WoodPlanks, accentColor = Color3.fromRGB(212, 178, 54),
		gravityMult = 1.0, seed = 106,
	},
	-- #7 (Lv 275-355) [HAS CAVES]
	{
		index = 7, id = "alabaster_dunes", name = "Shattered Alabaster Dunes",
		minLevel = 275, maxLevel = 355, center = Vector3.new(-11900, 0, -3100), radius = 132,
		shape = "SplitGorge", hasCaves = true, isSafeZone = false,
		bossPathway = "Mirage Dancer", bossName = "Fata Morgana Queen",
		fakeWallSecret = "Fake Sandstone Mural: Secret Sword Seller & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(214, 190, 144), shoreColor = Color3.fromRGB(202, 172, 118),
		topMaterial = Enum.Material.Sand, accentColor = Color3.fromRGB(214, 148, 88),
		gravityMult = 0.78, seed = 107,
	},
	-- #8 (Lv 355-440)
	{
		index = 8, id = "aegis_bastion", name = "Aegis Bastion Fortress",
		minLevel = 355, maxLevel = 440, center = Vector3.new(-11200, 0, 7500), radius = 128,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Law Arbiter", bossName = "High Disciplinary Paladin",
		fakeWallSecret = "Master Sword Seller (Dual-Headed Blade)", sanctuaryId = nil,
		topColor = Color3.fromRGB(92, 98, 114), shoreColor = Color3.fromRGB(68, 72, 82),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(214, 162, 42),
		gravityMult = 1.15, seed = 108,
	},
	-- #9 (Lv 440-530)
	{
		index = 9, id = "inverted_canopy", name = "The Inverted Canopy",
		minLevel = 440, maxLevel = 530, center = Vector3.new(-1800, 0, 12800), radius = 124,
		shape = "FloatingArchipelago", hasCaves = false, isSafeZone = false,
		bossPathway = "Thorn Penitent", bossName = "Iron-Rose Flagellant",
		fakeWallSecret = "Fake Bark Wall: Combat Style Alcove & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(58, 88, 58), shoreColor = Color3.fromRGB(72, 54, 42),
		topMaterial = Enum.Material.LeafyGrass, accentColor = Color3.fromRGB(196, 58, 58),
		gravityMult = 0.9, seed = 109,
	},
	-- #10 (Lv 530-625)
	{
		index = 10, id = "marionette_theatre", name = "Marionette Theatre of Balam",
		minLevel = 530, maxLevel = 625, center = Vector3.new(9500, 0, 9700), radius = 130,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Fate Spinner", bossName = "Quicksilver Conductor",
		fakeWallSecret = "Fake Curtain: Secret Blade Seller & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(88, 42, 54), shoreColor = Color3.fromRGB(58, 50, 64),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(204, 208, 214),
		gravityMult = 1.0, seed = 110,
	},
	-- #11 (Lv 625-725) [HAS CAVES]
	{
		index = 11, id = "titan_turtle", name = "Petrified Titan-Turtle",
		minLevel = 625, maxLevel = 725, center = Vector3.new(13900, 0, 1300), radius = 134,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Arcane Hermit", bossName = "Constellation Sage",
		fakeWallSecret = "Fake Carapace Wall: Bisento Seller & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 90, 82), shoreColor = Color3.fromRGB(60, 68, 64),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(74, 178, 212),
		gravityMult = 0.85, seed = 111,
	},
	-- #12 (Lv 725-830)
	{
		index = 12, id = "cathedral_leodero", name = "Forsaken Cathedral of Leodero",
		minLevel = 725, maxLevel = 830, center = Vector3.new(11900, 0, -9000), radius = 132,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Tempest Sovereign", bossName = "Leodero Storm Prelate",
		fakeWallSecret = nil, sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 60, 82), shoreColor = Color3.fromRGB(38, 46, 64),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(42, 112, 168),
		gravityMult = 0.92, seed = 112,
	},
	-- #13 (Lv 830-940) [HAS CAVES]
	{
		index = 13, id = "bone_caldera", name = "Bone-Forge Caldera",
		minLevel = 830, maxLevel = 940, center = Vector3.new(2000, 0, -14100), radius = 136,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "War Marshal", bossName = "Iron-Blooded War Marshal",
		fakeWallSecret = "Fake Basalt Wall: Obsidian Greatsword & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(58, 40, 38), shoreColor = Color3.fromRGB(42, 32, 32),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(192, 38, 48),
		gravityMult = 1.0, seed = 113,
	},
	-- #14 (Lv 940-1,055) [HAS CAVES]
	{
		index = 14, id = "cryo_glacier", name = "Cryo-Prism Glacier",
		minLevel = 940, maxLevel = 1055, center = Vector3.new(-9250, 0, -11900), radius = 132,
		shape = "SplitGorge", hasCaves = true, isSafeZone = false,
		bossPathway = "Waking Dreamer", bossName = "Lucid Glacier Architect",
		fakeWallSecret = "Fake Frost Wall: Secret Frost Blade & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(168, 204, 217), shoreColor = Color3.fromRGB(132, 176, 210),
		topMaterial = Enum.Material.Ice, accentColor = Color3.fromRGB(184, 164, 198),
		gravityMult = 1.0, seed = 114,
	},
	-- #15 (Lv 1,055-1,175) [HAS CAVES]
	{
		index = 15, id = "moonlit_reef", name = "Moonlit Blood-Reef",
		minLevel = 1055, maxLevel = 1175, center = Vector3.new(-20200, 0, -5700), radius = 136,
		shape = "CrescentLagoon", hasCaves = true, isSafeZone = false,
		bossPathway = "Crimson Lunar", bossName = "Scarlet Moon Sovereign",
		fakeWallSecret = "Fake Coral Wall: Secret Rapier Seller & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 34, 46), shoreColor = Color3.fromRGB(118, 50, 64),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(208, 42, 78),
		gravityMult = 1.0, seed = 115,
	},
	-- #16 (Lv 1,175-1,300)
	{
		index = 16, id = "sky_trench", name = "Shattered Sky-Trench",
		minLevel = 1175, maxLevel = 1300, center = Vector3.new(-16300, 0, 13600), radius = 130,
		shape = "SplitGorge", hasCaves = false, isSafeZone = false,
		bossPathway = "Rift Walker", bossName = "Horizon Planeswalker",
		fakeWallSecret = nil, sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 38, 72), shoreColor = Color3.fromRGB(64, 54, 96),
		topMaterial = Enum.Material.Slate, accentColor = Color3.fromRGB(42, 202, 180),
		gravityMult = 0.85, seed = 116,
	},
	-- #17 (Lv 1,300-1,430)
	{
		index = 17, id = "impel_spire", name = "Impel Spire Sea-Prison",
		minLevel = 1300, maxLevel = 1430, center = Vector3.new(5700, 0, 20200), radius = 136,
		shape = "JaggedPeninsula", hasCaves = false, isSafeZone = false,
		bossPathway = "Soul Broker", bossName = "Grand Contract Warden",
		fakeWallSecret = "Warden Seller (Eclipse Katana & Shadow-Reaper Claws)", sanctuaryId = nil,
		topColor = Color3.fromRGB(44, 48, 58), shoreColor = Color3.fromRGB(34, 36, 44),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(42, 196, 174),
		gravityMult = 1.2, seed = 117,
	},
	-- #18 (Lv 1,430-1,565)
	{
		index = 18, id = "wano_crag", name = "Emerald Scale Wano-Crag",
		minLevel = 1430, maxLevel = 1565, center = Vector3.new(21100, 0, 7000), radius = 142,
		shape = "ChainedIslets", hasCaves = false, isSafeZone = false,
		bossPathway = "Dusk Colossus", bossName = "Silver-Dusk Giant King",
		fakeWallSecret = "Fake Waterfall Curtain: Mythical Wano Tri-Blade, Dragonsteel Blade & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(52, 112, 74), shoreColor = Color3.fromRGB(90, 80, 70),
		topMaterial = Enum.Material.Grass, accentColor = Color3.fromRGB(214, 122, 42),
		gravityMult = 1.0, seed = 118,
	},
	-- #19 (Lv 1,565-1,705) [HAS CAVES]
	{
		index = 19, id = "biolume_abyss", name = "Aberrant Biolume Abyss",
		minLevel = 1565, maxLevel = 1705, center = Vector3.new(18000, 0, -15000), radius = 140,
		shape = "RingAtoll", hasCaves = true, isSafeZone = false,
		bossPathway = "Shadow Sovereign", bossName = "True Umbral Monarch",
		fakeWallSecret = "Fake Mycelium Wall: Secret Martial Master & Relic Lore Plaque", sanctuaryId = nil,
		topColor = Color3.fromRGB(36, 30, 54), shoreColor = Color3.fromRGB(28, 22, 40),
		topMaterial = Enum.Material.Basalt, accentColor = Color3.fromRGB(192, 152, 216),
		gravityMult = 0.95, seed = 119,
	},
	-- #20 (Lv 1,705-1,850)
	{
		index = 20, id = "sefirah_throne", name = "Sefirah Astral Throne",
		minLevel = 1705, maxLevel = 1850, center = Vector3.new(0, 0, -23800), radius = 155,
		shape = "FloatingArchipelago", hasCaves = false, isSafeZone = false,
		bossPathway = "Star Magistrate", bossName = "Chronos & Star Magistrate",
		fakeWallSecret = "Fake Astral Pillar: Second-Sea Awakening & Race V2 Preview Chamber", sanctuaryId = nil,
		topColor = Color3.fromRGB(206, 202, 214), shoreColor = Color3.fromRGB(158, 146, 180),
		topMaterial = Enum.Material.Marble, accentColor = Color3.fromRGB(214, 158, 42),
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
		accentColor = Color3.fromRGB(212, 178, 54),
		desc = "Every 5 Days (Days 0, 5, 10, 15): Safe-Zone Verit & Tarot Auctions.",
	},
	{
		index = 22, id = "calderon_graveyard", name = "Calderon's Drifting Graveyard",
		center = Vector3.new(-35000, 0, -35000), radius = 135,
		activeDays = { 2 }, isSafeZone = false,
		specialNpc = "PATHWAY ERASER NPC",
		accentColor = Color3.fromRGB(82, 176, 132),
		desc = "Day 2 (Extreme NW Rim): Ghost-ship Tarot chests & Pathway Eraser NPC.",
	},
	{
		index = 23, id = "boiling_salt_flats", name = "The Boiling Salt-Flats & Mirage Geysers",
		center = Vector3.new(0, 0, 44000), radius = 140,
		activeDays = { 7 }, isSafeZone = false,
		specialNpc = "Salt-Flat Tarot Crystal Vents",
		accentColor = Color3.fromRGB(214, 158, 86),
		desc = "Day 7 (Far South Rim): Gravity-inverting steam pillars & Tarot crystal vents.",
	},
	{
		index = 24, id = "leviathan_carcass", name = "The Leviathan Carcass",
		center = Vector3.new(35500, 0, 35500), radius = 145,
		activeDays = { 12 }, isSafeZone = false,
		specialNpc = "FRUIT ERASER NPC",
		accentColor = Color3.fromRGB(204, 68, 88),
		desc = "Day 12 (Extreme SE Rim): Zero-G blood orbs, Tarot marrow nodes & Fruit Eraser NPC.",
	},
	{
		index = 25, id = "aurora_ice_ribbon", name = "The Aurora Borealis Ice-Ribbon",
		center = Vector3.new(33000, 0, -33000), radius = 135,
		activeDays = { 17 }, isSafeZone = false,
		specialNpc = "Aurora Sky-Highway Crystals",
		accentColor = Color3.fromRGB(86, 206, 186),
		desc = "Day 17 (Far NE Rim): Corkscrew aurora sky-highway & high-altitude Tarot caches.",
	},
	{
		index = 26, id = "grand_clock_chronos", name = "The Grand Clock of Chronos",
		center = Vector3.new(-36500, 0, 36500), radius = 150,
		activeDays = { 4, 9, 14, 19 }, isSafeZone = false,
		specialNpc = "Chronos Apex Clocktower Vault",
		accentColor = Color3.fromRGB(214, 186, 98),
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
	local resolved = if id == "windmill_terrace" then "gull_cry_lighthouse" else id
	for _, isl in ipairs(Islands.LIST) do
		if isl.id == resolved then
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

local BOAT_ID_ALIASES: { [string]: string } = {
	grand_brigade = "iron_galleon",
	cannon_galleon = "striker_cutter",
	sentinel_speedboat = "tarot_clipper",
}

function Islands.getBoatTier(boatId: string): BoatTier
	local resolved = BOAT_ID_ALIASES[boatId] or boatId
	for _, b in ipairs(Islands.BOAT_TIERS) do
		if b.id == resolved then
			return b
		end
	end
	return Islands.BOAT_TIERS[1]
end

return Islands
