class_name TutorialHudOverlay
extends Control

## Valorant & Apex Legends inspired top-center checklist card for Tutorial Mode.
## Displays stage title, 5-segment progress bar, live checkmarks, auto-switching
## KB/M <-> Gamepad glyphs (via InputGlyphHelper when present), barrier-unlock banner,
## Skip Tutorial button, and `show_preview_snapshot(stage_idx)` for Xvfb renders.

signal skip_requested()
signal feedback_chime_requested(cue_id: String)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

var _tutorial_system: TutorialModeSystem = null
var _glyph_helper: RefCounted = null

var _card: PanelContainer
var _stage_badge_lbl: Label
var _stage_title_lbl: Label
var _stage_sub_lbl: Label
var _progress_pips: Array[ColorRect] = []
var _steps_vbox: VBoxContainer
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _skip_btn: Button
var _banner_timer: float = 0.0
var _preview_mode: bool = false


func _ready() -> void:
	name = "TutorialHudOverlay"
	_ensure_full_rect_layout()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_try_init_glyph_helper()
	_build_ui()
	visible = false


func _ensure_full_rect_layout() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0


func _try_init_glyph_helper() -> void:
	if _glyph_helper != null:
		return
	var path: String = "res://scripts/ui/input_glyph_helper.gd"
	if ResourceLoader.exists(path):
		var script_res: GDScript = load(path) as GDScript
		if script_res != null:
			_glyph_helper = script_res.new() as RefCounted
			if _glyph_helper != null and _glyph_helper.has_signal("input_mode_changed"):
				_glyph_helper.connect("input_mode_changed", Callable(self, "_on_input_mode_changed"))


func _build_ui() -> void:
	if _card != null:
		return
	_ensure_full_rect_layout()
	# Top-center checklist card right below the Compass (Compass ends at y=52)
	_card = PanelContainer.new()
	_card.name = "TutorialChecklistCard"
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.0
	_card.anchor_bottom = 0.0
	_card.offset_left = -220.0
	_card.offset_right = 220.0
	_card.offset_top = 56.0
	_card.offset_bottom = 260.0
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_END
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.08, 0.11, 0.88)
	card_style.border_color = UITheme.COLOR_BRASS
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(6)
	card_style.content_margin_left = 14
	card_style.content_margin_right = 14
	card_style.content_margin_top = 10
	card_style.content_margin_bottom = 10
	_card.add_theme_stylebox_override("panel", card_style)
	add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_card.add_child(vbox)

	# Header row: Stage badge + Skip button
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_stage_badge_lbl = Label.new()
	_stage_badge_lbl.text = "STAGE 1 / 5 · PROVING GROUNDS"
	_stage_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_badge_lbl.add_theme_font_size_override("font_size", 11)
	_stage_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	header.add_child(_stage_badge_lbl)

	_skip_btn = Button.new()
	_skip_btn.name = "SkipTutorialButton"
	_skip_btn.text = "Skip Tutorial"
	_skip_btn.custom_minimum_size = Vector2(104.0, 28.0)
	_skip_btn.add_theme_font_size_override("font_size", 11)
	_skip_btn.pressed.connect(_on_skip_pressed)
	header.add_child(_skip_btn)

	_stage_title_lbl = Label.new()
	_stage_title_lbl.text = "MOVEMENT BASICS"
	UITheme.apply_display_font(_stage_title_lbl, 17, UITheme.COLOR_BRASS_BRIGHT)
	vbox.add_child(_stage_title_lbl)

	_stage_sub_lbl = Label.new()
	_stage_sub_lbl.text = "Complete every objective to dissolve the arcane gate."
	_stage_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_sub_lbl.custom_minimum_size = Vector2(400.0, 0.0)
	_stage_sub_lbl.add_theme_font_size_override("font_size", 11)
	_stage_sub_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(_stage_sub_lbl)

	# 5-segment progress pip bar
	var pip_row := HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 4)
	vbox.add_child(pip_row)
	_progress_pips.clear()
	for i in range(TutorialModeSystem.NUM_PLAYABLE_STAGES):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(0.0, 5.0)
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.color = Color(0.22, 0.25, 0.32, 0.9)
		pip_row.add_child(pip)
		_progress_pips.append(pip)

	_steps_vbox = VBoxContainer.new()
	_steps_vbox.add_theme_constant_override("separation", 4)
	vbox.add_child(_steps_vbox)

	# Barrier unlock feedback banner
	_banner_panel = PanelContainer.new()
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -210.0
	_banner_panel.offset_right = 210.0
	_banner_panel.offset_top = 268.0
	_banner_panel.offset_bottom = 306.0
	_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_panel.visible = false
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.20, 0.24, 0.92)
	bs.border_color = UITheme.COLOR_CYAN
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(5)
	bs.content_margin_left = 12
	bs.content_margin_right = 12
	bs.content_margin_top = 6
	bs.content_margin_bottom = 6
	_banner_panel.add_theme_stylebox_override("panel", bs)
	_banner_lbl = Label.new()
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 13)
	_banner_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_banner_panel.add_child(_banner_lbl)
	add_child(_banner_panel)


func bind_tutorial_system(sys: TutorialModeSystem) -> void:
	_tutorial_system = sys
	if _tutorial_system == null:
		return
	if not _tutorial_system.tutorial_started.is_connected(refresh):
		_tutorial_system.tutorial_started.connect(refresh)
	if not _tutorial_system.stage_changed.is_connected(_on_stage_changed):
		_tutorial_system.stage_changed.connect(_on_stage_changed)
	if not _tutorial_system.step_completed.is_connected(_on_step_completed):
		_tutorial_system.step_completed.connect(_on_step_completed)
	if not _tutorial_system.barrier_unlocked.is_connected(_on_barrier_unlocked):
		_tutorial_system.barrier_unlocked.connect(_on_barrier_unlocked)
	if not _tutorial_system.tutorial_graduated.is_connected(_on_tutorial_graduated):
		_tutorial_system.tutorial_graduated.connect(_on_tutorial_graduated)
	refresh()


func notify_input_event(ev: InputEvent) -> void:
	_try_init_glyph_helper()
	if _glyph_helper != null and _glyph_helper.has_method("notify_input_event"):
		_glyph_helper.call("notify_input_event", ev)


func _on_input_mode_changed(_is_gamepad: bool) -> void:
	refresh()


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_panel != null and not _preview_mode:
			_banner_panel.visible = false


func _on_stage_changed(_stage_idx: int, _stage_id: String) -> void:
	refresh()


func _on_step_completed(_stage_idx: int, _step_id: String) -> void:
	feedback_chime_requested.emit("step_complete")
	refresh()


func _on_barrier_unlocked(barrier_idx: int) -> void:
	feedback_chime_requested.emit("barrier_unlock")
	if _banner_panel != null and _banner_lbl != null:
		if barrier_idx >= TutorialModeSystem.NUM_PLAYABLE_STAGES - 1:
			_banner_lbl.text = "GOLDEN GRADUATION GATE DISSOLVED"
		else:
			_banner_lbl.text = "BARRIER %d UNLOCKED — ADVANCE THROUGH GATE" % (barrier_idx + 1)
		_banner_panel.visible = true
		_banner_timer = 3.2
	refresh()


func _on_tutorial_graduated(_skipped: bool) -> void:
	if not _preview_mode:
		visible = false


func _on_skip_pressed() -> void:
	skip_requested.emit()
	if _tutorial_system != null:
		_tutorial_system.skip_tutorial(true)


func refresh() -> void:
	if _tutorial_system == null:
		return
	if _stage_badge_lbl == null:
		_build_ui()
	if not _preview_mode:
		visible = _tutorial_system.is_active()
	if not visible:
		return

	var stage_idx: int = _tutorial_system.get_current_stage_index()
	var info: Dictionary = _tutorial_system.get_stage_info(stage_idx)
	var is_grad: bool = (stage_idx >= TutorialModeSystem.NUM_PLAYABLE_STAGES)

	if is_grad:
		_stage_badge_lbl.text = "COMPLETE · PROVING GROUNDS"
	else:
		_stage_badge_lbl.text = "STAGE %d / %d · PROVING GROUNDS" % [stage_idx + 1, TutorialModeSystem.NUM_PLAYABLE_STAGES]

	_stage_title_lbl.text = String(info.get("title", "MOVEMENT BASICS"))
	_stage_sub_lbl.text = String(info.get("subtitle", ""))

	for i in range(_progress_pips.size()):
		if i < stage_idx or _tutorial_system.is_stage_complete(i):
			_progress_pips[i].color = UITheme.COLOR_EMERALD
		elif i == stage_idx:
			_progress_pips[i].color = UITheme.COLOR_BRASS_BRIGHT
		else:
			_progress_pips[i].color = Color(0.22, 0.25, 0.32, 0.9)

	for child in _steps_vbox.get_children():
		child.queue_free()

	var steps: Array[Dictionary] = _tutorial_system.get_stage_steps(stage_idx)
	for st in steps:
		var done: bool = bool(st.get("done", false))
		var cur: int = int(st.get("current", 0))
		var tgt: int = int(st.get("target", 1))
		var action_id: String = String(st.get("action", "interact"))
		var glyph: String = _format_glyph(action_id)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var mark := Label.new()
		mark.text = "✓" if done else "○"
		mark.custom_minimum_size = Vector2(18.0, 0.0)
		mark.add_theme_font_size_override("font_size", 14)
		mark.add_theme_color_override("font_color", UITheme.COLOR_EMERALD if done else UITheme.COLOR_BRASS)
		row.add_child(mark)

		var lbl := Label.new()
		var counter_txt: String = ("  (%d/%d)" % [cur, tgt]) if tgt > 1 else ""
		lbl.text = "%s%s" % [String(st.get("label", "")), counter_txt]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color("#9FD8BE") if done else UITheme.COLOR_PARCHMENT)
		row.add_child(lbl)

		var pill := Label.new()
		pill.text = glyph
		pill.add_theme_font_size_override("font_size", 12)
		pill.add_theme_color_override("font_color", UITheme.COLOR_CYAN if not done else UITheme.COLOR_TEXT_SECONDARY)
		row.add_child(pill)

		_steps_vbox.add_child(row)


func show_preview_snapshot(stage_idx: int = 0) -> void:
	_preview_mode = true
	visible = true
	if _tutorial_system == null:
		var temp_sys := TutorialModeSystem.new()
		temp_sys.name = "PreviewTutorialSystem"
		add_child(temp_sys)
		temp_sys.start_tutorial(true)
		bind_tutorial_system(temp_sys)

	var clamped: int = clampi(stage_idx, 0, TutorialModeSystem.NUM_PLAYABLE_STAGES - 1)
	if clamped == 0:
		_tutorial_system.record_look_delta(30.0)
		_tutorial_system.record_movement("forward")
	else:
		# Advance cleanly to the requested preview stage by completing prior stages
		for s in range(clamped):
			_complete_stage_for_preview(s)
		if clamped == 2:
			_tutorial_system.record_weapon_equipped()
			_tutorial_system.record_melee_hit()
			_tutorial_system.record_melee_hit()
	if _banner_panel != null and _banner_lbl != null:
		_banner_lbl.text = "BARRIER %d UNLOCKED — ADVANCE THROUGH GATE" % maxi(1, clamped)
		_banner_panel.visible = (clamped > 0)
	refresh()


func _complete_stage_for_preview(s: int) -> void:
	match s:
		0:
			_tutorial_system.record_look_delta(30.0)
			_tutorial_system.record_movement("forward")
			_tutorial_system.record_movement("back")
			_tutorial_system.record_movement("strafe")
		1:
			_tutorial_system.record_sprint()
			_tutorial_system.record_jump_vault()
			_tutorial_system.record_dodge_roll()
		2:
			_tutorial_system.record_weapon_equipped()
			_tutorial_system.record_melee_hit()
			_tutorial_system.record_melee_hit()
			_tutorial_system.record_melee_hit()
			_tutorial_system.record_ranged_target_hit()
			_tutorial_system.record_timed_parry()
		3:
			_tutorial_system.record_grapple_hook()
			_tutorial_system.record_active_skill_cast()


func _format_glyph(action_id: String) -> String:
	if _glyph_helper != null and _glyph_helper.has_method("format_action"):
		return String(_glyph_helper.call("format_action", action_id))
	match action_id:
		"look": return "[Mouse]"
		"move": return "[WASD / Arrows]"
		"sprint": return "[Shift]"
		"jump": return "[Space]"
		"dodge": return "[Ctrl]"
		"attack": return "[LMB]"
		"aim": return "[RMB]"
		"parry": return "[F]"
		"grapple": return "[G]"
		"skill_1": return "[Z]/[5]"
		"interact": return "[E]"
		"workshop": return "[I]"
	return "[%s]" % action_id.to_upper()
