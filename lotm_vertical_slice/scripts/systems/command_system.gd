class_name CommandSystem
extends Node

## Minecraft-Style Universal Player Command Console (Legends of the Taros: The Day Has Come).
## Any player can open the console with [/] and run commands for Creative Mode, Flight,
## Pathways, Sequences, Races, Biomes, ARK-style Mob Summoning, Teleportation, Settings,
## Time, Economy, Factions, Missions, Cutscenes, and Achievements.

var progression: ProgressionSystem
var combat: CombatAndCraftingSystem
var racial: RacialAbilityController
var world: WorldManager
var player: PlayerController
var optimizer: LowSpecMemoryAndHDDOptimizer
var teleport_system: TeleportSystem
var story_system: StoryAndFactionSystem
var dialogue_system: DialogueAndVoiceSystem
var settings_system: SettingsSystem
var aura_haki: AuraHakiSystem
var skill_tree: SkillTreeSystem
var weather_system: WeatherCrisisSystem = null
var active_duel_enemy: EnemyEntity = null
var duel_wins: int = 0
var save_manager: SaveManager = null
var enemy_spawn_hook: Callable = Callable()

func setup(
	prog: ProgressionSystem,
	comb: CombatAndCraftingSystem,
	rac: RacialAbilityController,
	wld: WorldManager,
	ply: PlayerController,
	opt: LowSpecMemoryAndHDDOptimizer,
	tp_sys: TeleportSystem,
	st_sys: StoryAndFactionSystem,
	dlg_sys: DialogueAndVoiceSystem,
	set_sys: SettingsSystem,
	haki_sys: AuraHakiSystem = null,
	skill_sys: SkillTreeSystem = null,
	wth_sys: WeatherCrisisSystem = null
) -> void:
	progression = prog
	combat = comb
	racial = rac
	world = wld
	player = ply
	optimizer = opt
	teleport_system = tp_sys
	story_system = st_sys
	dialogue_system = dlg_sys
	settings_system = set_sys
	aura_haki = haki_sys
	skill_tree = skill_sys
	weather_system = wth_sys

func execute_command(raw_input: String) -> String:
	var trimmed := raw_input.strip_edges()
	if trimmed.is_empty():
		return ""
	if trimmed.begins_with("/"):
		trimmed = trimmed.substr(1)
	var parts := trimmed.split(" ", false)
	if parts.is_empty():
		return ""
	var cmd := parts[0].to_lower()
	var args: PackedStringArray = parts.slice(1)
	var out := _dispatch_command(cmd, args)
	if story_system and not out.begins_with("Unknown command"):
		story_system.unlock_achievement("command_architect")
	return out

func _dispatch_command(cmd: String, args: PackedStringArray) -> String:
	match cmd:
		"help", "?":
			return _cmd_help(args)
		"gamemode", "gm":
			return _cmd_gamemode(args)
		"gmc":
			return _cmd_gamemode(PackedStringArray(["creative"]))
		"gms":
			return _cmd_gamemode(PackedStringArray(["survival"]))
		"fly":
			return _cmd_fly()
		"god":
			return _cmd_god()
		"heal":
			return _cmd_heal()
		"pathway", "path":
			return _cmd_pathway(args)
		"sequence", "seq":
			return _cmd_sequence(args)
		"race":
			return _cmd_race(args)
		"give":
			return _cmd_give(args)
		"summon", "spawn":
			return _cmd_summon(args)
		"killall":
			return _cmd_killall()
		"tp", "teleport":
			return _cmd_tp(args)
		"tpbiome":
			return _cmd_tpbiome(args)
		"tphub", "home":
			if player:
				player.global_position = Vector3(0.0, 2.2, 6.0)
				return "Teleported to Dawnlight Hub Plaza (0, 2, 6)."
			return "Player unavailable."
		"time":
			return _cmd_time(args)
		"biome", "pos", "whereami":
			return _cmd_biome_pos()
		"speed":
			return _cmd_speed(args)
		"fov":
			return _cmd_fov(args)
		"sensitivity", "sens":
			return _cmd_sensitivity(args)
		"render":
			return _cmd_render(args)
		"chunks":
			return _cmd_chunks(args)
		"particles":
			return _cmd_particles(args)
		"fx", "effects":
			return _cmd_fx(args)
		"power":
			return _cmd_power(args)
		"controller", "pad":
			return _cmd_controller(args)
		"preset":
			return _cmd_preset(args)
		"favorability", "favor":
			return _cmd_favorability(args)
		"banner":
			return _cmd_banner(args)
		"cutscene":
			return _cmd_cutscene(args)
		"mission", "quest", "quests":
			return _cmd_mission(args)
		"creative":
			return _cmd_creative(args)
		"keybinds", "keys", "controls":
			return _cmd_keybinds(args)
		"achievement", "ach":
			return _cmd_achievement(args)
		"compass", "nav":
			return _cmd_compass(args)
		"pause":
			return _cmd_pause(true)
		"resume", "unpause":
			return _cmd_pause(false)
		"camera", "cam", "view", "pov":
			return _cmd_camera(args)
		"duel":
			return _cmd_duel(args)
		"haki", "aura":
			return _cmd_haki(args)
		"skill", "skills", "tree":
			return _cmd_skill(args)
		"seed":
			return _cmd_seed(args)
		"build":
			return _cmd_build(args)
		"mine", "harvest":
			return _cmd_mine()
		"chunkinfo":
			return _cmd_chunkinfo()
		"settings":
			return _cmd_settings(args)
		"resetchar", "respawn":
			return player.respawn_character() if player != null else "Player unavailable."
		"save":
			return _cmd_save(args)
		"load", "continue":
			return _cmd_load(args)
		"weather", "wth":
			return _cmd_weather(args)
		_:
			return "Unknown command '/%s'. Type /help for the full list of commands." % cmd

func _cmd_help(args: PackedStringArray) -> String:
	var page := int(args[0]) if args.size() > 0 else 1
	match page:
		2:
			return "[Commands Page 2/3 — World, Compass, Build & Mobs]\n/compass <N|NE|E|SE|S|SW|W|NW|deg|move|walk|target|pause|resume|stop|status>\n/pause | /resume | /tp <x> <y> <z> | /tpbiome <biome|list> | /tphub | /biome\n/seed [random|<val>] | /build [off|dig|raise|block|wall|torch|bed|portal] | /mine | /chunkinfo\n/summon <species|list> [lvl] | /killall | /time <dawn|day|dusk|night|0-23>\n/weather <clear|overcast|rain|wind|snow|blood_tempest|ash_blizzard|astral_maelstrom|crisis|status>"
		3:
			return "[Commands Page 3/3 — Escape Settings, Graphics, Story & System]\nPress [Esc] anytime for the Pause & Settings Page! | /settings [reset] | /resetchar\n/render <150-1200> | /chunks <1-6> | /fov <60-110> | /sensitivity <0.1-3.0>\n/particles <all|decreased|minimal|off> | /fx <high_res|high|balanced|low_spark|off> | /power <high|balanced|low>\n/preset <low_power|low_spark|balanced|effect|high_res|ultra> | /controller <status|reset|layout|vibration|aimassist|invert>\n/favorability | /banner | /cutscene | /mission | /save [manual|auto] | /load [manual|auto]"
		_:
			return "[Commands Page 1/3 — Creative, Player & Gear]\n/gamemode <creative|survival> (/gmc, /gms) | /fly | /god | /heal | /speed <0.5-5>\n/pathway <name|random|list> | /sequence <0-9> | /race <name|reroll|list>\n/give <gold|gems|xp|weapon|hook|banner|bundle> [amt] | Type /help 2 or /help 3"

func _cmd_gamemode(args: PackedStringArray) -> String:
	if args.is_empty():
		return "Usage: /gamemode <creative|survival> (Current: %s)" % ("Creative" if (player and player.creative_mode) else "Survival")
	var m := args[0].to_lower()
	var enable := m in ["creative", "c", "1"]
	if settings_system:
		settings_system.creative_mode = enable
		settings_system.apply_all(player, world, optimizer, dialogue_system)
	elif player:
		player.set_creative_mode(enable)
	return "Game mode set to %s!%s" % ["CREATIVE" if enable else "SURVIVAL", " (Press Space twice or /fly to fly, /pathway to switch paths anytime!)" if enable else ""]

func _cmd_fly() -> String:
	if player == null:
		return "Player unavailable."
	player.is_flying = not player.is_flying
	if player.is_flying:
		player.velocity.y = 0.0
		if story_system:
			story_system.unlock_achievement("creative_wings")
	return "Creative Flight: %s (Space=Up, Ctrl=Down, Shift=Fast)" % ("ENABLED" if player.is_flying else "DISABLED")

func _cmd_god() -> String:
	if player == null:
		return "Player unavailable."
	player.god_mode = not player.god_mode
	return "God Mode (Invulnerability): %s" % ("ENABLED" if player.god_mode else "DISABLED")

func _cmd_heal() -> String:
	if progression and combat:
		progression.hp = progression.max_hp
		progression.stamina = progression.max_stamina
		progression.spirituality = progression.max_spirituality
		combat.hunger = 100.0
		combat.hydration = 100.0
		progression.stats_changed.emit()
		return "Fully restored HP, Stamina, Spirituality, Hunger & Hydration."
	return "Progression unavailable."

func _cmd_pathway(args: PackedStringArray) -> String:
	if progression == null:
		return "Progression unavailable."
	var all_paths: Array[String] = []
	for p in GameCatalog.ARCANE_PATHWAYS:
		if p != "Unawakened Mortal":
			all_paths.append(p)
	if args.is_empty() or args[0].to_lower() == "list":
		return "30 Arcane Paths: " + ", ".join(all_paths)
	var query := " ".join(args).strip_edges()
	var chosen := ""
	if query.to_lower() == "random":
		chosen = all_paths[randi() % all_paths.size()]
	elif query.to_lower() in ["none", "unawakened", "unawakened mortal"]:
		progression.pathway = "Unawakened Mortal"
		progression.sequence_rank = 10
		progression.stats_changed.emit()
		return "Reset Pathway to [Unawakened Mortal]."
	else:
		for p in all_paths:
			if p.to_lower() == query.to_lower() or p.to_lower().begins_with(query.to_lower()):
				chosen = p
				break
	if chosen.is_empty():
		return "Pathway '%s' not found. Try /pathway random or /pathway list." % query
	progression.pathway = chosen
	if progression.sequence_rank >= 10:
		progression.sequence_rank = 9
	progression.recompute_derived_pools()
	progression.spirituality = progression.max_spirituality
	if combat:
		combat.loadout_changed.emit()
	progression.stats_changed.emit()
	return "Pathway changed to [%s] (Seq %d)!" % [chosen, progression.sequence_rank]

func _cmd_sequence(args: PackedStringArray) -> String:
	if progression == null or args.is_empty():
		return "Usage: /sequence <0-9>"
	var seq := clampi(int(args[0]), 0, 9)
	progression.sequence_rank = seq
	progression.recompute_derived_pools()
	progression.spirituality = progression.max_spirituality
	if combat:
		combat.loadout_changed.emit()
	progression.stats_changed.emit()
	return "Sequence Rank set to Sequence %d!" % seq

func _cmd_race(args: PackedStringArray) -> String:
	if progression == null:
		return "Progression unavailable."
	if args.is_empty() or args[0].to_lower() == "list":
		var names: Array[String] = []
		for r in GameCatalog.RACE_WEIGHTS:
			names.append(String(r["name"]))
		return "Races: " + ", ".join(names)
	var query := " ".join(args).strip_edges()
	if query.to_lower() == "reroll":
		var rolled := GameCatalog.roll_weighted_race()
		query = String(rolled["name"])
	for r in GameCatalog.RACE_WEIGHTS:
		var rname := String(r["name"])
		if rname.to_lower() == query.to_lower() or rname.to_lower().begins_with(query.to_lower()):
			progression.race_name = rname
			progression.sync_race_bonuses(rname)
			if racial:
				racial.set_character_race(rname)
			if player:
				player.dragonborn_variant_idx = randi() % GameCatalog.DRAGONBORN_SUBTLE_VARIANTS.size()
				player.update_race_appearance(rname)
			progression.stats_changed.emit()
			return "Bloodline Race changed to [%s]!" % rname
	return "Race '%s' not found. Use /race list." % query

func _cmd_give(args: PackedStringArray) -> String:
	if args.is_empty() or progression == null or combat == null:
		return "Usage: /give <gold|gems|xp|weapon|armor|hook|banner|bundle> [amount]"
	var item := args[0].to_lower()
	var amt := int(args[1]) if args.size() > 1 else 100
	match item:
		"gold":
			progression.gold_pounds += amt
			progression.stats_changed.emit()
			return "Gave +%dg Gold (Total: %dg)." % [amt, progression.gold_pounds]
		"gems", "gem":
			var g := int(args[1]) if args.size() > 1 else 5
			progression.race_gems += g
			progression.stats_changed.emit()
			return "Gave +%d Rare Race Gems (Total: %d)." % [g, progression.race_gems]
		"xp":
			progression.add_xp(amt)
			return "Gave +%d XP (Level %d)." % [amt, progression.level]
		"weapon":
			var idx := clampi(int(args[1]) if args.size() > 1 else 0, 0, GameCatalog.WEAPONS.size() - 1)
			var w := combat.acquire_weapon(idx, GameCatalog.LootRarity.MYTHIC)
			combat.active_slot = 2
			combat.loadout_changed.emit()
			if story_system:
				story_system.set_stat_max("weapon", 1, progression)
				story_system.unlock_achievement("armed_and_ready")
				story_system.notify("weapon", 1, progression)
			return "Gave Mythic [%s] (Index %d, Equipped to Slot [2])." % [w["name"], idx]
		"hook":
			var hid := clampi(int(args[1]) if args.size() > 1 else 1, 0, GameCatalog.GRAPPLING_HOOK_SPECS.size() - 1)
			combat.acquire_hook(hid)
			combat.active_slot = 3
			combat.loadout_changed.emit()
			if story_system:
				story_system.unlock_achievement("hooked_in")
				story_system.notify("hook", 1, progression)
			return "Gave Grappling Hook Tier %d (Equipped to Slot [3])." % hid
		"banner":
			if story_system:
				story_system.neutral_banner_owned = true
				story_system.neutral_banner_active = true
				story_system.unlock_achievement("neutral_envoy")
				story_system.notify("banner", 1, progression)
				return "Gave & Raised the Neutral Banner (Race Standing locked to Neutral 1.0x)."
			return "Story system unavailable."
		"armor":
			var aidx := clampi(int(args[1]) if args.size() > 1 else 0, 0, GameCatalog.ARMORS.size() - 1)
			var arm := combat.equip_armor(aidx, progression)
			return "Gave & Equipped [%s] (Index %d | %.0f%% DEF, +%d Max HP)." % [arm["name"], aidx, float(arm["def"]) * 100.0, int(arm["hp_bonus"])]
		"bundle":
			combat.add_material("Iron Ingot", 10)
			combat.add_material("Spirit Crystal", 5)
			combat.add_material("Moonlight Herb", 5)
			combat.add_material("Astral Essence", 3)
			return "Gave Crafting & Alchemy Supply Bundle (+10 Ingots, +5 Spirit Crystals, +5 Herbs, +3 Astral Essence)."
		_:
			return "Unknown item '%s'. Try: gold, gems, xp, weapon, hook, armor, banner, bundle." % item

func _cmd_haki(args: PackedStringArray) -> String:
	if aura_haki == null:
		return "Aura/Haki system unavailable."
	if args.is_empty() or args[0].to_lower() == "status":
		return "Armament [H]: %s (%s, %d XP) | Observation [K]: %s (%d/%d Dodges, %d XP)" % [
			"ACTIVE" if aura_haki.armament_active else ("Learned" if aura_haki.armament_unlocked else "Locked"),
			AuraHakiSystem.ARMAMENT_STAGE_NAMES[aura_haki.armament_stage], aura_haki.armament_xp,
			"ACTIVE" if aura_haki.observation_active else ("Learned" if aura_haki.observation_unlocked else "Locked"),
			aura_haki.observation_dodges, aura_haki.get_max_observation_dodges(), aura_haki.observation_xp
		]
	match args[0].to_lower():
		"unlock":
			var r1 := aura_haki.unlock_armament(progression, true)
			var r2 := aura_haki.unlock_observation(progression, true)
			return "%s | %s" % [r1["message"], r2["message"]]
		"armament", "buso":
			return aura_haki.toggle_armament()
		"observation", "instinct", "ken":
			return aura_haki.toggle_observation()
		"stage":
			var st := clampi(int(args[1]) if args.size() > 1 else 5, 0, 5)
			aura_haki.armament_unlocked = true
			aura_haki.armament_active = true
			aura_haki.armament_stage = st
			aura_haki.armament_xp = AuraHakiSystem.ARMAMENT_STAGE_THRESHOLDS[st]
			aura_haki.armament_stage_changed.emit(st)
			return "Armament Aura set to %s!" % AuraHakiSystem.ARMAMENT_STAGE_NAMES[st]
		_:
			return "Usage: /haki <status|unlock|armament|observation|stage <0-5>>"

func _cmd_skill(args: PackedStringArray) -> String:
	if skill_tree == null:
		return "Skill Tree unavailable."
	if args.is_empty() or args[0].to_lower() == "status":
		return "Skill Tree [N]: %d Skill Points | %d / %d Nodes Unlocked (Use /skill points <n>, /skill unlock <id>, /skill refund <id>, /skill respec)" % [
			skill_tree.skill_points, skill_tree.unlocked_nodes.size(), SkillTreeSystem.NODES.size()
		]
	var sub := args[0].to_lower()
	match sub:
		"points", "pts":
			var amt := int(args[1]) if args.size() > 1 else 5
			skill_tree.grant_skill_points(amt)
			return "Granted +%d Skill Points (Total: %d). Press [N] to open Skill Tree!" % [amt, skill_tree.skill_points]
		"unlock":
			if args.size() < 2:
				return "Usage: /skill unlock <node_id> (e.g. c_root, g_root, w_root, p_root, a_root)"
			var res := skill_tree.unlock_node(args[1], progression)
			return String(res.get("message", res.get("reason", "")))
		"refund", "undo":
			if args.size() < 2:
				return "Usage: /skill refund <leaf_node_id>"
			var free := player != null and player.creative_mode
			var res := skill_tree.refund_leaf_node(args[1], progression, free)
			return String(res.get("message", ""))
		"respec", "reset":
			var free := player != null and player.creative_mode
			var res := skill_tree.respec_all(progression, free)
			return String(res.get("message", ""))
		_:
			return "Usage: /skill <status|points <n>|unlock <id>|refund <id>|respec>"

func _compass_deg_from_token(tok: String) -> float:
	match tok.to_upper():
		"N", "NORTH": return 0.0
		"NE", "NORTHEAST": return 45.0
		"E", "EAST": return 90.0
		"SE", "SOUTHEAST": return 135.0
		"S", "SOUTH": return 180.0
		"SW", "SOUTHWEST": return 225.0
		"W", "WEST": return 270.0
		"NW", "NORTHWEST": return 315.0
		_: return fposmod(float(tok), 360.0)

func _cmd_pause(paused_state: bool) -> String:
	if player:
		player.compass_paused = paused_state
	if world:
		world.is_paused = paused_state
	return "World & Compass Movement: %s." % ("PAUSED (Use /resume or /compass resume to continue)" if paused_state else "RESUMED")

func _cmd_camera(args: PackedStringArray) -> String:
	if player == null:
		return "Player unavailable."
	if args.is_empty() or args[0].to_lower() == "cycle":
		player.cycle_camera_perspective()
		if settings_system:
			settings_system.camera_view = player.camera_perspective
			settings_system.save_settings()
		if story_system:
			story_system.unlock_achievement("new_perspective")
		return "Cycled camera perspective [F5]."
	var mode := args[0].to_lower()
	match mode:
		"first", "1", "fp", "fps":
			player.set_camera_perspective(PlayerController.CameraPerspective.FIRST_PERSON)
		"third", "back", "2", "tp", "tps":
			player.set_camera_perspective(PlayerController.CameraPerspective.THIRD_PERSON_BACK)
		"front", "selfie", "3":
			player.set_camera_perspective(PlayerController.CameraPerspective.THIRD_PERSON_FRONT)
		_:
			return "Usage: /camera <first|third|front|cycle>"
	if settings_system:
		settings_system.camera_view = player.camera_perspective
		settings_system.save_settings()
	if story_system:
		story_system.unlock_achievement("new_perspective")
	return "Camera perspective set to [%s]." % SettingsSystem.CAMERA_VIEWS[player.camera_perspective]

func _cmd_duel(args: PackedStringArray) -> String:
	if world == null or player == null:
		return "World unavailable."
	if args.is_empty() or args[0].to_lower() == "status":
		if is_instance_valid(active_duel_enemy):
			return "Active 1v1 Duel vs [%s] (Lvl %d, %.0f HP) | Career Duel Wins: %d" % [
				active_duel_enemy.species_name.replace("_", " "), active_duel_enemy.wild_level, active_duel_enemy.hp, duel_wins
			]
		return "No active duel. Career Duel Wins: %d | Start one with: /duel start [species] [lvl]" % duel_wins
	var sub := args[0].to_lower()
	if sub in ["forfeit", "stop", "cancel"]:
		if is_instance_valid(active_duel_enemy):
			active_duel_enemy.queue_free()
			active_duel_enemy = null
			return "Duel forfeited."
		return "No active duel to forfeit."
	if sub == "start":
		if is_instance_valid(active_duel_enemy):
			return "You are already in a 1v1 Duel! Use /duel forfeit first."
		var sp_query := args[1].to_lower() if args.size() > 1 else "oni_hanpon"
		var matched := "Oni_Hanpon"
		for sp in EnemyEntity.SPECIES_CATALOG.keys():
			if String(sp).to_lower() == sp_query or String(sp).to_lower().begins_with(sp_query):
				matched = String(sp)
				break
		var lvl := clampi(int(args[2]) if args.size() > 2 else 65, 1, 150)
		var forward := -player.transform.basis.z.normalized()
		var pos := player.global_position + forward * 11.0
		pos.y = world.get_terrain_height(pos.x, pos.z) + 1.5
		var enemy := EnemyEntity.new()
		enemy.name = "Duel_%s" % matched
		enemy.is_duel_opponent = true
		world.get_parent().add_child(enemy)
		enemy.setup_species(matched, lvl, pos, player, progression)
		enemy.duel_defeated.connect(func(sp_def: String):
			duel_wins += 1
			active_duel_enemy = null
			var gold_gain := 120
			if skill_tree:
				gold_gain = int(round(float(gold_gain) * skill_tree.get_quest_duel_gold_mult()))
			if progression:
				progression.gold_pounds += gold_gain
				progression.add_xp(150)
				progression.stats_changed.emit()
			if story_system:
				story_system.unlock_achievement("duel_victor")
				story_system.complete_side_mission("sm_duelist", progression)
				story_system.advance_side_quest("sq_duel3", 1, progression)
				story_system.notify("duel", 1, progression)
				if duel_wins >= 3:
					story_system.unlock_achievement("duel_champion")
			if player:
				player.status_message.emit("★ DUEL VICTORY vs %s! (+%dg, +150 XP | Total Wins: %d)" % [sp_def.replace("_", " "), gold_gain, duel_wins])
		)
		if enemy_spawn_hook.is_valid():
			enemy_spawn_hook.call(enemy, matched)
		active_duel_enemy = enemy
		world.spawn_vfx_burst(pos + Vector3(0, 1.0, 0), Color(1.0, 0.78, 0.20, 0.85), 2.0, true)
		return "1v1 DUEL STARTED vs [%s] (Lvl %d, %s)! Defeat them for +120g, +150 XP & guaranteed Special Drop!" % [matched.replace("_", " "), lvl, enemy.creature_class]
	return "Usage: /duel <start [species] [lvl] | forfeit | status>"

func _cmd_compass(args: PackedStringArray) -> String:
	if player == null:
		return "Player unavailable."
	if args.is_empty() or args[0].to_lower() == "status":
		var yaw_deg := fposmod(-rad_to_deg(player.rotation.y), 360.0)
		var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		var card := String(dirs[int(round(yaw_deg / 45.0)) % 8])
		return "Compass: [%s %03d°] | Auto-Move: %s | Paused: %s" % [
			card, int(yaw_deg), "ON (%s)" % player.compass_target_label if player.compass_auto_move else "OFF",
			"YES" if player.compass_paused else "NO"
		]
	var sub := args[0].to_lower()
	match sub:
		"pause":
			return _cmd_pause(true)
		"resume", "unpause":
			return _cmd_pause(false)
		"stop":
			player.compass_auto_move = false
			player.compass_move_dir = Vector3.ZERO
			player.compass_target_label = ""
			return "Compass Auto-Move stopped."
		"move":
			if args.size() < 2:
				return "Usage: /compass move <N|NE|E|SE|S|SW|W|NW|degrees> [distance_m]"
			var deg := _compass_deg_from_token(args[1])
			var dist := clampf(float(args[2]) if args.size() > 2 else 25.0, 2.0, 400.0)
			var rad := deg_to_rad(deg)
			var dir := Vector3(sin(rad), 0.0, -cos(rad)).normalized()
			player.rotation.y = -rad
			var dest := player.global_position + dir * dist
			if world:
				dest = world.wrap_globe_position(dest)
				if not player.is_flying:
					dest.y = world.get_terrain_height(dest.x, dest.z) + 2.0
				world.update_chunks_around(dest)
			player.global_position = dest
			return "Compass moved %.0fm toward %03d° -> (%.0f, %.0f, %.0f)." % [dist, int(deg), dest.x, dest.y, dest.z]
		"walk", "auto":
			if args.size() < 2:
				return "Usage: /compass walk <N|NE|E|SE|S|SW|W|NW|degrees>"
			var deg := _compass_deg_from_token(args[1])
			var rad := deg_to_rad(deg)
			player.rotation.y = -rad
			player.compass_move_dir = Vector3(sin(rad), 0.0, -cos(rad)).normalized()
			player.compass_target_label = "%03d°" % int(deg)
			player.compass_auto_move = true
			player.compass_paused = false
			if world: world.is_paused = false
			return "Compass Auto-Walk heading %03d°! (Use /compass pause or /compass stop anytime)" % int(deg)
		"target":
			if args.size() < 2 or world == null:
				return "Usage: /compass target <hub|tinkertown|harbor|whisperwoods|desert|tundra|ashlands|shrine>"
			var tkey := args[1].to_lower()
			var spots := {
				"hub": Vector3(0, 0, 6), "tinkertown": Vector3(68, 0, 54), "harbor": Vector3(132, 0, 8),
				"whisperwoods": Vector3(-72, 0, -56), "desert": Vector3(88, 0, -76),
				"tundra": Vector3(-86, 0, 68), "ashlands": Vector3(12, 0, -112)
			}
			var dest := Vector3.ZERO
			if tkey == "shrine" and not world.pathway_shrines.is_empty():
				dest = world.pathway_shrines[0]["pos"]
			elif spots.has(tkey):
				dest = spots[tkey]
			else:
				return "Unknown target '%s'. Options: hub, tinkertown, harbor, whisperwoods, desert, tundra, ashlands, shrine" % tkey
			var to_t := dest - player.global_position
			to_t.y = 0.0
			if to_t.length() > 0.2:
				player.rotation.y = atan2(-to_t.x, -to_t.z)
				player.compass_move_dir = to_t.normalized()
				player.compass_target_label = tkey.capitalize()
				player.compass_auto_move = true
				player.compass_paused = false
				world.is_paused = false
			return "Compass locked & auto-walking toward [%s] (%.0fm away). Use /compass pause or /compass stop." % [tkey.capitalize(), to_t.length()]
		_:
			var deg := _compass_deg_from_token(sub)
			player.rotation.y = -deg_to_rad(deg)
			return "Compass heading rotated to %03d°." % int(deg)

func _cmd_summon(args: PackedStringArray) -> String:
	if world == null or player == null:
		return "World unavailable."
	if args.is_empty() or args[0].to_lower() == "list":
		return "ARK-Style Species: " + ", ".join(EnemyEntity.SPECIES_CATALOG.keys())
	var sp_query := args[0].to_lower()
	var matched := ""
	for sp in EnemyEntity.SPECIES_CATALOG.keys():
		if String(sp).to_lower() == sp_query or String(sp).to_lower().begins_with(sp_query):
			matched = String(sp)
			break
	if matched.is_empty():
		return "Species '%s' not found. Use /summon list." % args[0]
	var lvl := clampi(int(args[1]) if args.size() > 1 else randi_range(5, 85), 1, 150)
	var forward := -player.transform.basis.z.normalized()
	var pos := player.global_position + forward * 10.0
	pos.y = world.get_terrain_height(pos.x, pos.z) + 1.5
	var enemy := EnemyEntity.new()
	enemy.name = "Summoned_%s_%d" % [matched, randi() % 9999]
	world.get_parent().add_child(enemy)
	enemy.setup_species(matched, lvl, pos, player, progression)
	if enemy_spawn_hook.is_valid():
		enemy_spawn_hook.call(enemy, matched)
	return "Summoned ARK-style [%s] (Lvl %d, %s)!" % [matched, lvl, enemy.temperament]

func _cmd_killall() -> String:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e := node as EnemyEntity
			if e.is_tamed:
				continue
			if e.is_duel_opponent and e == active_duel_enemy:
				active_duel_enemy = null
			e.hp = e.max_hp
			e.stun_timer = 0.0
			e.knocked_out_timer = 0.0
			if e.name.begins_with("Summoned_") or e.name.begins_with("Duel_") or e.name.begins_with("CreativeSpawn_"):
				e.queue_free()
			else:
				e.global_position = e.spawn_origin
				e.velocity = Vector3.ZERO
			count += 1
	return "Cleared/reset %d wild & summoned creatures (tamed mounts spared)." % count

func _cmd_tp(args: PackedStringArray) -> String:
	if player == null or args.size() < 3:
		return "Usage: /tp <x> <y> <z>"
	var dest := Vector3(float(args[0]), float(args[1]), float(args[2]))
	player.global_position = dest
	if world:
		world.update_chunks_around(dest)
	return "Teleported to (%.0f, %.0f, %.0f)." % [dest.x, dest.y, dest.z]

func _cmd_tpbiome(args: PackedStringArray) -> String:
	if world == null or player == null:
		return "World unavailable."
	var biome_spots := {
		"hub": Vector3(0, 2.2, 6),
		"tinkertown": Vector3(68, 4.0, 54),
		"whisperwoods": Vector3(-72, 6.0, -56),
		"desert": Vector3(88, 5.0, -76),
		"tundra": Vector3(-86, 8.0, 68),
		"ashlands": Vector3(12, 8.0, -112),
		"harbor": Vector3(132, 3.0, 8),
		"ironspire": Vector3(72, 4.0, 48),
		"embercliff": Vector3(72, 4.0, 48)
	}
	if args.is_empty() or args[0].to_lower() == "list":
		return "Biomes: " + ", ".join(biome_spots.keys())
	var key := args[0].to_lower()
	if not biome_spots.has(key):
		return "Unknown biome '%s'. Use /tpbiome list." % key
	var p: Vector3 = biome_spots[key]
	p.y = world.get_terrain_height(p.x, p.z) + 2.5
	player.global_position = p
	world.update_chunks_around(p)
	return "Teleported to biome [%s] at (%.0f, %.0f, %.0f)!" % [key.capitalize(), p.x, p.y, p.z]

func _cmd_time(args: PackedStringArray) -> String:
	if world == null or args.is_empty():
		return "Usage: /time <dawn|day|noon|dusk|night|0-23>"
	var t := args[0].to_lower()
	var hour := 12.0
	match t:
		"dawn": hour = 6.0
		"day": hour = 9.0
		"noon": hour = 12.0
		"dusk": hour = 18.5
		"night": hour = 23.0
		_: hour = clampf(float(t), 0.0, 23.9)
	world.time_of_day_sec = (hour / 24.0) * WorldManager.DAY_CYCLE_SECONDS
	return "World time set to %s." % world.get_time_string()

func _cmd_weather(args: PackedStringArray) -> String:
	if weather_system == null:
		return "Weather system unavailable."
	if args.is_empty() or args[0].to_lower() == "status":
		var summary: Dictionary = weather_system.get_status_summary()
		var effects_arr: Array = summary.get("effects", []) as Array
		var effect_strs: PackedStringArray = PackedStringArray()
		for eff in effects_arr:
			effect_strs.append(String(eff))
		var eff_tag: String = (" | Effects: " + ", ".join(effect_strs)) if not effect_strs.is_empty() else ""
		return "Weather: %s [%s] | Biome: %s | Wind: %.1fm/s | Wet: %.0f%% | Snow: %.0f%% | %.0fs left%s" % [
			String(summary.get("label", "Clear Skies")),
			String(summary.get("state", "CLEAR")),
			String(summary.get("biome", "Unknown")),
			float(summary.get("wind_speed", 0.0)),
			float(summary.get("wetness", 0.0)) * 100.0,
			float(summary.get("snow_cover", 0.0)) * 100.0,
			float(summary.get("remaining_sec", 0.0)),
			eff_tag
		]
	var token: String = args[0].to_lower()
	var has_explicit_dur: bool = args.size() > 1 and args[1].is_valid_float()
	var dur: float = clampf(float(args[1]), 10.0, 3600.0) if has_explicit_dur else -1.0
	if token == "crisis":
		var crisis_res: Dictionary = weather_system.trigger_crisis(dur) if has_explicit_dur else weather_system.trigger_crisis()
		return String(crisis_res.get("message", "Weather crisis triggered."))
	var res: Dictionary = weather_system.set_weather(token, dur)
	if not bool(res.get("ok", false)):
		return "Usage: /weather <clear|overcast|rain|wind|snow|blood_tempest|ash_blizzard|astral_maelstrom|crisis|status> [duration_sec]"
	return String(res.get("message", "Weather updated."))

func _cmd_biome_pos() -> String:
	if player == null or world == null:
		return "Unavailable."
	var b := world.get_biome_at(player.global_position.x, player.global_position.z)
	return "Biome: %s | Region: %s | Pos: (%.1f, %.1f, %.1f)" % [b, player.current_region, player.global_position.x, player.global_position.y, player.global_position.z]

func _cmd_speed(args: PackedStringArray) -> String:
	if player == null or args.is_empty():
		return "Usage: /speed <0.5-5.0>"
	player.speed_multiplier = clampf(float(args[0]), 0.5, 5.0)
	return "Movement/Flight speed multiplier set to %.2fx." % player.speed_multiplier

func _cmd_fov(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /fov <60-110>"
	settings_system.camera_fov = clampf(float(args[0]), 60.0, 110.0)
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Camera FOV set to %.0f°." % settings_system.camera_fov

func _cmd_sensitivity(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /sensitivity <0.1-3.0>"
	settings_system.mouse_sensitivity = clampf(float(args[0]), 0.1, 3.0)
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Mouse sensitivity set to %.2fx." % settings_system.mouse_sensitivity

func _cmd_render(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /render <150-1200>"
	settings_system.render_distance = clampf(float(args[0]), 150.0, 1200.0)
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Render distance set to %.0fm." % settings_system.render_distance

func _cmd_chunks(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /chunks <1-6>"
	settings_system.chunk_load_radius = clampi(int(args[0]), 1, 6)
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	var side := settings_system.chunk_load_radius * 2 + 1
	return "Chunk loading radius set to %d (%dx%d chunks)." % [settings_system.chunk_load_radius, side, side]

func _cmd_particles(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /particles <all|decreased|minimal|off>"
	match args[0].to_lower():
		"all": settings_system.particles_mode = "All"
		"decreased": settings_system.particles_mode = "Decreased"
		"minimal": settings_system.particles_mode = "Minimal"
		"off": settings_system.particles_mode = "Off"
		_: return "Options: all, decreased, minimal, off"
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Particles mode set to [%s]." % settings_system.particles_mode

func _cmd_fx(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /fx <high_res|high|balanced|low_spark|off>"
	match args[0].to_lower():
		"high_res", "high-res", "highres", "ultra": settings_system.effects_mode = "High-Res Effects"
		"high", "effect": settings_system.effects_mode = "High (Effect Mode)"
		"balanced": settings_system.effects_mode = "Balanced"
		"low_spark", "lowspark": settings_system.effects_mode = "Low Spark"
		"off": settings_system.effects_mode = "Off"
		_: return "Options: high_res, high, balanced, low_spark, off"
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Special Effects mode set to [%s]." % settings_system.effects_mode

func _cmd_power(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /power <high|balanced|low>"
	match args[0].to_lower():
		"high": settings_system.power_mode = "High Fidelity"
		"balanced": settings_system.power_mode = "Balanced"
		"low": settings_system.power_mode = "Low Power Mode"
		_: return "Options: high, balanced, low"
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Power mode set to [%s]." % settings_system.power_mode

func _cmd_controller(args: PackedStringArray) -> String:
	if settings_system == null:
		return "Settings system unavailable."
	var ss := settings_system
	var sub := args[0].to_lower() if args.size() > 0 else "status"
	var val := args[1] if args.size() > 1 else ""
	var msg := ""
	match sub:
		"reset":
			ss.reset_controller_defaults()
			msg = "Controller settings reset to defaults."
		"layout", "preset":
			var want := ""
			for pr in ControllerConfig.LAYOUT_PRESETS:
				if pr.to_lower().replace(" ", "").replace("-", "") == val.to_lower().replace("_", "").replace("-", ""):
					want = pr
			if want == "":
				return "Usage: /controller layout <%s>" % "|".join(PackedStringArray(ControllerConfig.LAYOUT_PRESETS))
			ss.apply_controller_preset(want)
			msg = "Controller layout set to %s." % want
		"vibration", "rumble":
			if val.is_valid_float():
				ss.pad_vibration_strength = clampf(val.to_float() / 100.0, 0.0, 1.0)
				ss.pad_vibration_enabled = ss.pad_vibration_strength > 0.0
			else:
				ss.pad_vibration_enabled = val.to_lower() in ["on", "true", "1"]
			msg = "Vibration %s (%.0f%%)." % ["ON" if ss.pad_vibration_enabled else "OFF", ss.pad_vibration_strength * 100.0]
		"aimassist", "aa":
			var lvl := val.capitalize()
			if not ControllerConfig.AIM_ASSIST_LEVELS.has(lvl):
				return "Usage: /controller aimassist <off|low|standard|strong>"
			ss.pad_aim_assist = lvl
			msg = "Aim Assist: %s." % lvl
		"invert":
			match val.to_lower():
				"x":
					ss.pad_invert_x = not ss.pad_invert_x
				"y":
					ss.pad_invert_y = not ss.pad_invert_y
				_:
					return "Usage: /controller invert <x|y>"
			msg = "Invert X: %s | Invert Y: %s." % [ss.pad_invert_x, ss.pad_invert_y]
		_:
			return "Controller: layout %s | look %.2f/%.2f | ADS %.2f | deadzones L %.2f R %.2f | curve %s | aim assist %s | vibration %s %.0f%% | prompts %s" % [ss.pad_layout_preset, ss.pad_look_sens_x, ss.pad_look_sens_y, ss.pad_ads_sens, ss.pad_left_deadzone, ss.pad_right_deadzone, ss.pad_response_curve, ss.pad_aim_assist, "on" if ss.pad_vibration_enabled else "off", ss.pad_vibration_strength * 100.0, ss.get_prompt_style()]
	ss.apply_all(player, world, optimizer, dialogue_system)
	return msg

func _cmd_preset(args: PackedStringArray) -> String:
	if settings_system == null or args.is_empty():
		return "Usage: /preset <low_power|low_spark|balanced|effect|high_res|ultra>"
	var msg := settings_system.apply_preset(args[0])
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return msg

func _cmd_favorability(args: PackedStringArray) -> String:
	if story_system == null or args.size() < 2:
		return "Usage: /favorability <race> <-35..35>"
	var val := clampi(int(args[args.size() - 1]), -35, 35)
	var query := " ".join(args.slice(0, args.size() - 1)).to_lower()
	for rname in story_system.race_favorability.keys():
		if String(rname).to_lower().begins_with(query):
			story_system.race_favorability[rname] = val
			return "Set %s favorability to %+d (%s)." % [rname, val, story_system.get_favorability_label(String(rname))]
	return "Race '%s' not found." % query

func _cmd_banner(args: PackedStringArray) -> String:
	if story_system == null or args.is_empty():
		return "Usage: /banner <on|off>"
	story_system.neutral_banner_owned = true
	story_system.neutral_banner_active = args[0].to_lower() in ["on", "true", "1"]
	if story_system.neutral_banner_active:
		story_system.unlock_achievement("neutral_envoy")
		story_system.notify("banner", 1, progression)
	return "Neutral Banner: %s." % ("RAISED (Neutral 1.0x)" if story_system.neutral_banner_active else "LOWERED")

func _cmd_cutscene(args: PackedStringArray) -> String:
	if dialogue_system == null or args.is_empty():
		return "Usage: /cutscene <prologue|awakening|tinkertown_arrival>"
	dialogue_system.play_cutscene(args[0].to_lower())
	return "Playing voiced cutscene [%s]..." % args[0].to_lower()

func _cmd_creative(_args: PackedStringArray) -> String:
	var hud_node: Node = get_parent().get_node_or_null("HUD") if get_parent() != null else null
	if hud_node != null and hud_node.has_method("toggle_creative_menu"):
		hud_node.call("toggle_creative_menu", true)
		return "Opened Creative Spawn Menu! Press [E] or [I] anytime."
	return _cmd_gamemode(PackedStringArray(["creative"]))

func _cmd_keybinds(args: PackedStringArray) -> String:
	if settings_system == null:
		return "Settings system unavailable."
	if args.is_empty():
		return "Keyboard Preset: [%s] | Usage: /keybinds <default|minecraft>" % settings_system.keyboard_preset
	var want := args[0].to_lower()
	if want not in ["default", "minecraft"]:
		return "Usage: /keybinds <default|minecraft>"
	settings_system.keyboard_preset = want
	settings_system.apply_keyboard_preset(want)
	settings_system.apply_all(player, world, optimizer, dialogue_system)
	return "Keyboard preset set to [%s] (%s)." % [want.capitalize(), "E=Inventory, Shift=Crouch, Ctrl=Sprint, R=Interact" if want == "minecraft" else "E=Interact, I=Inventory, Shift=Sprint, Ctrl=Crouch"]

func _cmd_mission(args: PackedStringArray) -> String:
	if story_system == null or progression == null:
		return "Story system unavailable."
	if args.is_empty() or args[0].to_lower() == "list":
		return "Main IDs: act1_01..act1_40, act2_01..act2_40 | Side IDs: sq_01..sq_20 | " + story_system.get_active_quest_hud_line()
	var sub := args[0].to_lower()
	if sub == "track" and args.size() > 1:
		if story_system.has_method("set_tracked_quest") and bool(story_system.call("set_tracked_quest", args[1])):
			return "Now tracking quest [%s]." % args[1]
		return "Unknown quest ID '%s'." % args[1]
	if sub == "complete" and args.size() > 1:
		var mid := args[1]
		var ok_m := story_system.complete_main_mission(mid, progression)
		var ok_s := story_system.complete_side_mission(mid, progression)
		if not ok_m and not ok_s:
			return "Unknown or already completed mission '%s'." % mid
		return "Completed mission [%s]." % mid
	return "Usage: /mission <list|track <id>|complete <id>>"

func _cmd_achievement(args: PackedStringArray) -> String:
	if story_system == null or args.is_empty():
		return "Usage: /achievement <id|all|list>"
	var tok := args[0].to_lower()
	if tok == "list":
		var done := 0
		for k in story_system.achievements.keys():
			if bool(story_system.achievements[k].get("unlocked", false)):
				done += 1
		return "Achievements: %d / %d unlocked. Open [J] -> Achievements tab to browse all." % [done, story_system.achievements.size()]
	if tok == "all":
		var unlocked_n := 0
		for k in story_system.achievements.keys():
			if not bool(story_system.achievements[k].get("unlocked", false)):
				story_system.achievements[k]["unlocked"] = true
				unlocked_n += 1
		if unlocked_n > 0:
			story_system.achievement_unlocked.emit("All %d Achievements Unlocked!" % story_system.achievements.size(), "Completed every milestone in the realm.")
		return "Unlocked %d remaining achievements (%d total)!" % [unlocked_n, story_system.achievements.size()]
	if not story_system.achievements.has(args[0]):
		return "Unknown achievement ID '%s'." % args[0]
	var ok_a := story_system.unlock_achievement(args[0])
	return "Unlocked achievement [%s]!" % args[0] if ok_a else "Achievement [%s] was already unlocked." % args[0]

func _cmd_save(args: PackedStringArray = PackedStringArray()) -> String:
	if save_manager == null:
		return "Save system unavailable."
	var slot := args[0].to_lower() if args.size() > 0 else "manual"
	if not SaveManager.SLOT_PATHS.has(slot):
		return "Usage: /save [manual|auto]"
	var ok := save_manager.save_game(slot, true)
	return "Saved full game (%s slot): %s" % [slot, "OK" if ok else "FAILED"]

func _cmd_load(args: PackedStringArray) -> String:
	if save_manager == null:
		return "Save system unavailable."
	var slot := args[0].to_lower() if args.size() > 0 else ""
	if not slot.is_empty() and not SaveManager.SLOT_PATHS.has(slot):
		return "Usage: /load [manual|auto] (no argument = most recent save)"
	if save_manager.load_game(slot):
		return "Game loaded (%s)." % (slot if not slot.is_empty() else "most recent save")
	return "Load failed — no save found in that slot."

func _cmd_seed(args: PackedStringArray) -> String:
	if world == null:
		return "World unavailable."
	if args.is_empty():
		var c := world.world_to_chunk(player.global_position if player else Vector3.ZERO)
		return "World Seed: %d | Chunk: (%d, %d) | Biome: %s" % [world.world_seed, c.x, c.y, world.get_biome_at(player.global_position.x if player else 0.0, player.global_position.z if player else 0.0)]
	var raw := args[0].strip_edges()
	var next_seed := randi_range(100000, 999999999) if raw.to_lower() == "random" else (int(raw) if raw.is_valid_int() else int(abs(raw.hash())))
	world.set_world_seed(next_seed)
	if player != null:
		var gy := world.get_terrain_height(player.global_position.x, player.global_position.z)
		player.global_position.y = maxf(gy, world.get_ocean_wave_height(player.global_position.x, player.global_position.z)) + 2.2
		player.velocity = Vector3.ZERO
		world.update_chunks_around(player.global_position)
	return "Generated world with Seed [%d]." % next_seed

func _cmd_build(args: PackedStringArray) -> String:
	if player == null:
		return "Player unavailable."
	var tok := args[0] if args.size() > 0 else ""
	return player.toggle_build_mode(tok)

func _cmd_mine() -> String:
	if player == null:
		return "Player unavailable."
	var res := player.harvest_nearest_resource()
	if not bool(res.get("ok", false)):
		return "No mineable ore vein, tree, or boulder within 5.5m."
	return "Harvested %s (+%d %s, +%dg)." % [res["kind"], int(res.get("qty", 1)), res["material"], int(res.get("gold", 4))]

func _cmd_chunkinfo() -> String:
	if world == null or player == null:
		return "World/Player unavailable."
	var c := world.world_to_chunk(player.global_position)
	var reg := world.region_store.region_of(c) if world.region_store != null else Vector2i.ZERO
	var explored := world.region_store.explored_chunks.size() if world.region_store != null else 0
	var dirty := world.region_store.get_dirty_region_count() if world.region_store != null else 0
	var active := optimizer.active_chunk_ring.size() if optimizer != null else world.chunk_nodes.size()
	var cap := optimizer.get_max_active_chunks() if optimizer != null else 0
	return "Seed: %d | Chunk: (%d, %d) | Region: (%d, %d) | Biome: %s | Active: %d/%d | Warm Cache: %d | Explored: %d | Dirty Regions: %d" % [
		world.world_seed, c.x, c.y, reg.x, reg.y,
		world.get_biome_at(player.global_position.x, player.global_position.z),
		active, cap, world._warm_mesh_cache.size(), explored, dirty
	]

func _cmd_settings(args: PackedStringArray) -> String:
	if settings_system == null:
		return "Settings system unavailable."
	if args.size() > 0 and args[0].to_lower() == "reset":
		settings_system.reset_all_defaults()
		settings_system.apply_all(player, world, optimizer, dialogue_system)
		return "All settings reset to factory defaults."
	var s := settings_system
	return "Settings [Esc]: Display %s | VSync %s | FPS %s | Scale %.0f%% | Render %.0fm | Chunks %d (%dx%d) | Audio Master %.0f%% Voice %.0f%% Ambient %.0f%% | CamDist %.1fm | ShiftLock %s | SafeChat %s | Join %s" % [
		s.display_mode, s.vsync_mode, s.fps_cap_mode, s.render_scale * 100.0, s.render_distance,
		s.chunk_load_radius, s.chunk_load_radius * 2 + 1, s.chunk_load_radius * 2 + 1,
		s.master_volume * 100.0, s.voice_volume * 100.0, s.ambient_volume * 100.0,
		s.camera_distance, "ON" if s.shift_lock_enabled else "OFF",
		"ON" if s.safe_chat_filter else "OFF", s.multiplayer_join_policy
	]
