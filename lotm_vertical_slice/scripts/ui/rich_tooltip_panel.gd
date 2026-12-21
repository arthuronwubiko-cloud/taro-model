class_name RichTooltipPanel
extends PanelContainer

## Smart-clamped obsidian/brass hover tooltip card with rarity bar, title/subtitle,
## stat deltas (+14 ATK), material requirements, profession XP award, and Runic Quality preview.
##
## Expected `data` Dictionary keys (all optional):
##   title: String
##   subtitle: String
##   description: String
##   rarity: String ("common"|"uncommon"|"rare"|"epic"|"legendary"|"mythic")
##   runic_quality: String (e.g. "Apprentice", "Masterwork", "Ascendant")
##   stat_deltas: Array[Dictionary] (each: {"label": "ATK", "delta": 14, "suffix": ""})
##                or Dictionary (e.g. {"ATK": 14, "DEF": -2})
##   requirements: Array[Dictionary] (each: {"name": "Iron Ingot", "have": 4, "need": 2})
##   xp_award: int (or xp_label: String)
##   profession: String (e.g. "Blacksmithing")
##   footer: String

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const RARITY_COLORS: Dictionary = {
	"common": Color("#B8AE99"),
	"uncommon": Color("#3A9D7A"),
	"rare": Color("#56C8E8"),
	"epic": Color("#9E66FA"),
	"legendary": Color("#E6BC63"),
	"mythic": Color("#E05468"),
}

const TOOLTIP_WIDTH: float = 290.0
const CURSOR_OFFSET := Vector2(18.0, 16.0)
const VIEWPORT_MARGIN: float = 12.0

var _accent_bar: ColorRect = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _quality_lbl: Label = null
var _desc_lbl: Label = null
var _stats_box: VBoxContainer = null
var _req_box: VBoxContainer = null
var _xp_lbl: Label = null
var _footer_lbl: Label = null
var _last_data: Dictionary = {}
var _active_rarity: String = "common"


func _init() -> void:
	name = "RichTooltipPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	custom_minimum_size = Vector2(TOOLTIP_WIDTH, 0.0)
	z_index = 90
	_build_ui()


func _build_ui() -> void:
	if _title_lbl != null:
		return
	var sb: StyleBoxFlat = UITheme.make_panel_style(
		Color(0.06, 0.07, 0.10, 0.96),
		UITheme.COLOR_BRASS,
		1,
		UITheme.RADIUS_MD,
		12,
		10
	)
	add_theme_stylebox_override("panel", sb)

	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	_accent_bar = ColorRect.new()
	_accent_bar.name = "RarityBar"
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_bar.custom_minimum_size = Vector2(0.0, 3.0)
	_accent_bar.color = RARITY_COLORS["common"]
	root.add_child(_accent_bar)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 1)
	header.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.name = "TitleLabel"
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.custom_minimum_size = Vector2(TOOLTIP_WIDTH - 104.0, 0.0)
	UITheme.apply_display_font(_title_lbl, 14, UITheme.COLOR_BRASS_BRIGHT)
	title_col.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.name = "SubtitleLabel"
	_subtitle_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_bold_font(_subtitle_lbl, 11, UITheme.COLOR_TEXT_SECONDARY)
	title_col.add_child(_subtitle_lbl)

	_quality_lbl = Label.new()
	_quality_lbl.name = "RunicQualityLabel"
	_quality_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quality_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_bold_font(_quality_lbl, 11, UITheme.COLOR_CYAN)
	header.add_child(_quality_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.name = "DescriptionLabel"
	_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.custom_minimum_size = Vector2(TOOLTIP_WIDTH - 24.0, 0.0)
	UITheme.apply_bold_font(_desc_lbl, 12, UITheme.COLOR_PARCHMENT)
	root.add_child(_desc_lbl)

	_stats_box = VBoxContainer.new()
	_stats_box.name = "StatsBox"
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.add_theme_constant_override("separation", 2)
	root.add_child(_stats_box)

	_req_box = VBoxContainer.new()
	_req_box.name = "RequirementsBox"
	_req_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_req_box.add_theme_constant_override("separation", 2)
	root.add_child(_req_box)

	_xp_lbl = Label.new()
	_xp_lbl.name = "XpLabel"
	_xp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_bold_font(_xp_lbl, 11, UITheme.COLOR_EMERALD)
	root.add_child(_xp_lbl)

	_footer_lbl = Label.new()
	_footer_lbl.name = "FooterLabel"
	_footer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_bold_font(_footer_lbl, 10, UITheme.COLOR_TEXT_SECONDARY)
	root.add_child(_footer_lbl)


static func get_rarity_color(rarity: String) -> Color:
	var key: String = rarity.strip_edges().to_lower()
	if RARITY_COLORS.has(key):
		return RARITY_COLORS[key] as Color
	return RARITY_COLORS["common"] as Color


## Shows and populates the tooltip card, clamping cleanly inside viewport_bounds.
func show_tooltip(data: Dictionary, anchor_pos: Vector2, viewport_bounds: Vector2 = Vector2.ZERO) -> void:
	_build_ui()
	_last_data = data.duplicate(true)
	_active_rarity = String(data.get("rarity", "common")).strip_edges().to_lower()
	var rarity_col: Color = get_rarity_color(_active_rarity)
	_accent_bar.color = rarity_col

	var sb: StyleBoxFlat = get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = rarity_col if _active_rarity != "common" else UITheme.COLOR_BRASS

	_title_lbl.text = String(data.get("title", "Item"))
	_title_lbl.add_theme_color_override("font_color", rarity_col if _active_rarity != "common" else UITheme.COLOR_BRASS_BRIGHT)

	var subtitle: String = String(data.get("subtitle", "")).strip_edges()
	_subtitle_lbl.text = subtitle
	_subtitle_lbl.visible = not subtitle.is_empty()

	var quality: String = String(data.get("runic_quality", "")).strip_edges()
	_quality_lbl.text = ("Runic: %s" % quality) if not quality.is_empty() else ""
	_quality_lbl.visible = not quality.is_empty()

	var desc: String = String(data.get("description", "")).strip_edges()
	_desc_lbl.text = desc
	_desc_lbl.visible = not desc.is_empty()

	_populate_stats(data.get("stat_deltas", []))
	_populate_requirements(data.get("requirements", []))

	var xp_label: String = String(data.get("xp_label", "")).strip_edges()
	var xp_award: int = int(data.get("xp_award", 0))
	var prof: String = String(data.get("profession", "")).strip_edges()
	if not xp_label.is_empty():
		_xp_lbl.text = xp_label
		_xp_lbl.visible = true
	elif xp_award > 0:
		_xp_lbl.text = "+%d %s XP" % [xp_award, prof if not prof.is_empty() else "Profession"]
		_xp_lbl.visible = true
	else:
		_xp_lbl.visible = false

	var footer: String = String(data.get("footer", "")).strip_edges()
	_footer_lbl.text = footer
	_footer_lbl.visible = not footer.is_empty()

	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	visible = true
	size = Vector2(TOOLTIP_WIDTH, 0.0)
	reset_size()
	var content_sz: Vector2 = get_combined_minimum_size()
	size = Vector2(maxf(content_sz.x, TOOLTIP_WIDTH), content_sz.y)

	var bounds: Vector2 = viewport_bounds
	if bounds.x <= 0.0 or bounds.y <= 0.0:
		if is_inside_tree() and get_viewport() != null:
			bounds = get_viewport().get_visible_rect().size
		else:
			bounds = Vector2(1280.0, 720.0)
	position = compute_clamped_position(anchor_pos, size, bounds)


func hide_tooltip() -> void:
	visible = false


func get_last_data() -> Dictionary:
	return _last_data.duplicate(true)


func get_active_rarity() -> String:
	return _active_rarity


func get_title_text() -> String:
	return _title_lbl.text if _title_lbl != null else ""


func get_stat_line_count() -> int:
	return _stats_box.get_child_count() if _stats_box != null else 0


func get_requirement_line_count() -> int:
	return _req_box.get_child_count() if _req_box != null else 0


## Pure helper so tests can verify smart edge-clamping without needing a display.
static func compute_clamped_position(anchor_pos: Vector2, panel_size: Vector2, viewport_size: Vector2) -> Vector2:
	var est_size := Vector2(maxf(panel_size.x, TOOLTIP_WIDTH), maxf(panel_size.y, 120.0))
	var pos: Vector2 = anchor_pos + CURSOR_OFFSET
	if pos.x + est_size.x + VIEWPORT_MARGIN > viewport_size.x:
		pos.x = anchor_pos.x - est_size.x - CURSOR_OFFSET.x
	if pos.y + est_size.y + VIEWPORT_MARGIN > viewport_size.y:
		pos.y = anchor_pos.y - est_size.y - CURSOR_OFFSET.y
	pos.x = clampf(pos.x, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, viewport_size.x - est_size.x - VIEWPORT_MARGIN))
	pos.y = clampf(pos.y, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, viewport_size.y - est_size.y - VIEWPORT_MARGIN))
	return pos


func _populate_stats(raw_stats: Variant) -> void:
	for child in _stats_box.get_children():
		child.queue_free()
		_stats_box.remove_child(child)

	var entries: Array[Dictionary] = []
	if raw_stats is Array:
		for item in raw_stats:
			if item is Dictionary:
				entries.append(item as Dictionary)
	elif raw_stats is Dictionary:
		var d: Dictionary = raw_stats as Dictionary
		for k in d.keys():
			entries.append({"label": String(k), "delta": float(d[k])})

	for entry: Dictionary in entries:
		var label_name: String = String(entry.get("label", "STAT"))
		var delta: float = float(entry.get("delta", 0.0))
		var suffix: String = String(entry.get("suffix", ""))
		var is_int: bool = is_equal_approx(delta, roundf(delta))
		var num_txt: String = ("%+d" % int(roundf(delta))) if is_int else ("%+.1f" % delta)
		var col: Color = UITheme.COLOR_EMERALD if delta > 0.0 else (UITheme.COLOR_CRIMSON_BRIGHT if delta < 0.0 else UITheme.COLOR_TEXT_SECONDARY)
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = "%s%s %s" % [num_txt, suffix, label_name]
		UITheme.apply_bold_font(lbl, 12, col)
		_stats_box.add_child(lbl)

	_stats_box.visible = not entries.is_empty()


func _populate_requirements(raw_reqs: Variant) -> void:
	for child in _req_box.get_children():
		child.queue_free()
		_req_box.remove_child(child)

	if not (raw_reqs is Array):
		_req_box.visible = false
		return

	var count: int = 0
	for item in raw_reqs:
		if not (item is Dictionary):
			continue
		var r: Dictionary = item as Dictionary
		var mat_name: String = String(r.get("name", "Material"))
		var have: int = int(r.get("have", 0))
		var need: int = int(r.get("need", 1))
		var met: bool = have >= need
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = "%s %s: %d / %d" % ["✓" if met else "○", mat_name, have, need]
		UITheme.apply_bold_font(lbl, 11, UITheme.COLOR_EMERALD if met else UITheme.COLOR_CRIMSON_BRIGHT)
		_req_box.add_child(lbl)
		count += 1

	_req_box.visible = count > 0
