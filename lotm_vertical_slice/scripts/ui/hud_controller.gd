class_name HUDController
extends CanvasLayer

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

var compass_label: Label
var status_label: Label
var log_label: Label
var interact_prompt_label: Label
var hotbar_label: Label
var skillbar_label: Label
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
var _sync_settings_ui: Callable = Callable()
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
				subtitle_panel.visible = true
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
				room_code_label.text = "Session: %s | Code: %s" % [mode, code]
		)

	if combat:
		combat.combat_event.connect(push_log)
	if player:
		player.status_message.connect(push_log)
		player.interact_station_requested.connect(open_station)
		player.controller_menu_requested.connect(_on_controller_menu)
		player.set_ui_blocking(true)
	# NOTE: progression.leveled_up is handled once in main.gd (avoids duplicate log lines).

	push_log("Customize your hero on the left — press ENTER WORLD! ([O] Settings | [/] Commands)")
	if dialogue_system and not dialogue_system.voice_hint.is_empty():
		push_log(dialogue_system.voice_hint)

func _on_controller_menu(menu_name: String) -> void:
	if not game_started:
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
	event_lines.append(msg)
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
				_toggle_panel(settings_panel)
				if story_system: story_system.unlock_achievement("tinkerer_settings")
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
				_close_all_panels()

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
	var opening := not target.visible
	_close_all_panels()
	target.visible = opening
	if player:
		player.set_ui_blocking(opening)
	if opening:
		_refresh_modal_labels()
		if target != command_panel:
			_focus_first_control(target)

func _close_all_panels() -> void:
	for p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel]:
		if p:
			p.visible = false
	if player and game_started:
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
	status_label.text = "%s (%s | %s)%s%s\nPathway: %s (%s) | Job: %s | Lvl %d | Gold: %dg | Gems: %d\nHP: %.0f/%.0f | Stamina: %.0f/%.0f | Spirit: %.0f/%.0f\nHunger: %.0f%% | Hydration: %.0f%% | Unspent Pts: %d | [L/MMB] Lock\n%s" % [
		progression.character_name, progression.culture, progression.race_name, lock_tag, combo_tag,
		progression.pathway, seq_text, progression.line_of_work, progression.level, progression.gold_pounds, progression.race_gems,
		progression.hp, progression.max_hp, progression.stamina, progression.max_stamina, progression.spirituality, progression.max_spirituality,
		combat.hunger, combat.hydration, progression.unspent_stat_points, tail_line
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

func _build_hud() -> void:
	# Top Compass Bar
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 180
	top_panel.offset_right = -180
	top_panel.offset_top = 10
	top_panel.offset_bottom = 44
	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_panel.add_child(compass_label)
	add_child(top_panel)

	# Top-Right Compact Live JourneyMap Minimap (Fog-of-War)
	var mm_panel := PanelContainer.new()
	mm_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mm_panel.offset_left = -164
	mm_panel.offset_right = -12
	mm_panel.offset_top = 52
	mm_panel.offset_bottom = 220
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
	mm_panel.add_child(mm_v)
	add_child(mm_panel)

	# Center Crosshair
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -8
	cross.offset_top = -12
	add_child(cross)

	# Proximity [E] Interact Prompt
	interact_prompt_label = Label.new()
	interact_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_prompt_label.offset_left = -220
	interact_prompt_label.offset_right = 220
	interact_prompt_label.offset_bottom = -112
	interact_prompt_label.offset_top = -142
	interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_prompt_label.visible = false
	add_child(interact_prompt_label)

	# Bottom-Center Blox Fruits Skill Bar + 4-Slot Hotbar
	var hb_panel := PanelContainer.new()
	hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb_panel.offset_left = -420
	hb_panel.offset_right = 420
	hb_panel.offset_bottom = -12
	hb_panel.offset_top = -92
	var hb_v := VBoxContainer.new()
	skillbar_label = Label.new()
	skillbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb_v.add_child(skillbar_label)
	hb_v.add_child(HSeparator.new())
	hotbar_label = Label.new()
	hotbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb_v.add_child(hotbar_label)
	hb_panel.add_child(hb_v)
	add_child(hb_panel)

	# Bottom-Left Player Status
	var bl := PanelContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 12
	bl.offset_bottom = -108
	bl.offset_top = -252
	bl.offset_right = 520
	status_label = Label.new()
	bl.add_child(status_label)
	add_child(bl)

	# Bottom-Right Event Log + Keybinds
	var br := PanelContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_right = -12
	br.offset_bottom = -108
	br.offset_left = -450
	br.offset_top = -265
	var vbox := VBoxContainer.new()
	var keys := Label.new()
	keys.text = "1-4/Wheel: Hotbar | LMB: Use/Place | Hold RMB: Aim/Glide | Q: Dodge\nZ/X/C: Skills | V: Bloodline | F: Parry | E: Interact/Mine | B: Build ([/])\nJ: Journal | M: Map | N: Skills | H/K: Aura | O: Settings | /: Cmds"
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(keys)
	vbox.add_child(HSeparator.new())
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD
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
	var ui_theme := Theme.new()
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
	for f in GameCatalog.HOGWARTS_FACE_PRESETS.keys():
		start_face_opt.add_item(String(f))
	start_face_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_face_opt)

	start_feature_opt = OptionButton.new()
	for ff in GameCatalog.FACIAL_FEATURES_AND_PIERCINGS:
		start_feature_opt.add_item(ff)
	start_feature_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_feature_opt)

	start_eye_opt = OptionButton.new()
	for e in GameCatalog.EYE_COLORS.keys():
		start_eye_opt.add_item(String(e))
	start_eye_opt.item_selected.connect(func(_i): _apply_live_preview())
	face_row.add_child(start_eye_opt)
	v.add_child(face_row)

	var skin_hair_row := HBoxContainer.new()
	start_skin_opt = OptionButton.new()
	for s in GameCatalog.ARK_ANIME_SKIN_TONES.keys():
		start_skin_opt.add_item(String(s))
	start_skin_opt.item_selected.connect(func(_i): _apply_live_preview())
	skin_hair_row.add_child(start_skin_opt)

	start_hair_style_opt = OptionButton.new()
	for hs in GameCatalog.HAIR_STYLES:
		start_hair_style_opt.add_item(hs)
	start_hair_style_opt.item_selected.connect(func(_i): _apply_live_preview())
	skin_hair_row.add_child(start_hair_style_opt)

	start_hair_opt = OptionButton.new()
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
	for b in GameCatalog.ARK_ANIME_BUILD_PRESETS.keys():
		start_build_opt.add_item(String(b))
	start_build_opt.item_selected.connect(func(_i): _apply_live_preview())
	equip_row.add_child(start_build_opt)

	start_palette_opt = OptionButton.new()
	for p in GameCatalog.OUTFIT_PALETTES.keys():
		start_palette_opt.add_item(String(p))
	start_palette_opt.item_selected.connect(func(_i): _apply_live_preview())
	equip_row.add_child(start_palette_opt)

	start_headgear_opt = OptionButton.new()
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
	push_log("Welcome back, %s! Press [J] for your current quest." % progression.character_name)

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
	push_log("Entered world (Seed %d) as %s (%s, %s). Press [J] Journal, [B] Build/Mine, [E] Interact!" % [
		world.world_seed if world else WorldManager.DEFAULT_WORLD_SEED, chosen_name, cult, race_data["name"]
	])
	if dialogue_system and story_system and not story_system.seen_cutscenes.has("prologue"):
		story_system.seen_cutscenes["prologue"] = true
		dialogue_system.play_cutscene("prologue")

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
	v.add_child(forge_weapon_opt)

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
	v.add_child(merchant_weapon_opt)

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
	v.add_child(merchant_hook_opt)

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
	v.add_child(armor_opt)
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
	teleport_flash.color = Color(0.28, 0.88, 1.0, 0.72)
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
			room_code_label.text = "Hosting Room: %s" % code
	)
	v.add_child(host_btn)

	join_url_edit = LineEdit.new()
	join_url_edit.placeholder_text = "ws://127.0.0.1:9050"
	join_url_edit.text = "127.0.0.1"
	v.add_child(join_url_edit)

	var join_btn := Button.new()
	join_btn.text = "Join Online Cross-Play Session"
	join_btn.pressed.connect(func():
		if crossplay:
			var ok := crossplay.join_online_crossplay_session(join_url_edit.text.strip_edges(), 9050, true)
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
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -360
	settings_panel.offset_right = 360
	settings_panel.offset_top = -290
	settings_panel.offset_bottom = 290

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = "SETTINGS — CONTROLS (ROBLOX), VIDEO/CHUNKS/FX (MINECRAFT) & CREATIVE MODE [O / ESC]"
	v.add_child(title)
	v.add_child(HSeparator.new())

	# Quick Graphics & Power Presets
	var pre_lbl := Label.new()
	pre_lbl.text = "Quick Performance & FX Presets:"
	v.add_child(pre_lbl)
	var pre_row := HBoxContainer.new()
	for pname: String in ["Low Power Mode", "Low Spark", "Balanced", "Effect Mode", "Ultra"]:
		var b := Button.new()
		b.text = pname
		var key: String = pname
		b.pressed.connect(func():
			if settings_system:
				var msg := settings_system.apply_preset(key)
				settings_system.apply_all(player, world, optimizer, dialogue_system)
				push_log(msg)
		)
		pre_row.add_child(b)
	v.add_child(pre_row)
	v.add_child(HSeparator.new())

	# 1. Roblox-Style Controls & Sensitivity
	var sens_lbl := Label.new()
	sens_lbl.text = "Mouse Sensitivity: %.2fx" % (settings_system.mouse_sensitivity if settings_system else 1.0)
	v.add_child(sens_lbl)
	var sens_sl := HSlider.new()
	sens_sl.min_value = 0.1
	sens_sl.max_value = 3.0
	sens_sl.step = 0.05
	sens_sl.value = settings_system.mouse_sensitivity if settings_system else 1.0
	sens_sl.value_changed.connect(func(val: float):
		sens_lbl.text = "Mouse Sensitivity: %.2fx" % val
		if settings_system:
			settings_system.mouse_sensitivity = val
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(sens_sl)

	var csens_lbl := Label.new()
	csens_lbl.text = "Controller Look Sensitivity: %.2fx" % (settings_system.controller_sensitivity if settings_system else 1.0)
	v.add_child(csens_lbl)
	var csens_sl := HSlider.new()
	csens_sl.min_value = 0.5
	csens_sl.max_value = 4.0
	csens_sl.step = 0.1
	csens_sl.value = settings_system.controller_sensitivity if settings_system else 1.0
	csens_sl.value_changed.connect(func(val: float):
		csens_lbl.text = "Controller Look Sensitivity: %.2fx" % val
		if settings_system:
			settings_system.controller_sensitivity = val
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(csens_sl)

	var fov_lbl := Label.new()
	fov_lbl.text = "Camera FOV: %.0f°" % (settings_system.camera_fov if settings_system else 75.0)
	v.add_child(fov_lbl)
	var fov_sl := HSlider.new()
	fov_sl.min_value = 60.0
	fov_sl.max_value = 110.0
	fov_sl.step = 1.0
	fov_sl.value = settings_system.camera_fov if settings_system else 75.0
	fov_sl.value_changed.connect(func(val: float):
		fov_lbl.text = "Camera FOV: %.0f°" % val
		if settings_system:
			settings_system.camera_fov = val
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(fov_sl)

	var cam_opt := OptionButton.new()
	for cv in SettingsSystem.CAMERA_VIEWS:
		cam_opt.add_item("Camera View [F5]: " + cv)
	cam_opt.selected = settings_system.camera_view if settings_system else 1
	cam_opt.item_selected.connect(func(idx: int):
		if settings_system:
			settings_system.camera_view = idx
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(cam_opt)

	var inv_cb := CheckBox.new()
	inv_cb.text = "Invert Y-Axis Look"
	inv_cb.button_pressed = settings_system.invert_y if settings_system else false
	inv_cb.toggled.connect(func(on: bool):
		if settings_system:
			settings_system.invert_y = on
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(inv_cb)

	var tts_cb := CheckBox.new()
	tts_cb.text = "Enable Spoken Cutscene & NPC Voices (OS TTS)"
	tts_cb.button_pressed = settings_system.tts_voices_enabled if settings_system else true
	tts_cb.toggled.connect(func(on: bool):
		if settings_system:
			settings_system.tts_voices_enabled = on
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(tts_cb)
	v.add_child(HSeparator.new())

	# 1b. Industry-standard CONTROLLER tab
	_build_controller_settings(v)
	v.add_child(HSeparator.new())

	# 2. Minecraft-Style Render Distance, Chunk Loading, Particles & FX
	var rd_lbl := Label.new()
	rd_lbl.text = "Render Distance: %.0fm" % (settings_system.render_distance if settings_system else 900.0)
	v.add_child(rd_lbl)
	var rd_sl := HSlider.new()
	rd_sl.min_value = 150.0
	rd_sl.max_value = 1200.0
	rd_sl.step = 50.0
	rd_sl.value = settings_system.render_distance if settings_system else 900.0
	rd_sl.value_changed.connect(func(val: float):
		rd_lbl.text = "Render Distance: %.0fm" % val
		if settings_system:
			settings_system.render_distance = val
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(rd_sl)

	var ch_lbl := Label.new()
	var init_ch := settings_system.chunk_load_radius if settings_system else 3
	ch_lbl.text = "Chunk Loading Radius: %d (%dx%d chunks)" % [init_ch, init_ch * 2 + 1, init_ch * 2 + 1]
	v.add_child(ch_lbl)
	var ch_sl := HSlider.new()
	ch_sl.min_value = 1
	ch_sl.max_value = 6
	ch_sl.step = 1
	ch_sl.value = init_ch
	ch_sl.value_changed.connect(func(val: float):
		var r := int(val)
		ch_lbl.text = "Chunk Loading Radius: %d (%dx%d chunks)" % [r, r * 2 + 1, r * 2 + 1]
		if settings_system:
			settings_system.chunk_load_radius = r
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	v.add_child(ch_sl)

	var fx_row := HBoxContainer.new()
	var p_opt := OptionButton.new()
	for pm in SettingsSystem.PARTICLES_MODES:
		p_opt.add_item("Particles: " + pm)
	p_opt.item_selected.connect(func(idx: int):
		if settings_system:
			settings_system.particles_mode = SettingsSystem.PARTICLES_MODES[idx]
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	fx_row.add_child(p_opt)

	var e_opt := OptionButton.new()
	for em in SettingsSystem.EFFECTS_MODES:
		e_opt.add_item("FX: " + em)
	e_opt.item_selected.connect(func(idx: int):
		if settings_system:
			settings_system.effects_mode = SettingsSystem.EFFECTS_MODES[idx]
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	fx_row.add_child(e_opt)

	var pw_opt := OptionButton.new()
	for pwm in SettingsSystem.POWER_MODES:
		pw_opt.add_item("Power: " + pwm)
	pw_opt.selected = 1
	pw_opt.item_selected.connect(func(idx: int):
		if settings_system:
			settings_system.power_mode = SettingsSystem.POWER_MODES[idx]
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	fx_row.add_child(pw_opt)

	var sh_opt := OptionButton.new()
	for shm in SettingsSystem.SHADOWS_MODES:
		sh_opt.add_item("Shadows: " + shm)
	sh_opt.item_selected.connect(func(idx: int):
		if settings_system:
			settings_system.shadows_mode = SettingsSystem.SHADOWS_MODES[idx]
			settings_system.apply_all(player, world, optimizer, dialogue_system)
	)
	fx_row.add_child(sh_opt)
	v.add_child(fx_row)
	v.add_child(HSeparator.new())

	# 3. Minecraft-Style Creative Mode Sandbox Controls
	var cr_title := Label.new()
	cr_title.text = "CREATIVE MODE (Fly with Double-Space, Unlimited Stats, Switch Pathway Anytime):"
	v.add_child(cr_title)

	var cr_cb := CheckBox.new()
	cr_cb.text = "Enable Creative Mode (Flight + God Mode + Unlimited Resources)"
	cr_cb.button_pressed = settings_system.creative_mode if settings_system else false
	cr_cb.toggled.connect(func(on: bool):
		if settings_system:
			settings_system.creative_mode = on
			settings_system.apply_all(player, world, optimizer, dialogue_system)
			push_log("Creative Mode: %s (Double-tap Space to Fly!)" % ("ENABLED" if on else "DISABLED"))
	)
	v.add_child(cr_cb)

	_sync_settings_ui = func():
		if settings_system == null:
			return
		sens_sl.set_value_no_signal(settings_system.mouse_sensitivity)
		sens_lbl.text = "Mouse Sensitivity: %.2fx" % settings_system.mouse_sensitivity
		csens_sl.set_value_no_signal(settings_system.controller_sensitivity)
		csens_lbl.text = "Controller Look Sensitivity: %.2fx" % settings_system.controller_sensitivity
		fov_sl.set_value_no_signal(settings_system.camera_fov)
		fov_lbl.text = "Camera FOV: %.0f°" % settings_system.camera_fov
		cam_opt.selected = clampi(settings_system.camera_view, 0, SettingsSystem.CAMERA_VIEWS.size() - 1)
		inv_cb.set_pressed_no_signal(settings_system.invert_y)
		tts_cb.set_pressed_no_signal(settings_system.tts_voices_enabled)
		rd_sl.set_value_no_signal(settings_system.render_distance)
		rd_lbl.text = "Render Distance: %.0fm" % settings_system.render_distance
		var ch_r := settings_system.chunk_load_radius
		ch_sl.set_value_no_signal(ch_r)
		ch_lbl.text = "Chunk Loading Radius: %d (%dx%d chunks)" % [ch_r, ch_r * 2 + 1, ch_r * 2 + 1]
		p_opt.selected = maxi(0, SettingsSystem.PARTICLES_MODES.find(settings_system.particles_mode))
		e_opt.selected = maxi(0, SettingsSystem.EFFECTS_MODES.find(settings_system.effects_mode))
		pw_opt.selected = maxi(0, SettingsSystem.POWER_MODES.find(settings_system.power_mode))
		sh_opt.selected = maxi(0, SettingsSystem.SHADOWS_MODES.find(settings_system.shadows_mode))
		cr_cb.set_pressed_no_signal(settings_system.creative_mode)
	if settings_system:
		settings_system.settings_changed.connect(_sync_settings_ui)
		_sync_settings_ui.call()

	var cr_row := HBoxContainer.new()
	creative_pathway_opt = OptionButton.new()
	for pw in GameCatalog.ARCANE_PATHWAYS:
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
	v.add_child(cr_row)
	v.add_child(HSeparator.new())

	# 4. Complete Keybinds & Controls Guide (Laptop / Keyboard+Mouse & PS5 / Xbox Controller)
	var kb_title := Label.new()
	kb_title.text = "KEYBINDS & CONTROLS EXPLANATION (LAPTOP / KEYBOARD & CONTROLLER):"
	v.add_child(kb_title)

	var kb_laptop := Label.new()
	kb_laptop.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_laptop.text = """=== LAPTOP / KEYBOARD & MOUSE ===
• W / A / S / D — Move character, steer Ships & Steam-Cars, or fly horizontally in Creative Mode
• Shift — Sprint / Vehicle Turbo / Fast Creative Flight
• Ctrl — Crouch / Descend while Flying (Ctrl + Space = Bullet Jump)
• Space — Jump / Ascend while Flying / Double-Tap Space in Creative Mode to toggle Flight / Advance Cutscene & NPC Dialogue
• Left-Click (LMB) — 3-Hit Melee Combo, Shoot Firearm, Cast Arcane Bolt, or Fire Grappling Hook (when Slot [3] is active)
• Hold Right-Click (RMB) — Over-the-Shoulder Aim (ADS) & Mid-Air Aim-Glide / Wall-Latch
• Middle-Click or L — Target Lock-On to nearest creature (for circling & dodging Boss AoE rings)
• 1 / 2 / 3 / 4 or Mouse Wheel — Cycle Blox Fruits Hotbar ([1] Combat, [2] Weapon, [3] Grappling Hook, [4] Pathway)
• Z / X / C — Pathway & Weapon Mastery Skills (cast right after melee for +30% Spell-Weave Bonus)
• V — Bloodline Racial Signature Ability (e.g., Dragonborn Ember Breath, Mermen Tidal Surge)
• F — Semi-Parry & Critical Parry (time during golden [!] windup to shatter Shields & Stun)
• Q — Perfect Dodge Roll with 0.35s i-Frames (+25 Stamina & +35% Counter damage on perfect dodge)
• E — Interact (Talk to 16 Voiced NPCs, Board Ships/Cars, Attune Waygates, Shrines, Forge, Cauldron, Merchant)
• G — Astral Blink short-range tactical teleport (when Awakened) | U — Place Personal Astral Anchor (Max 2)
• F5 — Cycle Minecraft Camera Views (First-Person -> Third-Person Back -> Third-Person Front)
• T — Toggle Handheld Torch | P — Place 3D Holographic Ping
• Tab — Stats, Rare Race Gem Reroll & Gear | M — World Map, Waygate Fast Travel, Online Cross-Play & Save
• J — Story Journal (Main Missions, Tinkertown Act II, Side Quests, Achievements & Race Favorability)
• O — Settings & Keybinds Menu | / — Open Slash Command Console (/help, /compass, /duel, /camera, /gmc) | Esc — Close Menu"""
	v.add_child(kb_laptop)

	v.add_child(HSeparator.new())

	var kb_pad := Label.new()
	kb_pad.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_pad.text = """=== PS5 DUALSENSE / XBOX / SWITCH PRO / ANY STANDARD CONTROLLER — DEFAULT LAYOUT (fully remappable above) ===
• Left Stick — Move character, steer Ships & Steam-Cars | Press L3 — Toggle Sprint
• Right Stick — Rotate Camera Look | Press R3 — Perfect Dodge Roll (Q)
• Cross (PS5) / A (Xbox) — Jump, Bullet Jump (with Circle/B), or Advance Voiced Cutscene & NPC Dialogue
• Circle (PS5) / B (Xbox) — Crouch or Close Open Menus
• Square (PS5) / X (Xbox) — Interact (E: NPCs, Vehicles, Waygates, Shrines, Forge, Cauldron, Merchant)
• Triangle (PS5) / Y (Xbox) — Semi-Parry & Critical Parry (F)
• R2 / RT — Attack, Shoot, or Fire Grappling Hook (LMB) | Hold L2 / LT — Over-the-Shoulder Aim (ADS) & Aim-Glide
• L1 / LB & R1 / RB — Cycle Hotbar Slots (1 -> 2 -> 3 -> 4)
• D-Pad Left / Up / Right — Mastery Skills Z / X / C | D-Pad Down — Bloodline Ability V
• Options / Start — Open Stats & Gear Menu (Tab) | Share / Back — Open Map & Fast Travel (M)"""
	v.add_child(kb_pad)

	scroll.add_child(v)
	settings_panel.add_child(scroll)
	add_child(settings_panel)

func _apply_settings_now() -> void:
	if settings_system:
		settings_system.apply_all(player, world, optimizer, dialogue_system)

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
