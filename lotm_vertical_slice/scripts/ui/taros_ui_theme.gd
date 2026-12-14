class_name TarosUITheme
extends RefCounted

## Victorian-Occult UI Theme & Design Token System for Legends of the Taros.
## Grounded in docs/DESIGN-PILLARS-TOP50.md and the 21 Laws of UX:
## - Verified WCAG 2.1 AA/AAA text contrast (>= 4.5:1 even on disabled labels #9B9280)
## - Minimum 44x44 px interactive touch/click targets (Fitts's Law)
## - Crisp 2px #EAE0CC keyboard/gamepad focus rings on every interactive control

const COLOR_OBSIDIAN := Color("#12141A")
const COLOR_SLATE := Color("#1B1F2A")
const COLOR_ELEVATED := Color("#252B3B")
const COLOR_BRASS := Color("#C89B3C")
const COLOR_BRASS_BRIGHT := Color("#E6BC63")
const COLOR_PARCHMENT := Color("#EAE0CC")
const COLOR_TEXT_SECONDARY := Color("#B8AE99")
const COLOR_TEXT_DISABLED := Color("#9B9280")
const COLOR_BLOOD_IRON := Color("#8B2635")
const COLOR_CRIMSON_BRIGHT := Color("#C43A4E")
const COLOR_VIOLET := Color("#9E66FA")
const COLOR_EMERALD := Color("#3A9D7A")
const COLOR_CYAN := Color("#56C8E8")

const MIN_TARGET_PX: int = 44
const FOCUS_RING_WIDTH: int = 2

const SPACE_XS: int = 4
const SPACE_SM: int = 8
const SPACE_MD: int = 12
const SPACE_LG: int = 16
const SPACE_XL: int = 24

const RADIUS_SM: int = 4
const RADIUS_MD: int = 6
const RADIUS_LG: int = 8
const RADIUS_PILL: int = 18

static func _linearize_channel(c: float) -> float:
	if c <= 0.03928:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)

static func relative_luminance(col: Color) -> float:
	var r: float = _linearize_channel(clampf(col.r, 0.0, 1.0))
	var g: float = _linearize_channel(clampf(col.g, 0.0, 1.0))
	var b: float = _linearize_channel(clampf(col.b, 0.0, 1.0))
	return 0.2126 * r + 0.7152 * g + 0.0722 * b

static func compute_contrast_ratio(fg: Color, bg: Color) -> float:
	var la: float = relative_luminance(fg)
	var lb: float = relative_luminance(bg)
	var hi: float = maxf(la, lb)
	var lo: float = minf(la, lb)
	return (hi + 0.05) / (lo + 0.05)

static func _alpha_color(base: Color, alpha: float) -> Color:
	return Color(base.r, base.g, base.b, clampf(alpha, 0.0, 1.0))

static func make_panel_style(
	bg: Color = COLOR_OBSIDIAN,
	border: Color = COLOR_BRASS,
	border_width: int = 1,
	radius: int = RADIUS_MD,
	pad_h: int = SPACE_MD,
	pad_v: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(0, border_width))
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func make_button_style(
	bg: Color,
	border: Color,
	border_width: int = 1,
	radius: int = RADIUS_SM,
	pad_h: int = SPACE_MD,
	pad_v: int = SPACE_SM
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(0, border_width))
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func make_focus_ring_style(
	bg: Color = COLOR_ELEVATED,
	ring_color: Color = COLOR_PARCHMENT,
	radius: int = RADIUS_SM,
	pad_h: int = SPACE_MD,
	pad_v: int = SPACE_SM
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ring_color
	sb.set_border_width_all(FOCUS_RING_WIDTH)
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

static func build_theme(ui_scale: float = 1.0, high_contrast: bool = false) -> Theme:
	var theme := Theme.new()
	var base_font_px: int = clampi(int(roundf(14.0 * clampf(ui_scale, 0.85, 1.35))), 12, 22)
	theme.default_font_size = base_font_px

	var bg_alpha: float = 0.98 if high_contrast else 0.93
	var panel_border_w: int = 2 if high_contrast else 1
	var panel_border_col: Color = COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.72)
	var text_primary: Color = Color("#F5EFE2") if high_contrast else COLOR_PARCHMENT
	var text_disabled: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED

	# PanelContainer
	var panel_sb: StyleBoxFlat = make_panel_style(
		_alpha_color(COLOR_OBSIDIAN, bg_alpha),
		panel_border_col,
		panel_border_w,
		RADIUS_MD,
		SPACE_MD,
		10
	)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button defaults (Secondary Slate/Brass aesthetic with 2px #EAE0CC focus ring)
	var btn_norm: StyleBoxFlat = make_button_style(
		_alpha_color(COLOR_SLATE, 0.96),
		COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.72),
		panel_border_w,
		RADIUS_SM
	)
	var btn_hover: StyleBoxFlat = make_button_style(
		COLOR_ELEVATED,
		COLOR_BRASS_BRIGHT,
		maxi(1, panel_border_w),
		RADIUS_SM
	)
	var btn_pressed: StyleBoxFlat = make_button_style(
		Color("#2D2518"),
		COLOR_BRASS_BRIGHT,
		2,
		RADIUS_SM
	)
	var btn_dis: StyleBoxFlat = make_button_style(
		_alpha_color(COLOR_OBSIDIAN, 0.88),
		_alpha_color(COLOR_TEXT_DISABLED, 0.55),
		1,
		RADIUS_SM
	)
	var btn_focus: StyleBoxFlat = make_focus_ring_style(COLOR_ELEVATED, COLOR_PARCHMENT, RADIUS_SM)

	for type_name: String in ["Button", "OptionButton", "MenuButton"]:
		theme.set_stylebox("normal", type_name, btn_norm)
		theme.set_stylebox("hover", type_name, btn_hover)
		theme.set_stylebox("pressed", type_name, btn_pressed)
		theme.set_stylebox("disabled", type_name, btn_dis)
		theme.set_stylebox("focus", type_name, btn_focus)
		theme.set_color("font_color", type_name, text_primary)
		theme.set_color("font_hover_color", type_name, COLOR_PARCHMENT)
		theme.set_color("font_pressed_color", type_name, COLOR_BRASS_BRIGHT)
		theme.set_color("font_focus_color", type_name, COLOR_PARCHMENT)
		theme.set_color("font_disabled_color", type_name, text_disabled)

	# PopupMenu (used by OptionButton dropdowns)
	var popup_sb: StyleBoxFlat = make_panel_style(COLOR_SLATE, COLOR_BRASS, panel_border_w, RADIUS_SM, SPACE_SM, SPACE_SM)
	var popup_hover: StyleBoxFlat = make_button_style(COLOR_ELEVATED, COLOR_BRASS_BRIGHT, 1, RADIUS_SM, SPACE_SM, 6)
	theme.set_stylebox("panel", "PopupMenu", popup_sb)
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_color("font_color", "PopupMenu", text_primary)
	theme.set_color("font_hover_color", "PopupMenu", COLOR_BRASS_BRIGHT)
	theme.set_color("font_disabled_color", "PopupMenu", text_disabled)

	# LineEdit & TextEdit
	var edit_norm: StyleBoxFlat = make_button_style(COLOR_OBSIDIAN, _alpha_color(COLOR_BRASS, 0.65), 1, RADIUS_SM, 10, 8)
	var edit_focus: StyleBoxFlat = make_focus_ring_style(COLOR_SLATE, COLOR_PARCHMENT, RADIUS_SM, 10, 8)
	var edit_ro: StyleBoxFlat = make_button_style(COLOR_SLATE, _alpha_color(COLOR_TEXT_DISABLED, 0.45), 1, RADIUS_SM, 10, 8)
	theme.set_stylebox("normal", "LineEdit", edit_norm)
	theme.set_stylebox("focus", "LineEdit", edit_focus)
	theme.set_stylebox("read_only", "LineEdit", edit_ro)
	theme.set_color("font_color", "LineEdit", text_primary)
	theme.set_color("font_placeholder_color", "LineEdit", text_disabled)
	theme.set_color("caret_color", "LineEdit", COLOR_BRASS_BRIGHT)
	theme.set_color("selection_color", "LineEdit", _alpha_color(COLOR_VIOLET, 0.45))

	# CheckBox
	theme.set_stylebox("focus", "CheckBox", make_focus_ring_style(_alpha_color(COLOR_ELEVATED, 0.65), COLOR_PARCHMENT, RADIUS_SM, 6, 4))
	theme.set_color("font_color", "CheckBox", text_primary)
	theme.set_color("font_hover_color", "CheckBox", COLOR_BRASS_BRIGHT)
	theme.set_color("font_pressed_color", "CheckBox", COLOR_PARCHMENT)
	theme.set_color("font_focus_color", "CheckBox", COLOR_PARCHMENT)
	theme.set_color("font_disabled_color", "CheckBox", text_disabled)

	# ProgressBar
	var pb_bg: StyleBoxFlat = make_panel_style(COLOR_OBSIDIAN, COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.65), 1, RADIUS_SM, 2, 2)
	var pb_fill: StyleBoxFlat = make_panel_style(COLOR_VIOLET, COLOR_BRASS_BRIGHT if high_contrast else COLOR_PARCHMENT, 0, RADIUS_SM, 0, 0)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)
	theme.set_color("font_color", "ProgressBar", text_primary)

	# Separators
	var hsep := StyleBoxLine.new()
	hsep.color = _alpha_color(COLOR_BRASS, 0.55 if high_contrast else 0.35)
	hsep.thickness = 1
	theme.set_stylebox("separator", "HSeparator", hsep)
	var vsep := StyleBoxLine.new()
	vsep.vertical = true
	vsep.color = _alpha_color(COLOR_BRASS, 0.55 if high_contrast else 0.35)
	vsep.thickness = 1
	theme.set_stylebox("separator", "VSeparator", vsep)

	# Sliders
	var sl_bg: StyleBoxFlat = make_panel_style(COLOR_ELEVATED, _alpha_color(COLOR_BRASS, 0.50), 1, RADIUS_SM, 2, 4)
	var sl_area: StyleBoxFlat = make_panel_style(COLOR_BRASS, COLOR_BRASS_BRIGHT, 0, RADIUS_SM, 2, 4)
	theme.set_stylebox("slider", "HSlider", sl_bg)
	theme.set_stylebox("grabber_area", "HSlider", sl_area)
	theme.set_stylebox("grabber_area_highlight", "HSlider", make_panel_style(COLOR_BRASS_BRIGHT, COLOR_PARCHMENT, 0, RADIUS_SM, 2, 4))

	# Labels & RichTextLabel
	theme.set_color("font_color", "Label", text_primary)
	theme.set_color("default_color", "RichTextLabel", text_primary)

	return theme

static func style_panel(
	panel: PanelContainer,
	elevated: bool = false,
	border_color: Color = COLOR_BRASS,
	high_contrast: bool = false,
	pad_h: int = SPACE_MD,
	pad_v: int = 10
) -> void:
	if panel == null:
		return
	var bg: Color = COLOR_ELEVATED if elevated else COLOR_SLATE
	var alpha: float = 0.98 if high_contrast else 0.94
	var bw: int = 2 if high_contrast else 1
	var bc: Color = border_color if high_contrast else _alpha_color(border_color, 0.80)
	panel.add_theme_stylebox_override("panel", make_panel_style(_alpha_color(bg, alpha), bc, bw, RADIUS_MD, pad_h, pad_v))

static func style_button(
	btn: Button,
	variant: String = "secondary",
	high_contrast: bool = false,
	min_width: float = 0.0
) -> void:
	if btn == null:
		return
	btn.custom_minimum_size = Vector2(
		maxf(btn.custom_minimum_size.x, min_width),
		maxf(btn.custom_minimum_size.y, float(MIN_TARGET_PX))
	)
	var border_w: int = 2 if high_contrast else 1
	var radius: int = RADIUS_SM

	var bg_norm: Color = COLOR_SLATE
	var bd_norm: Color = COLOR_BRASS
	var bg_hov: Color = COLOR_ELEVATED
	var bd_hov: Color = COLOR_BRASS_BRIGHT
	var bg_prs: Color = Color("#2C2418")
	var txt_norm: Color = COLOR_PARCHMENT
	var txt_hov: Color = COLOR_PARCHMENT
	var txt_prs: Color = COLOR_BRASS_BRIGHT
	var txt_focus: Color = COLOR_PARCHMENT
	var focus_bg: Color = COLOR_ELEVATED

	match variant:
		"primary":
			# Victorian Brass CTA with Obsidian text (7.20:1 normal, 10.29:1 hover)
			bg_norm = COLOR_BRASS_BRIGHT if high_contrast else COLOR_BRASS
			bd_norm = COLOR_PARCHMENT if high_contrast else COLOR_BRASS_BRIGHT
			bg_hov = COLOR_BRASS_BRIGHT
			bd_hov = COLOR_PARCHMENT
			bg_prs = COLOR_PARCHMENT
			txt_norm = COLOR_OBSIDIAN
			txt_hov = COLOR_OBSIDIAN
			txt_prs = COLOR_OBSIDIAN
			txt_focus = COLOR_OBSIDIAN
			focus_bg = COLOR_BRASS_BRIGHT
		"arcane":
			bg_norm = Color("#1F1B2E")
			bd_norm = COLOR_VIOLET
			bg_hov = Color("#2C2442")
			bd_hov = Color("#B78CFF")
			bg_prs = Color("#392C58")
		"danger":
			bg_norm = COLOR_BLOOD_IRON
			bd_norm = COLOR_BRASS_BRIGHT if high_contrast else COLOR_CRIMSON_BRIGHT
			bg_hov = COLOR_CRIMSON_BRIGHT
			bd_hov = COLOR_PARCHMENT
			bg_prs = Color("#6E1B27")
			focus_bg = COLOR_BLOOD_IRON
		"emerald":
			bg_norm = Color("#1A3A31")
			bd_norm = COLOR_EMERALD
			bg_hov = Color("#235043")
			bd_hov = COLOR_PARCHMENT
			bg_prs = Color("#2C6353")
		"ghost":
			bg_norm = _alpha_color(COLOR_OBSIDIAN, 0.78)
			bd_norm = _alpha_color(COLOR_TEXT_DISABLED, 0.65)
			bg_hov = COLOR_SLATE
			bd_hov = COLOR_BRASS
			bg_prs = COLOR_ELEVATED
			txt_norm = COLOR_TEXT_SECONDARY
		_:
			bg_norm = COLOR_SLATE
			bd_norm = COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.78)
			bg_hov = COLOR_ELEVATED
			bd_hov = COLOR_BRASS_BRIGHT

	var sb_norm: StyleBoxFlat = make_button_style(bg_norm, bd_norm, border_w, radius)
	var sb_hov: StyleBoxFlat = make_button_style(bg_hov, bd_hov, maxi(1, border_w), radius)
	var sb_prs: StyleBoxFlat = make_button_style(bg_prs, bd_hov, 2, radius)
	var sb_dis: StyleBoxFlat = make_button_style(_alpha_color(COLOR_OBSIDIAN, 0.85), _alpha_color(COLOR_TEXT_DISABLED, 0.50), 1, radius)
	var sb_focus: StyleBoxFlat = make_focus_ring_style(focus_bg, COLOR_PARCHMENT, radius)

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_prs)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_stylebox_override("focus", sb_focus)

	var dis_col: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED
	btn.add_theme_color_override("font_color", txt_norm)
	btn.add_theme_color_override("font_hover_color", txt_hov)
	btn.add_theme_color_override("font_pressed_color", txt_prs)
	btn.add_theme_color_override("font_focus_color", txt_focus)
	btn.add_theme_color_override("font_disabled_color", dis_col)

static func style_pill(
	ctrl: Control,
	accent: Color = COLOR_BRASS,
	bg: Color = COLOR_SLATE,
	high_contrast: bool = false,
	active: bool = false,
	radius: int = RADIUS_PILL
) -> void:
	if ctrl == null:
		return
	var bw: int = (3 if active else 2) if high_contrast else (2 if active else 1)
	var eff_border: Color = accent
	if high_contrast:
		eff_border = COLOR_BRASS_BRIGHT if accent == COLOR_BRASS else accent.lerp(COLOR_PARCHMENT, 0.35)
	elif not active:
		eff_border = _alpha_color(accent, 0.78)
	if ctrl is Button:
		var btn: Button = ctrl as Button
		btn.custom_minimum_size = Vector2(
			maxf(btn.custom_minimum_size.x, float(MIN_TARGET_PX)),
			maxf(btn.custom_minimum_size.y, float(MIN_TARGET_PX))
		)
		var norm_bg: Color = COLOR_ELEVATED if active else bg
		var norm_bd: Color = COLOR_BRASS_BRIGHT if (active and high_contrast and accent == COLOR_BRASS) else eff_border
		var sb_n: StyleBoxFlat = make_button_style(norm_bg, norm_bd, bw, radius, 12, 6)
		var sb_h: StyleBoxFlat = make_button_style(COLOR_ELEVATED, COLOR_BRASS_BRIGHT, maxi(2 if high_contrast else 1, bw), radius, 12, 6)
		var sb_p: StyleBoxFlat = make_button_style(Color("#2D2518"), COLOR_PARCHMENT, maxi(2, bw), radius, 12, 6)
		var sb_d: StyleBoxFlat = make_button_style(_alpha_color(COLOR_OBSIDIAN, 0.88 if high_contrast else 0.85), _alpha_color(COLOR_TEXT_DISABLED, 0.70 if high_contrast else 0.50), 1, radius, 12, 6)
		var sb_f: StyleBoxFlat = make_focus_ring_style(COLOR_ELEVATED, COLOR_PARCHMENT, radius, 12, 6)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("disabled", sb_d)
		btn.add_theme_stylebox_override("focus", sb_f)
		var inactive_txt: Color = Color("#F5EFE2") if high_contrast else COLOR_PARCHMENT
		var dis_txt: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED
		btn.add_theme_color_override("font_color", COLOR_BRASS_BRIGHT if active else inactive_txt)
		btn.add_theme_color_override("font_hover_color", COLOR_PARCHMENT)
		btn.add_theme_color_override("font_pressed_color", COLOR_BRASS_BRIGHT)
		btn.add_theme_color_override("font_focus_color", COLOR_PARCHMENT)
		btn.add_theme_color_override("font_disabled_color", dis_txt)
	elif ctrl is PanelContainer:
		var p: PanelContainer = ctrl as PanelContainer
		var panel_bg: Color = _alpha_color(bg, 0.98 if high_contrast else 0.94)
		p.add_theme_stylebox_override("panel", make_panel_style(panel_bg, eff_border, bw, radius, 12, 6))

static func style_progress_bar(
	bar: ProgressBar,
	fill_color: Color = COLOR_VIOLET,
	bg_color: Color = COLOR_OBSIDIAN,
	border_color: Color = COLOR_BRASS,
	high_contrast: bool = false
) -> void:
	if bar == null:
		return
	var bw: int = 2 if high_contrast else 1
	var bg_sb: StyleBoxFlat = make_panel_style(bg_color, border_color if high_contrast else _alpha_color(border_color, 0.72), bw, RADIUS_SM, 2, 2)
	var fill_sb: StyleBoxFlat = make_panel_style(fill_color, COLOR_PARCHMENT if high_contrast else COLOR_BRASS_BRIGHT, 0, RADIUS_SM, 0, 0)
	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fill_sb)
	bar.add_theme_color_override("font_color", COLOR_PARCHMENT)
