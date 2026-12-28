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

local ARCHETYPE_PROFILES: { [string]: {
	behaviors: { string },
	ranges: { number },
	radii: { number },
	dmgTweaks: { number },
	cdTweaks: { number },
	enTweaks: { number },
	guardBreaks: { boolean },
	durations: { number? },
} } = {
	quake = {
		behaviors = { "LinearDash", "ZoneDomain", "PiercingBeam", "GrabSlam", "LinearDash", "GiantFinisher" },
		ranges = { 54, 70, 120, 52, 68, 100 }, radii = { 16, 28, 18, 24, 18, 38 },
		dmgTweaks = { 1.04, 1.02, 1.00, 1.04, 0.96, 1.05 }, cdTweaks = { 1.04, 1.02, 1.00, 1.02, 0.98, 1.04 }, enTweaks = { 1.02, 1.02, 1.00, 1.02, 0.98, 1.04 },
		guardBreaks = { true, true, true, true, false, true }, durations = { 0.25, 4.2, 0.38, 0.38, 0.28, 0.50 },
	},
	human = {
		behaviors = { "LinearDash", "GrabSlam", "ZoneDomain", "LinearDash", "ToggleTransform", "GiantFinisher" },
		ranges = { 48, 46, 62, 58, 26, 86 }, radii = { 12, 20, 22, 14, 24, 34 },
		dmgTweaks = { 1.00, 1.02, 0.98, 1.02, 1.00, 1.02 }, cdTweaks = { 0.98, 1.00, 1.00, 1.00, 1.00, 1.00 }, enTweaks = { 0.98, 1.00, 1.00, 1.00, 1.00, 1.00 },
		guardBreaks = { false, true, false, false, false, true }, durations = { 0.24, 0.34, 3.5, 0.26, 0.35, 0.44 },
	},
	golden_giant = {
		behaviors = { "Projectile", "ZoneDomain", "PiercingBeam", "LinearDash", "ToggleTransform", "GiantFinisher" },
		ranges = { 84, 68, 118, 56, 28, 96 }, radii = { 14, 26, 16, 15, 26, 36 },
		dmgTweaks = { 1.02, 1.02, 1.02, 1.00, 1.00, 1.03 }, cdTweaks = { 1.00, 1.02, 1.02, 1.00, 1.00, 1.02 }, enTweaks = { 1.00, 1.02, 1.00, 1.00, 1.00, 1.02 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 0.20, 4.0, 0.36, 0.28, 0.38, 0.46 },
	},
	gigant = {
		behaviors = { "LinearDash", "Projectile", "ZoneDomain", "ToggleTransform", "LinearDash", "GiantFinisher" },
		ranges = { 50, 92, 74, 32, 60, 102 }, radii = { 16, 18, 28, 24, 18, 40 },
		dmgTweaks = { 1.03, 1.00, 1.02, 1.02, 0.98, 1.04 }, cdTweaks = { 1.03, 1.00, 1.03, 1.02, 1.00, 1.04 }, enTweaks = { 1.02, 1.00, 1.02, 1.02, 0.98, 1.03 },
		guardBreaks = { true, false, true, false, true, true }, durations = { 0.28, 0.22, 4.0, 0.36, 0.30, 0.50 },
	},
	love = {
		behaviors = { "Projectile", "GrabSlam", "PiercingBeam", "ZoneDomain", "FlightChannel", "ZoneDomain" },
		ranges = { 104, 52, 112, 68, 160, 88 }, radii = { 10, 16, 14, 24, 8, 30 },
		dmgTweaks = { 0.98, 1.00, 1.02, 0.98, 0.94, 1.00 }, cdTweaks = { 0.96, 1.00, 1.00, 1.00, 0.96, 1.00 }, enTweaks = { 0.96, 1.00, 1.00, 0.98, 0.96, 1.00 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 0.16, 0.30, 0.34, 4.2, 0, 4.5 },
	},
	castle = {
		behaviors = { "Projectile", "GrabSlam", "Projectile", "CounterShield", "LinearDash", "GiantFinisher" },
		ranges = { 108, 48, 114, 20, 56, 108 }, radii = { 14, 22, 16, 18, 16, 36 },
		dmgTweaks = { 1.02, 1.00, 1.03, 0.92, 1.00, 1.04 }, cdTweaks = { 1.02, 1.02, 1.02, 0.96, 1.00, 1.04 }, enTweaks = { 1.02, 1.02, 1.02, 0.95, 1.00, 1.03 },
		guardBreaks = { false, true, true, false, true, true }, durations = { 0.18, 0.36, 0.22, 0.85, 0.30, 0.48 },
	},
	shell = {
		behaviors = { "Projectile", "CounterShield", "ZoneDomain", "CounterShield", "LinearDash", "GrabSlam" },
		ranges = { 96, 18, 66, 22, 62, 74 }, radii = { 12, 16, 22, 20, 14, 28 },
		dmgTweaks = { 1.00, 0.95, 1.00, 0.96, 0.98, 1.02 }, cdTweaks = { 1.00, 0.96, 1.00, 0.98, 0.96, 1.00 }, enTweaks = { 0.98, 0.94, 1.00, 0.96, 0.96, 1.00 },
		guardBreaks = { false, false, false, false, false, true }, durations = { 0.18, 0.80, 4.0, 0.90, 0.28, 0.40 },
	},
	egg = {
		behaviors = { "Projectile", "LinearDash", "LinearDash", "ToggleTransform", "LinearDash", "GiantFinisher" },
		ranges = { 90, 62, 58, 24, 70, 92 }, radii = { 10, 12, 13, 20, 12, 32 },
		dmgTweaks = { 0.98, 1.00, 1.02, 1.00, 0.96, 1.02 }, cdTweaks = { 0.96, 0.98, 0.98, 1.00, 0.96, 1.00 }, enTweaks = { 0.96, 0.98, 0.98, 1.00, 0.96, 1.00 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 0.14, 0.24, 0.26, 0.34, 0.24, 0.44 },
	},
	string = {
		behaviors = { "PiercingBeam", "LinearDash", "ZoneDomain", "PiercingBeam", "FlightChannel", "ZoneDomain" },
		ranges = { 112, 72, 82, 122, 166, 98 }, radii = { 10, 12, 24, 15, 8, 32 },
		dmgTweaks = { 1.00, 1.02, 1.00, 1.04, 0.95, 1.03 }, cdTweaks = { 0.98, 1.00, 1.00, 1.02, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, false, true, false, true }, durations = { 0.24, 0.26, 4.2, 0.38, 0, 4.8 },
	},
	mushroom = {
		behaviors = { "ZoneDomain", "Projectile", "ZoneDomain", "CounterShield", "LinearDash", "GiantFinisher" },
		ranges = { 72, 96, 80, 26, 62, 90 }, radii = { 18, 14, 26, 22, 14, 36 },
		dmgTweaks = { 0.98, 1.00, 1.02, 0.96, 0.96, 1.03 }, cdTweaks = { 0.98, 1.00, 1.02, 0.98, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 0.96, 0.96, 1.00 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 3.5, 0.18, 4.5, 0.85, 0.26, 0.46 },
	},
	chocolate = {
		behaviors = { "GrabSlam", "Projectile", "ZoneDomain", "CounterShield", "LinearDash", "ZoneDomain" },
		ranges = { 54, 98, 76, 22, 66, 94 }, radii = { 16, 14, 24, 18, 14, 34 },
		dmgTweaks = { 1.02, 1.00, 1.02, 0.94, 0.98, 1.02 }, cdTweaks = { 1.00, 1.00, 1.02, 0.98, 0.96, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 0.96, 0.96, 1.00 },
		guardBreaks = { true, false, false, false, false, true }, durations = { 0.30, 0.18, 4.4, 0.80, 0.28, 4.6 },
	},
	biscuit = {
		behaviors = { "CounterShield", "LinearDash", "PiercingBeam", "ZoneDomain", "LinearDash", "GiantFinisher" },
		ranges = { 18, 60, 98, 72, 64, 90 }, radii = { 16, 14, 12, 26, 16, 32 },
		dmgTweaks = { 0.95, 1.02, 1.00, 1.02, 1.00, 1.03 }, cdTweaks = { 0.96, 1.00, 1.00, 1.02, 0.98, 1.02 }, enTweaks = { 0.94, 1.00, 1.00, 1.00, 0.98, 1.02 },
		guardBreaks = { false, true, false, true, true, true }, durations = { 0.85, 0.26, 0.32, 4.5, 0.26, 0.44 },
	},
	passion = {
		behaviors = { "LinearDash", "PiercingBeam", "LinearDash", "ZoneDomain", "SureHitTeleport", "GiantFinisher" },
		ranges = { 62, 108, 74, 68, 86, 94 }, radii = { 12, 13, 14, 22, 14, 34 },
		dmgTweaks = { 1.02, 1.00, 1.03, 1.00, 0.96, 1.03 }, cdTweaks = { 0.98, 1.00, 1.00, 1.00, 0.98, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.00, 0.98, 1.02 },
		guardBreaks = { false, true, false, false, true, true }, durations = { 0.24, 0.32, 0.26, 3.8, 0.16, 0.45 },
	},
	phoenix = {
		behaviors = { "Projectile", "ZoneDomain", "LinearDash", "ToggleTransform", "FlightChannel", "GiantFinisher" },
		ranges = { 104, 64, 72, 26, 188, 104 }, radii = { 12, 24, 14, 24, 8, 36 },
		dmgTweaks = { 1.00, 0.98, 1.02, 1.00, 0.94, 1.04 }, cdTweaks = { 0.98, 1.00, 0.98, 1.00, 0.94, 1.02 }, enTweaks = { 0.98, 0.98, 0.98, 1.00, 0.94, 1.02 },
		guardBreaks = { false, false, false, false, false, true }, durations = { 0.16, 3.8, 0.26, 0.36, 0, 0.46 },
	},
	allosaurus = {
		behaviors = { "GrabSlam", "LinearDash", "ZoneDomain", "ToggleTransform", "LinearDash", "GrabSlam" },
		ranges = { 50, 68, 66, 26, 76, 62 }, radii = { 14, 16, 22, 24, 14, 30 },
		dmgTweaks = { 1.03, 1.02, 1.00, 1.02, 1.00, 1.04 }, cdTweaks = { 1.00, 1.00, 1.00, 1.02, 0.96, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.96, 1.02 },
		guardBreaks = { false, true, false, false, false, true }, durations = { 0.30, 0.26, 3.6, 0.35, 0.24, 0.44 },
	},
	gate = {
		behaviors = { "LinearDash", "SureHitTeleport", "ZoneDomain", "SureHitTeleport", "SureHitTeleport", "SureHitTeleport" },
		ranges = { 70, 95, 110, 115, 130, 130 }, radii = { 12, 16, 24, 16, 14, 28 },
		dmgTweaks = { 1.00, 1.02, 0.98, 1.02, 0.92, 1.04 }, cdTweaks = { 0.98, 1.00, 1.00, 1.00, 0.95, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.00, 0.95, 1.02 },
		guardBreaks = { false, true, false, true, true, true }, durations = { 0.22, 0.15, 4.5, 0.15, 0.15, 0.18 },
	},
	pteranodon = {
		behaviors = { "Projectile", "PiercingBeam", "LinearDash", "ToggleTransform", "FlightChannel", "GiantFinisher" },
		ranges = { 102, 114, 78, 26, 178, 98 }, radii = { 12, 14, 16, 22, 8, 34 },
		dmgTweaks = { 1.00, 1.02, 1.03, 1.00, 0.95, 1.03 }, cdTweaks = { 0.98, 1.00, 1.00, 1.00, 0.95, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.00, 0.95, 1.02 },
		guardBreaks = { false, true, true, false, false, true }, durations = { 0.16, 0.34, 0.28, 0.34, 0, 0.45 },
	},
	brachiosaurus = {
		behaviors = { "GrabSlam", "PiercingBeam", "ZoneDomain", "ToggleTransform", "LinearDash", "GiantFinisher" },
		ranges = { 54, 118, 70, 30, 64, 98 }, radii = { 18, 16, 26, 26, 18, 38 },
		dmgTweaks = { 1.04, 1.02, 1.02, 1.02, 1.00, 1.05 }, cdTweaks = { 1.02, 1.02, 1.02, 1.02, 1.00, 1.04 }, enTweaks = { 1.02, 1.02, 1.02, 1.02, 1.00, 1.04 },
		guardBreaks = { true, true, false, false, true, true }, durations = { 0.34, 0.38, 4.0, 0.38, 0.30, 0.48 },
	},
	lightning = {
		behaviors = { "PiercingBeam", "Projectile", "ZoneDomain", "ZoneDomain", "FlightChannel", "GiantFinisher" },
		ranges = { 126, 110, 88, 92, 198, 112 }, radii = { 12, 16, 24, 28, 8, 38 },
		dmgTweaks = { 1.03, 1.02, 1.02, 1.00, 0.94, 1.05 }, cdTweaks = { 1.00, 1.00, 1.00, 1.02, 0.92, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.92, 1.02 },
		guardBreaks = { true, false, true, false, false, true }, durations = { 0.30, 0.16, 3.8, 4.5, 0, 0.46 },
	},
	ocean = {
		behaviors = { "PiercingBeam", "GrabSlam", "ZoneDomain", "ZoneDomain", "LinearDash", "GiantFinisher" },
		ranges = { 112, 58, 82, 88, 76, 108 }, radii = { 14, 20, 26, 30, 16, 40 },
		dmgTweaks = { 1.00, 1.02, 1.02, 1.00, 0.98, 1.04 }, cdTweaks = { 1.00, 1.00, 1.02, 1.02, 0.96, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.96, 1.02 },
		guardBreaks = { false, true, false, true, false, true }, durations = { 0.34, 0.32, 4.4, 5.0, 0.28, 0.48 },
	},
	pulse_paw = {
		behaviors = { "Projectile", "ZoneDomain", "SureHitTeleport", "GrabSlam", "SureHitTeleport", "GiantFinisher" },
		ranges = { 106, 74, 88, 56, 104, 106 }, radii = { 14, 24, 16, 22, 16, 36 },
		dmgTweaks = { 1.02, 1.00, 0.98, 1.04, 0.96, 1.04 }, cdTweaks = { 1.00, 1.00, 0.98, 1.02, 0.96, 1.02 }, enTweaks = { 1.00, 1.00, 0.98, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, false, true, true, true }, durations = { 0.16, 4.0, 0.15, 0.34, 0.16, 0.46 },
	},
	gas = {
		behaviors = { "Projectile", "CounterShield", "ZoneDomain", "ToggleTransform", "FlightChannel", "ZoneDomain" },
		ranges = { 102, 20, 84, 28, 160, 96 }, radii = { 13, 18, 28, 24, 8, 36 },
		dmgTweaks = { 1.00, 0.95, 1.02, 1.00, 0.94, 1.03 }, cdTweaks = { 0.98, 0.96, 1.00, 1.02, 0.96, 1.02 }, enTweaks = { 0.98, 0.96, 1.00, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 0.18, 0.80, 4.6, 0.38, 0, 5.0 },
	},
	gravity = {
		behaviors = { "GrabSlam", "ZoneDomain", "Projectile", "ZoneDomain", "FlightChannel", "GiantFinisher" },
		ranges = { 82, 86, 118, 96, 155, 110 }, radii = { 18, 28, 16, 32, 8, 40 },
		dmgTweaks = { 1.02, 1.00, 1.03, 1.02, 0.95, 1.05 }, cdTweaks = { 1.00, 1.00, 1.02, 1.02, 0.96, 1.04 }, enTweaks = { 1.00, 1.00, 1.02, 1.02, 0.96, 1.04 },
		guardBreaks = { true, false, true, true, false, true }, durations = { 0.36, 4.2, 0.24, 4.8, 0, 0.52 },
	},
	mammoth = {
		behaviors = { "LinearDash", "GrabSlam", "LinearDash", "ToggleTransform", "LinearDash", "GiantFinisher" },
		ranges = { 56, 54, 78, 30, 82, 96 }, radii = { 16, 22, 18, 28, 20, 40 },
		dmgTweaks = { 1.04, 1.04, 1.02, 1.02, 1.00, 1.05 }, cdTweaks = { 1.02, 1.02, 1.00, 1.02, 0.98, 1.04 }, enTweaks = { 1.02, 1.02, 1.00, 1.02, 0.98, 1.04 },
		guardBreaks = { true, true, true, false, true, true }, durations = { 0.30, 0.36, 0.32, 0.40, 0.34, 0.50 },
	},
	dough = {
		behaviors = { "Projectile", "GrabSlam", "PiercingBeam", "ZoneDomain", "LinearDash", "GrabSlam" },
		ranges = { 98, 56, 110, 74, 86, 68 }, radii = { 13, 20, 14, 24, 16, 34 },
		dmgTweaks = { 1.02, 1.04, 1.03, 1.02, 1.00, 1.05 }, cdTweaks = { 0.98, 1.00, 1.00, 1.00, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.00, 0.96, 1.02 },
		guardBreaks = { false, true, true, false, false, true }, durations = { 0.16, 0.34, 0.34, 4.0, 0.28, 0.46 },
	},
	shadow = {
		behaviors = { "LinearDash", "ZoneDomain", "Projectile", "ZoneDomain", "FlightChannel", "GiantFinisher" },
		ranges = { 66, 78, 108, 84, 165, 102 }, radii = { 14, 26, 14, 28, 8, 36 },
		dmgTweaks = { 1.00, 1.02, 1.02, 1.02, 0.94, 1.04 }, cdTweaks = { 0.98, 1.00, 1.00, 1.02, 0.95, 1.02 }, enTweaks = { 0.98, 1.00, 1.00, 1.02, 0.95, 1.02 },
		guardBreaks = { false, false, false, true, false, true }, durations = { 0.26, 4.4, 0.20, 4.8, 0, 0.48 },
	},
	venom = {
		behaviors = { "Projectile", "Projectile", "ZoneDomain", "ToggleTransform", "FlightChannel", "ZoneDomain" },
		ranges = { 104, 108, 86, 30, 158, 104 }, radii = { 12, 14, 28, 26, 8, 36 },
		dmgTweaks = { 1.00, 1.02, 1.04, 1.02, 0.95, 1.05 }, cdTweaks = { 0.98, 1.00, 1.02, 1.02, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 1.02, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, true, false, false, true }, durations = { 0.16, 0.18, 4.8, 0.40, 0, 5.2 },
	},
	magnet = {
		behaviors = { "GrabSlam", "ZoneDomain", "LinearDash", "ZoneDomain", "LinearDash", "PiercingBeam" },
		ranges = { 62, 78, 72, 82, 74, 136 }, radii = { 16, 26, 16, 28, 14, 20 },
		dmgTweaks = { 1.02, 1.00, 1.03, 1.02, 0.98, 1.06 }, cdTweaks = { 1.00, 1.00, 1.00, 1.02, 0.98, 1.04 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.98, 1.04 },
		guardBreaks = { true, false, true, true, false, true }, durations = { 0.32, 4.2, 0.28, 4.6, 0.28, 0.44 },
	},
	surge_field = {
		behaviors = { "PiercingBeam", "ZoneDomain", "ZoneDomain", "LinearDash", "SureHitTeleport", "GiantFinisher" },
		ranges = { 108, 220, 260, 74, 260, 128 }, radii = { 12, 95, 110, 14, 16, 36 },
		dmgTweaks = { 1.02, 1.00, 1.04, 1.02, 0.98, 1.05 }, cdTweaks = { 0.98, 1.00, 1.02, 1.00, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 1.02, 1.00, 0.96, 1.02 },
		guardBreaks = { false, false, true, false, true, true }, durations = { 0.28, 5.5, 6.0, 0.26, 0.16, 0.46 },
	},
	forest = {
		behaviors = { "PiercingBeam", "ZoneDomain", "Projectile", "ToggleTransform", "FlightChannel", "ZoneDomain" },
		ranges = { 106, 84, 98, 30, 168, 108 }, radii = { 14, 28, 14, 28, 8, 40 },
		dmgTweaks = { 1.00, 1.02, 1.02, 1.02, 0.94, 1.04 }, cdTweaks = { 1.00, 1.02, 1.00, 1.02, 0.95, 1.02 }, enTweaks = { 1.00, 1.02, 1.00, 1.02, 0.95, 1.02 },
		guardBreaks = { false, true, false, false, false, true }, durations = { 0.30, 4.6, 0.20, 0.40, 0, 5.2 },
	},
	nightmare = {
		behaviors = { "GrabSlam", "PiercingBeam", "ZoneDomain", "ZoneDomain", "FlightChannel", "GiantFinisher" },
		ranges = { 62, 114, 82, 92, 170, 104 }, radii = { 14, 14, 26, 30, 8, 38 },
		dmgTweaks = { 1.02, 1.02, 1.00, 1.02, 0.94, 1.05 }, cdTweaks = { 1.00, 1.00, 1.00, 1.02, 0.95, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.95, 1.02 },
		guardBreaks = { false, true, false, true, false, true }, durations = { 0.30, 0.36, 4.4, 5.0, 0, 0.48 },
	},
	spirit = {
		behaviors = { "Projectile", "ZoneDomain", "PiercingBeam", "GrabSlam", "FlightChannel", "GiantFinisher" },
		ranges = { 108, 78, 122, 60, 174, 110 }, radii = { 13, 24, 15, 22, 8, 38 },
		dmgTweaks = { 1.02, 1.00, 1.04, 1.02, 0.95, 1.05 }, cdTweaks = { 1.00, 1.00, 1.02, 1.00, 0.95, 1.02 }, enTweaks = { 1.00, 1.00, 1.02, 1.00, 0.95, 1.02 },
		guardBreaks = { false, false, true, true, false, true }, durations = { 0.16, 4.2, 0.36, 0.34, 0, 0.48 },
	},
	leopard = {
		behaviors = { "LinearDash", "LinearDash", "GrabSlam", "ToggleTransform", "SureHitTeleport", "GiantFinisher" },
		ranges = { 76, 82, 58, 28, 92, 92 }, radii = { 12, 14, 20, 24, 14, 34 },
		dmgTweaks = { 1.04, 1.04, 1.03, 1.02, 0.98, 1.05 }, cdTweaks = { 0.98, 0.98, 1.00, 1.00, 0.94, 1.02 }, enTweaks = { 0.98, 0.98, 1.00, 1.00, 0.94, 1.02 },
		guardBreaks = { false, true, true, false, true, true }, durations = { 0.22, 0.24, 0.32, 0.35, 0.14, 0.44 },
	},
	blue_dragon = {
		behaviors = { "PiercingBeam", "GrabSlam", "ZoneDomain", "ToggleTransform", "FlightChannel", "GiantFinisher" },
		ranges = { 132, 70, 96, 36, 185, 118 }, radii = { 16, 24, 30, 32, 8, 42 },
		dmgTweaks = { 1.05, 1.04, 1.03, 1.02, 0.96, 1.06 }, cdTweaks = { 1.00, 1.00, 1.02, 1.02, 0.95, 1.04 }, enTweaks = { 1.00, 1.00, 1.02, 1.02, 0.95, 1.04 },
		guardBreaks = { true, true, true, false, false, true }, durations = { 0.36, 0.36, 4.6, 0.42, 0, 0.50 },
	},
	chronos_fruit_preview = {
		behaviors = { "LinearDash", "ZoneDomain", "CounterShield", "ZoneDomain", "SureHitTeleport", "GiantFinisher" },
		ranges = { 70, 86, 22, 92, 112, 108 }, radii = { 12, 26, 18, 30, 16, 36 },
		dmgTweaks = { 1.02, 1.02, 0.96, 1.02, 0.96, 1.04 }, cdTweaks = { 0.98, 1.00, 0.96, 1.02, 0.96, 1.02 }, enTweaks = { 0.98, 1.00, 0.96, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, false, true, true, true }, durations = { 0.24, 4.5, 0.85, 5.0, 0.15, 0.46 },
	},
	celestial_preview = {
		behaviors = { "PiercingBeam", "ZoneDomain", "Projectile", "ZoneDomain", "FlightChannel", "GiantFinisher" },
		ranges = { 130, 82, 114, 96, 195, 118 }, radii = { 14, 24, 15, 30, 8, 40 },
		dmgTweaks = { 1.03, 1.00, 1.03, 1.02, 0.95, 1.05 }, cdTweaks = { 1.00, 1.00, 1.00, 1.02, 0.94, 1.02 }, enTweaks = { 1.00, 1.00, 1.00, 1.02, 0.94, 1.02 },
		guardBreaks = { true, false, false, true, false, true }, durations = { 0.34, 4.2, 0.18, 4.8, 0, 0.48 },
	},
	sea_serpent_preview = {
		behaviors = { "GrabSlam", "PiercingBeam", "ZoneDomain", "ToggleTransform", "LinearDash", "GiantFinisher" },
		ranges = { 62, 122, 90, 34, 88, 114 }, radii = { 18, 16, 28, 30, 18, 40 },
		dmgTweaks = { 1.03, 1.03, 1.02, 1.02, 1.00, 1.05 }, cdTweaks = { 1.00, 1.00, 1.02, 1.02, 0.96, 1.04 }, enTweaks = { 1.00, 1.00, 1.02, 1.02, 0.96, 1.04 },
		guardBreaks = { true, true, false, false, true, true }, durations = { 0.32, 0.38, 4.6, 0.40, 0.28, 0.50 },
	},
	nine_tail_fox_preview = {
		behaviors = { "Projectile", "LinearDash", "PiercingBeam", "ToggleTransform", "SureHitTeleport", "GiantFinisher" },
		ranges = { 108, 76, 118, 32, 102, 108 }, radii = { 13, 14, 15, 28, 16, 38 },
		dmgTweaks = { 1.02, 1.02, 1.03, 1.02, 0.96, 1.05 }, cdTweaks = { 0.98, 0.98, 1.00, 1.02, 0.96, 1.02 }, enTweaks = { 0.98, 0.98, 1.00, 1.02, 0.96, 1.02 },
		guardBreaks = { false, false, true, false, true, true }, durations = { 0.16, 0.24, 0.34, 0.38, 0.15, 0.48 },
	},
	void_monarch_preview = {
		behaviors = { "PiercingBeam", "GrabSlam", "ZoneDomain", "CounterShield", "FlightChannel", "GiantFinisher" },
		ranges = { 126, 68, 92, 24, 190, 116 }, radii = { 15, 22, 30, 22, 8, 42 },
		dmgTweaks = { 1.04, 1.03, 1.02, 0.96, 0.95, 1.06 }, cdTweaks = { 1.00, 1.00, 1.02, 0.98, 0.94, 1.04 }, enTweaks = { 1.00, 1.00, 1.02, 0.98, 0.94, 1.04 },
		guardBreaks = { true, true, true, false, false, true }, durations = { 0.34, 0.34, 4.8, 0.85, 0, 0.52 },
	},
}

local SKILL_KEYS = { "Z", "X", "C", "V", "F", "G" }
local BASE_ENERGY = { 24, 34, 48, 60, 42, 85 }
local BASE_CD = { 4.5, 6.5, 9.0, 12.0, 8.5, 18.0 }
local BASE_DMG = { 1.65, 2.05, 2.45, 2.85, 1.80, 3.90 }
local BASE_WINDUP = { 0.12, 0.10, 0.20, 0.18, 0.12, 0.55 }
local APEX_MASTERY = Types.MASTERY_UNLOCKS.Apex

local function buildSkillSpecs(row: Row): { [string]: Types.SkillSpec }
	local prof = ARCHETYPE_PROFILES[row.id]
	local cdMult = Types.RARITY_CD_MULT[row.rarity] or 1.0
	local enMult = Types.RARITY_ENERGY_MULT[row.rarity] or 1.0
	local specs: { [string]: Types.SkillSpec } = {}
	for i, k in ipairs(SKILL_KEYS) do
		local behavior = (if prof then prof.behaviors[i] else "Projectile") :: Types.SkillBehaviorType
		local range = if prof then prof.ranges[i] else 80
		local radius = if prof then prof.radii[i] else 16
		local dmgTweak = if prof then prof.dmgTweaks[i] else 1.0
		local cdTweak = if prof then prof.cdTweaks[i] else 1.0
		local enTweak = if prof then prof.enTweaks[i] else 1.0
		local guardBreak = if prof then prof.guardBreaks[i] else (k == "C" or k == "V" or k == "G")
		local duration = if prof then prof.durations[i] else 0.30
		specs[k] = {
			behavior = behavior,
			energy = math.max(8, math.floor(BASE_ENERGY[i] * enMult * enTweak + 0.5)),
			cd = math.floor((BASE_CD[i] * cdMult * cdTweak) * 100 + 0.5) / 100,
			dmgMult = math.floor((BASE_DMG[i] * dmgTweak) * 100 + 0.5) / 100,
			range = range,
			radius = radius,
			duration = duration,
			windup = BASE_WINDUP[i],
			guardBreak = guardBreak,
			vfxPreset = row.id .. "_" .. behavior .. "_" .. k,
			masteryReq = (APEX_MASTERY :: any)[k] or 10,
		}
	end
	return specs
end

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
		skillSpecs = buildSkillSpecs(row),
	})
end

return out
