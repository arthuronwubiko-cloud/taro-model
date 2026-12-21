class_name CombatHudOverlay
extends Control

## Top-50 Cross-Genre Combat HUD Overlay (mouse-transparent).
## - Dynamic vector crosshair replacing the bare "+" label (expands on movement/attack,
##   tightens on aim/lock-on, turns crimson over hostiles, flashes X hit-markers).
## - 3D-projected floating damage & reward popups with arc rise, fade, and color coding.
## - Directional incoming-damage arcs + low-HP crimson vignette & stamina exhaustion pulse.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const COLOR_NORMAL_DMG := Color("#F7F3EA")
const COLOR_CRIT_DMG := Color("#F5C451")
const COLOR_PARRY_DMG := Color("#56C8E8")
const COLOR_SHIELD_DMG := Color("#A874FF")
const COLOR_LOOT_XP := Color("#4CE0A0")
const COLOR_HOSTILE := Color("#E03E4E")
const COLOR_HIT_CRIT := Color("#F5C451")
const COLOR_HIT_PARRY := Color("#56C8E8")
const COLOR_HIT_SHIELD := Color("#A874FF")

const MAX_DAMAGE_POPUPS: int = 32
const MAX_DAMAGE_ARCS: int = 8

var _crosshair_spread: float = 10.0
var _target_spread: float = 10.0
var _move_bloom: float = 0.0
var _attack_bloom: float = 0.0
var _is_aiming: bool = false
var _is_over_hostile: bool = false
var _crosshair_visible: bool = true

var _hit_marker_timer: float = 0.0
var _hit_marker_duration: float = 0.18
var _hit_marker_kind: String = "normal"

var _hp_ratio: float = 1.0
var _stamina_ratio: float = 1.0
var _pulse_time: float = 0.0

var _camera_ref: Camera3D = null
var _player_ref: Node3D = null

# Each entry: {"world_pos": Vector3, "screen_pos": Vector2, "text": String, "kind": String,
#              "age": float, "lifetime": float, "drift_x": float, "has_world": bool}
var _popups: Array[Dictionary] = []

# Each entry: {"angle": float, "age": float, "lifetime": float, "intensity": float}
var _damage_arcs: Array[Dictionary] = []


func _init() -> void:
	name = "CombatHudOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_camera_and_player(cam: Camera3D, player: Node3D) -> void:
	_camera_ref = cam
	_player_ref = player


func set_crosshair_visible(is_shown: bool) -> void:
	_crosshair_visible = is_shown
	queue_redraw()


func set_crosshair_state(is_aiming: bool, is_over_hostile: bool, move_factor: float = 0.0) -> void:
	_is_aiming = is_aiming
	_is_over_hostile = is_over_hostile
	_move_bloom = clampf(move_factor, 0.0, 1.0) * 10.0
	_update_target_spread()
	queue_redraw()


func trigger_attack_bloom(amount: float = 9.0) -> void:
	_attack_bloom = clampf(_attack_bloom + amount, 0.0, 22.0)
	_update_target_spread()
	queue_redraw()


func trigger_hit_marker(kind: String = "normal") -> void:
	var k: String = kind.strip_edges().to_lower()
	if k not in ["normal", "crit", "parry", "shield_break"]:
		k = "normal"
	_hit_marker_kind = k
	_hit_marker_duration = 0.24 if k != "normal" else 0.16
	_hit_marker_timer = _hit_marker_duration
	queue_redraw()


func set_vitals_ratios(hp_ratio: float, stamina_ratio: float) -> void:
	_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
	_stamina_ratio = clampf(stamina_ratio, 0.0, 1.0)
	queue_redraw()


static func get_popup_color(kind: String) -> Color:
	match kind.strip_edges().to_lower():
		"crit", "critical":
			return COLOR_CRIT_DMG
		"parry", "deflect":
			return COLOR_PARRY_DMG
		"shield", "shield_break":
			return COLOR_SHIELD_DMG
		"xp", "loot", "reward", "heal":
			return COLOR_LOOT_XP
		_:
			return COLOR_NORMAL_DMG


static func get_hit_marker_color(kind: String) -> Color:
	match kind.strip_edges().to_lower():
		"crit", "critical":
			return COLOR_HIT_CRIT
		"parry", "deflect":
			return COLOR_HIT_PARRY
		"shield_break", "shield":
			return COLOR_HIT_SHIELD
		_:
			return UITheme.COLOR_PARCHMENT


func spawn_damage_number(world_pos: Vector3, amount_or_text: Variant, kind: String = "normal") -> Dictionary:
	var label_text: String = ""
	if amount_or_text is int or amount_or_text is float:
		var val: int = int(roundf(float(amount_or_text)))
		label_text = str(val)
	else:
		label_text = String(amount_or_text)

	var k: String = kind.strip_edges().to_lower()
	var lifetime: float = 1.05 if k in ["crit", "parry", "shield_break", "xp", "loot"] else 0.82
	var drift_x: float = (float((_popups.size() % 5) - 2) * 14.0)

	var entry: Dictionary = {
		"world_pos": world_pos,
		"screen_pos": size * 0.5 + Vector2(drift_x, -26.0),
		"text": label_text,
		"kind": k,
		"age": 0.0,
		"lifetime": lifetime,
		"drift_x": drift_x,
		"has_world": true,
	}
	if _camera_ref != null and is_instance_valid(_camera_ref):
		if not _camera_ref.is_position_behind(world_pos):
			entry["screen_pos"] = _camera_ref.unproject_position(world_pos)
	_popups.append(entry)
	while _popups.size() > MAX_DAMAGE_POPUPS:
		_popups.pop_front()
	queue_redraw()
	return entry


## Adds a directional incoming-damage arc pointing toward `world_origin` relative to the player/camera.
## Returns the computed screen-space angle in radians (0 = right, -PI/2 = up/front, PI/2 = down/back).
func trigger_damage_direction(world_origin: Vector3, intensity: float = 1.0) -> float:
	var ref_pos: Vector3 = Vector3.ZERO
	var forward_yaw: float = 0.0
	if _player_ref != null and is_instance_valid(_player_ref):
		ref_pos = _player_ref.global_position
		forward_yaw = _player_ref.global_rotation.y
	elif _camera_ref != null and is_instance_valid(_camera_ref):
		ref_pos = _camera_ref.global_position
		forward_yaw = _camera_ref.global_rotation.y

	var angle: float = compute_damage_arc_angle(ref_pos, forward_yaw, world_origin)
	_damage_arcs.append({
		"angle": angle,
		"age": 0.0,
		"lifetime": 0.72,
		"intensity": clampf(intensity, 0.25, 1.5),
	})
	while _damage_arcs.size() > MAX_DAMAGE_ARCS:
		_damage_arcs.pop_front()
	queue_redraw()
	return angle


## Computes screen-space arc angle relative to a viewer facing `-Z` rotated by `viewer_yaw`.
static func compute_damage_arc_angle(viewer_pos: Vector3, viewer_yaw: float, threat_pos: Vector3) -> float:
	var flat_delta := Vector2(threat_pos.x - viewer_pos.x, threat_pos.z - viewer_pos.z)
	if flat_delta.length_squared() < 0.0001:
		return -PI * 0.5
	var local_dir: Vector2 = flat_delta.rotated(viewer_yaw)
	# local_dir.y < 0 means threat is in front (-Z) -> screen angle -PI/2 (top of reticle).
	return atan2(local_dir.y, local_dir.x)


func get_active_popup_count() -> int:
	return _popups.size()


func get_active_damage_arc_count() -> int:
	return _damage_arcs.size()


func get_crosshair_spread() -> float:
	return _crosshair_spread


func get_hit_marker_kind() -> String:
	return _hit_marker_kind


func is_hit_marker_active() -> bool:
	return _hit_marker_timer > 0.0


func get_hp_ratio() -> float:
	return _hp_ratio


func get_stamina_ratio() -> float:
	return _stamina_ratio


func step_simulation(delta: float) -> void:
	_pulse_time += delta
	_attack_bloom = maxf(0.0, _attack_bloom - delta * 26.0)
	_update_target_spread()
	_crosshair_spread = lerpf(_crosshair_spread, _target_spread, clampf(delta * 14.0, 0.0, 1.0))

	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)

	for i: int in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["lifetime"]):
			_popups.remove_at(i)
		else:
			_popups[i] = p

	for i: int in range(_damage_arcs.size() - 1, -1, -1):
		var a: Dictionary = _damage_arcs[i]
		a["age"] = float(a["age"]) + delta
		if float(a["age"]) >= float(a["lifetime"]):
			_damage_arcs.remove_at(i)
		else:
			_damage_arcs[i] = a

	queue_redraw()


func _process(delta: float) -> void:
	step_simulation(delta)


func _update_target_spread() -> void:
	var base: float = 5.5 if _is_aiming else 10.5
	var host_bonus: float = -1.5 if _is_over_hostile else 0.0
	_target_spread = clampf(base + _move_bloom + _attack_bloom + host_bonus, 4.0, 34.0)


func _draw() -> void:
	var view_size: Vector2 = size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = Vector2(1280.0, 720.0)
	var center: Vector2 = view_size * 0.5

	_draw_vignette(view_size)
	_draw_damage_arcs(center)
	if _crosshair_visible:
		_draw_crosshair(center)
	_draw_hit_marker(center)
	_draw_popups(center)


func _draw_vignette(view_size: Vector2) -> void:
	var w: float = view_size.x
	var h: float = view_size.y
	if _hp_ratio < 0.35:
		var low_t: float = clampf((0.35 - _hp_ratio) / 0.35, 0.0, 1.0)
		var pulse: float = 0.72 + 0.28 * sin(_pulse_time * 5.2)
		var alpha: float = 0.34 * low_t * pulse
		var col := Color(0.68, 0.08, 0.14, alpha)
		var band: float = 42.0 + 28.0 * low_t
		draw_rect(Rect2(0.0, 0.0, w, band), col)
		draw_rect(Rect2(0.0, h - band, w, band), col)
		draw_rect(Rect2(0.0, 0.0, band, h), col)
		draw_rect(Rect2(w - band, 0.0, band, h), col)

	if _stamina_ratio < 0.22:
		var st_t: float = clampf((0.22 - _stamina_ratio) / 0.22, 0.0, 1.0)
		var pulse_s: float = 0.5 + 0.5 * sin(_pulse_time * 7.5)
		var col_s := Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.22 * st_t * pulse_s)
		draw_rect(Rect2(0.0, h - 18.0, w, 18.0), col_s)


func _draw_crosshair(center: Vector2) -> void:
	var tick_col: Color = COLOR_HOSTILE if _is_over_hostile else UITheme.COLOR_PARCHMENT
	var dot_col: Color = COLOR_HOSTILE if _is_over_hostile else UITheme.COLOR_BRASS_BRIGHT
	var gap: float = _crosshair_spread
	var tick_len: float = 7.0 if _is_aiming else 8.5
	var shadow_col := Color(0.02, 0.02, 0.04, 0.78)

	var dirs: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	for d: Vector2 in dirs:
		var p1: Vector2 = center + d * gap
		var p2: Vector2 = center + d * (gap + tick_len)
		draw_line(p1, p2, shadow_col, 4.0, true)
		draw_line(p1, p2, tick_col, 2.0, true)

	draw_circle(center, 3.0, shadow_col)
	draw_circle(center, 1.8, dot_col)


func _draw_hit_marker(center: Vector2) -> void:
	if _hit_marker_timer <= 0.0 or _hit_marker_duration <= 0.0:
		return
	var t: float = clampf(_hit_marker_timer / _hit_marker_duration, 0.0, 1.0)
	var base_col: Color = get_hit_marker_color(_hit_marker_kind)
	var col := Color(base_col.r, base_col.g, base_col.b, t)
	var inner: float = 6.0 + (1.0 - t) * 4.0
	var outer: float = (18.0 if _hit_marker_kind != "normal" else 14.0) + (1.0 - t) * 4.0
	var width: float = 3.0 if _hit_marker_kind != "normal" else 2.2
	var diags: Array[Vector2] = [
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(1.0, -1.0).normalized(),
		Vector2(-1.0, -1.0).normalized(),
	]
	for d: Vector2 in diags:
		draw_line(center + d * inner, center + d * outer, col, width, true)


func _draw_damage_arcs(center: Vector2) -> void:
	var radius: float = 78.0
	for a: Dictionary in _damage_arcs:
		var age: float = float(a["age"])
		var life: float = float(a["lifetime"])
		var t: float = 1.0 - clampf(age / maxf(life, 0.01), 0.0, 1.0)
		var intensity: float = float(a["intensity"])
		var ang: float = float(a["angle"])
		var col := Color(0.88, 0.16, 0.22, clampf(0.88 * t * intensity, 0.0, 0.95))
		draw_arc(center, radius, ang - 0.34, ang + 0.34, 16, col, 4.5, true)


func _draw_popups(center: Vector2) -> void:
	var font: Font = UITheme.get_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	for p: Dictionary in _popups:
		var age: float = float(p["age"])
		var life: float = maxf(0.01, float(p["lifetime"]))
		var progress: float = clampf(age / life, 0.0, 1.0)
		var alpha: float = clampf(1.0 - pow(progress, 1.8), 0.0, 1.0)
		var base_screen: Vector2 = p["screen_pos"] as Vector2
		if bool(p["has_world"]) and _camera_ref != null and is_instance_valid(_camera_ref):
			var wp: Vector3 = p["world_pos"] as Vector3
			if not _camera_ref.is_position_behind(wp):
				base_screen = _camera_ref.unproject_position(wp)
			else:
				continue
		if base_screen == Vector2.ZERO:
			base_screen = center

		var arc_y: float = -48.0 * sin(progress * PI * 0.65)
		var drift_x: float = float(p["drift_x"]) * progress
		var draw_pos := Vector2(base_screen.x + drift_x, base_screen.y + arc_y)
		var kind: String = String(p["kind"])
		var base_col: Color = get_popup_color(kind)
		var col := Color(base_col.r, base_col.g, base_col.b, alpha)
		var shadow := Color(0.02, 0.02, 0.04, alpha * 0.88)
		var fsize: int = 20 if kind in ["crit", "parry", "shield_break"] else 16
		var txt: String = String(p["text"])
		draw_string(font, draw_pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, shadow)
		draw_string(font, draw_pos, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col)
