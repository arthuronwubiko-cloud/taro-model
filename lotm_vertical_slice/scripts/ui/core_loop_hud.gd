class_name CoreLoopHUD
extends PanelContainer

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

signal collapsed_changed(is_collapsed: bool)

var header_label: Label
var title_label: Label
var objective_label: Label
var hint_label: Label
var progress_bar: ProgressBar
var step_fraction_label: Label
var upgrade_box: VBoxContainer
var target_label: Label
var _collapse_btn: Button
var _body_box: VBoxContainer
var _header_icon: TextureRect
var _collapsed: bool = false
var _upgrade_buttons: Array[Button] = []
var _high_contrast: bool = false
var _current_stage: int = CoreLoopSystem.Stage.AWAKEN
var _core_loop_ref: CoreLoopSystem = null
var tutorial_system: Node = null
var _pulse_time: float = 0.0


func setup(core_loop: CoreLoopSystem, high_contrast: bool = false) -> void:
	_high_contrast = high_contrast
	_core_loop_ref = core_loop
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 14.0
	offset_top = 112.0
	offset_right = 282.0
	offset_bottom = 228.0
	custom_minimum_size = Vector2(268.0, 0.0)
	visible = false

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 2)
	add_child(root)

	_build_header(root)
	_build_body(root, core_loop)
	apply_theme_tokens(high_contrast)

	if core_loop != null:
		core_loop.state_changed.connect(_on_state_changed)
		core_loop.upgrade_options_available.connect(func():
			upgrade_box.visible = true
			if _collapsed:
				set_collapsed(false)
		)
		core_loop.loop_completed.connect(func():
			upgrade_box.visible = false
			visible = false
		)


func _build_header(root: VBoxContainer) -> void:
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 5)
	root.add_child(header_row)

	_header_icon = UITheme.make_icon_rect("menuList", 13.0, UITheme.COLOR_BRASS_BRIGHT)
	header_row.add_child(_header_icon)

	header_label = Label.new()
	header_label.text = "QUEST"
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_label.clip_text = true
	UITheme.apply_display_font(header_label, 11, UITheme.COLOR_BRASS_BRIGHT)
	header_row.add_child(header_label)

	step_fraction_label = Label.new()
	step_fraction_label.text = "1 / %d" % CoreLoopSystem.STAGES.size()
	step_fraction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	step_fraction_label.add_theme_font_size_override("font_size", 10)
	UITheme.apply_hud_shadow(step_fraction_label)
	header_row.add_child(step_fraction_label)

	_collapse_btn = Button.new()
	_collapse_btn.text = "▾"
	_collapse_btn.tooltip_text = "Collapse / Expand Quest Tracker"
	_collapse_btn.custom_minimum_size = Vector2(22.0, 18.0)
	_collapse_btn.set_meta("compact_toggle", true)
	_collapse_btn.add_theme_font_size_override("font_size", 10)
	_collapse_btn.pressed.connect(toggle_collapsed)
	header_row.add_child(_collapse_btn)


func _build_body(root: VBoxContainer, core_loop: CoreLoopSystem) -> void:
	_body_box = VBoxContainer.new()
	_body_box.add_theme_constant_override("separation", 2)
	root.add_child(_body_box)

	title_label = Label.new()
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.max_lines_visible = 1
	UITheme.apply_bold_font(title_label, 12, UITheme.COLOR_PARCHMENT)
	UITheme.apply_hud_shadow(title_label)
	_body_box.add_child(title_label)

	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.clip_text = false
	objective_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	objective_label.max_lines_visible = 3
	objective_label.add_theme_font_size_override("font_size", 11)
	UITheme.apply_hud_shadow(objective_label)
	_body_box.add_child(objective_label)

	hint_label = Label.new()
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.clip_text = false
	hint_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	hint_label.max_lines_visible = 2
	hint_label.add_theme_font_size_override("font_size", 10)
	_body_box.add_child(hint_label)

	target_label = Label.new()
	target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	target_label.clip_text = false
	target_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	target_label.max_lines_visible = 2
	target_label.add_theme_font_size_override("font_size", 10)
	target_label.visible = false
	_body_box.add_child(target_label)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 1.0
	progress_bar.show_percentage = false
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.custom_minimum_size = Vector2(0.0, 5.0)
	_body_box.add_child(progress_bar)

	_build_upgrade_choices(core_loop)


func _build_upgrade_choices(core_loop: CoreLoopSystem) -> void:
	upgrade_box = VBoxContainer.new()
	upgrade_box.add_theme_constant_override("separation", 4)
	upgrade_box.visible = false
	_body_box.add_child(upgrade_box)

	_upgrade_buttons.clear()
	var choices: Array[Dictionary] = [
		{"key": "vanguard", "label": "Vanguard — Combat Stance", "variant": "primary"},
		{"key": "grapple", "label": "Grapple — Tether Mastery", "variant": "secondary"},
		{"key": "arcane", "label": "Arcane — Spirit Conduit", "variant": "arcane"}
	]
	for choice: Dictionary in choices:
		var button := Button.new()
		button.text = String(choice["label"])
		button.set_meta("variant", String(choice["variant"]))
		var key: String = String(choice["key"])
		button.pressed.connect(func():
			if core_loop == null:
				return
			var result: Dictionary = core_loop.choose_upgrade(key)
			if not bool(result.get("ok", false)) and core_loop.player != null:
				core_loop.player.status_message.emit(String(result.get("message", "Upgrade unavailable.")))
		)
		upgrade_box.add_child(button)
		_upgrade_buttons.append(button)


func is_collapsed() -> bool:
	return _collapsed


func toggle_collapsed() -> void:
	set_collapsed(not _collapsed)


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if _body_box != null:
		_body_box.visible = not _collapsed
	if _collapse_btn != null:
		_collapse_btn.text = "▸" if _collapsed else "▾"
	var target_h: float = 30.0 if _collapsed else 96.0
	offset_bottom = offset_top + target_h
	collapsed_changed.emit(_collapsed)


func apply_theme_tokens(high_contrast: bool = false) -> void:
	_high_contrast = high_contrast
	UITheme.style_minimal_hud_card(self, UITheme.COLOR_BRASS, high_contrast, 8, 5, UITheme.RADIUS_MD)
	if header_label != null:
		UITheme.apply_display_font(header_label, 11, UITheme.COLOR_BRASS_BRIGHT)
	if title_label != null:
		title_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	if objective_label != null:
		objective_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	if hint_label != null:
		hint_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if high_contrast else UITheme.COLOR_TEXT_SECONDARY)
	if target_label != null:
		target_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	if step_fraction_label != null:
		step_fraction_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if high_contrast else UITheme.COLOR_TEXT_SECONDARY)
	if _collapse_btn != null:
		var cb_norm: StyleBoxFlat = UITheme.make_button_style(UITheme.COLOR_SLATE, UITheme.COLOR_BRASS, 1, UITheme.RADIUS_SM, 4, 1)
		var cb_hov: StyleBoxFlat = UITheme.make_button_style(UITheme.COLOR_ELEVATED, UITheme.COLOR_BRASS_BRIGHT, 1, UITheme.RADIUS_SM, 4, 1)
		_collapse_btn.add_theme_stylebox_override("normal", cb_norm)
		_collapse_btn.add_theme_stylebox_override("hover", cb_hov)
		_collapse_btn.add_theme_stylebox_override("pressed", cb_hov)
		_collapse_btn.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
		_collapse_btn.custom_minimum_size = Vector2(22.0, 18.0)
	if progress_bar != null:
		UITheme.style_progress_bar(progress_bar, UITheme.COLOR_VIOLET, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, high_contrast)
	for btn: Button in _upgrade_buttons:
		var variant: String = String(btn.get_meta("variant", "secondary"))
		UITheme.style_button(btn, variant, high_contrast)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _current_stage != CoreLoopSystem.Stage.UPGRADE or _core_loop_ref == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var choice_key := ""
		match (event as InputEventKey).keycode:
			KEY_1: choice_key = "vanguard"
			KEY_2: choice_key = "grapple"
			KEY_3: choice_key = "arcane"
		if not choice_key.is_empty():
			_core_loop_ref.choose_upgrade(choice_key)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if tutorial_system != null and tutorial_system.has_method("is_active") and bool(tutorial_system.call("is_active")):
		visible = false
		return
	if not visible or _current_stage != CoreLoopSystem.Stage.UPGRADE:
		return
	_pulse_time += delta
	var sb: StyleBoxFlat = get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		var pulse_t: float = 0.5 + 0.5 * sin(_pulse_time * 4.5)
		sb.border_color = UITheme.COLOR_BRASS.lerp(UITheme.COLOR_BRASS_BRIGHT, pulse_t)
		sb.set_border_width_all(2)


func _on_state_changed(stage: int, title: String, objective: String, hint: String, progress: float, target: String) -> void:
	visible = true
	_current_stage = stage
	title_label.text = title
	objective_label.text = objective
	hint_label.text = hint
	hint_label.visible = not hint.is_empty()
	progress_bar.value = progress
	if step_fraction_label != null:
		var total_steps: int = CoreLoopSystem.STAGES.size()
		var cur_step: int = clampi(stage + 1, 1, total_steps)
		step_fraction_label.text = "%d / %d" % [cur_step, total_steps]
	target_label.text = "Target: %s" % target if not target.is_empty() else ""
	target_label.visible = not target.is_empty()
	if stage != CoreLoopSystem.Stage.UPGRADE:
		upgrade_box.visible = false
		var sb: StyleBoxFlat = get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = UITheme.COLOR_BRASS_BRIGHT if _high_contrast else Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.48)
			sb.set_border_width_all(2 if _high_contrast else 1)
