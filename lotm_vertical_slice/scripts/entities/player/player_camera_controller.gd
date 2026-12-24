class_name PlayerCameraController
extends RefCounted

## Handles player camera perspective, mouse/gamepad look, aim assist, FOV kicks, spring-arm offsets,
## head-bob, camera shake, and camera raycasting.

var _player: PlayerController

func _init(player_ref: PlayerController) -> void:
	_player = player_ref

func set_camera_perspective(mode: int) -> void:
	_player.camera_perspective = clampi(mode, 0, 2)
	if _player.avatar_root and (_player.preview_camera == null or not _player.preview_camera.current):
		_player.avatar_root.visible = (_player.camera_perspective != PlayerController.CameraPerspective.FIRST_PERSON)
	if _player.cam_pivot:
		_player.cam_pivot.rotation.y = PI if _player.camera_perspective == PlayerController.CameraPerspective.THIRD_PERSON_FRONT else 0.0
	var names: Array[String] = ["First-Person View", "Third-Person Back View", "Third-Person Front View"]
	_player.status_message.emit("Camera [F5]: %s" % names[_player.camera_perspective])

func cycle_camera_perspective() -> void:
	set_camera_perspective((_player.camera_perspective + 1) % 3)

func trigger_camera_shake(strength: float, duration: float) -> void:
	if not _player.camera_shake_enabled:
		return
	_player.camera_shake_strength = maxf(_player.camera_shake_strength, clampf(strength, 0.0, 1.5))
	_player.camera_shake_timer = maxf(_player.camera_shake_timer, clampf(duration, 0.03, 0.35))

func trigger_fov_kick(degrees: float, duration: float = 0.25) -> void:
	if _player.reduced_motion:
		return
	_player._fov_impulse_deg = maxf(_player._fov_impulse_deg, clampf(degrees, 0.0, 12.0))
	_player._fov_impulse_duration = maxf(0.08, duration)
	_player._fov_impulse_timer = _player._fov_impulse_duration

func update_shake(delta: float) -> void:
	if _player.camera_shake_timer > 0.0:
		_player.camera_shake_timer = maxf(0.0, _player.camera_shake_timer - delta)
		if _player.camera:
			_player.camera.position = Vector3(
				randf_range(-_player.camera_shake_strength, _player.camera_shake_strength) * 0.08,
				randf_range(-_player.camera_shake_strength, _player.camera_shake_strength) * 0.06,
				0.0
			)
	elif _player.camera:
		_player.camera.position = _player.camera.position.lerp(Vector3.ZERO, delta * 18.0)

func find_aim_assist_target(max_dist: float = 32.0, cone_deg: float = 9.0) -> Node3D:
	if _player.camera == null or _player.get_tree() == null:
		return null
	var fwd: Vector3 = -_player.camera.global_transform.basis.z
	var best: Node3D = null
	var best_dot: float = cos(deg_to_rad(cone_deg))
	for node in _player.get_tree().get_nodes_in_group("enemies"):
		if node is Node3D:
			var n3: Node3D = node as Node3D
			var to: Vector3 = (n3.global_position + Vector3(0, 1.0, 0)) - _player.camera.global_position
			var d: float = to.length()
			if d < 0.5 or d > max_dist:
				continue
			var dot: float = fwd.dot(to / d)
			if dot > best_dot:
				best_dot = dot
				best = n3
	return best

func apply_pad_look(delta: float, right_raw: Vector2, joy_aiming: bool) -> void:
	var look: Vector2 = ControllerConfig.process_stick(right_raw, _player.pad_right_deadzone, _player.pad_outer_deadzone, _player.pad_response_curve)
	if look.length() <= 0.0 and not (joy_aiming and _player.pad_aim_assist_strength > 0.0):
		return
	var speed: float = _player.controller_look_speed * (_player.pad_ads_sens if joy_aiming else 1.0)
	var assist_target: Node3D = find_aim_assist_target() if _player.pad_aim_assist_strength > 0.0 else null
	if assist_target:
		speed *= 1.0 - 0.45 * _player.pad_aim_assist_strength
	var x_sign: float = 1.0 if _player.pad_invert_x else -1.0
	var y_sign: float = 1.0 if _player.pad_invert_y else -1.0
	_player.rotate_y(look.x * x_sign * speed * _player.pad_look_sens_x * delta)
	_player.cam_pivot.rotate_x(look.y * y_sign * speed * _player.pad_look_sens_y * delta)
	_player.cam_pivot.rotation.x = clampf(_player.cam_pivot.rotation.x, -1.25, 1.15)
	if assist_target and joy_aiming:
		var fwd: Vector3 = -_player.camera.global_transform.basis.z
		var to: Vector3 = assist_target.global_position - _player.camera.global_position
		var flat_fwd := Vector3(fwd.x, 0.0, fwd.z)
		var flat_to := Vector3(to.x, 0.0, to.z)
		if flat_fwd.length_squared() > 0.001 and flat_to.length_squared() > 0.001:
			var yaw_err: float = flat_fwd.normalized().signed_angle_to(flat_to.normalized(), Vector3.UP)
			_player.rotate_y(clampf(yaw_err, -0.25, 0.25) * _player.pad_aim_assist_strength * 3.0 * delta)

func update_fov_and_spring_arm(delta: float, is_aiming: bool) -> void:
	var impulse_boost: float = 0.0
	if _player._fov_impulse_timer > 0.0:
		_player._fov_impulse_timer = maxf(0.0, _player._fov_impulse_timer - delta)
		impulse_boost = _player._fov_impulse_deg * (_player._fov_impulse_timer / maxf(_player._fov_impulse_duration, 0.01))
		if _player._fov_impulse_timer <= 0.0:
			_player._fov_impulse_deg = 0.0
	if _player.is_grappling and not is_aiming and not _player.reduced_motion:
		var grapple_vel_ratio: float = clampf(_player.velocity.length() / 28.0, 0.0, 1.0)
		_player._grapple_fov_kick = lerpf(_player._grapple_fov_kick, lerpf(6.0, 10.0, grapple_vel_ratio), delta * 10.0)
	else:
		_player._grapple_fov_kick = move_toward(_player._grapple_fov_kick, 0.0, 40.0 * delta)
	var speed_fov_boost: float = 0.0
	if not _player.reduced_motion and not is_aiming:
		var speed_ratio: float = clampf((_player.velocity.length() - PlayerController.SPRINT_SPEED) / 18.0, 0.0, 1.0)
		speed_fov_boost = maxf(_player._grapple_fov_kick, maxf(impulse_boost, speed_ratio * 4.5))
	elif _player.reduced_motion:
		_player._grapple_fov_kick = 0.0
		_player._fov_impulse_timer = 0.0
		_player._fov_impulse_deg = 0.0
	var target_fov: float = clampf(_player.base_fov - 25.0, 40.0, 85.0) if is_aiming else clampf(_player.base_fov + speed_fov_boost, 55.0, 120.0)
	if _player.camera != null:
		_player.camera.fov = lerpf(_player.camera.fov, target_fov, delta * (12.0 if not _player.is_grappling else 10.0))
	var target_arm_len: float = 0.0
	var target_arm_x: float = 0.0
	if _player.camera_perspective == PlayerController.CameraPerspective.FIRST_PERSON:
		target_arm_len = 0.0
		target_arm_x = 0.0
	elif _player.camera_perspective == PlayerController.CameraPerspective.THIRD_PERSON_FRONT:
		target_arm_len = clampf(_player.camera_distance * 0.92, 2.4, 7.0)
		target_arm_x = 0.0
	else:
		target_arm_len = clampf(_player.camera_distance * 0.52, 1.8, 3.6) if is_aiming else _player.camera_distance
		var side_sign: float = 1.0 if _player.camera_shoulder_offset >= 0.0 else -1.0
		target_arm_x = (_player.camera_shoulder_offset + side_sign * 0.25) if is_aiming else _player.camera_shoulder_offset
	if _player.spring_arm != null:
		_player.spring_arm.spring_length = lerpf(_player.spring_arm.spring_length, target_arm_len, delta * 12.0)
		_player.spring_arm.position.x = lerpf(_player.spring_arm.position.x, target_arm_x, delta * 12.0)

func update_head_bob(delta: float, horiz_speed: float, is_mounted_or_vehicle: bool) -> void:
	if _player.cam_pivot == null:
		return
	var bob_target: float = _player._cam_base_y
	if not _player.reduced_motion and _player.camera_bob_strength > 0.01 and horiz_speed > 0.35 and _player.is_on_floor() and not is_mounted_or_vehicle:
		bob_target += sin(_player.walk_cycle * 2.0) * 0.055 * _player.camera_bob_strength
	_player.cam_pivot.position.y = lerpf(_player.cam_pivot.position.y, bob_target, delta * 12.0)

func raycast_from_camera(max_dist: float) -> Dictionary:
	if _player.camera == null or _player.get_world_3d() == null:
		return {}
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var origin: Vector3 = _player.camera.global_position
	var target: Vector3 = origin + (-_player.camera.global_transform.basis.z * max_dist)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [_player.get_rid()]
	return space.intersect_ray(query)


const ROBLOX_ARROW_TURN_SPEED: float = 2.25 # rad/s for Left/Right Arrow yaw
const ROBLOX_KEY_ZOOM_SPEED: float = 7.5   # m/s while holding I / O
const ROBLOX_WHEEL_ZOOM_STEP: float = 0.75 # m per scroll wheel notch
const ROBLOX_MIN_ZOOM: float = 0.0
const ROBLOX_MAX_ZOOM: float = 12.0
const ROBLOX_FIRST_PERSON_THRESHOLD: float = 0.35


func apply_roblox_keyboard_camera(delta: float) -> void:
	var yaw_dir: float = 0.0
	if InputMap.has_action("camera_rotate_left") and Input.is_action_pressed("camera_rotate_left"):
		yaw_dir += 1.0
	if InputMap.has_action("camera_rotate_right") and Input.is_action_pressed("camera_rotate_right"):
		yaw_dir -= 1.0
	if absf(yaw_dir) > 0.01:
		var x_sign: float = -1.0 if _player.invert_x else 1.0
		_player.rotate_y(yaw_dir * x_sign * ROBLOX_ARROW_TURN_SPEED * delta)
	var zoom_dir: float = 0.0
	if InputMap.has_action("camera_zoom_in") and Input.is_action_pressed("camera_zoom_in"):
		zoom_dir -= 1.0
	if InputMap.has_action("camera_zoom_out") and Input.is_action_pressed("camera_zoom_out"):
		zoom_dir += 1.0
	if absf(zoom_dir) > 0.01:
		adjust_roblox_zoom(zoom_dir * ROBLOX_KEY_ZOOM_SPEED * delta)


func adjust_roblox_zoom(delta_dist: float) -> void:
	_player.camera_distance = clampf(_player.camera_distance + delta_dist, ROBLOX_MIN_ZOOM, ROBLOX_MAX_ZOOM)
	if _player.camera_distance <= ROBLOX_FIRST_PERSON_THRESHOLD:
		if _player.camera_perspective != PlayerController.CameraPerspective.FIRST_PERSON:
			_player.camera_perspective = PlayerController.CameraPerspective.FIRST_PERSON
			if _player.avatar_root and (_player.preview_camera == null or not _player.preview_camera.current):
				_player.avatar_root.visible = false
	else:
		if _player.camera_perspective == PlayerController.CameraPerspective.FIRST_PERSON:
			_player.camera_perspective = PlayerController.CameraPerspective.THIRD_PERSON_BACK
			if _player.avatar_root and (_player.preview_camera == null or not _player.preview_camera.current):
				_player.avatar_root.visible = true


func toggle_shift_lock() -> void:
	if not _player.shift_lock_enabled:
		return
	_player.shift_lock_active = not _player.shift_lock_active
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _player.shift_lock_active else Input.MOUSE_MODE_VISIBLE)
	_player.status_message.emit(
		"Shift Lock: ON (Camera Locked)" if _player.shift_lock_active
		else "Shift Lock: OFF (Free Cursor — Hold Right-Click to orbit, Left Shift/Alt to re-lock)"
	)


func handle_roblox_mouse_button(event: InputEventMouseButton) -> bool:
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			if _player.build_mode_active:
				_player.call("_dismantle_at_cursor")
		else:
			if not _player.shift_lock_active:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return true
	if not event.pressed:
		return false
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.alt_pressed and _player.combat:
				_player.combat.cycle_hotbar_slot(-1, _player.progression)
			else:
				adjust_roblox_zoom(-ROBLOX_WHEEL_ZOOM_STEP)
			return true
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.alt_pressed and _player.combat:
				_player.combat.cycle_hotbar_slot(1, _player.progression)
			else:
				adjust_roblox_zoom(ROBLOX_WHEEL_ZOOM_STEP)
			return true
		MOUSE_BUTTON_LEFT:
			if _player.build_mode_active:
				_player.call("_apply_build_tool")
			else:
				_player.call("_primary_fire_or_grapple")
			return true
		MOUSE_BUTTON_MIDDLE:
			_player.call("_toggle_target_lock")
			return true
	return false

