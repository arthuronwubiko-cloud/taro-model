class_name BillboardLabelHelper
extends RefCounted

## Standardized 3D Billboard Label Manager (Legends of the Taros).
## - Enforces depth-tested visibility, #12141A contrast outlines, and category draw ranges.
## - Hides off-screen / behind-camera / occluded labels and prevents world-space enemy
##   nameplates from drawing over active 2D HUD panels.
## - Shows enemy nameplates only for targeted, combat-engaged, or very nearby enemies,
##   with smooth distance fade and <= 8 simultaneous label cap.

const OUTLINE_COLOR := Color(0.0706, 0.0784, 0.1020, 0.94) # #12141A
const DEFAULT_OUTLINE_SIZE := 10
const MAX_VISIBLE_LABELS := 8
const DEFAULT_FADE_MARGIN := 3.5
const ENEMY_PASSIVE_NEAR_RANGE := 11.0
const ENEMY_ENGAGED_RANGE := 18.0
const ENEMY_TARGETED_RANGE := 26.0

const RANGE_BY_KIND := {
	"interact": 16.0,
	"station": 16.0,
	"bed": 16.0,
	"shrine": 16.0,
	"vehicle": 16.0,
	"npc": 18.0,
	"enemy": 18.0,
	"town": 42.0,
	"landmark": 42.0,
	"waygate": 42.0,
	"anchor": 42.0,
	"ping": 75.0,
	"portal": 75.0
}

static var _registry: Array[WeakRef] = []
static var _registered_ids: Dictionary = {}
static var _cutscene_active: bool = false
static var _global_suppressed: bool = false
static var _hud_exclusion_rects: Array[Rect2] = []
static var _targeted_enemy_id: int = 0


static func get_range_end_for_kind(kind: String) -> float:
	var key: String = kind.to_lower()
	if RANGE_BY_KIND.has(key):
		return float(RANGE_BY_KIND[key])
	return 16.0


static func clear_registry() -> void:
	_registry.clear()
	_registered_ids.clear()
	_hud_exclusion_rects.clear()
	_targeted_enemy_id = 0
	_cutscene_active = false
	_global_suppressed = false


static func set_hud_exclusion_rects(rects: Array[Rect2]) -> void:
	_hud_exclusion_rects = rects


static func set_targeted_enemy(enemy: Node) -> void:
	if enemy != null and is_instance_valid(enemy):
		_targeted_enemy_id = enemy.get_instance_id()
	else:
		_targeted_enemy_id = 0


static func set_cutscene_active(active: bool) -> void:
	_cutscene_active = active
	if active:
		_hide_all_registered()


static func is_cutscene_active() -> bool:
	return _cutscene_active


static func set_global_suppressed(suppressed: bool) -> void:
	_global_suppressed = suppressed
	if suppressed:
		_hide_all_registered()


static func is_global_suppressed() -> bool:
	return _global_suppressed


static func _count_visible_registered() -> int:
	var count: int = 0
	for i in range(_registry.size() - 1, -1, -1):
		var wr: WeakRef = _registry[i]
		var obj: Object = wr.get_ref()
		if obj == null or not is_instance_valid(obj):
			_registry.remove_at(i)
			continue
		var lbl: Label3D = obj as Label3D
		if lbl != null and lbl.visible:
			count += 1
	return count


static func _hide_all_registered() -> void:
	for i in range(_registry.size() - 1, -1, -1):
		var wr: WeakRef = _registry[i]
		var obj: Object = wr.get_ref()
		if obj == null or not is_instance_valid(obj):
			_registry.remove_at(i)
			continue
		var lbl: Label3D = obj as Label3D
		if lbl != null:
			lbl.visible = false


static func _register_label(lbl: Label3D) -> void:
	if lbl == null:
		return
	var iid: int = lbl.get_instance_id()
	if _registered_ids.has(iid):
		var existing_wr: WeakRef = _registered_ids[iid] as WeakRef
		if existing_wr != null and existing_wr.get_ref() == lbl:
			return
	var wr: WeakRef = weakref(lbl)
	_registered_ids[iid] = wr
	_registry.append(wr)


static func configure_label(lbl: Label3D, kind: String = "interact", col: Color = Color.WHITE) -> Label3D:
	if lbl == null:
		return null
	var range_end: float = get_range_end_for_kind(kind)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.visibility_range_begin = 0.0
	lbl.visibility_range_end = range_end
	lbl.visibility_range_end_margin = DEFAULT_FADE_MARGIN
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.outline_modulate = OUTLINE_COLOR
	lbl.outline_size = DEFAULT_OUTLINE_SIZE
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.modulate = col
	lbl.set_meta("billboard_kind", kind)
	lbl.set_meta("billboard_base_color", col)
	if not lbl.is_in_group("taros_billboard_label"):
		lbl.add_to_group("taros_billboard_label")
	_register_label(lbl)
	if _cutscene_active or _global_suppressed or _count_visible_registered() >= MAX_VISIBLE_LABELS:
		lbl.visible = false
	return lbl


static func create_label(text: String, pos: Vector3, kind: String = "interact", col: Color = Color.WHITE) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	return configure_label(lbl, kind, col)


static func _adopt_node_recursive(node: Node) -> void:
	if node is Label3D and node.is_in_group("taros_billboard_label"):
		var lbl: Label3D = node as Label3D
		var iid: int = lbl.get_instance_id()
		if not _registered_ids.has(iid):
			_configure_adopted_label(lbl)
	for child in node.get_children():
		_adopt_node_recursive(child)


static func _configure_adopted_label(lbl: Label3D) -> void:
	var kind: String = String(lbl.get_meta("billboard_kind", "interact"))
	if not lbl.has_meta("billboard_base_color"):
		var base_c: Color = Color(lbl.modulate.r, lbl.modulate.g, lbl.modulate.b, 1.0)
		lbl.set_meta("billboard_base_color", base_c)
	if kind == "enemy":
		lbl.visibility_range_end = ENEMY_TARGETED_RANGE
	elif lbl.visibility_range_end <= 0.0:
		lbl.visibility_range_end = get_range_end_for_kind(kind)
	if lbl.visibility_range_end_margin <= 0.0:
		lbl.visibility_range_end_margin = DEFAULT_FADE_MARGIN
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.no_depth_test = false
	if lbl.outline_size <= 0:
		lbl.outline_size = DEFAULT_OUTLINE_SIZE
	lbl.outline_modulate = OUTLINE_COLOR
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_register_label(lbl)


static func _adopt_group_labels(tree: SceneTree) -> void:
	if tree == null:
		return
	var group_nodes: Array[Node] = tree.get_nodes_in_group("taros_billboard_label")
	if group_nodes.is_empty() and tree.root != null and not tree.root.is_inside_tree():
		_adopt_node_recursive(tree.root)
		return
	for node in group_nodes:
		if not (node is Label3D):
			continue
		var lbl: Label3D = node as Label3D
		var iid: int = lbl.get_instance_id()
		if not _registered_ids.has(iid):
			_configure_adopted_label(lbl)


static func _resolve_label_world_pos(lbl: Label3D) -> Vector3:
	if lbl.is_inside_tree():
		return lbl.global_position
	var xform := Transform3D.IDENTITY
	var cur: Node = lbl
	while cur != null and cur is Node3D:
		xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform.origin


static func _get_active_camera(tree: SceneTree) -> Camera3D:
	if tree == null or tree.root == null:
		return null
	var vp: Viewport = tree.root.get_viewport()
	if vp == null:
		return null
	var cam: Camera3D = vp.get_camera_3d()
	if cam != null and cam.is_inside_tree() and cam.current:
		return cam
	return null


static func _resolve_enemy_range(lbl: Label3D) -> Dictionary:
	var parent_node: Node = lbl.get_parent()
	if parent_node == null:
		return {"allow": false, "range": 0.0, "targeted": false}
	var is_targeted: bool = (_targeted_enemy_id != 0 and parent_node.get_instance_id() == _targeted_enemy_id)
	if is_targeted:
		return {"allow": true, "range": ENEMY_TARGETED_RANGE, "targeted": true}
	var provoked: bool = bool(parent_node.get("provoked")) if parent_node.get("provoked") != null else false
	var is_duel: bool = bool(parent_node.get("is_duel_opponent")) if parent_node.get("is_duel_opponent") != null else false
	var is_tamed: bool = bool(parent_node.get("is_tamed")) if parent_node.get("is_tamed") != null else false
	var hp_v: Variant = parent_node.get("hp")
	var max_hp_v: Variant = parent_node.get("max_hp")
	var damaged: bool = (hp_v != null and max_hp_v != null and float(hp_v) < float(max_hp_v) - 0.5)
	if provoked or is_duel or is_tamed or damaged:
		return {"allow": true, "range": ENEMY_ENGAGED_RANGE, "targeted": false}
	return {"allow": true, "range": ENEMY_PASSIVE_NEAR_RANGE, "targeted": false}


static func _is_screen_blocked_by_hud(cam: Camera3D, world_pos: Vector3, kind: String) -> bool:
	if cam == null or not cam.is_inside_tree():
		return false
	if cam.is_position_behind(world_pos):
		return true
	var vp: Viewport = cam.get_viewport()
	if vp == null:
		return false
	var vp_rect: Rect2 = vp.get_visible_rect()
	if vp_rect.size.x <= 4.0 or vp_rect.size.y <= 4.0:
		return false
	var screen_pt: Vector2 = cam.unproject_position(world_pos)
	if not vp_rect.grow(-16.0).has_point(screen_pt):
		return true
	if _hud_exclusion_rects.is_empty():
		return false
	var half_w: float = 68.0 if kind == "enemy" else 52.0
	var half_h: float = 22.0 if kind == "enemy" else 16.0
	var lbl_rect := Rect2(screen_pt - Vector2(half_w, half_h), Vector2(half_w * 2.0, half_h * 2.0))
	for hud_r: Rect2 in _hud_exclusion_rects:
		if hud_r.size.x > 0.0 and hud_r.size.y > 0.0 and lbl_rect.intersects(hud_r):
			return true
	return false


static func _is_world_occluded(cam: Camera3D, world_pos: Vector3, parent_node: Node) -> bool:
	if cam == null or not cam.is_inside_tree():
		return false
	var w3d: World3D = cam.get_world_3d()
	if w3d == null:
		return false
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
	if space == null:
		return false
	var origin: Vector3 = cam.global_position
	if origin.distance_squared_to(world_pos) < 1.5:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, world_pos)
	var exclude: Array[RID] = []
	if parent_node is CollisionObject3D:
		exclude.append((parent_node as CollisionObject3D).get_rid())
	query.exclude = exclude
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider", null) as Object
	if collider == parent_node:
		return false
	if collider is Node and parent_node != null and (parent_node.is_ancestor_of(collider as Node) or (collider as Node).is_ancestor_of(parent_node)):
		return false
	return true


static func _get_label_camera(lbl: Label3D, tree: SceneTree) -> Camera3D:
	if lbl != null and lbl.is_inside_tree():
		var lvp: Viewport = lbl.get_viewport()
		if lvp != null:
			var lcam: Camera3D = lvp.get_camera_3d()
			if lcam != null and lcam.is_inside_tree():
				return lcam
	return _get_active_camera(tree)


static func update_visibility_budget(camera_pos: Vector3, cutscene_active: bool = false, tree: SceneTree = null) -> void:
	_cutscene_active = cutscene_active
	var suppressed_all: bool = cutscene_active or _global_suppressed
	_adopt_group_labels(tree)

	var candidates: Array[Dictionary] = []
	for i in range(_registry.size() - 1, -1, -1):
		var wr: WeakRef = _registry[i]
		var obj: Object = wr.get_ref()
		if obj == null or not is_instance_valid(obj):
			_registry.remove_at(i)
			continue
		var lbl: Label3D = obj as Label3D
		if lbl == null:
			_registry.remove_at(i)
			continue
		if suppressed_all or lbl.get_parent() == null:
			lbl.visible = false
			continue
		var kind: String = String(lbl.get_meta("billboard_kind", "interact"))
		var range_end: float = lbl.visibility_range_end if lbl.visibility_range_end > 0.0 else get_range_end_for_kind(kind)
		var is_targeted: bool = false
		if kind == "enemy":
			var enemy_rule: Dictionary = _resolve_enemy_range(lbl)
			if not bool(enemy_rule.get("allow", false)):
				lbl.visible = false
				continue
			range_end = float(enemy_rule.get("range", ENEMY_PASSIVE_NEAR_RANGE))
			is_targeted = bool(enemy_rule.get("targeted", false))

		var lpos: Vector3 = _resolve_label_world_pos(lbl)
		var dist_sq: float = camera_pos.distance_squared_to(lpos)
		if dist_sq > range_end * range_end:
			lbl.visible = false
			continue
		var cam: Camera3D = _get_label_camera(lbl, tree)
		if _is_screen_blocked_by_hud(cam, lpos, kind):
			lbl.visible = false
			continue
		var margin: float = maxf(0.1, lbl.visibility_range_end_margin if lbl.visibility_range_end_margin > 0.0 else DEFAULT_FADE_MARGIN)
		candidates.append({
			"lbl": lbl,
			"d2": dist_sq,
			"range": range_end,
			"margin": margin,
			"lpos": lpos,
			"cam": cam,
			"targeted": is_targeted
		})

	_prune_stale_ids()
	if cutscene_active or candidates.is_empty():
		return

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: bool = bool(a["targeted"])
		var tb: bool = bool(b["targeted"])
		if ta != tb:
			return ta
		return float(a["d2"]) < float(b["d2"])
	)

	var shown_count: int = 0
	for entry: Dictionary in candidates:
		var lbl: Label3D = entry["lbl"] as Label3D
		if shown_count >= MAX_VISIBLE_LABELS:
			lbl.visible = false
			continue
		var lpos: Vector3 = entry["lpos"] as Vector3
		var cam: Camera3D = entry["cam"] as Camera3D
		if cam != null and not bool(entry["targeted"]) and _is_world_occluded(cam, lpos, lbl.get_parent()):
			lbl.visible = false
			continue
		var dist: float = sqrt(float(entry["d2"]))
		var r_end: float = float(entry["range"])
		var fade_start: float = maxf(0.0, minf(r_end * 0.65, r_end - float(entry["margin"])))
		var alpha_mult: float = 1.0
		if dist > fade_start and r_end > fade_start:
			alpha_mult = clampf(1.0 - (dist - fade_start) / (r_end - fade_start), 0.0, 1.0)
		var base_col: Color = lbl.get_meta("billboard_base_color", Color.WHITE) as Color
		lbl.modulate = Color(base_col.r, base_col.g, base_col.b, base_col.a * alpha_mult)
		var vis: bool = alpha_mult > 0.02
		lbl.visible = vis
		if vis:
			shown_count += 1


static func _prune_stale_ids() -> void:
	if _registered_ids.size() <= _registry.size() + 32:
		return
	var live_ids: Dictionary = {}
	for wr in _registry:
		var o: Object = wr.get_ref()
		if o != null and is_instance_valid(o):
			live_ids[o.get_instance_id()] = wr
	_registered_ids = live_ids
