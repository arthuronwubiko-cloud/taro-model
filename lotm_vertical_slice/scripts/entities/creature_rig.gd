class_name CreatureRig
extends Node3D

## Articulated Skeleton3D + continuous vertex-weighted skinned ArrayMesh rig for all
## 30 ARK-style biome creatures across archetypes:
##   alpha_rex, raptor, biped, quadruped, titan, golem, oni, arachnid, wyvern, serpent.

const SURF_BODY := 0
const SURF_ACCENT := 1
const SURF_EYES := 2

var archetype: String = "raptor"
var skeleton: Skeleton3D
var skin: Skin
var body_mesh_instance: MeshInstance3D

var _body_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D

var _stride_phase: float = 0.0
var _anim_time: float = 0.0
var _ko_blend: float = 0.0
var _dead_blend: float = 0.0
var _hit_blend: float = 0.0
var _windup_blend: float = 0.0
var _smooth_look_yaw: float = 0.0
var _smooth_look_pitch: float = 0.0
var _bone_map: Dictionary = {} # String -> int
var _bone_rest_pos: Dictionary = {} # String -> Vector3
var _external_model_loaded: bool = false
var _external_meshes: Array[MeshInstance3D] = []
var _external_anim_player: AnimationPlayer = null
var head_joint: Node3D = null
var leg_pivots: Array[Node3D] = []
var _fresnel_overlay: ShaderMaterial = null

static var _fresnel_shader: Shader = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		NodeUtils.clear_meshes_recursive(self)

static func _get_fresnel_shader() -> Shader:
	if _fresnel_shader == null:
		_fresnel_shader = Shader.new()
		_fresnel_shader.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 rim_color : source_color = vec4(0.48, 0.68, 0.98, 0.80);
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.4;
uniform float rim_intensity : hint_range(0.0, 4.0) = 0.90;
uniform float pulse_speed : hint_range(0.0, 12.0) = 0.0;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), fresnel_power);
	float pulse = (pulse_speed > 0.01) ? (0.72 + 0.28 * sin(TIME * pulse_speed)) : 1.0;
	ALBEDO = rim_color.rgb * rim_intensity * fresnel * pulse;
	ALPHA = clamp(fresnel * rim_color.a * pulse, 0.0, 1.0);
}
"""
	return _fresnel_shader

static func make_mat(col: Color, rough: float = 0.54, metal: float = 0.18, emit: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.65
	return m

func is_external_model_loaded() -> bool:
	return _external_model_loaded

func try_adopt_external_glb(res_path: String) -> bool:
	var target_path := res_path
	if not ResourceLoader.exists(target_path):
		var fname := res_path.get_file()
		var mobs_path := "res://assets/models/mobs/" + fname
		if ResourceLoader.exists(mobs_path):
			target_path = mobs_path
		else:
			return false
	var packed := ResourceLoader.load(target_path) as PackedScene
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	return adopt_external_node(inst)

func try_adopt_species_glb(species_name: String) -> bool:
	if species_name.is_empty():
		return false
	var mob_spec: Dictionary = Asset3DSpecRegistry.get_mob_spec_by_species(species_name)
	var glb_path: String = String(mob_spec.get("glb_path", ""))
	if glb_path.is_empty():
		return false
	return try_adopt_external_glb(glb_path)

func adopt_external_node(inst: Node) -> bool:
	if inst == null:
		return false
	var ext_meshes: Array[MeshInstance3D] = []
	_collect_meshes_recursive(inst, ext_meshes)
	var ext_skel := _find_skeleton_recursive(inst)
	var ext_anim := _find_anim_player_recursive(inst)
	if ext_skel == null and ext_meshes.is_empty():
		if inst.is_inside_tree():
			inst.queue_free()
		else:
			inst.free()
		return false
	if inst.get_parent() != null:
		inst.get_parent().remove_child(inst)
	add_child(inst)
	_external_model_loaded = true
	_external_meshes = ext_meshes
	skeleton = ext_skel
	_external_anim_player = ext_anim
	return true

func _collect_meshes_recursive(n: Node, out: Array[MeshInstance3D]) -> void:
	NodeUtils.collect_meshes_recursive(n, out)

func _find_skeleton_recursive(n: Node) -> Skeleton3D:
	return NodeUtils.find_skeleton_recursive(n)

func _find_anim_player_recursive(n: Node) -> AnimationPlayer:
	return NodeUtils.find_anim_player_recursive(n)

func _bone_global_rest_pos(bname: String) -> Vector3:
	if skeleton == null or not _bone_map.has(bname):
		return (_bone_rest_pos.get(bname, Vector3.ZERO) as Vector3)
	return skeleton.get_bone_global_rest(int(_bone_map[bname])).origin

func _sync_legacy_joint_proxies() -> void:
	if head_joint == null or not is_instance_valid(head_joint):
		head_joint = Node3D.new()
		head_joint.name = "HeadJointProxy"
		head_joint.position = _bone_global_rest_pos("Head") if _bone_map.has("Head") else Vector3(0.0, 1.4, -0.8)
		add_child(head_joint)
	for lp in leg_pivots:
		if lp and is_instance_valid(lp):
			lp.queue_free()
	leg_pivots.clear()
	for leg_b: String in ["LeftUpperLeg", "RightUpperLeg", "FL_Upper", "FR_Upper", "RL_Upper", "RR_Upper", "BL_Upper", "BR_Upper", "L0_Coxa", "R0_Coxa", "L1_Coxa", "R1_Coxa", "L2_Coxa", "R2_Coxa"]:
		if _bone_map.has(leg_b):
			var lp := Node3D.new()
			lp.name = "LegProxy_" + leg_b
			lp.position = _bone_global_rest_pos(leg_b)
			lp.set_meta("bone_name", leg_b)
			add_child(lp)
			leg_pivots.append(lp)

func build(arch: String, primary: Color, accent: Color, eye_col: Color, species_hint: String = "") -> void:
	archetype = arch
	_body_mat = make_mat(primary, 0.56, 0.72 if arch in ["golem", "titan"] else 0.22)
	_accent_mat = make_mat(accent, 0.38, 0.36)
	_eye_mat = make_mat(eye_col, 0.2, 0.0, true)

	if _external_model_loaded or (not species_hint.is_empty() and try_adopt_species_glb(species_hint)) or try_adopt_external_glb("res://assets/models/creatures/%s.glb" % arch):
		_sync_legacy_joint_proxies()
		return

	skeleton = Skeleton3D.new()
	skeleton.name = "CreatureSkeleton"
	add_child(skeleton)

	skin = Skin.new()
	var mesh := ArrayMesh.new()
	var d_body := {}
	var d_acc := {}
	var d_eye := {}

	match archetype:
		"serpent":
			_build_serpent(mesh, d_body, d_acc, d_eye)
		"arachnid":
			_build_arachnid(mesh, d_body, d_acc, d_eye)
		"wyvern":
			_build_wyvern(mesh, d_body, d_acc, d_eye)
		"quadruped":
			_build_quadruped(mesh, d_body, d_acc, d_eye)
		"oni", "titan", "golem", "biped":
			_build_biped_heavy(mesh, d_body, d_acc, d_eye)
		_: # "alpha_rex", "raptor"
			_build_theropod(mesh, d_body, d_acc, d_eye)

	for i in range(skeleton.get_bone_count()):
		skin.add_bind(i, skeleton.get_bone_global_rest(i).affine_inverse())

	_commit_surface(mesh, d_body)
	_commit_surface(mesh, d_acc)
	_commit_surface(mesh, d_eye)

	body_mesh_instance = MeshInstance3D.new()
	body_mesh_instance.name = "SkinnedCreatureMesh"
	body_mesh_instance.mesh = mesh
	body_mesh_instance.skin = skin
	body_mesh_instance.skeleton = NodePath("..")
	body_mesh_instance.extra_cull_margin = 2.0
	body_mesh_instance.set_surface_override_material(SURF_BODY, _body_mat)
	body_mesh_instance.set_surface_override_material(SURF_ACCENT, _accent_mat)
	body_mesh_instance.set_surface_override_material(SURF_EYES, _eye_mat)
	skeleton.add_child(body_mesh_instance)
	_sync_legacy_joint_proxies()

func set_telegraph_emission(enabled: bool, col: Color, energy: float = 1.8) -> void:
	var overlay: ShaderMaterial = null
	if enabled:
		if _fresnel_overlay == null:
			_fresnel_overlay = ShaderMaterial.new()
			_fresnel_overlay.shader = _get_fresnel_shader()
		_fresnel_overlay.set_shader_parameter("rim_color", Color(col.r, col.g, col.b, 0.82))
		_fresnel_overlay.set_shader_parameter("fresnel_power", 3.4)
		_fresnel_overlay.set_shader_parameter("rim_intensity", clampf(energy, 0.4, 2.2))
		_fresnel_overlay.set_shader_parameter("pulse_speed", 0.0)
		overlay = _fresnel_overlay
	if _external_model_loaded:
		for m in _external_meshes:
			if m and is_instance_valid(m):
				m.material_overlay = overlay
		return
	if body_mesh_instance != null and is_instance_valid(body_mesh_instance):
		body_mesh_instance.material_overlay = overlay

func _add_bone(bname: String, parent_name: String, local_pos: Vector3) -> int:
	var p_idx: int = int(_bone_map.get(parent_name, -1)) if not parent_name.is_empty() else -1
	var idx := skeleton.add_bone(bname)
	skeleton.set_bone_parent(idx, p_idx)
	skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, local_pos))
	skeleton.set_bone_pose_position(idx, local_pos)
	skeleton.set_bone_pose_rotation(idx, Quaternion.IDENTITY)
	_bone_map[bname] = idx
	_bone_rest_pos[bname] = local_pos
	return idx

func _pose_rot(bname: String, euler: Vector3, blend: float = 1.0) -> void:
	if not _bone_map.has(bname):
		return
	var idx: int = int(_bone_map[bname])
	var target := Quaternion.from_euler(euler).normalized()
	if blend >= 0.999:
		skeleton.set_bone_pose_rotation(idx, target)
	else:
		var cur := skeleton.get_bone_pose_rotation(idx)
		skeleton.set_bone_pose_rotation(idx, cur.slerp(target, clampf(blend, 0.0, 1.0)))

func _pose_pos(bname: String, offset: Vector3, blend: float = 1.0) -> void:
	if not _bone_map.has(bname):
		return
	var idx: int = int(_bone_map[bname])
	var target: Vector3 = (_bone_rest_pos[bname] as Vector3) + offset
	if blend >= 0.999:
		skeleton.set_bone_pose_position(idx, target)
	else:
		var cur := skeleton.get_bone_pose_position(idx)
		skeleton.set_bone_pose_position(idx, cur.lerp(target, clampf(blend, 0.0, 1.0)))

# --- Shared Lofting & Skinning Helpers ---

static func _ring(center: Vector3, rx: float, rz_f: float, rz_b: float, weights: Array) -> Dictionary:
	return {"center": center, "rx": rx, "rz_f": rz_f, "rz_b": rz_b, "weights": weights}

static func _pack_weights(pairs: Array) -> Dictionary:
	var sorted := pairs.duplicate()
	sorted.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var b_arr := [0, 0, 0, 0]
	var w_arr := [0.0, 0.0, 0.0, 0.0]
	var total := 0.0
	for k in range(mini(4, sorted.size())):
		b_arr[k] = maxi(0, int(sorted[k][0]))
		w_arr[k] = maxf(0.0, float(sorted[k][1]))
		total += w_arr[k]
	if total <= 1e-5:
		w_arr[0] = 1.0
	else:
		for k in range(4):
			w_arr[k] /= total
	return {"b": b_arr, "w": w_arr}

func _add_loft(
	rings: Array,
	segments: int,
	axis_mode: String,
	cap_start: bool,
	cap_end: bool,
	buf: Dictionary
) -> void:
	var verts: PackedVector3Array = buf.get("verts", PackedVector3Array())
	var norms: PackedVector3Array = buf.get("norms", PackedVector3Array())
	var uvs: PackedVector2Array = buf.get("uvs", PackedVector2Array())
	var bones: PackedInt32Array = buf.get("bones", PackedInt32Array())
	var weights: PackedFloat32Array = buf.get("weights", PackedFloat32Array())
	var indices: PackedInt32Array = buf.get("indices", PackedInt32Array())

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
		var v_coord := float(r) / maxf(1.0, float(r_count - 1))

		for s in range(stride):
			var ang := (float(s) / float(segments)) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var pos: Vector3
			if axis_mode == "Z":
				var ry := rz_f if sa >= 0.0 else rz_b
				pos = Vector3(c.x + ca * rx, c.y + sa * ry, c.z)
			elif axis_mode == "X":
				var ry := rz_f if sa >= 0.0 else rz_b
				pos = Vector3(c.x, c.y + sa * ry, c.z + ca * rx)
			else:
				var rz := rz_f if sa < 0.0 else rz_b
				pos = Vector3(c.x + ca * rx, c.y, c.z + sa * rz)
			verts.append(pos)
			norms.append(Vector3.ZERO)
			uvs.append(Vector2(float(s) / float(segments), v_coord))
			for k in range(4):
				bones.append(int(b4[k]))
				weights.append(float(w4[k]))

	var flip_winding := false
	if r_count >= 2 and segments >= 4:
		var mid_r := r_count / 2
		var c_mid: Vector3 = rings[mid_r]["center"]
		var i00 := base_v + mid_r * stride
		var i10 := base_v + (mid_r + 1) * stride
		var i01 := i00 + 1
		if i10 < verts.size() and i01 < verts.size():
			var tri_n := (verts[i01] - verts[i00]).cross(verts[i10] - verts[i00])
			if tri_n.dot(verts[i00] - c_mid) < 0.0:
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

	if cap_start and r_count >= 1:
		var b_pw := _pack_weights(rings[0]["weights"])
		var cp := Vector3.ZERO
		for s in range(segments):
			cp += verts[base_v + s]
		cp /= float(segments)
		var ci := verts.size()
		verts.append(cp)
		norms.append(Vector3.ZERO)
		uvs.append(Vector2(0.5, 0.0))
		for k in range(4):
			bones.append(int(b_pw["b"][k]))
			weights.append(float(b_pw["w"][k]))
		for s in range(segments):
			if not flip_winding:
				new_tris.append_array([ci, base_v + s, base_v + s + 1])
			else:
				new_tris.append_array([ci, base_v + s + 1, base_v + s])

	if cap_end and r_count >= 1:
		var t_pw := _pack_weights(rings[r_count - 1]["weights"])
		var tb := base_v + (r_count - 1) * stride
		var cp := Vector3.ZERO
		for s in range(segments):
			cp += verts[tb + s]
		cp /= float(segments)
		var ci := verts.size()
		verts.append(cp)
		norms.append(Vector3.ZERO)
		uvs.append(Vector2(0.5, 1.0))
		for k in range(4):
			bones.append(int(t_pw["b"][k]))
			weights.append(float(t_pw["w"][k]))
		for s in range(segments):
			if not flip_winding:
				new_tris.append_array([ci, tb + s + 1, tb + s])
			else:
				new_tris.append_array([ci, tb + s, tb + s + 1])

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

	for r in range(r_count):
		var i0 := base_v + r * stride
		var i1 := i0 + segments
		var sm := norms[i0] + norms[i1]
		norms[i0] = sm
		norms[i1] = sm

	for i in range(base_v, verts.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP

	buf["verts"] = verts
	buf["norms"] = norms
	buf["uvs"] = uvs
	buf["bones"] = bones
	buf["weights"] = weights
	buf["indices"] = indices

func _add_sphere_to_buf(center: Vector3, radius: float, bone_idx: int, buf: Dictionary) -> void:
	var verts: PackedVector3Array = buf.get("verts", PackedVector3Array())
	var norms: PackedVector3Array = buf.get("norms", PackedVector3Array())
	var uvs: PackedVector2Array = buf.get("uvs", PackedVector2Array())
	var bones: PackedInt32Array = buf.get("bones", PackedInt32Array())
	var weights: PackedFloat32Array = buf.get("weights", PackedFloat32Array())
	var indices: PackedInt32Array = buf.get("indices", PackedInt32Array())

	var stacks := 7
	var slices := 10
	var base := verts.size()
	for i in range(stacks + 1):
		var v := float(i) / float(stacks)
		var phi := v * PI
		for j in range(slices + 1):
			var u := float(j) / float(slices)
			var th := u * TAU
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			verts.append(center + d * radius)
			norms.append(d.normalized())
			uvs.append(Vector2(u, v))
			bones.append_array(PackedInt32Array([bone_idx, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	for i in range(stacks):
		for j in range(slices):
			var a := base + i * (slices + 1) + j
			var b := a + slices + 1
			indices.append_array(PackedInt32Array([a, b + 1, a + 1, a, b, b + 1]))
	buf["verts"] = verts
	buf["norms"] = norms
	buf["uvs"] = uvs
	buf["bones"] = bones
	buf["weights"] = weights
	buf["indices"] = indices

func _commit_surface(mesh: ArrayMesh, buf: Dictionary) -> void:
	var verts: PackedVector3Array = buf.get("verts", PackedVector3Array())
	if verts.is_empty():
		var b_root := 0
		_add_sphere_to_buf(Vector3.ZERO, 0.001, b_root, buf)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = buf["verts"]
	arrays[Mesh.ARRAY_NORMAL] = buf["norms"]
	arrays[Mesh.ARRAY_TEX_UV] = buf["uvs"]
	arrays[Mesh.ARRAY_BONES] = buf["bones"]
	arrays[Mesh.ARRAY_WEIGHTS] = buf["weights"]
	arrays[Mesh.ARRAY_INDEX] = buf["indices"]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

# --- Archetype Builders ---

func _build_theropod(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	var is_rex := archetype == "alpha_rex"
	var b_pelvis := _add_bone("Pelvis", "", Vector3(0.0, 1.05, 0.05))
	var b_chest := _add_bone("Chest", "Pelvis", Vector3(0.0, 0.14, -0.45))
	var b_neck := _add_bone("Neck", "Chest", Vector3(0.0, 0.22, -0.36))
	var b_head := _add_bone("Head", "Neck", Vector3(0.0, 0.18, -0.26))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.08, -0.06))
	var b_t1 := _add_bone("Tail1", "Pelvis", Vector3(0.0, 0.02, 0.42))
	var b_t2 := _add_bone("Tail2", "Tail1", Vector3(0.0, 0.0, 0.50))
	var b_t3 := _add_bone("Tail3", "Tail2", Vector3(0.0, -0.02, 0.50))

	var sc := 1.24 if is_rex else 0.92
	# Horizontal body + chest + neck + skull
	var spine_rings := [
		_ring(Vector3(0.0, 1.05, 0.42), 0.26 * sc, 0.22 * sc, 0.22 * sc, [[b_pelvis, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 1.06, 0.05), 0.34 * sc, 0.32 * sc, 0.32 * sc, [[b_pelvis, 1.0]]),
		_ring(Vector3(0.0, 1.16, -0.38), 0.36 * sc, 0.34 * sc, 0.34 * sc, [[b_chest, 0.85], [b_pelvis, 0.15]]),
		_ring(Vector3(0.0, 1.34, -0.74), 0.24 * sc, 0.24 * sc, 0.24 * sc, [[b_neck, 0.80], [b_chest, 0.20]]),
		_ring(Vector3(0.0, 1.54, -0.96), 0.22 * sc, 0.22 * sc, 0.22 * sc, [[b_head, 0.90], [b_neck, 0.10]]),
		_ring(Vector3(0.0, 1.56, -1.32), 0.16 * sc, 0.14 * sc, 0.12 * sc, [[b_head, 1.0]]),
		_ring(Vector3(0.0, 1.52, -1.52), 0.10 * sc, 0.08 * sc, 0.08 * sc, [[b_head, 1.0]])
	]
	_add_loft(spine_rings, 14, "Z", true, true, d_body)

	# Articulated Lower Jaw
	var jaw_rings := [
		_ring(Vector3(0.0, 1.43, -1.04), 0.17 * sc, 0.07 * sc, 0.07 * sc, [[b_jaw, 0.90], [b_head, 0.10]]),
		_ring(Vector3(0.0, 1.42, -1.46), 0.09 * sc, 0.05 * sc, 0.05 * sc, [[b_jaw, 1.0]])
	]
	_add_loft(jaw_rings, 10, "Z", true, true, d_body)

	# Tail
	var tail_rings := [
		_ring(Vector3(0.0, 1.05, 0.45), 0.23 * sc, 0.20 * sc, 0.20 * sc, [[b_t1, 0.70], [b_pelvis, 0.30]]),
		_ring(Vector3(0.0, 1.05, 0.94), 0.16 * sc, 0.14 * sc, 0.14 * sc, [[b_t2, 0.80], [b_t1, 0.20]]),
		_ring(Vector3(0.0, 1.03, 1.44), 0.10 * sc, 0.09 * sc, 0.09 * sc, [[b_t3, 0.85], [b_t2, 0.15]]),
		_ring(Vector3(0.0, 1.00, 1.88), 0.04 * sc, 0.04 * sc, 0.04 * sc, [[b_t3, 1.0]])
	]
	_add_loft(tail_rings, 10, "Z", false, true, d_body)

	# Dorsal crest spines (accent)
	for i in range(4):
		var sp_z := -0.45 + float(i) * 0.32
		var b_sp := b_chest if i < 2 else b_pelvis
		var sp_rings := [
			_ring(Vector3(0.0, 1.36 - float(i) * 0.06, sp_z), 0.05, 0.10, 0.10, [[b_sp, 1.0]]),
			_ring(Vector3(0.0, 1.68 - float(i) * 0.05, sp_z + 0.06), 0.012, 0.03, 0.03, [[b_sp, 1.0]])
		]
		_add_loft(sp_rings, 8, "Y", false, true, d_acc)

	# Eyes
	for side in [-1.0, 1.0]:
		_add_sphere_to_buf(Vector3(side * 0.16 * sc, 1.59, -1.16), 0.055 * sc, b_head, d_eye)

	# Digitigrade 2-Bone Hind Legs
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var lx := sgn * 0.32 * sc
		var b_ul := _add_bone(pref + "UpperLeg", "Pelvis", Vector3(lx, -0.05, 0.0))
		var b_ll := _add_bone(pref + "LowerLeg", pref + "UpperLeg", Vector3(0.0, -0.50, -0.10))
		var b_ft := _add_bone(pref + "Foot", pref + "LowerLeg", Vector3(0.0, -0.46, 0.12))
		var leg_rings := [
			_ring(Vector3(lx, 0.0, -0.04), 0.09 * sc, 0.14 * sc, 0.10 * sc, [[b_ft, 1.0]]),
			_ring(Vector3(lx, 0.08, 0.08), 0.08 * sc, 0.08 * sc, 0.08 * sc, [[b_ft, 0.65], [b_ll, 0.35]]),
			_ring(Vector3(lx, 0.48, -0.06), 0.10 * sc, 0.11 * sc, 0.11 * sc, [[b_ll, 0.65], [b_ul, 0.35]]),
			_ring(Vector3(lx, 0.98, 0.05), 0.16 * sc, 0.18 * sc, 0.18 * sc, [[b_ul, 0.85], [b_pelvis, 0.15]])
		]
		_add_loft(leg_rings, 10, "Y", true, true, d_body)

	# Small predatory forearms
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var ax := sgn * 0.28 * sc
		var b_ua := _add_bone(pref + "UpperArm", "Chest", Vector3(ax, -0.16, -0.18))
		var arm_rings := [
			_ring(Vector3(ax, 0.78, -0.72), 0.04 * sc, 0.05 * sc, 0.05 * sc, [[b_ua, 1.0]]),
			_ring(Vector3(ax, 1.02, -0.56), 0.06 * sc, 0.07 * sc, 0.07 * sc, [[b_ua, 0.80], [b_chest, 0.20]])
		]
		_add_loft(arm_rings, 8, "Y", true, true, d_acc)

func _build_quadruped(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	var b_pelvis := _add_bone("Pelvis", "", Vector3(0.0, 0.92, 0.35))
	var b_spine := _add_bone("Spine", "Pelvis", Vector3(0.0, 0.02, -0.35))
	var b_chest := _add_bone("Chest", "Spine", Vector3(0.0, 0.04, -0.35))
	var b_neck := _add_bone("Neck", "Chest", Vector3(0.0, 0.18, -0.28))
	var b_head := _add_bone("Head", "Neck", Vector3(0.0, 0.12, -0.24))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.08, -0.05))
	var b_t1 := _add_bone("Tail1", "Pelvis", Vector3(0.0, 0.02, 0.35))
	var b_t2 := _add_bone("Tail2", "Tail1", Vector3(0.0, -0.04, 0.40))

	var body_rings := [
		_ring(Vector3(0.0, 0.92, 0.68), 0.24, 0.22, 0.22, [[b_pelvis, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 0.94, 0.32), 0.34, 0.32, 0.32, [[b_pelvis, 0.90], [b_spine, 0.10]]),
		_ring(Vector3(0.0, 0.96, 0.0), 0.32, 0.30, 0.30, [[b_spine, 1.0]]),
		_ring(Vector3(0.0, 1.00, -0.38), 0.38, 0.36, 0.34, [[b_chest, 0.90], [b_spine, 0.10]]),
		_ring(Vector3(0.0, 1.14, -0.66), 0.24, 0.24, 0.24, [[b_neck, 0.80], [b_chest, 0.20]]),
		_ring(Vector3(0.0, 1.28, -0.92), 0.22, 0.22, 0.22, [[b_head, 0.90], [b_neck, 0.10]]),
		_ring(Vector3(0.0, 1.24, -1.24), 0.14, 0.12, 0.12, [[b_head, 1.0]])
	]
	_add_loft(body_rings, 14, "Z", true, true, d_body)

	var jaw_rings := [
		_ring(Vector3(0.0, 1.15, -0.96), 0.14, 0.06, 0.06, [[b_jaw, 0.9], [b_head, 0.1]]),
		_ring(Vector3(0.0, 1.14, -1.22), 0.09, 0.05, 0.05, [[b_jaw, 1.0]])
	]
	_add_loft(jaw_rings, 10, "Z", true, true, d_body)

	var tail_rings := [
		_ring(Vector3(0.0, 0.93, 0.70), 0.13, 0.12, 0.12, [[b_t1, 0.80], [b_pelvis, 0.20]]),
		_ring(Vector3(0.0, 0.90, 1.10), 0.08, 0.08, 0.08, [[b_t2, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 0.86, 1.48), 0.04, 0.04, 0.04, [[b_t2, 1.0]])
	]
	_add_loft(tail_rings, 10, "Z", false, true, d_acc)

	for side in [-1.0, 1.0]:
		_add_sphere_to_buf(Vector3(side * 0.14, 1.32, -1.04), 0.045, b_head, d_eye)

	# 4 articulated digitigrade legs: Upper -> Lower -> Carpal/Hock -> Paw (min_y = 0.0)
	var leg_defs := [
		["FL", "Chest", Vector3(-0.28, -0.10, -0.04), true],
		["FR", "Chest", Vector3(0.28, -0.10, -0.04), true],
		["RL", "Pelvis", Vector3(-0.28, -0.06, 0.06), false],
		["RR", "Pelvis", Vector3(0.28, -0.06, 0.06), false]
	]
	for ld in leg_defs:
		var pref := String(ld[0])
		var parent_n := String(ld[1])
		var off: Vector3 = ld[2]
		var is_front: bool = bool(ld[3])
		var parent_gpos: Vector3 = _bone_global_rest_pos(parent_n)
		var hip_w := parent_gpos + off
		var mid_w := Vector3(hip_w.x, 0.50, hip_w.z + (0.06 if is_front else -0.06))
		var joint_w := Vector3(hip_w.x, 0.18, hip_w.z + (-0.01 if is_front else 0.07))
		var paw_w := Vector3(hip_w.x, 0.04, hip_w.z - 0.04)
		var b_p := int(_bone_map[parent_n])
		var b_u := _add_bone(pref + "_Upper", parent_n, off)
		var b_l := _add_bone(pref + "_Lower", pref + "_Upper", mid_w - hip_w)
		var mid_bone_name := pref + ("_Carpal" if is_front else "_Hock")
		var b_j := _add_bone(mid_bone_name, pref + "_Lower", joint_w - mid_w)
		var b_pw := _add_bone(pref + "_Paw", mid_bone_name, paw_w - joint_w)
		var l_rings := [
			_ring(Vector3(paw_w.x, 0.0, paw_w.z - 0.02), 0.088, 0.115, 0.085, [[b_pw, 1.0]]),
			_ring(Vector3(paw_w.x, 0.05, paw_w.z), 0.080, 0.098, 0.082, [[b_pw, 0.80], [b_j, 0.20]]),
			_ring(joint_w, 0.068, 0.072, 0.072, [[b_j, 0.65], [b_l, 0.35]]),
			_ring(mid_w, 0.088, 0.095, 0.095, [[b_l, 0.60], [b_u, 0.40]]),
			_ring(hip_w, 0.125, 0.135, 0.135, [[b_u, 0.80], [b_p, 0.20]])
		]
		_add_loft(l_rings, 10, "Y", true, true, d_body)

func _build_biped_heavy(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	var is_oni := archetype == "oni"
	var b_pelvis := _add_bone("Pelvis", "", Vector3(0.0, 1.00, 0.0))
	var b_spine := _add_bone("Spine", "Pelvis", Vector3(0.0, 0.22, 0.0))
	var b_chest := _add_bone("Chest", "Spine", Vector3(0.0, 0.28, 0.0))
	var b_neck := _add_bone("Neck", "Chest", Vector3(0.0, 0.26, 0.0))
	var b_head := _add_bone("Head", "Neck", Vector3(0.0, 0.12, -0.02))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.08, -0.05))

	var w_sc := 1.25 if archetype == "titan" else 1.0
	var torso_rings := [
		_ring(Vector3(0.0, 0.90, 0.0), 0.34 * w_sc, 0.26 * w_sc, 0.28 * w_sc, [[b_pelvis, 1.0]]),
		_ring(Vector3(0.0, 1.18, 0.0), 0.32 * w_sc, 0.25 * w_sc, 0.26 * w_sc, [[b_spine, 0.80], [b_pelvis, 0.20]]),
		_ring(Vector3(0.0, 1.54, -0.02), 0.44 * w_sc, 0.32 * w_sc, 0.30 * w_sc, [[b_chest, 0.92], [b_spine, 0.08]]),
		_ring(Vector3(0.0, 1.76, 0.0), 0.20 * w_sc, 0.18 * w_sc, 0.18 * w_sc, [[b_neck, 0.70], [b_chest, 0.30]]),
		_ring(Vector3(0.0, 1.92, -0.02), 0.22 * w_sc, 0.22 * w_sc, 0.22 * w_sc, [[b_head, 1.0]]),
		_ring(Vector3(0.0, 2.10, -0.02), 0.16 * w_sc, 0.18 * w_sc, 0.18 * w_sc, [[b_head, 1.0]])
	]
	_add_loft(torso_rings, 14, "Y", true, true, d_body)

	var jaw_rings := [
		_ring(Vector3(0.0, 1.80, -0.14), 0.14 * w_sc, 0.09, 0.08, [[b_jaw, 0.85], [b_head, 0.15]]),
		_ring(Vector3(0.0, 1.86, -0.14), 0.15 * w_sc, 0.09, 0.08, [[b_jaw, 0.90], [b_head, 0.10]])
	]
	_add_loft(jaw_rings, 10, "Y", true, true, d_body)

	# Pauldrons & Oni Horns (skinned cleanly to Chest & Head!)
	for side in [-1.0, 1.0]:
		var px: float = float(side) * 0.48 * w_sc
		var pd_rings := [
			_ring(Vector3(px, 1.54, 0.0), 0.16 * w_sc, 0.20 * w_sc, 0.20 * w_sc, [[b_chest, 1.0]]),
			_ring(Vector3(px * 0.92, 1.72, 0.0), 0.12 * w_sc, 0.16 * w_sc, 0.16 * w_sc, [[b_chest, 1.0]])
		]
		_add_loft(pd_rings, 10, "Y", true, true, d_acc)

		if is_oni or archetype == "titan":
			var horn_rings := [
				_ring(Vector3(side * 0.14, 2.06, -0.05), 0.048, 0.048, 0.048, [[b_head, 1.0]]),
				_ring(Vector3(side * 0.22, 2.26, -0.10), 0.028, 0.028, 0.028, [[b_head, 1.0]]),
				_ring(Vector3(side * 0.26, 2.42, -0.06), 0.010, 0.010, 0.010, [[b_head, 1.0]])
			]
			_add_loft(horn_rings, 8, "Y", false, true, d_acc)

		_add_sphere_to_buf(Vector3(side * 0.09 * w_sc, 1.96, -0.20 * w_sc), 0.048, b_head, d_eye)

	# Articulated 2-Bone Arms
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var ax := sgn * 0.50 * w_sc
		var b_ua := _add_bone(pref + "UpperArm", "Chest", Vector3(ax, 0.08, 0.0))
		var b_la := _add_bone(pref + "LowerArm", pref + "UpperArm", Vector3(0.0, -0.44, 0.0))
		var arm_rings := [
			_ring(Vector3(ax, 0.72, -0.02), 0.11 * w_sc, 0.11 * w_sc, 0.11 * w_sc, [[b_la, 1.0]]),
			_ring(Vector3(ax, 1.14, 0.0), 0.13 * w_sc, 0.13 * w_sc, 0.13 * w_sc, [[b_la, 0.55], [b_ua, 0.45]]),
			_ring(Vector3(ax, 1.56, 0.0), 0.15 * w_sc, 0.15 * w_sc, 0.15 * w_sc, [[b_ua, 0.85], [b_chest, 0.15]])
		]
		_add_loft(arm_rings, 10, "Y", true, true, d_body)

	# Articulated 2-Bone Legs
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var lx := sgn * 0.22 * w_sc
		var b_ul := _add_bone(pref + "UpperLeg", "Pelvis", Vector3(lx, -0.04, 0.0))
		var b_ll := _add_bone(pref + "LowerLeg", pref + "UpperLeg", Vector3(0.0, -0.48, 0.0))
		var leg_rings := [
			_ring(Vector3(lx, 0.0, -0.02), 0.12 * w_sc, 0.15 * w_sc, 0.12 * w_sc, [[b_ll, 1.0]]),
			_ring(Vector3(lx, 0.48, 0.0), 0.14 * w_sc, 0.14 * w_sc, 0.14 * w_sc, [[b_ll, 0.55], [b_ul, 0.45]]),
			_ring(Vector3(lx, 0.96, 0.0), 0.17 * w_sc, 0.17 * w_sc, 0.17 * w_sc, [[b_ul, 0.85], [b_pelvis, 0.15]])
		]
		_add_loft(leg_rings, 10, "Y", true, true, d_body)

func _build_arachnid(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	var b_pelvis := _add_bone("Pelvis", "", Vector3(0.0, 0.62, 0.10))
	var b_chest := _add_bone("Chest", "Pelvis", Vector3(0.0, 0.0, -0.45))
	var b_head := _add_bone("Head", "Chest", Vector3(0.0, 0.04, -0.35))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.04, -0.15))
	var b_t1 := _add_bone("Tail1", "Pelvis", Vector3(0.0, 0.18, 0.48))
	var b_t2 := _add_bone("Tail2", "Tail1", Vector3(0.0, 0.36, 0.08))

	var body_rings := [
		_ring(Vector3(0.0, 0.64, 0.55), 0.34, 0.24, 0.24, [[b_pelvis, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 0.64, 0.10), 0.48, 0.30, 0.30, [[b_pelvis, 1.0]]),
		_ring(Vector3(0.0, 0.62, -0.36), 0.36, 0.24, 0.24, [[b_chest, 0.85], [b_pelvis, 0.15]]),
		_ring(Vector3(0.0, 0.66, -0.72), 0.26, 0.20, 0.20, [[b_head, 0.95], [b_chest, 0.05]]),
		_ring(Vector3(0.0, 0.64, -0.92), 0.14, 0.12, 0.12, [[b_head, 1.0]])
	]
	_add_loft(body_rings, 14, "Z", true, true, d_body)

	# Raised Arachnid / Scorpion Stinger Tail
	var tail_rings := [
		_ring(Vector3(0.0, 0.68, 0.56), 0.14, 0.14, 0.14, [[b_t1, 0.80], [b_pelvis, 0.20]]),
		_ring(Vector3(0.0, 1.02, 0.66), 0.10, 0.10, 0.10, [[b_t2, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 1.32, 0.42), 0.04, 0.04, 0.04, [[b_t2, 1.0]])
	]
	_add_loft(tail_rings, 8, "Y", false, true, d_acc)

	for side in [-1.0, 1.0]:
		_add_sphere_to_buf(Vector3(side * 0.12, 0.70, -0.84), 0.05, b_head, d_eye)

	# 6 3-segment Arachnid Legs (Coxa -> Femur -> Tibia)
	var z_rows := [-0.42, -0.05, 0.32]
	for r_i in range(3):
		var zr: float = float(z_rows[r_i])
		var parent_n := "Chest" if r_i == 0 else "Pelvis"
		var b_p := int(_bone_map[parent_n])
		var p_rest: Vector3 = _bone_global_rest_pos(parent_n)
		for side in [-1.0, 1.0]:
			var tag := "L%d" % r_i if side < 0.0 else "R%d" % r_i
			var coxa_w := Vector3(side * 0.36, 0.60, zr)
			var femur_w := Vector3(side * 0.78, 0.82, zr)
			var tibia_mid_w := Vector3(side * 0.91, 0.42, zr)
			var tip_w := Vector3(side * 1.02, 0.024, zr)
			var b_c := _add_bone(tag + "_Coxa", parent_n, coxa_w - p_rest)
			var b_f := _add_bone(tag + "_Femur", tag + "_Coxa", femur_w - coxa_w)
			var b_t := _add_bone(tag + "_Tibia", tag + "_Femur", tip_w - femur_w)
			var leg_rings := [
				_ring(coxa_w, 0.075, 0.075, 0.075, [[b_c, 0.75], [b_p, 0.25]]),
				_ring(femur_w, 0.065, 0.065, 0.065, [[b_f, 0.80], [b_c, 0.20]]),
				_ring(tibia_mid_w, 0.048, 0.048, 0.048, [[b_t, 0.65], [b_f, 0.35]]),
				_ring(tip_w, 0.024, 0.024, 0.024, [[b_t, 1.0]])
			]
			_add_loft(leg_rings, 8, "X", true, true, d_body)

func _build_wyvern(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	var b_pelvis := _add_bone("Pelvis", "", Vector3(0.0, 1.15, 0.15))
	var b_chest := _add_bone("Chest", "Pelvis", Vector3(0.0, 0.14, -0.42))
	var b_neck := _add_bone("Neck", "Chest", Vector3(0.0, 0.22, -0.34))
	var b_head := _add_bone("Head", "Neck", Vector3(0.0, 0.16, -0.32))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.07, -0.05))
	var b_t1 := _add_bone("Tail1", "Pelvis", Vector3(0.0, -0.02, 0.45))
	var b_t2 := _add_bone("Tail2", "Tail1", Vector3(0.0, -0.02, 0.50))

	var body_rings := [
		_ring(Vector3(0.0, 1.14, 0.55), 0.22, 0.20, 0.20, [[b_pelvis, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 1.16, 0.15), 0.30, 0.28, 0.28, [[b_pelvis, 1.0]]),
		_ring(Vector3(0.0, 1.28, -0.28), 0.34, 0.32, 0.30, [[b_chest, 0.90], [b_pelvis, 0.10]]),
		_ring(Vector3(0.0, 1.48, -0.62), 0.18, 0.18, 0.18, [[b_neck, 0.85], [b_chest, 0.15]]),
		_ring(Vector3(0.0, 1.66, -0.94), 0.20, 0.18, 0.18, [[b_head, 0.90], [b_neck, 0.10]]),
		_ring(Vector3(0.0, 1.64, -1.28), 0.11, 0.10, 0.10, [[b_head, 1.0]])
	]
	_add_loft(body_rings, 14, "Z", true, true, d_body)

	var jaw_rings := [
		_ring(Vector3(0.0, 1.56, -0.98), 0.13, 0.06, 0.06, [[b_jaw, 0.9], [b_head, 0.1]]),
		_ring(Vector3(0.0, 1.54, -1.26), 0.08, 0.04, 0.04, [[b_jaw, 1.0]])
	]
	_add_loft(jaw_rings, 10, "Z", true, true, d_body)

	var tail_rings := [
		_ring(Vector3(0.0, 1.14, 0.56), 0.18, 0.16, 0.16, [[b_t1, 0.75], [b_pelvis, 0.25]]),
		_ring(Vector3(0.0, 1.10, 1.08), 0.10, 0.10, 0.10, [[b_t2, 0.85], [b_t1, 0.15]]),
		_ring(Vector3(0.0, 1.06, 1.62), 0.04, 0.04, 0.04, [[b_t2, 1.0]])
	]
	_add_loft(tail_rings, 10, "Z", false, true, d_acc)

	for side in [-1.0, 1.0]:
		_add_sphere_to_buf(Vector3(side * 0.12, 1.72, -1.06), 0.045, b_head, d_eye)

	# 2-Segment Articulated Wings (WingInner -> WingOuter)
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var b_wi := _add_bone(pref + "WingInner", "Chest", Vector3(sgn * 0.30, 0.12, 0.02))
		var b_wo := _add_bone(pref + "WingOuter", pref + "WingInner", Vector3(sgn * 0.85, 0.04, 0.04))
		var wing_rings := [
			_ring(Vector3(sgn * 0.30, 1.40, -0.22), 0.36, 0.05, 0.05, [[b_wi, 0.85], [b_chest, 0.15]]),
			_ring(Vector3(sgn * 1.12, 1.44, -0.18), 0.42, 0.04, 0.04, [[b_wo, 0.65], [b_wi, 0.35]]),
			_ring(Vector3(sgn * 1.98, 1.42, -0.05), 0.16, 0.02, 0.02, [[b_wo, 1.0]])
		]
		_add_loft(wing_rings, 8, "X", true, true, d_acc)

	# Hind legs
	for side_cfg in [[-1.0, "Left"], [1.0, "Right"]]:
		var sgn := float(side_cfg[0])
		var pref := String(side_cfg[1])
		var lx := sgn * 0.26
		var b_ul := _add_bone(pref + "UpperLeg", "Pelvis", Vector3(lx, -0.05, 0.0))
		var b_ll := _add_bone(pref + "LowerLeg", pref + "UpperLeg", Vector3(0.0, -0.52, -0.08))
		var leg_rings := [
			_ring(Vector3(lx, 0.0, -0.02), 0.08, 0.12, 0.09, [[b_ll, 1.0]]),
			_ring(Vector3(lx, 0.56, -0.06), 0.10, 0.10, 0.10, [[b_ll, 0.55], [b_ul, 0.45]]),
			_ring(Vector3(lx, 1.10, 0.12), 0.14, 0.14, 0.14, [[b_ul, 0.85], [b_pelvis, 0.15]])
		]
		_add_loft(leg_rings, 10, "Y", true, true, d_body)

func _build_serpent(_mesh: ArrayMesh, d_body: Dictionary, d_acc: Dictionary, d_eye: Dictionary) -> void:
	# 5-segment serpentine chain + Head + Jaw
	var b0 := _add_bone("Seg0", "", Vector3(0.0, 0.34, 1.2))
	var b1 := _add_bone("Seg1", "Seg0", Vector3(0.0, 0.02, -0.60))
	var b2 := _add_bone("Seg2", "Seg1", Vector3(0.0, 0.06, -0.60))
	var b3 := _add_bone("Seg3", "Seg2", Vector3(0.0, 0.16, -0.55))
	var b4 := _add_bone("Seg4", "Seg3", Vector3(0.0, 0.22, -0.45))
	var b_head := _add_bone("Head", "Seg4", Vector3(0.0, 0.08, -0.35))
	var b_jaw := _add_bone("Jaw", "Head", Vector3(0.0, -0.08, -0.05))

	var body_rings := [
		_ring(Vector3(0.0, 0.22, 1.75), 0.05, 0.05, 0.05, [[b0, 1.0]]),
		_ring(Vector3(0.0, 0.32, 1.20), 0.18, 0.17, 0.17, [[b0, 0.90], [b1, 0.10]]),
		_ring(Vector3(0.0, 0.36, 0.60), 0.26, 0.24, 0.24, [[b1, 0.85], [b0, 0.15]]),
		_ring(Vector3(0.0, 0.42, 0.00), 0.30, 0.27, 0.27, [[b2, 0.85], [b1, 0.15]]),
		_ring(Vector3(0.0, 0.58, -0.55), 0.34, 0.26, 0.26, [[b3, 0.85], [b2, 0.15]]),
		_ring(Vector3(0.0, 0.80, -1.00), 0.38, 0.24, 0.24, [[b4, 0.90], [b3, 0.10]]), # Flared serpent hood!
		_ring(Vector3(0.0, 0.88, -1.35), 0.24, 0.20, 0.20, [[b_head, 0.90], [b4, 0.10]]),
		_ring(Vector3(0.0, 0.86, -1.70), 0.14, 0.11, 0.11, [[b_head, 1.0]])
	]
	_add_loft(body_rings, 14, "Z", true, true, d_body)

	var jaw_rings := [
		_ring(Vector3(0.0, 0.78, -1.38), 0.16, 0.07, 0.07, [[b_jaw, 0.90], [b_head, 0.10]]),
		_ring(Vector3(0.0, 0.77, -1.68), 0.10, 0.05, 0.05, [[b_jaw, 1.0]])
	]
	_add_loft(jaw_rings, 10, "Z", true, true, d_body)

	for i in range(4):
		var b_seg: int = [b1, b2, b3, b4][i]
		var z_c := 0.5 - float(i) * 0.48
		var y_c := 0.60 + float(i) * 0.12
		var fin_rings := [
			_ring(Vector3(0.0, y_c, z_c), 0.04, 0.10, 0.10, [[b_seg, 1.0]]),
			_ring(Vector3(0.0, y_c + 0.24, z_c + 0.05), 0.01, 0.03, 0.03, [[b_seg, 1.0]])
		]
		_add_loft(fin_rings, 8, "Y", false, true, d_acc)

	for side in [-1.0, 1.0]:
		_add_sphere_to_buf(Vector3(side * 0.15, 0.94, -1.52), 0.052, b_head, d_eye)

# --- Procedural & External Skeletal Animation ---

func _pick_external_anim_name(candidates: Array[String]) -> String:
	if _external_anim_player == null:
		return ""
	var anim_list := _external_anim_player.get_animation_list()
	for cand in candidates:
		for raw_name in anim_list:
			var full := String(raw_name)
			var s := full.get_slice("/", full.get_slice_count("/") - 1).to_lower().strip_edges()
			if s == cand or s.ends_with(cand):
				return full
	return ""

func update_animation(delta: float, state: Dictionary) -> void:
	var d := clampf(delta, 0.0, 0.05)
	_anim_time += d

	var vel: Vector3 = state.get("velocity", Vector3.ZERO)
	var horiz_speed := Vector2(vel.x, vel.z).length()
	var is_dead := bool(state.get("is_dead", false))
	var is_ko := float(state.get("knocked_out_timer", 0.0)) > 0.0
	var is_stun := float(state.get("stun_timer", 0.0)) > 0.0
	var is_hit := float(state.get("hit_flash_timer", 0.0)) > 0.0
	var is_windup := bool(state.get("is_winding_up", false)) or float(state.get("boss_slam_windup", 0.0)) > 0.0
	var raw_yaw := float(state.get("look_yaw", 0.0))
	var raw_pitch := float(state.get("look_pitch", 0.0))
	var wrapped_yaw := wrapf(raw_yaw, -PI, PI) if is_finite(raw_yaw) else 0.0
	var rear_fade := 1.0 - clampf((absf(wrapped_yaw) - 1.55) / 0.85, 0.0, 1.0)
	var safe_yaw := clampf(wrapped_yaw, -0.60, 0.60) * rear_fade
	var safe_pitch := clampf(raw_pitch, -0.38, 0.38) * rear_fade if is_finite(raw_pitch) else 0.0
	if is_dead or is_ko:
		safe_yaw = 0.0
		safe_pitch = 0.0
	_smooth_look_yaw = clampf(lerpf(_smooth_look_yaw, safe_yaw, clampf(d * 8.0, 0.0, 1.0)), -0.60, 0.60)
	_smooth_look_pitch = clampf(lerpf(_smooth_look_pitch, safe_pitch, clampf(d * 8.0, 0.0, 1.0)), -0.38, 0.38)

	if _external_model_loaded:
		if _external_anim_player != null:
			var chosen := ""
			var fallback_kind := "idle"
			if is_dead:
				chosen = _pick_external_anim_name(["die", "death", "dead", "knockout", "down", "idle"])
				fallback_kind = "death"
			elif is_ko:
				chosen = _pick_external_anim_name(["knockout", "die", "death", "down", "idle"])
				fallback_kind = "death"
			elif is_hit:
				chosen = _pick_external_anim_name(["hit", "hurt", "damage", "stun", "idle"])
				fallback_kind = "hit"
			elif is_stun:
				chosen = _pick_external_anim_name(["stun", "hit", "hurt", "idle"])
				fallback_kind = "hit"
			elif is_windup:
				chosen = _pick_external_anim_name(["attack", "bite", "windup", "roar", "strike"])
				fallback_kind = "attack"
			elif horiz_speed > 0.25:
				chosen = _pick_external_anim_name(["run", "gallop", "flying", "fly", "walk", "move", "swim"])
				fallback_kind = "walk"
			else:
				chosen = _pick_external_anim_name(["flying", "fly", "idle", "breathe"])
				fallback_kind = "idle"
			if chosen.is_empty():
				chosen = CreatureAssetLibrary.resolve_clip(_external_anim_player, fallback_kind)
			if chosen.is_empty():
				chosen = CreatureAssetLibrary.resolve_clip(_external_anim_player, "idle")
			if not chosen.is_empty() and (not _external_anim_player.is_playing() or _external_anim_player.current_animation != chosen):
				_external_anim_player.play(chosen, 0.12)
		return

	if skeleton == null:
		return

	_dead_blend = lerpf(_dead_blend, 1.0 if is_dead else 0.0, clampf(d * 8.0, 0.0, 1.0))
	_ko_blend = lerpf(_ko_blend, 1.0 if (is_ko and not is_dead) else 0.0, clampf(d * 8.0, 0.0, 1.0))
	_hit_blend = lerpf(_hit_blend, 1.0 if (is_hit and not is_ko and not is_dead) else 0.0, clampf(d * 18.0, 0.0, 1.0))
	_windup_blend = lerpf(_windup_blend, 1.0 if (is_windup and not is_ko and not is_stun and not is_dead) else 0.0, clampf(d * 12.0, 0.0, 1.0))

	if horiz_speed > 0.25 and not is_ko and not is_stun and not is_dead:
		_stride_phase += d * maxf(2.5, horiz_speed * 1.95)
	var move_amp := clampf(horiz_speed / 5.5, 0.0, 1.0) if (not is_ko and not is_stun and not is_dead) else 0.0
	var breath := sin(_anim_time * 2.2)
	var blend := clampf(d * 12.0, 0.0, 1.0)

	if _dead_blend > 0.05:
		_animate_knockout(_dead_blend)
		_apply_proxy_rotations()
		return

	if _ko_blend > 0.05:
		_animate_knockout(_ko_blend)
		_apply_proxy_rotations()
		return

	match archetype:
		"serpent":
			_animate_serpent(blend, move_amp, breath)
		"arachnid":
			_animate_arachnid(blend, move_amp, breath, is_stun)
		"wyvern":
			_animate_wyvern(blend, move_amp, breath, is_stun)
		"quadruped":
			_animate_quadruped(blend, move_amp, breath, is_stun)
		"oni", "titan", "golem", "biped":
			_animate_biped_heavy(blend, move_amp, breath, is_stun)
		_:
			_animate_theropod(blend, move_amp, breath, is_stun)
	_apply_proxy_rotations()

func _apply_proxy_rotations() -> void:
	if skeleton == null:
		return
	if head_joint != null and is_instance_valid(head_joint) and _bone_map.has("Head"):
		var q := skeleton.get_bone_pose_rotation(int(_bone_map["Head"])).normalized()
		var eul := q.get_euler()
		head_joint.rotation = Vector3(
			clampf(eul.x, -0.75, 0.75),
			clampf(eul.y, -0.85, 0.85),
			clampf(eul.z, -0.45, 0.45)
		)
	for lp in leg_pivots:
		if lp and is_instance_valid(lp) and lp.has_meta("bone_name"):
			var bname: String = String(lp.get_meta("bone_name"))
			if _bone_map.has(bname):
				lp.rotation = skeleton.get_bone_pose_rotation(int(_bone_map[bname])).normalized().get_euler()

func _animate_knockout(k: float) -> void:
	# Grounded skeletal collapse (no rigid tipping board)
	_pose_pos("Pelvis", Vector3(0.0, -0.45 * k, 0.0), k)
	_pose_rot("Pelvis", Vector3(0.0, 0.0, 0.85 * k), k)
	_pose_rot("Spine", Vector3(-0.35 * k, 0.0, 0.25 * k), k)
	_pose_rot("Chest", Vector3(-0.30 * k, 0.0, 0.20 * k), k)
	_pose_rot("Neck", Vector3(-0.18 * k, 0.12 * k, 0.0), k)
	_pose_rot("Head", Vector3(-0.35 * k, 0.20 * k, 0.0), k)
	_pose_rot("Jaw", Vector3(-0.35 * k, 0.0, 0.0), k)
	_pose_rot("LeftUpperLeg", Vector3(0.65 * k, 0.0, -0.45 * k), k)
	_pose_rot("RightUpperLeg", Vector3(-0.35 * k, 0.0, 0.55 * k), k)
	_pose_rot("LeftLowerLeg", Vector3(-0.95 * k, 0.0, 0.0), k)
	_pose_rot("RightLowerLeg", Vector3(-0.65 * k, 0.0, 0.0), k)

func _animate_theropod(blend: float, move_amp: float, breath: float, is_stun: bool) -> void:
	var s := sin(_stride_phase)
	var c := cos(_stride_phase)
	var bob := absf(s) * 0.08 * move_amp + breath * 0.018
	var hit_recoil := 0.24 * _hit_blend
	_pose_pos("Pelvis", Vector3(0.0, bob, 0.0), blend)
	_pose_rot("Pelvis", Vector3(-0.08 * move_amp + 0.28 * _windup_blend + hit_recoil * 0.5, c * 0.10 * move_amp, 0.0), blend)
	_pose_rot("Chest", Vector3(-0.08 * move_amp + 0.32 * _windup_blend - (0.35 if is_stun else 0.0) + hit_recoil, -c * 0.14 * move_amp + _smooth_look_yaw * 0.20, 0.0), blend)
	_pose_rot("Neck", Vector3(0.18 * _windup_blend + breath * 0.04 + _smooth_look_pitch * 0.40, _smooth_look_yaw * 0.35, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.12 * _windup_blend + (0.28 if is_stun else 0.0) + hit_recoil * 0.6 + _smooth_look_pitch * 0.60, -0.55, 0.55),
		clampf((sin(_anim_time * 3.0) * 0.16 if is_stun else 0.0) + _smooth_look_yaw * 0.45, -0.60, 0.60),
		0.0
	), blend)
	_pose_rot("Jaw", Vector3(-0.55 * _windup_blend - 0.04 * (0.5 + 0.5 * breath) - 0.18 * _hit_blend, 0.0, 0.0), blend)

	var tail_whip := 1.0 + _windup_blend * 0.65
	_pose_rot("Tail1", Vector3(0.04 * breath, (s * 0.22 * move_amp + sin(_anim_time * 1.4) * 0.08) * tail_whip, 0.0), blend)
	_pose_rot("Tail2", Vector3(0.0, (s * 0.28 * move_amp + sin(_anim_time * 1.4 - 0.6) * 0.10) * tail_whip, 0.0), blend)
	_pose_rot("Tail3", Vector3(0.0, (s * 0.32 * move_amp + sin(_anim_time * 1.4 - 1.2) * 0.12) * tail_whip, 0.0), blend)

	var l_hip := s * 0.58 * move_amp
	var r_hip := -s * 0.58 * move_amp
	var l_knee := -maxf(0.0, c) * 0.72 * move_amp - 0.12
	var r_knee := -maxf(0.0, -c) * 0.72 * move_amp - 0.12
	_pose_rot("LeftUpperLeg", Vector3(l_hip, 0.0, 0.0), blend)
	_pose_rot("LeftLowerLeg", Vector3(l_knee, 0.0, 0.0), blend)
	_pose_rot("LeftFoot", Vector3(-(l_hip + l_knee), 0.0, 0.0), blend)
	_pose_rot("RightUpperLeg", Vector3(r_hip, 0.0, 0.0), blend)
	_pose_rot("RightLowerLeg", Vector3(r_knee, 0.0, 0.0), blend)
	_pose_rot("RightFoot", Vector3(-(r_hip + r_knee), 0.0, 0.0), blend)

func _animate_quadruped(blend: float, move_amp: float, breath: float, is_stun: bool = false) -> void:
	var s := sin(_stride_phase)
	var c := cos(_stride_phase)
	var hit_recoil := 0.20 * _hit_blend
	_pose_pos("Pelvis", Vector3(0.0, absf(s) * 0.03 * move_amp + breath * 0.012, 0.0), blend)
	_pose_rot("Spine", Vector3(0.08 * _windup_blend + s * 0.06 * move_amp + hit_recoil * 0.5, c * 0.10 * move_amp, 0.0), blend)
	_pose_rot("Chest", Vector3(0.28 * _windup_blend + hit_recoil * 0.4, -c * 0.10 * move_amp + _smooth_look_yaw * 0.18, 0.0), blend)
	_pose_rot("Neck", Vector3(0.20 * _windup_blend + breath * 0.04 + _smooth_look_pitch * 0.40, _smooth_look_yaw * 0.35, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.10 * _windup_blend + (0.24 if is_stun else 0.0) + hit_recoil * 0.5 + _smooth_look_pitch * 0.60, -0.50, 0.50),
		clampf((sin(_anim_time * 3.0) * 0.16 if is_stun else 0.0) + _smooth_look_yaw * 0.45, -0.60, 0.60),
		0.0
	), blend)
	_pose_rot("Jaw", Vector3(-0.48 * _windup_blend - 0.12 * _hit_blend, 0.0, 0.0), blend)
	var tail_amp := 1.0 + move_amp * 0.45 + _windup_blend * 0.55
	_pose_rot("Tail1", Vector3(0.04 * breath, sin(_anim_time * 2.4) * 0.18 * tail_amp, 0.0), blend)
	_pose_rot("Tail2", Vector3(0.0, sin(_anim_time * 2.4 - 0.6) * 0.24 * tail_amp, 0.0), blend)

	# Alternating diagonal trot: FL & RR together, FR & RL together, with carpal/hock flexion & paw counter-rotation
	var fl_u := s * 0.50 * move_amp
	var fl_l := -maxf(0.0, c) * 0.60 * move_amp
	var fl_c := maxf(0.0, c) * 0.34 * move_amp
	_pose_rot("FL_Upper", Vector3(fl_u, 0.0, 0.0), blend)
	_pose_rot("FL_Lower", Vector3(fl_l, 0.0, 0.0), blend)
	_pose_rot("FL_Carpal", Vector3(fl_c, 0.0, 0.0), blend)
	_pose_rot("FL_Paw", Vector3(-(fl_u + fl_l + fl_c), 0.0, 0.0), blend)

	var rr_u := s * 0.50 * move_amp
	var rr_l := -maxf(0.0, c) * 0.60 * move_amp
	var rr_h := maxf(0.0, c) * 0.36 * move_amp
	_pose_rot("RR_Upper", Vector3(rr_u, 0.0, 0.0), blend)
	_pose_rot("RR_Lower", Vector3(rr_l, 0.0, 0.0), blend)
	_pose_rot("RR_Hock", Vector3(rr_h, 0.0, 0.0), blend)
	_pose_rot("RR_Paw", Vector3(-(rr_u + rr_l + rr_h), 0.0, 0.0), blend)

	var fr_u := -s * 0.50 * move_amp
	var fr_l := -maxf(0.0, -c) * 0.60 * move_amp
	var fr_c := maxf(0.0, -c) * 0.34 * move_amp
	_pose_rot("FR_Upper", Vector3(fr_u, 0.0, 0.0), blend)
	_pose_rot("FR_Lower", Vector3(fr_l, 0.0, 0.0), blend)
	_pose_rot("FR_Carpal", Vector3(fr_c, 0.0, 0.0), blend)
	_pose_rot("FR_Paw", Vector3(-(fr_u + fr_l + fr_c), 0.0, 0.0), blend)

	var rl_u := -s * 0.50 * move_amp
	var rl_l := -maxf(0.0, -c) * 0.60 * move_amp
	var rl_h := maxf(0.0, -c) * 0.36 * move_amp
	_pose_rot("RL_Upper", Vector3(rl_u, 0.0, 0.0), blend)
	_pose_rot("RL_Lower", Vector3(rl_l, 0.0, 0.0), blend)
	_pose_rot("RL_Hock", Vector3(rl_h, 0.0, 0.0), blend)
	_pose_rot("RL_Paw", Vector3(-(rl_u + rl_l + rl_h), 0.0, 0.0), blend)

func _animate_biped_heavy(blend: float, move_amp: float, breath: float, is_stun: bool) -> void:
	var s := sin(_stride_phase)
	var c := cos(_stride_phase)
	var hit_recoil := 0.24 * _hit_blend
	_pose_pos("Pelvis", Vector3(0.0, absf(s) * 0.06 * move_amp + breath * 0.015, 0.0), blend)
	_pose_rot("Spine", Vector3(-0.08 * move_amp + 0.18 * _windup_blend - (0.30 if is_stun else 0.0) + hit_recoil * 0.6, -c * 0.12 * move_amp + _smooth_look_yaw * 0.18, 0.0), blend)
	_pose_rot("Chest", Vector3(-0.06 * move_amp + 0.22 * _windup_blend + hit_recoil * 0.5, -c * 0.14 * move_amp + _smooth_look_yaw * 0.22, 0.0), blend)
	_pose_rot("Neck", Vector3(breath * 0.03 + _smooth_look_pitch * 0.38, _smooth_look_yaw * 0.28, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.10 * _windup_blend + (0.28 if is_stun else 0.0) + hit_recoil * 0.5 + _smooth_look_pitch * 0.55, -0.50, 0.50),
		clampf((sin(_anim_time * 3.0) * 0.18 if is_stun else 0.0) + _smooth_look_yaw * 0.42, -0.60, 0.60),
		0.0
	), blend)
	_pose_rot("Jaw", Vector3(-0.48 * _windup_blend - 0.14 * _hit_blend, 0.0, 0.0), blend)

	_pose_rot("LeftUpperLeg", Vector3(s * 0.55 * move_amp, 0.0, 0.0), blend)
	_pose_rot("LeftLowerLeg", Vector3(-maxf(0.0, c) * 0.78 * move_amp - 0.10, 0.0, 0.0), blend)
	_pose_rot("RightUpperLeg", Vector3(-s * 0.55 * move_amp, 0.0, 0.0), blend)
	_pose_rot("RightLowerLeg", Vector3(-maxf(0.0, -c) * 0.78 * move_amp - 0.10, 0.0, 0.0), blend)

	if _windup_blend > 0.1:
		_pose_rot("LeftUpperArm", Vector3(1.85 * _windup_blend, 0.0, -0.25), blend)
		_pose_rot("LeftLowerArm", Vector3(0.55 * _windup_blend, 0.0, 0.0), blend)
		_pose_rot("RightUpperArm", Vector3(1.85 * _windup_blend, 0.0, 0.25), blend)
		_pose_rot("RightLowerArm", Vector3(0.55 * _windup_blend, 0.0, 0.0), blend)
	else:
		_pose_rot("LeftUpperArm", Vector3(-s * 0.58 * move_amp + 0.12 + hit_recoil * 0.8, 0.0, -0.14), blend)
		_pose_rot("LeftLowerArm", Vector3(0.45 + maxf(0.0, -s) * 0.45 * move_amp, 0.0, 0.0), blend)
		_pose_rot("RightUpperArm", Vector3(s * 0.58 * move_amp + 0.12 + hit_recoil * 0.8, 0.0, 0.14), blend)
		_pose_rot("RightLowerArm", Vector3(0.45 + maxf(0.0, s) * 0.45 * move_amp, 0.0, 0.0), blend)

func _animate_arachnid(blend: float, move_amp: float, breath: float, is_stun: bool = false) -> void:
	_pose_pos("Pelvis", Vector3(0.0, breath * 0.02 + absf(sin(_stride_phase)) * 0.04 * move_amp, 0.0), blend)
	_pose_rot("Chest", Vector3(0.05 * _hit_blend, sin(_stride_phase * 0.5) * 0.05 * move_amp, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.08 * _windup_blend + (0.18 if is_stun else 0.0) + _smooth_look_pitch * 0.55, -0.42, 0.42),
		clampf((sin(_anim_time * 3.0) * 0.14 if is_stun else 0.0) + _smooth_look_yaw * 0.50, -0.55, 0.55),
		0.0
	), blend)
	_pose_rot("Tail1", Vector3(0.25 * _windup_blend + breath * 0.06, sin(_anim_time * 1.8) * 0.08, 0.0), blend)
	_pose_rot("Tail2", Vector3(0.42 * _windup_blend + breath * 0.08, sin(_anim_time * 1.8 - 0.5) * 0.12, 0.0), blend)
	_pose_rot("Jaw", Vector3(-0.40 * _windup_blend - 0.10 * _hit_blend, 0.0, 0.0), blend)

	# Alternating tripod gait: {L0, R1, L2} vs {R0, L1, R2}
	for r_i in range(3):
		for side: float in [-1.0, 1.0]:
			var tag := "L%d" % r_i if side < 0.0 else "R%d" % r_i
			var tripod_a: bool = (r_i % 2 == 0 and side < 0.0) or (r_i % 2 == 1 and side > 0.0)
			var ph := _stride_phase + (0.0 if tripod_a else PI)
			var swing := sin(ph) * 0.38 * move_amp
			var lift := maxf(0.0, cos(ph)) * 0.42 * move_amp
			_pose_rot(tag + "_Coxa", Vector3(0.0, swing, -side * lift * 0.5), blend)
			_pose_rot(tag + "_Femur", Vector3(0.0, 0.0, side * lift * 0.8), blend)
			_pose_rot(tag + "_Tibia", Vector3(0.0, 0.0, -side * lift * 0.35), blend)

func _animate_wyvern(blend: float, move_amp: float, breath: float, is_stun: bool = false) -> void:
	var flap_phase := _anim_time * (5.2 if move_amp > 0.1 else 2.8)
	var flap := sin(flap_phase) * (0.48 if move_amp > 0.1 else 0.24)
	var lag := sin(flap_phase - 0.65) * (0.42 if move_amp > 0.1 else 0.18)
	var hit_recoil := 0.20 * _hit_blend

	_pose_pos("Pelvis", Vector3(0.0, -flap * 0.12 + breath * 0.02, 0.0), blend)
	_pose_rot("Chest", Vector3(0.25 * _windup_blend + hit_recoil * 0.5, sin(_anim_time * 1.6) * 0.05 * move_amp, 0.0), blend)
	_pose_rot("Neck", Vector3(0.22 * _windup_blend + breath * 0.05 + _smooth_look_pitch * 0.40, _smooth_look_yaw * 0.35, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.14 * _windup_blend + (0.22 if is_stun else 0.0) + hit_recoil * 0.5 + _smooth_look_pitch * 0.55, -0.50, 0.50),
		clampf((sin(_anim_time * 3.0) * 0.14 if is_stun else 0.0) + _smooth_look_yaw * 0.45, -0.60, 0.60),
		0.0
	), blend)
	_pose_rot("Jaw", Vector3(-0.58 * _windup_blend - 0.14 * _hit_blend, 0.0, 0.0), blend)

	_pose_rot("LeftWingInner", Vector3(0.08 * _windup_blend, 0.0, -flap - 0.20), blend)
	_pose_rot("LeftWingOuter", Vector3(0.0, 0.0, -lag), blend)
	_pose_rot("RightWingInner", Vector3(0.08 * _windup_blend, 0.0, flap + 0.20), blend)
	_pose_rot("RightWingOuter", Vector3(0.0, 0.0, lag), blend)

	var tail_amp := 1.0 + _windup_blend * 0.50
	_pose_rot("Tail1", Vector3(0.04 * breath, sin(_anim_time * 2.0) * 0.18 * tail_amp, 0.0), blend)
	_pose_rot("Tail2", Vector3(0.0, sin(_anim_time * 2.0 - 0.7) * 0.24 * tail_amp, 0.0), blend)

	var s := sin(_stride_phase) * 0.45 * move_amp
	var c := cos(_stride_phase)
	_pose_rot("LeftUpperLeg", Vector3(s, 0.0, 0.0), blend)
	_pose_rot("LeftLowerLeg", Vector3(-maxf(0.0, c) * 0.45 * move_amp - 0.10, 0.0, 0.0), blend)
	_pose_rot("RightUpperLeg", Vector3(-s, 0.0, 0.0), blend)
	_pose_rot("RightLowerLeg", Vector3(-maxf(0.0, -c) * 0.45 * move_amp - 0.10, 0.0, 0.0), blend)

func _animate_serpent(blend: float, move_amp: float, breath: float) -> void:
	var speed_f := 4.8 if move_amp > 0.1 else 1.8
	var amp := 0.32 * maxf(0.22, move_amp)
	for i in range(5):
		var bname := "Seg%d" % i
		var yaw := sin(_anim_time * speed_f - float(i) * 0.85) * amp
		var pitch := (0.14 * _windup_blend if i >= 3 else 0.0) + breath * 0.02
		_pose_rot(bname, Vector3(pitch, yaw, 0.0), blend)
	_pose_rot("Head", Vector3(
		clampf(-0.18 * _windup_blend + 0.16 * _hit_blend + _smooth_look_pitch * 0.55, -0.50, 0.50),
		clampf(-sin(_anim_time * speed_f - 3.0) * amp * 0.5 + _smooth_look_yaw * 0.45, -0.60, 0.60),
		0.0
	), blend)
	_pose_rot("Jaw", Vector3(-0.56 * _windup_blend - 0.12 * _hit_blend, 0.0, 0.0), blend)
