class_name WorldCreationPanel
extends PanelContainer

## Minecraft: Java Edition-inspired Select World & Create New World sub-screens
## rendered in our stylized Cinzel/Lato anime-fantasy aesthetic (zero blocky pixel art).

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
		"id": "Survival",
		"label": "Survival",
		"desc": "Classic Fifth Epoch adventure: gather ores, craft weapons, sail routes, and conquer bosses.",
	},
	{
		"id": "Hardcore",
		"label": "Hardcore",
		"desc": "Locked at Mythic peril with heightened enemy lethality and true stakes on every expedition.",
	},
	{
		"id": "Creative",
		"label": "Creative",
		"desc": "Unlimited building, free double-jump flight, instant unlocks, and hidden survival bars.",
	},
	{
		"id": "Explorer",
		"label": "Explorer",
		"desc": "Forgiving combat, relaxed stamina drain, and safe exploration across sea & land.",
	},
]

const DIFFICULTIES: Array[String] = ["Relaxed", "Normal", "Challenging", "Mythic"]


class _WorldCrestBadge:
	extends Control

	var accent_color: Color = Color("#4CC9F0")
	var sky_color: Color = Color("#3D6FA8")
	var land_color: Color = Color("#3B845E")
	var monogram: String = "W"

	func _init(p_monogram: String = "W", p_accent: Color = Color("#E6BC63"), p_land: Color = Color("#3B845E")) -> void:
		monogram = p_monogram
		accent_color = p_accent
		land_color = p_land
		custom_minimum_size = Vector2(56.0, 56.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var sz: Vector2 = size if size.x > 4.0 else Vector2(56.0, 56.0)
		var r := Rect2(Vector2.ZERO, sz)
		draw_rect(r, Color(0.06, 0.08, 0.12, 0.96), true)
		# Stylized sunlit sky + horizon sea + archipelago silhouette (vector art, non-blocky)
		draw_rect(Rect2(2.0, 2.0, sz.x - 4.0, sz.y * 0.56), sky_color.lerp(Color("#F6C97A"), 0.25), true)
		draw_circle(Vector2(sz.x * 0.72, sz.y * 0.30), 7.5, Color(1.0, 0.91, 0.55, 0.92))
		draw_rect(Rect2(2.0, sz.y * 0.56, sz.x - 4.0, sz.y * 0.44 - 2.0), Color("#1C4668"), true)
		var peak := PackedVector2Array([
			Vector2(5.0, sz.y * 0.64),
			Vector2(sz.x * 0.34, sz.y * 0.32),
			Vector2(sz.x * 0.62, sz.y * 0.64),
		])
		draw_colored_polygon(peak, land_color)
		var peak2 := PackedVector2Array([
			Vector2(sz.x * 0.42, sz.y * 0.66),
			Vector2(sz.x * 0.66, sz.y * 0.42),
			Vector2(sz.x - 5.0, sz.y * 0.66),
		])
		draw_colored_polygon(peak2, land_color.darkened(0.18))
		draw_line(Vector2(3.0, sz.y * 0.65), Vector2(sz.x - 3.0, sz.y * 0.65), Color(0.85, 0.95, 1.0, 0.45), 1.2)
		draw_rect(r.grow(-0.5), accent_color, false, 1.5)
		var df: Font = UITheme.get_display_font()
		if df != null:
			draw_string(df, Vector2(7.0, sz.y - 7.0), monogram, HORIZONTAL_ALIGNMENT_LEFT, sz.x - 10.0, 13, Color(1.0, 0.96, 0.86, 0.95))


var _root_stack: Control
var _view_select: VBoxContainer
var _view_create_wrap: PanelContainer
var _view_create: VBoxContainer
var _active_view: String = "create"
var _active_tab: String = "game"
var _high_contrast: bool = false

var _worlds_list_box: VBoxContainer
var search_worlds_edit: LineEdit
var _play_selected_btn: Button
var _new_world_btn: Button
var _edit_world_btn: Button
var _delete_world_btn: Button
var _recreate_world_btn: Button
var _select_back_btn: Button
var _selected_slot: String = ""
var _delete_armed_slot: String = ""
var _editing_slot: String = ""
var _world_entries: Array[Dictionary] = []
var _world_row_cards: Dictionary = {}
var _last_save_manager: SaveManager = null

var _tab_buttons: Dictionary = {}
var _tab_containers: Dictionary = {}

var world_name_edit: LineEdit
var seed_edit: LineEdit
var _seed_preview_lbl: Label
var preset_opt: OptionButton
var _preset_cycle_btn: Button
var _preset_desc_lbl: Label
var difficulty_opt: OptionButton
var _difficulty_cycle_btn: Button
var _mode_cycle_btn: Button
var _mode_buttons: Dictionary = {}
var _mode_desc_lbl: Label
var _selected_mode: String = "Survival"
var _allow_commands: bool = true
var _allow_commands_btn: Button
var _generate_structures: bool = true
var _generate_structures_btn: Button
var _bonus_chest: bool = false
var _bonus_chest_btn: Button

var _hero_name_lbl: Label
var _hero_detail_lbl: Label
var _hero_variant_lbl: Label
var job_opt: OptionButton
var _job_desc_lbl: Label
var _voice_profile_opt: OptionButton
var _voice_preview_btn: Button
var _voice_profile_ids: Array[String] = []
var _bound_settings_system: SettingsSystem = null
var _bound_dialogue_system: Node = null
var _customize_hero_btn: Button
var _cycle_variant_btn: Button
var _back_btn: Button
var _create_enter_btn: Button

var _on_cycle_variant: Callable = Callable()


func _init() -> void:
	name = "WorldCreationPanel"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_build_ui()


func _build_ui() -> void:
	_root_stack = Control.new()
	_root_stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_stack)

	_build_select_view(_root_stack)
	_build_create_view(_root_stack)
	_ensure_dropdown_bounds(self)
	show_view("create")


func _make_crisp_divider() -> ColorRect:
	var line := ColorRect.new()
	line.name = "JavaHorizontalDivider"
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = Color(0.74, 0.78, 0.88, 0.68)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _build_select_view(parent_ctrl: Control) -> void:
	_view_select = VBoxContainer.new()
	_view_select.name = "WorldsView"
	_view_select.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_select.add_theme_constant_override("separation", 0)

	# Top header band framing the sunlit 09:30 panorama
	var top_band := PanelContainer.new()
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.05, 0.06, 0.09, 0.46)
	top_sb.content_margin_top = 14.0
	top_sb.content_margin_bottom = 12.0
	top_sb.content_margin_left = 20.0
	top_sb.content_margin_right = 20.0
	top_band.add_theme_stylebox_override("panel", top_sb)

	var top_v := VBoxContainer.new()
	top_v.alignment = BoxContainer.ALIGNMENT_CENTER
	top_v.add_theme_constant_override("separation", 8)

	var hdr := Label.new()
	hdr.name = "SelectWorldTitleLabel"
	hdr.text = "Select World"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hdr, 22, Color("#FFFFFF"))
	top_v.add_child(hdr)

	var search_center := CenterContainer.new()
	search_worlds_edit = LineEdit.new()
	search_worlds_edit.name = "SearchWorldsEdit"
	search_worlds_edit.placeholder_text = "Search worlds..."
	search_worlds_edit.clear_button_enabled = true
	search_worlds_edit.custom_minimum_size = Vector2(380.0, 44.0)
	UITheme.style_java_input(search_worlds_edit, false)
	search_worlds_edit.text_changed.connect(func(_q: String): _rebuild_world_rows())
	search_center.add_child(search_worlds_edit)
	top_v.add_child(search_center)

	top_band.add_child(top_v)
	_view_select.add_child(top_band)
	_view_select.add_child(_make_crisp_divider())

	# Middle translucent dark-glass scrollable list band bounded by 1px horizontal dividers
	var list_band := PanelContainer.new()
	list_band.name = "WorldsScrollBand"
	list_band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_band.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list_sb := StyleBoxFlat.new()
	list_sb.bg_color = Color(0.04, 0.05, 0.08, 0.72)
	list_sb.content_margin_top = 12.0
	list_sb.content_margin_bottom = 12.0
	list_sb.content_margin_left = 24.0
	list_sb.content_margin_right = 24.0
	list_band.add_theme_stylebox_override("panel", list_sb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var list_center := MarginContainer.new()
	list_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worlds_list_box = VBoxContainer.new()
	_worlds_list_box.name = "WorldsListVBox"
	_worlds_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worlds_list_box.custom_minimum_size = Vector2(580.0, 0.0)
	_worlds_list_box.add_theme_constant_override("separation", 6)

	var list_align := HBoxContainer.new()
	list_align.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_align.alignment = BoxContainer.ALIGNMENT_CENTER
	list_align.add_child(_worlds_list_box)
	list_center.add_child(list_align)
	scroll.add_child(list_center)
	list_band.add_child(scroll)
	_view_select.add_child(list_band)

	_view_select.add_child(_make_crisp_divider())

	# Bottom Java Edition 2-Row Footer Action Bar
	var foot_band := PanelContainer.new()
	var foot_sb := StyleBoxFlat.new()
	foot_sb.bg_color = Color(0.05, 0.06, 0.09, 0.48)
	foot_sb.content_margin_top = 12.0
	foot_sb.content_margin_bottom = 14.0
	foot_sb.content_margin_left = 20.0
	foot_sb.content_margin_right = 20.0
	foot_band.add_theme_stylebox_override("panel", foot_sb)

	var foot_center := CenterContainer.new()
	var foot_v := VBoxContainer.new()
	foot_v.name = "SelectWorldFooterRows"
	foot_v.custom_minimum_size = Vector2(620.0, 0.0)
	foot_v.add_theme_constant_override("separation", 8)

	var row1 := HBoxContainer.new()
	row1.name = "FooterRow1"
	row1.add_theme_constant_override("separation", 8)

	_play_selected_btn = Button.new()
	_play_selected_btn.name = "PlaySelectedWorldButton"
	_play_selected_btn.text = "Play Selected World"
	_play_selected_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_selected_btn.custom_minimum_size = Vector2(306.0, 44.0)
	_play_selected_btn.disabled = true
	UITheme.style_java_button(_play_selected_btn, false, 306.0, "primary")
	_play_selected_btn.pressed.connect(func(): _launch_selected_world())
	row1.add_child(_play_selected_btn)

	_new_world_btn = Button.new()
	_new_world_btn.name = "CreateNewWorldFooterButton"
	_new_world_btn.text = "Create New World"
	_new_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_world_btn.custom_minimum_size = Vector2(306.0, 44.0)
	UITheme.style_java_button(_new_world_btn, false, 306.0, "standard")
	_new_world_btn.pressed.connect(func():
		_editing_slot = ""
		if _create_enter_btn != null:
			_create_enter_btn.text = "Create New World"
		show_view("create")
	)
	row1.add_child(_new_world_btn)
	foot_v.add_child(row1)

	var row2 := HBoxContainer.new()
	row2.name = "FooterRow2"
	row2.add_theme_constant_override("separation", 8)

	_edit_world_btn = Button.new()
	_edit_world_btn.name = "EditWorldButton"
	_edit_world_btn.text = "Edit"
	_edit_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_world_btn.custom_minimum_size = Vector2(149.0, 44.0)
	_edit_world_btn.disabled = true
	UITheme.style_java_button(_edit_world_btn, false, 149.0, "standard")
	_edit_world_btn.pressed.connect(func(): _on_edit_selected_world())
	row2.add_child(_edit_world_btn)

	_delete_world_btn = Button.new()
	_delete_world_btn.name = "DeleteWorldButton"
	_delete_world_btn.text = "Delete"
	_delete_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete_world_btn.custom_minimum_size = Vector2(149.0, 44.0)
	_delete_world_btn.disabled = true
	UITheme.style_java_button(_delete_world_btn, false, 149.0, "danger")
	_delete_world_btn.pressed.connect(func(): _on_delete_selected_world())
	row2.add_child(_delete_world_btn)

	_recreate_world_btn = Button.new()
	_recreate_world_btn.name = "RecreateWorldButton"
	_recreate_world_btn.text = "Re-Create"
	_recreate_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recreate_world_btn.custom_minimum_size = Vector2(149.0, 44.0)
	_recreate_world_btn.disabled = true
	UITheme.style_java_button(_recreate_world_btn, false, 149.0, "standard")
	_recreate_world_btn.pressed.connect(func(): _on_recreate_selected_world())
	row2.add_child(_recreate_world_btn)

	_select_back_btn = Button.new()
	_select_back_btn.name = "SelectWorldBackButton"
	_select_back_btn.text = "Back"
	_select_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_select_back_btn.custom_minimum_size = Vector2(149.0, 44.0)
	UITheme.style_java_button(_select_back_btn, false, 149.0, "standard")
	_select_back_btn.pressed.connect(func(): back_requested.emit())
	row2.add_child(_select_back_btn)

	foot_v.add_child(row2)
	foot_center.add_child(foot_v)
	foot_band.add_child(foot_center)
	_view_select.add_child(foot_band)

	parent_ctrl.add_child(_view_select)


func _build_create_view(parent_ctrl: Control) -> void:
	_view_create_wrap = PanelContainer.new()
	_view_create_wrap.name = "CreateView"
	_view_create_wrap.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_view_create_wrap.offset_left = 22.0
	_view_create_wrap.offset_right = 562.0
	_view_create_wrap.offset_top = 18.0
	_view_create_wrap.offset_bottom = -18.0
	var wrap_sb := StyleBoxFlat.new()
	wrap_sb.bg_color = Color(0.05, 0.06, 0.09, 0.84)
	wrap_sb.border_color = Color(0.66, 0.70, 0.80, 0.72)
	wrap_sb.set_border_width_all(1)
	wrap_sb.set_corner_radius_all(4)
	wrap_sb.content_margin_left = 16.0
	wrap_sb.content_margin_right = 16.0
	wrap_sb.content_margin_top = 14.0
	wrap_sb.content_margin_bottom = 14.0
	_view_create_wrap.add_theme_stylebox_override("panel", wrap_sb)

	_view_create = VBoxContainer.new()
	_view_create.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view_create.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view_create.add_theme_constant_override("separation", 8)

	var hdr := Label.new()
	hdr.name = "CreateWorldTitleLabel"
	hdr.text = "Create New World"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hdr, 20, Color("#FFFFFF"))
	_view_create.add_child(hdr)

	# Java Edition 3-Tab Underline Bar (Game | World | Hero & Voice)
	var tab_bar := HBoxContainer.new()
	tab_bar.name = "JavaCreateTabBar"
	tab_bar.add_theme_constant_override("separation", 6)
	_tab_buttons.clear()
	_tab_containers.clear()
	for pair: Array in [["game", "Game"], ["world", "World"], ["hero", "Hero & Voice"]]:
		var tid: String = String(pair[0])
		var tb := Button.new()
		tb.name = "CreateTab_" + tid
		tb.text = String(pair[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 44.0)
		var cap_tid: String = tid
		tb.pressed.connect(func(): select_tab(cap_tid))
		tab_bar.add_child(tb)
		_tab_buttons[tid] = tb
	_view_create.add_child(tab_bar)
	_view_create.add_child(_make_crisp_divider())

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

	_view_create.add_child(_make_crisp_divider())
	var foot := HBoxContainer.new()
	foot.name = "CreateWorldFooterRow"
	foot.add_theme_constant_override("separation", 8)

	_create_enter_btn = Button.new()
	_create_enter_btn.name = "CreateNewWorldConfirmButton"
	_create_enter_btn.text = "Create New World"
	_create_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_create_enter_btn.custom_minimum_size = Vector2(0.0, 46.0)
	UITheme.style_java_button(_create_enter_btn, false, 0.0, "primary")
	_create_enter_btn.pressed.connect(func():
		if not _editing_slot.is_empty():
			_commit_edited_world()
			return
		create_world_requested.emit(get_world_config())
	)
	foot.add_child(_create_enter_btn)

	_back_btn = Button.new()
	_back_btn.name = "CreateWorldCancelButton"
	_back_btn.text = "Cancel"
	_back_btn.custom_minimum_size = Vector2(150.0, 46.0)
	UITheme.style_java_button(_back_btn, false, 150.0, "standard")
	_back_btn.pressed.connect(func():
		_editing_slot = ""
		_create_enter_btn.text = "Create New World"
		show_view("select")
	)
	foot.add_child(_back_btn)
	_view_create.add_child(foot)

	_view_create_wrap.add_child(_view_create)
	parent_ctrl.add_child(_view_create_wrap)


func _build_tab_game(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "CreateTabGameContainer"
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	var name_lbl := Label.new()
	name_lbl.text = "World Name"
	UITheme.apply_bold_font(name_lbl, 12, Color("#EAE0CC"))
	tab.add_child(name_lbl)

	world_name_edit = LineEdit.new()
	world_name_edit.name = "WorldNameEdit"
	world_name_edit.text = "Dawnlight Reach"
	world_name_edit.placeholder_text = "Enter a name for your world..."
	world_name_edit.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_input(world_name_edit, false)
	tab.add_child(world_name_edit)

	# Java Edition cycling Game Mode button + quick mode selector pills
	_mode_cycle_btn = Button.new()
	_mode_cycle_btn.name = "CycleGameModeButton"
	_mode_cycle_btn.text = "Game Mode: Survival"
	_mode_cycle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_mode_cycle_btn, false, 0.0, "standard")
	_mode_cycle_btn.pressed.connect(func(): _cycle_game_mode())
	tab.add_child(_mode_cycle_btn)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	_mode_buttons.clear()
	for md: Dictionary in GAME_MODES:
		var mid: String = String(md["id"])
		var mb := Button.new()
		mb.text = String(md["label"])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0.0, 40.0)
		mb.set_meta("compact_toggle", true)
		var cap_mid: String = mid
		mb.pressed.connect(func(): select_game_mode(cap_mid))
		mode_row.add_child(mb)
		_mode_buttons[mid] = mb
	tab.add_child(mode_row)

	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_lbl.add_theme_font_size_override("font_size", 12)
	_mode_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(_mode_desc_lbl)

	# Java Edition cycling Difficulty button + hidden/synced OptionButton for compatibility
	_difficulty_cycle_btn = Button.new()
	_difficulty_cycle_btn.name = "CycleDifficultyButton"
	_difficulty_cycle_btn.text = "Difficulty: Normal"
	_difficulty_cycle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_difficulty_cycle_btn, false, 0.0, "standard")
	_difficulty_cycle_btn.pressed.connect(func():
		if difficulty_opt != null and not difficulty_opt.disabled:
			var next_d: int = (difficulty_opt.selected + 1) % DIFFICULTIES.size()
			difficulty_opt.select(next_d)
			_sync_difficulty_button()
	)
	tab.add_child(_difficulty_cycle_btn)

	difficulty_opt = OptionButton.new()
	difficulty_opt.custom_minimum_size = Vector2(0.0, 44.0)
	for d: String in DIFFICULTIES:
		difficulty_opt.add_item(d)
	difficulty_opt.selected = 1
	difficulty_opt.visible = false
	difficulty_opt.item_selected.connect(func(_i: int): _sync_difficulty_button())
	tab.add_child(difficulty_opt)

	_allow_commands_btn = Button.new()
	_allow_commands_btn.name = "AllowCommandsToggleButton"
	_allow_commands_btn.text = "Allow Commands: ON"
	_allow_commands_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_allow_commands_btn, false, 0.0, "standard")
	_allow_commands_btn.pressed.connect(func():
		_allow_commands = not _allow_commands
		_allow_commands_btn.text = "Allow Commands: %s" % ("ON" if _allow_commands else "OFF")
	)
	tab.add_child(_allow_commands_btn)

	stack.add_child(tab)
	_tab_containers["game"] = tab
	select_game_mode("Survival")


func _build_tab_world(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "CreateTabWorldContainer"
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	_preset_cycle_btn = Button.new()
	_preset_cycle_btn.name = "CycleWorldTypeButton"
	_preset_cycle_btn.text = "World Type: Grand Archipelago"
	_preset_cycle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_preset_cycle_btn, false, 0.0, "standard")
	_preset_cycle_btn.pressed.connect(func():
		if preset_opt != null:
			var next_p: int = (preset_opt.selected + 1) % WORLD_PRESETS.size()
			preset_opt.select(next_p)
			_refresh_preset_desc()
	)
	tab.add_child(_preset_cycle_btn)

	preset_opt = OptionButton.new()
	preset_opt.custom_minimum_size = Vector2(0.0, 44.0)
	for p: Dictionary in WORLD_PRESETS:
		preset_opt.add_item(String(p["label"]))
	preset_opt.selected = 0
	preset_opt.item_selected.connect(func(_idx: int): _refresh_preset_desc())
	tab.add_child(preset_opt)

	_preset_desc_lbl = Label.new()
	_preset_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preset_desc_lbl.add_theme_font_size_override("font_size", 12)
	_preset_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(_preset_desc_lbl)

	var seed_lbl := Label.new()
	seed_lbl.text = "Seed for the World Generator"
	UITheme.apply_bold_font(seed_lbl, 12, Color("#EAE0CC"))
	tab.add_child(seed_lbl)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	seed_edit = LineEdit.new()
	seed_edit.name = "WorldSeedEdit"
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_edit.custom_minimum_size = Vector2(0.0, 44.0)
	seed_edit.text = ""
	seed_edit.placeholder_text = "Leave blank for a random seed"
	UITheme.style_java_input(seed_edit, false)
	seed_edit.text_changed.connect(func(_t: String): _refresh_seed_preview())
	seed_row.add_child(seed_edit)

	var rand_btn := Button.new()
	rand_btn.name = "RandomSeedButton"
	rand_btn.text = "Random"
	rand_btn.custom_minimum_size = Vector2(104.0, 44.0)
	UITheme.style_java_button(rand_btn, false, 104.0, "standard")
	rand_btn.pressed.connect(func():
		seed_edit.text = str(randi_range(100000, 999999999))
		_refresh_seed_preview()
	)
	seed_row.add_child(rand_btn)
	tab.add_child(seed_row)

	_seed_preview_lbl = Label.new()
	_seed_preview_lbl.add_theme_font_size_override("font_size", 11)
	_seed_preview_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(_seed_preview_lbl)

	_generate_structures_btn = Button.new()
	_generate_structures_btn.name = "GenerateStructuresToggle"
	_generate_structures_btn.text = "Generate Structures & Sanctuaries: ON"
	_generate_structures_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_generate_structures_btn, false, 0.0, "standard")
	_generate_structures_btn.pressed.connect(func():
		_generate_structures = not _generate_structures
		_generate_structures_btn.text = "Generate Structures & Sanctuaries: %s" % ("ON" if _generate_structures else "OFF")
	)
	tab.add_child(_generate_structures_btn)

	_bonus_chest_btn = Button.new()
	_bonus_chest_btn.name = "BonusChestToggle"
	_bonus_chest_btn.text = "Bonus Starter Chest: OFF"
	_bonus_chest_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_bonus_chest_btn, false, 0.0, "standard")
	_bonus_chest_btn.pressed.connect(func():
		_bonus_chest = not _bonus_chest
		_bonus_chest_btn.text = "Bonus Starter Chest: %s" % ("ON" if _bonus_chest else "OFF")
	)
	tab.add_child(_bonus_chest_btn)

	stack.add_child(tab)
	_tab_containers["world"] = tab
	_refresh_preset_desc()
	_refresh_seed_preview()


func _build_tab_hero(stack: VBoxContainer) -> void:
	var tab := VBoxContainer.new()
	tab.name = "CreateTabHeroContainer"
	tab.visible = false
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 10)

	var hero_card := PanelContainer.new()
	UITheme.style_panel(hero_card, false, UITheme.COLOR_BRASS, false, 14, 10)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)

	var tag := Label.new()
	tag.text = "ACTIVE HERO & VOICE PREVIEW"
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
	job_lbl.text = "Starting Job & Workstation"
	UITheme.apply_bold_font(job_lbl, 12, Color("#EAE0CC"))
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

	_job_desc_lbl = Label.new()
	_job_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job_desc_lbl.add_theme_font_size_override("font_size", 11)
	_job_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab.add_child(_job_desc_lbl)
	_refresh_job_desc()

	var voice_lbl := Label.new()
	voice_lbl.text = "Hero Voice Profile (Real Human Actor / Custom)"
	UITheme.apply_bold_font(voice_lbl, 12, Color("#EAE0CC"))
	tab.add_child(voice_lbl)

	var voice_row := HBoxContainer.new()
	voice_row.add_theme_constant_override("separation", 8)
	_voice_profile_opt = OptionButton.new()
	_voice_profile_opt.name = "CreateWorldVoiceOption"
	_voice_profile_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voice_profile_opt.custom_minimum_size = Vector2(140.0, 44.0)
	_voice_profile_ids.clear()
	for pid: String in SettingsSystem.PLAYER_VOICE_PROFILES:
		_voice_profile_ids.append(pid)
		_voice_profile_opt.add_item(pid.replace("_", " ").capitalize())
	_voice_profile_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < _voice_profile_ids.size() and _bound_settings_system != null:
			_bound_settings_system.player_voice_profile = _voice_profile_ids[idx]
			if _bound_dialogue_system != null and _bound_dialogue_system.has_method("set_player_voice_profile"):
				_bound_dialogue_system.call("set_player_voice_profile", _voice_profile_ids[idx])
	)
	voice_row.add_child(_voice_profile_opt)

	_voice_preview_btn = Button.new()
	_voice_preview_btn.name = "CreateWorldVoicePreviewButton"
	_voice_preview_btn.text = "▶ Preview"
	_voice_preview_btn.custom_minimum_size = Vector2(104.0, 44.0)
	UITheme.style_java_button(_voice_preview_btn, false, 104.0, "standard")
	_voice_preview_btn.pressed.connect(func():
		if _bound_dialogue_system != null:
			var cur_p: String = _bound_settings_system.player_voice_profile if _bound_settings_system != null else "heroic_baritone"
			if cur_p == "custom_user" and _bound_dialogue_system.has_method("preview_custom_voice"):
				_bound_dialogue_system.call("preview_custom_voice")
			elif _bound_dialogue_system.has_method("preview_player_voice"):
				_bound_dialogue_system.call("preview_player_voice", cur_p)
	)
	voice_row.add_child(_voice_preview_btn)
	tab.add_child(voice_row)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	_cycle_variant_btn = Button.new()
	_cycle_variant_btn.text = "Cycle Variant"
	_cycle_variant_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cycle_variant_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_cycle_variant_btn, false, 0.0, "standard")
	_cycle_variant_btn.pressed.connect(func():
		if _on_cycle_variant.is_valid():
			_on_cycle_variant.call()
	)
	btn_row.add_child(_cycle_variant_btn)

	_customize_hero_btn = Button.new()
	_customize_hero_btn.text = "Full Character Creator..."
	_customize_hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_customize_hero_btn.custom_minimum_size = Vector2(0.0, 44.0)
	UITheme.style_java_button(_customize_hero_btn, false, 0.0, "primary")
	_customize_hero_btn.pressed.connect(func(): open_creator_requested.emit())
	btn_row.add_child(_customize_hero_btn)
	tab.add_child(btn_row)

	stack.add_child(tab)
	_tab_containers["hero"] = tab


static func _ensure_dropdown_bounds(node: Node) -> void:
	if node is OptionButton:
		var opt := node as OptionButton
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.fit_to_longest_item = false
		opt.clip_text = true
		opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		opt.custom_minimum_size = Vector2(maxf(opt.custom_minimum_size.x, 120.0), maxf(opt.custom_minimum_size.y, 38.0))
	for ch in node.get_children():
		_ensure_dropdown_bounds(ch)


func bind_voice_context(settings_sys: SettingsSystem, dialogue_sys: Node) -> void:
	_bound_settings_system = settings_sys
	_bound_dialogue_system = dialogue_sys
	if _voice_profile_opt != null and _bound_settings_system != null:
		var idx: int = _voice_profile_ids.find(_bound_settings_system.player_voice_profile)
		if idx >= 0:
			_voice_profile_opt.select(idx)


func show_view(view_id: String) -> void:
	_active_view = view_id if view_id in ["select", "create"] else "create"
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0
	if _view_select != null:
		_view_select.visible = (_active_view == "select")
	if _view_create_wrap != null:
		_view_create_wrap.visible = (_active_view == "create")
	if _active_view == "create":
		select_tab(_active_tab)
	else:
		_delete_armed_slot = ""
		if _delete_world_btn != null:
			_delete_world_btn.text = "Delete"
		_sync_select_footer_buttons()


func select_tab(tab_id: String) -> void:
	_active_tab = tab_id if _tab_containers.has(tab_id) else "game"
	for k in _tab_containers.keys():
		var c: Control = _tab_containers[k] as Control
		if c != null:
			c.visible = (String(k) == _active_tab)
	var labels := {"game": "Game", "world": "World", "hero": "Hero & Voice"}
	for k in _tab_buttons.keys():
		var b: Button = _tab_buttons[k] as Button
		if b != null:
			var is_sel: bool = (String(k) == _active_tab)
			b.text = String(labels.get(k, String(k)))
			UITheme.style_java_tab_button(b, is_sel, _high_contrast)


func _cycle_game_mode() -> void:
	var cur_idx: int = 0
	for i in range(GAME_MODES.size()):
		if String(GAME_MODES[i]["id"]) == _selected_mode:
			cur_idx = i
			break
	var next_id: String = String(GAME_MODES[(cur_idx + 1) % GAME_MODES.size()]["id"])
	select_game_mode(next_id)


func select_game_mode(mode_id: String) -> void:
	_selected_mode = mode_id
	var desc: String = ""
	var label: String = mode_id
	for md: Dictionary in GAME_MODES:
		if String(md["id"]) == mode_id:
			desc = String(md["desc"])
			label = String(md["label"])
			break
	if _mode_cycle_btn != null:
		_mode_cycle_btn.text = "Game Mode: %s" % label
	if _mode_desc_lbl != null:
		_mode_desc_lbl.text = desc
		var desc_col: Color = UITheme.COLOR_TEXT_SECONDARY
		if mode_id == "Hardcore":
			desc_col = UITheme.COLOR_JAVA_HARDCORE
		elif mode_id == "Creative":
			desc_col = UITheme.COLOR_JAVA_SPECIAL
		_mode_desc_lbl.add_theme_color_override("font_color", desc_col)
	if difficulty_opt != null:
		if mode_id == "Hardcore":
			difficulty_opt.select(DIFFICULTIES.size() - 1)
			difficulty_opt.disabled = true
		else:
			difficulty_opt.disabled = false
		_sync_difficulty_button()
	for k in _mode_buttons.keys():
		var b: Button = _mode_buttons[k] as Button
		if b != null:
			var is_sel: bool = (String(k) == _selected_mode)
			var accent: Color = UITheme.COLOR_JAVA_HARDCORE if String(k) == "Hardcore" else (UITheme.COLOR_JAVA_SPECIAL if String(k) in ["Creative", "Explorer"] else UITheme.COLOR_BRASS_BRIGHT)
			UITheme.style_pill(b, accent, UITheme.COLOR_SLATE, _high_contrast, is_sel, 3)


func _sync_difficulty_button() -> void:
	if _difficulty_cycle_btn == null or difficulty_opt == null:
		return
	var d_idx: int = clampi(difficulty_opt.selected, 0, DIFFICULTIES.size() - 1)
	var lock_suffix: String = " (Locked)" if _selected_mode == "Hardcore" else ""
	_difficulty_cycle_btn.text = "Difficulty: %s%s" % [DIFFICULTIES[d_idx], lock_suffix]
	_difficulty_cycle_btn.disabled = (_selected_mode == "Hardcore")


func set_seed_text(s: String) -> void:
	if seed_edit != null:
		var def_seed_str: String = str(WorldManager.DEFAULT_WORLD_SEED)
		seed_edit.text = "" if s == def_seed_str else s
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
	_last_save_manager = save_manager
	_selected_slot = ""
	_delete_armed_slot = ""
	_world_entries.clear()

	var found_slots: Array[String] = []
	if save_manager != null:
		for candidate: String in ["manual", "auto", "quick"]:
			var exists: bool = false
			if save_manager.has_method("has_save"):
				exists = bool(save_manager.call("has_save", candidate))
			elif save_manager.has_method("has_slot"):
				exists = bool(save_manager.call("has_slot", candidate))
			if exists:
				found_slots.append(candidate)
		if found_slots.is_empty():
			var latest: String = save_manager.get_latest_slot()
			if not latest.is_empty():
				found_slots.append(latest)

	for slot: String in found_slots:
		var fpath: String = String(SaveManager.SLOT_PATHS.get(slot, "user://legends_of_taros_save.zstd"))
		var mtime: int = FileAccess.get_modified_time(fpath) if FileAccess.file_exists(fpath) else int(Time.get_unix_time_from_system())
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(mtime)
		var ts_str: String = "%02d/%02d/%02d %02d:%02d" % [
			int(dt.get("month", 1)), int(dt.get("day", 1)), int(dt.get("year", 2026)) % 100,
			int(dt.get("hour", 9)), int(dt.get("minute", 30))
		]
		_world_entries.append({
			"slot": slot,
			"is_saved_slot": true,
			"world_name": "Dawnlight Archipelago (%s)" % slot.capitalize(),
			"folder": "%s_realm" % slot,
			"timestamp": ts_str,
			"seed_text": str(WorldManager.DEFAULT_WORLD_SEED),
			"game_mode": "Survival",
			"difficulty": "Normal",
			"job_label": "Blacksmith",
			"preset_id": "grand_archipelago",
			"monogram": slot.substr(0, 1).to_upper(),
		})

	_rebuild_world_rows()
	_sync_select_footer_buttons()


func add_world_entry_for_display(entry: Dictionary) -> void:
	var slot_id: String = String(entry.get("slot", "world_%d" % (_world_entries.size() + 1)))
	var clean := {
		"slot": slot_id,
		"is_saved_slot": bool(entry.get("is_saved_slot", false)),
		"world_name": String(entry.get("world_name", "New Taros Realm")),
		"folder": String(entry.get("folder", slot_id)),
		"timestamp": String(entry.get("timestamp", "12/21/26 09:30")),
		"seed_text": String(entry.get("seed_text", str(WorldManager.DEFAULT_WORLD_SEED))),
		"game_mode": String(entry.get("game_mode", "Survival")),
		"difficulty": String(entry.get("difficulty", "Normal")),
		"job_label": String(entry.get("job_label", "Blacksmith")),
		"preset_id": String(entry.get("preset_id", "grand_archipelago")),
		"monogram": String(entry.get("monogram", String(entry.get("world_name", "W")).substr(0, 1).to_upper())),
	}
	for i in range(_world_entries.size()):
		if String(_world_entries[i].get("slot", "")) == slot_id:
			_world_entries[i] = clean
			_rebuild_world_rows()
			return
	_world_entries.append(clean)
	_rebuild_world_rows()


func get_visible_world_row_count() -> int:
	return _world_row_cards.size()


func get_selected_world_slot() -> String:
	return _selected_slot


func select_world_slot(slot_id: String) -> void:
	if not _world_row_cards.has(slot_id):
		_selected_slot = ""
	else:
		_selected_slot = slot_id
	_delete_armed_slot = ""
	if _delete_world_btn != null:
		_delete_world_btn.text = "Delete"
	for k in _world_row_cards.keys():
		var card: PanelContainer = _world_row_cards[k] as PanelContainer
		if card != null:
			var is_sel: bool = (String(k) == _selected_slot)
			_style_world_row_card(card, is_sel)
	_sync_select_footer_buttons()


func _style_world_row_card(card: PanelContainer, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.17, 0.24, 0.92) if selected else Color(0.07, 0.09, 0.13, 0.62)
	sb.border_color = UITheme.COLOR_JAVA_FOCUS_BORDER if selected else Color(0.32, 0.36, 0.45, 0.45)
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", sb)


func _rebuild_world_rows() -> void:
	if _worlds_list_box == null:
		return
	for ch in _worlds_list_box.get_children():
		_worlds_list_box.remove_child(ch)
		ch.queue_free()
	_world_row_cards.clear()

	var query: String = search_worlds_edit.text.strip_edges().to_lower() if search_worlds_edit != null else ""
	var matched: Array[Dictionary] = []
	for entry: Dictionary in _world_entries:
		if query.is_empty():
			matched.append(entry)
		else:
			var hay: String = "%s %s %s %s %s" % [
				String(entry.get("world_name", "")),
				String(entry.get("folder", "")),
				String(entry.get("seed_text", "")),
				String(entry.get("game_mode", "")),
				String(entry.get("job_label", "")),
			]
			if hay.to_lower().contains(query):
				matched.append(entry)

	if not _selected_slot.is_empty():
		var still_visible: bool = false
		for e: Dictionary in matched:
			if String(e.get("slot", "")) == _selected_slot:
				still_visible = true
				break
		if not still_visible:
			_selected_slot = ""

	if matched.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.name = "EmptyWorldsCard"
		var esb := StyleBoxFlat.new()
		esb.bg_color = Color(0.07, 0.08, 0.12, 0.55)
		esb.border_color = Color(0.35, 0.38, 0.48, 0.45)
		esb.set_border_width_all(1)
		esb.set_corner_radius_all(2)
		esb.set_content_margin_all(18)
		empty_card.add_theme_stylebox_override("panel", esb)
		var elbl := Label.new()
		elbl.text = "No worlds match \"%s\"." % query if not query.is_empty() else "No saved worlds yet.\nClick \"Create New World\" below to forge your realm."
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elbl.add_theme_font_size_override("font_size", 13)
		elbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		empty_card.add_child(elbl)
		_worlds_list_box.add_child(empty_card)
		_sync_select_footer_buttons()
		return

	for entry: Dictionary in matched:
		var slot_id: String = String(entry.get("slot", "manual"))
		var gmode: String = String(entry.get("game_mode", "Survival"))
		var card := PanelContainer.new()
		card.name = "WorldRow_" + slot_id
		var is_sel: bool = (slot_id == _selected_slot)
		_style_world_row_card(card, is_sel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var accent_c: Color = UITheme.COLOR_JAVA_HARDCORE if gmode == "Hardcore" else (UITheme.COLOR_JAVA_SPECIAL if gmode in ["Creative", "Explorer", "Tutorial"] else UITheme.COLOR_BRASS_BRIGHT)
		var land_c: Color = Color("#7A2832") if gmode == "Hardcore" else (Color("#4D7E9E") if String(entry.get("preset_id", "")) == "highland_peaks" else Color("#3B845E"))
		var badge := _WorldCrestBadge.new(String(entry.get("monogram", "W")), accent_c, land_c)
		badge.name = "WorldCrestBadge"
		row.add_child(badge)

		var lines_v := VBoxContainer.new()
		lines_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines_v.add_theme_constant_override("separation", 2)

		# Line 1: Bold white World Name
		var line1 := Label.new()
		line1.name = "WorldRowTitle"
		line1.text = String(entry.get("world_name", "Saved Realm"))
		UITheme.apply_bold_font(line1, 14, Color("#FFFFFF"))
		UITheme.apply_hud_shadow(line1)
		lines_v.add_child(line1)

		# Line 2: Muted slate folder/seed + last-played timestamp
		var line2 := Label.new()
		line2.name = "WorldRowMeta"
		line2.text = "%s (%s) · Seed %s" % [
			String(entry.get("folder", slot_id)),
			String(entry.get("timestamp", "12/21/26 09:30")),
			String(entry.get("seed_text", str(WorldManager.DEFAULT_WORLD_SEED)))
		]
		line2.add_theme_font_size_override("font_size", 11)
		line2.add_theme_color_override("font_color", Color("#9EA6B8"))
		lines_v.add_child(line2)

		# Line 3: Mode / Difficulty / Job subtitle with semantic colors
		var line3 := Label.new()
		line3.name = "WorldRowSubtitle"
		var mode_txt: String = "%s Mode" % gmode
		line3.text = "%s · %s · %s · v1.0" % [
			mode_txt,
			String(entry.get("difficulty", "Normal")),
			String(entry.get("job_label", "Blacksmith"))
		]
		line3.add_theme_font_size_override("font_size", 11)
		var sub_col: Color = Color("#9EA6B8")
		if gmode == "Hardcore":
			sub_col = UITheme.COLOR_JAVA_HARDCORE
		elif gmode in ["Creative", "Explorer", "Tutorial", "Showcase"]:
			sub_col = UITheme.COLOR_JAVA_SPECIAL
		line3.add_theme_color_override("font_color", sub_col)
		lines_v.add_child(line3)

		row.add_child(lines_v)
		card.add_child(row)

		var click_overlay := Button.new()
		click_overlay.name = "WorldRowSelectButton"
		click_overlay.flat = true
		click_overlay.text = ""
		click_overlay.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cap_slot: String = slot_id
		click_overlay.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				if (ev as InputEventMouseButton).double_click:
					select_world_slot(cap_slot)
					_launch_selected_world()
		)
		click_overlay.pressed.connect(func():
			select_world_slot(cap_slot)
		)
		# Wrap row + overlay inside a lightweight MarginContainer so the full 3-line row is clickable
		card.remove_child(row)
		var stack_m := MarginContainer.new()
		stack_m.add_child(row)
		stack_m.add_child(click_overlay)
		card.add_child(stack_m)

		_worlds_list_box.add_child(card)
		_world_row_cards[slot_id] = card

	_sync_select_footer_buttons()


func _sync_select_footer_buttons() -> void:
	var has_sel: bool = not _selected_slot.is_empty()
	if _play_selected_btn != null:
		_play_selected_btn.disabled = not has_sel
		_play_selected_btn.text = "Play Selected World"
	if _edit_world_btn != null:
		_edit_world_btn.disabled = not has_sel
	if _delete_world_btn != null:
		_delete_world_btn.disabled = not has_sel
	if _recreate_world_btn != null:
		_recreate_world_btn.disabled = not has_sel


func _find_entry(slot_id: String) -> Dictionary:
	for e: Dictionary in _world_entries:
		if String(e.get("slot", "")) == slot_id:
			return e
	return {}


func _launch_selected_world() -> void:
	if _selected_slot.is_empty():
		return
	var entry: Dictionary = _find_entry(_selected_slot)
	if bool(entry.get("is_saved_slot", true)):
		play_existing_requested.emit(_selected_slot)
	else:
		if world_name_edit != null:
			world_name_edit.text = String(entry.get("world_name", "Dawnlight Reach"))
		if seed_edit != null:
			seed_edit.text = String(entry.get("seed_text", ""))
		select_game_mode(String(entry.get("game_mode", "Survival")))
		create_world_requested.emit(get_world_config())


func _on_edit_selected_world() -> void:
	if _selected_slot.is_empty():
		return
	var entry: Dictionary = _find_entry(_selected_slot)
	if entry.is_empty():
		return
	_editing_slot = _selected_slot
	if world_name_edit != null:
		world_name_edit.text = String(entry.get("world_name", "Dawnlight Reach"))
	if seed_edit != null:
		seed_edit.text = String(entry.get("seed_text", ""))
		_refresh_seed_preview()
	select_game_mode(String(entry.get("game_mode", "Survival")))
	if _create_enter_btn != null:
		_create_enter_btn.text = "Save World Changes"
	show_view("create")


func _commit_edited_world() -> void:
	for i in range(_world_entries.size()):
		if String(_world_entries[i].get("slot", "")) == _editing_slot:
			_world_entries[i]["world_name"] = world_name_edit.text.strip_edges() if world_name_edit != null and not world_name_edit.text.strip_edges().is_empty() else "Dawnlight Reach"
			_world_entries[i]["game_mode"] = _selected_mode
			var d_idx: int = clampi(difficulty_opt.selected if difficulty_opt != null else 1, 0, DIFFICULTIES.size() - 1)
			_world_entries[i]["difficulty"] = DIFFICULTIES[d_idx]
			break
	var prev_slot: String = _editing_slot
	_editing_slot = ""
	if _create_enter_btn != null:
		_create_enter_btn.text = "Create New World"
	show_view("select")
	_rebuild_world_rows()
	select_world_slot(prev_slot)


func _on_delete_selected_world() -> void:
	if _selected_slot.is_empty():
		return
	if _delete_armed_slot != _selected_slot:
		_delete_armed_slot = _selected_slot
		if _delete_world_btn != null:
			_delete_world_btn.text = "Confirm Delete?"
		return
	var target_slot: String = _selected_slot
	var entry: Dictionary = _find_entry(target_slot)
	if bool(entry.get("is_saved_slot", false)) and SaveManager.SLOT_PATHS.has(target_slot):
		var p: String = String(SaveManager.SLOT_PATHS[target_slot])
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for i in range(_world_entries.size() - 1, -1, -1):
		if String(_world_entries[i].get("slot", "")) == target_slot:
			_world_entries.remove_at(i)
	_selected_slot = ""
	_delete_armed_slot = ""
	if _delete_world_btn != null:
		_delete_world_btn.text = "Delete"
	_rebuild_world_rows()


func _on_recreate_selected_world() -> void:
	if _selected_slot.is_empty():
		return
	var entry: Dictionary = _find_entry(_selected_slot)
	if entry.is_empty():
		return
	_editing_slot = ""
	if _create_enter_btn != null:
		_create_enter_btn.text = "Create New World"
	if world_name_edit != null:
		world_name_edit.text = "Copy of %s" % String(entry.get("world_name", "Dawnlight Reach"))
	if seed_edit != null:
		seed_edit.text = String(entry.get("seed_text", ""))
		_refresh_seed_preview()
	select_game_mode(String(entry.get("game_mode", "Survival")))
	show_view("create")


func get_world_config() -> Dictionary:
	var raw_name: String = world_name_edit.text.strip_edges() if world_name_edit != null else "Dawnlight Reach"
	if raw_name.is_empty():
		raw_name = "Dawnlight Reach"
	var raw_seed: String = seed_edit.text.strip_edges() if seed_edit != null else ""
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
		"allow_commands": _allow_commands,
		"generate_structures": _generate_structures,
		"bonus_chest": _bonus_chest,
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
	_high_contrast = hc
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	select_tab(_active_tab)
	select_game_mode(_selected_mode)
	for edit_ctrl: LineEdit in [search_worlds_edit, world_name_edit, seed_edit]:
		if edit_ctrl != null:
			UITheme.style_java_input(edit_ctrl, hc)
	for btn_ctrl: Button in [_play_selected_btn, _create_enter_btn, _customize_hero_btn]:
		if btn_ctrl != null:
			UITheme.style_java_button(btn_ctrl, hc, btn_ctrl.custom_minimum_size.x, "primary")
	for btn_std: Button in [_new_world_btn, _edit_world_btn, _recreate_world_btn, _select_back_btn, _back_btn, _mode_cycle_btn, _difficulty_cycle_btn, _preset_cycle_btn, _allow_commands_btn, _generate_structures_btn, _bonus_chest_btn, _voice_preview_btn, _cycle_variant_btn]:
		if btn_std != null:
			UITheme.style_java_button(btn_std, hc, btn_std.custom_minimum_size.x, "standard")
	if _delete_world_btn != null:
		UITheme.style_java_button(_delete_world_btn, hc, _delete_world_btn.custom_minimum_size.x, "danger")


func _refresh_preset_desc() -> void:
	if preset_opt == null or _preset_desc_lbl == null:
		return
	var idx: int = clampi(preset_opt.selected, 0, WORLD_PRESETS.size() - 1)
	_preset_desc_lbl.text = String(WORLD_PRESETS[idx]["desc"])
	if _preset_cycle_btn != null:
		_preset_cycle_btn.text = "World Type: %s" % String(WORLD_PRESETS[idx]["label"])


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
