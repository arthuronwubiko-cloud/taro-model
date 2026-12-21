class_name JobCraftingSystem
extends Node

## Taros Starting Jobs, Multi-Tier Crafting, ARK-Style Workstation Storage,
## Liftable/Stealable Workstations & Modular Shelter Building System.
##
## Guarantees:
## - 6 Starting Jobs (blacksmith, mason, alchemist, shipwright, tailor, arcanist)
## - ZERO level locks: every recipe is craftable at Level 1+ if materials are present.
## - ARK-style internal storage on every workstation (`station_inventory`).
## - Village workstations can be lifted/stolen (fires `workstation_lifted` and lowers rep).
## - Placed workstations fire `workstation_placed` so VillagerTradeSystem updates nearby NPCs.
## - Stylized non-blocky medieval/fantasy visuals using existing Quaternius & PolyHaven GLBs.

signal job_selected(job_id: String, job_data: Dictionary)
signal workstation_placed(station: Dictionary)
signal workstation_lifted(station: Dictionary, was_stolen: bool, reputation_delta: float)
signal shelter_piece_placed(piece: Dictionary)
signal item_crafted(recipe_id: String, quality_tier: int, quality_name: String, station_id: String)
signal station_inventory_changed(station_uid: String)
signal crafting_event(message: String)
signal reputation_changed(new_reputation: float, delta: float, reason: String)
signal profession_leveled_up(job_id: String, new_level: int, perks: Dictionary)

const CATALOG_PATH := "res://data/jobs_and_crafting_catalog.json"
const THEFT_REPUTATION_PENALTY := -15.0
const STATION_PROXIMITY_RADIUS := 6.5
const SNAP_GRID_SIZE := 4.0
const MAX_STACK := 5000
const MATERIAL_WEIGHT_MULT := 0.25
const ARCHITECTURAL_PIECE_IDS: Array[String] = [
	"arch_gothic_archway",
	"arch_vaulted_corridor",
	"arch_grand_double_door",
	"arch_stained_glass_window",
	"arch_grand_staircase",
	"arch_battlement_parapet",
	"arch_fluted_column",
	"arch_cloister_roof",
	"arch_stone_bridge",
	"arch_floating_chandelier"
]

var starting_jobs: Array[Dictionary] = []
var jobs_by_id: Dictionary = {}
var workstation_defs: Array[Dictionary] = []
var workstation_defs_by_id: Dictionary = {}
var recipes: Array[Dictionary] = []
var recipes_by_id: Dictionary = {}
var quality_tiers: Array[Dictionary] = []
var village_spawns: Array[Dictionary] = []
var profession_items: Array[Dictionary] = []
var profession_items_by_id: Dictionary = {}

var selected_job_id: String = "blacksmith"
var crafting_xp: int = 0
var job_mastery_xp: Dictionary = {}
var unlocked_blueprints: Array[String] = []
var local_reputation: float = 0.0

## Active world workstations: Array of Dictionary:
## { uid, station_id, name, pos: Vector3, rot_y: float, owner: "village"|"player",
##   stolen: bool, label: String, station_inventory: Dictionary, node: Node3D }
var world_workstations: Array[Dictionary] = []

## Workstations currently carried in the player's inventory (crafted or lifted/stolen)
var carried_workstations: Array[Dictionary] = []

## Placed shelter pieces & Job Houses in the world
var placed_shelter_pieces: Array[Dictionary] = []

## Owned shelter/house blueprints ready to place (recipe_id -> count)
var owned_shelter_pieces: Dictionary = {}

## Crafted goods counter (output_id -> count)
var crafted_items: Dictionary = {}

## Optional links (set by main.gd or tests)
var combat_and_crafting: CombatAndCraftingSystem = null
var progression: ProgressionSystem = null
var audio_manager: AudioManager = null

## Local fallback material bag used only when combat_and_crafting is null (unit tests)
var _standalone_materials: Dictionary = {}
var _next_uid: int = 1
var _catalog_loaded: bool = false


func _ready() -> void:
	ensure_catalog_loaded()


func ensure_catalog_loaded() -> void:
	if _catalog_loaded:
		return
	_catalog_loaded = true
	if not FileAccess.file_exists(CATALOG_PATH):
		push_warning("JobCraftingSystem: catalog missing at %s" % CATALOG_PATH)
		return
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		push_warning("JobCraftingSystem: invalid JSON in %s" % CATALOG_PATH)
		return
	var data: Dictionary = parsed

	quality_tiers.clear()
	for qv in data.get("quality_tiers", []):
		if qv is Dictionary:
			quality_tiers.append(qv as Dictionary)

	starting_jobs.clear()
	jobs_by_id.clear()
	for jv in data.get("starting_jobs", []):
		if jv is Dictionary:
			var jd: Dictionary = jv
			starting_jobs.append(jd)
			jobs_by_id[String(jd.get("id", ""))] = jd

	workstation_defs.clear()
	workstation_defs_by_id.clear()
	for wv in data.get("workstations", []):
		if wv is Dictionary:
			var wd: Dictionary = wv
			workstation_defs.append(wd)
			workstation_defs_by_id[String(wd.get("id", ""))] = wd

	recipes.clear()
	recipes_by_id.clear()
	for rv in data.get("recipes", []):
		if rv is Dictionary:
			var rd: Dictionary = rv
			recipes.append(rd)
			recipes_by_id[String(rd.get("id", ""))] = rd

	village_spawns.clear()
	for sv in data.get("village_workstation_spawns", []):
		if sv is Dictionary:
			village_spawns.append(sv as Dictionary)

	profession_items.clear()
	profession_items_by_id.clear()
	for pv in data.get("profession_items", []):
		if pv is Dictionary:
			var pd: Dictionary = pv
			profession_items.append(pd)
			profession_items_by_id[String(pd.get("id", ""))] = pd


# ---------------------------------------------------------------------------
# Starting Jobs API (used by @startup-ui World Creation & Character Creator)
# ---------------------------------------------------------------------------

func get_starting_jobs() -> Array[Dictionary]:
	ensure_catalog_loaded()
	return starting_jobs.duplicate(true)


func get_starting_job(job_id: String) -> Dictionary:
	ensure_catalog_loaded()
	var key: String = job_id.strip_edges().to_lower()
	if jobs_by_id.has(key):
		return (jobs_by_id[key] as Dictionary).duplicate(true)
	return {}


func select_starting_job(job_id: String, grant_starter_kit: bool = true) -> bool:
	ensure_catalog_loaded()
	var key: String = job_id.strip_edges().to_lower()
	if not jobs_by_id.has(key):
		return false
	selected_job_id = key
	var job_data: Dictionary = jobs_by_id[key]

	if progression != null:
		progression.line_of_work = String(job_data.get("name", "Blacksmith"))

	for bp in job_data.get("starter_blueprints", []):
		var bp_id: String = String(bp)
		if not unlocked_blueprints.has(bp_id):
			unlocked_blueprints.append(bp_id)

	if grant_starter_kit:
		var mats: Dictionary = job_data.get("starter_materials", {})
		for mat_name in mats.keys():
			_add_player_material(String(mat_name), int(mats[mat_name]))
		var ws_id: String = String(job_data.get("workstation_id", ""))
		if not ws_id.is_empty() and workstation_defs_by_id.has(ws_id):
			var already_has := false
			for cw in carried_workstations:
				if String(cw.get("station_id", "")) == ws_id:
					already_has = true
					break
			if not already_has:
				carried_workstations.append(_make_carried_entry(ws_id, false, "player"))

	job_selected.emit(selected_job_id, job_data.duplicate(true))
	crafting_event.emit("Starting Job set: %s (%s)" % [
		String(job_data.get("name", key)),
		String(job_data.get("workstation_name", ""))
	])
	return true


func get_job_mastery_level(job_id: String = "") -> int:
	var key: String = selected_job_id if job_id.is_empty() else job_id.strip_edges().to_lower()
	var xp: int = int(job_mastery_xp.get(key, 0))
	return clampi(1 + int(xp / 100), 1, 20)


func get_profession_items(job_id: String = "") -> Array[Dictionary]:
	ensure_catalog_loaded()
	var key: String = job_id.strip_edges().to_lower()
	if key.is_empty() or key == "all":
		return profession_items.duplicate(true)
	var out: Array[Dictionary] = []
	for item in profession_items:
		if String(item.get("profession", "")) == key:
			out.append(item.duplicate(true))
	return out


func get_profession_mastery_perks(job_id: String = "") -> Dictionary:
	var key: String = selected_job_id if job_id.is_empty() else job_id.strip_edges().to_lower()
	var lvl: int = get_job_mastery_level(key)
	var title: String = "Apprentice"
	if lvl >= 16:
		title = "Grandmaster"
	elif lvl >= 11:
		title = "Master"
	elif lvl >= 6:
		title = "Artisan"
	elif lvl >= 3:
		title = "Journeyman"
	return {
		"job_id": key,
		"level": lvl,
		"title": title,
		"quality_bonus": float(lvl - 1) * 0.12,
		"bonus_yield_chance": minf(0.50, float(lvl - 1) * 0.03),
		"craft_speed_mult": 1.0 + float(lvl - 1) * 0.04
	}


func grant_profession_xp(job_id: String, amount: int, reason: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok": false, "leveled_up": false}
	var key: String = job_id.strip_edges().to_lower()
	var old_lvl: int = get_job_mastery_level(key)
	job_mastery_xp[key] = int(job_mastery_xp.get(key, 0)) + amount
	crafting_xp += amount
	var new_lvl: int = get_job_mastery_level(key)
	var leveled: bool = new_lvl > old_lvl
	var perks: Dictionary = get_profession_mastery_perks(key)
	if leveled:
		profession_leveled_up.emit(key, new_lvl, perks)
		crafting_event.emit("%s leveled up to Lv.%d (%s)!" % [key.capitalize(), new_lvl, String(perks.get("title", ""))])
	elif not reason.is_empty():
		crafting_event.emit("+%d %s XP (%s)" % [amount, key.capitalize(), reason])
	return {"ok": true, "job_id": key, "old_level": old_lvl, "new_level": new_lvl, "leveled_up": leveled, "perks": perks}


func get_crafting_level() -> int:
	return clampi(1 + int(crafting_xp / 120), 1, 20)


# ---------------------------------------------------------------------------
# Player Material Abstraction (bridges CombatAndCraftingSystem cleanly)
# ---------------------------------------------------------------------------

func _add_player_material(item_name: String, qty: int) -> void:
	if qty <= 0:
		return
	if combat_and_crafting != null:
		combat_and_crafting.add_material(item_name, qty)
	else:
		_standalone_materials[item_name] = int(_standalone_materials.get(item_name, 0)) + qty


func _get_player_material(item_name: String) -> int:
	if combat_and_crafting != null:
		return combat_and_crafting.get_material(item_name)
	return int(_standalone_materials.get(item_name, 0))


func _consume_player_material(item_name: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if combat_and_crafting != null:
		return combat_and_crafting.consume_material(item_name, qty)
	var cur: int = int(_standalone_materials.get(item_name, 0))
	if cur < qty:
		return false
	_standalone_materials[item_name] = cur - qty
	return true


func get_player_materials_snapshot() -> Dictionary:
	if combat_and_crafting != null:
		return combat_and_crafting.materials.duplicate(true)
	return _standalone_materials.duplicate(true)


# ---------------------------------------------------------------------------
# Workstations API (used by @villager-trades, UI & player interaction)
# ---------------------------------------------------------------------------

func get_workstations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ws in world_workstations:
		out.append(_public_station_dict(ws))
	return out


func get_workstation(station_uid: String) -> Dictionary:
	var ws: Dictionary = _find_station_ref(station_uid)
	if ws.is_empty():
		return {}
	return _public_station_dict(ws)


func get_workstation_def(station_id: String) -> Dictionary:
	ensure_catalog_loaded()
	if workstation_defs_by_id.has(station_id):
		return (workstation_defs_by_id[station_id] as Dictionary).duplicate(true)
	return {}


func get_carried_workstations() -> Array[Dictionary]:
	return carried_workstations.duplicate(true)


func find_nearest_workstation(pos: Vector3, max_dist: float = STATION_PROXIMITY_RADIUS) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for ws in world_workstations:
		var wp: Vector3 = ws.get("pos", Vector3.ZERO)
		var d: float = wp.distance_to(pos)
		if d <= best_d:
			best_d = d
			best = ws
	if best.is_empty():
		return {}
	var pub: Dictionary = _public_station_dict(best)
	pub["distance"] = best_d
	return pub


func spawn_village_workstations(parent_node: Node3D = null, world: Node = null) -> Array[Dictionary]:
	ensure_catalog_loaded()
	var spawned: Array[Dictionary] = []
	for sp in village_spawns:
		var sid: String = String(sp.get("station_id", ""))
		var arr: Array = sp.get("pos", [0.0, 0.0, 0.0])
		var px: float = float(arr[0]) if arr.size() > 0 else 0.0
		var py: float = float(arr[1]) if arr.size() > 1 else 0.0
		var pz: float = float(arr[2]) if arr.size() > 2 else 0.0
		if world != null and world.has_method("get_terrain_height"):
			py = float(world.call("get_terrain_height", px, pz))
		var rot_y: float = float(sp.get("rot_y", 0.0))
		var label: String = String(sp.get("label", ""))
		var st: Dictionary = place_workstation(sid, Vector3(px, py, pz), rot_y, "village", parent_node, world, label)
		if not st.is_empty():
			spawned.append(st)
	return spawned


func place_workstation(
	station_id: String,
	pos: Vector3,
	rot_y: float = 0.0,
	owner: String = "player",
	parent_node: Node3D = null,
	world: Node = null,
	custom_label: String = "",
	initial_storage: Dictionary = {},
	stolen: bool = false
) -> Dictionary:
	ensure_catalog_loaded()
	if not workstation_defs_by_id.has(station_id):
		return {}
	var def: Dictionary = workstation_defs_by_id[station_id]
	var place_pos: Vector3 = pos
	if world != null and world.has_method("get_terrain_height"):
		place_pos.y = maxf(place_pos.y, float(world.call("get_terrain_height", place_pos.x, place_pos.z)))

	var uid: String = "ws_%s_%d" % [station_id, _next_uid]
	_next_uid += 1

	var storage: Dictionary = {}
	if not initial_storage.is_empty():
		storage = initial_storage.duplicate(true)
	else:
		var starter: Dictionary = def.get("starter_storage", {})
		storage = starter.duplicate(true)

	var ws: Dictionary = {
		"uid": uid,
		"station_id": station_id,
		"name": String(def.get("name", station_id)),
		"job_id": String(def.get("job_id", "")),
		"label": custom_label if not custom_label.is_empty() else String(def.get("name", station_id)),
		"pos": place_pos,
		"rot_y": rot_y,
		"owner": owner,
		"stolen": stolen,
		"station_inventory": storage,
		"node": null
	}

	if parent_node != null:
		var node: StaticBody3D = build_workstation_node(ws)
		parent_node.add_child(node)
		node.global_position = place_pos
		node.rotation.y = rot_y
		ws["node"] = node

	world_workstations.append(ws)
	var pub: Dictionary = _public_station_dict(ws)
	workstation_placed.emit(pub)
	crafting_event.emit("Placed %s%s." % [String(ws["name"]), " [Stolen]" if stolen else ""])
	return pub


func lift_workstation(station_uid: String) -> Dictionary:
	var idx: int = -1
	for i in range(world_workstations.size()):
		if String(world_workstations[i].get("uid", "")) == station_uid:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "reason": "Workstation not found."}

	var ws: Dictionary = world_workstations[idx]
	world_workstations.remove_at(idx)

	var node_obj: Variant = ws.get("node", null)
	if node_obj is Node and is_instance_valid(node_obj):
		(node_obj as Node).queue_free()

	var was_stolen: bool = String(ws.get("owner", "player")) == "village"
	var rep_delta: float = 0.0
	if was_stolen:
		rep_delta = THEFT_REPUTATION_PENALTY
		local_reputation += rep_delta
		reputation_changed.emit(local_reputation, rep_delta, "Stole %s" % String(ws.get("name", "workstation")))

	var carried: Dictionary = {
		"station_id": String(ws.get("station_id", "")),
		"name": String(ws.get("name", "")),
		"owner": "player" if not was_stolen else "village",
		"stolen": was_stolen or bool(ws.get("stolen", false)),
		"station_inventory": (ws.get("station_inventory", {}) as Dictionary).duplicate(true)
	}
	carried_workstations.append(carried)

	var pub: Dictionary = _public_station_dict(ws)
	pub["stolen"] = bool(carried["stolen"])
	workstation_lifted.emit(pub, was_stolen, rep_delta)
	_play_sfx("interact")

	if was_stolen:
		crafting_event.emit("STOLE %s! (Reputation %.0f) — Nearby villagers noticed!" % [String(ws["name"]), rep_delta])
	else:
		crafting_event.emit("Lifted %s into inventory." % String(ws["name"]))
	return {"ok": true, "station": pub, "was_stolen": was_stolen, "reputation_delta": rep_delta}


func place_carried_workstation(
	index: int,
	pos: Vector3,
	rot_y: float = 0.0,
	parent_node: Node3D = null,
	world: Node = null
) -> Dictionary:
	if index < 0 or index >= carried_workstations.size():
		return {"ok": false, "reason": "No carried workstation at index."}
	var item: Dictionary = carried_workstations[index]
	carried_workstations.remove_at(index)
	var st: Dictionary = place_workstation(
		String(item.get("station_id", "")),
		pos,
		rot_y,
		"player",
		parent_node,
		world,
		String(item.get("name", "")),
		item.get("station_inventory", {}),
		bool(item.get("stolen", false))
	)
	return {"ok": not st.is_empty(), "station": st}


# ---------------------------------------------------------------------------
# ARK-Style Workstation Internal Inventory API
# ---------------------------------------------------------------------------

func get_station_inventory(station_uid: String) -> Dictionary:
	var ws: Dictionary = _find_station_ref(station_uid)
	if ws.is_empty():
		return {}
	return (ws.get("station_inventory", {}) as Dictionary).duplicate(true)


func deposit_to_station(station_uid: String, item_name: String, qty: int) -> bool:
	if qty <= 0:
		return false
	var ws: Dictionary = _find_station_ref(station_uid)
	if ws.is_empty():
		return false
	var inv: Dictionary = ws["station_inventory"]
	var cur: int = int(inv.get(item_name, 0))
	var deposit_qty: int = mini(qty, maxi(0, MAX_STACK - cur))
	if deposit_qty <= 0:
		return false
	if not _consume_player_material(item_name, deposit_qty):
		return false
	inv[item_name] = cur + deposit_qty
	station_inventory_changed.emit(station_uid)
	return true


func get_stack_weight(_item_name: String, qty: int, base_unit_weight: float = 1.0) -> float:
	return maxf(0.0, float(qty) * base_unit_weight * MATERIAL_WEIGHT_MULT)


func get_station_total_weight(station_uid: String) -> float:
	var ws: Dictionary = _find_station_ref(station_uid)
	if ws.is_empty():
		return 0.0
	var total := 0.0
	var inv: Dictionary = ws.get("station_inventory", {})
	for item_k in inv.keys():
		total += get_stack_weight(String(item_k), int(inv[item_k]))
	return total


func withdraw_from_station(station_uid: String, item_name: String, qty: int) -> bool:
	if qty <= 0:
		return false
	var ws: Dictionary = _find_station_ref(station_uid)
	if ws.is_empty():
		return false
	var inv: Dictionary = ws["station_inventory"]
	var cur: int = int(inv.get(item_name, 0))
	if cur < qty:
		return false
	inv[item_name] = cur - qty
	if int(inv[item_name]) <= 0:
		inv.erase(item_name)
	_add_player_material(item_name, qty)
	station_inventory_changed.emit(station_uid)
	return true


func get_combined_material_count(item_name: String, station_uid: String = "") -> int:
	var total: int = _get_player_material(item_name)
	if not station_uid.is_empty():
		var ws: Dictionary = _find_station_ref(station_uid)
		if not ws.is_empty():
			var inv: Dictionary = ws.get("station_inventory", {})
			total += int(inv.get(item_name, 0))
	return total


# ---------------------------------------------------------------------------
# Crafting API (ZERO level locks + ARK station-first consumption + Resonance)
# ---------------------------------------------------------------------------

func get_recipes(category: String = "") -> Array[Dictionary]:
	ensure_catalog_loaded()
	if category.is_empty() or category == "all":
		return recipes.duplicate(true)
	var out: Array[Dictionary] = []
	for r in recipes:
		if String(r.get("category", "")) == category:
			out.append(r.duplicate(true))
	return out


func can_craft(recipe_id: String, station_uid: String = "", use_station_inventory: bool = true) -> Dictionary:
	ensure_catalog_loaded()
	if not recipes_by_id.has(recipe_id):
		return {"ok": false, "reason": "Unknown recipe.", "missing": {}}
	var recipe: Dictionary = recipes_by_id[recipe_id]
	var cost: Dictionary = recipe.get("cost", {})
	var missing: Dictionary = {}
	var sid_for_inv: String = station_uid if use_station_inventory else ""
	for mat_name in cost.keys():
		var need: int = int(cost[mat_name])
		var have: int = get_combined_material_count(String(mat_name), sid_for_inv)
		if have < need:
			missing[String(mat_name)] = need - have
	# Intentionally ZERO level locks — reachable at ANY level (Lv 1+) with materials!
	return {
		"ok": missing.is_empty(),
		"reason": "" if missing.is_empty() else "Missing materials.",
		"missing": missing,
		"required_level": 1
	}


func preview_quality_tier(recipe_id: String, station_uid: String = "", use_infused_shard: bool = false) -> Dictionary:
	ensure_catalog_loaded()
	var score: float = 0.0
	var recipe: Dictionary = recipes_by_id.get(recipe_id, {})
	var rec_job: String = String(recipe.get("job_id", ""))
	if not rec_job.is_empty() and rec_job == selected_job_id:
		score += 1.0 # Starting Job resonance bonus
	score += float(get_job_mastery_level(rec_job) - 1) * 0.28
	if not station_uid.is_empty():
		var ws: Dictionary = _find_station_ref(station_uid)
		if not ws.is_empty():
			var rec_station: String = String(recipe.get("station_id", ""))
			if rec_station.is_empty() or String(ws.get("station_id", "")) == rec_station:
				score += 0.65
	if use_infused_shard:
		score += 1.25
	var tier_idx: int = clampi(int(floor(score)), 0, 3)
	if tier_idx < quality_tiers.size():
		return (quality_tiers[tier_idx] as Dictionary).duplicate(true)
	return {"tier": tier_idx, "id": "common", "name": "Common", "multiplier": 1.0}


func craft_recipe(
	recipe_id: String,
	station_uid: String = "",
	use_infused_shard: bool = false,
	use_station_inventory: bool = true
) -> Dictionary:
	var check: Dictionary = can_craft(recipe_id, station_uid, use_station_inventory)
	if not bool(check.get("ok", false)):
		return check

	var recipe: Dictionary = recipes_by_id[recipe_id]
	var shard_used: bool = false
	if use_infused_shard:
		if get_combined_material_count("Spirit Crystal", station_uid if use_station_inventory else "") >= 1:
			_consume_from_station_then_player("Spirit Crystal", 1, station_uid, use_station_inventory)
			shard_used = true

	var cost: Dictionary = recipe.get("cost", {})
	for mat_name in cost.keys():
		var need: int = int(cost[mat_name])
		_consume_from_station_then_player(String(mat_name), need, station_uid, use_station_inventory)

	var quality: Dictionary = preview_quality_tier(recipe_id, station_uid, shard_used)
	var q_tier: int = int(quality.get("tier", 0))
	var q_name: String = String(quality.get("name", "Common"))

	var xp_base: int = int(recipe.get("xp_reward", 20))
	var rec_job: String = String(recipe.get("job_id", selected_job_id))
	var xp_bonus: float = 1.15 if rec_job == selected_job_id else 1.0
	var xp_gain: int = int(round(float(xp_base) * xp_bonus))
	crafting_xp += xp_gain
	job_mastery_xp[rec_job] = int(job_mastery_xp.get(rec_job, 0)) + xp_gain

	var out_type: String = String(recipe.get("output_type", "item"))
	var out_id: String = String(recipe.get("output_id", recipe_id))
	match out_type:
		"workstation":
			carried_workstations.append(_make_carried_entry(out_id, false, "player"))
		"shelter", "job_house":
			owned_shelter_pieces[out_id] = int(owned_shelter_pieces.get(out_id, 0)) + 1
		_:
			crafted_items[out_id] = int(crafted_items.get(out_id, 0)) + 1

	var used_station_id: String = ""
	if not station_uid.is_empty():
		var ws: Dictionary = _find_station_ref(station_uid)
		used_station_id = String(ws.get("station_id", ""))
		station_inventory_changed.emit(station_uid)

	item_crafted.emit(recipe_id, q_tier, q_name, used_station_id)
	_play_sfx("craft")
	crafting_event.emit("Crafted [%s] %s (+%d Crafting XP)" % [q_name, String(recipe.get("name", recipe_id)), xp_gain])
	return {
		"ok": true,
		"recipe_id": recipe_id,
		"output_type": out_type,
		"output_id": out_id,
		"quality_tier": q_tier,
		"quality_name": q_name,
		"quality_multiplier": float(quality.get("multiplier", 1.0)),
		"xp_gained": xp_gain,
		"infused": shard_used
	}


func _consume_from_station_then_player(item_name: String, qty: int, station_uid: String, use_station: bool) -> void:
	var remaining: int = qty
	if use_station and not station_uid.is_empty():
		var ws: Dictionary = _find_station_ref(station_uid)
		if not ws.is_empty():
			var inv: Dictionary = ws["station_inventory"]
			var in_station: int = int(inv.get(item_name, 0))
			if in_station > 0:
				var take: int = mini(in_station, remaining)
				inv[item_name] = in_station - take
				if int(inv[item_name]) <= 0:
					inv.erase(item_name)
				remaining -= take
	if remaining > 0:
		_consume_player_material(item_name, remaining)


# ---------------------------------------------------------------------------
# ARK-Style Modular Shelter Building & Job House Placement
# ---------------------------------------------------------------------------

func get_architectural_pieces() -> Array[Dictionary]:
	ensure_catalog_loaded()
	var out: Array[Dictionary] = []
	for pid in ARCHITECTURAL_PIECE_IDS:
		if recipes_by_id.has(pid):
			out.append((recipes_by_id[pid] as Dictionary).duplicate(true))
	return out


func snap_shelter_position(piece_id: String, raw_pos: Vector3, _yaw: float = 0.0) -> Vector3:
	var snapped_x: float = round(raw_pos.x / SNAP_GRID_SIZE) * SNAP_GRID_SIZE
	var snapped_z: float = round(raw_pos.z / SNAP_GRID_SIZE) * SNAP_GRID_SIZE
	var snapped_y: float = raw_pos.y
	if piece_id == "shelter_roof" or piece_id == "arch_cloister_roof":
		snapped_y = raw_pos.y + 3.2
	elif piece_id == "arch_floating_chandelier":
		snapped_y = raw_pos.y + 3.8
	return Vector3(snapped_x, snapped_y, snapped_z)


func place_shelter_piece(
	piece_id: String,
	raw_pos: Vector3,
	rot_y: float = 0.0,
	parent_node: Node3D = null,
	world: Node = null,
	consume_owned: bool = true
) -> Dictionary:
	ensure_catalog_loaded()
	if not recipes_by_id.has(piece_id):
		return {"ok": false, "reason": "Unknown shelter piece."}
	if consume_owned:
		var count: int = int(owned_shelter_pieces.get(piece_id, 0))
		if count <= 0:
			return {"ok": false, "reason": "Craft a %s first." % piece_id}
		owned_shelter_pieces[piece_id] = count - 1
		if int(owned_shelter_pieces[piece_id]) <= 0:
			owned_shelter_pieces.erase(piece_id)

	var pos: Vector3 = snap_shelter_position(piece_id, raw_pos, rot_y)
	if world != null and world.has_method("get_terrain_height"):
		var gy: float = float(world.call("get_terrain_height", pos.x, pos.z))
		if piece_id == "shelter_roof" or piece_id == "arch_cloister_roof":
			pos.y = gy + 3.2
		elif piece_id == "arch_floating_chandelier":
			pos.y = gy + 3.8
		else:
			pos.y = maxf(pos.y, gy)

	var uid: String = "sh_%s_%d" % [piece_id, _next_uid]
	_next_uid += 1
	var recipe: Dictionary = recipes_by_id[piece_id]
	var entry: Dictionary = {
		"uid": uid,
		"piece_id": piece_id,
		"name": String(recipe.get("name", piece_id)),
		"category": String(recipe.get("category", "shelter")),
		"glb": String(recipe.get("glb", "")),
		"auto_open": bool(recipe.get("auto_open", piece_id == "shelter_doorframe" or piece_id == "arch_grand_double_door")),
		"door_open": false,
		"pos": pos,
		"rot_y": rot_y,
		"node": null
	}
	if parent_node != null:
		var node: StaticBody3D = build_shelter_piece_node(entry)
		parent_node.add_child(node)
		node.global_position = pos
		node.rotation.y = rot_y
		entry["node"] = node
	placed_shelter_pieces.append(entry)
	var pub: Dictionary = entry.duplicate(true)
	pub.erase("node")
	shelter_piece_placed.emit(pub)
	crafting_event.emit("Placed %s." % String(entry["name"]))
	return {"ok": true, "piece": pub}


# ---------------------------------------------------------------------------
# Stylized Non-Blocky 3D Node Builders (Quaternius/PolyHaven GLBs + Timber)
# ---------------------------------------------------------------------------

func build_workstation_node(ws: Dictionary) -> StaticBody3D:
	var sid: String = String(ws.get("station_id", ""))
	var def: Dictionary = workstation_defs_by_id.get(sid, {})
	var root := StaticBody3D.new()
	root.name = "Workstation_%s" % String(ws.get("uid", sid))
	root.set_meta("station_uid", String(ws.get("uid", "")))
	root.set_meta("station_id", sid)
	root.set_meta("owner", String(ws.get("owner", "player")))

	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = 0.95
	cshape.height = 1.6
	col.shape = cshape
	col.position = Vector3(0.0, 0.8, 0.0)
	root.add_child(col)

	# Stone & timber circular dais (non-blocky fantasy styling)
	var dais := MeshInstance3D.new()
	var dmesh := CylinderMesh.new()
	dmesh.top_radius = 1.05
	dmesh.bottom_radius = 1.2
	dmesh.height = 0.16
	dmesh.radial_segments = 12
	dais.mesh = dmesh
	dais.position = Vector3(0.0, 0.08, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.28, 0.25, 0.23)
	dmat.roughness = 0.88
	dais.material_override = dmat
	root.add_child(dais)

	var main_glb: String = String(def.get("prop_glb", ""))
	var loaded_main := _try_load_glb(main_glb, 1.35)
	if loaded_main != null:
		loaded_main.position = Vector3(0.0, 0.16, 0.0)
		root.add_child(loaded_main)

	var accent_glb: String = String(def.get("accent_glb", ""))
	var loaded_accent := _try_load_glb(accent_glb, 0.72)
	if loaded_accent != null:
		loaded_accent.position = Vector3(0.58, 0.16, 0.35)
		root.add_child(loaded_accent)

	# Subtle brass beacon halo above workstation for crisp readability
	var accent_col := Color.from_string(String(def.get("accent_color", "#C89B3C")), Color("#C89B3C"))
	var ring := MeshInstance3D.new()
	var tmesh := TorusMesh.new()
	tmesh.inner_radius = 0.22
	tmesh.outer_radius = 0.27
	tmesh.rings = 16
	tmesh.ring_segments = 12
	ring.mesh = tmesh
	ring.position = Vector3(0.0, 2.05, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = accent_col
	rmat.emission_enabled = true
	rmat.emission = accent_col
	rmat.emission_energy_multiplier = 0.65
	ring.material_override = rmat
	root.add_child(ring)

	return root


func build_shelter_piece_node(entry: Dictionary) -> StaticBody3D:
	var piece_id: String = String(entry.get("piece_id", ""))
	var glb_path: String = String(entry.get("glb", ""))
	var root := StaticBody3D.new()
	root.name = "Shelter_%s" % String(entry.get("uid", piece_id))
	root.set_meta("piece_id", piece_id)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.39, 0.27, 0.18)
	wood_mat.roughness = 0.86

	var dark_wood_mat := StandardMaterial3D.new()
	dark_wood_mat.albedo_color = Color(0.24, 0.16, 0.12)
	dark_wood_mat.roughness = 0.78

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.45, 0.43, 0.40)
	stone_mat.roughness = 0.90

	var marble_mat := StandardMaterial3D.new()
	marble_mat.albedo_color = Color(0.84, 0.81, 0.75)
	marble_mat.roughness = 0.52

	var slate_mat := StandardMaterial3D.new()
	slate_mat.albedo_color = Color(0.24, 0.28, 0.36)
	slate_mat.roughness = 0.74

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.82, 0.64, 0.26)
	brass_mat.metallic = 0.78
	brass_mat.roughness = 0.32

	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.68, 0.22, 0.22)
	cloth_mat.roughness = 0.92

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.26, 0.56, 0.92, 0.72)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.18
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.22, 0.48, 0.86)
	glass_mat.emission_energy_multiplier = 0.45

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.86, 0.48)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.80, 0.36)
	glow_mat.emission_energy_multiplier = 1.25

	if not glb_path.is_empty():
		var target_h: float = 7.5 if String(entry.get("category", "")) == "job_houses" else 3.2
		var inst := _try_load_glb(glb_path, target_h)
		if inst != null:
			root.add_child(inst)
			var bcol := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(4.5, target_h * 0.7, 4.5) if target_h > 4.0 else Vector3(1.2, 2.8, 1.2)
			bcol.shape = bshape
			bcol.position = Vector3(0.0, bshape.size.y * 0.5, 0.0)
			root.add_child(bcol)
			return root

	match piece_id:
		"shelter_foundation":
			_add_part_box(root, Vector3(4.0, 0.45, 4.0), Vector3(0.0, 0.225, 0.0), stone_mat)
			_add_part_box(root, Vector3(3.85, 0.12, 3.85), Vector3(0.0, 0.48, 0.0), wood_mat)
			_add_col_box(root, Vector3(4.0, 0.54, 4.0), Vector3(0.0, 0.27, 0.0))
		"shelter_wall":
			_add_part_box(root, Vector3(4.0, 0.65, 0.35), Vector3(0.0, 0.325, 0.0), stone_mat)
			_add_part_box(root, Vector3(3.9, 2.65, 0.28), Vector3(0.0, 1.975, 0.0), wood_mat)
			_add_col_box(root, Vector3(4.0, 3.3, 0.35), Vector3(0.0, 1.65, 0.0))
		"shelter_doorframe":
			_add_part_box(root, Vector3(1.2, 3.2, 0.32), Vector3(-1.4, 1.6, 0.0), wood_mat)
			_add_part_box(root, Vector3(1.2, 3.2, 0.32), Vector3(1.4, 1.6, 0.0), wood_mat)
			_add_part_box(root, Vector3(1.8, 0.85, 0.32), Vector3(0.0, 2.78, 0.0), stone_mat)
			_add_col_box(root, Vector3(1.2, 3.2, 0.35), Vector3(-1.4, 1.6, 0.0))
			_add_col_box(root, Vector3(1.2, 3.2, 0.35), Vector3(1.4, 1.6, 0.0))
		"shelter_window":
			_add_part_box(root, Vector3(4.0, 1.0, 0.32), Vector3(0.0, 0.5, 0.0), stone_mat)
			_add_part_box(root, Vector3(4.0, 0.8, 0.32), Vector3(0.0, 2.8, 0.0), wood_mat)
			_add_part_box(root, Vector3(1.1, 1.4, 0.30), Vector3(-1.45, 1.7, 0.0), wood_mat)
			_add_part_box(root, Vector3(1.1, 1.4, 0.30), Vector3(1.45, 1.7, 0.0), wood_mat)
			_add_col_box(root, Vector3(4.0, 3.2, 0.32), Vector3(0.0, 1.6, 0.0))
		"shelter_roof":
			var slab := _add_part_box(root, Vector3(4.4, 0.25, 4.4), Vector3(0.0, 0.125, 0.0), wood_mat)
			slab.rotation.x = 0.08
			_add_col_box(root, Vector3(4.2, 0.3, 4.2), Vector3(0.0, 0.15, 0.0))
		"shelter_stairs":
			for i in range(6):
				var sy: float = float(i + 1) * 0.26
				var sz: float = -1.5 + float(i) * 0.6
				_add_part_box(root, Vector3(2.4, 0.26, 0.65), Vector3(0.0, sy * 0.5, sz), wood_mat)
			_add_col_box(root, Vector3(2.4, 1.5, 3.8), Vector3(0.0, 0.75, 0.0))
		"shelter_bed":
			_add_part_box(root, Vector3(1.45, 0.32, 2.3), Vector3(0.0, 0.32, 0.0), wood_mat)
			_add_part_box(root, Vector3(1.32, 0.24, 2.08), Vector3(0.0, 0.56, 0.0), cloth_mat)
			_add_part_box(root, Vector3(1.45, 0.95, 0.14), Vector3(0.0, 0.55, -1.1), wood_mat)
			_add_col_box(root, Vector3(1.45, 0.9, 2.3), Vector3(0.0, 0.45, 0.0))
		"arch_gothic_archway":
			# Walkable 3.2m wide x 4.2m tall Gothic Stone Archway with pointed voussoirs & wall sconces
			for sx in [-1.85, 1.85]:
				_add_part_box(root, Vector3(0.70, 0.45, 0.92), Vector3(sx, 0.225, 0.0), stone_mat)
				_add_part_box(root, Vector3(0.56, 3.85, 0.76), Vector3(sx, 2.25, 0.0), marble_mat)
				_add_part_box(root, Vector3(0.72, 0.28, 0.88), Vector3(sx, 4.22, 0.0), stone_mat)
				_add_part_box(root, Vector3(0.18, 0.28, 0.18), Vector3(sx * 0.78, 2.85, 0.42), glow_mat)
				_add_col_box(root, Vector3(0.64, 4.5, 0.84), Vector3(sx, 2.25, 0.0))
			var arch_l := _add_part_box(root, Vector3(1.95, 0.42, 0.74), Vector3(-0.88, 4.65, 0.0), stone_mat)
			arch_l.rotation.z = 0.44
			var arch_r := _add_part_box(root, Vector3(1.95, 0.42, 0.74), Vector3(0.88, 4.65, 0.0), stone_mat)
			arch_r.rotation.z = -0.44
			_add_part_box(root, Vector3(0.54, 0.62, 0.84), Vector3(0.0, 5.05, 0.0), brass_mat)
			_add_col_box(root, Vector3(4.2, 0.55, 0.76), Vector3(0.0, 4.85, 0.0))
		"arch_vaulted_corridor":
			# Walk-through 4m x 4m Vaulted Cloister Hallway (open front & back)
			_add_part_box(root, Vector3(4.2, 0.24, 4.2), Vector3(0.0, 0.12, 0.0), stone_mat)
			_add_col_box(root, Vector3(4.2, 0.24, 4.2), Vector3(0.0, 0.12, 0.0))
			for sx in [-1.95, 1.95]:
				for sz in [-1.6, 1.6]:
					_add_part_cyl(root, 0.22, 0.26, 4.2, Vector3(sx, 2.22, sz), marble_mat)
				_add_part_box(root, Vector3(0.32, 0.35, 4.2), Vector3(sx, 4.35, 0.0), stone_mat)
				_add_col_box(root, Vector3(0.45, 4.3, 4.0), Vector3(sx, 2.25, 0.0))
			var v_l := _add_part_box(root, Vector3(2.35, 0.28, 4.2), Vector3(-0.98, 4.92, 0.0), slate_mat)
			v_l.rotation.z = 0.42
			var v_r := _add_part_box(root, Vector3(2.35, 0.28, 4.2), Vector3(0.98, 4.92, 0.0), slate_mat)
			v_r.rotation.z = -0.42
			_add_part_box(root, Vector3(0.32, 0.34, 4.3), Vector3(0.0, 5.42, 0.0), brass_mat)
			_add_col_box(root, Vector3(4.2, 0.35, 4.2), Vector3(0.0, 5.15, 0.0))
		"arch_grand_double_door":
			# Grand Academy Auto-Opening Double Door (3.2m clear opening!)
			for sx in [-1.9, 1.9]:
				_add_part_box(root, Vector3(0.62, 4.4, 0.64), Vector3(sx, 2.2, 0.0), stone_mat)
				_add_col_box(root, Vector3(0.62, 4.4, 0.64), Vector3(sx, 2.2, 0.0))
			_add_part_box(root, Vector3(4.4, 0.68, 0.70), Vector3(0.0, 4.42, 0.0), stone_mat)
			_add_col_box(root, Vector3(4.4, 0.68, 0.70), Vector3(0.0, 4.42, 0.0))
			# Twin hinged door leaves (pivot around jambs so update_auto_doors swings them open!)
			var left_pivot := Node3D.new()
			left_pivot.name = "DoorLeafLeft"
			left_pivot.position = Vector3(-1.58, 0.0, 0.0)
			root.add_child(left_pivot)
			_add_part_box(left_pivot, Vector3(1.52, 4.02, 0.16), Vector3(0.76, 2.02, 0.0), dark_wood_mat)
			_add_part_box(left_pivot, Vector3(0.18, 0.48, 0.22), Vector3(1.32, 1.85, 0.0), brass_mat)
			var right_pivot := Node3D.new()
			right_pivot.name = "DoorLeafRight"
			right_pivot.position = Vector3(1.58, 0.0, 0.0)
			root.add_child(right_pivot)
			_add_part_box(right_pivot, Vector3(1.52, 4.02, 0.16), Vector3(-0.76, 2.02, 0.0), dark_wood_mat)
			_add_part_box(right_pivot, Vector3(0.18, 0.48, 0.22), Vector3(-1.32, 1.85, 0.0), brass_mat)
		"arch_stained_glass_window":
			# Mullioned Stained-Glass Window Wall (Gothic tracery + luminous jewel glass)
			_add_part_box(root, Vector3(4.0, 0.95, 0.42), Vector3(0.0, 0.475, 0.0), stone_mat)
			_add_part_box(root, Vector3(4.0, 0.65, 0.42), Vector3(0.0, 4.15, 0.0), stone_mat)
			for sx in [-1.75, 1.75]:
				_add_part_box(root, Vector3(0.50, 3.0, 0.42), Vector3(sx, 2.45, 0.0), stone_mat)
			for mx in [-0.62, 0.0, 0.62]:
				_add_part_box(root, Vector3(0.10, 2.9, 0.18), Vector3(mx, 2.45, 0.0), marble_mat)
			_add_part_box(root, Vector3(3.0, 0.10, 0.18), Vector3(0.0, 2.45, 0.0), marble_mat)
			_add_part_box(root, Vector3(2.96, 2.86, 0.08), Vector3(0.0, 2.45, 0.0), glass_mat)
			_add_part_torus(root, 0.36, 0.46, Vector3(0.0, 3.35, 0.0), brass_mat)
			_add_col_box(root, Vector3(4.0, 4.5, 0.42), Vector3(0.0, 2.25, 0.0))
		"arch_grand_staircase":
			# Sweeping Grand Stone Staircase with crimson runner & carved balustrades
			for i in range(8):
				var sy: float = float(i + 1) * 0.40
				var sz: float = -1.75 + float(i) * 0.50
				_add_part_box(root, Vector3(3.8, 0.40, 0.54), Vector3(0.0, sy - 0.20, sz), marble_mat)
				_add_part_box(root, Vector3(1.6, 0.05, 0.56), Vector3(0.0, sy + 0.02, sz), cloth_mat)
			for sx in [-1.85, 1.85]:
				var rail := _add_part_box(root, Vector3(0.22, 0.72, 4.35), Vector3(sx, 1.85, 0.0), stone_mat)
				rail.rotation.x = -0.66
				_add_part_cyl(root, 0.18, 0.22, 1.15, Vector3(sx, 0.58, -1.95), brass_mat)
				_add_part_cyl(root, 0.18, 0.22, 1.15, Vector3(sx, 3.55, 1.95), brass_mat)
			var ramp_col := CollisionShape3D.new()
			var ramp_box := BoxShape3D.new()
			ramp_box.size = Vector3(3.8, 0.45, 4.85)
			ramp_col.shape = ramp_box
			ramp_col.position = Vector3(0.0, 1.55, 0.0)
			ramp_col.rotation.x = -0.66
			root.add_child(ramp_col)
		"arch_battlement_parapet":
			# Crenellated Keep Battlement with walkable wall-walk deck & merlons
			_add_part_box(root, Vector3(4.0, 0.36, 2.2), Vector3(0.0, 0.18, 0.0), stone_mat)
			_add_col_box(root, Vector3(4.0, 0.36, 2.2), Vector3(0.0, 0.18, 0.0))
			_add_part_box(root, Vector3(4.0, 1.10, 0.42), Vector3(0.0, 0.85, 0.90), stone_mat)
			for mx in [-1.5, 0.0, 1.5]:
				_add_part_box(root, Vector3(0.86, 0.72, 0.46), Vector3(mx, 1.72, 0.90), marble_mat)
			_add_col_box(root, Vector3(4.0, 1.9, 0.48), Vector3(0.0, 1.1, 0.90))
		"arch_fluted_column":
			# Fluted Marble Academy Column with molded plinth & gilded capital
			_add_part_box(root, Vector3(1.15, 0.36, 1.15), Vector3(0.0, 0.18, 0.0), stone_mat)
			_add_part_cyl(root, 0.42, 0.46, 0.24, Vector3(0.0, 0.48, 0.0), marble_mat)
			_add_part_cyl(root, 0.34, 0.38, 3.65, Vector3(0.0, 2.42, 0.0), marble_mat)
			for fi in range(6):
				var ang: float = float(fi) * TAU / 6.0
				_add_part_cyl(root, 0.06, 0.06, 3.55, Vector3(cos(ang) * 0.34, 2.42, sin(ang) * 0.34), stone_mat)
			_add_part_cyl(root, 0.50, 0.36, 0.32, Vector3(0.0, 4.38, 0.0), brass_mat)
			_add_part_box(root, Vector3(1.15, 0.24, 1.15), Vector3(0.0, 4.62, 0.0), stone_mat)
			_add_col_box(root, Vector3(0.92, 4.74, 0.92), Vector3(0.0, 2.37, 0.0))
		"arch_cloister_roof":
			# Pitched Slate Cloister Roof with timber ridge & gable fascia
			var slope_l := _add_part_box(root, Vector3(2.75, 0.24, 4.4), Vector3(-1.12, 0.85, 0.0), slate_mat)
			slope_l.rotation.z = 0.58
			var slope_r := _add_part_box(root, Vector3(2.75, 0.24, 4.4), Vector3(1.12, 0.85, 0.0), slate_mat)
			slope_r.rotation.z = -0.58
			_add_part_box(root, Vector3(0.32, 0.32, 4.5), Vector3(0.0, 1.62, 0.0), dark_wood_mat)
			_add_part_box(root, Vector3(4.3, 0.16, 4.3), Vector3(0.0, 0.08, 0.0), wood_mat)
			_add_col_box(root, Vector3(4.3, 0.32, 4.3), Vector3(0.0, 0.16, 0.0))
		"arch_stone_bridge":
			# Walkable Arched Stone Bridge Span with parapets & lantern bollards
			_add_part_box(root, Vector3(4.0, 0.38, 4.2), Vector3(0.0, 0.36, 0.0), stone_mat)
			_add_col_box(root, Vector3(4.0, 0.42, 4.2), Vector3(0.0, 0.34, 0.0))
			for sx in [-1.82, 1.82]:
				_add_part_box(root, Vector3(0.34, 0.95, 4.2), Vector3(sx, 0.98, 0.0), marble_mat)
				_add_col_box(root, Vector3(0.36, 1.0, 4.2), Vector3(sx, 1.0, 0.0))
				for sz in [-1.8, 1.8]:
					_add_part_box(root, Vector3(0.46, 1.38, 0.46), Vector3(sx, 1.22, sz), stone_mat)
					_add_part_box(root, Vector3(0.20, 0.28, 0.20), Vector3(sx, 2.02, sz), glow_mat)
			for sz in [-1.75, 1.75]:
				_add_part_box(root, Vector3(3.8, 0.85, 0.55), Vector3(0.0, -0.25, sz), stone_mat)
		"arch_floating_chandelier":
			# Arcane Lantern Chandelier (wrought brass rings + glowing crystal candles + OmniLight3D)
			_add_part_cyl(root, 0.06, 0.06, 1.25, Vector3(0.0, 0.65, 0.0), brass_mat)
			_add_part_torus(root, 0.82, 0.92, Vector3(0.0, 0.0, 0.0), brass_mat)
			_add_part_torus(root, 0.42, 0.50, Vector3(0.0, 0.35, 0.0), brass_mat)
			for ci in range(6):
				var cang: float = float(ci) * TAU / 6.0
				var cp := Vector3(cos(cang) * 0.87, 0.22, sin(cang) * 0.87)
				_add_part_cyl(root, 0.06, 0.06, 0.34, cp, marble_mat)
				_add_part_cyl(root, 0.04, 0.07, 0.16, cp + Vector3(0.0, 0.24, 0.0), glow_mat)
			var clight := OmniLight3D.new()
			clight.position = Vector3(0.0, -0.15, 0.0)
			clight.light_color = Color(1.0, 0.86, 0.54)
			clight.light_energy = 1.65
			clight.omni_range = 14.0
			clight.shadow_enabled = false
			clight.light_bake_mode = Light3D.BAKE_DISABLED
			root.add_child(clight)
		_:
			_add_part_box(root, Vector3(1.8, 0.4, 1.8), Vector3(0.0, 0.2, 0.0), stone_mat)
			_add_col_box(root, Vector3(1.8, 0.4, 1.8), Vector3(0.0, 0.2, 0.0))
	return root


func _add_part_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_part_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_part_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 10
	mi.mesh = tm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_col_box(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = pos
	parent.add_child(col)


func _try_load_glb(res_path: String, target_height: float) -> Node3D:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	var aabb: AABB = Model3DLoader.get_model_aabb(inst)
	if aabb.size.y > 0.01:
		var s: float = clampf(target_height / maxf(aabb.size.y, 0.25), 0.15, 2.5)
		inst.scale = Vector3.ONE * s
		inst.position.y = -aabb.position.y * s
	return inst


func _measure_aabb(node: Node3D) -> AABB:
	var found := false
	var combined := AABB()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var local_bb: AABB = mi.mesh.get_aabb()
				if not found:
					combined = local_bb
					found = true
				else:
					combined = combined.merge(local_bb)
		for child in cur.get_children():
			stack.append(child)
	return combined


# ---------------------------------------------------------------------------
# Internal helpers & Save/Load Serialization
# ---------------------------------------------------------------------------

func _make_carried_entry(station_id: String, stolen: bool, owner: String) -> Dictionary:
	var def: Dictionary = workstation_defs_by_id.get(station_id, {})
	var starter: Dictionary = def.get("starter_storage", {})
	return {
		"station_id": station_id,
		"name": String(def.get("name", station_id)),
		"owner": owner,
		"stolen": stolen,
		"station_inventory": starter.duplicate(true)
	}


func _find_station_ref(station_uid: String) -> Dictionary:
	for ws in world_workstations:
		if String(ws.get("uid", "")) == station_uid:
			return ws
	return {}


func _public_station_dict(ws: Dictionary) -> Dictionary:
	return {
		"uid": String(ws.get("uid", "")),
		"station_id": String(ws.get("station_id", "")),
		"name": String(ws.get("name", "")),
		"job_id": String(ws.get("job_id", "")),
		"label": String(ws.get("label", "")),
		"pos": ws.get("pos", Vector3.ZERO),
		"rot_y": float(ws.get("rot_y", 0.0)),
		"owner": String(ws.get("owner", "player")),
		"stolen": bool(ws.get("stolen", false)),
		"station_inventory": (ws.get("station_inventory", {}) as Dictionary).duplicate(true)
	}


func _play_sfx(sfx_id: String) -> void:
	if audio_manager != null and is_instance_valid(audio_manager) and audio_manager.has_method("play_sfx"):
		audio_manager.play_sfx(sfx_id)


func to_save_dict() -> Dictionary:
	var saved_stations: Array[Dictionary] = []
	for ws in world_workstations:
		var p: Vector3 = ws.get("pos", Vector3.ZERO)
		saved_stations.append({
			"uid": String(ws.get("uid", "")),
			"station_id": String(ws.get("station_id", "")),
			"name": String(ws.get("name", "")),
			"label": String(ws.get("label", "")),
			"pos": [p.x, p.y, p.z],
			"rot_y": float(ws.get("rot_y", 0.0)),
			"owner": String(ws.get("owner", "player")),
			"stolen": bool(ws.get("stolen", false)),
			"station_inventory": (ws.get("station_inventory", {}) as Dictionary).duplicate(true)
		})
	var saved_shelters: Array[Dictionary] = []
	for sh in placed_shelter_pieces:
		var sp: Vector3 = sh.get("pos", Vector3.ZERO)
		saved_shelters.append({
			"uid": String(sh.get("uid", "")),
			"piece_id": String(sh.get("piece_id", "")),
			"pos": [sp.x, sp.y, sp.z],
			"rot_y": float(sh.get("rot_y", 0.0))
		})
	return {
		"selected_job_id": selected_job_id,
		"crafting_xp": crafting_xp,
		"job_mastery_xp": job_mastery_xp.duplicate(true),
		"unlocked_blueprints": unlocked_blueprints.duplicate(),
		"local_reputation": local_reputation,
		"carried_workstations": carried_workstations.duplicate(true),
		"owned_shelter_pieces": owned_shelter_pieces.duplicate(true),
		"crafted_items": crafted_items.duplicate(true),
		"world_workstations": saved_stations,
		"placed_shelter_pieces": saved_shelters
	}


func from_save_dict(data: Dictionary) -> void:
	ensure_catalog_loaded()
	selected_job_id = String(data.get("selected_job_id", selected_job_id))
	crafting_xp = int(data.get("crafting_xp", 0))
	job_mastery_xp = (data.get("job_mastery_xp", {}) as Dictionary).duplicate(true)
	unlocked_blueprints.clear()
	for bp in data.get("unlocked_blueprints", []):
		unlocked_blueprints.append(String(bp))
	local_reputation = float(data.get("local_reputation", 0.0))
	carried_workstations.clear()
	for cw in data.get("carried_workstations", []):
		if cw is Dictionary:
			carried_workstations.append((cw as Dictionary).duplicate(true))
	owned_shelter_pieces = (data.get("owned_shelter_pieces", {}) as Dictionary).duplicate(true)
	crafted_items = (data.get("crafted_items", {}) as Dictionary).duplicate(true)

	# Clear existing world workstation data entries before restoring
	for ws in world_workstations:
		var node_obj: Variant = ws.get("node", null)
		if node_obj is Node and is_instance_valid(node_obj):
			(node_obj as Node).queue_free()
	world_workstations.clear()
	for sd in data.get("world_workstations", []):
		if sd is Dictionary:
			var arr: Array = sd.get("pos", [0.0, 0.0, 0.0])
			var p := Vector3(float(arr[0]), float(arr[1]), float(arr[2])) if arr.size() >= 3 else Vector3.ZERO
			place_workstation(
				String(sd.get("station_id", "")),
				p,
				float(sd.get("rot_y", 0.0)),
				String(sd.get("owner", "player")),
				null,
				null,
				String(sd.get("label", "")),
				sd.get("station_inventory", {}),
				bool(sd.get("stolen", false))
			)


# ---------------------------------------------------------------------------
# Structures Plus (S+) QoL & Upgrade Station API (#197)
# ---------------------------------------------------------------------------

const RARITY_LADDER := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
var _pin_locks: Dictionary = {} # uid -> { pin_code: String, is_locked: bool }


func set_pin_lock(target_uid: String, pin_code: String) -> bool:
	var clean: String = pin_code.strip_edges()
	if target_uid.is_empty() or clean.length() != 4:
		return false
	_pin_locks[target_uid] = {"pin_code": clean, "is_locked": true}
	crafting_event.emit("PIN lock enabled on %s." % target_uid)
	return true


func unlock_with_pin(target_uid: String, pin_code: String) -> bool:
	if not _pin_locks.has(target_uid):
		return true
	var entry: Dictionary = _pin_locks[target_uid]
	if String(entry.get("pin_code", "")) == pin_code.strip_edges():
		entry["is_locked"] = false
		_pin_locks[target_uid] = entry
		return true
	return false


func is_target_locked(target_uid: String) -> bool:
	if not _pin_locks.has(target_uid):
		return false
	return bool((_pin_locks[target_uid] as Dictionary).get("is_locked", false))


func update_auto_doors(player_pos: Vector3, open_radius: float = 3.2) -> int:
	var changed: int = 0
	for sh in placed_shelter_pieces:
		var pid: String = String(sh.get("piece_id", ""))
		if pid != "shelter_doorframe" and pid != "arch_grand_double_door":
			continue
		if not bool(sh.get("auto_open", true)):
			continue
		if is_target_locked(String(sh.get("uid", ""))):
			continue
		var dpos: Vector3 = sh.get("pos", Vector3.ZERO)
		var should_open: bool = dpos.distance_to(player_pos) <= open_radius
		var was_open: bool = bool(sh.get("door_open", false))
		if should_open != was_open:
			sh["door_open"] = should_open
			var dnode: Variant = sh.get("node", null)
			if dnode is Node3D and is_instance_valid(dnode):
				var left_leaf := (dnode as Node3D).get_node_or_null("DoorLeafLeft") as Node3D
				var right_leaf := (dnode as Node3D).get_node_or_null("DoorLeafRight") as Node3D
				if left_leaf != null:
					left_leaf.rotation_degrees.y = -88.0 if should_open else 0.0
				if right_leaf != null:
					right_leaf.rotation_degrees.y = 88.0 if should_open else 0.0
			changed += 1
	return changed


func pull_missing_materials_to_station(recipe_id: String, station_uid: String, radius: float = 24.0) -> Dictionary:
	ensure_catalog_loaded()
	if not recipes_by_id.has(recipe_id):
		return {"ok": false, "reason": "Unknown recipe.", "pulled": {}}
	var target_ws: Dictionary = _find_station_ref(station_uid)
	if target_ws.is_empty():
		return {"ok": false, "reason": "Target workstation not found.", "pulled": {}}

	var target_inv: Dictionary = target_ws["station_inventory"]
	var target_pos: Vector3 = target_ws.get("pos", Vector3.ZERO)
	var cost: Dictionary = (recipes_by_id[recipe_id] as Dictionary).get("cost", {})
	var pulled: Dictionary = {}

	for mat_name in cost.keys():
		var mkey: String = String(mat_name)
		var need: int = int(cost[mat_name])
		var have_here: int = int(target_inv.get(mkey, 0))
		var deficit: int = need - have_here
		if deficit <= 0:
			continue

		# 1. Pull from player inventory first
		var p_have: int = _get_player_material(mkey)
		if p_have > 0:
			var take_p: int = mini(p_have, deficit)
			if _consume_player_material(mkey, take_p):
				target_inv[mkey] = int(target_inv.get(mkey, 0)) + take_p
				pulled[mkey] = int(pulled.get(mkey, 0)) + take_p
				deficit -= take_p

		# 2. Pull remaining from nearby linked workstations within radius
		if deficit > 0:
			for other in world_workstations:
				if String(other.get("uid", "")) == station_uid:
					continue
				if (other.get("pos", Vector3.ZERO) as Vector3).distance_to(target_pos) > radius:
					continue
				var o_inv: Dictionary = other["station_inventory"]
				var o_have: int = int(o_inv.get(mkey, 0))
				if o_have <= 0:
					continue
				var take_o: int = mini(o_have, deficit)
				o_inv[mkey] = o_have - take_o
				if int(o_inv[mkey]) <= 0:
					o_inv.erase(mkey)
				target_inv[mkey] = int(target_inv.get(mkey, 0)) + take_o
				pulled[mkey] = int(pulled.get(mkey, 0)) + take_o
				deficit -= take_o
				station_inventory_changed.emit(String(other.get("uid", "")))
				if deficit <= 0:
					break

	if not pulled.is_empty():
		station_inventory_changed.emit(station_uid)
	return {"ok": true, "pulled": pulled, "station_uid": station_uid}


func upgrade_item_rarity(item_id: String, current_rarity: int, station_uid: String = "") -> Dictionary:
	# Deterministic rarity upgrade ladder (ZERO level locks, reachable at Lv 1+)
	var cur: int = clampi(current_rarity, 0, RARITY_LADDER.size() - 1)
	if cur >= RARITY_LADDER.size() - 1:
		return {"ok": false, "reason": "Item is already Mythic tier."}
	var next_tier: int = cur + 1
	var shard_cost: int = next_tier
	var ingot_cost: int = next_tier * 2
	if get_combined_material_count("Spirit Crystal", station_uid) < shard_cost or get_combined_material_count("Iron Ingot", station_uid) < ingot_cost:
		return {
			"ok": false,
			"reason": "Need %d Spirit Crystal & %d Iron Ingot." % [shard_cost, ingot_cost],
			"required": {"Spirit Crystal": shard_cost, "Iron Ingot": ingot_cost}
		}
	_consume_from_station_then_player("Spirit Crystal", shard_cost, station_uid, true)
	_consume_from_station_then_player("Iron Ingot", ingot_cost, station_uid, true)
	grant_profession_xp("blacksmith", 25 * next_tier, "Upgrade %s" % item_id)
	return {
		"ok": true,
		"item_id": item_id,
		"old_rarity": cur,
		"new_rarity": next_tier,
		"new_rarity_name": RARITY_LADDER[next_tier],
		"required_level": 1
	}

