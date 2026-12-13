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
	"LeftShoulder": ["mixamorig:LeftShoulder", "mixamorig_LeftShoulder", "clavicle_l", "DEF-shoulder.L"],
	"LeftUpperArm": ["mixamorig:LeftArm", "mixamorig_LeftArm", "upperarm_l", "DEF-upper_arm.L", "upper_arm.L"],
	"LeftLowerArm": ["mixamorig:LeftForeArm", "mixamorig_LeftForeArm", "lowerarm_l", "DEF-forearm.L", "forearm.L"],
	"LeftHand": ["mixamorig:LeftHand", "mixamorig_LeftHand", "hand_l", "DEF-hand.L", "hand.L"],
	"RightShoulder": ["mixamorig:RightShoulder", "mixamorig_RightShoulder", "clavicle_r", "DEF-shoulder.R"],
	"RightUpperArm": ["mixamorig:RightArm", "mixamorig_RightArm", "upperarm_r", "DEF-upper_arm.R", "upper_arm.R"],
	"RightLowerArm": ["mixamorig:RightForeArm", "mixamorig_RightForeArm", "lowerarm_r", "DEF-forearm.R", "forearm.R"],
	"RightHand": ["mixamorig:RightHand", "mixamorig_RightHand", "hand_r", "DEF-hand.R", "hand.R"],
	"LeftUpperLeg": ["mixamorig:LeftUpLeg", "mixamorig_LeftUpLeg", "thigh_l", "DEF-thigh.L", "thigh.L"],
	"LeftLowerLeg": ["mixamorig:LeftLeg", "mixamorig_LeftLeg", "calf_l", "DEF-shin.L", "shin.L"],
	"LeftFoot": ["mixamorig:LeftFoot", "mixamorig_LeftFoot", "foot_l", "DEF-foot.L", "foot.L"],
	"LeftToes": ["mixamorig:LeftToeBase", "mixamorig_LeftToeBase", "ball_l", "DEF-toe.L", "toe.L"],
	"RightUpperLeg": ["mixamorig:RightUpLeg", "mixamorig_RightUpLeg", "thigh_r", "DEF-thigh.R", "thigh.R"],
	"RightLowerLeg": ["mixamorig:RightLeg", "mixamorig_RightLeg", "calf_r", "DEF-shin.R", "shin.R"],
	"RightFoot": ["mixamorig:RightFoot", "mixamorig_RightFoot", "foot_r", "DEF-foot.R", "foot.R"],
	"RightToes": ["mixamorig:RightToeBase", "mixamorig_RightToeBase", "ball_r", "DEF-toe.R", "toe.R"]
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

var skeleton: Skeleton3D
var skin: Skin
var body_mesh_instance: MeshInstance3D

# BoneAttachment3D sockets for equipment, hair, headgear, facial features & race traits
var attach_head: BoneAttachment3D
var attach_chest: BoneAttachment3D
var attach_hips: BoneAttachment3D
var attach_left_hand: BoneAttachment3D
var attach_right_hand: BoneAttachment3D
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
var _pre_haki_mats: Dictionary = {} # surface_idx -> Material
var _external_model_loaded: bool = false
var _external_root: Node3D = null
var _external_meshes: Array[MeshInstance3D] = []
var _external_anim_player: AnimationPlayer = null
var _att_canonical_bones: Dictionary = {} # BoneAttachment3D -> canonical bone name

func _init() -> void:
	_build_skeleton_and_skin()
	_build_bone_attachments()
	_build_skinned_body_mesh()
	_apply_default_materials()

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

## Optional drop-in hook: if res://assets/models/player.glb exists with a Skeleton3D, adopt it.
func try_adopt_external_glb(res_path: String = "res://assets/models/player.glb") -> bool:
	if not ResourceLoader.exists(res_path):
		return false
	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	return adopt_external_node(inst)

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
	if skeleton and is_instance_valid(skeleton):
		skeleton.visible = false
	if inst.get_parent() != null:
		inst.get_parent().remove_child(inst)
	add_child(inst)
	skeleton = ext_skel
	_external_model_loaded = true
	_external_root = inst as Node3D
	_external_meshes.clear()
	_collect_meshes_recursive(inst, _external_meshes)
	_external_anim_player = _find_anim_player_recursive(inst)
	_rebind_attachments_to_skeleton(ext_skel)
	if hair_root:
		hair_root.visible = false
	if facial_feature_root:
		facial_feature_root.visible = false
	return true

func _find_skeleton_recursive(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton_recursive(c)
		if found != null:
			return found
	return null

func _find_anim_player_recursive(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found := _find_anim_player_recursive(c)
		if found != null:
			return found
	return null

func _collect_meshes_recursive(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes_recursive(c, out)

func _rebind_attachments_to_skeleton(target_skel: Skeleton3D) -> void:
	for att in [attach_head, attach_chest, attach_hips, attach_left_hand, attach_right_hand, attach_left_arm, attach_right_arm]:
		if att and is_instance_valid(att):
			var canonical: String = String(_att_canonical_bones.get(att, att.bone_name))
			var resolved_idx := resolve_bone_index(canonical)
			var resolved_name := resolve_bone_name(canonical)
			if att.get_parent():
				att.get_parent().remove_child(att)
			target_skel.add_child(att)
			att.use_external_skeleton = false
			if resolved_idx >= 0:
				att.bone_name = resolved_name
				att.bone_idx = resolved_idx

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
	att.bone_name = bone_name
	att.bone_idx = skeleton.find_bone(bone_name)
	_att_canonical_bones[att] = bone_name
	skeleton.add_child(att)
	return att

func _build_bone_attachments() -> void:
	attach_head = _make_attachment("AttachHead", "Head")
	attach_chest = _make_attachment("AttachChest", "Chest")
	attach_hips = _make_attachment("AttachHips", "Hips")
	attach_left_hand = _make_attachment("AttachLeftHand", "LeftHand")
	attach_right_hand = _make_attachment("AttachRightHand", "RightHand")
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

func _build_surf_skin(mesh: ArrayMesh) -> void:
	var b_chest := _b_idx("Chest")
	var b_neck := _b_idx("Neck")
	var b_head := _b_idx("Head")

	# Neck -> Chin/Jaw -> Cheekbones/Nose -> Brow/Cranium -> Crown
	var head_sculpt := func(pos: Vector3, ang: float, r_idx: int) -> Vector3:
		var sa := sin(ang)
		var ca := cos(ang)
		# Front face is sa < 0 (-Z)
		if r_idx == 2 or r_idx == 3:
			# Taper chin cleanly & pull back of neck/jaw slightly forward
			if sa < -0.65:
				pos.z -= 0.018 * (-sa - 0.65) / 0.35
		if r_idx == 4:
			# Cheekbones & subtle nose ridge
			if sa < -0.82 and absf(ca) < 0.25:
				pos.z -= 0.026 * (1.0 - absf(ca) / 0.25)
			elif sa < -0.35 and absf(ca) > 0.35 and absf(ca) < 0.72:
				pos.z -= 0.010
		if r_idx == 5:
			# Eye socket recess + nose bridge + brow ridge
			if sa < -0.85 and absf(ca) < 0.18:
				pos.z -= 0.020 * (1.0 - absf(ca) / 0.18)
			elif sa < -0.65 and absf(ca) >= 0.22 and absf(ca) <= 0.56:
				pos.z += 0.014 # subtle orbital socket indentation
		if r_idx == 6:
			# Brow ridge
			if sa < -0.5:
				pos.z -= 0.012
		return pos

	var head_rings: Array = [
		_ring(Vector3(0.0, 1.46, 0.01), 0.078, 0.072, 0.078, [[b_chest, 0.55], [b_neck, 0.45]]),
		_ring(Vector3(0.0, 1.52, 0.01), 0.068, 0.065, 0.070, [[b_neck, 0.85], [b_chest, 0.15]]),
		_ring(Vector3(0.0, 1.57, 0.00), 0.072, 0.095, 0.072, [[b_head, 0.55], [b_neck, 0.45]], head_sculpt),
		_ring(Vector3(0.0, 1.61, -0.005), 0.088, 0.115, 0.090, [[b_head, 0.90], [b_neck, 0.10]], head_sculpt),
		_ring(Vector3(0.0, 1.66, 0.00), 0.104, 0.122, 0.108, [[b_head, 1.0]], head_sculpt),
		_ring(Vector3(0.0, 1.71, 0.005), 0.106, 0.120, 0.114, [[b_head, 1.0]], head_sculpt),
		_ring(Vector3(0.0, 1.76, 0.005), 0.102, 0.114, 0.114, [[b_head, 1.0]], head_sculpt),
		_ring(Vector3(0.0, 1.81, 0.008), 0.082, 0.092, 0.096, [[b_head, 1.0]]),
		_ring(Vector3(0.0, 1.845, 0.010), 0.042, 0.048, 0.052, [[b_head, 1.0]])
	]
	var data := _add_loft_surface(mesh, head_rings, 20, "Y", false, true)

	# Ears sculpted to Head
	for side in [-1.0, 1.0]:
		var ear_rings := [
			_ring(Vector3(side * 0.102, 1.66, 0.012), 0.014, 0.022, 0.024, [[b_head, 1.0]]),
			_ring(Vector3(side * 0.118, 1.685, 0.016), 0.012, 0.020, 0.024, [[b_head, 1.0]]),
			_ring(Vector3(side * 0.115, 1.718, 0.018), 0.008, 0.014, 0.018, [[b_head, 1.0]])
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
	var sclera_centers: Array[Vector3] = [Vector3(-0.046, 1.71, -0.104), Vector3(0.046, 1.71, -0.104)]
	var sclera_radii: Array[float] = [0.020, 0.020]
	_commit_surface(mesh, _build_sphere_surface(sclera_centers, sclera_radii, b_head))

	var iris_centers: Array[Vector3] = [Vector3(-0.046, 1.71, -0.114), Vector3(0.046, 1.71, -0.114)]
	var iris_radii: Array[float] = [0.013, 0.013]
	_commit_surface(mesh, _build_sphere_surface(iris_centers, iris_radii, b_head))

func _apply_default_materials() -> void:
	set_surface_materials(_skin_color, _coat_color, _accent_color, _eye_color, false)

func set_surface_materials(skin_col: Color, coat_col: Color, accent_col: Color, eye_col: Color, armored: bool) -> void:
	if body_mesh_instance == null or body_mesh_instance.mesh == null:
		return
	var skin_mat := make_pbr_mat(skin_col, 0.62, 0.25)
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
		var overlay: StandardMaterial3D = null
		if active:
			overlay = StandardMaterial3D.new()
			overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			overlay.albedo_color = Color(0.06, 0.05, 0.12, clampf(0.36 + float(stage) * 0.08, 0.36, 0.78))
			overlay.metallic = 0.88
			overlay.roughness = 0.20
			overlay.emission_enabled = true
			overlay.emission = Color(0.42, 0.14, 0.68) if stage < 5 else Color(0.95, 0.72, 0.22)
			overlay.emission_energy_multiplier = 0.6 + float(stage) * 0.22
		for m in _external_meshes:
			if m and is_instance_valid(m):
				m.material_overlay = overlay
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
	_skin_color = Color(cfg.get("skin", Color(0.42, 0.27, 0.18)))
	_hair_color = Color(cfg.get("hair_color", Color(0.08, 0.08, 0.10)))
	_eye_color = Color(cfg.get("eye_color", Color(0.95, 0.78, 0.28)))
	var hair_style: String = String(cfg.get("hair_style", "Victorian Swept"))
	var build_scale: Vector3 = cfg.get("build", Vector3.ONE)
	var face: Dictionary = cfg.get("face", GameCatalog.HOGWARTS_FACE_PRESETS["Face 01 · Noble Balanced"])
	var palette: Dictionary = cfg.get("palette", GameCatalog.OUTFIT_PALETTES["Midnight Victorian"])
	var headgear: String = String(cfg.get("headgear", "None"))
	var facial_feature: String = String(cfg.get("facial_feature", "None"))
	var race_name: String = String(cfg.get("race", "Human"))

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

	# Apply face preset head-bone proportion scaling cleanly via skeleton pose scale
	if skeleton:
		var head_idx := resolve_bone_index("Head")
		if head_idx >= 0:
			var hs: Vector3 = face.get("head_scale", Vector3.ONE)
			skeleton.set_bone_pose_scale(head_idx, Vector3(clampf(hs.x, 0.88, 1.14), clampf(hs.y, 0.90, 1.12), clampf(hs.z, 0.90, 1.10)))

	var armored := combat != null and not combat.equipped_armor.is_empty()
	_coat_color = Color(combat.equipped_armor.get("color", palette.get("coat", Color(0.16, 0.19, 0.24)))) if armored else Color(palette.get("coat", Color(0.16, 0.19, 0.24)))
	_accent_color = Color(palette.get("accent", Color(0.72, 0.58, 0.26)))
	set_surface_materials(_skin_color, _coat_color, _accent_color, _eye_color, armored)

	var hair_mat := make_pbr_mat(_hair_color, 0.45, 0.55)
	var coat_mat := make_pbr_mat(_coat_color, 0.55 if armored else 0.66, 0.38, 0.28 if armored else 0.05)
	var accent_mat := make_pbr_mat(_accent_color, 0.36, 0.50, 0.45)

	if not _external_model_loaded:
		_rebuild_hair(hair_style, hair_mat)
		_rebuild_facial_feature(facial_feature, accent_mat, _eye_color)
	_rebuild_headgear(headgear, coat_mat, accent_mat)
	_rebuild_race_traits(race_name, _skin_color, accent_mat, hair_mat)
	if aura_haki and aura_haki.armament_active:
		apply_armament_stage(true, aura_haki.armament_stage)

func refresh_armor_tint(combat: CombatAndCraftingSystem, aura_haki: AuraHakiSystem = null) -> void:
	if combat == null:
		return
	var armored := not combat.equipped_armor.is_empty()
	var coat_col := Color(combat.equipped_armor.get("color", _coat_color)) if armored else _coat_color
	set_surface_materials(_skin_color, coat_col, _accent_color, _eye_color, armored)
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

func refresh_weapon_visual(combat: CombatAndCraftingSystem) -> void:
	if weapon_root == null or combat == null:
		return
	for c in weapon_root.get_children():
		c.queue_free()

	if combat.active_slot == 2 and combat.has_any_weapon():
		var w := combat.get_equipped_weapon()
		var w_name := String(w.get("name", ""))
		var w_key := _sanitize_asset_key(String(w.get("id", w_name)))
		var w_paths: Array[String] = ["res://assets/models/weapons/%s.glb" % w_key]
		var reg_id: String = Asset3DSpecRegistry.find_asset_id_by_source_name(w_name)
		if not reg_id.is_empty():
			var reg_glb := String(Asset3DSpecRegistry.get_asset(reg_id).get("glb_path", ""))
			if not reg_glb.is_empty():
				w_paths.append(reg_glb)
		w_paths.append("res://assets/models/weapons/sword.glb")
		if _try_spawn_external_weapon(w_paths):
			return
		var profile := String(w.get("profile", "FORGED_STEEL_BLADE"))
		var blade_mat := GameCatalog.build_pbr_material(profile, combat.get_equipped_weapon_rarity())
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

func _rebuild_hair(hair_style: String, hair_mat: Material) -> void:
	if hair_root == null:
		return
	for c in hair_root.get_children():
		c.queue_free()

	# Base hair cap hugging cranium
	var cap := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.114
	cs.height = 0.21
	cap.mesh = cs
	cap.position = Vector3(0.0, 0.135, 0.015)
	cap.scale = Vector3(1.02, 0.96, 1.10)
	cap.material_override = hair_mat
	hair_root.add_child(cap)

	match hair_style:
		"Spiky Anime", "Messy Shonen":
			for i in range(6):
				var spike := MeshInstance3D.new()
				var sp := CylinderMesh.new()
				sp.top_radius = 0.005
				sp.bottom_radius = 0.036
				sp.height = 0.14
				spike.mesh = sp
				var ang := deg_to_rad(-65.0 + float(i) * 26.0)
				spike.position = Vector3(sin(ang) * 0.08, 0.23, 0.02 + cos(ang) * 0.03)
				spike.rotation_degrees = Vector3(18.0 + float(i % 2) * 14.0, 0.0, -sin(ang) * 32.0)
				spike.material_override = hair_mat
				hair_root.add_child(spike)
		"Braided Crown", "Samurai Topknot":
			var knot := MeshInstance3D.new()
			var kc := CylinderMesh.new()
			kc.top_radius = 0.035
			kc.bottom_radius = 0.048
			kc.height = 0.11
			knot.mesh = kc
			knot.position = Vector3(0.0, 0.25, 0.03)
			knot.rotation_degrees.x = 22.0
			knot.material_override = hair_mat
			hair_root.add_child(knot)
		"Long Mystic", "Twin Anime Tails":
			var sides := [-0.09, 0.09] if hair_style == "Twin Anime Tails" else [0.0]
			for tx in sides:
				var tail := MeshInstance3D.new()
				var tc := CapsuleMesh.new()
				tc.radius = 0.042 if hair_style == "Twin Anime Tails" else 0.085
				tc.height = 0.34
				tail.mesh = tc
				tail.position = Vector3(tx, -0.02, 0.11)
				tail.rotation_degrees.x = 12.0
				tail.material_override = hair_mat
				hair_root.add_child(tail)
		"Locs / Dreadlocks":
			for i in range(5):
				var loc := MeshInstance3D.new()
				var lc := CapsuleMesh.new()
				lc.radius = 0.024
				lc.height = 0.26
				loc.mesh = lc
				loc.position = Vector3(-0.08 + float(i) * 0.04, 0.02, 0.095)
				loc.rotation_degrees.x = 10.0
				loc.material_override = hair_mat
				hair_root.add_child(loc)
		"Afro Halo":
			var halo := MeshInstance3D.new()
			var hs := SphereMesh.new()
			hs.radius = 0.165
			hs.height = 0.31
			halo.mesh = hs
			halo.position = Vector3(0.0, 0.16, 0.02)
			halo.material_override = hair_mat
			hair_root.add_child(halo)
		"High Taper Fade":
			cap.scale = Vector3(0.95, 1.05, 0.98)
			cap.position = Vector3(0.0, 0.165, 0.008)
		_:
			cap.scale = Vector3(1.04, 0.94, 1.12)

func _rebuild_facial_feature(feat: String, metal_mat: Material, glow_col: Color) -> void:
	if facial_feature_root == null:
		return
	for c in facial_feature_root.get_children():
		c.queue_free()
	var gold_mat := make_pbr_mat(Color(0.95, 0.78, 0.25), 0.22, 0.5, 0.9)
	var scar_mat := make_pbr_mat(Color(0.55, 0.16, 0.18), 0.65, 0.2)
	var rune_mat := make_pbr_mat(glow_col, 0.3, 0.2, 0.0, 1.6)

	match feat:
		"Crystal Monocle":
			var rim := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.024
			m.outer_radius = 0.032
			rim.mesh = m
			rim.position = Vector3(0.046, 0.11, -0.126)
			rim.rotation_degrees.x = 90.0
			rim.material_override = gold_mat
			facial_feature_root.add_child(rim)
		"Gold Nose Ring":
			var ring := MeshInstance3D.new()
			var m := TorusMesh.new()
			m.inner_radius = 0.009
			m.outer_radius = 0.014
			ring.mesh = m
			ring.position = Vector3(0.0, 0.055, -0.132)
			ring.rotation_degrees.x = 90.0
			ring.material_override = gold_mat
			facial_feature_root.add_child(ring)
		"Twin Brow Piercings":
			for bx in [-0.068, -0.052, 0.052, 0.068]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.008
				s.height = 0.016
				stud.mesh = s
				stud.position = Vector3(bx, 0.145, -0.118)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Lip & Chin Studs":
			for ly in [0.018, -0.005]:
				var stud := MeshInstance3D.new()
				var s := SphereMesh.new()
				s.radius = 0.009
				s.height = 0.018
				stud.mesh = s
				stud.position = Vector3(0.0, ly, -0.116)
				stud.material_override = gold_mat
				facial_feature_root.add_child(stud)
		"Anime Cheek Cross-Scar", "Forehead Mystic Scar":
			var bar := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.052, 0.010, 0.012)
			bar.mesh = b
			bar.position = Vector3(-0.055, 0.075, -0.118) if feat.contains("Cheek") else Vector3(0.0, 0.165, -0.115)
			bar.rotation_degrees.z = 32.0
			bar.material_override = scar_mat
			facial_feature_root.add_child(bar)
		"Royal Tribal Paint Marks", "Glowing Rune Cheek Sigil":
			for cx in [-0.068, 0.068]:
				var mark := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.036, 0.012, 0.012)
				mark.mesh = b
				mark.position = Vector3(cx, 0.072, -0.114)
				mark.material_override = rune_mat if feat.contains("Rune") else metal_mat
				facial_feature_root.add_child(mark)
		"Under-Eye Shadow Liner":
			for ex in [-0.046, 0.046]:
				var liner := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.040, 0.009, 0.012)
				liner.mesh = b
				liner.position = Vector3(ex, 0.088, -0.118)
				liner.material_override = make_pbr_mat(Color(0.06, 0.06, 0.08), 0.8, 0.1)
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
			bm.top_radius = 0.24 if gear_name.contains("Tricorne") else 0.20
			bm.bottom_radius = bm.top_radius
			bm.height = 0.024
			brim.mesh = bm
			brim.position.y = 0.21
			brim.material_override = coat_mat
			headgear_root.add_child(brim)
			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.13
			cm.bottom_radius = 0.12
			cm.height = 0.14 if gear_name.contains("Tricorne") else 0.22
			crown.mesh = cm
			crown.position.y = 0.29
			crown.material_override = coat_mat
			headgear_root.add_child(crown)
		"Tribal Fila / Cap":
			var cap := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.125
			cm.bottom_radius = 0.135
			cm.height = 0.12
			cap.mesh = cm
			cap.position.y = 0.23
			cap.rotation_degrees.z = -10.0
			cap.material_override = accent_mat
			headgear_root.add_child(cap)
		"Brass Steam Goggles":
			for gx in [-0.048, 0.048]:
				var lens := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = 0.032
				lm.bottom_radius = 0.032
				lm.height = 0.030
				lens.mesh = lm
				lens.position = Vector3(gx, 0.17, -0.118)
				lens.rotation_degrees.x = 90.0
				lens.material_override = accent_mat
				headgear_root.add_child(lens)
		"Mystic Cowl":
			var cowl := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.155
			hm.height = 0.30
			cowl.mesh = hm
			cowl.position = Vector3(0.0, 0.14, 0.025)
			cowl.material_override = coat_mat
			headgear_root.add_child(cowl)
		"Silver Circlet":
			var circ := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.115
			tm.outer_radius = 0.132
			circ.mesh = tm
			circ.position.y = 0.175
			circ.material_override = accent_mat
			headgear_root.add_child(circ)
		"Hunter Mask":
			var mask := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(0.155, 0.085, 0.085)
			mask.mesh = mb
			mask.position = Vector3(0.0, 0.03, -0.105)
			mask.material_override = coat_mat
			headgear_root.add_child(mask)

func _add_pointed_ears(mat: Material, ear_len: float = 0.12) -> void:
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.006
		cone.bottom_radius = 0.028
		cone.height = ear_len
		ear.mesh = cone
		ear.position = Vector3(side * 0.14, 0.10, 0.01)
		ear.rotation_degrees = Vector3(0.0, side * 15.0, -side * 72.0)
		ear.material_override = mat
		race_traits_root.add_child(ear)

func _rebuild_race_traits(race_name: String, skin_col: Color, accent_mat: Material, hair_mat: Material) -> void:
	for root_n in [race_traits_root, attach_chest, attach_left_arm, attach_right_arm]:
		if root_n == null:
			continue
		for c in root_n.get_children():
			if root_n == race_traits_root or c.name.begins_with("RaceTrait_"):
				c.queue_free()

	var skin_mat := make_pbr_mat(skin_col, 0.58, 0.35)
	match race_name:
		"Dragonborn":
			var v: Dictionary = GameCatalog.DRAGONBORN_SUBTLE_VARIANTS[_dragonborn_variant % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()]
			var scale_col: Color = skin_col.lerp(v["scale_tint"], 0.45)
			var scale_mat := make_pbr_mat(scale_col, 0.38, 0.55, 0.35)
			var horn_mat := make_pbr_mat(Color(0.22, 0.18, 0.16), 0.42, 0.45, 0.25)
			var wing_mat := make_pbr_mat(scale_col.darkened(0.22), 0.48, 0.5, 0.15)
			var mark_mat := make_pbr_mat(Color(0.92, 0.74, 0.26), 0.3, 0.6, 0.4)

			_add_pointed_ears(skin_mat, 0.14)
			for side in [-1.0, 1.0]:
				for row in [0, 1]:
					var mark := MeshInstance3D.new()
					var mb := BoxMesh.new()
					mb.size = Vector3(0.036, 0.009, 0.010)
					mark.mesh = mb
					mark.position = Vector3(side * 0.068, 0.075 - float(row) * 0.022, -0.118)
					mark.rotation_degrees.z = side * 14.0
					mark.material_override = mark_mat
					race_traits_root.add_child(mark)

				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.008
				hc.bottom_radius = 0.028
				hc.height = float(v["horn_len"])
				horn.mesh = hc
				horn.position = Vector3(side * 0.075, 0.24, -0.01)
				horn.rotation_degrees = Vector3(-28.0, 0.0, -side * float(v["horn_tilt"]))
				horn.material_override = horn_mat
				race_traits_root.add_child(horn)

				# Ornamental folded wings parented to Chest bone!
				var w_span := float(v["wing_span"])
				var wing := MeshInstance3D.new()
				wing.name = "RaceTrait_Wing"
				var wb := BoxMesh.new()
				wb.size = Vector3(w_span, 0.64, 0.04)
				wing.mesh = wb
				wing.position = Vector3(side * (0.20 + w_span * 0.34), 0.04, 0.18)
				wing.rotation_degrees = Vector3(12.0, -side * 28.0, side * 18.0)
				wing.material_override = wing_mat
				attach_chest.add_child(wing)

				var att_arm := attach_left_arm if side < 0.0 else attach_right_arm
				if att_arm:
					var scale_pad := MeshInstance3D.new()
					scale_pad.name = "RaceTrait_Scale"
					var sb := BoxMesh.new()
					sb.size = Vector3(0.032, 0.18, 0.08)
					scale_pad.mesh = sb
					scale_pad.position = Vector3(side * 0.055, -0.06, 0.0)
					scale_pad.material_override = scale_mat
					att_arm.add_child(scale_pad)
		"Ironforge Dwarf":
			var beard := MeshInstance3D.new()
			var bb := CapsuleMesh.new()
			bb.radius = 0.078
			bb.height = 0.20
			beard.mesh = bb
			beard.position = Vector3(0.0, -0.05, -0.075)
			beard.material_override = hair_mat
			race_traits_root.add_child(beard)
		"Elf-Descendant", "Sanguine":
			_add_pointed_ears(skin_mat, 0.14)
		"Mermen":
			var fin_mat := make_pbr_mat(Color(0.18, 0.78, 0.76), 0.30, 0.55, 0.40)
			_add_pointed_ears(fin_mat, 0.16)
			var dorsal := MeshInstance3D.new()
			dorsal.name = "RaceTrait_Dorsal"
			var db := BoxMesh.new()
			db.size = Vector3(0.04, 0.44, 0.22)
			dorsal.mesh = db
			dorsal.position = Vector3(0.0, 0.02, 0.16)
			dorsal.material_override = fin_mat
			attach_chest.add_child(dorsal)
			for att_arm in [attach_left_arm, attach_right_arm]:
				var side_sign := -1.0 if att_arm == attach_left_arm else 1.0
				var arm_fin := MeshInstance3D.new()
				arm_fin.name = "RaceTrait_ArmFin"
				var af := BoxMesh.new()
				af.size = Vector3(0.03, 0.22, 0.13)
				arm_fin.mesh = af
				arm_fin.position = Vector3(side_sign * 0.06, -0.10, 0.03)
				arm_fin.material_override = fin_mat
				att_arm.add_child(arm_fin)
		"Abyss-Blood":
			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.007
				hc.bottom_radius = 0.024
				hc.height = 0.15
				horn.mesh = hc
				horn.position = Vector3(side * 0.068, 0.22, -0.03)
				horn.rotation_degrees = Vector3(-18.0, 0.0, -side * 14.0)
				horn.material_override = accent_mat
				race_traits_root.add_child(horn)
