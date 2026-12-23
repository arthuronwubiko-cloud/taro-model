class_name HumanoidAnimator
extends Node

## Biomechanical skeletal animation controller built on Godot 4.3 AnimationPlayer +
## AnimationTree (BlendSpace2D locomotion, StateMachine states, upper-body Aim Blend2,
## upper-body OneShot combat/parry transitions), Analytical 2-Bone Leg IK + Ground
## Raycasting, and distributed Spine/Chest/Neck/Head Look-At.

var rig: HumanoidRig
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var _sm_playback: AnimationNodeStateMachinePlayback

var enable_ik: bool = true
var enable_look_at: bool = true

var _blend_pos: Vector2 = Vector2.ZERO
var _crouch_blend: float = 0.0
var _aim_blend: float = 0.0
var _smooth_yaw: float = 0.0
var _smooth_pitch: float = 0.0
var _hip_y_offset: float = 0.0
var _land_timer: float = 0.0
var _dodge_timer: float = 0.0
var _hit_timer: float = 0.0
var _is_dead: bool = false
var _prev_state: String = "Ground"
var _skel_prefix: String = "Skeleton3D"
var external_clip_count: int = 0
var _look_at_base_q: Dictionary = {} # bone_idx -> Quaternion
var _look_at_written_q: Dictionary = {} # bone_idx -> Quaternion
var _has_look_at_offset: bool = false
var _hips_base_pos: Vector3 = Vector3.ZERO
var _hips_written_pos: Vector3 = Vector3.ZERO
var _has_hips_ik_offset: bool = false
var _proc_base_rot: Dictionary = {} # bone_idx -> Quaternion
var _proc_written_rot: Dictionary = {} # bone_idx -> Quaternion
var _proc_base_pos: Dictionary = {} # bone_idx -> Vector3
var _proc_written_pos: Dictionary = {} # bone_idx -> Vector3
var epic_fight_motion: EpicFightMotionSystem = null
var last_epic_fight_offsets: Dictionary = {}

# Universal character-space <-> skeleton-space mapping (handles Quaternius PI flip & Vault 1.72x scale)
var _char_to_skel_basis: Basis = Basis.IDENTITY
var _skel_to_char_basis: Basis = Basis.IDENTITY
var _skel_unit_scale: float = 1.0
var _proc_time: float = 0.0
var _finger_chains: Dictionary = {"left": [], "right": []}
var _bound_rig: HumanoidRig = null
var _prev_state_name: String = ""

# VR full-body procedural stepping state (world-space foot planting)
var _vr_foot_init: bool = false
var _vr_foot_l_world: Vector3 = Vector3.ZERO
var _vr_foot_r_world: Vector3 = Vector3.ZERO
var _vr_step_active_side: int = 0 # 0=none, -1=left, +1=right
var _vr_step_t: float = 0.0
var _vr_step_from: Vector3 = Vector3.ZERO
var _vr_step_to: Vector3 = Vector3.ZERO
var _vr_hip_drop_smooth: float = 0.0
var _vr_last_hips_pose_pos: Vector3 = Vector3.ZERO
var _vr_active: bool = false
var last_vr_ik_state: Dictionary = {}

const PREFERRED_ALIASES: Dictionary = {
	"walk_fwd": "walk_loop",
	"aim_stance": "pistol_idle_loop",
	"dodge_roll": "roll",
	"run_fwd": "sprint_loop"
}

const EXT_CLIP_ALIASES: Dictionary = {
	"walk": "walk_fwd",
	"walk_formal": "walk_fwd",
	"walk_forward": "walk_fwd",
	"walk_backward": "walk_back",
	"strafe_left": "walk_left",
	"strafe_right": "walk_right",
	"jog_fwd": "run_fwd",
	"run": "run_fwd",
	"run_forward": "run_fwd",
	"sprint": "run_fwd",
	"run_backward": "run_back",
	"crouch_fwd": "crouch_walk",
	"jump_start": "jump_rise",
	"jump": "fall_loop",
	"fall": "fall_loop",
	"falling": "fall_loop",
	"jump_land": "land_recover",
	"land": "land_recover",
	"dodge": "dodge_roll",
	"roll": "dodge_roll",
	"sword_dash": "dodge_roll",
	"sword_regular_a": "combo_1",
	"sword_attack": "combo_1",
	"attack_1": "combo_1",
	"attack1": "combo_1",
	"sword_regular_b": "combo_2",
	"attack_2": "combo_2",
	"attack2": "combo_2",
	"sword_regular_c": "combo_3",
	"attack_3": "combo_3",
	"attack3": "combo_3",
	"sword_block": "parry_guard",
	"parry": "parry_guard",
	"block": "parry_guard",
	"pistol_aim_neutral": "aim_stance",
	"pistol_idle": "aim_stance",
	"pistol_shoot": "spell_shoot",
	"aim": "aim_stance",
	"sitting_idle": "seated",
	"sit": "seated",
	"hit_chest": "hit",
	"hit_knockback": "hit",
	"hit_head": "hit",
	"death01": "death",
	"spell_simple_shoot": "spell_shoot",
	"punch_jab": "combo_1",
	"punch_cross": "combo_2",
	"idle_foldarms": "npc_fold_arms",
	"idle_talking": "npc_talking"
}

const LOOPING_CLIPS: Array[String] = [
	"idle", "walk_fwd", "walk_back", "walk_left", "walk_right",
	"run_fwd", "run_back", "run_left", "run_right",
	"crouch_idle", "crouch_walk", "fall_loop", "aim_stance", "seated",
	"npc_fold_arms", "npc_talking"
]

const ALL_CLIP_NAMES: Array[String] = [
	"idle", "walk_fwd", "walk_back", "walk_left", "walk_right",
	"run_fwd", "run_back", "run_left", "run_right",
	"crouch_idle", "crouch_walk",
	"jump_rise", "fall_loop", "land_recover", "dodge_roll",
	"combo_1", "combo_2", "combo_3", "parry_guard",
	"hit", "death", "spell_shoot", "interact",
	"aim_stance", "seated", "npc_fold_arms", "npc_talking"
]

func _find_bone(canonical: String) -> int:
	if rig != null:
		return rig.resolve_bone_index(canonical)
	if skeleton != null:
		return skeleton.find_bone(canonical)
	return -1

func _bone_track_path(canonical: String) -> NodePath:
	var bname := rig.resolve_bone_name(canonical) if rig != null else canonical
	return NodePath(_skel_prefix + ":" + bname)

func _match_external_clip_name(raw_name: String) -> String:
	var short := raw_name.get_slice("/", raw_name.get_slice_count("/") - 1).to_lower().strip_edges()
	short = short.replace(" ", "_").replace("-", "_")
	if short.ends_with("_armature"):
		short = short.substr(0, short.length() - 9)
	if short.ends_with("_loop"):
		short = short.substr(0, short.length() - 5)
	if short in ALL_CLIP_NAMES:
		return short
	if EXT_CLIP_ALIASES.has(short):
		return String(EXT_CLIP_ALIASES[short])
	return ""

func _retarget_track_path(old_path: NodePath) -> NodePath:
	var s := String(old_path)
	var first_colon := s.find(":")
	if first_colon < 0:
		return old_path
	var raw_bone := s.substr(first_colon + 1)
	if raw_bone.is_empty():
		return old_path
	if skeleton != null and skeleton.find_bone(raw_bone) >= 0:
		return NodePath(_skel_prefix + ":" + raw_bone)
	var canon := HumanoidRig.canonical_from_bone_name(raw_bone)
	var target_bone := rig.resolve_bone_name(canon) if rig != null else canon
	if skeleton != null and skeleton.find_bone(target_bone) < 0 and skeleton.find_bone(raw_bone) >= 0:
		target_bone = raw_bone
	return NodePath(_skel_prefix + ":" + target_bone)

func _ingest_anim_player_clips(src_player: AnimationPlayer, lib: AnimationLibrary, src_skel: Skeleton3D = null) -> void:
	if src_player == null or lib == null:
		return
	var ingested: Dictionary = {}
	var ingested_exact: Dictionary = {}
	var ingested_pref: Dictionary = {}
	var hip_pos_scale: float = 1.0
	if src_skel != null and skeleton != null and src_skel != skeleton:
		var s_hip_idx := src_skel.find_bone("pelvis")
		if s_hip_idx < 0:
			s_hip_idx = src_skel.find_bone("Hips")
		var d_hip_idx := _find_bone("Hips")
		if s_hip_idx >= 0 and d_hip_idx >= 0:
			var s_hy := absf(src_skel.get_bone_global_rest(s_hip_idx).origin.y)
			var d_hy := absf(skeleton.get_bone_global_rest(d_hip_idx).origin.y)
			if s_hy > 0.2 and d_hy > 0.2:
				hip_pos_scale = clampf(d_hy / s_hy, 0.35, 2.0)

	for anim_name in src_player.get_animation_list():
		var raw_s := String(anim_name)
		var target_clip := _match_external_clip_name(raw_s)
		if target_clip.is_empty():
			continue
		var raw_low := raw_s.get_slice("/", raw_s.get_slice_count("/") - 1).to_lower().strip_edges().replace(" ", "_").replace("-", "_")
		var short_s := raw_low
		if short_s.ends_with("_armature"):
			short_s = short_s.substr(0, short_s.length() - 9)
		if short_s.ends_with("_loop"):
			short_s = short_s.substr(0, short_s.length() - 5)
		var is_exact := short_s in ALL_CLIP_NAMES
		var pref_raw := String(PREFERRED_ALIASES.get(target_clip, ""))
		var is_preferred := (not pref_raw.is_empty() and (raw_low == pref_raw or raw_low == pref_raw + "_armature"))
		if ingested_pref.has(target_clip) and not is_preferred:
			continue
		if ingested_exact.has(target_clip) and not is_exact and not is_preferred:
			continue
		var src_anim := src_player.get_animation(anim_name)
		if src_anim == null:
			continue
		var dup := src_anim.duplicate(true) as Animation
		if dup == null:
			continue
		var seen_tracks: Dictionary = {}
		var tracks_to_remove: Array[int] = []
		for tr_i in range(dup.get_track_count()):
			var tr_t := dup.track_get_type(tr_i)
			if tr_t == Animation.TYPE_ROTATION_3D or tr_t == Animation.TYPE_POSITION_3D or tr_t == Animation.TYPE_SCALE_3D:
				var old_p := dup.track_get_path(tr_i)
				var old_s := String(old_p)
				var colon_idx := old_s.find(":")
				var raw_bone := old_s.substr(colon_idx + 1) if colon_idx >= 0 else ""
				var new_p := _retarget_track_path(old_p)
				var new_s := String(new_p)
				var new_colon := new_s.find(":")
				var target_bone := new_s.substr(new_colon + 1) if new_colon >= 0 else ""
				# Prevent duplicate bone tracks (e.g. spine_02 + spine_03 both mapping to Chest on Vault Models).
				var dedup_key := "%d:%s" % [int(tr_t), new_s]
				if seen_tracks.has(dedup_key):
					tracks_to_remove.append(tr_i)
					continue
				seen_tracks[dedup_key] = true
				dup.track_set_path(tr_i, new_p)

				if src_skel != null and skeleton != null and src_skel != skeleton and not raw_bone.is_empty() and not target_bone.is_empty():
					var s_idx := src_skel.find_bone(raw_bone)
					var d_idx := skeleton.find_bone(target_bone)
					if s_idx >= 0 and d_idx >= 0:
						var s_p_idx := src_skel.get_bone_parent(s_idx)
						var d_p_idx := skeleton.get_bone_parent(d_idx)
						var s_p_basis := src_skel.get_bone_global_rest(s_p_idx).basis.orthonormalized() if s_p_idx >= 0 else Basis.IDENTITY
						var d_p_basis := skeleton.get_bone_global_rest(d_p_idx).basis.orthonormalized() if d_p_idx >= 0 else Basis.IDENTITY
						var s_p_glob := s_p_basis.get_rotation_quaternion()
						var d_p_glob := d_p_basis.get_rotation_quaternion()
						var s_rest := src_skel.get_bone_rest(s_idx)
						var d_rest := skeleton.get_bone_rest(d_idx)
						var s_local_q := s_rest.basis.orthonormalized().get_rotation_quaternion()
						var d_local_q := d_rest.basis.orthonormalized().get_rotation_quaternion()
						var is_ext_rig: bool = rig != null and rig.is_external_model_loaded()
						if tr_t == Animation.TYPE_ROTATION_3D and is_ext_rig:
							# Parent-consistent limb-axis retargeting: strips A-pose vs T-pose rest-angle offsets
							# on arm chains so A-pose characters (Vault Models) never double-fold arms into hips.
							var q_p_roll := _compute_retarget_roll_offset(src_skel, s_p_idx, skeleton, d_p_idx)
							var q_c_roll := _compute_retarget_roll_offset(src_skel, s_idx, skeleton, d_idx)
							if q_p_roll.angle_to(Quaternion.IDENTITY) > 0.01 or q_c_roll.angle_to(Quaternion.IDENTITY) > 0.01:
								var q_p_roll_inv := q_p_roll.inverse()
								var kc_ext := dup.track_get_key_count(tr_i)
								for ki in range(kc_ext):
									var q_src_ext: Quaternion = dup.track_get_key_value(tr_i, ki)
									var q_dst_ext: Quaternion = (q_p_roll_inv * q_src_ext * q_c_roll).normalized()
									dup.track_set_key_value(tr_i, ki, q_dst_ext)
						elif tr_t == Animation.TYPE_ROTATION_3D and (s_p_glob.angle_to(d_p_glob) > 0.02 or s_local_q.angle_to(d_local_q) > 0.02):
							var s_local_inv := s_local_q.inverse()
							var s_p_inv := s_p_glob.inverse()
							var d_p_inv := d_p_glob.inverse()
							var kc := dup.track_get_key_count(tr_i)
							for ki in range(kc):
								var q_src: Quaternion = dup.track_get_key_value(tr_i, ki)
								var q_delta_skel: Quaternion = s_p_glob * (q_src * s_local_inv) * s_p_inv
								var q_dst: Quaternion = (d_p_inv * q_delta_skel * d_p_glob * d_local_q).normalized()
								dup.track_set_key_value(tr_i, ki, q_dst)
						elif tr_t == Animation.TYPE_POSITION_3D and (s_p_glob.angle_to(d_p_glob) > 0.15 or absf(hip_pos_scale - 1.0) > 0.05):
							var d_p_inv_pos := d_p_glob.inverse()
							var kc_p := dup.track_get_key_count(tr_i)
							for ki in range(kc_p):
								var p_src: Vector3 = dup.track_get_key_value(tr_i, ki)
								var p_delta_skel: Vector3 = (s_p_glob * (p_src - s_rest.origin)) * hip_pos_scale
								var p_dst: Vector3 = d_rest.origin + d_p_inv_pos * p_delta_skel
								dup.track_set_key_value(tr_i, ki, p_dst)
		for ri in range(tracks_to_remove.size() - 1, -1, -1):
			dup.remove_track(tracks_to_remove[ri])
		if target_clip in LOOPING_CLIPS:
			dup.loop_mode = Animation.LOOP_LINEAR
		else:
			dup.loop_mode = Animation.LOOP_NONE
		if lib.has_animation(target_clip):
			lib.remove_animation(target_clip)
		lib.add_animation(target_clip, dup)
		ingested[target_clip] = true
		if is_exact:
			ingested_exact[target_clip] = true
		if is_preferred:
			ingested_pref[target_clip] = true
		external_clip_count += 1

	# Fill directional locomotion aliases if external pack only shipped forward walk/run
	if ingested.has("walk_fwd"):
		for dir_clip in ["walk_back", "walk_left", "walk_right"]:
			if not ingested.has(dir_clip):
				var wdup := lib.get_animation("walk_fwd").duplicate(true) as Animation
				if wdup:
					wdup.loop_mode = Animation.LOOP_LINEAR
					if lib.has_animation(dir_clip):
						lib.remove_animation(dir_clip)
					lib.add_animation(dir_clip, wdup)
	if ingested.has("run_fwd"):
		for rdir_clip in ["run_back", "run_left", "run_right"]:
			if not ingested.has(rdir_clip):
				var rdup := lib.get_animation("run_fwd").duplicate(true) as Animation
				if rdup:
					rdup.loop_mode = Animation.LOOP_LINEAR
					if lib.has_animation(rdir_clip):
						lib.remove_animation(rdir_clip)
					lib.add_animation(rdir_clip, rdup)

const _ARM_RETARGET_CANONICALS: Array[String] = [
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"
]

static func _compute_retarget_roll_offset(src_skel: Skeleton3D, s_idx: int, dst_skel: Skeleton3D, d_idx: int) -> Quaternion:
	if s_idx < 0 or d_idx < 0:
		return Quaternion.IDENTITY
	var s_b := src_skel.get_bone_global_rest(s_idx).basis.orthonormalized()
	var d_b := dst_skel.get_bone_global_rest(d_idx).basis.orthonormalized()
	var s_q := s_b.get_rotation_quaternion()
	var d_q := d_b.get_rotation_quaternion()
	var canon := HumanoidRig.canonical_from_bone_name(dst_skel.get_bone_name(d_idx))
	if canon in _ARM_RETARGET_CANONICALS:
		var dir_s := s_b.y.normalized()
		var dir_d := d_b.y.normalized()
		if dir_s.length_squared() > 0.5 and dir_d.length_squared() > 0.5 and dir_s.dot(dir_d) > -0.999:
			var q_pose_diff := Quaternion(dir_s, dir_d).normalized()
			var s_aligned := (q_pose_diff * s_q).normalized()
			return (s_aligned.inverse() * d_q).normalized()
	return (s_q.inverse() * d_q).normalized()

func _find_anim_player_recursive(n: Node) -> AnimationPlayer:
	return NodeUtils.find_anim_player_recursive(n)

func _merge_external_animations(lib: AnimationLibrary) -> void:
	external_clip_count = 0
	if rig != null and rig.get_external_anim_player() != null:
		_ingest_anim_player_clips(rig.get_external_anim_player(), lib, skeleton)
	if rig == null or not rig.is_external_model_loaded():
		return
	for shared_anim_path in [
		"res://assets/third_party/characters/ual_animations.glb",
		"res://assets/models/animations/humanoid.glb"
	]:
		var inst: Node = GlbAssetLibrary.instantiate_path(shared_anim_path)
		if inst != null:
			var ext_ap := _find_anim_player_recursive(inst)
			var ext_skel := NodeUtils.find_skeleton_recursive(inst)
			if ext_ap != null:
				_ingest_anim_player_clips(ext_ap, lib, ext_skel)
			NodeUtils.clear_meshes_recursive(inst)
			inst.free()
			if external_clip_count > 0:
				break

func _cache_rig_frame() -> void:
	_skel_to_char_basis = Basis.IDENTITY
	_char_to_skel_basis = Basis.IDENTITY
	_skel_unit_scale = 1.0
	_finger_chains = {"left": [], "right": []}
	if rig == null or not is_instance_valid(rig) or skeleton == null or not is_instance_valid(skeleton):
		return
	var r2s: Transform3D = rig.get_rig_to_skeleton_transform()
	var sc: Vector3 = r2s.basis.get_scale()
	_skel_unit_scale = maxf(0.05, sc.y)
	_skel_to_char_basis = r2s.basis.orthonormalized()
	_char_to_skel_basis = _skel_to_char_basis.inverse()
	_finger_chains = rig.resolve_finger_chains()

func _on_rig_skeleton_changed(_new_skel: Skeleton3D) -> void:
	rebind_to_rig()

func bind(target_rig: HumanoidRig) -> void:
	if _bound_rig != null and is_instance_valid(_bound_rig) and _bound_rig != target_rig:
		var old_cb := Callable(self, "_on_rig_skeleton_changed")
		if _bound_rig.has_signal("skeleton_changed") and _bound_rig.is_connected("skeleton_changed", old_cb):
			_bound_rig.disconnect("skeleton_changed", old_cb)
	rig = target_rig
	_bound_rig = target_rig
	if rig == null:
		return
	var cb := Callable(self, "_on_rig_skeleton_changed")
	if rig.has_signal("skeleton_changed") and not rig.is_connected("skeleton_changed", cb):
		rig.connect("skeleton_changed", cb)
	if anim_player != null and is_instance_valid(anim_player):
		if anim_player.get_parent():
			anim_player.get_parent().remove_child(anim_player)
		anim_player.queue_free()
		anim_player = null
	if anim_tree != null and is_instance_valid(anim_tree):
		anim_tree.active = false
		if anim_tree.get_parent():
			anim_tree.get_parent().remove_child(anim_tree)
		anim_tree.queue_free()
		anim_tree = null
	_sm_playback = null

	skeleton = rig.skeleton
	_skel_prefix = rig.get_skeleton_track_prefix()
	_cache_rig_frame()

	anim_player = AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	rig.add_child(anim_player)
	anim_player.root_node = NodePath("..")

	var lib := _build_animation_library()
	_merge_external_animations(lib)
	anim_player.add_animation_library("", lib)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	rig.add_child(anim_tree)
	anim_tree.root_node = NodePath("..")
	anim_tree.anim_player = NodePath("../AnimationPlayer")
	anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim_tree.tree_root = _build_blend_tree()
	anim_tree.active = true
	_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback != null:
		_sm_playback.start("Ground")
	_prev_state = "Ground"
	reset_look_at_cache()

func reset_look_at_cache() -> void:
	_look_at_base_q.clear()
	_look_at_written_q.clear()
	_has_look_at_offset = false
	_hips_base_pos = Vector3.ZERO
	_hips_written_pos = Vector3.ZERO
	_has_hips_ik_offset = false
	_hip_y_offset = 0.0
	_smooth_yaw = 0.0
	_smooth_pitch = 0.0
	_vr_foot_init = false
	_vr_step_active_side = 0
	_vr_step_t = 0.0
	_vr_hip_drop_smooth = 0.0
	_proc_base_rot.clear()
	_proc_written_rot.clear()
	_proc_base_pos.clear()
	_proc_written_pos.clear()

func rebind_to_rig() -> void:
	if rig != null and is_instance_valid(rig):
		bind(rig)

func is_ready() -> bool:
	return (
		rig != null
		and is_instance_valid(rig)
		and skeleton != null
		and is_instance_valid(skeleton)
		and skeleton == rig.skeleton
		and anim_tree != null
		and is_instance_valid(anim_tree)
		and anim_tree.is_inside_tree()
	)

func trigger_combo(step: int) -> void:
	if anim_tree == null or _is_dead:
		return
	var req := "combo_%d" % clampi(step, 1, 3)
	anim_tree.set("parameters/action_select/transition_request", req)
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_parry() -> void:
	if anim_tree == null or _is_dead:
		return
	anim_tree.set("parameters/action_select/transition_request", "parry_guard")
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_spell() -> void:
	if anim_tree == null or _is_dead:
		return
	anim_tree.set("parameters/action_select/transition_request", "spell_shoot")
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_interact() -> void:
	if anim_tree == null or _is_dead:
		return
	anim_tree.set("parameters/action_select/transition_request", "interact")
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_hit() -> void:
	_hit_timer = 0.28
	if anim_tree == null or _is_dead:
		return
	anim_tree.set("parameters/action_select/transition_request", "hit")
	anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_death() -> void:
	_is_dead = true
	_restore_procedural_base_poses()
	_restore_look_at_base_poses()
	_smooth_yaw = 0.0
	_smooth_pitch = 0.0
	if anim_tree != null:
		anim_tree.set("parameters/action_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		anim_tree.set("parameters/aim_blend/blend_amount", 0.0)
	if _sm_playback == null and anim_tree != null:
		_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback:
		_sm_playback.travel("Death")
		_prev_state = "Death"

func clear_death() -> void:
	_is_dead = false
	_restore_procedural_base_poses()
	reset_look_at_cache()
	if _sm_playback == null and anim_tree != null:
		_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback:
		_sm_playback.travel("Ground")
		_prev_state = "Ground"

func trigger_dodge() -> void:
	_dodge_timer = 0.36
	if _sm_playback == null and anim_tree != null:
		_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback and not _is_dead:
		_sm_playback.travel("Dodge")

func trigger_land() -> void:
	_land_timer = 0.22
	if _sm_playback == null and anim_tree != null:
		_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback and not _is_dead:
		_sm_playback.travel("Land")

func update(delta: float, state: Dictionary) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	if skeleton == null or not is_instance_valid(skeleton) or skeleton != rig.skeleton:
		rebind_to_rig()
		if skeleton == null or not is_instance_valid(skeleton) or anim_tree == null:
			return
	if anim_tree == null or not is_instance_valid(anim_tree):
		return
	var d := clampf(delta, 0.0, 0.05)
	_proc_time += d
	_restore_procedural_base_poses()

	var vel_local: Vector3 = state.get("vel_local", Vector3.ZERO)
	var max_speed := maxf(1.0, float(state.get("max_speed", 12.2)))
	var on_floor := bool(state.get("on_floor", true))
	var is_flying := bool(state.get("is_flying", false))
	var is_swimming := bool(state.get("is_swimming", false))
	var is_aim_gliding := bool(state.get("is_aim_gliding", false))
	var is_crouching := bool(state.get("is_crouching", false))
	var is_aiming := bool(state.get("is_aiming", false))
	var is_seated := bool(state.get("is_seated", false))
	var is_grappling := bool(state.get("is_grappling", false))
	var look_yaw := float(state.get("look_yaw", 0.0))
	var look_pitch := float(state.get("look_pitch", 0.0))
	var owner_rid: RID = state.get("owner_rid", RID())
	var world_ref: WorldManager = state.get("world", null) as WorldManager
	var vr_pose_var: Variant = state.get("vr_pose", {})
	var vr_pose: Dictionary = (vr_pose_var as Dictionary) if (vr_pose_var is Dictionary) else {}
	var vr_on: bool = bool(vr_pose.get("active", false))

	_land_timer = maxf(0.0, _land_timer - d)
	_dodge_timer = maxf(0.0, _dodge_timer - d)
	_hit_timer = maxf(0.0, _hit_timer - d)

	# Determine StateMachine state
	var is_dead_state := _is_dead or bool(state.get("is_dead", false))
	var target_state := "Ground"
	if is_dead_state:
		target_state = "Death"
	elif is_seated:
		target_state = "Seated"
	elif _dodge_timer > 0.0:
		target_state = "Dodge"
	elif not on_floor and not is_flying and not is_swimming:
		target_state = "JumpRise" if (vel_local.y > 0.6 or is_grappling) else "Fall"
	elif _land_timer > 0.0 and Vector2(vel_local.x, vel_local.z).length() < 3.5:
		target_state = "Land"
	elif is_crouching:
		target_state = "Crouch"
	_prev_state_name = target_state

	if _sm_playback == null and anim_tree != null:
		_sm_playback = anim_tree.get("parameters/locomotion/playback") as AnimationNodeStateMachinePlayback
	if _sm_playback and target_state != _prev_state:
		_sm_playback.travel(target_state)
		_prev_state = target_state

	# BlendSpace2D coordinates: x = strafe (-1 left .. +1 right), y = forward (+1 fwd .. -1 back)
	var target_bp := Vector2(
		clampf(vel_local.x / max_speed, -1.0, 1.0),
		clampf(-vel_local.z / max_speed, -1.0, 1.0)
	)
	if Vector2(vel_local.x, vel_local.z).length() < 0.25:
		target_bp = Vector2.ZERO
	_blend_pos = _blend_pos.lerp(target_bp, clampf(d * 12.0, 0.0, 1.0))
	anim_tree.set("parameters/locomotion/Ground/blend_position", _blend_pos)

	var crouch_speed := clampf(Vector2(vel_local.x, vel_local.z).length() / 4.8, 0.0, 1.0)
	_crouch_blend = lerpf(_crouch_blend, crouch_speed, clampf(d * 10.0, 0.0, 1.0))
	anim_tree.set("parameters/locomotion/Crouch/blend_position", _crouch_blend)

	var target_aim := 1.0 if (is_aiming and not is_seated and _dodge_timer <= 0.0 and not is_dead_state and not vr_on) else 0.0
	_aim_blend = lerpf(_aim_blend, target_aim, clampf(d * 14.0, 0.0, 1.0))
	anim_tree.set("parameters/aim_blend/blend_amount", _aim_blend)

	# Advance AnimationTree manually inside tree, then layer universal procedural articulation + IK
	if anim_tree.is_inside_tree() and anim_tree.active:
		anim_tree.advance(d)
	elif anim_tree.active:
		anim_tree.advance(d)

	if vr_on and not is_dead_state:
		_vr_active = true
		apply_vr_full_body_ik(d, vr_pose, owner_rid, world_ref)
		return
	elif _vr_active:
		_vr_active = false
		_vr_foot_init = false

	# Desktop / NPC full-body procedural articulation layer (works across ALL 26 GLBs + fallback!)
	if not is_dead_state:
		_apply_procedural_full_body_articulation(d, vel_local, max_speed, on_floor, is_flying, is_swimming, is_aim_gliding, is_crouching, is_seated, is_grappling, state.get("grapple_point", Vector3.ZERO) as Vector3)

	if enable_ik and on_floor and not is_seated and not is_flying and not is_swimming and _dodge_timer <= 0.0 and not is_dead_state:
		_solve_foot_ik_and_pelvis(d, owner_rid, world_ref)
	else:
		_hip_y_offset = lerpf(_hip_y_offset, 0.0, clampf(d * 10.0, 0.0, 1.0))
		if _has_hips_ik_offset:
			_restore_hips_ik_base_pos()

	if enable_look_at and not is_seated and _dodge_timer <= 0.0 and not is_dead_state:
		_apply_upper_body_look_at(d, look_yaw, look_pitch)
	elif _has_look_at_offset:
		_restore_look_at_base_poses()

	if epic_fight_motion != null and is_instance_valid(epic_fight_motion) and not is_seated and not is_dead_state:
		_apply_epic_fight_pose_offsets()

func set_epic_fight_motion(ef: EpicFightMotionSystem) -> void:
	epic_fight_motion = ef

func _begin_proc_rot_edit(idx: int) -> void:
	if skeleton == null or not is_instance_valid(skeleton) or idx < 0 or idx >= skeleton.get_bone_count():
		return
	if not _proc_base_rot.has(idx):
		_proc_base_rot[idx] = skeleton.get_bone_pose_rotation(idx)

func _end_proc_rot_edit(idx: int, final_q: Quaternion) -> void:
	if idx >= 0:
		_proc_written_rot[idx] = final_q

func _begin_proc_pos_edit(idx: int) -> void:
	if skeleton == null or not is_instance_valid(skeleton) or idx < 0 or idx >= skeleton.get_bone_count():
		return
	if not _proc_base_pos.has(idx):
		_proc_base_pos[idx] = skeleton.get_bone_pose_position(idx)

func _end_proc_pos_edit(idx: int, final_p: Vector3) -> void:
	if idx >= 0:
		_proc_written_pos[idx] = final_p

func _restore_procedural_base_poses() -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		_proc_base_rot.clear()
		_proc_written_rot.clear()
		_proc_base_pos.clear()
		_proc_written_pos.clear()
		return
	var b_count: int = skeleton.get_bone_count()
	var any_restored: bool = false
	for idx_v in _proc_written_rot.keys():
		var idx: int = int(idx_v)
		if idx < 0 or idx >= b_count or not _proc_base_rot.has(idx):
			continue
		var cur_q: Quaternion = skeleton.get_bone_pose_rotation(idx)
		var written_q: Quaternion = _proc_written_rot[idx] as Quaternion
		if cur_q.angle_to(written_q) < 0.02:
			skeleton.set_bone_pose_rotation(idx, (_proc_base_rot[idx] as Quaternion).normalized())
			any_restored = true
	for idx_v in _proc_written_pos.keys():
		var idx: int = int(idx_v)
		if idx < 0 or idx >= b_count or not _proc_base_pos.has(idx):
			continue
		var cur_p: Vector3 = skeleton.get_bone_pose_position(idx)
		var written_p: Vector3 = _proc_written_pos[idx] as Vector3
		if cur_p.distance_squared_to(written_p) < 0.0004:
			skeleton.set_bone_pose_position(idx, _proc_base_pos[idx] as Vector3)
			any_restored = true
	_proc_base_rot.clear()
	_proc_written_rot.clear()
	_proc_base_pos.clear()
	_proc_written_pos.clear()
	if any_restored:
		skeleton.force_update_all_bone_transforms()

func _apply_char_space_bone_delta(canonical: String, char_euler: Vector3, snapshot_map: Dictionary = {}, written_map: Dictionary = {}) -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		return
	var idx := _find_bone(canonical)
	if idx < 0 or idx >= skeleton.get_bone_count():
		return
	_begin_proc_rot_edit(idx)
	var cur_q := skeleton.get_bone_pose_rotation(idx)
	var base_q := cur_q
	if not snapshot_map.is_empty() and written_map.has(idx) and cur_q.angle_to(written_map[idx] as Quaternion) < 0.005 and snapshot_map.has(idx):
		base_q = snapshot_map[idx] as Quaternion
	elif not snapshot_map.is_empty() or not written_map.is_empty():
		snapshot_map[idx] = cur_q
	var safe_euler := Vector3(
		clampf(char_euler.x, -1.45, 1.45),
		clampf(char_euler.y, -1.45, 1.45),
		clampf(char_euler.z, -1.45, 1.45)
	)
	var q_char := Quaternion.from_euler(safe_euler).normalized()
	var b_skel := _char_to_skel_basis * Basis(q_char) * _skel_to_char_basis
	var parent_idx := skeleton.get_bone_parent(idx)
	var p_basis := skeleton.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var q_parent := (p_basis.inverse() * b_skel * p_basis).get_rotation_quaternion().normalized()
	var final_q := (q_parent * base_q).normalized()
	skeleton.set_bone_pose_rotation(idx, final_q)
	skeleton.force_update_bone_child_transform(idx)
	_end_proc_rot_edit(idx, final_q)
	if not written_map.is_empty() or not snapshot_map.is_empty():
		written_map[idx] = final_q

func _apply_char_space_hips_offset(delta_char_m: Vector3) -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		return
	var hips_idx := _find_bone("Hips")
	if hips_idx < 0 or hips_idx >= skeleton.get_bone_count():
		return
	_begin_proc_pos_edit(hips_idx)
	var delta_skel := _char_to_skel_basis * (delta_char_m / maxf(0.05, _skel_unit_scale))
	var parent_idx := skeleton.get_bone_parent(hips_idx)
	var delta_parent := skeleton.get_bone_global_pose(parent_idx).basis.orthonormalized().inverse() * delta_skel if parent_idx >= 0 else delta_skel
	var hp := skeleton.get_bone_pose_position(hips_idx)
	var next_pos := hp + delta_parent
	skeleton.set_bone_pose_position(hips_idx, next_pos)
	skeleton.force_update_bone_child_transform(hips_idx)
	_end_proc_pos_edit(hips_idx, next_pos)

func _apply_epic_fight_pose_offsets() -> void:
	if skeleton == null or not is_instance_valid(skeleton) or epic_fight_motion == null:
		return
	var ef_state: Dictionary = epic_fight_motion.get_active_pose_state()
	var offsets: Dictionary = epic_fight_motion.compute_joint_pose_offsets(ef_state, float(ef_state.get("t", 0.0)))
	last_epic_fight_offsets = offsets
	var action: String = String(ef_state.get("action", "idle"))
	var weight: float = 1.0 if action != "idle" else clampf(epic_fight_motion.stance_blend, 0.0, 1.0)
	if weight <= 0.01:
		return
	var hy := float(offsets.get("hips_y", 0.0)) * weight
	if absf(hy) > 1e-4:
		_apply_char_space_hips_offset(Vector3(0.0, hy, 0.0))
	var bone_deltas := [
		["Spine", Vector3(0.0, float(offsets.get("spine_yaw", 0.0)) * 0.55 * weight, 0.0)],
		["Chest", Vector3(float(offsets.get("chest_pitch", 0.0)) * weight, float(offsets.get("spine_yaw", 0.0)) * 0.45 * weight, 0.0)],
		["RightUpperArm", Vector3(float(offsets.get("r_arm_pitch", 0.0)) * 0.45 * weight, float(offsets.get("r_arm_yaw", 0.0)) * 0.50 * weight, 0.0)],
		["LeftUpperArm", Vector3(float(offsets.get("l_arm_pitch", 0.0)) * 0.45 * weight, 0.0, 0.0)],
		["LeftLowerLeg", Vector3(-float(offsets.get("knee_bend", 0.0)) * 0.45 * weight, 0.0, 0.0)],
		["RightLowerLeg", Vector3(-float(offsets.get("knee_bend", 0.0)) * 0.45 * weight, 0.0, 0.0)],
	]
	for item in bone_deltas:
		var euler: Vector3 = item[1] as Vector3
		if euler.length_squared() < 1e-6:
			continue
		_apply_char_space_bone_delta(String(item[0]), euler)

func _apply_procedural_full_body_articulation(
	_delta: float,
	vel_local: Vector3,
	max_speed: float,
	on_floor: bool,
	is_flying: bool,
	is_swimming: bool,
	is_aim_gliding: bool,
	is_crouching: bool,
	is_seated: bool,
	is_grappling: bool,
	grapple_point_world: Vector3
) -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		return
	var h_speed := Vector2(vel_local.x, vel_local.z).length()
	var speed_ratio := clampf(h_speed / maxf(1.0, max_speed), 0.0, 1.25)

	# 1. Alive breathing & gentle weight-shift (always active so idle never looks frozen)
	var breath := sin(_proc_time * 1.75)
	var sway := sin(_proc_time * 0.92)
	var breath_amp := 1.0 if not is_seated else 0.75
	_apply_char_space_bone_delta("Chest", Vector3(breath * 0.032 * breath_amp, sway * 0.018 * breath_amp, sway * 0.012 * breath_amp))
	_apply_char_space_bone_delta("Spine", Vector3(-breath * 0.016 * breath_amp, -sway * 0.014 * breath_amp, 0.0))
	_apply_char_space_bone_delta("LeftShoulder", Vector3(0.0, 0.0, breath * 0.022 * breath_amp))
	_apply_char_space_bone_delta("RightShoulder", Vector3(0.0, 0.0, -breath * 0.022 * breath_amp))
	if h_speed < 0.35 and not is_flying and not is_swimming and not is_seated:
		_apply_char_space_bone_delta("Head", Vector3(breath * 0.020, sin(_proc_time * 0.62) * 0.045, 0.0))
		_apply_char_space_bone_delta("LeftUpperArm", Vector3(0.025 * breath, 0.0, -0.028 * (0.5 + 0.5 * breath)))
		_apply_char_space_bone_delta("RightUpperArm", Vector3(-0.020 * breath, 0.0, 0.028 * (0.5 + 0.5 * breath)))

	if is_seated:
		return

	# 2. Creative Flight: forward aerodynamic posture + swept arms + trailing legs
	if is_flying:
		var fwd_tilt := clampf(-vel_local.z / 18.0, -0.35, 1.0) * 0.45
		var bank := clampf(-vel_local.x / 18.0, -1.0, 1.0) * 0.25
		var hover := sin(_proc_time * 2.4) * 0.05
		_apply_char_space_bone_delta("Spine", Vector3(-fwd_tilt * 0.65 - 0.10, 0.0, bank * 0.5))
		_apply_char_space_bone_delta("Chest", Vector3(-fwd_tilt * 0.35, 0.0, bank * 0.5))
		_apply_char_space_bone_delta("Head", Vector3(fwd_tilt * 0.75 + 0.08, 0.0, -bank * 0.3))
		_apply_char_space_bone_delta("LeftUpperArm", Vector3(-0.32 - fwd_tilt * 0.55, 0.0, -0.28 - absf(hover)))
		_apply_char_space_bone_delta("RightUpperArm", Vector3(-0.32 - fwd_tilt * 0.55, 0.0, 0.28 + absf(hover)))
		_apply_char_space_bone_delta("LeftUpperLeg", Vector3(-0.22 - fwd_tilt * 0.4, 0.0, -0.06))
		_apply_char_space_bone_delta("RightUpperLeg", Vector3(-0.10 - fwd_tilt * 0.4, 0.0, 0.06))
		_apply_char_space_bone_delta("LeftLowerLeg", Vector3(-0.32, 0.0, 0.0))
		_apply_char_space_bone_delta("RightLowerLeg", Vector3(-0.18, 0.0, 0.0))
		return

	# 3. Ocean Swimming: prone stroke & alternating flutter kick
	if is_swimming:
		var stroke := _proc_time * (5.2 if h_speed > 0.5 else 2.2)
		_apply_char_space_bone_delta("Spine", Vector3(-0.48, sin(stroke) * 0.12, 0.0))
		_apply_char_space_bone_delta("Chest", Vector3(-0.36, -sin(stroke) * 0.18, 0.0))
		_apply_char_space_bone_delta("Head", Vector3(0.55, 0.0, 0.0))
		_apply_char_space_bone_delta("LeftUpperArm", Vector3(0.95 + sin(stroke) * 0.75, 0.0, -0.35 + cos(stroke) * 0.35))
		_apply_char_space_bone_delta("RightUpperArm", Vector3(0.95 - sin(stroke) * 0.75, 0.0, 0.35 - cos(stroke) * 0.35))
		_apply_char_space_bone_delta("LeftUpperLeg", Vector3(sin(stroke * 1.6) * 0.38, 0.0, -0.05))
		_apply_char_space_bone_delta("RightUpperLeg", Vector3(-sin(stroke * 1.6) * 0.38, 0.0, 0.05))
		_apply_char_space_bone_delta("LeftLowerLeg", Vector3(-0.28 - maxf(0.0, sin(stroke * 1.6)) * 0.32, 0.0, 0.0))
		_apply_char_space_bone_delta("RightLowerLeg", Vector3(-0.28 - maxf(0.0, -sin(stroke * 1.6)) * 0.32, 0.0, 0.0))
		return

	# 4. Aim-Glide / Airborne
	if is_aim_gliding:
		_apply_char_space_bone_delta("Spine", Vector3(-0.20, 0.0, 0.0))
		_apply_char_space_bone_delta("LeftUpperArm", Vector3(0.25, 0.0, -1.05))
		_apply_char_space_bone_delta("RightUpperArm", Vector3(0.25, 0.0, 1.05))
		_apply_char_space_bone_delta("LeftLowerArm", Vector3(0.35, 0.0, 0.0))
		_apply_char_space_bone_delta("RightLowerArm", Vector3(0.35, 0.0, 0.0))
		return

	# 5. Grappling hook right-arm IK reach toward world grapple target
	if is_grappling and grapple_point_world.length_squared() > 0.01:
		var skel_inv: Transform3D = (skeleton.global_transform if skeleton.is_inside_tree() else Transform3D.IDENTITY).affine_inverse()
		var target_skel: Vector3 = skel_inv * grapple_point_world
		solve_limb_two_bone_ik_on_skeleton("RightUpperArm", "RightLowerArm", "RightHand", target_skel, _char_to_skel_basis * Vector3(0.4, -0.5, 0.7))

	# 6. Velocity-driven locomotion lean, bank, strafe counter-twist & dynamic limb reinforcement
	if h_speed > 0.35 and on_floor:
		var fwd_r := clampf(-vel_local.z / maxf(1.0, max_speed), -1.0, 1.0)
		var lat_r := clampf(vel_local.x / maxf(1.0, max_speed), -1.0, 1.0)
		var stride_freq := lerpf(6.0, 11.2, clampf(speed_ratio, 0.0, 1.0))
		var ph := _proc_time * stride_freq
		var s := sin(ph)
		var lean_amt := 0.16 if not is_crouching else 0.24
		_apply_char_space_bone_delta("Spine", Vector3(-fwd_r * lean_amt, -lat_r * 0.18 + s * 0.04 * speed_ratio, -lat_r * 0.09))
		_apply_char_space_bone_delta("Chest", Vector3(-fwd_r * lean_amt * 0.6, -s * 0.07 * speed_ratio, -lat_r * 0.06))
		if absf(lat_r) > 0.25 or fwd_r < -0.2:
			_apply_char_space_bone_delta("LeftUpperLeg", Vector3(s * 0.18 * (1.0 - absf(fwd_r)), 0.0, -lat_r * s * 0.18))
			_apply_char_space_bone_delta("RightUpperLeg", Vector3(-s * 0.18 * (1.0 - absf(fwd_r)), 0.0, lat_r * s * 0.18))
		# Light additive arm pump keeps arms expressive across all GLBs during walk/run/strafe blends.
		var pump := 0.20 * speed_ratio
		_apply_char_space_bone_delta("LeftUpperArm", Vector3(s * pump, 0.0, -0.05))
		_apply_char_space_bone_delta("RightUpperArm", Vector3(-s * pump, 0.0, 0.05))

# --- Analytical 2-Bone IK Solver (Exact Law of Cosines, Zero Knee Pop) ---

## Pure analytical 2-bone solver in local/skeleton coordinates.
## Returns {"mid_pos": Vector3, "end_pos": Vector3, "upper_basis": Basis, "lower_basis": Basis}.
static func solve_two_bone_ik(
	p_root: Vector3,
	p_target: Vector3,
	l1: float,
	l2: float,
	pole_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
) -> Dictionary:
	var to_t := p_target - p_root
	var raw_len := to_t.length()
	var dir_t := (to_t / raw_len) if raw_len > 1e-5 else Vector3(0.0, -1.0, 0.0)

	var d_max := (l1 + l2) * 0.994
	var d_min := maxf(0.04, absf(l1 - l2) + 0.02)
	var d := clampf(raw_len, d_min, d_max)
	var end_clamped := p_root + dir_t * d

	var cos_hip := clampf((l1 * l1 + d * d - l2 * l2) / maxf(1e-5, 2.0 * l1 * d), -1.0, 1.0)
	var angle_hip := acos(cos_hip)

	var pole_proj := pole_dir - dir_t * pole_dir.dot(dir_t)
	if pole_proj.length_squared() < 1e-6:
		var fallback := Vector3(0.0, 0.0, -1.0)
		pole_proj = fallback - dir_t * fallback.dot(dir_t)
		if pole_proj.length_squared() < 1e-6:
			pole_proj = Vector3(1.0, 0.0, 0.0) - dir_t * dir_t.x
	var bend_fwd := pole_proj.normalized()

	var upper_dir := (dir_t * cos(angle_hip) + bend_fwd * sin(angle_hip)).normalized()
	var mid_pos := p_root + upper_dir * l1
	var lower_to_end := end_clamped - mid_pos
	var lower_dir := lower_to_end.normalized() if lower_to_end.length_squared() > 1e-6 else dir_t

	# Bone rest limbs point -Y, so bone +Y = -limb_dir, +Z = -bend_fwd, +X = y.cross(z)
	var y_u := -upper_dir
	var x_u := y_u.cross(-bend_fwd)
	if x_u.length_squared() < 1e-6:
		x_u = Vector3(1.0, 0.0, 0.0)
	x_u = x_u.normalized()
	var z_u := x_u.cross(y_u).normalized()
	var upper_basis := Basis(x_u, y_u, z_u)

	var y_l := -lower_dir
	var x_l := y_l.cross(-bend_fwd)
	if x_l.length_squared() < 1e-6:
		x_l = x_u
	x_l = x_l.normalized()
	var z_l := x_l.cross(y_l).normalized()
	var lower_basis := Basis(x_l, y_l, z_l)

	return {
		"mid_pos": mid_pos,
		"end_pos": end_clamped,
		"upper_basis": upper_basis,
		"lower_basis": lower_basis
	}

## Universal rig-agnostic 2-bone IK solver operating directly on any Skeleton3D (Procedural, Quaternius, Vault).
## Swings each bone's actual parent-to-child vector toward the Law-of-Cosines target, eliminating rest-axis flips.
func solve_limb_two_bone_ik_on_skeleton(
	upper_canon: String,
	lower_canon: String,
	end_canon: String,
	target_end_skel: Vector3,
	pole_dir_skel: Vector3,
	weight: float = 1.0
) -> bool:
	if skeleton == null or not is_instance_valid(skeleton) or weight <= 0.001:
		return false
	var u_idx := _find_bone(upper_canon)
	var l_idx := _find_bone(lower_canon)
	var e_idx := _find_bone(end_canon)
	if u_idx < 0 or l_idx < 0 or e_idx < 0:
		return false

	var p_root := skeleton.get_bone_global_pose(u_idx).origin
	var p_mid_cur := skeleton.get_bone_global_pose(l_idx).origin
	var p_end_cur := skeleton.get_bone_global_pose(e_idx).origin
	var l1 := maxf(0.05, p_root.distance_to(p_mid_cur))
	var l2 := maxf(0.05, p_mid_cur.distance_to(p_end_cur))

	var ik := solve_two_bone_ik(p_root, target_end_skel, l1, l2, pole_dir_skel)
	var p_mid_tgt: Vector3 = ik["mid_pos"] as Vector3
	var p_end_tgt: Vector3 = ik["end_pos"] as Vector3

	var u_cur := (p_mid_cur - p_root).normalized()
	var u_tgt := (p_mid_tgt - p_root).normalized()
	var l_tgt := (p_end_tgt - p_mid_tgt).normalized()
	if u_cur.length_squared() < 1e-6 or u_tgt.length_squared() < 1e-6 or l_tgt.length_squared() < 1e-6:
		return false

	var q_swing_u := Quaternion(u_cur, u_tgt).normalized() if u_cur.dot(u_tgt) > -0.999 else Quaternion(pole_dir_skel.normalized(), PI)
	# Align upper bone's current bend-plane hint cleanly onto target bend plane
	var u_parent_idx := skeleton.get_bone_parent(u_idx)
	var p_glob_u := skeleton.get_bone_global_pose(u_parent_idx).basis.orthonormalized().get_rotation_quaternion() if u_parent_idx >= 0 else Quaternion.IDENTITY
	_begin_proc_rot_edit(u_idx)
	var cur_local_u := skeleton.get_bone_pose_rotation(u_idx)
	var q_delta_u_parent := p_glob_u.inverse() * q_swing_u * p_glob_u
	var target_local_u := (q_delta_u_parent * cur_local_u).normalized()
	var final_local_u := cur_local_u.slerp(target_local_u, clampf(weight, 0.0, 1.0)).normalized()
	skeleton.set_bone_pose_rotation(u_idx, final_local_u)
	skeleton.force_update_bone_child_transform(u_idx)
	_end_proc_rot_edit(u_idx, final_local_u)

	var p_mid_new := skeleton.get_bone_global_pose(l_idx).origin
	var p_end_new := skeleton.get_bone_global_pose(e_idx).origin
	var l_cur := (p_end_new - p_mid_new).normalized()
	if l_cur.length_squared() < 1e-6:
		return false
	_begin_proc_rot_edit(l_idx)
	var q_swing_l := Quaternion(l_cur, l_tgt).normalized() if l_cur.dot(l_tgt) > -0.999 else Quaternion(pole_dir_skel.normalized(), PI)
	var u_glob_l := skeleton.get_bone_global_pose(u_idx).basis.orthonormalized().get_rotation_quaternion()
	var cur_local_l := skeleton.get_bone_pose_rotation(l_idx)
	var q_delta_l_parent := u_glob_l.inverse() * q_swing_l * u_glob_l
	var target_local_l := (q_delta_l_parent * cur_local_l).normalized()
	var final_local_l := cur_local_l.slerp(target_local_l, clampf(weight, 0.0, 1.0)).normalized()
	skeleton.set_bone_pose_rotation(l_idx, final_local_l)
	skeleton.force_update_bone_child_transform(l_idx)
	_end_proc_rot_edit(l_idx, final_local_l)
	return true

func apply_vr_full_body_ik(delta: float, vr_pose: Dictionary, owner_rid: RID = RID(), world_ref: WorldManager = null) -> void:
	if skeleton == null or not is_instance_valid(skeleton) or rig == null:
		return
	var skel_xf: Transform3D = skeleton.global_transform if skeleton.is_inside_tree() else Transform3D.IDENTITY
	var skel_inv: Transform3D = skel_xf.affine_inverse()
	var standing_eye := maxf(1.1, float(vr_pose.get("standing_eye_height", 1.65)))
	var head_local: Transform3D = vr_pose.get("head_local", Transform3D(Basis.IDENTITY, Vector3(0.0, standing_eye, 0.0))) as Transform3D
	var left_hand_local: Transform3D = vr_pose.get("left_hand_local", Transform3D(Basis.IDENTITY, Vector3(-0.28, 1.15, -0.35))) as Transform3D
	var right_hand_local: Transform3D = vr_pose.get("right_hand_local", Transform3D(Basis.IDENTITY, Vector3(0.28, 1.15, -0.35))) as Transform3D
	var left_grip: float = clampf(float(vr_pose.get("left_grip", 0.0)), 0.0, 1.0)
	var right_grip: float = clampf(float(vr_pose.get("right_grip", 0.0)), 0.0, 1.0)
	var on_floor: bool = bool(vr_pose.get("on_floor", true))

	# 1. Pelvis physical crouch & subtle XZ follow beneath HMD head
	var eye_drop := clampf(head_local.origin.y - standing_eye, -0.68, 0.14)
	_vr_hip_drop_smooth = lerpf(_vr_hip_drop_smooth, eye_drop, clampf(delta * 14.0, 0.0, 1.0))
	var lean_xz := Vector3(clampf(head_local.origin.x, -0.24, 0.24), 0.0, clampf(head_local.origin.z, -0.24, 0.24))
	_apply_char_space_hips_offset(Vector3(lean_xz.x, _vr_hip_drop_smooth, lean_xz.z))

	# 2. HMD head -> Neck -> Chest -> Spine tracking (distributed pitch/yaw/roll)
	var hmd_eul := head_local.basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
	var head_pitch := clampf(hmd_eul.x, -1.05, 1.05)
	var head_yaw := clampf(hmd_eul.y, -1.32, 1.32)
	var head_roll := clampf(hmd_eul.z, -0.60, 0.60)
	var torso_yaw := clampf(head_yaw, -0.65, 0.65)
	_apply_char_space_bone_delta("Spine", Vector3(head_pitch * 0.12 + maxf(0.0, -_vr_hip_drop_smooth) * 0.45, torso_yaw * 0.25, head_roll * 0.10))
	_apply_char_space_bone_delta("Chest", Vector3(head_pitch * 0.18, torso_yaw * 0.35, head_roll * 0.15))
	_apply_char_space_bone_delta("Neck", Vector3(head_pitch * 0.28, head_yaw * 0.30, head_roll * 0.28))
	_apply_char_space_bone_delta("Head", Vector3(head_pitch * 0.42, head_yaw * 0.40, head_roll * 0.42))

	# 3. Dual 6-DOF Arm IK (Clavicle shrug + universal 2-bone IK + wrist pose + finger curl)
	var rig_world_xf: Transform3D = rig.global_transform if rig.is_inside_tree() else Transform3D.IDENTITY
	var solved_hands := {}
	for side_cfg in [
		["left", -1.0, "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", left_hand_local, left_grip],
		["right", 1.0, "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand", right_hand_local, right_grip]
	]:
		var skey: String = String(side_cfg[0])
		var side_sign: float = float(side_cfg[1])
		var sh_c: String = String(side_cfg[2])
		var ua_c: String = String(side_cfg[3])
		var la_c: String = String(side_cfg[4])
		var h_c: String = String(side_cfg[5])
		var hand_char_xf: Transform3D = side_cfg[6] as Transform3D
		var grip_val: float = float(side_cfg[7])

		var sh_lift := clampf((hand_char_xf.origin.y - 1.32) * 0.35, -0.10, 0.26)
		var sh_fwd := clampf((-hand_char_xf.origin.z - 0.38) * 0.28, -0.10, 0.22)
		_apply_char_space_bone_delta(sh_c, Vector3(0.0, side_sign * sh_fwd, -side_sign * sh_lift))

		var target_hand_world: Vector3 = rig_world_xf * hand_char_xf.origin
		var target_hand_skel: Vector3 = skel_inv * target_hand_world
		var pole_char := Vector3(side_sign * 0.58, -0.45, 0.68).normalized()
		var ok := solve_limb_two_bone_ik_on_skeleton(ua_c, la_c, h_c, target_hand_skel, _char_to_skel_basis * pole_char, 1.0)
		solved_hands[skey] = ok

		# Match hand wrist orientation in character space relative to forearm
		var h_idx := _find_bone(h_c)
		if h_idx >= 0:
			var l_idx := _find_bone(la_c)
			var l_glob := skeleton.get_bone_global_pose(l_idx).basis.orthonormalized() if l_idx >= 0 else Basis.IDENTITY
			var target_char_b := hand_char_xf.basis.orthonormalized()
			var align_rest := skeleton.get_bone_global_rest(h_idx).basis.orthonormalized()
			var target_skel_b := _char_to_skel_basis * target_char_b * (_skel_to_char_basis * align_rest)
			var local_q := (l_glob.inverse() * target_skel_b).orthonormalized().get_rotation_quaternion()
			_begin_proc_rot_edit(h_idx)
			var cur_hq := skeleton.get_bone_pose_rotation(h_idx)
			var final_hq := cur_hq.slerp(local_q, 0.75).normalized()
			skeleton.set_bone_pose_rotation(h_idx, final_hq)
			skeleton.force_update_bone_child_transform(h_idx)
			_end_proc_rot_edit(h_idx, final_hq)

		# Analog finger curl from trigger/grip
		var fingers_arr: Array = _finger_chains.get(skey, []) as Array
		if not fingers_arr.is_empty() and grip_val > 0.02:
			for f_bi_v in fingers_arr:
				var f_bi: int = int(f_bi_v)
				_begin_proc_rot_edit(f_bi)
				var f_rest := skeleton.get_bone_rest(f_bi).basis.orthonormalized().get_rotation_quaternion()
				var curl_q := Quaternion(Vector3.RIGHT, grip_val * 0.95)
				var final_fq := (f_rest * curl_q).normalized()
				skeleton.set_bone_pose_rotation(f_bi, final_fq)
				_end_proc_rot_edit(f_bi, final_fq)

	# 4. Procedural VR Foot Stepping & 2-Bone Leg IK (ground-planted feet!)
	var hips_idx := _find_bone("Hips")
	if hips_idx >= 0 and on_floor:
		var hips_world := skel_xf * skeleton.get_bone_global_pose(hips_idx).origin
		var sole_h := 0.07
		var fwd_world := -rig_world_xf.basis.z.normalized()
		var right_world := rig_world_xf.basis.x.normalized()
		var ideal_l := hips_world - right_world * 0.12
		var ideal_r := hips_world + right_world * 0.12
		var g_l := _sample_ground(ideal_l, owner_rid, world_ref)
		var g_r := _sample_ground(ideal_r, owner_rid, world_ref)
		ideal_l.y = (g_l["pos"] as Vector3).y + sole_h if bool(g_l["hit"]) else rig_world_xf.origin.y + sole_h
		ideal_r.y = (g_r["pos"] as Vector3).y + sole_h if bool(g_r["hit"]) else rig_world_xf.origin.y + sole_h

		if not _vr_foot_init:
			_vr_foot_l_world = ideal_l
			_vr_foot_r_world = ideal_r
			_vr_foot_init = true

		if _vr_step_active_side == 0:
			var dl := Vector2(_vr_foot_l_world.x - ideal_l.x, _vr_foot_l_world.z - ideal_l.z).length()
			var dr := Vector2(_vr_foot_r_world.x - ideal_r.x, _vr_foot_r_world.z - ideal_r.z).length()
			if maxf(dl, dr) > 0.28:
				_vr_step_active_side = -1 if dl >= dr else 1
				_vr_step_t = 0.0
				_vr_step_from = _vr_foot_l_world if _vr_step_active_side < 0 else _vr_foot_r_world
				_vr_step_to = (ideal_l if _vr_step_active_side < 0 else ideal_r) + fwd_world * 0.06
		else:
			_vr_step_t += delta / 0.22
			var u := clampf(_vr_step_t, 0.0, 1.0)
			var arc_p := _vr_step_from.lerp(_vr_step_to, u)
			arc_p.y += sin(u * PI) * 0.12
			if _vr_step_active_side < 0:
				_vr_foot_l_world = arc_p
			else:
				_vr_foot_r_world = arc_p
			if u >= 1.0:
				_vr_step_active_side = 0

		var knee_pole_skel := _char_to_skel_basis * Vector3(0.0, 0.0, -1.0)
		solve_limb_two_bone_ik_on_skeleton("LeftUpperLeg", "LeftLowerLeg", "LeftFoot", skel_inv * _vr_foot_l_world, knee_pole_skel, 1.0)
		solve_limb_two_bone_ik_on_skeleton("RightUpperLeg", "RightLowerLeg", "RightFoot", skel_inv * _vr_foot_r_world, knee_pole_skel, 1.0)

	last_vr_ik_state = {
		"hip_drop": _vr_hip_drop_smooth,
		"head_pitch": head_pitch,
		"head_yaw": head_yaw,
		"left_arm_solved": bool(solved_hands.get("left", false)),
		"right_arm_solved": bool(solved_hands.get("right", false)),
		"step_side": _vr_step_active_side,
		"foot_l": _vr_foot_l_world,
		"foot_r": _vr_foot_r_world
	}

func _sample_ground(world_xz: Vector3, owner_rid: RID, world_ref: WorldManager) -> Dictionary:
	var space := rig.get_world_3d().direct_space_state if (rig.is_inside_tree() and rig.get_world_3d() != null) else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(world_xz + Vector3(0.0, 0.85, 0.0), world_xz + Vector3(0.0, -0.85, 0.0))
		if owner_rid.is_valid():
			q.exclude = [owner_rid]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return {"hit": true, "pos": hit["position"] as Vector3, "normal": (hit["normal"] as Vector3).normalized()}
	if world_ref != null:
		var gx := world_xz.x
		var gz := world_xz.z
		var gy := world_ref.get_terrain_height(gx, gz)
		var eps := 0.25
		var hx := world_ref.get_terrain_height(gx + eps, gz) - world_ref.get_terrain_height(gx - eps, gz)
		var hz := world_ref.get_terrain_height(gx, gz + eps) - world_ref.get_terrain_height(gx, gz - eps)
		var n := Vector3(-hx / (2.0 * eps), 1.0, -hz / (2.0 * eps)).normalized()
		return {"hit": true, "pos": Vector3(gx, gy, gz), "normal": n}
	return {"hit": false, "pos": world_xz, "normal": Vector3.UP}

func _solve_foot_ik_and_pelvis(delta: float, owner_rid: RID, world_ref: WorldManager) -> void:
	var hips_idx := _find_bone("Hips")
	if hips_idx < 0:
		return
	var skel_xf: Transform3D = skeleton.global_transform if skeleton.is_inside_tree() else Transform3D.IDENTITY
	var skel_inv: Transform3D = skel_xf.affine_inverse()
	var sole_height := 0.07

	var foot_configs := [
		["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"],
		["RightUpperLeg", "RightLowerLeg", "RightFoot"]
	]
	var samples: Array[Dictionary] = []
	var min_delta_y := 0.0
	var has_sample := false

	for fc in foot_configs:
		var ft_idx := _find_bone(String(fc[2]))
		if ft_idx < 0:
			samples.append({"hit": false})
			continue
		var ft_skel := skeleton.get_bone_global_pose(ft_idx).origin
		var ft_world := skel_xf * ft_skel
		var g := _sample_ground(ft_world, owner_rid, world_ref)
		g["anim_skel"] = ft_skel
		if bool(g.get("hit", false)):
			var g_char := _skel_to_char_basis * (skel_inv * (g["pos"] as Vector3))
			var dy := g_char.y
			if absf(dy) <= 0.42:
				if not has_sample or dy < min_delta_y:
					min_delta_y = dy
					has_sample = true
		samples.append(g)

	var target_hip_off := clampf(min_delta_y, -0.36, 0.12) if has_sample else 0.0
	_hip_y_offset = lerpf(_hip_y_offset, target_hip_off, clampf(delta * 12.0, 0.0, 1.0))
	var cur_hips_pos := skeleton.get_bone_pose_position(hips_idx)
	var base_hips_pos := cur_hips_pos
	if _has_hips_ik_offset and cur_hips_pos.distance_squared_to(_hips_written_pos) < 0.000025:
		base_hips_pos = _hips_base_pos
	else:
		_hips_base_pos = cur_hips_pos
	var p_idx := skeleton.get_bone_parent(hips_idx)
	var off_skel := _char_to_skel_basis * Vector3(0.0, _hip_y_offset / maxf(0.05, _skel_unit_scale), 0.0)
	var off_parent := skeleton.get_bone_global_pose(p_idx).basis.orthonormalized().inverse() * off_skel if p_idx >= 0 else off_skel
	_begin_proc_pos_edit(hips_idx)
	var next_hips_pos := base_hips_pos + off_parent
	skeleton.set_bone_pose_position(hips_idx, next_hips_pos)
	skeleton.force_update_bone_child_transform(hips_idx)
	_end_proc_pos_edit(hips_idx, next_hips_pos)
	_hips_written_pos = next_hips_pos
	_has_hips_ik_offset = true

	var char_up_skel := (_char_to_skel_basis * Vector3.UP).normalized()
	var pole_fwd_skel := (_char_to_skel_basis * Vector3.FORWARD).normalized()
	for i in range(2):
		var g: Dictionary = samples[i]
		if not bool(g.get("hit", false)):
			continue
		var ft_idx := _find_bone(String(foot_configs[i][2]))
		if ft_idx < 0:
			continue
		var p_ft := skeleton.get_bone_global_pose(ft_idx).origin
		var g_skel := skel_inv * (g["pos"] as Vector3)
		var anim_sole_lift := maxf(0.0, (p_ft - g_skel).dot(char_up_skel) - sole_height / maxf(0.05, _skel_unit_scale))
		var plant_weight := clampf(1.0 - (anim_sole_lift / 0.14), 0.0, 1.0)
		if plant_weight <= 0.05:
			continue
		var target_skel := p_ft + char_up_skel * ((g_skel + char_up_skel * (sole_height / maxf(0.05, _skel_unit_scale)) - p_ft).dot(char_up_skel))
		solve_limb_two_bone_ik_on_skeleton(String(foot_configs[i][0]), String(foot_configs[i][1]), String(foot_configs[i][2]), target_skel, pole_fwd_skel, maxf(plant_weight, 0.75))

		# Align ankle cleanly to sloped terrain when foot is near ground contact
		var knee_idx := _find_bone(String(foot_configs[i][1]))
		if knee_idx >= 0:
			var n_world: Vector3 = g["normal"]
			var n_skel := (skel_inv.basis * n_world).normalized()
			var slope_align := Quaternion(char_up_skel, n_skel)
			var lower_global_rot := skeleton.get_bone_global_pose(knee_idx).basis.orthonormalized().get_rotation_quaternion()
			_begin_proc_rot_edit(ft_idx)
			var anim_ft_local := skeleton.get_bone_pose_rotation(ft_idx)
			var target_ft_local := lower_global_rot.inverse() * slope_align * (lower_global_rot * anim_ft_local)
			var final_ft_q := anim_ft_local.slerp(target_ft_local, plant_weight * 0.85).normalized()
			skeleton.set_bone_pose_rotation(ft_idx, final_ft_q)
			skeleton.force_update_bone_child_transform(ft_idx)
			_end_proc_rot_edit(ft_idx, final_ft_q)

func _restore_hips_ik_base_pos() -> void:
	if skeleton == null:
		_has_hips_ik_offset = false
		return
	var hips_idx := _find_bone("Hips")
	if hips_idx >= 0 and hips_idx < skeleton.get_bone_count():
		var cur_pos := skeleton.get_bone_pose_position(hips_idx)
		if cur_pos.distance_squared_to(_hips_written_pos) < 0.000025:
			skeleton.set_bone_pose_position(hips_idx, _hips_base_pos)
			skeleton.force_update_bone_child_transform(hips_idx)
	_has_hips_ik_offset = false

func _restore_look_at_base_poses() -> void:
	if skeleton == null:
		_look_at_base_q.clear()
		_look_at_written_q.clear()
		_has_look_at_offset = false
		return
	for b_idx_v in _look_at_written_q.keys():
		var idx: int = int(b_idx_v)
		if idx < 0 or idx >= skeleton.get_bone_count():
			continue
		var cur_q := skeleton.get_bone_pose_rotation(idx)
		var written_q: Quaternion = _look_at_written_q[idx]
		# Only restore if AnimationTree did not already overwrite this bone this frame
		if cur_q.angle_to(written_q) < 0.005 and _look_at_base_q.has(idx):
			skeleton.set_bone_pose_rotation(idx, (_look_at_base_q[idx] as Quaternion).normalized())
			skeleton.force_update_bone_child_transform(idx)
	_look_at_written_q.clear()
	_has_look_at_offset = false

func _apply_upper_body_look_at(delta: float, yaw_rad: float, pitch_rad: float) -> void:
	if skeleton == null:
		return
	var safe_yaw := wrapf(yaw_rad, -PI, PI) if is_finite(yaw_rad) else 0.0
	var safe_pitch := pitch_rad if is_finite(pitch_rad) else 0.0
	# Smoothly relax head back toward forward when target moves behind the character to prevent left/right snap
	var rear_fade := 1.0 - clampf((absf(safe_yaw) - 1.65) / 0.85, 0.0, 1.0)
	var clamped_yaw := clampf(safe_yaw, -0.95, 0.95) * rear_fade
	var clamped_pitch := clampf(safe_pitch, -0.55, 0.55) * rear_fade
	var blend_t := clampf(delta * 10.0, 0.0, 1.0)
	_smooth_yaw = clampf(lerpf(_smooth_yaw, clamped_yaw, blend_t), -0.95, 0.95)
	_smooth_pitch = clampf(lerpf(_smooth_pitch, clamped_pitch, blend_t), -0.55, 0.55)

	if absf(_smooth_yaw) < 0.002 and absf(_smooth_pitch) < 0.002:
		if _has_look_at_offset:
			_restore_look_at_base_poses()
		return

	var chain := [
		["Spine", 0.18, 0.16],
		["Chest", 0.24, 0.22],
		["Neck", 0.26, 0.28],
		["Head", 0.32, 0.34]
	]
	_has_look_at_offset = true
	var char_up_skel := (_char_to_skel_basis * Vector3.UP).normalized()
	var char_right_skel := (_char_to_skel_basis * Vector3.RIGHT).normalized()
	for item in chain:
		var idx := _find_bone(String(item[0]))
		if idx < 0 or idx >= skeleton.get_bone_count():
			continue
		var cur_q := skeleton.get_bone_pose_rotation(idx)
		var base_q := cur_q
		# Prevent frame-over-frame accumulation when AnimationTree lacks a track for this bone (e.g. Neck/Head)
		if _look_at_written_q.has(idx) and cur_q.angle_to(_look_at_written_q[idx] as Quaternion) < 0.005 and _look_at_base_q.has(idx):
			base_q = _look_at_base_q[idx] as Quaternion
		else:
			_look_at_base_q[idx] = cur_q

		# Express character-space UP/RIGHT in parent bone's current pose space for pre-multiplication.
		var parent_idx := skeleton.get_bone_parent(idx)
		var up_ax := char_up_skel
		var right_ax := char_right_skel
		if parent_idx >= 0:
			var p_basis := skeleton.get_bone_global_pose(parent_idx).basis.orthonormalized()
			var p_inv := p_basis.inverse()
			var u := p_inv * char_up_skel
			var r := p_inv * char_right_skel
			if u.length_squared() > 1e-6:
				up_ax = u.normalized()
			if r.length_squared() > 1e-6:
				right_ax = r.normalized()

		var q_yaw := Quaternion(up_ax, _smooth_yaw * float(item[1]))
		var q_pitch := Quaternion(right_ax, _smooth_pitch * float(item[2]))
		_begin_proc_rot_edit(idx)
		var final_q := (q_yaw * q_pitch * base_q).normalized()
		skeleton.set_bone_pose_rotation(idx, final_q)
		skeleton.force_update_bone_child_transform(idx)
		_end_proc_rot_edit(idx, final_q)
		_look_at_written_q[idx] = final_q

# --- AnimationTree Construction ---

func _build_blend_tree() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()

	var sm := AnimationNodeStateMachine.new()
	bt.add_node("locomotion", sm, Vector2(-380, 0))

	# 1. Ground 2D BlendSpace (strafe X, forward Z)
	var bs2 := AnimationNodeBlendSpace2D.new()
	bs2.min_space = Vector2(-1.05, -1.05)
	bs2.max_space = Vector2(1.05, 1.05)
	bs2.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	var pts := [
		[Vector2(0.0, 0.0), "idle"],
		[Vector2(0.0, 0.5), "walk_fwd"],
		[Vector2(0.0, 1.0), "run_fwd"],
		[Vector2(0.0, -0.5), "walk_back"],
		[Vector2(0.0, -1.0), "run_back"],
		[Vector2(-0.5, 0.0), "walk_left"],
		[Vector2(-1.0, 0.0), "run_left"],
		[Vector2(0.5, 0.0), "walk_right"],
		[Vector2(1.0, 0.0), "run_right"]
	]
	bs2.auto_triangles = false
	for p in pts:
		var anim_node := AnimationNodeAnimation.new()
		anim_node.animation = String(p[1])
		bs2.add_blend_point(anim_node, p[0] as Vector2)
	# Godot 4.6 auto_triangles only runs in the editor; explicitly triangulate the 9-point
	# locomotion diamond (inner walk quad + outer run ring) so Ground blends at runtime (no T-pose!).
	var tris: Array[Array] = [
		[0, 1, 7], [0, 7, 3], [0, 3, 5], [0, 5, 1],
		[1, 2, 8], [1, 8, 7], [7, 8, 4], [7, 4, 3],
		[3, 4, 6], [3, 6, 5], [5, 6, 2], [5, 2, 1],
	]
	for tri in tris:
		bs2.add_triangle(int(tri[0]), int(tri[1]), int(tri[2]))
	sm.add_node("Ground", bs2, Vector2(0, 0))

	# 2. Crouch 1D BlendSpace
	var bs1 := AnimationNodeBlendSpace1D.new()
	bs1.min_space = 0.0
	bs1.max_space = 1.0
	var cr_idle := AnimationNodeAnimation.new()
	cr_idle.animation = "crouch_idle"
	bs1.add_blend_point(cr_idle, 0.0)
	var cr_walk := AnimationNodeAnimation.new()
	cr_walk.animation = "crouch_walk"
	bs1.add_blend_point(cr_walk, 1.0)
	sm.add_node("Crouch", bs1, Vector2(0, 140))

	# 3. JumpRise, Fall, Land, Dodge, Seated, Death
	for st_pair in [
		["JumpRise", "jump_rise"],
		["Fall", "fall_loop"],
		["Land", "land_recover"],
		["Dodge", "dodge_roll"],
		["Seated", "seated"],
		["Death", "death"]
	]:
		var n := AnimationNodeAnimation.new()
		n.animation = String(st_pair[1])
		sm.add_node(String(st_pair[0]), n, Vector2(220, 0))

	var t_start := AnimationNodeStateMachineTransition.new()
	t_start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Ground", t_start)

	var all_states := ["Ground", "Crouch", "JumpRise", "Fall", "Land", "Dodge", "Seated", "Death"]
	for s_from in all_states:
		for s_to in all_states:
			if s_from == s_to:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.08 if (s_to in ["JumpRise", "Land", "Dodge", "Death"]) else 0.14
			sm.add_transition(s_from, s_to, tr)

	# Upper-Body Aim Blend2
	var aim_anim := AnimationNodeAnimation.new()
	aim_anim.animation = "aim_stance"
	bt.add_node("aim_clip", aim_anim, Vector2(-380, 180))

	var upper_paths := _upper_body_filter_paths()
	var aim_blend := AnimationNodeBlend2.new()
	aim_blend.filter_enabled = true
	for bpath in upper_paths:
		aim_blend.set_filter_path(bpath, true)
	bt.add_node("aim_blend", aim_blend, Vector2(-120, 60))

	# Action Transition -> OneShot upper-body overlay
	var action_clips := ["combo_1", "combo_2", "combo_3", "parry_guard", "hit", "spell_shoot"]
	var action_sel := AnimationNodeTransition.new()
	action_sel.input_count = action_clips.size()
	action_sel.xfade_time = 0.05
	for i in range(action_clips.size()):
		action_sel.set_input_name(i, action_clips[i])
	bt.add_node("action_select", action_sel, Vector2(-120, 300))
	for i in range(action_clips.size()):
		var clip_n := AnimationNodeAnimation.new()
		clip_n.animation = action_clips[i]
		bt.add_node("act_" + action_clips[i], clip_n, Vector2(-380, 300 + i * 70))
		bt.connect_node("action_select", i, "act_" + action_clips[i])

	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.04
	oneshot.fadeout_time = 0.14
	oneshot.filter_enabled = true
	for bpath in upper_paths:
		oneshot.set_filter_path(bpath, true)
	bt.add_node("action_oneshot", oneshot, Vector2(140, 80))

	bt.connect_node("aim_blend", 0, "locomotion")
	bt.connect_node("aim_blend", 1, "aim_clip")
	bt.connect_node("action_oneshot", 0, "aim_blend")
	bt.connect_node("action_oneshot", 1, "action_select")
	bt.connect_node("output", 0, "action_oneshot")
	return bt

func _upper_body_bones() -> Array[String]:
	return [
		"Spine", "Chest", "Neck", "Head",
		"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
		"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"
	]

func _upper_body_filter_paths() -> Array[NodePath]:
	var paths: Array[NodePath] = []
	if skeleton != null:
		var spine_idx := _find_bone("Spine")
		if spine_idx >= 0:
			var upper_set: Dictionary = {spine_idx: true}
			var changed := true
			while changed:
				changed = false
				for bi in range(skeleton.get_bone_count()):
					if upper_set.has(bi):
						continue
					var par := skeleton.get_bone_parent(bi)
					if upper_set.has(par):
						upper_set[bi] = true
						changed = true
			for bi in upper_set.keys():
				paths.append(NodePath(_skel_prefix + ":" + skeleton.get_bone_name(int(bi))))
			return paths
	for bname in _upper_body_bones():
		paths.append(_bone_track_path(bname))
	return paths

# --- Keyframed Biomechanical Animation Library (Fallback + Base Clips) ---

func _add_rot_track(anim: Animation, bone_name: String, keys: Array, loop: bool = true) -> void:
	if skeleton != null and _find_bone(bone_name) < 0:
		return
	var idx := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(idx, _bone_track_path(bone_name))
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(idx, loop)
	var prev_q := Quaternion.IDENTITY
	var first := true
	for k in keys:
		var t: float = float(k[0])
		var eul: Vector3 = k[1] as Vector3
		var q := Quaternion.from_euler(eul).normalized()
		if not first and prev_q.dot(q) < 0.0:
			q = -q
		prev_q = q
		first = false
		anim.rotation_track_insert_key(idx, t, q)

func _add_pos_track(anim: Animation, bone_name: String, keys: Array, loop: bool = true) -> void:
	if skeleton != null and _find_bone(bone_name) < 0:
		return
	var idx := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(idx, _bone_track_path(bone_name))
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(idx, loop)
	for k in keys:
		anim.position_track_insert_key(idx, float(k[0]), k[1] as Vector3)

func _build_animation_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _anim_idle())
	lib.add_animation("walk_fwd", _anim_gait(0.90, 1.0, false))
	lib.add_animation("walk_back", _anim_gait(0.96, -1.0, false))
	lib.add_animation("walk_left", _anim_strafe(0.90, -1.0, false))
	lib.add_animation("walk_right", _anim_strafe(0.90, 1.0, false))
	lib.add_animation("run_fwd", _anim_gait(0.62, 1.0, true))
	lib.add_animation("run_back", _anim_gait(0.68, -1.0, true))
	lib.add_animation("run_left", _anim_strafe(0.62, -1.0, true))
	lib.add_animation("run_right", _anim_strafe(0.62, 1.0, true))
	lib.add_animation("crouch_idle", _anim_crouch(false))
	lib.add_animation("crouch_walk", _anim_crouch(true))
	lib.add_animation("jump_rise", _anim_jump_rise())
	lib.add_animation("fall_loop", _anim_fall_loop())
	lib.add_animation("land_recover", _anim_land_recover())
	lib.add_animation("dodge_roll", _anim_dodge_roll())
	lib.add_animation("combo_1", _anim_combo_1())
	lib.add_animation("combo_2", _anim_combo_2())
	lib.add_animation("combo_3", _anim_combo_3())
	lib.add_animation("parry_guard", _anim_parry_guard())
	lib.add_animation("hit", _anim_hit())
	lib.add_animation("death", _anim_death())
	lib.add_animation("spell_shoot", _anim_combo_3())
	lib.add_animation("interact", _anim_parry_guard())
	lib.add_animation("aim_stance", _anim_aim_stance())
	lib.add_animation("seated", _anim_seated())
	lib.add_animation("npc_fold_arms", _anim_idle())
	lib.add_animation("npc_talking", _anim_idle())
	return lib

func _anim_hit() -> Animation:
	var a := Animation.new()
	a.length = 0.28
	_add_rot_track(a, "Spine", [[0.0, Vector3.ZERO], [0.08, Vector3(0.28, 0.14, 0.0)], [0.28, Vector3.ZERO]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3.ZERO], [0.08, Vector3(0.24, 0.12, 0.0)], [0.28, Vector3.ZERO]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3.ZERO], [0.08, Vector3(0.14, -0.06, 0.0)], [0.28, Vector3.ZERO]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3.ZERO], [0.08, Vector3(0.22, -0.08, 0.0)], [0.28, Vector3.ZERO]], false)
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.04, 0.0, 0.11)], [0.08, Vector3(0.42, 0.0, 0.34)], [0.28, Vector3(0.04, 0.0, 0.11)]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.06, 0.0, -0.11)], [0.08, Vector3(0.36, 0.0, -0.32)], [0.28, Vector3(0.06, 0.0, -0.11)]], false)
	return a

func _anim_death() -> Animation:
	var a := Animation.new()
	a.length = 0.65
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.94, 0.0)], [0.65, Vector3(0.0, 0.18, 0.0)]], false)
	_add_rot_track(a, "Hips", [[0.0, Vector3.ZERO], [0.65, Vector3(-1.45, 0.0, 0.0)]], false)
	_add_rot_track(a, "Spine", [[0.0, Vector3.ZERO], [0.65, Vector3(0.15, 0.0, 0.0)]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3.ZERO], [0.65, Vector3(0.12, 0.0, 0.0)]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3.ZERO], [0.65, Vector3(0.14, 0.0, 0.0)]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3.ZERO], [0.65, Vector3(0.18, 0.12, 0.0)]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.06, 0.0, -0.11)], [0.65, Vector3(0.25, 0.0, -0.68)]], false)
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.04, 0.0, 0.11)], [0.65, Vector3(0.22, 0.0, 0.62)]], false)
	return a

func _anim_idle() -> Animation:
	# Natural 3.6s contrapposto breathing idle with relaxed arms and soft weight shift (U1).
	var a := Animation.new()
	a.length = 3.6
	a.loop_mode = Animation.LOOP_LINEAR
	_add_pos_track(a, "Hips", [
		[0.0, Vector3(-0.012, 0.934, 0.0)],
		[0.9, Vector3(0.004, 0.942, 0.0)],
		[1.8, Vector3(0.014, 0.938, 0.0)],
		[2.7, Vector3(-0.002, 0.944, 0.0)],
		[3.6, Vector3(-0.012, 0.934, 0.0)]
	])
	_add_rot_track(a, "Hips", [
		[0.0, Vector3(0.01, -0.08, -0.025)],
		[1.8, Vector3(-0.01, -0.03, 0.02)],
		[3.6, Vector3(0.01, -0.08, -0.025)]
	])
	_add_rot_track(a, "Spine", [
		[0.0, Vector3(-0.02, 0.04, 0.018)],
		[1.8, Vector3(0.018, 0.015, -0.014)],
		[3.6, Vector3(-0.02, 0.04, 0.018)]
	])
	_add_rot_track(a, "Chest", [
		[0.0, Vector3(-0.03, 0.04, 0.01)],
		[0.9, Vector3(0.02, 0.025, 0.0)],
		[1.8, Vector3(0.035, 0.015, -0.01)],
		[2.7, Vector3(0.01, 0.03, 0.0)],
		[3.6, Vector3(-0.03, 0.04, 0.01)]
	])
	_add_rot_track(a, "Neck", [
		[0.0, Vector3(0.01, -0.02, 0.0)],
		[1.8, Vector3(-0.015, 0.03, 0.01)],
		[3.6, Vector3(0.01, -0.02, 0.0)]
	])
	_add_rot_track(a, "Head", [
		[0.0, Vector3(0.015, -0.03, -0.01)],
		[1.8, Vector3(-0.01, 0.04, 0.015)],
		[3.6, Vector3(0.015, -0.03, -0.01)]
	])

	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.04, 0.0, -0.045)], [1.8, Vector3(0.02, 0.0, -0.035)], [3.6, Vector3(0.04, 0.0, -0.045)]])
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-0.08, 0.0, 0.0)], [1.8, Vector3(-0.05, 0.0, 0.0)], [3.6, Vector3(-0.08, 0.0, 0.0)]])
	_add_rot_track(a, "LeftFoot", [[0.0, Vector3(0.04, 0.0, 0.045)], [1.8, Vector3(0.03, 0.0, 0.035)], [3.6, Vector3(0.04, 0.0, 0.045)]])

	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(-0.03, 0.0, 0.045)], [1.8, Vector3(-0.05, 0.0, 0.055)], [3.6, Vector3(-0.03, 0.0, 0.045)]])
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-0.06, 0.0, 0.0)], [1.8, Vector3(-0.09, 0.0, 0.0)], [3.6, Vector3(-0.06, 0.0, 0.0)]])
	_add_rot_track(a, "RightFoot", [[0.0, Vector3(0.03, 0.0, -0.045)], [1.8, Vector3(0.04, 0.0, -0.055)], [3.6, Vector3(0.03, 0.0, -0.045)]])

	# Relaxed hanging arms with soft elbow bend (eliminates stiff clenched-fist battle stance in idle)
	_add_rot_track(a, "LeftShoulder", [[0.0, Vector3(0.0, 0.0, -0.02)], [1.8, Vector3(0.0, 0.0, -0.05)], [3.6, Vector3(0.0, 0.0, -0.02)]])
	_add_rot_track(a, "RightShoulder", [[0.0, Vector3(0.0, 0.0, 0.02)], [1.8, Vector3(0.0, 0.0, 0.05)], [3.6, Vector3(0.0, 0.0, 0.02)]])
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.02, 0.0, -0.07)], [1.8, Vector3(0.05, 0.02, -0.10)], [3.6, Vector3(0.02, 0.0, -0.07)]])
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.14, 0.0, 0.0)], [1.8, Vector3(0.20, 0.0, 0.0)], [3.6, Vector3(0.14, 0.0, 0.0)]])
	_add_rot_track(a, "LeftHand", [[0.0, Vector3(0.02, 0.0, 0.03)], [1.8, Vector3(-0.03, 0.0, 0.01)], [3.6, Vector3(0.02, 0.0, 0.03)]])
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.02, 0.0, 0.07)], [1.8, Vector3(0.04, -0.02, 0.10)], [3.6, Vector3(0.02, 0.0, 0.07)]])
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.16, 0.0, 0.0)], [1.8, Vector3(0.22, 0.0, 0.0)], [3.6, Vector3(0.16, 0.0, 0.0)]])
	_add_rot_track(a, "RightHand", [[0.0, Vector3(0.02, 0.0, -0.03)], [1.8, Vector3(-0.03, 0.0, -0.01)], [3.6, Vector3(0.02, 0.0, -0.03)]])
	return a

## 8-phase biomechanical walk or run cycle (dir_sign = +1 forward, -1 backward).
func _anim_gait(dur: float, dir_sign: float, is_run: bool) -> Animation:
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR
	var h_amp := 0.72 if is_run else 0.42
	var k_swing := -1.35 if is_run else -0.88
	var arm_amp := 0.80 if is_run else 0.36
	var arm_base := 0.92 if is_run else 0.34
	var lean := -0.14 if (is_run and dir_sign > 0.0) else (-0.06 if dir_sign > 0.0 else -0.04)
	var bob_lo := 0.875 if is_run else 0.908
	var bob_hi := 0.962 if is_run else 0.954
	var yaw_amp := 0.14 if is_run else 0.08

	# Double-frequency pelvis bob (2 steps per cycle)
	var p_keys := []
	var h_rot := []
	var s_rot := []
	var c_rot := []
	var lul_keys := []
	var lll_keys := []
	var lf_keys := []
	var lt_keys := []
	var rul_keys := []
	var rll_keys := []
	var rf_keys := []
	var rt_keys := []
	var lua_keys := []
	var lla_keys := []
	var rua_keys := []
	var rla_keys := []

	# 8 phases: 0..8 where step 8 closes cleanly to step 0
	for i in range(9):
		var u := float(i) / 8.0
		var t := u * dur
		var phase := u * TAU
		var s := sin(phase)
		var c := cos(phase)

		# Pelvis vertical bounce peaks at mid-stance (u=0.25, 0.75) and dips at loading (u=0.125, 0.625)
		var bob := lerpf(bob_lo, bob_hi, 0.5 - 0.5 * cos(phase * 2.0 + 0.55))
		p_keys.append([t, Vector3(0.0, bob, 0.0)])
		h_rot.append([t, Vector3(0.0, c * yaw_amp * dir_sign, s * 0.035)])
		s_rot.append([t, Vector3(lean * 0.55, -c * yaw_amp * 0.55 * dir_sign, 0.0)])
		c_rot.append([t, Vector3(lean * 0.45, -c * yaw_amp * 0.65 * dir_sign, 0.0)])

		# Right leg leads at u=0 (cos = +1 -> forward reach), Left leg opposite (cos = -1)
		var r_hip := dir_sign * c * h_amp
		var l_hip := dir_sign * (-c) * h_amp

		# Asymmetric knee curve: straight at strike (c=+1), small loading flex (u=0.125), deep swing flex (s<0)
		var r_swing_flex := maxf(0.0, -s * dir_sign)
		var r_load_flex := maxf(0.0, s * dir_sign) * (0.38 if is_run else 0.28)
		var r_knee := minf(-0.08, k_swing * pow(r_swing_flex, 0.85) - r_load_flex)

		var l_swing_flex := maxf(0.0, s * dir_sign)
		var l_load_flex := maxf(0.0, -s * dir_sign) * (0.38 if is_run else 0.28)
		var l_knee := minf(-0.08, k_swing * pow(l_swing_flex, 0.85) - l_load_flex)

		# Ankle dorsiflexion (+X) at heel strike/swing clearance, plantarflex (-X) at push-off
		var r_foot := dir_sign * (c * 0.16 - maxf(0.0, -c) * 0.18)
		var l_foot := dir_sign * ((-c) * 0.16 - maxf(0.0, c) * 0.18)
		var r_toe := maxf(0.0, -dir_sign * c) * 0.38
		var l_toe := maxf(0.0, dir_sign * c) * 0.38

		rul_keys.append([t, Vector3(r_hip, 0.0, 0.025)])
		rll_keys.append([t, Vector3(r_knee, 0.0, 0.0)])
		rf_keys.append([t, Vector3(r_foot, 0.0, 0.0)])
		rt_keys.append([t, Vector3(r_toe, 0.0, 0.0)])

		lul_keys.append([t, Vector3(l_hip, 0.0, -0.025)])
		lll_keys.append([t, Vector3(l_knee, 0.0, 0.0)])
		lf_keys.append([t, Vector3(l_foot, 0.0, 0.0)])
		lt_keys.append([t, Vector3(l_toe, 0.0, 0.0)])

		# Opposite arm swing with phase-lagged elbow bend
		var l_arm := dir_sign * c * arm_amp
		var r_arm := dir_sign * (-c) * arm_amp
		lua_keys.append([t, Vector3(l_arm, 0.0, -0.08)])
		lla_keys.append([t, Vector3(arm_base + maxf(0.0, l_arm) * 0.45, 0.0, 0.0)])
		rua_keys.append([t, Vector3(r_arm, 0.0, 0.08)])
		rla_keys.append([t, Vector3(arm_base + maxf(0.0, r_arm) * 0.45, 0.0, 0.0)])

	_add_pos_track(a, "Hips", p_keys)
	_add_rot_track(a, "Hips", h_rot)
	_add_rot_track(a, "Spine", s_rot)
	_add_rot_track(a, "Chest", c_rot)
	_add_rot_track(a, "Neck", [[0.0, Vector3(-lean * 0.45, 0.0, 0.0)], [dur * 0.5, Vector3(-lean * 0.50, 0.0, 0.0)], [dur, Vector3(-lean * 0.45, 0.0, 0.0)]])
	_add_rot_track(a, "Head", [[0.0, Vector3(-lean * 0.55, 0.0, 0.0)], [dur * 0.5, Vector3(-lean * 0.50, 0.0, 0.0)], [dur, Vector3(-lean * 0.55, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperLeg", lul_keys)
	_add_rot_track(a, "LeftLowerLeg", lll_keys)
	_add_rot_track(a, "LeftFoot", lf_keys)
	_add_rot_track(a, "LeftToes", lt_keys)
	_add_rot_track(a, "RightUpperLeg", rul_keys)
	_add_rot_track(a, "RightLowerLeg", rll_keys)
	_add_rot_track(a, "RightFoot", rf_keys)
	_add_rot_track(a, "RightToes", rt_keys)
	_add_rot_track(a, "LeftUpperArm", lua_keys)
	_add_rot_track(a, "LeftLowerArm", lla_keys)
	_add_rot_track(a, "RightUpperArm", rua_keys)
	_add_rot_track(a, "RightLowerArm", rla_keys)
	return a

## Lateral strafe gait (dir_sign = -1 left, +1 right).
func _anim_strafe(dur: float, dir_sign: float, is_run: bool) -> Animation:
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR
	var lat := 0.46 if is_run else 0.28
	var p_keys := []
	var lul_keys := []
	var lll_keys := []
	var rul_keys := []
	var rll_keys := []
	var lua_keys := []
	var lla_keys := []
	var rua_keys := []
	var rla_keys := []

	for i in range(5):
		var u := float(i) / 4.0
		var t := u * dur
		var s := sin(u * TAU)
		p_keys.append([t, Vector3(0.0, (0.89 if is_run else 0.91) + absf(s) * 0.04, 0.0)])
		# Left abduction is -Z, Right abduction is +Z
		lul_keys.append([t, Vector3(0.10, 0.0, -0.08 - s * dir_sign * lat)])
		lll_keys.append([t, Vector3(-0.20 - maxf(0.0, -s * dir_sign) * 0.45, 0.0, 0.0)])
		rul_keys.append([t, Vector3(0.10, 0.0, 0.08 - s * dir_sign * lat)])
		rll_keys.append([t, Vector3(-0.20 - maxf(0.0, s * dir_sign) * 0.45, 0.0, 0.0)])
		lua_keys.append([t, Vector3(0.22 + s * 0.14, 0.0, -0.18)])
		lla_keys.append([t, Vector3(0.65, 0.0, 0.0)])
		rua_keys.append([t, Vector3(0.22 - s * 0.14, 0.0, 0.18)])
		rla_keys.append([t, Vector3(0.65, 0.0, 0.0)])

	_add_pos_track(a, "Hips", p_keys)
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.08, 0.0, -dir_sign * 0.06)], [dur, Vector3(-0.08, 0.0, -dir_sign * 0.06)]])
	_add_rot_track(a, "Neck", [[0.0, Vector3(0.04, 0.0, dir_sign * 0.03)], [dur, Vector3(0.04, 0.0, dir_sign * 0.03)]])
	_add_rot_track(a, "Head", [[0.0, Vector3(0.04, 0.0, dir_sign * 0.03)], [dur, Vector3(0.04, 0.0, dir_sign * 0.03)]])
	_add_rot_track(a, "LeftUpperLeg", lul_keys)
	_add_rot_track(a, "LeftLowerLeg", lll_keys)
	_add_rot_track(a, "RightUpperLeg", rul_keys)
	_add_rot_track(a, "RightLowerLeg", rll_keys)
	_add_rot_track(a, "LeftUpperArm", lua_keys)
	_add_rot_track(a, "LeftLowerArm", lla_keys)
	_add_rot_track(a, "RightUpperArm", rua_keys)
	_add_rot_track(a, "RightLowerArm", rla_keys)
	return a

func _anim_crouch(moving: bool) -> Animation:
	var a := Animation.new()
	a.length = 0.85 if moving else 1.8
	a.loop_mode = Animation.LOOP_LINEAR
	if not moving:
		_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.65, 0.03)], [0.9, Vector3(0.0, 0.66, 0.03)], [1.8, Vector3(0.0, 0.65, 0.03)]])
		_add_rot_track(a, "Spine", [[0.0, Vector3(-0.18, 0.06, 0.0)], [1.8, Vector3(-0.18, 0.06, 0.0)]])
		_add_rot_track(a, "Chest", [[0.0, Vector3(-0.12, 0.08, 0.0)], [1.8, Vector3(-0.12, 0.08, 0.0)]])
		_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.84, 0.0, -0.08)], [1.8, Vector3(0.84, 0.0, -0.08)]])
		_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-1.42, 0.0, 0.0)], [1.8, Vector3(-1.42, 0.0, 0.0)]])
		_add_rot_track(a, "LeftFoot", [[0.0, Vector3(0.58, 0.0, 0.0)], [1.8, Vector3(0.58, 0.0, 0.0)]])
		_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(0.76, 0.0, 0.08)], [1.8, Vector3(0.76, 0.0, 0.08)]])
		_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-1.32, 0.0, 0.0)], [1.8, Vector3(-1.32, 0.0, 0.0)]])
		_add_rot_track(a, "RightFoot", [[0.0, Vector3(0.56, 0.0, 0.0)], [1.8, Vector3(0.56, 0.0, 0.0)]])
		_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.32, 0.0, -0.16)], [1.8, Vector3(0.32, 0.0, -0.16)]])
		_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.75, 0.0, 0.0)], [1.8, Vector3(0.75, 0.0, 0.0)]])
		_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.28, 0.0, 0.16)], [1.8, Vector3(0.28, 0.0, 0.16)]])
		_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.80, 0.0, 0.0)], [1.8, Vector3(0.80, 0.0, 0.0)]])
	else:
		var dur := a.length
		var p_keys := []
		var lul := []
		var lll := []
		var lf := []
		var rul := []
		var rll := []
		var rf := []
		for i in range(5):
			var u := float(i) / 4.0
			var t := u * dur
			var s := sin(u * TAU)
			p_keys.append([t, Vector3(0.0, 0.64 + absf(s) * 0.03, 0.02)])
			lul.append([t, Vector3(0.82 + s * 0.34, 0.0, -0.06)])
			lll.append([t, Vector3(-1.38 - maxf(0.0, s) * 0.28, 0.0, 0.0)])
			lf.append([t, Vector3(0.54 - s * 0.15, 0.0, 0.0)])
			rul.append([t, Vector3(0.82 - s * 0.34, 0.0, 0.06)])
			rll.append([t, Vector3(-1.38 - maxf(0.0, -s) * 0.28, 0.0, 0.0)])
			rf.append([t, Vector3(0.54 + s * 0.15, 0.0, 0.0)])
		_add_pos_track(a, "Hips", p_keys)
		_add_rot_track(a, "Spine", [[0.0, Vector3(-0.22, 0.0, 0.0)], [dur, Vector3(-0.22, 0.0, 0.0)]])
		_add_rot_track(a, "LeftUpperLeg", lul)
		_add_rot_track(a, "LeftLowerLeg", lll)
		_add_rot_track(a, "LeftFoot", lf)
		_add_rot_track(a, "RightUpperLeg", rul)
		_add_rot_track(a, "RightLowerLeg", rll)
		_add_rot_track(a, "RightFoot", rf)
		_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.36, 0.0, -0.15)], [dur * 0.5, Vector3(0.18, 0.0, -0.15)], [dur, Vector3(0.36, 0.0, -0.15)]])
		_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.82, 0.0, 0.0)], [dur, Vector3(0.82, 0.0, 0.0)]])
		_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.18, 0.0, 0.15)], [dur * 0.5, Vector3(0.36, 0.0, 0.15)], [dur, Vector3(0.18, 0.0, 0.15)]])
		_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.82, 0.0, 0.0)], [dur, Vector3(0.82, 0.0, 0.0)]])
	return a

func _anim_jump_rise() -> Animation:
	var a := Animation.new()
	a.length = 0.45
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.90, 0.0)], [0.45, Vector3(0.0, 0.96, 0.0)]], false)
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.10, 0.0, 0.0)], [0.45, Vector3(-0.04, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.15, 0.0, -0.06)], [0.45, Vector3(0.55, 0.0, -0.08)]], false)
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-0.35, 0.0, 0.0)], [0.45, Vector3(-0.95, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(-0.12, 0.0, 0.06)], [0.45, Vector3(-0.05, 0.0, 0.06)]], false)
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-0.28, 0.0, 0.0)], [0.45, Vector3(-0.48, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.45, 0.0, -0.35)], [0.45, Vector3(0.65, 0.0, -0.45)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.60, 0.0, 0.0)], [0.45, Vector3(0.75, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.35, 0.0, 0.35)], [0.45, Vector3(0.55, 0.0, 0.45)]], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.60, 0.0, 0.0)], [0.45, Vector3(0.75, 0.0, 0.0)]], false)
	return a

func _anim_fall_loop() -> Animation:
	var a := Animation.new()
	a.length = 0.8
	a.loop_mode = Animation.LOOP_LINEAR
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.94, 0.0)], [0.8, Vector3(0.0, 0.94, 0.0)]])
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.08, 0.0, 0.0)], [0.8, Vector3(-0.08, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.44, 0.0, -0.10)], [0.4, Vector3(0.48, 0.0, -0.11)], [0.8, Vector3(0.44, 0.0, -0.10)]])
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-0.78, 0.0, 0.0)], [0.8, Vector3(-0.78, 0.0, 0.0)]])
	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(0.18, 0.0, 0.10)], [0.4, Vector3(0.22, 0.0, 0.11)], [0.8, Vector3(0.18, 0.0, 0.10)]])
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-0.48, 0.0, 0.0)], [0.8, Vector3(-0.48, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.32, 0.0, -0.58)], [0.4, Vector3(0.40, 0.0, -0.66)], [0.8, Vector3(0.32, 0.0, -0.58)]])
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.68, 0.0, 0.0)], [0.8, Vector3(0.68, 0.0, 0.0)]])
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.32, 0.0, 0.58)], [0.4, Vector3(0.40, 0.0, 0.66)], [0.8, Vector3(0.32, 0.0, 0.58)]])
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.68, 0.0, 0.0)], [0.8, Vector3(0.68, 0.0, 0.0)]])
	return a

func _anim_land_recover() -> Animation:
	var a := Animation.new()
	a.length = 0.28
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.72, 0.0)], [0.28, Vector3(0.0, 0.94, 0.0)]], false)
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.24, 0.0, 0.0)], [0.28, Vector3(0.0, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.62, 0.0, -0.06)], [0.28, Vector3(0.04, 0.0, -0.04)]], false)
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-1.12, 0.0, 0.0)], [0.28, Vector3(-0.08, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(0.58, 0.0, 0.06)], [0.28, Vector3(-0.04, 0.0, 0.04)]], false)
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-1.06, 0.0, 0.0)], [0.28, Vector3(-0.08, 0.0, 0.0)]], false)
	return a

func _anim_dodge_roll() -> Animation:
	var a := Animation.new()
	a.length = 0.36
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.88, 0.0)], [0.16, Vector3(0.0, 0.56, 0.0)], [0.36, Vector3(0.0, 0.92, 0.0)]], false)
	_add_rot_track(a, "Hips", [[0.0, Vector3(-0.25, 0.0, 0.0)], [0.18, Vector3(-0.82, 0.25, 0.0)], [0.36, Vector3(0.0, 0.0, 0.0)]], false)
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.20, 0.0, 0.0)], [0.18, Vector3(-0.55, 0.0, 0.0)], [0.36, Vector3(0.0, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(0.45, 0.0, 0.0)], [0.18, Vector3(1.15, 0.0, -0.08)], [0.36, Vector3(0.05, 0.0, -0.05)]], false)
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-0.85, 0.0, 0.0)], [0.18, Vector3(-1.85, 0.0, 0.0)], [0.36, Vector3(-0.10, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(0.40, 0.0, 0.0)], [0.18, Vector3(1.05, 0.0, 0.08)], [0.36, Vector3(-0.04, 0.0, 0.05)]], false)
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-0.75, 0.0, 0.0)], [0.18, Vector3(-1.75, 0.0, 0.0)], [0.36, Vector3(-0.08, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.55, 0.0, 0.15)], [0.18, Vector3(1.10, 0.0, 0.35)], [0.36, Vector3(0.06, 0.0, -0.11)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.95, 0.0, 0.0)], [0.18, Vector3(1.55, 0.0, 0.0)], [0.36, Vector3(0.32, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.55, 0.0, -0.15)], [0.18, Vector3(1.05, 0.0, -0.35)], [0.36, Vector3(0.04, 0.0, 0.11)]], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.95, 0.0, 0.0)], [0.18, Vector3(1.55, 0.0, 0.0)], [0.36, Vector3(0.36, 0.0, 0.0)]], false)
	return a

## Forehand horizontal slash across -Z (Right -> Left). RightHand peaks cleanly in -Z!
func _anim_combo_1() -> Animation:
	var a := Animation.new()
	a.length = 0.36
	_add_rot_track(a, "Spine", [[0.0, Vector3.ZERO], [0.07, Vector3(0.04, -0.24, 0.0)], [0.17, Vector3(-0.14, 0.28, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3.ZERO], [0.07, Vector3(0.05, -0.30, 0.0)], [0.17, Vector3(-0.12, 0.36, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3.ZERO], [0.07, Vector3(0.02, 0.16, 0.0)], [0.17, Vector3(0.04, -0.18, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3.ZERO], [0.07, Vector3(-0.02, 0.24, 0.0)], [0.17, Vector3(0.02, -0.28, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "RightShoulder", [[0.0, Vector3.ZERO], [0.07, Vector3(0.0, -0.16, 0.0)], [0.17, Vector3(0.0, 0.24, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftShoulder", [[0.0, Vector3.ZERO], [0.07, Vector3(0.0, 0.10, 0.0)], [0.17, Vector3(0.0, -0.16, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "RightUpperArm", [
		[0.0, Vector3(0.25, 0.0, 0.15)],
		[0.07, Vector3(0.95, 0.15, 0.85)],
		[0.17, Vector3(1.52, -0.10, -0.45)],
		[0.36, Vector3(0.04, 0.0, 0.11)]
	], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.45, 0.0, 0.0)], [0.07, Vector3(0.95, 0.0, 0.0)], [0.17, Vector3(0.34, 0.0, 0.0)], [0.36, Vector3(0.36, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightHand", [[0.0, Vector3.ZERO], [0.07, Vector3(-0.26, 0.0, -0.18)], [0.17, Vector3(0.32, 0.12, 0.14)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.10, 0.0, -0.14)], [0.07, Vector3(0.42, 0.0, -0.25)], [0.17, Vector3(-0.22, 0.0, -0.36)], [0.36, Vector3(0.06, 0.0, -0.11)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.40, 0.0, 0.0)], [0.17, Vector3(0.85, 0.0, 0.0)], [0.36, Vector3(0.32, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftHand", [[0.0, Vector3.ZERO], [0.17, Vector3(0.12, 0.0, -0.10)], [0.36, Vector3.ZERO]], false)
	return a

## Reverse backhand cleave across -Z (Left -> Right). RightHand peaks cleanly in -Z!
func _anim_combo_2() -> Animation:
	var a := Animation.new()
	a.length = 0.36
	_add_rot_track(a, "Spine", [[0.0, Vector3.ZERO], [0.07, Vector3(0.04, 0.24, 0.0)], [0.17, Vector3(-0.18, -0.16, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3.ZERO], [0.07, Vector3(0.04, 0.30, 0.0)], [0.17, Vector3(-0.16, -0.20, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3.ZERO], [0.07, Vector3(0.02, -0.16, 0.0)], [0.17, Vector3(0.04, 0.14, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3.ZERO], [0.07, Vector3(-0.02, -0.24, 0.0)], [0.17, Vector3(0.02, 0.18, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "RightShoulder", [[0.0, Vector3.ZERO], [0.07, Vector3(0.0, 0.18, 0.0)], [0.17, Vector3(0.0, -0.08, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftShoulder", [[0.0, Vector3.ZERO], [0.07, Vector3(0.0, -0.12, 0.0)], [0.17, Vector3(0.0, 0.12, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "RightUpperArm", [
		[0.0, Vector3(0.90, 0.0, -0.30)],
		[0.07, Vector3(1.28, -0.15, -0.68)],
		[0.17, Vector3(1.56, 0.08, 0.34)],
		[0.36, Vector3(0.04, 0.0, 0.11)]
	], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.55, 0.0, 0.0)], [0.07, Vector3(0.92, 0.0, 0.0)], [0.17, Vector3(0.24, 0.0, 0.0)], [0.36, Vector3(0.36, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightHand", [[0.0, Vector3.ZERO], [0.07, Vector3(-0.22, 0.0, 0.22)], [0.17, Vector3(0.28, -0.10, -0.16)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.10, 0.0, -0.15)], [0.07, Vector3(-0.18, 0.0, -0.32)], [0.17, Vector3(0.45, 0.0, -0.24)], [0.36, Vector3(0.06, 0.0, -0.11)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.45, 0.0, 0.0)], [0.17, Vector3(0.75, 0.0, 0.0)], [0.36, Vector3(0.32, 0.0, 0.0)]], false)
	_add_rot_track(a, "LeftHand", [[0.0, Vector3.ZERO], [0.17, Vector3(0.10, 0.0, 0.08)], [0.36, Vector3.ZERO]], false)
	return a

## Heavy overhead downward finisher into -Z.
func _anim_combo_3() -> Animation:
	var a := Animation.new()
	a.length = 0.45
	_add_rot_track(a, "Spine", [[0.0, Vector3.ZERO], [0.11, Vector3(0.14, -0.06, 0.0)], [0.22, Vector3(-0.26, 0.10, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3.ZERO], [0.11, Vector3(0.18, -0.08, 0.0)], [0.22, Vector3(-0.24, 0.14, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3.ZERO], [0.11, Vector3(-0.12, 0.04, 0.0)], [0.22, Vector3(0.14, -0.06, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3.ZERO], [0.11, Vector3(-0.18, 0.06, 0.0)], [0.22, Vector3(0.18, -0.08, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "RightShoulder", [[0.0, Vector3.ZERO], [0.11, Vector3(-0.12, 0.0, 0.0)], [0.22, Vector3(0.18, 0.14, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "RightUpperArm", [
		[0.0, Vector3(0.85, 0.0, 0.15)],
		[0.11, Vector3(2.72, 0.0, 0.14)],
		[0.22, Vector3(0.98, 0.0, -0.18)],
		[0.45, Vector3(0.04, 0.0, 0.11)]
	], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.50, 0.0, 0.0)], [0.11, Vector3(0.48, 0.0, 0.0)], [0.22, Vector3(0.24, 0.0, 0.0)], [0.45, Vector3(0.36, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightHand", [[0.0, Vector3.ZERO], [0.11, Vector3(-0.42, 0.0, 0.0)], [0.22, Vector3(0.46, 0.0, 0.0)], [0.45, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.25, 0.0, -0.18)], [0.11, Vector3(1.55, 0.0, -0.25)], [0.22, Vector3(-0.25, 0.0, -0.32)], [0.45, Vector3(0.06, 0.0, -0.11)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.45, 0.0, 0.0)], [0.11, Vector3(0.70, 0.0, 0.0)], [0.45, Vector3(0.32, 0.0, 0.0)]], false)
	return a

func _anim_parry_guard() -> Animation:
	var a := Animation.new()
	a.length = 0.36
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.08, 0.22, 0.0)], [0.18, Vector3(-0.08, 0.22, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Chest", [[0.0, Vector3(-0.06, 0.24, 0.0)], [0.18, Vector3(-0.06, 0.24, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Neck", [[0.0, Vector3(0.04, -0.16, 0.0)], [0.18, Vector3(0.04, -0.16, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "Head", [[0.0, Vector3(0.06, -0.20, 0.0)], [0.18, Vector3(0.06, -0.20, 0.0)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.45, 0.0, 0.15)], [0.09, Vector3(1.25, 0.0, -0.32)], [0.24, Vector3(1.25, 0.0, -0.32)], [0.36, Vector3(0.04, 0.0, 0.11)]], false)
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.55, 0.0, 0.0)], [0.09, Vector3(1.22, 0.0, 0.0)], [0.24, Vector3(1.22, 0.0, 0.0)], [0.36, Vector3(0.36, 0.0, 0.0)]], false)
	_add_rot_track(a, "RightHand", [[0.0, Vector3.ZERO], [0.09, Vector3(0.18, 0.0, 0.42)], [0.24, Vector3(0.18, 0.0, 0.42)], [0.36, Vector3.ZERO]], false)
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.45, 0.0, -0.15)], [0.09, Vector3(1.05, 0.0, 0.22)], [0.24, Vector3(1.05, 0.0, 0.22)], [0.36, Vector3(0.06, 0.0, -0.11)]], false)
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.55, 0.0, 0.0)], [0.09, Vector3(1.10, 0.0, 0.0)], [0.24, Vector3(1.10, 0.0, 0.0)], [0.36, Vector3(0.32, 0.0, 0.0)]], false)
	return a

func _anim_aim_stance() -> Animation:
	var a := Animation.new()
	a.length = 0.8
	a.loop_mode = Animation.LOOP_LINEAR
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.05, 0.12, 0.0)], [0.8, Vector3(-0.05, 0.12, 0.0)]])
	_add_rot_track(a, "Chest", [[0.0, Vector3(-0.04, 0.16, 0.0)], [0.8, Vector3(-0.04, 0.16, 0.0)]])
	_add_rot_track(a, "Neck", [[0.0, Vector3(0.03, -0.12, 0.0)], [0.8, Vector3(0.03, -0.12, 0.0)]])
	_add_rot_track(a, "Head", [[0.0, Vector3(0.04, -0.14, 0.0)], [0.8, Vector3(0.04, -0.14, 0.0)]])
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(1.48, 0.0, -0.06)], [0.4, Vector3(1.50, 0.0, -0.06)], [0.8, Vector3(1.48, 0.0, -0.06)]])
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.24, 0.0, 0.0)], [0.8, Vector3(0.24, 0.0, 0.0)]])
	_add_rot_track(a, "RightHand", [[0.0, Vector3(0.08, 0.0, 0.0)], [0.8, Vector3(0.08, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.85, 0.0, 0.16)], [0.8, Vector3(0.85, 0.0, 0.16)]])
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.92, 0.0, 0.0)], [0.8, Vector3(0.92, 0.0, 0.0)]])
	return a

func _anim_seated() -> Animation:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	_add_pos_track(a, "Hips", [[0.0, Vector3(0.0, 0.72, 0.0)], [1.0, Vector3(0.0, 0.72, 0.0)]])
	_add_rot_track(a, "Spine", [[0.0, Vector3(-0.05, 0.0, 0.0)], [1.0, Vector3(-0.05, 0.0, 0.0)]])
	_add_rot_track(a, "Neck", [[0.0, Vector3(0.02, 0.0, 0.0)], [1.0, Vector3(0.02, 0.0, 0.0)]])
	_add_rot_track(a, "Head", [[0.0, Vector3(0.02, 0.0, 0.0)], [1.0, Vector3(0.02, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperLeg", [[0.0, Vector3(1.38, 0.0, -0.08)], [1.0, Vector3(1.38, 0.0, -0.08)]])
	_add_rot_track(a, "LeftLowerLeg", [[0.0, Vector3(-1.42, 0.0, 0.0)], [1.0, Vector3(-1.42, 0.0, 0.0)]])
	_add_rot_track(a, "LeftFoot", [[0.0, Vector3(0.06, 0.0, 0.0)], [1.0, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, "RightUpperLeg", [[0.0, Vector3(1.38, 0.0, 0.08)], [1.0, Vector3(1.38, 0.0, 0.08)]])
	_add_rot_track(a, "RightLowerLeg", [[0.0, Vector3(-1.42, 0.0, 0.0)], [1.0, Vector3(-1.42, 0.0, 0.0)]])
	_add_rot_track(a, "RightFoot", [[0.0, Vector3(0.06, 0.0, 0.0)], [1.0, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, "LeftUpperArm", [[0.0, Vector3(0.76, 0.0, 0.08)], [1.0, Vector3(0.76, 0.0, 0.08)]])
	_add_rot_track(a, "LeftLowerArm", [[0.0, Vector3(0.82, 0.0, 0.0)], [1.0, Vector3(0.82, 0.0, 0.0)]])
	_add_rot_track(a, "RightUpperArm", [[0.0, Vector3(0.76, 0.0, -0.08)], [1.0, Vector3(0.76, 0.0, -0.08)]])
	_add_rot_track(a, "RightLowerArm", [[0.0, Vector3(0.82, 0.0, 0.0)], [1.0, Vector3(0.82, 0.0, 0.0)]])
	return a
