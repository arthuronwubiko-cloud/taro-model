class_name SaveManager
extends Node

## Unified Save / Load for every gameplay system (Legends of the Taros).
## - Slots: "auto" (autosave after quest completion, throttled) and "manual" (/save or Map panel button).
## - Single ZSTD-compressed file per slot (HDD-friendly) via LowSpecMemoryAndHDDOptimizer.
## - Restores Progression, Combat (weapons/hooks/armor/materials), Story (quests/achievements/favorability),
##   Skill Tree, Aura (Haki), player position, and duel record.

signal save_event(msg: String)

const SAVE_VERSION := SaveMigration.CURRENT_VERSION
const SLOT_PATHS := {
	"auto": "user://taros_autosave.zstd",
	"manual": "user://legends_of_taros_save.zstd"
}
const AUTOSAVE_MIN_INTERVAL_MS := 20000

var optimizer: LowSpecMemoryAndHDDOptimizer
var progression: ProgressionSystem
var combat: CombatAndCraftingSystem
var racial: RacialAbilityController
var story: StoryAndFactionSystem
var skill_tree: SkillTreeSystem
var aura_haki: AuraHakiSystem
var player: PlayerController
var command_system: CommandSystem
var teleport_system: TeleportSystem
var world_manager: WorldManager
var core_loop: CoreLoopSystem
var weather_system: WeatherCrisisSystem = null
var guild_system: GuildSystem = null
var is_applying_save: bool = false
var _last_autosave_ms: int = -AUTOSAVE_MIN_INTERVAL_MS

func setup(opt: LowSpecMemoryAndHDDOptimizer, prog: ProgressionSystem, cmb: CombatAndCraftingSystem,
		rac: RacialAbilityController, sty: StoryAndFactionSystem, sk: SkillTreeSystem,
		haki: AuraHakiSystem, ply: PlayerController, cmd: CommandSystem,
		tp_sys: TeleportSystem = null, wld: WorldManager = null, loop: CoreLoopSystem = null,
		wth_sys: WeatherCrisisSystem = null) -> void:
	optimizer = opt
	progression = prog
	combat = cmb
	racial = rac
	story = sty
	skill_tree = sk
	aura_haki = haki
	player = ply
	command_system = cmd
	teleport_system = tp_sys
	world_manager = wld
	core_loop = loop
	weather_system = wth_sys
	if story:
		story.mission_completed.connect(func(_c: String, _t: String, _r: String): call_deferred("autosave"))

func has_save(slot: String = "manual") -> bool:
	return FileAccess.file_exists(String(SLOT_PATHS.get(slot, SLOT_PATHS["manual"])))

func get_latest_slot() -> String:
	## Returns the most recently written slot, or "" if none exists.
	var best := ""
	var best_t := -1
	for slot in SLOT_PATHS.keys():
		var p := String(SLOT_PATHS[slot])
		if FileAccess.file_exists(p):
			var t := FileAccess.get_modified_time(p)
			if t > best_t:
				best_t = t
				best = String(slot)
	return best

func autosave() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_autosave_ms < AUTOSAVE_MIN_INTERVAL_MS:
		return
	_last_autosave_ms = now
	save_game("auto", true)

func save_game(slot: String = "manual", quiet: bool = false) -> bool:
	if optimizer == null or progression == null:
		return false
	if world_manager != null and world_manager.region_store != null:
		if world_manager.region_store.storage_namespace != slot:
			world_manager.region_store.copy_to_namespace(slot)
		world_manager.region_store.flush_all_dirty()
	var path := String(SLOT_PATHS.get(slot, SLOT_PATHS["manual"]))
	var ok := optimizer.save_game_hdd_compressed(path, build_payload())
	if not quiet or not ok:
		save_event.emit("%s save to %s: %s" % [slot.capitalize(), path, "SUCCESS" if ok else "FAILED"])
	return ok

func load_game(slot: String = "") -> bool:
	if optimizer == null:
		return false
	if slot.is_empty():
		slot = get_latest_slot()
		if slot.is_empty():
			save_event.emit("No save file found.")
			return false
	var data := optimizer.load_game_hdd_compressed(String(SLOT_PATHS.get(slot, SLOT_PATHS["manual"])))
	if data.is_empty():
		save_event.emit("Save slot '%s' is empty or unreadable." % slot)
		return false
	var migration := SaveMigration.migrate(data)
	if not bool(migration.get("ok", false)):
		save_event.emit(String(migration.get("message", "Save validation failed.")))
		return false
	apply_payload(migration["payload"] as Dictionary, slot)
	if int(migration.get("from_version", SAVE_VERSION)) < SAVE_VERSION:
		save_event.emit("Migrated save from v%d to v%d." % [migration["from_version"], SAVE_VERSION])
	save_event.emit("Loaded %s save (Lvl %d %s, %s)." % [slot, progression.level, progression.race_name, progression.pathway])
	return true

func build_payload() -> Dictionary:
	var d := {"version": SAVE_VERSION, "timestamp": Time.get_unix_time_from_system()}
	d["progression"] = progression.to_save_dict()
	if combat: d["combat"] = combat.to_save_dict()
	if story: d["story"] = story.to_save_dict()
	if skill_tree:
		d["skill_tree"] = {"points": skill_tree.skill_points, "nodes": skill_tree.unlocked_nodes.keys()}
	if aura_haki:
		d["haki"] = {
			"arm_unlocked": aura_haki.armament_unlocked, "arm_active": aura_haki.armament_active,
			"arm_xp": aura_haki.armament_xp, "arm_stage": aura_haki.armament_stage,
			"obs_unlocked": aura_haki.observation_unlocked, "obs_active": aura_haki.observation_active,
			"obs_xp": aura_haki.observation_xp
		}
	if teleport_system:
		d["teleport"] = teleport_system.to_save_dict()
	if world_manager:
		d["world"] = {
			"seed": world_manager.world_seed,
			"region_namespace": world_manager.region_store.storage_namespace if world_manager.region_store != null else "default",
			"time_of_day_sec": world_manager.time_of_day_sec,
			"discovered_regions": world_manager.discovered_regions.duplicate()
		}
	if player:
		var p := player.global_position if player.is_inside_tree() else player.position
		var rp := player.respawn_position
		d["player"] = {
			"pos": [p.x, p.y, p.z],
			"rot_y": player.rotation.y,
			"respawn_pos": [rp.x, rp.y, rp.z],
			"body_type": player.body_type
		}
		var app_data := player.appearance_state.duplicate()
		if not app_data.has("body_type"):
			app_data["body_type"] = player.body_type
		d["appearance"] = app_data
	if command_system:
		d["duel_wins"] = command_system.duel_wins
	if core_loop:
		d["core_loop"] = core_loop.to_save_dict()
	if guild_system:
		d["guild"] = guild_system.to_save_dict()
	if weather_system:
		d["weather"] = weather_system.serialize_state()
	return d

func apply_payload(d: Dictionary, slot_hint: String = "manual") -> void:
	is_applying_save = true
	var saved_hp := -1.0
	var saved_spirit := -1.0
	var saved_stamina := -1.0
	if world_manager and d.get("world") is Dictionary:
		var wd: Dictionary = d["world"] as Dictionary
		var saved_seed := int(wd.get("seed", WorldManager.DEFAULT_WORLD_SEED))
		var saved_ns := String(wd.get("region_namespace", slot_hint if not slot_hint.is_empty() else "manual"))
		world_manager.set_world_seed(saved_seed, saved_ns)
		world_manager.time_of_day_sec = float(wd.get("time_of_day_sec", world_manager.time_of_day_sec))
		var raw_reg = wd.get("discovered_regions", {})
		if raw_reg is Dictionary:
			world_manager.discovered_regions = (raw_reg as Dictionary).duplicate()
	var raw_pd = d.get("progression", {})
	if raw_pd is Dictionary and not (raw_pd as Dictionary).is_empty():
		var pd_dict: Dictionary = raw_pd as Dictionary
		saved_hp = float(pd_dict.get("hp", -1.0))
		saved_spirit = float(pd_dict.get("spirit", pd_dict.get("spirituality", -1.0)))
		saved_stamina = float(pd_dict.get("stamina", -1.0))
		progression.from_save_dict(pd_dict)
		if racial:
			racial.set_character_race(progression.race_name)
	if combat and d.get("combat") is Dictionary:
		combat.from_save_dict(d["combat"] as Dictionary)
		combat.sync_armor_bonus(progression)
		if not combat.is_slot_unlocked(combat.active_slot, progression):
			combat.active_slot = 1
			combat.loadout_changed.emit()
	if story and d.get("story") is Dictionary:
		story.from_save_dict(d["story"] as Dictionary)
	if skill_tree:
		if d.get("skill_tree") is Dictionary and not (d["skill_tree"] as Dictionary).is_empty():
			var sd: Dictionary = d["skill_tree"]
			skill_tree.skill_points = maxi(0, int(sd.get("points", 3)))
			skill_tree.unlocked_nodes.clear()
			var raw_nodes = sd.get("nodes", [])
			if raw_nodes is Array:
				for nid in raw_nodes:
					if SkillTreeSystem.NODES.has(String(nid)):
						skill_tree.unlocked_nodes[String(nid)] = true
		else:
			skill_tree.skill_points = 3
			skill_tree.unlocked_nodes.clear()
		skill_tree.sync_progression_bonuses(progression, false)
		skill_tree.skill_tree_changed.emit()
	if saved_hp >= 0.0:
		progression.hp = clampf(saved_hp, 1.0, progression.max_hp)
	if saved_spirit >= 0.0:
		progression.spirituality = clampf(saved_spirit, 0.0, progression.max_spirituality)
	if saved_stamina >= 0.0:
		progression.stamina = clampf(saved_stamina, 0.0, progression.max_stamina)
	if guild_system and d.get("guild") is Dictionary:
		guild_system.from_save_dict(d["guild"] as Dictionary)
	if aura_haki and d.get("haki") is Dictionary:
		var hd: Dictionary = d["haki"]
		aura_haki.armament_unlocked = bool(hd.get("arm_unlocked", false))
		aura_haki.armament_active = bool(hd.get("arm_active", false))
		aura_haki.armament_xp = int(hd.get("arm_xp", 0))
		aura_haki.armament_stage = clampi(int(hd.get("arm_stage", 0)), 0, AuraHakiSystem.ARMAMENT_STAGE_NAMES.size() - 1)
		aura_haki.observation_unlocked = bool(hd.get("obs_unlocked", false))
		aura_haki.observation_active = bool(hd.get("obs_active", false))
		aura_haki.observation_xp = int(hd.get("obs_xp", 0))
		aura_haki.observation_dodges = aura_haki.get_max_observation_dodges()
		aura_haki.armament_stage_changed.emit(aura_haki.armament_stage)
		aura_haki.observation_changed.emit()
	if teleport_system and d.get("teleport") is Dictionary:
		teleport_system.from_save_dict(d["teleport"] as Dictionary, world_manager)
	if player:
		var raw_pl = d.get("player", {})
		var fallback_body := "male"
		if raw_pl is Dictionary:
			var pl: Dictionary = raw_pl
			fallback_body = String(pl.get("body_type", "male"))
			var raw_rp = pl.get("respawn_pos", [])
			if raw_rp is Array and (raw_rp as Array).size() == 3:
				var rpa := raw_rp as Array
				player.respawn_position = Vector3(float(rpa[0]), float(rpa[1]), float(rpa[2]))
			var raw_pos = pl.get("pos", [])
			if raw_pos is Array and (raw_pos as Array).size() == 3:
				var pos: Array = raw_pos
				var target_pos := Vector3(float(pos[0]), float(pos[1]) + 0.5, float(pos[2]))
				if player.is_inside_tree():
					player.global_position = target_pos
				else:
					player.position = target_pos
				player.velocity = Vector3.ZERO
			player.rotation.y = float(pl.get("rot_y", 0.0))
			if world_manager and player.is_inside_tree():
				world_manager.update_chunks_around(player.global_position)
		var raw_app = d.get("appearance", {})
		if raw_app is Dictionary and not (raw_app as Dictionary).is_empty():
			var app_dict := (raw_app as Dictionary).duplicate()
			if not app_dict.has("body_type"):
				app_dict["body_type"] = fallback_body
			player.apply_appearance_by_keys(app_dict)
		else:
			player.set_body_type(fallback_body)
			player.update_race_appearance(progression.race_name)
		player.refresh_weapon_visual()
		player.refresh_pathway_evolution_visuals(true)
	if command_system:
		command_system.duel_wins = int(d.get("duel_wins", 0))
	if core_loop and d.get("core_loop") is Dictionary:
		core_loop.from_save_dict(d["core_loop"] as Dictionary)
	if weather_system:
		var raw_wth: Variant = d.get("weather", {})
		if raw_wth is Dictionary and not (raw_wth as Dictionary).is_empty():
			weather_system.deserialize_state(raw_wth as Dictionary)
		else:
			weather_system.set_weather(WeatherCrisisSystem.STATE_CLEAR, 180.0, true)
	is_applying_save = false
	progression.stats_changed.emit()
