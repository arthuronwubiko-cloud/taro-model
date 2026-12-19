extends TarosTestSuite

const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const SaveManagerScript := preload("res://scripts/systems/save_manager.gd")
const SaveMigrationScript := preload("res://scripts/core/save_migrations.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")
const TeleportScript := preload("res://scripts/systems/teleport_system.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")


func suite_name() -> String:
	return "save_and_core_loop"


func test_core_loop_stages_and_save_manager_round_trip() -> void:
	var progression: Node = track_node(ProgressionScript.new())
	var combat: Node = track_node(CombatScript.new())
	var story: Node = track_node(StoryScript.new())
	story._build_campaign_quests_and_achievements()
	var skill_tree: Node = track_node(SkillScript.new())
	var loop: Node = track_node(CoreLoopScript.new())
	loop.setup(progression, combat, story, skill_tree, null, null)
	loop.start()
	assert_eq(loop.stage, CoreLoopScript.Stage.AWAKEN, "core loop starts in AWAKEN stage")

	story.set_stat_max("shrine", 1, progression)
	loop._process(1.0 / 60.0)
	assert_eq(loop.stage, CoreLoopScript.Stage.EQUIP, "shrine interaction advances core loop to EQUIP")

	combat.acquire_weapon(0)
	loop._process(1.0 / 60.0)
	assert_eq(loop.stage, CoreLoopScript.Stage.PRACTICE, "acquiring a weapon advances core loop to PRACTICE")

	for _i in range(3):
		loop.record_attack()
	assert_eq(loop.stage, CoreLoopScript.Stage.CONFRONT, "three attacks advance core loop to CONFRONT")

	loop._advance_to(CoreLoopScript.Stage.UPGRADE)
	var reward: Dictionary = loop.choose_upgrade("vanguard")
	assert_true(bool(reward.get("ok", false)), "choose_upgrade applies reward")
	assert_true(loop.completed and skill_tree.has_skill("c_root"), "completing core loop unlocks branch root")

	var restored: Node = track_node(CoreLoopScript.new())
	restored.from_save_dict(loop.to_save_dict())
	assert_true(restored.completed and restored.stage == CoreLoopScript.Stage.COMPLETE, "core loop save restores COMPLETE state")

	var save_manager: Node = track_node(SaveManagerScript.new())
	save_manager.setup(null, progression, combat, null, story, skill_tree, null, null, null, null, null, loop)
	var payload: Dictionary = save_manager.build_payload()

	var r_prog: Node = track_node(ProgressionScript.new())
	var r_cmb: Node = track_node(CombatScript.new())
	var r_story: Node = track_node(StoryScript.new())
	r_story._build_campaign_quests_and_achievements()
	var r_st: Node = track_node(SkillScript.new())
	var r_loop: Node = track_node(CoreLoopScript.new())
	var r_sm: Node = track_node(SaveManagerScript.new())
	r_sm.setup(null, r_prog, r_cmb, null, r_story, r_st, null, null, null, null, null, r_loop)
	r_sm.apply_payload(payload)
	assert_true(r_loop.completed and r_loop.stage == CoreLoopScript.Stage.COMPLETE, "SaveManager round-trip restores core loop completion")


func test_save_migration_v3_and_empty_rejection() -> void:
	var legacy: Dictionary = {
		"version": 3,
		"progression": {"character_name": "Legacy Traveler"},
		"combat": {"weapons": [{"index": 0, "rarity": 0}]},
		"story": {"stats": {"shrine": 1}},
	}
	var migrated: Dictionary = SaveMigrationScript.migrate(legacy)
	assert_true(bool(migrated.get("ok", false)), "version 3 save migrates cleanly")
	var payload: Dictionary = migrated.get("payload", {}) as Dictionary
	assert_eq(int(payload.get("version", 0)), SaveMigrationScript.CURRENT_VERSION, "migration stamps CURRENT_VERSION")
	var core_loop_dict: Dictionary = payload.get("core_loop", {}) as Dictionary
	assert_eq(int(core_loop_dict.get("stage", -1)), 2, "migration infers core-loop stage from legacy shrine/weapon progress")
	assert_false(bool((SaveMigrationScript.migrate({}) as Dictionary).get("ok", false)), "empty save payload is rejected")


func test_atomic_save_backup_rotation_and_corruption_recovery() -> void:
	var optimizer: Node = track_node(OptimizerScript.new())
	var path: String = track_user_path("user://test_atomic_save_isolated.zstd")
	track_user_path(path + ".bak")
	track_user_path(path + ".tmp")

	assert_true(optimizer.save_game_hdd_compressed(path, {"version": 4, "marker": "first"}), "first save writes atomically")
	assert_true(optimizer.save_game_hdd_compressed(path, {"version": 4, "marker": "second"}), "second save rotates verified backup")

	var corrupt: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(corrupt, "opened primary save for corruption test")
	if corrupt != null:
		corrupt.store_string("not-a-valid-save-payload")
		corrupt.close()

	var recovered: Dictionary = optimizer.load_game_hdd_compressed(path)
	assert_eq(String(recovered.get("marker", "")), "first", "corrupt primary save falls back to previous backup")


func test_progression_combat_and_teleport_save_round_trip() -> void:
	var p1: Node = track_node(ProgressionScript.new())
	p1.level = 12
	p1.race_name = "Dragonborn"
	p1.sync_race_bonuses("Dragonborn")
	p1.pathway = "Solar Herald"
	p1.sequence_rank = 6
	p1.gold_pounds = 420
	p1.alchemy_spirit_bonus = 25.0
	p1.recompute_derived_pools()

	var cmb1: Node = track_node(CombatScript.new())
	cmb1.acquire_weapon(2, CatalogScript.LootRarity.EPIC)
	cmb1.acquire_hook(1)
	cmb1.equip_armor(2, p1)
	cmb1.active_slot = 2

	var tp1: Node = track_node(TeleportScript.new())
	tp1.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp1.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp1.discover_waygate("tinkertown", p1)
	tp1.place_personal_anchor(Vector3(10, 2, 10), "Dawnlight", null)

	var p2: Node = track_node(ProgressionScript.new())
	p2.from_save_dict(p1.to_save_dict())
	var cmb2: Node = track_node(CombatScript.new())
	cmb2.from_save_dict(cmb1.to_save_dict())
	cmb2.sync_armor_bonus(p2)
	var tp2: Node = track_node(TeleportScript.new())
	tp2.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp2.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp2.from_save_dict(tp1.to_save_dict(), null)

	assert_eq(p2.level, 12, "progression round-trip restores level")
	assert_eq(p2.race_name, "Dragonborn", "progression round-trip restores race")
	assert_eq(p2.pathway, "Solar Herald", "progression round-trip restores pathway")
	assert_approx(p2.max_hp, p1.max_hp, 0.01, "progression round-trip restores derived max_hp")
	assert_approx(p2.max_spirituality, p1.max_spirituality, 0.01, "progression round-trip restores derived max_spirituality")
	assert_true(cmb2.has_any_weapon() and cmb2.has_any_hook() and cmb2.active_slot == 2, "combat round-trip restores weapons, hooks, and active slot")
	var tinkertown_wg: Dictionary = tp2.waygates[1] as Dictionary
	assert_true(bool(tinkertown_wg.get("unlocked", false)) and tp2.personal_anchors.size() == 1, "teleport round-trip restores unlocked waygates and anchors")

	for a_var in tp1.personal_anchors:
		var a: Dictionary = a_var as Dictionary
		if is_instance_valid(a.get("node")):
			track_node(a.get("node") as Node)
	for a2_var in tp2.personal_anchors:
		var a2: Dictionary = a2_var as Dictionary
		if is_instance_valid(a2.get("node")):
			track_node(a2.get("node") as Node)
