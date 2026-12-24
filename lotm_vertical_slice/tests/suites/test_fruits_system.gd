extends TarosTestSuite

const FruitScript := preload("res://scripts/systems/fruit_power_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")

var fruits: Node = null
var progression: Node = null


func suite_name() -> String:
	return "fruits_system"


func before_each() -> void:
	fruits = track_node(FruitScript.new())
	fruits.load_catalog()
	progression = track_node(ProgressionScript.new())
	progression.recompute_derived_pools()


func test_catalog_categories_and_rarities() -> void:
	var ids: Array[String] = fruits.get_all_fruit_ids()
	assert_true(ids.size() >= 9, "catalog contains at least 9 original Mystic Fruits")

	var seen_cats: Dictionary = {}
	var seen_rarities: Dictionary = {}
	for fid: String in ids:
		var fdata: Dictionary = fruits.get_fruit_data(fid)
		var cat: String = String(fdata.get("category", ""))
		var rar: String = String(fdata.get("rarity", ""))
		seen_cats[cat] = true
		seen_rarities[rar] = true
		var skills: Array = fdata.get("skills", []) as Array
		assert_true(skills.size() >= 3, "fruit %s defines at least 3 moveset skills" % fid)

	assert_true(seen_cats.has("elemental"), "catalog includes elemental category")
	assert_true(seen_cats.has("beast_form"), "catalog includes beast_form category")
	assert_true(seen_cats.has("arcane"), "catalog includes arcane category")
	for req_r: String in ["common", "rare", "epic", "legendary", "mythical"]:
		assert_true(seen_rarities.has(req_r), "catalog includes rarity %s" % req_r)


func test_eat_replace_and_reset_fruit() -> void:
	assert_false(fruits.has_active_fruit(), "player starts without an active fruit")
	assert_false(bool((fruits.eat_fruit("ember_seed") as Dictionary).get("ok", false)), "cannot eat unowned fruit")

	assert_true(fruits.add_fruit_to_inventory("ember_seed", 1), "add ember_seed to inventory")
	assert_eq(fruits.get_fruit_count("ember_seed"), 1, "inventory count incremented")

	var eat_res: Dictionary = fruits.eat_fruit("ember_seed")
	assert_true(bool(eat_res.get("ok", false)), "eating owned fruit succeeds")
	assert_true(fruits.has_active_fruit(), "active fruit is now set")
	assert_eq(fruits.active_fruit_id, "ember_seed", "active_fruit_id matches eaten fruit")
	assert_eq(fruits.get_fruit_count("ember_seed"), 0, "consuming removes fruit from inventory")

	assert_true(fruits.add_fruit_to_inventory("force_apple", 1), "add second fruit")
	var warn_res: Dictionary = fruits.eat_fruit("force_apple", false)
	assert_false(bool(warn_res.get("ok", false)), "replacing without confirm returns warning")
	assert_true(bool(warn_res.get("needs_confirm", false)), "needs_confirm flag set")

	var rep_res: Dictionary = fruits.eat_fruit("force_apple", true)
	assert_true(bool(rep_res.get("ok", false)), "replacing with confirm succeeds")
	assert_eq(fruits.active_fruit_id, "force_apple", "active fruit switched to force_apple")

	var rst_res: Dictionary = fruits.reset_active_fruit()
	assert_true(bool(rst_res.get("ok", false)), "reset succeeds")
	assert_false(fruits.has_active_fruit(), "reset clears active fruit")


func test_mastery_unlocks_and_ascension_scaling() -> void:
	fruits.add_fruit_to_inventory("ember_seed", 1)
	fruits.eat_fruit("ember_seed")

	assert_true(fruits.is_skill_unlocked(0), "skill 0 unlocked at mastery Lv.1")
	assert_false(fruits.is_skill_unlocked(1), "skill 1 locked before Lv.5")
	assert_false(fruits.is_skill_unlocked(2), "skill 2 locked before Lv.12")

	var dmg_lv1: float = fruits.get_scaled_skill_damage(0, progression)
	var cd_tier0: float = fruits.get_scaled_skill_cooldown(0)

	# Grant enough XP to pass Lv.12 (sum of 1..11 thresholds)
	var needed_total: int = 0
	for lv: int in range(1, 13):
		needed_total += fruits.get_xp_for_next_level(lv)
	var xp_res: Dictionary = fruits.gain_mastery_xp(needed_total)
	assert_true(bool(xp_res.get("leveled_up", false)), "gaining XP levels up mastery")
	assert_true(fruits.active_fruit_level >= 12, "mastery reached Lv.12+")
	assert_true(fruits.is_skill_unlocked(1), "skill 1 unlocked at Lv.5")
	assert_true(fruits.is_skill_unlocked(2), "skill 2 unlocked at Lv.12")

	var dmg_lv12: float = fruits.get_scaled_skill_damage(0, progression)
	assert_true(dmg_lv12 > dmg_lv1, "mastery level increases skill damage")

	progression.gold_pounds = 500
	assert_true(fruits.can_ascend(progression), "eligible to ascend at Lv.12 with gold")
	var asc_res: Dictionary = fruits.ascend_active_fruit(progression)
	assert_true(bool(asc_res.get("ok", false)), "ascension succeeds")
	assert_eq(fruits.ascension_tier, 1, "ascension tier incremented")
	assert_true(fruits.get_scaled_skill_damage(0, progression) > dmg_lv12, "ascension boosts damage")
	assert_true(fruits.get_scaled_skill_cooldown(0) < cd_tier0, "ascension reduces cooldown")


func test_convert_unused_fruit_to_xp() -> void:
	fruits.add_fruit_to_inventory("ember_seed", 1)
	fruits.add_fruit_to_inventory("mist_pear", 1)
	fruits.eat_fruit("ember_seed")

	var conv_res: Dictionary = fruits.convert_fruit_to_xp("mist_pear")
	assert_true(bool(conv_res.get("ok", false)), "converting spare fruit succeeds")
	assert_eq(int(conv_res.get("xp_gained", 0)), 2400, "rare fruit grants 2400 XP")
	assert_true(fruits.active_fruit_level > 1, "converted XP levels up active fruit")
	assert_eq(fruits.get_fruit_count("mist_pear"), 0, "converted fruit consumed from inventory")


func test_elemental_evade_and_armament_aura_bypass() -> void:
	fruits.add_fruit_to_inventory("gale_lime", 1)
	fruits.eat_fruit("gale_lime")

	assert_true(fruits.try_elemental_evade(false, 0.1), "elemental fruit evades normal attack on low roll")
	# Reset cooldown to test Armament Aura bypass deterministically
	fruits.elemental_evade_cooldown = 0.0
	assert_false(fruits.try_elemental_evade(true, 0.01), "Armament Aura bypasses elemental phase evasion")


func test_beast_form_transformation_and_cast() -> void:
	fruits.add_fruit_to_inventory("fang_fig", 1)
	fruits.eat_fruit("fang_fig")
	fruits.gain_mastery_xp(2000) # unlock Lupine Form (Lv.5)
	assert_true(fruits.is_skill_unlocked(1), "Lupine Form unlocked")

	var cast_res: Dictionary = fruits.cast_fruit_skill(1, null, null, progression)
	assert_true(bool(cast_res.get("ok", false)), "casting Lupine Form succeeds")
	assert_true(fruits.is_form_active(), "beast transformation becomes active")
	assert_true(fruits.get_form_speed_mult() > 1.0, "beast form boosts speed")
	assert_true(fruits.get_form_damage_mult() > 1.0, "beast form boosts damage")
	assert_true(fruits.get_form_regen_per_sec() > 0.0, "beast form grants regen")


func test_sea_water_weakness_and_exemptions() -> void:
	# Without a fruit, deep sea water never weakens the player
	assert_false(fruits.evaluate_sea_weakness(-4.0, -6.0, -2.2, false, false), "no fruit means no sea weakness")

	fruits.add_fruit_to_inventory("magma_crown", 1)
	fruits.eat_fruit("magma_crown")

	# Rain on dry land is exempt
	assert_false(fruits.evaluate_sea_weakness(1.0, 0.0, -2.2, false, true), "rain does not trigger sea weakness")
	# Shallow beach wading is exempt
	assert_false(fruits.evaluate_sea_weakness(-2.4, -2.6, -2.2, false, false), "shallow wading does not trigger sea weakness")
	# Riding a boat over deep ocean is exempt
	assert_false(fruits.evaluate_sea_weakness(-3.5, -8.0, -2.2, true, false), "riding a boat protects fruit user")

	# Deep submersion without a boat triggers sea weakness
	var hp_before: float = progression.hp
	var wk: Dictionary = fruits.update_water_weakness(1.0, -3.5, -8.0, -2.2, false, false, progression)
	assert_true(bool(wk.get("weakened", false)), "deep ocean triggers sea weakness for fruit user")
	assert_true(fruits.sea_weakness_active, "sea_weakness_active flag is true")
	assert_approx(float(wk.get("speed_mult", 1.0)), 0.42, 0.001, "sea weakness slows movement to 0.42x")
	assert_true(progression.hp < hp_before, "sea weakness drains HP over time")

	# Fruit skills locked while sea-weakened
	var cast_wk: Dictionary = fruits.cast_fruit_skill(0, null, null, progression)
	assert_false(bool(cast_wk.get("ok", false)), "fruit skills locked while sea-weakened")

	# Resetting fruit immediately clears sea weakness
	fruits.reset_active_fruit()
	assert_false(fruits.sea_weakness_active, "resetting fruit lifts sea weakness immediately")


func test_world_pickups_and_save_roundtrip() -> void:
	var holder: Node3D = track_node(Node3D.new()) as Node3D
	root.add_child(holder)
	var spawned: Array[Node3D] = fruits.spawn_world_fruit_pickups(holder, null)
	assert_true(spawned.size() >= 5, "spawns at least 5 world Mystic Fruit pickups")
	var first_pickup: Node3D = spawned[0]
	assert_true(first_pickup.is_in_group("mystic_fruit_pickups"), "pickup belongs to mystic_fruit_pickups group")

	var col_res: Dictionary = fruits.collect_pickup(first_pickup, true)
	assert_true(bool(col_res.get("ok", false)), "collecting pickup succeeds")
	assert_true(bool(col_res.get("auto_ate", false)), "first pickup auto-eats into empty active slot")
	assert_true(fruits.has_active_fruit(), "player now has an active fruit")

	fruits.gain_mastery_xp(500)
	var snap: Dictionary = fruits.to_save_dict()
	var copy_sys: Node = track_node(FruitScript.new())
	copy_sys.load_catalog()
	copy_sys.from_save_dict(snap)
	assert_eq(copy_sys.active_fruit_id, fruits.active_fruit_id, "save roundtrip preserves active fruit")
	assert_eq(copy_sys.active_fruit_level, fruits.active_fruit_level, "save roundtrip preserves mastery level")
	assert_eq(copy_sys.active_fruit_xp, fruits.active_fruit_xp, "save roundtrip preserves mastery XP")

	var summary: Dictionary = copy_sys.get_hud_summary()
	assert_true(bool(summary.get("active", false)), "HUD summary reports active fruit")
	assert_eq((summary.get("skills", []) as Array).size(), 3, "HUD summary includes 3 skills")
