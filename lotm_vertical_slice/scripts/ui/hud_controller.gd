class_name HUDController
extends CanvasLayer

const CoreLoopHUDScript := preload("res://scripts/ui/core_loop_hud.gd")
const Item3DViewportCardScript := preload("res://scripts/ui/item_3d_viewport_card.gd")
const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const GuildBountyPanelScript := preload("res://scripts/ui/guild_bounty_panel.gd")
const SkillTreeConstellationScript := preload("res://scripts/ui/skill_tree_constellation.gd")
const GameplayBuilderScript := preload("res://scripts/ui/hud_gameplay_builder.gd")
const StarterMenuScript := preload("res://scripts/ui/hud_starter_menu.gd")
const StationPanelsScript := preload("res://scripts/ui/hud_station_panels.gd")
const MapPanelScript := preload("res://scripts/ui/hud_map_panel.gd")
const SettingsPanelScript := preload("res://scripts/ui/hud_settings_panel.gd")
const WorldCreationPanelScript := preload("res://scripts/ui/world_creation_panel.gd")
const LoadingScreenOverlayScript := preload("res://scripts/ui/loading_screen_overlay.gd")

## Thin HUD orchestrator delegating layout/updates to modular UI builders:
## - HUDGameplayBuilder (minimal <=15% exploration HUD, contextual hotbar, fading toasts, cached _process)
## - HUDStarterMenu (Title Hub, 3-Tab Male/Female Character Creator, Direct Co-op Room)
## - HUDStationPanels (Stats, Forge, Cauldron, Merchant, Journal, Command Console)
## - HUDMapPanel (JourneyMap, Waygates, 96x96 Radar Minimap)
## - HUDSettingsPanel (Pause, Video/Audio/Controller/Session/Controls/Credits)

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
var save_manager: SaveManager
var core_loop: CoreLoopSystem
var loop_hud: CoreLoopHUD
var tutorial_system: TutorialModeSystem = null
var tutorial_overlay: TutorialHudOverlay = null
var skill_constellation: SkillTreeConstellation
var _gameplay_builder: GameplayBuilderScript = GameplayBuilderScript.new()

var start_asset_card: Item3DViewportCard
var forge_asset_card: Item3DViewportCard
var merchant_weapon_card: Item3DViewportCard
var merchant_hook_card: Item3DViewportCard
var merchant_armor_card: Item3DViewportCard
var cauldron_asset_card: Item3DViewportCard
var stats_asset_card: Item3DViewportCard

var compass_label: Label
var status_label: Label
var crosshair_label: Label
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
var subtitle_speaker_badge: PanelContainer
var subtitle_speaker_label: Label
var subtitle_meta_label: Label
var subtitle_label: Label
var subtitle_prompt_label: Label
var subtitle_choices_box: GridContainer
var _active_dialogue_npc_id: String = ""
var _active_dialogue_speaker: String = ""
var _active_dialogue_choices: Array[Dictionary] = []
var _dialogue_choice_buttons: Array[Button] = []
var journal_label: Label
var journal_chronicle_label: Label
var temperature_pill_label: Label
var buy_w_btn: Button
var buy_h_btn: Button
var buy_banner_btn: Button
var merchant_favor_label: Label
var command_input: LineEdit
var command_output_label: Label
var creative_pathway_opt: OptionButton
var event_lines: Array[String] = []
var _last_log_raw: String = ""
var _last_log_time_ms: int = 0
var _last_log_count: int = 0
var mobile_overlay: Control
var _map_refresh_accum: float = 0.0
var _perf_refresh_accum: float = 0.0
var _sync_settings_ui: Callable = Callable()

# 4-Corner HUD Panels & Vitals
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
var _skill_row_box: HBoxContainer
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

# Java Edition + RPG-Hud Hybrid & Style State
const HUD_STYLES: Array[String] = ["rpg_hud", "java_edition", "java_classic", "minimal"]
var hud_style: String = "rpg_hud"
var rpg_portrait_badge: Control
var java_offhand_slot: PanelContainer
var java_offhand_label: Label
var java_xp_bar: Control
var java_xp_level_label: Label
var java_vitals_strip: Control
var hotbar_item_tooltip_label: Label
var target_posture_bar: ProgressBar
var status_effects_strip: HBoxContainer
var chat_input_edit: LineEdit
var _chat_input_open: bool = false
var chat_history_lines: Array[String] = []
var _player_oxygen_override: float = -1.0
var _computed_oxygen_ratio: float = 1.0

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
var _credits_body_label: Label
var _confirm_reset_char: bool = false
var _confirm_return_title: bool = false
var _confirm_quit_game: bool = false
var _reset_char_btn: Button
var _return_title_btn: Button
var _quit_game_btn: Button
var _resume_menu_btn: Button
var _save_world_btn: Button
var _settings_close_x_btn: Button
var _pad_rebind_action: String = ""
var _pad_rebind_buttons: Dictionary = {}
var _pad_sync_fns: Array[Callable] = []
var _pad_status_lbl: Label

# Panels
var start_panel: PanelContainer
var world_creation_panel: WorldCreationPanel
var loading_screen_overlay: LoadingScreenOverlay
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
var crafting_shelter_panel: CraftingAndShelterPanel
var job_crafting: JobCraftingSystem
var villager_trade_panel: VillagerTradePanel
var villager_trades: VillagerTradeSystem
var spyglass_inspector: SpyglassInspector
var spyglass_overlay: SpyglassOverlay
var creature_finder_panel: CreatureFinderPanel
var radial_wheel: RadialQuickWheel
var input_glyph_helper: InputGlyphHelper
var rich_tooltip: RichTooltipPanel
var modal_nav_strip: PanelContainer
var system_stat_sheet_panel: SystemStatSheetPanel
var creative_inventory_panel: CreativeInventoryPanel
var harvest_food_system: HarvestFoodAndPerfumeSystem
var guild_system: GuildSystem
var guild_bounty_panel: GuildBountyPanelScript
var smeltery_system: ModularSmelteryForgingSystem
var kinetics_system: CreateKineticsSystem
var thermo_system: ThermodynamicsAndFluxSystem
var water_flow_system: WaterFlowSystem
var lore_chronicle_system: LoreChronicleSystem
var meditation_system: MeditationCultivationSystem

# Start menu controls
var _start_active_view: String = "title"
var _start_view_title: VBoxContainer
var _start_view_creator: VBoxContainer
var _start_view_multiplayer: VBoxContainer
var _title_continue_btn: Button
var _title_continue_sub_lbl: Label
var _title_new_btn: Button
var _title_worlds_btn: Button
var _title_creator_btn: Button
var _title_tutorial_btn: Button
var _title_mp_btn: Button
var _title_settings_btn: Button
var _title_quit_btn: Button
var _title_credits_btn: Button
var _title_voice_icon_btn: Button
var _title_accessibility_icon_btn: Button
var _title_quit_armed: bool = false
var _male_toggle_btn: Button
var _female_toggle_btn: Button
var _creator_active_tab: String = "identity"
var _creator_tab_buttons: Dictionary = {}
var _creator_tab_containers: Dictionary = {}
var _creator_back_btn: Button
var _creator_enter_btn: Button
var _creator_variant_opt: OptionButton
var _creator_randomize_btn: Button
var _active_world_config: Dictionary = {}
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

# Minimap & Worldmap
var minimap_tex_rect: TextureRect
var minimap_footer_label: Label
var minimap_image: Image
var minimap_texture: ImageTexture
var _minimap_chevron: Control
var worldmap_tex_rect: TextureRect
var worldmap_image: Image
var worldmap_texture: ImageTexture
var _last_minimap_chunk := Vector2i(99999, 99999)
var _last_minimap_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)
var _last_minimap_yaw: float = -999.0
var _minimap_refresh_timer: float = 0.0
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


func _init() -> void:
	layer = 10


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
	if settings_system != null and "hud_style" in settings_system:
		var init_style: String = String(settings_system.get("hud_style")).to_lower()
		if HUD_STYLES.has(init_style):
			hud_style = init_style
		settings_system.settings_changed.connect(func():
			var next_s: String = String(settings_system.get("hud_style")).to_lower()
			if HUD_STYLES.has(next_s) and next_s != hud_style:
				set_hud_style(next_s)
		)

	_build_hud()
	_build_subtitle_bar()
	_build_starter_menu()
	StationPanelsScript.build_all(self)
	MapPanelScript.build(self)
	SettingsPanelScript.build(self)
	_build_skill_tree_panel()
	_apply_high_contrast_theme()
	_sync_gameplay_hud_visibility()
	refresh_title_menu_state()
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	_connect_viewport_and_systems()


func _connect_viewport_and_systems() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_responsive_panel_bounds):
		vp.size_changed.connect(_update_responsive_panel_bounds)
	_update_responsive_panel_bounds()

	if world != null:
		world.chunk_explored.connect(func(_c: Vector2i, _col: Color): _minimap_dirty = true)
		world.world_seed_changed.connect(func(_s: int): _minimap_dirty = true)
	if teleport_system != null:
		teleport_system.waygate_discovered.connect(func(gname: String):
			push_log("Waygate Discovered: %s [M]" % gname)
			enqueue_banner_toast("WAYGATE DISCOVERED", gname, UITheme.COLOR_CYAN)
			if map_panel != null and map_panel.visible:
				_rebuild_waygate_buttons()
		)
		teleport_system.teleport_flash_requested.connect(_play_teleport_flash)
	if story_system != null:
		story_system.achievement_unlocked.connect(func(t: String, d: String):
			push_log("★ Achievement: %s" % t)
			enqueue_banner_toast("★ ACHIEVEMENT UNLOCKED", "%s — %s" % [t, d], UITheme.COLOR_BRASS_BRIGHT)
		)
		story_system.mission_completed.connect(func(cat: String, t: String, rew: String):
			push_log("✓ %s Complete: %s" % [cat, t])
			enqueue_banner_toast("✓ %s COMPLETE" % cat.to_upper(), "%s (%s)" % [t, rew], UITheme.COLOR_EMERALD)
		)
	_connect_dialogue_crossplay_player()


func _connect_dialogue_crossplay_player() -> void:
	if dialogue_system != null:
		dialogue_system.dialogue_state_changed.connect(func(_playing: bool, _cutscene: bool): _sync_gameplay_hud_visibility())
		dialogue_system.typewriter_updated.connect(func(speaker: String, vis_text: String, is_cs: bool):
			if subtitle_panel != null and subtitle_label != null:
				var subs_on: bool = settings_system == null or settings_system.subtitles_enabled
				subtitle_panel.visible = subs_on and game_started
				if subs_on and game_started:
					var bg_op: float = maxf(0.84, settings_system.subtitle_bg_opacity) if settings_system != null else 0.88
					var sp_col: Color = UITheme.COLOR_BRASS_BRIGHT
					var sp_low: String = speaker.to_lower()
					var role_tag: String = "Dawnlight Resident"
					var is_npc_speaker: bool = true
					if sp_low.contains("villain") or sp_low.contains("boss") or sp_low.contains("cult"):
						sp_col = UITheme.COLOR_CRIMSON_BRIGHT
						role_tag = "Hostile Presence"
						is_npc_speaker = false
					elif sp_low.contains("chronicler") or sp_low.contains("narrator"):
						sp_col = UITheme.COLOR_CYAN
						role_tag = "Taros Chronicle"
						is_npc_speaker = false
					elif sp_low.contains("player") or sp_low.contains("you"):
						sp_col = UITheme.COLOR_EMERALD
						role_tag = "Wayfarer"
						is_npc_speaker = false
					elif sp_low.contains("merchant") or sp_low.contains("amara"):
						role_tag = "Guild Merchant"
					elif sp_low.contains("smith") or sp_low.contains("forge") or sp_low.contains("machinist") or sp_low.contains("orin"):
						role_tag = "Master Artisan"
					elif sp_low.contains("scholar") or sp_low.contains("professor") or sp_low.contains("dean"):
						role_tag = "Academy Scholar"
					elif sp_low.contains("captain") or sp_low.contains("guard") or sp_low.contains("guild"):
						role_tag = "Guild Officer"
					if settings_system != null:
						sp_col = UITheme.remap_color_for_accessibility(sp_col, settings_system.colorblind_mode)
						subtitle_label.add_theme_font_size_override("font_size", settings_system.caption_text_size)
					var sp_sb := UITheme.make_panel_style(Color(0.055, 0.068, 0.105, bg_op), UITheme.COLOR_BRASS_BRIGHT, 2, UITheme.RADIUS_MD, 16, 10)
					subtitle_panel.add_theme_stylebox_override("panel", sp_sb)
					if subtitle_speaker_badge != null:
						var badge_sb := UITheme.make_panel_style(Color(0.12, 0.10, 0.06, 0.96), sp_col, 1, UITheme.RADIUS_SM, 10, 3)
						subtitle_speaker_badge.add_theme_stylebox_override("panel", badge_sb)
					if subtitle_speaker_label != null:
						subtitle_speaker_label.text = speaker.to_upper()
						subtitle_speaker_label.add_theme_color_override("font_color", sp_col)
					if subtitle_meta_label != null:
						var meta_parts := PackedStringArray([role_tag])
						if is_npc_speaker and harvest_food_system != null and not harvest_food_system.active_perfume_id.is_empty():
							var perf: Dictionary = harvest_food_system.get_active_perfume()
							var perf_name: String = String(perf.get("name", "Perfume"))
							meta_parts.append("✦ %s (+5%% Affinity)" % perf_name)
						subtitle_meta_label.text = "  ·  ".join(meta_parts)
					subtitle_label.add_theme_color_override("font_color", Color("#F6EFE0"))
					subtitle_label.text = "\"%s\"" % vis_text
					if not is_cs and is_npc_speaker:
						var seq_npc_id: String = dialogue_system.current_sequence_id if not dialogue_system.current_sequence_id.is_empty() else speaker.to_lower().replace(" ", "_")
						if _active_dialogue_npc_id != seq_npc_id or _dialogue_choice_buttons.is_empty():
							_populate_dialogue_choices(seq_npc_id, speaker)
						_focus_dialogue_camera_for_npc(seq_npc_id)
					else:
						_clear_dialogue_choices()
					if subtitle_prompt_label != null:
						if subtitle_choices_box != null and subtitle_choices_box.visible:
							subtitle_prompt_label.text = "Select a response above  ·  [Space] Continue  ·  [Esc] Close"
						else:
							subtitle_prompt_label.text = "[Space / Enter] Continue  ·  [Esc] Skip" if is_cs else "[Space] Continue  ·  [Esc] Skip"
		)
		dialogue_system.sequence_finished.connect(func(_sid: String):
			_clear_dialogue_choices()
			if subtitle_panel != null:
				subtitle_panel.visible = false
			if player != null and player.has_method("clear_dialogue_camera_focus"):
				player.clear_dialogue_camera_focus()
			_sync_gameplay_hud_visibility()
		)
		dialogue_system.ambient_whisper_heard.connect(func(side_lbl: String, wtxt: String):
			if settings_system != null and not settings_system.directional_audio_captions:
				return
			push_log("[%s] \"%s\"" % [side_lbl, wtxt])
		)
	if crossplay != null:
		mobile_overlay = crossplay.build_mobile_touch_hud_overlay()
		add_child(mobile_overlay)
		crossplay.mobile_action_pressed.connect(func(act: String):
			if act == "map":
				_toggle_panel(map_panel)
			elif player != null:
				player.trigger_mobile_action(act)
		)
		crossplay.online_session_started.connect(func(mode: String, code: String):
			push_log("Online [%s]: %s" % [mode, code])
			if room_code_label != null:
				var hidden: bool = settings_system != null and settings_system.streamer_privacy_mode
				room_code_label.text = "Session: %s | Code: %s" % [mode, "[HIDDEN]" if hidden else code]
			_refresh_mp_hub_state()
			_rebuild_session_roster_ui()
		)
		crossplay.roster_changed.connect(func():
			_refresh_mp_hub_state()
			_rebuild_session_roster_ui()
		)
	if combat != null:
		combat.combat_event.connect(push_log)
	if player != null:
		player.status_message.connect(push_log)
		player.interact_station_requested.connect(open_station)
		player.controller_menu_requested.connect(_on_controller_menu)
		player.set_ui_blocking(true)
	if progression != null:
		progression.leveled_up.connect(func(lvl: int):
			enqueue_banner_toast("LEVEL UP!", "Reached Level %d (+Stat & Skill Points)" % lvl, UITheme.COLOR_VIOLET)
		)


func attach_core_loop(core_loop_arg: CoreLoopSystem) -> void:
	core_loop = core_loop_arg
	loop_hud = CoreLoopHUDScript.new()
	loop_hud.name = "CoreLoopHUD"
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	loop_hud.setup(core_loop, hc)
	add_child(loop_hud)
	move_child(loop_hud, 0)
	loop_hud.collapsed_changed.connect(func(_collapsed: bool): _update_core_loop_visibility())
	if core_loop != null:
		core_loop.state_changed.connect(func(_s: int, _t: String, _o: String, _h: String, _p: float, _tgt: String): _update_core_loop_visibility())
	_update_core_loop_visibility()


func _create_asset_card(parent: Control, asset_id: String, size: Vector2 = Vector2(184.0, 184.0)) -> Item3DViewportCard:
	var card := Item3DViewportCardScript.new()
	card.custom_minimum_size = size
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.set_optimizer(optimizer)
	card.set_high_contrast(settings_system != null and settings_system.high_contrast_hud)
	card.set_asset(asset_id)
	parent.add_child(card)
	return card


func create_minimap_chevron() -> Control:
	var chev := MinimapChevronOverlay.new()
	chev.set_anchors_preset(Control.PRESET_FULL_RECT)
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return chev


func _on_controller_menu(menu_name: String) -> void:
	if not game_started:
		if menu_name == "close":
			if settings_panel != null and settings_panel.visible:
				_close_all_panels()
			elif _start_active_view != "title":
				StarterMenuScript.show_view(self, "title")
		return
	match menu_name:
		"stats":
			_toggle_panel(stats_panel)
			if stats_panel != null and stats_panel.visible and quick_journal_btn != null and quick_journal_btn.is_inside_tree():
				quick_journal_btn.grab_focus()
		"map":
			_toggle_panel(map_panel)
		"close":
			_close_all_panels()


func push_log(msg: String) -> void:
	var safe_msg: String = SettingsSystem.filter_safe_text(msg, true) if (settings_system != null and settings_system.safe_chat_filter) else msg
	var now_ms: int = Time.get_ticks_msec()
	var coalesced: bool = false
	if not event_lines.is_empty() and safe_msg == _last_log_raw and (now_ms - _last_log_time_ms) <= 2000:
		_last_log_count += 1
		_last_log_time_ms = now_ms
		safe_msg = "%s (×%d)" % [safe_msg, _last_log_count]
		event_lines[event_lines.size() - 1] = safe_msg
		if not chat_history_lines.is_empty():
			chat_history_lines[chat_history_lines.size() - 1] = safe_msg
		coalesced = true
	else:
		_last_log_raw = safe_msg
		_last_log_time_ms = now_ms
		_last_log_count = 1
		event_lines.append(safe_msg)
		if event_lines.size() > 3:
			event_lines.pop_front()
		chat_history_lines.append(safe_msg)
		if chat_history_lines.size() > 10:
			chat_history_lines.pop_front()
	_gameplay_builder.push_toast(self, safe_msg, coalesced)


func set_hud_style(style_id: String) -> void:
	var norm: String = style_id.strip_edges().to_lower()
	if not HUD_STYLES.has(norm):
		norm = "rpg_hud"
	hud_style = norm
	if settings_system != null and "hud_style" in settings_system and String(settings_system.get("hud_style")) != norm:
		settings_system.set("hud_style", norm)
	if _gameplay_builder != null:
		_gameplay_builder.invalidate_caches()
	_sync_gameplay_hud_visibility()


func get_hud_style() -> String:
	return hud_style


func is_creative_hud_mode() -> bool:
	if player != null:
		return player.creative_mode
	if settings_system != null:
		return settings_system.creative_mode
	return String(_active_world_config.get("game_mode", "")).to_lower() == "creative"


func set_player_oxygen_ratio(ratio: float) -> void:
	_player_oxygen_override = clampf(ratio, 0.0, 1.0)


func clear_player_oxygen_override() -> void:
	_player_oxygen_override = -1.0


func get_effective_oxygen_ratio() -> float:
	if _player_oxygen_override >= 0.0:
		return _player_oxygen_override
	return _computed_oxygen_ratio


func get_effective_armor_points() -> int:
	var pts: float = 0.0
	if combat != null and not combat.equipped_armor.is_empty():
		pts += maxf(4.0, float(combat.equipped_armor.get("hp_bonus", combat.equipped_armor.get("defense", 10.0))) * 0.20)
	if progression != null and progression.armor_hp_bonus > 0.0:
		pts = maxf(pts, progression.armor_hp_bonus * 0.20)
	var arm_on: bool = player != null and player.aura_haki != null and player.aura_haki.armament_active
	if arm_on:
		pts += 4.0 + float(player.aura_haki.armament_stage) * 2.0
	if skill_tree != null:
		pts += skill_tree.get_damage_reduction_bonus(arm_on) * 20.0
	return clampi(roundi(pts), 0, 20)


func is_chat_input_open() -> bool:
	return _chat_input_open


func open_chat_log_input(prefill: String = "") -> void:
	if not game_started or _has_open_modal_panel():
		return
	_chat_input_open = true
	if chat_input_edit != null:
		chat_input_edit.visible = true
		chat_input_edit.text = prefill
		if chat_input_edit.is_inside_tree():
			chat_input_edit.grab_focus()
			chat_input_edit.caret_column = prefill.length()
	if player != null:
		player.set_ui_blocking(true)
	if _gameplay_builder != null:
		_gameplay_builder._refresh_toast_label(self)


func close_chat_log_input() -> void:
	if not _chat_input_open and (chat_input_edit == null or not chat_input_edit.visible):
		return
	_chat_input_open = false
	if chat_input_edit != null:
		chat_input_edit.text = ""
		chat_input_edit.visible = false
		if chat_input_edit.has_focus():
			chat_input_edit.release_focus()
	if player != null and game_started and not _has_open_modal_panel():
		player.set_ui_blocking(false)
	if _gameplay_builder != null:
		_gameplay_builder._refresh_toast_label(self)


func submit_chat_or_command(raw_text: String) -> String:
	var txt: String = raw_text.strip_edges()
	var echoed: String = ""
	if not txt.is_empty():
		if txt.to_lower() == "/torch" or txt.to_lower().begins_with("/torch "):
			if player != null and player.has_method("toggle_torch"):
				player.toggle_torch()
				echoed = "Handheld Torch: %s" % ("ON" if player.torch_enabled else "OFF")
			else:
				echoed = "Handheld Torch toggled."
			push_log(echoed)
		elif txt.begins_with("/"):
			if command_system != null:
				echoed = command_system.execute_command(txt)
				if echoed.is_empty():
					echoed = "Executed: %s" % txt
			else:
				echoed = "Command: %s" % txt
			push_log(echoed)
		else:
			var speaker_name: String = progression.character_name if (progression != null and not progression.character_name.strip_edges().is_empty()) else "Traveler"
			echoed = "<%s> %s" % [speaker_name, txt]
			push_log(echoed)
	close_chat_log_input()
	return echoed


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
		"guild", "guild_board", "npc_guildmaster_voss", "npc_guild_receptionist":
			open_guild_panel(station_id)


func _unhandled_input(event: InputEvent) -> void:
	if not game_started:
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			if settings_panel != null and settings_panel.visible:
				_close_all_panels()
				get_viewport().set_input_as_handled()
			elif world_creation_panel != null and world_creation_panel.visible:
				StarterMenuScript.show_view(self, "title")
				get_viewport().set_input_as_handled()
			elif _start_active_view != "title":
				StarterMenuScript.show_view(self, "title")
				get_viewport().set_input_as_handled()
		return
	if _chat_input_open:
		if event is InputEventKey and event.pressed:
			var k: int = (event as InputEventKey).keycode
			if k == KEY_ESCAPE:
				close_chat_log_input()
				get_viewport().set_input_as_handled()
			elif k in [KEY_ENTER, KEY_KP_ENTER]:
				var cur_txt: String = chat_input_edit.text if chat_input_edit != null else ""
				submit_chat_or_command(cur_txt)
				get_viewport().set_input_as_handled()
		return
	if command_panel != null and command_panel.visible:
		if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			_close_all_panels()
			get_viewport().set_input_as_handled()
		return
	if dialogue_system != null and dialogue_system.is_playing:
		if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			_clear_dialogue_choices()
			if player != null and player.has_method("clear_dialogue_camera_focus"):
				player.clear_dialogue_camera_focus()
			dialogue_system.queue.clear()
			dialogue_system.visible_chars = float(dialogue_system.active_full_text.length())
			dialogue_system.advance_or_skip()
			get_viewport().set_input_as_handled()
			return
		var adv_key: bool = event is InputEventKey and event.pressed and (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER]
		var adv_pad: bool = event is InputEventJoypadButton and event.pressed and (int((event as InputEventJoypadButton).button_index) == int(JOY_BUTTON_A) or (player != null and int((event as InputEventJoypadButton).button_index) == int(player.pad_bindings.get("jump", int(JOY_BUTTON_A)))))
		if adv_key or adv_pad:
			dialogue_system.advance_or_skip()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev: InputEventKey = event as InputEventKey
		_handle_gameplay_hotkey(kev.keycode, kev.shift_pressed)


func _handle_gameplay_hotkey(keycode: int, shift_pressed: bool = false) -> void:
	var handled := true
	match keycode:
		KEY_F1:
			_gameplay_builder.toggle_controls_tip(self)
		KEY_T:
			if not _has_open_modal_panel() and not _is_cutscene_active():
				open_chat_log_input("")
			else:
				handled = false
		KEY_TAB:
			if radial_wheel != null:
				if radial_wheel.visible:
					radial_wheel.close_wheel(true)
					if player != null and not _has_open_modal_panel():
						player.set_ui_blocking(false)
				else:
					_close_all_panels()
					radial_wheel.open_wheel(0)
					if player != null:
						player.set_ui_blocking(true)
			else:
				_toggle_panel(stats_panel)
			if story_system != null:
				story_system.unlock_achievement("taking_inventory")
		KEY_M:
			_toggle_panel(map_panel)
		KEY_J:
			if story_system != null:
				story_system.unlock_achievement("story_reader")
				story_system.notify("journal", 1, progression)
			_toggle_panel(journal_panel)
		KEY_F10:
			if settings_panel != null and settings_panel.visible:
				_close_all_panels()
			else:
				open_settings_page("general")
		KEY_N, KEY_K:
			_toggle_panel(skill_tree_panel)
		KEY_E:
			if creative_inventory_panel != null and creative_inventory_panel.visible:
				_close_all_panels()
			elif crafting_shelter_panel != null and crafting_shelter_panel.visible:
				_close_all_panels()
			elif not _has_open_modal_panel():
				if is_creative_hud_mode():
					toggle_creative_menu(true)
				else:
					toggle_crafting_panel()
			else:
				handled = false
		KEY_TAB:
			if story_system != null:
				story_system.unlock_achievement("taking_inventory")
			if is_creative_hud_mode():
				toggle_creative_menu()
			else:
				toggle_crafting_panel()
		KEY_F3:
			if settings_system != null:
				settings_system.show_performance_stats = not settings_system.show_performance_stats
				_sync_gameplay_hud_visibility()
				push_log("Debug Coords & FPS [F3]: %s" % ("ON" if settings_system.show_performance_stats else "OFF"))
		KEY_C:
			if shift_pressed:
				handled = false
			else:
				toggle_system_stat_sheet()
		KEY_SLASH:
			_toggle_panel(command_panel)
			if command_panel != null and command_panel.visible and command_input != null and command_input.is_inside_tree():
				command_input.text = "/"
				command_input.grab_focus()
				command_input.caret_column = 1
		KEY_F4, KEY_PERIOD:
			if spyglass_inspector != null:
				var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
				spyglass_inspector.toggle(cam)
			else:
				handled = false
		KEY_F6:
			toggle_creature_finder()
		KEY_ESCAPE:
			_handle_escape_key()
			handled = false
		_:
			handled = false
	if handled and get_viewport() != null:
		get_viewport().set_input_as_handled()


func _handle_escape_key() -> void:
	if _chat_input_open:
		close_chat_log_input()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if skill_tree_panel != null and skill_tree_panel.visible and skill_constellation != null and bool(skill_constellation.get("_respec_armed")):
		skill_constellation.set("_respec_armed", false)
		skill_constellation.call("_sync_respec_controls")
		get_viewport().set_input_as_handled()
		return
	var other_open: bool = false
	for p in [stats_panel, system_stat_sheet_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, command_panel, skill_tree_panel, crafting_shelter_panel, villager_trade_panel, creature_finder_panel, guild_bounty_panel, creative_inventory_panel]:
		if p != null and p.visible:
			other_open = true
			break
	if (settings_panel != null and settings_panel.visible) or other_open:
		_close_all_panels()
	elif spyglass_inspector != null and spyglass_inspector.is_active:
		var esc_cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
		spyglass_inspector.set_active(false, esc_cam)
	else:
		open_settings_page("general")
	get_viewport().set_input_as_handled()


func _focus_first_control(root_node: Node) -> bool:
	for child in root_node.get_children():
		if child is Control and (child as Control).visible:
			if child is Button or child is OptionButton or child is HSlider or child is CheckBox or child is LineEdit:
				var skip: bool = child is BaseButton and (child as BaseButton).disabled
				if not skip and (child as Control).focus_mode != Control.FOCUS_NONE and (child as Control).is_inside_tree():
					(child as Control).grab_focus()
					return true
			if _focus_first_control(child):
				return true
	return false


func _animate_modal_open_and_focus(panel: Control, focus_control: bool = true) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var reduced: bool = settings_system != null and settings_system.reduced_motion
	if not reduced and DisplayServer.get_name() != "headless" and panel.is_inside_tree():
		panel.modulate.a = 0.0
		panel.scale = Vector2(0.96, 0.96)
		panel.pivot_offset = panel.size * 0.5
		var tw: Tween = panel.create_tween()
		tw.set_parallel(true)
		tw.tween_property(panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if focus_control:
		_focus_first_control(panel)


func _toggle_panel(target: PanelContainer) -> void:
	if target == settings_panel:
		if settings_panel != null and settings_panel.visible:
			_close_all_panels()
		else:
			open_settings_page("general")
		return
	var opening: bool = not target.visible
	_close_all_panels()
	target.visible = opening
	if esc_menu_backdrop != null:
		esc_menu_backdrop.color = Color(0.02, 0.03, 0.05, 0.42)
		esc_menu_backdrop.visible = opening
		if opening and target != null:
			move_child(esc_menu_backdrop, get_child_count() - 1)
			move_child(target, get_child_count() - 1)
			if modal_nav_strip != null:
				move_child(modal_nav_strip, get_child_count() - 1)
	_update_core_loop_visibility()
	if player != null:
		player.set_ui_blocking(opening)
	if opening:
		_refresh_modal_labels()
		if target == skill_tree_panel:
			_rebuild_skill_tree_ui()
			_animate_modal_open_and_focus(target, false)
			if skill_constellation != null:
				skill_constellation.focus_default()
		elif target != command_panel:
			_animate_modal_open_and_focus(target, true)
		else:
			_animate_modal_open_and_focus(target, false)


func open_settings_page(tab_id: String = "general") -> void:
	close_chat_log_input()
	_opened_settings_from_title = not game_started
	for p in [stats_panel, system_stat_sheet_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, command_panel, skill_tree_panel, crafting_shelter_panel, villager_trade_panel, creature_finder_panel, guild_bounty_panel, creative_inventory_panel]:
		if p != null:
			p.visible = false
	if _opened_settings_from_title and start_panel != null:
		start_panel.visible = false
		StarterMenuScript.sync_start_panel_backdrop(self)
	if esc_menu_backdrop != null:
		esc_menu_backdrop.visible = true
	if settings_panel != null:
		settings_panel.visible = true
	_update_core_loop_visibility()
	_reset_footer_confirms()
	select_settings_tab(tab_id)
	if _sync_settings_ui.is_valid():
		_sync_settings_ui.call()
	_rebuild_session_roster_ui()
	SettingsPanelScript.update_header_and_footer(self)
	if player != null:
		player.set_ui_blocking(true)
	if game_started and settings_system != null and settings_system.auto_pause_in_menu:
		if (crossplay == null or crossplay.network_mode == "OFFLINE_SOLO") and world != null and not world.is_paused:
			world.is_paused = true
			_paused_by_esc_menu = true
	if game_started and story_system != null:
		story_system.unlock_achievement("tinkerer_settings")
	if settings_panel != null:
		_animate_modal_open_and_focus(settings_panel, true)


func select_settings_tab(tab_id: String) -> void:
	SettingsPanelScript.select_tab(self, tab_id)


func _reset_footer_confirms() -> void:
	_confirm_reset_char = false
	_confirm_return_title = false
	_confirm_quit_game = false
	if _reset_char_btn != null:
		_reset_char_btn.text = "Reset Character"
	if _return_title_btn != null:
		_return_title_btn.text = "Return to Title"
	if _quit_game_btn != null:
		_quit_game_btn.text = "Quit Game"


func enqueue_banner_toast(title: String, subtitle: String = "", accent: Color = UITheme.COLOR_BRASS_BRIGHT) -> void:
	_banner_queue.append({"title": title, "subtitle": subtitle, "accent": accent})


func _close_all_panels() -> void:
	close_chat_log_input()
	for p in [stats_panel, system_stat_sheet_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel, crafting_shelter_panel, villager_trade_panel, creature_finder_panel, guild_bounty_panel, creative_inventory_panel]:
		if p != null:
			p.visible = false
	if radial_wheel != null and radial_wheel.visible:
		radial_wheel.close_wheel(false)
	if modal_nav_strip != null:
		modal_nav_strip.visible = false
	if esc_menu_backdrop != null:
		esc_menu_backdrop.visible = false
	_reset_footer_confirms()
	if _paused_by_esc_menu:
		if world != null:
			world.is_paused = false
		_paused_by_esc_menu = false
	if not game_started and _opened_settings_from_title:
		if start_panel != null:
			start_panel.visible = true
			StarterMenuScript.show_view(self, "title")
		_opened_settings_from_title = false
		if player != null:
			player.set_ui_blocking(true)
	elif player != null and game_started:
		player.set_ui_blocking(false)
	_update_core_loop_visibility()


func attach_job_crafting(system: JobCraftingSystem) -> void:
	job_crafting = system
	if crafting_shelter_panel == null:
		crafting_shelter_panel = CraftingAndShelterPanel.new()
		add_child(crafting_shelter_panel)
		crafting_shelter_panel.closed.connect(func():
			if player != null:
				player.set_ui_blocking(false)
		)
		crafting_shelter_panel.request_lift_station.connect(func(uid: String):
			if job_crafting != null:
				job_crafting.lift_workstation(uid)
		)
		crafting_shelter_panel.request_place_carried_station.connect(func(idx: int):
			if job_crafting != null and player != null:
				var fwd: Vector3 = -player.global_transform.basis.z
				fwd.y = 0.0
				if fwd.length() < 0.01:
					fwd = Vector3(0.0, 0.0, -1.0)
				job_crafting.place_carried_workstation(idx, player.global_position + fwd.normalized() * 3.0, player.rotation.y, world, world)
		)
		crafting_shelter_panel.request_place_shelter_piece.connect(func(piece_id: String):
			if job_crafting != null and player != null:
				var fwd2: Vector3 = -player.global_transform.basis.z
				fwd2.y = 0.0
				if fwd2.length() < 0.01:
					fwd2 = Vector3(0.0, 0.0, -1.0)
				job_crafting.place_shelter_piece(piece_id, player.global_position + fwd2.normalized() * 4.0, player.rotation.y, world, world, true)
		)
	crafting_shelter_panel.bind_system(system)
	crafting_shelter_panel.player_pos_provider = func() -> Vector3:
		return player.global_position if player != null else Vector3.ZERO
	crafting_shelter_panel.bind_extended_systems(smeltery_system, kinetics_system, thermo_system, water_flow_system, harvest_food_system, progression, combat)


func attach_extended_workshop_systems(
	p_smeltery: ModularSmelteryForgingSystem = null,
	p_kinetics: CreateKineticsSystem = null,
	p_thermo: ThermodynamicsAndFluxSystem = null,
	p_water: WaterFlowSystem = null,
	p_lore: LoreChronicleSystem = null,
	p_meditation: MeditationCultivationSystem = null
) -> void:
	if p_smeltery != null:
		smeltery_system = p_smeltery
	if p_kinetics != null:
		kinetics_system = p_kinetics
	if p_thermo != null:
		thermo_system = p_thermo
	if p_water != null:
		water_flow_system = p_water
	if p_lore != null:
		lore_chronicle_system = p_lore
	if p_meditation != null:
		meditation_system = p_meditation
	if crafting_shelter_panel != null:
		crafting_shelter_panel.bind_extended_systems(smeltery_system, kinetics_system, thermo_system, water_flow_system, harvest_food_system, progression, combat)
	if _gameplay_builder != null and _gameplay_builder.has_method("sync_temperature_pill"):
		_gameplay_builder.sync_temperature_pill(self)


func attach_guild_system(p_guild: GuildSystem) -> void:
	guild_system = p_guild
	if guild_bounty_panel == null:
		guild_bounty_panel = GuildBountyPanelScript.new()
		add_child(guild_bounty_panel)
		guild_bounty_panel.closed.connect(func():
			if player != null and game_started:
				player.set_ui_blocking(false)
		)
	guild_bounty_panel.progression = progression
	guild_bounty_panel.bind_system(guild_system, combat, job_crafting)


func open_guild_panel(npc_id: String = "") -> void:
	if guild_bounty_panel == null:
		if guild_system == null:
			guild_system = GuildSystem.new()
			add_child(guild_system)
		attach_guild_system(guild_system)
	_close_all_panels()
	guild_bounty_panel.open_panel(npc_id)
	if modal_nav_strip != null:
		modal_nav_strip.visible = true
	if player != null:
		player.set_ui_blocking(true)


func toggle_guild_panel() -> void:
	if guild_bounty_panel != null and guild_bounty_panel.visible:
		guild_bounty_panel.close_panel()
	else:
		open_guild_panel("")


func open_crafting_panel(station_uid: String = "") -> void:
	if crafting_shelter_panel == null:
		return
	_close_all_panels()
	crafting_shelter_panel.open_for_station(station_uid)
	if modal_nav_strip != null:
		modal_nav_strip.visible = true
	if player != null:
		player.set_ui_blocking(true)


func open_workshop_tab(tab_name: String, station_uid: String = "") -> void:
	if crafting_shelter_panel == null:
		return
	_close_all_panels()
	crafting_shelter_panel.open_to_tab(tab_name, station_uid)
	if modal_nav_strip != null:
		modal_nav_strip.visible = true
	if player != null:
		player.set_ui_blocking(true)


func toggle_crafting_panel() -> void:
	if crafting_shelter_panel == null:
		return
	if crafting_shelter_panel.visible:
		crafting_shelter_panel.close_panel()
	else:
		open_crafting_panel("")


func attach_villager_trades(system: VillagerTradeSystem) -> void:
	villager_trades = system
	if villager_trade_panel == null:
		villager_trade_panel = VillagerTradePanel.new()
		villager_trade_panel.anchor_left = 0.5
		villager_trade_panel.anchor_top = 0.5
		villager_trade_panel.anchor_right = 0.5
		villager_trade_panel.anchor_bottom = 0.5
		villager_trade_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		villager_trade_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		add_child(villager_trade_panel)
		villager_trade_panel.panel_closed.connect(func():
			if player != null and game_started:
				player.set_ui_blocking(false)
		)
	villager_trade_panel.bind_trade_system(system)
	if villager_trade_panel.has_method("bind_dialogue_system"):
		villager_trade_panel.call("bind_dialogue_system", dialogue_system)


func open_villager_trade_panel(npc_id: String) -> void:
	if villager_trade_panel == null:
		return
	_close_all_panels()
	villager_trade_panel.open_for_villager(npc_id)
	if player != null:
		player.set_ui_blocking(true)


func toggle_nearest_villager_trade(max_dist: float = 8.0) -> bool:
	if villager_trade_panel == null or villager_trades == null:
		return false
	if villager_trade_panel.visible:
		villager_trade_panel.close_panel()
		return false
	var ppos: Vector3 = player.global_position if player != null else Vector3.ZERO
	var best_id: String = ""
	var best_d: float = max_dist
	for v in villager_trades.get_all_villagers():
		var d: float = (v.get("pos", Vector3.ZERO) as Vector3).distance_to(ppos)
		if d <= best_d:
			best_d = d
			best_id = String(v.get("id", ""))
	if best_id.is_empty():
		return false
	open_villager_trade_panel(best_id)
	return true


func attach_spyglass(system: SpyglassInspector) -> void:
	spyglass_inspector = system
	if spyglass_overlay == null:
		spyglass_overlay = SpyglassOverlay.new()
		add_child(spyglass_overlay)
	spyglass_overlay.bind_inspector(system)


func ensure_creature_finder() -> CreatureFinderPanel:
	if creature_finder_panel == null:
		creature_finder_panel = CreatureFinderPanel.new()
		creature_finder_panel.visible = false
		add_child(creature_finder_panel)
		creature_finder_panel.beacon_selected.connect(func(info: Dictionary):
			var pos: Vector3 = info.get("position", info.get("pos", Vector3.ZERO)) as Vector3
			var lbl: String = String(info.get("name", info.get("species", "Target")))
			var is_sh: bool = bool(info.get("is_shiny", false))
			MinimapWidget.set_finder_beacon(pos, lbl, is_sh, String(info.get("id", "")))
			push_log("Finder Beacon set: %s" % lbl)
		)
		creature_finder_panel.beacon_cleared.connect(func():
			MinimapWidget.clear_finder_beacon()
			push_log("Finder Beacon cleared.")
		)
		creature_finder_panel.closed.connect(func():
			_close_all_panels()
		)
	if creature_finder_panel != null and world != null and player != null:
		creature_finder_panel.bind_context(world, player)
	return creature_finder_panel


func toggle_creature_finder() -> void:
	var panel: CreatureFinderPanel = ensure_creature_finder()
	if panel.visible:
		_close_all_panels()
	else:
		_close_all_panels()
		panel.refresh_scan()
		panel.visible = true
		if player != null:
			player.set_ui_blocking(true)


func _process(delta: float) -> void:
	if player == null or progression == null or combat == null or not game_started:
		return
	if dialogue_system != null:
		var allow_ambient: bool = settings_system != null and (settings_system.ambient_npc_chatter_enabled or settings_system.ambient_whispers_enabled)
		if allow_ambient:
			dialogue_system.tick_ambient_whispers(delta, player.current_region, player.ui_blocking_input)
	if minimap_panel != null and settings_system != null:
		var mm_node: Node = minimap_panel.find_child("MinimapWidget", true, false)
		if mm_node != null and "colorblind_mode" in mm_node:
			mm_node.set("colorblind_mode", settings_system.colorblind_mode)
	if modal_nav_strip != null:
		var show_nav: bool = game_started and not _is_cutscene_active() and (
			(crafting_shelter_panel != null and crafting_shelter_panel.visible)
			or (guild_bounty_panel != null and guild_bounty_panel.visible)
			or (map_panel != null and map_panel.visible)
			or (skill_tree_panel != null and skill_tree_panel.visible)
			or (creature_finder_panel != null and creature_finder_panel.visible)
			or (settings_panel != null and settings_panel.visible)
			or (stats_panel != null and stats_panel.visible)
			or (system_stat_sheet_panel != null and system_stat_sheet_panel.visible)
			or (journal_panel != null and journal_panel.visible)
			or (creative_inventory_panel != null and creative_inventory_panel.visible)
		)
		modal_nav_strip.visible = show_nav
	if spyglass_inspector != null and spyglass_inspector.is_active:
		if _has_open_modal_panel():
			spyglass_inspector.clear_target()
		else:
			var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
			var excl: Array = [player.get_rid()] if player != null else []
			spyglass_inspector.inspect_from_camera(cam, excl)
	_gameplay_builder.sync_frame(self, delta)


func _is_dialogue_playing() -> bool:
	return dialogue_system != null and dialogue_system.is_playing


func _is_cutscene_active() -> bool:
	return dialogue_system != null and dialogue_system.is_cutscene_active


func _has_open_modal_panel() -> bool:
	if not game_started or (start_panel != null and start_panel.visible):
		return true
	if world_creation_panel != null and world_creation_panel.visible:
		return true
	if loading_screen_overlay != null and loading_screen_overlay.visible:
		return true
	if radial_wheel != null and radial_wheel.visible:
		return true
	for p in [stats_panel, system_stat_sheet_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel, crafting_shelter_panel, villager_trade_panel, creature_finder_panel, guild_bounty_panel, creative_inventory_panel]:
		if p != null and p.visible:
			return true
	return false


func _update_core_loop_visibility() -> void:
	if loop_hud == null:
		return
	if core_loop == null or not core_loop.active or core_loop.completed or _has_open_modal_panel() or _is_cutscene_active():
		loop_hud.visible = false
		return
	if _tl_cluster != null:
		var tl_h: float = maxf(_tl_cluster.size.y, _tl_cluster.get_combined_minimum_size().y)
		var next_top: float = maxf(108.0, _tl_cluster.position.y + tl_h + 12.0)
		var min_h: float = loop_hud.get_combined_minimum_size().y
		var panel_h: float = 30.0 if loop_hud.is_collapsed() else (maxf(min_h, 168.0) if (loop_hud.upgrade_box != null and loop_hud.upgrade_box.visible) else clampf(min_h, 92.0, 112.0))
		loop_hud.offset_left = 14.0
		loop_hud.offset_right = 272.0
		loop_hud.offset_top = next_top
		loop_hud.offset_bottom = next_top + panel_h
	loop_hud.visible = true


func _sync_gameplay_hud_visibility() -> void:
	if game_started:
		if start_panel != null and start_panel.visible:
			start_panel.visible = false
		if world_creation_panel != null and world_creation_panel.visible:
			world_creation_panel.visible = false
	var cutscene_active: bool = _is_cutscene_active()
	var dialogue_playing: bool = _is_dialogue_playing()
	var menu_open: bool = (start_panel != null and start_panel.visible) or (world_creation_panel != null and world_creation_panel.visible) or (loading_screen_overlay != null and loading_screen_overlay.visible)
	var show_hud: bool = game_started and not cutscene_active and not menu_open
	var show_mm: bool = show_hud and (settings_system == null or settings_system.show_minimap)
	var show_xhair: bool = show_hud and (settings_system == null or settings_system.show_crosshair)
	var show_perf: bool = show_hud and (settings_system != null and settings_system.show_performance_stats)
	var is_java_pure: bool = hud_style in ["java_edition", "java_classic"]
	var is_minimal_style: bool = hud_style == "minimal"

	BillboardLabelHelper.set_global_suppressed(not show_hud)
	StarterMenuScript.sync_start_panel_backdrop(self)

	if _tl_cluster != null:
		_tl_cluster.visible = show_hud and not is_java_pure
	if vitals_panel != null:
		vitals_panel.visible = show_hud and not is_java_pure
	if esc_menu_btn != null:
		esc_menu_btn.visible = show_hud and not is_minimal_style
	if top_panel != null:
		top_panel.visible = show_hud and not is_minimal_style
	if hb_panel != null:
		hb_panel.visible = show_hud
	if bl_panel != null:
		bl_panel.visible = show_hud and not is_minimal_style
	if perf_stats_panel != null:
		perf_stats_panel.visible = show_perf
	if minimap_panel != null:
		minimap_panel.visible = show_mm
	if crosshair_label != null:
		crosshair_label.visible = show_xhair
	if _gameplay_builder != null:
		if _gameplay_builder._compass_bar != null:
			_gameplay_builder._compass_bar.visible = show_hud
		if _gameplay_builder._combat_overlay != null:
			_gameplay_builder._combat_overlay.visible = show_hud
		_gameplay_builder._sync_toast_panel_visibility(self, settings_system != null and settings_system.reduced_motion, cutscene_active or not show_hud)
	if not show_hud:
		close_chat_log_input()
		for node_ctrl: Control in [target_panel, interact_prompt_panel, banner_toast_panel, mobile_overlay, br_panel, radial_wheel, rich_tooltip, modal_nav_strip, tutorial_overlay, status_effects_strip]:
			if node_ctrl != null:
				node_ctrl.visible = false
	elif dialogue_playing and interact_prompt_panel != null:
		interact_prompt_panel.visible = false
	if (not game_started or menu_open) and subtitle_panel != null:
		subtitle_panel.visible = false
	_update_core_loop_visibility()


func _build_hud() -> void:
	_gameplay_builder.build_all(self)
	input_glyph_helper = InputGlyphHelper.new()

	radial_wheel = RadialQuickWheel.new()
	radial_wheel.name = "RadialQuickWheel"
	radial_wheel.visible = false
	radial_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	radial_wheel.set_glyph_helper(input_glyph_helper)
	radial_wheel.action_selected.connect(_on_radial_action_selected)
	add_child(radial_wheel)

	rich_tooltip = RichTooltipPanel.new()
	rich_tooltip.name = "RichTooltipPanel"
	rich_tooltip.visible = false
	add_child(rich_tooltip)

	_build_modal_nav_strip()


func _build_modal_nav_strip() -> void:
	modal_nav_strip = PanelContainer.new()
	modal_nav_strip.name = "UnifiedModalNavStrip"
	modal_nav_strip.visible = false
	modal_nav_strip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	modal_nav_strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	modal_nav_strip.offset_left = 0.0
	modal_nav_strip.offset_right = 0.0
	modal_nav_strip.offset_top = 8.0
	modal_nav_strip.offset_bottom = 44.0
	UITheme.style_panel(modal_nav_strip, true, UITheme.COLOR_BRASS, true, 8, 4)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	var nav_items: Array[Array] = [
		["Creative [E]", "creative"],
		["Stats [C]", "stats"],
		["Workshop [I]", "workshop"],
		["Journal [J]", "journal"],
		["Guild", "guild"],
		["Map [M]", "map"],
		["Skills [N]", "skills"],
		["Finder [F6]", "finder"],
		["Settings [Esc]", "settings"]
	]
	for item: Array in nav_items:
		var btn := Button.new()
		btn.text = String(item[0])
		btn.set_meta("compact_toggle", true)
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(0.0, 26.0)
		var target_id: String = String(item[1])
		btn.pressed.connect(func() -> void:
			UITheme.play_ui_sfx("click", btn)
			match target_id:
				"creative":
					toggle_creative_menu(true)
				"journal":
					_toggle_panel(journal_panel)
				"stats":
					toggle_system_stat_sheet()
				"workshop":
					toggle_crafting_panel()
				"guild":
					toggle_guild_panel()
				"map":
					_toggle_panel(map_panel)
				"skills":
					_toggle_panel(skill_tree_panel)
				"finder":
					toggle_creature_finder()
				"settings":
					open_settings_page("general")
		)
		UITheme.style_pill(btn, UITheme.COLOR_BRASS, UITheme.COLOR_SLATE, false, false, UITheme.RADIUS_SM)
		row.add_child(btn)
	modal_nav_strip.add_child(row)
	add_child(modal_nav_strip)


func _ensure_system_stat_sheet() -> SystemStatSheetPanel:
	if system_stat_sheet_panel == null:
		system_stat_sheet_panel = SystemStatSheetPanel.new()
		system_stat_sheet_panel.visible = false
		add_child(system_stat_sheet_panel)
		system_stat_sheet_panel.close_requested.connect(func() -> void:
			_close_all_panels()
		)
	var msys: Node = meditation_system if meditation_system != null else (player.meditation_system if player != null else null)
	system_stat_sheet_panel.bind_systems(player, progression, combat, harvest_food_system, guild_system, null, skill_tree, msys)
	return system_stat_sheet_panel


func attach_harvest_food_system(hfs: HarvestFoodAndPerfumeSystem, p_guild: GuildSystem = null, p_fruit: Node = null, p_meditation: Node = null) -> void:
	harvest_food_system = hfs
	if p_guild != null:
		attach_guild_system(p_guild)
	if p_meditation is MeditationCultivationSystem:
		meditation_system = p_meditation as MeditationCultivationSystem
	var panel: SystemStatSheetPanel = _ensure_system_stat_sheet()
	panel.bind_systems(player, progression, combat, harvest_food_system, guild_system, p_fruit, skill_tree, p_meditation)
	if crafting_shelter_panel != null:
		crafting_shelter_panel.bind_extended_systems(smeltery_system, kinetics_system, thermo_system, water_flow_system, harvest_food_system, progression, combat)


func ensure_creative_inventory() -> CreativeInventoryPanel:
	if creative_inventory_panel == null:
		creative_inventory_panel = CreativeInventoryPanel.new()
		add_child(creative_inventory_panel)
		creative_inventory_panel.setup(self)
	return creative_inventory_panel


func toggle_creative_menu(force_open: bool = false) -> void:
	var panel: CreativeInventoryPanel = ensure_creative_inventory()
	if panel.visible and not force_open:
		_close_all_panels()
		return
	_close_all_panels()
	panel.open_panel()
	if story_system != null:
		story_system.unlock_achievement("taking_inventory")
	if esc_menu_backdrop != null:
		esc_menu_backdrop.color = Color(0.02, 0.03, 0.05, 0.42)
		esc_menu_backdrop.visible = true
		move_child(esc_menu_backdrop, get_child_count() - 1)
		move_child(panel, get_child_count() - 1)
	if modal_nav_strip != null:
		modal_nav_strip.visible = true
		move_child(modal_nav_strip, get_child_count() - 1)
	if player != null:
		player.set_ui_blocking(true)
	_update_core_loop_visibility()


func toggle_system_stat_sheet() -> void:
	var panel: SystemStatSheetPanel = _ensure_system_stat_sheet()
	if panel.visible:
		_close_all_panels()
		return
	_close_all_panels()
	if story_system != null:
		story_system.unlock_achievement("taking_inventory")
	panel.refresh()
	panel.visible = true
	if modal_nav_strip != null:
		modal_nav_strip.visible = true
		move_child(modal_nav_strip, get_child_count() - 1)
	if player != null:
		player.set_ui_blocking(true)
	_update_core_loop_visibility()


func _on_radial_action_selected(action_id: String) -> void:
	match action_id:
		"workshop":
			open_crafting_panel("")
		"journeymap":
			_toggle_panel(map_panel)
		"spyglass":
			if spyglass_inspector != null:
				var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
				spyglass_inspector.toggle(cam)
		"creature_finder":
			toggle_creature_finder()
		"skill_constellation":
			_toggle_panel(skill_tree_panel)
		"soul_orb_storage":
			_toggle_panel(stats_panel)
		"summon_boat":
			if world != null and world.has_method("summon_player_boat"):
				var lvl_b: int = int(progression.level) if progression != null else 1
				var g_b: int = int(progression.gold_pounds) if progression != null else 0
				var chosen: String = "skiff"
				for cand in ["galleon", "brigantine", "sloop", "skiff"]:
					if BoatController.is_tier_unlocked(cand, lvl_b, g_b):
						chosen = cand
						break
				world.call("summon_player_boat", chosen, lvl_b, g_b)
				push_log("Summoned [%s] at the Harbor Pier!" % chosen.capitalize())
			else:
				push_log("Summoning vessel unavailable.")
		"voice_emote":
			if dialogue_system != null and settings_system != null:
				if dialogue_system.has_method("preview_player_voice"):
					dialogue_system.call("preview_player_voice", settings_system.player_voice_profile)
	if player != null and not _has_open_modal_panel():
		player.set_ui_blocking(false)


func _build_subtitle_bar() -> void:
	subtitle_panel = PanelContainer.new()
	subtitle_panel.name = "NarrativeDialoguePanel"
	subtitle_panel.visible = false
	subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	subtitle_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	subtitle_panel.offset_left = -268.0
	subtitle_panel.offset_right = 268.0
	subtitle_panel.offset_bottom = -132.0
	subtitle_panel.offset_top = -236.0
	subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var dlg_v := VBoxContainer.new()
	dlg_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_v.add_theme_constant_override("separation", 6)
	dlg_v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hdr_row := HBoxContainer.new()
	hdr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	subtitle_speaker_badge = PanelContainer.new()
	subtitle_speaker_badge.name = "DialogueSpeakerNameplate"
	subtitle_speaker_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_speaker_badge.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(Color(0.12, 0.10, 0.06, 0.96), UITheme.COLOR_BRASS_BRIGHT, 1, UITheme.RADIUS_SM, 10, 3)
	)
	subtitle_speaker_label = Label.new()
	subtitle_speaker_label.name = "DialogueSpeakerLabel"
	subtitle_speaker_label.text = "CHRONICLER"
	UITheme.apply_display_font(subtitle_speaker_label, 13, UITheme.COLOR_BRASS_BRIGHT)
	subtitle_speaker_badge.add_child(subtitle_speaker_label)
	hdr_row.add_child(subtitle_speaker_badge)

	subtitle_meta_label = Label.new()
	subtitle_meta_label.name = "DialogueMetaLabel"
	subtitle_meta_label.text = "Taros Chronicle"
	subtitle_meta_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	subtitle_meta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_bold_font(subtitle_meta_label, 11, UITheme.COLOR_BRASS_BRIGHT.lerp(Color.WHITE, 0.25))
	hdr_row.add_child(subtitle_meta_label)
	dlg_v.add_child(hdr_row)

	subtitle_label = Label.new()
	subtitle_label.name = "DialogueBodyLabel"
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.clip_text = false
	subtitle_label.custom_minimum_size = Vector2(500.0, 38.0)
	subtitle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle_label.add_theme_font_size_override("font_size", 14)
	subtitle_label.add_theme_color_override("font_color", Color("#F6EFE0"))
	UITheme.apply_hud_shadow(subtitle_label)
	dlg_v.add_child(subtitle_label)

	subtitle_choices_box = GridContainer.new()
	subtitle_choices_box.name = "DialogueChoicesContainer"
	subtitle_choices_box.columns = 2
	subtitle_choices_box.visible = false
	subtitle_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_choices_box.add_theme_constant_override("h_separation", 8)
	subtitle_choices_box.add_theme_constant_override("v_separation", 6)
	dlg_v.add_child(subtitle_choices_box)

	subtitle_prompt_label = Label.new()
	subtitle_prompt_label.name = "DialoguePromptLabel"
	subtitle_prompt_label.text = "[Space] Continue  ·  [Esc] Skip"
	subtitle_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_bold_font(subtitle_prompt_label, 10, UITheme.COLOR_TEXT_SECONDARY)
	dlg_v.add_child(subtitle_prompt_label)

	subtitle_panel.add_child(dlg_v)
	add_child(subtitle_panel)


func _focus_dialogue_camera_for_npc(npc_id: String) -> void:
	if player == null or not player.has_method("set_dialogue_camera_focus"):
		return
	if player.has_method("is_dialogue_camera_focus_active") and bool(player.call("is_dialogue_camera_focus_active")):
		return
	if world != null and "npcs" in world:
		for npc_entry in world.npcs:
			if npc_entry is Dictionary and String((npc_entry as Dictionary).get("id", "")) == npc_id:
				var npos: Variant = (npc_entry as Dictionary).get("pos", null)
				if npos is Vector3:
					player.set_dialogue_camera_focus(npos as Vector3)
					return


func _clear_dialogue_choices() -> void:
	_active_dialogue_npc_id = ""
	_active_dialogue_speaker = ""
	_active_dialogue_choices.clear()
	_dialogue_choice_buttons.clear()
	if subtitle_choices_box != null:
		for ch in subtitle_choices_box.get_children():
			ch.queue_free()
		subtitle_choices_box.visible = false
	if subtitle_panel != null:
		subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _populate_dialogue_choices(npc_id: String, speaker: String) -> void:
	_clear_dialogue_choices()
	if dialogue_system == null or subtitle_choices_box == null or not dialogue_system.has_method("get_npc_dialogue_choices"):
		return
	var active_perf_id: String = harvest_food_system.active_perfume_id if harvest_food_system != null else ""
	var choices: Array[Dictionary] = dialogue_system.get_npc_dialogue_choices(npc_id, lore_chronicle_system, active_perf_id)
	if choices.is_empty():
		return
	_active_dialogue_npc_id = npc_id
	_active_dialogue_speaker = speaker
	_active_dialogue_choices = choices
	var hc: bool = settings_system != null and settings_system.high_contrast_hud
	for ch_dict: Dictionary in choices:
		var cid: String = String(ch_dict.get("id", ""))
		var clabel: String = String(ch_dict.get("label", cid.capitalize()))
		var btn := Button.new()
		btn.name = "DialogueChoice_%s" % cid
		btn.text = clabel
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(220.0, 32.0)
		btn.set_meta("compact_toggle", true)
		btn.set_meta("choice_id", cid)
		btn.add_theme_font_size_override("font_size", 12)
		var variant := "primary" if cid == "service" else ("emerald" if cid == "affinity" else ("danger" if cid == "leave" else "secondary"))
		UITheme.style_button(btn, variant, hc, 0.0)
		btn.pressed.connect(func() -> void:
			UITheme.play_ui_sfx("click", btn)
			select_dialogue_choice(cid)
		)
		subtitle_choices_box.add_child(btn)
		_dialogue_choice_buttons.append(btn)
	subtitle_choices_box.visible = true
	if subtitle_panel != null:
		subtitle_panel.mouse_filter = Control.MOUSE_FILTER_STOP


func select_dialogue_choice(choice_id: String) -> Dictionary:
	var chosen: Dictionary = {}
	for ch_dict: Dictionary in _active_dialogue_choices:
		if String(ch_dict.get("id", "")) == choice_id:
			chosen = ch_dict
			break
	if chosen.is_empty():
		return {}
	var reply: String = String(chosen.get("reply_text", ""))
	var aff_delta: int = int(chosen.get("affinity_delta", 0))
	var action_id: String = String(chosen.get("action", ""))
	var npc_id_copy: String = _active_dialogue_npc_id
	var speaker_copy: String = _active_dialogue_speaker

	if aff_delta != 0:
		if story_system != null and progression != null and story_system.has_method("shift_race_favorability"):
			story_system.shift_race_favorability(progression.race_name, aff_delta)
		var bonus_pct: int = int(chosen.get("affinity_bonus_pct", 0))
		if bonus_pct > 0:
			push_log("%s appreciated your fragrance (+%d%% Affinity, +%d Favor)." % [speaker_copy if not speaker_copy.is_empty() else "Resident", bonus_pct, aff_delta])
		else:
			push_log("%s warmed to you (+%d Favor)." % [speaker_copy if not speaker_copy.is_empty() else "Resident", aff_delta])

	if action_id == "close":
		_clear_dialogue_choices()
		if dialogue_system != null:
			dialogue_system.queue.clear()
			dialogue_system.stop_voice()
			dialogue_system.is_playing = false
			dialogue_system.is_cutscene_active = false
		if subtitle_panel != null:
			subtitle_panel.visible = false
		if player != null and player.has_method("clear_dialogue_camera_focus"):
			player.clear_dialogue_camera_focus()
		_sync_gameplay_hud_visibility()
		return chosen

	if subtitle_label != null and not reply.is_empty():
		subtitle_label.text = "\"%s\"" % reply
	if dialogue_system != null and dialogue_system.has_method("play_npc_interaction_voice"):
		dialogue_system.play_npc_interaction_voice(npc_id_copy, "", "greet")

	match action_id:
		"open_guild":
			_clear_dialogue_choices()
			if player != null and player.has_method("clear_dialogue_camera_focus"):
				player.clear_dialogue_camera_focus()
			open_guild_panel(npc_id_copy)
		"open_merchant":
			_clear_dialogue_choices()
			if player != null and player.has_method("clear_dialogue_camera_focus"):
				player.clear_dialogue_camera_focus()
			open_station("merchant")
		"open_workshop":
			_clear_dialogue_choices()
			if player != null and player.has_method("clear_dialogue_camera_focus"):
				player.clear_dialogue_camera_focus()
			open_crafting_panel("")

	return chosen


func _build_starter_menu() -> void:
	StarterMenuScript.build(self)


func _enforce_min_hit_targets(node: Node) -> void:
	if node == skill_constellation:
		return
	if node is Button:
		var b: Button = node as Button
		if not b.has_meta("compact_toggle"):
			b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
	elif node is OptionButton:
		(node as OptionButton).custom_minimum_size.y = maxf((node as OptionButton).custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
	elif node is LineEdit:
		(node as LineEdit).custom_minimum_size.y = maxf((node as LineEdit).custom_minimum_size.y, float(UITheme.MIN_TARGET_PX))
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

	for p in [top_panel, bl_panel, vitals_panel, minimap_panel, perf_stats_panel]:
		UITheme.style_minimal_hud_card(p, UITheme.COLOR_BRASS, hc, 7, 5)
	if br_panel != null:
		var log_sb := StyleBoxFlat.new()
		log_sb.bg_color = Color(0.03, 0.04, 0.07, 0.62)
		log_sb.border_color = Color(0.78, 0.61, 0.24, 0.35)
		log_sb.border_width_left = 2
		log_sb.set_corner_radius_all(3)
		log_sb.content_margin_left = 8.0
		log_sb.content_margin_right = 8.0
		log_sb.content_margin_top = 5.0
		log_sb.content_margin_bottom = 5.0
		br_panel.add_theme_stylebox_override("panel", log_sb)
	if hb_panel != null:
		hb_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	StarterMenuScript.sync_start_panel_backdrop(self)
	for modal_p in [stats_panel, forge_panel, cauldron_panel, merchant_panel, map_panel, journal_panel, settings_panel, command_panel, skill_tree_panel, target_panel, interact_prompt_panel, subtitle_panel]:
		UITheme.style_panel(modal_p, true, UITheme.COLOR_BRASS, hc, 14, 12)
	if target_panel != null:
		UITheme.style_minimal_hud_card(target_panel, UITheme.COLOR_CRIMSON_BRIGHT, hc, 10, 6)
	_style_pills_and_bars(hc)
	_style_named_buttons(hc)
	_propagate_theme_to_children(hc)


func _style_pills_and_bars(hc: bool) -> void:
	if sequence_crest_panel != null:
		UITheme.style_pill(sequence_crest_panel, UITheme.COLOR_VIOLET, UITheme.COLOR_OBSIDIAN, hc, true, 6)
	if aura_pill_panel != null:
		UITheme.style_pill(aura_pill_panel, UITheme.COLOR_EMERALD, UITheme.COLOR_OBSIDIAN, hc, false, 6)
	if weather_pill_panel != null and not _last_weather_crisis_state:
		UITheme.style_pill(weather_pill_panel, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 6)
	if _mp_status_panel != null:
		UITheme.style_pill(_mp_status_panel, UITheme.COLOR_CYAN, UITheme.COLOR_OBSIDIAN, hc, false, 8)
	if stat_points_badge != null:
		UITheme.style_pill(stat_points_badge, UITheme.COLOR_BRASS_BRIGHT, UITheme.COLOR_ELEVATED, hc, true, 6)
	if stat_points_badge_lbl != null:
		stat_points_badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_BRASS_BRIGHT)
	if banner_toast_panel != null:
		UITheme.style_panel(banner_toast_panel, true, UITheme.COLOR_BRASS_BRIGHT, hc, 12, 8)
	if hp_ghost_bar != null:
		UITheme.style_progress_bar(hp_ghost_bar, Color("#F5D882"), UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(hp_bar, UITheme.COLOR_RPG_HP, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if hp_bar != null and hp_ghost_bar != null:
		hp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	UITheme.style_progress_bar(spirit_bar, UITheme.COLOR_RPG_SP, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(stamina_bar, UITheme.COLOR_RPG_ST, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if target_health_ghost_bar != null:
		UITheme.style_progress_bar(target_health_ghost_bar, Color("#F5D882"), UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	UITheme.style_progress_bar(target_health_bar, UITheme.COLOR_RPG_HP, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)
	if target_health_bar != null and target_health_ghost_bar != null:
		target_health_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	if target_posture_bar != null:
		UITheme.style_progress_bar(target_posture_bar, UITheme.COLOR_RPG_ST, UITheme.COLOR_OBSIDIAN, UITheme.COLOR_BRASS, hc)


func _style_named_buttons(hc: bool) -> void:
	for cbtn: Button in _modal_close_buttons:
		if cbtn != null:
			UITheme.style_button(cbtn, "danger", hc, float(UITheme.MIN_TARGET_PX))
	_enforce_min_hit_targets(self)
	if esc_menu_btn != null:
		UITheme.style_pill(esc_menu_btn, UITheme.COLOR_BRASS, UITheme.COLOR_OBSIDIAN, hc, false, 6)
	# Preserve Java Edition Title button visual polish
	if _title_continue_btn != null:
		UITheme.style_java_button(_title_continue_btn, hc, 400.0, "primary")
	for tbtn: Button in [_title_tutorial_btn, _title_new_btn]:
		if tbtn != null:
			UITheme.style_java_button(tbtn, hc, 400.0, "standard")
	for sbtn: Button in [_title_settings_btn, _title_credits_btn, _title_mp_btn]:
		if sbtn != null:
			UITheme.style_java_button(sbtn, hc, 196.0, "standard")
	if _title_quit_btn != null:
		UITheme.style_java_button(_title_quit_btn, hc, 196.0, "danger")
	for ibtn: Button in [_title_voice_icon_btn, _title_accessibility_icon_btn]:
		if ibtn != null:
			UITheme.style_java_button(ibtn, hc, 44.0, "icon")
	var btn_styles: Array[Array] = [
		[_creator_enter_btn, "primary", 0.0],
		[_creator_back_btn, "secondary", 136.0], [_creator_randomize_btn, "secondary", 0.0],
		[_mp_host_btn, "primary", 0.0],
		[_mp_join_btn, "arcane", 0.0], [_mp_copy_btn, "secondary", 108.0],
		[_mp_disconnect_btn, "danger", 0.0], [_mp_enter_world_btn, "emerald", 0.0],
		[_mp_back_btn, "secondary", 136.0], [_resume_menu_btn, "primary", 0.0],
		[_save_world_btn, "emerald", 0.0], [_reset_char_btn, "secondary", 0.0],
		[_return_title_btn, "secondary", 0.0], [_quit_game_btn, "danger", 0.0],
		[_settings_close_x_btn, "danger", 44.0]
	]
	for spec: Array in btn_styles:
		var btn: Button = spec[0] as Button
		if btn != null:
			UITheme.style_button(btn, String(spec[1]), hc, float(spec[2]))
	for row_card: PanelContainer in _mp_unimplemented_cards:
		if row_card != null:
			UITheme.style_panel(row_card, false, UITheme.COLOR_TEXT_DISABLED, hc, 8, 6)
	for badge_lbl: Label in _mp_unimplemented_badges:
		if badge_lbl != null:
			badge_lbl.add_theme_color_override("font_color", UITheme.COLOR_PARCHMENT if hc else UITheme.COLOR_TEXT_DISABLED)


func _propagate_theme_to_children(hc: bool) -> void:
	if _male_toggle_btn != null and _female_toggle_btn != null:
		StarterMenuScript.sync_body_type_pills(self)
	if not _creator_tab_buttons.is_empty():
		StarterMenuScript.sync_creator_tab_pills(self)
	if world_creation_panel != null:
		world_creation_panel.apply_theme_tokens(hc)
	if not _settings_tab_buttons.is_empty():
		SettingsPanelScript.select_tab(self, _active_settings_tab)
	_rebuild_waygate_buttons()
	_rebuild_session_roster_ui()
	_last_active_hotbar_slot = -1
	_last_skill_ready_states.clear()
	_gameplay_builder.invalidate_caches()
	if loop_hud != null and loop_hud.has_method("apply_theme_tokens"):
		loop_hud.apply_theme_tokens(hc)
	for card in [start_asset_card, forge_asset_card, merchant_weapon_card, merchant_hook_card, merchant_armor_card, cauldron_asset_card, stats_asset_card]:
		if card != null:
			card.set_high_contrast(hc)
	if skill_constellation != null:
		skill_constellation.call("_apply_theme_tokens")
		skill_constellation.refresh()


func refresh_title_menu_state() -> void:
	StarterMenuScript.refresh_title_state(self)


func _refresh_mp_hub_state() -> void:
	StarterMenuScript.refresh_mp_state(self)


func _confirm_starter_menu() -> void:
	StarterMenuScript.confirm_starter(self)


func _return_to_title_screen() -> void:
	StarterMenuScript.return_to_title(self)


func _play_teleport_flash() -> void:
	if teleport_flash == null:
		return
	var peak: float = 0.22 if (settings_system != null and settings_system.reduced_motion) else 0.72
	teleport_flash.color = Color(0.28, 0.88, 1.0, peak)
	var tw: Tween = create_tween()
	tw.tween_property(teleport_flash, "color:a", 0.0, 0.45)


func _rebuild_waygate_buttons() -> void:
	MapPanelScript.rebuild_waygate_buttons(self)


func _refresh_minimap_texture() -> void:
	MapPanelScript.refresh_minimap_texture(self)


func _refresh_map_info_text() -> void:
	MapPanelScript.refresh_map_info_text(self)


func _refresh_modal_labels() -> void:
	StationPanelsScript.refresh_modal_labels(self)


func _rebuild_session_roster_ui() -> void:
	SettingsPanelScript.rebuild_session_roster(self)


func _apply_settings_now() -> void:
	if settings_system != null:
		settings_system.apply_all(player, world, optimizer, dialogue_system, crossplay)


func _input(event: InputEvent) -> void:
	if tutorial_overlay != null:
		tutorial_overlay.notify_input_event(event)
	if _pad_rebind_action == "" or settings_system == null:
		return
	SettingsPanelScript.handle_rebind_input(self, event)


func attach_tutorial_system(sys: TutorialModeSystem) -> void:
	tutorial_system = sys
	if tutorial_overlay == null:
		tutorial_overlay = TutorialHudOverlay.new()
		tutorial_overlay.name = "TutorialHudOverlay"
		add_child(tutorial_overlay)
	tutorial_overlay.bind_tutorial_system(tutorial_system)
	if loop_hud != null:
		loop_hud.tutorial_system = sys


func start_tutorial_mode() -> void:
	if tutorial_system == null:
		var sys := TutorialModeSystem.new()
		sys.name = "TutorialModeSystem"
		add_child(sys)
		sys.setup(settings_system, dialogue_system, null)
		attach_tutorial_system(sys)
	_confirm_starter_menu()
	if tutorial_system != null:
		tutorial_system.start_tutorial(true)
	if tutorial_overlay != null:
		tutorial_overlay.refresh()


func skip_tutorial_mode() -> void:
	if tutorial_system != null:
		tutorial_system.skip_tutorial(true)


func is_tutorial_active() -> bool:
	return tutorial_system != null and tutorial_system.is_active()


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
		[stats_panel, 280.0, 290.0], [forge_panel, 260.0, 220.0],
		[cauldron_panel, 270.0, 190.0], [merchant_panel, 295.0, 245.0],
		[map_panel, 310.0, 270.0], [journal_panel, 360.0, 275.0]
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
	skill_tree_panel.offset_left = -580.0
	skill_tree_panel.offset_right = 580.0
	skill_tree_panel.offset_top = -320.0
	skill_tree_panel.offset_bottom = 320.0

	skill_constellation = SkillTreeConstellationScript.new()
	skill_constellation.setup(skill_tree, progression, settings_system)
	skill_constellation.close_requested.connect(_close_all_panels)
	skill_constellation.status_message.connect(push_log)
	skill_tree_panel.add_child(skill_constellation)
	add_child(skill_tree_panel)


func _rebuild_skill_tree_ui() -> void:
	if skill_constellation == null:
		return
	skill_constellation.set_creative_mode(is_creative_hud_mode())
	skill_constellation.refresh()


func _exit_tree() -> void:
	Item3DViewportCard.clear_viewport_pool()


class MinimapChevronOverlay extends Control:
	var heading_dir: Vector2 = Vector2(0.0, -1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if c.x <= 1.0 or c.y <= 1.0:
			return
		var fwd: Vector2 = heading_dir.normalized() if heading_dir.length_squared() > 0.0001 else Vector2(0.0, -1.0)
		var right: Vector2 = Vector2(-fwd.y, fwd.x)
		var tip: Vector2 = c + fwd * 8.0
		var left_wing: Vector2 = c - fwd * 4.5 - right * 5.0
		var notch: Vector2 = c - fwd * 2.0
		var right_wing: Vector2 = c - fwd * 4.5 + right * 5.0
		draw_colored_polygon(PackedVector2Array([tip, left_wing, notch, right_wing]), Color(1.0, 0.92, 0.62, 0.96))
		draw_polyline(PackedVector2Array([tip, left_wing, notch, right_wing, tip]), Color(0.07, 0.08, 0.10, 0.96), 1.4, true)
