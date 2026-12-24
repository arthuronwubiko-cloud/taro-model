--!strict
-- Batch 4 & 5: 22 Legendary (1.0M-2.4M V| | 1,500-2,250 R$) + 12 Core Mythical (2x Prices: 5.0M-10.0M V| | 2,500-5,000 R$)
-- + 5 Locked Second-Sea Mythical Previews (#97, #99, #107, #108, #109)

local Types = require(script.Parent:WaitForChild("DevilFruitTypes"))

type Row = {
	num: string, id: string, name: string, rarity: Types.FruitRarity, family: Types.FruitFamily,
	m1Style: Types.M1Style, hits: number, v: number, r: number, col: Color3, mob: Types.MobilityType,
	spd: number?, dom: number?, preview: boolean?, moves: { string },
}

local RAW: { Row } = {
	-- === 22 LEGENDARY FRUITS (1.0M - 2.4M V| | 1,500 - 2,250 R$) ===
	{ num = "#45", id = "tremor", name = "Tremor-Tremor (Quake)", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1000000, r = 1500, col = Color3.fromRGB(218, 232, 255), mob = "None",
		moves = { "Quake Fist", "Quake Punch", "Quake Wave", "Fatal Demolisher", "Sea Quake", "Air-Crack Leap", "Dual Tsunami Shatter" } },
	{ num = "#10", id = "human", name = "Human Zoan", rarity = "Legendary", family = "Zoan", m1Style = "ZoanPaw", hits = 6, v = 1100000, r = 1550, col = Color3.fromRGB(238, 198, 168), mob = "None",
		moves = { "Enlightened Palm", "Heavy Point Slam", "Brain Point Scan", "Kung-Fu Flurry", "Monster Point Form", "Guard Point Roll", "Colossus Monster Smash" } },
	{ num = "#15", id = "buddha", name = "Buddha (Mythical Zoan)", rarity = "Legendary", family = "Zoan", m1Style = "ZoanPaw", hits = 5, v = 1200000, r = 1600, col = Color3.fromRGB(255, 206, 62), mob = "None",
		moves = { "Golden Palm", "Impact", "Heavenly Impact", "Light of Annihilation", "Golden Buddha Transform", "Buddha Leap", "Sovereign Palm Shockwave" } },
	{ num = "#60", id = "gigant", name = "Gigant-Gigant", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1250000, r = 1625, col = Color3.fromRGB(198, 142, 92), mob = "None",
		moves = { "Colossus Fist", "Titan Clap", "Boulder Hurl", "Seismic Footstep", "Giant Awakening", "Titan Vault", "Mountain-Shatter Slam" } },
	{ num = "#41", id = "love", name = "Love-Love", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 1300000, r = 1650, col = Color3.fromRGB(255, 92, 168), mob = "Flight", spd = 160, tier = "Apex",
		moves = { "Heart Strike", "Heart Shot", "Cupid's Zip", "Irresistible Attraction", "Besto Friendo", "Flamingo Ride", "Mero-Mero Petrification" } },
	{ num = "#94", id = "castle", name = "Castle-Castle", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1350000, r = 1700, col = Color3.fromRGB(142, 134, 128), mob = "None",
		moves = { "Turret Fist", "Cannon Volley", "Drawbridge Slam", "Battlement Barrage", "Big Father Fortress", "Tank Treads", "Citadel Artillery" } },
	{ num = "#105", id = "shell", name = "Shell-Shell", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1400000, r = 1725, col = Color3.fromRGB(186, 212, 224), mob = "None",
		moves = { "Nacre Knuckle", "Pearl Cannon", "Aegis Shell", "Spiral Crush", "Deep-Sea Armor", "Shell Jet", "Kraken-Bane Shell" } },
	{ num = "#101", id = "egg", name = "Egg-Egg", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 1450000, r = 1750, col = Color3.fromRGB(255, 232, 132), mob = "None",
		moves = { "Yolk Whip", "Shell Crack", "Baron Fencing", "Vicomte Flurry", "Count Niwatori Form", "Feather Vault", "Golden Rebirth Nova" } },
	{ num = "#30", id = "string", name = "String-String (Spider)", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 1500000, r = 1800, col = Color3.fromRGB(242, 244, 252), mob = "Flight", spd = 166,
		moves = { "Razor Thread", "Overheated Shooter", "Spider Highway", "Eternal White", "Heavenly Punishment", "Sky-Cloud String Swing", "Birdcage Annihilation" } },
	{ num = "#103", id = "mushroom", name = "Mushroom-Mushroom", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1550000, r = 1825, col = Color3.fromRGB(182, 72, 218), mob = "None",
		moves = { "Spore Palm", "Mycelium Burst", "Toxic Cap", "Fungal Eruption", "Biolume Sanctuary", "Cap Bounce", "Colossal Spore Bloom" } },
	{ num = "#104", id = "chocolate", name = "Chocolate-Chocolate", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1600000, r = 1850, col = Color3.fromRGB(112, 62, 38), mob = "None",
		moves = { "Cocoa Slam", "Fondue Snare", "Truffle Barrage", "Molten Ganache", "Cacao Fortress", "Chocolate Wave", "Boiling Cocoa Flood" } },
	{ num = "#102", id = "biscuit", name = "Biscuit-Biscuit", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 1700000, r = 1900, col = Color3.fromRGB(218, 178, 118), mob = "None",
		moves = { "Pretzel Slash", "Biscuit Shield", "Roll Pretzel", "Honey Pretzel", "Biscuit Soldier Army", "Cracker Dash", "Infinite Biscuit Legion" } },
	{ num = "#98", id = "passion", name = "Passion-Passion", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 1750000, r = 1925, col = Color3.fromRGB(255, 58, 98), mob = "None",
		moves = { "Ardor Strike", "Fervor Wave", "Heartburn Surge", "Crescendo Rush", "Blazing Spirit", "Passion Blitz", "Crimson Devotion Nova" } },
	{ num = "#16", id = "phoenix", name = "Phoenix (Mythical Zoan · #3 Speed)", rarity = "Legendary", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 1800000, r = 1950, col = Color3.fromRGB(48, 212, 255), mob = "Flight", spd = 188,
		moves = { "Blue-Flame Talon", "Cannon", "Regeneration Flames", "Fast Kick", "Phoenix Beast Form", "Swift Flight (#3 Speed)", "Blue Bird Supernova" } },
	{ num = "#1", id = "allosaurus", name = "Allosaurus (Ancient Zoan)", rarity = "Legendary", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 1850000, r = 2000, col = Color3.fromRGB(148, 72, 58), mob = "None",
		moves = { "Predator Talon", "Apex Bite", "Tail Whip Cleave", "Jurassic Roar", "Allosaurus Beast Form", "Raptor Lunge", "Prehistoric Maul" } },
	{ num = "#32", id = "door", name = "Door-Door (Portal)", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 1900000, r = 2050, col = Color3.fromRGB(72, 224, 245), mob = "DomainTeleport", dom = 130,
		moves = { "Portal Jab", "Portal Dash", "Parallel Escape", "World Warp (Saved Door)", "Dimensional Rift", "Air-Door Step", "Quantum Leap (Sure-Hit 95-130)" } },
	{ num = "#3", id = "pteranodon", name = "Pteranodon (Ancient Zoan)", rarity = "Legendary", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 1950000, r = 2075, col = Color3.fromRGB(72, 52, 68), mob = "Flight", spd = 178,
		moves = { "Sky-Talon Slash", "Tempura Udon", "Wing-Blade Gale", "Flame Divebomb", "Pteranodon Beast Form", "Ancient Wing Flight", "Imperial Flaming Wings" } },
	{ num = "#2", id = "brachiosaurus", name = "Brachiosaurus (Ancient Zoan)", rarity = "Legendary", family = "Zoan", m1Style = "ZoanPaw", hits = 5, v = 2050000, r = 2100, col = Color3.fromRGB(198, 178, 82), mob = "None",
		moves = { "Colossus Stomp", "Brachio Bomber", "Laser Barrage", "Brachio Snakeus", "Brachiosaurus Beast Form", "Tectonic Charge", "Cretaceous Extinction" } },
	{ num = "#68", id = "lightning", name = "Lightning-Lightning (Rumble · #2 Speed)", rarity = "Legendary", family = "Logia", m1Style = "LogiaSpear", hits = 6, v = 2100000, r = 2150, col = Color3.fromRGB(72, 224, 255), mob = "Flight", spd = 198,
		moves = { "Thunder Spear", "Sky Judgement", "Lightning Beast", "Thunderball Destruction", "Thunderstorm", "Electric Flash (#2 Speed)", "Raigo Thunder Sphere" } },
	{ num = "#100", id = "ocean", name = "Ocean-Ocean", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 5, v = 2250000, r = 2175, col = Color3.fromRGB(22, 132, 218), mob = "WaterWalk",
		moves = { "Tidal Palm", "Riptide Lance", "Maelstrom Pull", "Abyssal Wave", "Poseidon Domain", "Crest Surf", "Great Deluge" } },
	{ num = "#38", id = "paw", name = "Paw-Paw (Pain)", rarity = "Legendary", family = "Paramecia", m1Style = "Martial", hits = 6, v = 2300000, r = 2200, col = Color3.fromRGB(255, 198, 212), mob = "None",
		moves = { "Pad Strike", "Heavy Pain", "Barrage", "Self Repel", "Torture", "Paw Warp", "Ursus Shock" } },
	{ num = "#74", id = "gas", name = "Gas-Gas", rarity = "Legendary", family = "Logia", m1Style = "LogiaSword", hits = 5, v = 2400000, r = 2250, col = Color3.fromRGB(192, 132, 255), mob = "Flight", spd = 160,
		moves = { "Blue Gas Sword", "Gastanet", "Gas Robe", "Karakuni (No Oxygen)", "Shinokuni Form", "Vapour Flight", "Suffocating Cataclysm" } },

	-- === 12 CORE MYTHICAL FRUITS (2X PRICES: 5.0M - 10.0M V| | 2,500 - 5,000 R$) ===
	{ num = "#52", id = "gravity", name = "Gravity-Gravity", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 5, v = 5000000, r = 2500, col = Color3.fromRGB(132, 62, 212), mob = "Flight", spd = 155,
		moves = { "Graviton Crush", "Gravity Push", "Gravity Orbit", "Meteor Pitch", "Meteor Shower", "Levitation Boulder", "Planetary Collapse" } },
	{ num = "#4", id = "mammoth", name = "Mammoth (Ancient Zoan)", rarity = "Mythical", family = "Zoan", m1Style = "ZoanPaw", hits = 5, v = 5400000, r = 2700, col = Color3.fromRGB(142, 96, 62), mob = "None",
		moves = { "Ivory Paw Slam", "Ancient Cutter", "True Prehistoric Punt", "Tusk Rush", "Mammoth Beast Transform", "Stampede", "Ice-Age Extinction" } },
	{ num = "#56", id = "mochi", name = "Mochi-Mochi (Dough)", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 5600000, r = 2800, col = Color3.fromRGB(248, 240, 224), mob = "None",
		moves = { "Mochi Fist", "Fried Dough", "Sticky Dough", "Carved Dough", "Restless Dough Barrage", "Roller Donut", "Buzz-Cut Mochi Slam" } },
	{ num = "#35", id = "shadow", name = "Shadow-Shadow", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 5800000, r = 2900, col = Color3.fromRGB(72, 32, 118), mob = "Flight", spd = 165,
		moves = { "Umbra Strike", "Somber Rebellion", "Shade Nest", "Corvus Torment", "Umbra Meter", "Shadow Flight", "Nightmare Shadow Asgard" } },
	{ num = "#42", id = "venom", name = "Venom-Venom", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 5, v = 6000000, r = 3000, col = Color3.fromRGB(168, 42, 218), mob = "Flight", spd = 158,
		moves = { "Venom Fang", "Poison Daggers", "Noxious Shot", "Toxic Fog", "Hydra Transformation", "Serpent's Wrath", "Venom Demon Judgment" } },
	{ num = "#39", id = "magnet", name = "Magnet-Magnet", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 5, v = 6200000, r = 3100, col = Color3.fromRGB(198, 52, 68), mob = "None",
		moves = { "Scrap Fist", "Punk Gibson", "Repel", "Punk Corna Dio", "Assign Polarity", "Scrap Glide", "Damned Punk Railgun" } },
	{ num = "#40", id = "scalpel", name = "Scalpel / Op-Op (Control)", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 6400000, r = 3200, col = Color3.fromRGB(72, 224, 255), mob = "DomainTeleport", dom = 260,
		moves = { "K-Room Slash", "ROOM (190-260 Studs)", "Levitate", "Echo Knife", "Gamma Rush", "Shambles Warp", "Chain-Shambles (Sure-Hit)" } },
	{ num = "#111", id = "woods", name = "Woods / Plant Logia (Mori Mori)", rarity = "Mythical", family = "Logia", m1Style = "LogiaSpear", hits = 5, v = 6600000, r = 3300, col = Color3.fromRGB(58, 188, 82), mob = "Flight", spd = 168,
		moves = { "Root Spear", "Forbidden Forest", "Nutrient Drain", "Briar Barrage", "Woodland Colossus", "Helicopter Flower Flight", "Primeval World-Forest" } },
	{ num = "#106", id = "nightmare", name = "Nightmare", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 6700000, r = 3400, col = Color3.fromRGB(98, 22, 138), mob = "Flight", spd = 170,
		moves = { "Dread Claw", "Sleep Paralysis", "Phobia Spike", "Abyssal Terror", "Nightmare Realm", "Wraith Drift", "Eternal Nightmare Eclipse" } },
	{ num = "#110", id = "soul", name = "Soul-Soul (Spirit)", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 5, v = 6800000, r = 3500, col = Color3.fromRGB(255, 112, 152), mob = "Flight", spd = 174,
		moves = { "Soul Palm", "Frostbite", "Wrath of Ra", "Wrath of Zeus", "End of Times", "Sky-Homie Flight", "Soul Pocus Sovereign" } },
	{ num = "#9", id = "leopard", name = "Leopard (Mythical Zoan)", rarity = "Mythical", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 9000000, r = 4200, col = Color3.fromRGB(245, 182, 58), mob = "None",
		moves = { "Apex Claw", "Finger Revolver", "Spiraling Kick", "Afterimage Assault", "Leopard Hybrid Transform", "Body Flicker", "Six-King Predator Roar" } },
	{ num = "#17", id = "azure_dragon", name = "Azure Dragon (Uo Uo: Seiryu)", rarity = "Mythical", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 10000000, r = 5000, col = Color3.fromRGB(38, 182, 238), mob = "Flight", spd = 185,
		moves = { "Dragon Talon", "Heatwave Cannon", "Draconic Claw", "Scorching Downfall", "Azure Dragon Transform", "Flame-Cloud Flight", "Flaming Drum Dragon" } },

	-- === 5 SECOND-SEA MYTHICAL PREVIEWS (LOCKED TEASER CHAMBER ONLY) ===
	{ num = "#97", id = "chronos_fruit_preview", name = "Time-Time (Second Sea Preview)", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 8500000, r = 4000, col = Color3.fromRGB(212, 175, 55), mob = "None", preview = true,
		moves = { "Chrono Strike", "Epoch Leap", "Paradox Seal", "Stasis Field", "Century Rift", "Time Skip", "Eternity Collapse" } },
	{ num = "#99", id = "celestial_preview", name = "Celestial (Second Sea Preview)", rarity = "Mythical", family = "Paramecia", m1Style = "Martial", hits = 6, v = 8800000, r = 4100, col = Color3.fromRGB(255, 240, 178), mob = "Flight", spd = 195, preview = true,
		moves = { "Astral Palm", "Solar Ray", "Halo Bind", "Seraphim Barrage", "Empyrean Crown", "Celestial Ascent", "Firmament Judgment" } },
	{ num = "#107", id = "leviathan_zoan_preview", name = "Leviathan Zoan (Second Sea Preview)", rarity = "Mythical", family = "Zoan", m1Style = "ZoanClaw", hits = 5, v = 9200000, r = 4400, col = Color3.fromRGB(22, 168, 212), mob = "WaterWalk", preview = true,
		moves = { "Abyssal Claw", "Hadal Bite", "Trench Roar", "Maelstrom Coil", "Leviathan Transform", "Ocean Breach", "Cataclysmic Deluge" } },
	{ num = "#108", id = "kitsune_preview", name = "Nine-Tails Kitsune (Second Sea Preview)", rarity = "Mythical", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 9600000, r = 4600, col = Color3.fromRGB(72, 198, 255), mob = "WaterWalk", preview = true,
		moves = { "Fox Claw", "Accursed Enchantment", "Tails of Burning Agony", "Fox Fire Disruption", "Kitsune Transform", "Wild Assault", "Nine-Tail Azure Inferno" } },
	{ num = "#109", id = "void_monarch_preview", name = "Void Monarch (Second Sea Preview)", rarity = "Mythical", family = "Logia", m1Style = "LogiaBigFist", hits = 5, v = 10000000, r = 5000, col = Color3.fromRGB(92, 32, 198), mob = "Flight", spd = 190, preview = true,
		moves = { "Void Fist", "Event Horizon", "Null Singularity", "Entropy Tear", "Abyssal Form", "Void Rift Flight", "Cosmic Erasure" } },
}

local out: { Types.DevilFruitDef } = {}
for _, row in ipairs(RAW) do
	local tarotCost = if row.rarity == "Mythical" then 4500 else 2800
	table.insert(out, {
		num = row.num,
		id = row.id,
		name = row.name,
		rarity = row.rarity,
		family = row.family,
		m1Style = row.m1Style,
		comboHits = row.hits,
		veritPrice = row.v,
		robuxPrice = row.r,
		color = row.col,
		accentColor = row.col:Lerp(Color3.new(1, 1, 1), 0.35),
		mobility = row.mob,
		flightSpeed = row.spd,
		domainRange = row.dom,
		secondSeaPreviewOnly = row.preview == true,
		masteryTier = "Apex",
		moves = Types.makeMoves(row.name, row.moves[1], row.moves[2], row.moves[3], row.moves[4], row.moves[5], row.moves[6], row.moves[7], tarotCost),
	})
end

return out
