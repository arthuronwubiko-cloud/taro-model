class_name GameCatalog
extends RefCounted

## Master data catalog:
## - 30 Original Arcane Paths (+ Unawakened Mortal start)
## - 27 Lines of Work
## - Weighted Race Rolls (Human 55% down to Dragonborn 2%)
## - 60+ mix-and-match cultural/tribal names + native starter attire
## - 46 Weapons, 23 Shields, 5 Grappling Hooks
## - Apex-style Loot Rarities
## - Procedural 3D PBR Material Builder (zero missing textures)

enum LootRarity { COMMON, RARE, EPIC, LEGENDARY, MYTHIC }

const RARITY_NAMES := {
	LootRarity.COMMON: "Common",
	LootRarity.RARE: "Rare",
	LootRarity.EPIC: "Epic",
	LootRarity.LEGENDARY: "Legendary",
	LootRarity.MYTHIC: "Mythic"
}

const RARITY_COLORS := {
	LootRarity.COMMON: Color(0.78, 0.80, 0.84),
	LootRarity.RARE: Color(0.25, 0.58, 0.96),
	LootRarity.EPIC: Color(0.68, 0.34, 0.92),
	LootRarity.LEGENDARY: Color(0.96, 0.74, 0.22),
	LootRarity.MYTHIC: Color(0.94, 0.24, 0.32)
}

const RARITY_DAMAGE_MULT := {
	LootRarity.COMMON: 1.0,
	LootRarity.RARE: 1.25,
	LootRarity.EPIC: 1.55,
	LootRarity.LEGENDARY: 1.95,
	LootRarity.MYTHIC: 2.50
}

enum GrapplingHookType {
	IRON_CLAW,
	PNEUMATIC_STEAM,
	SPIRIT_TETHER,
	CRIMSON_VIPER,
	ASTRAL_ANCHOR
}

const GRAPPLING_HOOK_SPECS := {
	GrapplingHookType.IRON_CLAW: {"name": "Iron Claw Hook", "range": 38.0, "pull": 22.0, "color": Color(0.55, 0.58, 0.62)},
	GrapplingHookType.PNEUMATIC_STEAM: {"name": "Pneumatic Steam Hook", "range": 48.0, "pull": 28.0, "color": Color(0.82, 0.62, 0.28)},
	GrapplingHookType.SPIRIT_TETHER: {"name": "Spirit Tether", "range": 58.0, "pull": 33.0, "color": Color(0.32, 0.85, 0.95)},
	GrapplingHookType.CRIMSON_VIPER: {"name": "Crimson Viper Chain", "range": 52.0, "pull": 36.0, "color": Color(0.88, 0.22, 0.28)},
	GrapplingHookType.ASTRAL_ANCHOR: {"name": "Astral Anchor Line", "range": 70.0, "pull": 42.0, "color": Color(0.95, 0.82, 0.35)}
}

const ARCANE_PATHWAYS: Array[String] = [
	"Unawakened Mortal",
	"Seer of Fog", "Chronos Weaver", "Rift Walker", "Mind Architect", "Solar Herald", "Tempest Sovereign",
	"Ivory Scholar", "Penitent Shade", "Nocturne Veil", "Pale Ferryman", "Dusk Colossus",
	"Calamity Witch", "War Marshal", "Arcane Hermit", "Forge Savant", "Fate Spinner",
	"Verdant Matron", "Crimson Lunar", "Abyssal Maw", "Bound Wraith", "Shadow Sovereign", "Law Arbiter",
	"Mirage Dancer", "Gilded Miser", "Iron Orator", "Ash Nomad", "Waking Dreamer", "Soul Broker",
	"Thorn Penitent", "Star Magistrate"
]

const LINES_OF_WORK: Array[String] = [
	"Blacksmith", "Alchemist", "Bounty Hunter", "Navigator", "Private Investigator",
	"Gunsmith", "Runesmith", "Beast Tamer", "Merchant", "Smuggler",
	"Scholar", "Doctor", "Cook", "Engineer", "Shipwright",
	"Archaeologist", "Diplomat", "Spy", "Watchman", "Miner",
	"Lumberjack", "Herbalist", "Tailor", "Jeweler", "Cartographer",
	"Exorcist", "Chronicler"
]

const RACE_WEIGHTS: Array[Dictionary] = [
	{
		"name": "Human",
		"weight": 55,
		"hp_bonus": 0,
		"spirit_bonus": 0,
		"lineage": "Created in the image of the Prime Architect and freed by the Dawn Sovereign (Solar Herald / Prime Lineage)."
	},
	{
		"name": "Highlander",
		"weight": 14,
		"hp_bonus": 15,
		"spirit_bonus": 5,
		"lineage": "Mortal descendants of the Northern Crags' Iron-Willed clans forged under the War Marshal era (War Marshal Lineage)."
	},
	{
		"name": "Sanguine",
		"weight": 9,
		"hp_bonus": 5,
		"spirit_bonus": 20,
		"lineage": "Descended from the Crimson Matriarch Vespera beneath the Blood-Tide Moon (Crimson Lunar Lineage)."
	},
	{
		"name": "Giant-Kin",
		"weight": 6,
		"hp_bonus": 30,
		"spirit_bonus": 0,
		"lineage": "Descended from the Colossus King Vaelor and the Sunset Bastion of the Old Epoch (Dusk Colossus Lineage)."
	},
	{
		"name": "Ironforge Dwarf",
		"weight": 6,
		"hp_bonus": 25,
		"spirit_bonus": 5,
		"lineage": "Descended from the Deep-Anvil Forgelords beneath the Ironcrag Mountains (Forge Savant Lineage)."
	},
	{
		"name": "Elf-Descendant",
		"weight": 5,
		"hp_bonus": 5,
		"spirit_bonus": 25,
		"lineage": "Descended from the Tide Sovereign Thalassor of the Western Gales (Tempest Sovereign Lineage)."
	},
	{
		"name": "Spirit-Touched",
		"weight": 4,
		"hp_bonus": -10,
		"spirit_bonus": 35,
		"lineage": "Descended from the Ancient Spirit Realm Lords — Ashen Hound Morvath & Cinder-Wing Solara (Nocturne / Pale Ferryman Lineage)."
	},
	{
		"name": "Abyss-Blood",
		"weight": 3,
		"hp_bonus": 15,
		"spirit_bonus": 30,
		"lineage": "Descended from the Brimstone Sovereign Malakor and Twisted Regent Xarath (Abyssal Maw / Bound Wraith Lineage)."
	},
	{
		"name": "Mermen",
		"weight": 5,
		"hp_bonus": 10,
		"spirit_bonus": 25,
		"lineage": "Descended from the Deep-Tide Sovereigns of the Sunken Reefs beneath the Endless Sea (Tempest / Aquatic Lineage)."
	},
	{
		"name": "Dragonborn",
		"weight": 2,
		"hp_bonus": 35,
		"spirit_bonus": 40,
		"lineage": "Descended from the Dream-Wyrm Aurelion and the Astral Scale-Lords (Mind Architect / Ivory Scholar Lineage)."
	}
]

const DRAGONBORN_SUBTLE_VARIANTS: Array[Dictionary] = [
	{"scale_tint": Color(0.58, 0.20, 0.16), "horn_tilt": 16.0, "horn_len": 0.24, "wing_span": 0.62},
	{"scale_tint": Color(0.52, 0.24, 0.18), "horn_tilt": 22.0, "horn_len": 0.27, "wing_span": 0.66},
	{"scale_tint": Color(0.62, 0.26, 0.18), "horn_tilt": 12.0, "horn_len": 0.22, "wing_span": 0.58},
	{"scale_tint": Color(0.48, 0.18, 0.17), "horn_tilt": 19.0, "horn_len": 0.25, "wing_span": 0.64}
]

# Subtle per-individual stature & trait jitter for ALL races (never too different, never identical clones)
const RACE_SUBTLE_SCALE_JITTER: Array[Vector3] = [
	Vector3(0.98, 0.98, 0.98),
	Vector3(1.02, 1.02, 1.01),
	Vector3(1.03, 0.99, 1.02),
	Vector3(0.97, 1.03, 0.98)
]

const ARK_ANIME_SKIN_TONES := {
	"Deep Obsidian Ebony": Color(0.16, 0.10, 0.07),
	"Rich Espresso": Color(0.22, 0.13, 0.09),
	"Mahogany": Color(0.29, 0.17, 0.11),
	"Dark Umber": Color(0.36, 0.22, 0.14),
	"Chestnut": Color(0.44, 0.27, 0.18),
	"Warm Bronze": Color(0.52, 0.34, 0.22),
	"Caramel Honey": Color(0.60, 0.41, 0.27),
	"Golden Amber": Color(0.68, 0.48, 0.33),
	"Olive Tan": Color(0.73, 0.56, 0.40),
	"Sunlit Ochre": Color(0.78, 0.60, 0.45),
	"Warm Sand": Color(0.84, 0.68, 0.54),
	"Light Peach": Color(0.89, 0.74, 0.62),
	"Alabaster": Color(0.93, 0.83, 0.75),
	"Moonlit Porcelain": Color(0.96, 0.90, 0.86)
}

const ARK_ANIME_HAIR_COLORS := {
	"Jet Black": Color(0.07, 0.07, 0.09),
	"Espresso Brown": Color(0.22, 0.13, 0.08),
	"Auburn Copper": Color(0.54, 0.22, 0.10),
	"Crimson Wine": Color(0.58, 0.10, 0.16),
	"Silver Moon": Color(0.82, 0.86, 0.92),
	"Snow White": Color(0.95, 0.96, 0.98),
	"Imperial Gold": Color(0.88, 0.72, 0.24),
	"Cobalt Blue": Color(0.14, 0.32, 0.72),
	"Midnight Teal": Color(0.08, 0.36, 0.42),
	"Emerald Mist": Color(0.14, 0.54, 0.38),
	"Ash Violet": Color(0.48, 0.32, 0.68),
	"Rose Sakura": Color(0.88, 0.52, 0.64)
}

const ARK_ANIME_BUILD_PRESETS := {
	"Athletic": Vector3(1.00, 1.00, 1.00),
	"Tall & Lean": Vector3(0.92, 1.10, 0.92),
	"Broad & Muscular": Vector3(1.20, 1.06, 1.18),
	"Titan Frame": Vector3(1.28, 1.16, 1.24),
	"Compact & Agile": Vector3(0.90, 0.91, 0.90),
	"Slender Noble": Vector3(0.86, 1.04, 0.88),
	"Heavy Vanguard": Vector3(1.16, 1.00, 1.14),
	"Balanced Wanderer": Vector3(1.02, 1.02, 1.02)
}

const HOGWARTS_FACE_PRESETS := {
	"Face 01 · Noble Balanced": {"head_scale": Vector3(1.00, 1.02, 1.00), "jaw_scale": Vector3(0.86, 0.65, 0.84), "eye_size": 0.029, "brow_y": 1.71},
	"Face 02 · Sharp Aristocrat": {"head_scale": Vector3(0.93, 1.08, 0.96), "jaw_scale": Vector3(0.76, 0.72, 0.80), "eye_size": 0.026, "brow_y": 1.72},
	"Face 03 · Strong Jawline": {"head_scale": Vector3(1.06, 1.00, 1.04), "jaw_scale": Vector3(0.98, 0.70, 0.92), "eye_size": 0.027, "brow_y": 1.70},
	"Face 04 · Youthful Stylized": {"head_scale": Vector3(1.02, 0.96, 1.00), "jaw_scale": Vector3(0.78, 0.56, 0.82), "eye_size": 0.036, "brow_y": 1.71},
	"Face 05 · Mystic Angular": {"head_scale": Vector3(0.95, 1.06, 0.98), "jaw_scale": Vector3(0.72, 0.68, 0.82), "eye_size": 0.031, "brow_y": 1.72},
	"Face 06 · Regal Classic": {"head_scale": Vector3(1.02, 1.04, 1.02), "jaw_scale": Vector3(0.88, 0.66, 0.86), "eye_size": 0.030, "brow_y": 1.71},
	"Face 07 · Stoic Warrior": {"head_scale": Vector3(1.08, 1.02, 1.05), "jaw_scale": Vector3(1.02, 0.74, 0.94), "eye_size": 0.025, "brow_y": 1.69},
	"Face 08 · Delicate Scholar": {"head_scale": Vector3(0.94, 0.99, 0.95), "jaw_scale": Vector3(0.74, 0.58, 0.78), "eye_size": 0.033, "brow_y": 1.72},
	"Face 09 · Chiseled Hunter": {"head_scale": Vector3(0.98, 1.05, 1.00), "jaw_scale": Vector3(0.90, 0.72, 0.88), "eye_size": 0.027, "brow_y": 1.70},
	"Face 10 · Warm Round": {"head_scale": Vector3(1.06, 0.97, 1.04), "jaw_scale": Vector3(0.88, 0.60, 0.88), "eye_size": 0.034, "brow_y": 1.71},
	"Face 11 · High-Cheek Seer": {"head_scale": Vector3(0.96, 1.07, 0.98), "jaw_scale": Vector3(0.75, 0.64, 0.80), "eye_size": 0.032, "brow_y": 1.72},
	"Face 12 · Fierce Gladiator": {"head_scale": Vector3(1.10, 1.01, 1.06), "jaw_scale": Vector3(1.04, 0.76, 0.96), "eye_size": 0.026, "brow_y": 1.69},
	"Face 13 · Ancient Bloodline": {"head_scale": Vector3(0.92, 1.10, 0.96), "jaw_scale": Vector3(0.70, 0.70, 0.78), "eye_size": 0.035, "brow_y": 1.73},
	"Face 14 · Fog-City Detective": {"head_scale": Vector3(0.99, 1.04, 1.01), "jaw_scale": Vector3(0.86, 0.68, 0.85), "eye_size": 0.028, "brow_y": 1.71}
}

const HAIR_STYLES: Array[String] = [
	"Victorian Swept",
	"Spiky Anime",
	"Braided Crown",
	"Long Mystic",
	"Locs / Dreadlocks",
	"High Taper Fade",
	"Twin Anime Tails",
	"Messy Shonen",
	"Slicked Aristocrat",
	"Afro Halo",
	"Samurai Topknot",
	"Swept Fringe"
]

const EYE_COLORS := {
	"Amber Gold": Color(0.95, 0.78, 0.28),
	"Crimson Moon": Color(0.92, 0.20, 0.26),
	"Astral Cyan": Color(0.28, 0.88, 0.98),
	"Emerald": Color(0.22, 0.82, 0.44),
	"Mystic Violet": Color(0.72, 0.36, 0.96),
	"Obsidian": Color(0.14, 0.14, 0.18),
	"Storm Sapphire": Color(0.18, 0.48, 0.96),
	"Sunset Copper": Color(0.94, 0.46, 0.18),
	"Silver Mist": Color(0.84, 0.88, 0.94),
	"Rose Quartz": Color(0.95, 0.48, 0.72),
	"Toxic Jade": Color(0.36, 0.96, 0.42),
	"Honey Hazel": Color(0.76, 0.56, 0.22),
	"Void Indigo": Color(0.26, 0.16, 0.68),
	"Solar White": Color(0.98, 0.98, 0.92)
}

const FACIAL_FEATURES_AND_PIERCINGS: Array[String] = [
	"None",
	"Crystal Monocle",
	"Gold Nose Ring",
	"Twin Brow Piercings",
	"Lip & Chin Studs",
	"Anime Cheek Cross-Scar",
	"Forehead Mystic Scar",
	"Royal Tribal Paint Marks",
	"Glowing Rune Cheek Sigil",
	"Under-Eye Shadow Liner"
]

const OUTFIT_PALETTES := {
	"Midnight Victorian": {"coat": Color(0.13, 0.16, 0.24), "accent": Color(0.78, 0.64, 0.26)},
	"Royal Indigo (Agbada)": {"coat": Color(0.16, 0.22, 0.48), "accent": Color(0.92, 0.78, 0.32)},
	"Crimson Order (Isiagu)": {"coat": Color(0.46, 0.10, 0.14), "accent": Color(0.90, 0.74, 0.24)},
	"Emerald Forest": {"coat": Color(0.12, 0.30, 0.22), "accent": Color(0.82, 0.72, 0.42)},
	"Ivory & Gold": {"coat": Color(0.82, 0.79, 0.72), "accent": Color(0.85, 0.66, 0.18)},
	"Shadow Slate": {"coat": Color(0.16, 0.17, 0.19), "accent": Color(0.36, 0.76, 0.92)},
	"Midnight Velvet": {"coat": Color(0.18, 0.10, 0.26), "accent": Color(0.86, 0.84, 0.92)},
	"Sunburst Brass": {"coat": Color(0.44, 0.26, 0.10), "accent": Color(0.98, 0.82, 0.28)},
	"Storm Navy": {"coat": Color(0.08, 0.20, 0.36), "accent": Color(0.46, 0.86, 0.98)},
	"Ash & Obsidian": {"coat": Color(0.09, 0.09, 0.10), "accent": Color(0.86, 0.22, 0.26)}
}

const STARTER_HEADGEAR: Array[String] = [
	"None",
	"Victorian Top Hat",
	"Tribal Fila / Cap",
	"Brass Steam Goggles",
	"Mystic Cowl",
	"Captain Tricorne",
	"Silver Circlet",
	"Hunter Mask"
]

const CULTURAL_NAME_POOLS := {
	"Yoruba": {
		"attire": "Woven Agbada & Fila",
		"first": ["Adebayo", "Olumide", "Tunde", "Folake", "Ayodele", "Bamidele", "Yewande", "Kolawole"],
		"last": ["Ogunleye", "Adeyemi", "Balogun", "Fashola", "Oladipo", "Akinola", "Babangida", "Olatunji"]
	},
	"Igbo": {
		"attire": "Isiagu Lion-Head Tunic",
		"first": ["Chinedu", "Ngozi", "Obinna", "Amara", "Ikechukwu", "Adaeze", "Emeka", "Chidinma"],
		"last": ["Okafor", "Nwosu", "Eze", "Okonkwo", "Uche", "Nwachukwu", "Onwubiko", "Ibe"]
	},
	"Hausa": {
		"attire": "Embroidered Babban Riga",
		"first": ["Ibrahim", "Amina", "Sadiq", "Zainab", "Usman", "Fatima", "Kabiru", "Hauwa"],
		"last": ["Danjuma", "Bello", "Suleiman", "Abubakar", "Garba", "Musa", "Yakubu", "Shehu"]
	},
	"Fulani": {
		"attire": "Indigo Nomad Tunic & Staff",
		"first": ["Buba", "Hafsat", "Modibbo", "Aisha", "Jauro", "Mariama", "Saliu", "Binta"],
		"last": ["Jallo", "Diallo", "Bah", "Barry", "Sow", "Wane", "Lamido", "Tukur"]
	},
	"Zulu": {
		"attire": "Beaded Nguni Mantle",
		"first": ["Sipho", "Thandi", "Bongani", "Nomsa", "Mandla", "Zanele", "Sibusiso", "Lindiwe"],
		"last": ["Dlamini", "Nkosi", "Khumalo", "Mthembu", "Ndlovu", "Buthelezi", "Zulu", "Mkhize"]
	},
	"Swahili": {
		"attire": "Coastal Kanzu & Kofia",
		"first": ["Juma", "Amani", "Bakari", "Neema", "Baraka", "Zuri", "Hassan", "Subira"],
		"last": ["Mwangi", "Ochieng", "Khamis", "Njoroge", "Salim", "Omari", "Mussa", "Karanja"]
	},
	"European": {
		"attire": "Victorian Trenchcoat & Top Hat",
		"first": ["Arthur", "Clara", "Edmund", "Beatrice", "Julian", "Evelyn", "Sebastian", "Helena"],
		"last": ["Ashford", "Blackwood", "Sterling", "Hawthorne", "Mercer", "Vane", "Aldridge", "Sinclair"]
	},
	"Asian": {
		"attire": "Silk Scholar Robes & Sash",
		"first": ["Kenji", "Lin", "Ren", "Mei", "Haruto", "Sora", "Jian", "Hana"],
		"last": ["Liang", "Chen", "Takahashi", "Kwon", "Sato", "Wei", "Zhang", "Nakamura"]
	}
}

const WEAPON_3D_PBR_TEXTURE_PROFILES := {
	"FORGED_STEEL_BLADE": {
		"albedo": Color(0.66, 0.70, 0.75),
		"metallic": 0.92,
		"roughness": 0.28,
		"normal_scale": 1.2,
		"emission": Color(0.0, 0.0, 0.0),
		"noise_freq": 0.08
	},
	"GUNMETAL_AND_WALNUT": {
		"albedo": Color(0.28, 0.30, 0.34),
		"metallic": 0.85,
		"roughness": 0.36,
		"normal_scale": 1.15,
		"emission": Color(0.10, 0.35, 0.45),
		"noise_freq": 0.06
	},
	"ARCANE_CRYSTAL_AND_GOLD": {
		"albedo": Color(0.84, 0.68, 0.26),
		"metallic": 0.78,
		"roughness": 0.22,
		"normal_scale": 1.3,
		"emission": Color(0.28, 0.80, 0.96),
		"noise_freq": 0.12
	},
	"TIMBER_LEATHER_AND_BONE": {
		"albedo": Color(0.46, 0.31, 0.19),
		"metallic": 0.04,
		"roughness": 0.76,
		"normal_scale": 1.25,
		"emission": Color(0.0, 0.0, 0.0),
		"noise_freq": 0.05
	}
}

static func build_noise_texture(seed_value: int, frequency: float, octaves: int, as_normal_map: bool = false, texture_size: int = 128) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves

	var texture := NoiseTexture2D.new()
	texture.width = texture_size
	texture.height = texture_size
	texture.as_normal_map = as_normal_map
	texture.bump_strength = 2.0 if as_normal_map else 1.0
	texture.noise = noise
	return texture

## 46 Weapons spanning Spartan melee, firearms, arcane, and crossbows
const WEAPONS: Array[Dictionary] = [
	{"name": "Iron Shortsword", "type": "melee", "dmg": 18, "lvl": 1, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Longsword", "type": "melee", "dmg": 24, "lvl": 3, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Katana", "type": "melee", "dmg": 28, "lvl": 5, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Saber", "type": "melee", "dmg": 26, "lvl": 4, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Rapier", "type": "melee", "dmg": 22, "lvl": 3, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Greatsword", "type": "melee", "dmg": 42, "lvl": 10, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Claymore", "type": "melee", "dmg": 45, "lvl": 12, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Dagger", "type": "melee", "dmg": 15, "lvl": 1, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Parrying Dagger", "type": "melee", "dmg": 16, "lvl": 4, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Battleaxe", "type": "melee", "dmg": 38, "lvl": 8, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Halberd", "type": "melee", "dmg": 40, "lvl": 11, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Pike", "type": "melee", "dmg": 32, "lvl": 6, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Lance", "type": "melee", "dmg": 44, "lvl": 14, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Warhammer", "type": "melee", "dmg": 46, "lvl": 12, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Flanged Mace", "type": "melee", "dmg": 30, "lvl": 6, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Morningstar", "type": "melee", "dmg": 34, "lvl": 8, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Quarterstaff", "type": "melee", "dmg": 20, "lvl": 1, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Glaive", "type": "melee", "dmg": 36, "lvl": 9, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Scythe", "type": "melee", "dmg": 41, "lvl": 15, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Kukri", "type": "melee", "dmg": 23, "lvl": 4, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Machete", "type": "melee", "dmg": 24, "lvl": 3, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Nguni Assegai Spear", "type": "melee", "dmg": 29, "lvl": 5, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Yoruba Ida Sword", "type": "melee", "dmg": 33, "lvl": 7, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Segmented Whip-Sword", "type": "melee", "dmg": 48, "lvl": 24, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Twin Hook-Swords", "type": "melee", "dmg": 43, "lvl": 20, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Meteor Hammer", "type": "melee", "dmg": 52, "lvl": 29, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Flintlock Pistol", "type": "firearm", "dmg": 26, "lvl": 2, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Six-Chamber Revolver", "type": "firearm", "dmg": 34, "lvl": 5, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Silver-Lined Revolver", "type": "firearm", "dmg": 42, "lvl": 10, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Coach Shotgun", "type": "firearm", "dmg": 54, "lvl": 9, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Lever Carbine", "type": "firearm", "dmg": 44, "lvl": 15, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Bolt-Action Rifle", "type": "firearm", "dmg": 62, "lvl": 18, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Spirit-Scope Marksman", "type": "firearm", "dmg": 78, "lvl": 25, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Clockwork SMG", "type": "firearm", "dmg": 22, "lvl": 16, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Gatling Crank Gun", "type": "firearm", "dmg": 32, "lvl": 35, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Steam Blunderbuss", "type": "firearm", "dmg": 58, "lvl": 14, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Shortbow", "type": "crossbow", "dmg": 22, "lvl": 1, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Longbow", "type": "crossbow", "dmg": 34, "lvl": 7, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Hand Crossbow", "type": "crossbow", "dmg": 26, "lvl": 4, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Siege Arbalest", "type": "crossbow", "dmg": 66, "lvl": 19, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Grappling Crossbow", "type": "crossbow", "dmg": 28, "lvl": 6, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Spirit Wand", "type": "arcane", "dmg": 25, "lvl": 3, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Runic Staff", "type": "arcane", "dmg": 38, "lvl": 9, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Crystal Focus Orb", "type": "arcane", "dmg": 44, "lvl": 13, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Sun-Emblem Scepter", "type": "arcane", "dmg": 56, "lvl": 22, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Dragonsteel Astral Blade", "type": "arcane", "dmg": 84, "lvl": 40, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	# Gauntlets & Fighting Claws (46..53)
	{"name": "Iron Knuckle Gauntlets", "type": "gauntlet", "dmg": 26, "lvl": 2, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Brass Steam-Fist Gauntlets", "type": "gauntlet", "dmg": 38, "lvl": 10, "profile": "GUNMETAL_AND_WALNUT"},
	{"name": "Dragonscale Cestus Gauntlets", "type": "gauntlet", "dmg": 58, "lvl": 24, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Obsidian Oni-Brawler Gauntlets", "type": "gauntlet", "dmg": 76, "lvl": 34, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Steel Tiger Claws", "type": "claw", "dmg": 24, "lvl": 3, "profile": "FORGED_STEEL_BLADE"},
	{"name": "Raptor-Talon Fighting Claws", "type": "claw", "dmg": 40, "lvl": 12, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Mermen Coral-Fang Claws", "type": "claw", "dmg": 54, "lvl": 20, "profile": "ARCANE_CRYSTAL_AND_GOLD"},
	{"name": "Astral Shadow-Reaper Claws", "type": "claw", "dmg": 80, "lvl": 36, "profile": "ARCANE_CRYSTAL_AND_GOLD"}
]

## 14 Wearable Armor Sets (Defense Reduction + Max HP Bonus + Visual Coat Color)
const ARMORS: Array[Dictionary] = [
	{"name": "Leather Trenchcoat",        "def": 0.08, "hp_bonus": 10,  "price": 45,  "color": Color(0.32, 0.22, 0.16)},
	{"name": "Ironspire Watch Coat",      "def": 0.12, "hp_bonus": 18,  "price": 65,  "color": Color(0.16, 0.22, 0.34)},
	{"name": "Chainmail Hauberk",         "def": 0.16, "hp_bonus": 25,  "price": 85,  "color": Color(0.52, 0.55, 0.60)},
	{"name": "Whisperwoods Ranger Garb",  "def": 0.18, "hp_bonus": 30,  "price": 95,  "color": Color(0.16, 0.36, 0.20)},
	{"name": "Sunscorch Desert Mail",     "def": 0.20, "hp_bonus": 35,  "price": 110, "color": Color(0.74, 0.54, 0.28)},
	{"name": "Frostpeak Fur-Plate",       "def": 0.24, "hp_bonus": 45,  "price": 130, "color": Color(0.68, 0.78, 0.88)},
	{"name": "Tinkertown Brass Exo-Plate","def": 0.28, "hp_bonus": 55, "price": 155, "color": Color(0.66, 0.48, 0.20)},
	{"name": "Mermen Abyssal Scale-Mail", "def": 0.30, "hp_bonus": 60, "price": 170, "color": Color(0.12, 0.48, 0.54)},
	{"name": "Sanguine Crimson Vestments","def": 0.32, "hp_bonus": 65, "price": 185, "color": Color(0.54, 0.12, 0.18)},
	{"name": "Steel Knight Cuirass",      "def": 0.35, "hp_bonus": 75, "price": 210, "color": Color(0.64, 0.68, 0.74)},
	{"name": "Oni Hanpon War-Armor",      "def": 0.38, "hp_bonus": 90, "price": 240, "color": Color(0.66, 0.14, 0.14)},
	{"name": "Oni Tennen Spirit-Suit",    "def": 0.40, "hp_bonus": 100, "price": 265, "color": Color(0.18, 0.16, 0.36)},
	{"name": "Dragonsteel Sovereign Plate","def": 0.44,"hp_bonus": 125, "price": 310, "color": Color(0.42, 0.14, 0.14)},
	{"name": "Astral Archon Regalia",     "def": 0.48, "hp_bonus": 150, "price": 360, "color": Color(0.18, 0.28, 0.46)}
]

## 23 Shields
const SHIELDS: Array[String] = [
	"Wooden Buckler", "Rawhide Targe", "Nguni Cowhide Shield", "Iron Buckler",
	"Steel Heater Shield", "Kite Shield", "Tower Shield", "Pavise Shield",
	"Spiked Targe", "Bronze Hoplon", "Lantern Shield", "Riot Brass Shield",
	"Runed Ward Buckler", "Silver Exorcist Kite", "Steam-Piston Wall", "Gilded Sun Aegis",
	"Abyssal Bone Greatshield", "Astral Prism Ward", "Dragonscale Bulwark", "Clockwork Buckler",
	"Shadow-Weave Barrier", "Crimson Oath Shield", "Emperor's Bastion"
]

static func roll_weighted_race() -> Dictionary:
	var total := 0
	for r in RACE_WEIGHTS:
		total += int(r["weight"])
	var roll := randi_range(1, total)
	var acc := 0
	for r in RACE_WEIGHTS:
		acc += int(r["weight"])
		if roll <= acc:
			return r
	return RACE_WEIGHTS[0]

static func random_cultural_identity(culture: String = "") -> Dictionary:
	var keys := CULTURAL_NAME_POOLS.keys()
	var chosen_culture := culture if CULTURAL_NAME_POOLS.has(culture) else String(keys[randi() % keys.size()])
	var pool: Dictionary = CULTURAL_NAME_POOLS[chosen_culture]
	var first_list: Array = pool["first"]
	var last_list: Array = pool["last"]
	return {
		"culture": chosen_culture,
		"name": "%s %s" % [first_list[randi() % first_list.size()], last_list[randi() % last_list.size()]],
		"attire": pool["attire"]
	}

static func build_pbr_material(profile_key: String, rarity: int = LootRarity.COMMON) -> StandardMaterial3D:
	var spec: Dictionary = WEAPON_3D_PBR_TEXTURE_PROFILES.get(profile_key, WEAPON_3D_PBR_TEXTURE_PROFILES["FORGED_STEEL_BLADE"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = spec["albedo"]
	mat.metallic = float(spec["metallic"])
	mat.roughness = float(spec["roughness"])

	var noise := FastNoiseLite.new()
	noise.frequency = float(spec["noise_freq"])
	noise.fractal_octaves = 3

	var normal_tex := NoiseTexture2D.new()
	normal_tex.width = 256
	normal_tex.height = 256
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = float(spec["normal_scale"]) * 4.0
	normal_tex.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = float(spec["normal_scale"])

	var base_emission: Color = spec["emission"]
	if rarity >= LootRarity.EPIC or base_emission.v > 0.05:
		mat.emission_enabled = true
		var rarity_tint: Color = RARITY_COLORS.get(rarity, Color.WHITE)
		mat.emission = base_emission.lerp(rarity_tint, 0.55) if base_emission.v > 0.05 else rarity_tint * 0.45
		mat.emission_energy_multiplier = 0.6 + float(rarity) * 0.35

	return mat
