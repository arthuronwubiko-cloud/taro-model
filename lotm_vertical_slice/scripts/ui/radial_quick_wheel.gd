class_name RadialQuickWheel
extends Control

## 8-slice obsidian/brass Victorian-occult Radial Quick Wheel ([Tab]).
## Supports mouse angle selection, gamepad stick selection, keyboard 1-8 shortcuts,
## center title + keybind glyph, and `show_preview_snapshot(selected_idx)` for Xvfb renders.

signal action_selected(action_id: String)
signal wheel_closed

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const GlyphHelper := preload("res://scripts/ui/input_glyph_helper.gd")

const SLICES: Array[Dictionary] = [
	{"id": "workshop", "label": "Workshop & Shelter", "action": "workshop", "glyph": "[I]", "icon": "hammer"},
	{"id": "journeymap", "label": "JourneyMap", "action": "map", "glyph": "[M]", "icon": "compass"},
	{"id": "spyglass", "label": "Arcane Spyglass", "action": "spyglass", "glyph": "[F4]", "icon": "eye"},
	{"id": "creature_finder", "label": "Creature Finder", "action": "finder", "glyph": "[F6]", "icon": "target"},
	{"id": "skill_constellation", "label": "Skill Constellation", "action": "skills", "glyph": "[N]", "icon": "star"},
	{"id": "soul_orb_storage", "label": "Soul Orb Storage", "action": "soul_orb", "glyph": "[I]", "icon": "flask"},
	{"id": "summon_boat", "label": "Summon Boat", "action": "boat", "glyph": "[E]", "icon": "anchor"},
	{"id": "voice_emote", "label": "Voice Bark / Emote", "action": "emote", "glyph": "[T]", "icon": "megaphone"},
]

const INNER_RADIUS: float = 82.0
const OUTER_RADIUS: float = 204.0

var glyph_helper: InputGlyphHelper = null
var _selected_index: int = 0
var _is_open: bool = false
var _hover_blend: Array[float] = []


func _init() -> void:
	name = "RadialQuickWheel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	glyph_helper = GlyphHelper.new()
	_hover_blend.resize(SLICES.size())
	for i: int in range(SLICES.size()):
		_hover_blend[i] = 1.0 if i == 0 else 0.0


func set_glyph_helper(helper: InputGlyphHelper) -> void:
	if helper != null:
		glyph_helper = helper
	queue_redraw()


static func get_slice_count() -> int:
	return SLICES.size()


static func get_slice_data(idx: int) -> Dictionary:
	if idx < 0 or idx >= SLICES.size():
		return {}
	return (SLICES[idx] as Dictionary).duplicate()


func is_wheel_open() -> bool:
	return _is_open


func get_selected_index() -> int:
	return _selected_index


func get_selected_action_id() -> String:
	if _selected_index < 0 or _selected_index >= SLICES.size():
		return ""
	return String(SLICES[_selected_index]["id"])


func open_wheel(initial_index: int = -1) -> void:
	_is_open = true
	visible = true
	if initial_index >= 0 and initial_index < SLICES.size():
		_selected_index = initial_index
	queue_redraw()


func close_wheel(emit_selected: bool = false) -> String:
	var chosen: String = get_selected_action_id()
	_is_open = false
	visible = false
	if emit_selected and not chosen.is_empty():
		action_selected.emit(chosen)
	wheel_closed.emit()
	return chosen


func select_by_index(idx: int) -> String:
	_selected_index = clampi(idx, 0, SLICES.size() - 1)
	queue_redraw()
	return get_selected_action_id()


## Maps a 2D pointer offset or stick vector (relative to wheel center) to slice index 0..7.
## Slice 0 starts at top (-PI/2) and advances clockwise.
static func index_from_vector(vec: Vector2, deadzone: float = 16.0) -> int:
	if vec.length() < deadzone:
		return -1
	var angle_from_top: float = fposmod(atan2(vec.y, vec.x) + PI * 0.5, TAU)
	var sector_size: float = TAU / float(SLICES.size())
	var shifted: float = fposmod(angle_from_top + sector_size * 0.5, TAU)
	return clampi(int(floorf(shifted / sector_size)), 0, SLICES.size() - 1)


func update_from_stick(stick_vec: Vector2) -> int:
	var idx: int = index_from_vector(stick_vec, 0.35)
	if idx >= 0:
		_selected_index = idx
		queue_redraw()
	return _selected_index


func confirm_selection() -> String:
	return close_wheel(true)


## Deterministic snapshot helper for Xvfb renders and automated visual checks.
func show_preview_snapshot(selected_idx: int = 0) -> void:
	_is_open = true
	visible = true
	_selected_index = clampi(selected_idx, 0, SLICES.size() - 1)
	for i: int in range(SLICES.size()):
		_hover_blend[i] = 1.0 if i == _selected_index else 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var changed: bool = false
	for i: int in range(SLICES.size()):
		var target: float = 1.0 if i == _selected_index else 0.0
		var next: float = lerpf(_hover_blend[i], target, clampf(delta * 14.0, 0.0, 1.0))
		if absf(next - _hover_blend[i]) > 0.002:
			_hover_blend[i] = next
			changed = true
	if changed:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if glyph_helper != null:
		glyph_helper.notify_input_event(event)
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var center: Vector2 = size * 0.5
		var idx: int = index_from_vector(mm.position - center, 34.0)
		if idx >= 0 and idx != _selected_index:
			_selected_index = idx
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			confirm_selection()
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			close_wheel(false)
			accept_event()
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ESCAPE:
				close_wheel(false)
				accept_event()
			elif ke.keycode >= KEY_1 and ke.keycode <= KEY_8:
				var num_idx: int = int(ke.keycode - KEY_1)
				select_by_index(num_idx)
				confirm_selection()
				accept_event()


func _draw() -> void:
	var view_size: Vector2 = size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = Vector2(1280.0, 720.0)
	var center: Vector2 = view_size * 0.5

	# Subtle dim backdrop so the brass wheel reads cleanly against bright terrain.
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.03, 0.04, 0.06, 0.56))

	var sector_angle: float = TAU / float(SLICES.size())
	var font_bold: Font = UITheme.get_bold_font()
	if font_bold == null:
		font_bold = ThemeDB.fallback_font
	var font_display: Font = UITheme.get_display_font()
	if font_display == null:
		font_display = font_bold

	for i: int in range(SLICES.size()):
		var slice: Dictionary = SLICES[i]
		var blend: float = _hover_blend[i] if i < _hover_blend.size() else (1.0 if i == _selected_index else 0.0)
		var start_a: float = -PI * 0.5 + (float(i) - 0.5) * sector_angle + 0.025
		var end_a: float = -PI * 0.5 + (float(i) + 0.5) * sector_angle - 0.025
		var outer_r: float = OUTER_RADIUS + blend * 10.0

		var base_bg := Color(0.08, 0.09, 0.13, 0.90)
		var sel_bg := Color(0.18, 0.15, 0.10, 0.96)
		var fill_col: Color = base_bg.lerp(sel_bg, blend)
		var border_col: Color = UITheme.COLOR_BRASS.lerp(UITheme.COLOR_BRASS_BRIGHT, blend)

		_draw_annular_slice(center, INNER_RADIUS, outer_r, start_a, end_a, fill_col, border_col, 1.5 + blend * 1.5)

		var mid_a: float = (start_a + end_a) * 0.5
		var label_r: float = (INNER_RADIUS + outer_r) * 0.5
		var label_pos: Vector2 = center + Vector2(cos(mid_a), sin(mid_a)) * label_r
		var glyph_txt: String = glyph_helper.format_action(String(slice["action"])) if glyph_helper != null else String(slice["glyph"])
		var short_name: String = String(slice["label"]).split(" ")[0]
		var text_col: Color = UITheme.COLOR_BRASS_BRIGHT if i == _selected_index else UITheme.COLOR_PARCHMENT

		draw_string(font_bold, label_pos + Vector2(-42.0, -4.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, text_col)
		draw_string(font_bold, label_pos + Vector2(-42.0, 13.0), glyph_txt, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 11, UITheme.COLOR_TEXT_SECONDARY.lerp(UITheme.COLOR_CYAN, blend))

	# Center medallion with selected action title & keybind glyph.
	draw_circle(center, INNER_RADIUS - 6.0, Color(0.05, 0.06, 0.09, 0.96))
	draw_arc(center, INNER_RADIUS - 6.0, 0.0, TAU, 48, UITheme.COLOR_BRASS_BRIGHT, 2.0, true)

	var sel: Dictionary = SLICES[_selected_index]
	var sel_glyph: String = glyph_helper.format_action(String(sel["action"])) if glyph_helper != null else String(sel["glyph"])
	draw_string(font_display, center + Vector2(-72.0, -6.0), String(sel["label"]), HORIZONTAL_ALIGNMENT_CENTER, 144.0, 13, UITheme.COLOR_BRASS_BRIGHT)
	draw_string(font_bold, center + Vector2(-60.0, 16.0), "%s  •  Quick Wheel" % sel_glyph, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, UITheme.COLOR_PARCHMENT)


func _draw_annular_slice(
	center: Vector2,
	r_in: float,
	r_out: float,
	start_a: float,
	end_a: float,
	fill_col: Color,
	border_col: Color,
	border_w: float
) -> void:
	var segs: int = 16
	var pts := PackedVector2Array()
	for s: int in range(segs + 1):
		var a: float = lerpf(start_a, end_a, float(s) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)
	for s: int in range(segs, -1, -1):
		var a: float = lerpf(start_a, end_a, float(s) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)
	draw_colored_polygon(pts, fill_col)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, border_col, border_w, true)
