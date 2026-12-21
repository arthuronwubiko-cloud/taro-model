class_name CraftingAndShelterPanel
extends PanelContainer

## ARK-Inspired Crafting, Workstation Internal Storage & Modular Shelter Building UI.
## Styled in Victorian-occult obsidian/brass/parchment via TarosUITheme (Cinzel + Lato).
## ZERO level locks: every recipe is craftable at Level 1+ if materials are present.

signal closed()
signal request_place_carried_station(index: int)
signal request_place_shelter_piece(piece_id: String)
signal request_lift_station(station_uid: String)

const CATEGORIES := [
	{"id": "all", "label": "All"},
	{"id": "workstations", "label": "Workstations"},
	{"id": "shelter", "label": "Shelter"},
	{"id": "job_houses", "label": "Job Houses"},
	{"id": "gear", "label": "Gear"},
	{"id": "ship_parts", "label": "Ship Parts"},
	{"id": "charms", "label": "Charms"},
	{"id": "consumables", "label": "Elixirs"}
]

var job_crafting: JobCraftingSystem = null
var active_station_uid: String = ""
var active_category: String = "all"
var use_infused_shard: bool = false
var search_query: String = ""

var _title_lbl: Label
var _job_lbl: Label
var _rep_lbl: Label
var _station_lbl: Label
var _status_lbl: Label
var _shard_check: CheckButton
var _search_edit: LineEdit
var _tab_buttons: Dictionary = {}
var _recipe_list: VBoxContainer
var _player_inv_list: VBoxContainer
var _station_inv_list: VBoxContainer
var _station_inv_header: Label
var _lift_btn: Button
var _place_station_btn: Button
var _place_shelter_btn: Button
var _built: bool = false


func _ready() -> void:
	_build_ui()


func bind_system(system: JobCraftingSystem) -> void:
	job_crafting = system
	if job_crafting != null:
		if not job_crafting.station_inventory_changed.is_connected(_on_data_changed):
			job_crafting.station_inventory_changed.connect(_on_data_changed)
		if not job_crafting.item_crafted.is_connected(_on_item_crafted):
			job_crafting.item_crafted.connect(_on_item_crafted)
		if not job_crafting.reputation_changed.is_connected(_on_reputation_changed):
			job_crafting.reputation_changed.connect(_on_reputation_changed)
	if _built:
		refresh()


func open_for_station(station_uid: String = "") -> void:
	if not _built:
		_build_ui()
	active_station_uid = station_uid
	visible = true
	refresh()


func close_panel() -> void:
	visible = false
	closed.emit()


func _on_data_changed(_uid: String = "") -> void:
	if visible:
		refresh()


func _on_item_crafted(_rid: String, _qtier: int, qname: String, _sid: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = "Crafted [%s] successfully!" % qname
		_status_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_EMERALD)
	if visible:
		refresh()


func _on_reputation_changed(_new_rep: float, delta: float, reason: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = "%s (Rep %+.0f)" % [reason, delta]
		_status_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT if delta < 0.0 else TarosUITheme.COLOR_EMERALD)
	if visible:
		refresh()


func _build_ui() -> void:
	if _built:
		return
	_built = true
	name = "CraftingAndShelterPanel"
	visible = false
	custom_minimum_size = Vector2(960, 560)
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -480.0
	offset_top = -280.0
	offset_right = 480.0
	offset_bottom = 280.0

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.11, 0.96)
	bg.border_color = TarosUITheme.COLOR_BRASS
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	# --- Header ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.text = "WORKSHOP & SHELTER"
	TarosUITheme.apply_display_font(_title_lbl, 20, TarosUITheme.COLOR_BRASS_BRIGHT)
	header.add_child(_title_lbl)

	_job_lbl = _make_pill_label("Job: Blacksmith · Mv.1", TarosUITheme.COLOR_EMERALD)
	header.add_child(_job_lbl)

	_rep_lbl = _make_pill_label("Rep: 0", TarosUITheme.COLOR_CYAN)
	header.add_child(_rep_lbl)

	_station_lbl = _make_pill_label("Station: Portable (Bag)", TarosUITheme.COLOR_PARCHMENT)
	_station_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_station_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close [I]"
	close_btn.custom_minimum_size = Vector2(96, 32)
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	# --- Category Tabs + Infuse Toggle ---
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	root.add_child(tab_row)

	for cat in CATEGORIES:
		var cid: String = String(cat["id"])
		var btn := Button.new()
		btn.text = String(cat["label"])
		btn.toggle_mode = true
		btn.button_pressed = (cid == active_category)
		btn.custom_minimum_size = Vector2(0, 30)
		btn.pressed.connect(func():
			active_category = cid
			for k in _tab_buttons.keys():
				(_tab_buttons[k] as Button).button_pressed = (String(k) == cid)
			refresh()
		)
		tab_row.add_child(btn)
		_tab_buttons[cid] = btn

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(spacer)

	_shard_check = CheckButton.new()
	_shard_check.text = "Infuse Shard (+Resonance)"
	_shard_check.toggled.connect(func(on: bool):
		use_infused_shard = on
		refresh()
	)
	tab_row.add_child(_shard_check)

	# --- Live Search Bar ---
	_search_edit = LineEdit.new()
	_search_edit.name = "RecipeSearchEdit"
	_search_edit.placeholder_text = "Search recipes, gear, or materials..."
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(0, 32)
	_search_edit.text_changed.connect(func(new_text: String):
		search_query = new_text.strip_edges().to_lower()
		_rebuild_recipes()
	)
	root.add_child(_search_edit)

	# --- Main Split: Recipes (Left) | ARK Dual Storage (Right) ---
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	# Left: Recipe browser
	var left_panel := _make_subpanel("Blueprints — ALL OPEN (Lv.1+)")
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.45
	split.add_child(left_panel)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.get_child(0).add_child(left_scroll)
	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 6)
	left_scroll.add_child(_recipe_list)

	# Right: ARK-style Dual Storage (Player Bag + Workstation Internal Inventory)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 8)
	split.add_child(right_col)

	var bag_panel := _make_subpanel("Player Inventory (Click → to deposit)")
	bag_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(bag_panel)
	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_panel.get_child(0).add_child(bag_scroll)
	_player_inv_list = VBoxContainer.new()
	_player_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_inv_list.add_theme_constant_override("separation", 4)
	bag_scroll.add_child(_player_inv_list)

	var st_panel := _make_subpanel("Workstation Internal Storage")
	st_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_inv_header = st_panel.get_child(0).get_child(0) as Label
	right_col.add_child(st_panel)
	var st_scroll := ScrollContainer.new()
	st_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	st_panel.get_child(0).add_child(st_scroll)
	_station_inv_list = VBoxContainer.new()
	_station_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_inv_list.add_theme_constant_override("separation", 4)
	st_scroll.add_child(_station_inv_list)

	# --- Footer Actions ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_status_lbl = Label.new()
	_status_lbl.text = "Ready — materials draw from Workstation first, then Player bag."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TarosUITheme.apply_bold_font(_status_lbl, 12, TarosUITheme.COLOR_TEXT_SECONDARY)
	footer.add_child(_status_lbl)

	_lift_btn = Button.new()
	_lift_btn.text = "Lift Station [R]"
	_lift_btn.custom_minimum_size = Vector2(150, 34)
	_lift_btn.pressed.connect(func():
		if not active_station_uid.is_empty():
			request_lift_station.emit(active_station_uid)
			active_station_uid = ""
			refresh()
	)
	footer.add_child(_lift_btn)

	_place_station_btn = Button.new()
	_place_station_btn.text = "Place Station [Y]"
	_place_station_btn.custom_minimum_size = Vector2(150, 34)
	_place_station_btn.pressed.connect(func():
		request_place_carried_station.emit(0)
	)
	footer.add_child(_place_station_btn)

	_place_shelter_btn = Button.new()
	_place_shelter_btn.text = "Place Shelter"
	_place_shelter_btn.custom_minimum_size = Vector2(130, 34)
	_place_shelter_btn.pressed.connect(func():
		if job_crafting == null:
			return
		var keys: Array = job_crafting.owned_shelter_pieces.keys()
		if not keys.is_empty():
			request_place_shelter_piece.emit(String(keys[0]))
	)
	footer.add_child(_place_shelter_btn)


func _make_subpanel(title_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.17, 0.92)
	sb.border_color = Color(0.45, 0.37, 0.20, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)

	var lbl := Label.new()
	lbl.text = title_text
	TarosUITheme.apply_bold_font(lbl, 13, TarosUITheme.COLOR_BRASS_BRIGHT)
	v.add_child(lbl)
	return p


func _make_pill_label(text_val: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	TarosUITheme.apply_bold_font(lbl, 12, col)
	return lbl


func refresh() -> void:
	if not _built or job_crafting == null:
		return
	var job_info: Dictionary = job_crafting.get_starting_job(job_crafting.selected_job_id)
	var job_name: String = String(job_info.get("name", job_crafting.selected_job_id.capitalize()))
	_job_lbl.text = "Job: %s · M.%d" % [job_name, job_crafting.get_job_mastery_level()]
	_rep_lbl.text = "Rep: %.0f" % job_crafting.local_reputation
	_rep_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT if job_crafting.local_reputation < 0.0 else TarosUITheme.COLOR_CYAN)

	var active_ws: Dictionary = job_crafting.get_workstation(active_station_uid) if not active_station_uid.is_empty() else {}
	if active_ws.is_empty():
		active_station_uid = ""
		_station_lbl.text = "Station: Portable (Bag Only)"
		_lift_btn.disabled = true
		_lift_btn.text = "Lift Station [R]"
		_station_inv_header.text = "Workstation Storage (Walk up & press [E])"
	else:
		var is_village: bool = String(active_ws.get("owner", "player")) == "village"
		_station_lbl.text = "Station: %s%s" % [String(active_ws.get("name", "")), " [VILLAGE]" if is_village else " [OWNED]"]
		_lift_btn.disabled = false
		_lift_btn.text = "Steal (-15 Rep)" if is_village else "Lift Station [R]"
		_station_inv_header.text = "%s Internal Storage" % String(active_ws.get("name", "Station"))

	_place_station_btn.disabled = job_crafting.get_carried_workstations().is_empty()
	_place_station_btn.text = "Place Station (%d)" % job_crafting.get_carried_workstations().size()
	var total_sh: int = 0
	for k in job_crafting.owned_shelter_pieces.keys():
		total_sh += int(job_crafting.owned_shelter_pieces[k])
	_place_shelter_btn.disabled = total_sh <= 0
	_place_shelter_btn.text = "Place Shelter (%d)" % total_sh

	_rebuild_recipes()
	_rebuild_inventories(active_ws)


func _rebuild_recipes() -> void:
	for c in _recipe_list.get_children():
		c.queue_free()
	var list: Array[Dictionary] = job_crafting.get_recipes(active_category)
	var q: String = search_query.strip_edges().to_lower()
	for rec in list:
		var rid: String = String(rec.get("id", ""))
		if not q.is_empty():
			var hay: String = (rid + " " + String(rec.get("name", ""))).to_lower()
			var matched: bool = hay.contains(q)
			if not matched:
				var rec_cost: Dictionary = rec.get("cost", {})
				for mn_k in rec_cost.keys():
					if String(mn_k).to_lower().contains(q):
						matched = true
						break
			if not matched:
				continue
		var check: Dictionary = job_crafting.can_craft(rid, active_station_uid, true)
		var ok: bool = bool(check.get("ok", false))
		var q_prev: Dictionary = job_crafting.preview_quality_tier(rid, active_station_uid, use_infused_shard)

		var card := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.15, 0.17, 0.23, 0.92) if ok else Color(0.12, 0.12, 0.16, 0.85)
		csb.border_color = TarosUITheme.COLOR_BRASS if ok else Color(0.32, 0.30, 0.34, 0.6)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(5)
		csb.set_content_margin_all(7)
		card.add_theme_stylebox_override("panel", csb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var title := Label.new()
		title.text = "%s  [%s · OPEN Lv.1+]" % [String(rec.get("name", rid)), String(q_prev.get("name", "Common"))]
		TarosUITheme.apply_bold_font(title, 13, Color.from_string(String(q_prev.get("color", "#EAE0CC")), TarosUITheme.COLOR_PARCHMENT))
		info.add_child(title)

		var cost_parts: PackedStringArray = PackedStringArray()
		var cost: Dictionary = rec.get("cost", {})
		for mn in cost.keys():
			var need: int = int(cost[mn])
			var have: int = job_crafting.get_combined_material_count(String(mn), active_station_uid)
			cost_parts.append("%s %d/%d" % [String(mn), have, need])
		var cost_lbl := Label.new()
		cost_lbl.text = " · ".join(cost_parts)
		TarosUITheme.apply_bold_font(cost_lbl, 11, TarosUITheme.COLOR_EMERALD if ok else TarosUITheme.COLOR_TEXT_SECONDARY)
		info.add_child(cost_lbl)

		if not active_station_uid.is_empty():
			var pull_btn := Button.new()
			pull_btn.text = "Pull"
			pull_btn.tooltip_text = "Pull missing ingredients from bag & nearby stations"
			pull_btn.custom_minimum_size = Vector2(54, 34)
			pull_btn.pressed.connect(func():
				job_crafting.pull_missing_materials_to_station(rid, active_station_uid)
				refresh()
			)
			row.add_child(pull_btn)

		var craft_btn := Button.new()
		craft_btn.text = "CRAFT"
		craft_btn.disabled = not ok
		craft_btn.custom_minimum_size = Vector2(78, 34)
		craft_btn.pressed.connect(func():
			var res: Dictionary = job_crafting.craft_recipe(rid, active_station_uid, use_infused_shard, true)
			if not bool(res.get("ok", false)) and _status_lbl != null:
				_status_lbl.text = String(res.get("reason", "Cannot craft."))
				_status_lbl.add_theme_color_override("font_color", TarosUITheme.COLOR_CRIMSON_BRIGHT)
			refresh()
		)
		row.add_child(craft_btn)
		_recipe_list.add_child(card)


func _rebuild_inventories(active_ws: Dictionary) -> void:
	for c in _player_inv_list.get_children():
		c.queue_free()
	for c in _station_inv_list.get_children():
		c.queue_free()

	var bag: Dictionary = job_crafting.get_player_materials_snapshot()
	var can_transfer: bool = not active_ws.is_empty()
	for mat_name in bag.keys():
		var qty: int = int(bag[mat_name])
		if qty <= 0:
			continue
		var r := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s: %d" % [String(mat_name), qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TarosUITheme.apply_bold_font(lbl, 12, TarosUITheme.COLOR_PARCHMENT)
		r.add_child(lbl)
		if can_transfer:
			var dep_btn := Button.new()
			dep_btn.text = "→ Deposit"
			dep_btn.custom_minimum_size = Vector2(78, 24)
			var m_key: String = String(mat_name)
			dep_btn.pressed.connect(func():
				job_crafting.deposit_to_station(active_station_uid, m_key, 1)
			)
			r.add_child(dep_btn)
		_player_inv_list.add_child(r)

	if can_transfer:
		var st_inv: Dictionary = active_ws.get("station_inventory", {})
		for mat_name in st_inv.keys():
			var qty: int = int(st_inv[mat_name])
			if qty <= 0:
				continue
			var r2 := HBoxContainer.new()
			var lbl2 := Label.new()
			lbl2.text = "%s: %d" % [String(mat_name), qty]
			lbl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			TarosUITheme.apply_bold_font(lbl2, 12, TarosUITheme.COLOR_CYAN)
			r2.add_child(lbl2)
			var w_btn := Button.new()
			w_btn.text = "← Take"
			w_btn.custom_minimum_size = Vector2(68, 24)
			var m_key2: String = String(mat_name)
			w_btn.pressed.connect(func():
				job_crafting.withdraw_from_station(active_station_uid, m_key2, 1)
			)
			r2.add_child(w_btn)
			_station_inv_list.add_child(r2)
	else:
		var hint := Label.new()
		hint.text = "Approach any village or placed workstation\nand press [E] to access its internal storage."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TarosUITheme.apply_bold_font(hint, 11, TarosUITheme.COLOR_TEXT_SECONDARY)
		_station_inv_list.add_child(hint)
