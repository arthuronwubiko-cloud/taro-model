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
const AuraScript := preload("res://scripts/systems/aura_haki_system.gd")
const WeatherScript := preload("res://scripts/systems/weather_crisis_system.gd")
const ThemeScript := preload("res://scripts/ui/taros_ui_theme.gd")
const ConstellationScript := preload("res://scripts/ui/skill_tree_constellation.gd")
const CommandScript := preload("res://scripts/systems/command_system.gd")
const HUDScript := preload("res://scripts/ui/hud_controller.gd")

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
	_test_model_3d_loader_pbr_and_mob_profiles()
	_test_glb_binary_headers_and_bounds()
	_test_terrain_pbr_and_weather_surface_state()
	_test_weather_crisis_system()
	_test_vfx_combat_feedback_and_evolution()
	_test_ui_constellation_and_theme_invariants()
	_test_domain1_and_domain3_regressions()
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

func _test_model_3d_loader_pbr_and_mob_profiles() -> void:
	# 1. All 24 material profiles + 8 terrain profiles resolve to valid albedo/orm/normal PNGs
	_check(ModelLoaderScript.MATERIAL_PROFILE_CONFIG.size() == 24, "Model3DLoader exposes all 24 PBR material profiles")
	var all_profiles: Array[String] = []
	for k in ModelLoaderScript.MATERIAL_PROFILE_CONFIG.keys():
		all_profiles.append(String(k))
	for tp in ["terrain_grass", "terrain_stone", "terrain_sand", "terrain_snow", "terrain_ash", "terrain_cobble", "terrain_swamp", "terrain_crystal"]:
		all_profiles.append(String(tp))
	for prof in all_profiles:
		for suffix in ["albedo", "orm", "normal"]:
			var p := "%s/%s_%s.png" % [ModelLoaderScript.TEXTURE_ROOT, prof, suffix]
			_check(FileAccess.file_exists(p) or FileAccess.file_exists(ProjectSettings.globalize_path(p)), "texture exists for %s (%s)" % [prof, suffix])

	# 2. build_material() PBR properties, glass alpha/refraction, and #12141A albedo floor
	var steel_mat := ModelLoaderScript.build_material({"primary_hex": "#000000", "material_profile": "steel"}) as ORMMaterial3D
	_check(steel_mat != null and steel_mat.albedo_color.r >= ModelLoaderScript.ALBEDO_FLOOR.r - 0.001, "build_material enforces #12141A albedo floor on dark hex")
	_check(steel_mat != null and steel_mat.uv1_triplanar and steel_mat.normal_enabled, "build_material enables triplanar ORM and normal mapping")
	var glass_mat := ModelLoaderScript.build_material({"primary_hex": "#E0F0FF", "material_profile": "glass", "is_refractive_glass": true}) as ORMMaterial3D
	_check(glass_mat != null and glass_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and glass_mat.refraction_enabled and glass_mat.cull_mode == BaseMaterial3D.CULL_DISABLED, "refractive glass configures alpha, refraction, and double-sided culling")

	# 3. All 30 mobs resolve to real organic/construct PBR profiles (never forged_steel_blade)
	var mob_specs := AssetRegistryScript.get_assets_by_category("mobs")
	_check(mob_specs.size() == 30, "registry yields 30 mob specs for organic PBR check")
	for mspec in mob_specs:
		var resolved_prof: String = ModelLoaderScript.resolve_material_profile(mspec)
		_check(resolved_prof != "forged_steel_blade" and ModelLoaderScript.MATERIAL_PROFILE_CONFIG.has(resolved_prof), "%s resolves to organic/construct profile (%s)" % [String(mspec.get("id", "")), resolved_prof])

	# 4. itm_13 originality check
	var itm13 := AssetRegistryScript.get_spec("itm_13")
	_check(String(itm13.get("name", "")) == "Arcane Characteristic", "itm_13 uses original Arcane Characteristic naming")

	# 5. Cinder_Moth Wing_Center alignment & symmetry in Model3DLoader fallback
	var moth_spec := AssetRegistryScript.get_spec("mob_24")
	var moth_dims := AssetRegistryScript.get_dimensions(moth_spec)
	var moth_fb := ModelLoaderScript.build_fallback("mob_24", moth_spec)
	var wings: Array[MeshInstance3D] = []
	for ch in moth_fb.get_children():
		if ch is MeshInstance3D and String(ch.name).begins_with("Wing_"):
			wings.append(ch as MeshInstance3D)
	var wing_center := moth_fb.get_node_or_null("Wing_Center") as Node3D
	_check(wings.size() == 2 and wing_center != null, "Cinder_Moth fallback builds symmetrical wings and Wing_Center socket")
	if wings.size() == 2 and wing_center != null:
		var wing_l: MeshInstance3D = wings[0]
		var wing_r: MeshInstance3D = wings[1]
		_check(absf(wing_l.position.x + wing_r.position.x) < 0.001 and absf(wing_l.position.x) > 0.1 and is_equal_approx(wing_l.position.y, wing_r.position.y) and is_equal_approx(wing_l.position.z, wing_r.position.z), "Cinder_Moth wings are mirror-symmetrical across X=0")
		_check(absf(wing_center.position.x) < 0.001 and absf(wing_center.position.y - moth_dims.y * 0.60) < 0.05, "Cinder_Moth Wing_Center sits centered between wings")
	moth_fb.free()

	# 6. Abyssal_Kraken silhouette + Sunscale_Scorpion tail reset in EnemyEntity
	var kraken := EnemyScript.new()
	kraken.setup_species("Abyssal_Kraken", 136, Vector3.ZERO, null, null)
	_check(kraken.model_root.get_node_or_null("Tail") == null, "Abyssal_Kraken suppresses generic rear Tail cylinder")
	_check(kraken.head_joint != null and kraken.head_joint.get_node_or_null("Snout_Wedge") == null and kraken.head_joint.get_node_or_null("Kraken_Head") != null, "Abyssal_Kraken uses cephalopod Kraken_Head without reptile snout")
	kraken.free()

	var scorp := EnemyScript.new()
	scorp.setup_species("Sunscale_Scorpion", 54, Vector3.ZERO, null, null)
	_check(scorp.tail_mesh != null, "Sunscale_Scorpion creates tail_mesh")
	if scorp.tail_mesh != null:
		scorp.is_winding_up = true
		scorp.windup_timer = 0.25
		for _i in range(10):
			scorp._animate_creature(0.05)
		var raised_x: float = scorp.tail_mesh.rotation_degrees.x
		scorp.is_winding_up = false
		scorp.windup_timer = 0.0
		scorp.attack_recovery_timer = 0.0
		for _j in range(18):
			scorp._animate_creature(0.05)
		var idle_x: float = scorp.tail_mesh.rotation_degrees.x
		_check(raised_x > 75.0 and absf(idle_x - 48.0) < 1.5, "Sunscale_Scorpion tail strikes toward 82 deg and smoothly resets to 48 deg when idle")
	scorp.free()

func _test_glb_binary_headers_and_bounds() -> void:
	var assets: Dictionary = AssetRegistryScript.get_all_assets()
	_check(assets.size() == 145, "GLB binary audit covers all 145 manifest assets")
	for aid_var in assets.keys():
		var aid: String = String(aid_var)
		var spec: Dictionary = assets[aid] as Dictionary
		var glb_path: String = String(spec.get("glb_path", ""))
		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		_check(f != null, "%s GLB opens cleanly (%s)" % [aid, glb_path])
		if f == null:
			continue
		f.big_endian = false
		var magic: int = f.get_32()
		var ver: int = f.get_32()
		var total_len: int = f.get_32()
		var json_len: int = f.get_32()
		var json_type: int = f.get_32()
		var header_ok: bool = (magic == 0x46546C67 and ver == 2 and total_len == f.get_length())
		var json_ok: bool = (json_type == 0x4E4F534A and json_len > 0 and json_len <= f.get_length() - 20)
		_check(header_ok, "%s GLB header magic/version/length valid" % aid)
		_check(json_ok, "%s GLB JSON chunk valid" % aid)
		if not header_ok or not json_ok:
			f.close()
			continue
		var raw_gltf: Variant = JSON.parse_string(f.get_buffer(json_len).get_string_from_utf8())
		f.close()
		var gltf: Dictionary = raw_gltf as Dictionary if raw_gltf is Dictionary else {}
		var asset_meta: Dictionary = gltf.get("asset", {}) as Dictionary
		_check(String(asset_meta.get("version", "")) == "2.0", "%s glTF asset.version is 2.0" % aid)

		var nodes: Array = gltf.get("nodes", []) as Array
		var meshes: Array = gltf.get("meshes", []) as Array
		var accessors: Array = gltf.get("accessors", []) as Array
		var node_names: Dictionary = {}
		var has_bounds: bool = false
		var min_v: Vector3 = Vector3.ZERO
		var max_v: Vector3 = Vector3.ZERO
		var total_tris: int = 0

		for n_var in nodes:
			var node_d: Dictionary = n_var as Dictionary
			var nname: String = String(node_d.get("name", ""))
			node_names[nname] = true
			if not node_d.has("mesh"):
				continue
			var is_col_only: bool = nname.ends_with("-convcolonly") or nname.ends_with("-colonly")
			var mesh_idx: int = int(node_d.get("mesh", -1))
			if mesh_idx < 0 or mesh_idx >= meshes.size():
				continue
			var mesh_d: Dictionary = meshes[mesh_idx] as Dictionary
			var prims: Array = mesh_d.get("primitives", []) as Array
			for p_var in prims:
				var prim_d: Dictionary = p_var as Dictionary
				if prim_d.has("indices"):
					var idx_acc_i: int = int(prim_d.get("indices", -1))
					if idx_acc_i >= 0 and idx_acc_i < accessors.size():
						var idx_acc: Dictionary = accessors[idx_acc_i] as Dictionary
						total_tris += int(idx_acc.get("count", 0)) / 3
				if is_col_only:
					continue
				var attrs: Dictionary = prim_d.get("attributes", {}) as Dictionary
				if attrs.has("POSITION"):
					var pos_acc_i: int = int(attrs.get("POSITION", -1))
					if pos_acc_i >= 0 and pos_acc_i < accessors.size():
						var pos_acc: Dictionary = accessors[pos_acc_i] as Dictionary
						var amin: Array = pos_acc.get("min", []) as Array
						var amax: Array = pos_acc.get("max", []) as Array
						if amin.size() == 3 and amax.size() == 3:
							var pmin := Vector3(float(amin[0]), float(amin[1]), float(amin[2]))
							var pmax := Vector3(float(amax[0]), float(amax[1]), float(amax[2]))
							if not has_bounds:
								min_v = pmin
								max_v = pmax
								has_bounds = true
							else:
								min_v = Vector3(minf(min_v.x, pmin.x), minf(min_v.y, pmin.y), minf(min_v.z, pmin.z))
								max_v = Vector3(maxf(max_v.x, pmax.x), maxf(max_v.y, pmax.y), maxf(max_v.z, pmax.z))

		var expected_dims: Vector3 = AssetRegistryScript.get_dimensions(spec)
		_check(has_bounds and (max_v - min_v).distance_to(expected_dims) < 0.01, "%s visual bounds match manifest dimensions" % aid)
		_check(total_tris > 0 and total_tris <= int(spec.get("lod0_tris", 0)), "%s triangle count (%d) fits lod0_tris budget" % [aid, total_tris])
		var req_sock: String = String(spec.get("socket_marker", ""))
		if req_sock.is_empty():
			req_sock = String(spec.get("vfx_socket_name", ""))
		if not req_sock.is_empty():
			_check(node_names.has(req_sock), "%s contains required socket '%s'" % [aid, req_sock])

func _test_terrain_pbr_and_weather_surface_state() -> void:
	var wld := WorldScript.new()
	wld._ensure_shared_chunk_resources()
	_check(wld._biome_terrain_mats.size() == 11 and wld._biome_terrain_mats.has("Emerald Whisperwoods"), "WorldManager builds all 11 biome terrain materials")
	for bname_var in wld._biome_terrain_mats.keys():
		var bname := String(bname_var)
		var mat := wld._biome_terrain_mats[bname] as StandardMaterial3D
		_check(mat != null and mat.uv1_triplanar and mat.uv1_world_triplanar, "%s terrain uses world-space triplanar mapping" % bname)
		_check(mat != null and mat.detail_enabled and mat.detail_blend_mode == BaseMaterial3D.DETAIL_BLEND_MODE_MUL and mat.detail_albedo != null and mat.detail_normal != null, "%s terrain layers PBR detail albedo & normal maps" % bname)
		_check(mat != null and mat.ao_enabled and mat.ao_texture != null and mat.roughness_texture != null, "%s terrain binds ORM AO and roughness textures" % bname)
		_check(mat != null and mat.albedo_color.r >= WorldScript.TERRAIN_ALBEDO_FLOOR.r - 0.001, "%s terrain albedo stays above #12141A floor" % bname)

	var ash_mat := wld._biome_terrain_mats["Obsidian Ashlands"] as StandardMaterial3D
	var dry_base_dict: Dictionary = wld._biome_terrain_base_state["Obsidian Ashlands"] as Dictionary
	var dry_col: Color = dry_base_dict["albedo_color"] as Color
	var dry_rough: float = ash_mat.roughness
	var dry_spec: float = ash_mat.metallic_specular
	var dry_detail: Texture2D = ash_mat.detail_albedo

	wld.apply_weather_surface_state(1.0, 0.0)
	_check(ash_mat.albedo_color.r >= WorldScript.TERRAIN_ALBEDO_FLOOR.r - 0.001 and ash_mat.metallic_specular > dry_spec and ash_mat.roughness < dry_rough, "wet surface state lowers roughness and raises specular without crushing below floor")

	wld.apply_weather_surface_state(0.0, 0.85)
	var frost_mat := wld._biome_terrain_mats["Frostpeak Tundra"] as StandardMaterial3D
	_check(ash_mat.detail_albedo == frost_mat.detail_albedo and ash_mat.albedo_color.b > dry_col.b, "heavy snow accumulation (>=0.50) layers Frostpeak snow detail textures")

	wld.apply_weather_surface_state(0.0, 0.0)
	_check(ash_mat.detail_albedo == dry_detail and is_equal_approx(ash_mat.roughness, dry_rough) and is_equal_approx(ash_mat.metallic_specular, dry_spec), "clearing wetness/snow idempotently restores dry baseline terrain state")
	wld.free()

func _test_weather_crisis_system() -> void:
	_check(WeatherScript.ALL_STATES.size() == 8 and WeatherScript.NORMAL_STATES.size() == 5 and WeatherScript.CRISIS_STATES.size() == 3, "WeatherCrisisSystem defines 5 normal states and 3 crises")
	for bname_var in WorldScript.BIOME_TERRAIN_PROFILES.keys():
		var bname := String(bname_var)
		_check(WeatherScript.BIOME_WEATHER_WEIGHTS.has(bname) and WeatherScript.BIOME_CRISIS_WEIGHTS.has(bname), "%s has biome weather and crisis weights" % bname)

	var opt := OptimizerScript.new()
	var settings := SettingsScript.new()
	var prog := ProgressionScript.new()
	var aura := AuraScript.new()
	var wld := WorldScript.new()
	var ply := PlayerScript.new()
	var wth := WeatherScript.new()
	var cmd := CommandScript.new()
	var sm := SaveManagerScript.new()

	root.add_child(opt)
	root.add_child(wld)
	root.add_child(ply)
	root.add_child(wth)

	wld.optimizer = opt
	wld.settings_system = settings
	wld.weather_system = wth
	ply.progression = prog
	ply.aura_haki = aura
	ply.weather_system = wth
	ply.ui_blocking_input = false
	wth.setup(wld, ply, opt, settings)
	cmd.setup(prog, null, null, wld, ply, opt, null, null, null, settings, aura, null, wth)
	sm.setup(opt, prog, null, null, null, null, aura, ply, cmd, null, null, null, wth)

	# 1. Wind gale & Blood Tempest wind drift + tether bow
	wth.set_weather("wind", 120.0, true)
	var wind_v: Vector3 = wth.get_wind_vector()
	var drift_ground: Vector3 = wth.get_wind_drift_vector(false, false)
	var drift_glide: Vector3 = wth.get_wind_drift_vector(true, true)
	var bow_norm: Vector3 = ply.compute_grapple_wind_bow(Vector3.FORWARD, 18.0)
	_check(wind_v.length() >= 10.0 and drift_ground == Vector3.ZERO and drift_glide.length() > 0.2 and bow_norm.length() > 0.01, "Highland Gale applies airborne drift and grapple tether wind bow")

	# 2. Ash Blizzard stamina chill & Torch/Armament mitigation
	wth.set_weather("ash_blizzard", 135.0, true)
	var chill_raw: float = wth.get_stamina_recovery_multiplier(false, false)
	var chill_torch: float = wth.get_stamina_recovery_multiplier(true, false)
	var chill_both: float = wth.get_stamina_recovery_multiplier(true, true)
	_check(chill_raw < 0.70 and chill_torch > chill_raw and is_equal_approx(chill_both, 1.0), "Ash Blizzard chills stamina recovery and Torch/Armament mitigate it cleanly")
	prog.stamina = 0.0
	ply.torch_enabled = false
	aura.armament_active = false
	ply.apply_weather_resource_regen(1.0)
	var stam_chilled: float = prog.stamina
	prog.stamina = 0.0
	ply.torch_enabled = true
	aura.armament_active = true
	ply.apply_weather_resource_regen(1.0)
	_check(prog.stamina > stam_chilled + 5.0, "apply_weather_resource_regen scales stamina recovery with chill mitigation")

	# 3. Astral Maelstrom +15% spirit regen resonance
	wth.set_weather("astral_maelstrom", 135.0, true)
	_check(is_equal_approx(wth.get_spirit_regen_multiplier(), 1.15), "Astral Maelstrom grants 1.15x spirituality resonance")
	prog.spirituality = 0.0
	ply.apply_weather_resource_regen(1.0)
	_check(is_equal_approx(prog.spirituality, 3.45), "Astral Maelstrom restores +15% spirituality per second (3.45/s)")

	# 4. Particle budget scaling & reduced-motion lightning guard
	var budget_high: Dictionary = wld.get_weather_particle_budget()
	opt.is_8gb_hdd_profile_active = true
	var budget_8gb: Dictionary = wld.get_weather_particle_budget()
	settings.particles_mode = "Off"
	var budget_off: Dictionary = wld.get_weather_particle_budget()
	_check(int(budget_high["precip"]) > 0 and int(budget_high["precip"]) > int(budget_8gb["precip"]) and int(budget_off["precip"]) == 0, "Weather particle budgets scale for 8GB HDD and Off modes")
	settings.reduced_motion = true
	wth.trigger_lightning_flash(1.0)
	var atmos_rm: Dictionary = wth.get_atmosphere_state()
	_check(is_equal_approx(float(atmos_rm["lightning_flash"]), 0.0), "reduced_motion suppresses lightning flashes")
	settings.reduced_motion = false
	opt.is_8gb_hdd_profile_active = false
	settings.particles_mode = "All"

	# 5. /weather crisis preserves 135.0s default & SaveManager weather round-trip
	var crisis_msg: String = cmd.execute_command("/weather crisis")
	_check(not crisis_msg.is_empty() and wth.is_crisis_active() and is_equal_approx(wth.state_duration_sec, 135.0), "/weather crisis preserves 135.0s default duration")
	wth.set_weather("rain", 90.0, true)
	wth.surface_wetness = 0.62
	var payload: Dictionary = sm.build_payload()
	_check(payload.has("weather"), "SaveManager payload includes weather state")
	wth.set_weather("clear", 180.0, true)
	sm.apply_payload(payload)
	_check(wth.current_state == WeatherScript.STATE_RAIN and absf(wth.surface_wetness - 0.62) < 0.02, "SaveManager round-trip restores weather state and surface wetness")

	root.remove_child(wth)
	root.remove_child(ply)
	root.remove_child(wld)
	root.remove_child(opt)
	sm.free()
	cmd.free()
	wth.free()
	ply.free()
	wld.free()
	aura.free()
	prog.free()
	settings.free()
	opt.free()

func _test_vfx_combat_feedback_and_evolution() -> void:
	var opt := OptimizerScript.new()
	var settings := SettingsScript.new()
	var prog := ProgressionScript.new()
	var aura := AuraScript.new()
	var wld := WorldScript.new()
	var ply := PlayerScript.new()
	var fb := FeedbackScript.new()

	root.add_child(opt)
	root.add_child(wld)
	root.add_child(ply)
	root.add_child(fb)

	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	wld.optimizer = opt
	wld.settings_system = settings
	ply.progression = prog
	ply.aura_haki = aura
	ply.world = wld
	ply._build_player_visuals_and_camera()
	fb.setup(ply, wld)
	fb._impact_player = null

	# 1. Pathway Evolution tiers (Seq 10 -> 0) & body_type preservation
	ply.set_body_type("female")
	ply.apply_appearance_by_keys({"race": "Human"})
	_check(ply.body_type == "female", "apply_appearance_by_keys preserves body_type when omitted")
	ply.set_body_type("male")
	_check(ply.body_type == "male" and ply.right_shoulder != null and ply.right_shoulder.position.x > 0.37, "set_body_type('male') restores male body_type and shoulder offset (> 0.37)")

	prog.pathway = "Unawakened Mortal"
	prog.sequence_rank = 10
	ply.refresh_pathway_evolution_visuals(true)
	_check(ply.get_evolution_vfx_tier() == 0, "Seq 10 mortal maps to evolution tier 0")

	prog.pathway = "Seer of Fog"
	prog.sequence_rank = 8
	ply.apply_pathway_evolution_visuals("Seer of Fog", 8, 0.25)
	_check(ply.get_evolution_vfx_tier() == 1 and ply._evo_cuff_left != null and ply._evo_cuff_right != null, "Seq 8 maps to evolution tier 1 with arcane cuff trim")

	prog.sequence_rank = 5
	ply.apply_pathway_evolution_visuals("Seer of Fog", 5, 0.55)
	_check(ply.get_evolution_vfx_tier() == 2 and ply._evo_dorsal_crest != null and ply._evo_dorsal_crest.name == "DorsalSigilCrest", "Seq 5 maps to evolution tier 2 with DorsalSigilCrest")

	prog.sequence_rank = 1
	ply.apply_pathway_evolution_visuals("Seer of Fog", 1, 0.90)
	_check(ply.get_evolution_vfx_tier() == 3 and ply._evo_halo_group != null and ply._evo_halo_group.name == "AstralHaloCrown", "Seq 1 maps to evolution tier 3 with AstralHaloCrown")

	# 2. Tiered hitstop & include_extras VFX pool conservation
	_check(is_equal_approx(fb._resolve_hitstop_duration(false, "strike"), FeedbackScript.LIGHT_HITSTOP_SEC), "light hit uses 0.035s hitstop")
	_check(is_equal_approx(fb._resolve_hitstop_duration(true, "strike"), FeedbackScript.HEAVY_HITSTOP_SEC), "heavy hit uses 0.075s hitstop")
	_check(is_equal_approx(fb._resolve_hitstop_duration(false, "parry"), FeedbackScript.FINISHER_HITSTOP_SEC), "parry uses 0.095s finisher hitstop")

	wld.spawn_vfx_burst(Vector3.ZERO, Color(0.8, 0.6, 0.2), 1.4, true, Vector3.UP, false)
	_check(wld._spark_particles.is_empty() and wld._shader_vfx_pool.is_empty(), "spawn_vfx_burst with include_extras=false avoids spawning extra sparks/rings")
	wld.spawn_vfx_burst(Vector3.ZERO, Color(0.8, 0.6, 0.2), 1.4, true, Vector3.UP, true)
	_check(not wld._spark_particles.is_empty() and not wld._shader_vfx_pool.is_empty(), "spawn_vfx_burst with include_extras=true spawns sparks and shockwave ring")

	# 3. Low Spark HDR clamp uniform on slash arc shader
	settings.effects_mode = "Low Spark"
	wld.spawn_slash_arc_vfx(Vector3.ZERO, Basis.IDENTITY, Color.WHITE, Color.PURPLE, 2.0, 0.28, 2.4, 0.18, false, 3.0)
	var slash_mat: ShaderMaterial = null
	for entry_var in wld._shader_vfx_pool:
		var entry_dict: Dictionary = entry_var as Dictionary
		var candidate_mat: ShaderMaterial = entry_dict.get("mat") as ShaderMaterial
		if float(entry_dict.get("timer", 0.0)) > 0.0 and candidate_mat != null and is_equal_approx(float(candidate_mat.get_shader_parameter("ring_mode")), 0.0):
			slash_mat = candidate_mat
			break
	_check(slash_mat != null and is_equal_approx(float(slash_mat.get_shader_parameter("low_spark_mode")), 1.0), "Low Spark mode passes low_spark_mode=1.0 clamp to vfx_slash_arc.gdshader")

	settings.effects_mode = "High (Effect Mode)"
	fb.trigger_parry_feedback(Vector3(0, 1, 0), true, 40.0)
	fb.trigger_shield_shatter_feedback(Vector3(0, 1, 0), 1.2)
	Engine.time_scale = 1.0

	root.remove_child(fb)
	root.remove_child(ply)
	root.remove_child(wld)
	root.remove_child(opt)
	fb.free()
	ply.free()
	wld.free()
	aura.free()
	prog.free()
	settings.free()
	opt.free()

func _test_ui_constellation_and_theme_invariants() -> void:
	# 1. TarosUITheme WCAG 2.1 AA contrast, Fitts >=44px targets, and high_contrast pill styling
	_check(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_PARCHMENT, ThemeScript.COLOR_OBSIDIAN) >= 7.0, "parchment on obsidian passes WCAG AAA")
	_check(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_TEXT_SECONDARY, ThemeScript.COLOR_OBSIDIAN) >= 4.5, "secondary text passes WCAG AA")
	_check(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_TEXT_DISABLED, ThemeScript.COLOR_OBSIDIAN) >= 4.5, "disabled text passes WCAG AA")
	_check(ThemeScript.compute_contrast_ratio(ThemeScript.COLOR_OBSIDIAN, ThemeScript.COLOR_BRASS) >= 4.5, "primary brass CTA text passes WCAG AA")

	var btn := Button.new()
	ThemeScript.style_button(btn, "primary", false)
	_check(btn.custom_minimum_size.y >= float(ThemeScript.MIN_TARGET_PX), "style_button enforces >=44px touch target")
	var pill_btn := Button.new()
	ThemeScript.style_pill(pill_btn, ThemeScript.COLOR_BRASS, ThemeScript.COLOR_SLATE, true, false, 6)
	var pill_sb := pill_btn.get_theme_stylebox("normal") as StyleBoxFlat
	_check(pill_sb != null and pill_sb.border_width_left >= 2 and pill_sb.border_color == ThemeScript.COLOR_BRASS_BRIGHT, "style_pill honors high_contrast border width and brightness on inactive pills")
	_check(pill_btn.get_theme_color("font_color") == Color("#F5EFE2"), "style_pill honors high_contrast font color on inactive pills")
	pill_btn.free()
	btn.free()

	# 2. SkillTreeSystem route planner, search, branch mastery & build summary
	var st := SkillScript.new()
	var prog := ProgressionScript.new()
	var path: Array[String] = st.get_unlock_path("c_key_titan")
	_check(path.size() == 5 and path[0] == "c_root" and path[path.size() - 1] == "c_key_titan" and st.get_unlock_path_cost("c_key_titan") == 6, "get_unlock_path computes ordered dependency route and exact SP cost")
	st.skill_points = 4
	_check(not bool(st.unlock_path_to("c_key_titan", prog)["ok"]), "unlock_path_to blocks route when SP is insufficient")
	st.skill_points = 12
	var unlock_res: Dictionary = st.unlock_path_to("c_key_titan", prog)
	_check(bool(unlock_res.get("ok", false)) and st.has_skill("c_key_titan") and st.has_skill("c_breaker") and st.has_skill("c_slam"), "unlock_path_to unlocks full prerequisite chain cleanly")
	_check(st.search_nodes("Keystone").size() == 10 and st.search_nodes("", "arcane").size() == 9, "search_nodes filters keystones and branches accurately")
	for nid_var in st.get_branch_nodes("combat"):
		var nid := String(nid_var)
		if not st.has_skill(nid):
			st.unlock_node(nid, prog)
	var mastery: Dictionary = st.get_branch_mastery_progress("combat")
	_check(bool(mastery.get("mastered", false)) and int(mastery.get("unlocked", 0)) == 9, "branch mastery reaches 9/9 mastered")
	var summary: Dictionary = st.get_build_summary(prog)
	_check(not String(summary.get("archetype_title", "")).is_empty() and not String(summary.get("sequence_summary", "")).is_empty(), "get_build_summary generates archetype title and sequence summary")

	# 3. Constellation layout geometry: all 45 nodes non-overlapping across 5 radial sectors
	var positions: Dictionary = ConstellationScript.compute_node_positions()
	_check(positions.size() == 45, "SkillTreeConstellation positions all 45 skill nodes")
	var min_dist: float = 99999.0
	var pos_vals: Array = positions.values()
	for i in range(pos_vals.size()):
		for j in range(i + 1, pos_vals.size()):
			var d: float = (pos_vals[i] as Vector2).distance_to(pos_vals[j] as Vector2)
			if d < min_dist:
				min_dist = d
	_check(min_dist >= 32.0, "constellation node positions maintain clear visual spacing (min=%.1f)" % min_dist)

	# 4. CoreLoopHUD dynamic positioning below _tl_cluster
	var loop := CoreLoopScript.new()
	var hud := HUDScript.new()
	root.add_child(hud)
	hud._build_hud()
	hud.attach_core_loop(loop)
	hud.game_started = true
	loop.active = true
	hud._tl_cluster.position = Vector2(12.0, 10.0)
	hud._tl_cluster.size = Vector2(364.0, 320.0)
	hud._update_core_loop_visibility()
	_check(hud.loop_hud != null and hud.loop_hud.visible and hud.loop_hud.offset_top >= hud._tl_cluster.position.y + hud._tl_cluster.size.y + 12.0, "CoreLoopHUD positions cleanly below expanded _tl_cluster without overlap")

	root.remove_child(hud)
	hud.free()
	loop.free()
	st.free()
	prog.free()

func _test_domain1_and_domain3_regressions() -> void:
	var opt := OptimizerScript.new()
	var prog := ProgressionScript.new()
	var aura := AuraScript.new()
	var wld := WorldScript.new()
	var ply := PlayerScript.new()
	var sm := SaveManagerScript.new()

	root.add_child(opt)
	root.add_child(wld)
	root.add_child(ply)
	opt.prewarm_sequential_cache_to_avoid_hdd_seeks()
	ply.progression = prog
	ply.aura_haki = aura
	ply.world = wld
	ply._build_player_visuals_and_camera()

	sm.player = ply
	sm.progression = prog
	sm.world = wld
	sm.aura_haki = aura

	# 1. SaveManager body_type + appearance round-trip
	var skin_keys: Array = GameCatalog.ARK_ANIME_SKIN_TONES.keys()
	var target_skin_key: String = String(skin_keys[skin_keys.size() - 1])
	ply.apply_appearance_by_keys({"body_type": "female", "skin_key": target_skin_key})
	var payload: Dictionary = sm.build_payload()
	ply.apply_appearance_by_keys({"body_type": "male", "skin_key": String(skin_keys[0])})
	sm.apply_payload(payload)
	_check(ply.body_type == "female" and String(ply.appearance_state.get("skin_key", "")) == target_skin_key, "SaveManager round-trip preserves body_type and appearance_state")

	# 2. _floor_skin_srgb across all 14 melanin tones
	var floor_r: float = float(0x12) / 255.0 - 0.001
	var floor_g: float = float(0x14) / 255.0 - 0.001
	var floor_b: float = float(0x1A) / 255.0 - 0.001
	var all_floored := true
	for sk in skin_keys:
		var c: Color = GameCatalog.ARK_ANIME_SKIN_TONES[sk] as Color
		var fc: Color = ply._floor_skin_srgb(c)
		if fc.r < floor_r or fc.g < floor_g or fc.b < floor_b:
			all_floored = false
			break
	_check(skin_keys.size() == 14 and all_floored, "_floor_skin_srgb enforces #12141A floor across all 14 melanin tones")

	# 3. Stage 0/1 vs Stage 2 Haki upper-arm gating + _pre_haki_materials & apply_full_appearance()
	aura.armament_unlocked = true
	aura.armament_active = true
	aura.armament_stage = 0
	ply._refresh_armament_aura_visual(0)
	_check(ply.left_hand.material_override == ply._armament_shader_mat and ply.left_arm.material_override != ply._armament_shader_mat, "Haki Stage 0 coats hands without prematurely coating upper arms")
	aura.armament_stage = 1
	ply._refresh_armament_aura_visual(1)
	_check(ply.left_forearm.material_override == ply._armament_shader_mat and ply.left_arm.material_override != ply._armament_shader_mat, "Haki Stage 1 coats forearms without coating upper arms")
	aura.armament_stage = 2
	ply._refresh_armament_aura_visual(2)
	_check(ply.left_arm.material_override == ply._armament_shader_mat and ply.right_arm.material_override == ply._armament_shader_mat, "Haki Stage 2 coats upper arms")

	var first_skin_key: String = String(skin_keys[0])
	ply.apply_appearance_by_keys({"skin_key": first_skin_key})
	var expected_col: Color = ply._floor_skin_srgb(GameCatalog.ARK_ANIME_SKIN_TONES[first_skin_key] as Color)
	var applied_col: Color = (ply.head_mesh.material_override as ShaderMaterial).get_shader_parameter("albedo_color") as Color
	_check(applied_col.is_equal_approx(expected_col), "apply_full_appearance restores pre-Haki materials before assigning fresh skin SSS material")

	# 4. reduced_motion evolution tick
	prog.pathway = "Seer of Fog"
	prog.sequence_rank = 1
	ply.apply_pathway_evolution_visuals("Seer of Fog", 1, 0.90)
	ply.reduced_motion = true
	var r0_rot_before: float = ply._evo_halo_rings[0].rotation.z if not ply._evo_halo_rings.is_empty() else 0.0
	ply._process(0.1)
	var r0_rot_after: float = ply._evo_halo_rings[0].rotation.z if not ply._evo_halo_rings.is_empty() else 0.0
	_check(not ply._evo_halo_rings.is_empty() and absf(r0_rot_after - r0_rot_before) > 0.0, "reduced_motion evolution tick advances cleanly")

	# 5. LowSpecMemoryAndHDDOptimizer._vfx_cursor ring-buffer wrap on exhaustion
	for i in range(OptimizerScript.MAX_POOLED_VFX_NODES):
		opt.activate_pooled_vfx(Vector3(float(i), 0.0, 0.0), Color.WHITE, 1.0, 1.0, 5.0)
	_check(opt._vfx_cursor == 0, "_vfx_cursor stays at 0 while filling pool")
	opt.activate_pooled_vfx(Vector3(99.0, 0.0, 0.0), Color.RED, 1.0, 1.0, 5.0)
	_check(opt._vfx_cursor == 1, "_vfx_cursor wraps to 1 on first exhausted activation")
	opt.activate_pooled_vfx(Vector3(100.0, 0.0, 0.0), Color.BLUE, 1.0, 1.0, 5.0)
	_check(opt._vfx_cursor == 2, "_vfx_cursor advances to 2 on second exhausted activation")

	root.remove_child(ply)
	root.remove_child(wld)
	root.remove_child(opt)
	sm.free()
	ply.free()
	wld.free()
	aura.free()
	prog.free()
	opt.free()


