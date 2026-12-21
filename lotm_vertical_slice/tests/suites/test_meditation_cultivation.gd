extends TarosTestSuite

## Tests for Meditation & Pathway Cultivation System:
## - Constant 1h 30m (5400.0s) real-life cultivation requirement across ALL 9 Sequences (9->0)
## - Exact 5x exponential XP sacrifice per Sequence (20,000 -> 7,812,500,000)
## - Real-time meditation ticking, movement/combat interruption, breakthrough XP sacrifice & stat surge
## - Non-proportional deviating (10 < d < 40) & stagnating (d >= 40) XP curve across all 3 sources
##   vs continuously escalating difficulty/stat demand
## - Save/load persistence (to_dict / from_dict) & HUD telemetry formatting

const MeditationScript := preload("res://scripts/systems/meditation_cultivation_system.gd")


func suite_name() -> String:
	return "meditation_cultivation"


func test_constant_1h30m_cultivation_time_across_all_sequences() -> void:
	assert_approx(
		MeditationScript.CULTIVATION_TIME_REQUIRED_SEC,
		5400.0,
		0.0001,
		"CULTIVATION_TIME_REQUIRED_SEC must be exactly 5400.0s (1h 30m)"
	)
	for from_seq in range(9, 0, -1):
		var req_sec: float = MeditationScript.get_required_cultivation_seconds(from_seq)
		assert_approx(
			req_sec,
			5400.0,
			0.0001,
			"Sequence %d -> %d must require constant 5400.0s (1h 30m)" % [from_seq, from_seq - 1]
		)


func test_exact_5x_xp_sacrifice_progression() -> void:
	assert_eq(MeditationScript.BASE_XP_SACRIFICE_SEQ9_TO_8, 20000, "Base XP sacrifice Seq 9->8 must be 20,000")
	assert_approx(MeditationScript.XP_SACRIFICE_MULTIPLIER, 5.0, 0.0001, "XP sacrifice multiplier must be 5.0x")

	var expected_table := {
		9: 20000,
		8: 100000,
		7: 500000,
		6: 2500000,
		5: 12500000,
		4: 62500000,
		3: 312500000,
		2: 1562500000,
		1: 7812500000,
	}
	for from_seq in range(9, 0, -1):
		var actual: int = MeditationScript.get_required_xp_sacrifice(from_seq)
		var expected: int = int(expected_table[from_seq])
		assert_eq(
			actual,
			expected,
			"Seq %d -> %d XP sacrifice must be exactly %d" % [from_seq, from_seq - 1, expected]
		)
		if from_seq < 9:
			var prev_xp: int = MeditationScript.get_required_xp_sacrifice(from_seq + 1)
			assert_eq(actual, prev_xp * 5, "Seq %d -> %d must be exact 5x of previous step" % [from_seq, from_seq - 1])


func test_meditation_ticking_interrupts_and_breakthrough_sacrifice() -> void:
	var sys: MeditationCultivationSystem = track_node(MeditationScript.new()) as MeditationCultivationSystem
	assert_false(sys.is_meditating, "Starts not meditating")
	assert_approx(sys.cultivation_seconds_accumulated, 0.0, 0.001, "Starts with 0.0s accumulated")

	# Ticking while not meditating must not accumulate time
	sys.tick_meditation(600.0)
	assert_approx(sys.cultivation_seconds_accumulated, 0.0, 0.001, "Idle tick must not accumulate cultivation time")

	# Start meditation and accumulate 45m 12s (2712s)
	assert_true(sys.start_meditation(), "start_meditation() succeeds")
	assert_true(sys.is_meditating, "is_meditating is true after start")
	sys.tick_meditation(2712.0)
	assert_approx(sys.cultivation_seconds_accumulated, 2712.0, 0.001, "Accumulated 2712s")

	var half_status: Dictionary = sys.can_advance(9, 25000)
	assert_false(bool(half_status["ready"]), "Cannot advance with only 45m 12s meditated")
	assert_eq(String(half_status["formatted_timer"]), "00:45:12 / 01:30:00", "Timer formats as HH:MM:SS / 01:30:00")
	assert_approx(float(half_status["remaining_seconds"]), 2688.0, 0.01, "Remaining seconds accurate")
	assert_eq(int(half_status["xp_required"]), 20000, "Seq 9->8 requires 20,000 XP")
	assert_eq(int(half_status["xp_deficit"]), 0, "No XP deficit with 25,000 XP")

	# Interrupt on movement preserves accumulated progress and cleanly exits stance
	assert_true(sys.interrupt_on_combat_or_movement("movement"), "Interrupt cancels active meditation")
	assert_false(sys.is_meditating, "Meditation stance cleared after movement interrupt")
	assert_eq(sys.last_stop_reason, "movement", "Stop reason recorded")
	assert_approx(sys.cultivation_seconds_accumulated, 2712.0, 0.001, "Interrupt preserves accumulated meditation time")

	# Rejection when time is short
	var fail_time: Dictionary = sys.attempt_pathway_breakthrough(9, 50000)
	assert_false(bool(fail_time["ok"]), "Breakthrough rejected when time < 5400s")
	assert_eq(int(fail_time["xp_sacrificed"]), 0, "Zero XP sacrificed on rejected breakthrough")
	assert_eq(int(fail_time["remaining_xp"]), 50000, "XP untouched on rejected breakthrough")

	# Resume and finish remaining 2688s, then interrupt on combat damage
	assert_true(sys.start_meditation(), "Resume meditation succeeds")
	sys.tick_meditation(2688.0)
	assert_approx(sys.cultivation_seconds_accumulated, 5400.0, 0.001, "Reached exact 5400.0s")
	assert_true(sys.interrupt_on_combat_or_movement("combat_damage"), "Interrupt cancels on combat damage")
	assert_false(sys.is_meditating, "Stopped after combat damage")

	# Rejection when XP is short (time is 5400s, XP is 19,999 < 20,000)
	var short_xp_status: Dictionary = sys.can_advance(9, 19999)
	assert_false(bool(short_xp_status["ready"]), "Cannot advance with 19,999 XP")
	assert_eq(int(short_xp_status["xp_deficit"]), 1, "Exact 1 XP deficit reported")
	var fail_xp: Dictionary = sys.attempt_pathway_breakthrough(9, 19999)
	assert_false(bool(fail_xp["ok"]), "Breakthrough rejected when XP is short")
	assert_eq(int(fail_xp["xp_sacrificed"]), 0, "Zero XP deducted on XP-short rejection")

	# Capture signal emission on valid breakthrough (Seq 9 -> Seq 8 with 25,000 XP)
	var emitted: Array = []
	sys.pathway_breakthrough.connect(func(old_s: int, new_s: int, xp_sac: int, surge: Dictionary):
		emitted.append({"old": old_s, "new": new_s, "xp": xp_sac, "surge": surge})
	)

	var ok_res: Dictionary = sys.attempt_pathway_breakthrough(9, 25000)
	assert_true(bool(ok_res["ok"]), "Breakthrough succeeds with 5400s and 25,000 XP")
	assert_eq(int(ok_res["old_sequence"]), 9, "Old sequence is 9")
	assert_eq(int(ok_res["new_sequence"]), 8, "Advanced to Sequence 8")
	assert_eq(int(ok_res["xp_sacrificed"]), 20000, "Sacrificed exact 20,000 XP")
	assert_eq(int(ok_res["remaining_xp"]), 5000, "Remaining XP is exact 5,000")
	assert_gt(float(ok_res["hp_bonus"]), 0.0, "Permanent HP surge granted")
	assert_gt(float(ok_res["mp_bonus"]), 0.0, "Permanent MP surge granted")
	assert_gt(int(ok_res["all_attributes_bonus"]), 0, "Permanent all-attributes surge granted")
	assert_approx(sys.cultivation_seconds_accumulated, 0.0, 0.001, "Cultivation timer resets to 0.0 after breakthrough")
	assert_eq(emitted.size(), 1, "pathway_breakthrough signal emitted once")
	assert_eq(int(emitted[0]["old"]), 9, "Signal old_seq == 9")
	assert_eq(int(emitted[0]["new"]), 8, "Signal new_seq == 8")
	assert_eq(int(emitted[0]["xp"]), 20000, "Signal xp_sacrificed == 20,000")

	# Next sequence (8 -> 7) still requires 5400.0s and now requires 100,000 XP (5x)
	var next_status: Dictionary = sys.can_advance(8, 5000)
	assert_approx(float(next_status["required_seconds"]), 5400.0, 0.001, "Seq 8->7 still requires 5400.0s")
	assert_eq(int(next_status["xp_required"]), 100000, "Seq 8->7 requires 100,000 XP")


func test_xp_curve_deviation_stagnation_vs_rising_difficulty_all_3_sources() -> void:
	assert_approx(MeditationScript.XP_DEVIATION_DIFFICULTY, 10.0, 0.001, "Deviation threshold is difficulty 10.0")
	assert_approx(MeditationScript.XP_STAGNATION_DIFFICULTY, 40.0, 0.001, "Stagnation plateau is difficulty 40.0")

	var sources: Array[String] = ["combat_mob", "crafting_weapon", "mission_quest"]
	for src in sources:
		var r1: int = MeditationScript.compute_xp_reward(src, 1.0)
		var r5: int = MeditationScript.compute_xp_reward(src, 5.0)
		var r10: int = MeditationScript.compute_xp_reward(src, 10.0)
		assert_gt(r1, 0, "%s d=1 XP > 0" % src)
		assert_eq(r5, r1 * 5, "%s d=5 scales proportionally (5x of d=1)" % src)
		assert_eq(r10, r1 * 10, "%s d=10 scales proportionally (10x of d=1)" % src)

		# Deviating concave lag region (15..35): rises monotonically, strictly below linear proportional (r1 * d)
		var prev_xp: int = r10
		for d in [15.0, 20.0, 25.0, 30.0, 35.0]:
			var r_cur: int = MeditationScript.compute_xp_reward(src, d)
			var linear_extrap: int = int(round(float(r1) * d))
			assert_gt(r_cur, prev_xp, "%s XP still rises at d=%.0f" % [src, d])
			assert_lt(r_cur, linear_extrap, "%s XP at d=%.0f (%d) must strictly lag linear proportional (%d)" % [src, d, r_cur, linear_extrap])
			prev_xp = r_cur

		# Hard stagnation plateau at d = 40, 60, 80, 100, 200
		var r40: int = MeditationScript.compute_xp_reward(src, 40.0)
		var r60: int = MeditationScript.compute_xp_reward(src, 60.0)
		var r80: int = MeditationScript.compute_xp_reward(src, 80.0)
		var r100: int = MeditationScript.compute_xp_reward(src, 100.0)
		var r200: int = MeditationScript.compute_xp_reward(src, 200.0)
		assert_gt(r40, prev_xp, "%s reaches plateau at d=40" % src)
		assert_eq(r60, r40, "%s XP stagnates completely at d=60 (== d=40)" % src)
		assert_eq(r80, r40, "%s XP stagnates completely at d=80 (== d=40)" % src)
		assert_eq(r100, r40, "%s XP stagnates completely at d=100 (== d=40)" % src)
		assert_eq(r200, r40, "%s XP stagnates completely at d=200 (== d=40)" % src)

	# Difficulty / stat demand continues climbing strictly upward well past d=40
	var d10: float = MeditationScript.compute_difficulty_stat_demand(10.0)
	var d40: float = MeditationScript.compute_difficulty_stat_demand(40.0)
	var d60: float = MeditationScript.compute_difficulty_stat_demand(60.0)
	var d80: float = MeditationScript.compute_difficulty_stat_demand(80.0)
	var d150: float = MeditationScript.compute_difficulty_stat_demand(150.0)
	var d200: float = MeditationScript.compute_difficulty_stat_demand(200.0)
	assert_gt(d40, d10, "Stat demand rises from d=10 to d=40")
	assert_gt(d60, d40, "Stat demand keeps rising past stagnation (d=60 > d=40)")
	assert_gt(d80, d60, "Stat demand keeps rising (d=80 > d=60)")
	assert_gt(d150, d80, "Stat demand keeps rising (d=150 > d=80)")
	assert_gt(d200, d150, "Stat demand keeps rising (d=200 > d=150)")


func test_save_load_persistence_and_hud_telemetry() -> void:
	var sys: MeditationCultivationSystem = track_node(MeditationScript.new()) as MeditationCultivationSystem
	sys.start_meditation()
	sys.tick_meditation(1845.0) # 00:30:45

	var hud_line: String = sys.format_cultivation_hud_line(9, 12000)
	assert_true(hud_line.contains("00:30:45 / 01:30:00"), "HUD line contains live cultivation timer")
	assert_true(hud_line.contains("20,000"), "HUD line contains formatted XP sacrifice")
	assert_true(hud_line.contains("MEDITATING"), "HUD line shows MEDITATING status")

	var saved: Dictionary = sys.to_dict()
	assert_approx(float(saved["cultivation_seconds_accumulated"]), 1845.0, 0.001, "to_dict saves accumulated seconds")

	var restored: MeditationCultivationSystem = track_node(MeditationScript.new()) as MeditationCultivationSystem
	restored.from_dict(saved)
	assert_approx(restored.cultivation_seconds_accumulated, 1845.0, 0.001, "from_dict restores accumulated seconds")
	assert_false(restored.is_meditating, "from_dict starts safely out of meditation stance")

	# Live ProgressionSystem bridge verification
	var prog: ProgressionSystem = track_node(ProgressionSystem.new()) as ProgressionSystem
	prog.sequence_rank = 9
	prog.xp = 30000
	var base_str: int = int(prog.stats["Strength"])
	var base_max_hp: float = prog.max_hp
	restored.start_meditation()
	restored.tick_meditation(3555.0) # 1845 + 3555 = 5400s
	var applied: Dictionary = restored.apply_breakthrough_to_progression(prog)
	assert_true(bool(applied["ok"]), "apply_breakthrough_to_progression succeeds")
	assert_eq(prog.sequence_rank, 8, "Progression sequence_rank advanced to 8")
	assert_eq(prog.xp, 10000, "Progression xp deducted by exact 20,000 (30,000 -> 10,000)")
	assert_gt(int(prog.stats["Strength"]), base_str, "Permanent attribute surge applied to ProgressionSystem")
	assert_gt(prog.max_hp, base_max_hp, "Permanent HP surge applied to ProgressionSystem")


func test_statsheet_and_player_controller_integration() -> void:
	var sys: MeditationCultivationSystem = track_node(MeditationScript.new()) as MeditationCultivationSystem
	var prog: ProgressionSystem = track_node(ProgressionSystem.new()) as ProgressionSystem
	prog.sequence_rank = 9
	prog.xp = 15000

	var player: PlayerController = track_node(PlayerController.new()) as PlayerController
	player.progression = prog
	player.meditation_system = sys

	assert_true(player.toggle_meditation(), "PlayerController.toggle_meditation() enters meditation stance")
	assert_true(sys.is_meditating, "meditation_system is meditating after player toggle")
	sys.tick_meditation(2712.0) # 00:45:12

	var panel: SystemStatSheetPanel = track_node(SystemStatSheetPanel.new()) as SystemStatSheetPanel
	panel.bind_systems(player, prog, null, null, null, null, null, sys)
	var telemetry: String = panel.format_system_telemetry_text()
	assert_true(telemetry.contains("CULTIVATION:"), "SystemStatSheetPanel telemetry includes CULTIVATION line")
	assert_true(telemetry.contains("00:45:12 / 01:30:00"), "SystemStatSheetPanel shows live HH:MM:SS / 01:30:00 timer")
	assert_true(telemetry.contains("20,000"), "SystemStatSheetPanel shows exact XP sacrifice requirement")

	assert_false(player.toggle_meditation(), "PlayerController.toggle_meditation() exits meditation stance")
	assert_false(sys.is_meditating, "meditation_system stopped cleanly")

