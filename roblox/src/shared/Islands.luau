--!strict
-- First Sea Master Archipelago: #0 Tarot Sanctuary + #1..#20 Progression Islands (Lv 1 -> Lv 1,850)
-- + #21..#26 Vaulted Timed Phenomena (20-Day Master Clock) + 14-Vessel Naval Catalog

export type IslandShape = "CrescentLagoon" | "ChainedIslets" | "JaggedPeninsula" | "SplitGorge" | "RingAtoll" | "FloatingArchipelago"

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
Islands.PIER_DECK_Y = 6.5
Islands.TOTAL_PERMANENT = 21 -- #0..#20

local NavalVesselRegistry = require(script.Parent:WaitForChild("NavalVesselRegistry"))

-- 14-Vessel Niche Naval Catalog (projected from NavalVesselRegistry; 9 Sea 1 + 5 Sea 2-3 Horizon)
Islands.BOAT_TIERS = {} :: { BoatTier }
for _, v in ipairs(NavalVesselRegistry.ALL) do
	table.insert(Islands.BOAT_TIERS, NavalVesselRegistry.toBoatTier(v))
end

-- 21 Permanent First Sea Islands (#0 Center Safe Hub + #1..#20 Progression Islands)
Islands.LIST = {
	-- #0 Peaceful Center Hub (NOT Starter Spawn!)
	{
		index = 0,
		id = "tarot_sanctuary",
		name = "Tarot Sanctuary",
		minLevel = 0,
		maxLevel = 0,
		center = Vector3.new(0, 0, 0),
		radius = 135,
		shape = "CrescentLagoon",
		hasCaves = false,
		isSafeZone = true,
		bossPathway = nil,
		bossName = nil,
		fakeWallSecret = nil,
		sanctuaryId = nil,
		topColor = Color3.fromRGB(212, 206, 194),
		shoreColor = Color3.fromRGB(206, 190, 152),
		topMaterial = Enum.Material.Marble,
		accentColor = Color3.fromRGB(216, 184, 108),
		gravityMult = 1.0,
		seed = 100,
	},
	-- #1 True Level 1 Starter Spawn (Lv 1-25)
	{
		index = 1,
		id = "north_docks",
		name = "North Docks",
		minLevel = 1,
		maxLevel = 25,
		center = Vector3.new(-7500, 0, 4000),
		radius = 115,
		shape = "ChainedIslets",
		hasCaves = false,
		isSafeZone = true,
		bossPathway = "Seer of Fog",
		bossName = "Inspector Gray",
		fakeWallSecret = "Starter Sword Seller (Cutlass, Katana, Flintlock)",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 86, 96),
		shoreColor = Color3.fromRGB(156, 148, 128),
		topMaterial = Enum.Material.Cobblestone,
		accentColor = Color3.fromRGB(186, 196, 204),
		gravityMult = 0.85,
		seed = 101,
	},
	-- #2 Seagull Lighthouse — Consolidated First-Sea Pathway & Apothecary Sanctum (Lv 25-55)
	{
		index = 2,
		id = "seagull_lighthouse",
		name = "Seagull Lighthouse",
		minLevel = 25,
		maxLevel = 55,
		center = Vector3.new(-3500, 0, 6400),
		radius = 118,
		shape = "JaggedPeninsula",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Iron Orator",
		bossName = "Warden Marrow",
		fakeWallSecret = "Seagull Lighthouse Sanctum & Tower Stair Air Step Teacher (10,000 V|)",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(72, 126, 72),
		shoreColor = Color3.fromRGB(198, 180, 136),
		topMaterial = Enum.Material.Grass,
		accentColor = Color3.fromRGB(212, 174, 82),
		gravityMult = 1.0,
		seed = 102,
	},
	-- #3 (Lv 55-95)
	{
		index = 3,
		id = "iron_foundry",
		name = "Iron Foundry",
		minLevel = 55,
		maxLevel = 95,
		center = Vector3.new(3850, 0, 6050),
		radius = 118,
		shape = "ChainedIslets",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Forge Savant",
		bossName = "Foundry Savant Overseer",
		fakeWallSecret = "Fake Boiler Wall: Pipe, Gauntlets & Flash Step Teacher",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(68, 64, 66),
		shoreColor = Color3.fromRGB(54, 50, 52),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(198, 148, 62),
		gravityMult = 1.0,
		seed = 103,
	},
	-- #4 (Lv 95-145)
	{
		index = 4,
		id = "whisper_marsh",
		name = "Whisper Marsh",
		minLevel = 95,
		maxLevel = 145,
		center = Vector3.new(7300, 0, 2100),
		radius = 122,
		shape = "SplitGorge",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Verdant Matron",
		bossName = "Briar Matron",
		fakeWallSecret = "Fake Root Wall: Combat Style Alcove & Bound Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 92, 62),
		shoreColor = Color3.fromRGB(84, 72, 56),
		topMaterial = Enum.Material.LeafyGrass,
		accentColor = Color3.fromRGB(132, 188, 158),
		gravityMult = 1.0,
		seed = 104,
	},
	-- #5 (Lv 145-205) [HAS CAVES]
	{
		index = 5,
		id = "compass_atoll",
		name = "Compass Atoll",
		minLevel = 145,
		maxLevel = 205,
		center = Vector3.new(5600, 0, -5200),
		radius = 126,
		shape = "RingAtoll",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Ivory Scholar",
		bossName = "Dean Cole",
		fakeWallSecret = "Fake Library Wall: Foresight Master (750k V|) & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(208, 198, 172),
		shoreColor = Color3.fromRGB(174, 146, 88),
		topMaterial = Enum.Material.Marble,
		accentColor = Color3.fromRGB(194, 154, 48),
		gravityMult = 1.0,
		seed = 105,
	},
	-- #6 (Lv 205-275)
	{
		index = 6,
		id = "wrecked_galley",
		name = "Wrecked Galley",
		minLevel = 205,
		maxLevel = 275,
		center = Vector3.new(-3400, 0, -6700),
		radius = 115,
		shape = "ChainedIslets",
		hasCaves = false,
		isSafeZone = true,
		bossPathway = "Gilded Miser",
		bossName = "Chef Brann",
		fakeWallSecret = "Fake Galley Wall: Tier-1 Style Master & Dual-Blade Seller",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(112, 78, 52),
		shoreColor = Color3.fromRGB(178, 160, 124),
		topMaterial = Enum.Material.WoodPlanks,
		accentColor = Color3.fromRGB(212, 178, 54),
		gravityMult = 1.0,
		seed = 106,
	},
	-- #7 (Lv 275-355) [HAS CAVES]
	{
		index = 7,
		id = "white_sand_dunes",
		name = "White Sand Dunes",
		minLevel = 275,
		maxLevel = 355,
		center = Vector3.new(-11900, 0, -3100),
		radius = 132,
		shape = "SplitGorge",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Mirage Dancer",
		bossName = "Emir Khamsin",
		fakeWallSecret = "Fake Sandstone Mural: Secret Sword Seller & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(214, 190, 144),
		shoreColor = Color3.fromRGB(202, 172, 118),
		topMaterial = Enum.Material.Sand,
		accentColor = Color3.fromRGB(214, 148, 88),
		gravityMult = 0.78,
		seed = 107,
	},
	-- #8 (Lv 355-440)
	{
		index = 8,
		id = "stonewall_fort",
		name = "Stonewall Fort",
		minLevel = 355,
		maxLevel = 440,
		center = Vector3.new(-11200, 0, 7500),
		radius = 128,
		shape = "JaggedPeninsula",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Law Arbiter",
		bossName = "High Disciplinary Paladin",
		fakeWallSecret = "Master Sword Seller (Dual-Headed Blade)",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(92, 98, 114),
		shoreColor = Color3.fromRGB(68, 72, 82),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(214, 162, 42),
		gravityMult = 1.15,
		seed = 108,
	},
	-- #9 (Lv 440-530)
	{
		index = 9,
		id = "hanging_woods",
		name = "Hanging Woods",
		minLevel = 440,
		maxLevel = 530,
		center = Vector3.new(-1800, 0, 12800),
		radius = 124,
		shape = "FloatingArchipelago",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Thorn Penitent",
		bossName = "Chief Briar",
		fakeWallSecret = "Fake Bark Wall: Combat Style Alcove & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(58, 88, 58),
		shoreColor = Color3.fromRGB(72, 54, 42),
		topMaterial = Enum.Material.LeafyGrass,
		accentColor = Color3.fromRGB(196, 58, 58),
		gravityMult = 0.9,
		seed = 109,
	},
	-- #10 (Lv 530-625)
	{
		index = 10,
		id = "puppet_stage_isle",
		name = "Puppet Stage Isle",
		minLevel = 530,
		maxLevel = 625,
		center = Vector3.new(9500, 0, 9700),
		radius = 130,
		shape = "SplitGorge",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Fate Spinner",
		bossName = "Master Ren",
		fakeWallSecret = "Fake Curtain: Secret Blade Seller & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(88, 42, 54),
		shoreColor = Color3.fromRGB(58, 50, 64),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(204, 208, 214),
		gravityMult = 1.0,
		seed = 110,
	},
	-- #11 (Lv 625-725) [HAS CAVES]
	{
		index = 11,
		id = "stone_turtle_isle",
		name = "Stone Turtle Isle",
		minLevel = 625,
		maxLevel = 725,
		center = Vector3.new(13900, 0, 1300),
		radius = 134,
		shape = "RingAtoll",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Arcane Hermit",
		bossName = "Constellation Sage",
		fakeWallSecret = "Fake Carapace Wall: Bisento Seller & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 90, 82),
		shoreColor = Color3.fromRGB(60, 68, 64),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(74, 178, 212),
		gravityMult = 0.85,
		seed = 111,
	},
	-- #12 (Lv 725-830)
	{
		index = 12,
		id = "storm_cathedral",
		name = "Storm Cathedral",
		minLevel = 725,
		maxLevel = 830,
		center = Vector3.new(11900, 0, -9000),
		radius = 132,
		shape = "ChainedIslets",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Tempest Sovereign",
		bossName = "Bishop Vance",
		fakeWallSecret = nil,
		sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 60, 82),
		shoreColor = Color3.fromRGB(38, 46, 64),
		topMaterial = Enum.Material.Basalt,
		accentColor = Color3.fromRGB(42, 112, 168),
		gravityMult = 0.92,
		seed = 112,
	},
	-- #13 (Lv 830-940) [HAS CAVES]
	{
		index = 13,
		id = "ash_crater_isle",
		name = "Ash Crater Isle",
		minLevel = 830,
		maxLevel = 940,
		center = Vector3.new(2000, 0, -14100),
		radius = 136,
		shape = "RingAtoll",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "War Marshal",
		bossName = "Marshal Kane",
		fakeWallSecret = "Fake Basalt Wall: Obsidian Greatsword & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(58, 40, 38),
		shoreColor = Color3.fromRGB(42, 32, 32),
		topMaterial = Enum.Material.Basalt,
		accentColor = Color3.fromRGB(192, 38, 48),
		gravityMult = 1.0,
		seed = 113,
	},
	-- #14 (Lv 940-1,055) [HAS CAVES]
	{
		index = 14,
		id = "crystal_glacier",
		name = "Crystal Glacier",
		minLevel = 940,
		maxLevel = 1055,
		center = Vector3.new(-9250, 0, -11900),
		radius = 132,
		shape = "SplitGorge",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Waking Dreamer",
		bossName = "Lucid Glacier Architect",
		fakeWallSecret = "Fake Frost Wall: Secret Frost Blade & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(168, 204, 217),
		shoreColor = Color3.fromRGB(132, 176, 210),
		topMaterial = Enum.Material.Ice,
		accentColor = Color3.fromRGB(184, 164, 198),
		gravityMult = 1.0,
		seed = 114,
	},
	-- #15 (Lv 1,055-1,175) [HAS CAVES]
	{
		index = 15,
		id = "red_moon_reef",
		name = "Red Moon Reef",
		minLevel = 1055,
		maxLevel = 1175,
		center = Vector3.new(-20200, 0, -5700),
		radius = 136,
		shape = "CrescentLagoon",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Crimson Lunar",
		bossName = "Countess Carmilla",
		fakeWallSecret = "Fake Coral Wall: Secret Rapier Seller & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(78, 34, 46),
		shoreColor = Color3.fromRGB(118, 50, 64),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(208, 42, 78),
		gravityMult = 1.0,
		seed = 115,
	},
	-- #16 (Lv 1,175-1,300)
	{
		index = 16,
		id = "skyfall_trench",
		name = "Skyfall Trench",
		minLevel = 1175,
		maxLevel = 1300,
		center = Vector3.new(-16300, 0, 13600),
		radius = 130,
		shape = "SplitGorge",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Rift Walker",
		bossName = "Navigator Clara",
		fakeWallSecret = nil,
		sanctuaryId = nil,
		topColor = Color3.fromRGB(48, 38, 72),
		shoreColor = Color3.fromRGB(64, 54, 96),
		topMaterial = Enum.Material.Slate,
		accentColor = Color3.fromRGB(42, 202, 180),
		gravityMult = 0.85,
		seed = 116,
	},
	-- #17 (Lv 1,300-1,430)
	{
		index = 17,
		id = "iron_lock_prison",
		name = "Iron Lock Prison",
		minLevel = 1300,
		maxLevel = 1430,
		center = Vector3.new(5700, 0, 20200),
		radius = 136,
		shape = "JaggedPeninsula",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Soul Broker",
		bossName = "Warden Grant",
		fakeWallSecret = "Warden Seller (Eclipse Katana & Shadow-Reaper Claws)",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(44, 48, 58),
		shoreColor = Color3.fromRGB(34, 36, 44),
		topMaterial = Enum.Material.Basalt,
		accentColor = Color3.fromRGB(42, 196, 174),
		gravityMult = 1.2,
		seed = 117,
	},
	-- #18 (Lv 1,430-1,565)
	{
		index = 18,
		id = "sky_pagodas",
		name = "Sky Pagodas",
		minLevel = 1430,
		maxLevel = 1565,
		center = Vector3.new(21100, 0, 7000),
		radius = 142,
		shape = "ChainedIslets",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Dusk Colossus",
		bossName = "Blade Master Kenji",
		fakeWallSecret = "Fake Waterfall Curtain: Mythical Pagoda Tri-Blade, Dragonsteel Blade & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(52, 112, 74),
		shoreColor = Color3.fromRGB(90, 80, 70),
		topMaterial = Enum.Material.Grass,
		accentColor = Color3.fromRGB(214, 122, 42),
		gravityMult = 1.0,
		seed = 118,
	},
	-- #19 (Lv 1,565-1,705) [HAS CAVES]
	{
		index = 19,
		id = "glow_trench_isle",
		name = "Glow Trench Isle",
		minLevel = 1565,
		maxLevel = 1705,
		center = Vector3.new(18000, 0, -15000),
		radius = 140,
		shape = "RingAtoll",
		hasCaves = true,
		isSafeZone = false,
		bossPathway = "Shadow Sovereign",
		bossName = "True Umbral Monarch",
		fakeWallSecret = "Fake Mycelium Wall: Secret Martial Master & Relic Lore Plaque",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(36, 30, 54),
		shoreColor = Color3.fromRGB(28, 22, 40),
		topMaterial = Enum.Material.Basalt,
		accentColor = Color3.fromRGB(192, 152, 216),
		gravityMult = 0.95,
		seed = 119,
	},
	-- #20 (Lv 1,705-1,850)
	{
		index = 20,
		id = "starlight_throne",
		name = "Starlight Throne",
		minLevel = 1705,
		maxLevel = 1850,
		center = Vector3.new(0, 0, -23800),
		radius = 155,
		shape = "FloatingArchipelago",
		hasCaves = false,
		isSafeZone = false,
		bossPathway = "Star Magistrate",
		bossName = "Timekeeper Leo & High Scribe Liam",
		fakeWallSecret = "Fake Astral Pillar: Second-Sea Awakening & Race V2 Preview Chamber",
		sanctuaryId = nil,
		topColor = Color3.fromRGB(206, 202, 214),
		shoreColor = Color3.fromRGB(158, 146, 180),
		topMaterial = Enum.Material.Marble,
		accentColor = Color3.fromRGB(214, 158, 42),
		gravityMult = 0.82,
		seed = 120,
	},
} :: { IslandDef }

-- 6 Vaulted Timed Phenomena (#21..#26) — Locked in ServerStorage.VaultedPhenomena when closed!
Islands.PHENOMENA = {
	{
		index = 21,
		id = "floating_market",
		name = "Floating Market",
		center = Vector3.new(0, 0, 30000),
		radius = 110,
		activeDays = { 0, 5, 10, 15 },
		isSafeZone = true,
		specialNpc = "Market Auctioneer (Verits & Tarots)",
		accentColor = Color3.fromRGB(212, 178, 54),
		desc = "Every 5 Days (Days 0, 5, 10, 15): Safe-Zone Verit & Tarot Auctions.",
	},
	{
		index = 22,
		id = "sunken_graveyard",
		name = "Sunken Graveyard",
		center = Vector3.new(-35000, 0, -35000),
		radius = 135,
		activeDays = { 2 },
		isSafeZone = false,
		specialNpc = "PATHWAY ERASER NPC",
		accentColor = Color3.fromRGB(82, 176, 132),
		desc = "Day 2 (Extreme NW Rim): Ghost-ship Tarot chests & Pathway Eraser NPC.",
	},
	{
		index = 23,
		id = "boiling_salt_flats",
		name = "Boiling Salt Flats",
		center = Vector3.new(0, 0, 44000),
		radius = 140,
		activeDays = { 7 },
		isSafeZone = false,
		specialNpc = "Salt-Flat Tarot Crystal Vents",
		accentColor = Color3.fromRGB(214, 158, 86),
		desc = "Day 7 (Far South Rim): Gravity-inverting steam pillars & Tarot crystal vents.",
	},
	{
		index = 24,
		id = "sunken_sea_ribs",
		name = "Sunken Sea Ribs",
		center = Vector3.new(35500, 0, 35500),
		radius = 145,
		activeDays = { 12 },
		isSafeZone = false,
		specialNpc = "HERB ERASER NPC",
		accentColor = Color3.fromRGB(204, 68, 88),
		desc = "Day 12 (Extreme SE Rim): Zero-G crimson orbs, Tarot marrow nodes & Herb Eraser NPC.",
	},
	{
		index = 25,
		id = "northern_ice_ribbon",
		name = "Northern Ice Ribbon",
		center = Vector3.new(33000, 0, -33000),
		radius = 135,
		activeDays = { 17 },
		isSafeZone = false,
		specialNpc = "Northern Sky-Highway Crystals",
		accentColor = Color3.fromRGB(86, 206, 186),
		desc = "Day 17 (Far NE Rim): Twisted frost sky-highway & high-altitude Tarot caches.",
	},
	{
		index = 26,
		id = "grand_clock_isle",
		name = "Grand Clock Isle",
		center = Vector3.new(-36500, 0, 36500),
		radius = 150,
		activeDays = { 4, 9, 14, 19 },
		isSafeZone = false,
		specialNpc = "Grand Clock Apex Vault",
		accentColor = Color3.fromRGB(214, 186, 98),
		desc = "48h/27h Apex Event snapped to quiet Days 4/9/14/19: 1,200-stud rising clocktower.",
	},
} :: { PhenomenonDef }

Islands.ISLAND_SIZE_MULTIPLIER = 5
for _, isl in ipairs(Islands.LIST) do
	isl.radius = isl.radius * Islands.ISLAND_SIZE_MULTIPLIER
end
for _, ph in ipairs(Islands.PHENOMENA) do
	ph.radius = ph.radius * Islands.ISLAND_SIZE_MULTIPLIER
end

function Islands.getDockPosition(isl: IslandDef): Vector3
	local toCenter = Vector3.new(-isl.center.X, 0, -isl.center.Z)
	local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, -1)
	return isl.center + dir * (isl.radius + 8) + Vector3.new(0, 6.5, 0)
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
	local resolved = if id == "windmill_terrace" then "seagull_lighthouse" else id
	for _, isl in ipairs(Islands.LIST) do
		if isl.id == resolved then return isl end
	end
	return nil
end

function Islands.getByIndex(idx: number): IslandDef?
	for _, isl in ipairs(Islands.LIST) do
		if isl.index == idx then return isl end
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
	local resolved = NavalVesselRegistry.resolveId(boatId)
	for _, b in ipairs(Islands.BOAT_TIERS) do
		if b.id == resolved then return b end
	end
	return Islands.BOAT_TIERS[1]
end

return Islands
