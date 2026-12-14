class_name CoreLoopHUD
extends PanelContainer

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

var header_label: Label
var title_label: Label
var objective_label: Label
var hint_label: Label
var progress_bar: ProgressBar
var step_fraction_label: Label
var upgrade_box: VBoxContainer
var target_label: Label
var _upgrade_buttons: Array[Button] = []
var _high_contrast: bool = false
var _current_stage: int = CoreLoopSystem.Stage.AWAKEN
var _pulse_time: float = 0.0

func setup(core_loop: CoreLoopSystem, high_contrast: bool = false) -> void:
	_high_contrast = high_contrast
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 16.0
	offset_top = 96.0
	offset_right = 428.0
	offset_bottom = 356.0
	visible = false

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	header_label = Label.new()
	header_label.text = "FIRST 30-MINUTE CORE LOOP"
	header_label.add_theme_font_size_override("font_size", 12)
	root.add_child(header_label)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(title_label)

	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 14)
	root.add_child(objective_label)

	hint_label = Label.new()
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size", 13)
	root.add_child(hint_label)

	target_label = Label.new()
	target_label.add_theme_font_size_override("font_size", 12)
	root.add_child(target_label)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 8)
	root.add_child(progress_row)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 1.0
	progress_bar.show_percentage = true
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.custom_minimum_size = Vector2(0.0, 20.0)
	progress_row.add_child(progress_bar)

	step_fraction_label = Label.new()
	step_fraction_label.text = "1 / %d" % CoreLoopSystem.STAGES.size()
	step_fraction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	step_fraction_label.add_theme_font_size_override("font_size", 12)
	progress_row.add_child(step_fraction_label)

	upgrade_box = VBoxContainer.new()
	upgrade_box.add_theme_constant_override("separation", 6)
	upgrade_box.visible = false
	root.add_child(upgrade_box)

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
			var result: Dictionary = core_loop.choose_upgrade(key)
			if not bool(result.get("ok", false)) and core_loop.player != null:
				core_loop.player.status_message.emit(String(result.get("message", "Upgrade unavailable.")))
		)
		upgrade_box.add_child(button)
		_upgrade_buttons.append(button)

	apply_theme_tokens(high_contrast)

	core_loop.state_changed.connect(_on_state_changed)
	core_loop.upgrade_options_available.connect(func():
		upgrade_box.visible = true
	)
	core_loop.loop_completed.connect(func():
		upgrade_box.visible = false
		visible = false
	)

func apply_theme_tokens(high_contrast: bool = false) -> void:
	_high_contrast = high_contrast
	UITheme.style_panel(self, false, UITheme.COLOR_BRASS, high_contrast, 14, 12)
	if header_label != null:
		header_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if high_contrast else UITheme.COLOR_BRASS)
	if title_label != null:
		title_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	if objective_label != null:
		objective_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	if hint_label != null:
		hint_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if high_contrast else UITheme.COLOR_TEXT_SECONDARY)
	if target_label != null:
		target_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	if step_fraction_label != null:
		step_fraction_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if high_contrast else UITheme.COLOR_PARCHMENT)
	if progress_bar != null:
		UITheme.style_progress_bar(progress_bar, UITheme.COLOR_VIOLET, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, high_contrast)
	for btn: Button in _upgrade_buttons:
		var variant: String = String(btn.get_meta("variant", "secondary"))
		UITheme.style_button(btn, variant, high_contrast)

func _process(delta: float) -> void:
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
	progress_bar.value = progress
	if step_fraction_label != null:
		var total_steps: int = CoreLoopSystem.STAGES.size()
		var cur_step: int = clampi(stage + 1, 1, total_steps)
		step_fraction_label.text = "%d / %d" % [cur_step, total_steps]
	target_label.text = "Target: %s" % target if not target.is_empty() else ""
	if stage != CoreLoopSystem.Stage.UPGRADE:
		upgrade_box.visible = false
		var sb: StyleBoxFlat = get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = UITheme.COLOR_BRASS_BRIGHT if _high_contrast else UITheme.COLOR_BRASS
			sb.set_border_width_all(2 if _high_contrast else 1)

