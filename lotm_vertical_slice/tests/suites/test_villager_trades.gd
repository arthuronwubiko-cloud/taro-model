extends TarosTestSuite

## Unit tests for VillagerTradeSystem & VillagerTradePanel.
## Verifies workstation-driven professions, theft reputation penalties & reactions,
## locked professions after trade XP, 5-tier progression, stock caps & daily restock,
## reputation price modifiers, save/load, and stylized UI panel construction.


func suite_name() -> String:
	return "villager_trades"


func _make_system() -> VillagerTradeSystem:
	var sys := VillagerTradeSystem.new()
	track_node(sys)
	root.add_child(sys)
	return sys


func test_workstation_to_profession_mappings() -> void:
	var sys: VillagerTradeSystem = _make_system()
	var expected := {
		"iron_forge": "blacksmith",
		"masonry_wheel": "mason",
		"alchemy_alembic": "alchemist",
		"shipwright_bench": "shipwright",
		"weaver_loom": "tailor",
		"runic_table": "arcanist",
	}
	var idx: int = 0
	for ws_id in expected.keys():
		var pos := Vector3(float(idx) * 50.0, 0.0, 0.0)
		var nid: String = "npc_test_%d" % idx
		sys.register_villager(nid, "Villager %d" % idx, pos)
		assert_eq(String(sys.get_villager(nid)["profession"]), "unemployed", "starts unemployed before workstation")
		sys.register_workstation("ws_%s" % ws_id, String(ws_id), pos + Vector3(1.5, 0.0, 0.0), true)
		assert_eq(String(sys.get_villager(nid)["profession"]), String(expected[ws_id]), "%s maps to %s" % [ws_id, expected[ws_id]])
		idx += 1


func test_theft_drops_reputation_raises_prices_and_detaches_unlocked_npc() -> void:
	var sys: VillagerTradeSystem = _make_system()
	var progression := ProgressionSystem.new()
	progression.gold_pounds = 500
	track_node(progression)
	root.add_child(progression)
	sys.bind_systems(progression)

	var pos := Vector3(0.0, 0.0, 0.0)
	sys.register_villager("npc_smith", "Forgemaster Kaelen", pos)
	sys.register_workstation("ws_forge_1", "iron_forge", pos + Vector3(2.0, 0.0, 0.0), true)
	assert_eq(String(sys.get_villager("npc_smith")["profession"]), "blacksmith", "claims blacksmith")

	var offers_before: Array[Dictionary] = sys.get_offers_for_villager("npc_smith", false)
	var base_buy_price: int = 0
	for o in offers_before:
		if String(o["id"]) == "bs_buy_raw_iron":
			base_buy_price = int(o["effective_gold_cost"])
	assert_eq(base_buy_price, 16, "base raw iron buy price at 0 rep is 16")

	var reaction_box := {"fired": false, "text": ""}
	sys.villager_theft_reacted.connect(func(_id: String, _ws: String, txt: String) -> void:
		reaction_box["fired"] = true
		reaction_box["text"] = txt
	)

	var lift_res: Dictionary = sys.on_workstation_lifted({
		"instance_id": "ws_forge_1",
		"workstation_id": "iron_forge",
		"pos": pos + Vector3(2.0, 0.0, 0.0),
		"village_owned": true,
	})
	assert_true(bool(lift_res["ok"]), "lift handled cleanly")
	assert_true(bool(reaction_box["fired"]), "villager theft reaction fired")
	assert_true(sys.get_reputation() < 0, "reputation dropped on village workstation theft")
	assert_eq(String(sys.get_villager("npc_smith")["profession"]), "unemployed", "unlocked NPC loses profession when workstation stolen")

	# Re-place a workstation -> NPC reclaims it, but prices are elevated from negative rep
	sys.on_workstation_placed({
		"instance_id": "ws_forge_2",
		"workstation_id": "iron_forge",
		"pos": pos + Vector3(2.0, 0.0, 0.0),
		"village_owned": false,
	})
	assert_eq(String(sys.get_villager("npc_smith")["profession"]), "blacksmith", "NPC reclaims newly placed forge")
	var penalty_mult: float = sys.get_price_multiplier("npc_smith")
	assert_true(penalty_mult > 1.15, "negative rep raises price multiplier (got %.2f)" % penalty_mult)
	var offers_after: Array[Dictionary] = sys.get_offers_for_villager("npc_smith", false)
	var new_buy_price: int = 0
	for o in offers_after:
		if String(o["id"]) == "bs_buy_raw_iron":
			new_buy_price = int(o["effective_gold_cost"])
	assert_true(new_buy_price > base_buy_price, "buy price raised after theft (%d > %d)" % [new_buy_price, base_buy_price])


func test_locked_profession_survives_theft_and_pauses_restock() -> void:
	var sys: VillagerTradeSystem = _make_system()
	var progression := ProgressionSystem.new()
	progression.gold_pounds = 500
	track_node(progression)
	root.add_child(progression)
	sys.bind_systems(progression)

	var pos := Vector3(10.0, 0.0, 0.0)
	sys.register_villager("npc_alch", "Alchemist Vesper", pos)
	sys.register_workstation("ws_alch_1", "alchemy_alembic", pos + Vector3(1.5, 0.0, 0.0), true)

	# Complete a trade to lock profession
	var res: Dictionary = sys.execute_trade("npc_alch", "al_buy_herbs")
	assert_true(bool(res["ok"]), "trade succeeds")
	assert_true(bool(res["profession_locked"]), "profession locks after first trade")

	# Lift the workstation -> locked NPC keeps profession but marks needs_workstation
	sys.on_workstation_lifted({
		"instance_id": "ws_alch_1",
		"workstation_id": "alchemy_alembic",
		"pos": pos + Vector3(1.5, 0.0, 0.0),
		"village_owned": true,
	})
	assert_eq(String(sys.get_villager("npc_alch")["profession"]), "alchemist", "locked NPC keeps profession")
	assert_true(bool(sys.get_villager("npc_alch")["needs_workstation"]), "locked NPC needs replacement workstation")

	# Restock should skip NPC without workstation
	var restocked_missing: int = sys.restock_all_villagers(true)
	assert_eq(restocked_missing, 0, "cannot restock without workstation")

	# Place replacement workstation -> restock resumes
	sys.on_workstation_placed({
		"instance_id": "ws_alch_2",
		"workstation_id": "alchemy_alembic",
		"pos": pos + Vector3(1.5, 0.0, 0.0),
		"village_owned": false,
	})
	assert_true(not bool(sys.get_villager("npc_alch")["needs_workstation"]), "replacement clears needs_workstation")
	var restocked_ok: int = sys.restock_all_villagers(true)
	assert_eq(restocked_ok, 1, "restocks once workstation is restored")


func test_all_36_profession_levelup_items_and_xp_awarded() -> void:
	var sys: VillagerTradeSystem = _make_system()
	var progression := ProgressionSystem.new()
	progression.gold_pounds = 500
	track_node(progression)
	root.add_child(progression)
	sys.bind_systems(progression)

	var xp_box := {"prof": "", "xp": 0}
	sys.profession_xp_awarded.connect(func(p: String, x: int, _nid: String) -> void:
		xp_box["prof"] = p
		xp_box["xp"] = x
	)

	var total_items_found: int = 0
	for prof in VillagerTradeSystem.PROFESSION_LEVELUP_ITEMS.keys():
		var nid: String = "npc_lvl_%s" % String(prof)
		sys.register_villager(nid, String(prof).capitalize(), Vector3.ZERO, String(prof))
		var v: Dictionary = sys.get_villager(nid)
		v["tier"] = 5
		var offers: Array[Dictionary] = sys.get_offers_for_villager(nid, false)
		var expected_items: Array = sys.get_profession_levelup_items(String(prof))
		for item_id in expected_items:
			var found: bool = false
			for o in offers:
				var out_m: Dictionary = o.get("output_materials", {})
				if out_m.has(String(item_id)):
					found = true
					break
			assert_true(found, "profession %s stocks level-up item %s" % [String(prof), String(item_id)])
			if found:
				total_items_found += 1
	assert_eq(total_items_found, 36, "all 36 profession level-up items stocked across 6 professions")

	var tr: Dictionary = sys.execute_trade("npc_lvl_blacksmith", "bs_buy_raw_iron")
	assert_true(bool(tr["ok"]), "trade succeeds")
	assert_eq(String(xp_box["prof"]), "blacksmith", "profession_xp_awarded emits blacksmith")
	assert_true(int(xp_box["xp"]) > 0, "profession_xp_awarded grants positive XP")


func test_five_tier_xp_progression_and_mystic_fruit_signal() -> void:
	var sys: VillagerTradeSystem = _make_system()
	assert_eq(int(sys.get_tier_info(0)["tier"]), 1, "0 XP -> Tier 1 Novice")
	assert_eq(int(sys.get_tier_info(10)["tier"]), 2, "10 XP -> Tier 2 Apprentice")
	assert_eq(int(sys.get_tier_info(70)["tier"]), 3, "70 XP -> Tier 3 Journeyman")
	assert_eq(int(sys.get_tier_info(150)["tier"]), 4, "150 XP -> Tier 4 Expert")
	assert_eq(int(sys.get_tier_info(250)["tier"]), 5, "250 XP -> Tier 5 Master")

	var progression := ProgressionSystem.new()
	progression.gold_pounds = 1000
	track_node(progression)
	root.add_child(progression)
	var combat := CombatAndCraftingSystem.new()
	track_node(combat)
	root.add_child(combat)
	combat.add_material("Spirit Crystal", 5)
	sys.bind_systems(progression, combat)

	sys.register_villager("npc_alch_m", "Alchemist Vesper", Vector3.ZERO, "alchemist")
	sys.register_workstation("ws_alch_m", "alchemy_alembic", Vector3(1, 0, 0), true)

	# Level up villager to Master via trades
	var v: Dictionary = sys.get_villager("npc_alch_m")
	v["trade_xp"] = 250
	v["tier"] = 5
	v["profession_locked"] = true

	var fruit_box := {"fruit": ""}
	sys.fruit_purchased.connect(func(fid: String, _nid: String) -> void: fruit_box["fruit"] = fid)
	var res: Dictionary = sys.execute_trade("npc_alch_m", "al_buy_mystic_fruit")
	assert_true(bool(res["ok"]), "master tier Mystic Fruit trade succeeds")
	assert_eq(String(fruit_box["fruit"]), "ember_fruit", "fruit_purchased signal emitted")


func test_stock_cap_and_daily_restock_and_reputation_discount() -> void:
	var sys: VillagerTradeSystem = _make_system()
	var progression := ProgressionSystem.new()
	progression.gold_pounds = 500
	track_node(progression)
	root.add_child(progression)
	sys.bind_systems(progression)

	sys.register_villager("npc_mason", "Mason Taro", Vector3.ZERO, "mason")
	sys.register_workstation("ws_mason", "masonry_wheel", Vector3(1, 0, 0), true)
	sys.adjust_reputation("npc_mason", 50, "Hero of the Village")
	var disc_mult: float = sys.get_price_multiplier("npc_mason")
	assert_true(disc_mult < 0.85, "positive rep gives discount (got %.2f)" % disc_mult)

	# Exhaust stock of ms_buy_stone (max_stock = 10)
	for i in range(10):
		var r: Dictionary = sys.execute_trade("npc_mason", "ms_buy_stone")
		assert_true(bool(r["ok"]), "trade %d ok" % i)
	var oos: Dictionary = sys.execute_trade("npc_mason", "ms_buy_stone")
	assert_true(not bool(oos["ok"]), "trade blocked when out of stock")

	# New day restocks
	var restocked: int = sys.on_day_changed(1)
	assert_eq(restocked, 1, "day change restocks mason")
	var after_r: Dictionary = sys.execute_trade("npc_mason", "ms_buy_stone")
	assert_true(bool(after_r["ok"]), "trade succeeds again after daily restock")


func test_save_load_and_trade_panel_ui() -> void:
	var sys: VillagerTradeSystem = _make_system()
	sys.register_villager("npc_sw", "Captain Thorne", Vector3(0, 0, 0), "shipwright")
	sys.register_workstation("ws_sw", "shipwright_bench", Vector3(1, 0, 0), true)
	var tr: Dictionary = sys.execute_trade("npc_sw", "sw_buy_wood")
	assert_true(bool(tr["ok"]), "shipwright trade succeeds")
	var saved: Dictionary = sys.to_save_dict()

	var sys2: VillagerTradeSystem = _make_system()
	sys2.register_villager("npc_sw", "Captain Thorne", Vector3(0, 0, 0), "shipwright")
	sys2.from_save_dict(saved)
	assert_eq(int(sys2.get_villager("npc_sw")["trade_xp"]), int(tr["trade_xp"]), "trade XP persisted")
	assert_true(bool(sys2.get_villager("npc_sw")["profession_locked"]), "profession lock persisted")

	var panel := VillagerTradePanel.new()
	track_node(panel)
	root.add_child(panel)
	panel.bind_trade_system(sys2)
	panel.open_for_villager("npc_sw")
	assert_true(panel.visible, "trade panel becomes visible")
	panel.close_panel()
	assert_true(not panel.visible, "trade panel closes cleanly")
