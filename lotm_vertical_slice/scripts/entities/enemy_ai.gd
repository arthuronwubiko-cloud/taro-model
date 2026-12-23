class_name EnemyEntity
extends CharacterBody3D

## ARK-Style 30-Species Biome Creature & Dynamic Combat Enemy AI:
## - 30 distinct species across 8 Classifications (Beast, Dragon, Insect, Aquatic, Spirit, Construct, Oni / Yokai, Reptile)
## - Includes Sea_Serpent, Oni_Hanpon, Oni_Tennen_Suit, and 27 other biome-native creatures
## - Each species has its own Signature Combat Mechanic, Shared Classification Drops, and Unique Special Drop
## - Wild Levels (1..150), ARK Temperaments (Passive/Neutral/Aggressive/Alpha), Torpor Knockout, and Duel Support

signal defeated(tier: String, reward: Dictionary)
signal duel_defeated(species_name: String)

const HUB_SAFE_ZONE_RADIUS := 50.0
const HUB_DISENGAGE_RADIUS := 42.0

const SHARED_DROPS_BY_CLASS := {
	"Beast":       ["Monster Hide", "Raw Prime Meat"],
	"Dragon":      ["Dragon Scale", "Ember Gland"],
	"Insect":      ["Chitin Plate", "Venom Sac"],
	"Aquatic":     ["Sea Pearl", "Abyssal Fin"],
	"Spirit":      ["Spirit Essence", "Astral Dust"],
	"Construct":   ["Brass Gear", "Steam Core"],
	"Oni / Yokai": ["Oni Horn", "Cursed Talisman"],
	"Reptile":     ["Sun-Baked Scale", "Fang Shard"]
}

const SPECIES_CATALOG := {
	# === EMERALD WHISPERWOODS (6) ===
	"Mossback_Strider": {
		"class": "Beast", "tier": "Weak", "biome": "Emerald Whisperwoods", "temperament": "Passive", "archetype": "quadruped",
		"mechanic": "SHELL_FORTIFY", "special_drop": "Mossback Carapace",
		"base_hp": 70.0, "shield": 0.0, "dmg": 6.0, "speed": 4.4, "scale": 0.95,
		"primary": Color(0.32, 0.56, 0.34), "accent": Color(0.58, 0.72, 0.38), "eye": Color(0.95, 0.85, 0.35)
	},
	"Glimmer_Stag": {
		"class": "Spirit", "tier": "Weak", "biome": "Emerald Whisperwoods", "temperament": "Passive", "archetype": "quadruped",
		"mechanic": "SPIRIT_DASH", "special_drop": "Luminous Antler",
		"base_hp": 80.0, "shield": 0.0, "dmg": 7.0, "speed": 6.6, "scale": 1.05,
		"primary": Color(0.62, 0.54, 0.42), "accent": Color(0.45, 0.95, 0.85), "eye": Color(0.50, 1.0, 0.92)
	},
	"Thorn_Raptor": {
		"class": "Beast", "tier": "Small", "biome": "Emerald Whisperwoods", "temperament": "Aggressive", "archetype": "raptor",
		"mechanic": "PACK_HOWL", "special_drop": "Raptor Talon",
		"base_hp": 105.0, "shield": 0.0, "dmg": 11.0, "speed": 6.4, "scale": 1.0,
		"primary": Color(0.18, 0.42, 0.36), "accent": Color(0.84, 0.32, 0.20), "eye": Color(1.0, 0.78, 0.15)
	},
	"Canopy_Stalker": {
		"class": "Beast", "tier": "Medium", "biome": "Emerald Whisperwoods", "temperament": "Aggressive", "archetype": "raptor",
		"mechanic": "SHADOW_BLINK", "special_drop": "Stalker Prowl Claw",
		"base_hp": 155.0, "shield": 45.0, "dmg": 14.0, "speed": 6.8, "scale": 1.18,
		"primary": Color(0.12, 0.28, 0.18), "accent": Color(0.42, 0.86, 0.30), "eye": Color(0.82, 1.0, 0.22)
	},
	"Emerald_Mantis": {
		"class": "Insect", "tier": "Medium", "biome": "Emerald Whisperwoods", "temperament": "Aggressive", "archetype": "arachnid",
		"mechanic": "RAZOR_SLASH", "special_drop": "Emerald Scythe-Limb",
		"base_hp": 145.0, "shield": 40.0, "dmg": 16.0, "speed": 6.5, "scale": 1.12,
		"primary": Color(0.16, 0.62, 0.26), "accent": Color(0.76, 0.96, 0.32), "eye": Color(1.0, 0.92, 0.18)
	},
	"Forest_Wyrm": {
		"class": "Dragon", "tier": "Hard", "biome": "Emerald Whisperwoods", "temperament": "Aggressive", "archetype": "wyvern",
		"mechanic": "POISON_SPORE", "special_drop": "Verdant Dragon Heart",
		"base_hp": 260.0, "shield": 100.0, "dmg": 21.0, "speed": 6.0, "scale": 1.42,
		"primary": Color(0.14, 0.44, 0.24), "accent": Color(0.42, 0.92, 0.45), "eye": Color(0.95, 0.95, 0.25)
	},
	# === SUNSCORCH DESERT (5) ===
	"Dune_Carapace": {
		"class": "Insect", "tier": "Medium", "biome": "Sunscorch Desert", "temperament": "Neutral", "archetype": "quadruped",
		"mechanic": "SHELL_FORTIFY", "special_drop": "Sun-Tempered Shell",
		"base_hp": 185.0, "shield": 65.0, "dmg": 15.0, "speed": 4.8, "scale": 1.22,
		"primary": Color(0.76, 0.52, 0.28), "accent": Color(0.45, 0.28, 0.14), "eye": Color(1.0, 0.55, 0.18)
	},
	"Sunscale_Scorpion": {
		"class": "Insect", "tier": "Medium", "biome": "Sunscorch Desert", "temperament": "Aggressive", "archetype": "arachnid",
		"mechanic": "VENOM_SPIT", "special_drop": "Solar Stinger Barb",
		"base_hp": 160.0, "shield": 55.0, "dmg": 17.0, "speed": 5.8, "scale": 1.15,
		"primary": Color(0.68, 0.26, 0.14), "accent": Color(0.95, 0.74, 0.20), "eye": Color(1.0, 0.88, 0.20)
	},
	"Sandstorm_Scarab": {
		"class": "Insect", "tier": "Small", "biome": "Sunscorch Desert", "temperament": "Neutral", "archetype": "arachnid",
		"mechanic": "SAND_BURST", "special_drop": "Gilded Scarab Wing",
		"base_hp": 125.0, "shield": 45.0, "dmg": 12.0, "speed": 5.6, "scale": 1.0,
		"primary": Color(0.84, 0.68, 0.22), "accent": Color(0.32, 0.24, 0.14), "eye": Color(0.28, 0.92, 1.0)
	},
	"Mirage_Serpent": {
		"class": "Reptile", "tier": "Hard", "biome": "Sunscorch Desert", "temperament": "Aggressive", "archetype": "serpent",
		"mechanic": "SHADOW_BLINK", "special_drop": "Mirage Glass Fang",
		"base_hp": 240.0, "shield": 90.0, "dmg": 20.0, "speed": 6.2, "scale": 1.35,
		"primary": Color(0.84, 0.66, 0.34), "accent": Color(0.92, 0.38, 0.16), "eye": Color(1.0, 0.42, 0.15)
	},
	"Solar_Basilisk": {
		"class": "Reptile", "tier": "Hard", "biome": "Sunscorch Desert", "temperament": "Aggressive", "archetype": "serpent",
		"mechanic": "FIRE_BREATH", "special_drop": "Basilisk Sun-Eye",
		"base_hp": 270.0, "shield": 105.0, "dmg": 22.0, "speed": 5.8, "scale": 1.44,
		"primary": Color(0.74, 0.34, 0.14), "accent": Color(1.0, 0.82, 0.24), "eye": Color(1.0, 0.96, 0.40)
	},
	# === FROSTPEAK TUNDRA (5) ===
	"Frost_Direwolf": {
		"class": "Beast", "tier": "Medium", "biome": "Frostpeak Tundra", "temperament": "Aggressive", "archetype": "quadruped",
		"mechanic": "PACK_HOWL", "special_drop": "Frostwolf Pelt",
		"base_hp": 165.0, "shield": 55.0, "dmg": 17.0, "speed": 6.2, "scale": 1.15,
		"primary": Color(0.78, 0.86, 0.94), "accent": Color(0.32, 0.56, 0.78), "eye": Color(0.35, 0.92, 1.0)
	},
	"Glacial_Mammoth": {
		"class": "Beast", "tier": "Hard", "biome": "Frostpeak Tundra", "temperament": "Neutral", "archetype": "titan",
		"mechanic": "CHARGE_RUSH", "special_drop": "Ivory Glacier Tusk",
		"base_hp": 340.0, "shield": 125.0, "dmg": 22.0, "speed": 4.2, "scale": 1.65,
		"primary": Color(0.46, 0.38, 0.34), "accent": Color(0.88, 0.94, 0.98), "eye": Color(0.55, 0.90, 1.0)
	},
	"Rime_Drake": {
		"class": "Dragon", "tier": "Hard", "biome": "Frostpeak Tundra", "temperament": "Aggressive", "archetype": "wyvern",
		"mechanic": "FROST_BREATH", "special_drop": "Rime Crystal Scale",
		"base_hp": 275.0, "shield": 110.0, "dmg": 22.0, "speed": 6.3, "scale": 1.42,
		"primary": Color(0.55, 0.76, 0.92), "accent": Color(0.86, 0.96, 1.0), "eye": Color(0.30, 0.95, 1.0)
	},
	"Cryo_Wraith": {
		"class": "Spirit", "tier": "Medium", "biome": "Frostpeak Tundra", "temperament": "Aggressive", "archetype": "oni",
		"mechanic": "SHADOW_BLINK", "special_drop": "Frozen Soul Lantern",
		"base_hp": 175.0, "shield": 75.0, "dmg": 18.0, "speed": 6.1, "scale": 1.18,
		"primary": Color(0.38, 0.72, 0.96), "accent": Color(0.85, 0.96, 1.0), "eye": Color(0.95, 1.0, 1.0)
	},
	"Permafrost_Beetle": {
		"class": "Insect", "tier": "Small", "biome": "Frostpeak Tundra", "temperament": "Neutral", "archetype": "arachnid",
		"mechanic": "SHELL_FORTIFY", "special_drop": "Permafrost Mandible",
		"base_hp": 135.0, "shield": 60.0, "dmg": 12.0, "speed": 4.6, "scale": 1.05,
		"primary": Color(0.36, 0.56, 0.74), "accent": Color(0.76, 0.92, 1.0), "eye": Color(0.45, 0.96, 1.0)
	},
	# === TINKERTOWN & METROPOLIS (5) ===
	"Alley_Gargoyle": {
		"class": "Construct", "tier": "Small", "biome": "Ironspire Metropolis", "temperament": "Aggressive", "archetype": "wyvern",
		"mechanic": "SONIC_SCREECH", "special_drop": "Obsidian Gargoyle Wing",
		"base_hp": 120.0, "shield": 35.0, "dmg": 12.0, "speed": 6.0, "scale": 0.98,
		"primary": Color(0.32, 0.34, 0.38), "accent": Color(0.55, 0.22, 0.68), "eye": Color(0.95, 0.28, 0.82)
	},
	"Clockwork_Stalker": {
		"class": "Construct", "tier": "Medium", "biome": "Tinkertown Clockwork District", "temperament": "Neutral", "archetype": "golem",
		"mechanic": "STEAM_VENT", "special_drop": "Mainspring Coil",
		"base_hp": 210.0, "shield": 85.0, "dmg": 18.0, "speed": 5.0, "scale": 1.25,
		"primary": Color(0.62, 0.46, 0.22), "accent": Color(0.28, 0.32, 0.36), "eye": Color(1.0, 0.65, 0.15)
	},
	"Steam_Sentinel": {
		"class": "Construct", "tier": "Hard", "biome": "Tinkertown Clockwork District", "temperament": "Neutral", "archetype": "titan",
		"mechanic": "STEAM_VENT", "special_drop": "Tinkertown Piston Core",
		"base_hp": 310.0, "shield": 140.0, "dmg": 21.0, "speed": 4.3, "scale": 1.55,
		"primary": Color(0.48, 0.36, 0.20), "accent": Color(0.88, 0.68, 0.24), "eye": Color(0.38, 0.92, 1.0)
	},
	"Oni_Hanpon": {
		"class": "Oni / Yokai", "tier": "Hard", "biome": "Tinkertown Clockwork District", "temperament": "Aggressive", "archetype": "oni",
		"mechanic": "ONI_RAGE", "special_drop": "Hanpon War Mask",
		"base_hp": 295.0, "shield": 115.0, "dmg": 24.0, "speed": 5.8, "scale": 1.48,
		"primary": Color(0.72, 0.16, 0.18), "accent": Color(0.94, 0.78, 0.26), "eye": Color(1.0, 0.88, 0.20)
	},
	"Oni_Tennen_Suit": {
		"class": "Oni / Yokai", "tier": "Hard", "biome": "Tinkertown Clockwork District", "temperament": "Neutral", "archetype": "oni",
		"mechanic": "SHADOW_BLINK", "special_drop": "Tennen Spirit Armor Core",
		"base_hp": 325.0, "shield": 145.0, "dmg": 23.0, "speed": 5.6, "scale": 1.52,
		"primary": Color(0.18, 0.16, 0.32), "accent": Color(0.48, 0.84, 1.0), "eye": Color(0.55, 0.96, 1.0)
	},
	# === OBSIDIAN ASHLANDS (5) ===
	"Ash_Wyvern": {
		"class": "Dragon", "tier": "Hard", "biome": "Obsidian Ashlands", "temperament": "Aggressive", "archetype": "wyvern",
		"mechanic": "FIRE_BREATH", "special_drop": "Ash Wyvern Crest",
		"base_hp": 290.0, "shield": 120.0, "dmg": 23.0, "speed": 6.1, "scale": 1.45,
		"primary": Color(0.24, 0.18, 0.22), "accent": Color(0.95, 0.34, 0.14), "eye": Color(1.0, 0.38, 0.12)
	},
	"Magma_Golem": {
		"class": "Construct", "tier": "Hard", "biome": "Obsidian Ashlands", "temperament": "Neutral", "archetype": "titan",
		"mechanic": "FIRE_BREATH", "special_drop": "Molten Basalt Heart",
		"base_hp": 360.0, "shield": 150.0, "dmg": 25.0, "speed": 4.0, "scale": 1.68,
		"primary": Color(0.16, 0.14, 0.16), "accent": Color(1.0, 0.36, 0.08), "eye": Color(1.0, 0.45, 0.10)
	},
	"Cinder_Moth": {
		"class": "Insect", "tier": "Medium", "biome": "Obsidian Ashlands", "temperament": "Aggressive", "archetype": "wyvern",
		"mechanic": "POISON_SPORE", "special_drop": "Cinder Silk Powder",
		"base_hp": 165.0, "shield": 50.0, "dmg": 16.0, "speed": 6.4, "scale": 1.12,
		"primary": Color(0.48, 0.16, 0.14), "accent": Color(1.0, 0.58, 0.18), "eye": Color(1.0, 0.85, 0.25)
	},
	"Obsidian_Oni": {
		"class": "Oni / Yokai", "tier": "Hard", "biome": "Obsidian Ashlands", "temperament": "Aggressive", "archetype": "oni",
		"mechanic": "ONI_RAGE", "special_drop": "Obsidian Kanabo Shard",
		"base_hp": 335.0, "shield": 130.0, "dmg": 26.0, "speed": 5.7, "scale": 1.56,
		"primary": Color(0.14, 0.12, 0.18), "accent": Color(0.96, 0.24, 0.20), "eye": Color(1.0, 0.22, 0.16)
	},
	"Alpha_Taros_Rex": {
		"class": "Dragon", "tier": "Boss", "biome": "Obsidian Ashlands", "temperament": "Alpha", "archetype": "alpha_rex",
		"mechanic": "ALPHA_SLAM", "special_drop": "Alpha Taros Crown-Tooth",
		"base_hp": 600.0, "shield": 230.0, "dmg": 33.0, "speed": 6.0, "scale": 1.95,
		"primary": Color(0.58, 0.12, 0.14), "accent": Color(0.96, 0.72, 0.22), "eye": Color(1.0, 0.18, 0.12)
	},
	# === AZURE COAST & SEA (4) ===
	"Tide_Snapper": {
		"class": "Aquatic", "tier": "Small", "biome": "Azure Coast & Sea", "temperament": "Neutral", "archetype": "quadruped",
		"mechanic": "SHELL_FORTIFY", "special_drop": "Tidal Shell Plate",
		"base_hp": 130.0, "shield": 50.0, "dmg": 12.0, "speed": 4.6, "scale": 1.12,
		"primary": Color(0.18, 0.46, 0.52), "accent": Color(0.76, 0.68, 0.42), "eye": Color(0.95, 0.85, 0.28)
	},
	"Sea_Serpent": {
		"class": "Aquatic", "tier": "Hard", "biome": "Azure Coast & Sea", "temperament": "Aggressive", "archetype": "serpent",
		"mechanic": "TIDE_PULL", "special_drop": "Abyssal Serpent Fang",
		"base_hp": 295.0, "shield": 110.0, "dmg": 22.0, "speed": 6.5, "scale": 1.55,
		"primary": Color(0.08, 0.42, 0.56), "accent": Color(0.32, 0.94, 0.84), "eye": Color(0.50, 1.0, 0.96)
	},
	"Reef_Leviathan": {
		"class": "Aquatic", "tier": "Hard", "biome": "Azure Coast & Sea", "temperament": "Aggressive", "archetype": "serpent",
		"mechanic": "TIDE_PULL", "special_drop": "Leviathan Coral Fin",
		"base_hp": 325.0, "shield": 120.0, "dmg": 24.0, "speed": 6.3, "scale": 1.62,
		"primary": Color(0.05, 0.24, 0.40), "accent": Color(0.14, 0.38, 0.52), "eye": Color(0.32, 1.0, 0.92)
	},
	"Abyssal_Kraken": {
		"class": "Aquatic", "tier": "Boss", "biome": "Azure Coast & Sea", "temperament": "Alpha", "archetype": "titan",
		"mechanic": "TIDE_PULL", "special_drop": "Kraken Ink-Heart",
		"base_hp": 540.0, "shield": 200.0, "dmg": 30.0, "speed": 5.4, "scale": 1.88,
		"primary": Color(0.14, 0.10, 0.30), "accent": Color(0.28, 0.84, 0.96), "eye": Color(0.98, 0.28, 0.56)
	},
	# === ENDGAME & ADDITIONS ASCENDED-INSPIRED (4) ===
	"Taros_Element_Titan": {
		"class": "Construct", "tier": "Boss", "biome": "Obsidian Ashlands", "temperament": "Alpha", "archetype": "titan",
		"mechanic": "ALPHA_SLAM", "special_drop": "Element Titan Core",
		"base_hp": 820.0, "shield": 300.0, "dmg": 38.0, "speed": 5.2, "scale": 2.15,
		"primary": Color(0.20, 0.14, 0.38), "accent": Color(0.32, 0.86, 1.0), "eye": Color(1.0, 0.82, 0.24)
	},
	"River_Leviathan_Croc": {
		"class": "Reptile", "tier": "Hard", "biome": "Azure Coast & Sea", "temperament": "Aggressive", "archetype": "raptor",
		"mechanic": "CHARGE_RUSH", "special_drop": "Leviathan Jaw-Scale",
		"base_hp": 310.0, "shield": 95.0, "dmg": 24.0, "speed": 6.2, "scale": 1.48,
		"primary": Color(0.18, 0.34, 0.20), "accent": Color(0.56, 0.66, 0.28), "eye": Color(0.95, 0.86, 0.22)
	},
	"Apex_Spine_Saurian": {
		"class": "Dragon", "tier": "Hard", "biome": "Obsidian Ashlands", "temperament": "Aggressive", "archetype": "quadruped",
		"mechanic": "ONI_RAGE", "special_drop": "Apex Dorsal Spine",
		"base_hp": 380.0, "shield": 140.0, "dmg": 26.0, "speed": 5.6, "scale": 1.62,
		"primary": Color(0.46, 0.14, 0.16), "accent": Color(0.94, 0.56, 0.18), "eye": Color(1.0, 0.32, 0.18)
	},
	"Ancient_Sea_Tortoise": {
		"class": "Aquatic", "tier": "Medium", "biome": "Azure Coast & Sea", "temperament": "Passive", "archetype": "quadruped",
		"mechanic": "SHELL_FORTIFY", "special_drop": "Ancient Tidal Shell",
		"base_hp": 360.0, "shield": 180.0, "dmg": 14.0, "speed": 3.8, "scale": 1.72,
		"primary": Color(0.16, 0.38, 0.36), "accent": Color(0.70, 0.60, 0.36), "eye": Color(0.42, 0.90, 0.84)
	}
}

const TIER_DEFAULT_SPECIES := {
	"Weak": "Mossback_Strider",
	"Small": "Thorn_Raptor",
	"Medium": "Dune_Carapace",
	"Hard": "Ash_Wyvern",
	"Boss": "Alpha_Taros_Rex"
}

var species_name: String = "Thorn_Raptor"
var creature_class: String = "Beast"
var signature_mechanic: String = "PACK_HOWL"
var special_drop: String = "Raptor Talon"
var wild_level: int = 12
var temperament: String = "Aggressive"
var archetype: String = "raptor"
var provoked: bool = false
var is_duel_opponent: bool = false
const AI_SLEEP_DISTANCE := 70.0
var _is_dormant: bool = false
var _sleep_check_timer: float = randf() * 0.5 # staggered so all creatures don't check on the same frame

var tier: String = "Weak"
var max_hp: float = 60.0
var hp: float = 60.0
var max_shield: float = 0.0
var shield_hp: float = 0.0
var max_torpor: float = 100.0
var torpor: float = 0.0
var max_posture: float = 80.0
var posture: float = 0.0
var posture_broken_timer: float = 0.0
var _posture_decay_delay: float = 0.0
var knocked_out_timer: float = 0.0
var is_tamed: bool = false
var is_mounted: bool = false
var mount_speed: float = 20.0

var attack_damage: float = 10.0
var move_speed: float = 4.5
var base_attack_damage: float = 10.0
var base_move_speed: float = 4.5
var spawn_origin: Vector3 = Vector3.ZERO
var target_player: PlayerController
var progression: ProgressionSystem

var attack_cooldown: float = 0.0
var mechanic_cooldown: float = 5.5
var windup_timer: float = 0.0
var is_winding_up: bool = false
var stun_timer: float = 0.0
var vulnerable_timer: float = 0.0
var burn_timer: float = 0.0
var hit_flash_timer: float = 0.0
var _hit_recoil_timer: float = 0.0
var nav_agent: NavigationAgent3D = null


func ensure_nav_agent() -> NavigationAgent3D:
	if nav_agent != null and is_instance_valid(nav_agent):
		return nav_agent
	var existing := get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if existing != null:
		nav_agent = existing
		return nav_agent
	nav_agent = NavigationAgent3D.new()
	nav_agent.name = "NavigationAgent3D"
	nav_agent.path_desired_distance = 1.2
	nav_agent.target_desired_distance = 2.2
	nav_agent.avoidance_enabled = true
	nav_agent.radius = 0.75
	nav_agent.neighbor_distance = 5.0
	nav_agent.max_neighbors = 6
	add_child(nav_agent)
	return nav_agent


func get_nav_steer_direction(target_pos: Vector3) -> Vector3:
	var direct := target_pos - (global_position if is_inside_tree() else position)
	direct.y = 0.0
	var fallback := direct.normalized() if direct.length() > 0.05 else Vector3.FORWARD
	if not is_inside_tree():
		return fallback
	var agent := ensure_nav_agent()
	if agent == null or get_world_3d() == null or not get_world_3d().navigation_map.is_valid():
		return fallback
	agent.target_position = target_pos
	if agent.is_navigation_finished():
		return fallback
	var next_pt: Vector3 = agent.get_next_path_position()
	var step := next_pt - global_position
	step.y = 0.0
	if step.length() < 0.15:
		return fallback
	return step.normalized()


func get_archetype_tactics() -> Dictionary:
	var arch := archetype.to_lower()
	if arch in ["raptor", "wolf", "pack"]:
		return {
			"style": "flanker",
			"flank_speed_mult": 1.20,
			"orbit_radius": 3.8,
			"windup_sec": 0.45,
			"posture_mult": 0.90,
		}
	if arch in ["titan", "golem", "oni", "alpha_rex"]:
		return {
			"style": "juggernaut",
			"flank_speed_mult": 0.72,
			"orbit_radius": 5.4,
			"windup_sec": 0.72,
			"posture_mult": 1.35,
		}
	if arch in ["wyvern", "serpent", "spirit"]:
		return {
			"style": "skirmisher",
			"flank_speed_mult": 1.08,
			"orbit_radius": 6.4,
			"windup_sec": 0.52,
			"posture_mult": 0.95,
		}
	return {
		"style": "brawler",
		"flank_speed_mult": 0.85,
		"orbit_radius": 4.8,
		"windup_sec": 0.55,
		"posture_mult": 1.0,
	}
var _hit_recoil_roll_sign: float = 1.0
var _shiny_sparkle_aura: Node3D = null
var anim_phase: float = 0.0
var attack_recovery_timer: float = 0.0
var attack_recovery_duration: float = 0.34

const TAMING_METHODS_BY_SPECIES := {
	"Mossback_Strider": "passive_offering",
	"Glimmer_Stag": "passive_offering",
	"Dune_Carapace": "passive_offering",
	"Glacial_Mammoth": "passive_offering",
	"Tide_Snapper": "passive_offering",
	"Thorn_Raptor": "torpor_knockout",
	"Canopy_Stalker": "torpor_knockout",
	"Emerald_Mantis": "torpor_knockout",
	"Sunscale_Scorpion": "torpor_knockout",
	"Mirage_Serpent": "torpor_knockout",
	"Solar_Basilisk": "torpor_knockout",
	"Frost_Direwolf": "torpor_knockout",
	"Sea_Serpent": "torpor_knockout",
	"Reef_Leviathan": "torpor_knockout",
	"Clockwork_Stalker": "duel_shield_break",
	"Steam_Sentinel": "duel_shield_break",
	"Oni_Hanpon": "duel_shield_break",
	"Oni_Tennen_Suit": "duel_shield_break",
	"Magma_Golem": "duel_shield_break",
	"Obsidian_Oni": "duel_shield_break",
	"Alpha_Taros_Rex": "duel_shield_break",
	"Abyssal_Kraken": "duel_shield_break",
	"Forest_Wyrm": "sky_bait_lure",
	"Sandstorm_Scarab": "sky_bait_lure",
	"Rime_Drake": "sky_bait_lure",
	"Cryo_Wraith": "sky_bait_lure",
	"Permafrost_Beetle": "sky_bait_lure",
	"Alley_Gargoyle": "sky_bait_lure",
	"Ash_Wyvern": "sky_bait_lure",
	"Cinder_Moth": "sky_bait_lure",
	"Taros_Element_Titan": "duel_shield_break",
	"River_Leviathan_Croc": "torpor_knockout",
	"Apex_Spine_Saurian": "duel_shield_break",
	"Ancient_Sea_Tortoise": "passive_offering",
}

const SHINY_SPAWN_CHANCE: float = 0.06
const SHINY_VARIANTS := {
	"Solar-Gilded": Color(1.0, 0.84, 0.28),
	"Abyssal-Prism": Color(0.26, 0.92, 0.96),
	"Astral-Flame": Color(0.98, 0.36, 0.82),
	"Frost-Crystal": Color(0.56, 0.86, 1.0),
}

const ELEMENTAL_WEAKNESS_BY_CLASS := {
	"Beast": "Fire / Bleed",
	"Dragon": "Frost / Piercing",
	"Insect": "Fire / Gale",
	"Aquatic": "Storm / Lightning",
	"Spirit": "Arcane / Sunfire",
	"Construct": "Lightning / Impact",
	"Oni / Yokai": "Radiant / Silver",
	"Reptile": "Frost / Impact",
}

var boss_slam_cooldown: float = 6.5
var boss_slam_windup: float = 0.0
var boss_slam_ring: MeshInstance3D
var boss_phase: int = 1
var taming_method: String = "torpor_knockout"
var tamed: bool = false
var traits: Array = []
var is_shiny: bool = false
var shiny_variant: String = ""
var anti_cheese_cooldown: float = 0.0
var enrage_armor_ratio: float = 0.0
var _hover_offset: float = 0.0
var _taunt_cooldown: float = 0.0

const ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0)

var label_3d: Label3D
var model_root: Node3D
var _model_base_scale: Vector3 = Vector3.ONE
var creature_rig: CreatureRig
var body_mesh: MeshInstance3D = null
var body_base_position: Vector3 = Vector3.ZERO
var head_joint: Node3D
var leg_pivots: Array[Node3D] = []
var arm_pivots: Array[Node3D] = []
var tail_segments: Array[Node3D] = []
var core_meshes: Array[MeshInstance3D] = []
var eye_meshes: Array[MeshInstance3D] = []
var phase_two_meshes: Array[Node3D] = []
var left_wing: MeshInstance3D
var right_wing: MeshInstance3D
var tail_mesh: MeshInstance3D
var base_color: Color = Color.WHITE
var _eye_base_color: Color = Color.WHITE
var _accent_base_color: Color = Color.WHITE
var _eye_mat: BaseMaterial3D
var _core_mat: BaseMaterial3D
var _trim_mat: BaseMaterial3D
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _glb_instance: Node3D = null
var _vfx_socket: Node3D = null
var _all_mesh_instances: Array[MeshInstance3D] = []
var _telegraph_materials: Array[BaseMaterial3D] = []
var _active_telegraph_key: String = ""

static var _surface_albedo_cache: Dictionary = {}
static var _surface_normal_cache: Dictionary = {}
static var _pbr_texture_cache: Dictionary = {}
static var _telegraph_fresnel_shader: Shader = null
static var _telegraph_overlay_cache: Dictionary = {}

static func _get_telegraph_fresnel_shader() -> Shader:
	if _telegraph_fresnel_shader == null:
		_telegraph_fresnel_shader = Shader.new()
		_telegraph_fresnel_shader.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 rim_color : source_color = vec4(0.48, 0.68, 0.98, 0.80);
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.4;
uniform float rim_intensity : hint_range(0.0, 4.0) = 0.88;
uniform float pulse_speed : hint_range(0.0, 12.0) = 0.0;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), fresnel_power);
	float pulse = (pulse_speed > 0.01) ? (0.72 + 0.28 * sin(TIME * pulse_speed)) : 1.0;
	ALBEDO = rim_color.rgb * rim_intensity * fresnel * pulse;
	ALPHA = clamp(fresnel * rim_color.a * pulse, 0.0, 1.0);
}
"""
	return _telegraph_fresnel_shader

static func _get_telegraph_overlay(key: String, col: Color, fresnel_power: float, rim_intensity: float, pulse_speed: float = 0.0) -> ShaderMaterial:
	if _telegraph_overlay_cache.has(key):
		return _telegraph_overlay_cache[key] as ShaderMaterial
	var smat := ShaderMaterial.new()
	smat.shader = _get_telegraph_fresnel_shader()
	smat.set_shader_parameter("rim_color", col)
	smat.set_shader_parameter("fresnel_power", fresnel_power)
	smat.set_shader_parameter("rim_intensity", rim_intensity)
	smat.set_shader_parameter("pulse_speed", pulse_speed)
	_telegraph_overlay_cache[key] = smat
	return smat

static func _load_pbr_texture(res_path: String) -> Texture2D:
	if _pbr_texture_cache.has(res_path):
		return _pbr_texture_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = null
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
		elif FileAccess.file_exists(res_path) and res_path.to_lower().ends_with(".png"):
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
			if not buf.is_empty():
				img = Image.new()
				if img.load_png_from_buffer(buf) != OK:
					img = null
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_pbr_texture_cache[res_path] = tex
	return tex

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NodeUtils.clear_meshes_recursive(self)

func setup(enemy_tier: String, pos: Vector3, player: PlayerController, prog: ProgressionSystem) -> void:
	var sp: String = String(TIER_DEFAULT_SPECIES.get(enemy_tier, "Thorn_Raptor"))
	var lvl := randi_range(5, 25) if enemy_tier in ["Weak", "Small"] else (randi_range(30, 75) if enemy_tier == "Medium" else randi_range(85, 145))
	setup_species(sp, lvl, pos, player, prog)

func setup_species(sp_name: String, lvl: int, pos: Vector3, player: PlayerController, prog: ProgressionSystem) -> void:
	species_name = sp_name if SPECIES_CATALOG.has(sp_name) else "Thorn_Raptor"
	wild_level = clampi(lvl, 1, 150)
	spawn_origin = pos
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	target_player = player
	progression = prog
	add_to_group("enemies")

	var cfg: Dictionary = SPECIES_CATALOG[species_name]
	creature_class = String(cfg.get("class", "Beast"))
	signature_mechanic = String(cfg.get("mechanic", "CHARGE_RUSH"))
	special_drop = String(cfg.get("special_drop", "Rare Relic"))
	tier = String(cfg["tier"])
	temperament = String(cfg["temperament"])
	archetype = String(cfg["archetype"])
	provoked = is_duel_opponent # Aggressive/Alpha auto-engage within aggro_range; keeps distant spawns dormant cleanly

	var lvl_mult := 1.0 + float(wild_level - 1) * 0.012
	max_hp = float(cfg["base_hp"]) * lvl_mult
	hp = max_hp
	max_shield = float(cfg["shield"]) * (1.0 + float(wild_level - 1) * 0.006)
	shield_hp = max_shield
	max_torpor = max_hp * 0.72
	torpor = 0.0
	attack_damage = float(cfg["dmg"]) * (1.0 + float(wild_level - 1) * 0.0065)
	move_speed = float(cfg["speed"])
	mount_speed = clampf(16.0 + move_speed * 1.4, 18.0, 26.0)
	base_attack_damage = attack_damage
	base_move_speed = move_speed
	var tactics := get_archetype_tactics()
	max_posture = maxf(55.0, max_hp * (0.55 if tier == "Boss" else 0.48) * float(tactics.get("posture_mult", 1.0)))
	posture = 0.0
	posture_broken_timer = 0.0
	_posture_decay_delay = 0.0
	base_color = cfg["primary"]
	boss_phase = 1
	var accent_color: Color = cfg["accent"]
	var eye_color: Color = cfg["eye"]
	_accent_base_color = accent_color
	_eye_base_color = eye_color
	leg_pivots.clear()
	arm_pivots.clear()
	tail_segments.clear()
	core_meshes.clear()
	eye_meshes.clear()
	phase_two_meshes.clear()
	_all_mesh_instances.clear()
	_telegraph_materials.clear()
	_anim_player = null
	_current_anim = ""
	_glb_instance = null
	_vfx_socket = null
	body_mesh = null
	body_base_position = Vector3.ZERO
	head_joint = null
	tail_mesh = null
	_active_telegraph_key = ""
	taming_method = String(TAMING_METHODS_BY_SPECIES.get(species_name, "torpor_knockout"))
	anti_cheese_cooldown = 0.0
	enrage_armor_ratio = 0.0
	is_shiny = false
	shiny_variant = ""
	_hit_recoil_timer = 0.0
	if _shiny_sparkle_aura != null and is_instance_valid(_shiny_sparkle_aura):
		_shiny_sparkle_aura.queue_free()
	_shiny_sparkle_aura = null
	var sc := float(cfg["scale"]) * randf_range(0.94, 1.07)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55 * sc
	cap.height = 1.65 * sc
	col.shape = cap
	col.position.y = 0.9 * sc
	add_child(col)

	model_root = Node3D.new()
	_hover_offset = CreatureAssetLibrary.get_hover_offset(species_name)
	_model_base_scale = Vector3.ONE * sc
	model_root.scale = _model_base_scale
	model_root.position.y = _hover_offset * sc
	add_child(model_root)

	var mob_spec: Dictionary = Asset3DSpecRegistry.get_mob_spec_by_species(species_name)
	var mob_id: String = String(mob_spec.get("id", ""))
	var glb_path: String = String(mob_spec.get("glb_path", ""))
	var loaded_glb: Node3D = CreatureAssetLibrary.instantiate(species_name)
	if loaded_glb != null:
		var tint_info: Array = CreatureAssetLibrary.get_tint(species_name)
		var sec_tint: Color = (tint_info[2] as Color) if tint_info.size() >= 3 else accent_color
		ToonMaterialLibrary.apply_creature_toon(loaded_glb, tint_info[0] as Color, sec_tint, float(tint_info[1]))
	elif not mob_id.is_empty() and not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		loaded_glb = Model3DLoader.load_asset(mob_id)
	if loaded_glb != null:
		_glb_instance = loaded_glb
		model_root.add_child(loaded_glb)
		_bind_glb_creature_nodes(loaded_glb, mob_spec)
	else:
		_build_ark_creature_mesh(base_color, accent_color, eye_color)
		_collect_mesh_telegraph_targets(model_root)

	if tier == "Boss":
		_attach_boss_silhouette_props(accent_color, eye_color)

	if tier == "Boss" or temperament == "Alpha":
		boss_slam_ring = MeshInstance3D.new()
		var ring_cyl := CylinderMesh.new()
		ring_cyl.top_radius = 6.8
		ring_cyl.bottom_radius = 6.8
		ring_cyl.height = 0.08
		boss_slam_ring.mesh = ring_cyl
		boss_slam_ring.position.y = 0.12
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.98, 0.16, 0.16, 0.45)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.2, 0.15)
		rmat.emission_energy_multiplier = 2.2
		boss_slam_ring.material_override = rmat
		boss_slam_ring.visible = false
		add_child(boss_slam_ring)

	label_3d = Label3D.new()
	label_3d.position.y = (2.55 + _hover_offset + (0.65 if tier == "Boss" else 0.0)) * sc
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_3d.visibility_range_begin = 0.0
	label_3d.visibility_range_end = 26.0
	label_3d.visibility_range_end_margin = 3.0
	label_3d.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	label_3d.no_depth_test = false
	label_3d.pixel_size = 0.0042
	label_3d.font_size = 26
	label_3d.outline_modulate = Color(0.0706, 0.0784, 0.1020, 0.94)
	label_3d.outline_size = 8
	label_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label_3d.add_to_group("taros_billboard_label")
	label_3d.set_meta("billboard_kind", "enemy")
	add_child(label_3d)
	_update_label()
	_update_visual_telegraph()
	if not is_duel_opponent and not tamed and randf() < SHINY_SPAWN_CHANCE:
		apply_shiny_variant()
	if is_instance_valid(target_player) and not is_duel_opponent:
		_is_dormant = global_position.distance_squared_to(target_player.global_position) > AI_SLEEP_DISTANCE * AI_SLEEP_DISTANCE
		visible = not _is_dormant

func _make_mat(col: Color, rough: float = 0.58, metal: float = 0.15, emit: bool = false, textured: bool = true, pbr_profile: String = "") -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	var floored := Color(
		maxf(col.r, ALBEDO_FLOOR.r),
		maxf(col.g, ALBEDO_FLOOR.g),
		maxf(col.b, ALBEDO_FLOOR.b),
		col.a
	)
	m.albedo_color = floored
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = false
	m.uv1_world_triplanar = false
	if textured:
		var texture_key := floored.to_html(false)
		if not _surface_albedo_cache.has(texture_key):
			var seed_value := texture_key.hash()
			_surface_albedo_cache[texture_key] = GameCatalog.build_noise_texture(seed_value, 0.075, 3, false, 128)
			_surface_normal_cache[texture_key] = GameCatalog.build_noise_texture(seed_value + 991, 0.09, 3, true, 128)
		m.albedo_texture = _surface_albedo_cache[texture_key]
		m.normal_enabled = true
		m.normal_texture = _surface_normal_cache[texture_key]
		m.normal_scale = 0.32
		var prof := pbr_profile.strip_edges().to_lower()
		if prof.is_empty():
			prof = "leather"
		var det_albedo := _load_pbr_texture("res://assets/textures/%s_albedo.png" % prof)
		var det_normal := _load_pbr_texture("res://assets/textures/%s_normal.png" % prof)
		var det_orm := _load_pbr_texture("res://assets/textures/%s_orm.png" % prof)
		if det_albedo != null:
			m.detail_enabled = true
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.detail_albedo = det_albedo
		if det_normal != null:
			m.detail_enabled = true
			m.detail_normal = det_normal
		if det_orm != null:
			m.ao_enabled = true
			m.orm_texture = det_orm
			m.ao_light_affect = 0.25
		m.uv1_scale = Vector3.ONE
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.0
	return m

func _find_animation_player_recursive(node: Node) -> AnimationPlayer:
	return NodeUtils.find_anim_player_recursive(node)

func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	return NodeUtils.find_skeleton_recursive(node)

func _find_node_recursive(node: Node, target_name: String) -> Node:
	return NodeUtils.find_node_by_name_recursive(node, target_name)

func _collect_mesh_telegraph_targets(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_all_mesh_instances.append(mi)
		var nl := String(mi.name).to_lower()
		var is_eye := nl.contains("eye")
		var is_core := nl.contains("core") or nl.contains("emissive") or nl.contains("glow") or nl.contains("orb") or nl.contains("rune")
		var mat: BaseMaterial3D = null
		if mi.material_override is BaseMaterial3D:
			var dup_mat := (mi.material_override as BaseMaterial3D).duplicate() as BaseMaterial3D
			mi.material_override = dup_mat
			mat = dup_mat
		elif mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var surf_mat := mi.get_surface_override_material(0)
			if surf_mat == null:
				surf_mat = mi.mesh.surface_get_material(0)
			if surf_mat is BaseMaterial3D:
				var dup_surf := (surf_mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				mi.set_surface_override_material(0, dup_surf)
				mat = dup_surf
		if mat != null:
			if is_eye:
				eye_meshes.append(mi)
				if _eye_mat == null:
					_eye_mat = mat
			elif is_core:
				core_meshes.append(mi)
				if _core_mat == null:
					_core_mat = mat
			else:
				if not _telegraph_materials.has(mat):
					_telegraph_materials.append(mat)
	for child in node.get_children():
		_collect_mesh_telegraph_targets(child)

func _bind_glb_creature_nodes(glb_root: Node3D, mob_spec: Dictionary) -> void:
	if creature_rig == null or not is_instance_valid(creature_rig):
		creature_rig = CreatureRig.new()
		creature_rig.name = "CreatureRig"
		creature_rig.archetype = archetype
		model_root.add_child(creature_rig)
	else:
		creature_rig.archetype = archetype
	if glb_root != null and not creature_rig.is_external_model_loaded():
		var saved_xf: Transform3D = glb_root.transform
		creature_rig.adopt_external_node(glb_root)
		glb_root.transform = saved_xf

	_anim_player = _find_animation_player_recursive(glb_root)
	if _anim_player != null:
		for loop_kind in ["idle", "walk"]:
			var loop_anim := CreatureAssetLibrary.resolve_clip(_anim_player, loop_kind)
			if not loop_anim.is_empty():
				var anim: Animation = _anim_player.get_animation(loop_anim)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		var idle_clip := CreatureAssetLibrary.resolve_clip(_anim_player, "idle")
		if not idle_clip.is_empty():
			_anim_player.play(idle_clip)
			var idle_anim: Animation = _anim_player.get_animation(idle_clip)
			if idle_anim != null and idle_anim.length > 0.05:
				_anim_player.seek(randf() * idle_anim.length, true)
			_current_anim = idle_clip

	var vfx_name := String(mob_spec.get("vfx_socket_name", "VFX_Origin"))
	_vfx_socket = _find_node_recursive(glb_root, vfx_name) as Node3D
	if _vfx_socket == null:
		_vfx_socket = _find_node_recursive(glb_root, "VFX_Origin") as Node3D

	var h_node := _find_node_recursive(glb_root, "Head_Joint") as Node3D
	if h_node == null:
		h_node = _find_node_recursive(glb_root, "Head") as Node3D
	if h_node == null:
		h_node = _find_node_recursive(glb_root, "Kraken_Head_Collar") as Node3D
	if h_node != null:
		head_joint = h_node
	else:
		head_joint = Node3D.new()
		head_joint.name = "Head_Joint"
		model_root.add_child(head_joint)

	if species_name == "Abyssal_Kraken" and head_joint.get_node_or_null("Kraken_Head") == null:
		var kh_marker := Node3D.new()
		kh_marker.name = "Kraken_Head"
		head_joint.add_child(kh_marker)

	_collect_mesh_telegraph_targets(glb_root)
	for mi in _all_mesh_instances:
		var nl := String(mi.name).to_lower()
		if body_mesh == null and (nl.contains("ribcage") or nl.contains("thorax") or nl.contains("torso") or nl.contains("mantle") or nl.contains("carapace")):
			body_mesh = mi
		if tail_mesh == null and (nl.contains("scorpion_tail") or nl.contains("tail")):
			tail_mesh = mi
	if body_mesh == null and not _all_mesh_instances.is_empty():
		body_mesh = _all_mesh_instances[0]
	if body_mesh != null:
		body_base_position = body_mesh.position
	if species_name == "Sunscale_Scorpion" and tail_mesh == null:
		tail_mesh = MeshInstance3D.new()
		tail_mesh.name = "Scorpion_Tail"
		tail_mesh.rotation_degrees.x = 48.0
		model_root.add_child(tail_mesh)

	var skel := _find_skeleton_recursive(glb_root)
	if skel != null:
		for bi in range(skel.get_bone_count()):
			var bname: String = skel.get_bone_name(bi)
			if bname.begins_with("Leg_") and bname.ends_with("_01"):
				var ba := BoneAttachment3D.new()
				ba.name = "%s_Pivot" % bname
				skel.add_child(ba)
				ba.bone_name = bname
				leg_pivots.append(ba)

	if leg_pivots.is_empty() and archetype != "serpent":
		var expected_legs := 2
		if archetype == "quadruped" or species_name == "Glacial_Mammoth":
			expected_legs = 4
		elif archetype == "arachnid":
			expected_legs = 4 if species_name == "Emerald_Mantis" else 6
		for li in range(expected_legs):
			var leg_pivot := Node3D.new()
			leg_pivot.name = "Leg_Pivot_%d" % li
			model_root.add_child(leg_pivot)
			leg_pivots.append(leg_pivot)

func _add_part_box(parent: Node3D, part_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_part_cyl(parent: Node3D, part_name: String, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_part_sphere(parent: Node3D, part_name: String, scale_v: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.scale = scale_v
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_articulated_limb(pivot_name: String, pivot_pos: Vector3, upper_len: float, lower_len: float, upper_r: float, lower_r: float, knee_fwd: float, foot_fwd: float, upper_mat: Material, lower_mat: Material, claw_mat: Material, is_arm: bool = false, splayed_out: float = 0.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = pivot_pos
	model_root.add_child(pivot)

	# Muscular haunch / shoulder socket sphere
	_add_part_sphere(pivot, "Haunch", Vector3(upper_r * 1.35, upper_r * 1.45, upper_r * 1.55), Vector3.ZERO, upper_mat)
	var knee_pos := Vector3(splayed_out * 0.55, -upper_len * 0.85, -knee_fwd)
	var upper_rot_deg: Vector3 = Quaternion(Vector3.DOWN, knee_pos.normalized()).get_euler() * (180.0 / PI)
	_add_part_cyl(pivot, "UpperLimb", upper_r * 1.1, upper_r * 0.82, knee_pos.length(), knee_pos * 0.5, upper_mat, upper_rot_deg)

	var knee_pivot := Node3D.new()
	knee_pivot.name = "Knee_Pivot"
	knee_pivot.position = knee_pos
	pivot.add_child(knee_pivot)
	_add_part_sphere(knee_pivot, "JointCap", Vector3(upper_r * 0.85, upper_r * 0.85, upper_r * 0.85), Vector3.ZERO, lower_mat)

	var pad_h: float = lower_r * 0.9
	var target_foot_y: float = -(upper_len + lower_len) * 0.88
	if not is_arm:
		target_foot_y = minf(knee_pos.y - 0.06, -pivot_pos.y + pad_h * 0.5)
	var foot_pos := Vector3(splayed_out, target_foot_y, -foot_fwd)
	var lower_vec := foot_pos - knee_pos
	var lower_rot_deg: Vector3 = Quaternion(Vector3.DOWN, lower_vec.normalized()).get_euler() * (180.0 / PI)
	_add_part_cyl(knee_pivot, "LowerLimb", lower_r * 1.05, lower_r * 0.78, lower_vec.length(), lower_vec * 0.5, lower_mat, lower_rot_deg)

	var ankle_pivot := Node3D.new()
	ankle_pivot.name = "Ankle_Pivot"
	ankle_pivot.position = lower_vec
	knee_pivot.add_child(ankle_pivot)
	_add_part_sphere(ankle_pivot, "AnkleCap", Vector3(lower_r * 0.85, lower_r * 0.75, lower_r * 0.85), Vector3.ZERO, lower_mat)

	# Grounded paw / hoof / claw extremity resting cleanly at min_y = 0.0
	_add_part_box(ankle_pivot, "ExtremityPad", Vector3(lower_r * 2.2, pad_h, lower_r * 2.5), Vector3(0.0, 0.0, -lower_r * 0.4), lower_mat)
	var talon_count := 2 if is_arm else 3
	for ti in range(talon_count):
		var tx := (float(ti) - float(talon_count - 1) * 0.5) * lower_r * 0.85
		_add_part_cyl(ankle_pivot, "Talon_%d" % ti, 0.008, lower_r * 0.28, lower_r * 1.5, Vector3(tx, -pad_h * 0.05, -lower_r * 1.65), claw_mat, Vector3(-88.0, 0.0, 0.0), 5)

	pivot.set_meta("knee_pivot", knee_pivot)
	pivot.set_meta("ankle_pivot", ankle_pivot)
	pivot.set_meta("is_arm", is_arm)
	return pivot

func _build_ribcage_mesh(rx: float, ry: float, length: float, upright: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var segs := 12
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stations: Array = []
	if upright:
		stations = [
			[-0.48 * length, rx * 0.72, ry * 0.72],
			[-0.14 * length, rx * 0.80, ry * 0.82],
			[0.24 * length, rx * 1.04, ry * 1.04],
			[0.48 * length, rx * 0.66, ry * 0.66]
		]
	else:
		# Rings proceed from +Z (pelvis/tail) to -Z (chest) for outward CW Godot front-face winding
		stations = [
			[0.48 * length, rx * 0.88, ry * 0.90],
			[0.16 * length, rx * 0.74, ry * 0.72],
			[-0.16 * length, rx * 1.02, ry * 1.08],
			[-0.48 * length, rx * 0.76, ry * 0.84]
		]
	var ring_count := stations.size()
	for r in range(ring_count):
		var row: Array = stations[r] as Array
		var pos_v := float(row[0])
		var r_a := float(row[1])
		var r_b := float(row[2])
		var v_coord := float(r) / float(maxi(1, ring_count - 1))
		for s in range(segs):
			var th := float(s) / float(segs) * TAU
			var ca := cos(th)
			var sa := sin(th)
			var pt := Vector3(ca * r_a, pos_v, sa * r_b) if upright else Vector3(ca * r_a * (1.0 - 0.14 * maxf(0.0, -sa)), sa * r_b, pos_v)
			verts.append(pt)
			uvs.append(Vector2(float(s) / float(segs), v_coord))
	for r in range(ring_count - 1):
		var row0 := r * segs
		var row1 := (r + 1) * segs
		for s in range(segs):
			var sn := (s + 1) % segs
			var i00 := row0 + s
			var i10 := row0 + sn
			var i01 := row1 + s
			var i11 := row1 + sn
			indices.append(i00); indices.append(i11); indices.append(i01)
			indices.append(i00); indices.append(i10); indices.append(i11)
	var bot_center := Vector3(0.0, float((stations[0] as Array)[0]), 0.0) if upright else Vector3(0.0, 0.0, float((stations[0] as Array)[0]))
	var top_center := Vector3(0.0, float((stations[ring_count - 1] as Array)[0]), 0.0) if upright else Vector3(0.0, 0.0, float((stations[ring_count - 1] as Array)[0]))
	var bot_idx := verts.size()
	verts.append(bot_center)
	uvs.append(Vector2(0.5, 0.0))
	for s in range(segs):
		var sn := (s + 1) % segs
		indices.append(bot_idx); indices.append(sn); indices.append(s)
	var top_idx := verts.size()
	verts.append(top_center)
	uvs.append(Vector2(0.5, 1.0))
	var top_row := (ring_count - 1) * segs
	for s in range(segs):
		var sn := (s + 1) % segs
		indices.append(top_idx); indices.append(top_row + s); indices.append(top_row + sn)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(norms.size()):
		norms[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var ia := indices[ti]
		var ib := indices[ti + 1]
		var ic := indices[ti + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn; norms[ib] += fn; norms[ic] += fn
	for i in range(norms.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 0.000001 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_ark_creature_mesh(primary: Color, accent: Color, eye_col: Color) -> void:
	var is_metal_construct := (creature_class == "Construct" and species_name in ["Clockwork_Stalker", "Steam_Sentinel"])
	var is_stone_construct := (creature_class == "Construct" and not is_metal_construct)
	var body_rough := 0.32 if is_metal_construct else (0.82 if is_stone_construct else 0.62)
	var body_metal := 0.85 if is_metal_construct else (0.28 if archetype in ["wyvern", "alpha_rex"] else 0.12)
	var mob_spec := {"species_name": species_name, "class": creature_class, "rig_archetype": archetype, "metallic": body_metal}
	var prof_pri := Model3DLoader._resolve_mob_organic_profile(mob_spec, "primary")
	var prof_sec := Model3DLoader._resolve_mob_organic_profile(mob_spec, "secondary")
	var prof_trim := Model3DLoader._resolve_mob_organic_profile(mob_spec, "trim")
	var body_mat := _make_mat(primary, body_rough, body_metal, false, true, prof_pri)
	var accent_mat := _make_mat(accent, 0.42, 0.35 if is_metal_construct else 0.18, false, true, prof_sec)
	var trim_col := Color(0.88, 0.68, 0.24) if is_metal_construct else (accent if archetype == "oni" or creature_class == "Insect" else Color(0.85, 0.81, 0.72))
	_trim_mat = _make_mat(trim_col, 0.36, 0.75 if is_metal_construct else 0.08, false, true, prof_trim)
	_core_mat = _make_mat(accent, 0.20, 0.12, true, false)
	_eye_mat = _make_mat(eye_col, 0.18, 0.0, true, false)

	var is_upright := archetype in ["oni", "golem", "titan"] and species_name != "Glacial_Mammoth" and species_name != "Abyssal_Kraken"

	# 1. Deep-Narrow Ribcage Barrel + Abdominal Tuck + Muscular Haunches (clean unrotated upright coords)
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Ribcage_Torso"
	var rib_rx := 0.36
	var rib_ry := 0.52  # Deep-narrow chest barrel (1.45:1)
	var rib_len := 1.15
	match archetype:
		"serpent":
			rib_rx = 0.26; rib_ry = 0.26; rib_len = 0.95
		"arachnid":
			rib_rx = 0.42; rib_ry = 0.32; rib_len = 0.95
		"titan":
			rib_rx = 0.62; rib_ry = 0.58; rib_len = 1.25
		"oni":
			rib_rx = 0.42; rib_ry = 0.32; rib_len = 0.78
		"golem":
			rib_rx = 0.48; rib_ry = 0.44; rib_len = 0.96
		"alpha_rex":
			rib_rx = 0.46; rib_ry = 0.64; rib_len = 1.35
		"quadruped":
			rib_rx = 0.38; rib_ry = 0.52; rib_len = 1.15
	body_mesh.mesh = _build_ribcage_mesh(rib_rx, rib_ry, rib_len, is_upright)
	body_mesh.position = Vector3(0.0, 1.24 if is_upright else (0.58 if archetype in ["serpent", "arachnid"] else 0.96), 0.0)
	body_base_position = body_mesh.position
	body_mesh.material_override = body_mat
	model_root.add_child(body_mesh)

	# Abdominal tuck-up, muscular pelvis haunches & sternal keel attached cleanly in upright coordinates
	if not is_upright and species_name != "Abyssal_Kraken":
		_add_part_sphere(body_mesh, "Abdominal_Tuck", Vector3(rib_rx * 0.76, rib_ry * 0.74, rib_len * 0.22), Vector3(0.0, 0.04, 0.24 * rib_len), body_mat)
		_add_part_sphere(body_mesh, "Pelvis_Haunches", Vector3(rib_rx * 0.96, rib_ry * 0.92, rib_len * 0.26), Vector3(0.0, 0.02, 0.44 * rib_len), body_mat)
		_add_part_box(body_mesh, "Chest_Keel", Vector3(rib_rx * 0.54, rib_ry * 0.52, rib_len * 0.46), Vector3(0.0, -0.38 * rib_ry, -0.18 * rib_len), accent_mat)

	# Weak-point / Elemental Core attached to torso
	var core_pos := Vector3(0.0, 0.12, -0.34) if is_upright else Vector3(0.0, 0.45 * rib_ry, -0.10 * rib_len)
	var core_mi := _add_part_sphere(body_mesh, "WeakPoint_Core", Vector3(0.16, 0.16, 0.14), core_pos, _core_mat)
	core_meshes.append(core_mi)

	# 2. 2-Block Cranium + Tapered Snout Wedge + Brow Ridge + Lower Jaw + Glowing Eyes
	head_joint = Node3D.new()
	head_joint.name = "Head_Joint"
	if species_name == "Abyssal_Kraken":
		head_joint.position = Vector3(0.0, 0.76, -0.22)
		model_root.add_child(head_joint)
		_add_part_sphere(head_joint, "Kraken_Head", Vector3(0.46, 0.36, 0.44), Vector3.ZERO, body_mat)
		for side in [-1.0, 1.0]:
			var eye_mi := _add_part_sphere(head_joint, "Eye_%s" % side, Vector3(0.11, 0.09, 0.09), Vector3(float(side) * 0.30, 0.04, -0.32), _eye_mat)
			eye_meshes.append(eye_mi)
	else:
		head_joint.position = Vector3(0.0, body_mesh.position.y + (0.76 if is_upright else 0.36), -0.14 if is_upright else (-1.18 if archetype == "serpent" else -0.96))
		model_root.add_child(head_joint)

		var head_scale := 1.32 if archetype in ["alpha_rex", "titan"] else 1.0
		_add_part_cyl(head_joint, "Neck_Bridge", 0.16 * head_scale, 0.21 * head_scale, 0.44 * head_scale, Vector3(0.0, -0.12 * head_scale, 0.24 * head_scale), body_mat, Vector3(68.0, 0.0, 0.0), 8)
		_add_part_box(head_joint, "Cranium_Occipital", Vector3(0.42, 0.32, 0.36) * head_scale, Vector3(0.0, 0.05 * head_scale, 0.06 * head_scale), body_mat)
		_add_part_box(head_joint, "Cranium_Cheek", Vector3(0.46, 0.22, 0.30) * head_scale, Vector3(0.0, -0.02 * head_scale, -0.04 * head_scale), accent_mat)
		_add_part_box(head_joint, "Brow_Ridge", Vector3(0.46, 0.10, 0.26) * head_scale, Vector3(0.0, 0.14 * head_scale, -0.14 * head_scale), accent_mat, Vector3(12.0, 0.0, 0.0))
		_add_part_cyl(head_joint, "Snout_Wedge", 0.11 * head_scale, 0.19 * head_scale, 0.38 * head_scale, Vector3(0.0, 0.0, -0.28 * head_scale), body_mat, Vector3(-90.0, 0.0, 0.0), 6)
		_add_part_cyl(head_joint, "Lower_Jaw", 0.08 * head_scale, 0.15 * head_scale, 0.32 * head_scale, Vector3(0.0, -0.12 * head_scale, -0.24 * head_scale), accent_mat, Vector3(-76.0, 0.0, 0.0), 6)

		for side in [-1.0, 1.0]:
			var eye_mi := _add_part_sphere(head_joint, "Eye_%s" % side, Vector3(0.068, 0.068, 0.055) * head_scale, Vector3(float(side) * 0.16 * head_scale, 0.06 * head_scale, -0.20 * head_scale), _eye_mat)
			eye_meshes.append(eye_mi)
			if archetype in ["alpha_rex", "wyvern", "raptor", "serpent"]:
				_add_part_cyl(head_joint, "Fang_%s" % side, 0.006, 0.024 * head_scale, 0.12 * head_scale, Vector3(float(side) * 0.09 * head_scale, -0.08 * head_scale, -0.40 * head_scale), _trim_mat, Vector3(180.0, 0.0, 0.0), 5)

	# 3. Species-Specific Head/Body Landmarks & Phase II Enrage Crown Spines
	if archetype == "oni":
		for side in [-1.0, 1.0]:
			_add_part_cyl(head_joint, "Oni_Horn_%s" % side, 0.014, 0.055, 0.44, Vector3(float(side) * 0.18, 0.28, -0.05), _trim_mat, Vector3(-18.0, 0.0, -float(side) * 24.0), 7)
			_add_part_box(body_mesh, "Sode_Pauldron_%s" % side, Vector3(0.32, 0.24, 0.44), Vector3(float(side) * 0.56, 0.20, 0.0), accent_mat, Vector3(0.0, 0.0, -float(side) * 18.0))
		if species_name == "Oni_Tennen_Suit":
			var halo := MeshInstance3D.new()
			var ht := TorusMesh.new()
			ht.inner_radius = 0.48
			ht.outer_radius = 0.56
			halo.mesh = ht
			halo.position = Vector3(0.0, 0.22, 0.42)
			halo.rotation_degrees.x = 90.0
			halo.material_override = _core_mat
			body_mesh.add_child(halo)
			core_meshes.append(halo)
		elif species_name in ["Oni_Hanpon", "Obsidian_Oni"]:
			var club := _add_part_cyl(body_mesh, "Kanabo_Club", 0.085, 0.038, 1.05, Vector3(0.56, 0.12, -0.42), _trim_mat, Vector3(45.0, 0.0, -10.0), 8)
			core_meshes.append(club)
	elif species_name == "Glimmer_Stag":
		for side in [-1.0, 1.0]:
			_add_part_cyl(head_joint, "Antler_Main_%s" % side, 0.015, 0.035, 0.65, Vector3(float(side) * 0.24, 0.34, 0.04), _trim_mat, Vector3(12.0, 0.0, -float(side) * 32.0), 6)
			var tip := _add_part_cyl(head_joint, "Antler_Tine_%s" % side, 0.008, 0.022, 0.34, Vector3(float(side) * 0.36, 0.54, -0.06), _core_mat, Vector3(-24.0, 0.0, -float(side) * 18.0), 5)
			core_meshes.append(tip)
	elif species_name == "Glacial_Mammoth":
		_add_part_cyl(head_joint, "Trunk", 0.055, 0.11, 1.15, Vector3(0.0, -0.42, -0.46), body_mat, Vector3(-16.0, 0.0, 0.0), 8)
		for side in [-1.0, 1.0]:
			_add_part_cyl(head_joint, "Tusk_%s" % side, 0.018, 0.075, 1.05, Vector3(float(side) * 0.34, -0.22, -0.42), _trim_mat, Vector3(62.0, -float(side) * 18.0, 0.0), 8)
	elif species_name in ["Mossback_Strider", "Dune_Carapace", "Tide_Snapper"]:
		_add_part_sphere(body_mesh, "Carapace_Dome", Vector3(0.58, 0.34, 0.52), Vector3(0.0, 0.36 * rib_ry, 0.0), accent_mat)
		if species_name == "Dune_Carapace":
			_add_part_cyl(head_joint, "Nasal_Horn", 0.012, 0.075, 0.45, Vector3(0.0, 0.14, -0.46), _trim_mat, Vector3(-52.0, 0.0, 0.0), 6)
	elif species_name in ["Clockwork_Stalker", "Steam_Sentinel"]:
		_add_part_cyl(body_mesh, "Chest_Gear", 0.24, 0.24, 0.10, Vector3(0.0, 0.05, -0.44), _trim_mat, Vector3(90.0, 0.0, 0.0), 10)
		for side in [-1.0, 1.0]:
			_add_part_cyl(body_mesh, "Boiler_Stack_%s" % side, 0.10, 0.12, 0.58, Vector3(float(side) * 0.24, 0.56, 0.26), accent_mat, Vector3.ZERO, 8)
	elif species_name == "Abyssal_Kraken":
		_add_part_sphere(body_mesh, "Kraken_Mantle", Vector3(0.75, 0.95, 0.75), Vector3(0.0, 0.72, 0.0), body_mat)
		for ti in range(8):
			var ang := float(ti) * TAU / 8.0
			var t_piv := Node3D.new()
			t_piv.name = "TentaclePivot_%02d" % (ti + 1)
			t_piv.position = Vector3(cos(ang) * 0.55, 0.42, sin(ang) * 0.55)
			model_root.add_child(t_piv)
			_add_part_cyl(t_piv, "TentacleMesh", 0.03, 0.12, 1.35, Vector3(cos(ang) * 0.45, -0.18, sin(ang) * 0.45), accent_mat if ti % 2 == 1 else body_mat, Vector3(sin(ang) * 65.0, 0.0, -cos(ang) * 65.0), 7)
			tail_segments.append(t_piv)
	else:
		for i in range(4):
			var spine_mat: Material = _core_mat if (species_name == "Canopy_Stalker" and i in [1, 2]) else _trim_mat
			var sp_mi := _add_part_cyl(model_root, "Dorsal_Spine_%d" % i, 0.018, 0.088, 0.36 if archetype in ["alpha_rex", "wyvern", "serpent"] else 0.24, Vector3(0.0, body_mesh.position.y + 0.50, -0.45 + float(i) * 0.32), spine_mat, Vector3(-18.0, 0.0, 0.0), 6)
			if spine_mat == _core_mat:
				core_meshes.append(sp_mi)

	# Phase II Enrage Silhouette Flare Nodes (hidden until boss_phase >= 2)
	var enrage_mat := _make_mat(Color(0.55, 0.15, 0.21), 0.25, 0.4, true, false)
	for side in [-1.0, 1.0]:
		var flare := _add_part_cyl(head_joint, "Phase2_Crest_%s" % side, 0.012, 0.085, 0.55, Vector3(float(side) * 0.26, 0.24, 0.10), enrage_mat, Vector3(24.0, 0.0, -float(side) * 32.0), 5)
		flare.visible = false
		flare.scale = Vector3.ONE * 0.2
		phase_two_meshes.append(flare)
	var dorsal_flare := _add_part_cyl(body_mesh, "Phase2_DorsalCrown", 0.02, 0.14, 0.62, Vector3(0.0, 0.48, 0.0), enrage_mat, Vector3(-25.0, 0.0, 0.0), 6)
	dorsal_flare.visible = false
	dorsal_flare.scale = Vector3.ONE * 0.2
	phase_two_meshes.append(dorsal_flare)

	# 4. Tail & Articulated Serpent / Scorpion Segments
	if archetype != "oni" and species_name != "Abyssal_Kraken":
		tail_mesh = _add_part_cyl(model_root, "Tail", 0.04, 0.14, 1.35 if archetype in ["serpent", "arachnid"] else 1.15, Vector3(0.0, body_mesh.position.y + (0.40 if archetype == "arachnid" else 0.02), 1.08), accent_mat, Vector3(48.0 if archetype == "arachnid" else -82.0, 0.0, 0.0), 8)
		if archetype == "serpent":
			for si in range(5):
				var t_seg := Node3D.new()
				t_seg.name = "SerpentCoil_%d" % si
				t_seg.position = Vector3(sin(float(si) * 1.1) * 0.26, 0.26, 0.35 + float(si) * 0.42)
				model_root.add_child(t_seg)
				_add_part_sphere(t_seg, "CoilMesh", Vector3(0.24 - float(si) * 0.032, 0.22 - float(si) * 0.028, 0.28), Vector3.ZERO, body_mat if si % 2 == 0 else accent_mat)
				tail_segments.append(t_seg)
		elif species_name == "Sunscale_Scorpion":
			var st_bulb := _add_part_sphere(tail_mesh, "Stinger_Bulb", Vector3(0.14, 0.18, 0.14), Vector3(0.0, 0.68, -0.18), _core_mat)
			core_meshes.append(st_bulb)
			_add_part_cyl(tail_mesh, "Stinger_Barb", 0.008, 0.045, 0.32, Vector3(0.0, 0.80, -0.34), _trim_mat, Vector3(-115.0, 0.0, 0.0), 5)

	# 5. Articulated Legs (leg_pivots) & Forelimbs (arm_pivots) — strictly 2 legs for raptors!
	if archetype == "arachnid":
		var leg_rows := 2 if species_name == "Emerald_Mantis" else 3
		for ri in range(leg_rows):
			var z_off := (float(ri) - float(leg_rows - 1) * 0.5) * 0.45
			for side in [-1.0, 1.0]:
				leg_pivots.append(_build_articulated_limb("Leg_%d_%s" % [ri, side], Vector3(float(side) * 0.45, 0.46, z_off), 0.28, 0.26, 0.075, 0.055, -0.05, 0.02, body_mat, accent_mat, _trim_mat, false, float(side) * 0.42))
		for side in [-1.0, 1.0]:
			arm_pivots.append(_build_articulated_limb("ScytheArm_%s" % side, Vector3(float(side) * 0.26, 0.72, -0.45), 0.32, 0.32, 0.08, 0.06, 0.26, 0.40, accent_mat, _trim_mat, _trim_mat, true, float(side) * 0.12))
	elif archetype in ["raptor", "alpha_rex"]:
		for side in [-1.0, 1.0]:
			leg_pivots.append(_build_articulated_limb("Leg_%s" % side, Vector3(float(side) * 0.32, 0.68, 0.06), 0.38, 0.38, 0.14, 0.09, 0.18, -0.06, body_mat, accent_mat, _trim_mat, false))
			arm_pivots.append(_build_articulated_limb("Forelimb_%s" % side, Vector3(float(side) * 0.24, 0.88, -0.36), 0.22, 0.20, 0.07, 0.05, 0.16, 0.24, body_mat, accent_mat, _trim_mat, true))
	elif archetype == "quadruped" or species_name == "Glacial_Mammoth":
		var wx := 0.48 if species_name == "Glacial_Mammoth" else 0.34
		for z_off in [-0.46, 0.46]:
			for side in [-1.0, 1.0]:
				leg_pivots.append(_build_articulated_limb("Leg_%s_%s" % [z_off, side], Vector3(float(side) * wx, 0.66, z_off), 0.36, 0.36, 0.12, 0.09, 0.06 if z_off < 0.0 else -0.08, 0.04, body_mat, accent_mat, _trim_mat, false))
		if species_name == "Tide_Snapper":
			for side in [-1.0, 1.0]:
				arm_pivots.append(_build_articulated_limb("ClawArm_%s" % side, Vector3(float(side) * 0.38, 0.64, -0.44), 0.28, 0.26, 0.11, 0.13, 0.24, 0.42, body_mat, accent_mat, _trim_mat, true))
	elif archetype in ["oni", "golem", "titan"] and species_name != "Abyssal_Kraken":
		var lx := 0.32 if archetype == "titan" else 0.24
		for side in [-1.0, 1.0]:
			leg_pivots.append(_build_articulated_limb("Leg_%s" % side, Vector3(float(side) * lx, 0.72, 0.0), 0.40, 0.40, 0.15, 0.12, 0.06, 0.08, body_mat, accent_mat, _trim_mat, false))
			arm_pivots.append(_build_articulated_limb("Arm_%s" % side, Vector3(float(side) * (lx + 0.26), 1.38, -0.04), 0.42, 0.38, 0.13, 0.11, 0.14, 0.28, body_mat, accent_mat, _trim_mat, true))
	elif archetype == "wyvern":
		for side in [-1.0, 1.0]:
			leg_pivots.append(_build_articulated_limb("Leg_%s" % side, Vector3(float(side) * 0.28, 0.64, 0.04), 0.36, 0.34, 0.12, 0.08, 0.16, -0.04, body_mat, accent_mat, _trim_mat, false))
			var wing := MeshInstance3D.new()
			wing.name = "Wing_%s" % side
			var wb := BoxMesh.new()
			wb.size = Vector3(1.45, 0.06, 0.68)
			wing.mesh = wb
			wing.position = Vector3(float(side) * 1.02, 1.28, -0.04)
			wing.rotation_degrees.z = -float(side) * 18.0
			wing.material_override = accent_mat
			_add_part_cyl(wing, "WingSpar", 0.04, 0.06, 1.35, Vector3(0.0, 0.04, -0.32), body_mat, Vector3(0.0, 0.0, 90.0), 6)
			model_root.add_child(wing)
			if float(side) < 0.0:
				left_wing = wing
			else:
				right_wing = wing

func _trigger_signature_mechanic(dist: float) -> void:
	if not is_instance_valid(target_player) or target_player.creative_mode:
		return
	mechanic_cooldown = randf_range(6.5, 9.5)
	var sp_label := species_name.replace("_", " ")
	match signature_mechanic:
		"TIDE_PULL":
			if dist <= 16.0:
				var pull := (global_position - target_player.global_position).normalized() * 9.5
				target_player.velocity += pull
				if target_player.world:
					target_player.world.spawn_vfx_burst(target_player.global_position + Vector3(0, 1.0, 0), Color(0.22, 0.86, 0.95, 0.82), 1.3, true)
				target_player.status_message.emit("[%s] unleashed TIDE PULL!" % sp_label)
		"ONI_RAGE":
			move_speed = minf(base_move_speed * 1.36, move_speed * 1.12)
			attack_damage = minf(base_attack_damage * 1.32, attack_damage * 1.08)
			if target_player.world:
				target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.5, 0), Color(0.98, 0.18, 0.14, 0.85), 1.6, true)
			target_player.status_message.emit("[%s] entered ONI RAGE!" % sp_label)
		"SHADOW_BLINK":
			if dist <= 18.0:
				var behind := target_player.global_position + target_player.transform.basis.z * 3.4
				if target_player.world:
					behind.y = target_player.world.get_terrain_height(behind.x, behind.z) + 1.0
					target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.2, 0), Color(0.55, 0.25, 0.92, 0.85), 1.1, true)
				global_position = behind
				target_player.status_message.emit("[%s] used SHADOW BLINK!" % sp_label)
		"FIRE_BREATH", "FROST_BREATH", "VENOM_SPIT", "POISON_SPORE", "STEAM_VENT":
			if dist <= 11.0:
				var col := Color(1.0, 0.38, 0.12, 0.82) if signature_mechanic == "FIRE_BREATH" else (Color(0.42, 0.92, 1.0, 0.82) if signature_mechanic == "FROST_BREATH" else Color(0.45, 0.94, 0.28, 0.82))
				if target_player.world:
					target_player.world.spawn_vfx_burst(target_player.global_position + Vector3(0, 1.1, 0), col, 1.5, true)
				target_player.receive_enemy_attack(attack_damage * 0.75, self)
				target_player.status_message.emit("[%s] cast %s!" % [sp_label, signature_mechanic.replace("_", " ")])
		"SHELL_FORTIFY":
			shield_hp = minf(max_shield + 30.0, shield_hp + 30.0)
			target_player.status_message.emit("[%s] fortified its Shell (+30 Shield)!" % sp_label)
		"CHARGE_RUSH":
			var dir := (target_player.global_position - global_position).normalized()
			velocity += dir * 18.0
			target_player.status_message.emit("[%s] triggered CHARGE RUSH!" % sp_label)
		"SPIRIT_DASH":
			var dash := Vector3(randf_range(-1.0, 1.0), 0.1, randf_range(-1.0, 1.0)).normalized() * 15.0
			velocity += dash
			shield_hp = minf(max_shield + 20.0, shield_hp + 20.0)
			if target_player.world:
				target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.45, 0.96, 0.88, 0.82), 1.2, true)
			target_player.status_message.emit("[%s] shimmered with SPIRIT DASH!" % sp_label)
		"PACK_HOWL":
			var rallied := 0
			for node in get_tree().get_nodes_in_group("enemies"):
				if node is EnemyEntity and node != self:
					var other := node as EnemyEntity
					if other.global_position.distance_squared_to(global_position) <= 324.0:
						other.provoked = true
						other.move_speed = minf(other.base_move_speed * 1.22, other.move_speed * 1.12)
						rallied += 1
			if target_player.world:
				target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.3, 0), Color(0.95, 0.72, 0.22, 0.82), 1.4, true)
			target_player.status_message.emit("[%s] howled PACK HOWL (%d alerted)!" % [sp_label, rallied])
		"RAZOR_SLASH":
			if dist <= 6.0:
				var dir := (target_player.global_position - global_position).normalized()
				velocity += dir * 12.0
				target_player.receive_enemy_attack(attack_damage * 1.15, self)
				if target_player.world:
					target_player.world.spawn_vfx_burst(target_player.global_position + Vector3(0, 1.0, 0), Color(0.32, 0.96, 0.42, 0.85), 1.2, true)
				target_player.status_message.emit("[%s] struck with RAZOR SLASH!" % sp_label)
		"SAND_BURST":
			if dist <= 9.0:
				var push := (target_player.global_position - global_position).normalized() * 10.5 + Vector3(0.0, 2.8, 0.0)
				target_player.velocity += push
				target_player.receive_enemy_attack(attack_damage * 0.55, self)
				if target_player.world:
					target_player.world.spawn_vfx_burst(target_player.global_position + Vector3(0, 0.9, 0), Color(0.92, 0.76, 0.34, 0.82), 1.6, true)
				target_player.status_message.emit("[%s] erupted with SAND BURST!" % sp_label)
		"SONIC_SCREECH":
			if dist <= 13.0:
				if target_player.progression:
					target_player.progression.stamina = maxf(0.0, target_player.progression.stamina - 18.0)
				target_player.receive_enemy_attack(attack_damage * 0.50, self)
				if target_player.world:
					target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.4, 0), Color(0.72, 0.34, 0.96, 0.85), 1.7, true)
				target_player.status_message.emit("[%s] shrieked SONIC SCREECH (-18 Stamina)!" % sp_label)
		"ALPHA_SLAM":
			if dist <= 12.0:
				if boss_slam_windup <= 0.0:
					boss_slam_windup = 0.9
					if boss_slam_ring: boss_slam_ring.visible = true
				var shock := (target_player.global_position - global_position).normalized() * 8.0 + Vector3(0.0, 3.2, 0.0)
				target_player.velocity += shock
				if target_player.world:
					target_player.world.spawn_vfx_burst(global_position + Vector3(0, 0.8, 0), Color(0.98, 0.24, 0.16, 0.88), 2.2, true)
				target_player.status_message.emit("[%s] roared ALPHA SLAM!" % sp_label)
		_:
			pass

static func get_boss_phase_for_health_ratio(health_ratio: float) -> int:
	return 2 if health_ratio <= 0.50 else 1

func _apply_phase_two_visuals(active: bool) -> void:
	if _eye_mat:
		_eye_mat.emission = Color(1.0, 0.22, 0.12) if active else _eye_base_color
		_eye_mat.emission_energy_multiplier = 3.8 if active else 2.0
	if _core_mat:
		_core_mat.emission = Color(0.96, 0.42, 0.14) if active else _accent_base_color
		_core_mat.emission_energy_multiplier = 3.4 if active else 2.0
	for flare in phase_two_meshes:
		if is_instance_valid(flare):
			flare.visible = active
			flare.scale = Vector3(1.18, 1.28, 1.18) if active else Vector3.ONE * 0.2

func _attach_boss_silhouette_props(accent_color: Color, eye_color: Color) -> void:
	var top_y := 1.45 if species_name == "Alpha_Taros_Rex" else 0.72
	var center_x := 0.0
	var center_z := 0.0
	var span_x := 0.85
	if _glb_instance != null:
		var box := CreatureAssetLibrary._combined_aabb(_glb_instance)
		if box.size.length() > 0.05:
			center_x = box.position.x + box.size.x * 0.5
			center_z = box.position.z + box.size.z * 0.5
			top_y = box.position.y + box.size.y
			span_x = maxf(box.size.x, box.size.z * 0.5)
	var ring_inner := clampf(span_x * 0.16, 0.18, 0.38)
	var ring_outer := ring_inner + 0.045
	var crown_root := Node3D.new()
	crown_root.name = "Boss_Silhouette_Crown"
	var crown_y := (top_y * 0.58) if species_name == "Alpha_Taros_Rex" else (top_y + ring_outer * 0.45)
	crown_root.position = Vector3(center_x, crown_y, center_z)
	model_root.add_child(crown_root)

	var crest_mat := StandardMaterial3D.new()
	crest_mat.albedo_color = accent_color
	crest_mat.emission_enabled = true
	crest_mat.emission = eye_color
	crest_mat.emission_energy_multiplier = 1.45
	crest_mat.metallic = 0.65
	crest_mat.roughness = 0.28

	# Boss dorsal/crown halo ring sized to actual normalized mesh
	var halo := MeshInstance3D.new()
	halo.name = "Boss_Halo_Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = ring_inner
	torus.outer_radius = ring_outer
	torus.rings = 18
	torus.ring_segments = 8
	halo.mesh = torus
	halo.rotation_degrees = Vector3(72.0, 0.0, 0.0) if species_name == "Alpha_Taros_Rex" else Vector3(12.0, 0.0, 0.0)
	halo.material_override = crest_mat
	crown_root.add_child(halo)

	# 3 regal crown spikes scaled proportionally to the ring
	var spike_h := clampf(ring_inner * 1.15, 0.20, 0.42)
	for i in range(3):
		var spike := MeshInstance3D.new()
		spike.name = "Boss_Crown_Spike_%d" % i
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.012
		cyl.bottom_radius = clampf(ring_inner * 0.18, 0.035, 0.075)
		cyl.height = spike_h if i == 1 else spike_h * 0.72
		cyl.radial_segments = 6
		spike.mesh = cyl
		var x_off := (float(i) - 1.0) * (ring_inner * 0.65)
		spike.position = Vector3(x_off, cyl.height * 0.48, 0.0)
		spike.rotation_degrees = Vector3(0.0, 0.0, -x_off * 60.0)
		spike.material_override = crest_mat
		crown_root.add_child(spike)

func _enter_boss_phase_two() -> void:
	if boss_phase >= 2:
		return
	boss_phase = 2
	enrage_armor_ratio = 0.22
	move_speed = minf(base_move_speed * 1.30, move_speed * 1.22)
	attack_damage = minf(base_attack_damage * 1.30, attack_damage * 1.22)
	mechanic_cooldown = 0.0
	boss_slam_cooldown = 0.0
	_apply_phase_two_visuals(true)
	_play_taunt()
	TarosEventBus.get_bus().boss_phase_changed.emit(self, species_name, boss_phase)
	if target_player:
		target_player.status_message.emit("%s entered PHASE II — Enraged (Armor Up)!" % species_name.replace("_", " "))
		if target_player.world:
			target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.8, 0), Color(1.0, 0.20, 0.10, 0.92), 2.2, true)
	_update_label()

func get_taming_method() -> String:
	return taming_method if not taming_method.is_empty() else String(TAMING_METHODS_BY_SPECIES.get(species_name, "torpor_knockout"))

func apply_shiny_variant(variant_name: String = "") -> String:
	if is_shiny:
		return shiny_variant
	var keys := SHINY_VARIANTS.keys()
	var chosen := variant_name.strip_edges()
	if chosen.is_empty() or not SHINY_VARIANTS.has(chosen):
		chosen = String(keys[randi() % keys.size()])
	is_shiny = true
	shiny_variant = chosen
	max_hp *= 1.25
	hp = max_hp
	attack_damage *= 1.25
	move_speed *= 1.12
	var glow_col: Color = SHINY_VARIANTS[chosen] as Color
	if not traits.has("Shiny: %s" % chosen):
		traits.append("Shiny: %s" % chosen)
	if is_instance_valid(model_root):
		var shiny_key := "shiny_" + chosen
		var rim_mat := _get_telegraph_overlay(shiny_key, Color(glow_col.r, glow_col.g, glow_col.b, 0.78), 2.8, 1.45, 2.2)
		_active_telegraph_key = shiny_key
		for mi in _all_mesh_instances:
			if is_instance_valid(mi):
				mi.material_overlay = rim_mat
				if mi.material_override is ShaderMaterial:
					var sm := mi.material_override as ShaderMaterial
					if sm.shader == OmniSurfaceLibrary.OMNI_SOLID_SHADER:
						sm.set_shader_parameter("edge_or_vein_emission", glow_col)
						OmniSurfaceLibrary.apply_state(sm, -1.0, -1.0, -1.0, 0.82)
	_shiny_sparkle_aura = CombatJuiceVFX.attach_shiny_sparkle_aura(self, glow_col)
	return shiny_variant

func set_omni_dissolve(amount: float) -> void:
	var d := clampf(amount, 0.0, 1.0)
	for mi in _all_mesh_instances:
		if is_instance_valid(mi) and mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			if sm.shader == OmniSurfaceLibrary.OMNI_SOLID_SHADER:
				OmniSurfaceLibrary.apply_state(sm, -1.0, -1.0, d, -1.0)

func get_color_regions() -> Dictionary:
	var cfg: Dictionary = SPECIES_CATALOG.get(species_name, {}) as Dictionary
	var p: Color = cfg.get("primary", Color(0.5, 0.5, 0.5)) as Color
	var a: Color = cfg.get("accent", Color(0.8, 0.8, 0.8)) as Color
	var e: Color = cfg.get("eye", Color(1.0, 0.9, 0.3)) as Color
	return {
		"primary": "#" + p.to_html(false).to_upper(),
		"secondary": "#" + a.to_html(false).to_upper(),
		"accent": "#" + e.to_html(false).to_upper(),
		"primary_color": p,
		"secondary_color": a,
		"accent_color": e,
	}

func get_spyglass_stats() -> Dictionary:
	var cfg: Dictionary = SPECIES_CATALOG.get(species_name, {}) as Dictionary
	var shared: Array = SHARED_DROPS_BY_CLASS.get(creature_class, []) as Array
	var drops: Array[String] = []
	for d in shared:
		drops.append(String(d))
	if not special_drop.is_empty():
		drops.append(special_drop)
	if is_shiny:
		drops.append("Runic Shard x3 (Shiny Bonus)")
		drops.append("Mystic Fruit Roll")
	return {
		"kind": "creature",
		"name": ("%s [%s]" % [species_name.replace("_", " "), shiny_variant]) if is_shiny else species_name.replace("_", " "),
		"species_name": species_name,
		"creature_class": creature_class,
		"tier": tier,
		"is_boss": tier == "Boss",
		"boss_phase": boss_phase,
		"is_shiny": is_shiny,
		"shiny_variant": shiny_variant,
		"color_regions": get_color_regions(),
		"archetype": archetype,
		"temperament": temperament,
		"level": wild_level,
		"hp": hp,
		"max_hp": max_hp,
		"shield_hp": shield_hp,
		"torpor": torpor,
		"max_torpor": max_torpor,
		"torpor_pct": clampf((torpor / maxf(1.0, max_torpor)) * 100.0, 0.0, 100.0),
		"tamed": tamed,
		"taming_method": get_taming_method(),
		"enrage_armor_ratio": enrage_armor_ratio,
		"stat_points": {
			"hp": maxi(1, int(round(max_hp / 28.0))),
			"atk": maxi(1, int(round(attack_damage * 0.75 + float(wild_level) * 0.2))),
			"def": maxi(1, int(round(float(wild_level) * 0.35 + (4.0 if float(cfg.get("shield", 0.0)) > 0.0 else 1.0)))),
			"spd": maxi(1, int(round(move_speed * 1.4))),
		},
		"weakness": String(ELEMENTAL_WEAKNESS_BY_CLASS.get(creature_class, "Impact")),
		"drops": drops,
		"traits": traits.duplicate(),
	}

func should_trigger_anti_cheese(target_pos: Vector3) -> bool:
	if tier != "Boss":
		return false
	if anti_cheese_cooldown > 0.0 or knocked_out_timer > 0.0 or stun_timer > 0.0:
		return false
	var my_pos: Vector3 = global_position if is_inside_tree() else position
	var dy := target_pos.y - my_pos.y
	var flat_dist := Vector2(target_pos.x - my_pos.x, target_pos.z - my_pos.z).length()
	return dy > 2.8 or flat_dist > 10.5

func trigger_anti_cheese_response(target_pos: Vector3) -> String:
	if tier != "Boss":
		return ""
	var my_pos: Vector3 = global_position if is_inside_tree() else position
	var dy := target_pos.y - my_pos.y
	var to_target := target_pos - my_pos
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var dir := flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
	anti_cheese_cooldown = 4.5 if boss_phase >= 2 else 6.0
	var action := "seismic_shockwave" if dy > 2.8 else "gap_closer_leap"
	if action == "gap_closer_leap":
		velocity.x = dir.x * maxf(move_speed * 2.15, 13.0)
		velocity.z = dir.z * maxf(move_speed * 2.15, 13.0)
		velocity.y = 5.5
	else:
		if is_instance_valid(target_player) and target_player.global_position.distance_to(target_pos) <= 4.5:
			target_player.receive_enemy_attack(attack_damage * (1.25 if boss_phase >= 2 else 1.05), self)
	if is_instance_valid(target_player):
		target_player.status_message.emit(
			"%s unleashes anti-cheese %s!" % [species_name.replace("_", " "), "SEISMIC SHOCKWAVE" if action == "seismic_shockwave" else "LEAPING CHARGE"]
		)
		if target_player.world:
			var fx_col := Color(0.98, 0.34, 0.14, 0.85) if species_name == "Alpha_Taros_Rex" else Color(0.22, 0.62, 0.96, 0.85)
			target_player.world.spawn_vfx_burst(target_pos + Vector3(0, 0.5, 0), fx_col, 2.8, true)
	return action

func _clamp_to_world_floor() -> void:
	if is_instance_valid(model_root) and _hover_offset > 0.01:
		var bob := sin(anim_phase * 0.85) * 0.22
		model_root.position.y = (_hover_offset + bob) * model_root.scale.y
	if not is_instance_valid(target_player) or target_player.world == null:
		return
	var floor_y := target_player.world.get_terrain_height(global_position.x, global_position.z)
	if creature_class == "Aquatic" or floor_y < -2.0:
		floor_y = maxf(floor_y, target_player.world.get_ocean_wave_height(global_position.x, global_position.z) - 0.25)
	if global_position.y < floor_y + 0.05:
		global_position.y = floor_y + 0.05
		if velocity.y < 0.0:
			velocity.y = 0.0

func tame_creature() -> void:
	is_tamed = true
	knocked_out_timer = 0.0
	torpor = 0.0
	provoked = false
	is_winding_up = false
	boss_slam_windup = 0.0
	stun_timer = 0.0
	hp = max_hp
	if is_in_group("enemies"):
		remove_from_group("enemies")
	add_to_group("tamed_mounts")
	_update_label()

func _is_gameplay_active() -> bool:
	if not is_instance_valid(target_player):
		return false
	if target_player.world and target_player.world.is_paused:
		return false
	if target_player.ui_blocking_input:
		return false
	var scene_root: Node = target_player.get_parent()
	if scene_root != null:
		var hud_node: Node = scene_root.get_node_or_null("HUD")
		if hud_node != null and hud_node.get("game_started") != null and not bool(hud_node.get("game_started")):
			return false
	return true

func _physics_process(delta: float) -> void:
	if not _is_gameplay_active():
		provoked = false
		is_winding_up = false
		boss_slam_windup = 0.0
		if boss_slam_ring:
			boss_slam_ring.visible = false
		velocity = Vector3.ZERO
		if is_instance_valid(label_3d) and label_3d.visible:
			label_3d.visible = false
		return
	if is_tamed and is_mounted:
		anim_phase += delta * 9.0
		_animate_creature(delta)
		return
	# --- Distance-based AI sleep (perf) & leash reset ---
	_sleep_check_timer -= delta
	if _sleep_check_timer <= 0.0:
		_sleep_check_timer = 0.5
		if is_instance_valid(target_player) and not is_duel_opponent and not is_tamed:
			var d2 := global_position.distance_squared_to(target_player.global_position)
			if provoked and d2 > 95.0 * 95.0:
				provoked = false
				global_position = spawn_origin
				velocity = Vector3.ZERO
			_is_dormant = (not provoked) and (d2 > AI_SLEEP_DISTANCE * AI_SLEEP_DISTANCE)
		else:
			_is_dormant = false
		visible = not _is_dormant
	if _is_dormant:
		return
	anim_phase += delta * 5.0
	if _taunt_cooldown > 0.0:
		_taunt_cooldown = maxf(0.0, _taunt_cooldown - delta)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	if _hit_recoil_timer > 0.0:
		_hit_recoil_timer = maxf(0.0, _hit_recoil_timer - delta)
	if attack_recovery_timer > 0.0:
		attack_recovery_timer = maxf(0.0, attack_recovery_timer - delta)
	if vulnerable_timer > 0.0:
		vulnerable_timer = maxf(0.0, vulnerable_timer - delta)
	if torpor > 0.0 and knocked_out_timer <= 0.0:
		torpor = maxf(0.0, torpor - 4.0 * delta)

	_update_visual_telegraph()
	_animate_creature(delta)

	if not is_on_floor():
		velocity.y -= 20.0 * delta

	if is_tamed:
		if is_instance_valid(target_player):
			var dist_t := global_position.distance_to(target_player.global_position)
			if dist_t > 6.0 and dist_t < 42.0:
				var dir := (target_player.global_position - global_position)
				dir.y = 0.0
				if dir.length() > 0.1:
					dir = dir.normalized()
					velocity.x = move_toward(velocity.x, dir.x * move_speed * 1.4, 14.0 * delta)
					velocity.z = move_toward(velocity.z, dir.z * move_speed * 1.4, 14.0 * delta)
					rotation.y = atan2(-dir.x, -dir.z)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		move_and_slide()
		_clamp_to_world_floor()
		return

	if burn_timer > 0.0:
		burn_timer -= delta
		hp -= 9.0 * delta
		if (tier == "Boss" or temperament == "Alpha") and hp > 0.0 and get_boss_phase_for_health_ratio(hp / maxf(1.0, max_hp)) >= 2:
			_enter_boss_phase_two()
		_update_label()
		if hp <= 0.0:
			_die_and_respawn()
			return

	if knocked_out_timer > 0.0:
		knocked_out_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		move_and_slide()
		_clamp_to_world_floor()
		_update_label()
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		is_winding_up = false
		boss_slam_windup = 0.0
		if boss_slam_ring: boss_slam_ring.visible = false
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		move_and_slide()
		_clamp_to_world_floor()
		_update_label()
		return

	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if mechanic_cooldown > 0.0:
		mechanic_cooldown = maxf(0.0, mechanic_cooldown - delta)
	if boss_slam_cooldown > 0.0:
		boss_slam_cooldown = maxf(0.0, boss_slam_cooldown - delta)
	if anti_cheese_cooldown > 0.0:
		anti_cheese_cooldown = maxf(0.0, anti_cheese_cooldown - delta)

	if is_instance_valid(target_player):
		var dist := global_position.distance_to(target_player.global_position)
		var aggro_range := 30.0
		if target_player.creative_mode and not is_duel_opponent:
			aggro_range = 0.0
		elif target_player.racial and target_player.racial.buff_remaining > 0.0 and target_player.racial.active_race == "SPIRIT_KIN":
			aggro_range = 4.5

		if temperament == "Passive" and not is_duel_opponent:
			if provoked and dist < 24.0:
				var away := (global_position - target_player.global_position)
				away.y = 0.0
				if away.length() > 0.1:
					away = away.normalized()
					velocity.x = move_toward(velocity.x, away.x * move_speed * 1.2, 14.0 * delta)
					velocity.z = move_toward(velocity.z, away.z * move_speed * 1.2, 14.0 * delta)
					rotation.y = atan2(-away.x, -away.z)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			move_and_slide()
			_clamp_to_world_floor()
			return

		if temperament == "Neutral" and not provoked and not is_duel_opponent:
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			move_and_slide()
			_clamp_to_world_floor()
			return

		if (tier == "Boss" or temperament == "Alpha") and boss_slam_windup > 0.0:
			boss_slam_windup -= delta
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if boss_slam_windup <= 0.0:
				if boss_slam_ring: boss_slam_ring.visible = false
				if dist <= 7.0:
					target_player.receive_enemy_attack(attack_damage * (1.65 if boss_phase >= 2 else 1.45), self)
				if target_player.world:
					target_player.world.spawn_vfx_burst(global_position + Vector3(0, 0.6, 0), Color(1.0, 0.25, 0.12, 0.78), 2.4, true)
				attack_recovery_duration = 0.48
				attack_recovery_timer = attack_recovery_duration
				boss_slam_cooldown = 5.8 if boss_phase >= 2 else 7.5
			move_and_slide()
			_clamp_to_world_floor()
			_update_label()
			return

		if posture_broken_timer > 0.0:
			posture_broken_timer = maxf(0.0, posture_broken_timer - delta)
		if _posture_decay_delay > 0.0:
			_posture_decay_delay = maxf(0.0, _posture_decay_delay - delta)
		elif posture > 0.0 and posture_broken_timer <= 0.0:
			posture = maxf(0.0, posture - 12.0 * delta)

		if is_winding_up:
			windup_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if windup_timer <= 0.0:
				is_winding_up = false
				attack_cooldown = 1.35
				CombatSquadDirector.get_director().release_attack_token(self)
				if dist <= 3.3:
					target_player.receive_enemy_attack(attack_damage, self)
				attack_recovery_duration = 0.34
				attack_recovery_timer = attack_recovery_duration
			move_and_slide()
			_clamp_to_world_floor()
			_update_label()
			return

		if not is_tamed and not is_duel_opponent:
			var hub_xz := Vector2(global_position.x, global_position.z)
			if hub_xz.length() < HUB_DISENGAGE_RADIUS:
				provoked = false
				is_winding_up = false
				CombatSquadDirector.get_director().release_attack_token(self)
				boss_slam_windup = 0.0
				if boss_slam_ring:
					boss_slam_ring.visible = false
				var away_hub: Vector2 = hub_xz.normalized() if hub_xz.length() > 0.05 else Vector2(1.0, 0.0)
				velocity.x = move_toward(velocity.x, away_hub.x * move_speed * 1.15, 16.0 * delta)
				velocity.z = move_toward(velocity.z, away_hub.y * move_speed * 1.15, 16.0 * delta)
				rotation.y = lerp_angle(rotation.y, atan2(-away_hub.x, -away_hub.y), delta * 8.0)
				move_and_slide()
				_clamp_to_world_floor()
				return

		if dist < aggro_range:
			if not provoked and (tier == "Boss" or temperament == "Alpha" or temperament == "Aggressive"):
				provoked = true
				_play_taunt()
			var to_p := (target_player.global_position - global_position)
			to_p.y = 0.0
			if to_p.length() > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), delta * 8.0)
			if tier == "Boss" and should_trigger_anti_cheese(target_player.global_position):
				trigger_anti_cheese_response(target_player.global_position)
			if mechanic_cooldown <= 0.0 and dist <= 16.0:
				_trigger_signature_mechanic(dist)
			if (tier == "Boss" or temperament == "Alpha") and dist <= 6.4 and boss_slam_cooldown <= 0.0:
				boss_slam_windup = 0.75 if boss_phase >= 2 else 1.1
				if boss_slam_ring: boss_slam_ring.visible = true
				_spawn_attack_danger_ring(6.8, boss_slam_windup, Color(1.0, 0.18, 0.14, 0.78))
				_update_label()
			elif dist > 2.6:
				var dir: Vector3 = get_nav_steer_direction(target_player.global_position)
				velocity.x = move_toward(velocity.x, dir.x * move_speed, 16.0 * delta)
				velocity.z = move_toward(velocity.z, dir.z * move_speed, 16.0 * delta)
			elif attack_cooldown <= 0.0:
				var is_boss_tier: bool = tier == "Boss" or temperament == "Alpha"
				var tactics := get_archetype_tactics()
				if CombatSquadDirector.get_director().request_attack_token(self, is_boss_tier):
					is_winding_up = true
					windup_timer = float(tactics.get("windup_sec", 0.55))
					_spawn_attack_danger_ring(3.2, windup_timer, Color(1.0, 0.24, 0.18, 0.72))
					_update_label()
				else:
					var flank_pos: Vector3 = CombatSquadDirector.get_director().get_flank_target_position(
						self,
						target_player.global_position,
						float(tactics.get("orbit_radius", 4.8)),
						float(Time.get_ticks_msec()) * 0.001
					)
					var to_flank := flank_pos - global_position
					to_flank.y = 0.0
					if to_flank.length() > 0.35:
						var fdir := to_flank.normalized()
						var fmult: float = float(tactics.get("flank_speed_mult", 0.85))
						velocity.x = move_toward(velocity.x, fdir.x * move_speed * fmult, 12.0 * delta)
						velocity.z = move_toward(velocity.z, fdir.z * move_speed * fmult, 12.0 * delta)
		else:
			CombatSquadDirector.get_director().release_attack_token(self)
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	move_and_slide()
	_clamp_to_world_floor()

func _spawn_attack_danger_ring(radius: float, duration: float, col: Color = Color(1.0, 0.24, 0.18, 0.72)) -> Node3D:
	var ring_parent: Node = get_parent()
	if ring_parent == null and is_instance_valid(target_player) and target_player.world != null:
		ring_parent = target_player.world
	if ring_parent == null or not is_instance_valid(ring_parent):
		return null
	return CombatJuiceVFX.spawn_danger_ring(ring_parent, global_position, radius, duration, col)

func _animate_creature(delta: float) -> void:
	var movement := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.01), 0.0, 1.0)
	var cadence := 1.22 if boss_phase >= 2 else 1.0
	var gait := sin(anim_phase * cadence * (1.15 + movement * 0.65))
	var attack_t := -1.0
	var attack_weight := 0.0
	if is_winding_up or boss_slam_windup > 0.0:
		var windup_total := 0.55
		if boss_slam_windup > 0.0:
			windup_total = 1.1 if boss_phase < 2 else 0.75
		var remaining := boss_slam_windup if boss_slam_windup > 0.0 else windup_timer
		attack_t = clampf(1.0 - remaining / windup_total, 0.0, 1.0)
		attack_weight = 1.0
	elif attack_recovery_timer > 0.0:
		attack_t = 1.0 - attack_recovery_timer / maxf(attack_recovery_duration, 0.001)
		attack_weight = 1.0 - attack_t

	var is_dead_state := hp <= 0.0
	var rig_look_yaw := 0.0
	var rig_look_pitch := 0.0
	if not is_dead_state and knocked_out_timer <= 0.0 and stun_timer <= 0.0 and is_instance_valid(target_player) and provoked:
		var to_t := target_player.global_position - global_position
		var flat_len := Vector2(to_t.x, to_t.z).length()
		if flat_len > 0.25 and flat_len < 30.0:
			var target_y_angle := atan2(-to_t.x, -to_t.z)
			rig_look_yaw = wrapf(target_y_angle - rotation.y, -PI, PI)
			rig_look_pitch = clampf(atan2(to_t.y, flat_len), -0.38, 0.38)

	if is_instance_valid(creature_rig):
		creature_rig.update_animation(delta, {
			"velocity": velocity,
			"is_dead": is_dead_state,
			"knocked_out_timer": knocked_out_timer,
			"stun_timer": stun_timer,
			"hit_flash_timer": hit_flash_timer,
			"is_winding_up": is_winding_up,
			"boss_slam_windup": boss_slam_windup,
			"look_yaw": rig_look_yaw,
			"look_pitch": rig_look_pitch,
		})

	if model_root:
		var lean := 0.08 if boss_phase >= 2 else 0.0
		var target_scale := _model_base_scale
		if is_winding_up or boss_slam_windup > 0.0:
			var clamped_t := clampf(attack_t, 0.0, 1.0)
			if clamped_t < 0.75:
				var coil := sin((clamped_t / 0.75) * PI * 0.5)
				lean -= 0.28 * coil
				target_scale = Vector3(_model_base_scale.x * (1.0 + 0.07 * coil), _model_base_scale.y * (1.0 - 0.10 * coil), _model_base_scale.z * (1.0 + 0.07 * coil))
			else:
				var snap := (clamped_t - 0.75) / 0.25
				lean += 0.34 * snap
				target_scale = Vector3(_model_base_scale.x * (1.0 - 0.05 * snap), _model_base_scale.y * (1.0 + 0.07 * snap), _model_base_scale.z * (1.0 + 0.09 * snap))
		elif attack_weight > 0.0:
			lean += 0.22 * sin(clampf(attack_t, 0.0, 1.0) * PI)
		var recoil_pitch := 0.0
		var recoil_roll := 0.0
		if _hit_recoil_timer > 0.0:
			var r_frac := clampf(_hit_recoil_timer / 0.18, 0.0, 1.0)
			recoil_pitch = -0.32 * r_frac
			recoil_roll = 0.18 * r_frac * _hit_recoil_roll_sign
		elif hit_flash_timer > 0.0:
			recoil_pitch = -0.16 * (hit_flash_timer / 0.16)
		model_root.rotation.x = lerpf(model_root.rotation.x, lean + recoil_pitch, clampf(delta * 16.0, 0.0, 1.0))
		model_root.rotation.z = lerpf(model_root.rotation.z, sin(anim_phase * 0.55) * 0.025 * movement + recoil_roll, clampf(delta * 14.0, 0.0, 1.0))
		model_root.scale = model_root.scale.lerp(target_scale, clampf(delta * 14.0, 0.0, 1.0))

	if _shiny_sparkle_aura != null and is_instance_valid(_shiny_sparkle_aura):
		CombatJuiceVFX.update_shiny_sparkle_aura(_shiny_sparkle_aura, delta)

	if _anim_player != null:
		var target_anim := CreatureAssetLibrary.resolve_clip(_anim_player, "idle")
		if attack_weight > 0.0:
			target_anim = CreatureAssetLibrary.resolve_clip(_anim_player, "attack")
		elif movement > 0.12:
			target_anim = CreatureAssetLibrary.resolve_clip(_anim_player, "walk")
		if not target_anim.is_empty() and _anim_player.has_animation(target_anim) and _current_anim != target_anim:
			_anim_player.play(target_anim, 0.14)
			_current_anim = target_anim
		if tail_mesh and species_name == "Sunscale_Scorpion":
			var target_tail_x := 82.0 if attack_weight > 0.0 else 48.0
			tail_mesh.rotation_degrees.x = lerpf(tail_mesh.rotation_degrees.x, target_tail_x, delta * 12.0)
		if boss_phase >= 2:
			var p2_pulse := 1.0 + 0.12 * sin(anim_phase * 3.2)
			for flare in phase_two_meshes:
				if is_instance_valid(flare) and flare.visible:
					flare.scale = Vector3(1.18 * p2_pulse, 1.28 * p2_pulse, 1.18 * p2_pulse)
		if head_joint and not is_instance_valid(creature_rig):
			var idle_head := sin(anim_phase * 0.75) * 0.05
			var attack_head := 0.0
			if attack_weight > 0.0:
				attack_head = -0.32 * sin(clampf(attack_t, 0.0, 1.0) * PI)
			var target_hx := clampf(idle_head + attack_head + rig_look_pitch * 0.5, -0.50, 0.50)
			var target_hy := clampf(sin(anim_phase * 0.45) * 0.08 + clampf(rig_look_yaw, -0.55, 0.55) * 0.5, -0.60, 0.60)
			head_joint.rotation.x = lerpf(head_joint.rotation.x, target_hx, delta * 10.0)
			head_joint.rotation.y = lerpf(head_joint.rotation.y, target_hy, delta * 7.0)
			head_joint.rotation.z = lerpf(head_joint.rotation.z, 0.0, delta * 10.0)
		return

	if is_instance_valid(body_mesh):
		var breath := sin(anim_phase * cadence * 1.7) * 0.025 * (1.0 - movement * 0.35)
		var strike_lift := 0.0
		if attack_weight > 0.0:
			strike_lift = sin(clampf(attack_t, 0.0, 1.0) * PI) * 0.10
		body_mesh.position.y = lerpf(body_mesh.position.y, body_base_position.y + breath + strike_lift, delta * 10.0)

	if head_joint and not is_instance_valid(creature_rig):
		var idle_head := sin(anim_phase * 0.75) * 0.05
		var attack_head := 0.0
		if attack_weight > 0.0:
			attack_head = -0.32 * sin(clampf(attack_t, 0.0, 1.0) * PI)
		var target_hx := clampf(idle_head + attack_head + rig_look_pitch * 0.5, -0.50, 0.50)
		var target_hy := clampf(sin(anim_phase * 0.45) * 0.08 + clampf(rig_look_yaw, -0.55, 0.55) * 0.5, -0.60, 0.60)
		head_joint.rotation.x = lerpf(head_joint.rotation.x, target_hx, delta * 10.0)
		head_joint.rotation.y = lerpf(head_joint.rotation.y, target_hy, delta * 7.0)
		head_joint.rotation.z = lerpf(head_joint.rotation.z, 0.0, delta * 10.0)

	for i in range(leg_pivots.size()):
		var pivot := leg_pivots[i]
		if not is_instance_valid(pivot):
			continue
		var phase_sign := -1.0 if i % 2 == 0 else 1.0
		var gait_angle := gait * phase_sign * 0.46 * movement
		var stance_angle := 0.0
		if archetype == "arachnid":
			gait_angle *= 0.72
			stance_angle = phase_sign * 0.10
		elif archetype == "titan":
			gait_angle *= 0.52
		if attack_weight > 0.0:
			var strike := sin(clampf(attack_t, 0.0, 1.0) * PI)
			gait_angle = -phase_sign * 0.16 * strike
			stance_angle = phase_sign * 0.10
		pivot.rotation.x = lerpf(pivot.rotation.x, gait_angle + stance_angle, delta * 12.0)
		pivot.rotation.z = lerpf(pivot.rotation.z, phase_sign * 0.06 * movement, delta * 10.0)
		if pivot.has_meta("knee_pivot"):
			var kp := pivot.get_meta("knee_pivot") as Node3D
			if is_instance_valid(kp):
				var swing_lift: float = maxf(0.0, gait * phase_sign) * movement
				var target_knee_rx: float = -swing_lift * 0.52 - (0.28 * attack_weight if i < 2 else 0.0)
				kp.rotation.x = lerpf(kp.rotation.x, target_knee_rx, delta * 12.0)
				if pivot.has_meta("ankle_pivot"):
					var ap_node := pivot.get_meta("ankle_pivot") as Node3D
					if is_instance_valid(ap_node):
						ap_node.rotation.x = lerpf(ap_node.rotation.x, -(pivot.rotation.x + kp.rotation.x), delta * 14.0)
						ap_node.rotation.z = lerpf(ap_node.rotation.z, -pivot.rotation.z, delta * 14.0)

	for ai in range(arm_pivots.size()):
		var ap := arm_pivots[ai]
		if not is_instance_valid(ap):
			continue
		var a_sign := -1.0 if ai % 2 == 0 else 1.0
		var arm_swing := gait * -a_sign * 0.38 * movement
		if attack_weight > 0.0:
			arm_swing = -0.78 * sin(clampf(attack_t, 0.0, 1.0) * PI)
		ap.rotation.x = lerpf(ap.rotation.x, arm_swing, delta * 12.0)
		ap.rotation.z = lerpf(ap.rotation.z, a_sign * 0.08, delta * 9.0)
		if ap.has_meta("knee_pivot"):
			var elbow := ap.get_meta("knee_pivot") as Node3D
			if is_instance_valid(elbow):
				var target_elbow_rx: float = -0.22 - 0.34 * attack_weight - maxf(0.0, -gait * a_sign) * 0.24 * movement
				elbow.rotation.x = lerpf(elbow.rotation.x, target_elbow_rx, delta * 12.0)

	for ti in range(tail_segments.size()):
		var seg := tail_segments[ti]
		if species_name == "Abyssal_Kraken":
			seg.rotation.x = sin(anim_phase * 1.4 + float(ti) * 0.78) * 0.24
			seg.rotation.z = cos(anim_phase * 1.1 + float(ti) * 0.78) * 0.16
		else:
			seg.position.x = sin(anim_phase * (1.8 + movement * 1.2) - float(ti) * 0.85) * 0.26

	if tail_mesh:
		if species_name == "Sunscale_Scorpion":
			var target_tail_x := 82.0 if attack_weight > 0.0 else 48.0
			tail_mesh.rotation_degrees.x = lerpf(tail_mesh.rotation_degrees.x, target_tail_x, delta * 12.0)
			tail_mesh.rotation.y = sin(anim_phase) * (0.06 if attack_weight > 0.0 else 0.14)
		else:
			tail_mesh.rotation.y = sin(anim_phase) * 0.25 + (0.20 if attack_weight > 0.0 else 0.0)
	if left_wing and right_wing:
		var wing_spd := 2.4 if species_name == "Cinder_Moth" else 1.4
		var flap := sin(anim_phase * wing_spd * cadence) * 28.0 * (0.55 + movement * 0.45)
		left_wing.rotation_degrees.z = 18.0 + flap
		right_wing.rotation_degrees.z = -18.0 - flap
	if boss_phase >= 2:
		var p2_pulse := 1.0 + 0.12 * sin(anim_phase * 3.2)
		for flare in phase_two_meshes:
			if is_instance_valid(flare) and flare.visible:
				flare.scale = Vector3(1.18 * p2_pulse, 1.28 * p2_pulse, 1.18 * p2_pulse)

func _play_taunt() -> void:
	if _taunt_cooldown > 0.0:
		return
	if not is_instance_valid(target_player) or target_player.dialogue_system == null or not is_inside_tree():
		return
	_taunt_cooldown = 14.0
	target_player.dialogue_system.play_villain_taunt(species_name, global_position)

func _update_visual_telegraph() -> void:
	if _eye_mat:
		_eye_mat.emission_energy_multiplier = (3.6 + 0.5 * sin(anim_phase * 3.4)) if boss_phase >= 2 else 2.0
	if _core_mat:
		_core_mat.emission_energy_multiplier = (3.2 + 0.45 * sin(anim_phase * 2.8)) if boss_phase >= 2 else 2.0

	var next_key := ""
	var overlay_mat: ShaderMaterial = null
	var rig_col := Color.BLACK
	var rig_energy := 0.0
	if hit_flash_timer > 0.0:
		next_key = "hit"
		rig_col = Color(1.0, 0.35, 0.25, 0.92)
		rig_energy = 1.65
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 2.2, rig_energy, 0.0)
	elif is_winding_up or boss_slam_windup > 0.0:
		next_key = "windup"
		rig_col = Color(1.0, 0.78, 0.15, 0.90)
		rig_energy = 1.55
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 2.4, rig_energy, 8.0)
	elif knocked_out_timer > 0.0:
		next_key = "ko"
		rig_col = Color(0.65, 0.38, 0.95, 0.78)
		rig_energy = 0.90
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 3.4, rig_energy, 0.0)
	elif stun_timer > 0.0 or vulnerable_timer > 0.0:
		next_key = "stun"
		rig_col = Color(0.32, 0.85, 1.0, 0.85)
		rig_energy = 1.15
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 3.0, rig_energy, 4.5)
	elif boss_phase >= 2:
		next_key = "phase2"
		rig_col = Color(0.88, 0.26, 0.18, 0.84)
		rig_energy = 1.05
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 3.2, rig_energy, 3.5)
	elif temperament == "Alpha":
		next_key = "alpha"
		rig_col = Color(0.95, 0.18, 0.12, 0.75)
		rig_energy = 0.85
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 3.4, rig_energy, 0.0)
	elif shield_hp > 0.0:
		next_key = "shield"
		rig_col = Color(0.48, 0.68, 0.98, 0.80)
		rig_energy = 0.88
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 3.5, rig_energy, 0.0)
	elif is_shiny and SHINY_VARIANTS.has(shiny_variant):
		next_key = "shiny_" + shiny_variant
		var s_col: Color = SHINY_VARIANTS[shiny_variant] as Color
		rig_col = Color(s_col.r, s_col.g, s_col.b, 0.78)
		rig_energy = 1.45
		overlay_mat = _get_telegraph_overlay(next_key, rig_col, 2.8, rig_energy, 2.2)

	if _active_telegraph_key != next_key:
		_active_telegraph_key = next_key
		for mi in _all_mesh_instances:
			if is_instance_valid(mi):
				mi.material_overlay = overlay_mat
		if is_instance_valid(creature_rig):
			creature_rig.set_telegraph_emission(not next_key.is_empty(), Color(rig_col.r, rig_col.g, rig_col.b), rig_energy)

func apply_posture_damage(posture_amount: float) -> bool:
	if posture_amount <= 0.0 or posture_broken_timer > 0.0:
		return false
	_posture_decay_delay = 3.5
	posture = minf(max_posture, posture + posture_amount)
	if posture >= max_posture:
		posture = 0.0
		posture_broken_timer = 2.4
		stun_timer = maxf(stun_timer, 2.4)
		vulnerable_timer = maxf(vulnerable_timer, 3.0)
		is_winding_up = false
		boss_slam_windup = 0.0
		if boss_slam_ring:
			boss_slam_ring.visible = false
		CombatSquadDirector.get_director().release_attack_token(self)
		var pos_w: Vector3 = global_position if is_inside_tree() else position
		TarosEventBus.get_bus().enemy_posture_broken.emit(self, species_name, pos_w)
		if target_player:
			target_player.status_message.emit("POSTURE BROKEN on %s! Riposte Window (+50%% DMG)!" % species_name.replace("_", " "))
			if target_player.world:
				target_player.world.spawn_vfx_burst(pos_w + Vector3(0.0, 1.3, 0.0), Color(1.0, 0.84, 0.28, 0.92), 1.65, true)
		return true
	return false

func take_damage(amount: float, knockback: Vector3, status_effect: String = "", guard_break_power: float = 1.0, torpor_mult: float = 1.0) -> void:
	if not provoked:
		_play_taunt()
	provoked = true
	hit_flash_timer = 0.16
	_hit_recoil_timer = 0.18
	_hit_recoil_roll_sign = 1.0 if (randi() % 2 == 0) else -1.0
	if is_inside_tree() and get_parent() != null:
		var spark_col := Color(0.40, 0.92, 1.0, 0.95) if shield_hp > 0.0 else Color(1.0, 0.74, 0.26, 0.95)
		CombatJuiceVFX.spawn_impact_burst(get_parent(), global_position + Vector3(0.0, 1.15, 0.0), spark_col, 7)
	var final_dmg := amount
	var is_riposte_window := posture_broken_timer > 0.0

	torpor = minf(max_torpor, torpor + amount * 0.42 * guard_break_power * torpor_mult)
	if torpor >= max_torpor and knocked_out_timer <= 0.0:
		knocked_out_timer = 6.0
		is_winding_up = false
		boss_slam_windup = 0.0
		if boss_slam_ring: boss_slam_ring.visible = false
		if target_player:
			target_player.status_message.emit("TORPOR KNOCKOUT! %s (Lvl %d) is Unconscious (+65%% DMG)!" % [species_name.replace("_", " "), wild_level])
			if target_player.story_system:
				target_player.story_system.unlock_achievement("tranquilizer")
				target_player.story_system.complete_side_mission("sm_oni_mask", progression)
				target_player.story_system.advance_side_quest("sq_torpor3", 1, progression)
				target_player.story_system.notify("torpor", 1, progression)

	if shield_hp > 0.0:
		var shield_dmg := amount * guard_break_power
		shield_hp = maxf(0.0, shield_hp - shield_dmg)
		final_dmg *= 0.35
		if shield_hp <= 0.0:
			stun_timer = 1.8
			vulnerable_timer = 4.0
			is_winding_up = false
			if target_player and target_player.world:
				target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.2, 0), Color(0.4, 0.9, 1.0, 0.85), 1.4, true)
			if target_player:
				target_player.status_message.emit("GUARD BROKEN on %s! (+50%% Vulnerable)" % species_name.replace("_", " "))
				if target_player.story_system:
					target_player.story_system.unlock_achievement("shield_break")
	elif knocked_out_timer > 0.0:
		final_dmg *= 1.65
	elif vulnerable_timer > 0.0:
		final_dmg *= 1.50
	elif enrage_armor_ratio > 0.0:
		final_dmg *= clampf(1.0 - enrage_armor_ratio, 0.25, 1.0)

	if not is_riposte_window and shield_hp <= 0.0:
		apply_posture_damage(amount * 0.55 * guard_break_power)
	elif is_riposte_window:
		var rip_pos: Vector3 = global_position if is_inside_tree() else position
		TarosEventBus.get_bus().enemy_riposte_landed.emit(self, final_dmg, rip_pos)

	hp -= final_dmg
	if (tier == "Boss" or temperament == "Alpha") and hp > 0.0 and get_boss_phase_for_health_ratio(hp / maxf(1.0, max_hp)) >= 2:
		_enter_boss_phase_two()
	velocity += knockback + Vector3(0, 2.8, 0)
	if status_effect == "BURNING":
		burn_timer = 4.0
	_update_label()
	if hp <= 0.0:
		_die_and_respawn()

func apply_parry_break(reflect_damage: float, stun_sec: float, knockback: Vector3) -> void:
	if shield_hp > 0.0 and target_player and target_player.story_system:
		target_player.story_system.unlock_achievement("shield_break")
	shield_hp = 0.0
	stun_timer = stun_sec
	vulnerable_timer = 4.5
	is_winding_up = false
	CombatSquadDirector.get_director().release_attack_token(self)
	var parry_pos: Vector3 = global_position if is_inside_tree() else position
	TarosEventBus.get_bus().player_perfect_parry.emit(self, parry_pos)
	apply_posture_damage(max_posture * 0.65)
	take_damage(reflect_damage, knockback, "", 2.0)

func _grant_species_drops() -> String:
	if target_player == null or target_player.combat == null:
		return ""
	var shared_pool: Array = SHARED_DROPS_BY_CLASS.get(creature_class, ["Monster Hide"])
	var shared_item := String(shared_pool[randi() % shared_pool.size()])
	target_player.combat.add_material(shared_item, 1)
	var got_special := randf() <= 0.55 or tier == "Boss" or is_duel_opponent
	if got_special:
		target_player.combat.add_material(special_drop, 1)
		if target_player.story_system:
			target_player.story_system.unlock_achievement("trophy_carrier")
			target_player.story_system.complete_side_mission("sm_sea_serpent", progression) # sq_11 Trophy Hunter: carry any special drop
			target_player.story_system.notify("special_drop", 1, progression)
		return "Loot: %s + [SPECIAL] %s" % [shared_item, special_drop]
	return "Loot: %s" % shared_item

func _die_and_respawn() -> void:
	CombatSquadDirector.get_director().release_attack_token(self)
	var loot_str := _grant_species_drops()
	if progression:
		var reward := progression.grant_monster_kill_reward(tier)
		reward["loot"] = loot_str
		defeated.emit(tier, reward)
	if target_player and not loot_str.is_empty():
		target_player.status_message.emit("%s defeated! %s" % [species_name.replace("_", " "), loot_str])
	if is_duel_opponent:
		duel_defeated.emit(species_name)
		queue_free()
		return
	hp = max_hp
	shield_hp = max_shield
	torpor = 0.0
	posture = 0.0
	posture_broken_timer = 0.0
	knocked_out_timer = 0.0
	provoked = false
	move_speed = base_move_speed
	attack_damage = base_attack_damage
	boss_phase = 1
	_apply_phase_two_visuals(false)
	burn_timer = 0.0
	stun_timer = 0.0
	vulnerable_timer = 0.0
	is_winding_up = false
	boss_slam_windup = 0.0
	if boss_slam_ring: boss_slam_ring.visible = false
	velocity = Vector3.ZERO
	var rp := spawn_origin + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
	if is_instance_valid(target_player) and target_player.world:
		var floor_y := target_player.world.get_terrain_height(rp.x, rp.z)
		if creature_class == "Aquatic" or floor_y < -2.0:
			floor_y = maxf(floor_y, target_player.world.get_ocean_wave_height(rp.x, rp.z))
		rp.y = floor_y + 1.5
	else:
		rp.y = spawn_origin.y + 1.5
	global_position = rp
	_update_label()

func _update_label() -> void:
	if label_3d == null:
		return
	if is_tamed:
		var m_tag := " [RIDING]" if is_mounted else " | [E] Ride Mount"
		label_3d.text = "[TAMED] %s Lvl %d%s" % [species_name.replace("_", " "), wild_level, m_tag]
		return
	var tags := ""
	if is_duel_opponent:
		tags += " [DUEL]"
	if knocked_out_timer > 0.0:
		tags += " [UNCONSCIOUS +65% DMG]" + (" | [E] Tame" if tier != "Boss" else "")
	elif boss_slam_windup > 0.0:
		tags += " [!! DODGE AOE SLAM !!]"
	elif is_winding_up:
		tags += " [!] PARRY [F] / DODGE [Q]"
	elif stun_timer > 0.0:
		tags += " [STUNNED +50% DMG]"
	elif vulnerable_timer > 0.0:
		tags += " [VULNERABLE]"
	if burn_timer > 0.0:
		tags += " [BURNING]"
	if (tier == "Boss" or temperament == "Alpha") and boss_phase >= 2:
		tags += " [PHASE II — ENRAGED]"
	var sh_str := (" | Shield: %.0f" % shield_hp) if shield_hp > 0.0 else ""
	var torp_pct := int((torpor / maxf(1.0, max_torpor)) * 100.0)
	label_3d.text = "[%s] %s Lvl %d (%s)\nHP %.0f/%.0f%s | Torpor %d%%%s" % [
		creature_class, species_name.replace("_", " "), wild_level, temperament, maxf(0.0, hp), max_hp, sh_str, torp_pct, tags
	]
