extends TarosTestSuite

const ThemeScript := preload("res://scripts/ui/taros_ui_theme.gd")
const ConstellationScript := preload("res://scripts/ui/skill_tree_constellation.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const HardwareScalerScript := preload("res://scripts/core/hardware_scaler.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")
const CommandScript := preload("res://scripts/systems/command_system.gd")
const CrossplayScript := preload("res://scripts/core/online_crossplay.gd")
const DialogueScript := preload("res://scripts/systems/dialogue_and_voice_system.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")


func suite_name() -> String:
	return "ui_hud_and_settings"


func test_taros_theme_wcag_contrast_touch_targets_and_pills() -> void:
	assert_gt(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_PARCHMENT, ThemeScript.COLOR_OBSIDIAN), 7.0, "parchment on obsidian passes WCAG AAA")
	assert_gt(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_TEXT_SECONDARY, ThemeScript.COLOR_OBSIDIAN), 4.5, "secondary text passes WCAG AA")
	assert_gt(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_TEXT_DISABLED, ThemeScript.COLOR_OBSIDIAN), 4.5, "disabled text passes WCAG AA")
	assert_gt(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_OBSIDIAN, ThemeScript.COLOR_BRASS), 4.5, "primary brass CTA passes WCAG AA")

	var btn: Button = track_node(Button.new()) as Button
	ThemeScript.style_button(btn, "primary", false)
	assert_true(btn.custom_minimum_size.y >= float(ThemeScript.MIN_TARGET_PX), "style_button enforces >=44px touch target")

	var pill_btn: Button = track_node(Button.new()) as Button
	ThemeScript.style_pill(pill_btn, ThemeScript.COLOR_BRASS, ThemeScript.COLOR_SLATE, true, false, 6)
	var pill_sb: StyleBoxFlat = pill_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_true(pill_sb != null and pill_sb.border_width_left >= 2 and pill_sb.border_color == ThemeScript.COLOR_BRASS_BRIGHT, "style_pill applies high-contrast border width and color")
	assert_eq(pill_btn.get_theme_color("font_color"), Color("#F5EFE2"), "style_pill applies high-contrast font color")


func test_constellation_layout_positions_all_nodes_without_overlap() -> void:
	var positions: Dictionary = ConstellationScript.compute_node_positions()
	assert_eq(positions.size(), SkillScript.NODES.size(), "constellation positions every skill tree node")
	var min_dist: float = 99999.0
	var pos_vals: Array = positions.values()
	for i in range(pos_vals.size()):
		for j in range(i + 1, pos_vals.size()):
			var d: float = (pos_vals[i] as Vector2).distance_to(pos_vals[j] as Vector2)
			if d < min_dist:
				min_dist = d
	assert_true(min_dist >= 32.0, "constellation maintains >=32px node spacing (min=%.1f)" % min_dist)


func test_core_loop_hud_positions_below_top_left_cluster() -> void:
	var loop: Node = track_node(CoreLoopScript.new())
	var hud: Node = track_child(HUDScript.new())
	hud._build_hud()
	hud.attach_core_loop(loop)
	hud.game_started = true
	loop.active = true
	hud._tl_cluster.position = Vector2(12.0, 10.0)
	hud._tl_cluster.size = Vector2(364.0, 320.0)
	hud._update_core_loop_visibility()
	assert_true(hud.loop_hud != null and hud.loop_hud.visible and hud.loop_hud.offset_top >= hud._tl_cluster.position.y + hud._tl_cluster.size.y + 12.0, "CoreLoopHUD clears _tl_cluster without overlap")


func test_macos_hidpi_hardware_scaler_clamps() -> void:
	var vp_retina: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp_retina.size = Vector2i(3360, 2100)
	var int_scale: float = HardwareScalerScript.compute_recommended_3d_scale(vp_retina, 1)
	var ded_scale: float = HardwareScalerScript.compute_recommended_3d_scale(vp_retina, 0)
	assert_in_range(int_scale, 0.55, 0.70, "integrated GPU Retina 3D scale clamped to [0.55, 0.70]")
	assert_in_range(ded_scale, 0.55, 0.72, "dedicated GPU Retina 3D scale clamped to [0.55, 0.72]")


func test_high_res_preset_commands_and_pooled_vfx_lights() -> void:
	var settings: Node = track_node(SettingsScript.new())
	assert_eq(settings.chunk_load_radius, 2, "normal baseline defaults to 5x5 chunk radius (2)")
	assert_true(settings.effects_mode == "Balanced" and settings.fps_cap_mode == "60 FPS" and settings.power_mode == "Balanced", "normal baseline defaults to Balanced 60 FPS")
	assert_true(settings.auto_render_scale, "auto_render_scale enabled for Retina HiDPI by default")

	var preset_msg: String = settings.apply_preset("high_res")
	assert_true(not preset_msg.is_empty() and settings.is_high_res_effects() and settings.get_vfx_scale_multiplier() > 1.3 and settings.get_vfx_emission_multiplier() > 3.0, "high_res preset enables High-Res Effects multipliers")

	var opt: Node = track_child(OptimizerScript.new())
	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	assert_true(opt.vfx_rings.size() == OptimizerScript.MAX_POOLED_VFX_NODES and opt.vfx_rings[0].mesh is TorusMesh, "prewarms TorusMesh shockwave rings")
	assert_eq(opt.vfx_lights.size(), OptimizerScript.MAX_POOLED_VFX_LIGHTS, "prewarms pooled OmniLight3D nodes")
	opt.activate_pooled_vfx(Vector3.ZERO, Color.CYAN, 1.5, 2.0, 0.25, true)
	var light_visible: bool = false
	for vl in opt.vfx_lights:
		if vl.visible:
			light_visible = true
			break
	assert_true(opt.vfx_rings[0].visible and light_visible, "hi_res pooled VFX activates shockwave ring and OmniLight3D")

	var cmd: Node = track_node(CommandScript.new())
	cmd.setup(null, null, null, null, null, opt, null, null, null, settings, null, null, null)
	settings.effects_mode = "Balanced"
	cmd.execute_command("/fx high_res")
	assert_eq(settings.effects_mode, "High-Res Effects", "/fx high_res enables High-Res Effects")
	settings.effects_mode = "Balanced"
	cmd.execute_command("/preset high_res")
	assert_eq(settings.effects_mode, "High-Res Effects", "/preset high_res enables High-Res Effects")


func test_settings_persistence_reset_moderation_and_respawn() -> void:
	var cfg_path: String = track_user_path("user://test_taros_settings_isolated.cfg")
	var rep_path: String = track_user_path("user://test_moderation_reports_isolated.log")

	var s1: Node = track_node(SettingsScript.new())
	s1.display_mode = "Borderless"
	s1.vsync_mode = "Adaptive"
	s1.fps_cap_mode = "90 FPS"
	s1.render_scale = 0.75
	s1.gamma_brightness = 1.25
	s1.fog_enabled = false
	s1.master_volume = 0.65
	s1.voice_volume = 0.55
	s1.ambient_whispers_enabled = false
	s1.ambient_volume = 0.30
	s1.voice_rate_scale = 1.15
	s1.subtitles_enabled = false
	s1.reduced_motion = true
	s1.high_contrast_hud = false
	s1.combat_cues_enabled = false
	s1.camera_shake_enabled = false
	s1.caption_text_size = 22
	s1.diagnostics_enabled = true
	s1.camera_distance = 6.2
	s1.camera_bob_strength = 0.25
	s1.shift_lock_enabled = false
	s1.show_minimap = false
	s1.show_controls_legend = false
	s1.show_crosshair = false
	s1.show_performance_stats = true
	s1.ui_scale = 1.15
	s1.auto_pause_in_menu = false
	s1.safe_chat_filter = false
	s1.streamer_privacy_mode = true
	s1.multiplayer_join_policy = "Everyone"
	s1.save_settings(cfg_path)

	var s2: Node = track_node(SettingsScript.new())
	s2.load_settings(cfg_path)
	assert_true(String(s2.display_mode) == "Borderless" and String(s2.vsync_mode) == "Adaptive" and String(s2.fps_cap_mode) == "90 FPS", "persists display, VSync, and FPS cap")
	assert_true(absf(float(s2.render_scale) - 0.75) < 0.01 and absf(float(s2.gamma_brightness) - 1.25) < 0.01 and not bool(s2.fog_enabled), "persists render scale, gamma, and fog toggle")
	assert_true(absf(float(s2.master_volume) - 0.65) < 0.01 and absf(float(s2.voice_volume) - 0.55) < 0.01 and absf(float(s2.ambient_volume) - 0.30) < 0.01, "persists audio channel volumes")
	assert_true(not bool(s2.ambient_whispers_enabled) and not bool(s2.subtitles_enabled) and bool(s2.reduced_motion) and s2.caption_text_size == 22, "persists accessibility flags and caption size")
	assert_true(not bool(s2.show_minimap) and not bool(s2.show_controls_legend) and not bool(s2.show_crosshair) and bool(s2.show_performance_stats), "persists HUD visibility flags")
	assert_true(not bool(s2.safe_chat_filter) and bool(s2.streamer_privacy_mode) and String(s2.multiplayer_join_policy) == "Everyone", "persists safety and privacy options")

	s2.reset_all_defaults()
	assert_true(String(s2.display_mode) == "Windowed" and is_equal_approx(float(s2.master_volume), 1.0) and bool(s2.safe_chat_filter) and String(s2.multiplayer_join_policy) == "Room Code Only", "reset_all_defaults restores shipped defaults")

	assert_eq(String(SettingsScript.filter_safe_text("Hello damn world", true)), "Hello *** world", "safe chat filter masks blocked words")
	assert_eq(String(SettingsScript.filter_safe_text("Hello damn world", false)), "Hello damn world", "disabled safe chat filter preserves text")

	var net: Node = track_node(CrossplayScript.new())
	var dlg: Node = track_node(DialogueScript.new())
	net.network_mode = "ONLINE_HOST"
	net.active_room_code = "TAROS-555111"
	net.connected_peers[42] = {"name": "RowdyGuest", "race": "Human"}
	assert_true(bool(net.toggle_mute_peer(42)) and bool(net.is_peer_muted(42)), "toggle_mute_peer mutes peer")
	assert_true(not bool(net.toggle_mute_peer(42)) and not bool(net.is_peer_muted(42)), "toggle_mute_peer unmutes peer")
	assert_true(bool(net.toggle_block_peer(42)) and bool(net.is_peer_blocked(42)) and bool(net.is_peer_muted(42)), "blocking peer marks blocked and muted")
	assert_true(bool(net.kick_peer(42)) and not net.connected_peers.has(42), "kick_peer removes target peer")

	var rep: Dictionary = net.submit_moderation_report("RowdyGuest", "Harassment / Chat Abuse", "Spamming hub chat", rep_path) as Dictionary
	assert_true(bool(rep.get("ok", false)) and FileAccess.file_exists(rep_path), "submit_moderation_report writes report to disk")
	net.disconnect_session()
	assert_true(String(net.network_mode) == "OFFLINE_SOLO" and String(net.active_room_code) == "", "disconnect_session resets to OFFLINE_SOLO")

	s1.voice_volume = 0.5
	s1.master_volume = 0.8
	s1.subtitles_enabled = false
	s1.apply_all(null, null, null, dlg, net)
	assert_true(absf(float(dlg.voice_volume) - 0.40) < 0.01 and not bool(dlg.subtitles_enabled), "apply_all syncs voice volume and subtitles")
	assert_eq(String(net.join_policy), "Everyone", "apply_all syncs join_policy")

	var p: Node = track_node(PlayerScript.new())
	var prog: Node = track_node(ProgressionScript.new())
	p.progression = prog
	prog.hp = 12.0
	p.respawn_position = Vector3(14.0, 3.0, -9.0)
	p.position = Vector3(240.0, 12.0, 90.0)
	var rmsg: String = String(p.respawn_character())
	assert_true(not rmsg.is_empty() and is_equal_approx(float(prog.hp), float(prog.max_hp)) and p.position.distance_to(Vector3(14.0, 3.0, -9.0)) < 0.01, "respawn_character heals player and moves to respawn_position")


func test_creator_hud_isolation_dialogue_minimap_and_log_dedup() -> void:
	var settings: Node = track_node(SettingsScript.new())
	for vp_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
		vp.size = vp_size
		var dlg: Node = track_child(DialogueScript.new(), vp)
		var loop: Node = track_node(CoreLoopScript.new())
		var wld: Node = track_child(WorldScript.new(), vp)
		var ply: Node = track_child(PlayerScript.new(), vp)
		var hud: Node = track_child(HUDScript.new(), vp)
		wld._init_noise_generators(1234)
		hud.world = wld
		hud.player = ply
		hud.dialogue_system = dlg
		hud.settings_system = settings
		hud._build_hud()
		hud._build_starter_menu()
		hud._build_subtitle_bar()
		hud.attach_core_loop(loop)
		hud.game_started = false
		hud._sync_gameplay_hud_visibility()
		await await_frames(2)

		assert_true(hud.start_panel != null and hud.start_panel.size.x <= 465.0, "Creator start_panel width <= 465px at %dx%d" % [vp_size.x, vp_size.y])
		assert_true(not hud._tl_cluster.visible and not hud.hb_panel.visible and not hud.bl_panel.visible and not hud.br_panel.visible and not hud.minimap_panel.visible and not hud.top_panel.visible, "gameplay HUD hidden during Creator at %dx%d" % [vp_size.x, vp_size.y])

		hud.game_started = true
		loop.active = true
		hud._sync_gameplay_hud_visibility()
		await await_frames(2)

		assert_true(hud.loop_hud != null and hud.loop_hud.size.x <= 350.0 and hud.loop_hud.size.y <= 165.0, "CoreLoopHUD compact <= 350x165px at %dx%d" % [vp_size.x, vp_size.y])

		if hud._hotbar_slot_labels.size() > 1:
			var slot_lbl: Label = hud._hotbar_slot_labels[1]
			slot_lbl.text = "[2] Dragonsteel Astral Blade [Mythic]"
			await await_frames(1)
			assert_true(slot_lbl.get_line_count() <= 1 and slot_lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and slot_lbl.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "hotbar label stays single-line with ellipsis at %dx%d" % [vp_size.x, vp_size.y])

		dlg.start_dialogue("test_dlg", [{"speaker": "Chronicler", "text": "The mist rises over Dawnlight Plaza while the gears turn below."}], false)
		if hud.interact_prompt_panel != null:
			hud.interact_prompt_panel.visible = false
		await await_frames(2)
		var sub_rect: Rect2 = hud.subtitle_panel.get_global_rect().abs()
		var hb_rect: Rect2 = hud.hb_panel.get_global_rect().abs()
		var bl_rect: Rect2 = hud.bl_panel.get_global_rect().abs()
		var br_rect: Rect2 = hud.br_panel.get_global_rect().abs()
		assert_true(hud.interact_prompt_panel == null or not hud.interact_prompt_panel.visible, "interact prompt stays hidden during dialogue at %dx%d" % [vp_size.x, vp_size.y])
		assert_true(not sub_rect.intersects(hb_rect) and not sub_rect.intersects(bl_rect) and not sub_rect.intersects(br_rect), "subtitle bar avoids overlapping HUD panels at %dx%d" % [vp_size.x, vp_size.y])

		hud._refresh_minimap_texture()
		assert_true(hud.minimap_image != null and hud.minimap_image.get_size() == Vector2i(96, 96), "minimap renders at 96x96 at %dx%d" % [vp_size.x, vp_size.y])
		if hud.minimap_image != null:
			var non_fog_px: int = 0
			var total_px: int = hud.minimap_image.get_width() * hud.minimap_image.get_height()
			var fog_c := Color(0.08, 0.10, 0.14)
			for my in range(hud.minimap_image.get_height()):
				for mx in range(hud.minimap_image.get_width()):
					var px_c: Color = hud.minimap_image.get_pixel(mx, my)
					if absf(px_c.r - fog_c.r) > 0.02 or absf(px_c.g - fog_c.g) > 0.02 or absf(px_c.b - fog_c.b) > 0.02:
						non_fog_px += 1
			var coverage: float = float(non_fog_px) / float(maxi(1, total_px))
			assert_gt(coverage, 0.60, "minimap renders >60%% terrain/water pixels at %dx%d" % [vp_size.x, vp_size.y])

		hud.event_lines.clear()
		hud._last_log_raw = ""
		hud._last_log_time_ms = 0
		hud._last_log_count = 0
		hud.push_log("Hit Mossback for 18 DMG")
		hud.push_log("Hit Mossback for 18 DMG")
		assert_true(hud.event_lines.size() == 1 and hud.event_lines[0].ends_with("(×2)"), "push_log coalesces rapid duplicate lines")
