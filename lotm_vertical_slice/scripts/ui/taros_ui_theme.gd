class_name TarosUITheme
extends RefCounted

## Victorian-Occult UI Theme & Design Token System for Legends of the Taros.
## Grounded in WCAG 2.1 AA/AAA text contrast, >=44px touch targets, and crisp focus rings.
## Integrates Cinzel (display) & Lato (body/bold) OFL-1.1 fonts and Kenney CC0 Game Icons.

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
const COLOR_SHADOW := Color(0.04, 0.05, 0.07, 0.88)

const COLOR_JAVA_SPLASH := Color("#FFE852")
const COLOR_JAVA_XP := Color("#7CFF5B")
const COLOR_JAVA_XP_DARK := Color("#132310")
const COLOR_JAVA_HARDCORE := Color("#FF5555")
const COLOR_JAVA_SPECIAL := Color("#FFE066")
const COLOR_JAVA_FOCUS_BORDER := Color("#FFF6D6")
const COLOR_RPG_HP := Color("#D9383A")
const COLOR_RPG_SP := Color("#3888F2")
const COLOR_RPG_ST := Color("#E6A832")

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

const FONT_CINZEL_PATH := "res://assets/third_party/ui/fonts/Cinzel-Variable.ttf"
const FONT_LATO_REGULAR_PATH := "res://assets/third_party/ui/fonts/Lato-Regular.ttf"
const FONT_LATO_BOLD_PATH := "res://assets/third_party/ui/fonts/Lato-Bold.ttf"
const ICON_DIR_PATH := "res://assets/third_party/ui/icons/"

static var _font_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}


static func get_body_font() -> Font:
	if _font_cache.has("body"):
		return _font_cache["body"] as Font
	var font_res: Font = null
	if ResourceLoader.exists(FONT_LATO_REGULAR_PATH):
		font_res = load(FONT_LATO_REGULAR_PATH) as Font
	_font_cache["body"] = font_res
	return font_res


static func get_bold_font() -> Font:
	if _font_cache.has("bold"):
		return _font_cache["bold"] as Font
	var font_res: Font = null
	if ResourceLoader.exists(FONT_LATO_BOLD_PATH):
		font_res = load(FONT_LATO_BOLD_PATH) as Font
	if font_res == null:
		font_res = get_body_font()
	_font_cache["bold"] = font_res
	return font_res


static func get_display_font() -> Font:
	if _font_cache.has("display"):
		return _font_cache["display"] as Font
	var font_res: Font = null
	if ResourceLoader.exists(FONT_CINZEL_PATH):
		var base_f := load(FONT_CINZEL_PATH) as Font
		if base_f != null:
			var fv := FontVariation.new()
			fv.base_font = base_f
			fv.variation_opentype = {&"wght": 700}
			font_res = fv
	if font_res == null:
		font_res = get_bold_font()
	_font_cache["display"] = font_res
	return font_res


static func get_icon(icon_name: String) -> Texture2D:
	if icon_name.is_empty():
		return null
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name] as Texture2D
	var full_path: String = ICON_DIR_PATH + icon_name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(full_path):
		tex = load(full_path) as Texture2D
	_icon_cache[icon_name] = tex
	return tex


static func make_icon_rect(icon_name: String, size_px: float = 16.0, tint: Color = COLOR_PARCHMENT) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_icon(icon_name)
	tr.custom_minimum_size = Vector2(size_px, size_px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func apply_button_icon(btn: Button, icon_name: String, max_px: int = 18) -> void:
	if btn == null:
		return
	var tex: Texture2D = get_icon(icon_name)
	if tex != null:
		btn.icon = tex
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", max_px)


static func apply_display_font(lbl: Label, size_px: int = 16, col: Color = COLOR_BRASS_BRIGHT) -> void:
	if lbl == null:
		return
	var df: Font = get_display_font()
	if df != null:
		lbl.add_theme_font_override("font", df)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	apply_hud_shadow(lbl)


static func apply_bold_font(lbl: Label, size_px: int = 13, col: Color = COLOR_PARCHMENT) -> void:
	if lbl == null:
		return
	var bf: Font = get_bold_font()
	if bf != null:
		lbl.add_theme_font_override("font", bf)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)


static func apply_hud_shadow(lbl: Label) -> void:
	if lbl == null:
		return
	lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("shadow_outline_size", 2)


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
	var body_font: Font = get_body_font()
	if body_font != null:
		theme.default_font = body_font

	var bg_alpha: float = 0.98 if high_contrast else 0.96
	var panel_border_w: int = 2 if high_contrast else 1
	var panel_border_col: Color = COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.72)
	var text_primary: Color = Color("#F5EFE2") if high_contrast else COLOR_PARCHMENT
	var text_disabled: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED

	var panel_sb: StyleBoxFlat = make_panel_style(
		_alpha_color(COLOR_OBSIDIAN, bg_alpha),
		panel_border_col,
		panel_border_w,
		RADIUS_MD,
		SPACE_MD,
		10
	)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	_apply_button_theme(theme, panel_border_w, high_contrast, text_primary, text_disabled)
	_apply_input_theme(theme, panel_border_w, text_primary, text_disabled)
	_apply_misc_theme(theme, high_contrast, text_primary)
	return theme


static func _apply_button_theme(theme: Theme, border_w: int, high_contrast: bool, text_primary: Color, text_disabled: Color) -> void:
	var btn_norm: StyleBoxFlat = make_button_style(
		_alpha_color(COLOR_SLATE, 0.96),
		COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.72),
		border_w,
		RADIUS_SM
	)
	var btn_hover: StyleBoxFlat = make_button_style(COLOR_ELEVATED, COLOR_BRASS_BRIGHT, maxi(1, border_w), RADIUS_SM)
	var btn_pressed: StyleBoxFlat = make_button_style(Color("#2D2518"), COLOR_BRASS_BRIGHT, 2, RADIUS_SM)
	var btn_dis: StyleBoxFlat = make_button_style(_alpha_color(COLOR_OBSIDIAN, 0.88), _alpha_color(COLOR_TEXT_DISABLED, 0.55), 1, RADIUS_SM)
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

	var popup_sb: StyleBoxFlat = make_panel_style(COLOR_SLATE, COLOR_BRASS, border_w, RADIUS_SM, SPACE_SM, SPACE_SM)
	var popup_hover: StyleBoxFlat = make_button_style(COLOR_ELEVATED, COLOR_BRASS_BRIGHT, 1, RADIUS_SM, SPACE_SM, 6)
	theme.set_stylebox("panel", "PopupMenu", popup_sb)
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_color("font_color", "PopupMenu", text_primary)
	theme.set_color("font_hover_color", "PopupMenu", COLOR_BRASS_BRIGHT)
	theme.set_color("font_disabled_color", "PopupMenu", text_disabled)


static func _apply_input_theme(theme: Theme, _border_w: int, text_primary: Color, text_disabled: Color) -> void:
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

	theme.set_stylebox("focus", "CheckBox", make_focus_ring_style(_alpha_color(COLOR_ELEVATED, 0.65), COLOR_PARCHMENT, RADIUS_SM, 6, 4))
	theme.set_color("font_color", "CheckBox", text_primary)
	theme.set_color("font_hover_color", "CheckBox", COLOR_BRASS_BRIGHT)
	theme.set_color("font_pressed_color", "CheckBox", COLOR_PARCHMENT)
	theme.set_color("font_focus_color", "CheckBox", COLOR_PARCHMENT)
	theme.set_color("font_disabled_color", "CheckBox", text_disabled)


static func _apply_misc_theme(theme: Theme, high_contrast: bool, text_primary: Color) -> void:
	var pb_bg: StyleBoxFlat = make_panel_style(COLOR_OBSIDIAN, COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.65), 1, RADIUS_SM, 2, 2)
	var pb_fill: StyleBoxFlat = make_panel_style(COLOR_VIOLET, COLOR_BRASS_BRIGHT if high_contrast else COLOR_PARCHMENT, 0, RADIUS_SM, 0, 0)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)
	theme.set_color("font_color", "ProgressBar", text_primary)

	var hsep := StyleBoxLine.new()
	hsep.color = _alpha_color(COLOR_BRASS, 0.55 if high_contrast else 0.35)
	hsep.thickness = 1
	theme.set_stylebox("separator", "HSeparator", hsep)
	var vsep := StyleBoxLine.new()
	vsep.vertical = true
	vsep.color = _alpha_color(COLOR_BRASS, 0.55 if high_contrast else 0.35)
	vsep.thickness = 1
	theme.set_stylebox("separator", "VSeparator", vsep)

	var sl_bg: StyleBoxFlat = make_panel_style(COLOR_ELEVATED, _alpha_color(COLOR_BRASS, 0.50), 1, RADIUS_SM, 2, 4)
	var sl_area: StyleBoxFlat = make_panel_style(COLOR_BRASS, COLOR_BRASS_BRIGHT, 0, RADIUS_SM, 2, 4)
	theme.set_stylebox("slider", "HSlider", sl_bg)
	theme.set_stylebox("grabber_area", "HSlider", sl_area)
	theme.set_stylebox("grabber_area_highlight", "HSlider", make_panel_style(COLOR_BRASS_BRIGHT, COLOR_PARCHMENT, 0, RADIUS_SM, 2, 4))

	theme.set_color("font_color", "Label", text_primary)
	theme.set_color("default_color", "RichTextLabel", text_primary)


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
	var alpha: float = 0.98 if high_contrast else (0.97 if elevated else 0.96)
	var bw: int = 2 if high_contrast else 1
	var bc: Color = border_color if high_contrast else _alpha_color(border_color, 0.80)
	panel.add_theme_stylebox_override("panel", make_panel_style(_alpha_color(bg, alpha), bc, bw, RADIUS_MD, pad_h, pad_v))


static func style_minimal_hud_card(
	panel: PanelContainer,
	border_color: Color = COLOR_BRASS,
	high_contrast: bool = false,
	pad_h: int = 8,
	pad_v: int = 6,
	radius: int = RADIUS_MD
) -> void:
	if panel == null:
		return
	var bg: Color = _alpha_color(COLOR_OBSIDIAN, 0.94 if high_contrast else 0.72)
	var bc: Color = border_color if high_contrast else _alpha_color(border_color, 0.48)
	var bw: int = 2 if high_contrast else 1
	panel.add_theme_stylebox_override("panel", make_panel_style(bg, bc, bw, radius, pad_h, pad_v))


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
	var colors: Dictionary = _resolve_button_palette(variant, high_contrast)
	var border_w: int = 2 if high_contrast else 1
	var radius: int = RADIUS_SM

	btn.add_theme_stylebox_override("normal", make_button_style(colors["bg_norm"] as Color, colors["bd_norm"] as Color, border_w, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(colors["bg_hov"] as Color, colors["bd_hov"] as Color, maxi(1, border_w), radius))
	btn.add_theme_stylebox_override("pressed", make_button_style(colors["bg_prs"] as Color, colors["bd_hov"] as Color, 2, radius))
	btn.add_theme_stylebox_override("disabled", make_button_style(_alpha_color(COLOR_OBSIDIAN, 0.85), _alpha_color(COLOR_TEXT_DISABLED, 0.50), 1, radius))
	btn.add_theme_stylebox_override("focus", make_focus_ring_style(colors["focus_bg"] as Color, COLOR_PARCHMENT, radius))

	var dis_col: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED
	btn.add_theme_color_override("font_color", colors["txt_norm"] as Color)
	btn.add_theme_color_override("font_hover_color", colors["txt_hov"] as Color)
	btn.add_theme_color_override("font_pressed_color", colors["txt_prs"] as Color)
	btn.add_theme_color_override("font_focus_color", colors["txt_focus"] as Color)
	btn.add_theme_color_override("font_disabled_color", dis_col)


static func _resolve_button_palette(variant: String, high_contrast: bool) -> Dictionary:
	var p := {
		"bg_norm": COLOR_SLATE,
		"bd_norm": COLOR_BRASS_BRIGHT if high_contrast else _alpha_color(COLOR_BRASS, 0.78),
		"bg_hov": COLOR_ELEVATED,
		"bd_hov": COLOR_BRASS_BRIGHT,
		"bg_prs": Color("#2C2418"),
		"txt_norm": COLOR_PARCHMENT,
		"txt_hov": COLOR_PARCHMENT,
		"txt_prs": COLOR_BRASS_BRIGHT,
		"txt_focus": COLOR_PARCHMENT,
		"focus_bg": COLOR_ELEVATED
	}
	match variant:
		"primary":
			p["bg_norm"] = COLOR_BRASS_BRIGHT if high_contrast else COLOR_BRASS
			p["bd_norm"] = COLOR_PARCHMENT if high_contrast else COLOR_BRASS_BRIGHT
			p["bg_hov"] = COLOR_BRASS_BRIGHT
			p["bd_hov"] = COLOR_PARCHMENT
			p["bg_prs"] = COLOR_PARCHMENT
			p["txt_norm"] = COLOR_OBSIDIAN
			p["txt_hov"] = COLOR_OBSIDIAN
			p["txt_prs"] = COLOR_OBSIDIAN
			p["txt_focus"] = COLOR_OBSIDIAN
			p["focus_bg"] = COLOR_BRASS_BRIGHT
		"arcane":
			p["bg_norm"] = Color("#1F1B2E")
			p["bd_norm"] = COLOR_VIOLET
			p["bg_hov"] = Color("#2C2442")
			p["bd_hov"] = Color("#B78CFF")
			p["bg_prs"] = Color("#392C58")
		"danger":
			p["bg_norm"] = COLOR_BLOOD_IRON
			p["bd_norm"] = COLOR_BRASS_BRIGHT if high_contrast else COLOR_CRIMSON_BRIGHT
			p["bg_hov"] = COLOR_CRIMSON_BRIGHT
			p["bd_hov"] = COLOR_PARCHMENT
			p["bg_prs"] = Color("#6E1B27")
			p["focus_bg"] = COLOR_BLOOD_IRON
		"emerald":
			p["bg_norm"] = Color("#1A3A31")
			p["bd_norm"] = COLOR_EMERALD
			p["bg_hov"] = Color("#235043")
			p["bd_hov"] = COLOR_PARCHMENT
			p["bg_prs"] = Color("#2C6353")
		"ghost":
			p["bg_norm"] = _alpha_color(COLOR_OBSIDIAN, 0.78)
			p["bd_norm"] = _alpha_color(COLOR_TEXT_DISABLED, 0.65)
			p["bg_hov"] = COLOR_SLATE
			p["bd_hov"] = COLOR_BRASS
			p["bg_prs"] = COLOR_ELEVATED
			p["txt_norm"] = COLOR_TEXT_SECONDARY
	return p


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
		if not btn.has_meta("compact_toggle"):
			btn.custom_minimum_size = Vector2(
				maxf(btn.custom_minimum_size.x, float(MIN_TARGET_PX)),
				maxf(btn.custom_minimum_size.y, float(MIN_TARGET_PX))
			)
		var norm_bg: Color = COLOR_ELEVATED if active else bg
		var norm_bd: Color = COLOR_BRASS_BRIGHT if (active and high_contrast and accent == COLOR_BRASS) else eff_border
		btn.add_theme_stylebox_override("normal", make_button_style(norm_bg, norm_bd, bw, radius, 12, 6))
		btn.add_theme_stylebox_override("hover", make_button_style(COLOR_ELEVATED, COLOR_BRASS_BRIGHT, maxi(2 if high_contrast else 1, bw), radius, 12, 6))
		btn.add_theme_stylebox_override("pressed", make_button_style(Color("#2D2518"), COLOR_PARCHMENT, maxi(2, bw), radius, 12, 6))
		btn.add_theme_stylebox_override("disabled", make_button_style(_alpha_color(COLOR_OBSIDIAN, 0.88 if high_contrast else 0.85), _alpha_color(COLOR_TEXT_DISABLED, 0.70 if high_contrast else 0.50), 1, radius, 12, 6))
		btn.add_theme_stylebox_override("focus", make_focus_ring_style(COLOR_ELEVATED, COLOR_PARCHMENT, radius, 12, 6))
		var inactive_txt: Color = Color("#F5EFE2") if high_contrast else COLOR_PARCHMENT
		var dis_txt: Color = Color("#B0A795") if high_contrast else COLOR_TEXT_DISABLED
		btn.add_theme_color_override("font_color", COLOR_BRASS_BRIGHT if active else inactive_txt)
		btn.add_theme_color_override("font_hover_color", COLOR_PARCHMENT)
		btn.add_theme_color_override("font_pressed_color", COLOR_BRASS_BRIGHT)
		btn.add_theme_color_override("font_focus_color", COLOR_PARCHMENT)
		btn.add_theme_color_override("font_disabled_color", dis_txt)
	elif ctrl is PanelContainer:
		var p: PanelContainer = ctrl as PanelContainer
		var panel_bg: Color = _alpha_color(bg, 0.96 if high_contrast else 0.82)
		p.add_theme_stylebox_override("panel", make_panel_style(panel_bg, eff_border, bw, radius, 10, 4))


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
	var bg_sb: StyleBoxFlat = make_panel_style(_alpha_color(bg_color, 0.88), border_color if high_contrast else _alpha_color(border_color, 0.55), bw, RADIUS_SM, 1, 1)
	var fill_sb: StyleBoxFlat = make_panel_style(fill_color, COLOR_PARCHMENT if high_contrast else COLOR_BRASS_BRIGHT, 0, RADIUS_SM, 0, 0)
	bar.add_theme_stylebox_override("background", bg_sb)
	bar.add_theme_stylebox_override("fill", fill_sb)
	bar.add_theme_color_override("font_color", COLOR_PARCHMENT)


const COLORBLIND_MODES: Array[String] = ["off", "protanopia", "deuteranopia", "tritanopia"]


static func remap_color_for_accessibility(col: Color, mode: String = "off") -> Color:
	var m: String = mode.to_lower().strip_edges()
	if m.is_empty() or m == "off" or m == "none":
		return col
	var r: float = col.r
	var g: float = col.g
	var b: float = col.b
	var out_r: float = r
	var out_g: float = g
	var out_b: float = b
	match m:
		"protanopia":
			# Shift red-green axis toward high-contrast blue/gold/amber
			out_r = clampf(0.18 * r + 0.52 * g + 0.30 * b, 0.0, 1.0)
			out_g = clampf(0.12 * r + 0.62 * g + 0.26 * b, 0.0, 1.0)
			out_b = clampf(0.55 * r + 0.05 * g + 0.72 * b, 0.0, 1.0)
			if r > g + 0.18:
				out_r = clampf(r * 0.96, 0.0, 1.0)
				out_g = clampf(g * 0.45 + 0.22 * r, 0.0, 1.0)
				out_b = clampf(b * 0.35 + 0.58 * r, 0.0, 1.0)
			elif g > r + 0.14:
				out_r = clampf(0.10 + r * 0.28, 0.0, 1.0)
				out_g = clampf(0.76 * g + 0.18, 0.0, 1.0)
				out_b = clampf(0.88 * maxf(b, g * 0.85), 0.0, 1.0)
		"deuteranopia":
			# Okabe-Ito inspired blue/vermilion-orange/yellow separation
			out_r = clampf(0.625 * r + 0.375 * g, 0.0, 1.0)
			out_g = clampf(0.300 * r + 0.520 * g + 0.180 * b, 0.0, 1.0)
			out_b = clampf(0.280 * g + 0.780 * b, 0.0, 1.0)
			if r > g + 0.18:
				out_r = clampf(0.95 * r + 0.05, 0.0, 1.0)
				out_g = clampf(0.50 * r + 0.15 * g, 0.0, 1.0)
				out_b = clampf(0.12 + 0.25 * b, 0.0, 1.0)
			elif g > r + 0.14:
				out_r = clampf(0.12 + 0.20 * r, 0.0, 1.0)
				out_g = clampf(0.62 * g + 0.12, 0.0, 1.0)
				out_b = clampf(0.90 * maxf(b, g * 0.90), 0.0, 1.0)
		"tritanopia":
			# Shift blue-yellow axis toward high-contrast crimson/cyan/teal
			out_r = clampf(0.95 * r + 0.05 * g, 0.0, 1.0)
			out_g = clampf(0.08 * r + 0.43 * g + 0.49 * b, 0.0, 1.0)
			out_b = clampf(0.47 * g + 0.53 * b, 0.0, 1.0)
			if b > r + 0.16 and b > g + 0.08:
				out_r = clampf(0.08 + 0.12 * r, 0.0, 1.0)
				out_g = clampf(0.72 * b + 0.22 * g, 0.0, 1.0)
				out_b = clampf(0.78 * b + 0.12, 0.0, 1.0)
	return Color(out_r, out_g, out_b, col.a)


static func animate_panel_open(panel: Control, reduced_motion: bool = false, duration: float = 0.18) -> void:
	if panel == null:
		return
	if panel.has_meta("_taros_modal_tween"):
		var old_tw: Variant = panel.get_meta("_taros_modal_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	panel.visible = true
	if reduced_motion or not panel.is_inside_tree() or duration <= 0.0:
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.97, 0.97)
	var tw: Tween = panel.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, duration)
	tw.tween_property(panel, "scale", Vector2.ONE, duration)
	panel.set_meta("_taros_modal_tween", tw)


static func animate_panel_close(panel: Control, reduced_motion: bool = false, duration: float = 0.13) -> void:
	if panel == null:
		return
	if panel.has_meta("_taros_modal_tween"):
		var old_tw: Variant = panel.get_meta("_taros_modal_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	if reduced_motion or not panel.is_inside_tree() or not panel.visible or duration <= 0.0:
		panel.visible = false
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	panel.pivot_offset = panel.size * 0.5
	var tw: Tween = panel.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "modulate:a", 0.0, duration)
	tw.tween_property(panel, "scale", Vector2(0.975, 0.975), duration)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(panel):
			panel.visible = false
			panel.modulate.a = 1.0
			panel.scale = Vector2.ONE
	)
	panel.set_meta("_taros_modal_tween", tw)


static func _is_headless_display() -> bool:
	return DisplayServer.get_name().to_lower() == "headless"


static func animate_modal_open(panel: Control, reduced_motion: bool = false) -> void:
	if panel == null:
		return
	if panel.has_meta("_taros_modal_tween"):
		var old_tw: Variant = panel.get_meta("_taros_modal_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	panel.visible = true
	if reduced_motion or _is_headless_display() or not panel.is_inside_tree():
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.94, 0.94)
	var tw: Tween = panel.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.16)
	panel.set_meta("_taros_modal_tween", tw)


static func animate_modal_close(panel: Control, reduced_motion: bool = false) -> void:
	if panel == null:
		return
	if panel.has_meta("_taros_modal_tween"):
		var old_tw: Variant = panel.get_meta("_taros_modal_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	if reduced_motion or _is_headless_display() or not panel.is_inside_tree() or not panel.visible:
		panel.visible = false
		panel.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	panel.pivot_offset = panel.size * 0.5
	var tw: Tween = panel.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "modulate:a", 0.0, 0.12)
	tw.tween_property(panel, "scale", Vector2(0.95, 0.95), 0.12)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(panel):
			panel.visible = false
			panel.modulate.a = 1.0
			panel.scale = Vector2.ONE
	)
	panel.set_meta("_taros_modal_tween", tw)


static func focus_first_interactive(root: Node) -> Control:
	if root == null:
		return null
	var found: Control = _find_first_interactive_recursive(root)
	if found != null and found.is_inside_tree():
		found.grab_focus()
	return found


static func _find_first_interactive_recursive(node: Node) -> Control:
	if node == null:
		return null
	if node is Control:
		var ctrl := node as Control
		if not ctrl.visible:
			return null
		if ctrl.focus_mode != Control.FOCUS_NONE:
			if ctrl is OptionButton:
				if not (ctrl as OptionButton).disabled:
					return ctrl
			elif ctrl is Button:
				if not (ctrl as Button).disabled:
					return ctrl
			elif ctrl is LineEdit:
				if (ctrl as LineEdit).editable:
					return ctrl
	for child in node.get_children():
		var hit: Control = _find_first_interactive_recursive(child)
		if hit != null:
			return hit
	return null


static func play_ui_sfx(kind: String = "click", _node: Node = null) -> void:
	if AudioManager.instance == null:
		return
	var k: String = kind.to_lower().strip_edges()
	var sfx_id: String = "ui_click"
	var vol_db: float = -6.0
	var pitch: float = 1.0
	match k:
		"hover":
			sfx_id = "ui_hover"
			vol_db = -14.0
			pitch = 1.12
		"open":
			sfx_id = "ui_open"
			vol_db = -8.0
			pitch = 1.04
		"close":
			sfx_id = "ui_close"
			vol_db = -9.0
			pitch = 0.90
		"confirm":
			sfx_id = "ui_confirm"
			vol_db = -6.0
			pitch = 1.08
		"error":
			sfx_id = "ui_error"
			vol_db = -7.0
			pitch = 0.78
		_:
			sfx_id = "ui_click"
			vol_db = -8.0
			pitch = 1.0
	if AudioManager.instance.has_method("play_ui_sfx"):
		AudioManager.instance.call("play_ui_sfx", k)
	elif AudioManager.instance.has_method("play_sfx"):
		AudioManager.instance.call("play_sfx", sfx_id, vol_db, pitch)


static func bind_button_sfx(btn: BaseButton) -> void:
	if btn == null or btn.has_meta("_taros_sfx_bound"):
		return
	btn.set_meta("_taros_sfx_bound", true)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			play_ui_sfx("hover", btn)
	)
	btn.pressed.connect(func() -> void:
		play_ui_sfx("click", btn)
	)


static func style_java_button(
	btn: Button,
	high_contrast: bool = false,
	min_width: float = 0.0,
	variant: String = "standard",
	pad_h: int = 12,
	pad_v: int = 8
) -> void:
	if btn == null:
		return
	if not btn.has_meta("compact_toggle"):
		btn.custom_minimum_size = Vector2(
			maxf(btn.custom_minimum_size.x, min_width),
			maxf(btn.custom_minimum_size.y, float(MIN_TARGET_PX))
		)
	var norm_bg := Color(0.18, 0.21, 0.28, 0.94)
	var hov_bg := Color(0.25, 0.30, 0.40, 0.98)
	var prs_bg := Color(0.11, 0.13, 0.18, 0.98)
	var norm_bd := COLOR_BRASS_BRIGHT if high_contrast else Color(0.60, 0.64, 0.74, 0.92)
	var txt_col := Color("#FFFFFF")
	match variant:
		"primary":
			norm_bg = Color(0.21, 0.25, 0.34, 0.96)
			hov_bg = Color(0.29, 0.35, 0.47, 0.99)
			norm_bd = COLOR_BRASS_BRIGHT
		"danger":
			norm_bg = Color(0.38, 0.14, 0.18, 0.95)
			hov_bg = Color(0.52, 0.19, 0.24, 0.98)
			prs_bg = Color(0.26, 0.09, 0.12, 0.98)
			norm_bd = COLOR_CRIMSON_BRIGHT
		"icon":
			pad_h = 4
			pad_v = 4

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = norm_bg
	sb_norm.border_color = norm_bd
	sb_norm.border_width_top = 2 if high_contrast else 1
	sb_norm.border_width_left = 2 if high_contrast else 1
	sb_norm.border_width_right = 2 if high_contrast else 1
	sb_norm.border_width_bottom = 2
	sb_norm.set_corner_radius_all(2)
	sb_norm.shadow_color = Color(0.02, 0.03, 0.05, 0.85)
	sb_norm.shadow_size = 1
	sb_norm.shadow_offset = Vector2(0.0, 1.0)
	sb_norm.content_margin_left = float(pad_h)
	sb_norm.content_margin_right = float(pad_h)
	sb_norm.content_margin_top = float(pad_v)
	sb_norm.content_margin_bottom = float(pad_v)

	var sb_hov := StyleBoxFlat.new()
	sb_hov.bg_color = hov_bg
	sb_hov.border_color = COLOR_JAVA_FOCUS_BORDER
	sb_hov.set_border_width_all(2)
	sb_hov.set_corner_radius_all(2)
	sb_hov.shadow_color = Color(0.02, 0.03, 0.05, 0.90)
	sb_hov.shadow_size = 2
	sb_hov.shadow_offset = Vector2(0.0, 1.0)
	sb_hov.content_margin_left = float(pad_h)
	sb_hov.content_margin_right = float(pad_h)
	sb_hov.content_margin_top = float(pad_v)
	sb_hov.content_margin_bottom = float(pad_v)

	var sb_prs := StyleBoxFlat.new()
	sb_prs.bg_color = prs_bg
	sb_prs.border_color = COLOR_BRASS_BRIGHT
	sb_prs.set_border_width_all(2)
	sb_prs.set_corner_radius_all(2)
	sb_prs.content_margin_left = float(pad_h)
	sb_prs.content_margin_right = float(pad_h)
	sb_prs.content_margin_top = float(pad_v + 1)
	sb_prs.content_margin_bottom = float(maxi(2, pad_v - 1))

	var sb_dis := StyleBoxFlat.new()
	sb_dis.bg_color = Color(0.08, 0.09, 0.12, 0.86)
	sb_dis.border_color = Color(0.20, 0.22, 0.28, 0.72)
	sb_dis.set_border_width_all(1)
	sb_dis.set_corner_radius_all(2)
	sb_dis.content_margin_left = float(pad_h)
	sb_dis.content_margin_right = float(pad_h)
	sb_dis.content_margin_top = float(pad_v)
	sb_dis.content_margin_bottom = float(pad_v)

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_prs)
	btn.add_theme_stylebox_override("disabled", sb_dis)

	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", COLOR_JAVA_FOCUS_BORDER)
	btn.add_theme_color_override("font_focus_color", COLOR_JAVA_FOCUS_BORDER)
	btn.add_theme_color_override("font_pressed_color", COLOR_BRASS_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#8E8A80"))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.92))
	btn.add_theme_constant_override("outline_size", 2)
	bind_button_sfx(btn)


static func style_java_tab_button(btn: Button, active: bool, high_contrast: bool = false) -> void:
	if btn == null:
		return
	btn.custom_minimum_size = Vector2(maxf(btn.custom_minimum_size.x, 96.0), maxf(btn.custom_minimum_size.y, float(MIN_TARGET_PX)))
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(0.15, 0.18, 0.25, 0.96)
		sb.border_color = COLOR_JAVA_FOCUS_BORDER if high_contrast else Color("#E6DFCF")
		sb.border_width_top = 2
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 0
		sb.corner_radius_top_left = 3
		sb.corner_radius_top_right = 3
		sb.content_margin_left = 12.0
		sb.content_margin_right = 12.0
		sb.content_margin_top = 5.0
		sb.content_margin_bottom = 9.0
	else:
		sb.bg_color = Color(0.07, 0.08, 0.11, 0.88)
		sb.border_color = Color(0.42, 0.46, 0.54, 0.65)
		sb.border_width_top = 1
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.corner_radius_top_left = 3
		sb.corner_radius_top_right = 3
		sb.content_margin_left = 12.0
		sb.content_margin_right = 12.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 6.0

	var sb_hov := sb.duplicate() as StyleBoxFlat
	sb_hov.border_color = COLOR_JAVA_FOCUS_BORDER
	if not active:
		sb_hov.bg_color = Color(0.12, 0.14, 0.20, 0.94)

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_color_override("font_color", Color("#FFFFFF") if active else COLOR_TEXT_SECONDARY)
	btn.add_theme_color_override("font_hover_color", COLOR_JAVA_FOCUS_BORDER)
	btn.add_theme_color_override("font_focus_color", COLOR_JAVA_FOCUS_BORDER)
	btn.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.06, 0.90))
	btn.add_theme_constant_override("outline_size", 2)

	var uline: ColorRect = btn.get_node_or_null("JavaTabUnderline") as ColorRect
	if uline == null:
		uline = ColorRect.new()
		uline.name = "JavaTabUnderline"
		uline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		uline.color = COLOR_JAVA_SPLASH
		uline.anchor_left = 0.22
		uline.anchor_right = 0.78
		uline.anchor_top = 1.0
		uline.anchor_bottom = 1.0
		uline.offset_top = -5.0
		uline.offset_bottom = -3.0
		btn.add_child(uline)
	uline.visible = active
	bind_button_sfx(btn)


static func style_java_input(edit: LineEdit, high_contrast: bool = false) -> void:
	if edit == null:
		return
	edit.custom_minimum_size = Vector2(edit.custom_minimum_size.x, maxf(edit.custom_minimum_size.y, float(MIN_TARGET_PX)))
	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color(0.03, 0.04, 0.06, 0.94)
	sb_norm.border_color = COLOR_BRASS_BRIGHT if high_contrast else Color("#8C92A4")
	sb_norm.set_border_width_all(2 if high_contrast else 1)
	sb_norm.set_corner_radius_all(2)
	sb_norm.content_margin_left = 10.0
	sb_norm.content_margin_right = 10.0
	sb_norm.content_margin_top = 8.0
	sb_norm.content_margin_bottom = 8.0

	var sb_foc := sb_norm.duplicate() as StyleBoxFlat
	sb_foc.border_color = COLOR_JAVA_FOCUS_BORDER
	sb_foc.set_border_width_all(2)

	edit.add_theme_stylebox_override("normal", sb_norm)
	edit.add_theme_stylebox_override("focus", sb_foc)
	edit.add_theme_color_override("font_color", Color("#FFFFFF"))
	edit.add_theme_color_override("font_placeholder_color", Color("#8E94A4"))
	edit.add_theme_color_override("caret_color", COLOR_JAVA_SPLASH)


static func style_java_hotbar_slot(panel: PanelContainer, active: bool, high_contrast: bool = false, is_offhand: bool = false) -> void:
	if panel == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.20, 0.28, 0.92) if active else Color(0.07, 0.09, 0.13, 0.78)
	if active:
		sb.border_color = COLOR_JAVA_FOCUS_BORDER
		sb.set_border_width_all(2)
	else:
		sb.border_color = (COLOR_CYAN if is_offhand else Color("#6C7488")) if not high_contrast else COLOR_BRASS_BRIGHT
		sb.set_border_width_all(2 if high_contrast else 1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", sb)


