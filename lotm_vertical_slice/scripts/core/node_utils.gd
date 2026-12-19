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
