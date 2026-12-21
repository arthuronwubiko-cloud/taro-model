class_name CreateKineticsSystem
extends Node

## Steampunk Rotational Kinetics System (Stress Units, RPM, Gear Ratios, Mechanical Processing & 3D Mill).
##
## Models a complete mechanical power-transmission network coupled to:
##   - WaterFlowSystem: live flowing water drives Water Wheels & Large Water Wheels;
##     water & lava cells feed Steam Engine boilers.
##   - ThermodynamicsAndFluxSystem: campfire, forge, pyro_regulator, steam_dynamo, and
##     magmatic_dynamo heat sources drive Steam Engine boiler pressure tiers.
##
## Core Mechanics:
##   1. Generators:
##      - hand_crank        : 256 SU @ 32 RPM (manual cranking)
##      - water_wheel       : 256 SU @ 8 RPM  (requires WaterFlowSystem flow_speed > 0)
##      - large_water_wheel : 512 SU @ 4 RPM  (requires WaterFlowSystem flow_speed > 0)
##      - windmill_bearing  : 512..2048 SU @ 8..16 RPM (scales with 8..64 attached sails)
##      - steam_engine      : 4,096..16,384 SU @ 64 RPM (requires water + thermal heat)
##   2. Transmission & Gear Ratios:
##      - shaft, cogwheel (small), large_cogwheel (2:1 step-up & 1:2 step-down on mesh),
##        gearbox (reverses direction), clutch (engages/disengages torque),
##        mechanical_belt (1:1 torque transfer + item conveyor transport).
##   3. Overstress Physics (evaluate_network()):
##      - Each processor consumes stress_impact_per_rpm * abs(rpm) SU.
##      - If total_consumed_su > total_capacity_su on a network, is_overstressed = true
##        and all nodes on that network halt cleanly (rpm = 0) until capacity is added
##        or RPM/load is reduced.
##   4. Mechanical Processors:
##      - mechanical_press     (8 SU/RPM): stamps ingots -> metal sheets
##      - mechanical_mixer     (4 SU/RPM): blends heated brass alloy, culinary dough/syrups,
##                                         and distills NPC Perfume Essences
##      - crushing_wheels      (8 SU/RPM): crushes raw ores -> 2x crushed ore + bonus nugget,
##                                         wheat -> 2x flour
##      - mechanical_saw       (4 SU/RPM): saws logs -> planks, planks -> shafts/cogwheels
##      - mechanical_harvester (2 SU/RPM): harvests mature crops along farm lanes
##   5. 3D Animated Steampunk Mill Visuals (build_steampunk_mill_visuals(parent)):
##      - Headless-safe brass-and-oak Water Wheel, Interlocking Cogwheels, Steam Boiler,
##        and Brass Flywheel rotating live in _process(delta) at actual network RPM.

signal network_evaluated(summary: Dictionary)
signal network_overstressed(network_id: String, capacity_su: float, consumed_su: float)
signal network_recovered(network_id: String, capacity_su: float, consumed_su: float)
signal machine_recipe_completed(node_id: String, recipe_id: String, outputs: Dictionary)
signal belt_item_delivered(belt_id: String, target_node_id: String, item_id: String, count: int)
signal crop_harvested(harvester_id: String, crop_id: String, yield_item: String, count: int)

const MAX_RPM: float = 256.0
const HAND_CRANK_SU: float = 256.0
const HAND_CRANK_RPM: float = 32.0
const WATER_WHEEL_SU: float = 256.0
const WATER_WHEEL_RPM: float = 8.0
const LARGE_WATER_WHEEL_SU: float = 512.0
const LARGE_WATER_WHEEL_RPM: float = 4.0
const WINDMILL_MIN_SAILS: int = 8
const WINDMILL_MAX_SAILS: int = 64
const WINDMILL_MIN_SU: float = 512.0
const WINDMILL_MAX_SU: float = 2048.0
const WINDMILL_MIN_RPM: float = 8.0
const WINDMILL_MAX_RPM: float = 16.0
const STEAM_ENGINE_RPM: float = 64.0
const STEAM_ENGINE_PASSIVE_SU: float = 4096.0
const STEAM_ENGINE_ACTIVE_SU: float = 8192.0
const STEAM_ENGINE_SUPERHEATED_SU: float = 16384.0

const KINETIC_NODE_CATALOG: Dictionary = {
	# Generators
	"hand_crank": {
		"role": "generator",
		"capacity_su": HAND_CRANK_SU,
		"base_rpm": HAND_CRANK_RPM,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"water_wheel": {
		"role": "generator",
		"capacity_su": WATER_WHEEL_SU,
		"base_rpm": WATER_WHEEL_RPM,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"large_water_wheel": {
		"role": "generator",
		"capacity_su": LARGE_WATER_WHEEL_SU,
		"base_rpm": LARGE_WATER_WHEEL_RPM,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"windmill_bearing": {
		"role": "generator",
		"capacity_su": WINDMILL_MIN_SU,
		"base_rpm": WINDMILL_MIN_RPM,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"steam_engine": {
		"role": "generator",
		"capacity_su": STEAM_ENGINE_PASSIVE_SU,
		"base_rpm": STEAM_ENGINE_RPM,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	# Transmission
	"shaft": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"cogwheel": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "small",
	},
	"large_cogwheel": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "large",
	},
	"gearbox": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"clutch": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"mechanical_belt": {
		"role": "transmission",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	# Mechanical Processors
	"mechanical_press": {
		"role": "processor",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 8.0,
		"cog_size": "none",
		"base_work_units": 32.0,
	},
	"mechanical_mixer": {
		"role": "processor",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 4.0,
		"cog_size": "small",
		"base_work_units": 32.0,
		"requires_basin": true,
	},
	"basin": {
		"role": "auxiliary",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 0.0,
		"cog_size": "none",
	},
	"crushing_wheels": {
		"role": "processor",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 8.0,
		"cog_size": "large",
		"base_work_units": 48.0,
		"requires_counter_rotation": true,
	},
	"mechanical_saw": {
		"role": "processor",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 4.0,
		"cog_size": "none",
		"base_work_units": 24.0,
	},
	"mechanical_harvester": {
		"role": "processor",
		"capacity_su": 0.0,
		"base_rpm": 0.0,
		"stress_impact_per_rpm": 2.0,
		"cog_size": "none",
		"base_work_units": 16.0,
	},
}

const PRESS_RECIPES: Dictionary = {
	"iron_ingot": {"id": "press_iron_sheet", "inputs": {"iron_ingot": 1}, "outputs": {"iron_sheet": 1}, "work": 32.0},
	"brass_ingot": {"id": "press_brass_sheet", "inputs": {"brass_ingot": 1}, "outputs": {"brass_sheet": 1}, "work": 32.0},
	"gold_ingot": {"id": "press_gold_sheet", "inputs": {"gold_ingot": 1}, "outputs": {"gold_sheet": 1}, "work": 32.0},
	"copper_ingot": {"id": "press_copper_sheet", "inputs": {"copper_ingot": 1}, "outputs": {"copper_sheet": 1}, "work": 32.0},
}

const MIXER_RECIPES: Dictionary = {
	"brass_ingot": {
		"id": "brass_ingot",
		"inputs": {"copper_ingot": 1, "zinc_ingot": 1},
		"outputs": {"brass_ingot": 2},
		"requires_heat": true,
		"work": 36.0,
	},
	"artisan_dough": {
		"id": "artisan_dough",
		"inputs": {"flour": 2, "water_bucket": 1},
		"outputs": {"artisan_dough": 2},
		"requires_heat": false,
		"work": 24.0,
	},
	"golden_syrup": {
		"id": "golden_syrup",
		"inputs": {"sugar": 2, "honey": 1},
		"outputs": {"golden_syrup": 2},
		"requires_heat": true,
		"work": 28.0,
	},
	"berry_compote": {
		"id": "berry_compote",
		"inputs": {"berries": 2, "sugar": 1},
		"outputs": {"berry_compote": 2},
		"requires_heat": true,
		"work": 24.0,
	},
	"amber_cedar_essence": {
		"id": "amber_cedar_essence",
		"inputs": {"cedar_resin": 1, "amber_oil": 1},
		"outputs": {"amber_cedar_essence": 1},
		"requires_heat": false,
		"work": 32.0,
	},
	"velvet_rose_essence": {
		"id": "velvet_rose_essence",
		"inputs": {"velvet_rose_petals": 1, "moonlight_herb": 1},
		"outputs": {"velvet_rose_essence": 1},
		"requires_heat": false,
		"work": 32.0,
	},
	"sea_salt_bergamot_essence": {
		"id": "sea_salt_bergamot_essence",
		"inputs": {"bergamot_zest": 1, "sea_salt": 1},
		"outputs": {"sea_salt_bergamot_essence": 1},
		"requires_heat": false,
		"work": 32.0,
	},
	"spiced_saffron_essence": {
		"id": "spiced_saffron_essence",
		"inputs": {"saffron_threads": 1, "spiced_musk": 1},
		"outputs": {"spiced_saffron_essence": 1},
		"requires_heat": false,
		"work": 32.0,
	},
	"brass_ozone_essence": {
		"id": "brass_ozone_essence",
		"inputs": {"brass_filings": 1, "spirit_crystal": 1},
		"outputs": {"brass_ozone_essence": 1},
		"requires_heat": true,
		"work": 36.0,
	},
	"whisperwood_pine_essence": {
		"id": "whisperwood_pine_essence",
		"inputs": {"whisperwood_needles": 1, "pine_sap": 1},
		"outputs": {"whisperwood_pine_essence": 1},
		"requires_heat": false,
		"work": 32.0,
	},
}

const CRUSHING_RECIPES: Dictionary = {
	"raw_iron_ore": {
		"id": "crush_iron_ore",
		"inputs": {"raw_iron_ore": 1},
		"outputs": {"crushed_iron_ore": 2, "iron_nugget": 1},
		"work": 48.0,
	},
	"raw_copper_ore": {
		"id": "crush_copper_ore",
		"inputs": {"raw_copper_ore": 1},
		"outputs": {"crushed_copper_ore": 2, "copper_nugget": 1},
		"work": 48.0,
	},
	"raw_gold_ore": {
		"id": "crush_gold_ore",
		"inputs": {"raw_gold_ore": 1},
		"outputs": {"crushed_gold_ore": 2, "gold_nugget": 1},
		"work": 48.0,
	},
	"raw_zinc_ore": {
		"id": "crush_zinc_ore",
		"inputs": {"raw_zinc_ore": 1},
		"outputs": {"crushed_zinc_ore": 2, "zinc_nugget": 1},
		"work": 48.0,
	},
	"wheat": {
		"id": "crush_wheat",
		"inputs": {"wheat": 1},
		"outputs": {"flour": 2, "wheat_seeds": 1},
		"work": 24.0,
	},
}

const SAW_RECIPES: Dictionary = {
	"oak_log": {"id": "saw_oak_planks", "inputs": {"oak_log": 1}, "outputs": {"oak_planks": 4}, "work": 24.0},
	"hardwood_log": {"id": "saw_hardwood_planks", "inputs": {"hardwood_log": 1}, "outputs": {"hardwood_planks": 4}, "work": 24.0},
	"oak_planks": {"id": "saw_shafts", "inputs": {"oak_planks": 1}, "outputs": {"shaft": 2}, "work": 20.0},
	"hardwood_planks": {"id": "saw_wooden_cogwheel", "inputs": {"hardwood_planks": 1}, "outputs": {"cogwheel": 1}, "work": 24.0},
}

## Optional linked systems
var water_flow_system: WaterFlowSystem = null
var thermodynamics_system: ThermodynamicsAndFluxSystem = null
var auto_simulate: bool = true

## Registered kinetic nodes keyed by node_id -> Dictionary
var _nodes: Dictionary = {}
## Bidirectional links: Array of { "a": String, "b": String, "mode": String }
## mode: "auto" (meshes cogwheels, coaxial otherwise), "mesh", "coaxial", "belt"
var _links: Array[Dictionary] = []
## Computed network states keyed by network_id -> Dictionary
var _networks: Dictionary = {}
## Tracks previous overstress state per network_id for edge-triggered signals
var _prev_overstressed: Dictionary = {}
## Registered crops for mechanical_harvester lanes: crop_id -> Dictionary
var _farm_crops: Dictionary = {}

## Aggregate network metrics (updated by evaluate_network())
var total_capacity_su: float = 0.0
var total_consumed_su: float = 0.0
var stress_utilization_pct: float = 0.0
var is_overstressed: bool = false

## 3D Steampunk Mill visuals
const CONVEYOR_TRACK_SPAN_M: float = 3.2
var _visual_root: Node3D = null
var _visual_parts: Dictionary = {}
var _visual_angles_rad: Dictionary = {}
var _visual_node_bindings: Dictionary = {}
var _press_phase_rad: float = 0.0
var _conveyor_items: Array[Dictionary] = []
var _conveyor_rollers: Array[Node3D] = []
var _conveyor_progress: float = 0.0


func set_water_flow_system(wfs: WaterFlowSystem) -> void:
	water_flow_system = wfs


func set_thermodynamics_system(thermo: ThermodynamicsAndFluxSystem) -> void:
	thermodynamics_system = thermo


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if auto_simulate and not _nodes.is_empty():
		tick_kinetics(delta)
	if _visual_root != null and is_instance_valid(_visual_root):
		update_visuals(delta)


# ---------------------------------------------------------------------------
# Node Registration & Topology
# ---------------------------------------------------------------------------

func register_kinetic_node(node_id: String, node_type: String, pos: Vector3 = Vector3.ZERO, config: Dictionary = {}) -> Dictionary:
	var ntype: String = node_type.to_lower()
	var spec: Dictionary = KINETIC_NODE_CATALOG.get(ntype, KINETIC_NODE_CATALOG["shaft"]) as Dictionary
	var entry: Dictionary = {
		"id": node_id,
		"type": ntype,
		"role": String(spec.get("role", "transmission")),
		"pos": pos,
		"cog_size": String(spec.get("cog_size", "none")),
		"stress_impact_per_rpm": float(spec.get("stress_impact_per_rpm", 0.0)),
		"capacity_su": 0.0,
		"consumed_su": 0.0,
		"nominal_rpm": 0.0,
		"rpm": 0.0,
		"running": false,
		"overstressed": false,
		"network_id": "",
		# Generator-specific state
		"crank_time_remaining": float(config.get("crank_time_remaining", 0.0)),
		"sails": clampi(int(config.get("sails", 0)), 0, WINDMILL_MAX_SAILS),
		"water_mb": float(config.get("water_mb", 0.0)),
		"heat_tier_override": int(config.get("heat_tier", 0)),
		"boiler_size": maxi(1, int(config.get("boiler_size", 1))),
		# Transmission-specific state
		"engaged": bool(config.get("engaged", true)),
		"belt_items": [] as Array,
		"belt_target_id": String(config.get("belt_target_id", "")),
		"belt_length_m": maxf(1.0, float(config.get("belt_length_m", 4.0))),
		# Processor-specific state
		"has_basin": bool(config.get("has_basin", ntype == "mechanical_mixer")),
		"heated_override": bool(config.get("heated", false)),
		"paired_counter_rotating": bool(config.get("paired", true)),
		"harvest_radius": maxf(1.0, float(config.get("harvest_radius", 6.0))),
		"job_queue": [] as Array,
		"work_progress": 0.0,
		"output_inventory": {} as Dictionary,
	}
	_nodes[node_id] = entry
	evaluate_network()
	return entry


func remove_kinetic_node(node_id: String) -> bool:
	if not _nodes.erase(node_id):
		return false
	var kept: Array[Dictionary] = []
	for link in _links:
		if String(link.get("a", "")) != node_id and String(link.get("b", "")) != node_id:
			kept.append(link)
	_links = kept
	evaluate_network()
	return true


func get_kinetic_node(node_id: String) -> Dictionary:
	if _nodes.has(node_id):
		return _nodes[node_id] as Dictionary
	return {}


func get_node_count() -> int:
	return _nodes.size()


func connect_nodes(node_a: String, node_b: String, mode: String = "auto") -> bool:
	if node_a == node_b or not _nodes.has(node_a) or not _nodes.has(node_b):
		return false
	var norm_mode: String = mode.to_lower()
	if norm_mode.is_empty():
		norm_mode = "auto"
	for existing in _links:
		var ea: String = String(existing.get("a", ""))
		var eb: String = String(existing.get("b", ""))
		if (ea == node_a and eb == node_b) or (ea == node_b and eb == node_a):
			existing["mode"] = norm_mode
			evaluate_network()
			return true
	_links.append({"a": node_a, "b": node_b, "mode": norm_mode})
	evaluate_network()
	return true


func disconnect_nodes(node_a: String, node_b: String) -> bool:
	var removed: bool = false
	var kept: Array[Dictionary] = []
	for link in _links:
		var ea: String = String(link.get("a", ""))
		var eb: String = String(link.get("b", ""))
		if (ea == node_a and eb == node_b) or (ea == node_b and eb == node_a):
			removed = true
		else:
			kept.append(link)
	if removed:
		_links = kept
		evaluate_network()
	return removed


# ---------------------------------------------------------------------------
# Generator Controls & Environmental Coupling
# ---------------------------------------------------------------------------

func turn_hand_crank(node_id: String, duration_sec: float = 2.0) -> bool:
	if not _nodes.has(node_id):
		return false
	var node: Dictionary = _nodes[node_id]
	if String(node.get("type", "")) != "hand_crank":
		return false
	node["crank_time_remaining"] = maxf(float(node.get("crank_time_remaining", 0.0)), maxf(0.1, duration_sec))
	evaluate_network()
	return true


func set_windmill_sails(node_id: String, sail_count: int) -> bool:
	if not _nodes.has(node_id):
		return false
	var node: Dictionary = _nodes[node_id]
	if String(node.get("type", "")) != "windmill_bearing":
		return false
	node["sails"] = clampi(sail_count, 0, WINDMILL_MAX_SAILS)
	evaluate_network()
	return true


func set_steam_engine_water(node_id: String, water_mb: float) -> bool:
	if not _nodes.has(node_id):
		return false
	var node: Dictionary = _nodes[node_id]
	if String(node.get("type", "")) != "steam_engine":
		return false
	node["water_mb"] = maxf(0.0, water_mb)
	evaluate_network()
	return true


func set_clutch_engaged(node_id: String, engaged: bool) -> bool:
	if not _nodes.has(node_id):
		return false
	var node: Dictionary = _nodes[node_id]
	if String(node.get("type", "")) != "clutch":
		return false
	node["engaged"] = engaged
	evaluate_network()
	return true


func get_water_flow_speed_for_wheel(pos: Vector3) -> float:
	if water_flow_system == null:
		return 0.0
	var direct: float = water_flow_system.get_flow_speed_at(pos)
	if direct > 0.01:
		return direct
	# Check immediately adjacent cells (wheel mounted right beside or above an aqueduct channel)
	var center_cell: Vector3i = water_flow_system.world_to_cell(pos)
	var best: float = 0.0
	var offsets: Array[Vector3i] = [
		Vector3i(0, -1, 0),
		Vector3i(1, 0, 0),
		Vector3i(-1, 0, 0),
		Vector3i(0, 0, 1),
		Vector3i(0, 0, -1),
	]
	for off in offsets:
		var sample_pos: Vector3 = water_flow_system.cell_to_world_center(center_cell + off)
		best = maxf(best, water_flow_system.get_flow_speed_at(sample_pos))
	return best


func get_boiler_heat_tier_at(pos: Vector3, heat_tier_override: int = 0) -> int:
	if heat_tier_override > 0:
		return clampi(heat_tier_override, 1, 3)

	var best_tier: int = 0

	# 1. Check ThermodynamicsAndFluxSystem emitters & running dynamos
	if thermodynamics_system != null:
		var emitters_var: Variant = thermodynamics_system.get("_emitters")
		if emitters_var is Dictionary:
			for e_var in (emitters_var as Dictionary).values():
				if not (e_var is Dictionary):
					continue
				var e: Dictionary = e_var
				if not bool(e.get("active", true)):
					continue
				var epos: Vector3 = e.get("pos", Vector3.ZERO) as Vector3
				var eradius: float = float(e.get("radius", 8.0))
				if pos.distance_to(epos) <= eradius:
					var etype: String = String(e.get("type", ""))
					if etype == "pyro_regulator":
						best_tier = maxi(best_tier, 3)
					elif etype == "forge":
						best_tier = maxi(best_tier, 2)
					elif etype == "campfire":
						best_tier = maxi(best_tier, 1)

		var flux_var: Variant = thermodynamics_system.get("_flux_nodes")
		if flux_var is Dictionary:
			for n_var in (flux_var as Dictionary).values():
				if not (n_var is Dictionary):
					continue
				var fn: Dictionary = n_var
				if not bool(fn.get("running", false)):
					continue
				var fpos: Vector3 = fn.get("pos", Vector3.ZERO) as Vector3
				var fradius: float = maxf(6.0, float(fn.get("heat_radius", 8.0)))
				if pos.distance_to(fpos) <= fradius:
					var ftype: String = String(fn.get("type", ""))
					if ftype == "magmatic_dynamo" or ftype == "pyro_regulator":
						best_tier = maxi(best_tier, 3)
					elif ftype == "steam_dynamo" or ftype == "induction_smelter":
						best_tier = maxi(best_tier, 2)

		# Fallback ambient check (e.g. Obsidian Ashlands geothermal heat)
		if best_tier == 0:
			var amb_c: float = thermodynamics_system.get_ambient_temperature_c(pos, "dawnlight_town", 0.5, false)
			if amb_c >= 48.0:
				best_tier = 2
			elif amb_c >= 36.0:
				best_tier = 1

	# 2. Check WaterFlowSystem for nearby lava or molten_metal cells
	if water_flow_system != null:
		var center_cell: Vector3i = water_flow_system.world_to_cell(pos)
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var c: Vector3i = center_cell + Vector3i(dx, dy, dz)
					var ftype: String = water_flow_system.get_fluid_type(c)
					if ftype == "molten_metal":
						best_tier = maxi(best_tier, 3)
					elif ftype == "lava":
						best_tier = maxi(best_tier, 2)

	return best_tier


func _has_boiler_water(node: Dictionary) -> bool:
	if float(node.get("water_mb", 0.0)) > 0.0:
		return true
	if water_flow_system != null:
		var pos: Vector3 = node.get("pos", Vector3.ZERO) as Vector3
		return water_flow_system.has_nearby_water(pos, 2)
	return false


func compute_generator_output(node: Dictionary) -> Dictionary:
	var ntype: String = String(node.get("type", ""))
	var pos: Vector3 = node.get("pos", Vector3.ZERO) as Vector3

	match ntype:
		"hand_crank":
			if float(node.get("crank_time_remaining", 0.0)) > 0.0:
				return {"capacity_su": HAND_CRANK_SU, "rpm": HAND_CRANK_RPM, "active": true}
			return {"capacity_su": 0.0, "rpm": 0.0, "active": false}

		"water_wheel":
			var flow_speed: float = get_water_flow_speed_for_wheel(pos)
			if flow_speed > 0.01:
				return {"capacity_su": WATER_WHEEL_SU, "rpm": WATER_WHEEL_RPM, "active": true}
			return {"capacity_su": 0.0, "rpm": 0.0, "active": false}

		"large_water_wheel":
			var flow_speed: float = get_water_flow_speed_for_wheel(pos)
			if flow_speed > 0.01:
				return {"capacity_su": LARGE_WATER_WHEEL_SU, "rpm": LARGE_WATER_WHEEL_RPM, "active": true}
			return {"capacity_su": 0.0, "rpm": 0.0, "active": false}

		"windmill_bearing":
			var sails: int = clampi(int(node.get("sails", 0)), 0, WINDMILL_MAX_SAILS)
			if sails < WINDMILL_MIN_SAILS:
				return {"capacity_su": 0.0, "rpm": 0.0, "active": false}
			var t: float = float(sails - WINDMILL_MIN_SAILS) / float(WINDMILL_MAX_SAILS - WINDMILL_MIN_SAILS)
			var su: float = lerpf(WINDMILL_MIN_SU, WINDMILL_MAX_SU, t)
			var rpm: float = lerpf(WINDMILL_MIN_RPM, WINDMILL_MAX_RPM, t)
			return {"capacity_su": su, "rpm": rpm, "active": true}

		"steam_engine":
			if not _has_boiler_water(node):
				return {"capacity_su": 0.0, "rpm": 0.0, "active": false}
			var heat_tier: int = get_boiler_heat_tier_at(pos, int(node.get("heat_tier_override", 0)))
			if heat_tier <= 0:
				return {"capacity_su": 0.0, "rpm": 0.0, "active": false}
			var su: float = STEAM_ENGINE_PASSIVE_SU
			if heat_tier >= 3:
				su = STEAM_ENGINE_SUPERHEATED_SU
			elif heat_tier == 2:
				su = STEAM_ENGINE_ACTIVE_SU
			return {"capacity_su": su, "rpm": STEAM_ENGINE_RPM, "active": true, "heat_tier": heat_tier}

	return {"capacity_su": 0.0, "rpm": 0.0, "active": false}


# ---------------------------------------------------------------------------
# Gear Ratio & Stress Network Solver (evaluate_network())
# ---------------------------------------------------------------------------

func compute_transmission_ratio(from_node: Dictionary, to_node: Dictionary, link_mode: String = "auto") -> float:
	var from_type: String = String(from_node.get("type", ""))
	var to_type: String = String(to_node.get("type", ""))
	var from_cog: String = String(from_node.get("cog_size", "none"))
	var to_cog: String = String(to_node.get("cog_size", "none"))

	# Gearbox reverses rotation direction once on entry (1:1 magnitude)
	if to_type == "gearbox":
		return -1.0

	# Belt and coaxial connections preserve 1:1 speed and same rotation direction
	if link_mode == "coaxial" or link_mode == "belt" or from_type == "mechanical_belt" or to_type == "mechanical_belt":
		return 1.0

	# Meshing cogwheels (default when two cogwheels are linked, or explicit "mesh" mode)
	var is_mesh: bool = (link_mode == "mesh") or (link_mode == "auto" and from_cog != "none" and to_cog != "none")
	if is_mesh and from_cog != "none" and to_cog != "none":
		if from_cog == "large" and to_cog == "small":
			return -2.0  # Authentic 2:1 speed step-up (reversed direction)
		elif from_cog == "small" and to_cog == "large":
			return -0.5  # Authentic 1:2 speed step-down (reversed direction)
		else:
			return -1.0  # Same-size cogwheel mesh reverses direction at 1:1

	return 1.0


func evaluate_network() -> Dictionary:
	# Build adjacency map respecting disengaged clutches
	var adj: Dictionary = {}
	for nid in _nodes.keys():
		adj[nid] = [] as Array

	for link in _links:
		var a: String = String(link.get("a", ""))
		var b: String = String(link.get("b", ""))
		var mode: String = String(link.get("mode", "auto"))
		if not _nodes.has(a) or not _nodes.has(b):
			continue
		var na: Dictionary = _nodes[a]
		var nb: Dictionary = _nodes[b]
		# A disengaged clutch blocks mechanical torque transmission across its edges
		if (String(na.get("type", "")) == "clutch" and not bool(na.get("engaged", true))) \
				or (String(nb.get("type", "")) == "clutch" and not bool(nb.get("engaged", true))):
			continue
		(adj[a] as Array).append({"to": b, "mode": mode})
		(adj[b] as Array).append({"to": a, "mode": mode})

	# Reset per-node computed state
	for nid in _nodes.keys():
		var node: Dictionary = _nodes[nid]
		node["capacity_su"] = 0.0
		node["consumed_su"] = 0.0
		node["nominal_rpm"] = 0.0
		node["rpm"] = 0.0
		node["running"] = false
		node["overstressed"] = false
		node["network_id"] = ""

	# Find connected components
	var visited: Dictionary = {}
	_networks.clear()
	var net_index: int = 0

	total_capacity_su = 0.0
	total_consumed_su = 0.0
	is_overstressed = false

	for start_id_var in _nodes.keys():
		var start_id: String = String(start_id_var)
		if visited.has(start_id):
			continue

		net_index += 1
		var net_id: String = "net_%d" % net_index
		var members: Array[String] = []
		var bfs: Array[String] = [start_id]
		visited[start_id] = true

		while not bfs.is_empty():
			var cur: String = bfs.pop_front()
			members.append(cur)
			(_nodes[cur] as Dictionary)["network_id"] = net_id
			for edge_var in (adj[cur] as Array):
				var edge: Dictionary = edge_var
				var nxt: String = String(edge["to"])
				if not visited.has(nxt):
					visited[nxt] = true
					bfs.append(nxt)

		# 1. Evaluate all active generators in this connected network
		var net_capacity_su: float = 0.0
		var seed_id: String = ""
		var seed_rpm: float = 0.0

		for mid in members:
			var mnode: Dictionary = _nodes[mid]
			if String(mnode.get("role", "")) == "generator":
				var gen: Dictionary = compute_generator_output(mnode)
				var cap: float = float(gen.get("capacity_su", 0.0))
				var grpm: float = float(gen.get("rpm", 0.0))
				mnode["capacity_su"] = cap
				net_capacity_su += cap
				if cap > 0.0 and absf(grpm) > absf(seed_rpm):
					seed_id = mid
					seed_rpm = grpm

		# 2. Propagate RPM & gear ratios from the primary active generator across the network
		if not seed_id.is_empty() and absf(seed_rpm) > 0.0001:
			var prop_visited: Dictionary = {seed_id: true}
			(_nodes[seed_id] as Dictionary)["nominal_rpm"] = clampf(seed_rpm, -MAX_RPM, MAX_RPM)
			var prop_queue: Array[String] = [seed_id]

			while not prop_queue.is_empty():
				var cur_id: String = prop_queue.pop_front()
				var cur_node: Dictionary = _nodes[cur_id]
				var cur_rpm: float = float(cur_node.get("nominal_rpm", 0.0))

				for edge_var in (adj[cur_id] as Array):
					var edge: Dictionary = edge_var
					var nxt_id: String = String(edge["to"])
					if prop_visited.has(nxt_id):
						continue
					prop_visited[nxt_id] = true
					var nxt_node: Dictionary = _nodes[nxt_id]
					var ratio: float = compute_transmission_ratio(cur_node, nxt_node, String(edge["mode"]))
					nxt_node["nominal_rpm"] = clampf(cur_rpm * ratio, -MAX_RPM, MAX_RPM)
					prop_queue.append(nxt_id)

		# 3. Sum stress consumption = stress_impact_per_rpm * abs(nominal_rpm)
		var net_consumed_su: float = 0.0
		for mid in members:
			var mnode: Dictionary = _nodes[mid]
			var nrpm: float = float(mnode.get("nominal_rpm", 0.0))
			var impact: float = float(mnode.get("stress_impact_per_rpm", 0.0))
			var su_draw: float = impact * absf(nrpm)
			mnode["consumed_su"] = su_draw
			net_consumed_su += su_draw

		# 4. Authentic Create Overstress check
		var net_overstressed: bool = net_consumed_su > net_capacity_su + 0.001
		var net_util_pct: float = 0.0
		if net_capacity_su > 0.0:
			net_util_pct = (net_consumed_su / net_capacity_su) * 100.0
		elif net_consumed_su > 0.0:
			net_util_pct = 100.0

		for mid in members:
			var mnode: Dictionary = _nodes[mid]
			var nrpm: float = float(mnode.get("nominal_rpm", 0.0))
			if net_overstressed:
				mnode["overstressed"] = true
				mnode["rpm"] = 0.0
				mnode["running"] = false
			else:
				mnode["overstressed"] = false
				mnode["rpm"] = nrpm
				mnode["running"] = absf(nrpm) > 0.001

		var prev_os: bool = bool(_prev_overstressed.get(net_id, false))
		_prev_overstressed[net_id] = net_overstressed
		if net_overstressed and not prev_os:
			network_overstressed.emit(net_id, net_capacity_su, net_consumed_su)
		elif not net_overstressed and prev_os:
			network_recovered.emit(net_id, net_capacity_su, net_consumed_su)

		_networks[net_id] = {
			"network_id": net_id,
			"members": members,
			"total_capacity_su": net_capacity_su,
			"total_consumed_su": net_consumed_su,
			"stress_utilization_pct": net_util_pct,
			"is_overstressed": net_overstressed,
		}

		total_capacity_su += net_capacity_su
		total_consumed_su += net_consumed_su
		if net_overstressed:
			is_overstressed = true

	if total_capacity_su > 0.0:
		stress_utilization_pct = (total_consumed_su / total_capacity_su) * 100.0
	elif total_consumed_su > 0.0:
		stress_utilization_pct = 100.0
	else:
		stress_utilization_pct = 0.0

	var summary: Dictionary = get_network_summary()
	network_evaluated.emit(summary)
	return summary


func get_network_summary() -> Dictionary:
	return {
		"total_capacity_su": total_capacity_su,
		"total_consumed_su": total_consumed_su,
		"stress_utilization_pct": stress_utilization_pct,
		"is_overstressed": is_overstressed,
		"network_count": _networks.size(),
		"networks": _networks.duplicate(true),
	}


func get_node_network_state(node_id: String) -> Dictionary:
	if not _nodes.has(node_id):
		return {}
	var net_id: String = String((_nodes[node_id] as Dictionary).get("network_id", ""))
	if _networks.has(net_id):
		return (_networks[net_id] as Dictionary).duplicate(true)
	return {}


# ---------------------------------------------------------------------------
# Mechanical Belt Conveyors, Processors & Farm Harvesting
# ---------------------------------------------------------------------------

func add_belt_item(belt_id: String, item_id: String, count: int = 1) -> bool:
	if not _nodes.has(belt_id) or count <= 0:
		return false
	var belt: Dictionary = _nodes[belt_id]
	if String(belt.get("type", "")) != "mechanical_belt":
		return false
	(belt["belt_items"] as Array).append({
		"item_id": item_id,
		"count": count,
		"progress": 0.0,
	})
	return true


func get_belt_items(belt_id: String) -> Array:
	if not _nodes.has(belt_id):
		return []
	return ((_nodes[belt_id] as Dictionary).get("belt_items", []) as Array).duplicate(true)


func register_farm_crop(crop_id: String, pos: Vector3, crop_type: String = "wheat", mature: bool = true) -> Dictionary:
	var entry: Dictionary = {
		"id": crop_id,
		"pos": pos,
		"crop_type": crop_type,
		"mature": mature,
		"harvested": false,
	}
	_farm_crops[crop_id] = entry
	return entry


func queue_machine_job(node_id: String, recipe_or_item: String, count: int = 1) -> bool:
	if not _nodes.has(node_id) or count <= 0:
		return false
	var node: Dictionary = _nodes[node_id]
	var ntype: String = String(node.get("type", ""))
	var recipe: Dictionary = _lookup_machine_recipe(ntype, recipe_or_item)
	if recipe.is_empty():
		return false
	var queue: Array = node["job_queue"]
	for _i in range(count):
		queue.append(recipe.duplicate(true))
	return true


func _lookup_machine_recipe(machine_type: String, key: String) -> Dictionary:
	var k: String = key.to_lower()
	match machine_type:
		"mechanical_press":
			if PRESS_RECIPES.has(k):
				return PRESS_RECIPES[k] as Dictionary
		"mechanical_mixer":
			if MIXER_RECIPES.has(k):
				return MIXER_RECIPES[k] as Dictionary
		"crushing_wheels":
			if CRUSHING_RECIPES.has(k):
				return CRUSHING_RECIPES[k] as Dictionary
		"mechanical_saw":
			if SAW_RECIPES.has(k):
				return SAW_RECIPES[k] as Dictionary
	return {}


func _is_mixer_heated(node: Dictionary) -> bool:
	if bool(node.get("heated_override", false)):
		return true
	var pos: Vector3 = node.get("pos", Vector3.ZERO) as Vector3
	return get_boiler_heat_tier_at(pos, 0) >= 1


func _add_output_item(node: Dictionary, item_id: String, amount: int) -> void:
	var inv: Dictionary = node["output_inventory"]
	inv[item_id] = int(inv.get(item_id, 0)) + amount


func tick_kinetics(delta_sec: float) -> Dictionary:
	if delta_sec <= 0.0:
		return get_network_summary()

	# Decay active hand cranks
	for node_var in _nodes.values():
		var node: Dictionary = node_var
		if String(node.get("type", "")) == "hand_crank":
			var rem: float = float(node.get("crank_time_remaining", 0.0))
			if rem > 0.0:
				node["crank_time_remaining"] = maxf(0.0, rem - delta_sec)

	# Re-evaluate power, gear ratios, and overstress before advancing work
	var summary: Dictionary = evaluate_network()

	# Advance mechanical belts & processors
	for nid_var in _nodes.keys():
		var nid: String = String(nid_var)
		var node: Dictionary = _nodes[nid]
		if not bool(node.get("running", false)) or bool(node.get("overstressed", false)):
			continue
		var abs_rpm: float = absf(float(node.get("rpm", 0.0)))
		if abs_rpm <= 0.001:
			continue

		var ntype: String = String(node.get("type", ""))

		# Mechanical Belt item transport
		if ntype == "mechanical_belt":
			_tick_belt(nid, node, abs_rpm, delta_sec)
			continue

		# Mechanical Harvester lane sweep
		if ntype == "mechanical_harvester":
			_tick_harvester(nid, node)
			continue

		# Mechanical Press, Mixer, Crushing Wheels, Saw
		if String(node.get("role", "")) == "processor":
			_tick_processor(nid, node, ntype, abs_rpm, delta_sec)

	return summary


func _tick_belt(belt_id: String, belt: Dictionary, abs_rpm: float, delta_sec: float) -> void:
	var items: Array = belt["belt_items"]
	if items.is_empty():
		return
	var length_m: float = maxf(1.0, float(belt.get("belt_length_m", 4.0)))
	# Speed scales linearly with RPM (at 32 RPM -> 2.0 m/s)
	var speed_mps: float = abs_rpm * 0.0625
	var dp: float = (speed_mps * delta_sec) / length_m
	var target_id: String = String(belt.get("belt_target_id", ""))
	var remaining: Array = []

	for item_var in items:
		var item: Dictionary = item_var
		item["progress"] = float(item.get("progress", 0.0)) + dp
		if float(item["progress"]) >= 1.0:
			var item_id: String = String(item.get("item_id", ""))
			var cnt: int = int(item.get("count", 1))
			if not target_id.is_empty() and _nodes.has(target_id):
				var target_node: Dictionary = _nodes[target_id]
				if not queue_machine_job(target_id, item_id, cnt):
					_add_output_item(target_node, item_id, cnt)
			else:
				_add_output_item(belt, item_id, cnt)
			belt_item_delivered.emit(belt_id, target_id, item_id, cnt)
		else:
			remaining.append(item)

	belt["belt_items"] = remaining


func _tick_harvester(harvester_id: String, node: Dictionary) -> void:
	var hpos: Vector3 = node.get("pos", Vector3.ZERO) as Vector3
	var radius: float = float(node.get("harvest_radius", 6.0))
	for cid_var in _farm_crops.keys():
		var cid: String = String(cid_var)
		var crop: Dictionary = _farm_crops[cid]
		if bool(crop.get("harvested", false)) or not bool(crop.get("mature", false)):
			continue
		var cpos: Vector3 = crop.get("pos", Vector3.ZERO) as Vector3
		if hpos.distance_to(cpos) <= radius:
			crop["harvested"] = true
			crop["mature"] = false
			var yield_item: String = String(crop.get("crop_type", "wheat"))
			_add_output_item(node, yield_item, 1)
			crop_harvested.emit(harvester_id, cid, yield_item, 1)


func _tick_processor(node_id: String, node: Dictionary, ntype: String, abs_rpm: float, delta_sec: float) -> void:
	var queue: Array = node["job_queue"]
	if queue.is_empty():
		return
	if ntype == "mechanical_mixer" and not bool(node.get("has_basin", true)):
		return
	if ntype == "crushing_wheels" and not bool(node.get("paired_counter_rotating", true)):
		return

	var current_recipe: Dictionary = queue[0] as Dictionary
	if ntype == "mechanical_mixer" and bool(current_recipe.get("requires_heat", false)):
		if not _is_mixer_heated(node):
			return

	var work_needed: float = maxf(1.0, float(current_recipe.get("work", 32.0)))
	node["work_progress"] = float(node.get("work_progress", 0.0)) + abs_rpm * delta_sec

	while float(node["work_progress"]) >= work_needed and not queue.is_empty():
		var done_recipe: Dictionary = queue.pop_front() as Dictionary
		node["work_progress"] = float(node["work_progress"]) - work_needed
		var outputs: Dictionary = done_recipe.get("outputs", {}) as Dictionary
		for out_item_var in outputs.keys():
			var out_item: String = String(out_item_var)
			_add_output_item(node, out_item, int(outputs[out_item]))
		machine_recipe_completed.emit(node_id, String(done_recipe.get("id", "")), outputs.duplicate(true))
		if not queue.is_empty():
			current_recipe = queue[0] as Dictionary
			if ntype == "mechanical_mixer" and bool(current_recipe.get("requires_heat", false)) and not _is_mixer_heated(node):
				break
			work_needed = maxf(1.0, float(current_recipe.get("work", 32.0)))


# ---------------------------------------------------------------------------
# Preset Dawnlight Town Steampunk Mill Setup
# ---------------------------------------------------------------------------

func setup_dawnlight_town_mill(aqueduct_origin: Vector3i = Vector3i(6, 0, 21)) -> Dictionary:
	var wheel_cell: Vector3i = aqueduct_origin + Vector3i(4, 0, 0)
	var wheel_pos: Vector3 = Vector3(float(wheel_cell.x) * 2.0 + 1.0, 0.5, float(wheel_cell.z) * 2.0 + 1.0)
	if water_flow_system != null:
		wheel_pos = water_flow_system.cell_to_world_center(wheel_cell) + Vector3(0.0, 0.5, 0.0)

	register_kinetic_node("town_water_wheel", "water_wheel", wheel_pos)
	register_kinetic_node("town_large_cog", "large_cogwheel", wheel_pos + Vector3(0.0, 0.4, 2.2))
	register_kinetic_node("town_small_cog", "cogwheel", wheel_pos + Vector3(0.0, 0.4, 3.8))
	register_kinetic_node("town_mechanical_press", "mechanical_press", wheel_pos + Vector3(0.0, 0.4, 5.2))

	# Coaxial shaft from water wheel -> large cogwheel, then 2:1 mesh -> small cogwheel -> mechanical press!
	connect_nodes("town_water_wheel", "town_large_cog", "coaxial")
	connect_nodes("town_large_cog", "town_small_cog", "mesh")
	connect_nodes("town_small_cog", "town_mechanical_press", "coaxial")

	# Bind 3D visual pivots to live network nodes
	_visual_node_bindings = {
		"water_wheel": "town_water_wheel",
		"large_cog": "town_large_cog",
		"small_cog": "town_small_cog",
		"flywheel": "town_small_cog",
		"press": "town_mechanical_press",
		"conveyor": "town_small_cog",
	}

	return evaluate_network()


# ---------------------------------------------------------------------------
# 3D Animated Steampunk Mill Visuals (Headless-Safe, Zero Null Meshes)
# ---------------------------------------------------------------------------

func _make_material(albedo: Color, metallic: float = 0.0, roughness: float = 0.6) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func build_steampunk_mill_visuals(parent: Node3D, base_pos: Vector3 = Vector3.INF) -> Node3D:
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
		_visual_root.name = "SteampunkMillVisuals"
		parent.add_child(_visual_root)

	_visual_parts.clear()
	_visual_angles_rad.clear()
	_conveyor_items.clear()
	_conveyor_rollers.clear()
	_conveyor_progress = 0.0

	var origin: Vector3 = base_pos
	if origin == Vector3.INF:
		if _nodes.has("town_water_wheel"):
			origin = (_nodes["town_water_wheel"] as Dictionary).get("pos", Vector3(21.0, 0.0, 43.0)) as Vector3
		elif water_flow_system != null:
			origin = water_flow_system.cell_to_world_center(Vector3i(10, 0, 21))
		else:
			origin = Vector3(21.0, 0.0, 43.0)
		if parent.has_method("get_terrain_height"):
			origin.y = float(parent.call("get_terrain_height", origin.x, origin.z))
		else:
			origin.y = 0.0

	_visual_root.position = origin

	var mat_oak: Material = OmniSurfaceLibrary.get_preset_material("weathered_timber", {"primary_albedo": Color(0.50, 0.34, 0.20, 1.0)})
	var mat_brass: Material = OmniSurfaceLibrary.get_preset_material("brass_clockwork", {"primary_albedo": Color(0.86, 0.68, 0.28, 1.0)})
	var mat_copper: Material = OmniSurfaceLibrary.get_preset_material("brass_clockwork", {"primary_albedo": Color(0.82, 0.44, 0.26, 1.0), "base_roughness": 0.34})
	var mat_iron: Material = OmniSurfaceLibrary.get_preset_material("oil_slick_metal", {"primary_albedo": Color(0.34, 0.36, 0.40, 1.0), "base_roughness": 0.36, "metallic_base": 0.88})
	var mat_stone: Material = OmniSurfaceLibrary.get_preset_material("masonry_stone", {"primary_albedo": Color(0.66, 0.64, 0.59, 1.0), "state_mud_grime": 0.42})

	# 0. Grounded Carved Stone Millstone Terrace & Timber Axle Stanchions (never floats over terrain!)
	var mill_pad := MeshInstance3D.new()
	mill_pad.name = "SteampunkMillFoundation"
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(4.8, 2.2, 4.4)
	mill_pad.mesh = pad_mesh
	mill_pad.position = Vector3(1.5, -1.06, 3.2)
	mill_pad.material_override = mat_stone
	_visual_root.add_child(mill_pad)

	for sz in [-0.72, 0.72]:
		var post := MeshInstance3D.new()
		post.name = "WheelStanchion_%s" % ("N" if sz < 0.0 else "S")
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.26, 1.85, 0.26)
		post.mesh = post_mesh
		post.position = Vector3(0.0, 0.78, sz)
		post.material_override = mat_oak
		_visual_root.add_child(post)

	# 1. Oak & Brass Water Wheel (rotates around Z axis, dipping cleanly into the 0.22m stone canal!)
	var wheel_pivot := Node3D.new()
	wheel_pivot.name = "WaterWheelPivot"
	wheel_pivot.position = Vector3(0.0, 1.48, 0.0)
	_visual_root.add_child(wheel_pivot)

	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "WaterWheelRim"
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 1.35
	rim_mesh.bottom_radius = 1.35
	rim_mesh.height = 0.45
	wheel_rim.mesh = rim_mesh
	wheel_rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wheel_rim.material_override = mat_oak
	wheel_pivot.add_child(wheel_rim)

	for i in range(8):
		var paddle := MeshInstance3D.new()
		paddle.name = "WaterWheelPaddle_%d" % i
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.18, 0.72, 0.52)
		paddle.mesh = pbox
		paddle.material_override = mat_oak
		var angle: float = (float(i) / 8.0) * TAU
		paddle.position = Vector3(cos(angle) * 1.45, sin(angle) * 1.45, 0.0)
		paddle.rotation = Vector3(0.0, 0.0, angle)
		wheel_pivot.add_child(paddle)

	var wheel_hub := MeshInstance3D.new()
	wheel_hub.name = "WaterWheelBrassHub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.32
	hub_mesh.bottom_radius = 0.32
	hub_mesh.height = 0.75
	wheel_hub.mesh = hub_mesh
	wheel_hub.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wheel_hub.material_override = mat_brass
	wheel_pivot.add_child(wheel_hub)

	# 2. Large Cogwheel (interlocking 2:1 step-up gear)
	var large_cog_pivot := Node3D.new()
	large_cog_pivot.name = "LargeCogwheelPivot"
	large_cog_pivot.position = Vector3(0.0, 0.9, 2.2)
	_visual_root.add_child(large_cog_pivot)

	var lcog_disc := MeshInstance3D.new()
	lcog_disc.name = "LargeCogDisc"
	var lcog_mesh := CylinderMesh.new()
	lcog_mesh.top_radius = 0.95
	lcog_mesh.bottom_radius = 0.95
	lcog_mesh.height = 0.22
	lcog_disc.mesh = lcog_mesh
	lcog_disc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lcog_disc.material_override = mat_oak
	large_cog_pivot.add_child(lcog_disc)

	for i in range(12):
		var tooth := MeshInstance3D.new()
		tooth.name = "LargeCogTooth_%d" % i
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.16, 0.24, 0.24)
		tooth.mesh = tbox
		tooth.material_override = mat_brass
		var a: float = (float(i) / 12.0) * TAU
		tooth.position = Vector3(cos(a) * 1.02, sin(a) * 1.02, 0.0)
		tooth.rotation = Vector3(0.0, 0.0, a)
		large_cog_pivot.add_child(tooth)

	# 3. Small Cogwheel (meshed with Large Cogwheel at 2x speed, opposite rotation)
	var small_cog_pivot := Node3D.new()
	small_cog_pivot.name = "SmallCogwheelPivot"
	small_cog_pivot.position = Vector3(1.55, 0.9, 2.2)
	_visual_root.add_child(small_cog_pivot)

	var scog_disc := MeshInstance3D.new()
	scog_disc.name = "SmallCogDisc"
	var scog_mesh := CylinderMesh.new()
	scog_mesh.top_radius = 0.48
	scog_mesh.bottom_radius = 0.48
	scog_mesh.height = 0.22
	scog_disc.mesh = scog_mesh
	scog_disc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	scog_disc.material_override = mat_brass
	small_cog_pivot.add_child(scog_disc)

	for i in range(8):
		var stooth := MeshInstance3D.new()
		stooth.name = "SmallCogTooth_%d" % i
		var stbox := BoxMesh.new()
		stbox.size = Vector3(0.14, 0.18, 0.22)
		stooth.mesh = stbox
		stooth.material_override = mat_iron
		var sa: float = (float(i) / 8.0) * TAU
		stooth.position = Vector3(cos(sa) * 0.54, sin(sa) * 0.54, 0.0)
		stooth.rotation = Vector3(0.0, 0.0, sa)
		small_cog_pivot.add_child(stooth)

	# 4. Copper Steam Boiler + Brass Flywheel
	var boiler := MeshInstance3D.new()
	boiler.name = "SteamBoilerTank"
	var boiler_mesh := CylinderMesh.new()
	boiler_mesh.top_radius = 0.72
	boiler_mesh.bottom_radius = 0.72
	boiler_mesh.height = 2.1
	boiler.mesh = boiler_mesh
	boiler.position = Vector3(2.8, 1.05, 3.6)
	boiler.material_override = mat_copper
	_visual_root.add_child(boiler)

	var flywheel_pivot := Node3D.new()
	flywheel_pivot.name = "BrassFlywheelPivot"
	flywheel_pivot.position = Vector3(2.8, 1.2, 2.45)
	_visual_root.add_child(flywheel_pivot)

	var fw_ring := MeshInstance3D.new()
	fw_ring.name = "BrassFlywheelRim"
	var fw_mesh := TorusMesh.new()
	fw_mesh.inner_radius = 0.56
	fw_mesh.outer_radius = 0.76
	fw_ring.mesh = fw_mesh
	fw_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	fw_ring.material_override = mat_brass
	flywheel_pivot.add_child(fw_ring)

	var fw_spoke := MeshInstance3D.new()
	fw_spoke.name = "BrassFlywheelSpoke"
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(1.25, 0.14, 0.14)
	fw_spoke.mesh = spoke_mesh
	fw_spoke.material_override = mat_iron
	flywheel_pivot.add_child(fw_spoke)

	# 5. Mechanical Press Head
	var press_head := MeshInstance3D.new()
	press_head.name = "MechanicalPressHead"
	var press_mesh := BoxMesh.new()
	press_mesh.size = Vector3(0.75, 0.45, 0.75)
	press_head.mesh = press_mesh
	press_head.position = Vector3(1.55, 1.55, 3.8)
	press_head.material_override = mat_iron
	_visual_root.add_child(press_head)

	# 6. Animated Steampunk Conveyor Belt w/ 5 Gliding Brass/Copper Ingots & Cogs
	var mat_belt: Material = OmniSurfaceLibrary.get_preset_material("character_leather", {"primary_albedo": Color(0.20, 0.18, 0.17, 1.0), "base_roughness": 0.84})
	var conveyor := Node3D.new()
	conveyor.name = "SteampunkConveyorBelt"
	conveyor.position = Vector3(1.55, 0.44, 3.8)
	_visual_root.add_child(conveyor)

	var track := MeshInstance3D.new()
	track.name = "ConveyorBeltTrack"
	var track_mesh := BoxMesh.new()
	track_mesh.size = Vector3(CONVEYOR_TRACK_SPAN_M + 0.44, 0.14, 0.66)
	track.mesh = track_mesh
	track.material_override = mat_belt
	conveyor.add_child(track)

	# Riveted brass side guide rails & grounded support stanchions
	for rz in [-0.36, 0.36]:
		var rail := MeshInstance3D.new()
		rail.name = "ConveyorRail_%s" % ("N" if rz < 0.0 else "S")
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(CONVEYOR_TRACK_SPAN_M + 0.50, 0.18, 0.06)
		rail.mesh = rail_mesh
		rail.position = Vector3(0.0, 0.03, rz)
		rail.material_override = mat_brass
		conveyor.add_child(rail)
	for lx in [-1.55, 0.0, 1.55]:
		var leg := MeshInstance3D.new()
		leg.name = "ConveyorLeg_%.1f" % lx
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.16, 0.44, 0.70)
		leg.mesh = leg_mesh
		leg.position = Vector3(lx, -0.22, 0.0)
		leg.material_override = mat_oak
		conveyor.add_child(leg)

	# Twin rotating iron/brass belt drive rollers
	for rx in [-(CONVEYOR_TRACK_SPAN_M * 0.5 + 0.22), (CONVEYOR_TRACK_SPAN_M * 0.5 + 0.22)]:
		var roller_pivot := Node3D.new()
		roller_pivot.name = "ConveyorRoller_%s" % ("L" if rx < 0.0 else "R")
		roller_pivot.position = Vector3(rx, 0.0, 0.0)
		conveyor.add_child(roller_pivot)
		var roller_mi := MeshInstance3D.new()
		roller_mi.name = "RollerCylinder"
		var r_cyl := CylinderMesh.new()
		r_cyl.top_radius = 0.12
		r_cyl.bottom_radius = 0.12
		r_cyl.height = 0.78
		r_cyl.radial_segments = 10
		roller_mi.mesh = r_cyl
		roller_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		roller_mi.material_override = mat_iron
		roller_pivot.add_child(roller_mi)
		_conveyor_rollers.append(roller_pivot)

	# 5 Gliding Brass/Copper Ingots & Stamped Brass Cogs along the belt
	var item_count: int = 5
	for ii in range(item_count):
		var item_node := Node3D.new()
		item_node.name = "ConveyorIngot_%d" % ii
		var base_u: float = float(ii) / float(item_count)
		var start_x: float = lerpf(-CONVEYOR_TRACK_SPAN_M * 0.5, CONVEYOR_TRACK_SPAN_M * 0.5, base_u)
		item_node.position = Vector3(start_x, 0.14, 0.0)
		conveyor.add_child(item_node)

		var is_cog: bool = (ii % 3 == 2)
		var is_copper: bool = (ii % 2 == 1)
		if is_cog:
			var cog_mi := MeshInstance3D.new()
			cog_mi.name = "StampedBrassCog"
			var cog_cyl := CylinderMesh.new()
			cog_cyl.top_radius = 0.18
			cog_cyl.bottom_radius = 0.18
			cog_cyl.height = 0.08
			cog_cyl.radial_segments = 8
			cog_mi.mesh = cog_cyl
			cog_mi.material_override = mat_brass
			item_node.add_child(cog_mi)
		else:
			var ingot_mi := MeshInstance3D.new()
			ingot_mi.name = "CopperIngotMesh" if is_copper else "BrassIngotMesh"
			var ingot_box := BoxMesh.new()
			ingot_box.size = Vector3(0.32, 0.11, 0.18)
			ingot_mi.mesh = ingot_box
			ingot_mi.material_override = mat_copper if is_copper else mat_brass
			item_node.add_child(ingot_mi)

		_conveyor_items.append({
			"node": item_node,
			"base_u": base_u,
			"is_cog": is_cog,
		})

	_visual_parts = {
		"water_wheel": wheel_pivot,
		"large_cog": large_cog_pivot,
		"small_cog": small_cog_pivot,
		"flywheel": flywheel_pivot,
		"press": press_head,
		"conveyor": conveyor,
	}
	_visual_angles_rad = {
		"water_wheel": 0.0,
		"large_cog": 0.0,
		"small_cog": 0.0,
		"flywheel": 0.0,
	}

	return _visual_root


func update_visuals(delta_sec: float) -> void:
	if delta_sec <= 0.0 or _visual_root == null or not is_instance_valid(_visual_root):
		return

	var default_rpms: Dictionary = {
		"water_wheel": WATER_WHEEL_RPM,
		"large_cog": WATER_WHEEL_RPM,
		"small_cog": -WATER_WHEEL_RPM * 2.0,
		"flywheel": -WATER_WHEEL_RPM * 2.0,
		"press": -WATER_WHEEL_RPM * 2.0,
		"conveyor": -WATER_WHEEL_RPM * 2.0,
	}

	for part_key in ["water_wheel", "large_cog", "small_cog", "flywheel"]:
		var pivot: Node3D = _visual_parts.get(part_key, null) as Node3D
		if pivot == null or not is_instance_valid(pivot):
			continue
		var rpm: float = _resolve_visual_rpm(part_key, float(default_rpms[part_key]))
		var d_rad: float = (rpm / 60.0) * TAU * delta_sec
		var new_angle: float = float(_visual_angles_rad.get(part_key, 0.0)) + d_rad
		_visual_angles_rad[part_key] = new_angle
		pivot.rotation.z = new_angle

	var press_head: Node3D = _visual_parts.get("press", null) as Node3D
	if press_head != null and is_instance_valid(press_head):
		var press_rpm: float = absf(_resolve_visual_rpm("press", absf(float(default_rpms["press"]))))
		if press_rpm > 0.001:
			_press_phase_rad += (press_rpm / 60.0) * TAU * delta_sec
			press_head.position.y = 1.35 + 0.25 * absf(sin(_press_phase_rad))

	var conveyor_rpm: float = absf(_resolve_visual_rpm("conveyor", absf(float(default_rpms["conveyor"]))))
	if conveyor_rpm > 0.001:
		var belt_cycles_per_sec: float = (conveyor_rpm / 60.0) * 0.45
		_conveyor_progress += belt_cycles_per_sec * delta_sec
		var roller_d_rad: float = (conveyor_rpm / 60.0) * TAU * delta_sec
		for roller in _conveyor_rollers:
			if roller != null and is_instance_valid(roller):
				roller.rotation.z -= roller_d_rad
		for item_entry in _conveyor_items:
			var item_node: Node3D = item_entry.get("node", null) as Node3D
			if item_node == null or not is_instance_valid(item_node):
				continue
			var u: float = fposmod(float(item_entry["base_u"]) + _conveyor_progress, 1.0)
			item_node.position.x = lerpf(-CONVEYOR_TRACK_SPAN_M * 0.5, CONVEYOR_TRACK_SPAN_M * 0.5, u)
			if bool(item_entry.get("is_cog", false)):
				item_node.rotation.y += roller_d_rad * 0.5


func _resolve_visual_rpm(part_key: String, fallback_rpm: float) -> float:
	var bound_id: String = String(_visual_node_bindings.get(part_key, ""))
	if not bound_id.is_empty() and _nodes.has(bound_id):
		return float((_nodes[bound_id] as Dictionary).get("rpm", 0.0))
	return fallback_rpm


func get_visual_angle_rad(part_key: String) -> float:
	return float(_visual_angles_rad.get(part_key, 0.0))


func get_conveyor_item_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for entry in _conveyor_items:
		var n: Node3D = entry.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			out.append(n)
	return out


func get_conveyor_progress() -> float:
	return _conveyor_progress


func get_visual_root() -> Node3D:
	return _visual_root


# ---------------------------------------------------------------------------
# Serialization
# ---------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var nodes_out: Array[Dictionary] = []
	for nid_var in _nodes.keys():
		var n: Dictionary = _nodes[nid_var]
		var p: Vector3 = n.get("pos", Vector3.ZERO) as Vector3
		nodes_out.append({
			"id": String(n.get("id", "")),
			"type": String(n.get("type", "shaft")),
			"pos": [p.x, p.y, p.z],
			"sails": int(n.get("sails", 0)),
			"water_mb": float(n.get("water_mb", 0.0)),
			"heat_tier_override": int(n.get("heat_tier_override", 0)),
			"engaged": bool(n.get("engaged", true)),
			"output_inventory": (n.get("output_inventory", {}) as Dictionary).duplicate(true),
		})
	return {
		"nodes": nodes_out,
		"links": _links.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	_nodes.clear()
	_links.clear()
	_networks.clear()
	_prev_overstressed.clear()
	var nodes_var: Variant = data.get("nodes", [])
	if nodes_var is Array:
		for item in (nodes_var as Array):
			if item is Dictionary:
				var nd: Dictionary = item
				var pa: Array = nd.get("pos", [0.0, 0.0, 0.0]) as Array
				var pos := Vector3(
					float(pa[0]) if pa.size() > 0 else 0.0,
					float(pa[1]) if pa.size() > 1 else 0.0,
					float(pa[2]) if pa.size() > 2 else 0.0
				)
				var cfg: Dictionary = {
					"sails": int(nd.get("sails", 0)),
					"water_mb": float(nd.get("water_mb", 0.0)),
					"heat_tier": int(nd.get("heat_tier_override", 0)),
					"engaged": bool(nd.get("engaged", true)),
				}
				var created: Dictionary = register_kinetic_node(String(nd.get("id", "")), String(nd.get("type", "shaft")), pos, cfg)
				var inv: Variant = nd.get("output_inventory", {})
				if inv is Dictionary:
					created["output_inventory"] = (inv as Dictionary).duplicate(true)
	var links_var: Variant = data.get("links", [])
	if links_var is Array:
		for l_var in (links_var as Array):
			if l_var is Dictionary:
				var ld: Dictionary = l_var
				connect_nodes(String(ld.get("a", "")), String(ld.get("b", "")), String(ld.get("mode", "auto")))
	evaluate_network()
