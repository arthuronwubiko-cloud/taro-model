class_name HumanoidRig
extends Node3D

## Continuous, vertex-weighted Skeleton3D humanoid rig (22 SkeletonProfileHumanoid bones)
## with ARK-style athletic anatomy, 9 seamless material zones, BoneAttachment3D equipment
## sockets, sculpted multi-part weapons, and optional external .glb skeletal model loading.

const BONE_NAMES: Array[String] = [
	"Root",           # 0
	"Hips",           # 1
	"Spine",          # 2
	"Chest",          # 3
	"Neck",           # 4
	"Head",           # 5
	"LeftShoulder",   # 6
	"LeftUpperArm",   # 7
	"LeftLowerArm",   # 8
	"LeftHand",       # 9
	"RightShoulder",  # 10
	"RightUpperArm",  # 11
	"RightLowerArm",  # 12
	"RightHand",      # 13
	"LeftUpperLeg",   # 14
	"LeftLowerLeg",   # 15
	"LeftFoot",       # 16
	"LeftToes",       # 17
	"RightUpperLeg",  # 18
	"RightLowerLeg",  # 19
	"RightFoot",      # 20
	"RightToes"       # 21
]

const BONE_ALIASES: Dictionary = {
	"Root": ["root", "Armature", "RootNode"],
	"Hips": ["mixamorig:Hips", "mixamorig_Hips", "pelvis", "DEF-spine", "hip", "hips"],
	"Spine": ["mixamorig:Spine", "mixamorig_Spine", "spine_01", "DEF-spine.001", "spine"],
	"Chest": ["mixamorig:Spine2", "mixamorig_Spine2", "mixamorig:Spine1", "spine_03", "spine_02", "DEF-spine.003", "chest", "upper_chest"],
	"Neck": ["mixamorig:Neck", "mixamorig_Neck", "neck_01", "DEF-spine.004", "neck"],
	"Head": ["mixamorig:Head", "mixamorig_Head", "head", "DEF-spine.006"],
	"LeftShoulder": ["mixamorig:LeftShoulder", "mixamorig_LeftShoulder", "clavicle_l", "clavicle.L", "LeftClavicle", "DEF-shoulder.L"],
	"LeftUpperArm": ["mixamorig:LeftArm", "mixamorig_LeftArm", "upperarm_l", "upper_arm.L", "UpperArm.L", "DEF-upper_arm.L"],
	"LeftLowerArm": ["mixamorig:LeftForeArm", "mixamorig_LeftForeArm", "lowerarm_l", "forearm.L", "Forearm.L", "DEF-forearm.L"],
	"LeftHand": ["mixamorig:LeftHand", "mixamorig_LeftHand", "hand_l", "hand.L", "Hand.L", "DEF-hand.L"],
	"RightShoulder": ["mixamorig:RightShoulder", "mixamorig_RightShoulder", "clavicle_r", "clavicle.R", "RightClavicle", "DEF-shoulder.R"],
	"RightUpperArm": ["mixamorig:RightArm", "mixamorig_RightArm", "upperarm_r", "upper_arm.R", "UpperArm.R", "DEF-upper_arm.R"],
	"RightLowerArm": ["mixamorig:RightForeArm", "mixamorig_RightForeArm", "lowerarm_r", "forearm.R", "Forearm.R", "DEF-forearm.R"],
	"RightHand": ["mixamorig:RightHand", "mixamorig_RightHand", "hand_r", "hand.R", "Hand.R", "DEF-hand.R"],
	"LeftUpperLeg": ["mixamorig:LeftUpLeg", "mixamorig_LeftUpLeg", "thigh_l", "thigh.L", "Thigh.L", "DEF-thigh.L"],
	"LeftLowerLeg": ["mixamorig:LeftLeg", "mixamorig_LeftLeg", "calf_l", "shin.L", "Shin.L", "DEF-shin.L"],
	"LeftFoot": ["mixamorig:LeftFoot", "mixamorig_LeftFoot", "foot_l", "foot.L", "Foot.L", "DEF-foot.L"],
	"LeftToes": ["mixamorig:LeftToeBase", "mixamorig_LeftToeBase", "ball_l", "toe.L", "Toe.L", "DEF-toe.L"],
	"RightUpperLeg": ["mixamorig:RightUpLeg", "mixamorig_RightUpLeg", "thigh_r", "thigh.R", "Thigh.R", "DEF-thigh.R"],
	"RightLowerLeg": ["mixamorig:RightLeg", "mixamorig_RightLeg", "calf_r", "shin.R", "Shin.R", "DEF-shin.R"],
	"RightFoot": ["mixamorig:RightFoot", "mixamorig_RightFoot", "foot_r", "foot.R", "Foot.R", "DEF-foot.R"],
	"RightToes": ["mixamorig:RightToeBase", "mixamorig_RightToeBase", "ball_r", "toe.R", "Toe.R", "DEF-toe.R"]
}

# Surface indices on the continuous skinned body ArrayMesh
const SURF_SKIN := 0
const SURF_ARMS_UPPER := 1
const SURF_ARMS_LOWER := 2
const SURF_TORSO := 3
const SURF_LEGS := 4
const SURF_BOOTS := 5
const SURF_HARNESS := 6
const SURF_SCLERA := 7
const SURF_IRIS := 8

const SKIN_SSS_SHADER := preload("res://assets/shaders/character_skin_sss.gdshader")
const SKIN_ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0)

const HEAD_CHIN_Y := 1.585
const HEAD_CROWN_Y := 1.845
const HEAD_H := 0.260
const HEAD_H_SC := 1.06
const HEAD_ZC := 0.008
const HEAD_RX_SC := 0.092 * 1.06
const HEAD_RZ_SC := 0.097 * 1.06
const HEAD_BONE_Y := 1.60

# Synced 13-ring craniofacial contour from anime_body_builder.py mapped to Godot Y-up (-Z forward)
# (u_y, scale_x, scale_zf, scale_zb, z_shift, jaw_front_drop)
const CRANIOFACIAL_RINGS: Array = [
	[0.000, 0.54, 0.52, 0.53, -0.003, 0.000], # 0: slender upper neck
	[0.035, 0.56, 0.56, 0.54, -0.006, 0.004], # 1: soft throat-jaw blend
	[0.085, 0.58, 0.62, 0.54, -0.011, 0.012], # 2: pointed anime V-chin base
	[0.150, 0.66, 0.74, 0.58, -0.011, 0.008], # 3: heart-shaped jaw angle
	[0.240, 0.76, 0.85, 0.70, -0.008, 0.000], # 4: lower cheek plane
	[0.350, 0.88, 0.91, 0.85, -0.005, 0.000], # 5: upper cheek / zygoma
	[0.470, 0.96, 0.93, 0.94, -0.002, 0.000], # 6: orbital plane
	[0.600, 0.99, 0.95, 0.99,  0.000, 0.000], # 7: brow / temple fullness
	[0.730, 0.97, 0.93, 0.98,  0.002, 0.000], # 8: upper forehead
	[0.840, 0.88, 0.84, 0.90,  0.004, 0.000], # 9: frontal bossing
	[0.920, 0.70, 0.68, 0.73,  0.005, 0.000], # 10: parietal slope
	[0.968, 0.46, 0.45, 0.48,  0.005, 0.000], # 11: crown ring
	[0.992, 0.22, 0.22, 0.23,  0.005, 0.000], # 12: inner crown ring
]

var skeleton: Skeleton3D
var skin: Skin
var body_mesh_instance: MeshInstance3D

# BoneAttachment3D sockets for equipment, hair, headgear, facial features & race traits
signal skeleton_changed(new_skeleton: Skeleton3D)

var attach_head: BoneAttachment3D
var attach_chest: BoneAttachment3D
var attach_hips: BoneAttachment3D
var attach_left_hand: BoneAttachment3D
var attach_right_hand: BoneAttachment3D
var attach_left_upper_arm: BoneAttachment3D
var attach_right_upper_arm: BoneAttachment3D
var attach_left_arm: BoneAttachment3D
var attach_right_arm: BoneAttachment3D

var hair_root: Node3D
var headgear_root: Node3D
var facial_feature_root: Node3D
var race_traits_root: Node3D
var weapon_root: Node3D

var _coat_color: Color = Color(0.16, 0.19, 0.24)
var _accent_color: Color = Color(0.72, 0.58, 0.26)
var _skin_color: Color = Color(0.42, 0.27, 0.18)
var _hair_color: Color = Color(0.08, 0.08, 0.10)
var _eye_color: Color = Color(0.95, 0.78, 0.28)
var _dragonborn_variant: int = 0
var _face_sculpt_cfg: Dictionary = {
	"jaw_scale": Vector3(0.86, 0.65, 0.84),
	"eye_size": 0.029,
	"brow_y": 1.71
}
var _pre_haki_mats: Dictionary = {} # surface_idx -> Material
var _external_model_loaded: bool = false
var _external_model_key: String = ""
var _external_root: Node3D = null
var _external_meshes: Array[MeshInstance3D] = []
var _external_orig_mats: Dictionary = {} # MeshInstance3D -> Array[Material]
var _external_anim_player: AnimationPlayer = null
var _proc_skeleton: Skeleton3D = null
var _att_canonical_bones: Dictionary = {} # BoneAttachment3D -> canonical bone name
var _npc_profile: Dictionary = {}
var _current_body_type: String = "male"
var _current_outfit_id: String = "Noble"
var _current_palette_key: String = "Midnight Victorian"
var _wing_anim_entries: Array[Dictionary] = []
var _vr_head_hidden: bool = false
var _vr_hidden_head_meshes: Array[MeshInstance3D] = []

const TEXTURE_DIR := "res://assets/third_party/characters/textures/"

const NPC_PROFILES: Dictionary = {
	"npc_forgemaster": {"body_type": "male", "outfit": "Peasant", "hair": "Buzzed", "beard": true, "tex": "T_Peasant_2.png"},
	"npc_alchemist": {"body_type": "female", "outfit": "Wizard", "hair": "Buns", "beard": false, "tex": "T_Wizard_2.png"},
	"npc_merchant": {"body_type": "female", "outfit": "Noble", "hair": "Long", "beard": false, "tex": "T_Noble_2.png", "hide_crown": true},
	"npc_archivist": {"body_type": "female", "outfit": "Wizard", "hair": "Long", "beard": false, "tex": ""},
	"npc_constable": {"body_type": "male", "outfit": "Knight", "hair": "SimpleParted", "beard": false, "tex": "T_Knight_3.png", "hide_armet": true},
	"npc_oracle": {"body_type": "female", "outfit": "Ranger", "hair": "Long", "beard": false, "tex": "T_Ranger_3.png", "show_hood": true},
	"npc_barkeep": {"body_type": "male", "outfit": "Peasant", "hair": "SimpleParted", "beard": true, "tex": ""},
	"npc_orin": {"body_type": "male", "outfit": "Peasant", "hair": "Buzzed", "beard": false, "tex": "T_Peasant_2.png"},
	"npc_tilda": {"body_type": "female", "outfit": "Peasant", "hair": "Buns", "beard": false, "tex": "T_Peasant_2.png"},
	"npc_vane": {"body_type": "male", "outfit": "Noble", "hair": "SimpleParted", "beard": true, "tex": "T_Noble_2.png", "hide_crown": true},
	"npc_captain": {"body_type": "male", "outfit": "Noble", "hair": "SimpleParted", "beard": true, "tex": "T_Noble_3.png", "hide_crown": true},
	"npc_rell": {"body_type": "male", "outfit": "Ranger", "hair": "Buzzed", "beard": true, "tex": "T_Ranger_3.png", "show_hood": false},
	"npc_isolde": {"body_type": "female", "outfit": "Noble", "hair": "Long", "beard": false, "tex": "T_Noble_2.png", "hide_crown": true},
	"npc_sylva": {"body_type": "female", "outfit": "Ranger", "hair": "Long", "beard": false, "tex": "", "show_hood": true},
	"npc_tariq": {"body_type": "male", "outfit": "Ranger", "hair": "SimpleParted", "beard": true, "tex": "T_Ranger_3.png", "show_hood": true},
	"npc_bjorn": {"body_type": "male", "outfit": "Knight", "hair": "SimpleParted", "beard": true, "tex": ""},
	"npc_armament_tutor": {"body_type": "male", "outfit": "Wizard", "hair": "Buzzed", "beard": false, "tex": "T_Wizard_3.png"},
	"npc_observation_tutor": {"body_type": "female", "outfit": "Wizard", "hair": "Long", "beard": false, "tex": "T_Wizard_2.png"}
}

func _init() -> void:
	_build_skeleton_and_skin()
	_proc_skeleton = skeleton
	_build_bone_attachments()
	_build_skinned_body_mesh()
	_apply_default_materials()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NodeUtils.clear_meshes_recursive(self)

static func _floor_skin_srgb(col: Color) -> Color:
	return Color(
		maxf(col.r, SKIN_ALBEDO_FLOOR.r),
		maxf(col.g, SKIN_ALBEDO_FLOOR.g),
		maxf(col.b, SKIN_ALBEDO_FLOOR.b),
		1.0
	)

static func make_pbr_mat(col: Color, rough: float = 0.58, rim: float = 0.35, metal: float = 0.0, emit_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.rim_enabled = rim > 0.01
	mat.rim = rim
	mat.rim_tint = 0.35
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = emit_energy
	return mat

func is_external_model_loaded() -> bool:
	return _external_model_loaded

func get_external_anim_player() -> AnimationPlayer:
	return _external_anim_player

static func canonical_from_bone_name(raw_name: String) -> String:
	if BONE_NAMES.has(raw_name):
		return raw_name
	var raw_l := raw_name.to_lower()
	for canon in BONE_NAMES:
		if canon.to_lower() == raw_l:
			return canon
		var aliases: Array = BONE_ALIASES.get(canon, [])
		for al in aliases:
			if String(al).to_lower() == raw_l:
				return canon
	return raw_name

func resolve_bone_index(canonical: String) -> int:
	if skeleton == null:
		return -1
	var idx := skeleton.find_bone(canonical)
	if idx >= 0:
		return idx
	var aliases: Array = BONE_ALIASES.get(canonical, [])
	for al in aliases:
		idx = skeleton.find_bone(String(al))
		if idx >= 0:
			return idx
	var canon_l := canonical.to_lower()
	for bi in range(skeleton.get_bone_count()):
		var bname_l := skeleton.get_bone_name(bi).to_lower()
		if bname_l == canon_l or bname_l.ends_with(":" + canon_l) or bname_l.ends_with("_" + canon_l):
			return bi
		for al in aliases:
			var al_l := String(al).to_lower()
			if bname_l == al_l or bname_l.ends_with(":" + al_l) or bname_l.ends_with("_" + al_l):
				return bi
	return -1

func resolve_bone_name(canonical: String) -> String:
	var idx := resolve_bone_index(canonical)
	if idx >= 0 and skeleton != null:
		return skeleton.get_bone_name(idx)
	return canonical

func get_skeleton_track_prefix() -> String:
	if skeleton == null:
		return "Skeleton3D"
	var parts: Array[String] = []
	var cur: Node = skeleton
	while cur != null and cur != self:
		parts.push_front(String(cur.name))
		cur = cur.get_parent()
	if parts.is_empty():
		return "Skeleton3D"
	return "/".join(parts)

static func resolve_outfit_from_cfg(attire: String, palette_key: String, armored: bool) -> String:
	if armored:
		return "Knight"
	var a := attire.to_lower()
	var p := palette_key.to_lower()
	if a.contains("scholar") or a.contains("wizard") or a.contains("mage") or a.contains("babban") or a.contains("agbada") or p.contains("velvet"):
		return "Wizard"
	if a.contains("nomad") or a.contains("nguni") or a.contains("ranger") or a.contains("hunter") or p.contains("emerald"):
		return "Ranger"
	if a.contains("kanzu") or a.contains("peasant") or a.contains("worker") or a.contains("homespun"):
		return "Peasant"
	return "Noble"

static func is_vault_model_key(char_key: String) -> bool:
	return char_key.begins_with("char_vm_")

static func get_main_character_variants() -> Array[Dictionary]:
	return [
		# 18 Cohesive 65-bone Quaternius Modular Fantasy Characters (ual_animations.glb compatible)
		{"key": "char_noble_male_parted", "label": "Noble Sovereign (M · Parted)", "pack": "quaternius", "body_type": "male", "outfit": "Noble", "hair": "SimpleParted", "tex": ""},
		{"key": "char_noble_male_buzzed", "label": "Noble Tactician (M · Buzzed)", "pack": "quaternius", "body_type": "male", "outfit": "Noble", "hair": "Buzzed", "tex": "T_Noble_2.png"},
		{"key": "char_noble_female_long", "label": "Noble Envoy (F · Long)", "pack": "quaternius", "body_type": "female", "outfit": "Noble", "hair": "Long", "tex": ""},
		{"key": "char_noble_female_buns", "label": "Noble Diplomat (F · Buns)", "pack": "quaternius", "body_type": "female", "outfit": "Noble", "hair": "Buns", "tex": "T_Noble_3.png"},
		{"key": "char_knight_male", "label": "Vanguard Knight (M)", "pack": "quaternius", "body_type": "male", "outfit": "Knight", "hair": "SimpleParted", "tex": ""},
		{"key": "char_knight_female", "label": "Vanguard Knight (F)", "pack": "quaternius", "body_type": "female", "outfit": "Knight", "hair": "Long", "tex": "T_Knight_2.png"},
		{"key": "char_ranger_male_parted", "label": "Taros Ranger (M · Parted)", "pack": "quaternius", "body_type": "male", "outfit": "Ranger", "hair": "SimpleParted", "tex": ""},
		{"key": "char_ranger_male_buzzed", "label": "Taros Tracker (M · Buzzed)", "pack": "quaternius", "body_type": "male", "outfit": "Ranger", "hair": "Buzzed", "tex": "T_Ranger_3.png"},
		{"key": "char_ranger_female_long", "label": "Taros Scout (F · Long)", "pack": "quaternius", "body_type": "female", "outfit": "Ranger", "hair": "Long", "tex": ""},
		{"key": "char_ranger_female_buns", "label": "Taros Warden (F · Buns)", "pack": "quaternius", "body_type": "female", "outfit": "Ranger", "hair": "Buns", "tex": "T_Ranger_3.png"},
		{"key": "char_wizard_male_parted", "label": "Arcane Scholar (M · Parted)", "pack": "quaternius", "body_type": "male", "outfit": "Wizard", "hair": "SimpleParted", "tex": ""},
		{"key": "char_wizard_male_buzzed", "label": "Runic Mystic (M · Buzzed)", "pack": "quaternius", "body_type": "male", "outfit": "Wizard", "hair": "Buzzed", "tex": "T_Wizard_2.png"},
		{"key": "char_wizard_female_long", "label": "Arcane Seer (F · Long)", "pack": "quaternius", "body_type": "female", "outfit": "Wizard", "hair": "Long", "tex": ""},
		{"key": "char_wizard_female_buns", "label": "Astrolabe Mage (F · Buns)", "pack": "quaternius", "body_type": "female", "outfit": "Wizard", "hair": "Buns", "tex": "T_Wizard_3.png"},
		{"key": "char_peasant_male_parted", "label": "Harbor Drifter (M · Parted)", "pack": "quaternius", "body_type": "male", "outfit": "Peasant", "hair": "SimpleParted", "tex": ""},
		{"key": "char_peasant_male_buzzed", "label": "Frontier Miner (M · Buzzed)", "pack": "quaternius", "body_type": "male", "outfit": "Peasant", "hair": "Buzzed", "tex": "T_Peasant_2.png"},
		{"key": "char_peasant_female_long", "label": "Village Artisan (F · Long)", "pack": "quaternius", "body_type": "female", "outfit": "Peasant", "hair": "Long", "tex": ""},
		{"key": "char_peasant_female_buns", "label": "Wayfarer (F · Buns)", "pack": "quaternius", "body_type": "female", "outfit": "Peasant", "hair": "Buns", "tex": "T_Peasant_2.png"},
		# 8 Vault Models Stylized Fantasy Characters (CC BY 4.0, normalized 1.72m rigged GLBs)
		{"key": "char_vm_blacksmith", "label": "Vault · Master Blacksmith (M)", "pack": "vault_models", "body_type": "male", "outfit": "Peasant", "hair": "Buzzed", "tex": ""},
		{"key": "char_vm_straw_hat_farmer", "label": "Vault · Straw Hat Adventurer (M)", "pack": "vault_models", "body_type": "male", "outfit": "Peasant", "hair": "SimpleParted", "tex": ""},
		{"key": "char_vm_masked_jester", "label": "Vault · Masked Jester (M)", "pack": "vault_models", "body_type": "male", "outfit": "Noble", "hair": "SimpleParted", "tex": ""},
		{"key": "char_vm_forest_elf", "label": "Vault · Forest Elf Ranger (F)", "pack": "vault_models", "body_type": "female", "outfit": "Ranger", "hair": "Long", "tex": ""},
		{"key": "char_vm_golden_oracle", "label": "Vault · Golden Oracle (F)", "pack": "vault_models", "body_type": "female", "outfit": "Wizard", "hair": "Long", "tex": ""},
		{"key": "char_vm_vampire_elf", "label": "Vault · Sanguine Elf (F)", "pack": "vault_models", "body_type": "female", "outfit": "Noble", "hair": "Long", "tex": ""},
		{"key": "char_vm_burgundy_witch", "label": "Vault · Burgundy Witch (F)", "pack": "vault_models", "body_type": "female", "outfit": "Wizard", "hair": "Long", "tex": ""},
		{"key": "char_vm_elf_officer", "label": "Vault · Elf Officer (F)", "pack": "vault_models", "body_type": "female", "outfit": "Knight", "hair": "Long", "tex": ""}
	]

static func get_shared_character_pool() -> Array[String]:
	var pool: Array[String] = []
	for entry in get_main_character_variants():
		pool.append(String(entry["key"]))
	return pool

static func get_variant_metadata(variant_key: String) -> Dictionary:
	for entry in get_main_character_variants():
		if String(entry["key"]) == variant_key:
			return entry
	return {}

## Deterministic randomizer across the shared main-character model pool.
## Randomizes model variant, facial definition (face preset, skin, eye, hair, facial feature, beard),
## and dressing (outfit, colorway texture, palette, modular headgear).
static func build_randomized_character_profile(seed_key: String, preferred_body_type: String = "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var seed_val := absi(seed_key.hash())
	if seed_val == 0:
		seed_val = 1337
	rng.seed = seed_val

	var variants := get_main_character_variants()
	var filtered: Array[Dictionary] = []
	var pref := preferred_body_type.to_lower()
	if pref == "male" or pref == "female":
		for v in variants:
			if String(v.get("body_type", "")) == pref:
				filtered.append(v)
	var pick_pool: Array[Dictionary] = filtered if not filtered.is_empty() else variants
	var picked: Dictionary = pick_pool[rng.randi_range(0, pick_pool.size() - 1)]

	var face_keys: Array = GameCatalog.HOGWARTS_FACE_PRESETS.keys()
	var skin_keys: Array = GameCatalog.ARK_ANIME_SKIN_TONES.keys()
	var eye_keys: Array = GameCatalog.EYE_COLORS.keys()
	var hair_col_keys: Array = GameCatalog.ARK_ANIME_HAIR_COLORS.keys()
	var pal_keys: Array = GameCatalog.OUTFIT_PALETTES.keys()
	var hair_styles: Array[String] = GameCatalog.HAIR_STYLES
	var feat_pool: Array[String] = ["None", "None", "Crystal Monocle", "Gold Nose Ring", "Twin Brow Piercings", "Anime Cheek Cross-Scar", "Under-Eye Shadow Liner"]

	var face_key := String(face_keys[rng.randi_range(0, face_keys.size() - 1)])
	var skin_key := String(skin_keys[rng.randi_range(0, skin_keys.size() - 1)])
	var eye_key := String(eye_keys[rng.randi_range(0, eye_keys.size() - 1)])
	var hair_col_key := String(hair_col_keys[rng.randi_range(0, hair_col_keys.size() - 1)])
	var pal_key := String(pal_keys[rng.randi_range(0, pal_keys.size() - 1)])
	var hair_style := String(hair_styles[rng.randi_range(0, hair_styles.size() - 1)])
	var facial_feature := String(feat_pool[rng.randi_range(0, feat_pool.size() - 1)])
	var body := String(picked.get("body_type", "male"))
	var outfit := String(picked.get("outfit", "Noble"))
	var pal_dict: Dictionary = GameCatalog.OUTFIT_PALETTES.get(pal_key, GameCatalog.OUTFIT_PALETTES["Midnight Victorian"])
	var tex := resolve_colorway_texture(outfit, pal_key)
	if tex.is_empty():
		tex = String(picked.get("tex", ""))

	var gear_pool: Array[String] = ["None", "None", "None", "Brass Steam Goggles", "Silver Circlet", "Mystic Cowl", "Captain Tricorne"]
	var headgear := String(gear_pool[rng.randi_range(0, gear_pool.size() - 1)])
	return {
		"variant_key": String(picked["key"]),
		"body_type": body,
		"outfit": outfit,
		"attire": outfit,
		"hair": String(picked.get("hair", "SimpleParted")),
		"hair_style": hair_style,
		"beard": (body == "male" and rng.randf() < 0.38),
		"tex": tex,
		"face_key": face_key,
		"face": GameCatalog.HOGWARTS_FACE_PRESETS.get(face_key, GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"]),
		"skin_key": skin_key,
		"skin": GameCatalog.ARK_ANIME_SKIN_TONES.get(skin_key, Color(0.42, 0.27, 0.18)),
		"eye_key": eye_key,
		"eye_color": GameCatalog.EYE_COLORS.get(eye_key, Color(0.95, 0.78, 0.28)),
		"hair_col_key": hair_col_key,
		"hair_color": GameCatalog.ARK_ANIME_HAIR_COLORS.get(hair_col_key, Color(0.08, 0.08, 0.10)),
		"palette_key": pal_key,
		"palette": pal_dict,
		"facial_feature": facial_feature,
		"headgear": headgear,
		"show_hood": (outfit == "Ranger" and rng.randf() < 0.35),
		"hide_armet": (outfit == "Knight" and rng.randf() < 0.55),
		"hide_crown": (outfit == "Noble" and rng.randf() < 0.65),
		"seed_key": seed_key
	}

static func resolve_character_key(body_type: String, outfit_id: String, hair_style: String) -> String:
	var is_fem := (body_type.to_lower() == "female")
	var gender := "female" if is_fem else "male"
	var o_l := outfit_id.to_lower()
	if o_l == "knight":
		return "char_knight_%s" % gender
	var hs := hair_style.to_lower()
	if is_fem:
		var f_hair := "buns" if (hs.contains("braid") or hs.contains("twin") or hs.contains("topknot") or hs.contains("afro") or hs.contains("fade")) else "long"
		return "char_%s_female_%s" % [o_l, f_hair]
	var m_hair := "buzzed" if (hs.contains("fade") or hs.contains("topknot") or hs.contains("spiky")) else "parted"
	return "char_%s_male_%s" % [o_l, m_hair]

static func resolve_colorway_texture(outfit_id: String, palette_key: String) -> String:
	var pk := palette_key.to_lower()
	match outfit_id:
		"Noble":
			if pk.contains("indigo") or pk.contains("navy") or pk.contains("slate") or pk.contains("sapphire"):
				return TEXTURE_DIR + "T_Noble_2.png"
			if pk.contains("emerald") or pk.contains("verdant"):
				return TEXTURE_DIR + "T_Noble_3.png"
			return ""
		"Knight":
			if pk.contains("gold") or pk.contains("brass") or pk.contains("sunburst") or pk.contains("ivory"):
				return TEXTURE_DIR + "T_Knight_2.png"
			if pk.contains("navy") or pk.contains("indigo") or pk.contains("slate") or pk.contains("midnight"):
				return TEXTURE_DIR + "T_Knight_3.png"
			return ""
		"Wizard":
			if pk.contains("velvet") or pk.contains("amethyst") or pk.contains("obsidian"):
				return TEXTURE_DIR + "T_Wizard_2.png"
			if pk.contains("crimson") or pk.contains("sunburst") or pk.contains("brass"):
				return TEXTURE_DIR + "T_Wizard_3.png"
			return ""
		"Peasant":
			if pk.contains("emerald") or pk.contains("olive") or pk.contains("forest"):
				return TEXTURE_DIR + "T_Peasant_2.png"
			return ""
		"Ranger":
			if pk.contains("sunburst") or pk.contains("brass") or pk.contains("crimson") or pk.contains("ash"):
				return TEXTURE_DIR + "T_Ranger_3.png"
			return ""
	return ""

func _get_all_bone_attachments() -> Array[BoneAttachment3D]:
	var out: Array[BoneAttachment3D] = []
	for att in [
		attach_head, attach_chest, attach_hips,
		attach_left_hand, attach_right_hand,
		attach_left_upper_arm, attach_right_upper_arm,
		attach_left_arm, attach_right_arm
	]:
		if att != null and is_instance_valid(att):
			out.append(att)
	return out

func get_rig_to_skeleton_transform() -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = skeleton
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _get_rig_to_skeleton_transform() -> Transform3D:
	return get_rig_to_skeleton_transform()

func adopt_character_key(char_key: String) -> bool:
	if char_key.is_empty():
		return false
	var resolved_key := char_key
	if not GlbAssetLibrary.MODEL_PATHS.has(resolved_key):
		if resolved_key.begins_with("vm_") and GlbAssetLibrary.MODEL_PATHS.has("char_" + resolved_key):
			resolved_key = "char_" + resolved_key
		elif resolved_key.ends_with("_npc"):
			var trimmed := resolved_key.trim_suffix("_npc")
			if GlbAssetLibrary.MODEL_PATHS.has(trimmed):
				resolved_key = trimmed
			elif trimmed.begins_with("vm_") and GlbAssetLibrary.MODEL_PATHS.has("char_" + trimmed):
				resolved_key = "char_" + trimmed
	if _external_model_loaded and _external_model_key == resolved_key:
		return true
	var inst := GlbAssetLibrary.instantiate(resolved_key)
	if inst == null:
		return false
	if adopt_external_node(inst):
		_external_model_key = resolved_key
		if _external_root != null and resolved_key in [
			"char_vm_straw_hat_farmer",
			"char_vm_masked_jester",
			"char_vm_forest_elf",
			"char_vm_golden_oracle",
			"char_vm_vampire_elf",
			"char_vm_elf_officer",
			"char_vm_burgundy_witch"
		]:
			_external_root.rotation.y += PI
			_rebind_attachments_to_skeleton(skeleton)
		skeleton_changed.emit(skeleton)
		if _vr_head_hidden:
			set_head_visible_for_vr(false)
		return true
	return false

## Optional drop-in hook: adopts res://assets/models/player.glb, mapped NPC GLBs, or shared 26-model character pool.
func try_adopt_external_glb(res_path: String = "res://assets/models/player.glb") -> bool:
	var fname := res_path.get_file().get_basename()
	var is_npc_path := res_path.contains("/npcs/") or fname.begins_with("npc_")
	if NPC_PROFILES.has(fname):
		var rand_prof := build_randomized_character_profile(fname, String((NPC_PROFILES[fname] as Dictionary).get("body_type", "")))
		_npc_profile = (NPC_PROFILES[fname] as Dictionary).duplicate()
		for rk in ["face_key", "face", "skin", "eye_color", "hair_color", "facial_feature", "palette_key", "palette", "seed_key"]:
			if not _npc_profile.has(rk):
				_npc_profile[rk] = rand_prof[rk]
		_current_body_type = String(_npc_profile.get("body_type", "male"))
		_current_outfit_id = String(_npc_profile.get("outfit", "Noble"))
		var key := resolve_character_key(_current_body_type, _current_outfit_id, String(_npc_profile.get("hair", "SimpleParted")))
		if adopt_character_key(key):
			return true
	elif is_npc_path:
		if _external_model_loaded:
			return true
		var npc_seed := String(get_parent().name) if (get_parent() != null and not String(get_parent().name).is_empty()) else fname
		var rand_npc := build_randomized_character_profile(npc_seed)
		_npc_profile = rand_npc.duplicate()
		_current_body_type = String(rand_npc.get("body_type", "male"))
		_current_outfit_id = String(rand_npc.get("outfit", "Noble"))
		var pool_key := String(rand_npc.get("variant_key", "char_peasant_male_parted"))
		if adopt_character_key(pool_key):
			return true
	if GlbAssetLibrary.MODEL_PATHS.has(res_path):
		return adopt_character_key(res_path)
	var inst := GlbAssetLibrary.instantiate_path(res_path)
	if inst == null:
		return false
	if adopt_external_node(inst):
		_external_model_key = res_path
		skeleton_changed.emit(skeleton)
		return true
	return false

## Adopt an instantiated external model subtree (used both by .glb loader and headless tests).
func adopt_external_node(inst: Node) -> bool:
	if inst == null:
		return false
	var ext_skel := _find_skeleton_recursive(inst)
	if ext_skel == null:
		if inst.is_inside_tree():
			inst.queue_free()
		else:
			inst.free()
		return false
	_vr_hidden_head_meshes.clear()
	if _external_root != null and is_instance_valid(_external_root):
		if _proc_skeleton and is_instance_valid(_proc_skeleton):
			for att in _get_all_bone_attachments():
				_reparent_attachment(att, _proc_skeleton, String(_att_canonical_bones.get(att, att.bone_name)))
		if _external_root.get_parent():
			_external_root.get_parent().remove_child(_external_root)
		if _external_root.is_inside_tree():
			_external_root.queue_free()
		else:
			_external_root.free()
		_external_root = null
	if _proc_skeleton and is_instance_valid(_proc_skeleton):
		_proc_skeleton.visible = false
	if inst.get_parent() != null:
		inst.get_parent().remove_child(inst)
	add_child(inst)
	var root3d := inst as Node3D
	if root3d != null and ext_skel.find_bone("pelvis") >= 0:
		# Quaternius glTF models face +Z; rotate 180 deg to align with Godot -Z forward
		root3d.rotation.y = PI
	skeleton = ext_skel
	_external_model_loaded = true
	_external_root = root3d
	_external_meshes.clear()
	_external_orig_mats.clear()
	_collect_meshes_recursive(inst, _external_meshes)
	for emi in _external_meshes:
		if emi == null or emi.mesh == null:
			continue
		var mats: Array[Material] = []
		for s in range(emi.mesh.get_surface_count()):
			mats.append(emi.get_active_material(s))
		_external_orig_mats[emi] = mats
	_external_anim_player = _find_anim_player_recursive(inst)
	_rebind_attachments_to_skeleton(ext_skel)
	if hair_root:
		hair_root.visible = false
	if facial_feature_root:
		facial_feature_root.visible = true
	return true

func _find_skeleton_recursive(n: Node) -> Skeleton3D:
	return NodeUtils.find_skeleton_recursive(n)

func _find_anim_player_recursive(n: Node) -> AnimationPlayer:
	return NodeUtils.find_anim_player_recursive(n)

func _collect_meshes_recursive(n: Node, out: Array[MeshInstance3D]) -> void:
	NodeUtils.collect_meshes_recursive(n, out)

func _get_char_space_alignment(canonical_bone: String) -> Basis:
	if skeleton == null or not _external_model_loaded:
		return Basis.IDENTITY
	var idx := resolve_bone_index(canonical_bone)
	if idx < 0:
		return Basis.IDENTITY
	var combined: Basis = get_rig_to_skeleton_transform().basis * skeleton.get_bone_global_rest(idx).basis
	if absf(combined.determinant()) < 1e-8:
		return Basis.IDENTITY
	# Preserve inverse scale so Vault Models' 1.72x Rig parent scale is cleanly canceled on BoneAttachment3D children.
	return combined.inverse()

func _get_char_space_scale_factor(canonical_bone: String) -> float:
	if skeleton == null or not _external_model_loaded:
		return 1.0
	var idx := resolve_bone_index(canonical_bone)
	if idx < 0:
		return 1.0
	var combined: Basis = get_rig_to_skeleton_transform().basis * skeleton.get_bone_global_rest(idx).basis
	return maxf(0.05, combined.get_scale().y)

func _get_limb_bone_frame(parent_canon: String, child_canon: String, side_sign: float, frac: float, surface_radius: float) -> Transform3D:
	var p_idx := resolve_bone_index(parent_canon)
	var c_idx := resolve_bone_index(child_canon)
	var align_p := _get_char_space_alignment(parent_canon)
	if skeleton == null or p_idx < 0 or c_idx < 0:
		return Transform3D(align_p, align_p * Vector3(side_sign * surface_radius, -0.10, 0.0))
	var r2s := get_rig_to_skeleton_transform()
	var p0: Vector3 = r2s * skeleton.get_bone_global_rest(p_idx).origin
	var p1: Vector3 = r2s * skeleton.get_bone_global_rest(c_idx).origin
	var seg := p1 - p0
	var limb_len := seg.length()
	var along_char := (seg / limb_len) if limb_len > 1e-4 else Vector3(0.0, -1.0, 0.0)
	var out_hint := Vector3(side_sign * 0.72, 0.0, 0.69).normalized()
	var out_char := out_hint - along_char * out_hint.dot(along_char)
	if out_char.length_squared() < 1e-5:
		out_char = Vector3(side_sign, 0.0, 0.0) - along_char * (along_char.x * side_sign)
	if out_char.length_squared() < 1e-5:
		out_char = Vector3(0.0, 0.0, 1.0)
	out_char = out_char.normalized()
	var x_char := along_char.cross(out_char).normalized()
	var z_char := x_char.cross(along_char).normalized()
	var limb_char_basis := Basis(x_char, along_char, z_char)
	var char_offset := along_char * (limb_len * frac) + out_char * surface_radius
	return Transform3D(align_p * limb_char_basis, align_p * char_offset)

func _get_anatomy_metrics() -> Dictionary:
	var is_vault := _external_model_loaded and is_vault_model_key(_external_model_key)
	var is_quat := _external_model_loaded and not is_vault and skeleton != null and skeleton.find_bone("pelvis") >= 0
	var is_fem := (_current_body_type == "female")
	var back_pad := 0.018 if _current_outfit_id in ["Knight", "Wizard"] else 0.0
	if is_vault:
		var is_scaled_vm := _external_model_key in [
			"char_vm_blacksmith_npc",
			"char_vm_forest_elf",
			"char_vm_golden_oracle",
			"char_vm_straw_hat_farmer"
		]
		return {
			"crown_y": 0.275 if not is_scaled_vm else 0.285,
			"ear": Vector3(0.095 if not is_scaled_vm else 0.100, 0.122, 0.022),
			"horn_root": Vector3(0.056, 0.215, -0.022),
			"cheek": Vector3(0.052, 0.095, -0.098),
			"chin": Vector3(0.0, -0.012, -0.072),
			"wing_root": Vector3(0.080, 0.145, 0.112),
			"back_z": 0.118,
			"chest_y_mid": 0.09,
			"forearm_r": 0.042,
			"upper_arm_r": 0.054,
			"is_female": is_fem,
			"is_vault": true
		}
	if is_quat:
		if is_fem:
			return {
				"crown_y": 0.217,
				"ear": Vector3(0.082, 0.095, 0.024),
				"horn_root": Vector3(0.052, 0.174, -0.016),
				"cheek": Vector3(0.048, 0.076, -0.076),
				"chin": Vector3(0.0, -0.046, -0.054),
				"wing_root": Vector3(0.072, 0.082, 0.106 + back_pad),
				"back_z": 0.112 + back_pad,
				"chest_y_mid": 0.02,
				"forearm_r": 0.036,
				"upper_arm_r": 0.048,
				"is_female": true,
				"is_vault": false
			}
		return {
			"crown_y": 0.210,
			"ear": Vector3(0.084, 0.092, 0.010),
			"horn_root": Vector3(0.055, 0.172, -0.018),
			"cheek": Vector3(0.052, 0.074, -0.086),
			"chin": Vector3(0.0, -0.052, -0.064),
			"wing_root": Vector3(0.086, 0.085, 0.118 + back_pad),
			"back_z": 0.128 + back_pad,
			"chest_y_mid": 0.02,
			"forearm_r": 0.042,
			"upper_arm_r": 0.056,
			"is_female": false,
			"is_vault": false
		}
	return {
		"crown_y": 0.245,
		"ear": Vector3(0.086, 0.088, 0.012),
		"horn_root": Vector3(0.056, 0.195, -0.020),
		"cheek": Vector3(0.050, 0.075, -0.070),
		"chin": Vector3(0.0, -0.018, -0.056),
		"wing_root": Vector3(0.084, 0.085, 0.112),
		"back_z": 0.122,
		"chest_y_mid": 0.02,
		"forearm_r": 0.042,
		"upper_arm_r": 0.054,
		"is_female": is_fem,
		"is_vault": false
	}

func resolve_finger_chains() -> Dictionary:
	var result: Dictionary = {"left": [], "right": []}
	if skeleton == null or not is_instance_valid(skeleton):
		return result
	var left_names: Array[String] = [
		"index_01_l", "index_02_l", "index_03_l",
		"middle_01_l", "middle_02_l", "middle_03_l",
		"ring_01_l", "ring_02_l", "ring_03_l",
		"pinky_01_l", "pinky_02_l", "pinky_03_l",
		"thumb_01_l", "thumb_02_l",
		"fingers.L", "thumb.L", "Fingers.L", "Thumb.L"
	]
	var right_names: Array[String] = [
		"index_01_r", "index_02_r", "index_03_r",
		"middle_01_r", "middle_02_r", "middle_03_r",
		"ring_01_r", "ring_02_r", "ring_03_r",
		"pinky_01_r", "pinky_02_r", "pinky_03_r",
		"thumb_01_r", "thumb_02_r",
		"fingers.R", "thumb.R", "Fingers.R", "Thumb.R"
	]
	var l_arr: Array[int] = []
	for bn in left_names:
		var bi := skeleton.find_bone(bn)
		if bi >= 0 and not l_arr.has(bi):
			l_arr.append(bi)
	var r_arr: Array[int] = []
	for bn in right_names:
		var bi := skeleton.find_bone(bn)
		if bi >= 0 and not r_arr.has(bi):
			r_arr.append(bi)
	result["left"] = l_arr
	result["right"] = r_arr
	return result

func set_head_visible_for_vr(vis: bool) -> void:
	_vr_head_hidden = not vis
	if hair_root != null and is_instance_valid(hair_root):
		hair_root.visible = vis and (not _external_model_loaded)
	if headgear_root != null and is_instance_valid(headgear_root):
		headgear_root.visible = vis
	if facial_feature_root != null and is_instance_valid(facial_feature_root):
		facial_feature_root.visible = vis
	if race_traits_root != null and is_instance_valid(race_traits_root):
		race_traits_root.visible = vis
	if vis:
		for hmi in _vr_hidden_head_meshes:
			if hmi != null and is_instance_valid(hmi):
				hmi.visible = true
		_vr_hidden_head_meshes.clear()
		if skeleton != null and is_instance_valid(skeleton):
			var h_idx := resolve_bone_index("Head")
			if h_idx >= 0:
				var hs: Vector3 = _face_sculpt_cfg.get("head_scale", Vector3.ONE) as Vector3
				skeleton.set_bone_pose_scale(h_idx, Vector3(clampf(hs.x, 0.88, 1.14), clampf(hs.y, 0.90, 1.12), clampf(hs.z, 0.90, 1.10)))
	else:
		_vr_hidden_head_meshes.clear()
		for emi in _external_meshes:
			if emi == null or not is_instance_valid(emi):
				continue
			var nl := String(emi.name).to_lower()
			if nl.contains("head") or nl.contains("hair") or nl.contains("brow") or nl.contains("eye") or nl.contains("face") or nl.contains("beard") or nl.contains("hat") or nl.contains("crown") or nl.contains("helm") or nl.contains("mask"):
				if emi.visible:
					emi.visible = false
					_vr_hidden_head_meshes.append(emi)
		if skeleton != null and is_instance_valid(skeleton):
			var h_idx := resolve_bone_index("Head")
			if h_idx >= 0:
				skeleton.set_bone_pose_scale(h_idx, Vector3(0.001, 0.001, 0.001))

func update_race_trait_animations(delta: float, anim_time: float, is_airborne_flap: bool, reduced_motion: bool = false) -> void:
	if _wing_anim_entries.is_empty():
		return
	var amp_deg := 0.0 if reduced_motion else (18.0 if is_airborne_flap else 4.5)
	var freq := 6.5 if is_airborne_flap else 1.5
	var flap := sin(anim_time * freq) * deg_to_rad(amp_deg)
	var _unused_d := delta
	for entry in _wing_anim_entries:
		var wn: Node3D = entry.get("node", null) as Node3D
		if wn == null or not is_instance_valid(wn):
			continue
		var side := float(entry.get("side", 1.0))
		var base_b: Basis = entry.get("base_basis", wn.basis) as Basis
		var delta_b := Basis(Vector3.UP, side * flap)
		wn.basis = base_b * delta_b

## Moves a BoneAttachment3D to another skeleton without stale bindings (F2).
## Leaving the tree unbinds `skeleton_updated` from the old skeleton; the bone index is cleared
## while detached (no skeleton => no warning) so the attachment re-resolves `bone_name` against the
## new skeleton exactly once on enter-tree. Stale indices from a 35-bone imported rig used to hit
## the 22-bone procedural skeleton and spam connect/disconnect + out-of-bounds errors.
func _reparent_attachment(att: BoneAttachment3D, target_skel: Skeleton3D, target_bone: String) -> void:
	if att == null or target_skel == null:
		return
	if att.get_parent():
		att.get_parent().remove_child(att)
	if att.use_external_skeleton:
		att.use_external_skeleton = false
	att.bone_idx = -1
	att.bone_name = target_bone
	target_skel.add_child(att)


func _rebind_attachments_to_skeleton(target_skel: Skeleton3D) -> void:
	for att in _get_all_bone_attachments():
		var canonical: String = String(_att_canonical_bones.get(att, att.bone_name))
		var resolved_idx := resolve_bone_index(canonical)
		var resolved_name := resolve_bone_name(canonical)
		# Already bound to the right bone on the right skeleton: leave the signal binding alone.
		if att.get_parent() == target_skel and resolved_idx >= 0 and att.bone_idx == resolved_idx:
			continue
		_reparent_attachment(att, target_skel, resolved_name if resolved_idx >= 0 else canonical)
	var head_align := _get_char_space_alignment("Head")
	for hroot in [hair_root, headgear_root, facial_feature_root, race_traits_root]:
		if hroot and is_instance_valid(hroot):
			hroot.basis = head_align
	if weapon_root and is_instance_valid(weapon_root):
		if _external_model_loaded:
			var align_basis := _get_char_space_alignment("RightHand")
			weapon_root.basis = align_basis
			# Shift from wrist bone origin into the palm grip in character-aligned space.
			weapon_root.position = align_basis * Vector3(0.0, -0.02, -0.05)
		else:
			weapon_root.basis = Basis.IDENTITY
			weapon_root.position = Vector3(0.0, -0.02, -0.03)

func _build_skeleton_and_skin() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)

	# 22-bone hierarchy with identity rest basis so binds & local rotations are exact.
	# Soles align cleanly at y = 0.0: 0.94 - 0.04 - 0.43 - 0.40 - 0.07 = 0.00
	var bone_defs: Array[Array] = [
		["Root", -1, Vector3(0.0, 0.0, 0.0)],
		["Hips", 0, Vector3(0.0, 0.94, 0.0)],
		["Spine", 1, Vector3(0.0, 0.12, 0.0)],
		["Chest", 2, Vector3(0.0, 0.22, 0.0)],
		["Neck", 3, Vector3(0.0, 0.22, 0.0)],
		["Head", 4, Vector3(0.0, 0.10, 0.0)],
		["LeftShoulder", 3, Vector3(-0.07, 0.16, 0.0)],
		["LeftUpperArm", 6, Vector3(-0.14, -0.02, 0.0)],
		["LeftLowerArm", 7, Vector3(0.0, -0.28, 0.0)],
		["LeftHand", 8, Vector3(0.0, -0.26, 0.0)],
		["RightShoulder", 3, Vector3(0.07, 0.16, 0.0)],
		["RightUpperArm", 10, Vector3(0.14, -0.02, 0.0)],
		["RightLowerArm", 11, Vector3(0.0, -0.28, 0.0)],
		["RightHand", 12, Vector3(0.0, -0.26, 0.0)],
		["LeftUpperLeg", 1, Vector3(-0.105, -0.04, 0.0)],
		["LeftLowerLeg", 14, Vector3(0.0, -0.43, 0.0)],
		["LeftFoot", 15, Vector3(0.0, -0.40, 0.0)],
		["LeftToes", 16, Vector3(0.0, -0.07, -0.12)],
		["RightUpperLeg", 1, Vector3(0.105, -0.04, 0.0)],
		["RightLowerLeg", 18, Vector3(0.0, -0.43, 0.0)],
		["RightFoot", 19, Vector3(0.0, -0.40, 0.0)],
		["RightToes", 20, Vector3(0.0, -0.07, -0.12)]
	]

	for bd in bone_defs:
		var idx := skeleton.add_bone(String(bd[0]))
		skeleton.set_bone_parent(idx, int(bd[1]))
		skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, bd[2] as Vector3))
		skeleton.set_bone_pose_position(idx, bd[2] as Vector3)
		skeleton.set_bone_pose_rotation(idx, Quaternion.IDENTITY)
		skeleton.set_bone_pose_scale(idx, Vector3.ONE)

	skin = Skin.new()
	for i in range(skeleton.get_bone_count()):
		var inv_bind := skeleton.get_bone_global_rest(i).affine_inverse()
		skin.add_bind(i, inv_bind)

func _make_attachment(att_name: String, bone_name: String) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.name = att_name
	_att_canonical_bones[att] = bone_name
	# Parent first, then set bone_name once: binding happens a single time against this skeleton.
	skeleton.add_child(att)
	att.bone_name = bone_name
	return att

func _build_bone_attachments() -> void:
	attach_head = _make_attachment("AttachHead", "Head")
	attach_chest = _make_attachment("AttachChest", "Chest")
	attach_hips = _make_attachment("AttachHips", "Hips")
	attach_left_hand = _make_attachment("AttachLeftHand", "LeftHand")
	attach_right_hand = _make_attachment("AttachRightHand", "RightHand")
	attach_left_upper_arm = _make_attachment("AttachLeftUpperArm", "LeftUpperArm")
	attach_right_upper_arm = _make_attachment("AttachRightUpperArm", "RightUpperArm")
	attach_left_arm = _make_attachment("AttachLeftLowerArm", "LeftLowerArm")
	attach_right_arm = _make_attachment("AttachRightLowerArm", "RightLowerArm")

	hair_root = Node3D.new()
	hair_root.name = "HairRoot"
	attach_head.add_child(hair_root)

	headgear_root = Node3D.new()
	headgear_root.name = "HeadgearRoot"
	attach_head.add_child(headgear_root)

	facial_feature_root = Node3D.new()
	facial_feature_root.name = "FacialFeatureRoot"
	attach_head.add_child(facial_feature_root)

	race_traits_root = Node3D.new()
	race_traits_root.name = "RaceTraitsRoot"
	attach_head.add_child(race_traits_root)

	weapon_root = Node3D.new()
	weapon_root.name = "WeaponRoot"
	weapon_root.position = Vector3(0.0, -0.02, -0.03)
	attach_right_hand.add_child(weapon_root)

func _build_skinned_body_mesh() -> void:
	var mesh := ArrayMesh.new()
	# Surface order MUST match SURF_* constants (0..8)
	_build_surf_skin(mesh)       # 0: Head, Neck, Ears, Hands
	_build_surf_arms_upper(mesh) # 1: Deltoid & Upper Arm sleeves
	_build_surf_arms_lower(mesh) # 2: Forearm bracers
	_build_surf_torso(mesh)      # 3: Pelvis/Tassets, Waist, Ribcage, Pecs, Shoulders
	_build_surf_legs(mesh)       # 4: Thighs, Knees, Upper Calves
	_build_surf_boots(mesh)      # 5: Shin guards, Ankles, Feet, Toes
	_build_surf_harness(mesh)    # 6: Bandolier, Belt, Buckle, Shoulder Pauldron
	_build_surf_eyes(mesh)       # 7 & 8: Sclera & Irises

	body_mesh_instance = MeshInstance3D.new()
	body_mesh_instance.name = "SkinnedBodyMesh"
	body_mesh_instance.mesh = mesh
	body_mesh_instance.skin = skin
	body_mesh_instance.skeleton = NodePath("..")
	body_mesh_instance.extra_cull_margin = 1.5
	skeleton.add_child(body_mesh_instance)

func _b_idx(bname: String) -> int:
	return BONE_NAMES.find(bname)

## Helper: create a ring descriptor with anatomical radii and up to 4 normalized bone weights.
static func _ring(
	center: Vector3,
	rx: float,
	rz_f: float,
	rz_b: float,
	weights: Array,
	sculpt_fn: Callable = Callable()
) -> Dictionary:
	return {
		"center": center,
		"rx": rx,
		"rz_f": rz_f,
		"rz_b": rz_b,
		"weights": weights,
		"sculpt": sculpt_fn
	}

## Hermite smoothstep for seamless joint falloff across rings
static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Pack arbitrary [(bone_idx, weight), ...] into exactly 4 bones and 4 normalized weights summing to 1.0.
static func _pack_weights(pairs: Array) -> Dictionary:
	var sorted := pairs.duplicate()
	sorted.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var b_arr := [0, 0, 0, 0]
	var w_arr := [0.0, 0.0, 0.0, 0.0]
	var total := 0.0
	for k in range(mini(4, sorted.size())):
		var bi := maxi(0, int(sorted[k][0]))
		var wi := maxf(0.0, float(sorted[k][1]))
		b_arr[k] = bi
		w_arr[k] = wi
		total += wi
	if total <= 0.00001:
		w_arr[0] = 1.0
	else:
		for k in range(4):
			w_arr[k] /= total
	return {"b": b_arr, "w": w_arr}

## Lofts a closed-ring anatomical tube into `mesh` with smooth seam-free normals & vertex skinning.
## Axis modes: "Y" (vertical torso/limbs/head), "Z" (horizontal feet/shoes).
func _add_loft_surface(
	mesh: ArrayMesh,
	rings: Array,
	segments: int = 16,
	axis_mode: String = "Y",
	cap_bottom: bool = false,
	cap_top: bool = false,
	append_to_existing: Dictionary = {}
) -> Dictionary:
	var verts: PackedVector3Array = append_to_existing.get("verts", PackedVector3Array())
	var norms: PackedVector3Array = append_to_existing.get("norms", PackedVector3Array())
	var uvs: PackedVector2Array = append_to_existing.get("uvs", PackedVector2Array())
	var bones: PackedInt32Array = append_to_existing.get("bones", PackedInt32Array())
	var weights: PackedFloat32Array = append_to_existing.get("weights", PackedFloat32Array())
	var indices: PackedInt32Array = append_to_existing.get("indices", PackedInt32Array())

	var base_v := verts.size()
	var stride := segments + 1
	var r_count := rings.size()

	for r in range(r_count):
		var rg: Dictionary = rings[r]
		var c: Vector3 = rg["center"]
		var rx: float = float(rg["rx"])
		var rz_f: float = float(rg["rz_f"])
		var rz_b: float = float(rg["rz_b"])
		var pw := _pack_weights(rg["weights"])
		var b4: Array = pw["b"]
		var w4: Array = pw["w"]
		var sculpt: Callable = rg["sculpt"]
		var v_coord := float(r) / maxf(1.0, float(r_count - 1))

		for s in range(stride):
			var ang := (float(s) / float(segments)) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var pos: Vector3
			if axis_mode == "Z":
				# Cross-section in XY plane (for horizontal foot/boot)
				var ry := rz_f if sa >= 0.0 else rz_b # top vs sole
				pos = Vector3(c.x + ca * rx, c.y + sa * ry, c.z)
			else:
				# Cross-section in XZ plane (-Z is front!)
				var rz := rz_f if sa < 0.0 else rz_b
				pos = Vector3(c.x + ca * rx, c.y, c.z + sa * rz)

			if sculpt.is_valid():
				pos = sculpt.call(pos, ang, r)

			verts.append(pos)
			norms.append(Vector3.ZERO)
			uvs.append(Vector2(float(s) / float(segments), v_coord))
			for k in range(4):
				bones.append(int(b4[k]))
				weights.append(float(w4[k]))

	# Determine outward winding from the middle ring so front faces always point outward
	var flip_winding := false
	if r_count >= 2 and segments >= 4:
		var mid_r := r_count / 2
		var c_mid: Vector3 = rings[mid_r]["center"]
		var i00 := base_v + mid_r * stride
		var i10 := base_v + (mid_r + 1) * stride
		var i01 := i00 + 1
		if i10 < verts.size() and i01 < verts.size():
			var tri_n := (verts[i01] - verts[i00]).cross(verts[i10] - verts[i00])
			var radial := verts[i00] - c_mid
			if tri_n.dot(radial) < 0.0:
				flip_winding = true

	var new_tris: Array[int] = []
	for r in range(r_count - 1):
		for s in range(segments):
			var i00 := base_v + r * stride + s
			var i10 := base_v + (r + 1) * stride + s
			var i01 := i00 + 1
			var i11 := i10 + 1
			if not flip_winding:
				new_tris.append_array([i00, i10, i11, i00, i11, i01])
			else:
				new_tris.append_array([i00, i11, i10, i00, i01, i11])

	if cap_bottom and r_count >= 1:
		var b_rg: Dictionary = rings[0]
		var b_pw := _pack_weights(b_rg["weights"])
		var center_pos := Vector3.ZERO
		for s in range(segments):
			center_pos += verts[base_v + s]
		center_pos /= float(segments)
		var cap_idx := verts.size()
		verts.append(center_pos)
		norms.append(Vector3.ZERO)
		uvs.append(Vector2(0.5, 0.0))
		for k in range(4):
			bones.append(int(b_pw["b"][k]))
			weights.append(float(b_pw["w"][k]))
		for s in range(segments):
			var i0 := base_v + s
			var i1 := base_v + s + 1
			if not flip_winding:
				new_tris.append_array([cap_idx, i0, i1])
			else:
				new_tris.append_array([cap_idx, i1, i0])

	if cap_top and r_count >= 1:
		var t_rg: Dictionary = rings[r_count - 1]
		var t_pw := _pack_weights(t_rg["weights"])
		var top_base := base_v + (r_count - 1) * stride
		var center_pos := Vector3.ZERO
		for s in range(segments):
			center_pos += verts[top_base + s]
		center_pos /= float(segments)
		var cap_idx := verts.size()
		verts.append(center_pos)
		norms.append(Vector3.ZERO)
		uvs.append(Vector2(0.5, 1.0))
		for k in range(4):
			bones.append(int(t_pw["b"][k]))
			weights.append(float(t_pw["w"][k]))
		for s in range(segments):
			var i0 := top_base + s
			var i1 := top_base + s + 1
			if not flip_winding:
				new_tris.append_array([cap_idx, i1, i0])
			else:
				new_tris.append_array([cap_idx, i0, i1])

	# Accumulate smooth area-weighted vertex normals
	for t in range(0, new_tris.size(), 3):
		var ia := new_tris[t]
		var ib := new_tris[t + 1]
		var ic := new_tris[t + 2]
		indices.append(ia)
		indices.append(ib)
		indices.append(ic)
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn
		norms[ib] += fn
		norms[ic] += fn

	# Weld seam normals (s == 0 and s == segments share identical 3D positions)
	for r in range(r_count):
		var i_first := base_v + r * stride
		var i_last := i_first + segments
		var combined := norms[i_first] + norms[i_last]
		norms[i_first] = combined
		norms[i_last] = combined

	for i in range(base_v, verts.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP

	var out := {
		"verts": verts, "norms": norms, "uvs": uvs,
		"bones": bones, "weights": weights, "indices": indices
	}
	return out

func _commit_surface(mesh: ArrayMesh, data: Dictionary) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["verts"]
	arrays[Mesh.ARRAY_NORMAL] = data["norms"]
	arrays[Mesh.ARRAY_TEX_UV] = data["uvs"]
	arrays[Mesh.ARRAY_BONES] = data["bones"]
	arrays[Mesh.ARRAY_WEIGHTS] = data["weights"]
	arrays[Mesh.ARRAY_INDEX] = data["indices"]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

# --- Sculpted Anatomical Surfaces (0..8) ---

func _eval_head_surface_point(u_y: float, theta: float) -> Vector3:
	var u: float = clampf(u_y, 0.0, 1.0)
	var r_count: int = CRANIOFACIAL_RINGS.size()
	var idx0: int = 0
	var idx1: int = 0
	var ft: float = 0.0
	for i in range(r_count - 1):
		var u0: float = float(CRANIOFACIAL_RINGS[i][0])
		var u1: float = float(CRANIOFACIAL_RINGS[i + 1][0])
		if u <= u1 or i == r_count - 2:
			idx0 = i
			idx1 = i + 1
			ft = clampf((u - u0) / maxf(0.0001, u1 - u0), 0.0, 1.0)
			break
	if u > float(CRANIOFACIAL_RINGS[r_count - 1][0]):
		idx0 = r_count - 1
		idx1 = r_count - 1
		ft = 0.0

	var r0: Array = CRANIOFACIAL_RINGS[idx0]
	var r1: Array = CRANIOFACIAL_RINGS[idx1]
	var sx_r: float = lerpf(float(r0[1]), float(r1[1]), ft)
	var szf_r: float = lerpf(float(r0[2]), float(r1[2]), ft)
	var szb_r: float = lerpf(float(r0[3]), float(r1[3]), ft)
	var z_sh: float = lerpf(float(r0[4]), float(r1[4]), ft)
	var j_drop: float = lerpf(float(r0[5]), float(r1[5]), ft)

	if u > 0.992:
		var cap_t: float = clampf((u - 0.992) / 0.008, 0.0, 1.0)
		sx_r *= (1.0 - cap_t)
		szf_r *= (1.0 - cap_t)
		szb_r *= (1.0 - cap_t)

	var ca: float = cos(theta)
	var sa: float = sin(theta)
	var d_front: float = absf(wrapf(theta + PI * 0.5, -PI, PI))

	var jaw_scale: Vector3 = _face_sculpt_cfg.get("jaw_scale", Vector3(0.86, 0.65, 0.84))
	var jaw_w_mul: float = clampf(jaw_scale.x / 0.86, 0.82, 1.18)
	var jaw_d_mul: float = clampf(jaw_scale.z / 0.84, 0.90, 1.12)
	var brow_delta: float = clampf((float(_face_sculpt_cfg.get("brow_y", 1.71)) - 1.71) * 0.60, -0.012, 0.012)
	var jaw_blend: float = _smoothstep(0.04, 0.14, u) * (1.0 - _smoothstep(0.24, 0.42, u))

	var rx: float = HEAD_RX_SC * sx_r * lerpf(1.0, jaw_w_mul, jaw_blend)
	var rzf: float = HEAD_RZ_SC * szf_r * lerpf(1.0, jaw_d_mul, jaw_blend * (1.0 if sa < 0.0 else 0.35))
	var rzb: float = HEAD_RZ_SC * szb_r

	var x: float = ca * rx
	var z: float = HEAD_ZC + z_sh * HEAD_H_SC + sa * (rzf if sa < 0.0 else rzb)
	var y: float = HEAD_CHIN_Y + u * HEAD_H

	# Occipital neck/jaw lift at back while preserving crisp front anime chin
	if sa > 0.0 and u < 0.30:
		var occ_u: float = 1.0 - _smoothstep(0.04, 0.28, u)
		var occ_lift: float = _smoothstep(0.0, 0.65, sa) * occ_u
		y += 0.020 * HEAD_H_SC * occ_lift
	if sa < -0.15 and j_drop > 0.0:
		var f_w: float = exp(-pow(d_front / 0.52, 2.0))
		z -= j_drop * HEAD_H_SC * f_w
		y -= 0.0045 * HEAD_H_SC * f_w * (-sa)

	# Smooth facial planes: cheekbones, recessed orbital pockets, brow overhang, nose bridge/tip, lip cushion
	if sa < 0.0 and u >= 0.08 and u <= 0.78:
		var cheek_front: float = exp(-pow((d_front - 0.52) / 0.36, 2.0))
		var cheek_u: float = _smoothstep(0.15, 0.38, u) * (1.0 - _smoothstep(0.48, 0.68, u))
		z -= 0.0048 * HEAD_H_SC * cheek_front * cheek_u

		# Deepened orbital socket cavity so eyeballs nest cleanly behind brow/cheek rim
		var orb_y: float = exp(-pow((u - 0.455) / 0.095, 2.0))
		var orb_x: float = exp(-pow((d_front - 0.42) / 0.21, 2.0))
		z += 0.0145 * HEAD_H_SC * orb_y * orb_x

		# Brow ridge overhang above orbital socket
		var brow_u: float = exp(-pow((u - (0.58 + brow_delta)) / 0.065, 2.0))
		var brow_x: float = exp(-pow(d_front / 0.62, 2.0))
		z -= 0.0055 * HEAD_H_SC * brow_u * brow_x

		# Upturned anime nose bridge & tip
		if d_front < 0.28:
			var nose_u: float = _smoothstep(0.255, 0.30, u) * (1.0 - _smoothstep(0.35, 0.57, u))
			var nose_c: float = exp(-pow(d_front / 0.125, 2.0))
			var nose_tip: float = 1.0 + 0.42 * exp(-pow((u - 0.305) / 0.045, 2.0))
			z -= 0.0122 * HEAD_H_SC * nose_u * nose_c * nose_tip

		# Lip cushion & chin mentolabial sulcus
		var lip_u: float = exp(-pow((u - 0.195) / 0.055, 2.0)) * exp(-pow(d_front / 0.20, 2.0))
		z -= 0.0034 * HEAD_H_SC * lip_u
		var ment_u: float = exp(-pow((u - 0.140) / 0.032, 2.0)) * exp(-pow(d_front / 0.16, 2.0))
		z += 0.0018 * HEAD_H_SC * ment_u

	return Vector3(x, y, z)

func _eval_head_ring_center(u_y: float) -> Vector3:
	var p_r: Vector3 = _eval_head_surface_point(u_y, 0.0)
	var p_l: Vector3 = _eval_head_surface_point(u_y, PI)
	var p_f: Vector3 = _eval_head_surface_point(u_y, -PI * 0.5)
	var p_b: Vector3 = _eval_head_surface_point(u_y, PI * 0.5)
	return Vector3((p_r.x + p_l.x) * 0.5, HEAD_CHIN_Y + clampf(u_y, 0.0, 1.0) * HEAD_H, (p_f.z + p_b.z) * 0.5)

func _eval_head_outward_point(u_y: float, theta: float, radial_offset: float, crown_lift: float = 0.0) -> Vector3:
	var u: float = clampf(u_y, 0.0, 1.0)
	var surf: Vector3 = _eval_head_surface_point(u, theta)
	var ctr: Vector3 = _eval_head_ring_center(u)
	var dir_xz := Vector2(surf.x - ctr.x, surf.z - ctr.z)
	if dir_xz.length_squared() > 1e-8:
		dir_xz = dir_xz.normalized()
	else:
		dir_xz = Vector2(cos(theta), sin(theta))
	var out := Vector3(surf.x + dir_xz.x * radial_offset, surf.y + crown_lift, surf.z + dir_xz.y * radial_offset)
	if u >= 0.92:
		out.y = maxf(out.y, surf.y + maxf(crown_lift, radial_offset * _smoothstep(0.90, 0.99, u)))
	return out

func _clamp_to_head_clearance(world_pt: Vector3, min_radial_gap: float = 0.006, min_crown_y: float = 1.855) -> Vector3:
	var pt := world_pt
	if pt.y > HEAD_CROWN_Y + 0.0005:
		return pt
	if pt.y >= HEAD_CROWN_Y - 0.002 and Vector2(pt.x, pt.z - HEAD_ZC).length() < 0.055:
		pt.y = maxf(pt.y, min_crown_y)
		return pt
	if pt.y < 1.52:
		return pt

	var u_mid: float = clampf((pt.y - HEAD_CHIN_Y) / HEAD_H, 0.0, 0.992)
	var ctr: Vector3 = _eval_head_ring_center(u_mid)
	var delta_xz := Vector2(pt.x - ctr.x, pt.z - ctr.z)
	var cur_r: float = delta_xz.length()
	if cur_r < 0.006:
		if u_mid >= 0.88:
			pt.y = maxf(pt.y, min_crown_y)
		return pt
	var theta: float = atan2(delta_xz.y, delta_xz.x)
	var max_surf_r: float = 0.0
	for du in [-0.018, 0.0, 0.018]:
		var uu: float = clampf(u_mid + du, 0.0, 0.992)
		var sp: Vector3 = _eval_head_surface_point(uu, theta)
		var sc: Vector3 = _eval_head_ring_center(uu)
		max_surf_r = maxf(max_surf_r, Vector2(sp.x - sc.x, sp.z - sc.z).length())
	var req_r: float = max_surf_r + min_radial_gap
	if cur_r < req_r:
		var dir_xz: Vector2 = delta_xz / cur_r
		pt.x = ctr.x + dir_xz.x * req_r
		pt.z = ctr.z + dir_xz.y * req_r
	if u_mid >= 0.94:
		var crown_surf: Vector3 = _eval_head_surface_point(u_mid, theta)
		pt.y = maxf(pt.y, maxf(min_crown_y, crown_surf.y + min_radial_gap))
	return pt

func _build_surf_skin(mesh: ArrayMesh) -> void:
	var b_chest := _b_idx("Chest")
	var b_neck := _b_idx("Neck")
	var b_head := _b_idx("Head")

	var head_rings: Array = [
		_ring(Vector3(0.0, 1.460, 0.008), 0.074, 0.068, 0.072, [[b_chest, 0.55], [b_neck, 0.45]]),
		_ring(Vector3(0.0, 1.522, 0.006), 0.058, 0.056, 0.060, [[b_neck, 0.85], [b_chest, 0.15]])
	]
	for i_head in range(CRANIOFACIAL_RINGS.size()):
		var u_y: float = float(CRANIOFACIAL_RINGS[i_head][0])
		var w_head: float = 1.0
		var w_neck: float = 0.0
		if i_head == 0:
			w_head = 0.45
			w_neck = 0.55
		elif i_head == 1:
			w_head = 0.72
			w_neck = 0.28
		elif i_head == 2:
			w_head = 0.90
			w_neck = 0.10
		var weights: Array = [[b_head, 1.0]] if w_neck <= 0.0 else [[b_head, w_head], [b_neck, w_neck]]
		var sculpt_u := func(_pos: Vector3, ang: float, _r_idx: int) -> Vector3:
			return _eval_head_surface_point(u_y, ang)
		head_rings.append(_ring(Vector3(0.0, HEAD_CHIN_Y + u_y * HEAD_H, HEAD_ZC), 0.06, 0.06, 0.06, weights, sculpt_u))

	var data := _add_loft_surface(mesh, head_rings, 24, "Y", false, true)

	# Ears sculpted flush to Head sides
	for side in [-1.0, 1.0]:
		var ear_rings := [
			_ring(Vector3(side * 0.092, 1.662, 0.012), 0.012, 0.019, 0.021, [[b_head, 1.0]]),
			_ring(Vector3(side * 0.105, 1.688, 0.016), 0.011, 0.018, 0.021, [[b_head, 1.0]]),
			_ring(Vector3(side * 0.102, 1.716, 0.018), 0.007, 0.012, 0.015, [[b_head, 1.0]])
		]
		data = _add_loft_surface(mesh, ear_rings, 10, "Y", true, true, data)

	# Hands (Left & Right) connected cleanly to LowerArm -> Hand
	for side_cfg in [[-1.0, "LeftLowerArm", "LeftHand"], [1.0, "RightLowerArm", "RightHand"]]:
		var sx: float = float(side_cfg[0]) * 0.21
		var b_la := _b_idx(String(side_cfg[1]))
		var b_hd := _b_idx(String(side_cfg[2]))
		var hand_rings := [
			_ring(Vector3(sx, 0.885, 0.0), 0.036, 0.028, 0.028, [[b_la, 0.35], [b_hd, 0.65]]),
			_ring(Vector3(sx, 0.85, -0.008), 0.044, 0.032, 0.028, [[b_hd, 1.0]]),
			_ring(Vector3(sx, 0.80, -0.015), 0.040, 0.026, 0.024, [[b_hd, 1.0]]),
			_ring(Vector3(sx, 0.755, -0.018), 0.026, 0.016, 0.016, [[b_hd, 1.0]])
		]
		data = _add_loft_surface(mesh, hand_rings, 12, "Y", true, true, data)

	_commit_surface(mesh, data)

func _build_surf_arms_upper(mesh: ArrayMesh) -> void:
	var data := {}
	for side_cfg in [[-1.0, "LeftShoulder", "LeftUpperArm", "LeftLowerArm"], [1.0, "RightShoulder", "RightUpperArm", "RightLowerArm"]]:
		var side: float = float(side_cfg[0])
		var sx: float = side * 0.21
		var b_sh := _b_idx(String(side_cfg[1]))
		var b_ua := _b_idx(String(side_cfg[2]))
		var b_la := _b_idx(String(side_cfg[3]))
		var arm_rings := [
			_ring(Vector3(sx, 1.135, 0.0), 0.056, 0.056, 0.056, [[b_ua, 0.55], [b_la, 0.45]]),
			_ring(Vector3(sx, 1.21, -0.004), 0.062, 0.064, 0.060, [[b_ua, 0.90], [b_la, 0.10]]),
			_ring(Vector3(sx, 1.29, -0.005), 0.068, 0.072, 0.064, [[b_ua, 1.0]]),
			_ring(Vector3(sx, 1.37, 0.0), 0.074, 0.076, 0.072, [[b_ua, 0.88], [b_sh, 0.12]]),
			_ring(Vector3(sx - side * 0.025, 1.43, 0.0), 0.072, 0.074, 0.072, [[b_ua, 0.55], [b_sh, 0.45]]),
			_ring(Vector3(sx - side * 0.065, 1.445, 0.0), 0.052, 0.062, 0.062, [[b_sh, 0.90], [b_ua, 0.10]])
		]
		data = _add_loft_surface(mesh, arm_rings, 14, "Y", false, true, data)
	_commit_surface(mesh, data)

func _build_surf_arms_lower(mesh: ArrayMesh) -> void:
	var data := {}
	for side_cfg in [[-1.0, "LeftUpperArm", "LeftLowerArm", "LeftHand"], [1.0, "RightUpperArm", "RightLowerArm", "RightHand"]]:
		var sx: float = float(side_cfg[0]) * 0.21
		var b_ua := _b_idx(String(side_cfg[1]))
		var b_la := _b_idx(String(side_cfg[2]))
		var b_hd := _b_idx(String(side_cfg[3]))
		var fore_rings := [
			_ring(Vector3(sx, 0.885, 0.0), 0.042, 0.036, 0.036, [[b_la, 0.65], [b_hd, 0.35]]),
			_ring(Vector3(sx, 0.96, -0.004), 0.049, 0.046, 0.046, [[b_la, 1.0]]),
			_ring(Vector3(sx, 1.05, -0.005), 0.057, 0.056, 0.054, [[b_la, 1.0]]),
			_ring(Vector3(sx, 1.135, 0.0), 0.057, 0.057, 0.057, [[b_la, 0.55], [b_ua, 0.45]])
		]
		data = _add_loft_surface(mesh, fore_rings, 14, "Y", false, false, data)
	_commit_surface(mesh, data)

func _build_surf_torso(mesh: ArrayMesh) -> void:
	var b_hips := _b_idx("Hips")
	var b_spine := _b_idx("Spine")
	var b_chest := _b_idx("Chest")
	var b_neck := _b_idx("Neck")
	var b_lsh := _b_idx("LeftShoulder")
	var b_rsh := _b_idx("RightShoulder")

	# Anatomical torso sculpting: sternal groove & pectoral swell in front, spine groove & lats in back
	var chest_sculpt := func(pos: Vector3, ang: float, r_idx: int) -> Vector3:
		var sa := sin(ang)
		var ca := cos(ang)
		if r_idx >= 5 and r_idx <= 7:
			# Front pectorals (sa < 0) with sternal cleavage
			if sa < -0.25:
				var center_dip := exp(-pow(pos.x / 0.045, 2.0)) * 0.016
				var pec_bulge := exp(-pow((absf(pos.x) - 0.105) / 0.065, 2.0)) * 0.022
				pos.z -= (pec_bulge - center_dip) * (-sa)
			# Back latissimus & spine groove (sa > 0.25)
			elif sa > 0.25:
				var spine_dip := exp(-pow(pos.x / 0.035, 2.0)) * 0.015
				pos.z -= spine_dip * sa
		if r_idx == 8:
			# Slight trapezius slope toward neck
			pos.y += 0.018 * maxf(0.0, 1.0 - absf(ca) * 1.15)
		return pos

	var torso_rings: Array = [
		# Skirt / Coat hem & pelvis base (smoothly bridged to Hips)
		_ring(Vector3(0.0, 0.72, 0.005), 0.225, 0.145, 0.165, [[b_hips, 1.0]]),
		_ring(Vector3(0.0, 0.84, 0.005), 0.198, 0.128, 0.148, [[b_hips, 1.0]]),
		_ring(Vector3(0.0, 0.94, 0.005), 0.185, 0.122, 0.136, [[b_hips, 0.85], [b_spine, 0.15]]),
		# Tapered athletic waist (Spine)
		_ring(Vector3(0.0, 1.04, 0.0), 0.172, 0.118, 0.126, [[b_spine, 0.68], [b_hips, 0.20], [b_chest, 0.12]]),
		_ring(Vector3(0.0, 1.16, -0.005), 0.188, 0.132, 0.132, [[b_spine, 0.45], [b_chest, 0.55]]),
		# Lower ribcage & sternum (Chest)
		_ring(Vector3(0.0, 1.27, -0.010), 0.215, 0.148, 0.140, [[b_chest, 0.85], [b_spine, 0.15]], chest_sculpt),
		# Broad athletic pectoral/lat plane
		_ring(Vector3(0.0, 1.37, -0.008), 0.236, 0.156, 0.145, [[b_chest, 0.92], [b_lsh, 0.04], [b_rsh, 0.04]], chest_sculpt),
		# Upper chest / clavicle shelf
		_ring(Vector3(0.0, 1.44, 0.0), 0.205, 0.128, 0.124, [[b_chest, 0.80], [b_lsh, 0.10], [b_rsh, 0.10]], chest_sculpt),
		# Collar opening around neck base
		_ring(Vector3(0.0, 1.48, 0.005), 0.095, 0.088, 0.092, [[b_chest, 0.65], [b_neck, 0.35]], chest_sculpt)
	]
	var data := _add_loft_surface(mesh, torso_rings, 20, "Y", false, true)
	_commit_surface(mesh, data)

func _build_surf_legs(mesh: ArrayMesh) -> void:
	var b_hips := _b_idx("Hips")
	var data := {}
	for side_cfg in [[-1.0, "LeftUpperLeg", "LeftLowerLeg"], [1.0, "RightUpperLeg", "RightLowerLeg"]]:
		var sx: float = float(side_cfg[0]) * 0.105
		var b_ul := _b_idx(String(side_cfg[1]))
		var b_ll := _b_idx(String(side_cfg[2]))
		# Continuous thigh -> knee -> upper calf (down to y = 0.22 where boots start)
		var leg_rings := [
			_ring(Vector3(sx, 0.22, 0.005), 0.062, 0.060, 0.066, [[b_ll, 1.0]]),
			_ring(Vector3(sx, 0.33, 0.010), 0.072, 0.064, 0.082, [[b_ll, 1.0]]), # Gastrocnemius calf muscle
			_ring(Vector3(sx, 0.43, -0.005), 0.070, 0.074, 0.068, [[b_ll, 0.72], [b_ul, 0.28]]),
			_ring(Vector3(sx, 0.49, -0.008), 0.072, 0.076, 0.070, [[b_ll, 0.45], [b_ul, 0.55]]), # Patella / knee joint
			_ring(Vector3(sx, 0.59, -0.004), 0.084, 0.088, 0.082, [[b_ul, 0.92], [b_ll, 0.08]]), # Quad sweep
			_ring(Vector3(sx, 0.74, 0.0), 0.098, 0.102, 0.098, [[b_ul, 0.95], [b_hips, 0.05]]),
			_ring(Vector3(sx, 0.89, 0.0), 0.104, 0.106, 0.108, [[b_ul, 0.55], [b_hips, 0.45]])
		]
		data = _add_loft_surface(mesh, leg_rings, 14, "Y", false, true, data)
	_commit_surface(mesh, data)

func _build_surf_boots(mesh: ArrayMesh) -> void:
	var data := {}
	for side_cfg in [[-1.0, "LeftLowerLeg", "LeftFoot", "LeftToes"], [1.0, "RightLowerLeg", "RightFoot", "RightToes"]]:
		var sx: float = float(side_cfg[0]) * 0.105
		var b_ll := _b_idx(String(side_cfg[1]))
		var b_ft := _b_idx(String(side_cfg[2]))
		var b_to := _b_idx(String(side_cfg[3]))

		# Lower boot cuff & ankle shaft
		var cuff_rings := [
			_ring(Vector3(sx, 0.055, 0.005), 0.054, 0.056, 0.058, [[b_ft, 0.85], [b_ll, 0.15]]),
			_ring(Vector3(sx, 0.13, 0.005), 0.057, 0.058, 0.060, [[b_ll, 0.65], [b_ft, 0.35]]),
			_ring(Vector3(sx, 0.225, 0.005), 0.065, 0.063, 0.068, [[b_ll, 1.0]])
		]
		data = _add_loft_surface(mesh, cuff_rings, 14, "Y", false, true, data)

		# Sculpted horizontal boot foot from heel (+0.075) to toe box (-0.195), resting cleanly at y = 0.0
		var sole_flatten := func(pos: Vector3, _ang: float, _r_idx: int) -> Vector3:
			if pos.y < 0.0:
				pos.y = 0.0
			return pos
		var foot_rings := [
			_ring(Vector3(sx, 0.024, -0.195), 0.042, 0.022, 0.024, [[b_to, 1.0]], sole_flatten),
			_ring(Vector3(sx, 0.032, -0.135), 0.054, 0.030, 0.032, [[b_to, 0.70], [b_ft, 0.30]], sole_flatten),
			_ring(Vector3(sx, 0.042, -0.065), 0.056, 0.040, 0.042, [[b_ft, 0.82], [b_to, 0.18]], sole_flatten),
			_ring(Vector3(sx, 0.048, 0.005), 0.055, 0.046, 0.048, [[b_ft, 1.0]], sole_flatten),
			_ring(Vector3(sx, 0.046, 0.072), 0.048, 0.042, 0.046, [[b_ft, 1.0]], sole_flatten)
		]
		data = _add_loft_surface(mesh, foot_rings, 12, "Z", true, true, data)
	_commit_surface(mesh, data)

func _build_surf_harness(mesh: ArrayMesh) -> void:
	var b_hips := _b_idx("Hips")
	var b_spine := _b_idx("Spine")
	var b_chest := _b_idx("Chest")
	var b_lsh := _b_idx("LeftShoulder")

	# 1. Skinned Waist Utility Belt (follows Hips & Spine seamlessly)
	var belt_rings := [
		_ring(Vector3(0.0, 0.90, 0.005), 0.196, 0.134, 0.148, [[b_hips, 0.90], [b_spine, 0.10]]),
		_ring(Vector3(0.0, 0.96, 0.005), 0.193, 0.131, 0.144, [[b_hips, 0.75], [b_spine, 0.25]])
	]
	var data := _add_loft_surface(mesh, belt_rings, 20, "Y", true, true)

	# 2. Front Brass Belt Buckle
	var buckle_rings := [
		_ring(Vector3(0.0, 0.90, -0.138), 0.038, 0.016, 0.012, [[b_hips, 0.85], [b_spine, 0.15]]),
		_ring(Vector3(0.0, 0.96, -0.136), 0.038, 0.016, 0.012, [[b_hips, 0.80], [b_spine, 0.20]])
	]
	data = _add_loft_surface(mesh, buckle_rings, 12, "Y", true, true, data)

	# 3. Left Shoulder Armored Pauldron (skinned to LeftShoulder & Chest)
	var pauldron_rings := [
		_ring(Vector3(-0.22, 1.38, 0.0), 0.088, 0.095, 0.095, [[b_lsh, 0.85], [b_chest, 0.15]]),
		_ring(Vector3(-0.20, 1.44, 0.0), 0.092, 0.098, 0.098, [[b_lsh, 0.80], [b_chest, 0.20]]),
		_ring(Vector3(-0.16, 1.49, 0.0), 0.068, 0.082, 0.082, [[b_lsh, 0.65], [b_chest, 0.35]])
	]
	data = _add_loft_surface(mesh, pauldron_rings, 14, "Y", true, true, data)

	# 4. Cross-Body Survival Bandolier (from left shoulder to right hip, hugging torso contour)
	var strap_rings := [
		_ring(Vector3(0.16, 0.95, -0.005), 0.030, 0.132, 0.142, [[b_hips, 0.70], [b_spine, 0.30]]),
		_ring(Vector3(0.06, 1.13, -0.008), 0.032, 0.140, 0.138, [[b_spine, 0.55], [b_chest, 0.45]]),
		_ring(Vector3(-0.04, 1.30, -0.010), 0.032, 0.162, 0.148, [[b_chest, 0.90], [b_spine, 0.10]]),
		_ring(Vector3(-0.13, 1.45, -0.002), 0.030, 0.136, 0.132, [[b_chest, 0.75], [b_lsh, 0.25]])
	]
	data = _add_loft_surface(mesh, strap_rings, 10, "Y", true, true, data)

	_commit_surface(mesh, data)

func _build_sphere_surface(centers: Array[Vector3], radii: Array[float], bone_idx: int) -> Dictionary:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()

	var stacks := 8
	var slices := 12
	for s_idx in range(centers.size()):
		var c := centers[s_idx]
		var rad := radii[s_idx]
		var base := verts.size()
		for i in range(stacks + 1):
			var v := float(i) / float(stacks)
			var phi := v * PI
			for j in range(slices + 1):
				var u := float(j) / float(slices)
				var theta := u * TAU
				var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
				verts.append(c + dir * rad)
				norms.append(dir.normalized())
				uvs.append(Vector2(u, v))
				bones.append_array(PackedInt32Array([bone_idx, 0, 0, 0]))
				weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		for i in range(stacks):
			for j in range(slices):
				var a := base + i * (slices + 1) + j
				var b := a + slices + 1
				indices.append_array(PackedInt32Array([a, b + 1, a + 1, a, b, b + 1]))
	return {"verts": verts, "norms": norms, "uvs": uvs, "bones": bones, "weights": weights, "indices": indices}

func _build_surf_eyes(mesh: ArrayMesh) -> void:
	var b_head := _b_idx("Head")
	var eye_sz: float = float(_face_sculpt_cfg.get("eye_size", 0.029))
	var eye_sc: float = clampf(eye_sz / 0.029, 0.88, 1.05)
	var brow_delta: float = clampf((float(_face_sculpt_cfg.get("brow_y", 1.71)) - 1.71) * 0.45, -0.008, 0.008)
	var sclera_r: float = 0.0155 * eye_sc
	var iris_r: float = 0.0105 * eye_sc
	var eye_y: float = HEAD_CHIN_Y + 0.455 * HEAD_H + brow_delta * 0.35
	var eye_x: float = 0.0385
	var sclera_z: float = -0.0620
	var iris_z: float = -0.0685

	var sclera_centers: Array[Vector3] = [Vector3(-eye_x, eye_y, sclera_z), Vector3(eye_x, eye_y, sclera_z)]
	var sclera_radii: Array[float] = [sclera_r, sclera_r]
	_commit_surface(mesh, _build_sphere_surface(sclera_centers, sclera_radii, b_head))

	var iris_centers: Array[Vector3] = [Vector3(-eye_x, eye_y, iris_z), Vector3(eye_x, eye_y, iris_z)]
	var iris_radii: Array[float] = [iris_r, iris_r]
	_commit_surface(mesh, _build_sphere_surface(iris_centers, iris_radii, b_head))

func _rebuild_body_mesh_for_face(face: Dictionary) -> void:
	var new_jaw: Vector3 = face.get("jaw_scale", Vector3(0.86, 0.65, 0.84))
	var new_eye: float = float(face.get("eye_size", 0.029))
	var new_brow: float = float(face.get("brow_y", 1.71))
	var cur_jaw: Vector3 = _face_sculpt_cfg.get("jaw_scale", Vector3(0.86, 0.65, 0.84))
	var cur_eye: float = float(_face_sculpt_cfg.get("eye_size", 0.029))
	var cur_brow: float = float(_face_sculpt_cfg.get("brow_y", 1.71))
	if new_jaw.is_equal_approx(cur_jaw) and is_equal_approx(new_eye, cur_eye) and is_equal_approx(new_brow, cur_brow):
		return
	_face_sculpt_cfg = {
		"jaw_scale": new_jaw,
		"eye_size": new_eye,
		"brow_y": new_brow
	}
	if body_mesh_instance == null:
		return
	var mesh := ArrayMesh.new()
	_build_surf_skin(mesh)
	_build_surf_arms_upper(mesh)
	_build_surf_arms_lower(mesh)
	_build_surf_torso(mesh)
	_build_surf_legs(mesh)
	_build_surf_boots(mesh)
	_build_surf_harness(mesh)
	_build_surf_eyes(mesh)
	body_mesh_instance.mesh = mesh

func _apply_default_materials() -> void:
	set_surface_materials(_skin_color, _coat_color, _accent_color, _eye_color, false)

func set_surface_materials(skin_col: Color, coat_col: Color, accent_col: Color, eye_col: Color, armored: bool) -> void:
	if body_mesh_instance == null or body_mesh_instance.mesh == null:
		return
	var floored_skin: Color = _floor_skin_srgb(skin_col)
	var skin_mat := ShaderMaterial.new()
	skin_mat.shader = SKIN_SSS_SHADER
	skin_mat.set_shader_parameter("albedo_color", floored_skin)
	skin_mat.set_shader_parameter("roughness", 0.54)
	skin_mat.set_shader_parameter("sss_strength", 0.20)
	skin_mat.set_shader_parameter("rim_strength", 0.36)

	var sleeve_mat := make_pbr_mat(coat_col, 0.56 if armored else 0.68, 0.35, 0.28 if armored else 0.04)
	var bracer_mat := make_pbr_mat(Color(0.24, 0.16, 0.11).lerp(coat_col, 0.25), 0.72, 0.25, 0.12 if armored else 0.04)
	var torso_mat := make_pbr_mat(coat_col, 0.54 if armored else 0.66, 0.38, 0.32 if armored else 0.05)
	var leg_mat := make_pbr_mat(coat_col.darkened(0.48), 0.78, 0.20)
	var boot_mat := make_pbr_mat(Color(0.14, 0.10, 0.08), 0.72, 0.25, 0.10)
	var harness_mat := make_pbr_mat(accent_col, 0.36, 0.50, 0.45)
	var sclera_mat := make_pbr_mat(Color(0.92, 0.91, 0.88), 0.35, 0.10)
	var iris_mat := make_pbr_mat(eye_col, 0.22, 0.25, 0.0, 0.35)

	body_mesh_instance.set_surface_override_material(SURF_SKIN, skin_mat)
	body_mesh_instance.set_surface_override_material(SURF_ARMS_UPPER, sleeve_mat)
	body_mesh_instance.set_surface_override_material(SURF_ARMS_LOWER, bracer_mat)
	body_mesh_instance.set_surface_override_material(SURF_TORSO, torso_mat)
	body_mesh_instance.set_surface_override_material(SURF_LEGS, leg_mat)
	body_mesh_instance.set_surface_override_material(SURF_BOOTS, boot_mat)
	body_mesh_instance.set_surface_override_material(SURF_HARNESS, harness_mat)
	body_mesh_instance.set_surface_override_material(SURF_SCLERA, sclera_mat)
	body_mesh_instance.set_surface_override_material(SURF_IRIS, iris_mat)
	_pre_haki_mats.clear()

func apply_armament_stage(active: bool, stage: int) -> void:
	if _external_model_loaded:
		var overlay: Material = null
		if active:
			var haki_shader := ShaderMaterial.new()
			haki_shader.shader = preload("res://assets/shaders/aura_haki_rim.gdshader")
			haki_shader.set_shader_parameter("armament_strength", 0.55 + float(stage) * 0.14)
			haki_shader.set_shader_parameter("observation_strength", 0.0)
			haki_shader.set_shader_parameter("base_obsidian_color", Color(0.0706, 0.0784, 0.1020, 1.0))
			haki_shader.set_shader_parameter("rim_accent_color", Color(0.42, 0.14, 0.68) if stage < 5 else Color(0.95, 0.72, 0.22))
			overlay = haki_shader
		for m in _external_meshes:
			if m and is_instance_valid(m):
				var mn := m.name.to_lower()
				if active:
					if stage < 2 and (mn.contains("body") or mn.contains("legs") or mn.contains("feet") or mn.contains("superhero") or mn.contains("regular")):
						m.material_overlay = null
					elif stage < 4 and (mn.contains("legs") or mn.contains("feet")):
						m.material_overlay = null
					else:
						m.material_overlay = overlay
				else:
					m.material_overlay = null
		return
	if body_mesh_instance == null:
		return
	var coated_surfs: Array[int] = [SURF_ARMS_UPPER, SURF_ARMS_LOWER, SURF_TORSO, SURF_LEGS, SURF_BOOTS]
	if not active:
		for s in _pre_haki_mats.keys():
			body_mesh_instance.set_surface_override_material(int(s), _pre_haki_mats[s])
		_pre_haki_mats.clear()
		return
	if _pre_haki_mats.is_empty():
		for s in coated_surfs:
			_pre_haki_mats[s] = body_mesh_instance.get_surface_override_material(s)
	for s in _pre_haki_mats.keys():
		body_mesh_instance.set_surface_override_material(int(s), _pre_haki_mats[s])

	var haki_mat := StandardMaterial3D.new()
	haki_mat.albedo_color = Color(0.06, 0.05, 0.09)
	haki_mat.metallic = 0.88
	haki_mat.roughness = 0.22
	haki_mat.emission_enabled = true
	haki_mat.emission = Color(0.42, 0.14, 0.68) if stage < 5 else Color(0.95, 0.72, 0.22)
	haki_mat.emission_energy_multiplier = 0.6 + float(stage) * 0.22

	body_mesh_instance.set_surface_override_material(SURF_ARMS_UPPER, haki_mat)
	body_mesh_instance.set_surface_override_material(SURF_ARMS_LOWER, haki_mat)
	if stage >= 3:
		body_mesh_instance.set_surface_override_material(SURF_TORSO, haki_mat)
	if stage >= 4:
		body_mesh_instance.set_surface_override_material(SURF_LEGS, haki_mat)
		body_mesh_instance.set_surface_override_material(SURF_BOOTS, haki_mat)

func apply_appearance(cfg: Dictionary, combat: CombatAndCraftingSystem = null, aura_haki: AuraHakiSystem = null, variant_idx: int = 0) -> void:
	_dragonborn_variant = variant_idx
	var state_dict: Dictionary = cfg.get("state", {}) if cfg.get("state") is Dictionary else {}
	var has_npc_prof := not _npc_profile.is_empty()
	_skin_color = _floor_skin_srgb(Color(_npc_profile.get("skin", cfg.get("skin", Color(0.42, 0.27, 0.18))) if has_npc_prof else cfg.get("skin", Color(0.42, 0.27, 0.18))))
	_hair_color = _floor_skin_srgb(Color(_npc_profile.get("hair_color", cfg.get("hair_color", Color(0.08, 0.08, 0.10))) if has_npc_prof else cfg.get("hair_color", Color(0.08, 0.08, 0.10))))
	_eye_color = Color(_npc_profile.get("eye_color", cfg.get("eye_color", Color(0.95, 0.78, 0.28))) if has_npc_prof else cfg.get("eye_color", Color(0.95, 0.78, 0.28)))
	var hair_style: String = String(_npc_profile.get("hair_style", cfg.get("hair_style", "Victorian Swept")) if has_npc_prof else cfg.get("hair_style", "Victorian Swept"))
	var build_scale: Vector3 = cfg.get("build", Vector3.ONE)
	var face: Dictionary = _npc_profile.get("face", cfg.get("face", GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"])) if has_npc_prof else cfg.get("face", GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"])
	var palette: Dictionary = _npc_profile.get("palette", cfg.get("palette", GameCatalog.OUTFIT_PALETTES["Midnight Victorian"])) if (has_npc_prof and _npc_profile.has("palette")) else cfg.get("palette", GameCatalog.OUTFIT_PALETTES["Midnight Victorian"])
	var headgear: String = String(cfg.get("headgear", "None"))
	if has_npc_prof and headgear == "None" and _npc_profile.has("headgear"):
		headgear = String(_npc_profile.get("headgear", "None"))
	var facial_feature: String = String(_npc_profile.get("facial_feature", cfg.get("facial_feature", "None")) if has_npc_prof else cfg.get("facial_feature", "None"))
	var race_name: String = String(cfg.get("race", "Human"))

	var req_body := String(cfg.get("body_type", state_dict.get("body_type", _current_body_type))).to_lower()
	if req_body != "female":
		req_body = "male"
	var req_attire := String(cfg.get("attire", state_dict.get("attire", "")))
	var req_pal_key := String(state_dict.get("palette_key", _current_palette_key))
	var req_variant_key := String(cfg.get("variant_key", state_dict.get("variant_key", "")))
	var armored := combat != null and not combat.equipped_armor.is_empty()

	if _npc_profile.is_empty():
		_current_body_type = req_body
		_current_palette_key = req_pal_key
		_current_outfit_id = resolve_outfit_from_cfg(req_attire, req_pal_key, armored)
		if not req_variant_key.is_empty():
			var vmeta := get_variant_metadata(req_variant_key)
			if not vmeta.is_empty():
				_current_body_type = String(vmeta.get("body_type", _current_body_type))
				_current_outfit_id = String(vmeta.get("outfit", _current_outfit_id))
		if bool(cfg.get("use_quaternius", _external_model_loaded)) or not req_variant_key.is_empty():
			var preserve_vault := req_variant_key.is_empty() and _external_model_loaded and is_vault_model_key(_external_model_key)
			var target_key := _external_model_key if preserve_vault else (req_variant_key if not req_variant_key.is_empty() else resolve_character_key(_current_body_type, _current_outfit_id, hair_style))
			if target_key != _external_model_key:
				if adopt_character_key(target_key):
					var parent_node := get_parent()
					if parent_node != null:
						for sib in parent_node.get_children():
							if sib is HumanoidAnimator:
								(sib as HumanoidAnimator).rebind_to_rig()

	var race_scale := Vector3.ONE
	match race_name:
		"Ironforge Dwarf":
			race_scale = Vector3(1.08, 0.74, 1.08)
		"Giant-Kin":
			race_scale = Vector3(1.12, 1.16, 1.12)
		"Elf-Descendant":
			race_scale = Vector3(0.95, 1.05, 0.95)
		"Dragonborn":
			race_scale = Vector3(1.04, 1.06, 1.04)

	var jitter: Vector3 = GameCatalog.RACE_SUBTLE_SCALE_JITTER[variant_idx % GameCatalog.RACE_SUBTLE_SCALE_JITTER.size()]
	scale = build_scale * race_scale * jitter

	if not _external_model_loaded:
		_rebuild_body_mesh_for_face(face)

	# Apply face preset head-bone + build proportions cleanly via skeleton pose scale
	if skeleton:
		var head_idx := resolve_bone_index("Head")
		if head_idx >= 0:
			var hs: Vector3 = face.get("head_scale", Vector3.ONE)
			skeleton.set_bone_pose_scale(head_idx, Vector3(clampf(hs.x, 0.88, 1.14), clampf(hs.y, 0.90, 1.12), clampf(hs.z, 0.90, 1.10)))
		if _external_model_loaded and skeleton.find_bone("pelvis") >= 0:
			var w_mod := clampf(build_scale.x, 0.85, 1.25)
			for bname in ["spine_02", "spine_03"]:
				var bi := skeleton.find_bone(bname)
				if bi >= 0:
					skeleton.set_bone_pose_scale(bi, Vector3(lerpf(1.0, w_mod, 0.35), 1.0, lerpf(1.0, w_mod, 0.35)))
			for bname in ["upperarm_l", "upperarm_r", "thigh_l", "thigh_r"]:
				var bi := skeleton.find_bone(bname)
				if bi >= 0:
					skeleton.set_bone_pose_scale(bi, Vector3(lerpf(1.0, w_mod, 0.25), 1.0, lerpf(1.0, w_mod, 0.25)))

	_coat_color = Color(combat.equipped_armor.get("color", palette.get("coat", Color(0.16, 0.19, 0.24)))) if armored else Color(palette.get("coat", Color(0.16, 0.19, 0.24)))
	_accent_color = Color(palette.get("accent", Color(0.72, 0.58, 0.26)))
	set_surface_materials(_skin_color, _coat_color, _accent_color, _eye_color, armored)

	var hair_mat := ToonMaterialLibrary.create_material("hair", {"albedo_color": _hair_color, "outline_width": 0.004})
	var coat_mat := ToonMaterialLibrary.create_material("metal" if armored else "cloth", {"albedo_color": _coat_color, "outline_width": 0.005})
	var accent_mat := ToonMaterialLibrary.create_material("metal", {"albedo_color": _accent_color, "outline_width": 0.0045})

	var hide_custom_headgear := false
	if _external_model_loaded:
		hide_custom_headgear = _apply_external_modular_toggles(headgear, race_name, cfg)
		_apply_external_toon_materials(armored)
	else:
		_rebuild_hair(hair_style, hair_mat)

	_rebuild_facial_feature(facial_feature, accent_mat, _eye_color)
	_rebuild_headgear("None" if hide_custom_headgear else headgear, coat_mat, accent_mat)
	_rebuild_race_traits(race_name, _skin_color, accent_mat, hair_mat)
	if aura_haki and aura_haki.armament_active:
		apply_armament_stage(true, aura_haki.armament_stage)

func _apply_external_modular_toggles(headgear: String, race_name: String, cfg: Dictionary = {}) -> bool:
	if is_vault_model_key(_external_model_key):
		return false
	var has_hood := false
	var has_armet := false
	var has_crown := false
	var cfg_hide_armet := bool(cfg.get("hide_armet", false))
	var cfg_hide_crown := bool(cfg.get("hide_crown", false))
	var want_hood := (headgear == "Mystic Cowl") or bool(_npc_profile.get("show_hood", false))
	var want_armet := (_current_outfit_id == "Knight") and headgear == "None" and not bool(_npc_profile.get("hide_armet", false)) and not cfg_hide_armet
	var want_crown := (headgear == "Silver Circlet") or (_current_outfit_id == "Noble" and _npc_profile.is_empty() and headgear == "None" and not cfg_hide_crown) or (_current_outfit_id == "Noble" and not _npc_profile.is_empty() and not bool(_npc_profile.get("hide_crown", false)) and not cfg_hide_crown)
	var want_beard := bool(_npc_profile.get("beard", false)) or (_npc_profile.is_empty() and _current_body_type == "male" and (race_name == "Ironforge Dwarf" or race_name == "Highlander"))

	for m in _external_meshes:
		if m == null or not is_instance_valid(m):
			continue
		var mn := m.name.to_lower()
		if mn.contains("head_hood"):
			m.visible = want_hood
			if m.visible:
				has_hood = true
		elif mn.contains("head_armet"):
			m.visible = want_armet
			if m.visible:
				has_armet = true
		elif mn.contains("head_crown"):
			m.visible = want_crown
			if m.visible:
				has_crown = true
		elif mn == "hair_beard":
			m.visible = want_beard and not want_armet

	for m in _external_meshes:
		if m == null or not is_instance_valid(m):
			continue
		var mn := m.name.to_lower()
		if mn.begins_with("hair_") and mn != "hair_beard":
			m.visible = not (has_hood or has_armet)

	return has_hood or has_armet or has_crown

func _classify_external_surface(mi: MeshInstance3D, orig_mat: Material) -> String:
	var mn := mi.name.to_lower()
	var mat_n := orig_mat.resource_name.to_lower() if orig_mat != null else ""
	if mn == "eyes" or mat_n.contains("eye"):
		return "eye"
	if mn == "eyebrows" or mn.begins_with("hair_") or mat_n.contains("hair"):
		return "hair"
	if mn.contains("superhero") or mn.contains("regular") or mat_n.contains("superhero") or mat_n.contains("regular"):
		return "face"
	if mn.contains("crown") or mn.contains("pauldron") or mn.contains("gorget") or mn.contains("guard") or mn.contains("armet"):
		return "metal"
	if _current_outfit_id == "Knight" and (mn.contains("body") or mn.contains("legs") or mn.contains("feet") or mn.contains("arms")):
		return "metal"
	if mn.contains("belt") or mn.contains("bracer") or mn.contains("feet"):
		return "leather"
	return "cloth"

func _apply_external_toon_materials(armored: bool) -> void:
	if is_vault_model_key(_external_model_key):
		# Vault Models GLBs use a single painted face+outfit atlas; preserve it cleanly with subtle toon shading & colorway tint
		var vm_tint := Color.WHITE.lerp(_coat_color.lerp(Color.WHITE, 0.55), 0.16 if _npc_profile.is_empty() else 0.24)
		for m in _external_meshes:
			if m == null or not is_instance_valid(m) or m.mesh == null:
				continue
			var orig_arr: Array = _external_orig_mats.get(m, [])
			for s in range(m.mesh.get_surface_count()):
				var orig_mat: Material = (orig_arr[s] as Material) if s < orig_arr.size() else m.get_active_material(s)
				var opts: Dictionary = {"outline_width": 0.0038, "custom_cache_bypass": true, "albedo_color": vm_tint}
				if orig_mat is BaseMaterial3D:
					var bm := orig_mat as BaseMaterial3D
					if bm.albedo_texture != null:
						opts["albedo_tex"] = bm.albedo_texture
					if bm.normal_texture != null:
						opts["normal_tex"] = bm.normal_texture
				var vm_toon := ToonMaterialLibrary.create_material("cloth", opts)
				m.set_surface_override_material(s, vm_toon)
		return
	var alt_tex_path := String(_npc_profile.get("tex", ""))
	if not alt_tex_path.is_empty() and not alt_tex_path.begins_with("res://"):
		alt_tex_path = TEXTURE_DIR + alt_tex_path
	elif _npc_profile.is_empty():
		alt_tex_path = resolve_colorway_texture(_current_outfit_id, _current_palette_key)
	var alt_tex: Texture2D = GlbAssetLibrary.load_texture(alt_tex_path) if not alt_tex_path.is_empty() else null

	# Normalize skin color against Quaternius base skin texture (~(0.66, 0.48, 0.36)) so facial detail stays intact
	var skin_ref := Color(0.66, 0.48, 0.36)
	var skin_mult := Color(
		clampf(_skin_color.r / skin_ref.r, 0.14, 1.45),
		clampf(_skin_color.g / skin_ref.g, 0.14, 1.45),
		clampf(_skin_color.b / skin_ref.b, 0.14, 1.45),
		1.0
	)
	var hair_ref := Color(0.55, 0.44, 0.38)
	var hair_mult := Color(
		clampf(_hair_color.r / hair_ref.r, 0.12, 1.85),
		clampf(_hair_color.g / hair_ref.g, 0.12, 1.85),
		clampf(_hair_color.b / hair_ref.b, 0.12, 1.85),
		1.0
	)

	for m in _external_meshes:
		if m == null or not is_instance_valid(m) or m.mesh == null:
			continue
		var orig_arr: Array = _external_orig_mats.get(m, [])
		for s in range(m.mesh.get_surface_count()):
			var orig_mat: Material = (orig_arr[s] as Material) if s < orig_arr.size() else m.get_active_material(s)
			var preset := _classify_external_surface(m, orig_mat)
			var opts: Dictionary = {"outline_width": 0.0042, "custom_cache_bypass": true}
			if orig_mat is BaseMaterial3D:
				var bm := orig_mat as BaseMaterial3D
				if bm.albedo_texture != null:
					opts["albedo_tex"] = bm.albedo_texture
				if bm.normal_texture != null:
					opts["normal_tex"] = bm.normal_texture
				if bm is ORMMaterial3D and (bm as ORMMaterial3D).orm_texture != null:
					opts["orm_tex"] = (bm as ORMMaterial3D).orm_texture

			var mat_n := orig_mat.resource_name if orig_mat != null else ""
			if preset == "face":
				opts["albedo_color"] = skin_mult
				opts["outline_width"] = 0.0036
			elif preset == "hair":
				opts["albedo_color"] = hair_mult
				opts["outline_width"] = 0.0036
				opts["shadow_softness"] = 0.16
				opts["lit_brightness"] = 0.45
				opts["midtone_brightness"] = 0.30
				opts["rim_strength"] = 0.06
				opts["hair_specular_strength"] = 0.07
				opts["hair_specular_width"] = 0.26
				opts["specular_amount"] = 0.05
				opts["face_shading_strength"] = 0.38
				opts["roughness"] = 0.94
				opts.erase("normal_tex")
			elif preset == "eye":
				opts["albedo_color"] = _eye_color.lerp(Color.WHITE, 0.32)
				opts["outline"] = false
			else:
				if alt_tex != null and (mat_n.begins_with("MI_Noble") or mat_n.begins_with("MI_Knight") or mat_n.begins_with("MI_Wizard") or mat_n.begins_with("MI_Peasant") or mat_n.begins_with("MI_Ranger")):
					opts["albedo_tex"] = alt_tex
				if preset == "cloth":
					var tint_amt := 0.25 if alt_tex != null else 0.58
					opts["albedo_color"] = Color.WHITE.lerp(_coat_color.lerp(Color.WHITE, 0.28), tint_amt)
				elif preset == "metal":
					var m_col := _coat_color if armored else _accent_color
					opts["albedo_color"] = Color.WHITE.lerp(m_col.lerp(Color.WHITE, 0.35), 0.38 if armored else 0.24)
				else:
					opts["albedo_color"] = Color.WHITE.lerp(_coat_color, 0.18)

			var toon_mat := ToonMaterialLibrary.create_material(preset, opts)
			m.set_surface_override_material(s, toon_mat)

func refresh_armor_tint(combat: CombatAndCraftingSystem, aura_haki: AuraHakiSystem = null) -> void:
	if combat == null:
		return
	var armored := not combat.equipped_armor.is_empty()
	var coat_col := Color(combat.equipped_armor.get("color", _coat_color)) if armored else _coat_color
	_coat_color = coat_col
	set_surface_materials(_skin_color, coat_col, _accent_color, _eye_color, armored)
	if _external_model_loaded:
		_apply_external_toon_materials(armored)
	if aura_haki and aura_haki.armament_active:
		apply_armament_stage(true, aura_haki.armament_stage)

static func _sanitize_asset_key(raw: String) -> String:
	var out := ""
	var prev_us := false
	for i in range(raw.length()):
		var ch := raw[i].to_lower()
		var code := ch.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			out += ch
			prev_us = false
		elif not prev_us and not out.is_empty():
			out += "_"
			prev_us = true
	return out.trim_suffix("_")

func _try_spawn_external_weapon(paths: Array[String]) -> bool:
	if weapon_root == null:
		return false
	for p in paths:
		if ResourceLoader.exists(p):
			var packed := ResourceLoader.load(p) as PackedScene
			if packed != null:
				var inst: Node = packed.instantiate()
				if inst != null:
					weapon_root.add_child(inst)
					return true
	return false

func _align_weapon_node_to_grip(glb_node: Node3D) -> void:
	if glb_node == null:
		return
	var grip_socket := glb_node.find_child("Grip_Socket", true, false) as Node3D
	if grip_socket == null:
		return
	var rel_xf := Transform3D.IDENTITY
	var cur: Node = grip_socket
	while cur != null and cur != glb_node:
		if cur is Node3D:
			rel_xf = (cur as Node3D).transform * rel_xf
		cur = cur.get_parent()
	# Preserve glb_node.basis (scale and orientation set by Model3DLoader).
	glb_node.position = -(glb_node.basis * rel_xf.origin)

func _try_spawn_weapon_by_id(asset_id: String, rarity: int = 0) -> bool:
	if weapon_root == null or asset_id.is_empty():
		return false
	var glb_node := Model3DLoader.load_weapon_asset(asset_id, rarity)
	if glb_node == null:
		return false
	weapon_root.add_child(glb_node)
	_align_weapon_node_to_grip(glb_node)
	return true

func refresh_weapon_visual(combat: CombatAndCraftingSystem) -> void:
	if weapon_root == null or combat == null:
		return
	# Detach old weapon immediately so rapid slot switching never overlaps two meshes.
	for c in weapon_root.get_children():
		NodeUtils.clear_meshes_recursive(c)
		weapon_root.remove_child(c)
		c.queue_free()

	if combat.active_slot == 2 and combat.has_any_weapon():
		var w := combat.get_equipped_weapon()
		var w_name := String(w.get("name", ""))
		var rarity := combat.get_equipped_weapon_rarity()
		var reg_id: String = Asset3DSpecRegistry.find_asset_id_by_source_name(w_name)
		if reg_id.is_empty() and combat.equipped_owned_weapon_pos >= 0 and combat.equipped_owned_weapon_pos < combat.owned_weapons.size():
			var entry: Dictionary = combat.owned_weapons[combat.equipped_owned_weapon_pos]
			reg_id = "wpn_%02d" % clampi(int(entry.get("index", 0)) + 1, 1, 54)
		if _try_spawn_weapon_by_id(reg_id, rarity):
			return
		var w_key := _sanitize_asset_key(String(w.get("id", w_name)))
		var w_paths: Array[String] = []
		if not reg_id.is_empty() and Model3DLoader.THIRD_PARTY_ASSET_OVERRIDES.has(reg_id):
			w_paths.append(String(Model3DLoader.THIRD_PARTY_ASSET_OVERRIDES[reg_id]))
		w_paths.append("res://assets/models/weapons/%s.glb" % w_key)
		if not reg_id.is_empty():
			var reg_glb := String(Asset3DSpecRegistry.get_asset(reg_id).get("glb_path", ""))
			if not reg_glb.is_empty():
				w_paths.append(reg_glb)
		w_paths.append("res://assets/models/weapons/sword.glb")
		if _try_spawn_external_weapon(w_paths):
			return
		var profile := String(w.get("profile", "FORGED_STEEL_BLADE"))
		var blade_mat := GameCatalog.build_pbr_material(profile, rarity)
		var grip_mat := make_pbr_mat(Color(0.20, 0.13, 0.08), 0.78, 0.15)
		var guard_mat := make_pbr_mat(_accent_color, 0.32, 0.50, 0.75)

		var grip := MeshInstance3D.new()
		var g_cyl := CylinderMesh.new()
		g_cyl.top_radius = 0.022
		g_cyl.bottom_radius = 0.024
		g_cyl.height = 0.24
		grip.mesh = g_cyl
		grip.rotation_degrees.x = 90.0
		grip.position = Vector3(0.0, 0.0, -0.04)
		grip.material_override = grip_mat
		weapon_root.add_child(grip)

		var guard := MeshInstance3D.new()
		var gd_box := BoxMesh.new()
		gd_box.size = Vector3(0.22, 0.036, 0.042)
		guard.mesh = gd_box
		guard.position = Vector3(0.0, 0.0, -0.17)
		guard.material_override = guard_mat
		weapon_root.add_child(guard)

		var blade := MeshInstance3D.new()
		var b_prism := PrismMesh.new()
		b_prism.size = Vector3(0.055, 0.88, 0.018)
		blade.mesh = b_prism
		blade.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		blade.position = Vector3(0.0, 0.0, -0.62)
		blade.material_override = blade_mat
		weapon_root.add_child(blade)
	elif combat.active_slot == 3 and combat.has_any_hook():
		var hook_type := 0
		if combat.equipped_owned_hook_pos >= 0 and combat.equipped_owned_hook_pos < combat.owned_hooks.size():
			hook_type = int(combat.owned_hooks[combat.equipped_owned_hook_pos])
		var hook_id := "hook_%02d" % clampi(hook_type + 1, 1, 5)
		if _try_spawn_weapon_by_id(hook_id, 0):
			return
		if _try_spawn_external_weapon(["res://assets/models/weapons/hook.glb"]):
			return
		var spec := combat.get_equipped_hook_spec()
		var hook_mat := make_pbr_mat(spec.get("color", Color.GRAY), 0.30, 0.45, 0.85)
		var barrel := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.036
		bc.bottom_radius = 0.042
		bc.height = 0.32
		barrel.mesh = bc
		barrel.rotation_degrees.x = 90.0
		barrel.position = Vector3(0.0, 0.0, -0.18)
		barrel.material_override = hook_mat
		weapon_root.add_child(barrel)
		for p_ang in [0.0, 120.0, 240.0]:
			var prong := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.006
			pc.bottom_radius = 0.016
			pc.height = 0.16
			prong.mesh = pc
			var rad := deg_to_rad(p_ang)
			prong.position = Vector3(cos(rad) * 0.045, sin(rad) * 0.045, -0.37)
			prong.rotation_degrees = Vector3(-62.0, 0.0, p_ang - 90.0)
			prong.material_override = hook_mat
			weapon_root.add_child(prong)
	elif combat.active_slot == 4:
		if _try_spawn_weapon_by_id("wpn_42", GameCatalog.LootRarity.EPIC):
			return
		if _try_spawn_external_weapon(["res://assets/models/weapons/staff.glb"]):
			return
		var staff_mat := make_pbr_mat(Color(0.24, 0.17, 0.12), 0.65, 0.25)
		var orb_mat := GameCatalog.build_pbr_material("ARCANE_CRYSTAL_AND_GOLD", GameCatalog.LootRarity.EPIC)
		var shaft := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.022
		sc.bottom_radius = 0.018
		sc.height = 1.35
		shaft.mesh = sc
		shaft.rotation_degrees.x = 76.0
		shaft.position = Vector3(0.0, 0.05, -0.32)
		shaft.material_override = staff_mat
		weapon_root.add_child(shaft)
		var orb := MeshInstance3D.new()
		var os := SphereMesh.new()
		os.radius = 0.068
		os.height = 0.136
		orb.mesh = os
		orb.position = Vector3(0.0, 0.22, -0.96)
		orb.material_override = orb_mat
		weapon_root.add_child(orb)

# --- Attachment Visuals (All offsets relative to BoneAttachment3D bone origins) ---
# Head bone rest is at (0, 1.60, 0), so local y = world_y - 1.60.

func _head_local(world_pt: Vector3) -> Vector3:
	return world_pt - Vector3(0.0, HEAD_BONE_Y, 0.0)

func _st_add_tri_outward(st: SurfaceTool, verts_acc: Array, norms_acc: Array, indices_acc: Array, i0: int, i1: int, i2: int, outward_hint: Vector3) -> void:
	var p0: Vector3 = verts_acc[i0]
	var p1: Vector3 = verts_acc[i1]
	var p2: Vector3 = verts_acc[i2]
	var fn: Vector3 = (p2 - p0).cross(p1 - p0)
	if fn.length_squared() < 1e-12:
		return
	if fn.dot(outward_hint) < 0.0:
		var tmp: int = i1
		i1 = i2
		i2 = tmp
		fn = -fn
	indices_acc.append(i0)
	indices_acc.append(i1)
	indices_acc.append(i2)
	norms_acc[i0] = (norms_acc[i0] as Vector3) + fn
	norms_acc[i1] = (norms_acc[i1] as Vector3) + fn
	norms_acc[i2] = (norms_acc[i2] as Vector3) + fn

func _commit_hair_mesh_part(mesh: ArrayMesh, verts_world: Array[Vector3], indices_acc: Array[int], norms_acc: Array[Vector3], uvs_acc: Array[Vector2], spherize_blend: float = 0.55) -> void:
	if verts_world.is_empty() or indices_acc.is_empty():
		return
	var head_center := Vector3(0.0, 1.71, HEAD_ZC)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(verts_world.size()):
		var wpt: Vector3 = verts_world[i]
		var n_geo: Vector3 = norms_acc[i]
		if n_geo.length_squared() > 1e-10:
			n_geo = n_geo.normalized()
		else:
			n_geo = Vector3.UP
		var radial: Vector3 = (wpt - head_center)
		radial = radial.normalized() if radial.length_squared() > 1e-8 else n_geo
		var n_final: Vector3 = n_geo.lerp(radial, spherize_blend).normalized()
		st.set_normal(n_final)
		st.set_uv(uvs_acc[i])
		st.add_vertex(_head_local(wpt))
	for idx in indices_acc:
		st.add_index(idx)
	st.commit(mesh)

func _hair_build_scalp_shell(mesh: ArrayMesh, u_min_back: float, u_min_front: float, offset_base: float, crown_lift: float, volume_boost: float = 0.004, min_clr: float = 0.0065) -> void:
	var n_lat: int = 9
	var n_lon: int = 28
	var verts_w: Array[Vector3] = []
	var norms_acc: Array[Vector3] = []
	var uvs_acc: Array[Vector2] = []
	var indices_acc: Array[int] = []
	var head_center := Vector3(0.0, 1.70, HEAD_ZC)

	for i in range(n_lat):
		var t: float = float(i) / float(n_lat - 1)
		for k in range(n_lon):
			var theta: float = (float(k) / float(n_lon)) * TAU
			var d_front: float = absf(wrapf(theta + PI * 0.5, -PI, PI))
			# Open facial aperture: |theta_from_front| <= 0.72 stays above forehead (u >= u_min_front)
			var front_mask: float = 1.0 - _smoothstep(0.66, 1.32, d_front)
			var u_lo: float = lerpf(u_min_back, u_min_front, front_mask)
			var u_y: float = lerpf(u_lo, 0.968, t)
			var r_off: float = offset_base + volume_boost * sin(t * PI * 0.85)
			var c_lift: float = crown_lift * _smoothstep(0.55, 0.968, u_y)
			var pt: Vector3 = _eval_head_outward_point(u_y, theta, r_off, c_lift)
			pt = _clamp_to_head_clearance(pt, min_clr, HEAD_CROWN_Y + maxf(0.010, crown_lift))
			verts_w.append(pt)
			norms_acc.append(Vector3.ZERO)
			uvs_acc.append(Vector2(float(k) / float(n_lon), t))

	# Crown apex vertex cleanly above skull crown
	var apex_pt: Vector3 = Vector3(0.0, HEAD_CROWN_Y + maxf(0.012, crown_lift + 0.004), HEAD_ZC + 0.005)
	var apex_idx: int = verts_w.size()
	verts_w.append(apex_pt)
	norms_acc.append(Vector3.ZERO)
	uvs_acc.append(Vector2(0.5, 1.0))

	for i in range(n_lat - 1):
		for k in range(n_lon):
			var k2: int = (k + 1) % n_lon
			var i00: int = i * n_lon + k
			var i01: int = i * n_lon + k2
			var i10: int = (i + 1) * n_lon + k
			var i11: int = (i + 1) * n_lon + k2
			var out_dir: Vector3 = ((verts_w[i00] + verts_w[i11]) * 0.5 - head_center)
			_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i10, i11, out_dir)
			_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i11, i01, out_dir)

	var top_base: int = (n_lat - 1) * n_lon
	for k in range(n_lon):
		var k2: int = (k + 1) % n_lon
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, top_base + k, apex_idx, top_base + k2, Vector3.UP)

	_commit_hair_mesh_part(mesh, verts_w, indices_acc, norms_acc, uvs_acc, 0.62)

func _hair_append_ribbon(verts_w: Array[Vector3], norms_acc: Array[Vector3], uvs_acc: Array[Vector2], indices_acc: Array[int], pts_world: Array[Vector3], widths: Array[float], depths: Array[float], front_hint: Vector3, min_clr: float = 0.006) -> void:
	var n: int = pts_world.size()
	if n < 2:
		return
	var base: int = verts_w.size()
	var prev_side := Vector3.ZERO
	var has_prev_side: bool = false
	var ring_centers: Array[Vector3] = []

	for i in range(n):
		var p: Vector3 = _clamp_to_head_clearance(pts_world[i], min_clr, HEAD_CROWN_Y + 0.011)
		ring_centers.append(p)
		var t: Vector3 = (pts_world[1] - pts_world[0]) if i == 0 else ((pts_world[n - 1] - pts_world[n - 2]) if i == n - 1 else (pts_world[i + 1] - pts_world[i - 1]))
		if t.length_squared() < 1e-10:
			t = Vector3.DOWN
		t = t.normalized()
		var fb: Vector3 = front_hint - t * front_hint.dot(t)
		if fb.length_squared() < 1e-6:
			fb = Vector3.RIGHT - t * t.x
		fb = fb.normalized()
		var side: Vector3 = t.cross(fb).normalized()
		if has_prev_side and side.dot(prev_side) < 0.0:
			side = -side
		fb = side.cross(t).normalized()
		prev_side = side
		has_prev_side = true

		var w: float = widths[i]
		var d: float = depths[i]
		var ring_pts: Array[Vector3] = [
			p + fb * (d * 1.15),
			p + side * (w * 0.88) + fb * (d * 0.18),
			p + side * (w * 0.58) - fb * (d * 0.28),
			p - fb * (d * 0.55),
			p - side * (w * 0.58) - fb * (d * 0.28),
			p - side * (w * 0.88) + fb * (d * 0.18)
		]
		var v_uv: float = float(i) / float(n - 1)
		for k in range(6):
			var vp: Vector3 = _clamp_to_head_clearance(ring_pts[k], min_clr, HEAD_CROWN_Y + 0.010)
			verts_w.append(vp)
			norms_acc.append(Vector3.ZERO)
			uvs_acc.append(Vector2(float(k) / 6.0, v_uv))

	for i in range(n - 1):
		var ctr: Vector3 = (ring_centers[i] + ring_centers[i + 1]) * 0.5
		for k in range(6):
			var k2: int = (k + 1) % 6
			var i00: int = base + i * 6 + k
			var i01: int = base + i * 6 + k2
			var i10: int = base + (i + 1) * 6 + k
			var i11: int = base + (i + 1) * 6 + k2
			var out_dir: Vector3 = (verts_w[i00] + verts_w[i01] + verts_w[i10] + verts_w[i11]) * 0.25 - ctr
			_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i10, i11, out_dir)
			_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i11, i01, out_dir)

	# Cap start and end cleanly
	var start_c_idx: int = verts_w.size()
	verts_w.append(ring_centers[0])
	norms_acc.append(Vector3.ZERO)
	uvs_acc.append(Vector2(0.5, 0.0))
	var start_dir: Vector3 = (ring_centers[0] - ring_centers[1]).normalized()
	for k in range(6):
		var k2: int = (k + 1) % 6
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, start_c_idx, base + k2, base + k, start_dir)

	var end_c_idx: int = verts_w.size()
	verts_w.append(ring_centers[n - 1])
	norms_acc.append(Vector3.ZERO)
	uvs_acc.append(Vector2(0.5, 1.0))
	var end_base: int = base + (n - 1) * 6
	var end_dir: Vector3 = (ring_centers[n - 1] - ring_centers[n - 2]).normalized()
	for k in range(6):
		var k2: int = (k + 1) % 6
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, end_c_idx, end_base + k, end_base + k2, end_dir)

func _hair_add_bangs_and_temples(verts_w: Array[Vector3], norms_acc: Array[Vector3], uvs_acc: Array[Vector2], indices_acc: Array[int], sweep_dir: float = 1.0, heavy_fringe: bool = false) -> void:
	# Asymmetric forehead bangs starting cleanly above brow and tapering above eyes
	var bang_defs: Array = [
		[-0.58, -0.022 * sweep_dir, 0.66, 0.017],
		[-0.28, -0.018 * sweep_dir, 0.62, 0.019],
		[0.02, 0.016 * sweep_dir, 0.63 if not heavy_fringe else 0.52, 0.020],
		[0.30, 0.024 * sweep_dir, 0.61, 0.019],
		[0.58, 0.026 * sweep_dir, 0.65, 0.017]
	]
	for bd in bang_defs:
		var ang_off: float = float(bd[0])
		var swp: float = float(bd[1])
		var u_tip: float = float(bd[2])
		var w: float = float(bd[3])
		var th0: float = -PI * 0.5 + ang_off * 0.45
		var th1: float = -PI * 0.5 + ang_off * 0.85 + swp * 6.0
		var th2: float = -PI * 0.5 + ang_off + swp * 12.0
		var p0: Vector3 = _eval_head_outward_point(0.95, th0, 0.012, 0.014)
		var p1: Vector3 = _eval_head_outward_point(0.84, th1, 0.014, 0.008)
		var p2: Vector3 = _eval_head_outward_point(lerpf(0.82, u_tip, 0.55), th2, 0.013, 0.0)
		var p3: Vector3 = _eval_head_outward_point(u_tip, th2 + swp * 4.0, 0.011, 0.0)
		_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2, p3], [w * 0.72, w, w * 0.72, w * 0.14], [w * 0.28, w * 0.36, w * 0.26, w * 0.08], Vector3(0.0, 0.0, -1.0), 0.007)

	# Cheek-framing temple side locks (strictly lateral |theta_from_front| >= 0.82, clearing face & ears)
	for side in [-1.0, 1.0]:
		var th_t: float = -PI * 0.5 + side * 1.05
		var t0: Vector3 = _eval_head_outward_point(0.84, th_t, 0.011, 0.006)
		var t1: Vector3 = _eval_head_outward_point(0.58, th_t + side * 0.10, 0.013, 0.0)
		var t2: Vector3 = _eval_head_outward_point(0.32, th_t + side * 0.14, 0.012, 0.0)
		var t3: Vector3 = _eval_head_outward_point(0.10, th_t + side * 0.08, 0.010, 0.0)
		t3.y -= 0.035
		_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [t0, t1, t2, t3], [0.016, 0.019, 0.014, 0.003], [0.008, 0.009, 0.006, 0.002], Vector3(side, 0.0, -0.4).normalized(), 0.0065)

func _rebuild_hair(hair_style: String, hair_mat: Material) -> void:
	if hair_root == null:
		return
	for c in hair_root.get_children():
		NodeUtils.clear_meshes_recursive(c)
		c.queue_free()

	var hair_mesh := ArrayMesh.new()
	var verts_w: Array[Vector3] = []
	var norms_acc: Array[Vector3] = []
	var uvs_acc: Array[Vector2] = []
	var indices_acc: Array[int] = []

	match hair_style:
		"High Taper Fade":
			# Tapered close sides/back + sculpted voluminous top crop (+30mm crown)
			_hair_build_scalp_shell(hair_mesh, 0.44, 0.78, 0.007, 0.022, 0.008, 0.006)
			for i in range(7):
				var frac: float = (float(i) / 6.0) * 2.0 - 1.0
				var p0: Vector3 = _eval_head_outward_point(0.88, -PI * 0.5 + frac * 0.65, 0.012, 0.018)
				var p1: Vector3 = _eval_head_outward_point(0.95, -PI * 0.5 + frac * 0.50, 0.016, 0.028)
				var p2: Vector3 = _eval_head_outward_point(0.90, PI * 0.5 - frac * 0.45, 0.014, 0.022)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2], [0.016, 0.022, 0.014], [0.009, 0.012, 0.008], Vector3(0.0, 1.0, -0.35).normalized(), 0.0065)
		"Spiky Anime", "Messy Shonen":
			_hair_build_scalp_shell(hair_mesh, 0.24, 0.74, 0.008, 0.015, 0.005, 0.0065)
			_hair_add_bangs_and_temples(verts_w, norms_acc, uvs_acc, indices_acc, 1.0 if hair_style == "Spiky Anime" else -1.0, false)
			var spike_cnt: int = 8 if hair_style == "Spiky Anime" else 10
			for i in range(spike_cnt):
				var theta: float = (float(i) / float(spike_cnt)) * TAU + 0.25
				var u_base: float = 0.72 + float(i % 2) * 0.10
				var p0: Vector3 = _eval_head_outward_point(u_base, theta, 0.010, 0.012)
				var p1: Vector3 = _eval_head_outward_point(minf(0.96, u_base + 0.14), theta + 0.08, 0.030, 0.032)
				var p2: Vector3 = p1 + (p1 - Vector3(0.0, 1.70, HEAD_ZC)).normalized() * 0.055 + Vector3(0.0, 0.022, 0.0)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2], [0.024, 0.018, 0.003], [0.012, 0.009, 0.002], (p1 - Vector3(0.0, 1.65, 0.0)).normalized(), 0.0065)
		"Braided Crown", "Samurai Topknot":
			_hair_build_scalp_shell(hair_mesh, 0.28, 0.76, 0.008, 0.013, 0.006, 0.0065)
			_hair_add_bangs_and_temples(verts_w, norms_acc, uvs_acc, indices_acc, 1.0, false)
			if hair_style == "Braided Crown":
				# Sculpted braided coronet encircling upper cranium
				var braid_pts: Array[Vector3] = []
				var braid_w: Array[float] = []
				var braid_d: Array[float] = []
				for k in range(17):
					var th: float = (float(k) / 16.0) * TAU
					var wave: float = 0.004 * sin(float(k) * 2.5)
					braid_pts.append(_eval_head_outward_point(0.84 + wave, th, 0.015, 0.012))
					braid_w.append(0.015)
					braid_d.append(0.011)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, braid_pts, braid_w, braid_d, Vector3(0.0, 1.0, 0.0), 0.007)
			else:
				# Sculpted high chonmage topknot crest
				var k0: Vector3 = Vector3(0.0, HEAD_CROWN_Y + 0.015, HEAD_ZC + 0.024)
				var k1: Vector3 = Vector3(0.0, HEAD_CROWN_Y + 0.056, HEAD_ZC + 0.040)
				var k2: Vector3 = Vector3(0.0, HEAD_CROWN_Y + 0.074, HEAD_ZC + 0.006)
				var k3: Vector3 = Vector3(0.0, HEAD_CROWN_Y + 0.050, HEAD_ZC - 0.028)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [k0, k1, k2, k3], [0.022, 0.026, 0.020, 0.012], [0.014, 0.016, 0.012, 0.008], Vector3(0.0, 0.6, 0.8).normalized(), 0.007)
		"Long Mystic", "Twin Anime Tails":
			_hair_build_scalp_shell(hair_mesh, 0.18, 0.74, 0.008, 0.013, 0.004, 0.0065)
			_hair_add_bangs_and_temples(verts_w, norms_acc, uvs_acc, indices_acc, 1.0, false)
			if hair_style == "Twin Anime Tails":
				for side in [-1.0, 1.0]:
					var th_root: float = PI * 0.5 - side * 0.78
					var p0: Vector3 = _eval_head_outward_point(0.76, th_root, 0.012, 0.008)
					var p1: Vector3 = Vector3(side * 0.132, 1.73, 0.088)
					var p2: Vector3 = Vector3(side * 0.155, 1.54, 0.115)
					var p3: Vector3 = Vector3(side * 0.135, 1.34, 0.125)
					_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2, p3], [0.022, 0.036, 0.028, 0.007], [0.014, 0.024, 0.018, 0.005], Vector3(side, 0.0, 0.6).normalized(), 0.007)
			else:
				for i in range(5):
					var frac: float = -0.80 + float(i) * 0.40
					var th_b: float = PI * 0.5 + frac * 0.85
					var p0: Vector3 = _eval_head_outward_point(0.68, th_b, 0.012, 0.006)
					var p1: Vector3 = _eval_head_outward_point(0.32, th_b, 0.018, 0.0)
					var p2: Vector3 = Vector3(p1.x * 1.08, 1.48, maxf(0.105, p1.z + 0.018))
					var p3: Vector3 = Vector3(p1.x * 1.02, 1.30, maxf(0.115, p1.z + 0.025))
					_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2, p3], [0.026, 0.034, 0.028, 0.008], [0.010, 0.012, 0.010, 0.004], Vector3(0.0, 0.0, 1.0), 0.007)
		"Locs / Dreadlocks":
			_hair_build_scalp_shell(hair_mesh, 0.24, 0.76, 0.008, 0.014, 0.004, 0.0065)
			for i in range(12):
				var theta: float = PI * 0.5 + ((float(i) / 11.0) - 0.5) * 3.4
				var d_front: float = absf(wrapf(theta + PI * 0.5, -PI, PI))
				if d_front < 0.75:
					continue
				var p0: Vector3 = _eval_head_outward_point(0.84, theta, 0.012, 0.012)
				var p1: Vector3 = _eval_head_outward_point(0.55, theta, 0.017, 0.0)
				var p2: Vector3 = _eval_head_outward_point(0.18, theta, 0.020, 0.0)
				var p3: Vector3 = Vector3(p2.x * 1.04, 1.38 - float(i % 3) * 0.03, p2.z + 0.016)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2, p3], [0.012, 0.013, 0.012, 0.009], [0.011, 0.012, 0.011, 0.008], Vector3(cos(theta), 0.0, sin(theta)), 0.007)
		"Afro Halo":
			# Expansive sculpted halo dome clearing face aperture cleanly
			_hair_build_scalp_shell(hair_mesh, 0.16, 0.74, 0.028, 0.054, 0.022, 0.016)
			for i in range(10):
				var theta: float = (float(i) / 10.0) * TAU
				var d_front: float = absf(wrapf(theta + PI * 0.5, -PI, PI))
				var u_mid: float = 0.86 if d_front < 0.90 else 0.66
				var p0: Vector3 = _eval_head_outward_point(u_mid, theta, 0.026, 0.032)
				var p1: Vector3 = _eval_head_outward_point(minf(0.95, u_mid + 0.10), theta + 0.25, 0.036, 0.044)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1], [0.036, 0.032], [0.024, 0.022], Vector3(cos(theta), 0.4, sin(theta)).normalized(), 0.014)
		"Slicked Aristocrat":
			_hair_build_scalp_shell(hair_mesh, 0.22, 0.78, 0.007, 0.016, 0.005, 0.0065)
			for i in range(5):
				var frac: float = -0.75 + float(i) * 0.375
				var p0: Vector3 = _eval_head_outward_point(0.82, -PI * 0.5 + frac * 0.55, 0.012, 0.014)
				var p1: Vector3 = _eval_head_outward_point(0.94, -PI * 0.5 + frac * 0.45, 0.015, 0.024)
				var p2: Vector3 = _eval_head_outward_point(0.76, PI * 0.5 - frac * 0.65, 0.013, 0.010)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2], [0.018, 0.022, 0.016], [0.009, 0.011, 0.008], Vector3(0.0, 1.0, -0.25).normalized(), 0.0065)
		"Swept Fringe":
			_hair_build_scalp_shell(hair_mesh, 0.20, 0.75, 0.008, 0.014, 0.004, 0.0065)
			_hair_add_bangs_and_temples(verts_w, norms_acc, uvs_acc, indices_acc, 1.35, true)
		_:
			# "Victorian Swept" default: layered scalp shell + swept bangs + temple locks + occipital nape locks
			_hair_build_scalp_shell(hair_mesh, 0.22, 0.76, 0.008, 0.014, 0.004, 0.0065)
			_hair_add_bangs_and_temples(verts_w, norms_acc, uvs_acc, indices_acc, 1.0, false)
			for i in range(5):
				var frac: float = -0.80 + float(i) * 0.40
				var th_b: float = PI * 0.5 + frac * 0.78
				var p0: Vector3 = _eval_head_outward_point(0.66, th_b, 0.011, 0.004)
				var p1: Vector3 = _eval_head_outward_point(0.36, th_b, 0.014, 0.0)
				var p2: Vector3 = _eval_head_outward_point(0.08, th_b, 0.012, 0.0)
				_hair_append_ribbon(verts_w, norms_acc, uvs_acc, indices_acc, [p0, p1, p2], [0.022, 0.026, 0.010], [0.009, 0.011, 0.005], Vector3(0.0, 0.0, 1.0), 0.0065)

	_commit_hair_mesh_part(hair_mesh, verts_w, indices_acc, norms_acc, uvs_acc, 0.55)
	var hair_mi := MeshInstance3D.new()
	hair_mi.name = "SculptedHairMesh"
	hair_mi.mesh = hair_mesh
	for s_idx in range(hair_mesh.get_surface_count()):
		hair_mi.set_surface_override_material(s_idx, hair_mat)
	hair_root.add_child(hair_mi)

func _rebuild_facial_feature(feat: String, metal_mat: Material, glow_col: Color) -> void:
	if facial_feature_root == null:
		return
	for c in facial_feature_root.get_children():
		NodeUtils.clear_meshes_recursive(c)
		c.queue_free()
	var gold_mat := make_pbr_mat(Color(0.95, 0.78, 0.25), 0.22, 0.5, 0.9)
	var scar_mat := make_pbr_mat(Color(0.55, 0.16, 0.18), 0.65, 0.2)
	var rune_mat := make_pbr_mat(glow_col, 0.3, 0.2, 0.0, 1.6)

	match feat:
		"Crystal Monocle":
			var rim := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.019
			m.outer_radius = 0.025
			rim.mesh = m
			rim.position = Vector3(0.0385, 0.105, -0.092)
			rim.rotation_degrees.x = 90.0
			rim.material_override = gold_mat
			facial_feature_root.add_child(rim)
		"Gold Nose Ring":
			var ring := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.008
			m.outer_radius = 0.012
			ring.mesh = m
			ring.position = Vector3(0.0, 0.064, -0.103)
			ring.rotation_degrees.x = 90.0
			ring.material_override = gold_mat
			facial_feature_root.add_child(ring)
		"Twin Brow Piercings":
			for bx in [-0.056, -0.042, 0.042, 0.056]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.0055
				s.height = 0.011
				stud.mesh = s
				stud.position = Vector3(bx, 0.138, -0.092)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Lip & Chin Studs":
			for ly_z in [[0.030, -0.091], [0.008, -0.084]]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.006
				s.height = 0.012
				stud.mesh = s
				stud.position = Vector3(0.0, float(ly_z[0]), float(ly_z[1]))
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Anime Cheek Cross-Scar", "Forehead Mystic Scar":
			var bar := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.042, 0.008, 0.009)
			bar.mesh = b
			if feat.contains("Cheek"):
				bar.position = Vector3(-0.054, 0.074, -0.084)
				bar.rotation_degrees = Vector3(0.0, 20.0, 32.0)
			else:
				bar.position = Vector3(0.0, 0.165, -0.091)
				bar.rotation_degrees.z = 32.0
			bar.material_override = scar_mat
			facial_feature_root.add_child(bar)
		"Royal Tribal Paint Marks", "Glowing Rune Cheek Sigil":
			for cx in [-0.056, 0.056]:
				var mark := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.030, 0.010, 0.009)
				mark.mesh = b
				mark.position = Vector3(cx, 0.072, -0.083)
				mark.rotation_degrees.y = -signf(cx) * 22.0
				mark.material_override = rune_mat if feat.contains("Rune") else metal_mat
				facial_feature_root.add_child(mark)
		"Under-Eye Shadow Liner":
			for ex in [-0.0385, 0.0385]:
				var liner := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.032, 0.007, 0.009)
				liner.mesh = b
				liner.position = Vector3(ex, 0.090, -0.083)
				liner.material_override = make_pbr_mat(Color(0.0706, 0.0784, 0.1020), 0.8, 0.1)
				facial_feature_root.add_child(liner)

func _build_conformal_band_mesh(u_lo: float, u_hi: float, theta_start: float, theta_end: float, offset_lo: float, offset_hi: float, thickness: float, crown_lift: float = 0.0, n_rings: int = 4, n_segs: int = 24, closed_loop: bool = true) -> ArrayMesh:
	var verts_w: Array[Vector3] = []
	var norms_acc: Array[Vector3] = []
	var uvs_acc: Array[Vector2] = []
	var indices_acc: Array[int] = []
	var center_ref := Vector3(0.0, 1.71, HEAD_ZC)
	var min_crown_y: float = HEAD_CROWN_Y + maxf(0.014, crown_lift)

	for shell in [0, 1]:
		var off_add: float = 0.0 if shell == 0 else thickness
		for i in range(n_rings):
			var t: float = float(i) / float(maxi(1, n_rings - 1))
			var u_y: float = lerpf(u_lo, u_hi, t)
			var off: float = lerpf(offset_lo, offset_hi, t) + off_add
			for k in range(n_segs):
				var s_frac: float = float(k) / float(n_segs if closed_loop else maxi(1, n_segs - 1))
				var th: float = lerpf(theta_start, theta_end, s_frac)
				var pt: Vector3 = _eval_head_outward_point(u_y, th, off, crown_lift * t)
				pt = _clamp_to_head_clearance(pt, offset_lo, min_crown_y)
				verts_w.append(pt)
				norms_acc.append(Vector3.ZERO)
				uvs_acc.append(Vector2(s_frac, t))

	var stride_k: int = n_segs if closed_loop else n_segs - 1
	var shell_stride: int = n_rings * n_segs
	for i in range(n_rings - 1):
		for k in range(stride_k):
			var k2: int = (k + 1) % n_segs
			# Outer shell (shell=1) outward; inner shell (shell=0) inward
			for shell in [0, 1]:
				var b: int = shell * shell_stride
				var i00: int = b + i * n_segs + k
				var i01: int = b + i * n_segs + k2
				var i10: int = b + (i + 1) * n_segs + k
				var i11: int = b + (i + 1) * n_segs + k2
				var out_dir: Vector3 = ((verts_w[i00] + verts_w[i11]) * 0.5 - center_ref)
				if shell == 0:
					out_dir = -out_dir
				_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i10, i11, out_dir)
				_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, i00, i11, i01, out_dir)

	# Bridge bottom and top rims
	for k in range(stride_k):
		var k2: int = (k + 1) % n_segs
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, k, shell_stride + k2, k2, Vector3.DOWN)
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, k, shell_stride + k, shell_stride + k2, Vector3.DOWN)
		var t0: int = (n_rings - 1) * n_segs + k
		var t1: int = (n_rings - 1) * n_segs + k2
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, t0, t1, shell_stride + t1, Vector3.UP)
		_st_add_tri_outward(null, verts_w, norms_acc, indices_acc, t0, shell_stride + t1, shell_stride + t0, Vector3.UP)

	var out_mesh := ArrayMesh.new()
	_commit_hair_mesh_part(out_mesh, verts_w, indices_acc, norms_acc, uvs_acc, 0.30)
	return out_mesh

func _rebuild_headgear(gear_name: String, coat_mat: Material, accent_mat: Material) -> void:
	if headgear_root == null:
		return
	for c in headgear_root.get_children():
		NodeUtils.clear_meshes_recursive(c)
		c.queue_free()
	match gear_name:
		"Victorian Top Hat", "Captain Tricorne":
			# Seat snugly on crown: external Quaternius/Vault Head bone sits higher than procedural HEAD_BONE_Y
			var is_tri: bool = gear_name.contains("Tricorne")
			var brim_y := 0.215 if _external_model_loaded else 0.275
			var crown_h := 0.105 if is_tri else 0.155
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.160 if is_tri else 0.140
			bm.bottom_radius = bm.top_radius
			bm.height = 0.014
			brim.mesh = bm
			brim.position = Vector3(0.0, brim_y, 0.0 if _external_model_loaded else HEAD_ZC)
			brim.material_override = coat_mat
			headgear_root.add_child(brim)
			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.095
			cm.bottom_radius = 0.088
			cm.height = crown_h
			crown.mesh = cm
			crown.position = Vector3(0.0, brim_y + crown_h * 0.5, 0.0 if _external_model_loaded else HEAD_ZC)
			crown.material_override = coat_mat
			headgear_root.add_child(crown)
		"Tribal Fila / Cap":
			var cap_mi := MeshInstance3D.new()
			cap_mi.mesh = _build_conformal_band_mesh(0.80, 0.99, 0.0, TAU, 0.020, 0.022, 0.008, 0.024, 5, 24, true)
			cap_mi.material_override = accent_mat
			headgear_root.add_child(cap_mi)
		"Brass Steam Goggles":
			for gx in [-0.039, 0.039]:
				var lens := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.026
				lm.bottom_radius = 0.026
				lm.height = 0.022
				lens.mesh = lm
				lens.position = Vector3(gx, 0.168, -0.118)
				lens.rotation_degrees.x = 90.0
				lens.material_override = accent_mat
				headgear_root.add_child(lens)
			var strap_mi := MeshInstance3D.new()
			strap_mi.mesh = _build_conformal_band_mesh(0.63, 0.72, -PI * 0.28, PI * 1.28, 0.019, 0.019, 0.004, 0.0, 2, 20, false)
			strap_mi.material_override = coat_mat
			headgear_root.add_child(strap_mi)
		"Mystic Cowl":
			# Open-front hood wrapping back/sides/crown with clear facial aperture (|theta_from_front| > 0.75)
			var cowl_mi := MeshInstance3D.new()
			cowl_mi.mesh = _build_conformal_band_mesh(0.18, 0.99, -PI * 0.26, PI * 1.26, 0.026, 0.032, 0.010, 0.028, 7, 24, false)
			cowl_mi.material_override = coat_mat
			headgear_root.add_child(cowl_mi)
		"Silver Circlet":
			var circ_mi := MeshInstance3D.new()
			circ_mi.mesh = _build_conformal_band_mesh(0.74, 0.80, 0.0, TAU, 0.022, 0.022, 0.005, 0.0, 2, 28, true)
			circ_mi.material_override = accent_mat
			headgear_root.add_child(circ_mi)
		"Hunter Mask":
			# Contoured lower-face half-mask clearing chin/cheeks/nose cleanly + back strap
			var mask_mi := MeshInstance3D.new()
			mask_mi.mesh = _build_conformal_band_mesh(0.10, 0.36, -PI * 0.85, -PI * 0.15, 0.018, 0.018, 0.006, 0.0, 4, 16, false)
			mask_mi.material_override = coat_mat
			headgear_root.add_child(mask_mi)
			var strap_mi := MeshInstance3D.new()
			strap_mi.mesh = _build_conformal_band_mesh(0.24, 0.32, -PI * 0.16, PI * 1.16, 0.016, 0.016, 0.003, 0.0, 2, 18, false)
			strap_mi.material_override = accent_mat
			headgear_root.add_child(strap_mi)

func _build_sculpted_tube_array(pts: Array[Vector3], rads_x: Array[float], rads_z: Array[float], n_seg: int = 8) -> ArrayMesh:
	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var indices: Array[int] = []
	var n_pts := pts.size()
	for i in range(n_pts):
		var c: Vector3 = pts[i]
		var rx: float = float(rads_x[i])
		var rz: float = float(rads_z[i])
		var tang: Vector3 = (pts[1] - pts[0]) if i == 0 else ((pts[n_pts - 1] - pts[n_pts - 2]) if i == n_pts - 1 else (pts[i + 1] - pts[i - 1]))
		tang = tang.normalized() if tang.length_squared() > 1e-8 else Vector3.UP
		var ref := Vector3.FORWARD if absf(tang.z) < 0.85 else Vector3.RIGHT
		var u_ax := tang.cross(ref).normalized()
		var v_ax := u_ax.cross(tang).normalized()
		for k in range(n_seg):
			var ang := (float(k) / float(n_seg)) * TAU
			var off := u_ax * (cos(ang) * rx) + v_ax * (sin(ang) * rz)
			verts.append(c + off)
			norms.append(off.normalized() if off.length_squared() > 1e-8 else Vector3.UP)
			uvs.append(Vector2(float(k) / float(n_seg), float(i) / float(maxi(1, n_pts - 1))))
	for i in range(n_pts - 1):
		var ctr := (pts[i] + pts[i + 1]) * 0.5
		for k in range(n_seg):
			var k2 := (k + 1) % n_seg
			var i00 := i * n_seg + k
			var i01 := i * n_seg + k2
			var i10 := (i + 1) * n_seg + k
			var i11 := (i + 1) * n_seg + k2
			var out_d := (verts[i00] + verts[i11]) * 0.5 - ctr
			_st_add_tri_outward(null, verts, norms, indices, i00, i10, i11, out_d)
			_st_add_tri_outward(null, verts, norms, indices, i00, i11, i01, out_d)
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(verts.size()):
		st.set_normal(norms[i].normalized() if norms[i].length_squared() > 1e-8 else Vector3.UP)
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for idx in indices:
		st.add_index(idx)
	st.commit(mesh)
	return mesh

func _build_curved_horn_mesh(side: float, horn_len: float, tilt_deg: float, sweep_back: float = 0.72) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var rx: Array[float] = []
	var rz: Array[float] = []
	var tilt_rad := deg_to_rad(tilt_deg)
	var steps := 7
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var out_x := side * (sin(tilt_rad) * horn_len * pow(t, 0.92))
		var up_y := horn_len * (0.85 * t - 0.14 * t * t)
		var back_z := horn_len * sweep_back * pow(t, 1.35)
		pts.append(Vector3(out_x, up_y - 0.014, back_z))
		var ridge := 1.0 + (0.14 * sin(t * TAU * 3.0) if i > 0 and i < steps - 1 else 0.0)
		var base_r := lerpf(0.029 if i == 0 else 0.023, 0.004, pow(t, 0.85)) * ridge
		rx.append(base_r)
		rz.append(base_r * 1.12)
	return _build_sculpted_tube_array(pts, rx, rz, 8)

func _build_pointed_ear_mesh(side: float, ear_len: float, fin_like: bool = false) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var rx: Array[float] = []
	var rz: Array[float] = []
	var steps := 6
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		# Root embeds 1.8cm into temple (t=0 at -side*0.018), sweeping outward, slightly upward, and backward (+Z).
		var px := side * lerpf(-0.018, ear_len * 0.82, t)
		var py := ear_len * (0.28 * t + (0.10 * sin(t * PI) if fin_like else 0.0))
		var pz := ear_len * (0.58 * pow(t, 1.1))
		pts.append(Vector3(px, py, pz))
		var w_y := lerpf(0.026 if fin_like else 0.022, 0.004, pow(t, 0.9))
		var w_x := lerpf(0.015, 0.003, pow(t, 0.9))
		rx.append(w_x)
		rz.append(w_y * (1.28 if fin_like else 1.0))
	return _build_sculpted_tube_array(pts, rx, rz, 8)

func _build_dorsal_fin_mesh() -> ArrayMesh:
	var fin := ArrayMesh.new()
	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var indices: Array[int] = []
	# Root curve embeds into thoracic spine (Z = -0.025) from lumbar (-0.15) up to upper-back (+0.14), never sticking out the neck.
	var base_pts: Array[Vector3] = [
		Vector3(0.0, -0.15, -0.025),
		Vector3(0.0, -0.07, -0.022),
		Vector3(0.0, 0.01, -0.020),
		Vector3(0.0, 0.09, -0.022),
		Vector3(0.0, 0.14, -0.030)
	]
	var crest_pts: Array[Vector3] = [
		Vector3(0.0, -0.14, 0.035),
		Vector3(0.0, -0.05, 0.095),
		Vector3(0.0, 0.03, 0.138),
		Vector3(0.0, 0.11, 0.160),
		Vector3(0.0, 0.16, 0.090)
	]
	var n := base_pts.size()
	for side_x in [-1.0, 1.0]:
		var b_start := verts.size()
		for i in range(n):
			var half_t := lerpf(0.014, 0.009, float(i) / float(n - 1))
			verts.append(base_pts[i] + Vector3(side_x * half_t, 0.0, 0.0))
			norms.append(Vector3(side_x, 0.0, 0.0))
			uvs.append(Vector2(0.0, float(i) / float(n - 1)))
			verts.append(crest_pts[i] + Vector3(side_x * 0.003, 0.0, 0.0))
			norms.append(Vector3(side_x * 0.9, 0.0, 0.4).normalized())
			uvs.append(Vector2(1.0, float(i) / float(n - 1)))
		for i in range(n - 1):
			var i00 := b_start + i * 2
			var i01 := i00 + 1
			var i10 := i00 + 2
			var i11 := i00 + 3
			var out_d := Vector3(side_x, 0.0, 0.0)
			_st_add_tri_outward(null, verts, norms, indices, i00, i10, i11, out_d)
			_st_add_tri_outward(null, verts, norms, indices, i00, i11, i01, out_d)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(verts.size()):
		st.set_normal(norms[i].normalized() if norms[i].length_squared() > 1e-8 else Vector3.RIGHT)
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for idx in indices:
		st.add_index(idx)
	st.commit(fin)
	return fin

func _build_limb_plate_mesh(length: float, width: float, height: float, fin_sweep: bool = false) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var rx: Array[float] = []
	var rz: Array[float] = []
	var steps := 5
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var y_off := (t - 0.5) * length
		var z_off := (0.045 * sin(t * PI) + 0.028 * t) if fin_sweep else (0.012 * sin(t * PI))
		pts.append(Vector3(0.0, y_off, z_off - 0.015))
		var taper := 0.35 + 0.65 * sin(t * PI)
		rx.append(maxf(0.004, width * taper))
		rz.append(maxf(0.004, height * taper))
	return _build_sculpted_tube_array(pts, rx, rz, 6)

func _build_braided_beard_mesh() -> ArrayMesh:
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.015, 0.012),
		Vector3(0.0, -0.025, -0.010),
		Vector3(0.0, -0.075, -0.016),
		Vector3(0.0, -0.125, -0.010),
		Vector3(0.0, -0.165, -0.002)
	]
	var rx: Array[float] = [0.056, 0.050, 0.036, 0.022, 0.010]
	var rz: Array[float] = [0.030, 0.034, 0.028, 0.020, 0.010]
	return _build_sculpted_tube_array(pts, rx, rz, 8)

func _add_pointed_ears(mat: Material, ear_len: float = 0.12, fin_like: bool = false) -> void:
	var anat: Dictionary = _get_anatomy_metrics()
	var ear_base: Vector3 = anat.get("ear", Vector3(0.084, 0.092, 0.012)) as Vector3
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "RaceTrait_Ear_%s" % ("R" if side > 0.0 else "L")
		ear.mesh = _build_pointed_ear_mesh(side, ear_len * 0.80, fin_like)
		ear.position = Vector3(side * ear_base.x, ear_base.y, ear_base.z)
		ear.material_override = mat
		race_traits_root.add_child(ear)

func _build_dragon_wing_mesh(w_span: float, side: float) -> ArrayMesh:
	var wing_mesh := ArrayMesh.new()
	var s_len: float = maxf(0.45, w_span)

	# --- Surface 0: Scapular Root Collar + Tapered Wing Spars (Shoulder -> Elbow -> Carpus + Alula + 3 Curved Digits) ---
	var spar_verts: Array[Vector3] = []
	var spar_norms: Array[Vector3] = []
	var spar_uvs: Array[Vector2] = []
	var spar_indices: Array[int] = []

	var p_socket := Vector3(-side * 0.015, -0.015, -0.045)
	var p_root := Vector3(0.0, 0.0, 0.0)
	var p_elbow := Vector3(side * 0.18 * s_len, 0.22, -0.02)
	var p_carpus := Vector3(side * 0.42 * s_len, 0.36, 0.05)
	var p_alula := Vector3(side * 0.46 * s_len, 0.44, -0.03)
	var d1_pts: Array[Vector3] = [p_carpus, Vector3(side * 0.72 * s_len, 0.42, 0.08), Vector3(side * 1.02 * s_len, 0.30, 0.14)]
	var d2_pts: Array[Vector3] = [p_carpus, Vector3(side * 0.70 * s_len, 0.18, 0.09), Vector3(side * 0.94 * s_len, -0.06, 0.15)]
	var d3_pts: Array[Vector3] = [p_carpus, Vector3(side * 0.52 * s_len, -0.04, 0.08), Vector3(side * 0.62 * s_len, -0.32, 0.12)]

	var spar_chains: Array = [
		[[p_socket, p_root, p_elbow, p_carpus], [0.050, 0.036, 0.022, 0.018]],
		[[p_carpus, p_alula], [0.014, 0.004]],
		[d1_pts, [0.016, 0.011, 0.004]],
		[d2_pts, [0.015, 0.010, 0.004]],
		[d3_pts, [0.014, 0.009, 0.004]]
	]
	for chain in spar_chains:
		var pts: Array = chain[0]
		var rads: Array = chain[1]
		var base: int = spar_verts.size()
		var n_seg: int = 8
		var n_pts: int = pts.size()
		for i in range(n_pts):
			var c: Vector3 = pts[i]
			var r: float = float(rads[i])
			var t: Vector3 = (pts[1] - pts[0]) if i == 0 else ((pts[n_pts - 1] - pts[n_pts - 2]) if i == n_pts - 1 else (pts[i + 1] - pts[i - 1]))
			t = t.normalized() if t.length_squared() > 1e-8 else Vector3.RIGHT
			var ref := Vector3.FORWARD if absf(t.z) < 0.85 else Vector3.UP
			var u_ax: Vector3 = t.cross(ref).normalized()
			var v_ax: Vector3 = u_ax.cross(t).normalized()
			for k in range(n_seg):
				var ang: float = (float(k) / float(n_seg)) * TAU
				var off: Vector3 = (u_ax * cos(ang) + v_ax * sin(ang)) * r
				spar_verts.append(c + off)
				spar_norms.append(off.normalized())
				spar_uvs.append(Vector2(float(k) / float(n_seg), float(i) / float(maxi(1, n_pts - 1))))
		for i in range(n_pts - 1):
			var ctr: Vector3 = ((pts[i] as Vector3) + (pts[i + 1] as Vector3)) * 0.5
			for k in range(n_seg):
				var k2: int = (k + 1) % n_seg
				var i00: int = base + i * n_seg + k
				var i01: int = base + i * n_seg + k2
				var i10: int = base + (i + 1) * n_seg + k
				var i11: int = base + (i + 1) * n_seg + k2
				var out_d: Vector3 = (spar_verts[i00] + spar_verts[i11]) * 0.5 - ctr
				_st_add_tri_outward(null, spar_verts, spar_norms, spar_indices, i00, i10, i11, out_d)
				_st_add_tri_outward(null, spar_verts, spar_norms, spar_indices, i00, i11, i01, out_d)

	var st_spar := SurfaceTool.new()
	st_spar.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(spar_verts.size()):
		st_spar.set_normal(spar_norms[i].normalized() if spar_norms[i].length_squared() > 1e-8 else Vector3.UP)
		st_spar.set_uv(spar_uvs[i])
		st_spar.add_vertex(spar_verts[i])
	for idx in spar_indices:
		st_spar.add_index(idx)
	st_spar.commit(wing_mesh)

	# --- Surface 1: Scalloped Membrane Webs (iu == 0 fan triangle to prevent degenerate tris) ---
	var mem_verts: Array[Vector3] = []
	var mem_norms: Array[Vector3] = []
	var mem_uvs: Array[Vector2] = []
	var mem_indices: Array[int] = []

	# Flank curves inward into the mid-lower back beside the spine so it never floats off the waist.
	var p_flank := Vector3(-side * 0.035, -0.24, -0.025)
	var web_bays: Array = [
		[p_carpus, d1_pts[2], d2_pts[2], 0.028],
		[p_carpus, d2_pts[2], d3_pts[2], 0.032],
		[p_elbow, d3_pts[2], p_flank, 0.036]
	]
	var grid_n: int = 4
	for bay in web_bays:
		var apex: Vector3 = bay[0]
		var edge_a: Vector3 = bay[1]
		var edge_b: Vector3 = bay[2]
		var scallop: float = float(bay[3])
		var apex_idx: int = mem_verts.size()
		mem_verts.append(apex)
		mem_norms.append(Vector3.ZERO)
		mem_uvs.append(Vector2(0.5, 0.0))

		var rows: Array = []
		for iu in range(1, grid_n + 1):
			var u: float = float(iu) / float(grid_n)
			var row_idxs: Array[int] = []
			for iv in range(grid_n + 1):
				var v: float = float(iv) / float(grid_n)
				var pt_edge: Vector3 = edge_a.lerp(edge_b, v)
				var pt: Vector3 = apex.lerp(pt_edge, u)
				# Catenary scallop inward on trailing edge + subtle airfoil camber
				var edge_arc: float = sin(v * PI)
				pt += (apex - pt_edge).normalized() * (scallop * u * u * edge_arc)
				pt.z -= 0.018 * sin(u * PI) * edge_arc
				row_idxs.append(mem_verts.size())
				mem_verts.append(pt)
				mem_norms.append(Vector3.ZERO)
				mem_uvs.append(Vector2(v, u))
			rows.append(row_idxs)

		var face_hint: Vector3 = (edge_a - apex).cross(edge_b - apex)
		if face_hint.z < 0.0:
			face_hint = -face_hint
		# iu == 0 fan triangles (no degenerate quad!)
		var row0: Array = rows[0]
		for iv in range(grid_n):
			_st_add_tri_outward(null, mem_verts, mem_norms, mem_indices, apex_idx, int(row0[iv]), int(row0[iv + 1]), face_hint)
		# iu >= 1 quad strips
		for iu in range(rows.size() - 1):
			var r_a: Array = rows[iu]
			var r_b: Array = rows[iu + 1]
			for iv in range(grid_n):
				var i00: int = int(r_a[iv])
				var i01: int = int(r_a[iv + 1])
				var i10: int = int(r_b[iv])
				var i11: int = int(r_b[iv + 1])
				_st_add_tri_outward(null, mem_verts, mem_norms, mem_indices, i00, i10, i11, face_hint)
				_st_add_tri_outward(null, mem_verts, mem_norms, mem_indices, i00, i11, i01, face_hint)

	var st_mem := SurfaceTool.new()
	st_mem.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(mem_verts.size()):
		st_mem.set_normal(mem_norms[i].normalized() if mem_norms[i].length_squared() > 1e-8 else Vector3.BACK)
		st_mem.set_uv(mem_uvs[i])
		st_mem.add_vertex(mem_verts[i])
	for idx in mem_indices:
		st_mem.add_index(idx)
	st_mem.commit(wing_mesh)
	return wing_mesh

func _rebuild_race_traits(race_name: String, skin_col: Color, accent_mat: Material, hair_mat: Material) -> void:
	_wing_anim_entries.clear()
	for root_n in [race_traits_root, attach_chest, attach_left_upper_arm, attach_right_upper_arm, attach_left_arm, attach_right_arm]:
		if root_n == null or not is_instance_valid(root_n):
			continue
		var kids: Array[Node] = root_n.get_children()
		for c in kids:
			if root_n == race_traits_root or String(c.name).begins_with("RaceTrait_"):
				root_n.remove_child(c)
				NodeUtils.clear_meshes_recursive(c)
				c.queue_free()

	var anat: Dictionary = _get_anatomy_metrics()
	var horn_root_v: Vector3 = anat.get("horn_root", Vector3(0.055, 0.172, -0.018)) as Vector3
	var cheek_v: Vector3 = anat.get("cheek", Vector3(0.052, 0.074, -0.086)) as Vector3
	var chin_v: Vector3 = anat.get("chin", Vector3(0.0, -0.052, -0.064)) as Vector3
	var wing_root_v: Vector3 = anat.get("wing_root", Vector3(0.086, 0.085, 0.118)) as Vector3
	var back_z: float = float(anat.get("back_z", 0.125))
	var chest_y_mid: float = float(anat.get("chest_y_mid", 0.02))
	var forearm_r: float = float(anat.get("forearm_r", 0.042))
	var upper_arm_r: float = float(anat.get("upper_arm_r", 0.054))
	var is_fem: bool = bool(anat.get("is_female", false))
	var chest_align := _get_char_space_alignment("Chest")

	var skin_mat := make_pbr_mat(_floor_skin_srgb(skin_col), 0.58, 0.35)
	match race_name:
		"Dragonborn":
			var v: Dictionary = GameCatalog.DRAGONBORN_SUBTLE_VARIANTS[_dragonborn_variant % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()]
			var scale_col: Color = _floor_skin_srgb(skin_col.lerp(v["scale_tint"], 0.45))
			var scale_mat := make_pbr_mat(scale_col, 0.38, 0.55, 0.35)
			var horn_mat := make_pbr_mat(Color(0.22, 0.18, 0.16), 0.42, 0.45, 0.25)
			var wing_mat := make_pbr_mat(_floor_skin_srgb(scale_col.darkened(0.22)), 0.48, 0.5, 0.15)
			wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var mark_mat := make_pbr_mat(Color(0.92, 0.74, 0.26), 0.3, 0.6, 0.4)

			_add_pointed_ears(skin_mat, 0.12, false)
			for side in [-1.0, 1.0]:
				for row in [0, 1]:
					var mark := MeshInstance3D.new()
					mark.name = "RaceTrait_CheekMark"
					var mb := BoxMesh.new()
					mb.size = Vector3(0.026, 0.007, 0.009)
					mark.mesh = mb
					mark.position = Vector3(side * cheek_v.x, cheek_v.y - float(row) * 0.017, cheek_v.z + 0.002)
					mark.rotation_degrees = Vector3(0.0, -side * 24.0, side * 14.0)
					mark.material_override = mark_mat
					race_traits_root.add_child(mark)

				var horn := MeshInstance3D.new()
				horn.name = "RaceTrait_Horn_%s" % ("R" if side > 0.0 else "L")
				horn.mesh = _build_curved_horn_mesh(side, float(v["horn_len"]) * 0.90, float(v["horn_tilt"]), 0.68)
				horn.position = Vector3(side * horn_root_v.x, horn_root_v.y, horn_root_v.z)
				horn.material_override = horn_mat
				race_traits_root.add_child(horn)

				# Sculpted multi-spar + scalloped membrane Dragonborn wings rooted into scapulae (~35 deg dihedral)
				var w_span := float(v["wing_span"])
				var wing := MeshInstance3D.new()
				wing.name = "RaceTrait_Wing" if side < 0.0 else "RaceTrait_Wing_R"
				wing.mesh = _build_dragon_wing_mesh(w_span, side)
				var wing_local_xf := Transform3D(
					Basis.from_euler(Vector3(deg_to_rad(8.0), deg_to_rad(-side * 34.0), deg_to_rad(side * 12.0))),
					Vector3(side * wing_root_v.x, wing_root_v.y, wing_root_v.z)
				)
				var composed_wing_xf := Transform3D(chest_align, Vector3.ZERO) * wing_local_xf
				wing.transform = composed_wing_xf
				wing.set_surface_override_material(0, scale_mat)
				wing.set_surface_override_material(1, wing_mat)
				attach_chest.add_child(wing)
				_wing_anim_entries.append({"node": wing, "side": side, "base_basis": composed_wing_xf.basis})

				var att_uarm := attach_left_upper_arm if side < 0.0 else attach_right_upper_arm
				var u_canon := "LeftUpperArm" if side < 0.0 else "RightUpperArm"
				var l_canon := "LeftLowerArm" if side < 0.0 else "RightLowerArm"
				if att_uarm != null:
					var sh_scale := MeshInstance3D.new()
					sh_scale.name = "RaceTrait_ShoulderScale"
					sh_scale.mesh = _build_limb_plate_mesh(0.11, 0.030, 0.022, false)
					sh_scale.transform = _get_limb_bone_frame(u_canon, l_canon, side, 0.25, upper_arm_r * 0.85)
					sh_scale.material_override = scale_mat
					att_uarm.add_child(sh_scale)

				var att_arm := attach_left_arm if side < 0.0 else attach_right_arm
				var h_canon := "LeftHand" if side < 0.0 else "RightHand"
				if att_arm != null:
					var scale_pad := MeshInstance3D.new()
					scale_pad.name = "RaceTrait_Scale"
					scale_pad.mesh = _build_limb_plate_mesh(0.16, 0.024, 0.018, false)
					scale_pad.transform = _get_limb_bone_frame(l_canon, h_canon, side, 0.45, forearm_r * 0.82)
					scale_pad.material_override = scale_mat
					att_arm.add_child(scale_pad)
		"Ironforge Dwarf":
			var has_native_beard := _external_model_loaded and _current_body_type == "male" and (not is_vault_model_key(_external_model_key) or _external_model_key == "char_vm_blacksmith_npc")
			if not has_native_beard:
				if not is_fem:
					var beard := MeshInstance3D.new()
					beard.name = "RaceTrait_DwarfBeard"
					beard.mesh = _build_braided_beard_mesh()
					beard.position = chin_v
					beard.material_override = hair_mat
					race_traits_root.add_child(beard)
					var clasp := MeshInstance3D.new()
					clasp.name = "RaceTrait_BeardClasp"
					var cm := TorusMesh.new()
					cm.inner_radius = 0.018
					cm.outer_radius = 0.026
					clasp.mesh = cm
					clasp.position = chin_v + Vector3(0.0, -0.095, -0.014)
					clasp.rotation_degrees.x = 90.0
					clasp.material_override = accent_mat
					race_traits_root.add_child(clasp)
				else:
					# Sculpted dwarven side-braids with gold rings framing cheeks without mouth clipping.
					for side in [-1.0, 1.0]:
						var braid := MeshInstance3D.new()
						braid.name = "RaceTrait_DwarfBraid"
						braid.mesh = _build_limb_plate_mesh(0.16, 0.018, 0.016, false)
						braid.position = Vector3(side * (cheek_v.x + 0.026), cheek_v.y - 0.05, cheek_v.z + 0.048)
						braid.material_override = hair_mat
						race_traits_root.add_child(braid)
						var ring := MeshInstance3D.new()
						var rm := TorusMesh.new()
						rm.inner_radius = 0.014
						rm.outer_radius = 0.020
						ring.mesh = rm
						ring.position = Vector3(side * (cheek_v.x + 0.026), cheek_v.y - 0.11, cheek_v.z + 0.048)
						ring.rotation_degrees.x = 90.0
						ring.material_override = accent_mat
						race_traits_root.add_child(ring)
		"Elf-Descendant", "Sanguine":
			_add_pointed_ears(skin_mat, 0.13, false)
		"Mermen":
			var fin_mat := make_pbr_mat(Color(0.18, 0.78, 0.76), 0.30, 0.55, 0.40)
			fin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_add_pointed_ears(fin_mat, 0.14, true)
			var dorsal := MeshInstance3D.new()
			dorsal.name = "RaceTrait_Dorsal"
			dorsal.mesh = _build_dorsal_fin_mesh()
			dorsal.transform = Transform3D(chest_align, chest_align * Vector3(0.0, chest_y_mid, back_z))
			dorsal.material_override = fin_mat
			attach_chest.add_child(dorsal)
			for side_sign in [-1.0, 1.0]:
				var att_arm := attach_left_arm if side_sign < 0.0 else attach_right_arm
				var l_canon := "LeftLowerArm" if side_sign < 0.0 else "RightLowerArm"
				var h_canon := "LeftHand" if side_sign < 0.0 else "RightHand"
				if att_arm != null:
					var arm_fin := MeshInstance3D.new()
					arm_fin.name = "RaceTrait_ArmFin"
					arm_fin.mesh = _build_limb_plate_mesh(0.19, 0.010, 0.048, true)
					arm_fin.transform = _get_limb_bone_frame(l_canon, h_canon, side_sign, 0.52, forearm_r * 0.72)
					arm_fin.material_override = fin_mat
					att_arm.add_child(arm_fin)
		"Abyss-Blood":
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				horn.name = "RaceTrait_AbyssHorn_%s" % ("R" if side > 0.0 else "L")
				horn.mesh = _build_curved_horn_mesh(side, 0.15, 22.0, 0.62)
				horn.position = Vector3(side * (horn_root_v.x - 0.004), horn_root_v.y - 0.008, horn_root_v.z - 0.004)
				horn.material_override = accent_mat
				race_traits_root.add_child(horn)
