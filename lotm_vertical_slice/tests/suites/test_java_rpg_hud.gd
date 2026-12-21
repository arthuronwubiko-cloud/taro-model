extends TarosTestSuite

const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const StarterMenuScript := preload("res://scripts/ui/hud_starter_menu.gd")
const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const CommandScript := preload("res://scripts/systems/command_system.gd")


func suite_name() -> String:
	return "java_rpg_hud"


func _spawn_full_hud_rig(vp_size: Vector2i = Vector2i(1280, 720)) -> Dictionary:
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = vp_size
	var settings: SettingsSystem = track_child(SettingsScript.new(), vp) as SettingsSystem
	var prog: ProgressionSystem = track_child(ProgressionScript.new(), vp) as ProgressionSystem
	var comb: CombatAndCraftingSystem = track_child(CombatScript.new(), vp) as CombatAndCraftingSystem
	var wld: WorldManager = track_child(WorldScript.new(), vp) as WorldManager
	var ply: PlayerController = track_child(PlayerScript.new(), vp) as PlayerController
	ply.set_physics_process(false)
	var loop: CoreLoopSystem = track_child(CoreLoopScript.new(), vp) as CoreLoopSystem
	var cmd: CommandSystem = track_child(CommandScript.new(), vp) as CommandSystem
	var hud: HUDController = track_child(HUDScript.new(), vp) as HUDController
	hud.name = "HUD"
	wld._init_noise_generators(777)
	ply.progression = prog
	ply.combat = comb
	ply.world = wld
	cmd.setup(prog, comb, null, wld, ply, null, null, null, null, settings, null, null, null)
	hud.setup(prog, comb, null, wld, ply, null, null, null, null, null, null, settings, cmd, null, null)
	hud.attach_core_loop(loop)
	return {
		"vp": vp,
		"hud": hud,
		"settings": settings,
		"prog": prog,
		"comb": comb,
		"wld": wld,
		"ply": ply,
		"cmd": cmd,
	}


func test_java_title_screen_wordmark_tilted_pulsing_splash_buttons_and_footers() -> void:
	var rig: Dictionary = _spawn_full_hud_rig()
	var hud: HUDController = rig["hud"] as HUDController
	var settings: SettingsSystem = rig["settings"] as SettingsSystem
	await await_frames(2)

	# 1. Un-scrimmed sunlit panorama on TitleView (start_panel uses StyleBoxEmpty)
	var title_panel_sb: StyleBox = hud.start_panel.get_theme_stylebox("panel")
	assert_true(title_panel_sb is StyleBoxEmpty, "Title Screen keeps panorama un-scrimmed with StyleBoxEmpty")

	# 2. Cinzel Wordmark + Edition Subtitle + Tilted Pulsing Splash Text (-18..-20 deg, #FFE852, ~2 Hz)
	var wordmark: Label = hud.start_panel.find_child("TitleWordmarkLabel", true, false) as Label
	var subtitle: Label = hud.start_panel.find_child("TitleEditionSubtitleLabel", true, false) as Label
	var splash: Label = hud.start_panel.find_child("TitleSplashLabel", true, false) as Label
	var overlay: Control = hud.start_panel.find_child("TitleJavaOverlay", true, false) as Control

	assert_not_null(wordmark, "TitleWordmarkLabel exists")
	assert_eq(wordmark.text, "LEGENDS OF THE TAROS", "Upper centered wordmark text")
	assert_not_null(subtitle, "TitleEditionSubtitleLabel exists")
	assert_eq(subtitle.text, "THE DAY HAS COME", "Edition subtitle banner text")
	assert_not_null(splash, "TitleSplashLabel exists")
	assert_in_range(splash.rotation_degrees, -20.0, -18.0, "Splash text rotated counter-clockwise -18 to -20 deg")
	assert_eq(splash.get_theme_color("font_color"), UITheme.COLOR_JAVA_SPLASH, "Splash text uses bright gold-yellow #FFE852")

	settings.reduced_motion = false
	if overlay != null and overlay.has_method("step_splash_pulse"):
		overlay.set("pulse_time", 0.0)
		overlay.call("step_splash_pulse", 0.125)
		assert_gt(splash.scale.x, 1.03, "Splash text smoothly pulses scale upward at ~2 Hz")
		settings.reduced_motion = true
		overlay.call("step_splash_pulse", 0.125)
		assert_true(is_equal_approx(splash.scale.x, 1.0), "Splash pulse respects reduced_motion")
		settings.reduced_motion = false

	# 3. Centered 400x44 primary buttons + 44x44 flanking Voice & Accessibility icon buttons
	assert_eq(hud._title_continue_btn.text, "Singleplayer / Play World", "Primary button 1 text")
	assert_true(is_equal_approx(hud._title_continue_btn.custom_minimum_size.x, 400.0), "Primary button 1 is 400px wide")
	assert_eq(hud._title_tutorial_btn.text, "Proving Grounds (Tutorial)", "Primary button 2 text")
	assert_true(is_equal_approx(hud._title_tutorial_btn.custom_minimum_size.x, 400.0), "Primary button 2 is 400px wide")
	assert_eq(hud._title_new_btn.text, "Create New World & Hero", "Primary button 3 text")
	assert_true(is_equal_approx(hud._title_new_btn.custom_minimum_size.x, 400.0), "Primary button 3 is 400px wide")

	assert_not_null(hud._title_voice_icon_btn, "Left flanking Voice & Audio icon button exists")
	assert_eq(hud._title_voice_icon_btn.custom_minimum_size, Vector2(44.0, 44.0), "Voice flank button is 44x44px")
	assert_eq(hud._title_voice_icon_btn.tooltip_text, "Voices & Audio Settings", "Voice flank tooltip")

	assert_not_null(hud._title_accessibility_icon_btn, "Right flanking Accessibility icon button exists")
	assert_eq(hud._title_accessibility_icon_btn.custom_minimum_size, Vector2(44.0, 44.0), "Accessibility flank button is 44x44px")
	assert_eq(hud._title_accessibility_icon_btn.tooltip_text, "Accessibility & HUD Settings", "Accessibility flank tooltip")

	assert_eq(hud._title_settings_btn.text, "Settings...", "Center split left button text")
	assert_eq(hud._title_credits_btn.text, "Credits & Legal", "Center split right button text")

	# 4. Exact Java Edition Corner Footers
	var ver_lbl: Label = hud.start_panel.find_child("TitleVersionFooterLabel", true, false) as Label
	var copy_btn: Button = hud.start_panel.find_child("TitleCopyrightFooterButton", true, false) as Button
	assert_not_null(ver_lbl, "Bottom-left version footer exists")
	var expected_ver: String = "Legends of the Taros v%s (Godot 4.3)" % str(ProjectSettings.get_setting("application/config/version", "1.7.0"))
	assert_eq(ver_lbl.text, expected_ver, "Exact Java Edition bottom-left version string")
	assert_not_null(copy_btn, "Bottom-right copyright footer button exists")
	assert_eq(copy_btn.text, "Open-License Community Build · Attribution & Copyright", "Exact Java Edition bottom-right attribution string")

	# Verify flanking Voice button opens Audio settings tab
	hud._title_voice_icon_btn.pressed.emit()
	assert_true(hud.settings_panel.visible and hud._active_settings_tab == "audio", "Voice flank button opens Audio settings tab")
	hud._close_all_panels()


func test_java_select_world_search_3line_rows_and_2row_footer() -> void:
	var rig: Dictionary = _spawn_full_hud_rig()
	var hud: HUDController = rig["hud"] as HUDController
	var wcp: WorldCreationPanel = hud.world_creation_panel

	StarterMenuScript.open_worlds_view(hud, "select")
	await await_frames(2)

	assert_true(wcp.visible and wcp._active_view == "select", "Select World sub-screen active")
	assert_not_null(wcp.search_worlds_edit, "Search Worlds LineEdit exists")
	assert_true(wcp._play_selected_btn.disabled, "Play Selected World starts disabled until a world is selected")
	assert_true(wcp._edit_world_btn.disabled and wcp._delete_world_btn.disabled and wcp._recreate_world_btn.disabled, "Edit/Delete/Re-Create start disabled until selection")
	assert_false(wcp._new_world_btn.disabled or wcp._select_back_btn.disabled, "Create New World & Back enabled")

	wcp.add_world_entry_for_display({
		"slot": "archipelago_1",
		"is_saved_slot": false,
		"world_name": "Sunlit Archipelago",
		"folder": "sunlit_save",
		"seed_text": "884412",
		"game_mode": "Survival",
		"difficulty": "Normal",
		"job_label": "Shipwright",
	})
	wcp.add_world_entry_for_display({
		"slot": "iron_peril",
		"is_saved_slot": false,
		"world_name": "Crimson Abyss",
		"folder": "abyss_hc",
		"seed_text": "666999",
		"game_mode": "Hardcore",
		"difficulty": "Mythic",
		"job_label": "Blacksmith",
	})
	assert_eq(wcp.get_visible_world_row_count(), 2, "Two 3-line Java Edition world rows rendered")

	var hc_row: PanelContainer = wcp._worlds_list_box.find_child("WorldRow_iron_peril", true, false) as PanelContainer
	assert_not_null(hc_row, "Hardcore world row exists")
	var badge: Control = hc_row.find_child("WorldCrestBadge", true, false) as Control
	var sub_lbl: Label = hc_row.find_child("WorldRowSubtitle", true, false) as Label
	assert_true(badge != null and badge.custom_minimum_size == Vector2(56.0, 56.0), "56x56 world crest preview badge")
	assert_true(sub_lbl != null and sub_lbl.get_theme_color("font_color") == UITheme.COLOR_JAVA_HARDCORE, "Hardcore world row uses semantic red #FF5555")

	# Live search filtering
	wcp.search_worlds_edit.text = "crimson"
	wcp.search_worlds_edit.text_changed.emit("crimson")
	assert_eq(wcp.get_visible_world_row_count(), 1, "Search Worlds filters rows live")
	wcp.search_worlds_edit.text = ""
	wcp.search_worlds_edit.text_changed.emit("")
	assert_eq(wcp.get_visible_world_row_count(), 2, "Clearing search restores all world rows")

	# Selecting a world enables 2-row footer actions & Re-Create copies config
	wcp.select_world_slot("iron_peril")
	assert_false(wcp._play_selected_btn.disabled, "Play Selected World enabled once world selected")
	assert_false(wcp._recreate_world_btn.disabled, "Re-Create enabled once world selected")
	wcp._recreate_world_btn.pressed.emit()
	assert_eq(wcp._active_view, "create", "Re-Create switches to Create New World view")
	assert_eq(wcp.world_name_edit.text, "Copy of Crimson Abyss", "Re-Create pre-fills Copy of <World Name>")


func test_java_create_new_world_3tab_underline_bar_seed_and_voice() -> void:
	var rig: Dictionary = _spawn_full_hud_rig()
	var hud: HUDController = rig["hud"] as HUDController
	var wcp: WorldCreationPanel = hud.world_creation_panel

	StarterMenuScript.open_worlds_view(hud, "create")
	await await_frames(2)

	var tab_game: Button = wcp._tab_buttons["game"] as Button
	var tab_world: Button = wcp._tab_buttons["world"] as Button
	var tab_hero: Button = wcp._tab_buttons["hero"] as Button
	assert_eq(tab_game.text, "Game", "Tab 1 label is Game")
	assert_eq(tab_world.text, "World", "Tab 2 label is World")
	assert_eq(tab_hero.text, "Hero & Voice", "Tab 3 label is Hero & Voice")

	var u_game: ColorRect = tab_game.get_node_or_null("JavaTabUnderline") as ColorRect
	var u_world: ColorRect = tab_world.get_node_or_null("JavaTabUnderline") as ColorRect
	assert_true(u_game != null and u_game.visible, "Active Game tab displays luminous underline")
	assert_true(u_world != null and not u_world.visible, "Inactive World tab hides underline")

	wcp.select_tab("world")
	assert_true(u_world.visible and not u_game.visible, "Switching to World tab moves luminous underline")
	assert_eq(wcp.seed_edit.placeholder_text, "Leave blank for a random seed", "Exact Java Edition seed placeholder")

	wcp.select_tab("hero")
	assert_not_null(wcp._voice_profile_opt, "Hero & Voice tab includes Voice Profile selector")
	assert_not_null(wcp._voice_preview_btn, "Hero & Voice tab includes Voice Preview button")


func test_rpg_hud_and_java_4row_dock_conditional_armor_oxygen_and_creative_hiding() -> void:
	var rig: Dictionary = _spawn_full_hud_rig()
	var hud: HUDController = rig["hud"] as HUDController
	var prog: ProgressionSystem = rig["prog"] as ProgressionSystem
	var comb: CombatAndCraftingSystem = rig["comb"] as CombatAndCraftingSystem
	var ply: PlayerController = rig["ply"] as PlayerController
	var settings: SettingsSystem = rig["settings"] as SettingsSystem

	comb.acquire_weapon(0)
	hud.game_started = true
	ply.set_ui_blocking(false)
	hud._gameplay_builder.on_enter_world(hud)
	hud._sync_gameplay_hud_visibility()
	hud._process(0.1)
	await await_frames(2)

	# 1. Top-Left RPG-Hud Frame + Bottom-Center Java Edition 9-Slot Dock + Off-Hand + 18-Seg XP Bar
	assert_not_null(hud.rpg_portrait_badge, "RPG-Hud hero portrait/emblem badge exists")
	assert_true(hud.vitals_panel.visible, "RPG-Hud vitals_panel visible in default rpg_hud mode")
	assert_not_null(hud.java_offhand_slot, "Java Edition off-hand / grapple slot exists")
	assert_eq(hud._hotbar_slot_panels.size(), 9, "Java Edition hotbar has 9 crisp slots")
	assert_true(hud.java_xp_bar != null and hud.java_xp_bar.call("get_segment_count") == 18, "Java Edition XP bar has 18 segments")
	assert_eq(hud.java_xp_level_label.get_theme_color("font_color"), UITheme.COLOR_JAVA_XP, "XP level readout uses #7CFF5B")

	# Active slot 2px luminous border & 2.2s fading selected item tooltip
	comb.select_hotbar_slot(2, prog)
	hud._process(0.05)
	var active_sb: StyleBoxFlat = hud._hotbar_slot_panels[1].get_theme_stylebox("panel") as StyleBoxFlat
	assert_true(active_sb != null and active_sb.border_width_top == 2 and active_sb.border_color == UITheme.COLOR_JAVA_FOCUS_BORDER, "Active hotbar slot has 2px luminous white-gold highlight")
	assert_true(hud.hotbar_item_tooltip_label.visible and not hud.hotbar_item_tooltip_label.text.is_empty(), "Selected item tooltip appears on hotbar slot switch")
	hud._process(2.3)
	assert_false(hud.hotbar_item_tooltip_label.visible, "Selected item tooltip smoothly fades out after 2.2s")

	# 2. Conditional Row 4: Armor (> 0) and Air/Oxygen (< 100%)
	assert_false(bool(hud.java_vitals_strip.call("is_armor_row_visible")), "Armor bar hidden when player armor == 0")
	assert_false(bool(hud.java_vitals_strip.call("is_oxygen_row_visible")), "Oxygen bubble bar hidden when player air == 100%")

	prog.armor_hp_bonus = 45.0
	hud._process(0.1)
	assert_true(bool(hud.java_vitals_strip.call("is_armor_row_visible")), "Armor condition bar appears when armor > 0")
	assert_false(bool(hud.java_vitals_strip.call("is_oxygen_row_visible")), "Oxygen bar stays hidden while above water")

	hud.set_player_oxygen_ratio(0.60)
	hud._process(0.1)
	assert_true(bool(hud.java_vitals_strip.call("is_oxygen_row_visible")), "Oxygen bubble bar appears when air < 100%")

	prog.armor_hp_bonus = 0.0
	hud.clear_player_oxygen_override()
	hud._computed_oxygen_ratio = 1.0
	hud._process(0.1)
	assert_false(bool(hud.java_vitals_strip.call("is_armor_row_visible")), "Armor bar hides again when armor returns to 0")
	assert_false(bool(hud.java_vitals_strip.call("is_oxygen_row_visible")), "Oxygen bar hides again when air returns to 100%")

	# 3. Creative Mode Bar Hiding (hides Health, Armor, Stamina, Oxygen, and XP while keeping Hotbar & Crosshair)
	ply.set_creative_mode(true)
	hud._process(0.1)
	var java_bars: Control = hud.hb_panel.find_child("JavaVitalsAndXpStack", true, false) as Control
	assert_true(java_bars != null and not java_bars.visible, "Creative mode hides Health, Armor, Stamina, Oxygen, and XP bars")
	assert_true(hud.hb_panel.visible and hud._hotbar_slot_panels[0].is_visible_in_tree(), "Creative mode keeps 9-slot Hotbar visible")
	ply.set_creative_mode(false)
	hud._process(0.1)
	assert_true(java_bars.visible, "Exiting Creative mode restores Java Edition survival & XP bars")

	# 4. HUD Style Switcher & SettingsSystem persistence
	hud.set_hud_style("java_edition")
	assert_eq(settings.hud_style, "java_edition", "set_hud_style syncs to SettingsSystem.hud_style")
	assert_false(hud.vitals_panel.visible, "java_edition style hides top-left RPG vitals frame")
	assert_true(hud.hb_panel.visible, "java_edition style keeps bottom-center Java Edition 4-row stack")
	hud.set_hud_style("rpg_hud")
	assert_true(hud.vitals_panel.visible and hud.hb_panel.visible, "rpg_hud style displays both RPG-Hud frame and Java Edition dock")


func test_top_center_boss_bar_and_bottom_left_t_chat_expand() -> void:
	var rig: Dictionary = _spawn_full_hud_rig()
	var vp: SubViewport = rig["vp"] as SubViewport
	var hud: HUDController = rig["hud"] as HUDController
	var prog: ProgressionSystem = rig["prog"] as ProgressionSystem
	var ply: PlayerController = rig["ply"] as PlayerController

	hud.game_started = true
	ply.set_ui_blocking(false)
	hud._gameplay_builder.on_enter_world(hud)
	hud._gameplay_builder._controls_tip_remaining = 0.0
	hud._sync_gameplay_hud_visibility()
	hud._process(0.1)
	await await_frames(2)

	# 1. Top-Center Boss / Entity Health Bar
	assert_false(hud.target_panel.visible, "Boss/Target bar hidden when no target focused")
	var boss: EnemyEntity = track_child(EnemyScript.new(), vp) as EnemyEntity
	boss.setup_species("Ash_Wyvern", 60, Vector3(0.0, 1.5, -18.0), ply, prog)
	boss.tier = "Boss"
	boss.shield_hp = 50.0
	if "is_shiny" in boss:
		boss.set("is_shiny", true)
	ply.locked_target = boss
	hud._process(0.1)
	assert_true(hud.target_panel.visible, "Boss/Target bar visible when focusing enemy")
	assert_contains(hud.target_name_label.text, "[BOSS]", "Boss bar shows [BOSS] prefix")
	assert_true(hud.target_posture_bar != null and hud.target_posture_bar.visible, "Target posture/shield bar visible when shield/torpor active")
	ply.locked_target = null
	hud._process(0.1)
	assert_false(hud.target_panel.visible, "Boss/Target bar hides cleanly when lock-on cleared")

	# 2. Strictly Bottom-Left Java Edition Chat / Event Log + [T] Expand
	assert_true(is_equal_approx(hud.br_panel.anchor_left, 0.0) and is_equal_approx(hud.br_panel.anchor_bottom, 1.0), "Chat/Event log strictly anchored in bottom-left corner (Java Edition)")
	assert_lt(hud.br_panel.offset_left, 40.0, "Chat/Event log inset near left edge")

	assert_false(hud.is_chat_input_open(), "Chat input closed initially")
	hud._handle_gameplay_hotkey(KEY_T)
	assert_true(hud.is_chat_input_open(), "[T] opens bottom-left Java Edition chat/command input")
	assert_true(hud.br_panel.visible and hud.chat_input_edit.visible, "Bottom-left chat log & LineEdit visible on [T]")

	var echoed: String = hud.submit_chat_or_command("Land ho at Odyssey Sanctuary!")
	assert_false(hud.is_chat_input_open(), "Submitting chat message closes input cleanly")
	assert_contains(echoed, "Land ho at Odyssey Sanctuary!", "Submitted message echoed into bottom-left chat log")
	assert_true(hud.br_panel.visible, "Fading event log stays visible right after chat submission")

	# Re-open with [T] and cancel with [Esc] without opening Pause/Settings menu
	hud._handle_gameplay_hotkey(KEY_T)
	assert_true(hud.is_chat_input_open(), "[T] re-opens chat input")
	hud._handle_escape_key()
	assert_false(hud.is_chat_input_open(), "[Esc] closes chat input cleanly")
	assert_false(hud.settings_panel.visible, "[Esc] from chat input does not open Pause/Settings modal")
