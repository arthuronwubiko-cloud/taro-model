class_name CreatureFinderPanel
extends PanelContainer

## Der Dino Finder-inspired Victorian-occult Creature Scanner panel.
## Scans wild creatures by species, minimum level, and Shiny-only filter,
## displaying distance, cardinal bearing, world coordinates, and a live waypoint beacon hook.
## Hotkey: [F6] (conflict-free — [F5] is bound to camera perspective in player_controller.gd).

signal beacon_selected(beacon_info: Dictionary)
signal beacon_cleared()
signal closed()

const FINDER_HOTKEY: int = KEY_F6

const STANDARD_VARIANT_COLORS: Dictionary = {
	"Solar-Gilded": Color(0.98, 0.80, 0.08),
	"Abyssal-Prism": Color(0.93, 0.28, 0.60),
	"Astral-Flame": Color(0.98, 0.45, 0.09),
	"Frost-Crystal": Color(0.02, 0.71, 0.83),
}

const STANDARD_ROLE_COLORS: Dictionary = {
	"passive": Color("#22C55E"),
	"hostile": Color("#EF4444"),
	"boss": Color("#A855F7"),
	"tamed": Color("#38BDF8"),
}

var world_root: Node = null
var player_node: Node3D = null
var active_beacon: Dictionary = {}
var last_results: Array[Dictionary] = []

var _species_input: LineEdit = null
var _min_level_spin: SpinBox = null
var _shiny_only_check: CheckBox = null
var _status_label: Label = null
var _results_list: VBoxContainer = null


func _init() -> void:
	name = "CreatureFinderPanel"
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -290.0
	offset_right = 290.0
	offset_top = -220.0
	offset_bottom = 220.0
	_build_ui()


func _build_ui() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.08, 0.11, 0.94)
	panel_style.border_color = TarosUITheme.COLOR_BRASS
	panel_style.set_border_width_all(1)
	panel_style.border_width_top = 2
	panel_style.set_corner_radius_all(TarosUITheme.RADIUS_LG)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	add_theme_stylebox_override("panel", panel_style)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)
	var title := Label.new()
	title.text = "Arcane Creature Finder  [F6]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_display_font(title, 16, TarosUITheme.COLOR_BRASS_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(36.0, 32.0)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Filters row
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	root_v.add_child(filters)

	_species_input = LineEdit.new()
	_species_input.placeholder_text = "Filter species (e.g. Raptor, Rex)..."
	_species_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_species_input.text_changed.connect(func(_t: String): refresh_scan())
	filters.add_child(_species_input)

	var lvl_lbl := Label.new()
	lvl_lbl.text = "Min Lv:"
	lvl_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_TEXT_SECONDARY)
	filters.add_child(lvl_lbl)

	_min_level_spin = SpinBox.new()
	_min_level_spin.min_value = 1
	_min_level_spin.max_value = 300
	_min_level_spin.value = 1
	_min_level_spin.value_changed.connect(func(_v: float): refresh_scan())
	filters.add_child(_min_level_spin)

	_shiny_only_check = CheckBox.new()
	_shiny_only_check.text = "Shiny! Only"
	_shiny_only_check.add_theme_color_override("font_color", TarosUITheme.COLOR_BRASS_BRIGHT)
	_shiny_only_check.toggled.connect(func(_on: bool): refresh_scan())
	filters.add_child(_shiny_only_check)

	# Actions & Status
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	root_v.add_child(act_row)

	var scan_btn := Button.new()
	scan_btn.text = "Scan Area"
	scan_btn.pressed.connect(refresh_scan)
	act_row.add_child(scan_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear Beacon"
	clear_btn.pressed.connect(clear_beacon)
	act_row.add_child(clear_btn)

	_status_label = Label.new()
	_status_label.text = "Ready to scan."
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_color_override("font_color", TarosUITheme.COLOR_TEXT_SECONDARY)
	_status_label.add_theme_font_size_override("font_size", 11)
	act_row.add_child(_status_label)

	# Results list
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(scroll)

	_results_list = VBoxContainer.new()
	_results_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_results_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_results_list)


static func compute_bearing_cardinal(from_pos: Vector3, to_pos: Vector3) -> String:
	var dx := to_pos.x - from_pos.x
	var dz := to_pos.z - from_pos.z
	if absf(dx) < 0.01 and absf(dz) < 0.01:
		return "HERE"
	var angle_deg := rad_to_deg(atan2(dx, -dz))
	if angle_deg < 0.0:
		angle_deg += 360.0
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(round(angle_deg / 45.0)) % 8
	return String(dirs[idx])


static func get_marker_color(is_shiny: bool, shiny_variant: String, temperament: String = "Neutral", tier: String = "", is_tamed: bool = false) -> Color:
	if is_shiny:
		if STANDARD_VARIANT_COLORS.has(shiny_variant):
			return STANDARD_VARIANT_COLORS[shiny_variant] as Color
		return STANDARD_VARIANT_COLORS["Solar-Gilded"] as Color
	if is_tamed:
		return STANDARD_ROLE_COLORS["tamed"] as Color
	var tier_l := tier.to_lower()
	var temp_l := temperament.to_lower()
	if tier_l == "boss" or tier_l == "alpha" or temp_l == "alpha":
		return STANDARD_ROLE_COLORS["boss"] as Color
	if temp_l == "passive":
		return STANDARD_ROLE_COLORS["passive"] as Color
	return STANDARD_ROLE_COLORS["hostile"] as Color


func bind_context(p_world_root: Node, p_player: Node3D) -> void:
	world_root = p_world_root
	player_node = p_player


func scan_creatures(creatures: Array, origin: Vector3, species_filter: String = "", min_level: int = 1, shiny_only: bool = false) -> Array[Dictionary]:
	var q := species_filter.strip_edges().to_lower()
	var results: Array[Dictionary] = []
	for c in creatures:
		if c == null or not is_instance_valid(c):
			continue
		var tamed := bool(c.get("is_tamed")) if "is_tamed" in c else false
		if not tamed and "tamed" in c:
			tamed = bool(c.get("tamed"))
		if tamed:
			continue
		var sp: String = String(c.get("species_name")) if "species_name" in c else String(c.name)
		if not q.is_empty() and not sp.to_lower().contains(q) and not sp.replace("_", " ").to_lower().contains(q):
			continue
		var lvl := int(c.get("wild_level")) if "wild_level" in c else 1
		if lvl < min_level:
			continue
		var is_shiny := bool(c.get("is_shiny")) if "is_shiny" in c else false
		if shiny_only and not is_shiny:
			continue
		var shiny_var := String(c.get("shiny_variant")) if "shiny_variant" in c else ""
		var temp := String(c.get("temperament")) if "temperament" in c else "Neutral"
		var tier := String(c.get("tier")) if "tier" in c else ""
		var pos := (c as Node3D).global_position if c is Node3D else Vector3.ZERO
		var dist := origin.distance_to(pos)
		results.append({
			"species_name": sp,
			"name": sp.replace("_", " "),
			"level": lvl,
			"is_shiny": is_shiny,
			"shiny_variant": shiny_var,
			"color": get_marker_color(is_shiny, shiny_var, temp, tier, tamed),
			"position": pos,
			"distance": dist,
			"bearing": compute_bearing_cardinal(origin, pos),
			"coords_text": "(%.0f, %.0f)" % [pos.x, pos.z],
		})
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance", 0.0)) < float(b.get("distance", 0.0))
	)
	last_results = results
	return results


func refresh_scan() -> Array[Dictionary]:
	var creatures: Array = []
	if is_inside_tree() and get_tree() != null:
		creatures = get_tree().get_nodes_in_group("enemies")
	elif world_root != null:
		for ch in world_root.get_children():
			if ch.is_in_group("enemies") or ("species_name" in ch and "max_hp" in ch):
				creatures.append(ch)
	var origin := player_node.global_position if player_node != null and is_instance_valid(player_node) else Vector3.ZERO
	var filter_txt := _species_input.text if _species_input != null else ""
	var min_lvl := int(_min_level_spin.value) if _min_level_spin != null else 1
	var shiny_only := _shiny_only_check.button_pressed if _shiny_only_check != null else false
	var res := scan_creatures(creatures, origin, filter_txt, min_lvl, shiny_only)
	_populate_results(res)
	return res


func select_beacon(entry: Dictionary) -> void:
	active_beacon = entry.duplicate(true)
	beacon_selected.emit(active_beacon.duplicate(true))
	if _status_label != null:
		_status_label.text = "Beacon: %s Lv.%d (%s %.0fm)" % [
			String(entry.get("name", "Target")),
			int(entry.get("level", 1)),
			String(entry.get("bearing", "N")),
			float(entry.get("distance", 0.0)),
		]


func clear_beacon() -> void:
	active_beacon = {}
	beacon_cleared.emit()
	if _status_label != null:
		_status_label.text = "Beacon cleared."


func _populate_results(results: Array[Dictionary]) -> void:
	if _results_list == null:
		return
	for ch in _results_list.get_children():
		ch.queue_free()
	if _status_label != null:
		_status_label.text = "Found %d wild creature(s)" % results.size()
	if results.is_empty():
		var empty := Label.new()
		empty.text = "No matching wild creatures found in range."
		empty.add_theme_color_override("font_color", TarosUITheme.COLOR_TEXT_SECONDARY)
		_results_list.add_child(empty)
		return
	for entry in results.slice(0, 24):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_results_list.add_child(row)

		var row_col: Color = entry.get("color", TarosUITheme.COLOR_PARCHMENT) as Color
		var swatch := ColorRect.new()
		swatch.color = row_col
		swatch.custom_minimum_size = Vector2(10.0, 10.0)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)

		var shiny_tag := "★ " if bool(entry.get("is_shiny", false)) else ""
		var info_lbl := Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.text = "%s%s Lv.%d  •  %.0fm %s  %s" % [
			shiny_tag,
			String(entry.get("name", "Creature")),
			int(entry.get("level", 1)),
			float(entry.get("distance", 0.0)),
			String(entry.get("bearing", "N")),
			String(entry.get("coords_text", "(0, 0)")),
		]
		info_lbl.add_theme_color_override("font_color", row_col)
		info_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(info_lbl)

		var track_btn := Button.new()
		track_btn.text = "Track"
		track_btn.custom_minimum_size = Vector2(64.0, 28.0)
		var captured: Dictionary = entry.duplicate(true)
		track_btn.pressed.connect(func(): select_beacon(captured))
		row.add_child(track_btn)
