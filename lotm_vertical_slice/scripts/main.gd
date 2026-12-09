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
var skill_tree: SkillTreeSystem
var world_manager: WorldManager
var player: PlayerController
var hud: HUDController
var save_manager: SaveManager

func _ready() -> void:
	randomize()

	hardware_scaler = HardwareScaler.new()
	hardware_scaler.name = "HardwareScaler"
	add_child(hardware_scaler)

	low_spec_optimizer = LowSpecMemoryAndHDDOptimizer.new()
	low_spec_optimizer.name = "LowSpecMemoryAndHDDOptimizer"
	add_child(low_spec_optimizer)

	online_crossplay = OnlineCrossplayAndMobileSystem.new()
	online_crossplay.name = "OnlineCrossplayAndMobileSystem"
	add_child(online_crossplay)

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

	player = PlayerController.new()
	player.name = "Player"
	player.position = Vector3(0.0, 2.2, 6.0)
	add_child(player)
	player.setup(progression, combat_and_crafting, racial_abilities, world_manager, online_crossplay, teleport_system, story_system, dialogue_system, aura_haki, skill_tree)

	command_system.setup(progression, combat_and_crafting, racial_abilities, world_manager, player, low_spec_optimizer, teleport_system, story_system, dialogue_system, settings_system, aura_haki, skill_tree)
	settings_system.apply_all(player, world_manager, low_spec_optimizer, dialogue_system, online_crossplay)

	hud = HUDController.new()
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
		skill_tree
	)
	aura_haki.aura_event.connect(hud.push_log)
	aura_haki.observation_changed.connect(func():
		if aura_haki.observation_unlocked:
			story_system.set_stat_max("haki_obs", 1, progression)
	)
	skill_tree.skill_event.connect(hud.push_log)
	story_system.story_notice.connect(hud.push_log)
	combat_and_crafting.skill_tree = skill_tree
	teleport_system.skill_tree = skill_tree
	aura_haki.skill_tree = skill_tree
	racial_abilities.skill_tree = skill_tree
	story_system.skill_tree = skill_tree
	command_system.enemy_spawn_hook = Callable(self, "register_enemy_defeat_handler")

	save_manager = SaveManager.new()
	save_manager.name = "SaveManager"
	add_child(save_manager)
	save_manager.setup(low_spec_optimizer, progression, combat_and_crafting, racial_abilities, story_system, skill_tree, aura_haki, player, command_system, teleport_system, world_manager)
	save_manager.save_event.connect(hud.push_log)
	command_system.save_manager = save_manager
	hud.save_manager = save_manager

	# Wire global story/achievement events (single level-up handler; HUD no longer duplicates it)
	progression.leveled_up.connect(func(lvl: int):
		skill_tree.grant_skill_points(1)
		hud.push_log("LEVEL UP! Now Level %d (+3 Stat Points, +1 Skill Tree Point — press [N])" % lvl)
		story_system.set_stat_max("level", lvl, progression)
		if lvl >= 5:
			story_system.unlock_achievement("level_5")
		if lvl >= 10:
			story_system.unlock_achievement("level_10")
	)
	combat_and_crafting.item_crafted.connect(func(_item_name: String, rarity: int):
		story_system.unlock_achievement("armed_and_ready")
		story_system.notify("forge", 1, progression)
		if rarity >= GameCatalog.LootRarity.RARE:
			story_system.complete_side_mission("sm_forge", progression)
			story_system.notify("forge_rare", 1, progression)
		if rarity >= GameCatalog.LootRarity.EPIC:
			story_system.unlock_achievement("forge_master")
	)
	combat_and_crafting.loadout_changed.connect(func():
		if combat_and_crafting.has_any_weapon():
			story_system.set_stat_max("weapon", 1, progression)
	)
	teleport_system.waygate_discovered.connect(func(_gname: String):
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
		var keystones := 0
		for nid in skill_tree.unlocked_nodes.keys():
			if bool(SkillTreeSystem.NODES[nid]["keystone"]): keystones += 1
		story_system.set_stat_max("skill_nodes", skill_tree.unlocked_nodes.size(), progression)
		story_system.set_stat_max("keystones", keystones, progression)
	)
	aura_haki.armament_stage_changed.connect(func(stage: int):
		if aura_haki.armament_unlocked:
			story_system.set_stat_max("haki_arm", 1, progression)
			story_system.set_stat_max("arm_stage", stage, progression)
	)

	_spawn_biome_ark_creatures()
	world_manager.chunk_built.connect(_on_world_chunk_built)
	world_manager.world_seed_changed.connect(_on_world_seed_changed)
	world_manager.placed_portal_changed.connect(hud._rebuild_waygate_buttons)
	if low_spec_optimizer != null:
		low_spec_optimizer.chunk_evicted.connect(_on_world_chunk_evicted)

const FAR_SPECIES := {
	"Verdant Heartlands": ["Mossback_Strider", "Glimmer_Stag", "Thorn_Raptor"],
	"Emerald Whisperwoods": ["Mossback_Strider", "Canopy_Stalker", "Emerald_Mantis", "Thorn_Raptor"],
	"Sunscorch Desert": ["Dune_Carapace", "Sunscale_Scorpion", "Sandstorm_Scarab", "Mirage_Serpent"],
	"Frostpeak Tundra": ["Frost_Direwolf", "Permafrost_Beetle", "Cryo_Wraith", "Glacial_Mammoth"],
	"Obsidian Ashlands": ["Cinder_Moth", "Ash_Wyvern", "Magma_Golem", "Obsidian_Oni"],
	"Mirrorlake Marshes": ["Tide_Snapper", "Mossback_Strider", "Emerald_Mantis"],
	"Crimson Canyons": ["Alley_Gargoyle", "Clockwork_Stalker", "Steam_Sentinel", "Oni_Hanpon"],
	"Skyreach Peaks": ["Rime_Drake", "Glacial_Mammoth", "Oni_Tennen_Suit", "Ash_Wyvern"],
	"Starfall Plateau": ["Cryo_Wraith", "Steam_Sentinel", "Oni_Tennen_Suit", "Alpha_Taros_Rex"]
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
	var count := rng.randi_range(0, 1 if low_spec else 2)
	if count == 0:
		return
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
		{"species": "Alley_Gargoyle",    "lvl": 24,  "pos": Vector3(24, 1.5, 28)},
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
	var enemy := EnemyEntity.new()
	enemy.name = "Creature_%s_%d" % [s["species"], k]
	add_child(enemy)
	var p: Vector3 = s["pos"] + Vector3(cos(k * 2.1) * 4.0 * k, 0.0, sin(k * 2.1) * 4.0 * k)
	var ground_y := world_manager.get_terrain_height(p.x, p.z)
	if ground_y < -2.0:
		ground_y = maxf(ground_y, world_manager.get_ocean_wave_height(p.x, p.z))
	var sp_name := String(s["species"])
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
		if sp_name in ["Sea_Serpent", "Reef_Leviathan", "Abyssal_Kraken"]:
			story_system.unlock_achievement("serpent_tamer")
		if t == "Boss":
			story_system.unlock_achievement("apex_predator")
		if skill_tree and skill_tree.has_skill("w_key_void") and teleport_system:
			teleport_system.blink_cooldown_remaining = 0.0
	)
