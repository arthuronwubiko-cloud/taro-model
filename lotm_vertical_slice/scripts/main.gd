extends Node3D

## Root orchestrator for Legends of the Taros: The Day Has Come (Godot 4.3+ Vertical Slice).

var hardware_scaler: HardwareScaler
var low_spec_optimizer: LowSpecMemoryAndHDDOptimizer
var online_crossplay: OnlineCrossplayAndMobileSystem
var progression: ProgressionSystem
var combat_and_crafting: CombatAndCraftingSystem
var racial_abilities: RacialAbilityController
var teleport_system: TeleportSystem
var dialogue_system: DialogueAndVoiceSystem
var story_system: StoryAndFactionSystem
var settings_system: SettingsSystem
var command_system: CommandSystem
var aura_haki: AuraHakiSystem
var fruit_system: FruitPowerSystem
var job_crafting: JobCraftingSystem
var villager_trades: VillagerTradeSystem
var skill_tree: SkillTreeSystem
var world_manager: WorldManager
var player: PlayerController
var core_loop: CoreLoopSystem
var combat_feedback: CombatFeedbackSystem
var release_diagnostics: ReleaseDiagnostics
var weather_system: WeatherCrisisSystem
var sleep_system: SleepAndInsomniaSystem
var spyglass_inspector: SpyglassInspector
var creature_storage: CreatureStorageSystem
var _remote_player_nodes: Dictionary = {}
var _handled_network_nonces: Dictionary = {}
var hud: HUDController
var save_manager: SaveManager
var audio_manager: AudioManager
var tutorial_system: TutorialModeSystem = null
var tutorial_proving_grounds: TutorialProvingGrounds = null
var vr_xr_manager: VRXRManager = null
var water_flow_system: WaterFlowSystem = null
var thermodynamics_system: ThermodynamicsAndFluxSystem = null
var guild_system: GuildSystem = null
var modular_smeltery_system: ModularSmelteryForgingSystem = null
var create_kinetics_system: CreateKineticsSystem = null
var meditation_system: MeditationCultivationSystem = null
var harvest_food_system: HarvestFoodAndPerfumeSystem = null

func _ready() -> void:
	randomize()
	if SmokeAutoplay.requested():
		var smoke := SmokeAutoplay.new()
		smoke.name = "SmokeAutoplay"
		smoke.main_node = self
		add_child(smoke)

	hardware_scaler = HardwareScaler.new()
	hardware_scaler.name = "HardwareScaler"
	add_child(hardware_scaler)

	low_spec_optimizer = LowSpecMemoryAndHDDOptimizer.new()
	low_spec_optimizer.name = "LowSpecMemoryAndHDDOptimizer"
	add_child(low_spec_optimizer)

	online_crossplay = OnlineCrossplayAndMobileSystem.new()
	online_crossplay.name = "OnlineCrossplayAndMobileSystem"
	add_child(online_crossplay)
	online_crossplay.authoritative_player_state.connect(_on_authoritative_player_state)
	online_crossplay.player_left_world.connect(_remove_remote_player_proxy)
	online_crossplay.authorized_combat_action.connect(_on_authorized_combat_action)
	online_crossplay.authorized_world_edit.connect(_on_authorized_world_edit)

	progression = ProgressionSystem.new()
	progression.name = "ProgressionSystem"
	add_child(progression)

	combat_and_crafting = CombatAndCraftingSystem.new()
	combat_and_crafting.name = "CombatAndCraftingSystem"
	add_child(combat_and_crafting)

	racial_abilities = RacialAbilityController.new()
	racial_abilities.name = "RacialAbilityController"
	add_child(racial_abilities)

	teleport_system = TeleportSystem.new()
	teleport_system.name = "TeleportSystem"
	add_child(teleport_system)

	dialogue_system = DialogueAndVoiceSystem.new()
	dialogue_system.name = "DialogueAndVoiceSystem"
	add_child(dialogue_system)

	story_system = StoryAndFactionSystem.new()
	story_system.name = "StoryAndFactionSystem"
	add_child(story_system)

	settings_system = SettingsSystem.new()
	settings_system.name = "SettingsSystem"
	add_child(settings_system)

	command_system = CommandSystem.new()
	command_system.name = "CommandSystem"
	add_child(command_system)

	aura_haki = AuraHakiSystem.new()
	aura_haki.name = "AuraHakiSystem"
	add_child(aura_haki)

	fruit_system = FruitPowerSystem.new()
	fruit_system.name = "FruitPowerSystem"
	fruit_system.aura_haki = aura_haki
	add_child(fruit_system)

	job_crafting = JobCraftingSystem.new()
	job_crafting.name = "JobCraftingSystem"
	job_crafting.combat_and_crafting = combat_and_crafting
	job_crafting.progression = progression
	add_child(job_crafting)

	skill_tree = SkillTreeSystem.new()
	skill_tree.name = "SkillTreeSystem"
	add_child(skill_tree)

	# Initialize starting identity
	var identity := GameCatalog.random_cultural_identity("Yoruba")
	var race := GameCatalog.roll_weighted_race()
	progression.apply_character_profile({
		"name": identity["name"],
		"culture": identity["culture"],
		"attire": identity["attire"],
		"race": race["name"],
		"hp_bonus": race["hp_bonus"],
		"spirit_bonus": race["spirit_bonus"],
		"pathway": "Unawakened Mortal",
		"line_of_work": "Blacksmith"
	})
	racial_abilities.set_character_race(String(race["name"]))

	world_manager = WorldManager.new()
	world_manager.name = "WorldManager"
	add_child(world_manager)
	world_manager.setup(low_spec_optimizer, teleport_system, settings_system)
	if world_manager.world_env and world_manager.world_env.environment:
		hardware_scaler.apply_environment_tuning(world_manager.world_env.environment)

	var nav_mgr := WorldNavigationManager.new()
	nav_mgr.name = "WorldNavigationManager"
	add_child(nav_mgr)
	nav_mgr.build_region_from_world(world_manager, 72.0, 6.0)

	var player_scene := ResourceLoader.load("res://scenes/entities/Player.tscn") as PackedScene if ResourceLoader.exists("res://scenes/entities/Player.tscn") else null
	player = (player_scene.instantiate() as PlayerController) if player_scene != null else PlayerController.new()
	player.name = "Player"
	var spawn_y: float = maxf(world_manager.get_terrain_height(0.0, 6.0), 0.0) + 0.05 if world_manager != null else 0.05
	player.position = Vector3(0.0, spawn_y, 6.0)
	player.velocity = Vector3.ZERO
	player.is_flying = false
	add_child(player)
	player.setup(progression, combat_and_crafting, racial_abilities, world_manager, online_crossplay, teleport_system, story_system, dialogue_system, aura_haki, skill_tree)

	weather_system = WeatherCrisisSystem.new()
	weather_system.name = "WeatherCrisisSystem"
	add_child(weather_system)
	world_manager.weather_system = weather_system
	player.weather_system = weather_system
	weather_system.setup(world_manager, player, low_spec_optimizer, settings_system)

	sleep_system = SleepAndInsomniaSystem.new()
	sleep_system.name = "SleepAndInsomniaSystem"
	add_child(sleep_system)
	world_manager.sleep_system = sleep_system

	# Open sunlit South-East Courtyard Promenade (X=13..29, Z=43..53): 100% clear of buildings, stalls, spires & ocean
	var aqueduct_origin := Vector3i(6, 0, 21)
	water_flow_system = WaterFlowSystem.new()
	water_flow_system.name = "WaterFlowSystem"
	add_child(water_flow_system)
	water_flow_system.build_dawnlight_town_aqueduct(aqueduct_origin)
	water_flow_system.build_water_channel_visuals(world_manager)

	thermodynamics_system = ThermodynamicsAndFluxSystem.new()
	thermodynamics_system.name = "ThermodynamicsAndFluxSystem"
	thermodynamics_system.set_water_flow_system(water_flow_system)
	add_child(thermodynamics_system)
	var aqueduct_turbine_pos: Vector3 = water_flow_system.cell_to_world_center(aqueduct_origin + Vector3i(2, 0, 0))
	thermodynamics_system.register_flux_node("town_hydro_dynamo", "hydro_kinetic_dynamo", aqueduct_turbine_pos)
	thermodynamics_system.register_flux_node("town_energy_cell", "thermal_energy_cell", aqueduct_turbine_pos + Vector3(0.0, 0.0, 3.0))
	thermodynamics_system.connect_fluxduct("town_hydro_dynamo", "town_energy_cell", 200.0)

	guild_system = GuildSystem.new()
	guild_system.name = "GuildSystem"
	add_child(guild_system)
	guild_system.register_member(String(identity["name"]))

	modular_smeltery_system = ModularSmelteryForgingSystem.new()
	modular_smeltery_system.name = "ModularSmelteryForgingSystem"
	modular_smeltery_system.set_water_flow_system(water_flow_system)
	add_child(modular_smeltery_system)
	modular_smeltery_system.add_fuel("coal", 1.0)
	var smeltery_pos := Vector3(29.5, 0.0, 47.0)
	var smeltery_candidates: Array[Vector2] = [
		Vector2(29.5, 47.0),
		Vector2(26.8, 50.5),
		Vector2(32.5, 49.0),
		Vector2(18.5, 51.5),
	]
	for cand in smeltery_candidates:
		var gy: float = world_manager.get_terrain_height(cand.x, cand.y) if world_manager != null else 0.0
		var test_p := Vector3(cand.x, gy, cand.y)
		if world_manager == null or world_manager.is_position_inside_building(test_p, 3.0).is_empty():
			smeltery_pos = test_p
			break
	var smeltery_vis: Node3D = modular_smeltery_system.build_diegetic_smeltery_visuals(world_manager, smeltery_pos)
	if smeltery_vis != null:
		smeltery_vis.rotation.y = -0.65

	create_kinetics_system = CreateKineticsSystem.new()
	create_kinetics_system.name = "CreateKineticsSystem"
	create_kinetics_system.set_water_flow_system(water_flow_system)
	create_kinetics_system.set_thermodynamics_system(thermodynamics_system)
	add_child(create_kinetics_system)
	create_kinetics_system.setup_dawnlight_town_mill(aqueduct_origin)
	create_kinetics_system.build_steampunk_mill_visuals(world_manager)

	meditation_system = MeditationCultivationSystem.new()
	meditation_system.name = "MeditationCultivationSystem"
	add_child(meditation_system)
	player.meditation_system = meditation_system

	combat_feedback = CombatFeedbackSystem.new()
	combat_feedback.name = "CombatFeedbackSystem"
	add_child(combat_feedback)
	combat_feedback.setup(player, world_manager)
	player.combat_feedback = combat_feedback

	release_diagnostics = ReleaseDiagnostics.new()
	release_diagnostics.name = "ReleaseDiagnostics"
	add_child(release_diagnostics)
	var build_version := String(ProjectSettings.get_setting("application/config/version", "0.9.0"))
	release_diagnostics.configure(settings_system.diagnostics_enabled, "release", build_version)
	settings_system.settings_changed.connect(func():
		release_diagnostics.configure(settings_system.diagnostics_enabled, "release", build_version)
	)
	release_diagnostics.record("startup", "Game session initialized.")

	core_loop = CoreLoopSystem.new()
	core_loop.name = "CoreLoopSystem"
	add_child(core_loop)
	core_loop.setup(progression, combat_and_crafting, story_system, skill_tree, player, world_manager)
	player.combat_hit_landed.connect(core_loop.record_attack)

	var feature_flags := FeatureFlagsSystem.new()
	feature_flags.name = "FeatureFlagsSystem"
	add_child(feature_flags)

	var golden_path := GoldenPathAndDisclosureSystem.new()
	golden_path.name = "GoldenPathAndDisclosureSystem"
	golden_path.progressive_disclosure_enabled = feature_flags.get_bool("progressive_disclosure_enabled", true)
	add_child(golden_path)
	golden_path.bind_event_bus()
	player.combat_hit_landed.connect(func(_e: EnemyEntity): golden_path.record_milestone("first_hit"))
	progression.pathway_awakened.connect(func(_p: String, _r: int): golden_path.record_milestone("pathway_awakened"))

	var session_telemetry := SessionTelemetrySummary.new()
	session_telemetry.name = "SessionTelemetrySummary"
	add_child(session_telemetry)
	session_telemetry.bind_event_bus()

	command_system.setup(progression, combat_and_crafting, racial_abilities, world_manager, player, low_spec_optimizer, teleport_system, story_system, dialogue_system, settings_system, aura_haki, skill_tree, weather_system)
	settings_system.apply_all(player, world_manager, low_spec_optimizer, dialogue_system, online_crossplay)

	var hud_scene := ResourceLoader.load("res://scenes/ui/HUD.tscn") as PackedScene if ResourceLoader.exists("res://scenes/ui/HUD.tscn") else null
	hud = (hud_scene.instantiate() as HUDController) if hud_scene != null else HUDController.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(
		progression,
		combat_and_crafting,
		racial_abilities,
		world_manager,
		player,
		low_spec_optimizer,
		online_crossplay,
		hardware_scaler,
		teleport_system,
		story_system,
		dialogue_system,
		settings_system,
		command_system,
		skill_tree,
		weather_system
	)
	hud.weather_system = weather_system
	hud.attach_core_loop(core_loop)
	aura_haki.aura_event.connect(hud.push_log)
	aura_haki.observation_changed.connect(func():
		if save_manager != null and save_manager.is_applying_save:
			return
		if aura_haki.observation_unlocked:
			story_system.set_stat_max("haki_obs", 1, progression)
	)
	skill_tree.skill_event.connect(hud.push_log)
	story_system.story_notice.connect(hud.push_log)
	weather_system.crisis_alert.connect(hud.push_log)
	meditation_system.pathway_breakthrough.connect(func(old_seq: int, new_seq: int, xp_sac: int, _surge: Dictionary):
		hud.push_log("PATHWAY BREAKTHROUGH! Sequence %d -> Sequence %d (Sacrificed %s XP)" % [old_seq, new_seq, MeditationCultivationSystem.format_xp_compact(xp_sac)])
	)
	combat_and_crafting.skill_tree = skill_tree
	teleport_system.skill_tree = skill_tree
	aura_haki.skill_tree = skill_tree
	racial_abilities.skill_tree = skill_tree
	story_system.skill_tree = skill_tree
	command_system.enemy_spawn_hook = Callable(self, "register_enemy_defeat_handler")
	if core_loop != null:
		core_loop.enemy_spawn_hook = Callable(self, "register_enemy_defeat_handler")

	save_manager = SaveManager.new()
	save_manager.name = "SaveManager"
	add_child(save_manager)
	save_manager.guild_system = guild_system
	save_manager.setup(low_spec_optimizer, progression, combat_and_crafting, racial_abilities, story_system, skill_tree, aura_haki, player, command_system, teleport_system, world_manager, core_loop, weather_system)
	save_manager.save_event.connect(hud.push_log)
	command_system.save_manager = save_manager
	hud.save_manager = save_manager
	hud.refresh_title_menu_state()

	audio_manager = AudioManager.instance if (AudioManager.instance != null and is_instance_valid(AudioManager.instance)) else AudioManager.new()
	if audio_manager.get_parent() == null:
		audio_manager.name = "AudioManager"
		add_child(audio_manager)
	audio_manager.bind_game_systems(world_manager, player, hud, combat_feedback, weather_system, settings_system, progression, combat_and_crafting, teleport_system, story_system)

	tutorial_system = TutorialModeSystem.new()
	tutorial_system.name = "TutorialModeSystem"
	add_child(tutorial_system)
	tutorial_system.setup(settings_system, dialogue_system, audio_manager)
	player.tutorial_system = tutorial_system
	player.combat_hit_landed.connect(func(_enemy: EnemyEntity):
		if tutorial_system != null and tutorial_system.is_active():
			tutorial_system.record_melee_hit()
	)
	tutorial_system.tutorial_started.connect(_on_tutorial_started)
	tutorial_system.tutorial_graduated.connect(_on_tutorial_graduated)
	hud.attach_tutorial_system(tutorial_system)

	vr_xr_manager = VRXRManager.new()
	vr_xr_manager.name = "VRXRManager"
	add_child(vr_xr_manager)
	player.vr_xr_manager = vr_xr_manager
	vr_xr_manager.setup(player, settings_system, progression, combat_and_crafting, story_system, hud)

	# Wire global story/achievement events (single level-up handler; HUD no longer duplicates it)
	progression.leveled_up.connect(func(lvl: int):
		if save_manager != null and save_manager.is_applying_save:
			return
		skill_tree.grant_skill_points(1)
		hud.push_log("LEVEL UP! Now Level %d (+3 Stat Points, +1 Skill Tree Point — press [N])" % lvl)
		story_system.set_stat_max("level", lvl, progression)
		if lvl >= 5:
			story_system.unlock_achievement("level_5")
		if lvl >= 10:
			story_system.unlock_achievement("level_10")
	)
	combat_and_crafting.item_crafted.connect(func(_item_name: String, rarity: int):
		if save_manager != null and save_manager.is_applying_save:
			return
		story_system.unlock_achievement("armed_and_ready")
		story_system.notify("forge", 1, progression)
		if guild_system != null:
			guild_system.record_event_progress("ore_pulverized", 1)
		if rarity >= GameCatalog.LootRarity.RARE:
			story_system.complete_side_mission("sm_forge", progression)
			story_system.notify("forge_rare", 1, progression)
		if rarity >= GameCatalog.LootRarity.EPIC:
			story_system.unlock_achievement("forge_master")
	)
	combat_and_crafting.loadout_changed.connect(func():
		if save_manager != null and save_manager.is_applying_save:
			return
		if combat_and_crafting.has_any_weapon():
			story_system.set_stat_max("weapon", 1, progression)
			story_system.unlock_achievement("armed_and_ready")
		if combat_and_crafting.has_any_hook():
			story_system.unlock_achievement("hooked_in")
	)
	teleport_system.waygate_discovered.connect(func(_gname: String):
		if save_manager != null and save_manager.is_applying_save:
			return
		story_system.advance_side_quest("sq_waygates", 1, progression)
		story_system.advance_side_quest("sq_all_waygates", 1, progression)
		story_system.notify("waygates", 1, progression)
		var count := 0
		for g in teleport_system.waygates:
			if bool(g["unlocked"]): count += 1
		if count >= 3:
			story_system.unlock_achievement("waygate_lord")
	)
	skill_tree.skill_tree_changed.connect(func():
		if teleport_system != null and teleport_system.has_method("trim_anchors_to_limit"):
			teleport_system.trim_anchors_to_limit()
		if aura_haki != null:
			aura_haki.observation_dodges = mini(aura_haki.observation_dodges, aura_haki.get_max_observation_dodges())
			aura_haki.observation_changed.emit()
		if save_manager != null and save_manager.is_applying_save:
			return
		var keystones := 0
		for nid in skill_tree.unlocked_nodes.keys():
			if bool(SkillTreeSystem.NODES[nid]["keystone"]): keystones += 1
		story_system.set_stat_max("skill_nodes", skill_tree.unlocked_nodes.size(), progression)
		story_system.set_stat_max("keystones", keystones, progression)
	)
	aura_haki.armament_stage_changed.connect(func(stage: int):
		if save_manager != null and save_manager.is_applying_save:
			return
		if aura_haki.armament_unlocked:
			story_system.set_stat_max("haki_arm", 1, progression)
			story_system.set_stat_max("arm_stage", stage, progression)
	)

	_spawn_biome_ark_creatures()
	fruit_system.fruit_event.connect(hud.push_log)
	fruit_system.audio_manager = audio_manager
	fruit_system.spawn_world_fruit_pickups(world_manager, world_manager)
	if job_crafting != null:
		job_crafting.audio_manager = audio_manager
		if job_crafting.has_signal("item_crafted"):
			job_crafting.connect("item_crafted", func(_item_id: String, _tier: int):
				if save_manager != null and save_manager.is_applying_save:
					return
				story_system.notify("forge", 1, progression)
				if guild_system != null:
					guild_system.record_event_progress("ore_pulverized", 1)
			)
		job_crafting.crafting_event.connect(hud.push_log)
		job_crafting.spawn_village_workstations(world_manager, world_manager)
		hud.attach_job_crafting(job_crafting)
	creature_storage = CreatureStorageSystem.new()
	creature_storage.name = "CreatureStorageSystem"
	add_child(creature_storage)
	spyglass_inspector = SpyglassInspector.new()
	spyglass_inspector.name = "SpyglassInspector"
	spyglass_inspector.job_crafting = job_crafting
	spyglass_inspector.creature_storage = creature_storage
	add_child(spyglass_inspector)
	hud.attach_spyglass(spyglass_inspector)
	villager_trades = VillagerTradeSystem.new()
	villager_trades.name = "VillagerTradeSystem"
	add_child(villager_trades)
	villager_trades.bind_systems(progression, combat_and_crafting, fruit_system, dialogue_system)
	villager_trades.bind_job_crafting_system(job_crafting)
	harvest_food_system = HarvestFoodAndPerfumeSystem.new()
	harvest_food_system.name = "HarvestFoodAndPerfumeSystem"
	add_child(harvest_food_system)
	harvest_food_system.bind_systems(progression, combat_and_crafting)
	player.harvest_food_system = harvest_food_system
	if "water_flow_system" in player:
		player.water_flow_system = water_flow_system
	villager_trades.bind_harvest_food_system(harvest_food_system)
	hud.attach_harvest_food_system(harvest_food_system, guild_system, fruit_system, meditation_system)
	var lore_chr: LoreChronicleSystem = story_system._ensure_lore_chronicle() if story_system != null and story_system.has_method("_ensure_lore_chronicle") else null
	hud.attach_extended_workshop_systems(modular_smeltery_system, create_kinetics_system, thermodynamics_system, water_flow_system, lore_chr, meditation_system)
	if hud.crafting_shelter_panel != null and hud.crafting_shelter_panel.has_signal("modular_weapon_forged"):
		hud.crafting_shelter_panel.connect("modular_weapon_forged", func(w: Dictionary):
			if save_manager != null and save_manager.is_applying_save:
				return
			var tr := int(w.get("tier", 0))
			story_system.unlock_achievement("armed_and_ready")
			story_system.notify("forge", 1, progression)
			if tr >= 2:
				story_system.complete_side_mission("sm_forge", progression)
				story_system.notify("forge_rare", 1, progression)
			if tr >= 3:
				story_system.unlock_achievement("forge_master")
		)
	villager_trades.sync_villagers_from_world(world_manager.npcs)
	villager_trades.villager_theft_reacted.connect(func(_id: String, _ws: String, msg: String):
		hud.push_log(msg)
	)
	villager_trades.villager_tier_up.connect(func(nid: String, new_tier: int, tier_name: String):
		hud.push_log("%s promoted to Tier %d (%s)!" % [nid, new_tier, tier_name])
	)
	hud.attach_villager_trades(villager_trades)
	sleep_system.insomnia_changed.connect(func(days: int, mult: float):
		villager_trades.on_day_changed(days)
		if days >= SleepAndInsomniaSystem.INSOMNIA_STEP_DAYS:
			hud.push_log("Restless: Day %d — Mob Spawns %.1fx, find a Bed!" % [days, mult])
	)
	world_manager.chunk_built.connect(_on_world_chunk_built)
	world_manager.world_seed_changed.connect(_on_world_seed_changed)
	world_manager.placed_portal_changed.connect(hud._rebuild_waygate_buttons)
	if low_spec_optimizer != null:
		low_spec_optimizer.chunk_evicted.connect(_on_world_chunk_evicted)

const FAR_SPECIES := {
	"Verdant Heartlands": ["Mossback_Strider", "Glimmer_Stag", "Thorn_Raptor"],
	"Emerald Whisperwoods": ["Mossback_Strider", "Canopy_Stalker", "Emerald_Mantis", "Thorn_Raptor", "Forest_Wyrm"],
	"Sunscorch Desert": ["Dune_Carapace", "Sunscale_Scorpion", "Sandstorm_Scarab", "Mirage_Serpent", "Solar_Basilisk"],
	"Frostpeak Tundra": ["Frost_Direwolf", "Permafrost_Beetle", "Cryo_Wraith", "Glacial_Mammoth"],
	"Obsidian Ashlands": ["Cinder_Moth", "Ash_Wyvern", "Magma_Golem", "Obsidian_Oni"],
	"Mirrorlake Marshes": ["Tide_Snapper", "Mossback_Strider", "Emerald_Mantis", "Sea_Serpent", "Reef_Leviathan"],
	"Crimson Canyons": ["Alley_Gargoyle", "Clockwork_Stalker", "Steam_Sentinel", "Oni_Hanpon"],
	"Skyreach Peaks": ["Rime_Drake", "Glacial_Mammoth", "Oni_Tennen_Suit", "Ash_Wyvern"],
	"Starfall Plateau": ["Cryo_Wraith", "Steam_Sentinel", "Oni_Tennen_Suit", "Alpha_Taros_Rex", "Abyssal_Kraken"]
}
var _chunk_creatures: Dictionary = {} # Vector2i -> Array of EnemyEntity

func _on_world_seed_changed(_new_seed: int) -> void:
	for k in _chunk_creatures.keys():
		for e in _chunk_creatures[k]:
			if is_instance_valid(e):
				(e as Node).queue_free()
	_chunk_creatures.clear()
	for c in get_children():
		if c is EnemyEntity and String(c.name).begins_with("Creature_"):
			var mob := c as EnemyEntity
			var ground_y := world_manager.get_terrain_height(mob.global_position.x, mob.global_position.z)
			if ground_y < -2.0:
				ground_y = maxf(ground_y, world_manager.get_ocean_wave_height(mob.global_position.x, mob.global_position.z))
			mob.global_position.y = ground_y + 1.5
			mob.spawn_origin = mob.global_position
	hud._rebuild_waygate_buttons()

func _on_world_chunk_built(coord: Vector2i, center: Vector3, biome: String) -> void:
	var dist := Vector2(center.x, center.z).length()
	if dist < 160.0 or not FAR_SPECIES.has(biome) or center.y < -0.5:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int((world_manager.world_seed * 2654435761) ^ (coord.x * 92821) ^ (coord.y * 68917) ^ 0x5bd1)
	var low_spec := low_spec_optimizer != null and low_spec_optimizer.is_8gb_hdd_profile_active
	var spawn_mult: float = world_manager.get_mob_spawn_rate_multiplier() if world_manager != null else 1.0
	var base_max: int = 1 if low_spec else 2
	var base_count: int = rng.randi_range(0, base_max)
	if base_count == 0:
		return
	var count: int = maxi(1, int(round(float(base_count) * spawn_mult)))
	var active_wild: int = 0
	for k_key in _chunk_creatures.keys():
		var arr_e: Array = _chunk_creatures[k_key] as Array
		for e_node in arr_e:
			if is_instance_valid(e_node):
				active_wild += 1
	var cap: int = world_manager.get_scaled_enemy_spawn_cap() if world_manager != null else SleepAndInsomniaSystem.BASE_ENEMY_SPAWN_CAP
	if active_wild >= cap:
		return
	count = mini(count, cap - active_wild)
	var list: Array = FAR_SPECIES[biome]
	var made: Array = []
	for k in range(count):
		var sp_name := String(list[rng.randi() % list.size()])
		var lvl := clampi(int(12.0 + dist / 11.0) + rng.randi_range(-4, 6), 8, 150)
		var px := center.x + rng.randf_range(-10.0, 10.0)
		var pz := center.z + rng.randf_range(-10.0, 10.0)
		var gy := world_manager.get_terrain_height(px, pz)
		if gy < -0.5:
			continue
		var enemy := EnemyEntity.new()
		enemy.name = "Wild_%s_%d_%d_%d" % [sp_name, coord.x, coord.y, k]
		add_child(enemy)
		enemy.setup_species(sp_name, lvl, Vector3(px, gy + 1.5, pz), player, progression)
		register_enemy_defeat_handler(enemy, sp_name)
		made.append(enemy)
	if not made.is_empty():
		_chunk_creatures[coord] = made

func _on_authoritative_player_state(peer_id: int, state: Dictionary) -> void:
	var local_peer := get_tree().get_multiplayer().get_unique_id()
	if peer_id == local_peer:
		return
	var proxy: Node3D
	if _remote_player_nodes.has(peer_id) and is_instance_valid(_remote_player_nodes[peer_id]):
		proxy = _remote_player_nodes[peer_id] as Node3D
	else:
		proxy = Node3D.new()
		proxy.name = "RemotePlayer_%d" % peer_id
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.38
		capsule.height = 1.45
		body.mesh = capsule
		body.position.y = 0.9
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.30, 0.70, 0.92)
		material.metallic = 0.15
		material.roughness = 0.55
		body.material_override = material
		proxy.add_child(body)
		var label := Label3D.new()
		label.name = "RemoteName"
		label.position.y = 2.05
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		proxy.add_child(label)
		add_child(proxy)
		_remote_player_nodes[peer_id] = proxy
	var raw_pos: Variant = state.get("pos", Vector3.ZERO)
	var position: Vector3 = raw_pos if raw_pos is Vector3 else Vector3(float((raw_pos as Array)[0]), float((raw_pos as Array)[1]), float((raw_pos as Array)[2]))
	proxy.global_position = position
	proxy.rotation.y = float(state.get("rot_y", 0.0))
	var label_node := proxy.get_node_or_null("RemoteName")
	if label_node is Label3D:
		(label_node as Label3D).text = "%s · %s" % [String(state.get("name", "Traveler")), String(state.get("race", "Human"))]

func _remove_remote_player_proxy(peer_id: int) -> void:
	if _remote_player_nodes.has(peer_id):
		var proxy = _remote_player_nodes[peer_id]
		if is_instance_valid(proxy):
			(proxy as Node).queue_free()
		_remote_player_nodes.erase(peer_id)

func _is_duplicate_network_nonce(peer_id: int, nonce: int) -> bool:
	var key := "%d:%d" % [peer_id, nonce]
	if _handled_network_nonces.has(key):
		return true
	_handled_network_nonces[key] = true
	if _handled_network_nonces.size() > 2048:
		var oldest := String(_handled_network_nonces.keys()[0])
		_handled_network_nonces.erase(oldest)
	return false

func _on_authorized_combat_action(peer_id: int, action_name: String, target_position: Vector3, nonce: int) -> void:
	if _is_duplicate_network_nonce(peer_id, nonce):
		return
	var radius := 5.0 if action_name == "attack" else 9.0
	var damage := 12.0 if action_name == "attack" else 24.0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var enemy := node as EnemyEntity
			if enemy.global_position.distance_to(target_position) <= radius:
				enemy.take_damage(damage, (enemy.global_position - target_position).normalized() * 8.0, "", 1.0)
	if world_manager:
		world_manager.spawn_vfx_burst(target_position, Color(0.40, 0.82, 1.0, 0.82), radius * 0.22, action_name != "attack")

func _on_authorized_world_edit(peer_id: int, edit_type: String, position: Vector3, nonce: int) -> void:
	if _is_duplicate_network_nonce(peer_id, nonce):
		return
	match edit_type:
		"place":
			world_manager.place_structure("block", position, 0.0)
		"mine":
			var mineable := world_manager.find_nearest_mineable(position, 4.5)
			if not mineable.is_empty():
				world_manager.harvest_prop(mineable["coord"] as Vector2i, int(mineable["idx"]))
		"terraform":
			world_manager.sculpt_terrain(position, 4.5, -1.0)
		"dismantle":
			world_manager.remove_nearest_placed_structure(position, 6.0)

func _on_world_chunk_evicted(coord: Vector2i) -> void:
	if not _chunk_creatures.has(coord):
		return
	for e in _chunk_creatures[coord]:
		if is_instance_valid(e):
			(e as Node).queue_free()
	_chunk_creatures.erase(coord)

func _spawn_biome_ark_creatures() -> void:
	var spawns := [
		# Emerald Whisperwoods (6)
		{"species": "Mossback_Strider",  "lvl": 12,  "pos": Vector3(-18, 1.5, -20)},
		{"species": "Glimmer_Stag",      "lvl": 18,  "pos": Vector3(-34, 1.5, -14)},
		{"species": "Thorn_Raptor",      "lvl": 28,  "pos": Vector3(-48, 1.5, -36)},
		{"species": "Canopy_Stalker",    "lvl": 42,  "pos": Vector3(-66, 1.5, -48)},
		{"species": "Emerald_Mantis",    "lvl": 36,  "pos": Vector3(-32, 1.5, -52)},
		{"species": "Forest_Wyrm",       "lvl": 86,  "pos": Vector3(-74, 2.0, -28)},
		# Sunscorch Desert (5)
		{"species": "Dune_Carapace",     "lvl": 45,  "pos": Vector3(62, 1.5, -42)},
		{"species": "Sunscale_Scorpion", "lvl": 54,  "pos": Vector3(80, 1.5, -56)},
		{"species": "Sandstorm_Scarab",  "lvl": 34,  "pos": Vector3(48, 1.5, -62)},
		{"species": "Mirage_Serpent",    "lvl": 78,  "pos": Vector3(92, 1.5, -72)},
		{"species": "Solar_Basilisk",    "lvl": 90,  "pos": Vector3(106, 1.5, -46)},
		# Frostpeak Tundra (5)
		{"species": "Frost_Direwolf",    "lvl": 52,  "pos": Vector3(-58, 2.0, 44)},
		{"species": "Glacial_Mammoth",   "lvl": 84,  "pos": Vector3(-76, 2.0, 62)},
		{"species": "Rime_Drake",        "lvl": 96,  "pos": Vector3(-92, 2.5, 76)},
		{"species": "Cryo_Wraith",       "lvl": 64,  "pos": Vector3(-44, 2.0, 74)},
		{"species": "Permafrost_Beetle", "lvl": 38,  "pos": Vector3(-68, 2.0, 26)},
		# Tinkertown & Metropolis Outskirts (5)
		{"species": "Alley_Gargoyle",    "lvl": 24,  "pos": Vector3(48, 1.5, 44)},
		{"species": "Clockwork_Stalker", "lvl": 60,  "pos": Vector3(54, 2.0, 40)},
		{"species": "Steam_Sentinel",    "lvl": 82,  "pos": Vector3(84, 2.0, 64)},
		{"species": "Oni_Hanpon",        "lvl": 95,  "pos": Vector3(46, 2.0, 74)},
		{"species": "Oni_Tennen_Suit",   "lvl": 102, "pos": Vector3(88, 2.0, 38)},
		# Obsidian Ashlands (5)
		{"species": "Ash_Wyvern",        "lvl": 94,  "pos": Vector3(-18, 2.5, -94)},
		{"species": "Magma_Golem",       "lvl": 110, "pos": Vector3(4, 2.5, -112)},
		{"species": "Cinder_Moth",       "lvl": 58,  "pos": Vector3(-36, 2.5, -104)},
		{"species": "Obsidian_Oni",      "lvl": 118, "pos": Vector3(36, 2.5, -114)},
		{"species": "Alpha_Taros_Rex",   "lvl": 140, "pos": Vector3(24, 3.0, -98)},
		# Azure Coast & Sea (4)
		{"species": "Tide_Snapper",      "lvl": 32,  "pos": Vector3(114, 1.5, -24)},
		{"species": "Sea_Serpent",       "lvl": 92,  "pos": Vector3(144, 1.5, -12)},
		{"species": "Reef_Leviathan",    "lvl": 98,  "pos": Vector3(142, 1.5, 32)},
		{"species": "Abyssal_Kraken",    "lvl": 136, "pos": Vector3(154, 1.5, 62)}
	]
	var low_spec := low_spec_optimizer != null and low_spec_optimizer.is_8gb_hdd_profile_active
	for s in spawns:
		var lvl_i := int(s["lvl"])
		var pack := 1
		if lvl_i < 40:
			pack = 2 if low_spec else 3
		elif lvl_i < 60:
			pack = 1 if low_spec else 2
		for k in range(pack):
			_spawn_one_creature(s, k)

func _spawn_one_creature(s: Dictionary, k: int) -> void:
	var sp_name := String(s["species"])
	var p: Vector3 = s["pos"] + Vector3(cos(k * 2.1) * 4.0 * k, 0.0, sin(k * 2.1) * 4.0 * k)
	var min_clear_r: float = maxf(EnemyEntity.HUB_SAFE_ZONE_RADIUS + 26.0, WorldManager.WILD_CREATURE_TOWN_EXCLUSION_RADIUS)
	if world_manager != null and world_manager.has_method("enforce_wild_spawn_clearance"):
		p = world_manager.enforce_wild_spawn_clearance(p, min_clear_r)
	else:
		var xz := Vector2(p.x, p.z)
		if xz.length() < min_clear_r:
			var push_dir: Vector2 = xz.normalized() if xz.length() > 0.01 else Vector2(-1.0, -1.0).normalized()
			var safe_xz: Vector2 = push_dir * min_clear_r
			p.x = safe_xz.x
			p.z = safe_xz.y
	var enemy := EnemyEntity.new()
	enemy.name = "Creature_%s_%d" % [sp_name, k]
	add_child(enemy)
	var ground_y := world_manager.get_terrain_height(p.x, p.z)
	if ground_y < -2.0:
		ground_y = maxf(ground_y, world_manager.get_ocean_wave_height(p.x, p.z))
	enemy.setup_species(sp_name, int(s["lvl"]), Vector3(p.x, ground_y + 1.5, p.z), player, progression)
	register_enemy_defeat_handler(enemy, sp_name)

func register_enemy_defeat_handler(enemy: EnemyEntity, sp_name: String) -> void:
	enemy.defeated.connect(func(t: String, reward: Dictionary):
		var gem_tag := " | +1 RARE RACE GEM!" if int(reward.get("gems", 0)) > 0 else ""
		hud.push_log("Defeated %s! +%d Stat Pts, +%d XP, +%dg%s" % [sp_name.replace("_", " "), reward["stat_points"], reward["xp"], reward["gold"], gem_tag])
		story_system.unlock_achievement("first_blood")
		story_system.advance_side_quest("sq_slay3", 1, progression)
		story_system.advance_side_quest("sq_slay10", 1, progression)
		story_system.advance_side_quest("sq_slay25", 1, progression)
		for q in story_system.side_quests:
			if String(q["id"]) == "sq_14" and bool(q["done"]): # sq_14 = Cull the Wilds II (alias sq_slay10)
				story_system.unlock_achievement("monster_hunter")
		story_system.notify("kills", 1, progression)
		story_system.notify("kill:" + sp_name, 1, progression)
		if int(reward.get("gems", 0)) > 0:
			story_system.unlock_achievement("gem_hunter")
		if sp_name in ["Oni_Hanpon", "Oni_Tennen_Suit", "Obsidian_Oni"]:
			story_system.unlock_achievement("oni_slayer")
		if sp_name in ["Sea_Serpent", "Reef_Leviathan"]:
			story_system.unlock_achievement("serpent_tamer")
		if guild_system != null:
			if sp_name.contains("Wolf") or sp_name.contains("Direwolf"):
				guild_system.record_event_progress("wolf_defeated", 1)
			if sp_name.contains("Stalker"):
				guild_system.record_event_progress("cave_stalker_defeated", 1)
			if t == "Boss":
				guild_system.record_event_progress("boss_cinder_sovereign_defeated", 1)
		if t == "Boss":
			story_system.unlock_achievement("apex_predator")
		if skill_tree and skill_tree.has_skill("w_key_void") and teleport_system:
			teleport_system.blink_cooldown_remaining = 0.0
	)


func _process(delta: float) -> void:
	if creature_storage == null or job_crafting == null:
		return
	var has_hatchery := false
	var has_nanny := false
	for ws_var in job_crafting.world_workstations:
		var sid := String((ws_var as Dictionary).get("station_id", ""))
		if sid == "creature_hatchery":
			has_hatchery = true
		elif sid == "creature_nanny":
			has_nanny = true
	if has_hatchery:
		creature_storage.tick_hatchery(delta)
	if has_nanny:
		creature_storage.tick_nanny_imprint(delta)


func _on_tutorial_started() -> void:
	if tutorial_proving_grounds == null:
		tutorial_proving_grounds = TutorialProvingGrounds.new()
		tutorial_proving_grounds.name = "TutorialProvingGrounds"
		tutorial_proving_grounds.position = TutorialProvingGrounds.ISOLATED_ORIGIN
		add_child(tutorial_proving_grounds)
		tutorial_proving_grounds.bind_tutorial_system(tutorial_system)
	tutorial_proving_grounds.visible = true
	tutorial_proving_grounds.sync_from_system()
	if player != null:
		player.global_position = tutorial_proving_grounds.get_spawn_position()
		player.velocity = Vector3.ZERO


func _on_tutorial_graduated(skipped: bool) -> void:
	if tutorial_proving_grounds != null:
		tutorial_proving_grounds.visible = false
	if player != null and world_manager != null:
		var spawn_y: float = world_manager.get_terrain_height(0.0, 6.0) + 0.05
		player.global_position = Vector3(0.0, spawn_y, 6.0)
		player.velocity = Vector3.ZERO
	if hud != null:
		hud.push_log("Tutorial skipped — welcome to the world!" if skipped else "Proving Grounds complete! Welcome to Legends of the Taros.")

