class_name GameCatalog
extends RefCounted

## Master data catalog:
## - 30 Original Arcane Paths (+ Unawakened Mortal start)
## - 27 Lines of Work
## - Weighted Race Rolls (Human 55% down to Dragonborn 2%)
## - 60+ mix-and-match cultural/tribal names + native starter attire
## - 54 Weapons, 23 Shields, 5 Grappling Hooks, 14 Armors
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
	LootRarity.COMMON: Color(0.780, 0.800, 0.839),    # #C7CCD6 Factory Matte
	LootRarity.RARE: Color(0.149, 0.549, 0.961),      # #268CF5 Cobalt Tactical
	LootRarity.EPIC: Color(0.659, 0.239, 0.961),      # #A83DF5 Void Plum Anodized
	LootRarity.LEGENDARY: Color(0.969, 0.725, 0.141), # #F7B924 Solar Gold-Leaf
	LootRarity.MYTHIC: Color(0.949, 0.149, 0.220)     # #F22638 Crimson Heirloom
}

## Apex Legends-inspired 5-tier weapon, armor, shield, hook, and item colorway rules.
const APEX_RARITY_STYLES := {
	LootRarity.COMMON: {
		"name": "Common",
		"theme": "Factory Matte",
		"hex": "#C7CCD6",
		"primary_tint": Color(0.72, 0.75, 0.80),
		"trim_accent": Color(0.780, 0.800, 0.839),
		"secondary_tone": Color(0.36, 0.38, 0.42),
		"tint_blend": 0.10,
		"metallic_delta": -0.08,
		"roughness_delta": 0.09,
		"emission_energy": 0.0
	},
	LootRarity.RARE: {
		"name": "Rare",
		"theme": "Cobalt Tactical",
		"hex": "#268CF5",
		"primary_tint": Color(0.149, 0.549, 0.961),
		"trim_accent": Color(0.26, 0.72, 1.00),
		"secondary_tone": Color(0.11, 0.24, 0.46),
		"tint_blend": 0.34,
		"metallic_delta": 0.04,
		"roughness_delta": -0.05,
		"emission_energy": 0.38
	},
	LootRarity.EPIC: {
		"name": "Epic",
		"theme": "Void Plum Anodized",
		"hex": "#A83DF5",
		"primary_tint": Color(0.659, 0.239, 0.961),
		"trim_accent": Color(0.84, 0.34, 1.00),
		"secondary_tone": Color(0.24, 0.10, 0.38),
		"tint_blend": 0.50,
		"metallic_delta": 0.09,
		"roughness_delta": -0.11,
		"emission_energy": 0.95
	},
	LootRarity.LEGENDARY: {
		"name": "Legendary",
		"theme": "Solar Gold-Leaf",
		"hex": "#F7B924",
		"primary_tint": Color(0.969, 0.725, 0.141),
		"trim_accent": Color(1.00, 0.85, 0.30),
		"secondary_tone": Color(0.14, 0.13, 0.16),
		"tint_blend": 0.62,
		"metallic_delta": 0.14,
		"roughness_delta": -0.17,
		"emission_energy": 1.50
	},
	LootRarity.MYTHIC: {
		"name": "Mythic",
		"theme": "Crimson Heirloom",
		"hex": "#F22638",
		"primary_tint": Color(0.949, 0.149, 0.220),
		"trim_accent": Color(1.00, 0.28, 0.34),
		"secondary_tone": Color(0.12, 0.04, 0.08),
		"tint_blend": 0.74,
		"metallic_delta": 0.18,
		"roughness_delta": -0.22,
		"emission_energy": 2.25
	}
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

## 54 Weapons spanning Spartan melee, firearms, bows, crossbows, arcane, gauntlets, and claws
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
	{"name": "Shortbow", "type": "bow", "dmg": 22, "lvl": 1, "profile": "TIMBER_LEATHER_AND_BONE"},
	{"name": "Longbow", "type": "bow", "dmg": 34, "lvl": 7, "profile": "TIMBER_LEATHER_AND_BONE"},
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

## Canonical semantic mapping of all 54 WEAPONS to their matching 3D manifest GLBs (wpn_01..54)
const WEAPON_ASSET_ID_MAP := {
	"Iron Shortsword": "wpn_01",
	"Longsword": "wpn_28",
	"Katana": "wpn_06",
	"Saber": "wpn_02",
	"Rapier": "wpn_04",
	"Greatsword": "wpn_49",
	"Claymore": "wpn_05",
	"Dagger": "wpn_10",
	"Parrying Dagger": "wpn_09",
	"Battleaxe": "wpn_11",
	"Halberd": "wpn_17",
	"Pike": "wpn_18",
	"Lance": "wpn_19",
	"Warhammer": "wpn_14",
	"Flanged Mace": "wpn_15",
	"Morningstar": "wpn_16",
	"Quarterstaff": "wpn_21",
	"Glaive": "wpn_22",
	"Scythe": "wpn_12",
	"Kukri": "wpn_08",
	"Machete": "wpn_13",
	"Nguni Assegai Spear": "wpn_20",
	"Yoruba Ida Sword": "wpn_07",
	"Segmented Whip-Sword": "wpn_03",
	"Twin Hook-Swords": "wpn_50",
	"Meteor Hammer": "wpn_53",
	"Flintlock Pistol": "wpn_33",
	"Six-Chamber Revolver": "wpn_32",
	"Silver-Lined Revolver": "wpn_41",
	"Coach Shotgun": "wpn_34",
	"Lever Carbine": "wpn_36",
	"Bolt-Action Rifle": "wpn_37",
	"Spirit-Scope Marksman": "wpn_38",
	"Clockwork SMG": "wpn_39",
	"Gatling Crank Gun": "wpn_40",
	"Steam Blunderbuss": "wpn_35",
	"Shortbow": "wpn_47",
	"Longbow": "wpn_48",
	"Hand Crossbow": "wpn_51",
	"Siege Arbalest": "wpn_52",
	"Grappling Crossbow": "wpn_54",
	"Spirit Wand": "wpn_44",
	"Runic Staff": "wpn_42",
	"Crystal Focus Orb": "wpn_45",
	"Sun-Emblem Scepter": "wpn_43",
	"Dragonsteel Astral Blade": "wpn_46",
	"Iron Knuckle Gauntlets": "wpn_24",
	"Brass Steam-Fist Gauntlets": "wpn_26",
	"Dragonscale Cestus Gauntlets": "wpn_25",
	"Obsidian Oni-Brawler Gauntlets": "wpn_30",
	"Steel Tiger Claws": "wpn_27",
	"Raptor-Talon Fighting Claws": "wpn_29",
	"Mermen Coral-Fang Claws": "wpn_23",
	"Astral Shadow-Reaper Claws": "wpn_31"
}

## 14 Wearable Armor Sets (Defense Reduction + Max HP Bonus + Visual Coat Color)
const ARMORS: Array[Dictionary] = [
	{"name": "Leather Trenchcoat",        "def": 0.08, "hp_bonus": 10,  "price": 45,  "color": Color(0.32, 0.22, 0.16)},
	{"name": "Ironspire Watch Coat",      "def": 0.12, "hp_bonus": 18,  "price": 65,  "color": Color(0.16, 0.22, 0.34)},
	{"name": "Chainmail Hauberk",         "def": 0.16, "hp_bonus": 25,  "price": 85,  "color": Color(0.52, 0.55, 0.60)},
	{"name": "Whisperwoods Ranger Garb",  "def": 0.18, "hp_bonus": 30,  "price": 95,  "color": Color(0.16, 0.36, 0.20)},
	{"name": "Sunscorch Desert Mail",     "def": 0.20, "hp_bonus": 35,  "price": 110, "color": Color(0.74, 0.54, 0.28)},
	{"name": "Frostpeak Fur-Plate",       "def": 0.24, "hp_bonus": 45,  "price": 130, "color": Color(0.68, 0.78, 0.88)},
	{"name": "Tinkertown Brass Exo-Plate","def": 0.28, "hp_bonus": 55,  "price": 155, "color": Color(0.66, 0.48, 0.20)},
	{"name": "Mermen Abyssal Scale-Mail", "def": 0.30, "hp_bonus": 60,  "price": 170, "color": Color(0.12, 0.48, 0.54)},
	{"name": "Sanguine Crimson Vestments","def": 0.32, "hp_bonus": 65,  "price": 185, "color": Color(0.54, 0.12, 0.18)},
	{"name": "Steel Knight Cuirass",      "def": 0.35, "hp_bonus": 75,  "price": 210, "color": Color(0.64, 0.68, 0.74)},
	{"name": "Oni Hanpon War-Armor",      "def": 0.38, "hp_bonus": 90,  "price": 240, "color": Color(0.66, 0.14, 0.14)},
	{"name": "Oni Tennen Spirit-Suit",    "def": 0.40, "hp_bonus": 100, "price": 265, "color": Color(0.18, 0.16, 0.36)},
	{"name": "Dragonsteel Sovereign Plate","def": 0.44,"hp_bonus": 125, "price": 310, "color": Color(0.42, 0.14, 0.14)},
	{"name": "Astral Archon Regalia",     "def": 0.48, "hp_bonus": 150, "price": 360, "color": Color(0.18, 0.28, 0.46)}
]

## Canonical semantic mapping of all 14 ARMORS to their true matching armor GLBs (arm_01..14)
const ARMOR_ASSET_ID_MAP := {
	"Leather Trenchcoat": "arm_01",
	"Ironspire Watch Coat": "arm_02",
	"Whisperwoods Ranger Garb": "arm_03",
	"Chainmail Hauberk": "arm_04",
	"Sunscorch Desert Mail": "arm_05",
	"Frostpeak Fur-Plate": "arm_06",
	"Tinkertown Brass Exo-Plate": "arm_07",
	"Steel Knight Cuirass": "arm_08",
	"Mermen Abyssal Scale-Mail": "arm_09",
	"Sanguine Crimson Vestments": "arm_10",
	"Oni Hanpon War-Armor": "arm_11",
	"Oni Tennen Spirit-Suit": "arm_12",
	"Dragonsteel Sovereign Plate": "arm_13",
	"Astral Archon Regalia": "arm_14"
}

const HOOK_ASSET_ID_MAP := {
	"Iron Claw Hook": "hook_01",
	"Pneumatic Steam Hook": "hook_02",
	"Spirit Tether": "hook_03",
	"Crimson Viper Chain": "hook_04",
	"Astral Anchor Line": "hook_05"
}

const RACE_ASSET_ID_MAP := {
	"Human": "studio/human_male",
	"Highlander": "studio/human_male_hero",
	"Sanguine": "studio/human_female_hero",
	"Giant-Kin": "studio/human_male_full",
	"Ironforge Dwarf": "studio/human_male_full",
	"Elf-Descendant": "studio/human_female",
	"Spirit-Touched": "studio/human_female_hero",
	"Abyss-Blood": "studio/human_male_hero",
	"Mermen": "studio/human_female_full",
	"Dragonborn": "studio/human_male_full"
}

const ATTIRE_ASSET_ID_MAP := {
	"Woven Agbada & Fila": "att_01",
	"Isiagu Lion-Head Tunic": "att_02",
	"Embroidered Babban Riga": "att_03",
	"Indigo Nomad Tunic": "att_04",
	"Indigo Nomad Tunic & Staff": "att_04",
	"Beaded Nguni Mantle": "att_05",
	"Coastal Kanzu": "att_06",
	"Coastal Kanzu & Kofia": "att_06",
	"Victorian Trenchcoat": "att_07",
	"Victorian Trenchcoat & Top Hat": "att_07",
	"Silk Scholar Robes": "att_08",
	"Silk Scholar Robes & Sash": "att_08"
}

## 23 Shields
const SHIELDS: Array[String] = [
	"Wooden Buckler", "Rawhide Targe", "Nguni Cowhide Shield", "Iron Buckler",
	"Steel Heater Shield", "Kite Shield", "Tower Shield", "Pavise Shield",
	"Spiked Targe", "Bronze Hoplon", "Lantern Shield", "Riot Brass Shield",
	"Runed Ward Buckler", "Silver Exorcist Kite", "Steam-Piston Wall", "Gilded Sun Aegis",
	"Abyssal Bone Greatshield", "Astral Prism Ward", "Dragonscale Bulwark", "Clockwork Buckler",
	"Shadow-Weave Barrier", "Crimson Oath Shield", "Emperor's Bastion"
]

## Base surface colors corresponding index-for-index with SHIELDS (23)
const SHIELD_BASE_COLORS: Array[Color] = [
	Color(0.46, 0.30, 0.16), # Wooden Buckler
	Color(0.62, 0.44, 0.24), # Rawhide Targe
	Color(0.54, 0.24, 0.18), # Nguni Cowhide Shield
	Color(0.38, 0.40, 0.44), # Iron Buckler
	Color(0.60, 0.64, 0.70), # Steel Heater Shield
	Color(0.26, 0.36, 0.56), # Kite Shield
	Color(0.42, 0.45, 0.50), # Tower Shield
	Color(0.34, 0.22, 0.14), # Pavise Shield
	Color(0.28, 0.28, 0.32), # Spiked Targe
	Color(0.72, 0.52, 0.22), # Bronze Hoplon
	Color(0.68, 0.56, 0.28), # Lantern Shield
	Color(0.76, 0.58, 0.20), # Riot Brass Shield
	Color(0.32, 0.64, 0.72), # Runed Ward Buckler
	Color(0.84, 0.86, 0.92), # Silver Exorcist Kite
	Color(0.44, 0.34, 0.20), # Steam-Piston Wall
	Color(0.90, 0.72, 0.22), # Gilded Sun Aegis
	Color(0.64, 0.60, 0.54), # Abyssal Bone Greatshield
	Color(0.36, 0.52, 0.90), # Astral Prism Ward
	Color(0.56, 0.14, 0.16), # Dragonscale Bulwark
	Color(0.74, 0.44, 0.20), # Clockwork Buckler
	Color(0.22, 0.14, 0.34), # Shadow-Weave Barrier
	Color(0.68, 0.14, 0.20), # Crimson Oath Shield
	Color(0.24, 0.32, 0.56)  # Emperor's Bastion
]

## Default Apex rarity tiers for crafting materials, consumables, shared drops, and species special drops
const ITEM_BASE_RARITY := {
	# Starter & Crafting Resources
	"Hardwood": LootRarity.COMMON,
	"Iron Ingot": LootRarity.COMMON,
	"Moonlight Herb": LootRarity.RARE,
	"Spirit Crystal": LootRarity.EPIC,
	"Astral Essence": LootRarity.LEGENDARY,
	"Ration Pack": LootRarity.COMMON,
	"Purified Water": LootRarity.COMMON,
	"Health Potion": LootRarity.RARE,
	"Spirit Elixir": LootRarity.EPIC,
	# Shared Classification Drops (16)
	"Monster Hide": LootRarity.COMMON,
	"Raw Prime Meat": LootRarity.COMMON,
	"Chitin Plate": LootRarity.COMMON,
	"Venom Sac": LootRarity.RARE,
	"Brass Gear": LootRarity.RARE,
	"Steam Core": LootRarity.EPIC,
	"Sun-Baked Scale": LootRarity.COMMON,
	"Fang Shard": LootRarity.RARE,
	"Sea Pearl": LootRarity.RARE,
	"Abyssal Fin": LootRarity.EPIC,
	"Spirit Essence": LootRarity.RARE,
	"Astral Dust": LootRarity.EPIC,
	"Oni Horn": LootRarity.EPIC,
	"Cursed Talisman": LootRarity.EPIC,
	"Dragon Scale": LootRarity.LEGENDARY,
	"Ember Gland": LootRarity.LEGENDARY,
	# Species Special Drops (30)
	"Mossback Carapace": LootRarity.COMMON,
	"Luminous Antler": LootRarity.RARE,
	"Raptor Talon": LootRarity.COMMON,
	"Stalker Prowl Claw": LootRarity.RARE,
	"Emerald Scythe-Limb": LootRarity.EPIC,
	"Verdant Dragon Heart": LootRarity.LEGENDARY,
	"Sun-Tempered Shell": LootRarity.RARE,
	"Solar Stinger Barb": LootRarity.RARE,
	"Gilded Scarab Wing": LootRarity.RARE,
	"Mirage Glass Fang": LootRarity.EPIC,
	"Basilisk Sun-Eye": LootRarity.LEGENDARY,
	"Frostwolf Pelt": LootRarity.RARE,
	"Ivory Glacier Tusk": LootRarity.EPIC,
	"Rime Crystal Scale": LootRarity.LEGENDARY,
	"Frozen Soul Lantern": LootRarity.EPIC,
	"Permafrost Mandible": LootRarity.RARE,
	"Obsidian Gargoyle Wing": LootRarity.RARE,
	"Mainspring Coil": LootRarity.RARE,
	"Tinkertown Piston Core": LootRarity.EPIC,
	"Hanpon War Mask": LootRarity.LEGENDARY,
	"Tennen Spirit Armor Core": LootRarity.LEGENDARY,
	"Ash Wyvern Crest": LootRarity.EPIC,
	"Molten Basalt Heart": LootRarity.LEGENDARY,
	"Cinder Silk Powder": LootRarity.RARE,
	"Obsidian Kanabo Shard": LootRarity.LEGENDARY,
	"Alpha Taros Crown-Tooth": LootRarity.MYTHIC,
	"Tidal Shell Plate": LootRarity.COMMON,
	"Abyssal Serpent Fang": LootRarity.EPIC,
	"Leviathan Coral Fin": LootRarity.LEGENDARY,
	"Kraken Ink-Heart": LootRarity.MYTHIC,
	"Element Titan Core": LootRarity.MYTHIC,
	"Leviathan Jaw-Scale": LootRarity.LEGENDARY,
	"Apex Dorsal Spine": LootRarity.MYTHIC,
	"Ancient Tidal Shell": LootRarity.EPIC
}

const ITEM_BASE_COLORS := {
	"Hardwood": Color(0.46, 0.30, 0.16),
	"Iron Ingot": Color(0.56, 0.60, 0.64),
	"Moonlight Herb": Color(0.32, 0.78, 0.66),
	"Spirit Crystal": Color(0.38, 0.84, 0.96),
	"Astral Essence": Color(0.74, 0.42, 0.96),
	"Monster Hide": Color(0.48, 0.34, 0.24),
	"Raw Prime Meat": Color(0.72, 0.26, 0.22),
	"Dragon Scale": Color(0.68, 0.22, 0.18),
	"Ember Gland": Color(0.95, 0.44, 0.14),
	"Chitin Plate": Color(0.42, 0.48, 0.28),
	"Venom Sac": Color(0.44, 0.82, 0.22),
	"Sea Pearl": Color(0.82, 0.92, 0.96),
	"Abyssal Fin": Color(0.14, 0.56, 0.68),
	"Spirit Essence": Color(0.42, 0.86, 0.96),
	"Astral Dust": Color(0.66, 0.46, 0.94),
	"Brass Gear": Color(0.78, 0.58, 0.24),
	"Steam Core": Color(0.68, 0.44, 0.22),
	"Oni Horn": Color(0.76, 0.20, 0.22),
	"Cursed Talisman": Color(0.48, 0.22, 0.62),
	"Sun-Baked Scale": Color(0.76, 0.56, 0.26),
	"Fang Shard": Color(0.84, 0.80, 0.68),
	"Alpha Taros Crown-Tooth": Color(0.92, 0.26, 0.20),
	"Kraken Ink-Heart": Color(0.34, 0.14, 0.52)
}

static func parse_rarity(raw: Variant, fallback: int = LootRarity.COMMON) -> int:
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return clampi(int(raw), LootRarity.COMMON, LootRarity.MYTHIC)
	var s := String(raw).strip_edges().to_lower()
	match s:
		"0", "common", "factory":
			return LootRarity.COMMON
		"1", "rare", "cobalt":
			return LootRarity.RARE
		"2", "epic", "void":
			return LootRarity.EPIC
		"3", "legendary", "leg", "gilded", "gold":
			return LootRarity.LEGENDARY
		"4", "mythic", "heirloom", "red":
			return LootRarity.MYTHIC
	return clampi(fallback, LootRarity.COMMON, LootRarity.MYTHIC)

static func get_item_rarity_palette(base_color: Color, rarity: int = LootRarity.COMMON) -> Dictionary:
	var r: int = clampi(rarity, LootRarity.COMMON, LootRarity.MYTHIC)
	var style: Dictionary = APEX_RARITY_STYLES.get(r, APEX_RARITY_STYLES[LootRarity.COMMON])
	var primary_tint: Color = style["primary_tint"] as Color
	var primary: Color = base_color.lerp(primary_tint, float(style["tint_blend"]))
	var metallic: float = clampf(0.28 + float(r) * 0.14 + float(style["metallic_delta"]) * 0.5, 0.04, 0.96)
	var roughness: float = clampf(0.62 - float(r) * 0.11, 0.12, 0.88)
	var accent: Color = style["trim_accent"] as Color
	var emission_energy: float = float(style["emission_energy"])
	var emission: Color = Color(0.0, 0.0, 0.0) if r == LootRarity.COMMON else accent * (0.45 + float(r) * 0.18)
	return {
		"rarity": r,
		"rarity_name": String(style["name"]),
		"theme": String(style["theme"]),
		"hex": String(style["hex"]),
		"color": RARITY_COLORS.get(r, Color.WHITE),
		"base_color": base_color,
		"primary": primary,
		"accent": accent,
		"secondary": style["secondary_tone"],
		"emission": emission,
		"emission_energy": emission_energy,
		"metallic": metallic,
		"roughness": roughness
	}

static func get_weapon_spec(weapon_idx: int, rarity: int = LootRarity.COMMON) -> Dictionary:
	var idx: int = clampi(weapon_idx, 0, WEAPONS.size() - 1)
	var w: Dictionary = WEAPONS[idx]
	var prof_key: String = String(w.get("profile", "FORGED_STEEL_BLADE"))
	var prof: Dictionary = WEAPON_3D_PBR_TEXTURE_PROFILES.get(prof_key, WEAPON_3D_PBR_TEXTURE_PROFILES["FORGED_STEEL_BLADE"])
	var pal: Dictionary = get_item_rarity_palette(prof["albedo"] as Color, rarity)
	var wname: String = String(w.get("name", "Weapon"))
	pal["index"] = idx
	pal["name"] = wname
	pal["type"] = String(w.get("type", "melee"))
	pal["asset_id"] = get_weapon_asset_id(wname)
	pal["dmg"] = int(round(float(w.get("dmg", 18)) * float(RARITY_DAMAGE_MULT.get(pal["rarity"], 1.0))))
	return pal

static func get_armor_spec(armor_idx: int, rarity: int = LootRarity.COMMON) -> Dictionary:
	var idx: int = clampi(armor_idx, 0, ARMORS.size() - 1)
	var armor: Dictionary = ARMORS[idx]
	var pal: Dictionary = get_item_rarity_palette(Color(armor.get("color", Color.GRAY)), rarity)
	var r: int = int(pal["rarity"])
	var aname: String = String(armor.get("name", "Armor"))
	pal["index"] = idx
	pal["name"] = aname
	pal["asset_id"] = get_armor_asset_id(aname)
	pal["def"] = clampf(float(armor.get("def", 0.1)) + float(r) * 0.035, 0.0, 0.75)
	pal["hp_bonus"] = int(round(float(armor.get("hp_bonus", 10)) * (1.0 + float(r) * 0.25)))
	pal["price"] = int(round(float(armor.get("price", 45)) * (1.0 + float(r) * 0.8)))
	return pal

static func get_shield_spec(shield_idx: int, rarity: int = LootRarity.COMMON) -> Dictionary:
	var idx: int = clampi(shield_idx, 0, SHIELDS.size() - 1)
	var base_col: Color = SHIELD_BASE_COLORS[idx] if idx < SHIELD_BASE_COLORS.size() else Color(0.55, 0.58, 0.62)
	var pal: Dictionary = get_item_rarity_palette(base_col, rarity)
	var r: int = int(pal["rarity"])
	var sname: String = SHIELDS[idx]
	pal["index"] = idx
	pal["name"] = sname
	pal["asset_id"] = get_shield_asset_id(sname)
	pal["def_bonus"] = 0.05 + float(idx) * 0.008 + float(r) * 0.03
	pal["price"] = int(round((35.0 + float(idx) * 12.0) * (1.0 + float(r) * 0.8)))
	return pal

static func get_hook_spec(hook_type: int, rarity: int = LootRarity.COMMON) -> Dictionary:
	var clamped_hook: int = clampi(hook_type, GrapplingHookType.IRON_CLAW, GrapplingHookType.ASTRAL_ANCHOR)
	var base: Dictionary = GRAPPLING_HOOK_SPECS.get(clamped_hook, GRAPPLING_HOOK_SPECS[GrapplingHookType.IRON_CLAW])
	var pal: Dictionary = get_item_rarity_palette(Color(base.get("color", Color.GRAY)), rarity)
	var r: int = int(pal["rarity"])
	var hname: String = String(base.get("name", "Hook"))
	pal["hook_type"] = clamped_hook
	pal["name"] = hname
	pal["asset_id"] = get_hook_asset_id(hname)
	pal["range"] = float(base.get("range", 38.0)) + float(r) * 4.0
	pal["pull"] = float(base.get("pull", 22.0)) + float(r) * 2.5
	return pal

static func get_default_item_rarity(item_name: String) -> int:
	if ITEM_BASE_RARITY.has(item_name):
		return int(ITEM_BASE_RARITY[item_name])
	for w in WEAPONS:
		if String(w.get("name", "")) == item_name:
			var lvl: int = int(w.get("lvl", 1))
			if lvl >= 32:
				return LootRarity.MYTHIC
			if lvl >= 20:
				return LootRarity.LEGENDARY
			if lvl >= 11:
				return LootRarity.EPIC
			if lvl >= 5:
				return LootRarity.RARE
			return LootRarity.COMMON
	for a in ARMORS:
		if String(a.get("name", "")) == item_name:
			var price: int = int(a.get("price", 45))
			if price >= 300:
				return LootRarity.MYTHIC
			if price >= 210:
				return LootRarity.LEGENDARY
			if price >= 130:
				return LootRarity.EPIC
			if price >= 80:
				return LootRarity.RARE
			return LootRarity.COMMON
	var shield_pos: int = SHIELDS.find(item_name)
	if shield_pos >= 0:
		if shield_pos >= 20:
			return LootRarity.MYTHIC
		if shield_pos >= 15:
			return LootRarity.LEGENDARY
		if shield_pos >= 10:
			return LootRarity.EPIC
		if shield_pos >= 4:
			return LootRarity.RARE
		return LootRarity.COMMON
	for hk in GRAPPLING_HOOK_SPECS.keys():
		if String(GRAPPLING_HOOK_SPECS[hk].get("name", "")) == item_name:
			return clampi(int(hk), LootRarity.COMMON, LootRarity.MYTHIC)
	return LootRarity.COMMON

static func get_item_color_variation(item_name: String, rarity_override: int = -1) -> Dictionary:
	var rarity: int = clampi(rarity_override, LootRarity.COMMON, LootRarity.MYTHIC) if rarity_override >= 0 else get_default_item_rarity(item_name)
	for i in range(WEAPONS.size()):
		if String(WEAPONS[i].get("name", "")) == item_name:
			return get_weapon_spec(i, rarity)
	for i in range(ARMORS.size()):
		if String(ARMORS[i].get("name", "")) == item_name:
			return get_armor_spec(i, rarity)
	var shield_idx: int = SHIELDS.find(item_name)
	if shield_idx >= 0:
		return get_shield_spec(shield_idx, rarity)
	for hk in GRAPPLING_HOOK_SPECS.keys():
		if String(GRAPPLING_HOOK_SPECS[hk].get("name", "")) == item_name:
			return get_hook_spec(int(hk), rarity)
	var base_col: Color
	if ITEM_BASE_COLORS.has(item_name):
		base_col = ITEM_BASE_COLORS[item_name] as Color
	else:
		var h: float = fmod(absf(float(item_name.hash())) * 0.6180339887, 1.0)
		base_col = Color.from_hsv(h, 0.45, 0.72)
	var pal: Dictionary = get_item_rarity_palette(base_col, rarity)
	pal["name"] = item_name
	return pal

static func get_weapon_asset_id(weapon_name: String) -> String:
	if WEAPON_ASSET_ID_MAP.has(weapon_name):
		return String(WEAPON_ASSET_ID_MAP[weapon_name])
	var lower: String = weapon_name.strip_edges().to_lower()
	for k in WEAPON_ASSET_ID_MAP.keys():
		if String(k).to_lower() == lower:
			return String(WEAPON_ASSET_ID_MAP[k])
	return ""

static func get_armor_asset_id(armor_name: String) -> String:
	if ARMOR_ASSET_ID_MAP.has(armor_name):
		return String(ARMOR_ASSET_ID_MAP[armor_name])
	var lower: String = armor_name.strip_edges().to_lower()
	for k in ARMOR_ASSET_ID_MAP.keys():
		if String(k).to_lower() == lower:
			return String(ARMOR_ASSET_ID_MAP[k])
	return ""

static func get_shield_asset_id(shield_name: String) -> String:
	if shield_name in SHIELDS:
		return "studio/shield"
	var lower: String = shield_name.strip_edges().to_lower()
	for s in SHIELDS:
		if s.to_lower() == lower:
			return "studio/shield"
	return ""

static func get_hook_asset_id(hook_name: String) -> String:
	if HOOK_ASSET_ID_MAP.has(hook_name):
		return String(HOOK_ASSET_ID_MAP[hook_name])
	var lower: String = hook_name.strip_edges().to_lower()
	for k in HOOK_ASSET_ID_MAP.keys():
		if String(k).to_lower() == lower:
			return String(HOOK_ASSET_ID_MAP[k])
	return ""

static func get_race_asset_id(race_name: String) -> String:
	if RACE_ASSET_ID_MAP.has(race_name):
		return String(RACE_ASSET_ID_MAP[race_name])
	var lower: String = race_name.strip_edges().to_lower()
	for k in RACE_ASSET_ID_MAP.keys():
		if String(k).to_lower() == lower:
			return String(RACE_ASSET_ID_MAP[k])
	return ""

static func get_attire_asset_id(attire_name: String) -> String:
	if ATTIRE_ASSET_ID_MAP.has(attire_name):
		return String(ATTIRE_ASSET_ID_MAP[attire_name])
	var lower: String = attire_name.strip_edges().to_lower()
	for k in ATTIRE_ASSET_ID_MAP.keys():
		if String(k).to_lower() == lower:
			return String(ATTIRE_ASSET_ID_MAP[k])
	return ""

static func is_bow_weapon(weapon_name: String) -> bool:
	var lower: String = weapon_name.strip_edges().to_lower()
	for w in WEAPONS:
		if String(w.get("name", "")).to_lower() == lower:
			return String(w.get("type", "")) == "bow"
	return ("bow" in lower) and not ("crossbow" in lower)

static func get_weapon_socket_profile(weapon_name: String) -> Dictionary:
	var wtype: String = "melee"
	var matched_name: String = weapon_name
	var lower: String = weapon_name.strip_edges().to_lower()
	for w in WEAPONS:
		if String(w.get("name", "")).to_lower() == lower:
			wtype = String(w.get("type", "melee"))
			matched_name = String(w.get("name", weapon_name))
			break
	var asset_id: String = get_weapon_asset_id(matched_name)
	var flex_rig: String = ""
	var sockets: Array[String] = ["Grip_Socket", "Tip_Socket"]
	var flex_nodes: Array[String] = []
	var blend_shapes: Array[String] = []
	if wtype == "bow":
		flex_rig = "bow"
		sockets = ["Grip_Socket", "Muzzle_Socket", "Nock_Socket"]
		flex_nodes = ["Limb_Upper", "Limb_Lower", "Limb_-1", "Limb_1", "Bowstring", "bow_limb_upper", "bow_limb_lower", "bow_string"]
		blend_shapes = ["draw_string"]
	elif wtype == "crossbow":
		flex_rig = "crossbow"
		sockets = ["Grip_Socket", "Muzzle_Socket", "Nock_Socket"]
		flex_nodes = ["Steel_Prod", "prod_L", "prod_R", "crossbow_prod_L", "crossbow_prod_R", "Bowstring", "crossbow_string", "Loaded_Bolt"]
		blend_shapes = ["string_cocked"]
	elif wtype == "firearm":
		sockets = ["Grip_Socket", "Muzzle_Socket"]
	elif wtype == "arcane":
		sockets = ["Grip_Socket", "Tip_Socket", "Muzzle_Socket"]
	elif matched_name in SHIELDS:
		wtype = "shield"
		asset_id = get_shield_asset_id(matched_name)
		sockets = ["Grip_Socket"]
	return {
		"name": matched_name,
		"asset_id": asset_id,
		"type": wtype,
		"flex_rig": flex_rig,
		"sockets": sockets,
		"flex_nodes": flex_nodes,
		"blend_shapes": blend_shapes
	}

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

static func build_rarity_accent_material(rarity: int = LootRarity.COMMON) -> StandardMaterial3D:
	var r: int = clampi(rarity, LootRarity.COMMON, LootRarity.MYTHIC)
	var style: Dictionary = APEX_RARITY_STYLES.get(r, APEX_RARITY_STYLES[LootRarity.COMMON])
	var mat := StandardMaterial3D.new()
	var trim_accent: Color = style["trim_accent"] as Color
	mat.albedo_color = Color(maxf(trim_accent.r, 0.0706), maxf(trim_accent.g, 0.0784), maxf(trim_accent.b, 0.1020), trim_accent.a)
	mat.metallic = clampf(0.35 + float(r) * 0.15, 0.35, 0.96)
	mat.roughness = clampf(0.65 - float(r) * 0.13, 0.12, 0.65)
	if r >= LootRarity.RARE:
		mat.emission_enabled = true
		mat.emission = trim_accent
		mat.emission_energy_multiplier = 0.55 + float(r - LootRarity.RARE) * 0.60
	else:
		mat.emission_enabled = false
	return mat

static func build_pbr_material(profile_key: String, rarity: int = LootRarity.COMMON) -> StandardMaterial3D:
	var r: int = clampi(rarity, LootRarity.COMMON, LootRarity.MYTHIC)
	var spec: Dictionary = WEAPON_3D_PBR_TEXTURE_PROFILES.get(profile_key, WEAPON_3D_PBR_TEXTURE_PROFILES["FORGED_STEEL_BLADE"])
	var style: Dictionary = APEX_RARITY_STYLES.get(r, APEX_RARITY_STYLES[LootRarity.COMMON])

	var mat := StandardMaterial3D.new()
	var base_albedo: Color = spec["albedo"] as Color
	var tinted: Color = base_albedo.lerp(style["primary_tint"] as Color, float(style["tint_blend"]))
	mat.albedo_color = Color(maxf(tinted.r, 0.0706), maxf(tinted.g, 0.0784), maxf(tinted.b, 0.1020), tinted.a)
	mat.metallic = clampf(float(spec["metallic"]) + float(style["metallic_delta"]), 0.02, 1.0)
	mat.roughness = clampf(float(spec["roughness"]) + float(style["roughness_delta"]), 0.06, 0.95)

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

	var base_emission: Color = spec["emission"] as Color
	var trim_accent: Color = style["trim_accent"] as Color
	if r >= LootRarity.RARE:
		mat.emission_enabled = true
		mat.emission = base_emission.lerp(trim_accent, 0.50 + float(r) * 0.08) if base_emission.v > 0.05 else trim_accent * (0.35 + float(r) * 0.18)
		mat.emission_energy_multiplier = float(style["emission_energy"])
	elif base_emission.v > 0.05:
		mat.emission_enabled = true
		mat.emission = base_emission * 0.45
		mat.emission_energy_multiplier = 0.22

	return mat


# ---------------------------------------------------------------------------
# Dynamic Equipment, Weapon (ALL 54 + Modular), Armor/Attire & Ammo Stat Bonuses
# ---------------------------------------------------------------------------

const CORE_STAT_KEYS: Array[String] = [
	"strength", "agility", "vitality", "endurance",
	"intelligence", "wisdom", "perception", "luck"
]

## 8 Equippable Ammo Types with distinct dynamic stat & elemental bonuses
const AMMO_CATALOG: Dictionary = {
	"iron_arrows": {
		"id": "iron_arrows",
		"name": "Iron Arrows",
		"ammo_type": "arrow",
		"damage_bonus": 4,
		"strength": 1, "agility": 2, "vitality": 0, "endurance": 0,
		"intelligence": 0, "wisdom": 0, "perception": 3, "luck": 0,
		"crit_rate": 0.02, "evasion": 0.0,
		"elemental_res": {"dark": 0, "fire": 0, "ice": 0, "light": 0},
	},
	"silver_tipped_arrows": {
		"id": "silver_tipped_arrows",
		"name": "Silver-Tipped Arrows",
		"ammo_type": "arrow",
		"damage_bonus": 8,
		"strength": 1, "agility": 3, "vitality": 0, "endurance": 0,
		"intelligence": 1, "wisdom": 2, "perception": 4, "luck": 1,
		"crit_rate": 0.04, "evasion": 0.01,
		"elemental_res": {"dark": 4, "fire": 0, "ice": 0, "light": 5},
	},
	"astral_bolts": {
		"id": "astral_bolts",
		"name": "Astral Bolts",
		"ammo_type": "bolt",
		"damage_bonus": 12,
		"strength": 0, "agility": 2, "vitality": 0, "endurance": 0,
		"intelligence": 5, "wisdom": 3, "perception": 4, "luck": 2,
		"crit_rate": 0.05, "evasion": 0.01,
		"elemental_res": {"dark": 3, "fire": 0, "ice": 2, "light": 6},
	},
	"fire_rounds": {
		"id": "fire_rounds",
		"name": "Fire Rounds",
		"ammo_type": "round",
		"damage_bonus": 11,
		"strength": 4, "agility": 1, "vitality": 0, "endurance": 1,
		"intelligence": 2, "wisdom": 0, "perception": 3, "luck": 0,
		"crit_rate": 0.04, "evasion": 0.0,
		"elemental_res": {"dark": 0, "fire": 8, "ice": 0, "light": 2},
	},
	"frost_rounds": {
		"id": "frost_rounds",
		"name": "Frost Rounds",
		"ammo_type": "round",
		"damage_bonus": 10,
		"strength": 1, "agility": 2, "vitality": 0, "endurance": 1,
		"intelligence": 4, "wisdom": 2, "perception": 3, "luck": 0,
		"crit_rate": 0.03, "evasion": 0.01,
		"elemental_res": {"dark": 0, "fire": 0, "ice": 8, "light": 0},
	},
	"shadow_piercers": {
		"id": "shadow_piercers",
		"name": "Shadow Piercers",
		"ammo_type": "bolt",
		"damage_bonus": 13,
		"strength": 1, "agility": 5, "vitality": 0, "endurance": 0,
		"intelligence": 2, "wisdom": 0, "perception": 5, "luck": 3,
		"crit_rate": 0.07, "evasion": 0.02,
		"elemental_res": {"dark": 8, "fire": 0, "ice": 0, "light": 0},
	},
	"sunlight_shells": {
		"id": "sunlight_shells",
		"name": "Sunlight Shells",
		"ammo_type": "shell",
		"damage_bonus": 14,
		"strength": 4, "agility": 0, "vitality": 2, "endurance": 1,
		"intelligence": 2, "wisdom": 4, "perception": 3, "luck": 1,
		"crit_rate": 0.04, "evasion": 0.0,
		"elemental_res": {"dark": 5, "fire": 4, "ice": 0, "light": 9},
	},
	"lucky_clover_darts": {
		"id": "lucky_clover_darts",
		"name": "Lucky Clover Darts",
		"ammo_type": "dart",
		"damage_bonus": 7,
		"strength": 0, "agility": 4, "vitality": 0, "endurance": 0,
		"intelligence": 0, "wisdom": 1, "perception": 3, "luck": 7,
		"crit_rate": 0.06, "evasion": 0.03,
		"elemental_res": {"dark": 2, "fire": 2, "ice": 2, "light": 2},
	},
}

## Armor, Attire & Outfit Dynamic Stat Bonuses (all 14 ARMORS + cultural attire + classic sets)
const ARMOR_ATTIRE_BONUSES: Dictionary = {
	# 14 Catalog Armors
	"Leather Trenchcoat": {
		"strength": 1, "agility": 3, "vitality": 2, "endurance": 2,
		"intelligence": 0, "wisdom": 0, "perception": 2, "luck": 1,
		"defense_bonus": 8, "evasion": 0.03, "crit_rate": 0.01,
		"elemental_res": {"dark": 2, "fire": 2, "ice": 4, "light": 2},
	},
	"Ironspire Watch Coat": {
		"strength": 2, "agility": 2, "vitality": 3, "endurance": 3,
		"intelligence": 1, "wisdom": 1, "perception": 3, "luck": 0,
		"defense_bonus": 12, "evasion": 0.02, "crit_rate": 0.01,
		"elemental_res": {"dark": 4, "fire": 3, "ice": 5, "light": 4},
	},
	"Chainmail Hauberk": {
		"strength": 3, "agility": 1, "vitality": 5, "endurance": 4,
		"intelligence": 0, "wisdom": 0, "perception": 0, "luck": 0,
		"defense_bonus": 18, "evasion": 0.01, "crit_rate": 0.0,
		"elemental_res": {"dark": 3, "fire": 4, "ice": 3, "light": 3},
	},
	"Whisperwoods Ranger Garb": {
		"strength": 1, "agility": 6, "vitality": 2, "endurance": 3,
		"intelligence": 0, "wisdom": 2, "perception": 5, "luck": 2,
		"defense_bonus": 15, "evasion": 0.06, "crit_rate": 0.03,
		"elemental_res": {"dark": 5, "fire": 2, "ice": 6, "light": 4},
	},
	"Sunscorch Desert Mail": {
		"strength": 3, "agility": 4, "vitality": 4, "endurance": 5,
		"intelligence": 0, "wisdom": 1, "perception": 2, "luck": 1,
		"defense_bonus": 20, "evasion": 0.03, "crit_rate": 0.01,
		"elemental_res": {"dark": 2, "fire": 14, "ice": 0, "light": 8},
	},
	"Frostpeak Fur-Plate": {
		"strength": 4, "agility": 1, "vitality": 7, "endurance": 6,
		"intelligence": 0, "wisdom": 2, "perception": 1, "luck": 0,
		"defense_bonus": 25, "evasion": 0.01, "crit_rate": 0.0,
		"elemental_res": {"dark": 3, "fire": 2, "ice": 18, "light": 3},
	},
	"Tinkertown Brass Exo-Plate": {
		"strength": 6, "agility": 2, "vitality": 6, "endurance": 6,
		"intelligence": 4, "wisdom": 1, "perception": 3, "luck": 1,
		"defense_bonus": 30, "evasion": 0.01, "crit_rate": 0.02,
		"elemental_res": {"dark": 4, "fire": 10, "ice": 6, "light": 6},
	},
	"Mermen Abyssal Scale-Mail": {
		"strength": 3, "agility": 5, "vitality": 6, "endurance": 5,
		"intelligence": 4, "wisdom": 5, "perception": 3, "luck": 2,
		"defense_bonus": 32, "evasion": 0.05, "crit_rate": 0.02,
		"elemental_res": {"dark": 10, "fire": 8, "ice": 14, "light": 4},
	},
	"Sanguine Crimson Vestments": {
		"strength": 1, "agility": 3, "vitality": 4, "endurance": 3,
		"intelligence": 8, "wisdom": 7, "perception": 3, "luck": 3,
		"defense_bonus": 28, "evasion": 0.04, "crit_rate": 0.04,
		"elemental_res": {"dark": 16, "fire": 6, "ice": 4, "light": 6},
	},
	"Steel Knight Cuirass": {
		"strength": 7, "agility": 1, "vitality": 9, "endurance": 8,
		"intelligence": 0, "wisdom": 1, "perception": 1, "luck": 0,
		"defense_bonus": 38, "evasion": 0.0, "crit_rate": 0.01,
		"elemental_res": {"dark": 6, "fire": 8, "ice": 8, "light": 10},
	},
	"Oni Hanpon War-Armor": {
		"strength": 10, "agility": 3, "vitality": 10, "endurance": 8,
		"intelligence": 1, "wisdom": 1, "perception": 2, "luck": 1,
		"defense_bonus": 42, "evasion": 0.02, "crit_rate": 0.04,
		"elemental_res": {"dark": 12, "fire": 14, "ice": 4, "light": 4},
	},
	"Oni Tennen Spirit-Suit": {
		"strength": 3, "agility": 6, "vitality": 7, "endurance": 6,
		"intelligence": 10, "wisdom": 9, "perception": 5, "luck": 3,
		"defense_bonus": 40, "evasion": 0.06, "crit_rate": 0.04,
		"elemental_res": {"dark": 18, "fire": 8, "ice": 10, "light": 12},
	},
	"Dragonsteel Sovereign Plate": {
		"strength": 11, "agility": 3, "vitality": 13, "endurance": 12,
		"intelligence": 4, "wisdom": 4, "perception": 3, "luck": 2,
		"defense_bonus": 50, "evasion": 0.02, "crit_rate": 0.03,
		"elemental_res": {"dark": 12, "fire": 22, "ice": 12, "light": 14},
	},
	"Astral Archon Regalia": {
		"strength": 4, "agility": 5, "vitality": 9, "endurance": 8,
		"intelligence": 14, "wisdom": 13, "perception": 7, "luck": 6,
		"defense_bonus": 48, "evasion": 0.06, "crit_rate": 0.06,
		"elemental_res": {"dark": 18, "fire": 14, "ice": 14, "light": 24},
	},
	# Classic Archetype Armor & Attire Aliases
	"Knight Plate": {
		"strength": 6, "agility": 1, "vitality": 8, "endurance": 7,
		"intelligence": 0, "wisdom": 1, "perception": 1, "luck": 0,
		"defense_bonus": 34, "evasion": 0.0, "crit_rate": 0.01,
		"elemental_res": {"dark": 5, "fire": 7, "ice": 7, "light": 9},
	},
	"Noble Regalia": {
		"strength": 1, "agility": 2, "vitality": 3, "endurance": 2,
		"intelligence": 5, "wisdom": 6, "perception": 3, "luck": 5,
		"defense_bonus": 16, "evasion": 0.03, "crit_rate": 0.02,
		"elemental_res": {"dark": 6, "fire": 4, "ice": 4, "light": 12},
	},
	"Ranger Leather": {
		"strength": 2, "agility": 6, "vitality": 3, "endurance": 3,
		"intelligence": 0, "wisdom": 1, "perception": 5, "luck": 2,
		"defense_bonus": 16, "evasion": 0.06, "crit_rate": 0.03,
		"elemental_res": {"dark": 4, "fire": 3, "ice": 5, "light": 3},
	},
	"Wizard Vestments": {
		"strength": 0, "agility": 2, "vitality": 2, "endurance": 2,
		"intelligence": 8, "wisdom": 7, "perception": 3, "luck": 2,
		"defense_bonus": 14, "evasion": 0.03, "crit_rate": 0.03,
		"elemental_res": {"dark": 10, "fire": 8, "ice": 8, "light": 10},
	},
	"Peasant Garb": {
		"strength": 1, "agility": 1, "vitality": 2, "endurance": 2,
		"intelligence": 0, "wisdom": 0, "perception": 1, "luck": 2,
		"defense_bonus": 4, "evasion": 0.02, "crit_rate": 0.0,
		"elemental_res": {"dark": 1, "fire": 1, "ice": 1, "light": 1},
	},
	"Thermal Fur Coat": {
		"strength": 2, "agility": 1, "vitality": 5, "endurance": 5,
		"intelligence": 0, "wisdom": 1, "perception": 1, "luck": 0,
		"defense_bonus": 18, "evasion": 0.01, "crit_rate": 0.0,
		"elemental_res": {"dark": 2, "fire": 4, "ice": 16, "light": 2},
	},
	"Obsidian Aegis": {
		"strength": 8, "agility": 0, "vitality": 11, "endurance": 10,
		"intelligence": 2, "wisdom": 2, "perception": 1, "luck": 0,
		"defense_bonus": 46, "evasion": 0.0, "crit_rate": 0.01,
		"elemental_res": {"dark": 16, "fire": 18, "ice": 8, "light": 8},
	},
	# Cultural Starter Attire Sets
	"Woven Agbada & Fila": {
		"strength": 1, "agility": 1, "vitality": 2, "endurance": 2,
		"intelligence": 2, "wisdom": 3, "perception": 1, "luck": 3,
		"defense_bonus": 6, "evasion": 0.02, "crit_rate": 0.01,
		"elemental_res": {"dark": 3, "fire": 4, "ice": 2, "light": 5},
	},
	"Isiagu Lion-Head Tunic": {
		"strength": 3, "agility": 2, "vitality": 3, "endurance": 2,
		"intelligence": 1, "wisdom": 2, "perception": 2, "luck": 2,
		"defense_bonus": 8, "evasion": 0.02, "crit_rate": 0.02,
		"elemental_res": {"dark": 3, "fire": 5, "ice": 2, "light": 4},
	},
	"Embroidered Babban Riga": {
		"strength": 1, "agility": 1, "vitality": 2, "endurance": 3,
		"intelligence": 2, "wisdom": 3, "perception": 2, "luck": 3,
		"defense_bonus": 7, "evasion": 0.02, "crit_rate": 0.01,
		"elemental_res": {"dark": 2, "fire": 6, "ice": 2, "light": 5},
	},
	"Indigo Nomad Tunic": {
		"strength": 1, "agility": 3, "vitality": 2, "endurance": 3,
		"intelligence": 1, "wisdom": 2, "perception": 3, "luck": 2,
		"defense_bonus": 7, "evasion": 0.04, "crit_rate": 0.01,
		"elemental_res": {"dark": 4, "fire": 5, "ice": 3, "light": 3},
	},
	"Beaded Nguni Mantle": {
		"strength": 3, "agility": 3, "vitality": 3, "endurance": 3,
		"intelligence": 0, "wisdom": 1, "perception": 2, "luck": 1,
		"defense_bonus": 9, "evasion": 0.03, "crit_rate": 0.02,
		"elemental_res": {"dark": 3, "fire": 4, "ice": 3, "light": 3},
	},
	"Coastal Kanzu": {
		"strength": 1, "agility": 3, "vitality": 2, "endurance": 2,
		"intelligence": 2, "wisdom": 2, "perception": 3, "luck": 2,
		"defense_bonus": 6, "evasion": 0.04, "crit_rate": 0.01,
		"elemental_res": {"dark": 2, "fire": 3, "ice": 5, "light": 4},
	},
	"Victorian Trenchcoat": {
		"strength": 1, "agility": 2, "vitality": 2, "endurance": 2,
		"intelligence": 3, "wisdom": 2, "perception": 3, "luck": 2,
		"defense_bonus": 8, "evasion": 0.03, "crit_rate": 0.02,
		"elemental_res": {"dark": 5, "fire": 2, "ice": 4, "light": 3},
	},
	"Silk Scholar Robes": {
		"strength": 0, "agility": 1, "vitality": 1, "endurance": 1,
		"intelligence": 4, "wisdom": 4, "perception": 2, "luck": 2,
		"defense_bonus": 5, "evasion": 0.02, "crit_rate": 0.01,
		"elemental_res": {"dark": 4, "fire": 3, "ice": 3, "light": 6},
	},
}

static func _empty_stat_bonus_dict() -> Dictionary:
	return {
		"strength": 0,
		"agility": 0,
		"vitality": 0,
		"endurance": 0,
		"intelligence": 0,
		"wisdom": 0,
		"perception": 0,
		"luck": 0,
		"crit_rate": 0.0,
		"evasion": 0.0,
		"defense_bonus": 0,
		"damage_bonus": 0,
		"elemental_res": {"dark": 0, "fire": 0, "ice": 0, "light": 0},
	}

static func get_weapon_stat_bonuses(weapon_name_or_dict: Variant, rarity_tier: int = 0) -> Dictionary:
	var out: Dictionary = _empty_stat_bonus_dict()
	var wname: String = ""
	var wtype: String = ""
	var wdmg: float = 18.0
	var wlvl: int = 1
	var r: int = clampi(rarity_tier, LootRarity.COMMON, LootRarity.MYTHIC)
	var is_modular: bool = false
	var mod_blueprint: String = ""
	var mod_elemental: float = 0.0

	if weapon_name_or_dict is Dictionary:
		var wd: Dictionary = weapon_name_or_dict as Dictionary
		wname = String(wd.get("name", ""))
		wtype = String(wd.get("type", ""))
		if wd.has("rarity") and rarity_tier == 0:
			r = parse_rarity(wd.get("rarity", 0), 0)
		elif wd.has("rarity_tier") and rarity_tier == 0:
			r = parse_rarity(wd.get("rarity_tier", 0), 0)
		if wd.has("blueprint") or wd.has("head_material") or bool(wd.get("is_modular", false)):
			is_modular = true
			mod_blueprint = String(wd.get("blueprint", wd.get("blueprint_id", "sword"))).to_lower()
			wdmg = maxf(12.0, float(wd.get("damage", wd.get("dmg", 24.0))))
			wlvl = clampi(int(wdmg / 2.2), 1, 50)
			mod_elemental = float(wd.get("elemental_bonus", 0.0))
		else:
			wdmg = float(wd.get("dmg", wd.get("damage", 18.0)))
			wlvl = int(wd.get("lvl", 1))
	elif weapon_name_or_dict is String:
		wname = String(weapon_name_or_dict).strip_edges()

	if wname.is_empty() or wname.to_lower() == "bare fists":
		return out

	# Resolve canonical WEAPONS entry if present
	if not is_modular:
		var lower_name: String = wname.to_lower()
		for entry in WEAPONS:
			if String(entry.get("name", "")).to_lower() == lower_name:
				wname = String(entry["name"])
				wtype = String(entry.get("type", "melee"))
				wdmg = float(entry.get("dmg", 18))
				wlvl = int(entry.get("lvl", 1))
				break

	var lname: String = wname.to_lower()
	var ltype: String = wtype.to_lower()
	# Scale power budget smoothly by weapon tier/damage & rarity (never a flat +5!)
	var base_tier: int = maxi(1, int(round(wdmg / 9.5 + float(wlvl) * 0.16)))
	var rarity_mult: float = 1.0 + float(r) * 0.30
	var primary: int = maxi(2, int(round(float(base_tier) * 1.15 * rarity_mult)))
	var secondary: int = maxi(1, int(round(float(base_tier) * 0.72 * rarity_mult)))
	var tertiary: int = maxi(1, int(round(float(base_tier) * 0.45 * rarity_mult)))

	var res: Dictionary = out["elemental_res"] as Dictionary

	# Determine weapon archetype
	var is_heavy: bool = (
		"greatsword" in lname or "claymore" in lname or "battleaxe" in lname
		or "warhammer" in lname or "mace" in lname or "morningstar" in lname
		or "meteor hammer" in lname
		or mod_blueprint in ["greatsword", "battleaxe", "warhammer", "pickaxe"]
	)
	var is_polearm: bool = (
		"spear" in lname or "halberd" in lname or "pike" in lname
		or "lance" in lname or "glaive" in lname or "scythe" in lname
		or "quarterstaff" in lname or mod_blueprint == "spear"
	)
	var is_dagger_claw_gauntlet: bool = (
		ltype in ["claw", "gauntlet"] or "dagger" in lname or "claw" in lname
		or "gauntlet" in lname or "cestus" in lname or mod_blueprint == "claws"
	)
	var is_ranged: bool = (
		ltype in ["bow", "crossbow", "firearm"] or "bow" in lname
		or "pistol" in lname or "revolver" in lname or "shotgun" in lname
		or "carbine" in lname or "rifle" in lname or "marksman" in lname
		or "smg" in lname or "gatling" in lname or "blunderbuss" in lname
		or "arbalest" in lname or mod_blueprint == "bow"
	)
	var is_arcane: bool = (
		ltype == "arcane" or "staff" in lname or "wand" in lname
		or "scepter" in lname or "focus" in lname or "orb" in lname
		or "astral blade" in lname or mod_blueprint == "staff"
	)

	if is_arcane and not ("quarterstaff" in lname):
		out["intelligence"] = primary
		out["wisdom"] = secondary
		out["luck"] = tertiary
		if "blade" in lname:
			out["strength"] = maxi(2, secondary)
		out["crit_rate"] = snappedf(0.02 + float(r) * 0.015 + float(wlvl) * 0.001, 0.005)
		out["evasion"] = snappedf(0.01 + float(r) * 0.005, 0.005)
		res["light"] = 3 + r * 2
		res["dark"] = 2 + r * 2
	elif is_heavy:
		out["strength"] = primary
		out["vitality"] = secondary
		out["endurance"] = tertiary
		out["crit_rate"] = snappedf(0.015 + float(r) * 0.01, 0.005)
		out["defense_bonus"] = maxi(2, secondary)
		res["fire"] = 2 + r
	elif is_ranged:
		out["perception"] = primary
		out["agility"] = secondary
		out["luck"] = tertiary
		out["crit_rate"] = snappedf(0.035 + float(r) * 0.018 + float(wlvl) * 0.001, 0.005)
		out["evasion"] = snappedf(0.015 + float(r) * 0.006, 0.005)
		if "silver" in lname or "spirit" in lname:
			res["dark"] = 4 + r * 2
			res["light"] = 3 + r
	elif is_dagger_claw_gauntlet:
		out["agility"] = primary
		out["perception"] = secondary
		out["luck"] = tertiary
		if ltype == "gauntlet" or "gauntlet" in lname or "cestus" in lname:
			out["strength"] = maxi(2, secondary)
			out["endurance"] = maxi(1, tertiary)
		out["crit_rate"] = snappedf(0.04 + float(r) * 0.02, 0.005)
		out["evasion"] = snappedf(0.03 + float(r) * 0.01, 0.005)
		if "shadow" in lname or "obsidian" in lname:
			res["dark"] = 5 + r * 2
		elif "coral" in lname or "mermen" in lname:
			res["ice"] = 5 + r * 2
		elif "dragon" in lname:
			res["fire"] = 6 + r * 2
	elif is_polearm:
		out["strength"] = primary
		out["agility"] = secondary
		out["perception"] = tertiary
		if "quarterstaff" in lname:
			out["wisdom"] = maxi(1, tertiary)
		out["crit_rate"] = snappedf(0.025 + float(r) * 0.014, 0.005)
		out["evasion"] = snappedf(0.015 + float(r) * 0.005, 0.005)
		if "scythe" in lname:
			res["dark"] = 4 + r * 2
	else:
		# Swords, Katanas, Sabers, Rapiers, Kukris, Machetes, Ida, Whip-Sword, Hook-Swords
		out["strength"] = primary
		out["agility"] = secondary
		out["perception"] = tertiary
		out["crit_rate"] = snappedf(0.03 + float(r) * 0.015, 0.005)
		out["evasion"] = snappedf(0.02 + float(r) * 0.006, 0.005)

	if is_modular and mod_elemental > 0.0:
		out["intelligence"] = int(out["intelligence"]) + maxi(1, int(round(mod_elemental * 0.25)))
		res["light"] = int(res["light"]) + maxi(1, int(round(mod_elemental * 0.2)))

	out["damage_bonus"] = int(round(wdmg * float(RARITY_DAMAGE_MULT.get(r, 1.0))))
	out["elemental_res"] = res
	return out

static func get_armor_stat_bonuses(armor_id: Variant, rarity_tier: int = 0) -> Dictionary:
	var out: Dictionary = _empty_stat_bonus_dict()
	var aname: String = ""
	var r: int = clampi(rarity_tier, LootRarity.COMMON, LootRarity.MYTHIC)

	if armor_id is Dictionary:
		var ad: Dictionary = armor_id as Dictionary
		aname = String(ad.get("name", ""))
		if ad.has("rarity") and rarity_tier == 0:
			r = parse_rarity(ad.get("rarity", 0), 0)
	elif armor_id is String:
		aname = String(armor_id).strip_edges()

	if aname.is_empty():
		return out

	var found: Dictionary = {}
	if ARMOR_ATTIRE_BONUSES.has(aname):
		found = ARMOR_ATTIRE_BONUSES[aname] as Dictionary
	else:
		var lower: String = aname.to_lower()
		for k in ARMOR_ATTIRE_BONUSES.keys():
			var kl: String = String(k).to_lower()
			if kl == lower or (kl.length() >= 8 and lower.begins_with(kl)):
				found = ARMOR_ATTIRE_BONUSES[k] as Dictionary
				break

	if not found.is_empty():
		var mult: float = 1.0 + float(r) * 0.25
		for stat_k in CORE_STAT_KEYS:
			var base_v: int = int(found.get(stat_k, 0))
			out[stat_k] = int(round(float(base_v) * mult)) if base_v > 0 else 0
		out["defense_bonus"] = int(round(float(found.get("defense_bonus", 0)) * mult))
		out["evasion"] = snappedf(float(found.get("evasion", 0.0)) * (1.0 + float(r) * 0.15), 0.005)
		out["crit_rate"] = snappedf(float(found.get("crit_rate", 0.0)) * (1.0 + float(r) * 0.15), 0.005)
		var res_src: Dictionary = found.get("elemental_res", {}) as Dictionary
		var res_out: Dictionary = out["elemental_res"] as Dictionary
		for rk in ["dark", "fire", "ice", "light"]:
			res_out[rk] = int(round(float(res_src.get(rk, 0)) * mult))
		out["elemental_res"] = res_out
		return out

	# Shield fallback (23 catalog shields)
	var shield_idx: int = SHIELDS.find(aname)
	if shield_idx < 0:
		var lower_s: String = aname.to_lower()
		for i in range(SHIELDS.size()):
			if SHIELDS[i].to_lower() == lower_s:
				shield_idx = i
				break
	if shield_idx >= 0:
		var tier_val: int = 1 + shield_idx / 4
		var mult_s: float = 1.0 + float(r) * 0.25
		out["vitality"] = int(round(float(tier_val + 1) * mult_s))
		out["endurance"] = int(round(float(tier_val + 2) * mult_s))
		out["strength"] = int(round(float(maxi(1, tier_val / 2)) * mult_s))
		out["defense_bonus"] = int(round(float(10 + shield_idx * 2) * mult_s))
		var res_s: Dictionary = out["elemental_res"] as Dictionary
		res_s["fire"] = 2 + tier_val
		res_s["ice"] = 2 + tier_val
		res_s["dark"] = 2 + tier_val
		res_s["light"] = 2 + tier_val
		out["elemental_res"] = res_s
	return out

static func get_ammo_stat_bonuses(ammo_id: Variant) -> Dictionary:
	var out: Dictionary = _empty_stat_bonus_dict()
	var key: String = ""
	if ammo_id is Dictionary:
		key = String((ammo_id as Dictionary).get("id", (ammo_id as Dictionary).get("name", ""))).strip_edges().to_lower()
	elif ammo_id is String:
		key = String(ammo_id).strip_edges().to_lower()
	if key.is_empty():
		return out

	var spec: Dictionary = {}
	if AMMO_CATALOG.has(key):
		spec = AMMO_CATALOG[key] as Dictionary
	else:
		for ak in AMMO_CATALOG.keys():
			var ad: Dictionary = AMMO_CATALOG[ak] as Dictionary
			if String(ad.get("name", "")).to_lower() == key:
				spec = ad
				break
	if spec.is_empty():
		return out

	for stat_k in CORE_STAT_KEYS:
		out[stat_k] = int(spec.get(stat_k, 0))
	out["crit_rate"] = float(spec.get("crit_rate", 0.0))
	out["evasion"] = float(spec.get("evasion", 0.0))
	out["damage_bonus"] = int(spec.get("damage_bonus", 0))
	var res_src: Dictionary = spec.get("elemental_res", {}) as Dictionary
	out["elemental_res"] = {
		"dark": int(res_src.get("dark", 0)),
		"fire": int(res_src.get("fire", 0)),
		"ice": int(res_src.get("ice", 0)),
		"light": int(res_src.get("light", 0)),
	}
	return out

