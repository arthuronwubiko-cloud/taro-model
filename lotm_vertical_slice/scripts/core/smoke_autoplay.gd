class_name SmokeAutoplay
extends Node

## Scripted playtest bot for exported-build smoke tests (F3).
##
## Activated only by user command-line args, so players never see it:
##   ./LegendsOfTheTaros.x86_64 -- --smoke-autoplay [--smoke-seconds=60] [--smoke-shot=/tmp/shot.png]
##
## Timeline: wait for the title menu -> start the Proving Grounds tutorial -> walk with WASD and
## arrow keys, look around with relative mouse motion, jump and attack -> save a screenshot ->
## print a machine-readable summary line -> quit with exit code 0 (1 if the player never moved).

const ARG_FLAG := "--smoke-autoplay"

var main_node: Node = null
var total_seconds: float = 60.0
var screenshot_path: String = ""

var _t: float = 0.0
var _phase: int = 0
var _start_pos: Vector3 = Vector3.ZERO
var _start_yaw: float = 0.0
var _max_displacement: float = 0.0
var _yaw_changed: bool = false
var _shot_taken: bool = false
var _finished: bool = false


static func requested() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args.has(ARG_FLAG)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--smoke-seconds="):
			total_seconds = maxf(15.0, a.get_slice("=", 1).to_float())
		elif a.begins_with("--smoke-shot="):
			screenshot_path = a.get_slice("=", 1)


func _get_player() -> Node3D:
	if main_node == null or not is_instance_valid(main_node):
		return null
	var p: Variant = main_node.get("player")
	return p as Node3D


func _get_hud() -> Node:
	if main_node == null or not is_instance_valid(main_node):
		return null
	return main_node.get("hud") as Node


func _press(action: StringName, on: bool) -> void:
	if InputMap.has_action(action):
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)


func _key(code: Key, on: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = on
	Input.parse_input_event(ev)


func _click(on: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = on
	ev.position = get_viewport().get_visible_rect().size * 0.5 if get_viewport() != null else Vector2.ZERO
	Input.parse_input_event(ev)


func _mouse_look(rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.screen_relative = rel
	ev.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(ev)


func _process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	var ply := _get_player()
	if ply != null and _phase >= 2:
		_max_displacement = maxf(_max_displacement, (ply.global_position - _start_pos).length())
		if absf(ply.rotation.y - _start_yaw) > 0.01:
			_yaw_changed = true
	match _phase:
		0:
			# Give the title screen time to build (software GL is slow on CI).
			if _t >= minf(12.0, total_seconds * 0.2):
				var hud := _get_hud()
				if hud != null and hud.has_method("start_tutorial_mode"):
					hud.call("start_tutorial_mode")
					print("[SMOKE] tutorial started at %.1fs" % _t)
				_phase = 1
		1:
			if _t >= minf(20.0, total_seconds * 0.35):
				if ply != null:
					_start_pos = ply.global_position
					_start_yaw = ply.rotation.y
				_phase = 2
		2:
			var local_t := fmod(_t, 8.0)
			_press(&"move_forward", local_t < 2.0)
			_key(KEY_LEFT, local_t >= 2.0 and local_t < 3.0)
			_key(KEY_UP, local_t >= 3.0 and local_t < 4.5)
			_key(KEY_RIGHT, local_t >= 4.5 and local_t < 5.5)
			if local_t >= 5.5 and local_t < 6.5:
				_mouse_look(Vector2(18.0, -2.0))
			if local_t >= 6.5 and local_t < 6.6:
				_press(&"jump", true)
			else:
				_press(&"jump", false)
			if local_t >= 7.0 and local_t < 7.0 + delta * 1.5:
				_click(true)
			elif local_t >= 7.2 and local_t < 7.2 + delta * 1.5:
				_click(false)
			if not _shot_taken and _t >= total_seconds * 0.8:
				_take_screenshot()
			if _t >= total_seconds:
				_finish()


func _take_screenshot() -> void:
	_shot_taken = true
	if screenshot_path.is_empty():
		return
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	var img := vp.get_texture().get_image()
	if img != null:
		var err := img.save_png(screenshot_path)
		print("[SMOKE] screenshot %s (err=%d)" % [screenshot_path, err])


func _finish() -> void:
	_finished = true
	for a: StringName in [&"move_forward", &"jump"]:
		_press(a, false)
	for k: Key in [KEY_LEFT, KEY_UP, KEY_RIGHT]:
		_key(k, false)
	var moved := _max_displacement > 0.5
	var ply := _get_player()
	if ply != null and ply.get("humanoid_rig") != null and ply.get("humanoid_anim") != null:
		var hrig: HumanoidRig = ply.get("humanoid_rig") as HumanoidRig
		var hanim: HumanoidAnimator = ply.get("humanoid_anim") as HumanoidAnimator
		var li := hrig.resolve_bone_index("LeftUpperArm")
		var ang := rad_to_deg(hrig.skeleton.get_bone_rest(li).basis.get_rotation_quaternion().angle_to(hrig.skeleton.get_bone_pose_rotation(li))) if li >= 0 else -1.0
		print("[SMOKE] RIG ready=%s ext=%s clips=%d tree_active=%s arm_deg=%.1f" % [str(hanim.is_ready()), str(hrig.is_external_model_loaded()), hanim.external_clip_count, str(hanim.anim_tree != null and hanim.anim_tree.active), ang])
	print("[SMOKE] RESULT moved=%s displacement=%.2f yaw_changed=%s fps=%d" % [str(moved), _max_displacement, str(_yaw_changed), Engine.get_frames_per_second()])
	get_tree().quit(0 if moved else 1)
