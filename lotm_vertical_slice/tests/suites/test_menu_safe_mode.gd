extends TarosTestSuite

const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const BillboardScript := preload("res://scripts/rendering/billboard_label_helper.gd")


func suite_name() -> String:
	return "menu_safe_mode"


func _spawn_menu_rig() -> Dictionary:
	var root := track_child(Node3D.new()) as Node3D
	var settings: SettingsSystem = track_child(SettingsScript.new(), root) as SettingsSystem
	var prog: ProgressionSystem = track_child(ProgressionScript.new(), root) as ProgressionSystem
	var comb: CombatAndCraftingSystem = track_child(CombatScript.new(), root) as CombatAndCraftingSystem
	var wld: WorldManager = track_child(WorldScript.new(), root) as WorldManager
	var ply: PlayerController = track_child(PlayerScript.new(), root) as PlayerController
	var loop: CoreLoopSystem = track_child(CoreLoopScript.new(), root) as CoreLoopSystem
	var hud: HUDController = track_child(HUDScript.new(), root) as HUDController
	hud.name = "HUD"
	wld._init_noise_generators(1234)
	ply.progression = prog
	ply.combat = comb
	ply.world = wld
	hud.setup(prog, comb, null, wld, ply, null, null, null, null, null, null, settings, null, null, null)
	hud.attach_core_loop(loop)
	return {"root": root, "hud": hud, "prog": prog, "comb": comb, "wld": wld, "ply": ply}


func test_title_menu_hides_all_gameplay_hud_and_suppresses_3d_nameplates() -> void:
	BillboardScript.clear_registry()
	var rig: Dictionary = _spawn_menu_rig()
	var hud: HUDController = rig["hud"] as HUDController
	var root: Node3D = rig["root"] as Node3D
	hud.game_started = false
	hud._sync_gameplay_hud_visibility()
	await await_frames(2)

	assert_true(BillboardScript.is_global_suppressed(), "BillboardLabelHelper globally suppressed on Title Menu")

	var enemy_node := Node3D.new()
	enemy_node.position = Vector3(0.0, 0.0, -5.0)
	root.add_child(enemy_node)
	var lbl: Label3D = BillboardScript.create_label("Alley Gargoyle Lvl 24", Vector3(0.0, 2.0, 0.0), "enemy", Color.WHITE)
	enemy_node.add_child(lbl)
	BillboardScript.set_targeted_enemy(enemy_node)
	BillboardScript.update_visibility_budget(Vector3.ZERO, false, tree)
	assert_false(lbl.visible, "Even targeted close enemy nameplate stays hidden during Title Menu")

	var gameplay_nodes: Array[Control] = [
		hud._tl_cluster, hud.vitals_panel, hud.esc_menu_btn, hud.top_panel,
		hud.hb_panel, hud.bl_panel, hud.br_panel, hud.minimap_panel,
		hud.crosshair_label, hud.target_panel, hud.interact_prompt_panel,
		hud.banner_toast_panel, hud.mobile_overlay, hud.radial_wheel,
		hud.rich_tooltip, hud.modal_nav_strip, hud.subtitle_panel
	]
	for ctrl: Control in gameplay_nodes:
		if ctrl != null:
			assert_false(ctrl.visible, "Gameplay HUD node '%s' hidden on Title Menu" % ctrl.name)
	if hud._gameplay_builder != null:
		if hud._gameplay_builder._compass_bar != null:
			assert_false(hud._gameplay_builder._compass_bar.visible, "Compass bar hidden on Title Menu")
		if hud._gameplay_builder._combat_overlay != null:
			assert_false(hud._gameplay_builder._combat_overlay.visible, "Combat overlay hidden on Title Menu")

	var splash: Label = hud.start_panel.find_child("TitleSplashLabel", true, false) as Label
	assert_not_null(splash, "Minecraft-inspired TitleSplashLabel exists on Title Menu")
	if splash != null:
		assert_true(not splash.text.is_empty(), "TitleSplashLabel has non-empty splash text")
	BillboardScript.clear_registry()


func test_enemy_ai_and_player_damage_frozen_during_menus() -> void:
	var rig: Dictionary = _spawn_menu_rig()
	var root: Node3D = rig["root"] as Node3D
	var hud: HUDController = rig["hud"] as HUDController
	var prog: ProgressionSystem = rig["prog"] as ProgressionSystem
	var ply: PlayerController = rig["ply"] as PlayerController

	hud.game_started = false
	ply.ui_blocking_input = true
	prog.max_hp = 100.0
	prog.hp = 100.0

	var enemy: EnemyEntity = EnemyScript.new() as EnemyEntity
	root.add_child(enemy)
	enemy.setup_species("Alley_Gargoyle", 24, Vector3(0.0, 1.5, 4.0), ply, prog)
	enemy.provoked = true
	enemy.is_winding_up = true
	enemy._physics_process(0.1)
	assert_false(enemy._is_gameplay_active(), "EnemyEntity reports gameplay inactive while on Title Menu")
	assert_false(enemy.provoked, "EnemyEntity clears provoked state while on Title Menu")
	assert_false(enemy.is_winding_up, "EnemyEntity clears attack windup while on Title Menu")

	ply.receive_enemy_attack(95.0, enemy)
	assert_eq(prog.hp, 100.0, "Player receives ZERO damage on Title Menu even from direct receive_enemy_attack")

	assert_eq(EnemyEntity.HUB_SAFE_ZONE_RADIUS, 50.0, "Hub safe zone radius is 50m")
	assert_eq(EnemyEntity.HUB_DISENGAGE_RADIUS, 42.0, "Hub disengage radius is 42m")


func test_title_menu_locks_sunlit_golden_morning() -> void:
	var rig: Dictionary = _spawn_menu_rig()
	var wld: WorldManager = rig["wld"] as WorldManager
	var hud: HUDController = rig["hud"] as HUDController
	hud.game_started = false

	assert_eq(wld.get_time_string(), "09:30 (Day)", "WorldManager opens in bright sunlit 09:30 (Day) morning")
	wld.time_of_day_sec = 0.0
	wld._process(1.0)
	assert_eq(wld.get_time_string(), "09:30 (Day)", "WorldManager locks time-of-day to 09:30 (Day) while Title Menu is active")
	BillboardScript.clear_registry()
