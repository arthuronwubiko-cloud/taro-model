class_name TutorialProvingGrounds
extends Node3D

## Victorian-fantasy Proving Courtyard for the Valorant/Apex-inspired Tutorial Mode.
## Features 5 physical glowing arcane barrier gates with animated dissolve shaders,
## illuminated floor waypoint rings, stone vault ledge, Training Dummy + target rings,
## grapple spire, Tutorial Instructor NPC, grounded Crystal Ore vein, Workbench,
## and the Golden Graduation Archway.

const BARRIER_COUNT: int = 5
const LANE_WIDTH: float = 14.0
const STAGE_LENGTH: float = 18.0
const ISOLATED_ORIGIN: Vector3 = Vector3(1600.0, 220.0, 1600.0)

const BARRIER_SHADER_CODE: String = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 base_color : source_color = vec4(0.24, 0.76, 0.94, 0.14);
uniform vec4 rim_color : source_color = vec4(0.86, 0.72, 0.34, 0.88);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float time_scale = 1.2;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float t = TIME * time_scale;
	// Subtle Fresnel rim + soft scrolling energy wisps (no opaque tiled squares)
	float fresnel = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	float wisp_a = vnoise(UV * vec2(4.5, 3.2) + vec2(t * 0.25, -t * 0.42));
	float wisp_b = vnoise(UV * vec2(8.0, 5.5) + vec2(-t * 0.18, -t * 0.65));
	float wisp = smoothstep(0.32, 0.78, wisp_a * 0.6 + wisp_b * 0.4);
	float edge_x = 1.0 - smoothstep(0.0, 0.10, min(UV.x, 1.0 - UV.x));
	float edge_y = 1.0 - smoothstep(0.0, 0.10, min(UV.y, 1.0 - UV.y));
	float border = max(edge_x, edge_y);

	float dissolve_n = vnoise(UV * vec2(9.0, 12.0));
	float fade_mask = smoothstep(dissolve - 0.12, dissolve + 0.08, dissolve_n + (1.0 - UV.y) * 0.35);

	float rim_mix = clamp(border * 0.78 + fresnel * 0.45 + wisp * 0.22, 0.0, 1.0);
	vec3 col = mix(base_color.rgb, rim_color.rgb, rim_mix);
	float alpha = (base_color.a * 0.35 + border * 0.48 + fresnel * 0.26 + wisp * 0.10) * fade_mask;
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.72);
}
"""

var _tutorial_system: TutorialModeSystem = null
var _built: bool = false
var _barrier_roots: Array[Node3D] = []
var _barrier_colliders: Array[CollisionShape3D] = []
var _barrier_materials: Array[ShaderMaterial] = []
var _barrier_locked_flags: Array[bool] = [true, true, true, true, true]
var _waypoint_rings: Dictionary = {}
var _interactables: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NodeUtils.clear_meshes_recursive(self)

func _ready() -> void:
	if not _built:
		build_proving_grounds()


func build_proving_grounds() -> void:
	if _built:
		return
	_built = true
	name = "TutorialProvingGrounds"

	var total_len: float = STAGE_LENGTH * float(BARRIER_COUNT) + 12.0
	var mid_z: float = -total_len * 0.5 + 8.0

	var mat_stone := _make_pbr_mat(Color("#545864"), 0.86, 0.04)
	mat_stone.uv1_triplanar = true
	mat_stone.uv1_world_triplanar = true
	mat_stone.uv1_scale = Vector3(0.22, 0.22, 0.22)
	var mat_cobble := _make_pbr_mat(Color("#404450"), 0.88, 0.05)
	mat_cobble.uv1_triplanar = true
	mat_cobble.uv1_world_triplanar = true
	mat_cobble.uv1_scale = Vector3(0.18, 0.18, 0.18)
	var cobble_tex_path := "res://assets/textures/terrain_cobble_albedo.png"
	if ResourceLoader.exists(cobble_tex_path):
		mat_cobble.albedo_texture = ResourceLoader.load(cobble_tex_path) as Texture2D
		mat_cobble.albedo_color = Color("#7E8494")
	var stone_tex_path := "res://assets/textures/stone_albedo.png"
	if ResourceLoader.exists(stone_tex_path):
		mat_stone.albedo_texture = ResourceLoader.load(stone_tex_path) as Texture2D
		mat_stone.albedo_color = Color("#8C909C")
	var mat_trim := _make_pbr_mat(Color("#7C7263"), 0.72, 0.08)
	var mat_brass := _make_pbr_mat(Color("#C89B3C"), 0.34, 0.82)
	var mat_gold := _make_pbr_mat(Color("#E6BC63"), 0.24, 0.90)
	var mat_wood := _make_pbr_mat(Color("#694A32"), 0.78, 0.04)
	var mat_cyan_glow := _make_emissive_mat(Color("#56C8E8"), 2.4)
	var mat_gold_glow := _make_emissive_mat(Color("#F2C96B"), 2.6)

	# Courtyard floor slab with subtle border coping
	var floor_body := StaticBody3D.new()
	floor_body.name = "CourtyardFloor"
	floor_body.collision_layer = 1
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(LANE_WIDTH + 4.0, 0.8, total_len)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.4, mid_z)
	floor_body.add_child(floor_col)

	var floor_mesh := _make_box_mesh(Vector3(LANE_WIDTH + 4.0, 0.8, total_len), mat_cobble)
	floor_mesh.position = Vector3(0.0, -0.4, mid_z)
	floor_body.add_child(floor_mesh)
	add_child(floor_body)

	# Central brass inlay runway stripe
	var runner := _make_box_mesh(Vector3(0.28, 0.03, total_len - 4.0), mat_brass)
	runner.position = Vector3(0.0, 0.015, mid_z)
	add_child(runner)

	# Low Victorian ashlar parapet side walls + fluted lantern posts
	for side_val in [-1.0, 1.0]:
		var side: float = float(side_val)
		var wall_x: float = side * (LANE_WIDTH * 0.5 + 1.0)
		var wall_body := StaticBody3D.new()
		wall_body.collision_layer = 1
		var wall_col := CollisionShape3D.new()
		var wall_shape := BoxShape3D.new()
		wall_shape.size = Vector3(1.1, 2.2, total_len)
		wall_col.shape = wall_shape
		wall_col.position = Vector3(wall_x, 1.1, mid_z)
		wall_body.add_child(wall_col)
		var wall_mesh := _make_box_mesh(Vector3(1.1, 1.8, total_len), mat_stone)
		wall_mesh.position = Vector3(wall_x, 0.9, mid_z)
		wall_body.add_child(wall_mesh)
		var coping := _make_box_mesh(Vector3(1.35, 0.22, total_len), mat_trim)
		coping.position = Vector3(wall_x, 1.85, mid_z)
		wall_body.add_child(coping)
		add_child(wall_body)

		for p_idx in range(BARRIER_COUNT + 1):
			var pz: float = 4.0 - float(p_idx) * STAGE_LENGTH
			_add_lantern_post(Vector3(side * (LANE_WIDTH * 0.5 + 0.55), 0.0, pz), mat_stone, mat_brass, mat_gold_glow)

	# 5 Arcane Barrier Gates (Gate 4 is the Golden Graduation Archway)
	_barrier_roots.clear()
	_barrier_colliders.clear()
	_barrier_materials.clear()
	_barrier_locked_flags = [true, true, true, true, true]

	for i in range(BARRIER_COUNT):
		var gz: float = -12.0 - float(i) * STAGE_LENGTH
		var is_graduation: bool = (i == BARRIER_COUNT - 1)
		_build_barrier_gate(i, gz, is_graduation, mat_stone, mat_gold if is_graduation else mat_brass)

	# Stage 1: Illuminated Floor Waypoint Rings (Forward, Back, Left, Right)
	_build_waypoint_ring("forward", Vector3(0.0, 0.04, -5.0), 1.45, mat_cyan_glow)
	_build_waypoint_ring("back", Vector3(0.0, 0.04, 3.2), 1.35, mat_cyan_glow)
	_build_waypoint_ring("left", Vector3(-4.0, 0.04, -1.0), 1.35, mat_gold_glow)
	_build_waypoint_ring("right", Vector3(4.0, 0.04, -1.0), 1.35, mat_gold_glow)

	# Stage 2: Low Stone Vault Ledge
	var vault_z: float = -21.0
	var vault_body := StaticBody3D.new()
	vault_body.name = "VaultLedge"
	var vault_col := CollisionShape3D.new()
	var vault_shape := BoxShape3D.new()
	vault_shape.size = Vector3(6.8, 0.95, 1.3)
	vault_col.shape = vault_shape
	vault_col.position = Vector3(0.0, 0.475, vault_z)
	vault_body.add_child(vault_col)
	var vault_mesh := _make_box_mesh(Vector3(6.8, 0.85, 1.3), mat_trim)
	vault_mesh.position = Vector3(0.0, 0.425, vault_z)
	vault_body.add_child(vault_mesh)
	var vault_crest := _make_box_mesh(Vector3(6.9, 0.14, 1.4), mat_gold_glow)
	vault_crest.position = Vector3(0.0, 0.92, vault_z)
	vault_body.add_child(vault_crest)
	add_child(vault_body)
	_interactables["vault_ledge"] = Vector3(0.0, 0.95, vault_z)

	# Stage 3: Training Dummy + 2 Ranged Target Rings
	var dummy_pos := Vector3(0.0, 0.0, -39.0)
	_build_training_dummy(dummy_pos, mat_wood, mat_brass, mat_trim)
	_interactables["training_dummy"] = dummy_pos
	_build_ranged_target("RangedTarget_0", Vector3(-4.2, 2.3, -43.0), mat_brass, mat_cyan_glow)
	_build_ranged_target("RangedTarget_1", Vector3(4.2, 2.3, -43.0), mat_brass, mat_gold_glow)
	_interactables["ranged_target_0"] = Vector3(-4.2, 2.3, -43.0)
	_interactables["ranged_target_1"] = Vector3(4.2, 2.3, -43.0)

	# Stage 4: Grapple Spire
	var spire_pos := Vector3(0.0, 0.0, -58.5)
	_build_grapple_spire(spire_pos, mat_stone, mat_brass, mat_cyan_glow)
	_interactables["grapple_spire"] = spire_pos + Vector3(0.0, 6.2, 0.0)

	# Stage 5: Tutorial Instructor NPC + Grounded Crystal Ore Vein + Workbench
	var npc_pos := Vector3(-4.2, 0.0, -75.0)
	_build_instructor_npc(npc_pos, mat_brass, mat_gold_glow)
	_interactables["instructor_npc"] = npc_pos

	var ore_pos := Vector3(4.4, 0.0, -75.0)
	_build_crystal_ore_vein(ore_pos, mat_stone, mat_cyan_glow)
	_interactables["crystal_ore"] = ore_pos

	var bench_pos := Vector3(0.0, 0.0, -79.2)
	_build_workbench(bench_pos, mat_wood, mat_brass)
	_interactables["workbench"] = bench_pos

	# Courtyard archway backdrop behind Graduation Gate
	var plinth := _make_cylinder_mesh(4.8, 5.4, 0.28, 24, mat_trim)
	plinth.position = Vector3(0.0, 0.14, -90.0)
	add_child(plinth)


func bind_tutorial_system(sys: TutorialModeSystem) -> void:
	if not _built:
		build_proving_grounds()
	_tutorial_system = sys
	if _tutorial_system == null:
		return
	if not _tutorial_system.barrier_unlocked.is_connected(_on_barrier_unlocked):
		_tutorial_system.barrier_unlocked.connect(_on_barrier_unlocked)
	if not _tutorial_system.tutorial_started.is_connected(sync_from_system):
		_tutorial_system.tutorial_started.connect(sync_from_system)
	sync_from_system()


func sync_from_system() -> void:
	if _tutorial_system == null:
		return
	for i in range(BARRIER_COUNT):
		set_barrier_locked(i, _tutorial_system.is_barrier_locked(i), false)


func _on_barrier_unlocked(barrier_idx: int) -> void:
	set_barrier_locked(barrier_idx, false, true)


func set_barrier_locked(barrier_idx: int, locked: bool, animate: bool = true) -> void:
	if barrier_idx < 0 or barrier_idx >= _barrier_colliders.size():
		return
	_barrier_locked_flags[barrier_idx] = locked
	var col: CollisionShape3D = _barrier_colliders[barrier_idx]
	if col != null:
		col.disabled = not locked
	var mat: ShaderMaterial = _barrier_materials[barrier_idx]
	if mat != null:
		var target_dissolve: float = 0.0 if locked else 1.0
		if animate and is_inside_tree():
			var tw: Tween = create_tween()
			tw.tween_property(mat, "shader_parameter/dissolve", target_dissolve, 0.65)
		else:
			mat.set_shader_parameter("dissolve", target_dissolve)


func is_barrier_collision_enabled(barrier_idx: int) -> bool:
	if barrier_idx < 0 or barrier_idx >= _barrier_colliders.size():
		return false
	return not _barrier_colliders[barrier_idx].disabled


func get_barrier_count() -> int:
	return _barrier_roots.size()


func get_spawn_position() -> Vector3:
	return global_position + Vector3(0.0, 0.1, 1.5)


func get_interactable_positions() -> Dictionary:
	return _interactables.duplicate(true)


func get_stage_camera_pose(stage_idx: int) -> Dictionary:
	var base: Vector3 = global_position
	match stage_idx:
		0:
			return {"pos": base + Vector3(4.8, 3.6, 7.2), "target": base + Vector3(0.0, 1.5, -10.5)}
		1:
			return {"pos": base + Vector3(5.2, 3.4, -13.0), "target": base + Vector3(0.0, 1.4, -27.5)}
		2:
			return {"pos": base + Vector3(4.8, 3.2, -31.5), "target": base + Vector3(0.0, 1.8, -44.0)}
		3:
			return {"pos": base + Vector3(5.6, 4.2, -49.0), "target": base + Vector3(0.0, 3.2, -62.0)}
		4:
			return {"pos": base + Vector3(5.4, 3.6, -68.0), "target": base + Vector3(0.0, 1.7, -81.0)}
	return {"pos": base + Vector3(5.0, 3.8, 6.5), "target": base + Vector3(0.0, 1.6, -14.0)}


func _build_barrier_gate(idx: int, z_pos: float, is_graduation: bool, stone_mat: StandardMaterial3D, trim_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "GraduationGate" if is_graduation else ("BarrierGate_%d" % idx)
	root.position = Vector3(0.0, 0.0, z_pos)

	var gate_h: float = 6.2 if is_graduation else 4.8
	var span_w: float = LANE_WIDTH + 0.4

	# Flanking stone pilasters + brass caps
	for side_val in [-1.0, 1.0]:
		var px: float = float(side_val) * (span_w * 0.5)
		var pillar := _make_box_mesh(Vector3(1.15, gate_h, 1.15), stone_mat)
		pillar.position = Vector3(px, gate_h * 0.5, 0.0)
		root.add_child(pillar)
		var cap := _make_box_mesh(Vector3(1.55, 0.42, 1.55), trim_mat)
		cap.position = Vector3(px, gate_h + 0.12, 0.0)
		root.add_child(cap)
		var base_plinth := _make_box_mesh(Vector3(1.55, 0.48, 1.55), trim_mat)
		base_plinth.position = Vector3(px, 0.24, 0.0)
		root.add_child(base_plinth)

	# Overhead lintel beam
	var lintel := _make_box_mesh(Vector3(span_w + 1.8, 0.58, 1.05), trim_mat)
	lintel.position = Vector3(0.0, gate_h + 0.42, 0.0)
	root.add_child(lintel)

	if is_graduation:
		var crest := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.05
		torus.outer_radius = 1.28
		crest.mesh = torus
		crest.material_override = trim_mat
		crest.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		crest.position = Vector3(0.0, gate_h + 1.65, 0.0)
		root.add_child(crest)

	# Translucent arcane energy pane
	var shader := Shader.new()
	shader.code = BARRIER_SHADER_CODE
	var smat := ShaderMaterial.new()
	smat.shader = shader
	if is_graduation:
		smat.set_shader_parameter("base_color", Color(0.95, 0.78, 0.30, 0.22))
		smat.set_shader_parameter("rim_color", Color(1.0, 0.94, 0.65, 0.96))
	else:
		smat.set_shader_parameter("base_color", Color(0.24, 0.76, 0.94, 0.18))
		smat.set_shader_parameter("rim_color", Color(0.86, 0.70, 0.32, 0.92))
	smat.set_shader_parameter("dissolve", 0.0)

	var energy := MeshInstance3D.new()
	energy.name = "EnergyField"
	var quad := QuadMesh.new()
	quad.size = Vector2(span_w - 0.6, gate_h)
	energy.mesh = quad
	energy.material_override = smat
	energy.position = Vector3(0.0, gate_h * 0.5, 0.0)
	root.add_child(energy)

	# Physical barrier collider
	var body := StaticBody3D.new()
	body.name = "BarrierCollider"
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(span_w - 0.4, gate_h, 0.45)
	col.shape = shape
	col.position = Vector3(0.0, gate_h * 0.5, 0.0)
	body.add_child(col)
	root.add_child(body)

	add_child(root)
	_barrier_roots.append(root)
	_barrier_colliders.append(col)
	_barrier_materials.append(smat)


func _build_waypoint_ring(ring_id: String, pos: Vector3, radius: float, mat: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "WaypointRing_%s" % ring_id
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.14
	torus.outer_radius = radius
	mi.mesh = torus
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_waypoint_rings[ring_id] = mi


func _build_training_dummy(pos: Vector3, wood_mat: StandardMaterial3D, brass_mat: StandardMaterial3D, stone_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "TrainingDummy"
	root.position = pos

	var base := _make_cylinder_mesh(0.95, 1.15, 0.3, 16, stone_mat)
	base.position = Vector3(0.0, 0.15, 0.0)
	root.add_child(base)

	var post := _make_cylinder_mesh(0.11, 0.13, 1.85, 12, wood_mat)
	post.position = Vector3(0.0, 1.15, 0.0)
	root.add_child(post)

	var torso := _make_cylinder_mesh(0.32, 0.25, 0.92, 14, wood_mat)
	torso.position = Vector3(0.0, 1.55, 0.0)
	root.add_child(torso)

	var arms := _make_cylinder_mesh(0.08, 0.08, 1.45, 10, brass_mat)
	arms.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	arms.position = Vector3(0.0, 1.72, 0.0)
	root.add_child(arms)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	head.mesh = sph
	head.material_override = brass_mat
	head.position = Vector3(0.0, 2.28, 0.0)
	root.add_child(head)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 2.1
	col.shape = cap
	col.position = Vector3(0.0, 1.25, 0.0)
	body.add_child(col)
	root.add_child(body)

	add_child(root)


func _build_ranged_target(tname: String, pos: Vector3, brass_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = tname
	root.position = pos

	var outer := MeshInstance3D.new()
	var t_out := TorusMesh.new()
	t_out.inner_radius = 0.72
	t_out.outer_radius = 0.88
	outer.mesh = t_out
	outer.material_override = brass_mat
	outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(outer)

	var inner := MeshInstance3D.new()
	var t_in := TorusMesh.new()
	t_in.inner_radius = 0.26
	t_in.outer_radius = 0.40
	inner.mesh = t_in
	inner.material_override = glow_mat
	inner.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(inner)

	add_child(root)


func _build_grapple_spire(pos: Vector3, stone_mat: StandardMaterial3D, brass_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "GrappleSpire"
	root.position = pos

	var plinth := _make_cylinder_mesh(0.9, 1.25, 0.65, 12, stone_mat)
	plinth.position = Vector3(0.0, 0.325, 0.0)
	root.add_child(plinth)

	var shaft := _make_cylinder_mesh(0.24, 0.48, 5.4, 12, stone_mat)
	shaft.position = Vector3(0.0, 3.3, 0.0)
	root.add_child(shaft)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.78
	ring.mesh = torus
	ring.material_override = glow_mat
	ring.position = Vector3(0.0, 6.2, 0.0)
	root.add_child(ring)

	var finial := _make_cylinder_mesh(0.0, 0.35, 0.9, 8, brass_mat)
	finial.position = Vector3(0.0, 6.65, 0.0)
	root.add_child(finial)

	add_child(root)


func _build_instructor_npc(pos: Vector3, brass_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "InstructorNPC"
	root.position = pos

	var cloak_mat := _make_pbr_mat(Color("#2D3A58"), 0.80, 0.08)
	var skin_mat := _make_pbr_mat(Color("#C9A082"), 0.72, 0.0)

	var robe := _make_cylinder_mesh(0.28, 0.48, 1.38, 14, cloak_mat)
	robe.position = Vector3(0.0, 0.69, 0.0)
	root.add_child(robe)

	var shoulder := _make_cylinder_mesh(0.42, 0.34, 0.34, 14, brass_mat)
	shoulder.position = Vector3(0.0, 1.35, 0.0)
	root.add_child(shoulder)

	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.21
	hs.height = 0.42
	head.mesh = hs
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.68, 0.0)
	root.add_child(head)

	var hat_brim := _make_cylinder_mesh(0.42, 0.42, 0.05, 16, cloak_mat)
	hat_brim.position = Vector3(0.0, 1.84, 0.0)
	root.add_child(hat_brim)

	var halo := MeshInstance3D.new()
	var ht := TorusMesh.new()
	ht.inner_radius = 0.56
	ht.outer_radius = 0.64
	halo.mesh = ht
	halo.material_override = glow_mat
	halo.position = Vector3(0.0, 0.05, 0.0)
	root.add_child(halo)

	var lbl := Label3D.new()
	lbl.text = "[E] Tutorial Instructor"
	lbl.font_size = 36
	lbl.pixel_size = 0.008
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color("#F5D88A")
	lbl.position = Vector3(0.0, 2.38, 0.0)
	root.add_child(lbl)

	add_child(root)


func _build_crystal_ore_vein(pos: Vector3, stone_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "CrystalOreVein"
	root.position = pos

	var rock := _make_cylinder_mesh(0.82, 1.18, 0.72, 9, stone_mat)
	rock.position = Vector3(0.0, 0.36, 0.0)
	root.add_child(rock)

	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.95, 0.0),
		Vector3(-0.34, 0.75, 0.18),
		Vector3(0.32, 0.72, -0.16),
	]
	var tilts: Array[Vector3] = [
		Vector3(0.0, 15.0, 0.0),
		Vector3(12.0, 0.0, 18.0),
		Vector3(-10.0, 30.0, -22.0),
	]
	for i in range(offsets.size()):
		var shard := _make_cylinder_mesh(0.02, 0.22, 1.05 if i == 0 else 0.78, 6, glow_mat)
		shard.position = offsets[i]
		shard.rotation_degrees = tilts[i]
		root.add_child(shard)

	add_child(root)


func _build_workbench(pos: Vector3, wood_mat: StandardMaterial3D, brass_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "TutorialWorkbench"
	root.position = pos

	var top := _make_box_mesh(Vector3(2.4, 0.16, 1.1), wood_mat)
	top.position = Vector3(0.0, 0.92, 0.0)
	root.add_child(top)

	for lx in [-0.95, 0.95]:
		for lz in [-0.38, 0.38]:
			var leg := _make_box_mesh(Vector3(0.14, 0.9, 0.14), wood_mat)
			leg.position = Vector3(lx, 0.45, lz)
			root.add_child(leg)

	var anvil := _make_box_mesh(Vector3(0.68, 0.34, 0.32), brass_mat)
	anvil.position = Vector3(-0.5, 1.17, 0.0)
	root.add_child(anvil)

	var lbl := Label3D.new()
	lbl.text = "[I] Workshop & Craft"
	lbl.font_size = 34
	lbl.pixel_size = 0.008
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color("#EAE0CC")
	lbl.position = Vector3(0.0, 1.92, 0.0)
	root.add_child(lbl)

	add_child(root)


func _add_lantern_post(pos: Vector3, stone_mat: StandardMaterial3D, brass_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var pole := _make_cylinder_mesh(0.07, 0.10, 3.1, 8, brass_mat)
	pole.position = pos + Vector3(0.0, 1.55, 0.0)
	add_child(pole)
	var base := _make_box_mesh(Vector3(0.46, 0.38, 0.46), stone_mat)
	base.position = pos + Vector3(0.0, 1.9, 0.0)
	base.position.y = 0.19
	add_child(base)
	var globe := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	globe.mesh = sph
	globe.material_override = glow_mat
	globe.position = pos + Vector3(0.0, 3.22, 0.0)
	add_child(globe)


func _make_box_mesh(sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	return mi


func _make_cylinder_mesh(top_r: float, bot_r: float, h: float, segs: int, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	return mi


func _make_pbr_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m
