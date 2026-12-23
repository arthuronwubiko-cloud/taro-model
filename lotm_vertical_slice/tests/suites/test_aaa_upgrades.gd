extends TarosTestSuite

## Regression tests for non-GPU AAA upgrades:
## 1. AudioBusLayout DSP mastering chain + AudioManager environmental acoustic zones
## 2. CombatSquadDirector attack token cap + flanking ring + combat intensity events
## 3. EnemyEntity posture/stagger break + 1.5x riposte window + parry posture shock
## 4. PlayerController dodge input buffering
## 5. Typed CombatEntitySpec Resource schema

func suite_name() -> String:
	return "aaa_upgrades"


func after_each() -> void:
	TarosEventBus.clear_for_shutdown()
	CombatSquadDirector.clear_for_shutdown()


func test_audio_bus_dsp_and_acoustic_zones() -> void:
	TarosEventBus.reset_for_tests()
	var layout := ResourceLoader.load("res://default_bus_layout.tres") as AudioBusLayout
	assert_not_null(layout, "default_bus_layout.tres must load cleanly")
	AudioManager.ensure_audio_buses()

	var master_idx := AudioServer.get_bus_index("Master")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	var voice_idx := AudioServer.get_bus_index("Voice")
	assert_true(AudioServer.get_bus_effect_count(master_idx) >= 1, "Master bus must have Limiter DSP")
	assert_true(AudioServer.get_bus_effect_count(sfx_idx) >= 2, "SFX bus must have Reverb + LowPass DSP")
	assert_true(AudioServer.get_bus_effect_count(voice_idx) >= 1, "Voice bus must have Compressor DSP")

	var am := AudioManager.new()
	track_node(am)
	var zone_events: Array[String] = []
	TarosEventBus.get_bus().acoustic_zone_changed.connect(func(prev_z: String, next_z: String):
		zone_events.append("%s->%s" % [prev_z, next_z])
	)

	am.set_acoustic_environment("cave")
	assert_eq(am.current_acoustic_zone, "cave", "acoustic zone should switch to cave")
	var rev := AudioServer.get_bus_effect(sfx_idx, 0) as AudioEffectReverb
	assert_not_null(rev, "SFX effect 0 must be AudioEffectReverb")
	assert_gt(rev.room_size, 0.75, "cave reverb room_size should be spacious")
	assert_false(AudioServer.is_bus_effect_enabled(sfx_idx, 1), "underwater lowpass stays disabled in cave")

	am.set_acoustic_environment("underwater")
	assert_eq(am.current_acoustic_zone, "underwater", "acoustic zone should switch to underwater")
	assert_true(AudioServer.is_bus_effect_enabled(sfx_idx, 1), "underwater lowpass should activate")
	assert_eq(zone_events.size(), 2, "TarosEventBus should emit both acoustic_zone_changed transitions")


func test_combat_squad_director_attack_tokens_and_flanking() -> void:
	TarosEventBus.reset_for_tests()
	CombatSquadDirector.reset_for_tests()
	var director := CombatSquadDirector.get_director()
	director.max_tokens = 2

	var e1 := Node3D.new()
	var e2 := Node3D.new()
	var e3 := Node3D.new()
	track_node(e1)
	track_node(e2)
	track_node(e3)

	var intensity_log: Array[float] = []
	TarosEventBus.get_bus().combat_intensity_changed.connect(func(intensity: float, _cnt: int):
		intensity_log.append(intensity)
	)

	assert_true(director.request_attack_token(e1, false), "first attacker gets token")
	assert_true(director.request_attack_token(e2, false), "second attacker gets token")
	assert_false(director.request_attack_token(e3, false), "third attacker is throttled to prevent dogpiling")
	assert_eq(director.get_active_attacker_count(), 2, "active attacker count must equal cap")

	var f1 := director.get_flank_target_position(e3, Vector3.ZERO, 5.0, 0.0)
	assert_true(f1.length() >= 4.5 and f1.length() <= 5.5, "flank slot lies on the tactical orbit ring")

	director.release_attack_token(e1)
	assert_true(director.request_attack_token(e3, false), "waiting attacker claims freed token")
	assert_true(intensity_log.size() >= 3, "combat intensity events emitted on token changes")


func test_enemy_posture_break_riposte_and_parry_shock() -> void:
	TarosEventBus.reset_for_tests()
	CombatSquadDirector.reset_for_tests()

	var enemy := EnemyEntity.new()
	track_node(enemy)
	enemy.species_name = "Thorn_Raptor"
	enemy.max_hp = 200.0
	enemy.hp = 200.0
	enemy.max_shield = 0.0
	enemy.shield_hp = 0.0
	enemy.max_posture = 60.0
	enemy.posture = 0.0

	var broke_count: Array[int] = [0]
	var riposte_dmg: Array[float] = [0.0]
	var parry_count: Array[int] = [0]
	TarosEventBus.get_bus().enemy_posture_broken.connect(func(_e: Node3D, _sp: String, _pos: Vector3):
		broke_count[0] += 1
	)
	TarosEventBus.get_bus().enemy_riposte_landed.connect(func(_e: Node3D, dmg: float, _pos: Vector3):
		riposte_dmg[0] = dmg
	)
	TarosEventBus.get_bus().player_perfect_parry.connect(func(_e: Node3D, _pos: Vector3):
		parry_count[0] += 1
	)

	assert_false(enemy.apply_posture_damage(35.0), "partial posture should not break yet")
	assert_approx(enemy.posture, 35.0, 0.01, "posture accumulates cleanly")
	assert_true(enemy.apply_posture_damage(30.0), "crossing max_posture triggers posture break")
	assert_eq(broke_count[0], 1, "enemy_posture_broken emitted once")
	assert_gt(enemy.posture_broken_timer, 2.0, "posture_broken_timer opens riposte window")
	assert_gt(enemy.vulnerable_timer, 2.0, "vulnerable_timer enables +50% riposte damage")

	var hp_before := enemy.hp
	enemy.take_damage(20.0, Vector3.ZERO)
	assert_approx(hp_before - enemy.hp, 30.0, 0.1, "riposte hit deals 1.5x damage")
	assert_approx(riposte_dmg[0], 30.0, 0.1, "enemy_riposte_landed reports boosted damage")

	enemy.posture_broken_timer = 0.0
	enemy.posture = 0.0
	enemy.apply_parry_break(10.0, 1.5, Vector3.ZERO)
	assert_eq(parry_count[0], 1, "apply_parry_break emits player_perfect_parry")
	assert_gt(enemy.posture, 35.0, "perfect parry inflicts heavy posture shock")


func test_player_dodge_input_buffering() -> void:
	var p := PlayerController.new()
	track_node(p)
	p.dash_cooldown = 0.12
	p._dodge_buffer_timer = 0.0
	p._perform_blox_dash()
	assert_approx(p._dodge_buffer_timer, PlayerController.DODGE_BUFFER_SEC, 0.001, "dodge pressed on cooldown buffers for 0.18s")


func test_typed_combat_entity_spec_resource() -> void:
	var raw: Dictionary = EnemyEntity.SPECIES_CATALOG["Alpha_Taros_Rex"] as Dictionary
	var spec := CombatEntitySpec.from_species_dict("Alpha_Taros_Rex", raw)
	assert_eq(spec.species_id, "Alpha_Taros_Rex", "species_id preserved")
	assert_eq(spec.tier, "Boss", "tier preserved")
	assert_gt(spec.max_posture, 100.0, "boss posture scales from HP")
	assert_eq(spec.display_name, "Alpha Taros Rex", "display_name formatted")


func test_dual_tier_hardware_scaler_and_meta_quest_vr_preset() -> void:
	var scaler := HardwareScaler.new()
	track_node(scaler)
	var env := Environment.new()

	var q_sum: Dictionary = scaler.apply_profile_override(HardwareScaler.PROFILE_META_QUEST)
	assert_eq(String(q_sum.get("profile", "")), HardwareScaler.PROFILE_META_QUEST, "Meta Quest VR profile activates")
	assert_eq(Engine.max_fps, 90, "Meta Quest profile targets 90Hz cap")
	scaler.apply_environment_tuning(env)
	assert_false(env.glow_enabled, "Meta Quest disables heavy bloom for VR frame pacing")
	assert_false(env.ssao_enabled, "Meta Quest disables SSAO for mobile VR GPU budget")

	var fp_sum: Dictionary = scaler.apply_profile_override(HardwareScaler.PROFILE_FORWARD_PLUS)
	assert_eq(String(fp_sum.get("profile", "")), HardwareScaler.PROFILE_FORWARD_PLUS, "Forward+ tier activates")
	scaler.apply_environment_tuning(env)
	assert_true(env.glow_enabled, "Dedicated/Forward+ tier enables glow")
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES, "ACES filmic tonemap applied")

	scaler.apply_profile_override(HardwareScaler.PROFILE_INTEGRATED)
	assert_eq(Engine.max_fps, 60, "Integrated profile restores 60 FPS cap")


func test_world_navigation_mesh_and_enemy_nav_agent_rvo() -> void:
	var nav := WorldNavigationManager.new()
	track_child(nav)
	# Flat walkable plateau with a water hole at x < -12
	var poly_count: int = nav.build_region_from_height_callable(
		func(x: float, _z: float) -> float: return -2.0 if x < -12.0 else 2.0,
		Vector3.ZERO,
		24.0,
		6.0
	)
	assert_gt(poly_count, 10, "Walkable plateau generates NavMesh polygons")
	assert_lt(poly_count, 64, "Water region polygons are excluded from NavMesh")

	var enemy := EnemyEntity.new()
	track_child(enemy)
	enemy.position = Vector3(6.0, 2.0, 0.0)
	var agent := enemy.ensure_nav_agent()
	assert_not_null(agent, "EnemyEntity creates NavigationAgent3D")
	assert_true(agent.avoidance_enabled, "RVO obstacle avoidance is enabled")
	var steer: Vector3 = enemy.get_nav_steer_direction(Vector3(18.0, 2.0, 0.0))
	assert_gt(steer.length(), 0.9, "Nav steering returns normalized direction")


func test_authored_tscn_prefabs_instantiate_cleanly() -> void:
	var p_scene := ResourceLoader.load("res://scenes/entities/Player.tscn") as PackedScene
	var e_scene := ResourceLoader.load("res://scenes/entities/EnemyBase.tscn") as PackedScene
	var h_scene := ResourceLoader.load("res://scenes/ui/HUD.tscn") as PackedScene
	assert_not_null(p_scene, "Player.tscn loads as PackedScene")
	assert_not_null(e_scene, "EnemyBase.tscn loads as PackedScene")
	assert_not_null(h_scene, "HUD.tscn loads as PackedScene")

	var p_inst := p_scene.instantiate()
	var e_inst := e_scene.instantiate()
	var h_inst := h_scene.instantiate()
	track_node(p_inst)
	track_node(e_inst)
	track_node(h_inst)
	assert_true(p_inst is PlayerController, "Player.tscn instantiates PlayerController")
	assert_true(e_inst is EnemyEntity, "EnemyBase.tscn instantiates EnemyEntity")
	assert_not_null(e_inst.get_node_or_null("NavigationAgent3D"), "EnemyBase.tscn includes NavigationAgent3D")
	assert_true(h_inst is HUDController, "HUD.tscn instantiates HUDController")
