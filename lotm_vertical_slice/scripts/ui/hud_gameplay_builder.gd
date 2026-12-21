class_name HUDGameplayBuilder
extends RefCounted

## Builds and updates the minimal Genshin/WuWa/Elden Ring style exploration & combat HUD.
## All _process updates are change-cached / timer-throttled to avoid per-frame string allocations.

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const BillboardHelper := preload("res://scripts/rendering/billboard_label_helper.gd")

const COMPASS_DIRS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const TOAST_MAX_LINES: int = 3
const TOAST_TTL_SEC: float = 6.5
const TOAST_FADE_SEC: float = 1.2
const FIRST_TIME_TIP_DURATION: float = 10.0
const SKILL_IDS: Array[String] = ["Z", "X", "C", "V", "F"]
const SKILL_NAMES: Dictionary = {
	"Z": "Skill 1",
	"X": "Skill 2",
	"C": "Skill 3",
	"V": "Bloodline",
	"F": "Parry"
}
const SKILL_COLORS: Dictionary = {
	"Z": UITheme.COLOR_VIOLET,
	"X": UITheme.COLOR_VIOLET,
	"C": UITheme.COLOR_VIOLET,
	"V": UITheme.COLOR_EMERALD,
	"F": UITheme.COLOR_BRASS
}

var _cached_compass_key: String = ""
var _cached_seq_rank: int = -999
var _cached_pathway: String = ""
var _cached_aura_key: String = ""
var _cached_hp_int: int = -1
var _cached_max_hp_int: int = -1
var _cached_sta_int: int = -1
var _cached_max_sta_int: int = -1
var _cached_spi_int: int = -1
var _cached_max_spi_int: int = -1
var _cached_status_key: String = ""
var _cached_stat_pts: int = -1
var _cached_hotbar_names: Array[String] = ["", "", "", ""]
var _cached_active_slot: int = -1
var _cached_skill_texts: Dictionary = {}
var _cached_target_key: String = ""
var _cached_prompt_key: String = ""
var _cached_weather_key: String = ""
var _cached_skill_row_visible: bool = false

var _compass_accum: float = 1.0
var _weather_accum: float = 1.0
var _interact_accum: float = 1.0
var _skill_accum: float = 0.2
var _exclusion_accum: float = 0.5
var _combat_context_timer: float = 0.0

var _toast_entries: Array[Dictionary] = []
var _controls_tip_remaining: float = 0.0
var _controls_tip_shown_once: bool = false
var _controls_manual_toggle: bool = false
var _last_skill_cd_nonzero: bool = false


var _fruit_row_box: VBoxContainer = null
var _fruit_header_label: Label = null
var _fruit_xp_bar: ProgressBar = null
var _fruit_skills_label: Label = null
var _fruit_sea_warn_label: Label = null
var _cached_fruit_key: String = ""
var _fruit_accum: float = 0.25

var _insomnia_warn_label: Label = null
var _cached_insomnia_key: String = ""
var _insomnia_accum: float = 0.25


func build_all(hud: HUDController) -> void:
	_build_vitals_cluster(hud)
	_build_top_compass_and_target(hud)
	_build_banner_toast(hud)
	_build_minimap_and_menu_btn(hud)
	_build_crosshair_and_prompt(hud)
	_build_hotbar_panel(hud)
	_build_bottom_corners(hud)


func _build_vitals_cluster(hud: HUDController) -> void:
	hud._tl_cluster = VBoxContainer.new()
	hud._tl_cluster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._tl_cluster.offset_left = 14.0
	hud._tl_cluster.offset_top = 10.0
	hud._tl_cluster.offset_right = 270.0
	hud._tl_cluster.offset_bottom = 98.0
	hud._tl_cluster.add_theme_constant_override("separation", 4)
	hud._tl_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud._tl_cluster)
	hud._tl_cluster.resized.connect(func():
		if hud.loop_hud != null and hud.loop_hud.visible:
			hud._update_core_loop_visibility()
	)

	hud.vitals_panel = PanelContainer.new()
	hud.vitals_panel.custom_minimum_size = Vector2(256.0, 0.0)
	var vit_v := VBoxContainer.new()
	vit_v.add_theme_constant_override("separation", 3)

	_build_crest_row(hud, vit_v)
	_build_vital_bars(hud, vit_v)
	_build_weather_row(hud, vit_v)
	_build_fruit_row(vit_v)
	_build_insomnia_row(vit_v)

	hud.vitals_panel.add_child(vit_v)
	hud._tl_cluster.add_child(hud.vitals_panel)

	hud.perf_stats_panel = PanelContainer.new()
	hud.perf_stats_panel.visible = false
	hud.perf_stats_label = Label.new()
	hud.perf_stats_label.text = "PERF: -- FPS"
	hud.perf_stats_label.add_theme_font_size_override("font_size", 11)
	hud.perf_stats_panel.add_child(hud.perf_stats_label)
	hud._tl_cluster.add_child(hud.perf_stats_panel)


func _build_crest_row(hud: HUDController, vit_v: VBoxContainer) -> void:
	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 5)

	hud.sequence_crest_panel = PanelContainer.new()
	hud.sequence_crest_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var crest_box := HBoxContainer.new()
	crest_box.add_theme_constant_override("separation", 4)
	crest_box.add_child(UITheme.make_icon_rect("star", 12.0, UITheme.COLOR_BRASS_BRIGHT))
	hud.sequence_crest_label = Label.new()
	hud.sequence_crest_label.text = "MORTAL"
	hud.sequence_crest_label.clip_text = true
	hud.sequence_crest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_display_font(hud.sequence_crest_label, 11, UITheme.COLOR_BRASS_BRIGHT)
	crest_box.add_child(hud.sequence_crest_label)
	hud.sequence_crest_panel.add_child(crest_box)
	crest_row.add_child(hud.sequence_crest_panel)

	hud.aura_pill_panel = PanelContainer.new()
	hud.aura_pill_panel.visible = false
	hud.aura_pill_label = Label.new()
	hud.aura_pill_label.text = "Aura"
	hud.aura_pill_label.add_theme_font_size_override("font_size", 10)
	hud.aura_pill_panel.add_child(hud.aura_pill_label)
	crest_row.add_child(hud.aura_pill_panel)
	vit_v.add_child(crest_row)


func _build_vital_bars(hud: HUDController, vit_v: VBoxContainer) -> void:
	var bars_grid := GridContainer.new()
	bars_grid.columns = 3
	bars_grid.add_theme_constant_override("h_separation", 6)
	bars_grid.add_theme_constant_override("v_separation", 2)

	var hp_pair: Array = _make_vital_row(bars_grid, "HP", 10.0, true, hud)
	hud.hp_bar = hp_pair[0] as ProgressBar
	hud.hp_val_label = hp_pair[1] as Label

	var sta_pair: Array = _make_vital_row(bars_grid, "STA", 5.0, false, hud)
	hud.stamina_bar = sta_pair[0] as ProgressBar
	hud.stamina_val_label = sta_pair[1] as Label

	var spi_pair: Array = _make_vital_row(bars_grid, "SPI", 5.0, false, hud)
	hud.spirit_bar = spi_pair[0] as ProgressBar
	hud.spirit_val_label = spi_pair[1] as Label
	vit_v.add_child(bars_grid)


func _make_vital_row(grid: GridContainer, tag: String, bar_h: float, with_ghost: bool, hud: HUDController) -> Array:
	var k_lbl := Label.new()
	k_lbl.text = tag
	k_lbl.custom_minimum_size = Vector2(26.0, bar_h + 2.0)
	k_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	k_lbl.add_theme_font_size_override("font_size", 10)
	k_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	UITheme.apply_hud_shadow(k_lbl)
	grid.add_child(k_lbl)

	var bar: ProgressBar
	if with_ghost:
		var wrap := Control.new()
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.custom_minimum_size = Vector2(138.0, bar_h)
		hud.hp_ghost_bar = ProgressBar.new()
		hud.hp_ghost_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud.hp_ghost_bar.show_percentage = false
		hud.hp_ghost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(hud.hp_ghost_bar)

		bar = ProgressBar.new()
		bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		bar.show_percentage = false
		wrap.add_child(bar)
		grid.add_child(wrap)
	else:
		bar = ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(138.0, bar_h)
		bar.show_percentage = false
		grid.add_child(bar)

	var v_lbl := Label.new()
	v_lbl.text = "100/100"
	v_lbl.custom_minimum_size = Vector2(58.0, bar_h + 2.0)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v_lbl.add_theme_font_size_override("font_size", 10)
	UITheme.apply_hud_shadow(v_lbl)
	grid.add_child(v_lbl)
	return [bar, v_lbl]


func _build_weather_row(hud: HUDController, vit_v: VBoxContainer) -> void:
	hud.weather_pill_panel = PanelContainer.new()
	var w_v := VBoxContainer.new()
	w_v.add_theme_constant_override("separation", 1)
	hud.weather_title_label = Label.new()
	hud.weather_title_label.text = "Clear Skies"
	hud.weather_title_label.add_theme_font_size_override("font_size", 10)
	UITheme.apply_hud_shadow(hud.weather_title_label)
	w_v.add_child(hud.weather_title_label)

	hud.weather_detail_label = Label.new()
	hud.weather_detail_label.text = ""
	hud.weather_detail_label.visible = false
	hud.weather_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.weather_detail_label.add_theme_font_size_override("font_size", 10)
	hud.weather_detail_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	w_v.add_child(hud.weather_detail_label)
	hud.weather_pill_panel.add_child(w_v)
	vit_v.add_child(hud.weather_pill_panel)


func _build_top_compass_and_target(hud: HUDController) -> void:
	hud.top_panel = PanelContainer.new()
	hud.top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.top_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.top_panel.offset_left = -190.0
	hud.top_panel.offset_right = 190.0
	hud.top_panel.offset_top = 10.0
	hud.top_panel.offset_bottom = 38.0
	hud.compass_label = Label.new()
	hud.compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.compass_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.compass_label.clip_text = false
	UITheme.apply_bold_font(hud.compass_label, 12, UITheme.COLOR_PARCHMENT)
	UITheme.apply_hud_shadow(hud.compass_label)
	hud.top_panel.add_child(hud.compass_label)
	hud.add_child(hud.top_panel)

	hud.target_panel = PanelContainer.new()
	hud.target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.target_panel.offset_left = -200.0
	hud.target_panel.offset_right = 200.0
	hud.target_panel.offset_top = 44.0
	hud.target_panel.offset_bottom = 106.0
	hud.target_panel.visible = false

	var target_v := VBoxContainer.new()
	target_v.add_theme_constant_override("separation", 3)
	hud.target_name_label = Label.new()
	hud.target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hud.target_name_label, 13, UITheme.COLOR_PARCHMENT)
	target_v.add_child(hud.target_name_label)

	var t_bar_wrap := Control.new()
	t_bar_wrap.custom_minimum_size = Vector2(0.0, 12.0)
	t_bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.target_health_ghost_bar = ProgressBar.new()
	hud.target_health_ghost_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.target_health_ghost_bar.show_percentage = false
	hud.target_health_ghost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_bar_wrap.add_child(hud.target_health_ghost_bar)

	hud.target_health_bar = ProgressBar.new()
	hud.target_health_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.target_health_bar.show_percentage = false
	t_bar_wrap.add_child(hud.target_health_bar)
	target_v.add_child(t_bar_wrap)

	hud.target_status_label = Label.new()
	hud.target_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.target_status_label.add_theme_font_size_override("font_size", 11)
	hud.target_status_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	UITheme.apply_hud_shadow(hud.target_status_label)
	target_v.add_child(hud.target_status_label)
	hud.target_panel.add_child(target_v)
	hud.add_child(hud.target_panel)


func _build_banner_toast(hud: HUDController) -> void:
	hud.banner_toast_panel = PanelContainer.new()
	hud.banner_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.banner_toast_panel.offset_left = -210.0
	hud.banner_toast_panel.offset_right = 210.0
	hud.banner_toast_panel.offset_top = 44.0
	hud.banner_toast_panel.offset_bottom = 98.0
	hud.banner_toast_panel.visible = false
	hud.banner_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bt_v := VBoxContainer.new()
	bt_v.add_theme_constant_override("separation", 2)
	bt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.banner_toast_title_label = Label.new()
	hud.banner_toast_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hud.banner_toast_title_label, 13, UITheme.COLOR_BRASS_BRIGHT)
	bt_v.add_child(hud.banner_toast_title_label)

	hud.banner_toast_sub_label = Label.new()
	hud.banner_toast_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.banner_toast_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.banner_toast_sub_label.add_theme_font_size_override("font_size", 11)
	bt_v.add_child(hud.banner_toast_sub_label)
	hud.banner_toast_panel.add_child(bt_v)
	hud.add_child(hud.banner_toast_panel)


func _build_minimap_and_menu_btn(hud: HUDController) -> void:
	hud.minimap_panel = PanelContainer.new()
	hud.minimap_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud.minimap_panel.offset_left = -136.0
	hud.minimap_panel.offset_right = -12.0
	hud.minimap_panel.offset_top = 10.0
	hud.minimap_panel.offset_bottom = 146.0

	var mm_v := VBoxContainer.new()
	mm_v.add_theme_constant_override("separation", 2)
	hud.minimap_image = Image.create(96, 96, false, Image.FORMAT_RGB8)
	hud.minimap_image.fill(Color(0.14, 0.24, 0.20))
	hud.minimap_texture = ImageTexture.create_from_image(hud.minimap_image)

	hud.minimap_tex_rect = TextureRect.new()
	hud.minimap_tex_rect.texture = hud.minimap_texture
	hud.minimap_tex_rect.custom_minimum_size = Vector2(106.0, 106.0)
	hud.minimap_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud.minimap_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud.minimap_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud._minimap_chevron = hud.create_minimap_chevron()
	hud.minimap_tex_rect.add_child(hud._minimap_chevron)
	mm_v.add_child(hud.minimap_tex_rect)

	hud.minimap_footer_label = Label.new()
	hud.minimap_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.minimap_footer_label.add_theme_font_size_override("font_size", 10)
	hud.minimap_footer_label.text = "[0, 0]"
	UITheme.apply_hud_shadow(hud.minimap_footer_label)
	mm_v.add_child(hud.minimap_footer_label)
	hud.minimap_panel.add_child(mm_v)
	hud.add_child(hud.minimap_panel)

	hud.esc_menu_btn = Button.new()
	hud.esc_menu_btn.text = ""
	hud.esc_menu_btn.tooltip_text = "Menu [Esc]"
	hud.esc_menu_btn.set_meta("compact_toggle", true)
	hud.esc_menu_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud.esc_menu_btn.offset_left = -176.0
	hud.esc_menu_btn.offset_right = -142.0
	hud.esc_menu_btn.offset_top = 10.0
	hud.esc_menu_btn.offset_bottom = 44.0
	hud.esc_menu_btn.custom_minimum_size = Vector2(34.0, 34.0)
	hud.esc_menu_btn.visible = false
	UITheme.apply_button_icon(hud.esc_menu_btn, "gear", 18)
	hud.esc_menu_btn.pressed.connect(func():
		hud.open_settings_page("general")
	)
	hud.add_child(hud.esc_menu_btn)


func _build_crosshair_and_prompt(hud: HUDController) -> void:
	hud.crosshair_label = Label.new()
	hud.crosshair_label.text = "+"
	hud.crosshair_label.set_anchors_preset(Control.PRESET_CENTER)
	hud.crosshair_label.offset_left = -8.0
	hud.crosshair_label.offset_top = -12.0
	UITheme.apply_hud_shadow(hud.crosshair_label)
	hud.add_child(hud.crosshair_label)

	hud.interact_prompt_panel = PanelContainer.new()
	hud.interact_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.interact_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.interact_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.interact_prompt_panel.offset_left = -180.0
	hud.interact_prompt_panel.offset_right = 180.0
	hud.interact_prompt_panel.offset_bottom = -94.0
	hud.interact_prompt_panel.offset_top = -128.0
	hud.interact_prompt_panel.visible = false
	hud.interact_prompt_label = Label.new()
	hud.interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.interact_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_bold_font(hud.interact_prompt_label, 13, UITheme.COLOR_BRASS_BRIGHT)
	UITheme.apply_hud_shadow(hud.interact_prompt_label)
	hud.interact_prompt_panel.add_child(hud.interact_prompt_label)
	hud.add_child(hud.interact_prompt_panel)


func _build_hotbar_panel(hud: HUDController) -> void:
	hud.hb_panel = PanelContainer.new()
	hud.hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.hb_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.hb_panel.offset_left = -250.0
	hud.hb_panel.offset_right = 250.0
	hud.hb_panel.offset_bottom = -10.0
	hud.hb_panel.offset_top = -56.0

	var hb_v := VBoxContainer.new()
	hb_v.add_theme_constant_override("separation", 3)

	hud._skill_row_box = HBoxContainer.new()
	hud._skill_row_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hud._skill_row_box.add_theme_constant_override("separation", 4)
	hud._skill_row_box.visible = false
	hud._skillbar_pills.clear()

	for k_id: String in SKILL_IDS:
		var sp_pan := PanelContainer.new()
		sp_pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sp_v := VBoxContainer.new()
		sp_v.add_theme_constant_override("separation", 1)
		var sp_lbl := Label.new()
		sp_lbl.text = "[%s] READY" % k_id
		sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sp_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		sp_lbl.clip_text = true
		sp_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sp_lbl.max_lines_visible = 1
		sp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_lbl.add_theme_font_size_override("font_size", 10)
		sp_v.add_child(sp_lbl)

		var sp_bar := ProgressBar.new()
		sp_bar.min_value = 0.0
		sp_bar.max_value = 1.0
		sp_bar.value = 1.0
		sp_bar.show_percentage = false
		sp_bar.custom_minimum_size = Vector2(0.0, 3.0)
		sp_v.add_child(sp_bar)
		sp_pan.add_child(sp_v)
		hud._skill_row_box.add_child(sp_pan)
		hud._skillbar_pills[k_id] = {"panel": sp_pan, "label": sp_lbl, "bar": sp_bar, "max_cd": 0.0}
	hb_v.add_child(hud._skill_row_box)

	var hotbar_row := HBoxContainer.new()
	hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_row.add_theme_constant_override("separation", 5)
	hud._hotbar_slot_panels.clear()
	hud._hotbar_slot_labels.clear()
	for slot_idx: int in range(1, 5):
		var slot_pan := PanelContainer.new()
		slot_pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_pan.custom_minimum_size = Vector2(0.0, 34.0)
		var slot_lbl := Label.new()
		slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		slot_lbl.clip_text = true
		slot_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slot_lbl.max_lines_visible = 1
		slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_lbl.text = "[%d]" % slot_idx
		slot_lbl.add_theme_font_size_override("font_size", 11)
		slot_pan.add_child(slot_lbl)
		hotbar_row.add_child(slot_pan)
		hud._hotbar_slot_panels.append(slot_pan)
		hud._hotbar_slot_labels.append(slot_lbl)
	hb_v.add_child(hotbar_row)

	hud.hb_panel.add_child(hb_v)
	hud.add_child(hud.hb_panel)


func _build_bottom_corners(hud: HUDController) -> void:
	hud.bl_panel = PanelContainer.new()
	hud.bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.bl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.bl_panel.offset_left = 14.0
	hud.bl_panel.offset_right = 248.0
	hud.bl_panel.offset_bottom = -10.0
	hud.bl_panel.offset_top = -48.0

	var bl_v := VBoxContainer.new()
	bl_v.add_theme_constant_override("separation", 3)
	hud.stat_points_badge = PanelContainer.new()
	hud.stat_points_badge.visible = false
	hud.stat_points_badge_lbl = Label.new()
	hud.stat_points_badge_lbl.text = "★ Unspent Pts [Tab]"
	hud.stat_points_badge_lbl.add_theme_font_size_override("font_size", 10)
	hud.stat_points_badge.add_child(hud.stat_points_badge_lbl)
	bl_v.add_child(hud.stat_points_badge)

	hud.status_label = Label.new()
	hud.status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.status_label.add_theme_font_size_override("font_size", 11)
	UITheme.apply_hud_shadow(hud.status_label)
	bl_v.add_child(hud.status_label)
	hud.bl_panel.add_child(bl_v)
	hud.add_child(hud.bl_panel)

	hud.br_panel = PanelContainer.new()
	hud.br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hud.br_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.br_panel.offset_right = -14.0
	hud.br_panel.offset_left = -304.0
	hud.br_panel.offset_bottom = -10.0
	hud.br_panel.offset_top = -72.0
	hud.br_panel.visible = false

	var br_v := VBoxContainer.new()
	br_v.add_theme_constant_override("separation", 3)
	hud.controls_legend_label = Label.new()
	hud.controls_legend_label.text = "[1-4] Hotbar · [LMB/RMB] Strike/Aim · [Q] Dodge · [E] Interact\n[N] Tree · [M] Map · [J] Journal · [F1] Controls · [Esc] Menu"
	hud.controls_legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.controls_legend_label.add_theme_font_size_override("font_size", 10)
	hud.controls_legend_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hud.controls_legend_label.visible = false
	br_v.add_child(hud.controls_legend_label)

	hud.log_label = Label.new()
	hud.log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.log_label.add_theme_font_size_override("font_size", 11)
	UITheme.apply_hud_shadow(hud.log_label)
	br_v.add_child(hud.log_label)
	hud.br_panel.add_child(br_v)
	hud.add_child(hud.br_panel)


func on_enter_world(hud: HUDController) -> void:
	invalidate_caches()
	if not _controls_tip_shown_once:
		var allow_tip: bool = hud.settings_system == null or hud.settings_system.show_controls_legend
		_controls_tip_remaining = FIRST_TIME_TIP_DURATION if allow_tip else 0.0
		_controls_tip_shown_once = true


func toggle_controls_tip(hud: HUDController) -> void:
	_controls_manual_toggle = not _controls_manual_toggle
	if not _controls_manual_toggle:
		_controls_tip_remaining = 0.0
	_sync_toast_panel_visibility(hud)


func push_toast(hud: HUDController, safe_msg: String, coalesced: bool) -> void:
	if coalesced and not _toast_entries.is_empty():
		_toast_entries[_toast_entries.size() - 1]["text"] = safe_msg
		_toast_entries[_toast_entries.size() - 1]["remaining"] = TOAST_TTL_SEC
	else:
		_toast_entries.append({"text": safe_msg, "remaining": TOAST_TTL_SEC})
		while _toast_entries.size() > TOAST_MAX_LINES:
			_toast_entries.pop_front()
	_refresh_toast_label(hud)


func _refresh_toast_label(hud: HUDController) -> void:
	if hud.log_label == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	for e: Dictionary in _toast_entries:
		if float(e.get("remaining", 0.0)) > 0.0:
			lines.append(String(e["text"]))
	hud.log_label.text = "\n".join(lines)
	hud.log_label.visible = not lines.is_empty()
	_sync_toast_panel_visibility(hud)


func invalidate_caches() -> void:
	_cached_compass_key = ""
	_cached_seq_rank = -999
	_cached_pathway = ""
	_cached_aura_key = ""
	_cached_hp_int = -1
	_cached_sta_int = -1
	_cached_spi_int = -1
	_cached_status_key = ""
	_cached_stat_pts = -1
	_cached_hotbar_names = ["", "", "", ""]
	_cached_active_slot = -1
	_cached_skill_texts.clear()
	_cached_target_key = ""
	_cached_prompt_key = ""
	_cached_weather_key = ""


func sync_frame(hud: HUDController, delta: float) -> void:
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	var red_motion: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	var cutscene_active: bool = hud._is_cutscene_active()
	var dialogue_playing: bool = hud._is_dialogue_playing()

	_sync_compass(hud, delta)
	_sync_minimap(hud, delta)
	_sync_crest_and_aura(hud)
	_sync_vitals(hud, delta, red_motion)
	_sync_weather(hud, delta, hc)
	_sync_fruit_hud(hud, delta)
	_sync_insomnia_hud(hud, delta)
	_sync_bottom_left_status(hud)
	_sync_hotbar(hud, hc)
	_sync_target_bar(hud, delta, cutscene_active)
	_sync_skills_contextual(hud, delta, hc, red_motion)
	_sync_banner_toast(hud, delta, hc, red_motion, cutscene_active)
	_sync_interact_prompt(hud, delta, dialogue_playing, cutscene_active)
	_sync_toast_feed(hud, delta, red_motion, cutscene_active)
	_sync_perf_and_map(hud, delta)
	_sync_nameplate_exclusions(hud, delta)


func _sync_compass(hud: HUDController, delta: float) -> void:
	_compass_accum += delta
	if _compass_accum < 0.2:
		return
	_compass_accum = 0.0
	if hud.compass_label == null:
		return
	var yaw_deg: float = fposmod(-rad_to_deg(hud.player.rotation.y), 360.0)
	var cardinal: String = COMPASS_DIRS[int(round(yaw_deg / 45.0)) % 8]
	var time_str: String = hud.world.get_time_string() if hud.world != null else "12:00"
	var mode_tag: String = ("CREATIVE%s" % ("·FLY" if hud.player.is_flying else "")) if hud.player.creative_mode else ""
	var build_tag: String = PlayerController.BUILD_TOOLS[hud.player.build_tool_index].to_upper() if hud.player.build_mode_active else ""
	var key: String = "%s|%d|%s|%s|%s|%s" % [cardinal, int(yaw_deg) / 5, hud.player.current_region, time_str, mode_tag, build_tag]
	if key == _cached_compass_key:
		return
	_cached_compass_key = key
	var parts: PackedStringArray = PackedStringArray(["%s %03d°" % [cardinal, int(yaw_deg)], hud.player.current_region, time_str])
	if not mode_tag.is_empty():
		parts.append("[%s]" % mode_tag)
	if not build_tag.is_empty():
		parts.append("[BUILD:%s]" % build_tag)
	hud.compass_label.text = " · ".join(parts)


func _sync_minimap(hud: HUDController, delta: float) -> void:
	if hud.world == null or hud.minimap_tex_rect == null or hud.minimap_image == null:
		return
	hud._minimap_refresh_timer += delta
	var p_pos: Vector3 = hud.player.global_position
	var moved_dist: float = Vector2(p_pos.x - hud._last_minimap_pos.x, p_pos.z - hud._last_minimap_pos.z).length()
	if hud._minimap_dirty or moved_dist >= 4.0 or hud._minimap_refresh_timer >= 0.6:
		hud._last_minimap_pos = p_pos
		hud._last_minimap_chunk = hud.world.world_to_chunk(p_pos)
		hud._minimap_refresh_timer = 0.0
		hud._minimap_dirty = false
		hud._refresh_minimap_texture()
	if hud._minimap_chevron != null:
		var fwd_v: Vector3 = -hud.player.transform.basis.z
		var f2: Vector2 = Vector2(fwd_v.x, fwd_v.z)
		var next_dir: Vector2 = f2.normalized() if f2.length_squared() > 0.0001 else Vector2(0.0, -1.0)
		var prev_dir: Vector2 = hud._minimap_chevron.get("heading_dir") as Vector2
		if prev_dir.distance_squared_to(next_dir) > 0.001:
			hud._minimap_chevron.set("heading_dir", next_dir)
			hud._minimap_chevron.queue_redraw()


func _sync_crest_and_aura(hud: HUDController) -> void:
	if hud.sequence_crest_label != null:
		var sr: int = hud.progression.sequence_rank
		var pw: String = hud.progression.pathway
		if sr != _cached_seq_rank or pw != _cached_pathway:
			_cached_seq_rank = sr
			_cached_pathway = pw
			if sr >= 10:
				hud.sequence_crest_label.text = "MORTAL"
				hud.sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
			else:
				hud.sequence_crest_label.text = "SEQ %d · %s" % [sr, pw]
				hud.sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)

	if hud.aura_pill_panel != null and hud.aura_pill_label != null:
		var ah: AuraHakiSystem = hud.player.aura_haki
		var arm_on: bool = ah != null and ah.armament_unlocked
		var obs_on: bool = ah != null and ah.observation_unlocked
		if not arm_on and not obs_on:
			if hud.aura_pill_panel.visible:
				hud.aura_pill_panel.visible = false
				_cached_aura_key = ""
		else:
			hud.aura_pill_panel.visible = true
			var arm_st: int = ah.armament_stage if arm_on else 0
			var arm_act: bool = ah.armament_active if arm_on else false
			var obs_d: int = ah.observation_dodges if obs_on else 0
			var obs_m: int = ah.get_max_observation_dodges() if obs_on else 0
			var akey: String = "%s:%d:%s|%s:%d/%d" % [str(arm_on), arm_st, str(arm_act), str(obs_on), obs_d, obs_m]
			if akey != _cached_aura_key:
				_cached_aura_key = akey
				var parts := PackedStringArray()
				if arm_on:
					parts.append("Arm %d%s" % [arm_st, "★" if arm_act else ""])
				if obs_on:
					parts.append("Obs %d/%d" % [obs_d, obs_m])
				hud.aura_pill_label.text = " · ".join(parts)


func _sync_vitals(hud: HUDController, delta: float, red_motion: bool) -> void:
	if hud.hp_bar != null and hud.hp_val_label != null:
		var max_hp_v: float = maxf(1.0, hud.progression.max_hp)
		var cur_hp: float = clampf(hud.progression.hp, 0.0, hud.progression.max_hp)
		hud.hp_bar.max_value = max_hp_v
		hud.hp_bar.value = cur_hp
		var hp_i: int = roundi(hud.progression.hp)
		var mhp_i: int = roundi(hud.progression.max_hp)
		if hp_i != _cached_hp_int or mhp_i != _cached_max_hp_int:
			_cached_hp_int = hp_i
			_cached_max_hp_int = mhp_i
			hud.hp_val_label.text = "%d/%d" % [hp_i, mhp_i]
		_update_hp_ghost_and_pulse(hud, cur_hp, max_hp_v, delta, red_motion)

	if hud.stamina_bar != null and hud.stamina_val_label != null:
		hud.stamina_bar.max_value = maxf(1.0, hud.progression.max_stamina)
		hud.stamina_bar.value = clampf(hud.progression.stamina, 0.0, hud.progression.max_stamina)
		var sta_i: int = roundi(hud.progression.stamina)
		var msta_i: int = roundi(hud.progression.max_stamina)
		if sta_i != _cached_sta_int or msta_i != _cached_max_sta_int:
			_cached_sta_int = sta_i
			_cached_max_sta_int = msta_i
			hud.stamina_val_label.text = "%d/%d" % [sta_i, msta_i]

	if hud.spirit_bar != null and hud.spirit_val_label != null:
		hud.spirit_bar.max_value = maxf(1.0, hud.progression.max_spirituality)
		hud.spirit_bar.value = clampf(hud.progression.spirituality, 0.0, hud.progression.max_spirituality)
		var spi_i: int = roundi(hud.progression.spirituality)
		var mspi_i: int = roundi(hud.progression.max_spirituality)
		if spi_i != _cached_spi_int or mspi_i != _cached_max_spi_int:
			_cached_spi_int = spi_i
			_cached_max_spi_int = mspi_i
			hud.spirit_val_label.text = "%d/%d" % [spi_i, mspi_i]


func _update_hp_ghost_and_pulse(hud: HUDController, cur_hp: float, max_hp_v: float, delta: float, red_motion: bool) -> void:
	if hud._hp_ghost_value < 0.0 or cur_hp > hud._hp_ghost_value:
		hud._hp_ghost_value = cur_hp
		hud._hp_ghost_hold = 0.0
	elif cur_hp < hud._last_hp_value:
		hud._hp_ghost_hold = 0.25
	if hud._hp_ghost_hold > 0.0:
		hud._hp_ghost_hold = maxf(0.0, hud._hp_ghost_hold - delta)
	elif hud._hp_ghost_value > cur_hp:
		hud._hp_ghost_value = lerpf(hud._hp_ghost_value, cur_hp, clampf(1.8 * delta, 0.0, 1.0))
		if absf(hud._hp_ghost_value - cur_hp) < 0.25:
			hud._hp_ghost_value = cur_hp
	hud._last_hp_value = cur_hp
	if hud.hp_ghost_bar != null:
		hud.hp_ghost_bar.max_value = max_hp_v
		hud.hp_ghost_bar.value = hud._hp_ghost_value
	if cur_hp / max_hp_v <= 0.25 and cur_hp > 0.0:
		if red_motion:
			hud.hp_bar.modulate = Color(1.0, 0.72, 0.72, 1.0)
			hud.hp_val_label.add_theme_color_override("font_color", UITheme.COLOR_CRIMSON_BRIGHT)
		else:
			hud._low_hp_pulse_accum += delta * 6.0
			var p_t: float = 0.5 + 0.5 * sin(hud._low_hp_pulse_accum)
			hud.hp_bar.modulate = Color(1.0, lerpf(0.55, 1.0, p_t), lerpf(0.55, 1.0, p_t), 1.0)
	elif hud._low_hp_pulse_accum != 0.0 or hud.hp_bar.modulate != Color.WHITE:
		hud._low_hp_pulse_accum = 0.0
		hud.hp_bar.modulate = Color.WHITE
		hud.hp_val_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)


func _sync_weather(hud: HUDController, delta: float, hc: bool) -> void:
	if hud.weather_pill_panel == null or hud.weather_title_label == null:
		return
	var red_motion: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	_weather_accum += delta
	if _weather_accum >= 0.45:
		_weather_accum = 0.0
		_refresh_weather_text(hud, hc)
	if hud._last_weather_crisis_state:
		hud._weather_pulse_accum += delta * 3.8
		var pulse: float = 0.5 if red_motion else (0.5 + 0.5 * sin(hud._weather_pulse_accum))
		var border_col: Color = UITheme.COLOR_CRIMSON_BRIGHT.lerp(UITheme.COLOR_VIOLET, pulse)
		var bg_col: Color = Color("#241118").lerp(Color("#1F152B"), pulse)
		UITheme.style_pill(hud.weather_pill_panel, border_col, bg_col, true, true, 6)


func _refresh_weather_text(hud: HUDController, hc: bool) -> void:
	if hud.weather_system == null:
		if _cached_weather_key != "calm_default":
			_cached_weather_key = "calm_default"
			hud.weather_title_label.text = "Clear Skies · 1.5 m/s"
			hud.weather_title_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
			if hud.weather_detail_label != null:
				hud.weather_detail_label.visible = false
		return
	var summary: Dictionary = hud.weather_system.get_status_summary()
	var w_label: String = String(summary.get("label", "Clear Skies"))
	var w_speed: float = float(summary.get("wind_speed", 0.0))
	var is_crisis: bool = bool(summary.get("is_crisis", false))
	var wkey: String = "%s|%.1f|%s" % [w_label, w_speed, str(is_crisis)]
	if wkey != _cached_weather_key:
		_cached_weather_key = wkey
		var badge_col: Color = summary.get("badge_color", UITheme.COLOR_PARCHMENT) as Color
		hud.weather_title_label.text = "%s · %.1f m/s" % [w_label, w_speed]
		hud.weather_title_label.add_theme_color_override("font_color", badge_col)
		if hud.weather_detail_label != null:
			if is_crisis:
				var raw_effects: Variant = summary.get("effects", [])
				var eff_parts := PackedStringArray()
				if raw_effects is Array:
					for e_raw in (raw_effects as Array):
						eff_parts.append(String(e_raw))
				hud.weather_detail_label.text = " · ".join(eff_parts)
				hud.weather_detail_label.visible = not eff_parts.is_empty()
			else:
				hud.weather_detail_label.visible = false
	if is_crisis:
		hud._last_weather_crisis_state = true
	elif hud._last_weather_crisis_state:
		UITheme.style_pill(hud.weather_pill_panel, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 6)
		hud._last_weather_crisis_state = false


func _sync_bottom_left_status(hud: HUDController) -> void:
	var pts: int = hud.progression.unspent_stat_points
	if hud.stat_points_badge != null and hud.stat_points_badge_lbl != null and pts != _cached_stat_pts:
		_cached_stat_pts = pts
		hud.stat_points_badge.visible = (pts > 0)
		if pts > 0:
			hud.stat_points_badge_lbl.text = "★ %d Stat Pts [Tab]" % pts

	if hud.status_label == null:
		return
	var low_hunger: bool = hud.combat.hunger < 35.0
	var low_hydr: bool = hud.combat.hydration < 35.0
	var warn_tag: String = ""
	if low_hunger or low_hydr:
		warn_tag = " · Low Food/Water"
	var skey: String = "%d|%d|%d|%s" % [hud.progression.level, hud.progression.gold_pounds, hud.progression.race_gems, warn_tag]
	if skey != _cached_status_key:
		_cached_status_key = skey
		hud.status_label.text = "Lvl %d · %dg · %d Gems%s" % [hud.progression.level, hud.progression.gold_pounds, hud.progression.race_gems, warn_tag]


func _sync_hotbar(hud: HUDController, hc: bool) -> void:
	var active_s: int = hud.combat.active_slot
	var slot_changed: bool = (active_s != hud._last_active_hotbar_slot)
	for s: int in range(1, 5):
		var idx: int = s - 1
		var raw_name: String = hud.combat.get_slot_display_name(s, hud.progression)
		var sname: String = raw_name.replace(" (Locked)", " · Lock").replace("Arcane Path (Unawakened)", "Unawakened")
		var is_active: bool = (s == active_s)
		if idx < hud._hotbar_slot_labels.size():
			if _cached_hotbar_names[idx] != sname or slot_changed:
				_cached_hotbar_names[idx] = sname
				hud._hotbar_slot_labels[idx].text = ("● [%d] %s" if is_active else "[%d] %s") % [s, sname]
				hud._hotbar_slot_labels[idx].add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if is_active else UITheme.COLOR_PARCHMENT)
		if idx < hud._hotbar_slot_panels.size() and slot_changed:
			UITheme.style_pill(
				hud._hotbar_slot_panels[idx],
				UITheme.COLOR_BRASS_BRIGHT if is_active else UITheme.COLOR_BRASS,
				UITheme.COLOR_ELEVATED if is_active else UITheme.COLOR_OBSIDIAN,
				hc,
				is_active,
				5
			)
	hud._last_active_hotbar_slot = active_s


func _sync_skills_contextual(hud: HUDController, delta: float, hc: bool, red_motion: bool) -> void:
	var z_rem: float = maxf(0.0, float(hud.combat.skill_cooldowns["Z"]))
	var x_rem: float = maxf(0.0, float(hud.combat.skill_cooldowns["X"]))
	var c_rem: float = maxf(0.0, float(hud.combat.skill_cooldowns["C"]))
	var v_rem: float = maxf(0.0, hud.racial.cooldown_remaining) if hud.racial != null else 0.0
	var f_rem: float = maxf(0.0, hud.combat.parry_cooldown_timer)
	var has_cd: bool = (z_rem > 0.0 or x_rem > 0.0 or c_rem > 0.0 or v_rem > 0.0 or f_rem > 0.0)
	var aiming: bool = hud.player.is_aim_gliding or hud.player._pad_aim_latched
	var in_combat_ctx: bool = (
		is_instance_valid(hud.player.locked_target)
		or aiming
		or hud.player.combo_step > 0
		or hud.combat.active_slot == 2
		or hud.combat.active_slot == 4
		or has_cd
	)
	if in_combat_ctx:
		_combat_context_timer = 4.0
	elif _combat_context_timer > 0.0:
		_combat_context_timer = maxf(0.0, _combat_context_timer - delta)

	var show_skills: bool = _combat_context_timer > 0.0
	if hud._skill_row_box != null and show_skills != _cached_skill_row_visible:
		_cached_skill_row_visible = show_skills
		hud._skill_row_box.visible = show_skills
		if hud.hb_panel != null:
			hud.hb_panel.offset_top = -84.0 if show_skills else -56.0
	if not show_skills and not has_cd and not _last_skill_cd_nonzero:
		return
	_last_skill_cd_nonzero = has_cd
	_skill_accum += delta
	if _skill_accum < 0.1 and has_cd:
		return
	_skill_accum = 0.0
	var cds: Dictionary = {"Z": z_rem, "X": x_rem, "C": c_rem, "V": v_rem, "F": f_rem}
	for k_id: String in SKILL_IDS:
		_update_one_skill_pill(hud, k_id, float(cds[k_id]), hc, red_motion)


func _update_one_skill_pill(hud: HUDController, k_id: String, cd_rem: float, hc: bool, red_motion: bool) -> void:
	if not hud._skillbar_pills.has(k_id):
		return
	var pill_info: Dictionary = hud._skillbar_pills[k_id] as Dictionary
	var p_lbl: Label = pill_info["label"] as Label
	var p_pan: PanelContainer = pill_info["panel"] as PanelContainer
	var p_bar: ProgressBar = pill_info.get("bar", null) as ProgressBar
	var is_ready: bool = (cd_rem <= 0.0)
	var cd_txt: String = ("--" if (k_id == "V" and hud.racial == null) else "READY") if is_ready else ("%.1fs" % cd_rem)
	var next_txt: String = "[%s] %s" % [k_id, cd_txt]
	if String(_cached_skill_texts.get(k_id, "")) != next_txt:
		_cached_skill_texts[k_id] = next_txt
		p_lbl.text = next_txt
		p_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if is_ready else UITheme.COLOR_TEXT_DISABLED)
	if p_bar != null:
		if is_ready:
			pill_info["max_cd"] = 0.0
			p_bar.value = 1.0
		else:
			var m_cd: float = maxf(float(pill_info.get("max_cd", 0.0)), cd_rem)
			pill_info["max_cd"] = m_cd
			p_bar.value = clampf(1.0 - cd_rem / maxf(0.1, m_cd), 0.0, 1.0)
	var prev_ready: Variant = hud._last_skill_ready_states.get(k_id, null)
	if prev_ready == null or bool(prev_ready) != is_ready:
		var accent_col: Color = SKILL_COLORS.get(k_id, UITheme.COLOR_BRASS) as Color
		UITheme.style_pill(p_pan, accent_col if is_ready else UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_SLATE if is_ready else UITheme.COLOR_OBSIDIAN, hc, is_ready, 5)
		if p_bar != null:
			UITheme.style_progress_bar(p_bar, accent_col if is_ready else UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_OBSIDIAN, accent_col, hc)
		if prev_ready != null and not bool(prev_ready) and is_ready and not red_motion and p_pan.is_inside_tree():
			var tw: Tween = hud.create_tween()
			p_pan.modulate = Color(1.45, 1.35, 1.05, 1.0)
			tw.tween_property(p_pan, "modulate", Color.WHITE, 0.25)
		hud._last_skill_ready_states[k_id] = is_ready


func _sync_target_bar(hud: HUDController, delta: float, cutscene_active: bool) -> void:
	var target: EnemyEntity = hud.player.locked_target
	if not is_instance_valid(target):
		if hud.target_panel != null and hud.target_panel.visible:
			hud.target_panel.visible = false
		hud._last_target_id = 0
		hud._target_ghost_value = -1.0
		_cached_target_key = ""
		return
	hud.target_panel.visible = hud.game_started and not hud.player.ui_blocking_input and not cutscene_active
	var t_max_hp: float = maxf(1.0, target.max_hp)
	var t_cur_hp: float = maxf(0.0, target.hp)
	hud.target_health_bar.max_value = t_max_hp
	hud.target_health_bar.value = t_cur_hp
	var tid: int = target.get_instance_id()
	if tid != hud._last_target_id or hud._target_ghost_value < 0.0 or t_cur_hp > hud._target_ghost_value:
		hud._last_target_id = tid
		hud._target_ghost_value = t_cur_hp
		hud._target_ghost_hold = 0.0
	elif t_cur_hp < hud._last_target_hp:
		hud._target_ghost_hold = 0.25
	if hud._target_ghost_hold > 0.0:
		hud._target_ghost_hold = maxf(0.0, hud._target_ghost_hold - delta)
	elif hud._target_ghost_value > t_cur_hp:
		hud._target_ghost_value = lerpf(hud._target_ghost_value, t_cur_hp, clampf(1.8 * delta, 0.0, 1.0))
		if absf(hud._target_ghost_value - t_cur_hp) < 0.25:
			hud._target_ghost_value = t_cur_hp
	hud._last_target_hp = t_cur_hp
	if hud.target_health_ghost_bar != null:
		hud.target_health_ghost_bar.max_value = t_max_hp
		hud.target_health_ghost_bar.value = hud._target_ghost_value

	var torp_pct: int = int(target.torpor / maxf(1.0, target.max_torpor) * 100.0)
	var sh_i: int = roundi(target.shield_hp)
	var tkey: String = "%d|%d|%d|%d" % [tid, sh_i, torp_pct, target.boss_phase]
	if tkey != _cached_target_key:
		_cached_target_key = tkey
		var target_title: String = "%s Lvl %d" % [target.species_name.replace("_", " "), target.wild_level]
		if target.tier == "Boss" or target.temperament == "Alpha":
			target_title = "[BOSS] " + target_title
		hud.target_name_label.text = target_title
		var parts := PackedStringArray([target.tier, target.creature_class])
		if sh_i > 0:
			parts.append("Shield %d" % sh_i)
		if target.torpor > 0.0:
			parts.append("Torpor %d%%" % torp_pct)
		if target.boss_phase >= 2:
			parts.append("PHASE II")
		hud.target_status_label.text = " · ".join(parts)


func _sync_banner_toast(hud: HUDController, delta: float, hc: bool, red_motion: bool, cutscene_active: bool) -> void:
	if hud.banner_toast_panel == null:
		return
	if cutscene_active:
		hud.banner_toast_panel.visible = false
		return
	# Keep banner toast clear of the target/boss health bar directly beneath the compass
	var target_up: bool = hud.target_panel != null and hud.target_panel.visible
	var want_top: float = 112.0 if target_up else 44.0
	if absf(hud.banner_toast_panel.offset_top - want_top) > 0.5:
		hud.banner_toast_panel.offset_top = want_top
		hud.banner_toast_panel.offset_bottom = want_top + 54.0
	if not hud._banner_active and not hud._banner_queue.is_empty():
		var next_b: Dictionary = hud._banner_queue[0]
		hud._banner_queue.remove_at(0)
		hud._banner_active = true
		hud._banner_timer = 2.5
		hud.banner_toast_title_label.text = String(next_b.get("title", ""))
		hud.banner_toast_sub_label.text = String(next_b.get("subtitle", ""))
		var acc: Color = next_b.get("accent", UITheme.COLOR_BRASS_BRIGHT) as Color
		hud.banner_toast_title_label.add_theme_color_override("font_color", acc)
		UITheme.style_panel(hud.banner_toast_panel, true, acc, hc, 12, 8)
		hud.banner_toast_panel.modulate.a = 1.0
		hud.banner_toast_panel.visible = true
	elif hud._banner_active:
		hud._banner_timer -= delta
		if hud._banner_timer <= 0.0:
			hud._banner_active = false
			hud.banner_toast_panel.visible = false
			hud.banner_toast_panel.modulate.a = 1.0
		elif not red_motion and hud._banner_timer < 0.5:
			hud.banner_toast_panel.modulate.a = clampf(hud._banner_timer / 0.5, 0.0, 1.0)
		else:
			hud.banner_toast_panel.modulate.a = 1.0
			hud.banner_toast_panel.visible = true


func _sync_interact_prompt(hud: HUDController, delta: float, dialogue_playing: bool, cutscene_active: bool) -> void:
	if hud.interact_prompt_panel == null or hud.interact_prompt_label == null:
		return
	if not hud.game_started or hud.player.ui_blocking_input or dialogue_playing or cutscene_active:
		if hud.interact_prompt_panel.visible:
			hud.interact_prompt_panel.visible = false
			_cached_prompt_key = ""
		return
	# Clear the expanded combat skill row above the hotbar so prompts never collide
	var skills_up: bool = hud._skill_row_box != null and hud._skill_row_box.visible
	var want_bottom: float = -124.0 if skills_up else -94.0
	if absf(hud.interact_prompt_panel.offset_bottom - want_bottom) > 0.5:
		hud.interact_prompt_panel.offset_bottom = want_bottom
		hud.interact_prompt_panel.offset_top = want_bottom - 34.0
	_interact_accum += delta
	if _interact_accum < 0.1:
		return
	_interact_accum = 0.0
	var near: Dictionary = hud.player.get_nearby_interactable()
	if near.is_empty():
		if hud.interact_prompt_panel.visible:
			hud.interact_prompt_panel.visible = false
			_cached_prompt_key = ""
	else:
		hud.interact_prompt_panel.visible = true
		var p_id: String = String(near.get("id", ""))
		var p_txt: String = String(near.get("label", "Interact")).strip_edges()
		if p_txt.begins_with("[E] "):
			p_txt = p_txt.substr(4).strip_edges()
		var cache_k: String = "%s|%s" % [p_id, p_txt]
		if cache_k != _cached_prompt_key:
			_cached_prompt_key = cache_k
			var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
			var accent: Color = UITheme.COLOR_BRASS_BRIGHT
			var prefix: String = ""
			match p_id:
				"mine_prop":
					accent = Color("#F0A83C")
					prefix = "⛏ "
				"shrine", "waygate":
					accent = UITheme.COLOR_CYAN
					prefix = "✦ "
				"mount_tame":
					accent = UITheme.COLOR_EMERALD
				"npc":
					accent = UITheme.COLOR_PARCHMENT
			hud.interact_prompt_label.text = "%sPress [E] to %s" % [prefix, p_txt]
			hud.interact_prompt_label.add_theme_color_override("font_color", accent)
			UITheme.style_panel(hud.interact_prompt_panel, true, accent, hc, 12, 6)


func _sync_toast_feed(hud: HUDController, delta: float, red_motion: bool, cutscene_active: bool) -> void:
	if hud.br_panel == null:
		return
	if _controls_tip_remaining > 0.0:
		_controls_tip_remaining = maxf(0.0, _controls_tip_remaining - delta)
	var removed: bool = false
	for i: int in range(_toast_entries.size() - 1, -1, -1):
		var rem: float = float(_toast_entries[i].get("remaining", 0.0)) - delta
		_toast_entries[i]["remaining"] = rem
		if rem <= 0.0:
			_toast_entries.remove_at(i)
			removed = true
	if removed:
		_refresh_toast_label(hud)
	_sync_toast_panel_visibility(hud, red_motion, cutscene_active)


func _sync_toast_panel_visibility(hud: HUDController, red_motion: bool = false, cutscene_active: bool = false) -> void:
	if hud.br_panel == null:
		return
	if cutscene_active or not hud.game_started:
		hud.br_panel.visible = false
		return
	var legend_allowed: bool = hud.settings_system == null or hud.settings_system.show_controls_legend
	var show_tip: bool = _controls_manual_toggle or (legend_allowed and _controls_tip_remaining > 0.0)
	if hud.controls_legend_label != null:
		hud.controls_legend_label.visible = show_tip
	var has_toasts: bool = not _toast_entries.is_empty()
	var should_show: bool = has_toasts or show_tip
	hud.br_panel.visible = should_show
	if not should_show:
		hud.br_panel.modulate.a = 1.0
		return
	if not red_motion:
		var max_alpha: float = 0.0
		if _controls_manual_toggle:
			max_alpha = 1.0
		elif show_tip:
			max_alpha = clampf(_controls_tip_remaining / 1.5, 0.0, 1.0)
		for e: Dictionary in _toast_entries:
			var rem: float = float(e.get("remaining", 0.0))
			max_alpha = maxf(max_alpha, clampf(rem / TOAST_FADE_SEC, 0.0, 1.0))
		hud.br_panel.modulate.a = clampf(max_alpha, 0.0, 1.0)
	else:
		hud.br_panel.modulate.a = 1.0


func _sync_perf_and_map(hud: HUDController, delta: float) -> void:
	if hud.mobile_overlay != null and hud.crossplay != null:
		hud.mobile_overlay.visible = hud.crossplay.is_mobile_device and hud.game_started and not hud.player.ui_blocking_input and not hud._is_cutscene_active()

	if hud.map_panel != null and hud.map_panel.visible:
		hud._map_refresh_accum += delta
		if hud._map_refresh_accum >= 0.4:
			hud._map_refresh_accum = 0.0
			hud._refresh_map_info_text()

	if hud.perf_stats_panel != null and hud.perf_stats_panel.visible and hud.perf_stats_label != null:
		hud._perf_refresh_accum += delta
		if hud._perf_refresh_accum >= 0.5:
			hud._perf_refresh_accum = 0.0
			var fps: float = Engine.get_frames_per_second()
			var ms: float = 1000.0 / maxf(1.0, fps)
			var ram_mb: float = OS.get_static_memory_usage() / 1048576.0
			var act_c: int = hud.optimizer.active_chunk_ring.size() if hud.optimizer != null else 0
			var cap_c: int = hud.optimizer.get_max_active_chunks() if hud.optimizer != null else 0
			var warm_c: int = hud.world._warm_mesh_cache.size() if hud.world != null else 0
			var net_str: String = "%s (%d)" % [hud.crossplay.network_mode, hud.crossplay.connected_peers.size()] if hud.crossplay != null else "SOLO"
			hud.perf_stats_label.text = "%d FPS (%.1fms) · %.0f MB · %d/%d (%d) · %s" % [int(fps), ms, ram_mb, act_c, cap_c, warm_c, net_str]


func _sync_nameplate_exclusions(hud: HUDController, delta: float) -> void:
	_exclusion_accum += delta
	if _exclusion_accum < 0.25:
		return
	_exclusion_accum = 0.0
	BillboardHelper.set_targeted_enemy(hud.player.locked_target if hud.player != null else null)
	var rects: Array[Rect2] = []
	var candidates: Array[Control] = [
		hud._tl_cluster, hud.loop_hud, hud.top_panel, hud.target_panel,
		hud.banner_toast_panel, hud.interact_prompt_panel,
		hud.minimap_panel, hud.esc_menu_btn, hud.hb_panel, hud.bl_panel,
		hud.br_panel, hud.subtitle_panel
	]
	for ctrl: Control in candidates:
		if ctrl != null and ctrl.visible and ctrl.modulate.a > 0.05:
			rects.append(ctrl.get_global_rect().abs().grow(6.0))
	BillboardHelper.set_hud_exclusion_rects(rects)


func _build_fruit_row(vit_v: VBoxContainer) -> void:
	_fruit_row_box = VBoxContainer.new()
	_fruit_row_box.name = "MysticFruitHudBox"
	_fruit_row_box.visible = false
	_fruit_row_box.add_theme_constant_override("separation", 2)

	_fruit_header_label = Label.new()
	_fruit_header_label.add_theme_font_size_override("font_size", 10)
	_fruit_header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_fruit_header_label.clip_text = true
	_fruit_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fruit_row_box.add_child(_fruit_header_label)

	_fruit_xp_bar = ProgressBar.new()
	_fruit_xp_bar.min_value = 0.0
	_fruit_xp_bar.max_value = 100.0
	_fruit_xp_bar.value = 0.0
	_fruit_xp_bar.show_percentage = false
	_fruit_xp_bar.custom_minimum_size = Vector2(0.0, 4.0)
	_fruit_row_box.add_child(_fruit_xp_bar)

	_fruit_skills_label = Label.new()
	_fruit_skills_label.add_theme_font_size_override("font_size", 9)
	_fruit_skills_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	_fruit_skills_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_fruit_skills_label.clip_text = true
	_fruit_skills_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fruit_row_box.add_child(_fruit_skills_label)

	_fruit_sea_warn_label = Label.new()
	_fruit_sea_warn_label.text = "SEA-WEAKENED — BOARD A BOAT!"
	_fruit_sea_warn_label.add_theme_font_size_override("font_size", 10)
	_fruit_sea_warn_label.add_theme_color_override("font_color", Color(0.32, 0.85, 1.0))
	_fruit_sea_warn_label.visible = false
	_fruit_row_box.add_child(_fruit_sea_warn_label)

	vit_v.add_child(_fruit_row_box)


func _sync_fruit_hud(hud: HUDController, delta: float) -> void:
	if _fruit_row_box == null:
		return
	_fruit_accum += delta
	if _fruit_accum < 0.15:
		return
	_fruit_accum = 0.0
	var root_parent: Node = hud.get_parent()
	if root_parent == null:
		return
	var fruit_node: Node = root_parent.get_node_or_null("FruitPowerSystem")
	if fruit_node == null or not fruit_node.has_method("get_hud_summary"):
		if _fruit_row_box.visible:
			_fruit_row_box.visible = false
		return

	var summary: Dictionary = fruit_node.call("get_hud_summary") as Dictionary
	var active: bool = bool(summary.get("active", false))
	var sea_weak: bool = bool(summary.get("sea_weakness", false))
	_fruit_row_box.visible = active or sea_weak
	if not _fruit_row_box.visible:
		_cached_fruit_key = ""
		return

	var fname: String = String(summary.get("name", "Mystic Fruit"))
	var cat_short: String = String(summary.get("category_short", ""))
	var lv: int = int(summary.get("level", 1))
	var xp: int = int(summary.get("xp", 0))
	var next_xp: int = maxi(1, int(summary.get("next_xp", 100)))
	var asc: int = int(summary.get("ascension", 0))
	var form_on: bool = bool(summary.get("form_active", false))
	var accent_hex: String = String(summary.get("accent_hex", "#4CC9F0"))
	var skills_arr: Array = summary.get("skills", []) as Array

	var skill_parts: PackedStringArray = PackedStringArray()
	for idx: int in range(skills_arr.size()):
		var sd: Dictionary = skills_arr[idx] as Dictionary
		var unlocked: bool = bool(sd.get("unlocked", false))
		var cd: float = float(sd.get("cooldown", 0.0))
		if not unlocked:
			skill_parts.append("[%d]:Lv%d" % [idx + 5, int(sd.get("unlock_level", 1))])
		elif cd > 0.0:
			skill_parts.append("[%d]:%.0fs" % [idx + 5, cd])
		else:
			skill_parts.append("[%d]:RDY" % [idx + 5])
	var skills_txt: String = "  ".join(skill_parts)

	var cache_key: String = "%s|%d|%d|%d|%s|%s|%s" % [fname, lv, xp, asc, str(sea_weak), str(form_on), skills_txt]
	if cache_key == _cached_fruit_key:
		return
	_cached_fruit_key = cache_key

	var star_txt: String = (" ★%d" % asc) if asc > 0 else ""
	var form_txt: String = " [FORM]" if form_on else ""
	_fruit_header_label.text = "[%s] %s · Lv.%d%s%s" % [cat_short, fname, lv, star_txt, form_txt]
	_fruit_header_label.add_theme_color_override("font_color", Color.from_string(accent_hex, Color(0.4, 0.85, 1.0)))
	_fruit_xp_bar.max_value = float(next_xp)
	_fruit_xp_bar.value = float(xp)
	_fruit_skills_label.text = skills_txt
	_fruit_sea_warn_label.visible = sea_weak


func _build_insomnia_row(vit_v: VBoxContainer) -> void:
	_insomnia_warn_label = Label.new()
	_insomnia_warn_label.name = "InsomniaHudWarn"
	_insomnia_warn_label.text = ""
	_insomnia_warn_label.add_theme_font_size_override("font_size", 10)
	_insomnia_warn_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30))
	_insomnia_warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insomnia_warn_label.visible = false
	vit_v.add_child(_insomnia_warn_label)


func _sync_insomnia_hud(hud: HUDController, delta: float) -> void:
	if _insomnia_warn_label == null:
		return
	_insomnia_accum += delta
	if _insomnia_accum < 0.25:
		return
	_insomnia_accum = 0.0
	var root_parent: Node = hud.get_parent()
	if root_parent == null:
		return
	var sleep_node: Node = root_parent.get_node_or_null("SleepAndInsomniaSystem")
	if sleep_node == null or not sleep_node.has_method("get_insomnia_hud_text"):
		if _insomnia_warn_label.visible:
			_insomnia_warn_label.visible = false
		return
	var warn_txt: String = String(sleep_node.call("get_insomnia_hud_text"))
	if warn_txt == _cached_insomnia_key:
		return
	_cached_insomnia_key = warn_txt
	_insomnia_warn_label.text = warn_txt
	_insomnia_warn_label.visible = not warn_txt.is_empty()


