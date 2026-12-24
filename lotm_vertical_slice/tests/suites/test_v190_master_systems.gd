extends TarosTestSuite


func suite_name() -> String:
	return "v190_master_systems"


func test_devil_fruit_120_catalog_and_audit() -> void:
	var fps := FruitPowerSystem.new()
	fps.load_catalog()
	var report: Dictionary = DevilFruitAudit.run_audit(fps)
	assert_true(bool(report.get("ok", false)), "DevilFruitAudit passes with all 111 MinePiece + 9 Taros fruits")
	assert_eq(int(report.get("total", 0)), 120, "Catalog has exactly 120 fruits")
	assert_eq(int(report.get("minepiece_count", 0)), 111, "Catalog has all 111 MinePiece fruits (74 canon + 64B + 36 exclusives)")
	assert_true((report.get("errors", []) as Array).is_empty(), "Zero audit errors in fruits_catalog.json")
	fps.free()


func test_yami_dual_fruit_exp_books_and_world_drops() -> void:
	var fps := FruitPowerSystem.new()
	fps.load_catalog()
	assert_eq(fps.fruits_by_id.size(), 120, "FruitPowerSystem loads all 120 fruits")
	fps.owned_fruits["yami_yami_dark"] = 1
	fps.owned_fruits["gura_gura_tremor"] = 1
	fps.active_fruit_id = "yami_yami_dark"
	assert_true(fps.can_equip_secondary_fruit(), "Yami Yami no Mi unlocks 2nd Devil Fruit slot")
	var sec_res: Dictionary = fps.equip_secondary_fruit("gura_gura_tremor")
	assert_true(bool(sec_res.get("ok", false)), "Can equip Gura Gura as secondary fruit")
	assert_eq(fps.secondary_fruit_id, "gura_gura_tremor", "Secondary fruit slot stores Gura Gura")

	var book_res: Dictionary = fps.apply_exp_book("enchanted_book")
	assert_true(bool(book_res.get("ok", false)), "Enchanted Book applies to active fruit")
	assert_eq(int(book_res.get("xp_gained", 0)), 20000, "Enchanted Book grants 20,000 EXP")

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var drop: String = ""
	for attempt in range(8):
		drop = fps.roll_world_fruit_drop("cave_pedestal", rng)
		if not drop.is_empty():
			break
	assert_true(not drop.is_empty() and fps.fruits_by_id.has(drop), "Cave pedestal rolls a valid Devil Fruit id")
	fps.free()


func test_auto_cave_generator_density_strata_and_unload() -> void:
	var gen := AutoCaveGenerator.new()
	gen.configure(1900190)
	var height_fn: Callable = func(_x: float, _z: float) -> float: return 22.0
	var caves: Array[Dictionary] = gen.generate_caves_for_chunk(0, 0, 64.0, height_fn, "Emerald Whisperwoods")
	assert_true(caves is Array, "AutoCaveGenerator returns cave chamber list")
	assert_eq(gen.get_cached_chunk_count(), 1, "Generated cave chunk is cached")
	assert_eq(gen.get_stratum_at_depth(2.0), "topsoil", "Shallow depth is topsoil")
	assert_eq(gen.get_stratum_at_depth(12.0), "stone", "Mid depth is stone")
	assert_eq(gen.get_stratum_at_depth(28.0), "deep_slate", "Deep depth is deep_slate")
	assert_eq(gen.get_stratum_at_depth(55.0), "basalt", "Abyssal depth is basalt")
	var d_val: float = gen.sample_cave_density(Vector3(12.0, 4.0, 18.0), 22.0)
	assert_true(d_val >= -1.0 and d_val <= 1.0, "Signed cave density stays bounded in [-1, 1]")
	gen.unload_chunk(0, 0)
	assert_eq(gen.get_cached_chunk_count(), 0, "Unloading cave chunk frees cached RAM cleanly")


func test_material_factory_and_realistic_grapple_rig() -> void:
	var mat_steel := MaterialFactory.make_pbr_metal("test_steel", Color(0.65, 0.70, 0.75), 0.25, 0.95, 0.1)
	assert_true(mat_steel != null and mat_steel.normal_enabled, "MaterialFactory metal preset has procedural normal map")
	var mat_rope := MaterialFactory.make_braided_steel_rope_material()
	assert_true(mat_rope != null and mat_rope.normal_enabled, "Braided steel rope material has procedural normal map")
	var mat_fruit := MaterialFactory.make_swirled_fruit_material("test_gomu", Color(0.55, 0.22, 0.78), Color(0.85, 0.45, 0.95))
	assert_true(mat_fruit != null and mat_fruit.normal_enabled, "Swirled Devil Fruit PBR material has spiral normal map")

	var rig := RealisticGrappleRig.new()
	rig.build_rig()
	assert_true(rig.winch_root != null and rig.spool_drum != null, "Winch housing and brass spool drum built")
	assert_eq(rig.talon_pivots.size(), 4, "Articulated 4-prong spring-steel folding talon claw built")
	assert_eq(rig.rope_segment_meshes.size(), RealisticGrappleRig.ROPE_SEGMENTS, "Segmented cylindrical 3D rope built")
	rig.anchor_at(Vector3(0.0, 18.0, 0.0), Vector3(0.0, 4.0, 0.0))
	var v_out: Vector3 = rig.solve_pendulum_velocity(Vector3(0.0, 2.0, 0.0), Vector3(4.0, -10.0, 0.0), 0.016, 0.5)
	assert_true(v_out.y > -10.0, "Pendulum radial constraint arrests downward drop and reels upward")
	rig.release()
	assert_eq(rig.state, RealisticGrappleRig.GrappleState.IDLE, "Grapple release returns to IDLE")
	rig.free()


func test_harvestcraft_full_loop_and_spice_of_life() -> void:
	var hc := HarvestCraftSystem.new()
	hc.load_catalog()
	assert_eq(hc.get_garden_for_biome("jungle"), "tropical_garden", "Jungle maps to Tropical Garden")
	assert_eq(hc.get_garden_for_biome("taiga"), "frost_garden", "Taiga maps to Frost Garden")
	var drops: Array[String] = hc.harvest_wild_garden("windy_garden", 77)
	assert_eq(drops.size(), 3, "Wild garden yields 3 starter seed drops")

	hc.plant_crop("wheat", Vector3.ZERO)
	hc.place_apiary(Vector3(2.0, 0.0, 0.0), true)
	hc.plant_orchard_tree("apple_tree", Vector3(6.0, 0.0, 0.0))
	hc.plant_bark_tree("cinnamon_tree", Vector3(10.0, 0.0, 0.0))
	hc.place_trap("ground_trap", "veggie_bait", Vector3(4.0, 0.0, 4.0))
	hc.place_trap("water_trap", "fish_bait", Vector3(14.0, 0.0, 4.0))
	hc.tick_simulation(65.0)
	assert_eq(hc.harvest_crop(0), 2, "Pollinated wheat matures and harvests 2x")
	assert_eq(hc.harvest_orchard_tree(0), "apple", "Perennial apple tree harvests fruit without felling")
	assert_eq(hc.harvest_bark_tree(0), "cinnamon_bark", "Cinnamon bark tree harvests non-destructively")
	assert_true(hc.get_item_count("honey_jar") >= 1, "Apiary produces honey jar")
	assert_true(hc.get_item_count("cod") >= 1, "Water trap catches fish")

	# Multi-step culinary chain: wheat -> flour -> dough -> artisan_bread -> honey_cinnamon_toast
	hc.add_item("fresh_water", 3)
	hc.add_item("pineapple", 1)
	hc.add_item("coffee_bean", 1)
	assert_true(bool(hc.cook_recipe("flour").get("ok", false)), "Mortar & Pestle grinds wheat to flour")
	assert_true(bool(hc.cook_recipe("dough").get("ok", false)), "Mixing Bowl mixes flour + water to dough")
	assert_true(bool(hc.cook_recipe("artisan_bread").get("ok", false)), "Bakeware bakes artisan bread")
	assert_true(bool(hc.cook_recipe("honey_cinnamon_toast").get("ok", false)), "Skillet cooks honey cinnamon toast")
	assert_true(bool(hc.cook_recipe("pineapple_juice").get("ok", false)), "Juicer presses pineapple juice")
	assert_true(bool(hc.cook_recipe("espresso_tonic").get("ok", false)), "Saucepan brews espresso tonic")

	# Spice of Life dietary diversity milestone (3 unique meals)
	hc.eat_meal("honey_cinnamon_toast")
	hc.eat_meal("pineapple_juice")
	var third: Dictionary = hc.eat_meal("espresso_tonic")
	assert_eq(int(third.get("unique_meals_eaten", 0)), 3, "Tracks 3 unique HarvestCraft meals eaten")
	var bonuses: Dictionary = hc.get_spice_of_life_bonuses()
	assert_eq(float(bonuses.get("bonus_max_hp", 0.0)), 10.0, "3 unique meals unlock +10 max HP milestone")

	var buy_res: Dictionary = hc.buy_from_market("taro_root_seed")
	assert_true(bool(buy_res.get("ok", false)), "Market block sells seeds for Berries")
	hc.free()


func test_analog_stick_widget_and_world_permission_service() -> void:
	var sticks := AnalogStickHardwareWidget.new()
	sticks.set_stick_axes(Vector2(1.0, -0.5), Vector2(-0.5, 1.0), true, false)
	assert_true(sticks.left_gimbal_pivot != null and sticks.right_gimbal_pivot != null, "Both left concave and right sniper convex gimbals exist")
	assert_true(sticks.left_clicked and not sticks.right_clicked, "L3/R3 axial click states tracked")
	sticks.free()

	var wps := WorldPermissionService.new()
	assert_eq(wps.get_registered_mod_count(), 30, "All 30 mod integrations registered")
	assert_true(wps.get_items_for_tag("tag:crop").size() >= 8, "Unified tag:crop registry populated")
	wps.set_role("alice", "player")
	wps.set_role("bob", "player")
	wps.set_role("mod1", "moderator")
	assert_true(wps.claim_chunk("alice", 2, -3), "Alice claims chunk (2, -3)")
	assert_true(wps.can_edit_chunk("alice", 2, -3), "Owner can edit claimed chunk")
	assert_false(wps.can_edit_chunk("bob", 2, -3), "Non-ally cannot edit claimed chunk")
	assert_true(wps.is_explosion_protected(2, -3), "Claimed chunk has explosion grief protection")
	wps.add_chunk_ally("alice", 2, -3, "bob")
	assert_true(wps.can_edit_chunk("bob", 2, -3), "Added ally can edit claimed chunk")

	wps.log_action("griefer", "block_break", Vector3(5.0, 2.0, 5.0), "oak_planks", "air", 100.0)
	var restored: Array[Dictionary] = wps.rollback_radius("mod1", Vector3(5.0, 2.0, 5.0), 8.0, 50.0)
	assert_eq(restored.size(), 1, "Moderator Ledger rollback restores griefed block within radius")

	var snap: Dictionary = wps.capture_spark_snapshot(12, 9)
	assert_true(bool(snap.get("within_8gb_budget", false)), "Spark telemetry confirms 8GB RAM budget")
	assert_eq(wps.enqueue_chunky_radius(0, 0, 1), 9, "Chunky queues 3x3 chunk ring")
	assert_eq(wps.step_chunky_pregen(3).size(), 3, "Chunky steps throttled pre-generation")
	wps.free()
