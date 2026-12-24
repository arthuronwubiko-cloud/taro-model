class_name HUDSettingsPanel
extends RefCounted

## Builds and manages the Pause & Settings modal:
## General, Video, Audio, Controller, Session & Safety, Controls, and Credits (from res://data/credits.json).

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")

const TAB_DEFS: Array[Array] = [
	["general", "General"],
	["video", "Video"],
	["audio", "Audio"],
	["controller", "Controller"],
	["vr", "VR (Exp.)"],
	["session", "Session"],
	["controls", "Controls"],
	["credits", "Credits"]
]


static func build(hud: HUDController) -> void:
	hud.esc_menu_backdrop = ColorRect.new()
	hud.esc_menu_backdrop.name = "EscapeMenuBackdrop"
	hud.esc_menu_backdrop.visible = false
	hud.esc_menu_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.esc_menu_backdrop.color = Color(0.02, 0.03, 0.05, 0.58)
	hud.add_child(hud.esc_menu_backdrop)

	hud.settings_panel = PanelContainer.new()
	hud.settings_panel.visible = false
	hud.settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	hud.settings_panel.offset_left = -430.0
	hud.settings_panel.offset_right = 430.0
	hud.settings_panel.offset_top = -300.0
	hud.settings_panel.offset_bottom = 300.0

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_build_header_and_tabs(hud, root_v)
	var tab_host := Control.new()
	tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(tab_host)

	var tabs: Dictionary = _create_tab_containers(hud, tab_host)
	var sync_fns: Array[Callable] = []
	_build_general_tab(hud, tabs["general"] as VBoxContainer, sync_fns)
	_build_video_tab(hud, tabs["video"] as VBoxContainer, sync_fns)
	_build_audio_tab(hud, tabs["audio"] as VBoxContainer, sync_fns)
	_build_controller_tab(hud, tabs["controller"] as VBoxContainer)
	_build_vr_tab(hud, tabs["vr"] as VBoxContainer, sync_fns)
	_build_session_tab(hud, tabs["session"] as VBoxContainer, sync_fns)
	_build_controls_tab(tabs["controls"] as VBoxContainer)
	_build_credits_tab(hud, tabs["credits"] as VBoxContainer)
	_build_footer(hud, root_v)

	hud.settings_panel.add_child(root_v)
	hud.add_child(hud.settings_panel)

	hud._sync_settings_ui = func(): _run_settings_sync(hud, sync_fns)
	if hud.settings_system != null:
		hud.settings_system.settings_changed.connect(hud._sync_settings_ui)
	select_tab(hud, "general")


static func _build_header_and_tabs(hud: HUDController, root_v: VBoxContainer) -> void:
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "PAUSE & SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_display_font(title, 16, UITheme.COLOR_BRASS_BRIGHT)
	hdr.add_child(title)

	hud._settings_session_badge = Label.new()
	hud._settings_session_badge.text = "SOLO"
	hud._settings_session_badge.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	hdr.add_child(hud._settings_session_badge)

	hud._settings_close_x_btn = Button.new()
	hud._settings_close_x_btn.text = ""
	hud._settings_close_x_btn.tooltip_text = "Close [Esc]"
	hud._settings_close_x_btn.custom_minimum_size = Vector2(44.0, 44.0)
	UITheme.apply_button_icon(hud._settings_close_x_btn, "cross", 16)
	UITheme.style_button(hud._settings_close_x_btn, "danger", hud.settings_system != null and hud.settings_system.high_contrast_hud, 44.0)
	hud._settings_close_x_btn.pressed.connect(hud._close_all_panels)
	hdr.add_child(hud._settings_close_x_btn)
	root_v.add_child(hdr)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	hud._settings_tab_buttons.clear()
	hud._settings_tab_containers.clear()
	for pair: Array in TAB_DEFS:
		var tid: String = String(pair[0])
		var tb := Button.new()
		tb.text = String(pair[1])
		tb.clip_text = true
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = tid
		tb.pressed.connect(func(): select_tab(hud, key))
		tab_row.add_child(tb)
		hud._settings_tab_buttons[tid] = tb
	root_v.add_child(tab_row)
	root_v.add_child(HSeparator.new())


static func _create_tab_containers(hud: HUDController, tab_host: Control) -> Dictionary:
	var out: Dictionary = {}
	for pair: Array in TAB_DEFS:
		var tid: String = String(pair[0])
		var sc := ScrollContainer.new()
		sc.set_anchors_preset(Control.PRESET_FULL_RECT)
		sc.visible = (tid == "general")
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		sc.add_child(vb)
		tab_host.add_child(sc)
		hud._settings_tab_containers[tid] = sc
		out[tid] = vb
	return out


static func _add_slider(hud: HUDController, parent: Container, sync_fns: Array[Callable], fmt: String, mn: float, mx: float, st: float, getter: Callable, setter: Callable) -> void:
	var lbl := Label.new()
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.value = float(getter.call())
	lbl.text = fmt % sl.value
	sl.value_changed.connect(func(val: float):
		lbl.text = fmt % val
		setter.call(val)
		hud._apply_settings_now()
	)
	parent.add_child(lbl)
	parent.add_child(sl)
	sync_fns.append(func():
		var cur: float = float(getter.call())
		sl.set_value_no_signal(cur)
		lbl.text = fmt % cur
	)


static func _add_check(hud: HUDController, parent: Container, sync_fns: Array[Callable], text: String, getter: Callable, setter: Callable) -> void:
	var cb := CheckBox.new()
	cb.text = text
	cb.button_pressed = bool(getter.call())
	cb.toggled.connect(func(on: bool):
		setter.call(on)
		hud._apply_settings_now()
	)
	parent.add_child(cb)
	sync_fns.append(func(): cb.set_pressed_no_signal(bool(getter.call())))


static func _add_option(hud: HUDController, parent: Container, sync_fns: Array[Callable], prefix: String, items: Array[String], getter: Callable, setter: Callable) -> void:
	var opt := OptionButton.new()
	for it: String in items:
		opt.add_item(prefix + it)
	opt.selected = maxi(0, items.find(String(getter.call())))
	opt.item_selected.connect(func(idx: int):
		setter.call(items[idx])
		hud._apply_settings_now()
	)
	parent.add_child(opt)
	sync_fns.append(func(): opt.selected = maxi(0, items.find(String(getter.call()))))


static func _build_general_tab(hud: HUDController, gen_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	var pre_lbl := Label.new()
	pre_lbl.text = "Quick Performance & FX Presets:"
	gen_v.add_child(pre_lbl)
	var pre_row := HFlowContainer.new()
	pre_row.add_theme_constant_override("h_separation", 6)
	pre_row.add_theme_constant_override("v_separation", 6)
	for pdef: Array in [["Low Power Mode", "low_power"], ["Low Spark", "low_spark"], ["Balanced", "balanced"], ["Effect Mode", "effect"], ["High-Res FX", "high_res"], ["Ultra", "ultra"]]:
		var b := Button.new()
		b.text = String(pdef[0])
		var key: String = String(pdef[1])
		b.pressed.connect(func():
			if hud.settings_system != null:
				var msg: String = hud.settings_system.apply_preset(key)
				hud._apply_settings_now()
				hud.push_log(msg)
		)
		pre_row.add_child(b)
	gen_v.add_child(pre_row)
	gen_v.add_child(HSeparator.new())
	if hud.settings_system != null:
		_build_general_camera_and_hud(hud, gen_v, sync_fns)
	_build_general_creative_row(hud, gen_v)


static func _build_general_camera_and_hud(hud: HUDController, gen_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	var ss: SettingsSystem = hud.settings_system
	var cam_opt := OptionButton.new()
	for cv: String in SettingsSystem.CAMERA_VIEWS:
		cam_opt.add_item("Camera Mode [F5]: " + cv)
	cam_opt.selected = clampi(ss.camera_view, 0, SettingsSystem.CAMERA_VIEWS.size() - 1)
	cam_opt.item_selected.connect(func(idx: int):
		ss.camera_view = idx
		hud._apply_settings_now()
		if hud.game_started and hud.story_system != null:
			hud.story_system.unlock_achievement("new_perspective")
	)
	gen_v.add_child(cam_opt)
	sync_fns.append(func(): cam_opt.selected = clampi(ss.camera_view, 0, SettingsSystem.CAMERA_VIEWS.size() - 1))

	var kb_opt := OptionButton.new()
	kb_opt.add_item("Keyboard Layout: Standard RPG (E=Interact, Shift=Sprint, Ctrl=Crouch)")
	kb_opt.add_item("Keyboard Layout: Minecraft Classic (E=Inventory, Shift=Crouch, Ctrl=Sprint, R=Interact)")
	kb_opt.selected = 1 if ss.keyboard_preset == "minecraft" else 0
	kb_opt.item_selected.connect(func(idx: int):
		ss.keyboard_preset = "minecraft" if idx == 1 else "default"
		ss.apply_keyboard_preset(ss.keyboard_preset)
		hud._apply_settings_now()
		hud.push_log("Keyboard Layout: %s" % ("Minecraft Classic" if idx == 1 else "Standard RPG"))
	)
	gen_v.add_child(kb_opt)
	sync_fns.append(func(): kb_opt.selected = 1 if ss.keyboard_preset == "minecraft" else 0)

	_add_slider(hud, gen_v, sync_fns, "Camera Distance: %.1fm", 2.4, 8.0, 0.2, func(): return ss.camera_distance, func(v: float): ss.camera_distance = v)
	_add_slider(hud, gen_v, sync_fns, "Camera Shoulder Offset: %+.2fm", -1.1, 1.1, 0.05, func(): return ss.camera_shoulder_offset, func(v: float): ss.camera_shoulder_offset = v)
	_add_slider(hud, gen_v, sync_fns, "Mouse Sensitivity: %.2fx", 0.1, 3.0, 0.05, func(): return ss.mouse_sensitivity, func(v: float): ss.mouse_sensitivity = v)
	_add_slider(hud, gen_v, sync_fns, "ADS Mouse Sensitivity: %.2fx", 0.2, 1.5, 0.05, func(): return ss.mouse_ads_sensitivity, func(v: float): ss.mouse_ads_sensitivity = v)
	_add_slider(hud, gen_v, sync_fns, "Mouse Smoothing: %.0f%%", 0.0, 85.0, 5.0, func(): return ss.mouse_smoothing * 100.0, func(v: float): ss.mouse_smoothing = v / 100.0)
	_add_slider(hud, gen_v, sync_fns, "Controller Look Speed: %.2fx", 0.5, 4.0, 0.1, func(): return ss.controller_sensitivity, func(v: float): ss.controller_sensitivity = v)
	_add_slider(hud, gen_v, sync_fns, "Camera FOV: %.0f°", 60.0, 110.0, 1.0, func(): return ss.camera_fov, func(v: float): ss.camera_fov = v)
	_add_slider(hud, gen_v, sync_fns, "Camera Head-Bob: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.camera_bob_strength * 100.0, func(v: float): ss.camera_bob_strength = v / 100.0)

	var gen_checks := HFlowContainer.new()
	_add_check(hud, gen_checks, sync_fns, "Invert Mouse X", func(): return ss.invert_x, func(on: bool): ss.invert_x = on)
	_add_check(hud, gen_checks, sync_fns, "Invert Mouse Y", func(): return ss.invert_y, func(on: bool): ss.invert_y = on)
	_add_check(hud, gen_checks, sync_fns, "Shift-Lock [Left Shift / Alt]", func(): return ss.shift_lock_enabled, func(on: bool): ss.shift_lock_enabled = on)
	_add_check(hud, gen_checks, sync_fns, "Reduced Motion", func(): return ss.reduced_motion, func(on: bool): ss.reduced_motion = on)
	gen_v.add_child(gen_checks)

	var reset_cam_btn := Button.new()
	reset_cam_btn.text = "Reset Camera & Mouse to Defaults"
	reset_cam_btn.pressed.connect(func():
		ss.reset_camera_mouse_defaults()
		hud._apply_settings_now()
		hud._sync_settings_ui.call()
	)
	gen_v.add_child(reset_cam_btn)

	gen_v.add_child(HSeparator.new())
	var hud_grid := GridContainer.new()
	hud_grid.columns = 2
	_add_check(hud, hud_grid, sync_fns, "Show Live Minimap", func(): return ss.show_minimap, func(on: bool): ss.show_minimap = on)
	_add_check(hud, hud_grid, sync_fns, "Show First-Time Controls Tip", func(): return ss.show_controls_legend, func(on: bool): ss.show_controls_legend = on)
	_add_check(hud, hud_grid, sync_fns, "Show Center Crosshair", func(): return ss.show_crosshair, func(on: bool): ss.show_crosshair = on)
	_add_check(hud, hud_grid, sync_fns, "Show Performance Stats", func(): return ss.show_performance_stats, func(on: bool): ss.show_performance_stats = on)
	_add_check(hud, hud_grid, sync_fns, "High Contrast HUD", func(): return ss.high_contrast_hud, func(on: bool): ss.high_contrast_hud = on)
	_add_check(hud, hud_grid, sync_fns, "Combat Readability Cues", func(): return ss.combat_cues_enabled, func(on: bool): ss.combat_cues_enabled = on)
	_add_check(hud, hud_grid, sync_fns, "Camera Shake", func(): return ss.camera_shake_enabled, func(on: bool): ss.camera_shake_enabled = on)
	_add_slider(hud, hud_grid, sync_fns, "Camera Shake Intensity: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.camera_shake_scale * 100.0, func(v: float): ss.camera_shake_scale = v / 100.0)
	_add_slider(hud, hud_grid, sync_fns, "UI Scale: %.0f%%", 85.0, 135.0, 5.0, func(): return ss.ui_scale_factor * 100.0, func(v: float):
		ss.ui_scale_factor = v / 100.0
		if hud.get_tree() != null and hud.get_tree().root != null:
			hud.get_tree().root.content_scale_factor = clampf(ss.ui_scale_factor, 0.85, 1.35)
	)
	_add_check(hud, hud_grid, sync_fns, "Opt-In Local Diagnostics", func(): return ss.diagnostics_enabled, func(on: bool): ss.diagnostics_enabled = on)
	_add_check(hud, hud_grid, sync_fns, "Auto-Pause Solo in [Esc] Menu", func(): return ss.auto_pause_in_menu, func(on: bool): _on_auto_pause_toggled(hud, ss, on))
	_add_check(hud, hud_grid, sync_fns, "Directional Audio Captions", func(): return ss.directional_audio_captions, func(on: bool): ss.directional_audio_captions = on)
	gen_v.add_child(hud_grid)

	var a11y_row := HFlowContainer.new()
	a11y_row.add_theme_constant_override("h_separation", 8)
	_add_option(hud, a11y_row, sync_fns, "HUD Style: ", SettingsSystem.HUD_STYLES, func(): return ss.hud_style, func(v: String):
		ss.hud_style = v
		if hud.has_method("set_hud_style"):
			hud.call("set_hud_style", v)
	)
	_add_option(hud, a11y_row, sync_fns, "HUD Mode: ", SettingsSystem.HUD_MODES, func(): return ss.hud_mode, func(v: String): ss.hud_mode = v)
	_add_option(hud, a11y_row, sync_fns, "Colorblind Palette: ", SettingsSystem.COLORBLIND_MODES, func(): return ss.colorblind_mode, func(v: String): ss.colorblind_mode = v)
	gen_v.add_child(a11y_row)

	_add_slider(hud, gen_v, sync_fns, "HUD Scale: %.0f%%", 85.0, 135.0, 5.0, func(): return ss.ui_scale * 100.0, func(v: float): ss.ui_scale = v / 100.0)
	_add_slider(hud, gen_v, sync_fns, "HUD Opacity: %.0f%%", 40.0, 100.0, 5.0, func(): return ss.hud_opacity * 100.0, func(v: float): ss.hud_opacity = v / 100.0)
	_add_slider(hud, gen_v, sync_fns, "Caption Text Size: %.0fpx", 14.0, 24.0, 1.0, func(): return float(ss.caption_text_size), func(v: float): ss.caption_text_size = int(v))
	_add_slider(hud, gen_v, sync_fns, "Subtitle Background Opacity: %.0f%%", 35.0, 95.0, 5.0, func(): return ss.subtitle_bg_opacity * 100.0, func(v: float): ss.subtitle_bg_opacity = v / 100.0)
	_add_check(hud, gen_v, sync_fns, "Creative Mode (Double-Tap Space to Fly · [E]/[I] Spawn Menu)", func(): return ss.creative_mode, func(on: bool):
		ss.creative_mode = on
		if hud.combat != null:
			hud.combat.survival_active = not on
		if hud.get("skill_constellation") != null and (hud.get("skill_constellation") as Node).has_method("refresh"):
			(hud.get("skill_constellation") as Node).call("refresh")
		if hud.get("creative_inventory_panel") != null and not on and (hud.get("creative_inventory_panel") as Control).visible:
			(hud.get("creative_inventory_panel") as Control).visible = false
		hud.push_log("Creative Mode: %s" % ("ENABLED" if on else "DISABLED"))
	)


static func _on_auto_pause_toggled(hud: HUDController, ss: SettingsSystem, on: bool) -> void:
	ss.auto_pause_in_menu = on
	if hud.settings_panel != null and hud.settings_panel.visible and hud.game_started and hud.world != null and (hud.crossplay == null or hud.crossplay.network_mode == "OFFLINE_SOLO"):
		if not on and hud._paused_by_esc_menu:
			hud.world.is_paused = false
			hud._paused_by_esc_menu = false
		elif on and not hud.world.is_paused:
			hud.world.is_paused = true
			hud._paused_by_esc_menu = true
		update_header_and_footer(hud)


static func _build_general_creative_row(hud: HUDController, gen_v: VBoxContainer) -> void:
	var cr_row := HBoxContainer.new()
	hud.creative_pathway_opt = OptionButton.new()
	for pw: String in GameCatalog.ARCANE_PATHWAYS:
		if pw != "Unawakened Mortal":
			hud.creative_pathway_opt.add_item(pw)
	cr_row.add_child(hud.creative_pathway_opt)
	var switch_path_btn := Button.new()
	switch_path_btn.text = "Switch Pathway (Creative)"
	switch_path_btn.pressed.connect(func():
		if hud.player != null and not hud.player.creative_mode:
			hud.push_log("Enable Creative Mode above (or /gmc) to switch Pathways!")
			return
		if hud.progression != null:
			var chosen: String = hud.creative_pathway_opt.get_item_text(hud.creative_pathway_opt.selected)
			hud.progression.pathway = chosen
			if hud.progression.sequence_rank >= 10:
				hud.progression.sequence_rank = 9
			hud.progression.recompute_derived_pools()
			hud.progression.spirituality = hud.progression.max_spirituality
			if hud.combat != null:
				hud.combat.loadout_changed.emit()
			hud.progression.stats_changed.emit()
			hud.push_log("Pathway switched to [%s] (Seq %d)!" % [chosen, hud.progression.sequence_rank])
	)
	cr_row.add_child(switch_path_btn)
	gen_v.add_child(cr_row)

	var reset_all_btn := Button.new()
	reset_all_btn.text = "Reset All Settings to Defaults"
	reset_all_btn.pressed.connect(func():
		if hud.settings_system != null:
			hud.settings_system.reset_all_defaults()
			hud._apply_settings_now()
			hud.push_log("All settings reset to factory defaults.")
	)
	gen_v.add_child(reset_all_btn)


static func _build_video_tab(hud: HUDController, vid_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	if hud.settings_system == null:
		return
	var ss: SettingsSystem = hud.settings_system
	var disp_row := HFlowContainer.new()
	_add_option(hud, disp_row, sync_fns, "Display: ", SettingsSystem.DISPLAY_MODES, func(): return ss.display_mode, func(v: String): ss.display_mode = v)
	_add_option(hud, disp_row, sync_fns, "VSync: ", SettingsSystem.VSYNC_MODES, func(): return ss.vsync_mode, func(v: String): ss.vsync_mode = v)
	_add_option(hud, disp_row, sync_fns, "FPS Limit: ", SettingsSystem.FPS_CAPS, func(): return ss.fps_cap_mode, func(v: String): ss.fps_cap_mode = v)
	vid_v.add_child(disp_row)

	_add_slider(hud, vid_v, sync_fns, "3D Render Resolution Scale: %.0f%%", 50.0, 100.0, 5.0, func(): return ss.render_scale * 100.0, func(v: float): ss.render_scale = v / 100.0)
	_add_slider(hud, vid_v, sync_fns, "Brightness / Gamma: %.2f", 0.70, 1.60, 0.05, func(): return ss.gamma_brightness, func(v: float): ss.gamma_brightness = v)
	_add_slider(hud, vid_v, sync_fns, "Render Distance: %.0fm", 150.0, 1200.0, 50.0, func(): return ss.render_distance, func(v: float): ss.render_distance = v)
	_add_slider(hud, vid_v, sync_fns, "Chunk Loading Radius: %.0f chunks", 1.0, 6.0, 1.0, func(): return float(ss.chunk_load_radius), func(v: float): ss.chunk_load_radius = int(v))

	var fx_row := HFlowContainer.new()
	_add_option(hud, fx_row, sync_fns, "Particles: ", SettingsSystem.PARTICLES_MODES, func(): return ss.particles_mode, func(v: String): ss.particles_mode = v)
	_add_option(hud, fx_row, sync_fns, "FX: ", SettingsSystem.EFFECTS_MODES, func(): return ss.effects_mode, func(v: String): ss.effects_mode = v)
	_add_option(hud, fx_row, sync_fns, "Power: ", SettingsSystem.POWER_MODES, func(): return ss.power_mode, func(v: String): ss.power_mode = v)
	_add_option(hud, fx_row, sync_fns, "Shadows: ", SettingsSystem.SHADOWS_MODES, func(): return ss.shadows_mode, func(v: String): ss.shadows_mode = v)
	vid_v.add_child(fx_row)
	_add_check(hud, vid_v, sync_fns, "Enable Atmospheric Distance Fog", func(): return ss.fog_enabled, func(on: bool): ss.fog_enabled = on)


static func _build_audio_tab(hud: HUDController, aud_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	if hud.settings_system == null:
		return
	var ss: SettingsSystem = hud.settings_system
	_add_slider(hud, aud_v, sync_fns, "Master Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.master_volume * 100.0, func(v: float): ss.master_volume = v / 100.0)
	if ss.get("music_volume") != null:
		_add_slider(hud, aud_v, sync_fns, "Music Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return float(ss.get("music_volume")) * 100.0, func(v: float): ss.set("music_volume", v / 100.0))
	if ss.get("sfx_volume") != null:
		_add_slider(hud, aud_v, sync_fns, "SFX Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return float(ss.get("sfx_volume")) * 100.0, func(v: float): ss.set("sfx_volume", v / 100.0))
	_add_slider(hud, aud_v, sync_fns, "Dialogue / Cutscene Voice Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.voice_volume * 100.0, func(v: float): ss.voice_volume = v / 100.0)
	_add_slider(hud, aud_v, sync_fns, "Ambient Whisper Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.ambient_volume * 100.0, func(v: float): ss.ambient_volume = v / 100.0)
	_add_slider(hud, aud_v, sync_fns, "Voice Speech Rate: %.2fx", 0.75, 1.35, 0.05, func(): return ss.voice_rate_scale, func(v: float): ss.voice_rate_scale = v)
	_add_check(hud, aud_v, sync_fns, "Prefer Real Human Voice-Actor Clips", func(): return ss.prefer_real_human_voices, func(on: bool): ss.prefer_real_human_voices = on)
	_add_check(hud, aud_v, sync_fns, "Enable Spoken Cutscene & NPC Voices", func(): return ss.tts_voices_enabled, func(on: bool): ss.tts_voices_enabled = on)
	_add_check(hud, aud_v, sync_fns, "Enable Ambient NPC Chatter (Unprompted)", func(): return ss.ambient_npc_chatter_enabled, func(on: bool): ss.ambient_npc_chatter_enabled = on)
	_add_check(hud, aud_v, sync_fns, "Enable Ambient Biome Whispers", func(): return ss.ambient_whispers_enabled, func(on: bool): ss.ambient_whispers_enabled = on)
	_add_check(hud, aud_v, sync_fns, "Show Typewriter Dialogue Subtitles", func(): return ss.subtitles_enabled, func(on: bool): ss.subtitles_enabled = on)
	_build_voice_selector_section(hud, aud_v, sync_fns, ss)


static func _build_voice_selector_section(hud: HUDController, aud_v: VBoxContainer, sync_fns: Array[Callable], ss: SettingsSystem) -> void:
	aud_v.add_child(HSeparator.new())
	var hdr := Label.new()
	hdr.text = "PLAYER VOICE & CUSTOM SELF-VOICE PACKS"
	UITheme.apply_bold_font(hdr, 13, UITheme.COLOR_BRASS_BRIGHT)
	aud_v.add_child(hdr)

	var profile_ids: Array[String] = []
	var profile_opt := OptionButton.new()
	profile_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var profiles_raw: Array = []
	if hud.dialogue_system != null and hud.dialogue_system.has_method("get_player_voice_profiles"):
		profiles_raw = hud.dialogue_system.call("get_player_voice_profiles")
	if profiles_raw.is_empty():
		for pid: String in SettingsSystem.PLAYER_VOICE_PROFILES:
			profile_ids.append(pid)
			profile_opt.add_item("Voice: " + pid.replace("_", " ").capitalize())
	else:
		for p_item: Variant in profiles_raw:
			if p_item is Dictionary:
				var d: Dictionary = p_item as Dictionary
				var pid: String = String(d.get("id", "heroic_baritone"))
				var label_txt: String = String(d.get("label", d.get("name", pid.replace("_", " ").capitalize())))
				profile_ids.append(pid)
				profile_opt.add_item("Voice: " + label_txt)
			else:
				var pid_s: String = String(p_item)
				profile_ids.append(pid_s)
				profile_opt.add_item("Voice: " + pid_s.replace("_", " ").capitalize())
	profile_opt.selected = maxi(0, profile_ids.find(ss.player_voice_profile))
	profile_opt.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < profile_ids.size():
			ss.player_voice_profile = profile_ids[idx]
			hud._apply_settings_now()
			UITheme.play_ui_sfx("click", profile_opt)
	)
	aud_v.add_child(profile_opt)
	sync_fns.append(func():
		var ix: int = profile_ids.find(ss.player_voice_profile)
		if ix >= 0:
			profile_opt.selected = ix
	)

	_add_slider(hud, aud_v, sync_fns, "Player Voice Pitch: %.2fx", 0.80, 1.25, 0.05, func(): return ss.player_voice_pitch, func(v: float): ss.player_voice_pitch = v)

	var pack_opt := OptionButton.new()
	pack_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status_lbl := Label.new()
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	status_lbl.add_theme_font_size_override("font_size", 12)

	var rescan_packs := func() -> void:
		pack_opt.clear()
		var packs: Array = []
		var dir_path: String = "user://custom_voices/"
		if hud.dialogue_system != null:
			if hud.dialogue_system.has_method("scan_custom_voice_packs"):
				packs = hud.dialogue_system.call("scan_custom_voice_packs")
			if hud.dialogue_system.has_method("get_custom_voices_dir_path"):
				dir_path = String(hud.dialogue_system.call("get_custom_voices_dir_path"))
		pack_opt.add_item("Custom Pack: (None / Built-in Profile)")
		pack_opt.set_item_metadata(0, "")
		var sel_idx: int = 0
		for pk: Variant in packs:
			var pk_name: String = String(pk.get("name", pk.get("id", ""))) if pk is Dictionary else String(pk)
			if pk_name.is_empty():
				continue
			var item_idx: int = pack_opt.item_count
			pack_opt.add_item("Custom Pack: " + pk_name)
			pack_opt.set_item_metadata(item_idx, pk_name)
			if pk_name == ss.custom_voice_pack:
				sel_idx = item_idx
		pack_opt.selected = sel_idx
		status_lbl.text = "Drop .ogg / .wav clips (attack_1, heavy_1, dodge_1, hurt_1, greeting_1, victory_1) into:\n%s  (%d pack(s) found)" % [dir_path, packs.size()]

	pack_opt.item_selected.connect(func(idx: int):
		var meta: String = String(pack_opt.get_item_metadata(idx))
		ss.custom_voice_pack = meta
		if not meta.is_empty():
			ss.player_voice_profile = "custom_user"
		hud._apply_settings_now()
		hud._sync_settings_ui.call()
	)
	aud_v.add_child(pack_opt)
	rescan_packs.call()

	var btn_row := HFlowContainer.new()
	btn_row.add_theme_constant_override("h_separation", 8)
	btn_row.add_theme_constant_override("v_separation", 6)

	var preview_btn := Button.new()
	preview_btn.text = "Preview Voice"
	UITheme.apply_button_icon(preview_btn, "play", 16)
	UITheme.style_button(preview_btn, "primary", ss.high_contrast_hud)
	preview_btn.pressed.connect(func():
		UITheme.play_ui_sfx("click", preview_btn)
		if hud.dialogue_system == null:
			hud.push_log("Voice system not ready.")
			return
		if ss.player_voice_profile == "custom_user" and hud.dialogue_system.has_method("preview_custom_voice"):
			hud.dialogue_system.call("preview_custom_voice")
		elif hud.dialogue_system.has_method("preview_player_voice"):
			hud.dialogue_system.call("preview_player_voice", ss.player_voice_profile)
		hud.push_log("Previewing voice profile: %s" % ss.player_voice_profile)
	)
	btn_row.add_child(preview_btn)

	var rescan_btn := Button.new()
	rescan_btn.text = "Rescan Custom Voices"
	UITheme.style_button(rescan_btn, "secondary", ss.high_contrast_hud)
	rescan_btn.pressed.connect(func():
		UITheme.play_ui_sfx("click", rescan_btn)
		rescan_packs.call()
		hud.push_log("Rescanned user://custom_voices/.")
	)
	btn_row.add_child(rescan_btn)

	var open_folder_btn := Button.new()
	open_folder_btn.text = "Open Voices Folder"
	UITheme.style_button(open_folder_btn, "ghost", ss.high_contrast_hud)
	open_folder_btn.pressed.connect(func():
		UITheme.play_ui_sfx("click", open_folder_btn)
		var folder_path: String = ProjectSettings.globalize_path("user://custom_voices/")
		if hud.dialogue_system != null and hud.dialogue_system.has_method("get_custom_voices_dir_path"):
			folder_path = String(hud.dialogue_system.call("get_custom_voices_dir_path"))
		DirAccess.make_dir_recursive_absolute(folder_path)
		if DisplayServer.get_name() != "headless":
			OS.shell_open(folder_path)
		hud.push_log("Custom voices folder: %s" % folder_path)
	)
	btn_row.add_child(open_folder_btn)

	aud_v.add_child(btn_row)
	aud_v.add_child(status_lbl)


static func _build_controller_tab(hud: HUDController, v: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "CONTROLLER (Xbox / PlayStation / Switch Pro)"
	v.add_child(title)
	if hud.settings_system == null:
		var na := Label.new()
		na.text = "Controller settings unavailable."
		v.add_child(na)
		return
	var ss: SettingsSystem = hud.settings_system
	hud._pad_sync_fns.clear()
	_build_pad_look_section(hud, v, ss)
	_build_pad_deadzone_section(hud, v, ss)
	_build_pad_remap_section(hud, v, ss)
	var sync_all := func():
		for f: Callable in hud._pad_sync_fns:
			f.call()
		refresh_pad_rebind_labels(hud)
		var pads: PackedInt32Array = Input.get_connected_joypads()
		hud._pad_status_lbl.text = ("  Connected: %s (%s)" % [Input.get_joy_name(pads[0]), ss.get_prompt_style()]) if not pads.is_empty() else "  No controller detected."
	ss.settings_changed.connect(sync_all)
	sync_all.call()


static func _build_pad_look_section(hud: HUDController, v: VBoxContainer, ss: SettingsSystem) -> void:
	var top := HBoxContainer.new()
	var presets: Array[String] = []
	for pr: String in ControllerConfig.LAYOUT_PRESETS:
		presets.append(pr)
	presets.append("Custom")
	var preset_opt := OptionButton.new()
	for pr: String in presets:
		preset_opt.add_item("Layout: " + pr)
	preset_opt.selected = maxi(0, presets.find(ss.pad_layout_preset))
	preset_opt.item_selected.connect(func(idx: int):
		var chosen: String = presets[idx]
		if chosen != "Custom":
			ss.apply_controller_preset(chosen)
			hud._apply_settings_now()
			hud.push_log("Controller layout: %s" % chosen)
	)
	top.add_child(preset_opt)
	hud._pad_sync_fns.append(func(): preset_opt.selected = maxi(0, presets.find(ss.pad_layout_preset)))
	_add_option(hud, top, hud._pad_sync_fns, "Prompts: ", ControllerConfig.BUTTON_PROMPTS, func(): return ss.pad_button_prompts, func(val: String): ss.pad_button_prompts = val)
	v.add_child(top)

	_add_slider(hud, v, hud._pad_sync_fns, "Horizontal Look Sensitivity: %.2fx", 0.25, 4.0, 0.05, func(): return ss.pad_look_sens_x, func(val: float): ss.pad_look_sens_x = val)
	_add_slider(hud, v, hud._pad_sync_fns, "Vertical Look Sensitivity: %.2fx", 0.25, 4.0, 0.05, func(): return ss.pad_look_sens_y, func(val: float): ss.pad_look_sens_y = val)
	_add_slider(hud, v, hud._pad_sync_fns, "ADS Sensitivity Multiplier: %.2fx", 0.25, 1.5, 0.05, func(): return ss.pad_ads_sens, func(val: float): ss.pad_ads_sens = val)
	var inv_row := HFlowContainer.new()
	_add_check(hud, inv_row, hud._pad_sync_fns, "Invert Look X", func(): return ss.pad_invert_x, func(on: bool): ss.pad_invert_x = on)
	_add_check(hud, inv_row, hud._pad_sync_fns, "Invert Look Y", func(): return ss.pad_invert_y, func(on: bool): ss.pad_invert_y = on)
	_add_check(hud, inv_row, hud._pad_sync_fns, "Southpaw", func(): return ss.pad_southpaw, func(on: bool): ss.pad_southpaw = on)
	v.add_child(inv_row)


static func _build_pad_deadzone_section(hud: HUDController, v: VBoxContainer, ss: SettingsSystem) -> void:
	var curve_row := HFlowContainer.new()
	_add_option(hud, curve_row, hud._pad_sync_fns, "Curve: ", ControllerConfig.RESPONSE_CURVES, func(): return ss.pad_response_curve, func(val: String): ss.pad_response_curve = val)
	_add_option(hud, curve_row, hud._pad_sync_fns, "Aim Assist: ", ControllerConfig.AIM_ASSIST_LEVELS, func(): return ss.pad_aim_assist, func(val: String): ss.pad_aim_assist = val)
	v.add_child(curve_row)
	_add_slider(hud, v, hud._pad_sync_fns, "Left Stick Deadzone: %.2f", 0.0, 0.4, 0.01, func(): return ss.pad_left_deadzone, func(val: float): ss.pad_left_deadzone = val)
	_add_slider(hud, v, hud._pad_sync_fns, "Right Stick Deadzone: %.2f", 0.0, 0.4, 0.01, func(): return ss.pad_right_deadzone, func(val: float): ss.pad_right_deadzone = val)
	_add_slider(hud, v, hud._pad_sync_fns, "Outer Deadzone: %.2f", 0.7, 1.0, 0.01, func(): return ss.pad_outer_deadzone, func(val: float): ss.pad_outer_deadzone = val)
	_add_slider(hud, v, hud._pad_sync_fns, "Trigger Threshold: %.2f", 0.05, 0.9, 0.05, func(): return ss.pad_trigger_threshold, func(val: float): ss.pad_trigger_threshold = val)
	_add_check(hud, v, hud._pad_sync_fns, "Flip Bumpers & Triggers", func(): return ss.pad_flip_bumpers_triggers, func(on: bool):
		ss.pad_flip_bumpers_triggers = on
		refresh_pad_rebind_labels(hud)
	)
	var mode_row := HFlowContainer.new()
	_add_option(hud, mode_row, hud._pad_sync_fns, "Sprint: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_sprint_mode, func(val: String): ss.pad_sprint_mode = val)
	_add_option(hud, mode_row, hud._pad_sync_fns, "Crouch: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_crouch_mode, func(val: String): ss.pad_crouch_mode = val)
	_add_option(hud, mode_row, hud._pad_sync_fns, "Aim: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_aim_mode, func(val: String): ss.pad_aim_mode = val)
	v.add_child(mode_row)
	var vib_row := HBoxContainer.new()
	_add_check(hud, vib_row, hud._pad_sync_fns, "Vibration / Rumble", func(): return ss.pad_vibration_enabled, func(on: bool): ss.pad_vibration_enabled = on)
	var test_vib := Button.new()
	test_vib.text = "Test Vibration"
	test_vib.pressed.connect(func():
		if hud.player != null:
			hud.player.pad_rumble(0.6, 0.8, 0.35)
	)
	vib_row.add_child(test_vib)
	v.add_child(vib_row)
	_add_slider(hud, v, hud._pad_sync_fns, "Vibration Intensity: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.pad_vibration_strength * 100.0, func(val: float): ss.pad_vibration_strength = val / 100.0)


static func _build_pad_remap_section(hud: HUDController, v: VBoxContainer, ss: SettingsSystem) -> void:
	var rb_title := Label.new()
	rb_title.text = "BUTTON MAPPING — select an action, then press a controller button:"
	rb_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(rb_title)
	var grid := GridContainer.new()
	grid.columns = 2
	hud._pad_rebind_buttons.clear()
	for action in ControllerConfig.ACTIONS:
		var name_lbl := Label.new()
		name_lbl.text = String(ControllerConfig.ACTION_LABELS.get(action, action))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_lbl)
		var bind_btn := Button.new()
		bind_btn.custom_minimum_size = Vector2(220.0, 0.0)
		var act: String = String(action)
		bind_btn.pressed.connect(func():
			hud._pad_rebind_action = act
			refresh_pad_rebind_labels(hud)
		)
		grid.add_child(bind_btn)
		hud._pad_rebind_buttons[act] = bind_btn
	v.add_child(grid)

	var reset_row := HBoxContainer.new()
	var reset_btn := Button.new()
	reset_btn.text = "Reset Controller to Defaults"
	reset_btn.pressed.connect(func():
		ss.reset_controller_defaults()
		hud._pad_rebind_action = ""
		hud._apply_settings_now()
		hud.push_log("Controller settings reset.")
	)
	reset_row.add_child(reset_btn)
	hud._pad_status_lbl = Label.new()
	reset_row.add_child(hud._pad_status_lbl)
	v.add_child(reset_row)


static func _build_session_tab(hud: HUDController, ses_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	hud._session_info_label = Label.new()
	hud._session_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	ses_v.add_child(hud._session_info_label)

	var ses_btns := HFlowContainer.new()
	var copy_code_btn := Button.new()
	copy_code_btn.text = "Copy Room Code"
	copy_code_btn.pressed.connect(func():
		var code: String = hud.crossplay.active_room_code if hud.crossplay != null else ""
		if code.is_empty():
			hud.push_log("Offline Solo session.")
		else:
			DisplayServer.clipboard_set(code)
			hud.push_log("Room code copied.")
	)
	ses_btns.add_child(copy_code_btn)

	var copy_seed_btn := Button.new()
	copy_seed_btn.text = "Copy World Seed"
	copy_seed_btn.pressed.connect(func():
		var s: String = str(hud.world.world_seed if hud.world != null else WorldManager.DEFAULT_WORLD_SEED)
		DisplayServer.clipboard_set(s)
		hud.push_log("Copied World Seed [%s]." % s)
	)
	ses_btns.add_child(copy_seed_btn)

	var disc_btn := Button.new()
	disc_btn.text = "Disconnect Session"
	disc_btn.pressed.connect(func():
		if hud.crossplay != null:
			hud.crossplay.disconnect_session()
			rebuild_session_roster(hud)
			update_header_and_footer(hud)
			hud.push_log("Disconnected — now OFFLINE_SOLO.")
	)
	ses_btns.add_child(disc_btn)
	ses_v.add_child(ses_btns)

	if hud.settings_system != null:
		var ss: SettingsSystem = hud.settings_system
		var saf_row := HFlowContainer.new()
		_add_check(hud, saf_row, sync_fns, "Safe Chat Filter", func(): return ss.safe_chat_filter, func(on: bool): ss.safe_chat_filter = on)
		_add_check(hud, saf_row, sync_fns, "Streamer Privacy (Hide Codes)", func(): return ss.streamer_privacy_mode, func(on: bool):
			ss.streamer_privacy_mode = on
			rebuild_session_roster(hud)
			update_header_and_footer(hud)
		)
		_add_option(hud, saf_row, sync_fns, "Join Policy: ", SettingsSystem.JOIN_POLICIES, func(): return ss.multiplayer_join_policy, func(v: String): ss.multiplayer_join_policy = v)
		ses_v.add_child(saf_row)

	ses_v.add_child(HSeparator.new())
	hud._session_roster_vbox = VBoxContainer.new()
	ses_v.add_child(hud._session_roster_vbox)
	_build_report_form(hud, ses_v)


static func _build_report_form(hud: HUDController, ses_v: VBoxContainer) -> void:
	ses_v.add_child(HSeparator.new())
	var rep_lbl := Label.new()
	rep_lbl.text = "REPORT PLAYER OR ISSUE:"
	ses_v.add_child(rep_lbl)
	var rep_row := HBoxContainer.new()
	var rep_target := LineEdit.new()
	rep_target.placeholder_text = "Player name or area"
	rep_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_row.add_child(rep_target)
	var rep_reason := OptionButton.new()
	for rname: String in ["Harassment / Chat Abuse", "Cheating / Exploit", "Griefing", "Inappropriate Name", "Gameplay Bug"]:
		rep_reason.add_item(rname)
	rep_row.add_child(rep_reason)
	ses_v.add_child(rep_row)

	var rep_det_row := HBoxContainer.new()
	var rep_details := LineEdit.new()
	rep_details.placeholder_text = "Brief description..."
	rep_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_det_row.add_child(rep_details)
	var rep_submit := Button.new()
	rep_submit.text = "Submit Report"
	rep_submit.pressed.connect(func():
		var tgt: String = rep_target.text.strip_edges()
		if tgt.is_empty():
			tgt = "General / Realm"
		var rsn: String = rep_reason.get_item_text(rep_reason.selected)
		if hud.crossplay != null:
			hud.crossplay.submit_moderation_report(tgt, rsn, rep_details.text.strip_edges())
		rep_details.text = ""
		hud.push_log("Report recorded for [%s]." % tgt)
	)
	rep_det_row.add_child(rep_submit)
	ses_v.add_child(rep_det_row)


static func _build_vr_tab(hud: HUDController, vr_v: VBoxContainer, sync_fns: Array[Callable]) -> void:
	var hdr := Label.new()
	hdr.text = "VR / XR (Experimental — Oculus & OpenXR)"
	UITheme.apply_bold_font(hdr, 14, UITheme.COLOR_BRASS_BRIGHT)
	vr_v.add_child(hdr)

	var status_lbl := Label.new()
	status_lbl.name = "VRRuntimeStatusLabel"
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_color_override("font_color", Color(0.72, 0.90, 0.98))
	vr_v.add_child(status_lbl)

	var headsets_lbl := Label.new()
	headsets_lbl.name = "VRSupportedHeadsetsLabel"
	headsets_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	headsets_lbl.text = "Supported Headsets: Oculus / Meta Quest, Valve Index, HTC Vive, Pico & OpenXR"
	headsets_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	vr_v.add_child(headsets_lbl)

	var tip_lbl := Label.new()
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip_lbl.text = "Tip: Flat desktop mode starts automatically when no headset is active. To enter stereo VR on PC/Quest Link/SteamVR, launch with --xr-mode on."
	tip_lbl.add_theme_font_size_override("font_size", 12)
	tip_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	vr_v.add_child(tip_lbl)
	vr_v.add_child(HSeparator.new())

	if hud.settings_system == null:
		status_lbl.text = "Status: " + VRXRManager.DEFAULT_DESKTOP_STATUS
		return

	var ss: SettingsSystem = hud.settings_system
	var refresh_vr_status := func():
		var mgr: VRXRManager = (hud.player.vr_xr_manager if (hud.player != null and "vr_xr_manager" in hud.player) else null) as VRXRManager
		if mgr != null:
			status_lbl.text = "Status: " + mgr.runtime_status
		else:
			status_lbl.text = "Status: " + (VRXRManager.DEFAULT_DESKTOP_STATUS if ss.vr_enabled else VRXRManager.DISABLED_DESKTOP_STATUS)
	refresh_vr_status.call()
	sync_fns.append(refresh_vr_status)

	_add_check(hud, vr_v, sync_fns, "Enable VR / OpenXR Auto-Detection (Oculus / Meta Quest / SteamVR)", func(): return ss.vr_enabled, func(on: bool):
		ss.vr_enabled = on
		refresh_vr_status.call()
	)

	var opt_row := HFlowContainer.new()
	opt_row.add_theme_constant_override("h_separation", 8)
	opt_row.add_theme_constant_override("v_separation", 6)
	_add_option(hud, opt_row, sync_fns, "Locomotion: ", SettingsSystem.VR_LOCOMOTION_MODES, func(): return ss.vr_locomotion_mode, func(v: String): ss.vr_locomotion_mode = v)
	_add_option(hud, opt_row, sync_fns, "Turning: ", SettingsSystem.VR_TURN_MODES, func(): return ss.vr_turn_mode, func(v: String): ss.vr_turn_mode = v)
	_add_option(hud, opt_row, sync_fns, "Snap Angle (°): ", SettingsSystem.VR_SNAP_TURN_ANGLES, func(): return str(int(round(ss.vr_snap_turn_angle))), func(v: String): ss.vr_snap_turn_angle = float(v))
	vr_v.add_child(opt_row)

	var comfort_row := HFlowContainer.new()
	comfort_row.add_theme_constant_override("h_separation", 12)
	_add_check(hud, comfort_row, sync_fns, "Peripheral Comfort Vignette (Anti-Motion-Sickness)", func(): return ss.vr_comfort_vignette, func(on: bool): ss.vr_comfort_vignette = on)
	_add_check(hud, comfort_row, sync_fns, "Seated VR Mode (+0.35m Eye Lift)", func(): return ss.vr_seated_mode, func(on: bool): ss.vr_seated_mode = on)
	vr_v.add_child(comfort_row)

	_add_slider(hud, vr_v, sync_fns, "VR Eye Height Offset: %+.2fm", -0.50, 0.50, 0.05, func(): return ss.vr_height_offset, func(v: float): ss.vr_height_offset = v)
	_add_slider(hud, vr_v, sync_fns, "VR World Scale: %.2fx", 0.85, 1.15, 0.05, func(): return ss.vr_world_scale, func(v: float): ss.vr_world_scale = v)
	_add_slider(hud, vr_v, sync_fns, "World-Space VR HUD Distance: %.2fm", 1.20, 2.80, 0.10, func(): return ss.vr_hud_distance, func(v: float): ss.vr_hud_distance = v)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	var recenter_btn := Button.new()
	recenter_btn.name = "RecenterVRViewButton"
	recenter_btn.text = "Recenter VR View"
	recenter_btn.pressed.connect(func():
		var mgr: VRXRManager = (hud.player.vr_xr_manager if (hud.player != null and "vr_xr_manager" in hud.player) else null) as VRXRManager
		if mgr != null and mgr.recenter_vr_view():
			hud.push_log("VR HMD view & floating HUD recentered.")
		else:
			hud.push_log("VR Recenter queued (no active HMD session in Desktop Mode).")
	)
	btn_row.add_child(recenter_btn)

	var reset_vr_btn := Button.new()
	reset_vr_btn.name = "ResetVRDefaultsButton"
	reset_vr_btn.text = "Reset VR Comfort Defaults"
	reset_vr_btn.pressed.connect(func():
		ss.reset_vr_defaults()
		hud._apply_settings_now()
		hud.push_log("VR / OpenXR settings restored to comfort defaults.")
	)
	btn_row.add_child(reset_vr_btn)
	vr_v.add_child(btn_row)


static func _build_controls_tab(ctl_v: VBoxContainer) -> void:
	var kb_title := Label.new()
	kb_title.text = "KEYBINDS & CONTROLS (Toggle on-HUD tip anytime with [F1])"
	UITheme.apply_bold_font(kb_title, 13, UITheme.COLOR_BRASS_BRIGHT)
	ctl_v.add_child(kb_title)

	var kb_laptop := Label.new()
	kb_laptop.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_laptop.text = """=== KEYBOARD & MOUSE (Standard RPG / Minecraft Classic in General Tab) ===
• W / A / S / D — Move, steer Vehicles & Mounts, or fly in Creative Mode
• Move: WASD / Arrow Keys | Look: Mouse (or RMB-Drag when cursor free) | Standard: Shift=Sprint, Ctrl=Crouch | Minecraft: Shift=Crouch, Ctrl=Sprint, R=Interact
• Space — Jump / Double-Tap Space in Creative to Fly / Advance Dialogue
• LMB — Attack, Shoot, Grappling Hook, or Build | RMB — Aim (ADS) / Aim-Glide
• Middle-Click or L — Target Lock-On | 1-9 / Wheel — Hotbar, Fruits & Spyglass | Left Alt — Shift-Lock
• Z / X / Shift+C — Pathway Skills | Shift+V — Bloodline | V — Meditate | F — Parry | Q — Dodge
• H / Shift+H — Armament / Observation Aura | B — Torch | Shift+B — Build Mode | G / U — Blink / Anchor
• E — Interact (or Creative/Inventory Menu when clear / Minecraft preset) | I — Inventory & Workshop
• F1 — HUD Tip | F3 — Coords & FPS | F4 — Spyglass | F5 — Camera | F6 — Creature Finder
• Tab — Radial Wheel | C — Stats | M — Map | J — Journal & Achievements | N — Skill Tree | T / / — Chat & Cmds | Esc/O — Settings"""
	ctl_v.add_child(kb_laptop)
	ctl_v.add_child(HSeparator.new())

	var kb_pad := Label.new()
	kb_pad.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_pad.text = """=== CONTROLLER (Xbox / PlayStation / Switch Pro) ===
• Left Stick — Move | L3 — Sprint | Right Stick — Camera | R3 — Dodge Roll
• A / Cross — Jump | B / Circle — Crouch / Close | X / Square — Interact | Y / Triangle — Parry
• RT / R2 — Primary Action | LT / L2 — Aim & Glide | LB / RB — Cycle Hotbar
• D-Pad Left/Up/Right — Skills Z/X/C | D-Pad Down — Bloodline Ability V
• Start/Options — Stats & Quick Actions | Back/Share — Map"""
	ctl_v.add_child(kb_pad)
	ctl_v.add_child(HSeparator.new())

	var kb_vr := Label.new()
	kb_vr.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_vr.text = """=== VR / OPENXR (Oculus / Meta Quest Touch, Valve Index, HTC Vive, Pico) ===
• Left Stick / Pad — Smooth Locomotion or Parabolic Teleport Arc | Right Stick / Pad — Snap / Smooth Turn
• Right Trigger — Primary Attack & Laser UI Click | Left Trigger / Grip — Interact & Grappling Hook
• A / X — Jump | B / Right Grip — Dodge & Parry | Y / R3 — Radial Quick Wheel | Menu / L3 — Pause & VR Settings"""
	ctl_v.add_child(kb_vr)


static func _build_credits_tab(hud: HUDController, cred_v: VBoxContainer) -> void:
	var hdr := Label.new()
	hdr.text = "CREDITS & THIRD-PARTY LICENSES"
	UITheme.apply_display_font(hdr, 14, UITheme.COLOR_BRASS_BRIGHT)
	cred_v.add_child(hdr)

	var cred_lbl := Label.new()
	cred_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	cred_lbl.add_theme_font_size_override("font_size", 12)
	hud._credits_body_label = cred_lbl
	cred_v.add_child(cred_lbl)
	refresh_credits_text(hud)


static func refresh_credits_text(hud: HUDController) -> void:
	if hud._credits_body_label == null:
		return
	var path: String = "res://data/credits.json"
	if not FileAccess.file_exists(path):
		hud._credits_body_label.text = "Legends of the Taros: The Day Has Come\nPowered by Godot Engine 4.3 (MIT License)."
		return
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed_var: Variant = JSON.parse_string(raw)
	if not (parsed_var is Dictionary):
		hud._credits_body_label.text = "Legends of the Taros: The Day Has Come"
		return
	var data: Dictionary = parsed_var as Dictionary
	var lines: PackedStringArray = PackedStringArray()
	var core_arr: Array = data.get("core_credits", []) as Array
	for item_v in core_arr:
		var item: Dictionary = item_v as Dictionary
		lines.append("• %s — %s (%s)" % [String(item.get("role", "")), String(item.get("credit", "")), String(item.get("license", ""))])

	var tp_arr: Array = data.get("third_party_assets", []) as Array
	if not tp_arr.is_empty():
		lines.append("")
		lines.append("THIRD-PARTY ASSETS (%d):" % tp_arr.size())
		for a_v in tp_arr:
			var a: Dictionary = a_v as Dictionary
			var title_s: String = String(a.get("title", a.get("asset_id", "")))
			var owner_s: String = String(a.get("creator_or_owner", ""))
			var site_s: String = String(a.get("website_name", ""))
			var lic_s: String = String(a.get("license_name", ""))
			lines.append("• [%s] %s — %s (%s) · %s" % [String(a.get("category", "asset")).to_upper(), title_s, owner_s, site_s, lic_s])
	hud._credits_body_label.text = "\n".join(lines)


static func _build_footer(hud: HUDController, root_v: VBoxContainer) -> void:
	root_v.add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	hud._resume_menu_btn = Button.new()
	hud._resume_menu_btn.text = "Resume Game [Esc]"
	hud._resume_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._resume_menu_btn.pressed.connect(hud._close_all_panels)
	foot.add_child(hud._resume_menu_btn)

	hud._save_world_btn = Button.new()
	hud._save_world_btn.text = "Save World"
	hud._save_world_btn.pressed.connect(func():
		if hud.save_manager != null:
			hud.save_manager.save_game("manual")
		else:
			hud.push_log("Save system unavailable.")
	)
	foot.add_child(hud._save_world_btn)

	hud._reset_char_btn = Button.new()
	hud._reset_char_btn.text = "Reset Character"
	hud._reset_char_btn.pressed.connect(func():
		if not hud._confirm_reset_char:
			hud._confirm_reset_char = true
			hud._reset_char_btn.text = "Confirm Reset?"
			return
		hud._reset_footer_confirms()
		if hud.player != null:
			hud.player.respawn_character()
		hud._close_all_panels()
	)
	foot.add_child(hud._reset_char_btn)

	hud._return_title_btn = Button.new()
	hud._return_title_btn.text = "Return to Title"
	hud._return_title_btn.pressed.connect(func():
		if not hud._confirm_return_title:
			hud._confirm_return_title = true
			hud._return_title_btn.text = "Confirm Title?"
			return
		hud._return_to_title_screen()
	)
	foot.add_child(hud._return_title_btn)

	hud._quit_game_btn = Button.new()
	hud._quit_game_btn.text = "Quit Game"
	hud._quit_game_btn.pressed.connect(func():
		if not hud._confirm_quit_game:
			hud._confirm_quit_game = true
			hud._quit_game_btn.text = "Confirm Quit?"
			return
		if hud.world != null and hud.world.region_store != null:
			hud.world.region_store.flush_all_dirty()
		if hud.settings_system != null:
			hud.settings_system.save_settings()
		if hud.save_manager != null and hud.game_started:
			hud.save_manager.save_game("auto", true)
		hud.get_tree().quit()
	)
	foot.add_child(hud._quit_game_btn)
	root_v.add_child(foot)


static func select_tab(hud: HUDController, tab_id: String) -> void:
	var target_id: String = tab_id if hud._settings_tab_containers.has(tab_id) else "general"
	hud._active_settings_tab = target_id
	for k in hud._settings_tab_containers.keys():
		var cont: Control = hud._settings_tab_containers[k] as Control
		if cont != null:
			cont.visible = (String(k) == target_id)
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	for pair: Array in TAB_DEFS:
		var tid: String = String(pair[0])
		var btn: Button = hud._settings_tab_buttons.get(tid, null) as Button
		if btn != null:
			var is_sel: bool = (tid == target_id)
			var base: String = String(pair[1])
			btn.text = ("● " + base) if is_sel else base
			UITheme.style_pill(btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_sel, 6)
	if target_id == "session":
		rebuild_session_roster(hud)
	elif target_id == "credits":
		refresh_credits_text(hud)
	update_header_and_footer(hud)


static func update_header_and_footer(hud: HUDController) -> void:
	if hud._settings_session_badge != null:
		var seed_v: int = hud.world.world_seed if hud.world != null else WorldManager.DEFAULT_WORLD_SEED
		if hud.crossplay == null or hud.crossplay.network_mode == "OFFLINE_SOLO":
			hud._settings_session_badge.text = "SOLO · Seed %d%s" % [seed_v, " · PAUSED" if hud._paused_by_esc_menu else ""]
		else:
			var hide_code: bool = hud.settings_system != null and hud.settings_system.streamer_privacy_mode
			var code_disp: String = "[HIDDEN]" if hide_code else hud.crossplay.active_room_code
			hud._settings_session_badge.text = "%s · Room %s · %d Peers" % [hud.crossplay.network_mode, code_disp, hud.crossplay.connected_peers.size()]
	if hud._resume_menu_btn != null:
		hud._resume_menu_btn.text = "Back to Title [Esc]" if not hud.game_started else "Resume Game [Esc]"
	if hud._save_world_btn != null:
		hud._save_world_btn.disabled = not hud.game_started
	if hud._reset_char_btn != null:
		hud._reset_char_btn.disabled = not hud.game_started
	if hud._return_title_btn != null:
		hud._return_title_btn.disabled = not hud.game_started


static func rebuild_session_roster(hud: HUDController) -> void:
	if hud._session_info_label != null:
		var seed_v: int = hud.world.world_seed if hud.world != null else WorldManager.DEFAULT_WORLD_SEED
		var mode_v: String = hud.crossplay.network_mode if hud.crossplay != null else "OFFLINE_SOLO"
		var hide_code: bool = hud.settings_system != null and hud.settings_system.streamer_privacy_mode
		var code_v: String = "[HIDDEN]" if hide_code else (hud.crossplay.active_room_code if (hud.crossplay != null and not hud.crossplay.active_room_code.is_empty()) else "None (Solo)")
		hud._session_info_label.text = "Mode: %s | Room: %s | Seed: %d | Peers: %d" % [mode_v, code_v, seed_v, hud.crossplay.connected_peers.size() if hud.crossplay != null else 0]
	if hud._session_roster_vbox == null:
		return
	for c in hud._session_roster_vbox.get_children():
		c.queue_free()
	var local_lbl := Label.new()
	var cname: String = hud.progression.character_name if hud.progression != null else "Traveler"
	var crace: String = hud.progression.race_name if hud.progression != null else "Human"
	var cpath: String = hud.progression.pathway if hud.progression != null else "Unawakened Mortal"
	local_lbl.text = "• [YOU] %s (%s · %s)" % [cname, crace, cpath]
	hud._session_roster_vbox.add_child(local_lbl)
	if hud.crossplay == null or hud.crossplay.connected_peers.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No remote players connected. Host or join via [M] Map."
		hud._session_roster_vbox.add_child(empty_lbl)
		return
	var hc: bool = hud.settings_system != null and hud.settings_system.high_contrast_hud
	var is_host: bool = hud.crossplay.network_mode == "ONLINE_HOST"
	for pid_raw in hud.crossplay.connected_peers.keys():
		var pid: int = int(pid_raw)
		var pinfo: Dictionary = hud.crossplay.connected_peers[pid_raw] as Dictionary
		_add_peer_roster_row(hud, pid, pinfo, is_host, hc)
	hud._enforce_min_hit_targets(hud._session_roster_vbox)


static func _add_peer_roster_row(hud: HUDController, pid: int, pinfo: Dictionary, is_host: bool, hc: bool) -> void:
	var pname: String = String(pinfo.get("name", "Traveler_%d" % pid))
	var row := HBoxContainer.new()
	var plbl := Label.new()
	plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plbl.text = "• Peer #%d: %s (%s)%s%s" % [pid, pname, String(pinfo.get("race", "Human")), " [MUTED]" if hud.crossplay.is_peer_muted(pid) else "", " [BLOCKED]" if hud.crossplay.is_peer_blocked(pid) else ""]
	row.add_child(plbl)
	var mute_btn := Button.new()
	mute_btn.text = "Unmute" if hud.crossplay.is_peer_muted(pid) else "Mute"
	UITheme.style_button(mute_btn, "secondary", hc, 88.0)
	mute_btn.pressed.connect(func(): hud.crossplay.toggle_mute_peer(pid))
	row.add_child(mute_btn)
	var block_btn := Button.new()
	block_btn.text = "Unblock" if hud.crossplay.is_peer_blocked(pid) else "Block"
	UITheme.style_button(block_btn, "secondary", hc, 88.0)
	block_btn.pressed.connect(func(): hud.crossplay.toggle_block_peer(pid))
	row.add_child(block_btn)
	if is_host:
		var kick_btn := Button.new()
		kick_btn.text = "Kick"
		UITheme.style_button(kick_btn, "danger", hc, 76.0)
		kick_btn.pressed.connect(func():
			if hud.crossplay.kick_peer(pid):
				hud.push_log("Kicked %s." % pname)
		)
		row.add_child(kick_btn)
	hud._session_roster_vbox.add_child(row)


static func pad_button_label(hud: HUDController, btn: int) -> String:
	var style: String = hud.settings_system.get_prompt_style() if hud.settings_system != null else "Xbox"
	if hud.settings_system != null and hud.settings_system.pad_flip_bumpers_triggers:
		var trig: Array[String] = ControllerConfig.trigger_names(style)
		if btn == int(JOY_BUTTON_LEFT_SHOULDER):
			return trig[0]
		if btn == int(JOY_BUTTON_RIGHT_SHOULDER):
			return trig[1]
	return ControllerConfig.button_name(btn, style)


static func refresh_pad_rebind_labels(hud: HUDController) -> void:
	if hud.settings_system == null:
		return
	for action in hud._pad_rebind_buttons.keys():
		var b: Button = hud._pad_rebind_buttons[action] as Button
		if String(action) == hud._pad_rebind_action:
			b.text = "Press a button… (Esc = cancel)"
		else:
			b.text = pad_button_label(hud, int(hud.settings_system.pad_bindings.get(action, ControllerConfig.UNBOUND)))


static func handle_rebind_input(hud: HUDController, event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_ESCAPE:
			hud._pad_rebind_action = ""
		elif kev.keycode == KEY_BACKSPACE or kev.keycode == KEY_DELETE:
			hud.settings_system.rebind_pad_action(hud._pad_rebind_action, ControllerConfig.UNBOUND)
			hud._pad_rebind_action = ""
			hud._apply_settings_now()
		refresh_pad_rebind_labels(hud)
		hud.get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		var jv := event as InputEventJoypadButton
		var btn: int = int(jv.button_index)
		if btn == int(JOY_BUTTON_BACK) or btn == int(JOY_BUTTON_START) or btn == int(JOY_BUTTON_GUIDE):
			hud._pad_rebind_action = ""
		else:
			var act: String = hud._pad_rebind_action
			hud.settings_system.rebind_pad_action(act, btn)
			hud._pad_rebind_action = ""
			hud._apply_settings_now()
			hud.push_log("Bound %s to %s." % [String(ControllerConfig.ACTION_LABELS.get(act, act)), pad_button_label(hud, btn)])
		refresh_pad_rebind_labels(hud)
		hud.get_viewport().set_input_as_handled()


static func _run_settings_sync(hud: HUDController, sync_fns: Array[Callable]) -> void:
	for f: Callable in sync_fns:
		f.call()
	if hud.settings_system != null:
		var hc_now: bool = hud.settings_system.high_contrast_hud
		var scale_now: float = hud.settings_system.ui_scale
		if hc_now != hud._last_applied_hc or not is_equal_approx(scale_now, hud._last_applied_ui_scale):
			hud._apply_high_contrast_theme()
		hud._sync_gameplay_hud_visibility()
		if hud.subtitle_label != null:
			hud.subtitle_label.add_theme_font_size_override("font_size", hud.settings_system.caption_text_size)
		if hud.room_code_label != null and hud.crossplay != null and not hud.crossplay.active_room_code.is_empty():
			var h_str: String = "[HIDDEN]" if hud.settings_system.streamer_privacy_mode else hud.crossplay.active_room_code
			hud.room_code_label.text = "Session: %s | Code: %s" % [hud.crossplay.network_mode, h_str]
		hud._refresh_mp_hub_state()
	update_header_and_footer(hud)
