class_name HarvestCraftSystem
extends Node

## Full HarvestCraft (1 & 2) Agricultural, Foraging, Apiculture, Trapping & Culinary System (§8)
## Integrated with Serene Seasons crop-growth modifiers and Spice of Life dietary milestones.

signal garden_harvested(garden_id: String, drops: Array)
signal crop_harvested(crop_id: String, qty: int)
signal tree_harvested(tree_id: String, item_id: String)
signal meal_cooked(recipe_id: String, output_id: String, qty: int)
signal dietary_milestone_unlocked(unique_meals: int, bonus_hp: float, bonus_stamina: float)

const CATALOG_PATH: String = "res://data/harvestcraft_catalog.json"

var catalog: Dictionary = {}
var pantry: Dictionary = {} # item_id -> int
var planted_crops: Array[Dictionary] = []
var orchard_trees: Array[Dictionary] = []
var bark_trees: Array[Dictionary] = []
var apiaries: Array[Dictionary] = []
var active_traps: Array[Dictionary] = []
var eaten_unique_meals: Dictionary = {} # meal_id -> true
var current_season: String = "spring"
var greenhouse_active: bool = false
var berries_balance: int = 500


func _ready() -> void:
	load_catalog()


func load_catalog() -> void:
	if not catalog.is_empty():
		return
	var f := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		catalog = parsed as Dictionary


func add_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	pantry[item_id] = int(pantry.get(item_id, 0)) + qty


func get_item_count(item_id: String) -> int:
	return int(pantry.get(item_id, 0))


func get_garden_for_biome(biome: String) -> String:
	load_catalog()
	var gardens: Dictionary = catalog.get("wild_gardens", {}) as Dictionary
	var b_lower: String = biome.to_lower()
	for g_id: Variant in gardens.keys():
		var g_key: String = str(g_id)
		var spec: Dictionary = gardens[g_key] as Dictionary
		var biomes: Array = spec.get("biomes", []) as Array
		if b_lower in biomes:
			return g_key
	return "windy_garden"


func harvest_wild_garden(garden_id: String, rng_seed: int = 0) -> Array[String]:
	load_catalog()
	var gardens: Dictionary = catalog.get("wild_gardens", {}) as Dictionary
	var out: Array[String] = []
	if not gardens.has(garden_id):
		return out
	var spec: Dictionary = gardens[garden_id] as Dictionary
	var pool: Array = spec.get("drops", []) as Array
	if pool.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	var count: int = mini(3, pool.size())
	for i in range(count):
		var picked: String = str(pool[rng.randi_range(0, pool.size() - 1)])
		add_item(picked, 1)
		out.append(picked)
	garden_harvested.emit(garden_id, out)
	return out


func plant_crop(crop_id: String, pos: Vector3) -> Dictionary:
	load_catalog()
	var spec: Dictionary = _find_crop_spec(crop_id)
	if spec.is_empty():
		return {}
	var plot: Dictionary = {
		"crop_id": crop_id,
		"position": pos,
		"stage": 0,
		"max_stage": int(spec.get("stages", 4)),
		"elapsed": 0.0,
		"growth_seconds": float(spec.get("growth_seconds", 40.0)),
		"seasons": spec.get("seasons", ["spring", "summer", "autumn"]),
	}
	planted_crops.append(plot)
	return plot


func plant_orchard_tree(tree_id: String, pos: Vector3) -> Dictionary:
	load_catalog()
	var trees: Array = catalog.get("fruit_trees", []) as Array
	for item: Variant in trees:
		if item is Dictionary and str((item as Dictionary).get("id", "")) == tree_id:
			var spec: Dictionary = item as Dictionary
			var rec: Dictionary = {
				"tree_id": tree_id,
				"fruit_id": str(spec.get("fruit_id", "apple")),
				"position": pos,
				"regrow_seconds": float(spec.get("regrow_seconds", 75.0)),
				"timer": float(spec.get("regrow_seconds", 75.0)), # Starts ready
				"ready": true,
			}
			orchard_trees.append(rec)
			return rec
	return {}


func plant_bark_tree(tree_id: String, pos: Vector3) -> Dictionary:
	load_catalog()
	var trees: Array = catalog.get("bark_trees", []) as Array
	for item: Variant in trees:
		if item is Dictionary and str((item as Dictionary).get("id", "")) == tree_id:
			var spec: Dictionary = item as Dictionary
			var rec: Dictionary = {
				"tree_id": tree_id,
				"harvest_item": str(spec.get("harvest_item", "cinnamon_bark")),
				"position": pos,
				"regrow_seconds": float(spec.get("regrow_seconds", 90.0)),
				"timer": float(spec.get("regrow_seconds", 90.0)),
				"ready": true,
				"non_destructive": bool(spec.get("non_destructive", true)),
			}
			bark_trees.append(rec)
			return rec
	return {}


func harvest_orchard_tree(index: int) -> String:
	if index < 0 or index >= orchard_trees.size():
		return ""
	var rec: Dictionary = orchard_trees[index]
	if not bool(rec.get("ready", false)):
		return ""
	var fid: String = str(rec.get("fruit_id", ""))
	rec["ready"] = false
	rec["timer"] = 0.0
	add_item(fid, 2)
	tree_harvested.emit(str(rec.get("tree_id", "")), fid)
	return fid


func harvest_bark_tree(index: int) -> String:
	if index < 0 or index >= bark_trees.size():
		return ""
	var rec: Dictionary = bark_trees[index]
	if not bool(rec.get("ready", false)):
		return ""
	var hid: String = str(rec.get("harvest_item", ""))
	rec["ready"] = false
	rec["timer"] = 0.0
	add_item(hid, 2)
	tree_harvested.emit(str(rec.get("tree_id", "")), hid)
	return hid


func harvest_wild_beehive() -> Array[String]:
	load_catalog()
	var api: Dictionary = catalog.get("apiculture", {}) as Dictionary
	var drops: Array = api.get("wild_beehive_drops", ["honeycomb", "beeswax", "queen_bee"]) as Array
	var out: Array[String] = []
	for d: Variant in drops:
		var item_id: String = str(d)
		add_item(item_id, 1)
		out.append(item_id)
	return out


func place_apiary(pos: Vector3, has_queen: bool = true) -> Dictionary:
	load_catalog()
	var api: Dictionary = catalog.get("apiculture", {}) as Dictionary
	var rec: Dictionary = {
		"position": pos,
		"has_queen": has_queen,
		"cycle_seconds": float(api.get("apiary_cycle_seconds", 60.0)),
		"timer": 0.0,
		"pollination_radius": float(api.get("pollination_radius", 8.0)),
		"pollination_mult": float(api.get("pollination_growth_mult", 1.35)),
	}
	apiaries.append(rec)
	return rec


func place_trap(trap_type: String, bait_id: String, pos: Vector3) -> Dictionary:
	load_catalog()
	var traps: Dictionary = catalog.get("traps", {}) as Dictionary
	if not traps.has(trap_type):
		return {}
	var spec: Dictionary = traps[trap_type] as Dictionary
	var rec: Dictionary = {
		"trap_type": trap_type,
		"bait_id": bait_id,
		"position": pos,
		"cycle_seconds": float(spec.get("cycle_seconds", 50.0)),
		"timer": 0.0,
		"bait_remaining": 3,
	}
	active_traps.append(rec)
	return rec


func tick_simulation(delta_seconds: float) -> void:
	load_catalog()
	var dt: float = maxf(0.0, delta_seconds)
	# 1. Crops (with Serene Seasons + Apiary pollination multiplier)
	for plot: Dictionary in planted_crops:
		var max_s: int = int(plot.get("max_stage", 4))
		if int(plot.get("stage", 0)) >= max_s:
			continue
		var seasons: Array = plot.get("seasons", []) as Array
		var season_mult: float = 1.0 if (greenhouse_active or current_season in seasons) else 0.35
		var poll_mult: float = _get_pollination_mult(plot.get("position", Vector3.ZERO) as Vector3)
		var elapsed: float = float(plot.get("elapsed", 0.0)) + dt * season_mult * poll_mult
		plot["elapsed"] = elapsed
		var total_t: float = maxf(1.0, float(plot.get("growth_seconds", 40.0)))
		plot["stage"] = mini(max_s, int(floor((elapsed / total_t) * float(max_s))))

	# 2. Perennial Fruit & Bark Trees
	for rec: Dictionary in orchard_trees:
		if not bool(rec.get("ready", false)):
			rec["timer"] = float(rec.get("timer", 0.0)) + dt
			if float(rec["timer"]) >= float(rec.get("regrow_seconds", 75.0)):
				rec["ready"] = true
	for rec: Dictionary in bark_trees:
		if not bool(rec.get("ready", false)):
			rec["timer"] = float(rec.get("timer", 0.0)) + dt
			if float(rec["timer"]) >= float(rec.get("regrow_seconds", 90.0)):
				rec["ready"] = true

	# 3. Apiaries
	var api_spec: Dictionary = catalog.get("apiculture", {}) as Dictionary
	var api_outs: Array = api_spec.get("apiary_outputs", ["honey_jar", "beeswax"]) as Array
	for ap: Dictionary in apiaries:
		if not bool(ap.get("has_queen", false)):
			continue
		ap["timer"] = float(ap.get("timer", 0.0)) + dt
		var cyc: float = maxf(1.0, float(ap.get("cycle_seconds", 60.0)))
		if float(ap["timer"]) >= cyc:
			ap["timer"] = float(ap["timer"]) - cyc
			for out_v: Variant in api_outs:
				add_item(str(out_v), 1)

	# 4. Baited Ground & Water Traps
	var traps_spec: Dictionary = catalog.get("traps", {}) as Dictionary
	for tr: Dictionary in active_traps:
		if int(tr.get("bait_remaining", 0)) <= 0:
			continue
		tr["timer"] = float(tr.get("timer", 0.0)) + dt
		var cyc: float = maxf(1.0, float(tr.get("cycle_seconds", 50.0)))
		if float(tr["timer"]) >= cyc:
			tr["timer"] = float(tr["timer"]) - cyc
			tr["bait_remaining"] = int(tr["bait_remaining"]) - 1
			var t_type: String = str(tr.get("trap_type", "ground_trap"))
			var b_id: String = str(tr.get("bait_id", "grain_bait"))
			var t_def: Dictionary = traps_spec.get(t_type, {}) as Dictionary
			var baits_map: Dictionary = t_def.get("baits", {}) as Dictionary
			var pool: Array = baits_map.get(b_id, []) as Array
			if not pool.is_empty():
				add_item(str(pool[0]), 1)


func harvest_crop(index: int) -> int:
	if index < 0 or index >= planted_crops.size():
		return 0
	var plot: Dictionary = planted_crops[index]
	if int(plot.get("stage", 0)) < int(plot.get("max_stage", 4)):
		return 0
	var cid: String = str(plot.get("crop_id", ""))
	plot["stage"] = 0
	plot["elapsed"] = 0.0
	add_item(cid, 2)
	crop_harvested.emit(cid, 2)
	return 2


func cook_recipe(recipe_id: String) -> Dictionary:
	load_catalog()
	var recipes: Array = catalog.get("recipes", []) as Array
	for r: Variant in recipes:
		if not (r is Dictionary):
			continue
		var rec: Dictionary = r as Dictionary
		if str(rec.get("id", "")) != recipe_id:
			continue
		var inputs: Dictionary = rec.get("inputs", {}) as Dictionary
		for req_k: Variant in inputs.keys():
			var item_k: String = str(req_k)
			if get_item_count(item_k) < int(inputs[req_k]):
				return {"ok": false, "reason": "missing_ingredient", "missing": item_k}
		for req_k: Variant in inputs.keys():
			var item_k: String = str(req_k)
			pantry[item_k] = get_item_count(item_k) - int(inputs[req_k])
		var out_id: String = str(rec.get("output", recipe_id))
		var qty: int = int(rec.get("qty", 1))
		add_item(out_id, qty)
		meal_cooked.emit(recipe_id, out_id, qty)
		return {"ok": true, "output": out_id, "qty": qty, "station": str(rec.get("station", ""))}
	return {"ok": false, "reason": "unknown_recipe"}


func eat_meal(meal_id: String) -> Dictionary:
	load_catalog()
	if get_item_count(meal_id) <= 0:
		return {"ok": false, "reason": "not_in_pantry"}
	pantry[meal_id] = get_item_count(meal_id) - 1
	var was_new: bool = not eaten_unique_meals.has(meal_id)
	eaten_unique_meals[meal_id] = true
	var bonus: Dictionary = get_spice_of_life_bonuses()
	if was_new:
		var count: int = eaten_unique_meals.size()
		var milestones: Array = catalog.get("spice_of_life_milestones", []) as Array
		for m: Variant in milestones:
			if m is Dictionary and int((m as Dictionary).get("unique_meals", 0)) == count:
				dietary_milestone_unlocked.emit(
					count,
					float((m as Dictionary).get("bonus_max_hp", 0.0)),
					float((m as Dictionary).get("bonus_max_stamina", 0.0))
				)
	return {
		"ok": true,
		"meal_id": meal_id,
		"unique_meals_eaten": eaten_unique_meals.size(),
		"bonuses": bonus,
	}


func get_spice_of_life_bonuses() -> Dictionary:
	load_catalog()
	var count: int = eaten_unique_meals.size()
	var hp_bonus: float = 0.0
	var stam_bonus: float = 0.0
	var milestones: Array = catalog.get("spice_of_life_milestones", []) as Array
	for m: Variant in milestones:
		if m is Dictionary and count >= int((m as Dictionary).get("unique_meals", 0)):
			hp_bonus = maxf(hp_bonus, float((m as Dictionary).get("bonus_max_hp", 0.0)))
			stam_bonus = maxf(stam_bonus, float((m as Dictionary).get("bonus_max_stamina", 0.0)))
	return {"bonus_max_hp": hp_bonus, "bonus_max_stamina": stam_bonus, "unique_meals": count}


func buy_from_market(item_id: String) -> Dictionary:
	load_catalog()
	var offers: Array = catalog.get("market_offers", []) as Array
	for o: Variant in offers:
		if o is Dictionary and str((o as Dictionary).get("item_id", "")) == item_id:
			var price: int = int((o as Dictionary).get("price_berries", 20))
			if berries_balance < price:
				return {"ok": false, "reason": "insufficient_berries", "price": price}
			berries_balance -= price
			add_item(item_id, 1)
			return {"ok": true, "item_id": item_id, "remaining_berries": berries_balance}
	return {"ok": false, "reason": "not_sold_in_market"}


func _find_crop_spec(crop_id: String) -> Dictionary:
	var crops: Array = catalog.get("crops", []) as Array
	for c: Variant in crops:
		if c is Dictionary and str((c as Dictionary).get("id", "")) == crop_id:
			return c as Dictionary
	return {}


func _get_pollination_mult(pos: Vector3) -> float:
	var best: float = 1.0
	for ap: Dictionary in apiaries:
		if not bool(ap.get("has_queen", false)):
			continue
		var ap_pos: Vector3 = ap.get("position", Vector3.ZERO) as Vector3
		if pos.distance_to(ap_pos) <= float(ap.get("pollination_radius", 8.0)):
			best = maxf(best, float(ap.get("pollination_mult", 1.35)))
	return best
