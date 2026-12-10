class_name EnemyEntity
extends CharacterBody3D

## ARK-Style 30-Species Biome Creature & Dynamic Combat Enemy AI:
## - 30 distinct species across 8 Classifications (Beast, Dragon, Insect, Aquatic, Spirit, Construct, Oni / Yokai, Reptile)
## - Includes Sea_Serpent, Oni_Hanpon, Oni_Tennen_Suit, and 27 other biome-native creatures
## - Each species has its own Signature Combat Mechanic, Shared Classification Drops, and Unique Special Drop
## - Wild Levels (1..150), ARK Temperaments (Passive/Neutral/Aggressive/Alpha), Torpor Knockout, and Duel Support

signal defeated(tier: String, reward: Dictionary)
signal duel_defeated(species_name: String)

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
		"primary": Color(0.06, 0.30, 0.46), "accent": Color(0.92, 0.42, 0.58), "eye": Color(0.32, 1.0, 0.92)
	},
	"Abyssal_Kraken": {
		"class": "Aquatic", "tier": "Boss", "biome": "Azure Coast & Sea", "temperament": "Alpha", "archetype": "titan",
		"mechanic": "TIDE_PULL", "special_drop": "Kraken Ink-Heart",
		"base_hp": 540.0, "shield": 200.0, "dmg": 30.0, "speed": 5.4, "scale": 1.88,
		"primary": Color(0.14, 0.10, 0.30), "accent": Color(0.28, 0.84, 0.96), "eye": Color(0.98, 0.28, 0.56)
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
var anim_phase: float = 0.0
var attack_recovery_timer: float = 0.0
var attack_recovery_duration: float = 0.34

var boss_slam_cooldown: float = 6.5
var boss_slam_windup: float = 0.0
var boss_slam_ring: MeshInstance3D
var boss_phase: int = 1

var label_3d: Label3D
var model_root: Node3D
var body_mesh: MeshInstance3D
var head_joint: Node3D
var body_base_position: Vector3 = Vector3.ZERO
var leg_pivots: Array[Node3D] = []
var left_wing: MeshInstance3D
var right_wing: MeshInstance3D
var tail_mesh: MeshInstance3D
var base_color: Color = Color.WHITE

static var _surface_albedo_cache: Dictionary = {}
static var _surface_normal_cache: Dictionary = {}

func setup(enemy_tier: String, pos: Vector3, player: PlayerController, prog: ProgressionSystem) -> void:
	var sp: String = String(TIER_DEFAULT_SPECIES.get(enemy_tier, "Thorn_Raptor"))
	var lvl := randi_range(5, 25) if enemy_tier in ["Weak", "Small"] else (randi_range(30, 75) if enemy_tier == "Medium" else randi_range(85, 145))
	setup_species(sp, lvl, pos, player, prog)

func setup_species(sp_name: String, lvl: int, pos: Vector3, player: PlayerController, prog: ProgressionSystem) -> void:
	species_name = sp_name if SPECIES_CATALOG.has(sp_name) else "Thorn_Raptor"
	wild_level = clampi(lvl, 1, 150)
	spawn_origin = pos
	global_position = pos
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
	base_color = cfg["primary"]
	boss_phase = 1
	var accent_color: Color = cfg["accent"]
	var eye_color: Color = cfg["eye"]
	var sc := float(cfg["scale"]) * randf_range(0.94, 1.07)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55 * sc
	cap.height = 1.65 * sc
	col.shape = cap
	col.position.y = 0.9 * sc
	add_child(col)

	model_root = Node3D.new()
	model_root.scale = Vector3.ONE * sc
	add_child(model_root)
	_build_ark_creature_mesh(base_color, accent_color, eye_color)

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
	label_3d.position.y = 2.55 * sc
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label_3d)
	_update_label()
	if is_instance_valid(target_player) and not is_duel_opponent:
		_is_dormant = global_position.distance_squared_to(target_player.global_position) > AI_SLEEP_DISTANCE * AI_SLEEP_DISTANCE
		visible = not _is_dormant

func _make_mat(col: Color, rough: float = 0.58, metal: float = 0.15, emit: bool = false, textured: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if textured:
		var texture_key := col.to_html(false)
		if not _surface_albedo_cache.has(texture_key):
			var seed_value := texture_key.hash()
			_surface_albedo_cache[texture_key] = GameCatalog.build_noise_texture(seed_value, 0.075, 3, false, 128)
			_surface_normal_cache[texture_key] = GameCatalog.build_noise_texture(seed_value + 991, 0.09, 3, true, 128)
		m.albedo_texture = _surface_albedo_cache[texture_key]
		m.normal_enabled = true
		m.normal_texture = _surface_normal_cache[texture_key]
		m.normal_scale = 0.32
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.8
	return m

func _build_ark_creature_mesh(primary: Color, accent: Color, eye_col: Color) -> void:
	var body_mat := _make_mat(primary, 0.56, 0.72 if archetype in ["golem", "titan"] else 0.22)
	var accent_mat := _make_mat(accent, 0.38, 0.35)
	var eye_mat := _make_mat(eye_col, 0.2, 0.0, true, false)

	body_mesh = MeshInstance3D.new()
	var torso := BoxMesh.new()
	match archetype:
		"serpent":
			torso.size = Vector3(0.58, 0.52, 2.35)
		"arachnid":
			torso.size = Vector3(1.15, 0.46, 1.35)
		"titan":
			torso.size = Vector3(1.38, 1.25, 1.45)
		"oni":
			torso.size = Vector3(0.92, 1.22, 0.66)
		"quadruped", "alpha_rex":
			torso.size = Vector3(0.95, 0.72, 1.55)
		_:
			torso.size = Vector3(0.75, 0.85, 1.15)
	body_mesh.mesh = torso
	body_mesh.position = Vector3(0, 1.22 if archetype in ["titan", "oni"] else (0.55 if archetype in ["serpent", "arachnid"] else 0.95), 0)
	body_base_position = body_mesh.position
	body_mesh.material_override = body_mat
	model_root.add_child(body_mesh)

	head_joint = Node3D.new()
	var head := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.62, 0.52, 0.88) if archetype in ["alpha_rex", "titan"] else Vector3(0.46, 0.42, 0.58)
	head.mesh = hbox
	head_joint.position = Vector3(0, body_mesh.position.y + (0.72 if archetype == "oni" else 0.32), -0.18 if archetype == "oni" else (-1.35 if archetype == "serpent" else -1.08))
	head.position = Vector3.ZERO
	head.material_override = body_mat
	head_joint.add_child(head)
	model_root.add_child(head_joint)

	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.068
		es.height = 0.136
		eye.mesh = es
		eye.position = Vector3(side * 0.16, 0.06, -0.26)
		eye.material_override = eye_mat
		head_joint.add_child(eye)

	# Oni Curved Horns & Armored Pauldrons (Oni_Hanpon, Oni_Tennen_Suit, Obsidian_Oni)
	if archetype == "oni":
		for side in [-1.0, 1.0]:
			var horn := MeshInstance3D.new()
			var hc := CylinderMesh.new()
			hc.top_radius = 0.015
			hc.bottom_radius = 0.055
			hc.height = 0.42
			horn.mesh = hc
			horn.position = head_joint.position + Vector3(side * 0.18, 0.32, -0.05)
			horn.rotation_degrees = Vector3(-18.0, 0.0, -side * 24.0)
			horn.material_override = accent_mat
			model_root.add_child(horn)

			var pauldron := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.32, 0.28, 0.48)
			pauldron.mesh = pb
			pauldron.position = Vector3(side * 0.62, 1.62, 0.0)
			pauldron.material_override = accent_mat
			model_root.add_child(pauldron)
	else:
		for i in range(4):
			var spine := MeshInstance3D.new()
			var sb := CylinderMesh.new()
			sb.top_radius = 0.02
			sb.bottom_radius = 0.10
			sb.height = 0.38 if archetype in ["alpha_rex", "wyvern", "serpent"] else 0.24
			spine.mesh = sb
			spine.position = Vector3(0, body_mesh.position.y + 0.48, -0.45 + float(i) * 0.34)
			spine.rotation_degrees.x = -18.0
			spine.material_override = accent_mat
			model_root.add_child(spine)

	if archetype != "oni":
		tail_mesh = MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.24, 0.24, 1.75) if archetype in ["serpent", "arachnid"] else Vector3(0.26, 0.24, 1.25)
		tail_mesh.mesh = tbox
		tail_mesh.position = Vector3(0, body_mesh.position.y + (0.45 if archetype == "arachnid" else 0.0), 1.32)
		tail_mesh.rotation_degrees.x = 42.0 if archetype == "arachnid" else -8.0
		tail_mesh.material_override = accent_mat
		model_root.add_child(tail_mesh)

	if archetype != "serpent":
		var leg_offsets: Array = []
		if archetype == "arachnid":
			for z_off in [-0.45, 0.0, 0.45]:
				leg_offsets.append(Vector3(-0.68, 0.30, z_off))
				leg_offsets.append(Vector3(0.68, 0.30, z_off))
		elif archetype in ["quadruped", "golem", "titan"]:
			var w := 0.56 if archetype == "titan" else 0.38
			leg_offsets = [Vector3(-w, 0.45, -0.45), Vector3(w, 0.45, -0.45), Vector3(-w, 0.45, 0.48), Vector3(w, 0.45, 0.48)]
		else:
			leg_offsets = [Vector3(-0.28, 0.45, 0.0), Vector3(0.28, 0.45, 0.0)]
		for lo in leg_offsets:
			var leg_pivot := Node3D.new()
			leg_pivot.position = lo as Vector3
			var leg := MeshInstance3D.new()
			var lc := CylinderMesh.new()
			lc.top_radius = 0.18 if archetype == "titan" else 0.13
			lc.bottom_radius = 0.14 if archetype == "titan" else 0.10
			lc.height = 0.95 if archetype == "titan" else 0.85
			leg.mesh = lc
			leg.material_override = body_mat
			leg_pivot.add_child(leg)
			model_root.add_child(leg_pivot)
			leg_pivots.append(leg_pivot)

	if archetype == "wyvern":
		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			var wb := BoxMesh.new()
			wb.size = Vector3(1.65, 0.08, 0.82)
			wing.mesh = wb
			wing.position = Vector3(side * 1.15, 1.32, 0.05)
			wing.rotation_degrees.z = -side * 18.0
			wing.material_override = accent_mat
			model_root.add_child(wing)
			if side < 0:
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

func _enter_boss_phase_two() -> void:
	if boss_phase >= 2:
		return
	boss_phase = 2
	move_speed = minf(base_move_speed * 1.30, move_speed * 1.22)
	attack_damage = minf(base_attack_damage * 1.30, attack_damage * 1.22)
	mechanic_cooldown = 0.0
	boss_slam_cooldown = 0.0
	if target_player:
		target_player.status_message.emit("%s entered PHASE II — Enraged!" % species_name.replace("_", " "))
		if target_player.world:
			target_player.world.spawn_vfx_burst(global_position + Vector3(0, 1.8, 0), Color(1.0, 0.20, 0.10, 0.92), 2.2, true)
	_update_label()

func _clamp_to_world_floor() -> void:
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

func _physics_process(delta: float) -> void:
	if is_instance_valid(target_player) and target_player.world and target_player.world.is_paused:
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
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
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
		if model_root:
			model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, 0.0, delta * 8.0)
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
		if model_root:
			model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, 75.0, delta * 8.0)
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		move_and_slide()
		_clamp_to_world_floor()
		_update_label()
		return
	elif model_root:
		model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, 0.0, delta * 8.0)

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

		if is_winding_up:
			windup_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if windup_timer <= 0.0:
				is_winding_up = false
				attack_cooldown = 1.35
				if dist <= 3.3:
					target_player.receive_enemy_attack(attack_damage, self)
				attack_recovery_duration = 0.34
				attack_recovery_timer = attack_recovery_duration
			move_and_slide()
			_clamp_to_world_floor()
			_update_label()
			return

		if dist < aggro_range:
			var to_p := (target_player.global_position - global_position)
			to_p.y = 0.0
			if to_p.length() > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), delta * 8.0)
			if mechanic_cooldown <= 0.0 and dist <= 16.0:
				_trigger_signature_mechanic(dist)
			if (tier == "Boss" or temperament == "Alpha") and dist <= 6.4 and boss_slam_cooldown <= 0.0:
				boss_slam_windup = 0.75 if boss_phase >= 2 else 1.1
				if boss_slam_ring: boss_slam_ring.visible = true
				_update_label()
			elif dist > 2.6:
				var dir := to_p.normalized()
				velocity.x = move_toward(velocity.x, dir.x * move_speed, 16.0 * delta)
				velocity.z = move_toward(velocity.z, dir.z * move_speed, 16.0 * delta)
			elif attack_cooldown <= 0.0:
				is_winding_up = true
				windup_timer = 0.55
				_update_label()
		else:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	move_and_slide()
	_clamp_to_world_floor()

func _animate_creature(delta: float) -> void:
	var movement := clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.01), 0.0, 1.0)
	var gait := sin(anim_phase * (1.15 + movement * 0.65))
	var attack_t := -1.0
	var attack_weight := 0.0
	if is_winding_up:
		var windup_total := 0.55
		if boss_slam_windup > 0.0:
			windup_total = 1.1 if boss_phase < 2 else 0.75
		var remaining := boss_slam_windup if boss_slam_windup > 0.0 else windup_timer
		attack_t = clampf(1.0 - remaining / windup_total, 0.0, 1.0)
		attack_weight = 1.0
	elif attack_recovery_timer > 0.0:
		attack_t = 1.0 - attack_recovery_timer / maxf(attack_recovery_duration, 0.001)
		attack_weight = 1.0 - attack_t

	if body_mesh:
		var breath := sin(anim_phase * 1.7) * 0.025 * (1.0 - movement * 0.35)
		var strike_lift := 0.0
		if attack_weight > 0.0:
			strike_lift = sin(clampf(attack_t, 0.0, 1.0) * PI) * 0.10
		body_mesh.position.y = lerpf(body_mesh.position.y, body_base_position.y + breath + strike_lift, delta * 10.0)

	if head_joint:
		var idle_head := sin(anim_phase * 0.75) * 0.05
		var attack_head := 0.0
		if attack_weight > 0.0:
			attack_head = -0.32 * sin(clampf(attack_t, 0.0, 1.0) * PI)
		head_joint.rotation.x = lerpf(head_joint.rotation.x, idle_head + attack_head, delta * 10.0)
		head_joint.rotation.y = lerpf(head_joint.rotation.y, sin(anim_phase * 0.45) * 0.08, delta * 7.0)

	for i in range(leg_pivots.size()):
		var pivot := leg_pivots[i]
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

	if model_root:
		var lean := 0.0
		if attack_weight > 0.0:
			lean = 0.22 * sin(clampf(attack_t, 0.0, 1.0) * PI)
		var recoil := 0.0
		if hit_flash_timer > 0.0:
			recoil = -0.16 * (hit_flash_timer / 0.16)
		model_root.rotation.x = lerpf(model_root.rotation.x, lean + recoil, delta * 11.0)
		model_root.rotation.z = lerpf(model_root.rotation.z, sin(anim_phase * 0.55) * 0.025 * movement, delta * 8.0)

	if tail_mesh:
		tail_mesh.rotation.y = sin(anim_phase) * 0.25 + (0.20 if attack_weight > 0.0 else 0.0)
	if left_wing and right_wing:
		var flap := sin(anim_phase * 1.4) * 28.0 * (0.55 + movement * 0.45)
		left_wing.rotation_degrees.z = 18.0 + flap
		right_wing.rotation_degrees.z = -18.0 - flap

func _update_visual_telegraph() -> void:
	if body_mesh == null or not (body_mesh.material_override is StandardMaterial3D):
		return
	var m := body_mesh.material_override as StandardMaterial3D
	if hit_flash_timer > 0.0:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.35, 0.25)
		m.emission_energy_multiplier = 2.4
	elif is_winding_up or boss_slam_windup > 0.0:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.78, 0.15)
		m.emission_energy_multiplier = 2.0
	elif knocked_out_timer > 0.0:
		m.emission_enabled = true
		m.emission = Color(0.65, 0.38, 0.95)
		m.emission_energy_multiplier = 1.1
	elif stun_timer > 0.0 or vulnerable_timer > 0.0:
		m.emission_enabled = true
		m.emission = Color(0.32, 0.85, 1.0)
		m.emission_energy_multiplier = 1.5
	elif temperament == "Alpha":
		m.emission_enabled = true
		m.emission = Color(0.95, 0.18, 0.12)
		m.emission_energy_multiplier = 0.85
	elif shield_hp > 0.0:
		m.emission_enabled = true
		m.emission = Color(0.55, 0.35, 0.92)
		m.emission_energy_multiplier = 0.55
	else:
		m.emission_enabled = false

func take_damage(amount: float, knockback: Vector3, status_effect: String = "", guard_break_power: float = 1.0, torpor_mult: float = 1.0) -> void:
	provoked = true
	hit_flash_timer = 0.16
	var final_dmg := amount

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
	knocked_out_timer = 0.0
	provoked = false
	move_speed = base_move_speed
	attack_damage = base_attack_damage
	boss_phase = 1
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
