extends TarosTestSuite

const HUDScript := preload("res://scripts/ui/hud_controller.gd")
const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ProgressionScript := preload("res://scripts/systems/progression_system.gd")
const CombatScript := preload("res://scripts/systems/combat_and_crafting.gd")
const CoreLoopScript := preload("res://scripts/systems/core_loop_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const BillboardScript := preload("res://scripts/rendering/billboard_label_helper.gd")


func suite_name() -> String:
	return "ui_declutter_and_nameplates"


func _spawn_hud_rig(vp_size: Vector2i) -> Dictionary:
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = vp_size
	var settings: Node = track_child(SettingsScript.new(), vp)
	var prog: Node = track_child(ProgressionScript.new(), vp)
	var comb: Node = track_child(CombatScript.new(), vp)
	var wld: Node = track_child(WorldScript.new(), vp)
	var ply: Node = track_child(PlayerScript.new(), vp)
	var loop: Node = track_child(CoreLoopScript.new(), vp)
	var hud: Node = track_child(HUDScript.new(), vp)
	wld._init_noise_generators(4321)
	hud.setup(prog, comb, null, wld, ply, null, null, null, null, null, null, settings, null, null, null)
	hud.attach_core_loop(loop)
	return {"vp": vp, "hud": hud, "prog": prog, "comb": comb, "ply": ply, "loop": loop, "settings": settings}


func test_exploration_hud_coverage_under_15_percent_at_720p_and_1600p() -> void:
	for vp_size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1600)]:
		var rig: Dictionary = _spawn_hud_rig(vp_size)
		var hud: HUDController = rig["hud"] as HUDController
		var loop: CoreLoopSystem = rig["loop"] as CoreLoopSystem
		hud.game_started = true
		loop.active = true
		hud._gameplay_builder.on_enter_world(hud)
		hud._gameplay_builder._controls_tip_remaining = 0.0
		hud._sync_gameplay_hud_visibility()
		await await_frames(3)
		hud._process(0.5)
		await await_frames(1)

		var vp_area: float = float(vp_size.x * vp_size.y)
		var hud_area: float = 0.0
		var panels: Array[Control] = [
			hud._tl_cluster, hud.loop_hud, hud.top_panel, hud.minimap_panel,
			hud.esc_menu_btn, hud.hb_panel, hud.bl_panel, hud.br_panel
		]
		for ctrl: Control in panels:
			if ctrl != null and ctrl.visible and ctrl.modulate.a > 0.05:
				var r: Rect2 = ctrl.get_global_rect().abs()
				hud_area += r.size.x * r.size.y
		var ratio: float = hud_area / vp_area
		assert_lt(ratio, 0.15, "Exploration HUD coverage %.1f%% <= 15%% at %dx%d" % [ratio * 100.0, vp_size.x, vp_size.y])


func test_contextual_hotbar_fading_toasts_keybind_toggle_and_cached_process() -> void:
	var rig: Dictionary = _spawn_hud_rig(Vector2i(1280, 720))
	var hud: HUDController = rig["hud"] as HUDController
	var comb: CombatAndCraftingSystem = rig["comb"] as CombatAndCraftingSystem
	var prog: ProgressionSystem = rig["prog"] as ProgressionSystem
	hud.game_started = true
	hud._gameplay_builder.on_enter_world(hud)
	hud._gameplay_builder._controls_tip_remaining = 0.0
	hud._sync_gameplay_hud_visibility()
	await await_frames(2)

	# Calm exploration: skill row hidden
	comb.active_slot = 1
	hud._process(0.1)
	assert_false(hud._skill_row_box.visible, "Skill pills stay hidden during peaceful exploration")

	# Combat / weapon slot context: skill row appears
	comb.active_slot = 2
	hud._process(0.1)
	assert_true(hud._skill_row_box.visible, "Skill pills appear when weapon slot is active")

	# Fading 3-line toast feed
	hud.event_lines.clear()
	for i: int in range(5):
		hud.push_log("Event line %d" % i)
	assert_eq(hud.event_lines.size(), 3, "Toast feed caps visible lines at 3")
	assert_true(hud.br_panel.visible, "Toast panel visible when log entries are active")
	for entry: Dictionary in hud._gameplay_builder._toast_entries:
		entry["remaining"] = 0.0
	hud._process(0.1)
	assert_false(hud.br_panel.visible, "Toast panel fades away to 0% screen footprint after TTL")

	# Keybind legend toggle
	assert_false(hud.controls_legend_label.visible, "Keybind legend hidden by default after tip fades")
	hud._gameplay_builder.toggle_controls_tip(hud)
	assert_true(hud.controls_legend_label.visible, "Keybind legend appears when toggled")
	hud._gameplay_builder.toggle_controls_tip(hud)
	assert_false(hud.controls_legend_label.visible, "Keybind legend hides when toggled off")

	# Cached _process updates on stat change
	prog.max_hp = 100.0
	prog.hp = 42.0
	hud._process(0.05)
	assert_eq(hud.hp_val_label.text, "42/100", "HUD updates HP label cleanly when HP changes")


func test_world_space_enemy_nameplate_culling_and_hud_exclusion() -> void:
	BillboardScript.clear_registry()
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
	vp.size = Vector2i(1280, 720)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.0, 0.0)
	cam.current = true
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 2.0, -10.0), Vector3.UP)

	var enemy_node := Node3D.new()
	enemy_node.position = Vector3(0.0, 0.0, -14.0)
	vp.add_child(enemy_node)
	var lbl: Label3D = BillboardScript.create_label("Wolf Lvl 5", Vector3(0.0, 2.0, 0.0), "enemy", Color.WHITE)
	enemy_node.add_child(lbl)
	await await_frames(2)

	# 1. Passive enemy beyond 11m and untargeted stays hidden
	BillboardScript.set_targeted_enemy(null)
	BillboardScript.set_hud_exclusion_rects([])
	BillboardScript.update_visibility_budget(cam.global_position, false, tree)
	assert_false(lbl.visible, "Untargeted passive enemy nameplate >11m stays hidden")

	# 2. Targeted enemy in center screen is visible
	BillboardScript.set_targeted_enemy(enemy_node)
	BillboardScript.update_visibility_budget(cam.global_position, false, tree)
	assert_true(lbl.visible, "Targeted enemy nameplate in clear view is visible")

	# 3. Overlapping HUD exclusion rect hides nameplate so it never draws over HUD panels
	var proj_pt: Vector2 = cam.unproject_position(lbl.global_position)
	BillboardScript.set_hud_exclusion_rects([Rect2(proj_pt - Vector2(60.0, 30.0), Vector2(120.0, 60.0))])
	BillboardScript.update_visibility_budget(cam.global_position, false, tree)
	assert_false(lbl.visible, "Nameplate overlapping HUD panel rect is hidden")

	# 4. Behind camera hides nameplate
	BillboardScript.set_hud_exclusion_rects([])
	enemy_node.position = Vector3(0.0, 0.0, 8.0)
	await await_frames(1)
	BillboardScript.update_visibility_budget(cam.global_position, false, tree)
	assert_false(lbl.visible, "Enemy nameplate behind camera is hidden")
	BillboardScript.clear_registry()


func test_credits_tab_reads_credits_json() -> void:
	var rig: Dictionary = _spawn_hud_rig(Vector2i(1280, 720))
	var hud: HUDController = rig["hud"] as HUDController
	hud.open_settings_page("credits")
	await await_frames(1)
	assert_not_null(hud._credits_body_label, "Credits label exists")
	assert_contains(hud._credits_body_label.text, "Godot Engine", "Credits viewer loads core credits from data/credits.json")
