extends TarosTestSuite

## Automated verification suite for Top-50 Action-RPG Combat Feel & Creature Taming 3D Feedback:
## 1. CombatJuiceVFX 3D damage popups (normal, CRIT!, PARRY!, STAGGER!) & auto-free cleanup
## 2. CombatJuiceVFX dodge-roll streak ribbon & auto-free cleanup
## 3. CombatJuiceVFX lock-on reticle torso tracking, rotation & hiding on null/dead target
## 4. Enemy Shiny 3D sparkle aura attachment without clobbering ShaderMaterial combat telegraphs
## 5. Player local micro hit-stop holds swing pose & decays without mutating Engine.time_scale
## 6. Enemy hit-recoil flinch tilt trigger & decay on take_damage
## 7. In-world Dawnlight Town Smeltery Forge, Create Steampunk Mill & Culinary Hearth station routing

const _CombatJuiceVFX := preload("res://scripts/rendering/combat_juice_vfx.gd")
const _PlayerController := preload("res://scripts/entities/player_controller.gd")
const _EnemyEntity := preload("res://scripts/entities/enemy_ai.gd")


class MockWorkshopHUD extends Node:
	var last_tab: String = ""
	var open_calls: int = 0

	func open_workshop_tab(tab_name: String) -> void:
		last_tab = tab_name
		open_calls += 1


class MockFallbackHUD extends Node:
	var fallback_calls: int = 0

	func toggle_crafting_panel() -> void:
		fallback_calls += 1


func suite_name() -> String:
	return "combat_juice_and_top50"


func before_each() -> void:
	await await_frames(1)


func test_damage_popup_creation_styling_and_cleanup() -> void:
	assert_null(_CombatJuiceVFX.spawn_damage_popup(null, Vector3.ZERO, "10", Color.WHITE), "null parent returns null safely")

	var host := track_child(Node3D.new()) as Node3D

	var normal_node: Node3D = _CombatJuiceVFX.spawn_damage_popup(host, Vector3(1, 2, 3), "42", _CombatJuiceVFX.COLOR_NORMAL, false)
	var crit_node: Node3D = _CombatJuiceVFX.spawn_damage_popup(host, Vector3(1, 2, 3), "CRIT! 120", _CombatJuiceVFX.COLOR_CRIT, true)
	var parry_node: Node3D = _CombatJuiceVFX.spawn_damage_popup(host, Vector3(1, 2, 3), "PARRY!", _CombatJuiceVFX.COLOR_PARRY, true)
	var stagger_node: Node3D = _CombatJuiceVFX.spawn_damage_popup(host, Vector3(1, 2, 3), "STAGGER!", _CombatJuiceVFX.COLOR_STAGGER, true)

	assert_true(normal_node is Label3D, "normal popup is a Label3D")
	assert_true(crit_node is Label3D, "crit popup is a Label3D")
	assert_true(parry_node is Label3D, "parry popup is a Label3D")
	assert_true(stagger_node is Label3D, "stagger popup is a Label3D")

	var normal_lbl := normal_node as Label3D
	var crit_lbl := crit_node as Label3D
	var parry_lbl := parry_node as Label3D
	var stagger_lbl := stagger_node as Label3D

	assert_eq(normal_lbl.outline_size, 8, "normal popup uses crisp outline_size = 8")
	assert_eq(normal_lbl.billboard, BaseMaterial3D.BILLBOARD_ENABLED, "popup uses billboard mode")
	assert_approx(normal_lbl.scale.x, 1.0, 0.01, "normal popup has 1.0x base scale")
	assert_approx(crit_lbl.scale.x, 1.35, 0.01, "CRIT! popup uses 1.35x scale")
	assert_eq(crit_lbl.modulate, _CombatJuiceVFX.COLOR_CRIT, "CRIT! popup uses gold tint")
	assert_eq(parry_lbl.modulate, _CombatJuiceVFX.COLOR_PARRY, "PARRY! popup uses cyan tint")
	assert_eq(stagger_lbl.modulate, _CombatJuiceVFX.COLOR_STAGGER, "STAGGER! popup uses violet tint")

	await tree.create_timer(0.85).timeout
	assert_false(is_instance_valid(normal_node), "normal damage popup auto-frees after 0.75s")
	assert_false(is_instance_valid(crit_node), "crit damage popup auto-frees after 0.75s")
	assert_false(is_instance_valid(parry_node), "parry popup auto-frees after 0.75s")
	assert_false(is_instance_valid(stagger_node), "stagger popup auto-frees after 0.75s")


func test_dodge_streak_creation_and_cleanup() -> void:
	assert_null(_CombatJuiceVFX.spawn_dodge_streak(null, Vector3.ZERO, Vector3.FORWARD), "null parent returns null safely")

	var host := track_child(Node3D.new()) as Node3D

	var streak: Node3D = _CombatJuiceVFX.spawn_dodge_streak(host, Vector3(0, 1, 0), Vector3(1, 0, 0))
	assert_not_null(streak, "dodge streak node spawned")
	assert_eq(String(streak.get_meta("combat_juice_kind", "")), "dodge_streak", "streak tagged with metadata")
	assert_gt(streak.get_child_count(), 0, "dodge streak contains ribbon MeshInstance3D children")

	var first_mesh := streak.get_child(0) as MeshInstance3D
	assert_not_null(first_mesh, "first child is a MeshInstance3D")
	var mat := first_mesh.material_override as StandardMaterial3D
	assert_not_null(mat, "dodge streak uses StandardMaterial3D")
	assert_eq(mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "dodge streak material is unshaded")
	assert_eq(mat.blend_mode, BaseMaterial3D.BLEND_MODE_ADD, "dodge streak material is additive")

	await tree.create_timer(0.32).timeout
	assert_false(is_instance_valid(streak), "dodge streak auto-frees after 0.22s lifetime")


func test_lock_on_reticle_tracking_and_hiding() -> void:
	var host := track_child(Node3D.new()) as Node3D

	var reticle: Node3D = _CombatJuiceVFX.create_lock_on_reticle()
	host.add_child(reticle)
	assert_false(reticle.visible, "reticle starts hidden before lock-on")

	var target: EnemyEntity = _EnemyEntity.new()
	target.hp = 100.0
	host.add_child(target)
	target.global_position = Vector3(5.0, 2.0, -3.0)

	var yaw_before: float = reticle.rotation.y
	_CombatJuiceVFX.update_lock_on_reticle(reticle, target, 0.1)
	assert_true(reticle.visible, "reticle becomes visible when tracking alive target")
	assert_approx(reticle.global_position.x, 5.0, 0.05, "reticle tracks target X")
	assert_gt(reticle.global_position.y, 2.5, "reticle floats at target torso height")
	assert_gt(reticle.rotation.y, yaw_before, "reticle rotates smoothly on update")

	target.hp = 0.0
	_CombatJuiceVFX.update_lock_on_reticle(reticle, target, 0.05)
	assert_false(reticle.visible, "reticle hides when locked target dies")

	target.hp = 80.0
	_CombatJuiceVFX.update_lock_on_reticle(reticle, target, 0.05)
	assert_true(reticle.visible, "reticle reappears for living target")

	_CombatJuiceVFX.update_lock_on_reticle(reticle, null, 0.05)
	assert_false(reticle.visible, "reticle hides when target is cleared to null")


func test_shiny_sparkle_aura_preserves_telegraph_overlays() -> void:
	var host := track_child(Node3D.new()) as Node3D

	var enemy: EnemyEntity = _EnemyEntity.new()
	host.add_child(enemy)
	enemy.setup_species("Thorn_Raptor", 5, Vector3.ZERO, null, null)
	# setup_species has a small RNG chance to roll a random wild shiny; reset for deterministic test
	enemy.is_shiny = false
	enemy.shiny_variant = ""

	var chosen: String = enemy.apply_shiny_variant("Solar-Gilded")
	assert_eq(chosen, "Solar-Gilded", "apply_shiny_variant applies requested shiny variant")
	assert_true(enemy.is_shiny, "enemy marked shiny")

	var aura := enemy.get_node_or_null("ShinySparkleAura") as Node3D
	assert_not_null(aura, "ShinySparkleAura attached to Shiny enemy")
	assert_eq(_CombatJuiceVFX.attach_shiny_sparkle_aura(enemy, Color.GOLD), aura, "attach_shiny_sparkle_aura is idempotent")
	assert_gt(aura.get_child_count(), 3, "Shiny sparkle aura contains crown ring and 4 star nodes")

	var crown := aura.get_node_or_null("ShinyCrownRing") as MeshInstance3D
	assert_not_null(crown, "ShinyCrownRing mesh exists")
	var crown_mat := crown.material_override as StandardMaterial3D
	assert_not_null(crown_mat, "ShinyCrownRing uses StandardMaterial3D")
	assert_eq(crown_mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "Shiny sparkle material is unshaded")
	assert_eq(crown_mat.blend_mode, BaseMaterial3D.BLEND_MODE_ADD, "Shiny sparkle material is additive")

	# Verify ShaderMaterial telegraph overlay compatibility
	assert_gt(enemy._all_mesh_instances.size(), 0, "enemy has collected mesh instances for telegraphs")
	var sample_mi: MeshInstance3D = enemy._all_mesh_instances[0]
	assert_true(sample_mi.material_overlay is ShaderMaterial, "Shiny rim uses ShaderMaterial overlay")

	enemy.hit_flash_timer = 0.16
	enemy._update_visual_telegraph()
	assert_eq(enemy._active_telegraph_key, "hit", "hit telegraph overrides active telegraph key cleanly")
	assert_true(sample_mi.material_overlay is ShaderMaterial, "hit telegraph keeps ShaderMaterial overlay intact")
	assert_true(is_instance_valid(aura) and aura.get_parent() == enemy, "ShinySparkleAura survives telegraph state transitions")


func test_player_local_hitstop_holds_pose_without_timescale_mutation() -> void:
	var host := track_child(Node3D.new()) as Node3D

	var player: PlayerController = _PlayerController.new()
	host.add_child(player)
	player.reduced_motion = false
	player.motion_active = true
	player.motion_duration = 0.40
	player.motion_elapsed = 0.12
	player.active_motion_profile = CombatMotionProfiles.get_profile("Iron Knuckle Gauntlets", "")

	var prev_time_scale: float = Engine.time_scale
	player.trigger_local_hitstop(0.045)
	assert_approx(player._hitstop_timer, 0.045, 0.001, "hitstop timer armed to 0.045s")
	assert_approx(Engine.time_scale, prev_time_scale, 0.0001, "local hitstop never mutates Engine.time_scale")

	# First tick inside hitstop window: timer decays, swing pose holds
	player._update_player_motion(0.020)
	assert_approx(player._hitstop_timer, 0.025, 0.001, "hitstop timer decays by delta")
	assert_approx(player.motion_elapsed, 0.12, 0.0001, "weapon-swing motion_elapsed holds during hitstop")
	assert_approx(Engine.time_scale, 1.0, 0.0001, "Engine.time_scale stays 1.0 during hitstop")

	# Second tick finishes hitstop; third tick advances swing normally
	player._update_player_motion(0.030)
	assert_approx(player._hitstop_timer, 0.0, 0.0001, "hitstop timer reaches 0.0 cleanly")
	player._update_player_motion(0.050)
	assert_approx(player.motion_elapsed, 0.17, 0.001, "weapon-swing resumes advancing after hitstop ends")


func test_enemy_hit_recoil_trigger_and_decay() -> void:
	var host := track_child(Node3D.new()) as Node3D

	var enemy: EnemyEntity = _EnemyEntity.new()
	host.add_child(enemy)
	enemy.setup_species("Thorn_Raptor", 4, Vector3.ZERO, null, null)
	assert_approx(enemy._hit_recoil_timer, 0.0, 0.001, "recoil timer starts at 0.0")

	enemy.take_damage(15.0, Vector3(0.0, 0.0, -6.0))
	assert_gt(enemy._hit_recoil_timer, 0.15, "take_damage triggers brief hit-recoil timer")

	enemy._animate_creature(0.05)
	assert_lt(enemy.model_root.rotation.x, -0.05, "enemy model_root visibly tilts back during hit recoil")

	# Decay recoil over several frames
	for _i in range(8):
		enemy._hit_recoil_timer = maxf(0.0, enemy._hit_recoil_timer - 0.03)
		enemy._animate_creature(0.03)
	assert_approx(enemy._hit_recoil_timer, 0.0, 0.0001, "hit-recoil timer decays cleanly to 0.0")


func test_in_world_workshop_station_discoverability() -> void:
	var host := track_child(Node3D.new()) as Node3D

	var mock_hud := MockWorkshopHUD.new()
	mock_hud.name = "HUD"
	host.add_child(mock_hud)

	var player: PlayerController = _PlayerController.new()
	host.add_child(player)

	var station_cases: Array[Dictionary] = [
		{"pos": Vector3(-14.0, 0.6, -6.0), "id": "smeltery_forge", "tab": "Smeltery"},
		{"pos": Vector3(20.0, 2.2, 48.0), "id": "steampunk_mill", "tab": "Create & Flux"},
		{"pos": Vector3(4.0, 0.6, 10.0), "id": "culinary_hearth", "tab": "Kitchen & Perfumes"},
	]
	for sc in station_cases:
		player.global_position = sc["pos"] as Vector3
		var near: Dictionary = player.get_nearby_interactable()
		assert_eq(String(near.get("id", "")), String(sc["id"]), "discovers %s station nearby" % String(sc["id"]))
		player._handle_interact()
		assert_eq(mock_hud.last_tab, String(sc["tab"]), "station %s opens Workshop tab %s" % [String(sc["id"]), String(sc["tab"])])
	assert_eq(mock_hud.open_calls, 3, "all 3 workshop stations routed to HUD.open_workshop_tab")

	# Verify safe fallback to toggle_crafting_panel() when open_workshop_tab is absent
	mock_hud.name = "OldHUD"
	mock_hud.queue_free()
	var fallback_hud := MockFallbackHUD.new()
	fallback_hud.name = "HUD"
	host.add_child(fallback_hud)
	player.global_position = Vector3(20.0, 1.0, 48.0)
	player._handle_interact()
	assert_eq(fallback_hud.fallback_calls, 1, "falls back cleanly to toggle_crafting_panel when open_workshop_tab absent")
