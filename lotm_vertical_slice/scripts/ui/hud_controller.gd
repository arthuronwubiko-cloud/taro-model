class_name HUDController
extends CanvasLayer

const CoreLoopHUDScript := preload("res://scripts/ui/core_loop_hud.gd")
const Item3DViewportCardScript := preload("res://scripts/ui/item_3d_viewport_card.gd")
const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const SkillTreeConstellationScript := preload("res://scripts/ui/skill_tree_constellation.gd")

## Playable HUD, Minecraft-Style Title Hub & Male/Female Creator, Constellation Skill Tree & Station Modals:
## - Main Menu (3 clean views): Title Hub (Continue / New / Co-op / Settings / Quit),
##   Male/Female 3-Tab Character Creator, and Zero-Dead-Link Direct Room-Code Multiplayer
## - Decluttered 4-Corner HUD: Vitals & Sequence Crest + Live Weather/Crisis Pill, Center Compass/Boss,
##   Top-Right Fog-of-War Minimap, Bottom Identity/Quest + Compact Log, Bottom-Center 4-Slot Hotbar + Skill Pills
## - [N] Astral Constellation Skill Tree | [Tab] Stats | [M] JourneyMap & Cross-Play | [Esc/O] Settings

var progression: ProgressionSystem
var combat: CombatAndCraftingSystem
var racial: RacialAbilityController
var world: WorldManager
var player: PlayerController
var optimizer: LowSpecMemoryAndHDDOptimizer
var crossplay: OnlineCrossplayAndMobileSystem
var scaler: HardwareScaler
var teleport_system: TeleportSystem
var story_system: StoryAndFactionSystem
var dialogue_system: DialogueAndVoiceSystem
var settings_system: SettingsSystem
var command_system: CommandSystem
var skill_tree: SkillTreeSystem
var weather_system: WeatherCrisisSystem = null
var save_manager: SaveManager # Assigned by main.gd after setup()
var core_loop: CoreLoopSystem
var loop_hud: CoreLoopHUD
var skill_constellation: SkillTreeConstellation
var start_asset_card: Item3DViewportCard
var forge_asset_card: Item3DViewportCard
var merchant_weapon_card: Item3DViewportCard
var merchant_hook_card: Item3DViewportCard
var merchant_armor_card: Item3DViewportCard
var cauldron_asset_card: Item3DViewportCard
var stats_asset_card: Item3DViewportCard

var compass_label: Label
var status_label: Label
var hp_bar: ProgressBar
var stam_bar: ProgressBar
var spirit_bar: ProgressBar
var hp_bar_label: Label
var stam_bar_label: Label
var spirit_bar_label: Label
var crosshair_root: Control
var log_label: Label
var interact_prompt_label: Label
var interact_prompt_panel: PanelContainer
var target_panel: PanelContainer
var target_name_label: Label
var target_health_bar: ProgressBar
var target_status_label: Label
var teleport_flash: ColorRect
var waygate_list_vbox: VBoxContainer
var subtitle_panel: PanelContainer
var subtitle_label: Label
var journal_label: Label
var buy_w_btn: Button
var buy_h_btn: Button
var buy_banner_btn: Button
var merchant_favor_label: Label
var command_input: LineEdit
var command_output_label: Label
var creative_pathway_opt: OptionButton
var event_lines: Array[String] = []
var mobile_overlay: Control
var _map_refresh_accum: float = 0.0
var _perf_refresh_accum: float = 0.0
var _sync_settings_ui: Callable = Callable()

# 4-Corner HUD Panels & Top-Left Vitals / Ascension / Weather Telemetry
var _tl_cluster: VBoxContainer
var vitals_panel: PanelContainer
var sequence_crest_panel: PanelContainer
var sequence_crest_label: Label
var aura_pill_panel: PanelContainer
var aura_pill_label: Label
var hp_bar: ProgressBar
var hp_ghost_bar: ProgressBar
var hp_val_label: Label
var stamina_bar: ProgressBar
var stamina_val_label: Label
var spirit_bar: ProgressBar
var spirit_val_label: Label
var target_health_ghost_bar: ProgressBar
var weather_pill_panel: PanelContainer
var weather_title_label: Label
var weather_detail_label: Label
var top_panel: PanelContainer
var hb_panel: PanelContainer
var bl_panel: PanelContainer
var br_panel: PanelContainer
var stat_points_badge: PanelContainer
var stat_points_badge_lbl: Label
var banner_toast_panel: PanelContainer
var banner_toast_title_label: Label
var banner_toast_sub_label: Label
var _hotbar_slot_panels: Array[PanelContainer] = []
var _hotbar_slot_labels: Array[Label] = []
var _skillbar_pills: Dictionary = {}
var _modal_close_buttons: Array[Button] = []
var _last_active_hotbar_slot: int = -1
var _last_skill_ready_states: Dictionary = {}
var _weather_pulse_accum: float = 0.0
var _last_weather_crisis_state: bool = false
var _last_applied_hc: bool = false
var _last_applied_ui_scale: float = 1.0
var _hp_ghost_value: float = -1.0
var _hp_ghost_hold: float = 0.0
var _last_hp_value: float = -1.0
var _low_hp_pulse_accum: float = 0.0
var _target_ghost_value: float = -1.0
var _target_ghost_hold: float = 0.0
var _last_target_hp: float = -1.0
var _last_target_id: int = 0
var _banner_queue: Array[Dictionary] = []
var _banner_timer: float = 0.0
var _banner_active: bool = false

# Escape / Settings Page state
var ui_theme: Theme
var esc_menu_backdrop: ColorRect
var esc_menu_btn: Button
var minimap_panel: PanelContainer
var controls_legend_label: Label
var perf_stats_panel: PanelContainer
var perf_stats_label: Label
var _paused_by_esc_menu: bool = false
var _opened_settings_from_title: bool = false
var _active_settings_tab: String = "general"
var _settings_tab_containers: Dictionary = {}
var _settings_tab_buttons: Dictionary = {}
var _session_roster_vbox: VBoxContainer
var _session_info_label: Label
var _settings_session_badge: Label
var _confirm_reset_char: bool = false
var _confirm_return_title: bool = false
var _confirm_quit_game: bool = false
var _reset_char_btn: Button
var _return_title_btn: Button
var _quit_game_btn: Button
var _resume_menu_btn: Button
var _save_world_btn: Button
var _settings_close_x_btn: Button
# Controller tab state (press-to-bind remapping)
var _pad_rebind_action: String = ""
var _pad_rebind_buttons: Dictionary = {}
var _pad_sync_fns: Array[Callable] = []
var _pad_status_lbl: Label

# Panels
var start_panel: PanelContainer
var stats_panel: PanelContainer
var quick_journal_btn: Button
var forge_panel: PanelContainer
var cauldron_panel: PanelContainer
var merchant_panel: PanelContainer
var map_panel: PanelContainer
var journal_panel: PanelContainer
var settings_panel: PanelContainer
var command_panel: PanelContainer
var skill_tree_panel: PanelContainer

# Minecraft-Style 3-View Main Menu Controls
var _start_active_view: String = "title"
var _start_view_title: VBoxContainer
var _start_view_creator: VBoxContainer
var _start_view_multiplayer: VBoxContainer
var _title_continue_btn: Button
var _title_continue_sub_lbl: Label
var _title_new_btn: Button
var _title_mp_btn: Button
var _title_settings_btn: Button
var _title_quit_btn: Button
var _title_quit_armed: bool = false

var _male_toggle_btn: Button
var _female_toggle_btn: Button
var _creator_active_tab: String = "identity"
var _creator_tab_buttons: Dictionary = {}
var _creator_tab_containers: Dictionary = {}
var _creator_back_btn: Button
var _creator_enter_btn: Button

var _mp_status_panel: PanelContainer
var _mp_status_label: Label
var _mp_host_btn: Button
var _mp_copy_btn: Button
var _mp_host_edit: LineEdit
var _mp_code_edit: LineEdit
var _mp_join_btn: Button
var _mp_disconnect_btn: Button
var _mp_enter_world_btn: Button
var _mp_back_btn: Button
var _mp_unimplemented_cards: Array[PanelContainer] = []
var _mp_unimplemented_badges: Array[Label] = []

# Start menu controls (3-tab live 3D Male/Female Creator + dynamic equipment)
var start_culture_opt: OptionButton
var start_name_edit: LineEdit
var start_attire_label: Label
var start_job_opt: OptionButton
var start_race_opt: OptionButton
var start_race_lineage_label: Label
var start_face_opt: OptionButton
var start_feature_opt: OptionButton
var start_eye_opt: OptionButton
var start_skin_opt: OptionButton
var start_hair_style_opt: OptionButton
var start_hair_opt: OptionButton
var start_build_opt: OptionButton
var start_palette_opt: OptionButton
var start_headgear_opt: OptionButton
var start_rotate_slider: HSlider
var start_seed_edit: LineEdit
var game_started: bool = false

# JourneyMap + Minimap Fog-of-War textures
var minimap_tex_rect: TextureRect
var minimap_footer_label: Label
var minimap_image: Image
var minimap_texture: ImageTexture
var worldmap_tex_rect: TextureRect
var worldmap_image: Image
var worldmap_texture: ImageTexture
var _last_minimap_chunk := Vector2i(99999, 99999)
var _last_minimap_yaw: float = -999.0
var _minimap_dirty: bool = true

# Modal controls
var char_stats_label: Label
var forge_heat_slider: HSlider
var forge_timing_slider: HSlider
var forge_preview_label: Label
var forge_weapon_opt: OptionButton
var pathway_opt: OptionButton
var merchant_weapon_opt: OptionButton
var merchant_hook_opt: OptionButton
var room_code_label: Label
var join_url_edit: LineEdit
var join_room_code_edit: LineEdit
var map_info_label: Label

func setup(
	prog: ProgressionSystem,
	comb: CombatAndCraftingSystem,
	rac: RacialAbilityController,
	wld: WorldManager,
	ply: PlayerController,
	opt: LowSpecMemoryAndHDDOptimizer,
	net: OnlineCrossplayAndMobileSystem,
	hw: HardwareScaler,
	tp_sys: TeleportSystem = null,
	st_sys: StoryAndFactionSystem = null,
	dlg_sys: DialogueAndVoiceSystem = null,
	set_sys: SettingsSystem = null,
	cmd_sys: CommandSystem = null,
	skill_sys: SkillTreeSystem = null,
	wth_sys: WeatherCrisisSystem = null
) -> void:
	progression = prog
	combat = comb
	racial = rac
	world = wld
	player = ply
	optimizer = opt
	crossplay = net
	scaler = hw
	teleport_system = tp_sys
	story_system = st_sys
	dialogue_system = dlg_sys
	settings_system = set_sys
	command_system = cmd_sys
	skill_tree = skill_sys
	weather_system = wth_sys

	_build_hud()
	_build_subtitle_bar()
	_build_starter_menu()
	_build_stats_panel()
	_build_forge_panel()
	_build_cauldron_panel()
	_build_merchant_panel()
	_build_map_and_online_panel()
	_build_journal_panel()
	_build_settings_panel()
	_build_command_console()
	_build_skill_tree_panel()
	_apply_high_contrast_theme()
	_sync_gameplay_hud_visibility()
	refresh_title_menu_state()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_panel_bounds):
		vp.size_changed.connect(_update_responsive_panel_bounds)
	_update_responsive_panel_bounds()

	if world:
		world.chunk_explored.connect(func(_c: Vector2i, _col: Color):
			_minimap_dirty = true
		)
		world.world_seed_changed.connect(func(_s: int):
			_minimap_dirty = true
		)

	if teleport_system:
		teleport_system.waygate_discovered.connect(func(gname: String):
			push_log("WAYGATE DISCOVERED: %s! Open [M] to Fast Travel." % gname)
			enqueue_banner_toast("WAYGATE DISCOVERED", gname, UITheme.COLOR_CYAN)
			if map_panel and map_panel.visible:
				_rebuild_waygate_buttons()
		)
		teleport_system.teleport_flash_requested.connect(_play_teleport_flash)

	if story_system:
		story_system.achievement_unlocked.connect(func(t: String, d: String):
			push_log("★ ACHIEVEMENT UNLOCKED: %s — %s" % [t, d])
			enqueue_banner_toast("★ ACHIEVEMENT UNLOCKED", "%s — %s" % [t, d], UITheme.COLOR_BRASS_BRIGHT)
		)
		story_system.mission_completed.connect(func(cat: String, t: String, rew: String):
			push_log("✓ %s COMPLETE: %s (%s)" % [cat, t, rew])
			enqueue_banner_toast("✓ %s COMPLETE" % cat.to_upper(), "%s (%s)" % [t, rew], UITheme.COLOR_EMERALD)
		)

	if dialogue_system:
		dialogue_system.typewriter_updated.connect(func(speaker: String, vis_text: String, is_cs: bool):
			if subtitle_panel and subtitle_label:
				var subs_on := settings_system == null or settings_system.subtitles_enabled
				subtitle_panel.visible = subs_on and game_started
				if subs_on and game_started:
					var tag := " [CUTSCENE — Space/Enter to Continue]" if is_cs else " [Space/Enter to Continue]"
					subtitle_label.text = "%s%s\n\"%s\"" % [speaker.to_upper(), tag, vis_text]
		)
		dialogue_system.sequence_finished.connect(func(_sid: String):
			if subtitle_panel:
				subtitle_panel.visible = false
		)
		dialogue_system.ambient_whisper_heard.connect(func(side_lbl: String, wtxt: String):
			push_log("[%s] \"%s\"" % [side_lbl, wtxt])
		)

	if crossplay:
		mobile_overlay = crossplay.build_mobile_touch_hud_overlay()
		add_child(mobile_overlay)
		crossplay.mobile_action_pressed.connect(func(act: String):
			if act == "map":
				_toggle_panel(map_panel)
			elif player:
				player.trigger_mobile_action(act)
		)
		crossplay.online_session_started.connect(func(mode: String, code: String):
			push_log("Online [%s]: %s" % [mode, code])
			if room_code_label:
				var hidden := settings_system != null and settings_system.streamer_privacy_mode
				room_code_label.text = "Session: %s | Code: %s" % [mode, "[HIDDEN · STREAMER MODE]" if hidden else code]
			_refresh_mp_hub_state()
			_rebuild_session_roster_ui()
		)
		crossplay.roster_changed.connect(func():
			_refresh_mp_hub_state()
			_rebuild_session_roster_ui()
		)

	if combat:
		combat.combat_event.connect(push_log)
	if player:
		player.status_message.connect(push_log)
		player.interact_station_requested.connect(open_station)
		player.controller_menu_requested.connect(_on_controller_menu)
		player.set_ui_blocking(true)
	# NOTE: progression.leveled_up log is handled in main.gd; HUD shows non-blocking banner toast only.
	if progression != null:
		progression.leveled_up.connect(func(lvl: int):
			enqueue_banner_toast("LEVEL UP!", "Reached Level %d (+Stat & Skill Points)" % lvl, UITheme.COLOR_VIOLET)
		)

	push_log("Welcome to Legends of the Taros! Choose Continue, New Journey, or Co-op Room.")
	if dialogue_system and not dialogue_system.voice_hint.is_empty():
		push_log(dialogue_system.voice_hint)

func attach_core_loop(core_loop_arg: CoreLoopSystem) -> void:
	core_loop = core_loop_arg
	loop_hud = CoreLoopHUDScript.new()
	loop_hud.name = "CoreLoopHUD"
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	loop_hud.setup(core_loop, hc)
	loop_hud.offset_left = 12.0
	loop_hud.offset_top = 248.0
	loop_hud.offset_right = 412.0
	loop_hud.offset_bottom = 486.0
	add_child(loop_hud)
	# Keep CoreLoopHUD strictly behind start_panel, esc_menu_backdrop, and all modal panels
	move_child(loop_hud, 0)
	if core_loop != null:
		core_loop.state_changed.connect(func(_s: int, _t: String, _o: String, _h: String, _p: float, _tgt: String):
			_update_core_loop_visibility()
		)
	_update_core_loop_visibility()

func _create_asset_card(parent: Control, asset_id: String, size: Vector2 = Vector2(192.0, 192.0)) -> Item3DViewportCard:
	var card := Item3DViewportCardScript.new()
	card.custom_minimum_size = size
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.set_optimizer(optimizer)
	card.set_high_contrast(settings_system != null and settings_system.high_contrast_hud)
	card.set_asset(asset_id)
	parent.add_child(card)
	return card

func _on_controller_menu(menu_name: String) -> void:
	if not game_started:
		if menu_name == "close":
			if settings_panel and settings_panel.visible:
				_close_all_panels()
			elif _start_active_view != "title":
				_show_start_view("title")
		return
	match menu_name:
		"stats":
			_toggle_panel(stats_panel)
			if stats_panel.visible and quick_journal_btn:
				quick_journal_btn.grab_focus()
		"map":
			_toggle_panel(map_panel)
		"close":
			_close_all_panels()

func push_log(msg: String) -> void:
	var safe_msg := SettingsSystem.filter_safe_text(msg, true) if (settings_system != null and settings_system.safe_chat_filter) else msg
	event_lines.append(safe_msg)
	if event_lines.size() > 6:
		event_lines.pop_front()
	if log_label:
		log_label.text = "\n".join(event_lines)

func open_station(station_id: String) -> void:
	if not game_started:
		return
	match station_id:
		"forge":
			_toggle_panel(forge_panel)
		"cauldron":
			_toggle_panel(cauldron_panel)
		"merchant":
			_toggle_panel(merchant_panel)

func _unhandled_input(event: InputEvent) -> void:
	if not game_started:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if settings_panel and settings_panel.visible:
				_close_all_panels()
				get_viewport().set_input_as_handled()
			elif _start_active_view != "title":
				_show_start_view("title")
				get_viewport().set_input_as_handled()
		return
	if command_panel and command_panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_close_all_panels()
			get_viewport().set_input_as_handled()
		return
	if dialogue_system and dialogue_system.is_playing:
		if (event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER]) or (event is InputEventJoypadButton and event.pressed and (int(event.button_index) == int(JOY_BUTTON_A) or (player != null and int(event.button_index) == int(player.pad_bindings.get("jump", int(JOY_BUTTON_A)))))):
			dialogue_system.advance_or_skip()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				_toggle_panel(stats_panel)
				if story_system: story_system.unlock_achievement("taking_inventory")
			KEY_M:
				_toggle_panel(map_panel)
			KEY_J:
				_toggle_panel(journal_panel)
				if story_system:
					story_system.unlock_achievement("story_reader")
					story_system.notify("journal", 1, progression)
			KEY_O:
				if settings_panel and settings_panel.visible:
					_close_all_panels()
				else:
					open_settings_page("general")
			KEY_N:
				_toggle_panel(skill_tree_panel)
			KEY_SLASH:
				_toggle_panel(command_panel)
				if command_panel.visible and command_input:
					command_input.text = "/"
					command_input.grab_focus()
					command_input.caret_column = 1
			KEY_ESCAPE:
				if skill_tree_panel != null and skill_tree_panel.visible and skill_constellation != null and bool(skill_constellation.get("_respec_armed")):
					skill_constellation.set("_respec_armed", false)
					skill_constellation.call("_sync_respec_controls")
					get_viewport().set_input_as_handled()
					return
				var other_open := false
				for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, command_panel, skill_tree_panel]:
					if p != null and p.visible:
						other_open = true
						break
				if settings_panel and settings_panel.visible:
					_close_all_panels()
				elif other_open:
					_close_all_panels()
				else:
					open_settings_page("general")
				get_viewport().set_input_as_handled()

func _focus_first_control(root: Node) -> bool:
	for child in root.get_children():
		if child is Control and (child as Control).visible:
			if child is Button or child is OptionButton or child is HSlider or child is CheckBox or child is LineEdit:
				var skip := child is BaseButton and (child as BaseButton).disabled
				if not skip and (child as Control).focus_mode != Control.FOCUS_NONE:
					(child as Control).grab_focus()
					return true
			if _focus_first_control(child):
				return true
	return false

func _toggle_panel(target: PanelContainer) -> void:
	if target == settings_panel:
		if settings_panel and settings_panel.visible:
			_close_all_panels()
		else:
			open_settings_page("general")
		return
	var opening := not target.visible
	_close_all_panels()
	target.visible = opening
	if esc_menu_backdrop != null:
		esc_menu_backdrop.color = Color(0.02, 0.03, 0.05, 0.42)
		esc_menu_backdrop.visible = opening
		if opening and target != null:
			move_child(esc_menu_backdrop, get_child_count() - 1)
			move_child(target, get_child_count() - 1)
	_update_core_loop_visibility()
	if player:
		player.set_ui_blocking(opening)
	if opening:
		_refresh_modal_labels()
		if target == skill_tree_panel:
			_rebuild_skill_tree_ui()
			if skill_constellation != null:
				skill_constellation.focus_default()
		elif target != command_panel:
			_focus_first_control(target)

func open_settings_page(tab_id: String = "general") -> void:
	_opened_settings_from_title = not game_started
	for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, command_panel, skill_tree_panel]:
		if p:
			p.visible = false
	if _opened_settings_from_title and start_panel:
		start_panel.visible = false
	if esc_menu_backdrop:
		esc_menu_backdrop.visible = true
	if settings_panel:
		settings_panel.visible = true
	_update_core_loop_visibility()
	_reset_footer_confirms()
	select_settings_tab(tab_id)
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	_rebuild_session_roster_ui()
	_update_settings_header_and_footer()
	if player:
		player.set_ui_blocking(true)
	if game_started and settings_system != null and settings_system.auto_pause_in_menu:
		if (crossplay == null or crossplay.network_mode == "OFFLINE_SOLO") and world != null and not world.is_paused:
			world.is_paused = true
			_paused_by_esc_menu = true
	if story_system:
		story_system.unlock_achievement("tinkerer_settings")
	if settings_panel:
		_focus_first_control(settings_panel)

func select_settings_tab(tab_id: String) -> void:
	var target_id := tab_id if _settings_tab_containers.has(tab_id) else "general"
	_active_settings_tab = target_id
	for k in _settings_tab_containers.keys():
		var cont := _settings_tab_containers[k] as Control
		if cont != null:
			cont.visible = (String(k) == target_id)
	var tab_titles := {
		"general": "General",
		"video": "Video",
		"audio": "Audio",
		"controller": "Controller",
		"session": "Session & Safety",
		"controls": "Controls"
	}
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	for k in _settings_tab_buttons.keys():
		var btn := _settings_tab_buttons[k] as Button
		if btn != null:
			var base := String(tab_titles.get(k, String(k).capitalize()))
			var is_sel: bool = String(k) == target_id
			btn.text = ("● " + base) if is_sel else base
			UITheme.style_pill(btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_sel, 6)
	if target_id == "session":
		_rebuild_session_roster_ui()
	_update_settings_header_and_footer()

func _reset_footer_confirms() -> void:
	_confirm_reset_char = false
	_confirm_return_title = false
	_confirm_quit_game = false
	if _reset_char_btn:
		_reset_char_btn.text = "Reset Character"
	if _return_title_btn:
		_return_title_btn.text = "Return to Title"
	if _quit_game_btn:
		_quit_game_btn.text = "Quit Game"

func enqueue_banner_toast(title: String, subtitle: String = "", accent: Color = UITheme.COLOR_BRASS_BRIGHT) -> void:
	_banner_queue.append({
		"title": title,
		"subtitle": subtitle,
		"accent": accent
	})

func _close_all_panels() -> void:
	for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel]:
		if p:
			p.visible = false
	if esc_menu_backdrop:
		esc_menu_backdrop.visible = false
	_reset_footer_confirms()
	if _paused_by_esc_menu:
		if world:
			world.is_paused = false
		_paused_by_esc_menu = false
	if not game_started and _opened_settings_from_title:
		if start_panel:
			start_panel.visible = true
			_show_start_view("title")
		_opened_settings_from_title = false
		if player:
			player.set_ui_blocking(true)
	elif player and game_started:
		player.set_ui_blocking(false)
	_update_core_loop_visibility()

func _process(delta: float) -> void:
	if player == null or progression == null or combat == null:
		return
	if not game_started:
		return

	if dialogue_system:
		dialogue_system.tick_ambient_whispers(delta, player.current_region, player.ui_blocking_input)

	var yaw_deg := fposmod(-rad_to_deg(player.rotation.y), 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var cardinal := String(dirs[int(round(yaw_deg / 45.0)) % 8])
	var time_str := world.get_time_string() if world else "12:00"
	var shrine_hint := ""
	if world and progression.pathway == "Unawakened Mortal":
		shrine_hint = "  ·  " + world.get_nearest_shrine_hint(player.global_position)
	var mode_tag := "  ·  [CREATIVE%s]" % (" · FLY" if player.is_flying else "") if player.creative_mode else ""
	var build_tag := ("  ·  [BUILD: %s]" % PlayerController.BUILD_TOOLS[player.build_tool_index].to_upper()) if player.build_mode_active else ""
	if compass_label:
		compass_label.text = "%s %03d°  ·  %s  ·  %s%s%s%s" % [
			cardinal, int(yaw_deg), player.current_region, time_str, mode_tag, build_tag, shrine_hint
		]

	if world != null and minimap_tex_rect != null and minimap_image != null:
		var cur_c := world.world_to_chunk(player.global_position)
		if _minimap_dirty or cur_c != _last_minimap_chunk or absf(wrapf(yaw_deg - _last_minimap_yaw, -180.0, 180.0)) > 15.0:
			_last_minimap_chunk = cur_c
			_last_minimap_yaw = yaw_deg
			_minimap_dirty = false
			_refresh_minimap_texture()

	var hc: bool = settings_system != null and settings_system.high_contrast_hud

	# Top-Left Vitals, Sequence Crest, Aura Pill & Weather/Crisis Telemetry
	if sequence_crest_label != null and sequence_crest_panel != null:
		if progression.sequence_rank >= 10:
			sequence_crest_label.text = "MORTAL · Unawakened"
			sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
		else:
			sequence_crest_label.text = "SEQ %d · %s" % [progression.sequence_rank, progression.pathway]
			sequence_crest_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)

	if aura_pill_label != null:
		var aura_text: String = "Aura: Unlearned"
		if player.aura_haki:
			var ap: Array[String] = []
			if player.aura_haki.armament_unlocked:
				ap.append("Arm %d [%s]" % [player.aura_haki.armament_stage, "ON" if player.aura_haki.armament_active else "OFF"])
			if player.aura_haki.observation_unlocked:
				ap.append("Obs %d/%d" % [player.aura_haki.observation_dodges, player.aura_haki.get_max_observation_dodges()])
			if not ap.is_empty():
				aura_text = " · ".join(ap)
		aura_pill_label.text = aura_text

	var red_motion: bool = settings_system != null and settings_system.reduced_motion
	if hp_bar != null and hp_val_label != null:
		var max_hp_v: float = maxf(1.0, progression.max_hp)
		var cur_hp: float = clampf(progression.hp, 0.0, progression.max_hp)
		hp_bar.max_value = max_hp_v
		hp_bar.value = cur_hp
		hp_val_label.text = "%.0f / %.0f" % [progression.hp, progression.max_hp]
		if _hp_ghost_value < 0.0 or cur_hp > _hp_ghost_value:
			_hp_ghost_value = cur_hp
			_hp_ghost_hold = 0.0
		elif cur_hp < _last_hp_value:
			_hp_ghost_hold = 0.25
		if _hp_ghost_hold > 0.0:
			_hp_ghost_hold = maxf(0.0, _hp_ghost_hold - delta)
		elif _hp_ghost_value > cur_hp:
			_hp_ghost_value = lerpf(_hp_ghost_value, cur_hp, clampf(1.8 * delta, 0.0, 1.0))
			if absf(_hp_ghost_value - cur_hp) < 0.25:
				_hp_ghost_value = cur_hp
		_last_hp_value = cur_hp
		if hp_ghost_bar != null:
			hp_ghost_bar.max_value = max_hp_v
			hp_ghost_bar.value = _hp_ghost_value
		if cur_hp / max_hp_v <= 0.25 and cur_hp > 0.0:
			if red_motion:
				hp_bar.modulate = Color(1.0, 0.72, 0.72, 1.0)
				hp_val_label.add_theme_color_override("font_color", UITheme.COLOR_CRIMSON_BRIGHT)
			else:
				_low_hp_pulse_accum += delta * 6.0
				var p_t: float = 0.5 + 0.5 * sin(_low_hp_pulse_accum)
				hp_bar.modulate = Color(1.0, lerpf(0.55, 1.0, p_t), lerpf(0.55, 1.0, p_t), 1.0)
				hp_val_label.add_theme_color_override("font_color", UITheme.COLOR_CRIMSON_BRIGHT.lerp(UITheme.COLOR_PARCHMENT, p_t))
		else:
			_low_hp_pulse_accum = 0.0
			hp_bar.modulate = Color.WHITE
			hp_val_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)

	if stamina_bar != null and stamina_val_label != null:
		stamina_bar.max_value = maxf(1.0, progression.max_stamina)
		stamina_bar.value = clampf(progression.stamina, 0.0, progression.max_stamina)
		stamina_val_label.text = "%.0f / %.0f" % [progression.stamina, progression.max_stamina]
	if spirit_bar != null and spirit_val_label != null:
		spirit_bar.max_value = maxf(1.0, progression.max_spirituality)
		spirit_bar.value = clampf(progression.spirituality, 0.0, progression.max_spirituality)
		spirit_val_label.text = "%.0f / %.0f" % [progression.spirituality, progression.max_spirituality]

	_sync_weather_pill(delta, hc)

	# Bottom-Left Decluttered Player Identity, Economy & Active Quest Objective
	var lock_tag := (" · LOCKED: %s" % player.locked_target.tier) if is_instance_valid(player.locked_target) else ""
	var combo_tag := (" · COMBO %d/3" % player.combo_step) if player.combo_step > 0 else ""
	var q_line := story_system.get_active_quest_hud_line() if story_system else ""
	if q_line.is_empty():
		q_line = "Seek Unknown Pathway Shrines [E] across the realm"
	if stat_points_badge != null and stat_points_badge_lbl != null:
		var has_pts: bool = progression.unspent_stat_points > 0
		stat_points_badge.visible = has_pts
		if has_pts:
			stat_points_badge_lbl.text = "★ %d Unspent Stat Pts — Press [Tab]" % progression.unspent_stat_points
	if status_label != null:
		status_label.text = "%s (%s · %s) · Lvl %d%s%s\n%s · %dg · %d Gems · %d Stat Pts\nHunger %.0f%% · Hydration %.0f%%\n%s" % [
			progression.character_name, progression.culture, progression.race_name, progression.level, lock_tag, combo_tag,
			progression.line_of_work, progression.gold_pounds, progression.race_gems, progression.unspent_stat_points,
			combat.hunger, combat.hydration, q_line
		]

	# Bottom-Center 4-Slot Hotbar Pills
	for s in range(1, 5):
		var sname := combat.get_slot_display_name(s, progression)
		var is_active_slot: bool = (s == combat.active_slot)
		var idx: int = s - 1
		if idx < _hotbar_slot_labels.size():
			_hotbar_slot_labels[idx].text = ("● [%d] %s" if is_active_slot else "[%d] %s") % [s, sname]
			_hotbar_slot_labels[idx].add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT if is_active_slot else UITheme.COLOR_PARCHMENT)
		if idx < _hotbar_slot_panels.size() and _last_active_hotbar_slot != combat.active_slot:
			UITheme.style_pill(_hotbar_slot_panels[idx], UITheme.COLOR_BRASS_BRIGHT if is_active_slot else UITheme.COLOR_BRASS, UITheme.COLOR_ELEVATED if is_active_slot else UITheme.COLOR_OBSIDIAN, hc, is_active_slot, 6)
	_last_active_hotbar_slot = combat.active_slot

	# Target Lock-On Boss HP / Shield / Torpor / Phase-II card
	var target := player.locked_target
	if is_instance_valid(target):
		target_panel.visible = game_started and not player.ui_blocking_input
		var target_title := "%s Lvl %d" % [target.species_name.replace("_", " "), target.wild_level]
		if target.tier == "Boss" or target.temperament == "Alpha":
			target_title = "[BOSS] " + target_title
		target_name_label.text = target_title
		var t_max_hp: float = maxf(1.0, target.max_hp)
		var t_cur_hp: float = maxf(0.0, target.hp)
		target_health_bar.max_value = t_max_hp
		target_health_bar.value = t_cur_hp
		var tid: int = target.get_instance_id()
		if tid != _last_target_id or _target_ghost_value < 0.0 or t_cur_hp > _target_ghost_value:
			_last_target_id = tid
			_target_ghost_value = t_cur_hp
			_target_ghost_hold = 0.0
		elif t_cur_hp < _last_target_hp:
			_target_ghost_hold = 0.25
		if _target_ghost_hold > 0.0:
			_target_ghost_hold = maxf(0.0, _target_ghost_hold - delta)
		elif _target_ghost_value > t_cur_hp:
			_target_ghost_value = lerpf(_target_ghost_value, t_cur_hp, clampf(1.8 * delta, 0.0, 1.0))
			if absf(_target_ghost_value - t_cur_hp) < 0.25:
				_target_ghost_value = t_cur_hp
		_last_target_hp = t_cur_hp
		if target_health_ghost_bar != null:
			target_health_ghost_bar.max_value = t_max_hp
			target_health_ghost_bar.value = _target_ghost_value
		var target_status := "%s | %s" % [target.tier, target.creature_class]
		if target.shield_hp > 0.0:
			target_status += " | Shield %.0f" % target.shield_hp
		if target.torpor > 0.0:
			target_status += " | Torpor %d%%" % int(target.torpor / maxf(1.0, target.max_torpor) * 100.0)
		if target.boss_phase >= 2:
			target_status += " | PHASE II — ENRAGED"
		target_status_label.text = target_status
	else:
		target_panel.visible = false
		_last_target_id = 0
		_target_ghost_value = -1.0

	# Bottom-Center [Z][X][C][V][F] Skill Bar Pills
	var z_rem: float = maxf(0.0, float(combat.skill_cooldowns["Z"]))
	var x_rem: float = maxf(0.0, float(combat.skill_cooldowns["X"]))
	var c_rem: float = maxf(0.0, float(combat.skill_cooldowns["C"]))
	var v_rem: float = maxf(0.0, racial.cooldown_remaining) if racial else 0.0
	var f_rem: float = maxf(0.0, combat.parry_cooldown_timer)
	var z_cd := "READY" if z_rem <= 0.0 else "%.1fs" % z_rem
	var x_cd := "READY" if x_rem <= 0.0 else "%.1fs" % x_rem
	var c_cd := "READY" if c_rem <= 0.0 else "%.1fs" % c_rem
	var v_cd := ("READY" if v_rem <= 0.0 else "%.1fs" % v_rem) if racial else "--"
	var f_cd := "READY" if f_rem <= 0.0 else "%.1fs" % f_rem
	var skill_entries: Array[Array] = [
		["Z", "Skill 1", z_cd, z_cd == "READY", UITheme.COLOR_VIOLET, z_rem],
		["X", "Skill 2", x_cd, x_cd == "READY", UITheme.COLOR_VIOLET, x_rem],
		["C", "Skill 3", c_cd, c_cd == "READY", UITheme.COLOR_VIOLET, c_rem],
		["V", "Bloodline", v_cd, v_cd == "READY", UITheme.COLOR_EMERALD, v_rem],
		["F", "Parry", f_cd, f_cd == "READY", UITheme.COLOR_BRASS, f_rem]
	]
	for entry: Array in skill_entries:
		var k_id: String = String(entry[0])
		var k_label: String = String(entry[1])
		var k_cd_txt: String = String(entry[2])
		var is_ready: bool = bool(entry[3])
		var accent_col: Color = entry[4] as Color
		var cd_rem: float = float(entry[5])
		if _skillbar_pills.has(k_id):
			var pill_info: Dictionary = _skillbar_pills[k_id] as Dictionary
			var p_lbl: Label = pill_info["label"] as Label
			var p_pan: PanelContainer = pill_info["panel"] as PanelContainer
			var p_bar: ProgressBar = pill_info.get("bar", null) as ProgressBar
			p_lbl.text = "[%s] %s: %s" % [k_id, k_label, k_cd_txt]
			p_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if is_ready else UITheme.COLOR_TEXT_DISABLED)
			if p_bar != null:
				if is_ready or cd_rem <= 0.0:
					pill_info["max_cd"] = 0.0
					p_bar.value = 1.0
				else:
					var m_cd: float = maxf(float(pill_info.get("max_cd", 0.0)), cd_rem)
					pill_info["max_cd"] = m_cd
					p_bar.value = clampf(1.0 - cd_rem / maxf(0.1, m_cd), 0.0, 1.0)
			var prev_ready: Variant = _last_skill_ready_states.get(k_id, null)
			if prev_ready == null or bool(prev_ready) != is_ready:
				UITheme.style_pill(p_pan, accent_col if is_ready else UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_SLATE if is_ready else UITheme.COLOR_OBSIDIAN, hc, is_ready, 6)
				if p_bar != null:
					UITheme.style_progress_bar(p_bar, accent_col if is_ready else UITheme.COLOR_TEXT_DISABLED, UITheme.COLOR_OBSIDIAN, accent_col, hc)
				if prev_ready != null and not bool(prev_ready) and is_ready and not red_motion and p_pan.is_inside_tree():
					var tw: Tween = create_tween()
					p_pan.modulate = Color(1.45, 1.35, 1.05, 1.0)
					tw.tween_property(p_pan, "modulate", Color.WHITE, 0.25)
				_last_skill_ready_states[k_id] = is_ready

	# Non-blocking top-center Banner Toast Queue (2.5s fade, reduced_motion-safe)
	if banner_toast_panel != null:
		if not _banner_active and not _banner_queue.is_empty():
			var next_b: Dictionary = _banner_queue[0]
			_banner_queue.remove_at(0)
			_banner_active = true
			_banner_timer = 2.5
			banner_toast_title_label.text = String(next_b.get("title", ""))
			banner_toast_sub_label.text = String(next_b.get("subtitle", ""))
			var acc: Color = next_b.get("accent", UITheme.COLOR_BRASS_BRIGHT) as Color
			banner_toast_title_label.add_theme_color_override("font_color", acc)
			UITheme.style_panel(banner_toast_panel, true, acc, hc, 14, 10)
			banner_toast_panel.modulate.a = 1.0
			banner_toast_panel.visible = true
		elif _banner_active:
			_banner_timer -= delta
			if _banner_timer <= 0.0:
				_banner_active = false
				banner_toast_panel.visible = false
				banner_toast_panel.modulate.a = 1.0
			elif not red_motion and _banner_timer < 0.5:
				banner_toast_panel.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0)
			else:
				banner_toast_panel.modulate.a = 1.0

	# Proximity [E] Interact Prompt
	if interact_prompt_panel != null and interact_prompt_label != null:
		if game_started and not player.ui_blocking_input:
			var near := player.get_nearby_interactable()
			if not near.is_empty():
				interact_prompt_panel.visible = true
				interact_prompt_label.text = "Press [E] to %s" % near["label"]
			else:
				interact_prompt_panel.visible = false
		else:
			interact_prompt_panel.visible = false

	if mobile_overlay and crossplay:
		mobile_overlay.visible = crossplay.is_mobile_device and game_started and not player.ui_blocking_input

	if map_panel and map_panel.visible:
		_map_refresh_accum += delta
		if _map_refresh_accum >= 0.4:
			_map_refresh_accum = 0.0
			_refresh_map_info_text()

	if perf_stats_panel and perf_stats_panel.visible and perf_stats_label:
		_perf_refresh_accum += delta
		if _perf_refresh_accum >= 0.4:
			_perf_refresh_accum = 0.0
			var fps := Engine.get_frames_per_second()
			var ms := (1000.0 / maxf(1.0, float(fps)))
			var ram_mb := OS.get_static_memory_usage() / 1048576.0
			var act_c := optimizer.active_chunk_ring.size() if optimizer else 0
			var cap_c := optimizer.get_max_active_chunks() if optimizer else 0
			var warm_c := world._warm_mesh_cache.size() if world else 0
			var net_str := "%s (%d peers)" % [crossplay.network_mode, crossplay.connected_peers.size()] if crossplay else "SOLO"
			perf_stats_label.text = "PERF: %d FPS (%.1fms) | RAM %.0f MB | Chunks %d/%d (Warm %d) | %s" % [
				fps, ms, ram_mb, act_c, cap_c, warm_c, net_str
			]

func _sync_weather_pill(delta: float, hc: bool) -> void:
	if weather_pill_panel == null or weather_title_label == null or weather_detail_label == null:
		return
	var red_motion: bool = settings_system != null and settings_system.reduced_motion
	if weather_system != null:
		var summary: Dictionary = weather_system.get_status_summary()
		var w_label: String = String(summary.get("label", "Clear Skies"))
		var w_speed: float = float(summary.get("wind_speed", 0.0))
		var is_crisis: bool = bool(summary.get("is_crisis", false))
		var raw_effects: Variant = summary.get("effects", [])
		var eff_list: Array[String] = []
		if raw_effects is Array:
			for e_raw in (raw_effects as Array):
				eff_list.append(String(e_raw))
		var badge_col: Color = summary.get("badge_color", UITheme.COLOR_PARCHMENT) as Color
		weather_title_label.text = "%s · Wind %.1f m/s" % [w_label, w_speed]
		weather_title_label.add_theme_color_override("font_color", badge_col)
		if eff_list.is_empty():
			weather_detail_label.text = "%s · Calm Atmosphere" % String(summary.get("biome", "Realm"))
		else:
			weather_detail_label.text = " · ".join(eff_list)
		if is_crisis:
			_weather_pulse_accum += delta * 3.8
			var pulse: float = 0.5 if red_motion else (0.5 + 0.5 * sin(_weather_pulse_accum))
			var border_col: Color = UITheme.COLOR_CRIMSON_BRIGHT.lerp(UITheme.COLOR_VIOLET, pulse)
			var bg_col: Color = Color("#241118").lerp(Color("#1F152B"), pulse)
			UITheme.style_pill(weather_pill_panel, border_col, bg_col, true, true, 8)
			_last_weather_crisis_state = true
		elif _last_weather_crisis_state:
			UITheme.style_pill(weather_pill_panel, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 8)
			_last_weather_crisis_state = false
	else:
		weather_title_label.text = "Clear Skies · Wind 1.5 m/s"
		weather_title_label.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT)
		weather_detail_label.text = "Calm Atmosphere"

func _has_open_modal_panel() -> bool:
	if not game_started:
		return true
	if start_panel != null and start_panel.visible:
		return true
	for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel]:
		if p != null and p.visible:
			return true
	return false

func _update_core_loop_visibility() -> void:
	if loop_hud == null:
		return
	if core_loop == null or not core_loop.active or core_loop.completed or _has_open_modal_panel():
		loop_hud.visible = false
	else:
		if _tl_cluster != null:
			var tl_h: float = maxf(_tl_cluster.size.y, _tl_cluster.get_combined_minimum_size().y)
			var next_top: float = maxf(248.0, _tl_cluster.position.y + tl_h + 12.0)
			var panel_h: float = maxf(238.0, maxf(loop_hud.offset_bottom - loop_hud.offset_top, loop_hud.get_combined_minimum_size().y))
			loop_hud.offset_top = next_top
			loop_hud.offset_bottom = next_top + panel_h
		loop_hud.visible = true

func _sync_gameplay_hud_visibility() -> void:
	var show_hud: bool = game_started
	var show_mm: bool = show_hud and (settings_system == null or settings_system.show_minimap)
	var show_xhair: bool = show_hud and (settings_system == null or settings_system.show_crosshair)
	var show_perf: bool = show_hud and (settings_system != null and settings_system.show_performance_stats)
	var show_legend: bool = show_hud and (settings_system == null or settings_system.show_controls_legend)

	if _tl_cluster != null:
		_tl_cluster.visible = show_hud
	if vitals_panel != null:
		vitals_panel.visible = show_hud
	if esc_menu_btn != null:
		esc_menu_btn.visible = show_hud
	if perf_stats_panel != null:
		perf_stats_panel.visible = show_perf
	if top_panel != null:
		top_panel.visible = show_hud
	if hb_panel != null:
		hb_panel.visible = show_hud
	if bl_panel != null:
		bl_panel.visible = show_hud
	if br_panel != null:
		br_panel.visible = show_hud
	if minimap_panel != null:
		minimap_panel.visible = show_mm
	if crosshair_label != null:
		crosshair_label.visible = show_xhair
	if controls_legend_label != null:
		controls_legend_label.visible = show_legend
	if not show_hud:
		if target_panel != null:
			target_panel.visible = false
		if interact_prompt_panel != null:
			interact_prompt_panel.visible = false
		if subtitle_panel != null:
			subtitle_panel.visible = false
	_update_core_loop_visibility()

func _build_hud() -> void:
	# === TOP-LEFT CLUSTER: Vitals, Sequence Rank Crest, Aura & Live Weather/Crisis Pill + [Esc] & Perf ===
	_tl_cluster = VBoxContainer.new()
	_tl_cluster.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tl_cluster.offset_left = 12
	_tl_cluster.offset_top = 10
	_tl_cluster.offset_right = 376
	_tl_cluster.offset_bottom = 242
	_tl_cluster.add_theme_constant_override("separation", 6)
	_tl_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tl_cluster)
	_tl_cluster.resized.connect(func():
		if loop_hud != null and loop_hud.visible:
			_update_core_loop_visibility()
	)

	vitals_panel = PanelContainer.new()
	vitals_panel.custom_minimum_size = Vector2(360.0, 0.0)
	var vit_v := VBoxContainer.new()
	vit_v.add_theme_constant_override("separation", 5)

	# Row 1: Sequence 9 -> 0 Crest + Aura Pill
	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 6)

	sequence_crest_panel = PanelContainer.new()
	sequence_crest_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sequence_crest_label = Label.new()
	sequence_crest_label.text = "MORTAL · Unawakened"
	sequence_crest_label.add_theme_font_size_override("font_size", 12)
	sequence_crest_panel.add_child(sequence_crest_label)
	crest_row.add_child(sequence_crest_panel)

	aura_pill_panel = PanelContainer.new()
	aura_pill_label = Label.new()
	aura_pill_label.text = "Aura: Unlearned"
	aura_pill_label.add_theme_font_size_override("font_size", 12)
	aura_pill_panel.add_child(aura_pill_label)
	crest_row.add_child(aura_pill_panel)
	vit_v.add_child(crest_row)

	# Row 2-4: HP / Stamina / Spirit ProgressBars + explicit numeric text labels
	var bars_grid := GridContainer.new()
	bars_grid.columns = 3
	bars_grid.add_theme_constant_override("h_separation", 8)
	bars_grid.add_theme_constant_override("v_separation", 4)

	var make_vital_row := func(lbl_txt: String) -> Array:
		var k_lbl := Label.new()
		k_lbl.text = lbl_txt
		k_lbl.custom_minimum_size = Vector2(36.0, 16.0)
		k_lbl.add_theme_font_size_override("font_size", 12)
		k_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
		bars_grid.add_child(k_lbl)

		if lbl_txt == "HP":
			var hp_wrap := Control.new()
			hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hp_wrap.custom_minimum_size = Vector2(160.0, 16.0)
			hp_ghost_bar = ProgressBar.new()
			hp_ghost_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
			hp_ghost_bar.show_percentage = false
			hp_ghost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hp_wrap.add_child(hp_ghost_bar)

			var bar := ProgressBar.new()
			bar.set_anchors_preset(Control.PRESET_FULL_RECT)
			bar.show_percentage = false
			hp_wrap.add_child(bar)
			bars_grid.add_child(hp_wrap)

			var v_lbl := Label.new()
			v_lbl.text = "100 / 100"
			v_lbl.custom_minimum_size = Vector2(78.0, 16.0)
			v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v_lbl.add_theme_font_size_override("font_size", 12)
			bars_grid.add_child(v_lbl)
			return [bar, v_lbl]

		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(160.0, 16.0)
		bar.show_percentage = false
		bars_grid.add_child(bar)

		var v_lbl := Label.new()
		v_lbl.text = "100 / 100"
		v_lbl.custom_minimum_size = Vector2(78.0, 16.0)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.add_theme_font_size_override("font_size", 12)
		bars_grid.add_child(v_lbl)
		return [bar, v_lbl]

	var hp_pair: Array = make_vital_row.call("HP")
	hp_bar = hp_pair[0] as ProgressBar
	hp_val_label = hp_pair[1] as Label

	var sta_pair: Array = make_vital_row.call("STA")
	stamina_bar = sta_pair[0] as ProgressBar
	stamina_val_label = sta_pair[1] as Label

	var spi_pair: Array = make_vital_row.call("SPI")
	spirit_bar = spi_pair[0] as ProgressBar
	spirit_val_label = spi_pair[1] as Label
	vit_v.add_child(bars_grid)

	# Row 5: Live Weather / Occult Crisis Pill
	weather_pill_panel = PanelContainer.new()
	var w_v := VBoxContainer.new()
	w_v.add_theme_constant_override("separation", 1)
	weather_title_label = Label.new()
	weather_title_label.text = "Clear Skies · Wind 1.5 m/s"
	weather_title_label.add_theme_font_size_override("font_size", 12)
	w_v.add_child(weather_title_label)
	weather_detail_label = Label.new()
	weather_detail_label.text = "Calm Atmosphere"
	weather_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	weather_detail_label.add_theme_font_size_override("font_size", 11)
	weather_detail_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	w_v.add_child(weather_detail_label)
	weather_pill_panel.add_child(w_v)
	vit_v.add_child(weather_pill_panel)

	vitals_panel.add_child(vit_v)
	_tl_cluster.add_child(vitals_panel)

	# Row beneath Vitals: [Esc] Menu Button (>= 44px) + Optional Perf Stats Pill
	var tl_action_row := HBoxContainer.new()
	tl_action_row.add_theme_constant_override("separation", 8)
	tl_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	esc_menu_btn = Button.new()
	esc_menu_btn.text = "[Esc] Menu"
	esc_menu_btn.custom_minimum_size = Vector2(138.0, float(UITheme.MIN_TARGET_PX))
	esc_menu_btn.visible = false
	esc_menu_btn.pressed.connect(func():
		open_settings_page("general")
	)
	tl_action_row.add_child(esc_menu_btn)

	perf_stats_panel = PanelContainer.new()
	perf_stats_panel.visible = false
	perf_stats_label = Label.new()
	perf_stats_label.text = "PERF: -- FPS"
	perf_stats_label.add_theme_font_size_override("font_size", 12)
	perf_stats_panel.add_child(perf_stats_label)
	tl_action_row.add_child(perf_stats_panel)
	_tl_cluster.add_child(tl_action_row)

	# === TOP-CENTER COMPASS / REGION / TIME PILL + LOCK-ON TARGET CARD ===
	top_panel = PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.offset_left = -250
	top_panel.offset_right = 250
	top_panel.offset_top = 10
	top_panel.offset_bottom = 48
	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_size_override("font_size", 13)
	top_panel.add_child(compass_label)
	add_child(top_panel)

	target_panel = PanelContainer.new()
	target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	target_panel.offset_left = -250
	target_panel.offset_right = 250
	target_panel.offset_top = 56
	target_panel.offset_bottom = 132
	target_panel.visible = false
	var target_v := VBoxContainer.new()
	target_v.add_theme_constant_override("separation", 4)
	target_name_label = Label.new()
	target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_name_label.add_theme_font_size_override("font_size", 14)
	target_v.add_child(target_name_label)
	var t_bar_wrap := Control.new()
	t_bar_wrap.custom_minimum_size = Vector2(0, 18)
	t_bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_health_ghost_bar = ProgressBar.new()
	target_health_ghost_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	target_health_ghost_bar.show_percentage = false
	target_health_ghost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_bar_wrap.add_child(target_health_ghost_bar)
	target_health_bar = ProgressBar.new()
	target_health_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	target_health_bar.show_percentage = true
	t_bar_wrap.add_child(target_health_bar)
	target_v.add_child(t_bar_wrap)
	target_status_label = Label.new()
	target_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_status_label.add_theme_font_size_override("font_size", 12)
	target_v.add_child(target_status_label)
	target_panel.add_child(target_v)
	add_child(target_panel)

	# === TOP-CENTER NON-BLOCKING BANNER TOAST ===
	banner_toast_panel = PanelContainer.new()
	banner_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_toast_panel.offset_left = -240
	banner_toast_panel.offset_right = 240
	banner_toast_panel.offset_top = 56
	banner_toast_panel.offset_bottom = 114
	banner_toast_panel.visible = false
	banner_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bt_v := VBoxContainer.new()
	bt_v.add_theme_constant_override("separation", 2)
	bt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_toast_title_label = Label.new()
	banner_toast_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_toast_title_label.add_theme_font_size_override("font_size", 14)
	bt_v.add_child(banner_toast_title_label)
	banner_toast_sub_label = Label.new()
	banner_toast_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_toast_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_toast_sub_label.add_theme_font_size_override("font_size", 12)
	bt_v.add_child(banner_toast_sub_label)
	banner_toast_panel.add_child(bt_v)
	add_child(banner_toast_panel)

	# === TOP-RIGHT FRAMED FOG-OF-WAR MINIMAP ===
	minimap_panel = PanelContainer.new()
	minimap_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap_panel.offset_left = -172
	minimap_panel.offset_right = -12
	minimap_panel.offset_top = 10
	minimap_panel.offset_bottom = 186
	var mm_v := VBoxContainer.new()
	mm_v.add_theme_constant_override("separation", 4)
	minimap_image = Image.create(45, 45, false, Image.FORMAT_RGB8)
	minimap_image.fill(Color(0.08, 0.10, 0.14))
	minimap_texture = ImageTexture.create_from_image(minimap_image)
	minimap_tex_rect = TextureRect.new()
	minimap_tex_rect.texture = minimap_texture
	minimap_tex_rect.custom_minimum_size = Vector2(138, 138)
	minimap_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	minimap_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mm_v.add_child(minimap_tex_rect)
	minimap_footer_label = Label.new()
	minimap_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_footer_label.add_theme_font_size_override("font_size", 11)
	minimap_footer_label.text = "[0, 0]"
	mm_v.add_child(minimap_footer_label)
	minimap_panel.add_child(mm_v)
	add_child(minimap_panel)

	# === CENTER CROSSHAIR ===
	crosshair_label = Label.new()
	crosshair_label.text = "+"
	crosshair_label.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_label.offset_left = -8
	crosshair_label.offset_top = -12
	add_child(crosshair_label)

	# === PROXIMITY [E] INTERACT PROMPT (above Bottom-Center Hotbar) ===
	interact_prompt_panel = PanelContainer.new()
	interact_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_prompt_panel.offset_left = -210
	interact_prompt_panel.offset_right = 210
	interact_prompt_panel.offset_bottom = -108
	interact_prompt_panel.offset_top = -146
	interact_prompt_panel.visible = false
	interact_prompt_label = Label.new()
	interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interact_prompt_label.add_theme_font_size_override("font_size", 14)
	interact_prompt_panel.add_child(interact_prompt_label)
	add_child(interact_prompt_panel)

	# === BOTTOM-CENTER 4-SLOT HOTBAR + [Z][X][C][V][F] SKILL PILLS ===
	hb_panel = PanelContainer.new()
	hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb_panel.offset_left = -410
	hb_panel.offset_right = 410
	hb_panel.offset_bottom = -12
	hb_panel.offset_top = -96
	var hb_v := VBoxContainer.new()
	hb_v.add_theme_constant_override("separation", 6)

	var skill_row := HBoxContainer.new()
	skill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	skill_row.add_theme_constant_override("separation", 6)
	_skillbar_pills.clear()
	for k_id: String in ["Z", "X", "C", "V", "F"]:
		var sp_pan := PanelContainer.new()
		var sp_v := VBoxContainer.new()
		sp_v.add_theme_constant_override("separation", 2)
		var sp_lbl := Label.new()
		sp_lbl.text = "[%s] READY" % k_id
		sp_lbl.add_theme_font_size_override("font_size", 12)
		sp_v.add_child(sp_lbl)
		var sp_bar := ProgressBar.new()
		sp_bar.min_value = 0.0
		sp_bar.max_value = 1.0
		sp_bar.value = 1.0
		sp_bar.show_percentage = false
		sp_bar.custom_minimum_size = Vector2(0.0, 4.0)
		sp_v.add_child(sp_bar)
		sp_pan.add_child(sp_v)
		skill_row.add_child(sp_pan)
		_skillbar_pills[k_id] = {"panel": sp_pan, "label": sp_lbl, "bar": sp_bar, "max_cd": 0.0}
	hb_v.add_child(skill_row)

	var hotbar_row := HBoxContainer.new()
	hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_row.add_theme_constant_override("separation", 6)
	_hotbar_slot_panels.clear()
	_hotbar_slot_labels.clear()
	for slot_idx: int in range(1, 5):
		var slot_pan := PanelContainer.new()
		slot_pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot_lbl := Label.new()
		slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_lbl.text = "[%d]" % slot_idx
		slot_lbl.add_theme_font_size_override("font_size", 13)
		slot_pan.add_child(slot_lbl)
		hotbar_row.add_child(slot_pan)
		_hotbar_slot_panels.append(slot_pan)
		_hotbar_slot_labels.append(slot_lbl)
	hb_v.add_child(hotbar_row)

	hb_panel.add_child(hb_v)
	add_child(hb_panel)

	# === BOTTOM-LEFT COMPACT IDENTITY / ECONOMY / QUEST CARD ===
	bl_panel = PanelContainer.new()
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl_panel.offset_left = 12
	bl_panel.offset_right = 372
	bl_panel.offset_bottom = -108
	bl_panel.offset_top = -224
	var bl_v := VBoxContainer.new()
	bl_v.add_theme_constant_override("separation", 4)
	stat_points_badge = PanelContainer.new()
	stat_points_badge.visible = false
	stat_points_badge_lbl = Label.new()
	stat_points_badge_lbl.text = "★ Unspent Stat Pts — Press [Tab]"
	stat_points_badge_lbl.add_theme_font_size_override("font_size", 11)
	stat_points_badge.add_child(stat_points_badge_lbl)
	bl_v.add_child(stat_points_badge)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 12)
	bl_v.add_child(status_label)
	bl_panel.add_child(bl_v)
	add_child(bl_panel)

	# === BOTTOM-RIGHT EVENT LOG & COMPACT CONTROLS LEGEND ===
	br_panel = PanelContainer.new()
	br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br_panel.offset_right = -12
	br_panel.offset_left = -380
	br_panel.offset_bottom = -108
	br_panel.offset_top = -270
	var br_v := VBoxContainer.new()
	br_v.add_theme_constant_override("separation", 4)
	controls_legend_label = Label.new()
	controls_legend_label.text = "[1-4] Hotbar · [LMB/RMB] Strike/Aim · [Q] Dodge · [F] Parry\n[Z/X/C/V] Skills · [E] Interact · [N] Tree · [M] Map · [J] Journal · [Esc] Menu"
	controls_legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_legend_label.add_theme_font_size_override("font_size", 11)
	controls_legend_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	br_v.add_child(controls_legend_label)
	br_v.add_child(HSeparator.new())
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.add_theme_font_size_override("font_size", 12)
	br_v.add_child(log_label)
	br_panel.add_child(br_v)
	add_child(br_panel)

func _build_subtitle_bar() -> void:
	# Bottom-center typewriter subtitle bar cleanly stacked above interact prompt & hotbar
	subtitle_panel = PanelContainer.new()
	subtitle_panel.visible = false
	subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_panel.offset_left = -250
	subtitle_panel.offset_right = 250
	subtitle_panel.offset_bottom = -154
	subtitle_panel.offset_top = -236
	subtitle_label = Label.new()
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_panel.add_child(subtitle_label)
	add_child(subtitle_panel)

func _enforce_min_hit_targets(node: Node) -> void:
	if node == skill_constellation:
		return
	if node is Button:
		var b: Button = node as Button
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
	elif node is OptionButton:
		var ob: OptionButton = node as OptionButton
		ob.custom_minimum_size.y = maxf(ob.custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
	elif node is LineEdit:
		var le: LineEdit = node as LineEdit
		le.custom_minimum_size.y = maxf(le.custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
	for ch in node.get_children():
		_enforce_min_hit_targets(ch)

func _apply_high_contrast_theme() -> void:
	var scale_v: float = settings_system.ui_scale if settings_system != null else 1.0
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	_last_applied_ui_scale = scale_v
	_last_applied_hc = hc

	ui_theme = UITheme.build_theme(scale_v, hc)
	for child in get_children():
		if child is Control:
			(child as Control).theme = ui_theme

	# HUD Corner Panels & Modals
	for p in [top_panel, hb_panel, bl_panel, br_panel, vitals_panel, minimap_panel, perf_stats_panel, subtitle_panel]:
		UITheme.style_panel(p, false, UITheme.COLOR_BRASS, hc, 10, 8)
	for modal_p in [start_panel, stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel, target_panel, interact_prompt_panel]:
		UITheme.style_panel(modal_p, true, UITheme.COLOR_BRASS, hc, 14, 12)

	# Pills & Crest Badges
	if sequence_crest_panel != null:
		UITheme.style_pill(sequence_crest_panel, UITheme.COLOR_VIOLET, UITheme.COLOR_OBSIDIAN, hc, true, 8)
	if aura_pill_panel != null:
		UITheme.style_pill(aura_pill_panel, UITheme.COLOR_EMERALD, UITheme.COLOR_OBSIDIAN, hc, false, 8)
	if weather_pill_panel != null and not _last_weather_crisis_state:
		UITheme.style_pill(weather_pill_panel, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 8)
	if _mp_status_panel != null:
		UITheme.style_pill(_mp_status_panel, UITheme.COLOR_CYAN, UITheme.COLOR_OBSIDIAN, hc, false, 8)
	if stat_points_badge != null:
		UITheme.style_pill(stat_points_badge, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_ELEVATED, hc, true, 6)
	if stat_points_badge_lbl != null:
		stat_points_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	if banner_toast_panel != null:
		UITheme.style_panel(banner_toast_panel, true, UITheme.COLOR_BRASS_BRIGHT, hc, 14, 10)

	# ProgressBars (HP Crimson + Ghost, Stamina Emerald, Spirit Violet, Target Boss Crimson + Ghost)
	if hp_ghost_bar != null:
		UITheme.style_progress_bar(hp_ghost_bar, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(hp_bar, UITheme.COLOR_CRIMSON_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if hp_bar != null and hp_ghost_bar != null:
		hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	UITheme.style_progress_bar(stamina_bar, UITheme.COLOR_EMERALD, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(spirit_bar, UITheme.COLOR_VIOLET, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if target_health_ghost_bar != null:
		UITheme.style_progress_bar(target_health_ghost_bar, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(target_health_bar, UITheme.COLOR_CRIMSON_BRIGHT, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if target_health_bar != null and target_health_ghost_bar != null:
		target_health_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	for cbtn: Button in _modal_close_buttons:
		if cbtn != null:
			UITheme.style_button(cbtn, "danger", hc, float(UITheme.MIN_TARGET_PX))

	# Key Buttons & Interactive Targets (>= 44px Fitts's Law + 2px #EAE0CC Focus Ring)
	_enforce_min_hit_targets(self)
	if esc_menu_btn != null:
		UITheme.style_button(esc_menu_btn, "secondary", hc, 138.0)
	if _title_new_btn != null:
		UITheme.style_button(_title_new_btn, "primary", hc)
	if _title_continue_btn != null:
		UITheme.style_button(_title_continue_btn, "emerald", hc)
	if _title_mp_btn != null:
		UITheme.style_button(_title_mp_btn, "secondary", hc)
	if _title_settings_btn != null:
		UITheme.style_button(_title_settings_btn, "secondary", hc)
	if _title_quit_btn != null:
		UITheme.style_button(_title_quit_btn, "danger", hc)
	if _creator_enter_btn != null:
		UITheme.style_button(_creator_enter_btn, "primary", hc)
	if _creator_back_btn != null:
		UITheme.style_button(_creator_back_btn, "secondary", hc, 140.0)
	if _mp_host_btn != null:
		UITheme.style_button(_mp_host_btn, "primary", hc)
	if _mp_join_btn != null:
		UITheme.style_button(_mp_join_btn, "arcane", hc)
	if _mp_copy_btn != null:
		UITheme.style_button(_mp_copy_btn, "secondary", hc, 108.0)
	if _mp_disconnect_btn != null:
		UITheme.style_button(_mp_disconnect_btn, "danger", hc)
	if _mp_enter_world_btn != null:
		UITheme.style_button(_mp_enter_world_btn, "emerald", hc)
	if _mp_back_btn != null:
		UITheme.style_button(_mp_back_btn, "secondary", hc, 140.0)
	if _resume_menu_btn != null:
		UITheme.style_button(_resume_menu_btn, "primary", hc)
	if _save_world_btn != null:
		UITheme.style_button(_save_world_btn, "emerald", hc)
	if _reset_char_btn != null:
		UITheme.style_button(_reset_char_btn, "secondary", hc)
	if _return_title_btn != null:
		UITheme.style_button(_return_title_btn, "secondary", hc)
	if _quit_game_btn != null:
		UITheme.style_button(_quit_game_btn, "danger", hc)
	if _settings_close_x_btn != null:
		UITheme.style_button(_settings_close_x_btn, "danger", hc, 44.0)

	if not _settings_tab_buttons.is_empty():
		var tab_titles := {
			"general": "General",
			"video": "Video",
			"audio": "Audio",
			"controller": "Controller",
			"session": "Session & Safety",
			"controls": "Controls"
		}
		for k in _settings_tab_buttons.keys():
			var s_btn := _settings_tab_buttons[k] as Button
			if s_btn != null:
				var is_sel: bool = (String(k) == _active_settings_tab)
				var base: String = String(tab_titles.get(k, String(k).capitalize()))
				s_btn.text = ("● " + base) if is_sel else base
				UITheme.style_pill(s_btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_sel, 6)

	for row_card: PanelContainer in _mp_unimplemented_cards:
		if row_card != null:
			UITheme.style_panel(row_card, false, UITheme.COLOR_TEXT_DISABLED, hc, 8, 6)
	for badge_lbl: Label in _mp_unimplemented_badges:
		if badge_lbl != null:
			badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if hc else UITheme.COLOR_TEXT_DISABLED)

	if _male_toggle_btn != null and _female_toggle_btn != null:
		_sync_body_type_pills()
	if not _creator_tab_buttons.is_empty():
		_sync_creator_tab_pills()
	_rebuild_waygate_buttons()
	_rebuild_session_roster_ui()

	# Force hotbar/skillbar pill restyle on next update
	_last_active_hotbar_slot = -1
	_last_skill_ready_states.clear()

	# Propagate theme tokens to CoreLoopHUD, Item3DViewportCard & SkillTreeConstellation
	if loop_hud != null and loop_hud.has_method("apply_theme_tokens"):
		loop_hud.apply_theme_tokens(hc)
	for card in [start_asset_card, forge_asset_card, merchant_weapon_card, merchant_hook_card, merchant_armor_card, cauldron_asset_card, stats_asset_card]:
		if card != null:
			card.set_high_contrast(hc)
	if skill_constellation != null:
		skill_constellation.call("_apply_theme_tokens")
		skill_constellation.refresh()

func _build_starter_menu() -> void:
	# Left-docked Minecraft-style 3-view Main Menu so the right side keeps the live 3D rotating hero visible
	start_panel = PanelContainer.new()
	start_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	start_panel.offset_left = 18
	start_panel.offset_right = 568
	start_panel.offset_top = 20
	start_panel.offset_bottom = -20

	var root_margin := VBoxContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_theme_constant_override("separation", 8)

	# === VIEW A: TITLE HUB (<= 5 primary buttons, >= 48px height) ===
	_start_view_title = VBoxContainer.new()
	_start_view_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_view_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_start_view_title.add_theme_constant_override("separation", 10)

	var logo_rect := TextureRect.new()
	var logo_tex := load("res://assets/legends_of_taros_logo.jpg") as Texture2D
	if logo_tex:
		logo_rect.texture = logo_tex
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.custom_minimum_size = Vector2(0, 108)
		_start_view_title.add_child(logo_rect)

	var title_h := Label.new()
	title_h.text = "LEGENDS OF THE TAROS: THE DAY HAS COME"
	title_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_h.add_theme_font_size_override("font_size", 18)
	title_h.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_start_view_title.add_child(title_h)

	var title_sub := Label.new()
	title_sub.text = "Fifth Epoch Action RPG · 30 Arcane Paths · 45-Node Constellation"
	title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_sub.add_theme_font_size_override("font_size", 12)
	title_sub.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_start_view_title.add_child(title_sub)
	_start_view_title.add_child(HSeparator.new())

	# 1. Continue Journey
	var cont_box := VBoxContainer.new()
	cont_box.add_theme_constant_override("separation", 3)
	_title_continue_btn = Button.new()
	_title_continue_btn.text = "Continue Journey"
	_title_continue_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_title_continue_btn.pressed.connect(_continue_saved_game)
	cont_box.add_child(_title_continue_btn)
	_title_continue_sub_lbl = Label.new()
	_title_continue_sub_lbl.text = "No saved journey on disk yet"
	_title_continue_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_continue_sub_lbl.add_theme_font_size_override("font_size", 12)
	_title_continue_sub_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
	cont_box.add_child(_title_continue_sub_lbl)
	_start_view_title.add_child(cont_box)

	# 2. New Journey (Character Creator)
	_title_new_btn = Button.new()
	_title_new_btn.text = "New Journey (Character Creator)"
	_title_new_btn.custom_minimum_size = Vector2(0.0, 50.0)
	_title_new_btn.pressed.connect(func():
		_show_start_view("creator")
		_apply_live_preview()
	)
	_start_view_title.add_child(_title_new_btn)

	# 3. Multiplayer (Co-op Room)
	_title_mp_btn = Button.new()
	_title_mp_btn.text = "Multiplayer (Co-op Room)"
	_title_mp_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_title_mp_btn.pressed.connect(func():
		_show_start_view("multiplayer")
	)
	_start_view_title.add_child(_title_mp_btn)

	# 4. Settings & Controls (Direct from Title Hub)
	_title_settings_btn = Button.new()
	_title_settings_btn.text = "Settings & Controls"
	_title_settings_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_title_settings_btn.pressed.connect(func():
		open_settings_page("general")
	)
	_start_view_title.add_child(_title_settings_btn)

	# 5. Quit Game (2-click inline confirmation)
	_title_quit_btn = Button.new()
	_title_quit_btn.text = "Quit Game"
	_title_quit_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_title_quit_btn.pressed.connect(func():
		if not _title_quit_armed:
			_title_quit_armed = true
			_title_quit_btn.text = "Confirm Quit?"
			return
		if world != null and world.region_store != null:
			world.region_store.flush_all_dirty()
		if settings_system != null:
			settings_system.save_settings()
		get_tree().quit()
	)
	_start_view_title.add_child(_title_quit_btn)

	var title_spacer := Control.new()
	title_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_start_view_title.add_child(title_spacer)

	var title_footer_note := Label.new()
	title_footer_note.text = "PS5 / Xbox / Keyboard & Mouse Ready · Press [Esc] anytime for Pause & Settings"
	title_footer_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_footer_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_footer_note.add_theme_font_size_override("font_size", 12)
	title_footer_note.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_start_view_title.add_child(title_footer_note)
	root_margin.add_child(_start_view_title)

	# === VIEW B: MALE / FEMALE CHARACTER CREATOR (3 Miller's Law Tabs) ===
	_start_view_creator = VBoxContainer.new()
	_start_view_creator.visible = false
	_start_view_creator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_view_creator.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_start_view_creator.add_theme_constant_override("separation", 8)

	var cr_hdr := Label.new()
	cr_hdr.text = "NEW JOURNEY — CHARACTER CREATOR"
	cr_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr_hdr.add_theme_font_size_override("font_size", 17)
	cr_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_start_view_creator.add_child(cr_hdr)

	# Prominent [ Male ] / [ Female ] Segmented Toggle (>= 44px tall, active dot indicator + fill)
	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 8)

	_male_toggle_btn = Button.new()
	_male_toggle_btn.text = "● MALE"
	_male_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_male_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_male_toggle_btn.pressed.connect(func():
		_select_creator_body_type("male")
	)
	body_row.add_child(_male_toggle_btn)

	_female_toggle_btn = Button.new()
	_female_toggle_btn.text = "○ FEMALE"
	_female_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_female_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_female_toggle_btn.pressed.connect(func():
		_select_creator_body_type("female")
	)
	body_row.add_child(_female_toggle_btn)
	_start_view_creator.add_child(body_row)

	# 3 Miller's Law Tabs
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	_creator_tab_buttons.clear()
	_creator_tab_containers.clear()
	var c_tabs := [
		["identity", "1. Identity & Bloodline"],
		["face", "2. Face, Skin & Hair"],
		["build", "3. Build & Attire"]
	]
	for pair: Array in c_tabs:
		var tid: String = String(pair[0])
		var tlabel: String = String(pair[1])
		var tb := Button.new()
		tb.text = tlabel
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 44.0)
		var cap_tid: String = tid
		tb.pressed.connect(func():
			_select_creator_tab(cap_tid)
		)
		tab_bar.add_child(tb)
		_creator_tab_buttons[tid] = tb
	_start_view_creator.add_child(tab_bar)
	_start_view_creator.add_child(HSeparator.new())

	# Scroll Host for Active Tab
	var creator_scroll := ScrollContainer.new()
	creator_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	creator_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tabs_stack := VBoxContainer.new()
	tabs_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator_scroll.add_child(tabs_stack)
	_start_view_creator.add_child(creator_scroll)

	# Tab 1: Identity & Bloodline
	var tab_identity := VBoxContainer.new()
	tab_identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_identity.add_theme_constant_override("separation", 8)

	var clbl := Label.new()
	clbl.text = "Culture & Origin Attire:"
	tab_identity.add_child(clbl)
	start_culture_opt = OptionButton.new()
	for c in GameCatalog.CULTURAL_NAME_POOLS.keys():
		start_culture_opt.add_item(String(c))
	start_culture_opt.item_selected.connect(func(_idx: int):
		_refresh_starter_culture()
		_apply_live_preview()
	)
	tab_identity.add_child(start_culture_opt)

	start_attire_label = Label.new()
	start_attire_label.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	tab_identity.add_child(start_attire_label)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	start_name_edit = LineEdit.new()
	start_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_name_edit.placeholder_text = "Character Name"
	name_row.add_child(start_name_edit)
	var rand_name_btn := Button.new()
	rand_name_btn.text = "Random Name"
	rand_name_btn.pressed.connect(func():
		_refresh_starter_culture()
		_apply_live_preview()
	)
	name_row.add_child(rand_name_btn)
	tab_identity.add_child(name_row)

	var jlbl := Label.new()
	jlbl.text = "Line of Work:"
	tab_identity.add_child(jlbl)
	start_job_opt = OptionButton.new()
	for j in GameCatalog.LINES_OF_WORK:
		start_job_opt.add_item(j)
	tab_identity.add_child(start_job_opt)

	var rlbl := Label.new()
	rlbl.text = "Bloodline Race (Rerolling later costs rare Race Gems):"
	tab_identity.add_child(rlbl)
	start_race_opt = OptionButton.new()
	for r in GameCatalog.RACE_WEIGHTS:
		start_race_opt.add_item(String(r["name"]))
	start_race_opt.item_selected.connect(func(_idx: int):
		_refresh_starter_race_lineage()
		if player:
			player.dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()
		_apply_live_preview()
	)
	tab_identity.add_child(start_race_opt)

	start_race_lineage_label = Label.new()
	start_race_lineage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_race_lineage_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	tab_identity.add_child(start_race_lineage_label)

	var slbl := Label.new()
	slbl.text = "World Seed:"
	tab_identity.add_child(slbl)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	start_seed_edit = LineEdit.new()
	start_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_seed_edit.text = str(WorldManager.DEFAULT_WORLD_SEED)
	seed_row.add_child(start_seed_edit)
	var rnd_seed_btn := Button.new()
	rnd_seed_btn.text = "Random Seed"
	rnd_seed_btn.pressed.connect(func():
		if start_seed_edit:
			start_seed_edit.text = str(randi_range(100000, 999999999))
	)
	seed_row.add_child(rnd_seed_btn)
	tab_identity.add_child(seed_row)
	tabs_stack.add_child(tab_identity)
	_creator_tab_containers["identity"] = tab_identity

	# Tab 2: Face, Skin & Hair
	var tab_face := VBoxContainer.new()
	tab_face.visible = false
	tab_face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_face.add_theme_constant_override("separation", 8)

	var flbl := Label.new()
	flbl.text = "Face Preset (14) & Facial Features / Piercings (10):"
	tab_face.add_child(flbl)
	start_face_opt = OptionButton.new()
	for f in GameCatalog.HOGWARTS_FACE_PRESETS.keys():
		start_face_opt.add_item(String(f))
	start_face_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_face_opt)

	start_feature_opt = OptionButton.new()
	for ff in GameCatalog.FACIAL_FEATURES_AND_PIERCINGS:
		start_feature_opt.add_item(ff)
	start_feature_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_feature_opt)

	var eye_skin_lbl := Label.new()
	eye_skin_lbl.text = "Eye Color (14) & Melanin Skin Tone (14):"
	tab_face.add_child(eye_skin_lbl)
	start_eye_opt = OptionButton.new()
	for e in GameCatalog.EYE_COLORS.keys():
		start_eye_opt.add_item(String(e))
	start_eye_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_eye_opt)

	start_skin_opt = OptionButton.new()
	for s in GameCatalog.ARK_ANIME_SKIN_TONES.keys():
		start_skin_opt.add_item(String(s))
	start_skin_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_skin_opt)

	var hair_lbl := Label.new()
	hair_lbl.text = "Hairstyle & Hair Color:"
	tab_face.add_child(hair_lbl)
	start_hair_style_opt = OptionButton.new()
	for hs in GameCatalog.HAIR_STYLES:
		start_hair_style_opt.add_item(hs)
	start_hair_style_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_hair_style_opt)

	start_hair_opt = OptionButton.new()
	for h in GameCatalog.ARK_ANIME_HAIR_COLORS.keys():
		start_hair_opt.add_item(String(h))
	start_hair_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_face.add_child(start_hair_opt)
	tabs_stack.add_child(tab_face)
	_creator_tab_containers["face"] = tab_face

	# Tab 3: Build & Attire
	var tab_build := VBoxContainer.new()
	tab_build.visible = false
	tab_build.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_build.add_theme_constant_override("separation", 8)

	var elbl := Label.new()
	elbl.text = "Body Build (8), Outfit Palette (10) & Headgear (8):"
	tab_build.add_child(elbl)
	start_build_opt = OptionButton.new()
	for b in GameCatalog.ARK_ANIME_BUILD_PRESETS.keys():
		start_build_opt.add_item(String(b))
	start_build_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_build.add_child(start_build_opt)

	start_palette_opt = OptionButton.new()
	for p in GameCatalog.OUTFIT_PALETTES.keys():
		start_palette_opt.add_item(String(p))
	start_palette_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_build.add_child(start_palette_opt)

	start_headgear_opt = OptionButton.new()
	for g in GameCatalog.STARTER_HEADGEAR:
		start_headgear_opt.add_item(g)
	start_headgear_opt.item_selected.connect(func(_i): _apply_live_preview())
	tab_build.add_child(start_headgear_opt)

	var card_lbl := Label.new()
	card_lbl.text = "3D Starter Attire Preview & Hero Turntable:"
	tab_build.add_child(card_lbl)
	start_asset_card = _create_asset_card(tab_build, "att_01", Vector2(192.0, 192.0))

	var rot_lbl := Label.new()
	rot_lbl.text = "3D Hero Preview Rotation (-180° to +180°):"
	tab_build.add_child(rot_lbl)
	start_rotate_slider = HSlider.new()
	start_rotate_slider.min_value = -180.0
	start_rotate_slider.max_value = 180.0
	start_rotate_slider.value = 0.0
	start_rotate_slider.value_changed.connect(func(val: float):
		if player: player.set_preview_rotation(val)
	)
	tab_build.add_child(start_rotate_slider)
	tabs_stack.add_child(tab_build)
	_creator_tab_containers["build"] = tab_build

	# Pinned Creator Footer: Back to Title + Primary Brass ENTER WORLD CTA
	_start_view_creator.add_child(HSeparator.new())
	var note := Label.new()
	note.text = "Spawn as Unawakened Mortal — discover Unknown Pathway Shrines [E] in the world!"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	_start_view_creator.add_child(note)

	var cr_foot := HBoxContainer.new()
	cr_foot.add_theme_constant_override("separation", 8)
	_creator_back_btn = Button.new()
	_creator_back_btn.text = "Back to Title"
	_creator_back_btn.custom_minimum_size = Vector2(140.0, 48.0)
	_creator_back_btn.pressed.connect(func():
		_show_start_view("title")
	)
	cr_foot.add_child(_creator_back_btn)

	_creator_enter_btn = Button.new()
	_creator_enter_btn.text = "ENTER WORLD"
	_creator_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_creator_enter_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_creator_enter_btn.pressed.connect(_confirm_starter_menu)
	cr_foot.add_child(_creator_enter_btn)
	_start_view_creator.add_child(cr_foot)
	root_margin.add_child(_start_view_creator)

	# === VIEW C: MULTIPLAYER HUB (ZERO DEAD LINKS — ONLY WIRED DIRECT ROOM CODE) ===
	_start_view_multiplayer = VBoxContainer.new()
	_start_view_multiplayer.visible = false
	_start_view_multiplayer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_view_multiplayer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_start_view_multiplayer.add_theme_constant_override("separation", 8)

	var mp_hdr := Label.new()
	mp_hdr.text = "MULTIPLAYER — DIRECT CO-OP ROOMS"
	mp_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp_hdr.add_theme_font_size_override("font_size", 17)
	mp_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	_start_view_multiplayer.add_child(mp_hdr)

	_mp_status_panel = PanelContainer.new()
	_mp_status_label = Label.new()
	_mp_status_label.text = "Session: OFFLINE_SOLO"
	_mp_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_status_panel.add_child(_mp_status_label)
	_start_view_multiplayer.add_child(_mp_status_panel)

	var mp_scroll := ScrollContainer.new()
	mp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var mp_v := VBoxContainer.new()
	mp_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_v.add_theme_constant_override("separation", 8)

	# Host Co-op Room (Wired to OnlineCrossplayAndMobileSystem.host_online_crossplay_session)
	var host_hdr := Label.new()
	host_hdr.text = "HOST CO-OP ROOM (WebSocket Port 9050):"
	host_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	mp_v.add_child(host_hdr)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	_mp_host_btn = Button.new()
	_mp_host_btn.text = "Host Co-op Room"
	_mp_host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_host_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_mp_host_btn.pressed.connect(func():
		if crossplay:
			var code := crossplay.host_online_crossplay_session(9050, true)
			var hidden := settings_system != null and settings_system.streamer_privacy_mode
			if room_code_label:
				room_code_label.text = "Hosting Room: %s" % ("[HIDDEN · STREAMER MODE]" if hidden else code)
			_refresh_mp_hub_state()
	)
	host_row.add_child(_mp_host_btn)

	_mp_copy_btn = Button.new()
	_mp_copy_btn.text = "Copy Code"
	_mp_copy_btn.custom_minimum_size = Vector2(108.0, 44.0)
	_mp_copy_btn.disabled = true
	_mp_copy_btn.pressed.connect(func():
		if crossplay != null and not crossplay.active_room_code.is_empty():
			DisplayServer.clipboard_set(crossplay.active_room_code)
			push_log("Room code copied to clipboard.")
	)
	host_row.add_child(_mp_copy_btn)
	mp_v.add_child(host_row)

	mp_v.add_child(HSeparator.new())

	# Join via Room Code (Wired to OnlineCrossplayAndMobileSystem.join_online_crossplay_session)
	var join_hdr := Label.new()
	join_hdr.text = "JOIN VIA ROOM CODE:"
	join_hdr.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	mp_v.add_child(join_hdr)

	_mp_host_edit = LineEdit.new()
	_mp_host_edit.placeholder_text = "Host / IP (e.g. 127.0.0.1 or wss://host:9050)"
	_mp_host_edit.text = "127.0.0.1"
	mp_v.add_child(_mp_host_edit)

	_mp_code_edit = LineEdit.new()
	_mp_code_edit.placeholder_text = "Room Code (required, e.g. TAROS-...)"
	mp_v.add_child(_mp_code_edit)

	var join_act_row := HBoxContainer.new()
	join_act_row.add_theme_constant_override("separation", 8)
	_mp_join_btn = Button.new()
	_mp_join_btn.text = "Join Room"
	_mp_join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_join_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_mp_join_btn.pressed.connect(func():
		if crossplay:
			var disp_name := start_name_edit.text.strip_edges() if start_name_edit != null and not start_name_edit.text.strip_edges().is_empty() else (progression.character_name if progression else "Traveler")
			var ok := crossplay.join_online_crossplay_session(
				_mp_host_edit.text.strip_edges(),
				_mp_code_edit.text.strip_edges(),
				disp_name,
				9050,
				true
			)
			push_log("Join Room [%s]: %s" % [_mp_host_edit.text.strip_edges(), "Connected" if ok else "Failed (check Host/Code)"])
			_refresh_mp_hub_state()
	)
	join_act_row.add_child(_mp_join_btn)

	_mp_disconnect_btn = Button.new()
	_mp_disconnect_btn.text = "Disconnect"
	_mp_disconnect_btn.custom_minimum_size = Vector2(124.0, 44.0)
	_mp_disconnect_btn.disabled = true
	_mp_disconnect_btn.pressed.connect(func():
		if crossplay:
			crossplay.disconnect_session()
			_refresh_mp_hub_state()
			push_log("Disconnected from online co-op session.")
	)
	join_act_row.add_child(_mp_disconnect_btn)
	mp_v.add_child(join_act_row)

	mp_v.add_child(HSeparator.new())

	# Unimplemented Cloud/Matchmaking Modes: Honest, Disabled, FOCUS_NONE, Zero pressed signals
	var unimpl_hdr := Label.new()
	unimpl_hdr.text = "UNAVAILABLE ONLINE MODES (LOCAL BUILD):"
	unimpl_hdr.add_theme_font_size_override("font_size", 12)
	unimpl_hdr.add_theme_color_override("font_color", UITheme.COLOR_TEXT_SECONDARY)
	mp_v.add_child(unimpl_hdr)

	_mp_unimplemented_cards.clear()
	_mp_unimplemented_badges.clear()
	for mode_title: String in ["Public Matchmaking", "Cloud Realms", "Dedicated Server Browser"]:
		var row_card := PanelContainer.new()
		UITheme.style_panel(row_card, false, UITheme.COLOR_TEXT_DISABLED, false, 8, 6)
		_mp_unimplemented_cards.append(row_card)
		var r_box := HBoxContainer.new()
		r_box.add_theme_constant_override("separation", 8)

		var dead_btn := Button.new()
		dead_btn.text = mode_title
		dead_btn.disabled = true
		dead_btn.focus_mode = Control.FOCUS_NONE
		dead_btn.custom_minimum_size = Vector2(180.0, 44.0)
		# Intentionally ZERO pressed signal connections for unimplemented modes
		r_box.add_child(dead_btn)

		var badge_lbl := Label.new()
		badge_lbl.text = "Not in Local Build — Use Direct Room Code"
		badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 12)
		badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
		r_box.add_child(badge_lbl)
		_mp_unimplemented_badges.append(badge_lbl)

		row_card.add_child(r_box)
		mp_v.add_child(row_card)

	mp_scroll.add_child(mp_v)
	_start_view_multiplayer.add_child(mp_scroll)

	_start_view_multiplayer.add_child(HSeparator.new())
	var mp_foot := HBoxContainer.new()
	mp_foot.add_theme_constant_override("separation", 8)
	_mp_back_btn = Button.new()
	_mp_back_btn.text = "Back to Title"
	_mp_back_btn.custom_minimum_size = Vector2(140.0, 48.0)
	_mp_back_btn.pressed.connect(func():
		_show_start_view("title")
	)
	mp_foot.add_child(_mp_back_btn)

	_mp_enter_world_btn = Button.new()
	_mp_enter_world_btn.text = "Enter World (Co-op Ready)"
	_mp_enter_world_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_enter_world_btn.custom_minimum_size = Vector2(0.0, 48.0)
	_mp_enter_world_btn.pressed.connect(_confirm_starter_menu)
	mp_foot.add_child(_mp_enter_world_btn)
	_start_view_multiplayer.add_child(mp_foot)
	root_margin.add_child(_start_view_multiplayer)

	start_panel.add_child(root_margin)
	add_child(start_panel)

	_refresh_starter_culture()
	_refresh_starter_race_lineage()
	_select_creator_tab("identity")
	_sync_body_type_pills()
	_apply_live_preview()
	_show_start_view("title")
	refresh_title_menu_state()

func _show_start_view(view_id: String) -> void:
	_start_active_view = view_id if view_id in ["title", "creator", "multiplayer"] else "title"
	_title_quit_armed = false
	if _title_quit_btn != null:
		_title_quit_btn.text = "Quit Game"
	if _start_view_title != null:
		_start_view_title.visible = (_start_active_view == "title")
	if _start_view_creator != null:
		_start_view_creator.visible = (_start_active_view == "creator")
	if _start_view_multiplayer != null:
		_start_view_multiplayer.visible = (_start_active_view == "multiplayer")
	if _start_active_view == "title":
		refresh_title_menu_state()
		if _title_continue_btn != null and not _title_continue_btn.disabled:
			_title_continue_btn.grab_focus()
		elif _title_new_btn != null:
			_title_new_btn.grab_focus()
	elif _start_active_view == "creator":
		_sync_body_type_pills()
		_sync_creator_tab_pills()
		if _male_toggle_btn != null:
			_male_toggle_btn.grab_focus()
	elif _start_active_view == "multiplayer":
		_refresh_mp_hub_state()
		if _mp_host_btn != null:
			_mp_host_btn.grab_focus()

func refresh_title_menu_state() -> void:
	var latest_slot: String = ""
	if save_manager != null:
		latest_slot = save_manager.get_latest_slot()
	var has_save: bool = not latest_slot.is_empty()
	if _title_continue_btn != null:
		_title_continue_btn.disabled = not has_save
	if _title_continue_sub_lbl != null:
		if has_save:
			_title_continue_sub_lbl.text = "Resume latest save (%s slot)" % latest_slot.capitalize()
			_title_continue_sub_lbl.add_theme_color_override("font_color", Color("#4FC4A6"))
		else:
			_title_continue_sub_lbl.text = "No saved journey on disk yet"
			_title_continue_sub_lbl.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DISABLED)
	_refresh_mp_hub_state()

func _refresh_mp_hub_state() -> void:
	var mode: String = crossplay.network_mode if crossplay != null else "OFFLINE_SOLO"
	var code: String = crossplay.active_room_code if crossplay != null else ""
	var hide_code: bool = settings_system != null and settings_system.streamer_privacy_mode
	var connected: bool = (mode != "OFFLINE_SOLO")
	if _mp_status_label != null:
		if not connected:
			_mp_status_label.text = "Session: OFFLINE_SOLO — Host a Co-op Room or enter a Host IP + Room Code below."
		else:
			var disp_code: String = "[HIDDEN · STREAMER MODE]" if hide_code else code
			var peers_cnt: int = crossplay.connected_peers.size() if crossplay != null else 0
			_mp_status_label.text = "Session: %s · Room Code: %s · %d Peer(s)" % [mode, disp_code, peers_cnt]
	if _mp_copy_btn != null:
		_mp_copy_btn.disabled = code.is_empty()
	if _mp_disconnect_btn != null:
		_mp_disconnect_btn.disabled = not connected

func _select_creator_body_type(new_type: String) -> void:
	if player != null:
		player.set_body_type(new_type)
	_sync_body_type_pills()
	_apply_live_preview()

func _sync_body_type_pills() -> void:
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	var cur_body: String = player.body_type if player != null else "male"
	var is_male: bool = (cur_body != "female")
	if _male_toggle_btn != null:
		_male_toggle_btn.text = "● MALE" if is_male else "○ MALE"
		UITheme.style_pill(_male_toggle_btn, UITheme.COLOR_BRASS_BRIGHT if is_male else UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_male, 6)
	if _female_toggle_btn != null:
		_female_toggle_btn.text = "● FEMALE" if not is_male else "○ FEMALE"
		UITheme.style_pill(_female_toggle_btn, UITheme.COLOR_VIOLET if not is_male else UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, not is_male, 6)

func _select_creator_tab(tab_id: String) -> void:
	_creator_active_tab = tab_id if _creator_tab_containers.has(tab_id) else "identity"
	for k in _creator_tab_containers.keys():
		var cont: Control = _creator_tab_containers[k] as Control
		if cont != null:
			cont.visible = (String(k) == _creator_active_tab)
	_sync_creator_tab_pills()

func _sync_creator_tab_pills() -> void:
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	var tab_labels := {
		"identity": "1. Identity & Bloodline",
		"face": "2. Face, Skin & Hair",
		"build": "3. Build & Attire"
	}
	for k in _creator_tab_buttons.keys():
		var tb: Button = _creator_tab_buttons[k] as Button
		if tb != null:
			var is_sel: bool = (String(k) == _creator_active_tab)
			var base: String = String(tab_labels.get(k, String(k)))
			tb.text = ("● " + base) if is_sel else base
			UITheme.style_pill(tb, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, hc, is_sel, 6)

func _apply_live_preview() -> void:
	if player == null or start_face_opt == null:
		return
	var face_key := start_face_opt.get_item_text(start_face_opt.selected)
	var feat_key := start_feature_opt.get_item_text(start_feature_opt.selected)
	var eye_key := start_eye_opt.get_item_text(start_eye_opt.selected)
	var skin_key := start_skin_opt.get_item_text(start_skin_opt.selected)
	var hair_style := start_hair_style_opt.get_item_text(start_hair_style_opt.selected)
	var hair_key := start_hair_opt.get_item_text(start_hair_opt.selected)
	var build_key := start_build_opt.get_item_text(start_build_opt.selected)
	var pal_key := start_palette_opt.get_item_text(start_palette_opt.selected)
	var gear_key := start_headgear_opt.get_item_text(start_headgear_opt.selected)
	var race_key := start_race_opt.get_item_text(start_race_opt.selected)
	var cur_body := player.body_type
	player.apply_full_appearance({
		"body_type": cur_body,
		"state": {
			"face_key": face_key, "facial_feature": feat_key, "eye_key": eye_key,
			"skin_key": skin_key, "hair_style": hair_style, "hair_col_key": hair_key,
			"build_key": build_key, "palette_key": pal_key, "headgear": gear_key,
			"race": race_key, "body_type": cur_body
		},
		"face": GameCatalog.HOGWARTS_FACE_PRESETS[face_key],
		"facial_feature": feat_key,
		"eye_color": GameCatalog.EYE_COLORS[eye_key],
		"skin": GameCatalog.ARK_ANIME_SKIN_TONES[skin_key],
		"hair_style": hair_style,
		"hair_color": GameCatalog.ARK_ANIME_HAIR_COLORS[hair_key],
		"build": GameCatalog.ARK_ANIME_BUILD_PRESETS[build_key],
		"palette": GameCatalog.OUTFIT_PALETTES[pal_key],
		"headgear": gear_key,
		"race": race_key
	})

func _refresh_starter_culture() -> void:
	var cult := start_culture_opt.get_item_text(start_culture_opt.selected)
	var id := GameCatalog.random_cultural_identity(cult)
	start_name_edit.text = String(id["name"])
	start_attire_label.text = "Native Starter Attire: %s" % id["attire"]
	if start_asset_card:
		var attire_id := Asset3DSpecRegistry.find_asset_id_by_source_name(String(id["attire"]))
		if not attire_id.is_empty():
			start_asset_card.set_asset(attire_id)

func _refresh_starter_race_lineage() -> void:
	var r: Dictionary = GameCatalog.RACE_WEIGHTS[start_race_opt.selected]
	# Strictly show ONLY bloodline origin lineage — never reveal hidden abilities or bonuses
	start_race_lineage_label.text = String(r.get("lineage", "Ancient bloodline of the Fifth Epoch."))

func _continue_saved_game() -> void:
	if save_manager == null or save_manager.get_latest_slot().is_empty():
		push_log("No save file found — create a hero in New Journey.")
		refresh_title_menu_state()
		return
	if player and player.appearance_state.is_empty():
		_apply_live_preview()
	if not save_manager.load_game(""):
		return
	start_panel.visible = false
	game_started = true
	_sync_gameplay_hud_visibility()
	if combat:
		combat.survival_active = true
	if player:
		player.set_preview_mode(false)
		player.set_ui_blocking(false)
	if core_loop:
		core_loop.resume()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	push_log("Welcome back, %s! Press [N] Skill Constellation, [J] Journal, or [Esc] Settings." % progression.character_name)

func _confirm_starter_menu() -> void:
	var cult := start_culture_opt.get_item_text(start_culture_opt.selected)
	var attire := String(GameCatalog.CULTURAL_NAME_POOLS[cult]["attire"])
	var job := start_job_opt.get_item_text(start_job_opt.selected)
	var race_data: Dictionary = GameCatalog.RACE_WEIGHTS[start_race_opt.selected]
	var chosen_name := start_name_edit.text.strip_edges()
	if chosen_name.is_empty():
		chosen_name = "Traveler"

	if world != null and start_seed_edit != null:
		var seed_raw := start_seed_edit.text.strip_edges()
		if not seed_raw.is_empty():
			var parsed_seed := int(seed_raw) if seed_raw.is_valid_int() else int(abs(seed_raw.hash()))
			if parsed_seed != world.world_seed:
				world.set_world_seed(parsed_seed, "default")
				_minimap_dirty = true

	progression.apply_character_profile({
		"name": chosen_name,
		"culture": cult,
		"attire": attire,
		"race": race_data["name"],
		"hp_bonus": race_data["hp_bonus"],
		"spirit_bonus": race_data["spirit_bonus"],
		"pathway": "Unawakened Mortal",
		"line_of_work": job
	})
	if racial:
		racial.set_character_race(String(race_data["name"]))
	_apply_live_preview()

	start_panel.visible = false
	game_started = true
	_sync_gameplay_hud_visibility()
	if combat:
		combat.survival_active = true
	if player:
		player.set_preview_mode(false)
		player.set_ui_blocking(false)
	if core_loop:
		core_loop.start()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	push_log("Entered world (Seed %d) as %s (%s, %s). Press [N] Skill Constellation, [Esc] Settings, [B] Build!" % [
		world.world_seed if world else WorldManager.DEFAULT_WORLD_SEED, chosen_name, cult, race_data["name"]
	])
	if dialogue_system and story_system and not story_system.seen_cutscenes.has("prologue"):
		story_system.seen_cutscenes["prologue"] = true
		dialogue_system.play_cutscene("prologue")

func _return_to_title_screen() -> void:
	if save_manager != null and game_started:
		save_manager.save_game("auto", true)
	if crossplay != null and crossplay.network_mode != "OFFLINE_SOLO":
		crossplay.disconnect_session()
	if world != null:
		world.is_paused = false
	_paused_by_esc_menu = false
	_opened_settings_from_title = false
	game_started = false
	for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel]:
		if p:
			p.visible = false
	if esc_menu_backdrop:
		esc_menu_backdrop.visible = false
	if subtitle_panel:
		subtitle_panel.visible = false
	if combat:
		combat.survival_active = false
	if player:
		if not player.active_vehicle.is_empty():
			player.exit_active_vehicle()
		if player.active_mount != null and is_instance_valid(player.active_mount):
			player.exit_active_mount()
		player.set_preview_mode(true)
		player.set_ui_blocking(true)
	if core_loop:
		core_loop.set_game_active(false)
	_sync_gameplay_hud_visibility()
	if start_panel:
		start_panel.visible = true
		_show_start_view("title")
	refresh_title_menu_state()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	_reset_footer_confirms()
	push_log("Returned to Title Screen (World auto-saved).")

func _make_modal_header(parent_v: VBoxContainer, title_text: String) -> HBoxContainer:
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_row.add_child(title_lbl)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(float(UITheme.MIN_TARGET_PX), float(UITheme.MIN_TARGET_PX))
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	UITheme.style_button(close_btn, "danger", hc, float(UITheme.MIN_TARGET_PX))
	close_btn.pressed.connect(_close_all_panels)
	hdr_row.add_child(close_btn)
	_modal_close_buttons.append(close_btn)
	parent_v.add_child(hdr_row)
	return hdr_row

func _build_stats_panel() -> void:
	stats_panel = PanelContainer.new()
	stats_panel.visible = false
	stats_panel.set_anchors_preset(Control.PRESET_CENTER)
	stats_panel.offset_left = -280
	stats_panel.offset_right = 280
	stats_panel.offset_top = -290
	stats_panel.offset_bottom = 290

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_modal_header(v, "STATS, GEAR & RACE GEMS [TAB / ESC]")
	stats_asset_card = _create_asset_card(v, "wpn_01", Vector2(192.0, 192.0))
	char_stats_label = Label.new()
	v.add_child(char_stats_label)

	for sname in ["Strength", "Stamina", "Charisma", "Luck", "Codesses"]:
		var btn := Button.new()
		btn.text = "+1 %s" % sname
		btn.pressed.connect(func():
			if progression.allocate_stat(sname, 1):
				push_log("Allocated +1 %s" % sname)
				_refresh_modal_labels()
			else:
				push_log("Cannot allocate %s (need points or higher level cap)." % sname)
		)
		v.add_child(btn)

	v.add_child(HSeparator.new())
	var reroll_race_btn := Button.new()
	reroll_race_btn.text = "Reroll Bloodline Race (Costs %d Rare Race Gems)" % ProgressionSystem.RACE_REROLL_GEM_COST
	reroll_race_btn.pressed.connect(func():
		var res := progression.reroll_race_with_gems()
		push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)):
			var new_race := String(res["race"])
			if racial:
				racial.set_character_race(new_race)
			if player:
				player.update_race_appearance(new_race)
		_refresh_modal_labels()
	)
	v.add_child(reroll_race_btn)

	var swap_w := Button.new()
	swap_w.text = "Switch Active Owned Weapon (Slot 2)"
	swap_w.pressed.connect(func():
		combat.cycle_owned_weapon()
		_refresh_modal_labels()
	)
	v.add_child(swap_w)

	var swap_h := Button.new()
	swap_h.text = "Switch Active Owned Grappling Hook (Slot 3)"
	swap_h.pressed.connect(func():
		combat.cycle_owned_hook()
		_refresh_modal_labels()
	)
	v.add_child(swap_h)

	# Quick Actions: gives controller players access to keyboard-only actions
	# (Journal [J], Skill Tree [N], Settings [O], Torch [T], Ping [P], Save). D-pad + A (Cross) navigates/presses.
	v.add_child(HSeparator.new())
	var qa_title := Label.new()
	qa_title.text = "QUICK ACTIONS (D-pad + A / Cross)"
	v.add_child(qa_title)
	var qa := HBoxContainer.new()
	quick_journal_btn = Button.new()
	quick_journal_btn.text = "Journal"
	quick_journal_btn.pressed.connect(func():
		_toggle_panel(journal_panel)
		if story_system:
			story_system.unlock_achievement("story_reader")
			story_system.notify("journal", 1, progression)
	)
	qa.add_child(quick_journal_btn)
	var quick_skills_btn := Button.new()
	quick_skills_btn.text = "Skill Tree"
	quick_skills_btn.pressed.connect(func():
		_toggle_panel(skill_tree_panel)
		if skill_tree_panel and skill_tree_panel.visible:
			_rebuild_skill_tree_ui()
	)
	qa.add_child(quick_skills_btn)
	var quick_settings_btn := Button.new()
	quick_settings_btn.text = "Settings"
	quick_settings_btn.pressed.connect(func():
		_toggle_panel(settings_panel)
	)
	qa.add_child(quick_settings_btn)
	var torch_btn := Button.new()
	torch_btn.text = "Torch"
	torch_btn.pressed.connect(func():
		if player: player.toggle_torch()
	)
	qa.add_child(torch_btn)
	var ping_btn := Button.new()
	ping_btn.text = "Ping"
	ping_btn.pressed.connect(func():
		if player: player.place_ping()
	)
	qa.add_child(ping_btn)
	var qsave_btn := Button.new()
	qsave_btn.text = "Save"
	qsave_btn.pressed.connect(func():
		if save_manager: save_manager.save_game("manual")
	)
	qa.add_child(qsave_btn)
	v.add_child(qa)

	scroll.add_child(v)
	stats_panel.add_child(scroll)
	add_child(stats_panel)

func _update_forge_preview() -> void:
	if forge_preview_label == null or forge_heat_slider == null or forge_timing_slider == null:
		return
	var heat_error: float = absf(forge_heat_slider.value - 0.72)
	var timing_error: float = absf(forge_timing_slider.value - 0.85)
	var score: float = 1.0 - (heat_error * 1.4 + timing_error * 1.1)
	var rarity_idx: int = GameCatalog.LootRarity.COMMON
	if score >= 0.88:
		rarity_idx = GameCatalog.LootRarity.MYTHIC
	elif score >= 0.74:
		rarity_idx = GameCatalog.LootRarity.LEGENDARY
	elif score >= 0.56:
		rarity_idx = GameCatalog.LootRarity.EPIC
	elif score >= 0.38:
		rarity_idx = GameCatalog.LootRarity.RARE
	var pct: int = clampi(int(roundf(score * 100.0)), 0, 100)
	var tier_name: String = String(GameCatalog.RARITY_NAMES[rarity_idx])
	forge_preview_label.text = "Precision Score: %d%% · Projected Rarity: %s" % [pct, tier_name]
	var col: Color = UITheme.COLOR_BRASS_BRIGHT if rarity_idx >= GameCatalog.LootRarity.LEGENDARY else (UITheme.COLOR_VIOLET if rarity_idx == GameCatalog.LootRarity.EPIC else (UITheme.COLOR_CYAN if rarity_idx == GameCatalog.LootRarity.RARE else UITheme.COLOR_TEXT_SECONDARY))
	forge_preview_label.add_theme_color_override("font_color", col)

func _build_forge_panel() -> void:
	forge_panel = PanelContainer.new()
	forge_panel.visible = false
	forge_panel.set_anchors_preset(Control.PRESET_CENTER)
	forge_panel.offset_left = -260
	forge_panel.offset_right = 260
	forge_panel.offset_top = -220
	forge_panel.offset_bottom = 220

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_modal_header(v, "REALISTIC FORGE (HEAT-SENSITIVE) [ESC to Close]")

	forge_weapon_opt = OptionButton.new()
	for w in GameCatalog.WEAPONS:
		forge_weapon_opt.add_item("%s (%s)" % [w["name"], w["type"]])
	forge_weapon_opt.item_selected.connect(func(index: int):
		var asset_id := Asset3DSpecRegistry.get_category_asset_id("weapons", index)
		if forge_asset_card and not asset_id.is_empty():
			forge_asset_card.set_asset(asset_id)
	)
	v.add_child(forge_weapon_opt)
	forge_asset_card = _create_asset_card(v, "wpn_01", Vector2(192.0, 192.0))

	var hlbl := Label.new()
	hlbl.text = "Forge Heat (Ideal ~72% — bad heat lowers rarity):"
	v.add_child(hlbl)
	forge_heat_slider = HSlider.new()
	forge_heat_slider.min_value = 0.0
	forge_heat_slider.max_value = 1.0
	forge_heat_slider.step = 0.01
	forge_heat_slider.value = 0.72
	forge_heat_slider.value_changed.connect(func(_val: float): _update_forge_preview())
	v.add_child(forge_heat_slider)

	var tlbl := Label.new()
	tlbl.text = "Hammer Timing (Ideal ~85%):"
	v.add_child(tlbl)
	forge_timing_slider = HSlider.new()
	forge_timing_slider.min_value = 0.0
	forge_timing_slider.max_value = 1.0
	forge_timing_slider.step = 0.01
	forge_timing_slider.value = 0.85
	forge_timing_slider.value_changed.connect(func(_val: float): _update_forge_preview())
	v.add_child(forge_timing_slider)

	forge_preview_label = Label.new()
	forge_preview_label.add_theme_font_size_override("font_size", 13)
	v.add_child(forge_preview_label)
	_update_forge_preview()

	var forge_btn := Button.new()
	forge_btn.text = "Forge & Acquire Weapon (2 Iron Ingots)"
	forge_btn.pressed.connect(func():
		var forge_bonus := 0.20 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0) if (racial and racial.buff_remaining > 0.0 and racial.active_race == "IRONFORGE_DWARF") else 0.0
		var res := combat.realistic_forge_weapon(forge_weapon_opt.selected, forge_heat_slider.value, forge_timing_slider.value, forge_bonus)
		push_log(String(res.get("message", "")))
	)
	v.add_child(forge_btn)

	scroll.add_child(v)
	forge_panel.add_child(scroll)
	add_child(forge_panel)

func _build_cauldron_panel() -> void:
	cauldron_panel = PanelContainer.new()
	cauldron_panel.visible = false
	cauldron_panel.set_anchors_preset(Control.PRESET_CENTER)
	cauldron_panel.offset_left = -270
	cauldron_panel.offset_right = 270
	cauldron_panel.offset_top = -190
	cauldron_panel.offset_bottom = 190

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_modal_header(v, "3-STAGE RITUAL CAULDRON — ADVANCE SEQUENCE [ESC to Close]")

	var desc := Label.new()
	desc.text = "Pathways cannot be chosen here. Explore the map to discover a glowing Unknown Pathway Shrine [E] for your random fated Pathway, then brew potions here to advance (Seq 9 -> Seq 0)."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(desc)

	cauldron_asset_card = _create_asset_card(v, "itm_11", Vector2(192.0, 192.0))

	var brew_btn := Button.new()
	brew_btn.text = "Brew Next Sequence Potion (1 Astral Essence + 1 Moonlight Herb)"
	brew_btn.pressed.connect(func():
		var res := combat.brew_ritual_cauldron_potion(progression)
		push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and story_system:
			story_system.unlock_achievement("alchemist_brew")
			story_system.complete_side_mission("sm_potion_brew", progression)
			story_system.notify("brew", 1, progression)
	)
	v.add_child(brew_btn)

	scroll.add_child(v)
	cauldron_panel.add_child(scroll)
	add_child(cauldron_panel)

func _build_merchant_panel() -> void:
	merchant_panel = PanelContainer.new()
	merchant_panel.visible = false
	merchant_panel.set_anchors_preset(Control.PRESET_CENTER)
	merchant_panel.offset_left = -295
	merchant_panel.offset_right = 295
	merchant_panel.offset_top = -245
	merchant_panel.offset_bottom = 245

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_make_modal_header(v, "MERCHANT AMARA'S SHOP — DYNAMIC RACE TRADE [ESC to Close]")

	merchant_favor_label = Label.new()
	merchant_favor_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(merchant_favor_label)
	v.add_child(HSeparator.new())

	merchant_weapon_opt = OptionButton.new()
	for w in GameCatalog.WEAPONS:
		merchant_weapon_opt.add_item("%s (%s)" % [w["name"], w["type"]])
	merchant_weapon_opt.item_selected.connect(func(index: int):
		var asset_id := Asset3DSpecRegistry.get_category_asset_id("weapons", index)
		if merchant_weapon_card and not asset_id.is_empty():
			merchant_weapon_card.set_asset(asset_id)
	)
	v.add_child(merchant_weapon_opt)
	merchant_weapon_card = _create_asset_card(v, "wpn_01", Vector2(192.0, 192.0))

	buy_w_btn = Button.new()
	buy_w_btn.text = "Buy Selected Weapon (50g -> Unlocks Slot [2])"
	buy_w_btn.pressed.connect(func():
		var price := story_system.get_trade_price(50, progression.race_name) if (story_system and progression) else 50
		var res := combat.buy_weapon_from_merchant(progression, merchant_weapon_opt.selected, price)
		push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and story_system:
			story_system.unlock_achievement("armed_and_ready")
		_refresh_modal_labels()
	)
	v.add_child(buy_w_btn)

	v.add_child(HSeparator.new())

	merchant_hook_opt = OptionButton.new()
	for h_id in GameCatalog.GRAPPLING_HOOK_SPECS.keys():
		var spec: Dictionary = GameCatalog.GRAPPLING_HOOK_SPECS[h_id]
		merchant_hook_opt.add_item("%s (Range %.0fm)" % [spec["name"], spec["range"]], int(h_id))
	merchant_hook_opt.item_selected.connect(func(index: int):
		var asset_id := Asset3DSpecRegistry.get_category_asset_id("hooks", index)
		if merchant_hook_card and not asset_id.is_empty():
			merchant_hook_card.set_asset(asset_id)
	)
	v.add_child(merchant_hook_opt)
	merchant_hook_card = _create_asset_card(v, "hook_01", Vector2(192.0, 192.0))

	buy_h_btn = Button.new()
	buy_h_btn.text = "Buy Selected Grappling Hook (60g -> Unlocks Slot [3])"
	buy_h_btn.pressed.connect(func():
		var hook_id := merchant_hook_opt.get_selected_id()
		var price := story_system.get_trade_price(60, progression.race_name) if (story_system and progression) else 60
		var res := combat.buy_hook_from_merchant(progression, hook_id, price)
		push_log(String(res.get("message", "")))
		if bool(res.get("ok", false)) and story_system:
			story_system.unlock_achievement("hooked_in")
		_refresh_modal_labels()
	)
	v.add_child(buy_h_btn)

	v.add_child(HSeparator.new())
	var armor_opt := OptionButton.new()
	for arm in GameCatalog.ARMORS:
		armor_opt.add_item("%s (%.0f%% DEF, +%d HP — %dg)" % [arm["name"], float(arm["def"]) * 100.0, int(arm["hp_bonus"]), int(arm["price"])])
	armor_opt.item_selected.connect(func(index: int):
		var asset_id := Asset3DSpecRegistry.get_category_asset_id("armor", index)
		if merchant_armor_card and not asset_id.is_empty():
			merchant_armor_card.set_asset(asset_id)
	)
	v.add_child(armor_opt)
	merchant_armor_card = _create_asset_card(v, "arm_01", Vector2(192.0, 192.0))
	var buy_arm_btn := Button.new()
	buy_arm_btn.text = "Buy & Equip Selected Armor Set"
	buy_arm_btn.pressed.connect(func():
		var base_p := int(GameCatalog.ARMORS[armor_opt.selected]["price"])
		var price := story_system.get_trade_price(base_p, progression.race_name) if (story_system and progression) else base_p
		var res := combat.buy_armor_from_merchant(progression, armor_opt.selected, price)
		push_log(String(res.get("message", "")))
		_refresh_modal_labels()
	)
	v.add_child(buy_arm_btn)

	v.add_child(HSeparator.new())
	var shop_btn := Button.new()
	shop_btn.text = "Buy Alchemist & Smith Supply Bundle (40g)"
	shop_btn.pressed.connect(func():
		var res := combat.buy_merchant_bundle(progression)
		push_log(String(res.get("message", "")))
		_refresh_modal_labels()
	)
	v.add_child(shop_btn)

	buy_banner_btn = Button.new()
	buy_banner_btn.text = "Buy & Raise Neutral Banner (45g — Neutralizes Race Bias)"
	buy_banner_btn.pressed.connect(func():
		if story_system and progression:
			var res := story_system.buy_neutral_banner(progression)
			push_log(String(res.get("message", "")))
			_refresh_modal_labels()
	)
	v.add_child(buy_banner_btn)

	scroll.add_child(v)
	merchant_panel.add_child(scroll)
	add_child(merchant_panel)

func _play_teleport_flash() -> void:
	if teleport_flash == null:
		return
	var peak := 0.22 if (settings_system != null and settings_system.reduced_motion) else 0.72
	teleport_flash.color = Color(0.28, 0.88, 1.0, peak)
	var tw := create_tween()
	tw.tween_property(teleport_flash, "color:a", 0.0, 0.45)

func _build_map_and_online_panel() -> void:
	# Full-screen Astral Teleport flash overlay (transparent unless warping)
	teleport_flash = ColorRect.new()
	teleport_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	teleport_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	teleport_flash.color = Color(0.28, 0.88, 1.0, 0.0)
	add_child(teleport_flash)

	map_panel = PanelContainer.new()
	map_panel.visible = false
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -310
	map_panel.offset_right = 310
	map_panel.offset_top = -270
	map_panel.offset_bottom = 270

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_make_modal_header(v, "WORLD MAP, JOURNEYMAP FOG-OF-WAR, ASTRAL TELEPORTATION & CROSS-PLAY [M / ESC]")

	worldmap_image = Image.create(91, 91, false, Image.FORMAT_RGB8)
	worldmap_image.fill(Color(0.08, 0.10, 0.14))
	worldmap_texture = ImageTexture.create_from_image(worldmap_image)
	worldmap_tex_rect = TextureRect.new()
	worldmap_tex_rect.texture = worldmap_texture
	worldmap_tex_rect.custom_minimum_size = Vector2(360, 240)
	worldmap_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	worldmap_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	worldmap_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(worldmap_tex_rect)

	var legend_lbl := Label.new()
	legend_lbl.text = "Legend: Biome Terrain (Visited) · Dark Slate (Fog-of-War) · Gold=Town · Cyan=Waygate/Portal · Green=Bed · Magenta=Anchor"
	legend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(legend_lbl)

	map_info_label = Label.new()
	map_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(map_info_label)

	v.add_child(HSeparator.new())
	var tp_title := Label.new()
	tp_title.text = "ASTRAL WAYGATES & PERSONAL ANCHORS (Fast Travel — Out of Combat):"
	v.add_child(tp_title)

	var drop_anchor_btn := Button.new()
	drop_anchor_btn.text = "Drop Personal Astral Anchor Here [U] (Max 2)"
	drop_anchor_btn.pressed.connect(func():
		if teleport_system and player and world:
			var res := teleport_system.place_personal_anchor(player.global_position, player.current_region, world)
			push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)) and story_system and progression:
				story_system.advance_side_quest("sq_anchor", 1, progression)
			_rebuild_waygate_buttons()
	)
	v.add_child(drop_anchor_btn)

	waygate_list_vbox = VBoxContainer.new()
	v.add_child(waygate_list_vbox)

	v.add_child(HSeparator.new())
	room_code_label = Label.new()
	room_code_label.text = "Session: OFFLINE_SOLO"
	v.add_child(room_code_label)

	var host_btn := Button.new()
	host_btn.text = "Host Online Cross-Play Room (WebSocket Port 9050)"
	host_btn.pressed.connect(func():
		if crossplay:
			var code := crossplay.host_online_crossplay_session(9050, true)
			var hidden := settings_system != null and settings_system.streamer_privacy_mode
			room_code_label.text = "Hosting Room: %s" % ("[HIDDEN · STREAMER MODE]" if hidden else code)
	)
	v.add_child(host_btn)

	join_url_edit = LineEdit.new()
	join_url_edit.placeholder_text = "wss://game.example.com:9050"
	join_url_edit.text = "127.0.0.1"
	v.add_child(join_url_edit)

	join_room_code_edit = LineEdit.new()
	join_room_code_edit.placeholder_text = "Room code (required)"
	v.add_child(join_room_code_edit)

	var join_btn := Button.new()
	join_btn.text = "Join Online Cross-Play Session"
	join_btn.pressed.connect(func():
		if crossplay:
			var ok := crossplay.join_online_crossplay_session(
				join_url_edit.text.strip_edges(),
				join_room_code_edit.text.strip_edges(),
				progression.character_name if progression else "Traveler",
				9050,
				true
			)
			push_log("Joining %s: %s" % [join_url_edit.text, "OK" if ok else "Failed"])
	)
	v.add_child(join_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Game (Manual Slot · Full Progress)"
	save_btn.pressed.connect(func():
		if save_manager:
			save_manager.save_game("manual")
		else:
			push_log("Save system unavailable.")
	)
	v.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.text = "Load Most Recent Save (Manual or Autosave)"
	load_btn.pressed.connect(func():
		if save_manager:
			if save_manager.load_game(""):
				_refresh_modal_labels()
		else:
			push_log("Save system unavailable.")
	)
	v.add_child(load_btn)

	scroll.add_child(v)
	map_panel.add_child(scroll)
	add_child(map_panel)

func _build_journal_panel() -> void:
	journal_panel = PanelContainer.new()
	journal_panel.visible = false
	journal_panel.set_anchors_preset(Control.PRESET_CENTER)
	journal_panel.offset_left = -360
	journal_panel.offset_right = 360
	journal_panel.offset_top = -275
	journal_panel.offset_bottom = 275

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_make_modal_header(v, "STORY JOURNAL — MAIN MISSIONS, TINKERTOWN ACT II, SIDE QUESTS & ACHIEVEMENTS [J / ESC]")
	v.add_child(HSeparator.new())

	journal_label = Label.new()
	journal_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(journal_label)

	scroll.add_child(v)
	journal_panel.add_child(scroll)
	add_child(journal_panel)

func _rebuild_waygate_buttons() -> void:
	if waygate_list_vbox == null or teleport_system == null:
		return
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	for c in waygate_list_vbox.get_children():
		c.queue_free()
	for g in teleport_system.waygates:
		var btn := Button.new()
		var unlocked := bool(g["unlocked"])
		btn.text = ("Warp -> %s" % g["name"]) if unlocked else ("[Undiscovered] %s" % g["name"])
		btn.disabled = not unlocked
		UITheme.style_button(btn, "secondary" if unlocked else "ghost", hc)
		var gid := String(g["id"])
		btn.pressed.connect(func():
			var res := teleport_system.fast_travel_to_waygate(gid, player, world)
			push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)):
				_close_all_panels()
		)
		waygate_list_vbox.add_child(btn)
	for i in range(teleport_system.personal_anchors.size()):
		var a: Dictionary = teleport_system.personal_anchors[i]
		var abtn := Button.new()
		abtn.text = "Warp -> %s (Personal Anchor)" % a["name"]
		UITheme.style_button(abtn, "arcane", hc)
		var idx := i
		abtn.pressed.connect(func():
			var res := teleport_system.fast_travel_to_personal_anchor(idx, player, world)
			push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)):
				_close_all_panels()
		)
		waygate_list_vbox.add_child(abtn)
	_enforce_min_hit_targets(waygate_list_vbox)

func _plot_map_marker(img: Image, px: int, py: int, sz: int, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for dx in range(-sz, sz + 1):
		for dy in range(-sz, sz + 1):
			var ix := px + dx
			var iy := py + dy
			if ix >= 0 and ix < w and iy >= 0 and iy < h:
				img.set_pixel(ix, iy, col)

func _render_journeymap_image(img: Image, center_chunk: Vector2i, half_span: int, fwd3: Vector3) -> void:
	if img == null or world == null:
		return
	var fog := Color(0.08, 0.10, 0.14)
	img.fill(fog)
	var store := world.region_store
	var w := img.get_width()
	var h := img.get_height()
	if store != null:
		for k in store.explored_chunks.keys():
			var cc: Vector2i = k
			var px := (cc.x - center_chunk.x) + half_span
			var py := (cc.y - center_chunk.y) + half_span
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, store.get_explored_color(cc))
	# Overlay Towns (gold)
	for t in world.towns:
		var tc := world.world_to_chunk(t["pos"] as Vector3)
		_plot_map_marker(img, (tc.x - center_chunk.x) + half_span, (tc.y - center_chunk.y) + half_span, 0, Color(1.0, 0.84, 0.24))
	# Overlay Camp Beds (green) & Portals / Waygates (cyan) & Personal Anchors (magenta)
	if store != null:
		for bed in store.get_all_placed_of_type("bed"):
			var pa: Array = bed.get("pos", [])
			if pa.size() == 3:
				var bc := world.world_to_chunk(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))
				_plot_map_marker(img, (bc.x - center_chunk.x) + half_span, (bc.y - center_chunk.y) + half_span, 0, Color(0.32, 0.96, 0.45))
	if teleport_system != null:
		for g in teleport_system.waygates:
			if bool(g["unlocked"]):
				var gc := world.world_to_chunk(g["pos"] as Vector3)
				_plot_map_marker(img, (gc.x - center_chunk.x) + half_span, (gc.y - center_chunk.y) + half_span, 0, Color(0.28, 0.94, 1.0))
		for a in teleport_system.personal_anchors:
			var ac := world.world_to_chunk(a["pos"] as Vector3)
			_plot_map_marker(img, (ac.x - center_chunk.x) + half_span, (ac.y - center_chunk.y) + half_span, 0, Color(0.95, 0.35, 0.92))
	# Player dot (white) + heading indicator (red)
	_plot_map_marker(img, half_span, half_span, 1, Color(1.0, 1.0, 1.0))
	var hx := half_span + roundi(fwd3.x * 2.0)
	var hy := half_span + roundi(fwd3.z * 2.0)
	_plot_map_marker(img, hx, hy, 0, Color(1.0, 0.25, 0.25))

func _refresh_minimap_texture() -> void:
	if world == null or player == null or minimap_image == null or minimap_texture == null:
		return
	var pc := world.world_to_chunk(player.global_position)
	var fwd3 := -player.transform.basis.z
	_render_journeymap_image(minimap_image, pc, 22, fwd3)
	minimap_texture.update(minimap_image)
	if minimap_footer_label != null:
		minimap_footer_label.text = "[%d, %d] · Seed %d" % [pc.x, pc.y, world.world_seed]

func _refresh_worldmap_texture() -> void:
	if world == null or player == null or worldmap_image == null or worldmap_texture == null:
		return
	var pc := world.world_to_chunk(player.global_position)
	var fwd3 := -player.transform.basis.z
	_render_journeymap_image(worldmap_image, pc, 45, fwd3)
	worldmap_texture.update(worldmap_image)

func _refresh_map_info_text() -> void:
	if map_info_label and player and world:
		var pc := world.world_to_chunk(player.global_position)
		var explored_cnt := world.region_store.explored_chunks.size() if world.region_store != null else 0
		map_info_label.text = "Region: %s | Pos: (%.0f, %.0f, %.0f) | Chunk: (%d, %d) | Seed: %d\nActive Chunks: %d/%d | Warm Cache: %d | Explored: %d | Build Mode [B]: %s\nHarbor Ships [E]: (156, 8) & (192, -18) | Cars [E]: (-12, 8) & (114, 6) | Tinkertown: (68, 54)" % [
			player.current_region,
			player.global_position.x, player.global_position.y, player.global_position.z,
			pc.x, pc.y, world.world_seed,
			optimizer.active_chunk_ring.size() if optimizer else 0,
			optimizer.get_max_active_chunks() if optimizer else 49,
			world._warm_mesh_cache.size(),
			explored_cnt,
			PlayerController.BUILD_TOOLS[player.build_tool_index].to_upper() if player.build_mode_active else "OFF"
		]
	_refresh_worldmap_texture()

func _refresh_modal_labels() -> void:
	if char_stats_label and progression and combat:
		char_stats_label.text = "Name: %s (%s | %s) | Attire: %s\nLevel %d | Stat Cap: %d / 7000 | Unspent Points: %d | Race Gems: %d\nSTR: %d | STA: %d | CHA: %d | LCK: %d | COD: %d\nOwned Weapons: %d | Owned Hooks: %d" % [
			progression.character_name, progression.culture, progression.race_name, progression.starter_attire,
			progression.level, progression.get_current_stat_cap(), progression.unspent_stat_points, progression.race_gems,
			progression.stats["Strength"], progression.stats["Stamina"],
			progression.stats["Charisma"], progression.stats["Luck"], progression.stats["Codesses"],
			combat.owned_weapons.size(), combat.owned_hooks.size()
		]
		if stats_asset_card:
			if combat.active_slot == 2 and combat.has_any_weapon():
				var weapon_index := int(combat.owned_weapons[combat.equipped_owned_weapon_pos]["index"])
				stats_asset_card.set_asset(Asset3DSpecRegistry.get_category_asset_id("weapons", weapon_index))
			elif combat.active_slot == 3 and combat.has_any_hook():
				var hook_index := int(combat.owned_hooks[combat.equipped_owned_hook_pos])
				stats_asset_card.set_asset(Asset3DSpecRegistry.get_category_asset_id("hooks", hook_index))
			elif not combat.equipped_armor.is_empty():
				var armor_index := 0
				for armor_i in range(GameCatalog.ARMORS.size()):
					if String(GameCatalog.ARMORS[armor_i]["name"]) == String(combat.equipped_armor.get("name", "")):
						armor_index = armor_i
						break
				stats_asset_card.set_asset(Asset3DSpecRegistry.get_category_asset_id("armor", armor_index))
	if story_system and progression:
		if journal_label:
			journal_label.text = story_system.get_journal_summary(progression.race_name)
		if merchant_favor_label:
			var fav_lbl := story_system.get_favorability_label(progression.race_name)
			var w_price := story_system.get_trade_price(50, progression.race_name)
			var h_price := story_system.get_trade_price(60, progression.race_name)
			merchant_favor_label.text = "Your Bloodline: %s | Standing: %s\nYour Gold: %dg | Neutral Banner: %s" % [
				progression.race_name, fav_lbl, progression.gold_pounds,
				"RAISED (1.0x Fair Trade)" if story_system.neutral_banner_active else ("OWNED (Lowered)" if story_system.neutral_banner_owned else "Not Owned")
			]
			if buy_w_btn:
				buy_w_btn.text = "Buy Selected Weapon (%dg -> Unlocks Slot [2])" % w_price
			if buy_h_btn:
				buy_h_btn.text = "Buy Selected Grappling Hook (%dg -> Unlocks Slot [3])" % h_price
			if buy_banner_btn:
				if story_system.neutral_banner_owned:
					buy_banner_btn.text = "Lower Neutral Banner (Restore Race Standing)" if story_system.neutral_banner_active else "Raise Neutral Banner (Lock Standing to Neutral 1.0x)"
				else:
					buy_banner_btn.text = "Buy & Raise Neutral Banner (45g — Neutralizes Race Bias)"
	_refresh_map_info_text()
	_rebuild_waygate_buttons()

func _build_settings_panel() -> void:
	esc_menu_backdrop = ColorRect.new()
	esc_menu_backdrop.name = "EscapeMenuBackdrop"
	esc_menu_backdrop.visible = false
	esc_menu_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	esc_menu_backdrop.color = Color(0.02, 0.03, 0.05, 0.58)
	add_child(esc_menu_backdrop)

	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -430
	settings_panel.offset_right = 430
	settings_panel.offset_top = -300
	settings_panel.offset_bottom = 300

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Header Bar
	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = "PAUSE & SETTINGS — LEGENDS OF THE TAROS [ESC / O]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_settings_session_badge = Label.new()
	_settings_session_badge.text = "SOLO"
	hdr.add_child(_settings_session_badge)

	_settings_close_x_btn = Button.new()
	_settings_close_x_btn.text = "✕"
	_settings_close_x_btn.custom_minimum_size = Vector2(44, 44)
	UITheme.style_button(_settings_close_x_btn, "danger", settings_system != null and settings_system.high_contrast_hud, 44.0)
	_settings_close_x_btn.pressed.connect(_close_all_panels)
	hdr.add_child(_settings_close_x_btn)
	root_v.add_child(hdr)

	# 6 Navigation Tabs
	var tab_row := HBoxContainer.new()
	var tabs := [
		["general", "General"],
		["video", "Video"],
		["audio", "Audio"],
		["controller", "Controller"],
		["session", "Session & Safety"],
		["controls", "Controls"]
	]
	_settings_tab_buttons.clear()
	_settings_tab_containers.clear()
	for pair in tabs:
		var tid := String(pair[0])
		var tname := String(pair[1])
		var tb := Button.new()
		tb.text = tname
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key := tid
		tb.pressed.connect(func():
			select_settings_tab(key)
		)
		tab_row.add_child(tb)
		_settings_tab_buttons[tid] = tb
	root_v.add_child(tab_row)
	root_v.add_child(HSeparator.new())

	# Tab Content Area
	var tab_host := Control.new()
	tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(tab_host)

	var make_tab := func(tid: String) -> VBoxContainer:
		var sc := ScrollContainer.new()
		sc.set_anchors_preset(Control.PRESET_FULL_RECT)
		sc.visible = (tid == "general")
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(vb)
		tab_host.add_child(sc)
		_settings_tab_containers[tid] = sc
		return vb

	var gen_v: VBoxContainer = make_tab.call("general")
	var vid_v: VBoxContainer = make_tab.call("video")
	var aud_v: VBoxContainer = make_tab.call("audio")
	var pad_v: VBoxContainer = make_tab.call("controller")
	var ses_v: VBoxContainer = make_tab.call("session")
	var ctl_v: VBoxContainer = make_tab.call("controls")

	var tab_sync_fns: Array[Callable] = []
	var add_slider := func(parent: Container, fmt: String, mn: float, mx: float, st: float, getter: Callable, setter: Callable) -> void:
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
			_apply_settings_now()
		)
		parent.add_child(lbl)
		parent.add_child(sl)
		tab_sync_fns.append(func():
			var cur := float(getter.call())
			sl.set_value_no_signal(cur)
			lbl.text = fmt % cur
		)
	var add_check := func(parent: Container, text: String, getter: Callable, setter: Callable) -> void:
		var cb := CheckBox.new()
		cb.text = text
		cb.button_pressed = bool(getter.call())
		cb.toggled.connect(func(on: bool):
			setter.call(on)
			_apply_settings_now()
		)
		parent.add_child(cb)
		tab_sync_fns.append(func():
			cb.set_pressed_no_signal(bool(getter.call()))
		)
	var add_option := func(parent: Container, prefix: String, items: Array[String], getter: Callable, setter: Callable) -> void:
		var opt := OptionButton.new()
		for it: String in items:
			opt.add_item(prefix + it)
		opt.selected = maxi(0, items.find(String(getter.call())))
		opt.item_selected.connect(func(idx: int):
			setter.call(items[idx])
			_apply_settings_now()
		)
		parent.add_child(opt)
		tab_sync_fns.append(func():
			opt.selected = maxi(0, items.find(String(getter.call())))
		)

	# ── TAB 1: GENERAL (Presets, Camera, Shift-Lock, HUD, Telemetry, UI Scale, Pause & Creative) ──
	var pre_lbl := Label.new()
	pre_lbl.text = "Quick Performance & FX Presets:"
	gen_v.add_child(pre_lbl)
	var pre_row := HBoxContainer.new()
	for pname: String in ["Low Power Mode", "Low Spark", "Balanced", "Effect Mode", "Ultra"]:
		var b := Button.new()
		b.text = pname
		var key: String = pname
		b.pressed.connect(func():
			if settings_system:
				var msg := settings_system.apply_preset(key)
				_apply_settings_now()
				push_log(msg)
		)
		pre_row.add_child(b)
	gen_v.add_child(pre_row)
	gen_v.add_child(HSeparator.new())

	if settings_system:
		var ss := settings_system
		var cam_opt := OptionButton.new()
		for cv: String in SettingsSystem.CAMERA_VIEWS:
			cam_opt.add_item("Camera Mode [F5]: " + cv)
		cam_opt.selected = clampi(ss.camera_view, 0, SettingsSystem.CAMERA_VIEWS.size() - 1)
		cam_opt.item_selected.connect(func(idx: int):
			ss.camera_view = idx
			_apply_settings_now()
		)
		gen_v.add_child(cam_opt)
		tab_sync_fns.append(func(): cam_opt.selected = clampi(ss.camera_view, 0, SettingsSystem.CAMERA_VIEWS.size() - 1))

		add_slider.call(gen_v, "Camera Distance: %.1fm", 2.4, 8.0, 0.2, func(): return ss.camera_distance, func(v: float): ss.camera_distance = v)
		add_slider.call(gen_v, "Camera Shoulder Offset: %+.2fm", -1.1, 1.1, 0.05, func(): return ss.camera_shoulder_offset, func(v: float): ss.camera_shoulder_offset = v)
		add_slider.call(gen_v, "Mouse Sensitivity: %.2fx", 0.1, 3.0, 0.05, func(): return ss.mouse_sensitivity, func(v: float): ss.mouse_sensitivity = v)
		add_slider.call(gen_v, "ADS Mouse Sensitivity: %.2fx", 0.2, 1.5, 0.05, func(): return ss.mouse_ads_sensitivity, func(v: float): ss.mouse_ads_sensitivity = v)
		add_slider.call(gen_v, "Mouse Smoothing: %.0f%%", 0.0, 85.0, 5.0, func(): return ss.mouse_smoothing * 100.0, func(v: float): ss.mouse_smoothing = v / 100.0)
		add_slider.call(gen_v, "Controller Look Speed: %.2fx", 0.5, 4.0, 0.1, func(): return ss.controller_sensitivity, func(v: float): ss.controller_sensitivity = v)
		add_slider.call(gen_v, "Camera FOV: %.0f°", 60.0, 110.0, 1.0, func(): return ss.camera_fov, func(v: float): ss.camera_fov = v)
		add_slider.call(gen_v, "Camera Head-Bob: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.camera_bob_strength * 100.0, func(v: float): ss.camera_bob_strength = v / 100.0)

		var gen_checks := HBoxContainer.new()
		add_check.call(gen_checks, "Invert Mouse X", func(): return ss.invert_x, func(on: bool): ss.invert_x = on)
		add_check.call(gen_checks, "Invert Mouse Y", func(): return ss.invert_y, func(on: bool): ss.invert_y = on)
		add_check.call(gen_checks, "Shift-Lock Switch [Left Alt]", func(): return ss.shift_lock_enabled, func(on: bool): ss.shift_lock_enabled = on)
		add_check.call(gen_checks, "Reduced Motion", func(): return ss.reduced_motion, func(on: bool): ss.reduced_motion = on)
		gen_v.add_child(gen_checks)

		var reset_cam_btn := Button.new()
		reset_cam_btn.text = "Reset Camera & Mouse to Defaults"
		reset_cam_btn.pressed.connect(func():
			ss.reset_camera_mouse_defaults()
			_apply_settings_now()
			_sync_settings_ui.call()
		)
		gen_v.add_child(reset_cam_btn)

		gen_v.add_child(HSeparator.new())
		var hud_lbl := Label.new()
		hud_lbl.text = "HUD, Telemetry & Pause Options:"
		gen_v.add_child(hud_lbl)
		var hud_grid := GridContainer.new()
		hud_grid.columns = 2
		add_check.call(hud_grid, "Show Live Minimap", func(): return ss.show_minimap, func(on: bool): ss.show_minimap = on)
		add_check.call(hud_grid, "Show Controls Legend", func(): return ss.show_controls_legend, func(on: bool): ss.show_controls_legend = on)
		add_check.call(hud_grid, "Show Center Crosshair", func(): return ss.show_crosshair, func(on: bool): ss.show_crosshair = on)
		add_check.call(hud_grid, "Show Performance Stats Overlay", func(): return ss.show_performance_stats, func(on: bool): ss.show_performance_stats = on)
		add_check.call(hud_grid, "High Contrast HUD", func(): return ss.high_contrast_hud, func(on: bool): ss.high_contrast_hud = on)
		add_check.call(hud_grid, "Combat Readability Cues", func(): return ss.combat_cues_enabled, func(on: bool): ss.combat_cues_enabled = on)
		add_check.call(hud_grid, "Camera Shake", func(): return ss.camera_shake_enabled, func(on: bool): ss.camera_shake_enabled = on)
		add_check.call(hud_grid, "Opt-In Local Diagnostics", func(): return ss.diagnostics_enabled, func(on: bool): ss.diagnostics_enabled = on)
		add_check.call(hud_grid, "Auto-Pause Solo World in [Esc] Menu", func(): return ss.auto_pause_in_menu, func(on: bool):
			ss.auto_pause_in_menu = on
			if settings_panel != null and settings_panel.visible and game_started and world != null and (crossplay == null or crossplay.network_mode == "OFFLINE_SOLO"):
				if not on and _paused_by_esc_menu:
					world.is_paused = false
					_paused_by_esc_menu = false
				elif on and not world.is_paused:
					world.is_paused = true
					_paused_by_esc_menu = true
				_update_settings_header_and_footer()
		)
		gen_v.add_child(hud_grid)

		add_slider.call(gen_v, "HUD Text / UI Scale: %.0f%%", 85.0, 125.0, 5.0, func(): return ss.ui_scale * 100.0, func(v: float): ss.ui_scale = v / 100.0)
		add_slider.call(gen_v, "Caption Text Size: %.0fpx", 14.0, 24.0, 1.0, func(): return float(ss.caption_text_size), func(v: float): ss.caption_text_size = int(v))

		gen_v.add_child(HSeparator.new())
		var cr_title := Label.new()
		cr_title.text = "Creative Sandbox & Pathway Switcher:"
		gen_v.add_child(cr_title)
		add_check.call(gen_v, "Enable Creative Mode (Double-Tap Space to Fly + Unlimited Resources)", func(): return ss.creative_mode, func(on: bool):
			ss.creative_mode = on
			push_log("Creative Mode: %s (Double-tap Space to Fly!)" % ("ENABLED" if on else "DISABLED"))
		)

	var cr_row := HBoxContainer.new()
	creative_pathway_opt = OptionButton.new()
	for pw: String in GameCatalog.ARCANE_PATHWAYS:
		if pw != "Unawakened Mortal":
			creative_pathway_opt.add_item(pw)
	cr_row.add_child(creative_pathway_opt)
	var switch_path_btn := Button.new()
	switch_path_btn.text = "Switch Pathway Instantly (Creative)"
	switch_path_btn.pressed.connect(func():
		if player and not player.creative_mode:
			push_log("Enable Creative Mode above (or type /gmc) to switch Pathways anytime!")
			return
		if progression:
			var chosen := creative_pathway_opt.get_item_text(creative_pathway_opt.selected)
			progression.pathway = chosen
			if progression.sequence_rank >= 10:
				progression.sequence_rank = 9
			progression.recompute_derived_pools()
			progression.spirituality = progression.max_spirituality
			if combat:
				combat.loadout_changed.emit()
			progression.stats_changed.emit()
			push_log("Creative Pathway switched to [%s] (Seq %d)!" % [chosen, progression.sequence_rank])
	)
	cr_row.add_child(switch_path_btn)
	gen_v.add_child(cr_row)

	var reset_all_btn := Button.new()
	reset_all_btn.text = "Reset All Settings to Defaults"
	reset_all_btn.pressed.connect(func():
		if settings_system:
			settings_system.reset_all_defaults()
			_apply_settings_now()
			push_log("All settings reset to factory defaults.")
	)
	gen_v.add_child(reset_all_btn)

	# ── TAB 2: VIDEO (ARK-style Display, VSync, FPS Cap, Scale, Gamma & Streaming Chunks) ──
	if settings_system:
		var ss := settings_system
		var disp_row := HBoxContainer.new()
		add_option.call(disp_row, "Display: ", SettingsSystem.DISPLAY_MODES, func(): return ss.display_mode, func(v: String): ss.display_mode = v)
		add_option.call(disp_row, "VSync: ", SettingsSystem.VSYNC_MODES, func(): return ss.vsync_mode, func(v: String): ss.vsync_mode = v)
		add_option.call(disp_row, "FPS Limit: ", SettingsSystem.FPS_CAPS, func(): return ss.fps_cap_mode, func(v: String): ss.fps_cap_mode = v)
		vid_v.add_child(disp_row)

		add_slider.call(vid_v, "3D Render Resolution Scale: %.0f%%", 50.0, 100.0, 5.0, func(): return ss.render_scale * 100.0, func(v: float): ss.render_scale = v / 100.0)
		add_slider.call(vid_v, "Brightness / Gamma: %.2f", 0.70, 1.60, 0.05, func(): return ss.gamma_brightness, func(v: float): ss.gamma_brightness = v)
		add_slider.call(vid_v, "Render Distance: %.0fm", 150.0, 1200.0, 50.0, func(): return ss.render_distance, func(v: float): ss.render_distance = v)
		add_slider.call(vid_v, "Chunk Loading Radius: %.0f chunks (8GB RAM safe)", 1.0, 6.0, 1.0, func(): return float(ss.chunk_load_radius), func(v: float): ss.chunk_load_radius = int(v))

		var fx_row := HBoxContainer.new()
		add_option.call(fx_row, "Particles: ", SettingsSystem.PARTICLES_MODES, func(): return ss.particles_mode, func(v: String): ss.particles_mode = v)
		add_option.call(fx_row, "FX: ", SettingsSystem.EFFECTS_MODES, func(): return ss.effects_mode, func(v: String): ss.effects_mode = v)
		add_option.call(fx_row, "Power: ", SettingsSystem.POWER_MODES, func(): return ss.power_mode, func(v: String): ss.power_mode = v)
		add_option.call(fx_row, "Shadows: ", SettingsSystem.SHADOWS_MODES, func(): return ss.shadows_mode, func(v: String): ss.shadows_mode = v)
		vid_v.add_child(fx_row)

		add_check.call(vid_v, "Enable Atmospheric Distance Fog", func(): return ss.fog_enabled, func(on: bool): ss.fog_enabled = on)

	# ── TAB 3: AUDIO & SUBTITLES ──
	if settings_system:
		var ss := settings_system
		add_slider.call(aud_v, "Master Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.master_volume * 100.0, func(v: float): ss.master_volume = v / 100.0)
		add_slider.call(aud_v, "Dialogue / Cutscene Voice Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.voice_volume * 100.0, func(v: float): ss.voice_volume = v / 100.0)
		add_slider.call(aud_v, "Ambient Whisper Volume: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.ambient_volume * 100.0, func(v: float): ss.ambient_volume = v / 100.0)
		add_slider.call(aud_v, "Voice Speech Rate: %.2fx", 0.75, 1.35, 0.05, func(): return ss.voice_rate_scale, func(v: float): ss.voice_rate_scale = v)
		add_check.call(aud_v, "Enable Spoken Cutscene & NPC Voices (OS TTS)", func(): return ss.tts_voices_enabled, func(on: bool): ss.tts_voices_enabled = on)
		add_check.call(aud_v, "Enable Ambient Biome Whispers", func(): return ss.ambient_whispers_enabled, func(on: bool): ss.ambient_whispers_enabled = on)
		add_check.call(aud_v, "Show Typewriter Dialogue Subtitles", func(): return ss.subtitles_enabled, func(on: bool): ss.subtitles_enabled = on)

	# ── TAB 4: CONTROLLER ──
	_build_controller_settings(pad_v)

	# ── TAB 5: SESSION & SAFETY (Moderated Roblox Escape Features) ──
	var ses_hdr := Label.new()
	ses_hdr.text = "REALM SESSION & SAFETY CONTROLS:"
	ses_v.add_child(ses_hdr)
	_session_info_label = Label.new()
	_session_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	ses_v.add_child(_session_info_label)

	var ses_btns := HBoxContainer.new()
	var copy_code_btn := Button.new()
	copy_code_btn.text = "Copy Room Code"
	copy_code_btn.pressed.connect(func():
		var code := crossplay.active_room_code if crossplay else ""
		if code.is_empty():
			push_log("Offline Solo session — host an online room in [M] first.")
		else:
			DisplayServer.clipboard_set(code)
			push_log("Room code copied to clipboard.")
	)
	ses_btns.add_child(copy_code_btn)

	var copy_seed_btn := Button.new()
	copy_seed_btn.text = "Copy World Seed"
	copy_seed_btn.pressed.connect(func():
		var s := str(world.world_seed if world else WorldManager.DEFAULT_WORLD_SEED)
		DisplayServer.clipboard_set(s)
		push_log("Copied World Seed [%s] to clipboard." % s)
	)
	ses_btns.add_child(copy_seed_btn)

	var disc_btn := Button.new()
	disc_btn.text = "Disconnect Online Session"
	disc_btn.pressed.connect(func():
		if crossplay:
			crossplay.disconnect_session()
			_rebuild_session_roster_ui()
			_update_settings_header_and_footer()
			push_log("Disconnected from online session — now OFFLINE_SOLO.")
	)
	ses_btns.add_child(disc_btn)
	ses_v.add_child(ses_btns)

	if settings_system:
		var ss := settings_system
		var saf_row := HBoxContainer.new()
		add_check.call(saf_row, "Safe Chat / Log Filter (Mask Profanity)", func(): return ss.safe_chat_filter, func(on: bool): ss.safe_chat_filter = on)
		add_check.call(saf_row, "Streamer Privacy Mode (Hide Room Codes)", func(): return ss.streamer_privacy_mode, func(on: bool):
			ss.streamer_privacy_mode = on
			_rebuild_session_roster_ui()
			_update_settings_header_and_footer()
		)
		add_option.call(saf_row, "Join Policy: ", SettingsSystem.JOIN_POLICIES, func(): return ss.multiplayer_join_policy, func(v: String): ss.multiplayer_join_policy = v)
		ses_v.add_child(saf_row)

	ses_v.add_child(HSeparator.new())
	var ros_lbl := Label.new()
	ros_lbl.text = "PLAYERS IN REALM (Mute / Block / Host Kick):"
	ses_v.add_child(ros_lbl)
	_session_roster_vbox = VBoxContainer.new()
	ses_v.add_child(_session_roster_vbox)

	ses_v.add_child(HSeparator.new())
	var rep_lbl := Label.new()
	rep_lbl.text = "REPORT PLAYER OR BUG (Saved locally to user://moderation_reports.log):"
	ses_v.add_child(rep_lbl)
	var rep_row := HBoxContainer.new()
	var rep_target := LineEdit.new()
	rep_target.placeholder_text = "Player name or World feature"
	rep_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_row.add_child(rep_target)
	var rep_reason := OptionButton.new()
	for rname: String in ["Harassment / Chat Abuse", "Cheating / Exploit", "Griefing / Terrain Vandalism", "Inappropriate Name", "Gameplay Bug"]:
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
		var tgt := rep_target.text.strip_edges()
		if tgt.is_empty():
			tgt = "General / Realm"
		var rsn := rep_reason.get_item_text(rep_reason.selected)
		var det := rep_details.text.strip_edges()
		if crossplay:
			crossplay.submit_moderation_report(tgt, rsn, det)
		rep_details.text = ""
		push_log("Moderation report recorded for [%s] (%s)." % [tgt, rsn])
	)
	rep_det_row.add_child(rep_submit)
	ses_v.add_child(rep_det_row)

	# ── TAB 6: CONTROLS REFERENCE ──
	var kb_title := Label.new()
	kb_title.text = "KEYBINDS & CONTROLS REFERENCE (LAPTOP / KEYBOARD & CONTROLLER):"
	ctl_v.add_child(kb_title)

	var kb_laptop := Label.new()
	kb_laptop.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_laptop.text = """=== LAPTOP / KEYBOARD & MOUSE ===
• W / A / S / D — Move character, steer Ships, Steam-Cars & Tamed Mounts, or fly in Creative Mode
• Shift — Sprint / Vehicle Turbo / Fast Creative Flight | Ctrl — Crouch / Descend (Ctrl + Space = Bullet Jump)
• Space — Jump / Ascend / Double-Tap Space in Creative Mode to Fly / Advance Dialogue
• Left-Click (LMB) — Attack, Shoot, Grappling Hook, or Build/Sculpt in Build Mode ([B])
• Right-Click (RMB) — Over-the-Shoulder Aim (ADS), Aim-Glide, or Dismantle in Build Mode ([B])
• Middle-Click or L — Target Lock-On | 1-4 or Wheel — Hotbar ([1] Combat, [2] Weapon, [3] Hook, [4] Pathway)
• Left Alt — Shift-Lock Switch (toggle locked mouse camera vs. free cursor)
• Z / X / C — Pathway & Weapon Mastery Skills | V — Bloodline Racial Ability | F — Parry | Q — Dodge Roll
• E — Interact (NPCs, Vehicles, Mining Ore, Tame & Ride Creatures, Camp Bed, Shrines, Forge, Cauldron, Merchant)
• B — Toggle Build & Terraform Mode ([ / ] cycles dig, raise, block, wall, torch, bed, portal)
• G / U — Astral Blink / Drop Personal Anchor | F5 — Cycle Camera Views | T / P — Torch / 3D Ping
• Tab — Stats | M — JourneyMap & Travel | J — Journal | N — Skill Tree | / — Commands | Esc or O — Pause & Settings"""
	ctl_v.add_child(kb_laptop)
	ctl_v.add_child(HSeparator.new())

	var kb_pad := Label.new()
	kb_pad.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_pad.text = """=== PS5 DUALSENSE / XBOX / SWITCH PRO / CONTROLLER DEFAULT LAYOUT (remappable in Controller tab) ===
• Left Stick — Move & Steer | L3 — Sprint | Right Stick — Look | R3 — Dodge Roll (Q)
• Cross / A — Jump / Advance Dialogue | Circle / B — Crouch / Close Menus
• Square / X — Interact / Mine / Ride (E) | Triangle / Y — Parry (F)
• R2 / RT — Primary Action (LMB) | L2 / LT — Aim (ADS) & Glide | L1 / R1 — Cycle Hotbar
• D-Pad Left / Up / Right — Skills Z / X / C | D-Pad Down — Bloodline Ability V
• Options / Start — Stats & Quick Actions | Share / Back — JourneyMap"""
	ctl_v.add_child(kb_pad)

	# Persistent Action Footer Bar
	root_v.add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	_resume_menu_btn = Button.new()
	_resume_menu_btn.text = "Resume Game [Esc]"
	_resume_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_menu_btn.pressed.connect(_close_all_panels)
	foot.add_child(_resume_menu_btn)

	_save_world_btn = Button.new()
	_save_world_btn.text = "Save World"
	_save_world_btn.pressed.connect(func():
		if save_manager:
			save_manager.save_game("manual")
		else:
			push_log("Save system unavailable.")
	)
	foot.add_child(_save_world_btn)

	_reset_char_btn = Button.new()
	_reset_char_btn.text = "Reset Character"
	_reset_char_btn.pressed.connect(func():
		if not _confirm_reset_char:
			_confirm_reset_char = true
			_reset_char_btn.text = "Confirm Reset?"
			return
		_reset_footer_confirms()
		if player:
			player.respawn_character()
		_close_all_panels()
	)
	foot.add_child(_reset_char_btn)

	_return_title_btn = Button.new()
	_return_title_btn.text = "Return to Title"
	_return_title_btn.pressed.connect(func():
		if not _confirm_return_title:
			_confirm_return_title = true
			_return_title_btn.text = "Confirm Title?"
			return
		_return_to_title_screen()
	)
	foot.add_child(_return_title_btn)

	_quit_game_btn = Button.new()
	_quit_game_btn.text = "Quit Game"
	_quit_game_btn.pressed.connect(func():
		if not _confirm_quit_game:
			_confirm_quit_game = true
			_quit_game_btn.text = "Confirm Quit?"
			return
		if world != null and world.region_store != null:
			world.region_store.flush_all_dirty()
		if settings_system != null:
			settings_system.save_settings()
		if save_manager != null and game_started:
			save_manager.save_game("auto", true)
		get_tree().quit()
	)
	foot.add_child(_quit_game_btn)
	root_v.add_child(foot)

	settings_panel.add_child(root_v)
	add_child(settings_panel)

	_sync_settings_ui = func():
		for f: Callable in tab_sync_fns:
			f.call()
		if settings_system != null:
			var hc_now: bool = settings_system.high_contrast_hud
			var scale_now: float = settings_system.ui_scale
			if hc_now != _last_applied_hc or not is_equal_approx(scale_now, _last_applied_ui_scale):
				_apply_high_contrast_theme()
			_sync_gameplay_hud_visibility()
			if subtitle_label:
				subtitle_label.add_theme_font_size_override("font_size", settings_system.caption_text_size)
			if room_code_label and crossplay != null and not crossplay.active_room_code.is_empty():
				var h_str := "[HIDDEN · STREAMER MODE]" if settings_system.streamer_privacy_mode else crossplay.active_room_code
				room_code_label.text = "Session: %s | Code: %s" % [crossplay.network_mode, h_str]
			_refresh_mp_hub_state()
		_update_settings_header_and_footer()

	if settings_system:
		settings_system.settings_changed.connect(_sync_settings_ui)
	select_settings_tab("general")

func _update_settings_header_and_footer() -> void:
	if _settings_session_badge:
		var seed_v := world.world_seed if world else WorldManager.DEFAULT_WORLD_SEED
		if crossplay == null or crossplay.network_mode == "OFFLINE_SOLO":
			_settings_session_badge.text = "SOLO · Seed %d%s" % [seed_v, " · PAUSED" if _paused_by_esc_menu else ""]
		else:
			var hide_code := settings_system != null and settings_system.streamer_privacy_mode
			var code_disp := "[HIDDEN]" if hide_code else crossplay.active_room_code
			_settings_session_badge.text = "%s · Room %s · %d Peers" % [crossplay.network_mode, code_disp, crossplay.connected_peers.size()]
	if _resume_menu_btn:
		_resume_menu_btn.text = "Back to Title [Esc]" if not game_started else "Resume Game [Esc]"
	if _save_world_btn:
		_save_world_btn.disabled = not game_started
	if _reset_char_btn:
		_reset_char_btn.disabled = not game_started
	if _return_title_btn:
		_return_title_btn.disabled = not game_started

func _rebuild_session_roster_ui() -> void:
	if _session_info_label:
		var seed_v := world.world_seed if world else WorldManager.DEFAULT_WORLD_SEED
		var mode_v := crossplay.network_mode if crossplay else "OFFLINE_SOLO"
		var hide_code := settings_system != null and settings_system.streamer_privacy_mode
		var code_v := "[HIDDEN · STREAMER PRIVACY ON]" if hide_code else (crossplay.active_room_code if (crossplay and not crossplay.active_room_code.is_empty()) else "None (Solo)")
		_session_info_label.text = "Network Mode: %s | Room Code: %s | World Seed: %d | Connected Peers: %d" % [
			mode_v, code_v, seed_v, crossplay.connected_peers.size() if crossplay else 0
		]
	if _session_roster_vbox == null:
		return
	for c in _session_roster_vbox.get_children():
		c.queue_free()
	var local_row := HBoxContainer.new()
	var local_lbl := Label.new()
	local_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cname := progression.character_name if progression else "Traveler"
	var crace := progression.race_name if progression else "Human"
	var cpath := progression.pathway if progression else "Unawakened Mortal"
	local_lbl.text = "• [YOU] %s (%s · %s)" % [cname, crace, cpath]
	local_row.add_child(local_lbl)
	_session_roster_vbox.add_child(local_row)

	if crossplay == null or crossplay.connected_peers.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No remote players connected right now. Host or join via [M] JourneyMap -> Cross-Play."
		_session_roster_vbox.add_child(empty_lbl)
		return

	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	var is_host := crossplay.network_mode == "ONLINE_HOST"
	for pid_raw in crossplay.connected_peers.keys():
		var pid := int(pid_raw)
		var pinfo: Dictionary = crossplay.connected_peers[pid_raw] as Dictionary
		var pname := String(pinfo.get("name", "Traveler_%d" % pid))
		var row := HBoxContainer.new()
		var plbl := Label.new()
		plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plbl.text = "• Peer #%d: %s (%s)%s%s" % [
			pid, pname, String(pinfo.get("race", "Human")),
			" [MUTED]" if crossplay.is_peer_muted(pid) else "",
			" [BLOCKED]" if crossplay.is_peer_blocked(pid) else ""
		]
		row.add_child(plbl)

		var mute_btn := Button.new()
		mute_btn.text = "Unmute" if crossplay.is_peer_muted(pid) else "Mute"
		UITheme.style_button(mute_btn, "secondary", hc, 88.0)
		var cap_pid := pid
		mute_btn.pressed.connect(func():
			crossplay.toggle_mute_peer(cap_pid)
		)
		row.add_child(mute_btn)

		var block_btn := Button.new()
		block_btn.text = "Unblock" if crossplay.is_peer_blocked(pid) else "Block"
		UITheme.style_button(block_btn, "secondary", hc, 88.0)
		block_btn.pressed.connect(func():
			crossplay.toggle_block_peer(cap_pid)
		)
		row.add_child(block_btn)

		if is_host:
			var kick_btn := Button.new()
			kick_btn.text = "Kick"
			UITheme.style_button(kick_btn, "danger", hc, 76.0)
			kick_btn.pressed.connect(func():
				if crossplay.kick_peer(cap_pid):
					push_log("Kicked %s from session." % pname)
			)
			row.add_child(kick_btn)
		_session_roster_vbox.add_child(row)
	_enforce_min_hit_targets(_session_roster_vbox)

func _apply_settings_now() -> void:
	if settings_system:
		settings_system.apply_all(player, world, optimizer, dialogue_system, crossplay)

## Labeled slider bound to a getter/setter pair. Returns a sync callable for _sync_settings_ui.
func _pad_slider(v: VBoxContainer, fmt: String, min_v: float, max_v: float, step: float, getter: Callable, setter: Callable) -> Callable:
	var lbl := Label.new()
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.value = float(getter.call())
	lbl.text = fmt % sl.value
	sl.value_changed.connect(func(val: float):
		lbl.text = fmt % val
		setter.call(val)
		_apply_settings_now()
	)
	v.add_child(lbl)
	v.add_child(sl)
	return func():
		sl.set_value_no_signal(float(getter.call()))
		lbl.text = fmt % float(getter.call())

func _pad_check(v: Container, text: String, getter: Callable, setter: Callable) -> Callable:
	var cb := CheckBox.new()
	cb.text = text
	cb.button_pressed = bool(getter.call())
	cb.toggled.connect(func(on: bool):
		setter.call(on)
		_apply_settings_now()
	)
	v.add_child(cb)
	return func(): cb.set_pressed_no_signal(bool(getter.call()))

func _pad_option(v: Container, prefix: String, items: Array[String], getter: Callable, setter: Callable) -> Callable:
	var opt := OptionButton.new()
	for it: String in items:
		opt.add_item(prefix + it)
	opt.selected = maxi(0, items.find(String(getter.call())))
	opt.item_selected.connect(func(idx: int):
		setter.call(items[idx])
		_apply_settings_now()
	)
	v.add_child(opt)
	return func(): opt.selected = maxi(0, items.find(String(getter.call())))

func _pad_button_label(btn: int) -> String:
	var style := settings_system.get_prompt_style() if settings_system else "Xbox"
	if settings_system and settings_system.pad_flip_bumpers_triggers:
		var trig := ControllerConfig.trigger_names(style)
		if btn == int(JOY_BUTTON_LEFT_SHOULDER):
			return trig[0]
		if btn == int(JOY_BUTTON_RIGHT_SHOULDER):
			return trig[1]
	return ControllerConfig.button_name(btn, style)

func _refresh_pad_rebind_labels() -> void:
	if settings_system == null:
		return
	for action in _pad_rebind_buttons.keys():
		var b: Button = _pad_rebind_buttons[action]
		if action == _pad_rebind_action:
			b.text = "Press a button… (Back = cancel, Backspace = unbind)"
		else:
			b.text = _pad_button_label(int(settings_system.pad_bindings.get(action, ControllerConfig.UNBOUND)))

## Controller tab modelled on the menus most modern console/PC games ship (see ControllerConfig).
func _build_controller_settings(v: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "CONTROLLER (Xbox / PlayStation / Switch Pro / Generic — plug & play)"
	v.add_child(title)
	if settings_system == null:
		var na := Label.new()
		na.text = "Controller settings unavailable (settings system not loaded)."
		v.add_child(na)
		return
	var ss := settings_system
	_pad_sync_fns.clear()

	# Layout preset + prompts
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
		if chosen == "Custom":
			return
		ss.apply_controller_preset(chosen)
		_apply_settings_now()
		push_log("Controller layout: %s" % chosen)
	)
	top.add_child(preset_opt)
	_pad_sync_fns.append(func(): preset_opt.selected = maxi(0, presets.find(ss.pad_layout_preset)))
	_pad_sync_fns.append(_pad_option(top, "Button Prompts: ", ControllerConfig.BUTTON_PROMPTS, func(): return ss.pad_button_prompts, func(val: String): ss.pad_button_prompts = val))
	v.add_child(top)

	# Look
	_pad_sync_fns.append(_pad_slider(v, "Horizontal Look Sensitivity: %.2fx", 0.25, 4.0, 0.05, func(): return ss.pad_look_sens_x, func(val: float): ss.pad_look_sens_x = val))
	_pad_sync_fns.append(_pad_slider(v, "Vertical Look Sensitivity: %.2fx", 0.25, 4.0, 0.05, func(): return ss.pad_look_sens_y, func(val: float): ss.pad_look_sens_y = val))
	_pad_sync_fns.append(_pad_slider(v, "Aim-Down-Sights (ADS) Sensitivity Multiplier: %.2fx", 0.25, 1.5, 0.05, func(): return ss.pad_ads_sens, func(val: float): ss.pad_ads_sens = val))
	var inv_row := HBoxContainer.new()
	_pad_sync_fns.append(_pad_check(inv_row, "Invert Look X", func(): return ss.pad_invert_x, func(on: bool): ss.pad_invert_x = on))
	_pad_sync_fns.append(_pad_check(inv_row, "Invert Look Y", func(): return ss.pad_invert_y, func(on: bool): ss.pad_invert_y = on))
	_pad_sync_fns.append(_pad_check(inv_row, "Southpaw (swap sticks)", func(): return ss.pad_southpaw, func(on: bool): ss.pad_southpaw = on))
	v.add_child(inv_row)
	var curve_row := HBoxContainer.new()
	_pad_sync_fns.append(_pad_option(curve_row, "Response Curve: ", ControllerConfig.RESPONSE_CURVES, func(): return ss.pad_response_curve, func(val: String): ss.pad_response_curve = val))
	_pad_sync_fns.append(_pad_option(curve_row, "Aim Assist: ", ControllerConfig.AIM_ASSIST_LEVELS, func(): return ss.pad_aim_assist, func(val: String): ss.pad_aim_assist = val))
	v.add_child(curve_row)

	# Deadzones & triggers
	_pad_sync_fns.append(_pad_slider(v, "Left Stick Deadzone (movement): %.2f", 0.0, 0.4, 0.01, func(): return ss.pad_left_deadzone, func(val: float): ss.pad_left_deadzone = val))
	_pad_sync_fns.append(_pad_slider(v, "Right Stick Deadzone (camera): %.2f", 0.0, 0.4, 0.01, func(): return ss.pad_right_deadzone, func(val: float): ss.pad_right_deadzone = val))
	_pad_sync_fns.append(_pad_slider(v, "Outer Deadzone (full-tilt point): %.2f", 0.7, 1.0, 0.01, func(): return ss.pad_outer_deadzone, func(val: float): ss.pad_outer_deadzone = val))
	_pad_sync_fns.append(_pad_slider(v, "Trigger Activation Threshold: %.2f", 0.05, 0.9, 0.05, func(): return ss.pad_trigger_threshold, func(val: float): ss.pad_trigger_threshold = val))
	_pad_sync_fns.append(_pad_check(v, "Flip Bumpers & Triggers (Aim/Attack on LB/RB)", func(): return ss.pad_flip_bumpers_triggers, func(on: bool):
		ss.pad_flip_bumpers_triggers = on
		_refresh_pad_rebind_labels()
	))

	# Toggle vs hold
	var mode_row := HBoxContainer.new()
	_pad_sync_fns.append(_pad_option(mode_row, "Sprint: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_sprint_mode, func(val: String): ss.pad_sprint_mode = val))
	_pad_sync_fns.append(_pad_option(mode_row, "Crouch: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_crouch_mode, func(val: String): ss.pad_crouch_mode = val))
	_pad_sync_fns.append(_pad_option(mode_row, "Aim: ", ControllerConfig.INPUT_MODES, func(): return ss.pad_aim_mode, func(val: String): ss.pad_aim_mode = val))
	v.add_child(mode_row)

	# Vibration
	var vib_row := HBoxContainer.new()
	_pad_sync_fns.append(_pad_check(vib_row, "Vibration / Rumble", func(): return ss.pad_vibration_enabled, func(on: bool): ss.pad_vibration_enabled = on))
	var test_vib := Button.new()
	test_vib.text = "Test Vibration"
	test_vib.pressed.connect(func():
		if player:
			player.pad_rumble(0.6, 0.8, 0.35)
	)
	vib_row.add_child(test_vib)
	v.add_child(vib_row)
	_pad_sync_fns.append(_pad_slider(v, "Vibration Intensity: %.0f%%", 0.0, 100.0, 5.0, func(): return ss.pad_vibration_strength * 100.0, func(val: float): ss.pad_vibration_strength = val / 100.0))

	# Per-action remapping
	var rb_title := Label.new()
	rb_title.text = "BUTTON MAPPING — select an action, then press the new button (duplicates swap automatically). Options/Start & Share/Back stay reserved for menus."
	rb_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(rb_title)
	var grid := GridContainer.new()
	grid.columns = 2
	_pad_rebind_buttons.clear()
	for action in ControllerConfig.ACTIONS:
		var name_lbl := Label.new()
		name_lbl.text = String(ControllerConfig.ACTION_LABELS.get(action, action))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_lbl)
		var bind_btn := Button.new()
		bind_btn.custom_minimum_size = Vector2(220, 0)
		var act := String(action)
		bind_btn.pressed.connect(func():
			_pad_rebind_action = act
			_refresh_pad_rebind_labels()
		)
		grid.add_child(bind_btn)
		_pad_rebind_buttons[act] = bind_btn
	v.add_child(grid)
	var trig_lbl := Label.new()
	trig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(trig_lbl)
	_pad_sync_fns.append(func():
		var tn := ControllerConfig.trigger_names(ss.get_prompt_style())
		if ss.pad_flip_bumpers_triggers:
			trig_lbl.text = "Aim (ADS) = Left Bumper | Attack / Shoot / Grapple = Right Bumper | %s / %s run the bumper actions above." % [tn[0], tn[1]]
		else:
			trig_lbl.text = "Aim (ADS) = %s | Attack / Shoot / Grapple = %s | Move = Left Stick | Camera = Right Stick (swapped with Southpaw)." % [tn[0], tn[1]]
	)

	var reset_row := HBoxContainer.new()
	var reset_btn := Button.new()
	reset_btn.text = "Reset Controller to Defaults"
	reset_btn.pressed.connect(func():
		ss.reset_controller_defaults()
		_pad_rebind_action = ""
		_apply_settings_now()
		push_log("Controller settings reset to defaults.")
	)
	reset_row.add_child(reset_btn)
	_pad_status_lbl = Label.new()
	reset_row.add_child(_pad_status_lbl)
	v.add_child(reset_row)

	var sync_all := func():
		for f in _pad_sync_fns:
			f.call()
		_refresh_pad_rebind_labels()
		var pads := Input.get_connected_joypads()
		_pad_status_lbl.text = ("  Connected: %s (%s prompts)" % [Input.get_joy_name(pads[0]), ss.get_prompt_style()]) if not pads.is_empty() else "  No controller detected — plug one in any time."
	ss.settings_changed.connect(sync_all)
	sync_all.call()

## Captures the next controller button while a rebind is pending (before gameplay sees it).
func _input(event: InputEvent) -> void:
	if _pad_rebind_action == "" or settings_system == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_pad_rebind_action = ""
		elif event.keycode == KEY_BACKSPACE or event.keycode == KEY_DELETE:
			settings_system.rebind_pad_action(_pad_rebind_action, ControllerConfig.UNBOUND)
			_pad_rebind_action = ""
			_apply_settings_now()
		_refresh_pad_rebind_labels()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		var btn := int(event.button_index)
		if btn == int(JOY_BUTTON_BACK) or btn == int(JOY_BUTTON_START) or btn == int(JOY_BUTTON_GUIDE):
			_pad_rebind_action = ""
		else:
			var act := _pad_rebind_action
			settings_system.rebind_pad_action(act, btn)
			_pad_rebind_action = ""
			_apply_settings_now()
			push_log("Bound %s to %s." % [String(ControllerConfig.ACTION_LABELS.get(act, act)), _pad_button_label(btn)])
		_refresh_pad_rebind_labels()
		get_viewport().set_input_as_handled()

func _build_command_console() -> void:
	command_panel = PanelContainer.new()
	command_panel.visible = false
	command_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	command_panel.offset_left = 18
	command_panel.offset_right = -18
	command_panel.offset_bottom = -248
	command_panel.offset_top = -362

	var v := VBoxContainer.new()
	command_output_label = Label.new()
	command_output_label.text = "Command Console [/] — Type /help for all player commands, Enter to run, Esc to close."
	command_output_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(command_output_label)

	command_input = LineEdit.new()
	command_input.placeholder_text = "/gamemode creative | /pathway random | /summon Ash_Wyvern 80 | /tpbiome tundra | /help"
	command_input.text_submitted.connect(func(txt: String):
		if command_system:
			var out := command_system.execute_command(txt)
			if not out.is_empty():
				command_output_label.text = out
				push_log(out)
		command_input.text = ""
	)
	v.add_child(command_input)

	command_panel.add_child(v)
	add_child(command_panel)

func _update_responsive_panel_bounds() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = vp.get_visible_rect().size
	if vp_sz.x < 100.0 or vp_sz.y < 100.0:
		return
	if skill_tree_panel != null:
		var half_w: float = minf(580.0, maxf(380.0, (vp_sz.x - 40.0) * 0.5))
		var half_h: float = minf(320.0, maxf(240.0, (vp_sz.y - 40.0) * 0.5))
		skill_tree_panel.offset_left = -half_w
		skill_tree_panel.offset_right = half_w
		skill_tree_panel.offset_top = -half_h
		skill_tree_panel.offset_bottom = half_h
	if settings_panel != null:
		var s_hw: float = minf(440.0, maxf(340.0, (vp_sz.x - 40.0) * 0.5))
		var s_hh: float = minf(305.0, maxf(230.0, (vp_sz.y - 40.0) * 0.5))
		settings_panel.offset_left = -s_hw
		settings_panel.offset_right = s_hw
		settings_panel.offset_top = -s_hh
		settings_panel.offset_bottom = s_hh
	var modal_specs: Array[Array] = [
		[stats_panel, 280.0, 290.0],
		[forge_panel, 260.0, 220.0],
		[cauldron_panel, 270.0, 190.0],
		[merchant_panel, 295.0, 245.0],
		[map_panel, 310.0, 270.0],
		[journal_panel, 360.0, 275.0]
	]
	for spec: Array in modal_specs:
		var p: PanelContainer = spec[0] as PanelContainer
		if p != null:
			var hw: float = minf(float(spec[1]), maxf(180.0, (vp_sz.x - 32.0) * 0.5))
			var hh: float = minf(float(spec[2]), maxf(160.0, (vp_sz.y - 32.0) * 0.5))
			p.offset_left = -hw
			p.offset_right = hw
			p.offset_top = -hh
			p.offset_bottom = hh

func _build_skill_tree_panel() -> void:
	skill_tree_panel = PanelContainer.new()
	skill_tree_panel.visible = false
	skill_tree_panel.set_anchors_preset(Control.PRESET_CENTER)
	skill_tree_panel.offset_left = -580
	skill_tree_panel.offset_right = 580
	skill_tree_panel.offset_top = -320
	skill_tree_panel.offset_bottom = 320

	skill_constellation = SkillTreeConstellationScript.new()
	skill_constellation.setup(skill_tree, progression, settings_system)
	skill_constellation.close_requested.connect(_close_all_panels)
	skill_constellation.status_message.connect(push_log)
	skill_tree_panel.add_child(skill_constellation)
	add_child(skill_tree_panel)

func _rebuild_skill_tree_ui() -> void:
	if skill_constellation == null:
		return
	skill_constellation.set_creative_mode(player != null and player.creative_mode)
	skill_constellation.refresh()
