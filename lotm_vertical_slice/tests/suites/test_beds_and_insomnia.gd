extends TarosTestSuite

## Tests for Beds, Sleeping, Minecraft-Exact 1200s Day/Night Cycle,
## and Exact Insomnia Mob-Spawn Escalation Formula (+0.5 every 3 days without sleep).

const SleepSysScript := preload("res://scripts/systems/sleep_and_insomnia_system.gd")
const WorldManagerScript := preload("res://scripts/world/world_manager.gd")


func suite_name() -> String:
	return "beds_and_insomnia"


func test_exact_minecraft_day_cycle_and_phase_durations() -> void:
	assert_approx(SleepSysScript.DAY_CYCLE_DURATION_SEC, 1200.0, 0.001, "DAY_CYCLE_DURATION_SEC must be 1200.0s (20 min)")
	assert_approx(WorldManagerScript.DAY_CYCLE_DURATION_SEC, 1200.0, 0.001, "WorldManager.DAY_CYCLE_DURATION_SEC must be 1200.0s")
	assert_approx(WorldManagerScript.DAY_CYCLE_SECONDS, 1200.0, 0.001, "WorldManager.DAY_CYCLE_SECONDS alias must be 1200.0s")
	assert_approx(SleepSysScript.DAYTIME_DURATION_SEC, 600.0, 0.001, "Daytime must be 600.0s (10 min)")
	assert_approx(SleepSysScript.DUSK_DURATION_SEC, 90.0, 0.001, "Dusk/Sunset must be 90.0s (1.5 min)")
	assert_approx(SleepSysScript.NIGHT_DURATION_SEC, 420.0, 0.001, "Night must be 420.0s (7 min)")
	assert_approx(SleepSysScript.DAWN_DURATION_SEC, 90.0, 0.001, "Dawn/Sunrise must be 90.0s (1.5 min)")
	var sum_phases: float = (
		SleepSysScript.DAYTIME_DURATION_SEC
		+ SleepSysScript.DUSK_DURATION_SEC
		+ SleepSysScript.NIGHT_DURATION_SEC
		+ SleepSysScript.DAWN_DURATION_SEC
	)
	assert_approx(sum_phases, 1200.0, 0.001, "Phase durations must sum exactly to 1200.0s")
	assert_eq(SleepSysScript.MINECRAFT_TICKS_PER_DAY, 24000, "Cycle must map to 24,000 ticks")

	# Verify phase boundaries relative to DAWN_TIME_SEC (06:00 = 300.0s)
	assert_eq(SleepSysScript.get_day_phase(300.0), "day", "06:00 starts day phase")
	assert_eq(SleepSysScript.get_day_phase(899.0), "day", "End of 600s daytime is still day")
	assert_eq(SleepSysScript.get_day_phase(900.0), "dusk", "Start of 90s dusk")
	assert_eq(SleepSysScript.get_day_phase(989.0), "dusk", "End of 90s dusk")
	assert_eq(SleepSysScript.get_day_phase(990.0), "night", "Start of 420s night")
	assert_eq(SleepSysScript.get_day_phase(1409.0), "night", "End of 420s night (wrapped)")
	assert_eq(SleepSysScript.get_day_phase(1410.0), "dawn", "Start of 90s dawn (wrapped)")
	assert_eq(SleepSysScript.get_day_phase(299.0), "dawn", "End of 90s dawn")


func test_exact_insomnia_multiplier_formula_days_0_to_12() -> void:
	var sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	var expected: Dictionary = {
		0: 1.0,
		1: 1.0,
		2: 1.0,
		3: 1.5,
		5: 1.5,
		6: 2.0,
		8: 2.0,
		9: 2.5,
		12: 3.0,
	}
	for day_key in expected.keys():
		var d: int = int(day_key)
		var exp_mult: float = float(expected[day_key])
		sys.set_days_without_sleep(d)
		assert_approx(
			sys.get_mob_spawn_rate_multiplier(),
			exp_mult,
			0.0001,
			"Day %d without sleep must yield %.1fx multiplier" % [d, exp_mult]
		)


func test_advance_time_increments_days_without_sleep_every_1200s() -> void:
	var sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	assert_eq(sys.days_without_sleep, 0, "Starts at 0 days without sleep")
	assert_eq(sys.advance_time(1199.0), 0, "1199s does not complete a full day")
	assert_eq(sys.days_without_sleep, 0, "Still day 0 at 1199s")
	assert_eq(sys.advance_time(1.0), 1, "1200s completes day 1")
	assert_eq(sys.days_without_sleep, 1, "days_without_sleep becomes 1")
	assert_approx(sys.get_mob_spawn_rate_multiplier(), 1.0, 0.0001, "Day 1 stays 1.0x")

	sys.advance_days(2)
	assert_eq(sys.days_without_sleep, 3, "Day 3 reached after advancing 2 more days")
	assert_approx(sys.get_mob_spawn_rate_multiplier(), 1.5, 0.0001, "Day 3 escalates to 1.5x")
	assert_true(sys.is_insomnia_active(), "Insomnia active at Day 3")
	var warn: String = sys.get_insomnia_hud_text()
	assert_true(warn.contains("Day 3"), "HUD warning includes day count")
	assert_true(warn.contains("1.5x"), "HUD warning includes 1.5x multiplier")


func test_scaled_mob_cap_and_spawn_interval() -> void:
	var sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	assert_eq(sys.get_scaled_mob_cap(12), 12, "Day 0 base cap 12")
	assert_approx(sys.get_scaled_spawn_interval(18.0), 18.0, 0.001, "Day 0 base interval 18s")

	sys.set_days_without_sleep(3)
	assert_eq(sys.get_scaled_mob_cap(12), 18, "Day 3 (1.5x) scales cap 12 -> 18")
	assert_approx(sys.get_scaled_spawn_interval(18.0), 12.0, 0.001, "Day 3 (1.5x) speeds interval 18s -> 12s")

	sys.set_days_without_sleep(6)
	assert_eq(sys.get_scaled_mob_cap(12), 24, "Day 6 (2.0x) scales cap 12 -> 24")
	assert_approx(sys.get_scaled_spawn_interval(18.0), 9.0, 0.001, "Day 6 (2.0x) speeds interval 18s -> 9s")

	sys.set_days_without_sleep(12)
	assert_eq(sys.get_scaled_mob_cap(12), 36, "Day 12 (3.0x) scales cap 12 -> 36")


func test_sleep_resets_insomnia_binds_respawn_heals_and_advances_dawn() -> void:
	var sys: SleepAndInsomniaSystem = track_node(SleepSysScript.new()) as SleepAndInsomniaSystem
	var prog: ProgressionSystem = track_node(ProgressionSystem.new()) as ProgressionSystem
	prog.max_hp = 200.0
	prog.hp = 45.0
	prog.max_stamina = 120.0
	prog.stamina = 10.0
	prog.max_spirituality = 100.0
	prog.spirituality = 5.0

	var mock_world: Node = track_node(WorldManagerScript.new()) as Node
	mock_world.set("time_of_day_sec", 1050.0) # Night phase

	var mock_player: Node = track_node(PlayerController.new()) as Node

	sys.set_days_without_sleep(9)
	assert_approx(sys.get_mob_spawn_rate_multiplier(), 2.5, 0.0001, "Pre-sleep Day 9 is 2.5x")

	var bed_pos := Vector3(12.0, 2.0, -8.0)
	sys.register_bed("village_bed_test", bed_pos, "village_canopy", "Test Canopy Bed")
	var found: Dictionary = sys.find_nearest_bed(Vector3(12.5, 2.0, -7.8), 4.5)
	assert_eq(String(found.get("id", "")), "village_bed_test", "find_nearest_bed locates registered bed")

	var res: Dictionary = sys.sleep_at_bed("village_bed_test", bed_pos, mock_player, prog, mock_world)
	assert_true(bool(res.get("ok", false)), "sleep_at_bed succeeds")
	assert_true(bool(res.get("advanced_to_dawn", false)), "Night advances to dawn")
	assert_eq(sys.days_without_sleep, 0, "Sleep resets days_without_sleep to 0")
	assert_approx(sys.get_mob_spawn_rate_multiplier(), 1.0, 0.0001, "Sleep resets multiplier to 1.0x")
	assert_eq(sys.get_insomnia_hud_text(), "", "Insomnia HUD warning clears after sleep")
	assert_true(sys.has_respawn_bed, "has_respawn_bed set true")
	assert_eq(sys.respawn_bed_id, "village_bed_test", "respawn_bed_id bound")
	assert_eq(mock_player.get("respawn_position"), bed_pos + Vector3(0.0, 1.5, 0.0), "Player respawn bound to bed")
	assert_approx(prog.hp, prog.max_hp, 0.01, "HP restored to full")
	assert_approx(prog.stamina, prog.max_stamina, 0.01, "Stamina restored to full")
	assert_approx(prog.spirituality, prog.max_spirituality, 0.01, "Spirituality restored to full")
	assert_approx(float(mock_world.get("time_of_day_sec")), SleepSysScript.DAWN_TIME_SEC, 0.01, "World time advanced to dawn")


func test_stylized_bed_builder_creates_non_blocky_canopy_and_camp_beds() -> void:
	var camp_bed: StaticBody3D = track_node(SleepSysScript.build_stylized_bed_node("camp_wooden", "CAMP BED", "b_camp")) as StaticBody3D
	var canopy_bed: StaticBody3D = track_node(SleepSysScript.build_stylized_bed_node("village_canopy", "CANOPY BED", "b_canopy")) as StaticBody3D
	assert_true(camp_bed != null and camp_bed.get_child_count() >= 10, "Camp bed has multi-part stylized geometry (frame, legs, finials, headboard, mattress, quilt, pillows)")
	assert_true(canopy_bed != null and canopy_bed.get_child_count() > camp_bed.get_child_count(), "Canopy bed adds canopy rails and draped fabric valance")
