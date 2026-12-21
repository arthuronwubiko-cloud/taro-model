class_name NodeUtils
extends RefCounted

## Shared scene-tree traversal and mesh collection utilities.
## Replaces duplicated recursive finders across entity rigs, animators, and AI.

static func find_skeleton_recursive(root: Node) -> Skeleton3D:
	if root == null:
		return null
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found: Skeleton3D = find_skeleton_recursive(child)
		if found != null:
			return found
	return null

static func find_anim_player_recursive(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found: AnimationPlayer = find_anim_player_recursive(child)
		if found != null:
			return found
	return null

static func find_node_by_name_recursive(root: Node, target_name: String) -> Node:
	if root == null:
		return null
	if String(root.name) == target_name:
		return root
	for child in root.get_children():
		var found: Node = find_node_by_name_recursive(child, target_name)
		if found != null:
			return found
	return null

static func find_node_by_name_any(root: Node, names: Array) -> Node:
	if root == null:
		return null
	for raw_name in names:
		var n: Node = find_node_by_name_recursive(root, String(raw_name))
		if n != null:
			return n
	return null

static func collect_meshes_recursive(root: Node, out: Array[MeshInstance3D]) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		out.append(root as MeshInstance3D)
	for child in root.get_children():
		collect_meshes_recursive(child, out)

## Detaches all mesh, skin, multimesh, and particle mesh RIDs in `root` before freeing
## so Godot 4.3's headless dummy renderer never calls mesh_get_surface_count on a dead RID.
static func clear_meshes_recursive(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		mi.skin = null
		mi.skeleton = NodePath()
		mi.mesh = null
	elif root is MultiMeshInstance3D:
		var mmi := root as MultiMeshInstance3D
		if mmi.multimesh != null:
			mmi.multimesh.instance_count = 0
			mmi.multimesh.mesh = null
		mmi.multimesh = null
	elif root is CPUParticles3D:
		var cp := root as CPUParticles3D
		cp.emitting = false
		cp.mesh = null
	elif root is GPUParticles3D:
		var gp := root as GPUParticles3D
		gp.emitting = false
		gp.draw_pass_1 = null
	for child in root.get_children():
		clear_meshes_recursive(child)

