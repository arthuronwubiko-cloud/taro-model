extends TarosTestSuite

## Regression suite for v1.8.0 Hackathon Critique fixes (F1, F2, F4, F5, F6, F7, F8, F9, U1, U4, U9, U11, U13, Creature Audit).


func suite_name() -> String:
	return "v180_critique_fixes"


func test_f1_manifest_in_data_folder_and_loads_core_items() -> void:
	assert_eq(Asset3DSpecRegistry.MANIFEST_PATH, "res://data/asset_3d_manifest.json", "manifest lives in export-included data/ directory")
	assert_true(FileAccess.file_exists(Asset3DSpecRegistry.MANIFEST_PATH), "manifest file exists at res://data/asset_3d_manifest.json")
	for asset_id: String in ["wpn_01", "itm_11", "hook_01"]:
		var spec: Dictionary = Asset3DSpecRegistry.get_spec(asset_id)
		assert_false(spec.is_empty(), "Asset3DSpecRegistry resolves %s without error" % asset_id)


func test_f2_bone_attachment_rebind_zero_errors() -> void:
	var rig := HumanoidRig.new()
	track_child(rig)
	rig.apply_appearance({"body_type": "Noble_Male_SimpleParted"})
	assert_true(rig.attach_head != null and rig.attach_head.bone_idx >= 0, "attach_head bound to valid bone")
	assert_true(rig.attach_right_hand != null and rig.attach_right_hand.bone_idx >= 0, "attach_right_hand bound to valid bone")
	rig.apply_appearance({"body_type": "Knight_Female"})
	assert_true(rig.attach_head != null and rig.attach_head.bone_idx >= 0, "attach_head remains bound after model swap")
	assert_true(rig.attach_chest != null and rig.attach_chest.bone_idx >= 0, "attach_chest remains bound after model swap")


func test_f4_f5_camera_spring_arm_and_coyote_jump_feel() -> void:
	var ply := PlayerController.new()
	track_child(ply)
	ply._build_player_visuals_and_camera()
	assert_true(ply.spring_arm != null, "SpringArm3D created")
	assert_true(ply.spring_arm.shape is SphereShape3D, "SpringArm3D uses SphereShape3D to prevent wall clipping")
	var sph: SphereShape3D = ply.spring_arm.shape as SphereShape3D
	assert_true(sph.radius >= 0.2, "SpringArm3D sphere radius >= 0.2m")
	assert_eq(ply.spring_arm.collision_mask, 1, "SpringArm3D collides with world layer 1")
	assert_true(PlayerController.COYOTE_TIME_SEC >= 0.10, "Coyote time configured")
	assert_true(PlayerController.JUMP_BUFFER_SEC >= 0.10, "Jump buffer configured")

	# F6: finishing a motion profile must not mutate a read-only Dictionary
	ply.active_motion_profile = CombatMotionProfiles.get_profile("sword", "melee")
	ply.motion_active = true
	ply.motion_duration = 0.05
	ply.motion_elapsed = 0.06
	ply._update_player_motion(0.016)
	assert_false(ply.motion_active, "motion completes cleanly")
	assert_true(ply.active_motion_profile.is_empty(), "active_motion_profile replaced without read-only clear error")


func test_f4_300_frame_pose_drift_bounded() -> void:
	var rig := HumanoidRig.new()
	track_child(rig)
	var anim := HumanoidAnimator.new()
	track_child(anim)
	anim.bind(rig)
	assert_true(anim.anim_tree != null and anim.anim_tree.active, "AnimationTree active on HumanoidAnimator")
	for i in range(300):
		var moving := (i % 60) < 30
		var vel := Vector3(0.0, 0.0, -5.0) if moving else Vector3.ZERO
		anim.update(0.016, {
			"velocity_local": vel,
			"max_speed": 8.0,
			"on_floor": true,
			"look_yaw": sin(float(i) * 0.05) * 0.35,
			"look_pitch": cos(float(i) * 0.04) * 0.2,
		})
	var spine_idx := rig.resolve_bone_index("Spine")
	assert_true(spine_idx >= 0, "Spine bone resolves")
	var spine_rot := rig.skeleton.get_bone_pose_rotation(spine_idx)
	assert_true(spine_rot.is_normalized(), "Spine quaternion remains normalized after 300 frames")
	assert_true(absf(spine_rot.get_angle()) < 1.2, "Spine rotation stays within rest-pose bounds (no limbo drift)")


func test_f7_headless_audio_and_tts_guard() -> void:
	assert_true(AudioManager.is_headless_audio(), "AudioManager detects headless/dummy audio")
	assert_false(AudioManager.tts_available(), "AudioManager disables OS TTS when headless or libspeechd absent")


func test_f8_hud_perf_panel_isolated_and_f9_singleplayer_route() -> void:
	var hud := HUDController.new()
	track_child(hud)
	hud._tl_cluster = VBoxContainer.new()
	hud.add_child(hud._tl_cluster)
	var gb := HUDGameplayBuilder.new()
	gb._build_vitals_cluster(hud)
	assert_true(hud.perf_stats_panel != null, "perf_stats_panel exists")
	assert_true(hud.perf_stats_panel.get_parent() != hud._tl_cluster, "F3 perf panel is no longer inside top-left player card cluster")
	assert_true(hud.perf_stats_panel.get_parent() is CanvasLayer, "F3 perf panel lives on its own CanvasLayer")
	assert_eq(HUDStarterMenu.singleplayer_entry_view(hud), "create", "F9: zero saves routes Singleplayer straight to Create World")


func test_u9_multiplayer_spawner_and_synchronizer() -> void:
	var net := OnlineCrossplayAndMobileSystem.new()
	track_child(net)
	net._ensure_replication_nodes()
	assert_true(net.player_spawner != null, "MultiplayerSpawner mounted on OnlineCrossplayAndMobileSystem")
	assert_true(net.replicated_players_root != null, "ReplicatedPlayers root mounted")
	var proxy := net.spawn_replicated_peer(2, "Scout", Vector3(4.0, 0.0, -3.0))
	assert_true(proxy != null, "NetworkedPlayerProxy spawned for peer 2")
	assert_true(proxy.synchronizer != null, "NetworkedPlayerProxy carries a MultiplayerSynchronizer")
	assert_true(proxy.synchronizer.replication_config != null, "MultiplayerSynchronizer has SceneReplicationConfig")
	proxy.apply_authoritative_state(Vector3(10.0, 1.0, -6.0), 1.25, "run_fwd")
	assert_eq(proxy.synced_position, Vector3(10.0, 1.0, -6.0), "proxy records authoritative position")
	assert_eq(proxy.synced_anim_state, "run_fwd", "proxy records authoritative animation state")
	net.despawn_replicated_peer(2)
	assert_true(net.get_replicated_peer(2) == null, "peer 2 despawned cleanly")


func test_u11_accessibility_settings_and_u13_proving_grounds_barrier() -> void:
	var ss := SettingsSystem.new()
	track_child(ss)
	assert_eq(ss.camera_shake_scale, 1.0, "camera_shake_scale default 1.0")
	assert_eq(ss.ui_scale_factor, 1.0, "ui_scale_factor default 1.0")

	var pg := TutorialProvingGrounds.new()
	track_child(pg)
	assert_true(TutorialProvingGrounds.BARRIER_SHADER_CODE.contains("fresnel"), "U13 barrier shader uses Fresnel edge shading")
	assert_false(TutorialProvingGrounds.BARRIER_SHADER_CODE.contains("hex_grid"), "U13 barrier shader no longer draws tiled yellow hex squares")


func test_creature_asset_library_all_34_species_scale_yaw_ground() -> void:
	assert_eq(CreatureAssetLibrary.SPECIES_MODELS.size(), 34, "all 34 creature species mapped")
	for species_var in CreatureAssetLibrary.SPECIES_MODELS.keys():
		var species: String = String(species_var)
		assert_true(CreatureAssetLibrary.has_species(species), "GLB exists for %s" % species)
		var target_sz := CreatureAssetLibrary.get_target_size(species)
		assert_true(target_sz >= 1.4 and target_sz <= 5.0, "%s target scale %.2fm in reasonable range" % [species, target_sz])
	assert_true(CreatureAssetLibrary.get_target_size("Alpha_Taros_Rex") > CreatureAssetLibrary.get_target_size("Cinder_Moth") * 2.0, "T-Rex is >2x larger than Cinder Moth")
	assert_eq(float(CreatureAssetLibrary.MODEL_YAW_OFFSET_DEG.get("q_dino_trex.glb", 0.0)), 180.0, "Quaternius glTF creature rotated 180 deg to face -Z")
