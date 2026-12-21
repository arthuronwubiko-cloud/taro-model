class_name WorldCreationPanel
extends PanelContainer

## Minecraft-inspired World Select & Create New World screen (non-blocky Taros styling).
## Allows picking a saved world OR configuring a new world (Name, Seed + Random,
## World Type/Preset, Game Mode/Difficulty, and Hero Variant preview hook) before loading in.

signal back_requested
signal open_creator_requested
signal play_existing_requested(slot_name: String)
signal create_world_requested(config: Dictionary)
signal job_changed(job_id: String)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const STARTING_JOBS: Array[Dictionary] = [
	{"id": "blacksmith", "label": "Blacksmith", "station": "Iron Forge", "desc": "Starts with Iron Forge blueprints & metalworking mastery."},
	{"id": "mason", "label": "Mason", "station": "Masonry Wheel", "desc": "Starts with Masonry Wheel blueprints & stone architecture bonuses."},
	{"id": "alchemist", "label": "Alchemist", "station": "Alchemy Alembic", "desc": "Starts with Alchemy Alembic blueprints & potion/elixir mastery."},
	{"id": "shipwright", "label": "Shipwright", "station": "Shipwright Bench", "desc": "Starts with Shipwright Bench blueprints & hull/sail craft bonuses."},
	{"id": "tailor", "label": "Tailor", "station": "Weaver Loom", "desc": "Starts with Weaver Loom blueprints & attire/charm craft bonuses."},
	{"id": "arcanist", "label": "Arcanist", "station": "Runic Table", "desc": "Starts with Runic Table blueprints & infusion mastery."},
]

const WORLD_PRESETS: Array[Dictionary] = [
	{
		"id": "grand_archipelago",
		"label": "Grand Archipelago",
		"desc": "Expansive seas linking volcanic isles, coral cays, and bustling harbor docks — built for sailing and fruit hunts.",
	},
	{
		"id": "default",
		"label": "Balanced Taros Realm",
		"desc": "A harmonious continental realm with Dawnlight Plaza, emerald valleys, mountain veins, and open ocean coasts.",
	},
	{
		"id": "ancient_ruins",
		"label": "Ancient Ruins",
		"desc": "Weathered monoliths, sunken sanctuaries, and dense relics scattered across overgrown stone highlands.",
	},
	{
		"id": "highland_peaks",
		"label": "Highland Peaks",
		"desc": "Dramatic terraced cliffs, alpine ridges, and rich mineral veins overlooking misty fjords.",
	},
	{
		"id": "showcase",
		"label": "Showcase",
		"desc": "Bright, curated vantage points near the plaza, harbor pier, and landmark vistas for quick exploration.",
	},
]

const GAME_MODES: Array[Dictionary] = [
	{
		"id": "Explorer",
		"label": "Explorer",
		"desc": "Forgiving combat, relaxed stamina drain, and safe exploration across sea & land.",
	},
	{
		"id": "Survival",
		"label": "Survival",
		"desc": "Classic Fifth Epoch adventure: gather ores, craft weapons, sail routes, and conquer bosses.",
	},
	{
		"id": "Hardcore",
		"label": "Hardcore",
		"desc": "Unforgiving peril with heightened enemy lethality and true stakes on every expedition.",
	},
]

const DIFFICULTIES: Array[String] = ["Relaxed", "Normal", "Challenging", "Mythic"]

var _view_select: VBoxContainer
var _view_create: VBoxContainer
var _active_view: String = "create"
var _active_tab: String = "game"

var _worlds_list_box: VBoxContainer
var _play_selected_btn: Button
var _selected_slot: String = ""

var _tab_buttons: Dictionary = {}
var _tab_containers: Dictionary = {}

var world_name_edit: LineEdit
var seed_edit: LineEdit
var _seed_preview_lbl: Label
var preset_opt: OptionButton
var _preset_desc_lbl: Label
var difficulty_opt: OptionButton
var _mode_buttons: Dictionary = {}
var _mode_desc_lbl: Label
var _selected_mode: String = "Survival"

var _hero_name_lbl: Label
var _hero_detail_lbl: Label
var _hero_variant_lbl: Label
var job_opt: OptionButton
var _job_desc_lbl: Label
var _customize_hero_btn: Button
var _cycle_variant_btn: Button
var _back_btn: Button
var _create_enter_btn: Button

var _on_cycle_variant: Callable = Callable()


func _init() -> void:
	name = "WorldCreationPanel"
	visible = false
	set_anchors_preset(Control.PRESET_LEFT_WIDE)
	offset_left = 18.0
	offset_right = 540.0
	offset_top = 20.0
	offset_bottom = -20.0
	UITheme.style_panel(self, true, UITheme.COLOR_BRASS, false, 16, 14)
	_build_ui()


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_build_select_view(root)
	_build_create_view(root)
	show_view("create")


func _build_select_view(root: VBoxContainer) -> void:
	_view_select = VBoxContainer.new()
	_view_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_select.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view_select.add_theme_constant_override("separation", 10)

	var hdr := Label.new()
	hdr.text = "SELECT WORLD"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hdr, 19, UITheme.COLOR_BRASS_BRIGHT)
	_view_select.add_child(hdr)

	var sub := Label.new()
	sub.text = "Resume a saved realm or forge a brand-new archipelago."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_view_select.add_child(sub)
	_view_select.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_worlds_list_box = VBoxContainer.new()
	_worlds_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worlds_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_worlds_list_box)
	_view_select.add_child(scroll)

	_view_select.add_child(HSeparator.new())
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)

	_play_selected_btn = Button.new()
	_play_selected_btn.text = "Play Selected World"
	_play_selected_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_selected_btn.custom_minimum_size = Vector2(0.0, 46.0)
	_play_selected_btn.disabled = true
	UITheme.style_button(_play_selected_btn, "emerald", false, 0.0)
	_play_selected_btn.pressed.connect(func():
		if not _selected_slot.is_empty():
			play_existing_requested.emit(_selected_slot)
	)
	act_row.add_child(_play_selected_btn)

	var new_w_btn := Button.new()
	new_w_btn.text = "Create New World"
	new_w_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_w_btn.custom_minimum_size = Vector2(0.0, 46.0)
	UITheme.style_button(new_w_btn, "primary", false, 0.0)
	new_w_btn.pressed.connect(func(): show_view("create"))
	act_row.add_child(new_w_btn)
	_view_select.add_child(act_row)

	var sel_back_btn := Button.new()
	sel_back_btn.text = "Back to Title"
	sel_back_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_button(sel_back_btn, "secondary", false, 0.0)
	sel_back_btn.pressed.connect(func(): back_requested.emit())
	_view_select.add_child(sel_back_btn)

	root.add_child(_view_select)


func _build_create_view(root: VBoxContainer) -> void:
	_view_create = VBoxContainer.new()
	_view_create.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_create.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view_create.add_theme_constant_override("separation", 10)

	var hdr := Label.new()
	hdr.text = "CREATE NEW WORLD"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hdr, 19, UITheme.COLOR_BRASS_BRIGHT)
	_view_create.add_child(hdr)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	_tab_buttons.clear()
	_tab_containers.clear()
	for pair: Array in [["game", "Game"], ["world", "World"], ["hero", "Hero"]]:
		var tid: String = String(pair[0])
		var tb := Button.new()
		tb.text = String(pair[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 44.0)
		var cap_tid: String = tid
		tb.pressed.connect(func(): select_tab(cap_tid))
		tab_bar.add_child(tb)
		_tab_buttons[tid] = tb
	_view_create.add_child(tab_bar)
	_view_create.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 10)
	scroll.add_child(stack)
	_view_create.add_child(scroll)

	_build_tab_game(stack)
	_build_tab_world(stack)
	_build_tab_hero(stack)

	_view_create.add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)

	_back_btn = Button.new()
	_back_btn.text = "Worlds"
	_back_btn.custom_minimum_size = Vector2(124.0, 48.0)
	UITheme.style_button(_back_btn, "secondary", false, 124.0)
	_back_btn.pressed.connect(func(): show_view("select"))
	foot.add_child(_back_btn)

	_create_enter_btn = Button.new()
	_create_enter_btn.text = "CREATE & ENTER WORLD"
	_create_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_enter_btn.custom_minimum_size = Vector2(0.0, 48.0)
	UITheme.apply_button_icon(_create_enter_btn, "star", 18)
	UITheme.style_button(_create_enter_btn, "primary", false, 0.0)
	_create_enter_btn.pressed.connect(func(): create_world_requested.emit(get_world_config()))
	foot.add_child(_create_enter_btn)
	_view_create.add_child(foot)

	root.add_child(_view_create)


func _build_tab_game(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	var name_lbl := Label.new()
	name_lbl.text = "World Name:"
	UITheme.apply_bold_font(name_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(name_lbl)

	world_name_edit = LineEdit.new()
	world_name_edit.text = "Dawnlight Reach"
	world_name_edit.placeholder_text = "Enter a name for your world..."
	world_name_edit.custom_minimum_size = Vector2(0.0, 44.0)
	tab.add_child(world_name_edit)

	var mode_lbl := Label.new()
	mode_lbl.text = "Game Mode:"
	UITheme.apply_bold_font(mode_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(mode_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	_mode_buttons.clear()
	for md: Dictionary in GAME_MODES:
		var mid: String = String(md["id"])
		var mb := Button.new()
		mb.text = String(md["label"])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0.0, 44.0)
		var cap_mid: String = mid
		mb.pressed.connect(func(): select_game_mode(cap_mid))
		mode_row.add_child(mb)
		_mode_buttons[mid] = mb
	tab.add_child(mode_row)

	var mode_card := PanelContainer.new()
	UITheme.style_panel(mode_card, false, UITheme.COLOR_BRASS, false, 12, 8)
	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_lbl.add_theme_font_size_override("font_size", 12)
	_mode_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	mode_card.add_child(_mode_desc_lbl)
	tab.add_child(mode_card)

	var diff_lbl := Label.new()
	diff_lbl.text = "Difficulty:"
	UITheme.apply_bold_font(diff_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(diff_lbl)

	difficulty_opt = OptionButton.new()
	difficulty_opt.custom_minimum_size = Vector2(0.0, 44.0)
	for d: String in DIFFICULTIES:
		difficulty_opt.add_item(d)
	difficulty_opt.selected = 1
	tab.add_child(difficulty_opt)

	stack.add_child(tab)
	_tab_containers["game"] = tab
	select_game_mode("Survival")


func _build_tab_world(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	var preset_lbl := Label.new()
	preset_lbl.text = "World Type / Preset:"
	UITheme.apply_bold_font(preset_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(preset_lbl)

	preset_opt = OptionButton.new()
	preset_opt.custom_minimum_size = Vector2(0.0, 44.0)
	for p: Dictionary in WORLD_PRESETS:
		preset_opt.add_item(String(p["label"]))
	preset_opt.selected = 0
	preset_opt.item_selected.connect(func(_idx: int): _refresh_preset_desc())
	tab.add_child(preset_opt)

	var p_card := PanelContainer.new()
	UITheme.style_panel(p_card, false, UITheme.COLOR_CYAN, false, 12, 8)
	_preset_desc_lbl = Label.new()
	_preset_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preset_desc_lbl.add_theme_font_size_override("font_size", 12)
	_preset_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	p_card.add_child(_preset_desc_lbl)
	tab.add_child(p_card)

	var seed_lbl := Label.new()
	seed_lbl.text = "World Seed (number or custom phrase):"
	UITheme.apply_bold_font(seed_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(seed_lbl)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	seed_edit = LineEdit.new()
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_edit.custom_minimum_size = Vector2(0.0, 44.0)
	seed_edit.text = str(WorldManager.DEFAULT_WORLD_SEED)
	seed_edit.placeholder_text = "Leave blank for random"
	seed_edit.text_changed.connect(func(_t: String): _refresh_seed_preview())
	seed_row.add_child(seed_edit)

	var rand_btn := Button.new()
	rand_btn.text = "Random"
	rand_btn.custom_minimum_size = Vector2(104.0, 44.0)
	UITheme.style_button(rand_btn, "secondary", false, 104.0)
	rand_btn.pressed.connect(func():
		seed_edit.text = str(randi_range(100000, 999999999))
		_refresh_seed_preview()
	)
	seed_row.add_child(rand_btn)
	tab.add_child(seed_row)

	_seed_preview_lbl = Label.new()
	_seed_preview_lbl.add_theme_font_size_override("font_size", 11)
	_seed_preview_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
	tab.add_child(_seed_preview_lbl)

	stack.add_child(tab)
	_tab_containers["world"] = tab
	_refresh_preset_desc()
	_refresh_seed_preview()


func _build_tab_hero(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	var hero_card := PanelContainer.new()
	UITheme.style_panel(hero_card, false, UITheme.COLOR_BRASS, false, 14, 12)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)

	var tag := Label.new()
	tag.text = "ACTIVE HERO PREVIEW"
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", UITheme.COLOR_BRASS)
	hv.add_child(tag)

	_hero_name_lbl = Label.new()
	_hero_name_lbl.text = "Traveler"
	UITheme.apply_display_font(_hero_name_lbl, 17, UITheme.COLOR_BRASS_BRIGHT)
	hv.add_child(_hero_name_lbl)

	_hero_detail_lbl = Label.new()
	_hero_detail_lbl.text = "Male · Yoruba · Human · Blacksmith"
	_hero_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_detail_lbl.add_theme_font_size_override("font_size", 12)
	_hero_detail_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hv.add_child(_hero_detail_lbl)

	_hero_variant_lbl = Label.new()
	_hero_variant_lbl.text = "Variant: Standard Stylized Rig"
	_hero_variant_lbl.add_theme_font_size_override("font_size", 11)
	_hero_variant_lbl.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	hv.add_child(_hero_variant_lbl)

	hero_card.add_child(hv)
	tab.add_child(hero_card)

	var job_lbl := Label.new()
	job_lbl.text = "Starting Job & Workstation:"
	UITheme.apply_bold_font(job_lbl, 12, UITheme.COLOR_PARCHMENT)
	tab.add_child(job_lbl)

	job_opt = OptionButton.new()
	job_opt.custom_minimum_size = Vector2(0.0, 44.0)
	for i in range(STARTING_JOBS.size()):
		var jd: Dictionary = STARTING_JOBS[i]
		job_opt.add_item("%s (%s)" % [String(jd["label"]), String(jd["station"])])
		job_opt.set_item_metadata(i, String(jd["id"]))
	job_opt.selected = 0
	job_opt.item_selected.connect(func(_idx: int):
		_refresh_job_desc()
		job_changed.emit(get_selected_job_id())
	)
	tab.add_child(job_opt)

	var job_card := PanelContainer.new()
	UITheme.style_panel(job_card, false, UITheme.COLOR_BRASS, false, 12, 8)
	_job_desc_lbl = Label.new()
	_job_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_desc_lbl.add_theme_font_size_override("font_size", 11)
	_job_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	job_card.add_child(_job_desc_lbl)
	tab.add_child(job_card)
	_refresh_job_desc()

	var note := Label.new()
	note.text = "Your live 3D hero is displayed on the right. Adjust body, face, hair, outfit palette, or race anytime before launching."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(note)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	_cycle_variant_btn = Button.new()
	_cycle_variant_btn.text = "Cycle Variant"
	_cycle_variant_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cycle_variant_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_button(_cycle_variant_btn, "secondary", false, 0.0)
	_cycle_variant_btn.pressed.connect(func():
		if _on_cycle_variant.is_valid():
			_on_cycle_variant.call()
	)
	btn_row.add_child(_cycle_variant_btn)

	_customize_hero_btn = Button.new()
	_customize_hero_btn.text = "Open Character Creator"
	_customize_hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_customize_hero_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_button(_customize_hero_btn, "arcane", false, 0.0)
	_customize_hero_btn.pressed.connect(func(): open_creator_requested.emit())
	btn_row.add_child(_customize_hero_btn)
	tab.add_child(btn_row)

	stack.add_child(tab)
	_tab_containers["hero"] = tab


func show_view(view_id: String) -> void:
	_active_view = view_id if view_id in ["select", "create"] else "create"
	if _view_select != null:
		_view_select.visible = (_active_view == "select")
	if _view_create != null:
		_view_create.visible = (_active_view == "create")
	if _active_view == "create":
		select_tab(_active_tab)


func select_tab(tab_id: String) -> void:
	_active_tab = tab_id if _tab_containers.has(tab_id) else "game"
	for k in _tab_containers.keys():
		var c: Control = _tab_containers[k] as Control
		if c != null:
			c.visible = (String(k) == _active_tab)
	var labels := {"game": "Game", "world": "World", "hero": "Hero"}
	for k in _tab_buttons.keys():
		var b: Button = _tab_buttons[k] as Button
		if b != null:
			var is_sel: bool = (String(k) == _active_tab)
			b.text = ("● " + String(labels[k])) if is_sel else String(labels[k])
			UITheme.style_pill(b, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, false, is_sel, 6)


func select_game_mode(mode_id: String) -> void:
	_selected_mode = mode_id
	var desc: String = ""
	for md: Dictionary in GAME_MODES:
		if String(md["id"]) == mode_id:
			desc = String(md["desc"])
			break
	if _mode_desc_lbl != null:
		_mode_desc_lbl.text = desc
	for k in _mode_buttons.keys():
		var b: Button = _mode_buttons[k] as Button
		if b != null:
			var is_sel: bool = (String(k) == _selected_mode)
			var accent: Color = UITheme.COLOR_CRIMSON_BRIGHT if String(k) == "Hardcore" else (UITheme.COLOR_EMERALD if String(k) == "Explorer" else UITheme.COLOR_BRASS_BRIGHT)
			UITheme.style_pill(b, accent, UITheme.COLOR_SLATE, false, is_sel, 6)


func set_seed_text(s: String) -> void:
	if seed_edit != null:
		seed_edit.text = s
		_refresh_seed_preview()


func set_cycle_variant_callback(cb: Callable) -> void:
	_on_cycle_variant = cb


func update_hero_summary(hero_name: String, body_type: String, culture: String, race_name: String, job: String, variant_label: String = "") -> void:
	if _hero_name_lbl != null:
		_hero_name_lbl.text = hero_name if not hero_name.strip_edges().is_empty() else "Traveler"
	if _hero_detail_lbl != null:
		_hero_detail_lbl.text = "%s · %s · %s · %s" % [body_type.capitalize(), culture, race_name, job]
	if _hero_variant_lbl != null:
		_hero_variant_lbl.text = "Variant: %s" % (variant_label if not variant_label.is_empty() else "Standard Stylized Rig")


func refresh_saved_worlds(save_manager: SaveManager) -> void:
	if _worlds_list_box == null:
		return
	for ch in _worlds_list_box.get_children():
		ch.queue_free()
	_selected_slot = ""
	if _play_selected_btn != null:
		_play_selected_btn.disabled = true

	var slots: Array[String] = []
	if save_manager != null:
		for candidate: String in ["manual", "auto", "quick"]:
			if save_manager.has_method("has_slot"):
				if bool(save_manager.call("has_slot", candidate)):
					slots.append(candidate)
		if slots.is_empty():
			var latest: String = save_manager.get_latest_slot()
			if not latest.is_empty():
				slots.append(latest)

	if slots.is_empty():
		var empty_card := PanelContainer.new()
		UITheme.style_panel(empty_card, false, UITheme.COLOR_TEXT_DISABLED, false, 14, 16)
		var elbl := Label.new()
		elbl.text = "No saved worlds yet.\nClick \"Create New World\" below to begin your journey across the archipelago."
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elbl.add_theme_font_size_override("font_size", 12)
		elbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		empty_card.add_child(elbl)
		_worlds_list_box.add_child(empty_card)
		return

	for slot: String in slots:
		var card := PanelContainer.new()
		UITheme.style_panel(card, false, UITheme.COLOR_BRASS, false, 12, 10)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title_l := Label.new()
		title_l.text = "Saved Realm (%s)" % slot.capitalize()
		UITheme.apply_bold_font(title_l, 14, UITheme.COLOR_BRASS_BRIGHT)
		info.add_child(title_l)
		var meta_l := Label.new()
		meta_l.text = "Slot: %s · Ready to resume" % slot
		meta_l.add_theme_font_size_override("font_size", 11)
		meta_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		info.add_child(meta_l)
		row.add_child(info)

		var pick_btn := Button.new()
		pick_btn.text = "Select"
		pick_btn.custom_minimum_size = Vector2(92.0, 44.0)
		UITheme.style_button(pick_btn, "secondary", false, 92.0)
		var cap_slot: String = slot
		pick_btn.pressed.connect(func():
			_selected_slot = cap_slot
			if _play_selected_btn != null:
				_play_selected_btn.disabled = false
				_play_selected_btn.text = "Play %s World" % cap_slot.capitalize()
		)
		row.add_child(pick_btn)
		card.add_child(row)
		_worlds_list_box.add_child(card)

	# Auto-select the most recent saved world for quick Play
	_selected_slot = slots[0]
	if _play_selected_btn != null:
		_play_selected_btn.disabled = false
		_play_selected_btn.text = "Play %s World" % _selected_slot.capitalize()


func get_world_config() -> Dictionary:
	var raw_name: String = world_name_edit.text.strip_edges() if world_name_edit != null else "Dawnlight Reach"
	if raw_name.is_empty():
		raw_name = "Dawnlight Reach"
	var raw_seed: String = seed_edit.text.strip_edges() if seed_edit != null else str(WorldManager.DEFAULT_WORLD_SEED)
	var parsed_seed: int = WorldManager.DEFAULT_WORLD_SEED
	if raw_seed.is_empty():
		parsed_seed = randi_range(100000, 999999999)
		raw_seed = str(parsed_seed)
	elif raw_seed.is_valid_int():
		parsed_seed = int(raw_seed)
	else:
		parsed_seed = absi(raw_seed.hash())
	var preset_idx: int = clampi(preset_opt.selected if preset_opt != null else 0, 0, WORLD_PRESETS.size() - 1)
	var preset_entry: Dictionary = WORLD_PRESETS[preset_idx]
	var diff_idx: int = clampi(difficulty_opt.selected if difficulty_opt != null else 1, 0, DIFFICULTIES.size() - 1)
	var job_id: String = get_selected_job_id()
	var job_label: String = "Blacksmith"
	for jd: Dictionary in STARTING_JOBS:
		if String(jd["id"]) == job_id:
			job_label = String(jd["label"])
			break
	return {
		"world_name": raw_name,
		"seed_text": raw_seed,
		"seed_value": parsed_seed,
		"preset_id": String(preset_entry["id"]),
		"preset_label": String(preset_entry["label"]),
		"game_mode": _selected_mode,
		"difficulty": DIFFICULTIES[diff_idx],
		"starting_job": job_id,
		"starting_job_label": job_label,
	}


func get_selected_job_id() -> String:
	if job_opt == null or job_opt.item_count <= 0:
		return "blacksmith"
	var idx: int = clampi(job_opt.selected, 0, job_opt.item_count - 1)
	var meta_id: String = String(job_opt.get_item_metadata(idx))
	return meta_id if not meta_id.is_empty() else "blacksmith"


func set_selected_job_id(job_id: String) -> void:
	if job_opt == null:
		return
	var target: String = job_id.strip_edges().to_lower()
	for i in range(job_opt.item_count):
		if String(job_opt.get_item_metadata(i)).to_lower() == target:
			job_opt.select(i)
			_refresh_job_desc()
			return


func _refresh_job_desc() -> void:
	if job_opt == null or _job_desc_lbl == null:
		return
	var idx: int = clampi(job_opt.selected, 0, STARTING_JOBS.size() - 1)
	_job_desc_lbl.text = String(STARTING_JOBS[idx]["desc"])


func apply_theme_tokens(hc: bool) -> void:
	UITheme.style_panel(self, true, UITheme.COLOR_BRASS, hc, 16, 14)
	select_tab(_active_tab)
	select_game_mode(_selected_mode)


func _refresh_preset_desc() -> void:
	if preset_opt == null or _preset_desc_lbl == null:
		return
	var idx: int = clampi(preset_opt.selected, 0, WORLD_PRESETS.size() - 1)
	_preset_desc_lbl.text = String(WORLD_PRESETS[idx]["desc"])


func _refresh_seed_preview() -> void:
	if seed_edit == null or _seed_preview_lbl == null:
		return
	var raw: String = seed_edit.text.strip_edges()
	if raw.is_empty():
		_seed_preview_lbl.text = "Resolved Seed: Random on creation"
	elif raw.is_valid_int():
		_seed_preview_lbl.text = "Resolved Seed: %d" % int(raw)
	else:
		_seed_preview_lbl.text = "Resolved Seed Hash: %d" % absi(raw.hash())
