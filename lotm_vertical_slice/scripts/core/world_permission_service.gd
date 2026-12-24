class_name WorldPermissionService
extends Node

## Integrated 30-Mod Unified Tag Registry & Server/Admin Services (§9):
## - LuckPerms role-based permission hierarchy (admin / moderator / builder / player)
## - FTB Chunks grid chunk-claiming + ally permissions + explosion grief protection + force-loaded chunks
## - Ledger / CoreProtect ring-buffer block/container/entity audit log with radius & time rollback
## - Spark real-time diagnostic profiler snapshot (frame/physics ms, active entities, RAM estimate)
## - Chunky throttled background chunk pre-generator queue
## - Unified 30-mod item/block tag registry (Create, AE2, Mekanism, HarvestCraft, Spartan, TACZ, etc.)

const ROLE_LEVEL: Dictionary = {
	"player": 10,
	"builder": 20,
	"moderator": 50,
	"admin": 100,
}

const DEFAULT_ROLE_PERMS: Dictionary = {
	"player": ["chunk.claim", "interact.market", "interact.kitchen", "map.waypoint"],
	"builder": ["chunk.claim", "chunk.force_load", "interact.market", "interact.kitchen", "map.waypoint", "world.build_all"],
	"moderator": ["chunk.claim", "chunk.force_load", "chunk.override", "ledger.inspect", "ledger.rollback", "spark.profile"],
	"admin": ["*"],
}

const LEDGER_RING_CAPACITY: int = 2048

var player_roles: Dictionary = {"local_player": "admin"} # player_id -> role
var claimed_chunks: Dictionary = {} # "cx,cz" -> {owner, allies, explosion_protected, force_loaded}
var ledger_entries: Array[Dictionary] = []
var chunky_queue: Array[Vector2i] = []
var chunky_pregenerated: Dictionary = {} # "cx,cz" -> true
var unified_tags: Dictionary = {} # tag_name -> Array[String]
var mod_registry: Dictionary = {} # mod_id -> {category, enabled, tick_hz}


func _ready() -> void:
	_init_unified_30_mod_registry()


func _init_unified_30_mod_registry() -> void:
	if not unified_tags.is_empty():
		return
	unified_tags = {
		"tag:crop": ["wheat", "oats", "rice", "corn", "soybean", "taro_root", "strawberry", "chili_pepper", "tea_leaf", "coffee_bean"],
		"tag:ore_crushed": ["crushed_iron", "crushed_copper", "crushed_gold", "crushed_cobalt", "crushed_seastone"],
		"tag:kinetic_shaft": ["cogwheel", "large_cogwheel", "shaft", "conveyor_belt", "mechanical_press", "waterwheel"],
		"tag:boss_scale": ["fire_dragon_scale", "ice_dragon_scale", "lightning_dragon_scale", "abyssal_carapace"],
		"tag:melee_arsenal": ["halberd", "spear", "rapier", "greatsword", "warhammer", "katana", "runic_blade"],
		"tag:shield": ["buckler", "tower_shield", "spiked_shield"],
		"tag:ranged_ballistic": ["flintlock_pistol", "musket_rifle", "haki_imbued_carbine"],
		"tag:culinary_utensil": ["cutting_board", "skillet", "saucepan", "pot", "bakeware", "mortar_and_pestle", "juicer", "mixing_bowl"],
	}
	var specs: Array = [
		["create", "automation", 10], ["applied_energistics_2", "automation", 5], ["mekanism", "automation", 5],
		["immersive_engineering", "automation", 5], ["modular_routers", "automation", 10],
		["farmers_delight", "farming", 5], ["mystical_agriculture", "farming", 5], ["serene_seasons", "farming", 1],
		["botany_pots", "farming", 5], ["harvestcraft_2", "farming", 5],
		["alexs_mobs", "creatures", 10], ["ice_and_fire_dragons", "creatures", 10], ["mowzies_mobs", "creatures", 10],
		["naturalist", "creatures", 5], ["critters_and_companions", "creatures", 10],
		["spartan_weaponry", "arsenal", 0], ["spartan_shields", "arsenal", 0], ["tinkers_construct", "arsenal", 0],
		["simply_swords", "arsenal", 0], ["tacz_ballistics", "arsenal", 0],
		["spice_of_life", "slice_of_life", 1], ["carry_on", "slice_of_life", 0], ["comforts", "slice_of_life", 1],
		["supplementaries", "slice_of_life", 5], ["journeymap_atlas", "slice_of_life", 2],
		["ftb_chunks", "admin", 2], ["luckperms", "admin", 0], ["spark_profiler", "admin", 2],
		["ledger_coreprotect", "admin", 0], ["chunky_pregen", "admin", 5],
	]
	for s: Variant in specs:
		var arr: Array = s as Array
		mod_registry[str(arr[0])] = {"category": str(arr[1]), "enabled": true, "tick_hz": int(arr[2])}


func get_items_for_tag(tag_name: String) -> Array:
	_init_unified_30_mod_registry()
	return unified_tags.get(tag_name, []) as Array


func get_registered_mod_count() -> int:
	_init_unified_30_mod_registry()
	return mod_registry.size()


# --- LuckPerms Role Hierarchy ---
func set_role(player_id: String, role: String) -> bool:
	if not ROLE_LEVEL.has(role):
		return false
	player_roles[player_id] = role
	return true


func get_role(player_id: String) -> String:
	return str(player_roles.get(player_id, "player"))


func has_permission(player_id: String, perm: String) -> bool:
	var role: String = get_role(player_id)
	var perms: Array = DEFAULT_ROLE_PERMS.get(role, []) as Array
	return ("*" in perms) or (perm in perms)


# --- FTB Chunks Grid Claims ---
func claim_chunk(player_id: String, cx: int, cz: int, force_load: bool = false) -> bool:
	if not has_permission(player_id, "chunk.claim"):
		return false
	if force_load and not has_permission(player_id, "chunk.force_load"):
		force_load = false
	var key: String = "%d,%d" % [cx, cz]
	if claimed_chunks.has(key):
		var existing: Dictionary = claimed_chunks[key] as Dictionary
		if str(existing.get("owner", "")) != player_id and not has_permission(player_id, "chunk.override"):
			return false
	claimed_chunks[key] = {
		"owner": player_id,
		"allies": [],
		"explosion_protected": true,
		"force_loaded": force_load,
	}
	return true


func add_chunk_ally(owner_id: String, cx: int, cz: int, ally_id: String) -> bool:
	var key: String = "%d,%d" % [cx, cz]
	if not claimed_chunks.has(key):
		return false
	var rec: Dictionary = claimed_chunks[key] as Dictionary
	if str(rec.get("owner", "")) != owner_id and not has_permission(owner_id, "chunk.override"):
		return false
	var allies: Array = rec.get("allies", []) as Array
	if not (ally_id in allies):
		allies.append(ally_id)
	rec["allies"] = allies
	return true


func can_edit_chunk(player_id: String, cx: int, cz: int) -> bool:
	var key: String = "%d,%d" % [cx, cz]
	if not claimed_chunks.has(key):
		return true
	var rec: Dictionary = claimed_chunks[key] as Dictionary
	if str(rec.get("owner", "")) == player_id:
		return true
	var allies: Array = rec.get("allies", []) as Array
	if player_id in allies:
		return true
	return has_permission(player_id, "chunk.override")


func is_explosion_protected(cx: int, cz: int) -> bool:
	var key: String = "%d,%d" % [cx, cz]
	if not claimed_chunks.has(key):
		return false
	return bool((claimed_chunks[key] as Dictionary).get("explosion_protected", true))


# --- Ledger / CoreProtect Ring-Buffer Audit & Rollback ---
func log_action(actor: String, action_type: String, pos: Vector3, before_state: String, after_state: String, timestamp_sec: float = -1.0) -> void:
	var ts: float = timestamp_sec if timestamp_sec >= 0.0 else float(Time.get_ticks_msec()) * 0.001
	var entry: Dictionary = {
		"actor": actor,
		"action": action_type,
		"position": pos,
		"before": before_state,
		"after": after_state,
		"timestamp": ts,
		"rolled_back": false,
	}
	if ledger_entries.size() >= LEDGER_RING_CAPACITY:
		ledger_entries.pop_front()
	ledger_entries.append(entry)


func rollback_radius(requester_id: String, center: Vector3, radius: float, since_timestamp: float = 0.0) -> Array[Dictionary]:
	var restored: Array[Dictionary] = []
	if not has_permission(requester_id, "ledger.rollback"):
		return restored
	for i in range(ledger_entries.size() - 1, -1, -1):
		var e: Dictionary = ledger_entries[i]
		if bool(e.get("rolled_back", false)):
			continue
		if float(e.get("timestamp", 0.0)) < since_timestamp:
			continue
		var p: Vector3 = e.get("position", Vector3.ZERO) as Vector3
		if p.distance_to(center) <= radius:
			e["rolled_back"] = true
			restored.append(e)
	return restored


# --- Spark Real-Time Diagnostic Profiler ---
func capture_spark_snapshot(active_entities: int = 0, loaded_chunks: int = 0) -> Dictionary:
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var mem_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	return {
		"fps": fps,
		"process_ms": proc_ms,
		"physics_ms": phys_ms,
		"static_memory_mb": mem_mb,
		"active_entities": active_entities,
		"loaded_chunks": loaded_chunks,
		"within_8gb_budget": mem_mb < 4096.0,
	}


# --- Chunky Throttled Pre-Generator Queue ---
func enqueue_chunky_radius(center_cx: int, center_cz: int, radius_chunks: int) -> int:
	var added: int = 0
	for dx in range(-radius_chunks, radius_chunks + 1):
		for dz in range(-radius_chunks, radius_chunks + 1):
			var c := Vector2i(center_cx + dx, center_cz + dz)
			var key: String = "%d,%d" % [c.x, c.y]
			if not chunky_pregenerated.has(key):
				chunky_queue.append(c)
				added += 1
	return added


func step_chunky_pregen(max_per_tick: int = 2) -> Array[Vector2i]:
	var done: Array[Vector2i] = []
	var count: int = mini(max_per_tick, chunky_queue.size())
	for i in range(count):
		var c: Vector2i = chunky_queue.pop_front() as Vector2i
		chunky_pregenerated["%d,%d" % [c.x, c.y]] = true
		done.append(c)
	return done
