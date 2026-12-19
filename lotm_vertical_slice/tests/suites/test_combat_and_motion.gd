extends TarosTestSuite

const CatalogScript := preload("res://scripts/data/game_catalog.gd")
const MotionScript := preload("res://scripts/core/combat_motion_profiles.gd")
const BalanceScript := preload("res://scripts/core/balance_simulator.gd")
const FeedbackScript := preload("res://scripts/systems/combat_feedback_system.gd")
const DiagnosticsScript := preload("res://scripts/core/release_diagnostics.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const RacialScript := preload("res://scripts/systems/racial_abilities.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const AuraScript := preload("res://scripts/systems/aura_haki_system.gd")


func suite_name() -> String:
	return "combat_and_motion"


func test_catalog_weapons_armors_and_pathways_have_valid_gameplay_bounds() -> void:
	var prog: Node = track_node(ProgressionScript.new())
	var cmb: Node = track_node(CombatScript.new())

	assert_gt(float(CatalogScript.WEAPONS.size()), 0.0, "weapon catalog populated")
	assert_gt(float(CatalogScript.ARMORS.size()), 0.0, "armor catalog populated")
	assert_gt(float(CatalogScript.ARCANE_PATHWAYS.size()), 0.0, "arcane pathways populated")

	var bad_entries: Array[String] = []
	for i in range(CatalogScript.ARMORS.size()):
		var arm: Dictionary = CatalogScript.ARMORS[i] as Dictionary
		if String(arm.get("name", "")).is_empty() or float(arm.get("hp_bonus", -1.0)) < 0.0:
			bad_entries.append("armor[%d]" % i)
		else:
			cmb.equip_armor(i, prog)
			if prog.max_hp < 100.0 + float(arm.get("hp_bonus", 0.0)):
				bad_entries.append("armor_equip[%d]" % i)

	var seen_paths: Dictionary = {}
	for p_var in CatalogScript.ARCANE_PATHWAYS:
		var pname: String = String(p_var)
		if pname.is_empty() or seen_paths.has(pname):
			bad_entries.append("pathway:" + pname)
		seen_paths[pname] = true

	assert_true(bad_entries.is_empty(), "catalog entries and armor equips satisfy gameplay invariants: " + ", ".join(PackedStringArray(bad_entries)))


func test_boss_phase_transitions_and_race_ability_mappings() -> void:
	assert_eq(EnemyScript.get_boss_phase_for_health_ratio(0.51), 1, "boss stays in phase 1 above 50% HP")
	assert_eq(EnemyScript.get_boss_phase_for_health_ratio(0.50), 2, "boss enters phase 2 at 50% HP")
	assert_eq(EnemyScript.get_boss_phase_for_health_ratio(0.20), 2, "boss remains in phase 2 below 50% HP")

	var unmapped: Array[String] = []
	for r_var in CatalogScript.RACE_WEIGHTS:
		var rname: String = String((r_var as Dictionary).get("name", ""))
		if not RacialScript.DISPLAY_RACE_TO_ID.has(rname):
			unmapped.append(rname + ":missing_id")
		else:
			var rid: String = String(RacialScript.DISPLAY_RACE_TO_ID[rname])
			if not RacialScript.RACE_SIGNATURE_ABILITIES.has(rid):
				unmapped.append(rname + ":missing_ability")
	assert_true(unmapped.is_empty(), "all catalog races map to signature abilities: " + ", ".join(PackedStringArray(unmapped)))


func test_weapon_motion_profiles_unique_positive_and_pose_bounded() -> void:
	assert_eq(MotionScript.PROFILES.size(), CatalogScript.WEAPONS.size(), "every catalog weapon has an authored motion profile")
	var seen_ids: Dictionary = {}
	var bad_weapons: Array[String] = []

	for w_var in CatalogScript.WEAPONS:
		var w: Dictionary = w_var as Dictionary
		var wname: String = String(w.get("name", ""))
		var wtype: String = String(w.get("type", ""))
		if not MotionScript.PROFILES.has(wname):
			bad_weapons.append(wname + ":missing_profile")
			continue
		var profile: Dictionary = MotionScript.get_profile(wname, wtype)
		var pid: String = String(profile.get("id", ""))
		if pid.is_empty() or seen_ids.has(pid):
			bad_weapons.append(wname + ":duplicate_id")
		seen_ids[pid] = true
		if float(profile.get("duration", 0.0)) <= 0.0 or float(profile.get("reach", -1.0)) < 0.0:
			bad_weapons.append(wname + ":bad_timing_or_reach")
		var dims: Vector3 = MotionScript.get_weapon_dimensions(wname, wtype)
		if dims.x <= 0.0 or dims.y <= 0.0 or dims.z <= 0.0:
			bad_weapons.append(wname + ":non_positive_dims")
		for combo_step in [1, 2, 3]:
			var pose: Dictionary = MotionScript.sample_pose(profile, 0.55, combo_step)
			var shoulder: Vector3 = pose.get("right_shoulder", Vector3.ZERO) as Vector3
			if absf(shoulder.x) >= 4.0 or absf(shoulder.y) >= 4.0 or absf(shoulder.z) >= 4.0:
				bad_weapons.append("%s:combo_%d_unbounded" % [wname, combo_step])

	assert_true(bad_weapons.is_empty(), "all weapon motion profiles have unique IDs and bounded poses: " + ", ".join(PackedStringArray(bad_weapons)))


func test_balance_catalog_and_combat_scaling() -> void:
	var catalog_check: Dictionary = BalanceScript.validate_catalog(CatalogScript.WEAPONS, GameCatalog.RARITY_DAMAGE_MULT)
	assert_true(bool(catalog_check.get("ok", false)), "weapon catalog passes deterministic balance invariants")

	var open_dmg: float = BalanceScript.simulate_combat_damage(30.0, 1.25, 10, 1)
	var combo_dmg: float = BalanceScript.simulate_combat_damage(30.0, 1.25, 10, 3)
	assert_gt(combo_dmg, open_dmg, "finisher combo hit deals more damage than opening hit")

	var weak_reward: Dictionary = BalanceScript.simulate_reward(1, "Weak")
	var boss_reward: Dictionary = BalanceScript.simulate_reward(150, "Boss")
	assert_gt(float(boss_reward.get("xp", 0)), float(weak_reward.get("xp", 0)), "boss reward exceeds weak mob reward")

	var pool: Dictionary = BalanceScript.validate_player_pool(100, 50, 50, 150.0)
	assert_true(bool(pool.get("ok", false)), "derived player pool passes validation")
	assert_gt(float(pool.get("max_hp", 0.0)), 100.0, "derived player pool max_hp scales positively")


func test_combat_feedback_hitstop_escalation_and_time_scale_recovery() -> void:
	var prog: Node = track_node(ProgressionScript.new())
	var ply: Node = track_child(PlayerScript.new())
	ply.progression = prog

	var fb: Node = track_child(FeedbackScript.new())
	fb.setup(ply, null)
	fb._impact_player = null

	var events: Array[Dictionary] = []
	fb.impact_triggered.connect(func(amount: float, heavy: bool): events.append({"amount": amount, "heavy": heavy}))

	# Behavioral hitstop duration scaling across light -> heavy -> parry/high-seq finisher
	prog.sequence_rank = 9
	var light_dur: float = fb._resolve_hitstop_duration(false, "strike")
	var heavy_dur: float = fb._resolve_hitstop_duration(true, "strike")
	var parry_dur: float = fb._resolve_hitstop_duration(false, "parry")
	assert_gt(light_dur, 0.0, "light hitstop duration is positive")
	assert_gt(heavy_dur, light_dur, "heavy hitstop duration strictly exceeds light hitstop")
	assert_gt(parry_dur, heavy_dur, "parry hitstop escalates above normal heavy hitstop")

	prog.sequence_rank = 3
	var high_seq_heavy_dur: float = fb._resolve_hitstop_duration(true, "strike")
	assert_approx(high_seq_heavy_dur, parry_dur, 0.0001, "high-sequence heavy strike escalates to finisher hitstop")

	# Behavioral Engine.time_scale freeze & recovery via _process()
	Engine.time_scale = 1.0
	fb.register_hit(30.0, Vector3.ZERO, true)
	assert_eq(events.size(), 1, "register_hit emits exactly one impact_triggered signal")
	assert_true(bool((events[0] as Dictionary).get("heavy", false)), "heavy hit flag propagates through signal")
	assert_lt(Engine.time_scale, 1.0, "register_hit slows Engine.time_scale during hitstop")
	assert_gt(float(fb._hit_stop_until_ms), 0.0, "hitstop sets expiration timestamp")

	# Simulate elapsed hitstop timer and verify _process restores Engine.time_scale to 1.0
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 10
	fb._process(0.016)
	assert_approx(Engine.time_scale, 1.0, 0.0001, "Engine.time_scale restores cleanly after hitstop expires")


func test_combat_feedback_parry_and_shield_shatter_do_not_leave_time_scale_stuck() -> void:
	var opt: Node = track_child(OptimizerScript.new())
	var settings: Node = track_node(SettingsScript.new())
	var wld: Node = track_child(WorldScript.new())
	var ply: Node = track_child(PlayerScript.new())
	var fb: Node = track_child(FeedbackScript.new())

	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	wld.optimizer = opt
	wld.settings_system = settings
	ply.world = wld
	fb.setup(ply, wld)
	fb._impact_player = null

	fb.trigger_parry_feedback(Vector3(0.0, 1.0, 0.0), true, 40.0)
	assert_lt(Engine.time_scale, 1.0, "parry feedback triggers hitstop slow-mo")
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 1
	fb._process(0.016)
	assert_approx(Engine.time_scale, 1.0, 0.0001, "parry hitstop restores time_scale after expiry")

	fb.trigger_shield_shatter_feedback(Vector3(0.0, 1.0, 0.0), 1.2)
	assert_false(wld._shader_vfx_pool.is_empty(), "shield shatter spawns shockwave VFX into pool")


func test_release_diagnostics_opt_in_write_and_clear() -> void:
	track_user_path(DiagnosticsScript.LOG_PATH)
	var diagnostics: Node = track_node(DiagnosticsScript.new())
	diagnostics.configure(true, "test", "0.9.0")
	diagnostics.record("test", "diagnostic round-trip")
	assert_true(FileAccess.file_exists(DiagnosticsScript.LOG_PATH), "opt-in diagnostics writes log file")
	assert_true(diagnostics.clear_log(), "clear_log removes diagnostics log")
	assert_false(FileAccess.file_exists(DiagnosticsScript.LOG_PATH), "diagnostics log is deleted after clear_log")
