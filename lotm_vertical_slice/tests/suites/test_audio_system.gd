extends TarosTestSuite

const AudioManagerScript := preload("res://scripts/systems/audio_manager.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const FeedbackScript := preload("res://scripts/systems/combat_feedback_system.gd")


func suite_name() -> String:
	return "audio_system"


func test_audio_buses_present_and_configured() -> void:
	AudioManagerScript.ensure_audio_buses()
	var expected_buses: Array[String] = ["Master", "Music", "SFX", "Voice", "Ambient"]
	for bname in expected_buses:
		var idx: int = AudioServer.get_bus_index(bname)
		assert_gt(float(idx), -1.0, "audio bus exists: " + bname)
		if bname != "Master" and idx > 0:
			assert_eq(String(AudioServer.get_bus_send(idx)), "Master", "bus %s routes to Master" % bname)


func test_every_cue_resolves_to_existing_valid_ogg_and_plays() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	await await_frames(1)
	var cues: Array[String] = am.get_all_cue_names()
	assert_gt(float(cues.size()), 35.0, "comprehensive audio cue registry populated")

	var missing_files: Array[String] = []
	var invalid_streams: Array[String] = []
	var resolved_log: Array[String] = []

	for cue in cues:
		var paths: Array[String] = am.get_cue_paths(cue)
		if paths.is_empty():
			missing_files.append(cue + ":empty")
			continue
		for p in paths:
			if not FileAccess.file_exists(p):
				missing_files.append("%s -> %s" % [cue, p])
				continue
			var stream: AudioStream = am.load_audio_stream(p, cue.begins_with("music_") or cue.begins_with("ambient_"))
			if stream == null or stream.get_length() <= 0.0:
				invalid_streams.append("%s -> %s" % [cue, p])
				continue
			resolved_log.append("%s -> %s (%.2fs)" % [cue, p, stream.get_length()])

		if cue.begins_with("music_"):
			am.set_music_state(cue.trim_prefix("music_"), 0.2)
		elif cue.begins_with("ambient_"):
			am.set_ambient_zone(cue)
		else:
			var p2d: AudioStreamPlayer = am.play_sfx(cue)
			assert_not_null(p2d, "play_sfx returned player for cue: " + cue)
			var p3d: AudioStreamPlayer3D = am.play_sfx_3d(cue, Vector3(2.0, 1.0, -3.0))
			assert_not_null(p3d, "play_sfx_3d returned 3D player for cue: " + cue)

	am._process(0.05)
	assert_true(missing_files.is_empty(), "all cue files exist on disk: " + ", ".join(PackedStringArray(missing_files)))
	assert_true(invalid_streams.is_empty(), "all cue files decode as valid AudioStream: " + ", ".join(PackedStringArray(invalid_streams)))
	print("AUDIO_CUE_EVIDENCE (%d files across %d cues verified):" % [resolved_log.size(), cues.size()])
	for entry in resolved_log:
		print("  " + entry)


func test_all_creature_families_have_hurt_and_death_cues() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	await await_frames(1)
	var families: Array[String] = ["Beast", "Dragon", "Insect", "Aquatic", "Spirit", "Construct", "Oni / Yokai", "Reptile"]
	for fam in families:
		var norm: String = AudioManagerScript.normalize_creature_family(fam)
		var hurt_cue: String = "enemy_hurt_" + norm
		var death_cue: String = "enemy_death_" + norm
		assert_false(am.get_cue_paths(hurt_cue).is_empty(), "hurt cue exists for " + fam)
		assert_false(am.get_cue_paths(death_cue).is_empty(), "death cue exists for " + fam)
		am.play_enemy_hurt(fam, Vector3(1.0, 0.5, 2.0), true)
		am.play_enemy_death(fam, Vector3(1.0, 0.5, 2.0), true)
	assert_eq(am._sfx_3d_pool.size(), AudioManagerScript.POOL_3D_SIZE, "3D SFX pool initialized")


func test_music_crossfade_and_voice_ducking() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	await await_frames(1)
	am.set_music_state("title", 0.25)
	for _i in range(8):
		am._process(0.1)
	assert_eq(am.get_music_state(), "title", "music state transitions to title")
	var title_slot: int = am._music_active_slot
	assert_gt(am._music_weights[title_slot], 0.9, "active music slot fades up to full weight")

	am.set_music_state("boss", 0.25)
	assert_eq(am.get_music_state(), "boss", "music state transitions to boss")
	var boss_slot: int = am._music_active_slot
	assert_ne(boss_slot, title_slot, "crossfade switches to alternating music player slot")
	for _i in range(8):
		am._process(0.1)
	assert_gt(am._music_weights[boss_slot], 0.9, "new music slot fades up after crossfade")
	assert_lt(am._music_weights[title_slot], 0.05, "old music slot fades down after crossfade")

	am.play_voice("res://assets/audio/sfx/shrine_01.ogg", "Oracle", 0.0, 1.0, -5.0)
	assert_lt(am._music_duck_db, 0.0, "play_voice applies music ducking")
	am.stop_voice()
	assert_approx(am._music_duck_db, 0.0, 0.001, "stop_voice restores music ducking")


func test_pooled_3d_sfx_wraps_cleanly() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	await await_frames(1)
	for i in range(AudioManagerScript.POOL_3D_SIZE + 8):
		var p: AudioStreamPlayer3D = am.play_sfx_3d("footstep_stone", Vector3(float(i), 0.0, 0.0))
		assert_not_null(p, "3D pool allocates player on call %d" % i)
	assert_eq(am._sfx_3d_pool.size(), AudioManagerScript.POOL_3D_SIZE, "3D pool size stays bounded")


func test_settings_system_audio_volumes_drive_buses() -> void:
	AudioManagerScript.ensure_audio_buses()
	var ss: SettingsSystem = track_node(SettingsScript.new()) as SettingsSystem
	ss.master_volume = 0.8
	ss.music_volume = 0.5
	ss.sfx_volume = 0.6
	ss.voice_volume = 0.7
	ss.ambient_volume = 0.4
	ss.apply_all(null, null, null, null, null)

	var music_idx: int = AudioServer.get_bus_index("Music")
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	var voice_idx: int = AudioServer.get_bus_index("Voice")
	var amb_idx: int = AudioServer.get_bus_index("Ambient")
	assert_false(AudioServer.is_bus_mute(music_idx), "Music bus unmuted at 0.5")
	assert_approx(db_to_linear(AudioServer.get_bus_volume_db(music_idx)), 0.5, 0.02, "Music bus matches music_volume")
	assert_approx(db_to_linear(AudioServer.get_bus_volume_db(sfx_idx)), 0.6, 0.02, "SFX bus matches sfx_volume")
	assert_approx(db_to_linear(AudioServer.get_bus_volume_db(voice_idx)), 0.7, 0.02, "Voice bus matches voice_volume")
	assert_approx(db_to_linear(AudioServer.get_bus_volume_db(amb_idx)), 0.4, 0.02, "Ambient bus matches ambient_volume")

	ss.music_volume = 0.0
	ss.apply_all(null, null, null, null, null)
	assert_true(AudioServer.is_bus_mute(music_idx), "Music bus mutes at 0.0")


func test_combat_feedback_routes_through_audio_manager() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	var fb: CombatFeedbackSystem = track_child(FeedbackScript.new()) as CombatFeedbackSystem
	await await_frames(1)
	fb.setup(null, null)

	fb.register_hit(35.0, Vector3(1.0, 1.0, 1.0), false, "strike")
	assert_eq(am._last_played_cue, "hit", "light strike routes to hit cue")
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 1
	fb._process(0.016)

	fb.register_hit(85.0, Vector3(1.0, 1.0, 1.0), true, "finisher")
	assert_eq(am._last_played_cue, "crit", "heavy finisher routes to crit cue")
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 1
	fb._process(0.016)

	fb.trigger_parry_feedback(Vector3(1.0, 1.0, 1.0), true, 40.0)
	assert_eq(am._last_played_cue, "parry", "parry feedback routes to parry cue")
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 1
	fb._process(0.016)

	fb.trigger_shield_shatter_feedback(Vector3(1.0, 1.0, 1.0), 1.0)
	assert_eq(am._last_played_cue, "shield_shatter", "shield shatter routes to shield_shatter cue")
	fb._hit_stop_until_ms = Time.get_ticks_msec() - 1
	fb._process(0.016)


func test_weather_ambience_surface_footsteps_and_ui_hooks() -> void:
	var am: AudioManager = track_child(AudioManagerScript.new()) as AudioManager
	await await_frames(1)

	am.set_weather_ambience("RAIN", 7.0)
	assert_gt(am._ambient_rain_target, 0.5, "rain weather enables rain ambient target")
	am._process(0.5)
	assert_gt(am._ambient_rain_weight, 0.1, "rain ambient fades in")

	am.set_weather_ambience("WIND_GALE", 15.0)
	assert_approx(am._ambient_rain_target, 0.0, 0.01, "wind gale disables rain target")
	assert_gt(am._ambient_wind_target, 0.6, "wind gale enables strong wind target")
	am._process(0.5)
	assert_gt(am._ambient_wind_weight, 0.1, "wind ambient fades in")

	am.set_weather_ambience("CLEAR", 1.0)
	assert_approx(am._ambient_rain_target, 0.0, 0.01, "clear weather disables rain target")
	assert_approx(am._ambient_wind_target, 0.0, 0.01, "clear weather disables wind target")

	# Plaza stone footsteps
	assert_eq(am._detect_surface_footstep_cue(Vector3(0.0, 0.0, 10.0)), "footstep_stone", "plaza uses stone footsteps")
	# Grass footsteps outside plaza when unbound
	assert_eq(am._detect_surface_footstep_cue(Vector3(120.0, 2.0, 120.0)), "footstep_grass", "wilderness defaults to grass footsteps")

	# UI button auto-hooking via SceneTree node_added
	var btn := Button.new()
	btn.text = "Confirm Forge"
	track_child(btn)
	am._on_tree_node_added(btn)
	btn.pressed.emit()
	assert_eq(am._last_played_cue, "ui_confirm", "button press auto-routes confirm button to ui_confirm")

	var back_btn := Button.new()
	back_btn.text = "Back"
	track_child(back_btn)
	am._on_tree_node_added(back_btn)
	back_btn.pressed.emit()
	assert_eq(am._last_played_cue, "ui_back", "button press auto-routes back button to ui_back")

