class_name HudIconPainter
extends Control

## Crisp Procedural Vector Icon Library for Legends of the Taros HUD & UI.
## Draws high-contrast stylized game icons via CanvasItem `_draw()` with soft dark
## outlines and metallic/elemental highlight strokes. Zero external bitmap dependencies,
## resolution-independent at 720p/1080p/1600p, and fully headless-safe.

const ICON_KINDS: Array[String] = [
	"fist",
	"blade",
	"hook",
	"path",
	"spy",
	"torch",
	"potion",
	"shield",
	"armor",
	"oxygen",
	"heart",
	"hunger",
	"xp",
	"gear",
	"forge",
	"meal",
]

const KIND_ALIASES: Dictionary = {
	"fists": "fist",
	"unarmed": "fist",
	"weapon": "blade",
	"sword": "blade",
	"grapple": "hook",
	"offhand": "hook",
	"arcane": "path",
	"pathway": "path",
	"spyglass": "spy",
	"fruit": "potion",
	"elixir": "potion",
	"food": "meal",
	"stew": "meal",
	"anvil": "forge",
	"cog": "gear",
	"bubble": "oxygen",
	"hp": "heart",
	"stamina": "hunger",
}

const COL_OUTLINE := Color(0.04, 0.05, 0.08, 0.94)
const COL_HIGHLIGHT := Color(1.0, 0.98, 0.92, 0.92)
const COL_BRASS := Color("#E6BC63")
const COL_BRASS_DARK := Color("#8D6822")
const COL_STEEL := Color("#DCE4F2")
const COL_STEEL_MID := Color("#99A7BE")
const COL_CYAN := Color("#56C8E8")
const COL_VIOLET := Color("#A875FF")
const COL_CRIMSON := Color("#E53844")
const COL_EMERALD := Color("#46C98B")
const COL_XP_GREEN := Color("#7CFF5B")
const COL_AMBER := Color("#F0A83C")
const COL_WOOD := Color("#8F5D34")

var icon_kind: String = "fist"
var unlocked: bool = true
var active: bool = false
var tint_override: Color = Color(0.0, 0.0, 0.0, 0.0)


func _init(p_kind: String = "fist", p_size: Vector2 = Vector2(20.0, 20.0)) -> void:
	icon_kind = normalize_kind(p_kind)
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func get_supported_kinds() -> Array[String]:
	return ICON_KINDS.duplicate()


static func normalize_kind(raw: String) -> String:
	var k: String = raw.strip_edges().to_lower()
	if ICON_KINDS.has(k):
		return k
	if KIND_ALIASES.has(k):
		return String(KIND_ALIASES[k])
	return "fist"


func set_icon(p_kind: String, p_unlocked: bool = true, p_active: bool = false) -> void:
	var norm: String = normalize_kind(p_kind)
	if norm == icon_kind and p_unlocked == unlocked and p_active == active:
		return
	icon_kind = norm
	unlocked = p_unlocked
	active = p_active
	queue_redraw()


func set_tint(col: Color) -> void:
	if col == tint_override:
		return
	tint_override = col
	queue_redraw()


func _tone(base: Color) -> Color:
	var c: Color = tint_override if tint_override.a > 0.01 else base
	if not unlocked:
		var lum: float = c.r * 0.30 + c.g * 0.59 + c.b * 0.11
		return Color(lum * 0.72, lum * 0.75, lum * 0.82, 0.48)
	if active:
		return c.lerp(Color(1.0, 0.98, 0.90, c.a), 0.20)
	return c


func _outline_col() -> Color:
	if not unlocked:
		return Color(0.05, 0.06, 0.09, 0.45)
	return COL_OUTLINE


func _stroke_poly(pts: PackedVector2Array, fill: Color, outline_w: float) -> void:
	if pts.size() < 3:
		return
	draw_colored_polygon(pts, fill)
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, _outline_col(), outline_w, true)


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 2.0 or sz.y <= 2.0:
		sz = custom_minimum_size if custom_minimum_size.x > 2.0 else Vector2(20.0, 20.0)
	var c: Vector2 = sz * 0.5
	var s: float = minf(sz.x, sz.y) * 0.46
	var ow: float = maxf(1.1, s * 0.16)

	match icon_kind:
		"fist":
			_draw_fist(c, s, ow)
		"blade":
			_draw_blade(c, s, ow)
		"hook":
			_draw_hook(c, s, ow)
		"path":
			_draw_path(c, s, ow)
		"spy":
			_draw_spy(c, s, ow)
		"torch":
			_draw_torch(c, s, ow)
		"potion":
			_draw_potion(c, s, ow)
		"shield":
			_draw_shield(c, s, ow)
		"armor":
			_draw_armor(c, s, ow)
		"oxygen":
			_draw_oxygen(c, s, ow)
		"heart":
			_draw_heart(c, s, ow)
		"hunger":
			_draw_hunger(c, s, ow)
		"xp":
			_draw_xp(c, s, ow)
		"gear":
			_draw_gear(c, s, ow)
		"forge":
			_draw_forge(c, s, ow)
		"meal":
			_draw_meal(c, s, ow)
		_:
			_draw_fist(c, s, ow)


func _draw_fist(c: Vector2, s: float, ow: float) -> void:
	var glove := PackedVector2Array([
		c + Vector2(-0.68, -0.42) * s,
		c + Vector2(0.62, -0.42) * s,
		c + Vector2(0.76, 0.08) * s,
		c + Vector2(0.54, 0.56) * s,
		c + Vector2(-0.54, 0.56) * s,
		c + Vector2(-0.76, 0.06) * s,
	])
	_stroke_poly(glove, _tone(Color("#D8C7A8")), ow)
	# Brass wrist cuff
	var cuff := PackedVector2Array([
		c + Vector2(-0.48, 0.52) * s,
		c + Vector2(0.48, 0.52) * s,
		c + Vector2(0.44, 0.86) * s,
		c + Vector2(-0.44, 0.86) * s,
	])
	_stroke_poly(cuff, _tone(COL_BRASS), ow)
	# Knuckle ridge dividers + top specular highlight
	for kx: float in [-0.28, 0.0, 0.28]:
		draw_line(c + Vector2(kx, -0.40) * s, c + Vector2(kx, -0.02) * s, _outline_col(), maxf(1.0, ow * 0.8), true)
	draw_line(c + Vector2(-0.48, -0.26) * s, c + Vector2(0.46, -0.26) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.75), true)


func _draw_blade(c: Vector2, s: float, ow: float) -> void:
	# Tapered diagonal sword blade
	var blade := PackedVector2Array([
		c + Vector2(0.84, -0.84) * s,
		c + Vector2(0.72, -0.34) * s,
		c + Vector2(-0.12, 0.42) * s,
		c + Vector2(-0.42, 0.12) * s,
		c + Vector2(0.34, -0.72) * s,
	])
	_stroke_poly(blade, _tone(COL_STEEL), ow)
	# Metallic fuller specular line
	draw_line(c + Vector2(-0.18, 0.18) * s, c + Vector2(0.68, -0.68) * s, _tone(COL_HIGHLIGHT), maxf(1.1, ow * 0.85), true)
	# Brass crossguard
	draw_line(c + Vector2(-0.56, -0.02) * s, c + Vector2(0.02, 0.56) * s, _outline_col(), ow * 2.4, true)
	draw_line(c + Vector2(-0.54, 0.00) * s, c + Vector2(0.00, 0.54) * s, _tone(COL_BRASS), ow * 1.4, true)
	# Grip & pommel
	draw_line(c + Vector2(-0.28, 0.28) * s, c + Vector2(-0.72, 0.72) * s, _outline_col(), ow * 2.2, true)
	draw_line(c + Vector2(-0.28, 0.28) * s, c + Vector2(-0.70, 0.70) * s, _tone(COL_WOOD), ow * 1.2, true)
	draw_circle(c + Vector2(-0.76, 0.76) * s, maxf(1.6, s * 0.20), _tone(COL_BRASS))


func _draw_hook(c: Vector2, s: float, ow: float) -> void:
	var hook_col: Color = _tone(COL_CYAN)
	# Diagonal rope/shaft
	draw_line(c + Vector2(-0.72, 0.72) * s, c + Vector2(0.24, -0.24) * s, _outline_col(), ow * 2.4, true)
	draw_line(c + Vector2(-0.70, 0.70) * s, c + Vector2(0.24, -0.24) * s, _tone(COL_STEEL_MID), ow * 1.3, true)
	# Curved grappling claw arc
	draw_arc(c + Vector2(0.22, -0.22) * s, s * 0.54, -2.55, 0.85, 14, _outline_col(), ow * 2.3, true)
	draw_arc(c + Vector2(0.22, -0.22) * s, s * 0.54, -2.55, 0.85, 14, hook_col, ow * 1.3, true)
	# Barbed tip + eyelet ring
	var tip := PackedVector2Array([
		c + Vector2(0.74, -0.68) * s,
		c + Vector2(0.46, -0.78) * s,
		c + Vector2(0.62, -0.44) * s,
	])
	_stroke_poly(tip, _tone(COL_HIGHLIGHT), ow * 0.8)
	draw_circle(c + Vector2(-0.66, 0.66) * s, maxf(1.6, s * 0.20), _tone(COL_BRASS))


func _draw_path(c: Vector2, s: float, ow: float) -> void:
	var arc_col: Color = _tone(COL_VIOLET)
	draw_arc(c, s * 0.78, 0.0, TAU, 20, _outline_col(), ow * 1.6, true)
	draw_arc(c, s * 0.78, 0.0, TAU, 20, Color(arc_col.r, arc_col.g, arc_col.b, arc_col.a * 0.82), ow * 0.9, true)
	var star := PackedVector2Array([
		c + Vector2(0.0, -0.92) * s,
		c + Vector2(0.26, -0.26) * s,
		c + Vector2(0.92, 0.0) * s,
		c + Vector2(0.26, 0.26) * s,
		c + Vector2(0.0, 0.92) * s,
		c + Vector2(-0.26, 0.26) * s,
		c + Vector2(-0.92, 0.0) * s,
		c + Vector2(-0.26, -0.26) * s,
	])
	_stroke_poly(star, arc_col, ow)
	draw_circle(c, maxf(1.5, s * 0.22), _tone(COL_HIGHLIGHT))


func _draw_spy(c: Vector2, s: float, ow: float) -> void:
	# Stepped brass telescoping spyglass
	draw_line(c + Vector2(-0.76, 0.56) * s, c + Vector2(0.56, -0.44) * s, _outline_col(), ow * 3.4, true)
	draw_line(c + Vector2(-0.74, 0.54) * s, c + Vector2(0.54, -0.42) * s, _tone(COL_BRASS_DARK), ow * 2.2, true)
	draw_line(c + Vector2(-0.18, 0.12) * s, c + Vector2(0.54, -0.42) * s, _tone(COL_BRASS), ow * 2.5, true)
	draw_line(c + Vector2(-0.14, 0.02) * s, c + Vector2(0.42, -0.40) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.65), true)
	# Cyan glass objective lens
	var lens_c: Vector2 = c + Vector2(0.62, -0.48) * s
	draw_circle(lens_c, maxf(2.4, s * 0.34), _outline_col())
	draw_circle(lens_c, maxf(1.8, s * 0.26), _tone(COL_CYAN))
	draw_circle(lens_c + Vector2(-0.08, -0.08) * s, maxf(0.8, s * 0.10), _tone(COL_HIGHLIGHT))


func _draw_torch(c: Vector2, s: float, ow: float) -> void:
	# Wooden handle
	var handle := PackedVector2Array([
		c + Vector2(-0.18, 0.08) * s,
		c + Vector2(0.18, 0.08) * s,
		c + Vector2(0.12, 0.90) * s,
		c + Vector2(-0.12, 0.90) * s,
	])
	_stroke_poly(handle, _tone(COL_WOOD), ow)
	# Brass sconce collar
	draw_line(c + Vector2(-0.34, 0.06) * s, c + Vector2(0.34, 0.06) * s, _tone(COL_BRASS), ow * 1.6, true)
	# Layered flame
	var flame := PackedVector2Array([
		c + Vector2(0.0, -0.92) * s,
		c + Vector2(0.42, -0.34) * s,
		c + Vector2(0.28, 0.04) * s,
		c + Vector2(-0.28, 0.04) * s,
		c + Vector2(-0.42, -0.34) * s,
	])
	_stroke_poly(flame, _tone(COL_AMBER), ow)
	var inner := PackedVector2Array([
		c + Vector2(0.0, -0.62) * s,
		c + Vector2(0.18, -0.20) * s,
		c + Vector2(0.0, 0.0) * s,
		c + Vector2(-0.18, -0.20) * s,
	])
	draw_colored_polygon(inner, _tone(COL_HIGHLIGHT))


func _draw_potion(c: Vector2, s: float, ow: float) -> void:
	# Flask neck & cork
	var neck := PackedVector2Array([
		c + Vector2(-0.22, -0.82) * s,
		c + Vector2(0.22, -0.82) * s,
		c + Vector2(0.20, -0.36) * s,
		c + Vector2(-0.20, -0.36) * s,
	])
	_stroke_poly(neck, _tone(COL_BRASS), ow)
	# Rounded glass body
	var body_c: Vector2 = c + Vector2(0.0, 0.24) * s
	var rad: float = s * 0.64
	draw_circle(body_c, rad + ow * 0.5, _outline_col())
	draw_circle(body_c, rad, _tone(Color(0.16, 0.22, 0.30, 0.92)))
	# Glowing elixir liquid
	draw_circle(body_c + Vector2(0.0, 0.08) * s, rad * 0.78, _tone(COL_EMERALD))
	draw_circle(body_c + Vector2(-0.24, -0.18) * s, maxf(1.2, s * 0.14), _tone(COL_HIGHLIGHT))


func _draw_shield(c: Vector2, s: float, ow: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-0.74, -0.78) * s,
		c + Vector2(0.74, -0.78) * s,
		c + Vector2(0.70, 0.12) * s,
		c + Vector2(0.0, 0.90) * s,
		c + Vector2(-0.70, 0.12) * s,
	])
	_stroke_poly(pts, _tone(COL_STEEL_MID), ow)
	var inner := PackedVector2Array([
		c + Vector2(-0.52, -0.56) * s,
		c + Vector2(0.52, -0.56) * s,
		c + Vector2(0.48, 0.06) * s,
		c + Vector2(0.0, 0.62) * s,
		c + Vector2(-0.48, 0.06) * s,
	])
	draw_colored_polygon(inner, _tone(COL_STEEL))
	draw_line(c + Vector2(0.0, -0.54) * s, c + Vector2(0.0, 0.56) * s, _tone(COL_BRASS), ow * 1.1, true)
	draw_line(c + Vector2(-0.44, -0.34) * s, c + Vector2(0.44, -0.34) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.75), true)


func _draw_armor(c: Vector2, s: float, ow: float) -> void:
	var cuirass := PackedVector2Array([
		c + Vector2(-0.84, -0.56) * s,
		c + Vector2(-0.32, -0.78) * s,
		c + Vector2(0.0, -0.52) * s,
		c + Vector2(0.32, -0.78) * s,
		c + Vector2(0.84, -0.56) * s,
		c + Vector2(0.54, 0.16) * s,
		c + Vector2(0.46, 0.84) * s,
		c + Vector2(-0.46, 0.84) * s,
		c + Vector2(-0.54, 0.16) * s,
	])
	_stroke_poly(cuirass, _tone(COL_STEEL), ow)
	draw_line(c + Vector2(0.0, -0.44) * s, c + Vector2(0.0, 0.74) * s, _tone(COL_BRASS), ow * 1.1, true)
	draw_line(c + Vector2(-0.44, -0.34) * s, c + Vector2(-0.24, 0.24) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.75), true)


func _draw_oxygen(c: Vector2, s: float, ow: float) -> void:
	var main_c: Vector2 = c + Vector2(-0.14, 0.10) * s
	var main_r: float = s * 0.62
	draw_circle(main_c, main_r, _tone(Color(0.24, 0.78, 0.98, 0.56)))
	draw_arc(main_c, main_r, 0.0, TAU, 18, _tone(Color("#A8F2FF")), ow * 1.1, true)
	draw_circle(main_c + Vector2(-0.22, -0.22) * s, maxf(1.2, s * 0.14), _tone(COL_HIGHLIGHT))
	var sub_c: Vector2 = c + Vector2(0.54, -0.46) * s
	var sub_r: float = s * 0.28
	draw_circle(sub_c, sub_r, _tone(Color(0.24, 0.78, 0.98, 0.50)))
	draw_arc(sub_c, sub_r, 0.0, TAU, 12, _tone(Color("#A8F2FF")), maxf(1.0, ow * 0.85), true)


func _draw_heart(c: Vector2, s: float, ow: float) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0.0, 0.84) * s,
		c + Vector2(-0.84, 0.04) * s,
		c + Vector2(-0.80, -0.48) * s,
		c + Vector2(-0.40, -0.78) * s,
		c + Vector2(0.0, -0.36) * s,
		c + Vector2(0.40, -0.78) * s,
		c + Vector2(0.80, -0.48) * s,
		c + Vector2(0.84, 0.04) * s,
	])
	_stroke_poly(pts, _tone(COL_CRIMSON), ow)
	draw_circle(c + Vector2(-0.34, -0.34) * s, maxf(1.2, s * 0.16), _tone(COL_HIGHLIGHT))


func _draw_hunger(c: Vector2, s: float, ow: float) -> void:
	# Bone handle
	draw_line(c + Vector2(0.16, 0.16) * s, c + Vector2(0.70, 0.70) * s, _outline_col(), ow * 2.4, true)
	draw_line(c + Vector2(0.16, 0.16) * s, c + Vector2(0.68, 0.68) * s, _tone(Color("#EFE8D8")), ow * 1.3, true)
	draw_circle(c + Vector2(0.76, 0.64) * s, maxf(1.3, s * 0.16), _tone(Color("#EFE8D8")))
	draw_circle(c + Vector2(0.64, 0.76) * s, maxf(1.3, s * 0.16), _tone(Color("#EFE8D8")))
	# Roasted haunch
	var meat := PackedVector2Array([
		c + Vector2(-0.74, -0.22) * s,
		c + Vector2(-0.32, -0.76) * s,
		c + Vector2(0.30, -0.52) * s,
		c + Vector2(0.38, 0.18) * s,
		c + Vector2(-0.18, 0.42) * s,
		c + Vector2(-0.68, 0.24) * s,
	])
	_stroke_poly(meat, _tone(COL_AMBER), ow)
	draw_circle(c + Vector2(-0.26, -0.28) * s, maxf(1.2, s * 0.16), _tone(COL_HIGHLIGHT))


func _draw_xp(c: Vector2, s: float, ow: float) -> void:
	var gem := PackedVector2Array([
		c + Vector2(0.0, -0.90) * s,
		c + Vector2(0.68, 0.0) * s,
		c + Vector2(0.0, 0.90) * s,
		c + Vector2(-0.68, 0.0) * s,
	])
	_stroke_poly(gem, _tone(COL_XP_GREEN), ow)
	var facet := PackedVector2Array([
		c + Vector2(0.0, -0.62) * s,
		c + Vector2(0.30, -0.06) * s,
		c + Vector2(0.0, 0.18) * s,
		c + Vector2(-0.30, -0.06) * s,
	])
	draw_colored_polygon(facet, _tone(Color("#D8FFCC")))


func _draw_gear(c: Vector2, s: float, ow: float) -> void:
	var gear_col: Color = _tone(COL_BRASS)
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(c + dir * (s * 0.56), c + dir * (s * 0.88), _outline_col(), ow * 2.4, true)
		draw_line(c + dir * (s * 0.56), c + dir * (s * 0.84), gear_col, ow * 1.4, true)
	draw_circle(c, s * 0.62, _outline_col())
	draw_circle(c, s * 0.54, gear_col)
	draw_circle(c, s * 0.24, _outline_col())
	draw_arc(c, s * 0.38, -2.4, -0.6, 8, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.75), true)


func _draw_forge(c: Vector2, s: float, ow: float) -> void:
	# Blacksmith anvil silhouette
	var anvil := PackedVector2Array([
		c + Vector2(-0.90, -0.26) * s,
		c + Vector2(-0.42, -0.44) * s,
		c + Vector2(0.80, -0.44) * s,
		c + Vector2(0.80, -0.06) * s,
		c + Vector2(0.36, 0.10) * s,
		c + Vector2(0.54, 0.72) * s,
		c + Vector2(-0.56, 0.72) * s,
		c + Vector2(-0.36, 0.10) * s,
	])
	_stroke_poly(anvil, _tone(Color("#5C6578")), ow)
	draw_line(c + Vector2(-0.38, -0.34) * s, c + Vector2(0.72, -0.34) * s, _tone(COL_STEEL), maxf(1.2, ow * 0.9), true)
	# Warm forge spark above anvil
	draw_circle(c + Vector2(0.10, -0.74) * s, maxf(1.4, s * 0.16), _tone(COL_AMBER))


func _draw_meal(c: Vector2, s: float, ow: float) -> void:
	# Ceramic bowl
	var bowl := PackedVector2Array([
		c + Vector2(-0.82, 0.04) * s,
		c + Vector2(0.82, 0.04) * s,
		c + Vector2(0.56, 0.68) * s,
		c + Vector2(-0.56, 0.68) * s,
	])
	_stroke_poly(bowl, _tone(COL_BRASS_DARK), ow)
	# Warm golden broth top rim
	draw_line(c + Vector2(-0.74, 0.04) * s, c + Vector2(0.74, 0.04) * s, _tone(COL_AMBER), ow * 1.6, true)
	# Two delicate rising steam wisps
	draw_line(c + Vector2(-0.26, -0.20) * s, c + Vector2(-0.18, -0.68) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.8), true)
	draw_line(c + Vector2(0.22, -0.22) * s, c + Vector2(0.30, -0.74) * s, _tone(COL_HIGHLIGHT), maxf(1.0, ow * 0.8), true)
