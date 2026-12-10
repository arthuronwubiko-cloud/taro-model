class_name PlayerController
extends CharacterBody3D

## Blox Fruits + Standard 3rd-Person Action Controller with:
## - Automatic Plug-and-Play Controller Support (PS5 DualSense, Xbox, Switch Pro, any standard gamepad)
## - Hogwarts Legacy-Style Live 3D Face, Hair, Skin, Build & Starter Equipment Customizer Preview
## - Hotbar [1] Combat, [2] Acquired Weapon, [3] Acquired Grappling Hook, [4] Arcane Path Power
## - LMB / R2 = Attack / Shoot / Grapple | Hold RMB / L2 = Standard Over-the-Shoulder Aim (ADS) & Aim-Glide
## - Z / X / C (D-Pad Left/Up/Right) = Blox Fruits Skills | V (D-Pad Down) = Bloodline | F (Y/Triangle) = Parry
## - E (X/Square) = Proximity Interact (Forge, Cauldron, Merchant, Steam-Car) | Q (R3) = Quick-Dash

signal status_message(msg: String)
signal interact_station_requested(station_id: String)
signal controller_menu_requested(menu_name: String)
signal combat_hit_landed(enemy: EnemyEntity)

const BASE_SPEED := 7.5
const SPRINT_SPEED := 12.2
const CROUCH_SPEED := 4.2
const CAR_SPEED := 24.0
const JUMP_VELOCITY := 7.2
const BULLET_JUMP_VELOCITY := 14.5
const GRAVITY := 20.0
const STICK_DEADZONE := 0.16 # legacy fallback; live values come from SettingsSystem controller tab

const INTERACT_STATIONS := [
	{"id": "forge", "label": "Realistic Forge", "pos": Vector3(-8, 0.6, -6), "range": 5.5},
	{"id": "cauldron", "label": "Ritual Cauldron", "pos": Vector3(8, 0.7, -6), "range": 5.5},
	{"id": "merchant", "label": "Merchant Shop", "pos": Vector3(11, 1.2, 6), "range": 6.0}
]

var progression: ProgressionSystem
var combat: CombatAndCraftingSystem
var racial: RacialAbilityController
var world: WorldManager
var crossplay: OnlineCrossplayAndMobileSystem
var teleport_system: TeleportSystem
var story_system: StoryAndFactionSystem
var dialogue_system: DialogueAndVoiceSystem
var aura_haki: AuraHakiSystem
var skill_tree: SkillTreeSystem
var _pre_haki_materials: Dictionary = {} # MeshInstance3D -> outfit Material captured before Armament coating

var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var preview_camera: Camera3D

# ARK / Anime + Hogwarts Legacy-style customizable 3D rig
var avatar_root: Node3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var left_shoulder: Node3D
var right_shoulder: Node3D
var left_hip: Node3D
var right_hip: Node3D
var head_joint: Node3D
var weapon_joint: Node3D
var head_mesh: MeshInstance3D
var jaw_mesh: MeshInstance3D
var brow_mesh: MeshInstance3D
var eye_meshes: Array[MeshInstance3D] = []
var hair_mesh: MeshInstance3D
var headgear_root: Node3D
var facial_feature_root: Node3D
var race_traits_root: Node3D
var dragonborn_variant_idx: int = 0
var torso_mesh: MeshInstance3D
var coat_mesh: MeshInstance3D
var sash_mesh: MeshInstance3D
var weapon_mesh: MeshInstance3D
var torch_light: OmniLight3D
var grapple_rope: MeshInstance3D
var walk_cycle: float = 0.0

enum CameraPerspective { FIRST_PERSON, THIRD_PERSON_BACK, THIRD_PERSON_FRONT }

var mouse_sensitivity := 0.0028
var controller_look_speed := 2.6
var invert_y: bool = false # mouse look

# Controller tab (pushed by SettingsSystem.apply_controller — see ControllerConfig)
var pad_bindings: Dictionary = ControllerConfig.default_bindings()
var pad_look_sens_x: float = 1.0
var pad_look_sens_y: float = 1.0
var pad_ads_sens: float = 0.8
var pad_invert_x: bool = false
var pad_invert_y: bool = false
var pad_left_deadzone: float = 0.10
var pad_right_deadzone: float = 0.08
var pad_outer_deadzone: float = 0.95
var pad_response_curve: String = "Dynamic"
var pad_trigger_threshold: float = 0.30
var pad_southpaw: bool = false
var pad_flip_bumpers_triggers: bool = false
var pad_sprint_hold: bool = false
var pad_crouch_toggle: bool = false
var pad_aim_toggle: bool = false
var pad_vibration_strength: float = 0.75
var pad_aim_assist_strength: float = 0.5
var _pad_crouch_latched: bool = false
var _pad_aim_latched: bool = false
var _prev_lt_pressed: bool = false
var base_fov: float = 75.0
var camera_distance: float = 4.6
var camera_bob_strength: float = 1.0
var reduced_motion: bool = false
var shift_lock_enabled: bool = true
var shift_lock_active: bool = true
var _cam_base_y: float = 1.62
var speed_multiplier: float = 1.0
var camera_perspective: int = CameraPerspective.THIRD_PERSON_BACK
var creative_mode: bool = false
var is_flying: bool = false
var god_mode: bool = false
var compass_auto_move: bool = false
var compass_paused: bool = false
var compass_move_dir: Vector3 = Vector3.ZERO
var compass_target_label: String = ""
var _last_space_tap_ms: int = 0
var ui_blocking_input: bool = true

var is_crouching: bool = false
var is_aim_gliding: bool = false
var aim_glide_timer: float = 2.6
var active_vehicle: Dictionary = {} # Empty when on foot; else {id, name, type, node}
var active_mount: EnemyEntity = null
var build_mode_active: bool = false
const BUILD_TOOLS: Array[String] = ["dig", "raise", "block", "wall", "torch", "bed", "portal"]
var build_tool_index: int = 2
var respawn_position: Vector3 = Vector3(0.0, 2.0, 4.0)
var _build_preview_node: MeshInstance3D = null
var current_region: String = "Dawnlight Hub Plaza"
var is_grappling: bool = false
var grapple_point: Vector3 = Vector3.ZERO
var grapple_length: float = 12.0
var attack_cooldown: float = 0.0
var dash_cooldown: float = 0.0
var torch_enabled: bool = false

# Dynamic Fight Mechanics (Epic Fight / Hogwarts Legacy / Hammerwatch)
var combo_step: int = 0 # 0, 1, 2 -> 3-Hit Melee Combo Chain
var combo_reset_timer: float = 0.0
var swing_anim_timer: float = 0.0
var motion_elapsed: float = 0.0
var motion_duration: float = 0.0
var motion_active: bool = false
var melee_impact_pending: bool = false
var active_motion_profile: Dictionary = {}
var dodge_iframe_timer: float = 0.0
var perfect_dodge_buff_timer: float = 0.0
var spell_weave_timer: float = 0.0
var rift_ambush_timer: float = 0.0
var duelist_crit_timer: float = 0.0
var archon_buff_timer: float = 0.0
var appearance_state: Dictionary = {}
var _base_coat_color: Color = Color(0.14, 0.17, 0.25)
var locked_target: EnemyEntity = null
var camera_shake_strength: float = 0.0
var camera_shake_timer: float = 0.0
var camera_shake_enabled: bool = true
var combat_cues_enabled: bool = true
var combat_feedback: CombatFeedbackSystem
var _network_action_nonce: int = 0

# Controller trigger edge detection
var _prev_r2_pressed: bool = false
var _controller_sprint_toggle: bool = false

func set_creative_mode(enabled: bool) -> void:
	creative_mode = enabled
	god_mode = enabled
	if not enabled:
		is_flying = false

func set_camera_perspective(mode: int) -> void:
	camera_perspective = clampi(mode, 0, 2)
	if avatar_root and (preview_camera == null or not preview_camera.current):
		avatar_root.visible = (camera_perspective != CameraPerspective.FIRST_PERSON)
	if cam_pivot:
		cam_pivot.rotation.y = PI if camera_perspective == CameraPerspective.THIRD_PERSON_FRONT else 0.0
	var names := ["First-Person View", "Third-Person Back View", "Third-Person Front View"]
	status_message.emit("Camera [F5]: %s" % names[camera_perspective])

func cycle_camera_perspective() -> void:
	set_camera_perspective((camera_perspective + 1) % 3)

func setup(
	prog: ProgressionSystem,
	comb: CombatAndCraftingSystem,
	rac: RacialAbilityController,
	wld: WorldManager,
	net: OnlineCrossplayAndMobileSystem,
	tp_sys: TeleportSystem = null,
	st_sys: StoryAndFactionSystem = null,
	dlg_sys: DialogueAndVoiceSystem = null,
	haki_sys: AuraHakiSystem = null,
	skill_sys: SkillTreeSystem = null
) -> void:
	progression = prog
	combat = comb
	racial = rac
	world = wld
	crossplay = net
	teleport_system = tp_sys
	story_system = st_sys
	dialogue_system = dlg_sys
	aura_haki = haki_sys
	skill_tree = skill_sys
	if aura_haki:
		aura_haki.armament_stage_changed.connect(_refresh_armament_aura_visual)

	_build_player_visuals_and_camera()
	if combat:
		combat.loadout_changed.connect(refresh_weapon_visual)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	refresh_weapon_visual()
	set_preview_mode(true)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		status_message.emit("Controller Connected: %s (Plug & Play Ready!)" % Input.get_joy_name(device))
	else:
		status_message.emit("Controller Disconnected.")

func _make_anime_mat(col: Color, rough: float = 0.55, rim: float = 0.45, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	mat.rim_enabled = true
	mat.rim = rim
	mat.rim_tint = 0.35
	return mat

func _build_player_visuals_and_camera() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.85
	col.shape = cap
	col.position.y = 0.95
	add_child(col)

	avatar_root = Node3D.new()
	avatar_root.name = "ArkAnimeAvatar"
	add_child(avatar_root)

	var skin_mat := _make_anime_mat(Color(0.38, 0.24, 0.16), 0.58, 0.35)
	var hair_mat := _make_anime_mat(Color(0.08, 0.08, 0.10), 0.42, 0.65)
	var coat_mat := _make_anime_mat(Color(0.14, 0.17, 0.25), 0.68, 0.5)
	var accent_mat := _make_anime_mat(Color(0.78, 0.64, 0.26), 0.42, 0.5, 0.35)
	var trouser_mat := _make_anime_mat(Color(0.10, 0.11, 0.14), 0.78, 0.25)

	# Torso + Tribal/Victorian Coat + Sash Accent
	torso_mesh = MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.56, 0.64, 0.30)
	torso_mesh.mesh = tbox
	torso_mesh.position = Vector3(0.0, 1.12, 0.0)
	torso_mesh.material_override = coat_mat
	avatar_root.add_child(torso_mesh)

	sash_mesh = MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.60, 0.16, 0.33)
	sash_mesh.mesh = sbox
	sash_mesh.position = Vector3(0.0, 1.36, 0.0)
	sash_mesh.material_override = accent_mat
	avatar_root.add_child(sash_mesh)

	coat_mesh = MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.60, 0.46, 0.34)
	coat_mesh.mesh = cbox
	coat_mesh.position = Vector3(0.0, 0.68, 0.04)
	coat_mesh.material_override = coat_mat
	avatar_root.add_child(coat_mesh)

	# Sculpted Hogwarts Legacy-style Face (Head + Jaw + Brow + Eyes)
	head_joint = Node3D.new()
	head_joint.position = Vector3(0.0, 1.66, 0.0)
	avatar_root.add_child(head_joint)
	head_mesh = MeshInstance3D.new()
	var hsphere := SphereMesh.new()
	hsphere.radius = 0.20
	hsphere.height = 0.42
	head_mesh.mesh = hsphere
	head_mesh.position = Vector3.ZERO
	head_mesh.material_override = skin_mat
	head_joint.add_child(head_mesh)

	jaw_mesh = MeshInstance3D.new()
	var jbox := BoxMesh.new()
	jbox.size = Vector3(0.24, 0.14, 0.22)
	jaw_mesh.mesh = jbox
	jaw_mesh.position = Vector3(0.0, -0.12, -0.04)
	jaw_mesh.material_override = skin_mat
	head_joint.add_child(jaw_mesh)

	brow_mesh = MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(0.24, 0.032, 0.05)
	brow_mesh.mesh = bbox
	brow_mesh.position = Vector3(0.0, 0.05, -0.175)
	brow_mesh.material_override = hair_mat
	head_joint.add_child(brow_mesh)

	eye_meshes.clear()
	for ex in [-0.075, 0.075]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.029
		es.height = 0.058
		eye.mesh = es
		eye.position = Vector3(ex, 0.01, -0.185)
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.95, 0.78, 0.28)
		emat.emission_enabled = true
		emat.emission = Color(0.95, 0.78, 0.28)
		emat.emission_energy_multiplier = 0.75
		eye.material_override = emat
		head_joint.add_child(eye)
		eye_meshes.append(eye)

	# Hair + Dynamic Headgear anchor
	hair_mesh = MeshInstance3D.new()
	var hair_sphere := SphereMesh.new()
	hair_sphere.radius = 0.225
	hair_sphere.height = 0.34
	hair_mesh.mesh = hair_sphere
	hair_mesh.position = Vector3(0.0, 0.08, 0.03)
	hair_mesh.material_override = hair_mat
	head_joint.add_child(hair_mesh)

	headgear_root = Node3D.new()
	headgear_root.position = Vector3(0.0, 0.18, 0.0)
	head_joint.add_child(headgear_root)

	facial_feature_root = Node3D.new()
	head_joint.add_child(facial_feature_root)

	race_traits_root = Node3D.new()
	avatar_root.add_child(race_traits_root)
	dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()

	# Articulated shoulder and hip joints. The visible meshes remain children
	# of their joints so movement and attacks rotate around believable pivots.
	var arm_mesh_res := CapsuleMesh.new()
	arm_mesh_res.radius = 0.095
	arm_mesh_res.height = 0.62
	left_shoulder = Node3D.new()
	left_shoulder.position = Vector3(-0.38, 1.10, 0.0)
	avatar_root.add_child(left_shoulder)
	left_arm = MeshInstance3D.new()
	left_arm.mesh = arm_mesh_res
	left_arm.material_override = coat_mat
	left_shoulder.add_child(left_arm)

	right_shoulder = Node3D.new()
	right_shoulder.position = Vector3(0.38, 1.10, 0.0)
	avatar_root.add_child(right_shoulder)
	right_arm = MeshInstance3D.new()
	right_arm.mesh = arm_mesh_res
	right_arm.material_override = coat_mat
	right_shoulder.add_child(right_arm)

	var leg_mesh_res := CapsuleMesh.new()
	leg_mesh_res.radius = 0.11
	leg_mesh_res.height = 0.78
	left_hip = Node3D.new()
	left_hip.position = Vector3(-0.15, 0.42, 0.0)
	avatar_root.add_child(left_hip)
	left_leg = MeshInstance3D.new()
	left_leg.mesh = leg_mesh_res
	left_leg.material_override = trouser_mat
	left_hip.add_child(left_leg)

	right_hip = Node3D.new()
	right_hip.position = Vector3(0.15, 0.42, 0.0)
	avatar_root.add_child(right_hip)
	right_leg = MeshInstance3D.new()
	right_leg.mesh = leg_mesh_res
	right_leg.material_override = trouser_mat
	right_hip.add_child(right_leg)

	weapon_joint = Node3D.new()
	weapon_joint.position = Vector3(0.0, -0.08, -0.10)
	right_shoulder.add_child(weapon_joint)
	weapon_mesh = MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(0.11, 0.13, 1.05)
	weapon_mesh.mesh = wbox
	weapon_mesh.position = Vector3(0.0, 0.0, -0.62)
	weapon_joint.add_child(weapon_mesh)

	torch_light = OmniLight3D.new()
	torch_light.position = Vector3(-0.55, 1.35, -0.45)
	torch_light.light_color = Color(1.0, 0.72, 0.32)
	torch_light.light_energy = 2.6
	torch_light.omni_range = 16.0
	torch_light.visible = false
	add_child(torch_light)

	grapple_rope = MeshInstance3D.new()
	var rope_cyl := CylinderMesh.new()
	rope_cyl.top_radius = 0.03
	rope_cyl.bottom_radius = 0.03
	rope_cyl.height = 1.0
	grapple_rope.mesh = rope_cyl
	grapple_rope.visible = false
	add_child(grapple_rope)

	# Gameplay over-the-shoulder camera
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.62, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 4.6
	spring_arm.position = Vector3(0.55, 0.2, 0.0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.far = 900.0
	spring_arm.add_child(camera)

	# Hogwarts Legacy-style front-facing Character Creator preview camera (framed on right side)
	preview_camera = Camera3D.new()
	preview_camera.position = Vector3(-0.85, 1.45, -2.55)
	preview_camera.rotation_degrees = Vector3(-5.0, 180.0, 0.0)
	preview_camera.fov = 52.0
	add_child(preview_camera)

func set_preview_mode(enabled: bool) -> void:
	if enabled and preview_camera:
		if avatar_root:
			avatar_root.visible = true
		preview_camera.current = true
	elif camera:
		if avatar_root:
			avatar_root.rotation.y = 0.0
			avatar_root.visible = (camera_perspective != CameraPerspective.FIRST_PERSON)
		camera.current = true

func set_preview_rotation(degrees: float) -> void:
	if avatar_root:
		avatar_root.rotation.y = deg_to_rad(degrees)

func apply_full_appearance(cfg: Dictionary) -> void:
	if cfg.has("state") and cfg["state"] is Dictionary:
		appearance_state = (cfg["state"] as Dictionary).duplicate()
	elif cfg.has("race"):
		appearance_state["race"] = String(cfg["race"])
	var skin_col: Color = cfg.get("skin", Color(0.38, 0.24, 0.16))
	var hair_col: Color = cfg.get("hair_color", Color(0.08, 0.08, 0.10))
	var hair_style: String = String(cfg.get("hair_style", "Victorian Swept"))
	var eye_col: Color = cfg.get("eye_color", Color(0.95, 0.78, 0.28))
	var build_scale: Vector3 = cfg.get("build", Vector3.ONE)
	var face: Dictionary = cfg.get("face", GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"])
	var palette: Dictionary = cfg.get("palette", GameCatalog.OUTFIT_PALETTES["Midnight Victorian"])
	var headgear: String = String(cfg.get("headgear", "None"))
	var facial_feature: String = String(cfg.get("facial_feature", "None"))
	var race_name: String = String(cfg.get("race", "Human"))

	# Race-specific stature (Dwarves are distinctly short & sturdy; Giants are tall)
	var race_scale := Vector3.ONE
	match race_name:
		"Ironforge Dwarf":
			race_scale = Vector3(1.08, 0.72, 1.08)
		"Giant-Kin":
			race_scale = Vector3(1.14, 1.18, 1.14)
		"Elf-Descendant":
			race_scale = Vector3(0.95, 1.05, 0.95)
		"Dragonborn":
			race_scale = Vector3(1.04, 1.06, 1.04)

	var jitter: Vector3 = GameCatalog.RACE_SUBTLE_SCALE_JITTER[dragonborn_variant_idx % GameCatalog.RACE_SUBTLE_SCALE_JITTER.size()]
	if avatar_root:
		avatar_root.scale = build_scale * race_scale * jitter

	var skin_mat := _make_anime_mat(skin_col, 0.58, 0.35)
	var hair_mat := _make_anime_mat(hair_col, 0.42, 0.65)
	_base_coat_color = Color(palette.get("coat", Color(0.14, 0.17, 0.25)))
	var coat_col := _base_coat_color
	var armored := combat != null and not combat.equipped_armor.is_empty()
	if armored:
		coat_col = Color(combat.equipped_armor.get("color", _base_coat_color))
	var coat_mat := _make_anime_mat(coat_col, 0.55 if armored else 0.66, 0.5, 0.25 if armored else 0.0)
	var accent_mat := _make_anime_mat(palette["accent"], 0.40, 0.5, 0.35)

	if head_mesh:
		head_mesh.material_override = skin_mat
		head_mesh.scale = face.get("head_scale", Vector3.ONE)
	if jaw_mesh:
		jaw_mesh.material_override = skin_mat
		jaw_mesh.scale = face.get("jaw_scale", Vector3(0.86, 0.65, 0.84))
	if brow_mesh:
		brow_mesh.material_override = hair_mat
		brow_mesh.position.y = float(face.get("brow_y", 1.71)) - 1.66

	var esize := float(face.get("eye_size", 0.029))
	for e in eye_meshes:
		var em := SphereMesh.new()
		em.radius = esize
		em.height = esize * 2.0
		e.mesh = em
		var emat := StandardMaterial3D.new()
		emat.albedo_color = eye_col
		emat.emission_enabled = true
		emat.emission = eye_col
		emat.emission_energy_multiplier = 0.75
		e.material_override = emat

	if hair_mesh:
		hair_mesh.material_override = hair_mat
		match hair_style:
			"Spiky Anime", "Messy Shonen":
				hair_mesh.scale = Vector3(1.18, 1.24, 1.20)
				hair_mesh.position = Vector3(0.0, 0.12, 0.02)
			"Braided Crown", "Samurai Topknot":
				hair_mesh.scale = Vector3(1.06, 1.18, 1.06)
				hair_mesh.position = Vector3(0.0, 0.14, 0.03)
			"Long Mystic", "Twin Anime Tails":
				hair_mesh.scale = Vector3(1.10, 1.62, 1.16)
				hair_mesh.position = Vector3(0.0, -0.06, 0.08)
			"Locs / Dreadlocks":
				hair_mesh.scale = Vector3(1.18, 1.48, 1.22)
				hair_mesh.position = Vector3(0.0, 0.0, 0.06)
			"Afro Halo":
				hair_mesh.scale = Vector3(1.38, 1.32, 1.38)
				hair_mesh.position = Vector3(0.0, 0.12, 0.02)
			"High Taper Fade":
				hair_mesh.scale = Vector3(0.96, 1.08, 0.98)
				hair_mesh.position = Vector3(0.0, 0.13, 0.01)
			"Slicked Aristocrat", "Swept Fringe":
				hair_mesh.scale = Vector3(1.04, 0.94, 1.16)
				hair_mesh.position = Vector3(0.0, 0.08, 0.04)
			_:
				hair_mesh.scale = Vector3(1.05, 1.0, 1.12)
				hair_mesh.position = Vector3(0.0, 0.08, 0.03)

	_pre_haki_materials.clear()
	if torso_mesh and coat_mesh and left_arm and right_arm and sash_mesh:
		torso_mesh.material_override = coat_mat
		coat_mesh.material_override = coat_mat
		left_arm.material_override = coat_mat
		right_arm.material_override = coat_mat
		sash_mesh.material_override = accent_mat

	_rebuild_facial_feature(facial_feature, accent_mat, eye_col)
	_rebuild_headgear(headgear, coat_mat, accent_mat)
	_rebuild_race_traits(race_name, skin_col, accent_mat, hair_mat)
	if aura_haki and aura_haki.armament_active:
		_refresh_armament_aura_visual(aura_haki.armament_stage)

func apply_appearance_by_keys(state: Dictionary) -> void:
	if state.is_empty():
		return
	var face_key := String(state.get("face_key", "Face 01 · Noble Balanced"))
	var feat_key := String(state.get("facial_feature", "None"))
	var eye_key := String(state.get("eye_key", GameCatalog.EYE_COLORS.keys()[0]))
	var skin_key := String(state.get("skin_key", GameCatalog.ARK_ANIME_SKIN_TONES.keys()[0]))
	var hair_style := String(state.get("hair_style", "Victorian Swept"))
	var hair_key := String(state.get("hair_col_key", GameCatalog.ARK_ANIME_HAIR_COLORS.keys()[0]))
	var build_key := String(state.get("build_key", GameCatalog.ARK_ANIME_BUILD_PRESETS.keys()[0]))
	var pal_key := String(state.get("palette_key", "Midnight Victorian"))
	var gear_key := String(state.get("headgear", "None"))
	var race_key := String(state.get("race", progression.race_name if progression else "Human"))
	var normalized := {
		"face_key": face_key, "facial_feature": feat_key, "eye_key": eye_key,
		"skin_key": skin_key, "hair_style": hair_style, "hair_col_key": hair_key,
		"build_key": build_key, "palette_key": pal_key, "headgear": gear_key, "race": race_key
	}
	appearance_state = normalized
	apply_full_appearance({
		"state": normalized,
		"face": GameCatalog.HOGWARTS_FACE_PRESETS.get(face_key, GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"]),
		"facial_feature": feat_key,
		"eye_color": GameCatalog.EYE_COLORS.get(eye_key, Color(0.95, 0.78, 0.28)),
		"skin": GameCatalog.ARK_ANIME_SKIN_TONES.get(skin_key, Color(0.38, 0.24, 0.16)),
		"hair_style": hair_style,
		"hair_color": GameCatalog.ARK_ANIME_HAIR_COLORS.get(hair_key, Color(0.08, 0.08, 0.10)),
		"build": GameCatalog.ARK_ANIME_BUILD_PRESETS.get(build_key, Vector3.ONE),
		"palette": GameCatalog.OUTFIT_PALETTES.get(pal_key, GameCatalog.OUTFIT_PALETTES["Midnight Victorian"]),
		"headgear": gear_key,
		"race": race_key
	})

func update_race_appearance(new_race: String) -> void:
	var updated := appearance_state.duplicate()
	updated["race"] = new_race
	apply_appearance_by_keys(updated)

func _add_pointed_ears(mat: Material, ear_len: float = 0.14) -> void:
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.008
		cone.bottom_radius = 0.042
		cone.height = ear_len
		ear.mesh = cone
		ear.position = Vector3(side * 0.21, 1.66, -0.01)
		ear.rotation_degrees = Vector3(0.0, side * 15.0, -side * 72.0)
		ear.material_override = mat
		race_traits_root.add_child(ear)

func _rebuild_race_traits(race_name: String, skin_col: Color, accent_mat: Material, hair_mat: Material) -> void:
	if race_traits_root == null:
		return
	for c in race_traits_root.get_children():
		c.queue_free()

	var skin_mat := _make_anime_mat(skin_col, 0.58, 0.35)
	match race_name:
		"Dragonborn":
			# Subtle individual variation so all Dragonborn look slightly different without looking too different
			var v: Dictionary = GameCatalog.DRAGONBORN_SUBTLE_VARIANTS[dragonborn_variant_idx % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()]
			var scale_col: Color = skin_col.lerp(v["scale_tint"], 0.45)
			var scale_mat := _make_anime_mat(scale_col, 0.38, 0.55, 0.35)
			var horn_mat := _make_anime_mat(Color(0.22, 0.18, 0.16), 0.42, 0.45, 0.25)
			var wing_mat := _make_anime_mat(scale_col.darkened(0.22), 0.48, 0.5, 0.15)
			var mark_mat := _make_anime_mat(Color(0.92, 0.74, 0.26), 0.3, 0.6, 0.4)

			# 1. Sharp pointed ears
			_add_pointed_ears(skin_mat, 0.16)

			# 2. A few subtle tribal marks on cheeks & brow
			for side in [-1.0, 1.0]:
				for row in [0, 1]:
					var mark := MeshInstance3D.new()
					var mb := BoxMesh.new()
					mb.size = Vector3(0.045, 0.012, 0.012)
					mark.mesh = mb
					mark.position = Vector3(side * 0.105, 1.62 - float(row) * 0.028, -0.188)
					mark.rotation_degrees.z = side * 14.0
					mark.material_override = mark_mat
					race_traits_root.add_child(mark)

			# 3. Curved draconic horns (slight length & angle variation per Dragonborn)
			var h_len := float(v["horn_len"])
			var h_tilt := float(v["horn_tilt"])
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.010
				hc.bottom_radius = 0.036
				hc.height = h_len
				horn.mesh = hc
				horn.position = Vector3(side * 0.11, 1.85, -0.02)
				horn.rotation_degrees = Vector3(-28.0, 0.0, -side * h_tilt)
				horn.material_override = horn_mat
				race_traits_root.add_child(horn)

			# 4. Textured draconic scales on shoulders & forearms
			for side in [-1.0, 1.0]:
				var shoulder_scale := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.18, 0.12, 0.28)
				shoulder_scale.mesh = sb
				shoulder_scale.position = Vector3(side * 0.36, 1.38, 0.0)
				shoulder_scale.rotation_degrees.z = -side * 16.0
				shoulder_scale.material_override = scale_mat
				race_traits_root.add_child(shoulder_scale)

			# 5. Ornamental folded draconic wings on back (aesthetic only — grounded, no flight)
			var w_span := float(v["wing_span"])
			for side in [-1.0, 1.0]:
				var wing := MeshInstance3D.new()
				var wb := BoxMesh.new()
				wb.size = Vector3(w_span, 0.72, 0.05)
				wing.mesh = wb
				wing.position = Vector3(side * (0.28 + w_span * 0.36), 1.26, 0.24)
				wing.rotation_degrees = Vector3(12.0, -side * 28.0, side * 18.0)
				wing.material_override = wing_mat
				race_traits_root.add_child(wing)
		"Ironforge Dwarf":
			# Short stature already applied above; add sturdy braided beard silhouette
			var beard := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.24, 0.24, 0.16)
			beard.mesh = bb
			beard.position = Vector3(0.0, 1.44, -0.10)
			beard.material_override = hair_mat
			race_traits_root.add_child(beard)
		"Elf-Descendant", "Sanguine":
			_add_pointed_ears(skin_mat, 0.15)
		"Mermen":
			var fin_mat := _make_anime_mat(Color(0.18, 0.78, 0.76), 0.30, 0.55, 0.40)
			_add_pointed_ears(fin_mat, 0.19)
			var dorsal := MeshInstance3D.new()
			var db := BoxMesh.new()
			db.size = Vector3(0.05, 0.52, 0.26)
			dorsal.mesh = db
			dorsal.position = Vector3(0.0, 1.26, 0.24)
			dorsal.material_override = fin_mat
			race_traits_root.add_child(dorsal)
			for side in [-1.0, 1.0]:
				var arm_fin := MeshInstance3D.new()
				var af := BoxMesh.new()
				af.size = Vector3(0.04, 0.26, 0.16)
				arm_fin.mesh = af
				arm_fin.position = Vector3(side * 0.44, 1.04, 0.06)
				arm_fin.material_override = fin_mat
				race_traits_root.add_child(arm_fin)
		"Abyss-Blood":
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.008
				hc.bottom_radius = 0.028
				hc.height = 0.16
				horn.mesh = hc
				horn.position = Vector3(side * 0.09, 1.83, -0.04)
				horn.rotation_degrees = Vector3(-18.0, 0.0, -side * 14.0)
				horn.material_override = accent_mat
				race_traits_root.add_child(horn)

func _rebuild_facial_feature(feat: String, metal_mat: Material, glow_col: Color) -> void:
	if facial_feature_root == null:
		return
	for c in facial_feature_root.get_children():
		c.queue_free()
	var gold_mat := _make_anime_mat(Color(0.95, 0.78, 0.25), 0.22, 0.5, 0.9)
	var scar_mat := _make_anime_mat(Color(0.55, 0.16, 0.18), 0.65, 0.2)
	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = glow_col
	rune_mat.emission_enabled = true
	rune_mat.emission = glow_col
	rune_mat.emission_energy_multiplier = 1.6

	match feat:
		"Crystal Monocle":
			var rim := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.038
			m.outer_radius = 0.050
			rim.mesh = m
			rim.position = Vector3(0.075, 0.01, -0.205)
			rim.rotation_degrees.x = 90.0
			rim.material_override = gold_mat
			facial_feature_root.add_child(rim)
		"Gold Nose Ring":
			var ring := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.012
			m.outer_radius = 0.018
			ring.mesh = m
			ring.position = Vector3(0.0, -0.045, -0.205)
			ring.rotation_degrees.x = 90.0
			ring.material_override = gold_mat
			facial_feature_root.add_child(ring)
		"Twin Brow Piercings":
			for bx in [-0.11, -0.09, 0.09, 0.11]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.011
				s.height = 0.022
				stud.mesh = s
				stud.position = Vector3(bx, 0.055, -0.195)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Lip & Chin Studs":
			for ly in [-0.085, -0.115]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.012
				s.height = 0.024
				stud.mesh = s
				stud.position = Vector3(0.0, ly, -0.198)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Anime Cheek Cross-Scar", "Forehead Mystic Scar":
			var bar := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.08, 0.014, 0.015)
			bar.mesh = b
			bar.position = Vector3(-0.07, -0.02, -0.195) if feat.contains("Cheek") else Vector3(0.0, 0.09, -0.19)
			bar.rotation_degrees.z = 32.0
			bar.material_override = scar_mat
			facial_feature_root.add_child(bar)
		"Royal Tribal Paint Marks", "Glowing Rune Cheek Sigil":
			for cx in [-0.10, 0.10]:
				var mark := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.05, 0.016, 0.015)
				mark.mesh = b
				mark.position = Vector3(cx, -0.025, -0.192)
				mark.material_override = rune_mat if feat.contains("Rune") else metal_mat
				facial_feature_root.add_child(mark)
		"Under-Eye Shadow Liner":
			for ex in [-0.075, 0.075]:
				var liner := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.06, 0.012, 0.015)
				liner.mesh = b
				liner.position = Vector3(ex, -0.015, -0.195)
				liner.material_override = _make_anime_mat(Color(0.06, 0.06, 0.08), 0.8, 0.1)
				facial_feature_root.add_child(liner)

func _rebuild_headgear(gear_name: String, coat_mat: Material, accent_mat: Material) -> void:
	if headgear_root == null:
		return
	for c in headgear_root.get_children():
		c.queue_free()
	match gear_name:
		"Victorian Top Hat", "Captain Tricorne":
			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.34 if gear_name.contains("Tricorne") else 0.30
			bm.bottom_radius = 0.34 if gear_name.contains("Tricorne") else 0.30
			bm.height = 0.03
			brim.mesh = bm
			brim.material_override = coat_mat
			headgear_root.add_child(brim)
			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.19
			cm.bottom_radius = 0.18
			cm.height = 0.18 if gear_name.contains("Tricorne") else 0.28
			crown.mesh = cm
			crown.position.y = 0.12
			crown.material_override = coat_mat
			headgear_root.add_child(crown)
		"Tribal Fila / Cap":
			var cap := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.20
			cm.bottom_radius = 0.22
			cm.height = 0.16
			cap.mesh = cm
			cap.position.y = 0.05
			cap.rotation_degrees.z = -12.0
			cap.material_override = accent_mat
			headgear_root.add_child(cap)
		"Brass Steam Goggles":
			for gx in [-0.08, 0.08]:
				var lens := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.05
				lm.bottom_radius = 0.05
				lm.height = 0.04
				lens.mesh = lm
				lens.position = Vector3(gx, -0.06, -0.20)
				lens.rotation_degrees.x = 90.0
				lens.material_override = accent_mat
				headgear_root.add_child(lens)
		"Mystic Cowl":
			var cowl := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.26
			hm.height = 0.48
			cowl.mesh = hm
			cowl.position = Vector3(0.0, -0.10, 0.05)
			cowl.material_override = coat_mat
			headgear_root.add_child(cowl)
		"Silver Circlet":
			var circ := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.19
			tm.outer_radius = 0.215
			circ.mesh = tm
			circ.position.y = -0.06
			circ.material_override = accent_mat
			headgear_root.add_child(circ)
		"Hunter Mask":
			var mask := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(0.24, 0.12, 0.12)
			mask.mesh = mb
			mask.position = Vector3(0.0, -0.24, -0.16)
			mask.material_override = coat_mat
			headgear_root.add_child(mask)

func refresh_weapon_visual() -> void:
	if combat == null or weapon_mesh == null:
		return
	if combat.active_slot == 2 and combat.has_any_weapon():
		weapon_mesh.visible = true
		var w := combat.get_equipped_weapon()
		var profile := String(w.get("profile", "FORGED_STEEL_BLADE"))
		var weapon_name := String(w["name"])
		var weapon_type := String(w["type"])
		var dimensions := CombatMotionProfiles.get_weapon_dimensions(weapon_name, weapon_type)
		var weapon_box := BoxMesh.new()
		weapon_box.size = dimensions
		weapon_mesh.mesh = weapon_box
		weapon_mesh.position = Vector3(0.0, 0.0, -dimensions.z * 0.5 - 0.12)
		weapon_mesh.material_override = GameCatalog.build_pbr_material(profile, combat.get_equipped_weapon_rarity())
	elif combat.active_slot == 3 and combat.has_any_hook():
		weapon_mesh.visible = true
		var spec := combat.get_equipped_hook_spec()
		var hook_box := BoxMesh.new()
		hook_box.size = Vector3(0.12, 0.12, 0.72)
		weapon_mesh.mesh = hook_box
		weapon_mesh.position = Vector3(0.0, 0.0, -0.48)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec.get("color", Color.GRAY)
		mat.metallic = 0.85
		mat.roughness = 0.3
		weapon_mesh.material_override = mat
	elif combat.active_slot == 4:
		weapon_mesh.visible = true
		var arcane_box := BoxMesh.new()
		arcane_box.size = Vector3(0.10, 0.12, 1.18)
		weapon_mesh.mesh = arcane_box
		weapon_mesh.position = Vector3(0.0, 0.0, -0.70)
		weapon_mesh.material_override = GameCatalog.build_pbr_material("ARCANE_CRYSTAL_AND_GOLD", GameCatalog.LootRarity.EPIC)
	else:
		weapon_mesh.visible = false
	if torso_mesh and coat_mesh and left_arm and right_arm:
		var armored := not combat.equipped_armor.is_empty()
		var coat_col := Color(combat.equipped_armor.get("color", _base_coat_color)) if armored else _base_coat_color
		var coat_mat := _make_anime_mat(coat_col, 0.55 if armored else 0.66, 0.5, 0.25 if armored else 0.0)
		_pre_haki_materials.clear()
		torso_mesh.material_override = coat_mat
		coat_mesh.material_override = coat_mat
		left_arm.material_override = coat_mat
		right_arm.material_override = coat_mat
		if aura_haki and aura_haki.armament_active:
			_refresh_armament_aura_visual(aura_haki.armament_stage)

func _trigger_parry_stance() -> void:
	if combat == null:
		return
	var bonus := skill_tree.get_parry_window_bonus() if skill_tree else 0.0
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "SYLVAN_ELF":
		bonus += 0.08 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0)
	combat.trigger_parry(bonus)

func set_ui_blocking(blocked: bool) -> void:
	ui_blocking_input = blocked
	if blocked:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if shift_lock_active else Input.MOUSE_MODE_VISIBLE)

func get_nearby_interactable() -> Dictionary:
	if active_mount != null and is_instance_valid(active_mount):
		return {"id": "mount_exit", "label": "Dismount %s" % active_mount.species_name.replace("_", " ")}
	if not active_vehicle.is_empty():
		return {"id": "vehicle_exit", "label": "Disembark %s" % active_vehicle["name"]}
	if world:
		for v in world.vehicles:
			var n: Node3D = v["node"]
			if is_instance_valid(n):
				var board_range := 9.0 if String(v["type"]) == "ship" else 5.5
				if global_position.distance_to(n.global_position) <= board_range:
					var verb := "Board Ship" if String(v["type"]) == "ship" else "Drive"
					return {"id": "vehicle", "label": "%s (%s)" % [verb, v["name"]], "vehicle": v}
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("tamed_mounts"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if global_position.distance_to(e.global_position) <= 5.0:
					return {"id": "mount_ride", "label": "Ride %s" % e.species_name.replace("_", " "), "enemy": e}
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if e.knocked_out_timer > 0.0 and e.tier != "Boss" and global_position.distance_to(e.global_position) <= 5.2:
					return {"id": "mount_tame", "label": "Tame %s (1 Moonlight Herb)" % e.species_name.replace("_", " "), "enemy": e}
	if teleport_system:
		for g in teleport_system.waygates:
			if global_position.distance_to(g["pos"]) <= 5.5:
				return {"id": "waygate", "label": "Attune Waygate (%s)" % g["name"], "gate_id": g["id"]}
	for st in INTERACT_STATIONS:
		if global_position.distance_to(st["pos"]) <= float(st["range"]):
			return st
	if world:
		var near_bed := world.find_nearest_placed_of_type(global_position, "bed", 4.5)
		if not near_bed.is_empty():
			return {"id": "camp_bed", "label": "Rest at Camp Bed & Set Respawn", "pos": near_bed["pos"]}
		for npc in world.npcs:
			if global_position.distance_to(npc["pos"]) <= 4.2:
				return {"id": "npc", "label": "Talk to %s" % npc["name"], "npc_id": npc["id"]}
		for sh in world.pathway_shrines:
			if global_position.distance_to(sh["pos"]) <= float(sh["range"]):
				return {"id": "shrine", "label": "Commune with %s" % sh["label"]}
		var near_ore := world.find_nearest_mineable(global_position, 4.5)
		if not near_ore.is_empty():
			return {"id": "mine_prop", "label": "Harvest %s (+%s)" % [near_ore["kind"], near_ore["material"]], "prop": near_ore}
	return {}

func toggle_build_mode(tool_name: String = "") -> String:
	var low := tool_name.to_lower().strip_edges()
	if low == "off":
		build_mode_active = false
		return "Build & Terraform Mode: OFF."
	if not low.is_empty():
		var idx := BUILD_TOOLS.find(low)
		if idx < 0:
			return "Usage: /build <off|dig|raise|block|wall|torch|bed|portal>"
		build_tool_index = idx
		build_mode_active = true
	else:
		build_mode_active = not build_mode_active
	if build_mode_active:
		return "Build Mode ON [%s] — [ / ] Switch Tool | LMB Apply | RMB Dismantle" % BUILD_TOOLS[build_tool_index].to_upper()
	return "Build & Terraform Mode: OFF."

func cycle_build_tool(step: int) -> void:
	build_tool_index = posmod(build_tool_index + step, BUILD_TOOLS.size())
	status_message.emit("Build Tool: [%s] (LMB Place/Sculpt | RMB Dismantle)" % BUILD_TOOLS[build_tool_index].to_upper())

func _get_build_target_pos() -> Vector3:
	if camera != null:
		var hit := _raycast_from_camera(14.0)
		if not hit.is_empty():
			return hit["position"] as Vector3
	var p := global_position + (-transform.basis.z * 4.5)
	if world != null:
		p.y = world.get_terrain_height(p.x, p.z)
	return p

func _apply_build_tool() -> void:
	if world == null:
		return
	var tool := BUILD_TOOLS[build_tool_index]
	var pos := _get_build_target_pos()
	if tool == "dig":
		var touched := world.sculpt_terrain(pos, 4.5, -1.2)
		if touched.is_empty():
			status_message.emit("Cannot terraform inside Dawnlight Hub Plaza!")
		else:
			if crossplay:
				_network_action_nonce += 1
				crossplay.submit_authoritative_world_edit("terraform", pos, _network_action_nonce)
			status_message.emit("Dug terrain crater (-1.2m across %d chunks)." % touched.size())
		return
	if tool == "raise":
		var touched := world.sculpt_terrain(pos, 4.5, 1.2)
		if touched.is_empty():
			status_message.emit("Cannot terraform inside Dawnlight Hub Plaza!")
		else:
			if crossplay:
				_network_action_nonce += 1
				crossplay.submit_authoritative_world_edit("terraform", pos, _network_action_nonce)
			status_message.emit("Raised terrain mound (+1.2m across %d chunks)." % touched.size())
		return

	if not creative_mode and combat != null:
		match tool:
			"block":
				if not combat.consume_material("Stone Block", 1):
					status_message.emit("Need 1 Stone Block (Mine boulders/ores with [E] or /mine).")
					return
			"wall", "torch":
				if not combat.consume_material("Hardwood", 1):
					status_message.emit("Need 1 Hardwood (Chop pine trees with [E] or /mine).")
					return
			"bed":
				if not combat.consume_material("Hardwood", 2):
					status_message.emit("Need 2 Hardwood to craft & place a Camp Bed.")
					return
			"portal":
				if combat.get_material("Spirit Crystal") < 1 or combat.get_material("Astral Essence") < 1:
					status_message.emit("Need 1 Spirit Crystal + 1 Astral Essence to construct an Astral Portal.")
					return
				combat.consume_material("Spirit Crystal", 1)
				combat.consume_material("Astral Essence", 1)

	var res := world.place_structure(tool, pos, rotation.y)
	if bool(res.get("ok", false)):
		if crossplay:
			_network_action_nonce += 1
			crossplay.submit_authoritative_world_edit("place", pos, _network_action_nonce)
		swing_anim_timer = 0.22
		status_message.emit("Placed persistent %s at (%.0f, %.0f, %.0f)!" % [tool.capitalize(), pos.x, pos.y, pos.z])

func _dismantle_at_cursor() -> void:
	if world == null:
		return
	var pos := _get_build_target_pos()
	var res := world.remove_nearest_placed_structure(pos, 6.0)
	if bool(res.get("ok", false)):
		if crossplay:
			_network_action_nonce += 1
			crossplay.submit_authoritative_world_edit("dismantle", pos, _network_action_nonce)
		var stype := String(res.get("type", "block"))
		if combat != null:
			combat.add_material("Stone Block" if stype == "block" else "Hardwood", 1)
		status_message.emit("Dismantled %s (+1 material refunded)." % stype.capitalize())
	else:
		status_message.emit("Aim within 6m of a placed structure to dismantle.")

func harvest_nearest_resource() -> Dictionary:
	if world == null:
		return {"ok": false}
	var prop := world.find_nearest_mineable(global_position, 5.5)
	if prop.is_empty():
		return {"ok": false}
	var res := world.harvest_prop(prop["coord"] as Vector2i, int(prop["idx"]))
	if bool(res.get("ok", false)):
		if crossplay:
			_network_action_nonce += 1
			crossplay.submit_authoritative_world_edit("mine", prop["pos"] as Vector3, _network_action_nonce)
		var mname := String(res.get("material", "Stone Block"))
		var qty := int(res.get("qty", 1))
		var gold := int(res.get("gold", 4))
		if combat != null:
			combat.add_material(mname, qty)
		if progression != null:
			progression.gold_pounds += gold
			progression.add_xp(8)
			progression.stats_changed.emit()
		swing_anim_timer = 0.28
		status_message.emit("Harvested %s (+%d %s, +%dg, +8 XP)" % [res["kind"], qty, mname, gold])
	return res

func _unhandled_input(event: InputEvent) -> void:
	# Allow PS5/Xbox Start/Back/Circle(B) to toggle/close menus even while UI is open
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START:
				controller_menu_requested.emit("stats")
				return
			JOY_BUTTON_BACK:
				controller_menu_requested.emit("map")
				return
			JOY_BUTTON_B:
				if ui_blocking_input:
					controller_menu_requested.emit("close")
					return

	if ui_blocking_input:
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		var y_sign := 1.0 if invert_y else -1.0
		cam_pivot.rotate_x(y_sign * event.relative.y * mouse_sensitivity)
		cam_pivot.rotation.x = clampf(cam_pivot.rotation.x, -1.25, 1.15)

	if event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if build_mode_active:
					_apply_build_tool()
				else:
					_primary_fire_or_grapple()
			MOUSE_BUTTON_RIGHT:
				if build_mode_active:
					_dismantle_at_cursor()
			MOUSE_BUTTON_MIDDLE:
				_toggle_target_lock()
			MOUSE_BUTTON_WHEEL_UP:
				if combat: combat.cycle_hotbar_slot(-1, progression)
			MOUSE_BUTTON_WHEEL_DOWN:
				if combat: combat.cycle_hotbar_slot(1, progression)

	# Plug-and-play PS5 / Xbox / Switch / Standard Controller buttons — fully remappable
	# (Settings > Controller). Actions are looked up through pad_bindings, never hardcoded.
	if event is InputEventJoypadButton and event.pressed:
		_handle_pad_button_pressed(int(event.button_index))

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				if combat: combat.select_hotbar_slot(1, progression)
			KEY_2:
				if combat: combat.select_hotbar_slot(2, progression)
			KEY_3:
				if combat: combat.select_hotbar_slot(3, progression)
			KEY_4:
				if combat: combat.select_hotbar_slot(4, progression)
			KEY_B:
				status_message.emit(toggle_build_mode())
			KEY_BRACKETLEFT:
				if build_mode_active:
					cycle_build_tool(-1)
			KEY_BRACKETRIGHT:
				if build_mode_active:
					cycle_build_tool(1)
			KEY_E:
				_handle_interact()
			KEY_Q:
				_perform_blox_dash()
			KEY_Z:
				_trigger_blox_skill("Z")
			KEY_X:
				_trigger_blox_skill("X")
			KEY_C:
				_trigger_blox_skill("C")
			KEY_V:
				_trigger_racial_ability()
			KEY_F:
				_trigger_parry_stance()
			KEY_T:
				toggle_torch()
			KEY_L:
				_toggle_target_lock()
			KEY_G:
				if teleport_system:
					var blink_res := teleport_system.try_tactical_blink(self, progression, world)
					status_message.emit(String(blink_res.get("message", "")))
			KEY_U:
				if teleport_system and world:
					var anch_res := teleport_system.place_personal_anchor(global_position, current_region, world)
					status_message.emit(String(anch_res.get("message", "")))
					if bool(anch_res.get("ok", false)) and story_system and progression:
						story_system.advance_side_quest("sq_anchor", 1, progression)
			KEY_P:
				place_ping()
			KEY_F5:
				cycle_camera_perspective()
				if story_system:
					story_system.unlock_achievement("new_perspective")
			KEY_H:
				if aura_haki:
					status_message.emit(aura_haki.toggle_armament())
			KEY_K:
				if aura_haki:
					status_message.emit(aura_haki.toggle_observation())
			KEY_ALT:
				if shift_lock_enabled:
					shift_lock_active = not shift_lock_active
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if shift_lock_active else Input.MOUSE_MODE_VISIBLE)
					status_message.emit("Shift Lock: ON (Camera Locked)" if shift_lock_active else "Shift Lock: OFF (Free Cursor — press Left Alt to re-lock)")

func _handle_pad_button_pressed(button: int) -> void:
	if pad_flip_bumpers_triggers:
		# Flipped: bumpers take over Aim / Attack, triggers take over the bumper actions.
		if button == int(JOY_BUTTON_LEFT_SHOULDER):
			if pad_aim_toggle:
				_pad_aim_latched = not _pad_aim_latched
			return
		if button == int(JOY_BUTTON_RIGHT_SHOULDER):
			_primary_fire_or_grapple()
			return
	_dispatch_pad_action(ControllerConfig.action_for_button(pad_bindings, button))

func _dispatch_pad_action(action: String) -> void:
	match action:
		"jump":
			_handle_jump_pressed()
		"interact":
			_handle_interact()
		"parry":
			_trigger_parry_stance()
		"hotbar_prev":
			if combat: combat.cycle_hotbar_slot(-1, progression)
		"hotbar_next":
			if combat: combat.cycle_hotbar_slot(1, progression)
		"sprint":
			if not pad_sprint_hold:
				_controller_sprint_toggle = not _controller_sprint_toggle
		"crouch":
			if pad_crouch_toggle:
				_pad_crouch_latched = not _pad_crouch_latched
		"dash":
			_perform_blox_dash()
		"skill_z":
			_trigger_blox_skill("Z")
		"skill_x":
			_trigger_blox_skill("X")
		"skill_c":
			_trigger_blox_skill("C")
		"racial":
			_trigger_racial_ability()
		"target_lock":
			_toggle_target_lock()
		"torch":
			toggle_torch()
		"ping":
			place_ping()
		"haki_armament":
			if aura_haki: status_message.emit(aura_haki.toggle_armament())
		"haki_observation":
			if aura_haki: status_message.emit(aura_haki.toggle_observation())

## True while the button bound to `action` is physically held (honours Flip Bumpers/Triggers).
func _pad_action_held(pad_id: int, action: String) -> bool:
	var button := int(pad_bindings.get(action, ControllerConfig.UNBOUND))
	if pad_id < 0 or button == ControllerConfig.UNBOUND:
		return false
	if pad_flip_bumpers_triggers:
		if button == int(JOY_BUTTON_LEFT_SHOULDER):
			return Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > pad_trigger_threshold
		if button == int(JOY_BUTTON_RIGHT_SHOULDER):
			return Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > pad_trigger_threshold
	return Input.is_joy_button_pressed(pad_id, button as JoyButton)

## Rumble scaled by the Vibration Intensity slider (0 = off). weak/strong are 0..1 motor levels.
func pad_rumble(weak: float, strong: float, duration: float) -> void:
	if pad_vibration_strength <= 0.0:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	Input.start_joy_vibration(pads[0], clampf(weak * pad_vibration_strength, 0.0, 1.0), clampf(strong * pad_vibration_strength, 0.0, 1.0), duration)

## Aim assist (controller only, industry convention): look slowdown when the reticle is over
## an enemy, plus a gentle yaw pull while aiming down sights. Strength from Settings.
func _find_aim_assist_target(max_dist: float = 32.0, cone_deg: float = 9.0) -> Node3D:
	if camera == null:
		return null
	var fwd := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dot := cos(deg_to_rad(cone_deg))
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node3D:
			var n3 := node as Node3D
			var to: Vector3 = (n3.global_position + Vector3(0, 1.0, 0)) - camera.global_position
			var d := to.length()
			if d < 0.5 or d > max_dist:
				continue
			var dot := fwd.dot(to / d)
			if dot > best_dot:
				best_dot = dot
				best = n3
	return best

func toggle_torch() -> void:
	torch_enabled = not torch_enabled
	torch_light.visible = torch_enabled
	if torch_enabled and story_system:
		story_system.unlock_achievement("torchbearer")
		story_system.set_stat_max("torch", 1, progression)
	status_message.emit("Handheld Torch: %s" % ("ON" if torch_enabled else "OFF"))

func trigger_camera_shake(strength: float, duration: float) -> void:
	if not camera_shake_enabled:
		return
	camera_shake_strength = maxf(camera_shake_strength, clampf(strength, 0.0, 1.5))
	camera_shake_timer = maxf(camera_shake_timer, clampf(duration, 0.03, 0.35))

func place_ping() -> void:
	_place_holographic_ping()
	if story_system:
		story_system.unlock_achievement("cartographer_ping")
		story_system.set_stat_max("ping", 1, progression)

func trigger_mobile_action(action_name: String) -> void:
	if ui_blocking_input:
		return
	match action_name:
		"attack":
			_primary_fire_or_grapple()
		"jump":
			_handle_jump_pressed()
		"grapple":
			_toggle_grapple()
		"parry":
			_trigger_parry_stance()
		"ping":
			place_ping()
		"interact":
			_handle_interact()

func _refresh_armament_aura_visual(stage: int) -> void:
	if aura_haki == null or left_arm == null or right_arm == null:
		return
	var coated: Array[MeshInstance3D] = [left_arm, right_arm]
	if torso_mesh: coated.append(torso_mesh)
	if left_leg and right_leg:
		coated.append(left_leg)
		coated.append(right_leg)
	if not aura_haki.armament_active:
		# Restore the exact outfit materials captured before the aura coated the body.
		for mesh in _pre_haki_materials.keys():
			if is_instance_valid(mesh):
				mesh.material_override = _pre_haki_materials[mesh]
		_pre_haki_materials.clear()
		return
	if _pre_haki_materials.is_empty():
		for mesh in coated:
			_pre_haki_materials[mesh] = mesh.material_override
	# Reset any previously coated part to its outfit first (keeps coverage correct per stage).
	for mesh in _pre_haki_materials.keys():
		if is_instance_valid(mesh):
			mesh.material_override = _pre_haki_materials[mesh]
	var haki_mat := StandardMaterial3D.new()
	haki_mat.albedo_color = Color(0.06, 0.05, 0.09)
	haki_mat.metallic = 0.88
	haki_mat.roughness = 0.22
	haki_mat.emission_enabled = true
	haki_mat.emission = Color(0.42, 0.14, 0.68) if stage < 5 else Color(0.95, 0.72, 0.22)
	haki_mat.emission_energy_multiplier = 0.6 + float(stage) * 0.22
	# Blox Fruits progressive body coverage (Stage 0-2 Arms -> Stage 3 Torso -> Stage 4-5 Full Body)
	left_arm.material_override = haki_mat
	right_arm.material_override = haki_mat
	if stage >= 3 and torso_mesh:
		torso_mesh.material_override = haki_mat
	if stage >= 4 and left_leg and right_leg:
		left_leg.material_override = haki_mat
		right_leg.material_override = haki_mat

func _primary_fire_or_grapple() -> void:
	if combat and combat.active_slot == 3:
		_toggle_grapple()
	else:
		_perform_attack()

func _handle_jump_pressed() -> void:
	if creative_mode:
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_space_tap_ms < 320:
			is_flying = not is_flying
			velocity.y = 0.0
			if is_flying and story_system:
				story_system.unlock_achievement("creative_wings")
			status_message.emit("Creative Flight: %s (Space=Up, Ctrl=Down, Shift=Fast)" % ("ON" if is_flying else "OFF"))
			_last_space_tap_ms = 0
			return
		_last_space_tap_ms = now_ms
	if is_flying:
		return
	if is_grappling:
		is_grappling = false
		grapple_rope.visible = false
		velocity.y = maxf(velocity.y, 10.5)
	elif is_on_floor():
		if is_crouching:
			var forward_dir := -camera.global_transform.basis.z.normalized()
			var bj_mult := skill_tree.get_bullet_jump_mult() if skill_tree else 1.0
			velocity = forward_dir * BULLET_JUMP_VELOCITY * bj_mult + Vector3(0, 6.5, 0)
			status_message.emit("Bullet Jump!")
		else:
			velocity.y = JUMP_VELOCITY

func _physics_process(delta: float) -> void:
	if creative_mode and progression:
		progression.hp = progression.max_hp
		progression.stamina = progression.max_stamina
		progression.spirituality = progression.max_spirituality
		if combat:
			combat.hunger = 100.0
			combat.hydration = 100.0
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if dash_cooldown > 0.0:
		dash_cooldown = maxf(0.0, dash_cooldown - delta)
	if combo_reset_timer > 0.0:
		combo_reset_timer = maxf(0.0, combo_reset_timer - delta)
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if dodge_iframe_timer > 0.0:
		dodge_iframe_timer = maxf(0.0, dodge_iframe_timer - delta)
	if perfect_dodge_buff_timer > 0.0:
		perfect_dodge_buff_timer = maxf(0.0, perfect_dodge_buff_timer - delta)
	if spell_weave_timer > 0.0:
		spell_weave_timer = maxf(0.0, spell_weave_timer - delta)
	if rift_ambush_timer > 0.0:
		rift_ambush_timer = maxf(0.0, rift_ambush_timer - delta)
	if duelist_crit_timer > 0.0:
		duelist_crit_timer = maxf(0.0, duelist_crit_timer - delta)
	if archon_buff_timer > 0.0:
		archon_buff_timer = maxf(0.0, archon_buff_timer - delta)
	if progression:
		var pot_mult := skill_tree.get_racial_potency_mult() if skill_tree else 1.0
		var want_xp := (1.25 * pot_mult) if (racial and racial.buff_remaining > 0.0 and racial.active_race == "HUMAN") else 1.0
		if not is_equal_approx(progression.xp_multiplier_bonus, want_xp):
			progression.xp_multiplier_bonus = want_xp
	_update_player_motion(delta)
	if progression and not ui_blocking_input:
		progression.stamina = minf(progression.max_stamina, progression.stamina + 22.0 * delta)

	# Smoothly face locked-on target (Hogwarts Legacy / Epic Fight lock-on)
	if is_instance_valid(locked_target) and not ui_blocking_input:
		if global_position.distance_to(locked_target.global_position) > 32.0:
			locked_target = null
		else:
			var to_t := locked_target.global_position - global_position
			to_t.y = 0.0
			if to_t.length() > 0.2:
				var desired_yaw := atan2(-to_t.x, -to_t.z)
				rotation.y = lerp_angle(rotation.y, desired_yaw, delta * 10.0)

	if ui_blocking_input:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	# Read active controller axes (PS5 DualSense / Xbox / Generic Gamepad)
	var has_pad := not Input.get_connected_joypads().is_empty()
	var pad_id := Input.get_connected_joypads()[0] if has_pad else -1
	var joy_move := Vector2.ZERO
	var joy_aiming := false
	if has_pad:
		var left_raw := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y))
		var right_raw := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
		if pad_southpaw:
			var tmp := left_raw
			left_raw = right_raw
			right_raw = tmp
		# Movement: scaled radial deadzone, linear response (analog walk -> run feels natural)
		joy_move = ControllerConfig.process_stick(left_raw, pad_left_deadzone, pad_outer_deadzone, "Linear")
		if joy_move.length() < 0.1:
			_controller_sprint_toggle = false

		# Triggers (or bumpers when flipped)
		var lt_now := Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > pad_trigger_threshold
		var r2_now := Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > pad_trigger_threshold
		if pad_flip_bumpers_triggers:
			if lt_now and not _prev_lt_pressed:
				_dispatch_pad_action(ControllerConfig.action_for_button(pad_bindings, int(JOY_BUTTON_LEFT_SHOULDER)))
			if r2_now and not _prev_r2_pressed:
				_dispatch_pad_action(ControllerConfig.action_for_button(pad_bindings, int(JOY_BUTTON_RIGHT_SHOULDER)))
			var lb_held := Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_SHOULDER)
			joy_aiming = _pad_aim_latched if pad_aim_toggle else lb_held
		else:
			if pad_aim_toggle:
				if lt_now and not _prev_lt_pressed:
					_pad_aim_latched = not _pad_aim_latched
				joy_aiming = _pad_aim_latched
			else:
				joy_aiming = lt_now
			if r2_now and not _prev_r2_pressed:
				_primary_fire_or_grapple()
		_prev_lt_pressed = lt_now
		_prev_r2_pressed = r2_now

		# Camera look: deadzone -> response curve -> X/Y sensitivity -> ADS multiplier -> aim assist
		var look := ControllerConfig.process_stick(right_raw, pad_right_deadzone, pad_outer_deadzone, pad_response_curve)
		if look.length() > 0.0 or (joy_aiming and pad_aim_assist_strength > 0.0):
			var speed := controller_look_speed * (pad_ads_sens if joy_aiming else 1.0)
			var assist_target: Node3D = _find_aim_assist_target() if pad_aim_assist_strength > 0.0 else null
			if assist_target:
				speed *= 1.0 - 0.45 * pad_aim_assist_strength # reticle friction
			var x_sign := 1.0 if pad_invert_x else -1.0
			var y_sign := 1.0 if pad_invert_y else -1.0
			rotate_y(look.x * x_sign * speed * pad_look_sens_x * delta)
			cam_pivot.rotate_x(look.y * y_sign * speed * pad_look_sens_y * delta)
			cam_pivot.rotation.x = clampf(cam_pivot.rotation.x, -1.25, 1.15)
			if assist_target and joy_aiming:
				var fwd := -camera.global_transform.basis.z
				var to := assist_target.global_position - camera.global_position
				var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
				var flat_to := Vector3(to.x, 0.0, to.z)
				if flat_fwd.length_squared() > 0.001 and flat_to.length_squared() > 0.001:
					var yaw_err := flat_fwd.normalized().signed_angle_to(flat_to.normalized(), Vector3.UP)
					rotate_y(clampf(yaw_err, -0.25, 0.25) * pad_aim_assist_strength * 3.0 * delta)

	# Standard popular-game over-the-shoulder aiming (Hold RMB or L2)
	var is_aiming := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or joy_aiming
	if combat:
		combat.is_aiming_ads = is_aiming
	camera.fov = lerpf(camera.fov, clampf(base_fov - 25.0, 40.0, 85.0) if is_aiming else base_fov, delta * 12.0)
	var target_arm_len := 0.0
	var target_arm_x := 0.0
	if camera_perspective == CameraPerspective.FIRST_PERSON:
		target_arm_len = 0.0
		target_arm_x = 0.0
	elif camera_perspective == CameraPerspective.THIRD_PERSON_FRONT:
		target_arm_len = camera_distance * 0.9
		target_arm_x = 0.0
	else:
		target_arm_len = 2.35 if is_aiming else camera_distance
		target_arm_x = 0.85 if is_aiming else 0.55
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm_len, delta * 12.0)
	spring_arm.position.x = lerpf(spring_arm.position.x, target_arm_x, delta * 12.0)

	var input_vec := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		input_vec.y -= 1.0
	if Input.is_action_pressed("move_back"):
		input_vec.y += 1.0
	if Input.is_action_pressed("move_left"):
		input_vec.x -= 1.0
	if Input.is_action_pressed("move_right"):
		input_vec.x += 1.0
	if joy_move.length() > 0.05:
		input_vec = joy_move.limit_length(1.0)
	elif crossplay and crossplay.virtual_move_axis.length() > 0.05:
		input_vec = crossplay.virtual_move_axis

	var direction := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	if compass_auto_move and not compass_paused and direction.length() < 0.05:
		direction = compass_move_dir.normalized()
	if compass_paused:
		direction = Vector3.ZERO
	var pad_crouch := (_pad_crouch_latched if pad_crouch_toggle else _pad_action_held(pad_id, "crouch")) if has_pad else false
	is_crouching = Input.is_action_pressed("crouch") or pad_crouch
	var pad_sprint := (_pad_action_held(pad_id, "sprint") if pad_sprint_hold else _controller_sprint_toggle) if has_pad else false
	var is_sprinting := (Input.is_action_pressed("sprint") or pad_sprint) and not is_crouching

	var is_in_vehicle := not active_vehicle.is_empty()
	var is_riding_mount := active_mount != null and is_instance_valid(active_mount)
	var is_mounted_or_vehicle := is_in_vehicle or is_riding_mount
	var vehicle_speed := (28.0 if (is_in_vehicle and String(active_vehicle["type"]) == "ship") else CAR_SPEED) * (skill_tree.get_vehicle_speed_mult() if skill_tree else 1.0)
	var mount_base := (active_mount.mount_speed * (1.35 if is_sprinting else 1.0)) if is_riding_mount else 0.0
	var move_speed := ((vehicle_speed * (1.35 if is_sprinting else 1.0)) if is_in_vehicle else (mount_base if is_riding_mount else (CROUCH_SPEED if is_crouching else (SPRINT_SPEED if is_sprinting else BASE_SPEED)))) * speed_multiplier
	if not is_mounted_or_vehicle and skill_tree:
		move_speed *= skill_tree.get_move_speed_mult()
	if racial and racial.buff_remaining > 0.0:
		var rpot := skill_tree.get_racial_potency_mult() if skill_tree else 1.0
		if racial.active_race == "SYLVAN_ELF":
			move_speed *= (1.0 + 0.30 * rpot)
		elif racial.active_race == "MERMEN":
			move_speed *= (1.0 + 0.35 * rpot)

	# Minecraft-style Creative 3D Flight
	if is_flying and not is_mounted_or_vehicle:
		var fly_speed := (26.0 if is_sprinting else 14.0) * speed_multiplier
		velocity.x = move_toward(velocity.x, direction.x * fly_speed, 50.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * fly_speed, 50.0 * delta)
		var vert := 0.0
		if Input.is_action_pressed("jump"):
			vert += 1.0
		if is_crouching:
			vert -= 1.0
		velocity.y = move_toward(velocity.y, vert * fly_speed, 50.0 * delta)
		if Input.is_action_just_pressed("jump"):
			_handle_jump_pressed()
		move_and_slide()
	else:
		if world:
			var sea_y := world.get_ocean_wave_height(global_position.x, global_position.z)
			if is_in_vehicle and String(active_vehicle["type"]) == "ship":
				global_position.y = lerpf(global_position.y, sea_y + 1.35, delta * 8.0)
				velocity.y = 0.0
			elif global_position.y < sea_y:
				velocity.y = lerpf(velocity.y, (sea_y - global_position.y) * 6.5, delta * 5.0)
			elif not is_on_floor():
				velocity.y -= GRAVITY * delta
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta

		if is_on_floor():
			aim_glide_timer = skill_tree.get_aim_glide_duration() if skill_tree else 2.6
			is_aim_gliding = false

		if Input.is_action_just_pressed("jump") and not is_in_vehicle:
			_handle_jump_pressed()

		if is_aiming and not is_on_floor() and not is_mounted_or_vehicle:
			if is_on_wall():
				velocity.y = maxf(velocity.y, -0.3)
			elif aim_glide_timer > 0.0 and velocity.y < 0.0:
				is_aim_gliding = true
				aim_glide_timer -= delta
				velocity.y = maxf(velocity.y, skill_tree.get_aim_glide_fall_speed() if skill_tree else -2.4)
		else:
			is_aim_gliding = false

		if is_grappling and combat and combat.has_any_hook() and not is_mounted_or_vehicle:
			var to_anchor := grapple_point - global_position
			var dist := to_anchor.length()
			var spec := combat.get_equipped_hook_spec()
			var pull_force := float(spec.get("pull", 26.0)) * (skill_tree.get_grapple_pull_mult() if skill_tree else 1.0)
			if dist > 2.5:
				velocity += to_anchor.normalized() * pull_force * delta
				if dist > grapple_length:
					var radial := to_anchor.normalized()
					var outward := velocity.dot(-radial)
					if outward > 0.0:
						velocity += radial * outward
			if direction.length() > 0.1:
				velocity += direction * 12.0 * delta
			_update_grapple_rope_mesh()
		else:
			is_grappling = false
			grapple_rope.visible = false
			if direction.length() > 0.05:
				velocity.x = move_toward(velocity.x, direction.x * move_speed, 38.0 * delta)
				velocity.z = move_toward(velocity.z, direction.z * move_speed, 38.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)

		move_and_slide()

	# Animate ARK/anime articulated limbs while running/walking
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.35 and not is_mounted_or_vehicle and not motion_active:
		walk_cycle += delta * horiz_speed * 1.15
		var swing := sin(walk_cycle) * 0.55
		if left_hip and right_hip:
			left_hip.rotation.x = swing
			right_hip.rotation.x = -swing
		if left_shoulder and right_shoulder:
			left_shoulder.rotation.x = -swing * 0.75
			right_shoulder.rotation.x = swing * 0.75
	elif left_hip and right_hip and left_shoulder and right_shoulder and not motion_active:
		left_hip.rotation.x = lerpf(left_hip.rotation.x, 0.0, delta * 10.0)
		right_hip.rotation.x = lerpf(right_hip.rotation.x, 0.0, delta * 10.0)
		left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, 0.0, delta * 10.0)
		right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, 0.0, delta * 10.0)

	if cam_pivot != null:
		var bob_target := _cam_base_y
		if not reduced_motion and camera_bob_strength > 0.01 and horiz_speed > 0.35 and is_on_floor() and not is_mounted_or_vehicle:
			bob_target += sin(walk_cycle * 2.0) * 0.055 * camera_bob_strength
		cam_pivot.position.y = lerpf(cam_pivot.position.y, bob_target, delta * 12.0)

	# Keep boarded Ship / Steam-Car / Tamed Mount synced smoothly with player
	if is_in_vehicle and is_instance_valid(active_vehicle["node"]):
		var vnode: Node3D = active_vehicle["node"]
		var y_off := -0.85 if String(active_vehicle["type"]) == "ship" else 0.55
		vnode.global_position = global_position + Vector3(0, y_off, 0)
		vnode.rotation.y = rotation.y
	if is_riding_mount:
		active_mount.global_position = global_position - Vector3(0.0, 0.85, 0.0)
		active_mount.rotation.y = rotation.y

	if world:
		global_position = world.wrap_globe_position(global_position)
		# Void safety: if terrain streaming lags behind (e.g. long sprints or fast travel), hold above ground
		if global_position.y < -40.0:
			global_position.y = maxf(world.get_terrain_height(global_position.x, global_position.z), world.get_ocean_wave_height(global_position.x, global_position.z)) + 3.0
			velocity.y = 0.0
		var cam_fwd3 := -camera.global_transform.basis.z if camera != null else -transform.basis.z
		world.update_chunks_around(global_position, Vector2(cam_fwd3.x, cam_fwd3.z), Vector2(velocity.x, velocity.z))
		_update_build_preview()
		var new_region := world.get_region_name(global_position)
		if new_region != current_region:
			current_region = new_region
			if not world.discovered_regions.has(new_region):
				world.discovered_regions[new_region] = true
				if progression:
					progression.add_xp(30)
					progression.gold_pounds += 15
					progression.stats_changed.emit()
				status_message.emit("DISCOVERED REGION: %s (+30 XP, +15g)" % new_region)
				if story_system:
					story_system.record_biome_visit(new_region, progression)
					if new_region == "Tinkertown Clockwork District" and dialogue_system and not story_system.seen_cutscenes.has("tinkertown_arrival"):
						story_system.seen_cutscenes["tinkertown_arrival"] = true
						dialogue_system.play_cutscene("tinkertown_arrival")
			else:
				status_message.emit("Entered %s" % new_region)
		if teleport_system:
			teleport_system.check_proximity_waygate_discovery(global_position, progression)

	if crossplay and progression:
		crossplay.broadcast_local_player_state(delta, {
			"name": progression.character_name,
			"race": progression.race_name,
			"pathway": progression.pathway,
			"pos": global_position,
			"rot_y": rotation.y
		})

func exit_active_vehicle() -> void:
	if active_vehicle.is_empty():
		return
	var vname := String(active_vehicle["name"])
	active_vehicle = {}
	global_position += Vector3(2.8, 0.8, 0.0)
	status_message.emit("Disembarked %s." % vname)

func exit_active_mount() -> void:
	if active_mount == null or not is_instance_valid(active_mount):
		active_mount = null
		return
	var mname := active_mount.species_name.replace("_", " ")
	active_mount.is_mounted = false
	active_mount._update_label()
	active_mount = null
	global_position += Vector3(2.0, 0.6, 0.0)
	status_message.emit("Dismounted %s." % mname)

func _handle_interact() -> void:
	var near := get_nearby_interactable()
	if near.is_empty():
		status_message.emit("Walk closer to an NPC, Mount, Ore Vein, Bed, Ship, Car, Waygate, Shrine, or Craft Station [E / Square / X].")
		return
	var st_id := String(near["id"])
	match st_id:
		"npc":
			if dialogue_system and story_system and progression:
				var npc_id := String(near["npc_id"])
				var fav_lbl := story_system.get_favorability_label(progression.race_name)
				var lines := dialogue_system.build_npc_dialogue(npc_id, progression.race_name, fav_lbl, story_system.neutral_banner_active, progression.pathway)
				dialogue_system.start_dialogue(npc_id, lines, false)
				story_system.record_npc_talk(npc_id, progression)
				if aura_haki and npc_id == "npc_armament_tutor":
					var r := aura_haki.unlock_armament(progression, creative_mode)
					status_message.emit(String(r.get("message", "")))
				elif aura_haki and npc_id == "npc_observation_tutor":
					var r := aura_haki.unlock_observation(progression, creative_mode)
					status_message.emit(String(r.get("message", "")))
					if aura_haki.observation_unlocked:
						story_system.set_stat_max("haki_obs", 1, progression)
		"mount_exit":
			exit_active_mount()
		"mount_tame":
			var target_mob = near.get("enemy")
			if target_mob is EnemyEntity and is_instance_valid(target_mob):
				var mob := target_mob as EnemyEntity
				if not creative_mode and combat != null and not combat.consume_material("Moonlight Herb", 1):
					status_message.emit("Need 1 Moonlight Herb to tame an unconscious creature!")
					return
				mob.tame_creature()
				active_mount = mob
				mob.is_mounted = true
				mob._update_label()
				global_position = mob.global_position + Vector3(0.0, 0.85, 0.0)
				if progression != null:
					progression.add_xp(50)
					progression.stats_changed.emit()
				status_message.emit("TAMED & MOUNTED %s! (+50 XP, Shift = Sprint, [E] = Dismount)" % mob.species_name.replace("_", " "))
		"mount_ride":
			var target_mob = near.get("enemy")
			if target_mob is EnemyEntity and is_instance_valid(target_mob):
				var mob := target_mob as EnemyEntity
				active_mount = mob
				mob.is_mounted = true
				mob._update_label()
				global_position = mob.global_position + Vector3(0.0, 0.85, 0.0)
				status_message.emit("Mounted %s! (Shift = Sprint, [E] = Dismount)" % mob.species_name.replace("_", " "))
		"camp_bed":
			var bpos: Vector3 = near.get("pos", global_position) as Vector3
			respawn_position = bpos + Vector3(0.0, 1.5, 0.0)
			if progression != null:
				progression.hp = progression.max_hp
				progression.stamina = progression.max_stamina
				progression.spirituality = progression.max_spirituality
				progression.stats_changed.emit()
			if world != null:
				var hour_now := (world.time_of_day_sec / WorldManager.DAY_CYCLE_SECONDS) * 24.0
				if hour_now >= 18.0 or hour_now < 6.0:
					world.time_of_day_sec = WorldManager.DAY_CYCLE_SECONDS * 0.25 # 06:00 Dawn
				world.spawn_vfx_burst(bpos + Vector3(0, 0.8, 0), Color(0.45, 1.0, 0.65, 0.9), 1.0)
			status_message.emit("Rested at Camp Bed! Full HP/Stamina/Spirit & Respawn Point set.")
		"mine_prop":
			harvest_nearest_resource()
		"vehicle_exit":
			exit_active_vehicle()
		"vehicle":
			active_vehicle = near["vehicle"]
			var vnode: Node3D = active_vehicle["node"]
			if is_instance_valid(vnode):
				global_position = vnode.global_position + Vector3(0, 1.4, 0)
			var is_ship := String(active_vehicle["type"]) == "ship"
			if story_system:
				if is_ship:
					story_system.complete_side_mission("sm_harbor", progression)
					story_system.unlock_achievement("sea_captain")
					story_system.notify("ship", 1, progression)
				else:
					story_system.complete_side_mission("sm_steam_car", progression)
					story_system.unlock_achievement("road_baron")
					story_system.notify("steam_car", 1, progression)
			var mode_str := "Sailing" if is_ship else "Driving"
			status_message.emit("%s %s! (Hold Shift for Turbo/Full Sail, Press E to disembark)" % [mode_str, active_vehicle["name"]])
		"waygate":
			if teleport_system:
				var res := teleport_system.discover_waygate(String(near["gate_id"]), progression)
				if bool(res.get("already", false)):
					status_message.emit("Waygate [%s] ready — open Map [M] to Fast Travel!" % res["name"])
				else:
					status_message.emit("WAYGATE IGNITED: %s! (+45 XP, +25g) Open [M] to Fast Travel!" % res["name"])
		"shrine":
			if combat and progression:
				var was_unawakened := progression.pathway == "Unawakened Mortal"
				combat.awaken_random_pathway_from_shrine(progression)
				if was_unawakened and story_system:
					story_system.set_stat_max("shrine", 1, progression)
					story_system.unlock_achievement("fate_sealed")
					if dialogue_system and not story_system.seen_cutscenes.has("awakening"):
						story_system.seen_cutscenes["awakening"] = true
						dialogue_system.play_cutscene("awakening")
		_:
			interact_station_requested.emit(st_id)

func _toggle_target_lock() -> void:
	if is_instance_valid(locked_target):
		locked_target = null
		status_message.emit("Target Lock Released.")
		return
	var best: EnemyEntity = null
	var best_d := 28.0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e := node as EnemyEntity
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	if best:
		locked_target = best
		status_message.emit("Locked onto [%s]!" % best.tier)
	else:
		status_message.emit("No enemy within 28m to lock onto.")

func _perform_blox_dash() -> void:
	if dash_cooldown > 0.0:
		return
	var dash_cost := skill_tree.get_dodge_stamina_cost() if skill_tree else 18.0
	if progression and progression.stamina < dash_cost:
		status_message.emit("Not enough Stamina to Dodge!")
		return
	if progression:
		progression.stamina -= dash_cost
	dash_cooldown = 0.85
	dodge_iframe_timer = 0.35 # Epic Fight invincibility frames during dodge roll

	var input_vec := Vector2.ZERO
	if Input.is_action_pressed("move_forward"): input_vec.y -= 1.0
	if Input.is_action_pressed("move_back"): input_vec.y += 1.0
	if Input.is_action_pressed("move_left"): input_vec.x -= 1.0
	if Input.is_action_pressed("move_right"): input_vec.x += 1.0
	if input_vec.length() < 0.05:
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			var lx := Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X)
			var ly := Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y)
			var dodge_stick := ControllerConfig.process_stick(Vector2(lx, ly), pad_left_deadzone, pad_outer_deadzone, "Linear")
			if dodge_stick.length() > 0.0:
				input_vec = dodge_stick
		elif crossplay and crossplay.virtual_move_axis.length() > 0.05:
			input_vec = crossplay.virtual_move_axis
	var dodge_dir := (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	if dodge_dir.length() < 0.1:
		dodge_dir = -transform.basis.z.normalized()
	velocity = dodge_dir * 19.5 + Vector3(0, 2.0, 0)
	if world:
		world.spawn_vfx_burst(global_position + Vector3(0, 0.8, 0), Color(0.82, 0.92, 1.0, 0.55), 0.55)
	status_message.emit("Dodge Roll [i-Frames]!")

func _trigger_blox_skill(key_name: String) -> void:
	if combat == null or progression == null:
		return
	var res := combat.try_trigger_blox_skill(key_name, progression)
	if not bool(res.get("ok", false)):
		status_message.emit(String(res.get("message", "")))
		return
	var dmg := float(res["damage"])
	var weave_tag := ""
	var weave_mult := skill_tree.get_spell_weave_mult() if skill_tree else 1.30
	if spell_weave_timer > 0.0:
		dmg *= weave_mult
		spell_weave_timer = 0.0
		weave_tag = " [SPELL-WEAVE +%d%%!]" % int(round((weave_mult - 1.0) * 100.0))
	if perfect_dodge_buff_timer > 0.0:
		dmg *= (skill_tree.get_perfect_dodge_counter_mult() if skill_tree else 1.25)
		perfect_dodge_buff_timer = 0.0
	if rift_ambush_timer > 0.0:
		dmg *= 1.25
		rift_ambush_timer = 0.0
		weave_tag += " [RIFT AMBUSH +25%!]"
	if archon_buff_timer > 0.0:
		dmg *= 1.25
		archon_buff_timer = 0.0
		weave_tag += " [ARCHON WEAVE!]"
	if combat.active_slot == 4 and skill_tree and skill_tree.has_archon_weave():
		archon_buff_timer = 4.0

	var radius := float(res["radius"])
	var kb_mag := float(res["knockback"])
	if key_name == "C" and skill_tree and skill_tree.has_juggernaut_shockwave():
		radius *= 1.15
		dmg *= 1.15
	var is_hook := combat.active_slot == 3
	var arm_active := aura_haki != null and aura_haki.armament_active
	var gb_mult := 1.85 * (skill_tree.get_guard_break_mult(is_hook, not is_on_floor(), arm_active) if skill_tree else 1.0)
	var torpor_mult := skill_tree.get_torpor_mult(false, is_hook) if skill_tree else 1.0
	var status_tag := "BURNING" if (key_name == "C" and skill_tree and skill_tree.has_cataclysm_burn()) else ""
	var pull_in := key_name == "C" and is_hook and skill_tree != null and skill_tree.has_cyclone_pull()
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e := node as EnemyEntity
			if e.global_position.distance_to(global_position) <= radius:
				var dir_vec: Vector3 = (global_position - e.global_position) if pull_in else (e.global_position - global_position)
				var kb := dir_vec.normalized() * kb_mag
				e.take_damage(dmg, kb, status_tag, gb_mult, torpor_mult)
				hits += 1
				if aura_haki and arm_active:
					aura_haki.record_armament_hit(1)
	if world:
		world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.45, 0.82, 1.0, 0.72), clampf(radius * 0.18, 0.7, 1.8))
	status_message.emit("[%s] %s!%s (%d hit%s, %.0f dmg)" % [key_name, res["name"], weave_tag, hits, "" if hits == 1 else "s", dmg])

func _toggle_grapple() -> void:
	if is_grappling:
		is_grappling = false
		grapple_rope.visible = false
		return
	if combat == null or not combat.has_any_hook():
		status_message.emit("Acquire a Grappling Hook at the Merchant Shop [E] first!")
		return
	var spec := combat.get_equipped_hook_spec()
	var max_range := float(spec["range"]) * (skill_tree.get_grapple_range_mult() if skill_tree else 1.0)
	var hit := _raycast_from_camera(max_range)
	if not hit.is_empty():
		grapple_point = hit["position"]
		grapple_length = clampf(global_position.distance_to(grapple_point) * 0.88, 4.0, max_range)
		is_grappling = true
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec["color"]
		mat.emission_enabled = true
		mat.emission = spec["color"]
		grapple_rope.material_override = mat
		grapple_rope.visible = true
		status_message.emit("Grappled with %s!" % spec["name"])
	else:
		status_message.emit("Aim at a spire/surface within %.0fm." % max_range)

func _update_grapple_rope_mesh() -> void:
	var start := global_position + Vector3(0, 1.2, 0)
	var mid := (start + grapple_point) * 0.5
	var dist := start.distance_to(grapple_point)
	if dist < 0.1:
		return
	grapple_rope.global_position = mid
	grapple_rope.scale = Vector3(1.0, dist, 1.0)
	var dir := (grapple_point - start).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.99:
		grapple_rope.look_at(grapple_point, Vector3.UP)
		grapple_rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)

func _start_combat_motion(weapon_name: String, weapon_type: String) -> void:
	active_motion_profile = CombatMotionProfiles.get_profile(weapon_name, weapon_type)
	motion_duration = float(active_motion_profile.get("duration", 0.36))
	motion_elapsed = 0.0
	motion_active = true
	swing_anim_timer = motion_duration

func _update_player_motion(delta: float) -> void:
	if swing_anim_timer > 0.0:
		swing_anim_timer = maxf(0.0, swing_anim_timer - delta)
	if camera_shake_timer > 0.0:
		camera_shake_timer = maxf(0.0, camera_shake_timer - delta)
		if camera:
			camera.position = Vector3(
				randf_range(-camera_shake_strength, camera_shake_strength) * 0.08,
				randf_range(-camera_shake_strength, camera_shake_strength) * 0.06,
				0.0
			)
	elif camera:
		camera.position = camera.position.lerp(Vector3.ZERO, delta * 18.0)
	if not motion_active:
		if head_joint:
			head_joint.rotation = head_joint.rotation.lerp(Vector3.ZERO, delta * 10.0)
		if avatar_root:
			avatar_root.rotation.x = lerpf(avatar_root.rotation.x, 0.0, delta * 10.0)
			avatar_root.rotation.z = lerpf(avatar_root.rotation.z, 0.0, delta * 10.0)
		if weapon_joint:
			weapon_joint.rotation = weapon_joint.rotation.lerp(Vector3.ZERO, delta * 10.0)
		return

	motion_elapsed += delta
	var phase := clampf(motion_elapsed / maxf(motion_duration, 0.001), 0.0, 1.0)
	var pose := CombatMotionProfiles.sample_pose(active_motion_profile, phase, combo_step)
	if right_shoulder:
		right_shoulder.rotation = pose["right_shoulder"] as Vector3
	if left_shoulder:
		left_shoulder.rotation = pose["left_shoulder"] as Vector3
	if left_hip and right_hip:
		left_hip.rotation.x = float(pose["leg_swing"])
		right_hip.rotation.x = -float(pose["leg_swing"])
	if avatar_root:
		avatar_root.rotation.x = float((pose["torso"] as Vector3).z) * 0.45
		avatar_root.rotation.z = float((pose["torso"] as Vector3).x) * 0.45
	if head_joint:
		head_joint.rotation = pose["head"] as Vector3
	if weapon_joint:
		weapon_joint.rotation = Vector3(
			float((pose["right_shoulder"] as Vector3).z) * 0.22,
			float((pose["right_shoulder"] as Vector3).y) * 0.12,
			float(pose["weapon_roll"])
		)

	if phase >= 1.0:
		motion_active = false
		active_motion_profile.clear()

func _perform_attack() -> void:
	if attack_cooldown > 0.0 or melee_impact_pending or combat == null or progression == null:
		return
	var is_ranged := false
	var max_range := 4.4
	var label_name := "Combat Strike"
	var wtype := ""
	var motion_weapon_name := "Iron Knuckle Gauntlets"
	if combat.active_slot == 2 and combat.has_any_weapon():
		var w := combat.get_equipped_weapon()
		label_name = String(w["name"])
		wtype = String(w["type"])
		motion_weapon_name = label_name
		is_ranged = wtype in ["firearm", "crossbow", "arcane"]
		attack_cooldown = 0.22 if wtype == "firearm" else 0.30
		max_range = 75.0 if is_ranged else 4.6
	elif combat.active_slot == 4:
		label_name = "%s Bolt" % progression.pathway
		motion_weapon_name = "Dragonsteel Astral Blade"
		wtype = "arcane"
		is_ranged = true
		attack_cooldown = 0.34
		max_range = 60.0
	else:
		attack_cooldown = 0.26
	if skill_tree and (combat.active_slot == 1 or wtype in ["gauntlet", "claw"]):
		attack_cooldown *= skill_tree.get_brawler_cooldown_mult()
	var motion_profile := CombatMotionProfiles.get_profile(motion_weapon_name, wtype)
	var motion_reach := float(motion_profile.get("reach", 1.0))
	if not is_ranged:
		max_range = maxf(max_range, 4.4 + motion_reach * 0.34)
	attack_cooldown = maxf(attack_cooldown, float(motion_profile.get("duration", 0.36)) * 0.86)

	# Epic Fight 3-Hit Combo Chain
	combo_step = (combo_step % 3) + 1
	combo_reset_timer = 1.45
	_start_combat_motion(motion_weapon_name, wtype)
	var attack_forward := -transform.basis.z.normalized()
	if crossplay:
		_network_action_nonce += 1
		var target_position := global_position + attack_forward * 4.0
		if is_instance_valid(locked_target):
			target_position = locked_target.global_position
		crossplay.submit_authoritative_combat_action("attack", target_position, _network_action_nonce)
	var combo_mult := 1.0 if combo_step == 1 else (1.25 if combo_step == 2 else 1.70)
	if combo_step == 3 and skill_tree:
		combo_mult *= skill_tree.get_heavy_finisher_mult()
	if skill_tree:
		combo_mult *= skill_tree.get_aerial_damage_mult(not is_on_floor())
	var arm_active := aura_haki != null and aura_haki.armament_active
	var guard_break := (1.0 if combo_step < 3 else 2.25) * (skill_tree.get_guard_break_mult(false, not is_on_floor(), arm_active) if skill_tree else 1.0)
	var torpor_mult := skill_tree.get_torpor_mult(combo_step == 3, false) if skill_tree else 1.0
	if wtype == "gauntlet":
		torpor_mult *= 1.35
	var combo_tag: String = ["Slash I", "Cleave II", "HEAVY FINISHER III"][combo_step - 1]
	if perfect_dodge_buff_timer > 0.0:
		combo_mult *= (skill_tree.get_perfect_dodge_counter_mult() if skill_tree else 1.35)
		perfect_dodge_buff_timer = 0.0
		combo_tag += " + COUNTER!"
	if rift_ambush_timer > 0.0:
		combo_mult *= 1.25
		rift_ambush_timer = 0.0
		combo_tag += " + AMBUSH!"
	if duelist_crit_timer > 0.0:
		combo_mult *= 1.25
		duelist_crit_timer = 0.0
		combo_tag += " + DUELIST!"
	if archon_buff_timer > 0.0:
		combo_mult *= 1.25
		archon_buff_timer = 0.0
		combo_tag += " + ARCHON!"

	if is_ranged:
		var hit := _raycast_from_camera(max_range)
		if not hit.is_empty():
			var collider: Object = hit["collider"]
			if collider is EnemyEntity:
				var enemy := collider as EnemyEntity
				var is_headshot: bool = float(hit["position"].y) > (enemy.global_position.y + 1.35)
				var dmg := combat.compute_attack_damage(progression, is_headshot, combo_mult)
				var kb_dir := (enemy.global_position - global_position).normalized()
				enemy.take_damage(dmg, kb_dir * 8.0, "", guard_break, torpor_mult)
				spell_weave_timer = 1.25
				if combat.active_slot == 4 and skill_tree and skill_tree.has_archon_weave():
					archon_buff_timer = 4.0
				if skill_tree and skill_tree.has_spirit_siphon():
					progression.spirituality = minf(progression.max_spirituality, progression.spirituality + 8.0)
					progression.stats_changed.emit()
				if world:
					world.spawn_vfx_burst(hit["position"], Color(1.0, 0.85, 0.35, 0.85), 0.55)
				var tag := " [HEADSHOT!]" if is_headshot else ""
				combat_hit_landed.emit(enemy)
				if combat_feedback:
					combat_feedback.register_hit(dmg, hit["position"], combo_step == 3)
				status_message.emit("%s (%s) hit %s for %.0f dmg%s" % [label_name, combo_tag, enemy.tier, dmg, tag])
				return
		status_message.emit("Fired %s" % label_name)
		return

	melee_impact_pending = true
	var impact_delay := motion_duration * clampf(float(motion_profile.get("impact", 0.62)), 0.05, 0.95)
	await get_tree().create_timer(impact_delay).timeout
	melee_impact_pending = false
	if not is_instance_valid(self):
		return

	# Dynamic Melee Cleave Arc (hits all enemies in front cone — Epic Fight / Hammerwatch feel!)
	var forward := -transform.basis.z.normalized()
	velocity += forward * (4.5 if combo_step < 3 else 7.5) # Forward combat lunge momentum
	var melee_hits := 0
	var landed_enemy: EnemyEntity = null
	var dmg := combat.compute_attack_damage(progression, false, combo_mult)
	if aura_haki:
		dmg *= aura_haki.get_armament_damage_mult()
	if skill_tree:
		dmg *= skill_tree.get_melee_damage_mult()
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e := node as EnemyEntity
			var to_e: Vector3 = e.global_position - global_position
			var d := to_e.length()
			if d <= max_range and (d < 1.8 or forward.dot(to_e.normalized()) > 0.25):
				if landed_enemy == null:
					landed_enemy = e
				var kb_strength := 7.0 if combo_step < 3 else 14.5
				e.take_damage(dmg, to_e.normalized() * kb_strength, "", guard_break, torpor_mult)
				if combo_step == 3 and skill_tree and skill_tree.has_sovereign_heavy_stagger():
					e.stun_timer = maxf(e.stun_timer, 0.7)
				melee_hits += 1
				spell_weave_timer = 1.25
				if skill_tree and skill_tree.has_spirit_siphon():
					progression.spirituality = minf(progression.max_spirituality, progression.spirituality + 8.0)
				if aura_haki:
					aura_haki.record_armament_hit(1)
	if combo_step == 3 and skill_tree and skill_tree.has_juggernaut_shockwave():
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if e.global_position.distance_to(global_position) <= 7.5:
					var sk_kb: Vector3 = (e.global_position - global_position).normalized() * 12.0
					e.take_damage(dmg * 0.45, sk_kb, "", guard_break * 1.2, torpor_mult)
		if world:
			world.spawn_vfx_burst(global_position + Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.15, 0.85), 1.6, true)
	if landed_enemy != null:
		combat_hit_landed.emit(landed_enemy)
		if combat_feedback:
			combat_feedback.register_hit(dmg, landed_enemy.global_position, combo_step == 3)
	if melee_hits > 0 and skill_tree and skill_tree.has_spirit_siphon():
		progression.stats_changed.emit()
	if world:
		var burst_col := Color(1.0, 0.78, 0.22, 0.82) if combo_step == 3 else Color(0.92, 0.94, 1.0, 0.65)
		world.spawn_vfx_burst(global_position + forward * 1.8 + Vector3(0, 1.1, 0), burst_col, 0.95 if combo_step == 3 else 0.55)
	if melee_hits > 0:
		status_message.emit("%s [%s] cleaved %d foe%s for %.0f dmg!" % [label_name, combo_tag, melee_hits, "" if melee_hits == 1 else "s", dmg])
	else:
		status_message.emit("%s [%s]" % [label_name, combo_tag])

func _trigger_racial_ability() -> void:
	if racial == null:
		return
	var res := racial.activate_racial_signature_ability(self)
	if not bool(res.get("activated", false)):
		status_message.emit(String(res.get("reason", "Ability on cooldown")))
		return
	status_message.emit("Bloodline Ability: %s!" % res["ability_name"])
	if bool(res.get("stamina_reset", false)) and progression:
		progression.stamina = progression.max_stamina
		dash_cooldown = 0.0
		progression.stats_changed.emit()
	if world:
		world.spawn_vfx_burst(global_position + Vector3(0, 1.2, 0), Color(0.95, 0.38, 0.22, 0.82), 1.6)
	if res.has("cone_flame_damage") or res.has("lifesteal_pulse_damage"):
		var dmg := float(res.get("cone_flame_damage", res.get("lifesteal_pulse_damage", 35.0)))
		var status_tag := String(res.get("applies_status", ""))
		var hits := 0
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if e.global_position.distance_to(global_position) <= 12.0:
					var kb: Vector3 = (e.global_position - global_position).normalized() * 14.0
					e.take_damage(dmg, kb, status_tag, 2.0)
					hits += 1
		if res.has("heal_amount") and progression and hits > 0:
			var scaled_heal := float(res["heal_amount"]) * (0.5 + 0.5 * float(mini(hits, 3)))
			progression.hp = minf(progression.max_hp, progression.hp + scaled_heal)
			progression.stats_changed.emit()

func _place_holographic_ping() -> void:
	if world == null:
		return
	var hit := _raycast_from_camera(140.0)
	var pos := Vector3.ZERO
	if not hit.is_empty():
		pos = hit["position"]
	else:
		var fwd := -transform.basis.z.normalized()
		pos = global_position + fwd * 8.0
		pos.y = world.get_terrain_height(pos.x, pos.z) + 0.2
	world.spawn_holographic_ping(pos, "WAYPOINT")
	status_message.emit("3D Holographic Ping placed!")

func receive_enemy_attack(raw_damage: float, attacker: EnemyEntity) -> void:
	if combat == null or progression == null or creative_mode or god_mode:
		return
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "SPIRIT_KIN":
		var phase_chance := clampf(0.60 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0), 0.1, 0.9)
		if randf() < phase_chance:
			if world:
				world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.65, 0.55, 1.0, 0.85), 1.1, true)
			status_message.emit("Astral Veil Phase — Slipped past incoming strike!")
			return
	# Blox Fruits-style Observation Aura (Instinct) automatic dodge
	if aura_haki and aura_haki.try_observation_dodge():
		if skill_tree and skill_tree.has_sage_dodge_heal():
			progression.hp = minf(progression.max_hp, progression.hp + progression.max_hp * 0.10)
			progression.stats_changed.emit()
		if world:
			world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.95, 0.85, 0.25, 0.85), 1.1, true)
		return
	# Perfect Dodge i-Frames (Epic Fight / Hogwarts Legacy evasive counter!)
	if dodge_iframe_timer > 0.0:
		perfect_dodge_buff_timer = 3.0
		var stam_restore := skill_tree.get_perfect_dodge_stamina_restore() if skill_tree else 25.0
		progression.stamina = minf(progression.max_stamina, progression.stamina + stam_restore)
		if skill_tree and skill_tree.has_blademaster_reset():
			combat.skill_cooldowns["Z"] = 0.0
			combat.skill_cooldowns["X"] = 0.0
			duelist_crit_timer = 4.0
		if world:
			world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.35, 0.95, 1.0, 0.85), 1.1)
		if story_system:
			story_system.unlock_achievement("perfect_dodge")
			story_system.notify("dodge", 1, progression)
		pad_rumble(0.5, 0.0, 0.12)
		status_message.emit("PERFECT DODGE! (+%.0f Stamina & Counter Buff!)" % stam_restore)
		return

	var reflect_mult := skill_tree.get_parry_reflect_mult() if skill_tree else 1.0
	var eval := combat.evaluate_incoming_hit(raw_damage, reflect_mult)
	var dmg := float(eval["damage_taken"])
	var total_dr := combat.get_armor_damage_reduction()
	if skill_tree:
		total_dr += skill_tree.get_damage_reduction_bonus()
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "DRAGONBORN":
		total_dr += 0.25 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0)
	dmg *= (1.0 - clampf(total_dr, 0.0, 0.80)) # Hard cap 80% DR so armor + skills never grant immunity
	if aura_haki:
		dmg *= aura_haki.get_armament_defense_mult()
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "IRONFORGE_DWARF":
		dmg *= 0.55
	progression.hp = maxf(0.0, progression.hp - dmg)
	if combat_feedback:
		combat_feedback.register_hit(dmg, global_position + Vector3(0, 1.1, 0), dmg >= 20.0)
	if dmg > 0.0:
		# Hit rumble scales with the share of the 100-HP baseline lost in one blow.
		var hit_share := clampf(dmg / ProgressionSystem.BASE_MAX_HP, 0.0, 1.0)
		pad_rumble(0.35 + hit_share, 0.15 + hit_share * 1.6, 0.18 + hit_share * 0.3)
	if float(eval["reflect_damage"]) > 0.0 and is_instance_valid(attacker):
		var kb := (attacker.global_position - global_position).normalized() * 12.0
		if eval["result"] == "CRITICAL_PARRY":
			pad_rumble(0.9, 0.6, 0.22)
			attacker.apply_parry_break(float(eval["reflect_damage"]), 2.2, kb)
			if skill_tree and skill_tree.has_blademaster_reset():
				combat.skill_cooldowns["Z"] = 0.0
				combat.skill_cooldowns["X"] = 0.0
				duelist_crit_timer = 4.0
			if story_system:
				story_system.unlock_achievement("master_parry")
				story_system.notify("parry", 1, progression)
			if world:
				world.spawn_vfx_burst(attacker.global_position + Vector3(0, 1.2, 0), Color(1.0, 0.88, 0.30, 0.9), 1.4, true)
		else:
			attacker.take_damage(float(eval["reflect_damage"]), kb, "", 1.2)
			attacker.stun_timer = 0.6
	if progression.hp <= 0.0:
		respawn_character()
	else:
		progression.stats_changed.emit()

func respawn_character() -> String:
	if not active_vehicle.is_empty():
		exit_active_vehicle()
	if active_mount != null and is_instance_valid(active_mount):
		exit_active_mount()
	is_grappling = false
	if grapple_rope != null:
		grapple_rope.visible = false
	if progression != null:
		progression.hp = progression.max_hp
		progression.stamina = progression.max_stamina
		progression.spirituality = progression.max_spirituality
		progression.stats_changed.emit()
	if world != null:
		world.update_chunks_around(respawn_position)
	if is_inside_tree():
		global_position = respawn_position
	else:
		position = respawn_position
	velocity = Vector3.ZERO
	var msg := "Respawned at Camp Bed / Hub Bed (Inventory Kept)!"
	status_message.emit(msg)
	return msg

func _update_build_preview() -> void:
	if not build_mode_active or world == null or ui_blocking_input:
		if _build_preview_node != null and is_instance_valid(_build_preview_node):
			_build_preview_node.visible = false
		return
	if _build_preview_node == null or not is_instance_valid(_build_preview_node):
		_build_preview_node = MeshInstance3D.new()
		_build_preview_node.name = "BuildCursorPreview"
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.0, 0.35, 2.0)
		_build_preview_node.mesh = bmesh
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.28, 0.92, 1.0, 0.42)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.emission_enabled = true
		pmat.emission = Color(0.28, 0.92, 1.0)
		pmat.emission_energy_multiplier = 1.4
		_build_preview_node.material_override = pmat
		world.add_child(_build_preview_node)
	var pos := _get_build_target_pos()
	var tool := BUILD_TOOLS[build_tool_index]
	if tool in ["block", "wall"]:
		pos.x = roundf(pos.x * 0.5) * 2.0
		pos.z = roundf(pos.z * 0.5) * 2.0
		pos.y = maxf(world.get_terrain_height(pos.x, pos.z), floorf(pos.y * 0.5) * 2.0)
	_build_preview_node.global_position = pos + Vector3(0.0, 0.2, 0.0)
	_build_preview_node.rotation.y = rotation.y
	_build_preview_node.scale = Vector3(2.2, 1.0, 2.2) if tool in ["dig", "raise"] else Vector3.ONE
	_build_preview_node.visible = true

func _raycast_from_camera(max_dist: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var target := origin + (-camera.global_transform.basis.z * max_dist)
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [get_rid()]
	return space.intersect_ray(query)
