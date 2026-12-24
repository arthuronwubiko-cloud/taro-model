extends TarosTestSuite

const CreativePanelScript := preload("res://scripts/ui/creative_inventory_panel.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const CommandScript := preload("res://scripts/systems/command_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const SkillScript := preload("res://scripts/systems/skill_tree_system.gd")
const StoryScript := preload("res://scripts/systems/story_and_faction_system.gd")
const AuraScript := preload("res://scripts/systems/aura_haki_system.gd")
const FruitScript := preload("res://scripts/systems/fruit_power_system.gd")
const JobCraftingScript := preload("res://scripts/systems/job_crafting_system.gd")
const HarvestFoodScript := preload("res://scripts/systems/harvest_food_and_perfume_system.gd")
const RacialScript := preload("res://scripts/systems/racial_abilities.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const GameCatalogScript := preload("res://scripts/data/game_catalog.gd")

const TMP_SETTINGS_PATH := "user://test_minecraft_keybinds_settings.cfg"


class MockCreativeHUD:
	extends Node
	var player: Node = null
	var combat: Node = null
	var progression: Node = null
	var skill_tree: Node = null
	var story_system: Node = null
	var aura_haki: Node = null
	var world: Node = null
	var fruit_power_system: Node = null
	var job_crafting: Node = null
	var harvest_food_system: Node = null
	var command_system: Node = null
	var racial: Node = null
	var settings_system: Node = null
	var last_log: String = ""

	func push_log(msg: String) -> void:
		last_log = msg

	func open_creative_inventory(_tab_id: String = "") -> void:
		last_log = "open_creative"

	func is_creative_hud_mode() -> bool:
		return player != null and bool(player.get("creative_mode"))


class MockCreativeWorld:
	extends WorldManager
	var placed_builds: Array[String] = []

	func _ready() -> void:
		pass

	func get_terrain_height(_x: float, _z: float) -> float:
		return 0.0

	func place_structure(struct_type: String, _world_pos: Vector3, _rot_y: float) -> Dictionary:
		placed_builds.append(struct_type)
		return {"ok": true, "type": struct_type}


func suite_name() -> String:
	return "creative_menu_and_minecraft_binds"


func before_each() -> void:
	if FileAccess.file_exists(TMP_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SETTINGS_PATH))


func _make_mock_bundle() -> Dictionary:
	var hud: MockCreativeHUD = track_node(MockCreativeHUD.new()) as MockCreativeHUD
	var prog: Node = track_node(ProgressionScript.new())
	var combat: Node = track_node(CombatScript.new())
	var sk: Node = track_node(SkillScript.new())
	var story: Node = track_node(StoryScript.new())
	story._build_campaign_quests_and_achievements()
	var aura: Node = track_node(AuraScript.new())
	var fruit: Node = track_node(FruitScript.new())
	var jc: Node = track_node(JobCraftingScript.new())
	var food: Node = track_node(HarvestFoodScript.new())
	var rac: Node = track_node(RacialScript.new())
	var settings: Node = track_node(SettingsScript.new())

	# Parent MockCreativeWorld under a tracked host so spawned EnemyEntity children are freed cleanly.
	var world_host: Node3D = track_child(Node3D.new()) as Node3D
	var wld: MockCreativeWorld = MockCreativeWorld.new()
	world_host.add_child(wld)

	var ply: Node = track_child(PlayerScript.new())
	ply.creative_mode = true
	var cmd: Node = track_node(CommandScript.new())
	cmd.setup(prog, combat, rac, wld, ply, null, null, story, null, settings, aura, sk, null)

	var spawned_creatures: Array[Dictionary] = []
	cmd.enemy_spawn_hook = func(enemy: Node, sp: String) -> void:
		var shiny_v: Variant = enemy.get("shiny_variant")
		var tamed_v: Variant = enemy.get("is_tamed")
		spawned_creatures.append({
			"species": sp,
			"shiny": String(shiny_v) if shiny_v != null else "",
			"tamed": bool(tamed_v) if tamed_v != null else false,
		})

	hud.player = ply
	hud.progression = prog
	hud.combat = combat
	hud.skill_tree = sk
	hud.story_system = story
	hud.aura_haki = aura
	hud.fruit_power_system = fruit
	hud.job_crafting = jc
	hud.harvest_food_system = food
	hud.racial = rac
	hud.settings_system = settings
	hud.world = wld
	hud.command_system = cmd

	var panel: Node = track_node(CreativePanelScript.new())
	panel.setup(hud)
	return {
		"hud": hud, "panel": panel, "prog": prog, "combat": combat,
		"sk": sk, "story": story, "aura": aura, "fruit": fruit,
		"jc": jc, "food": food, "rac": rac, "settings": settings,
		"wld": wld, "ply": ply, "cmd": cmd, "spawned_creatures": spawned_creatures,
	}


func test_creative_panel_has_nine_tabs_rich_catalog_and_search() -> void:
	var b: Dictionary = _make_mock_bundle()
	var panel: Node = b["panel"] as Node
	assert_eq(CreativePanelScript.TAB_DEFS.size(), 9, "creative menu exposes 9 tabs")
	assert_true(panel.get_total_catalog_count() >= 180, "creative catalog contains at least 180 spawnable entries (got %d)" % panel.get_total_catalog_count())

	var all_entries: Array[Dictionary] = panel.get_catalog_entries("all", "")
	assert_eq(all_entries.size(), panel.get_total_catalog_count(), "all tab returns full catalog")

	var weapons: Array[Dictionary] = panel.get_catalog_entries("weapons", "")
	assert_gt(float(weapons.size()), 0.0, "weapons tab is populated")
	var creatures: Array[Dictionary] = panel.get_catalog_entries("creatures", "")
	assert_gt(float(creatures.size()), 0.0, "creatures tab is populated")
	var filtered: Array[Dictionary] = panel.get_catalog_entries("all", "dragonborn")
	assert_gt(float(filtered.size()), 0.0, "search query matches Dragonborn race entry")

	var real_icons: Array[String] = [
		"barsHorizontal", "checkmark", "cross", "exclamation", "gamepad", "gear",
		"information", "locked", "menuList", "multiplayer", "power", "save",
		"star", "target", "trophy", "unlocked", "warning", "wrench", "zoomIn", "zoomOut",
	]
	var bad_icons: Array[String] = []
	for entry: Dictionary in all_entries:
		var ic: String = String(entry.get("icon", "star"))
		if not real_icons.has(ic):
			bad_icons.append(ic)
	assert_true(bad_icons.is_empty(), "all creative catalog icons exist in assets/third_party/ui/icons: " + ", ".join(PackedStringArray(bad_icons)))


func test_creative_panel_spawn_entry_covers_core_categories() -> void:
	var b: Dictionary = _make_mock_bundle()
	var panel: Node = b["panel"] as Node
	var prog: Node = b["prog"] as Node
	var combat: Node = b["combat"] as Node
	var sk: Node = b["sk"] as Node
	var wld: MockCreativeWorld = b["wld"] as MockCreativeWorld
	var fruit: Node = b["fruit"] as Node
	var spawned_creatures: Array[Dictionary] = b["spawned_creatures"] as Array[Dictionary]

	var gold_before: int = int(prog.gold_pounds)
	var xp_before: int = int(prog.xp)
	var sp_before: int = int(sk.skill_points)

	assert_true(bool((panel.spawn_entry("weapon:0", {"rarity": GameCatalogScript.LootRarity.MYTHIC}) as Dictionary).get("ok", false)), "spawn weapon succeeds")
	assert_gt(float(combat.owned_weapons.size()), 0.0, "spawning weapon adds to owned_weapons")

	if not GameCatalogScript.SHIELDS.is_empty():
		assert_true(bool((panel.spawn_entry("shield:0") as Dictionary).get("ok", false)), "spawn shield succeeds")
		assert_gt(float(combat.owned_shields.size()), 0.0, "spawning shield adds to owned_shields")

	assert_true(bool((panel.spawn_entry("armor:0") as Dictionary).get("ok", false)), "spawn armor succeeds")
	assert_true(bool((panel.spawn_entry("hook:1") as Dictionary).get("ok", false)), "spawn grappling hook succeeds")

	var mat_entries: Array[Dictionary] = panel.get_catalog_entries("materials", "")
	var mat_id: String = ""
	for me: Dictionary in mat_entries:
		if String(me.get("kind", "")) == "material":
			mat_id = String(me.get("id", ""))
			break
	assert_false(mat_id.is_empty(), "found material entry in catalog")
	assert_true(bool((panel.spawn_entry(mat_id, {"qty": 5}) as Dictionary).get("ok", false)), "spawn material succeeds")

	var food_entries: Array[Dictionary] = panel.get_catalog_entries("consumables", "")
	var food_id: String = ""
	for fe: Dictionary in food_entries:
		if String(fe.get("kind", "")) == "food":
			food_id = String(fe.get("id", ""))
			break
	if not food_id.is_empty():
		assert_true(bool((panel.spawn_entry(food_id) as Dictionary).get("ok", false)), "spawn food succeeds")

	var fruit_entries: Array[Dictionary] = panel.get_catalog_entries("fruits_vehicles", "")
	var fruit_id: String = ""
	var fruit_key: String = ""
	for fre: Dictionary in fruit_entries:
		if String(fre.get("kind", "")) == "fruit":
			fruit_id = String(fre.get("id", ""))
			fruit_key = String(fre.get("fruit_id", ""))
			break
	if not fruit_id.is_empty():
		assert_true(bool((panel.spawn_entry(fruit_id, {"qty": 2}) as Dictionary).get("ok", false)), "spawn fruit succeeds")
		assert_true(fruit.get_fruit_count(fruit_key) >= 2, "spawning fruit adds to fruit inventory")

	var build_entries: Array[Dictionary] = panel.get_catalog_entries("building", "")
	var ws_id: String = ""
	var build_id: String = ""
	for be: Dictionary in build_entries:
		var bk: String = String(be.get("kind", ""))
		if ws_id.is_empty() and bk == "workstation":
			ws_id = String(be.get("id", ""))
		if build_id.is_empty() and bk == "world_build":
			build_id = String(be.get("id", ""))
	if not ws_id.is_empty():
		assert_true(bool((panel.spawn_entry(ws_id) as Dictionary).get("ok", false)), "spawn workstation succeeds")
	if not build_id.is_empty():
		assert_true(bool((panel.spawn_entry(build_id) as Dictionary).get("ok", false)), "spawn build succeeds")
		assert_gt(float(wld.placed_builds.size()), 0.0, "spawning build calls world placement")

	var creature_entries: Array[Dictionary] = panel.get_catalog_entries("creatures", "")
	var creature_id: String = ""
	for ce: Dictionary in creature_entries:
		if String(ce.get("kind", "")) == "creature":
			creature_id = String(ce.get("id", ""))
			break
	assert_false(creature_id.is_empty(), "found creature entry in catalog")
	assert_true(bool((panel.spawn_entry(creature_id, {"level": 40, "shiny": "Prism", "tamed": true}) as Dictionary).get("ok", false)), "spawn creature succeeds")
	assert_eq(spawned_creatures.size(), 1, "creature spawn triggers enemy_spawn_hook")
	if not spawned_creatures.is_empty():
		var sc: Dictionary = spawned_creatures[0]
		assert_true(bool(sc.get("tamed", false)), "creature spawn preserves tamed flag")

	assert_true(bool((panel.spawn_entry("pathway:Chronos Weaver") as Dictionary).get("ok", false)), "set pathway succeeds")
	assert_eq(String(prog.pathway), "Chronos Weaver", "spawning pathway updates progression.pathway")
	assert_true(bool((panel.spawn_entry("seq:3") as Dictionary).get("ok", false)), "set sequence succeeds")
	assert_eq(int(prog.sequence_rank), 3, "spawning sequence updates progression.sequence_rank")
	assert_true(bool((panel.spawn_entry("race:Highlander") as Dictionary).get("ok", false)), "set race succeeds")
	assert_eq(String(prog.race_name), "Highlander", "spawning race updates progression.race_name")

	assert_true(bool((panel.spawn_entry("qa:gold") as Dictionary).get("ok", false)), "qa:gold succeeds")
	assert_true(bool((panel.spawn_entry("qa:xp") as Dictionary).get("ok", false)), "qa:xp succeeds")
	assert_true(bool((panel.spawn_entry("qa:sp") as Dictionary).get("ok", false)), "qa:sp succeeds")
	assert_gt(float(prog.gold_pounds), float(gold_before), "qa:gold grants gold")
	assert_true(int(prog.xp) > xp_before or int(prog.level) > 1, "qa:xp grants XP or levels up")
	assert_gt(float(sk.skill_points), float(sp_before), "qa:sp grants skill points")

	assert_true(bool((panel.spawn_entry("qa:clear_inv") as Dictionary).get("ok", false)), "qa:clear_inv succeeds")
	assert_true(combat.owned_weapons.is_empty(), "qa:clear_inv clears owned_weapons")
	assert_true(combat.owned_shields.is_empty(), "qa:clear_inv clears owned_shields")


func test_minecraft_keyboard_preset_swaps_binds_and_persists() -> void:
	track_user_path(TMP_SETTINGS_PATH)
	var settings: Node = track_node(SettingsScript.new())
	settings.apply_keyboard_preset("minecraft")
	assert_eq(settings.keyboard_preset, "minecraft", "applies minecraft preset")

	var mc_crouch_ok: bool = false
	var mc_sprint_ok: bool = false
	for ev in InputMap.action_get_events("crouch"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_SHIFT:
			mc_crouch_ok = true
	for ev in InputMap.action_get_events("sprint"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_CTRL:
			mc_sprint_ok = true
	assert_true(mc_crouch_ok, "minecraft preset binds crouch to Shift")
	assert_true(mc_sprint_ok, "minecraft preset binds sprint to Ctrl")

	settings.save_settings(TMP_SETTINGS_PATH)
	var loaded: Node = track_node(SettingsScript.new())
	loaded.load_settings(TMP_SETTINGS_PATH)
	assert_eq(loaded.keyboard_preset, "minecraft", "keyboard_preset persists across save/load")

	loaded.apply_keyboard_preset("default")
	assert_eq(loaded.keyboard_preset, "default", "reverts to default preset")
	var def_crouch_ok: bool = false
	var def_sprint_ok: bool = false
	for ev in InputMap.action_get_events("crouch"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_CTRL:
			def_crouch_ok = true
	for ev in InputMap.action_get_events("sprint"):
		if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_SHIFT:
			def_sprint_ok = true
	assert_true(def_crouch_ok, "default preset binds crouch to Ctrl")
	assert_true(def_sprint_ok, "default preset binds sprint to Shift")

	if FileAccess.file_exists(TMP_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SETTINGS_PATH))


func test_creative_quest_and_keybinds_commands() -> void:
	var b: Dictionary = _make_mock_bundle()
	var cmd: Node = b["cmd"] as Node
	var ply: Node = b["ply"] as Node
	var settings: Node = b["settings"] as Node

	ply.creative_mode = false
	var out_cre: String = cmd.execute_command("/creative on")
	assert_true(ply.creative_mode, "/creative on enables creative_mode")
	assert_true(out_cre.to_lower().contains("creative"), "/creative response mentions creative")

	var out_quest: String = cmd.execute_command("/quest list")
	assert_false(out_quest.is_empty(), "/quest list returns quest summary")

	var out_kb_mc: String = cmd.execute_command("/keybinds minecraft")
	assert_eq(settings.keyboard_preset, "minecraft", "/keybinds minecraft switches settings preset")
	assert_true(out_kb_mc.to_lower().contains("minecraft"), "/keybinds minecraft confirms switch")

	var out_kb_def: String = cmd.execute_command("/keybinds default")
	assert_eq(settings.keyboard_preset, "default", "/keybinds default restores default preset")
	assert_true(out_kb_def.to_lower().contains("default"), "/keybinds default confirms switch")


func _action_has_key(action_name: String, keycode: int) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var ek: InputEventKey = ev as InputEventKey
			if ek.keycode == keycode or ek.physical_keycode == keycode:
				return true
	return false


func test_arrow_keys_bound_to_movement_and_mouse_camera_look_works() -> void:
	var settings: Node = track_node(SettingsScript.new())
	for preset in ["default", "minecraft"]:
		settings.apply_keyboard_preset(preset)
		assert_true(_action_has_key("move_forward", KEY_UP), "%s preset binds KEY_UP to move_forward" % preset)
		assert_true(_action_has_key("move_back", KEY_DOWN), "%s preset binds KEY_DOWN to move_back" % preset)
		assert_false(_action_has_key("move_left", KEY_LEFT), "%s preset removes KEY_LEFT from move_left (Roblox camera rotate)" % preset)
		assert_false(_action_has_key("move_right", KEY_RIGHT), "%s preset removes KEY_RIGHT from move_right (Roblox camera rotate)" % preset)
		assert_true(_action_has_key("camera_rotate_left", KEY_LEFT), "%s preset binds KEY_LEFT to camera_rotate_left" % preset)
		assert_true(_action_has_key("camera_rotate_right", KEY_RIGHT), "%s preset binds KEY_RIGHT to camera_rotate_right" % preset)
		assert_true(_action_has_key("camera_zoom_in", KEY_I), "%s preset binds KEY_I to camera_zoom_in" % preset)
		assert_true(_action_has_key("camera_zoom_out", KEY_O), "%s preset binds KEY_O to camera_zoom_out" % preset)
		assert_true(_action_has_key("move_forward", KEY_W), "%s preset keeps KEY_W bound" % preset)
		assert_true(_action_has_key("move_back", KEY_S), "%s preset keeps KEY_S bound" % preset)
		assert_true(_action_has_key("move_left", KEY_A), "%s preset keeps KEY_A bound" % preset)
		assert_true(_action_has_key("move_right", KEY_D), "%s preset keeps KEY_D bound" % preset)

	var ply: Node3D = track_child(PlayerScript.new()) as Node3D
	if ply.cam_pivot == null:
		var pivot := Node3D.new()
		ply.add_child(pivot)
		ply.cam_pivot = pivot
	ply.ui_blocking_input = false
	assert_false(ply.shift_lock_active, "Roblox camera starts with Shift-Lock OFF (free cursor + RMB orbit)")
	ply.rotation = Vector3.ZERO
	ply.cam_pivot.rotation = Vector3.ZERO
	ply._cam_look_accum = Vector2(120.0, -80.0)
	for _i in range(20):
		ply.apply_mouse_look_step(0.016, false)
	assert_gt(absf(ply.rotation.y), 0.05, "mouse look rotates player yaw")
	assert_gt(absf(ply.cam_pivot.rotation.x), 0.05, "mouse look rotates cam_pivot pitch")
	assert_true(ply._cam_look_accum.length() < 10.0, "mouse look drains _cam_look_accum toward zero")

	# Verify Roblox zoom-in -> seamless First-Person and zoom-out -> Third-Person Back
	var cam_ctrl: PlayerCameraController = ply._get_camera_ctrl()
	ply.camera_distance = 5.0
	ply.camera_perspective = PlayerController.CameraPerspective.THIRD_PERSON_BACK
	cam_ctrl.adjust_roblox_zoom(-5.0)
	assert_eq(ply.camera_perspective, PlayerController.CameraPerspective.FIRST_PERSON, "Zooming to 0m enters First-Person (Roblox)")
	cam_ctrl.adjust_roblox_zoom(3.0)
	assert_eq(ply.camera_perspective, PlayerController.CameraPerspective.THIRD_PERSON_BACK, "Zooming out returns to Third-Person Back (Roblox)")
	cam_ctrl.toggle_shift_lock()
	assert_true(ply.shift_lock_active, "Shift-Lock toggles ON")
	cam_ctrl.toggle_shift_lock()
	assert_false(ply.shift_lock_active, "Shift-Lock toggles OFF")

	# Verify pitch clamping and UI-block accumulator clear
	ply._cam_look_accum = Vector2(0.0, -5000.0)
	for _j in range(15):
		ply.apply_mouse_look_step(0.05, false)
	assert_true(ply.cam_pivot.rotation.x >= -1.251 and ply.cam_pivot.rotation.x <= 1.151, "camera pitch stays clamped to [-1.25, 1.15]")

	ply._cam_look_accum = Vector2(45.0, -30.0)
	ply.set_ui_blocking(true)
	assert_eq(ply._cam_look_accum, Vector2.ZERO, "set_ui_blocking(true) clears pending camera look delta")

