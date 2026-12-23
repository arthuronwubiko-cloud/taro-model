class_name MinimapWidget
extends Control

## JourneyMap-inspired compact top-right rotating stylized minimap widget.
## Displays terrain/biomes, player directional arrow, wild creatures (gold star
## for Shiny! variants), boats, workstations, custom waypoints, Last-Death marker,
## Der Dino Finder beacon, and Odyssey Sanctuary Ruins island marker.

signal waypoint_added(waypoint: Dictionary)
signal waypoint_removed(waypoint_id: String)
signal beacon_changed(beacon: Dictionary)

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const MAX_WAYPOINTS: int = 32
const DEFAULT_MAP_SIZE: float = 156.0
const ODYSSEY_ISLAND_DEFAULT_POS := Vector3(-165.0, 0.0, 155.0)
const WAYPOINT_COLOR_PRESETS: Dictionary = {
	"Gold": Color(0.96, 0.80, 0.28),
	"Cyan": Color(0.28, 0.92, 1.0),
	"Crimson": Color(0.96, 0.26, 0.30),
	"Emerald": Color(0.30, 0.92, 0.56),
	"Amethyst": Color(0.76, 0.44, 1.0),
	"Ivory": Color(0.94, 0.92, 0.86),
}

# Standard distinct colors per variant (shared across Minimap, Fullscreen [M] Map, and Creature Finder).
const COLOR_PLAYER := Color(1.0, 1.0, 1.0)
const COLOR_BOAT := Color(0.23, 0.51, 0.96) # Blue #3B82F6
const COLOR_NPC := Color(0.29, 0.87, 0.50) # Light Green #4ADE80
const COLOR_DEATH := Color(0.86, 0.15, 0.15) # Crimson Red #DC2626
const COLOR_CAVE := Color(0.65, 0.36, 0.16) # Brown
const COLOR_ODYSSEY := Color(0.94, 0.92, 0.86) # Ivory Marble

const SHINY_VARIANT_COLORS: Dictionary = {
	"Solar-Gilded": Color(0.98, 0.80, 0.08),
	"Abyssal-Prism": Color(0.93, 0.28, 0.60),
	"Astral-Flame": Color(0.98, 0.45, 0.09),
	"Frost-Crystal": Color(0.02, 0.71, 0.83),
}

const CREATURE_ROLE_COLORS: Dictionary = {
	"passive": Color(0.13, 0.77, 0.37), # Green #22C55E
	"hostile": Color(0.94, 0.27, 0.27), # Red #EF4444
	"boss": Color(0.66, 0.33, 0.97), # Purple #A855F7
	"tamed": Color(0.22, 0.74, 0.97), # Sky Blue #38BDF8
}

const WORKSTATION_COLORS: Dictionary = {
	"iron_forge": Color(0.92, 0.35, 0.05), # Dark Orange
	"masonry_wheel": Color(0.61, 0.64, 0.69), # Gray
	"alchemy_alembic": Color(0.52, 0.80, 0.09), # Lime
	"shipwright_bench": Color(0.23, 0.51, 0.96), # Blue
	"weaver_loom": Color(0.96, 0.45, 0.71), # Pink
	"runic_table": Color(0.39, 0.40, 0.95), # Indigo
	"upgrade_station": Color(0.92, 0.70, 0.03), # Yellow
	"creature_hatchery": Color(0.92, 0.70, 0.03), # Yellow
	"creature_nanny": Color(0.92, 0.70, 0.03), # Yellow
}

const ORE_COLORS: Dictionary = {
	"iron": Color(0.61, 0.64, 0.69), # Gray
	"spirit_crystal": Color(0.02, 0.71, 0.83), # Cyan
	"astral_geode": Color(0.66, 0.33, 0.97), # Purple
	"obsidian": Color(0.28, 0.33, 0.41), # Slate
	"sun_gold": Color(0.98, 0.80, 0.08), # Yellow
}

const FRUIT_COLORS: Dictionary = {
	"elemental": Color(0.98, 0.45, 0.09), # Orange
	"beast_form": Color(0.13, 0.77, 0.37), # Green
	"arcane": Color(0.66, 0.33, 0.97), # Purple
}

# Shared JourneyMap navigation state (accessible by HUDMapPanel and Der Dino Finder
# even when no HUDController instance is mounted in headless tests).
static var shared_waypoints: Array[Dictionary] = []
static var shared_last_death: Dictionary = {}
static var shared_finder_beacon: Dictionary = {}
static var _next_wp_id: int = 1

@export var rotate_with_player: bool = true
@export var zoom_meters_per_px: float = 2.0
@export var widget_size: float = DEFAULT_MAP_SIZE

var world_ref: WorldManager = null
var player_ref: Node3D = null
var teleport_system: TeleportSystem = null
var job_crafting_system: Node = null
var colorblind_mode: String = "off"

var _terrain_img: Image = null
var _terrain_tex: ImageTexture = null
var _last_sample_pos := Vector3(99999.0, 0.0, 99999.0)
var _last_sample_zoom: float = -1.0
var _sample_accum: float = 0.0
var _pulse_time: float = 0.0
var _title_lbl: Label = null
var _footer_lbl: Label = null


func _a11y_color(col: Color) -> Color:
	return UITheme.remap_color_for_accessibility(col, colorblind_mode)


func _init() -> void:
	custom_minimum_size = Vector2(DEFAULT_MAP_SIZE, DEFAULT_MAP_SIZE)
	size = Vector2(DEFAULT_MAP_SIZE, DEFAULT_MAP_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_img = Image.create(72, 72, false, Image.FORMAT_RGB8)
	_terrain_img.fill(Color(0.08, 0.10, 0.14))
	_terrain_tex = ImageTexture.create_from_image(_terrain_img)


func _ready() -> void:
	_build_chrome_labels()


func _build_chrome_labels() -> void:
	if _title_lbl != null:
		return
	_title_lbl = Label.new()
	_title_lbl.text = "MAP [M]"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_lbl.offset_top = 4.0
	_title_lbl.add_theme_font_size_override("font_size", 10)
	_title_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_lbl)

	_footer_lbl = Label.new()
	_footer_lbl.text = "0, 0"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_footer_lbl.offset_top = -18.0
	_footer_lbl.offset_bottom = -2.0
	_footer_lbl.add_theme_font_size_override("font_size", 10)
	_footer_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_footer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_footer_lbl)


func bind_context(wld: WorldManager, ply: Node3D, tp_sys: TeleportSystem = null, jobs_sys: Node = null) -> void:
	world_ref = wld
	player_ref = ply
	teleport_system = tp_sys
	job_crafting_system = jobs_sys
	_last_sample_pos = Vector3(99999.0, 0.0, 99999.0)


func cycle_zoom() -> float:
	if is_equal_approx(zoom_meters_per_px, 2.0):
		zoom_meters_per_px = 1.0
	elif is_equal_approx(zoom_meters_per_px, 1.0):
		zoom_meters_per_px = 4.0
	else:
		zoom_meters_per_px = 2.0
	_last_sample_zoom = -1.0
	return zoom_meters_per_px


func toggle_rotation_mode() -> bool:
	rotate_with_player = not rotate_with_player
	queue_redraw()
	return rotate_with_player


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	_sample_accum += delta
	if _sample_accum >= 0.25 and world_ref != null and player_ref != null and is_instance_valid(player_ref):
		_sample_accum = 0.0
		var ppos: Vector3 = player_ref.global_position if player_ref.is_inside_tree() else player_ref.position
		if ppos.distance_to(_last_sample_pos) >= 4.0 or not is_equal_approx(zoom_meters_per_px, _last_sample_zoom):
			_refresh_terrain_slice(ppos)
		if _footer_lbl != null:
			var pc: Vector2i = world_ref.world_to_chunk(ppos)
			var half_m: int = roundi(float(_terrain_img.get_width()) * 0.5 * zoom_meters_per_px)
			var in_cave: bool = world_ref.has_method("is_position_in_cave") and bool(world_ref.call("is_position_in_cave", ppos))
			_footer_lbl.text = ("%s%d,%d · ±%dm" % ["Cave · " if in_cave else "", pc.x, pc.y, half_m])
	queue_redraw()


func _refresh_terrain_slice(center_pos: Vector3) -> void:
	if world_ref == null or _terrain_img == null:
		return
	_last_sample_pos = center_pos
	_last_sample_zoom = zoom_meters_per_px
	var w: int = _terrain_img.get_width()
	var h: int = _terrain_img.get_height()
	var half_x: float = float(w - 1) * 0.5
	var half_y: float = float(h - 1) * 0.5
	for py: int in range(h):
		var wz: float = center_pos.z + (float(py) - half_y) * zoom_meters_per_px
		for px: int in range(w):
			var wx: float = center_pos.x + (float(px) - half_x) * zoom_meters_per_px
			var th: float = world_ref.get_terrain_height(wx, wz)
			var col: Color
			if th < -1.8:
				var depth_t: float = clampf((-1.8 - th) / 14.0, 0.0, 1.0)
				col = Color(0.14, 0.42, 0.58).lerp(Color(0.06, 0.18, 0.34), depth_t)
			elif world_ref.get_river_factor(wx, wz) > 0.48:
				col = Color(0.16, 0.48, 0.70)
			else:
				col = world_ref._biome_base_color(world_ref.get_biome_at(wx, wz))
				if absf(fposmod(th, 8.0)) < 0.45:
					col = col.darkened(0.12)
			_terrain_img.set_pixel(px, py, col)
	if _terrain_tex != null:
		_terrain_tex.update(_terrain_img)


# --- Waypoint, Last-Death, and Der Dino Finder Beacon API ---

static func reset_shared_state() -> void:
	shared_waypoints.clear()
	shared_last_death.clear()
	shared_finder_beacon.clear()
	_next_wp_id = 1


static func resolve_color_preset(color_name: String) -> Color:
	if WAYPOINT_COLOR_PRESETS.has(color_name):
		return WAYPOINT_COLOR_PRESETS[color_name] as Color
	return Color(0.96, 0.80, 0.28)


static func resolve_shiny_color(shiny_variant: String) -> Color:
	if SHINY_VARIANT_COLORS.has(shiny_variant):
		return SHINY_VARIANT_COLORS[shiny_variant] as Color
	return SHINY_VARIANT_COLORS["Solar-Gilded"] as Color


static func resolve_creature_color(role_or_flags: String, is_shiny: bool = false, shiny_variant: String = "") -> Color:
	if is_shiny:
		return resolve_shiny_color(shiny_variant)
	var key: String = role_or_flags.to_lower().strip_edges()
	if CREATURE_ROLE_COLORS.has(key):
		return CREATURE_ROLE_COLORS[key] as Color
	return CREATURE_ROLE_COLORS["hostile"] as Color


static func resolve_workstation_color(station_id: String) -> Color:
	var key: String = station_id.to_lower().strip_edges()
	if WORKSTATION_COLORS.has(key):
		return WORKSTATION_COLORS[key] as Color
	return WORKSTATION_COLORS["upgrade_station"] as Color


static func resolve_ore_color(ore_type: String) -> Color:
	var key: String = ore_type.to_lower().strip_edges()
	if ORE_COLORS.has(key):
		return ORE_COLORS[key] as Color
	return ORE_COLORS["iron"] as Color


static func resolve_fruit_color(category: String) -> Color:
	var key: String = category.to_lower().strip_edges()
	if FRUIT_COLORS.has(key):
		return FRUIT_COLORS[key] as Color
	return FRUIT_COLORS["arcane"] as Color


static func add_waypoint(wp_name: String, world_pos: Vector3, color_col: Color = Color(0.96, 0.80, 0.28), kind: String = "custom") -> Dictionary:
	var clean_name: String = wp_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Waypoint %d" % _next_wp_id
	if clean_name.length() > 36:
		clean_name = clean_name.substr(0, 36)
	var wid: String = "wp_%d" % _next_wp_id
	_next_wp_id += 1
	var entry: Dictionary = {
		"id": wid,
		"name": clean_name,
		"pos": world_pos,
		"color": color_col,
		"kind": kind,
	}
	shared_waypoints.append(entry)
	if shared_waypoints.size() > MAX_WAYPOINTS:
		shared_waypoints.pop_front()
	return entry


static func remove_waypoint(wp_id: String) -> bool:
	for i: int in range(shared_waypoints.size() - 1, -1, -1):
		var wd: Dictionary = shared_waypoints[i] as Dictionary
		if String(wd.get("id", "")) == wp_id:
			shared_waypoints.remove_at(i)
			if String(shared_finder_beacon.get("waypoint_id", "")) == wp_id:
				shared_finder_beacon.clear()
			return true
	return false


static func get_waypoints() -> Array[Dictionary]:
	return shared_waypoints


static func set_last_death_waypoint(world_pos: Vector3, region_name: String = "") -> Dictionary:
	shared_last_death = {
		"id": "last_death",
		"name": "Last Death (%s)" % (region_name if not region_name.is_empty() else "Unknown"),
		"pos": world_pos,
		"color": Color(0.96, 0.22, 0.24),
		"kind": "death",
	}
	return shared_last_death


static func get_last_death_waypoint() -> Dictionary:
	return shared_last_death


static func set_finder_beacon(world_pos: Vector3, label_text: String, is_shiny: bool = false, wp_id: String = "") -> Dictionary:
	shared_finder_beacon = {
		"pos": world_pos,
		"label": label_text.strip_edges() if not label_text.strip_edges().is_empty() else "Target",
		"is_shiny": is_shiny,
		"waypoint_id": wp_id,
		"color": Color(1.0, 0.86, 0.22) if is_shiny else Color(0.28, 0.94, 1.0),
	}
	return shared_finder_beacon


static func clear_finder_beacon() -> void:
	shared_finder_beacon.clear()


static func get_active_beacon() -> Dictionary:
	return shared_finder_beacon


static func compute_bearing_and_distance(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	var dx: float = to_pos.x - from_pos.x
	var dz: float = to_pos.z - from_pos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	var angle_rad: float = atan2(dx, -dz)
	var deg: float = fposmod(rad_to_deg(angle_rad), 360.0)
	var dirs: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var cardinal: String = dirs[int(round(deg / 45.0)) % 8]
	return {
		"distance": dist,
		"bearing_deg": deg,
		"cardinal": cardinal,
	}


static func resolve_odyssey_ruins_pos(wld: WorldManager) -> Vector3:
	if wld != null:
		for t_var in wld.towns:
			var t: Dictionary = t_var as Dictionary
			var nm: String = String(t.get("name", "")).to_lower()
			var tid: String = String(t.get("id", "")).to_lower()
			if nm.find("odyssey") >= 0 or tid.find("odyssey") >= 0 or nm.find("sanctuary") >= 0:
				return t.get("pos", ODYSSEY_ISLAND_DEFAULT_POS) as Vector3
		for s_var in wld.pathway_shrines:
			var s: Dictionary = s_var as Dictionary
			var snm: String = String(s.get("label", s.get("name", ""))).to_lower()
			if snm.find("odyssey") >= 0 or snm.find("sanctuary") >= 0:
				return s.get("pos", ODYSSEY_ISLAND_DEFAULT_POS) as Vector3
	return ODYSSEY_ISLAND_DEFAULT_POS


static func project_world_to_minimap(
	world_pos: Vector3,
	center_pos: Vector3,
	heading_rad: float,
	radius_px: float,
	world_radius_m: float,
	rotate_map: bool = true
) -> Dictionary:
	var dx: float = world_pos.x - center_pos.x
	var dz: float = world_pos.z - center_pos.z
	var rel := Vector2(dx, dz)
	if rotate_map:
		# Rotate opposite to player yaw so player forward points straight UP on minimap.
		rel = rel.rotated(-heading_rad)
	var scaled: Vector2 = (rel / maxf(world_radius_m, 1.0)) * radius_px
	var clamped: bool = scaled.length() > radius_px
	if clamped:
		scaled = scaled.normalized() * radius_px
	return {
		"offset": scaled,
		"clamped": clamped,
	}


static func to_save_dict() -> Dictionary:
	var wp_arr: Array[Dictionary] = []
	for w in shared_waypoints:
		var p: Vector3 = w.get("pos", Vector3.ZERO) as Vector3
		var c: Color = w.get("color", Color.GOLD) as Color
		wp_arr.append({
			"id": String(w.get("id", "")),
			"name": String(w.get("name", "")),
			"pos": [p.x, p.y, p.z],
			"color": [c.r, c.g, c.b, c.a],
			"kind": String(w.get("kind", "custom")),
		})
	var death_out: Dictionary = {}
	if not shared_last_death.is_empty():
		var dp: Vector3 = shared_last_death.get("pos", Vector3.ZERO) as Vector3
		death_out = {
			"name": String(shared_last_death.get("name", "Last Death")),
			"pos": [dp.x, dp.y, dp.z],
		}
	return {
		"waypoints": wp_arr,
		"last_death": death_out,
		"next_id": _next_wp_id,
	}


static func from_save_dict(data: Dictionary) -> void:
	shared_waypoints.clear()
	shared_last_death.clear()
	_next_wp_id = maxi(1, int(data.get("next_id", 1)))
	var wp_arr: Array = data.get("waypoints", []) as Array
	for item_var in wp_arr:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var pa: Array = item.get("pos", []) as Array
		var ca: Array = item.get("color", [0.96, 0.80, 0.28, 1.0]) as Array
		if pa.size() != 3:
			continue
		var col := Color(
			float(ca[0]) if ca.size() > 0 else 0.96,
			float(ca[1]) if ca.size() > 1 else 0.80,
			float(ca[2]) if ca.size() > 2 else 0.28,
			float(ca[3]) if ca.size() > 3 else 1.0
		)
		shared_waypoints.append({
			"id": String(item.get("id", "wp_%d" % _next_wp_id)),
			"name": String(item.get("name", "Waypoint")),
			"pos": Vector3(float(pa[0]), float(pa[1]), float(pa[2])),
			"color": col,
			"kind": String(item.get("kind", "custom")),
		})
	var death_raw: Dictionary = data.get("last_death", {}) as Dictionary
	var dpa: Array = death_raw.get("pos", []) as Array
	if dpa.size() == 3:
		shared_last_death = {
			"id": "last_death",
			"name": String(death_raw.get("name", "Last Death")),
			"pos": Vector3(float(dpa[0]), float(dpa[1]), float(dpa[2])),
			"color": Color(0.96, 0.22, 0.24),
			"kind": "death",
		}


# --- Vector / Stylized Canvas Rendering ---

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 12.0
	if r <= 8.0:
		return
	var map_world_r: float = float(_terrain_img.get_width()) * 0.5 * zoom_meters_per_px
	var ppos := Vector3.ZERO
	var heading: float = 0.0
	if player_ref != null and is_instance_valid(player_ref):
		ppos = player_ref.global_position if player_ref.is_inside_tree() else player_ref.position
		var fwd3: Vector3 = -player_ref.transform.basis.z
		heading = atan2(fwd3.x, -fwd3.z)

	# Obsidian backdrop circle & clipped rotated terrain texture
	draw_circle(c, r + 4.0, Color(0.06, 0.07, 0.10, 0.92))
	var in_proving_grounds: bool = ppos.distance_to(TutorialProvingGrounds.ISOLATED_ORIGIN) < 160.0
	if in_proving_grounds:
		_draw_proving_grounds_schematic(c, r, ppos, heading, map_world_r)
	elif _terrain_tex != null:
		draw_set_transform(c, -heading if rotate_with_player else 0.0, Vector2.ONE)
		draw_texture_rect(_terrain_tex, Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0)), false, Color(1, 1, 1, 0.94))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Brass ornate ring border
	draw_arc(c, r, 0.0, TAU, 48, UITheme.COLOR_BRASS, 2.2, true)
	draw_arc(c, r + 3.0, 0.0, TAU, 48, Color(0.28, 0.22, 0.12, 0.85), 1.5, true)

	# Rotating N/E/S/W compass ticks
	var cardinals: Array[Dictionary] = [
		{"l": "N", "a": 0.0, "col": Color(0.98, 0.36, 0.32)},
		{"l": "E", "a": PI * 0.5, "col": UITheme.COLOR_TEXT_SECONDARY},
		{"l": "S", "a": PI, "col": UITheme.COLOR_TEXT_SECONDARY},
		{"l": "W", "a": -PI * 0.5, "col": UITheme.COLOR_TEXT_SECONDARY},
	]
	var font: Font = ThemeDB.fallback_font
	for cd in cardinals:
		var ang: float = float(cd["a"]) - (heading if rotate_with_player else 0.0) - PI * 0.5
		var tp: Vector2 = c + Vector2(cos(ang), sin(ang)) * (r - 8.0)
		draw_string(font, tp + Vector2(-4.0, 4.0), String(cd["l"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, cd["col"] as Color)

	# World markers: Odyssey Ruins, Towns, Waygates, Boats, Workstations, Creatures
	var od_pos: Vector3 = resolve_odyssey_ruins_pos(world_ref)
	var od_proj: Dictionary = project_world_to_minimap(od_pos, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
	if not bool(od_proj["clamped"]):
		_draw_diamond(c + (od_proj["offset"] as Vector2), 4.5, Color(0.94, 0.92, 0.86))

	if world_ref != null:
		for t_var in world_ref.towns:
			var t: Dictionary = t_var as Dictionary
			var pr: Dictionary = project_world_to_minimap(t.get("pos", Vector3.ZERO) as Vector3, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
			if not bool(pr["clamped"]):
				draw_circle(c + (pr["offset"] as Vector2), 3.2, Color(1.0, 0.84, 0.24))
		for n_var in world_ref.npcs:
			var nd: Dictionary = n_var as Dictionary
			var pr_n: Dictionary = project_world_to_minimap(nd.get("pos", Vector3.ZERO) as Vector3, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
			if not bool(pr_n["clamped"]):
				draw_circle(c + (pr_n["offset"] as Vector2), 2.2, _a11y_color(COLOR_NPC))
		if world_ref.has_method("get_natural_caves"):
			for cv_var in world_ref.call("get_natural_caves") as Array:
				var cv: Dictionary = cv_var as Dictionary
				var cpos: Vector3 = cv.get("position", cv.get("pos", Vector3.ZERO)) as Vector3
				var pr_c: Dictionary = project_world_to_minimap(cpos, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
				if not bool(pr_c["clamped"]):
					var cpt: Vector2 = c + (pr_c["offset"] as Vector2)
					draw_circle(cpt, 4.0, _a11y_color(COLOR_CAVE))
					draw_arc(cpt, 4.0, 0.0, TAU, 10, Color(0.24, 0.14, 0.06), 1.2, true)
		if world_ref.has_method("get_boats"):
			for b_var in world_ref.call("get_boats") as Array:
				if b_var is Node3D and is_instance_valid(b_var):
					var bn := b_var as Node3D
					var bp: Vector3 = bn.global_position if bn.is_inside_tree() else bn.position
					var pr_b: Dictionary = project_world_to_minimap(bp, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
					if not bool(pr_b["clamped"]):
						_draw_diamond(c + (pr_b["offset"] as Vector2), 3.8, _a11y_color(COLOR_BOAT))

	if job_crafting_system != null and job_crafting_system.has_method("get_workstations"):
		for ws_var in job_crafting_system.call("get_workstations") as Array:
			var ws: Dictionary = ws_var as Dictionary
			var wp_pos: Vector3 = ws.get("pos", Vector3.ZERO) as Vector3
			var sid: String = String(ws.get("station_id", ws.get("id", "")))
			var pr_w: Dictionary = project_world_to_minimap(wp_pos, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
			if not bool(pr_w["clamped"]):
				var pt: Vector2 = c + (pr_w["offset"] as Vector2)
				draw_rect(Rect2(pt - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), _a11y_color(resolve_workstation_color(sid)))

	if is_inside_tree() and get_tree() != null:
		for e_node in get_tree().get_nodes_in_group("enemies"):
			if e_node is Node3D and is_instance_valid(e_node):
				var en := e_node as Node3D
				var pr_e: Dictionary = project_world_to_minimap(en.global_position, ppos, heading, r - 4.0, map_world_r, rotate_with_player)
				if not bool(pr_e["clamped"]):
					var pt_e: Vector2 = c + (pr_e["offset"] as Vector2)
					var shiny: bool = bool(en.get("is_shiny")) if en.get("is_shiny") != null else false
					var sv: String = String(en.get("shiny_variant")) if en.get("shiny_variant") != null else ""
					var is_boss: bool = bool(en.get("is_boss")) if en.get("is_boss") != null else false
					var is_tamed: bool = bool(en.get("is_tamed")) if en.get("is_tamed") != null else false
					var is_passive: bool = bool(en.get("is_passive")) if en.get("is_passive") != null else false
					var role: String = "boss" if is_boss else ("tamed" if is_tamed else ("passive" if is_passive else "hostile"))
					var ecol: Color = _a11y_color(resolve_creature_color(role, shiny, sv))
					if shiny:
						_draw_star(pt_e, 5.4, ecol)
					elif is_boss:
						_draw_diamond(pt_e, 4.4, ecol)
					else:
						draw_circle(pt_e, 2.5, ecol)

	# Custom waypoints
	for wp in shared_waypoints:
		var pr_wp: Dictionary = project_world_to_minimap(wp.get("pos", Vector3.ZERO) as Vector3, ppos, heading, r - 3.0, map_world_r, rotate_with_player)
		_draw_diamond(c + (pr_wp["offset"] as Vector2), 3.8 if bool(pr_wp["clamped"]) else 4.2, _a11y_color(wp.get("color", Color.GOLD) as Color))

	# Auto Last-Death marker (crimson X)
	if not shared_last_death.is_empty():
		var pr_d: Dictionary = project_world_to_minimap(shared_last_death.get("pos", Vector3.ZERO) as Vector3, ppos, heading, r - 3.0, map_world_r, rotate_with_player)
		var pd: Vector2 = c + (pr_d["offset"] as Vector2)
		var dcol: Color = _a11y_color(Color(0.98, 0.22, 0.22))
		draw_line(pd + Vector2(-4, -4), pd + Vector2(4, 4), dcol, 2.0)
		draw_line(pd + Vector2(-4, 4), pd + Vector2(4, -4), dcol, 2.0)

	# Active Der Dino Finder / Waypoint beacon (pulsing ring)
	if not shared_finder_beacon.is_empty():
		var pr_bc: Dictionary = project_world_to_minimap(shared_finder_beacon.get("pos", Vector3.ZERO) as Vector3, ppos, heading, r - 3.0, map_world_r, rotate_with_player)
		var pbc: Vector2 = c + (pr_bc["offset"] as Vector2)
		var bcol: Color = _a11y_color(shared_finder_beacon.get("color", Color(0.28, 0.94, 1.0)) as Color)
		var pulse_r: float = 5.5 + sin(_pulse_time * 5.0) * 2.5
		draw_arc(pbc, pulse_r, 0.0, TAU, 16, bcol, 1.8, true)
		_draw_star(pbc, 4.6, bcol) if bool(shared_finder_beacon.get("is_shiny", false)) else _draw_diamond(pbc, 4.0, bcol)

	# Player directional arrow at center (points UP when rotate_with_player=true)
	var arrow_rot: float = 0.0 if rotate_with_player else heading
	var tip: Vector2 = c + Vector2(0.0, -7.0).rotated(arrow_rot)
	var left: Vector2 = c + Vector2(-4.5, 5.0).rotated(arrow_rot)
	var right: Vector2 = c + Vector2(4.5, 5.0).rotated(arrow_rot)
	draw_colored_polygon(PackedVector2Array([tip, right, left]), Color(1.0, 0.96, 0.86))
	draw_polyline(PackedVector2Array([tip, right, left, tip]), Color(0.10, 0.08, 0.06), 1.2, true)


func _draw_diamond(center: Vector2, half_sz: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -half_sz),
		center + Vector2(half_sz, 0.0),
		center + Vector2(0.0, half_sz),
		center + Vector2(-half_sz, 0.0),
	]), col)


func _draw_star(center: Vector2, outer_r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var inner_r: float = outer_r * 0.45
	for i: int in range(10):
		var a: float = -PI * 0.5 + float(i) * (TAU / 10.0)
		var rad: float = outer_r if i % 2 == 0 else inner_r
		pts.append(center + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, col)


func _draw_proving_grounds_schematic(c: Vector2, r: float, ppos: Vector3, heading: float, map_world_r: float) -> void:
	# Stylized arena blueprint when inside the sky-island Proving Grounds (instead of uniform ocean blue).
	draw_circle(c, r, Color(0.11, 0.14, 0.19, 0.96))
	var origin: Vector3 = TutorialProvingGrounds.ISOLATED_ORIGIN
	var arena_corners: Array[Vector3] = [
		origin + Vector3(-16.0, 0.0, 12.0),
		origin + Vector3(16.0, 0.0, 12.0),
		origin + Vector3(16.0, 0.0, -78.0),
		origin + Vector3(-16.0, 0.0, -78.0),
	]
	var poly := PackedVector2Array()
	for corner: Vector3 in arena_corners:
		var pr: Dictionary = project_world_to_minimap(corner, ppos, heading, r - 6.0, map_world_r, rotate_with_player)
		poly.append(c + (pr["offset"] as Vector2))
	if poly.size() == 4:
		draw_colored_polygon(poly, Color(0.24, 0.27, 0.31, 0.88))
		for i in range(4):
			draw_line(poly[i], poly[(i + 1) % 4], UITheme.COLOR_BRASS, 1.5, true)
	# Barrier gate bands
	for gz: float in [-8.0, -24.0, -40.0, -56.0, -72.0]:
		var p_l: Dictionary = project_world_to_minimap(origin + Vector3(-14.0, 0.0, gz), ppos, heading, r - 6.0, map_world_r, rotate_with_player)
		var p_r: Dictionary = project_world_to_minimap(origin + Vector3(14.0, 0.0, gz), ppos, heading, r - 6.0, map_world_r, rotate_with_player)
		draw_line(c + (p_l["offset"] as Vector2), c + (p_r["offset"] as Vector2), Color(0.32, 0.82, 0.96, 0.65), 1.6, true)
	# Training dummy marker
	var d_pr: Dictionary = project_world_to_minimap(origin + Vector3(0.0, 0.0, -39.0), ppos, heading, r - 6.0, map_world_r, rotate_with_player)
	if not bool(d_pr["clamped"]):
		draw_circle(c + (d_pr["offset"] as Vector2), 3.6, Color(0.95, 0.52, 0.22))
