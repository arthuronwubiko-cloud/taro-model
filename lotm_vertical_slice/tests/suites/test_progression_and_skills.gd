extends TarosTestSuite

const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")

var progression: Node = null
var skill_tree: Node = null
var combat: Node = null


func suite_name() -> String:
	return "progression_and_skills"


func before_each() -> void:
	progression = track_node(ProgressionScript.new())
	skill_tree = track_node(SkillScript.new())
	combat = track_node(CombatScript.new())


func test_base_hp_race_and_level_scaling() -> void:
	progression.recompute_derived_pools()
	assert_approx(progression.max_hp, 100.0, 0.001, "Level 1 Human starts at 100 Max HP")
	assert_approx(progression.hp, 100.0, 0.001, "fresh character spawns at full HP")

	progression.sync_race_bonuses("Dragonborn")
	assert_approx(progression.max_hp, 135.0, 0.001, "Dragonborn grants +35% Max HP over baseline")

	progression.sync_race_bonuses("Human")
	progression.add_xp(progression.get_xp_for_next_level())
	assert_eq(progression.level, 2, "gaining XP threshold advances to level 2")
	assert_approx(progression.max_hp, 105.0, 0.001, "leveling up adds +5 Max HP")


func test_skill_tree_undo_anti_orphan_and_respec() -> void:
	skill_tree.skill_points = 10
	assert_true(bool((skill_tree.unlock_node("c_root") as Dictionary).get("ok", false)), "root node unlocks")
	assert_true(bool((skill_tree.unlock_node("c_heavy") as Dictionary).get("ok", false)), "tier-2 child node unlocks")
	assert_false(bool((skill_tree.unlock_node("c_key_titan") as Dictionary).get("ok", false)), "keystone blocked without prerequisites")
	assert_false(skill_tree.is_leaf_node("c_root"), "parent with unlocked child cannot be refunded (anti-orphan)")
	assert_true(bool((skill_tree.refund_leaf_node("c_heavy", null, true) as Dictionary).get("ok", false)), "leaf node refunds cleanly")
	assert_true(bool((skill_tree.respec_all(null, true) as Dictionary).get("ok", false)), "full respec succeeds")
	assert_eq(skill_tree.skill_points, 10, "respec restores all spent skill points")
	assert_true(skill_tree.unlocked_nodes.is_empty(), "respec clears all unlocked nodes")


func test_derived_pools_armor_and_no_respec_exploit() -> void:
	var base_hp: float = progression.max_hp
	var base_sp: float = progression.max_spirituality
	skill_tree.skill_points = 20

	assert_true(bool((skill_tree.unlock_node("p_root", progression) as Dictionary).get("ok", false)), "unlock p_root")
	assert_true(bool((skill_tree.unlock_node("a_root", progression) as Dictionary).get("ok", false)), "unlock a_root")
	assert_true(bool((skill_tree.unlock_node("a_arm_power", progression) as Dictionary).get("ok", false)), "unlock a_arm_power")
	assert_true(bool((skill_tree.unlock_node("a_armor_mast", progression) as Dictionary).get("ok", false)), "unlock a_armor_mast")
	assert_approx(progression.max_hp, base_hp + 40.0, 0.001, "a_armor_mast grants +40 max_hp")
	assert_approx(progression.max_spirituality, base_sp + 25.0, 0.001, "p_root grants +25 max_spirituality")

	for _i in range(5):
		if not skill_tree.has_skill("p_root"):
			skill_tree.unlock_node("p_root", progression)
		skill_tree.respec_all(progression, true)

	assert_approx(progression.max_hp, base_hp, 0.001, "repeated respec does not drift max_hp")
	assert_approx(progression.max_spirituality, base_sp, 0.001, "repeated respec does not drift max_spirituality")

	var first_armor: Dictionary = CatalogScript.ARMORS[0] as Dictionary
	var arm_bonus: float = float(first_armor.get("hp_bonus", 0.0))
	combat.equip_armor(0, progression)
	assert_approx(progression.max_hp, base_hp + arm_bonus, 0.001, "equipping armor applies hp_bonus declaratively")


func test_all_five_branches_unlock_and_grant_gameplay_modifiers() -> void:
	skill_tree.skill_points = 200
	var branch_failures: Array[String] = []
	for b_var in SkillScript.BRANCH_ORDER:
		var b: String = String(b_var)
		var bnodes: Array = skill_tree.get_branch_nodes(b)
		if bnodes.is_empty():
			branch_failures.append(b + " empty")

	for tier_n in [1, 2, 3, 4]:
		for nid_var in SkillScript.NODES.keys():
			var nid: String = String(nid_var)
			var ninfo: Dictionary = SkillScript.NODES[nid] as Dictionary
			if int(ninfo.get("tier", 0)) == tier_n:
				var res: Dictionary = skill_tree.unlock_node(nid, progression)
				if not bool(res.get("ok", false)):
					branch_failures.append("failed to unlock " + nid)

	assert_true(branch_failures.is_empty(), "all branch nodes unlock cleanly tier-by-tier: " + ", ".join(PackedStringArray(branch_failures)))
	assert_eq(skill_tree.unlocked_nodes.size(), SkillScript.NODES.size(), "every skill node in NODES unlocked")
	assert_gt(skill_tree.get_melee_damage_mult(), 1.0, "combat branch raises melee damage multiplier")
	assert_true(skill_tree.has_juggernaut_shockwave(), "combat keystone enables Juggernaut shockwave")
	assert_gt(skill_tree.get_grapple_range_mult(), 1.0, "grapple branch extends grapple range")
	assert_true(skill_tree.can_unawakened_blink(), "waypoint branch grants Astral Blink Art")
	assert_true(skill_tree.has_void_blink_nova(), "waypoint keystone enables Void Blink Nova")
	assert_true(skill_tree.has_ritual_savant(), "arcane branch grants Ritual Savant")
	assert_eq(skill_tree.get_obs_bonus_dodges(), 3, "aura branch grants +3 Observation dodges")


func test_skill_tree_route_planner_search_and_mastery() -> void:
	var path: Array[String] = skill_tree.get_unlock_path("c_key_titan")
	assert_gt(float(path.size()), 1.0, "route planner returns multi-step prerequisite path")
	assert_eq(path[0], "c_root", "route begins at branch root")
	assert_eq(path[path.size() - 1], "c_key_titan", "route ends at target keystone")

	var path_cost: int = skill_tree.get_unlock_path_cost("c_key_titan")
	assert_gt(float(path_cost), 0.0, "route cost is positive")
	skill_tree.skill_points = path_cost - 1
	assert_false(bool((skill_tree.unlock_path_to("c_key_titan", progression) as Dictionary).get("ok", false)), "route unlock rejects insufficient SP")

	skill_tree.skill_points = path_cost + 6
	var unlock_res: Dictionary = skill_tree.unlock_path_to("c_key_titan", progression)
	assert_true(bool(unlock_res.get("ok", false)), "route unlock succeeds with sufficient SP")
	assert_true(skill_tree.has_skill("c_key_titan") and skill_tree.has_skill("c_breaker") and skill_tree.has_skill("c_slam"), "route unlock acquires full prerequisite chain")

	var keystones: Array = skill_tree.search_nodes("Keystone")
	assert_gt(float(keystones.size()), 0.0, "search_nodes finds keystone skills")
	var arcane_nodes: Array = skill_tree.search_nodes("", "arcane")
	assert_eq(arcane_nodes.size(), skill_tree.get_branch_nodes("arcane").size(), "branch filter returns all arcane nodes")

	for nid_var in skill_tree.get_branch_nodes("combat"):
		var nid: String = String(nid_var)
		if not skill_tree.has_skill(nid):
			skill_tree.unlock_node(nid, progression)
	var mastery: Dictionary = skill_tree.get_branch_mastery_progress("combat")
	assert_true(bool(mastery.get("mastered", false)), "unlocking all combat nodes marks branch mastered")

	var summary: Dictionary = skill_tree.get_build_summary(progression)
	assert_false(String(summary.get("archetype_title", "")).is_empty(), "build summary produces archetype title")
	assert_false(String(summary.get("sequence_summary", "")).is_empty(), "build summary produces sequence summary")


func test_meditation_breakthrough_survives_sync_and_arm_active_gates_bonuses() -> void:
	var MedScript := preload("res://scripts/systems/meditation_cultivation_system.gd")
	var med: Node = track_node(MedScript.new())
	progression.sequence_rank = 9
	progression.xp = MedScript.get_required_xp_sacrifice(9) + 100
	med.start_meditation()
	med.tick_meditation(MedScript.get_required_cultivation_seconds(9) + 1.0)
	var bres: Dictionary = med.apply_breakthrough_to_progression(progression)
	assert_true(bool(bres.get("ok", false)), "meditation breakthrough succeeds")
	var hp_after_bt: float = progression.max_hp
	var sp_after_bt: float = progression.max_spirituality
	assert_gt(progression.breakthrough_hp_bonus, 0.0, "breakthrough records separate breakthrough_hp_bonus")
	assert_gt(progression.breakthrough_spirit_bonus, 0.0, "breakthrough records separate breakthrough_spirit_bonus")

	skill_tree.sync_progression_bonuses(progression, false)
	assert_approx(progression.max_hp, hp_after_bt, 0.001, "sync_progression_bonuses preserves breakthrough HP bonus")
	assert_approx(progression.max_spirituality, sp_after_bt, 0.001, "sync_progression_bonuses preserves breakthrough Spirit bonus")

	skill_tree.skill_points = 30
	skill_tree.unlock_node("a_root", progression)
	skill_tree.unlock_node("a_arm_power", progression)
	var dr_off: float = skill_tree.get_damage_reduction_bonus(false)
	var dr_on: float = skill_tree.get_damage_reduction_bonus(true)
	assert_gt(dr_on, dr_off, "arm_active=true activates Aura DR bonus")


func test_creative_free_unlock_and_path_enforce_prereqs_with_zero_sp() -> void:
	skill_tree.skill_points = 0
	assert_false(bool((skill_tree.can_unlock("c_heavy", true) as Dictionary).get("ok", false)), "creative can_unlock still enforces prerequisites")
	assert_false(bool((skill_tree.unlock_node("c_heavy", progression, true) as Dictionary).get("ok", false)), "creative unlock_node still enforces prerequisites")
	assert_true(bool((skill_tree.can_unlock("c_root", true) as Dictionary).get("ok", false)), "creative can_unlock allows root with 0 SP")
	assert_true(bool((skill_tree.unlock_node("c_root", progression, true) as Dictionary).get("ok", false)), "creative unlock_node unlocks root for free")
	assert_eq(skill_tree.skill_points, 0, "creative free unlock leaves SP at 0")

	var path_res: Dictionary = skill_tree.unlock_path_to("c_key_titan", progression, true)
	assert_true(bool(path_res.get("ok", false)), "creative unlock_path_to unlocks full route with 0 SP")
	assert_true(skill_tree.has_skill("c_key_titan"), "creative unlock_path_to acquires keystone")
	assert_eq(skill_tree.skill_points, 0, "creative unlock_path_to costs 0 SP")


func test_save_manager_round_trip_clamps_hp_and_spirit() -> void:
	var SaveMgrScript := preload("res://scripts/systems/save_manager.gd")
	var save_mgr: Node = track_node(SaveMgrScript.new())
	save_mgr.progression = progression
	save_mgr.skill_tree = skill_tree
	save_mgr.combat = combat

	progression.recompute_derived_pools()
	var pd: Dictionary = progression.to_save_dict()
	pd["hp"] = 99999.0
	pd["spirit"] = 99999.0
	save_mgr.apply_payload({"progression": pd, "skill_tree": {"points": skill_tree.skill_points, "nodes": skill_tree.unlocked_nodes.keys()}})

	assert_approx(progression.hp, progression.max_hp, 0.001, "apply_payload clamps hp to max_hp")
	assert_approx(progression.spirituality, progression.max_spirituality, 0.001, "apply_payload clamps saved 'spirit' to max_spirituality")

