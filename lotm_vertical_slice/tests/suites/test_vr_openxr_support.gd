extends TarosTestSuite

const VRXRManagerScript := preload("res://scripts/systems/vr_xr_manager.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const HUDSettingsPanelScript := preload("res://scripts/ui/hud_settings_panel.gd")


func suite_name() -> String:
	return "vr_openxr_support"


func _find_node_by_name_recursive(root_node: Node, target_name: String) -> Node:
	if root_node == null:
		return null
	if String(root_node.name) == target_name:
		return root_node
	for child in root_node.get_children():
		var hit: Node = _find_node_by_name_recursive(child, target_name)
		if hit != null:
			return hit
	return null


func test_openxr_action_map_and_project_settings() -> void:
	assert_eq(
		String(ProjectSettings.get_setting("xr/openxr/default_action_map", "")),
		"res://openxr_action_map.tres",
		"project.godot points xr/openxr/default_action_map to res://openxr_action_map.tres"
	)
	assert_eq(
		int(ProjectSettings.get_setting("xr/openxr/reference_space", 0)),
		2,
		"project.godot configures Local Floor reference space (2)"
	)
	assert_true(
		bool(ProjectSettings.get_setting("xr/shaders/enabled", false)),
		"project.godot enables multiview XR shaders (xr/shaders/enabled=true)"
	)
	assert_false(
		bool(ProjectSettings.get_setting("xr/openxr/enabled", true)),
		"project.godot keeps startup openxr/enabled=false for zero-error headless/desktop fallback (overridden by --xr-mode on)"
	)

	var loaded_res: Resource = ResourceLoader.load("res://openxr_action_map.tres")
	assert_not_null(loaded_res, "openxr_action_map.tres loads cleanly")
	var action_map: OpenXRActionMap = loaded_res as OpenXRActionMap
	assert_not_null(action_map, "resource is a valid Godot 4.3 OpenXRActionMap")
	if action_map == null:
		return

	var gameplay_set: OpenXRActionSet = null
	for aset_var in action_map.action_sets:
		var aset: OpenXRActionSet = aset_var as OpenXRActionSet
		if aset != null and aset.resource_name == "taros_gameplay":
			gameplay_set = aset
			break
	assert_not_null(gameplay_set, "taros_gameplay OpenXRActionSet exists")

	var found_actions: Dictionary = {}
	if gameplay_set != null:
		for act_var in gameplay_set.actions:
			var act: OpenXRAction = act_var as OpenXRAction
			if act != null:
				found_actions[act.resource_name] = int(act.action_type)

	for req_act: String in [
		"move", "turn", "attack_primary", "interact_use",
		"jump", "dodge_parry", "open_menu", "radial_wheel",
		"aim_pose", "grip_pose", "haptic"
	]:
		assert_true(found_actions.has(req_act), "taros_gameplay defines action '%s'" % req_act)

	assert_eq(int(found_actions.get("move", -1)), OpenXRAction.OPENXR_ACTION_VECTOR2, "move is Vector2")
	assert_eq(int(found_actions.get("turn", -1)), OpenXRAction.OPENXR_ACTION_VECTOR2, "turn is Vector2")
	assert_eq(int(found_actions.get("aim_pose", -1)), OpenXRAction.OPENXR_ACTION_POSE, "aim_pose is Pose")
	assert_eq(int(found_actions.get("grip_pose", -1)), OpenXRAction.OPENXR_ACTION_POSE, "grip_pose is Pose")
	assert_eq(int(found_actions.get("haptic", -1)), 4, "haptic is OpenXR Haptic output (4)")

	var profile_binding_counts: Dictionary = {}
	for ip_var in action_map.interaction_profiles:
		var ip: OpenXRInteractionProfile = ip_var as OpenXRInteractionProfile
		if ip != null:
			profile_binding_counts[ip.interaction_profile_path] = ip.bindings.size()

	var required_profiles: Array[String] = [
		"/interaction_profiles/oculus/touch_controller",
		"/interaction_profiles/valve/index_controller",
		"/interaction_profiles/htc/vive_controller",
		"/interaction_profiles/khr/simple_controller",
	]
	for prof_path: String in required_profiles:
		assert_true(profile_binding_counts.has(prof_path), "interaction profile bound: %s" % prof_path)
		assert_gt(float(profile_binding_counts.get(prof_path, 0)), 4.0, "profile %s has bindings" % prof_path)


func test_headless_desktop_fallback_zero_errors_and_haptics_noop() -> void:
	var settings: SettingsSystem = track_node(SettingsScript.new()) as SettingsSystem
	var player: PlayerController = track_child(PlayerScript.new()) as PlayerController
	var mgr: VRXRManager = track_child(VRXRManagerScript.new()) as VRXRManager
	player.vr_xr_manager = mgr
	mgr.setup(player, settings)

	assert_false(mgr.is_vr_active, "VR stays inactive on headless/desktop without attached HMD")
	assert_contains(mgr.runtime_status, "Desktop Mode", "runtime_status clearly indicates Desktop Mode")
	assert_contains(mgr.runtime_status, "Oculus / Meta Quest", "runtime_status mentions Oculus / Meta Quest readiness")
	assert_false(mgr.trigger_haptic("right", 0.5, 0.6, 0.08), "trigger_haptic is a safe false no-op on desktop")
	assert_false(mgr.recenter_vr_view(), "recenter_vr_view is a safe false no-op when inactive without rig")

	var frame: Dictionary = mgr.consume_vr_motion_frame()
	assert_false(bool(frame.get("active", true)), "consume_vr_motion_frame reports inactive on desktop")

	var headsets: Array[String] = VRXRManager.get_supported_headsets()
	assert_true(headsets.size() >= 4, "lists supported VR headset ecosystems")
	assert_contains(VRXRManager.get_supported_headsets_short(), "Oculus / Meta Quest", "short headsets list includes Oculus / Meta Quest")
	assert_contains(VRXRManager.get_supported_headsets_short(), "Valve Index", "short headsets list includes Valve Index")
	assert_contains(VRXRManager.get_supported_headsets_short(), "HTC Vive", "short headsets list includes HTC Vive")

	var summary: Dictionary = mgr.get_vr_status_summary()
	assert_false(bool(summary.get("is_vr_active", true)), "status summary reports is_vr_active == false")
	assert_eq(String(summary.get("action_map_path", "")), "res://openxr_action_map.tres", "status summary exposes action map path")


func test_simulated_vr_rig_hierarchy_world_hud_and_anchors() -> void:
	var prog: ProgressionSystem = track_node(ProgressionScript.new()) as ProgressionSystem
	prog.max_hp = 140.0
	prog.hp = 92.0
	prog.max_spirituality = 110.0
	prog.spirituality = 75.0
	prog.max_stamina = 100.0
	prog.stamina = 88.0

	var combat: CombatAndCraftingSystem = track_node(CombatScript.new()) as CombatAndCraftingSystem
	combat.active_slot = 3
	var story: StoryAndFactionSystem = track_node(StoryScript.new()) as StoryAndFactionSystem
	var settings: SettingsSystem = track_node(SettingsScript.new()) as SettingsSystem
	var player: PlayerController = track_child(PlayerScript.new()) as PlayerController
	var mgr: VRXRManager = track_child(VRXRManagerScript.new()) as VRXRManager

	mgr.setup(player, settings, prog, combat, story, null)
	var origin: XROrigin3D = mgr.simulate_vr_rig_build_for_test(player)

	assert_not_null(origin, "simulate_vr_rig_build_for_test builds XROrigin3D")
	assert_eq(origin.get_parent(), player, "XROrigin3D attaches cleanly under PlayerController")
	assert_true(mgr.xr_camera is XRCamera3D, "builds XRCamera3D")
	assert_true(mgr.left_controller is XRController3D, "builds LeftHand XRController3D")
	assert_true(mgr.right_controller is XRController3D, "builds RightHand XRController3D")
	assert_eq(String(mgr.left_controller.tracker), "left_hand", "LeftHand binds left_hand tracker")
	assert_eq(String(mgr.right_controller.tracker), "right_hand", "RightHand binds right_hand tracker")

	assert_not_null(mgr.left_grapple_shield_anchor, "LeftHand exposes LeftGrappleShieldAnchor")
	assert_not_null(mgr.right_weapon_mount, "RightHand exposes RightWeaponToolMount")
	assert_true(mgr.right_ui_laser_ray is RayCast3D, "RightHand exposes RightUILaserRay")
	assert_not_null(mgr.comfort_vignette_mesh, "XRCamera3D mounts peripheral comfort vignette")
	assert_not_null(mgr.teleport_arc_mesh, "XROrigin3D mounts parabolic teleport arc")
	assert_not_null(mgr.teleport_landing_ring, "XROrigin3D mounts teleport landing ring")

	assert_true(mgr.vr_hud_viewport is SubViewport, "World-Space VR HUD creates SubViewport")
	assert_true(mgr.vr_hud_quad is MeshInstance3D, "World-Space VR HUD creates floating 3D quad")
	assert_not_null(mgr.vr_hud_vitals_label, "World-Space VR HUD includes vitals readout")
	assert_contains(mgr.vr_hud_vitals_label.text, "HP 92/140", "World-Space VR HUD syncs live HP/Spirit/Stamina")
	assert_contains(mgr.vr_hud_weapon_label.text, "Grappling Hook", "World-Space VR HUD syncs active slot")
	assert_contains(mgr.vr_hud_compass_label.text, "Bearing:", "World-Space VR HUD displays compass bearing")

	assert_true(mgr.recenter_vr_view(), "recenter_vr_view succeeds when VR rig is built")
	mgr.teardown_vr_rig()
	assert_null(mgr.xr_origin, "teardown_vr_rig cleanly frees and nulls XROrigin3D")


func test_locomotion_snap_turn_teleport_arc_vignette_and_seated_offset() -> void:
	var mgr: VRXRManager = track_node(VRXRManagerScript.new()) as VRXRManager

	# 1. Snap turn angles (30°, 45°, 60°) & latch anti-spin hysteresis
	var snap45: Dictionary = mgr.compute_snap_turn_delta(0.88, "snap", 45.0, 0.016, false)
	assert_true(bool(snap45["triggered_snap"]) and bool(snap45["latched"]), "45° snap triggers and latches")
	assert_approx(float(snap45["yaw_delta_rad"]), -deg_to_rad(45.0), 0.001, "right stick snaps -45 degrees")

	var held45: Dictionary = mgr.compute_snap_turn_delta(0.92, "snap", 45.0, 0.016, true)
	assert_false(bool(held45["triggered_snap"]), "holding stick stays latched without repeated snaps")
	assert_approx(float(held45["yaw_delta_rad"]), 0.0, 0.0001, "latched stick produces zero extra yaw")

	var unlatch: Dictionary = mgr.compute_snap_turn_delta(0.10, "snap", 45.0, 0.016, true)
	assert_false(bool(unlatch["latched"]), "returning stick near center releases snap latch")

	var snap30_left: Dictionary = mgr.compute_snap_turn_delta(-0.80, "snap", 30.0, 0.016, false)
	assert_approx(float(snap30_left["yaw_delta_rad"]), deg_to_rad(30.0), 0.001, "left stick snaps +30 degrees")

	var snap60_right: Dictionary = mgr.compute_snap_turn_delta(0.95, "snap", 60.0, 0.016, false)
	assert_approx(float(snap60_right["yaw_delta_rad"]), -deg_to_rad(60.0), 0.001, "right stick snaps -60 degrees")

	# 2. Smooth turn mode
	var smooth_turn: Dictionary = mgr.compute_snap_turn_delta(0.80, "smooth", 45.0, 0.10, false)
	assert_false(bool(smooth_turn["latched"]), "smooth turn never latches")
	assert_lt(float(smooth_turn["yaw_delta_rad"]), -0.10, "smooth turn produces continuous negative yaw")

	# 3. Parabolic teleport arc calculation
	var arc: Dictionary = mgr.compute_teleport_arc_points(
		Vector3(0.0, 1.25, 0.0),
		Vector3(0.0, 0.30, -1.0).normalized(),
		8.8,
		19.6,
		28,
		0.045,
		0.0
	)
	assert_true(bool(arc["hit_floor"]), "parabolic teleport arc intersects ground floor_y=0")
	var pts: PackedVector3Array = arc["points"] as PackedVector3Array
	var landing: Vector3 = arc["landing_point"] as Vector3
	assert_true(pts.size() >= 5, "teleport arc generates smooth multi-segment trajectory")
	assert_approx(landing.y, 0.0, 0.001, "landing point rests exactly on floor_y")
	assert_lt(landing.z, -2.5, "teleport landing point projects forward along controller aim")

	# 4. Comfort vignette opacity
	assert_approx(mgr.compute_comfort_vignette_opacity(0.0, 0.0, true), 0.0, 0.001, "stationary vignette is transparent")
	var active_vig: float = mgr.compute_comfort_vignette_opacity(0.9, 0.8, true)
	assert_in_range(active_vig, 0.45, 0.68, "moving/turning comfort vignette ramps into anti-sickness range")
	assert_approx(mgr.compute_comfort_vignette_opacity(1.0, 1.0, false), 0.0, 0.001, "disabled comfort vignette stays 0")

	# 5. Seated mode & height offset + clamping
	mgr.apply_vr_settings({
		"vr_seated_mode": false,
		"vr_height_offset": 0.15,
		"vr_world_scale": 1.05,
		"vr_hud_distance": 2.1,
	})
	assert_approx(mgr.get_effective_height_offset(), 0.15, 0.001, "standing height offset equals vr_height_offset")

	mgr.apply_vr_settings({
		"vr_seated_mode": true,
		"vr_height_offset": 0.10,
		"vr_world_scale": 9.0,
		"vr_hud_distance": 0.2,
	})
	assert_approx(mgr.get_effective_height_offset(), 0.10 + VRXRManager.SEATED_EYE_LIFT_M, 0.001, "seated mode adds seated eye lift")
	assert_approx(mgr.vr_world_scale, 1.15, 0.001, "vr_world_scale clamps safely to 1.15 max")
	assert_approx(mgr.vr_hud_distance, 1.20, 0.001, "vr_hud_distance clamps safely to 1.20 min")


func test_vr_settings_persistence_and_settings_panel_ui() -> void:
	var cfg_path: String = track_user_path("user://test_taros_vr_settings_roundtrip.cfg")

	var s1: SettingsSystem = track_node(SettingsScript.new()) as SettingsSystem
	s1.vr_enabled = false
	s1.vr_locomotion_mode = "teleport"
	s1.vr_turn_mode = "smooth"
	s1.vr_snap_turn_angle = 60.0
	s1.vr_comfort_vignette = false
	s1.vr_seated_mode = true
	s1.vr_height_offset = -0.30
	s1.vr_world_scale = 1.10
	s1.vr_hud_distance = 2.50
	s1.save_settings(cfg_path)

	var s2: SettingsSystem = track_node(SettingsScript.new()) as SettingsSystem
	s2.load_settings(cfg_path)
	assert_false(s2.vr_enabled, "persists vr_enabled=false")
	assert_eq(s2.vr_locomotion_mode, "teleport", "persists vr_locomotion_mode=teleport")
	assert_eq(s2.vr_turn_mode, "smooth", "persists vr_turn_mode=smooth")
	assert_approx(s2.vr_snap_turn_angle, 60.0, 0.01, "persists vr_snap_turn_angle=60")
	assert_false(s2.vr_comfort_vignette, "persists vr_comfort_vignette=false")
	assert_true(s2.vr_seated_mode, "persists vr_seated_mode=true")
	assert_approx(s2.vr_height_offset, -0.30, 0.001, "persists vr_height_offset=-0.30")
	assert_approx(s2.vr_world_scale, 1.10, 0.001, "persists vr_world_scale=1.10")
	assert_approx(s2.vr_hud_distance, 2.50, 0.001, "persists vr_hud_distance=2.50")

	s2.reset_vr_defaults()
	assert_true(s2.vr_enabled and s2.vr_comfort_vignette and not s2.vr_seated_mode, "reset_vr_defaults restores comfort booleans")
	assert_eq(s2.vr_locomotion_mode, "smooth", "reset_vr_defaults restores smooth locomotion")
	assert_eq(s2.vr_turn_mode, "snap", "reset_vr_defaults restores snap turning")
	assert_approx(s2.vr_snap_turn_angle, 45.0, 0.01, "reset_vr_defaults restores 45° snap angle")
	assert_approx(s2.vr_world_scale, 1.0, 0.001, "reset_vr_defaults restores 1.0x world scale")
	assert_approx(s2.vr_hud_distance, 1.8, 0.001, "reset_vr_defaults restores 1.8m HUD distance")

	# Verify Pause & Settings UI tab exposes VR / XR (Oculus & OpenXR) controls
	var hud: HUDController = track_child(HUDScript.new()) as HUDController
	hud.settings_system = s2
	HUDSettingsPanelScript.build(hud)
	assert_true(hud._settings_tab_buttons.has("vr"), "HUDSettingsPanel includes 'vr' (VR / XR) tab button")
	HUDSettingsPanelScript.select_tab(hud, "vr")
	var vr_container: Control = hud._settings_tab_containers.get("vr", null) as Control
	assert_true(vr_container != null and vr_container.visible, "selecting 'vr' tab shows VR / XR settings container")

	var status_lbl: Label = _find_node_by_name_recursive(vr_container, "VRRuntimeStatusLabel") as Label
	var headsets_lbl: Label = _find_node_by_name_recursive(vr_container, "VRSupportedHeadsetsLabel") as Label
	var recenter_btn: Button = _find_node_by_name_recursive(vr_container, "RecenterVRViewButton") as Button
	assert_not_null(status_lbl, "VR settings tab renders VRRuntimeStatusLabel")
	assert_not_null(headsets_lbl, "VR settings tab renders VRSupportedHeadsetsLabel")
	assert_not_null(recenter_btn, "VR settings tab renders RecenterVRViewButton")
	if headsets_lbl != null:
		assert_contains(headsets_lbl.text, "Oculus / Meta Quest", "supported headsets UI lists Oculus / Meta Quest")


func test_player_controller_vr_motion_and_actions_isolation() -> void:
	var prog: ProgressionSystem = track_node(ProgressionScript.new()) as ProgressionSystem
	var combat: CombatAndCraftingSystem = track_node(CombatScript.new()) as CombatAndCraftingSystem
	var player: PlayerController = track_child(PlayerScript.new()) as PlayerController
	var mgr: VRXRManager = track_child(VRXRManagerScript.new()) as VRXRManager
	player.progression = prog
	player.combat = combat
	player.vr_xr_manager = mgr
	player.ui_blocking_input = false

	# When is_vr_active == false, pending VR motion is ignored
	mgr.is_vr_active = false
	var inactive_frame: Dictionary = mgr.consume_vr_motion_frame()
	assert_false(bool(inactive_frame["active"]), "VR motion frame inactive when is_vr_active == false")

	# Simulate active VR motion frame consumption
	mgr.is_vr_active = true
	mgr._pending_vr_move_vec = Vector2(0.0, -1.0)
	mgr._pending_vr_yaw_delta = -deg_to_rad(45.0)
	var active_frame: Dictionary = mgr.consume_vr_motion_frame()
	assert_true(bool(active_frame["active"]), "VR motion frame active when is_vr_active == true")
	assert_approx(float(active_frame["yaw_delta_rad"]), -deg_to_rad(45.0), 0.001, "delivers queued snap yaw delta")
	assert_approx(float(mgr.consume_vr_motion_frame()["yaw_delta_rad"]), 0.0, 0.0001, "yaw delta is consumed once without double-applying")
	mgr.is_vr_active = false
