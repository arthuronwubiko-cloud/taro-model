extends TarosTestSuite

## Comprehensive automated tests for:
##   1. Multi-Fluid Dynamics Expansion in WaterFlowSystem (6 fluids, per-fluid spread,
##      temperatures, bucket API, rising steam, obsidian/cobblestone/basalt/packed_ice reactions).
##   2. ModularSmelteryForgingSystem (fuel temps up to 1450C, 2x ore melting, 4 molten alloys,
##      Alchemist +25% alloy yield, reusable gold part casts, 9 modular weapon/tool blueprints,
##      8 material traits, 3-5 modifier slots, and ALL 6 Job Mastery tier-roll bonuses).
##   3. Catalog recipes & save/load serialization round-trips.


func suite_name() -> String:
	return "tinkers_smeltery_and_fluids"


func _make_fluid_sys() -> WaterFlowSystem:
	var wfs := WaterFlowSystem.new()
	wfs.auto_simulate = false
	track_child(wfs)
	return wfs


func _make_smeltery(wfs: WaterFlowSystem = null) -> ModularSmelteryForgingSystem:
	var sys := ModularSmelteryForgingSystem.new()
	if wfs != null:
		sys.set_water_flow_system(wfs)
	track_child(sys)
	return sys


func _avg_tier_for(sys: ModularSmelteryForgingSystem, weapon_type: String, parts: Dictionary, job_id: String, job_level: int, trials: int = 40) -> float:
	var total: int = 0
	for i in range(trials):
		var w: Dictionary = sys.assemble_weapon(weapon_type, parts, job_id, job_level, 1000 + i)
		total += int(w["tier"])
	return float(total) / float(trials)


# ---------------------------------------------------------------------------
# 1. Multi-Fluid Dynamics: 6 Fluids, Spread Radii, Temperatures, Buckets & Steam
# ---------------------------------------------------------------------------

func test_six_fluids_spread_temperatures_buckets_and_rising_steam() -> void:
	var wfs := _make_fluid_sys()

	# Verify all 6 fluid types exist in FLUID_TYPES
	for ft in ["water", "lava", "molten_metal", "cryo_coolant", "taros_oil", "steam"]:
		assert_true(WaterFlowSystem.FLUID_TYPES.has(ft), "FLUID_TYPES contains " + ft)

	# 1. Lava spreads exactly 3 cells and does NOT infinitely regenerate
	wfs.place_fluid_source(Vector3i(0, 0, 0), "lava")
	wfs.step_flow_until_stable(12)
	assert_eq(wfs.get_fluid_type(Vector3i(0, 0, 0)), "lava", "Lava origin type")
	assert_gt(wfs.get_water_level(Vector3i(3, 0, 0)), 0, "Lava reaches distance 3")
	assert_eq(wfs.get_water_level(Vector3i(4, 0, 0)), 0, "Lava stops cleanly at distance 4")
	assert_approx(wfs.get_fluid_temperature_at(wfs.cell_to_world_center(Vector3i(0, 0, 0))), 1050.0, 0.1, "Lava temp is 1050C")

	# Lava 2x2 corners must NOT infinitely promote
	wfs.clear_all_water()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "lava")
	wfs.place_fluid_source(Vector3i(1, 0, 1), "lava")
	wfs.step_flow()
	assert_false(wfs.is_fluid_source(Vector3i(1, 0, 0), "lava"), "Lava never infinitely regenerates")

	# 2. Molten metal carries subtype & spreads 3 cells at 1200C
	wfs.clear_all_water()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "molten_metal", "obsidian_steel")
	wfs.step_flow_until_stable(10)
	assert_eq(wfs.get_fluid_type(Vector3i(2, 0, 0)), "molten_metal", "Molten metal spreads")
	assert_eq(wfs.get_fluid_subtype(Vector3i(2, 0, 0)), "obsidian_steel", "Molten metal preserves alloy subtype")
	assert_eq(wfs.get_water_level(Vector3i(4, 0, 0)), 0, "Molten metal stops at distance 4")
	assert_approx(wfs.get_fluid_temperature_at(wfs.cell_to_world_center(Vector3i(0, 0, 0))), 1200.0, 0.1, "Molten metal temp is 1200C")

	# 3. Cryo coolant spreads 5 cells at -35C
	wfs.clear_all_water()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "cryo_coolant")
	wfs.step_flow_until_stable(14)
	assert_gt(wfs.get_water_level(Vector3i(5, 0, 0)), 0, "Cryo coolant reaches distance 5")
	assert_eq(wfs.get_water_level(Vector3i(6, 0, 0)), 0, "Cryo coolant stops at distance 6")
	assert_approx(wfs.get_fluid_temperature_at(wfs.cell_to_world_center(Vector3i(0, 0, 0))), -35.0, 0.1, "Cryo coolant temp is -35C")

	# 4. Taros oil spreads 4 cells at 24C and can be scooped with take_fluid_bucket()
	wfs.clear_all_water()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "taros_oil")
	wfs.step_flow_until_stable(12)
	assert_gt(wfs.get_water_level(Vector3i(4, 0, 0)), 0, "Taros oil reaches distance 4")
	assert_eq(wfs.get_water_level(Vector3i(5, 0, 0)), 0, "Taros oil stops at distance 5")
	assert_approx(wfs.get_fluid_temperature_at(wfs.cell_to_world_center(Vector3i(0, 0, 0))), 24.0, 0.1, "Taros oil temp is 24C")
	var bucket: Dictionary = wfs.take_fluid_bucket(Vector3i(0, 0, 0))
	assert_true(bool(bucket["taken"]), "take_fluid_bucket scoops taros_oil source")
	assert_eq(String(bucket["fluid_type"]), "taros_oil", "take_fluid_bucket returns taros_oil fluid_type")

	# 5. Steam rises upward (dy = +1) at 130C
	wfs.clear_all_water()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "steam")
	wfs.step_flow()
	assert_eq(wfs.get_fluid_type(Vector3i(0, 1, 0)), "steam", "Steam rises upward to dy = +1")
	wfs.step_flow()
	assert_eq(wfs.get_fluid_type(Vector3i(0, 2, 0)), "steam", "Steam continues rising upward to dy = +2")
	assert_approx(wfs.get_fluid_temperature_at(wfs.cell_to_world_center(Vector3i(0, 1, 0))), 130.0, 0.1, "Steam temp is 130C")


# ---------------------------------------------------------------------------
# 2. Fluid-to-Fluid Interactions: Obsidian, Cobblestone/Basalt + Steam, Packed Ice
# ---------------------------------------------------------------------------

func test_fluid_to_fluid_reactions_obsidian_cobblestone_steam_and_packed_ice() -> void:
	var wfs := _make_fluid_sys()

	# A. Water meeting Lava SOURCE (level == 8) -> obsidian + steam above
	wfs.place_fluid_source(Vector3i(0, 0, 0), "water")
	wfs.place_fluid_source(Vector3i(1, 0, 0), "lava")
	wfs.step_flow()
	assert_eq(wfs.get_solid_reaction(Vector3i(1, 0, 0)), "obsidian", "Water + lava source creates obsidian")
	assert_eq(String(wfs.solid_reaction_blocks.get(Vector3i(1, 0, 0), "")), "obsidian", "solid_reaction_blocks records obsidian")
	assert_true(wfs.is_solid(Vector3i(1, 0, 0)), "Obsidian cell becomes solid")
	assert_eq(wfs.get_fluid_type(Vector3i(1, 1, 0)), "steam", "Lava+water reaction emits steam above")

	# B. Water meeting flowing Lava (level < 8) -> cobblestone + steam above
	wfs.clear_all_water()
	wfs.clear_solid(Vector3i(1, 0, 0))
	wfs.place_fluid_source(Vector3i(0, 0, 0), "water")
	wfs.set_fluid_cell(Vector3i(1, 0, 0), 6, "lava", false)
	wfs.step_flow()
	assert_eq(wfs.get_solid_reaction(Vector3i(1, 0, 0)), "cobblestone", "Water + flowing lava creates cobblestone")
	assert_eq(wfs.get_fluid_type(Vector3i(1, 1, 0)), "steam", "Flowing lava+water reaction emits steam above")

	# C. Water meeting falling Lava -> basalt + steam above
	wfs.clear_all_water()
	wfs.clear_solid(Vector3i(1, 0, 0))
	wfs.place_fluid_source(Vector3i(0, 0, 0), "water")
	wfs.set_fluid_cell(Vector3i(1, 0, 0), 8, "lava", true)
	wfs.step_flow()
	assert_eq(wfs.get_solid_reaction(Vector3i(1, 0, 0)), "basalt", "Water + falling lava creates basalt")

	# D. Water meeting Cryo Coolant -> packed_ice
	wfs.clear_all_water()
	wfs.clear_solid(Vector3i(1, 0, 0))
	wfs.place_fluid_source(Vector3i(0, 0, 0), "water")
	wfs.place_fluid_source(Vector3i(1, 0, 0), "cryo_coolant")
	wfs.step_flow()
	assert_eq(wfs.get_solid_reaction(Vector3i(0, 0, 0)), "packed_ice", "Water + cryo_coolant freezes into packed_ice")
	assert_true(wfs.is_solid(Vector3i(0, 0, 0)), "Packed ice cell becomes solid")


# ---------------------------------------------------------------------------
# 3. Multi-Block Molten Smeltery: 2x Ore Yield & All 4 Live Alloy Recipes
# ---------------------------------------------------------------------------

func test_smeltery_fuels_2x_ore_yield_and_four_alloys() -> void:
	var wfs := _make_fluid_sys()
	var sys := _make_smeltery(wfs)

	# Without fuel, melting fails due to insufficient heat
	var cold_res: Dictionary = sys.melt_item("iron", "ore", 1)
	assert_false(bool(cold_res["ok"]), "Unfueled smeltery cannot melt iron")

	# Fuel with coal (1150C), lava (1350C), taros_oil (1450C)
	sys.add_fuel("coal", 1.0)
	assert_approx(sys.get_smeltery_temp_c(), 1150.0, 0.1, "Coal heats smeltery to 1150C")
	sys.add_fuel("lava", 1.0)
	assert_approx(sys.get_smeltery_temp_c(), 1350.0, 0.1, "Lava heats smeltery to 1350C")
	sys.add_fuel("taros_oil", 2.0)
	assert_approx(sys.get_smeltery_temp_c(), 1450.0, 0.1, "Taros oil heats smeltery to 1450C")

	# Classic 2x ore yield: 1 ore = 288 mB, 1 ingot = 144 mB
	var ore_res: Dictionary = sys.melt_item("iron", "ore", 1)
	var ingot_res: Dictionary = sys.melt_item("iron", "ingot", 1)
	assert_true(bool(ore_res["ok"]), "Iron ore melts cleanly")
	assert_eq(int(ore_res["added_mb"]), 288, "1 raw ore melts to 288 mB (2x yield)")
	assert_eq(int(ingot_res["added_mb"]), 144, "1 ingot melts to 144 mB")
	assert_eq(sys.get_molten_mb("iron"), 432, "Total iron tank is 432 mB")

	# Alloy 1: copper (3) + tin (1) -> arcane_bronze
	sys.clear_smeltery()
	sys.add_fuel("taros_oil", 3.0)
	sys.melt_item("copper", "ingot", 3) # 432 mB
	sys.melt_item("tin", "ingot", 1)    # 144 mB
	var mix1: Dictionary = sys.mix_alloys()
	assert_true(bool(mix1["ok"]), "Copper + Tin mixes into arcane_bronze")
	assert_eq(sys.get_molten_mb("arcane_bronze"), 576, "3 copper + 1 tin = 576 mB arcane_bronze")

	# Alloy 2: iron (2) + obsidian (1) -> obsidian_steel
	sys.melt_item("iron", "ingot", 2)     # 288 mB
	sys.melt_item("obsidian", "ingot", 1) # 144 mB
	var mix2: Dictionary = sys.mix_alloys()
	assert_true(bool(mix2["ok"]), "Iron + Obsidian mixes into obsidian_steel")
	assert_eq(sys.get_molten_mb("obsidian_steel"), 432, "2 iron + 1 obsidian = 432 mB obsidian_steel")

	# Alloy 3: gold (1) + silver (1) + astral_steel (1) -> astral_electrum
	sys.melt_item("gold", "ingot", 1)
	sys.melt_item("silver", "ingot", 1)
	sys.melt_item("astral_steel", "ingot", 1)
	var mix3: Dictionary = sys.mix_alloys()
	assert_true(bool(mix3["ok"]), "Gold + Silver + Astral Steel mixes into astral_electrum")
	assert_eq(sys.get_molten_mb("astral_electrum"), 432, "1+1+1 = 432 mB astral_electrum")

	# Alloy 4: obsidian_steel (2) + dragonbone (1) + soul_amber (1) -> sovereign_taros_alloy
	sys.melt_item("dragonbone", "ingot", 1) # 144 mB
	sys.melt_item("soul_amber", "ingot", 1) # 144 mB
	var mix4: Dictionary = sys.mix_alloys()
	assert_true(bool(mix4["ok"]), "Obsidian Steel + Dragonbone + Soul Amber mixes into sovereign_taros_alloy")
	assert_eq(sys.get_molten_mb("sovereign_taros_alloy"), 576, "2+1+1 = 576 mB sovereign_taros_alloy")

	# Alchemist +25% bonus alloy yield!
	sys.clear_smeltery()
	sys.add_fuel("taros_oil", 2.0)
	sys.melt_item("copper", "ingot", 3) # 432 mB
	sys.melt_item("tin", "ingot", 1)    # 144 mB
	var alch_mix: Dictionary = sys.mix_alloys("alchemist")
	assert_approx(float(alch_mix["yield_multiplier"]), 1.25, 0.001, "Alchemist gets 1.25x (+25%) alloy yield")
	assert_eq(sys.get_molten_mb("arcane_bronze"), 720, "Alchemist produces 720 mB instead of 576 mB")

	# Drain molten metal from smeltery into WaterFlowSystem
	assert_true(sys.drain_molten_to_world("arcane_bronze", Vector3i(2, 0, 2)), "Drain molten alloy into world grid")
	assert_eq(wfs.get_fluid_type(Vector3i(2, 0, 2)), "molten_metal", "World cell holds molten_metal")
	assert_eq(wfs.get_fluid_subtype(Vector3i(2, 0, 2)), "arcane_bronze", "World cell carries arcane_bronze subtype")


# ---------------------------------------------------------------------------
# 4. Modular Casting, 9 Blueprints, Traits & Upgrade Modifier Slots
# ---------------------------------------------------------------------------

func test_modular_casting_assembly_traits_and_modifiers() -> void:
	var sys := _make_smeltery()
	sys.add_fuel("taros_oil", 4.0)
	sys.melt_item("obsidian_steel", "ore", 2)   # 576 mB
	sys.melt_item("astral_electrum", "ore", 2)  # 576 mB
	sys.melt_item("dragonbone", "ore", 2)       # 576 mB

	var blade: Dictionary = sys.cast_part("sword_blade", "obsidian_steel", true)
	var guard: Dictionary = sys.cast_part("crossguard", "astral_electrum", true)
	var handle: Dictionary = sys.cast_part("grip_handle", "dragonbone", true)
	assert_true(bool(blade["ok"]), "Cast obsidian_steel sword_blade from smeltery tank")
	assert_true(bool(blade["cast_reused"]), "Gold part cast is reusable")
	assert_eq(sys.get_molten_mb("obsidian_steel"), 576 - 288, "Casting deducted 288 mB from tank")

	var sword: Dictionary = sys.assemble_weapon("sword", {
		"head": blade,
		"connector": guard,
		"handle": handle,
	}, "blacksmith", 6, 42)
	assert_true(bool(sword["ok"]), "Assembled modular sword")
	assert_gt(float(sword["damage"]), 30.0, "High-tier alloy sword has strong damage")
	assert_gt(int(sword["durability"]), 800, "Obsidian Steel + Dragonbone handle yields high durability")
	var traits: Array = sword["traits"] as Array
	assert_true(traits.has("Shatterproof"), "Inherited Shatterproof from obsidian_steel")
	assert_true(traits.has("Astral Leech"), "Inherited Astral Leech from astral_electrum")
	assert_true(traits.has("Searing"), "Inherited Searing from dragonbone")

	# Apply all 5 modifier types across test weapons & verify slot cap enforcement
	var dmg_before: float = float(sword["damage"])
	var spd_before: float = float(sword["attack_speed"])
	var dur_before: int = int(sword["durability"])
	assert_true(bool(sys.apply_modifier(sword, "quartz_edge")["ok"]), "Apply quartz_edge")
	assert_true(bool(sys.apply_modifier(sword, "haste_dust")["ok"]), "Apply haste_dust")
	assert_true(bool(sys.apply_modifier(sword, "obsidian_plate")["ok"]), "Apply obsidian_plate")
	assert_approx(float(sword["damage"]) - dmg_before, 8.0, 0.05, "quartz_edge adds +8 damage")
	assert_approx(float(sword["attack_speed"]) - spd_before, 0.18, 0.02, "haste_dust adds +0.18 attack_speed")
	assert_eq(int(sword["durability"]) - dur_before, 220, "obsidian_plate adds +220 durability")

	# Fill remaining slots (up to max_modifier_slots) then confirm next modifier is rejected
	while (sword["modifiers"] as Array).size() < int(sword["max_modifier_slots"]):
		assert_true(bool(sys.apply_modifier(sword, "fortune_amber")["ok"]), "Fill remaining modifier slot")
	var overflow: Dictionary = sys.apply_modifier(sword, "mystic_infusion")
	assert_false(bool(overflow["ok"]), "Cannot exceed max_modifier_slots")
	assert_eq(String(overflow["reason"]), "no_modifier_slots_remaining", "Rejection reason is no_modifier_slots_remaining")

	# Verify all 9 blueprints assemble cleanly
	var default_parts: Dictionary = {"head": "mithril", "connector": "silver", "handle": "hardwood"}
	for wtype in ["sword", "greatsword", "spear", "battleaxe", "warhammer", "bow", "staff", "pickaxe", "claws"]:
		var w: Dictionary = sys.assemble_weapon(wtype, default_parts, "blacksmith", 3, 77)
		assert_true(bool(w["ok"]), "Blueprint assembles cleanly: " + wtype)


# ---------------------------------------------------------------------------
# 5. ALL 6 Job Mastery Specialty Higher-Tier Roll Bonuses
# ---------------------------------------------------------------------------

func test_all_six_job_mastery_tier_roll_bonuses() -> void:
	var sys := _make_smeltery()
	var parts: Dictionary = {"head": "iron", "connector": "copper", "handle": "hardwood"}

	# 1. Blacksmith -> Sword & Spear
	var bs_bonus: Dictionary = sys.get_job_craft_bonus("blacksmith", "sword", 5)
	assert_true(bool(bs_bonus["is_specialty"]), "Blacksmith has specialty in sword")
	assert_gt(float(bs_bonus["tier_roll_shift"]), 0.35, "Blacksmith tier_roll_shift >= 0.35")
	assert_ge_int(int(bs_bonus["min_tier_floor"]), 2, "Lv5 Blacksmith has Rare (2) minimum floor")
	var bs_sword_avg: float = _avg_tier_for(sys, "sword", parts, "blacksmith", 5)
	var non_bs_sword_avg: float = _avg_tier_for(sys, "sword", parts, "tailor", 5)
	assert_gt(bs_sword_avg, non_bs_sword_avg + 1.0, "Blacksmith rolls significantly higher-tier swords than non-Blacksmith")

	var bs_spear_avg: float = _avg_tier_for(sys, "spear", parts, "blacksmith", 5)
	var non_bs_spear_avg: float = _avg_tier_for(sys, "spear", parts, "carpenter", 5)
	assert_gt(bs_spear_avg, non_bs_spear_avg + 1.0, "Blacksmith rolls significantly higher-tier spears than non-Blacksmith")

	# 2. Mason -> Warhammer & Pickaxe
	var mason_bonus: Dictionary = sys.get_job_craft_bonus("mason", "warhammer", 5)
	assert_true(bool(mason_bonus["is_specialty"]), "Mason has specialty in warhammer")
	var mason_wh_avg: float = _avg_tier_for(sys, "warhammer", parts, "mason", 5)
	var non_mason_wh_avg: float = _avg_tier_for(sys, "warhammer", parts, "blacksmith", 5)
	assert_gt(mason_wh_avg, non_mason_wh_avg + 1.0, "Mason rolls significantly higher-tier warhammers than non-Mason")

	var mason_pick_avg: float = _avg_tier_for(sys, "pickaxe", parts, "mason", 5)
	var non_mason_pick_avg: float = _avg_tier_for(sys, "pickaxe", parts, "enchanter", 5)
	assert_gt(mason_pick_avg, non_mason_pick_avg + 1.0, "Mason rolls significantly higher-tier pickaxes than non-Mason")

	# 3. Carpenter (and Shipwright alias) -> Bow
	var carp_bonus: Dictionary = sys.get_job_craft_bonus("carpenter", "bow", 5)
	assert_true(bool(carp_bonus["is_specialty"]), "Carpenter has specialty in bow")
	var carp_bow_avg: float = _avg_tier_for(sys, "bow", parts, "carpenter", 5)
	var non_carp_bow_avg: float = _avg_tier_for(sys, "bow", parts, "blacksmith", 5)
	assert_gt(carp_bow_avg, non_carp_bow_avg + 1.0, "Carpenter rolls significantly higher-tier bows than non-Carpenter")

	# 4. Enchanter (and Arcanist alias) -> Staff + Mystic Infusion bonus
	var ench_bonus: Dictionary = sys.get_job_craft_bonus("enchanter", "staff", 5)
	assert_true(bool(ench_bonus["is_specialty"]), "Enchanter has specialty in staff")
	var ench_staff_avg: float = _avg_tier_for(sys, "staff", parts, "enchanter", 5)
	var non_ench_staff_avg: float = _avg_tier_for(sys, "staff", parts, "blacksmith", 5)
	assert_gt(ench_staff_avg, non_ench_staff_avg + 1.0, "Enchanter rolls significantly higher-tier staves than non-Enchanter")

	var staff_w: Dictionary = sys.assemble_weapon("staff", parts, "enchanter", 5, 99)
	var elem_before: float = float(staff_w["elemental_power"])
	sys.apply_modifier(staff_w, "mystic_infusion", "enchanter")
	assert_gt(float(staff_w["elemental_power"]) - elem_before, 22.0, "Enchanter boosts mystic_infusion by +30%")

	# 5. Tailor -> Claws
	var tailor_bonus: Dictionary = sys.get_job_craft_bonus("tailor", "claws", 5)
	assert_true(bool(tailor_bonus["is_specialty"]), "Tailor has specialty in claws")
	var tailor_claw_avg: float = _avg_tier_for(sys, "claws", parts, "tailor", 5)
	var non_tailor_claw_avg: float = _avg_tier_for(sys, "claws", parts, "blacksmith", 5)
	assert_gt(tailor_claw_avg, non_tailor_claw_avg + 1.0, "Tailor rolls significantly higher-tier claws than non-Tailor")

	# 6. Alchemist -> Molten Alloys, Cryo Coolant, Taros Oil (+25% alloy yield)
	var alch_bonus: Dictionary = sys.get_job_craft_bonus("alchemist", "molten_alloy", 7)
	assert_true(bool(alch_bonus["is_specialty"]), "Alchemist has specialty in molten_alloy")
	assert_approx(float(alch_bonus["alloy_yield_bonus"]), 0.25, 0.001, "Alchemist has +25% alloy yield bonus")
	assert_ge_int(int(alch_bonus["min_tier_floor"]), 3, "Lv7 Alchemist has Epic (3) minimum floor")
	assert_true(bool(sys.get_job_craft_bonus("alchemist", "cryo_coolant", 5)["is_specialty"]), "Alchemist specializes in cryo_coolant")
	assert_true(bool(sys.get_job_craft_bonus("alchemist", "taros_oil", 5)["is_specialty"]), "Alchemist specializes in taros_oil")

	# Rising level floor check: Lv10 specialist guarantees Legendary (4) or Mythic (5)
	var lv10_sword: Dictionary = sys.assemble_weapon("sword", parts, "blacksmith", 10, 123)
	assert_ge_int(int(lv10_sword["tier"]), 4, "Lv10 Blacksmith specialty craft guarantees at least Legendary tier")


# ---------------------------------------------------------------------------
# 6. Catalog Recipes & Serialization Round-Trip
# ---------------------------------------------------------------------------

func test_smeltery_catalog_recipes_and_serialization() -> void:
	var f: FileAccess = FileAccess.open("res://data/jobs_and_crafting_catalog.json", FileAccess.READ)
	assert_not_null(f, "jobs_and_crafting_catalog.json opens cleanly")
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	assert_true(parsed is Dictionary, "Catalog parses cleanly")
	var recipes: Array = (parsed as Dictionary).get("recipes", [])
	var ids: Dictionary = {}
	for r_var in recipes:
		if r_var is Dictionary:
			ids[String((r_var as Dictionary).get("id", ""))] = true

	for req in [
		"smeltery_controller",
		"smeltery_drain",
		"casting_table",
		"casting_basin",
		"gold_part_cast",
		"cryo_coolant_bucket",
		"lava_bucket",
		"taros_oil_bucket",
	]:
		assert_true(ids.has(req), "Catalog includes recipe: " + req)

	# Serialization round-trip for WaterFlowSystem (multi-fluid + reactions)
	var wfs := _make_fluid_sys()
	wfs.place_fluid_source(Vector3i(0, 0, 0), "water")
	wfs.place_fluid_source(Vector3i(1, 0, 0), "lava")
	wfs.place_fluid_source(Vector3i(5, 0, 5), "molten_metal", "astral_electrum")
	wfs.step_flow()
	var w_saved: Dictionary = wfs.to_dict()
	var wfs2 := _make_fluid_sys()
	wfs2.from_dict(w_saved)
	assert_eq(wfs2.get_solid_reaction(Vector3i(1, 0, 0)), "obsidian", "Restored WaterFlowSystem preserves obsidian reaction")
	assert_eq(wfs2.get_fluid_subtype(Vector3i(5, 0, 5)), "astral_electrum", "Restored WaterFlowSystem preserves molten_metal subtype")

	# Serialization round-trip for ModularSmelteryForgingSystem
	var sys := _make_smeltery()
	sys.add_fuel("taros_oil", 2.0)
	sys.melt_item("mithril", "ore", 2)
	sys.assemble_weapon("sword", {"head": "mithril", "connector": "gold", "handle": "hardwood"}, "blacksmith", 4, 55)
	var s_saved: Dictionary = sys.to_dict()
	var sys2 := _make_smeltery()
	sys2.from_dict(s_saved)
	assert_eq(sys2.get_molten_mb("mithril"), 576, "Restored smeltery preserves molten mithril tank")
	assert_eq(sys2.forged_weapons.size(), 1, "Restored smeltery preserves forged weapons")


func assert_ge_int(actual: int, minimum: int, msg: String = "") -> bool:
	return assert_true(actual >= minimum, "%s (expected >= %d, got %d)" % [msg, minimum, actual])
