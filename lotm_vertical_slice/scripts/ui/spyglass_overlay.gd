class_name SpyglassOverlay
extends Control

## Victorian-occult Arcane Spyglass HUD overlay.
## Displays a sleek, non-overlapping live stat card anchored to the upper-right
## plus a minimal brass optical reticle drawn cleanly via _draw().
## Fully mouse-transparent (MOUSE_FILTER_IGNORE) so it never blocks aiming or clicks.

var inspector: Node = null
var overlay_active: bool = false
var last_info: Dictionary = {}

var _card: PanelContainer = null
var _kind_badge: Label = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _hp_bar: ProgressBar = null
var _hp_label: Label = null
var _secondary_bar: ProgressBar = null
var _secondary_label: Label = null
var _taming_box: VBoxContainer = null
var _taming_method_label: Label = null
var _taming_hint_label: Label = null
var _stats_label: Label = null
var _weakness_label: Label = null
var _drops_label: Label = null
var _traits_label: Label = null
var _shiny_label: Label = null
var _swatch_row: HBoxContainer = null
var _idle_pill: PanelContainer = null
var _idle_label: Label = null


func _init() -> void:
	name = "SpyglassOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	# Non-overlapping stat card anchored on the right side (below top-right minimap space)
	_card = PanelContainer.new()
	_card.name = "SpyglassStatCard"
	_card.anchor_left = 1.0
	_card.anchor_right = 1.0
	_card.anchor_top = 0.0
	_card.anchor_bottom = 0.0
	_card.offset_left = -336.0
	_card.offset_right = -20.0
	_card.offset_top = 152.0
	_card.offset_bottom = 420.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.08, 0.11, 0.90)
	card_style.border_color = TarosUITheme.COLOR_BRASS
	card_style.set_border_width_all(1)
	card_style.border_width_top = 2
	card_style.set_corner_radius_all(TarosUITheme.RADIUS_MD)
	card_style.content_margin_left = 14
	card_style.content_margin_right = 14
	card_style.content_margin_top = 10
	card_style.content_margin_bottom = 12
	card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	card_style.shadow_size = 10
	_card.add_theme_stylebox_override("panel", card_style)
	add_child(_card)

	var root_v := VBoxContainer.new()
	root_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_theme_constant_override("separation", 5)
	_card.add_child(root_v)

	# Top row: Kind badge
	_kind_badge = _make_label("", 10, TarosUITheme.COLOR_BRASS_BRIGHT, true)
	root_v.add_child(_kind_badge)

	# Title & subtitle
	_title_label = _make_label("Target", 16, TarosUITheme.COLOR_PARCHMENT, true)
	TarosUITheme.apply_display_font(_title_label, 16, TarosUITheme.COLOR_PARCHMENT)
	root_v.add_child(_title_label)

	_subtitle_label = _make_label("", 11, TarosUITheme.COLOR_TEXT_SECONDARY)
	root_v.add_child(_subtitle_label)

	# Primary bar (HP / Durability / Incubation)
	_hp_label = _make_label("", 11, TarosUITheme.COLOR_PARCHMENT, true)
	root_v.add_child(_hp_label)
	_hp_bar = _make_progress_bar(TarosUITheme.COLOR_CRIMSON_BRIGHT)
	root_v.add_child(_hp_bar)

	# Secondary bar (Torpor / Tame % / Shield)
	_secondary_label = _make_label("", 11, TarosUITheme.COLOR_CYAN, true)
	root_v.add_child(_secondary_label)
	_secondary_bar = _make_progress_bar(TarosUITheme.COLOR_VIOLET)
	root_v.add_child(_secondary_bar)

	# Taming method block
	_taming_box = VBoxContainer.new()
	_taming_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_taming_box.add_theme_constant_override("separation", 2)
	root_v.add_child(_taming_box)

	_taming_method_label = _make_label("", 11, TarosUITheme.COLOR_BRASS_BRIGHT, true)
	_taming_box.add_child(_taming_method_label)
	_taming_hint_label = _make_label("", 10, TarosUITheme.COLOR_TEXT_SECONDARY)
	_taming_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_taming_box.add_child(_taming_hint_label)

	# Details
	_stats_label = _make_label("", 11, TarosUITheme.COLOR_PARCHMENT)
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_stats_label)

	_weakness_label = _make_label("", 11, TarosUITheme.COLOR_CYAN)
	root_v.add_child(_weakness_label)

	_drops_label = _make_label("", 10, TarosUITheme.COLOR_TEXT_SECONDARY)
	_drops_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_drops_label)

	_traits_label = _make_label("", 10, TarosUITheme.COLOR_EMERALD, true)
	_traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_traits_label)

	_shiny_label = _make_label("", 11, TarosUITheme.COLOR_BRASS_BRIGHT, true)
	_shiny_label.visible = false
	root_v.add_child(_shiny_label)

	_swatch_row = HBoxContainer.new()
	_swatch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch_row.add_theme_constant_override("separation", 6)
	_swatch_row.visible = false
	root_v.add_child(_swatch_row)

	# Subtle bottom-center indicator pill when spyglass is active
	_idle_pill = PanelContainer.new()
	_idle_pill.name = "SpyglassActivePill"
	_idle_pill.anchor_left = 0.5
	_idle_pill.anchor_right = 0.5
	_idle_pill.anchor_top = 1.0
	_idle_pill.anchor_bottom = 1.0
	_idle_pill.offset_left = -168.0
	_idle_pill.offset_right = 168.0
	_idle_pill.offset_top = -114.0
	_idle_pill.offset_bottom = -86.0
	_idle_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.07, 0.08, 0.11, 0.80)
	pill_style.border_color = TarosUITheme.COLOR_BRASS
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(TarosUITheme.RADIUS_PILL)
	pill_style.content_margin_left = 12
	pill_style.content_margin_right = 12
	pill_style.content_margin_top = 4
	pill_style.content_margin_bottom = 4
	_idle_pill.add_theme_stylebox_override("panel", pill_style)
	add_child(_idle_pill)

	_idle_label = _make_label("Arcane Spyglass Active  •  [F4 / .] Close", 11, TarosUITheme.COLOR_BRASS_BRIGHT, true)
	_idle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_idle_pill.add_child(_idle_label)


func _draw() -> void:
	if not overlay_active:
		return
	var center := size * 0.5
	var ring_col := Color(TarosUITheme.COLOR_BRASS_BRIGHT.r, TarosUITheme.COLOR_BRASS_BRIGHT.g, TarosUITheme.COLOR_BRASS_BRIGHT.b, 0.72)
	var soft_col := Color(TarosUITheme.COLOR_BRASS.r, TarosUITheme.COLOR_BRASS.g, TarosUITheme.COLOR_BRASS.b, 0.28)
	# Crisp optical lens ring + cardinal ticks (subtle Victorian spyglass aesthetic)
	draw_arc(center, 22.0, 0.0, TAU, 48, ring_col, 1.5, true)
	draw_arc(center, 86.0, 0.0, TAU, 64, soft_col, 1.0, true)
	draw_circle(center, 2.0, ring_col)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + dir * 26.0, center + dir * 38.0, ring_col, 1.5, true)


func bind_inspector(target_inspector: Node) -> void:
	if inspector != null and is_instance_valid(inspector):
		if inspector.is_connected("toggled", Callable(self, "set_overlay_active")):
			inspector.disconnect("toggled", Callable(self, "set_overlay_active"))
		if inspector.is_connected("target_inspected", Callable(self, "update_from_info")):
			inspector.disconnect("target_inspected", Callable(self, "update_from_info"))
		if inspector.is_connected("target_cleared", Callable(self, "clear_card")):
			inspector.disconnect("target_cleared", Callable(self, "clear_card"))
	inspector = target_inspector
	if inspector != null:
		inspector.connect("toggled", Callable(self, "set_overlay_active"))
		inspector.connect("target_inspected", Callable(self, "update_from_info"))
		inspector.connect("target_cleared", Callable(self, "clear_card"))
		set_overlay_active(bool(inspector.get("is_active")))


func set_overlay_active(active: bool) -> void:
	overlay_active = active
	visible = active
	if not active:
		clear_card()
	queue_redraw()


func clear_card() -> void:
	last_info = {}
	if _card != null:
		_card.visible = false


func update_from_info(info: Dictionary) -> void:
	if info.is_empty():
		clear_card()
		return
	last_info = info.duplicate(true)
	if _card == null:
		return
	_card.visible = true
	var kind := String(info.get("kind", "generic")).to_lower()
	_reset_optional_rows()

	match kind:
		"creature":
			_render_creature(info)
		"egg":
			_render_egg(info)
		"soul_orb":
			_render_soul_orb(info)
		"boat":
			_render_boat(info)
		"workstation", "shelter":
			_render_structure(info, kind)
		"ore_vein":
			_render_ore_vein(info)
		_:
			_render_generic(info)


func get_displayed_summary() -> Dictionary:
	return {
		"visible": visible,
		"card_visible": _card.visible if _card != null else false,
		"kind_badge": _kind_badge.text if _kind_badge != null else "",
		"title": _title_label.text if _title_label != null else "",
		"subtitle": _subtitle_label.text if _subtitle_label != null else "",
		"hp_text": _hp_label.text if _hp_label != null else "",
		"secondary_text": _secondary_label.text if _secondary_label != null else "",
		"taming_method": _taming_method_label.text if _taming_method_label != null else "",
		"stats_text": _stats_label.text if _stats_label != null else "",
		"weakness_text": _weakness_label.text if _weakness_label != null else "",
		"drops_text": _drops_label.text if _drops_label != null else "",
		"traits_text": _traits_label.text if _traits_label != null else "",
		"shiny_text": _shiny_label.text if _shiny_label != null else "",
		"color_swatch_count": _swatch_row.get_child_count() if _swatch_row != null else 0,
	}


func _reset_optional_rows() -> void:
	_hp_label.visible = false
	_hp_bar.visible = false
	_secondary_label.visible = false
	_secondary_bar.visible = false
	_taming_box.visible = false
	_stats_label.visible = false
	_weakness_label.visible = false
	_drops_label.visible = false
	_traits_label.visible = false
	if _shiny_label != null:
		_shiny_label.visible = false
		_shiny_label.text = ""
	if _swatch_row != null:
		_swatch_row.visible = false
		for ch in _swatch_row.get_children():
			ch.queue_free()


func _render_creature(info: Dictionary) -> void:
	var is_boss := bool(info.get("is_boss", false))
	var is_tamed := bool(info.get("is_tamed", false))
	var arch := String(info.get("archetype", "Creature"))
	var badge := "CREATURE • %s" % arch.to_upper()
	if is_boss:
		badge = "BOSS • PHASE %d • %s" % [maxi(1, int(info.get("boss_phase", 1))), arch.to_upper()]
	elif is_tamed:
		badge = "TAMED ALLY • %s" % arch.to_upper()
	_kind_badge.text = badge
	_title_label.text = "%s  Lv.%d" % [String(info.get("name", "Creature")), int(info.get("level", 1))]
	_subtitle_label.text = "%s  •  %s  •  %s" % [
		String(info.get("creature_class", "Beast")),
		String(info.get("tier", "Small")),
		String(info.get("temperament", "Neutral")),
	]

	var hp_val := float(info.get("hp", 0.0))
	var max_hp_val := maxf(1.0, float(info.get("max_hp", 1.0)))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "HP  %.0f / %.0f" % [hp_val, max_hp_val]
	_hp_bar.max_value = max_hp_val
	_hp_bar.value = clampf(hp_val, 0.0, max_hp_val)
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_EMERALD if is_tamed else TarosUITheme.COLOR_CRIMSON_BRIGHT)

	var torpor_pct := float(info.get("torpor_pct", 0.0))
	var tame_pct := float(info.get("tame_pct", torpor_pct))
	_secondary_label.visible = true
	_secondary_bar.visible = true
	_secondary_bar.max_value = 100.0
	_secondary_bar.value = clampf(tame_pct if is_tamed else torpor_pct, 0.0, 100.0)
	_secondary_label.text = "Tamed  100%" if is_tamed else "Torpor / Tame  %.0f%%" % torpor_pct
	_set_bar_color(_secondary_bar, TarosUITheme.COLOR_VIOLET)

	_taming_box.visible = true
	_taming_method_label.text = "Taming: %s" % String(info.get("taming_method_label", "Torpor Knockout"))
	_taming_hint_label.text = String(info.get("taming_hint", ""))

	var sp: Dictionary = info.get("stat_points", {}) as Dictionary
	if not sp.is_empty():
		_stats_label.visible = true
		_stats_label.text = "Stats  VIT %d  •  ATK %d  •  DEF %d  •  SPD %d" % [
			int(sp.get("hp", 0)),
			int(sp.get("atk", 0)),
			int(sp.get("def", 0)),
			int(sp.get("spd", 0)),
		]

	var weak := String(info.get("elemental_weakness", ""))
	if not weak.is_empty():
		_weakness_label.visible = true
		_weakness_label.text = "Weakness: %s" % weak

	var drops: Array = info.get("drops", []) as Array
	if not drops.is_empty():
		_drops_label.visible = true
		_drops_label.text = "Drops: %s" % _join_array(drops, ", ")

	var traits: Array = info.get("traits", []) as Array
	if not traits.is_empty():
		_traits_label.visible = true
		_traits_label.text = "Traits: %s" % _join_array(traits, " • ")

	if bool(info.get("is_shiny", false)) and _shiny_label != null:
		var svar := String(info.get("shiny_variant", "Radiant"))
		if svar.is_empty():
			svar = "Radiant"
		_shiny_label.visible = true
		_shiny_label.text = "★ SHINY! %s  (+25%% Buff • Rare Drops)" % svar

	var cregions: Dictionary = info.get("color_regions", {}) as Dictionary
	if not cregions.is_empty() and _swatch_row != null:
		_swatch_row.visible = true
		for ch in _swatch_row.get_children():
			_swatch_row.remove_child(ch)
			ch.queue_free()
		for rkey in ["primary", "secondary", "accent"]:
			if not cregions.has(rkey):
				continue
			var cval: Variant = cregions[rkey]
			var swatch_col: Color = cval if cval is Color else Color.from_string(String(cval), TarosUITheme.COLOR_BRASS)
			var chip := ColorRect.new()
			chip.color = swatch_col
			chip.custom_minimum_size = Vector2(22.0, 12.0)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_swatch_row.add_child(chip)


func _render_egg(info: Dictionary) -> void:
	_kind_badge.text = "BREEDING • EGG"
	var sp := String(info.get("species_name", "Creature")).replace("_", " ")
	_title_label.text = String(info.get("name", "%s Egg" % sp))
	_subtitle_label.text = "Parent Species: %s" % String(info.get("parent_species", sp))

	var pct := clampf(float(info.get("incubation_pct", 0.0)), 0.0, 100.0)
	var ready := bool(info.get("ready", pct >= 100.0))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "Incubation: %.0f%%  %s" % [pct, "(READY)" if ready else "(%.0fs left)" % float(info.get("incubation_remaining", 0.0))]
	_hp_bar.max_value = 100.0
	_hp_bar.value = pct
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_EMERALD if ready else TarosUITheme.COLOR_BRASS_BRIGHT)

	var istats: Dictionary = info.get("inherited_stats", {}) as Dictionary
	if not istats.is_empty():
		_stats_label.visible = true
		_stats_label.text = "Inherited  VIT %d  •  ATK %d  •  DEF %d  •  SPD %d" % [
			int(istats.get("hp", 0)),
			int(istats.get("atk", 0)),
			int(istats.get("def", 0)),
			int(istats.get("spd", 0)),
		]

	var traits: Array = info.get("traits", []) as Array
	var mutated := bool(info.get("mutation", false))
	var badge_parts: Array[String] = []
	if mutated:
		badge_parts.append("MUTATED")
	for t in traits:
		badge_parts.append(String(t))
	if not badge_parts.is_empty():
		_traits_label.visible = true
		_traits_label.text = "Traits: %s" % _join_array(badge_parts, " • ")


func _render_soul_orb(info: Dictionary) -> void:
	_kind_badge.text = "TAROS SOUL ORB • %s" % String(info.get("location", "carried")).to_upper()
	_title_label.text = "%s  Lv.%d" % [String(info.get("name", "Soul Orb")), int(info.get("level", 1))]
	_subtitle_label.text = "%s  •  Cryo-Sickness: 0s (Ready)" % String(info.get("species_name", "")).replace("_", " ")

	var hp_val := float(info.get("hp", 0.0))
	var max_hp_val := maxf(1.0, float(info.get("max_hp", 1.0)))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "HP  %.0f / %.0f" % [hp_val, max_hp_val]
	_hp_bar.max_value = max_hp_val
	_hp_bar.value = clampf(hp_val, 0.0, max_hp_val)
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_EMERALD)

	var sp: Dictionary = info.get("stat_points", {}) as Dictionary
	if not sp.is_empty():
		_stats_label.visible = true
		_stats_label.text = "Stats  VIT %d  •  ATK %d  •  DEF %d  •  SPD %d" % [
			int(sp.get("hp", 0)),
			int(sp.get("atk", 0)),
			int(sp.get("def", 0)),
			int(sp.get("spd", 0)),
		]

	var traits: Array = info.get("traits", []) as Array
	if not traits.is_empty():
		_traits_label.visible = true
		_traits_label.text = "Traits: %s" % _join_array(traits, " • ")


func _render_boat(info: Dictionary) -> void:
	_kind_badge.text = "VESSEL • %s" % String(info.get("tier", "Skiff")).to_upper()
	_title_label.text = String(info.get("name", "Vessel"))
	var lock_txt := "PIN Locked" if bool(info.get("is_locked", false)) else "Unlocked"
	_subtitle_label.text = "Owner: %s  •  %s" % [String(info.get("owner", "Harbor Fleet")), lock_txt]

	var hp_val := float(info.get("hp", 100.0))
	var max_hp_val := maxf(1.0, float(info.get("max_hp", 100.0)))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "Hull HP  %.0f / %.0f" % [hp_val, max_hp_val]
	_hp_bar.max_value = max_hp_val
	_hp_bar.value = clampf(hp_val, 0.0, max_hp_val)
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_CYAN)

	_stats_label.visible = true
	_stats_label.text = "%s\nCargo Items: %d" % [String(info.get("upgrades_summary", "")), int(info.get("storage_count", 0))]


func _render_structure(info: Dictionary, kind: String) -> void:
	_kind_badge.text = "%s • %s" % [kind.to_upper(), String(info.get("tier", "Tier I")).to_upper()]
	_title_label.text = String(info.get("name", kind.capitalize()))
	var lock_txt := "PIN Locked" if bool(info.get("is_locked", false)) else "Unlocked"
	_subtitle_label.text = "Owner: %s  •  %s" % [String(info.get("owner", "Player")), lock_txt]

	var dur := float(info.get("durability", 100.0))
	var max_dur := maxf(1.0, float(info.get("max_durability", 100.0)))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "Durability  %.0f / %.0f" % [dur, max_dur]
	_hp_bar.max_value = max_dur
	_hp_bar.value = clampf(dur, 0.0, max_dur)
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_BRASS)

	_stats_label.visible = true
	var auto_txt := "  •  Auto-Door: ON" if bool(info.get("auto_open", false)) else ""
	_stats_label.text = "Storage Items: %d%s" % [int(info.get("storage_count", 0)), auto_txt]


func _render_ore_vein(info: Dictionary) -> void:
	_kind_badge.text = "HARVESTABLE • %s" % String(info.get("tier", "Common")).to_upper()
	_title_label.text = String(info.get("name", "Ore Vein"))
	_subtitle_label.text = "Yield: %s" % String(info.get("yield_text", "2–5× Ore"))

	var dur := float(info.get("durability", 100.0))
	var max_dur := maxf(1.0, float(info.get("max_durability", 100.0)))
	_hp_label.visible = true
	_hp_bar.visible = true
	_hp_label.text = "Integrity  %.0f / %.0f" % [dur, max_dur]
	_hp_bar.max_value = max_dur
	_hp_bar.value = clampf(dur, 0.0, max_dur)
	_set_bar_color(_hp_bar, TarosUITheme.COLOR_EMERALD)

	_stats_label.visible = true
	_stats_label.text = "Profession: %s  •  +%d XP / harvest" % [
		String(info.get("profession", "Mining")),
		int(info.get("xp_hint", 18)),
	]


func _render_generic(info: Dictionary) -> void:
	_kind_badge.text = "INSPECT"
	_title_label.text = String(info.get("name", "Object"))
	_subtitle_label.text = String(info.get("description", ""))


func _make_label(txt: String, font_size: int, col: Color, bold: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	var font_res: Font = TarosUITheme.get_bold_font() if bold else TarosUITheme.get_body_font()
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	return lbl


func _make_progress_bar(fill_col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0.0, 7.0)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.16, 0.22, 0.95)
	bg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	_set_bar_color(pb, fill_col)
	return pb


func _set_bar_color(pb: ProgressBar, fill_col: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fill)


func _join_array(arr: Array, sep: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for item in arr:
		parts.append(String(item))
	return sep.join(parts)
