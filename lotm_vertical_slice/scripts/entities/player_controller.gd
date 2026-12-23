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
	{"id": "forge", "label": "Realistic Forge", "pos": Vector3(-8, 0.6, -6), "range": 3.6},
	{"id": "cauldron", "label": "Ritual Cauldron", "pos": Vector3(8, 0.7, -6), "range": 3.6},
	{"id": "merchant", "label": "Merchant Shop", "pos": Vector3(11, 1.2, 6), "range": 3.6},
	{"id": "smeltery_forge", "label": "Smeltery Forge (Workshop)", "pos": Vector3(-14.0, 0.6, -6.0), "range": 3.6, "workshop_tab": "Smeltery"},
	{"id": "steampunk_mill", "label": "Create Steampunk Mill (Create & Flux)", "pos": Vector3(20.0, 0.6, 48.0), "range": 4.8, "workshop_tab": "Create & Flux"},
	{"id": "culinary_hearth", "label": "Culinary Hearth & Perfumery", "pos": Vector3(4.0, 0.6, 10.0), "range": 3.6, "workshop_tab": "Kitchen & Perfumes"}
]

const SKIN_SSS_SHADER := preload("res://assets/shaders/character_skin_sss.gdshader")
const AURA_HAKI_SHADER := preload("res://assets/shaders/aura_haki_rim.gdshader")
const ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0) # #12141A

const PATHWAY_EVOLUTION_PALETTES := {
	"Unawakened Mortal": {"primary": Color(0.16, 0.19, 0.26), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.78, 0.61, 0.24)},
	"Seer of Fog": {"primary": Color(0.15, 0.12, 0.25), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.62, 0.40, 0.98)},
	"Chronos Weaver": {"primary": Color(0.11, 0.18, 0.25), "accent": Color(0.88, 0.76, 0.42), "emissive": Color(0.39, 0.82, 1.0)},
	"Rift Walker": {"primary": Color(0.11, 0.14, 0.24), "accent": Color(0.45, 0.94, 0.87), "emissive": Color(0.55, 0.36, 0.96)},
	"Mind Architect": {"primary": Color(0.18, 0.15, 0.28), "accent": Color(0.85, 0.71, 0.31), "emissive": Color(0.89, 0.72, 0.14)},
	"Solar Herald": {"primary": Color(0.26, 0.18, 0.10), "accent": Color(0.96, 0.76, 0.29), "emissive": Color(1.0, 0.82, 0.40)},
	"Tempest Sovereign": {"primary": Color(0.09, 0.16, 0.27), "accent": Color(0.49, 0.83, 0.99), "emissive": Color(0.22, 0.74, 0.97)},
	"Ivory Scholar": {"primary": Color(0.26, 0.24, 0.22), "accent": Color(0.92, 0.88, 0.80), "emissive": Color(0.96, 0.90, 0.77)},
	"Penitent Shade": {"primary": Color(0.13, 0.12, 0.18), "accent": Color(0.58, 0.64, 0.72), "emissive": Color(0.65, 0.55, 0.98)},
	"Nocturne Veil": {"primary": Color(0.12, 0.10, 0.17), "accent": Color(0.55, 0.36, 0.96), "emissive": Color(0.75, 0.52, 0.99)},
	"Pale Ferryman": {"primary": Color(0.12, 0.18, 0.20), "accent": Color(0.60, 0.96, 0.89), "emissive": Color(0.37, 0.92, 0.83)},
	"Dusk Colossus": {"primary": Color(0.24, 0.14, 0.13), "accent": Color(0.85, 0.47, 0.08), "emissive": Color(0.96, 0.62, 0.09)},
	"Calamity Witch": {"primary": Color(0.21, 0.11, 0.18), "accent": Color(0.96, 0.25, 0.37), "emissive": Color(0.98, 0.44, 0.52)},
	"War Marshal": {"primary": Color(0.25, 0.11, 0.13), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.94, 0.27, 0.27)},
	"Arcane Hermit": {"primary": Color(0.13, 0.14, 0.25), "accent": Color(0.77, 0.71, 0.99), "emissive": Color(0.51, 0.55, 0.97)},
	"Forge Savant": {"primary": Color(0.20, 0.15, 0.12), "accent": Color(0.98, 0.45, 0.09), "emissive": Color(0.98, 0.57, 0.24)},
	"Fate Spinner": {"primary": Color(0.15, 0.13, 0.22), "accent": Color(0.92, 0.70, 0.08), "emissive": Color(0.75, 0.52, 0.99)},
	"Verdant Matron": {"primary": Color(0.10, 0.20, 0.15), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.29, 0.87, 0.50)},
	"Crimson Lunar": {"primary": Color(0.26, 0.09, 0.13), "accent": Color(0.96, 0.25, 0.37), "emissive": Color(0.88, 0.11, 0.28)},
	"Abyssal Maw": {"primary": Color(0.20, 0.10, 0.10), "accent": Color(0.86, 0.15, 0.15), "emissive": Color(0.98, 0.45, 0.09)},
	"Bound Wraith": {"primary": Color(0.12, 0.16, 0.21), "accent": Color(0.40, 0.91, 0.98), "emissive": Color(0.13, 0.83, 0.93)},
	"Shadow Sovereign": {"primary": Color(0.11, 0.11, 0.15), "accent": Color(0.62, 0.40, 0.98), "emissive": Color(0.49, 0.23, 0.93)},
	"Law Arbiter": {"primary": Color(0.18, 0.15, 0.12), "accent": Color(0.92, 0.70, 0.08), "emissive": Color(0.98, 0.80, 0.08)},
	"Mirage Dancer": {"primary": Color(0.19, 0.12, 0.24), "accent": Color(0.96, 0.45, 0.71), "emissive": Color(0.91, 0.47, 0.98)},
	"Gilded Miser": {"primary": Color(0.23, 0.18, 0.10), "accent": Color(0.98, 0.75, 0.14), "emissive": Color(0.99, 0.88, 0.28)},
	"Iron Orator": {"primary": Color(0.17, 0.19, 0.23), "accent": Color(0.58, 0.64, 0.72), "emissive": Color(0.89, 0.91, 0.94)},
	"Ash Nomad": {"primary": Color(0.20, 0.14, 0.12), "accent": Color(0.92, 0.35, 0.05), "emissive": Color(0.99, 0.73, 0.45)},
	"Waking Dreamer": {"primary": Color(0.15, 0.13, 0.25), "accent": Color(0.65, 0.71, 0.99), "emissive": Color(0.78, 0.82, 0.99)},
	"Soul Broker": {"primary": Color(0.12, 0.18, 0.16), "accent": Color(0.20, 0.83, 0.60), "emissive": Color(0.43, 0.91, 0.72)},
	"Thorn Penitent": {"primary": Color(0.15, 0.18, 0.12), "accent": Color(0.52, 0.80, 0.09), "emissive": Color(0.64, 0.90, 0.21)},
	"Star Magistrate": {"primary": Color(0.11, 0.14, 0.24), "accent": Color(0.99, 0.90, 0.54), "emissive": Color(0.58, 0.77, 0.99)}
}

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
var weather_system: WeatherCrisisSystem = null
var water_flow_system: WaterFlowSystem = null
var tutorial_system: TutorialModeSystem = null
var vr_xr_manager: VRXRManager = null
var _pre_haki_materials: Dictionary = {} # MeshInstance3D -> outfit/skin Material captured before Armament coating
var _modular_armor_nodes: Array[Node3D] = []

var cam_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var preview_camera: Camera3D

# 7.5-head stylized-realistic customizable 3D rig (Male / Female tailored + SSS skin + Evolution)
var body_type: String = "male"
var avatar_root: Node3D
var humanoid_rig: HumanoidRig = null
var humanoid_anim: HumanoidAnimator = null
var epic_fight_motion: EpicFightMotionSystem = null
var meditation_system: MeditationCultivationSystem = null
var _meditation_aura_ring: MeshInstance3D = null
var harvest_food_system: HarvestFoodAndPerfumeSystem = null
var equipped_ammo_id: String = ""
var equipped_armor_override: String = ""
var equipped_armor_rarity_override: int = 0
var equipped_weapon_override: Variant = null
var equipped_weapon_rarity_override: int = -1
var core_attribute_points: Dictionary = {
	"strength": 10,
	"agility": 10,
	"vitality": 10,
	"endurance": 10,
	"intelligence": 10,
	"wisdom": 10,
	"perception": 10,
	"luck": 10,
}
var evolution_visual_root: Node3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var left_forearm: MeshInstance3D
var right_forearm: MeshInstance3D
var left_hand: MeshInstance3D
var right_hand: MeshInstance3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var left_shin: MeshInstance3D
var right_shin: MeshInstance3D
var left_boot: MeshInstance3D
var right_boot: MeshInstance3D
var left_shoulder: Node3D
var right_shoulder: Node3D
var left_hip: Node3D
var right_hip: Node3D
var head_joint: Node3D
var weapon_joint: Node3D
var head_mesh: MeshInstance3D
var jaw_mesh: MeshInstance3D
var brow_mesh: MeshInstance3D
var nose_mesh: MeshInstance3D
var lips_mesh: MeshInstance3D
var cheek_meshes: Array[MeshInstance3D] = []
var ear_meshes: Array[MeshInstance3D] = []
var eye_meshes: Array[MeshInstance3D] = []
var eye_sclera_meshes: Array[MeshInstance3D] = []
var eye_cornea_meshes: Array[MeshInstance3D] = []
var eyelid_meshes: Array[MeshInstance3D] = []
var orbital_recess_meshes: Array[MeshInstance3D] = []
var hair_mesh: MeshInstance3D
var hair_layers_root: Node3D
var headgear_root: Node3D
var facial_feature_root: Node3D
var race_traits_root: Node3D
var dragonborn_variant_idx: int = 0
var neck_mesh: MeshInstance3D
var torso_mesh: MeshInstance3D
var chest_relief_mesh: MeshInstance3D
var collar_mesh: MeshInstance3D
var lapels_mesh: MeshInstance3D
var coat_mesh: MeshInstance3D
var sash_mesh: MeshInstance3D
var belt_buckle_mesh: MeshInstance3D
var weapon_mesh: MeshInstance3D
var _equipped_weapon_glb: Node3D = null
var torch_light: OmniLight3D
var grapple_rope: MeshInstance3D
var _grapple_sheen_rope: MeshInstance3D
var _grapple_hook_head: Node3D
var _grapple_hook_core: MeshInstance3D
var _grapple_core_mat: StandardMaterial3D
var _grapple_sheen_mat: StandardMaterial3D
var _grapple_hook_core_mat: StandardMaterial3D
var _grapple_launch_timer: float = 0.0
var _grapple_recoil_timer: float = 0.0
var _grapple_recoil_point: Vector3 = Vector3.ZERO
var walk_cycle: float = 0.0
var _was_on_floor: bool = true

enum CameraPerspective { FIRST_PERSON, THIRD_PERSON_BACK, THIRD_PERSON_FRONT }

var mouse_sensitivity := 0.0028
var mouse_ads_sensitivity := 0.65
var mouse_smoothing := 0.25
var controller_look_speed := 2.6
var invert_x: bool = false # mouse look
var invert_y: bool = false # mouse look
var camera_shoulder_offset: float = 0.55
var _cam_look_accum: Vector2 = Vector2.ZERO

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
var keyboard_preset: String = "default"
var _prev_char_yaw: float = 0.0
var _look_yaw_smoothed: float = 0.0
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
var _attack_buffer_timer: float = 0.0
var _melee_swing_seq: int = 0
var active_motion_profile: Dictionary = {}
var dodge_iframe_timer: float = 0.0
var perfect_dodge_buff_timer: float = 0.0
var spell_weave_timer: float = 0.0
var rift_ambush_timer: float = 0.0
var duelist_crit_timer: float = 0.0
var archon_buff_timer: float = 0.0
var appearance_state: Dictionary = {}
var _base_coat_color: Color = Color(0.14, 0.17, 0.25)
var _base_accent_color: Color = Color(0.78, 0.64, 0.26)
var _base_skin_color: Color = Color(0.38, 0.24, 0.16)
var _base_hair_color: Color = Color(0.08, 0.08, 0.10)
var _base_eye_color: Color = Color(0.95, 0.78, 0.28)
var _skin_sss_material: ShaderMaterial
var _current_face_preset: Dictionary = {}
var _current_hair_style: String = "Victorian Swept"
var _evo_anim_time: float = 0.0
var _evo_halo_group: Node3D
var _evo_halo_rings: Array[Node3D] = []
var _evo_orbit_rings: Array[Node3D] = []
var _evo_motes: Array[Node3D] = []
var _evo_dorsal_crest: Node3D
var _evo_cuff_left: MeshInstance3D
var _evo_cuff_right: MeshInstance3D
var _evo_mantle_group: Node3D
var _evo_seq_rank: int = 10
var _evo_mastery_ratio: float = 0.0
var _evo_pathway_name: String = "Unawakened Mortal"
var _last_evo_signature: String = ""
var _idle_left_shoulder_rot: Vector3 = Vector3(0.03, 0.0, 0.08)
var _idle_right_shoulder_rot: Vector3 = Vector3(0.03, 0.0, -0.08)
var _idle_left_hip_rot: Vector3 = Vector3.ZERO
var _idle_right_hip_rot: Vector3 = Vector3.ZERO
var locked_target: EnemyEntity = null
var lock_on_reticle: Node3D = null
var _hitstop_timer: float = 0.0
var _combat_squash_timer: float = 0.0
var _combat_squash_duration: float = 0.14
var _combat_squash_target: Vector3 = Vector3.ONE
var _dialogue_cam_focus_active: bool = false
var _dialogue_cam_focus_pos: Vector3 = Vector3.ZERO
var _dialogue_cam_focus_blend: float = 0.0
var camera_shake_strength: float = 0.0
var camera_shake_timer: float = 0.0
var camera_shake_enabled: bool = true
var camera_shake_scale: float = 1.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
const COYOTE_TIME_SEC: float = 0.12
const JUMP_BUFFER_SEC: float = 0.15
var combat_cues_enabled: bool = true
var combat_feedback: CombatFeedbackSystem
var _network_action_nonce: int = 0
var _armament_shader_mat: ShaderMaterial = null
var _observation_aura_root: Node3D = null
var _observation_halo_mat: ShaderMaterial = null
var _observation_wave_ring: MeshInstance3D = null
var _observation_wave_mat: StandardMaterial3D = null
var _eye_base_lum_col: Color = Color(0.95, 0.78, 0.28)
var _eye_base_lum_energy: float = 0.75
var _fov_impulse_deg: float = 0.0
var _fov_impulse_timer: float = 0.0
var _fov_impulse_duration: float = 0.25
var _grapple_fov_kick: float = 0.0
var _slash_trail_emitted: bool = false
var _last_reduced_motion_aura: bool = false
var _creator_studio_lights: Node3D = null
var _dragon_wing_nodes: Array[Dictionary] = []
var _last_dash_ms: int = 0
var _bow_draw_timer: float = 0.0
var _current_culture: String = ""
var _last_region_probe_pos: Vector3 = Vector3(99999.0, 99999.0, 99999.0)
var _current_attire: String = ""

# Controller trigger edge detection
var _prev_r2_pressed: bool = false
var _controller_sprint_toggle: bool = false

func set_creative_mode(enabled: bool) -> void:
	creative_mode = enabled
	god_mode = enabled
	if not enabled:
		is_flying = false

var _camera_ctrl: PlayerCameraController = null
var _ability_aura_ctrl: PlayerAbilityAuraController = null

func _get_camera_ctrl() -> PlayerCameraController:
	if _camera_ctrl == null:
		_camera_ctrl = PlayerCameraController.new(self)
	return _camera_ctrl

func _get_ability_aura_ctrl() -> PlayerAbilityAuraController:
	if _ability_aura_ctrl == null:
		_ability_aura_ctrl = PlayerAbilityAuraController.new(self)
	return _ability_aura_ctrl

func apply_mouse_look_step(delta: float, is_aiming: bool = false) -> void:
	if _cam_look_accum.length_squared() <= 0.000001 or cam_pivot == null:
		return
	var blend: float = 1.0 if mouse_smoothing <= 0.01 else clampf(delta * lerpf(32.0, 9.0, clampf(mouse_smoothing, 0.0, 0.85)), 0.08, 1.0)
	var step_delta: Vector2 = _cam_look_accum * blend
	_cam_look_accum -= step_delta
	if _cam_look_accum.length_squared() < 0.000001:
		_cam_look_accum = Vector2.ZERO
	if _dialogue_cam_focus_active and step_delta.length() > 2.0:
		clear_dialogue_camera_focus()
	var eff_sens: float = mouse_sensitivity * (mouse_ads_sensitivity if is_aiming else 1.0)
	var mx_sign: float = 1.0 if invert_x else -1.0
	var my_sign: float = 1.0 if invert_y else -1.0
	rotate_y(mx_sign * step_delta.x * eff_sens)
	cam_pivot.rotate_x(my_sign * step_delta.y * eff_sens)
	cam_pivot.rotation.x = clampf(cam_pivot.rotation.x, -1.25, 1.15)

func set_camera_perspective(mode: int) -> void:
	_get_camera_ctrl().set_camera_perspective(mode)

func cycle_camera_perspective() -> void:
	_get_camera_ctrl().cycle_camera_perspective()

func set_dialogue_camera_focus(npc_pos: Vector3) -> void:
	_dialogue_cam_focus_active = true
	_dialogue_cam_focus_pos = npc_pos

func clear_dialogue_camera_focus() -> void:
	_dialogue_cam_focus_active = false

func is_dialogue_camera_focus_active() -> bool:
	return _dialogue_cam_focus_active

func _trigger_combat_squash(target_scale: Vector3, duration: float = 0.14) -> void:
	if reduced_motion:
		return
	_combat_squash_target = target_scale
	_combat_squash_duration = maxf(0.05, duration)
	_combat_squash_timer = _combat_squash_duration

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
	skill_sys: SkillTreeSystem = null,
	wth_sys: WeatherCrisisSystem = null
) -> void:
	SettingsSystem.ensure_arrow_movement_bindings()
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
	weather_system = wth_sys
	if aura_haki:
		aura_haki.armament_stage_changed.connect(_refresh_armament_aura_visual)
		aura_haki.observation_changed.connect(_refresh_observation_aura_visual)
	if progression:
		progression.pathway_awakened.connect(_on_pathway_awakened)
		progression.stats_changed.connect(_on_progression_stats_changed)
	if skill_tree:
		skill_tree.skill_tree_changed.connect(_on_skill_tree_changed)

	_build_player_visuals_and_camera()
	if combat:
		combat.loadout_changed.connect(refresh_weapon_visual)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	refresh_weapon_visual()
	refresh_pathway_evolution_visuals(true)
	_refresh_observation_aura_visual()
	set_preview_mode(true)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		status_message.emit("Controller Connected: %s (Plug & Play Ready!)" % Input.get_joy_name(device))
	else:
		status_message.emit("Controller Disconnected.")

func _normalize_body_type(raw_type: String) -> String:
	var low := raw_type.strip_edges().to_lower()
	return "female" if low == "female" else "male"

func _floor_albedo(col: Color) -> Color:
	return Color(
		maxf(col.r, ALBEDO_FLOOR.r),
		maxf(col.g, ALBEDO_FLOOR.g),
		maxf(col.b, ALBEDO_FLOOR.b),
		col.a
	)

func _make_anime_mat(col: Color, rough: float = 0.55, rim: float = 0.45, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _floor_albedo(col)
	mat.roughness = rough
	mat.metallic = metal
	mat.rim_enabled = true
	mat.rim = rim
	mat.rim_tint = 0.35
	return mat

func _make_hair_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _floor_albedo(col)
	mat.roughness = 0.36
	mat.metallic = 0.06
	mat.anisotropy_enabled = true
	mat.anisotropy = 0.72
	mat.rim_enabled = true
	mat.rim = 0.55
	mat.rim_tint = 0.40
	return mat

func _floor_skin_srgb(col: Color) -> Color:
	# Enforce #12141A sRGB luminance & per-channel floor in GDScript while preserving warm melanin hue ratios.
	var floor_luma := ALBEDO_FLOOR.get_luminance()
	var luma := col.get_luminance()
	var out_col := col
	if luma <= 0.0001:
		out_col = Color(0.16, 0.10, 0.07, col.a)
	elif luma < floor_luma:
		var scale := floor_luma / luma
		out_col = Color(minf(col.r * scale, 1.0), minf(col.g * scale, 1.0), minf(col.b * scale, 1.0), col.a)
	return Color(
		maxf(out_col.r, ALBEDO_FLOOR.r),
		maxf(out_col.g, ALBEDO_FLOOR.g),
		maxf(out_col.b, ALBEDO_FLOOR.b),
		out_col.a
	)

func _make_skin_sss_mat(col: Color, seq_glow_strength: float = 0.0, seq_glow_col: Color = Color(0.62, 0.40, 0.98)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SKIN_SSS_SHADER
	var floored_col := _floor_skin_srgb(col)
	var luma := clampf(floored_col.get_luminance(), 0.0, 1.0)
	mat.set_shader_parameter("albedo_color", floored_col)
	mat.set_shader_parameter("roughness", lerpf(0.50, 0.57, luma))
	mat.set_shader_parameter("sss_strength", lerpf(0.24, 0.16, luma))
	mat.set_shader_parameter("sss_tint", Color(0.545, 0.149, 0.208, 1.0))
	mat.set_shader_parameter("rim_strength", 0.36)
	mat.set_shader_parameter("rim_power", 3.2)
	mat.set_shader_parameter("rim_tint", Color(0.92, 0.76, 0.58, 1.0))
	mat.set_shader_parameter("sequence_glow_strength", seq_glow_strength)
	mat.set_shader_parameter("sequence_glow_color", seq_glow_col)
	return mat

func _build_indexed_loft_mesh(rings: Array, close_top: bool = true, close_bottom: bool = true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if rings.size() < 2:
		return mesh
	var first_ring := rings[0] as Array
	var segs := first_ring.size()
	if segs < 3:
		return mesh
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var ring_count := rings.size()
	for r in range(ring_count):
		var ring := rings[r] as Array
		var v_coord := float(r) / float(maxi(1, ring_count - 1))
		for s in range(segs):
			var pt := ring[s] as Vector3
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
			# Godot front-face CW winding: (v2 - v0).cross(v1 - v0) points outward.
			indices.append(i00)
			indices.append(i11)
			indices.append(i01)
			indices.append(i00)
			indices.append(i10)
			indices.append(i11)
	if close_bottom:
		var bot_center := Vector3.ZERO
		var bot_ring := rings[0] as Array
		for pt in bot_ring:
			bot_center += pt as Vector3
		bot_center /= float(segs)
		var bot_idx := verts.size()
		verts.append(bot_center)
		uvs.append(Vector2(0.5, 0.0))
		for s in range(segs):
			var sn := (s + 1) % segs
			indices.append(bot_idx)
			indices.append(sn)
			indices.append(s)
	if close_top:
		var top_center := Vector3.ZERO
		var top_ring := rings[ring_count - 1] as Array
		for pt in top_ring:
			top_center += pt as Vector3
		top_center /= float(segs)
		var top_idx := verts.size()
		verts.append(top_center)
		uvs.append(Vector2(0.5, 1.0))
		var top_row := (ring_count - 1) * segs
		for s in range(segs):
			var sn := (s + 1) % segs
			indices.append(top_idx)
			indices.append(top_row + s)
			indices.append(top_row + sn)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(norms.size()):
		norms[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var ia := indices[ti]
		var ib := indices[ti + 1]
		var ic := indices[ti + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn
		norms[ib] += fn
		norms[ic] += fn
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

func _superellipse_ring(y: float, rx: float, rz: float, power_p: float = 2.4, segs: int = 20, front_z_bias: float = 0.0, front_flat: float = 0.0) -> Array:
	var pts: Array = []
	var exp_p := 2.0 / maxf(1.0, power_p)
	for s in range(segs):
		var theta := float(s) / float(segs) * TAU
		var ca := cos(theta)
		var sa := sin(theta)
		var sx := signf(ca) * pow(absf(ca), exp_p) * rx
		var sz := signf(sa) * pow(absf(sa), exp_p) * rz
		# Forward is -Z (sa < 0). Apply planar front flattening for tension-bridged chest or costal shelf.
		if sa < 0.0:
			sz -= front_z_bias * absf(sa)
			if front_flat > 0.0:
				var center_mask := pow(clampf(absf(sa), 0.0, 1.0), 1.6)
				sz = lerpf(sz, -rz * (1.0 - front_flat * 0.25), front_flat * center_mask * 0.45)
		pts.append(Vector3(sx, y, sz))
	return pts

func _shift_ring(ring: Array, offset: Vector3) -> Array:
	var out: Array = []
	for pt in ring:
		out.append((pt as Vector3) + offset)
	return out

func _append_loft_to_arrays(verts: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, rings: Array, close_top: bool = true, close_bottom: bool = true) -> void:
	if rings.size() < 2:
		return
	var first_ring := rings[0] as Array
	var segs := first_ring.size()
	if segs < 3:
		return
	var base_v := verts.size()
	var ring_count := rings.size()
	for r in range(ring_count):
		var ring := rings[r] as Array
		var v_coord := float(r) / float(maxi(1, ring_count - 1))
		for s in range(segs):
			var pt := ring[s] as Vector3
			verts.append(pt)
			uvs.append(Vector2(float(s) / float(segs), v_coord))
	for r in range(ring_count - 1):
		var row0 := base_v + r * segs
		var row1 := base_v + (r + 1) * segs
		for s in range(segs):
			var sn := (s + 1) % segs
			var i00 := row0 + s
			var i10 := row0 + sn
			var i01 := row1 + s
			var i11 := row1 + sn
			indices.append(i00); indices.append(i11); indices.append(i01)
			indices.append(i00); indices.append(i10); indices.append(i11)
	if close_bottom:
		var bot_center := Vector3.ZERO
		var bot_ring := rings[0] as Array
		for pt in bot_ring:
			bot_center += pt as Vector3
		bot_center /= float(segs)
		var bot_idx := verts.size()
		verts.append(bot_center)
		uvs.append(Vector2(0.5, 0.0))
		for s in range(segs):
			var sn := (s + 1) % segs
			indices.append(bot_idx); indices.append(base_v + sn); indices.append(base_v + s)
	if close_top:
		var top_center := Vector3.ZERO
		var top_ring := rings[ring_count - 1] as Array
		for pt in top_ring:
			top_center += pt as Vector3
		top_center /= float(segs)
		var top_idx := verts.size()
		verts.append(top_center)
		uvs.append(Vector2(0.5, 1.0))
		var top_row := base_v + (ring_count - 1) * segs
		for s in range(segs):
			var sn := (s + 1) % segs
			indices.append(top_idx); indices.append(top_row + s); indices.append(top_row + sn)

func _finalize_array_mesh(verts: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, fallback_nrm: Vector3 = Vector3.UP) -> ArrayMesh:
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
		norms[i] = n.normalized() if n.length_squared() > 0.000001 else fallback_nrm
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _rotate_ring_x(ring: Array, angle_rad: float, pivot: Vector3) -> Array:
	var out: Array = []
	var ca := cos(angle_rad)
	var sa := sin(angle_rad)
	for pt in ring:
		var p := (pt as Vector3) - pivot
		var ry := p.y * ca - p.z * sa
		var rz := p.y * sa + p.z * ca
		out.append(Vector3(p.x, ry, rz) + pivot)
	return out

func _build_jaw_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.044, 0.042, 0.044, 2.2, 12, 0.0, 0.2), Vector3(0.0, 0.0, -0.012)),
		_shift_ring(_superellipse_ring(-0.012, 0.068, 0.068, 2.4, 12, 0.0, 0.15), Vector3(0.0, 0.0, -0.004)),
		_superellipse_ring(0.042, 0.078, 0.075, 2.4, 12, 0.0, 0.10)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_nose_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.028, 0.018, 0.016, 2.2, 10), Vector3(0.0, 0.0, -0.004)),
		_shift_ring(_superellipse_ring(-0.014, 0.014, 0.020, 2.2, 10), Vector3(0.0, 0.0, -0.012)),
		_shift_ring(_superellipse_ring(0.006, 0.010, 0.015, 2.0, 10), Vector3(0.0, 0.0, -0.006)),
		_shift_ring(_superellipse_ring(0.026, 0.009, 0.011, 2.0, 10), Vector3(0.0, 0.0, 0.0))
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_lips_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var upper_rings := [
		_shift_ring(_superellipse_ring(0.000, 0.026, 0.010, 2.2, 10), Vector3(0.0, 0.0, -0.004)),
		_shift_ring(_superellipse_ring(0.006, 0.022, 0.012, 2.2, 10), Vector3(0.0, 0.0, -0.006)),
		_shift_ring(_superellipse_ring(0.010, 0.014, 0.007, 2.0, 10), Vector3(0.0, 0.0, -0.002))
	]
	_append_loft_to_arrays(verts, uvs, indices, upper_rings, true, true)
	var lower_rings := [
		_shift_ring(_superellipse_ring(-0.011, 0.016, 0.008, 2.0, 10), Vector3(0.0, 0.0, -0.002)),
		_shift_ring(_superellipse_ring(-0.005, 0.023, 0.012, 2.2, 10), Vector3(0.0, 0.0, -0.006)),
		_shift_ring(_superellipse_ring(-0.001, 0.024, 0.010, 2.2, 10), Vector3(0.0, 0.0, -0.004))
	]
	_append_loft_to_arrays(verts, uvs, indices, lower_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _build_ear_mesh(side: float) -> ArrayMesh:
	var s := signf(side)
	var rings := [
		_shift_ring(_superellipse_ring(-0.026, 0.008, 0.014, 2.0, 10), Vector3(-s * 0.002, 0.0, 0.0)),
		_shift_ring(_superellipse_ring(-0.008, 0.011, 0.020, 2.2, 10), Vector3(s * 0.002, 0.0, 0.002)),
		_shift_ring(_superellipse_ring(0.014, 0.012, 0.022, 2.2, 10), Vector3(s * 0.004, 0.0, 0.004)),
		_shift_ring(_superellipse_ring(0.028, 0.008, 0.015, 2.0, 10), Vector3(0.0, 0.0, 0.002))
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_brow_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for side in [-1.0, 1.0]:
		var s := signf(side)
		var rings := [
			_shift_ring(_superellipse_ring(0.0, 0.008, 0.008, 2.0, 8), Vector3(s * 0.018, -0.002, -0.006)),
			_shift_ring(_superellipse_ring(0.003, 0.010, 0.009, 2.2, 8), Vector3(s * 0.044, 0.003, -0.002)),
			_shift_ring(_superellipse_ring(-0.001, 0.007, 0.007, 2.0, 8), Vector3(s * 0.072, -0.003, 0.008))
		]
		_append_loft_to_arrays(verts, uvs, indices, rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _build_eyelid_strip_mesh(is_upper: bool) -> ArrayMesh:
	var y_sign := 1.0 if is_upper else -1.0
	var rings := [
		_shift_ring(_superellipse_ring(y_sign * 0.002, 0.023, 0.010, 2.2, 10), Vector3(0.0, 0.0, -0.002)),
		_shift_ring(_superellipse_ring(y_sign * 0.008, 0.021, 0.012, 2.2, 10), Vector3(0.0, 0.0, 0.001)),
		_shift_ring(_superellipse_ring(y_sign * 0.012, 0.016, 0.009, 2.0, 10), Vector3(0.0, 0.0, 0.005))
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_upper_arm_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.140, 0.050, 0.050, 2.2, 14), Vector3(0.0, 0.0, 0.0)), # Elbow
		_shift_ring(_superellipse_ring(-0.070, 0.058, 0.060, 2.3, 14), Vector3(0.0, 0.0, 0.0)), # Lower bicep
		_shift_ring(_superellipse_ring(0.010, 0.066, 0.070, 2.4, 14), Vector3(0.0, 0.0, -0.003)), # Bicep/tricep belly
		_shift_ring(_superellipse_ring(0.085, 0.072, 0.074, 2.4, 14), Vector3(0.0, 0.0, 0.0)), # Mid deltoid
		_shift_ring(_superellipse_ring(0.140, 0.076, 0.076, 2.3, 14), Vector3(0.0, 0.0, 0.0)) # Deltoid cap
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_forearm_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.132, 0.062, 0.064, 2.3, 14), Vector3(0.0, 0.0, 0.0)), # Cuff edge
		_shift_ring(_superellipse_ring(-0.118, 0.066, 0.068, 2.4, 14), Vector3(0.0, 0.0, 0.0)), # Flared cuff return lip
		_shift_ring(_superellipse_ring(-0.095, 0.044, 0.040, 2.2, 14), Vector3(0.0, 0.0, 0.0)), # Wrist taper
		_shift_ring(_superellipse_ring(-0.015, 0.052, 0.050, 2.3, 14), Vector3(0.0, 0.0, -0.002)), # Mid forearm
		_shift_ring(_superellipse_ring(0.065, 0.062, 0.060, 2.4, 14), Vector3(0.0, 0.0, -0.003)), # Brachioradialis bulge
		_shift_ring(_superellipse_ring(0.130, 0.054, 0.054, 2.2, 14), Vector3(0.0, 0.0, 0.0)) # Elbow joint
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_thigh_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.205, 0.066, 0.070, 2.3, 14), Vector3(0.0, 0.0, -0.003)), # Patella knee
		_shift_ring(_superellipse_ring(-0.110, 0.076, 0.078, 2.4, 14), Vector3(0.0, 0.0, -0.002)), # Distal quad
		_shift_ring(_superellipse_ring(0.005, 0.088, 0.092, 2.4, 14, 0.005), Vector3(0.0, 0.0, 0.0)), # Quad/hamstring belly
		_shift_ring(_superellipse_ring(0.115, 0.094, 0.100, 2.5, 14, 0.004), Vector3(0.0, 0.0, 0.004)), # Upper thigh
		_shift_ring(_superellipse_ring(0.205, 0.098, 0.106, 2.4, 14), Vector3(0.0, 0.0, 0.006)) # Glute/hip socket
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_shin_mesh() -> ArrayMesh:
	var rings := [
		_shift_ring(_superellipse_ring(-0.185, 0.046, 0.050, 2.2, 14), Vector3(0.0, 0.0, 0.0)), # Ankle
		_shift_ring(_superellipse_ring(-0.130, 0.049, 0.054, 2.2, 14), Vector3(0.0, 0.0, 0.004)), # Achilles taper
		_shift_ring(_superellipse_ring(-0.045, 0.060, 0.066, 2.3, 14), Vector3(0.0, 0.0, 0.008)), # Lower calf
		_shift_ring(_superellipse_ring(0.055, 0.072, 0.082, 2.4, 14), Vector3(0.0, 0.0, 0.012)), # Calf gastrocnemius
		_shift_ring(_superellipse_ring(0.140, 0.072, 0.076, 2.3, 14), Vector3(0.0, 0.0, 0.004)), # Upper boot shaft
		_shift_ring(_superellipse_ring(0.185, 0.078, 0.082, 2.4, 14), Vector3(0.0, 0.0, 0.0)) # Boot return cuff lip
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_hand_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# 1. Sculpted Palm
	var palm_rings := [
		_superellipse_ring(0.042, 0.026, 0.020, 2.2, 10),
		_shift_ring(_superellipse_ring(0.015, 0.032, 0.026, 2.3, 10), Vector3(0.0, 0.0, -0.004)),
		_shift_ring(_superellipse_ring(-0.014, 0.034, 0.028, 2.4, 10), Vector3(0.0, 0.0, -0.006))
	]
	_append_loft_to_arrays(verts, uvs, indices, palm_rings, true, true)
	# 2. Angled Thumb
	var thumb_rings := [
		_shift_ring(_superellipse_ring(0.018, 0.012, 0.012, 2.0, 8), Vector3(0.026, 0.0, -0.016)),
		_shift_ring(_superellipse_ring(-0.004, 0.010, 0.010, 2.0, 8), Vector3(0.032, 0.0, -0.034)),
		_shift_ring(_superellipse_ring(-0.024, 0.007, 0.007, 1.8, 8), Vector3(0.034, 0.0, -0.044))
	]
	_append_loft_to_arrays(verts, uvs, indices, thumb_rings, true, true)
	# 3. Four Splayed Finger Silhouette Lofts
	var finger_x := [-0.024, -0.008, 0.008, 0.022]
	var finger_len := [0.042, 0.048, 0.045, 0.036]
	for fi in range(4):
		var fx := float(finger_x[fi])
		var fl := float(finger_len[fi])
		var f_rings := [
			_shift_ring(_superellipse_ring(-0.012, 0.0075, 0.008, 2.0, 6), Vector3(fx, 0.0, -0.006)),
			_shift_ring(_superellipse_ring(-0.012 - fl * 0.55, 0.0065, 0.007, 2.0, 6), Vector3(fx * 1.08, 0.0, -0.012)),
			_shift_ring(_superellipse_ring(-0.012 - fl, 0.0048, 0.0052, 1.8, 6), Vector3(fx * 1.12, 0.0, -0.018))
		]
		_append_loft_to_arrays(verts, uvs, indices, f_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, Vector3.DOWN)

func _build_boot_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# Main arched boot upper + ankle cuff
	var upper_rings := [
		_shift_ring(_superellipse_ring(-0.036, 0.054, 0.114, 2.5, 14), Vector3(0.0, 0.0, -0.012)), # Sole welt
		_shift_ring(_superellipse_ring(-0.016, 0.056, 0.110, 2.5, 14), Vector3(0.0, 0.0, -0.010)), # Vamp/toe box
		_shift_ring(_superellipse_ring(0.014, 0.050, 0.082, 2.3, 14), Vector3(0.0, 0.0, 0.014)), # Instep arch
		_shift_ring(_superellipse_ring(0.042, 0.048, 0.058, 2.2, 14), Vector3(0.0, 0.0, 0.038)), # Ankle throat
		_shift_ring(_superellipse_ring(0.056, 0.054, 0.064, 2.3, 14), Vector3(0.0, 0.0, 0.038)) # Ankle cuff lip
	]
	_append_loft_to_arrays(verts, uvs, indices, upper_rings, true, true)
	# Heel block
	var heel_rings := [
		_shift_ring(_superellipse_ring(-0.054, 0.044, 0.036, 2.6, 10), Vector3(0.0, 0.0, 0.056)),
		_shift_ring(_superellipse_ring(-0.034, 0.046, 0.040, 2.6, 10), Vector3(0.0, 0.0, 0.054))
	]
	_append_loft_to_arrays(verts, uvs, indices, heel_rings, true, true)
	# Forefoot sole pad
	var sole_rings := [
		_shift_ring(_superellipse_ring(-0.052, 0.052, 0.068, 2.5, 10), Vector3(0.0, 0.0, -0.058)),
		_shift_ring(_superellipse_ring(-0.034, 0.054, 0.072, 2.5, 10), Vector3(0.0, 0.0, -0.056))
	]
	_append_loft_to_arrays(verts, uvs, indices, sole_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, Vector3.UP)

func _build_belt_mesh(is_female: bool) -> ArrayMesh:
	var rx := 0.160 if is_female else 0.188
	var rz := 0.104 if is_female else 0.122
	var rings := [
		_superellipse_ring(-0.045, rx * 1.03, rz * 1.03, 2.4, 20, 0.008),
		_superellipse_ring(-0.015, rx * 1.00, rz * 1.00, 2.4, 20, 0.006),
		_superellipse_ring(0.015, rx * 0.99, rz * 0.99, 2.4, 20, 0.005),
		_superellipse_ring(0.045, rx * 1.02, rz * 1.02, 2.4, 20, 0.006)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_buckle_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var frame_rings := [
		_superellipse_ring(-0.034, 0.044, 0.012, 3.2, 12),
		_superellipse_ring(-0.022, 0.048, 0.016, 3.4, 12),
		_superellipse_ring(0.022, 0.048, 0.016, 3.4, 12),
		_superellipse_ring(0.034, 0.044, 0.012, 3.2, 12)
	]
	_append_loft_to_arrays(verts, uvs, indices, frame_rings, true, true)
	var bar_rings := [
		_shift_ring(_superellipse_ring(-0.018, 0.010, 0.008, 2.4, 8), Vector3(0.0, 0.0, -0.012)),
		_shift_ring(_superellipse_ring(0.018, 0.010, 0.008, 2.4, 8), Vector3(0.0, 0.0, -0.012))
	]
	_append_loft_to_arrays(verts, uvs, indices, bar_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _st_add_tapered_spar(st: SurfaceTool, points: Array[Vector3], radii: Array[float], sides: int = 8) -> void:
	var n := points.size()
	if n < 2:
		return
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in range(n):
		var p := points[i]
		var tang: Vector3
		if i == 0:
			tang = (points[1] - points[0]).normalized()
		elif i == n - 1:
			tang = (points[n - 1] - points[n - 2]).normalized()
		else:
			tang = (points[i + 1] - points[i - 1]).normalized()
		var up_hint := Vector3(0.0, 0.0, -1.0)
		if absf(tang.dot(up_hint)) > 0.92:
			up_hint = Vector3(0.0, 1.0, 0.0)
		var binorm := tang.cross(up_hint).normalized()
		if prev_side.length_squared() > 0.5 and binorm.dot(prev_side) < 0.0:
			binorm = -binorm
		prev_side = binorm
		var norm := binorm.cross(tang).normalized()
		var rad := radii[i]
		var ring: Array[Vector3] = []
		for k in range(sides):
			var ang := TAU * float(k) / float(sides)
			ring.append(p + (binorm * cos(ang) + norm * sin(ang)) * rad)
		rings.append(ring)

	for i in range(n - 1):
		var r0 := rings[i] as Array[Vector3]
		var r1 := rings[i + 1] as Array[Vector3]
		var v0 := float(i) / float(n - 1)
		var v1 := float(i + 1) / float(n - 1)
		for k in range(sides):
			var kn := (k + 1) % sides
			var u0 := float(k) / float(sides)
			var u1 := float(k + 1) / float(sides)
			var p00: Vector3 = r0[k]
			var p10: Vector3 = r0[kn]
			var p01: Vector3 = r1[k]
			var p11: Vector3 = r1[kn]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

	var start_c := points[0]
	var end_c := points[n - 1]
	var first_r := rings[0] as Array[Vector3]
	var last_r := rings[n - 1] as Array[Vector3]
	for k in range(sides):
		var kn := (k + 1) % sides
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(start_c)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(first_r[kn])
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(first_r[k])
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(end_c)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(last_r[k])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(last_r[kn])

func _st_add_scalloped_web(st: SurfaceTool, p_root: Vector3, p_tip_a: Vector3, p_tip_b: Vector3, side: float, scallop_depth: float, camber: float, subdiv: int = 4) -> void:
	var grid: Array = []
	var s := signf(side)
	for iu in range(subdiv + 1):
		var u := float(iu) / float(subdiv)
		var row: Array[Vector3] = []
		for iv in range(subdiv + 1):
			var v := float(iv) / float(subdiv)
			var edge_a := p_root.lerp(p_tip_a, u)
			var edge_b := p_root.lerp(p_tip_b, u)
			var pt := edge_a.lerp(edge_b, v)
			var scallop := sin(PI * v) * pow(u, 1.35) * scallop_depth
			var to_root := p_root - pt
			if to_root.length_squared() > 1e-8:
				pt += to_root.normalized() * scallop
			var bow := sin(PI * u) * sin(PI * v) * camber
			pt += Vector3(0.0, bow * 0.4, -bow)
			row.append(pt)
		grid.append(row)

	for iu in range(subdiv):
		for iv in range(subdiv):
			var p00: Vector3 = grid[iu][iv]
			var p10: Vector3 = grid[iu + 1][iv]
			var p01: Vector3 = grid[iu][iv + 1]
			var p11: Vector3 = grid[iu + 1][iv + 1]
			var uv00 := Vector2(float(iu) / float(subdiv), float(iv) / float(subdiv))
			var uv10 := Vector2(float(iu + 1) / float(subdiv), float(iv) / float(subdiv))
			var uv01 := Vector2(float(iu) / float(subdiv), float(iv + 1) / float(subdiv))
			var uv11 := Vector2(float(iu + 1) / float(subdiv), float(iv + 1) / float(subdiv))
			if iu == 0:
				# Single fan triangle at apex (p_root) avoids degenerate zero-area tris
				if s >= 0.0:
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv10); st.add_vertex(p10)
					st.set_uv(uv11); st.add_vertex(p11)
				else:
					st.set_uv(uv00); st.add_vertex(p00)
					st.set_uv(uv11); st.add_vertex(p11)
					st.set_uv(uv10); st.add_vertex(p10)
			elif s >= 0.0:
				st.set_uv(uv00); st.add_vertex(p00)
				st.set_uv(uv11); st.add_vertex(p11)
				st.set_uv(uv01); st.add_vertex(p01)
				st.set_uv(uv00); st.add_vertex(p00)
				st.set_uv(uv10); st.add_vertex(p10)
				st.set_uv(uv11); st.add_vertex(p11)
			else:
				st.set_uv(uv00); st.add_vertex(p00)
				st.set_uv(uv01); st.add_vertex(p01)
				st.set_uv(uv11); st.add_vertex(p11)
				st.set_uv(uv00); st.add_vertex(p00)
				st.set_uv(uv11); st.add_vertex(p11)
				st.set_uv(uv10); st.add_vertex(p10)

func _build_dragon_wing_mesh(w_span: float, side: float) -> ArrayMesh:
	var s := 1.0 if side >= 0.0 else -1.0
	var root_p := Vector3.ZERO
	var elbow := Vector3(s * 0.16 * w_span, -0.06, 0.14)
	var carpus := Vector3(s * 0.34 * w_span, 0.26, 0.19)
	var alula := Vector3(s * 0.36 * w_span, 0.36, 0.12)

	var d1_mid := Vector3(s * 0.64 * w_span, 0.40, 0.22)
	var d1_tip := Vector3(s * 0.90 * w_span, 0.44, 0.24)
	var d2_mid := Vector3(s * 0.56 * w_span, 0.10, 0.21)
	var d2_tip := Vector3(s * 0.72 * w_span, -0.06, 0.22)
	var d3_mid := Vector3(s * 0.38 * w_span, -0.04, 0.18)
	var d3_tip := Vector3(s * 0.42 * w_span, -0.34, 0.17)
	var flank_anchor := Vector3(s * 0.04 * w_span, -0.34, 0.06)

	var st_bone := SurfaceTool.new()
	st_bone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_add_tapered_spar(st_bone, [root_p, elbow, carpus], [0.028, 0.022, 0.019], 8)
	_st_add_tapered_spar(st_bone, [carpus, alula], [0.014, 0.004], 6)
	_st_add_tapered_spar(st_bone, [carpus, d1_mid, d1_tip], [0.018, 0.011, 0.004], 8)
	_st_add_tapered_spar(st_bone, [carpus, d2_mid, d2_tip], [0.015, 0.009, 0.004], 8)
	_st_add_tapered_spar(st_bone, [carpus, d3_mid, d3_tip], [0.013, 0.008, 0.004], 8)
	st_bone.index()
	st_bone.generate_normals()
	var mesh: ArrayMesh = st_bone.commit()

	var st_mem := SurfaceTool.new()
	st_mem.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_add_scalloped_web(st_mem, carpus, d1_tip, d2_tip, s, 0.12 * w_span, 0.025, 4)
	_st_add_scalloped_web(st_mem, carpus, d2_tip, d3_tip, s, 0.11 * w_span, 0.024, 4)
	_st_add_scalloped_web(st_mem, elbow, d3_tip, flank_anchor, s, 0.10 * w_span, 0.020, 4)
	st_mem.index()
	st_mem.generate_normals()
	st_mem.commit(mesh)
	return mesh

func _build_dwarf_beard_mesh() -> ArrayMesh:
	var rings := [
		_superellipse_ring(-0.095, 0.028, 0.024, 2.2, 10),
		_superellipse_ring(-0.035, 0.058, 0.046, 2.4, 10),
		_superellipse_ring(0.035, 0.078, 0.058, 2.4, 10),
		_superellipse_ring(0.085, 0.082, 0.054, 2.2, 10)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_mantle_pauldron_mesh(w_size: float = 0.18, h_size: float = 0.09, d_size: float = 0.24) -> ArrayMesh:
	var rings := [
		_superellipse_ring(-h_size * 0.48, w_size * 0.54, d_size * 0.52, 2.6, 12),
		_superellipse_ring(0.0, w_size * 0.50, d_size * 0.48, 2.4, 12),
		_superellipse_ring(h_size * 0.48, w_size * 0.34, d_size * 0.36, 2.0, 12)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_mantle_drape_mesh() -> ArrayMesh:
	var rings := [
		_superellipse_ring(-0.39, 0.13, 0.016, 2.2, 8),
		_superellipse_ring(-0.10, 0.11, 0.018, 2.2, 8),
		_superellipse_ring(0.22, 0.09, 0.018, 2.2, 8),
		_superellipse_ring(0.39, 0.06, 0.015, 2.0, 8)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_sigil_crest_mesh() -> ArrayMesh:
	var rings := [
		_superellipse_ring(-0.085, 0.032, 0.012, 1.4, 8),
		_superellipse_ring(0.0, 0.085, 0.018, 1.4, 8),
		_superellipse_ring(0.085, 0.032, 0.012, 1.4, 8)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_torso_mesh(is_female: bool) -> ArrayMesh:
	# 7.5-head stylized-realistic torso spanning Y=1.05..1.47 (local y=-0.21..+0.21 around Y=1.26).
	var rings: Array = []
	if is_female:
		rings.append(_superellipse_ring(-0.21, 0.194, 0.126, 2.3, 20, 0.004)) # Pelvic hip flare (1.10x)
		rings.append(_superellipse_ring(-0.14, 0.168, 0.106, 2.2, 20, 0.005)) # Lower waist cloth fold loop
		rings.append(_superellipse_ring(-0.10, 0.150, 0.096, 2.2, 20, 0.006)) # Defined waist cinch (0.86x)
		rings.append(_superellipse_ring(-0.04, 0.178, 0.114, 2.3, 20, 0.010)) # Under-bust ribcage fold loop
		rings.append(_superellipse_ring(0.035, 0.208, 0.144, 2.5, 20, 0.024, 0.28)) # Integrated bust/ribcage curvature + sternal bridge
		rings.append(_superellipse_ring(0.105, 0.212, 0.128, 2.4, 20, 0.012, 0.20)) # Upper thorax
		rings.append(_superellipse_ring(0.165, 0.210, 0.108, 2.5, 20, 0.004)) # Clavicle shelf (narrower ±0.34 shoulder)
		rings.append(_superellipse_ring(0.21,  0.145, 0.094, 2.2, 20, 0.000)) # Neck collar base
	else:
		rings.append(_superellipse_ring(-0.21, 0.178, 0.114, 2.4, 20, 0.004)) # Tailored waist bottom
		rings.append(_superellipse_ring(-0.10, 0.204, 0.125, 2.8, 20, 0.008, 0.35)) # Lower rib taper
		rings.append(_superellipse_ring(0.02,  0.245, 0.140, 3.6, 20, 0.014, 0.72)) # Crisp horizontal costal shelf (W:Z ≈ 1.75:1)
		rings.append(_superellipse_ring(0.11,  0.260, 0.146, 3.6, 20, 0.016, 0.78)) # Planar superellipse pectoral plateau
		rings.append(_superellipse_ring(0.17,  0.238, 0.120, 3.0, 20, 0.006, 0.45)) # Flush clavicle origin
		rings.append(_superellipse_ring(0.21,  0.160, 0.102, 2.3, 20, 0.000)) # Collar base
	return _build_indexed_loft_mesh(rings, true, true)

func _build_chest_relief_mesh(is_female: bool) -> ArrayMesh:
	# Continuous tension-bridged chest tailoring overlay:
	# - Male: tension-bridged planar superellipse pectoral coat/chest plate
	# - Female: integrated bodice front with continuous sternal tension bridge and under-bust/waist cloth fold loops
	var rings: Array = []
	if not is_female:
		rings.append(_superellipse_ring(-0.08, 0.196, 0.124, 3.4, 20, 0.012, 0.85))
		rings.append(_superellipse_ring(-0.04, 0.234, 0.142, 3.8, 20, 0.020, 0.90))
		rings.append(_superellipse_ring(0.04,  0.244, 0.146, 3.8, 20, 0.022, 0.90))
		rings.append(_superellipse_ring(0.10,  0.220, 0.126, 3.2, 20, 0.010, 0.75))
		return _build_indexed_loft_mesh(rings, true, true)

	# Female continuous bodice loft with sternal bridge & under-bust/waist fold edge loops
	var segs := 22
	var stations: Array = [
		[-0.14, 0.158, 0.102, 0.005, 0.0], # Waist cloth fold loop
		[-0.08, 0.174, 0.114, 0.008, 0.003], # Under-bust seam
		[-0.03, 0.196, 0.132, 0.018, 0.012], # Lower bust curve
		[0.03,  0.208, 0.148, 0.028, 0.018], # Bust apex + continuous sternal bridge
		[0.08,  0.204, 0.136, 0.018, 0.008], # Upper bust slope
		[0.13,  0.188, 0.114, 0.006, 0.0] # Clavicle bodice top
	]
	for st in stations:
		var row := st as Array
		var y := float(row[0])
		var rx := float(row[1])
		var rz := float(row[2])
		var f_bias := float(row[3])
		var valley := float(row[4])
		var pts: Array = []
		for s in range(segs):
			var theta := float(s) / float(segs) * TAU
			var ca := cos(theta)
			var sa := sin(theta)
			var px := signf(ca) * pow(absf(ca), 0.85) * rx
			var pz := signf(sa) * pow(absf(sa), 0.85) * rz
			if sa < 0.0:
				var front_w := absf(sa)
				var sternal_bridge := exp(-pow(px / 0.042, 2.0)) * valley
				var bust_lobe := exp(-pow((absf(px) - 0.074) / 0.052, 2.0)) * f_bias
				pz -= (bust_lobe - sternal_bridge * 0.45) * front_w
			pts.append(Vector3(px, y, pz))
		rings.append(pts)
	return _build_indexed_loft_mesh(rings, true, true)

func _build_coat_skirt_mesh(is_female: bool) -> ArrayMesh:
	# Gravity-draped tailored coat skirt with front slit and modeled hem thickness.
	var flare := 1.10 if is_female else 1.00
	var waist_rx := 0.165 if is_female else 0.186
	var waist_rz := 0.110 if is_female else 0.122
	var rings: Array = []
	var y_levels := [-0.26, -0.14, 0.02, 0.16, 0.25]
	var rx_scales := [1.46 * flare, 1.38 * flare, 1.24 * flare, 1.06, 1.00]
	var rz_scales := [1.42 * flare, 1.34 * flare, 1.22 * flare, 1.05, 1.00]
	var segs := 18
	for r in range(y_levels.size()):
		var pts: Array = []
		var rx := waist_rx * float(rx_scales[r])
		var rz := waist_rz * float(rz_scales[r])
		var y := float(y_levels[r])
		# Open front trenchcoat arc: starts at -Z+28 deg and wraps around back to -Z-28 deg.
		for s in range(segs):
			var t := float(s) / float(segs - 1)
			var angle := lerpf(-PI * 0.5 + 0.42, PI * 1.5 - 0.42, t)
			var px := cos(angle) * rx
			var pz := sin(angle) * rz + 0.02
			pts.append(Vector3(px, y, pz))
		rings.append(pts)
	# Build open-arc double-sided shell with modeled 10mm wall thickness for clean hem silhouette.
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var wall_t := 0.012
	var rc := rings.size()
	for shell in [0, 1]:
		var base_v := verts.size()
		var offset_r := 0.0 if shell == 0 else -wall_t
		for r in range(rc):
			var ring := rings[r] as Array
			for s in range(segs):
				var p := ring[s] as Vector3
				var radial := Vector3(p.x, 0.0, p.z - 0.02)
				var nrm := radial.normalized() if radial.length_squared() > 0.0001 else Vector3.BACK
				verts.append(p + nrm * offset_r)
				uvs.append(Vector2(float(s) / float(segs - 1), float(r) / float(rc - 1)))
		for r in range(rc - 1):
			var row0 := base_v + r * segs
			var row1 := base_v + (r + 1) * segs
			for s in range(segs - 1):
				var i00 := row0 + s
				var i10 := i00 + 1
				var i01 := row1 + s
				var i11 := i01 + 1
				if shell == 0:
					indices.append(i00); indices.append(i11); indices.append(i01)
					indices.append(i00); indices.append(i10); indices.append(i11)
				else:
					indices.append(i00); indices.append(i01); indices.append(i11)
					indices.append(i00); indices.append(i11); indices.append(i10)
	# Cap bottom hem lip between outer shell (0) and inner shell (rc*segs).
	var inner_off := rc * segs
	for s in range(segs - 1):
		var o0 := s
		var o1 := s + 1
		var n0 := inner_off + s
		var n1 := inner_off + s + 1
		indices.append(o0); indices.append(n1); indices.append(o1)
		indices.append(o0); indices.append(n0); indices.append(n1)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(norms.size()):
		norms[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var ia := indices[ti]
		var ib := indices[ti + 1]
		var ic := indices[ti + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn
		norms[ib] += fn
		norms[ic] += fn
	for i in range(norms.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 0.000001 else Vector3.BACK
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_collar_mesh(is_female: bool) -> ArrayMesh:
	var rx := 0.105 if is_female else 0.118
	var rz := 0.095 if is_female else 0.106
	var rings: Array = [
		_superellipse_ring(-0.03, rx * 1.10, rz * 1.10, 2.2, 16),
		_superellipse_ring(0.015, rx * 1.05, rz * 1.05, 2.2, 16),
		_superellipse_ring(0.055, rx * 1.14, rz * 1.14, 2.2, 16)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_lapels_mesh(is_female: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var w_top := 0.105 if is_female else 0.122
	var w_bot := 0.042 if is_female else 0.052
	var z_top := -0.108 if is_female else -0.122
	var z_mid := -0.146 if is_female else -0.148
	var z_bot := -0.112 if is_female else -0.125
	var thick := 0.010
	for side in [-1.0, 1.0]:
		var bv := verts.size()
		# Angled lapel ribbon from shoulder collar down to waist cinch with 10mm return thickness.
		var outer_pts := [
			Vector3(side * w_top, 0.19, z_top),
			Vector3(side * (w_top * 0.92), 0.04, z_mid),
			Vector3(side * w_bot, -0.16, z_bot)
		]
		var inner_pts := [
			Vector3(side * (w_top - 0.045), 0.19, z_top - 0.012),
			Vector3(side * (w_top * 0.44), 0.04, z_mid - 0.010),
			Vector3(side * (w_bot - 0.025), -0.16, z_bot - 0.008)
		]
		for layer in [0, 1]:
			var z_off := 0.0 if layer == 0 else thick
			for i in range(3):
				verts.append((outer_pts[i] as Vector3) + Vector3(0.0, 0.0, z_off))
				uvs.append(Vector2(0.0, float(i) * 0.5))
				verts.append((inner_pts[i] as Vector3) + Vector3(0.0, 0.0, z_off))
				uvs.append(Vector2(1.0, float(i) * 0.5))
		for i in range(2):
			var f0 := bv + i * 2
			var b0 := bv + 6 + i * 2
			if side > 0.0:
				indices.append(f0); indices.append(f0 + 3); indices.append(f0 + 2)
				indices.append(f0); indices.append(f0 + 1); indices.append(f0 + 3)
				indices.append(b0); indices.append(b0 + 2); indices.append(b0 + 3)
				indices.append(b0); indices.append(b0 + 3); indices.append(b0 + 1)
			else:
				indices.append(f0); indices.append(f0 + 2); indices.append(f0 + 3)
				indices.append(f0); indices.append(f0 + 3); indices.append(f0 + 1)
				indices.append(b0); indices.append(b0 + 3); indices.append(b0 + 2)
				indices.append(b0); indices.append(b0 + 1); indices.append(b0 + 3)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(norms.size()):
		norms[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var ia := indices[ti]
		var ib := indices[ti + 1]
		var ic := indices[ti + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn
		norms[ib] += fn
		norms[ic] += fn
	for i in range(norms.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 0.000001 else -Vector3.FORWARD
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _resolve_attire_archetype() -> String:
	var raw_attire := _current_attire
	if raw_attire.is_empty():
		raw_attire = String(appearance_state.get("attire", ""))
	if raw_attire.is_empty() and progression != null:
		raw_attire = progression.starter_attire
	var raw_cult := _current_culture
	if raw_cult.is_empty():
		raw_cult = String(appearance_state.get("culture", ""))
	if raw_cult.is_empty() and progression != null:
		raw_cult = progression.culture
	var pal_key := String(appearance_state.get("palette_key", ""))
	var probe := (raw_attire + " " + raw_cult + " " + pal_key).to_lower()
	if probe.contains("agbada") or probe.contains("babban") or probe.contains("yoruba") or probe.contains("hausa"):
		return "agbada"
	if probe.contains("isiagu") or probe.contains("igbo") or probe.contains("nguni") or probe.contains("zulu") or probe.contains("kanzu") or probe.contains("swahili") or probe.contains("fulani"):
		return "isiagu"
	if probe.contains("haori") or probe.contains("kimono") or probe.contains("silk") or probe.contains("asian") or probe.contains("japanese"):
		return "haori"
	return "victorian"

func _build_mandarin_collar_mesh(is_female: bool) -> ArrayMesh:
	var rx := 0.092 if is_female else 0.104
	var rz := 0.084 if is_female else 0.095
	var rings: Array = [
		_superellipse_ring(-0.025, rx * 1.06, rz * 1.06, 2.2, 16),
		_superellipse_ring(0.010, rx * 1.01, rz * 1.01, 2.2, 16),
		_superellipse_ring(0.036, rx * 0.98, rz * 0.98, 2.2, 16)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_agbada_placket_mesh(is_female: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var rx := 0.25 if is_female else 0.29
	var rz := 0.15 if is_female else 0.17
	var v_rings := [
		_shift_ring(_superellipse_ring(-0.08, rx * 0.34, rz * 0.26, 2.4, 10), Vector3(0.0, 0.0, -0.105)),
		_shift_ring(_superellipse_ring(0.06, rx * 0.46, rz * 0.32, 2.4, 10), Vector3(0.0, 0.0, -0.122)),
		_shift_ring(_superellipse_ring(0.18, rx * 0.62, rz * 0.38, 2.4, 10), Vector3(0.0, 0.0, -0.096))
	]
	_append_loft_to_arrays(verts, uvs, indices, v_rings, true, true)
	for side in [-1.0, 1.0]:
		var drape_rings := [
			_shift_ring(_superellipse_ring(-0.18, 0.12, 0.17, 2.4, 10), Vector3(side * (0.29 if is_female else 0.34), 0.0, 0.01)),
			_shift_ring(_superellipse_ring(0.02, 0.14, 0.20, 2.4, 10), Vector3(side * (0.28 if is_female else 0.33), 0.0, 0.01)),
			_shift_ring(_superellipse_ring(0.18, 0.11, 0.16, 2.2, 10), Vector3(side * (0.22 if is_female else 0.26), 0.0, 0.0))
		]
		_append_loft_to_arrays(verts, uvs, indices, drape_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _build_isiagu_placket_mesh(is_female: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var z_f := -0.152 if is_female else -0.158
	var placket_rings := [
		_shift_ring(_superellipse_ring(-0.16, 0.036, 0.010, 2.8, 10), Vector3(0.0, 0.0, z_f + 0.022)),
		_shift_ring(_superellipse_ring(0.02, 0.042, 0.012, 2.8, 10), Vector3(0.0, 0.0, z_f)),
		_shift_ring(_superellipse_ring(0.18, 0.044, 0.012, 2.8, 10), Vector3(0.0, 0.0, z_f + 0.024))
	]
	_append_loft_to_arrays(verts, uvs, indices, placket_rings, true, true)
	for my in [-0.08, 0.02, 0.12]:
		var med_rings := [
			_shift_ring(_superellipse_ring(my - 0.022, 0.028, 0.012, 1.8, 8), Vector3(0.0, 0.0, z_f - 0.006)),
			_shift_ring(_superellipse_ring(my + 0.022, 0.028, 0.012, 1.8, 8), Vector3(0.0, 0.0, z_f - 0.006))
		]
		_append_loft_to_arrays(verts, uvs, indices, med_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _build_haori_lapels_mesh(is_female: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var z_f := -0.148 if is_female else -0.154
	for side in [-1.0, 1.0]:
		var band_rings := [
			_shift_ring(_superellipse_ring(-0.16, 0.028, 0.011, 2.6, 8), Vector3(side * 0.022, 0.0, z_f + 0.024)),
			_shift_ring(_superellipse_ring(0.02, 0.032, 0.012, 2.6, 8), Vector3(side * 0.056, 0.0, z_f)),
			_shift_ring(_superellipse_ring(0.19, 0.034, 0.012, 2.6, 8), Vector3(side * 0.082, 0.0, z_f + 0.028))
		]
		_append_loft_to_arrays(verts, uvs, indices, band_rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _build_agbada_cape_skirt_mesh(is_female: bool) -> ArrayMesh:
	var base_rx := 0.225 if is_female else 0.248
	var base_rz := 0.145 if is_female else 0.160
	var rings := [
		_superellipse_ring(-0.30, base_rx * 1.48, base_rz * 1.42, 2.3, 20, 0.006),
		_superellipse_ring(-0.12, base_rx * 1.34, base_rz * 1.30, 2.3, 20, 0.006),
		_superellipse_ring(0.08, base_rx * 1.18, base_rz * 1.16, 2.3, 20, 0.004),
		_superellipse_ring(0.25, base_rx * 1.00, base_rz * 1.00, 2.2, 20, 0.002)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_haori_skirt_mesh(is_female: bool) -> ArrayMesh:
	var base_rx := 0.185 if is_female else 0.206
	var base_rz := 0.122 if is_female else 0.136
	var rings := [
		_superellipse_ring(-0.24, base_rx * 1.32, base_rz * 1.28, 3.0, 20, 0.004),
		_superellipse_ring(-0.04, base_rx * 1.24, base_rz * 1.20, 3.0, 20, 0.004),
		_superellipse_ring(0.14, base_rx * 1.12, base_rz * 1.10, 2.8, 20, 0.003),
		_superellipse_ring(0.25, base_rx * 1.02, base_rz * 1.02, 2.6, 20, 0.002)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_obi_belt_mesh(is_female: bool) -> ArrayMesh:
	var rx := 0.168 if is_female else 0.194
	var rz := 0.112 if is_female else 0.128
	var rings := [
		_superellipse_ring(-0.082, rx * 1.04, rz * 1.04, 2.5, 20, 0.008),
		_superellipse_ring(0.0, rx * 1.02, rz * 1.02, 2.5, 20, 0.008),
		_superellipse_ring(0.082, rx * 1.04, rz * 1.04, 2.5, 20, 0.008)
	]
	return _build_indexed_loft_mesh(rings, true, true)

func _build_player_visuals_and_camera() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.9
	col.shape = cap
	col.position.y = 0.95
	add_child(col)

	avatar_root = Node3D.new()
	avatar_root.name = "ArkAnimeAvatar"
	add_child(avatar_root)

	evolution_visual_root = Node3D.new()
	evolution_visual_root.name = "PathwayEvolutionRoot"
	avatar_root.add_child(evolution_visual_root)

	_skin_sss_material = _make_skin_sss_mat(_base_skin_color)
	var hair_mat := _make_hair_mat(_base_hair_color)
	var coat_mat := _make_anime_mat(_base_coat_color, 0.68, 0.5)
	var accent_mat := _make_anime_mat(_base_accent_color, 0.42, 0.5, 0.45)
	var trouser_mat := _make_anime_mat(Color(0.10, 0.11, 0.14), 0.78, 0.25)
	var boot_mat := _make_anime_mat(Color(0.14, 0.11, 0.09), 0.52, 0.35, 0.10)

	# 7.5-Head Stylized-Realistic Torso, Tailored Coat, Collar, Lapels & Contoured Belt Cinch
	neck_mesh = MeshInstance3D.new()
	var neck_cyl := CylinderMesh.new()
	neck_cyl.top_radius = 0.056
	neck_cyl.bottom_radius = 0.068
	neck_cyl.height = 0.16
	neck_mesh.mesh = neck_cyl
	neck_mesh.position = Vector3(0.0, 1.50, 0.008)
	neck_mesh.material_override = _skin_sss_material
	avatar_root.add_child(neck_mesh)

	torso_mesh = MeshInstance3D.new()
	torso_mesh.position = Vector3(0.0, 1.26, 0.0)
	torso_mesh.material_override = coat_mat
	avatar_root.add_child(torso_mesh)

	chest_relief_mesh = MeshInstance3D.new()
	chest_relief_mesh.position = Vector3(0.0, 1.28, 0.0)
	chest_relief_mesh.material_override = coat_mat
	avatar_root.add_child(chest_relief_mesh)

	collar_mesh = MeshInstance3D.new()
	collar_mesh.position = Vector3(0.0, 1.47, 0.01)
	collar_mesh.material_override = coat_mat
	avatar_root.add_child(collar_mesh)

	lapels_mesh = MeshInstance3D.new()
	lapels_mesh.position = Vector3(0.0, 1.26, 0.0)
	lapels_mesh.material_override = coat_mat
	avatar_root.add_child(lapels_mesh)

	sash_mesh = MeshInstance3D.new()
	sash_mesh.mesh = _build_belt_mesh(body_type == "female")
	sash_mesh.position = Vector3(0.0, 1.07, 0.0)
	sash_mesh.material_override = accent_mat
	avatar_root.add_child(sash_mesh)

	belt_buckle_mesh = MeshInstance3D.new()
	belt_buckle_mesh.mesh = _build_buckle_mesh()
	belt_buckle_mesh.position = Vector3(0.0, 1.07, -0.128)
	belt_buckle_mesh.material_override = accent_mat
	avatar_root.add_child(belt_buckle_mesh)

	coat_mesh = MeshInstance3D.new()
	coat_mesh.position = Vector3(0.0, 0.84, 0.0)
	coat_mesh.material_override = coat_mat
	avatar_root.add_child(coat_mesh)

	# 7.5-Head Sculpted Face (Cranium + Jaw + Brow Ridge + Nasal Bridge + Lips + Cheekbones + Ear Helix + 2-Layer Eyes)
	head_joint = Node3D.new()
	head_joint.position = Vector3(0.0, 1.67, 0.0)
	avatar_root.add_child(head_joint)

	head_mesh = MeshInstance3D.new()
	var hsphere := SphereMesh.new()
	hsphere.radius = 0.124
	hsphere.height = 0.255
	hsphere.radial_segments = 24
	hsphere.rings = 14
	head_mesh.mesh = hsphere
	head_mesh.position = Vector3.ZERO
	head_mesh.material_override = _skin_sss_material
	head_joint.add_child(head_mesh)

	jaw_mesh = MeshInstance3D.new()
	jaw_mesh.mesh = _build_jaw_mesh()
	jaw_mesh.position = Vector3(0.0, -0.084, -0.026)
	jaw_mesh.material_override = _skin_sss_material
	head_joint.add_child(jaw_mesh)

	nose_mesh = MeshInstance3D.new()
	nose_mesh.mesh = _build_nose_mesh()
	nose_mesh.position = Vector3(0.0, -0.016, -0.120)
	nose_mesh.material_override = _skin_sss_material
	head_joint.add_child(nose_mesh)

	lips_mesh = MeshInstance3D.new()
	lips_mesh.mesh = _build_lips_mesh()
	lips_mesh.position = Vector3(0.0, -0.064, -0.114)
	lips_mesh.material_override = _skin_sss_material
	head_joint.add_child(lips_mesh)

	cheek_meshes.clear()
	for cx in [-1.0, 1.0]:
		var cheek := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.036
		cs.height = 0.044
		cheek.mesh = cs
		cheek.position = Vector3(cx * 0.064, -0.026, -0.094)
		cheek.scale = Vector3(1.10, 0.72, 0.85)
		cheek.material_override = _skin_sss_material
		head_joint.add_child(cheek)
		cheek_meshes.append(cheek)

	ear_meshes.clear()
	for ex_side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = _build_ear_mesh(ex_side)
		ear.position = Vector3(ex_side * 0.122, -0.004, 0.002)
		ear.rotation_degrees = Vector3(-8.0, ex_side * 16.0, 0.0)
		ear.material_override = _skin_sss_material
		head_joint.add_child(ear)
		ear_meshes.append(ear)

	brow_mesh = MeshInstance3D.new()
	brow_mesh.mesh = _build_brow_mesh()
	brow_mesh.position = Vector3(0.0, 0.032, -0.112)
	brow_mesh.material_override = hair_mat
	head_joint.add_child(brow_mesh)

	eye_meshes.clear()
	eye_sclera_meshes.clear()
	eye_cornea_meshes.clear()
	eyelid_meshes.clear()
	orbital_recess_meshes.clear()
	var sclera_mat := _make_anime_mat(Color(0.92, 0.90, 0.86), 0.28, 0.20)
	var recess_mat := _make_anime_mat(_base_skin_color.darkened(0.32), 0.72, 0.10)
	var cornea_mat := StandardMaterial3D.new()
	cornea_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.14)
	cornea_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cornea_mat.roughness = 0.04
	cornea_mat.metallic = 0.0
	cornea_mat.clearcoat_enabled = true
	cornea_mat.clearcoat = 1.0
	cornea_mat.clearcoat_roughness = 0.04
	var upper_lid_mesh := _build_eyelid_strip_mesh(true)
	var lower_lid_mesh := _build_eyelid_strip_mesh(false)
	for ex in [-0.046, 0.046]:
		var recess := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.018
		rm.outer_radius = 0.029
		recess.mesh = rm
		recess.position = Vector3(ex, 0.009, -0.108)
		recess.rotation_degrees.x = 90.0
		recess.scale = Vector3(1.15, 1.0, 0.82)
		recess.material_override = recess_mat
		head_joint.add_child(recess)
		orbital_recess_meshes.append(recess)

		var sclera := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.024
		sm.height = 0.032
		sclera.mesh = sm
		sclera.scale = Vector3(1.15, 0.78, 0.55)
		sclera.position = Vector3(ex, 0.008, -0.112)
		sclera.material_override = sclera_mat
		head_joint.add_child(sclera)
		eye_sclera_meshes.append(sclera)

		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.019
		es.height = 0.038
		eye.mesh = es
		eye.position = Vector3(ex, 0.008, -0.118)
		var emat := StandardMaterial3D.new()
		emat.albedo_color = _base_eye_color
		emat.emission_enabled = true
		emat.emission = _base_eye_color
		emat.emission_energy_multiplier = 0.75
		eye.material_override = emat
		head_joint.add_child(eye)
		eye_meshes.append(eye)

		var cornea := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.021
		cm.height = 0.040
		cornea.mesh = cm
		cornea.scale = Vector3(1.05, 0.85, 0.72)
		cornea.position = Vector3(ex, 0.008, -0.121)
		cornea.material_override = cornea_mat
		head_joint.add_child(cornea)
		eye_cornea_meshes.append(cornea)

		var ulid := MeshInstance3D.new()
		ulid.mesh = upper_lid_mesh
		ulid.position = Vector3(ex, 0.014, -0.116)
		ulid.material_override = _skin_sss_material
		head_joint.add_child(ulid)
		eyelid_meshes.append(ulid)

		var llid := MeshInstance3D.new()
		llid.mesh = lower_lid_mesh
		llid.position = Vector3(ex, 0.002, -0.115)
		llid.material_override = _skin_sss_material
		head_joint.add_child(llid)
		eyelid_meshes.append(llid)

	# Layered Hair + Dynamic Headgear & Facial Features
	hair_mesh = MeshInstance3D.new()
	var hair_sphere := SphereMesh.new()
	hair_sphere.radius = 0.138
	hair_sphere.height = 0.22
	hair_mesh.mesh = hair_sphere
	hair_mesh.position = Vector3(0.0, 0.052, 0.020)
	hair_mesh.material_override = hair_mat
	head_joint.add_child(hair_mesh)

	hair_layers_root = Node3D.new()
	hair_layers_root.name = "HairLayers"
	head_joint.add_child(hair_layers_root)
	_rebuild_hair_layers(_current_hair_style, hair_mat)

	headgear_root = Node3D.new()
	headgear_root.position = Vector3(0.0, 0.115, 0.0)
	head_joint.add_child(headgear_root)

	facial_feature_root = Node3D.new()
	head_joint.add_child(facial_feature_root)

	race_traits_root = Node3D.new()
	avatar_root.add_child(race_traits_root)
	dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()

	# Articulated 7.5-head Shoulders -> Anatomical Upper Arms -> Forearms/Cuffs -> 3-Group Sculpted Hands
	var upper_arm_res := _build_upper_arm_mesh()
	var forearm_res := _build_forearm_mesh()
	var hand_res := _build_hand_mesh()

	left_shoulder = Node3D.new()
	left_shoulder.position = Vector3(-0.40, 1.44, 0.0)
	avatar_root.add_child(left_shoulder)
	left_arm = MeshInstance3D.new()
	left_arm.mesh = upper_arm_res
	left_arm.position = Vector3(0.0, -0.14, 0.0)
	left_arm.material_override = coat_mat
	left_shoulder.add_child(left_arm)
	left_forearm = MeshInstance3D.new()
	left_forearm.mesh = forearm_res
	left_forearm.position = Vector3(0.0, -0.39, -0.025)
	left_forearm.rotation_degrees.x = 8.0
	left_forearm.material_override = coat_mat
	left_shoulder.add_child(left_forearm)
	left_hand = MeshInstance3D.new()
	left_hand.mesh = hand_res
	left_hand.position = Vector3(0.0, -0.55, -0.048)
	left_hand.material_override = _skin_sss_material
	left_shoulder.add_child(left_hand)

	right_shoulder = Node3D.new()
	right_shoulder.position = Vector3(0.40, 1.44, 0.0)
	avatar_root.add_child(right_shoulder)
	right_arm = MeshInstance3D.new()
	right_arm.mesh = upper_arm_res
	right_arm.position = Vector3(0.0, -0.14, 0.0)
	right_arm.material_override = coat_mat
	right_shoulder.add_child(right_arm)
	right_forearm = MeshInstance3D.new()
	right_forearm.mesh = forearm_res
	right_forearm.position = Vector3(0.0, -0.39, -0.025)
	right_forearm.rotation_degrees.x = 8.0
	right_forearm.material_override = coat_mat
	right_shoulder.add_child(right_forearm)
	right_hand = MeshInstance3D.new()
	right_hand.mesh = hand_res
	right_hand.position = Vector3(0.0, -0.55, -0.048)
	right_hand.material_override = _skin_sss_material
	right_shoulder.add_child(right_hand)

	# Articulated 7.5-head Hips -> Anatomical Thighs -> Shins/Calves -> Arched/Heeled Boots (Y=0.00)
	var thigh_res := _build_thigh_mesh()
	var shin_res := _build_shin_mesh()
	var boot_res := _build_boot_mesh()

	left_hip = Node3D.new()
	left_hip.position = Vector3(-0.145, 0.89, 0.0)
	avatar_root.add_child(left_hip)
	left_leg = MeshInstance3D.new()
	left_leg.mesh = thigh_res
	left_leg.position = Vector3(0.0, -0.20, 0.0)
	left_leg.material_override = trouser_mat
	left_hip.add_child(left_leg)
	left_shin = MeshInstance3D.new()
	left_shin.mesh = shin_res
	left_shin.position = Vector3(0.0, -0.59, 0.005)
	left_shin.material_override = boot_mat
	left_hip.add_child(left_shin)
	left_boot = MeshInstance3D.new()
	left_boot.mesh = boot_res
	left_boot.position = Vector3(0.0, -0.84, -0.045)
	left_boot.material_override = boot_mat
	left_hip.add_child(left_boot)

	right_hip = Node3D.new()
	right_hip.position = Vector3(0.145, 0.89, 0.0)
	avatar_root.add_child(right_hip)
	right_leg = MeshInstance3D.new()
	right_leg.mesh = thigh_res
	right_leg.position = Vector3(0.0, -0.20, 0.0)
	right_leg.material_override = trouser_mat
	right_hip.add_child(right_leg)
	right_shin = MeshInstance3D.new()
	right_shin.mesh = shin_res
	right_shin.position = Vector3(0.0, -0.59, 0.005)
	right_shin.material_override = boot_mat
	right_hip.add_child(right_shin)
	right_boot = MeshInstance3D.new()
	right_boot.mesh = boot_res
	right_boot.position = Vector3(0.0, -0.84, -0.045)
	right_boot.material_override = boot_mat
	right_hip.add_child(right_boot)

	weapon_joint = Node3D.new()
	weapon_joint.position = Vector3(0.0, -0.54, -0.06)
	right_shoulder.add_child(weapon_joint)
	weapon_mesh = MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(0.11, 0.13, 1.05)
	weapon_mesh.mesh = wbox
	weapon_mesh.position = Vector3(0.0, 0.0, -0.62)
	weapon_joint.add_child(weapon_mesh)

	_apply_body_type_tailoring()

	torch_light = OmniLight3D.new()
	torch_light.position = Vector3(-0.42, 1.15, -0.35)
	torch_light.light_color = Color(1.0, 0.72, 0.32)
	torch_light.light_energy = 2.6
	torch_light.omni_range = 16.0
	torch_light.visible = false
	add_child(torch_light)

	grapple_rope = MeshInstance3D.new()
	grapple_rope.name = "GrappleTetherCable"
	var rope_cyl := CylinderMesh.new()
	rope_cyl.top_radius = 0.028
	rope_cyl.bottom_radius = 0.028
	rope_cyl.height = 1.0
	rope_cyl.radial_segments = 10
	grapple_rope.mesh = rope_cyl
	_grapple_core_mat = StandardMaterial3D.new()
	_grapple_core_mat.albedo_color = Color(0.784, 0.608, 0.235)
	_grapple_core_mat.metallic = 0.85
	_grapple_core_mat.roughness = 0.24
	_grapple_core_mat.emission_enabled = true
	_grapple_core_mat.emission = Color(0.784, 0.608, 0.235)
	_grapple_core_mat.emission_energy_multiplier = 1.65
	grapple_rope.material_override = _grapple_core_mat
	grapple_rope.visible = false
	add_child(grapple_rope)

	_grapple_sheen_rope = MeshInstance3D.new()
	_grapple_sheen_rope.name = "GrappleAstralSheen"
	var sheen_cyl := CylinderMesh.new()
	sheen_cyl.top_radius = 0.044
	sheen_cyl.bottom_radius = 0.044
	sheen_cyl.height = 1.0
	sheen_cyl.radial_segments = 10
	_grapple_sheen_rope.mesh = sheen_cyl
	_grapple_sheen_mat = StandardMaterial3D.new()
	_grapple_sheen_mat.albedo_color = Color(0.620, 0.400, 0.980, 0.42)
	_grapple_sheen_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grapple_sheen_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_grapple_sheen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_grapple_sheen_mat.emission_enabled = true
	_grapple_sheen_mat.emission = Color(0.620, 0.400, 0.980)
	_grapple_sheen_mat.emission_energy_multiplier = 1.85
	_grapple_sheen_rope.material_override = _grapple_sheen_mat
	grapple_rope.add_child(_grapple_sheen_rope)

	_grapple_hook_head = Node3D.new()
	_grapple_hook_head.name = "GrappleHookClawHead"
	_grapple_hook_head.visible = false

	_grapple_hook_core = MeshInstance3D.new()
	var core_sph := SphereMesh.new()
	core_sph.radius = 0.055
	core_sph.height = 0.11
	core_sph.radial_segments = 12
	core_sph.rings = 8
	_grapple_hook_core.mesh = core_sph
	_grapple_hook_core.position = Vector3(0.0, 0.0, -0.02)
	_grapple_hook_core_mat = _make_glow_mat(Color(0.620, 0.400, 0.980), 2.1, 1.0)
	_grapple_hook_core.material_override = _grapple_hook_core_mat
	_grapple_hook_head.add_child(_grapple_hook_core)

	var hook_glb: Node3D = Model3DLoader.load_weapon_asset("hook_01", 0)
	if hook_glb != null:
		hook_glb.name = "GrappleHookGLB"
		_grapple_hook_head.add_child(hook_glb)
	else:
		var brass_claw_mat := _make_anime_mat(Color(0.784, 0.608, 0.235), 0.26, 0.55, 0.85)
		var collar := MeshInstance3D.new()
		var collar_cyl := CylinderMesh.new()
		collar_cyl.top_radius = 0.075
		collar_cyl.bottom_radius = 0.095
		collar_cyl.height = 0.20
		collar_cyl.radial_segments = 10
		collar.mesh = collar_cyl
		collar.rotation_degrees.x = 90.0
		collar.material_override = brass_claw_mat
		_grapple_hook_head.add_child(collar)
		for prong_idx in range(3):
			var prong_piv := Node3D.new()
			prong_piv.rotation.z = float(prong_idx) * (TAU / 3.0)
			var arm := MeshInstance3D.new()
			var arm_box := BoxMesh.new()
			arm_box.size = Vector3(0.036, 0.16, 0.055)
			arm.mesh = arm_box
			arm.position = Vector3(0.0, 0.11, -0.07)
			arm.rotation_degrees.x = -34.0
			arm.material_override = brass_claw_mat
			prong_piv.add_child(arm)
			_grapple_hook_head.add_child(prong_piv)
	add_child(_grapple_hook_head)

	_observation_aura_root = Node3D.new()
	_observation_aura_root.name = "ObservationAuraRoot"
	_observation_aura_root.visible = false
	_observation_halo_mat = ShaderMaterial.new()
	_observation_halo_mat.shader = AURA_HAKI_SHADER
	_observation_halo_mat.set_shader_parameter("armament_strength", 0.0)
	_observation_halo_mat.set_shader_parameter("observation_strength", 1.15)
	_observation_halo_mat.set_shader_parameter("base_obsidian_color", Color(0.090, 0.115, 0.195, 1.0))
	var obs_crest := MeshInstance3D.new()
	obs_crest.name = "ObservationBrowCrest"
	var obs_torus := TorusMesh.new()
	obs_torus.inner_radius = 0.155
	obs_torus.outer_radius = 0.172
	obs_crest.mesh = obs_torus
	obs_crest.position = Vector3(0.0, 1.72, 0.01)
	obs_crest.material_override = _observation_halo_mat
	_observation_aura_root.add_child(obs_crest)

	_observation_wave_ring = MeshInstance3D.new()
	_observation_wave_ring.name = "ObservationInstinctWave"
	var wave_torus := TorusMesh.new()
	wave_torus.inner_radius = 0.48
	wave_torus.outer_radius = 0.505
	_observation_wave_ring.mesh = wave_torus
	_observation_wave_ring.position = Vector3(0.0, 1.18, 0.0)
	_observation_wave_mat = StandardMaterial3D.new()
	_observation_wave_mat.albedo_color = Color(0.24, 0.88, 0.98, 0.55)
	_observation_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_observation_wave_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_observation_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_observation_wave_mat.emission_enabled = true
	_observation_wave_mat.emission = Color(0.24, 0.88, 0.98)
	_observation_wave_mat.emission_energy_multiplier = 1.9
	_observation_wave_ring.material_override = _observation_wave_mat
	_observation_aura_root.add_child(_observation_wave_ring)
	avatar_root.add_child(_observation_aura_root)

	# Gameplay over-the-shoulder camera
	cam_pivot = Node3D.new()
	_cam_base_y = 1.58
	cam_pivot.position = Vector3(0.0, _cam_base_y, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	var cam_sphere := SphereShape3D.new()
	cam_sphere.radius = 0.25
	spring_arm.shape = cam_sphere
	spring_arm.collision_mask = 1
	spring_arm.add_excluded_object(get_rid())
	spring_arm.spring_length = camera_distance
	spring_arm.margin = 0.25
	spring_arm.position = Vector3(camera_shoulder_offset, 0.2, 0.0)
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.far = 900.0
	spring_arm.add_child(camera)

	# Front-facing Character Creator preview camera (framed on right side clearing left Creator UI)
	preview_camera = Camera3D.new()
	preview_camera.position = Vector3(0.64, 1.15, -2.55)
	preview_camera.rotation_degrees = Vector3(-3.5, 178.0, 0.0)
	preview_camera.fov = 52.0
	preview_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(preview_camera)

	# Dedicated 3-point studio lighting for Creator stage (gl_compatibility safe, shadowless)
	_creator_studio_lights = Node3D.new()
	_creator_studio_lights.name = "CreatorStudioLights"
	_creator_studio_lights.visible = false
	add_child(_creator_studio_lights)

	var key_light := OmniLight3D.new()
	key_light.name = "CreatorKeyLight"
	key_light.position = Vector3(1.5, 2.2, -2.1)
	key_light.light_color = Color(1.0, 0.96, 0.90)
	key_light.light_energy = 2.1
	key_light.omni_range = 7.5
	key_light.shadow_enabled = false
	key_light.light_bake_mode = Light3D.BAKE_DISABLED
	_creator_studio_lights.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "CreatorFillLight"
	fill_light.position = Vector3(-1.3, 1.35, -1.9)
	fill_light.light_color = Color(0.76, 0.84, 1.0)
	fill_light.light_energy = 0.95
	fill_light.omni_range = 6.5
	fill_light.shadow_enabled = false
	fill_light.light_bake_mode = Light3D.BAKE_DISABLED
	_creator_studio_lights.add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.name = "CreatorRimLight"
	rim_light.position = Vector3(-0.5, 2.25, 1.45)
	rim_light.light_color = Color(0.96, 0.86, 0.68)
	rim_light.light_energy = 2.2
	rim_light.omni_range = 6.0
	rim_light.shadow_enabled = false
	rim_light.light_bake_mode = Light3D.BAKE_DISABLED
	_creator_studio_lights.add_child(rim_light)

	# Bind parallel HumanoidRig + HumanoidAnimator skeletal IK / BlendTree controller
	# while preserving legacy avatar_root joints and meshes for test parity.
	humanoid_rig = HumanoidRig.new()
	humanoid_rig.name = "HumanoidRig"
	var init_outfit := HumanoidRig.resolve_outfit_from_cfg(_current_attire, "Midnight Victorian", false)
	var init_key := HumanoidRig.resolve_character_key(body_type, init_outfit, _current_hair_style)
	humanoid_rig.adopt_character_key(init_key)
	var has_ext := humanoid_rig.is_external_model_loaded()
	humanoid_rig.visible = has_ext
	avatar_root.add_child(humanoid_rig)
	_set_legacy_doll_visible(not has_ext)

	humanoid_anim = HumanoidAnimator.new()
	humanoid_anim.name = "HumanoidAnimator"
	add_child(humanoid_anim)
	humanoid_anim.bind(humanoid_rig)

	epic_fight_motion = EpicFightMotionSystem.new()
	epic_fight_motion.name = "EpicFightMotionSystem"
	add_child(epic_fight_motion)
	if humanoid_anim.has_method("set_epic_fight_motion"):
		humanoid_anim.call("set_epic_fight_motion", epic_fight_motion)
	if has_ext:
		humanoid_rig.apply_appearance({
			"use_quaternius": true,
			"body_type": body_type,
			"attire": _current_attire,
			"skin": _base_skin_color,
			"hair_color": _base_hair_color,
			"hair_style": _current_hair_style,
			"eye_color": _base_eye_color,
			"build": Vector3.ONE,
			"palette": {"coat": _base_coat_color, "accent": _base_accent_color},
			"headgear": "None",
			"facial_feature": "None",
			"race": "Human"
		}, combat, aura_haki, dragonborn_variant_idx)
		humanoid_rig.scale = Vector3.ONE

func _set_legacy_doll_visible(vis: bool) -> void:
	for n in [neck_mesh, torso_mesh, chest_relief_mesh, collar_mesh, lapels_mesh, sash_mesh, belt_buckle_mesh, coat_mesh, head_joint, left_shoulder, right_shoulder, left_hip, right_hip, race_traits_root]:
		if n != null and is_instance_valid(n):
			n.visible = vis

func _apply_body_type_tailoring() -> void:
	var is_female := (body_type == "female")
	var attire_arch := _resolve_attire_archetype()
	if torso_mesh:
		torso_mesh.mesh = _build_torso_mesh(is_female)
	if chest_relief_mesh:
		chest_relief_mesh.mesh = _build_chest_relief_mesh(is_female)
	if collar_mesh:
		match attire_arch:
			"agbada", "isiagu", "haori":
				collar_mesh.mesh = _build_mandarin_collar_mesh(is_female)
			_:
				collar_mesh.mesh = _build_collar_mesh(is_female)
	if lapels_mesh:
		match attire_arch:
			"agbada":
				lapels_mesh.mesh = _build_agbada_placket_mesh(is_female)
			"isiagu":
				lapels_mesh.mesh = _build_isiagu_placket_mesh(is_female)
			"haori":
				lapels_mesh.mesh = _build_haori_lapels_mesh(is_female)
			_:
				lapels_mesh.mesh = _build_lapels_mesh(is_female)
	if coat_mesh:
		match attire_arch:
			"agbada":
				coat_mesh.mesh = _build_agbada_cape_skirt_mesh(is_female)
			"haori":
				coat_mesh.mesh = _build_haori_skirt_mesh(is_female)
			_:
				coat_mesh.mesh = _build_coat_skirt_mesh(is_female)
	var sash_y := 1.145 if is_female else 1.07
	if sash_mesh:
		sash_mesh.mesh = _build_obi_belt_mesh(is_female) if attire_arch == "haori" else _build_belt_mesh(is_female)
		sash_mesh.scale = Vector3.ONE
		sash_mesh.position = Vector3(0.0, sash_y, 0.0)
	if belt_buckle_mesh:
		belt_buckle_mesh.visible = (attire_arch != "haori")
		belt_buckle_mesh.position = Vector3(0.0, sash_y, -0.108 if is_female else -0.128)
	if neck_mesh:
		neck_mesh.scale = Vector3(0.86, 1.0, 0.86) if is_female else Vector3.ONE

	if left_shoulder and right_shoulder:
		var sx := 0.34 if is_female else 0.40
		var sy := 1.43 if is_female else 1.44
		left_shoulder.position = Vector3(-sx, sy, 0.0)
		right_shoulder.position = Vector3(sx, sy, 0.0)
		var arm_scale := Vector3(0.84, 0.97, 0.84) if is_female else Vector3(1.02, 1.0, 1.02)
		var sleeve_flare := Vector3(1.22, 1.0, 1.24) if attire_arch == "agbada" else (Vector3(1.16, 1.0, 1.22) if attire_arch == "haori" else Vector3.ONE)
		if left_arm: left_arm.scale = arm_scale * sleeve_flare
		if right_arm: right_arm.scale = arm_scale * sleeve_flare
		if left_forearm: left_forearm.scale = arm_scale * (Vector3(1.14, 1.0, 1.20) if attire_arch == "haori" else Vector3.ONE)
		if right_forearm: right_forearm.scale = arm_scale * (Vector3(1.14, 1.0, 1.20) if attire_arch == "haori" else Vector3.ONE)
		if left_hand: left_hand.scale = Vector3(0.86, 0.95, 0.86) if is_female else Vector3.ONE
		if right_hand: right_hand.scale = Vector3(0.86, 0.95, 0.86) if is_female else Vector3.ONE

	if left_hip and right_hip:
		var hx := 0.160 if is_female else 0.145
		left_hip.position = Vector3(-hx, 0.89, 0.0)
		right_hip.position = Vector3(hx, 0.89, 0.0)
		var leg_scale := Vector3(0.96, 1.0, 0.96) if is_female else Vector3(1.02, 1.0, 1.02)
		if left_leg: left_leg.scale = leg_scale
		if right_leg: right_leg.scale = leg_scale
		if left_shin: left_shin.scale = Vector3(0.90, 1.0, 0.90) if is_female else Vector3.ONE
		if right_shin: right_shin.scale = Vector3(0.90, 1.0, 0.90) if is_female else Vector3.ONE
		if left_boot: left_boot.scale = Vector3(0.90, 1.0, 0.94) if is_female else Vector3.ONE
		if right_boot: right_boot.scale = Vector3(0.90, 1.0, 0.94) if is_female else Vector3.ONE

	if jaw_mesh:
		var preset_jaw: Vector3 = _current_face_preset.get("jaw_scale", Vector3(0.86, 0.65, 0.84))
		var gender_jaw := Vector3(0.90, 0.92, 0.94) if is_female else Vector3(1.04, 1.0, 1.02)
		jaw_mesh.scale = preset_jaw * gender_jaw

	if is_female:
		_idle_left_shoulder_rot = Vector3(0.04, 0.04, 0.05)
		_idle_right_shoulder_rot = Vector3(0.04, -0.04, -0.05)
		_idle_left_hip_rot = Vector3(0.02, 0.0, -0.035)
		_idle_right_hip_rot = Vector3(-0.02, 0.0, 0.035)
	else:
		_idle_left_shoulder_rot = Vector3(0.03, 0.0, 0.08)
		_idle_right_shoulder_rot = Vector3(0.03, 0.0, -0.08)
		_idle_left_hip_rot = Vector3.ZERO
		_idle_right_hip_rot = Vector3.ZERO

	if not motion_active:
		if left_shoulder: left_shoulder.rotation = _idle_left_shoulder_rot
		if right_shoulder: right_shoulder.rotation = _idle_right_shoulder_rot
		if left_hip: left_hip.rotation = _idle_left_hip_rot
		if right_hip: right_hip.rotation = _idle_right_hip_rot

func set_body_type(new_type: String) -> void:
	body_type = _normalize_body_type(new_type)
	appearance_state["body_type"] = body_type
	_apply_body_type_tailoring()
	var race_key := String(appearance_state.get("race", progression.race_name if progression else "Human"))
	if humanoid_rig != null and humanoid_rig.is_external_model_loaded():
		humanoid_rig.apply_appearance(appearance_state, combat, aura_haki, dragonborn_variant_idx)
	elif race_traits_root != null:
		var accent_mat := _make_anime_mat(_base_accent_color, 0.40, 0.5, 0.35)
		var hair_mat := _make_hair_mat(_base_hair_color)
		_rebuild_race_traits(race_key, _base_skin_color, accent_mat, hair_mat)
	var armored := combat != null and not combat.equipped_armor.is_empty()
	_rebuild_modular_armor(armored)
	refresh_pathway_evolution_visuals(true)

func set_preview_mode(enabled: bool) -> void:
	if _creator_studio_lights != null:
		_creator_studio_lights.visible = enabled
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

func _build_hair_card_strip(length: float, width: float, curve_z: float, arch_y: float, taper: float = 0.25) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 6
	var thick := 0.006
	var rings: Array = []
	for i in range(segs):
		var t := float(i) / float(segs - 1)
		var y := -t * length + sin(t * PI) * arch_y
		var z := sin(t * PI * 0.75) * curve_z
		var w := width * lerpf(1.0, taper, pow(t, 1.2))
		rings.append([
			Vector3(-w * 0.5, y, z + thick * 0.5),
			Vector3(0.0, y, z - thick * 0.6),
			Vector3(w * 0.5, y, z + thick * 0.5),
			Vector3(0.0, y, z + thick * 1.1)
		])
	_append_loft_to_arrays(verts, uvs, indices, rings, true, true)
	return _finalize_array_mesh(verts, uvs, indices, -Vector3.FORWARD)

func _rebuild_hair_layers(hair_style: String, hair_mat: Material) -> void:
	if hair_layers_root == null:
		return
	for c in hair_layers_root.get_children():
		c.queue_free()
	var strand_mat := hair_mat
	match hair_style:
		"Spiky Anime", "Messy Shonen":
			var spike_mesh := _build_hair_card_strip(0.14, 0.044, -0.025, 0.025, 0.12)
			for i in range(7):
				var spike := MeshInstance3D.new()
				spike.mesh = spike_mesh
				var ang := float(i - 3) * 0.36
				spike.position = Vector3(sin(ang) * 0.095, 0.14, cos(ang) * 0.025 - 0.05)
				spike.rotation_degrees = Vector3(-148.0, rad_to_deg(ang) * 0.4, -rad_to_deg(ang) * 0.5)
				spike.material_override = strand_mat
				hair_layers_root.add_child(spike)
		"Twin Anime Tails":
			var tail_card := _build_hair_card_strip(0.36, 0.072, 0.055, 0.02, 0.18)
			for side in [-1.0, 1.0]:
				for layer in range(2):
					var tail := MeshInstance3D.new()
					tail.mesh = tail_card
					tail.position = Vector3(side * (0.142 + float(layer) * 0.014), 0.06, 0.045 + float(layer) * 0.018)
					tail.rotation_degrees = Vector3(10.0, side * 12.0, side * (16.0 + float(layer) * 5.0))
					tail.material_override = strand_mat
					hair_layers_root.add_child(tail)
		"Long Mystic":
			var drape_card := _build_hair_card_strip(0.38, 0.095, 0.048, 0.015, 0.35)
			for idx in range(5):
				var t := float(idx - 2) * 0.42
				var drape := MeshInstance3D.new()
				drape.mesh = drape_card
				drape.position = Vector3(sin(t) * 0.115, 0.07, 0.085 + cos(t) * 0.035)
				drape.rotation_degrees = Vector3(8.0, rad_to_deg(t) * 0.5, -sin(t) * 8.0)
				drape.material_override = strand_mat
				hair_layers_root.add_child(drape)
		"Locs / Dreadlocks":
			var loc_card := _build_hair_card_strip(0.28, 0.034, 0.032, 0.012, 0.68)
			for idx in range(8):
				var a := float(idx) / 7.0 * PI - PI * 0.5
				var loc := MeshInstance3D.new()
				loc.mesh = loc_card
				loc.position = Vector3(sin(a) * 0.125, 0.06, cos(a) * 0.10 + 0.03)
				loc.rotation_degrees = Vector3(10.0, 0.0, -sin(a) * 10.0)
				loc.material_override = strand_mat
				hair_layers_root.add_child(loc)
		"Braided Crown", "Samurai Topknot":
			var knot := MeshInstance3D.new()
			var km := CylinderMesh.new()
			km.top_radius = 0.038
			km.bottom_radius = 0.048
			km.height = 0.09
			knot.mesh = km
			knot.position = Vector3(0.0, 0.17, 0.03)
			knot.material_override = strand_mat
			hair_layers_root.add_child(knot)
			var tail_card := _build_hair_card_strip(0.18, 0.048, 0.04, 0.01, 0.22)
			var tail := MeshInstance3D.new()
			tail.mesh = tail_card
			tail.position = Vector3(0.0, 0.17, 0.05)
			tail.rotation_degrees = Vector3(24.0, 0.0, 0.0)
			tail.material_override = strand_mat
			hair_layers_root.add_child(tail)
		"Victorian Swept", "Swept Fringe", "Slicked Aristocrat":
			var fringe_card := _build_hair_card_strip(0.11, 0.065, -0.022, 0.018, 0.20)
			for f_idx in range(3):
				var fringe := MeshInstance3D.new()
				fringe.mesh = fringe_card
				var fx := -0.035 + float(f_idx) * 0.042
				fringe.position = Vector3(fx, 0.105, -0.088)
				fringe.rotation_degrees = Vector3(14.0, -fx * 90.0, -16.0)
				fringe.material_override = strand_mat
				hair_layers_root.add_child(fringe)

func apply_full_appearance(cfg: Dictionary) -> void:
	var prev_body_type := body_type
	if cfg.has("state") and cfg["state"] is Dictionary:
		appearance_state = (cfg["state"] as Dictionary).duplicate()
	elif cfg.has("race"):
		appearance_state["race"] = String(cfg["race"])
	var next_body := _normalize_body_type(String(cfg.get("body_type", appearance_state.get("body_type", prev_body_type))))
	body_type = next_body
	appearance_state["body_type"] = body_type
	if cfg.has("culture"):
		_current_culture = String(cfg["culture"])
		appearance_state["culture"] = _current_culture
	elif appearance_state.has("culture"):
		_current_culture = String(appearance_state["culture"])
	if cfg.has("attire"):
		_current_attire = String(cfg["attire"])
		appearance_state["attire"] = _current_attire
	elif appearance_state.has("attire"):
		_current_attire = String(appearance_state["attire"])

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

	_base_skin_color = skin_col
	_base_hair_color = hair_col
	_base_eye_color = eye_col
	_current_face_preset = face.duplicate()
	_current_hair_style = hair_style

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

	_restore_pre_haki_materials()
	_skin_sss_material = _make_skin_sss_mat(skin_col)
	var hair_mat := _make_hair_mat(hair_col)
	_base_coat_color = Color(palette.get("coat", Color(0.14, 0.17, 0.25)))
	_base_accent_color = Color(palette.get("accent", Color(0.78, 0.64, 0.26)))
	var coat_col := _base_coat_color
	var armored := combat != null and not combat.equipped_armor.is_empty()
	if armored:
		coat_col = Color(combat.equipped_armor.get("color", _base_coat_color))
	var coat_mat := _make_anime_mat(coat_col, 0.55 if armored else 0.66, 0.5, 0.25 if armored else 0.0)
	var accent_mat := _make_anime_mat(_base_accent_color, 0.40, 0.5, 0.40)

	if head_mesh:
		head_mesh.material_override = _skin_sss_material
		head_mesh.scale = face.get("head_scale", Vector3.ONE)
	if jaw_mesh:
		jaw_mesh.material_override = _skin_sss_material
	if neck_mesh:
		neck_mesh.material_override = _skin_sss_material
	if nose_mesh:
		nose_mesh.material_override = _skin_sss_material
	if lips_mesh:
		lips_mesh.material_override = _skin_sss_material
	for lid in eyelid_meshes:
		if lid: lid.material_override = _skin_sss_material
	var recess_mat := _make_anime_mat(skin_col.darkened(0.32), 0.72, 0.10)
	for rec in orbital_recess_meshes:
		if rec: rec.material_override = recess_mat
	for cheek in cheek_meshes:
		if cheek: cheek.material_override = _skin_sss_material
	for ear in ear_meshes:
		if ear: ear.material_override = _skin_sss_material
	if left_hand:
		left_hand.material_override = _skin_sss_material
	if right_hand:
		right_hand.material_override = _skin_sss_material

	if brow_mesh:
		brow_mesh.material_override = hair_mat
		brow_mesh.position.y = 0.032 + (float(face.get("brow_y", 1.71)) - 1.71) * 0.72

	var esize := float(face.get("eye_size", 0.029)) * 0.68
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
				hair_mesh.scale = Vector3(1.16, 1.22, 1.18)
				hair_mesh.position = Vector3(0.0, 0.072, 0.015)
			"Braided Crown", "Samurai Topknot":
				hair_mesh.scale = Vector3(1.04, 1.16, 1.04)
				hair_mesh.position = Vector3(0.0, 0.082, 0.020)
			"Long Mystic", "Twin Anime Tails":
				hair_mesh.scale = Vector3(1.08, 1.56, 1.14)
				hair_mesh.position = Vector3(0.0, -0.028, 0.055)
			"Locs / Dreadlocks":
				hair_mesh.scale = Vector3(1.16, 1.44, 1.20)
				hair_mesh.position = Vector3(0.0, 0.010, 0.042)
			"Afro Halo":
				hair_mesh.scale = Vector3(1.36, 1.30, 1.36)
				hair_mesh.position = Vector3(0.0, 0.078, 0.015)
			"High Taper Fade":
				hair_mesh.scale = Vector3(0.96, 1.06, 0.98)
				hair_mesh.position = Vector3(0.0, 0.078, 0.008)
			"Slicked Aristocrat", "Swept Fringe":
				hair_mesh.scale = Vector3(1.04, 0.94, 1.14)
				hair_mesh.position = Vector3(0.0, 0.052, 0.028)
			_:
				hair_mesh.scale = Vector3(1.04, 1.0, 1.10)
				hair_mesh.position = Vector3(0.0, 0.052, 0.020)
	_rebuild_hair_layers(hair_style, hair_mat)

	var attire_arch := _resolve_attire_archetype()
	for coat_part in [torso_mesh, chest_relief_mesh, collar_mesh, lapels_mesh, coat_mesh, left_arm, right_arm, left_forearm, right_forearm]:
		if coat_part:
			coat_part.material_override = coat_mat
	if lapels_mesh and attire_arch in ["agbada", "isiagu", "haori"]:
		lapels_mesh.material_override = accent_mat
	if sash_mesh:
		sash_mesh.material_override = accent_mat
	if belt_buckle_mesh:
		belt_buckle_mesh.material_override = accent_mat

	if humanoid_rig != null:
		humanoid_rig.apply_appearance(cfg, combat, aura_haki, dragonborn_variant_idx)
		humanoid_rig.scale = Vector3.ONE
	var ext_loaded := humanoid_rig != null and humanoid_rig.is_external_model_loaded()
	_set_legacy_doll_visible(not ext_loaded)
	_apply_body_type_tailoring()
	_rebuild_facial_feature(facial_feature, accent_mat, eye_col)
	_rebuild_headgear(headgear, coat_mat, accent_mat)
	if ext_loaded:
		_dragon_wing_nodes.clear()
		if race_traits_root != null:
			for c in race_traits_root.get_children():
				race_traits_root.remove_child(c)
				c.queue_free()
			race_traits_root.visible = false
	else:
		_rebuild_race_traits(race_name, skin_col, accent_mat, hair_mat)
	refresh_pathway_evolution_visuals(true)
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
	var body_key := _normalize_body_type(String(state.get("body_type", body_type)))
	var cult_key := String(state.get("culture", appearance_state.get("culture", progression.culture if progression else "")))
	var attire_key := String(state.get("attire", appearance_state.get("attire", progression.starter_attire if progression else "")))
	var variant_key := String(state.get("variant_key", appearance_state.get("variant_key", "")))
	var normalized := {
		"face_key": face_key, "facial_feature": feat_key, "eye_key": eye_key,
		"skin_key": skin_key, "hair_style": hair_style, "hair_col_key": hair_key,
		"build_key": build_key, "palette_key": pal_key, "headgear": gear_key,
		"race": race_key, "body_type": body_key
	}
	if not cult_key.is_empty():
		normalized["culture"] = cult_key
	if not attire_key.is_empty():
		normalized["attire"] = attire_key
	if not variant_key.is_empty():
		normalized["variant_key"] = variant_key
	appearance_state = normalized
	apply_full_appearance({
		"state": normalized,
		"body_type": body_key,
		"culture": cult_key,
		"attire": attire_key,
		"variant_key": variant_key,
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

func set_character_variant(variant_key: String) -> bool:
	if humanoid_rig == null:
		return false
	var meta := HumanoidRig.get_variant_metadata(variant_key)
	if meta.is_empty():
		return false
	var updated := appearance_state.duplicate()
	updated["variant_key"] = variant_key
	updated["body_type"] = String(meta.get("body_type", body_type))
	body_type = _normalize_body_type(String(updated["body_type"]))
	updated["attire"] = String(meta.get("outfit", updated.get("attire", "Noble")))
	apply_appearance_by_keys(updated)
	if humanoid_rig.is_external_model_loaded():
		refresh_weapon_visual()
	return humanoid_rig._external_model_key == variant_key

func randomize_character_appearance(seed_key: String = "") -> Dictionary:
	var eff_seed := seed_key if not seed_key.is_empty() else "player_%d" % Time.get_ticks_usec()
	var profile := HumanoidRig.build_randomized_character_profile(eff_seed)
	var updated := appearance_state.duplicate()
	for k in ["variant_key", "body_type", "face_key", "facial_feature", "eye_key", "skin_key", "hair_style", "hair_col_key", "palette_key", "headgear", "attire"]:
		if profile.has(k):
			updated[k] = profile[k]
	body_type = _normalize_body_type(String(updated.get("body_type", body_type)))
	apply_appearance_by_keys(updated)
	if humanoid_rig != null and humanoid_rig.is_external_model_loaded():
		refresh_weapon_visual()
	return updated

func update_race_appearance(new_race: String) -> void:
	var updated := appearance_state.duplicate()
	updated["race"] = new_race
	if not updated.has("body_type"):
		updated["body_type"] = body_type
	apply_appearance_by_keys(updated)

func _add_pointed_ears(mat: Material, ear_len: float = 0.11) -> void:
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.006
		cone.bottom_radius = 0.028
		cone.height = ear_len
		ear.mesh = cone
		ear.position = Vector3(side * 0.138, 1.665, -0.005)
		ear.rotation_degrees = Vector3(0.0, side * 15.0, -side * 72.0)
		ear.material_override = mat
		race_traits_root.add_child(ear)

func _rebuild_race_traits(race_name: String, skin_col: Color, accent_mat: Material, hair_mat: Material) -> void:
	_dragon_wing_nodes.clear()
	if race_traits_root == null:
		return
	for c in race_traits_root.get_children():
		race_traits_root.remove_child(c)
		c.queue_free()

	var skin_mat: Material = _skin_sss_material if _skin_sss_material != null else _make_skin_sss_mat(skin_col)
	var shoulder_x := 0.32 if body_type == "female" else 0.38
	match race_name:
		"Dragonborn":
			# Subtle individual variation so all Dragonborn look slightly different without looking too different
			var v: Dictionary = GameCatalog.DRAGONBORN_SUBTLE_VARIANTS[dragonborn_variant_idx % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()]
			var scale_col: Color = skin_col.lerp(v["scale_tint"], 0.45)
			var scale_mat := _make_anime_mat(scale_col, 0.38, 0.55, 0.35)
			var horn_mat := _make_anime_mat(Color(0.22, 0.18, 0.16), 0.42, 0.45, 0.25)
			var spar_mat := _make_anime_mat(scale_col.darkened(0.08), 0.40, 0.55, 0.25)
			var membrane_mat := _make_anime_mat(scale_col.darkened(0.28), 0.52, 0.45, 0.08)
			membrane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			membrane_mat.backlight_enabled = true
			membrane_mat.backlight = scale_col * 0.35
			var mark_mat := _make_anime_mat(Color(0.92, 0.74, 0.26), 0.3, 0.6, 0.4)

			# 1. Sharp pointed ears
			_add_pointed_ears(skin_mat, 0.12)

			# 2. A few subtle tribal marks on cheeks & brow
			for side in [-1.0, 1.0]:
				for row in [0, 1]:
					var mark := MeshInstance3D.new()
					var mb := BoxMesh.new()
					mb.size = Vector3(0.032, 0.009, 0.010)
					mark.mesh = mb
					mark.position = Vector3(side * 0.068, 1.642 - float(row) * 0.020, -0.122)
					mark.rotation_degrees.z = side * 14.0
					mark.material_override = mark_mat
					race_traits_root.add_child(mark)

			# 3. Curved draconic horns (slight length & angle variation per Dragonborn)
			var h_len := float(v["horn_len"]) * 0.85
			var h_tilt := float(v["horn_tilt"])
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.008
				hc.bottom_radius = 0.026
				hc.height = h_len
				horn.mesh = hc
				horn.position = Vector3(side * 0.074, 1.80, -0.015)
				horn.rotation_degrees = Vector3(-28.0, 0.0, -side * h_tilt)
				horn.material_override = horn_mat
				race_traits_root.add_child(horn)

			# 4. Textured draconic scales on shoulders & forearms
			for side in [-1.0, 1.0]:
				var shoulder_scale := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.14, 0.09, 0.20)
				shoulder_scale.mesh = sb
				shoulder_scale.position = Vector3(side * shoulder_x, 1.46, 0.0)
				shoulder_scale.rotation_degrees.z = -side * 16.0
				shoulder_scale.material_override = scale_mat
				race_traits_root.add_child(shoulder_scale)

			# 5. Sculpted multi-spar draconic wings anchored at upper scapulae (~35 deg rest dihedral)
			var w_span := float(v["wing_span"])
			for side in [-1.0, 1.0]:
				var wing := MeshInstance3D.new()
				wing.name = "DragonbornWing_%s" % ("R" if side > 0.0 else "L")
				var w_mesh := _build_dragon_wing_mesh(w_span, side)
				if w_mesh.get_surface_count() >= 1:
					w_mesh.surface_set_material(0, spar_mat)
				if w_mesh.get_surface_count() >= 2:
					w_mesh.surface_set_material(1, membrane_mat)
				wing.mesh = w_mesh
				wing.position = Vector3(side * 0.13, 1.38, 0.12)
				wing.rotation_degrees = Vector3(10.0, -side * 35.0, side * 14.0)
				race_traits_root.add_child(wing)
				_dragon_wing_nodes.append({"node": wing, "side": side})
		"Ironforge Dwarf":
			# Short stature already applied above; add sturdy braided beard silhouette
			var beard := MeshInstance3D.new()
			beard.mesh = _build_dwarf_beard_mesh()
			beard.position = Vector3(0.0, 1.50, -0.075)
			beard.material_override = hair_mat
			race_traits_root.add_child(beard)
		"Elf-Descendant", "Sanguine":
			_add_pointed_ears(skin_mat, 0.115)
		"Mermen":
			var fin_mat := _make_anime_mat(Color(0.18, 0.78, 0.76), 0.30, 0.55, 0.40)
			_add_pointed_ears(fin_mat, 0.145)
			var dorsal := MeshInstance3D.new()
			var db := BoxMesh.new()
			db.size = Vector3(0.04, 0.46, 0.22)
			dorsal.mesh = db
			dorsal.position = Vector3(0.0, 1.30, 0.20)
			dorsal.material_override = fin_mat
			race_traits_root.add_child(dorsal)
			for side in [-1.0, 1.0]:
				var arm_fin := MeshInstance3D.new()
				var af := BoxMesh.new()
				af.size = Vector3(0.03, 0.22, 0.13)
				arm_fin.mesh = af
				arm_fin.position = Vector3(side * (shoulder_x + 0.05), 1.06, 0.03)
				arm_fin.material_override = fin_mat
				race_traits_root.add_child(arm_fin)
		"Abyss-Blood":
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.007
				hc.bottom_radius = 0.022
				hc.height = 0.13
				horn.mesh = hc
				horn.position = Vector3(side * 0.064, 1.775, -0.025)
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
			m.inner_radius = 0.024
			m.outer_radius = 0.033
			rim.mesh = m
			rim.position = Vector3(0.046, 0.008, -0.134)
			rim.rotation_degrees.x = 90.0
			rim.material_override = gold_mat
			facial_feature_root.add_child(rim)
		"Gold Nose Ring":
			var ring := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.009
			m.outer_radius = 0.014
			ring.mesh = m
			ring.position = Vector3(0.0, -0.036, -0.136)
			ring.rotation_degrees.x = 90.0
			ring.material_override = gold_mat
			facial_feature_root.add_child(ring)
		"Twin Brow Piercings":
			for bx in [-0.072, -0.056, 0.056, 0.072]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.008
				s.height = 0.016
				stud.mesh = s
				stud.position = Vector3(bx, 0.036, -0.124)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Lip & Chin Studs":
			for ly in [-0.060, -0.084]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.009
				s.height = 0.018
				stud.mesh = s
				stud.position = Vector3(0.0, ly, -0.126)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Anime Cheek Cross-Scar", "Forehead Mystic Scar":
			var bar := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.054, 0.010, 0.012)
			bar.mesh = b
			bar.position = Vector3(-0.048, -0.020, -0.124) if feat.contains("Cheek") else Vector3(0.0, 0.062, -0.118)
			bar.rotation_degrees.z = 32.0
			bar.material_override = scar_mat
			facial_feature_root.add_child(bar)
		"Royal Tribal Paint Marks", "Glowing Rune Cheek Sigil":
			for cx in [-0.068, 0.068]:
				var mark := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.036, 0.011, 0.012)
				mark.mesh = b
				mark.position = Vector3(cx, -0.022, -0.120)
				mark.material_override = rune_mat if feat.contains("Rune") else metal_mat
				facial_feature_root.add_child(mark)
		"Under-Eye Shadow Liner":
			for ex in [-0.046, 0.046]:
				var liner := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.042, 0.009, 0.012)
				liner.mesh = b
				liner.position = Vector3(ex, -0.010, -0.122)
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
			bm.top_radius = 0.24 if gear_name.contains("Tricorne") else 0.21
			bm.bottom_radius = 0.24 if gear_name.contains("Tricorne") else 0.21
			bm.height = 0.022
			brim.mesh = bm
			brim.material_override = coat_mat
			headgear_root.add_child(brim)
			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.132
			cm.bottom_radius = 0.126
			cm.height = 0.13 if gear_name.contains("Tricorne") else 0.21
			crown.mesh = cm
			crown.position.y = 0.09
			crown.material_override = coat_mat
			headgear_root.add_child(crown)
		"Tribal Fila / Cap":
			var cap := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.135
			cm.bottom_radius = 0.148
			cm.height = 0.115
			cap.mesh = cm
			cap.position.y = 0.04
			cap.rotation_degrees.z = -12.0
			cap.material_override = accent_mat
			headgear_root.add_child(cap)
		"Brass Steam Goggles":
			for gx in [-0.048, 0.048]:
				var lens := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.032
				lm.bottom_radius = 0.032
				lm.height = 0.028
				lens.mesh = lm
				lens.position = Vector3(gx, -0.058, -0.132)
				lens.rotation_degrees.x = 90.0
				lens.material_override = accent_mat
				headgear_root.add_child(lens)
		"Mystic Cowl":
			var cowl := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.168
			hm.height = 0.31
			cowl.mesh = hm
			cowl.position = Vector3(0.0, -0.065, 0.035)
			cowl.material_override = coat_mat
			headgear_root.add_child(cowl)
		"Silver Circlet":
			var circ := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.126
			tm.outer_radius = 0.144
			circ.mesh = tm
			circ.position.y = -0.045
			circ.material_override = accent_mat
			headgear_root.add_child(circ)
		"Hunter Mask":
			var mask := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(0.165, 0.088, 0.088)
			mask.mesh = mb
			mask.position = Vector3(0.0, -0.165, -0.105)
			mask.material_override = coat_mat
			headgear_root.add_child(mask)

func _find_node_by_name_recursive(node: Node, target_name: String) -> Node:
	return NodeUtils.find_node_by_name_recursive(node, target_name)

func _find_node_by_name_any(node: Node, names: Array[String]) -> Node:
	return NodeUtils.find_node_by_name_any(node, names)

func _collect_meshes_recursive_node(node: Node, out: Array[MeshInstance3D]) -> void:
	NodeUtils.collect_meshes_recursive(node, out)

func _update_equipped_weapon_shot_flex(draw_amount: float, is_firing: bool) -> void:
	if _equipped_weapon_glb == null or not is_instance_valid(_equipped_weapon_glb):
		return
	var d := clampf(draw_amount, 0.0, 1.0)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes_recursive_node(_equipped_weapon_glb, meshes)
	for mi in meshes:
		if mi.mesh != null:
			var bs_draw := mi.find_blend_shape_by_name(&"draw_string")
			if bs_draw >= 0:
				mi.set_blend_shape_value(bs_draw, d)
			var bs_cocked := mi.find_blend_shape_by_name(&"string_cocked")
			if bs_cocked >= 0:
				mi.set_blend_shape_value(bs_cocked, 0.0 if is_firing else d)
	var limb_upper := _find_node_by_name_any(_equipped_weapon_glb, ["Limb_Upper", "Limb_-1", "bow_limb_upper"]) as Node3D
	if limb_upper != null:
		limb_upper.rotation.x = lerpf(0.0, -0.22, d)
	var limb_lower := _find_node_by_name_any(_equipped_weapon_glb, ["Limb_Lower", "Limb_1", "bow_limb_lower"]) as Node3D
	if limb_lower != null:
		limb_lower.rotation.x = lerpf(0.0, 0.22, d)
	var bowstring := _find_node_by_name_any(_equipped_weapon_glb, ["Bowstring", "bow_string"]) as Node3D
	if bowstring != null:
		bowstring.position.z = lerpf(0.0, 0.28, d)
	var prod_l := _find_node_by_name_any(_equipped_weapon_glb, ["Steel_Prod", "crossbow_prod_L"]) as Node3D
	if prod_l != null:
		prod_l.rotation.y = lerpf(0.0, 0.14, d)
	var prod_r := _find_node_by_name_any(_equipped_weapon_glb, ["crossbow_prod_R"]) as Node3D
	if prod_r != null:
		prod_r.rotation.y = lerpf(0.0, -0.14, d)
	var bolt := _find_node_by_name_any(_equipped_weapon_glb, ["Loaded_Bolt"]) as Node3D
	if bolt != null:
		bolt.visible = not is_firing
		bolt.position.z = lerpf(0.0, 0.22, d)

func _equip_glb_in_weapon_joint(asset_id: String, rarity: int = 0) -> bool:
	if weapon_joint == null or asset_id.is_empty():
		return false
	var spec: Dictionary = Asset3DSpecRegistry.get_asset(asset_id)
	var glb_path: String = String(spec.get("glb_path", ""))
	if glb_path.is_empty() and not Model3DLoader.THIRD_PARTY_ASSET_OVERRIDES.has(asset_id) and not Model3DLoader.STUDIO_WEAPON_FALLBACKS.has(asset_id):
		return false
	var glb_node: Node3D = Model3DLoader.load_weapon_asset(asset_id, rarity)
	if glb_node == null:
		return false
	_equipped_weapon_glb = glb_node
	weapon_joint.add_child(glb_node)
	var grip_socket := _find_node_by_name_recursive(glb_node, "Grip_Socket") as Node3D
	if grip_socket != null:
		var rel_xf := Transform3D.IDENTITY
		var cur: Node = grip_socket
		while cur != null and cur != glb_node:
			if cur is Node3D:
				rel_xf = (cur as Node3D).transform * rel_xf
			cur = cur.get_parent()
		glb_node.position = -(glb_node.basis * rel_xf.origin)
	return true

func refresh_weapon_visual() -> void:
	if combat == null:
		return
	# Switching slots/weapons cancels any in-flight melee impact check.
	if melee_impact_pending:
		melee_impact_pending = false
		_melee_swing_seq += 1
	if _equipped_weapon_glb != null and is_instance_valid(_equipped_weapon_glb):
		if _equipped_weapon_glb.get_parent():
			_equipped_weapon_glb.get_parent().remove_child(_equipped_weapon_glb)
		_equipped_weapon_glb.queue_free()
		_equipped_weapon_glb = null
	var use_ext_rig := (humanoid_rig != null and humanoid_rig.is_external_model_loaded())
	if use_ext_rig:
		if weapon_mesh != null:
			weapon_mesh.visible = false
		humanoid_rig.refresh_weapon_visual(combat)
		if torso_mesh and coat_mesh and left_arm and right_arm:
			torso_mesh.visible = false
			coat_mesh.visible = false
			left_arm.visible = false
			right_arm.visible = false
		return
	if weapon_mesh == null:
		return
	if combat.active_slot == 2 and combat.has_any_weapon():
		var w := combat.get_equipped_weapon()
		var weapon_name := String(w["name"])
		var rarity := combat.get_equipped_weapon_rarity()
		var asset_id := Asset3DSpecRegistry.find_asset_id_by_source_name(weapon_name)
		if asset_id.is_empty() and combat.equipped_owned_weapon_pos >= 0 and combat.equipped_owned_weapon_pos < combat.owned_weapons.size():
			var entry: Dictionary = combat.owned_weapons[combat.equipped_owned_weapon_pos]
			asset_id = "wpn_%02d" % clampi(int(entry.get("index", 0)) + 1, 1, 54)
		if _equip_glb_in_weapon_joint(asset_id, rarity):
			weapon_mesh.visible = false
		else:
			weapon_mesh.visible = true
			var profile := String(w.get("profile", "FORGED_STEEL_BLADE"))
			var weapon_type := String(w["type"])
			var dimensions := CombatMotionProfiles.get_weapon_dimensions(weapon_name, weapon_type)
			var weapon_box := BoxMesh.new()
			weapon_box.size = dimensions
			weapon_mesh.mesh = weapon_box
			weapon_mesh.position = Vector3(0.0, 0.0, -dimensions.z * 0.5 - 0.12)
			weapon_mesh.material_override = GameCatalog.build_pbr_material(profile, rarity)
	elif combat.active_slot == 3 and combat.has_any_hook():
		var hook_type := 0
		if combat.equipped_owned_hook_pos >= 0 and combat.equipped_owned_hook_pos < combat.owned_hooks.size():
			hook_type = int(combat.owned_hooks[combat.equipped_owned_hook_pos])
		var hook_id := "hook_%02d" % clampi(hook_type + 1, 1, 5)
		if _equip_glb_in_weapon_joint(hook_id, 0):
			weapon_mesh.visible = false
		else:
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
		if _equip_glb_in_weapon_joint("wpn_42", GameCatalog.LootRarity.EPIC):
			weapon_mesh.visible = false
		else:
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
		_restore_pre_haki_materials()
		for coat_part in [torso_mesh, chest_relief_mesh, collar_mesh, lapels_mesh, coat_mesh, left_arm, right_arm, left_forearm, right_forearm]:
			if coat_part:
				coat_part.material_override = coat_mat
		if lapels_mesh and _resolve_attire_archetype() in ["agbada", "isiagu", "haori"]:
			lapels_mesh.material_override = _make_anime_mat(_base_accent_color, 0.40, 0.5, 0.40)
		_rebuild_modular_armor(armored)
		refresh_pathway_evolution_visuals(true)
		if humanoid_rig != null:
			humanoid_rig.refresh_armor_tint(combat, aura_haki)
		if aura_haki and aura_haki.armament_active:
			_refresh_armament_aura_visual(aura_haki.armament_stage)

func _rebuild_modular_armor(armored: bool) -> void:
	for node in _modular_armor_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_modular_armor_nodes.clear()
	if not armored or combat == null or combat.equipped_armor.is_empty():
		return
	var arm_name := String(combat.equipped_armor.get("name", ""))
	var armor_idx := 0
	for i in range(GameCatalog.ARMORS.size()):
		if String(GameCatalog.ARMORS[i].get("name", "")) == arm_name:
			armor_idx = i
			break
	var arm_id := "arm_%02d" % clampi(armor_idx + 1, 1, 14)
	var spec := Asset3DSpecRegistry.get_asset(arm_id)
	if spec.is_empty():
		return
	var zones := Model3DLoader._build_material_zones(spec)
	var pri_mat: Material = zones.get("primary") as Material
	var trim_mat: Material = zones.get("trim") as Material
	var em_mat: Material = zones.get("emissive") as Material
	var is_exotic := armor_idx >= 11 or String(spec.get("subcategory", "")) == "Steampunk"

	var is_female := (body_type == "female")
	var shoulder_x := 0.85 if is_female else 1.0
	var waist_x := 0.86 if is_female else 1.0
	var hip_x := 0.94 if is_female else 1.0

	if torso_mesh != null:
		var plate := MeshInstance3D.new()
		plate.name = "ModularArmor_Breastplate"
		var p_rings: Array = []
		if is_female:
			p_rings = [
				_superellipse_ring(-0.10, 0.165 * waist_x, 0.118, 2.4, 14, 0.008),
				_superellipse_ring(0.02, 0.196 * 0.92, 0.152, 2.5, 14, 0.022),
				_superellipse_ring(0.11, 0.175 * shoulder_x, 0.128, 2.4, 14, 0.010)
			]
		else:
			p_rings = [
				_superellipse_ring(-0.10, 0.165, 0.135, 2.5, 14),
				_superellipse_ring(0.02, 0.188, 0.150, 2.5, 14),
				_superellipse_ring(0.11, 0.175, 0.138, 2.4, 14)
			]
		plate.mesh = _build_indexed_loft_mesh(p_rings, true, true)
		plate.position = Vector3(0.0, -0.02, -0.012 if is_female else -0.015)
		plate.material_override = pri_mat
		torso_mesh.add_child(plate)
		_modular_armor_nodes.append(plate)

		var gorget := MeshInstance3D.new()
		gorget.name = "ModularArmor_Gorget"
		var g_rings := [
			_superellipse_ring(-0.025, 0.125 * shoulder_x, 0.115 * shoulder_x, 2.2, 12),
			_superellipse_ring(0.025, 0.105 * shoulder_x, 0.100 * shoulder_x, 2.2, 12)
		]
		gorget.mesh = _build_indexed_loft_mesh(g_rings, true, true)
		gorget.position = Vector3(0.0, 0.22, -0.010)
		gorget.material_override = em_mat if is_exotic else trim_mat
		torso_mesh.add_child(gorget)
		_modular_armor_nodes.append(gorget)

	for pair in [[left_shoulder, -1.0, "L"], [right_shoulder, 1.0, "R"]]:
		var sh := pair[0] as Node3D
		var sgn := float(pair[1])
		var tag := String(pair[2])
		if sh != null:
			var pauldron := MeshInstance3D.new()
			pauldron.name = "ModularArmor_Pauldron_%s" % tag
			pauldron.mesh = _build_mantle_pauldron_mesh(0.16 * shoulder_x, 0.08 * shoulder_x, 0.20 * shoulder_x)
			pauldron.position = Vector3(sgn * (0.014 if is_female else 0.02), 0.026 if is_female else 0.03, 0.0)
			pauldron.rotation_degrees.z = -sgn * 14.0
			pauldron.material_override = pri_mat
			sh.add_child(pauldron)
			_modular_armor_nodes.append(pauldron)

	for lpair in [[left_leg, "L"], [right_leg, "R"]]:
		var leg := lpair[0] as Node3D
		var ltag := String(lpair[1])
		if leg != null:
			var greave := MeshInstance3D.new()
			greave.name = "ModularArmor_Greave_%s" % ltag
			var gr_rings := [
				_superellipse_ring(-0.16, 0.068 * hip_x, 0.072 * hip_x, 2.3, 10),
				_superellipse_ring(0.0, 0.078 * hip_x, 0.082 * hip_x, 2.4, 10),
				_superellipse_ring(0.14, 0.084 * hip_x, 0.088 * hip_x, 2.4, 10)
			]
			greave.mesh = _build_indexed_loft_mesh(gr_rings, true, true)
			greave.position = Vector3(0.0, -0.36, -0.008)
			greave.material_override = pri_mat
			leg.add_child(greave)
			_modular_armor_nodes.append(greave)

			var knee := MeshInstance3D.new()
			knee.name = "ModularArmor_KneeCop_%s" % ltag
			knee.mesh = _build_mantle_pauldron_mesh(0.095 * hip_x, 0.052 * hip_x, 0.11 * hip_x)
			knee.position = Vector3(0.0, -0.20, -0.055 * hip_x)
			knee.material_override = trim_mat
			leg.add_child(knee)
			_modular_armor_nodes.append(knee)

func _on_pathway_awakened(_pathway_name: String, _seq_rank: int) -> void:
	refresh_pathway_evolution_visuals(true)

func _on_progression_stats_changed() -> void:
	refresh_pathway_evolution_visuals(false)

func _on_skill_tree_changed() -> void:
	refresh_pathway_evolution_visuals(false)

func _get_pathway_evolution_palette(pathway_name: String) -> Dictionary:
	if PATHWAY_EVOLUTION_PALETTES.has(pathway_name):
		return PATHWAY_EVOLUTION_PALETTES[pathway_name]
	var h: int = absi(pathway_name.hash())
	var hue := float(h % 360) / 360.0
	var em := Color.from_hsv(hue, 0.72, 0.96)
	return {"primary": em.darkened(0.68), "accent": Color(0.78, 0.61, 0.24), "emissive": em}

func get_evolution_mastery_ratio() -> float:
	if skill_tree != null:
		return clampf(float(skill_tree.unlocked_nodes.size()) / float(maxi(1, SkillTreeSystem.NODES.size())), 0.0, 1.0)
	return _evo_mastery_ratio

func get_evolution_vfx_tier() -> int:
	var s_rank := progression.sequence_rank if progression != null else _evo_seq_rank
	var mastery := get_evolution_mastery_ratio()
	if aura_haki != null:
		return aura_haki.get_evolution_vfx_tier(s_rank, mastery)
	if s_rank <= 3 or mastery >= 0.85:
		return 3
	if s_rank <= 6 or mastery >= 0.55:
		return 2
	if s_rank <= 9 or mastery >= 0.25:
		return 1
	return 0

func get_active_pathway_vfx_colors() -> Dictionary:
	var p_name := progression.pathway if progression != null else _evo_pathway_name
	var pal := _get_pathway_evolution_palette(p_name)
	var s_rank := progression.sequence_rank if progression != null else _evo_seq_rank
	var seq_factor := clampf(float(10 - clampi(s_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var emissive_col: Color = pal.get("emissive", Color(0.784, 0.608, 0.235)) as Color
	var accent_col: Color = pal.get("accent", Color(0.784, 0.608, 0.235)) as Color
	var primary_col: Color = pal.get("primary", Color(0.16, 0.19, 0.26)) as Color
	if p_name == "Unawakened Mortal":
		emissive_col = Color(0.784, 0.608, 0.235)
	var core_col := Color(0.918, 0.878, 0.800).lerp(emissive_col, 0.22 + seq_factor * 0.35)
	return {
		"primary": primary_col,
		"accent": accent_col,
		"emissive": emissive_col,
		"core": core_col
	}

func refresh_pathway_evolution_visuals(force: bool = false) -> void:
	_get_ability_aura_ctrl().refresh_pathway_evolution_visuals(force)

func _restore_pre_haki_materials() -> void:
	_get_ability_aura_ctrl().restore_pre_haki_materials()

func _make_glow_mat(col: Color, energy: float, alpha: float = 1.0) -> StandardMaterial3D:
	return _get_ability_aura_ctrl().make_glow_mat(col, energy, alpha)

func apply_pathway_evolution_visuals(pathway_name: String, seq_rank: int, mastery_ratio: float = 0.0) -> void:
	_get_ability_aura_ctrl().apply_pathway_evolution_visuals(pathway_name, seq_rank, mastery_ratio)

func _exit_tree() -> void:
	if lock_on_reticle != null and is_instance_valid(lock_on_reticle):
		lock_on_reticle.queue_free()
	lock_on_reticle = null


func trigger_local_hitstop(duration: float = 0.045) -> void:
	if reduced_motion:
		return
	_hitstop_timer = maxf(_hitstop_timer, clampf(duration, 0.0, 0.12))


func _spawn_combat_popup(world_pos: Vector3, text: String, color: Color, is_crit: bool = false) -> void:
	if not is_inside_tree():
		return
	var popup_parent: Node = world if (world != null and is_instance_valid(world) and world.is_inside_tree()) else get_parent()
	if popup_parent == null or not is_instance_valid(popup_parent):
		return
	CombatJuiceVFX.spawn_damage_popup(popup_parent, world_pos, text, color, is_crit)


func _sync_lock_on_reticle(delta: float) -> void:
	if locked_target != null and is_instance_valid(locked_target) and locked_target.hp > 0.0:
		if lock_on_reticle == null or not is_instance_valid(lock_on_reticle):
			lock_on_reticle = CombatJuiceVFX.create_lock_on_reticle()
			var reticle_parent: Node = world if (world != null and is_instance_valid(world) and world.is_inside_tree()) else get_parent()
			if reticle_parent != null and is_instance_valid(reticle_parent):
				reticle_parent.add_child(lock_on_reticle)
			else:
				add_child(lock_on_reticle)
		CombatJuiceVFX.update_lock_on_reticle(lock_on_reticle, locked_target, delta)
	elif lock_on_reticle != null and is_instance_valid(lock_on_reticle):
		CombatJuiceVFX.update_lock_on_reticle(lock_on_reticle, null, delta)


func _open_workshop_tab_safe(tab_name: String) -> bool:
	var hud_n: Node = get_parent().get_node_or_null("HUD") if get_parent() != null else null
	if hud_n == null or not is_instance_valid(hud_n):
		return false
	if hud_n.has_method("open_workshop_tab"):
		hud_n.call("open_workshop_tab", tab_name)
		return true
	if hud_n.has_method("toggle_crafting_panel"):
		hud_n.call("toggle_crafting_panel")
		return true
	return false


func _process(delta: float) -> void:
	if delta > 0.0:
		_sync_lock_on_reticle(delta)
	if evolution_visual_root == null or delta <= 0.0:
		return
	var speed_scale := 0.25 if reduced_motion else 1.0
	_evo_anim_time += delta * speed_scale
	if reduced_motion != _last_reduced_motion_aura:
		_last_reduced_motion_aura = reduced_motion
		if aura_haki != null:
			_refresh_observation_aura_visual()

	if _grapple_launch_timer > 0.0:
		_grapple_launch_timer = maxf(0.0, _grapple_launch_timer - delta)
	if _grapple_recoil_timer > 0.0:
		_grapple_recoil_timer = maxf(0.0, _grapple_recoil_timer - delta)
		if not is_grappling:
			_update_grapple_recoil_mesh()

	var cuff_y := -0.49 * (0.97 if body_type == "female" else 1.0)
	var cuff_scale := Vector3(0.86, 1.0, 0.86) if body_type == "female" else Vector3.ONE
	if _evo_cuff_left != null and is_instance_valid(_evo_cuff_left) and left_shoulder != null and is_instance_valid(left_shoulder):
		_evo_cuff_left.transform = left_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))
	if _evo_cuff_right != null and is_instance_valid(_evo_cuff_right) and right_shoulder != null and is_instance_valid(right_shoulder):
		_evo_cuff_right.transform = right_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))

	for i in range(_evo_motes.size()):
		var mote := _evo_motes[i]
		if is_instance_valid(mote):
			var phase := _evo_anim_time * 1.85 + float(i) * PI
			mote.position = Vector3(cos(phase) * 0.48, 1.24 + sin(phase * 1.6) * 0.14, sin(phase) * 0.42)

	if _evo_dorsal_crest != null and is_instance_valid(_evo_dorsal_crest):
		_evo_dorsal_crest.position.y = 1.34 + sin(_evo_anim_time * 2.2) * 0.035
		_evo_dorsal_crest.rotation.z = sin(_evo_anim_time * 1.1) * 0.08

	if _evo_halo_group != null and is_instance_valid(_evo_halo_group):
		if head_joint != null and is_instance_valid(head_joint):
			_evo_halo_group.position = head_joint.position + Vector3(0.0, 0.08, 0.16)
		for i in range(_evo_halo_rings.size()):
			var ring := _evo_halo_rings[i]
			if is_instance_valid(ring):
				ring.rotation.z += delta * speed_scale * (0.95 if i % 2 == 0 else -0.65)

	for i in range(_evo_orbit_rings.size()):
		var orbit := _evo_orbit_rings[i]
		if is_instance_valid(orbit):
			orbit.rotation.y += delta * speed_scale * (1.35 if i % 2 == 0 else -1.10)

	if _observation_aura_root != null and is_instance_valid(_observation_aura_root) and _observation_aura_root.visible:
		if _observation_wave_ring != null and is_instance_valid(_observation_wave_ring):
			var pulse := 1.0 + sin(_evo_anim_time * 3.1) * (0.04 if reduced_motion else 0.14)
			_observation_wave_ring.scale = Vector3(pulse, 1.0, pulse)
			_observation_wave_ring.rotation.y += delta * speed_scale * 1.65
			if _observation_wave_mat != null:
				var c_t := 0.5 + 0.5 * sin(_evo_anim_time * 2.5)
				var obs_c := Color(0.24, 0.88, 0.98).lerp(Color(0.62, 0.40, 0.98), c_t)
				_observation_wave_mat.albedo_color = Color(obs_c.r, obs_c.g, obs_c.b, 0.48 + 0.18 * c_t)
				_observation_wave_mat.emission = obs_c

	if _bow_draw_timer > 0.0:
		_bow_draw_timer = maxf(0.0, _bow_draw_timer - delta)

	var _wing_spread_now := is_flying or is_aim_gliding
	if humanoid_rig != null and humanoid_rig.has_method("update_race_trait_animations"):
		humanoid_rig.update_race_trait_animations(delta, _evo_anim_time, _wing_spread_now, reduced_motion)
	if not _dragon_wing_nodes.is_empty():
		var flap := sin(_evo_anim_time * 4.5) * (2.5 if reduced_motion else 8.0) if _wing_spread_now else 0.0
		for entry in _dragon_wing_nodes:
			var wnode: Node3D = entry.get("node") as Node3D
			var s_sign := float(entry.get("side", 1.0))
			if wnode != null and is_instance_valid(wnode):
				var target_rot := Vector3(
					14.0 if _wing_spread_now else 10.0,
					-s_sign * (12.0 if _wing_spread_now else 35.0) - s_sign * flap,
					s_sign * (22.0 if _wing_spread_now else 14.0) + s_sign * flap * 0.5
				)
				wnode.rotation_degrees = wnode.rotation_degrees.lerp(target_rot, clampf(delta * 8.0, 0.0, 1.0))

func toggle_combat_stance() -> String:
	if epic_fight_motion == null:
		return EpicFightMotionSystem.STANCE_EXPLORATION
	var next_stance := epic_fight_motion.toggle_combat_stance()
	status_message.emit("Combat Stance Engaged" if next_stance == EpicFightMotionSystem.STANCE_COMBAT else "Exploration Stance")
	return next_stance

func toggle_meditation() -> bool:
	if meditation_system == null:
		return false
	var now_meditating: bool = meditation_system.toggle_meditation()
	_update_meditation_aura_ring(0.0)
	if now_meditating:
		var seq_rank: int = progression.sequence_rank if progression != null else 9
		var avail_xp: int = progression.xp if progression != null else 0
		status_message.emit("Meditation Stance — %s" % meditation_system.format_cultivation_hud_line(seq_rank, avail_xp))
	else:
		status_message.emit("Meditation paused (%s)." % meditation_system.format_timer())
	return now_meditating

func _ensure_meditation_aura_ring() -> void:
	if _meditation_aura_ring != null and is_instance_valid(_meditation_aura_ring):
		return
	var ring := MeshInstance3D.new()
	ring.name = "MeditationAuraRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.84
	torus.rings = 18
	torus.ring_segments = 12
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.88, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.82, 1.0)
	mat.emission_energy_multiplier = 1.65
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.visible = false
	add_child(ring)
	_meditation_aura_ring = ring

func _update_meditation_aura_ring(delta: float) -> void:
	var active: bool = meditation_system != null and meditation_system.is_meditating
	if not active:
		if _meditation_aura_ring != null and is_instance_valid(_meditation_aura_ring):
			_meditation_aura_ring.visible = false
		return
	_ensure_meditation_aura_ring()
	if _meditation_aura_ring != null and is_instance_valid(_meditation_aura_ring):
		_meditation_aura_ring.visible = true
		var pulse: float = 1.0 + 0.06 * sin(meditation_system.aura_pulse_phase)
		_meditation_aura_ring.scale = Vector3(pulse, 1.0, pulse)
		_meditation_aura_ring.rotate_y(delta * 0.65)

func _trigger_parry_stance() -> void:
	if combat == null:
		return
	# Parry immediately cancels trailing swing recovery for crisp defensive responsiveness.
	if melee_impact_pending:
		melee_impact_pending = false
		_melee_swing_seq += 1
	motion_active = false
	var bonus := skill_tree.get_parry_window_bonus() if skill_tree else 0.0
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "SYLVAN_ELF":
		bonus += 0.08 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0)
	var parry_res := combat.trigger_parry(bonus)
	if epic_fight_motion != null:
		epic_fight_motion.start_guard()
	if tutorial_system != null and tutorial_system.is_active():
		tutorial_system.record_timed_parry()
	if humanoid_anim:
		humanoid_anim.trigger_parry()
	if parry_res == "READY" and world != null and is_inside_tree():
		world.spawn_vfx_burst(global_position + Vector3(0.0, 1.15, 0.0) - transform.basis.z.normalized() * 0.45, Color(0.95, 0.80, 0.30, 0.65), 0.42)

func set_ui_blocking(blocked: bool) -> void:
	ui_blocking_input = blocked
	if blocked:
		_cam_look_accum = Vector2.ZERO
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if shift_lock_active else Input.MOUSE_MODE_VISIBLE)

func get_nearby_interactable() -> Dictionary:
	if active_mount != null and is_instance_valid(active_mount):
		return {"id": "mount_exit", "label": "Dismount %s" % active_mount.species_name.replace("_", " ")}
	if not active_vehicle.is_empty():
		return {"id": "vehicle_exit", "label": "Disembark %s" % active_vehicle["name"]}
	var candidates: Array[Dictionary] = []
	if world:
		for v in world.vehicles:
			var n: Node3D = v["node"]
			if is_instance_valid(n):
				var vd := global_position.distance_to(n.global_position)
				var board_range := 9.0 if String(v["type"]) == "ship" else 5.2
				if vd <= board_range:
					var verb := "Board Ship" if String(v["type"]) == "ship" else "Drive"
					candidates.append({"score": vd + 0.4, "data": {"id": "vehicle", "label": "%s (%s)" % [verb, v["name"]], "vehicle": v}})
		if world.has_method("get_shipwright_position"):
			var sw_pos: Vector3 = world.call("get_shipwright_position") as Vector3
			var sw_d := global_position.distance_to(sw_pos)
			if sw_d <= 4.5:
				candidates.append({"score": sw_d, "data": {"id": "shipwright", "label": "Summon Boat (Harbor Shipwright)"}})
	var fruit_sys_near: Node = _get_fruit_system()
	if fruit_sys_near != null and fruit_sys_near.has_method("find_nearest_pickup"):
		var pickup_n: Node3D = fruit_sys_near.call("find_nearest_pickup", global_position, 3.8) as Node3D
		if pickup_n != null and is_instance_valid(pickup_n):
			var fn: String = String(pickup_n.get_meta("fruit_name", "Mystic Fruit"))
			candidates.append({"score": global_position.distance_to(pickup_n.global_position) - 0.5, "data": {"id": "mystic_fruit", "label": "Harvest %s" % fn, "pickup": pickup_n}})
	if get_tree() != null:
		for node in get_tree().get_nodes_in_group("tamed_mounts"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				var md := global_position.distance_to(e.global_position)
				if md <= 5.0:
					candidates.append({"score": md, "data": {"id": "mount_ride", "label": "Ride %s" % e.species_name.replace("_", " "), "enemy": e}})
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				var ed := global_position.distance_to(e.global_position)
				if e.knocked_out_timer > 0.0 and e.tier != "Boss" and ed <= 5.2:
					candidates.append({"score": ed - 0.3, "data": {"id": "mount_tame", "label": "Tame %s (1 Moonlight Herb)" % e.species_name.replace("_", " "), "enemy": e}})
	if teleport_system:
		for g in teleport_system.waygates:
			var gd := global_position.distance_to(g["pos"])
			if gd <= 4.6:
				candidates.append({"score": gd + 0.15, "data": {"id": "waygate", "label": "Attune Waygate (%s)" % g["name"], "gate_id": g["id"]}})
	for st in INTERACT_STATIONS:
		var st_pos: Vector3 = st["pos"] as Vector3
		var horiz_dist := Vector2(global_position.x - st_pos.x, global_position.z - st_pos.z).length()
		if horiz_dist <= float(st["range"]) and absf(global_position.y - st_pos.y) <= 8.0:
			candidates.append({"score": horiz_dist, "data": st})
	if world:
		var near_bed: Dictionary = world.find_nearest_bed(global_position, 4.5) if world.has_method("find_nearest_bed") else world.find_nearest_placed_of_type(global_position, "bed", 4.5)
		if not near_bed.is_empty():
			var bpos: Vector3 = near_bed["pos"] as Vector3
			var bname: String = String(near_bed.get("name", "Camp Bed"))
			var bid_n: String = String(near_bed.get("id", "camp_bed"))
			candidates.append({"score": global_position.distance_to(bpos), "data": {"id": "camp_bed", "bed_id": bid_n, "label": "Sleep in %s & Set Respawn" % bname, "pos": bpos}})
		for npc in world.npcs:
			var nd := global_position.distance_to(npc["pos"])
			if nd <= 4.2:
				var npc_bias := -1.2 if nd <= 2.6 else 0.0
				candidates.append({"score": nd + npc_bias, "data": {"id": "npc", "label": "Talk to %s" % npc["name"], "npc_id": npc["id"], "pos": npc["pos"]}})
		var near_shrine: Dictionary = world.find_nearest_shrine(global_position, 5.2)
		if not near_shrine.is_empty():
			var sh_d := global_position.distance_to(near_shrine.get("pos", global_position) as Vector3) if near_shrine.has("pos") else 2.2
			candidates.append({"score": sh_d, "data": {"id": "shrine", "label": "Commune with %s" % near_shrine["label"]}})
		var near_ore := world.find_nearest_mineable(global_position, 4.5)
		if not near_ore.is_empty():
			var od := global_position.distance_to(near_ore.get("pos", global_position) as Vector3) if near_ore.has("pos") else 3.0
			candidates.append({"score": od + 0.5, "data": {"id": "mine_prop", "label": "Harvest %s (+%s)" % [near_ore["kind"], near_ore["material"]], "prop": near_ore}})
	if candidates.is_empty():
		return {}
	var best_entry: Dictionary = candidates[0]
	for cand in candidates:
		if float(cand["score"]) < float(best_entry["score"]):
			best_entry = cand
	return best_entry["data"] as Dictionary

func has_nearby_interactable() -> bool:
	if not get_nearby_interactable().is_empty():
		return true
	var jcs_near: Node = _get_job_crafting_system()
	if jcs_near != null and jcs_near.has_method("find_nearest_workstation"):
		var ws_near: Dictionary = jcs_near.call("find_nearest_workstation", global_position, 4.8) as Dictionary
		return not ws_near.is_empty()
	return false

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

func _mark_input_handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	# Allow PS5/Xbox Start/Back/Circle(B) to toggle/close menus even while UI is open
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		match event.button_index:
			JOY_BUTTON_START:
				controller_menu_requested.emit("stats")
				_mark_input_handled()
				return
			JOY_BUTTON_BACK:
				controller_menu_requested.emit("map")
				_mark_input_handled()
				return
			JOY_BUTTON_B:
				if ui_blocking_input:
					controller_menu_requested.emit("close")
					_mark_input_handled()
					return

	if ui_blocking_input:
		return

	if event is InputEventMouseMotion and (Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		_cam_look_accum += event.relative

	if event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			if event.button_index == MOUSE_BUTTON_RIGHT and not shift_lock_active:
				return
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
	if event is InputEventJoypadButton and event.pressed and not event.is_echo():
		_handle_pad_button_pressed(int(event.button_index))
		_mark_input_handled()

	if event is InputEventKey and event.pressed and not event.echo:
		var handled := true
		match event.keycode:
			KEY_1:
				if event.shift_pressed:
					cast_fruit_skill(0)
				elif combat:
					combat.select_hotbar_slot(1, progression)
			KEY_2:
				if event.shift_pressed:
					cast_fruit_skill(1)
				elif combat:
					combat.select_hotbar_slot(2, progression)
			KEY_3:
				if event.shift_pressed:
					cast_fruit_skill(2)
				elif combat:
					combat.select_hotbar_slot(3, progression)
			KEY_4:
				if combat: combat.select_hotbar_slot(4, progression)
			KEY_B:
				if event.shift_pressed:
					status_message.emit(toggle_build_mode())
				else:
					toggle_torch()
			KEY_BRACKETLEFT:
				if build_mode_active:
					cycle_build_tool(-1)
			KEY_BRACKETRIGHT:
				if build_mode_active:
					cycle_build_tool(1)
			KEY_E:
				if keyboard_preset == "minecraft" and not event.shift_pressed:
					handled = false
				elif has_nearby_interactable() or event.shift_pressed:
					_handle_interact()
				else:
					handled = false
			KEY_Q:
				_perform_blox_dash()
			KEY_Z:
				_trigger_blox_skill("Z")
			KEY_X:
				_trigger_blox_skill("X")
			KEY_C:
				if event.shift_pressed:
					_trigger_blox_skill("C")
				else:
					handled = false
			KEY_5:
				if combat and combat.select_hotbar_slot(5, progression):
					pass
				else:
					cast_fruit_skill(0)
			KEY_6:
				if combat and combat.select_hotbar_slot(6, progression):
					pass
				else:
					cast_fruit_skill(1)
			KEY_7:
				if combat and combat.select_hotbar_slot(7, progression):
					pass
				else:
					cast_fruit_skill(2)
			KEY_8:
				if combat and combat.select_hotbar_slot(8, progression):
					pass
				else:
					cast_fruit_skill(3)
			KEY_9:
				if combat and combat.select_hotbar_slot(9, progression):
					pass
				else:
					var hud_sg: Node = get_parent().get_node_or_null("HUD") if get_parent() != null else null
					if hud_sg != null and hud_sg.get("spyglass_inspector") != null:
						var sg_obj = hud_sg.get("spyglass_inspector")
						if sg_obj != null and sg_obj.has_method("toggle"):
							sg_obj.call("toggle", camera)
			KEY_V:
				if meditation_system != null and not event.shift_pressed:
					toggle_meditation()
				else:
					_trigger_racial_ability()
			KEY_F:
				_trigger_parry_stance()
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
				if event.shift_pressed:
					_toggle_observation_from_input()
				else:
					_toggle_armament_from_input()
			KEY_ALT:
				if shift_lock_enabled:
					shift_lock_active = not shift_lock_active
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if shift_lock_active else Input.MOUSE_MODE_VISIBLE)
					status_message.emit("Shift Lock: ON (Camera Locked)" if shift_lock_active else "Shift Lock: OFF (Free Cursor — press Left Alt to re-lock)")
			KEY_R:
				if event.shift_pressed:
					toggle_combat_stance()
				elif keyboard_preset == "minecraft" and has_nearby_interactable():
					_handle_interact()
				else:
					_try_lift_nearby_workstation()
			KEY_Y:
				_try_place_carried_workstation()
			_:
				handled = false
		if handled:
			_mark_input_handled()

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
			_toggle_armament_from_input()
		"haki_observation":
			_toggle_observation_from_input()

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
	return _get_camera_ctrl().find_aim_assist_target(max_dist, cone_deg)

func toggle_torch() -> void:
	torch_enabled = not torch_enabled
	torch_light.visible = torch_enabled
	if torch_enabled and story_system:
		story_system.unlock_achievement("torchbearer")
		story_system.set_stat_max("torch", 1, progression)
	status_message.emit("Handheld Torch: %s" % ("ON" if torch_enabled else "OFF"))

func trigger_camera_shake(strength: float, duration: float) -> void:
	_get_camera_ctrl().trigger_camera_shake(strength, duration)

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

func trigger_vr_action(action_name: String) -> void:
	if ui_blocking_input:
		return
	match action_name:
		"attack_primary":
			_primary_fire_or_grapple()
		"interact_use":
			if combat and combat.has_any_hook() and (combat.active_slot == 3 or is_grappling):
				_toggle_grapple()
			else:
				_handle_interact()
		"jump":
			_handle_jump_pressed()
		"dodge_parry":
			if is_aiming_or_parry_preferred():
				_trigger_parry_stance()
			else:
				_perform_blox_dash()

func is_aiming_or_parry_preferred() -> bool:
	return combat != null and combat.is_aiming_ads

func _toggle_armament_from_input() -> void:
	_get_ability_aura_ctrl().toggle_armament_from_input()

func _toggle_observation_from_input() -> void:
	_get_ability_aura_ctrl().toggle_observation_from_input()

func _refresh_eye_luminescence() -> void:
	_get_ability_aura_ctrl().refresh_eye_luminescence()

func _refresh_observation_aura_visual() -> void:
	_get_ability_aura_ctrl().refresh_observation_aura_visual()

func _refresh_armament_aura_visual(stage: int) -> void:
	_get_ability_aura_ctrl().refresh_armament_aura_visual(stage)

func trigger_fov_kick(degrees: float, duration: float = 0.25) -> void:
	_get_camera_ctrl().trigger_fov_kick(degrees, duration)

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
		_grapple_recoil_timer = 0.08
		_grapple_recoil_point = grapple_point
		velocity.y = maxf(velocity.y, 10.5)
	elif is_on_floor() or _coyote_timer > 0.0:
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		if is_crouching:
			var forward_dir := -camera.global_transform.basis.z.normalized()
			var bj_mult := skill_tree.get_bullet_jump_mult() if skill_tree else 1.0
			velocity = forward_dir * BULLET_JUMP_VELOCITY * bj_mult + Vector3(0, 6.5, 0)
			trigger_fov_kick(8.0, 0.28)
			if world != null and is_inside_tree():
				var brass_c := Color(0.784, 0.608, 0.235, 0.90)
				var violet_c := Color(0.620, 0.400, 0.980, 0.90)
				world.spawn_shockwave_ring(global_position + Vector3(0.0, 0.12, 0.0), brass_c, 1.8, 0.24, Vector3.UP, violet_c, 2.2)
				world.spawn_directional_sparks(global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP - forward_dir * 0.5, brass_c, violet_c, 4, 0.28, 7.0, false)
			status_message.emit("Bullet Jump!")
		else:
			velocity.y = JUMP_VELOCITY

func apply_weather_resource_regen(delta: float) -> void:
	if progression == null or ui_blocking_input or delta <= 0.0:
		return
	var stamina_rate: float = 22.0
	var spirit_rate: float = 3.0
	if weather_system != null:
		var arm_active: bool = aura_haki != null and aura_haki.armament_active
		stamina_rate *= weather_system.get_stamina_recovery_multiplier(torch_enabled, arm_active)
		spirit_rate *= weather_system.get_spirit_regen_multiplier()
	progression.stamina = minf(progression.max_stamina, progression.stamina + stamina_rate * delta)
	progression.spirituality = minf(progression.max_spirituality, progression.spirituality + spirit_rate * delta)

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
	if _attack_buffer_timer > 0.0:
		_attack_buffer_timer = maxf(0.0, _attack_buffer_timer - delta)
		if attack_cooldown <= 0.0 and not melee_impact_pending and not ui_blocking_input:
			_attack_buffer_timer = 0.0
			_perform_attack()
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
		apply_weather_resource_regen(delta)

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
		if humanoid_anim and humanoid_rig and humanoid_anim.is_ready():
			var in_preview := preview_camera != null and preview_camera.current
			var is_mounted_ui := (not active_vehicle.is_empty()) or (active_mount != null and is_instance_valid(active_mount))
			var vr_pose_ui: Dictionary = vr_xr_manager.get_vr_body_pose_targets() if (vr_xr_manager != null and vr_xr_manager.has_method("get_vr_body_pose_targets")) else {}
			humanoid_anim.enable_ik = not in_preview and is_on_floor() and not bool(vr_pose_ui.get("active", false))
			humanoid_anim.update(delta, {
				"vel_local": Vector3.ZERO,
				"max_speed": SPRINT_SPEED,
				"on_floor": true if in_preview else is_on_floor(),
				"is_flying": false,
				"is_swimming": false,
				"is_aim_gliding": false,
				"is_crouching": false,
				"is_aiming": false,
				"is_seated": is_mounted_ui,
				"is_grappling": false,
				"grapple_point": Vector3.ZERO,
				"look_yaw": 0.0,
				"look_pitch": 0.0,
				"vr_pose": vr_pose_ui,
				"owner_rid": get_rid(),
				"world": world
			})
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

	# Standard popular-game over-the-shoulder aiming (Hold RMB or L2) + motion-safe speed/grapple FOV kick
	var is_aiming := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or joy_aiming
	if combat:
		combat.is_aiming_ads = is_aiming
	apply_mouse_look_step(delta, is_aiming)
	var impulse_boost := 0.0
	if _fov_impulse_timer > 0.0:
		_fov_impulse_timer = maxf(0.0, _fov_impulse_timer - delta)
		impulse_boost = _fov_impulse_deg * (_fov_impulse_timer / maxf(_fov_impulse_duration, 0.01))
		if _fov_impulse_timer <= 0.0:
			_fov_impulse_deg = 0.0
	if is_grappling and not is_aiming and not reduced_motion:
		var grapple_vel_ratio := clampf(velocity.length() / 28.0, 0.0, 1.0)
		_grapple_fov_kick = lerpf(_grapple_fov_kick, lerpf(6.0, 10.0, grapple_vel_ratio), delta * 10.0)
	else:
		_grapple_fov_kick = move_toward(_grapple_fov_kick, 0.0, 40.0 * delta)
	var speed_fov_boost := 0.0
	if not reduced_motion and not is_aiming:
		var speed_ratio := clampf((velocity.length() - SPRINT_SPEED) / 18.0, 0.0, 1.0)
		speed_fov_boost = maxf(_grapple_fov_kick, maxf(impulse_boost, speed_ratio * 4.5))
	elif reduced_motion:
		_grapple_fov_kick = 0.0
		_fov_impulse_timer = 0.0
		_fov_impulse_deg = 0.0
	var target_fov := clampf(base_fov - 25.0, 40.0, 85.0) if is_aiming else clampf(base_fov + speed_fov_boost, 55.0, 120.0)
	_dialogue_cam_focus_blend = lerpf(_dialogue_cam_focus_blend, 1.0 if _dialogue_cam_focus_active else 0.0, clampf(delta * 6.5, 0.0, 1.0))
	if _dialogue_cam_focus_blend > 0.005 and not is_aiming:
		var dlg_zoom_weight := _dialogue_cam_focus_blend * (0.5 if reduced_motion else 1.0)
		target_fov = lerpf(target_fov, clampf(base_fov - 8.5, 48.0, 80.0), dlg_zoom_weight)
	if camera != null:
		camera.fov = lerpf(camera.fov, target_fov, delta * (12.0 if not is_grappling else 10.0))
	var target_arm_len := 0.0
	var target_arm_x := 0.0
	if camera_perspective == CameraPerspective.FIRST_PERSON:
		target_arm_len = 0.0
		target_arm_x = 0.0
	elif camera_perspective == CameraPerspective.THIRD_PERSON_FRONT:
		target_arm_len = clampf(camera_distance * 0.92, 2.4, 7.0)
		target_arm_x = 0.0
	else:
		target_arm_len = clampf(camera_distance * 0.52, 1.8, 3.6) if is_aiming else camera_distance
		var side_sign := 1.0 if camera_shoulder_offset >= 0.0 else -1.0
		target_arm_x = (camera_shoulder_offset + side_sign * 0.25) if is_aiming else camera_shoulder_offset
		if _dialogue_cam_focus_blend > 0.005 and not is_aiming:
			target_arm_len = lerpf(target_arm_len, clampf(camera_distance * 0.72, 2.2, 3.4), _dialogue_cam_focus_blend)
			target_arm_x = lerpf(target_arm_x, camera_shoulder_offset + side_sign * 0.32, _dialogue_cam_focus_blend)
	if spring_arm != null:
		var clamped_arm_x := target_arm_x
		if absf(target_arm_x) > 0.02 and is_inside_tree() and get_world_3d() != null and cam_pivot != null:
			var space_state := get_world_3d().direct_space_state
			if space_state != null:
				var ray_from := cam_pivot.global_position + Vector3(0.0, 0.2, 0.0)
				var side_dir := cam_pivot.global_transform.basis.x * signf(target_arm_x)
				var ray_to := ray_from + side_dir * (absf(target_arm_x) + 0.25)
				var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, [get_rid()])
				var hit: Dictionary = space_state.intersect_ray(q)
				if not hit.is_empty():
					var hit_pos: Vector3 = hit.get("position", ray_to) as Vector3
					var safe_dist := maxf(0.0, ray_from.distance_to(hit_pos) - 0.25)
					clamped_arm_x = signf(target_arm_x) * minf(absf(target_arm_x), safe_dist)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm_len, delta * 12.0)
		spring_arm.position.x = lerpf(spring_arm.position.x, clamped_arm_x, delta * 14.0)
	if _dialogue_cam_focus_active:
		var to_npc := _dialogue_cam_focus_pos - global_position
		to_npc.y = 0.0
		if to_npc.length_squared() > 0.04:
			var desired_yaw := atan2(-to_npc.x, -to_npc.z)
			rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 4.5, 0.0, 1.0))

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
	if _dialogue_cam_focus_active and input_vec.length() > 0.25:
		clear_dialogue_camera_focus()

	if vr_xr_manager != null and vr_xr_manager.is_vr_active:
		var vr_frame: Dictionary = vr_xr_manager.consume_vr_motion_frame()
		var vr_yaw: float = float(vr_frame.get("yaw_delta_rad", 0.0))
		if absf(vr_yaw) > 0.0001:
			rotate_y(vr_yaw)
		var vr_move: Vector2 = vr_frame.get("move_vec", Vector2.ZERO) as Vector2
		if vr_move.length() > 0.05:
			input_vec = vr_move.limit_length(1.0)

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
			var fruit_sys_phys: Node = _get_fruit_system()
			var riding_boat: bool = is_in_vehicle and String(active_vehicle["type"]) == "ship"
			var is_raining_now: bool = weather_system != null and weather_system.has_method("is_precipitating") and bool(weather_system.call("is_precipitating"))
			var sea_weak_now: bool = false
			var sink_spd: float = 0.0
			if fruit_sys_phys != null and fruit_sys_phys.has_method("update_water_weakness"):
				var terr_y: float = world.get_terrain_height(global_position.x, global_position.z)
				var wk_res: Dictionary = fruit_sys_phys.call("update_water_weakness", delta, global_position.y, terr_y, sea_y, riding_boat, is_raining_now, progression) as Dictionary
				sea_weak_now = bool(wk_res.get("weakened", false))
				sink_spd = float(wk_res.get("sink_speed", 0.0))
				if fruit_sys_phys.has_method("get_speed_multiplier"):
					move_speed *= float(fruit_sys_phys.call("get_speed_multiplier"))
				if fruit_sys_phys.has_method("get_form_regen_per_sec") and progression != null:
					var regen_ps: float = float(fruit_sys_phys.call("get_form_regen_per_sec"))
					if regen_ps > 0.0 and progression.hp < progression.max_hp:
						progression.hp = minf(progression.max_hp, progression.hp + regen_ps * delta)
			if riding_boat:
				global_position.y = lerpf(global_position.y, sea_y + 1.35, delta * 8.0)
				velocity.y = 0.0
			elif sea_weak_now:
				velocity.y = lerpf(velocity.y, -sink_spd, delta * 4.5)
			elif global_position.y < sea_y:
				velocity.y = lerpf(velocity.y, (sea_y - global_position.y) * 6.5, delta * 5.0)
			elif not is_on_floor():
				velocity.y -= GRAVITY * delta
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta

		if is_on_floor():
			aim_glide_timer = skill_tree.get_aim_glide_duration() if skill_tree else 2.6
			is_aim_gliding = false
			_coyote_timer = COYOTE_TIME_SEC
		else:
			_coyote_timer = maxf(0.0, _coyote_timer - delta)

		if Input.is_action_just_pressed("jump") and not is_in_vehicle:
			_jump_buffer_timer = JUMP_BUFFER_SEC
			_handle_jump_pressed()
		elif _jump_buffer_timer > 0.0 and not is_in_vehicle:
			_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
			if is_on_floor():
				_jump_buffer_timer = 0.0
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

		var air_drift: Vector3 = Vector3.ZERO
		if weather_system != null and not is_mounted_or_vehicle and not is_on_floor():
			air_drift = weather_system.get_wind_drift_vector(true, is_aim_gliding)

		var water_push: Vector3 = Vector3.ZERO
		if water_flow_system == null and get_parent() != null:
			var wf_node: Node = get_parent().get_node_or_null("WaterFlowSystem")
			if wf_node is WaterFlowSystem:
				water_flow_system = wf_node as WaterFlowSystem
		if water_flow_system != null and not is_flying:
			var flow_vel: Vector3 = water_flow_system.get_flow_velocity_at(global_position)
			if flow_vel.length_squared() > 0.0001:
				water_push = Vector3(flow_vel.x, 0.0, flow_vel.z) * 0.65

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
			if air_drift.length_squared() > 0.0001:
				velocity.x += air_drift.x * delta * 0.90
				velocity.z += air_drift.z * delta * 0.90
			_update_grapple_rope_mesh()
		else:
			is_grappling = false
			if _grapple_recoil_timer <= 0.0:
				if grapple_rope != null:
					grapple_rope.visible = false
				if _grapple_hook_head != null:
					_grapple_hook_head.visible = false
			var target_vx: float = (direction.x * move_speed if direction.length() > 0.05 else 0.0) + air_drift.x + water_push.x
			var target_vz: float = (direction.z * move_speed if direction.length() > 0.05 else 0.0) + air_drift.z + water_push.z
			var accel: float = 38.0 if direction.length() > 0.05 else (8.0 if not is_on_floor() else 26.0)
			velocity.x = move_toward(velocity.x, target_vx, accel * delta)
			velocity.z = move_toward(velocity.z, target_vz, accel * delta)

		move_and_slide()

	# Skeletal AnimationTree + Analytical 2-Bone Leg IK + Ground Raycasting + Look-At + Epic Fight Motion
	if epic_fight_motion != null and not ui_blocking_input:
		epic_fight_motion.tick(delta, motion_active or is_aiming or is_instance_valid(locked_target))
	if meditation_system != null and meditation_system.is_meditating:
		var move_speed_horiz := Vector2(velocity.x, velocity.z).length()
		if move_speed_horiz > 0.45 or is_flying or is_grappling or (not is_on_floor() and absf(velocity.y) > 0.5):
			if meditation_system.interrupt_on_combat_or_movement("movement"):
				status_message.emit("Meditation interrupted by movement (%s)." % meditation_system.format_timer())
		elif not ui_blocking_input:
			meditation_system.tick_meditation(delta)
	_update_meditation_aura_ring(delta)
	var is_meditation_seated: bool = meditation_system != null and meditation_system.is_meditating
	if humanoid_anim and humanoid_rig and humanoid_anim.is_ready():
		var vel_local := global_transform.basis.inverse() * velocity
		var look_pitch := cam_pivot.rotation.x if cam_pivot != null else 0.0
		var yaw_delta := wrapf(rotation.y - _prev_char_yaw, -PI, PI)
		_prev_char_yaw = rotation.y
		var target_look_yaw := clampf(yaw_delta * 6.0, -0.55, 0.55)
		if is_instance_valid(locked_target):
			var to_lt := locked_target.global_position - global_position
			if to_lt.length_squared() > 0.04:
				target_look_yaw = clampf(wrapf(atan2(-to_lt.x, -to_lt.z) - rotation.y, -PI, PI), -0.85, 0.85)
		_look_yaw_smoothed = lerpf(_look_yaw_smoothed, target_look_yaw, clampf(delta * 10.0, 0.0, 1.0))
		var is_swimming_now := false
		if world != null and not is_in_vehicle and not is_riding_mount and not is_flying:
			var sea_probe := world.get_ocean_wave_height(global_position.x, global_position.z)
			is_swimming_now = (global_position.y < sea_probe - 0.15) and (world.get_terrain_height(global_position.x, global_position.z) < sea_probe - 0.35)
		var vr_pose_now: Dictionary = vr_xr_manager.get_vr_body_pose_targets() if (vr_xr_manager != null and vr_xr_manager.has_method("get_vr_body_pose_targets")) else {}
		humanoid_anim.enable_ik = is_on_floor() and not is_flying and not is_swimming_now and not is_mounted_or_vehicle and not is_meditation_seated and not bool(vr_pose_now.get("active", false))
		humanoid_anim.update(delta, {
			"vel_local": vel_local,
			"max_speed": SPRINT_SPEED,
			"on_floor": is_on_floor(),
			"is_flying": is_flying,
			"is_swimming": is_swimming_now,
			"is_aim_gliding": is_aim_gliding,
			"is_crouching": is_crouching,
			"is_aiming": is_aiming,
			"is_seated": is_mounted_or_vehicle or is_meditation_seated,
			"is_grappling": is_grappling,
			"grapple_point": grapple_point,
			"look_yaw": _look_yaw_smoothed,
			"look_pitch": look_pitch,
			"vr_pose": vr_pose_now,
			"owner_rid": get_rid(),
			"world": world
		})
	var shot_wtype := ""
	if combat != null and combat.active_slot == 2 and combat.has_any_weapon():
		shot_wtype = String(combat.get_equipped_weapon().get("type", ""))
	if shot_wtype in ["bow", "crossbow"]:
		var is_firing_shot := _bow_draw_timer > 0.0
		var draw_amt := 0.0 if is_firing_shot else (0.90 if is_aiming else (0.65 if shot_wtype == "crossbow" else 0.15))
		_update_equipped_weapon_shot_flex(draw_amt, is_firing_shot)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.35 and not is_mounted_or_vehicle:
		walk_cycle += delta * horiz_speed * 1.15
		var swing := sin(walk_cycle) * 0.55
		if left_hip and right_hip:
			left_hip.rotation = Vector3(swing, _idle_left_hip_rot.y, _idle_left_hip_rot.z)
			right_hip.rotation = Vector3(-swing, _idle_right_hip_rot.y, _idle_right_hip_rot.z)
		if left_shoulder and right_shoulder:
			left_shoulder.rotation = Vector3(-swing * 0.75, _idle_left_shoulder_rot.y, _idle_left_shoulder_rot.z)
			right_shoulder.rotation = Vector3(swing * 0.75, _idle_right_shoulder_rot.y, _idle_right_shoulder_rot.z)
	elif left_hip and right_hip and left_shoulder and right_shoulder and not motion_active:
		left_hip.rotation = left_hip.rotation.lerp(_idle_left_hip_rot, delta * 10.0)
		right_hip.rotation = right_hip.rotation.lerp(_idle_right_hip_rot, delta * 10.0)
		left_shoulder.rotation = left_shoulder.rotation.lerp(_idle_left_shoulder_rot, delta * 10.0)
		right_shoulder.rotation = right_shoulder.rotation.lerp(_idle_right_shoulder_rot, delta * 10.0)

	if cam_pivot != null:
		var bob_target := _cam_base_y
		if not reduced_motion and camera_bob_strength > 0.01 and horiz_speed > 0.35 and is_on_floor() and not is_mounted_or_vehicle:
			bob_target += sin(walk_cycle * 2.0) * 0.055 * camera_bob_strength
		cam_pivot.position.y = lerpf(cam_pivot.position.y, bob_target, delta * 12.0)

	# Keep boarded Ship / Steam-Car / Tamed Mount synced smoothly with player
	if is_in_vehicle and is_instance_valid(active_vehicle["node"]):
		var vnode: Node3D = active_vehicle["node"]
		if vnode is BoatController:
			var boat := vnode as BoatController
			var throttle: float = 0.0
			var steer: float = 0.0
			if not ui_blocking_input:
				throttle = clampf(-input_vec.y, -1.0, 1.0)
				steer = clampf(input_vec.x, -1.0, 1.0)
			var boost_pressed: bool = (not ui_blocking_input) and (Input.is_action_just_pressed("sprint") or Input.is_action_just_pressed("jump"))
			boat.step_sailing(delta, throttle, steer, boost_pressed, world)
			global_position = boat.global_position + Vector3(0.0, boat.get_deck_height_offset(), 0.0)
			rotation.y = boat.rotation.y
			var b_fwd := Vector3(-sin(boat.rotation.y), 0.0, -cos(boat.rotation.y))
			velocity = b_fwd * boat.current_speed
		else:
			var y_off := -0.85 if String(active_vehicle["type"]) == "ship" else 0.55
			vnode.global_position = global_position + Vector3(0, y_off, 0)
			vnode.rotation.y = rotation.y
	if is_riding_mount:
		active_mount.global_position = global_position - Vector3(0.0, 0.85, 0.0)
		active_mount.rotation.y = rotation.y

	if world:
		var wrapped_pos := world.wrap_globe_position(global_position)
		if wrapped_pos != global_position:
			global_position = wrapped_pos
		# Void safety: if terrain streaming lags behind (e.g. long sprints or fast travel), hold above ground
		if global_position.y < -40.0:
			global_position.y = maxf(world.get_terrain_height(global_position.x, global_position.z), world.get_ocean_wave_height(global_position.x, global_position.z)) + 3.0
			velocity.y = 0.0
		var cam_fwd3 := -camera.global_transform.basis.z if camera != null else -transform.basis.z
		world.update_chunks_around(global_position, Vector2(cam_fwd3.x, cam_fwd3.z), Vector2(velocity.x, velocity.z))
		_update_build_preview()
		var in_tutorial: bool = tutorial_system != null and tutorial_system.is_active()
		if not in_tutorial and global_position.distance_squared_to(_last_region_probe_pos) >= 0.5625:
			_last_region_probe_pos = global_position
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
						if new_region == "Tinkertown Clockwork District" and dialogue_system and not story_system.seen_cutscenes.has("tinkertown_arrival"):
							story_system.seen_cutscenes["tinkertown_arrival"] = true
							dialogue_system.play_cutscene("tinkertown_arrival")
				else:
					status_message.emit("Entered %s" % new_region)
				if story_system:
					story_system.record_biome_visit(new_region, progression)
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
	var vnode: Node3D = active_vehicle.get("node") as Node3D
	active_vehicle = {}
	if vnode is BoatController and is_instance_valid(vnode):
		var boat := vnode as BoatController
		boat.set_piloted(false)
		global_position = boat.get_safe_disembark_position(world)
	else:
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
		var jcs_near: Node = _get_job_crafting_system()
		if jcs_near != null and jcs_near.has_method("find_nearest_workstation"):
			var ws_near: Dictionary = jcs_near.call("find_nearest_workstation", global_position, 4.8) as Dictionary
			if not ws_near.is_empty():
				var hud_n: Node = get_parent().get_node_or_null("HUD") if get_parent() != null else null
				if hud_n != null and hud_n.has_method("open_crafting_panel"):
					hud_n.call("open_crafting_panel", String(ws_near.get("uid", "")))
				status_message.emit("Opened %s [E] — [R] Lift/Steal, [I] Close." % String(ws_near.get("name", "Workstation")))
				return
		status_message.emit("Walk closer to an NPC, Mount, Ore Vein, Bed, Ship, Car, Waygate, Shrine, or Craft Station [E / Square / X].")
		return
	var st_id := String(near["id"])
	match st_id:
		"mystic_fruit":
			var fsys_i: Node = _get_fruit_system()
			var pnode: Node3D = near.get("pickup", null) as Node3D
			if fsys_i != null and pnode != null and fsys_i.has_method("collect_pickup"):
				var cres: Dictionary = fsys_i.call("collect_pickup", pnode, true) as Dictionary
				if bool(cres.get("ok", false)):
					var fid_c: String = String(cres.get("fruit_id", ""))
					status_message.emit("Harvested %s!" % fid_c.replace("_", " ").capitalize())
		"npc":
			if dialogue_system and story_system and progression:
				var npc_id := String(near["npc_id"])
				if near.has("pos") and near["pos"] is Vector3:
					set_dialogue_camera_focus(near["pos"] as Vector3)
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
				elif npc_id == "npc_guildmaster_voss" or npc_id == "npc_guild_receptionist":
					var hud_g: Node = get_parent().get_node_or_null("HUD") if get_parent() != null else null
					if hud_g != null and hud_g.has_method("open_guild_panel"):
						hud_g.call("open_guild_panel", npc_id)
					else:
						interact_station_requested.emit(npc_id)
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
				if story_system and progression:
					story_system.notify("kill:" + mob.species_name, 1, progression)
					story_system.notify("tame", 1, progression)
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
			var bid_i: String = String(near.get("bed_id", "camp_bed"))
			if world != null and world.sleep_system != null:
				var sres: Dictionary = world.sleep_system.sleep_at_bed(bid_i, bpos, self, progression, world)
				status_message.emit(String(sres.get("message", "Rested at Bed! Respawn Point set & Insomnia cleared.")))
			else:
				respawn_position = bpos + Vector3(0.0, 1.5, 0.0)
				if progression != null:
					progression.hp = progression.max_hp
					progression.stamina = progression.max_stamina
					progression.spirituality = progression.max_spirituality
					progression.stats_changed.emit()
				if world != null:
					if SleepAndInsomniaSystem.is_night_or_dusk(world.time_of_day_sec):
						world.time_of_day_sec = SleepAndInsomniaSystem.DAWN_TIME_SEC
					world.spawn_vfx_burst(bpos + Vector3(0, 0.8, 0), Color(0.45, 1.0, 0.65, 0.9), 1.0)
				status_message.emit("Rested at Camp Bed! Full HP/Stamina/Spirit & Respawn Point set.")
		"mine_prop":
			harvest_nearest_resource()
		"shipwright":
			if world != null and world.has_method("summon_player_boat"):
				var lvl: int = int(progression.level) if progression != null else 1
				var gold: int = int(progression.gold_pounds) if progression != null else 0
				var chosen_tier: String = "skiff"
				for cand in ["galleon", "brigantine", "sloop", "skiff"]:
					if BoatController.is_tier_unlocked(cand, lvl, gold):
						chosen_tier = cand
						break
				var summoned: Node = world.call("summon_player_boat", chosen_tier, lvl, gold) as Node
				if summoned is BoatController:
					var sb := summoned as BoatController
					status_message.emit("Shipwright launched %s at the pier! Walk to the dock edge and press [E] to sail." % sb.display_name)
		"vehicle_exit":
			exit_active_vehicle()
		"vehicle":
			active_vehicle = near["vehicle"]
			var vnode: Node3D = active_vehicle["node"]
			var is_ship := String(active_vehicle["type"]) == "ship"
			if is_instance_valid(vnode):
				if vnode is BoatController:
					var boat := vnode as BoatController
					boat.set_piloted(true)
					global_position = boat.global_position + Vector3(0.0, boat.get_deck_height_offset(), 0.0)
					rotation.y = boat.rotation.y
				else:
					global_position = vnode.global_position + Vector3(0, 1.4, 0)
			if story_system:
				if is_ship:
					story_system.complete_side_mission("sm_harbor", progression)
					story_system.unlock_achievement("sea_captain")
					story_system.notify("ship", 1, progression)
				else:
					story_system.complete_side_mission("sm_steam_car", progression)
					story_system.unlock_achievement("road_baron")
					story_system.notify("steam_car", 1, progression)
			if is_ship:
				status_message.emit("Sailing %s! (W/S Sail, A/D Steer, Shift Wind Burst, E Disembark)" % active_vehicle["name"])
			else:
				status_message.emit("Driving %s! (Hold Shift for Turbo, Press E to disembark)" % active_vehicle["name"])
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
				if story_system and progression.pathway != "Unawakened Mortal":
					story_system.set_stat_max("shrine", 1, progression)
					story_system.unlock_achievement("fate_sealed")
					if was_unawakened and dialogue_system and not story_system.seen_cutscenes.has("awakening"):
						story_system.seen_cutscenes["awakening"] = true
						dialogue_system.play_cutscene("awakening")
		"smeltery_forge", "steampunk_mill", "culinary_hearth":
			var ws_tab := String(near.get("workshop_tab", "Smeltery"))
			var opened := _open_workshop_tab_safe(ws_tab)
			if not opened:
				interact_station_requested.emit(st_id)
			status_message.emit("Opened %s [%s]!" % [String(near.get("label", "Workshop")), ws_tab])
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
	var now_ms: int = Time.get_ticks_msec()
	if dash_cooldown > 0.0 or (_last_dash_ms > 0 and (now_ms - _last_dash_ms) < 250):
		return
	var dash_cost := skill_tree.get_dodge_stamina_cost() if skill_tree else 18.0
	if progression and progression.stamina < dash_cost:
		status_message.emit("Not enough Stamina to Dodge!")
		return
	if progression:
		progression.stamina -= dash_cost
	_last_dash_ms = now_ms
	dash_cooldown = 0.85
	dodge_iframe_timer = 0.35 # Epic Fight invincibility frames during dodge roll
	if melee_impact_pending:
		melee_impact_pending = false
		_melee_swing_seq += 1
	motion_active = false
	attack_cooldown = minf(attack_cooldown, 0.10)
	_attack_buffer_timer = 0.0
	_play_bark("dodge")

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
	var is_sprinting_dodge := Input.is_action_pressed("sprint") or _controller_sprint_toggle
	var dodge_speed := 19.5
	var dodge_label := "Dodge Roll [i-Frames]!"
	if epic_fight_motion != null:
		var ef_dodge := epic_fight_motion.perform_dodge(Vector3(input_vec.x, 0.0, input_vec.y), is_sprinting_dodge)
		dodge_iframe_timer = maxf(dodge_iframe_timer, float(ef_dodge.get("iframe_sec", 0.35)))
		if bool(ef_dodge.get("is_step_dodge", false)):
			dodge_speed = float(ef_dodge.get("speed", 15.5))
			dodge_label = "Step-Dodge [i-Frames]!"
	velocity = dodge_dir * dodge_speed + Vector3(0, 2.0, 0)
	if humanoid_anim:
		humanoid_anim.trigger_dodge()
	if world:
		world.spawn_vfx_burst(global_position + Vector3(0, 0.8, 0), Color(0.82, 0.92, 1.0, 0.55), 0.55)
	if is_inside_tree():
		var streak_parent: Node = world if (world != null and is_instance_valid(world) and world.is_inside_tree()) else get_parent()
		if streak_parent != null and is_instance_valid(streak_parent):
			CombatJuiceVFX.spawn_dodge_streak(streak_parent, global_position, dodge_dir)
	status_message.emit(dodge_label)
	if tutorial_system != null and tutorial_system.is_active():
		tutorial_system.record_dodge_roll()

func _trigger_blox_skill(key_name: String) -> void:
	_get_ability_aura_ctrl().trigger_blox_skill(key_name)
	if tutorial_system != null and tutorial_system.is_active():
		tutorial_system.record_active_skill_cast(key_name)

func _spawn_escalated_skill_vfx(key_name: String, radius: float, scale_mult: float, evo_tier: int, seq_factor: float) -> void:
	_get_ability_aura_ctrl().spawn_escalated_skill_vfx(key_name, radius, scale_mult, evo_tier, seq_factor)

func _toggle_grapple() -> void:
	if is_grappling:
		is_grappling = false
		_grapple_recoil_timer = 0.08
		_grapple_recoil_point = grapple_point
		return
	if combat == null or not combat.has_any_hook():
		status_message.emit("Acquire a Grappling Hook at the Merchant Shop [E] first!")
		return
	var spec := combat.get_equipped_hook_spec()
	var max_range := float(spec["range"]) * (skill_tree.get_grapple_range_mult() if skill_tree else 1.0)
	var hit := _raycast_from_camera(max_range)
	if not hit.is_empty():
		grapple_point = hit["position"] as Vector3
		var hit_normal: Vector3 = hit.get("normal", (global_position - grapple_point).normalized()) as Vector3
		grapple_length = clampf(global_position.distance_to(grapple_point) * 0.88, 4.0, max_range)
		is_grappling = true
		if tutorial_system != null and tutorial_system.is_active():
			tutorial_system.record_grapple_hook()
		_grapple_launch_timer = 0.04
		_grapple_recoil_timer = 0.0
		var hook_col: Color = spec.get("color", Color(0.784, 0.608, 0.235)) as Color
		var brass_core := Color(0.784, 0.608, 0.235).lerp(hook_col, 0.45)
		var astral_sheen := Color(0.620, 0.400, 0.980).lerp(hook_col, 0.30)
		if _grapple_core_mat != null:
			_grapple_core_mat.albedo_color = brass_core
			_grapple_core_mat.emission = brass_core
			_grapple_core_mat.emission_energy_multiplier = 1.65
			grapple_rope.material_override = _grapple_core_mat
		if _grapple_sheen_mat != null:
			_grapple_sheen_mat.albedo_color = Color(astral_sheen.r, astral_sheen.g, astral_sheen.b, 0.44)
			_grapple_sheen_mat.emission = astral_sheen
		if _grapple_hook_core_mat != null:
			_grapple_hook_core_mat.albedo_color = astral_sheen
			_grapple_hook_core_mat.emission = astral_sheen
		grapple_rope.visible = true
		if _grapple_hook_head != null:
			_grapple_hook_head.visible = true
		_update_grapple_rope_mesh()
		if world != null and is_inside_tree():
			world.spawn_directional_sparks(grapple_point, hit_normal, brass_core, astral_sheen, 8, 0.36, 8.5, true)
			world.spawn_shockwave_ring(grapple_point + hit_normal * 0.06, brass_core, 1.35, 0.22, hit_normal, astral_sheen, 2.2)
		pad_rumble(0.35, 0.45, 0.09)
		status_message.emit("Grappled with %s!" % spec["name"])
	else:
		status_message.emit("Aim at a spire/surface within %.0fm." % max_range)

func _get_grapple_anchor_origin() -> Vector3:
	return global_position + Vector3(0.0, 1.24, 0.0) + global_transform.basis.x * 0.26 - global_transform.basis.z * 0.16

func compute_grapple_wind_bow(rope_dir: Vector3, rope_dist: float) -> Vector3:
	if weather_system == null or rope_dist < 0.2:
		return Vector3.ZERO
	var wind: Vector3 = weather_system.get_wind_vector()
	var wind_mag: float = wind.length()
	if wind_mag < 0.2:
		return Vector3.ZERO
	var wind_perp: Vector3 = wind - rope_dir * wind.dot(rope_dir)
	if wind_perp.length_squared() < 0.0001:
		return Vector3.ZERO
	var bow_amp: float = clampf((wind_mag / 18.0) * minf(rope_dist * 0.015, 0.20), 0.0, 0.20)
	var flutter: float = 1.0
	if reduced_motion:
		bow_amp *= 0.35
	else:
		flutter = 1.0 + 0.16 * sin(_evo_anim_time * 7.5)
	return wind_perp.normalized() * bow_amp * flutter

func _update_grapple_rope_mesh() -> void:
	if not is_inside_tree() or grapple_rope == null:
		return
	var start := _get_grapple_anchor_origin()
	var vec := grapple_point - start
	var dist := vec.length()
	if dist < 0.1:
		return
	var dir := vec / dist
	var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var mid := (start + grapple_point) * 0.5
	var launch_t := clampf(_grapple_launch_timer / 0.04, 0.0, 1.0)
	if launch_t > 0.0:
		var side_vec := dir.cross(up_ref).normalized()
		mid += side_vec * sin(launch_t * TAU) * 0.16
	mid += compute_grapple_wind_bow(dir, dist)
	if grapple_rope.is_inside_tree():
		grapple_rope.global_position = mid
		if not mid.is_equal_approx(grapple_point):
			grapple_rope.look_at(grapple_point, up_ref)
	else:
		grapple_rope.look_at_from_position(mid, grapple_point, up_ref)
	grapple_rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var whip_scale := 1.0 + launch_t * 0.38
	grapple_rope.scale = Vector3(whip_scale, dist * (1.0 - launch_t * 0.18), whip_scale)
	if _grapple_hook_head != null:
		_grapple_hook_head.visible = true
		var head_pos := grapple_point - dir * (launch_t * 1.4)
		if _grapple_hook_head.is_inside_tree():
			_grapple_hook_head.global_position = head_pos
			var look_target := grapple_point + dir
			if not head_pos.is_equal_approx(look_target):
				_grapple_hook_head.look_at(look_target, up_ref)
		else:
			_grapple_hook_head.look_at_from_position(head_pos, grapple_point + dir, up_ref)
		_grapple_hook_head.scale = Vector3.ONE * (1.25 if launch_t > 0.0 else 1.0)

func _update_grapple_recoil_mesh() -> void:
	if not is_inside_tree() or grapple_rope == null:
		return
	var recoil_t := clampf(_grapple_recoil_timer / 0.08, 0.0, 1.0)
	if recoil_t <= 0.0:
		grapple_rope.visible = false
		if _grapple_hook_head != null:
			_grapple_hook_head.visible = false
		return
	var start := _get_grapple_anchor_origin()
	var tip := start.lerp(_grapple_recoil_point, recoil_t)
	var dist := start.distance_to(tip)
	if dist < 0.12:
		grapple_rope.visible = false
		if _grapple_hook_head != null:
			_grapple_hook_head.visible = false
		return
	var dir := (tip - start) / dist
	var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.96 else Vector3.UP
	grapple_rope.visible = true
	var rope_mid := (start + tip) * 0.5
	if grapple_rope.is_inside_tree():
		grapple_rope.global_position = rope_mid
		if not rope_mid.is_equal_approx(tip):
			grapple_rope.look_at(tip, up_ref)
	else:
		grapple_rope.look_at_from_position(rope_mid, tip, up_ref)
	grapple_rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	grapple_rope.scale = Vector3(0.75 * recoil_t, dist, 0.75 * recoil_t)
	if _grapple_hook_head != null:
		_grapple_hook_head.visible = true
		if _grapple_hook_head.is_inside_tree():
			_grapple_hook_head.global_position = tip
			var look_target := tip + dir
			if not tip.is_equal_approx(look_target):
				_grapple_hook_head.look_at(look_target, up_ref)
		else:
			_grapple_hook_head.look_at_from_position(tip, tip + dir, up_ref)
		_grapple_hook_head.scale = Vector3.ONE * lerpf(0.75, 1.15, recoil_t)

func _start_combat_motion(weapon_name: String, weapon_type: String) -> void:
	active_motion_profile = CombatMotionProfiles.get_profile(weapon_name, weapon_type)
	motion_duration = float(active_motion_profile.get("duration", 0.36))
	motion_elapsed = 0.0
	motion_active = true
	_slash_trail_emitted = false
	swing_anim_timer = motion_duration

func _emit_weapon_trail_arc() -> void:
	if world == null or not is_inside_tree():
		return
	var style := String(active_motion_profile.get("style", "blade"))
	if style in ["firearm", "pistol", "long_firearm", "heavy_firearm", "bow", "crossbow"]:
		return
	var forward := -transform.basis.z.normalized()
	var reach := float(active_motion_profile.get("reach", 1.0))
	var evo_tier := get_evolution_vfx_tier()
	var seq_rank := progression.sequence_rank if progression != null else 10
	var seq_factor := clampf(float(10 - clampi(seq_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var pal := get_active_pathway_vfx_colors()
	var core_col := Color(0.918, 0.878, 0.800)
	var trail_col := Color(0.784, 0.608, 0.235)
	if progression != null and progression.pathway != "Unawakened Mortal":
		trail_col = (pal.get("emissive", trail_col) as Color).lerp(trail_col, 0.25 if seq_factor > 0.2 else 0.5)
		core_col = core_col.lerp(pal.get("emissive", core_col) as Color, seq_factor * 0.35)
	if aura_haki != null and aura_haki.armament_active:
		trail_col = trail_col.lerp(aura_haki.get_armament_vfx_color(seq_rank), 0.72)

	var roll_deg := -22.0 if combo_step == 1 else (24.0 if combo_step == 2 else -8.0)
	var arc_rad := 2.35 if combo_step < 3 else 3.15
	var arc_radius := (1.55 + reach * 0.45) * (1.0 + seq_factor * 0.28 + float(evo_tier) * 0.08) * (1.25 if combo_step == 3 else 1.0)
	var arc_thick := 0.24 if combo_step < 3 else 0.36
	var hdr := (1.95 if combo_step < 3 else 2.55) + seq_factor * 0.75
	var swing_basis := transform.basis * Basis(Vector3.FORWARD, deg_to_rad(roll_deg))
	var origin := global_position + Vector3(0.0, 1.18, 0.0) + forward * (0.35 * reach)
	world.spawn_slash_arc_vfx(origin, swing_basis, core_col, trail_col, arc_radius, arc_thick, arc_rad, 0.18, combo_step == 2, hdr)
	if combo_step == 3 and evo_tier >= 2:
		world.spawn_shockwave_ring(global_position + forward * 1.4 + Vector3(0.0, 0.22, 0.0), trail_col, arc_radius * 0.95, 0.22, Vector3.UP, core_col, hdr)

func _update_player_motion(delta: float) -> void:
	if camera_shake_timer > 0.0 and camera_shake_enabled and camera_shake_scale > 0.001:
		camera_shake_timer = maxf(0.0, camera_shake_timer - delta)
		var eff_shake := camera_shake_strength * clampf(camera_shake_scale, 0.0, 1.0) * (0.35 if reduced_motion else 1.0)
		if camera:
			camera.position = Vector3(
				randf_range(-eff_shake, eff_shake) * 0.08,
				randf_range(-eff_shake, eff_shake) * 0.06,
				0.0
			)
	elif camera:
		camera.position = camera.position.lerp(Vector3.ZERO, delta * 18.0)
	if _combat_squash_timer > 0.0:
		_combat_squash_timer = maxf(0.0, _combat_squash_timer - delta)
		if avatar_root != null:
			var sq_t := clampf(_combat_squash_timer / maxf(_combat_squash_duration, 0.01), 0.0, 1.0)
			avatar_root.scale = Vector3.ONE.lerp(_combat_squash_target, sin(sq_t * PI))
	elif avatar_root != null and not avatar_root.scale.is_equal_approx(Vector3.ONE):
		avatar_root.scale = avatar_root.scale.lerp(Vector3.ONE, clampf(delta * 16.0, 0.0, 1.0))
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return
	if swing_anim_timer > 0.0:
		swing_anim_timer = maxf(0.0, swing_anim_timer - delta)
	if not motion_active:
		return

	motion_elapsed += delta
	var phase := clampf(motion_elapsed / maxf(motion_duration, 0.001), 0.0, 1.0)
	if not _slash_trail_emitted and phase >= float(active_motion_profile.get("windup_end", 0.30)):
		_slash_trail_emitted = true
		_emit_weapon_trail_arc()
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
		active_motion_profile = {}

func _play_bark(category: String) -> void:
	if dialogue_system != null and is_instance_valid(dialogue_system):
		dialogue_system.play_player_bark(category, body_type)

func _perform_attack() -> void:
	if combat == null or progression == null:
		return
	if attack_cooldown > 0.0 or melee_impact_pending:
		# Buffer rapid combo inputs so follow-up hits fire cleanly on frame 1 of recovery.
		_attack_buffer_timer = 0.18
		return
	_play_bark("attack_heavy" if (combat.active_slot == 2 and combat.has_any_weapon()) else "attack_light")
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
		is_ranged = wtype in ["firearm", "bow", "crossbow", "arcane"]
		attack_cooldown = 0.22 if wtype == "firearm" else 0.30
		max_range = 75.0 if is_ranged else 4.6
		if wtype in ["bow", "crossbow"]:
			_bow_draw_timer = 0.28
			_update_equipped_weapon_shot_flex(0.0, true)
	elif combat.active_slot == 4:
		label_name = "%s Bolt" % progression.pathway
		motion_weapon_name = "Dragonsteel Astral Blade"
		wtype = "arcane"
		is_ranged = true
		attack_cooldown = 0.34
		max_range = 60.0
	else:
		attack_cooldown = 0.26
	var motion_profile := CombatMotionProfiles.get_profile(motion_weapon_name, wtype)
	var motion_reach := float(motion_profile.get("reach", 1.0))
	if not is_ranged:
		max_range = maxf(max_range, 4.4 + motion_reach * 0.34)
	var brawler_mult := skill_tree.get_brawler_cooldown_mult() if (skill_tree and (combat.active_slot == 1 or wtype in ["gauntlet", "claw"])) else 1.0
	attack_cooldown = maxf(attack_cooldown, float(motion_profile.get("duration", 0.36)) * 0.86) * brawler_mult

	# Epic Fight 3-Hit Combo Chain
	combo_step = (combo_step % 3) + 1
	combo_reset_timer = 1.45
	_start_combat_motion(motion_weapon_name, wtype)
	if brawler_mult < 1.0:
		motion_duration *= brawler_mult
		swing_anim_timer = motion_duration
	var ef_weapon_key := wtype if not wtype.is_empty() else motion_weapon_name
	var ef_profile: Dictionary = {}
	if epic_fight_motion != null:
		ef_profile = epic_fight_motion.begin_attack(ef_weapon_key, combo_step)
	else:
		ef_profile = EpicFightMotionSystem.get_attack_profile(ef_weapon_key, combo_step)
	var ef_lunge_speed: float = float(ef_profile.get("lunge_speed", 4.5 if combo_step < 3 else 7.5))
	var ef_squash_scale: Vector3 = ef_profile.get("squash_scale", Vector3(1.05, 0.95, 1.05)) as Vector3
	_trigger_combat_squash(ef_squash_scale, 0.14)
	if humanoid_anim:
		humanoid_anim.trigger_combo(combo_step)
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
		combo_mult *= 1.40
		rift_ambush_timer = 0.0
		combo_tag += " + AMBUSH!"
	if duelist_crit_timer > 0.0:
		combo_mult *= 1.30
		combo_tag += " + DUELIST!"
	if archon_buff_timer > 0.0:
		combo_mult *= 1.25
		combo_tag += " + ARCHON!"

	if is_ranged:
		if ef_lunge_speed < 0.0:
			velocity += attack_forward * ef_lunge_speed * 0.45
		var seq_factor := clampf(float(10 - clampi(progression.sequence_rank, 0, 10)) / 10.0, 0.0, 1.0)
		if world != null and is_inside_tree() and wtype == "arcane":
			var pal := get_active_pathway_vfx_colors()
			var p_em: Color = pal.get("emissive", Color(0.620, 0.400, 0.980)) as Color
			var p_core: Color = pal.get("core", Color(0.918, 0.878, 0.800)) as Color
			world.spawn_slash_arc_vfx(global_position + Vector3(0.0, 1.25, 0.0) + attack_forward * 0.9, transform.basis, p_core, p_em, 1.3 + seq_factor * 0.7, 0.25, 2.0, 0.16, combo_step == 2, 2.1 + seq_factor * 0.7)
		var hit := _raycast_from_camera(max_range) if (is_inside_tree() and camera != null) else {}
		if not hit.is_empty():
			var collider: Object = hit.get("collider", null)
			var enemy: EnemyEntity = null
			if collider is EnemyEntity:
				enemy = collider as EnemyEntity
			elif collider is Node and (collider as Node).get_parent() is EnemyEntity:
				enemy = (collider as Node).get_parent() as EnemyEntity
			if enemy != null and is_instance_valid(enemy) and enemy.is_inside_tree() and enemy.hp > 0.0:
				var had_shield := enemy.shield_hp > 0.0
				var is_headshot: bool = float(hit["position"].y) > (enemy.global_position.y + 1.35)
				var dmg := combat.compute_attack_damage(progression, is_headshot, combo_mult)
				if aura_haki:
					dmg *= aura_haki.get_armament_damage_mult()
				var raw_kb := enemy.global_position - global_position
				var kb_dir := raw_kb.normalized() if raw_kb.length_squared() > 0.0001 else attack_forward
				enemy.take_damage(dmg, kb_dir * 8.0, "", guard_break, torpor_mult)
				var ranged_crit := is_headshot or combo_step == 3
				var ranged_shatter := had_shield and enemy.shield_hp <= 0.0
				var ranged_pop_pos: Vector3 = (hit["position"] as Vector3) + Vector3(0.0, 0.35, 0.0)
				if ranged_shatter:
					_spawn_combat_popup(ranged_pop_pos, "STAGGER!", CombatJuiceVFX.COLOR_STAGGER, true)
					trigger_local_hitstop(0.045)
				elif ranged_crit:
					_spawn_combat_popup(ranged_pop_pos, "CRIT! %d" % int(roundf(dmg)), CombatJuiceVFX.COLOR_CRIT, true)
					trigger_local_hitstop(0.045)
				else:
					_spawn_combat_popup(ranged_pop_pos, "%d" % int(roundf(dmg)), CombatJuiceVFX.COLOR_NORMAL, false)
				var ranged_spark_parent: Node = world if world != null else get_parent()
				if ranged_spark_parent != null:
					var r_spark_col := CombatJuiceVFX.COLOR_CRIT if ranged_crit else Color(1.0, 0.85, 0.35, 0.92)
					CombatJuiceVFX.spawn_impact_burst(ranged_spark_parent, hit["position"] as Vector3, r_spark_col, 10 if ranged_crit else 7)
				spell_weave_timer = skill_tree.get_spell_weave_duration() if (skill_tree and skill_tree.has_method("get_spell_weave_duration")) else 1.25
				if world:
					var hit_col := Color(1.0, 0.85, 0.35, 0.85)
					if wtype == "arcane":
						hit_col = (get_active_pathway_vfx_colors().get("emissive", hit_col) as Color)
					world.spawn_vfx_burst(hit["position"], hit_col, 0.55 + seq_factor * 0.35)
				var tag := " [HEADSHOT!]" if is_headshot else ""
				combat_hit_landed.emit(enemy)
				if combat_feedback:
					if had_shield and enemy.shield_hp <= 0.0:
						combat_feedback.trigger_shield_shatter_feedback(hit["position"], 1.0 + float(get_evolution_vfx_tier()) * 0.16)
					else:
						combat_feedback.register_hit(dmg, hit["position"], combo_step == 3, "finisher" if combo_step == 3 else "strike")
				status_message.emit("%s (%s) hit %s for %.0f dmg%s" % [label_name, combo_tag, enemy.tier, dmg, tag])
				return
		status_message.emit("Fired %s" % label_name)
		return

	melee_impact_pending = true
	var swing_seq := _melee_swing_seq
	var impact_delay := motion_duration * clampf(float(motion_profile.get("impact", 0.62)), 0.05, 0.95)
	await get_tree().create_timer(impact_delay).timeout
	if not is_instance_valid(self) or swing_seq != _melee_swing_seq or not is_inside_tree():
		return
	melee_impact_pending = false

	# Dynamic Melee Cleave Arc (hits all enemies in front cone — Epic Fight / Hammerwatch feel!)
	var forward := -transform.basis.z.normalized()
	velocity += forward * maxf(ef_lunge_speed, 3.5) # Tactile weapon-class forward lunge impulse
	_trigger_combat_squash(ef_squash_scale, 0.12)
	var melee_hits := 0
	var landed_enemy: EnemyEntity = null
	var any_shield_shattered := false
	var shattered_pos := Vector3.ZERO
	var is_melee_crit := combo_step == 3 or combo_tag.contains("COUNTER") or combo_tag.contains("DUELIST")
	var dmg := combat.compute_attack_damage(progression, false, combo_mult)
	if aura_haki:
		dmg *= aura_haki.get_armament_damage_mult()
	if skill_tree:
		dmg *= skill_tree.get_melee_damage_mult(arm_active)
	var melee_spark_parent: Node = world if world != null else get_parent()
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e := node as EnemyEntity
			if not is_instance_valid(e) or not e.is_inside_tree() or e.hp <= 0.0:
				continue
			var to_e: Vector3 = e.global_position - global_position
			var d := to_e.length()
			var flat_to_e := Vector3(to_e.x, 0.0, to_e.z)
			var flat_dir := flat_to_e.normalized() if flat_to_e.length_squared() > 0.0001 else forward
			if d <= max_range and absf(to_e.y) <= 3.2 and (d < 1.8 or forward.dot(flat_dir) > 0.25):
				if landed_enemy == null:
					landed_enemy = e
				var had_shield := e.shield_hp > 0.0
				var kb_strength := 7.0 if combo_step < 3 else 14.5
				e.take_damage(dmg, flat_dir * kb_strength, "", guard_break, torpor_mult)
				var enemy_shattered := had_shield and e.shield_hp <= 0.0
				var pop_pos := e.global_position + Vector3(0.0, 1.55, 0.0)
				if enemy_shattered:
					_spawn_combat_popup(pop_pos, "STAGGER!", CombatJuiceVFX.COLOR_STAGGER, true)
				elif is_melee_crit:
					_spawn_combat_popup(pop_pos, "CRIT! %d" % int(roundf(dmg)), CombatJuiceVFX.COLOR_CRIT, true)
				else:
					_spawn_combat_popup(pop_pos, "%d" % int(roundf(dmg)), CombatJuiceVFX.COLOR_NORMAL, false)
				if melee_spark_parent != null:
					var m_spark_col := CombatJuiceVFX.COLOR_STAGGER if enemy_shattered else (CombatJuiceVFX.COLOR_CRIT if is_melee_crit else Color(1.0, 0.84, 0.36, 0.94))
					CombatJuiceVFX.spawn_impact_burst(melee_spark_parent, e.global_position + Vector3(0.0, 1.15, 0.0), m_spark_col, 10 if (is_melee_crit or enemy_shattered) else 8)
				if enemy_shattered and not any_shield_shattered:
					any_shield_shattered = true
					shattered_pos = e.global_position + Vector3(0.0, 1.2, 0.0)
				if combo_step == 3 and arm_active and skill_tree and skill_tree.has_sovereign_heavy_stagger():
					e.stun_timer = maxf(e.stun_timer, 0.7)
				melee_hits += 1
				spell_weave_timer = skill_tree.get_spell_weave_duration() if (skill_tree and skill_tree.has_method("get_spell_weave_duration")) else 1.25
				if skill_tree and skill_tree.has_spirit_siphon():
					progression.spirituality = minf(progression.max_spirituality, progression.spirituality + 8.0)
				if aura_haki:
					aura_haki.record_armament_hit(1)
	if melee_hits > 0 and (is_melee_crit or any_shield_shattered):
		trigger_local_hitstop(0.045)
	if combo_step == 3 and skill_tree and skill_tree.has_juggernaut_shockwave():
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if is_instance_valid(e) and e.hp > 0.0 and e.global_position.distance_to(global_position) <= 7.5:
					var sk_kb: Vector3 = (e.global_position - global_position).normalized() * 12.0
					e.take_damage(dmg * 0.45, sk_kb, "", guard_break * 1.2, torpor_mult)
		if world:
			world.spawn_vfx_burst(global_position + Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.15, 0.85), 1.6, true)
	if landed_enemy != null:
		combat_hit_landed.emit(landed_enemy)
		if combat_feedback:
			if any_shield_shattered:
				combat_feedback.trigger_shield_shatter_feedback(shattered_pos, 1.0 + float(get_evolution_vfx_tier()) * 0.18)
			else:
				combat_feedback.register_hit(dmg, landed_enemy.global_position, combo_step == 3, "finisher" if combo_step == 3 else "strike")
	if melee_hits > 0 and skill_tree and skill_tree.has_spirit_siphon():
		progression.stats_changed.emit()
	if world:
		var evo_tier := get_evolution_vfx_tier()
		var burst_col := Color(1.0, 0.78, 0.22, 0.82) if combo_step == 3 else Color(0.92, 0.94, 1.0, 0.65)
		if progression != null and progression.sequence_rank <= 9:
			burst_col = burst_col.lerp(get_active_pathway_vfx_colors().get("emissive", burst_col) as Color, 0.45)
		var melee_include_extras: bool = (combat_feedback == null or landed_enemy == null)
		world.spawn_vfx_burst(global_position + forward * 1.8 + Vector3(0, 1.1, 0), burst_col, (0.95 if combo_step == 3 else 0.55) * (1.0 + float(evo_tier) * 0.12), combo_step == 3, forward, melee_include_extras)
	if melee_hits > 0:
		status_message.emit("%s [%s] cleaved %d foe%s for %.0f dmg!" % [label_name, combo_tag, melee_hits, "" if melee_hits == 1 else "s", dmg])
	else:
		status_message.emit("%s [%s]" % [label_name, combo_tag])

func _get_racial_vfx_palette(race_id: String) -> Dictionary:
	match race_id:
		"DRAGONBORN":
			return {"primary": Color(1.0, 0.42, 0.12), "secondary": Color(0.784, 0.608, 0.235)}
		"ABYSSAL_FIEND":
			return {"primary": Color(0.86, 0.16, 0.28), "secondary": Color(0.545, 0.149, 0.208)}
		"SPIRIT_KIN":
			return {"primary": Color(0.620, 0.400, 0.980), "secondary": Color(0.918, 0.878, 0.800)}
		"MERMEN":
			return {"primary": Color(0.16, 0.88, 0.92), "secondary": Color(0.620, 0.400, 0.980)}
		"SYLVAN_ELF":
			return {"primary": Color(0.28, 0.92, 0.55), "secondary": Color(0.784, 0.608, 0.235)}
		"IRONFORGE_DWARF":
			return {"primary": Color(0.784, 0.608, 0.235), "secondary": Color(0.918, 0.878, 0.800)}
		_:
			return {"primary": Color(0.784, 0.608, 0.235), "secondary": Color(0.918, 0.878, 0.800)}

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

	var seq_rank := progression.sequence_rank if progression != null else _evo_seq_rank
	var seq_factor := clampf(float(10 - clampi(seq_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var mastery := get_evolution_mastery_ratio()
	var evo_tier := get_evolution_vfx_tier()
	var race_scale := 1.0 + seq_factor * 0.35 + mastery * 0.20

	if world != null and is_inside_tree():
		var rpal := _get_racial_vfx_palette(String(res.get("race", racial.active_race)))
		var r_prim: Color = rpal.get("primary", Color(0.95, 0.38, 0.22)) as Color
		var r_sec: Color = rpal.get("secondary", Color(0.918, 0.878, 0.800)) as Color
		if seq_rank <= 9:
			var p_em: Color = get_active_pathway_vfx_colors().get("emissive", r_prim) as Color
			r_prim = r_prim.lerp(p_em, seq_factor * 0.45)
		var center := global_position + Vector3(0.0, 1.2, 0.0)
		var forward := -transform.basis.z.normalized()
		var hdr := 2.1 + seq_factor * 0.9
		world.spawn_vfx_burst(center, r_prim, 1.6 * race_scale, true, Vector3.UP, false)
		world.spawn_shockwave_ring(global_position + Vector3(0.0, 0.22, 0.0), r_prim, 2.8 * race_scale, 0.32, Vector3.UP, r_sec, hdr)
		world.spawn_directional_sparks(center, forward + Vector3.UP * 0.3, r_prim, r_sec, 4 + evo_tier, 0.38, 8.2, true)
		if evo_tier >= 2 or res.has("cone_flame_damage"):
			world.spawn_slash_arc_vfx(center + forward * 1.1, transform.basis, r_sec, r_prim, 2.6 * race_scale, 0.34, 2.9, 0.22, false, hdr)

	if res.has("cone_flame_damage") or res.has("lifesteal_pulse_damage"):
		var dmg := float(res.get("cone_flame_damage", res.get("lifesteal_pulse_damage", 35.0))) * (1.0 + seq_factor * 0.22 + mastery * 0.12)
		var aoe_radius := 12.0 * (1.0 + seq_factor * 0.18 + mastery * 0.10)
		var status_tag := String(res.get("applies_status", ""))
		var hits := 0
		var did_shatter := false
		var shattered_pos := Vector3.ZERO
		for node in get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e := node as EnemyEntity
				if e.global_position.distance_to(global_position) <= aoe_radius:
					var had_shield := e.shield_hp > 0.0
					var kb: Vector3 = (e.global_position - global_position).normalized() * 14.0
					e.take_damage(dmg, kb, status_tag, 2.0)
					var skill_shatter := had_shield and e.shield_hp <= 0.0
					if skill_shatter:
						did_shatter = true
						shattered_pos = e.global_position + Vector3(0.0, 1.0, 0.0)
						_spawn_combat_popup(e.global_position + Vector3(0.0, 1.55, 0.0), "STAGGER!", CombatJuiceVFX.COLOR_STAGGER, true)
					else:
						_spawn_combat_popup(e.global_position + Vector3(0.0, 1.55, 0.0), "%d" % int(roundf(dmg)), CombatJuiceVFX.COLOR_NORMAL, false)
					hits += 1
		if did_shatter:
			trigger_local_hitstop(0.045)
			if combat_feedback != null:
				combat_feedback.trigger_shield_shatter_feedback(shattered_pos, race_scale)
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
	if combat == null or progression == null or creative_mode or god_mode or ui_blocking_input:
		return
	var scene_root: Node = get_parent()
	if scene_root != null:
		var hud_node: Node = scene_root.get_node_or_null("HUD")
		if hud_node != null and hud_node.get("game_started") != null and not bool(hud_node.get("game_started")):
			return
	if meditation_system != null and meditation_system.is_meditating:
		if meditation_system.interrupt_on_combat_or_movement("combat_damage"):
			_update_meditation_aura_ring(0.0)
			status_message.emit("Meditation disrupted by combat (%s)!" % meditation_system.format_timer())
	# Perfect Dodge i-Frames checked FIRST so active [Q] dodges are never swallowed by passive auto-evade
	if dodge_iframe_timer > 0.0:
		perfect_dodge_buff_timer = 3.0
		var stam_restore := skill_tree.get_perfect_dodge_stamina_restore() if skill_tree else 25.0
		progression.stamina = minf(progression.max_stamina, progression.stamina + stam_restore)
		if skill_tree and skill_tree.has_blademaster_reset():
			combat.skill_cooldowns["Z"] = 0.0
			combat.skill_cooldowns["X"] = 0.0
			duelist_crit_timer = 4.0
		progression.stats_changed.emit()
		if world:
			world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), Color(0.35, 0.95, 1.0, 0.85), 1.1, true)
		if story_system:
			story_system.unlock_achievement("perfect_dodge")
			story_system.notify("dodge", 1, progression)
		pad_rumble(0.5, 0.0, 0.12)
		status_message.emit("PERFECT DODGE! (+%.0f Stamina & Counter Buff!)" % stam_restore)
		return

	var reflect_mult := skill_tree.get_parry_reflect_mult() if skill_tree else 1.0
	var parry_window_open := combat.parry_window_timer > 0.0
	var eval: Dictionary = {}
	var eval_res := "HIT"
	if parry_window_open:
		eval = combat.evaluate_incoming_hit(raw_damage, reflect_mult)
		eval_res = String(eval.get("result", "HIT"))
	if eval_res != "CRITICAL_PARRY" and eval_res != "SEMI_PARRY":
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
				var obs_col := aura_haki.get_observation_vfx_color(progression.sequence_rank)
				world.spawn_vfx_burst(global_position + Vector3(0, 1.1, 0), obs_col, 1.2 + float(get_evolution_vfx_tier()) * 0.15, true)
			return
		if eval.is_empty():
			eval = combat.evaluate_incoming_hit(raw_damage, reflect_mult)
			eval_res = String(eval.get("result", "HIT"))

	var arm_active_def := aura_haki != null and aura_haki.armament_active
	var dmg := float(eval["damage_taken"])
	var total_dr := combat.get_armor_damage_reduction()
	if skill_tree:
		total_dr += skill_tree.get_damage_reduction_bonus(arm_active_def)
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "DRAGONBORN":
		total_dr += 0.25 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0)
	dmg *= (1.0 - clampf(total_dr, 0.0, 0.80)) # Hard cap 80% DR so armor + skills never grant immunity
	if aura_haki:
		dmg *= aura_haki.get_armament_defense_mult()
	if racial and racial.buff_remaining > 0.0 and racial.active_race == "IRONFORGE_DWARF":
		var d_red := clampf(0.45 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0), 0.1, 0.72)
		dmg *= (1.0 - d_red)
	progression.hp = maxf(0.0, progression.hp - dmg)
	if dmg > 0.0 and eval_res not in ["CRITICAL_PARRY", "SEMI_PARRY"]:
		_play_bark("hurt")

	if eval_res in ["CRITICAL_PARRY", "SEMI_PARRY"]:
		var parry_pos := (attacker.global_position + Vector3(0, 1.2, 0)) if is_instance_valid(attacker) else (global_position + Vector3(0, 1.15, 0))
		var is_perfect_parry := eval_res == "CRITICAL_PARRY"
		_spawn_combat_popup(parry_pos + Vector3(0.0, 0.35, 0.0), "PARRY!" if is_perfect_parry else "PARRY", CombatJuiceVFX.COLOR_PARRY, is_perfect_parry)
		if is_perfect_parry:
			trigger_local_hitstop(0.045)
			var parry_vfx_parent: Node = world if world != null else get_parent()
			if parry_vfx_parent != null:
				CombatJuiceVFX.spawn_parry_flash(parry_vfx_parent, parry_pos)
		if combat_feedback != null:
			combat_feedback.trigger_parry_feedback(parry_pos, is_perfect_parry, float(eval["reflect_damage"]))
		elif world != null:
			world.spawn_vfx_burst(parry_pos, Color(0.784, 0.608, 0.235, 0.92), 1.4, true)
	elif combat_feedback != null:
		combat_feedback.register_hit(dmg, global_position + Vector3(0, 1.1, 0), dmg >= 20.0)

	if dmg > 0.0:
		# Hit rumble scales with the share of the 100-HP baseline lost in one blow.
		var hit_share := clampf(dmg / ProgressionSystem.BASE_MAX_HP, 0.0, 1.0)
		pad_rumble(0.35 + hit_share, 0.15 + hit_share * 1.6, 0.18 + hit_share * 0.3)
	if eval_res == "CRITICAL_PARRY":
		pad_rumble(0.9, 0.6, 0.22)
		if skill_tree and skill_tree.has_blademaster_reset():
			combat.skill_cooldowns["Z"] = 0.0
			combat.skill_cooldowns["X"] = 0.0
			duelist_crit_timer = 4.0
		if story_system:
			story_system.unlock_achievement("master_parry")
			story_system.notify("parry", 1, progression)
		if is_instance_valid(attacker) and float(eval["reflect_damage"]) > 0.0:
			var kb := (attacker.global_position - global_position).normalized() * 12.0
			attacker.apply_parry_break(float(eval["reflect_damage"]), 2.2, kb)
	elif float(eval["reflect_damage"]) > 0.0 and is_instance_valid(attacker):
		var kb := (attacker.global_position - global_position).normalized() * 12.0
		attacker.take_damage(float(eval["reflect_damage"]), kb, "", 1.2)
		attacker.stun_timer = 0.6
	if progression.hp <= 0.0:
		respawn_character()
	else:
		progression.stats_changed.emit()

func respawn_character() -> String:
	var death_pos: Vector3 = global_position if is_inside_tree() else position
	MinimapWidget.set_last_death_waypoint(death_pos, current_region)
	if not active_vehicle.is_empty():
		exit_active_vehicle()
	if active_mount != null and is_instance_valid(active_mount):
		exit_active_mount()
	is_grappling = false
	_grapple_launch_timer = 0.0
	_grapple_recoil_timer = 0.0
	_grapple_fov_kick = 0.0
	_fov_impulse_timer = 0.0
	_fov_impulse_deg = 0.0
	if grapple_rope != null:
		grapple_rope.visible = false
	if _grapple_hook_head != null:
		_grapple_hook_head.visible = false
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
	return _get_camera_ctrl().raycast_from_camera(max_dist)


func _get_fruit_system() -> Node:
	var p: Node = get_parent()
	if p == null:
		return null
	return p.get_node_or_null("FruitPowerSystem")


func _get_job_crafting_system() -> Node:
	var p: Node = get_parent()
	if p == null:
		return null
	return p.get_node_or_null("JobCraftingSystem")


func _try_lift_nearby_workstation() -> void:
	var jcs: Node = _get_job_crafting_system()
	if jcs == null or not jcs.has_method("find_nearest_workstation"):
		return
	var ws: Dictionary = jcs.call("find_nearest_workstation", global_position, 4.8) as Dictionary
	if ws.is_empty():
		status_message.emit("Move closer to a workstation to lift/steal it [R].")
		return
	var res: Dictionary = jcs.call("lift_workstation", String(ws.get("uid", ""))) as Dictionary
	if bool(res.get("ok", false)):
		if bool(res.get("was_stolen", false)):
			status_message.emit("Stole %s! (-15 Rep) Press [Y] to place it elsewhere." % String(ws.get("name", "workstation")))
		else:
			status_message.emit("Lifted %s into inventory. Press [Y] to place it." % String(ws.get("name", "workstation")))


func _try_place_carried_workstation() -> void:
	var jcs: Node = _get_job_crafting_system()
	if jcs == null or not jcs.has_method("get_carried_workstations"):
		return
	var carried: Array = jcs.call("get_carried_workstations") as Array
	if carried.is_empty():
		status_message.emit("No carried workstations — craft or lift one first [I / R].")
		return
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3(0.0, 0.0, -1.0)
	var place_pos: Vector3 = global_position + fwd.normalized() * 3.0
	var res: Dictionary = jcs.call("place_carried_workstation", 0, place_pos, rotation.y, world, world) as Dictionary
	if bool(res.get("ok", false)):
		var st: Dictionary = res.get("station", {}) as Dictionary
		status_message.emit("Placed %s! [E] Open Storage · [R] Lift." % String(st.get("name", "workstation")))


func cast_fruit_skill(slot_index: int) -> Dictionary:
	var fsys: Node = _get_fruit_system()
	if fsys == null or not fsys.has_method("cast_fruit_skill"):
		return {"ok": false, "reason": "FruitPowerSystem unavailable."}
	var res: Dictionary = fsys.call("cast_fruit_skill", slot_index, self, world, progression) as Dictionary
	if not bool(res.get("ok", false)):
		var reason: String = String(res.get("reason", "Cannot cast fruit skill."))
		status_message.emit(reason)
	else:
		var sname: String = String(res.get("skill_name", "Mystic Fruit Skill"))
		var dmg_dealt: float = float(res.get("total_damage_dealt", 0.0))
		if tutorial_system != null and tutorial_system.is_active():
			tutorial_system.record_active_skill_cast(sname)
		if dmg_dealt > 0.0:
			status_message.emit("%s hit for %.0f DMG!" % [sname, dmg_dealt])
		else:
			status_message.emit("Cast %s!" % sname)
	return res


# ---------------------------------------------------------------------------
# Dynamic Equipment, Weapon (ALL 54 + Modular), Armor/Attire & Ammo Stat Bonuses
# ---------------------------------------------------------------------------

func equip_ammo(ammo_id: String) -> bool:
	var key: String = ammo_id.strip_edges().to_lower()
	if key.is_empty():
		equipped_ammo_id = ""
		return true
	if GameCatalog.AMMO_CATALOG.has(key):
		equipped_ammo_id = key
		return true
	for ak in GameCatalog.AMMO_CATALOG.keys():
		var ad: Dictionary = GameCatalog.AMMO_CATALOG[ak] as Dictionary
		if String(ad.get("name", "")).to_lower() == key:
			equipped_ammo_id = String(ak)
			return true
	return false


func equip_weapon_by_name(weapon_name: String, rarity_tier: int = 0) -> bool:
	var clean: String = weapon_name.strip_edges()
	if clean.is_empty():
		equipped_weapon_override = null
		equipped_weapon_rarity_override = -1
		return true
	equipped_weapon_override = clean
	equipped_weapon_rarity_override = clampi(rarity_tier, GameCatalog.LootRarity.COMMON, GameCatalog.LootRarity.MYTHIC)
	if combat != null:
		for i in range(GameCatalog.WEAPONS.size()):
			if String(GameCatalog.WEAPONS[i].get("name", "")).to_lower() == clean.to_lower():
				var found_pos: int = -1
				for j in range(combat.owned_weapons.size()):
					if int(combat.owned_weapons[j].get("index", -1)) == i:
						found_pos = j
						combat.owned_weapons[j]["rarity"] = equipped_weapon_rarity_override
						break
				if found_pos < 0:
					combat.owned_weapons.append({"index": i, "rarity": equipped_weapon_rarity_override})
					found_pos = combat.owned_weapons.size() - 1
				combat.equipped_owned_weapon_pos = found_pos
				break
	return true


func equip_modular_weapon(modular_weapon_dict: Dictionary) -> bool:
	if modular_weapon_dict.is_empty():
		return false
	var copy: Dictionary = modular_weapon_dict.duplicate(true)
	copy["is_modular"] = true
	equipped_weapon_override = copy
	equipped_weapon_rarity_override = GameCatalog.parse_rarity(copy.get("rarity", copy.get("rarity_tier", 0)), 0)
	return true


func clear_weapon_override() -> void:
	equipped_weapon_override = null
	equipped_weapon_rarity_override = -1


func equip_armor_by_name(armor_name: String, rarity_tier: int = 0) -> bool:
	var clean: String = armor_name.strip_edges()
	equipped_armor_override = clean
	equipped_armor_rarity_override = clampi(rarity_tier, GameCatalog.LootRarity.COMMON, GameCatalog.LootRarity.MYTHIC)
	if combat != null:
		if clean.is_empty():
			combat.equipped_armor = {}
		else:
			for a in GameCatalog.ARMORS:
				if String(a.get("name", "")).to_lower() == clean.to_lower():
					combat.equipped_armor = a.duplicate(true)
					combat.equipped_armor["rarity"] = equipped_armor_rarity_override
					break
		if combat.has_method("sync_armor_bonus"):
			combat.sync_armor_bonus(progression)
	return true


func _sync_core_attributes_from_progression() -> void:
	if progression == null:
		return
	core_attribute_points["strength"] = maxi(int(core_attribute_points.get("strength", 10)), int(progression.stats.get("Strength", 10)))
	core_attribute_points["endurance"] = maxi(int(core_attribute_points.get("endurance", 10)), int(progression.stats.get("Stamina", 10)))
	core_attribute_points["intelligence"] = maxi(int(core_attribute_points.get("intelligence", 10)), int(progression.stats.get("Codesses", 10)))
	core_attribute_points["luck"] = maxi(int(core_attribute_points.get("luck", 10)), int(progression.stats.get("Luck", 10)))


func allocate_core_attribute(attr_key: String, amount: int = 1) -> bool:
	var key: String = attr_key.strip_edges().to_lower()
	if not core_attribute_points.has(key) or amount <= 0:
		return false
	_sync_core_attributes_from_progression()
	if progression != null:
		if progression.unspent_stat_points < amount:
			return false
		progression.unspent_stat_points -= amount
		core_attribute_points[key] = int(core_attribute_points[key]) + amount
		match key:
			"strength":
				progression.stats["Strength"] = int(core_attribute_points[key])
			"endurance", "vitality":
				if key == "endurance":
					progression.stats["Stamina"] = int(core_attribute_points[key])
			"intelligence":
				progression.stats["Codesses"] = int(core_attribute_points[key])
			"luck":
				progression.stats["Luck"] = int(core_attribute_points[key])
		progression.recompute_derived_pools()
		progression.stats_changed.emit()
		return true
	core_attribute_points[key] = int(core_attribute_points[key]) + amount
	return true


func get_equipped_weapon_info() -> Dictionary:
	if equipped_weapon_override != null:
		if equipped_weapon_override is Dictionary:
			var wd: Dictionary = (equipped_weapon_override as Dictionary).duplicate(true)
			var r: int = equipped_weapon_rarity_override if equipped_weapon_rarity_override >= 0 else GameCatalog.parse_rarity(wd.get("rarity", 0), 0)
			return {"name": String(wd.get("name", "Modular Weapon")), "rarity": r, "spec": wd}
		elif equipped_weapon_override is String and not String(equipped_weapon_override).is_empty():
			var wname: String = String(equipped_weapon_override)
			var r2: int = equipped_weapon_rarity_override if equipped_weapon_rarity_override >= 0 else 0
			return {"name": wname, "rarity": r2, "spec": wname}
	if combat != null and combat.has_any_weapon():
		var w: Dictionary = combat.get_equipped_weapon()
		var wr: int = combat.get_equipped_weapon_rarity()
		return {"name": String(w.get("name", "Bare Fists")), "rarity": wr, "spec": w}
	return {"name": "Bare Fists", "rarity": 0, "spec": ""}


func get_equipped_armor_name() -> String:
	if not equipped_armor_override.is_empty():
		return equipped_armor_override
	if combat != null and not combat.equipped_armor.is_empty():
		return String(combat.equipped_armor.get("name", ""))
	if progression != null and not progression.starter_attire.is_empty():
		return progression.starter_attire
	return ""


func get_total_equipment_stat_bonuses() -> Dictionary:
	var totals: Dictionary = {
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

	var w_info: Dictionary = get_equipped_weapon_info()
	var weapon_bonuses: Dictionary = GameCatalog.get_weapon_stat_bonuses(w_info["spec"], int(w_info["rarity"]))

	var armor_name: String = get_equipped_armor_name()
	var armor_rarity: int = equipped_armor_rarity_override
	if equipped_armor_override.is_empty() and combat != null and not combat.equipped_armor.is_empty():
		armor_rarity = GameCatalog.parse_rarity(combat.equipped_armor.get("rarity", 0), 0)
	var armor_bonuses: Dictionary = GameCatalog.get_armor_stat_bonuses(armor_name, armor_rarity)

	var ammo_bonuses: Dictionary = GameCatalog.get_ammo_stat_bonuses(equipped_ammo_id)

	var perfume_luck: int = 0
	var food_bonuses: Dictionary = {}
	if harvest_food_system != null:
		perfume_luck = harvest_food_system.get_perfume_luck_bonus()
		food_bonuses = harvest_food_system.get_active_food_stat_bonuses()

	var total_res: Dictionary = totals["elemental_res"] as Dictionary
	for src in [weapon_bonuses, armor_bonuses, ammo_bonuses]:
		var sd: Dictionary = src as Dictionary
		for stat_k in GameCatalog.CORE_STAT_KEYS:
			totals[stat_k] = int(totals[stat_k]) + int(sd.get(stat_k, 0))
		totals["crit_rate"] = float(totals["crit_rate"]) + float(sd.get("crit_rate", 0.0))
		totals["evasion"] = float(totals["evasion"]) + float(sd.get("evasion", 0.0))
		totals["defense_bonus"] = int(totals["defense_bonus"]) + int(sd.get("defense_bonus", 0))
		totals["damage_bonus"] = int(totals["damage_bonus"]) + int(sd.get("damage_bonus", 0))
		var sres: Dictionary = sd.get("elemental_res", {}) as Dictionary
		for rk in ["dark", "fire", "ice", "light"]:
			total_res[rk] = int(total_res[rk]) + int(sres.get(rk, 0))

	for fk in food_bonuses.keys():
		var fkl: String = String(fk).to_lower()
		if totals.has(fkl):
			totals[fkl] = int(totals[fkl]) + int(food_bonuses[fk])

	totals["luck"] = int(totals["luck"]) + perfume_luck
	totals["elemental_res"] = total_res
	totals["sources"] = {
		"weapon": weapon_bonuses,
		"armor": armor_bonuses,
		"ammo": ammo_bonuses,
		"perfume_luck": perfume_luck,
		"food": food_bonuses,
	}
	return totals


func get_effective_core_attributes() -> Dictionary:
	_sync_core_attributes_from_progression()
	var bonuses: Dictionary = get_total_equipment_stat_bonuses()
	var out: Dictionary = {}
	for stat_k in GameCatalog.CORE_STAT_KEYS:
		var base_val: int = int(core_attribute_points.get(stat_k, 10))
		var bonus_val: int = int(bonuses.get(stat_k, 0))
		out[stat_k] = {
			"base": base_val,
			"bonus": bonus_val,
			"total": base_val + bonus_val,
		}
	return out


func get_combat_metrics() -> Dictionary:
	var eff: Dictionary = get_effective_core_attributes()
	var bonuses: Dictionary = get_total_equipment_stat_bonuses()
	var str_tot: int = int((eff["strength"] as Dictionary)["total"])
	var agi_tot: int = int((eff["agility"] as Dictionary)["total"])
	var vit_tot: int = int((eff["vitality"] as Dictionary)["total"])
	var end_tot: int = int((eff["endurance"] as Dictionary)["total"])
	var int_tot: int = int((eff["intelligence"] as Dictionary)["total"])
	var wis_tot: int = int((eff["wisdom"] as Dictionary)["total"])
	var per_tot: int = int((eff["perception"] as Dictionary)["total"])
	var lck_tot: int = int((eff["luck"] as Dictionary)["total"])

	var arm_on: bool = aura_haki != null and aura_haki.armament_active
	var sk_atk_m: float = skill_tree.get_melee_damage_mult(arm_on) if skill_tree != null else 1.0
	var sk_dr_b: float = skill_tree.get_damage_reduction_bonus(arm_on) if skill_tree != null else 0.0
	var atk_power: int = int(round((float(str_tot) * 2.2 + float(agi_tot) * 0.6 + float(bonuses.get("damage_bonus", 0))) * sk_atk_m))
	var defense: int = int(round((float(vit_tot) * 1.4 + float(end_tot) * 1.6 + float(bonuses.get("defense_bonus", 0))) * (1.0 + sk_dr_b)))
	var magic_atk: int = int(round(float(int_tot) * 2.4 + float(wis_tot) * 1.1 + float(bonuses.get("damage_bonus", 0)) * 0.35))
	var crit_rate_pct: float = clampf(5.0 + float(per_tot) * 0.45 + float(lck_tot) * 0.35 + float(bonuses.get("crit_rate", 0.0)) * 100.0, 5.0, 95.0)
	var crit_damage_pct: float = 150.0 + float(str_tot) * 0.5 + float(per_tot) * 0.6
	var evasion_pct: float = clampf(2.0 + float(agi_tot) * 0.45 + float(lck_tot) * 0.15 + float(bonuses.get("evasion", 0.0)) * 100.0, 2.0, 75.0)
	var elem_res: Dictionary = (bonuses.get("elemental_res", {"dark": 0, "fire": 0, "ice": 0, "light": 0}) as Dictionary).duplicate(true)

	return {
		"atk_power": atk_power,
		"defense": defense,
		"magic_atk": magic_atk,
		"crit_rate": snappedf(crit_rate_pct, 0.1),
		"crit_damage": snappedf(crit_damage_pct, 0.1),
		"evasion": snappedf(evasion_pct, 0.1),
		"luck": lck_tot,
		"elemental_res": elem_res,
	}


