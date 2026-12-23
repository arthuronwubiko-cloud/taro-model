class_name HUDGameplayBuilder
extends RefCounted

## Builds and updates the RPG-Hud + Minecraft: Java Edition hybrid gameplay HUD.
## All _process updates are change-cached / timer-throttled to avoid per-frame allocations,
## and all HUD icons/pips are crisp stylized vector primitives (zero blocky pixel art).

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const IconPainter := preload("res://scripts/ui/hud_icon_painter.gd")
const BillboardHelper := preload("res://scripts/rendering/billboard_label_helper.gd")

const COMPASS_DIRS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const TOAST_MAX_LINES: int = 3
const TOAST_TTL_SEC: float = 6.5
const TOAST_FADE_SEC: float = 1.2
const FIRST_TIME_TIP_DURATION: float = 10.0
const ITEM_TOOLTIP_DURATION_SEC: float = 2.2
const ITEM_TOOLTIP_FADE_SEC: float = 0.55
const HOTBAR_SLOT_COUNT: int = 9
const HOTBAR_CELL_PX: float = 34.0
const HOTBAR_GAP_PX: float = 2.0
const HOTBAR_TOTAL_WIDTH_PX: float = HOTBAR_SLOT_COUNT * HOTBAR_CELL_PX + (HOTBAR_SLOT_COUNT - 1) * HOTBAR_GAP_PX # 322px
const SEA_SUBMERGED_HEAD_Y: float = 0.15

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


class _RpgHeroPortraitBadge:
	extends Control

	var monogram: String = "B"
	var job_id: String = "blacksmith"
	var player_level: int = 1
	var awakened: bool = false
	var accent_color: Color = UITheme.COLOR_BRASS_BRIGHT

	func _init() -> void:
		name = "RpgHeroPortraitBadge"
		custom_minimum_size = Vector2(46.0, 46.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_badge_state(p_job: String, p_level: int, p_awakened: bool) -> void:
		var clean_job: String = p_job.strip_edges().to_lower()
		var mono: String = p_job.strip_edges().substr(0, 1).to_upper() if not p_job.strip_edges().is_empty() else "H"
		if clean_job == job_id and player_level == p_level and awakened == p_awakened and monogram == mono:
			return
		job_id = clean_job
		monogram = mono
		player_level = maxi(1, p_level)
		awakened = p_awakened
		accent_color = UITheme.COLOR_VIOLET if awakened else UITheme.COLOR_BRASS_BRIGHT
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size if size.x > 8.0 else Vector2(46.0, 46.0)
		var c: Vector2 = sz * 0.5
		# Beveled octagonal RPG crest shield
		var cut: float = 6.0
		var oct := PackedVector2Array([
			Vector2(cut, 1.0),
			Vector2(sz.x - cut, 1.0),
			Vector2(sz.x - 1.0, cut),
			Vector2(sz.x - 1.0, sz.y - cut),
			Vector2(sz.x - cut, sz.y - 1.0),
			Vector2(cut, sz.y - 1.0),
			Vector2(1.0, sz.y - cut),
			Vector2(1.0, cut),
		])
		draw_colored_polygon(oct, Color(0.08, 0.10, 0.15, 0.96))
		var closed_oct: PackedVector2Array = oct.duplicate()
		closed_oct.append(oct[0])
		draw_polyline(closed_oct, accent_color, 1.8, true)
		draw_arc(c + Vector2(0.0, -1.5), 13.5, 0.0, TAU, 24, Color(accent_color.r, accent_color.g, accent_color.b, 0.35), 1.2)

		# Stylized inner arcane diamond + monogram
		var dia := PackedVector2Array([
			c + Vector2(0.0, -12.5),
			c + Vector2(9.5, -1.5),
			c + Vector2(0.0, 9.5),
			c + Vector2(-9.5, -1.5),
		])
		draw_colored_polygon(dia, Color(accent_color.r, accent_color.g, accent_color.b, 0.18))
		var df: Font = UITheme.get_display_font()
		if df != null:
			draw_string(df, Vector2(0.0, c.y + 4.0), monogram, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 16, Color("#FFF6E0"))

		# Circular Level Medal overlaid on bottom-right corner
		var medal_c := Vector2(sz.x - 10.0, sz.y - 9.5)
		draw_circle(medal_c, 9.5, Color(0.05, 0.06, 0.10, 0.98))
		draw_arc(medal_c, 9.5, 0.0, TAU, 20, UITheme.COLOR_BRASS_BRIGHT, 1.6)
		var bf: Font = UITheme.get_bold_font()
		if bf != null:
			var ltxt: String = str(player_level)
			var fsz: int = 9 if ltxt.length() >= 3 else 10
			draw_string(bf, Vector2(medal_c.x - 9.0, medal_c.y + 3.5), ltxt, HORIZONTAL_ALIGNMENT_CENTER, 18.0, fsz, UITheme.COLOR_JAVA_SPLASH)


class _ClockPhaseIcon:
	extends Control

	var is_night: bool = false

	func _init() -> void:
		name = "RpgClockPhaseIcon"
		custom_minimum_size = Vector2(14.0, 14.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_night(night_val: bool) -> void:
		if is_night == night_val:
			return
		is_night = night_val
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = (size if size.x > 4.0 else Vector2(14.0, 14.0)) * 0.5
		if is_night:
			draw_circle(c, 4.6, Color("#7AD7FF"))
			draw_circle(c + Vector2(2.0, -1.4), 3.8, Color(0.07, 0.08, 0.12, 1.0))
		else:
			draw_circle(c, 3.4, UITheme.COLOR_JAVA_SPLASH)
			for i in range(8):
				var ang: float = float(i) * (TAU / 8.0)
				var d := Vector2(cos(ang), sin(ang))
				draw_line(c + d * 4.4, c + d * 6.2, UITheme.COLOR_JAVA_SPLASH, 1.3)


class _LowHpVignette:
	extends Control

	var vignette_alpha: float = 0.0

	func _init() -> void:
		name = "LowHpVignette"
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func set_vignette_alpha(alpha_val: float) -> void:
		var clamped: float = clampf(alpha_val, 0.0, 1.0)
		if absf(clamped - vignette_alpha) < 0.004 and visible == (clamped > 0.005):
			return
		vignette_alpha = clamped
		visible = clamped > 0.005
		if visible:
			queue_redraw()

	func _draw() -> void:
		if vignette_alpha <= 0.005:
			return
		var sz: Vector2 = size
		if sz.x < 16.0 or sz.y < 16.0:
			return
		var edge_x: float = maxf(24.0, sz.x * 0.065)
		var edge_y: float = maxf(20.0, sz.y * 0.080)
		var layers: int = 4
		for i: int in range(layers):
			var t: float = float(layers - i) / float(layers)
			var a: float = vignette_alpha * 0.14 * t * t
			var col := Color(0.76, 0.08, 0.14, a)
			var bx: float = edge_x * (float(i + 1) / float(layers))
			var by: float = edge_y * (float(i + 1) / float(layers))
			draw_rect(Rect2(0.0, 0.0, sz.x, by), col, true)
			draw_rect(Rect2(0.0, sz.y - by, sz.x, by), col, true)
			draw_rect(Rect2(0.0, by, bx, maxf(0.0, sz.y - by * 2.0)), col, true)
			draw_rect(Rect2(sz.x - bx, by, bx, maxf(0.0, sz.y - by * 2.0)), col, true)



class _JavaExperienceBar:
	extends Control

	const SEGMENTS: int = 18

	var xp_ratio: float = 0.0

	func _init() -> void:
		name = "JavaExperienceBar"
		custom_minimum_size = Vector2(HOTBAR_TOTAL_WIDTH_PX, 6.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_xp_ratio(ratio: float) -> void:
		var clamped: float = clampf(ratio, 0.0, 1.0)
		if absf(clamped - xp_ratio) < 0.002:
			return
		xp_ratio = clamped
		queue_redraw()

	func get_segment_count() -> int:
		return SEGMENTS

	func _draw() -> void:
		var w: float = size.x if size.x > 20.0 else HOTBAR_TOTAL_WIDTH_PX
		var h: float = size.y if size.y > 2.0 else 6.0
		var outer := Rect2(0.0, 0.0, w, h)
		draw_rect(outer, Color(0.03, 0.05, 0.03, 0.92), true)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), UITheme.COLOR_JAVA_XP_DARK, true)
		var fill_w: float = (w - 2.0) * xp_ratio
		if fill_w > 0.5:
			draw_rect(Rect2(1.0, 1.0, fill_w, h - 2.0), UITheme.COLOR_JAVA_XP, true)
			draw_rect(Rect2(1.0, 1.0, fill_w, 1.5), Color("#C2FFB0"), true)
		# 17 vertical ticks dividing the bar into 18 equal segments (matching hotbar.webp)
		var seg_w: float = w / float(SEGMENTS)
		for i in range(1, SEGMENTS):
			var tx: float = roundf(float(i) * seg_w)
			draw_line(Vector2(tx, 1.0), Vector2(tx, h - 1.0), Color(0.04, 0.08, 0.04, 0.78), 1.0)
		draw_rect(outer.grow(-0.5), Color(0.04, 0.07, 0.04, 0.95), false, 1.0)


class _JavaVitalsPipStrip:
	extends Control

	const PIP_COUNT: int = 10

	var hp_ratio: float = 1.0
	var hp_ghost_ratio: float = 1.0
	var stamina_ratio: float = 1.0
	var spirit_ratio: float = 1.0
	var armor_points: int = 0       # 0..20 (10 shields * 2 half-points); Row 4 left shown ONLY when > 0
	var oxygen_ratio: float = 1.0   # 0.0..1.0; Row 4 right shown ONLY when < 0.999
	var damage_flash: bool = false

	func _init() -> void:
		name = "JavaVitalsPipStrip"
		custom_minimum_size = Vector2(HOTBAR_TOTAL_WIDTH_PX, 16.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func is_armor_row_visible() -> bool:
		return armor_points > 0

	func is_oxygen_row_visible() -> bool:
		return oxygen_ratio < 0.999

	func update_state(p_hp: float, p_ghost: float, p_sta: float, p_spi: float, p_armor: int, p_oxy: float, p_flash: bool) -> void:
		var next_hp: float = clampf(p_hp, 0.0, 1.0)
		var next_gh: float = clampf(p_ghost, 0.0, 1.0)
		var next_sta: float = clampf(p_sta, 0.0, 1.0)
		var next_spi: float = clampf(p_spi, 0.0, 1.0)
		var next_arm: int = clampi(p_armor, 0, 20)
		var next_oxy: float = clampf(p_oxy, 0.0, 1.0)
		var want_top_row: bool = (next_arm > 0) or (next_oxy < 0.999)
		var want_h: float = 30.0 if want_top_row else 16.0
		var changed: bool = (
			absf(next_hp - hp_ratio) > 0.004
			or absf(next_gh - hp_ghost_ratio) > 0.005
			or absf(next_sta - stamina_ratio) > 0.004
			or absf(next_spi - spirit_ratio) > 0.005
			or next_arm != armor_points
			or absf(next_oxy - oxygen_ratio) > 0.004
			or p_flash != damage_flash
			or absf(custom_minimum_size.y - want_h) > 0.5
		)
		if not changed:
			return
		hp_ratio = next_hp
		hp_ghost_ratio = next_gh
		stamina_ratio = next_sta
		spirit_ratio = next_spi
		armor_points = next_arm
		oxygen_ratio = next_oxy
		damage_flash = p_flash
		custom_minimum_size = Vector2(HOTBAR_TOTAL_WIDTH_PX, want_h)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x if size.x > 40.0 else HOTBAR_TOTAL_WIDTH_PX
		var has_row4: bool = is_armor_row_visible() or is_oxygen_row_visible()
		var row3_y: float = 20.0 if has_row4 else 6.0
		var row4_y: float = 6.0
		var step_x: float = 15.5

		# Row 3 Left: 10 Vector Heart Pips
		var hp_units: float = hp_ratio * float(PIP_COUNT)
		var gh_units: float = hp_ghost_ratio * float(PIP_COUNT)
		for i in range(PIP_COUNT):
			var cx: float = 7.5 + float(i) * step_x
			var fill_amt: float = clampf(hp_units - float(i), 0.0, 1.0)
			var gh_amt: float = clampf(gh_units - float(i), 0.0, 1.0)
			_draw_vector_heart(Vector2(cx, row3_y), fill_amt, gh_amt, damage_flash)

		# Row 3 Right: 10 Vector Amber Stamina / Hunger Emblems (right-aligned over right half of XP bar)
		var sta_units: float = stamina_ratio * float(PIP_COUNT)
		for i in range(PIP_COUNT):
			var cx_r: float = w - 7.5 - float(PIP_COUNT - 1 - i) * step_x
			var s_amt: float = clampf(sta_units - float(i), 0.0, 1.0)
			_draw_vector_stamina_pip(Vector2(cx_r, row3_y), s_amt)

		# Compact 2px Spirit meter underline beneath the right-half Stamina row
		var spi_left: float = w - 7.5 - float(PIP_COUNT - 1) * step_x - 5.0
		var spi_total_w: float = float(PIP_COUNT - 1) * step_x + 10.0
		draw_rect(Rect2(spi_left, row3_y + 6.5, spi_total_w, 2.0), Color(0.06, 0.09, 0.16, 0.80), true)
		if spirit_ratio > 0.01:
			draw_rect(Rect2(spi_left, row3_y + 6.5, spi_total_w * spirit_ratio, 2.0), UITheme.COLOR_RPG_SP, true)

		# Row 4 Left (CONDITIONAL): 10 Metallic Vector Armor Shield Pips (ONLY when armor > 0)
		if is_armor_row_visible():
			var arm_units: float = (float(armor_points) / 20.0) * float(PIP_COUNT)
			for i in range(PIP_COUNT):
				var ax: float = 7.5 + float(i) * step_x
				var a_amt: float = clampf(arm_units - float(i), 0.0, 1.0)
				_draw_vector_armor_shield(Vector2(ax, row4_y), a_amt)

		# Row 4 Right (CONDITIONAL): 10 Shimmering Sky-Blue Air Bubbles (ONLY when oxygen < 100%)
		if is_oxygen_row_visible():
			var oxy_units: float = oxygen_ratio * float(PIP_COUNT)
			for i in range(PIP_COUNT):
				var ox: float = w - 7.5 - float(PIP_COUNT - 1 - i) * step_x
				var o_amt: float = clampf(oxy_units - float(i), 0.0, 1.0)
				_draw_vector_air_bubble(Vector2(ox, row4_y), o_amt)

	func _draw_vector_heart(c: Vector2, fill_amt: float, ghost_amt: float, flash: bool) -> void:
		var outline_c: Color = Color("#FFF6D6") if flash else Color(0.06, 0.03, 0.05, 0.94)
		var pts := PackedVector2Array([
			c + Vector2(0.0, 5.2),
			c + Vector2(-5.4, 0.2),
			c + Vector2(-5.2, -3.2),
			c + Vector2(-2.6, -4.8),
			c + Vector2(0.0, -2.4),
			c + Vector2(2.6, -4.8),
			c + Vector2(5.2, -3.2),
			c + Vector2(5.4, 0.2),
		])
		draw_colored_polygon(pts, Color(0.13, 0.06, 0.08, 0.88))
		if ghost_amt > fill_amt + 0.05:
			draw_colored_polygon(pts, Color(0.96, 0.84, 0.48, 0.55))
		if fill_amt >= 0.72:
			draw_colored_polygon(pts, Color("#E53844"))
			draw_circle(c + Vector2(-2.2, -2.2), 1.1, Color(1.0, 0.92, 0.92, 0.85))
		elif fill_amt >= 0.20:
			var half_pts := PackedVector2Array([
				c + Vector2(0.0, 5.0),
				c + Vector2(-5.2, 0.2),
				c + Vector2(-5.0, -3.1),
				c + Vector2(-2.5, -4.6),
				c + Vector2(0.0, -2.3),
			])
			draw_colored_polygon(half_pts, Color("#E53844"))
		var cl: PackedVector2Array = pts.duplicate()
		cl.append(pts[0])
		draw_polyline(cl, outline_c, 1.2)

	func _draw_vector_stamina_pip(c: Vector2, fill_amt: float) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0.0, -5.0),
			c + Vector2(4.4, -0.8),
			c + Vector2(2.2, 4.8),
			c + Vector2(-2.2, 4.8),
			c + Vector2(-4.4, -0.8),
		])
		draw_colored_polygon(pts, Color(0.12, 0.09, 0.05, 0.86))
		if fill_amt >= 0.72:
			draw_colored_polygon(pts, UITheme.COLOR_RPG_ST)
			draw_circle(c + Vector2(0.0, -1.0), 1.3, Color("#FFF3C4"))
		elif fill_amt >= 0.20:
			var half_p := PackedVector2Array([
				c + Vector2(0.0, -4.8),
				c + Vector2(4.2, -0.8),
				c + Vector2(2.0, 4.6),
				c + Vector2(0.0, 4.6),
			])
			draw_colored_polygon(half_p, UITheme.COLOR_RPG_ST)
		var cl: PackedVector2Array = pts.duplicate()
		cl.append(pts[0])
		draw_polyline(cl, Color(0.06, 0.05, 0.02, 0.92), 1.1)

	func _draw_vector_armor_shield(c: Vector2, fill_amt: float) -> void:
		var pts := PackedVector2Array([
			c + Vector2(-4.6, -4.6),
			c + Vector2(4.6, -4.6),
			c + Vector2(4.4, 0.8),
			c + Vector2(0.0, 5.0),
			c + Vector2(-4.4, 0.8),
		])
		draw_colored_polygon(pts, Color(0.10, 0.12, 0.16, 0.85))
		if fill_amt >= 0.55:
			draw_colored_polygon(pts, Color("#C6D3E6"))
			draw_line(c + Vector2(-2.6, -2.8), c + Vector2(2.4, -2.8), Color("#FFFFFF"), 1.2)
		elif fill_amt >= 0.15:
			var half_s := PackedVector2Array([
				c + Vector2(-4.4, -4.4),
				c + Vector2(0.0, -4.4),
				c + Vector2(0.0, 4.8),
				c + Vector2(-4.2, 0.8),
			])
			draw_colored_polygon(half_s, Color("#9FB0C8"))
		var cl: PackedVector2Array = pts.duplicate()
		cl.append(pts[0])
		draw_polyline(cl, Color(0.05, 0.07, 0.10, 0.94), 1.1)

	func _draw_vector_air_bubble(c: Vector2, fill_amt: float) -> void:
		if fill_amt <= 0.08:
			draw_arc(c, 4.3, 0.0, TAU, 14, Color(0.35, 0.72, 0.90, 0.30), 1.0)
			return
		var r: float = 4.5 if fill_amt >= 0.5 else 3.2
		draw_circle(c, r, Color(0.24, 0.78, 0.98, 0.52))
		draw_arc(c, r, 0.0, TAU, 16, Color("#9DF0FF"), 1.2)
		draw_circle(c + Vector2(-1.4, -1.4), 1.1, Color("#FFFFFF"))


class _StatusEffectSquare:
	extends PanelContainer

	var badge_label: Label = null
	var timer_label: Label = null

	func _init(code_txt: String, sub_txt: String, border_col: Color, tooltip: String) -> void:
		custom_minimum_size = Vector2(32.0, 32.0)
		tooltip_text = tooltip
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.12, 0.86)
		sb.border_color = border_col
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 2.0
		sb.content_margin_right = 2.0
		sb.content_margin_top = 1.0
		sb.content_margin_bottom = 1.0
		add_theme_stylebox_override("panel", sb)

		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE

		badge_label = Label.new()
		badge_label.text = code_txt
		badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_bold_font(badge_label, 10, border_col)
		v.add_child(badge_label)

		timer_label = Label.new()
		timer_label.text = sub_txt
		timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		timer_label.add_theme_font_size_override("font_size", 8)
		timer_label.add_theme_color_override("font_color", Color("#EAE0CC"))
		v.add_child(timer_label)
		add_child(v)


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
var _cached_hotbar_names: Array[String] = []
var _cached_active_slot: int = -1
var _cached_skill_texts: Dictionary = {}
var _cached_target_key: String = ""
var _cached_prompt_key: String = ""
var _cached_weather_key: String = ""
var _cached_skill_row_visible: bool = false
var _cached_xp_level: int = -1
var _cached_status_strip_key: String = ""
var _cached_armor_pill_pts: int = -1

var _compass_accum: float = 1.0
var _weather_accum: float = 1.0
var _interact_accum: float = 1.0
var _skill_accum: float = 0.2
var _exclusion_accum: float = 0.5
var _status_strip_accum: float = 0.3
var _combat_context_timer: float = 0.0
var _item_tooltip_timer: float = 0.0
var _damage_flash_timer: float = 0.0
var _hp_heal_flash_timer: float = 0.0
var _hp_shake_timer: float = 0.0
var _mp_pulse_timer: float = 0.0
var _st_pulse_timer: float = 0.0
var _prev_mp_val: float = -1.0
var _prev_st_val: float = -1.0
var _low_hp_vignette: _LowHpVignette = null
var _low_hp_vignette_alpha: float = 0.0
var _low_hp_vignette_pulse: float = 0.0

var _level_up_banner_panel: PanelContainer = null
var _level_up_title_label: Label = null
var _level_up_sub_label: Label = null
var _level_up_timer: float = 0.0

var _toast_entries: Array[Dictionary] = []
var _controls_tip_remaining: float = 0.0
var _controls_tip_shown_once: bool = false
var _controls_manual_toggle: bool = false
var _last_skill_cd_nonzero: bool = false

var _clock_phase_icon: _ClockPhaseIcon = null
var _rpg_armor_pill: PanelContainer = null
var _rpg_armor_label: Label = null
var _java_bars_container: VBoxContainer = null
var _hotbar_glyphs: Array[HudIconPainter] = []
var _hotbar_mini_bars: Array[ProgressBar] = []
var _offhand_glyph: HudIconPainter = null
var _offhand_cd_bar: ProgressBar = null

var _fruit_row_box: VBoxContainer = null
var _fruit_header_label: Label = null
var _fruit_xp_bar: ProgressBar = null
var _fruit_skills_label: Label = null
var _fruit_sea_warn_label: Label = null
var _cached_fruit_key: String = ""
var _fruit_accum: float = 0.25
var _fruit_is_active: bool = false
var _fruit_sea_weakness: bool = false
var _fruit_hud_summary_cache: Dictionary = {}

var _insomnia_warn_label: Label = null
var _cached_insomnia_key: String = ""
var _insomnia_accum: float = 0.25
var _insomnia_days_cached: int = 0
var _has_bed_cached: bool = false

var _combat_overlay: CombatHudOverlay = null
var _compass_bar: CompassBarWidget = null
var _active_quest_card: PanelContainer = null
var _active_quest_title: Label = null
var _active_quest_sub: Label = null
var _hud_idle_timer: float = 0.0
var _dynamic_hud_alpha: float = 1.0
var _last_hud_hp: float = -1.0
var _last_hud_pos: Vector3 = Vector3.ZERO


func build_all(hud: HUDController) -> void:
	_cached_hotbar_names.resize(HOTBAR_SLOT_COUNT)
	for i in range(HOTBAR_SLOT_COUNT):
		_cached_hotbar_names[i] = ""
	_build_low_hp_vignette(hud)
	_build_vitals_cluster(hud)
	_build_top_compass_and_target(hud)
	_build_banner_toast(hud)
	_build_level_up_banner(hud)
	_build_minimap_and_menu_btn(hud)
	_build_crosshair_and_prompt(hud)
	_build_hotbar_panel(hud)
	_build_bottom_corners(hud)


func _build_low_hp_vignette(hud: HUDController) -> void:
	_low_hp_vignette = _LowHpVignette.new()
	hud.add_child(_low_hp_vignette)


func _build_level_up_banner(hud: HUDController) -> void:
	_level_up_banner_panel = PanelContainer.new()
	_level_up_banner_panel.name = "LevelUpBannerPanel"
	_level_up_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_level_up_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_level_up_banner_panel.offset_left = -220.0
	_level_up_banner_panel.offset_right = 220.0
	_level_up_banner_panel.offset_top = 86.0
	_level_up_banner_panel.offset_bottom = 148.0
	_level_up_banner_panel.visible = false
	_level_up_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_panel(_level_up_banner_panel, true, UITheme.COLOR_BRASS_BRIGHT, false, 16, 10)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var emblem_l := IconPainter.new("xp", Vector2(22.0, 22.0))
	emblem_l.name = "LevelUpEmblemLeft"
	row.add_child(emblem_l)

	var txt_v := VBoxContainer.new()
	txt_v.alignment = BoxContainer.ALIGNMENT_CENTER
	txt_v.add_theme_constant_override("separation", 2)
	txt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_level_up_title_label = Label.new()
	_level_up_title_label.name = "LevelUpBannerTitle"
	_level_up_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_display_font(_level_up_title_label, 16, UITheme.COLOR_JAVA_SPLASH)
	txt_v.add_child(_level_up_title_label)

	_level_up_sub_label = Label.new()
	_level_up_sub_label.name = "LevelUpBannerSubtitle"
	_level_up_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_bold_font(_level_up_sub_label, 11, UITheme.COLOR_PARCHMENT)
	UITheme.apply_hud_shadow(_level_up_sub_label)
	txt_v.add_child(_level_up_sub_label)

	row.add_child(txt_v)

	var emblem_r := IconPainter.new("xp", Vector2(22.0, 22.0))
	emblem_r.name = "LevelUpEmblemRight"
	row.add_child(emblem_r)

	_level_up_banner_panel.add_child(row)
	hud.add_child(_level_up_banner_panel)


func show_level_up_banner(title: String, subtitle: String = "", duration: float = 3.2, reduced_motion: bool = false) -> void:
	if _level_up_banner_panel == null:
		return
	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		return
	_level_up_title_label.text = clean_title
	_level_up_sub_label.text = subtitle.strip_edges()
	_level_up_sub_label.visible = not _level_up_sub_label.text.is_empty()
	_level_up_timer = maxf(0.5, duration)
	UITheme.animate_modal_open(_level_up_banner_panel, reduced_motion)



func _build_vitals_cluster(hud: HUDController) -> void:
	hud._tl_cluster = VBoxContainer.new()
	hud._tl_cluster.name = "TopLeftRpgHudCluster"
	hud._tl_cluster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._tl_cluster.offset_left = 14.0
	hud._tl_cluster.offset_top = 10.0
	hud._tl_cluster.offset_right = 252.0
	hud._tl_cluster.offset_bottom = 94.0
	hud._tl_cluster.add_theme_constant_override("separation", 3)
	hud._tl_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud._tl_cluster)
	hud._tl_cluster.resized.connect(func():
		if hud.loop_hud != null and hud.loop_hud.visible:
			hud._update_core_loop_visibility()
	)

	hud.vitals_panel = PanelContainer.new()
	hud.vitals_panel.name = "RpgHudVitalsPanel"
	hud.vitals_panel.custom_minimum_size = Vector2(236.0, 0.0)
	var vit_v := VBoxContainer.new()
	vit_v.add_theme_constant_override("separation", 3)

	# Top row: Left Hero Portrait/Crest + Level Medal | Right Crest Header + Tightly Stacked HP/SP/ST Bars
	var frame_row := HBoxContainer.new()
	frame_row.add_theme_constant_override("separation", 8)

	var portrait := _RpgHeroPortraitBadge.new()
	hud.rpg_portrait_badge = portrait
	frame_row.add_child(portrait)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 2)
	_build_crest_row(hud, right_col)
	_build_vital_bars(hud, right_col)
	frame_row.add_child(right_col)
	vit_v.add_child(frame_row)

	# Slim Clock & Biome + Armor Indicator Strip
	_build_weather_row(hud, vit_v)
	_build_fruit_row(vit_v)
	_build_insomnia_row(vit_v)

	hud.vitals_panel.add_child(vit_v)
	hud._tl_cluster.add_child(hud.vitals_panel)

	var perf_layer := CanvasLayer.new()
	perf_layer.name = "PerfStatsOverlayLayer"
	perf_layer.layer = 20
	hud.add_child(perf_layer)
	hud.perf_stats_panel = PanelContainer.new()
	hud.perf_stats_panel.name = "PerfStatsPanel"
	hud.perf_stats_panel.visible = false
	hud.perf_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.perf_stats_panel.anchor_left = 1.0
	hud.perf_stats_panel.anchor_right = 1.0
	hud.perf_stats_panel.anchor_top = 0.0
	hud.perf_stats_panel.anchor_bottom = 0.0
	hud.perf_stats_panel.offset_left = -436.0
	hud.perf_stats_panel.offset_right = -12.0
	hud.perf_stats_panel.offset_top = 12.0
	hud.perf_stats_panel.offset_bottom = 84.0
	var perf_sb := StyleBoxFlat.new()
	perf_sb.bg_color = Color(0.05, 0.07, 0.11, 0.84)
	perf_sb.border_color = UITheme.COLOR_BRASS
	perf_sb.set_border_width_all(1)
	perf_sb.set_corner_radius_all(5)
	perf_sb.set_content_margin_all(7)
	hud.perf_stats_panel.add_theme_stylebox_override("panel", perf_sb)
	hud.perf_stats_label = Label.new()
	hud.perf_stats_label.text = "PERF: -- FPS"
	hud.perf_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.perf_stats_label.add_theme_font_size_override("font_size", 11)
	hud.perf_stats_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
	hud.perf_stats_panel.add_child(hud.perf_stats_label)
	perf_layer.add_child(hud.perf_stats_panel)


func _build_crest_row(hud: HUDController, parent_v: VBoxContainer) -> void:
	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 4)

	hud.sequence_crest_panel = PanelContainer.new()
	hud.sequence_crest_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var crest_box := HBoxContainer.new()
	crest_box.add_theme_constant_override("separation", 4)
	crest_box.add_child(UITheme.make_icon_rect("star", 11.0, UITheme.COLOR_BRASS_BRIGHT))
	hud.sequence_crest_label = Label.new()
	hud.sequence_crest_label.text = "BLACKSMITH · MORTAL"
	hud.sequence_crest_label.clip_text = true
	hud.sequence_crest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_display_font(hud.sequence_crest_label, 10, UITheme.COLOR_BRASS_BRIGHT)
	crest_box.add_child(hud.sequence_crest_label)
	hud.sequence_crest_panel.add_child(crest_box)
	crest_row.add_child(hud.sequence_crest_panel)

	_rpg_armor_pill = PanelContainer.new()
	_rpg_armor_pill.name = "RpgArmorIndicatorPill"
	_rpg_armor_pill.visible = false
	UITheme.style_pill(_rpg_armor_pill, Color("#B8C6DB"), UITheme.COLOR_OBSIDIAN, false, false, 4)
	_rpg_armor_label = Label.new()
	_rpg_armor_label.text = "DEF +0"
	_rpg_armor_label.add_theme_font_size_override("font_size", 9)
	_rpg_armor_label.add_theme_color_override("font_color", Color("#DCE6F5"))
	_rpg_armor_pill.add_child(_rpg_armor_label)
	crest_row.add_child(_rpg_armor_pill)

	hud.aura_pill_panel = PanelContainer.new()
	hud.aura_pill_panel.visible = false
	hud.aura_pill_label = Label.new()
	hud.aura_pill_label.text = "Aura"
	hud.aura_pill_label.add_theme_font_size_override("font_size", 9)
	hud.aura_pill_panel.add_child(hud.aura_pill_label)
	crest_row.add_child(hud.aura_pill_panel)
	parent_v.add_child(crest_row)


func _build_vital_bars(hud: HUDController, parent_v: VBoxContainer) -> void:
	var bars_grid := GridContainer.new()
	bars_grid.columns = 3
	bars_grid.add_theme_constant_override("h_separation", 5)
	bars_grid.add_theme_constant_override("v_separation", 2)

	var hp_pair: Array = _make_vital_row(bars_grid, "HP", 9.0, true, UITheme.COLOR_RPG_HP, hud)
	hud.hp_bar = hp_pair[0] as ProgressBar
	hud.hp_val_label = hp_pair[1] as Label

	var spi_pair: Array = _make_vital_row(bars_grid, "SP", 6.0, false, UITheme.COLOR_RPG_SP, hud)
	hud.spirit_bar = spi_pair[0] as ProgressBar
	hud.spirit_val_label = spi_pair[1] as Label

	var sta_pair: Array = _make_vital_row(bars_grid, "ST", 6.0, false, UITheme.COLOR_RPG_ST, hud)
	hud.stamina_bar = sta_pair[0] as ProgressBar
	hud.stamina_val_label = sta_pair[1] as Label
	parent_v.add_child(bars_grid)


func _make_vital_row(grid: GridContainer, tag: String, bar_h: float, with_ghost: bool, tag_col: Color, hud: HUDController) -> Array:
	var k_lbl := Label.new()
	k_lbl.text = tag
	k_lbl.custom_minimum_size = Vector2(18.0, bar_h + 2.0)
	k_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_bold_font(k_lbl, 9, tag_col.lerp(Color.WHITE, 0.35))
	UITheme.apply_hud_shadow(k_lbl)
	grid.add_child(k_lbl)

	var bar: ProgressBar
	if with_ghost:
		var wrap := Control.new()
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.custom_minimum_size = Vector2(110.0, bar_h)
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
		bar.custom_minimum_size = Vector2(110.0, bar_h)
		bar.show_percentage = false
		grid.add_child(bar)

	var v_lbl := Label.new()
	v_lbl.text = "100/100"
	v_lbl.custom_minimum_size = Vector2(52.0, bar_h + 2.0)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v_lbl.add_theme_font_size_override("font_size", 9)
	UITheme.apply_hud_shadow(v_lbl)
	grid.add_child(v_lbl)
	return [bar, v_lbl]


func _build_weather_row(hud: HUDController, vit_v: VBoxContainer) -> void:
	hud.weather_pill_panel = PanelContainer.new()
	hud.weather_pill_panel.name = "RpgClockBiomePill"
	var w_v := VBoxContainer.new()
	w_v.add_theme_constant_override("separation", 1)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 5)
	_clock_phase_icon = _ClockPhaseIcon.new()
	top_line.add_child(_clock_phase_icon)

	hud.weather_title_label = Label.new()
	hud.weather_title_label.text = "09:30 Day · Dawnlight Hub"
	hud.weather_title_label.clip_text = true
	hud.weather_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud.weather_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.weather_title_label.add_theme_font_size_override("font_size", 10)
	UITheme.apply_hud_shadow(hud.weather_title_label)
	top_line.add_child(hud.weather_title_label)

	hud.temperature_pill_label = Label.new()
	hud.temperature_pill_label.name = "TemperaturePillLabel"
	hud.temperature_pill_label.text = "21°C"
	hud.temperature_pill_label.tooltip_text = "Felt Temperature (Comfortable)"
	hud.temperature_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_bold_font(hud.temperature_pill_label, 10, UITheme.COLOR_PARCHMENT)
	UITheme.apply_hud_shadow(hud.temperature_pill_label)
	top_line.add_child(hud.temperature_pill_label)
	w_v.add_child(top_line)

	hud.weather_detail_label = Label.new()
	hud.weather_detail_label.text = ""
	hud.weather_detail_label.visible = false
	hud.weather_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.weather_detail_label.add_theme_font_size_override("font_size", 9)
	hud.weather_detail_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	w_v.add_child(hud.weather_detail_label)
	hud.weather_pill_panel.add_child(w_v)
	vit_v.add_child(hud.weather_pill_panel)


func _build_top_compass_and_target(hud: HUDController) -> void:
	_compass_bar = CompassBarWidget.new()
	_compass_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass_bar.offset_left = -230.0
	_compass_bar.offset_right = 230.0
	_compass_bar.offset_top = 4.0
	_compass_bar.offset_bottom = 52.0
	_compass_bar.visible = false
	hud.add_child(_compass_bar)

	hud.top_panel = PanelContainer.new()
	hud.top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.top_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.top_panel.offset_left = -165.0
	hud.top_panel.offset_right = 165.0
	hud.top_panel.offset_top = 6.0
	hud.top_panel.offset_bottom = 28.0
	hud.top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.compass_label = Label.new()
	hud.compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.compass_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.compass_label.clip_text = false
	UITheme.apply_bold_font(hud.compass_label, 10, UITheme.COLOR_PARCHMENT)
	UITheme.apply_hud_shadow(hud.compass_label)
	hud.top_panel.add_child(hud.compass_label)
	hud.add_child(hud.top_panel)

	# Top-Center Java Edition Boss Bar / RPG-Hud Entity Inspect Bar anchored beneath Top Horizon Compass
	hud.target_panel = PanelContainer.new()
	hud.target_panel.name = "JavaBossEntityBar"
	hud.target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud.target_panel.offset_left = -210.0
	hud.target_panel.offset_right = 210.0
	hud.target_panel.offset_top = 52.0
	hud.target_panel.offset_bottom = 118.0
	hud.target_panel.visible = false
	hud.target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var target_v := VBoxContainer.new()
	target_v.add_theme_constant_override("separation", 3)
	hud.target_name_label = Label.new()
	hud.target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_display_font(hud.target_name_label, 13, Color("#FFF3D6"))
	target_v.add_child(hud.target_name_label)

	var t_bar_wrap := Control.new()
	t_bar_wrap.custom_minimum_size = Vector2(0.0, 10.0)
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

	hud.target_posture_bar = ProgressBar.new()
	hud.target_posture_bar.name = "TargetPostureBar"
	hud.target_posture_bar.custom_minimum_size = Vector2(0.0, 4.0)
	hud.target_posture_bar.show_percentage = false
	hud.target_posture_bar.max_value = 100.0
	hud.target_posture_bar.value = 0.0
	target_v.add_child(hud.target_posture_bar)

	hud.target_status_label = Label.new()
	hud.target_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.target_status_label.add_theme_font_size_override("font_size", 10)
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
	hud.banner_toast_panel.offset_top = 54.0
	hud.banner_toast_panel.offset_bottom = 108.0
	hud.banner_toast_panel.z_index = 60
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
	_active_quest_card = PanelContainer.new()
	_active_quest_card.name = "ActiveQuestTrackerCard"
	_active_quest_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_active_quest_card.offset_left = 14.0
	_active_quest_card.offset_top = 114.0
	_active_quest_card.offset_right = 278.0
	_active_quest_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_quest_card.visible = false
	var aq_v := VBoxContainer.new()
	aq_v.add_theme_constant_override("separation", 2)
	_active_quest_title = Label.new()
	UITheme.apply_bold_font(_active_quest_title, 11, UITheme.COLOR_BRASS_BRIGHT)
	aq_v.add_child(_active_quest_title)
	_active_quest_sub = Label.new()
	_active_quest_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_active_quest_sub.add_theme_font_size_override("font_size", 10)
	aq_v.add_child(_active_quest_sub)
	_active_quest_card.add_child(aq_v)
	UITheme.style_minimal_hud_card(_active_quest_card, UITheme.COLOR_BRASS, false, 8, 5, UITheme.RADIUS_SM)
	hud.add_child(_active_quest_card)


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

	# Top-Right Compact 32x32 Status Effects Strip tucked neatly below JourneyMap minimap
	hud.status_effects_strip = HBoxContainer.new()
	hud.status_effects_strip.name = "TopRightStatusEffectsStrip"
	hud.status_effects_strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud.status_effects_strip.alignment = BoxContainer.ALIGNMENT_END
	hud.status_effects_strip.offset_left = -236.0
	hud.status_effects_strip.offset_right = -12.0
	hud.status_effects_strip.offset_top = 150.0
	hud.status_effects_strip.offset_bottom = 184.0
	hud.status_effects_strip.add_theme_constant_override("separation", 4)
	hud.status_effects_strip.visible = false
	hud.status_effects_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud.status_effects_strip)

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
	_combat_overlay = CombatHudOverlay.new()
	_combat_overlay.name = "CombatHudOverlay"
	_combat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_combat_overlay)

	hud.crosshair_label = Label.new()
	hud.crosshair_label.text = ""
	hud.crosshair_label.visible = false
	hud.crosshair_label.set_anchors_preset(Control.PRESET_CENTER)
	hud.crosshair_label.offset_left = -8.0
	hud.crosshair_label.offset_top = -12.0
	hud.crosshair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_hud_shadow(hud.crosshair_label)
	hud.add_child(hud.crosshair_label)

	hud.interact_prompt_panel = PanelContainer.new()
	hud.interact_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.interact_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.interact_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.interact_prompt_panel.offset_left = -180.0
	hud.interact_prompt_panel.offset_right = 180.0
	hud.interact_prompt_panel.offset_bottom = -104.0
	hud.interact_prompt_panel.offset_top = -136.0
	hud.interact_prompt_panel.visible = false
	hud.interact_prompt_label = Label.new()
	hud.interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.interact_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_bold_font(hud.interact_prompt_label, 13, UITheme.COLOR_BRASS_BRIGHT)
	UITheme.apply_hud_shadow(hud.interact_prompt_label)
	hud.interact_prompt_panel.add_child(hud.interact_prompt_label)
	hud.add_child(hud.interact_prompt_panel)


func _build_hotbar_panel(hud: HUDController) -> void:
	# Total dock width = 34 (Off-Hand) + 10 (gap) + 322 (9-Slot Hotbar) = 366px
	hud.hb_panel = PanelContainer.new()
	hud.hb_panel.name = "JavaEditionActionDock"
	hud.hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.hb_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.hb_panel.offset_left = -188.0
	hud.hb_panel.offset_right = 188.0
	hud.hb_panel.offset_bottom = -6.0
	hud.hb_panel.offset_top = -72.0
	hud.hb_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.hb_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var hb_v := VBoxContainer.new()
	hb_v.add_theme_constant_override("separation", 2)
	hb_v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Contextual Combat Skill Pills ([Z] [X] [C] [V] [F])
	hud._skill_row_box = HBoxContainer.new()
	hud._skill_row_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hud._skill_row_box.add_theme_constant_override("separation", 4)
	hud._skill_row_box.visible = false
	hud._skill_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		sp_lbl.add_theme_font_size_override("font_size", 9)
		sp_v.add_child(sp_lbl)

		var sp_bar := ProgressBar.new()
		sp_bar.min_value = 0.0
		sp_bar.max_value = 1.0
		sp_bar.value = 1.0
		sp_bar.show_percentage = false
		sp_bar.custom_minimum_size = Vector2(0.0, 2.5)
		sp_v.add_child(sp_bar)
		sp_pan.add_child(sp_v)
		hud._skill_row_box.add_child(sp_pan)
		hud._skillbar_pills[k_id] = {"panel": sp_pan, "label": sp_lbl, "bar": sp_bar, "max_cd": 0.0}
	hb_v.add_child(hud._skill_row_box)

	# Fading Selected Item Tooltip (2.2s fade-out whenever active hotbar slot changes)
	hud.hotbar_item_tooltip_label = Label.new()
	hud.hotbar_item_tooltip_label.name = "JavaSelectedItemTooltip"
	hud.hotbar_item_tooltip_label.text = ""
	hud.hotbar_item_tooltip_label.visible = false
	hud.hotbar_item_tooltip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_bold_font(hud.hotbar_item_tooltip_label, 12, Color("#FFF6D6"))
	hud.hotbar_item_tooltip_label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.94))
	hud.hotbar_item_tooltip_label.add_theme_constant_override("outline_size", 2)
	hud.hotbar_item_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb_v.add_child(hud.hotbar_item_tooltip_label)

	# Upper Java Edition Vitals & XP Stack aligned directly above the 9-Slot Hotbar (offset 48px right of Off-Hand)
	var upper_align := HBoxContainer.new()
	upper_align.alignment = BoxContainer.ALIGNMENT_CENTER
	upper_align.add_theme_constant_override("separation", 0)
	upper_align.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var offhand_spacer := Control.new()
	offhand_spacer.custom_minimum_size = Vector2(HOTBAR_CELL_PX + 10.0, 0.0)
	offhand_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upper_align.add_child(offhand_spacer)

	_java_bars_container = VBoxContainer.new()
	_java_bars_container.name = "JavaVitalsAndXpStack"
	_java_bars_container.custom_minimum_size = Vector2(HOTBAR_TOTAL_WIDTH_PX, 0.0)
	_java_bars_container.add_theme_constant_override("separation", 2)
	_java_bars_container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Rows 4 & 3: Conditional Armor (>0) & Oxygen (<100%), plus 10 Hearts & 10 Stamina emblems
	var pip_strip := _JavaVitalsPipStrip.new()
	hud.java_vitals_strip = pip_strip
	_java_bars_container.add_child(pip_strip)

	# Row 2: Slender 6px 18-Segment Emerald XP Bar + Centered Level Number right above midpoint
	var xp_wrap := Control.new()
	xp_wrap.custom_minimum_size = Vector2(HOTBAR_TOTAL_WIDTH_PX, 8.0)
	xp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var xp_bar := _JavaExperienceBar.new()
	xp_bar.position = Vector2(0.0, 2.0)
	xp_bar.size = Vector2(HOTBAR_TOTAL_WIDTH_PX, 6.0)
	hud.java_xp_bar = xp_bar
	xp_wrap.add_child(xp_bar)

	hud.java_xp_level_label = Label.new()
	hud.java_xp_level_label.name = "JavaXpLevelLabel"
	hud.java_xp_level_label.text = "1"
	hud.java_xp_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.java_xp_level_label.anchor_left = 0.5
	hud.java_xp_level_label.anchor_right = 0.5
	hud.java_xp_level_label.offset_left = -26.0
	hud.java_xp_level_label.offset_right = 26.0
	hud.java_xp_level_label.offset_top = -11.0
	hud.java_xp_level_label.offset_bottom = 6.0
	UITheme.apply_bold_font(hud.java_xp_level_label, 12, UITheme.COLOR_JAVA_XP)
	hud.java_xp_level_label.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.03, 0.96))
	hud.java_xp_level_label.add_theme_constant_override("outline_size", 3)
	hud.java_xp_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_wrap.add_child(hud.java_xp_level_label)

	_java_bars_container.add_child(xp_wrap)
	upper_align.add_child(_java_bars_container)
	hb_v.add_child(upper_align)

	# Row 1: Off-Hand / Grapple Slot (10px left of Slot 1) + Crisp 9-Slot Java Edition Hotbar
	var dock_row := HBoxContainer.new()
	dock_row.name = "JavaDockBottomRow"
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_theme_constant_override("separation", 10)
	dock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hud.java_offhand_slot = PanelContainer.new()
	hud.java_offhand_slot.name = "JavaOffhandSlot"
	hud.java_offhand_slot.custom_minimum_size = Vector2(HOTBAR_CELL_PX, HOTBAR_CELL_PX)
	UITheme.style_java_hotbar_slot(hud.java_offhand_slot, false, false, true)
	var off_overlay := Control.new()
	off_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	off_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offhand_glyph = IconPainter.new("hook", Vector2(16.0, 16.0))
	_offhand_glyph.name = "OffhandIconPainter"
	_offhand_glyph.anchor_left = 0.5
	_offhand_glyph.anchor_right = 0.5
	_offhand_glyph.offset_left = -8.0
	_offhand_glyph.offset_right = 8.0
	_offhand_glyph.offset_top = 4.0
	_offhand_glyph.offset_bottom = 20.0
	off_overlay.add_child(_offhand_glyph)

	hud.java_offhand_label = Label.new()
	hud.java_offhand_label.name = "JavaOffhandKeyLabel"
	hud.java_offhand_label.text = "[G]"
	hud.java_offhand_label.position = Vector2(1.0, 0.0)
	hud.java_offhand_label.add_theme_font_size_override("font_size", 8)
	hud.java_offhand_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	UITheme.apply_hud_shadow(hud.java_offhand_label)
	off_overlay.add_child(hud.java_offhand_label)

	_offhand_cd_bar = ProgressBar.new()
	_offhand_cd_bar.show_percentage = false
	_offhand_cd_bar.min_value = 0.0
	_offhand_cd_bar.max_value = 1.0
	_offhand_cd_bar.value = 1.0
	_offhand_cd_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_offhand_cd_bar.offset_top = -3.0
	_offhand_cd_bar.offset_bottom = -1.0
	_offhand_cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.style_progress_bar(_offhand_cd_bar, UITheme.COLOR_CYAN, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_CYAN, false)
	off_overlay.add_child(_offhand_cd_bar)
	hud.java_offhand_slot.add_child(off_overlay)
	dock_row.add_child(hud.java_offhand_slot)

	var hotbar_row := HBoxContainer.new()
	hotbar_row.name = "JavaNineSlotHotbar"
	hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_row.add_theme_constant_override("separation", int(HOTBAR_GAP_PX))
	hud._hotbar_slot_panels.clear()
	hud._hotbar_slot_labels.clear()
	_hotbar_glyphs.clear()
	_hotbar_mini_bars.clear()

	var slot_kinds: Array[String] = ["fist", "blade", "hook", "path", "potion", "potion", "potion", "potion", "spy"]
	for slot_idx: int in range(1, HOTBAR_SLOT_COUNT + 1):
		var slot_pan := PanelContainer.new()
		slot_pan.name = "HotbarSlot_%d" % slot_idx
		slot_pan.custom_minimum_size = Vector2(HOTBAR_CELL_PX, HOTBAR_CELL_PX)
		UITheme.style_java_hotbar_slot(slot_pan, slot_idx == 1, false, false)

		var cell_root := Control.new()
		cell_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		cell_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var glyph: HudIconPainter = IconPainter.new(slot_kinds[slot_idx - 1], Vector2(16.0, 16.0))
		glyph.name = "HotbarIcon_%d" % slot_idx
		glyph.anchor_left = 0.5
		glyph.anchor_right = 0.5
		glyph.offset_left = -8.0
		glyph.offset_right = 8.0
		glyph.offset_top = 2.0
		glyph.offset_bottom = 18.0
		cell_root.add_child(glyph)
		_hotbar_glyphs.append(glyph)

		var key_num := Label.new()
		key_num.name = "SlotKeyNumber"
		key_num.text = str(slot_idx)
		key_num.position = Vector2(1.0, 0.0)
		key_num.add_theme_font_size_override("font_size", 7)
		key_num.add_theme_color_override("font_color", Color("#C8CFDE"))
		UITheme.apply_hud_shadow(key_num)
		cell_root.add_child(key_num)

		var slot_lbl := Label.new()
		slot_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		slot_lbl.offset_top = -12.0
		slot_lbl.offset_bottom = -2.0
		slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		slot_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		slot_lbl.clip_text = true
		slot_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slot_lbl.max_lines_visible = 1
		slot_lbl.text = "[%d]" % slot_idx
		slot_lbl.add_theme_font_size_override("font_size", 8)
		UITheme.apply_hud_shadow(slot_lbl)
		cell_root.add_child(slot_lbl)

		var mini_bar := ProgressBar.new()
		mini_bar.show_percentage = false
		mini_bar.min_value = 0.0
		mini_bar.max_value = 1.0
		mini_bar.value = 1.0
		mini_bar.visible = (slot_idx <= 4)
		mini_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		mini_bar.offset_top = -2.0
		mini_bar.offset_bottom = 0.0
		mini_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.style_progress_bar(mini_bar, UITheme.COLOR_JAVA_XP, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, false)
		cell_root.add_child(mini_bar)
		_hotbar_mini_bars.append(mini_bar)

		slot_pan.add_child(cell_root)
		hotbar_row.add_child(slot_pan)
		hud._hotbar_slot_panels.append(slot_pan)
		hud._hotbar_slot_labels.append(slot_lbl)

	dock_row.add_child(hotbar_row)
	hb_v.add_child(dock_row)

	hud.hb_panel.add_child(hb_v)
	hud.add_child(hud.hb_panel)


func _build_bottom_corners(hud: HUDController) -> void:
	# Compact Bottom-Left Currency & Stat Pill
	hud.bl_panel = PanelContainer.new()
	hud.bl_panel.name = "BottomLeftStatusPill"
	hud.bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.bl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.bl_panel.offset_left = 14.0
	hud.bl_panel.offset_right = 224.0
	hud.bl_panel.offset_bottom = -8.0
	hud.bl_panel.offset_top = -34.0
	hud.bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bl_v := VBoxContainer.new()
	bl_v.add_theme_constant_override("separation", 2)
	hud.stat_points_badge = PanelContainer.new()
	hud.stat_points_badge.visible = false
	hud.stat_points_badge_lbl = Label.new()
	hud.stat_points_badge_lbl.text = "★ Unspent Pts [C]"
	hud.stat_points_badge_lbl.add_theme_font_size_override("font_size", 9)
	hud.stat_points_badge.add_child(hud.stat_points_badge_lbl)
	bl_v.add_child(hud.stat_points_badge)

	hud.status_label = Label.new()
	hud.status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.status_label.add_theme_font_size_override("font_size", 10)
	UITheme.apply_hud_shadow(hud.status_label)
	bl_v.add_child(hud.status_label)
	hud.bl_panel.add_child(bl_v)
	hud.add_child(hud.bl_panel)

	# Bottom-Left Fading Event / Chat Log + [T] Expandable Input (strictly Java Edition Bottom-Left!)
	hud.br_panel = PanelContainer.new()
	hud.br_panel.name = "JavaBottomLeftChatLogPanel"
	hud.br_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.br_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.br_panel.offset_left = 14.0
	hud.br_panel.offset_right = 356.0
	hud.br_panel.offset_bottom = -94.0
	hud.br_panel.offset_top = -180.0
	hud.br_panel.visible = false

	var log_v := VBoxContainer.new()
	log_v.add_theme_constant_override("separation", 4)
	hud.controls_legend_label = Label.new()
	hud.controls_legend_label.text = "[1-9] Hotbar · [LMB/RMB] Strike/Aim · [Q] Dodge · [E] Interact · [T] Java Chat\n[E] Creative/Inv · [C] Stat Sheet · [I] Workshop · [N] Skill Tree · [M] Map · [J] Journal · [F4] Spyglass · [F3] Coords\n[B] Torch · [Shift+B] Build · [V] Meditate · [Shift+R] Stance · [Shift+H] Obs Haki · [Shift+C] Skill C · [Shift+1/2/3] Fruit · [F1] Help"
	hud.controls_legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.controls_legend_label.add_theme_font_size_override("font_size", 10)
	hud.controls_legend_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hud.controls_legend_label.visible = false
	log_v.add_child(hud.controls_legend_label)

	hud.log_label = Label.new()
	hud.log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.log_label.add_theme_font_size_override("font_size", 11)
	UITheme.apply_hud_shadow(hud.log_label)
	log_v.add_child(hud.log_label)

	hud.chat_input_edit = LineEdit.new()
	hud.chat_input_edit.name = "JavaChatInputEdit"
	hud.chat_input_edit.placeholder_text = "Type message or /command... [Enter] Send · [Esc] Close"
	hud.chat_input_edit.visible = false
	hud.chat_input_edit.custom_minimum_size = Vector2(0.0, 36.0)
	UITheme.style_java_input(hud.chat_input_edit, false)
	hud.chat_input_edit.text_submitted.connect(func(submitted: String):
		hud.submit_chat_or_command(submitted)
	)
	log_v.add_child(hud.chat_input_edit)

	hud.br_panel.add_child(log_v)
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


func trigger_hotbar_item_tooltip(hud: HUDController, item_name: String) -> void:
	if hud.hotbar_item_tooltip_label == null:
		return
	var clean: String = item_name.strip_edges()
	if clean.is_empty():
		hud.hotbar_item_tooltip_label.visible = false
		_item_tooltip_timer = 0.0
		return
	hud.hotbar_item_tooltip_label.text = clean
	hud.hotbar_item_tooltip_label.modulate.a = 1.0
	hud.hotbar_item_tooltip_label.visible = true
	_item_tooltip_timer = ITEM_TOOLTIP_DURATION_SEC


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
	if hud.is_chat_input_open():
		for hline: String in hud.chat_history_lines:
			lines.append(hline)
	else:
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
	_cached_max_hp_int = -1
	_cached_sta_int = -1
	_cached_max_sta_int = -1
	_cached_spi_int = -1
	_cached_max_spi_int = -1
	_cached_status_key = ""
	_cached_stat_pts = -1
	_cached_hotbar_names.resize(HOTBAR_SLOT_COUNT)
	for i in range(HOTBAR_SLOT_COUNT):
		_cached_hotbar_names[i] = ""
	_cached_active_slot = -1
	_cached_skill_texts.clear()
	_cached_target_key = ""
	_cached_prompt_key = ""
	_cached_weather_key = ""
	_cached_xp_level = -1
	_cached_status_strip_key = ""
	_cached_armor_pill_pts = -1


func sync_frame(hud: HUDController, delta: float) -> void:
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	var red_motion: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	var cutscene_active: bool = hud._is_cutscene_active()
	var dialogue_playing: bool = hud._is_dialogue_playing()

	_sync_compass(hud, delta)
	_sync_minimap(hud, delta)
	_sync_crest_and_aura(hud)
	_sync_vitals(hud, delta, red_motion, cutscene_active)
	_sync_weather(hud, delta, hc)
	_sync_fruit_hud(hud, delta)
	_sync_insomnia_hud(hud, delta)
	_sync_oxygen_and_java_bars(hud, delta)
	_sync_status_effects_strip(hud, delta)
	_sync_bottom_left_status(hud)
	_sync_hotbar(hud, delta, hc, red_motion)
	_sync_target_bar(hud, delta, cutscene_active)
	_sync_skills_contextual(hud, delta, hc, red_motion)
	_sync_banner_toast(hud, delta, hc, red_motion, cutscene_active)
	_sync_level_up_banner(hud, delta, red_motion, cutscene_active)
	_sync_interact_prompt(hud, delta, dialogue_playing, cutscene_active)
	_sync_toast_feed(hud, delta, red_motion, cutscene_active)
	_sync_perf_and_map(hud, delta)
	_sync_nameplate_exclusions(hud, delta)
	_sync_combat_overlay(hud, delta, cutscene_active)
	_sync_compass_bar_widget(hud, cutscene_active)
	_sync_dynamic_hud_opacity(hud, delta, cutscene_active)


func _sync_oxygen_and_java_bars(hud: HUDController, delta: float) -> void:
	# Update auto oxygen ratio when submerged below ocean level or under sea-weakness hazard
	var submerged: bool = false
	if hud.player != null:
		var py: float = (hud.player.global_position.y if hud.player.is_inside_tree() else hud.player.position.y) + 1.35
		if py < SEA_SUBMERGED_HEAD_Y and hud.player.active_vehicle.is_empty():
			submerged = true
	if _fruit_sea_weakness:
		submerged = true
	if submerged:
		hud._computed_oxygen_ratio = maxf(0.0, hud._computed_oxygen_ratio - delta * 0.08)
	else:
		hud._computed_oxygen_ratio = minf(1.0, hud._computed_oxygen_ratio + delta * 0.28)

	var creative_hide: bool = hud.is_creative_hud_mode()
	if _java_bars_container != null:
		_java_bars_container.visible = not creative_hide
	if creative_hide or hud.progression == null:
		return

	if _damage_flash_timer > 0.0:
		_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)

	var max_hp_v: float = maxf(1.0, hud.progression.max_hp)
	var hp_r: float = clampf(hud.progression.hp / max_hp_v, 0.0, 1.0)
	var gh_r: float = clampf((hud._hp_ghost_value if hud._hp_ghost_value >= 0.0 else hud.progression.hp) / max_hp_v, 0.0, 1.0)
	var sta_r: float = clampf(hud.progression.stamina / maxf(1.0, hud.progression.max_stamina), 0.0, 1.0)
	var spi_r: float = clampf(hud.progression.spirituality / maxf(1.0, hud.progression.max_spirituality), 0.0, 1.0)
	var arm_pts: int = hud.get_effective_armor_points()
	var oxy_r: float = hud.get_effective_oxygen_ratio()

	if hud.java_vitals_strip is _JavaVitalsPipStrip:
		(hud.java_vitals_strip as _JavaVitalsPipStrip).update_state(hp_r, gh_r, sta_r, spi_r, arm_pts, oxy_r, _damage_flash_timer > 0.0)

	if hud.java_xp_bar is _JavaExperienceBar:
		var next_xp: float = maxf(1.0, float(hud.progression.get_xp_for_next_level()))
		(hud.java_xp_bar as _JavaExperienceBar).set_xp_ratio(float(hud.progression.xp) / next_xp)

	if hud.java_xp_level_label != null:
		var lv: int = hud.progression.level
		hud.java_xp_level_label.visible = (lv > 0)
		if lv != _cached_xp_level:
			_cached_xp_level = lv
			hud.java_xp_level_label.text = str(lv)


func _sync_status_effects_strip(hud: HUDController, delta: float) -> void:
	if hud.status_effects_strip == null:
		return
	if not hud.game_started or hud._is_cutscene_active():
		hud.status_effects_strip.visible = false
		return
	_status_strip_accum += delta
	if _status_strip_accum < 0.25:
		return
	_status_strip_accum = 0.0

	var effects: Array[Dictionary] = []
	if _has_bed_cached and _insomnia_days_cached == 0:
		effects.append({"code": "REST", "sub": "Bed", "col": UITheme.COLOR_EMERALD, "tip": "Well-Rested · Respawn Bed Bound"})
	if _fruit_is_active:
		var flv: int = int(_fruit_hud_summary_cache.get("level", 1))
		var fcat: String = String(_fruit_hud_summary_cache.get("category_short", "FRT")).substr(0, 3).to_upper()
		effects.append({"code": fcat if not fcat.is_empty() else "FRT", "sub": "Lv%d" % flv, "col": Color("#4CC9F0"), "tip": "Mystic Fruit Active"})
	if _fruit_sea_weakness:
		effects.append({"code": "SEA", "sub": "WEAK", "col": Color("#38BDF8"), "tip": "Sea Weakness — Board a Boat!"})
	if _insomnia_days_cached >= 3:
		effects.append({"code": "INS", "sub": "D%d" % _insomnia_days_cached, "col": Color("#F59E0B"), "tip": "Insomnia Warning — Sleep in a Bed"})
	if hud.player != null:
		if hud.player.aura_haki != null and hud.player.aura_haki.armament_active:
			effects.append({"code": "ARM", "sub": "S%d" % hud.player.aura_haki.armament_stage, "col": UITheme.COLOR_VIOLET, "tip": "Armament Aura Active"})
		if hud.player.perfect_dodge_buff_timer > 0.05:
			effects.append({"code": "DDG", "sub": "%.0fs" % ceilf(hud.player.perfect_dodge_buff_timer), "col": UITheme.COLOR_JAVA_SPLASH, "tip": "Perfect Dodge Focus"})
		if hud.player.archon_buff_timer > 0.05:
			effects.append({"code": "ARC", "sub": "%.0fs" % ceilf(hud.player.archon_buff_timer), "col": UITheme.COLOR_CYAN, "tip": "Archon Surge"})
	if hud.harvest_food_system != null and not hud.harvest_food_system.active_perfume_id.is_empty():
		var active_perf: Dictionary = hud.harvest_food_system.get_active_perfume()
		var p_name: String = String(active_perf.get("name", "Perfume"))
		effects.append({"code": "PRF", "sub": "+5%", "col": UITheme.COLOR_BRASS_BRIGHT, "tip": "%s (+5%% Affinity & +5 Luck)" % p_name})
	var med_sys: MeditationCultivationSystem = hud.meditation_system
	if med_sys != null and med_sys.is_meditating:
		effects.append({"code": "MED", "sub": "[V]", "col": UITheme.COLOR_VIOLET, "tip": "Meditation Cultivation Active (%s)" % med_sys.format_timer()})

	var sig_parts := PackedStringArray()
	for ef: Dictionary in effects:
		sig_parts.append("%s:%s" % [String(ef["code"]), String(ef["sub"])])
	var sig: String = "|".join(sig_parts)
	hud.status_effects_strip.visible = not effects.is_empty()
	if sig == _cached_status_strip_key:
		return
	_cached_status_strip_key = sig
	for ch in hud.status_effects_strip.get_children():
		hud.status_effects_strip.remove_child(ch)
		ch.queue_free()
	for ef: Dictionary in effects:
		var sq := _StatusEffectSquare.new(String(ef["code"]), String(ef["sub"]), ef["col"] as Color, String(ef["tip"]))
		hud.status_effects_strip.add_child(sq)


func _sync_combat_overlay(hud: HUDController, delta: float, cutscene_active: bool) -> void:
	if _combat_overlay == null:
		return
	var show_ov: bool = hud.game_started and not cutscene_active and not hud._has_open_modal_panel()
	_combat_overlay.visible = show_ov
	if not show_ov:
		return
	var cam: Camera3D = hud.get_viewport().get_camera_3d() if hud.get_viewport() != null else null
	_combat_overlay.set_camera_and_player(cam, hud.player)
	var show_xhair: bool = hud.settings_system == null or hud.settings_system.show_crosshair
	_combat_overlay.set_crosshair_visible(show_xhair)
	var hp_ratio: float = 1.0 if hud.is_creative_hud_mode() else (clampf(hud.progression.hp / maxf(hud.progression.max_hp, 1.0), 0.0, 1.0) if hud.progression != null else 1.0)
	var sta_ratio: float = 1.0 if hud.is_creative_hud_mode() else (clampf(hud.progression.stamina / maxf(hud.progression.max_stamina, 1.0), 0.0, 1.0) if hud.progression != null else 1.0)
	_combat_overlay.set_vitals_ratios(hp_ratio, sta_ratio)
	var move_factor: float = 0.0
	if hud.player != null:
		var vel: Vector3 = hud.player.velocity
		move_factor = clampf(Vector2(vel.x, vel.z).length() / 7.0, 0.0, 1.0)
	var is_aim: bool = hud.player != null and (hud.player.is_aim_gliding or hud.player._pad_aim_latched or (hud.combat != null and hud.combat.is_aiming_ads))
	_combat_overlay.set_crosshair_state(is_aim, false, move_factor)
	_combat_overlay.step_simulation(delta)


func _sync_compass_bar_widget(hud: HUDController, cutscene_active: bool) -> void:
	if _compass_bar == null:
		return
	var show_cb: bool = hud.game_started and not cutscene_active and not hud._has_open_modal_panel()
	_compass_bar.visible = show_cb
	if not show_cb or hud.player == null:
		return
	var ppos: Vector3 = hud.player.global_position if hud.player.is_inside_tree() else hud.player.position
	_compass_bar.set_viewer_from_yaw(ppos, hud.player.rotation.y)
	_compass_bar.clear_markers()
	var od_pos: Vector3 = MinimapWidget.resolve_odyssey_ruins_pos(hud.world)
	_compass_bar.set_marker("odyssey", "odyssey", od_pos, "Sanctuary")
	if hud.world != null:
		if hud.world.has_method("get_natural_caves"):
			var caves: Array = hud.world.call("get_natural_caves")
			var best_cave_d: float = 999999.0
			var best_cave_p := Vector3.ZERO
			var found_cave: bool = false
			for cv_var in caves:
				var cv: Dictionary = cv_var as Dictionary
				var cp: Vector3 = cv.get("position", cv.get("pos", Vector3.ZERO)) as Vector3
				var d: float = ppos.distance_to(cp)
				if d < best_cave_d:
					best_cave_d = d
					best_cave_p = cp
					found_cave = true
			if found_cave:
				_compass_bar.set_marker("nearest_cave", "cave", best_cave_p, "Cave")
		if hud.world.has_method("get_boats"):
			var boats: Array = hud.world.call("get_boats")
			if not boats.is_empty() and boats[0] is Node3D and is_instance_valid(boats[0]):
				var bn := boats[0] as Node3D
				_compass_bar.set_marker("harbor_boat", "dock", bn.global_position if bn.is_inside_tree() else bn.position, "Boat")
	if not MinimapWidget.shared_last_death.is_empty():
		_compass_bar.set_marker("last_death", "death", MinimapWidget.shared_last_death.get("pos", Vector3.ZERO) as Vector3, "Death")
	if not MinimapWidget.shared_finder_beacon.is_empty():
		_compass_bar.set_marker("finder_beacon", "beacon", MinimapWidget.shared_finder_beacon.get("pos", Vector3.ZERO) as Vector3, String(MinimapWidget.shared_finder_beacon.get("label", MinimapWidget.shared_finder_beacon.get("name", "Beacon"))))
	if hud.story_system != null and hud.story_system.has_method("get_tracked_quest_summary"):
		var qs: Dictionary = hud.story_system.call("get_tracked_quest_summary") as Dictionary
		var qwp: Vector3 = qs.get("waypoint_pos", Vector3.ZERO) as Vector3
		if qwp.length_squared() > 1.0:
			_compass_bar.set_marker("tracked_quest", "quest", qwp, "Quest")
	if _active_quest_card != null and _active_quest_title != null and _active_quest_sub != null:
		var show_aq: bool = show_cb and (hud.core_loop == null or not hud.core_loop.active or hud.core_loop.completed) and hud.story_system != null
		_active_quest_card.visible = show_aq
		if show_aq and hud.story_system.has_method("get_tracked_quest_summary"):
			var qs2: Dictionary = hud.story_system.call("get_tracked_quest_summary") as Dictionary
			_active_quest_title.text = "QUEST: %s (%d/%d)" % [String(qs2.get("title", "")), int(qs2.get("progress", 0)), int(qs2.get("target", 1))]
			_active_quest_sub.text = String(qs2.get("subtitle", ""))


func _sync_dynamic_hud_opacity(hud: HUDController, delta: float, cutscene_active: bool) -> void:
	if hud.settings_system == null or cutscene_active or not hud.game_started:
		return
	var base_op: float = clampf(hud.settings_system.hud_opacity, 0.40, 1.0)
	var mode: String = hud.settings_system.hud_mode.to_lower()
	if hud.hud_style == "minimal":
		mode = "minimal"
	var active_now: bool = _combat_context_timer > 0.0
	if hud.progression != null:
		if _last_hud_hp < 0.0 or absf(hud.progression.hp - _last_hud_hp) > 0.5 or hud.progression.hp < hud.progression.max_hp * 0.99:
			active_now = true
		_last_hud_hp = hud.progression.hp
	if hud.player != null:
		var pp: Vector3 = hud.player.global_position if hud.player.is_inside_tree() else hud.player.position
		if pp.distance_squared_to(_last_hud_pos) > 0.05:
			active_now = true
		_last_hud_pos = pp
	if active_now:
		_hud_idle_timer = 0.0
	else:
		_hud_idle_timer += delta
	var target_alpha: float = base_op
	if mode == "minimal":
		target_alpha = base_op * (0.95 if active_now else 0.48)
	elif mode == "dynamic" and _hud_idle_timer > 4.0:
		target_alpha = base_op * 0.58
	_dynamic_hud_alpha = move_toward(_dynamic_hud_alpha, target_alpha, delta * 2.2)
	for ctrl: Control in [hud._tl_cluster, hud.top_panel, _compass_bar, hud.hb_panel, hud.minimap_panel, hud.status_effects_strip]:
		if ctrl != null:
			ctrl.modulate.a = _dynamic_hud_alpha


func _sync_compass(hud: HUDController, delta: float) -> void:
	_compass_accum += delta
	if _compass_accum < 0.2:
		return
	_compass_accum = 0.0
	if hud.compass_label == null:
		return
	var yaw_deg: float = fposmod(-rad_to_deg(hud.player.rotation.y), 360.0)
	var cardinal: String = COMPASS_DIRS[int(round(yaw_deg / 45.0)) % 8]
	var time_str: String = hud.world.get_time_string() if hud.world != null else "09:30 (Day)"
	var mode_tag: String = ("CREATIVE%s" % ("·FLY" if hud.player.is_flying else "")) if hud.is_creative_hud_mode() else ""
	var build_tag: String = PlayerController.BUILD_TOOLS[hud.player.build_tool_index].to_upper() if hud.player.build_mode_active else ""
	var key: String = "%s|%d|%s|%s|%s|%s" % [cardinal, int(yaw_deg) / 5, hud.player.current_region, time_str, mode_tag, build_tag]
	if key == _cached_compass_key:
		return
	_cached_compass_key = key
	var parts: PackedStringArray = PackedStringArray(["%s %03d°" % [cardinal, int(yaw_deg)], hud.player.current_region])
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
	var sr: int = hud.progression.sequence_rank
	var pw: String = hud.progression.pathway
	var job_lbl: String = hud.progression.line_of_work if not hud.progression.line_of_work.is_empty() else "Adventurer"
	if hud.rpg_portrait_badge is _RpgHeroPortraitBadge:
		(hud.rpg_portrait_badge as _RpgHeroPortraitBadge).set_badge_state(job_lbl, hud.progression.level, sr < 10)

	if hud.sequence_crest_label != null:
		var crest_key: String = "%s|%d|%s" % [job_lbl, sr, pw]
		if sr != _cached_seq_rank or crest_key != _cached_pathway:
			_cached_seq_rank = sr
			_cached_pathway = crest_key
			if sr >= 10:
				hud.sequence_crest_label.text = "%s · MORTAL" % job_lbl.to_upper()
				hud.sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
			else:
				hud.sequence_crest_label.text = "SEQ %d · %s" % [sr, pw]
				hud.sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)

	var arm_pts: int = hud.get_effective_armor_points()
	if _rpg_armor_pill != null and _rpg_armor_label != null and arm_pts != _cached_armor_pill_pts:
		_cached_armor_pill_pts = arm_pts
		_rpg_armor_pill.visible = (arm_pts > 0)
		if arm_pts > 0:
			_rpg_armor_label.text = "DEF +%d" % arm_pts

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


func _sync_vitals(hud: HUDController, delta: float, red_motion: bool, cutscene_active: bool = false) -> void:
	var hp_ratio: float = 1.0
	if hud.hp_bar != null and hud.hp_val_label != null:
		var max_hp_v: float = maxf(1.0, hud.progression.max_hp)
		var cur_hp: float = clampf(hud.progression.hp, 0.0, hud.progression.max_hp)
		hp_ratio = cur_hp / max_hp_v
		if hud._last_hp_value >= 0.0:
			if cur_hp < hud._last_hp_value - 0.5:
				_damage_flash_timer = 0.0 if red_motion else 0.22
				_hp_shake_timer = 0.0 if red_motion else 0.18
			elif cur_hp > hud._last_hp_value + 0.5:
				_hp_heal_flash_timer = 0.0 if red_motion else 0.28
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
		var cur_sta: float = clampf(hud.progression.stamina, 0.0, hud.progression.max_stamina)
		if _prev_st_val >= 0.0 and absf(cur_sta - _prev_st_val) > 2.0 and not red_motion:
			_st_pulse_timer = 0.22
		_prev_st_val = cur_sta
		hud.stamina_bar.max_value = maxf(1.0, hud.progression.max_stamina)
		hud.stamina_bar.value = cur_sta
		var sta_i: int = roundi(hud.progression.stamina)
		var msta_i: int = roundi(hud.progression.max_stamina)
		if sta_i != _cached_sta_int or msta_i != _cached_max_sta_int:
			_cached_sta_int = sta_i
			_cached_max_sta_int = msta_i
			hud.stamina_val_label.text = "%d/%d" % [sta_i, msta_i]
		if _st_pulse_timer > 0.0:
			_st_pulse_timer = maxf(0.0, _st_pulse_timer - delta)
			var st_t: float = clampf(_st_pulse_timer / 0.22, 0.0, 1.0)
			hud.stamina_bar.modulate = Color.WHITE.lerp(Color(1.30, 1.22, 0.78, 1.0), st_t)
		elif hud.stamina_bar.modulate != Color.WHITE:
			hud.stamina_bar.modulate = Color.WHITE

	if hud.spirit_bar != null and hud.spirit_val_label != null:
		var cur_spi: float = clampf(hud.progression.spirituality, 0.0, hud.progression.max_spirituality)
		if _prev_mp_val >= 0.0 and absf(cur_spi - _prev_mp_val) > 2.0 and not red_motion:
			_mp_pulse_timer = 0.22
		_prev_mp_val = cur_spi
		hud.spirit_bar.max_value = maxf(1.0, hud.progression.max_spirituality)
		hud.spirit_bar.value = cur_spi
		var spi_i: int = roundi(hud.progression.spirituality)
		var mspi_i: int = roundi(hud.progression.max_spirituality)
		if spi_i != _cached_spi_int or mspi_i != _cached_max_spi_int:
			_cached_spi_int = spi_i
			_cached_max_spi_int = mspi_i
			hud.spirit_val_label.text = "%d/%d" % [spi_i, mspi_i]
		if _mp_pulse_timer > 0.0:
			_mp_pulse_timer = maxf(0.0, _mp_pulse_timer - delta)
			var mp_t: float = clampf(_mp_pulse_timer / 0.22, 0.0, 1.0)
			hud.spirit_bar.modulate = Color.WHITE.lerp(Color(0.82, 1.18, 1.38, 1.0), mp_t)
		elif hud.spirit_bar.modulate != Color.WHITE:
			hud.spirit_bar.modulate = Color.WHITE

	var allow_vignette: bool = hud.game_started and not cutscene_active and not hud.is_creative_hud_mode() and hud.progression.hp > 0.0
	update_low_hp_vignette(hp_ratio, delta, red_motion, allow_vignette)


func update_low_hp_vignette(hp_ratio: float, delta: float, red_motion: bool = false, allow_show: bool = true) -> void:
	if _low_hp_vignette == null:
		return
	var is_low: bool = allow_show and hp_ratio < 0.30 and hp_ratio > 0.0
	var target_alpha: float = 0.0
	if is_low:
		var severity: float = clampf((0.30 - hp_ratio) / 0.30, 0.15, 1.0)
		if red_motion:
			target_alpha = 0.55 * severity
		else:
			_low_hp_vignette_pulse += delta * 4.5
			var beat: float = 0.78 + 0.22 * sin(_low_hp_vignette_pulse)
			target_alpha = clampf(0.75 * severity * beat, 0.12, 0.85)
	else:
		_low_hp_vignette_pulse = 0.0
	if red_motion or UITheme._is_headless_display():
		_low_hp_vignette_alpha = target_alpha
	else:
		_low_hp_vignette_alpha = move_toward(_low_hp_vignette_alpha, target_alpha, delta * 3.2)
	_low_hp_vignette.set_vignette_alpha(_low_hp_vignette_alpha)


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

	# Decay heal shimmer and damage micro-shake timers
	if _hp_heal_flash_timer > 0.0:
		_hp_heal_flash_timer = maxf(0.0, _hp_heal_flash_timer - delta)
	if _hp_shake_timer > 0.0:
		_hp_shake_timer = maxf(0.0, _hp_shake_timer - delta)
		if not red_motion and _hp_shake_timer > 0.0:
			var mag: float = 2.4 * (_hp_shake_timer / 0.18)
			hud.hp_bar.position.x = sin(_hp_shake_timer * 75.0) * mag
		else:
			hud.hp_bar.position.x = 0.0
	elif absf(hud.hp_bar.position.x) > 0.01:
		hud.hp_bar.position.x = 0.0

	if _damage_flash_timer > 0.0 and not red_motion:
		var df_t: float = clampf(_damage_flash_timer / 0.22, 0.0, 1.0)
		hud.hp_bar.modulate = Color.WHITE.lerp(Color(1.45, 0.72, 0.72, 1.0), df_t)
	elif _hp_heal_flash_timer > 0.0 and not red_motion:
		var hf_t: float = clampf(_hp_heal_flash_timer / 0.28, 0.0, 1.0)
		hud.hp_bar.modulate = Color.WHITE.lerp(Color(0.62, 1.38, 0.90, 1.0), hf_t)
	elif cur_hp / max_hp_v <= 0.25 and cur_hp > 0.0:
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


func _sync_level_up_banner(_hud: HUDController, delta: float, red_motion: bool, cutscene_active: bool) -> void:
	if _level_up_banner_panel == null or not _level_up_banner_panel.visible:
		return
	if cutscene_active:
		_level_up_banner_panel.visible = false
		_level_up_timer = 0.0
		return
	_level_up_timer = maxf(0.0, _level_up_timer - delta)
	if _level_up_timer <= 0.0:
		UITheme.animate_modal_close(_level_up_banner_panel, red_motion)
	elif not red_motion and _level_up_timer < 0.45:
		_level_up_banner_panel.modulate.a = clampf(_level_up_timer / 0.45, 0.0, 1.0)



func _sync_weather(hud: HUDController, delta: float, hc: bool) -> void:
	if hud.weather_pill_panel == null or hud.weather_title_label == null:
		return
	var red_motion: bool = hud.settings_system != null and hud.settings_system.reduced_motion
	_weather_accum += delta
	if _weather_accum >= 0.40:
		_weather_accum = 0.0
		_refresh_weather_text(hud, hc)
	if hud._last_weather_crisis_state:
		hud._weather_pulse_accum += delta * 3.8
		var pulse: float = 0.5 if red_motion else (0.5 + 0.5 * sin(hud._weather_pulse_accum))
		var border_col: Color = UITheme.COLOR_CRIMSON_BRIGHT.lerp(UITheme.COLOR_VIOLET, pulse)
		var bg_col: Color = Color("#241118").lerp(Color("#1F152B"), pulse)
		UITheme.style_pill(hud.weather_pill_panel, border_col, bg_col, true, true, 6)


func _refresh_weather_text(hud: HUDController, hc: bool) -> void:
	var raw_time: String = hud.world.get_time_string() if hud.world != null else "09:30 (Day)"
	var clean_time: String = raw_time.replace("(", "").replace(")", "")
	var night_now: bool = raw_time.to_lower().contains("night") or raw_time.to_lower().contains("dusk")
	if _clock_phase_icon != null:
		_clock_phase_icon.set_night(night_now)
	var biome_str: String = hud.player.current_region.replace(" Plaza", "") if hud.player != null else "Dawnlight Hub"

	if hud.weather_system == null:
		var def_key: String = "%s|%s" % [clean_time, biome_str]
		if _cached_weather_key != def_key:
			_cached_weather_key = def_key
			hud.weather_title_label.text = "%s · %s" % [clean_time, biome_str]
			hud.weather_title_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
			if hud.weather_detail_label != null:
				hud.weather_detail_label.visible = false
		sync_temperature_pill(hud)
		return

	var summary: Dictionary = hud.weather_system.get_status_summary()
	var w_label: String = String(summary.get("label", "Clear Skies"))
	var is_crisis: bool = bool(summary.get("is_crisis", false))
	var wkey: String = "%s|%s|%s|%s" % [clean_time, biome_str, w_label, str(is_crisis)]
	if wkey != _cached_weather_key:
		_cached_weather_key = wkey
		var badge_col: Color = summary.get("badge_color", UITheme.COLOR_PARCHMENT) as Color
		var w_short: String = (" · " + w_label) if is_crisis else ""
		hud.weather_title_label.text = "%s · %s%s" % [clean_time, biome_str, w_short]
		hud.weather_title_label.add_theme_color_override("font_color", badge_col if is_crisis else UITheme.COLOR_PARCHMENT)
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
	sync_temperature_pill(hud)


func sync_temperature_pill(hud: HUDController) -> void:
	if hud.temperature_pill_label == null:
		return
	if hud.thermo_system == null:
		hud.temperature_pill_label.text = "21°C"
		hud.temperature_pill_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		return
	var pos: Vector3 = hud.player.global_position if hud.player != null else Vector3.ZERO
	var biome: String = hud.thermo_system.current_biome_id
	if hud.player != null and not hud.player.current_region.is_empty():
		biome = hud.thermo_system.normalize_biome_id(hud.player.current_region)
	var tod: float = hud.thermo_system.current_time_of_day_01
	var status: Dictionary = hud.thermo_system.get_player_thermal_status(pos, biome, tod)
	var felt_c: float = float(status.get("felt_temp_c", 21.0))
	var state: String = String(status.get("state", "comfortable"))
	hud.temperature_pill_label.text = "%d°C" % int(round(felt_c))
	hud.temperature_pill_label.tooltip_text = "Felt Temp: %.1f°C (%s)" % [felt_c, state.capitalize()]
	var col: Color = UITheme.COLOR_PARCHMENT
	if state == "freezing" or state == "cold":
		col = UITheme.COLOR_CYAN
	elif state == "hot" or state == "overheating":
		col = Color("#FF6B4A")
	hud.temperature_pill_label.add_theme_color_override("font_color", col)


func _sync_bottom_left_status(hud: HUDController) -> void:
	var pts: int = hud.progression.unspent_stat_points
	var in_tut: bool = hud.tutorial_system != null and hud.tutorial_system.is_active
	if hud.stat_points_badge != null and hud.stat_points_badge_lbl != null:
		var show_pts: bool = (pts > 0) and not in_tut
		if pts != _cached_stat_pts or hud.stat_points_badge.visible != show_pts:
			_cached_stat_pts = pts
			hud.stat_points_badge.visible = show_pts
		if pts > 0:
			hud.stat_points_badge_lbl.text = "★ %d Stat Pts [C]" % pts

	if hud.status_label == null:
		return
	var low_hunger: bool = hud.combat.hunger < 35.0
	var low_hydr: bool = hud.combat.hydration < 35.0
	var warn_tag: String = ""
	if low_hunger or low_hydr:
		warn_tag = " · Low Ration"
	var skey: String = "%d|%d|%d|%s" % [hud.progression.level, hud.progression.gold_pounds, hud.progression.race_gems, warn_tag]
	if skey != _cached_status_key:
		_cached_status_key = skey
		hud.status_label.text = "Lvl %d · %dg · %d Gems%s" % [hud.progression.level, hud.progression.gold_pounds, hud.progression.race_gems, warn_tag]


func _resolve_nine_slot_info(hud: HUDController, slot_num: int) -> Dictionary:
	if slot_num <= 4:
		var raw_name: String = hud.combat.get_slot_display_name(slot_num, hud.progression)
		var unlocked: bool = hud.combat.is_slot_unlocked(slot_num, hud.progression)
		var short_name: String = ""
		match slot_num:
			1:
				short_name = "Fist"
			2:
				if not unlocked or raw_name.to_lower().begins_with("weapon") or raw_name.to_lower().begins_with("melee"):
					short_name = "Blade"
				else:
					var first_word: String = raw_name.replace(" (Locked)", "").strip_edges().split(" ")[0]
					short_name = first_word.substr(0, 5) if first_word.length() > 5 else first_word
			3:
				short_name = "Hook"
			4:
				short_name = "Path"
		var kinds: Array[String] = ["fist", "blade", "hook", "path"]
		return {"short": short_name, "full": raw_name, "unlocked": unlocked, "kind": kinds[slot_num - 1]}
	elif slot_num <= 8:
		var f_idx: int = slot_num - 5
		var skills_arr: Array = _fruit_hud_summary_cache.get("skills", []) as Array
		if _fruit_is_active and f_idx < skills_arr.size():
			var sd: Dictionary = skills_arr[f_idx] as Dictionary
			var unl: bool = bool(sd.get("unlocked", false))
			var sname: String = String(sd.get("name", "Fruit %d" % (f_idx + 1)))
			return {"short": sname.substr(0, 5), "full": sname, "unlocked": unl, "kind": "potion"}
		return {"short": "", "full": "Mystic Slot %d" % slot_num, "unlocked": false, "kind": "potion"}
	else:
		return {"short": "Spy", "full": "Arcane Spyglass [G / F4]", "unlocked": true, "kind": "spy"}


func trigger_hotbar_slot_bounce(slot_pan: Control, red_motion: bool = false) -> void:
	if slot_pan == null:
		return
	if slot_pan.has_meta("_hotbar_bounce_tween"):
		var old_tw: Variant = slot_pan.get_meta("_hotbar_bounce_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	if red_motion or UITheme._is_headless_display() or not slot_pan.is_inside_tree():
		slot_pan.scale = Vector2.ONE
		return
	slot_pan.pivot_offset = slot_pan.size * 0.5
	slot_pan.scale = Vector2(1.12, 1.12)
	var tw: Tween = slot_pan.create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(slot_pan, "scale", Vector2.ONE, 0.14)
	slot_pan.set_meta("_hotbar_bounce_tween", tw)


func _sync_hotbar(hud: HUDController, delta: float, hc: bool, red_motion: bool) -> void:
	# Sync Off-Hand / Grapple Slot (10px left of Slot 1)
	if hud.java_offhand_slot != null:
		var has_hook: bool = hud.combat.has_any_hook()
		var grappling_now: bool = hud.player != null and hud.player.is_grappling
		if _offhand_glyph != null:
			_offhand_glyph.set_icon("hook", has_hook or true, grappling_now)
		if hud.java_offhand_label != null:
			hud.java_offhand_label.text = "[G]" if has_hook else "[Q]"
		if _offhand_cd_bar != null:
			var dash_cd: float = hud.player.dash_cooldown if hud.player != null else 0.0
			_offhand_cd_bar.value = clampf(1.0 - dash_cd / 1.2, 0.0, 1.0) if dash_cd > 0.01 else 1.0

	var active_s: int = clampi(hud.combat.active_slot, 1, HOTBAR_SLOT_COUNT)
	var slot_changed: bool = (active_s != hud._last_active_hotbar_slot)
	for s: int in range(1, HOTBAR_SLOT_COUNT + 1):
		var idx: int = s - 1
		var info: Dictionary = _resolve_nine_slot_info(hud, s)
		var short_txt: String = String(info["short"])
		var full_txt: String = String(info["full"])
		var unlocked: bool = bool(info["unlocked"])
		var is_active: bool = (s == active_s)

		if idx < _hotbar_glyphs.size():
			_hotbar_glyphs[idx].set_icon(String(info["kind"]), unlocked, is_active)

		if idx < hud._hotbar_slot_labels.size():
			if _cached_hotbar_names[idx] != short_txt or slot_changed:
				_cached_hotbar_names[idx] = short_txt
				hud._hotbar_slot_labels[idx].text = short_txt
				hud._hotbar_slot_labels[idx].add_theme_color_override(
					"font_color",
					UITheme.COLOR_JAVA_FOCUS_BORDER if is_active else (UITheme.COLOR_PARCHMENT if unlocked else UITheme.COLOR_TEXT_DISABLED)
				)
		if idx < hud._hotbar_slot_panels.size() and slot_changed:
			UITheme.style_java_hotbar_slot(hud._hotbar_slot_panels[idx], is_active, hc, false)
			if is_active and hud._last_active_hotbar_slot != -1:
				trigger_hotbar_slot_bounce(hud._hotbar_slot_panels[idx], red_motion)
		if idx < _hotbar_mini_bars.size():
			_hotbar_mini_bars[idx].visible = unlocked and s <= 4
		if is_active and slot_changed and hud._last_active_hotbar_slot != -1:
			trigger_hotbar_item_tooltip(hud, full_txt)

	hud._last_active_hotbar_slot = active_s

	# Tick 2.2s Fading Selected Item Tooltip above XP bar
	if hud.hotbar_item_tooltip_label != null and hud.hotbar_item_tooltip_label.visible:
		_item_tooltip_timer = maxf(0.0, _item_tooltip_timer - delta)
		if _item_tooltip_timer <= 0.0:
			hud.hotbar_item_tooltip_label.visible = false
			hud.hotbar_item_tooltip_label.modulate.a = 1.0
		elif not red_motion and _item_tooltip_timer < ITEM_TOOLTIP_FADE_SEC:
			hud.hotbar_item_tooltip_label.modulate.a = clampf(_item_tooltip_timer / ITEM_TOOLTIP_FADE_SEC, 0.0, 1.0)
		else:
			hud.hotbar_item_tooltip_label.modulate.a = 1.0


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
			hud.hb_panel.offset_top = -110.0 if show_skills else -84.0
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
		UITheme.style_pill(p_pan, accent_col if is_ready else UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_SLATE if is_ready else UITheme.COLOR_OBSIDIAN, hc, is_ready, 4)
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
	if hud.target_posture_bar != null:
		var post_val: float = float(torp_pct) if target.torpor > 0.0 else (clampf(target.shield_hp / maxf(1.0, target.max_hp * 0.4) * 100.0, 0.0, 100.0) if sh_i > 0 else 0.0)
		hud.target_posture_bar.value = post_val
		hud.target_posture_bar.visible = (post_val > 0.5)

	var is_shiny: bool = ("is_shiny" in target and bool(target.get("is_shiny")))
	var tkey: String = "%d|%d|%d|%d|%s" % [tid, sh_i, torp_pct, target.boss_phase, str(is_shiny)]
	if tkey != _cached_target_key:
		_cached_target_key = tkey
		var target_title: String = "%s · Lvl %d" % [target.species_name.replace("_", " "), target.wild_level]
		if is_shiny:
			target_title = "✦ SHINY · " + target_title
		if target.tier == "Boss" or target.temperament == "Alpha":
			target_title = "[BOSS] " + target_title
		hud.target_name_label.text = target_title
		hud.target_name_label.add_theme_color_override("font_color", UITheme.COLOR_JAVA_SPLASH if is_shiny else Color("#FFF3D6"))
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
	var target_up: bool = hud.target_panel != null and hud.target_panel.visible
	var want_top: float = 122.0 if target_up else 54.0
	if absf(hud.banner_toast_panel.offset_top - want_top) > 0.5:
		hud.banner_toast_panel.offset_top = want_top
		hud.banner_toast_panel.offset_bottom = want_top + 68.0
	if not hud._banner_active and not hud._banner_queue.is_empty():
		if hud._banner_queue.size() > 4:
			var extra_n: int = hud._banner_queue.size() - 1
			var first_b: Dictionary = hud._banner_queue[0]
			hud._banner_queue.clear()
			hud._banner_queue.append({"title": String(first_b.get("title", "Achievements")), "subtitle": "+ %d more unlocked! Check [J] -> Achievements" % extra_n, "accent": first_b.get("accent", UITheme.COLOR_BRASS_BRIGHT)})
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
	var skills_up: bool = hud._skill_row_box != null and hud._skill_row_box.visible
	var want_bottom: float = -134.0 if skills_up else -108.0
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
	var chat_open: bool = hud.is_chat_input_open()
	var legend_allowed: bool = hud.settings_system == null or hud.settings_system.show_controls_legend
	var show_tip: bool = _controls_manual_toggle or (legend_allowed and _controls_tip_remaining > 0.0)
	if hud.controls_legend_label != null:
		hud.controls_legend_label.visible = show_tip
	var has_toasts: bool = not _toast_entries.is_empty()
	var should_show: bool = chat_open or has_toasts or show_tip
	hud.br_panel.visible = should_show
	if not should_show:
		hud.br_panel.modulate.a = 1.0
		return
	if chat_open or red_motion:
		hud.br_panel.modulate.a = 1.0
		return
	var max_alpha: float = 0.0
	if _controls_manual_toggle:
		max_alpha = 1.0
	elif show_tip:
		max_alpha = clampf(_controls_tip_remaining / 1.5, 0.0, 1.0)
	for e: Dictionary in _toast_entries:
		var rem: float = float(e.get("remaining", 0.0))
		max_alpha = maxf(max_alpha, clampf(rem / TOAST_FADE_SEC, 0.0, 1.0))
	hud.br_panel.modulate.a = clampf(max_alpha, 0.0, 1.0)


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
			var ppos_dbg: Vector3 = hud.player.global_position if (hud.player != null and hud.player.is_inside_tree()) else Vector3.ZERO
			var b_dbg: String = hud.world.get_biome_at(ppos_dbg.x, ppos_dbg.z) if hud.world != null else "--"
			var ch_dbg: Vector2i = hud.world.world_to_chunk(ppos_dbg) if hud.world != null else Vector2i.ZERO
			var spd_dbg: float = hud.player.velocity.length() if hud.player != null else 0.0
			hud.perf_stats_label.text = "%d FPS (%.1fms) · XYZ %.1f / %.1f / %.1f · Chunk %d,%d · %s · %.1fm/s · %.0f MB · %d/%d (%d) · %s" % [int(fps), ms, ppos_dbg.x, ppos_dbg.y, ppos_dbg.z, ch_dbg.x, ch_dbg.y, b_dbg, spd_dbg, ram_mb, act_c, cap_c, warm_c, net_str]


func _sync_nameplate_exclusions(hud: HUDController, delta: float) -> void:
	_exclusion_accum += delta
	if _exclusion_accum < 0.25:
		return
	_exclusion_accum = 0.0
	BillboardHelper.set_targeted_enemy(hud.player.locked_target if hud.player != null else null)
	var rects: Array[Rect2] = []
	var candidates: Array[Control] = [
		hud._tl_cluster, hud.loop_hud, hud.top_panel, _compass_bar, hud.target_panel,
		hud.banner_toast_panel, hud.interact_prompt_panel,
		hud.minimap_panel, hud.status_effects_strip, hud.esc_menu_btn, hud.hb_panel, hud.bl_panel,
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
	_fruit_header_label.add_theme_font_size_override("font_size", 9)
	_fruit_header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_fruit_header_label.clip_text = true
	_fruit_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fruit_row_box.add_child(_fruit_header_label)

	_fruit_xp_bar = ProgressBar.new()
	_fruit_xp_bar.min_value = 0.0
	_fruit_xp_bar.max_value = 100.0
	_fruit_xp_bar.value = 0.0
	_fruit_xp_bar.show_percentage = false
	_fruit_xp_bar.custom_minimum_size = Vector2(0.0, 3.0)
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
	_fruit_sea_warn_label.add_theme_font_size_override("font_size", 9)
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
		_fruit_is_active = false
		_fruit_sea_weakness = false
		if _fruit_row_box.visible:
			_fruit_row_box.visible = false
		return

	var summary: Dictionary = fruit_node.call("get_hud_summary") as Dictionary
	_fruit_hud_summary_cache = summary
	var active: bool = bool(summary.get("active", false))
	var sea_weak: bool = bool(summary.get("sea_weakness", false))
	_fruit_is_active = active
	_fruit_sea_weakness = sea_weak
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
	_insomnia_warn_label.add_theme_font_size_override("font_size", 9)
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
		_insomnia_days_cached = 0
		_has_bed_cached = false
		if _insomnia_warn_label.visible:
			_insomnia_warn_label.visible = false
		return
	if sleep_node.has_method("get_hud_summary"):
		var ssum: Dictionary = sleep_node.call("get_hud_summary") as Dictionary
		_insomnia_days_cached = int(ssum.get("days_without_sleep", 0))
		_has_bed_cached = bool(ssum.get("has_respawn_bed", false))
	var warn_txt: String = String(sleep_node.call("get_insomnia_hud_text"))
	if warn_txt == _cached_insomnia_key:
		return
	_cached_insomnia_key = warn_txt
	_insomnia_warn_label.text = warn_txt
	_insomnia_warn_label.visible = not warn_txt.is_empty()
