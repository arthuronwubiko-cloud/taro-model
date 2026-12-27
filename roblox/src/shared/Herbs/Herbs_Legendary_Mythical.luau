--!strict
-- Batch 4 & 5: 22 Legendary (1.0M-2.4M V| | 1,500-2,250 R$) + 12 Core Mythical (2x Prices: 5.0M-10.0M V| | 2,500-5,000 R$)
-- + 5 Locked Second-Sea Mythical Previews (#97, #99, #107, #108, #109)

local Types = require(script.Parent:WaitForChild("SpiritHerbTypes"))

type Row = {
	num: string, id: string, name: string, rarity: Types.HerbRarity, family: Types.HerbFamily,
	m1Style: Types.M1Style, hits: number, v: number, r: number, col: Color3, mob: Types.MobilityType,
	spd: number?, dom: number?, preview: boolean?, moves: { string },
}

local RAW: { Row } = {
	-- === 22 LEGENDARY SPIRIT HERBS (1.0M - 2.4M V| | 1,500 - 2,250 R$) ===
	{ num = "#45", id = "quake", name = "Quake Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1000000, r = 1500, col = Color3.fromRGB(204, 212, 217), mob = "None",
		moves = { "Quake Fist", "Quake Punch", "Quake Wave", "Heavy Breaker", "Sea Quake", "Air-Crack Leap", "Dual Tsunami Shatter" } },
	{ num = "#10", id = "human", name = "Colossus Beast Herb", rarity = "Legendary", family = "Beast", m1Style = "BeastPaw", hits = 6, v = 1100000, r = 1550, col = Color3.fromRGB(212, 188, 162), mob = "None",
		moves = { "Awakened Palm", "Heavy Stance Slam", "Sharp Focus Scan", "Martial Flurry", "Giant Form", "Guard Roll", "Colossus Smash" } },
	{ num = "#15", id = "golden_giant", name = "Golden Giant Herb", rarity = "Legendary", family = "Beast", m1Style = "BeastPaw", hits = 5, v = 1200000, r = 1600, col = Color3.fromRGB(214, 188, 62), mob = "None",
		moves = { "Golden Palm", "Impact Ring", "Sky Shock", "Light Burst", "Golden Giant Transform", "Giant Leap", "Sovereign Palm Shockwave" } },
	{ num = "#60", id = "gigant", name = "Titan Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1250000, r = 1625, col = Color3.fromRGB(198, 142, 92), mob = "None",
		moves = { "Colossus Fist", "Titan Clap", "Boulder Hurl", "Seismic Footstep", "Giant Awakening", "Titan Vault", "Mountain-Shatter Slam" } },
	{ num = "#41", id = "love", name = "Charm Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 1300000, r = 1650, col = Color3.fromRGB(214, 92, 162), mob = "Flight", spd = 160,
		moves = { "Charm Strike", "Heart Bolt", "Dash Pull", "Drawing Gaze", "Allied Echo", "Winged Glide", "Stone Gaze Lock" } },
	{ num = "#94", id = "castle", name = "Fortress Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1350000, r = 1700, col = Color3.fromRGB(142, 134, 128), mob = "None",
		moves = { "Turret Fist", "Cannon Volley", "Drawbridge Slam", "Battlement Barrage", "Citadel Form", "Tank Treads", "Citadel Artillery" } },
	{ num = "#105", id = "shell", name = "Shell Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1400000, r = 1725, col = Color3.fromRGB(186, 206, 214), mob = "None",
		moves = { "Pearl Knuckle", "Pearl Cannon", "Aegis Shell", "Crushing Wave", "Deep-Sea Armor", "Shell Jet", "Deep-Breaker Shell" } },
	{ num = "#101", id = "egg", name = "Rebirth Egg Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 1450000, r = 1750, col = Color3.fromRGB(214, 202, 132), mob = "None",
		moves = { "Amber Whip", "Shell Crack", "Duelist Thrust", "Rapid Flurry", "Crested Knight Form", "Feather Vault", "Golden Rebirth Nova" } },
	{ num = "#30", id = "string", name = "Thread Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 1500000, r = 1800, col = Color3.fromRGB(212, 214, 217), mob = "Flight", spd = 166,
		moves = { "Razor Thread", "Heated Shot", "Sky Thread Path", "Pale Weave", "Sky Judgment", "Cloud Thread Swing", "Iron Cage Burst" } },
	{ num = "#103", id = "mushroom", name = "Spore Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1550000, r = 1825, col = Color3.fromRGB(182, 72, 212), mob = "None",
		moves = { "Spore Palm", "Root Burst", "Toxic Cap", "Fungal Eruption", "Glow Sanctuary", "Cap Bounce", "Colossal Spore Bloom" } },
	{ num = "#104", id = "chocolate", name = "Cocoa Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1600000, r = 1850, col = Color3.fromRGB(112, 62, 38), mob = "None",
		moves = { "Cocoa Slam", "Warm Snare", "Truffle Barrage", "Molten Wave", "Cocoa Fortress", "Sweet Surge", "Boiling Cocoa Flood" } },
	{ num = "#102", id = "biscuit", name = "Crisp Armor Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 1700000, r = 1900, col = Color3.fromRGB(212, 178, 118), mob = "None",
		moves = { "Shield Slash", "Crust Guard", "Heavy Roll", "Honey Blade", "Clay Guard Army", "Dash Crash", "Endless Guard Legion" } },
	{ num = "#98", id = "passion", name = "Ardor Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 1750000, r = 1925, col = Color3.fromRGB(214, 58, 98), mob = "None",
		moves = { "Ardor Strike", "Fervor Wave", "Flame Surge", "Crescendo Rush", "Blazing Spirit", "Ardor Blitz", "Crimson Flare Nova" } },
	{ num = "#16", id = "phoenix", name = "Phoenix Herb (#3 Speed)", rarity = "Legendary", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 1800000, r = 1950, col = Color3.fromRGB(48, 198, 216), mob = "Flight", spd = 188,
		moves = { "Blue-Flame Talon", "Flare Cannon", "Mending Flames", "Fast Kick", "Phoenix Beast Form", "Swift Flight (#3 Speed)", "Blue Bird Supernova" } },
	{ num = "#1", id = "allosaurus", name = "Allosaurus Prime Beast Herb", rarity = "Legendary", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 1850000, r = 2000, col = Color3.fromRGB(148, 72, 58), mob = "None",
		moves = { "Predator Talon", "Apex Bite", "Tail Whip Cleave", "Deep Roar", "Allosaurus Beast Form", "Raptor Lunge", "Primeval Maul" } },
	{ num = "#32", id = "gate", name = "Gate Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 1900000, r = 2050, col = Color3.fromRGB(72, 204, 216), mob = "DomainTeleport", dom = 130,
		moves = { "Gate Jab", "Portal Dash", "Parallel Escape", "Saved Gate Warp", "Rift Opening", "Air-Gate Step", "Instant Leap (Sure-Hit 95-130)" } },
	{ num = "#3", id = "pteranodon", name = "Skywing Prime Beast Herb", rarity = "Legendary", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 1950000, r = 2075, col = Color3.fromRGB(72, 52, 68), mob = "Flight", spd = 178,
		moves = { "Sky-Talon Slash", "Beak Snap", "Wing-Blade Gale", "Flame Divebomb", "Skywing Beast Form", "Ancient Wing Flight", "Flaming Wings Crash" } },
	{ num = "#2", id = "brachiosaurus", name = "Longneck Prime Beast Herb", rarity = "Legendary", family = "Beast", m1Style = "BeastPaw", hits = 5, v = 2050000, r = 2100, col = Color3.fromRGB(198, 178, 82), mob = "None",
		moves = { "Colossus Stomp", "High Drop", "Beam Barrage", "Coil Crush", "Longneck Beast Form", "Quake Charge", "Primeval Crash" } },
	{ num = "#68", id = "lightning", name = "Lightning Herb (#2 Speed)", rarity = "Legendary", family = "Elemental", m1Style = "ElementalSpear", hits = 6, v = 2100000, r = 2150, col = Color3.fromRGB(72, 204, 216), mob = "Flight", spd = 198,
		moves = { "Thunder Spear", "Sky Judgment", "Storm Beast", "Thunderball Burst", "Thunderstorm", "Electric Flash (#2 Speed)", "Storm Sphere" } },
	{ num = "#100", id = "ocean", name = "Ocean Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 5, v = 2250000, r = 2175, col = Color3.fromRGB(22, 132, 212), mob = "WaterWalk",
		moves = { "Tidal Palm", "Riptide Lance", "Whirlpool Pull", "Deep Wave", "Ocean Domain", "Crest Surf", "Great Deluge" } },
	{ num = "#38", id = "pulse_paw", name = "Pulse Paw Herb", rarity = "Legendary", family = "Special", m1Style = "Martial", hits = 6, v = 2300000, r = 2200, col = Color3.fromRGB(214, 188, 202), mob = "None",
		moves = { "Pad Strike", "Shock Pulse", "Pulse Barrage", "Self Repel", "Heavy Pressure", "Paw Warp", "Giant Air Shock" } },
	{ num = "#74", id = "gas", name = "Vapor Herb", rarity = "Legendary", family = "Elemental", m1Style = "ElementalSword", hits = 5, v = 2400000, r = 2250, col = Color3.fromRGB(192, 132, 214), mob = "Flight", spd = 160,
		moves = { "Blue Vapor Sword", "Blast Pods", "Vapor Cloak", "Airless Zone", "Cloud Giant Form", "Vapor Flight", "Thick Fog Burst" } },

	-- === 12 CORE MYTHICAL SPIRIT HERBS (2X PRICES: 5.0M - 10.0M V| | 2,500 - 5,000 R$) ===
	{ num = "#52", id = "gravity", name = "Gravity Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 5, v = 5000000, r = 2500, col = Color3.fromRGB(132, 62, 212), mob = "Flight", spd = 155,
		moves = { "Gravity Crush", "Heavy Push", "Orbit Ring", "Meteor Pitch", "Meteor Shower", "Floating Boulder", "Weight Collapse" } },
	{ num = "#4", id = "mammoth", name = "Mammoth Prime Beast Herb", rarity = "Mythical", family = "Beast", m1Style = "BeastPaw", hits = 5, v = 5400000, r = 2700, col = Color3.fromRGB(142, 96, 62), mob = "None",
		moves = { "Ivory Paw Slam", "Tusk Cutter", "Heavy Punt", "Tusk Rush", "Mammoth Beast Transform", "Stampede", "Frost-Age Crash" } },
	{ num = "#56", id = "dough", name = "Dough Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 5600000, r = 2800, col = Color3.fromRGB(214, 208, 198), mob = "None",
		moves = { "Dough Fist", "Scorched Dough", "Sticky Dough", "Carved Dough", "Rapid Dough Barrage", "Rolling Wheel", "Heavy Dough Slam" } },
	{ num = "#35", id = "shadow", name = "Shadow Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 5800000, r = 2900, col = Color3.fromRGB(72, 32, 118), mob = "Flight", spd = 165,
		moves = { "Shadow Strike", "Dark Surge", "Shade Nest", "Raven Volley", "Shade Meter", "Shadow Flight", "Nightmare Host" } },
	{ num = "#42", id = "venom", name = "Venom Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 5, v = 6000000, r = 3000, col = Color3.fromRGB(168, 42, 212), mob = "Flight", spd = 158,
		moves = { "Venom Fang", "Poison Daggers", "Noxious Shot", "Toxic Fog", "Hydra Transform", "Viper Wrath", "Venom Judgment" } },
	{ num = "#39", id = "magnet", name = "Magnet Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 5, v = 6200000, r = 3100, col = Color3.fromRGB(198, 52, 68), mob = "None",
		moves = { "Scrap Fist", "Iron Gauntlet", "Magnetic Repel", "Bull Charge", "Assign Polarity", "Scrap Glide", "Iron Rail Cannon" } },
	{ num = "#40", id = "surge_field", name = "Surge Field Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 6400000, r = 3200, col = Color3.fromRGB(72, 204, 216), mob = "DomainTeleport", dom = 260,
		moves = { "Arc Cut", "Field Zone", "Levitate", "Echo Cut", "Pulse Rush", "Swap Step", "Chain Swap (Sure-Hit)" } },
	{ num = "#111", id = "forest", name = "Forest Herb", rarity = "Mythical", family = "Elemental", m1Style = "ElementalSpear", hits = 5, v = 6600000, r = 3300, col = Color3.fromRGB(58, 188, 82), mob = "Flight", spd = 168,
		moves = { "Root Spear", "Deep Woods", "Sap Drain", "Briar Barrage", "Woodland Colossus", "Bloom Lift Flight", "Ancient World-Forest" } },
	{ num = "#106", id = "nightmare", name = "Nightmare Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 6700000, r = 3400, col = Color3.fromRGB(98, 22, 138), mob = "Flight", spd = 170,
		moves = { "Dread Claw", "Sleep Lock", "Terror Spike", "Deep Fear", "Nightmare Realm", "Wraith Drift", "Long Eclipse" } },
	{ num = "#110", id = "spirit", name = "Spirit Herb", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 5, v = 6800000, r = 3500, col = Color3.fromRGB(214, 112, 152), mob = "Flight", spd = 174,
		moves = { "Spirit Palm", "Frost Pulse", "Sun Flare", "Storm Bolt", "Final Toll", "Sky-Spirit Flight", "Sovereign Soul Call" } },
	{ num = "#9", id = "leopard", name = "Leopard Mythic Beast Herb", rarity = "Mythical", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 9000000, r = 4200, col = Color3.fromRGB(214, 174, 58), mob = "None",
		moves = { "Apex Claw", "Point Burst", "Whirling Kick", "Afterimage Assault", "Leopard Hybrid Transform", "Body Flicker", "Hunter Roar" } },
	{ num = "#17", id = "blue_dragon", name = "Blue Dragon Herb", rarity = "Mythical", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 10000000, r = 5000, col = Color3.fromRGB(38, 182, 214), mob = "Flight", spd = 185,
		moves = { "Dragon Talon", "Heatwave Cannon", "Draconic Claw", "Scorching Downfall", "Blue Dragon Transform", "Flame-Cloud Flight", "Blazing Drum Dragon" } },

	-- === 5 SECOND-SEA MYTHICAL PREVIEWS (LOCKED TEASER CHAMBER ONLY) ===
	{ num = "#97", id = "chronos_fruit_preview", name = "Clockwork Time Herb (Second Sea Preview)", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 8500000, r = 4000, col = Color3.fromRGB(212, 175, 55), mob = "None", preview = true,
		moves = { "Clock Strike", "Epoch Leap", "Paradox Seal", "Stasis Field", "Century Rift", "Time Skip", "Eternity Collapse" } },
	{ num = "#99", id = "celestial_preview", name = "Starlight Halo Herb (Second Sea Preview)", rarity = "Mythical", family = "Special", m1Style = "Martial", hits = 6, v = 8800000, r = 4100, col = Color3.fromRGB(214, 206, 168), mob = "Flight", spd = 195, preview = true,
		moves = { "Starlight Palm", "Solar Ray", "Halo Bind", "Radiant Barrage", "Sky Crown", "Star Ascent", "Firmament Judgment" } },
	{ num = "#107", id = "sea_serpent_preview", name = "Sea Serpent Herb (Second Sea Preview)", rarity = "Mythical", family = "Beast", m1Style = "BeastClaw", hits = 5, v = 9200000, r = 4400, col = Color3.fromRGB(22, 168, 212), mob = "WaterWalk", preview = true,
		moves = { "Deep Claw", "Trench Bite", "Ocean Roar", "Whirlpool Coil", "Sea Serpent Transform", "Ocean Breach", "Great Deluge" } },
	{ num = "#108", id = "nine_tail_fox_preview", name = "Nine-Tail Fox Herb (Second Sea Preview)", rarity = "Mythical", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 9600000, r = 4600, col = Color3.fromRGB(72, 198, 214), mob = "WaterWalk", preview = true,
		moves = { "Fox Claw", "Ember Charm", "Twin Tail Lash", "Fox Fire Pulse", "Fox Transform", "Wild Assault", "Nine-Tail Azure Blaze" } },
	{ num = "#109", id = "void_monarch_preview", name = "Void Monarch Herb (Second Sea Preview)", rarity = "Mythical", family = "Elemental", m1Style = "ElementalBigFist", hits = 5, v = 10000000, r = 5000, col = Color3.fromRGB(92, 32, 198), mob = "Flight", spd = 190, preview = true,
		moves = { "Void Fist", "Dark Horizon", "Null Core", "Rift Tear", "Shadow Form", "Void Rift Flight", "Cosmic Sweep" } },
}

local out: { Types.SpiritHerbDef } = {}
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
		accentColor = row.col:Lerp(Color3.fromRGB(214, 214, 214), 0.30),
		mobility = row.mob,
		flightSpeed = row.spd,
		domainRange = row.dom,
		secondSeaPreviewOnly = row.preview == true,
		masteryTier = "Apex",
		moves = Types.makeMoves(row.name, row.moves[1], row.moves[2], row.moves[3], row.moves[4], row.moves[5], row.moves[6], row.moves[7], tarotCost),
	})
end

return out
