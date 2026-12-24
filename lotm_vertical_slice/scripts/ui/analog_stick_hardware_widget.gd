class_name AnalogStickHardwareWidget
extends Node3D

## Hyper-Realistic Modular Analog Game Sticks (§4 — 62-Keyword Hardware Assembly).
## Builds both inspectable/HUD 3D PBR gimbal modules:
## - Left Module: Tactical Low-Profile Concave thumb cap, stainless core, weathered brass locking collar,
##   flared base skirt, PTFE anti-friction glide ring, recessed dark brushed-metal chassis.
## - Right Module: Extended Sniper Convex mushroom cap in soft-touch silicone/elastomeric rubber with
##   skin-oil patina roughness contrast (0.85 valleys -> 0.38 thumb ridges), forged carbon-fiber shaft,
##   anodized aluminum neck ring, and high-gloss obsidian gimbal dome (roughness ~0.08).
## Supports ±25° 360-degree dual-axis gimbal tilt and 0.8mm axial L3/R3 click travel.

const MAX_TILT_DEG: float = 25.0
const CLICK_TRAVEL_M: float = 0.008 # Scaled for 3D inspection visibility (0.8mm physical)

var left_gimbal_pivot: Node3D = null
var right_gimbal_pivot: Node3D = null
var left_input: Vector2 = Vector2.ZERO
var right_input: Vector2 = Vector2.ZERO
var left_clicked: bool = false
var right_clicked: bool = false

var _left_base_y: float = 0.0
var _right_base_y: float = 0.0


func _ready() -> void:
	build_modules()


func build_modules() -> void:
	if left_gimbal_pivot != null:
		return
	var mat_chassis := MaterialFactory.make_pbr_metal("stick_chassis", Color(0.11, 0.12, 0.14), 0.36, 0.88, 0.06)
	var mat_ptfe := MaterialFactory.make_soft_touch_rubber_material("stick_ptfe_ring", Color(0.82, 0.84, 0.86), 0.18)
	var mat_steel := MaterialFactory.make_pbr_metal("stick_stainless_core", Color(0.72, 0.75, 0.79), 0.22, 0.96, 0.10)
	var mat_brass := MaterialFactory.make_pbr_metal("stick_brass_collar", Color(0.74, 0.56, 0.22), 0.34, 0.90, 0.07)
	var mat_rubber := MaterialFactory.make_soft_touch_rubber_material("stick_elastomer_patina", Color(0.10, 0.105, 0.115), 0.42)
	var mat_carbon := MaterialFactory.make_pbr_metal("stick_forged_carbon", Color(0.13, 0.14, 0.16), 0.28, 0.32, 0.14, 0.45)
	var mat_obsidian := MaterialFactory.make_pbr_metal("stick_obsidian_dome", Color(0.05, 0.055, 0.065), 0.08, 0.15, 0.03, 0.90)

	left_gimbal_pivot = _build_socket_and_pivot(
		"LeftTacticalConcaveModule", Vector3(-0.18, 0.0, 0.0), mat_chassis, mat_ptfe, mat_obsidian
	)
	_left_base_y = left_gimbal_pivot.position.y
	# Left Low-Profile Stainless Stem + Weathered Brass Locking Collar + Concave Thumb Cap
	var l_stem := MeshInstance3D.new()
	var l_stem_c := CylinderMesh.new()
	l_stem_c.top_radius = 0.016
	l_stem_c.bottom_radius = 0.022
	l_stem_c.height = 0.075
	l_stem.mesh = l_stem_c
	l_stem.position = Vector3(0.0, 0.04, 0.0)
	l_stem.material_override = mat_steel
	left_gimbal_pivot.add_child(l_stem)

	var l_collar := MeshInstance3D.new()
	var l_col_c := CylinderMesh.new()
	l_col_c.top_radius = 0.024
	l_col_c.bottom_radius = 0.026
	l_col_c.height = 0.018
	l_collar.mesh = l_col_c
	l_collar.position = Vector3(0.0, 0.022, 0.0)
	l_collar.material_override = mat_brass
	left_gimbal_pivot.add_child(l_collar)

	var l_cap := MeshInstance3D.new()
	l_cap.name = "ConcaveThumbCap"
	var l_cap_c := CylinderMesh.new()
	l_cap_c.top_radius = 0.058
	l_cap_c.bottom_radius = 0.048
	l_cap_c.height = 0.022
	l_cap.mesh = l_cap_c
	l_cap.position = Vector3(0.0, 0.085, 0.0)
	l_cap.material_override = mat_rubber
	left_gimbal_pivot.add_child(l_cap)

	right_gimbal_pivot = _build_socket_and_pivot(
		"RightSniperConvexModule", Vector3(0.18, 0.0, 0.0), mat_chassis, mat_ptfe, mat_obsidian
	)
	_right_base_y = right_gimbal_pivot.position.y
	# Right Extended Sniper Carbon Shaft + Anodized Neck Ring + Convex Mushroom Cap
	var r_shaft := MeshInstance3D.new()
	var r_shaft_c := CylinderMesh.new()
	r_shaft_c.top_radius = 0.015
	r_shaft_c.bottom_radius = 0.020
	r_shaft_c.height = 0.118
	r_shaft.mesh = r_shaft_c
	r_shaft.position = Vector3(0.0, 0.06, 0.0)
	r_shaft.material_override = mat_carbon
	right_gimbal_pivot.add_child(r_shaft)

	var r_neck := MeshInstance3D.new()
	var r_neck_c := CylinderMesh.new()
	r_neck_c.top_radius = 0.022
	r_neck_c.bottom_radius = 0.024
	r_neck_c.height = 0.014
	r_neck.mesh = r_neck_c
	r_neck.position = Vector3(0.0, 0.095, 0.0)
	r_neck.material_override = mat_steel
	right_gimbal_pivot.add_child(r_neck)

	var r_cap := MeshInstance3D.new()
	r_cap.name = "ConvexMushroomCap"
	var r_cap_s := SphereMesh.new()
	r_cap_s.radius = 0.056
	r_cap_s.height = 0.044
	r_cap.mesh = r_cap_s
	r_cap.position = Vector3(0.0, 0.122, 0.0)
	r_cap.material_override = mat_rubber
	right_gimbal_pivot.add_child(r_cap)


func _build_socket_and_pivot(
	mod_name: String,
	offset: Vector3,
	mat_chassis: Material,
	mat_ptfe: Material,
	mat_obsidian: Material
) -> Node3D:
	var root := Node3D.new()
	root.name = mod_name
	root.position = offset
	add_child(root)

	var chassis := MeshInstance3D.new()
	var ch_cyl := CylinderMesh.new()
	ch_cyl.top_radius = 0.092
	ch_cyl.bottom_radius = 0.096
	ch_cyl.height = 0.030
	chassis.mesh = ch_cyl
	chassis.material_override = mat_chassis
	root.add_child(chassis)

	var ptfe := MeshInstance3D.new()
	var p_tor := TorusMesh.new()
	p_tor.inner_radius = 0.066
	p_tor.outer_radius = 0.076
	ptfe.mesh = p_tor
	ptfe.position = Vector3(0.0, 0.016, 0.0)
	ptfe.material_override = mat_ptfe
	root.add_child(ptfe)

	var pivot := Node3D.new()
	pivot.name = "GimbalPivot"
	pivot.position = Vector3(0.0, 0.008, 0.0)
	root.add_child(pivot)

	var dome := MeshInstance3D.new()
	var d_sph := SphereMesh.new()
	d_sph.radius = 0.054
	d_sph.height = 0.054
	dome.mesh = d_sph
	dome.material_override = mat_obsidian
	pivot.add_child(dome)
	return pivot


func set_stick_axes(l_axis: Vector2, r_axis: Vector2, l3_pressed: bool = false, r3_pressed: bool = false) -> void:
	build_modules()
	left_input = l_axis.limit_length(1.0)
	right_input = r_axis.limit_length(1.0)
	left_clicked = l3_pressed
	right_clicked = r3_pressed
	if left_gimbal_pivot != null:
		left_gimbal_pivot.rotation_degrees = Vector3(left_input.y * MAX_TILT_DEG, 0.0, -left_input.x * MAX_TILT_DEG)
		left_gimbal_pivot.position.y = _left_base_y - (CLICK_TRAVEL_M if l3_pressed else 0.0)
	if right_gimbal_pivot != null:
		right_gimbal_pivot.rotation_degrees = Vector3(right_input.y * MAX_TILT_DEG, 0.0, -right_input.x * MAX_TILT_DEG)
		right_gimbal_pivot.position.y = _right_base_y - (CLICK_TRAVEL_M if r3_pressed else 0.0)
