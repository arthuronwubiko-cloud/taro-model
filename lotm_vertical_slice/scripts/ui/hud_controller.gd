class_name HUDController
extends CanvasLayer

const CoreLoopHUDScript := preload("res://scripts/ui/core_loop_hud.gd")
const Item3DViewportCardScript := preload("res://scripts/ui/item_3d_viewport_card.gd")

## Playable HUD, Starter Character Creation Menu, Blox Fruits Hotbar & [E] Station Modals:
## - Starter Menu (on launch): Tribal/Cultural Identity, Name, Line of Work, Weighted Race Roll -> Enter World
## - Blox Fruits 4-Slot Hotbar: [1] Combat, [2] Weapon, [3] Grappling Hook, [4] Arcane Path + [Z/X/C/V] Skill Bar
## - Proximity [E] Interact Prompt + dedicated Forge, Ritual Cauldron, and Merchant Shop modals
## - [Tab] Stats & Owned Gear Switcher | [M] JourneyMap, Online Cross-Play & ZSTD Save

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
var save_manager: SaveManager # Assigned by main.gd after setup()
var core_loop: CoreLoopSystem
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
var hotbar_label: Label
var skillbar_label: Label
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
var skill_tree_header_label: Label
var skill_tree_vbox: VBoxContainer
var active_skill_branch: String = "combat"
var event_lines: Array[String] = []
var mobile_overlay: Control
var _map_refresh_accum: float = 0.0
var _perf_refresh_accum: float = 0.0
var _sync_settings_ui: Callable = Callable()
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

# Start menu controls (Hogwarts Legacy-style live 3D face + dynamic equipment)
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
	skill_sys: SkillTreeSystem = null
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
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()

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
			if map_panel and map_panel.visible:
				_rebuild_waygate_buttons()
		)
		teleport_system.teleport_flash_requested.connect(_play_teleport_flash)

	if story_system:
		story_system.achievement_unlocked.connect(func(t: String, d: String):
			push_log("★ ACHIEVEMENT UNLOCKED: %s — %s" % [t, d])
		)
		story_system.mission_completed.connect(func(cat: String, t: String, rew: String):
			push_log("✓ %s COMPLETE: %s (%s)" % [cat, t, rew])
		)

	if dialogue_system:
		dialogue_system.typewriter_updated.connect(func(speaker: String, vis_text: String, is_cs: bool):
			if subtitle_panel and subtitle_label:
				var subs_on := settings_system == null or settings_system.subtitles_enabled
				subtitle_panel.visible = subs_on
				if subs_on:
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
			_rebuild_session_roster_ui()
		)
		crossplay.roster_changed.connect(_rebuild_session_roster_ui)

	if combat:
		combat.combat_event.connect(push_log)
	if player:
		player.status_message.connect(push_log)
		player.interact_station_requested.connect(open_station)
		player.controller_menu_requested.connect(_on_controller_menu)
		player.set_ui_blocking(true)
	# NOTE: progression.leveled_up is handled once in main.gd (avoids duplicate log lines).

	push_log("Customize your hero on the left — press ENTER WORLD! ([Esc] Menu/Settings | [/] Cmds)")
	if dialogue_system and not dialogue_system.voice_hint.is_empty():
		push_log(dialogue_system.voice_hint)

func attach_core_loop(core_loop: CoreLoopSystem) -> void:
	self.core_loop = core_loop
	var loop_hud := CoreLoopHUDScript.new()
	loop_hud.name = "CoreLoopHUD"
	loop_hud.setup(core_loop)
	add_child(loop_hud)

func _create_asset_card(parent: Control, asset_id: String, size: Vector2 = Vector2(192.0, 192.0)) -> Item3DViewportCard:
	var card := Item3DViewportCardScript.new()
	card.custom_minimum_size = size
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.set_optimizer(optimizer)
	card.set_asset(asset_id)
	parent.add_child(card)
	return card

func _on_controller_menu(menu_name: String) -> void:
	if not game_started:
		if menu_name == "close" and settings_panel and settings_panel.visible:
			_close_all_panels()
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
				if skill_tree_panel and skill_tree_panel.visible:
					_rebuild_skill_tree_ui()
			KEY_SLASH:
				_toggle_panel(command_panel)
				if command_panel.visible and command_input:
					command_input.text = "/"
					command_input.grab_focus()
					command_input.caret_column = 1
			KEY_ESCAPE:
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
	if player:
		player.set_ui_blocking(opening)
	if opening:
		_refresh_modal_labels()
		if target != command_panel:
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
	for k in _settings_tab_buttons.keys():
		var btn := _settings_tab_buttons[k] as Button
		if btn != null:
			var base := String(tab_titles.get(k, String(k).capitalize()))
			btn.text = ("▶ " + base) if String(k) == target_id else base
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
		_opened_settings_from_title = false
		if player:
			player.set_ui_blocking(true)
	elif player and game_started:
		player.set_ui_blocking(false)

func _process(delta: float) -> void:
	if player == null or progression == null or combat == null:
		return
	if game_started and dialogue_system:
		dialogue_system.tick_ambient_whispers(delta, player.current_region, player.ui_blocking_input)

	var yaw_deg := fposmod(-rad_to_deg(player.rotation.y), 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var cardinal := String(dirs[int(round(yaw_deg / 45.0)) % 8])
	var time_str := world.get_time_string() if world else "12:00"
	var shrine_hint := ""
	if world and progression.pathway == "Unawakened Mortal":
		shrine_hint = "  |  " + world.get_nearest_shrine_hint(player.global_position)
	var mode_tag := "  |  [CREATIVE%s]" % (" · FLYING" if player.is_flying else "") if player.creative_mode else ""
	var build_tag := ("  |  [BUILD: %s]" % PlayerController.BUILD_TOOLS[player.build_tool_index].to_upper()) if player.build_mode_active else ""
	compass_label.text = "[ %s %03d° ]  |  %s  |  %s  |  FPS: %d%s%s%s" % [
		cardinal, int(yaw_deg), player.current_region, time_str, Engine.get_frames_per_second(), mode_tag, build_tag, shrine_hint
	]

	if world != null and minimap_tex_rect != null and minimap_image != null:
		var cur_c := world.world_to_chunk(player.global_position)
		if _minimap_dirty or cur_c != _last_minimap_chunk or absf(wrapf(yaw_deg - _last_minimap_yaw, -180.0, 180.0)) > 15.0:
			_last_minimap_chunk = cur_c
			_last_minimap_yaw = yaw_deg
			_minimap_dirty = false
			_refresh_minimap_texture()

	var seq_text := "Unawakened" if progression.sequence_rank >= 10 else "Seq %d" % progression.sequence_rank
	var lock_tag := (" | LOCKED: %s" % player.locked_target.tier) if is_instance_valid(player.locked_target) else ""
	var combo_tag := (" | COMBO %d/3" % player.combo_step) if player.combo_step > 0 else ""
	var aura_line := "Aura: Unlearned (Find Tutors)"
	if player.aura_haki:
		var ap: Array[String] = []
		if player.aura_haki.armament_unlocked:
			ap.append("Arm Stg %d [%s]" % [player.aura_haki.armament_stage, "ON" if player.aura_haki.armament_active else "OFF"])
		if player.aura_haki.observation_unlocked:
			ap.append("Obs %d/%d [%s]" % [player.aura_haki.observation_dodges, player.aura_haki.get_max_observation_dodges(), "ON" if player.aura_haki.observation_active else "OFF"])
		if not ap.is_empty():
			aura_line = "Aura: " + " · ".join(ap)
	var q_line := story_system.get_active_quest_hud_line() if story_system else ""
	var tail_line := "%s  |  %s" % [aura_line, q_line] if not q_line.is_empty() else aura_line
	if hp_bar:
		hp_bar.max_value = maxf(1.0, progression.max_hp)
		hp_bar.value = progression.hp
	if hp_bar_label:
		hp_bar_label.text = "HP  %.0f / %.0f" % [progression.hp, progression.max_hp]
	if stam_bar:
		stam_bar.max_value = maxf(1.0, progression.max_stamina)
		stam_bar.value = progression.stamina
	if stam_bar_label:
		stam_bar_label.text = "STM  %.0f / %.0f" % [progression.stamina, progression.max_stamina]
	if spirit_bar:
		spirit_bar.max_value = maxf(1.0, progression.max_spirituality)
		spirit_bar.value = progression.spirituality
	if spirit_bar_label:
		spirit_bar_label.text = "SPR  %.0f / %.0f" % [progression.spirituality, progression.max_spirituality]
	if crosshair_root:
		var target_scale := 0.68 if combat.is_aiming_ads else 1.0
		crosshair_root.scale = crosshair_root.scale.lerp(Vector2(target_scale, target_scale), delta * 14.0)
	status_label.text = "%s · %s (%s)%s%s\n%s (%s) | Lvl %d | %dg | Gems %d | Pts %d\nFood %.0f%% · Water %.0f%% | %s" % [
		progression.character_name, progression.race_name, progression.culture, lock_tag, combo_tag,
		progression.pathway, seq_text, progression.level, progression.gold_pounds, progression.race_gems, progression.unspent_stat_points,
		combat.hunger, combat.hydration, tail_line
	]

	# Blox Fruits 4-slot Hotbar
	var slot_strs: Array[String] = []
	for s in range(1, 5):
		var sname := combat.get_slot_display_name(s, progression)
		if s == combat.active_slot:
			slot_strs.append(">> [%d] %s <<" % [s, sname])
		else:
			slot_strs.append("[%d] %s" % [s, sname])
	hotbar_label.text = "   |   ".join(slot_strs)

	var target := player.locked_target
	if is_instance_valid(target):
		target_panel.visible = game_started and not player.ui_blocking_input
		var target_title := "%s Lvl %d" % [target.species_name.replace("_", " "), target.wild_level]
		if target.tier == "Boss" or target.temperament == "Alpha":
			target_title = "[BOSS] " + target_title
		target_name_label.text = target_title
		target_health_bar.max_value = target.max_hp
		target_health_bar.value = maxf(0.0, target.hp)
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

	# Blox Fruits Skill Bar (Z / X / C / V / F)
	var z_cd := "READY" if float(combat.skill_cooldowns["Z"]) <= 0.0 else "%.1fs" % combat.skill_cooldowns["Z"]
	var x_cd := "READY" if float(combat.skill_cooldowns["X"]) <= 0.0 else "%.1fs" % combat.skill_cooldowns["X"]
	var c_cd := "READY" if float(combat.skill_cooldowns["C"]) <= 0.0 else "%.1fs" % combat.skill_cooldowns["C"]
	var v_cd := ("READY" if racial.cooldown_remaining <= 0.0 else "%.1fs" % racial.cooldown_remaining) if racial else "--"
	var f_cd := "READY" if combat.parry_cooldown_timer <= 0.0 else "%.1fs" % combat.parry_cooldown_timer
	skillbar_label.text = "[Z] Skill 1: %s   |   [X] Skill 2: %s   |   [C] Skill 3: %s   |   [V] Bloodline: %s   |   [F] Parry: %s" % [
		z_cd, x_cd, c_cd, v_cd, f_cd
	]

	# Proximity [E] Interact prompt
	if game_started and not player.ui_blocking_input:
		var near := player.get_nearby_interactable()
		if not near.is_empty():
			interact_prompt_label.visible = true
			interact_prompt_label.text = "Press [E] to %s" % near["label"]
		else:
			interact_prompt_label.visible = false
	else:
		interact_prompt_label.visible = false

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

func _make_vital_bar(fill_col: Color, bg_col: Color) -> Array:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, 18)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bar := ProgressBar.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.show_percentage = false
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg_col
	sb_bg.set_corner_radius_all(3)
	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = fill_col
	sb_fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fg)
	wrap.add_child(bar)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	wrap.add_child(lbl)
	return [wrap, bar, lbl]

func _build_hud() -> void:
	# Top-Left Compact [Esc] Pause / Settings Button
	esc_menu_btn = Button.new()
	esc_menu_btn.text = "[Esc] Menu / Settings"
	esc_menu_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	esc_menu_btn.offset_left = 12
	esc_menu_btn.offset_right = 166
	esc_menu_btn.offset_top = 10
	esc_menu_btn.offset_bottom = 44
	esc_menu_btn.visible = false
	esc_menu_btn.pressed.connect(func():
		open_settings_page("general")
	)
	add_child(esc_menu_btn)

	# Top-Left Roblox-style Performance Stats Overlay (toggled in Escape Settings)
	perf_stats_panel = PanelContainer.new()
	perf_stats_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	perf_stats_panel.offset_left = 12
	perf_stats_panel.offset_right = 560
	perf_stats_panel.offset_top = 50
	perf_stats_panel.offset_bottom = 86
	perf_stats_panel.visible = false
	perf_stats_label = Label.new()
	perf_stats_label.text = "PERF: -- FPS"
	perf_stats_panel.add_child(perf_stats_label)
	add_child(perf_stats_panel)

	# Top Compass Bar
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 180
	top_panel.offset_right = -180
	top_panel.offset_top = 10
	top_panel.offset_bottom = 44
	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_size_override("font_size", 13)
	top_panel.add_child(compass_label)
	add_child(top_panel)

	target_panel = PanelContainer.new()
	target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	target_panel.offset_left = -260
	target_panel.offset_right = 260
	target_panel.offset_top = 54
	target_panel.offset_bottom = 124
	target_panel.visible = false
	var target_v := VBoxContainer.new()
	target_name_label = Label.new()
	target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_v.add_child(target_name_label)
	target_health_bar = ProgressBar.new()
	target_health_bar.custom_minimum_size = Vector2(0, 18)
	target_health_bar.show_percentage = true
	target_v.add_child(target_health_bar)
	target_status_label = Label.new()
	target_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_v.add_child(target_status_label)
	target_panel.add_child(target_v)
	add_child(target_panel)

	# Top-Right Compact Live JourneyMap Minimap (Fog-of-War)
	minimap_panel = PanelContainer.new()
	minimap_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap_panel.offset_left = -164
	minimap_panel.offset_right = -12
	minimap_panel.offset_top = 52
	minimap_panel.offset_bottom = 220
	var mm_v := VBoxContainer.new()
	minimap_image = Image.create(45, 45, false, Image.FORMAT_RGB8)
	minimap_image.fill(Color(0.08, 0.10, 0.14))
	minimap_texture = ImageTexture.create_from_image(minimap_image)
	minimap_tex_rect = TextureRect.new()
	minimap_tex_rect.texture = minimap_texture
	minimap_tex_rect.custom_minimum_size = Vector2(136, 136)
	minimap_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	minimap_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mm_v.add_child(minimap_tex_rect)
	minimap_footer_label = Label.new()
	minimap_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_footer_label.text = "[0, 0]"
	mm_v.add_child(minimap_footer_label)
	minimap_panel.add_child(mm_v)
	add_child(minimap_panel)

	# Dynamic 4-tick Center Crosshair Reticle
	crosshair_root = Control.new()
	crosshair_root.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = Color(0.96, 0.88, 0.65, 0.92)
	dot.position = Vector2(-1, -1)
	dot.size = Vector2(2, 2)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_root.add_child(dot)
	for tick_rect in [
		Rect2(-1, -10, 2, 5), Rect2(-1, 5, 2, 5),
		Rect2(-10, -1, 5, 2), Rect2(5, -1, 5, 2)
	]:
		var tr := ColorRect.new()
		tr.color = Color(0.96, 0.88, 0.65, 0.78)
		tr.position = tick_rect.position
		tr.size = tick_rect.size
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair_root.add_child(tr)
	add_child(crosshair_root)

	# Proximity [E] Interact Prompt (cleanly above hotbar)
	interact_prompt_label = Label.new()
	interact_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_prompt_label.offset_left = -220
	interact_prompt_label.offset_right = 220
	interact_prompt_label.offset_bottom = -104
	interact_prompt_label.offset_top = -132
	interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45))
	interact_prompt_label.visible = false
	add_child(interact_prompt_label)

	# Bottom-Center Skill Bar + 4-Slot Hotbar (540px wide, clear gap from BL/BR at 1280px)
	var hb_panel := PanelContainer.new()
	hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb_panel.offset_left = -270
	hb_panel.offset_right = 270
	hb_panel.offset_bottom = -14
	hb_panel.offset_top = -94
	var hb_v := VBoxContainer.new()
	skillbar_label = Label.new()
	skillbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skillbar_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	skillbar_label.add_theme_font_size_override("font_size", 12)
	hb_v.add_child(skillbar_label)
	hb_v.add_child(HSeparator.new())
	hotbar_label = Label.new()
	hotbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hotbar_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	hotbar_label.add_theme_font_size_override("font_size", 12)
	hb_v.add_child(hotbar_label)
	hb_panel.add_child(hb_v)
	add_child(hb_panel)

	# Bottom-Left Player Status + Vital ProgressBars
	var bl := PanelContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 12
	bl.offset_bottom = -14
	bl.offset_top = -234
	bl.offset_right = 356
	var bl_v := VBoxContainer.new()
	bl_v.add_theme_constant_override("separation", 4)
	var hp_pack := _make_vital_bar(Color(0.78, 0.22, 0.24), Color(0.18, 0.08, 0.09))
	hp_bar = hp_pack[1]
	hp_bar_label = hp_pack[2]
	bl_v.add_child(hp_pack[0])
	var stm_pack := _make_vital_bar(Color(0.24, 0.72, 0.42), Color(0.08, 0.16, 0.11))
	stam_bar = stm_pack[1]
	stam_bar_label = stm_pack[2]
	bl_v.add_child(stm_pack[0])
	var spr_pack := _make_vital_bar(Color(0.32, 0.56, 0.90), Color(0.08, 0.12, 0.20))
	spirit_bar = spr_pack[1]
	spirit_bar_label = spr_pack[2]
	bl_v.add_child(spr_pack[0])
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.add_theme_font_size_override("font_size", 12)
	bl_v.add_child(status_label)
	bl.add_child(bl_v)
	add_child(bl)

	# Bottom-Right Event Log + Keybinds (clear gap from HB panel at 1280px)
	var br := PanelContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_right = -12
	br.offset_bottom = -14
	br.offset_left = -356
	br.offset_top = -234
	var vbox := VBoxContainer.new()
	controls_legend_label = Label.new()
	controls_legend_label.text = "1-4/Wheel: Hotbar | LMB: Use/Place | RMB: Aim/Glide | Q: Dodge | Alt: Shift-Lock\nZ/X/C: Skills | V: Bloodline | F: Parry | E: Interact/Mine | B: Build ([/])\nJ: Journal | M: Map | N: Skills | H/K: Aura | Esc/O: Settings | /: Cmds"
	controls_legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	controls_legend_label.add_theme_font_size_override("font_size", 11)
	vbox.add_child(controls_legend_label)
	vbox.add_child(HSeparator.new())
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	log_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(log_label)
	br.add_child(vbox)
	add_child(br)

func _build_subtitle_bar() -> void:
	# Bottom-center typewriter subtitle bar above the hotbar for voiced NPCs & cutscenes
	subtitle_panel = PanelContainer.new()
	subtitle_panel.visible = false
	subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_panel.offset_left = -460
	subtitle_panel.offset_right = 460
	subtitle_panel.offset_bottom = -146
	subtitle_panel.offset_top = -238
	subtitle_label = Label.new()
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_panel.add_child(subtitle_label)
	add_child(subtitle_panel)

func _apply_high_contrast_theme() -> void:
	# WCAG 2.1 AA high-contrast dark slate theme with visible gold focus rings & disabled readability
	ui_theme = Theme.new()
	ui_theme.default_font_size = 14
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.10, 0.92)
	sb.border_color = Color(0.76, 0.62, 0.28, 0.68)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	ui_theme.set_stylebox("panel", "PanelContainer", sb)

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.14, 0.16, 0.22, 0.96)
	btn_norm.border_color = Color(0.55, 0.46, 0.24, 0.80)
	btn_norm.set_border_width_all(1)
	btn_norm.set_corner_radius_all(4)
	btn_norm.set_content_margin_all(6)

	var btn_hover: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.22, 0.26, 0.34, 0.98)
	btn_hover.border_color = Color(0.90, 0.75, 0.35, 0.95)

	var btn_pressed: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.30, 0.24, 0.12, 0.98)
	btn_pressed.border_color = Color(1.0, 0.84, 0.35, 1.0)

	var btn_dis: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_dis.bg_color = Color(0.09, 0.10, 0.13, 0.72)
	btn_dis.border_color = Color(0.32, 0.34, 0.38, 0.55)

	var btn_focus: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_focus.bg_color = Color(0.20, 0.24, 0.32, 0.98)
	btn_focus.border_color = Color(0.98, 0.82, 0.30, 0.98)
	btn_focus.set_border_width_all(2)

	ui_theme.set_stylebox("normal", "Button", btn_norm)
	ui_theme.set_stylebox("hover", "Button", btn_hover)
	ui_theme.set_stylebox("pressed", "Button", btn_pressed)
	ui_theme.set_stylebox("disabled", "Button", btn_dis)
	ui_theme.set_stylebox("focus", "Button", btn_focus)
	ui_theme.set_color("font_disabled_color", "Button", Color(0.62, 0.64, 0.68))

	for child in get_children():
		if child is Control:
			(child as Control).theme = ui_theme

func _build_starter_menu() -> void:
	# Docked on the left so the right half shows the live 3D rotatable character preview
	start_panel = PanelContainer.new()
	start_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	start_panel.offset_left = 18
	start_panel.offset_right = 560
	start_panel.offset_top = 52
	start_panel.offset_bottom = -18

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var logo_rect := TextureRect.new()
	var logo_tex := load("res://assets/legends_of_taros_logo.jpg") as Texture2D
	if logo_tex:
		logo_rect.texture = logo_tex
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.custom_minimum_size = Vector2(0, 128)
		v.add_child(logo_rect)

		start_asset_card = _create_asset_card(v, "att_01", Vector2(192.0, 192.0))

	var title := Label.new()
	title.text = "LEGENDS OF THE TAROS: THE DAY HAS COME — CHARACTER CREATOR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(HSeparator.new())

	# Live 3D Rotation Slider
	var rot_lbl := Label.new()
	rot_lbl.text = "Rotate 3D Character Preview:"
	v.add_child(rot_lbl)
	start_rotate_slider = HSlider.new()
	start_rotate_slider.min_value = -180.0
	start_rotate_slider.max_value = 180.0
	start_rotate_slider.value = 0.0
	start_rotate_slider.value_changed.connect(func(val: float):
		if player: player.set_preview_rotation(val)
	)
	v.add_child(start_rotate_slider)

	# 1. Tribal / Cultural Identity
	var clbl := Label.new()
	clbl.text = "1. Tribal / Cultural Identity & Name:"
	v.add_child(clbl)
	start_culture_opt = OptionButton.new()
	for c in GameCatalog.CULTURAL_NAME_POOLS.keys():
		start_culture_opt.add_item(String(c))
	start_culture_opt.item_selected.connect(func(_idx: int):
		_refresh_starter_culture()
		_apply_live_preview()
	)
	v.add_child(start_culture_opt)

	start_attire_label = Label.new()
	v.add_child(start_attire_label)

	var name_row := HBoxContainer.new()
	start_name_edit = LineEdit.new()
	start_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(start_name_edit)
	var rand_name_btn := Button.new()
	rand_name_btn.text = "Random Name"
	rand_name_btn.pressed.connect(_refresh_starter_culture)
	name_row.add_child(rand_name_btn)
	v.add_child(name_row)

	# 2. Hogwarts Legacy-Style Dynamic Face, Facial Features/Piercings, Eyes & Skin Tone
	var flbl := Label.new()
	flbl.text = "2. Face (14) · Piercings/Features (10) · Eyes (14) · Skin (14):"
	v.add_child(flbl)
	var face_row := HBoxContainer.new()
	start_face_opt = OptionButton.new()
	start_face_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_face_opt.clip_text = true
	for f in GameCatalog.HOGWARTS_FACE_PRESETS.keys():
		start_face_opt.add_item(String(f))
	start_face_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_face_opt)

	start_feature_opt = OptionButton.new()
	start_feature_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_feature_opt.clip_text = true
	for ff in GameCatalog.FACIAL_FEATURES_AND_PIERCINGS:
		start_feature_opt.add_item(ff)
	start_feature_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_feature_opt)

	start_eye_opt = OptionButton.new()
	start_eye_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_eye_opt.clip_text = true
	for e in GameCatalog.EYE_COLORS.keys():
		start_eye_opt.add_item(String(e))
	start_eye_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_eye_opt)
	v.add_child(face_row)

	var skin_hair_row := HBoxContainer.new()
	start_skin_opt = OptionButton.new()
	start_skin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_skin_opt.clip_text = true
	for s in GameCatalog.ARK_ANIME_SKIN_TONES.keys():
		start_skin_opt.add_item(String(s))
	start_skin_opt.item_selected.connect(func(_i): _apply_live_preview())
	skin_hair_row.add_child(start_skin_opt)

	start_hair_style_opt = OptionButton.new()
	start_hair_style_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_hair_style_opt.clip_text = true
	for hs in GameCatalog.HAIR_STYLES:
		start_hair_style_opt.add_item(hs)
	start_hair_style_opt.item_selected.connect(func(_i): _apply_live_preview())
	skin_hair_row.add_child(start_hair_style_opt)

	start_hair_opt = OptionButton.new()
	start_hair_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_hair_opt.clip_text = true
	for h in GameCatalog.ARK_ANIME_HAIR_COLORS.keys():
		start_hair_opt.add_item(String(h))
	start_hair_opt.item_selected.connect(func(_i): _apply_live_preview())
	skin_hair_row.add_child(start_hair_opt)
	v.add_child(skin_hair_row)

	# 3. Dynamic Starter Equipment & ARK/Anime Build (Live!)
	var elbl := Label.new()
	elbl.text = "3. Build (8) · Starter Outfit Color (10) · Headgear (8):"
	v.add_child(elbl)
	var equip_row := HBoxContainer.new()
	start_build_opt = OptionButton.new()
	start_build_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_build_opt.clip_text = true
	for b in GameCatalog.ARK_ANIME_BUILD_PRESETS.keys():
		start_build_opt.add_item(String(b))
	start_build_opt.item_selected.connect(func(_i): _apply_live_preview())
	equip_row.add_child(start_build_opt)

	start_palette_opt = OptionButton.new()
	start_palette_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_palette_opt.clip_text = true
	for p in GameCatalog.OUTFIT_PALETTES.keys():
		start_palette_opt.add_item(String(p))
	start_palette_opt.item_selected.connect(func(_i): _apply_live_preview())
	equip_row.add_child(start_palette_opt)

	start_headgear_opt = OptionButton.new()
	start_headgear_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_headgear_opt.clip_text = true
	for g in GameCatalog.STARTER_HEADGEAR:
		start_headgear_opt.add_item(g)
	start_headgear_opt.item_selected.connect(func(_i): _apply_live_preview())
	equip_row.add_child(start_headgear_opt)
	v.add_child(equip_row)

	# 4. Line of Work
	var jlbl := Label.new()
	jlbl.text = "4. Line of Work:"
	v.add_child(jlbl)
	start_job_opt = OptionButton.new()
	for j in GameCatalog.LINES_OF_WORK:
		start_job_opt.add_item(j)
	v.add_child(start_job_opt)

	# 5. Choose Bloodline Race (Shows ONLY Bloodline Lineage — NO abilities or stats revealed!)
	var rlbl := Label.new()
	rlbl.text = "5. Choose Bloodline Race (Rerolling later costs rare Race Gems):"
	v.add_child(rlbl)
	start_race_opt = OptionButton.new()
	for r in GameCatalog.RACE_WEIGHTS:
		start_race_opt.add_item(String(r["name"]))
	start_race_opt.item_selected.connect(func(_idx: int):
		_refresh_starter_race_lineage()
		if player:
			player.dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()
		_apply_live_preview()
	)
	v.add_child(start_race_opt)

	start_race_lineage_label = Label.new()
	start_race_lineage_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(start_race_lineage_label)

	var slbl := Label.new()
	slbl.text = "6. World Seed (Leave default or roll a fresh procedural world):"
	v.add_child(slbl)
	var seed_row := HBoxContainer.new()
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
	v.add_child(seed_row)

	v.add_child(HSeparator.new())
	var note := Label.new()
	note.text = "PS5 / Xbox / Any Controller works automatically! Spawn with NO Pathway — explore the map for Unknown Pathway Shrines [E / Square / X]."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(note)

	var enter_btn := Button.new()
	enter_btn.text = "ENTER WORLD"
	enter_btn.custom_minimum_size = Vector2(0, 44)
	enter_btn.pressed.connect(_confirm_starter_menu)
	v.add_child(enter_btn)

	var continue_btn := Button.new()
	continue_btn.text = "CONTINUE (Load Most Recent Save)"
	continue_btn.custom_minimum_size = Vector2(0, 38)
	continue_btn.pressed.connect(_continue_saved_game)
	v.add_child(continue_btn)

	var title_settings_btn := Button.new()
	title_settings_btn.text = "SETTINGS & ACCESSIBILITY [Esc]"
	title_settings_btn.custom_minimum_size = Vector2(0, 34)
	title_settings_btn.pressed.connect(func():
		open_settings_page("general")
	)
	v.add_child(title_settings_btn)

	scroll.add_child(v)
	start_panel.add_child(scroll)
	add_child(start_panel)

	_refresh_starter_culture()
	_refresh_starter_race_lineage()
	_apply_live_preview()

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
	player.apply_full_appearance({
		"state": {
			"face_key": face_key, "facial_feature": feat_key, "eye_key": eye_key,
			"skin_key": skin_key, "hair_style": hair_style, "hair_col_key": hair_key,
			"build_key": build_key, "palette_key": pal_key, "headgear": gear_key, "race": race_key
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
		push_log("No save file found — create a hero and press ENTER WORLD.")
		return
	if player and player.appearance_state.is_empty():
		_apply_live_preview()
	if not save_manager.load_game(""):
		return
	start_panel.visible = false
	game_started = true
	if combat:
		combat.survival_active = true
	if player:
		player.set_preview_mode(false)
		player.set_ui_blocking(false)
	if core_loop:
		core_loop.resume()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	push_log("Welcome back, %s! Press [J] Quest Journal or [Esc] Settings." % progression.character_name)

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
	if combat:
		combat.survival_active = true
	if player:
		player.set_preview_mode(false)
		player.set_ui_blocking(false)
	if core_loop:
		core_loop.start()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	push_log("Entered world (Seed %d) as %s (%s, %s). Press [Esc] Menu/Settings, [J] Journal, [B] Build/Mine!" % [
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
	if start_panel:
		start_panel.visible = true
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	_reset_footer_confirms()
	push_log("Returned to Title Screen (World auto-saved).")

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
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "STATS, GEAR & RACE GEMS [TAB / ESC]"
	v.add_child(title)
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

func _build_forge_panel() -> void:
	forge_panel = PanelContainer.new()
	forge_panel.visible = false
	forge_panel.set_anchors_preset(Control.PRESET_CENTER)
	forge_panel.offset_left = -260
	forge_panel.offset_right = 260
	forge_panel.offset_top = -170
	forge_panel.offset_bottom = 170

	var v := VBoxContainer.new()
	var title := Label.new()
	title.text = "REALISTIC FORGE (HEAT-SENSITIVE) [ESC to Close]"
	v.add_child(title)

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
	v.add_child(forge_heat_slider)

	var tlbl := Label.new()
	tlbl.text = "Hammer Timing (Ideal ~85%):"
	v.add_child(tlbl)
	forge_timing_slider = HSlider.new()
	forge_timing_slider.min_value = 0.0
	forge_timing_slider.max_value = 1.0
	forge_timing_slider.step = 0.01
	forge_timing_slider.value = 0.85
	v.add_child(forge_timing_slider)

	var forge_btn := Button.new()
	forge_btn.text = "Forge & Acquire Weapon (2 Iron Ingots)"
	forge_btn.pressed.connect(func():
		var forge_bonus := 0.20 * (skill_tree.get_racial_potency_mult() if skill_tree else 1.0) if (racial and racial.buff_remaining > 0.0 and racial.active_race == "IRONFORGE_DWARF") else 0.0
		var res := combat.realistic_forge_weapon(forge_weapon_opt.selected, forge_heat_slider.value, forge_timing_slider.value, forge_bonus)
		push_log(String(res.get("message", "")))
	)
	v.add_child(forge_btn)

	forge_panel.add_child(v)
	add_child(forge_panel)

func _build_cauldron_panel() -> void:
	cauldron_panel = PanelContainer.new()
	cauldron_panel.visible = false
	cauldron_panel.set_anchors_preset(Control.PRESET_CENTER)
	cauldron_panel.offset_left = -270
	cauldron_panel.offset_right = 270
	cauldron_panel.offset_top = -125
	cauldron_panel.offset_bottom = 125

	var v := VBoxContainer.new()
	var title := Label.new()
	title.text = "3-STAGE RITUAL CAULDRON — ADVANCE SEQUENCE [ESC to Close]"
	v.add_child(title)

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

	cauldron_panel.add_child(v)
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
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "MERCHANT AMARA'S SHOP — DYNAMIC RACE TRADE [ESC to Close]"
	v.add_child(title)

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
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = "WORLD MAP, JOURNEYMAP FOG-OF-WAR, ASTRAL TELEPORTATION & CROSS-PLAY [M / ESC]"
	v.add_child(title)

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
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = "STORY JOURNAL — MAIN MISSIONS, TINKERTOWN ACT II, SIDE QUESTS & ACHIEVEMENTS [J / ESC]"
	v.add_child(title)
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
	for c in waygate_list_vbox.get_children():
		c.queue_free()
	for g in teleport_system.waygates:
		var btn := Button.new()
		var unlocked := bool(g["unlocked"])
		btn.text = ("Warp -> %s" % g["name"]) if unlocked else ("[Undiscovered] %s" % g["name"])
		btn.disabled = not unlocked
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
		var idx := i
		abtn.pressed.connect(func():
			var res := teleport_system.fast_travel_to_personal_anchor(idx, player, world)
			push_log(String(res.get("message", "")))
			if bool(res.get("ok", false)):
				_close_all_panels()
		)
		waygate_list_vbox.add_child(abtn)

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
				var hook_index := combat.owned_hooks[combat.equipped_owned_hook_pos]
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

	var close_x := Button.new()
	close_x.text = "✕"
	close_x.custom_minimum_size = Vector2(36, 0)
	close_x.pressed.connect(_close_all_panels)
	hdr.add_child(close_x)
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
			if esc_menu_btn:
				esc_menu_btn.visible = game_started
			if minimap_panel:
				minimap_panel.visible = settings_system.show_minimap and game_started
			if crosshair_root:
				crosshair_root.visible = settings_system.show_crosshair and game_started
			if controls_legend_label:
				controls_legend_label.visible = settings_system.show_controls_legend
			if perf_stats_panel:
				perf_stats_panel.visible = settings_system.show_performance_stats and game_started
			if ui_theme != null:
				ui_theme.default_font_size = clampi(int(roundf(14.0 * settings_system.ui_scale)), 12, 20)
				ui_theme.set_color("font_color", "Label", Color.WHITE if settings_system.high_contrast_hud else Color(0.90, 0.90, 0.90))
			if subtitle_label:
				subtitle_label.add_theme_font_size_override("font_size", settings_system.caption_text_size)
			if room_code_label and crossplay != null and not crossplay.active_room_code.is_empty():
				var h_str := "[HIDDEN · STREAMER MODE]" if settings_system.streamer_privacy_mode else crossplay.active_room_code
				room_code_label.text = "Session: %s | Code: %s" % [crossplay.network_mode, h_str]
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
		var cap_pid := pid
		mute_btn.pressed.connect(func():
			crossplay.toggle_mute_peer(cap_pid)
		)
		row.add_child(mute_btn)

		var block_btn := Button.new()
		block_btn.text = "Unblock" if crossplay.is_peer_blocked(pid) else "Block"
		block_btn.pressed.connect(func():
			crossplay.toggle_block_peer(cap_pid)
		)
		row.add_child(block_btn)

		if is_host:
			var kick_btn := Button.new()
			kick_btn.text = "Kick"
			kick_btn.pressed.connect(func():
				if crossplay.kick_peer(cap_pid):
					push_log("Kicked %s from session." % pname)
			)
			row.add_child(kick_btn)
		_session_roster_vbox.add_child(row)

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

func _build_skill_tree_panel() -> void:
	skill_tree_panel = PanelContainer.new()
	skill_tree_panel.visible = false
	skill_tree_panel.set_anchors_preset(Control.PRESET_CENTER)
	skill_tree_panel.offset_left = -410
	skill_tree_panel.offset_right = 410
	skill_tree_panel.offset_top = -300
	skill_tree_panel.offset_bottom = 300

	var root_v := VBoxContainer.new()
	var title := Label.new()
	title.text = "SKILL TREE — 5 BRANCHING PILLARS · 45 NODES · KEYSTONES & RESPEC [N / ESC]"
	root_v.add_child(title)

	skill_tree_header_label = Label.new()
	root_v.add_child(skill_tree_header_label)

	# 5 Branch Tabs + Full Respec button
	var tab_row := HBoxContainer.new()
	for bkey: String in SkillTreeSystem.BRANCH_ORDER:
		var tb := Button.new()
		tb.text = bkey.capitalize()
		var bk: String = bkey
		tb.pressed.connect(func():
			active_skill_branch = bk
			_rebuild_skill_tree_ui()
		)
		tab_row.add_child(tb)
	var respec_btn := Button.new()
	respec_btn.text = "Full Respec (50g / Free Creative)"
	respec_btn.pressed.connect(func():
		if skill_tree:
			var free := player != null and player.creative_mode
			var res := skill_tree.respec_all(progression, free)
			push_log(String(res.get("message", "")))
			_rebuild_skill_tree_ui()
	)
	tab_row.add_child(respec_btn)
	root_v.add_child(tab_row)
	root_v.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skill_tree_vbox = VBoxContainer.new()
	skill_tree_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(skill_tree_vbox)
	root_v.add_child(scroll)

	skill_tree_panel.add_child(root_v)
	add_child(skill_tree_panel)

func _rebuild_skill_tree_ui() -> void:
	if skill_tree == null or skill_tree_vbox == null:
		return
	for c in skill_tree_vbox.get_children():
		c.queue_free()
	var free := player != null and player.creative_mode
	skill_tree_header_label.text = "%s  |  Skill Points: %d  |  Unlocked: %d / %d  |  Undo Leaf: %s" % [
		SkillTreeSystem.BRANCH_TITLES[active_skill_branch],
		skill_tree.skill_points, skill_tree.unlocked_nodes.size(), SkillTreeSystem.NODES.size(),
		"FREE (Creative)" if free else "15g"
	]

	var tier_labels := {
		1: "TIER 1 — ROOT ENTRY",
		2: "TIER 2 — BRANCHING FORK (Left / Right Specialization)",
		3: "TIER 3 — DEEP SUB-BRANCHES & SPECIAL ATTACKS",
		4: "TIER 4 — BUILD-DEFINING KEYSTONE CAPSTONES (Requires Both Sub-Branches)"
	}
	var branch_nodes := skill_tree.get_branch_nodes(active_skill_branch)
	for tier_num in [1, 2, 3, 4]:
		var tl := Label.new()
		tl.text = "── %s ──" % tier_labels[tier_num]
		skill_tree_vbox.add_child(tl)
		for nid: String in branch_nodes:
			var n: Dictionary = SkillTreeSystem.NODES[nid]
			if int(n["tier"]) != tier_num:
				continue
			var row := HBoxContainer.new()
			var req_names: Array[String] = []
			for r in n["requires"]:
				req_names.append(String(SkillTreeSystem.NODES[String(r)]["name"]))
			var req_str := ("Requires: " + " + ".join(req_names)) if not req_names.is_empty() else "Root Node"
			var is_on := skill_tree.has_skill(nid)
			var status := "[UNLOCKED]" if is_on else ("[AVAILABLE · %d SP]" % int(n["cost"]) if bool(skill_tree.can_unlock(nid)["ok"]) else "[LOCKED · %d SP]" % int(n["cost"]))
			var info := Label.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.autowrap_mode = TextServer.AUTOWRAP_WORD
			info.text = "%s %s (%s)\n   %s" % [status, n["name"], req_str, n["desc"]]
			row.add_child(info)

			var node_key: String = nid
			if is_on:
				var undo_btn := Button.new()
				undo_btn.text = "Undo (%s)" % ("Free" if free else "15g")
				undo_btn.disabled = not skill_tree.is_leaf_node(node_key)
				undo_btn.pressed.connect(func():
					var res := skill_tree.refund_leaf_node(node_key, progression, free)
					push_log(String(res.get("message", "")))
					_rebuild_skill_tree_ui()
				)
				row.add_child(undo_btn)
			else:
				var buy_btn := Button.new()
				buy_btn.text = "Unlock (%d SP)" % int(n["cost"])
				buy_btn.disabled = not bool(skill_tree.can_unlock(node_key)["ok"])
				buy_btn.pressed.connect(func():
					var res := skill_tree.unlock_node(node_key, progression)
					push_log(String(res.get("message", res.get("reason", ""))))
					_rebuild_skill_tree_ui()
				)
				row.add_child(buy_btn)
			skill_tree_vbox.add_child(row)
