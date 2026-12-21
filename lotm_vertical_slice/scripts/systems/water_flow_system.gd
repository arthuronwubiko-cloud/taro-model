class_name WaterFlowSystem
extends Node

## Multi-Fluid Cellular Automaton & Infinite Water Source System.
##
## Supports 6 physical fluids on a 3D voxel grid (cell_size = 2.0m, Vector3i(gx, gy, gz)):
##   1. water         (max_spread = 7, temp = 18C,   flow_speed = 1.00, infinite_regen = true)
##   2. lava          (max_spread = 3, temp = 1050C, flow_speed = 0.35, damage_per_sec = 18.0)
##   3. molten_metal  (max_spread = 3, temp = 1200C, flow_speed = 0.30, carries metal/alloy subtype)
##   4. cryo_coolant  (max_spread = 5, temp = -35C,  flow_speed = 0.85, super-cools machines/entities)
##   5. taros_oil     (max_spread = 4, temp = 24C,   flow_speed = 0.55, high-energy fuel)
##   6. steam         (max_spread = 5, temp = 130C,  flow_speed = 1.25, rises_upward = true)
##
## Fluid-to-fluid reactions on step_flow():
##   - water + lava SOURCE (level == 8)   -> solidifies into "obsidian" + emits "steam" above
##   - water + flowing lava (level < 8)   -> solidifies into "cobblestone" (or "basalt" if falling) + emits "steam" above
##   - water + cryo_coolant               -> freezes water into "packed_ice"
##
## Preserves 100% backwards compatibility with all legacy WaterFlowSystem APIs.

signal water_changed(cell: Vector3i, new_level: int, is_falling: bool)
signal fluid_changed(cell: Vector3i, fluid_type: String, new_level: int, is_falling: bool)
signal fluid_reaction_occurred(cell: Vector3i, reaction_block: String, fluid_a: String, fluid_b: String)
signal infinite_source_formed(cell: Vector3i)
signal flow_stepped(active_cell_count: int, source_count: int)

const CELL_SIZE: float = 2.0
const LEVEL_EMPTY: int = 0
const LEVEL_FLOW_MIN: int = 1
const LEVEL_FLOW_MAX: int = 7
const LEVEL_SOURCE: int = 8
const MAX_FLOW_DISTANCE: int = 7
const DEFAULT_FLOW_SPEED_MPS: float = 3.2
const STEP_INTERVAL_SEC: float = 0.25
const MAX_FALL_DEPTH_CELLS: int = 24
const MAX_RISE_HEIGHT_CELLS: int = 16
const DEFAULT_AMBIENT_TEMP_C: float = 20.0

const FLUID_TYPES: Dictionary = {
	"water": {
		"id": "water",
		"name": "Water",
		"max_spread": 7,
		"temp_c": 18.0,
		"flow_speed": 1.0,
		"infinite_regen": true,
		"damage_per_sec": 0.0,
		"rises_upward": false,
		"fuel_value": 0.0,
		"color": Color(0.14, 0.58, 0.86, 0.72),
	},
	"lava": {
		"id": "lava",
		"name": "Lava",
		"max_spread": 3,
		"temp_c": 1050.0,
		"flow_speed": 0.35,
		"infinite_regen": false,
		"damage_per_sec": 18.0,
		"rises_upward": false,
		"fuel_value": 1000.0,
		"color": Color(0.95, 0.32, 0.06, 0.94),
	},
	"molten_metal": {
		"id": "molten_metal",
		"name": "Molten Metal",
		"max_spread": 3,
		"temp_c": 1200.0,
		"flow_speed": 0.30,
		"infinite_regen": false,
		"damage_per_sec": 22.0,
		"rises_upward": false,
		"fuel_value": 0.0,
		"color": Color(0.98, 0.56, 0.14, 0.96),
	},
	"cryo_coolant": {
		"id": "cryo_coolant",
		"name": "Cryo Coolant",
		"max_spread": 5,
		"temp_c": -35.0,
		"flow_speed": 0.85,
		"infinite_regen": false,
		"damage_per_sec": 6.0,
		"rises_upward": false,
		"fuel_value": 0.0,
		"cooling_power": 28.0,
		"color": Color(0.42, 0.88, 0.98, 0.80),
	},
	"taros_oil": {
		"id": "taros_oil",
		"name": "Taros Oil",
		"max_spread": 4,
		"temp_c": 24.0,
		"flow_speed": 0.55,
		"infinite_regen": false,
		"damage_per_sec": 0.0,
		"rises_upward": false,
		"fuel_value": 1400.0,
		"color": Color(0.14, 0.12, 0.10, 0.92),
	},
	"steam": {
		"id": "steam",
		"name": "Steam",
		"max_spread": 5,
		"temp_c": 130.0,
		"flow_speed": 1.25,
		"infinite_regen": false,
		"damage_per_sec": 4.0,
		"rises_upward": true,
		"fuel_value": 0.0,
		"color": Color(0.88, 0.92, 0.95, 0.42),
	},
}

const ORTHOGONAL_DIRS: Array[Vector3i] = [
	Vector3i(1, 0, 0),
	Vector3i(-1, 0, 0),
	Vector3i(0, 0, 1),
	Vector3i(0, 0, -1),
]

const ALL_CARDINAL_DIRS: Array[Vector3i] = [
	Vector3i(1, 0, 0),
	Vector3i(-1, 0, 0),
	Vector3i(0, 0, 1),
	Vector3i(0, 0, -1),
	Vector3i(0, 1, 0),
	Vector3i(0, -1, 0),
]

## Keyed by Vector3i -> { "level": int, "falling": bool, "fluid_type": String, "subtype": String }
var _cells: Dictionary = {}
## Explicit solid overrides keyed by Vector3i -> bool
var _solid_blocks: Dictionary = {}
## Solid reaction blocks formed by fluid interactions, keyed by Vector3i -> String ("obsidian", "cobblestone", "basalt", "packed_ice")
var solid_reaction_blocks: Dictionary = {}
## Default ground surface level (cells with gy < _ground_y_default are solid)
var _ground_y_default: int = 0
## Optional terrain height provider: Callable(world_x: float, world_z: float) -> float
var _terrain_height_fn: Callable = Callable()

var _step_accum_sec: float = 0.0
var _step_count: int = 0
var _visual_root: Node3D = null
var _visual_materials: Dictionary = {}
var _visual_dirty: bool = true
var _foam_ripples: Array[Dictionary] = []
var _foam_anim_time: float = 0.0
var auto_simulate: bool = true


func _process(delta: float) -> void:
	if delta > 0.0 and _visual_root != null and is_instance_valid(_visual_root):
		update_water_visuals(delta)
	if not auto_simulate or _cells.is_empty():
		return
	tick(delta)


func tick(delta_sec: float) -> int:
	if delta_sec <= 0.0:
		return 0
	_step_accum_sec += delta_sec
	var steps_run: int = 0
	while _step_accum_sec >= STEP_INTERVAL_SEC:
		_step_accum_sec -= STEP_INTERVAL_SEC
		step_flow()
		steps_run += 1
	return steps_run


# ---------------------------------------------------------------------------
# Fluid Spec Helpers
# ---------------------------------------------------------------------------

func get_fluid_spec(fluid_type: String) -> Dictionary:
	var key: String = fluid_type.to_lower()
	if FLUID_TYPES.has(key):
		return FLUID_TYPES[key] as Dictionary
	return FLUID_TYPES["water"] as Dictionary


func is_supported_fluid(fluid_type: String) -> bool:
	return FLUID_TYPES.has(fluid_type.to_lower())


func get_fluid_max_spread(fluid_type: String) -> int:
	return int(get_fluid_spec(fluid_type).get("max_spread", MAX_FLOW_DISTANCE))


func get_fluid_min_flow_level(fluid_type: String) -> int:
	var spread: int = clampi(get_fluid_max_spread(fluid_type), 1, MAX_FLOW_DISTANCE)
	return maxi(LEVEL_FLOW_MIN, LEVEL_SOURCE - spread)


func fluid_rises_upward(fluid_type: String) -> bool:
	return bool(get_fluid_spec(fluid_type).get("rises_upward", false))


func fluid_has_infinite_regen(fluid_type: String) -> bool:
	return bool(get_fluid_spec(fluid_type).get("infinite_regen", false))


# ---------------------------------------------------------------------------
# Coordinate & Terrain Helpers
# ---------------------------------------------------------------------------

func world_to_cell(world_pos: Vector3) -> Vector3i:
	return Vector3i(
		floori(world_pos.x / CELL_SIZE),
		floori(world_pos.y / CELL_SIZE),
		floori(world_pos.z / CELL_SIZE)
	)


func cell_to_world_center(cell: Vector3i) -> Vector3:
	return Vector3(
		(float(cell.x) + 0.5) * CELL_SIZE,
		float(cell.y) * CELL_SIZE,
		(float(cell.z) + 0.5) * CELL_SIZE
	)


func set_default_ground_y(gy: int) -> void:
	_ground_y_default = gy


func set_terrain_height_provider(fn: Callable) -> void:
	_terrain_height_fn = fn


func set_solid(cell: Vector3i, solid: bool = true) -> void:
	_solid_blocks[cell] = solid
	if not solid:
		solid_reaction_blocks.erase(cell)
	if solid and _cells.has(cell):
		var old_type: String = get_fluid_type(cell)
		_cells.erase(cell)
		_visual_dirty = true
		water_changed.emit(cell, LEVEL_EMPTY, false)
		fluid_changed.emit(cell, old_type, LEVEL_EMPTY, false)


func clear_solid(cell: Vector3i) -> void:
	_solid_blocks.erase(cell)
	solid_reaction_blocks.erase(cell)


func is_solid(cell: Vector3i) -> bool:
	if _solid_blocks.has(cell):
		return bool(_solid_blocks[cell])
	if _terrain_height_fn.is_valid():
		var center: Vector3 = cell_to_world_center(cell)
		var h: float = float(_terrain_height_fn.call(center.x, center.z))
		var floor_gy: int = floori(h / CELL_SIZE)
		return cell.y < floor_gy
	return cell.y < _ground_y_default


func has_solid_support(cell: Vector3i) -> bool:
	return is_solid(cell + Vector3i(0, -1, 0))


# ---------------------------------------------------------------------------
# Multi-Fluid Placement, Querying & Bucket Interactions
# ---------------------------------------------------------------------------

func place_fluid_source(cell: Vector3i, fluid_type: String = "water", subtype: String = "") -> bool:
	var ftype: String = fluid_type.to_lower()
	if not FLUID_TYPES.has(ftype):
		return false
	if is_solid(cell):
		return false
	_cells[cell] = {
		"level": LEVEL_SOURCE,
		"falling": false,
		"fluid_type": ftype,
		"subtype": subtype,
	}
	_visual_dirty = true
	water_changed.emit(cell, LEVEL_SOURCE, false)
	fluid_changed.emit(cell, ftype, LEVEL_SOURCE, false)
	return true


func place_fluid_source_at_world(world_pos: Vector3, fluid_type: String = "water", subtype: String = "") -> Vector3i:
	var cell: Vector3i = world_to_cell(world_pos)
	place_fluid_source(cell, fluid_type, subtype)
	return cell


func set_fluid_cell(cell: Vector3i, level: int, fluid_type: String = "water", falling: bool = false, subtype: String = "") -> bool:
	var ftype: String = fluid_type.to_lower()
	if not FLUID_TYPES.has(ftype):
		return false
	if is_solid(cell):
		return false
	var clamped: int = clampi(level, LEVEL_EMPTY, LEVEL_SOURCE)
	if clamped == LEVEL_EMPTY:
		return remove_water(cell)
	_cells[cell] = {
		"level": clamped,
		"falling": falling,
		"fluid_type": ftype,
		"subtype": subtype,
	}
	_visual_dirty = true
	water_changed.emit(cell, clamped, falling)
	fluid_changed.emit(cell, ftype, clamped, falling)
	return true


func take_fluid_bucket(cell: Vector3i) -> Dictionary:
	if not is_fluid_source(cell):
		return {"fluid_type": "", "subtype": "", "taken": false}
	var d: Dictionary = _cells[cell]
	var ftype: String = String(d.get("fluid_type", "water"))
	var subtype: String = String(d.get("subtype", ""))
	_cells.erase(cell)
	_visual_dirty = true
	water_changed.emit(cell, LEVEL_EMPTY, false)
	fluid_changed.emit(cell, ftype, LEVEL_EMPTY, false)
	return {"fluid_type": ftype, "subtype": subtype, "taken": true}


func get_fluid_type(cell: Vector3i) -> String:
	if not _cells.has(cell):
		return ""
	return String((_cells[cell] as Dictionary).get("fluid_type", "water"))


func get_fluid_subtype(cell: Vector3i) -> String:
	if not _cells.has(cell):
		return ""
	return String((_cells[cell] as Dictionary).get("subtype", ""))


func get_solid_reaction(cell: Vector3i) -> String:
	return String(solid_reaction_blocks.get(cell, ""))


func is_fluid_source(cell: Vector3i, fluid_type: String = "") -> bool:
	if not _cells.has(cell):
		return false
	var d: Dictionary = _cells[cell]
	var is_src: bool = int(d.get("level", LEVEL_EMPTY)) == LEVEL_SOURCE and not bool(d.get("falling", false))
	if not is_src:
		return false
	if not fluid_type.is_empty():
		return String(d.get("fluid_type", "water")) == fluid_type.to_lower()
	return true


func get_fluid_temperature_at(world_pos: Vector3) -> float:
	var c: Vector3i = world_to_cell(world_pos)
	if _cells.has(c):
		var ftype: String = get_fluid_type(c)
		return float(get_fluid_spec(ftype).get("temp_c", DEFAULT_AMBIENT_TEMP_C))
	var below: Vector3i = c + Vector3i(0, -1, 0)
	if _cells.has(below):
		var surface_y: float = (float(below.y) + 1.0) * CELL_SIZE
		if world_pos.y - surface_y <= 0.45:
			var ftype_b: String = get_fluid_type(below)
			return float(get_fluid_spec(ftype_b).get("temp_c", DEFAULT_AMBIENT_TEMP_C))
	return DEFAULT_AMBIENT_TEMP_C


func get_fluid_damage_per_sec_at(world_pos: Vector3) -> float:
	var c: Vector3i = world_to_cell(world_pos)
	if not _cells.has(c):
		return 0.0
	return float(get_fluid_spec(get_fluid_type(c)).get("damage_per_sec", 0.0))


func has_nearby_fluid(world_pos: Vector3, fluid_type: String, radius_cells: int = 1) -> bool:
	var target: String = fluid_type.to_lower()
	var center: Vector3i = world_to_cell(world_pos)
	for dx in range(-radius_cells, radius_cells + 1):
		for dy in range(-1, 2):
			for dz in range(-radius_cells, radius_cells + 1):
				var c: Vector3i = center + Vector3i(dx, dy, dz)
				if _cells.has(c) and get_fluid_type(c) == target:
					return true
	return false


# ---------------------------------------------------------------------------
# Backwards-Compatible Water Placement, Querying & Bucket APIs
# ---------------------------------------------------------------------------

func place_water_source(cell: Vector3i) -> bool:
	return place_fluid_source(cell, "water")


func place_water_source_at_world(world_pos: Vector3) -> Vector3i:
	return place_fluid_source_at_world(world_pos, "water")


func set_water_cell(cell: Vector3i, level: int, falling: bool = false) -> bool:
	return set_fluid_cell(cell, level, "water", falling)


func take_water_bucket(cell: Vector3i) -> bool:
	if not is_water_source(cell):
		return false
	var res: Dictionary = take_fluid_bucket(cell)
	return bool(res.get("taken", false))


func take_water_bucket_at_world(world_pos: Vector3) -> bool:
	return take_water_bucket(world_to_cell(world_pos))


func remove_water(cell: Vector3i) -> bool:
	if not _cells.has(cell):
		return false
	var old_type: String = get_fluid_type(cell)
	_cells.erase(cell)
	_visual_dirty = true
	water_changed.emit(cell, LEVEL_EMPTY, false)
	fluid_changed.emit(cell, old_type, LEVEL_EMPTY, false)
	return true


func clear_all_water() -> void:
	_cells.clear()
	solid_reaction_blocks.clear()
	_step_count = 0
	_visual_dirty = true


func get_water_level(cell: Vector3i) -> int:
	if not _cells.has(cell):
		return LEVEL_EMPTY
	return int((_cells[cell] as Dictionary).get("level", LEVEL_EMPTY))


func is_water_source(cell: Vector3i) -> bool:
	return is_fluid_source(cell, "water")


func is_falling_water(cell: Vector3i) -> bool:
	if not _cells.has(cell):
		return false
	return bool((_cells[cell] as Dictionary).get("falling", false))


func has_water(cell: Vector3i) -> bool:
	return get_water_level(cell) > LEVEL_EMPTY


func get_active_cell_count() -> int:
	return _cells.size()


func get_source_count() -> int:
	var count: int = 0
	for k in _cells.keys():
		if is_fluid_source(k as Vector3i):
			count += 1
	return count


func get_all_cells() -> Dictionary:
	return _cells.duplicate(true)


# ---------------------------------------------------------------------------
# Fluid-to-Fluid Reaction Resolver
# ---------------------------------------------------------------------------

func _resolve_fluid_reactions(grid: Dictionary, steam_spawns: Array[Vector3i], reactions_out: Array[Dictionary]) -> void:
	var to_solidify: Dictionary = {} # Vector3i -> { "block": String, "fluid_a": String, "fluid_b": String, "emit_steam": bool }

	for cell_var in grid.keys():
		var c: Vector3i = cell_var as Vector3i
		if to_solidify.has(c) or is_solid(c):
			continue
		var data: Dictionary = grid[c]
		var ftype: String = String(data.get("fluid_type", "water"))
		var lvl: int = int(data.get("level", LEVEL_EMPTY))
		var falling: bool = bool(data.get("falling", false))

		if ftype == "lava":
			var touches_water: bool = false
			for dir in ALL_CARDINAL_DIRS:
				var n: Vector3i = c + dir
				if grid.has(n) and String((grid[n] as Dictionary).get("fluid_type", "water")) == "water":
					touches_water = true
					break
			if touches_water:
				var block_id: String = "obsidian" if (lvl == LEVEL_SOURCE and not falling) else ("basalt" if falling else "cobblestone")
				to_solidify[c] = {
					"block": block_id,
					"fluid_a": "water",
					"fluid_b": "lava",
					"emit_steam": true,
				}
		elif ftype == "water":
			var touches_cryo: bool = false
			for dir in ALL_CARDINAL_DIRS:
				var n: Vector3i = c + dir
				if grid.has(n) and String((grid[n] as Dictionary).get("fluid_type", "water")) == "cryo_coolant":
					touches_cryo = true
					break
			if touches_cryo:
				to_solidify[c] = {
					"block": "packed_ice",
					"fluid_a": "water",
					"fluid_b": "cryo_coolant",
					"emit_steam": false,
				}

	for cell_var in to_solidify.keys():
		var c: Vector3i = cell_var as Vector3i
		var info: Dictionary = to_solidify[c]
		var block_id: String = String(info["block"])
		grid.erase(c)
		_solid_blocks[c] = true
		solid_reaction_blocks[c] = block_id
		reactions_out.append({
			"cell": c,
			"block": block_id,
			"fluid_a": String(info["fluid_a"]),
			"fluid_b": String(info["fluid_b"]),
		})
		if bool(info.get("emit_steam", false)):
			var above: Vector3i = c + Vector3i(0, 1, 0)
			if not is_solid(above):
				steam_spawns.append(above)


# ---------------------------------------------------------------------------
# Cellular Automaton Step (Multi-Fluid Spread + Gravity/Rising + Reactions)
# ---------------------------------------------------------------------------

func step_flow() -> Dictionary:
	var working_cells: Dictionary = _cells.duplicate(true)
	var steam_spawns: Array[Vector3i] = []
	var reactions: Array[Dictionary] = []

	# 0. Pre-spread fluid-to-fluid reactions (handles directly adjacent placements immediately).
	_resolve_fluid_reactions(working_cells, steam_spawns, reactions)

	var next_cells: Dictionary = {}
	var candidates: Dictionary = {}
	var promoted_sources: Array[Vector3i] = []

	# 1. Preserve permanent source blocks and gather candidate neighborhood.
	for cell_var in working_cells.keys():
		var c: Vector3i = cell_var as Vector3i
		if is_solid(c):
			continue
		var data: Dictionary = working_cells[c]
		var lvl: int = int(data.get("level", LEVEL_EMPTY))
		var falling: bool = bool(data.get("falling", false))
		var ftype: String = String(data.get("fluid_type", "water"))
		var subtype: String = String(data.get("subtype", ""))
		if lvl <= LEVEL_EMPTY:
			continue

		candidates[c] = true
		for dir in ORTHOGONAL_DIRS:
			candidates[c + dir] = true
		if fluid_rises_upward(ftype):
			candidates[c + Vector3i(0, 1, 0)] = true
		else:
			candidates[c + Vector3i(0, -1, 0)] = true

		if lvl == LEVEL_SOURCE and not falling:
			next_cells[c] = {
				"level": LEVEL_SOURCE,
				"falling": false,
				"fluid_type": ftype,
				"subtype": subtype,
			}

	# 2. Infinite Fluid Source Promotion (ONLY for fluids with infinite_regen == true, i.e. water):
	#    Any non-solid cell with level < 8 sitting on solid ground (or over a permanent water source)
	#    with >= 2 orthogonally adjacent permanent water sources promotes to LEVEL_SOURCE (8).
	for cand_var in candidates.keys():
		var c: Vector3i = cand_var as Vector3i
		if is_solid(c) or next_cells.has(c):
			continue
		var below: Vector3i = c + Vector3i(0, -1, 0)
		var below_is_water_src: bool = false
		if working_cells.has(below):
			var bd: Dictionary = working_cells[below]
			below_is_water_src = int(bd.get("level", 0)) == LEVEL_SOURCE and not bool(bd.get("falling", false)) and String(bd.get("fluid_type", "water")) == "water"
		var supported: bool = is_solid(below) or below_is_water_src
		if not supported:
			continue

		var adj_water_sources: int = 0
		for dir in ORTHOGONAL_DIRS:
			var n: Vector3i = c + dir
			if working_cells.has(n):
				var nd: Dictionary = working_cells[n]
				if int(nd.get("level", 0)) == LEVEL_SOURCE and not bool(nd.get("falling", false)) and String(nd.get("fluid_type", "water")) == "water":
					adj_water_sources += 1
		if adj_water_sources >= 2:
			next_cells[c] = {
				"level": LEVEL_SOURCE,
				"falling": false,
				"fluid_type": "water",
				"subtype": "",
			}
			promoted_sources.append(c)

	# 3. Vertical Motion: Gravity Waterfalls (dy = -1) & Rising Steam (dy = +1).
	var min_allowed_y: int = _ground_y_default - MAX_FALL_DEPTH_CELLS
	var max_allowed_y: int = _ground_y_default + MAX_RISE_HEIGHT_CELLS
	for cell_var in working_cells.keys():
		var c: Vector3i = cell_var as Vector3i
		if is_solid(c):
			continue
		var data: Dictionary = working_cells[c]
		var lvl: int = int(data.get("level", LEVEL_EMPTY))
		var ftype: String = String(data.get("fluid_type", "water"))
		var subtype: String = String(data.get("subtype", ""))
		if lvl <= LEVEL_EMPTY:
			continue

		if fluid_rises_upward(ftype):
			var above: Vector3i = c + Vector3i(0, 1, 0)
			var min_lvl: int = get_fluid_min_flow_level(ftype)
			var next_lvl: int = lvl - 1
			if above.y <= max_allowed_y and not is_solid(above) and next_lvl >= min_lvl:
				if next_cells.has(above):
					var ex: Dictionary = next_cells[above]
					if int(ex.get("level", 0)) >= next_lvl and String(ex.get("fluid_type", "")) == ftype:
						continue
					if int(ex.get("level", 0)) == LEVEL_SOURCE and not bool(ex.get("falling", false)):
						continue
				next_cells[above] = {
					"level": next_lvl,
					"falling": true, # marks vertical transit (rising for steam)
					"fluid_type": ftype,
					"subtype": subtype,
				}
		else:
			var below: Vector3i = c + Vector3i(0, -1, 0)
			if below.y < min_allowed_y or is_solid(below):
				continue
			if next_cells.has(below):
				var existing: Dictionary = next_cells[below]
				if int(existing.get("level", 0)) == LEVEL_SOURCE and not bool(existing.get("falling", false)):
					continue
			next_cells[below] = {
				"level": LEVEL_SOURCE,
				"falling": true,
				"fluid_type": ftype,
				"subtype": subtype,
			}

	# 4. Orthogonal Horizontal Spread & Per-Fluid Finite Decay:
	#    Each flowing cell takes max(neighbor_level - 1) respecting neighbor's max_spread.
	for cand_var in candidates.keys():
		var c: Vector3i = cand_var as Vector3i
		if is_solid(c):
			continue
		if next_cells.has(c):
			continue

		var best_level: int = LEVEL_EMPTY
		var best_type: String = "water"
		var best_subtype: String = ""

		for dir in ORTHOGONAL_DIRS:
			var n: Vector3i = c + dir
			if not working_cells.has(n):
				continue
			var n_data: Dictionary = working_cells[n]
			var n_lvl: int = int(n_data.get("level", LEVEL_EMPTY))
			var n_type: String = String(n_data.get("fluid_type", "water"))
			var n_subtype: String = String(n_data.get("subtype", ""))
			var min_lvl: int = get_fluid_min_flow_level(n_type)
			var incoming: int = n_lvl - 1
			if incoming < min_lvl:
				continue

			if fluid_rises_upward(n_type):
				# Rising gas spreads horizontally when blocked by a ceiling or at source level.
				var n_above: Vector3i = n + Vector3i(0, 1, 0)
				if not (is_solid(n_above) or n_lvl == LEVEL_SOURCE):
					continue
			else:
				# Liquids only spread horizontally from cells resting on solid ground (or a permanent source).
				var n_below: Vector3i = n + Vector3i(0, -1, 0)
				var n_below_src: bool = false
				if working_cells.has(n_below):
					var nbd: Dictionary = working_cells[n_below]
					n_below_src = int(nbd.get("level", 0)) == LEVEL_SOURCE and not bool(nbd.get("falling", false))
				if not (is_solid(n_below) or n_below_src):
					continue

			if incoming > best_level:
				best_level = incoming
				best_type = n_type
				best_subtype = n_subtype

		if best_level >= LEVEL_FLOW_MIN:
			next_cells[c] = {
				"level": best_level,
				"falling": false,
				"fluid_type": best_type,
				"subtype": best_subtype,
			}

	# 5. Post-spread fluid-to-fluid reactions (catches flowing streams colliding on this step).
	_resolve_fluid_reactions(next_cells, steam_spawns, reactions)

	# Spawn steam clouds emitted by lava+water reactions.
	for sc in steam_spawns:
		if not is_solid(sc) and not next_cells.has(sc):
			next_cells[sc] = {
				"level": LEVEL_SOURCE - 1,
				"falling": true,
				"fluid_type": "steam",
				"subtype": "",
			}

	# 6. Diff old vs new state and emit signals.
	var changed_count: int = reactions.size()
	var all_keys: Dictionary = {}
	for k in _cells.keys():
		all_keys[k] = true
	for k in next_cells.keys():
		all_keys[k] = true

	var change_events: Array[Dictionary] = []
	for k_var in all_keys.keys():
		var c: Vector3i = k_var as Vector3i
		var old_has: bool = _cells.has(c)
		var new_has: bool = next_cells.has(c)
		if not old_has and new_has:
			var nd: Dictionary = next_cells[c]
			changed_count += 1
			change_events.append({
				"cell": c,
				"level": int(nd["level"]),
				"falling": bool(nd["falling"]),
				"fluid_type": String(nd.get("fluid_type", "water")),
			})
		elif old_has and not new_has:
			var od_rem: Dictionary = _cells[c]
			changed_count += 1
			change_events.append({
				"cell": c,
				"level": LEVEL_EMPTY,
				"falling": false,
				"fluid_type": String(od_rem.get("fluid_type", "water")),
			})
		elif old_has and new_has:
			var od: Dictionary = _cells[c]
			var nd2: Dictionary = next_cells[c]
			if int(od["level"]) != int(nd2["level"]) \
				or bool(od["falling"]) != bool(nd2["falling"]) \
				or String(od.get("fluid_type", "water")) != String(nd2.get("fluid_type", "water")):
				changed_count += 1
				change_events.append({
					"cell": c,
					"level": int(nd2["level"]),
					"falling": bool(nd2["falling"]),
					"fluid_type": String(nd2.get("fluid_type", "water")),
				})

	_cells = next_cells
	_step_count += 1
	if changed_count > 0:
		_visual_dirty = true

	for r_ev in reactions:
		fluid_reaction_occurred.emit(
			r_ev["cell"] as Vector3i,
			String(r_ev["block"]),
			String(r_ev["fluid_a"]),
			String(r_ev["fluid_b"])
		)
	for p_cell in promoted_sources:
		infinite_source_formed.emit(p_cell)
	for ev in change_events:
		var ev_cell: Vector3i = ev["cell"] as Vector3i
		var ev_lvl: int = int(ev["level"])
		var ev_fall: bool = bool(ev["falling"])
		var ev_type: String = String(ev["fluid_type"])
		water_changed.emit(ev_cell, ev_lvl, ev_fall)
		fluid_changed.emit(ev_cell, ev_type, ev_lvl, ev_fall)

	var src_count: int = get_source_count()
	flow_stepped.emit(_cells.size(), src_count)

	return {
		"step": _step_count,
		"active_cells": _cells.size(),
		"source_count": src_count,
		"promoted_sources": promoted_sources,
		"reactions": reactions,
		"changed": changed_count,
	}


func step_flow_until_stable(max_steps: int = 32) -> int:
	var steps: int = 0
	while steps < max_steps:
		var res: Dictionary = step_flow()
		steps += 1
		if int(res.get("changed", 0)) == 0:
			break
	return steps


# ---------------------------------------------------------------------------
# Live Flow Velocity & Entity / Turbine Coupling
# ---------------------------------------------------------------------------

func get_flow_velocity_at_cell(cell: Vector3i) -> Vector3:
	if not _cells.has(cell):
		return Vector3.ZERO
	var data: Dictionary = _cells[cell]
	var my_lvl: int = int(data.get("level", LEVEL_EMPTY))
	var falling: bool = bool(data.get("falling", false))
	var ftype: String = String(data.get("fluid_type", "water"))
	var speed_mult: float = float(get_fluid_spec(ftype).get("flow_speed", 1.0))

	if fluid_rises_upward(ftype):
		if falling and not is_solid(cell + Vector3i(0, 1, 0)):
			return Vector3(0.0, DEFAULT_FLOW_SPEED_MPS * speed_mult, 0.0)
	elif falling and not has_solid_support(cell):
		return Vector3(0.0, -DEFAULT_FLOW_SPEED_MPS * 1.5 * speed_mult, 0.0)

	var accum: Vector3 = Vector3.ZERO
	for dir in ORTHOGONAL_DIRS:
		var n: Vector3i = cell + dir
		if is_solid(n):
			continue
		var n_lvl: int = get_water_level(n)
		if n_lvl < my_lvl:
			accum += Vector3(float(dir.x), 0.0, float(dir.z)) * float(my_lvl - n_lvl)
		elif n_lvl > my_lvl:
			accum += Vector3(float(-dir.x), 0.0, float(-dir.z)) * float(n_lvl - my_lvl)

	if accum.length_squared() <= 0.0001:
		return Vector3.ZERO

	var level_scale: float = clampf(0.45 + 0.55 * (float(my_lvl) / float(LEVEL_SOURCE)), 0.45, 1.0)
	return accum.normalized() * (DEFAULT_FLOW_SPEED_MPS * speed_mult * level_scale)


func get_flow_velocity_at(world_pos: Vector3) -> Vector3:
	var c: Vector3i = world_to_cell(world_pos)
	if _cells.has(c):
		return get_flow_velocity_at_cell(c)
	var below: Vector3i = c + Vector3i(0, -1, 0)
	if _cells.has(below):
		var surface_y: float = (float(below.y) + 1.0) * CELL_SIZE
		if world_pos.y - surface_y <= 0.45:
			return get_flow_velocity_at_cell(below)
	return Vector3.ZERO


func get_flow_speed_at(world_pos: Vector3) -> float:
	return get_flow_velocity_at(world_pos).length()


func is_position_in_water(world_pos: Vector3) -> bool:
	var c: Vector3i = world_to_cell(world_pos)
	return _cells.has(c) and get_fluid_type(c) == "water"


func is_position_in_fluid(world_pos: Vector3, fluid_type: String = "") -> bool:
	var c: Vector3i = world_to_cell(world_pos)
	if not _cells.has(c):
		return false
	if fluid_type.is_empty():
		return true
	return get_fluid_type(c) == fluid_type.to_lower()


func has_nearby_water(world_pos: Vector3, radius_cells: int = 1) -> bool:
	var center: Vector3i = world_to_cell(world_pos)
	for dx in range(-radius_cells, radius_cells + 1):
		for dy in range(-1, 2):
			for dz in range(-radius_cells, radius_cells + 1):
				var c: Vector3i = center + Vector3i(dx, dy, dz)
				if _cells.has(c):
					var ftype: String = get_fluid_type(c)
					if ftype == "water" or ftype == "cryo_coolant":
						return true
	return false


func apply_flow_to_velocity(world_pos: Vector3, current_velocity: Vector3, delta_sec: float, drag: float = 2.5) -> Vector3:
	var flow: Vector3 = get_flow_velocity_at(world_pos)
	if flow.length_squared() <= 0.0001:
		return current_velocity
	var blend: float = clampf(delta_sec * drag, 0.0, 1.0)
	return Vector3(
		lerpf(current_velocity.x, flow.x, blend),
		current_velocity.y + flow.y * blend,
		lerpf(current_velocity.z, flow.z, blend)
	)


# ---------------------------------------------------------------------------
# Preset Builders (Infinite Pools, Troughs & Dawnlight Town Aqueduct)
# ---------------------------------------------------------------------------

func build_infinite_pool_2x2(origin_cell: Vector3i, walled: bool = true) -> Array[Vector3i]:
	var pool_cells: Array[Vector3i] = [
		origin_cell,
		origin_cell + Vector3i(1, 0, 0),
		origin_cell + Vector3i(0, 0, 1),
		origin_cell + Vector3i(1, 0, 1),
	]
	if walled:
		for dx in range(-1, 3):
			for dz in range(-1, 3):
				if dx >= 0 and dx <= 1 and dz >= 0 and dz <= 1:
					continue
				set_solid(origin_cell + Vector3i(dx, 0, dz), true)
	place_water_source(origin_cell)
	place_water_source(origin_cell + Vector3i(1, 0, 1))
	step_flow()
	return pool_cells


func build_infinite_trough_1x3(origin_cell: Vector3i, axis_z: bool = false, walled: bool = true) -> Array[Vector3i]:
	var step_dir: Vector3i = Vector3i(0, 0, 1) if axis_z else Vector3i(1, 0, 0)
	var side_dir: Vector3i = Vector3i(1, 0, 0) if axis_z else Vector3i(0, 0, 1)
	var trough_cells: Array[Vector3i] = [
		origin_cell,
		origin_cell + step_dir,
		origin_cell + step_dir * 2,
	]
	if walled:
		set_solid(origin_cell - step_dir, true)
		set_solid(origin_cell + step_dir * 3, true)
		for c in trough_cells:
			set_solid(c + side_dir, true)
			set_solid(c - side_dir, true)
	place_water_source(trough_cells[0])
	place_water_source(trough_cells[2])
	step_flow()
	return trough_cells


func build_dawnlight_town_aqueduct(origin_cell: Vector3i = Vector3i(6, 0, 21)) -> Dictionary:
	var spout_cell: Vector3i = origin_cell + Vector3i(0, 1, 0)
	set_solid(spout_cell + Vector3i(0, -1, 0), true)
	set_solid(spout_cell + Vector3i(-1, 0, 0), true)
	set_solid(spout_cell + Vector3i(0, 0, -1), true)
	set_solid(spout_cell + Vector3i(0, 0, 1), true)

	for i in range(1, 9):
		set_solid(origin_cell + Vector3i(i, 0, -1), true)
		set_solid(origin_cell + Vector3i(i, 0, 1), true)
	set_solid(origin_cell + Vector3i(9, 0, 0), true)

	place_water_source(spout_cell)
	step_flow_until_stable(16)

	var fountain_origin: Vector3i = origin_cell + Vector3i(0, 0, 4)
	var pool_cells: Array[Vector3i] = build_infinite_pool_2x2(fountain_origin, true)

	return {
		"spout_cell": spout_cell,
		"canal_origin": origin_cell + Vector3i(1, 0, 0),
		"fountain_cells": pool_cells,
		"active_cells": get_active_cell_count(),
		"source_count": get_source_count(),
	}


# ---------------------------------------------------------------------------
# 3D Flowing Fluid Mesh Builder (Headless-Safe, Carved Stone Canal Troughs)
# ---------------------------------------------------------------------------

func _ensure_visual_material(fluid_type: String = "water") -> Material:
	var key: String = fluid_type.to_lower()
	if not FLUID_TYPES.has(key):
		key = "water"
	if _visual_materials.has(key):
		return _visual_materials[key] as Material
	var spec: Dictionary = FLUID_TYPES[key] as Dictionary
	var col: Color = spec.get("color", Color(0.16, 0.56, 0.78, 0.78)) as Color
	var mat: Material = null
	if key == "water":
		mat = OmniSurfaceLibrary.get_preset_material("fluid_water", {
			"shallow_color": Color(0.18, 0.66, 0.84, 0.76),
			"deep_color": Color(0.06, 0.26, 0.44, 0.90),
			"flow_speed": 1.15,
			"wave_amplitude": 0.018,
		})
	elif key == "cryo_coolant":
		mat = OmniSurfaceLibrary.get_preset_material("fluid_water", {
			"shallow_color": Color(0.28, 0.84, 0.96, 0.76),
			"deep_color": Color(0.08, 0.42, 0.68, 0.88),
			"emission_tint": Color(0.26, 0.82, 0.98, 1.0),
			"emission_energy": 0.45,
			"flow_speed": 0.85,
		})
	elif key == "lava" or key == "molten_metal":
		mat = OmniSurfaceLibrary.get_preset_material("fluid_molten_metal", {
			"shallow_color": Color(col.r, col.g, col.b, 1.0),
			"deep_color": Color(col.r * 0.42, col.g * 0.16, col.b * 0.08, 1.0),
			"emission_tint": Color(col.r, col.g, col.b, 1.0),
			"emission_energy": 2.6,
		})
	else:
		mat = OmniSurfaceLibrary.get_preset_material("fluid_water", {
			"shallow_color": col,
			"deep_color": col.darkened(0.45),
			"base_alpha": clampf(col.a, 0.45, 0.95),
		})
	_visual_materials[key] = mat
	return mat


func _ensure_canal_stone_material(key: String, col: Color, rough: float = 0.84, metal: float = 0.0) -> Material:
	if _visual_materials.has(key):
		return _visual_materials[key] as Material
	var mat: Material = null
	if key.contains("brass") or metal >= 0.5:
		mat = OmniSurfaceLibrary.get_preset_material("brass_clockwork", {
			"primary_albedo": col,
			"base_roughness": clampf(rough, 0.18, 0.70),
		})
	elif key.contains("bed"):
		mat = OmniSurfaceLibrary.get_preset_material("cobblestone_road", {
			"primary_albedo": col,
			"base_roughness": clampf(rough, 0.40, 0.92),
			"state_wetness": 0.88,
		})
	else:
		mat = OmniSurfaceLibrary.get_preset_material("masonry_stone", {
			"primary_albedo": col,
			"base_roughness": clampf(rough, 0.40, 0.92),
			"state_wetness": 0.55,
			"state_mud_grime": 0.35,
		})
	_visual_materials[key] = mat
	return mat


func _ensure_foam_ripple_material() -> StandardMaterial3D:
	if _visual_materials.has("water_foam_chevron"):
		return _visual_materials["water_foam_chevron"] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.96, 1.0, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.16
	mat.metallic = 0.04
	mat.emission_enabled = true
	mat.emission = Color(0.66, 0.90, 1.0)
	mat.emission_energy_multiplier = 0.28
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_visual_materials["water_foam_chevron"] = mat
	return mat


func build_water_channel_visuals(parent: Node3D) -> Node3D:
	if parent == null:
		return null
	if _visual_root != null and is_instance_valid(_visual_root):
		if _visual_root.get_parent() != parent:
			if _visual_root.get_parent() != null:
				_visual_root.get_parent().remove_child(_visual_root)
			parent.add_child(_visual_root)
		for child in _visual_root.get_children():
			_visual_root.remove_child(child)
			child.queue_free()
	else:
		_visual_root = Node3D.new()
		_visual_root.name = "WaterFlowVisuals"
		parent.add_child(_visual_root)

	_foam_ripples.clear()
	_foam_anim_time = 0.0

	var stone_bed_mat := _ensure_canal_stone_material("canal_bed_stone", Color(0.46, 0.45, 0.43), 0.88)
	var stone_curb_mat := _ensure_canal_stone_material("canal_curb_stone", Color(0.68, 0.66, 0.62), 0.80)
	var brass_spout_mat := _ensure_canal_stone_material("canal_brass_spout", Color(0.82, 0.64, 0.26), 0.32, 0.78)
	var foam_mat := _ensure_foam_ripple_material()
	var has_terrain: bool = parent.has_method("get_terrain_height")

	for cell_var in _cells.keys():
		var c: Vector3i = cell_var as Vector3i
		var data: Dictionary = _cells[c]
		var lvl: int = int(data.get("level", LEVEL_EMPTY))
		var falling: bool = bool(data.get("falling", false))
		var ftype: String = String(data.get("fluid_type", "water"))
		if lvl <= LEVEL_EMPTY:
			continue

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "FluidCell_%s_%d_%d_%d" % [ftype, c.x, c.y, c.z]

		var center: Vector3 = cell_to_world_center(c)
		var ground_y: float = float(parent.call("get_terrain_height", center.x, center.z)) if has_terrain else 0.0
		var tier_step_y: float = 0.56
		var base_y: float = ground_y + float(c.y) * tier_step_y

		var box := BoxMesh.new()
		var level_t: float = clampf(float(lvl) / float(LEVEL_SOURCE), 0.25, 1.0)
		var strip_h: float = 0.22 * level_t
		var strip_w: float = CELL_SIZE - 0.36
		if falling:
			# Sleek shallow falling waterfall curtain descending from spout into the stone canal
			box.size = Vector3(0.48, tier_step_y + 0.14, strip_w * 0.82)
			mesh_inst.position = Vector3(center.x, base_y + (tier_step_y + 0.14) * 0.5, center.z)
		else:
			# Sleek shallow recessed water strip (max 0.22m tall — NEVER giant 2m floating blue cubes!)
			box.size = Vector3(CELL_SIZE - 0.04 if (_cells.has(c + Vector3i(1, 0, 0)) or _cells.has(c + Vector3i(-1, 0, 0))) else strip_w, strip_h, CELL_SIZE - 0.04 if (_cells.has(c + Vector3i(0, 0, 1)) or _cells.has(c + Vector3i(0, 0, -1))) else strip_w)
			mesh_inst.position = Vector3(center.x, base_y + 0.06 + strip_h * 0.5, center.z)
		mesh_inst.mesh = box
		mesh_inst.material_override = _ensure_visual_material(ftype)

		# Attach low carved stone canal trough bed & curbed sidewalls as child meshes (preserves exact cell child count on _visual_root!)
		if not falling:
			var bed_mi := MeshInstance3D.new()
			bed_mi.name = "CanalStoneBed"
			var bed_box := BoxMesh.new()
			var bed_depth: float = 0.65 + maxf(0.0, float(c.y) * tier_step_y)
			bed_box.size = Vector3(CELL_SIZE + 0.04, bed_depth, CELL_SIZE + 0.04)
			bed_mi.mesh = bed_box
			bed_mi.position = Vector3(0.0, -strip_h * 0.5 - bed_depth * 0.5, 0.0)
			bed_mi.material_override = stone_bed_mat
			mesh_inst.add_child(bed_mi)

			var curb_h: float = 0.28
			var curb_t: float = 0.20
			var curb_y: float = -strip_h * 0.5 + curb_h * 0.5 - 0.04
			var half_c: float = CELL_SIZE * 0.5 - curb_t * 0.5
			var edges := [
				[Vector3i(0, 0, -1), Vector3(CELL_SIZE + 0.04, curb_h, curb_t), Vector3(0.0, curb_y, -half_c)],
				[Vector3i(0, 0, 1), Vector3(CELL_SIZE + 0.04, curb_h, curb_t), Vector3(0.0, curb_y, half_c)],
				[Vector3i(-1, 0, 0), Vector3(curb_t, curb_h, CELL_SIZE + 0.04), Vector3(-half_c, curb_y, 0.0)],
				[Vector3i(1, 0, 0), Vector3(curb_t, curb_h, CELL_SIZE + 0.04), Vector3(half_c, curb_y, 0.0)],
			]
			for ed in edges:
				var off: Vector3i = ed[0] as Vector3i
				if not _cells.has(c + off) and not _cells.has(c + off + Vector3i(0, -1, 0)):
					var curb_mi := MeshInstance3D.new()
					var curb_box := BoxMesh.new()
					curb_box.size = ed[1] as Vector3
					curb_mi.mesh = curb_box
					curb_mi.position = ed[2] as Vector3
					curb_mi.material_override = stone_curb_mat
					mesh_inst.add_child(curb_mi)

			# Brass springhead lip on elevated aqueduct spout
			if c.y > 0:
				var spout_mi := MeshInstance3D.new()
				var sbox := BoxMesh.new()
				sbox.size = Vector3(0.45, 0.14, 0.85)
				spout_mi.mesh = sbox
				spout_mi.position = Vector3(CELL_SIZE * 0.5, -strip_h * 0.5 - 0.04, 0.0)
				spout_mi.material_override = brass_spout_mat
				mesh_inst.add_child(spout_mi)

		var flow_vel: Vector3 = get_flow_velocity_at_cell(c)

		# Subtle scrolling white/cyan foam chevron ripples on water cells (attached as children of FluidCell!)
		if ftype == "water":
			if falling:
				var fall_span: float = tier_step_y + 0.06
				for fi in range(2):
					var f_streak := MeshInstance3D.new()
					f_streak.name = "WaterFoamFall_%d" % fi
					var f_box := BoxMesh.new()
					f_box.size = Vector3(0.52, 0.16, strip_w * 0.62)
					f_streak.mesh = f_box
					f_streak.material_override = foam_mat
					f_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mesh_inst.add_child(f_streak)
					_foam_ripples.append({
						"node": f_streak,
						"mode": "fall",
						"dir": Vector3(0.0, -1.0, 0.0),
						"speed": 1.45,
						"phase": float(fi) * 0.5,
						"span": fall_span,
						"base_y": 0.0,
					})
			else:
				var horiz := Vector2(flow_vel.x, flow_vel.z)
				var h_speed: float = horiz.length()
				var dir_vec := Vector3(1.0, 0.0, 0.0)
				var anim_speed: float = 0.32
				var ripple_count: int = 1
				if h_speed > 0.05:
					var h_norm: Vector2 = horiz / h_speed
					dir_vec = Vector3(h_norm.x, 0.0, h_norm.y)
					anim_speed = clampf(h_speed * 0.38, 0.55, 1.85)
					ripple_count = 2
				var yaw_rad: float = atan2(-dir_vec.z, dir_vec.x)
				var surf_y: float = strip_h * 0.5 + 0.014
				for ri in range(ripple_count):
					var chevron := Node3D.new()
					chevron.name = "WaterFoamChevron_%d" % ri
					chevron.position = Vector3(0.0, surf_y, 0.0)
					chevron.rotation.y = yaw_rad
					mesh_inst.add_child(chevron)
					# Two angled foam wings forming a sleek downstream chevron ripple
					for wing_s in [-1.0, 1.0]:
						var wing := MeshInstance3D.new()
						wing.name = "FoamWing_%s" % ("L" if wing_s < 0.0 else "R")
						var wbox := BoxMesh.new()
						wbox.size = Vector3(0.46, 0.018, 0.10)
						wing.mesh = wbox
						wing.position = Vector3(-0.10, 0.0, wing_s * 0.17)
						wing.rotation_degrees = Vector3(0.0, wing_s * 32.0, 0.0)
						wing.material_override = foam_mat
						wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						chevron.add_child(wing)
					_foam_ripples.append({
						"node": chevron,
						"mode": "flow",
						"dir": dir_vec,
						"speed": anim_speed,
						"phase": float(ri) * 0.5 + fposmod(float(c.x * 7 + c.z * 13) * 0.17, 0.5),
						"span": CELL_SIZE * 0.72,
						"base_y": surf_y,
					})

		mesh_inst.set_meta("cell", c)
		mesh_inst.set_meta("fluid_type", ftype)
		mesh_inst.set_meta("subtype", String(data.get("subtype", "")))
		mesh_inst.set_meta("level", lvl)
		mesh_inst.set_meta("falling", falling)
		mesh_inst.set_meta("flow_velocity", flow_vel)
		_visual_root.add_child(mesh_inst)

	_visual_dirty = false
	update_water_visuals(0.0)
	return _visual_root


func update_water_visuals(delta_sec: float) -> void:
	if _visual_root == null or not is_instance_valid(_visual_root):
		return
	if delta_sec > 0.0:
		_foam_anim_time += delta_sec
	for entry in _foam_ripples:
		var rnode: Node3D = entry.get("node", null) as Node3D
		if rnode == null or not is_instance_valid(rnode):
			continue
		var speed: float = float(entry.get("speed", 0.6))
		var span: float = float(entry.get("span", 1.2))
		var u: float = fposmod(float(entry.get("phase", 0.0)) + _foam_anim_time * speed, 1.0)
		var offset_along: float = (u - 0.5) * span
		var dir: Vector3 = entry.get("dir", Vector3.RIGHT) as Vector3
		var base_y: float = float(entry.get("base_y", 0.0))
		rnode.position = Vector3(0.0, base_y, 0.0) + dir * offset_along
		var fade_s: float = clampf(sin(u * PI) * 1.15, 0.22, 1.0)
		rnode.scale = Vector3(fade_s, 1.0, fade_s)


func get_foam_ripple_count() -> int:
	return _foam_ripples.size()


func get_foam_ripple_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for entry in _foam_ripples:
		var n: Node3D = entry.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			out.append(n)
	return out


func get_foam_anim_time() -> float:
	return _foam_anim_time


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var cells_list: Array[Dictionary] = []
	for cell_var in _cells.keys():
		var c: Vector3i = cell_var as Vector3i
		var d: Dictionary = _cells[c]
		cells_list.append({
			"x": c.x,
			"y": c.y,
			"z": c.z,
			"level": int(d.get("level", LEVEL_EMPTY)),
			"falling": bool(d.get("falling", false)),
			"fluid_type": String(d.get("fluid_type", "water")),
			"subtype": String(d.get("subtype", "")),
		})
	var solids_list: Array[Dictionary] = []
	for cell_var in _solid_blocks.keys():
		var sc: Vector3i = cell_var as Vector3i
		solids_list.append({
			"x": sc.x,
			"y": sc.y,
			"z": sc.z,
			"solid": bool(_solid_blocks[sc]),
		})
	var reactions_list: Array[Dictionary] = []
	for cell_var in solid_reaction_blocks.keys():
		var rc: Vector3i = cell_var as Vector3i
		reactions_list.append({
			"x": rc.x,
			"y": rc.y,
			"z": rc.z,
			"block": String(solid_reaction_blocks[rc]),
		})
	return {
		"ground_y_default": _ground_y_default,
		"step_count": _step_count,
		"cells": cells_list,
		"solids": solids_list,
		"solid_reaction_blocks": reactions_list,
	}


func from_dict(data: Dictionary) -> void:
	_cells.clear()
	_solid_blocks.clear()
	solid_reaction_blocks.clear()
	_ground_y_default = int(data.get("ground_y_default", 0))
	_step_count = int(data.get("step_count", 0))
	var solids_var: Variant = data.get("solids", [])
	if solids_var is Array:
		for item in (solids_var as Array):
			if item is Dictionary:
				var sd: Dictionary = item
				var sc := Vector3i(int(sd.get("x", 0)), int(sd.get("y", 0)), int(sd.get("z", 0)))
				_solid_blocks[sc] = bool(sd.get("solid", true))
	var reactions_var: Variant = data.get("solid_reaction_blocks", [])
	if reactions_var is Array:
		for item in (reactions_var as Array):
			if item is Dictionary:
				var rd: Dictionary = item
				var rc := Vector3i(int(rd.get("x", 0)), int(rd.get("y", 0)), int(rd.get("z", 0)))
				solid_reaction_blocks[rc] = String(rd.get("block", ""))
	var cells_var: Variant = data.get("cells", [])
	if cells_var is Array:
		for item in (cells_var as Array):
			if item is Dictionary:
				var cd: Dictionary = item
				var c := Vector3i(int(cd.get("x", 0)), int(cd.get("y", 0)), int(cd.get("z", 0)))
				var lvl: int = clampi(int(cd.get("level", LEVEL_EMPTY)), LEVEL_EMPTY, LEVEL_SOURCE)
				if lvl > LEVEL_EMPTY:
					_cells[c] = {
						"level": lvl,
						"falling": bool(cd.get("falling", false)),
						"fluid_type": String(cd.get("fluid_type", "water")),
						"subtype": String(cd.get("subtype", "")),
					}
	_visual_dirty = true
