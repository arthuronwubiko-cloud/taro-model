class_name TeleportSystem
extends Node

## Best-in-Class Open-World Teleportation System (Legends of the Taros):
## 1. Discoverable Astral Waygates (Elden Ring Sites of Grace / Floo Flames):
##    - Ignited by exploring or pressing [E]; grants discovery XP/Gold
##    - Combat-lock safety: cannot fast-travel if an enemy is within 14m
## 2. Portable Personal Astral Anchors (Zelda Travel Medallion / Valheim):
##    - Place up to 2 custom teleport beacons anywhere in the world & warp back
## 3. Tactical Short-Range Astral Blink [G] (Dishonored-style):
##    - Instant 14m directional blink once awakened (costs 22 Spirituality, 5s CD)
## 4. Seamless Chunk Pre-Stream + Departure/Arrival VFX Burst & Screen Flash

signal teleport_executed(dest_name: String, dest_pos: Vector3)
signal waygate_discovered(gate_name: String)
signal teleport_flash_requested()

const COMBAT_LOCK_RADIUS := 14.0
const MAX_PERSONAL_ANCHORS := 2
const BLINK_RANGE := 14.0
const BLINK_SPIRIT_COST := 22.0
const BLINK_COOLDOWN := 5.0

var waygates: Array[Dictionary] = [] # [{id, name, pos, unlocked, node}]
var personal_anchors: Array[Dictionary] = [] # [{name, pos, node}]
var blink_cooldown_remaining: float = 0.0
var skill_tree: SkillTreeSystem = null

func _process(delta: float) -> void:
	if blink_cooldown_remaining > 0.0:
		blink_cooldown_remaining = maxf(0.0, blink_cooldown_remaining - delta)

func register_waygate(gate_id: String, gate_name: String, world_pos: Vector3, start_unlocked: bool, beacon_node: Node3D = null) -> void:
	for g in waygates:
		if String(g["id"]) == gate_id:
			g["name"] = gate_name
			g["pos"] = world_pos
			g["unlocked"] = bool(g["unlocked"]) or start_unlocked
			g["node"] = beacon_node
			return
	waygates.append({
		"id": gate_id,
		"name": gate_name,
		"pos": world_pos,
		"unlocked": start_unlocked,
		"node": beacon_node
	})

func unregister_waygate(gate_id: String) -> void:
	for i in range(waygates.size() - 1, -1, -1):
		if String(waygates[i]["id"]) == gate_id:
			waygates.remove_at(i)

func discover_waygate(gate_id: String, progression: ProgressionSystem = null) -> Dictionary:
	for g in waygates:
		if String(g["id"]) == gate_id:
			if bool(g["unlocked"]):
				return {"ok": true, "already": true, "name": g["name"]}
			g["unlocked"] = true
			if progression:
				var mult := skill_tree.get_exploration_reward_mult() if skill_tree else 1.0
				progression.add_xp(int(round(45.0 * mult)))
				progression.gold_pounds += int(round(25.0 * mult))
				progression.stats_changed.emit()
			waygate_discovered.emit(String(g["name"]))
			return {"ok": true, "already": false, "name": g["name"]}
	return {"ok": false}

func check_proximity_waygate_discovery(player_pos: Vector3, progression: ProgressionSystem) -> void:
	var discover_r := skill_tree.get_waygate_discover_radius() if skill_tree else 9.0
	for g in waygates:
		if not bool(g["unlocked"]) and player_pos.distance_to(g["pos"]) <= discover_r:
			discover_waygate(String(g["id"]), progression)

func is_enemy_blocking_fast_travel(player_pos: Vector3, tree: SceneTree) -> bool:
	for node in tree.get_nodes_in_group("enemies"):
		if node is Node3D and (node as Node3D).global_position.distance_to(player_pos) <= COMBAT_LOCK_RADIUS:
			return true
	return false

func fast_travel_to_waygate(gate_id: String, player: PlayerController, world: WorldManager) -> Dictionary:
	if player == null or world == null:
		return {"ok": false, "message": "World not ready."}
	if is_enemy_blocking_fast_travel(player.global_position, player.get_tree()):
		return {"ok": false, "message": "Cannot Fast Travel while enemies are nearby (< 14m)!"}

	for g in waygates:
		if String(g["id"]) == gate_id:
			if not bool(g["unlocked"]):
				return {"ok": false, "message": "Waygate [%s] is undiscovered — explore there first!" % g["name"]}
			return _execute_teleport(String(g["name"]), g["pos"] + Vector3(0, 1.5, 2.5), player, world)
	return {"ok": false, "message": "Waygate not found."}

func trim_anchors_to_limit() -> void:
	var max_anchors := MAX_PERSONAL_ANCHORS + (skill_tree.get_max_anchors_bonus() if skill_tree else 0)
	while personal_anchors.size() > max_anchors:
		var removed: Dictionary = personal_anchors.pop_front()
		var old_node = removed.get("node")
		if old_node != null and is_instance_valid(old_node):
			(old_node as Node).queue_free()

func place_personal_anchor(player_pos: Vector3, region_name: String, world: WorldManager) -> Dictionary:
	var max_anchors := MAX_PERSONAL_ANCHORS + (skill_tree.get_max_anchors_bonus() if skill_tree else 0)
	var anchor_name := "Anchor #%d (%s)" % [personal_anchors.size() + 1, region_name]
	if personal_anchors.size() >= max_anchors:
		var removed: Dictionary = personal_anchors.pop_front()
		if is_instance_valid(removed.get("node")):
			removed["node"].queue_free()

	var marker := _create_anchor_marker(player_pos, anchor_name)
	if world:
		world.add_child(marker)
		world.spawn_vfx_burst(player_pos + Vector3(0, 1.0, 0), Color(0.25, 0.96, 0.86, 0.85), 1.1)
		BillboardLabelHelper.update_visibility_budget(player_pos, BillboardLabelHelper.is_cutscene_active(), world.get_tree())

	personal_anchors.append({"name": anchor_name, "pos": player_pos, "node": marker})
	return {"ok": true, "message": "Placed Personal Astral Anchor: %s (Max %d)." % [anchor_name, max_anchors]}

func _create_anchor_marker(pos: Vector3, anchor_label: String = "ASTRAL ANCHOR [E]") -> Node3D:
	var marker := Node3D.new()
	marker.position = pos
	var crystal := MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.28
	oct.height = 0.72
	crystal.mesh = oct
	crystal.position.y = 1.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.96, 0.86)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.96, 0.86)
	mat.emission_energy_multiplier = 0.75
	crystal.material_override = mat
	marker.add_child(crystal)
	var lbl: Label3D = BillboardLabelHelper.create_label(anchor_label, Vector3(0.0, 1.85, 0.0), "waygate", Color(0.45, 0.96, 1.0))
	marker.add_child(lbl)
	return marker

func fast_travel_to_personal_anchor(index: int, player: PlayerController, world: WorldManager) -> Dictionary:
	if index < 0 or index >= personal_anchors.size():
		return {"ok": false, "message": "No Personal Anchor in that slot."}
	if is_enemy_blocking_fast_travel(player.global_position, player.get_tree()):
		return {"ok": false, "message": "Cannot Fast Travel while enemies are nearby (< 14m)!"}
	var a: Dictionary = personal_anchors[index]
	return _execute_teleport(String(a["name"]), a["pos"] + Vector3(0, 1.2, 0), player, world)

func try_tactical_blink(player: PlayerController, progression: ProgressionSystem, world: WorldManager) -> Dictionary:
	var unawakened_ok := skill_tree != null and skill_tree.can_unawakened_blink()
	if progression == null or (progression.pathway == "Unawakened Mortal" and not unawakened_ok):
		return {"ok": false, "message": "Astral Blink [G] requires an awakened Arcane Path (or Skill Tree: Astral Blink Art)!"}
	if blink_cooldown_remaining > 0.0:
		return {"ok": false, "message": "Astral Blink cooldown: %.1fs" % blink_cooldown_remaining}
	var spirit_cost := 0.0 if (progression.pathway == "Unawakened Mortal" and unawakened_ok) else BLINK_SPIRIT_COST
	if progression.spirituality < spirit_cost:
		return {"ok": false, "message": "Need %.0f Spirituality for Astral Blink." % spirit_cost}

	progression.spirituality -= spirit_cost
	blink_cooldown_remaining = BLINK_COOLDOWN * (skill_tree.get_blink_cooldown_mult() if skill_tree else 1.0)
	var blink_range := BLINK_RANGE * (skill_tree.get_blink_range_mult() if skill_tree else 1.0)
	var forward := -player.camera.global_transform.basis.z.normalized()
	var origin := player.global_position + Vector3(0, 1.1, 0)
	var dest := origin + forward * blink_range

	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, dest)
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		dest = hit["position"] - forward * 1.1

	if world:
		world.spawn_vfx_burst(origin, Color(0.58, 0.36, 1.0, 0.85), 0.9)
		var min_y := maxf(world.get_terrain_height(dest.x, dest.z), world.get_ocean_wave_height(dest.x, dest.z)) + 0.4
		dest.y = maxf(dest.y, min_y)
		world.spawn_vfx_burst(dest, Color(0.32, 0.92, 1.0, 0.9), 1.0)

	player.global_position = dest
	player.velocity.y = maxf(player.velocity.y, 1.5)
	if skill_tree:
		if skill_tree.has_blink_iframes():
			player.dodge_iframe_timer = maxf(player.dodge_iframe_timer, 0.6)
		if skill_tree.has_rift_ambush():
			player.rift_ambush_timer = 4.0
		if skill_tree.has_void_blink_nova() and player.get_tree():
			var nova_dmg := 26.0 * progression.get_arcane_damage_multiplier()
			for node in player.get_tree().get_nodes_in_group("enemies"):
				if node is EnemyEntity:
					var e := node as EnemyEntity
					if e.global_position.distance_to(dest) <= 7.5:
						e.take_damage(nova_dmg, (e.global_position - dest).normalized() * 10.0, "", 1.5)
			if world:
				world.spawn_vfx_burst(dest + Vector3(0, 0.9, 0), Color(0.75, 0.35, 1.0, 0.9), 1.9, true)
	progression.stats_changed.emit()
	return {"ok": true, "message": "Astral Blink!"}

func _execute_teleport(dest_name: String, dest_pos: Vector3, player: PlayerController, world: WorldManager) -> Dictionary:
	if not player.active_vehicle.is_empty():
		player.exit_active_vehicle()
	if player.active_mount != null:
		player.exit_active_mount()
	world.spawn_vfx_burst(player.global_position + Vector3(0, 1.1, 0), Color(0.35, 0.92, 1.0, 0.9), 1.5)
	teleport_flash_requested.emit()
	# Pre-stream destination chunks so player lands on solid ground
	world.update_chunks_around(dest_pos)
	var ground_y := world.get_terrain_height(dest_pos.x, dest_pos.z)
	var safe_pos := Vector3(dest_pos.x, maxf(dest_pos.y, ground_y + 1.6), dest_pos.z)
	player.global_position = safe_pos
	player.velocity = Vector3.ZERO
	if skill_tree and player.progression:
		var heal_ratio := skill_tree.get_waygate_heal_ratio()
		if heal_ratio > 0.0:
			player.progression.hp = minf(player.progression.max_hp, player.progression.hp + player.progression.max_hp * heal_ratio)
			player.progression.stamina = minf(player.progression.max_stamina, player.progression.stamina + player.progression.max_stamina * heal_ratio)
			if heal_ratio >= 1.0:
				player.progression.spirituality = player.progression.max_spirituality
			player.progression.stats_changed.emit()
	world.spawn_vfx_burst(safe_pos + Vector3(0, 1.1, 0), Color(0.95, 0.82, 0.35, 0.9), 1.5)
	teleport_executed.emit(dest_name, safe_pos)
	return {"ok": true, "message": "Teleported to %s!" % dest_name}

func to_save_dict() -> Dictionary:
	var unlocked: Array = []
	for g in waygates:
		if bool(g["unlocked"]):
			unlocked.append(String(g["id"]))
	var anchors: Array = []
	for a in personal_anchors:
		var p: Vector3 = a["pos"]
		anchors.append([String(a["name"]), p.x, p.y, p.z])
	return {"unlocked": unlocked, "anchors": anchors}

func from_save_dict(d: Dictionary, world: WorldManager = null) -> void:
	var unlocked: Array = d.get("unlocked", [])
	for g in waygates:
		g["unlocked"] = String(g["id"]) == "hub" or unlocked.has(String(g["id"]))
	for a in personal_anchors:
		if is_instance_valid(a.get("node")):
			a["node"].queue_free()
	personal_anchors.clear()
	for raw in d.get("anchors", []):
		if raw is Array and (raw as Array).size() == 4:
			var arr := raw as Array
			var p := Vector3(float(arr[1]), float(arr[2]), float(arr[3]))
			var anchor_lbl: String = String(arr[0])
			var marker := _create_anchor_marker(p, anchor_lbl)
			if world:
				world.add_child(marker)
			personal_anchors.append({"name": anchor_lbl, "pos": p, "node": marker})
