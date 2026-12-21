class_name ThermodynamicsAndFluxSystem
extends Node

## Thermodynamics, Thermal Foundation / Flux Dynamics & Survival Heating/Cooling System.
##
## Combines two tightly coupled simulation layers:
## 1. Ambient & Body Temperature Simulation:
##    - Dynamic biome base temperatures (Dawnlight Town, Emerald Whisperwoods,
##      Sunscorch Desert, Frostpeak Tundra, Obsidian Ashlands, Harbor of Dawn,
##      Tinkertown / Ironspire, Natural Caves) + smooth day/night swing (-8C at
##      midnight, +5C at noon).
##    - Shelter & architecture insulation (+10C in cold / -10C in heat toward 21C).
##    - World heating/cooling emitters (campfire, forge, pyro_regulator, ice_box,
##      cryo_cooler, glacial_precipitator) and bidirectional arcane_air_conditioner
##      thermal regulators (stackable insulation toward 21C from both extremes).
##    - Player body thermal states (freezing, cold, comfortable, hot, overheating)
##      accounting for water wetness cooling and armor insulation.
##
## 2. Arcane Flux (AF) Energy & Thermodynamic Heat Network:
##    - Dynamos: steam_dynamo (80 AF/s, +12C), magmatic_dynamo (140 AF/s, +22C),
##      hydro_kinetic_dynamo (60 AF/s, -4C, powered by WaterFlowSystem currents).
##    - Fluxducts & Fluiducts routing AF & water across nodes.
##    - Thermal Energy Cells (50,000 AF buffer storage).
##    - Thermal Machines: pulverizer (2x ore dust yield), induction_smelter,
##      glacial_precipitator (ice blocks + cooling aura), pyro_regulator (heating aura).
##    - Real thermodynamic heat curve with optimal efficiency band, water/cryo
##      cooling bonuses, and automatic overheat throttling above 115C.

signal thermal_state_changed(old_state: String, new_state: String, felt_temp_c: float)
signal machine_overheated(node_id: String, heat_c: float)
signal machine_recipe_completed(node_id: String, output_item: String, output_count: int)
signal flux_network_ticked(total_generated_af: float, total_consumed_af: float)

const COMFORT_TEMP_C: float = 21.0
const NIGHT_SWING_C: float = -8.0
const NOON_SWING_C: float = 5.0
const DEFAULT_SHELTER_INSULATION_C: float = 10.0
const WETNESS_MAX_COOLING_C: float = 8.0

const OVERHEAT_TEMP_C: float = 115.0
const OVERHEAT_RECOVERY_TEMP_C: float = 95.0
const THERMAL_CELL_CAPACITY_AF: float = 50000.0

const BIOME_BASE_TEMPS_C: Dictionary = {
	"dawnlight_town": 21.0,
	"emerald_whisperwoods": 18.0,
	"sunscorch_desert": 44.0,
	"frostpeak_tundra": -12.0,
	"obsidian_ashlands": 52.0,
	"harbor_of_dawn": 23.0,
	"tinkertown": 26.0,
	"natural_caves": 14.0,
}

const BIOME_ALIASES: Dictionary = {
	"hub": "dawnlight_town",
	"town": "dawnlight_town",
	"dawnlight": "dawnlight_town",
	"dawnlight_town_hub": "dawnlight_town",
	"whisperwoods": "emerald_whisperwoods",
	"forest": "emerald_whisperwoods",
	"desert": "sunscorch_desert",
	"sunscorch": "sunscorch_desert",
	"tundra": "frostpeak_tundra",
	"frostpeak": "frostpeak_tundra",
	"snow": "frostpeak_tundra",
	"ashlands": "obsidian_ashlands",
	"obsidian": "obsidian_ashlands",
	"volcano": "obsidian_ashlands",
	"harbor": "harbor_of_dawn",
	"coast": "harbor_of_dawn",
	"ironspire": "tinkertown",
	"tinkertown_ironspire": "tinkertown",
	"caves": "natural_caves",
	"cave": "natural_caves",
	"underground": "natural_caves",
}

const EMITTER_CATALOG: Dictionary = {
	"campfire": {"mode": "heat", "delta_c": 18.0, "radius": 8.0},
	"forge": {"mode": "heat", "delta_c": 22.0, "radius": 10.0},
	"pyro_regulator": {"mode": "heat", "delta_c": 26.0, "radius": 14.0},
	"ice_box": {"mode": "cool", "delta_c": -16.0, "radius": 8.0},
	"cryo_cooler": {"mode": "cool", "delta_c": -20.0, "radius": 10.0},
	"glacial_precipitator": {"mode": "cool", "delta_c": -24.0, "radius": 14.0},
	"arcane_air_conditioner": {"mode": "regulate", "insulation_c": 18.0, "radius": 12.0},
}

const FLUX_NODE_CATALOG: Dictionary = {
	"steam_dynamo": {
		"role": "dynamo",
		"max_gen_af_s": 80.0,
		"max_storage_af": 4000.0,
		"max_io_af_s": 240.0,
		"heat_aura_c": 12.0,
		"heat_radius": 9.0,
		"heat_gen_c_s": 4.5,
		"optimal_min_c": 45.0,
		"optimal_max_c": 95.0,
		"fuel_per_sec": 1.0,
		"water_mb_per_sec": 20.0,
	},
	"magmatic_dynamo": {
		"role": "dynamo",
		"max_gen_af_s": 140.0,
		"max_storage_af": 8000.0,
		"max_io_af_s": 360.0,
		"heat_aura_c": 22.0,
		"heat_radius": 11.0,
		"heat_gen_c_s": 7.5,
		"optimal_min_c": 60.0,
		"optimal_max_c": 105.0,
		"fuel_per_sec": 1.2,
		"water_mb_per_sec": 0.0,
	},
	"hydro_kinetic_dynamo": {
		"role": "dynamo",
		"max_gen_af_s": 60.0,
		"max_storage_af": 3000.0,
		"max_io_af_s": 180.0,
		"heat_aura_c": -4.0,
		"heat_radius": 7.0,
		"heat_gen_c_s": 0.8,
		"optimal_min_c": 10.0,
		"optimal_max_c": 45.0,
		"fuel_per_sec": 0.0,
		"water_mb_per_sec": 0.0,
	},
	"thermal_energy_cell": {
		"role": "storage",
		"max_gen_af_s": 0.0,
		"max_storage_af": THERMAL_CELL_CAPACITY_AF,
		"max_io_af_s": 500.0,
		"heat_aura_c": 0.0,
		"heat_radius": 0.0,
		"heat_gen_c_s": 0.0,
		"optimal_min_c": 10.0,
		"optimal_max_c": 60.0,
	},
	"pulverizer": {
		"role": "machine",
		"draw_af_s": 40.0,
		"recipe_cost_af": 200.0,
		"yield_multiplier": 2,
		"max_storage_af": 400.0,
		"max_io_af_s": 200.0,
		"heat_aura_c": 5.0,
		"heat_radius": 6.0,
		"heat_gen_c_s": 5.5,
		"optimal_min_c": 35.0,
		"optimal_max_c": 85.0,
	},
	"induction_smelter": {
		"role": "machine",
		"draw_af_s": 50.0,
		"recipe_cost_af": 250.0,
		"yield_multiplier": 1,
		"max_storage_af": 500.0,
		"max_io_af_s": 240.0,
		"heat_aura_c": 14.0,
		"heat_radius": 8.0,
		"heat_gen_c_s": 8.0,
		"optimal_min_c": 60.0,
		"optimal_max_c": 105.0,
	},
	"glacial_precipitator": {
		"role": "machine",
		"draw_af_s": 35.0,
		"recipe_cost_af": 175.0,
		"yield_multiplier": 1,
		"max_storage_af": 400.0,
		"max_io_af_s": 160.0,
		"heat_aura_c": -24.0,
		"heat_radius": 14.0,
		"heat_gen_c_s": 1.0,
		"optimal_min_c": -10.0,
		"optimal_max_c": 35.0,
		"water_mb_per_sec": 25.0,
	},
	"pyro_regulator": {
		"role": "machine",
		"draw_af_s": 30.0,
		"recipe_cost_af": 0.0,
		"yield_multiplier": 1,
		"max_storage_af": 400.0,
		"max_io_af_s": 160.0,
		"heat_aura_c": 26.0,
		"heat_radius": 14.0,
		"heat_gen_c_s": 4.0,
		"optimal_min_c": 30.0,
		"optimal_max_c": 95.0,
	},
}

## Optional linked WaterFlowSystem for wetness, hydro dynamos & water cooling
var water_flow_system: WaterFlowSystem = null

## Shelter volumes keyed by id -> { "center": Vector3, "half_extents": Vector3, "insulation_c": float }
var _shelters: Dictionary = {}
## Thermal emitters keyed by id -> { "type", "pos", "radius", "active" }
var _emitters: Dictionary = {}
## Flux network nodes keyed by id -> Dictionary state
var _flux_nodes: Dictionary = {}
## Fluxduct links: Array of { "a": String, "b": String, "max_rate_af_s": float }
var _fluxducts: Array[Dictionary] = []
## Fluiduct links: Array of { "a": String, "b": String, "max_rate_mb_s": float }
var _fluiducts: Array[Dictionary] = []

var _last_player_state: String = "comfortable"
var current_biome_id: String = "dawnlight_town"
var current_time_of_day_01: float = 0.5


func set_water_flow_system(wfs: WaterFlowSystem) -> void:
	water_flow_system = wfs


# ---------------------------------------------------------------------------
# Biome, Day/Night & Shelter Temperature Simulation
# ---------------------------------------------------------------------------

func normalize_biome_id(biome_id: String) -> String:
	var key: String = biome_id.strip_edges().to_lower().replace(" ", "_").replace("-", "_").replace("/", "_")
	while key.contains("__"):
		key = key.replace("__", "_")
	if BIOME_BASE_TEMPS_C.has(key):
		return key
	if BIOME_ALIASES.has(key):
		return String(BIOME_ALIASES[key])
	return "dawnlight_town"


func get_biome_base_temp_c(biome_id: String) -> float:
	var norm: String = normalize_biome_id(biome_id)
	return float(BIOME_BASE_TEMPS_C.get(norm, COMFORT_TEMP_C))


func get_time_of_day_delta_c(time_of_day_01: float) -> float:
	var t: float = clampf(time_of_day_01, 0.0, 1.0)
	# 0.0 / 1.0 = midnight (-8C), 0.5 = noon (+5C)
	var noon_factor: float = 0.5 * (1.0 - cos(t * TAU))
	return lerpf(NIGHT_SWING_C, NOON_SWING_C, noon_factor)


func register_shelter_volume(shelter_id: String, center: Vector3, half_extents: Vector3, insulation_c: float = DEFAULT_SHELTER_INSULATION_C) -> void:
	_shelters[shelter_id] = {
		"id": shelter_id,
		"center": center,
		"half_extents": Vector3(absf(half_extents.x), absf(half_extents.y), absf(half_extents.z)),
		"insulation_c": maxf(0.0, insulation_c),
	}


func remove_shelter_volume(shelter_id: String) -> bool:
	return _shelters.erase(shelter_id)


func get_shelter_insulation_at(world_pos: Vector3) -> float:
	var best: float = 0.0
	for s_var in _shelters.values():
		var s: Dictionary = s_var
		var c: Vector3 = s["center"] as Vector3
		var h: Vector3 = s["half_extents"] as Vector3
		if absf(world_pos.x - c.x) <= h.x and absf(world_pos.y - c.y) <= h.y and absf(world_pos.z - c.z) <= h.z:
			best = maxf(best, float(s.get("insulation_c", DEFAULT_SHELTER_INSULATION_C)))
	return best


func is_position_sheltered(world_pos: Vector3) -> bool:
	return get_shelter_insulation_at(world_pos) > 0.0


# ---------------------------------------------------------------------------
# Heating, Cooling & Air Conditioner Emitters
# ---------------------------------------------------------------------------

func register_thermal_emitter(emitter_id: String, emitter_type: String, pos: Vector3, custom_radius: float = -1.0, active: bool = true) -> Dictionary:
	var spec: Dictionary = EMITTER_CATALOG.get(emitter_type, EMITTER_CATALOG["campfire"])
	var radius: float = custom_radius if custom_radius > 0.0 else float(spec.get("radius", 8.0))
	var entry: Dictionary = {
		"id": emitter_id,
		"type": emitter_type,
		"pos": pos,
		"radius": radius,
		"active": active,
	}
	_emitters[emitter_id] = entry
	return entry


func set_emitter_active(emitter_id: String, active: bool) -> void:
	if _emitters.has(emitter_id):
		(_emitters[emitter_id] as Dictionary)["active"] = active


func remove_thermal_emitter(emitter_id: String) -> bool:
	return _emitters.erase(emitter_id)


func get_emitter_count() -> int:
	return _emitters.size()


func _move_toward_comfort(temp_c: float, amount_c: float) -> float:
	if amount_c <= 0.0:
		return temp_c
	if temp_c < COMFORT_TEMP_C:
		return minf(COMFORT_TEMP_C, temp_c + amount_c)
	elif temp_c > COMFORT_TEMP_C:
		return maxf(COMFORT_TEMP_C, temp_c - amount_c)
	return temp_c


func get_ambient_temperature_c(
	world_pos: Vector3,
	biome_id: String = "dawnlight_town",
	time_of_day_01: float = 0.5,
	in_shelter: bool = false
) -> float:
	var temp_c: float = get_biome_base_temp_c(biome_id) + get_time_of_day_delta_c(time_of_day_01)

	# 1. Shelter / architecture insulation pulls toward 21C comfort zone.
	var shelter_insul: float = get_shelter_insulation_at(world_pos)
	if in_shelter:
		shelter_insul = maxf(shelter_insul, DEFAULT_SHELTER_INSULATION_C)
	temp_c = _move_toward_comfort(temp_c, shelter_insul)

	# 2. Directional emitters (heating/cooling) + active flux machines/dynamos.
	var regulator_pull_c: float = 0.0
	for e_var in _emitters.values():
		var e: Dictionary = e_var
		if not bool(e.get("active", true)):
			continue
		var etype: String = String(e.get("type", "campfire"))
		var spec: Dictionary = EMITTER_CATALOG.get(etype, {})
		if spec.is_empty():
			continue
		var radius: float = float(e.get("radius", float(spec.get("radius", 8.0))))
		if radius <= 0.0:
			continue
		var dist: float = world_pos.distance_to(e["pos"] as Vector3)
		if dist >= radius:
			continue
		var falloff: float = clampf(1.0 - (dist / radius), 0.0, 1.0)
		var mode: String = String(spec.get("mode", "heat"))
		if mode == "regulate":
			regulator_pull_c += float(spec.get("insulation_c", 18.0)) * falloff
		else:
			temp_c += float(spec.get("delta_c", 0.0)) * falloff

	# Include live thermal aura from running Flux nodes (dynamos, glacial_precipitator, pyro_regulator).
	for n_var in _flux_nodes.values():
		var node: Dictionary = n_var
		if not bool(node.get("running", false)):
			continue
		var aura_c: float = float(node.get("heat_aura_c", 0.0))
		var aura_r: float = float(node.get("heat_radius", 0.0))
		if absf(aura_c) <= 0.01 or aura_r <= 0.0:
			continue
		var dist_n: float = world_pos.distance_to(node["pos"] as Vector3)
		if dist_n >= aura_r:
			continue
		var falloff_n: float = clampf(1.0 - (dist_n / aura_r), 0.0, 1.0)
		temp_c += aura_c * falloff_n

	# 3. Stackable Arcane Air Conditioner regulation toward 21C from either extreme.
	if regulator_pull_c > 0.0:
		temp_c = _move_toward_comfort(temp_c, regulator_pull_c)

	return temp_c


func classify_thermal_state(felt_temp_c: float) -> String:
	if felt_temp_c < 0.0:
		return "freezing"
	if felt_temp_c < 12.0:
		return "cold"
	if felt_temp_c <= 30.0:
		return "comfortable"
	if felt_temp_c <= 40.0:
		return "hot"
	return "overheating"


func get_player_thermal_status(
	world_pos: Vector3,
	biome_id: String = "dawnlight_town",
	time_of_day_01: float = 0.5,
	options: Dictionary = {}
) -> Dictionary:
	var in_shelter: bool = bool(options.get("in_shelter", false))
	var ambient_c: float = get_ambient_temperature_c(world_pos, biome_id, time_of_day_01, in_shelter)

	var wetness: float = clampf(float(options.get("wetness", 0.0)), 0.0, 1.0)
	if wetness <= 0.0 and water_flow_system != null and water_flow_system.is_position_in_water(world_pos):
		wetness = 1.0

	var felt_c: float = ambient_c - (wetness * WETNESS_MAX_COOLING_C)

	# Armor insulation pulls felt temperature toward comfort zone.
	var cold_insul: float = maxf(0.0, float(options.get("cold_insulation", 0.0)))
	var heat_insul: float = maxf(0.0, float(options.get("heat_insulation", 0.0)))
	if felt_c < COMFORT_TEMP_C and cold_insul > 0.0:
		felt_c = minf(COMFORT_TEMP_C, felt_c + cold_insul)
	elif felt_c > COMFORT_TEMP_C and heat_insul > 0.0:
		felt_c = maxf(COMFORT_TEMP_C, felt_c - heat_insul)

	var state: String = classify_thermal_state(felt_c)
	var stamina_mult: float = 1.0
	var hp_drain: float = 0.0
	var hydration_mult: float = 1.0
	var move_mult: float = 1.0

	match state:
		"freezing":
			stamina_mult = 1.55
			hp_drain = 1.8
			hydration_mult = 0.90
			move_mult = 0.85
		"cold":
			stamina_mult = 1.25
			hp_drain = 0.0
			hydration_mult = 0.95
			move_mult = 0.94
		"comfortable":
			stamina_mult = 1.0
			hp_drain = 0.0
			hydration_mult = 1.0
			move_mult = 1.0
		"hot":
			stamina_mult = 1.25
			hp_drain = 0.0
			hydration_mult = 1.45
			move_mult = 0.95
		"overheating":
			stamina_mult = 1.60
			hp_drain = 2.0
			hydration_mult = 2.10
			move_mult = 0.88

	if state != _last_player_state:
		var prev: String = _last_player_state
		_last_player_state = state
		thermal_state_changed.emit(prev, state, felt_c)

	return {
		"state": state,
		"ambient_temp_c": ambient_c,
		"felt_temp_c": felt_c,
		"biome_id": normalize_biome_id(biome_id),
		"sheltered": in_shelter or is_position_sheltered(world_pos),
		"wetness": wetness,
		"stamina_drain_mult": stamina_mult,
		"hp_drain_per_sec": hp_drain,
		"hydration_drain_mult": hydration_mult,
		"move_speed_mult": move_mult,
	}


# ---------------------------------------------------------------------------
# Arcane Flux (AF) Network: Dynamos, Fluxducts, Energy Cells & Machines
# ---------------------------------------------------------------------------

func register_flux_node(node_id: String, node_type: String, pos: Vector3, config: Dictionary = {}) -> Dictionary:
	var spec: Dictionary = FLUX_NODE_CATALOG.get(node_type, {})
	if spec.is_empty():
		return {}
	var node: Dictionary = {
		"id": node_id,
		"type": node_type,
		"role": String(spec.get("role", "machine")),
		"pos": pos,
		"stored_af": float(config.get("stored_af", 0.0)),
		"max_storage_af": float(config.get("max_storage_af", spec.get("max_storage_af", 4000.0))),
		"max_gen_af_s": float(spec.get("max_gen_af_s", 0.0)),
		"draw_af_s": float(spec.get("draw_af_s", 0.0)),
		"max_io_af_s": float(spec.get("max_io_af_s", 200.0)),
		"recipe_cost_af": float(spec.get("recipe_cost_af", 0.0)),
		"yield_multiplier": int(spec.get("yield_multiplier", 1)),
		"heat_aura_c": float(spec.get("heat_aura_c", 0.0)),
		"heat_radius": float(spec.get("heat_radius", 0.0)),
		"heat_gen_c_s": float(spec.get("heat_gen_c_s", 0.0)),
		"optimal_min_c": float(spec.get("optimal_min_c", 20.0)),
		"optimal_max_c": float(spec.get("optimal_max_c", 90.0)),
		"fuel_per_sec": float(spec.get("fuel_per_sec", 0.0)),
		"water_mb_per_sec": float(spec.get("water_mb_per_sec", 0.0)),
		"fuel": float(config.get("fuel", 0.0)),
		"water_mb": float(config.get("water_mb", 0.0)),
		"max_water_mb": float(config.get("max_water_mb", 4000.0)),
		"heat_c": float(config.get("heat_c", COMFORT_TEMP_C)),
		"throttled": false,
		"running": false,
		"efficiency": 1.0,
		"active_job": {},
		"output_inventory": {},
	}
	_flux_nodes[node_id] = node
	return node


func get_flux_node(node_id: String) -> Dictionary:
	if not _flux_nodes.has(node_id):
		return {}
	return _flux_nodes[node_id] as Dictionary


func remove_flux_node(node_id: String) -> bool:
	if not _flux_nodes.has(node_id):
		return false
	_flux_nodes.erase(node_id)
	var kept_flux: Array[Dictionary] = []
	for edge in _fluxducts:
		if String(edge["a"]) != node_id and String(edge["b"]) != node_id:
			kept_flux.append(edge)
	_fluxducts = kept_flux
	var kept_fluid: Array[Dictionary] = []
	for fedge in _fluiducts:
		if String(fedge["a"]) != node_id and String(fedge["b"]) != node_id:
			kept_fluid.append(fedge)
	_fluiducts = kept_fluid
	return true


func add_fuel(node_id: String, amount: float) -> bool:
	if not _flux_nodes.has(node_id) or amount <= 0.0:
		return false
	var node: Dictionary = _flux_nodes[node_id]
	node["fuel"] = float(node.get("fuel", 0.0)) + amount
	return true


func add_water_mb(node_id: String, amount_mb: float) -> bool:
	if not _flux_nodes.has(node_id) or amount_mb <= 0.0:
		return false
	var node: Dictionary = _flux_nodes[node_id]
	var cap: float = float(node.get("max_water_mb", 4000.0))
	node["water_mb"] = minf(cap, float(node.get("water_mb", 0.0)) + amount_mb)
	return true


func queue_machine_job(node_id: String, input_item: String, count: int = 1) -> bool:
	if not _flux_nodes.has(node_id) or count <= 0:
		return false
	var node: Dictionary = _flux_nodes[node_id]
	if String(node.get("role", "")) != "machine":
		return false
	var job: Dictionary = node.get("active_job", {})
	if not job.is_empty() and String(job.get("input_item", "")) == input_item:
		job["remaining"] = int(job.get("remaining", 0)) + count
		node["active_job"] = job
	else:
		node["active_job"] = {
			"input_item": input_item,
			"remaining": count,
			"progress_af": 0.0,
		}
	return true


func connect_fluxduct(node_a: String, node_b: String, max_rate_af_s: float = 200.0) -> bool:
	if node_a == node_b or not _flux_nodes.has(node_a) or not _flux_nodes.has(node_b):
		return false
	for edge in _fluxducts:
		var a: String = String(edge["a"])
		var b: String = String(edge["b"])
		if (a == node_a and b == node_b) or (a == node_b and b == node_a):
			edge["max_rate_af_s"] = maxf(1.0, max_rate_af_s)
			return true
	_fluxducts.append({
		"a": node_a,
		"b": node_b,
		"max_rate_af_s": maxf(1.0, max_rate_af_s),
	})
	return true


func disconnect_fluxduct(node_a: String, node_b: String) -> bool:
	for i in range(_fluxducts.size()):
		var edge: Dictionary = _fluxducts[i]
		var a: String = String(edge["a"])
		var b: String = String(edge["b"])
		if (a == node_a and b == node_b) or (a == node_b and b == node_a):
			_fluxducts.remove_at(i)
			return true
	return false


func connect_fluiduct(node_a: String, node_b: String, max_rate_mb_s: float = 100.0) -> bool:
	if node_a == node_b or not _flux_nodes.has(node_a) or not _flux_nodes.has(node_b):
		return false
	for edge in _fluiducts:
		var a: String = String(edge["a"])
		var b: String = String(edge["b"])
		if (a == node_a and b == node_b) or (a == node_b and b == node_a):
			edge["max_rate_mb_s"] = maxf(1.0, max_rate_mb_s)
			return true
	_fluiducts.append({
		"a": node_a,
		"b": node_b,
		"max_rate_mb_s": maxf(1.0, max_rate_mb_s),
	})
	return true


func _node_cooling_multiplier(node: Dictionary) -> float:
	var mult: float = 1.0
	var pos: Vector3 = node["pos"] as Vector3
	# Flowing water or adjacent water accelerates cooling strongly.
	if water_flow_system != null:
		var flow_speed: float = water_flow_system.get_flow_speed_at(pos)
		if flow_speed > 0.05:
			mult += 2.5
		elif water_flow_system.has_nearby_water(pos, 1):
			mult += 1.5
	# Nearby active glacial_precipitator or cryo_cooler accelerates heat dissipation.
	for e_var in _emitters.values():
		var e: Dictionary = e_var
		if not bool(e.get("active", true)):
			continue
		var etype: String = String(e.get("type", ""))
		if etype == "glacial_precipitator" or etype == "cryo_cooler":
			if pos.distance_to(e["pos"] as Vector3) <= float(e.get("radius", 10.0)):
				mult += 2.0
				break
	for other_var in _flux_nodes.values():
		var other: Dictionary = other_var
		if String(other["id"]) == String(node["id"]):
			continue
		if String(other["type"]) == "glacial_precipitator" and bool(other.get("running", false)):
			if pos.distance_to(other["pos"] as Vector3) <= float(other.get("heat_radius", 14.0)):
				mult += 2.0
				break
	return mult


func _compute_heat_efficiency(node: Dictionary) -> float:
	var h: float = float(node.get("heat_c", COMFORT_TEMP_C))
	var throttled: bool = bool(node.get("throttled", false))
	if h > OVERHEAT_TEMP_C:
		if not throttled:
			node["throttled"] = true
			machine_overheated.emit(String(node["id"]), h)
		return 0.25
	if throttled:
		if h <= OVERHEAT_RECOVERY_TEMP_C:
			node["throttled"] = false
		else:
			return 0.25
	var opt_min: float = float(node.get("optimal_min_c", 20.0))
	var opt_max: float = float(node.get("optimal_max_c", 90.0))
	if h >= opt_min and h <= opt_max:
		return 1.25
	return 1.0


func _resolve_machine_output_name(node_type: String, input_item: String) -> String:
	if node_type == "pulverizer":
		var base: String = input_item.replace("raw_", "").replace("_ore", "")
		return "%s_dust" % base
	if node_type == "induction_smelter":
		var base_s: String = input_item.replace("raw_", "").replace("_dust", "").replace("_ore", "")
		return "%s_ingot" % base_s
	if node_type == "glacial_precipitator":
		return "ice_block"
	return input_item


func tick_flux_network(delta_sec: float) -> Dictionary:
	if delta_sec <= 0.0:
		return {"generated_af": 0.0, "consumed_af": 0.0, "transferred_af": 0.0}

	var total_generated: float = 0.0
	var total_consumed: float = 0.0
	var total_transferred: float = 0.0

	# 1. Fluiduct water distribution & natural water uptake from WaterFlowSystem.
	for n_var in _flux_nodes.values():
		var node: Dictionary = n_var
		if water_flow_system != null and water_flow_system.has_nearby_water(node["pos"] as Vector3, 1):
			var cap_w: float = float(node.get("max_water_mb", 4000.0))
			node["water_mb"] = minf(cap_w, float(node.get("water_mb", 0.0)) + 100.0 * delta_sec)

	for fedge in _fluiducts:
		var na: Dictionary = _flux_nodes.get(String(fedge["a"]), {})
		var nb: Dictionary = _flux_nodes.get(String(fedge["b"]), {})
		if na.is_empty() or nb.is_empty():
			continue
		var wa: float = float(na.get("water_mb", 0.0))
		var wb: float = float(nb.get("water_mb", 0.0))
		var max_move: float = float(fedge.get("max_rate_mb_s", 100.0)) * delta_sec
		if wa > wb:
			var diff: float = minf(max_move, (wa - wb) * 0.5)
			na["water_mb"] = wa - diff
			nb["water_mb"] = minf(float(nb.get("max_water_mb", 4000.0)), wb + diff)
		elif wb > wa:
			var diff2: float = minf(max_move, (wb - wa) * 0.5)
			nb["water_mb"] = wb - diff2
			na["water_mb"] = minf(float(na.get("max_water_mb", 4000.0)), wa + diff2)

	# 2. Dynamos generate Arcane Flux (AF).
	for n_var in _flux_nodes.values():
		var node: Dictionary = n_var
		if String(node.get("role", "")) != "dynamo":
			continue
		var ntype: String = String(node.get("type", ""))
		var eff: float = _compute_heat_efficiency(node)
		node["efficiency"] = eff
		var gen_rate: float = 0.0

		if ntype == "steam_dynamo":
			var fuel_need: float = float(node.get("fuel_per_sec", 1.0)) * delta_sec
			var water_need: float = float(node.get("water_mb_per_sec", 20.0)) * delta_sec
			if float(node.get("fuel", 0.0)) >= fuel_need and float(node.get("water_mb", 0.0)) >= water_need:
				node["fuel"] = float(node["fuel"]) - fuel_need
				node["water_mb"] = float(node["water_mb"]) - water_need
				gen_rate = float(node.get("max_gen_af_s", 80.0))
		elif ntype == "magmatic_dynamo":
			var m_fuel_need: float = float(node.get("fuel_per_sec", 1.2)) * delta_sec
			if float(node.get("fuel", 0.0)) >= m_fuel_need:
				node["fuel"] = float(node["fuel"]) - m_fuel_need
				gen_rate = float(node.get("max_gen_af_s", 140.0))
		elif ntype == "hydro_kinetic_dynamo":
			if water_flow_system != null:
				var flow_speed: float = water_flow_system.get_flow_speed_at(node["pos"] as Vector3)
				if flow_speed > 0.01:
					var speed_factor: float = clampf(flow_speed / WaterFlowSystem.DEFAULT_FLOW_SPEED_MPS, 0.25, 1.0)
					gen_rate = float(node.get("max_gen_af_s", 60.0)) * speed_factor

		if gen_rate > 0.0:
			var produced: float = gen_rate * eff * delta_sec
			var stored: float = float(node.get("stored_af", 0.0))
			var cap: float = float(node.get("max_storage_af", 4000.0))
			var accepted: float = minf(produced, maxf(0.0, cap - stored))
			node["stored_af"] = stored + accepted
			node["running"] = true
			total_generated += accepted
		else:
			node["running"] = false

	# 3. Fluxduct Energy Routing (2 passes so Dynamo -> Energy Cell -> Machine flows smoothly).
	for _pass in range(2):
		for edge in _fluxducts:
			var na: Dictionary = _flux_nodes.get(String(edge["a"]), {})
			var nb: Dictionary = _flux_nodes.get(String(edge["b"]), {})
			if na.is_empty() or nb.is_empty():
				continue
			var rate_budget: float = float(edge.get("max_rate_af_s", 200.0)) * delta_sec
			var transferred: float = _transfer_flux_pair(na, nb, rate_budget)
			total_transferred += transferred

	# 4. Thermal Machines consume Arcane Flux & process recipes.
	for n_var in _flux_nodes.values():
		var node: Dictionary = n_var
		if String(node.get("role", "")) != "machine":
			continue
		var ntype: String = String(node.get("type", ""))
		var eff: float = _compute_heat_efficiency(node)
		node["efficiency"] = eff
		var draw_rate: float = float(node.get("draw_af_s", 30.0))
		var stored_af: float = float(node.get("stored_af", 0.0))

		if ntype == "pyro_regulator":
			var need_af: float = draw_rate * delta_sec
			if stored_af >= need_af * 0.5 and stored_af > 0.0:
				var used: float = minf(stored_af, need_af)
				node["stored_af"] = stored_af - used
				node["running"] = true
				total_consumed += used
			else:
				node["running"] = false
		else:
			var job: Dictionary = node.get("active_job", {})
			var has_job: bool = not job.is_empty() and int(job.get("remaining", 0)) > 0
			var has_water: bool = true
			var water_need_m: float = float(node.get("water_mb_per_sec", 0.0)) * delta_sec
			if water_need_m > 0.0:
				has_water = float(node.get("water_mb", 0.0)) >= water_need_m

			if has_job and has_water and stored_af > 0.0:
				var desired_af: float = draw_rate * eff * delta_sec
				var used_af: float = minf(stored_af, desired_af)
				node["stored_af"] = stored_af - used_af
				if water_need_m > 0.0:
					node["water_mb"] = maxf(0.0, float(node["water_mb"]) - water_need_m)
				node["running"] = true
				total_consumed += used_af

				var recipe_cost: float = maxf(1.0, float(node.get("recipe_cost_af", 200.0)))
				var prog: float = float(job.get("progress_af", 0.0)) + used_af
				while prog >= recipe_cost and int(job.get("remaining", 0)) > 0:
					prog -= recipe_cost
					job["remaining"] = int(job["remaining"]) - 1
					var out_name: String = _resolve_machine_output_name(ntype, String(job.get("input_item", "iron_ore")))
					var out_count: int = int(node.get("yield_multiplier", 1))
					var inv: Dictionary = node.get("output_inventory", {})
					inv[out_name] = int(inv.get(out_name, 0)) + out_count
					node["output_inventory"] = inv
					machine_recipe_completed.emit(String(node["id"]), out_name, out_count)
				job["progress_af"] = prog
				if int(job.get("remaining", 0)) <= 0:
					node["active_job"] = {}
				else:
					node["active_job"] = job
			elif ntype == "glacial_precipitator" and has_water and stored_af >= draw_rate * delta_sec * 0.5:
				# Glacial precipitator can run in continuous cooling-aura mode even without a queued ice job.
				var used_cool: float = minf(stored_af, draw_rate * delta_sec)
				node["stored_af"] = stored_af - used_cool
				node["water_mb"] = maxf(0.0, float(node["water_mb"]) - water_need_m)
				node["running"] = true
				total_consumed += used_cool
			else:
				node["running"] = false

	# 5. Thermodynamic Heat Curve Update (heat buildup + water/cryo dissipation).
	var base_ambient: float = get_biome_base_temp_c(current_biome_id)
	for n_var in _flux_nodes.values():
		var node: Dictionary = n_var
		var h: float = float(node.get("heat_c", base_ambient))
		if bool(node.get("running", false)):
			var heat_gen: float = float(node.get("heat_gen_c_s", 0.0))
			if bool(node.get("throttled", false)):
				heat_gen *= 0.25
			h += heat_gen * delta_sec
		# Passive + water/cryo accelerated cooling toward ambient.
		var cool_mult: float = _node_cooling_multiplier(node)
		var cool_rate: float = 2.2 * cool_mult * delta_sec
		if h > base_ambient:
			h = maxf(base_ambient, h - cool_rate)
		elif h < base_ambient:
			h = minf(base_ambient, h + cool_rate * 0.5)
		node["heat_c"] = h
		# Re-evaluate throttle state after heat update.
		node["efficiency"] = _compute_heat_efficiency(node)

	flux_network_ticked.emit(total_generated, total_consumed)
	return {
		"generated_af": total_generated,
		"consumed_af": total_consumed,
		"transferred_af": total_transferred,
	}


func _role_priority(role: String) -> int:
	# Higher sends to lower: dynamo (3) -> storage (2) -> machine (1)
	if role == "dynamo":
		return 3
	if role == "storage":
		return 2
	return 1


func _transfer_flux_pair(na: Dictionary, nb: Dictionary, rate_budget: float) -> float:
	var pa: int = _role_priority(String(na.get("role", "machine")))
	var pb: int = _role_priority(String(nb.get("role", "machine")))
	var sender: Dictionary = na
	var receiver: Dictionary = nb

	if pa < pb:
		sender = nb
		receiver = na
	elif pa == pb:
		# Equal roles balance energy (e.g. Energy Cell <-> Energy Cell)
		var sa_eq: float = float(na.get("stored_af", 0.0))
		var sb_eq: float = float(nb.get("stored_af", 0.0))
		if absf(sa_eq - sb_eq) < 0.01:
			return 0.0
		if sa_eq > sb_eq:
			sender = na
			receiver = nb
		else:
			sender = nb
			receiver = na
		var half_diff: float = absf(sa_eq - sb_eq) * 0.5
		rate_budget = minf(rate_budget, half_diff)

	var avail: float = float(sender.get("stored_af", 0.0))
	var room: float = maxf(0.0, float(receiver.get("max_storage_af", 0.0)) - float(receiver.get("stored_af", 0.0)))
	var amount: float = minf(rate_budget, minf(avail, room))
	if amount <= 0.0:
		return 0.0
	sender["stored_af"] = avail - amount
	receiver["stored_af"] = float(receiver.get("stored_af", 0.0)) + amount
	return amount


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var emitters_out: Array[Dictionary] = []
	for e_var in _emitters.values():
		var e: Dictionary = e_var
		var p: Vector3 = e["pos"] as Vector3
		emitters_out.append({
			"id": String(e["id"]),
			"type": String(e["type"]),
			"pos": [p.x, p.y, p.z],
			"radius": float(e["radius"]),
			"active": bool(e["active"]),
		})
	var nodes_out: Array[Dictionary] = []
	for n_var in _flux_nodes.values():
		var n: Dictionary = n_var
		var np: Vector3 = n["pos"] as Vector3
		nodes_out.append({
			"id": String(n["id"]),
			"type": String(n["type"]),
			"pos": [np.x, np.y, np.z],
			"stored_af": float(n["stored_af"]),
			"fuel": float(n["fuel"]),
			"water_mb": float(n["water_mb"]),
			"heat_c": float(n["heat_c"]),
			"output_inventory": (n["output_inventory"] as Dictionary).duplicate(true),
		})
	return {
		"current_biome_id": current_biome_id,
		"current_time_of_day_01": current_time_of_day_01,
		"emitters": emitters_out,
		"flux_nodes": nodes_out,
		"fluxducts": _fluxducts.duplicate(true),
		"fluiducts": _fluiducts.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	_emitters.clear()
	_flux_nodes.clear()
	_fluxducts.clear()
	_fluiducts.clear()
	current_biome_id = String(data.get("current_biome_id", "dawnlight_town"))
	current_time_of_day_01 = float(data.get("current_time_of_day_01", 0.5))

	var em_var: Variant = data.get("emitters", [])
	if em_var is Array:
		for item in (em_var as Array):
			if item is Dictionary:
				var ed: Dictionary = item
				var p_arr: Array = ed.get("pos", [0.0, 0.0, 0.0])
				var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
				register_thermal_emitter(String(ed["id"]), String(ed["type"]), pos, float(ed.get("radius", -1.0)), bool(ed.get("active", true)))

	var fn_var: Variant = data.get("flux_nodes", [])
	if fn_var is Array:
		for item in (fn_var as Array):
			if item is Dictionary:
				var nd: Dictionary = item
				var np_arr: Array = nd.get("pos", [0.0, 0.0, 0.0])
				var npos := Vector3(float(np_arr[0]), float(np_arr[1]), float(np_arr[2]))
				var reg: Dictionary = register_flux_node(String(nd["id"]), String(nd["type"]), npos, {
					"stored_af": float(nd.get("stored_af", 0.0)),
					"fuel": float(nd.get("fuel", 0.0)),
					"water_mb": float(nd.get("water_mb", 0.0)),
					"heat_c": float(nd.get("heat_c", COMFORT_TEMP_C)),
				})
				if not reg.is_empty() and nd.get("output_inventory", {}) is Dictionary:
					reg["output_inventory"] = (nd["output_inventory"] as Dictionary).duplicate(true)

	var fd_var: Variant = data.get("fluxducts", [])
	if fd_var is Array:
		for item in (fd_var as Array):
			if item is Dictionary:
				connect_fluxduct(String(item["a"]), String(item["b"]), float(item.get("max_rate_af_s", 200.0)))

	var fl_var: Variant = data.get("fluiducts", [])
	if fl_var is Array:
		for item in (fl_var as Array):
			if item is Dictionary:
				connect_fluiduct(String(item["a"]), String(item["b"]), float(item.get("max_rate_mb_s", 100.0)))
