extends TarosTestSuite

## Automated verification suite for Top-50 Action-RPG Combat Feel & Narrative Staging:
## 1. CombatJuiceVFX.spawn_impact_burst, spawn_parry_flash, spawn_danger_ring (creation, headless safety, auto-free)
## 2. EpicFightMotionSystem per-weapon lunge_speed, torso_twist_deg, squash_scale (sword, greatsword, spear, scythe, bow)
## 3. PlayerController dialogue camera focus framing & clean restore + combat squash/lunge hooks
## 4. EnemyEntity windup danger ring & lean-back/coil anticipation pose
## 5. DialogueAndVoiceSystem.get_npc_dialogue_choices (all 4 choice types + perfume +5% affinity boost)
## 6. HUDController branching NPC dialogue choice buttons & choice execution

const _CombatJuiceVFX := preload("res://scripts/rendering/combat_juice_vfx.gd")
const _EpicFight := preload("res://scripts/systems/epic_fight_motion_system.gd")
const _PlayerController := preload("res://scripts/entities/player_controller.gd")
const _EnemyEntity := preload("res://scripts/entities/enemy_ai.gd")
const _DialogueSys := preload("res://scripts/systems/dialogue_and_voice_system.gd")
const _LoreSys := preload("res://scripts/systems/lore_chronicle_system.gd")
const _HUDController := preload("res://scripts/ui/hud_controller.gd")


func suite_name() -> String:
	return "top50_combat_narrative"


func before_each() -> void:
	await await_frames(1)


func test_impact_burst_parry_flash_and_danger_ring_headless_and_autofree() -> void:
	assert_null(_CombatJuiceVFX.spawn_impact_burst(null, Vector3.ZERO, Color.GOLD), "null parent impact_burst returns null")
	assert_null(_CombatJuiceVFX.spawn_parry_flash(null, Vector3.ZERO), "null parent parry_flash returns null")
	assert_null(_CombatJuiceVFX.spawn_danger_ring(null, Vector3.ZERO, 3.0), "null parent danger_ring returns null")

	var host := track_child(Node3D.new()) as Node3D

	var burst: Node3D = _CombatJuiceVFX.spawn_impact_burst(host, Vector3(1.0, 1.2, 0.0), Color(1.0, 0.78, 0.25, 0.95), 9)
	assert_not_null(burst, "spawn_impact_burst creates a Node3D")
	assert_eq(String(burst.get_meta("combat_juice_kind", "")), "impact_burst", "impact_burst metadata tagged")
	assert_eq(burst.get_child_count(), 9, "impact_burst creates requested 9 shard meshes")
	var first_shard := burst.get_child(0) as MeshInstance3D
	assert_not_null(first_shard, "impact burst child is MeshInstance3D")
	var shard_mat := first_shard.material_override as StandardMaterial3D
	assert_not_null(shard_mat, "impact shard uses StandardMaterial3D")
	assert_eq(shard_mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "impact shard material is unshaded")
	assert_eq(shard_mat.blend_mode, BaseMaterial3D.BLEND_MODE_ADD, "impact shard material is additive")
	if DisplayServer.get_name() == "headless":
		assert_false(first_shard.visible, "impact shard hidden in headless mode for dummy-renderer safety")

	var parry: Node3D = _CombatJuiceVFX.spawn_parry_flash(host, Vector3(0.0, 1.4, -2.0))
	assert_not_null(parry, "spawn_parry_flash creates a Node3D")
	assert_eq(String(parry.get_meta("combat_juice_kind", "")), "parry_flash", "parry_flash metadata tagged")
	assert_eq(parry.get_child_count(), 2, "parry_flash creates gold + cyan shockwave rings")
	var gold_ring := parry.get_node_or_null("ParryGoldRing") as MeshInstance3D
	var cyan_ring := parry.get_node_or_null("ParryCyanRing") as MeshInstance3D
	assert_not_null(gold_ring, "ParryGoldRing exists")
	assert_not_null(cyan_ring, "ParryCyanRing exists")
	if DisplayServer.get_name() == "headless":
		assert_false(gold_ring.visible, "parry gold ring hidden in headless mode")
		assert_false(cyan_ring.visible, "parry cyan ring hidden in headless mode")

	var ring: Node3D = _CombatJuiceVFX.spawn_danger_ring(host, Vector3(-2.0, 0.0, 1.0), 3.4, 0.28)
	assert_not_null(ring, "spawn_danger_ring creates a Node3D")
	assert_eq(String(ring.get_meta("combat_juice_kind", "")), "danger_ring", "danger_ring metadata tagged")
	assert_approx(float(ring.get_meta("radius", 0.0)), 3.4, 0.01, "danger_ring records radius metadata")
	var border_ring := ring.get_node_or_null("DangerBorderRing") as MeshInstance3D
	var fill_disc := ring.get_node_or_null("DangerFillDisc") as MeshInstance3D
	assert_not_null(border_ring, "DangerBorderRing exists")
	assert_not_null(fill_disc, "DangerFillDisc exists")
	if DisplayServer.get_name() == "headless":
		assert_false(border_ring.visible, "danger border ring hidden in headless mode")
		assert_false(fill_disc.visible, "danger fill disc hidden in headless mode")

	await tree.create_timer(0.42).timeout
	assert_false(is_instance_valid(parry), "parry_flash auto-frees after 0.25s")
	assert_false(is_instance_valid(ring), "danger_ring auto-frees after custom 0.28s duration")
	assert_false(is_instance_valid(burst), "impact_burst auto-frees after 0.32s")


func test_epic_fight_weapon_choreography_lunge_twist_and_squash() -> void:
	var weapons: Array[String] = ["sword", "greatsword", "spear", "scythe", "bow"]
	for w in weapons:
		for step in [1, 2, 3]:
			var prof: Dictionary = _EpicFight.get_attack_profile(w, step)
			assert_true(prof.has("lunge_speed"), "%s step %d has lunge_speed" % [w, step])
			assert_true(prof.has("torso_twist_deg"), "%s step %d has torso_twist_deg" % [w, step])
			assert_true(prof.has("squash_scale"), "%s step %d has squash_scale" % [w, step])
			assert_true(prof["squash_scale"] is Vector3, "%s step %d squash_scale is Vector3" % [w, step])
			assert_gt(absf(float(prof["torso_twist_deg"])), 15.0, "%s step %d has meaningful torso twist" % [w, step])

	var sw1: Dictionary = _EpicFight.get_attack_profile("sword", 1)
	var sw2: Dictionary = _EpicFight.get_attack_profile("sword", 2)
	var sw3: Dictionary = _EpicFight.get_attack_profile("sword", 3)
	assert_gt(float(sw3["lunge_speed"]), float(sw1["lunge_speed"]), "sword finisher lunge_speed exceeds opening slash")
	assert_true(float(sw1["torso_twist_deg"]) * float(sw2["torso_twist_deg"]) < 0.0, "sword step 1 & 2 alternate torso twist direction")

	var gs1: Dictionary = _EpicFight.get_attack_profile("greatsword", 1)
	var gs_sq: Vector3 = gs1["squash_scale"] as Vector3
	assert_lt(gs_sq.y, 0.92, "greatsword heavy cleave compresses Y squash_scale strongly")
	assert_gt(gs_sq.x, 1.05, "greatsword heavy cleave widens X squash_scale")

	var sp1: Dictionary = _EpicFight.get_attack_profile("spear", 1)
	assert_gt(float(sp1["lunge_speed"]), 7.5, "spear step 1 has strong forward piercing lunge_speed")

	var sc1: Dictionary = _EpicFight.get_attack_profile("scythe", 1)
	assert_true(float(sc1["arc_deg"]) >= 190.0, "scythe step 1 has wide reaping arc (>=190 deg)")
	assert_eq(String(sc1["archetype"]), _EpicFight.ARCHETYPE_SPEAR, "scythe preserves spear archetype compatibility")

	var bw1: Dictionary = _EpicFight.get_attack_profile("bow", 1)
	assert_lt(float(bw1["lunge_speed"]), 0.0, "bow draw-hold-release has negative recoil lunge_speed")


func test_player_dialogue_camera_focus_and_restore() -> void:
	var host := track_child(Node3D.new()) as Node3D
	var player: PlayerController = _PlayerController.new()
	host.add_child(player)
	player._build_player_visuals_and_camera()
	player.ui_blocking_input = false
	player.global_position = Vector3.ZERO

	assert_false(player.is_dialogue_camera_focus_active(), "dialogue camera focus starts inactive")
	var base_arm_len: float = player.camera_distance
	var npc_pos := Vector3(0.0, 0.0, -3.5)
	player.set_dialogue_camera_focus(npc_pos)
	assert_true(player.is_dialogue_camera_focus_active(), "set_dialogue_camera_focus activates focus")

	for _i in range(25):
		player._physics_process(0.04)
	assert_gt(player._dialogue_cam_focus_blend, 0.8, "dialogue camera focus blend eases toward 1.0")
	assert_lt(player.spring_arm.spring_length, base_arm_len - 0.5, "dialogue camera zooms closer toward NPC")
	assert_lt(player.camera.fov, player.base_fov - 3.0, "dialogue camera gently narrows FOV")

	player.clear_dialogue_camera_focus()
	assert_false(player.is_dialogue_camera_focus_active(), "clear_dialogue_camera_focus deactivates focus")
	for _i in range(30):
		player._physics_process(0.04)
	assert_lt(player._dialogue_cam_focus_blend, 0.1, "dialogue camera blend cleanly restores toward 0.0")
	assert_approx(player.spring_arm.spring_length, base_arm_len, 0.25, "spring_arm length restores after dialogue")


func test_enemy_windup_coil_pose_and_danger_ring() -> void:
	var host := track_child(Node3D.new()) as Node3D
	var enemy: EnemyEntity = _EnemyEntity.new()
	host.add_child(enemy)
	enemy.setup_species("Thorn_Raptor", 6, Vector3.ZERO, null, null)

	var ring: Node3D = enemy._spawn_attack_danger_ring(3.2, 0.25)
	assert_not_null(ring, "enemy spawns ground danger ring during windup")
	assert_eq(String(ring.get_meta("combat_juice_kind", "")), "danger_ring", "spawned ring has danger_ring metadata")

	enemy.is_winding_up = true
	enemy.windup_timer = 0.35
	for _i in range(6):
		enemy._animate_creature(0.05)
	assert_lt(enemy.model_root.rotation.x, -0.05, "enemy leans back into coil anticipation pose during early windup")
	assert_lt(enemy.model_root.scale.y, enemy._model_base_scale.y, "enemy compresses Y scale during coil anticipation")

	await tree.create_timer(0.35).timeout
	assert_false(is_instance_valid(ring), "enemy windup danger ring auto-frees cleanly")


func test_npc_dialogue_choices_all_four_types_and_perfume_boost() -> void:
	var dlg: DialogueAndVoiceSystem = track_child(_DialogueSys.new()) as DialogueAndVoiceSystem
	var lore: LoreChronicleSystem = track_child(_LoreSys.new()) as LoreChronicleSystem

	var base_choices: Array[Dictionary] = dlg.get_npc_dialogue_choices("npc_merchant", lore, "")
	assert_eq(base_choices.size(), 4, "returns 4 branching dialogue choices")

	var ids: Array[String] = []
	var base_affinity_delta: int = 0
	var service_action: String = ""
	for ch in base_choices:
		var cid: String = String(ch.get("id", ""))
		ids.append(cid)
		assert_false(String(ch.get("label", "")).is_empty(), "choice %s has non-empty label" % cid)
		assert_false(String(ch.get("reply_text", "")).is_empty(), "choice %s has non-empty reply_text" % cid)
		assert_true(ch.has("affinity_delta"), "choice %s has affinity_delta" % cid)
		if cid == "affinity":
			base_affinity_delta = int(ch.get("affinity_delta", 0))
		elif cid == "service":
			service_action = String(ch.get("action", ""))
	assert_true(ids.has("lore"), "includes lore choice")
	assert_true(ids.has("service"), "includes service choice")
	assert_true(ids.has("affinity"), "includes affinity choice")
	assert_true(ids.has("leave"), "includes leave choice")
	assert_eq(service_action, "open_merchant", "merchant NPC service choice routes to open_merchant")

	# Perfume active -> +5% affinity boost reflected
	var perf_choices: Array[Dictionary] = dlg.get_npc_dialogue_choices("npc_guildmaster_voss", lore, "dawnlight_jasmine")
	var perf_affinity: Dictionary = {}
	var guild_service_action: String = ""
	for ch in perf_choices:
		if String(ch.get("id", "")) == "affinity":
			perf_affinity = ch
		elif String(ch.get("id", "")) == "service":
			guild_service_action = String(ch.get("action", ""))
	assert_eq(guild_service_action, "open_guild", "guild NPC service choice routes to open_guild")
	assert_gt(int(perf_affinity.get("affinity_delta", 0)), base_affinity_delta, "active perfume boosts affinity_delta")
	assert_true(bool(perf_affinity.get("perfume_bonus_applied", false)), "perfume_bonus_applied flag is true")
	assert_true(String(perf_affinity.get("label", "")).contains("+5%"), "perfume affinity choice label displays +5% bonus")


func test_hud_branching_dialogue_choices_ui_and_selection() -> void:
	var host := track_child(Node.new())
	var dlg: DialogueAndVoiceSystem = _DialogueSys.new()
	host.add_child(dlg)
	var player: PlayerController = _PlayerController.new()
	host.add_child(player)
	player._build_player_visuals_and_camera()

	var hud: HUDController = _HUDController.new()
	hud.dialogue_system = dlg
	hud.player = player
	hud.game_started = true
	host.add_child(hud)
	hud._build_subtitle_bar()

	hud._populate_dialogue_choices("npc_forgemaster", "Forgemaster Kaelen")
	assert_not_null(hud.subtitle_choices_box, "HUD builds DialogueChoicesContainer")
	assert_true(hud.subtitle_choices_box.visible, "DialogueChoicesContainer becomes visible for NPC dialogue")
	assert_eq(hud._dialogue_choice_buttons.size(), 4, "HUD renders 4 interactive branching choice buttons")

	var lore_res: Dictionary = hud.select_dialogue_choice("lore")
	assert_eq(String(lore_res.get("id", "")), "lore", "select_dialogue_choice('lore') resolves lore choice")
	assert_true(hud.subtitle_label.text.length() > 8, "selecting lore updates dialogue body with reply_text")

	player.set_dialogue_camera_focus(Vector3(2.0, 0.0, -3.0))
	assert_true(player.is_dialogue_camera_focus_active(), "dialogue camera focus armed before leave")
	var leave_res: Dictionary = hud.select_dialogue_choice("leave")
	assert_eq(String(leave_res.get("action", "")), "close", "leave choice triggers close action")
	assert_false(hud.subtitle_choices_box.visible, "leave choice hides DialogueChoicesContainer")
	assert_false(player.is_dialogue_camera_focus_active(), "leave choice clears player dialogue camera focus")
