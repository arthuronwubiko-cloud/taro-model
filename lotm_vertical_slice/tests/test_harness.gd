class_name TarosTestSuite
extends RefCounted

## Base class for modular, isolated Taros tests under res://tests/suites/test_*.gd.
## Each test_* method runs on a fresh instance with before_each()/after_each()
## lifecycle hooks and automatic node / temp-file cleanup.

var tree: SceneTree = null
var root: Window = null
var current_test_name: String = ""

var _assertions_passed: int = 0
var _assertions_failed: int = 0
var _failure_messages: Array[String] = []
var _tracked_nodes: Array[Node] = []
var _tracked_user_paths: Array[String] = []


func suite_name() -> String:
	return ""


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func _record(cond: bool, msg: String) -> bool:
	if cond:
		_assertions_passed += 1
	else:
		_assertions_failed += 1
		_failure_messages.append(msg)
	return cond


func check(cond: bool, msg: String = "assertion failed") -> bool:
	return _record(cond, msg)


func assert_true(cond: bool, msg: String = "expected true") -> bool:
	return _record(cond, msg)


func assert_false(cond: bool, msg: String = "expected false") -> bool:
	return _record(not cond, msg if msg != "expected false" else "expected false, got true")


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> bool:
	var ok: bool = actual == expected
	var detail: String = "%s (expected=%s, got=%s)" % [msg, str(expected), str(actual)] if not msg.is_empty() else "expected %s, got %s" % [str(expected), str(actual)]
	return _record(ok, detail)


func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> bool:
	var ok: bool = actual != unexpected
	var detail: String = "%s (unexpected=%s)" % [msg, str(unexpected)] if not msg.is_empty() else "expected value != %s" % str(unexpected)
	return _record(ok, detail)


func assert_approx(actual: float, expected: float, tol: float = 0.001, msg: String = "") -> bool:
	var ok: bool = absf(actual - expected) <= tol
	var detail: String = "%s (expected %.5f +/- %.5f, got %.5f)" % [msg, expected, tol, actual] if not msg.is_empty() else "expected %.5f +/- %.5f, got %.5f" % [expected, tol, actual]
	return _record(ok, detail)


func assert_gt(actual: float, threshold: float, msg: String = "") -> bool:
	var ok: bool = actual > threshold
	var detail: String = "%s (expected > %.5f, got %.5f)" % [msg, threshold, actual] if not msg.is_empty() else "expected > %.5f, got %.5f" % [threshold, actual]
	return _record(ok, detail)


func assert_lt(actual: float, threshold: float, msg: String = "") -> bool:
	var ok: bool = actual < threshold
	var detail: String = "%s (expected < %.5f, got %.5f)" % [msg, threshold, actual] if not msg.is_empty() else "expected < %.5f, got %.5f" % [threshold, actual]
	return _record(ok, detail)


func assert_in_range(actual: float, lo: float, hi: float, msg: String = "") -> bool:
	var ok: bool = actual >= lo and actual <= hi
	var detail: String = "%s (expected in [%.5f, %.5f], got %.5f)" % [msg, lo, hi, actual] if not msg.is_empty() else "expected in [%.5f, %.5f], got %.5f" % [lo, hi, actual]
	return _record(ok, detail)


func assert_not_null(val: Variant, msg: String = "expected non-null value") -> bool:
	return _record(val != null, msg)


func assert_null(val: Variant, msg: String = "expected null value") -> bool:
	return _record(val == null, msg)


func assert_contains(haystack: Variant, needle: Variant, msg: String = "") -> bool:
	var ok: bool = false
	if haystack is String:
		ok = String(haystack).contains(String(needle))
	elif haystack is Array:
		ok = (haystack as Array).has(needle)
	elif haystack is Dictionary:
		ok = (haystack as Dictionary).has(needle)
	var detail: String = "%s (missing %s)" % [msg, str(needle)] if not msg.is_empty() else "expected container to contain %s" % str(needle)
	return _record(ok, detail)


func fail(msg: String) -> void:
	_record(false, msg)


func track_node(node: Node) -> Node:
	if node != null and not _tracked_nodes.has(node):
		_tracked_nodes.append(node)
	return node


func track_child(node: Node, parent: Node = null) -> Node:
	var target_parent: Node = parent if parent != null else root
	if node != null and target_parent != null and node.get_parent() != target_parent:
		target_parent.add_child(node)
	return track_node(node)


func track_user_path(path: String) -> String:
	if not _tracked_user_paths.has(path):
		_tracked_user_paths.append(path)
	remove_user_path(path)
	return path


func await_frames(count: int = 1) -> void:
	if tree == null:
		return
	for _i in range(maxi(1, count)):
		await tree.process_frame


func remove_user_path(path: String) -> void:
	if path.is_empty():
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	elif DirAccess.dir_exists_absolute(path):
		_remove_dir_recursive(path)


func _remove_dir_recursive(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if fn != "." and fn != "..":
			var child_path: String = path.path_join(fn)
			if da.current_is_dir():
				_remove_dir_recursive(child_path)
			else:
				da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(path)


func clear_mesh_refs_recursive(n: Node) -> void:
	NodeUtils.clear_meshes_recursive(n)


## Frees every MeshInstance3D under `n` individually in two passes:
## Pass 1 nulls `.mesh` and `.skin` on ALL found MeshInstance3Ds (and particle/multimesh nodes)
## BEFORE freeing any node so nested child MeshInstance3Ds never outlive their Mesh RID;
## Pass 2 detaches and frees from leaves up (reverse post-order).
func free_mesh_instances_recursive(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	var found: Array[MeshInstance3D] = []
	collect_mesh_instances_recursive(n, found)
	for mi in found:
		if is_instance_valid(mi):
			mi.skin = null
			mi.skeleton = NodePath()
			mi.mesh = null
	_detach_particle_and_multimesh_meshes(n)
	for idx in range(found.size() - 1, -1, -1):
		var mi: MeshInstance3D = found[idx]
		if mi == n or not is_instance_valid(mi):
			continue
		var mp: Node = mi.get_parent()
		if mp != null:
			mp.remove_child(mi)
		mi.free()


## CPUParticles3D / GPUParticles3D / MultiMeshInstance3D keep internal mesh RIDs;
## dropping those meshes before the node is freed avoids a stale dirty-instance update.
func _detach_particle_and_multimesh_meshes(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n is CPUParticles3D:
		var cp: CPUParticles3D = n as CPUParticles3D
		cp.emitting = false
		cp.mesh = null
	elif n is GPUParticles3D:
		var gp: GPUParticles3D = n as GPUParticles3D
		gp.emitting = false
		gp.draw_pass_1 = null
	elif n is MultiMeshInstance3D:
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi.multimesh != null:
			mmi.multimesh.instance_count = 0
			mmi.multimesh.mesh = null
		mmi.multimesh = null
	elif n is Label3D:
		var lbl: Label3D = n as Label3D
		lbl.text = ""
	for c in n.get_children():
		_detach_particle_and_multimesh_meshes(c)


func cleanup_tracked() -> void:
	for i in range(_tracked_nodes.size() - 1, -1, -1):
		var n: Node = _tracked_nodes[i]
		if n != null and is_instance_valid(n):
			free_mesh_instances_recursive(n)
	for i in range(_tracked_nodes.size() - 1, -1, -1):
		var n: Node = _tracked_nodes[i]
		if n != null and is_instance_valid(n):
			var p: Node = n.get_parent()
			if p != null and is_instance_valid(p):
				p.remove_child(n)
			n.free()
	_tracked_nodes.clear()
	for p in _tracked_user_paths:
		remove_user_path(p)
	_tracked_user_paths.clear()


func collect_mesh_instances_recursive(n: Node, out: Array[MeshInstance3D]) -> void:
	if n == null:
		return
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		collect_mesh_instances_recursive(c, out)


func count_degenerate_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var degen: int = 0
	for s_idx in range(mesh.get_surface_count()):
		var arrs: Array = mesh.surface_get_arrays(s_idx)
		if arrs.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices: PackedInt32Array = arrs[Mesh.ARRAY_INDEX] as PackedInt32Array
		if indices.is_empty():
			for i in range(0, verts.size() - 2, 3):
				if (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i]).length_squared() < 1e-16:
					degen += 1
		else:
			for i in range(0, indices.size() - 2, 3):
				var v0: Vector3 = verts[indices[i]]
				var v1: Vector3 = verts[indices[i + 1]]
				var v2: Vector3 = verts[indices[i + 2]]
				if (v1 - v0).cross(v2 - v0).length_squared() < 1e-16:
					degen += 1
	return degen
