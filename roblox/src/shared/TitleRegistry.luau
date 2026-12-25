--!strict
-- Complete 156-Title Blox-Fruits-Style Registry (#001 - #153) + 3 AdminWhitelist Creator Titles
-- Zero voice tracks; supports solid hex colors, UIGradient shimmer, and plain-white toggle.

export type TitleDef = {
	id: string,
	number: string,
	name: string,
	category: string,
	hex: string,
	gradientHex2: string?, -- Non-nil enables animated UIGradient shimmer
	requirement: string,
	adminOnly: boolean?,
}

local TitleRegistry = {}

TitleRegistry.CATEGORIES = {
	"Progression & Stats",
	"Aura & PvP",
	"Haki & Masters",
	"Pathway Arch-Sequences",
	"Verits & Tarots Economy",
	"Devil Fruits & Gacha",
	"Apex Boss Slayers",
	"20-Day Sea Phenomena",
	"Races, Relics & Tempering",
	"Naval & Sea Mastery",
	"Secret Orders & Codex",
	"Alchemy & Guild",
}

local LIST: { TitleDef } = {
	-- === CATEGORY 1: FIRST SEA PROGRESSION & STAT MASTERY (#001 - #010) ===
	{ id = "t001", number = "#001", name = "Tingen Dockhand", category = "Progression & Stats", hex = "#B0BEC5", requirement = "Complete your first Quest on Island #1." },
	{ id = "t002", number = "#002", name = "Inner-Ring Voyager", category = "Progression & Stats", hex = "#80CBC4", requirement = "Reach Character Level 200." },
	{ id = "t003", number = "#003", name = "Anomaly Navigator", category = "Progression & Stats", hex = "#4FC3F7", requirement = "Reach Character Level 725." },
	{ id = "t004", number = "#004", name = "Outer-Rim Raider", category = "Progression & Stats", hex = "#BA68C8", requirement = "Reach Character Level 1,430." },
	{ id = "t005", number = "#005", name = "Apex of the First Sea", category = "Progression & Stats", hex = "#FFD700", gradientHex2 = "#FFF3B0", requirement = "Reach Max First Sea Level (Lv 1,850)." },
	{ id = "t006", number = "#006", name = "Unyielding Bastion", category = "Progression & Stats", hex = "#64B5F6", requirement = "Max out Defense stat points." },
	{ id = "t007", number = "#007", name = "Grandmaster Martialist", category = "Progression & Stats", hex = "#FFB74D", requirement = "Reach Mastery 180 (First Sea Cap) on a Combat Style." },
	{ id = "t008", number = "#008", name = "Peerless Swordsman", category = "Progression & Stats", hex = "#E57373", requirement = "Reach Mastery 180 (First Sea Cap) on a Sword Seller weapon." },
	{ id = "t009", number = "#009", name = "Calamity Incarnate", category = "Progression & Stats", hex = "#9575CD", requirement = "Max out Devil Fruit stat allocation." },
	{ id = "t010", number = "#010", name = "Arcane Realignment", category = "Progression & Stats", hex = "#CE93D8", gradientHex2 = "#FFD700", requirement = "Perform a Stat Refund using Tarots." },

	-- === CATEGORY 2: AURA LEADERBOARD & PVP COMBAT FEATS (#011 - #022) ===
	{ id = "t011", number = "#011", name = "Flickering Presence", category = "Aura & PvP", hex = "#E0E0E0", requirement = "Reach 100,000 Aura." },
	{ id = "t012", number = "#012", name = "Heavy Pressure", category = "Aura & PvP", hex = "#29B6F6", requirement = "Reach 500,000 Aura." },
	{ id = "t013", number = "#013", name = "Rising Sovereign", category = "Aura & PvP", hex = "#FFC107", requirement = "Reach 1,000,000 Aura." },
	{ id = "t014", number = "#014", name = "Walking Cataclysm", category = "Aura & PvP", hex = "#FF1744", requirement = "Reach 2,500,000 Aura (PvE cap milestone)." },
	{ id = "t015", number = "#015", name = "Conqueror of the Sea", category = "Aura & PvP", hex = "#D90429", gradientHex2 = "#FFD700", requirement = "Reach 5,000,000 Aura via PvP." },
	{ id = "t016", number = "#016", name = "Supreme Emperor of Aura", category = "Aura & PvP", hex = "#FFD700", gradientHex2 = "#FF1744", requirement = "Reach 10,000,000+ Aura." },
	{ id = "t017", number = "#017", name = "Frame-One Reversal", category = "Aura & PvP", hex = "#00E5FF", requirement = "Win a PvP kill within 3s of a buffered counter out of a 1.75s Power Bomb stun." },
	{ id = "t018", number = "#018", name = "Iron Deflector", category = "Aura & PvP", hex = "#FFE082", requirement = "Land 100 R Parries." },
	{ id = "t019", number = "#019", name = "Untouchable Parry God", category = "Aura & PvP", hex = "#FFD54F", requirement = "Land 500 R Parries (including 25 in PvP)." },
	{ id = "t020", number = "#020", name = "Dual-Tag Resonator", category = "Aura & PvP", hex = "#00F5D4", gradientHex2 = "#9D4EDD", requirement = "Defeat a Boss or PvP foe while [DUAL-TAG RESONANCE (+5%)] is active." },
	{ id = "t021", number = "#021", name = "Sky-Hook Acrobat", category = "Aura & PvP", hex = "#4DD0E1", requirement = "Swing 25,000 cumulative studs using the 3D Grappling Hook (Slot 3)." },
	{ id = "t022", number = "#022", name = "Open-Ocean Duelist", category = "Aura & PvP", hex = "#00B0FF", requirement = "Win 10 PvP fights while passively water-walking on ocean waves." },

	-- === CATEGORY 3: HAKI EVOLUTION & HIDDEN MASTERS (#023 - #030) ===
	{ id = "t023", number = "#023", name = "Hardened Knuckles", category = "Haki & Masters", hex = "#90A4AE", requirement = "Unlock Busoshoku Armament Haki (J) Stage 1." },
	{ id = "t024", number = "#024", name = "Tempered Steel", category = "Haki & Masters", hex = "#78909C", requirement = "Evolve Busoshoku Haki via hit-count to Stage 3." },
	{ id = "t025", number = "#025", name = "Obsidian Monarch", category = "Haki & Masters", hex = "#7209B7", gradientHex2 = "#00F5D4", requirement = "Reach Stage 5 Full-Body Busoshoku Haki with custom Aura rim." },
	{ id = "t026", number = "#026", name = "Awakened Instinct", category = "Haki & Masters", hex = "#81D4FA", requirement = "Find the hidden fake library wall on #5 Brass Astrolabe & unlock Observation Haki (K)." },
	{ id = "t027", number = "#027", name = "Foresight Phantasm", category = "Haki & Masters", hex = "#E0F7FA", requirement = "Evade 1,000 attacks with Observation Haki dodges." },
	{ id = "t028", number = "#028", name = "Illusion Piercer", category = "Haki & Masters", hex = "#69F0AE", requirement = "Discover 5 walk-through fake walls." },
	{ id = "t029", number = "#029", name = "Seeker of the Ten Sanctuaries", category = "Haki & Masters", hex = "#FFD740", requirement = "Discover all 10 Hidden Pathway Awakener Sanctuaries." },
	{ id = "t030", number = "#030", name = "Master of Footwork", category = "Haki & Masters", hex = "#F5F5F5", requirement = "Unlock Air-Jump (Geppo), Flash-Step (Soru), and both Haki types." },

	-- === CATEGORY 4: ALL 30 ARCH-SEQUENCE PATHWAY TITLES (#031 - #062) ===
	{ id = "t031", number = "#031", name = "Initiated Beyonder", category = "Pathway Arch-Sequences", hex = "#CFD8DC", requirement = "Roll your first Sequence 9 Pathway at #0 Sanctuary of the Tarot." },
	{ id = "t032", number = "#032", name = "Transcendent Demigod", category = "Pathway Arch-Sequences", hex = "#FFCA28", requirement = "[SEA 2/3 HORIZON] Complete a Tarots ritual at a Hidden Sanctuary to reach Sequence 4." },
	{ id = "t033", number = "#033", name = "Attendant of Mysteries", category = "Pathway Arch-Sequences", hex = "#CFD8DC", gradientHex2 = "#FFB300", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Seer of Fog." },
	{ id = "t034", number = "#034", name = "Hand of Order & Time", category = "Pathway Arch-Sequences", hex = "#D4AF37", gradientHex2 = "#E0FFFF", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Chronos Weaver." },
	{ id = "t035", number = "#035", name = "Key of Stars", category = "Pathway Arch-Sequences", hex = "#00F5D4", gradientHex2 = "#B5179E", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Rift Walker." },
	{ id = "t036", number = "#036", name = "Author of Vision", category = "Pathway Arch-Sequences", hex = "#F4D58D", gradientHex2 = "#FF9F1C", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Mind Architect." },
	{ id = "t037", number = "#037", name = "White Angel of Dawn", category = "Pathway Arch-Sequences", hex = "#FFB703", gradientHex2 = "#FFFDF0", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Solar Herald." },
	{ id = "t038", number = "#038", name = "Thunder God", category = "Pathway Arch-Sequences", hex = "#0077B6", gradientHex2 = "#CAF0F8", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Tempest Sovereign." },
	{ id = "t039", number = "#039", name = "Omniscient Eye", category = "Pathway Arch-Sequences", hex = "#FAF0CA", gradientHex2 = "#C9A227", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Ivory Scholar." },
	{ id = "t040", number = "#040", name = "Knight of Misfortune", category = "Pathway Arch-Sequences", hex = "#9D4EDD", gradientHex2 = "#495057", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Penitent Shade." },
	{ id = "t041", number = "#041", name = "Sovereign of Darkness", category = "Pathway Arch-Sequences", hex = "#C9184A", gradientHex2 = "#3C096C", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Nocturne Veil." },
	{ id = "t042", number = "#042", name = "Pale Emperor", category = "Pathway Arch-Sequences", hex = "#52B788", gradientHex2 = "#F8F9FA", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Pale Ferryman." },
	{ id = "t043", number = "#043", name = "Hand of God", category = "Pathway Arch-Sequences", hex = "#F77F00", gradientHex2 = "#CED4DA", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Dusk Colossus." },
	{ id = "t044", number = "#044", name = "The Apocalypse", category = "Pathway Arch-Sequences", hex = "#F72585", gradientHex2 = "#A2D2FF", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Calamity Witch." },
	{ id = "t045", number = "#045", name = "Red-Iron Conqueror", category = "Pathway Arch-Sequences", hex = "#D90429", gradientHex2 = "#FF9E00", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on War Marshal." },
	{ id = "t046", number = "#046", name = "Knowledge Emperor", category = "Pathway Arch-Sequences", hex = "#4CC9F0", gradientHex2 = "#5A189A", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Arcane Hermit." },
	{ id = "t047", number = "#047", name = "God of Craftsmanship", category = "Pathway Arch-Sequences", hex = "#E09F3E", gradientHex2 = "#FF4D00", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Forge Savant." },
	{ id = "t048", number = "#048", name = "Snake of Mercury", category = "Pathway Arch-Sequences", hex = "#E5E7EB", gradientHex2 = "#FFD166", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Fate Spinner." },
	{ id = "t049", number = "#049", name = "Goddess of Verdant Life", category = "Pathway Arch-Sequences", hex = "#95D5B2", gradientHex2 = "#FFB5A7", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Verdant Matron." },
	{ id = "t050", number = "#050", name = "Crimson Moon Sovereign", category = "Pathway Arch-Sequences", hex = "#FF0A54", gradientHex2 = "#9B0000", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Crimson Lunar." },
	{ id = "t051", number = "#051", name = "Abyssal Monarch", category = "Pathway Arch-Sequences", hex = "#00F5D4", gradientHex2 = "#023E8A", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Abyssal Maw." },
	{ id = "t052", number = "#052", name = "The Unbound King", category = "Pathway Arch-Sequences", hex = "#38B000", gradientHex2 = "#CCFF33", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Bound Wraith." },
	{ id = "t053", number = "#053", name = "True Shadow Sovereign", category = "Pathway Arch-Sequences", hex = "#E0AAFF", gradientHex2 = "#560BAD", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Shadow Sovereign." },
	{ id = "t054", number = "#054", name = "Supreme Hand of Law", category = "Pathway Arch-Sequences", hex = "#FFB703", gradientHex2 = "#FFFFFF", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Law Arbiter." },
	{ id = "t055", number = "#055", name = "Sovereign of Mirages", category = "Pathway Arch-Sequences", hex = "#FFAFCC", gradientHex2 = "#BDE0FE", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Mirage Dancer." },
	{ id = "t056", number = "#056", name = "Emperor of Bullion", category = "Pathway Arch-Sequences", hex = "#FFD700", gradientHex2 = "#FF9F1C", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Gilded Miser." },
	{ id = "t057", number = "#057", name = "Sovereign of Resonance", category = "Pathway Arch-Sequences", hex = "#FCA311", gradientHex2 = "#F8F9FA", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Iron Orator." },
	{ id = "t058", number = "#058", name = "Monarch of Cinders", category = "Pathway Arch-Sequences", hex = "#FF5400", gradientHex2 = "#FFE5D9", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Ash Nomad." },
	{ id = "t059", number = "#059", name = "Sovereign of Dreams", category = "Pathway Arch-Sequences", hex = "#CDB4DB", gradientHex2 = "#A2D2FF", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Waking Dreamer." },
	{ id = "t060", number = "#060", name = "Monarch of Covenants", category = "Pathway Arch-Sequences", hex = "#48CAE4", gradientHex2 = "#E9C46A", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Soul Broker." },
	{ id = "t061", number = "#061", name = "Sovereign of Penance", category = "Pathway Arch-Sequences", hex = "#E5383B", gradientHex2 = "#A4161A", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Thorn Penitent." },
	{ id = "t062", number = "#062", name = "Supreme Star Magistrate", category = "Pathway Arch-Sequences", hex = "#FFAA00", gradientHex2 = "#FF70A6", requirement = "[SEA 2/3 HORIZON] Reach Sequence 1 (Mastery 400+) on Star Magistrate." },

	-- === CATEGORY 5: VERITS (V|) & TAROTS ECONOMY TITLES (#063 - #072) ===
	{ id = "t063", number = "#063", name = "Bounty Contractor", category = "Verits & Tarots Economy", hex = "#D7CCC8", requirement = "Earn 100,000 cumulative Verits (V|) from Quests." },
	{ id = "t064", number = "#064", name = "Millionaire of Tingen", category = "Verits & Tarots Economy", hex = "#66BB6A", requirement = "Hold 1,000,000 Verits (V|)." },
	{ id = "t065", number = "#065", name = "Gilded Magnate", category = "Verits & Tarots Economy", hex = "#FFD700", requirement = "Hold 10,000,000 Verits (V|)." },
	{ id = "t066", number = "#066", name = "Vault of the First Sea", category = "Verits & Tarots Economy", hex = "#FFD700", gradientHex2 = "#00E676", requirement = "Hold 25,000,000+ Verits (V|)." },
	{ id = "t067", number = "#067", name = "Tarot Diviner", category = "Verits & Tarots Economy", hex = "#AB47BC", requirement = "Hold 1,000 Tarots." },
	{ id = "t068", number = "#068", name = "Grand Arcana Collector", category = "Verits & Tarots Economy", hex = "#5C6BC0", gradientHex2 = "#FFD700", requirement = "Hold 10,000 Tarots." },
	{ id = "t069", number = "#069", name = "Honest Merchant", category = "Verits & Tarots Economy", hex = "#26A69A", requirement = "Complete a Safe-Zone Trade at a Trading Table." },
	{ id = "t070", number = "#070", name = "Black-Market High Roller", category = "Verits & Tarots Economy", hex = "#FFCA28", requirement = "Win an auction item aboard #21 Floating Black-Market Bazaar." },
	{ id = "t071", number = "#071", name = "Admiral of the Fleet", category = "Verits & Tarots Economy", hex = "#42A5F5", requirement = "Purchase the Cannon Galleon or Sentinel Luxury Speedboat." },
	{ id = "t072", number = "#072", name = "Code Breaker", category = "Verits & Tarots Economy", hex = "#29B6F6", requirement = "Redeem a Promo Code via the HUD Codes menu." },

	-- === CATEGORY 6: DEVIL FRUIT MASTERY, GACHA LUCK & WILD TREES (#073 - #084) ===
	{ id = "t073", number = "#073", name = "Forbidden Bite", category = "Devil Fruits & Gacha", hex = "#FF8A80", requirement = "Eat your first Devil Fruit." },
	{ id = "t074", number = "#074", name = "Giant Heavy Unleashed", category = "Devil Fruits & Gacha", hex = "#FF9100", requirement = "Unlock any Devil Fruit's G Giant Heavy Finisher." },
	{ id = "t075", number = "#075", name = "One in Two Hundred", category = "Devil Fruits & Gacha", hex = "#FF1744", gradientHex2 = "#00E5FF", requirement = "Roll a 0.5% Mythical Devil Fruit at the #0 Fruit Gacha." },
	{ id = "t076", number = "#076", name = "Legendary Pull", category = "Devil Fruits & Gacha", hex = "#F06292", requirement = "Roll a 3.2% Legendary Devil Fruit at the Fruit Gacha." },
	{ id = "t077", number = "#077", name = "Root Forager", category = "Devil Fruits & Gacha", hex = "#9CCC65", requirement = "Claim a wild-spawned Devil Fruit beneath an island tree." },
	{ id = "t078", number = "#078", name = "Druid of the Three Trees", category = "Devil Fruits & Gacha", hex = "#00E676", requirement = "Claim 15 wild tree-spawned Devil Fruits across the First Sea." },
	{ id = "t079", number = "#079", name = "Apex Sky-Racer", category = "Devil Fruits & Gacha", hex = "#FFFF00", requirement = "Fly at top speed using Light, Lightning, or Phoenix." },
	{ id = "t080", number = "#080", name = "Domain Architect", category = "Devil Fruits & Gacha", hex = "#18FFFF", requirement = "Land a Sure-Hit Quantum Leap (Door-Door) or Chain-Shambles (Scalpel) finisher." },
	{ id = "t081", number = "#081", name = "King of Beasts", category = "Devil Fruits & Gacha", hex = "#FFA000", requirement = "Unlock the Roblox 3D Beast/Hybrid form on an Ancient or Mythical Zoan." },
	{ id = "t082", number = "#082", name = "Purged of the Curse", category = "Devil Fruits & Gacha", hex = "#ECEFF1", requirement = "Visit #24 The Leviathan Carcass on Day 12 and erase an active Devil Fruit." },
	{ id = "t083", number = "#083", name = "Mortal Once More", category = "Devil Fruits & Gacha", hex = "#B2DFDB", requirement = "Visit #22 Calderon's Graveyard on Day 2 and erase your Pathway." },
	{ id = "t084", number = "#084", name = "Seeker of the Second Seal", category = "Devil Fruits & Gacha", hex = "#B388FF", requirement = "Inspect the Locked Second-Sea Awakening Preview Chamber on #20 Sefirah Throne." },

	-- === CATEGORY 7: APEX BOSS SLAYERS (#085 - #099) ===
	{ id = "t085", number = "#085", name = "Fog-Breaker", category = "Apex Boss Slayers", hex = "#CFD8DC", requirement = "Defeat Inspector Klein (#1 Tethered Docks of Tingen)." },
	{ id = "t086", number = "#086", name = "Anvil Crusher", category = "Apex Boss Slayers", hex = "#E09F3E", requirement = "Defeat High Forgemaster Vulcan (#3 Ironclad Smog-Foundry)." },
	{ id = "t087", number = "#087", name = "Time-Scholar's Rival", category = "Apex Boss Slayers", hex = "#FAF0CA", requirement = "Defeat Grand Archivist Hermes (#5 Brass Astrolabe Atoll)." },
	{ id = "t088", number = "#088", name = "Bane of the Sands", category = "Apex Boss Slayers", hex = "#F4A261", requirement = "Defeat Pharaoh Khamsin (#7 Shattered Alabaster Dunes)." },
	{ id = "t089", number = "#089", name = "Outlaw of the Court", category = "Apex Boss Slayers", hex = "#FFB703", requirement = "Defeat High Justiciar Magnus (#8 Aegis Bastion Fortress)." },
	{ id = "t090", number = "#090", name = "String-Cutter", category = "Apex Boss Slayers", hex = "#E5E7EB", requirement = "Defeat Maestro Rosago (#10 Marionette Theatre of Balam)." },
	{ id = "t091", number = "#091", name = "Enlightened Challenger", category = "Apex Boss Slayers", hex = "#4CC9F0", requirement = "Defeat Venerable Master Xuan (#11 Petrified Titan-Turtle)." },
	{ id = "t092", number = "#092", name = "Storm-Slayer of Leodero", category = "Apex Boss Slayers", hex = "#00B0FF", requirement = "Defeat Archbishop Jahn Kottman (#12 Forsaken Cathedral of Leodero)." },
	{ id = "t093", number = "#093", name = "Caldera Conqueror", category = "Apex Boss Slayers", hex = "#FF3D00", requirement = "Defeat Warmaster Medici (#13 Bone-Forge Caldera)." },
	{ id = "t094", number = "#094", name = "Shatterer of Dreams", category = "Apex Boss Slayers", hex = "#80D8FF", requirement = "Defeat Warden Aurelius (#14 Cryo-Prism Glacier)." },
	{ id = "t095", number = "#095", name = "Vampire Hunter", category = "Apex Boss Slayers", hex = "#FF1744", requirement = "Defeat Countess Carmilla (#15 Moonlit Blood-Reef)." },
	{ id = "t096", number = "#096", name = "Jailbreaker of Impel", category = "Apex Boss Slayers", hex = "#00E5FF", requirement = "Defeat Grand Warden Azik (#17 Impel Spire Sea-Prison)." },
	{ id = "t097", number = "#097", name = "Dragon-Slayer of Wano", category = "Apex Boss Slayers", hex = "#00E676", gradientHex2 = "#FFD700", requirement = "Defeat Twilight Shogun Kaizen (#18 Emerald Scale Wano-Crag)." },
	{ id = "t098", number = "#098", name = "Conqueror of the Hollow Pit", category = "Apex Boss Slayers", hex = "#D500F9", requirement = "Defeat Sovereign Tenebris (#19 Aberrant Biolume Abyss)." },
	{ id = "t099", number = "#099", name = "Dethroner of Sefirah", category = "Apex Boss Slayers", hex = "#FFD700", gradientHex2 = "#5A189A", requirement = "Defeat BOTH #20 Final Bosses: Arch-Regent Amon & Supreme Star Magistrate Adam." },

	-- === CATEGORY 8: 20-DAY SEA PHENOMENA & SECRET FEATS (#100 - #105) ===
	{ id = "t100", number = "#100", name = "Admiral of Ghost Ships", category = "20-Day Sea Phenomena", hex = "#69F0AE", requirement = "Defeat Admiral Calderon on Day 2 (#22 Graveyard)." },
	{ id = "t101", number = "#101", name = "Mirage Walker", category = "20-Day Sea Phenomena", hex = "#FFFFFF", requirement = "Defeat Salt-Baroness Lot on Day 7 (#23 Boiling Salt-Flats)." },
	{ id = "t102", number = "#102", name = "Leviathan Bone-Reaper", category = "20-Day Sea Phenomena", hex = "#40C4FF", requirement = "Defeat Harpoon-King Ahab on Day 12 (#24 Leviathan Carcass)." },
	{ id = "t103", number = "#103", name = "Aurora Sky-Rider", category = "20-Day Sea Phenomena", hex = "#00F5D4", gradientHex2 = "#FF70A6", requirement = "Cross Day 17's #25 Aurora Borealis Ice-Ribbon." },
	{ id = "t104", number = "#104", name = "Master of the Twelfth Hour", category = "20-Day Sea Phenomena", hex = "#D4AF37", gradientHex2 = "#00E5FF", requirement = "Defeat Chronos Bell-Keeper during #26 Grand Clock of Chronos." },
	{ id = "t105", number = "#105", name = "Lord of the Tarot", category = "20-Day Sea Phenomena", hex = "#FFD700", gradientHex2 = "#B388FF", requirement = "Unlock 50+ unique Titles across the First Sea." },

	-- === CATEGORY 9: RACES, RELICS & STAR-TEMPERING (#106 - #120) ===
	{ id = "t106", number = "#106", name = "Bloodline Awakened", category = "Races, Relics & Tempering", hex = "#B0BEC5", requirement = "Roll or awaken any of the 8 Equal-Odds Race Lineages." },
	{ id = "t107", number = "#107", name = "Child of the Sanguine Moon", category = "Races, Relics & Tempering", hex = "#E57373", requirement = "Awaken the Sanguine Race Lineage." },
	{ id = "t108", number = "#108", name = "Iron-Clockwork Automaton", category = "Races, Relics & Tempering", hex = "#90A4AE", requirement = "Awaken the Automaton Race Lineage." },
	{ id = "t109", number = "#109", name = "Tideborn Abyssal", category = "Races, Relics & Tempering", hex = "#4FC3F7", requirement = "Awaken the Mermen Race Lineage." },
	{ id = "t110", number = "#110", name = "Sky-Choir Seraph", category = "Races, Relics & Tempering", hex = "#FFF176", requirement = "Awaken the Angelic Race Lineage." },
	{ id = "t111", number = "#111", name = "Astral Elf-Scribe", category = "Races, Relics & Tempering", hex = "#80CBC4", requirement = "Awaken the Elven Race Lineage." },
	{ id = "t112", number = "#112", name = "Abyss-Touched Fiend", category = "Races, Relics & Tempering", hex = "#CE93D8", requirement = "Awaken the Devil Race Lineage." },
	{ id = "t113", number = "#113", name = "Giant-Blooded Colossus", category = "Races, Relics & Tempering", hex = "#FFB74D", requirement = "Awaken the Giant Race Lineage." },
	{ id = "t114", number = "#114", name = "Tri-Tag Sovereign", category = "Races, Relics & Tempering", hex = "#FFD700", gradientHex2 = "#7C4DFF", requirement = "Activate +8% Tri-Tag Sovereign Resonance (Race + Devil Fruit + Pathway match)." },
	{ id = "t115", number = "#115", name = "Keeper of Sealed Artifacts", category = "Races, Relics & Tempering", hex = "#9575CD", requirement = "Equip your first Sealed Artifact Relic." },
	{ id = "t116", number = "#116", name = "Curator of Grade-1 Relics", category = "Races, Relics & Tempering", hex = "#FFAB40", gradientHex2 = "#7E57C2", requirement = "Collect 6 unique Sealed Artifact Relics." },
	{ id = "t117", number = "#117", name = "Vault-Master of Twelve Seals", category = "Races, Relics & Tempering", hex = "#FFD700", gradientHex2 = "#00E5FF", requirement = "Collect all 12 Sealed Artifact Relics." },
	{ id = "t118", number = "#118", name = "Smog-Foundry Apprentice", category = "Races, Relics & Tempering", hex = "#FF8A65", requirement = "Star-Temper any weapon at #3 Ironclad Smog-Foundry." },
	{ id = "t119", number = "#119", name = "Five-Star Forge Sovereign", category = "Races, Relics & Tempering", hex = "#FFD54F", gradientHex2 = "#FF7043", requirement = "Reach +5 Star-Tempering on any Sword or Gun." },
	{ id = "t120", number = "#120", name = "Unbroken Presence", category = "Races, Relics & Tempering", hex = "#81D4FA", requirement = "Withstand Higher-Sequence Presence Suppression and defeat an Apex Boss." },

	-- === CATEGORY 10: NAVAL & SEA MASTERY (#121 - #132) ===
	{ id = "t121", number = "#121", name = "Tingen Harbor Helmsman", category = "Naval & Sea Mastery", hex = "#90CAF9", requirement = "Launch your first vessel from any dockside Boat Dealer." },
	{ id = "t122", number = "#122", name = "Armed Monitor Captain", category = "Naval & Sea Mastery", hex = "#B0BEC5", requirement = "Unlock an Armed Naval Vessel with deck turrets." },
	{ id = "t123", number = "#123", name = "Horological Broadside", category = "Naval & Sea Mastery", hex = "#FFD54F", requirement = "Sink a hostile Humanoid Naval Patrol using ship artillery." },
	{ id = "t124", number = "#124", name = "Chain-Shot Tactician", category = "Naval & Sea Mastery", hex = "#80DEEA", requirement = "Fire Iron, Chain, and Grape tactical ammo modes at sea." },
	{ id = "t125", number = "#125", name = "Waterfall Ascendant", category = "Naval & Sea Mastery", hex = "#4DD0E1", gradientHex2 = "#B388FF", requirement = "Sail vertically up the #16 Shattered Sky-Trench 90-degree waterfall." },
	{ id = "t126", number = "#126", name = "Tempest-Cell Navigator", category = "Naval & Sea Mastery", hex = "#64B5F6", requirement = "Survive a moving Sea Weather Cell in the open ocean." },
	{ id = "t127", number = "#127", name = "Tarot-Chest Privateer", category = "Naval & Sea Mastery", hex = "#FFD700", requirement = "Claim a Naval Tarot Chest from a defeated Humanoid Fleet." },
	{ id = "t128", number = "#128", name = "Fleet Collector of Nine Hulls", category = "Naval & Sea Mastery", hex = "#4FC3F7", gradientHex2 = "#FFD54F", requirement = "Unlock all 9 First-Sea bespoke niche vessels." },
	{ id = "t129", number = "#129", name = "Admiral of the Fourteen Arks", category = "Naval & Sea Mastery", hex = "#FFD700", gradientHex2 = "#26C6DA", requirement = "Unlock all 14 bespoke vessels across Seas 1, 2, and 3." },
	{ id = "t130", number = "#130", name = "Haki-Infused Cannoneer", category = "Naval & Sea Mastery", hex = "#9575CD", requirement = "Fire a Busoshoku Haki-infused cannon salvo from a ship turret." },
	{ id = "t131", number = "#131", name = "Grapple Boarder", category = "Naval & Sea Mastery", hex = "#A5D6A7", requirement = "Board an enemy Humanoid vessel using the Tingen Harbor Grapple." },
	{ id = "t132", number = "#132", name = "Calm-Harbor Guardian", category = "Naval & Sea Mastery", hex = "#81C784", requirement = "Dock safely inside a Safe-Harbor Sanctuary after surviving high sea danger." },

	-- === CATEGORY 11: SECRET ORDERS, BOUNTIES & DISCOVERY CODEX (#133 - #145) ===
	{ id = "t133", number = "#133", name = "Founder of the Veil", category = "Secret Orders & Codex", hex = "#B39DDB", requirement = "Found a Secret Order for 5,000 Verits." },
	{ id = "t134", number = "#134", name = "Sworn of the Secret Order", category = "Secret Orders & Codex", hex = "#9FA8DA", requirement = "Join a Secret Order and sail under its Heraldry colors." },
	{ id = "t135", number = "#135", name = "Banner of the Painted Hull", category = "Secret Orders & Codex", hex = "#CE93D8", requirement = "Customize your Secret Order Heraldry tint on a launched ship." },
	{ id = "t136", number = "#136", name = "Contracted Aura Hunter", category = "Secret Orders & Codex", hex = "#EF5350", requirement = "Accept an Aura Bounty Contract from the #0 Order Broker." },
	{ id = "t137", number = "#137", name = "Collector of Stolen Aura", category = "Secret Orders & Codex", hex = "#FF5252", gradientHex2 = "#FFD700", requirement = "Complete an Aura Bounty Contract (+10% Aura & Verits payout)." },
	{ id = "t138", number = "#138", name = "Sanctuary Sparring Master", category = "Secret Orders & Codex", hex = "#AED581", requirement = "Test your build on the #0 Sanctuary Indestructible DPS Dummy." },
	{ id = "t139", number = "#139", name = "Ten-Thousand-DPS Breaker", category = "Secret Orders & Codex", hex = "#FF7043", gradientHex2 = "#FFD54F", requirement = "Reach a 10,000+ Combo Total on the #0 Sanctuary DPS Dummy." },
	{ id = "t140", number = "#140", name = "Mercy-Shield Duelist", category = "Secret Orders & Codex", hex = "#80CBC4", requirement = "Voluntarily clear your 15m PvP Mercy Shield to re-enter combat." },
	{ id = "t141", number = "#141", name = "Quarter-Codex Scholar", category = "Secret Orders & Codex", hex = "#90CAF9", requirement = "Claim the 25% Beyonder Discovery Codex Milestone (+100 Tarots)." },
	{ id = "t142", number = "#142", name = "Half-Codex Archivist", category = "Secret Orders & Codex", hex = "#4FC3F7", gradientHex2 = "#B388FF", requirement = "Claim the 50% Beyonder Discovery Codex Milestone (+250 Tarots)." },
	{ id = "t143", number = "#143", name = "Three-Quarter Savant", category = "Secret Orders & Codex", hex = "#BA68C8", gradientHex2 = "#FFD54F", requirement = "Claim the 75% Beyonder Discovery Codex Milestone (+500 Tarots)." },
	{ id = "t144", number = "#144", name = "Omniscient Codex Sovereign", category = "Secret Orders & Codex", hex = "#FFD700", gradientHex2 = "#00E5FF", requirement = "Claim the 100% Beyonder Discovery Codex Milestone (+1,200 Tarots)." },
	{ id = "t145", number = "#145", name = "Centurion of Titles", category = "Secret Orders & Codex", hex = "#FFD700", gradientHex2 = "#FF70A6", requirement = "Unlock 100+ unique Titles across the Unified Horizon." },

	-- === CATEGORY 12: ALCHEMY & CROSS-SEA GUILD TITLES (#146 - #153) ===
	{ id = "t146", number = "#146", name = "Tingen Apothecary", category = "Alchemy & Guild", hex = "#64DFDF", requirement = "Concoct your first Sequence Potion with Master Apothecary Old Neil on #2." },
	{ id = "t147", number = "#147", name = "Favored by Convergence", category = "Alchemy & Guild", hex = "#B388FF", requirement = "Loot a personalized Full Sequence Potion directly from an Apex Boss." },
	{ id = "t148", number = "#148", name = "Master of Characteristics", category = "Alchemy & Guild", hex = "#FFD166", requirement = "Drink a Sequence 7 Potion to reach the First-Sea Beyonder Ceiling." },
	{ id = "t149", number = "#149", name = "Grand Alchemist of the Cauldron", category = "Alchemy & Guild", hex = "#4EA8DE", gradientHex2 = "#FFD166", requirement = "Transmute & brew 10 Sequence Potions across your career." },
	{ id = "t150", number = "#150", name = "Vessel of Pure Convergence", category = "Alchemy & Guild", hex = "#FFFDF0", gradientHex2 = "#9D4EDD", requirement = "Ascend to Sequence 1 by consuming an Arch-Sequence Potion [SEA 2/3 HORIZON]." },
	{ id = "t151", number = "#151", name = "Guild Sovereign of the Unified Horizon", category = "Alchemy & Guild", hex = "#FFD700", gradientHex2 = "#4EA8DE", requirement = "Complete at least one quest on every permanent First-Sea island (#0-#20)." },
	{ id = "t152", number = "#152", name = "High Envoy of Port Backlund", category = "Alchemy & Guild", hex = "#90E0EF", gradientHex2 = "#E09F3E", requirement = "Complete at least one quest on every permanent Second-Sea island (Sea2_00-Sea2_14) [SEA 2/3 HORIZON]." },
	{ id = "t153", number = "#153", name = "Grand Chronicler of All Sixty-Three Isles", category = "Alchemy & Guild", hex = "#FFD700", gradientHex2 = "#C77DFF", requirement = "Complete quests across every permanent island and at least one Phenomenon in Sea 1, Sea 2, and Sea 3." },

	-- === ADMIN / CREATOR WHITELIST TITLES ===
	{ id = "t_admin_creator", number = "#A01", name = "Creator of the Taros", category = "20-Day Sea Phenomena", hex = "#FFD700", gradientHex2 = "#FF1744", requirement = "Server AdminWhitelist Exclusive.", adminOnly = true },
	{ id = "t_admin_seq0", number = "#A02", name = "True Sequence 0 Deity", category = "Pathway Arch-Sequences", hex = "#FFFDF0", gradientHex2 = "#9D4EDD", requirement = "Server AdminWhitelist Exclusive.", adminOnly = true },
	{ id = "t_admin_shinmei", number = "#000", name = "Sequence 0 • Architect of Shinmei", category = "Pathway Arch-Sequences", hex = "#D9CEAE", gradientHex2 = "#B23876", requirement = "Server AdminWhitelist Developer Exclusive.", adminOnly = true },
}

TitleRegistry.LIST = LIST
TitleRegistry.BY_ID = {} :: { [string]: TitleDef }
for _, def in ipairs(LIST) do
	TitleRegistry.BY_ID[def.id] = def
end

function TitleRegistry.get(titleId: string): TitleDef?
	return TitleRegistry.BY_ID[titleId]
end

function TitleRegistry.hexToColor3(hex: string): Color3
	local clean = string.gsub(hex, "#", "")
	if #clean ~= 6 then
		return Color3.new(1, 1, 1)
	end
	local r = tonumber(string.sub(clean, 1, 2), 16) or 255
	local g = tonumber(string.sub(clean, 3, 4), 16) or 255
	local b = tonumber(string.sub(clean, 5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

return TitleRegistry
