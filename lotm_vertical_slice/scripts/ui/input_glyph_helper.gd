class_name InputGlyphHelper
extends RefCounted

## Auto-switching Keyboard/Mouse vs Gamepad input glyph formatter & keycap builder.
## Call `notify_input_event(ev)` from `_input(ev)` / `_unhandled_input(ev)` to keep
## prompts synchronized with the player's last active device.

signal input_mode_changed(is_gamepad: bool)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const KEYBOARD_GLYPHS: Dictionary = {
	"interact": "[E]",
	"attack": "[LMB]",
	"heavy_attack": "[RMB]",
	"aim": "[RMB]",
	"parry": "[F]",
	"block": "[F]",
	"dodge": "[Ctrl]",
	"roll": "[Ctrl]",
	"sprint": "[Shift]",
	"jump": "[Space]",
	"radial": "[Tab]",
	"quick_wheel": "[Tab]",
	"map": "[M]",
	"inventory": "[I]",
	"workshop": "[I]",
	"craft": "[I]",
	"creative": "[E]",
	"journal": "[J]",
	"debug": "[F3]",
	"spyglass": "[F4]",
	"finder": "[F6]",
	"skills": "[N]",
	"constellation": "[N]",
	"grapple": "[G]",
	"soul_orb": "[I]",
	"boat": "[E]",
	"emote": "[T]",
	"bark": "[T]",
	"skill_1": "[Z]",
	"skill_2": "[X]",
	"skill_3": "[C]",
	"fruit_skill": "[5]",
	"lock_on": "[Q]",
	"crouch": "[C]",
	"reload": "[R]",
	"cancel": "[Esc]",
	"pause": "[Esc]",
	"confirm": "[Enter]",
	"move": "[WASD / Arrows]",
	"look": "[Mouse]",
	"zoom": "[Scroll]",
}

const GAMEPAD_GLYPHS: Dictionary = {
	"interact": "(A)",
	"attack": "(RT)",
	"heavy_attack": "(LT)",
	"aim": "(LT)",
	"parry": "(LB)",
	"block": "(LB)",
	"dodge": "(B)",
	"roll": "(B)",
	"sprint": "(L3)",
	"jump": "(A)",
	"radial": "(LB)",
	"quick_wheel": "(LB)",
	"map": "(View)",
	"inventory": "(Menu)",
	"workshop": "(Menu)",
	"craft": "(Menu)",
	"spyglass": "(R3)",
	"finder": "(D-Up)",
	"skills": "(D-Right)",
	"constellation": "(D-Right)",
	"grapple": "(RB)",
	"soul_orb": "(D-Down)",
	"boat": "(D-Left)",
	"emote": "(Y)",
	"bark": "(Y)",
	"skill_1": "(X)",
	"skill_2": "(Y)",
	"skill_3": "(B)",
	"fruit_skill": "(RB+X)",
	"lock_on": "(R3)",
	"crouch": "(B)",
	"reload": "(X)",
	"cancel": "(B)",
	"pause": "(Menu)",
	"confirm": "(A)",
	"move": "(LS)",
	"look": "(RS)",
	"zoom": "(LT/RT)",
}

const JOY_MOTION_DEADZONE: float = 0.25

var _is_gamepad: bool = false
var _last_device_name: String = "Keyboard/Mouse"


func is_gamepad_mode() -> bool:
	return _is_gamepad


func get_device_name() -> String:
	return _last_device_name


func set_gamepad_mode(enabled: bool) -> void:
	if _is_gamepad == enabled:
		return
	_is_gamepad = enabled
	_last_device_name = "Gamepad" if enabled else "Keyboard/Mouse"
	input_mode_changed.emit(_is_gamepad)


## Inspects an InputEvent and switches device mode only on meaningful input.
## Returns true if the input mode changed as a result of this event.
func notify_input_event(ev: InputEvent) -> bool:
	if ev == null:
		return false
	var wants_gamepad: int = -1
	if ev is InputEventJoypadButton:
		var jb: InputEventJoypadButton = ev as InputEventJoypadButton
		if jb.pressed:
			wants_gamepad = 1
	elif ev is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
		if absf(jm.axis_value) >= JOY_MOTION_DEADZONE:
			wants_gamepad = 1
	elif ev is InputEventKey:
		var ke: InputEventKey = ev as InputEventKey
		if ke.pressed and not ke.echo:
			wants_gamepad = 0
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed:
			wants_gamepad = 0
	elif ev is InputEventMouseMotion:
		var mm: InputEventMouseMotion = ev as InputEventMouseMotion
		if mm.relative.length_squared() >= 4.0:
			wants_gamepad = 0

	if wants_gamepad == -1:
		return false
	var next_mode: bool = wants_gamepad == 1
	if next_mode == _is_gamepad:
		return false
	set_gamepad_mode(next_mode)
	return true


## Formats a semantic action id into a clean glyph string for the active (or overridden) mode.
func format_action(action_id: String, force_gamepad: int = -1) -> String:
	var key: String = action_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	var use_pad: bool = _is_gamepad if force_gamepad < 0 else (force_gamepad == 1)
	var table: Dictionary = GAMEPAD_GLYPHS if use_pad else KEYBOARD_GLYPHS
	if table.has(key):
		return String(table[key])
	var pretty: String = key.replace("_", " ").to_upper()
	return "(%s)" % pretty if use_pad else "[%s]" % pretty


## Formats a prompt combining a glyph and short verb label, e.g. "[E] Interact".
func format_prompt(action_id: String, verb_label: String, force_gamepad: int = -1) -> String:
	var glyph: String = format_action(action_id, force_gamepad)
	var clean_verb: String = verb_label.strip_edges()
	if clean_verb.is_empty():
		return glyph
	return "%s %s" % [glyph, clean_verb]


## Builds a styled Victorian-occult obsidian/brass keycap pill PanelContainer.
func make_keycap_pill(action_id: String, verb_label: String = "", compact: bool = false) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = "Keycap_" + action_id.strip_edges().to_lower()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad_h: int = 6 if compact else 9
	var pad_v: int = 2 if compact else 4
	var sb: StyleBoxFlat = UITheme.make_panel_style(
		Color(0.08, 0.09, 0.13, 0.92),
		Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.85),
		1,
		UITheme.RADIUS_SM,
		pad_h,
		pad_v
	)
	pill.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	pill.add_child(hbox)

	var glyph_lbl := Label.new()
	glyph_lbl.name = "GlyphLabel"
	glyph_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph_lbl.text = format_action(action_id)
	UITheme.apply_bold_font(glyph_lbl, 11 if compact else 12, UITheme.COLOR_BRASS_BRIGHT)
	hbox.add_child(glyph_lbl)

	if not verb_label.strip_edges().is_empty():
		var verb_lbl := Label.new()
		verb_lbl.name = "VerbLabel"
		verb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		verb_lbl.text = verb_label.strip_edges()
		UITheme.apply_bold_font(verb_lbl, 11 if compact else 12, UITheme.COLOR_PARCHMENT)
		hbox.add_child(verb_lbl)

	return pill


## Updates the glyph text inside a previously built keycap pill node.
func refresh_keycap_pill(pill: Control, action_id: String) -> void:
	if pill == null:
		return
	var glyph_lbl: Label = pill.find_child("GlyphLabel", true, false) as Label
	if glyph_lbl != null:
		glyph_lbl.text = format_action(action_id)
