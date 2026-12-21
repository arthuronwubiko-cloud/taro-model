extends TarosTestSuite

const TutorialSys := preload("res://scripts/systems/tutorial_mode_system.gd")
const ProvingGrounds := preload("res://scripts/world/tutorial_proving_grounds.gd")
const TutorialOverlay := preload("res://scripts/ui/tutorial_hud_overlay.gd")


func suite_name() -> String:
	return "tutorial_mode"


class MockSettings:
	extends Node
	var tutorial_completed: bool = false
	var save_count: int = 0

	func save_settings() -> void:
		save_count += 1


class MockDialogue:
	extends Node
	var calls: Array[Dictionary] = []

	func play_npc_interaction_voice(npc_id: String, role: String, event_type: String) -> bool:
		calls.append({"npc_id": npc_id, "role": role, "event_type": event_type})
		return true


func test_strict_gating_blocks_bypass_and_premature_graduation() -> void:
	var sys := TutorialSys.new()
	var settings := MockSettings.new()
	root.add_child(sys)
	root.add_child(settings)
	sys.setup(settings)
	sys.start_tutorial(true)

	assert_true(sys.is_active(), "tutorial is active after start")
	assert_eq(sys.get_current_stage_index(), 0, "starts at stage 0")
	assert_eq(sys.get_current_stage_id(), "movement", "stage 0 id is movement")
	assert_true(sys.can_enter_stage(0), "can enter stage 0")
	assert_false(sys.can_enter_stage(1), "cannot skip to stage 1")
	assert_false(sys.can_enter_stage(4), "cannot skip to stage 4")
	assert_false(sys.can_enter_main_world(), "cannot enter main world before completing tutorial")

	for b in range(5):
		assert_true(sys.is_barrier_locked(b), "barrier %d starts locked" % b)

	# Attempt out-of-order stage actions — must be rejected!
	assert_false(sys.record_sprint(), "sprint rejected while in stage 0")
	assert_false(sys.record_melee_hit(), "melee hit rejected while in stage 0")
	assert_false(sys.record_grapple_hook(), "grapple rejected while in stage 0")
	assert_false(sys.record_item_crafted("Iron Blade"), "craft rejected while in stage 0")
	assert_false(sys.try_advance_stage(), "cannot force-advance incomplete stage 0")
	assert_false(sys.try_graduate(), "cannot force-graduate before completing all 5 stages")
	assert_false(settings.tutorial_completed, "persistence flag stays false")

	# Insufficient look delta (< 25 deg) must not complete look_around
	assert_false(sys.record_look_delta(15.0), "15 deg look is below 25 deg threshold")
	assert_false(sys.is_step_complete(0, "look_around"), "look_around still incomplete at 15 deg")
	assert_true(sys.record_look_delta(12.0), "accumulated 27 deg completes look_around")
	assert_true(sys.is_step_complete(0, "look_around"), "look_around complete at 27 deg")

	settings.free()
	sys.free()


func test_full_five_stage_progression_barriers_voice_and_persistence() -> void:
	var sys := TutorialSys.new()
	var settings := MockSettings.new()
	var dialogue := MockDialogue.new()
	var grounds := ProvingGrounds.new()
	var overlay := TutorialOverlay.new()
	root.add_child(sys)
	root.add_child(settings)
	root.add_child(dialogue)
	root.add_child(grounds)
	root.add_child(overlay)

	var unlocked_barriers: Array[int] = []
	var graduated_flags: Array[bool] = []
	sys.barrier_unlocked.connect(func(idx: int) -> void: unlocked_barriers.append(idx))
	sys.tutorial_graduated.connect(func(skipped: bool) -> void: graduated_flags.append(skipped))

	sys.setup(settings, dialogue)
	grounds.bind_tutorial_system(sys)
	overlay.bind_tutorial_system(sys)
	sys.start_tutorial(true)

	assert_eq(grounds.get_barrier_count(), 5, "proving grounds builds 5 barrier gates")
	assert_true(grounds.is_barrier_collision_enabled(0), "barrier 0 collider enabled initially")
	assert_true(grounds.is_barrier_collision_enabled(4), "graduation gate collider enabled initially")

	# Stage 1: Movement
	assert_true(sys.record_look_delta(28.0), "look completed")
	assert_true(sys.record_movement("forward"), "forward ring completed")
	assert_true(sys.record_movement("back"), "back ring completed")
	assert_true(sys.record_movement("left"), "strafe ring completed")
	assert_eq(sys.get_current_stage_index(), 1, "advanced to stage 1 (mobility)")
	assert_false(sys.is_barrier_locked(0), "barrier 0 unlocked")
	assert_false(grounds.is_barrier_collision_enabled(0), "barrier 0 collider disabled after unlock")
	assert_true(sys.is_barrier_locked(1), "barrier 1 still locked")

	# Stage 2: Mobility
	assert_true(sys.record_sprint(), "sprint completed")
	assert_true(sys.record_jump_vault(), "jump vault completed")
	assert_true(sys.record_dodge_roll(), "dodge roll completed")
	assert_eq(sys.get_current_stage_index(), 2, "advanced to stage 2 (combat)")
	assert_false(sys.is_barrier_locked(1), "barrier 1 unlocked")

	# Stage 3: Combat
	assert_true(sys.record_weapon_equipped(), "weapon equip completed")
	sys.record_melee_hit()
	sys.record_melee_hit()
	assert_false(sys.is_step_complete(2, "melee_combo_3"), "2 hits insufficient for 3-hit combo")
	assert_true(sys.record_melee_hit(), "3rd melee hit completes combo step")
	assert_true(sys.record_ranged_target_hit(), "ranged target ring hit completed")
	assert_true(sys.record_timed_parry(), "timed parry completed")
	assert_eq(sys.get_current_stage_index(), 3, "advanced to stage 3 (powers)")
	assert_false(sys.is_barrier_locked(2), "barrier 2 unlocked")

	# Stage 4: Powers
	assert_true(sys.record_grapple_hook(), "grapple hook completed")
	assert_true(sys.record_active_skill_cast("Z"), "active skill cast completed")
	assert_eq(sys.get_current_stage_index(), 4, "advanced to stage 4 (world_craft)")
	assert_false(sys.is_barrier_locked(3), "barrier 3 unlocked")

	# Stage 5: World & Craft (Instructor interaction voice!)
	assert_true(sys.record_instructor_interact(), "instructor talk completed")
	assert_eq(dialogue.calls.size(), 1, "instructor interaction triggered voice call once")
	assert_eq(String(dialogue.calls[0]["event_type"]), "greet", "instructor voice event is greet")
	assert_true(sys.was_instructor_voiced_ok(), "instructor voice reported success")
	assert_true(sys.record_ore_harvested(), "ore harvest completed")
	sys.record_workshop_opened()
	assert_true(sys.is_workshop_opened(), "workshop opened flag set")
	assert_true(sys.record_item_crafted("Starter Lantern"), "craft starter item completed")

	# Graduation assertions
	assert_true(sys.is_graduated(), "tutorial graduated after all 5 stages")
	assert_false(sys.was_skipped(), "graduation was not skipped")
	assert_true(sys.can_enter_main_world(), "main world unlocked after graduation")
	assert_false(grounds.is_barrier_collision_enabled(4), "golden graduation gate collider disabled")
	assert_true(settings.tutorial_completed, "tutorial_completed persisted to SettingsSystem")
	assert_eq(settings.save_count, 1, "save_settings called once on graduation")
	assert_eq(unlocked_barriers.size(), 5, "all 5 barrier_unlocked signals emitted")
	assert_eq(graduated_flags.size(), 1, "tutorial_graduated emitted once")
	assert_false(graduated_flags[0], "tutorial_graduated(skipped=false)")

	overlay.free()
	free_mesh_instances_recursive(grounds)
	grounds.free()
	dialogue.free()
	settings.free()
	sys.free()


func test_skip_and_replay_and_hud_preview_snapshot() -> void:
	var sys := TutorialSys.new()
	var settings := MockSettings.new()
	var overlay := TutorialOverlay.new()
	root.add_child(sys)
	root.add_child(settings)
	root.add_child(overlay)

	sys.setup(settings)
	overlay.bind_tutorial_system(sys)
	sys.start_tutorial(true)

	# Skip path
	sys.skip_tutorial(true)
	assert_true(sys.is_graduated(), "skip marks graduated")
	assert_true(sys.was_skipped(), "skip flag set")
	assert_true(sys.can_enter_main_world(), "skip unlocks main world")
	assert_true(settings.tutorial_completed, "skip persists tutorial_completed")

	# Replay path resets strict gating
	sys.replay_tutorial()
	assert_true(sys.is_active(), "replay re-activates tutorial")
	assert_false(sys.is_graduated(), "replay clears graduated")
	assert_false(sys.was_skipped(), "replay clears skipped")
	assert_eq(sys.get_current_stage_index(), 0, "replay resets to stage 0")
	assert_true(sys.is_barrier_locked(0), "replay re-locks barrier 0")
	assert_false(sys.can_enter_main_world(), "replay re-locks main world")

	# Preview snapshot for Xvfb renders
	overlay.show_preview_snapshot(2)
	assert_true(overlay.visible, "preview snapshot makes overlay visible")
	assert_eq(sys.get_current_stage_index(), 2, "preview snapshot advances cleanly to stage 2")

	overlay.free()
	settings.free()
	sys.free()
