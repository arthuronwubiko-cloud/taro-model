extends TarosTestSuite

const UITheme := preload("res://scripts/ui/taros_ui_theme.gd")
const IconPainterScript := preload("res://scripts/ui/hud_icon_painter.gd")
const CraftingPanelScript := preload("res://scripts/ui/crafting_and_shelter_panel.gd")
const StatSheetScript := preload("res://scripts/ui/system_stat_sheet_panel.gd")
const GuildPanelScript := preload("res://scripts/ui/guild_bounty_panel.gd")
const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const JobCraftingScript := preload("res://scripts/systems/job_crafting_system.gd")
const GuildSystemScript := preload("res://scripts/systems/guild_system.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")


func suite_name() -> String:
	return "top50_polish_wave2"


func test_modal_transitions_and_focus_first_interactive() -> void:
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = Vector2i(1280, 720)

	var panel := PanelContainer.new()
	panel.visible = false
	panel.custom_minimum_size = Vector2(360, 220)
	vp.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var hidden_btn := Button.new()
	hidden_btn.text = "Hidden"
	hidden_btn.visible = false
	vbox.add_child(hidden_btn)

	var disabled_btn := Button.new()
	disabled_btn.text = "Disabled"
	disabled_btn.disabled = true
	vbox.add_child(disabled_btn)

	var active_btn := Button.new()
	active_btn.text = "Primary Action"
	vbox.add_child(active_btn)

	var search_edit := LineEdit.new()
	vbox.add_child(search_edit)

	await await_frames(1)

	UITheme.animate_modal_open(panel, false)
	assert_true(panel.visible, "animate_modal_open makes panel visible")
	assert_true(is_equal_approx(panel.modulate.a, 1.0), "animate_modal_open snaps alpha to 1.0 in headless mode")
	assert_eq(panel.scale, Vector2.ONE, "animate_modal_open snaps scale to Vector2.ONE in headless mode")

	var focused: Control = UITheme.focus_first_interactive(panel)
	assert_eq(focused, active_btn, "focus_first_interactive skips hidden/disabled controls and selects first active Button")

	active_btn.disabled = true
	var focused_edit: Control = UITheme.focus_first_interactive(panel)
	assert_eq(focused_edit, search_edit, "focus_first_interactive falls through to editable LineEdit when Buttons are disabled")

	UITheme.animate_modal_close(panel, true)
	assert_false(panel.visible, "animate_modal_close hides panel cleanly")
	assert_true(is_equal_approx(panel.modulate.a, 1.0), "animate_modal_close resets modulate.a to 1.0")
	assert_eq(panel.scale, Vector2.ONE, "animate_modal_close resets scale to Vector2.ONE")


func test_hud_icon_painter_all_16_kinds_and_headless_rendering() -> void:
	var expected_kinds: Array[String] = [
		"fist", "blade", "hook", "path", "spy", "torch", "potion", "shield",
		"armor", "oxygen", "heart", "hunger", "xp", "gear", "forge", "meal"
	]
	var supported: Array[String] = IconPainterScript.get_supported_kinds()
	for k: String in expected_kinds:
		assert_true(supported.has(k), "HudIconPainter supports required icon kind '%s'" % k)

	assert_eq(IconPainterScript.normalize_kind("weapon"), "blade", "Alias 'weapon' normalizes to 'blade'")
	assert_eq(IconPainterScript.normalize_kind("grapple"), "hook", "Alias 'grapple' normalizes to 'hook'")
	assert_eq(IconPainterScript.normalize_kind("spyglass"), "spy", "Alias 'spyglass' normalizes to 'spy'")

	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = Vector2i(1280, 720)
	var grid := HFlowContainer.new()
	vp.add_child(grid)

	var painters: Array[HudIconPainter] = []
	for k: String in expected_kinds:
		var p: HudIconPainter = IconPainterScript.new(k, Vector2(24.0, 24.0)) as HudIconPainter
		grid.add_child(p)
		painters.append(p)
		assert_eq(p.mouse_filter, Control.MOUSE_FILTER_IGNORE, "HudIconPainter '%s' never blocks mouse input" % k)

	await await_frames(2)

	# Exercise unlocked/active redraw transitions without any headless draw error
	for p: HudIconPainter in painters:
		p.set_icon(p.icon_kind, false, false)
		p.set_icon(p.icon_kind, true, true)
	await await_frames(1)
	assert_eq(painters.size(), 16, "All 16 HudIconPainter icons instantiated and redrawn cleanly")


func test_crafting_panel_sort_toggle_and_drag_drop_transfer() -> void:
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = Vector2i(1280, 720)

	var jc: JobCraftingSystem = track_child(JobCraftingScript.new(), vp) as JobCraftingSystem
	jc._standalone_materials.clear()
	jc._add_player_material("Zinc Ore", 2)
	jc._add_player_material("Amber Shard", 9)
	jc._add_player_material("Iron Ingot", 5)

	jc.ensure_catalog_loaded()
	var station_id: String = String((jc.workstation_defs[0] as Dictionary).get("id", "forge")) if not jc.workstation_defs.is_empty() else "forge"
	var placed_ws: Dictionary = jc.place_workstation(station_id, Vector3.ZERO, 0.0, "player")
	var ws_uid: String = String(placed_ws.get("uid", ""))
	assert_false(ws_uid.is_empty(), "Placed workstation has valid uid")

	var panel: CraftingAndShelterPanel = CraftingPanelScript.new() as CraftingAndShelterPanel
	vp.add_child(panel)
	panel.bind_system(jc)
	panel.open_for_station(ws_uid)
	await await_frames(1)

	assert_true(panel.visible, "CraftingAndShelterPanel opens cleanly")
	assert_eq(panel.inventory_sort_mode, "az", "Default Player Inventory sort mode is A-Z")
	var az_keys: Array[String] = panel.get_sorted_player_material_keys()
	assert_eq(az_keys, ["Amber Shard", "Iron Ingot", "Zinc Ore"], "A-Z sort orders Player Inventory alphabetically")

	var sort_btn: Button = panel.find_child("PlayerInventorySortBtn", true, false) as Button
	assert_not_null(sort_btn, "Compact Sort toggle button exists in Player Inventory header")
	assert_eq(sort_btn.text, "Sort: A-Z", "Sort button starts as 'Sort: A-Z'")

	sort_btn.pressed.emit()
	assert_eq(panel.inventory_sort_mode, "qty", "Clicking sort button toggles to Qty mode")
	assert_eq(sort_btn.text, "Sort: Qty", "Sort button updates label to 'Sort: Qty'")
	var qty_keys: Array[String] = panel.get_sorted_player_material_keys()
	assert_eq(qty_keys, ["Amber Shard", "Iron Ingot", "Zinc Ore"], "Qty sort orders descending (9, 5, 2)")

	jc._add_player_material("Zinc Ore", 20) # Now Zinc Ore = 22 (highest)
	var qty_keys_after: Array[String] = panel.get_sorted_player_material_keys()
	assert_eq(qty_keys_after[0], "Zinc Ore", "Qty sort places highest-quantity material first")

	# Drag-and-drop: Player Bag -> Workstation Internal Storage (deposit)
	panel.refresh()
	await await_frames(1)
	var player_row: Control = panel.find_child("PlayerInvRow_Iron_Ingot", true, false) as Control
	assert_not_null(player_row, "Player Inventory row is built as draggable InventoryItemRow")
	var drag_payload: Variant = player_row.call("_get_drag_data", Vector2.ZERO)
	assert_true(drag_payload is Dictionary, "InventoryItemRow._get_drag_data returns transfer payload Dictionary")
	var payload_dict: Dictionary = drag_payload as Dictionary
	assert_eq(String(payload_dict.get("material_id", "")), "Iron Ingot", "Drag payload carries material_id")
	assert_eq(String(payload_dict.get("source", "")), "player", "Drag payload marks source as 'player'")

	var ws_before_inv: Dictionary = jc.get_workstation(ws_uid).get("station_inventory", {}) as Dictionary
	var ws_iron_before: int = int(ws_before_inv.get("Iron Ingot", 0))

	var station_zone: Control = panel.find_child("StationInventoryList", true, false) as Control
	assert_not_null(station_zone, "Workstation drop zone exists")
	assert_true(bool(station_zone.call("_can_drop_data", Vector2.ZERO, payload_dict)), "Workstation drop zone accepts player material payload")
	station_zone.call("_drop_data", Vector2.ZERO, payload_dict)
	await await_frames(1)

	assert_eq(jc._get_player_material("Iron Ingot"), 4, "Drag-drop deposit deducts 1 Iron Ingot from Player Bag")
	var ws_after_dep: Dictionary = jc.get_workstation(ws_uid)
	var ws_inv: Dictionary = ws_after_dep.get("station_inventory", {}) as Dictionary
	assert_eq(int(ws_inv.get("Iron Ingot", 0)), ws_iron_before + 1, "Drag-drop deposit adds 1 Iron Ingot to Workstation Storage")

	# Drag-and-drop: Workstation Internal Storage -> Player Bag (withdraw)
	var station_row: Control = panel.find_child("StationInvRow_Iron_Ingot", true, false) as Control
	assert_not_null(station_row, "Workstation row is built as draggable InventoryItemRow")
	var withdraw_payload: Dictionary = station_row.call("_get_drag_data", Vector2.ZERO) as Dictionary
	assert_eq(String(withdraw_payload.get("source", "")), "station", "Workstation drag payload marks source as 'station'")

	var player_zone: Control = panel.find_child("PlayerInventoryList", true, false) as Control
	assert_true(bool(player_zone.call("_can_drop_data", Vector2.ZERO, withdraw_payload)), "Player Bag drop zone accepts workstation payload")
	player_zone.call("_drop_data", Vector2.ZERO, withdraw_payload)
	await await_frames(1)

	assert_eq(jc._get_player_material("Iron Ingot"), 5, "Drag-drop withdraw restores Iron Ingot to Player Bag")
	var ws_after_wd: Dictionary = jc.get_workstation(ws_uid)
	var ws_inv_after: Dictionary = ws_after_wd.get("station_inventory", {}) as Dictionary
	assert_eq(int(ws_inv_after.get("Iron Ingot", 0)), ws_iron_before, "Drag-drop withdraw removes Iron Ingot from Workstation Storage")

	# Verify SystemStatSheetPanel & GuildBountyPanel open/close modal transitions
	var stat_panel: SystemStatSheetPanel = StatSheetScript.new() as SystemStatSheetPanel
	stat_panel.visible = false
	vp.add_child(stat_panel)
	stat_panel.open_panel()
	assert_true(stat_panel.visible, "SystemStatSheetPanel opens cleanly via open_panel()")
	stat_panel.close_panel()
	assert_false(stat_panel.visible, "SystemStatSheetPanel closes cleanly via close_panel()")

	var gsys: GuildSystem = track_child(GuildSystemScript.new(), vp) as GuildSystem
	var guild_panel: GuildBountyPanel = GuildPanelScript.new() as GuildBountyPanel
	vp.add_child(guild_panel)
	guild_panel.bind_system(gsys)
	guild_panel.open_panel()
	assert_true(guild_panel.visible, "GuildBountyPanel opens cleanly via open_panel()")
	guild_panel.close_panel()
	assert_false(guild_panel.visible, "GuildBountyPanel closes cleanly via close_panel()")


func test_hud_hotbar_icons_low_hp_vignette_and_level_up_banner() -> void:
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = Vector2i(1280, 720)
	var settings: SettingsSystem = track_child(SettingsScript.new(), vp) as SettingsSystem
	var prog: ProgressionSystem = track_child(ProgressionScript.new(), vp) as ProgressionSystem
	var comb: CombatAndCraftingSystem = track_child(CombatScript.new(), vp) as CombatAndCraftingSystem
	var wld: WorldManager = track_child(WorldScript.new(), vp) as WorldManager
	var ply: PlayerController = track_child(PlayerScript.new(), vp) as PlayerController
	ply.set_physics_process(false)
	var hud: HUDController = track_child(HUDScript.new(), vp) as HUDController
	hud.name = "HUD"
	wld._init_noise_generators(42)
	ply.progression = prog
	ply.combat = comb
	ply.world = wld
	hud.setup(prog, comb, null, wld, ply, null, null, null, null, null, null, settings, null, null, null)
	hud.game_started = true
	hud._gameplay_builder.on_enter_world(hud)
	ply.set_ui_blocking(false)
	await await_frames(2)

	# 1. Verify hotbar slots 1, 2, 3, 4, 9 use crisp HudIconPainter icons
	var expected_slot_icons: Dictionary = {1: "fist", 2: "blade", 3: "hook", 4: "path", 9: "spy"}
	for s_idx: int in expected_slot_icons.keys():
		var icon_node: Node = hud.hb_panel.find_child("HotbarIcon_%d" % s_idx, true, false)
		assert_true(icon_node is HudIconPainter, "Hotbar slot %d uses HudIconPainter" % s_idx)
		if icon_node is HudIconPainter:
			assert_eq((icon_node as HudIconPainter).icon_kind, String(expected_slot_icons[s_idx]), "Hotbar slot %d icon kind matches" % s_idx)

	# 2. Verify LowHpVignette threshold visibility (< 0.30) and MOUSE_FILTER_IGNORE
	var vignette: Control = hud.find_child("LowHpVignette", true, false) as Control
	assert_not_null(vignette, "LowHpVignette node exists on HUD")
	assert_eq(vignette.mouse_filter, Control.MOUSE_FILTER_IGNORE, "LowHpVignette never intercepts mouse input")

	prog.hp = prog.max_hp * 0.85
	hud._process(0.1)
	assert_false(vignette.visible, "LowHpVignette stays hidden when HP >= 30%")

	prog.hp = prog.max_hp * 0.31
	hud._process(0.1)
	assert_false(vignette.visible, "LowHpVignette stays hidden at 31% HP")

	prog.hp = prog.max_hp * 0.22
	hud._process(0.1)
	assert_true(vignette.visible, "LowHpVignette fades in when HP < 30%")

	prog.hp = prog.max_hp * 0.65
	hud._process(0.1)
	assert_false(vignette.visible, "LowHpVignette hides again once healed above 30%")

	# 3. Verify Level-Up / Rank-Up Banner helper (non-blocking & auto-hides)
	var gb: HUDGameplayBuilder = hud._gameplay_builder
	assert_not_null(gb, "HUDGameplayBuilder instance is accessible")
	gb.show_level_up_banner("LEVEL UP — LV. 5", "+5 Attribute Points · New Skill Unlocked", 1.2, false)
	var lvl_panel: PanelContainer = hud.find_child("LevelUpBannerPanel", true, false) as PanelContainer
	var lvl_title: Label = hud.find_child("LevelUpBannerTitle", true, false) as Label
	var lvl_sub: Label = hud.find_child("LevelUpBannerSubtitle", true, false) as Label
	assert_not_null(lvl_panel, "LevelUpBannerPanel exists on HUD")
	assert_true(lvl_panel.visible, "show_level_up_banner makes banner visible")
	assert_eq(lvl_panel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "LevelUpBannerPanel never blocks combat input")
	assert_false(ply.ui_blocking_input, "show_level_up_banner does not set player.ui_blocking_input")
	assert_eq(lvl_title.text, "LEVEL UP — LV. 5", "LevelUpBannerTitle displays title")
	assert_eq(lvl_sub.text, "+5 Attribute Points · New Skill Unlocked", "LevelUpBannerSubtitle displays subtitle")

	hud._process(1.4)
	assert_false(lvl_panel.visible, "LevelUpBannerPanel hides automatically after duration expires")
