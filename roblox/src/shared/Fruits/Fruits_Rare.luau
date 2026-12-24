--!strict
-- Batch 3: 30 Rare Devil Fruits (280k - 920k V| | 650 - 1,350 R$)
-- Includes Dark #70 (strict 1-Fruit Limit!), Passive Water-Walkers (Ice, Dark, Snow, Magma), Light (#1 ~210 s/s), and Mirror Domain Teleport!

local Types = require(script.Parent:WaitForChild("DevilFruitTypes"))

type Row = {
	num: string, id: string, name: string, family: Types.FruitFamily, m1Style: Types.M1Style,
	hits: number, v: number, r: number, col: Color3, mob: Types.MobilityType,
	spd: number?, dom: number?, tier: "Standard" | "Heavy" | "Apex", moves: { string },
}

local RAW: { Row } = {
	{ num = "#83", id = "chemical", name = "Chemical", family = "Paramecia", m1Style = "Martial", hits = 5, v = 280000, r = 650, col = Color3.fromRGB(132, 238, 72), mob = "None", tier = "Standard",
		moves = { "Acid Jab", "Caustic Vial", "Alchemical Mist", "Volatile Reaction", "Catalyst Dome", "Sludge Slide", "Bio-Hazard Meltdown" } },
	{ num = "#91", id = "soldier", name = "Soldier", family = "Paramecia", m1Style = "Martial", hits = 5, v = 300000, r = 675, col = Color3.fromRGB(168, 174, 186), mob = "None", tier = "Heavy",
		moves = { "Iron Pike", "Phalanx Thrust", "Shield Wall", "Volley March", "Vanguard Charge", "Formation Dash", "Legion Siege" } },
	{ num = "#88", id = "bone", name = "Bone-Bone", family = "Paramecia", m1Style = "Martial", hits = 6, v = 330000, r = 700, col = Color3.fromRGB(242, 238, 224), mob = "None", tier = "Standard",
		moves = { "Marrow Slash", "Rib Cage Bind", "Spine Whip", "Ossuary Spikes", "Skeleton Armor", "Bone Glide", "Catacomb Extinction" } },
	{ num = "#69", id = "ice", name = "Ice-Ice", family = "Logia", m1Style = "LogiaSword", hits = 5, v = 350000, r = 725, col = Color3.fromRGB(112, 218, 255), mob = "WaterWalk", tier = "Standard",
		moves = { "Ice Trident Blade", "Ice Spears", "Ice Surge", "Ice Bird", "Glacial Epoch", "Frost Skate", "Absolute Zero Ice Age" } },
	{ num = "#89", id = "cake", name = "Cake-Cake", family = "Paramecia", m1Style = "Martial", hits = 5, v = 360000, r = 750, col = Color3.fromRGB(255, 206, 224), mob = "None", tier = "Heavy",
		moves = { "Frosting Palm", "Cream Trap", "Tiered Slam", "Sugar Barrage", "Pastry Fortress", "Icing Slide", "Wedding-Cake Colossus" } },
	{ num = "#90", id = "serpent", name = "Serpent Zoan", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 380000, r = 775, col = Color3.fromRGB(72, 188, 118), mob = "None", tier = "Standard",
		moves = { "Fang Strike", "Venom Spit", "Coil Crush", "Scale Whip", "Serpent Hybrid Form", "Slither Blitz", "World-Serpent Devour" } },
	{ num = "#87", id = "cloud", name = "Cloud-Cloud", family = "Paramecia", m1Style = "Martial", hits = 5, v = 410000, r = 800, col = Color3.fromRGB(232, 240, 252), mob = "Flight", spd = 158, tier = "Standard",
		moves = { "Cumulus Palm", "Nimbus Bolt", "Fog Bind", "Storm-Cloud Slam", "Sky Island", "Nimbus Flight", "Stratosphere Collapse" } },
	{ num = "#67", id = "sand", name = "Sand-Sand", family = "Logia", m1Style = "LogiaSpear", hits = 5, v = 420000, r = 825, col = Color3.fromRGB(228, 188, 118), mob = "Flight", spd = 150, tier = "Standard",
		moves = { "Desert Spear", "Desert Spada", "Sand Coffin", "Sand Tornado", "Heavy Sandstorm", "Sand Tornado Flight", "Ground Death" } },
	{ num = "#86", id = "fishman", name = "Fish-Man", family = "Paramecia", m1Style = "Martial", hits = 6, v = 450000, r = 850, col = Color3.fromRGB(48, 152, 224), mob = "None", tier = "Standard",
		moves = { "Water Palm", "Water Shot", "Shark Brick Fist", "Ocean Current Throw", "Vagabond Drill", "Hydro Surge", "Abyssal Tsunami" } },
	{ num = "#85", id = "star", name = "Star-Star", family = "Paramecia", m1Style = "Martial", hits = 5, v = 480000, r = 875, col = Color3.fromRGB(255, 224, 102), mob = "Flight", spd = 172, tier = "Standard",
		moves = { "Starlight Strike", "Shooting Star", "Constellation Ray", "Nova Pulse", "Astral Ring", "Comet Flight", "Supernova Collapse" } },
	{ num = "#70", id = "dark", name = "Dark-Dark (Yami · 1-Fruit Limit)", family = "Logia", m1Style = "LogiaBigFist", hits = 5, v = 500000, r = 900, col = Color3.fromRGB(46, 22, 68), mob = "WaterWalk", tier = "Heavy",
		moves = { "Darkness Fist", "Dark Rocks", "Black Spiral", "Black Hole", "Dark Bomb", "Shadow Mist Step", "Liberation Abyss" } },
	{ num = "#84", id = "justice", name = "Fruit of Justice", family = "Paramecia", m1Style = "Martial", hits = 5, v = 520000, r = 925, col = Color3.fromRGB(255, 198, 52), mob = "None", tier = "Heavy",
		moves = { "Gavel Fist", "Decree Beam", "Scales of Balance", "Verdict Slam", "Sanctum Judgment", "Righteous Charge", "Absolute Justice" } },
	{ num = "#53", id = "swim", name = "Swim-Swim", family = "Paramecia", m1Style = "Martial", hits = 6, v = 540000, r = 950, col = Color3.fromRGB(82, 192, 232), mob = "None", tier = "Standard",
		moves = { "Breaststroke Chop", "Stone Dive", "Suplex Splash", "Concrete Ripple", "Ground Undertow", "Earth Swim", "Tectonic Belly-Flop" } },
	{ num = "#57", id = "heat", name = "Heat-Heat", family = "Paramecia", m1Style = "Martial", hits = 5, v = 560000, r = 975, col = Color3.fromRGB(255, 92, 32), mob = "None", tier = "Heavy",
		moves = { "Scorch Palm", "Heat Wave", "Boiling Sea", "Molten Blade", "Furnace Aura", "Thermal Jet", "Solar Crucible" } },
	{ num = "#46", id = "straw", name = "Straw-Straw", family = "Paramecia", m1Style = "Martial", hits = 5, v = 590000, r = 1000, col = Color3.fromRGB(218, 186, 98), mob = "None", tier = "Standard",
		moves = { "Straw Nail", "Voodoo Transfer", "Straw Sword", "Tarot Draw", "Straw Man Giant", "Chaff Dash", "Reaper Straw Colossus" } },
	{ num = "#73", id = "snow", name = "Snow-Snow", family = "Logia", m1Style = "LogiaSword", hits = 6, v = 600000, r = 1025, col = Color3.fromRGB(238, 248, 255), mob = "WaterWalk", tier = "Standard",
		moves = { "Frost Saber", "Snow Rabbits", "Kamakura Dome", "Blizzard Swirl", "Whiteout Freeze", "Snowdrift Slide", "Avalanche Winter" } },
	{ num = "#47", id = "tone", name = "Tone-Tone", family = "Paramecia", m1Style = "Martial", hits = 6, v = 620000, r = 1050, col = Color3.fromRGB(245, 132, 212), mob = "None", tier = "Standard",
		moves = { "Cymbal Strike", "Scratch Slash", "Boom Percussion", "Brass Blast", "Symphony Cage", "Tempo Slide", "Grand Orchestra Finale" } },
	{ num = "#59", id = "karma", name = "Karma-Karma", family = "Paramecia", m1Style = "Martial", hits = 5, v = 640000, r = 1075, col = Color3.fromRGB(178, 92, 232), mob = "None", tier = "Standard",
		moves = { "Reprisal Palm", "Karmic Debt", "Retribution Seal", "Equalizer Wave", "Mirror Fate", "Karma Shift", "Cosmic Reckoning" } },
	{ num = "#71", id = "light", name = "Light-Light (Pika · #1 Speed)", family = "Logia", m1Style = "LogiaSword", hits = 6, v = 650000, r = 1100, col = Color3.fromRGB(255, 242, 112), mob = "Flight", spd = 210, tier = "Standard",
		moves = { "Light Spear-Sword", "Light Ray", "Barrage of Light", "Reflection Kick", "Sky Beam Barrage", "Shining Flight (#1 Speed)", "Yasakani Sacred Jewel" } },
	{ num = "#55", id = "lick", name = "Lick-Lick (Candy)", family = "Paramecia", m1Style = "Martial", hits = 5, v = 680000, r = 1125, col = Color3.fromRGB(255, 128, 178), mob = "None", tier = "Heavy",
		moves = { "Candy Cane Bash", "Candy Maiden", "Sugar Wave", "Caramel Snare", "Candy Wall", "Candy Slug", "Giant Candy Tsunami" } },
	{ num = "#36", id = "hollow", name = "Hollow-Hollow (Ghost)", family = "Paramecia", m1Style = "Martial", hits = 5, v = 700000, r = 1150, col = Color3.fromRGB(168, 224, 248), mob = "Flight", spd = 148, tier = "Standard",
		moves = { "Spectral Palm", "Negative Hollow", "Mini Hollow Pop", "Ghost Busters", "Astral Projection", "Spirit Flight", "Special Hollow Detonation" } },
	{ num = "#64B", id = "resurrection", name = "Resurrection (Revive)", family = "Paramecia", m1Style = "Martial", hits = 6, v = 720000, r = 1175, col = Color3.fromRGB(112, 242, 212), mob = "None", tier = "Standard",
		moves = { "Soul Solid Slash", "Underworld Chill", "Soul Parade", "Spirit Detach", "Second-Life Revival", "Phantom Dash", "Blizzard of the Underworld" } },
	{ num = "#18", id = "gum", name = "Gum-Gum (Rubber)", family = "Paramecia", m1Style = "Martial", hits = 6, v = 750000, r = 1200, col = Color3.fromRGB(245, 92, 108), mob = "None", tier = "Standard",
		moves = { "Gum Pistol", "Gum Gatling", "Gum Bazooka", "Gum Rush", "Gear Second Overdrive", "Slingshot Launch", "Bajrang Sky-Fist" } },
	{ num = "#44", id = "diamond", name = "Diamond-Diamond", family = "Paramecia", m1Style = "Martial", hits = 5, v = 780000, r = 1225, col = Color3.fromRGB(186, 238, 255), mob = "None", tier = "Heavy",
		moves = { "Faceted Fist", "Encrust Armor", "Beaming Tackle", "Brilliant Punk", "Solar Flare", "Crystal Charge", "Prism Colossus Crash" } },
	{ num = "#49", id = "barrier", name = "Barrier-Barrier", family = "Paramecia", m1Style = "Martial", hits = 5, v = 800000, r = 1250, col = Color3.fromRGB(98, 238, 168), mob = "None", tier = "Heavy",
		moves = { "Barrier Knuckle", "Barrier Wall", "Surprise Attack", "Barrier Prison", "Barrier Towers", "Barrier Stairs", "Barrier Crash" } },
	{ num = "#92", id = "age", name = "Age-Age", family = "Paramecia", m1Style = "Martial", hits = 6, v = 810000, r = 1275, col = Color3.fromRGB(245, 148, 204), mob = "None", tier = "Standard",
		moves = { "Epoch Palm", "Distorted Future", "Near-Death Experience", "Time-Wither Touch", "Youth Surge", "Future Stride", "Timeline Collapse" } },
	{ num = "#93", id = "hatching", name = "Hatching Zoan", family = "Zoan", m1Style = "ZoanClaw", hits = 6, v = 830000, r = 1290, col = Color3.fromRGB(248, 212, 92), mob = "None", tier = "Standard",
		moves = { "Shell Claw", "Beak Barrage", "Gilded Molt", "Raptor Hatch", "Evolved Crest Form", "Feather Sprint", "Apex Sovereign Hatch" } },
	{ num = "#72", id = "magma", name = "Magma-Magma", family = "Logia", m1Style = "LogiaBigFist", hits = 5, v = 850000, r = 1300, col = Color3.fromRGB(238, 62, 22), mob = "WaterWalk", tier = "Heavy",
		moves = { "Magma Big Fist", "Magma Clap", "Magma Eruption", "Magma Hound", "Volcanic Floor", "Lava-Stone Walk", "Great Meteor Volcano" } },
	{ num = "#95", id = "bullseye", name = "Bull's-Eye", family = "Paramecia", m1Style = "Martial", hits = 6, v = 875000, r = 1325, col = Color3.fromRGB(238, 52, 62), mob = "None", tier = "Standard",
		moves = { "Marked Strike", "Homing Lock", "Seeking Volley", "Ricochet Target", "Absolute Mark", "Lock-On Blink", "Orbital Lock-On Barrage" } },
	{ num = "#96", id = "mirror", name = "Mirror-Mirror", family = "Paramecia", m1Style = "Martial", hits = 6, v = 920000, r = 1350, col = Color3.fromRGB(206, 232, 255), mob = "DomainTeleport", dom = 130, tier = "Standard",
		moves = { "Glass Shard", "Mirror Reflect", "Prism Clone", "Shattered Corridor", "Mirror-World Trap", "Mirror Hop (95-130 Studs)", "Infinite Mirror Shatter" } },
}

local out: { Types.DevilFruitDef } = {}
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
		accentColor = row.col:Lerp(Color3.new(1, 1, 1), 0.35),
		mobility = row.mob,
		flightSpeed = row.spd,
		domainRange = row.dom,
		masteryTier = row.tier,
		moves = Types.makeMoves(row.name, row.moves[1], row.moves[2], row.moves[3], row.moves[4], row.moves[5], row.moves[6], row.moves[7], 1800),
	})
end

return out
