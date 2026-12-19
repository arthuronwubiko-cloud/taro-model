extends TarosTestSuite

const WeatherScript := preload("res://scripts/systems/weather_crisis_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const AuraScript := preload("res://scripts/systems/aura_haki_system.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const CommandScript := preload("res://scripts/systems/command_system.gd")
const SaveManagerScript := preload("res://scripts/systems/save_manager.gd")


func suite_name() -> String:
	return "weather_and_vfx"


func test_weather_states_partition_and_cover_all_biomes() -> void:
	var union_count: int = WeatherScript.NORMAL_STATES.size() + WeatherScript.CRISIS_STATES.size()
	assert_eq(WeatherScript.ALL_STATES.size(), union_count, "ALL_STATES partitions cleanly into normal + crisis states")

	var missing_biomes: Array[String] = []
	for bname_var in WorldScript.BIOME_TERRAIN_PROFILES.keys():
		var bname: String = String(bname_var)
		if not WeatherScript.BIOME_WEATHER_WEIGHTS.has(bname) or not WeatherScript.BIOME_CRISIS_WEIGHTS.has(bname):
			missing_biomes.append(bname)
	assert_true(missing_biomes.is_empty(), "every biome has weather and crisis weight tables: " + ", ".join(PackedStringArray(missing_biomes)))


func test_weather_crisis_wind_chill_resonance_particles_and_save() -> void:
	var opt: Node = track_child(OptimizerScript.new())
	var settings: Node = track_node(SettingsScript.new())
	var prog: Node = track_node(ProgressionScript.new())
	var aura: Node = track_node(AuraScript.new())
	var wld: Node = track_child(WorldScript.new())
	var ply: Node = track_child(PlayerScript.new())
	var wth: Node = track_child(WeatherScript.new())
	var cmd: Node = track_node(CommandScript.new())
	var sm: Node = track_node(SaveManagerScript.new())

	wld.optimizer = opt
	wld.settings_system = settings
	wld.weather_system = wth
	ply.progression = prog
	ply.aura_haki = aura
	ply.weather_system = wth
	ply.ui_blocking_input = false
	wth.setup(wld, ply, opt, settings)
	cmd.setup(prog, null, null, wld, ply, opt, null, null, null, settings, aura, null, wth)
	sm.setup(opt, prog, null, null, null, null, aura, ply, cmd, null, null, null, wth)

	# 1. Highland Gale wind drift & grapple tether bow
	wth.set_weather("wind", 120.0, true)
	assert_gt(wth.get_wind_vector().length(), 9.9, "Highland Gale produces strong wind vector")
	assert_eq(wth.get_wind_drift_vector(false, false), Vector3.ZERO, "grounded player has zero wind drift")
	assert_gt(wth.get_wind_drift_vector(true, true).length(), 0.2, "gliding player experiences wind drift")
	assert_gt(ply.compute_grapple_wind_bow(Vector3.FORWARD, 18.0).length(), 0.01, "grapple tether bows in wind")

	# 2. Ash Blizzard stamina chill & Torch/Armament mitigation
	wth.set_weather("ash_blizzard", 135.0, true)
	var chill_raw: float = wth.get_stamina_recovery_multiplier(false, false)
	var chill_torch: float = wth.get_stamina_recovery_multiplier(true, false)
	var chill_both: float = wth.get_stamina_recovery_multiplier(true, true)
	assert_lt(chill_raw, 0.70, "Ash Blizzard reduces unmitigated stamina regen")
	assert_gt(chill_torch, chill_raw, "Torch partially mitigates Ash Blizzard chill")
	assert_approx(chill_both, 1.0, 0.001, "Torch + Armament fully mitigate Ash Blizzard chill")

	prog.stamina = 0.0
	ply.torch_enabled = false
	aura.armament_active = false
	ply.apply_weather_resource_regen(1.0)
	var stam_chilled: float = prog.stamina
	prog.stamina = 0.0
	ply.torch_enabled = true
	aura.armament_active = true
	ply.apply_weather_resource_regen(1.0)
	assert_gt(prog.stamina, stam_chilled + 5.0, "apply_weather_resource_regen applies chill mitigation")

	# 3. Astral Maelstrom spirituality resonance
	wth.set_weather("astral_maelstrom", 135.0, true)
	assert_approx(wth.get_spirit_regen_multiplier(), 1.15, 0.001, "Astral Maelstrom grants 1.15x spirituality resonance")
	prog.spirituality = 0.0
	ply.apply_weather_resource_regen(1.0)
	assert_approx(prog.spirituality, 3.45, 0.001, "Astral Maelstrom restores +15% spirituality per second")

	# 4. Particle budget scaling & reduced_motion lightning guard
	settings.particles_mode = "All"
	opt.is_8gb_hdd_profile_active = false
	var budget_high: Dictionary = wld.get_weather_particle_budget()
	opt.is_8gb_hdd_profile_active = true
	var budget_8gb: Dictionary = wld.get_weather_particle_budget()
	settings.particles_mode = "Off"
	var budget_off: Dictionary = wld.get_weather_particle_budget()
	assert_gt(int(budget_high.get("precip", 0)), int(budget_8gb.get("precip", 0)), "8GB HDD profile lowers particle budget")
	assert_eq(int(budget_off.get("precip", -1)), 0, "Particles Off sets precipitation budget to zero")

	settings.reduced_motion = true
	wth.trigger_lightning_flash(1.0)
	var atmos_rm: Dictionary = wth.get_atmosphere_state()
	assert_approx(float(atmos_rm.get("lightning_flash", 1.0)), 0.0, 0.001, "reduced_motion suppresses lightning flashes")
	settings.reduced_motion = false
	opt.is_8gb_hdd_profile_active = false
	settings.particles_mode = "All"

	# 5. /weather crisis command & SaveManager round-trip
	var crisis_msg: String = cmd.execute_command("/weather crisis")
	assert_true(not crisis_msg.is_empty() and wth.is_crisis_active() and is_equal_approx(wth.state_duration_sec, 135.0), "/weather crisis starts crisis with 135s duration")
	wth.set_weather("rain", 90.0, true)
	wth.surface_wetness = 0.62
	var payload: Dictionary = sm.build_payload()
	assert_true(payload.has("weather"), "SaveManager payload includes weather state")
	wth.set_weather("clear", 180.0, true)
	sm.apply_payload(payload)
	assert_true(wth.current_state == WeatherScript.STATE_RAIN and absf(wth.surface_wetness - 0.62) < 0.02, "SaveManager restores weather state and surface wetness")


func test_world_vfx_burst_pool_and_low_spark_shader_clamp() -> void:
	var opt: Node = track_child(OptimizerScript.new())
	var settings: Node = track_node(SettingsScript.new())
	var wld: Node = track_child(WorldScript.new())
	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	wld.optimizer = opt
	wld.settings_system = settings

	assert_eq(opt.vfx_node_pool.size(), OptimizerScript.MAX_POOLED_VFX_NODES, "VFX node pool prewarms up to cap")
	assert_true(opt.vfx_node_pool[0].mesh is QuadMesh and opt.vfx_glow_texture is GradientTexture2D, "pooled VFX binds QuadMesh and GradientTexture2D")

	opt._process(0.016)
	opt._process(0.016)
	assert_approx(opt.get_average_frame_ms(), 16.0, 0.05, "optimizer computes average frame time from _process samples")
	assert_true(opt.get_performance_metrics().has("tier"), "performance metrics report active tier")
	for _k in range(10):
		opt._process(0.030)
	assert_eq(opt.performance_tier, "Low", "sustained >19ms frames drop performance_tier to Low")

	wld.spawn_vfx_burst(Vector3.ZERO, Color(0.8, 0.6, 0.2), 1.4, true, Vector3.UP, false)
	assert_true(wld._spark_particles.is_empty() and wld._shader_vfx_pool.is_empty(), "include_extras=false conserves spark/ring pools")
	wld.spawn_vfx_burst(Vector3.ZERO, Color(0.8, 0.6, 0.2), 1.4, true, Vector3.UP, true)
	assert_true(not wld._spark_particles.is_empty() and not wld._shader_vfx_pool.is_empty(), "include_extras=true spawns sparks and shockwave ring")

	settings.effects_mode = "Low Spark"
	wld.spawn_slash_arc_vfx(Vector3.ZERO, Basis.IDENTITY, Color.WHITE, Color.PURPLE, 2.0, 0.28, 2.4, 0.18, false, 3.0)
	var slash_mat: ShaderMaterial = null
	for entry_var in wld._shader_vfx_pool:
		var entry_dict: Dictionary = entry_var as Dictionary
		var candidate_mat: ShaderMaterial = entry_dict.get("mat") as ShaderMaterial
		if float(entry_dict.get("timer", 0.0)) > 0.0 and candidate_mat != null and is_equal_approx(float(candidate_mat.get_shader_parameter("ring_mode")), 0.0):
			slash_mat = candidate_mat
			break
	assert_true(slash_mat != null and is_equal_approx(float(slash_mat.get_shader_parameter("low_spark_mode")), 1.0), "Low Spark mode sets low_spark_mode=1.0 on slash arc shader")


func test_optimizer_vfx_ring_buffer_wrap_on_exhaustion() -> void:
	var opt: Node = track_child(OptimizerScript.new())
	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()

	for i in range(OptimizerScript.MAX_POOLED_VFX_NODES):
		opt.activate_pooled_vfx(Vector3(float(i), 0.0, 0.0), Color.WHITE, 1.0, 1.0, 5.0)
	assert_eq(opt._vfx_cursor, 0, "cursor returns to 0 after exact pool capacity")

	opt.activate_pooled_vfx(Vector3(99.0, 0.0, 0.0), Color.RED, 1.0, 1.0, 5.0)
	assert_eq(opt._vfx_cursor, 1, "cursor wraps to 1 on first exhausted activation")
	opt.activate_pooled_vfx(Vector3(100.0, 0.0, 0.0), Color.BLUE, 1.0, 1.0, 5.0)
	assert_eq(opt._vfx_cursor, 2, "cursor advances to 2 on second exhausted activation")


func test_pathway_evolution_tiers_haki_gating_and_reduced_motion() -> void:
	var opt: Node = track_child(OptimizerScript.new())
	var prog: Node = track_node(ProgressionScript.new())
	var aura: Node = track_node(AuraScript.new())
	var wld: Node = track_child(WorldScript.new())
	var ply: Node = track_child(PlayerScript.new())
	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	ply.progression = prog
	ply.aura_haki = aura
	ply.world = wld
	ply._build_player_visuals_and_camera()

	# Body type preservation when omitted
	ply.set_body_type("female")
	ply.apply_appearance_by_keys({"race": "Human"})
	assert_eq(ply.body_type, "female", "apply_appearance_by_keys preserves body_type when omitted")
	ply.set_body_type("male")
	assert_true(ply.body_type == "male" and ply.right_shoulder != null and ply.right_shoulder.position.x > 0.37, "male body_type widens shoulder offset")

	# Pathway Evolution tiers (Seq 10 -> 1)
	prog.pathway = "Unawakened Mortal"
	prog.sequence_rank = 10
	ply.refresh_pathway_evolution_visuals(true)
	assert_eq(ply.get_evolution_vfx_tier(), 0, "Seq 10 maps to evolution tier 0")

	prog.pathway = "Seer of Fog"
	prog.sequence_rank = 8
	ply.apply_pathway_evolution_visuals("Seer of Fog", 8, 0.25)
	assert_true(ply.get_evolution_vfx_tier() == 1 and ply._evo_cuff_left != null and ply._evo_cuff_right != null, "Seq 8 activates tier 1 cuff trim")

	prog.sequence_rank = 5
	ply.apply_pathway_evolution_visuals("Seer of Fog", 5, 0.55)
	assert_true(ply.get_evolution_vfx_tier() == 2 and ply._evo_dorsal_crest != null and ply._evo_dorsal_crest.name == "DorsalSigilCrest", "Seq 5 activates tier 2 DorsalSigilCrest")

	prog.sequence_rank = 1
	ply.apply_pathway_evolution_visuals("Seer of Fog", 1, 0.90)
	assert_true(ply.get_evolution_vfx_tier() == 3 and ply._evo_halo_group != null and ply._evo_halo_group.name == "AstralHaloCrown", "Seq 1 activates tier 3 AstralHaloCrown")

	# reduced_motion evolution tick advances cleanly
	ply.reduced_motion = true
	var r0_before: float = ply._evo_halo_rings[0].rotation.z if not ply._evo_halo_rings.is_empty() else 0.0
	ply._process(0.1)
	var r0_after: float = ply._evo_halo_rings[0].rotation.z if not ply._evo_halo_rings.is_empty() else 0.0
	assert_true(not ply._evo_halo_rings.is_empty() and absf(r0_after - r0_before) > 0.0, "reduced_motion evolution tick advances halo ring cleanly")

	# Haki stage gating & appearance restoration
	aura.armament_unlocked = true
	aura.armament_active = true
	aura.armament_stage = 0
	ply._refresh_armament_aura_visual(0)
	assert_true(ply.left_hand.material_override == ply._armament_shader_mat and ply.left_arm.material_override != ply._armament_shader_mat, "Haki Stage 0 coats hands only")
	aura.armament_stage = 1
	ply._refresh_armament_aura_visual(1)
	assert_true(ply.left_forearm.material_override == ply._armament_shader_mat and ply.left_arm.material_override != ply._armament_shader_mat, "Haki Stage 1 coats forearms without upper arms")
	aura.armament_stage = 2
	ply._refresh_armament_aura_visual(2)
	assert_true(ply.left_arm.material_override == ply._armament_shader_mat and ply.right_arm.material_override == ply._armament_shader_mat, "Haki Stage 2 coats upper arms")

	var skin_keys: Array = GameCatalog.ARK_ANIME_SKIN_TONES.keys()
	var first_skin_key: String = String(skin_keys[0])
	ply.apply_appearance_by_keys({"skin_key": first_skin_key})
	var expected_col: Color = ply._floor_skin_srgb(GameCatalog.ARK_ANIME_SKIN_TONES[first_skin_key] as Color)
	var applied_col: Color = (ply.head_mesh.material_override as ShaderMaterial).get_shader_parameter("albedo_color") as Color
	assert_true(applied_col.is_equal_approx(expected_col), "apply_appearance_by_keys restores pre-Haki material before skin SSS assignment")
