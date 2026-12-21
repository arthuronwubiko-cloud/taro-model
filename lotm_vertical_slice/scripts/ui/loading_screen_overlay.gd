class_name LoadingScreenOverlay
extends Control

## Stylized non-blocky Animated Loading Screen for Legends of the Taros.
## Inspired by Minecraft's clear phased world-generation progress & rotating tips,
## rendered in Taros's Victorian-Occult Cinzel/Lato theme with a live astrolabe
## archipelago progress canvas and smooth fade into gameplay.

signal loading_finished

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const PHASES: Array[Dictionary] = [
	{"id": "terrain", "label": "Shaping Archipelago & Terrain", "pct": 0.22},
	{"id": "structures", "label": "Raising Ancient Ruins & Harbors", "pct": 0.44},
	{"id": "ores", "label": "Seeding Ores, Forests & Relics", "pct": 0.68},
	{"id": "life", "label": "Awakening Creatures & Sea Routes", "pct": 0.88},
	{"id": "sync", "label": "Syncing Horizon & Entering World", "pct": 1.0},
]

const GAMEPLAY_TIPS: Array[Dictionary] = [
	{"tag": "SAILING", "text": "Visit the Harbor of Dawn Pier to summon a Skiff, Sloop, or Galleon and chart distant islands."},
	{"tag": "MYSTIC FRUITS", "text": "Mystic Taros Fruits unlock Elemental, Beast-Form, or Arcane skills — but deep ocean water weakens fruit users."},
	{"tag": "BOATS MATTER", "text": "Rain is safe for fruit users, while open sea drains stamina and HP. Always sail across deep water in a sturdy boat."},
	{"tag": "COMBAT", "text": "Time your parry with [F] against enemy windups to break guards and open high-damage counter windows."},
	{"tag": "MINING", "text": "Harvest glowing ore veins with [E] or your pickaxe, then smelt alloys and forge stronger gear in town."},
	{"tag": "EXPLORATION", "text": "Attune ancient Waygates across the archipelago to unlock instant fast travel on your Journey Map [M]."},
	{"tag": "AURAS", "text": "Awaken Armament Aura [H] to harden strikes and challenge Elemental fruit users in battle."},
	{"tag": "CHARACTERS", "text": "Return to the Character Creator anytime before starting a world to swap hero builds, faces, and attire."},
]

var _bg_rect: ColorRect
var _content_box: VBoxContainer
var _title_lbl: Label
var _subtitle_lbl: Label
var _canvas: _ArchipelagoLoaderCanvas
var _phase_lbl: Label
var _pct_lbl: Label
var _progress_bar: ProgressBar
var _tip_panel: PanelContainer
var _tip_tag_lbl: Label
var _tip_body_lbl: Label
var _footer_lbl: Label

var _is_loading: bool = false
var _elapsed: float = 0.0
var _duration: float = 1.45
var _tip_timer: float = 0.0
var _tip_index: int = 0
var _progress: float = 0.0
var _commit_called: bool = false
var _reduced_motion: bool = false
var _on_commit: Callable = Callable()
var _on_complete: Callable = Callable()
var _fade_tween: Tween = null


func _init() -> void:
	name = "LoadingScreenOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.055, 0.065, 0.09, 0.98)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560.0, 0.0)
	UITheme.style_panel(card, true, UITheme.COLOR_BRASS, false, 28, 24)
	center.add_child(card)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	card.add_child(_content_box)

	var kicker := Label.new()
	kicker.text = "ENTERING THE FIFTH EPOCH"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", UITheme.COLOR_BRASS)
	_content_box.add_child(kicker)

	_title_lbl = Label.new()
	_title_lbl.text = "GENERATING WORLD"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_display_font(_title_lbl, 22, UITheme.COLOR_BRASS_BRIGHT)
	_content_box.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "Balanced Taros Realm · Survival · Seed 20261209"
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_font_size_override("font_size", 12)
	_subtitle_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_content_box.add_child(_subtitle_lbl)

	var canvas_wrap := CenterContainer.new()
	canvas_wrap.custom_minimum_size = Vector2(0.0, 176.0)
	_canvas = _ArchipelagoLoaderCanvas.new()
	_canvas.custom_minimum_size = Vector2(168.0, 168.0)
	canvas_wrap.add_child(_canvas)
	_content_box.add_child(canvas_wrap)

	var phase_row := HBoxContainer.new()
	phase_row.add_theme_constant_override("separation", 8)
	_phase_lbl = Label.new()
	_phase_lbl.text = PHASES[0]["label"]
	_phase_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_bold_font(_phase_lbl, 13, UITheme.COLOR_PARCHMENT)
	phase_row.add_child(_phase_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_lbl.custom_minimum_size = Vector2(48.0, 0.0)
	UITheme.apply_bold_font(_pct_lbl, 13, UITheme.COLOR_BRASS_BRIGHT)
	phase_row.add_child(_pct_lbl)
	_content_box.add_child(phase_row)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, 14.0)
	UITheme.style_progress_bar(_progress_bar, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, false)
	_content_box.add_child(_progress_bar)

	_tip_panel = PanelContainer.new()
	UITheme.style_panel(_tip_panel, false, UITheme.COLOR_BRASS, false, 12, 10)
	var tip_row := HBoxContainer.new()
	tip_row.add_theme_constant_override("separation", 10)

	var tag_pill := PanelContainer.new()
	UITheme.style_pill(tag_pill, UITheme.COLOR_CYAN, UITheme.COLOR_SLATE, false, true, 6)
	_tip_tag_lbl = Label.new()
	_tip_tag_lbl.text = "TIP"
	_tip_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_tag_lbl.custom_minimum_size = Vector2(88.0, 0.0)
	UITheme.apply_bold_font(_tip_tag_lbl, 10, UITheme.COLOR_CYAN)
	tag_pill.add_child(_tip_tag_lbl)
	tip_row.add_child(tag_pill)

	_tip_body_lbl = Label.new()
	_tip_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_body_lbl.add_theme_font_size_override("font_size", 12)
	_tip_body_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	tip_row.add_child(_tip_body_lbl)

	_tip_panel.add_child(tip_row)
	_content_box.add_child(_tip_panel)

	_footer_lbl = Label.new()
	_footer_lbl.text = "Preparing chunk meshes and ocean horizon…"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.add_theme_font_size_override("font_size", 11)
	_footer_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
	_content_box.add_child(_footer_lbl)

	_apply_tip(0)


func begin_loading(config: Dictionary, on_commit: Callable = Callable(), on_complete: Callable = Callable(), reduced_motion: bool = false, instant: bool = false) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
		_fade_tween = null

	var wname: String = String(config.get("world_name", "New Taros Realm")).strip_edges()
	if wname.is_empty():
		wname = "New Taros Realm"
	var preset_lbl: String = String(config.get("preset_label", "Balanced Taros Realm"))
	var mode_lbl: String = String(config.get("game_mode", "Survival"))
	var seed_txt: String = String(config.get("seed_text", str(WorldManager.DEFAULT_WORLD_SEED)))

	_title_lbl.text = wname.to_upper()
	_subtitle_lbl.text = "%s · %s · Seed %s" % [preset_lbl, mode_lbl, seed_txt]
	_reduced_motion = reduced_motion
	_duration = 0.75 if reduced_motion else 1.55
	_elapsed = 0.0
	_tip_timer = 0.0
	_tip_index = randi() % GAMEPLAY_TIPS.size()
	_apply_tip(_tip_index)
	_on_commit = on_commit
	_on_complete = on_complete
	_commit_called = false
	_progress = 0.0
	_update_progress_visual(0.0)

	if instant:
		if _on_commit.is_valid():
			_on_commit.call()
		_commit_called = true
		_update_progress_visual(1.0)
		if _on_complete.is_valid():
			_on_complete.call()
		visible = false
		_is_loading = false
		loading_finished.emit()
		return

	modulate.a = 1.0
	visible = true
	_is_loading = true
	set_process(true)


func show_preview_snapshot(config: Dictionary, pct: float = 0.62, tip_idx: int = 0) -> void:
	## Deterministic helper for Xvfb visual verification & UI previews.
	var wname: String = String(config.get("world_name", "Dawnlight Reach")).strip_edges()
	var preset_lbl: String = String(config.get("preset_label", "Grand Archipelago"))
	var mode_lbl: String = String(config.get("game_mode", "Survival"))
	var seed_txt: String = String(config.get("seed_text", str(WorldManager.DEFAULT_WORLD_SEED)))
	_title_lbl.text = wname.to_upper()
	_subtitle_lbl.text = "%s · %s · Seed %s" % [preset_lbl, mode_lbl, seed_txt]
	_is_loading = false
	set_process(false)
	_apply_tip(tip_idx)
	_update_progress_visual(clampf(pct, 0.0, 1.0))
	if _canvas != null:
		_canvas.anim_time = 1.35
		_canvas.queue_redraw()
	modulate.a = 1.0
	visible = true


func is_loading() -> bool:
	return _is_loading


func _process(delta: float) -> void:
	if not _is_loading:
		return
	_elapsed += delta
	_tip_timer += delta
	if _tip_timer >= 2.6:
		_tip_timer = 0.0
		_tip_index = (_tip_index + 1) % GAMEPLAY_TIPS.size()
		_apply_tip(_tip_index)

	var t: float = clampf(_elapsed / maxf(0.2, _duration), 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - t, 2.2)
	_update_progress_visual(eased)

	if _canvas != null:
		_canvas.anim_time += delta * (0.35 if _reduced_motion else 1.0)
		_canvas.queue_redraw()

	if not _commit_called and t >= 0.30:
		_commit_called = true
		if _on_commit.is_valid():
			_on_commit.call()

	if t >= 1.0:
		_is_loading = false
		set_process(false)
		if _on_complete.is_valid():
			_on_complete.call()
		_fade_out()


func _fade_out() -> void:
	if _reduced_motion or not is_inside_tree():
		visible = false
		modulate.a = 1.0
		loading_finished.emit()
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_callback(func():
		visible = false
		modulate.a = 1.0
		loading_finished.emit()
	)


func _update_progress_visual(p: float) -> void:
	_progress = clampf(p, 0.0, 1.0)
	var pct_int: int = int(round(_progress * 100.0))
	if _progress_bar != null:
		_progress_bar.value = _progress * 100.0
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % pct_int
	var phase_text: String = String(PHASES[0]["label"])
	for ph: Dictionary in PHASES:
		phase_text = String(ph["label"])
		if _progress <= float(ph["pct"]):
			break
	if _phase_lbl != null:
		_phase_lbl.text = phase_text
	if _canvas != null:
		_canvas.progress = _progress
		_canvas.queue_redraw()


func _apply_tip(idx: int) -> void:
	if GAMEPLAY_TIPS.is_empty():
		return
	var entry: Dictionary = GAMEPLAY_TIPS[posmod(idx, GAMEPLAY_TIPS.size())]
	if _tip_tag_lbl != null:
		_tip_tag_lbl.text = String(entry.get("tag", "TIP"))
	if _tip_body_lbl != null:
		_tip_body_lbl.text = String(entry.get("text", ""))


class _ArchipelagoLoaderCanvas extends Control:
	var progress: float = 0.0
	var anim_time: float = 0.0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var max_r: float = minf(size.x, size.y) * 0.45
		if max_r < 12.0:
			return

		var brass := Color("#C89B3C")
		var brass_hi := Color("#E6BC63")
		var cyan := Color("#56C8E8")
		var emerald := Color("#3A9D7A")
		var ocean := Color(0.08, 0.14, 0.22, 0.92)
		var ring_dim := Color(0.78, 0.61, 0.24, 0.28)

		# Deep sea medallion disc
		draw_circle(c, max_r, ocean)
		draw_arc(c, max_r, 0.0, TAU, 64, brass, 2.0, true)
		draw_arc(c, max_r * 0.78, 0.0, TAU, 48, ring_dim, 1.0, true)
		draw_arc(c, max_r * 0.52, 0.0, TAU, 40, ring_dim, 1.0, true)

		# Rotating astrolabe tick ring
		var ticks: int = 24
		for i in range(ticks):
			var ang: float = anim_time * 0.35 + (TAU * float(i) / float(ticks))
			var inner_r: float = max_r * (0.86 if i % 6 == 0 else 0.92)
			var col: Color = brass_hi if i % 6 == 0 else ring_dim
			draw_line(
				c + Vector2(cos(ang), sin(ang)) * inner_r,
				c + Vector2(cos(ang), sin(ang)) * (max_r - 2.0),
				col,
				1.8 if i % 6 == 0 else 1.0,
				true
			)

		# Stylized organic archipelago islands (non-blocky rounded landmasses)
		var islands: Array[Dictionary] = [
			{"off": Vector2(-0.18, -0.06), "rx": 0.22, "ry": 0.15, "t": 0.05},
			{"off": Vector2(0.24, -0.22), "rx": 0.14, "ry": 0.11, "t": 0.24},
			{"off": Vector2(0.22, 0.20), "rx": 0.17, "ry": 0.12, "t": 0.42},
			{"off": Vector2(-0.32, 0.28), "rx": 0.11, "ry": 0.09, "t": 0.58},
			{"off": Vector2(-0.02, -0.38), "rx": 0.10, "ry": 0.08, "t": 0.74},
		]
		for isl: Dictionary in islands:
			var reveal: float = clampf((progress - float(isl["t"])) / 0.18, 0.0, 1.0)
			if reveal <= 0.01:
				continue
			var pos: Vector2 = c + (isl["off"] as Vector2) * max_r
			var rad: float = max_r * float(isl["rx"]) * lerpf(0.5, 1.0, reveal)
			var fill := Color(emerald.r, emerald.g, emerald.b, 0.42 + 0.40 * reveal)
			draw_circle(pos, rad, fill)
			draw_arc(pos, rad * 1.16, 0.0, TAU, 24, Color(cyan.r, cyan.g, cyan.b, 0.35 * reveal), 1.4, true)
			draw_circle(pos, 2.8, Color(brass_hi.r, brass_hi.g, brass_hi.b, reveal))

		# Animated progress sweep arc
		var sweep_end: float = -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0)
		draw_arc(c, max_r * 1.04, -PI * 0.5, sweep_end, 64, brass_hi, 3.0, true)

		# Center compass needle gently turning
		var needle_ang: float = -PI * 0.5 + sin(anim_time * 1.4) * 0.18 + progress * 0.6
		var fwd := Vector2(cos(needle_ang), sin(needle_ang))
		var side := Vector2(-fwd.y, fwd.x)
		var tip: Vector2 = c + fwd * (max_r * 0.36)
		var tail: Vector2 = c - fwd * (max_r * 0.22)
		var left: Vector2 = c - side * 5.0
		var right: Vector2 = c + side * 5.0
		draw_colored_polygon(PackedVector2Array([tip, right, left]), brass_hi)
		draw_colored_polygon(PackedVector2Array([tail, left, right]), Color(0.58, 0.66, 0.78, 0.85))
		draw_circle(c, 3.5, Color("#12141A"))
		draw_arc(c, 3.5, 0.0, TAU, 16, brass_hi, 1.2, true)
