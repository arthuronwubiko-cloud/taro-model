--!strict
-- Complete 158-Title Registry (#001 - #155) + 3 AdminWhitelist Creator Titles (158 total)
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
	"Aura & Masters",
	"Pathway Ranks",
	"Verits & Tarots Economy",
	"Spirit Herbs & Gacha",
	"Apex Boss Slayers",
	"20-Day Sea Phenomena",
	"Races, Relics & Tempering",
	"Naval & Sea Mastery",
	"Secret Orders & Codex",
	"Alchemy & Guild",
}

local LIST: { TitleDef } = {
	-- === CATEGORY 1: FIRST SEA PROGRESSION & STAT MASTERY (#001 - #010) ===
	{ id = "t001", number = "#001", name = "North Docks Hand", category = "Progression & Stats", hex = "#B0BEC5", requirement = "Complete your first Quest on Island #1." },
	{ id = "t002", number = "#002", name = "Inner-Ring Voyager", category = "Progression & Stats", hex = "#80CBC4", requirement = "Reach Character Level 200." },
	{ id = "t003", number = "#003", name = "Anomaly Navigator", category = "Progression & Stats", hex = "#4FC3F7", requirement = "Reach Character Level 725." },
	{ id = "t004", number = "#004", name = "Outer-Rim Raider", category = "Progression & Stats", hex = "#BA68C8", requirement = "Reach Character Level 1,430." },
	{ id = "t005", number = "#005", name = "Apex of the First Sea", category = "Progression & Stats", hex = "#D6B638", gradientHex2 = "#D9D2B0", requirement = "Reach Max First Sea Level (Lv 1,850)." },
	{ id = "t006", number = "#006", name = "Unyielding Bastion", category = "Progression & Stats", hex = "#64B5F6", requirement = "Max out Defense stat points." },
	{ id = "t007", number = "#007", name = "Grandmaster Martialist", category = "Progression & Stats", hex = "#FFB74D", requirement = "Reach Mastery 180 (First Sea Cap) on a Combat Style." },
	{ id = "t008", number = "#008", name = "Peerless Swordsman", category = "Progression & Stats", hex = "#D97373", requirement = "Reach Mastery 180 (First Sea Cap) on a Sword Seller weapon." },
	{ id = "t009", number = "#009", name = "Calamity Incarnate", category = "Progression & Stats", hex = "#9575CD", requirement = "Max out Spirit Herb stat allocation." },
	{ id = "t010", number = "#010", name = "Arcane Realignment", category = "Progression & Stats", hex = "#CE93D8", gradientHex2 = "#D6B638", requirement = "Perform a Stat Refund using Tarots." },

	-- === CATEGORY 2: AURA LEADERBOARD & PVP COMBAT FEATS (#011 - #022) ===
	{ id = "t011", number = "#011", name = "Flickering Presence", category = "Aura & PvP", hex = "#CFCFCF", requirement = "Reach 100,000 Aura." },
	{ id = "t012", number = "#012", name = "Heavy Pressure", category = "Aura & PvP", hex = "#29B6D6", requirement = "Reach 500,000 Aura." },
	{ id = "t013", number = "#013", name = "Rising Sovereign", category = "Aura & PvP", hex = "#D6A818", requirement = "Reach 1,000,000 Aura." },
	{ id = "t014", number = "#014", name = "Walking Cataclysm", category = "Aura & PvP", hex = "#D61E44", requirement = "Reach 2,500,000 Aura (PvE cap milestone)." },
	{ id = "t015", number = "#015", name = "Conqueror of the Sea", category = "Aura & PvP", hex = "#D90429", gradientHex2 = "#D6B638", requirement = "Reach 5,000,000 Aura via PvP." },
	{ id = "t016", number = "#016", name = "Supreme Emperor of Aura", category = "Aura & PvP", hex = "#D6B638", gradientHex2 = "#D61E44", requirement = "Reach 10,000,000+ Aura." },
	{ id = "t017", number = "#017", name = "Frame-One Reversal", category = "Aura & PvP", hex = "#18C9D9", requirement = "Win a PvP kill within 3s of a buffered counter out of a 1.75s Power Bomb stun." },
	{ id = "t018", number = "#018", name = "Iron Deflector", category = "Aura & PvP", hex = "#D6BA72", requirement = "Land 100 R Parries." },
	{ id = "t019", number = "#019", name = "Untouchable Parry God", category = "Aura & PvP", hex = "#D6B24F", requirement = "Land 500 R Parries (including 25 in PvP)." },
	{ id = "t020", number = "#020", name = "Dual-Tag Resonator", category = "Aura & PvP", hex = "#18D6B8", gradientHex2 = "#9D4EDD", requirement = "Defeat a Boss or PvP foe while [DUAL-TAG RESONANCE (+5%)] is active." },
	{ id = "t021", number = "#021", name = "Sky-Hook Acrobat", category = "Aura & PvP", hex = "#4DD0D9", requirement = "Swing 25,000 cumulative studs using the Harbor Grapple (Slot 3)." },
	{ id = "t022", number = "#022", name = "Open-Ocean Duelist", category = "Aura & PvP", hex = "#18A8D9", requirement = "Win 10 PvP fights while passively water-walking on ocean waves." },

	-- === CATEGORY 3: AURA & FORESIGHT MASTERS (#023 - #030) ===
	{ id = "t023", number = "#023", name = "Hardened Knuckles", category = "Aura & Masters", hex = "#90A4AE", requirement = "Unlock Armoring Aura (J) Stage 1." },
	{ id = "t024", number = "#024", name = "Tempered Steel", category = "Aura & Masters", hex = "#78909C", requirement = "Evolve Armoring Aura via hit-count to Stage 3." },
	{ id = "t025", number = "#025", name = "Obsidian Monarch", category = "Aura & Masters", hex = "#7209B7", gradientHex2 = "#18D6B8", requirement = "Reach Stage 5 Full-Body Armoring Aura with custom Aura rim." },
	{ id = "t026", number = "#026", name = "Awakened Foresight", category = "Aura & Masters", hex = "#81C4D9", requirement = "Find the hidden fake library wall on #5 Compass Atoll & unlock Foresight (K)." },
	{ id = "t027", number = "#027", name = "Foresight Phantasm", category = "Aura & Masters", hex = "#C8D6D9", requirement = "Evade 1,000 attacks with Foresight dodges." },
	{ id = "t028", number = "#028", name = "Illusion Piercer", category = "Aura & Masters", hex = "#69D6A4", requirement = "Discover 5 walk-through fake walls." },
	{ id = "t029", number = "#029", name = "Seeker of the Ten Sanctuaries", category = "Aura & Masters", hex = "#D6B640", requirement = "Discover all 10 Hidden Pathway Awakener Sanctuaries." },
	{ id = "t030", number = "#030", name = "Master of Footwork", category = "Aura & Masters", hex = "#D4D4D4", requirement = "Unlock Air Step, Flash Step, and both Aura & Foresight." },

	-- === CATEGORY 4: ALL 30 PATHWAY RANK TITLES (#031 - #062) ===
	{ id = "t031", number = "#031", name = "Initiated Walker", category = "Pathway Ranks", hex = "#CFD8DC", requirement = "Roll your first Rank 9 Pathway at #0 Tarot Sanctuary." },
	{ id = "t032", number = "#032", name = "Awakened Ascendant", category = "Pathway Ranks", hex = "#D6AE28", requirement = "[SEA 2/3 HORIZON] Complete a Tarots ritual at a Hidden Sanctuary to reach Rank 4." },
	{ id = "t033", number = "#033", name = "Keeper of Mysteries", category = "Pathway Ranks", hex = "#CFD8DC", gradientHex2 = "#D6A318", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Seer of Fog." },
	{ id = "t034", number = "#034", name = "Hand of Order & Time", category = "Pathway Ranks", hex = "#D4AF37", gradientHex2 = "#C8D8D8", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Chronos Weaver." },
	{ id = "t035", number = "#035", name = "Starlight Keybearer", category = "Pathway Ranks", hex = "#18D6B8", gradientHex2 = "#B5179E", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Rift Walker." },
	{ id = "t036", number = "#036", name = "Author of Vision", category = "Pathway Ranks", hex = "#D6BA82", gradientHex2 = "#D68F1C", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Mind Architect." },
	{ id = "t037", number = "#037", name = "White Angel of Dawn", category = "Pathway Ranks", hex = "#D6A618", gradientHex2 = "#D8D6C8", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Solar Herald." },
	{ id = "t038", number = "#038", name = "Thunder Sovereign", category = "Pathway Ranks", hex = "#1877B6", gradientHex2 = "#B8D6DC", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Tempest Sovereign." },
	{ id = "t039", number = "#039", name = "All-Seeing Eye", category = "Pathway Ranks", hex = "#D6CEB2", gradientHex2 = "#C9A227", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Ivory Scholar." },
	{ id = "t040", number = "#040", name = "Warden of Bad Omen", category = "Pathway Ranks", hex = "#9D4EDD", gradientHex2 = "#495057", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Penitent Shade." },
	{ id = "t041", number = "#041", name = "Sovereign of Darkness", category = "Pathway Ranks", hex = "#C9184A", gradientHex2 = "#3C096C", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Nocturne Veil." },
	{ id = "t042", number = "#042", name = "Pale Emperor", category = "Pathway Ranks", hex = "#52B788", gradientHex2 = "#D4D6D8", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Pale Ferryman." },
	{ id = "t043", number = "#043", name = "Hand of Iron", category = "Pathway Ranks", hex = "#D67F18", gradientHex2 = "#CED4DA", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Dusk Colossus." },
	{ id = "t044", number = "#044", name = "The Apocalypse", category = "Pathway Ranks", hex = "#D62585", gradientHex2 = "#A2C2D9", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Calamity Witch." },
	{ id = "t045", number = "#045", name = "Red-Iron Conqueror", category = "Pathway Ranks", hex = "#D90429", gradientHex2 = "#D68E18", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on War Marshal." },
	{ id = "t046", number = "#046", name = "Grand Archivist", category = "Pathway Ranks", hex = "#4CC9D9", gradientHex2 = "#5A189A", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Arcane Hermit." },
	{ id = "t047", number = "#047", name = "Lord of Craftsmanship", category = "Pathway Ranks", hex = "#D69F3E", gradientHex2 = "#D64D18", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Forge Savant." },
	{ id = "t048", number = "#048", name = "Quicksilver Oracle", category = "Pathway Ranks", hex = "#CFCFD4", gradientHex2 = "#D6B866", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Fate Spinner." },
	{ id = "t049", number = "#049", name = "Warden of Verdant Life", category = "Pathway Ranks", hex = "#95D5B2", gradientHex2 = "#D6A8A0", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Verdant Matron." },
	{ id = "t050", number = "#050", name = "Red Moon Sovereign", category = "Pathway Ranks", hex = "#D61854", gradientHex2 = "#9B1818", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Crimson Lunar." },
	{ id = "t051", number = "#051", name = "Abyssal Monarch", category = "Pathway Ranks", hex = "#18D6B8", gradientHex2 = "#183E8A", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Abyssal Maw." },
	{ id = "t052", number = "#052", name = "The Unbound King", category = "Pathway Ranks", hex = "#38B018", gradientHex2 = "#B2D633", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Bound Wraith." },
	{ id = "t053", number = "#053", name = "True Shadow Sovereign", category = "Pathway Ranks", hex = "#C8A4D9", gradientHex2 = "#560BAD", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Shadow Sovereign." },
	{ id = "t054", number = "#054", name = "Supreme Hand of Law", category = "Pathway Ranks", hex = "#D6A618", gradientHex2 = "#D4D4D4", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Law Arbiter." },
	{ id = "t055", number = "#055", name = "Sovereign of Mirages", category = "Pathway Ranks", hex = "#D6AFC0", gradientHex2 = "#BDD0D9", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Mirage Dancer." },
	{ id = "t056", number = "#056", name = "Emperor of Bullion", category = "Pathway Ranks", hex = "#D6B638", gradientHex2 = "#D69F1C", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Gilded Miser." },
	{ id = "t057", number = "#057", name = "Sovereign of Resonance", category = "Pathway Ranks", hex = "#D6A318", gradientHex2 = "#D4D6D8", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Iron Orator." },
	{ id = "t058", number = "#058", name = "Monarch of Cinders", category = "Pathway Ranks", hex = "#D65418", gradientHex2 = "#D8C8BE", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Ash Nomad." },
	{ id = "t059", number = "#059", name = "Sovereign of Dreams", category = "Pathway Ranks", hex = "#C4B4D6", gradientHex2 = "#A2C2D9", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Waking Dreamer." },
	{ id = "t060", number = "#060", name = "Monarch of Covenants", category = "Pathway Ranks", hex = "#48CAE4", gradientHex2 = "#D6B46A", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Soul Broker." },
	{ id = "t061", number = "#061", name = "Sovereign of Penance", category = "Pathway Ranks", hex = "#D6383B", gradientHex2 = "#A4161A", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Thorn Penitent." },
	{ id = "t062", number = "#062", name = "Supreme Star Magistrate", category = "Pathway Ranks", hex = "#D6AA18", gradientHex2 = "#D670A6", requirement = "[SEA 2/3 HORIZON] Reach Rank 1 (Mastery 400+) on Star Magistrate." },

	-- === CATEGORY 5: VERITS (V|) & TAROTS ECONOMY TITLES (#063 - #072) ===
	{ id = "t063", number = "#063", name = "Bounty Contractor", category = "Verits & Tarots Economy", hex = "#D0C6C2", requirement = "Earn 100,000 cumulative Verits (V|) from Quests." },
	{ id = "t064", number = "#064", name = "Harbor Millionaire", category = "Verits & Tarots Economy", hex = "#66BB6A", requirement = "Hold 1,000,000 Verits (V|)." },
	{ id = "t065", number = "#065", name = "Gilded Magnate", category = "Verits & Tarots Economy", hex = "#D6B638", requirement = "Hold 10,000,000 Verits (V|)." },
	{ id = "t066", number = "#066", name = "Vault of the First Sea", category = "Verits & Tarots Economy", hex = "#D6B638", gradientHex2 = "#18D676", requirement = "Hold 25,000,000+ Verits (V|)." },
	{ id = "t067", number = "#067", name = "Tarot Diviner", category = "Verits & Tarots Economy", hex = "#AB47BC", requirement = "Hold 1,000 Tarots." },
	{ id = "t068", number = "#068", name = "Grand Arcana Collector", category = "Verits & Tarots Economy", hex = "#5C6BC0", gradientHex2 = "#D6B638", requirement = "Hold 10,000 Tarots." },
	{ id = "t069", number = "#069", name = "Honest Merchant", category = "Verits & Tarots Economy", hex = "#26A69A", requirement = "Complete a Safe-Zone Trade at a Trading Table." },
	{ id = "t070", number = "#070", name = "Market High Roller", category = "Verits & Tarots Economy", hex = "#D6AE28", requirement = "Win an auction item aboard #21 Floating Market." },
	{ id = "t071", number = "#071", name = "Admiral of the Fleet", category = "Verits & Tarots Economy", hex = "#42A5D9", requirement = "Purchase the Grand Clock Clipper or Starlight Flagship." },
	{ id = "t072", number = "#072", name = "Code Breaker", category = "Verits & Tarots Economy", hex = "#29B6D6", requirement = "Redeem a Promo Code via the HUD Codes menu." },

	-- === CATEGORY 6: SPIRIT HERB MASTERY, GACHA LUCK & WILD TREES (#073 - #084) ===
	{ id = "t073", number = "#073", name = "First Harvest", category = "Spirit Herbs & Gacha", hex = "#D68A80", requirement = "Use your first Spirit Herb." },
	{ id = "t074", number = "#074", name = "Giant Heavy Unleashed", category = "Spirit Herbs & Gacha", hex = "#D69118", requirement = "Unlock any Spirit Herb's G Giant Heavy Finisher." },
	{ id = "t075", number = "#075", name = "One in Two Hundred", category = "Spirit Herbs & Gacha", hex = "#D61E44", gradientHex2 = "#18C9D9", requirement = "Roll a 0.5% Mythical Spirit Herb at the #0 Herb Gacha." },
	{ id = "t076", number = "#076", name = "Legendary Pull", category = "Spirit Herbs & Gacha", hex = "#D66292", requirement = "Roll a 3.2% Legendary Spirit Herb at the Herb Gacha." },
	{ id = "t077", number = "#077", name = "Root Forager", category = "Spirit Herbs & Gacha", hex = "#9CCC65", requirement = "Claim a wild-grown Spirit Herb beneath an island tree." },
	{ id = "t078", number = "#078", name = "Druid of the Three Trees", category = "Spirit Herbs & Gacha", hex = "#18D676", requirement = "Claim 15 wild tree-grown Spirit Herbs across the First Sea." },
	{ id = "t079", number = "#079", name = "Apex Sky-Racer", category = "Spirit Herbs & Gacha", hex = "#D6C818", requirement = "Fly at top speed using Light, Lightning, or Phoenix." },
	{ id = "t080", number = "#080", name = "Domain Architect", category = "Spirit Herbs & Gacha", hex = "#18D6D6", requirement = "Land a Sure-Hit Instant Leap (Gate Herb) or Chain Swap (Surge Field Herb) finisher." },
	{ id = "t081", number = "#081", name = "King of Beasts", category = "Spirit Herbs & Gacha", hex = "#D6A018", requirement = "Unlock the 3D Beast/Hybrid form on a Prime or Mythic Beast Herb." },
	{ id = "t082", number = "#082", name = "Purged of the Curse", category = "Spirit Herbs & Gacha", hex = "#CFD4D8", requirement = "Visit #24 Sunken Sea Ribs on Day 12 and erase an active Spirit Herb." },
	{ id = "t083", number = "#083", name = "Unbound Once More", category = "Spirit Herbs & Gacha", hex = "#B2D2CC", requirement = "Visit #22 Sunken Graveyard on Day 2 and erase your Pathway." },
	{ id = "t084", number = "#084", name = "Seeker of the Second Seal", category = "Spirit Herbs & Gacha", hex = "#B388D9", requirement = "Inspect the Locked Second-Sea Awakening Preview Chamber on #20 Starlight Throne." },

	-- === CATEGORY 7: APEX BOSS SLAYERS (#085 - #099) ===
	{ id = "t085", number = "#085", name = "Fog-Breaker", category = "Apex Boss Slayers", hex = "#CFD8DC", requirement = "Defeat Inspector Gray (#1 North Docks)." },
	{ id = "t086", number = "#086", name = "Anvil Crusher", category = "Apex Boss Slayers", hex = "#D69F3E", requirement = "Defeat High Forgemaster Vulcan (#3 Iron Foundry)." },
	{ id = "t087", number = "#087", name = "Time-Scholar's Rival", category = "Apex Boss Slayers", hex = "#D6CEB2", requirement = "Defeat Dean Cole (#5 Compass Atoll)." },
	{ id = "t088", number = "#088", name = "Bane of the Sands", category = "Apex Boss Slayers", hex = "#D6A261", requirement = "Defeat Emir Khamsin (#7 White Sand Dunes)." },
	{ id = "t089", number = "#089", name = "Outlaw of the Court", category = "Apex Boss Slayers", hex = "#D6B718", requirement = "Defeat High Justiciar Magnus (#8 Stonewall Fort)." },
	{ id = "t090", number = "#090", name = "String-Cutter", category = "Apex Boss Slayers", hex = "#CFCFD4", requirement = "Defeat Master Ren (#10 Puppet Stage Isle)." },
	{ id = "t091", number = "#091", name = "Enlightened Challenger", category = "Apex Boss Slayers", hex = "#4CC9D9", requirement = "Defeat Constellation Sage (#11 Stone Turtle Isle)." },
	{ id = "t092", number = "#092", name = "Storm-Slayer of the Spire", category = "Apex Boss Slayers", hex = "#18A8D9", requirement = "Defeat Bishop Vance (#12 Storm Cathedral)." },
	{ id = "t093", number = "#093", name = "Crater Conqueror", category = "Apex Boss Slayers", hex = "#D63D18", requirement = "Defeat Marshal Kane (#13 Ash Crater Isle)." },
	{ id = "t094", number = "#094", name = "Shatterer of Dreams", category = "Apex Boss Slayers", hex = "#80C8D9", requirement = "Defeat Warden Aurelius (#14 Crystal Glacier)." },
	{ id = "t095", number = "#095", name = "Crimson Hunter", category = "Apex Boss Slayers", hex = "#D61E44", requirement = "Defeat Countess Carmilla (#15 Red Moon Reef)." },
	{ id = "t096", number = "#096", name = "Jailbreaker of Iron Lock", category = "Apex Boss Slayers", hex = "#18C9D9", requirement = "Defeat Warden Grant (#17 Iron Lock Prison)." },
	{ id = "t097", number = "#097", name = "Dragon-Slayer of the Pagodas", category = "Apex Boss Slayers", hex = "#18D676", gradientHex2 = "#D6B638", requirement = "Defeat Blade Master Kenji (#18 Sky Pagodas)." },
	{ id = "t098", number = "#098", name = "Conqueror of the Glow Trench", category = "Apex Boss Slayers", hex = "#C818D9", requirement = "Defeat Sovereign Tenebris (#19 Glow Trench Isle)." },
	{ id = "t099", number = "#099", name = "Dethroner of Starlight", category = "Apex Boss Slayers", hex = "#D6B638", gradientHex2 = "#5A189A", requirement = "Defeat BOTH #20 Final Bosses: Timekeeper Leo & High Scribe Liam." },

	-- === CATEGORY 8: 20-DAY SEA PHENOMENA & SECRET FEATS (#100 - #105) ===
	{ id = "t100", number = "#100", name = "Admiral of Ghost Ships", category = "20-Day Sea Phenomena", hex = "#69D6A4", requirement = "Defeat the Ghost Admiral on Day 2 (#22 Sunken Graveyard)." },
	{ id = "t101", number = "#101", name = "Mirage Walker", category = "20-Day Sea Phenomena", hex = "#D4D4D4", requirement = "Defeat Salt-Baroness Lot on Day 7 (#23 Boiling Salt Flats)." },
	{ id = "t102", number = "#102", name = "Deep-Rib Bone-Reaper", category = "20-Day Sea Phenomena", hex = "#40C4D9", requirement = "Defeat Harpoon-King Ahab on Day 12 (#24 Sunken Sea Ribs)." },
	{ id = "t103", number = "#103", name = "Ice-Ribbon Sky-Rider", category = "20-Day Sea Phenomena", hex = "#18D6B8", gradientHex2 = "#D670A6", requirement = "Cross Day 17's #25 Northern Ice Ribbon." },
	{ id = "t104", number = "#104", name = "Master of the Twelfth Hour", category = "20-Day Sea Phenomena", hex = "#D4AF37", gradientHex2 = "#18C9D9", requirement = "Defeat Grand Clock Keeper during #26 Grand Clock Isle." },
	{ id = "t105", number = "#105", name = "Lord of the Tarot", category = "20-Day Sea Phenomena", hex = "#D6B638", gradientHex2 = "#B388D9", requirement = "Unlock 50+ unique Titles across the First Sea." },

	-- === CATEGORY 9: RACES, RELICS & STAR-TEMPERING (#106 - #120) ===
	{ id = "t106", number = "#106", name = "Bloodline Awakened", category = "Races, Relics & Tempering", hex = "#B0BEC5", requirement = "Roll or awaken any of the 8 Equal-Odds Race Lineages." },
	{ id = "t107", number = "#107", name = "Child of the Red Moon", category = "Races, Relics & Tempering", hex = "#D97373", requirement = "Awaken the Sanguine Race Lineage." },
	{ id = "t108", number = "#108", name = "Iron-Clockwork Automaton", category = "Races, Relics & Tempering", hex = "#90A4AE", requirement = "Awaken the Automaton Race Lineage." },
	{ id = "t109", number = "#109", name = "Tideborn Deepwalker", category = "Races, Relics & Tempering", hex = "#4FC3D9", requirement = "Awaken the Tideborn Race Lineage." },
	{ id = "t110", number = "#110", name = "Sky-Choir Seraph", category = "Races, Relics & Tempering", hex = "#D6C876", requirement = "Awaken the Seraphic Race Lineage." },
	{ id = "t111", number = "#111", name = "Starlight Elf-Scribe", category = "Races, Relics & Tempering", hex = "#80CBC4", requirement = "Awaken the Astral Elf Race Lineage." },
	{ id = "t112", number = "#112", name = "Abyss-Touched Fiend", category = "Races, Relics & Tempering", hex = "#CE93D8", requirement = "Awaken the Umbral Wraith Race Lineage." },
	{ id = "t113", number = "#113", name = "Iron-Blooded Colossus", category = "Races, Relics & Tempering", hex = "#D6B74D", requirement = "Awaken the Mortal Vanguard Race Lineage." },
	{ id = "t114", number = "#114", name = "Tri-Tag Sovereign", category = "Races, Relics & Tempering", hex = "#D6B638", gradientHex2 = "#7C4DD9", requirement = "Activate +8% Tri-Tag Sovereign Resonance (Race + Spirit Herb + Pathway match)." },
	{ id = "t115", number = "#115", name = "Keeper of Bound Relics", category = "Races, Relics & Tempering", hex = "#9575CD", requirement = "Equip your first Bound Relic." },
	{ id = "t116", number = "#116", name = "Curator of Grade-1 Relics", category = "Races, Relics & Tempering", hex = "#D6AB40", gradientHex2 = "#7E57C2", requirement = "Collect 6 unique Bound Relics." },
	{ id = "t117", number = "#117", name = "Vault-Master of Twelve Seals", category = "Races, Relics & Tempering", hex = "#D6B638", gradientHex2 = "#18C9D9", requirement = "Collect all 12 Bound Relics." },
	{ id = "t118", number = "#118", name = "Iron Foundry Apprentice", category = "Races, Relics & Tempering", hex = "#D68A65", requirement = "Star-Temper any weapon at #3 Iron Foundry." },
	{ id = "t119", number = "#119", name = "Five-Star Forge Sovereign", category = "Races, Relics & Tempering", hex = "#D6B84F", gradientHex2 = "#D67043", requirement = "Reach +5 Star-Tempering on any Sword or Gun." },
	{ id = "t120", number = "#120", name = "Unbroken Presence", category = "Races, Relics & Tempering", hex = "#81C4D9", requirement = "Withstand Higher-Rank Presence Suppression and defeat an Apex Boss." },

	-- === CATEGORY 10: NAVAL & SEA MASTERY (#121 - #132) ===
	{ id = "t121", number = "#121", name = "North Docks Helmsman", category = "Naval & Sea Mastery", hex = "#90CAF9", requirement = "Launch your first vessel from any dockside Boat Dealer." },
	{ id = "t122", number = "#122", name = "Armed Monitor Captain", category = "Naval & Sea Mastery", hex = "#B0BEC5", requirement = "Unlock an Armed Naval Vessel with deck turrets." },
	{ id = "t123", number = "#123", name = "Broadside Captain", category = "Naval & Sea Mastery", hex = "#D6B84F", requirement = "Sink a hostile Naval Patrol using ship artillery." },
	{ id = "t124", number = "#124", name = "Chain-Shot Tactician", category = "Naval & Sea Mastery", hex = "#80D2D9", requirement = "Fire Iron, Chain, and Grape tactical ammo modes at sea." },
	{ id = "t125", number = "#125", name = "Waterfall Ascendant", category = "Naval & Sea Mastery", hex = "#4DD0D9", gradientHex2 = "#B388D9", requirement = "Sail vertically up the #16 Skyfall Trench 90-degree waterfall." },
	{ id = "t126", number = "#126", name = "Tempest-Cell Navigator", category = "Naval & Sea Mastery", hex = "#64B5D9", requirement = "Survive a moving Sea Weather Cell in the open ocean." },
	{ id = "t127", number = "#127", name = "Tarot-Chest Privateer", category = "Naval & Sea Mastery", hex = "#D6B638", requirement = "Claim a Naval Tarot Chest from a defeated Sea Fleet." },
	{ id = "t128", number = "#128", name = "Fleet Collector of Nine Hulls", category = "Naval & Sea Mastery", hex = "#4FC3D9", gradientHex2 = "#D6B84F", requirement = "Unlock all 9 First-Sea bespoke vessels." },
	{ id = "t129", number = "#129", name = "Admiral of the Fourteen Ships", category = "Naval & Sea Mastery", hex = "#D6B638", gradientHex2 = "#26C6DA", requirement = "Unlock all 14 bespoke vessels across Seas 1, 2, and 3." },
	{ id = "t130", number = "#130", name = "Aura-Infused Cannoneer", category = "Naval & Sea Mastery", hex = "#9575CD", requirement = "Fire an Aura-infused cannon salvo from a ship turret." },
	{ id = "t131", number = "#131", name = "Grapple Boarder", category = "Naval & Sea Mastery", hex = "#A5D6A7", requirement = "Board an enemy vessel using the Harbor Grapple." },
	{ id = "t132", number = "#132", name = "Calm-Harbor Guardian", category = "Naval & Sea Mastery", hex = "#81C784", requirement = "Dock safely inside a Safe-Harbor Sanctuary after surviving high sea danger." },

	-- === CATEGORY 11: SECRET ORDERS, BOUNTIES & DISCOVERY CODEX (#133 - #145) ===
	{ id = "t133", number = "#133", name = "Founder of the Veil", category = "Secret Orders & Codex", hex = "#B39DDB", requirement = "Found a Secret Order for 5,000 Verits." },
	{ id = "t134", number = "#134", name = "Sworn of the Secret Order", category = "Secret Orders & Codex", hex = "#9FA8DA", requirement = "Join a Secret Order and sail under its Heraldry colors." },
	{ id = "t135", number = "#135", name = "Banner of the Painted Hull", category = "Secret Orders & Codex", hex = "#CE93D8", requirement = "Customize your Secret Order Heraldry tint on a launched ship." },
	{ id = "t136", number = "#136", name = "Contracted Aura Hunter", category = "Secret Orders & Codex", hex = "#D65350", requirement = "Accept an Aura Bounty Contract from the #0 Order Broker." },
	{ id = "t137", number = "#137", name = "Collector of Stolen Aura", category = "Secret Orders & Codex", hex = "#D65252", gradientHex2 = "#D6B638", requirement = "Complete an Aura Bounty Contract (+10% Aura & Verits payout)." },
	{ id = "t138", number = "#138", name = "Sanctuary Sparring Master", category = "Secret Orders & Codex", hex = "#AED581", requirement = "Test your build on the #0 Sanctuary Indestructible DPS Dummy." },
	{ id = "t139", number = "#139", name = "Ten-Thousand-DPS Breaker", category = "Secret Orders & Codex", hex = "#D67043", gradientHex2 = "#D6B84F", requirement = "Reach a 10,000+ Combo Total on the #0 Sanctuary DPS Dummy." },
	{ id = "t140", number = "#140", name = "Mercy-Shield Duelist", category = "Secret Orders & Codex", hex = "#80CBC4", requirement = "Voluntarily clear your 15m PvP Mercy Shield to re-enter combat." },
	{ id = "t141", number = "#141", name = "Quarter-Codex Scholar", category = "Secret Orders & Codex", hex = "#90CAF9", requirement = "Claim the 25% Explorer Discovery Codex Milestone (+100 Tarots)." },
	{ id = "t142", number = "#142", name = "Half-Codex Archivist", category = "Secret Orders & Codex", hex = "#4FC3D9", gradientHex2 = "#B388D9", requirement = "Claim the 50% Explorer Discovery Codex Milestone (+250 Tarots)." },
	{ id = "t143", number = "#143", name = "Three-Quarter Savant", category = "Secret Orders & Codex", hex = "#BA68C8", gradientHex2 = "#D6B84F", requirement = "Claim the 75% Explorer Discovery Codex Milestone (+500 Tarots)." },
	{ id = "t144", number = "#144", name = "All-Knowing Codex Sovereign", category = "Secret Orders & Codex", hex = "#D6B638", gradientHex2 = "#18C9D9", requirement = "Claim the 100% Explorer Discovery Codex Milestone (+1,200 Tarots)." },
	{ id = "t145", number = "#145", name = "Centurion of Titles", category = "Secret Orders & Codex", hex = "#D6B638", gradientHex2 = "#D670A6", requirement = "Unlock 100+ unique Titles across the First Sea." },

	-- === CATEGORY 12: ALCHEMY & CROSS-SEA GUILD TITLES (#146 - #155) ===
	{ id = "t146", number = "#146", name = "Lighthouse Apothecary", category = "Alchemy & Guild", hex = "#64D6D6", requirement = "Brew your first Rank Potion with Alchemist Reid on #2." },
	{ id = "t147", number = "#147", name = "Favored by Convergence", category = "Alchemy & Guild", hex = "#B388D9", requirement = "Loot a personalized Full Rank Potion directly from an Apex Boss." },
	{ id = "t148", number = "#148", name = "Master of Essences", category = "Alchemy & Guild", hex = "#D6B866", requirement = "Drink a Rank 7 Potion to reach the First-Sea Rank Ceiling." },
	{ id = "t149", number = "#149", name = "Grand Alchemist of the Cauldron", category = "Alchemy & Guild", hex = "#4EA8D6", gradientHex2 = "#D6B866", requirement = "Transmute & brew 10 Rank Potions across your career." },
	{ id = "t150", number = "#150", name = "Vessel of Pure Mastery", category = "Alchemy & Guild", hex = "#D8D6C8", gradientHex2 = "#9D4EDD", requirement = "Ascend to Rank 1 by consuming a Sovereign Potion [SEA 2/3 HORIZON]." },
	{ id = "t151", number = "#151", name = "Guild Sovereign of the First Sea", category = "Alchemy & Guild", hex = "#D6B638", gradientHex2 = "#4EA8D6", requirement = "Complete at least one quest on every permanent First-Sea island (#0-#20)." },
	{ id = "t152", number = "#152", name = "High Envoy of Grand Port", category = "Alchemy & Guild", hex = "#90D0D9", gradientHex2 = "#D69F3E", requirement = "Complete at least one quest on every permanent Second-Sea island (Sea2_00-Sea2_14) [SEA 2/3 HORIZON]." },
	{ id = "t153", number = "#153", name = "Grand Chronicler of All Sixty-Three Isles", category = "Alchemy & Guild", hex = "#D6B638", gradientHex2 = "#C77DD9", requirement = "Complete quests across every permanent island and at least one Phenomenon in Sea 1, Sea 2, and Sea 3." },
	{ id = "t154", number = "#154", name = "Herb Collector", category = "Spirit Herbs & Gacha", hex = "#6CC482", gradientHex2 = "#D6B638", requirement = "Discover 25 unique Spirit Herbs in your Discovery Codex." },
	{ id = "t155", number = "#155", name = "Storm Sailor", category = "Naval & Sea Mastery", hex = "#58A8D6", gradientHex2 = "#B8D2D9", requirement = "Navigate through 5 open-sea storms and safely reach harbor." },

	-- === ADMIN / CREATOR WHITELIST TITLES ===
	{ id = "t_admin_creator", number = "#A01", name = "Creator of the Taros", category = "20-Day Sea Phenomena", hex = "#D6B638", gradientHex2 = "#D61E44", requirement = "Server AdminWhitelist Exclusive.", adminOnly = true },
	{ id = "t_admin_seq0", number = "#A02", name = "True Rank 0 Sovereign", category = "Pathway Ranks", hex = "#D8D6C8", gradientHex2 = "#9D4EDD", requirement = "Server AdminWhitelist Exclusive.", adminOnly = true },
	{ id = "t_admin_shinmei", number = "#000", name = "Rank 0 • Architect of Shinmei", category = "Pathway Ranks", hex = "#D9CEAE", gradientHex2 = "#B23876", requirement = "Server AdminWhitelist Developer Exclusive.", adminOnly = true },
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
		return Color3.fromRGB(214, 214, 214)
	end
	local r = math.min(217, tonumber(string.sub(clean, 1, 2), 16) or 214)
	local g = math.min(217, tonumber(string.sub(clean, 3, 4), 16) or 214)
	local b = math.min(217, tonumber(string.sub(clean, 5, 6), 16) or 214)
	return Color3.fromRGB(r, g, b)
end

return TitleRegistry
