class_name SkillTreeConstellation
extends VBoxContainer

## Interactive 5-Branch 45-Node Astral Constellation Skill Tree UI.
## Built from the Top-20 Skill Tree Teardown (docs/TEARDOWN-TOP20-SKILL-TREES.md)
## and the 21 Laws of UX (lawsofux.com):
## - Grim Dawn illuminating sector emblems on 9/9 mastery
## - Path of Exile planned route Bezier highlights + search dimming
## - Cyberpunk 2077 / Hades clean Left/Right forks + surgical leaf undo
## - Diablo IV distinct node silhouettes (Octagon / Circle / Diamond / 8-Pt Star)
## - Ghost of Tsushima gamepad D-pad + L1/R1 bumper navigation
## - Monster Hunter / God of War Tactical Inspector + Live Build Summary drawer

signal close_requested()
signal status_message(msg: String)
signal node_selected(node_id: String)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const SkillTreeScript := preload("res://scripts/systems/skill_tree_system.gd")

const BRANCH_SHORT_LABELS := {
	"combat": "I. Vanguard",
	"grapple": "II. Grapple",
	"waypoint": "III. Waypoint",
	"arcane": "IV. Arcane",
	"aura": "V. Aura"
}

const BRANCH_COLORS := {
	"combat": Color("#C89B3C"),
	"grapple": Color("#56C8E8"),
	"waypoint": Color("#E6BC63"),
	"arcane": Color("#9E66FA"),
	"aura": Color("#3A9D7A")
}

static func _branch_color(bkey: String) -> Color:
	if BRANCH_COLORS.has(bkey):
		return BRANCH_COLORS[bkey] as Color
	return UITheme.COLOR_BRASS

const FILTER_TAGS: Array[String] = [
	"Keystone",
	"Active Skill",
	"Crit/Parry",
	"Grapple/Glide",
	"Spirit/Weave",
	"Aura/Defense"
]

const SECTOR_RADIUS_BY_TIER := {
	1: 135.0,
	2: 240.0,
	3: 365.0,
	4: 485.0
}

var skill_tree: SkillTreeSystem
var progression: ProgressionSystem
var settings_system: SettingsSystem
var creative_mode: bool = false

var _node_positions: Dictionary = {}
var _selected_node_id: String = "c_root"
var _hovered_node_id: String = ""
var _active_branch_filter: String = "all"
var _active_tag_filter: String = ""
var _search_query: String = ""
var _matched_nodes: Dictionary = {}
var _planned_path: Array[String] = []
var _respec_armed: bool = false
var _summary_expanded: bool = true
var _ui_built: bool = false

# Toolbar UI
var _toolbar_panel: PanelContainer
var _bumper_hint_lbl: Label
var _sp_badge_panel: PanelContainer
var _sp_badge_lbl: Label
var _seq_badge_panel: PanelContainer
var _seq_badge_lbl: Label
var _branch_pills: Dictionary = {}
var _search_edit: LineEdit
var _tag_buttons: Dictionary = {}
var _clear_filter_btn: Button
var _match_count_lbl: Label
var _zoom_out_btn: Button
var _zoom_reset_btn: Button
var _zoom_in_btn: Button
var _close_btn: Button

# Main Canvas
var _canvas: _ConstellationCanvas

# Right Inspector & Summary
var _inspector_scroll: ScrollContainer
var _inspector_card: PanelContainer
var _insp_title_lbl: Label
var _insp_meta_lbl: Label
var _insp_status_panel: PanelContainer
var _insp_status_lbl: Label
var _insp_tags_box: HFlowContainer
var _insp_desc_lbl: Label
var _insp_reqs_box: VBoxContainer
var _insp_route_lbl: Label
var _unlock_node_btn: Button
var _unlock_path_btn: Button
var _refund_leaf_btn: Button
var _respec_btn: Button
var _respec_confirm_row: HBoxContainer
var _respec_confirm_btn: Button
var _respec_cancel_btn: Button

var _mastery_card: PanelContainer
var _mastery_rows: Dictionary = {} # branch -> {"bar": ProgressBar, "label": Label, "badge": Label}

var _summary_card: PanelContainer
var _summary_toggle_btn: Button
var _summary_body: VBoxContainer
var _summary_archetype_lbl: Label
var _summary_seq_lbl: Label
var _summary_keystones_lbl: Label
var _summary_stats_grid: GridContainer

## Compute deterministic 2D DAG coordinates (world canvas space centered at Vector2.ZERO)
## for all 45 nodes across the 5 radial 72-degree sectors.
static func compute_node_positions() -> Dictionary:
	var positions: Dictionary = {}
	var branch_order: Array[String] = SkillTreeScript.BRANCH_ORDER
	var nodes: Dictionary = SkillTreeScript.NODES

	for b_idx: int in range(branch_order.size()):
		var branch_key: String = branch_order[b_idx]
		var base_deg: float = -90.0 + float(b_idx) * 72.0
		var branch_ids: Array[String] = []
		for nid_raw in nodes.keys():
			var nid: String = String(nid_raw)
			var nd: Dictionary = nodes[nid] as Dictionary
			if String(nd.get("branch", "")) == branch_key:
				branch_ids.append(nid)

		var root_id: String = ""
		var tier2_ids: Array[String] = []
		var tier3_ids: Array[String] = []
		var tier4_ids: Array[String] = []
		for nid: String in branch_ids:
			var nd: Dictionary = nodes[nid] as Dictionary
			var tier_val: int = int(nd.get("tier", 1))
			match tier_val:
				1:
					root_id = nid
				2:
					tier2_ids.append(nid)
				3:
					tier3_ids.append(nid)
				4:
					tier4_ids.append(nid)

		if not root_id.is_empty():
			positions[root_id] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[1]), base_deg)

		# Left fork (-16 deg) & Right fork (+16 deg)
		var left_fork: String = tier2_ids[0] if tier2_ids.size() >= 1 else ""
		var right_fork: String = tier2_ids[1] if tier2_ids.size() >= 2 else ""
		if not left_fork.is_empty():
			positions[left_fork] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[2]), base_deg - 16.0)
		if not right_fork.is_empty():
			positions[right_fork] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[2]), base_deg + 16.0)

		# Tier 3 children grouped under left vs right fork
		var left_t3: Array[String] = []
		var right_t3: Array[String] = []
		for nid: String in tier3_ids:
			var nd: Dictionary = nodes[nid] as Dictionary
			var reqs: Array = nd.get("requires", []) as Array
			if not left_fork.is_empty() and reqs.has(left_fork):
				left_t3.append(nid)
			elif not right_fork.is_empty() and reqs.has(right_fork):
				right_t3.append(nid)
			else:
				left_t3.append(nid)

		var left_offsets: Array[float] = [-24.0, -8.0]
		for i: int in range(left_t3.size()):
			var off_l: float = left_offsets[mini(i, left_offsets.size() - 1)]
			positions[left_t3[i]] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[3]), base_deg + off_l)

		var right_offsets: Array[float] = [8.0, 24.0]
		for j: int in range(right_t3.size()):
			var off_r: float = right_offsets[mini(j, right_offsets.size() - 1)]
			positions[right_t3[j]] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[3]), base_deg + off_r)

		# Tier 4 Keystones aligned beneath their parent Tier 3 pairs
		for nid: String in tier4_ids:
			var nd: Dictionary = nodes[nid] as Dictionary
			var reqs: Array = nd.get("requires", []) as Array
			var is_left_ks: bool = false
			for r_raw in reqs:
				if left_t3.has(String(r_raw)):
					is_left_ks = true
					break
			var ks_off: float = -16.0 if is_left_ks else 16.0
			positions[nid] = _polar_to_vec2(float(SECTOR_RADIUS_BY_TIER[4]), base_deg + ks_off)

	return positions

static func _polar_to_vec2(radius: float, deg: float) -> Vector2:
	var rad: float = deg_to_rad(deg)
	return Vector2(cos(rad) * radius, sin(rad) * radius)

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_node_positions = compute_node_positions()

func setup(st: SkillTreeSystem, prog: ProgressionSystem = null, set_sys: SettingsSystem = null) -> void:
	if skill_tree != null and skill_tree.skill_tree_changed.is_connected(refresh):
		skill_tree.skill_tree_changed.disconnect(refresh)
	if progression != null and progression.stats_changed.is_connected(refresh):
		progression.stats_changed.disconnect(refresh)
	if settings_system != null and settings_system.settings_changed.is_connected(_on_settings_changed):
		settings_system.settings_changed.disconnect(_on_settings_changed)

	skill_tree = st
	progression = prog
	settings_system = set_sys

	if not _ui_built:
		_build_ui()
		_ui_built = true

	if skill_tree != null and not skill_tree.skill_tree_changed.is_connected(refresh):
		skill_tree.skill_tree_changed.connect(refresh)
	if progression != null and not progression.stats_changed.is_connected(refresh):
		progression.stats_changed.connect(refresh)
	if settings_system != null and not settings_system.settings_changed.is_connected(_on_settings_changed):
		settings_system.settings_changed.connect(_on_settings_changed)

	_apply_theme_tokens()
	refresh()

func set_creative_mode(enabled: bool) -> void:
	creative_mode = enabled
	if _canvas != null:
		_canvas.creative_mode = enabled
	refresh()

func focus_default() -> void:
	if _canvas != null:
		_canvas.grab_focus()
	elif _close_btn != null:
		_close_btn.grab_focus()

func _is_high_contrast() -> bool:
	return settings_system != null and settings_system.high_contrast_hud

func _is_reduced_motion() -> bool:
	return settings_system != null and settings_system.reduced_motion

func _on_settings_changed() -> void:
	_apply_theme_tokens()
	refresh()

func _build_ui() -> void:
	var hc: bool = _is_high_contrast()
	theme = UITheme.build_theme(settings_system.ui_scale if settings_system != null else 1.0, hc)
	_build_toolbar(hc)
	_build_main_split(hc)


func _build_toolbar(hc: bool) -> void:
	_toolbar_panel = PanelContainer.new()
	UITheme.style_panel(_toolbar_panel, false, UITheme.COLOR_BRASS, hc, 12, 8)
	var tb_vbox := VBoxContainer.new()
	tb_vbox.add_theme_constant_override("separation", 6)
	_build_toolbar_top_row(tb_vbox, hc)
	_build_toolbar_branch_row(tb_vbox, hc)
	_build_toolbar_filter_row(tb_vbox, hc)
	_toolbar_panel.add_child(tb_vbox)
	add_child(_toolbar_panel)


func _build_toolbar_top_row(tb_vbox: VBoxContainer, hc: bool) -> void:
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 1)
	var title_lbl := Label.new()
	title_lbl.text = "ASTRAL CONSTELLATION SKILL TREE"
	UITheme.apply_display_font(title_lbl, 16, UITheme.COLOR_BRASS_BRIGHT)
	title_box.add_child(title_lbl)

	_bumper_hint_lbl = Label.new()
	_bumper_hint_lbl.text = "[L1 / R1] Branch · Arrows/WASD Navigate · [/] Search · [Esc] Close"
	_bumper_hint_lbl.add_theme_font_size_override("font_size", 11)
	_bumper_hint_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	title_box.add_child(_bumper_hint_lbl)
	top_row.add_child(title_box)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	_sp_badge_panel = PanelContainer.new()
	UITheme.style_pill(_sp_badge_panel, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_ELEVATED, hc, true, 14)
	_sp_badge_lbl = Label.new()
	_sp_badge_lbl.text = "SP: 0"
	_sp_badge_lbl.add_theme_font_size_override("font_size", 14)
	_sp_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_sp_badge_panel.add_child(_sp_badge_lbl)
	top_row.add_child(_sp_badge_panel)

	_seq_badge_panel = PanelContainer.new()
	UITheme.style_pill(_seq_badge_panel, UITheme.COLOR_VIOLET, UITheme.COLOR_SLATE, hc, false, 14)
	_seq_badge_lbl = Label.new()
	_seq_badge_lbl.text = "Mortal · 0/45"
	_seq_badge_lbl.add_theme_font_size_override("font_size", 13)
	_seq_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	_seq_badge_panel.add_child(_seq_badge_lbl)
	top_row.add_child(_seq_badge_panel)

	_zoom_out_btn = Button.new()
	_zoom_out_btn.text = ""
	_zoom_out_btn.tooltip_text = "Zoom Out Constellation"
	UITheme.apply_button_icon(_zoom_out_btn, "zoomOut", 18)
	UITheme.style_button(_zoom_out_btn, "secondary", hc, 44.0)
	_zoom_out_btn.pressed.connect(func():
		if _canvas != null:
			_canvas.step_zoom(-0.18)
	)
	top_row.add_child(_zoom_out_btn)

	_zoom_reset_btn = Button.new()
	_zoom_reset_btn.text = "Reset"
	_zoom_reset_btn.tooltip_text = "Fit Full Constellation"
	UITheme.style_button(_zoom_reset_btn, "secondary", hc, 64.0)
	_zoom_reset_btn.pressed.connect(func(): _select_branch_filter("all"))
	top_row.add_child(_zoom_reset_btn)

	_zoom_in_btn = Button.new()
	_zoom_in_btn.text = ""
	_zoom_in_btn.tooltip_text = "Zoom In Constellation"
	UITheme.apply_button_icon(_zoom_in_btn, "zoomIn", 18)
	UITheme.style_button(_zoom_in_btn, "secondary", hc, 44.0)
	_zoom_in_btn.pressed.connect(func():
		if _canvas != null:
			_canvas.step_zoom(0.18)
	)
	top_row.add_child(_zoom_in_btn)

	_close_btn = Button.new()
	_close_btn.text = "Close [Esc]"
	UITheme.apply_button_icon(_close_btn, "cross", 14)
	UITheme.style_button(_close_btn, "danger", hc, 108.0)
	_close_btn.pressed.connect(func():
		_respec_armed = false
		close_requested.emit()
	)
	top_row.add_child(_close_btn)
	tb_vbox.add_child(top_row)


func _build_toolbar_branch_row(tb_vbox: VBoxContainer, hc: bool) -> void:
	var branch_row := HFlowContainer.new()
	branch_row.add_theme_constant_override("h_separation", 6)
	branch_row.add_theme_constant_override("v_separation", 6)

	var all_btn := Button.new()
	all_btn.text = "All (0/45)"
	UITheme.style_pill(all_btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, true)
	all_btn.pressed.connect(func(): _select_branch_filter("all"))
	branch_row.add_child(all_btn)
	_branch_pills["all"] = all_btn

	for bkey: String in SkillTreeScript.BRANCH_ORDER:
		var pill := Button.new()
		pill.text = "%s (0/9)" % String(BRANCH_SHORT_LABELS.get(bkey, bkey.capitalize()))
		var cap_b: String = bkey
		UITheme.style_pill(pill, _branch_color(bkey), UITheme.COLOR_SLATE, hc, false)
		pill.pressed.connect(func(): _select_branch_filter(cap_b))
		branch_row.add_child(pill)
		_branch_pills[bkey] = pill
	tb_vbox.add_child(branch_row)


func _build_toolbar_filter_row(tb_vbox: VBoxContainer, hc: bool) -> void:
	var filter_row := HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 6)
	filter_row.add_theme_constant_override("v_separation", 6)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search skills, tags, effects [/]..."
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(220.0, float(UITheme.MIN_TARGET_PX))
	_search_edit.text_changed.connect(func(new_txt: String):
		_search_query = new_txt
		_recompute_filters()
	)
	filter_row.add_child(_search_edit)

	for tag_name: String in FILTER_TAGS:
		var chip := Button.new()
		chip.text = tag_name
		var cap_tag: String = tag_name
		UITheme.style_pill(chip, UITheme.COLOR_CYAN, UITheme.COLOR_OBSIDIAN, hc, false, 14)
		chip.pressed.connect(func():
			_active_tag_filter = "" if _active_tag_filter == cap_tag else cap_tag
			_recompute_filters()
		)
		filter_row.add_child(chip)
		_tag_buttons[tag_name] = chip

	_clear_filter_btn = Button.new()
	_clear_filter_btn.text = "Clear"
	UITheme.style_button(_clear_filter_btn, "ghost", hc, 68.0)
	_clear_filter_btn.visible = false
	_clear_filter_btn.pressed.connect(func():
		_search_query = ""
		_active_tag_filter = ""
		if _search_edit != null:
			_search_edit.text = ""
		_recompute_filters()
	)
	filter_row.add_child(_clear_filter_btn)

	_match_count_lbl = Label.new()
	_match_count_lbl.text = "45 / 45 Nodes"
	_match_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_match_count_lbl.custom_minimum_size = Vector2(0.0, float(UITheme.MIN_TARGET_PX))
	_match_count_lbl.add_theme_font_size_override("font_size", 13)
	_match_count_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	filter_row.add_child(_match_count_lbl)
	tb_vbox.add_child(filter_row)


func _build_main_split(hc: bool) -> void:
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)

	_canvas = _ConstellationCanvas.new()
	_canvas.node_positions = _node_positions
	_canvas.node_selected_req.connect(func(nid: String): _select_node(nid))
	_canvas.node_hovered_req.connect(func(nid: String):
		_hovered_node_id = nid
		_recompute_planned_path()
	)
	_canvas.node_activated_req.connect(func(nid: String, full_path: bool):
		_select_node(nid)
		if full_path:
			_on_unlock_path_pressed()
		else:
			_on_unlock_node_pressed()
	)
	_canvas.branch_cycle_req.connect(func(step: int): _cycle_branch_filter(step))
	split.add_child(_canvas)

	_inspector_scroll = ScrollContainer.new()
	_inspector_scroll.custom_minimum_size = Vector2(340.0, 320.0)
	_inspector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var insp_vbox := VBoxContainer.new()
	insp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_vbox.add_theme_constant_override("separation", 10)
	_build_inspector_card(insp_vbox, hc)
	_build_mastery_card(insp_vbox, hc)
	_build_summary_card(insp_vbox, hc)

	_inspector_scroll.add_child(insp_vbox)
	split.add_child(_inspector_scroll)
	add_child(split)


func _build_inspector_card(insp_vbox: VBoxContainer, hc: bool) -> void:
	_inspector_card = PanelContainer.new()
	UITheme.style_panel(_inspector_card, true, UITheme.COLOR_BRASS, hc, 12, 12)
	var ic_v := VBoxContainer.new()
	ic_v.add_theme_constant_override("separation", 8)

	var insp_head := HBoxContainer.new()
	insp_head.add_theme_constant_override("separation", 8)
	_insp_title_lbl = Label.new()
	_insp_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_display_font(_insp_title_lbl, 17, UITheme.COLOR_PARCHMENT)
	insp_head.add_child(_insp_title_lbl)

	_insp_status_panel = PanelContainer.new()
	UITheme.style_pill(_insp_status_panel, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 12)
	_insp_status_lbl = Label.new()
	_insp_status_lbl.add_theme_font_size_override("font_size", 12)
	_insp_status_panel.add_child(_insp_status_lbl)
	insp_head.add_child(_insp_status_panel)
	ic_v.add_child(insp_head)

	_insp_meta_lbl = Label.new()
	_insp_meta_lbl.add_theme_font_size_override("font_size", 13)
	_insp_meta_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	ic_v.add_child(_insp_meta_lbl)

	_insp_tags_box = HFlowContainer.new()
	_insp_tags_box.add_theme_constant_override("h_separation", 4)
	_insp_tags_box.add_theme_constant_override("v_separation", 4)
	ic_v.add_child(_insp_tags_box)

	_insp_desc_lbl = Label.new()
	_insp_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_desc_lbl.add_theme_font_size_override("font_size", 14)
	_insp_desc_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	ic_v.add_child(_insp_desc_lbl)

	ic_v.add_child(HSeparator.new())
	var req_hdr := Label.new()
	req_hdr.text = "PREREQUISITES & ROUTE"
	req_hdr.add_theme_font_size_override("font_size", 12)
	req_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	ic_v.add_child(req_hdr)

	_insp_reqs_box = VBoxContainer.new()
	_insp_reqs_box.add_theme_constant_override("separation", 4)
	ic_v.add_child(_insp_reqs_box)

	_insp_route_lbl = Label.new()
	_insp_route_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_route_lbl.add_theme_font_size_override("font_size", 13)
	_insp_route_lbl.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	ic_v.add_child(_insp_route_lbl)
	_build_inspector_buttons(ic_v, hc)
	_inspector_card.add_child(ic_v)
	insp_vbox.add_child(_inspector_card)


func _build_inspector_buttons(ic_v: VBoxContainer, hc: bool) -> void:
	_unlock_node_btn = Button.new()
	_unlock_node_btn.text = "Unlock Node (1 SP)"
	UITheme.style_button(_unlock_node_btn, "primary", hc)
	_unlock_node_btn.pressed.connect(_on_unlock_node_pressed)
	ic_v.add_child(_unlock_node_btn)

	_unlock_path_btn = Button.new()
	_unlock_path_btn.text = "Unlock Full Path (0 SP)"
	UITheme.style_button(_unlock_path_btn, "arcane", hc)
	_unlock_path_btn.pressed.connect(_on_unlock_path_pressed)
	ic_v.add_child(_unlock_path_btn)

	_refund_leaf_btn = Button.new()
	_refund_leaf_btn.text = "Refund Leaf (15g)"
	UITheme.style_button(_refund_leaf_btn, "secondary", hc)
	_refund_leaf_btn.pressed.connect(_on_refund_leaf_pressed)
	ic_v.add_child(_refund_leaf_btn)

	_respec_btn = Button.new()
	_respec_btn.text = "Full Respec (50g)"
	UITheme.style_button(_respec_btn, "danger", hc)
	_respec_btn.pressed.connect(func():
		_respec_armed = true
		_sync_respec_controls()
	)
	ic_v.add_child(_respec_btn)

	_respec_confirm_row = HBoxContainer.new()
	_respec_confirm_row.visible = false
	_respec_confirm_row.add_theme_constant_override("separation", 6)

	_respec_confirm_btn = Button.new()
	_respec_confirm_btn.text = "Confirm Respec"
	_respec_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(_respec_confirm_btn, "danger", hc)
	_respec_confirm_btn.pressed.connect(_on_respec_confirmed)
	_respec_confirm_row.add_child(_respec_confirm_btn)

	_respec_cancel_btn = Button.new()
	_respec_cancel_btn.text = "Cancel"
	UITheme.style_button(_respec_cancel_btn, "secondary", hc, 84.0)
	_respec_cancel_btn.pressed.connect(func():
		_respec_armed = false
		_sync_respec_controls()
	)
	_respec_confirm_row.add_child(_respec_cancel_btn)
	ic_v.add_child(_respec_confirm_row)


func _build_mastery_card(insp_vbox: VBoxContainer, hc: bool) -> void:
	_mastery_card = PanelContainer.new()
	UITheme.style_panel(_mastery_card, false, UITheme.COLOR_BRASS, hc, 12, 10)
	var m_v := VBoxContainer.new()
	m_v.add_theme_constant_override("separation", 6)
	var m_hdr := Label.new()
	m_hdr.text = "PILLAR MASTERY (9/9 ILLUMINATES CONSTELLATION)"
	m_hdr.add_theme_font_size_override("font_size", 12)
	m_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	m_v.add_child(m_hdr)

	for bkey: String in SkillTreeScript.BRANCH_ORDER:
		var row_v := VBoxContainer.new()
		row_v.add_theme_constant_override("separation", 2)
		var top_m := HBoxContainer.new()
		var name_l := Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.text = String(BRANCH_SHORT_LABELS.get(bkey, bkey.capitalize()))
		name_l.add_theme_font_size_override("font_size", 13)
		top_m.add_child(name_l)

		var badge_l := Label.new()
		badge_l.text = "0/9 · ★0/2"
		badge_l.add_theme_font_size_override("font_size", 12)
		badge_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		top_m.add_child(badge_l)
		row_v.add_child(top_m)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 9.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 10.0)
		UITheme.style_progress_bar(bar, _branch_color(bkey), UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
		row_v.add_child(bar)

		_mastery_rows[bkey] = {"bar": bar, "label": name_l, "badge": badge_l}
		m_v.add_child(row_v)

	_mastery_card.add_child(m_v)
	insp_vbox.add_child(_mastery_card)


func _build_summary_card(insp_vbox: VBoxContainer, hc: bool) -> void:
	_summary_card = PanelContainer.new()
	UITheme.style_panel(_summary_card, false, UITheme.COLOR_VIOLET, hc, 12, 10)
	var s_v := VBoxContainer.new()
	s_v.add_theme_constant_override("separation", 6)

	_summary_toggle_btn = Button.new()
	_summary_toggle_btn.text = "Active Build Summary  ▼"
	UITheme.style_button(_summary_toggle_btn, "arcane", hc)
	_summary_toggle_btn.pressed.connect(func():
		_summary_expanded = not _summary_expanded
		_summary_body.visible = _summary_expanded
		_summary_toggle_btn.text = "Active Build Summary  %s" % ("▼" if _summary_expanded else "▶")
	)
	s_v.add_child(_summary_toggle_btn)

	_summary_body = VBoxContainer.new()
	_summary_body.add_theme_constant_override("separation", 6)

	_summary_archetype_lbl = Label.new()
	_summary_archetype_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_archetype_lbl.add_theme_font_size_override("font_size", 15)
	_summary_archetype_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_summary_body.add_child(_summary_archetype_lbl)

	_summary_seq_lbl = Label.new()
	_summary_seq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_seq_lbl.add_theme_font_size_override("font_size", 12)
	_summary_seq_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_summary_body.add_child(_summary_seq_lbl)

	_summary_keystones_lbl = Label.new()
	_summary_keystones_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_keystones_lbl.add_theme_font_size_override("font_size", 12)
	_summary_keystones_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	_summary_body.add_child(_summary_keystones_lbl)

	_summary_stats_grid = GridContainer.new()
	_summary_stats_grid.columns = 2
	_summary_stats_grid.add_theme_constant_override("h_separation", 10)
	_summary_stats_grid.add_theme_constant_override("v_separation", 4)
	_summary_body.add_child(_summary_stats_grid)

	s_v.add_child(_summary_body)
	_summary_card.add_child(s_v)
	insp_vbox.add_child(_summary_card)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		if kev.keycode == KEY_SLASH and _search_edit != null and not _search_edit.has_focus():
			_search_edit.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if kev.keycode == KEY_ESCAPE:
			if _respec_armed:
				_respec_armed = false
				_sync_respec_controls()
			else:
				close_requested.emit()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.pressed:
		var jev: InputEventJoypadButton = event as InputEventJoypadButton
		var btn_idx: int = int(jev.button_index)
		if btn_idx == int(JOY_BUTTON_LEFT_SHOULDER):
			_cycle_branch_filter(-1)
			get_viewport().set_input_as_handled()
		elif btn_idx == int(JOY_BUTTON_RIGHT_SHOULDER):
			_cycle_branch_filter(1)
			get_viewport().set_input_as_handled()
		elif btn_idx == int(JOY_BUTTON_B):
			if _respec_armed:
				_respec_armed = false
				_sync_respec_controls()
			else:
				close_requested.emit()
			get_viewport().set_input_as_handled()

func _apply_theme_tokens() -> void:
	if not _ui_built:
		return
	var hc: bool = _is_high_contrast()
	var scale_v: float = settings_system.ui_scale if settings_system != null else 1.0
	theme = UITheme.build_theme(scale_v, hc)
	UITheme.style_panel(_toolbar_panel, false, UITheme.COLOR_BRASS, hc, 12, 8)
	UITheme.style_panel(_inspector_card, true, UITheme.COLOR_BRASS, hc, 12, 12)
	UITheme.style_panel(_mastery_card, false, UITheme.COLOR_BRASS, hc, 12, 10)
	UITheme.style_panel(_summary_card, false, UITheme.COLOR_VIOLET, hc, 12, 10)
	UITheme.style_button(_zoom_out_btn, "secondary", hc, 44.0)
	UITheme.style_button(_zoom_reset_btn, "secondary", hc, 64.0)
	UITheme.style_button(_zoom_in_btn, "secondary", hc, 44.0)
	UITheme.style_button(_close_btn, "danger", hc, 108.0)
	UITheme.style_button(_clear_filter_btn, "ghost", hc, 68.0)
	UITheme.style_button(_summary_toggle_btn, "arcane", hc)
	if _sp_badge_panel != null:
		UITheme.style_pill(_sp_badge_panel, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_ELEVATED, hc, true, 14)
	if _seq_badge_panel != null:
		UITheme.style_pill(_seq_badge_panel, UITheme.COLOR_VIOLET, UITheme.COLOR_SLATE, hc, false, 14)
	if _canvas != null:
		_canvas.reduced_motion = _is_reduced_motion()
		_canvas.high_contrast = hc
		_canvas.queue_redraw()

func _select_branch_filter(branch_id: String) -> void:
	_active_branch_filter = branch_id if (branch_id == "all" or SkillTreeScript.BRANCH_ORDER.has(branch_id)) else "all"
	if _canvas != null:
		_canvas.active_branch_filter = _active_branch_filter
		_canvas.focus_branch(_active_branch_filter)
	if _active_branch_filter != "all" and skill_tree != null:
		var sel_branch: String = ""
		if SkillTreeScript.NODES.has(_selected_node_id):
			sel_branch = String((SkillTreeScript.NODES[_selected_node_id] as Dictionary).get("branch", ""))
		if sel_branch != _active_branch_filter:
			var bnodes: Array[String] = skill_tree.get_branch_nodes(_active_branch_filter)
			if not bnodes.is_empty():
				_selected_node_id = bnodes[0]
				_canvas.selected_node_id = _selected_node_id
	_recompute_filters()
	refresh()

func _cycle_branch_filter(step: int) -> void:
	var order: Array[String] = ["all"]
	for bkey: String in SkillTreeScript.BRANCH_ORDER:
		order.append(bkey)
	var cur_idx: int = maxi(0, order.find(_active_branch_filter))
	var next_idx: int = posmod(cur_idx + step, order.size())
	_select_branch_filter(order[next_idx])

func _select_node(nid: String) -> void:
	if not SkillTreeScript.NODES.has(nid):
		return
	_selected_node_id = nid
	_respec_armed = false
	if _canvas != null:
		_canvas.selected_node_id = nid
		_canvas.ensure_node_visible(nid)
	_recompute_planned_path()
	_refresh_inspector()
	node_selected.emit(nid)

func _recompute_filters() -> void:
	_matched_nodes.clear()
	var has_query: bool = not _search_query.strip_edges().is_empty()
	var has_tag: bool = not _active_tag_filter.is_empty()
	var filter_active: bool = has_query or has_tag

	if skill_tree != null:
		var query_matches: Array[String] = skill_tree.search_nodes(_search_query, _active_branch_filter)
		for nid: String in query_matches:
			if has_tag:
				var tags: Array[String] = skill_tree.get_node_tags(nid)
				if not tags.has(_active_tag_filter):
					continue
			_matched_nodes[nid] = true

	if _clear_filter_btn != null:
		_clear_filter_btn.visible = filter_active
	if _match_count_lbl != null:
		if filter_active:
			_match_count_lbl.text = "Matches: %d" % _matched_nodes.size()
			_match_count_lbl.add_theme_color_override("font_color", UITheme.COLOR_CYAN if _matched_nodes.size() > 0 else UITheme.COLOR_CRIMSON_BRIGHT)
		else:
			var scope_total: int = 45 if _active_branch_filter == "all" else 9
			_match_count_lbl.text = "%d / %d Shown" % [_matched_nodes.size(), scope_total]
			_match_count_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)

	var hc: bool = _is_high_contrast()
	for tag_key_raw in _tag_buttons.keys():
		var tkey: String = String(tag_key_raw)
		var btn: Button = _tag_buttons[tkey] as Button
		if btn != null:
			UITheme.style_pill(btn, UITheme.COLOR_CYAN, UITheme.COLOR_OBSIDIAN, hc, _active_tag_filter == tkey, 14)

	if _canvas != null:
		_canvas.filter_active = filter_active
		_canvas.matched_nodes = _matched_nodes
		_canvas.queue_redraw()

func _recompute_planned_path() -> void:
	_planned_path.clear()
	if skill_tree == null:
		return
	var preview_target: String = _hovered_node_id if not _hovered_node_id.is_empty() else _selected_node_id
	if not preview_target.is_empty() and SkillTreeScript.NODES.has(preview_target) and not skill_tree.has_skill(preview_target):
		_planned_path = skill_tree.get_unlock_path(preview_target)
	if _canvas != null:
		_canvas.planned_path = _planned_path
		_canvas.planned_target_id = preview_target
		_canvas.planned_cost = skill_tree.get_unlock_path_cost(preview_target) if not _planned_path.is_empty() else 0
		_canvas.queue_redraw()

func refresh() -> void:
	if not _ui_built:
		return
	var hc: bool = _is_high_contrast()

	# Bumper prompt adaptation
	if _bumper_hint_lbl != null:
		var prompt_style: String = settings_system.get_prompt_style() if settings_system != null else "Xbox"
		var bumper_pair: String = "L1/R1" if prompt_style == "PlayStation" else ("L/R" if prompt_style == "Nintendo" else "LB/RB")
		_bumper_hint_lbl.text = "[%s] Pillar · Arrows/WASD Navigate · [/] Search · [Esc] Close" % bumper_pair

	if skill_tree == null:
		return

	var summary: Dictionary = skill_tree.get_build_summary(progression)
	var unlocked_cnt: int = int(summary.get("unlocked_count", 0))
	var total_cnt: int = int(summary.get("total_nodes", 45))

	if _sp_badge_lbl != null:
		_sp_badge_lbl.text = "SP: %d" % skill_tree.skill_points
	if _seq_badge_lbl != null:
		var seq_dict: Dictionary = summary.get("sequence_synergy", {}) as Dictionary
		var seq_rank: int = int(seq_dict.get("sequence_rank", 10))
		var pway: String = String(seq_dict.get("pathway", "Unawakened Mortal"))
		var res_pct: int = int(seq_dict.get("resonance_bonus_pct", 0))
		if seq_rank >= 10:
			_seq_badge_lbl.text = "Mortal · %d/%d (+%d%%)" % [unlocked_cnt, total_cnt, res_pct]
		else:
			_seq_badge_lbl.text = "Seq %d · %s (+%d%%)" % [seq_rank, pway, res_pct]

	# Branch Pills + Goal-Gradient Mastery Bars
	var branch_prog_all: Dictionary = summary.get("branch_progress", {}) as Dictionary
	if _branch_pills.has("all"):
		var all_b: Button = _branch_pills["all"] as Button
		all_b.text = "All (%d/%d)" % [unlocked_cnt, total_cnt]
		UITheme.style_pill(all_b, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, _active_branch_filter == "all")

	for bkey: String in SkillTreeScript.BRANCH_ORDER:
		var bp: Dictionary = branch_prog_all.get(bkey, {}) as Dictionary
		var b_un: int = int(bp.get("unlocked", 0))
		var b_tot: int = int(bp.get("total", 9))
		var ks_un: int = int(bp.get("keystones_unlocked", 0))
		var ks_tot: int = int(bp.get("keystones_total", 2))
		var mastered: bool = bool(bp.get("mastered", false))
		var b_col: Color = _branch_color(bkey)

		if _branch_pills.has(bkey):
			var pill: Button = _branch_pills[bkey] as Button
			var star_tag: String = " ★" if mastered else ""
			pill.text = "%s (%d/%d)%s" % [String(BRANCH_SHORT_LABELS.get(bkey, bkey)), b_un, b_tot, star_tag]
			UITheme.style_pill(pill, b_col, UITheme.COLOR_SLATE, hc, _active_branch_filter == bkey)

		if _mastery_rows.has(bkey):
			var row_dict: Dictionary = _mastery_rows[bkey] as Dictionary
			var bar: ProgressBar = row_dict["bar"] as ProgressBar
			var badge_l: Label = row_dict["badge"] as Label
			var name_l: Label = row_dict["label"] as Label
			bar.max_value = float(maxi(1, b_tot))
			bar.value = float(b_un)
			if mastered:
				badge_l.text = "%d/%d · ★%d/%d MASTERED" % [b_un, b_tot, ks_un, ks_tot]
				badge_l.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
				name_l.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
				UITheme.style_progress_bar(bar, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS_BRIGHT, hc)
			else:
				badge_l.text = "%d/%d · ★%d/%d" % [b_un, b_tot, ks_un, ks_tot]
				badge_l.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
				name_l.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
				UITheme.style_progress_bar(bar, b_col, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)

	if _canvas != null:
		_canvas.skill_tree = skill_tree
		_canvas.creative_mode = creative_mode
		_canvas.selected_node_id = _selected_node_id
		_canvas.branch_mastered_map = {}
		for bkey: String in SkillTreeScript.BRANCH_ORDER:
			var bp2: Dictionary = branch_prog_all.get(bkey, {}) as Dictionary
			_canvas.branch_mastered_map[bkey] = bool(bp2.get("mastered", false))

	_recompute_filters()
	_recompute_planned_path()
	_refresh_inspector()
	_refresh_build_summary(summary)

func _refresh_inspector() -> void:
	if skill_tree == null or not SkillTreeScript.NODES.has(_selected_node_id):
		return
	var hc: bool = _is_high_contrast()
	var nid: String = _selected_node_id
	var nd: Dictionary = SkillTreeScript.NODES[nid] as Dictionary
	var branch_key: String = String(nd.get("branch", "combat"))
	var tier_val: int = int(nd.get("tier", 1))
	var cost_val: int = int(nd.get("cost", 1))
	var is_ks: bool = bool(nd.get("keystone", false))
	var is_unlocked: bool = skill_tree.has_skill(nid)
	var can_chk: Dictionary = skill_tree.can_unlock(nid, creative_mode)
	var can_buy: bool = bool(can_chk.get("ok", false))
	var sel_path: Array[String] = skill_tree.get_unlock_path(nid)
	var path_cost: int = skill_tree.get_unlock_path_cost(nid)

	_insp_title_lbl.text = String(nd.get("name", nid))
	var tier_name: String = "Tier 4 Keystone" if is_ks else ("Tier 1 Root" if tier_val == 1 else ("Tier 2 Fork" if tier_val == 2 else "Tier 3 Notable"))
	_insp_meta_lbl.text = "%s · %s · Cost %d SP" % [String(BRANCH_SHORT_LABELS.get(branch_key, branch_key)), tier_name, cost_val]
	_insp_desc_lbl.text = String(nd.get("desc", ""))

	_refresh_inspector_status_pill(is_unlocked, can_buy, sel_path, path_cost, hc)
	_refresh_inspector_tags_and_reqs(nid, nd, hc)
	_refresh_inspector_route_and_actions(nid, cost_val, is_unlocked, can_buy, can_chk, sel_path, path_cost, hc)
	_sync_respec_controls()


func _refresh_inspector_status_pill(is_unlocked: bool, can_buy: bool, sel_path: Array[String], path_cost: int, hc: bool) -> void:
	if is_unlocked:
		_insp_status_lbl.text = "✓ UNLOCKED"
		_insp_status_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
		UITheme.style_pill(_insp_status_panel, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_ELEVATED, hc, true, 12)
	elif can_buy:
		_insp_status_lbl.text = "READY"
		_insp_status_lbl.add_theme_color_override("font_color", UITheme.COLOR_EMERALD)
		UITheme.style_pill(_insp_status_panel, UITheme.COLOR_EMERALD, UITheme.COLOR_SLATE, hc, true, 12)
	elif not sel_path.is_empty() and (creative_mode or skill_tree.skill_points >= path_cost):
		_insp_status_lbl.text = "ROUTE FREE" if creative_mode else "ROUTE %d SP" % path_cost
		_insp_status_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		UITheme.style_pill(_insp_status_panel, UITheme.COLOR_VIOLET, UITheme.COLOR_SLATE, hc, true, 12)
	else:
		_insp_status_lbl.text = "LOCKED"
		_insp_status_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
		UITheme.style_pill(_insp_status_panel, UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_OBSIDIAN, hc, false, 12)


func _refresh_inspector_tags_and_reqs(nid: String, nd: Dictionary, hc: bool) -> void:
	for ch in _insp_tags_box.get_children():
		ch.queue_free()
	for tag_str: String in skill_tree.get_node_tags(nid):
		var tp := PanelContainer.new()
		UITheme.style_pill(tp, UITheme.COLOR_CYAN if tag_str == _active_tag_filter else UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 10)
		var tl := Label.new()
		tl.text = tag_str
		tl.add_theme_font_size_override("font_size", 11)
		tl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		tp.add_child(tl)
		_insp_tags_box.add_child(tp)

	for ch in _insp_reqs_box.get_children():
		ch.queue_free()
	var reqs: Array = nd.get("requires", []) as Array
	if reqs.is_empty():
		var root_lbl := Label.new()
		root_lbl.text = "✓ Root Entry Node (No prerequisites)"
		root_lbl.add_theme_font_size_override("font_size", 13)
		root_lbl.add_theme_color_override("font_color", UITheme.COLOR_EMERALD)
		_insp_reqs_box.add_child(root_lbl)
		return
	for req_raw in reqs:
		var rid: String = String(req_raw)
		if not SkillTreeScript.NODES.has(rid):
			continue
		var rd: Dictionary = SkillTreeScript.NODES[rid] as Dictionary
		var r_on: bool = skill_tree.has_skill(rid)
		var req_btn := Button.new()
		req_btn.text = "%s %s" % ["✓" if r_on else "○", String(rd.get("name", rid))]
		req_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(req_btn, "emerald" if r_on else "ghost", hc)
		var cap_rid: String = rid
		req_btn.pressed.connect(func(): _select_node(cap_rid))
		_insp_reqs_box.add_child(req_btn)


func _refresh_inspector_route_and_actions(nid: String, cost_val: int, is_unlocked: bool, can_buy: bool, can_chk: Dictionary, sel_path: Array[String], path_cost: int, hc: bool) -> void:
	if is_unlocked:
		var is_leaf: bool = skill_tree.is_leaf_node(nid)
		_insp_route_lbl.text = "Unlocked. %s" % ("Leaf node: eligible for undo." if is_leaf else "Parent node: undo child nodes first or use Full Respec.")
		_insp_route_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	elif sel_path.size() <= 1:
		_insp_route_lbl.text = String(can_chk.get("reason", "Ready to unlock."))
		_insp_route_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if can_buy else UITheme.COLOR_TEXT_SECONDARY)
	else:
		var step_names: Array[String] = []
		for step_id: String in sel_path:
			var sd: Dictionary = SkillTreeScript.NODES[step_id] as Dictionary
			step_names.append(String(sd.get("name", step_id)))
		_insp_route_lbl.text = "Planned Route (%d SP): %s" % [path_cost, " -> ".join(step_names)]
		_insp_route_lbl.add_theme_color_override("font_color", UITheme.COLOR_CYAN)

	_unlock_node_btn.text = "Unlocked ✓" if is_unlocked else ("Unlock Node (Free)" if creative_mode else "Unlock Node (%d SP)" % cost_val)
	_unlock_node_btn.disabled = is_unlocked or not can_buy
	UITheme.style_button(_unlock_node_btn, "primary" if can_buy else "secondary", hc)

	var show_route_btn: bool = not is_unlocked and sel_path.size() > 1
	_unlock_path_btn.visible = show_route_btn
	if show_route_btn:
		var can_buy_path: bool = creative_mode or skill_tree.skill_points >= path_cost
		_unlock_path_btn.text = ("Unlock Full Path (Free · %d nodes)" % sel_path.size() if creative_mode else "Unlock Full Path (%d SP · %d nodes)" % [path_cost, sel_path.size()]) if can_buy_path else "Need %d SP for Full Path (%d missing)" % [path_cost, path_cost - skill_tree.skill_points]
		_unlock_path_btn.disabled = not can_buy_path
		UITheme.style_button(_unlock_path_btn, "arcane" if can_buy_path else "ghost", hc)

	var cost_str: String = "Free" if creative_mode else ("%dg" % SkillTreeScript.LEAF_REFUND_GOLD)
	_refund_leaf_btn.visible = is_unlocked
	if is_unlocked:
		var leaf_ok: bool = skill_tree.is_leaf_node(nid)
		_refund_leaf_btn.text = "Refund Leaf (%s)" % cost_str
		_refund_leaf_btn.disabled = not leaf_ok
		_refund_leaf_btn.tooltip_text = "Refund this leaf node" if leaf_ok else "Cannot undo while a child node depends on this skill"
		UITheme.style_button(_refund_leaf_btn, "secondary", hc)

func _sync_respec_controls() -> void:
	var hc: bool = _is_high_contrast()
	var has_any: bool = skill_tree != null and not skill_tree.unlocked_nodes.is_empty()
	var full_str: String = "Free" if creative_mode else ("%dg" % SkillTreeScript.FULL_RESPEC_GOLD)
	if not has_any:
		_respec_armed = false
	_respec_btn.visible = not _respec_armed
	_respec_btn.text = "Full Respec (%s)" % full_str
	_respec_btn.disabled = not has_any
	UITheme.style_button(_respec_btn, "danger" if has_any else "ghost", hc)

	_respec_confirm_row.visible = _respec_armed and has_any
	_respec_confirm_btn.text = "Confirm Respec (Free)" if creative_mode else "Confirm Respec (-%s)" % full_str
	UITheme.style_button(_respec_confirm_btn, "danger", hc)
	UITheme.style_button(_respec_cancel_btn, "secondary", hc, 84.0)

func _refresh_build_summary(summary: Dictionary) -> void:
	if _summary_archetype_lbl == null:
		return
	var arch_title: String = String(summary.get("archetype_title", "Unawakened Wanderer"))
	var unlocked_cnt: int = int(summary.get("unlocked_count", 0))
	var total_cnt: int = int(summary.get("total_nodes", 45))
	_summary_archetype_lbl.text = "%s (%d / %d Nodes)" % [arch_title, unlocked_cnt, total_cnt]
	_summary_seq_lbl.text = String(summary.get("sequence_summary", ""))

	var ks_names_raw: Array = summary.get("active_keystone_names", []) as Array
	if ks_names_raw.is_empty():
		_summary_keystones_lbl.text = "Active Keystones: None yet (reach Tier 4 at outer ring)"
	else:
		var ks_clean: Array[String] = []
		for kn in ks_names_raw:
			ks_clean.append(String(kn).replace("KEYSTONE: ", ""))
		_summary_keystones_lbl.text = "Active Keystones: " + ", ".join(ks_clean)

	for ch in _summary_stats_grid.get_children():
		ch.queue_free()

	var stats: Dictionary = summary.get("stats", {}) as Dictionary
	var stat_items: Array[Array] = [
		["Melee DMG", "+%d%%" % int(round((float(stats.get("melee_damage_mult", 1.0)) - 1.0) * 100.0))],
		["Skill CD", "-%d%%" % int(round((1.0 - float(stats.get("skill_cooldown_mult", 1.0))) * 100.0))],
		["Spell-Weave", "+%d%%" % int(round((float(stats.get("spell_weave_mult", 1.3)) - 1.0) * 100.0))],
		["Grapple Range", "+%d%%" % int(round((float(stats.get("grapple_range_mult", 1.0)) - 1.0) * 100.0))],
		["Move Speed", "+%d%%" % int(round((float(stats.get("move_speed_mult", 1.0)) - 1.0) * 100.0))],
		["Armor DR", "+%d%%" % int(round(float(stats.get("damage_reduction_bonus", 0.0)) * 100.0))],
		["Obs Dodges", "+%d" % int(stats.get("obs_bonus_dodges", 0))],
		["Explore Reward", "%.2fx" % float(stats.get("exploration_reward_mult", 1.0))],
		["Shop Discount", "-%d%%" % int(round((1.0 - float(stats.get("merchant_discount_mult", 1.0))) * 100.0))],
		["Pool Bonus", "+%d HP / +%d SP" % [int(stats.get("skill_hp_bonus", 0.0)), int(stats.get("skill_spirit_bonus", 0.0))]]
	]
	for entry: Array in stat_items:
		var sl := Label.new()
		sl.text = "%s: %s" % [String(entry[0]), String(entry[1])]
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		_summary_stats_grid.add_child(sl)

func _on_unlock_node_pressed() -> void:
	if skill_tree == null or _selected_node_id.is_empty():
		return
	var res: Dictionary = skill_tree.unlock_node(_selected_node_id, progression, creative_mode)
	if bool(res.get("ok", false)) and _canvas != null:
		var is_mastered: bool = false
		if SkillTreeScript.NODES.has(_selected_node_id):
			var bkey: String = String((SkillTreeScript.NODES[_selected_node_id] as Dictionary).get("branch", ""))
			if not bkey.is_empty():
				is_mastered = bool(skill_tree.get_branch_mastery_progress(bkey).get("mastered", false))
		_canvas.trigger_unlock_burst([_selected_node_id], is_mastered)
	var msg: String = String(res.get("message", res.get("reason", "")))
	if not msg.is_empty():
		status_message.emit(msg)
	refresh()

func _on_unlock_path_pressed() -> void:
	if skill_tree == null or _selected_node_id.is_empty():
		return
	var path_ids: Array[String] = skill_tree.get_unlock_path(_selected_node_id)
	var res: Dictionary = skill_tree.unlock_path_to(_selected_node_id, progression, creative_mode)
	if bool(res.get("ok", false)) and _canvas != null and not path_ids.is_empty():
		var is_mastered: bool = false
		if SkillTreeScript.NODES.has(_selected_node_id):
			var bkey: String = String((SkillTreeScript.NODES[_selected_node_id] as Dictionary).get("branch", ""))
			if not bkey.is_empty():
				is_mastered = bool(skill_tree.get_branch_mastery_progress(bkey).get("mastered", false))
		_canvas.trigger_unlock_burst(path_ids, is_mastered)
	var msg: String = String(res.get("message", ""))
	if not msg.is_empty():
		status_message.emit(msg)
	refresh()

func _on_refund_leaf_pressed() -> void:
	if skill_tree == null or _selected_node_id.is_empty():
		return
	var res: Dictionary = skill_tree.refund_leaf_node(_selected_node_id, progression, creative_mode)
	var msg: String = String(res.get("message", ""))
	if not msg.is_empty():
		status_message.emit(msg)
	refresh()

func _on_respec_confirmed() -> void:
	_respec_armed = false
	if skill_tree == null:
		return
	var res: Dictionary = skill_tree.respec_all(progression, creative_mode)
	var msg: String = String(res.get("message", ""))
	if not msg.is_empty():
		status_message.emit(msg)
	refresh()


## Interactive 2D Astral Constellation Canvas (`_draw()` starfield, branch emblems,
## cubic Bezier conduits, distinct tier geometry, zoom/pan, and spatial keyboard/gamepad nav).
class _ConstellationCanvas extends Control:
	signal node_selected_req(node_id: String)
	signal node_hovered_req(node_id: String)
	signal node_activated_req(node_id: String, full_path: bool)
	signal branch_cycle_req(step: int)

	const MIN_ZOOM: float = 0.42
	const MAX_ZOOM: float = 1.85

	var skill_tree: SkillTreeSystem
	var creative_mode: bool = false
	var node_positions: Dictionary = {}
	var selected_node_id: String = "c_root"
	var hovered_node_id: String = ""
	var planned_path: Array[String] = []
	var planned_target_id: String = ""
	var planned_cost: int = 0
	var matched_nodes: Dictionary = {}
	var filter_active: bool = false
	var active_branch_filter: String = "all"
	var branch_mastered_map: Dictionary = {}
	var reduced_motion: bool = false
	var high_contrast: bool = false

	var zoom: float = 0.56
	var pan_offset: Vector2 = Vector2.ZERO
	var _target_zoom: float = 0.56
	var _target_pan: Vector2 = Vector2.ZERO
	var _dragging: bool = false
	var _drag_moved: bool = false
	var _drag_start_mouse: Vector2 = Vector2.ZERO
	var _drag_start_pan: Vector2 = Vector2.ZERO
	var _anim_time: float = 0.0
	var _stars: Array[Dictionary] = []
	var _unlock_bursts: Array[Dictionary] = []

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(520.0, 280.0)
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		_generate_starfield()

	func _generate_starfield() -> void:
		_stars.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 450901
		for i: int in range(88):
			_stars.append({
				"pos": Vector2(rng.randf_range(-820.0, 820.0), rng.randf_range(-820.0, 820.0)),
				"r": rng.randf_range(0.9, 2.2),
				"alpha": rng.randf_range(0.18, 0.58),
				"phase": rng.randf_range(0.0, TAU)
			})

	var _initial_fit_done: bool = false

	func _ready() -> void:
		resized.connect(_auto_fit_initial)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		mouse_exited.connect(func():
			if not hovered_node_id.is_empty():
				hovered_node_id = ""
				node_hovered_req.emit("")
				queue_redraw()
		)
		_auto_fit_initial()

	func _auto_fit_initial() -> void:
		if _initial_fit_done or size.x <= 10.0 or size.y <= 10.0:
			return
		_initial_fit_done = true
		if active_branch_filter == "all":
			var min_dim: float = minf(size.x, size.y)
			var fit_z: float = clampf(min_dim / 1080.0, MIN_ZOOM, 0.85)
			zoom = fit_z
			_target_zoom = fit_z
			pan_offset = Vector2.ZERO
			_target_pan = Vector2.ZERO
		queue_redraw()

	func step_zoom(delta_z: float) -> void:
		_target_zoom = clampf(_target_zoom + delta_z, MIN_ZOOM, MAX_ZOOM)
		_target_pan = _clamp_pan(_target_pan, _target_zoom)
		if reduced_motion:
			zoom = _target_zoom
			pan_offset = _target_pan
		queue_redraw()

	func _clamp_pan(p: Vector2, z: float) -> Vector2:
		var lim: float = 650.0 * maxf(0.1, z)
		return Vector2(clampf(p.x, -lim, lim), clampf(p.y, -lim, lim))

	func ensure_node_visible(nid: String) -> void:
		if not node_positions.has(nid) or size.x <= 20.0 or size.y <= 20.0:
			return
		var wpos: Vector2 = node_positions[nid] as Vector2
		var spos: Vector2 = _world_to_screen(wpos)
		var margin: float = 72.0
		if spos.x < margin or spos.x > size.x - margin or spos.y < margin or spos.y > size.y - margin:
			_target_pan = _clamp_pan(-wpos * _target_zoom, _target_zoom)
			if reduced_motion:
				pan_offset = _target_pan
			queue_redraw()

	func trigger_unlock_burst(node_ids: Array[String], is_mastery: bool = false) -> void:
		if reduced_motion:
			return
		for nid: String in node_ids:
			if node_positions.has(nid):
				_unlock_bursts.append({
					"pos": node_positions[nid] as Vector2,
					"elapsed": 0.0,
					"duration": 0.35,
					"mastery": is_mastery
				})
		if not _unlock_bursts.is_empty():
			queue_redraw()

	func focus_branch(branch_key: String) -> void:
		if branch_key == "all":
			var min_dim: float = minf(maxf(size.x, 520.0), maxf(size.y, 420.0))
			_target_zoom = clampf(min_dim / 1080.0, MIN_ZOOM, 0.85)
			_target_pan = Vector2.ZERO
		else:
			var b_idx: int = SkillTreeScript.BRANCH_ORDER.find(branch_key)
			if b_idx >= 0:
				var deg: float = -90.0 + float(b_idx) * 72.0
				var center_world: Vector2 = Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg))) * 305.0
				_target_zoom = clampf(minf(maxf(size.x, 520.0), maxf(size.y, 420.0)) / 520.0, 0.82, 1.32)
				_target_pan = _clamp_pan(-center_world * _target_zoom, _target_zoom)
		if reduced_motion:
			zoom = _target_zoom
			pan_offset = _target_pan
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var needs_redraw: bool = false
		if not reduced_motion:
			_anim_time += delta
			if not _unlock_bursts.is_empty():
				var kept: Array[Dictionary] = []
				for burst: Dictionary in _unlock_bursts:
					var el: float = float(burst.get("elapsed", 0.0)) + delta
					if el < float(burst.get("duration", 0.35)):
						burst["elapsed"] = el
						kept.append(burst)
				_unlock_bursts = kept
				needs_redraw = true
			if absf(zoom - _target_zoom) > 0.002 or pan_offset.distance_to(_target_pan) > 0.5:
				var lerp_t: float = clampf(delta * 10.0, 0.0, 1.0)
				zoom = lerpf(zoom, _target_zoom, lerp_t)
				pan_offset = _clamp_pan(pan_offset.lerp(_target_pan, lerp_t), zoom)
				needs_redraw = true
			elif not planned_path.is_empty() or (skill_tree != null and not skill_tree.unlocked_nodes.is_empty()):
				needs_redraw = true
		else:
			_unlock_bursts.clear()
			if not is_equal_approx(zoom, _target_zoom) or pan_offset != _target_pan:
				zoom = _target_zoom
				pan_offset = _clamp_pan(_target_pan, zoom)
				needs_redraw = true
		if needs_redraw:
			queue_redraw()

	func _world_to_screen(wpos: Vector2) -> Vector2:
		return size * 0.5 + pan_offset + wpos * zoom

	func _screen_to_world(spos: Vector2) -> Vector2:
		return (spos - size * 0.5 - pan_offset) / maxf(0.05, zoom)

	func _hit_test_node(spos: Vector2) -> String:
		var best_id: String = ""
		var best_dist: float = 28.0 * clampf(zoom, 0.75, 1.25)
		for nid_raw in node_positions.keys():
			var nid: String = String(nid_raw)
			var n_screen: Vector2 = _world_to_screen(node_positions[nid] as Vector2)
			var d: float = spos.distance_to(n_screen)
			if d < best_dist:
				best_dist = d
				best_id = nid
		return best_id

	func _move_selection_dir(dir_vec: Vector2) -> void:
		if not node_positions.has(selected_node_id):
			return
		var cur_pos: Vector2 = _world_to_screen(node_positions[selected_node_id] as Vector2)
		var norm_dir: Vector2 = dir_vec.normalized()
		var best_id: String = ""
		var best_score: float = 1e9
		for nid_raw in node_positions.keys():
			var nid: String = String(nid_raw)
			if nid == selected_node_id:
				continue
			if active_branch_filter != "all" and SkillTreeScript.NODES.has(nid):
				var b: String = String((SkillTreeScript.NODES[nid] as Dictionary).get("branch", ""))
				if b != active_branch_filter:
					continue
			var cand_pos: Vector2 = _world_to_screen(node_positions[nid] as Vector2)
			var delta_v: Vector2 = cand_pos - cur_pos
			var dist: float = delta_v.length()
			if dist < 4.0:
				continue
			var align: float = delta_v.normalized().dot(norm_dir)
			if align < 0.25:
				continue
			var score: float = dist / pow(align, 1.6)
			if score < best_score:
				best_score = score
				best_id = nid
		if not best_id.is_empty():
			node_selected_req.emit(best_id)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				var w_before: Vector2 = _screen_to_world(mb.position)
				_target_zoom = clampf(_target_zoom * 1.12, MIN_ZOOM, MAX_ZOOM)
				zoom = _target_zoom
				var s_after: Vector2 = _world_to_screen(w_before)
				pan_offset = _clamp_pan(pan_offset + (mb.position - s_after), zoom)
				_target_pan = pan_offset
				queue_redraw()
				accept_event()
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				var w_before2: Vector2 = _screen_to_world(mb.position)
				_target_zoom = clampf(_target_zoom / 1.12, MIN_ZOOM, MAX_ZOOM)
				zoom = _target_zoom
				var s_after2: Vector2 = _world_to_screen(w_before2)
				pan_offset = _clamp_pan(pan_offset + (mb.position - s_after2), zoom)
				_target_pan = pan_offset
				queue_redraw()
				accept_event()
				return
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					grab_focus()
					if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
						var dbl_id: String = _hit_test_node(mb.position)
						if not dbl_id.is_empty():
							node_activated_req.emit(dbl_id, mb.shift_pressed)
							accept_event()
							return
					_dragging = true
					_drag_moved = false
					_drag_start_mouse = mb.position
					_drag_start_pan = pan_offset
				else:
					var was_click: bool = _dragging and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
					_dragging = false
					if was_click:
						var hit_id: String = _hit_test_node(mb.position)
						if not hit_id.is_empty():
							node_selected_req.emit(hit_id)
				accept_event()
				return

		if event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if _dragging:
				var diff: Vector2 = mm.position - _drag_start_mouse
				if diff.length() > 6.0:
					_drag_moved = true
					pan_offset = _clamp_pan(_drag_start_pan + diff, zoom)
					_target_pan = pan_offset
					queue_redraw()
			else:
				var hit_hov: String = _hit_test_node(mm.position)
				if hit_hov != hovered_node_id:
					hovered_node_id = hit_hov
					node_hovered_req.emit(hit_hov)
					queue_redraw()
			return

		if event is InputEventKey and event.pressed and not event.echo:
			var kev: InputEventKey = event as InputEventKey
			match kev.keycode:
				KEY_LEFT, KEY_A:
					_move_selection_dir(Vector2.LEFT)
					accept_event()
				KEY_RIGHT, KEY_D:
					_move_selection_dir(Vector2.RIGHT)
					accept_event()
				KEY_UP, KEY_W:
					_move_selection_dir(Vector2.UP)
					accept_event()
				KEY_DOWN, KEY_S:
					_move_selection_dir(Vector2.DOWN)
					accept_event()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					if not selected_node_id.is_empty():
						node_activated_req.emit(selected_node_id, kev.shift_pressed)
					accept_event()
				KEY_BRACKETLEFT:
					branch_cycle_req.emit(-1)
					accept_event()
				KEY_BRACKETRIGHT:
					branch_cycle_req.emit(1)
					accept_event()

		if event is InputEventJoypadButton and event.pressed:
			var jev: InputEventJoypadButton = event as InputEventJoypadButton
			match int(jev.button_index):
				int(JOY_BUTTON_DPAD_LEFT):
					_move_selection_dir(Vector2.LEFT)
					accept_event()
				int(JOY_BUTTON_DPAD_RIGHT):
					_move_selection_dir(Vector2.RIGHT)
					accept_event()
				int(JOY_BUTTON_DPAD_UP):
					_move_selection_dir(Vector2.UP)
					accept_event()
				int(JOY_BUTTON_DPAD_DOWN):
					_move_selection_dir(Vector2.DOWN)
					accept_event()
				int(JOY_BUTTON_A):
					if not selected_node_id.is_empty():
						node_activated_req.emit(selected_node_id, false)
					accept_event()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		# 1. Obsidian Backdrop & Central Radial Astral Glow
		draw_rect(rect, UITheme.COLOR_OBSIDIAN, true)
		var origin_s: Vector2 = _world_to_screen(Vector2.ZERO)
		draw_circle(origin_s, 120.0 * zoom, Color(0.106, 0.122, 0.165, 0.55))
		draw_circle(origin_s, 48.0 * zoom, Color(0.620, 0.400, 0.980, 0.10))

		# 2. Starfield Backdrop
		for st_dict: Dictionary in _stars:
			var sp_raw: Vector2 = st_dict["pos"] as Vector2
			var star_s: Vector2 = size * 0.5 + pan_offset * 0.35 + sp_raw * clampf(zoom, 0.48, 1.25)
			if not rect.has_point(star_s):
				continue
			var base_a: float = float(st_dict["alpha"])
			if not reduced_motion:
				base_a *= (0.78 + 0.22 * sin(_anim_time * 1.4 + float(st_dict["phase"])))
			draw_circle(star_s, float(st_dict["r"]), Color(0.918, 0.878, 0.800, base_a))

		# 3. Radial Astrolabe Rings & Sector Guides
		for tier_idx: int in [1, 2, 3, 4]:
			var r_px: float = float(SECTOR_RADIUS_BY_TIER[tier_idx]) * zoom
			draw_arc(origin_s, r_px, 0.0, TAU, 72, Color(0.784, 0.608, 0.235, 0.14 if tier_idx < 4 else 0.22), 1.0, true)
		for b_idx: int in range(SkillTreeScript.BRANCH_ORDER.size()):
			var div_deg: float = -90.0 + float(b_idx) * 72.0 - 36.0
			var div_dir: Vector2 = Vector2(cos(deg_to_rad(div_deg)), sin(deg_to_rad(div_deg)))
			draw_line(origin_s + div_dir * (52.0 * zoom), origin_s + div_dir * (520.0 * zoom), Color(0.784, 0.608, 0.235, 0.12), 1.0, true)

		# Center Astrolabe Core Rose
		draw_arc(origin_s, 36.0 * zoom, 0.0, TAU, 32, Color(0.784, 0.608, 0.235, 0.55), 1.5, true)
		draw_arc(origin_s, 22.0 * zoom, 0.0, TAU, 24, Color(0.620, 0.400, 0.980, 0.50), 1.5, true)

		# 4. Per-Branch Astral Emblems (Illuminates Brass-Violet on 9/9 Mastery!)
		for b_idx: int in range(SkillTreeScript.BRANCH_ORDER.size()):
			var bkey: String = SkillTreeScript.BRANCH_ORDER[b_idx]
			var mastered: bool = bool(branch_mastered_map.get(bkey, false))
			_draw_branch_emblem(bkey, b_idx, mastered)

		# 5. Bezier Energy Conduits (4 Multi-Encoded States)
		var nodes: Dictionary = SkillTreeScript.NODES
		var planned_set: Dictionary = {}
		for p_id: String in planned_path:
			planned_set[p_id] = true

		for nid_raw in nodes.keys():
			var nid: String = String(nid_raw)
			if not node_positions.has(nid):
				continue
			var nd: Dictionary = nodes[nid] as Dictionary
			var bkey: String = String(nd.get("branch", ""))
			var reqs: Array = nd.get("requires", []) as Array
			for req_raw in reqs:
				var rid: String = String(req_raw)
				if not node_positions.has(rid):
					continue
				var p0: Vector2 = _world_to_screen(node_positions[rid] as Vector2)
				var p3: Vector2 = _world_to_screen(node_positions[nid] as Vector2)

				var both_unlocked: bool = skill_tree != null and skill_tree.has_skill(rid) and skill_tree.has_skill(nid)
				var parent_unlocked: bool = skill_tree != null and skill_tree.has_skill(rid)
				var is_avail: bool = skill_tree != null and not skill_tree.has_skill(nid) and parent_unlocked
				var is_planned: bool = planned_set.has(nid) and (planned_set.has(rid) or parent_unlocked)

				var dim_edge: bool = active_branch_filter != "all" and bkey != active_branch_filter and not is_planned
				var alpha_mult: float = 0.25 if dim_edge else 1.0
				_draw_conduit_curve(p0, p3, both_unlocked, is_avail, is_planned, alpha_mult)

		# 6. 45 Geometric Skill Nodes
		var font: Font = get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		for nid_raw in nodes.keys():
			var nid: String = String(nid_raw)
			if not node_positions.has(nid):
				continue
			var nd: Dictionary = nodes[nid] as Dictionary
			_draw_skill_node(nid, nd, planned_set, font)

		# 6b. Unlock / Mastery Ring Bursts (0.35s, reduced_motion-guarded)
		for burst: Dictionary in _unlock_bursts:
			var dur: float = maxf(0.01, float(burst.get("duration", 0.35)))
			var bt: float = clampf(float(burst.get("elapsed", 0.0)) / dur, 0.0, 1.0)
			var b_pos_s: Vector2 = _world_to_screen(burst["pos"] as Vector2)
			var is_m: bool = bool(burst.get("mastery", false))
			var max_r: float = (68.0 if is_m else 44.0) * clampf(zoom, 0.7, 1.3)
			var cur_r: float = lerpf(12.0 * zoom, max_r, 1.0 - pow(1.0 - bt, 2.0))
			var b_col: Color = UITheme.COLOR_BRASS_BRIGHT if is_m else UITheme.COLOR_VIOLET
			b_col.a = (1.0 - bt) * 0.92
			draw_arc(b_pos_s, cur_r, 0.0, TAU, 32, b_col, (3.2 if is_m else 2.2) * (1.0 - bt * 0.5), true)

		# 7. Planned Route Total SP Badge (next to hovered/focused target)
		if font != null and not planned_path.is_empty() and node_positions.has(planned_target_id):
			var target_s: Vector2 = _world_to_screen(node_positions[planned_target_id] as Vector2)
			var can_afford_route: bool = skill_tree != null and skill_tree.skill_points >= planned_cost
			var badge_txt: String = "Route: %d SP" % planned_cost if can_afford_route else "Route: %d SP (Need +%d)" % [planned_cost, planned_cost - (skill_tree.skill_points if skill_tree != null else 0)]
			var text_sz: Vector2 = font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var b_pos: Vector2 = target_s + Vector2(22.0, -28.0)
			b_pos.x = clampf(b_pos.x, 8.0, maxf(8.0, size.x - text_sz.x - 22.0))
			b_pos.y = clampf(b_pos.y, 20.0, maxf(20.0, size.y - 12.0))
			var pill_rect := Rect2(b_pos - Vector2(6.0, 14.0), Vector2(text_sz.x + 14.0, 20.0))
			draw_rect(pill_rect, UITheme.COLOR_OBSIDIAN, true)
			draw_rect(pill_rect, UITheme.COLOR_BRASS_BRIGHT if can_afford_route else UITheme.COLOR_VIOLET, false, 1.5)
			draw_string(font, b_pos, badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.COLOR_PARCHMENT)

		# 7b. Compact Floating Hover Tooltip near hovered_node_id
		if font != null and not hovered_node_id.is_empty() and SkillTreeScript.NODES.has(hovered_node_id) and node_positions.has(hovered_node_id):
			var h_nd: Dictionary = SkillTreeScript.NODES[hovered_node_id] as Dictionary
			var h_name: String = String(h_nd.get("name", hovered_node_id)).replace("KEYSTONE: ", "★ ")
			var h_tier: int = int(h_nd.get("tier", 1))
			var h_cost: int = int(h_nd.get("cost", 1))
			var h_un: bool = skill_tree != null and skill_tree.has_skill(hovered_node_id)
			var h_ok: bool = skill_tree != null and bool(skill_tree.can_unlock(hovered_node_id, creative_mode).get("ok", false))
			var h_cost_lbl: String = "Free" if creative_mode else ("%d SP" % h_cost)
			var h_sub: String = "✓ UNLOCKED · Tier %d" % h_tier if h_un else ("READY · %s · Tier %d" % [h_cost_lbl, h_tier] if h_ok else "LOCKED · %s · Tier %d" % [h_cost_lbl, h_tier])
			var sz1: Vector2 = font.get_string_size(h_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var sz2: Vector2 = font.get_string_size(h_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var box_w: float = maxf(sz1.x, sz2.x) + 18.0
			var box_h: float = 40.0
			var h_screen: Vector2 = _world_to_screen(node_positions[hovered_node_id] as Vector2)
			var tip_pos: Vector2 = h_screen + Vector2(22.0, 14.0)
			tip_pos.x = clampf(tip_pos.x, 8.0, maxf(8.0, size.x - box_w - 8.0))
			tip_pos.y = clampf(tip_pos.y, 8.0, maxf(8.0, size.y - box_h - 8.0))
			var tip_rect := Rect2(tip_pos, Vector2(box_w, box_h))
			draw_rect(tip_rect, Color(UITheme.COLOR_OBSIDIAN.r, UITheme.COLOR_OBSIDIAN.g, UITheme.COLOR_OBSIDIAN.b, 0.94), true)
			draw_rect(tip_rect, UITheme.COLOR_BRASS_BRIGHT if (h_un or h_ok) else UITheme.COLOR_BRASS, false, 1.5)
			draw_string(font, tip_pos + Vector2(9.0, 16.0), h_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.COLOR_PARCHMENT)
			var sub_col: Color = UITheme.COLOR_BRASS_BRIGHT if h_un else (UITheme.COLOR_EMERALD if h_ok else UITheme.COLOR_TEXT_SECONDARY)
			draw_string(font, tip_pos + Vector2(9.0, 32.0), h_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sub_col)

		# 8. Canvas Focus / Perimeter Frame (2px #EAE0CC on keyboard/gamepad focus)
		if has_focus():
			draw_rect(rect.grow(-1.0), UITheme.COLOR_PARCHMENT, false, float(UITheme.FOCUS_RING_WIDTH))
		else:
			draw_rect(rect.grow(-0.5), UITheme.COLOR_BRASS_BRIGHT if high_contrast else Color(0.784, 0.608, 0.235, 0.65), false, 2.0 if high_contrast else 1.0)

	func _draw_branch_emblem(bkey: String, branch_idx: int, mastered: bool) -> void:
		var base_deg: float = -90.0 + float(branch_idx) * 72.0
		var rad: float = deg_to_rad(base_deg)
		var dir: Vector2 = Vector2(cos(rad), sin(rad))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var center_w: Vector2 = dir * 310.0
		var center_s: Vector2 = _world_to_screen(center_w)
		var dim: bool = active_branch_filter != "all" and active_branch_filter != bkey

		var pulse: float = 1.0 if reduced_motion else (0.85 + 0.15 * sin(_anim_time * 2.4 + float(branch_idx)))
		var alpha: float = (0.72 * pulse if mastered else 0.16) * (0.35 if dim else 1.0)
		var col_main: Color = Color(UITheme.COLOR_BRASS_BRIGHT.r, UITheme.COLOR_BRASS_BRIGHT.g, UITheme.COLOR_BRASS_BRIGHT.b, alpha)
		var col_violet: Color = Color(UITheme.COLOR_VIOLET.r, UITheme.COLOR_VIOLET.g, UITheme.COLOR_VIOLET.b, alpha * (0.95 if mastered else 0.55))

		if mastered:
			draw_circle(center_s, 118.0 * zoom, Color(UITheme.COLOR_VIOLET.r, UITheme.COLOR_VIOLET.g, UITheme.COLOR_VIOLET.b, 0.12 * pulse))
			draw_arc(center_s, 108.0 * zoom, 0.0, TAU, 36, col_violet, 2.2 * zoom, true)

		var u: Vector2 = dir * (48.0 * zoom)
		var v: Vector2 = perp * (48.0 * zoom)
		var lw: float = (2.4 if mastered else 1.4) * clampf(zoom, 0.7, 1.3)

		match bkey:
			"combat":
				# Vanguard Shield + Greatsword crest
				var pts: PackedVector2Array = PackedVector2Array([
					center_s + u * 1.15,
					center_s + v * 0.9 + u * 0.35,
					center_s - u * 1.15,
					center_s - v * 0.9 + u * 0.35,
					center_s + u * 1.15
				])
				draw_polyline(pts, col_main, lw, true)
				draw_line(center_s - u * 1.35, center_s + u * 1.35, col_violet, lw, true)
				draw_line(center_s - v * 0.65 - u * 0.25, center_s + v * 0.65 - u * 0.25, col_main, lw, true)
			"grapple":
				# Twin Hook-Claw Crescent & Pendulum Arc
				draw_arc(center_s, 54.0 * zoom, rad - 1.1, rad + 1.1, 20, col_main, lw, true)
				draw_line(center_s - u * 0.9, center_s + u * 0.8 + v * 0.7, col_violet, lw, true)
				draw_line(center_s - u * 0.9, center_s + u * 0.8 - v * 0.7, col_violet, lw, true)
				draw_circle(center_s - u * 0.9, 6.0 * zoom, col_main)
			"waypoint":
				# Astral Compass Rose
				var rose: PackedVector2Array = PackedVector2Array([
					center_s + u * 1.3, center_s + (u + v) * 0.32,
					center_s + v * 1.1, center_s + (-u + v) * 0.32,
					center_s - u * 1.3, center_s + (-u - v) * 0.32,
					center_s - v * 1.1, center_s + (u - v) * 0.32,
					center_s + u * 1.3
				])
				draw_polyline(rose, col_main, lw, true)
				draw_arc(center_s, 28.0 * zoom, 0.0, TAU, 24, col_violet, lw, true)
			"arcane":
				# Hexagonal Spell-Matrix & Twin Orbit Rings
				var hex_pts: PackedVector2Array = PackedVector2Array()
				for k: int in range(7):
					var ha: float = rad + float(k) * (TAU / 6.0)
					hex_pts.append(center_s + Vector2(cos(ha), sin(ha)) * (52.0 * zoom))
				draw_polyline(hex_pts, col_violet, lw, true)
				draw_arc(center_s, 30.0 * zoom, 0.0, TAU, 24, col_main, lw, true)
			"aura":
				# Sovereign Crown & Observation Diamond
				var crown: PackedVector2Array = PackedVector2Array([
					center_s - v * 0.9 - u * 0.4,
					center_s - v * 0.55 + u * 0.7,
					center_s,
					center_s + v * 0.55 + u * 0.7,
					center_s + v * 0.9 - u * 0.4,
					center_s - v * 0.9 - u * 0.4
				])
				draw_polyline(crown, col_main, lw, true)
				draw_arc(center_s + u * 0.1, 18.0 * zoom, 0.0, TAU, 20, col_violet, lw, true)

		var badge_pos: Vector2 = _world_to_screen(dir * 548.0)
		var label_font: Font = get_theme_default_font()
		if label_font == null:
			label_font = ThemeDB.fallback_font
		if label_font != null:
			var b_title: String = String(BRANCH_SHORT_LABELS.get(bkey, bkey)).to_upper()
			if mastered:
				b_title += " ★ MASTERED"
			var b_sz: Vector2 = label_font.get_string_size(b_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var draw_b_col: Color = UITheme.COLOR_BRASS_BRIGHT if mastered else Color(UITheme.COLOR_TEXT_SECONDARY.r, UITheme.COLOR_TEXT_SECONDARY.g, UITheme.COLOR_TEXT_SECONDARY.b, 0.32 if dim else 0.75)
			draw_string(label_font, badge_pos - Vector2(b_sz.x * 0.5, -4.0), b_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, draw_b_col)

	func _draw_conduit_curve(p0: Vector2, p3: Vector2, unlocked: bool, available: bool, planned: bool, alpha_mult: float) -> void:
		var delta_p: Vector2 = p3 - p0
		var dist: float = delta_p.length()
		if dist < 2.0:
			return
		var mid_r: Vector2 = (p0 + p3) * 0.5
		var origin_s: Vector2 = _world_to_screen(Vector2.ZERO)
		var radial_dir: Vector2 = (mid_r - origin_s).normalized()
		if radial_dir.length_squared() < 0.01:
			radial_dir = delta_p.normalized()
		var p1: Vector2 = p0 + radial_dir * (dist * 0.34)
		var p2: Vector2 = p3 - delta_p.normalized() * (dist * 0.28)

		var segs: int = 16
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(segs + 1):
			var t: float = float(i) / float(segs)
			pts.append(_eval_bezier(p0, p1, p2, p3, t))

		if planned:
			var glow_col := Color(UITheme.COLOR_VIOLET.r, UITheme.COLOR_VIOLET.g, UITheme.COLOR_VIOLET.b, 0.65 * alpha_mult)
			var core_col := Color(UITheme.COLOR_BRASS_BRIGHT.r, UITheme.COLOR_BRASS_BRIGHT.g, UITheme.COLOR_BRASS_BRIGHT.b, 0.98 * alpha_mult)
			draw_polyline(pts, glow_col, 6.0 * clampf(zoom, 0.7, 1.25), true)
			draw_polyline(pts, core_col, 2.6 * clampf(zoom, 0.7, 1.25), true)
			var pulse_t: float = 0.55 if reduced_motion else fposmod(_anim_time * 0.85, 1.0)
			var pulse_pos: Vector2 = _eval_bezier(p0, p1, p2, p3, pulse_t)
			draw_circle(pulse_pos, 4.8 * clampf(zoom, 0.75, 1.3), UITheme.COLOR_PARCHMENT)
			return

		if unlocked:
			var halo := Color(UITheme.COLOR_VIOLET.r, UITheme.COLOR_VIOLET.g, UITheme.COLOR_VIOLET.b, 0.42 * alpha_mult)
			var core := Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.95 * alpha_mult)
			draw_polyline(pts, halo, 4.4 * clampf(zoom, 0.7, 1.25), true)
			draw_polyline(pts, core, 2.3 * clampf(zoom, 0.7, 1.25), true)
			return

		if available:
			var avail_col := Color(UITheme.COLOR_BRASS.r, UITheme.COLOR_BRASS.g, UITheme.COLOR_BRASS.b, 0.92 * alpha_mult)
			draw_polyline(pts, avail_col, 2.2 * clampf(zoom, 0.7, 1.25), true)
			# Directional chevron so "available" is unmistakable even without hue
			var tip: Vector2 = _eval_bezier(p0, p1, p2, p3, 0.60)
			var prev_p: Vector2 = _eval_bezier(p0, p1, p2, p3, 0.52)
			var fwd: Vector2 = (tip - prev_p).normalized()
			var side: Vector2 = Vector2(-fwd.y, fwd.x)
			var chev_sz: float = 5.5 * clampf(zoom, 0.75, 1.2)
			draw_line(tip, tip - fwd * chev_sz + side * (chev_sz * 0.65), avail_col, 1.8, true)
			draw_line(tip, tip - fwd * chev_sz - side * (chev_sz * 0.65), avail_col, 1.8, true)
			return

		# State 1: Locked -> Dashed low-alpha #9B9280 line (never color alone)
		var locked_col := Color(UITheme.COLOR_TEXT_DISABLED.r, UITheme.COLOR_TEXT_DISABLED.g, UITheme.COLOR_TEXT_DISABLED.b, 0.36 * alpha_mult)
		for i: int in range(0, pts.size() - 1, 2):
			draw_line(pts[i], pts[i + 1], locked_col, 1.5, true)

	func _eval_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
		var u: float = 1.0 - t
		return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3

	func _draw_skill_node(nid: String, nd: Dictionary, planned_set: Dictionary, font: Font) -> void:
		var s_pos: Vector2 = _world_to_screen(node_positions[nid] as Vector2)
		var tier_val: int = int(nd.get("tier", 1))
		var bkey: String = String(nd.get("branch", "combat"))
		var is_unlocked: bool = skill_tree != null and skill_tree.has_skill(nid)
		var is_avail: bool = skill_tree != null and bool(skill_tree.can_unlock(nid, creative_mode).get("ok", false))
		var is_planned: bool = planned_set.has(nid)
		var is_selected: bool = nid == selected_node_id
		var is_hovered: bool = nid == hovered_node_id
		var is_matched: bool = filter_active and matched_nodes.has(nid)

		var dim: bool = false
		if filter_active and not is_matched and not is_selected and not is_planned:
			dim = true
		elif active_branch_filter != "all" and bkey != active_branch_filter and not is_selected and not is_planned:
			dim = true
		var alpha: float = 0.28 if dim else 1.0

		var base_r: float = 18.0 if tier_val == 1 else (16.0 if tier_val == 2 else (17.0 if tier_val == 3 else 23.0))
		var r: float = base_r * clampf(zoom, 0.65, 1.32)

		var fill_col: Color = UITheme.COLOR_OBSIDIAN
		var rim_col: Color = UITheme.COLOR_TEXT_DISABLED
		var rim_w: float = 1.6

		if is_unlocked:
			fill_col = UITheme.COLOR_BRASS
			rim_col = UITheme.COLOR_BRASS_BRIGHT
			rim_w = 2.4
		elif is_planned:
			fill_col = Color("#2A1F40")
			rim_col = UITheme.COLOR_VIOLET
			rim_w = 2.6
		elif is_avail:
			fill_col = UITheme.COLOR_ELEVATED
			rim_col = UITheme.COLOR_BRASS_BRIGHT
			rim_w = 2.2
		else:
			fill_col = UITheme.COLOR_OBSIDIAN
			rim_col = UITheme.COLOR_TEXT_DISABLED
			rim_w = 1.6

		fill_col.a *= alpha
		rim_col.a *= alpha

		# Outer halos (Search Match / Planned / Selected / Hovered)
		if is_matched:
			draw_arc(s_pos, r + 6.5, 0.0, TAU, 28, Color(UITheme.COLOR_CYAN.r, UITheme.COLOR_CYAN.g, UITheme.COLOR_CYAN.b, 0.92), 2.2, true)
		if is_planned:
			draw_arc(s_pos, r + 4.5, 0.0, TAU, 28, Color(UITheme.COLOR_BRASS_BRIGHT.r, UITheme.COLOR_BRASS_BRIGHT.g, UITheme.COLOR_BRASS_BRIGHT.b, 0.85 * alpha), 1.8, true)
		if is_hovered and not is_selected:
			draw_arc(s_pos, r + 5.5, 0.0, TAU, 28, UITheme.COLOR_BRASS_BRIGHT, 1.8, true)
		if is_selected:
			draw_arc(s_pos, r + 7.5, 0.0, TAU, 32, UITheme.COLOR_PARCHMENT, float(UITheme.FOCUS_RING_WIDTH), true)

		# Node Silhouette Geometry by Tier (Never color alone)
		var poly: PackedVector2Array = _build_tier_polygon(s_pos, r, tier_val)
		draw_colored_polygon(poly, fill_col)
		var closed_poly: PackedVector2Array = poly.duplicate()
		closed_poly.append(poly[0])
		draw_polyline(closed_poly, rim_col, rim_w, true)

		if is_avail and not is_unlocked:
			draw_arc(s_pos, r * 0.64, 0.0, TAU, 20, Color(UITheme.COLOR_VIOLET.r, UITheme.COLOR_VIOLET.g, UITheme.COLOR_VIOLET.b, 0.85 * alpha), 1.6, true)

		# Non-Color State Glyph inside node
		if is_unlocked:
			var g_col := Color(UITheme.COLOR_OBSIDIAN.r, UITheme.COLOR_OBSIDIAN.g, UITheme.COLOR_OBSIDIAN.b, alpha)
			var chk := PackedVector2Array([
				s_pos + Vector2(-r * 0.34, 0.0),
				s_pos + Vector2(-r * 0.08, r * 0.28),
				s_pos + Vector2(r * 0.36, -r * 0.28)
			])
			draw_polyline(chk, g_col, 2.3, true)
		elif is_avail:
			var p_col := Color(UITheme.COLOR_PARCHMENT.r, UITheme.COLOR_PARCHMENT.g, UITheme.COLOR_PARCHMENT.b, alpha)
			draw_line(s_pos - Vector2(r * 0.26, 0.0), s_pos + Vector2(r * 0.26, 0.0), p_col, 2.0, true)
			draw_line(s_pos - Vector2(0.0, r * 0.26), s_pos + Vector2(0.0, r * 0.26), p_col, 2.0, true)
		else:
			# Crisp Padlock Silhouette
			var l_col := Color(UITheme.COLOR_TEXT_DISABLED.r, UITheme.COLOR_TEXT_DISABLED.g, UITheme.COLOR_TEXT_DISABLED.b, 0.90 * alpha)
			var bw: float = r * 0.44
			var bh: float = r * 0.34
			draw_arc(s_pos + Vector2(0.0, -bh * 0.25), bw * 0.34, PI, TAU, 10, l_col, 1.4, true)
			draw_rect(Rect2(s_pos + Vector2(-bw * 0.5, -bh * 0.2), Vector2(bw, bh)), l_col, false, 1.4)

		# Selective readable label under key nodes or when zoomed in
		var show_lbl: bool = zoom >= 0.78 or tier_val == 1 or tier_val == 4 or is_selected or is_hovered or is_matched
		if show_lbl and alpha > 0.35 and font != null:
			var short_name: String = String(nd.get("name", nid)).replace("KEYSTONE: ", "★ ")
			if zoom < 0.72 and tier_val == 1 and not is_selected and not is_hovered and not is_matched:
				short_name = String(BRANCH_SHORT_LABELS.get(bkey, short_name))
			var l_sz: Vector2 = font.get_string_size(short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var l_pos: Vector2 = s_pos + Vector2(-l_sz.x * 0.5, r + 15.0)
			var bg_r := Rect2(l_pos - Vector2(4.0, 11.0), Vector2(l_sz.x + 8.0, 15.0))
			draw_rect(bg_r, Color(0.071, 0.078, 0.102, 0.86 * alpha), true)
			var txt_col: Color = UITheme.COLOR_BRASS_BRIGHT if is_unlocked else (UITheme.COLOR_PARCHMENT if (is_avail or is_selected or is_matched) else UITheme.COLOR_TEXT_SECONDARY)
			txt_col.a *= alpha
			draw_string(font, l_pos, short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, txt_col)

	func _build_tier_polygon(center: Vector2, r: float, tier_val: int) -> PackedVector2Array:
		var pts := PackedVector2Array()
		match tier_val:
			1:
				# Octagon
				for i: int in range(8):
					var a: float = PI / 8.0 + float(i) * (TAU / 8.0)
					pts.append(center + Vector2(cos(a), sin(a)) * r)
			2:
				# Smooth Circle (20 segments)
				for i: int in range(20):
					var a: float = float(i) * (TAU / 20.0)
					pts.append(center + Vector2(cos(a), sin(a)) * r)
			3:
				# Rotated Diamond
				pts.append(center + Vector2(0.0, -r * 1.12))
				pts.append(center + Vector2(r * 1.12, 0.0))
				pts.append(center + Vector2(0.0, r * 1.12))
				pts.append(center + Vector2(-r * 1.12, 0.0))
			_:
				# Tier 4 Keystone: 8-Pointed Astral Star
				for i: int in range(16):
					var a: float = -PI * 0.5 + float(i) * (TAU / 16.0)
					var rad_v: float = r if (i % 2 == 0) else (r * 0.52)
					pts.append(center + Vector2(cos(a), sin(a)) * rad_v)
		return pts
