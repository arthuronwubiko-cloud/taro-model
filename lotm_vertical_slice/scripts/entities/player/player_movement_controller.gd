class_name PlayerMovementController
extends RefCounted

## Handles player movement, gamepad stick/button dispatch, creative flight, ocean buoyancy,
## aim-glide, jumps/bullet-jumps, vehicle/mount syncing, and world chunk/region updates.

var _player: PlayerController

func _init(player_ref: PlayerController) -> void:
	_player = player_ref

func handle_jump_pressed() -> void:
	if _player.creative_mode:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _player._last_space_tap_ms < 320:
			_player.is_flying = not _player.is_flying
			_player.velocity.y = 0.0
			if _player.is_flying and _player.story_system:
				_player.story_system.unlock_achievement("creative_wings")
			_player.status_message.emit("Creative Flight: %s (Space=Up, Ctrl=Down, Shift=Fast)" % ("ON" if _player.is_flying else "OFF"))
			_player._last_space_tap_ms = 0
			return
		_player._last_space_tap_ms = now_ms
	if _player.is_flying:
		return
	if _player.is_grappling:
		_player.is_grappling = false
		_player._grapple_recoil_timer = 0.08
		_player._grapple_recoil_point = _player.grapple_point
		_player.velocity.y = maxf(_player.velocity.y, 10.5)
	elif _player.is_on_floor():
		if _player.is_crouching:
			var forward_dir: Vector3 = -_player.camera.global_transform.basis.z.normalized()
			var bj_mult: float = _player.skill_tree.get_bullet_jump_mult() if _player.skill_tree else 1.0
			_player.velocity = forward_dir * PlayerController.BULLET_JUMP_VELOCITY * bj_mult + Vector3(0, 6.5, 0)
			_player.trigger_fov_kick(8.0, 0.28)
			if _player.world != null and _player.is_inside_tree():
				var brass_c := Color(0.784, 0.608, 0.235, 0.90)
				var violet_c := Color(0.620, 0.400, 0.980, 0.90)
				_player.world.spawn_shockwave_ring(_player.global_position + Vector3(0.0, 0.12, 0.0), brass_c, 1.8, 0.24, Vector3.UP, violet_c, 2.2)
				_player.world.spawn_directional_sparks(_player.global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP - forward_dir * 0.5, brass_c, violet_c, 4, 0.28, 7.0, false)
			_player.status_message.emit("Bullet Jump!")
		else:
			_player.velocity.y = PlayerController.JUMP_VELOCITY

func exit_active_vehicle() -> void:
	if _player.active_vehicle.is_empty():
		return
	var vname: String = String(_player.active_vehicle["name"])
	_player.active_vehicle = {}
	_player.global_position += Vector3(2.8, 0.8, 0.0)
	_player.status_message.emit("Disembarked %s." % vname)

func exit_active_mount() -> void:
	if _player.active_mount == null or not is_instance_valid(_player.active_mount):
		_player.active_mount = null
		return
	var mname: String = _player.active_mount.species_name.replace("_", " ")
	_player.active_mount.is_mounted = false
	_player.active_mount._update_label()
	_player.active_mount = null
	_player.global_position += Vector3(2.0, 0.6, 0.0)
	_player.status_message.emit("Dismounted %s." % mname)

func handle_pad_button_pressed(button: int) -> void:
	if _player.pad_flip_bumpers_triggers:
		if button == int(JOY_BUTTON_LEFT_SHOULDER):
			if _player.pad_aim_toggle:
				_player._pad_aim_latched = not _player._pad_aim_latched
			return
		if button == int(JOY_BUTTON_RIGHT_SHOULDER):
			_player._primary_fire_or_grapple()
			return
	dispatch_pad_action(ControllerConfig.action_for_button(_player.pad_bindings, button))

func dispatch_pad_action(action: String) -> void:
	match action:
		"jump":
			handle_jump_pressed()
		"interact":
			_player._handle_interact()
		"parry":
			_player._trigger_parry_stance()
		"hotbar_prev":
			if _player.combat: _player.combat.cycle_hotbar_slot(-1, _player.progression)
		"hotbar_next":
			if _player.combat: _player.combat.cycle_hotbar_slot(1, _player.progression)
		"sprint":
			if not _player.pad_sprint_hold:
				_player._controller_sprint_toggle = not _player._controller_sprint_toggle
		"crouch":
			if _player.pad_crouch_toggle:
				_player._pad_crouch_latched = not _player._pad_crouch_latched
		"dash":
			_player._perform_blox_dash()
		"skill_z":
			_player._trigger_blox_skill("Z")
		"skill_x":
			_player._trigger_blox_skill("X")
		"skill_c":
			_player._trigger_blox_skill("C")
		"racial":
			_player._trigger_racial_ability()
		"target_lock":
			_player._toggle_target_lock()
		"torch":
			_player.toggle_torch()
		"ping":
			_player.place_ping()
		"haki_armament":
			_player._toggle_armament_from_input()
		"haki_observation":
			_player._toggle_observation_from_input()

func pad_action_held(pad_id: int, action: String) -> bool:
	var button: int = int(_player.pad_bindings.get(action, ControllerConfig.UNBOUND))
	if pad_id < 0 or button == ControllerConfig.UNBOUND:
		return false
	if _player.pad_flip_bumpers_triggers:
		if button == int(JOY_BUTTON_LEFT_SHOULDER):
			return Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > _player.pad_trigger_threshold
		if button == int(JOY_BUTTON_RIGHT_SHOULDER):
			return Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > _player.pad_trigger_threshold
	return Input.is_joy_button_pressed(pad_id, button as JoyButton)

func pad_rumble(weak: float, strong: float, duration: float) -> void:
	if _player.pad_vibration_strength <= 0.0:
		return
	var pads: PackedInt32Array = Input.get_connected_joypads()
	if pads.is_empty():
		return
	Input.start_joy_vibration(
		pads[0],
		clampf(weak * _player.pad_vibration_strength, 0.0, 1.0),
		clampf(strong * _player.pad_vibration_strength, 0.0, 1.0),
		duration
	)

func step_blocked_idle(delta: float) -> void:
	_player.velocity.x = move_toward(_player.velocity.x, 0.0, 20.0 * delta)
	_player.velocity.z = move_toward(_player.velocity.z, 0.0, 20.0 * delta)
	if not _player.is_on_floor():
		_player.velocity.y -= PlayerController.GRAVITY * delta
	_player.move_and_slide()
	if _player.humanoid_anim and _player.humanoid_rig and _player.humanoid_anim.is_ready():
		var in_preview: bool = _player.preview_camera != null and _player.preview_camera.current
		var is_mounted_ui: bool = (not _player.active_vehicle.is_empty()) or (_player.active_mount != null and is_instance_valid(_player.active_mount))
		_player.humanoid_anim.enable_ik = not in_preview and _player.is_on_floor()
		_player.humanoid_anim.update(delta, {
			"vel_local": Vector3.ZERO,
			"max_speed": PlayerController.SPRINT_SPEED,
			"on_floor": true if in_preview else _player.is_on_floor(),
			"is_flying": false,
			"is_crouching": false,
			"is_aiming": false,
			"is_seated": is_mounted_ui,
			"is_grappling": false,
			"look_yaw": 0.0,
			"look_pitch": 0.0,
			"owner_rid": _player.get_rid(),
			"world": _player.world
		})

func poll_gamepad(delta: float, cam_ctrl: PlayerCameraController) -> Dictionary:
	var pads: PackedInt32Array = Input.get_connected_joypads()
	var has_pad: bool = not pads.is_empty()
	var pad_id: int = pads[0] if has_pad else -1
	var joy_move := Vector2.ZERO
	var joy_aiming: bool = false
	if has_pad:
		var left_raw := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y))
		var right_raw := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
		if _player.pad_southpaw:
			var tmp: Vector2 = left_raw
			left_raw = right_raw
			right_raw = tmp
		joy_move = ControllerConfig.process_stick(left_raw, _player.pad_left_deadzone, _player.pad_outer_deadzone, "Linear")
		if joy_move.length() < 0.1:
			_player._controller_sprint_toggle = false

		var lt_now: bool = Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_LEFT) > _player.pad_trigger_threshold
		var r2_now: bool = Input.get_joy_axis(pad_id, JOY_AXIS_TRIGGER_RIGHT) > _player.pad_trigger_threshold
		if _player.pad_flip_bumpers_triggers:
			if lt_now and not _player._prev_lt_pressed:
				dispatch_pad_action(ControllerConfig.action_for_button(_player.pad_bindings, int(JOY_BUTTON_LEFT_SHOULDER)))
			if r2_now and not _player._prev_r2_pressed:
				dispatch_pad_action(ControllerConfig.action_for_button(_player.pad_bindings, int(JOY_BUTTON_RIGHT_SHOULDER)))
			var lb_held: bool = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_SHOULDER)
			joy_aiming = _player._pad_aim_latched if _player.pad_aim_toggle else lb_held
		else:
			if _player.pad_aim_toggle:
				if lt_now and not _player._prev_lt_pressed:
					_player._pad_aim_latched = not _player._pad_aim_latched
				joy_aiming = _player._pad_aim_latched
			else:
				joy_aiming = lt_now
			if r2_now and not _player._prev_r2_pressed:
				_player._primary_fire_or_grapple()
		_player._prev_lt_pressed = lt_now
		_player._prev_r2_pressed = r2_now
		cam_ctrl.apply_pad_look(delta, right_raw, joy_aiming)
	return {"has_pad": has_pad, "pad_id": pad_id, "joy_move": joy_move, "joy_aiming": joy_aiming}

func compute_move_input_and_speed(pad_state: Dictionary) -> Dictionary:
	var has_pad: bool = bool(pad_state["has_pad"])
	var pad_id: int = int(pad_state["pad_id"])
	var joy_move: Vector2 = pad_state["joy_move"] as Vector2
	var input_vec := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		input_vec.y -= 1.0
	if Input.is_action_pressed("move_back"):
		input_vec.y += 1.0
	if Input.is_action_pressed("move_left"):
		input_vec.x -= 1.0
	if Input.is_action_pressed("move_right"):
		input_vec.x += 1.0
	if joy_move.length() > 0.05:
		input_vec = joy_move.limit_length(1.0)
	elif _player.crossplay and _player.crossplay.virtual_move_axis.length() > 0.05:
		input_vec = _player.crossplay.virtual_move_axis

	var direction: Vector3 = (_player.transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	if _player.compass_auto_move and not _player.compass_paused and direction.length() < 0.05:
		direction = _player.compass_move_dir.normalized()
	if _player.compass_paused:
		direction = Vector3.ZERO

	var pad_crouch: bool = (_player._pad_crouch_latched if _player.pad_crouch_toggle else pad_action_held(pad_id, "crouch")) if has_pad else false
	_player.is_crouching = Input.is_action_pressed("crouch") or pad_crouch
	var pad_sprint: bool = (pad_action_held(pad_id, "sprint") if _player.pad_sprint_hold else _player._controller_sprint_toggle) if has_pad else false
	var is_sprinting: bool = (Input.is_action_pressed("sprint") or pad_sprint) and not _player.is_crouching

	var is_in_vehicle: bool = not _player.active_vehicle.is_empty()
	var is_riding_mount: bool = _player.active_mount != null and is_instance_valid(_player.active_mount)
	var is_mounted_or_vehicle: bool = is_in_vehicle or is_riding_mount
	var vehicle_speed: float = (28.0 if (is_in_vehicle and String(_player.active_vehicle["type"]) == "ship") else PlayerController.CAR_SPEED) * (_player.skill_tree.get_vehicle_speed_mult() if _player.skill_tree else 1.0)
	var mount_base: float = (_player.active_mount.mount_speed * (1.35 if is_sprinting else 1.0)) if is_riding_mount else 0.0
	var move_speed: float = ((vehicle_speed * (1.35 if is_sprinting else 1.0)) if is_in_vehicle else (mount_base if is_riding_mount else (PlayerController.CROUCH_SPEED if _player.is_crouching else (PlayerController.SPRINT_SPEED if is_sprinting else PlayerController.BASE_SPEED)))) * _player.speed_multiplier
	if not is_mounted_or_vehicle and _player.skill_tree:
		move_speed *= _player.skill_tree.get_move_speed_mult()
	if _player.racial and _player.racial.buff_remaining > 0.0:
		var rpot: float = _player.skill_tree.get_racial_potency_mult() if _player.skill_tree else 1.0
		if _player.racial.active_race == "SYLVAN_ELF":
			move_speed *= (1.0 + 0.30 * rpot)
		elif _player.racial.active_race == "MERMEN":
			move_speed *= (1.0 + 0.35 * rpot)

	return {
		"direction": direction,
		"is_sprinting": is_sprinting,
		"is_in_vehicle": is_in_vehicle,
		"is_riding_mount": is_riding_mount,
		"is_mounted_or_vehicle": is_mounted_or_vehicle,
		"move_speed": move_speed
	}

func step_locomotion(delta: float, move_ctx: Dictionary, is_aiming: bool) -> void:
	var direction: Vector3 = move_ctx["direction"] as Vector3
	var is_sprinting: bool = bool(move_ctx["is_sprinting"])
	var is_in_vehicle: bool = bool(move_ctx["is_in_vehicle"])
	var is_mounted_or_vehicle: bool = bool(move_ctx["is_mounted_or_vehicle"])
	var move_speed: float = float(move_ctx["move_speed"])

	if _player.is_flying and not is_mounted_or_vehicle:
		var fly_speed: float = (26.0 if is_sprinting else 14.0) * _player.speed_multiplier
		_player.velocity.x = move_toward(_player.velocity.x, direction.x * fly_speed, 50.0 * delta)
		_player.velocity.z = move_toward(_player.velocity.z, direction.z * fly_speed, 50.0 * delta)
		var vert: float = 0.0
		if Input.is_action_pressed("jump"):
			vert += 1.0
		if _player.is_crouching:
			vert -= 1.0
		_player.velocity.y = move_toward(_player.velocity.y, vert * fly_speed, 50.0 * delta)
		if Input.is_action_just_pressed("jump"):
			handle_jump_pressed()
		_player.move_and_slide()
		return

	if _player.world:
		var sea_y: float = _player.world.get_ocean_wave_height(_player.global_position.x, _player.global_position.z)
		if is_in_vehicle and String(_player.active_vehicle["type"]) == "ship":
			_player.global_position.y = lerpf(_player.global_position.y, sea_y + 1.35, delta * 8.0)
			_player.velocity.y = 0.0
		elif _player.global_position.y < sea_y:
			_player.velocity.y = lerpf(_player.velocity.y, (sea_y - _player.global_position.y) * 6.5, delta * 5.0)
		elif not _player.is_on_floor():
			_player.velocity.y -= PlayerController.GRAVITY * delta
	elif not _player.is_on_floor():
		_player.velocity.y -= PlayerController.GRAVITY * delta

	if _player.is_on_floor():
		_player.aim_glide_timer = _player.skill_tree.get_aim_glide_duration() if _player.skill_tree else 2.6
		_player.is_aim_gliding = false

	if Input.is_action_just_pressed("jump") and not is_in_vehicle:
		handle_jump_pressed()

	if is_aiming and not _player.is_on_floor() and not is_mounted_or_vehicle:
		if _player.is_on_wall():
			_player.velocity.y = maxf(_player.velocity.y, -0.3)
		elif _player.aim_glide_timer > 0.0 and _player.velocity.y < 0.0:
			_player.is_aim_gliding = true
			_player.aim_glide_timer -= delta
			_player.velocity.y = maxf(_player.velocity.y, _player.skill_tree.get_aim_glide_fall_speed() if _player.skill_tree else -2.4)
	else:
		_player.is_aim_gliding = false

	var air_drift: Vector3 = Vector3.ZERO
	if _player.weather_system != null and not is_mounted_or_vehicle and not _player.is_on_floor():
		air_drift = _player.weather_system.get_wind_drift_vector(true, _player.is_aim_gliding)

	if _player.is_grappling and _player.combat and _player.combat.has_any_hook() and not is_mounted_or_vehicle:
		_player._step_grapple_pull(delta, direction, air_drift)
	else:
		_player.is_grappling = false
		if _player._grapple_recoil_timer <= 0.0:
			if _player.grapple_rope != null:
				_player.grapple_rope.visible = false
			if _player._grapple_hook_head != null:
				_player._grapple_hook_head.visible = false
		var target_vx: float = (direction.x * move_speed if direction.length() > 0.05 else 0.0) + air_drift.x
		var target_vz: float = (direction.z * move_speed if direction.length() > 0.05 else 0.0) + air_drift.z
		var accel: float = 38.0 if direction.length() > 0.05 else (8.0 if not _player.is_on_floor() else 26.0)
		_player.velocity.x = move_toward(_player.velocity.x, target_vx, accel * delta)
		_player.velocity.z = move_toward(_player.velocity.z, target_vz, accel * delta)

	_player.move_and_slide()

func sync_animation_and_pose(delta: float, move_ctx: Dictionary, is_aiming: bool) -> float:
	var is_mounted_or_vehicle: bool = bool(move_ctx["is_mounted_or_vehicle"])
	var move_speed: float = float(move_ctx["move_speed"])

	if _player.humanoid_anim and _player.humanoid_rig and _player.humanoid_anim.is_ready():
		var vel_local: Vector3 = _player.global_transform.basis.inverse() * _player.velocity
		var look_pitch: float = _player.cam_pivot.rotation.x if _player.cam_pivot != null else 0.0
		_player.humanoid_anim.enable_ik = _player.is_on_floor() and not _player.is_flying and not is_mounted_or_vehicle
		_player.humanoid_anim.update(delta, {
			"vel_local": vel_local,
			"max_speed": move_speed,
			"on_floor": _player.is_on_floor(),
			"is_flying": _player.is_flying,
			"is_crouching": _player.is_crouching,
			"is_aiming": is_aiming,
			"is_seated": is_mounted_or_vehicle,
			"is_grappling": _player.is_grappling,
			"look_yaw": 0.0,
			"look_pitch": look_pitch,
			"owner_rid": _player.get_rid(),
			"world": _player.world
		})

	var shot_wtype: String = ""
	if _player.combat != null and _player.combat.active_slot == 2 and _player.combat.has_any_weapon():
		shot_wtype = String(_player.combat.get_equipped_weapon().get("type", ""))
	if shot_wtype in ["bow", "crossbow"]:
		var is_firing_shot: bool = _player._bow_draw_timer > 0.0
		var draw_amt: float = 0.0 if is_firing_shot else (0.90 if is_aiming else (0.65 if shot_wtype == "crossbow" else 0.15))
		_player._update_equipped_weapon_shot_flex(draw_amt, is_firing_shot)

	var horiz_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if horiz_speed > 0.35 and not is_mounted_or_vehicle:
		_player.walk_cycle += delta * horiz_speed * 1.15
		var swing: float = sin(_player.walk_cycle) * 0.55
		if _player.left_hip and _player.right_hip:
			_player.left_hip.rotation = Vector3(swing, _player._idle_left_hip_rot.y, _player._idle_left_hip_rot.z)
			_player.right_hip.rotation = Vector3(-swing, _player._idle_right_hip_rot.y, _player._idle_right_hip_rot.z)
		if _player.left_shoulder and _player.right_shoulder:
			_player.left_shoulder.rotation = Vector3(-swing * 0.75, _player._idle_left_shoulder_rot.y, _player._idle_left_shoulder_rot.z)
			_player.right_shoulder.rotation = Vector3(swing * 0.75, _player._idle_right_shoulder_rot.y, _player._idle_right_shoulder_rot.z)
	elif _player.left_hip and _player.right_hip and _player.left_shoulder and _player.right_shoulder and not _player.motion_active:
		_player.left_hip.rotation = _player.left_hip.rotation.lerp(_player._idle_left_hip_rot, delta * 10.0)
		_player.right_hip.rotation = _player.right_hip.rotation.lerp(_player._idle_right_hip_rot, delta * 10.0)
		_player.left_shoulder.rotation = _player.left_shoulder.rotation.lerp(_player._idle_left_shoulder_rot, delta * 10.0)
		_player.right_shoulder.rotation = _player.right_shoulder.rotation.lerp(_player._idle_right_shoulder_rot, delta * 10.0)
	return horiz_speed

func sync_mounted_entities_and_world(delta: float, move_ctx: Dictionary) -> void:
	var is_in_vehicle: bool = bool(move_ctx["is_in_vehicle"])
	var is_riding_mount: bool = bool(move_ctx["is_riding_mount"])
	if is_in_vehicle and is_instance_valid(_player.active_vehicle["node"]):
		var vnode: Node3D = _player.active_vehicle["node"] as Node3D
		var y_off: float = -0.85 if String(_player.active_vehicle["type"]) == "ship" else 0.55
		vnode.global_position = _player.global_position + Vector3(0, y_off, 0)
		vnode.rotation.y = _player.rotation.y
	if is_riding_mount:
		_player.active_mount.global_position = _player.global_position - Vector3(0.0, 0.85, 0.0)
		_player.active_mount.rotation.y = _player.rotation.y

	if _player.world:
		_player.global_position = _player.world.wrap_globe_position(_player.global_position)
		if _player.global_position.y < -40.0:
			_player.global_position.y = maxf(_player.world.get_terrain_height(_player.global_position.x, _player.global_position.z), _player.world.get_ocean_wave_height(_player.global_position.x, _player.global_position.z)) + 3.0
			_player.velocity.y = 0.0
		var cam_fwd3: Vector3 = -_player.camera.global_transform.basis.z if _player.camera != null else -_player.transform.basis.z
		_player.world.update_chunks_around(_player.global_position, Vector2(cam_fwd3.x, cam_fwd3.z), Vector2(_player.velocity.x, _player.velocity.z))
		_player._update_build_preview()
		_update_region_discovery()
		if _player.teleport_system:
			_player.teleport_system.check_proximity_waygate_discovery(_player.global_position, _player.progression)

	if _player.crossplay and _player.progression:
		_player.crossplay.broadcast_local_player_state(delta, {
			"name": _player.progression.character_name,
			"race": _player.progression.race_name,
			"pathway": _player.progression.pathway,
			"pos": _player.global_position,
			"rot_y": _player.rotation.y
		})

func _update_region_discovery() -> void:
	if _player.tutorial_system != null and _player.tutorial_system.is_active():
		return
	var new_region: String = _player.world.get_region_name(_player.global_position)
	if new_region == _player.current_region:
		return
	_player.current_region = new_region
	if not _player.world.discovered_regions.has(new_region):
		_player.world.discovered_regions[new_region] = true
		if _player.progression:
			_player.progression.add_xp(30)
			_player.progression.gold_pounds += 15
			_player.progression.stats_changed.emit()
		_player.status_message.emit("DISCOVERED REGION: %s (+30 XP, +15g)" % new_region)
		if _player.story_system:
			_player.story_system.record_biome_visit(new_region, _player.progression)
			if new_region == "Tinkertown Clockwork District" and _player.dialogue_system and not _player.story_system.seen_cutscenes.has("tinkertown_arrival"):
				_player.story_system.seen_cutscenes["tinkertown_arrival"] = true
				_player.dialogue_system.play_cutscene("tinkertown_arrival")
	else:
		_player.status_message.emit("Entered %s" % new_region)
