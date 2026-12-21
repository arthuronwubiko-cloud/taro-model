class_name VRXRManager
extends Node

## OpenXR / VR Runtime & Comfort Manager for Legends of the Taros: The Day Has Come.
## Supports Oculus / Meta Quest (Quest 2, Quest 3, Quest Pro, Rift via Link/AirLink/VD/OpenXR),
## SteamVR / Valve Index, HTC Vive, Pico, Windows Mixed Reality, and Khronos OpenXR 1.0 headsets.
## Guarantees 100% graceful automatic desktop fallback with zero errors when no headset is present.

signal vr_session_started(runtime_name: String)
signal vr_session_ended
signal vr_settings_applied
signal vr_action_triggered(action_name: String)

const ACTION_MAP_PATH := "res://openxr_action_map.tres"
const LOCOMOTION_MODES: Array[String] = ["smooth", "teleport"]
const TURN_MODES: Array[String] = ["snap", "smooth"]
const SNAP_TURN_ANGLES: Array[float] = [30.0, 45.0, 60.0]

const DEFAULT_DESKTOP_STATUS := "Desktop Mode (OpenXR Ready — connect Oculus / Meta Quest / SteamVR headset)"
const DISABLED_DESKTOP_STATUS := "Desktop Mode (VR Disabled in Settings — OpenXR Ready)"
const SEATED_EYE_LIFT_M := 0.35
const BASE_STANDING_EYE_HEIGHT_M := 1.65
const SNAP_TURN_THRESHOLD := 0.65
const SNAP_TURN_RELEASE := 0.35
const SMOOTH_TURN_DEG_PER_SEC := 105.0

# Persisted VR / Comfort configuration (synced with SettingsSystem)
var vr_enabled: bool = true
var vr_locomotion_mode: String = "smooth"       # "smooth" or "teleport"
var vr_turn_mode: String = "snap"               # "snap" (default) or "smooth"
var vr_snap_turn_angle: float = 45.0            # 30.0, 45.0 (default), or 60.0 degrees
var vr_comfort_vignette: bool = true            # dark peripheral comfort ring while moving/turning
var vr_seated_mode: bool = false                # adds seated eye-level compensation
var vr_height_offset: float = 0.0               # -0.50 .. +0.50 meters
var vr_world_scale: float = 1.0                 # 0.85 .. 1.15
var vr_hud_distance: float = 1.8                # 1.20 .. 2.80 meters

# Live XR session state
var is_vr_active: bool = false
var runtime_name: String = "Desktop"
var runtime_status: String = DEFAULT_DESKTOP_STATUS
var xr_interface: XRInterface = null
var openxr_interface_available: bool = false

# References to game systems
var player: Node3D = null
var progression: Node = null
var combat_system: Node = null
var story_system: Node = null
var hud_controller: Node = null
var settings_system: Node = null

# Built 3D VR Rig nodes
var xr_origin: XROrigin3D = null
var xr_camera: XRCamera3D = null
var left_controller: XRController3D = null
var right_controller: XRController3D = null
var left_grapple_shield_anchor: Node3D = null
var right_weapon_mount: Node3D = null
var right_ui_laser_ray: RayCast3D = null
var right_ui_laser_beam: MeshInstance3D = null
var comfort_vignette_mesh: MeshInstance3D = null
var comfort_vignette_material: ShaderMaterial = null
var comfort_vignette_opacity: float = 0.0
var teleport_arc_mesh: MeshInstance3D = null
var teleport_landing_ring: MeshInstance3D = null

# World-Space VR HUD Panel
var vr_hud_anchor: Node3D = null
var vr_hud_viewport: SubViewport = null
var vr_hud_quad: MeshInstance3D = null
var vr_hud_vitals_label: Label = null
var vr_hud_compass_label: Label = null
var vr_hud_objective_label: Label = null
var vr_hud_weapon_label: Label = null

# Per-frame VR controller input state
var _snap_turn_latched: bool = false
var _teleport_aiming: bool = false
var _teleport_target_pos: Vector3 = Vector3.ZERO
var _teleport_target_valid: bool = false
var _prev_attack_pressed: bool = false
var _prev_interact_pressed: bool = false
var _prev_jump_pressed: bool = false
var _prev_dodge_pressed: bool = false
var _prev_menu_pressed: bool = false
var _prev_radial_pressed: bool = false
var _pending_vr_move_vec: Vector2 = Vector2.ZERO
var _pending_vr_yaw_delta: float = 0.0
var _hud_refresh_accum: float = 0.0
var _simulated_test_rig: bool = false
var full_body_avatar_enabled: bool = true
var _gauntlet_visuals: Array[MeshInstance3D] = []
var _has_sim_vr_targets: bool = false
var _sim_head_local: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, BASE_STANDING_EYE_HEIGHT_M, 0.0))
var _sim_left_hand_local: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.28, 1.15, -0.35))
var _sim_right_hand_local: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.28, 1.15, -0.35))
var _sim_left_grip: float = 0.0
var _sim_right_grip: float = 0.0


func _ready() -> void:
	_probe_openxr_interface_presence()
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	teardown_vr_rig()


func setup(
	p_player: Node3D,
	p_settings: Node = null,
	p_progression: Node = null,
	p_combat: Node = null,
	p_story: Node = null,
	p_hud: Node = null
) -> void:
	player = p_player
	settings_system = p_settings
	progression = p_progression
	combat_system = p_combat
	story_system = p_story
	hud_controller = p_hud
	if settings_system != null:
		apply_vr_settings(settings_system)
		if settings_system.has_signal("settings_changed"):
			var cb := Callable(self, "_on_external_settings_changed")
			if not settings_system.is_connected("settings_changed", cb):
				settings_system.connect("settings_changed", cb)
	_probe_openxr_interface_presence()
	try_initialize_vr()


func _on_external_settings_changed() -> void:
	if settings_system != null:
		apply_vr_settings(settings_system)


func _probe_openxr_interface_presence() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	openxr_interface_available = (xr_interface != null)


static func is_headless_environment() -> bool:
	var ds_name: String = DisplayServer.get_name().to_lower()
	return ds_name == "headless" or ds_name == "dummy"


static func _cli_requested_xr_off() -> bool:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		var a: String = String(all_args[i]).to_lower()
		if a == "--xr-mode=off":
			return true
		if a == "--xr-mode" and i + 1 < all_args.size() and String(all_args[i + 1]).to_lower() == "off":
			return true
	return false


## Safely attempts to start or attach to an OpenXR session when vr_enabled is true and non-headless.
## Never emits errors or breaks flat desktop rendering when no headset/runtime is connected.
func try_initialize_vr() -> bool:
	_probe_openxr_interface_presence()
	if not vr_enabled or _cli_requested_xr_off():
		if is_vr_active:
			shutdown_vr_session()
		is_vr_active = false
		runtime_name = "Desktop"
		runtime_status = DISABLED_DESKTOP_STATUS
		return false

	if is_headless_environment():
		is_vr_active = false
		runtime_name = "Desktop (Headless)"
		runtime_status = DEFAULT_DESKTOP_STATUS
		return false

	if xr_interface == null:
		is_vr_active = false
		runtime_name = "Desktop"
		runtime_status = DEFAULT_DESKTOP_STATUS
		return false

	var initialized_ok: bool = xr_interface.is_initialized()
	if not initialized_ok:
		# Note: When project.godot sets xr/openxr/enabled=false (default desktop-safe mode)
		# and Godot was not launched with `--xr-mode on`, OpenXRInterface.initialize() returns
		# false silently with zero stderr errors. When launched with `--xr-mode on` and an active
		# Oculus / Meta Quest Link / SteamVR runtime, initialize() succeeds and enters stereo VR.
		initialized_ok = xr_interface.initialize()

	if not initialized_ok:
		is_vr_active = false
		runtime_name = "Desktop"
		runtime_status = DEFAULT_DESKTOP_STATUS
		return false

	is_vr_active = true
	runtime_name = _detect_active_runtime_label()
	runtime_status = "VR Active — %s (%s locomotion, %s turn)" % [
		runtime_name,
		vr_locomotion_mode.capitalize(),
		("%d° Snap" % int(round(vr_snap_turn_angle))) if vr_turn_mode == "snap" else "Smooth"
	]

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.use_xr = true
	if not is_headless_environment():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	XRServer.world_scale = vr_world_scale

	_build_or_attach_vr_rig(player)
	_sync_rig_parameters()
	set_process(true)
	set_physics_process(true)
	vr_session_started.emit(runtime_name)
	return true


func shutdown_vr_session() -> void:
	var was_active: bool = is_vr_active
	is_vr_active = false
	_pending_vr_move_vec = Vector2.ZERO
	_pending_vr_yaw_delta = 0.0
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.use_xr = false
	teardown_vr_rig()
	if player != null and is_instance_valid(player):
		var desktop_cam: Camera3D = player.get("camera") as Camera3D
		if desktop_cam != null and is_instance_valid(desktop_cam):
			desktop_cam.current = true
	set_process(false)
	set_physics_process(false)
	runtime_name = "Desktop"
	runtime_status = DEFAULT_DESKTOP_STATUS if vr_enabled else DISABLED_DESKTOP_STATUS
	if was_active:
		vr_session_ended.emit()


func _detect_active_runtime_label() -> String:
	if xr_interface != null and xr_interface.has_method("get_system_info"):
		var info_var: Variant = xr_interface.call("get_system_info")
		if info_var is Dictionary:
			var info: Dictionary = info_var as Dictionary
			var rt_name: String = String(info.get("XRRuntimeName", info.get("OpenXRRuntimeName", ""))).strip_edges()
			if not rt_name.is_empty():
				return rt_name
	return "OpenXR (Oculus / Meta Quest / SteamVR)"


## Builds the complete VR rig in deterministic test mode without requiring an attached HMD.
func simulate_vr_rig_build_for_test(attach_target: Node3D = null) -> XROrigin3D:
	_simulated_test_rig = true
	var parent_target: Node3D = attach_target if attach_target != null else player
	_build_or_attach_vr_rig(parent_target)
	_sync_rig_parameters()
	_refresh_world_hud_contents()
	return xr_origin


func _build_or_attach_vr_rig(attach_target: Node3D = null) -> void:
	if xr_origin != null and is_instance_valid(xr_origin):
		if attach_target != null and xr_origin.get_parent() != attach_target:
			if xr_origin.get_parent() != null:
				xr_origin.get_parent().remove_child(xr_origin)
			attach_target.add_child(xr_origin)
		return

	xr_origin = XROrigin3D.new()
	xr_origin.name = "VROrigin3D"
	xr_origin.world_scale = vr_world_scale
	if attach_target != null and is_instance_valid(attach_target):
		attach_target.add_child(xr_origin)
	elif is_inside_tree():
		add_child(xr_origin)

	# 1. XRCamera3D + Peripheral Comfort Vignette
	xr_camera = XRCamera3D.new()
	xr_camera.name = "VRCamera3D"
	xr_camera.position = Vector3(0.0, BASE_STANDING_EYE_HEIGHT_M + get_effective_height_offset(), 0.0)
	xr_camera.near = 0.05
	xr_camera.far = 1400.0
	xr_origin.add_child(xr_camera)
	_build_comfort_vignette(xr_camera)

	# 2. Left Hand XRController3D (Locomotion, Grapple / Shield Anchor)
	left_controller = XRController3D.new()
	left_controller.name = "LeftHand"
	left_controller.tracker = &"left_hand"
	left_controller.pose = &"aim"
	left_controller.position = Vector3(-0.28, 1.15 + get_effective_height_offset(), -0.35)
	xr_origin.add_child(left_controller)
	_build_arcane_hand_visual(left_controller, "Left", Color(0.24, 0.78, 0.96))
	left_grapple_shield_anchor = Node3D.new()
	left_grapple_shield_anchor.name = "LeftGrappleShieldAnchor"
	left_grapple_shield_anchor.position = Vector3(0.0, 0.02, -0.08)
	left_controller.add_child(left_grapple_shield_anchor)

	# 3. Right Hand XRController3D (Primary Attack, Weapon/Tool Mount, UI Laser Ray)
	right_controller = XRController3D.new()
	right_controller.name = "RightHand"
	right_controller.tracker = &"right_hand"
	right_controller.pose = &"aim"
	right_controller.position = Vector3(0.28, 1.15 + get_effective_height_offset(), -0.35)
	xr_origin.add_child(right_controller)
	_build_arcane_hand_visual(right_controller, "Right", Color(0.86, 0.68, 0.26))

	right_weapon_mount = Node3D.new()
	right_weapon_mount.name = "RightWeaponToolMount"
	right_weapon_mount.position = Vector3(0.0, 0.02, -0.10)
	right_controller.add_child(right_weapon_mount)

	right_ui_laser_ray = RayCast3D.new()
	right_ui_laser_ray.name = "RightUILaserRay"
	right_ui_laser_ray.target_position = Vector3(0.0, 0.0, -6.0)
	right_ui_laser_ray.enabled = true
	right_controller.add_child(right_ui_laser_ray)

	right_ui_laser_beam = MeshInstance3D.new()
	right_ui_laser_beam.name = "RightUILaserBeam"
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.003
	beam_cyl.bottom_radius = 0.003
	beam_cyl.height = 2.4
	beam_cyl.radial_segments = 8
	right_ui_laser_beam.mesh = beam_cyl
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(0.88, 0.74, 0.34, 0.45)
	right_ui_laser_beam.material_override = beam_mat
	right_ui_laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	right_controller.add_child(right_ui_laser_beam)
	right_ui_laser_beam.rotation_degrees.x = 90.0
	right_ui_laser_beam.position = Vector3(0.0, 0.0, -1.2)

	# 4. Teleport Locomotion Parabolic Arc & Ground Landing Ring
	_build_teleport_indicators(xr_origin)

	# 5. World-Space Floating VR HUD Panel (SubViewport + QuadMesh with lazy follow)
	_build_world_space_hud(xr_origin)
	_sync_full_body_vr_avatar_visibility(true)


func _build_arcane_hand_visual(ctrl: XRController3D, side_label: String, accent_col: Color) -> void:
	var gauntlet := MeshInstance3D.new()
	gauntlet.name = side_label + "ArcaneGauntlet"
	var cuff_mesh := BoxMesh.new()
	cuff_mesh.size = Vector3(0.075, 0.055, 0.14)
	gauntlet.mesh = cuff_mesh
	gauntlet.position = Vector3(0.0, -0.01, 0.03)
	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.13, 0.15, 0.20)
	cuff_mat.metallic = 0.65
	cuff_mat.roughness = 0.32
	gauntlet.material_override = cuff_mat
	gauntlet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctrl.add_child(gauntlet)
	_gauntlet_visuals.append(gauntlet)

	var orb := MeshInstance3D.new()
	orb.name = side_label + "ArcaneOrb"
	var sph := SphereMesh.new()
	sph.radius = 0.024
	sph.height = 0.048
	sph.radial_segments = 12
	sph.rings = 6
	orb.mesh = sph
	orb.position = Vector3(0.0, 0.018, -0.045)
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = accent_col
	orb_mat.emission_enabled = true
	orb_mat.emission = accent_col
	orb_mat.emission_energy_multiplier = 1.6
	orb.material_override = orb_mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctrl.add_child(orb)


func _build_comfort_vignette(cam: XRCamera3D) -> void:
	comfort_vignette_mesh = MeshInstance3D.new()
	comfort_vignette_mesh.name = "VRComfortVignette"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	comfort_vignette_mesh.mesh = qm
	comfort_vignette_mesh.position = Vector3(0.0, 0.0, -0.14)
	comfort_vignette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix;
uniform float vignette_opacity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV * 2.0 - vec2(1.0);
	float r = length(uv);
	float mask = smoothstep(0.48, 0.96, r);
	ALBEDO = vec3(0.02, 0.02, 0.03);
	ALPHA = clamp(mask * vignette_opacity, 0.0, 0.88);
}
"""
	comfort_vignette_material = ShaderMaterial.new()
	comfort_vignette_material.shader = sh
	comfort_vignette_material.set_shader_parameter("vignette_opacity", 0.0)
	comfort_vignette_mesh.material_override = comfort_vignette_material
	comfort_vignette_mesh.visible = vr_comfort_vignette
	cam.add_child(comfort_vignette_mesh)


func _build_teleport_indicators(origin_node: XROrigin3D) -> void:
	teleport_arc_mesh = MeshInstance3D.new()
	teleport_arc_mesh.name = "VRTeleportArc"
	teleport_arc_mesh.mesh = ImmediateMesh.new()
	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	arc_mat.albedo_color = Color(0.32, 0.88, 0.98, 0.85)
	teleport_arc_mesh.material_override = arc_mat
	teleport_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teleport_arc_mesh.visible = false
	origin_node.add_child(teleport_arc_mesh)

	teleport_landing_ring = MeshInstance3D.new()
	teleport_landing_ring.name = "VRTeleportLandingRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.34
	ring_mesh.outer_radius = 0.44
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 10
	teleport_landing_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.88, 0.72, 0.28, 0.85)
	teleport_landing_ring.material_override = ring_mat
	teleport_landing_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teleport_landing_ring.visible = false
	origin_node.add_child(teleport_landing_ring)


func _build_world_space_hud(origin_node: XROrigin3D) -> void:
	vr_hud_viewport = SubViewport.new()
	vr_hud_viewport.name = "VRWorldHUDViewport"
	vr_hud_viewport.size = Vector2i(640, 240)
	vr_hud_viewport.transparent_bg = true
	vr_hud_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vr_hud_viewport.gui_disable_input = true

	var panel := PanelContainer.new()
	panel.name = "VRHUDCard"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.82)
	sb.border_color = Color(0.78, 0.61, 0.24, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)

	var top_row := HBoxContainer.new()
	var title_lbl := Label.new()
	title_lbl.text = "LEGENDS OF THE TAROS · XR HUD"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.42))
	title_lbl.add_theme_font_size_override("font_size", 16)
	top_row.add_child(title_lbl)

	vr_hud_compass_label = Label.new()
	vr_hud_compass_label.name = "VRHUDCompassLabel"
	vr_hud_compass_label.text = "Bearing: N (000°)"
	vr_hud_compass_label.add_theme_color_override("font_color", Color(0.68, 0.88, 0.98))
	vr_hud_compass_label.add_theme_font_size_override("font_size", 16)
	top_row.add_child(vr_hud_compass_label)
	vbox.add_child(top_row)

	vr_hud_vitals_label = Label.new()
	vr_hud_vitals_label.name = "VRHUDVitalsLabel"
	vr_hud_vitals_label.text = "HP 100/100  |  Spirit 100/100  |  Stamina 100/100"
	vr_hud_vitals_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.97))
	vr_hud_vitals_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(vr_hud_vitals_label)

	vr_hud_weapon_label = Label.new()
	vr_hud_weapon_label.name = "VRHUDWeaponLabel"
	vr_hud_weapon_label.text = "Active Slot: [1] Melee & Arcane Arts"
	vr_hud_weapon_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.64))
	vr_hud_weapon_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(vr_hud_weapon_label)

	vr_hud_objective_label = Label.new()
	vr_hud_objective_label.name = "VRHUDObjectiveLabel"
	vr_hud_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	vr_hud_objective_label.text = "Objective: Explore Dawnlight Sanctuary & awaken your Path."
	vr_hud_objective_label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.92))
	vr_hud_objective_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(vr_hud_objective_label)

	panel.add_child(vbox)
	vr_hud_viewport.add_child(panel)
	origin_node.add_child(vr_hud_viewport)

	vr_hud_anchor = Node3D.new()
	vr_hud_anchor.name = "VRWorldHUDAnchor"
	vr_hud_anchor.position = Vector3(0.0, BASE_STANDING_EYE_HEIGHT_M - 0.12 + get_effective_height_offset(), -vr_hud_distance)

	vr_hud_quad = MeshInstance3D.new()
	vr_hud_quad.name = "VRWorldHUDQuad"
	var hud_qm := QuadMesh.new()
	hud_qm.size = Vector2(0.96, 0.36)
	vr_hud_quad.mesh = hud_qm
	var hud_mat := StandardMaterial3D.new()
	hud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hud_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not is_headless_environment():
		hud_mat.albedo_texture = vr_hud_viewport.get_texture()
	vr_hud_quad.material_override = hud_mat
	vr_hud_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vr_hud_anchor.add_child(vr_hud_quad)
	origin_node.add_child(vr_hud_anchor)


## Cleanly nulls mesh references before freeing to prevent Godot 4.3 dummy-renderer RID warnings.
func teardown_vr_rig() -> void:
	_sync_full_body_vr_avatar_visibility(false)
	_simulated_test_rig = false
	_has_sim_vr_targets = false
	_gauntlet_visuals.clear()
	if vr_hud_viewport != null and is_instance_valid(vr_hud_viewport):
		vr_hud_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vr_hud_viewport.world_3d = null
	if xr_origin != null and is_instance_valid(xr_origin):
		_null_meshes_recursive(xr_origin)
		var p: Node = xr_origin.get_parent()
		if p != null and is_instance_valid(p):
			p.remove_child(xr_origin)
		xr_origin.free()
	xr_origin = null
	xr_camera = null
	left_controller = null
	right_controller = null
	left_grapple_shield_anchor = null
	right_weapon_mount = null
	right_ui_laser_ray = null
	right_ui_laser_beam = null
	comfort_vignette_mesh = null
	comfort_vignette_material = null
	teleport_arc_mesh = null
	teleport_landing_ring = null
	vr_hud_anchor = null
	vr_hud_viewport = null
	vr_hud_quad = null
	vr_hud_vitals_label = null
	vr_hud_compass_label = null
	vr_hud_objective_label = null
	vr_hud_weapon_label = null


func _sync_full_body_vr_avatar_visibility(entering_vr: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var rig_obj: Node = player.get("humanoid_rig") as Node
	if rig_obj != null and is_instance_valid(rig_obj):
		if entering_vr and full_body_avatar_enabled:
			var av: Node3D = player.get("avatar_root") as Node3D
			if av != null and is_instance_valid(av):
				av.visible = true
			if rig_obj is Node3D:
				(rig_obj as Node3D).visible = true
			if rig_obj.has_method("set_head_visible_for_vr"):
				rig_obj.call("set_head_visible_for_vr", false)
			for gv in _gauntlet_visuals:
				if gv != null and is_instance_valid(gv):
					gv.visible = false
		else:
			if rig_obj.has_method("set_head_visible_for_vr"):
				rig_obj.call("set_head_visible_for_vr", true)
			for gv in _gauntlet_visuals:
				if gv != null and is_instance_valid(gv):
					gv.visible = true


func set_simulated_vr_targets(
	head_local: Transform3D,
	left_hand_local: Transform3D,
	right_hand_local: Transform3D,
	left_grip: float = 0.0,
	right_grip: float = 0.0
) -> void:
	_has_sim_vr_targets = true
	_sim_head_local = head_local
	_sim_left_hand_local = left_hand_local
	_sim_right_hand_local = right_hand_local
	_sim_left_grip = clampf(left_grip, 0.0, 1.0)
	_sim_right_grip = clampf(right_grip, 0.0, 1.0)
	if xr_camera != null and is_instance_valid(xr_camera):
		xr_camera.transform = head_local
	if left_controller != null and is_instance_valid(left_controller):
		left_controller.transform = left_hand_local
	if right_controller != null and is_instance_valid(right_controller):
		right_controller.transform = right_hand_local


func get_vr_body_pose_targets() -> Dictionary:
	var active_now: bool = full_body_avatar_enabled and (is_vr_active or (_simulated_test_rig and _has_sim_vr_targets))
	if not active_now:
		return {"active": false}
	var standing_eye: float = BASE_STANDING_EYE_HEIGHT_M + get_effective_height_offset()
	var head_xf: Transform3D = _sim_head_local
	var l_xf: Transform3D = _sim_left_hand_local
	var r_xf: Transform3D = _sim_right_hand_local
	var l_grip: float = _sim_left_grip
	var r_grip: float = _sim_right_grip
	if is_vr_active and xr_camera != null and left_controller != null and right_controller != null:
		head_xf = xr_camera.transform
		l_xf = left_controller.transform
		r_xf = right_controller.transform
		l_grip = maxf(left_controller.get_float(&"grip"), left_controller.get_float(&"interact_use"))
		r_grip = maxf(right_controller.get_float(&"grip"), right_controller.get_float(&"attack_primary"))
	elif not _has_sim_vr_targets and xr_camera != null and left_controller != null and right_controller != null:
		head_xf = xr_camera.transform
		l_xf = left_controller.transform
		r_xf = right_controller.transform
	var crouch_ratio: float = clampf((standing_eye - head_xf.origin.y) / 0.65, 0.0, 1.0)
	var on_floor_v: bool = true
	if player != null and player is CharacterBody3D:
		on_floor_v = (player as CharacterBody3D).is_on_floor()
	return {
		"active": true,
		"standing_eye_height": standing_eye,
		"head_local": head_xf,
		"left_hand_local": l_xf,
		"right_hand_local": r_xf,
		"left_grip": l_grip,
		"right_grip": r_grip,
		"crouch_ratio": crouch_ratio,
		"on_floor": on_floor_v,
	}


static func _null_meshes_recursive(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	for c in n.get_children():
		_null_meshes_recursive(c)
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		mi.material_override = null
		mi.mesh = null


func apply_vr_settings(settings_or_dict: Variant) -> void:
	if settings_or_dict == null:
		return
	var prev_enabled: bool = vr_enabled
	if settings_or_dict is Dictionary:
		var d: Dictionary = settings_or_dict as Dictionary
		if d.has("vr_enabled"):
			vr_enabled = bool(d["vr_enabled"])
		if d.has("vr_locomotion_mode"):
			vr_locomotion_mode = _sanitize_locomotion_mode(String(d["vr_locomotion_mode"]))
		if d.has("vr_turn_mode"):
			vr_turn_mode = _sanitize_turn_mode(String(d["vr_turn_mode"]))
		if d.has("vr_snap_turn_angle"):
			vr_snap_turn_angle = _sanitize_snap_angle(float(d["vr_snap_turn_angle"]))
		if d.has("vr_comfort_vignette"):
			vr_comfort_vignette = bool(d["vr_comfort_vignette"])
		if d.has("vr_seated_mode"):
			vr_seated_mode = bool(d["vr_seated_mode"])
		if d.has("vr_height_offset"):
			vr_height_offset = clampf(float(d["vr_height_offset"]), -0.5, 0.5)
		if d.has("vr_world_scale"):
			vr_world_scale = clampf(float(d["vr_world_scale"]), 0.85, 1.15)
		if d.has("vr_hud_distance"):
			vr_hud_distance = clampf(float(d["vr_hud_distance"]), 1.2, 2.8)
	elif settings_or_dict is Object:
		var obj: Object = settings_or_dict as Object
		if "vr_enabled" in obj:
			vr_enabled = bool(obj.get("vr_enabled"))
		if "vr_locomotion_mode" in obj:
			vr_locomotion_mode = _sanitize_locomotion_mode(String(obj.get("vr_locomotion_mode")))
		if "vr_turn_mode" in obj:
			vr_turn_mode = _sanitize_turn_mode(String(obj.get("vr_turn_mode")))
		if "vr_snap_turn_angle" in obj:
			vr_snap_turn_angle = _sanitize_snap_angle(float(obj.get("vr_snap_turn_angle")))
		if "vr_comfort_vignette" in obj:
			vr_comfort_vignette = bool(obj.get("vr_comfort_vignette"))
		if "vr_seated_mode" in obj:
			vr_seated_mode = bool(obj.get("vr_seated_mode"))
		if "vr_height_offset" in obj:
			vr_height_offset = clampf(float(obj.get("vr_height_offset")), -0.5, 0.5)
		if "vr_world_scale" in obj:
			vr_world_scale = clampf(float(obj.get("vr_world_scale")), 0.85, 1.15)
		if "vr_hud_distance" in obj:
			vr_hud_distance = clampf(float(obj.get("vr_hud_distance")), 1.2, 2.8)

	_sync_rig_parameters()

	if prev_enabled != vr_enabled and not _simulated_test_rig:
		if vr_enabled and not is_vr_active:
			try_initialize_vr()
		elif not vr_enabled and is_vr_active:
			shutdown_vr_session()
		else:
			runtime_status = DEFAULT_DESKTOP_STATUS if vr_enabled else DISABLED_DESKTOP_STATUS
	elif is_vr_active:
		runtime_status = "VR Active — %s (%s locomotion, %s turn)" % [
			runtime_name,
			vr_locomotion_mode.capitalize(),
			("%d° Snap" % int(round(vr_snap_turn_angle))) if vr_turn_mode == "snap" else "Smooth"
		]
	else:
		runtime_status = DEFAULT_DESKTOP_STATUS if vr_enabled else DISABLED_DESKTOP_STATUS

	vr_settings_applied.emit()


static func _sanitize_locomotion_mode(raw: String) -> String:
	var s: String = raw.to_lower().strip_edges()
	return s if LOCOMOTION_MODES.has(s) else "smooth"


static func _sanitize_turn_mode(raw: String) -> String:
	var s: String = raw.to_lower().strip_edges()
	return s if TURN_MODES.has(s) else "snap"


static func _sanitize_snap_angle(deg: float) -> float:
	var best: float = 45.0
	var best_diff: float = 999.0
	for candidate: float in SNAP_TURN_ANGLES:
		var d: float = absf(deg - candidate)
		if d < best_diff:
			best_diff = d
			best = candidate
	return best


func get_effective_height_offset() -> float:
	return clampf(vr_height_offset, -0.5, 0.5) + (SEATED_EYE_LIFT_M if vr_seated_mode else 0.0)


func _sync_rig_parameters() -> void:
	if is_vr_active or _simulated_test_rig:
		XRServer.world_scale = vr_world_scale
	if xr_origin != null and is_instance_valid(xr_origin):
		xr_origin.world_scale = vr_world_scale
		xr_origin.position.y = get_effective_height_offset()
	if comfort_vignette_mesh != null and is_instance_valid(comfort_vignette_mesh):
		comfort_vignette_mesh.visible = vr_comfort_vignette
		if not vr_comfort_vignette and comfort_vignette_material != null:
			comfort_vignette_opacity = 0.0
			comfort_vignette_material.set_shader_parameter("vignette_opacity", 0.0)
	if vr_hud_anchor != null and is_instance_valid(vr_hud_anchor) and xr_camera != null and is_instance_valid(xr_camera):
		var fwd: Vector3 = -xr_camera.transform.basis.z.normalized()
		if fwd.length_squared() < 0.001:
			fwd = Vector3.FORWARD
		vr_hud_anchor.position = xr_camera.position + fwd * vr_hud_distance + Vector3(0.0, -0.10, 0.0)


## Recenters the VR HMD pose onto the player body and re-aligns the floating world HUD.
func recenter_vr_view() -> bool:
	if is_vr_active:
		XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	if xr_origin != null and is_instance_valid(xr_origin):
		xr_origin.position = Vector3(0.0, get_effective_height_offset(), 0.0)
		_sync_rig_parameters()
		return true
	return is_vr_active


## Triggers an OpenXR controller haptic pulse when VR is active (safe no-op on flat desktop).
func trigger_haptic(hand: String = "right", frequency: float = 0.5, amplitude: float = 0.6, duration: float = 0.08) -> bool:
	if not is_vr_active or xr_interface == null or not xr_interface.is_initialized():
		return false
	var tracker_path: String = "/user/hand/left" if hand.to_lower().begins_with("l") else "/user/hand/right"
	var dur_nsec: int = maxi(1, int(round(clampf(duration, 0.01, 1.0) * 1_000_000_000.0)))
	xr_interface.trigger_haptic_pulse(
		"haptic",
		StringName(tracker_path),
		clampf(frequency, 0.0, 300.0),
		clampf(amplitude, 0.0, 1.0),
		dur_nsec,
		0
	)
	return true


## Pure deterministic snap / smooth turn calculator (unit-tested in headless CI).
func compute_snap_turn_delta(
	stick_x: float,
	turn_mode_override: String = "",
	snap_angle_override: float = -1.0,
	delta: float = 0.016,
	was_latched: bool = false
) -> Dictionary:
	var mode: String = _sanitize_turn_mode(turn_mode_override if not turn_mode_override.is_empty() else vr_turn_mode)
	var angle_deg: float = _sanitize_snap_angle(snap_angle_override if snap_angle_override > 0.0 else vr_snap_turn_angle)

	if mode == "smooth":
		var yaw_rad: float = 0.0
		if absf(stick_x) > 0.14:
			yaw_rad = -stick_x * deg_to_rad(SMOOTH_TURN_DEG_PER_SEC) * maxf(0.0, delta)
		return {
			"yaw_delta_rad": yaw_rad,
			"latched": false,
			"triggered_snap": false,
		}

	# Snap turn mode (prevents VR motion sickness)
	var latched: bool = was_latched
	var yaw_step: float = 0.0
	var snapped: bool = false
	if latched:
		if absf(stick_x) < SNAP_TURN_RELEASE:
			latched = false
	elif absf(stick_x) >= SNAP_TURN_THRESHOLD:
		yaw_step = -signf(stick_x) * deg_to_rad(angle_deg)
		latched = true
		snapped = true

	return {
		"yaw_delta_rad": yaw_step,
		"latched": latched,
		"triggered_snap": snapped,
	}


## Pure deterministic parabolic teleport arc & landing solver (unit-tested in headless CI).
func compute_teleport_arc_points(
	origin: Vector3,
	forward_dir: Vector3,
	initial_speed: float = 8.5,
	gravity: float = 19.6,
	max_steps: int = 26,
	step_dt: float = 0.045,
	floor_y: float = 0.0
) -> Dictionary:
	var pts := PackedVector3Array()
	var dir: Vector3 = forward_dir.normalized() if forward_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var vel: Vector3 = dir * maxf(1.0, initial_speed)
	var cur: Vector3 = origin
	pts.append(cur)
	var hit_floor: bool = false
	var landing: Vector3 = cur
	var steps: int = clampi(max_steps, 4, 64)
	var dt: float = maxf(0.005, step_dt)
	var g: float = maxf(0.1, gravity)

	for _i in range(steps):
		var next_pos: Vector3 = cur + vel * dt
		vel.y -= g * dt
		if next_pos.y <= floor_y and cur.y >= floor_y:
			var denom: float = cur.y - next_pos.y
			var t_frac: float = clampf((cur.y - floor_y) / denom, 0.0, 1.0) if absf(denom) > 0.00001 else 1.0
			landing = cur.lerp(next_pos, t_frac)
			landing.y = floor_y
			pts.append(landing)
			hit_floor = true
			break
		pts.append(next_pos)
		cur = next_pos
		landing = cur

	return {
		"points": pts,
		"landing_point": landing,
		"hit_floor": hit_floor,
	}


## Pure deterministic comfort vignette target opacity calculator.
func compute_comfort_vignette_opacity(
	move_speed_ratio: float,
	turn_activity: float,
	enabled: bool = true
) -> float:
	if not enabled:
		return 0.0
	var move_term: float = clampf(move_speed_ratio, 0.0, 1.0) * 0.55
	var turn_term: float = clampf(absf(turn_activity), 0.0, 1.0) * 0.65
	return clampf(maxf(move_term, turn_term), 0.0, 0.68)


static func get_supported_headsets() -> Array[String]:
	return [
		"Oculus / Meta Quest (Quest 2, Quest 3, Quest Pro, Rift via Link / AirLink / Virtual Desktop / OpenXR)",
		"Valve Index & SteamVR OpenXR Headsets",
		"HTC Vive, Vive Pro & Vive Focus",
		"Pico 4 & Windows Mixed Reality",
		"Khronos OpenXR 1.0 Compatible Headsets",
	]


static func get_supported_headsets_short() -> String:
	return "Oculus / Meta Quest, Valve Index, HTC Vive, Pico & OpenXR"


func get_vr_status_summary() -> Dictionary:
	return {
		"is_vr_active": is_vr_active,
		"vr_enabled": vr_enabled,
		"runtime_name": runtime_name,
		"runtime_status": runtime_status,
		"openxr_interface_present": openxr_interface_available,
		"action_map_path": ACTION_MAP_PATH,
		"locomotion_mode": vr_locomotion_mode,
		"turn_mode": vr_turn_mode,
		"snap_turn_angle": vr_snap_turn_angle,
		"comfort_vignette": vr_comfort_vignette,
		"seated_mode": vr_seated_mode,
		"height_offset": vr_height_offset,
		"effective_height_offset": get_effective_height_offset(),
		"world_scale": vr_world_scale,
		"hud_distance": vr_hud_distance,
		"supported_headsets": get_supported_headsets(),
		"supported_headsets_short": get_supported_headsets_short(),
	}


## Consumed by PlayerController._physics_process when is_vr_active is true.
func consume_vr_motion_frame() -> Dictionary:
	if not is_vr_active:
		return {"active": false, "move_vec": Vector2.ZERO, "yaw_delta_rad": 0.0}
	var out := {
		"active": true,
		"move_vec": _pending_vr_move_vec,
		"yaw_delta_rad": _pending_vr_yaw_delta,
	}
	_pending_vr_yaw_delta = 0.0
	return out


func _process(delta: float) -> void:
	if not is_vr_active:
		return
	_update_lazy_follow_hud(delta)
	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.15:
		_hud_refresh_accum = 0.0
		_refresh_world_hud_contents()


func _physics_process(delta: float) -> void:
	if not is_vr_active or left_controller == null or right_controller == null:
		_pending_vr_move_vec = Vector2.ZERO
		_pending_vr_yaw_delta = 0.0
		return

	# 1. Locomotion (Smooth vs Parabolic Teleport)
	var raw_move: Vector2 = left_controller.get_vector2(&"move")
	# OpenXR thumbstick +Y is forward; PlayerController input_vec -Y is forward.
	var stick_move := Vector2(raw_move.x, -raw_move.y)
	if vr_locomotion_mode == "teleport":
		_pending_vr_move_vec = Vector2.ZERO
		_update_teleport_locomotion(raw_move)
	else:
		_hide_teleport_indicators()
		_pending_vr_move_vec = stick_move.limit_length(1.0) if stick_move.length() > 0.12 else Vector2.ZERO

	# 2. Snap / Smooth Turning
	var raw_turn: Vector2 = right_controller.get_vector2(&"turn")
	var turn_res: Dictionary = compute_snap_turn_delta(raw_turn.x, vr_turn_mode, vr_snap_turn_angle, delta, _snap_turn_latched)
	_snap_turn_latched = bool(turn_res["latched"])
	var yaw_step: float = float(turn_res["yaw_delta_rad"])
	_pending_vr_yaw_delta += yaw_step
	if bool(turn_res["triggered_snap"]):
		trigger_haptic("right", 0.35, 0.25, 0.03)

	# 3. Comfort Vignette
	var move_ratio: float = _pending_vr_move_vec.length()
	var turn_ratio: float = 1.0 if bool(turn_res["triggered_snap"]) else clampf(absf(raw_turn.x), 0.0, 1.0)
	var target_vig: float = compute_comfort_vignette_opacity(move_ratio, turn_ratio if absf(raw_turn.x) > 0.15 else 0.0, vr_comfort_vignette)
	comfort_vignette_opacity = move_toward(comfort_vignette_opacity, target_vig, delta * 4.5)
	if comfort_vignette_material != null:
		comfort_vignette_material.set_shader_parameter("vignette_opacity", comfort_vignette_opacity)

	# 4. Action Buttons (Edge-detected triggers for PlayerController & HUD)
	_poll_vr_buttons()


func _update_teleport_locomotion(raw_move: Vector2) -> void:
	if raw_move.y > 0.55 and left_controller != null and left_controller.is_inside_tree():
		_teleport_aiming = true
		var origin: Vector3 = left_controller.global_position
		var fwd: Vector3 = -left_controller.global_transform.basis.z.normalized()
		var floor_y: float = (player.global_position.y if player.is_inside_tree() else player.position.y) if player != null else 0.0
		if player != null:
			var world_ref: Node = player.get("world") as Node
			if world_ref != null and world_ref.has_method("get_terrain_height"):
				var probe_xz: Vector3 = origin + Vector3(fwd.x, 0.0, fwd.z).normalized() * 4.5
				floor_y = float(world_ref.call("get_terrain_height", probe_xz.x, probe_xz.z))
		var arc_data: Dictionary = compute_teleport_arc_points(origin, fwd, 8.8, 19.6, 26, 0.045, floor_y)
		var pts: PackedVector3Array = arc_data["points"] as PackedVector3Array
		_teleport_target_valid = bool(arc_data["hit_floor"])
		_teleport_target_pos = arc_data["landing_point"] as Vector3
		_draw_teleport_arc(pts)
		if teleport_landing_ring != null and teleport_landing_ring.is_inside_tree():
			teleport_landing_ring.visible = _teleport_target_valid
			if _teleport_target_valid:
				teleport_landing_ring.global_position = _teleport_target_pos + Vector3(0.0, 0.04, 0.0)
	else:
		if _teleport_aiming and _teleport_target_valid and player != null and player.is_inside_tree():
			player.global_position = _teleport_target_pos + Vector3(0.0, 0.06, 0.0)
			trigger_haptic("left", 0.5, 0.45, 0.05)
			vr_action_triggered.emit("teleport")
		_teleport_aiming = false
		_teleport_target_valid = false
		_hide_teleport_indicators()


func _draw_teleport_arc(pts: PackedVector3Array) -> void:
	if teleport_arc_mesh == null or not teleport_arc_mesh.is_inside_tree() or pts.size() < 2:
		return
	var im: ImmediateMesh = teleport_arc_mesh.mesh as ImmediateMesh
	if im == null:
		return
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for wp: Vector3 in pts:
		im.surface_add_vertex(teleport_arc_mesh.to_local(wp))
	im.surface_end()
	teleport_arc_mesh.visible = true


func _hide_teleport_indicators() -> void:
	if teleport_arc_mesh != null:
		teleport_arc_mesh.visible = false
	if teleport_landing_ring != null:
		teleport_landing_ring.visible = false


func _poll_vr_buttons() -> void:
	var attack_val: float = right_controller.get_float(&"attack_primary")
	var attack_now: bool = attack_val > 0.55 or right_controller.is_button_pressed(&"attack_primary")
	var interact_now: bool = left_controller.is_button_pressed(&"interact_use") or left_controller.get_float(&"interact_use") > 0.55
	var jump_now: bool = right_controller.is_button_pressed(&"jump") or left_controller.is_button_pressed(&"jump")
	var dodge_now: bool = right_controller.is_button_pressed(&"dodge_parry") or left_controller.is_button_pressed(&"dodge_parry")
	var menu_now: bool = left_controller.is_button_pressed(&"open_menu")
	var radial_now: bool = left_controller.is_button_pressed(&"radial_wheel") or right_controller.is_button_pressed(&"radial_wheel")

	if attack_now and not _prev_attack_pressed:
		if player != null and player.has_method("trigger_vr_action"):
			player.call("trigger_vr_action", "attack_primary")
		trigger_haptic("right", 0.65, 0.55, 0.06)
		vr_action_triggered.emit("attack_primary")

	if interact_now and not _prev_interact_pressed:
		if player != null and player.has_method("trigger_vr_action"):
			player.call("trigger_vr_action", "interact_use")
		trigger_haptic("left", 0.45, 0.40, 0.05)
		vr_action_triggered.emit("interact_use")

	if jump_now and not _prev_jump_pressed:
		if player != null and player.has_method("trigger_vr_action"):
			player.call("trigger_vr_action", "jump")
		vr_action_triggered.emit("jump")

	if dodge_now and not _prev_dodge_pressed:
		if player != null and player.has_method("trigger_vr_action"):
			player.call("trigger_vr_action", "dodge_parry")
		vr_action_triggered.emit("dodge_parry")

	if menu_now and not _prev_menu_pressed:
		if hud_controller != null and hud_controller.has_method("_toggle_settings_panel"):
			hud_controller.call("_toggle_settings_panel")
		vr_action_triggered.emit("open_menu")

	if radial_now and not _prev_radial_pressed:
		if hud_controller != null and "radial_wheel" in hud_controller:
			var rw: Control = hud_controller.get("radial_wheel") as Control
			if rw != null:
				rw.visible = not rw.visible
		vr_action_triggered.emit("radial_wheel")

	_prev_attack_pressed = attack_now
	_prev_interact_pressed = interact_now
	_prev_jump_pressed = jump_now
	_prev_dodge_pressed = dodge_now
	_prev_menu_pressed = menu_now
	_prev_radial_pressed = radial_now


func _update_lazy_follow_hud(delta: float) -> void:
	if vr_hud_anchor == null or xr_camera == null:
		return
	if not vr_hud_anchor.is_inside_tree() or not xr_camera.is_inside_tree():
		return
	var cam_xf: Transform3D = xr_camera.global_transform
	var flat_fwd: Vector3 = -cam_xf.basis.z
	flat_fwd.y = clampf(flat_fwd.y, -0.35, 0.35)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	var target_pos: Vector3 = cam_xf.origin + flat_fwd * vr_hud_distance + Vector3(0.0, -0.14, 0.0)
	vr_hud_anchor.global_position = vr_hud_anchor.global_position.lerp(target_pos, clampf(delta * 6.5, 0.0, 1.0))
	var look_dir: Vector3 = cam_xf.origin - vr_hud_anchor.global_position
	if look_dir.length_squared() > 0.001:
		var target_basis: Basis = Basis.looking_at(-look_dir.normalized(), Vector3.UP)
		vr_hud_anchor.global_transform.basis = vr_hud_anchor.global_transform.basis.slerp(target_basis, clampf(delta * 7.5, 0.0, 1.0))


func _refresh_world_hud_contents() -> void:
	if vr_hud_vitals_label != null and progression != null:
		var hp_cur: int = int(round(float(progression.get("hp"))))
		var hp_max: int = maxi(1, int(round(float(progression.get("max_hp")))))
		var sp_cur: int = int(round(float(progression.get("spirituality"))))
		var sp_max: int = maxi(1, int(round(float(progression.get("max_spirituality")))))
		var st_cur: int = int(round(float(progression.get("stamina"))))
		var st_max: int = maxi(1, int(round(float(progression.get("max_stamina")))))
		vr_hud_vitals_label.text = "HP %d/%d  |  Spirit %d/%d  |  Stamina %d/%d" % [
			hp_cur, hp_max, sp_cur, sp_max, st_cur, st_max
		]

	if vr_hud_compass_label != null:
		var ref_node: Node3D = xr_camera if (is_vr_active and xr_camera != null) else player
		var yaw_deg: float = 0.0
		if ref_node != null:
			var ref_xf: Transform3D = ref_node.global_transform if ref_node.is_inside_tree() else ref_node.transform
			var fwd: Vector3 = -ref_xf.basis.z
			yaw_deg = fposmod(rad_to_deg(atan2(fwd.x, -fwd.z)), 360.0)
		var cardinals: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		var c_idx: int = int(round(yaw_deg / 45.0)) % 8
		vr_hud_compass_label.text = "Bearing: %s (%03d°)" % [cardinals[c_idx], int(round(yaw_deg)) % 360]

	if vr_hud_weapon_label != null:
		var slot_label: String = "[1] Melee & Arcane Arts"
		if combat_system != null:
			var slot_idx: int = int(combat_system.get("active_slot"))
			var w_var: Variant = combat_system.get("equipped_weapon")
			var w_name: String = ""
			if w_var is Dictionary:
				w_name = String((w_var as Dictionary).get("name", ""))
			elif w_var is String:
				w_name = w_var as String
			if slot_idx == 2 and not w_name.is_empty():
				slot_label = "[2] %s" % w_name
			elif slot_idx == 3:
				slot_label = "[3] Grappling Hook"
			elif slot_idx == 4 and progression != null:
				var pw_var: Variant = progression.get("pathway")
				var pw_str: String = (pw_var as String) if (pw_var is String) else str(pw_var)
				slot_label = "[4] %s" % pw_str
		vr_hud_weapon_label.text = "Active: %s" % slot_label

	if vr_hud_objective_label != null and story_system != null and story_system.has_method("get_tracked_quest_summary"):
		var q_var: Variant = story_system.call("get_tracked_quest_summary")
		var q_sum: String = ""
		if q_var is Dictionary:
			var qd: Dictionary = q_var as Dictionary
			var q_title: String = String(qd.get("title", "")).strip_edges()
			var q_sub: String = String(qd.get("subtitle", "")).strip_edges()
			var q_prog: int = int(qd.get("progress", 0))
			var q_tgt: int = maxi(1, int(qd.get("target", 1)))
			if not q_title.is_empty():
				q_sum = "%s (%d/%d) — %s" % [q_title, q_prog, q_tgt, q_sub] if not q_sub.is_empty() else "%s (%d/%d)" % [q_title, q_prog, q_tgt]
		else:
			q_sum = ((q_var as String) if (q_var is String) else str(q_var)).strip_edges()
		if not q_sum.is_empty():
			vr_hud_objective_label.text = "Objective: %s" % q_sum
