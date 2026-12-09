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
	_test_derived_pools_and_no_respec_exploit()
	_test_all_five_skill_tree_branches()
	_test_catalog_creatures_and_races()
	_test_progression_combat_teleport_save_round_trip()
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
	for r in CatalogScript.RACE_WEIGHTS:
		var rname := String(r["name"])
		var has_map: bool = RacialScript.DISPLAY_RACE_TO_ID.has(rname)
		_check(has_map, "race %s maps in RacialAbilityController" % rname)
		if has_map:
			var rid: String = RacialScript.DISPLAY_RACE_TO_ID[rname]
			_check(RacialScript.RACE_SIGNATURE_ABILITIES.has(rid), "race %s has signature ability" % rname)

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
