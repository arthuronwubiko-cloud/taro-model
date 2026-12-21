extends TarosTestSuite

## Comprehensive automated tests for CreateKineticsSystem:
##   1. Water Wheel & Large Water Wheel coupled to live WaterFlowSystem flow velocity
##   2. Hand Crank manual rotation & Windmill Bearing sail scaling (8..64 sails -> 512..2048 SU @ 8..16 RPM)
##   3. Steam Engine coupled to boiler water + ThermodynamicsAndFluxSystem heat tiers (4096..16384 SU @ 64 RPM)
##   4. Cogwheel 2:1 speed step-up & 1:2 step-down gear ratios, Gearbox reversal, Clutch engage/disengage, Mechanical Belt item transport
##   5. Exact SU capacity vs consumption & OVERSTRESSED halt + recovery
##   6. Mechanical Press sheet stamping (iron/brass/gold/copper)
##   7. Mechanical Mixer + Basin heated brass alloy, culinary dough/syrup, and Perfume Essence distillation
##   8. Crushing Wheels 2x crushed ore + bonus nugget & wheat -> flour, Mechanical Saw & Mechanical Harvester
##   9. 3D Animated Steampunk Mill Visuals (headless-safe, zero null meshes, live RPM rotation)
##  10. Dawnlight Town Aqueduct preset & 10 Steampunk crafting recipes in jobs_and_crafting_catalog.json

const JobCraftingScript := preload("res://scripts/systems/job_crafting_system.gd")


func suite_name() -> String:
	return "create_steampunk_kinetics"


func _make_water_system() -> WaterFlowSystem:
	var wfs := WaterFlowSystem.new()
	wfs.auto_simulate = false
	track_child(wfs)
	return wfs


func _make_thermo_system(wfs: WaterFlowSystem = null) -> ThermodynamicsAndFluxSystem:
	var thermo := ThermodynamicsAndFluxSystem.new()
	if wfs != null:
		thermo.set_water_flow_system(wfs)
	track_child(thermo)
	return thermo


func _make_kinetics(wfs: WaterFlowSystem = null, thermo: ThermodynamicsAndFluxSystem = null) -> CreateKineticsSystem:
	var ks := CreateKineticsSystem.new()
	ks.auto_simulate = false
	if wfs != null:
		ks.set_water_flow_system(wfs)
	if thermo != null:
		ks.set_thermodynamics_system(thermo)
	track_child(ks)
	return ks


# ---------------------------------------------------------------------------
# 1. Water Wheel & Large Water Wheel Coupled to WaterFlowSystem
# ---------------------------------------------------------------------------

func test_water_wheels_coupled_to_water_flow_system() -> void:
	var wfs := _make_water_system()
	var ks := _make_kinetics(wfs)

	# Build a flowing channel from (0,0,0) toward +X
	wfs.place_water_source(Vector3i(0, 0, 0))
	wfs.step_flow_until_stable(10)

	var flowing_pos: Vector3 = wfs.cell_to_world_center(Vector3i(2, 0, 0)) + Vector3(0.0, 0.5, 0.0)
	var dry_pos := Vector3(80.0, 0.5, 80.0)
	assert_gt(wfs.get_flow_speed_at(flowing_pos), 0.1, "WaterFlowSystem has positive flow velocity in channel")

	ks.register_kinetic_node("ww_wet", "water_wheel", flowing_pos)
	ks.register_kinetic_node("ww_dry", "water_wheel", dry_pos)
	ks.register_kinetic_node("lww_wet", "large_water_wheel", flowing_pos + Vector3(2.0, 0.0, 0.0))

	var ww_wet: Dictionary = ks.get_kinetic_node("ww_wet")
	var ww_dry: Dictionary = ks.get_kinetic_node("ww_dry")
	var lww_wet: Dictionary = ks.get_kinetic_node("lww_wet")

	assert_true(bool(ww_wet["running"]), "Water wheel runs in flowing water")
	assert_approx(float(ww_wet["capacity_su"]), 256.0, 0.01, "Water wheel produces 256 SU")
	assert_approx(float(ww_wet["rpm"]), 8.0, 0.01, "Water wheel spins at 8 RPM")

	assert_false(bool(ww_dry["running"]), "Dry water wheel does not run")
	assert_approx(float(ww_dry["capacity_su"]), 0.0, 0.01, "Dry water wheel produces 0 SU")
	assert_approx(float(ww_dry["rpm"]), 0.0, 0.01, "Dry water wheel has 0 RPM")

	assert_true(bool(lww_wet["running"]), "Large water wheel runs in flowing water")
	assert_approx(float(lww_wet["capacity_su"]), 512.0, 0.01, "Large water wheel produces 512 SU")
	assert_approx(float(lww_wet["rpm"]), 4.0, 0.01, "Large water wheel spins at 4 RPM")


# ---------------------------------------------------------------------------
# 2. Hand Crank & Windmill Bearing Sail Scaling (8..64 Sails)
# ---------------------------------------------------------------------------

func test_hand_crank_and_windmill_sail_scaling() -> void:
	var ks := _make_kinetics()

	# Hand crank: idle until manually turned, then 256 SU @ 32 RPM
	ks.register_kinetic_node("crank_1", "hand_crank", Vector3.ZERO)
	assert_approx(float(ks.get_kinetic_node("crank_1")["capacity_su"]), 0.0, 0.01, "Idle hand crank has 0 SU")
	assert_true(ks.turn_hand_crank("crank_1", 1.5), "Manual hand crank turn succeeds")
	assert_approx(float(ks.get_kinetic_node("crank_1")["capacity_su"]), 256.0, 0.01, "Active hand crank gives 256 SU")
	assert_approx(float(ks.get_kinetic_node("crank_1")["rpm"]), 32.0, 0.01, "Active hand crank spins at 32 RPM")

	# Windmill bearing: <8 sails -> 0; 8 sails -> 512 SU @ 8 RPM; 64 sails -> 2048 SU @ 16 RPM
	ks.register_kinetic_node("wind_1", "windmill_bearing", Vector3(10.0, 6.0, 0.0), {"sails": 4})
	assert_approx(float(ks.get_kinetic_node("wind_1")["capacity_su"]), 0.0, 0.01, "Windmill with <8 sails produces 0 SU")

	ks.set_windmill_sails("wind_1", 8)
	assert_approx(float(ks.get_kinetic_node("wind_1")["capacity_su"]), 512.0, 0.01, "Windmill with 8 sails produces 512 SU")
	assert_approx(float(ks.get_kinetic_node("wind_1")["rpm"]), 8.0, 0.01, "Windmill with 8 sails spins at 8 RPM")

	ks.set_windmill_sails("wind_1", 36)
	var mid_wind: Dictionary = ks.get_kinetic_node("wind_1")
	assert_approx(float(mid_wind["capacity_su"]), 1280.0, 0.1, "Windmill with 36 sails scales linearly to 1280 SU")
	assert_approx(float(mid_wind["rpm"]), 12.0, 0.1, "Windmill with 36 sails scales linearly to 12 RPM")

	ks.set_windmill_sails("wind_1", 64)
	var max_wind: Dictionary = ks.get_kinetic_node("wind_1")
	assert_approx(float(max_wind["capacity_su"]), 2048.0, 0.01, "Windmill with 64 sails produces 2048 SU")
	assert_approx(float(max_wind["rpm"]), 16.0, 0.01, "Windmill with 64 sails spins at 16 RPM")


# ---------------------------------------------------------------------------
# 3. Steam Engine Coupled to Boiler Water + ThermodynamicsAndFluxSystem Heat
# ---------------------------------------------------------------------------

func test_steam_engine_heat_and_water_coupling() -> void:
	var wfs := _make_water_system()
	var thermo := _make_thermo_system(wfs)
	var ks := _make_kinetics(wfs, thermo)

	var boiler_pos := Vector3(20.0, 0.0, 20.0)
	ks.register_kinetic_node("steam_1", "steam_engine", boiler_pos, {"water_mb": 0.0})

	# No water and no heat -> 0 SU
	assert_approx(float(ks.get_kinetic_node("steam_1")["capacity_su"]), 0.0, 0.01, "Dry unheated steam engine produces 0 SU")

	# Add boiler water, still no heat -> 0 SU
	ks.set_steam_engine_water("steam_1", 4000.0)
	assert_approx(float(ks.get_kinetic_node("steam_1")["capacity_su"]), 0.0, 0.01, "Unheated steam engine produces 0 SU")

	# Campfire heat via ThermodynamicsAndFluxSystem -> 4,096 SU @ 64 RPM
	thermo.register_thermal_emitter("boiler_camp", "campfire", boiler_pos)
	ks.evaluate_network()
	var st_camp: Dictionary = ks.get_kinetic_node("steam_1")
	assert_approx(float(st_camp["capacity_su"]), 4096.0, 0.01, "Campfire-heated steam engine produces 4,096 SU")
	assert_approx(float(st_camp["rpm"]), 64.0, 0.01, "Steam engine spins at 64 RPM")

	# Lava / Forge heat -> 8,192 SU @ 64 RPM
	thermo.register_thermal_emitter("boiler_forge", "forge", boiler_pos)
	ks.evaluate_network()
	assert_approx(float(ks.get_kinetic_node("steam_1")["capacity_su"]), 8192.0, 0.01, "Forge-heated steam engine produces 8,192 SU")

	# Superheated Pyro Regulator / Magmatic heat -> 16,384 SU @ 64 RPM
	thermo.register_thermal_emitter("boiler_pyro", "pyro_regulator", boiler_pos)
	ks.evaluate_network()
	var st_super: Dictionary = ks.get_kinetic_node("steam_1")
	assert_approx(float(st_super["capacity_su"]), 16384.0, 0.01, "Superheated steam engine produces 16,384 SU")
	assert_approx(float(st_super["rpm"]), 64.0, 0.01, "Superheated steam engine maintains 64 RPM")


# ---------------------------------------------------------------------------
# 4. Cogwheel 2:1 Step-Up, 1:2 Step-Down, Gearbox, Clutch & Belt Conveyor
# ---------------------------------------------------------------------------

func test_cogwheel_gear_ratios_gearbox_clutch_and_belt() -> void:
	var ks := _make_kinetics()

	# Windmill (16 RPM @ 64 sails) -> coaxial Large Cog -> mesh Small Cog (2:1 = -32 RPM)
	# -> coaxial Large Cog 2 -> mesh Small Cog 2 (2:1 = +64 RPM) -> mesh Large Cog 3 (1:2 = -32 RPM)
	ks.register_kinetic_node("gen", "windmill_bearing", Vector3.ZERO, {"sails": 64})
	ks.register_kinetic_node("lcog_1", "large_cogwheel", Vector3(1, 0, 0))
	ks.register_kinetic_node("scog_1", "cogwheel", Vector3(2, 0, 0))
	ks.register_kinetic_node("lcog_2", "large_cogwheel", Vector3(3, 0, 0))
	ks.register_kinetic_node("scog_2", "cogwheel", Vector3(4, 0, 0))
	ks.register_kinetic_node("lcog_3", "large_cogwheel", Vector3(5, 0, 0))
	ks.register_kinetic_node("gbox", "gearbox", Vector3(6, 0, 0))
	ks.register_kinetic_node("clutch_1", "clutch", Vector3(7, 0, 0), {"engaged": true})
	ks.register_kinetic_node("belt_1", "mechanical_belt", Vector3(8, 0, 0), {"belt_length_m": 2.0})

	ks.connect_nodes("gen", "lcog_1", "coaxial")
	ks.connect_nodes("lcog_1", "scog_1", "mesh")
	ks.connect_nodes("scog_1", "lcog_2", "coaxial")
	ks.connect_nodes("lcog_2", "scog_2", "mesh")
	ks.connect_nodes("scog_2", "lcog_3", "mesh")
	ks.connect_nodes("lcog_3", "gbox", "coaxial")
	ks.connect_nodes("gbox", "clutch_1", "coaxial")
	ks.connect_nodes("clutch_1", "belt_1", "belt")

	assert_approx(float(ks.get_kinetic_node("lcog_1")["rpm"]), 16.0, 0.01, "Coaxial large cog matches 16 RPM")
	assert_approx(float(ks.get_kinetic_node("scog_1")["rpm"]), -32.0, 0.01, "Large->Small mesh steps up 2:1 to -32 RPM")
	assert_approx(float(ks.get_kinetic_node("scog_2")["rpm"]), 64.0, 0.01, "Chained 2:1 step-up reaches +64 RPM")
	assert_approx(float(ks.get_kinetic_node("lcog_3")["rpm"]), -32.0, 0.01, "Small->Large mesh steps down 1:2 to -32 RPM")
	assert_approx(float(ks.get_kinetic_node("gbox")["rpm"]), 32.0, 0.01, "Gearbox reverses rotation direction to +32 RPM")
	assert_approx(float(ks.get_kinetic_node("belt_1")["rpm"]), 32.0, 0.01, "Engaged clutch transmits 32 RPM to mechanical belt")

	# Mechanical belt transports items while spinning
	assert_true(ks.add_belt_item("belt_1", "iron_ingot", 3), "Add 3 iron_ingot onto mechanical belt")
	ks.tick_kinetics(1.5)
	var belt_out: Dictionary = ks.get_kinetic_node("belt_1")["output_inventory"]
	assert_eq(int(belt_out.get("iron_ingot", 0)), 3, "Mechanical belt delivered 3 iron_ingot at 32 RPM")

	# Disengaging clutch halts downstream belt cleanly
	ks.set_clutch_engaged("clutch_1", false)
	assert_approx(float(ks.get_kinetic_node("belt_1")["rpm"]), 0.0, 0.01, "Disengaged clutch drops downstream belt to 0 RPM")
	assert_false(bool(ks.get_kinetic_node("belt_1")["running"]), "Downstream belt stops running when clutch disengaged")


# ---------------------------------------------------------------------------
# 5. Overstress Physics: Capacity vs Consumption, Halt & Recovery
# ---------------------------------------------------------------------------

func test_overstress_halt_and_recovery() -> void:
	var wfs := _make_water_system()
	var ks := _make_kinetics(wfs)

	wfs.place_water_source(Vector3i(0, 0, 0))
	wfs.step_flow_until_stable(10)
	var flow_pos: Vector3 = wfs.cell_to_world_center(Vector3i(2, 0, 0)) + Vector3(0.0, 0.5, 0.0)

	# 1 Water Wheel = 256 SU @ 8 RPM.
	# Step up 2:1 -> 16 RPM -> 2:1 -> 32 RPM -> Mechanical Press (8 SU/RPM * 32 RPM = 256 SU) -> EXACTLY 100% (OK!)
	# Step up one more 2:1 -> 64 RPM -> Mechanical Press (8 SU/RPM * 64 RPM = 512 SU > 256 SU) -> OVERSTRESSED!
	ks.register_kinetic_node("ww_1", "water_wheel", flow_pos)
	ks.register_kinetic_node("lc_1", "large_cogwheel", Vector3(1, 0, 0))
	ks.register_kinetic_node("sc_1", "cogwheel", Vector3(2, 0, 0))
	ks.register_kinetic_node("lc_2", "large_cogwheel", Vector3(3, 0, 0))
	ks.register_kinetic_node("sc_2", "cogwheel", Vector3(4, 0, 0))
	ks.register_kinetic_node("lc_3", "large_cogwheel", Vector3(5, 0, 0))
	ks.register_kinetic_node("sc_3", "cogwheel", Vector3(6, 0, 0))
	ks.register_kinetic_node("press_1", "mechanical_press", Vector3(7, 0, 0))

	ks.connect_nodes("ww_1", "lc_1", "coaxial")
	ks.connect_nodes("lc_1", "sc_1", "mesh")
	ks.connect_nodes("sc_1", "lc_2", "coaxial")
	ks.connect_nodes("lc_2", "sc_2", "mesh")
	ks.connect_nodes("sc_2", "lc_3", "coaxial")
	ks.connect_nodes("lc_3", "sc_3", "mesh")
	ks.connect_nodes("sc_3", "press_1", "coaxial")

	var overstressed_events: Array = []
	var recovered_events: Array = []
	ks.network_overstressed.connect(func(nid: String, cap: float, cons: float): overstressed_events.append([nid, cap, cons]))
	ks.network_recovered.connect(func(nid: String, cap: float, cons: float): recovered_events.append([nid, cap, cons]))

	var summary: Dictionary = ks.evaluate_network()
	assert_approx(float(summary["total_capacity_su"]), 256.0, 0.01, "Single water wheel capacity is 256 SU")
	assert_approx(float(summary["total_consumed_su"]), 512.0, 0.01, "Mechanical press at 64 RPM demands 512 SU")
	assert_approx(float(summary["stress_utilization_pct"]), 200.0, 0.1, "Stress utilization is 200%")
	assert_true(bool(summary["is_overstressed"]), "Network is OVERSTRESSED when consumed > capacity")
	assert_true(ks.is_overstressed, "System is_overstressed flag is true")
	assert_approx(float(ks.get_kinetic_node("press_1")["rpm"]), 0.0, 0.01, "Overstressed press halts cleanly to 0 RPM")
	assert_false(bool(ks.get_kinetic_node("press_1")["running"]), "Overstressed press is not running")

	# Queueing a job on an overstressed press must NOT complete
	ks.queue_machine_job("press_1", "iron_ingot", 1)
	ks.tick_kinetics(5.0)
	assert_eq(int((ks.get_kinetic_node("press_1")["output_inventory"] as Dictionary).get("iron_sheet", 0)), 0, "Halted press does not stamp while overstressed")

	# Add a second Water Wheel (+256 SU -> 512 SU total) to recover the network!
	ks.register_kinetic_node("ww_2", "water_wheel", flow_pos + Vector3(2.0, 0.0, 0.0))
	ks.connect_nodes("ww_2", "ww_1", "coaxial")

	var recovered: Dictionary = ks.get_network_summary()
	assert_approx(float(recovered["total_capacity_su"]), 512.0, 0.01, "Two water wheels supply 512 SU")
	assert_false(bool(recovered["is_overstressed"]), "Network recovers from overstress once capacity >= consumption")
	assert_approx(absf(float(ks.get_kinetic_node("press_1")["rpm"])), 64.0, 0.01, "Recovered press resumes spinning at 64 RPM")
	assert_eq(recovered_events.size(), 1, "network_recovered signal emitted on recovery")

	# Now the queued iron_ingot stamps into iron_sheet!
	ks.tick_kinetics(1.0)
	assert_eq(int((ks.get_kinetic_node("press_1")["output_inventory"] as Dictionary).get("iron_sheet", 0)), 1, "Recovered press completes iron_sheet stamping")


# ---------------------------------------------------------------------------
# 6. Mechanical Press, Mixer (Brass + Perfume Essence), Crushing Wheels, Saw & Harvester
# ---------------------------------------------------------------------------

func test_mechanical_press_mixer_crushing_saw_and_harvester() -> void:
	var wfs := _make_water_system()
	var thermo := _make_thermo_system(wfs)
	var ks := _make_kinetics(wfs, thermo)

	# Power with a Steam Engine (4,096 SU @ 64 RPM) so all 5 processors run comfortably
	var origin := Vector3(0.0, 0.0, 0.0)
	thermo.register_thermal_emitter("mill_camp", "campfire", origin)
	ks.register_kinetic_node("engine", "steam_engine", origin, {"water_mb": 5000.0})
	ks.register_kinetic_node("press", "mechanical_press", Vector3(2, 0, 0))
	ks.register_kinetic_node("mixer", "mechanical_mixer", Vector3(4, 0, 0), {"has_basin": true})
	ks.register_kinetic_node("crusher", "crushing_wheels", Vector3(6, 0, 0), {"paired": true})
	ks.register_kinetic_node("saw", "mechanical_saw", Vector3(8, 0, 0))
	ks.register_kinetic_node("harvester", "mechanical_harvester", Vector3(10, 0, 0), {"harvest_radius": 5.0})

	ks.connect_nodes("engine", "press", "coaxial")
	ks.connect_nodes("press", "mixer", "coaxial")
	ks.connect_nodes("mixer", "crusher", "coaxial")
	ks.connect_nodes("crusher", "saw", "coaxial")
	ks.connect_nodes("saw", "harvester", "coaxial")

	# Verify total SU draw: (8 + 4 + 8 + 4 + 2) * 64 = 26 * 64 = 1664 SU <= 4096 SU
	var net: Dictionary = ks.evaluate_network()
	assert_approx(float(net["total_consumed_su"]), 1664.0, 0.1, "5 processors at 64 RPM draw exact 1664 SU")
	assert_false(bool(net["is_overstressed"]), "Steam engine easily powers all 5 mechanical processors")

	# 1. Mechanical Press: stamp iron, brass, gold, copper sheets
	ks.queue_machine_job("press", "iron_ingot", 1)
	ks.queue_machine_job("press", "brass_ingot", 1)
	ks.queue_machine_job("press", "gold_ingot", 1)
	ks.queue_machine_job("press", "copper_ingot", 1)

	# 2. Mechanical Mixer: heated brass_ingot + HarvestCraft dough + Perfume Essence
	ks.queue_machine_job("mixer", "brass_ingot", 1)
	ks.queue_machine_job("mixer", "artisan_dough", 1)
	ks.queue_machine_job("mixer", "velvet_rose_essence", 1)

	# 3. Crushing Wheels: raw_iron_ore -> 2x crushed_iron_ore + 1x iron_nugget, wheat -> 2x flour
	ks.queue_machine_job("crusher", "raw_iron_ore", 2)
	ks.queue_machine_job("crusher", "wheat", 1)

	# 4. Mechanical Saw: oak_log -> 4x oak_planks, oak_planks -> 2x shaft
	ks.queue_machine_job("saw", "oak_log", 1)
	ks.queue_machine_job("saw", "oak_planks", 1)

	# 5. Mechanical Harvester: register mature & immature crops along farm lane
	ks.register_farm_crop("crop_1", Vector3(11, 0, 0), "wheat", true)
	ks.register_farm_crop("crop_2", Vector3(12, 0, 1), "berries", true)
	ks.register_farm_crop("crop_young", Vector3(11, 0, -1), "wheat", false)

	# Simulate 4 seconds at 64 RPM (256 work units per machine)
	for _i in range(4):
		ks.tick_kinetics(1.0)

	var press_inv: Dictionary = ks.get_kinetic_node("press")["output_inventory"]
	assert_eq(int(press_inv.get("iron_sheet", 0)), 1, "Mechanical Press stamped iron_sheet")
	assert_eq(int(press_inv.get("brass_sheet", 0)), 1, "Mechanical Press stamped brass_sheet")
	assert_eq(int(press_inv.get("gold_sheet", 0)), 1, "Mechanical Press stamped gold_sheet")
	assert_eq(int(press_inv.get("copper_sheet", 0)), 1, "Mechanical Press stamped copper_sheet")

	var mixer_inv: Dictionary = ks.get_kinetic_node("mixer")["output_inventory"]
	assert_eq(int(mixer_inv.get("brass_ingot", 0)), 2, "Mechanical Mixer blended heated copper+zinc into 2x brass_ingot")
	assert_eq(int(mixer_inv.get("artisan_dough", 0)), 2, "Mechanical Mixer blended HarvestCraft artisan_dough")
	assert_eq(int(mixer_inv.get("velvet_rose_essence", 0)), 1, "Mechanical Mixer distilled velvet_rose_essence perfume")

	var crush_inv: Dictionary = ks.get_kinetic_node("crusher")["output_inventory"]
	assert_eq(int(crush_inv.get("crushed_iron_ore", 0)), 4, "Crushing Wheels produced 2x crushed_iron_ore per raw ore (4 total)")
	assert_eq(int(crush_inv.get("iron_nugget", 0)), 2, "Crushing Wheels produced bonus iron_nugget per raw ore")
	assert_eq(int(crush_inv.get("flour", 0)), 2, "Crushing Wheels ground wheat into 2x flour")

	var saw_inv: Dictionary = ks.get_kinetic_node("saw")["output_inventory"]
	assert_eq(int(saw_inv.get("oak_planks", 0)), 4, "Mechanical Saw cut oak_log into 4x oak_planks")
	assert_eq(int(saw_inv.get("shaft", 0)), 2, "Mechanical Saw cut oak_planks into 2x shaft")

	var harv_inv: Dictionary = ks.get_kinetic_node("harvester")["output_inventory"]
	assert_eq(int(harv_inv.get("wheat", 0)), 1, "Mechanical Harvester harvested mature wheat")
	assert_eq(int(harv_inv.get("berries", 0)), 1, "Mechanical Harvester harvested mature berries")


# ---------------------------------------------------------------------------
# 7. 3D Animated Steampunk Mill Visuals & Dawnlight Town Aqueduct Preset
# ---------------------------------------------------------------------------

func test_dawnlight_town_mill_and_3d_visual_rotation() -> void:
	var wfs := _make_water_system()
	wfs.build_dawnlight_town_aqueduct(Vector3i(8, 0, -6))
	var ks := _make_kinetics(wfs)

	var summary: Dictionary = ks.setup_dawnlight_town_mill(Vector3i(8, 0, -6))
	assert_approx(float(summary["total_capacity_su"]), 256.0, 0.01, "Dawnlight Town water wheel generates 256 SU")
	assert_approx(float(summary["total_consumed_su"]), 128.0, 0.01, "Step-up 16 RPM mechanical press draws 128 SU (50% utilization)")
	assert_false(bool(summary["is_overstressed"]), "Dawnlight Town mill runs smoothly without overstress")
	assert_approx(float(ks.get_kinetic_node("town_water_wheel")["rpm"]), 8.0, 0.01, "Town water wheel spins at 8 RPM")
	assert_approx(float(ks.get_kinetic_node("town_small_cog")["rpm"]), -16.0, 0.01, "Town small cog steps up 2:1 to -16 RPM")

	var host := Node3D.new()
	track_child(host)
	var mill_root: Node3D = ks.build_steampunk_mill_visuals(host)
	assert_not_null(mill_root, "build_steampunk_mill_visuals returns valid Node3D")
	assert_gt(mill_root.get_child_count(), 4, "Steampunk mill creates water wheel, cogwheels, boiler, flywheel & press")

	# Verify zero null meshes across all MeshInstance3D descendants
	var mesh_count: int = 0
	var stack: Array[Node] = [mill_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			mesh_count += 1
			assert_not_null((cur as MeshInstance3D).mesh, "MeshInstance3D %s has non-null mesh" % cur.name)
		for ch in cur.get_children():
			stack.append(ch)
	assert_gt(mesh_count, 20, "Steampunk mill has >20 procedural steampunk meshes")

	# Step 1.0 second of animation and confirm wheels/gears rotate at exact live RPM
	ks.update_visuals(1.0)
	var wheel_angle: float = ks.get_visual_angle_rad("water_wheel")
	var small_cog_angle: float = ks.get_visual_angle_rad("small_cog")
	assert_approx(wheel_angle, (8.0 / 60.0) * TAU, 0.001, "Water wheel rotates at live 8 RPM")
	assert_approx(small_cog_angle, (-16.0 / 60.0) * TAU, 0.001, "Small cog rotates at live -16 RPM (2x opposite)")


# ---------------------------------------------------------------------------
# 8. Crafting Catalog: 10 Steampunk Kinetic Recipes
# ---------------------------------------------------------------------------

func test_steampunk_kinetic_recipes_in_crafting_catalog() -> void:
	var jcs: Node = track_node(JobCraftingScript.new())
	jcs.ensure_catalog_loaded()

	var expected_ids: Array[String] = [
		"water_wheel",
		"large_water_wheel",
		"windmill_bearing",
		"steam_engine",
		"cogwheel",
		"large_cogwheel",
		"mechanical_belt",
		"mechanical_press",
		"mechanical_mixer",
		"crushing_wheels",
	]
	var all_recipes: Array = jcs.get_recipes("all")
	var by_id: Dictionary = {}
	for r in all_recipes:
		var rd: Dictionary = r
		by_id[String(rd.get("id", ""))] = rd

	for rid in expected_ids:
		assert_true(by_id.has(rid), "Crafting catalog includes steampunk recipe: %s" % rid)
		if by_id.has(rid):
			var rd: Dictionary = by_id[rid]
			assert_eq(int(rd.get("required_level", 1)), 1, "Steampunk recipe %s is unlocked at Lv 1" % rid)
