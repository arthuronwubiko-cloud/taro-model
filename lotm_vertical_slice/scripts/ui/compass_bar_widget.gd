class_name CompassBarWidget
extends Control

## Sleek top horizon compass ribbon (N/NE/E/SE/S/SW/W/NW).
## Projects directional pips + meter distances (e.g. "142m") for:
##   - quest   (Active Quest Objective - Brass/Gold)
##   - beacon  (Custom / Creature Finder Beacon - Cyan)
##   - odyssey (Odyssey Sanctuary - Ivory)
##   - cave    (Nearest Natural Cave - Brown)
##   - dock    (Harbor Dock - Blue)
##   - death   (Last Death - Crimson X)
## Colors match JourneyMap / MinimapWidget standard colors.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const MARKER_COLORS: Dictionary = {
	"quest": Color("#FFD166"),   # Bright Brass Gold
	"beacon": Color("#4CF2FF"),  # Luminous Finder Cyan
	"odyssey": Color("#F0EBE0"), # Standard Odyssey Ivory
	"cave": Color("#A65C29"),    # Standard Cave Brown
	"dock": Color("#3B82F6"),    # Standard Dock Blue
	"death": Color("#DC2626"),   # Standard Death Crimson
}

const CARDINALS: Array[Dictionary] = [
	{"label": "N", "deg": 0.0},
	{"label": "NE", "deg": 45.0},
	{"label": "E", "deg": 90.0},
	{"label": "SE", "deg": 135.0},
	{"label": "S", "deg": 180.0},
	{"label": "SW", "deg": 225.0},
	{"label": "W", "deg": 270.0},
	{"label": "NW", "deg": 315.0},
]

const BAR_WIDTH: float = 460.0
const BAR_HEIGHT: float = 34.0
const VISIBLE_FOV_DEG: float = 110.0

var _player_pos: Vector3 = Vector3.ZERO
var _heading_deg: float = 0.0 # 0 = North (-Z), 90 = East (+X), 180 = South (+Z), 270 = West (-X)
var _markers: Dictionary = {} # id -> {"kind": String, "pos": Vector3, "label": String, "color": Color}


func _init() -> void:
	name = "CompassBarWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT + 21.0)
	size = Vector2(BAR_WIDTH, BAR_HEIGHT + 21.0)


static func get_marker_color(kind: String) -> Color:
	var k: String = kind.strip_edges().to_lower()
	if MARKER_COLORS.has(k):
		return MARKER_COLORS[k] as Color
	return UITheme.COLOR_PARCHMENT


func set_viewer_pose(world_pos: Vector3, heading_deg: float) -> void:
	_player_pos = world_pos
	_heading_deg = fposmod(heading_deg, 360.0)
	queue_redraw()


## Sets heading from a Godot Node3D Y-rotation in radians (where yaw=0 faces -Z / North).
func set_viewer_from_yaw(world_pos: Vector3, yaw_radians: float) -> void:
	# Facing -Z rotates clockwise when yaw decreases in Godot right-handed coords.
	set_viewer_pose(world_pos, fposmod(-rad_to_deg(yaw_radians), 360.0))


func set_marker(marker_id: String, kind: String, world_pos: Vector3, label: String = "", custom_color: Color = Color(0, 0, 0, 0)) -> void:
	var col: Color = custom_color if custom_color.a > 0.01 else get_marker_color(kind)
	_markers[marker_id] = {
		"id": marker_id,
		"kind": kind.strip_edges().to_lower(),
		"pos": world_pos,
		"label": label,
		"color": col,
	}
	queue_redraw()


func remove_marker(marker_id: String) -> void:
	if _markers.erase(marker_id):
		queue_redraw()


func clear_markers() -> void:
	_markers.clear()
	queue_redraw()


func get_marker_count() -> int:
	return _markers.size()


func get_heading_deg() -> float:
	return _heading_deg


## Computes shortest signed angular delta in degrees (-180..+180) from `from_deg` to `to_deg`.
static func signed_angle_delta_deg(from_deg: float, to_deg: float) -> float:
	var d: float = fposmod(to_deg - from_deg + 180.0, 360.0) - 180.0
	return d


## Computes compass bearing (0=N, 90=E, 180=S, 270=W) and horizontal distance in meters.
static func compute_bearing_and_distance(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	var dx: float = to_pos.x - from_pos.x
	var dz: float = to_pos.z - from_pos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	var bearing: float = fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)
	return {"bearing_deg": bearing, "distance_m": dist}


## Projects a world position onto normalized ribbon coordinate (-1.0 left edge .. +1.0 right edge).
func project_marker(world_pos: Vector3) -> Dictionary:
	var bd: Dictionary = compute_bearing_and_distance(_player_pos, world_pos)
	var delta_deg: float = signed_angle_delta_deg(_heading_deg, float(bd["bearing_deg"]))
	var half_fov: float = VISIBLE_FOV_DEG * 0.5
	var norm_x: float = clampf(delta_deg / half_fov, -1.0, 1.0)
	var in_view: bool = absf(delta_deg) <= half_fov
	return {
		"norm_x": norm_x,
		"in_view": in_view,
		"distance_m": float(bd["distance_m"]),
		"delta_deg": delta_deg,
		"bearing_deg": float(bd["bearing_deg"]),
	}


func get_projected_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in _markers.keys():
		var m: Dictionary = _markers[key] as Dictionary
		var proj: Dictionary = project_marker(m["pos"] as Vector3)
		proj["id"] = String(m["id"])
		proj["kind"] = String(m["kind"])
		proj["label"] = String(m["label"])
		proj["color"] = m["color"] as Color
		out.append(proj)
	return out


func _draw() -> void:
	var w: float = maxf(size.x, BAR_WIDTH)
	var h: float = BAR_HEIGHT
	var center_x: float = w * 0.5
	var half_span: float = (w - 36.0) * 0.5
	var outline_col := Color(0.0, 0.0, 0.0, 0.92)

	# Obsidian ribbon backing with subtle brass trim.
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.06, 0.07, 0.10, 0.80))
	draw_line(Vector2(0.0, h), Vector2(w, h), Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.78), 1.5)
	draw_line(Vector2(center_x, 0.0), Vector2(center_x, 6.0), UITheme.COLOR_BRASS_BRIGHT, 2.0)

	var font: Font = UITheme.get_bold_font()
	if font == null:
		font = ThemeDB.fallback_font
	var half_fov: float = VISIBLE_FOV_DEG * 0.5

	for c: Dictionary in CARDINALS:
		var delta_deg: float = signed_angle_delta_deg(_heading_deg, float(c["deg"]))
		if absf(delta_deg) > half_fov:
			continue
		var x: float = center_x + (delta_deg / half_fov) * half_span
		var lbl: String = String(c["label"])
		var is_major: bool = lbl.length() == 1
		var col: Color = UITheme.COLOR_BRASS_BRIGHT if lbl == "N" else (UITheme.COLOR_PARCHMENT if is_major else UITheme.COLOR_TEXT_SECONDARY)
		var fsz: int = 12 if is_major else 10
		draw_line(Vector2(x, h - (8.0 if is_major else 5.0)), Vector2(x, h), col, 1.4 if is_major else 1.0)
		draw_string_outline(font, Vector2(x - 14.0, 20.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 28.0, fsz, 3, outline_col)
		draw_string(font, Vector2(x - 14.0, 20.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 28.0, fsz, col)

	var projected: Array[Dictionary] = get_projected_markers()
	projected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := 0 if String(a.get("kind", "")) == "death" else (1 if String(a.get("kind", "")) == "quest" else 2)
		var pb := 0 if String(b.get("kind", "")) == "death" else (1 if String(b.get("kind", "")) == "quest" else 2)
		if pa != pb:
			return pa < pb
		return float(a.get("distance_m", 9999.0)) < float(b.get("distance_m", 9999.0))
	)
	var placed_label_xs: Array[float] = []
	for proj: Dictionary in projected:
		var x: float = center_x + float(proj["norm_x"]) * half_span
		var col: Color = proj["color"] as Color
		var kind: String = String(proj["kind"])
		var dist_i: int = int(roundf(float(proj["distance_m"])))
		var pip_pos := Vector2(x, h + 1.0)

		if kind == "death":
			draw_line(pip_pos + Vector2(-5.0, -5.0), pip_pos + Vector2(5.0, 5.0), col, 2.2, true)
			draw_line(pip_pos + Vector2(5.0, -5.0), pip_pos + Vector2(-5.0, 5.0), col, 2.2, true)
		elif kind == "quest":
			var diamond := PackedVector2Array([
				pip_pos + Vector2(0.0, -6.0),
				pip_pos + Vector2(6.0, 0.0),
				pip_pos + Vector2(0.0, 6.0),
				pip_pos + Vector2(-6.0, 0.0),
			])
			draw_colored_polygon(diamond, col)
		else:
			draw_circle(pip_pos, 4.8, Color(0.03, 0.04, 0.06, 0.94))
			draw_circle(pip_pos, 3.3, col)

		var collides := false
		for px: float in placed_label_xs:
			if absf(x - px) < 56.0:
				collides = true
				break
		if not collides:
			placed_label_xs.append(x)
			var dist_txt: String = "%dm" % dist_i
			var text_col: Color = col.lerp(Color.WHITE, 0.45)
			draw_string_outline(font, Vector2(x - 28.0, h + 18.0), dist_txt, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 11, 3, outline_col)
			draw_string(font, Vector2(x - 28.0, h + 18.0), dist_txt, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 11, text_col)
