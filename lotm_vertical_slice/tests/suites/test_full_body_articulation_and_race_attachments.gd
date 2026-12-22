extends TarosTestSuite

const HumanoidRigScript := preload("res://scripts/entities/humanoid_rig.gd")
const HumanoidAnimatorScript := preload("res://scripts/entities/humanoid_animator.gd")
const VRXRManagerScript := preload("res://scripts/systems/vr_xr_manager.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const GameCatalogScript := preload("res://scripts/data/game_catalog.gd")


func suite_name() -> String:
	return "full_body_articulation_and_race_attachments"


func _collect_named_nodes(root: Node, prefix: String, out: Array[Node]) -> void:
	for ch in root.get_children():
		if String(ch.name).begins_with(prefix):
			out.append(ch)
		_collect_named_nodes(ch, prefix, out)


func _count_mesh_instances_with_name(root: Node, exact_name: String) -> int:
	var count: int = 0
	for ch in root.get_children():
		if ch is MeshInstance3D and String(ch.name) == exact_name:
			count += 1
		count += _count_mesh_instances_with_name(ch, exact_name)
	return count


func _find_first_mesh_by_name(root: Node, exact_name: String) -> MeshInstance3D:
	for ch in root.get_children():
		if ch is MeshInstance3D and String(ch.name) == exact_name:
			return ch as MeshInstance3D
		var nested: MeshInstance3D = _find_first_mesh_by_name(ch, exact_name)
		if nested != null:
			return nested
	return null


func _snapshot_bone_poses(skel: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if skel == null:
		return out
	for i in range(skel.get_bone_count()):
		out.append(skel.get_bone_pose(i))
	return out


func _count_changed_bones(a: Array[Transform3D], b: Array[Transform3D], eps: float = 0.001) -> int:
	var n: int = mini(a.size(), b.size())
	var changed: int = 0
	for i in range(n):
		var origin_diff: float = a[i].origin.distance_to(b[i].origin)
		var q_diff: float = 1.0 - absf(a[i].basis.get_rotation_quaternion().dot(b[i].basis.get_rotation_quaternion()))
		if origin_diff > eps or q_diff > eps:
			changed += 1
	return changed


func test_all_ten_races_build_clean_attachments_without_duplicates() -> void:
	var rig: Node3D = track_child(HumanoidRigScript.new()) as Node3D
	var seen_races: int = 0
	for rw_var in GameCatalogScript.RACE_WEIGHTS:
		var rname: String = String((rw_var as Dictionary).get("name", "Human"))
		seen_races += 1
		rig.apply_appearance({"race": rname, "skin": Color(0.75, 0.58, 0.45)}, null, null, 0)

		var trait_nodes: Array[Node] = []
		_collect_named_nodes(rig, "RaceTrait_", trait_nodes)

		if rname == "Dragonborn":
			var wing_mi: MeshInstance3D = _find_first_mesh_by_name(rig, "RaceTrait_Wing")
			assert_true(wing_mi != null, "Dragonborn builds RaceTrait_Wing")
			if wing_mi != null:
				assert_eq(wing_mi.get_parent(), rig.attach_chest, "Dragonborn wing attaches under attach_chest")
				assert_true(wing_mi.mesh is ArrayMesh and wing_mi.mesh.get_surface_count() == 2, "Dragonborn wing uses 2-surface ArrayMesh")
				assert_eq(count_degenerate_tris(wing_mi.mesh), 0, "Dragonborn wing has zero degenerate tris")
			assert_eq(_count_mesh_instances_with_name(rig, "RaceTrait_Wing"), 1, "Dragonborn has exactly one RaceTrait_Wing (left)")
			assert_eq(_count_mesh_instances_with_name(rig, "RaceTrait_Wing_R"), 1, "Dragonborn has exactly one RaceTrait_Wing_R (right)")
			var limb_scales: int = _count_mesh_instances_with_name(rig, "RaceTrait_Scale")
			assert_gt(float(limb_scales), 0.0, "Dragonborn attaches forearm limb scale plates")
		elif rname == "Mermen":
			var dorsal_mi: MeshInstance3D = _find_first_mesh_by_name(rig, "RaceTrait_Dorsal")
			assert_true(dorsal_mi != null and dorsal_mi.get_parent() == rig.attach_chest, "Mermen dorsal fin attaches under attach_chest")
			var arm_fins: int = _count_mesh_instances_with_name(rig, "RaceTrait_ArmFin")
			assert_gt(float(arm_fins), 0.0, "Mermen attaches forearm fins")
		elif rname == "Human":
			assert_eq(trait_nodes.size(), 0, "Human has zero floating RaceTrait_ nodes")

		# Re-applying the same race must not leave duplicate trait nodes behind.
		var count_first: int = trait_nodes.size()
		rig.apply_appearance({"race": rname, "skin": Color(0.75, 0.58, 0.45)}, null, null, 0)
		var trait_nodes_second: Array[Node] = []
		_collect_named_nodes(rig, "RaceTrait_", trait_nodes_second)
		assert_eq(trait_nodes_second.size(), count_first, "re-applying race '%s' produces zero duplicate traits" % rname)

	assert_eq(seen_races, 10, "verified all 10 races in GameCatalog.RACE_WEIGHTS")


func test_animator_rebinds_on_skeleton_changed_and_articulates_all_locomotion_modes() -> void:
	var rig: Node3D = track_child(HumanoidRigScript.new()) as Node3D
	var anim: Node = track_child(HumanoidAnimatorScript.new())
	anim.bind(rig)

	var skel: Skeleton3D = rig.skeleton as Skeleton3D
	assert_not_null(skel, "procedural humanoid rig creates a Skeleton3D")
	var idle_pose: Array[Transform3D] = _snapshot_bone_poses(skel)

	var modes: Array[Dictionary] = [
		{"name": "idle", "state": {"horiz_speed": 0.0, "on_floor": true, "is_running": false}},
		{"name": "walk", "state": {"horiz_speed": 3.5, "on_floor": true, "is_running": false}},
		{"name": "run", "state": {"horiz_speed": 8.0, "on_floor": true, "is_running": true}},
		{"name": "fly", "state": {"horiz_speed": 9.0, "on_floor": false, "is_flying": true}},
		{"name": "swim", "state": {"horiz_speed": 4.0, "on_floor": false, "is_swimming": true}},
		{"name": "grapple", "state": {"horiz_speed": 10.0, "on_floor": false, "is_grappling": true, "grapple_point": Vector3(0.0, 6.0, -8.0)}},
	]
	for mode_cfg: Dictionary in modes:
		var mname: String = String(mode_cfg["name"])
		var st: Dictionary = mode_cfg["state"] as Dictionary
		for _step in range(8):
			anim.update(0.05, st)
		var cur_pose: Array[Transform3D] = _snapshot_bone_poses(skel)
		var moved: int = _count_changed_bones(idle_pose, cur_pose, 0.0005)
		assert_gt(float(moved), 0.0, "animator articulates bones during '%s' mode" % mname)

	# Verify skeleton_changed signal triggers automatic animator rebind without errors
	if rig.has_signal("skeleton_changed"):
		rig.emit_signal("skeleton_changed", skel)
		anim.update(0.05, {"horiz_speed": 4.0, "on_floor": true})
		assert_not_null(anim.skeleton, "animator remains bound after skeleton_changed signal")


func test_vr_full_body_ik_drives_pose_hides_head_and_restores_on_teardown() -> void:
	var player: Node3D = track_child(PlayerScript.new()) as Node3D
	var rig: Node3D = player.humanoid_rig as Node3D
	var anim: Node = player.humanoid_anim as Node
	if rig == null:
		rig = HumanoidRigScript.new() as Node3D
		player.avatar_root = rig
		player.humanoid_rig = rig
		player.add_child(rig)
	if anim == null:
		anim = track_child(HumanoidAnimatorScript.new())
		player.humanoid_anim = anim
		anim.bind(rig)
	var settings: Node = track_node(SettingsScript.new())
	var vr: Node = track_child(VRXRManagerScript.new())
	vr.setup(player, settings, null, null, null, null)

	var base_pose: Array[Transform3D] = _snapshot_bone_poses(rig.skeleton as Skeleton3D)
	var origin: XROrigin3D = vr.simulate_vr_rig_build_for_test(player)
	assert_not_null(origin, "simulated VR rig builds cleanly")
	assert_true(rig.visible, "full-body avatar stays visible in VR")
	assert_true(bool(rig.get("_vr_head_hidden")), "head is hidden in VR first-person view")

	var head_xf := Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 1.38, -0.05))
	var left_hand_xf := Transform3D(Basis.IDENTITY, Vector3(-0.34, 1.18, -0.45))
	var right_hand_xf := Transform3D(Basis.IDENTITY, Vector3(0.38, 1.32, -0.48))
	vr.set_simulated_vr_targets(head_xf, left_hand_xf, right_hand_xf, 0.8, 1.0)

	var vr_pose: Dictionary = vr.get_vr_body_pose_targets()
	assert_true(bool(vr_pose.get("active", false)), "VR body pose targets activate with simulated tracking")
	for _i in range(6):
		anim.update(0.03, {"horiz_speed": 1.2, "on_floor": true, "vr_pose": vr_pose})

	var ik_pose: Array[Transform3D] = _snapshot_bone_poses(rig.skeleton as Skeleton3D)
	assert_gt(float(_count_changed_bones(base_pose, ik_pose, 0.001)), 0.0, "VR full-body IK articulates skeleton bones")

	vr.teardown_vr_rig()
	assert_false(bool(rig.get("_vr_head_hidden")), "teardown_vr_rig restores head visibility")


func _max_bone_angle_from_rest(skel: Skeleton3D, rest_map: Dictionary) -> float:
	var worst: float = 0.0
	for bname_v in rest_map.keys():
		var bi: int = skel.find_bone(String(bname_v))
		if bi < 0:
			continue
		var diff: float = skel.get_bone_pose_rotation(bi).angle_to(rest_map[bname_v] as Quaternion)
		if diff > worst:
			worst = diff
	return worst


func _assert_no_limbo_for_rig(label: String, use_external_key: String) -> void:
	var rig: Node3D = track_child(HumanoidRigScript.new()) as Node3D
	if not use_external_key.is_empty():
		var adopted: bool = rig.adopt_character_key(use_external_key)
		if not adopted:
			return
	var anim: Node = track_child(HumanoidAnimatorScript.new())
	anim.bind(rig)
	var skel: Skeleton3D = rig.skeleton as Skeleton3D
	assert_not_null(skel, label + " exposes a Skeleton3D")
	if skel == null:
		return

	var tracked_bones: Array[String] = []
	var rest_map: Dictionary = {}
	for canon in ["Spine", "Chest", "Head"]:
		var bi: int = anim._find_bone(canon)
		if bi >= 0:
			var bname: String = skel.get_bone_name(bi)
			tracked_bones.append(bname)
			rest_map[bname] = skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
	assert_gt(float(tracked_bones.size()), 0.0, label + " exposes Spine/Chest/Head bones")

	# 300 frames idle (5 seconds at 60 fps) — must NEVER compound into limbo
	for _i in range(300):
		anim.update(1.0 / 60.0, {"vel_local": Vector3.ZERO, "on_floor": true})
	var worst_idle: float = _max_bone_angle_from_rest(skel, rest_map)
	assert_true(worst_idle < 0.55, "%s idle Spine/Chest/Head stay bounded after 300 frames (got %.3f rad)" % [label, worst_idle])

	# 300 frames holding W (forward run, 5 seconds at 60 fps) — articulates cleanly without compounding
	for _i in range(300):
		anim.update(1.0 / 60.0, {"vel_local": Vector3(0.0, 0.0, -8.0), "max_speed": 10.0, "on_floor": true})
	var worst_run: float = _max_bone_angle_from_rest(skel, rest_map)
	assert_true(worst_run < 0.75, "%s run Spine/Chest/Head stay bounded after 300 frames (got %.3f rad)" % [label, worst_run])
	assert_gt(worst_run, 0.001, "%s still articulates procedurally during run" % label)


func test_no_frame_accumulation_limbo_over_600_frames_idle_and_wasd() -> void:
	_assert_no_limbo_for_rig("procedural_rig", "")
	_assert_no_limbo_for_rig("external_vm_blacksmith", "char_vm_blacksmith")

