class_name CoreLoopHUD
extends PanelContainer

var title_label: Label
var objective_label: Label
var hint_label: Label
var progress_bar: ProgressBar
var upgrade_box: VBoxContainer
var target_label: Label

func setup(core_loop: CoreLoopSystem) -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 18.0
	offset_top = 90.0
	offset_right = 430.0
	offset_bottom = 340.0
	visible = false

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var header := Label.new()
	header.text = "FIRST 30-MINUTE CORE LOOP"
	header.add_theme_font_size_override("font_size", 13)
	root.add_child(header)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 18)
	root.add_child(title_label)

	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(objective_label)

	hint_label = Label.new()
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.modulate = Color(0.78, 0.84, 0.90)
	root.add_child(hint_label)

	target_label = Label.new()
	target_label.add_theme_font_size_override("font_size", 12)
	root.add_child(target_label)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 1.0
	progress_bar.show_percentage = true
	root.add_child(progress_bar)

	upgrade_box = VBoxContainer.new()
	upgrade_box.visible = false
	root.add_child(upgrade_box)

	var choices := [
		{"key": "vanguard", "label": "Vanguard — Combat Stance"},
		{"key": "grapple", "label": "Grapple — Tether Mastery"},
		{"key": "arcane", "label": "Arcane — Spirit Conduit"}
	]
	for choice in choices:
		var button := Button.new()
		button.text = String(choice["label"])
		var key := String(choice["key"])
		button.pressed.connect(func():
			var result := core_loop.choose_upgrade(key)
			if not bool(result.get("ok", false)):
				core_loop.player.status_message.emit(String(result.get("message", "Upgrade unavailable.")))
		)
		upgrade_box.add_child(button)

	core_loop.state_changed.connect(_on_state_changed)
	core_loop.upgrade_options_available.connect(func():
		upgrade_box.visible = true
	)
	core_loop.loop_completed.connect(func():
		upgrade_box.visible = false
		visible = false
	)

func _on_state_changed(_stage: int, title: String, objective: String, hint: String, progress: float, target: String) -> void:
	visible = true
	title_label.text = title
	objective_label.text = objective
	hint_label.text = hint
	progress_bar.value = progress
	target_label.text = "Target: %s" % target if not target.is_empty() else ""
	if _stage != CoreLoopSystem.Stage.UPGRADE:
		upgrade_box.visible = false
