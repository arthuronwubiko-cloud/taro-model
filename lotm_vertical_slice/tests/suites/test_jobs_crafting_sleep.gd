extends TarosTestSuite

const JobCraftingScript := preload("res://scripts/systems/job_crafting_system.gd")
const CraftingPanelScript := preload("res://scripts/ui/crafting_and_shelter_panel.gd")

var jcs: Node = null


func suite_name() -> String:
	return "jobs_crafting_sleep"


func before_each() -> void:
	jcs = track_node(JobCraftingScript.new())
	jcs.ensure_catalog_loaded()


func test_six_starting_jobs_and_selection() -> void:
	var jobs: Array = jcs.get_starting_jobs()
	assert_eq(jobs.size(), 6, "defines exactly 6 starting jobs")
	var expected_ids := ["blacksmith", "mason", "alchemist", "shipwright", "tailor", "arcanist"]
	for jid in expected_ids:
		var jd: Dictionary = jcs.get_starting_job(jid)
		assert_false(jd.is_empty(), "job %s exists in catalog" % jid)
		assert_false(String(jd.get("workstation_id", "")).is_empty(), "job %s has signature workstation" % jid)
		assert_false(String(jd.get("job_house_id", "")).is_empty(), "job %s has signature job house" % jid)

	var ok: bool = jcs.select_starting_job("shipwright", true)
	assert_true(ok, "select_starting_job succeeds for valid job")
	assert_eq(String(jcs.selected_job_id), "shipwright", "selected_job_id updated")
	assert_true(jcs.get_carried_workstations().size() >= 1, "starting job grants signature workstation")
	assert_false(jcs.select_starting_job("nonexistent_job"), "rejects unknown job id")


func test_zero_level_locks_on_all_recipes() -> void:
	var recipes: Array = jcs.get_recipes("all")
	assert_true(recipes.size() >= 20, "catalog has rich multi-tier recipe list")
	for rec in recipes:
		var rd: Dictionary = rec
		assert_eq(int(rd.get("required_level", 1)), 1, "recipe %s has zero level lock (Lv 1)" % String(rd.get("id", "")))
		var cost: Dictionary = rd.get("cost", {})
		for mn in cost.keys():
			jcs._add_player_material(String(mn), int(cost[mn]))
		var check: Dictionary = jcs.can_craft(String(rd.get("id", "")), "", true)
		assert_true(bool(check.get("ok", false)), "recipe %s craftable at Lv 1 once materials exist" % String(rd.get("id", "")))


func test_ark_style_workstation_internal_storage_and_crafting() -> void:
	var st: Dictionary = jcs.place_workstation("iron_forge", Vector3(2.0, 0.0, 2.0), 0.0, "player", null, null, "", {"Iron Ingot": 4, "Hardwood": 2})
	var uid: String = String(st.get("uid", ""))
	assert_false(uid.is_empty(), "placed iron_forge has uid")

	# Craft using ONLY materials inside the workstation internal storage!
	var check: Dictionary = jcs.can_craft("taros_broadsword", uid, true)
	assert_true(bool(check.get("ok", false)), "can craft directly from station internal inventory")

	var res: Dictionary = jcs.craft_recipe("taros_broadsword", uid, false, true)
	assert_true(bool(res.get("ok", false)), "craft succeeds drawing from station storage")
	var remaining: Dictionary = jcs.get_station_inventory(uid)
	assert_eq(int(remaining.get("Iron Ingot", 0)), 0, "station iron ingots consumed first")
	assert_eq(int(remaining.get("Hardwood", 0)), 0, "station hardwood consumed first")

	# Deposit & withdraw round-trip
	jcs._add_player_material("Stone Block", 5)
	assert_true(jcs.deposit_to_station(uid, "Stone Block", 3), "deposit to station succeeds")
	assert_eq(int(jcs.get_station_inventory(uid).get("Stone Block", 0)), 3, "station holds deposited items")
	assert_true(jcs.withdraw_from_station(uid, "Stone Block", 2), "withdraw from station succeeds")
	assert_eq(int(jcs.get_station_inventory(uid).get("Stone Block", 0)), 1, "station updated after withdraw")


func test_runic_resonance_quality_tiers() -> void:
	jcs.select_starting_job("blacksmith", false)
	var st: Dictionary = jcs.place_workstation("iron_forge", Vector3.ZERO, 0.0, "player")
	var uid: String = String(st.get("uid", ""))
	var q_plain: Dictionary = jcs.preview_quality_tier("taros_broadsword", uid, false)
	var q_infused: Dictionary = jcs.preview_quality_tier("taros_broadsword", uid, true)
	assert_true(int(q_infused.get("tier", 0)) >= int(q_plain.get("tier", 0)), "infused shard raises or maintains quality tier")
	assert_true(int(q_infused.get("tier", 0)) >= 2, "matching job + station + shard reaches Masterwork or higher")


func test_lift_steal_and_place_workstation_signals() -> void:
	var placed_log: Array = []
	var lifted_log: Array = []
	jcs.workstation_placed.connect(func(s: Dictionary): placed_log.append(s))
	jcs.workstation_lifted.connect(func(s: Dictionary, stolen: bool, rep: float): lifted_log.append({"s": s, "stolen": stolen, "rep": rep}))

	var st: Dictionary = jcs.place_workstation("alchemy_alembic", Vector3(10.0, 0.0, 4.0), 0.0, "village")
	var uid: String = String(st.get("uid", ""))
	assert_eq(placed_log.size(), 1, "workstation_placed signal fired on spawn")

	var rep_before: float = float(jcs.local_reputation)
	var lift_res: Dictionary = jcs.lift_workstation(uid)
	assert_true(bool(lift_res.get("ok", false)), "lift_workstation succeeds on village station")
	assert_true(bool(lift_res.get("was_stolen", false)), "village station marked as stolen")
	assert_true(float(jcs.local_reputation) < rep_before, "stealing lowers local reputation")
	assert_eq(lifted_log.size(), 1, "workstation_lifted signal fired")
	assert_eq(jcs.get_workstations().size(), 0, "lifted station removed from world")
	assert_eq(jcs.get_carried_workstations().size(), 1, "lifted station added to carried inventory")

	var re_place: Dictionary = jcs.place_carried_workstation(0, Vector3(20.0, 0.0, 6.0))
	assert_true(bool(re_place.get("ok", false)), "re-placing carried station succeeds")
	assert_eq(placed_log.size(), 2, "workstation_placed signal fired on re-place")


func test_modular_shelter_snapping_and_ui_panel() -> void:
	var snapped: Vector3 = jcs.snap_shelter_position("shelter_foundation", Vector3(5.8, 0.0, -2.3))
	assert_eq(snapped.x, 4.0, "snaps X to 4m grid")
	assert_eq(snapped.z, -4.0, "snaps Z to 4m grid")

	jcs.owned_shelter_pieces["shelter_foundation"] = 1
	var p_res: Dictionary = jcs.place_shelter_piece("shelter_foundation", Vector3(5.8, 0.0, -2.3))
	assert_true(bool(p_res.get("ok", false)), "placed shelter foundation succeeds")

	var panel: Control = track_node(CraftingPanelScript.new())
	panel.bind_system(jcs)
	panel.open_for_station("")
	assert_true(panel.visible, "CraftingAndShelterPanel opens cleanly")
	panel.close_panel()
	assert_false(panel.visible, "CraftingAndShelterPanel closes cleanly")


func test_save_load_round_trip() -> void:
	jcs.select_starting_job("arcanist", false)
	jcs.local_reputation = -15.0
	jcs.crafting_xp = 240
	jcs.place_workstation("runic_table", Vector3(3.0, 0.0, 5.0), 0.5, "player")
	var saved: Dictionary = jcs.to_save_dict()

	var jcs2: Node = track_node(JobCraftingScript.new())
	jcs2.from_save_dict(saved)
	assert_eq(String(jcs2.selected_job_id), "arcanist", "restores selected_job_id")
	assert_eq(int(jcs2.crafting_xp), 240, "restores crafting_xp")
	assert_eq(float(jcs2.local_reputation), -15.0, "restores local_reputation")
	assert_eq(jcs2.get_workstations().size(), 1, "restores placed world workstations")


func test_all_six_profession_level_up_items_and_progression() -> void:
	var all_items: Array = jcs.get_profession_items("all")
	assert_eq(all_items.size(), 36, "defines all 36 profession level-up items (6 per profession)")
	var leveled_events: Array = []
	jcs.profession_leveled_up.connect(func(jid: String, lvl: int, _perks: Dictionary):
		leveled_events.append({"job": jid, "lvl": lvl})
	)
	for jid in ["blacksmith", "mason", "alchemist", "shipwright", "tailor", "arcanist"]:
		var pitems: Array = jcs.get_profession_items(jid)
		assert_eq(pitems.size(), 6, "profession %s has 6 level-up items" % jid)
		var res: Dictionary = jcs.grant_profession_xp(jid, 250, "test_mastery")
		assert_true(bool(res.get("leveled_up", false)), "profession %s levels up on XP gain" % jid)
		assert_eq(jcs.get_job_mastery_level(jid), 3, "profession %s reaches Lv 3 from 250 XP" % jid)
		var perks: Dictionary = jcs.get_profession_mastery_perks(jid)
		assert_eq(String(perks.get("title", "")), "Journeyman", "profession %s unlocks Journeyman title" % jid)
	assert_eq(leveled_events.size(), 6, "profession_leveled_up emitted for all 6 professions")


func test_s_plus_qol_and_upgrade_station() -> void:
	# 1. PIN lock & unlock
	var st_a: Dictionary = jcs.place_workstation("upgrade_station", Vector3.ZERO, 0.0, "player", null, null, "", {})
	var uid_a: String = String(st_a.get("uid", ""))
	assert_true(jcs.set_pin_lock(uid_a, "4821"), "sets 4-digit PIN lock")
	assert_true(jcs.is_target_locked(uid_a), "target reports locked")
	assert_false(jcs.unlock_with_pin(uid_a, "0000"), "rejects wrong PIN")
	assert_true(jcs.unlock_with_pin(uid_a, "4821"), "unlocks with correct PIN")
	assert_false(jcs.is_target_locked(uid_a), "target reports unlocked")

	# 2. Auto-doors
	jcs.owned_shelter_pieces["shelter_doorframe"] = 1
	var door_res: Dictionary = jcs.place_shelter_piece("shelter_doorframe", Vector3(8.0, 0.0, 0.0))
	assert_true(bool(door_res.get("ok", false)), "doorframe placed")
	assert_eq(jcs.update_auto_doors(Vector3(8.5, 0.0, 0.0), 3.2), 1, "door auto-opens on approach")
	assert_eq(jcs.update_auto_doors(Vector3(30.0, 0.0, 0.0), 3.2), 1, "door auto-closes on leave")

	# 3. 1-click Material Pull from player bag + nearby workstation
	jcs.place_workstation("iron_forge", Vector3(4.0, 0.0, 0.0), 0.0, "player", null, null, "", {"Iron Ingot": 4})
	jcs._find_station_ref(uid_a)["station_inventory"] = {}
	jcs._add_player_material("Hardwood", 2)
	var pull_res: Dictionary = jcs.pull_missing_materials_to_station("taros_broadsword", uid_a, 24.0)
	assert_true(bool(pull_res.get("ok", false)), "1-click pull succeeds")
	var inv_a: Dictionary = jcs.get_station_inventory(uid_a)
	assert_eq(int(inv_a.get("Iron Ingot", 0)), 4, "pulled iron from nearby station")
	assert_eq(int(inv_a.get("Hardwood", 0)), 2, "pulled hardwood from player bag")

	# 4. Deterministic Upgrade Station rarity upgrade (Lv 1+)
	jcs._add_player_material("Spirit Crystal", 2)
	var up_res: Dictionary = jcs.upgrade_item_rarity("taros_broadsword", 0, uid_a)
	assert_true(bool(up_res.get("ok", false)), "upgrade Common -> Uncommon succeeds")
	assert_eq(String(up_res.get("new_rarity_name", "")), "Uncommon", "upgraded deterministically to Uncommon")


func test_cs_ckf_utilities_and_stack_caps() -> void:
	# CS QoL+ Hatchery & Nanny workstations
	var h: Dictionary = jcs.place_workstation("creature_hatchery", Vector3(6.0, 0.0, 6.0), 0.0, "player")
	var n: Dictionary = jcs.place_workstation("creature_nanny", Vector3(10.0, 0.0, 6.0), 0.0, "player")
	assert_false(String(h.get("uid", "")).is_empty(), "creature_hatchery placed cleanly")
	assert_false(String(n.get("uid", "")).is_empty(), "creature_nanny placed cleanly")

	# CKF Remastered medieval stonework pieces
	for cid in ["ckf_battlement", "ckf_keep_wall", "ckf_arch_gate", "ckf_turret_keep", "ckf_drawbridge", "ckf_gothic_window"]:
		assert_true(jcs.recipes_by_id.has(cid), "CKF castle recipe %s exists" % cid)

	# Utilities Plus reusable Master Utility Tools
	for tid in ["master_pickaxe", "master_hatchet", "master_sickle", "master_taming_whip"]:
		assert_true(jcs.recipes_by_id.has(tid), "Utilities Plus tool %s exists" % tid)
		assert_true(bool((jcs.recipes_by_id[tid] as Dictionary).get("reusable", false)), "%s is reusable" % tid)

	# JV Resource Stack caps
	assert_eq(int(jcs.MAX_STACK), 5000, "MAX_STACK is 5000")
	assert_eq(float(jcs.MATERIAL_WEIGHT_MULT), 0.25, "MATERIAL_WEIGHT_MULT is 0.25x")
