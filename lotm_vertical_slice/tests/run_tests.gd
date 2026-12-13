extends SceneTree

## Dependency-free headless test runner (no GUT addon needed).
## Run from the project folder:
##   godot --headless --import            # first time only (builds the class_name cache)
##   godot --headless -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = at least one failure.

const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const TeleportScript := preload("res://scripts/systems/teleport_system.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const RacialScript := preload("res://scripts/systems/racial_abilities.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")
const PadScript := preload("res://scripts/systems/controller_config.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const RegionStoreScript := preload("res://scripts/world/chunk_region_store.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const CrossplayScript := preload("res://scripts/core/online_crossplay.gd")
const DialogueScript := preload("res://scripts/systems/dialogue_and_voice_system.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const MotionScript := preload("res://scripts/core/combat_motion_profiles.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const SaveManagerScript := preload("res://scripts/systems/save_manager.gd")
const SaveMigrationScript := preload("res://scripts/core/save_migrations.gd")
const BalanceScript := preload("res://scripts/core/balance_simulator.gd")
const FeedbackScript := preload("res://scripts/systems/combat_feedback_system.gd")
const DiagnosticsScript := preload("res://scripts/core/release_diagnostics.gd")
const AssetRegistryScript := preload("res://scripts/data/asset_3d_spec_registry.gd")
const ModelLoaderScript := preload("res://scripts/rendering/model_3d_loader.gd")
const Item3DCardScript := preload("res://scripts/ui/item_3d_viewport_card.gd")
const HumanoidRigScript := preload("res://scripts/entities/humanoid_rig.gd")
const HumanoidAnimScript := preload("res://scripts/entities/humanoid_animator.gd")
const CreatureRigScript := preload("res://scripts/entities/creature_rig.gd")

var _failures := 0
var _passes := 0

func _initialize() -> void:
	_test_quest_counts()
	_test_every_quest_has_achievement_and_trigger()
	_test_full_campaign_simulation()
	_test_soft_gate()
	_test_story_save_round_trip()
	_test_skill_tree_undo_and_respec()
	_test_base_hp_is_100()
	_test_controller_config()
	_test_authoritative_network_validation()
	_test_derived_pools_and_no_respec_exploit()
	_test_all_five_skill_tree_branches()
	_test_catalog_creatures_and_races()
	_test_weapon_motion_profiles_and_rigs()
	_test_core_loop_progression_and_save()
	_test_save_migration_and_recovery()
	_test_balance_invariants()
	_test_combat_feedback_and_diagnostics()
	_test_3d_asset_pipeline()
	_test_texture_and_vfx_resources()
	_test_progression_combat_teleport_save_round_trip()
	_test_endless_chunk_streaming_and_persistence()
	_test_escape_settings_and_moderation()
	_test_skeletal_rigs_and_articulation()
	print("\n=== %d passed, %d failed ===" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)

func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
	else:
		_failures += 1
		printerr("FAIL: " + label)

func _new_story() -> Node:
	var s: Node = StoryScript.new()
	s._build_campaign_quests_and_achievements()
	return s

func _count_prefix(s: Node, prefix: String) -> int:
	var n := 0
	for m in s.main_missions:
		if String(m["id"]).begins_with(prefix):
			n += 1
	return n

func _test_quest_counts() -> void:
	var s := _new_story()
	_check(_count_prefix(s, "act1_") == 40, "Act I has 40 main quests")
	_check(_count_prefix(s, "act2_") == 40, "Act II has 40 main quests")
	_check(s.side_quests.size() == 20, "20 side quests")
	s.free()

func _test_every_quest_has_achievement_and_trigger() -> void:
	var s := _new_story()
	for m in s.main_missions:
		var qid := String(m["id"])
		_check(s.achievements.has("ach_" + qid), "achievement for " + qid)
		_check(StoryScript.QUEST_TRIGGERS.has(qid), "trigger for " + qid)
	for q in s.side_quests:
		_check(s.achievements.has("ach_" + String(q["id"])), "achievement for " + String(q["id"]))
	s.free()

const _THRESHOLD_KEYS := ["level", "arm_stage", "skill_nodes", "keystones", "weapon", "shrine", "haki_obs", "haki_arm"]

func _satisfy(s: Node, qid: String) -> void:
	var trig: Array = StoryScript.QUEST_TRIGGERS[qid]
	var key := String(trig[0])
	var n := int(trig[1])
	if key.begins_with("visit:") or key in _THRESHOLD_KEYS:
		s.set_stat_max(key, n)
	else:
		s.notify(key, n)

func _test_full_campaign_simulation() -> void:
	var s := _new_story()
	for i in range(40):
		_satisfy(s, "act1_%02d" % (i + 1))
	_check(s.get_act1_completed_count() == 40, "Act I completes via triggers (got %d)" % s.get_act1_completed_count())
	_check(s.is_tinkertown_story_unlocked(), "Tinkertown unlocked after 40/40")
	for i in range(40):
		_satisfy(s, "act2_%02d" % (i + 1))
	_check(s.get_act2_completed_count() == 40, "Act II completes via triggers (got %d)" % s.get_act2_completed_count())
	_check(bool(s.achievements["ach_act2_40"]["unlocked"]), "final quest achievement unlocked")
	s.free()

func _test_soft_gate() -> void:
	var s := _new_story()
	# Doing an Act II objective during Act I must not complete Act II quests.
	s.notify("talk:npc_orin", 1)
	s.notify("forge", 5)
	_check(s.get_act2_completed_count() == 0, "Act II soft-gated during Act I")
	s.free()

func _test_story_save_round_trip() -> void:
	var s := _new_story()
	for i in range(5):
		_satisfy(s, "act1_%02d" % (i + 1))
	s.unlock_achievement("first_blood")
	var d: Dictionary = s.to_save_dict()
	var t := _new_story()
	t.from_save_dict(d)
	_check(t.get_act1_completed_count() == s.get_act1_completed_count(), "save round-trip keeps quest progress")
	_check(bool(t.achievements["first_blood"]["unlocked"]), "save round-trip keeps achievements")
	_check(int(t.get_stat("torch")) == int(s.get_stat("torch")), "save round-trip keeps stats")
	s.free()
	t.free()

func _test_skill_tree_undo_and_respec() -> void:
	var st: Node = SkillScript.new()
	st.skill_points = 10
	_check(bool(st.unlock_node("c_root")["ok"]), "unlock root node")
	_check(bool(st.unlock_node("c_heavy")["ok"]), "unlock tier-2 node")
	_check(not bool(st.unlock_node("c_key_titan")["ok"]), "keystone blocked without prerequisites")
	_check(not st.is_leaf_node("c_root"), "root with children is not a leaf (anti-orphan)")
	_check(bool(st.refund_leaf_node("c_heavy", null, true)["ok"]), "free leaf refund")
	_check(bool(st.respec_all(null, true)["ok"]), "free full respec")
	_check(st.skill_points == 10 and st.unlocked_nodes.is_empty(), "respec refunds every point")
	st.free()

func _test_controller_config() -> void:
	# Radial deadzone: inside -> zero, edge -> full, no jump at the boundary.
	_check(PadScript.apply_radial_deadzone(Vector2(0.05, 0.0), 0.1, 0.95) == Vector2.ZERO, "stick inside deadzone reads zero")
	_check(is_equal_approx(PadScript.apply_radial_deadzone(Vector2(1.0, 0.0), 0.1, 0.95).length(), 1.0), "full tilt reaches 1.0 past outer deadzone")
	_check(PadScript.apply_radial_deadzone(Vector2(0.11, 0.0), 0.1, 0.95).length() < 0.02, "deadzone exit is rescaled (no jump)")
	_check(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Exponential").length() < 0.3, "exponential curve softens small inputs")
	_check(is_equal_approx(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Linear").length(), 0.3), "linear curve is 1:1")
	# Remapping: swapping keeps every action bound, reserved buttons are refused.
	var b: Dictionary = PadScript.default_bindings()
	_check(int(b["jump"]) == int(JOY_BUTTON_A) and int(b["interact"]) == int(JOY_BUTTON_X), "default layout: A jump, X interact")
	var r: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_X))
	_check(int(r["jump"]) == int(JOY_BUTTON_X) and int(r["interact"]) == int(JOY_BUTTON_A), "rebinding to a used button swaps the two actions")
	var r2: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_START))
	_check(int(r2["jump"]) == int(JOY_BUTTON_A), "Start stays reserved for the menu")
	_check(int(PadScript.preset_bindings("Tactical")["crouch"]) == int(JOY_BUTTON_RIGHT_STICK), "Tactical preset puts crouch on R3")
	_check(int(PadScript.preset_bindings("Souls-like")["dash"]) == int(JOY_BUTTON_B), "Souls-like preset rolls on B/Circle")
	var clean: Dictionary = PadScript.sanitize_bindings({"jump": int(JOY_BUTTON_START), "bogus": 3})
	_check(int(clean["jump"]) == PadScript.UNBOUND and not clean.has("bogus") and clean.size() == PadScript.ACTIONS.size(), "loaded bindings are sanitized")
	_check(PadScript.detect_prompt_style("DualSense Wireless Controller") == "PlayStation", "DualSense -> PlayStation prompts")
	_check(PadScript.detect_prompt_style("Nintendo Switch Pro Controller") == "Nintendo", "Switch Pro -> Nintendo prompts")
	_check(PadScript.button_name(int(JOY_BUTTON_A), "PlayStation") == "Cross", "PlayStation glyph names")

func _test_authoritative_network_validation() -> void:
	var network := CrossplayScript.new()
	_check(network._is_local_server_url("ws://127.0.0.1:9050"), "loopback WebSocket URLs are permitted for local development")
	_check(network._is_local_server_url("wss://game.example.com:9050") == false, "remote plaintext WebSocket URLs are not classified as local")
	_check(not network.join_online_crossplay_session("ws://game.example.com", "TAROS-ROOM", "Traveler"), "remote plaintext joins are rejected")
	_check(not network.join_online_crossplay_session("wss://game.example.com", "", "Traveler"), "room-code authentication is required")
	var first := network._sanitize_authoritative_snapshot(7, {
		"sequence": 1,
		"pos": Vector3(0.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human"
	})
	_check(bool(first.get("pos") is Vector3), "authoritative snapshot accepts a valid player position")
	var corrected := network._sanitize_authoritative_snapshot(7, {
		"sequence": 2,
		"pos": Vector3(1000.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human"
	})
	var corrected_pos := corrected["pos"] as Vector3
	_check(bool(corrected.get("corrected", false)) and corrected_pos.distance_to(Vector3.ZERO) <= 24.1, "authoritative snapshot clamps impossible movement")
	var stale := network._sanitize_authoritative_snapshot(7, {
		"sequence": 2,
		"pos": Vector3(1.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human"
	})
	_check(stale.is_empty(), "authoritative snapshot rejects stale sequences")

	network._authoritative_states[7] = {"pos": Vector3(0.0, 1.0, 0.0), "sequence": 1}
	var near_allowed := network._is_world_edit_authorized(7, "place", Vector3(4.0, 1.0, 0.0), 1)
	network._world_edit_nonces[7] = 1
	var replay_allowed := network._is_world_edit_authorized(7, "place", Vector3(4.0, 1.0, 0.0), 1)
	var distant_allowed := network._is_world_edit_authorized(7, "place", Vector3(200.0, 1.0, 0.0), 2)
	_check(near_allowed and not replay_allowed and not distant_allowed, "world edits require proximity and reject replay or distant requests")
	network.free()

func _test_base_hp_is_100() -> void:
	var p: Node = ProgressionScript.new()
	p.recompute_derived_pools()
	_check(is_equal_approx(p.max_hp, 100.0), "fresh Level 1 Human starts at exactly 100 Max HP (got %.1f)" % p.max_hp)
	_check(is_equal_approx(p.hp, 100.0), "fresh character spawns at full 100 HP")
	p.sync_race_bonuses("Dragonborn")
	_check(is_equal_approx(p.max_hp, 135.0), "Dragonborn race bonus is +35% of the 100 baseline")
	p.sync_race_bonuses("Human")
	p.add_xp(p.get_xp_for_next_level())
	_check(p.level == 2 and is_equal_approx(p.max_hp, 105.0), "each level adds +5 Max HP")
	p.free()

func _test_derived_pools_and_no_respec_exploit() -> void:
	var p: Node = ProgressionScript.new()
	var st: Node = SkillScript.new()
	var cmb: Node = CombatScript.new()
	var base_hp: float = p.max_hp
	var base_sp: float = p.max_spirituality
	st.skill_points = 20
	_check(bool(st.unlock_node("p_root", p)["ok"]), "unlock p_root for +25 max spirituality")
	_check(bool(st.unlock_node("a_root", p)["ok"]), "unlock a_root")
	_check(bool(st.unlock_node("a_arm_power", p)["ok"]), "unlock a_arm_power")
	_check(bool(st.unlock_node("a_armor_mast", p)["ok"]), "unlock a_armor_mast for +40 max HP")
	_check(is_equal_approx(p.max_hp, base_hp + 40.0), "a_armor_mast grants +40 max_hp")
	_check(is_equal_approx(p.max_spirituality, base_sp + 25.0), "p_root grants +25 max_spirituality")
	for _i in range(5):
		if not st.has_skill("p_root"):
			st.unlock_node("p_root", p)
		st.respec_all(p, true)
	_check(is_equal_approx(p.max_hp, base_hp), "repeated respec does not drift max_hp")
	_check(is_equal_approx(p.max_spirituality, base_sp), "repeated respec does not drift max_spirituality")
	var arm_bonus := float(CatalogScript.ARMORS[0]["hp_bonus"])
	cmb.equip_armor(0, p)
	_check(is_equal_approx(p.max_hp, base_hp + arm_bonus), "armor updates derived max_hp declaratively")
	p.free()
	st.free()
	cmb.free()

func _test_all_five_skill_tree_branches() -> void:
	var st: Node = SkillScript.new()
	var p: Node = ProgressionScript.new()
	_check(SkillScript.NODES.size() == 45, "skill tree contains all 45 nodes")
	for b in SkillScript.BRANCH_ORDER:
		_check(st.get_branch_nodes(b).size() == 9, "branch %s has 9 nodes" % b)
	st.skill_points = 100
	for tier_n in [1, 2, 3, 4]:
		for nid in SkillScript.NODES.keys():
			if int(SkillScript.NODES[nid]["tier"]) == tier_n:
				_check(bool(st.unlock_node(String(nid), p)["ok"]), "unlock skill node " + String(nid))
	_check(st.unlocked_nodes.size() == 45, "all 45 nodes unlocked cleanly")
	_check(st.get_melee_damage_mult() > 1.0, "combat melee damage multiplier active")
	_check(st.has_juggernaut_shockwave(), "combat keystone Juggernaut active")
	_check(st.get_grapple_range_mult() > 1.0, "grapple range multiplier active")
	_check(st.can_unawakened_blink(), "waypoint Astral Blink Art active")
	_check(st.has_void_blink_nova(), "waypoint keystone Rift Lord active")
	_check(st.has_ritual_savant(), "arcane Ritual Savant active")
	_check(st.get_obs_bonus_dodges() == 3, "aura Observation dodges +3 across Sixth Sense & Instinct Sage")
	p.free()
	st.free()

func _test_catalog_creatures_and_races() -> void:
	_check(EnemyScript.SPECIES_CATALOG.size() == 30, "30 unique creatures in SPECIES_CATALOG")
	_check(CatalogScript.ARCANE_PATHWAYS.size() == 31, "30 Arcane Paths + Unawakened Mortal")
	_check(CatalogScript.ARMORS.size() == 14, "14 armor sets in catalog")
	_check(CatalogScript.WEAPONS.size() == 54, "54 weapons (including gauntlets & claws) in catalog")
	_check(EnemyScript.get_boss_phase_for_health_ratio(0.51) == 1, "boss remains in phase I above 50% health")
	_check(EnemyScript.get_boss_phase_for_health_ratio(0.50) == 2, "boss enters phase II at 50% health")
	_check(EnemyScript.get_boss_phase_for_health_ratio(0.20) == 2, "boss remains in phase II below 50% health")
	for r in CatalogScript.RACE_WEIGHTS:
		var rname := String(r["name"])
		var has_map: bool = RacialScript.DISPLAY_RACE_TO_ID.has(rname)
		_check(has_map, "race %s maps in RacialAbilityController" % rname)
		if has_map:
			var rid: String = RacialScript.DISPLAY_RACE_TO_ID[rname]
			_check(RacialScript.RACE_SIGNATURE_ABILITIES.has(rid), "race %s has signature ability" % rname)

func _test_weapon_motion_profiles_and_rigs() -> void:
	var seen_ids := {}
	_check(MotionScript.PROFILES.size() == CatalogScript.WEAPONS.size(), "every catalog weapon has a motion profile")
	for w in CatalogScript.WEAPONS:
		var weapon_name := String(w["name"])
		var weapon_type := String(w["type"])
		_check(MotionScript.PROFILES.has(weapon_name), "%s has an authored motion profile" % weapon_name)
		var profile := MotionScript.get_profile(weapon_name, weapon_type)
		var profile_id := String(profile.get("id", ""))
		_check(not profile_id.is_empty() and not seen_ids.has(profile_id), "%s uses a unique motion identity" % weapon_name)
		seen_ids[profile_id] = true
		_check(float(profile.get("duration", 0.0)) > 0.0, "%s has a positive motion duration" % weapon_name)
		_check(float(profile.get("reach", -1.0)) >= 0.0, "%s has a valid reach" % weapon_name)
		var dimensions := MotionScript.get_weapon_dimensions(weapon_name, weapon_type)
		_check(dimensions.x > 0.0 and dimensions.y > 0.0 and dimensions.z > 0.0, "%s has valid weapon proportions" % weapon_name)
		for combo_step in [1, 2, 3]:
			var pose := MotionScript.sample_pose(profile, 0.55, combo_step)
			var shoulder := pose["right_shoulder"] as Vector3
			_check(absf(shoulder.x) < 4.0 and absf(shoulder.y) < 4.0 and absf(shoulder.z) < 4.0, "%s combo %d produces bounded joint pose" % [weapon_name, combo_step])

	var player := PlayerScript.new()
	player._build_player_visuals_and_camera()
	_check(player.left_shoulder != null and player.right_shoulder != null and player.left_hip != null and player.right_hip != null, "player rig exposes shoulder and hip joints")
	_check(player.head_joint != null and player.weapon_joint != null, "player rig exposes head and weapon joints")
	player.free()

	var enemy := EnemyScript.new()
	enemy.setup_species("Thorn_Raptor", 12, Vector3.ZERO, null, null)
	_check(enemy.head_joint != null and enemy.leg_pivots.size() == 2, "raptor rig exposes head and leg joints")
	enemy.is_winding_up = true
	enemy.windup_timer = 0.25
	enemy._animate_creature(1.0 / 60.0)
	_check(absf(enemy.head_joint.rotation.x) > 0.001, "enemy attack articulation moves the head joint")
	enemy.free()

func _test_core_loop_progression_and_save() -> void:
	var progression := ProgressionScript.new()
	var combat := CombatScript.new()
	var story := StoryScript.new()
	story._build_campaign_quests_and_achievements()
	var skill_tree := SkillScript.new()
	var loop := CoreLoopScript.new()
	loop.setup(progression, combat, story, skill_tree, null, null)
	loop.start()
	_check(loop.stage == CoreLoopScript.Stage.AWAKEN, "core loop starts at the awakening objective")

	story.set_stat_max("shrine", 1, progression)
	loop._process(1.0 / 60.0)
	_check(loop.stage == CoreLoopScript.Stage.EQUIP, "core loop advances from awakening to equipment")

	combat.acquire_weapon(0)
	loop._process(1.0 / 60.0)
	_check(loop.stage == CoreLoopScript.Stage.PRACTICE, "core loop advances to combat practice")
	for _i in range(3):
		loop.record_attack()
	_check(loop.stage == CoreLoopScript.Stage.CONFRONT, "core loop completes three attacks before the encounter")

	loop._advance_to(CoreLoopScript.Stage.UPGRADE)
	var reward := loop.choose_upgrade("vanguard")
	_check(bool(reward.get("ok", false)), "core loop offers and applies a first upgrade")
	_check(loop.completed and skill_tree.has_skill("c_root"), "core loop completion unlocks the chosen branch")

	var saved := loop.to_save_dict()
	var restored := CoreLoopScript.new()
	restored.from_save_dict(saved)
	_check(restored.completed and restored.stage == CoreLoopScript.Stage.COMPLETE, "core loop save restores completion")

	var save_manager := SaveManagerScript.new()
	save_manager.setup(null, progression, combat, null, story, skill_tree, null, null, null, null, null, loop)
	var payload := save_manager.build_payload()
	var restored_progression := ProgressionScript.new()
	var restored_combat := CombatScript.new()
	var restored_story := StoryScript.new()
	restored_story._build_campaign_quests_and_achievements()
	var restored_skill_tree := SkillScript.new()
	var restored_loop := CoreLoopScript.new()
	var restored_save_manager := SaveManagerScript.new()
	restored_save_manager.setup(null, restored_progression, restored_combat, null, restored_story, restored_skill_tree, null, null, null, null, null, restored_loop)
	restored_save_manager.apply_payload(payload)
	_check(restored_loop.completed and restored_loop.stage == CoreLoopScript.Stage.COMPLETE, "save manager round-trip restores core loop completion")

	restored_save_manager.free()
	restored_loop.free()
	restored_skill_tree.free()
	restored_story.free()
	restored_combat.free()
	restored_progression.free()
	save_manager.free()
	loop.free()
	restored.free()
	skill_tree.free()
	story.free()
	combat.free()
	progression.free()

func _test_save_migration_and_recovery() -> void:
	var legacy := {
		"version": 3,
		"progression": {"character_name": "Legacy Traveler"},
		"combat": {"weapons": [{"index": 0, "rarity": 0}]},
		"story": {"stats": {"shrine": 1}}
	}
	var migrated := SaveMigrationScript.migrate(legacy)
	_check(bool(migrated.get("ok", false)), "version 3 saves migrate to the current schema")
	var payload := migrated["payload"] as Dictionary
	_check(int(payload.get("version", 0)) == SaveMigrationScript.CURRENT_VERSION, "migration writes the current save version")
	_check(int((payload["core_loop"] as Dictionary).get("stage", -1)) == 2, "migration derives the core-loop stage from legacy progress")
	_check(not bool(SaveMigrationScript.migrate({}).get("ok", false)), "empty saves are rejected")

	var optimizer := OptimizerScript.new()
	var path := "user://test_atomic_save.zstd"
	var backup := path + ".bak"
	for candidate in [path, backup, path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
	_check(optimizer.save_game_hdd_compressed(path, {"version": 4, "marker": "first"}), "first save writes atomically")
	_check(optimizer.save_game_hdd_compressed(path, {"version": 4, "marker": "second"}), "second save rotates a backup")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	if corrupt:
		corrupt.store_string("not-a-save")
		corrupt.close()
	var recovered := optimizer.load_game_hdd_compressed(path)
	_check(String(recovered.get("marker", "")) == "first", "corrupt primary save falls back to the verified backup")
	for candidate in [path, backup, path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
	optimizer.free()

func _test_balance_invariants() -> void:
	var catalog_check := BalanceScript.validate_catalog(CatalogScript.WEAPONS, GameCatalog.RARITY_DAMAGE_MULT)
	_check(bool(catalog_check.get("ok", false)), "weapon catalog passes deterministic balance invariants")
	_check(BalanceScript.simulate_combat_damage(30.0, 1.25, 10, 3) > BalanceScript.simulate_combat_damage(30.0, 1.25, 10, 1), "heavy combo damage exceeds the opening hit")
	var boss_reward := BalanceScript.simulate_reward(150, "Boss")
	_check(int(boss_reward["xp"]) > int(BalanceScript.simulate_reward(1, "Weak")["xp"]), "reward scaling remains positive across level and tier")
	var pool := BalanceScript.validate_player_pool(100, 50, 50, 150.0)
	_check(bool(pool.get("ok", false)) and float(pool.get("max_hp", 0.0)) > 100.0, "derived player health remains bounded and positive")

func _test_combat_feedback_and_diagnostics() -> void:
	var feedback := FeedbackScript.new()
	root.add_child(feedback)
	feedback.setup(null, null)
	feedback._impact_player = null
	var hits := {"count": 0}
	feedback.impact_triggered.connect(func(_amount: float, _heavy: bool): hits["count"] = int(hits["count"]) + 1)
	feedback.register_hit(30.0, Vector3.ZERO, true)
	_check(int(hits["count"]) == 1, "combat feedback emits one impact event per hit")
	Engine.time_scale = 1.0
	root.remove_child(feedback)
	feedback.free()

	var diagnostics := DiagnosticsScript.new()
	diagnostics.configure(true, "test", "0.9.0")
	diagnostics.record("test", "diagnostic round-trip")
	_check(FileAccess.file_exists(DiagnosticsScript.LOG_PATH), "opt-in diagnostics writes a local log")
	_check(diagnostics.clear_log(), "diagnostics log can be cleared")
	diagnostics.free()

func _test_3d_asset_pipeline() -> void:
	var validation := AssetRegistryScript.validate()
	_check(bool(validation.get("ok", false)), "3D asset registry validates all 145 manifest entries")
	_check(int(validation.get("asset_count", 0)) == 145, "3D asset registry contains exactly 145 assets")
	var mob := AssetRegistryScript.get_mob_spec_by_species("Mossback_Strider")
	_check(String(mob.get("id", "")) == "mob_01" and String(mob.get("vfx_socket_name", "")) == "Back_Socket", "mob registry maps species to exact specification")
	_check(int(mob.get("lod0_tris", 0)) == 4200 and AssetRegistryScript.get_dimensions(mob) == Vector3(1.8, 1.5, 2.6), "mob registry preserves exact bounds and triangle budget")
	_check(String(AssetRegistryScript.get_spec("wpn_01").get("name", "")) == "Iron Broadsword", "weapon registry uses the master specification name")
	_check(String(AssetRegistryScript.get_spec("wpn_32").get("socket_marker", "")) == "Muzzle_Socket", "firearm registry uses the exact muzzle socket")
	_check(String(AssetRegistryScript.get_spec("itm_01").get("emission_hex", "")) == "#9E66FA", "item registry preserves exact emissive palette")
	_check(String(AssetRegistryScript.get_spec("prop_08").get("collision_suffix", "")) == "-col", "station registry preserves exact collision suffix")
	var expected_counts := {
		"mobs": 30, "armor": 14, "attire": 8, "weapons": 54,
		"ammo": 2, "hooks": 5, "items": 24, "stations": 6, "vehicles": 2
	}
	for category in expected_counts.keys():
		_check(AssetRegistryScript.get_assets_by_category(String(category)).size() == int(expected_counts[category]), "3D registry category %s has the exact count" % category)
	for asset_id in AssetRegistryScript.get_all_assets().keys():
		var spec := AssetRegistryScript.get_asset(String(asset_id))
		_check(String(spec.get("id", "")) == String(asset_id), "%s has a matching registry id" % asset_id)
		_check(not String(spec.get("glb_path", "")).is_empty(), "%s has a GLB export path" % asset_id)
		var fallback := ModelLoaderScript.build_fallback(String(asset_id), spec)
		_check(fallback != null and fallback.get_child_count() > 0, "%s has a procedural 3D fallback" % asset_id)
		var bounds := ModelLoaderScript.get_model_aabb(fallback)
		_check(bounds.size.length_squared() > 0.0001, "%s fallback has non-empty geometry" % asset_id)
		fallback.free()

	var card := Item3DCardScript.new()
	root.add_child(card)
	card.set_asset("wpn_01")
	_check(card.viewport != null and card.viewport.size == Vector2i(256, 256), "3D item card creates a 256x256 pooled SubViewport")
	_check(card.viewport.transparent_bg and card.viewport.own_world_3d, "3D item card uses a transparent, independent world")
	_check(card.viewport.msaa_3d in [Viewport.MSAA_DISABLED, Viewport.MSAA_2X], "3D item card selects a valid MSAA mode")
	root.remove_child(card)
	card.free()

func _test_texture_and_vfx_resources() -> void:
	var world := WorldScript.new()
	world._ensure_shared_chunk_resources()
	_check(world._biome_terrain_mats.size() == 11, "all 11 biome terrain materials have texture profiles")
	_check(world._biome_terrain_mats.has("Emerald Whisperwoods"), "Emerald Whisperwoods uses its own texture profile")
	for biome in world._biome_terrain_mats.keys():
		var mat := world._biome_terrain_mats[biome] as StandardMaterial3D
		_check(mat.albedo_texture is NoiseTexture2D, "%s terrain has an albedo texture" % biome)
		_check(mat.normal_texture is NoiseTexture2D and mat.normal_enabled, "%s terrain has a normal texture" % biome)
	world.free()

	var enemy := EnemyScript.new()
	var body_mat := enemy._make_mat(Color(0.32, 0.56, 0.34))
	_check(body_mat.albedo_texture is NoiseTexture2D and body_mat.normal_texture is NoiseTexture2D, "creature surfaces use tiled albedo and normal textures")
	enemy.free()

	var optimizer := OptimizerScript.new()
	optimizer.prewarm_sequential_cache_to_avoid_hdd_seeks()
	_check(optimizer.vfx_node_pool.size() == optimizer.MAX_POOLED_VFX_NODES, "pooled VFX pool remains capped")
	_check(optimizer.vfx_node_pool[0].mesh is QuadMesh and optimizer.vfx_glow_texture is GradientTexture2D, "pooled VFX uses a reusable additive glow texture")
	optimizer._frame_samples_ms = [16.0, 16.0]
	_check(is_equal_approx(optimizer.get_average_frame_ms(), 16.0), "performance budget reports an average frame time")
	_check(optimizer.get_performance_metrics().has("tier"), "performance metrics expose the active quality tier")
	optimizer.free()

func _test_progression_combat_teleport_save_round_trip() -> void:
	var p1: Node = ProgressionScript.new()
	p1.level = 12
	p1.race_name = "Dragonborn"
	p1.sync_race_bonuses("Dragonborn")
	p1.pathway = "Solar Herald"
	p1.sequence_rank = 6
	p1.gold_pounds = 420
	p1.alchemy_spirit_bonus = 25.0
	p1.recompute_derived_pools()
	var cmb1: Node = CombatScript.new()
	cmb1.acquire_weapon(2, CatalogScript.LootRarity.EPIC)
	cmb1.acquire_hook(1)
	cmb1.equip_armor(2, p1)
	cmb1.active_slot = 2
	var tp1: Node = TeleportScript.new()
	tp1.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp1.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp1.discover_waygate("tinkertown", p1)
	tp1.place_personal_anchor(Vector3(10, 2, 10), "Dawnlight", null)

	var p_dict: Dictionary = p1.to_save_dict()
	var c_dict: Dictionary = cmb1.to_save_dict()
	var tp_dict: Dictionary = tp1.to_save_dict()

	var p2: Node = ProgressionScript.new()
	p2.from_save_dict(p_dict)
	var cmb2: Node = CombatScript.new()
	cmb2.from_save_dict(c_dict)
	cmb2.sync_armor_bonus(p2)
	var tp2: Node = TeleportScript.new()
	tp2.register_waygate("hub", "Dawnlight Hub", Vector3.ZERO, true, null)
	tp2.register_waygate("tinkertown", "Tinkertown", Vector3(68, 0, 54), false, null)
	tp2.from_save_dict(tp_dict, null)

	_check(p2.level == 12 and p2.race_name == "Dragonborn" and p2.pathway == "Solar Herald", "progression save round-trip restores level/race/pathway")
	_check(is_equal_approx(p2.max_hp, p1.max_hp) and is_equal_approx(p2.max_spirituality, p1.max_spirituality), "progression round-trip restores derived pools")
	_check(cmb2.has_any_weapon() and cmb2.has_any_hook() and cmb2.active_slot == 2, "combat round-trip restores weapon/hook/slot")
	_check(bool(tp2.waygates[1]["unlocked"]) and tp2.personal_anchors.size() == 1, "teleport round-trip restores waygates and personal anchors")

	for a in tp1.personal_anchors:
		if is_instance_valid(a.get("node")):
			a["node"].free()
	for a in tp2.personal_anchors:
		if is_instance_valid(a.get("node")):
			a["node"].free()
	tp1.free()
	tp2.free()
	cmb1.free()
	cmb2.free()
	p1.free()
	p2.free()

func _cleanup_test_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir():
			da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(path)

func _vertex_map_from_chunk(chunk_node: Node) -> Dictionary:
	var out: Dictionary = {}
	for ch in chunk_node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh is ArrayMesh:
				var arrs := (mi.mesh as ArrayMesh).surface_get_arrays(0)
				var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL]
				for i in range(verts.size()):
					var v := verts[i]
					var key := "%.2f,%.2f" % [v.x, v.z]
					out[key] = [v.y, norms[i]]
				break
	return out

func _test_endless_chunk_streaming_and_persistence() -> void:
	var test_dir := "user://test_chunk_regions_verify"
	_cleanup_test_dir(test_dir)

	# 1. Seeded determinism vs variation
	var opt: Node = OptimizerScript.new()
	var w1: Node = WorldScript.new()
	root.add_child(opt)
	root.add_child(w1)
	w1.world_seed = 11111
	w1.region_store = RegionStoreScript.new()
	w1.region_store.configure(11111, "test", test_dir + "_w1")
	w1._init_noise_generators(11111)
	w1._ensure_shared_chunk_resources()
	w1.last_player_chunk = Vector2i.ZERO
	_check(w1.get_chunk_lod_level(Vector2i(1, 0)) == 0, "near chunks use full terrain detail")
	_check(w1.get_chunk_lod_level(Vector2i(3, 0)) == 1 and w1.get_chunk_grid_resolution(Vector2i(3, 0)) == 10, "mid-distance chunks use a lower terrain LOD")
	_check(w1.get_chunk_lod_level(Vector2i(5, 0)) == 2 and w1.get_chunk_grid_resolution(Vector2i(5, 0)) == 8, "far chunks use the lowest terrain LOD")

	var w2: Node = WorldScript.new()
	w2._init_noise_generators(11111)
	_check(is_equal_approx(w1.get_terrain_height(420.0, -310.0), w2.get_terrain_height(420.0, -310.0)), "same world seed produces identical outer height")
	_check(w1.get_biome_at(420.0, -310.0) == w2.get_biome_at(420.0, -310.0), "same world seed produces identical outer biome")
	w2._init_noise_generators(99999)
	_check(absf(w1.get_terrain_height(420.0, -310.0) - w2.get_terrain_height(420.0, -310.0)) > 0.05, "different seed alters procedural terrain outside hub")
	_check(is_equal_approx(w1.get_terrain_height(10.0, 5.0), 0.0) and is_equal_approx(w2.get_terrain_height(10.0, 5.0), 0.0), "Dawnlight Hub Plaza stays flat across seeds")
	w2.free()

	# 2. Seamless border stitching (unmodified AND sculpted across chunk border x = 288.0)
	w1.optimizer = opt
	w1._build_chunk_mesh(Vector2i(11, 1))
	w1._build_chunk_mesh(Vector2i(12, 1))
	w1._build_chunk_mesh(Vector2i(11, 2))
	var m_left := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 1)])
	var m_right := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(12, 1)])
	var m_south := _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 2)])
	var seam_ok := true
	for k_raw in m_left.keys():
		var k := String(k_raw)
		if m_right.has(k):
			var a: Array = m_left[k] as Array
			var b: Array = m_right[k] as Array
			if absf(float(a[0]) - float(b[0])) > 0.001 or (a[1] as Vector3).dot(b[1] as Vector3) < 0.9999:
				seam_ok = false
		if m_south.has(k):
			var a2: Array = m_left[k] as Array
			var b2: Array = m_south[k] as Array
			if absf(float(a2[0]) - float(b2[0])) > 0.001 or (a2[1] as Vector3).dot(b2[1] as Vector3) < 0.9999:
				seam_ok = false
	_check(seam_ok, "adjacent chunk borders match height and analytic normal seamlessly")

	var border_h_before: float = float(w1.get_terrain_height(288.0, 36.0))
	var affected: Array = w1.sculpt_terrain(Vector3(288.0, 0.0, 36.0), 6.0, -3.0)
	_check(affected.has(Vector2i(11, 1)) and affected.has(Vector2i(12, 1)), "sculpting on border invalidates and rebuilds both neighbor chunks")
	_check(float(w1.get_terrain_height(288.0, 36.0)) < border_h_before - 2.0, "terrain sculpt reduces elevation smoothly")
	m_left = _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(11, 1)])
	m_right = _vertex_map_from_chunk(w1.chunk_nodes[Vector2i(12, 1)])
	var sculpted_seam_ok := m_left.has("288.00,36.00") and m_right.has("288.00,36.00")
	if sculpted_seam_ok:
		var va: Array = m_left["288.00,36.00"] as Array
		var vb: Array = m_right["288.00,36.00"] as Array
		sculpted_seam_ok = absf(float(va[0]) - float(vb[0])) < 0.001 and (va[1] as Vector3).dot(vb[1] as Vector3) > 0.9999
	_check(sculpted_seam_ok, "sculpted terrain across chunk boundary maintains exact edge continuity")

	# 3. Priority streaming, frame throttle, distance LRU eviction, Warm Mesh Cache
	opt.is_8gb_hdd_profile_active = true
	opt.max_chunk_builds_per_frame = 1
	opt.custom_max_chunks = 9
	var cands: Array[Vector2i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			cands.append(Vector2i(dx, dz))
	opt.active_chunk_ring.clear()
	opt.queue_chunks_prioritized(cands, Vector2i(0, 0), Vector2(1.0, 0.0))
	_check(opt.pending_chunk_queue[0] == Vector2i(0, 0), "priority queue places under-player chunk first")
	_check(opt.pending_chunk_queue.find(Vector2i(2, 0)) < opt.pending_chunk_queue.find(Vector2i(-2, 0)), "priority queue ranks camera-forward chunks ahead of rear chunks")

	var built_coords: Array[Vector2i] = []
	opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	_check(built_coords.size() == 1, "8GB HDD frame budget builds strictly 1 chunk per frame")
	for _step in range(15):
		opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	_check(opt.active_chunk_ring.size() <= 9, "LRU eviction caps active chunks to memory budget (<= 9)")
	_check(opt.active_chunk_ring.has(Vector2i(0, 0)), "distance-aware eviction keeps focus chunk resident")

	# Warm cache hit test on revisit
	var clean_coord := Vector2i(20, 20)
	w1._build_chunk_mesh(clean_coord)
	var cached_before := w1._warm_mesh_cache.get(clean_coord, {}) as Dictionary
	var mesh_before = cached_before.get("mesh")
	if w1.chunk_nodes.has(clean_coord):
		(w1.chunk_nodes[clean_coord] as Node).free()
		w1.chunk_nodes.erase(clean_coord)
	w1._build_chunk_mesh(clean_coord)
	var rebuilt_mesh: ArrayMesh = null
	for ch in (w1.chunk_nodes[clean_coord] as Node).get_children():
		if ch is MeshInstance3D:
			rebuilt_mesh = (ch as MeshInstance3D).mesh as ArrayMesh
			break
	_check(mesh_before != null and rebuilt_mesh == mesh_before, "revisiting clean chunk reuses cached ArrayMesh from warm cache")

	# 4. ZSTD RegionStore persistence round-trip
	var rs1 = RegionStoreScript.new()
	rs1.configure(777, "default", test_dir)
	_check(rs1.region_of(Vector2i(17, -1)) == Vector2i(1, -1), "region_of maps negative and >=16 coordinates to 16x16 batches")
	rs1.mark_chunk_visited(Vector2i(2, 3), Color(0.2, 0.6, 0.4))
	rs1.mark_prop_cleared(Vector2i(2, 3), 1)
	rs1.add_placed_object(Vector2i(2, 3), {"id": "torch_1", "type": "torch", "pos": [52.0, 2.0, 76.0], "rot_y": 0.0, "label": "Torch"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "bed_1", "type": "bed", "pos": [54.0, 2.0, 78.0], "rot_y": 0.0, "label": "Bed"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "portal_1", "type": "portal", "pos": [56.0, 2.0, 80.0], "rot_y": 0.0, "label": "Portal"})
	rs1.apply_height_brush(Vector3(52.0, 0.0, 76.0), 6.0, -2.0, 24.0)
	_check(rs1.get_dirty_region_count() >= 1, "ChunkRegionStore tracks dirty regions cleanly")
	var flushed: int = int(rs1.flush_all_dirty())
	_check(flushed >= 1 and FileAccess.file_exists(rs1.get_region_file_path(Vector2i(0, 0))), "ZSTD region file written to disk on flush")

	var rs2 = RegionStoreScript.new()
	rs2.configure(777, "default", test_dir)
	_check(rs2.is_chunk_visited(Vector2i(2, 3)), "reloaded region store restores visited fog-of-war chunk")
	_check(absf(rs2.get_explored_color(Vector2i(2, 3)).g - 0.6) < 0.02, "reloaded fog-of-war map color matches")
	_check(rs2.is_prop_cleared(Vector2i(2, 3), 1) and not rs2.is_prop_cleared(Vector2i(2, 3), 2), "reloaded chunk preserves mined/cleared prop indices")
	_check(rs2.get_placed_objects(Vector2i(2, 3)).size() == 3, "reloaded chunk restores placed torch, bed, and portal")
	_check(rs2.get_all_placed_of_type("bed").size() == 1 and rs2.get_all_placed_of_type("portal").size() == 1, "fog index exposes placed beds and portals even when unloaded")
	_check(absf(rs2.sample_height_delta(52.0, 76.0) - rs1.sample_height_delta(52.0, 76.0)) < 0.001, "reloaded region store restores sculpted height delta")
	_check(not rs2.is_chunk_visited(Vector2i(40, -19)) and rs2.get_chunk_record(Vector2i(40, -19)).is_empty(), "unvisited chunk starts fresh with empty delta")

	root.remove_child(w1)
	root.remove_child(opt)
	w1.free()
	opt.free()
	_cleanup_test_dir(test_dir)
	_cleanup_test_dir(test_dir + "_w1")

func _test_escape_settings_and_moderation() -> void:
	var cfg_path := "user://test_taros_settings_verify.cfg"
	var rep_path := "user://test_moderation_reports_verify.log"
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(cfg_path)
	if FileAccess.file_exists(rep_path):
		DirAccess.remove_absolute(rep_path)

	# 1. Settings persistence & clamping round-trip
	var s1: Node = SettingsScript.new()
	s1.display_mode = "Borderless"
	s1.vsync_mode = "Adaptive"
	s1.fps_cap_mode = "90 FPS"
	s1.render_scale = 0.75
	s1.gamma_brightness = 1.25
	s1.fog_enabled = false
	s1.master_volume = 0.65
	s1.voice_volume = 0.55
	s1.ambient_whispers_enabled = false
	s1.ambient_volume = 0.30
	s1.voice_rate_scale = 1.15
	s1.subtitles_enabled = false
	s1.reduced_motion = true
	s1.high_contrast_hud = false
	s1.combat_cues_enabled = false
	s1.camera_shake_enabled = false
	s1.caption_text_size = 22
	s1.diagnostics_enabled = true
	s1.camera_distance = 6.2
	s1.camera_bob_strength = 0.25
	s1.shift_lock_enabled = false
	s1.show_minimap = false
	s1.show_controls_legend = false
	s1.show_crosshair = false
	s1.show_performance_stats = true
	s1.ui_scale = 1.15
	s1.auto_pause_in_menu = false
	s1.safe_chat_filter = false
	s1.streamer_privacy_mode = true
	s1.multiplayer_join_policy = "Everyone"
	s1.save_settings(cfg_path)

	var s2: Node = SettingsScript.new()
	s2.load_settings(cfg_path)
	_check(String(s2.display_mode) == "Borderless" and String(s2.vsync_mode) == "Adaptive", "SettingsSystem persists Display Mode and VSync")
	_check(String(s2.fps_cap_mode) == "90 FPS" and absf(float(s2.render_scale) - 0.75) < 0.01, "SettingsSystem persists FPS cap and 3D render scale")
	_check(absf(float(s2.gamma_brightness) - 1.25) < 0.01 and not bool(s2.fog_enabled), "SettingsSystem persists brightness/gamma and fog toggle")
	_check(absf(float(s2.master_volume) - 0.65) < 0.01 and absf(float(s2.voice_volume) - 0.55) < 0.01 and absf(float(s2.ambient_volume) - 0.30) < 0.01, "SettingsSystem persists master/voice/ambient volumes")
	_check(not bool(s2.ambient_whispers_enabled) and not bool(s2.subtitles_enabled) and bool(s2.reduced_motion), "SettingsSystem persists whisper/subtitle/reduced-motion flags")
	_check(not bool(s2.high_contrast_hud) and not bool(s2.combat_cues_enabled) and not bool(s2.camera_shake_enabled), "SettingsSystem persists accessibility display and feedback flags")
	_check(s2.caption_text_size == 22 and bool(s2.diagnostics_enabled), "SettingsSystem persists caption size and opt-in diagnostics")
	_check(absf(float(s2.camera_distance) - 6.2) < 0.01 and absf(float(s2.camera_bob_strength) - 0.25) < 0.01 and not bool(s2.shift_lock_enabled), "SettingsSystem persists camera distance, head-bob, and Shift-Lock toggle")
	_check(not bool(s2.show_minimap) and not bool(s2.show_controls_legend) and not bool(s2.show_crosshair) and bool(s2.show_performance_stats), "SettingsSystem persists HUD visibility & perf stats toggles")
	_check(absf(float(s2.ui_scale) - 1.15) < 0.01 and not bool(s2.auto_pause_in_menu), "SettingsSystem persists UI scale and auto-pause preference")
	_check(not bool(s2.safe_chat_filter) and bool(s2.streamer_privacy_mode) and String(s2.multiplayer_join_policy) == "Everyone", "SettingsSystem persists moderated Roblox safety/privacy options")

	# 2. Factory reset
	s2.reset_all_defaults()
	_check(String(s2.display_mode) == "Windowed" and is_equal_approx(float(s2.master_volume), 1.0) and bool(s2.safe_chat_filter) and String(s2.multiplayer_join_policy) == "Room Code Only", "reset_all_defaults restores shipped defaults across tabs")

	# 3. Safe chat filter
	var filtered: String = String(SettingsScript.filter_safe_text("Hello damn world", true))
	var unfiltered: String = String(SettingsScript.filter_safe_text("Hello damn world", false))
	_check(filtered == "Hello *** world" and unfiltered == "Hello damn world", "Safe Chat filter masks blocked words cleanly when enabled")

	# 4. Moderation (mute, block, kick, disconnect, report) + Dialogue sync
	var net: Node = CrossplayScript.new()
	var dlg: Node = DialogueScript.new()
	net.network_mode = "ONLINE_HOST"
	net.active_room_code = "TAROS-555111"
	net.connected_peers[42] = {"name": "RowdyGuest", "race": "Human"}
	_check(bool(net.toggle_mute_peer(42)) and bool(net.is_peer_muted(42)), "toggle_mute_peer mutes target peer")
	_check(not bool(net.toggle_mute_peer(42)) and not bool(net.is_peer_muted(42)), "toggle_mute_peer unmutes cleanly")
	_check(bool(net.toggle_block_peer(42)) and bool(net.is_peer_blocked(42)) and bool(net.is_peer_muted(42)), "blocking peer also mutes and marks peer blocked")
	_check(bool(net.kick_peer(42)) and not net.connected_peers.has(42), "host kick_peer removes target from connected_peers")
	var rep: Dictionary = net.submit_moderation_report("RowdyGuest", "Harassment / Chat Abuse", "Spamming hub chat", rep_path) as Dictionary
	_check(bool(rep.get("ok", false)) and FileAccess.file_exists(rep_path), "submit_moderation_report records entry to disk")
	net.disconnect_session()
	_check(String(net.network_mode) == "OFFLINE_SOLO" and String(net.active_room_code) == "", "disconnect_session resets session to OFFLINE_SOLO")

	s1.voice_volume = 0.5
	s1.master_volume = 0.8
	s1.subtitles_enabled = false
	s1.apply_all(null, null, null, dlg, net)
	_check(absf(float(dlg.voice_volume) - 0.40) < 0.01 and not bool(dlg.subtitles_enabled), "apply_all propagates audio volume and subtitle settings to DialogueAndVoiceSystem")
	_check(String(net.join_policy) == "Everyone", "apply_all propagates join_policy to OnlineCrossplayAndMobileSystem")

	# 5. PlayerController Reset Character (respawn_character)
	var p: Node = PlayerScript.new()
	var prog: Node = ProgressionScript.new()
	p.progression = prog
	prog.hp = 12.0
	p.respawn_position = Vector3(14.0, 3.0, -9.0)
	p.position = Vector3(240.0, 12.0, 90.0)
	var rmsg: String = String(p.respawn_character())
	_check(not rmsg.is_empty() and is_equal_approx(float(prog.hp), float(prog.max_hp)) and p.position.distance_to(Vector3(14.0, 3.0, -9.0)) < 0.01, "respawn_character restores HP and teleports cleanly to respawn_position")

	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(cfg_path)
	if FileAccess.file_exists(rep_path):
		DirAccess.remove_absolute(rep_path)
	p.free()
	prog.free()
	dlg.free()
	net.free()
	s1.free()
	s2.free()

func _verify_skinned_mesh_weights(mesh: ArrayMesh, bone_count: int, label_prefix: String) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		_check(false, "%s has surfaces" % label_prefix)
		return false
	for s_idx in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(s_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if verts.is_empty() or norms.size() != verts.size() or bones.size() != verts.size() * 4 or weights.size() != verts.size() * 4:
			_check(false, "%s surf %d has valid skin arrays" % [label_prefix, s_idx])
			return false
		for v in range(verts.size()):
			var w_sum := 0.0
			for k in range(4):
				var bi := bones[v * 4 + k]
				var wi := weights[v * 4 + k]
				if bi < 0 or bi >= bone_count or is_nan(wi) or wi < -0.001:
					_check(false, "%s surf %d vertex %d valid bone/weight" % [label_prefix, s_idx, v])
					return false
				w_sum += wi
			if absf(w_sum - 1.0) > 0.005:
				_check(false, "%s surf %d vertex %d weight sum %.4f == 1.0" % [label_prefix, s_idx, v, w_sum])
				return false
		var winding_alignment := 0.0
		for t in range(0, indices.size() - 2, 3):
			var ia := indices[t]
			var ib := indices[t + 1]
			var ic := indices[t + 2]
			var cw_n := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
			if cw_n.length_squared() > 1e-10:
				winding_alignment += cw_n.dot(norms[ia] + norms[ib] + norms[ic])
		if winding_alignment <= 0.0:
			_check(false, "%s surf %d has CW outward winding (align=%.4f)" % [label_prefix, s_idx, winding_alignment])
			return false
	_check(true, "%s all %d surfaces have valid normalized skin weights & CW outward winding" % [label_prefix, mesh.get_surface_count()])
	return true

func _test_skeletal_rigs_and_articulation() -> void:
	# 1. HumanoidRig structure, Skin binds & vertex weights
	var rig: Node3D = HumanoidRigScript.new()
	_check(rig.skeleton != null and rig.skeleton.get_bone_count() == 22, "HumanoidRig has 22 SkeletonProfileHumanoid bones")
	_check(rig.skin != null and rig.skin.get_bind_count() == 22, "HumanoidRig Skin has 22 inverse-rest binds")
	_check(rig.attach_head != null and rig.attach_chest != null and rig.attach_hips != null and rig.attach_left_hand != null and rig.attach_right_hand != null and rig.attach_left_arm != null and rig.attach_right_arm != null, "HumanoidRig exposes all 7 BoneAttachment3D sockets")
	_verify_skinned_mesh_weights(rig.body_mesh_instance.mesh as ArrayMesh, rig.skeleton.get_bone_count(), "HumanoidRig")

	# 2. HumanoidAnimator clips, AnimationTree config, and forward strike direction
	var anim: Node = HumanoidAnimScript.new()
	rig.add_child(anim)
	anim.bind(rig)
	_check(anim.anim_tree != null and anim.anim_tree.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "HumanoidAnimator uses ANIMATION_CALLBACK_MODE_PROCESS_MANUAL")
	for clip in HumanoidAnimScript.ALL_CLIP_NAMES:
		_check(anim.anim_player.has_animation(clip), "HumanoidAnimator has clip " + clip)

	# Verify combo_1/2/3 swing RightHand forward (-Z) rather than backward (+Z)
	var rh_idx: int = rig.skeleton.find_bone("RightHand")
	var combo_peaks := [["combo_1", 0.17], ["combo_2", 0.17], ["combo_3", 0.22]]
	for cp in combo_peaks:
		for bi in range(rig.skeleton.get_bone_count()):
			rig.skeleton.set_bone_pose_rotation(bi, Quaternion.IDENTITY)
		var clip_anim: Animation = anim.anim_player.get_animation(String(cp[0]))
		var t_peak: float = float(cp[1])
		for tr_i in range(clip_anim.get_track_count()):
			if clip_anim.track_get_type(tr_i) == Animation.TYPE_ROTATION_3D:
				var p_str := String(clip_anim.track_get_path(tr_i))
				var bname := p_str.get_slice(":", 1)
				var b_idx: int = rig.skeleton.find_bone(bname)
				if b_idx >= 0:
					rig.skeleton.set_bone_pose_rotation(b_idx, clip_anim.rotation_track_interpolate(tr_i, t_peak))
		rig.skeleton.force_update_all_bone_transforms()
		var rh_pos: Vector3 = rig.skeleton.get_bone_global_pose(rh_idx).origin
		_check(rh_pos.z < -0.15, "%s places RightHand forward in -Z (got z=%.3f)" % [String(cp[0]), rh_pos.z])

	# Reset poses and verify live tree update
	for bi in range(rig.skeleton.get_bone_count()):
		rig.skeleton.set_bone_pose_rotation(bi, Quaternion.IDENTITY)
	get_root().add_child(rig)
	anim.trigger_combo(1)
	anim.update(0.016, {"vel_local": Vector3(0.0, 0.0, -5.0), "on_floor": true, "is_aiming": true})
	_check(is_finite(rig.skeleton.get_bone_global_pose(rh_idx).origin.x), "HumanoidAnimator advances cleanly inside SceneTree")

	# 3. Analytical 2-Bone IK accuracy & forward knee pole
	var p_hip := Vector3(0.105, 0.90, 0.0)
	var p_target := Vector3(0.105, 0.28, -0.08)
	var ik: Dictionary = HumanoidAnimScript.solve_two_bone_ik(p_hip, p_target, 0.43, 0.40, Vector3(0.0, 0.0, -1.0))
	var end_pos: Vector3 = ik["end_pos"]
	var mid_pos: Vector3 = ik["mid_pos"]
	_check(end_pos.distance_to(p_target) < 0.025, "2-bone Foot IK reaches sloped target within 0.025m")
	_check(mid_pos.z < p_hip.z, "2-bone Foot IK bends knee forward (-Z)")

	get_root().remove_child(rig)
	rig.free()

	# 4. CreatureRig across all archetypes
	var archetypes := ["alpha_rex", "raptor", "biped", "quadruped", "titan", "golem", "oni", "arachnid", "wyvern", "serpent"]
	for arch in archetypes:
		var cr: Node3D = CreatureRigScript.new()
		cr.build(arch, Color(0.5, 0.3, 0.2), Color(0.9, 0.7, 0.2), Color(1.0, 0.2, 0.2))
		_check(cr.skeleton != null and cr.skeleton.get_bone_count() >= 5, "CreatureRig[%s] built skeleton" % arch)
		_verify_skinned_mesh_weights(cr.body_mesh_instance.mesh as ArrayMesh, cr.skeleton.get_bone_count(), "CreatureRig[%s]" % arch)
		for st in [
			{"velocity": Vector3.ZERO},
			{"velocity": Vector3(0.0, 0.0, -4.5)},
			{"velocity": Vector3.ZERO, "is_winding_up": true, "windup_timer": 0.3},
			{"velocity": Vector3.ZERO, "stun_timer": 1.0},
			{"velocity": Vector3.ZERO, "knocked_out_timer": 3.0}
		]:
			cr.update_animation(0.03, st)
		cr.free()

	# 5. Option A: External glTF Humanoid Adoption, Mixamo Bone Aliasing, Track Prefix, Clip Override & Overlay
	var rig2: Node3D = HumanoidRigScript.new()
	var ext_root := Node3D.new()
	ext_root.name = "ExternalRoot"
	var ext_arm := Node3D.new()
	ext_arm.name = "Armature"
	ext_root.add_child(ext_arm)
	var ext_skel := Skeleton3D.new()
	ext_skel.name = "Skeleton3D"
	ext_arm.add_child(ext_skel)
	var mixamo_bones := [
		["mixamorig:Hips", -1, Vector3(0.0, 0.94, 0.0)],
		["mixamorig:Spine", 0, Vector3(0.0, 0.12, 0.0)],
		["mixamorig:Spine2", 1, Vector3(0.0, 0.22, 0.0)],
		["mixamorig:Neck", 2, Vector3(0.0, 0.22, 0.0)],
		["mixamorig:Head", 3, Vector3(0.0, 0.10, 0.0)],
		["mixamorig:LeftShoulder", 2, Vector3(-0.07, 0.16, 0.0)],
		["mixamorig:LeftArm", 5, Vector3(-0.14, -0.02, 0.0)],
		["mixamorig:LeftForeArm", 6, Vector3(0.0, -0.28, 0.0)],
		["mixamorig:LeftHand", 7, Vector3(0.0, -0.26, 0.0)],
		["mixamorig:RightShoulder", 2, Vector3(0.07, 0.16, 0.0)],
		["mixamorig:RightArm", 9, Vector3(0.14, -0.02, 0.0)],
		["mixamorig:RightForeArm", 10, Vector3(0.0, -0.28, 0.0)],
		["mixamorig:RightHand", 11, Vector3(0.0, -0.26, 0.0)],
		["mixamorig:LeftUpLeg", 0, Vector3(-0.105, -0.04, 0.0)],
		["mixamorig:LeftLeg", 13, Vector3(0.0, -0.43, 0.0)],
		["mixamorig:LeftFoot", 14, Vector3(0.0, -0.40, 0.0)],
		["mixamorig:RightUpLeg", 0, Vector3(0.105, -0.04, 0.0)],
		["mixamorig:RightLeg", 16, Vector3(0.0, -0.43, 0.0)],
		["mixamorig:RightFoot", 17, Vector3(0.0, -0.40, 0.0)]
	]
	for mb in mixamo_bones:
		var bi := ext_skel.add_bone(String(mb[0]))
		ext_skel.set_bone_parent(bi, int(mb[1]))
		ext_skel.set_bone_rest(bi, Transform3D(Basis.IDENTITY, mb[2] as Vector3))
		ext_skel.set_bone_pose_position(bi, mb[2] as Vector3)
	var ext_mesh := MeshInstance3D.new()
	ext_mesh.name = "HeroMesh"
	ext_mesh.mesh = BoxMesh.new()
	ext_skel.add_child(ext_mesh)
	var ext_ap := AnimationPlayer.new()
	ext_ap.name = "ExtAnimPlayer"
	ext_root.add_child(ext_ap)
	var ext_lib := AnimationLibrary.new()
	var ext_idle := Animation.new()
	ext_idle.length = 1.0
	var tr_idx := ext_idle.add_track(Animation.TYPE_ROTATION_3D)
	ext_idle.track_set_path(tr_idx, NodePath("Armature/Skeleton3D:mixamorig:RightArm"))
	ext_idle.rotation_track_insert_key(tr_idx, 0.0, Quaternion.IDENTITY)
	ext_idle.rotation_track_insert_key(tr_idx, 1.0, Quaternion(Vector3.RIGHT, 0.25))
	ext_lib.add_animation("idle", ext_idle)
	ext_ap.add_animation_library("", ext_lib)

	_check(rig2.adopt_external_node(ext_root), "HumanoidRig adopts external Mixamo hierarchy")
	_check(rig2.is_external_model_loaded(), "HumanoidRig marks external model loaded")
	_check(rig2.get_skeleton_track_prefix() == "ExternalRoot/Armature/Skeleton3D", "HumanoidRig resolves nested Skeleton3D track prefix")
	var rh_mix_idx: int = rig2.resolve_bone_index("RightHand")
	_check(rh_mix_idx >= 0 and rig2.attach_right_hand.bone_idx == rh_mix_idx, "HumanoidRig resolves RightHand Mixamo alias & rebinds attachment")
	rig2.apply_armament_stage(true, 3)
	_check(ext_mesh.material_overlay != null, "HumanoidRig applies Armament material_overlay onto external mesh")
	rig2.apply_armament_stage(false, 0)
	_check(ext_mesh.material_overlay == null, "HumanoidRig clears Armament material_overlay cleanly")

	var anim2: Node = HumanoidAnimScript.new()
	rig2.add_child(anim2)
	anim2.bind(rig2)
	_check(anim2.external_clip_count >= 1, "HumanoidAnimator ingests external clip override (count=%d)" % anim2.external_clip_count)
	for clip2 in HumanoidAnimScript.ALL_CLIP_NAMES:
		_check(anim2.anim_player.has_animation(clip2), "External HumanoidAnimator keeps clip " + clip2)
	var adopted_idle: Animation = anim2.anim_player.get_animation("idle")
	var idle_path: String = String(adopted_idle.track_get_path(0))
	_check(idle_path.begins_with("ExternalRoot/Armature/Skeleton3D:"), "External idle track retargeted cleanly (got %s)" % idle_path)
	get_root().add_child(rig2)
	anim2.update(0.016, {"vel_local": Vector3(0.0, 0.0, -3.0), "on_floor": true})
	_check(is_finite(rig2.skeleton.get_bone_global_pose(rh_mix_idx).origin.x), "External Mixamo rig advances cleanly inside SceneTree")
	get_root().remove_child(rig2)
	rig2.free()

	# 6. Option A: External Creature Adoption, Animation Playback & Telegraph Overlay
	var cr2: Node3D = CreatureRigScript.new()
	var c_ext := Node3D.new()
	var c_mesh := MeshInstance3D.new()
	c_mesh.mesh = BoxMesh.new()
	c_ext.add_child(c_mesh)
	var c_ap := AnimationPlayer.new()
	var c_lib := AnimationLibrary.new()
	var c_idle := Animation.new()
	c_idle.length = 1.0
	c_lib.add_animation("idle", c_idle)
	var c_atk := Animation.new()
	c_atk.length = 0.5
	c_lib.add_animation("attack", c_atk)
	c_ap.add_animation_library("", c_lib)
	c_ext.add_child(c_ap)
	_check(cr2.adopt_external_node(c_ext), "CreatureRig adopts external creature node")
	_check(cr2.is_external_model_loaded(), "CreatureRig marks external model loaded")
	cr2.set_telegraph_emission(true, Color(1.0, 0.3, 0.2), 2.0)
	_check(c_mesh.material_overlay != null, "CreatureRig applies telegraph material_overlay to external mesh")
	cr2.set_telegraph_emission(false, Color.BLACK, 0.0)
	_check(c_mesh.material_overlay == null, "CreatureRig clears telegraph material_overlay cleanly")
	get_root().add_child(cr2)
	cr2.update_animation(0.03, {"velocity": Vector3.ZERO})
	cr2.update_animation(0.03, {"velocity": Vector3.ZERO, "is_winding_up": true})
	_check(c_ap.assigned_animation == "attack", "CreatureRig selects external attack animation on windup")
	get_root().remove_child(cr2)
	cr2.free()

