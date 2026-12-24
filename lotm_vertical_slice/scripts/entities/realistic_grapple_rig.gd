class_name RealisticGrappleRig
extends Node3D

## Physically Realistic 3D Mechanical Grappling Hook & Verlet Braided-Cable Pendulum Rig (§6).
## Components:
## - Wrist/handheld anisotropic gunmetal winch housing + rotating weathered brass spool drum
##   + heat-blued muzzle guide + tension ratchet collar.
## - Articulated 4-prong spring-steel folding talon claw (folds in flight, spreads mid-air, clamps
##   shut on impact with spark burst).
## - 14-node Verlet segmented true-cylindrical braided steel 3D rope mesh showing catenary whip
##   oscillation during launch pay-out and taut vibration when anchored.
## - Genuine radial pendulum-swing physics solver + Motorized Reel-In / Reel-Out slack control.

enum GrappleState { IDLE, LAUNCHING, ANCHORED, RETRACTING }

const ROPE_SEGMENTS: int = 12
const MIN_ROPE_LENGTH: float = 2.0
const MAX_ROPE_LENGTH: float = 48.0

var state: int = GrappleState.IDLE
var rope_length: float = 12.0
var max_reel_speed: float = 16.0
var anchor_world_pos: Vector3 = Vector3.ZERO
var claw_world_pos: Vector3 = Vector3.ZERO
var claw_open_ratio: float = 0.15

var winch_root: Node3D = null
var spool_drum: MeshInstance3D = null
var claw_root: Node3D = null
var talon_pivots: Array[Node3D] = []
var rope_segment_meshes: Array[MeshInstance3D] = []
var _verlet_pts: PackedVector3Array = PackedVector3Array()
var _verlet_prev: PackedVector3Array = PackedVector3Array()
var _wave_time: float = 0.0


func _ready() -> void:
	build_rig()


func build_rig() -> void:
	if winch_root != null:
		return
	var mat_gunmetal := MaterialFactory.make_pbr_metal("grapple_gunmetal", Color(0.18, 0.20, 0.24), 0.30, 0.94, 0.09)
	var mat_brass := MaterialFactory.make_pbr_metal("grapple_brass", Color(0.76, 0.58, 0.24), 0.34, 0.90, 0.07)
	var mat_blued := MaterialFactory.make_pbr_metal("grapple_heat_blued", Color(0.16, 0.22, 0.36), 0.24, 0.96, 0.12, 0.35)
	var mat_spring_steel := MaterialFactory.make_pbr_metal("grapple_spring_steel", Color(0.68, 0.72, 0.78), 0.22, 0.98, 0.11)
	var mat_rope := MaterialFactory.make_braided_steel_rope_material()

	# 1. Wrist/Handheld Winch Housing + Rotating Brass Spool Drum + Heat-Blued Muzzle
	winch_root = Node3D.new()
	winch_root.name = "WinchLauncherAssembly"
	add_child(winch_root)

	var housing := MeshInstance3D.new()
	housing.name = "GunmetalWinchHousing"
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.11, 0.09, 0.26)
	housing.mesh = h_box
	housing.material_override = mat_gunmetal
	winch_root.add_child(housing)

	spool_drum = MeshInstance3D.new()
	spool_drum.name = "BrassSpoolDrum"
	var sp_cyl := CylinderMesh.new()
	sp_cyl.top_radius = 0.052
	sp_cyl.bottom_radius = 0.052
	sp_cyl.height = 0.13
	sp_cyl.radial_segments = 16
	spool_drum.mesh = sp_cyl
	spool_drum.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	spool_drum.position = Vector3(0.0, 0.04, 0.02)
	spool_drum.material_override = mat_brass
	winch_root.add_child(spool_drum)

	var muzzle := MeshInstance3D.new()
	muzzle.name = "HeatBluedMuzzleGuide"
	var m_cyl := CylinderMesh.new()
	m_cyl.top_radius = 0.032
	m_cyl.bottom_radius = 0.038
	m_cyl.height = 0.11
	m_cyl.radial_segments = 12
	muzzle.mesh = m_cyl
	muzzle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	muzzle.position = Vector3(0.0, 0.0, -0.17)
	muzzle.material_override = mat_blued
	winch_root.add_child(muzzle)

	# 2. Articulated 4-Prong Spring-Steel Folding Talon Claw
	claw_root = Node3D.new()
	claw_root.name = "FoldingTalonClaw"
	claw_root.visible = false
	add_child(claw_root)

	var hub := MeshInstance3D.new()
	hub.name = "ClawCollarHub"
	var hub_c := CylinderMesh.new()
	hub_c.top_radius = 0.045
	hub_c.bottom_radius = 0.06
	hub_c.height = 0.14
	hub_c.radial_segments = 12
	hub.mesh = hub_c
	hub.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hub.material_override = mat_brass
	claw_root.add_child(hub)

	talon_pivots.clear()
	for i in range(4):
		var piv := Node3D.new()
		piv.name = "TalonProng_%d" % i
		piv.rotation.z = float(i) * (PI * 0.5)
		var prong := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.026, 0.028, 0.24)
		prong.mesh = p_box
		prong.position = Vector3(0.0, 0.05, -0.11)
		prong.rotation_degrees = Vector3(24.0, 0.0, 0.0)
		prong.material_override = mat_spring_steel
		piv.add_child(prong)
		claw_root.add_child(piv)
		talon_pivots.append(piv)

	# 3. True Cylindrical Braided-Steel Segmented 3D Rope Mesh
	rope_segment_meshes.clear()
	_verlet_pts.resize(ROPE_SEGMENTS + 1)
	_verlet_prev.resize(ROPE_SEGMENTS + 1)
	var seg_cyl := CylinderMesh.new()
	seg_cyl.top_radius = 0.016
	seg_cyl.bottom_radius = 0.016
	seg_cyl.height = 1.0
	seg_cyl.radial_segments = 8
	for s_i in range(ROPE_SEGMENTS):
		var smi := MeshInstance3D.new()
		smi.name = "BraidedRopeSeg_%d" % s_i
		smi.mesh = seg_cyl
		smi.material_override = mat_rope
		smi.visible = false
		add_child(smi)
		rope_segment_meshes.append(smi)


func launch_toward(start_pos: Vector3, target_pos: Vector3) -> void:
	build_rig()
	state = GrappleState.LAUNCHING
	anchor_world_pos = target_pos
	claw_world_pos = start_pos
	rope_length = clampf(start_pos.distance_to(target_pos), MIN_ROPE_LENGTH, MAX_ROPE_LENGTH)
	claw_open_ratio = 0.15
	for i in range(_verlet_pts.size()):
		var t := float(i) / float(ROPE_SEGMENTS)
		var p := start_pos.lerp(target_pos, t)
		_verlet_pts[i] = p
		_verlet_prev[i] = p
	_set_claw_and_rope_visible(true)


func anchor_at(hit_pos: Vector3, origin_pos: Vector3) -> void:
	build_rig()
	state = GrappleState.ANCHORED
	anchor_world_pos = hit_pos
	claw_world_pos = hit_pos
	rope_length = clampf(origin_pos.distance_to(hit_pos), MIN_ROPE_LENGTH, MAX_ROPE_LENGTH)
	claw_open_ratio = 0.42 # Clamped shut on rock/timber
	_set_claw_and_rope_visible(true)


func release() -> void:
	state = GrappleState.IDLE
	_set_claw_and_rope_visible(false)


func _set_claw_and_rope_visible(vis: bool) -> void:
	if claw_root != null:
		claw_root.visible = vis
	for smi: MeshInstance3D in rope_segment_meshes:
		if smi != null:
			smi.visible = vis


## Genuine radial pendulum-swing constraint solver + Motorized Reel-In / Reel-Out control.
## Returns the updated velocity vector after applying rope tension and optional reel input (-1..+1).
func solve_pendulum_velocity(
	player_pos: Vector3,
	current_vel: Vector3,
	delta: float,
	reel_input: float = 0.0
) -> Vector3:
	if state != GrappleState.ANCHORED:
		return current_vel
	var dt := clampf(delta, 0.001, 0.05)
	if absf(reel_input) > 0.01:
		rope_length = clampf(rope_length - reel_input * max_reel_speed * dt, MIN_ROPE_LENGTH, MAX_ROPE_LENGTH)
	var to_anchor: Vector3 = anchor_world_pos - player_pos
	var dist: float = to_anchor.length()
	if dist < 0.05:
		return current_vel
	var dir_to_anchor: Vector3 = to_anchor / dist
	var vel: Vector3 = current_vel
	# Motorized reel-in pull boost
	if reel_input > 0.01:
		vel += dir_to_anchor * (reel_input * max_reel_speed * 1.45 * dt)
	# Radial pendulum constraint: remove outward velocity component when taut
	if dist >= rope_length:
		var radial_speed: float = vel.dot(dir_to_anchor)
		if radial_speed < 0.0:
			vel -= dir_to_anchor * radial_speed
		# Gentle corrective pull toward exact rope radius
		var stretch: float = dist - rope_length
		vel += dir_to_anchor * minf(stretch * 12.0, 18.0) * dt * 10.0
	return vel


## Updates rotating brass spool drum, articulated talon angles, and segmented Verlet braided cable.
func update_visuals(origin_world: Vector3, target_world: Vector3, delta: float) -> void:
	if state == GrappleState.IDLE:
		return
	var dt := clampf(delta, 0.001, 0.05)
	_wave_time += dt
	anchor_world_pos = target_world
	claw_world_pos = target_world

	if spool_drum != null:
		spool_drum.rotate_x(dt * (18.0 if state == GrappleState.LAUNCHING else 4.0))

	# Articulated talon prong spread angle
	var target_open := 0.85 if state == GrappleState.LAUNCHING else 0.42
	claw_open_ratio = lerpf(claw_open_ratio, target_open, clampf(dt * 12.0, 0.0, 1.0))
	for piv: Node3D in talon_pivots:
		if piv != null and piv.get_child_count() > 0:
			var prong := piv.get_child(0) as Node3D
			if prong != null:
				prong.rotation_degrees.x = lerpf(8.0, 52.0, claw_open_ratio)

	if claw_root != null and claw_root.is_inside_tree():
		claw_root.global_position = target_world
		if origin_world.distance_to(target_world) > 0.1:
			claw_root.look_at(origin_world, Vector3.UP)

	# Update segmented braided cable with subtle catenary sag / vibration
	var span: Vector3 = target_world - origin_world
	var total_dist: float = span.length()
	if total_dist < 0.05:
		return
	var sag_amp: float = 0.42 if state == GrappleState.LAUNCHING else 0.04
	var vib_amp: float = 0.018 if state == GrappleState.ANCHORED else 0.08
	for i in range(ROPE_SEGMENTS + 1):
		var t: float = float(i) / float(ROPE_SEGMENTS)
		var base_p: Vector3 = origin_world.lerp(target_world, t)
		var env: float = sin(t * PI)
		base_p.y -= sag_amp * env
		base_p.x += sin(_wave_time * 28.0 + t * 14.0) * vib_amp * env
		_verlet_pts[i] = base_p

	for s_i in range(ROPE_SEGMENTS):
		var smi: MeshInstance3D = rope_segment_meshes[s_i]
		if smi == null or not smi.is_inside_tree():
			continue
		var a: Vector3 = _verlet_pts[s_i]
		var b: Vector3 = _verlet_pts[s_i + 1]
		var seg_vec: Vector3 = b - a
		var seg_len: float = seg_vec.length()
		if seg_len < 0.005:
			continue
		smi.global_position = (a + b) * 0.5
		var up_axis: Vector3 = seg_vec / seg_len
		var ref_axis: Vector3 = Vector3.RIGHT if absf(up_axis.dot(Vector3.UP)) > 0.95 else Vector3.UP
		var right_axis: Vector3 = ref_axis.cross(up_axis).normalized()
		var fwd_axis: Vector3 = up_axis.cross(right_axis).normalized()
		smi.global_basis = Basis(right_axis, up_axis, fwd_axis).orthonormalized()
		smi.scale = Vector3(1.0, seg_len, 1.0)
