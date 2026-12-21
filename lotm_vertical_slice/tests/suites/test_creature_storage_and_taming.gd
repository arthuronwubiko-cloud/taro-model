extends TarosTestSuite

const StorageScript := preload("res://scripts/systems/creature_storage_system.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")

var storage: Node = null


func suite_name() -> String:
	return "creature_storage_and_taming"


func before_each() -> void:
	storage = track_node(StorageScript.new())


func _make_dummy_tamed(species: String, lvl: int = 20, hp_val: float = 210.0) -> EnemyEntity:
	var e: EnemyEntity = track_node(EnemyScript.new()) as EnemyEntity
	e.species_name = species
	e.wild_level = lvl
	e.max_hp = hp_val
	e.hp = hp_val
	e.attack_damage = 18.0
	e.move_speed = 6.2
	e.creature_class = String((EnemyEntity.SPECIES_CATALOG[species] as Dictionary).get("class", "Beast"))
	e.tier = String((EnemyEntity.SPECIES_CATALOG[species] as Dictionary).get("tier", "Medium"))
	e.temperament = String((EnemyEntity.SPECIES_CATALOG[species] as Dictionary).get("temperament", "Neutral"))
	e.taming_method = String(EnemyEntity.TAMING_METHODS_BY_SPECIES.get(species, "torpor_knockout"))
	e.tamed = true
	return e


func test_soul_orb_capture_release_zero_cryo_sickness() -> void:
	var wild: EnemyEntity = _make_dummy_tamed("Thorn_Raptor", 15, 180.0)
	wild.tamed = false
	var reject: Dictionary = storage.capture_tamed_creature(wild, "Nope")
	assert_false(bool(reject.get("ok", true)), "wild untamed creature cannot be captured into Soul Orb")

	var raptor: EnemyEntity = _make_dummy_tamed("Thorn_Raptor", 24, 260.0)
	raptor.hp = 195.0
	var cap: Dictionary = storage.capture_tamed_creature(raptor, "Shadowclaw")
	assert_true(bool(cap.get("ok", false)), "tamed creature captures cleanly into Taros Soul Orb")
	assert_eq(float(cap.get("cryo_sickness", -1.0)), 0.0, "capture has zero cryo-sickness penalty")

	var orb_id: String = String(cap.get("orb_id", ""))
	var rec: Dictionary = storage.get_orb(orb_id)
	assert_eq(String(rec.get("custom_name", "")), "Shadowclaw", "preserves custom name")
	assert_eq(String(rec.get("species_name", "")), "Thorn_Raptor", "preserves species")
	assert_eq(int(rec.get("level", 0)), 24, "preserves level")
	assert_eq(float(rec.get("hp", 0.0)), 195.0, "preserves exact HP")
	assert_true((rec.get("stat_points", {}) as Dictionary).has("atk"), "preserves ATK stat point")

	var rel: Dictionary = storage.release_tamed_creature(orb_id, Vector3(12.0, 0.0, -8.0))
	assert_true(bool(rel.get("ok", false)), "releases Soul Orb cleanly")
	assert_eq(float(rel.get("cryo_sickness", -1.0)), 0.0, "release has zero cryo-sickness penalty")
	assert_eq(storage.get_carried_orbs().size(), 0, "orb removed from carried storage after release")


func test_terminal_storage_passive_xp_and_recall() -> void:
	var wolf: EnemyEntity = _make_dummy_tamed("Frost_Direwolf", 10, 175.0)
	var cap: Dictionary = storage.capture_tamed_creature(wolf, "Fenrir")
	var orb_id: String = String(cap.get("orb_id", ""))
	assert_true(storage.store_in_terminal(orb_id), "stores orb in Creature Terminal")
	assert_eq(storage.get_terminal_orbs().size(), 1, "terminal holds 1 orb")
	assert_eq(storage.get_carried_orbs().size(), 0, "carried list emptied")

	# 600s in terminal * 0.65 XP/s = 390 XP -> easily levels up from Lv 10
	storage.tick_terminal(600.0)
	var after: Dictionary = storage.get_orb(orb_id)
	assert_true(int(after.get("level", 10)) > 10, "passive terminal XP trickle levels up stored creature")
	assert_true(storage.recall_from_terminal(orb_id), "recalls leveled creature back to carried orbs")
	assert_eq(storage.get_carried_orbs().size(), 1, "recalled orb back in carried list")


func test_breeding_egg_incubation_and_hatch() -> void:
	var a: EnemyEntity = _make_dummy_tamed("Glimmer_Stag", 18, 220.0)
	var b: EnemyEntity = _make_dummy_tamed("Glimmer_Stag", 22, 260.0)
	var c: EnemyEntity = _make_dummy_tamed("Ash_Wyvern", 20, 300.0)
	var id_a: String = String(storage.capture_tamed_creature(a, "A").get("orb_id", ""))
	var id_b: String = String(storage.capture_tamed_creature(b, "B").get("orb_id", ""))
	var id_c: String = String(storage.capture_tamed_creature(c, "C").get("orb_id", ""))

	var bad_pair: Dictionary = storage.pair_for_breeding(id_a, id_c)
	assert_false(bool(bad_pair.get("ok", true)), "cannot breed mismatched species")

	var bred: Dictionary = storage.pair_for_breeding(id_a, id_b, 60.0)
	assert_true(bool(bred.get("ok", false)), "breeding matching species lays egg")
	var egg_id: String = String(bred.get("egg_id", ""))
	var info0: Dictionary = storage.get_egg_spyglass_info(egg_id)
	assert_eq(float(info0.get("incubation_pct", -1.0)), 0.0, "egg starts at 0% incubation")

	storage.tick_eggs(30.0)
	var info_mid: Dictionary = storage.get_egg_spyglass_info(egg_id)
	assert_true(float(info_mid.get("incubation_pct", 0.0)) > 45.0, "egg progresses past 45% after half duration")

	var early: Dictionary = storage.hatch_egg(egg_id)
	assert_false(bool(early.get("ok", true)), "cannot hatch egg before incubation completes")

	storage.tick_eggs(35.0)
	var hatched: Dictionary = storage.hatch_egg(egg_id, "Dawnstag")
	assert_true(bool(hatched.get("ok", false)), "hatches egg cleanly once incubation completes")
	var hrec: Dictionary = hatched.get("record", {}) as Dictionary
	assert_eq(String(hrec.get("species_name", "")), "Glimmer_Stag", "hatchling inherits parent species")
	assert_eq(String(hrec.get("custom_name", "")), "Dawnstag", "hatchling uses custom name")


func test_all_34_species_taming_methods_and_boss_anti_cheese() -> void:
	var valid_methods := ["passive_offering", "torpor_knockout", "duel_shield_break", "sky_bait_lure"]
	assert_eq(EnemyEntity.SPECIES_CATALOG.size(), 34, "catalog has all 34 species (30 base + 4 apex/additions)")
	for new_sp: String in ["Taros_Element_Titan", "River_Leviathan_Croc", "Apex_Spine_Saurian", "Ancient_Sea_Tortoise"]:
		assert_true(EnemyEntity.SPECIES_CATALOG.has(new_sp), "catalog includes new species %s" % new_sp)
		assert_true(EnemyEntity.TAMING_METHODS_BY_SPECIES.has(new_sp), "new species %s defines taming_method" % new_sp)
	var seen: Dictionary = {}
	for sp in EnemyEntity.SPECIES_CATALOG.keys():
		assert_true(EnemyEntity.TAMING_METHODS_BY_SPECIES.has(sp), "species %s defines taming_method" % sp)
		var m := String(EnemyEntity.TAMING_METHODS_BY_SPECIES[sp])
		assert_true(valid_methods.has(m), "species %s uses valid taming_method %s" % [sp, m])
		seen[m] = true
	for vm in valid_methods:
		assert_true(seen.has(vm), "at least one species uses taming_method %s" % vm)

	var rex: EnemyEntity = _make_dummy_tamed("Alpha_Taros_Rex", 50, 900.0)
	rex.tamed = false
	rex.position = Vector3.ZERO
	var stats: Dictionary = rex.get_spyglass_stats()
	assert_true(bool(stats.get("is_boss", false)), "spyglass reports Alpha_Taros_Rex as boss")
	assert_eq(String(stats.get("taming_method", "")), "duel_shield_break", "spyglass exposes boss taming_method")
	assert_true(rex.should_trigger_anti_cheese(Vector3(0.0, 4.5, 0.0)), "anti-cheese triggers when player perched > 2.8m above boss")
	assert_true(rex.should_trigger_anti_cheese(Vector3(14.0, 0.0, 0.0)), "anti-cheese triggers when player kites > 10.5m away")
	assert_false(rex.should_trigger_anti_cheese(Vector3(3.0, 0.5, 0.0)), "anti-cheese stays idle in normal melee range")
	assert_eq(rex.trigger_anti_cheese_response(Vector3(0.0, 4.5, 0.0)), "seismic_shockwave", "elevated target triggers seismic_shockwave")
	assert_true(rex.anti_cheese_cooldown > 0.0, "anti-cheese enters cooldown after firing")
	rex.anti_cheese_cooldown = 0.0
	assert_eq(rex.trigger_anti_cheese_response(Vector3(14.0, 0.0, 0.0)), "gap_closer_leap", "kited target triggers gap_closer_leap")


func test_shiny_variant_buff_drops_and_color_regions() -> void:
	var sp: EnemyEntity = _make_dummy_tamed("Taros_Element_Titan", 60, 1000.0)
	sp.tamed = false
	var chosen: String = sp.apply_shiny_variant("Solar-Gilded")
	assert_eq(chosen, "Solar-Gilded", "applies deterministic Shiny! variant")
	assert_true(sp.is_shiny, "is_shiny flag set true")
	assert_eq(sp.max_hp, 1250.0, "Shiny! applies +25% max HP buff")
	assert_eq(sp.attack_damage, 22.5, "Shiny! applies +25% attack buff")
	var info: Dictionary = sp.get_spyglass_stats()
	assert_true(bool(info.get("is_shiny", false)), "spyglass exposes is_shiny")
	assert_eq(String(info.get("shiny_variant", "")), "Solar-Gilded", "spyglass exposes shiny_variant")
	var regions: Dictionary = info.get("color_regions", {}) as Dictionary
	assert_true(regions.has("primary") and regions.has("secondary") and regions.has("accent"), "spyglass exposes all 3 color regions")
	var drops: Array = info.get("drops", []) as Array
	assert_true(drops.has("Runic Shard x3 (Shiny Bonus)"), "Shiny! guarantees high-tier drop bonus")


func test_pelayori_bulk_terminal_and_hatchery_nanny() -> void:
	var a: EnemyEntity = _make_dummy_tamed("Thorn_Raptor", 12, 160.0)
	var b: EnemyEntity = _make_dummy_tamed("Apex_Spine_Saurian", 42, 420.0)
	b.apply_shiny_variant("Abyssal-Prism")
	var id_a: String = String(storage.capture_tamed_creature(a, "Alpha").get("orb_id", ""))
	var id_b: String = String(storage.capture_tamed_creature(b, "Prism").get("orb_id", ""))
	assert_eq(storage.bulk_store_all_carried(), 2, "bulk stores all carried orbs")
	var sorted_shiny: Array[Dictionary] = storage.list_terminal_sorted("shiny_first")
	assert_eq(String(sorted_shiny[0].get("orb_id", "")), id_b, "shiny_first sort places Shiny! orb first")
	var sorted_asc: Array[Dictionary] = storage.list_terminal_sorted("level_asc")
	assert_eq(String(sorted_asc[0].get("orb_id", "")), id_a, "level_asc sort places lower level orb first")
	assert_eq(storage.bulk_recall_all(), 2, "bulk recalls all orbs cleanly")

	# Hatchery 2x incubation speed hook
	var c: EnemyEntity = _make_dummy_tamed("Thorn_Raptor", 18, 220.0)
	var id_c: String = String(storage.capture_tamed_creature(c, "Gamma").get("orb_id", ""))
	var bred: Dictionary = storage.pair_for_breeding(id_a, id_c, 60.0)
	var egg_id: String = String(bred.get("egg_id", ""))
	var ready: Array[String] = storage.tick_hatchery(30.0, 2.0)
	assert_true(ready.has(egg_id), "hatchery 2x multiplier completes 60s egg in 30s")

	# Nanny imprint hook
	storage.soul_orbs[id_a]["is_juvenile"] = true
	storage.soul_orbs[id_a]["imprint_pct"] = 20.0
	assert_eq(storage.tick_nanny_imprint(10.0, 2.5), 1, "nanny imprints 1 juvenile")
	assert_eq(float(storage.soul_orbs[id_a]["imprint_pct"]), 45.0, "nanny advances imprint by 25%")
