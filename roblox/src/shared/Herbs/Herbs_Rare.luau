--!strict
-- Batch 3: 30 Rare Spirit Herbs (280k - 920k V| | 650 - 1,350 R$)
-- Includes Darkness #70 (strict 1-Herb Limit!), Passive Water-Walkers (Frost, Darkness, Snow, Magma), Light (#1 ~210 s/s), and Mirror Domain Teleport!

local Types = require(script.Parent:WaitForChild("SpiritHerbTypes"))

type Row = {
	num: string, id: string, name: string, family: Types.HerbFamily, m1Style: Types.M1Style,
	hits: number, v: number, r: number, col: Color3, mob: Types.MobilityType,
	spd: number?, dom: number?, tier: "Standard" | "Heavy" | "Apex", moves: { string },
}

local RAW: { Row } = {
	{ num = "#83", id = "chemical", name = "Acid Herb", family = "Special", m1Style = "Martial", hits = 5, v = 280000, r = 650, col = Color3.fromRGB(132, 208, 72), mob = "None", tier = "Standard",
		moves = { "Acid Jab", "Caustic Vial", "Brewed Mist", "Volatile Reaction", "Catalyst Dome", "Sludge Slide", "Meltdown Cloud" } },
	{ num = "#91", id = "soldier", name = "Guard Herb", family = "Special", m1Style = "Martial", hits = 5, v = 300000, r = 675, col = Color3.fromRGB(168, 174, 186), mob = "None", tier = "Heavy",
		moves = { "Iron Pike", "Phalanx Thrust", "Shield Wall", "Volley March", "Vanguard Charge", "Formation Dash", "Legion Siege" } },
	{ num = "#88", id = "bone", name = "Bone Herb", family = "Special", m1Style = "Martial", hits = 6, v = 330000, r = 700, col = Color3.fromRGB(212, 208, 198), mob = "None", tier = "Standard",
		moves = { "Marrow Slash", "Rib Cage Bind", "Spine Whip", "Bone Spikes", "Carapace Armor", "Bone Glide", "Graveyard Collapse" } },
	{ num = "#69", id = "frost", name = "Frost Herb", family = "Elemental", m1Style = "ElementalSword", hits = 5, v = 350000, r = 725, col = Color3.fromRGB(112, 198, 216), mob = "WaterWalk", tier = "Standard",
		moves = { "Frost Trident Blade", "Ice Spears", "Cold Surge", "Glacier Wing", "Glacial Epoch", "Frost Skate", "Deep Winter Freeze" } },
	{ num = "#89", id = "cake", name = "Cream Herb", family = "Special", m1Style = "Martial", hits = 5, v = 360000, r = 750, col = Color3.fromRGB(214, 186, 202), mob = "None", tier = "Heavy",
		moves = { "Frosting Palm", "Cream Trap", "Tiered Slam", "Sugar Barrage", "Pastry Fortress", "Icing Slide", "Grand Cake Giant" } },
	{ num = "#90", id = "serpent", name = "Serpent Beast Herb", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 380000, r = 775, col = Color3.fromRGB(72, 188, 118), mob = "None", tier = "Standard",
		moves = { "Fang Strike", "Venom Spit", "Coil Crush", "Scale Whip", "Serpent Hybrid Form", "Slither Blitz", "Great Viper Crush" } },
	{ num = "#87", id = "cloud", name = "Cloud Herb", family = "Special", m1Style = "Martial", hits = 5, v = 410000, r = 800, col = Color3.fromRGB(204, 210, 216), mob = "Flight", spd = 158, tier = "Standard",
		moves = { "Cloud Palm", "Sky Bolt", "Fog Bind", "Storm-Cloud Slam", "Sky Island", "Cloud Flight", "High-Sky Collapse" } },
	{ num = "#67", id = "sand", name = "Sand Herb", family = "Elemental", m1Style = "ElementalSpear", hits = 5, v = 420000, r = 825, col = Color3.fromRGB(212, 182, 118), mob = "Flight", spd = 150, tier = "Standard",
		moves = { "Desert Spear", "Dune Blade", "Sand Coffin", "Sand Cyclone", "Heavy Sandstorm", "Sand Drift Flight", "Desert Drain" } },
	{ num = "#86", id = "tidekin", name = "Tidekin Herb", family = "Special", m1Style = "Martial", hits = 6, v = 450000, r = 850, col = Color3.fromRGB(48, 152, 212), mob = "None", tier = "Standard",
		moves = { "Water Palm", "Water Shot", "Breaker Fist", "Ocean Current Throw", "Deep Drill", "Hydro Surge", "Rising Tsunami" } },
	{ num = "#85", id = "star", name = "Star Herb", family = "Special", m1Style = "Martial", hits = 5, v = 480000, r = 875, col = Color3.fromRGB(214, 198, 102), mob = "Flight", spd = 172, tier = "Standard",
		moves = { "Starlight Strike", "Shooting Star", "Constellation Ray", "Nova Pulse", "Astral Ring", "Comet Flight", "Supernova Collapse" } },
	{ num = "#70", id = "darkness", name = "Darkness Herb (1-Herb Limit)", family = "Elemental", m1Style = "ElementalBigFist", hits = 5, v = 500000, r = 900, col = Color3.fromRGB(46, 22, 68), mob = "WaterWalk", tier = "Heavy",
		moves = { "Darkness Fist", "Shadow Rocks", "Void Vortex", "Black Well", "Dark Burst", "Shadow Mist Step", "Deep Release" } },
	{ num = "#84", id = "justice", name = "Justice Herb", family = "Special", m1Style = "Martial", hits = 5, v = 520000, r = 925, col = Color3.fromRGB(214, 182, 52), mob = "None", tier = "Heavy",
		moves = { "Gavel Fist", "Decree Beam", "Scales of Balance", "Verdict Slam", "Sanctum Judgment", "Righteous Charge", "Final Verdict" } },
	{ num = "#53", id = "swim", name = "Dive Herb", family = "Special", m1Style = "Martial", hits = 6, v = 540000, r = 950, col = Color3.fromRGB(82, 192, 214), mob = "None", tier = "Standard",
		moves = { "Sweep Chop", "Stone Dive", "Splash Toss", "Stone Ripple", "Ground Undertow", "Earth Swim", "Quake Drop" } },
	{ num = "#57", id = "heat", name = "Heat Herb", family = "Special", m1Style = "Martial", hits = 5, v = 560000, r = 975, col = Color3.fromRGB(214, 92, 32), mob = "None", tier = "Heavy",
		moves = { "Scorch Palm", "Heat Wave", "Boiling Sea", "Molten Blade", "Furnace Aura", "Thermal Jet", "Solar Crucible" } },
	{ num = "#46", id = "straw", name = "Straw Herb", family = "Special", m1Style = "Martial", hits = 5, v = 590000, r = 1000, col = Color3.fromRGB(212, 186, 98), mob = "None", tier = "Standard",
		moves = { "Straw Nail", "Proxy Guard", "Straw Sword", "Tarot Draw", "Straw Giant", "Chaff Dash", "Reaper Straw Colossus" } },
	{ num = "#73", id = "snow", name = "Snow Herb", family = "Elemental", m1Style = "ElementalSword", hits = 6, v = 600000, r = 1025, col = Color3.fromRGB(206, 214, 217), mob = "WaterWalk", tier = "Standard",
		moves = { "Frost Saber", "Snow Bolts", "Igloo Dome", "Blizzard Gust", "Whiteout Freeze", "Snowdrift Slide", "Avalanche Winter" } },
	{ num = "#47", id = "tone", name = "Sound Herb", family = "Special", m1Style = "Martial", hits = 6, v = 620000, r = 1050, col = Color3.fromRGB(212, 132, 192), mob = "None", tier = "Standard",
		moves = { "Cymbal Strike", "Scratch Slash", "Boom Percussion", "Brass Blast", "Symphony Cage", "Tempo Slide", "Grand Brass Finale" } },
	{ num = "#59", id = "karma", name = "Fate Return Herb", family = "Special", m1Style = "Martial", hits = 5, v = 640000, r = 1075, col = Color3.fromRGB(178, 92, 212), mob = "None", tier = "Standard",
		moves = { "Reprisal Palm", "Return Debt", "Judgment Seal", "Equalizer Wave", "Mirror Fate", "Counter Shift", "Grand Reckoning" } },
	{ num = "#71", id = "light", name = "Light Herb (#1 Speed)", family = "Elemental", m1Style = "ElementalSword", hits = 6, v = 650000, r = 1100, col = Color3.fromRGB(216, 206, 108), mob = "Flight", spd = 210, tier = "Standard",
		moves = { "Light Blade", "Light Ray", "Light Barrage", "Reflection Kick", "Sky Beam Barrage", "Bright Flight (#1 Speed)", "Radiant Jewel Volley" } },
	{ num = "#55", id = "candy", name = "Candy Herb", family = "Special", m1Style = "Martial", hits = 5, v = 680000, r = 1125, col = Color3.fromRGB(214, 128, 178), mob = "None", tier = "Heavy",
		moves = { "Candy Cane Bash", "Sugar Shield", "Sugar Wave", "Caramel Snare", "Candy Wall", "Syrup Glide", "Giant Sugar Wave" } },
	{ num = "#36", id = "ghost", name = "Ghost Herb", family = "Special", m1Style = "Martial", hits = 5, v = 700000, r = 1150, col = Color3.fromRGB(168, 206, 214), mob = "Flight", spd = 148, tier = "Standard",
		moves = { "Spectral Palm", "Hollow Chill", "Wisp Pop", "Ghost Volley", "Astral Projection", "Spirit Flight", "Grand Wisp Blast" } },
	{ num = "#64B", id = "resurrection", name = "Revive Herb", family = "Special", m1Style = "Martial", hits = 6, v = 720000, r = 1175, col = Color3.fromRGB(112, 212, 198), mob = "None", tier = "Standard",
		moves = { "Cold Steel Slash", "Underworld Chill", "Soul Parade", "Spirit Detach", "Second-Life Revival", "Phantom Dash", "Winter Surge" } },
	{ num = "#18", id = "stretch", name = "Stretch Herb", family = "Special", m1Style = "Martial", hits = 6, v = 750000, r = 1200, col = Color3.fromRGB(214, 92, 108), mob = "None", tier = "Standard",
		moves = { "Snap Punch", "Rapid Punches", "Double Palm Launch", "Elastic Rush", "Overdrive Pulse", "Slingshot Launch", "Giant Sky-Fist" } },
	{ num = "#44", id = "diamond", name = "Diamond Herb", family = "Special", m1Style = "Martial", hits = 5, v = 780000, r = 1225, col = Color3.fromRGB(186, 212, 217), mob = "None", tier = "Heavy",
		moves = { "Faceted Fist", "Crystal Armor", "Gleaming Tackle", "Shard Slam", "Solar Flare", "Crystal Charge", "Prism Giant Crash" } },
	{ num = "#49", id = "barrier", name = "Shield Barrier Herb", family = "Special", m1Style = "Martial", hits = 5, v = 800000, r = 1250, col = Color3.fromRGB(98, 212, 168), mob = "None", tier = "Heavy",
		moves = { "Shield Knuckle", "Barrier Wall", "Surprise Push", "Barrier Box", "Barrier Towers", "Barrier Steps", "Barrier Crash" } },
	{ num = "#92", id = "age", name = "Years Herb", family = "Special", m1Style = "Martial", hits = 6, v = 810000, r = 1275, col = Color3.fromRGB(214, 148, 196), mob = "None", tier = "Standard",
		moves = { "Epoch Palm", "Altered Future", "Fading Strike", "Time-Wither Touch", "Youth Surge", "Future Stride", "Timeline Collapse" } },
	{ num = "#93", id = "hatching", name = "Hatchling Beast Herb", family = "Beast", m1Style = "BeastClaw", hits = 6, v = 830000, r = 1290, col = Color3.fromRGB(214, 192, 92), mob = "None", tier = "Standard",
		moves = { "Shell Claw", "Beak Barrage", "Gilded Molt", "Raptor Hatch", "Evolved Crest Form", "Feather Sprint", "Apex Hatchling" } },
	{ num = "#72", id = "magma", name = "Magma Herb", family = "Elemental", m1Style = "ElementalBigFist", hits = 5, v = 850000, r = 1300, col = Color3.fromRGB(214, 62, 22), mob = "WaterWalk", tier = "Heavy",
		moves = { "Magma Big Fist", "Magma Clap", "Lava Eruption", "Magma Hound", "Volcanic Floor", "Lava-Stone Walk", "Great Volcano Rain" } },
	{ num = "#95", id = "bullseye", name = "Target Mark Herb", family = "Special", m1Style = "Martial", hits = 6, v = 875000, r = 1325, col = Color3.fromRGB(214, 52, 62), mob = "None", tier = "Standard",
		moves = { "Marked Strike", "Homing Lock", "Seeking Volley", "Ricochet Target", "Absolute Mark", "Lock-On Blink", "High-Arc Volley" } },
	{ num = "#96", id = "mirror", name = "Mirror Herb", family = "Special", m1Style = "Martial", hits = 6, v = 920000, r = 1350, col = Color3.fromRGB(198, 210, 216), mob = "DomainTeleport", dom = 130, tier = "Standard",
		moves = { "Glass Shard", "Mirror Reflect", "Prism Clone", "Shattered Corridor", "Mirror-World Trap", "Mirror Hop (95-130 Studs)", "Infinite Mirror Shatter" } },
}

local out: { Types.SpiritHerbDef } = {}
for _, row in ipairs(RAW) do
	table.insert(out, {
		num = row.num,
		id = row.id,
		name = row.name,
		rarity = "Rare",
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
		masteryTier = row.tier,
		moves = Types.makeMoves(row.name, row.moves[1], row.moves[2], row.moves[3], row.moves[4], row.moves[5], row.moves[6], row.moves[7], 1800),
	})
end

return out
