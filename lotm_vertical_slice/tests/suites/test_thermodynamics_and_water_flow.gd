extends TarosTestSuite

## Comprehensive automated tests for:
##   1. ThermodynamicsAndFluxSystem (biomes, day/night, shelter, heating/cooling,
##      air conditioner, player thermal states, Arcane Flux dynamos/fluxducts/cells/
##      machines, and thermodynamic heat curves).
##   2. WaterFlowSystem (finite 7-cell spread, source drain, gravity waterfalls,
##      2x2 and 1x3 infinite water sources, flow velocity coupling, 3D visuals).
##   3. GuildSystem (F->S rank progression, discounts, crest titles, bounty board
##      lifecycle, NPC briefings, and save/load serialization).


func suite_name() -> String:
	return "thermodynamics_and_water_flow"


func _make_water_system() -> WaterFlowSystem:
	var wfs := WaterFlowSystem.new()
	wfs.auto_simulate = false
	track_child(wfs)
	return wfs


func _make_thermo_system(wfs: WaterFlowSystem = null) -> ThermodynamicsAndFluxSystem:
	var sys := ThermodynamicsAndFluxSystem.new()
	if wfs != null:
		sys.set_water_flow_system(wfs)
	track_child(sys)
	return sys


func _make_guild_system() -> GuildSystem:
	var gs := GuildSystem.new()
	track_child(gs)
	return gs


# ---------------------------------------------------------------------------
# 1. Thermodynamics: Biomes, Day/Night, Shelter, Emitters & Air Conditioner
# ---------------------------------------------------------------------------

func test_biome_temperatures_and_day_night_swing() -> void:
	var sys := _make_thermo_system()

	assert_approx(sys.get_biome_base_temp_c("dawnlight_town"), 21.0, 0.01, "Dawnlight Town base temp")
	assert_approx(sys.get_biome_base_temp_c("emerald_whisperwoods"), 18.0, 0.01, "Whisperwoods base temp")
	assert_approx(sys.get_biome_base_temp_c("sunscorch_desert"), 44.0, 0.01, "Sunscorch Desert base temp")
	assert_approx(sys.get_biome_base_temp_c("frostpeak_tundra"), -12.0, 0.01, "Frostpeak Tundra base temp")
	assert_approx(sys.get_biome_base_temp_c("obsidian_ashlands"), 52.0, 0.01, "Obsidian Ashlands base temp")
	assert_approx(sys.get_biome_base_temp_c("harbor_of_dawn"), 23.0, 0.01, "Harbor of Dawn base temp")
	assert_approx(sys.get_biome_base_temp_c("tinkertown"), 26.0, 0.01, "Tinkertown base temp")
	assert_approx(sys.get_biome_base_temp_c("natural_caves"), 14.0, 0.01, "Natural Caves base temp")

	assert_approx(sys.get_time_of_day_delta_c(0.0), -8.0, 0.01, "Midnight swing is -8C")
	assert_approx(sys.get_time_of_day_delta_c(0.5), 5.0, 0.01, "Noon swing is +5C")

	var tundra_night: float = sys.get_ambient_temperature_c(Vector3.ZERO, "frostpeak_tundra", 0.0, false)
	var desert_noon: float = sys.get_ambient_temperature_c(Vector3.ZERO, "sunscorch_desert", 0.5, false)
	assert_approx(tundra_night, -20.0, 0.05, "Tundra at midnight is -20C")
	assert_approx(desert_noon, 49.0, 0.05, "Desert at noon is 49C")


func test_shelter_insulation_and_thermal_emitters() -> void:
	var sys := _make_thermo_system()
	sys.register_shelter_volume("tundra_cabin", Vector3(10, 0, 10), Vector3(5, 4, 5), 10.0)

	var outside_cold: float = sys.get_ambient_temperature_c(Vector3(0, 0, 0), "frostpeak_tundra", 0.0, false)
	var inside_cold: float = sys.get_ambient_temperature_c(Vector3(10, 0, 10), "frostpeak_tundra", 0.0, false)
	assert_approx(inside_cold - outside_cold, 10.0, 0.05, "Shelter adds +10C insulation in freezing tundra")

	var outside_hot: float = sys.get_ambient_temperature_c(Vector3(0, 0, 0), "sunscorch_desert", 0.5, false)
	var inside_hot: float = sys.get_ambient_temperature_c(Vector3(10, 0, 10), "sunscorch_desert", 0.5, false)
	assert_approx(outside_hot - inside_hot, 10.0, 0.05, "Shelter subtracts -10C insulation in scorching desert")

	# Campfire heats nearby area and falls off with distance
	sys.register_thermal_emitter("camp_1", "campfire", Vector3(20, 0, 0))
	var at_camp: float = sys.get_ambient_temperature_c(Vector3(20, 0, 0), "frostpeak_tundra", 0.0, false)
	var mid_camp: float = sys.get_ambient_temperature_c(Vector3(24, 0, 0), "frostpeak_tundra", 0.0, false)
	var far_camp: float = sys.get_ambient_temperature_c(Vector3(35, 0, 0), "frostpeak_tundra", 0.0, false)
	assert_approx(at_camp - outside_cold, 18.0, 0.05, "Campfire adds +18C at center")
	assert_approx(mid_camp - outside_cold, 9.0, 0.05, "Campfire falls off linearly at half radius")
	assert_approx(far_camp, outside_cold, 0.05, "Campfire has zero effect outside radius")

	# Cryo cooler cools hot desert
	sys.register_thermal_emitter("cryo_1", "cryo_cooler", Vector3(-20, 0, 0))
	var at_cryo: float = sys.get_ambient_temperature_c(Vector3(-20, 0, 0), "sunscorch_desert", 0.5, false)
	assert_approx(outside_hot - at_cryo, 20.0, 0.05, "Cryo cooler cools by -20C at center")


func test_arcane_air_conditioner_bidirectional_and_stackable() -> void:
	var sys := _make_thermo_system()
	var pos := Vector3(5, 0, 5)
	sys.register_thermal_emitter("ac_1", "arcane_air_conditioner", pos)

	# Pulls extreme cold upward toward 21C
	var tundra_no_ac: float = -20.0
	var tundra_one_ac: float = sys.get_ambient_temperature_c(pos, "frostpeak_tundra", 0.0, false)
	assert_approx(tundra_one_ac, tundra_no_ac + 18.0, 0.05, "1 AC pulls -20C tundra up to -2C")

	# Pulls extreme heat downward toward 21C
	var ash_no_ac: float = 57.0
	var ash_one_ac: float = sys.get_ambient_temperature_c(pos, "obsidian_ashlands", 0.5, false)
	assert_approx(ash_one_ac, ash_no_ac - 18.0, 0.05, "1 AC pulls 57C ashlands down to 39C")

	# Stacking 2nd & 3rd AC brings both extremes right into 21C comfort zone without overshooting
	sys.register_thermal_emitter("ac_2", "arcane_air_conditioner", pos)
	sys.register_thermal_emitter("ac_3", "arcane_air_conditioner", pos)
	assert_approx(sys.get_ambient_temperature_c(pos, "frostpeak_tundra", 0.0, false), 21.0, 0.05, "Stacked ACs cap at 21C from cold")
	assert_approx(sys.get_ambient_temperature_c(pos, "obsidian_ashlands", 0.5, false), 21.0, 0.05, "Stacked ACs cap at 21C from heat")


func test_player_thermal_states_wetness_and_armor() -> void:
	var wfs := _make_water_system()
	var sys := _make_thermo_system(wfs)

	var freezing: Dictionary = sys.get_player_thermal_status(Vector3.ZERO, "frostpeak_tundra", 0.0)
	assert_eq(freezing["state"], "freezing", "Tundra midnight triggers freezing state")
	assert_gt(float(freezing["hp_drain_per_sec"]), 0.0, "Freezing drains HP")
	assert_gt(float(freezing["stamina_drain_mult"]), 1.3, "Freezing increases stamina drain")

	var comfortable: Dictionary = sys.get_player_thermal_status(Vector3.ZERO, "dawnlight_town", 0.5)
	assert_eq(comfortable["state"], "comfortable", "Dawnlight Town noon is comfortable")
	assert_approx(float(comfortable["hp_drain_per_sec"]), 0.0, 0.001, "Comfortable has zero HP drain")

	var overheating: Dictionary = sys.get_player_thermal_status(Vector3.ZERO, "obsidian_ashlands", 0.5)
	assert_eq(overheating["state"], "overheating", "Ashlands noon triggers overheating")
	assert_gt(float(overheating["hydration_drain_mult"]), 1.8, "Overheating spikes hydration drain")

	# Water wetness cooling when standing in a WaterFlowSystem cell
	var water_cell := Vector3i(3, 0, 3)
	wfs.place_water_source(water_cell)
	var wet_pos: Vector3 = wfs.cell_to_world_center(water_cell) + Vector3(0, 0.5, 0)
	var dry_desert: Dictionary = sys.get_player_thermal_status(Vector3(30, 0, 30), "sunscorch_desert", 0.25)
	var wet_desert: Dictionary = sys.get_player_thermal_status(wet_pos, "sunscorch_desert", 0.25)
	assert_approx(float(wet_desert["wetness"]), 1.0, 0.01, "Standing in water sets wetness=1.0")
	assert_approx(float(dry_desert["felt_temp_c"]) - float(wet_desert["felt_temp_c"]), 8.0, 0.05, "Wetness cools player by 8C")

	# Armor insulation mitigates freezing
	var insulated: Dictionary = sys.get_player_thermal_status(Vector3.ZERO, "frostpeak_tundra", 0.0, {"cold_insulation": 35.0})
	assert_eq(insulated["state"], "comfortable", "Heavy cold armor brings freezing tundra into comfortable band")


# ---------------------------------------------------------------------------
# 2. Arcane Flux Network: Dynamos, Fluxducts, Energy Cells, Machines & Heat
# ---------------------------------------------------------------------------

func test_flux_network_dynamos_cells_and_pulverizer_doubling() -> void:
	var sys := _make_thermo_system()

	sys.register_flux_node("steam_1", "steam_dynamo", Vector3(0, 0, 0), {"fuel": 100.0, "water_mb": 2000.0})
	sys.register_flux_node("cell_1", "thermal_energy_cell", Vector3(4, 0, 0))
	sys.register_flux_node("pulv_1", "pulverizer", Vector3(8, 0, 0))

	assert_true(sys.connect_fluxduct("steam_1", "cell_1", 200.0), "Connect dynamo -> cell")
	assert_true(sys.connect_fluxduct("cell_1", "pulv_1", 200.0), "Connect cell -> pulverizer")
	assert_true(sys.queue_machine_job("pulv_1", "raw_iron_ore", 2), "Queue 2 raw iron ore in pulverizer")

	# Run 12 seconds of simulation
	for _i in range(12):
		sys.tick_flux_network(1.0)

	var pulv: Dictionary = sys.get_flux_node("pulv_1")
	var inv: Dictionary = pulv["output_inventory"]
	assert_eq(int(inv.get("iron_dust", 0)), 4, "Pulverizer doubles 2 raw_iron_ore into 4 iron_dust")

	var cell: Dictionary = sys.get_flux_node("cell_1")
	assert_gt(float(cell["stored_af"]), 0.0, "Thermal Energy Cell buffered excess Arcane Flux")
	assert_approx(float(cell["max_storage_af"]), 50000.0, 0.1, "Thermal Energy Cell has 50,000 AF capacity")

	# Steam dynamo emits +12C localized heat aura while running
	var hot_near_steam: float = sys.get_ambient_temperature_c(Vector3(0, 0, 0), "dawnlight_town", 0.25, false)
	var base_temp: float = sys.get_ambient_temperature_c(Vector3(50, 0, 50), "dawnlight_town", 0.25, false)
	assert_gt(hot_near_steam, base_temp + 10.0, "Running steam_dynamo emits +12C localized heat")


func test_hydro_kinetic_dynamo_powered_by_flowing_water() -> void:
	var wfs := _make_water_system()
	var sys := _make_thermo_system(wfs)

	# Create a flowing water channel: source at (0,0,0) flowing toward +X
	wfs.place_water_source(Vector3i(0, 0, 0))
	wfs.step_flow_until_stable(10)

	var flowing_cell := Vector3i(2, 0, 0)
	var turbine_pos: Vector3 = wfs.cell_to_world_center(flowing_cell) + Vector3(0, 0.5, 0)
	assert_gt(wfs.get_flow_speed_at(turbine_pos), 0.5, "Flowing channel cell has positive current speed")

	sys.register_flux_node("hydro_1", "hydro_kinetic_dynamo", turbine_pos)
	sys.register_flux_node("hydro_dry", "hydro_kinetic_dynamo", Vector3(80, 0, 80))

	sys.tick_flux_network(2.0)

	var h1: Dictionary = sys.get_flux_node("hydro_1")
	var h_dry: Dictionary = sys.get_flux_node("hydro_dry")
	assert_true(bool(h1["running"]), "Hydro-kinetic dynamo runs in flowing water")
	assert_gt(float(h1["stored_af"]), 40.0, "Hydro-kinetic dynamo generates Arcane Flux from water current")
	assert_false(bool(h_dry["running"]), "Hydro-kinetic dynamo on dry land does not generate")
	assert_approx(float(h_dry["stored_af"]), 0.0, 0.01, "Dry hydro dynamo has 0 AF")


func test_thermodynamic_heat_curve_cooling_and_overheat_throttle() -> void:
	var wfs := _make_water_system()
	var sys := _make_thermo_system(wfs)

	# Two identical induction smelters starting near overheat; one next to flowing water
	wfs.place_water_source(Vector3i(0, 0, 0))
	wfs.step_flow_until_stable(8)
	var wet_pos: Vector3 = wfs.cell_to_world_center(Vector3i(1, 0, 0))

	sys.register_flux_node("smelt_dry", "induction_smelter", Vector3(40, 0, 40), {"stored_af": 4000.0, "heat_c": 118.0})
	sys.register_flux_node("smelt_wet", "induction_smelter", wet_pos, {"stored_af": 4000.0, "heat_c": 118.0})
	sys.queue_machine_job("smelt_dry", "iron_dust", 2)
	sys.queue_machine_job("smelt_wet", "iron_dust", 2)

	sys.tick_flux_network(1.0)
	var dry_node: Dictionary = sys.get_flux_node("smelt_dry")
	assert_true(bool(dry_node["throttled"]), "Machine above 115C auto-throttles safely")
	assert_approx(float(dry_node["efficiency"]), 0.25, 0.01, "Throttled machine drops to 0.25x efficiency")

	# Cool down over several ticks without active jobs; water-adjacent node cools much faster
	dry_node["active_job"] = {}
	var wet_node: Dictionary = sys.get_flux_node("smelt_wet")
	wet_node["active_job"] = {}
	for _i in range(4):
		sys.tick_flux_network(1.0)
	assert_lt(float(wet_node["heat_c"]), float(dry_node["heat_c"]) - 10.0, "Flowing water dissipates machine heat significantly faster")


# ---------------------------------------------------------------------------
# 3. WaterFlowSystem: Finite Spread, Waterfalls, Infinite Sources & Visuals
# ---------------------------------------------------------------------------

func test_water_finite_seven_cell_spread_and_drain() -> void:
	var wfs := _make_water_system()
	var src := Vector3i(0, 0, 0)
	assert_true(wfs.place_water_source(src), "Place single water source")

	wfs.step_flow_until_stable(20)

	assert_eq(wfs.get_water_level(Vector3i(0, 0, 0)), WaterFlowSystem.LEVEL_SOURCE, "Origin is level 8")
	assert_eq(wfs.get_water_level(Vector3i(1, 0, 0)), 7, "Distance 1 is level 7")
	assert_eq(wfs.get_water_level(Vector3i(4, 0, 0)), 4, "Distance 4 is level 4")
	assert_eq(wfs.get_water_level(Vector3i(7, 0, 0)), 1, "Distance 7 is level 1 (exact MAX_FLOW_DISTANCE)")
	assert_eq(wfs.get_water_level(Vector3i(8, 0, 0)), 0, "Distance 8 is dry (never floods infinitely)")
	assert_eq(wfs.get_water_level(Vector3i(0, 0, -7)), 1, "Negative Z spreads 7 cells")
	assert_eq(wfs.get_water_level(Vector3i(0, 0, -8)), 0, "Negative Z stops at distance 8")

	# Flow velocity points downstream (+X along the +X arm)
	var vel: Vector3 = wfs.get_flow_velocity_at_cell(Vector3i(3, 0, 0))
	assert_gt(vel.x, 1.0, "Flow velocity pushes downstream along +X")

	# Removing source drains the entire spread back to 0 (non-stagnant!)
	assert_true(wfs.take_water_bucket(src), "Scoop water source")
	wfs.step_flow_until_stable(24)
	assert_eq(wfs.get_active_cell_count(), 0, "Removing source drains all flowing water cleanly")


func test_water_gravity_waterfall_and_lower_spread() -> void:
	var wfs := _make_water_system()
	# Elevated pedestal at (0, 2, 0) with solid blocks underneath it at (0, 1, 0) and (0, 0, 0),
	# leaving (1, 2, 0) -> (1, 1, 0) -> (1, 0, 0) open air down to default floor y=0.
	wfs.set_solid(Vector3i(0, 0, 0), true)
	wfs.set_solid(Vector3i(0, 1, 0), true)
	# Wall off 3 sides of the pedestal so water flows off +X ledge
	wfs.set_solid(Vector3i(-1, 2, 0), true)
	wfs.set_solid(Vector3i(0, 2, -1), true)
	wfs.set_solid(Vector3i(0, 2, 1), true)

	wfs.place_water_source(Vector3i(0, 2, 0))
	wfs.step_flow_until_stable(20)

	assert_eq(wfs.get_water_level(Vector3i(1, 2, 0)), 7, "Water spills onto ledge cell (1,2,0)")
	assert_true(wfs.is_falling_water(Vector3i(1, 1, 0)), "Water cascades down as falling stream at (1,1,0)")
	assert_eq(wfs.get_water_level(Vector3i(1, 0, 0)), WaterFlowSystem.LEVEL_SOURCE, "Landing cell resets to level 8")
	assert_eq(wfs.get_water_level(Vector3i(2, 0, 0)), 7, "Water spreads anew from waterfall landing")
	assert_eq(wfs.get_water_level(Vector3i(8, 0, 0)), 1, "Lower floor spreads full 7 cells from landing")
	assert_eq(wfs.get_water_level(Vector3i(9, 0, 0)), 0, "Lower floor stops cleanly at 8 cells from landing")


func test_infinite_water_sources_2x2_pool_and_1x3_trough() -> void:
	var wfs := _make_water_system()

	# 1. Classic 2x2 infinite pool
	var pool: Array[Vector3i] = wfs.build_infinite_pool_2x2(Vector3i(0, 0, 0), true)
	for c in pool:
		assert_true(wfs.is_water_source(c), "All 4 cells in 2x2 pool are permanent LEVEL_SOURCE")

	# Scoop one corner with bucket -> next step_flow() immediately regenerates it!
	assert_true(wfs.take_water_bucket(pool[0]), "Scoop corner from 2x2 pool")
	assert_false(wfs.is_water_source(pool[0]), "Corner is temporarily empty right after scoop")
	var step_res: Dictionary = wfs.step_flow()
	assert_true(wfs.is_water_source(pool[0]), "2x2 pool regenerates scooped source on next step_flow")
	assert_eq((step_res["promoted_sources"] as Array).size(), 1, "1 cell promoted back to LEVEL_SOURCE")

	# 2. Classic 1x3 infinite trough
	var trough: Array[Vector3i] = wfs.build_infinite_trough_1x3(Vector3i(10, 0, 0), false, true)
	assert_true(wfs.is_water_source(trough[1]), "Middle cell of 1x3 trough auto-promotes to LEVEL_SOURCE")
	assert_true(wfs.take_water_bucket(trough[1]), "Scoop middle of 1x3 trough")
	wfs.step_flow()
	assert_true(wfs.is_water_source(trough[1]), "1x3 trough regenerates middle source infinitely")


func test_dawnlight_aqueduct_and_3d_water_visuals() -> void:
	var wfs := _make_water_system()
	var info: Dictionary = wfs.build_dawnlight_town_aqueduct(Vector3i(8, 0, -6))
	assert_gt(int(info["active_cells"]), 10, "Dawnlight aqueduct + fountain populated active water cells")
	assert_ge_int(int(info["source_count"]), 5, "Dawnlight aqueduct has spout + 4 infinite fountain sources")

	var parent := Node3D.new()
	track_child(parent)
	var vis: Node3D = wfs.build_water_channel_visuals(parent)
	assert_not_null(vis, "build_water_channel_visuals returns valid Node3D")
	assert_eq(vis.get_child_count(), wfs.get_active_cell_count(), "Visual mesh count matches active water cells")


# ---------------------------------------------------------------------------
# 4. GuildSystem & Cross-System Serialization
# ---------------------------------------------------------------------------

func test_guild_ranks_bounties_and_serialization() -> void:
	var gs := _make_guild_system()
	gs.register_member("Kaelen")
	assert_eq(gs.get_rank(), "F", "New member starts at F-Rank")
	assert_approx(gs.get_shop_discount(), 0.0, 0.001, "F-Rank discount is 0%")

	# Accept F-Rank aqueduct bounty and reject locked S-Rank bounty
	var locked_res: Dictionary = gs.accept_bounty("bounty_sovereign_of_cinders")
	assert_false(bool(locked_res["ok"]), "F-Rank cannot accept S-Rank boss bounty")
	assert_eq(locked_res["reason"], "rank_too_low", "Rejection reason is rank_too_low")

	var acc: Dictionary = gs.accept_bounty("bounty_dawnlight_aqueduct")
	assert_true(bool(acc["ok"]), "Accept Dawnlight aqueduct bounty")
	gs.record_progress("bounty_dawnlight_aqueduct", 1)
	var early_claim: Dictionary = gs.claim_reward("bounty_dawnlight_aqueduct")
	assert_false(bool(early_claim["ok"]), "Cannot claim incomplete bounty")

	gs.record_event_progress("water_source_placed", 1)
	var claim: Dictionary = gs.claim_reward("bounty_dawnlight_aqueduct")
	assert_true(bool(claim["ok"]), "Claim completed aqueduct bounty")
	assert_eq(int(claim["gp_awarded"]), 60, "Awarded 60 GP")

	# Promote through all ranks F -> E -> D -> C -> B -> A -> S
	gs.add_guild_points(40) # 100 GP -> E
	assert_eq(gs.get_rank(), "E", "100 GP promotes to E-Rank")
	assert_approx(gs.get_shop_discount(), 0.05, 0.001, "E-Rank discount is 5%")

	gs.add_guild_points(3900) # 4000 GP -> S
	assert_eq(gs.get_rank(), "S", "4000 GP promotes to S-Rank")
	assert_eq(gs.get_crest_title(), "S-Rank Ascendant", "S-Rank crest title matches")
	assert_approx(gs.get_shop_discount(), 0.30, 0.001, "S-Rank discount is 30%")

	# NPC briefings mention Guildmaster Voss and Receptionist
	assert_contains(gs.get_npc_briefing(GuildSystem.GUILDMASTER_NPC_ID), "Guildmaster Voss", "Guildmaster Voss briefing")
	assert_contains(gs.get_npc_briefing(GuildSystem.RECEPTIONIST_NPC_ID), "S-Rank Ascendant", "Receptionist briefing")

	# Serialization round-trip
	var saved: Dictionary = gs.to_dict()
	var gs2 := _make_guild_system()
	gs2.from_dict(saved)
	assert_eq(gs2.get_rank(), "S", "Restored GuildSystem preserves S-Rank")
	assert_eq(gs2.get_guild_points(), 4000, "Restored GuildSystem preserves GP")
	assert_contains(gs2.get_completed_bounty_ids(), "bounty_dawnlight_aqueduct", "Restored GuildSystem preserves completed bounties")


func test_magmatic_dynamo_glacial_precipitator_and_pyro_regulator() -> void:
	var sys := _make_thermo_system()
	sys.register_flux_node("mag_1", "magmatic_dynamo", Vector3(0, 0, 0), {"fuel": 50.0})
	sys.register_flux_node("glac_1", "glacial_precipitator", Vector3(20, 0, 0), {"water_mb": 1500.0})
	sys.register_flux_node("pyro_1", "pyro_regulator", Vector3(-20, 0, 0))
	sys.connect_fluxduct("mag_1", "glac_1", 200.0)
	sys.connect_fluxduct("mag_1", "pyro_1", 200.0)
	sys.queue_machine_job("glac_1", "water", 2)

	for _i in range(12):
		sys.tick_flux_network(1.0)

	var glac: Dictionary = sys.get_flux_node("glac_1")
	assert_ge_int(int((glac["output_inventory"] as Dictionary).get("ice_block", 0)), 2, "Glacial precipitator produces ice blocks")

	var base_temp: float = sys.get_ambient_temperature_c(Vector3(80, 0, 80), "dawnlight_town", 0.25, false)
	var at_mag: float = sys.get_ambient_temperature_c(Vector3(0, 0, 0), "dawnlight_town", 0.25, false)
	var at_glac: float = sys.get_ambient_temperature_c(Vector3(20, 0, 0), "dawnlight_town", 0.25, false)
	var at_pyro: float = sys.get_ambient_temperature_c(Vector3(-20, 0, 0), "dawnlight_town", 0.25, false)
	assert_gt(at_mag, base_temp + 20.0, "Running magmatic_dynamo emits +22C heat")
	assert_lt(at_glac, base_temp - 20.0, "Running glacial_precipitator emits -24C cooling aura")
	assert_gt(at_pyro, base_temp + 22.0, "Running pyro_regulator emits +26C industrial heating")

	# Serialization round-trip for ThermodynamicsAndFluxSystem
	var saved: Dictionary = sys.to_dict()
	var sys2 := _make_thermo_system()
	sys2.from_dict(saved)
	assert_false(sys2.get_flux_node("mag_1").is_empty(), "Restored ThermodynamicsAndFluxSystem preserves magmatic dynamo")
	assert_false(sys2.get_flux_node("glac_1").is_empty(), "Restored ThermodynamicsAndFluxSystem preserves glacial precipitator")


func test_thermal_and_water_crafting_recipes_present() -> void:
	var f: FileAccess = FileAccess.open("res://data/jobs_and_crafting_catalog.json", FileAccess.READ)
	assert_not_null(f, "jobs_and_crafting_catalog.json opens cleanly")
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	assert_true(parsed is Dictionary, "Catalog JSON parses as Dictionary")
	var recipes: Array = (parsed as Dictionary).get("recipes", [])
	var recipe_ids: Dictionary = {}
	for r_var in recipes:
		if r_var is Dictionary:
			recipe_ids[String((r_var as Dictionary).get("id", ""))] = true
	var required: Array[String] = [
		"steam_dynamo",
		"hydro_kinetic_dynamo",
		"fluxduct",
		"thermal_energy_cell",
		"pulverizer",
		"arcane_air_conditioner",
		"water_bucket",
	]
	for rid in required:
		assert_true(recipe_ids.has(rid), "Catalog contains recipe: " + rid)


func assert_ge_int(actual: int, minimum: int, msg: String = "") -> bool:
	return assert_true(actual >= minimum, "%s (expected >= %d, got %d)" % [msg, minimum, actual])
