extends TarosTestSuite

const GlyphHelper := preload("res://scripts/ui/input_glyph_helper.gd")
const CombatOverlay := preload("res://scripts/ui/combat_hud_overlay.gd")
const RadialWheel := preload("res://scripts/ui/radial_quick_wheel.gd")
const CompassBar := preload("res://scripts/ui/compass_bar_widget.gd")
const RichTooltip := preload("res://scripts/ui/rich_tooltip_panel.gd")


func suite_name() -> String:
	return "top50_uiux_systems"


func test_input_glyph_helper_switches_and_formats() -> void:
	var helper := GlyphHelper.new()
	var mode_events: Array[bool] = []
	helper.input_mode_changed.connect(func(is_gp: bool) -> void: mode_events.append(is_gp))

	assert_false(helper.is_gamepad_mode(), "starts in keyboard/mouse mode")
	assert_eq(helper.format_action("interact"), "[E]", "kb interact glyph")
	assert_eq(helper.format_action("attack"), "[LMB]", "kb attack glyph")
	assert_eq(helper.format_action("radial"), "[Tab]", "kb radial glyph")

	var joy_btn := InputEventJoypadButton.new()
	joy_btn.button_index = JOY_BUTTON_A
	joy_btn.pressed = true
	var changed_to_pad: bool = helper.notify_input_event(joy_btn)
	assert_true(changed_to_pad, "joypad button switches mode")
	assert_true(helper.is_gamepad_mode(), "gamepad mode active")
	assert_eq(helper.format_action("interact"), "(A)", "gamepad interact glyph")
	assert_eq(helper.format_action("attack"), "(RT)", "gamepad attack glyph")
	assert_eq(helper.format_action("radial"), "(LB)", "gamepad radial glyph")
	assert_eq(helper.format_prompt("interact", "Speak"), "(A) Speak", "gamepad prompt formatting")

	var pill: PanelContainer = helper.make_keycap_pill("interact", "Speak", true)
	assert_true(pill != null, "keycap pill created")
	var glyph_lbl: Label = pill.find_child("GlyphLabel", true, false) as Label
	assert_eq(glyph_lbl.text, "(A)", "pill shows gamepad glyph")

	var key_ev := InputEventKey.new()
	key_ev.keycode = KEY_E
	key_ev.pressed = true
	var changed_to_kb: bool = helper.notify_input_event(key_ev)
	assert_true(changed_to_kb, "key press switches back to kb/m")
	helper.refresh_keycap_pill(pill, "interact")
	assert_eq(glyph_lbl.text, "[E]", "pill refreshes to kb glyph")
	assert_eq(mode_events.size(), 2, "mode signal fired twice")
	pill.free()


func test_combat_hud_overlay_crosshair_popups_and_arcs() -> void:
	var overlay := CombatOverlay.new()
	assert_eq(overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "overlay must be mouse-transparent")

	overlay.set_crosshair_state(false, false, 0.8)
	overlay.trigger_attack_bloom(10.0)
	overlay.step_simulation(0.2)
	var spread_moving: float = overlay.get_crosshair_spread()

	overlay.set_crosshair_state(true, true, 0.0)
	for _i: int in range(10):
		overlay.step_simulation(0.15)
	var spread_aiming: float = overlay.get_crosshair_spread()
	assert_true(spread_aiming < spread_moving, "crosshair tightens on aim/lock-on vs moving bloom")

	overlay.trigger_hit_marker("crit")
	assert_true(overlay.is_hit_marker_active(), "crit hit marker active")
	assert_eq(overlay.get_hit_marker_kind(), "crit", "crit hit marker kind preserved")
	assert_eq(CombatOverlay.get_hit_marker_color("parry"), CombatOverlay.COLOR_HIT_PARRY, "parry hit color")
	assert_eq(CombatOverlay.get_popup_color("xp"), CombatOverlay.COLOR_LOOT_XP, "xp popup color emerald")
	assert_eq(CombatOverlay.get_popup_color("shield_break"), CombatOverlay.COLOR_SHIELD_DMG, "shield break color violet")

	overlay.spawn_damage_number(Vector3(0.0, 2.0, -6.0), 42, "normal")
	overlay.spawn_damage_number(Vector3(1.0, 2.0, -6.0), "PARRY!", "parry")
	assert_eq(overlay.get_active_popup_count(), 2, "two floating popups active")

	var front_angle: float = overlay.trigger_damage_direction(Vector3(0.0, 0.0, -10.0))
	assert_true(absf(front_angle - (-PI * 0.5)) < 0.05, "threat in front (-Z) maps to top arc (-PI/2)")
	assert_eq(overlay.get_active_damage_arc_count(), 1, "damage arc registered")

	overlay.set_vitals_ratios(0.2, 0.1)
	assert_true(absf(overlay.get_hp_ratio() - 0.2) < 0.001, "hp ratio updated")
	assert_true(absf(overlay.get_stamina_ratio() - 0.1) < 0.001, "stamina ratio updated")

	for _i: int in range(15):
		overlay.step_simulation(0.1)
	assert_eq(overlay.get_active_popup_count(), 0, "popups expire after lifetime")
	assert_eq(overlay.get_active_damage_arc_count(), 0, "damage arcs expire after lifetime")
	overlay.free()


func test_radial_quick_wheel_slices_and_selection() -> void:
	var wheel := RadialWheel.new()
	assert_eq(RadialWheel.get_slice_count(), 8, "radial wheel has 8 slices")

	var expected_ids: Array[String] = [
		"workshop",
		"journeymap",
		"spyglass",
		"creature_finder",
		"skill_constellation",
		"soul_orb_storage",
		"summon_boat",
		"voice_emote",
	]
	for i: int in range(expected_ids.size()):
		assert_eq(String(RadialWheel.get_slice_data(i)["id"]), expected_ids[i], "slice %d matches id" % i)

	assert_eq(RadialWheel.index_from_vector(Vector2(0.0, -100.0)), 0, "top vector selects slice 0")
	assert_eq(RadialWheel.index_from_vector(Vector2(100.0, 0.0)), 2, "right vector selects slice 2")
	assert_eq(RadialWheel.index_from_vector(Vector2(0.0, 100.0)), 4, "bottom vector selects slice 4")
	assert_eq(RadialWheel.index_from_vector(Vector2(-100.0, 0.0)), 6, "left vector selects slice 6")

	var picked: Array[String] = []
	wheel.action_selected.connect(func(id: String) -> void: picked.append(id))
	wheel.show_preview_snapshot(3)
	assert_true(wheel.is_wheel_open(), "preview snapshot opens wheel")
	assert_eq(wheel.get_selected_action_id(), "creature_finder", "preview snapshot selects slice 3")

	var chosen: String = wheel.confirm_selection()
	assert_eq(chosen, "creature_finder", "confirm returns selected action id")
	assert_false(wheel.is_wheel_open(), "confirm closes wheel")
	assert_eq(picked.size(), 1, "action_selected signal emitted")
	assert_eq(picked[0], "creature_finder", "signal payload matches selection")
	wheel.free()


func test_compass_bar_projection_and_standard_colors() -> void:
	var compass := CompassBar.new()
	compass.set_viewer_pose(Vector3.ZERO, 0.0) # Facing North (-Z)

	compass.set_marker("quest_1", "quest", Vector3(0.0, 0.0, -142.0), "Sanctuary Beacon")
	compass.set_marker("odyssey", "odyssey", Vector3(-165.0, 0.0, 155.0), "Odyssey Sanctuary")
	compass.set_marker("cave_1", "cave", Vector3(80.0, 0.0, -80.0), "Nearest Cave")
	compass.set_marker("dock_1", "dock", Vector3(100.0, 0.0, 0.0), "Harbor Dock")
	compass.set_marker("death", "death", Vector3(0.0, 0.0, 50.0), "Last Death")
	assert_eq(compass.get_marker_count(), 5, "all 5 compass markers registered")

	var quest_proj: Dictionary = compass.project_marker(Vector3(0.0, 0.0, -142.0))
	assert_true(bool(quest_proj["in_view"]), "quest straight ahead is in view")
	assert_true(absf(float(quest_proj["norm_x"])) < 0.01, "quest straight ahead centered at 0")
	assert_true(absf(float(quest_proj["distance_m"]) - 142.0) < 0.1, "quest distance is 142m")

	assert_eq(CompassBar.get_marker_color("odyssey"), Color("#F0EBE0"), "odyssey ivory color")
	assert_eq(CompassBar.get_marker_color("cave"), Color("#A65C29"), "cave brown color")
	assert_eq(CompassBar.get_marker_color("dock"), Color("#3B82F6"), "dock blue color")
	assert_eq(CompassBar.get_marker_color("death"), Color("#DC2626"), "death crimson color")

	compass.remove_marker("cave_1")
	assert_eq(compass.get_marker_count(), 4, "remove_marker deletes entry")
	compass.free()


func test_rich_tooltip_panel_content_and_clamping() -> void:
	var tooltip := RichTooltip.new()
	var data: Dictionary = {
		"title": "Brass Lantern Sabre",
		"subtitle": "Masterwork Blade",
		"rarity": "legendary",
		"runic_quality": "Masterwork",
		"description": "Balanced for parrying storm-forged foes.",
		"stat_deltas": [
			{"label": "ATK", "delta": 14},
			{"label": "SPD", "delta": -1.5},
		],
		"requirements": [
			{"name": "Iron Ingot", "have": 4, "need": 2},
			{"name": "Spirit Crystal", "have": 1, "need": 3},
		],
		"xp_award": 120,
		"profession": "Blacksmithing",
	}
	tooltip.show_tooltip(data, Vector2(1260.0, 700.0), Vector2(1280.0, 720.0))
	assert_true(tooltip.visible, "tooltip becomes visible")
	assert_eq(tooltip.get_title_text(), "Brass Lantern Sabre", "tooltip title populated")
	assert_eq(tooltip.get_active_rarity(), "legendary", "rarity tracked")
	assert_eq(tooltip.get_stat_line_count(), 2, "two stat delta rows created")
	assert_eq(tooltip.get_requirement_line_count(), 2, "two requirement rows created")
	assert_true(tooltip.position.x + RichTooltip.TOOLTIP_WIDTH <= 1280.0, "tooltip clamped horizontally inside viewport")
	assert_true(tooltip.position.y < 700.0, "tooltip flipped upward near bottom edge")

	tooltip.hide_tooltip()
	assert_false(tooltip.visible, "hide_tooltip hides card")
	tooltip.free()
