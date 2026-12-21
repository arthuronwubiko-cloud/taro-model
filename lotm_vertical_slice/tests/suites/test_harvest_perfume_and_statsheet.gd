extends TarosTestSuite

## Automated verification suite for:
## 1. HarvestCraft-inspired Food & Culinary System (6 utensils, 24 meals, fatigue/regen, Well-Fed diversity)
## 2. Subtle +5% NPC-Targeted Perfume System (6 perfumes, exact 0.05 affinity / 1.05x trade yield / +5 Luck,
##    0.0 for non-matching NPCs, live VillagerTradeSystem payout boost)
## 3. Dynamic Equipment Stat Bonuses across ALL 54 catalog weapons + modular weapons + armor/attire + 8 ammo types
##    (proving exact live (+bonus) in brackets and zero hardcoded +5)
## 4. Refined "SYSTEM // INTERFACE v4.2" Character Stat Sheet UI & 8-attribute [+] allocation.


func suite_name() -> String:
	return "harvest_perfume_and_statsheet"


func _make_player_rig() -> Dictionary:
	var prog := ProgressionSystem.new()
	prog.character_name = "Taro Vanguard"
	prog.unspent_stat_points = 12
	prog.gold_pounds = 500
	track_node(prog)
	root.add_child(prog)

	var cmb := CombatAndCraftingSystem.new()
	track_node(cmb)
	root.add_child(cmb)

	var hfs := HarvestFoodAndPerfumeSystem.new()
	track_node(hfs)
	root.add_child(hfs)
	hfs.bind_systems(prog, cmb)

	var guild := GuildSystem.new()
	track_node(guild)
	root.add_child(guild)
	guild.register_member(prog.character_name)

	var player := PlayerController.new()
	player.progression = prog
	player.combat = cmb
	player.harvest_food_system = hfs
	track_node(player)
	root.add_child(player)

	return {
		"player": player,
		"progression": prog,
		"combat": cmb,
		"harvest": hfs,
		"guild": guild,
	}


func test_harvestcraft_catalog_utensils_and_food_buffs() -> void:
	var ctx: Dictionary = _make_player_rig()
	var hfs: HarvestFoodAndPerfumeSystem = ctx["harvest"] as HarvestFoodAndPerfumeSystem
	var prog: ProgressionSystem = ctx["progression"] as ProgressionSystem
	var cmb: CombatAndCraftingSystem = ctx["combat"] as CombatAndCraftingSystem

	# 6 classic kitchen utensils
	var utensils: Array[String] = hfs.get_utensil_ids()
	assert_eq(utensils.size(), 6, "HarvestCraft catalog has 6 classic kitchen utensils")
	for expected_u in ["skillet", "cooking_pot", "bakeware", "juicer", "cutting_board", "mixing_bowl"]:
		assert_contains(utensils, expected_u, "utensil %s present" % expected_u)

	# 24+ meals across 4 tiers
	var foods: Array[String] = hfs.get_food_ids()
	assert_true(foods.size() >= 24, "HarvestCraft catalog has at least 24 meals (got %d)" % foods.size())
	for tier_name in ["Snacks", "Hearty Meals", "Artisan Pastries", "Gourmet Banquets"]:
		var tier_foods: Array[Dictionary] = hfs.get_foods_by_tier(tier_name)
		assert_eq(tier_foods.size(), 6, "Tier '%s' has 6 meals" % tier_name)

	# Reduce player vitals and raise fatigue before eating
	prog.hp = 40.0
	prog.spirituality = 25.0
	prog.stamina = 30.0
	hfs.add_fatigue(60.0)
	assert_approx(hfs.get_fatigue_pct(), 60.0, 0.01, "fatigue set to 60%")

	# Eat Meal #1: Honey-Glazed Toast
	var r1: Dictionary = hfs.eat_food("honey_glazed_toast", prog, cmb)
	assert_true(bool(r1.get("ok", false)), "eat_food honey_glazed_toast succeeds")
	assert_gt(prog.hp, 40.0, "HP restored after eating")
	assert_gt(prog.spirituality, 25.0, "MP/Spirit restored after eating")
	assert_gt(prog.stamina, 30.0, "Stamina restored after eating")
	assert_lt(hfs.get_fatigue_pct(), 60.0, "Fatigue reduced after eating")
	assert_gt(float(r1.get("hp_regen_per_sec", 0.0)), 0.0, "HP regen buff granted")
	assert_gt(float(r1.get("mp_regen_per_sec", 0.0)), 0.0, "MP regen buff granted")
	assert_eq(hfs.well_fed_diversity_streak, 1, "diversity streak = 1 after first meal")

	# Tick regen and verify HP/MP rise over time
	var hp_before_tick: float = prog.hp
	var mp_before_tick: float = prog.spirituality
	hfs.tick(5.0, prog)
	assert_gt(prog.hp, hp_before_tick, "HP regen ticks upward")
	assert_gt(prog.spirituality, mp_before_tick, "MP regen ticks upward")

	# Eat varied meals #2 and #3 to increment Well-Fed Diversity streak
	var r2: Dictionary = hfs.eat_food("spiced_shepherds_pie", prog, cmb)
	assert_eq(int(r2.get("well_fed_diversity_streak", 0)), 2, "diversity streak = 2 after 2nd distinct meal")
	var r3: Dictionary = hfs.eat_food("truffle_mushroom_risotto", prog, cmb)
	assert_eq(int(r3.get("well_fed_diversity_streak", 0)), 3, "diversity streak = 3 after 3rd distinct meal")
	var food_bonuses: Dictionary = hfs.get_active_food_stat_bonuses()
	assert_gt(int(food_bonuses.get("vitality", 0)), 0, "Well-Fed diversity + gourmet meal grants VIT bonus")
	assert_contains(hfs.get_vital_state_label(), "Well-Fed", "vital state shows Well-Fed")


func test_perfumes_exact_5pct_npc_targeting_and_villager_trade_boost() -> void:
	var hfs := HarvestFoodAndPerfumeSystem.new()
	track_node(hfs)
	root.add_child(hfs)

	assert_eq(hfs.get_perfume_ids().size(), 6, "exactly 6 craftable perfumes defined")

	# Verify exact +5% (0.05) affinity, 1.05x trade yield, and +5 Luck ONLY for matched NPCs
	var cases: Array[Array] = [
		["amber_cedar_cologne", "npc_forgemaster", "Blacksmith", "npc_archivist", "Enchanter"],
		["velvet_rose_elixir", "npc_oracle", "Enchanter", "npc_forgemaster", "Blacksmith"],
		["sea_salt_bergamot", "npc_captain", "Carpenter", "npc_tariq", "Alchemist"],
		["spiced_saffron_musk", "npc_tariq", "Alchemist", "npc_orin", "Mason"],
		["brass_ozone_tincture", "npc_orin", "Mason", "npc_sylva", "Ranger"],
		["whisperwood_pine_mist", "npc_sylva", "Ranger", "npc_captain", "Carpenter"],
	]
	for c in cases:
		var pid: String = String(c[0])
		var match_npc: String = String(c[1])
		var match_role: String = String(c[2])
		var miss_npc: String = String(c[3])
		var miss_role: String = String(c[4])

		var applied: Dictionary = hfs.apply_perfume(pid, 600.0)
		assert_true(bool(applied.get("ok", false)), "apply_perfume %s succeeds" % pid)
		assert_approx(hfs.get_npc_affinity_bonus(match_npc), 0.05, 0.0001, "%s gives exact +5%% to %s" % [pid, match_npc])
		assert_approx(hfs.get_npc_affinity_bonus("", match_role), 0.05, 0.0001, "%s gives exact +5%% to role %s" % [pid, match_role])
		assert_approx(hfs.get_trade_yield_multiplier(match_npc), 1.05, 0.0001, "%s gives exact 1.05x trade yield to %s" % [pid, match_npc])
		assert_eq(hfs.get_perfume_luck_bonus(match_npc), 5, "%s gives +5 Luck for matched NPC" % pid)

		# Non-matching NPCs must receive exact 0.0 / 1.0 / 0
		assert_approx(hfs.get_npc_affinity_bonus(miss_npc, miss_role), 0.0, 0.0001, "%s gives 0.0 affinity to non-matching %s" % [pid, miss_npc])
		assert_approx(hfs.get_trade_yield_multiplier(miss_npc, miss_role), 1.0, 0.0001, "%s gives 1.0x yield to non-matching %s" % [pid, miss_npc])
		assert_eq(hfs.get_perfume_luck_bonus(miss_npc, miss_role), 0, "%s gives 0 Luck for non-matching NPC" % pid)

	# Live VillagerTradeSystem payout boost check
	var vts := VillagerTradeSystem.new()
	track_node(vts)
	root.add_child(vts)
	vts.bind_harvest_food_system(hfs)

	var pos := Vector3(10.0, 0.0, 10.0)
	vts.register_villager("npc_forgemaster", "Forgemaster Korin", pos)
	vts.register_workstation("ws_forge_perfume", "iron_forge", pos + Vector3(1.0, 0.0, 0.0), true)
	vts._add_material("Iron Ingot", 10)

	# Trade 1: Non-matching perfume (whisperwood_pine_mist) -> base payout (24 gold)
	hfs.apply_perfume("whisperwood_pine_mist", 600.0)
	var res_miss: Dictionary = vts.execute_trade("npc_forgemaster", "bs_sell_iron")
	assert_true(bool(res_miss.get("ok", false)), "sell trade succeeds with non-matching perfume")
	assert_eq(int(res_miss.get("gold_earned", 0)), 24, "non-matching perfume yields base 24 gold")
	assert_approx(float(res_miss.get("perfume_yield_multiplier", 0.0)), 1.0, 0.0001, "non-matching multiplier is 1.0")

	# Trade 2: Matching perfume (amber_cedar_cologne) -> +5% boosted payout (> 24 gold)
	hfs.apply_perfume("amber_cedar_cologne", 600.0)
	var res_hit: Dictionary = vts.execute_trade("npc_forgemaster", "bs_sell_iron")
	assert_true(bool(res_hit.get("ok", false)), "sell trade succeeds with matching perfume")
	assert_gt(int(res_hit.get("gold_earned", 0)), 24, "matching perfume boosts trade payout above 24 gold")
	assert_approx(float(res_hit.get("perfume_yield_multiplier", 0.0)), 1.05, 0.0001, "matching multiplier is 1.05")
	assert_gt(int(res_hit.get("perfume_bonus_gold", 0)), 0, "perfume_bonus_gold > 0")


func test_all_54_weapons_dynamic_stat_bonuses_and_zero_hardcoded_plus5() -> void:
	assert_eq(GameCatalog.WEAPONS.size(), 54, "GameCatalog has all 54 weapons")

	var distinct_bonus_signatures: Dictionary = {}
	for i in range(GameCatalog.WEAPONS.size()):
		var w: Dictionary = GameCatalog.WEAPONS[i]
		var wname: String = String(w["name"])
		var b_common: Dictionary = GameCatalog.get_weapon_stat_bonuses(wname, GameCatalog.LootRarity.COMMON)
		var b_mythic: Dictionary = GameCatalog.get_weapon_stat_bonuses(wname, GameCatalog.LootRarity.MYTHIC)

		var sum_common: int = 0
		var sum_mythic: int = 0
		var sig_parts: Array[String] = []
		for k in GameCatalog.CORE_STAT_KEYS:
			var vc: int = int(b_common.get(k, 0))
			var vm: int = int(b_mythic.get(k, 0))
			sum_common += vc
			sum_mythic += vm
			sig_parts.append("%s:%d" % [k, vc])
		assert_gt(float(sum_common), 0.0, "Weapon #%d (%s) grants non-zero stat bonuses" % [i, wname])
		assert_gt(float(sum_mythic), float(sum_common), "Weapon #%d (%s) Mythic bonuses > Common bonuses" % [i, wname])
		distinct_bonus_signatures[",".join(sig_parts)] = true

	# Prove bonuses are genuinely data-driven across archetypes/tiers (never a flat hardcoded +5!)
	assert_gt(float(distinct_bonus_signatures.size()), 12.0, "54 weapons produce diverse stat bonus profiles (got %d)" % distinct_bonus_signatures.size())

	# Archetype-specific checks
	var gs: Dictionary = GameCatalog.get_weapon_stat_bonuses("Greatsword", GameCatalog.LootRarity.COMMON)
	assert_gt(int(gs["strength"]), 0, "Greatsword grants +STR")
	assert_gt(int(gs["vitality"]), 0, "Greatsword grants +VIT")
	assert_gt(int(gs["endurance"]), 0, "Greatsword grants +END")

	var staff: Dictionary = GameCatalog.get_weapon_stat_bonuses("Runic Staff", GameCatalog.LootRarity.EPIC)
	assert_gt(int(staff["intelligence"]), 0, "Runic Staff grants +INT")
	assert_gt(int(staff["wisdom"]), 0, "Runic Staff grants +WIS")
	assert_gt(int(staff["luck"]), 0, "Runic Staff grants +LUCK")

	var bow: Dictionary = GameCatalog.get_weapon_stat_bonuses("Longbow", GameCatalog.LootRarity.RARE)
	assert_gt(int(bow["perception"]), 0, "Longbow grants +PER")
	assert_gt(int(bow["agility"]), 0, "Longbow grants +AGI")

	# Modular Tinkers' Smeltery weapon check
	var modular_dict := {
		"name": "Astral Electrum Greatsword",
		"blueprint": "greatsword",
		"head_material": "astral_electrum",
		"damage": 58.0,
		"rarity": GameCatalog.LootRarity.LEGENDARY,
		"elemental_bonus": 16.0,
	}
	var mod_bonuses: Dictionary = GameCatalog.get_weapon_stat_bonuses(modular_dict)
	assert_gt(int(mod_bonuses["strength"]), 0, "Modular greatsword grants +STR")
	assert_gt(int(mod_bonuses["intelligence"]), 0, "Modular elemental greatsword grants +INT")


func test_dynamic_equipment_armor_ammo_changes_brackets_and_combat_metrics() -> void:
	var ctx: Dictionary = _make_player_rig()
	var player: PlayerController = ctx["player"] as PlayerController
	var hfs: HarvestFoodAndPerfumeSystem = ctx["harvest"] as HarvestFoodAndPerfumeSystem

	# Clear starter attire so naked baseline has exact 0 bonuses
	player.progression.starter_attire = ""
	player.equip_armor_by_name("")
	player.equip_ammo("")
	player.clear_weapon_override()

	var naked_eff: Dictionary = player.get_effective_core_attributes()
	var naked_metrics: Dictionary = player.get_combat_metrics()
	assert_eq(int((naked_eff["strength"] as Dictionary)["bonus"]), 0, "unequipped STR bonus is 0 (no hardcoded +5)")
	assert_eq(int((naked_eff["intelligence"] as Dictionary)["bonus"]), 0, "unequipped INT bonus is 0")

	# 1. Equip Greatsword (Epic) -> STR/VIT/END & ATK POWER rise
	player.equip_weapon_by_name("Greatsword", GameCatalog.LootRarity.EPIC)
	var gs_eff: Dictionary = player.get_effective_core_attributes()
	var gs_metrics: Dictionary = player.get_combat_metrics()
	var gs_str_bonus: int = int((gs_eff["strength"] as Dictionary)["bonus"])
	assert_gt(gs_str_bonus, 0, "Greatsword grants live +STR bonus")
	assert_ne(gs_str_bonus, 5, "Epic Greatsword STR bonus is dynamically scaled, not hardcoded +5")
	assert_gt(int(gs_metrics["atk_power"]), int(naked_metrics["atk_power"]), "ATK POWER increases with Greatsword")

	# 2. Switch weapon to Runic Staff (Legendary) -> INT/WIS & MAGIC ATK rise, STR bonus drops back to 0
	player.equip_weapon_by_name("Runic Staff", GameCatalog.LootRarity.LEGENDARY)
	var staff_eff: Dictionary = player.get_effective_core_attributes()
	var staff_metrics: Dictionary = player.get_combat_metrics()
	assert_eq(int((staff_eff["strength"] as Dictionary)["bonus"]), 0, "Switching to Runic Staff removes Greatsword +STR")
	assert_gt(int((staff_eff["intelligence"] as Dictionary)["bonus"]), 0, "Runic Staff adds live +INT")
	assert_gt(int(staff_metrics["magic_atk"]), int(gs_metrics["magic_atk"]), "MAGIC ATK increases with Runic Staff")

	# 3. Equip Armor (Steel Knight Cuirass) -> DEFENSE, STR, VIT, END rise
	player.equip_armor_by_name("Steel Knight Cuirass", GameCatalog.LootRarity.RARE)
	var armor_metrics: Dictionary = player.get_combat_metrics()
	assert_gt(int(armor_metrics["defense"]), int(staff_metrics["defense"]), "DEFENSE increases with Steel Knight Cuirass")

	# 4. Equip Ammo across all 8 catalog ammo types
	assert_eq(GameCatalog.AMMO_CATALOG.size(), 8, "AMMO_CATALOG defines 8 equippable ammo types")
	player.equip_ammo("lucky_clover_darts")
	var ammo_eff: Dictionary = player.get_effective_core_attributes()
	var ammo_metrics: Dictionary = player.get_combat_metrics()
	assert_gt(int((ammo_eff["luck"] as Dictionary)["bonus"]), int((staff_eff["luck"] as Dictionary)["bonus"]), "Lucky Clover Darts increases +LUCK bonus")
	assert_gt(float(ammo_metrics["crit_rate"]), float(armor_metrics["crit_rate"]), "Lucky Clover Darts increases CRIT RATE")

	# 5. Apply Perfume -> +5 Luck stacks on top of gear
	var luck_before_perfume: int = int((player.get_effective_core_attributes()["luck"] as Dictionary)["bonus"])
	hfs.apply_perfume("velvet_rose_elixir", 600.0)
	var luck_after_perfume: int = int((player.get_effective_core_attributes()["luck"] as Dictionary)["bonus"])
	assert_eq(luck_after_perfume, luck_before_perfume + 5, "Active perfume adds exact +5 Luck on top of gear bonuses")


func test_system_stat_sheet_panel_sections_and_point_allocation() -> void:
	var ctx: Dictionary = _make_player_rig()
	var player: PlayerController = ctx["player"] as PlayerController
	var prog: ProgressionSystem = ctx["progression"] as ProgressionSystem
	var cmb: CombatAndCraftingSystem = ctx["combat"] as CombatAndCraftingSystem
	var hfs: HarvestFoodAndPerfumeSystem = ctx["harvest"] as HarvestFoodAndPerfumeSystem
	var guild: GuildSystem = ctx["guild"] as GuildSystem

	player.equip_weapon_by_name("Katana", GameCatalog.LootRarity.RARE)
	player.equip_armor_by_name("Whisperwoods Ranger Garb", GameCatalog.LootRarity.COMMON)
	player.equip_ammo("astral_bolts")
	hfs.apply_perfume("whisperwood_pine_mist", 600.0)
	hfs.eat_food("dawnspire_berry_tart", prog, cmb)

	var panel := SystemStatSheetPanel.new()
	track_node(panel)
	root.add_child(panel)
	panel.bind_systems(player, prog, cmb, hfs, guild)

	var text: String = panel.format_system_telemetry_text()
	assert_contains(text, "SYSTEM // INTERFACE v4.2", "header title present")
	assert_contains(text, "[ ONLINE ]", "online status pill present")
	assert_contains(text, "VITAL TELEMETRY", "VITAL TELEMETRY section present")
	assert_contains(text, "CORE ATTRIBUTES", "CORE ATTRIBUTES section present")
	assert_contains(text, "COMBAT & AFFINITY METRICS", "COMBAT & AFFINITY METRICS section present")
	assert_contains(text, "EQUIPPED SKILLS & TRAITS", "EQUIPPED SKILLS & TRAITS section present")
	assert_contains(text, "ELEMENTAL RES", "ELEMENTAL RES row present")
	assert_contains(text, "Katana", "equipped weapon shown in telemetry")
	assert_contains(text, "Whisperwoods Ranger Garb", "equipped armor shown in telemetry")
	assert_contains(text, "Astral Bolts", "equipped ammo shown in telemetry")
	assert_contains(text, "Whisperwood Pine Mist", "active perfume shown in telemetry")

	# Verify exact dynamic (+bonus) appears in formatted telemetry text
	var eff: Dictionary = player.get_effective_core_attributes()
	var expected_str_token: String = "%d (+%d)" % [int((eff["strength"] as Dictionary)["base"]), int((eff["strength"] as Dictionary)["bonus"])]
	assert_contains(text, expected_str_token, "telemetry displays exact dynamic STR base (+bonus)")

	# Interactive [+] point allocation across ALL 8 core attributes
	var initial_unspent: int = prog.unspent_stat_points
	assert_true(initial_unspent >= 8, "at least 8 unspent stat points available")
	for attr_k in GameCatalog.CORE_STAT_KEYS:
		var btn: Button = panel.get_attribute_button(attr_k)
		assert_not_null(btn, "[+] button exists for %s" % attr_k)
		var base_before: int = int((player.get_effective_core_attributes()[attr_k] as Dictionary)["base"])
		var ok: bool = panel.allocate_attribute(attr_k, 1)
		assert_true(ok, "allocate_attribute succeeds for %s" % attr_k)
		var base_after: int = int((player.get_effective_core_attributes()[attr_k] as Dictionary)["base"])
		assert_eq(base_after, base_before + 1, "base %s incremented by +1" % attr_k)
	assert_eq(prog.unspent_stat_points, initial_unspent - 8, "unspent stat points decremented by 8")


func test_catalog_recipes_for_food_perfumes_and_ammo() -> void:
	var f := FileAccess.open("res://data/jobs_and_crafting_catalog.json", FileAccess.READ)
	assert_not_null(f, "jobs_and_crafting_catalog.json opens cleanly")
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	assert_true(parsed is Dictionary, "jobs_and_crafting_catalog.json parses as valid JSON")
	var recipes: Array = (parsed as Dictionary).get("recipes", []) as Array
	var ids: Array[String] = []
	for r in recipes:
		ids.append(String((r as Dictionary).get("id", "")))
	for req_id in [
		"food_honey_glazed_toast", "food_spiced_shepherds_pie", "food_sovereign_roast_platter",
		"perfume_amber_cedar_cologne", "perfume_velvet_rose_elixir", "perfume_sea_salt_bergamot",
		"perfume_spiced_saffron_musk", "perfume_brass_ozone_tincture", "perfume_whisperwood_pine_mist",
		"ammo_iron_arrows", "ammo_astral_bolts", "ammo_shadow_piercers", "ammo_lucky_clover_darts"
	]:
		assert_contains(ids, req_id, "catalog contains recipe %s" % req_id)
