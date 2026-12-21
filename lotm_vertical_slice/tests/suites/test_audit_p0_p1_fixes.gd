extends TarosTestSuite

const CraftingPanelScript := preload("res://scripts/ui/crafting_and_shelter_panel.gd")
const GuildPanelScript := preload("res://scripts/ui/guild_bounty_panel.gd")
const HUDControllerScript := preload("res://scripts/ui/hud_controller.gd")
const CoreLoopHUDScript := preload("res://scripts/ui/core_loop_hud.gd")
const StationPanelsScript := preload("res://scripts/ui/hud_station_panels.gd")
const Model3DLoaderScript := preload("res://scripts/rendering/model_3d_loader.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")


func suite_name() -> String:
	return "audit_p0_p1_fixes"


func test_crafting_panel_smeltery_create_flux_and_kitchen_tabs() -> void:
	var jcs: JobCraftingSystem = track_node(JobCraftingSystem.new())
	jcs.ensure_catalog_loaded()
	jcs.select_starting_job("blacksmith", true)

	var smeltery: ModularSmelteryForgingSystem = track_node(ModularSmelteryForgingSystem.new())
	var kinetics: CreateKineticsSystem = track_node(CreateKineticsSystem.new())
	var thermo: ThermodynamicsAndFluxSystem = track_node(ThermodynamicsAndFluxSystem.new())
	var water: WaterFlowSystem = track_node(WaterFlowSystem.new())
	var harvest: HarvestFoodAndPerfumeSystem = track_node(HarvestFoodAndPerfumeSystem.new())

	kinetics.set_water_flow_system(water)
	kinetics.set_thermodynamics_system(thermo)
	thermo.set_water_flow_system(water)
	smeltery.set_water_flow_system(water)

	var panel: CraftingAndShelterPanel = track_node(CraftingPanelScript.new())
	panel.bind_system(jcs)
	panel.bind_extended_systems(smeltery, kinetics, thermo, water, harvest, null, null)
	panel.open_for_station("")

	# Verify all 3 new interactive tabs exist
	assert_not_null(panel.get_tab_button("smeltery"), "Smeltery tab button exists")
	assert_not_null(panel.get_tab_button("create_flux"), "Create & Flux tab button exists")
	assert_not_null(panel.get_tab_button("kitchen_perfumes"), "Kitchen & Perfumes tab button exists")

	# --- 1. Smeltery Tab: Fuel -> Melt Ore (2x yield) -> Mix Alloy -> Forge Modular Weapon ---
	panel.select_tab("smeltery")
	var fuel_res: Dictionary = panel.ui_add_smeltery_fuel("lava", 1.0)
	assert_true(bool(fuel_res.get("ok", false)), "Smeltery accepts Lava fuel via UI callback")
	assert_true(smeltery.get_smeltery_temp_c() >= 1150.0, "Smeltery temperature rises above melt threshold")

	var melt_res: Dictionary = panel.ui_melt_ore("iron", 2)
	assert_true(bool(melt_res.get("ok", false)), "Smeltery melts iron ore via UI callback")
	assert_eq(smeltery.get_molten_mb("iron"), 576, "2 iron ores melt into 576 mB (2x yield)")

	panel.ui_melt_ore("copper", 3)
	panel.ui_melt_ore("tin", 1)
	var alloy_res: Dictionary = panel.ui_mix_alloys()
	var produced_alloys: Dictionary = alloy_res.get("produced", {}) as Dictionary
	assert_true(produced_alloys.has("arcane_bronze"), "Mix Alloys produces Arcane Bronze from molten Cu+Sn")

	var forge_res: Dictionary = panel.ui_forge_modular_weapon("sword", "iron", "hardwood", 42)
	assert_true(bool(forge_res.get("ok", false)), "Forge Modular Weapon succeeds via UI callback")
	assert_true(float(forge_res.get("damage", 0.0)) > 0.0, "Forged modular weapon has positive damage")
	assert_eq(panel.forged_weapons.size(), 1, "Forged weapon recorded in panel forged_weapons")

	# --- 2. Create & Flux Tab: Generators, Sheet Stamping, Crushing 2x, Arcane AC, 2x2 Pool ---
	panel.select_tab("create_flux")
	var gen_res: Dictionary = panel.ui_add_kinetic_generator("steam_engine")
	assert_true(bool(gen_res.get("ok", false)), "Add Steam Engine succeeds via UI callback")
	var step_res: Dictionary = panel.ui_add_kinetic_generator("gear_step_up")
	assert_true(bool(step_res.get("ok", false)), "Add 2:1 Gear Step-Up succeeds via UI callback")

	var stamp_res: Dictionary = panel.ui_stamp_sheet("brass_ingot")
	assert_true(bool(stamp_res.get("ok", false)), "Stamp Brass Sheet succeeds via UI callback")
	assert_eq(String(stamp_res.get("output", "")), "brass_sheet", "Mechanical Press produces brass_sheet")

	var crush_res: Dictionary = panel.ui_crush_ore("raw_iron_ore")
	assert_true(bool(crush_res.get("ok", false)), "Crush Ore 2x succeeds via UI callback")

	var ac_res: Dictionary = panel.ui_deploy_arcane_ac()
	assert_true(bool(ac_res.get("ok", false)), "Deploy Arcane Air Conditioner registers emitter")
	assert_true(thermo.get_emitter_count() >= 1, "Thermodynamics system tracks deployed Arcane AC")

	var pool_res: Dictionary = panel.ui_build_water_pool_2x2()
	assert_true(bool(pool_res.get("ok", false)), "Place 2x2 Infinite Water Pool succeeds via UI callback")
	assert_true(water.get_source_count() >= 4, "2x2 Infinite Water Pool creates 4 water sources")

	# --- 3. Kitchen & Perfumes Tab: Eat Food + Apply +5% Perfume ---
	panel.select_tab("kitchen_perfumes")
	harvest.add_fatigue(40.0)
	var foods: Array[String] = harvest.get_food_ids()
	assert_true(foods.size() >= 1, "HarvestCraft food catalog is populated")
	var eat_res: Dictionary = panel.ui_eat_food(foods[0])
	assert_true(bool(eat_res.get("ok", false)), "Eating HarvestCraft meal succeeds via UI callback")
	assert_true(harvest.well_fed_diversity_streak >= 1, "Well-Fed diversity streak increments")
	assert_true(harvest.get_fatigue_pct() < 40.0, "Eating meal reduces fatigue")

	var perfumes: Array[String] = harvest.get_perfume_ids()
	assert_eq(perfumes.size(), 6, "All 6 NPC-targeted perfumes are present")
	var perf_res: Dictionary = panel.ui_apply_perfume("amber_cedar_cologne")
	assert_true(bool(perf_res.get("ok", false)), "Applying +5% perfume succeeds via UI callback")
	assert_eq(harvest.active_perfume_id, "amber_cedar_cologne", "Active perfume updated")
	assert_true(absf(harvest.get_npc_affinity_bonus("npc_forgemaster") - 0.05) < 0.001, "Matching NPC receives +5% affinity")


func test_guild_bounty_panel_accept_and_claim_flow() -> void:
	var guild: GuildSystem = track_node(GuildSystem.new())
	guild.register_member("Taros Tester")

	var gpanel: GuildPanelScript = track_node(GuildPanelScript.new())
	gpanel.bind_system(guild)
	gpanel.open_panel(GuildSystem.GUILDMASTER_NPC_ID)
	assert_true(gpanel.visible, "GuildBountyPanel opens cleanly")

	var avail: Array[Dictionary] = guild.get_available_bounties(false)
	assert_true(avail.size() >= 1, "F-Rank adventurer has available bounties")
	var bid: String = String(avail[0]["id"])
	var target: int = int(avail[0].get("target", 1))

	var acc_res: Dictionary = gpanel.accept_bounty_by_id(bid)
	assert_true(bool(acc_res.get("ok", false)), "GuildBountyPanel accepts bounty via UI callback")
	assert_eq(guild.get_active_bounties().size(), 1, "Bounty appears in active contracts")

	guild.record_progress(bid, target)
	gpanel.refresh()
	var gp_before: int = guild.get_guild_points()
	var claim_res: Dictionary = gpanel.claim_bounty_by_id(bid)
	assert_true(bool(claim_res.get("ok", false)), "GuildBountyPanel claims completed bounty via UI callback")
	assert_true(guild.get_guild_points() > gp_before, "Claiming reward increases Guild Points")

	gpanel.close_panel()
	assert_false(gpanel.visible, "GuildBountyPanel closes cleanly")


func test_hud_temperature_pill_quest_wrap_and_journal_chronicle() -> void:
	var prog: ProgressionSystem = track_node(ProgressionSystem.new())
	var comb = track_node(CombatScript.new())
	var hud: HUDController = track_node(HUDControllerScript.new())
	hud.setup(prog, comb, null, null, null, null, null, null, null, null, null, null, null, null, null)
	var thermo: ThermodynamicsAndFluxSystem = track_node(ThermodynamicsAndFluxSystem.new())
	var lore: LoreChronicleSystem = track_node(LoreChronicleSystem.new())
	var harvest: HarvestFoodAndPerfumeSystem = track_node(HarvestFoodAndPerfumeSystem.new())
	var med: MeditationCultivationSystem = track_node(MeditationCultivationSystem.new())

	hud.attach_extended_workshop_systems(null, null, thermo, null, lore, med)
	hud.attach_harvest_food_system(harvest, null, null, med)

	# 1. Live Temperature Pill updates across biomes (Comfortable -> Freezing -> Overheating)
	assert_not_null(hud.temperature_pill_label, "HUD has compact TemperaturePillLabel next to clock pill")
	thermo.current_biome_id = "dawnlight_town"
	hud._gameplay_builder.sync_temperature_pill(hud)
	assert_true(hud.temperature_pill_label.text.ends_with("°C"), "Temperature pill displays °C reading")

	thermo.current_biome_id = "frostpeak_tundra"
	hud._gameplay_builder.sync_temperature_pill(hud)
	assert_true(hud.temperature_pill_label.tooltip_text.to_lower().contains("cold") or hud.temperature_pill_label.tooltip_text.to_lower().contains("freezing"), "Frostpeak Tundra updates thermal pill to cold/freezing")

	thermo.current_biome_id = "obsidian_ashlands"
	hud._gameplay_builder.sync_temperature_pill(hud)
	assert_true(hud.temperature_pill_label.tooltip_text.to_lower().contains("hot") or hud.temperature_pill_label.tooltip_text.to_lower().contains("overheating"), "Obsidian Ashlands updates thermal pill to hot/overheating")

	# 2. Quest Tracker (CoreLoopHUD) non-truncation check
	var ql: CoreLoopHUD = track_node(CoreLoopHUDScript.new())
	ql.setup(null, false)
	assert_false(ql.objective_label.clip_text, "Quest Tracker objective_label does not clip")
	assert_false(ql.hint_label.clip_text, "Quest Tracker hint_label does not clip with ellipsis")
	assert_eq(ql.hint_label.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING, "Quest Tracker hint_label uses OVERRUN_NO_TRIMMING")

	# 3. Journal Chronicle & Academy Memorials
	assert_not_null(hud.journal_chronicle_label, "Journal panel has JournalChronicleLabel")
	lore.record_character_death("npc_student_kaelen", 3, "Fell defending the Dawnlight Gate", "Cracked Brass Compass")
	var chron_txt: String = StationPanelsScript.format_chronicle_summary(lore)
	assert_true(chron_txt.contains("Volumes I–VI"), "Chronicle summary lists 6-Volume Arc")
	assert_true(chron_txt.contains("Vol. VII / VIII / XI"), "Chronicle summary includes Foreshadowing Threads")
	assert_true(chron_txt.contains("Academy Memorials (1 Fallen)"), "Chronicle summary lists Academy Memorials")
	assert_true(chron_txt.contains("Cracked Brass Compass"), "Chronicle summary displays fallen keepsake")


func test_grappling_hooks_resolve_to_existing_anchor_glb() -> void:
	for i in range(1, 6):
		var key: String = "hook_0%d" % i
		assert_true(Model3DLoaderScript.THIRD_PARTY_ASSET_OVERRIDES.has(key), "%s exists in THIRD_PARTY_ASSET_OVERRIDES" % key)
		var path: String = String(Model3DLoaderScript.THIRD_PARTY_ASSET_OVERRIDES[key])
		assert_true(path.ends_with("props/q_anchor.glb"), "%s points to props/q_anchor.glb" % key)
		assert_true(ResourceLoader.exists(path), "%s resource exists on disk (%s)" % [key, path])
