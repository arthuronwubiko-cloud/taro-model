extends TarosTestSuite

const WorldScript := preload("res://scripts/world/world_manager.gd")
const AcademyBuilderScript := preload("res://scripts/world/academy_and_architecture_builder.gd")
const SleepSysScript := preload("res://scripts/systems/sleep_and_insomnia_system.gd")
const JobCraftingScript := preload("res://scripts/systems/job_crafting_system.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")


func suite_name() -> String:
	return "academy_and_architecture"


func after_each() -> void:
	AcademyBuilderScript.clear_registry()


func test_all_19_walkthrough_buildings_hollow_with_unobstructed_doorways() -> void:
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld._init_noise_generators(20261209)
	var sleep_sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	wld.sleep_system = sleep_sys

	var container: Node3D = track_child(Node3D.new(), wld) as Node3D
	var buildings: Array[Dictionary] = AcademyBuilderScript.build_all(wld, func(n: Node): container.add_child(n), sleep_sys)

	assert_eq(buildings.size(), 19, "builds all 19 walk-through Dawnspire Academy, Town, Guildhall & Vol. I-VI landmarks")

	var required_ids: Array[String] = [
		"academy_great_hall",
		"academy_astral_library",
		"academy_dormitory_wing",
		"academy_dueling_cloister",
		"academy_artificer_workshop",
		"cathedral_sleepless_star",
		"blackthorn_watchhouse",
		"crimson_divination_parlor",
		"taros_guildhall",
		"dawnlight_gatehouse",
		"village_smithy_cottage",
		"red_sand_observatory",
		"frostpeak_bell_monastery",
		"cathedral_brass_steam",
		"gilded_exchange_salon",
		"ironspire_clockwork_foundry",
		"cathedral_tempest_tide",
		"admiralty_guildhall_tavern",
		"sunken_astral_citadel",
	]
	for req_id in required_ids:
		var found: Dictionary = AcademyBuilderScript.get_accessible_building(req_id)
		assert_false(found.is_empty(), "accessible building '%s' is registered" % req_id)

	# Allow PhysicsServer3D to sync StaticBody3D transforms before raycasting
	await await_frames(2)
	var space_state: PhysicsDirectSpaceState3D = wld.get_world_3d().direct_space_state if wld.get_world_3d() != null else null

	var failed_checks: Array[String] = []
	for b in buildings:
		var bid: String = String(b.get("id", ""))
		var dw: float = float(b.get("door_width", 0.0))
		var dh: float = float(b.get("door_height", 0.0))
		var wh: float = float(b.get("wall_height", 0.0))
		var bounds: AABB = b.get("bounds", AABB()) as AABB
		var interior_pos: Vector3 = b.get("interior_pos", Vector3.ZERO) as Vector3
		if dw < 3.0 or dh < 3.8 or wh < 5.4:
			failed_checks.append("%s:dims(%.1fx%.1f,h=%.1f)" % [bid, dw, dh, wh])
		if not bounds.has_point(interior_pos):
			failed_checks.append("%s:interior_outside_bounds" % bid)
		var res: Dictionary = AcademyBuilderScript.verify_doorway_clear(b, space_state)
		if not bool(res.get("ok", false)):
			failed_checks.append("%s:%s" % [bid, String(res.get("reason", "blocked"))])

	assert_true(failed_checks.is_empty(), "all 19 buildings have unobstructed open doorways (>=3.0m x >=3.8m) & hollow interiors: " + ", ".join(PackedStringArray(failed_checks)))

	# Verify iconic interior signature features exist inside their hollow halls
	var great_hall_node: Node = AcademyBuilderScript.get_accessible_building("academy_great_hall").get("node") as Node
	assert_not_null(great_hall_node.find_child("MemorialAlcove", true, false), "Academy Great Hall contains MemorialAlcove")

	var lib_node: Node = AcademyBuilderScript.get_accessible_building("academy_astral_library").get("node") as Node
	assert_not_null(lib_node.find_child("BrassAstrolabe", true, false), "Grand Astral Library contains BrassAstrolabe")

	var watch_node: Node = AcademyBuilderScript.get_accessible_building("blackthorn_watchhouse").get("node") as Node
	assert_not_null(watch_node.find_child("SealedRelicVaultGate", true, false), "Blackthorn Watch-House contains SealedRelicVaultGate")

	var guild_node: Node = AcademyBuilderScript.get_accessible_building("taros_guildhall").get("node") as Node
	assert_not_null(guild_node.find_child("GuildBountyBoard", true, false), "Taros Guildhall contains GuildBountyBoard")

	var gate_node: Node = AcademyBuilderScript.get_accessible_building("dawnlight_gatehouse").get("node") as Node
	assert_not_null(gate_node.find_child("ParapetStaircase", true, false), "Dawnlight Gatehouse includes walkable ParapetStaircase")

	var citadel_node: Node = AcademyBuilderScript.get_accessible_building("sunken_astral_citadel").get("node") as Node
	assert_not_null(citadel_node.find_child("TwentySevenSeatsCouncil", true, false), "Sunken Astral Citadel contains TwentySevenSeatsCouncil")

	# Verify shelter indoor detection helper
	var hall_interior: Vector3 = AcademyBuilderScript.get_accessible_building("academy_great_hall").get("interior_pos", Vector3.ZERO) as Vector3
	var inside_hit: Dictionary = wld.is_position_inside_building(hall_interior)
	assert_eq(String(inside_hit.get("id", "")), "academy_great_hall", "is_position_inside_building detects player inside Great Hall")


func test_dormitory_canopy_beds_wired_to_sleep_and_insomnia_reset() -> void:
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld._init_noise_generators(20261209)
	var container: Node3D = track_child(Node3D.new(), wld) as Node3D

	# Build BEFORE assigning sleep_system (matches main.gd initialization order!)
	AcademyBuilderScript.build_all(wld, func(n: Node): container.add_child(n), null)
	var dorm_beds: Array[Dictionary] = AcademyBuilderScript.get_dorm_beds()
	assert_true(dorm_beds.size() >= 2, "Student Dormitory Wing spawns at least 2 canopy beds")

	var sleep_sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	wld.sleep_system = sleep_sys
	var first_bed: Dictionary = dorm_beds[0]
	var bed_id: String = String(first_bed.get("id", ""))
	var bed_pos: Vector3 = first_bed.get("pos", Vector3.ZERO) as Vector3
	var found: Dictionary = sleep_sys.find_nearest_bed(bed_pos + Vector3(0.4, 0.0, 0.2), 4.5)
	assert_eq(String(found.get("id", "")), bed_id, "WorldManager sleep_system setter auto-registers Dawnspire Dormitory beds")

	# Verify sleeping at dorm bed resets insomnia & sets respawn
	sleep_sys.set_days_without_sleep(6)
	assert_approx(sleep_sys.get_mob_spawn_rate_multiplier(), 2.0, 0.001, "Day 6 insomnia is 2.0x before sleeping in dorm")
	var prog: ProgressionSystem = track_node(ProgressionScript.new()) as ProgressionSystem
	var sleep_res: Dictionary = sleep_sys.sleep_at_bed(bed_id, bed_pos, null, prog, wld)
	assert_true(bool(sleep_res.get("ok", false)), "sleeping at Dawnspire Dormitory canopy bed succeeds")
	assert_eq(sleep_sys.days_without_sleep, 0, "sleeping in Dormitory resets insomnia to 0")
	assert_eq(sleep_sys.respawn_bed_id, bed_id, "Dormitory canopy bed binds player respawn point")


func test_16_visible_academy_students_and_guild_npcs_animated_zero_tpose() -> void:
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld._init_noise_generators(20261209)
	var container: Node3D = track_child(Node3D.new(), wld) as Node3D
	AcademyBuilderScript.build_all(wld, func(n: Node): container.add_child(n), null)

	var spawned: Array[Dictionary] = AcademyBuilderScript.spawn_academy_and_guild_npcs(wld, func(n: Node): container.add_child(n), wld.npcs)
	assert_true(spawned.size() >= 12, "spawns 12+ visible Academy Students, Faculty & Guild NPCs (actual: %d)" % spawned.size())
	assert_eq(spawned.size(), 16, "spawns all 16 defined Academy, Guild & Veteran NPCs")

	var by_id: Dictionary = {}
	var unrigged: Array[String] = []
	var unposed: Array[String] = []
	for entry in spawned:
		var nid: String = String(entry.get("id", ""))
		by_id[nid] = entry
		var rig: HumanoidRig = entry.get("rig") as HumanoidRig
		var anim: HumanoidAnimator = entry.get("anim") as HumanoidAnimator
		if rig == null or not rig.is_external_model_loaded():
			unrigged.append(nid)
		if anim == null or not anim.is_ready() or not bool(entry.get("initial_posed", false)):
			unposed.append(nid)

	assert_true(unrigged.is_empty(), "all 16 Academy/Guild NPCs adopt internet Quaternius/Vault Models characters: " + ", ".join(PackedStringArray(unrigged)))
	assert_true(unposed.is_empty(), "all 16 Academy/Guild NPCs bind HumanoidAnimator & pose on frame 0 (0 T-poses): " + ", ".join(PackedStringArray(unposed)))

	for canonical_id in [
		"npc_student_kaelen",
		"npc_student_sera",
		"npc_prof_rowan",
		"npc_rival_vex",
		"npc_academy_prefect",
		"npc_cloister_duelist",
		"npc_library_scholar",
		"npc_guildmaster_voss",
		"npc_guild_receptionist",
		"npc_elena_cross",
	]:
		assert_true(by_id.has(canonical_id), "canonical Academy/Guild NPC '%s' spawned and registered" % canonical_id)

	# Step live NPC articulation cleanly
	wld._update_npcs_articulation(0.05)
	assert_eq(wld.npcs.size(), 16, "WorldManager.npcs holds all spawned Academy & Guild NPCs")


func test_10_minecraft_architecture_pieces_lv1_and_3d_meshes() -> void:
	var jcs: JobCraftingSystem = track_node(JobCraftingScript.new()) as JobCraftingSystem
	jcs.ensure_catalog_loaded()

	var expected_pieces: Array[String] = [
		"arch_gothic_archway",
		"arch_vaulted_corridor",
		"arch_grand_double_door",
		"arch_stained_glass_window",
		"arch_grand_staircase",
		"arch_battlement_parapet",
		"arch_fluted_column",
		"arch_cloister_roof",
		"arch_stone_bridge",
		"arch_floating_chandelier",
	]
	var arch_list: Array[Dictionary] = jcs.get_architectural_pieces()
	assert_eq(arch_list.size(), 10, "JobCraftingSystem exposes all 10 architectural building pieces")

	var build_root: Node3D = track_child(Node3D.new()) as Node3D
	for idx in range(expected_pieces.size()):
		var pid: String = expected_pieces[idx]
		assert_true(jcs.recipes_by_id.has(pid), "catalog defines architectural piece '%s'" % pid)
		var rec: Dictionary = jcs.recipes_by_id[pid] as Dictionary
		assert_eq(int(rec.get("required_level", 99)), 1, "piece '%s' is unlocked at Lv. 1+" % pid)
		var placed: Dictionary = jcs.place_shelter_piece(pid, Vector3(float(idx) * 8.0, 0.0, 0.0), 0.0, build_root, null, false)
		assert_true(bool(placed.get("ok", false)), "place_shelter_piece constructs '%s'" % pid)

	assert_eq(build_root.get_child_count(), 10, "all 10 architectural pieces instantiated as 3D nodes")
	for child in build_root.get_children():
		var meshes: Array[MeshInstance3D] = []
		collect_mesh_instances_recursive(child, meshes)
		assert_true(meshes.size() >= 3, "piece '%s' builds rich multi-part 3D meshes (count=%d)" % [child.name, meshes.size()])

	# Verify arch_grand_double_door auto-opens on approach and swings door leaves
	var door_pos := Vector3(2.0 * 8.0, 0.0, 0.0) # idx 2 = arch_grand_double_door
	assert_eq(jcs.update_auto_doors(door_pos + Vector3(0.5, 0.0, 0.5), 3.2), 1, "arch_grand_double_door auto-opens on player approach")
	var door_node: Node3D = build_root.get_child(2) as Node3D
	var left_leaf: Node3D = door_node.get_node_or_null("DoorLeafLeft") as Node3D
	assert_not_null(left_leaf, "arch_grand_double_door has hinged DoorLeafLeft")
	if left_leaf != null:
		assert_lt(left_leaf.rotation_degrees.y, -45.0, "DoorLeafLeft swings open when player approaches")
	assert_eq(jcs.update_auto_doors(Vector3(100.0, 0.0, 100.0), 3.2), 1, "arch_grand_double_door auto-closes when player leaves")


func test_dawnlight_town_safe_zone_and_sunlit_panorama_preserved() -> void:
	assert_eq(EnemyScript.HUB_SAFE_ZONE_RADIUS, 50.0, "50m Dawnlight Town & Academy Safe Zone preserved")
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	assert_eq(wld.get_time_string(), "09:30 (Day)", "sunlit 09:30 (Day) golden-morning Title Menu panorama preserved")


func test_all_19_buildings_above_water_sealed_gables_and_zero_foliage_inside_footprints() -> void:
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld.world_seed = WorldManager.DEFAULT_WORLD_SEED
	wld._init_noise_generators(wld.world_seed)
	wld._ensure_shared_chunk_resources()

	var container: Node3D = track_child(Node3D.new(), wld) as Node3D
	var buildings: Array[Dictionary] = AcademyBuilderScript.build_all(wld, func(n: Node): container.add_child(n), null)
	assert_eq(buildings.size(), 19, "built all 19 walk-through buildings on default world seed")

	var underwater_buildings: Array[String] = []
	var unsealed_gables: Array[String] = []
	for b in buildings:
		var bid: String = String(b.get("id", ""))
		var center: Vector3 = b.get("center", Vector3.ZERO) as Vector3
		if center.y < 0.8:
			underwater_buildings.append("%s(y=%.2f)" % [bid, center.y])
		var bnode: Node = b.get("node") as Node
		var g_front: Node = bnode.find_child("GablePedimentWall_Front", true, false) if bnode != null else null
		var g_rear: Node = bnode.find_child("GablePedimentWall_Rear", true, false) if bnode != null else null
		if g_front == null or g_rear == null or not ((g_front as MeshInstance3D).mesh is ArrayMesh) or not ((g_rear as MeshInstance3D).mesh is ArrayMesh):
			unsealed_gables.append(bid)

	assert_true(underwater_buildings.is_empty(), "ALL 19 accessible buildings sit dry above water (center.y >= 0.8): " + ", ".join(PackedStringArray(underwater_buildings)))
	assert_true(unsealed_gables.is_empty(), "ALL 19 gabled buildings have weather-sealed front & rear ArrayMesh gable pediments: " + ", ".join(PackedStringArray(unsealed_gables)))

	# Build terrain chunks overlapping Dawnlight Town, Academy Great Hall, and outer buildings
	var checked_chunks: Dictionary = {}
	for b in buildings:
		var c: Vector3 = b.get("center", Vector3.ZERO) as Vector3
		var cc: Vector2i = wld.world_to_chunk(c)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := cc + Vector2i(dx, dz)
				if not checked_chunks.has(key):
					checked_chunks[key] = true
					wld._build_chunk_mesh(key)

	var intruding_props: Array[String] = []
	for coord_var in wld._chunk_props.keys():
		var plist: Array = wld._chunk_props[coord_var] as Array
		for p_var in plist:
			var pd: Dictionary = p_var as Dictionary
			var ppos: Vector3 = pd.get("pos", Vector3.ZERO) as Vector3
			var hit: Dictionary = wld.is_position_inside_building(ppos, 4.5)
			if not hit.is_empty():
				intruding_props.append("%s@%s inside %s" % [String(pd.get("kind", "prop")), str(ppos), String(hit.get("id", ""))])
	assert_true(intruding_props.is_empty(), "ZERO trees, rocks, or ores spawn inside ANY of the 19 building footprints: " + ", ".join(PackedStringArray(intruding_props)))

	# Verify all 16 Academy & Guild NPCs are properly grounded on building floor or dry terrain (zero underwater, zero floating!)
	var spawned: Array[Dictionary] = AcademyBuilderScript.spawn_academy_and_guild_npcs(wld, func(n: Node): container.add_child(n), wld.npcs)
	var bad_npcs: Array[String] = []
	for entry in spawned:
		var nid: String = String(entry.get("id", ""))
		var pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var bid: String = String(entry.get("building_id", ""))
		if not bid.is_empty():
			var binfo: Dictionary = AcademyBuilderScript.get_accessible_building(bid)
			var expected_y: float = (binfo["center"] as Vector3).y
			if absf(pos.y - expected_y) > 0.05 or pos.y < 0.8:
				bad_npcs.append("%s(y=%.2f vs bld=%.2f)" % [nid, pos.y, expected_y])
		else:
			var gy: float = wld.get_height_at(pos.x, pos.z)
			if absf(pos.y - gy) > 0.15 or pos.y < -0.1:
				bad_npcs.append("%s(y=%.2f vs ground=%.2f)" % [nid, pos.y, gy])
	assert_true(bad_npcs.is_empty(), "ALL 16 Academy & Guild NPCs are cleanly grounded on floor/terrain: " + ", ".join(PackedStringArray(bad_npcs)))

