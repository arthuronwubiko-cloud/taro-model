extends TarosTestSuite

## Automated verification for Section 3 Top-50 Visual Presentation & Architecture,
## Diegetic 3D Crafting/Kinetics/Fluid Feedback, and Wilderness Biome Landmarks.

const WorldScript := preload("res://scripts/world/world_manager.gd")
const AcademyBuilderScript := preload("res://scripts/world/academy_and_architecture_builder.gd")


func suite_name() -> String:
	return "top50_world_diegetic"


func after_each() -> void:
	AcademyBuilderScript.clear_registry()


func _assert_no_null_meshes(root_node: Node, label: String) -> int:
	var count: int = 0
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			count += 1
			assert_not_null((cur as MeshInstance3D).mesh, "%s MeshInstance3D '%s' has non-null mesh" % [label, cur.name])
		for ch in cur.get_children():
			stack.append(ch)
	return count


func test_architectural_cohesion_details_and_19_dry_buildings() -> void:
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld.world_seed = WorldManager.DEFAULT_WORLD_SEED
	wld._init_noise_generators(wld.world_seed)

	var container: Node3D = track_child(Node3D.new(), wld) as Node3D
	var buildings: Array[Dictionary] = AcademyBuilderScript.build_all(wld, func(n: Node): container.add_child(n), null)
	assert_eq(buildings.size(), 19, "All 19 walk-through buildings built")

	var low_buildings: Array[String] = []
	for b in buildings:
		var bid: String = String(b.get("id", ""))
		var center: Vector3 = b.get("center", Vector3.ZERO) as Vector3
		if center.y < 1.50:
			low_buildings.append("%s(y=%.2f)" % [bid, center.y])
		var bnode: Node = b.get("node") as Node
		assert_not_null(bnode.find_child("GablePedimentWall_Front", true, false), "%s keeps front weather-sealed gable pediment" % bid)
		assert_not_null(bnode.find_child("GablePedimentWall_Rear", true, false), "%s keeps rear weather-sealed gable pediment" % bid)
	assert_true(low_buildings.is_empty(), "ALL 19 buildings sit on dry land with center.y >= 1.50m: " + ", ".join(PackedStringArray(low_buildings)))

	var featured_ids: Array[String] = [
		"academy_great_hall",
		"academy_astral_library",
		"academy_dormitory_wing",
		"academy_artificer_workshop",
		"cathedral_sleepless_star",
	]
	for fid in featured_ids:
		var rec: Dictionary = AcademyBuilderScript.get_accessible_building(fid)
		var bnode: Node = rec.get("node") as Node
		assert_not_null(bnode, "Featured building '%s' node exists" % fid)
		assert_not_null(bnode.find_child("CornerQuoin_*", true, false), "%s has alternating limestone CornerQuoin blocks" % fid)
		assert_not_null(bnode.find_child("Buttress_*", true, false), "%s has sloped exterior wall Buttress" % fid)
		assert_not_null(bnode.find_child("EaveCorbel_*", true, false), "%s has corbelled EaveCorbel brackets" % fid)
		assert_not_null(bnode.find_child("RoofRidgeCrest_*", true, false), "%s has RoofRidgeCrest capping tiles" % fid)
		assert_not_null(bnode.find_child("ChimneyStack", true, false), "%s has stone ChimneyStack" % fid)
		assert_not_null(bnode.find_child("WallSconce_*", true, false), "%s has brass doorway WallSconce lanterns" % fid)
		assert_not_null(bnode.find_child("GroundedBasePlinth", true, false), "%s has dark GroundedBasePlinth" % fid)
		assert_not_null(bnode.find_child("InteriorBanner_*", true, false), "%s has woven InteriorBanner tapestries" % fid)
		assert_not_null(bnode.find_child("InteriorRunnerRug", true, false), "%s has woven InteriorRunnerRug" % fid)
		var meshes: int = _assert_no_null_meshes(bnode, fid)
		assert_gt(meshes, 35, "%s has rich handcrafted architectural mesh detail (%d meshes)" % [fid, meshes])

	# Verify carved bookshelves in Academy halls & library + raised Gothic rose window on Cathedral
	for shelf_bid in ["academy_great_hall", "academy_astral_library", "academy_dormitory_wing"]:
		var snode: Node = AcademyBuilderScript.get_accessible_building(shelf_bid).get("node") as Node
		assert_not_null(snode.find_child("CarvedBookshelf_*", true, false), "%s includes CarvedBookshelf interior props" % shelf_bid)

	var cath_node: Node = AcademyBuilderScript.get_accessible_building("cathedral_sleepless_star").get("node") as Node
	assert_not_null(cath_node.find_child("GothicRoseWindow", true, false), "Cathedral of the Sleepless Star keeps raised tracery GothicRoseWindow")


func test_diegetic_molten_smeltery_visuals_and_temp_responsiveness() -> void:
	var smeltery := ModularSmelteryForgingSystem.new()
	track_child(smeltery)
	var host := Node3D.new()
	track_child(host)

	var vis: Node3D = smeltery.build_diegetic_smeltery_visuals(host, Vector3(29.5, 1.75, 47.0))
	assert_not_null(vis, "build_diegetic_smeltery_visuals returns valid Node3D")
	assert_not_null(vis.find_child("SmelteryStoneHearth", true, false), "Smeltery has carved stone hearth")
	var basin: MeshInstance3D = vis.find_child("MoltenCrucibleBasin", true, false) as MeshInstance3D
	var stream: MeshInstance3D = vis.find_child("MoltenPouringStream", true, false) as MeshInstance3D
	var mold: Node3D = vis.find_child("CastingIngotMold", true, false) as Node3D
	var ember0: Node3D = vis.find_child("SmelteryEmberMote_0", true, false) as Node3D
	var light: OmniLight3D = vis.find_child("SmelteryHearthLight", true, false) as OmniLight3D
	assert_not_null(basin, "Smeltery has MoltenCrucibleBasin")
	assert_not_null(stream, "Smeltery has animated MoltenPouringStream")
	assert_not_null(mold, "Smeltery has CastingIngotMold")
	assert_not_null(ember0, "Smeltery has rising SmelteryEmberMote particles")
	assert_not_null(light, "Smeltery has practical SmelteryHearthLight")
	assert_gt(_assert_no_null_meshes(vis, "DiegeticSmeltery"), 20, "Diegetic smeltery has >20 non-null meshes")

	# Ambient baseline vs lava-heated (1350C) dynamic intensification
	var cool_heat: float = smeltery.get_diegetic_heat_factor()
	var cool_stream_emit: float = float((stream.material_override as ShaderMaterial).get_shader_parameter("emission_energy")) if stream.material_override is ShaderMaterial else (stream.material_override as StandardMaterial3D).emission_energy_multiplier
	var cool_light_e: float = light.light_energy
	var ember_pos_before: Vector3 = ember0.position

	smeltery.add_fuel("lava", 1.0)
	smeltery.update_diegetic_smeltery_visuals(0.45)

	var hot_heat: float = smeltery.get_diegetic_heat_factor()
	var hot_stream_emit: float = float((stream.material_override as ShaderMaterial).get_shader_parameter("emission_energy")) if stream.material_override is ShaderMaterial else (stream.material_override as StandardMaterial3D).emission_energy_multiplier
	var hot_light_e: float = light.light_energy
	assert_gt(hot_heat, cool_heat + 0.80, "Heating smeltery with lava increases heat factor dynamically")
	assert_gt(hot_stream_emit, cool_stream_emit + 1.5, "Molten pouring stream emission intensifies with smeltery temperature")
	assert_gt(hot_light_e, cool_light_e + 1.0, "Smeltery hearth light energy intensifies with smeltery temperature")
	assert_gt(ember0.position.distance_to(ember_pos_before), 0.05, "Amber ember motes animate upward smoothly")

	# Verify Dawnlight Town smithy/promenade mount spot does not clip any of the 19 buildings
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld.world_seed = WorldManager.DEFAULT_WORLD_SEED
	wld._init_noise_generators(wld.world_seed)
	var b_cont: Node3D = track_child(Node3D.new(), wld) as Node3D
	AcademyBuilderScript.build_all(wld, func(n: Node): b_cont.add_child(n), null)
	var sm_gy: float = wld.get_terrain_height(29.5, 47.0)
	var clip_hit: Dictionary = wld.is_position_inside_building(Vector3(29.5, sm_gy, 47.0), 3.0)
	assert_true(clip_hit.is_empty(), "Dawnlight Town smithy/promenade smeltery position (29.5, 47.0) is clear of all 19 buildings")


func test_create_conveyor_belt_ingots_advance_with_rpm() -> void:
	var wfs := WaterFlowSystem.new()
	wfs.auto_simulate = false
	track_child(wfs)
	wfs.build_dawnlight_town_aqueduct(Vector3i(6, 0, 21))

	var ks := CreateKineticsSystem.new()
	ks.auto_simulate = false
	ks.set_water_flow_system(wfs)
	track_child(ks)
	ks.setup_dawnlight_town_mill(Vector3i(6, 0, 21))

	var host := Node3D.new()
	track_child(host)
	var mill_root: Node3D = ks.build_steampunk_mill_visuals(host)
	assert_not_null(mill_root, "Steampunk mill visuals built")
	assert_not_null(mill_root.find_child("SteampunkConveyorBelt", true, false), "Steampunk mill includes SteampunkConveyorBelt")
	assert_not_null(mill_root.find_child("ConveyorBeltTrack", true, false), "Conveyor belt includes track mesh")

	var items: Array[Node3D] = ks.get_conveyor_item_nodes()
	assert_true(items.size() >= 4, "Conveyor belt populates 4-6 gliding brass/copper ingots & cogs (actual: %d)" % items.size())
	_assert_no_null_meshes(mill_root, "SteampunkMillWithConveyor")

	var x0_before: float = items[0].position.x
	var prog_before: float = ks.get_conveyor_progress()
	ks.update_visuals(0.6)
	var x0_after: float = items[0].position.x
	var prog_after: float = ks.get_conveyor_progress()
	assert_gt(prog_after, prog_before + 0.05, "Conveyor belt progress advances proportionally to live network RPM")
	assert_true(absf(x0_after - x0_before) > 0.10, "Brass/copper ingots glide smoothly along the conveyor track")

	# Overstressing the network halts RPM -> conveyor pauses cleanly
	ks.register_kinetic_node("extra_load_press_1", "mechanical_press", Vector3(22.0, 0.5, 48.0))
	ks.register_kinetic_node("extra_load_press_2", "mechanical_press", Vector3(23.0, 0.5, 48.0))
	ks.connect_nodes("town_small_cog", "extra_load_press_1", "coaxial")
	ks.connect_nodes("town_small_cog", "extra_load_press_2", "coaxial")
	ks.evaluate_network()
	assert_true(ks.is_overstressed, "Added load triggers overstress halt")
	var prog_halted: float = ks.get_conveyor_progress()
	ks.update_visuals(0.5)
	assert_approx(ks.get_conveyor_progress(), prog_halted, 0.0001, "Conveyor belt halts cleanly at 0 RPM when overstressed")


func test_water_flow_animated_foam_chevrons_and_cell_count_integrity() -> void:
	var wfs := WaterFlowSystem.new()
	wfs.auto_simulate = false
	track_child(wfs)
	wfs.build_dawnlight_town_aqueduct(Vector3i(6, 0, 21))

	var host := Node3D.new()
	track_child(host)
	var vis: Node3D = wfs.build_water_channel_visuals(host)
	assert_not_null(vis, "Water channel visuals built")
	assert_eq(vis.get_child_count(), wfs.get_active_cell_count(), "FluidCell child count on WaterFlowVisuals matches active cell count")
	assert_gt(wfs.get_foam_ripple_count(), 10, "Aqueduct canal populates scrolling white/cyan foam ripple chevrons")
	_assert_no_null_meshes(vis, "WaterFlowWithFoam")

	var ripples: Array[Node3D] = wfs.get_foam_ripple_nodes()
	var pos_before: Vector3 = ripples[0].position
	wfs.update_water_visuals(0.35)
	assert_approx(wfs.get_foam_anim_time(), 0.35, 0.001, "Water foam animation timer advances")
	assert_gt(ripples[0].position.distance_to(pos_before), 0.02, "Foam chevron ripples scroll smoothly downstream along water canal")


func test_wilderness_biome_landmarks_deterministic_dry_and_clear() -> void:
	# 1. Verify all 3 landmark archetypes build cleanly with crisp handcrafted silhouettes
	var direct_host := Node3D.new()
	track_child(direct_host)
	var arch_node: Node3D = WorldDressingHelper.build_biome_landmark("ruin_arch", Vector3(0, 2, 0), 0.2, Color(0.32, 0.86, 0.56), func(n: Node): direct_host.add_child(n))
	var mono_node: Node3D = WorldDressingHelper.build_biome_landmark("rune_monolith", Vector3(12, 2, 0), 0.5, Color(0.72, 0.48, 1.0), func(n: Node): direct_host.add_child(n))
	var way_node: Node3D = WorldDressingHelper.build_biome_landmark("trail_waymarker", Vector3(24, 2, 0), 1.1, Color(0.96, 0.78, 0.32), func(n: Node): direct_host.add_child(n))

	assert_not_null(arch_node.find_child("RuinPillar_L", true, false), "ruin_arch has twin pillars")
	assert_not_null(arch_node.find_child("BrokenLintel", true, false), "ruin_arch has broken stone lintel")
	assert_not_null(arch_node.find_child("HangingLantern", true, false), "ruin_arch has hanging lantern")
	assert_not_null(mono_node.find_child("CentralObelisk", true, false), "rune_monolith has central obelisk")
	assert_not_null(mono_node.find_child("RuneSigilBand_0", true, false), "rune_monolith has glowing rune sigil bands")
	assert_not_null(mono_node.find_child("BaseAltar", true, false), "rune_monolith has stone base altar")
	assert_not_null(way_node.find_child("StoneCairnBase", true, false), "trail_waymarker has stone cairn base")
	assert_not_null(way_node.find_child("TrailLantern", true, false), "trail_waymarker has trail lantern")
	assert_not_null(way_node.find_child("ClothPennant", true, false), "trail_waymarker has fluttering cloth pennant")
	assert_gt(_assert_no_null_meshes(direct_host, "BiomeLandmarksDirect"), 30, "All 3 biome landmark archetypes have >30 non-null meshes")

	# 2. Verify WorldManager deterministic wilderness placement (10-12 landmarks, r>=82m, dry land y>=1.4m, 0 inside buildings or caves)
	var wld1: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld1.world_seed = WorldManager.DEFAULT_WORLD_SEED
	wld1._init_noise_generators(wld1.world_seed)
	wld1._landmarks_root = track_child(Node3D.new(), wld1) as Node3D
	AcademyBuilderScript.build_all(wld1, Callable(wld1, "_add_landmark_child"), null)
	wld1._build_natural_caves()
	wld1._build_wilderness_landmarks()

	var lms1: Array[Dictionary] = wld1.get_wilderness_landmarks()
	assert_true(lms1.size() >= 10 and lms1.size() <= 12, "Spawns 10-12 outer wilderness biome landmarks (actual: %d)" % lms1.size())

	var seen_kinds: Dictionary = {}
	var bad_placements: Array[String] = []
	for lm in lms1:
		var lid: String = String(lm.get("id", ""))
		var kind: String = String(lm.get("kind", ""))
		var pos: Vector3 = lm.get("position", Vector3.ZERO) as Vector3
		seen_kinds[kind] = true
		var r_xz: float = Vector2(pos.x, pos.z).length()
		if r_xz < 82.0:
			bad_placements.append("%s:r=%.1f<82" % [lid, r_xz])
		if pos.y < 1.4:
			bad_placements.append("%s:y=%.2f<1.4" % [lid, pos.y])
		if not wld1.is_position_inside_building(pos, 6.0).is_empty():
			bad_placements.append("%s:inside_building" % lid)
		for cave_var in wld1.get_natural_caves():
			var cave: Dictionary = cave_var as Dictionary
			var cp: Vector3 = cave.get("position", Vector3.ZERO) as Vector3
			var min_c_dist: float = float(cave.get("radius", 9.0)) + 8.0
			if Vector2(pos.x - cp.x, pos.z - cp.z).length() < min_c_dist:
				bad_placements.append("%s:too_close_to_cave" % lid)

	assert_true(seen_kinds.has("ruin_arch") and seen_kinds.has("rune_monolith") and seen_kinds.has("trail_waymarker"), "Wilderness landmarks include all 3 archetypes (ruin_arch, rune_monolith, trail_waymarker)")
	assert_true(bad_placements.is_empty(), "All wilderness landmarks satisfy r>=82m, y>=1.4m, clear of buildings & caves: " + ", ".join(PackedStringArray(bad_placements)))

	# 3. Verify identical seed produces exact deterministic positions
	var wld2: WorldManager = track_child(WorldScript.new()) as WorldManager
	wld2.world_seed = WorldManager.DEFAULT_WORLD_SEED
	wld2._init_noise_generators(wld2.world_seed)
	wld2._landmarks_root = track_child(Node3D.new(), wld2) as Node3D
	AcademyBuilderScript.build_all(wld2, Callable(wld2, "_add_landmark_child"), null)
	wld2._build_natural_caves()
	wld2._build_wilderness_landmarks()

	var lms2: Array[Dictionary] = wld2.get_wilderness_landmarks()
	assert_eq(lms1.size(), lms2.size(), "Deterministic landmark count matches for identical seed")
	for i in range(mini(lms1.size(), lms2.size())):
		assert_eq(String(lms1[i]["id"]), String(lms2[i]["id"]), "Landmark %d id deterministic" % i)
		assert_approx((lms1[i]["position"] as Vector3).distance_to(lms2[i]["position"] as Vector3), 0.0, 0.001, "Landmark %d position deterministic" % i)

	# 4. Verify refined daytime atmospheric lighting/fog balance
	wld1._build_environment_and_sun()
	wld1._update_day_night_lighting()
	var env: Environment = wld1.world_env.environment
	assert_not_null(env, "WorldManager creates Environment")
	assert_true(env.fog_enabled, "Daytime atmospheric horizon mist is enabled")
	assert_gt(env.fog_light_color.r, env.fog_light_color.b, "Daytime fog carries subtle warm sunlit tint (R > B)")
	assert_true(env.fog_density >= 0.0008 and env.fog_density <= 0.004, "Daytime fog density is subtle and readable")
