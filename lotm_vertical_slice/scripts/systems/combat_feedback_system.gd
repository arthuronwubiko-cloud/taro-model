class_name CombatFeedbackSystem
extends Node

signal impact_triggered(amount: float, heavy: bool)

const LIGHT_HITSTOP_SEC := 0.035
const HEAVY_HITSTOP_SEC := 0.075
const FINISHER_HITSTOP_SEC := 0.095

const BRASS_SPARK_COLOR := Color(0.784, 0.608, 0.235, 0.94)
const PARCHMENT_CORE_COLOR := Color(0.918, 0.878, 0.800, 0.96)
const SHATTER_CYAN_COLOR := Color(0.320, 0.900, 1.000, 0.92)
const SHATTER_VIOLET_COLOR := Color(0.620, 0.400, 0.980, 0.92)

var player: PlayerController
var world: WorldManager
var _impact_player: AudioStreamPlayer
var _impact_playback: AudioStreamGeneratorPlayback
var _impact_remaining: float = 0.0
var _impact_phase: float = 0.0
var _hit_stop_until_ms: int = 0
var _hit_stop_previous_scale: float = 1.0

func setup(ply: PlayerController, wld: WorldManager) -> void:
	player = ply
	world = wld
	_impact_player = AudioStreamPlayer.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.12
	_impact_player.stream = generator
	_impact_player.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") != -1 else &"Master"
	_impact_player.volume_db = -7.0
	add_child(_impact_player)

func _exit_tree() -> void:
	if _hit_stop_until_ms > 0:
		Engine.time_scale = _hit_stop_previous_scale
		_hit_stop_until_ms = 0

func _process(delta: float) -> void:
	if _hit_stop_until_ms > 0 and Time.get_ticks_msec() >= _hit_stop_until_ms:
		Engine.time_scale = _hit_stop_previous_scale
		_hit_stop_until_ms = 0
	if _impact_remaining > 0.0 and _impact_player and _impact_player.playing:
		_impact_remaining = maxf(0.0, _impact_remaining - delta)
		if _impact_playback == null:
			_impact_playback = _impact_player.get_stream_playback()
		if _impact_playback != null:
			var frames_to_push := mini(512, int(_impact_remaining * 22050.0))
			for i in range(frames_to_push):
				var envelope := clampf(_impact_remaining / 0.10, 0.0, 1.0)
				_impact_phase += TAU * 74.0 / 22050.0
				var tone := sin(_impact_phase) * 0.32
				var noise := (randf() * 2.0 - 1.0) * 0.18
				var sample := (tone + noise) * envelope
				_impact_playback.push_frame(Vector2(sample, sample))
	elif _impact_remaining <= 0.0:
		_impact_playback = null

func get_evolution_vfx_tier() -> int:
	if player != null and is_instance_valid(player):
		return player.get_evolution_vfx_tier()
	return 0

func _get_sequence_rank() -> int:
	if player != null and is_instance_valid(player) and player.progression != null:
		return clampi(player.progression.sequence_rank, 0, 10)
	return 10

func _get_contact_normal(position: Vector3) -> Vector3:
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		var delta_pos := position - (player.global_position + Vector3(0.0, 1.1, 0.0))
		if delta_pos.length_squared() > 0.0025:
			return delta_pos.normalized()
		return -player.transform.basis.z.normalized()
	return Vector3.UP

func _resolve_hitstop_duration(heavy: bool, hit_kind: String) -> float:
	if hit_kind == "parry" or hit_kind == "finisher":
		return FINISHER_HITSTOP_SEC
	var seq_rank := _get_sequence_rank()
	var evo_tier := get_evolution_vfx_tier()
	if heavy and (seq_rank <= 4 or evo_tier >= 2):
		return FINISHER_HITSTOP_SEC
	return HEAVY_HITSTOP_SEC if heavy else LIGHT_HITSTOP_SEC

func register_hit(amount: float, position: Vector3, heavy: bool = false, hit_kind: String = "strike") -> void:
	var strength := clampf(amount / 45.0, 0.20, 1.25)
	var evo_tier := get_evolution_vfx_tier()
	var seq_rank := _get_sequence_rank()
	var seq_factor := float(10 - seq_rank) / 10.0

	if player != null and is_instance_valid(player):
		if player.camera_shake_enabled:
			var shake_scale := 1.0 + float(evo_tier) * 0.12
			player.trigger_camera_shake(strength * (1.35 if heavy else 1.0) * shake_scale, 0.18 if heavy else 0.11)
		if heavy and not player.reduced_motion and (evo_tier >= 2 or hit_kind == "finisher"):
			player.trigger_fov_kick(1.5 + seq_factor * 1.2, 0.14)
		player.pad_rumble(0.45 + strength * 0.25, 0.20 + strength * 0.45, 0.14 if heavy else 0.09)

	if world != null and is_instance_valid(world):
		var primary_tint := Color(1.0, 0.68, 0.20, 0.92) if heavy else Color(0.78, 0.90, 1.0, 0.86)
		var secondary_tint := PARCHMENT_CORE_COLOR
		if player != null and is_instance_valid(player) and player.progression != null and player.progression.sequence_rank <= 9:
			var pal := player.get_active_pathway_vfx_colors()
			var path_col: Color = pal.get("emissive", primary_tint) as Color
			primary_tint = primary_tint.lerp(path_col, 0.35 + seq_factor * 0.45)
			secondary_tint = PARCHMENT_CORE_COLOR.lerp(path_col, 0.25)

		var burst_radius := (1.35 if heavy else 0.75) * (1.0 + seq_factor * 0.28 + float(evo_tier) * 0.08)
		var contact_dir := _get_contact_normal(position)
		world.spawn_vfx_burst(position, primary_tint, burst_radius, heavy, contact_dir, false)
		var spark_count := (3 if heavy else 2) + evo_tier
		world.spawn_directional_sparks(position, contact_dir, primary_tint, secondary_tint, spark_count, 0.36 if heavy else 0.24, 6.5 + float(evo_tier) * 1.5, heavy)

		if heavy and (evo_tier >= 1 or hit_kind == "finisher"):
			world.spawn_shockwave_ring(position, primary_tint, burst_radius * 1.45, 0.24, Vector3.UP, secondary_tint, 2.2 + seq_factor * 0.6)

	_start_hit_stop(_resolve_hitstop_duration(heavy, hit_kind))
	if AudioManager.instance != null:
		var hit_cue := "crit" if (heavy or hit_kind == "finisher") else "hit"
		AudioManager.instance.play_sfx_3d(hit_cue, position, -1.0 if heavy else -2.5, 0.08, 48.0)
	else:
		_start_impact_sound(strength)
	impact_triggered.emit(amount, heavy)

func trigger_parry_feedback(position: Vector3, is_critical: bool = true, reflect_damage: float = 0.0) -> void:
	var evo_tier := get_evolution_vfx_tier()
	var seq_factor := float(10 - _get_sequence_rank()) / 10.0
	var strength := clampf(maxf(reflect_damage, 28.0) / 40.0, 0.55, 1.35)

	if player != null and is_instance_valid(player):
		if player.camera_shake_enabled:
			player.trigger_camera_shake(strength * (1.15 if is_critical else 0.75), 0.16 if is_critical else 0.10)
		if is_critical and not player.reduced_motion:
			player.trigger_fov_kick(1.5, 0.16)
		player.pad_rumble(0.85 if is_critical else 0.50, 0.60 if is_critical else 0.30, 0.20 if is_critical else 0.12)

	if world != null and is_instance_valid(world):
		var contact_dir := _get_contact_normal(position)
		var spark_count := (7 if is_critical else 4) + evo_tier
		world.spawn_vfx_burst(position, BRASS_SPARK_COLOR, (1.45 if is_critical else 1.0) * (1.0 + seq_factor * 0.2), is_critical, contact_dir, false)
		world.spawn_directional_sparks(position, contact_dir, BRASS_SPARK_COLOR, PARCHMENT_CORE_COLOR, spark_count, 0.38, 8.5 + float(evo_tier) * 1.2, is_critical)
		world.spawn_shockwave_ring(position, BRASS_SPARK_COLOR, (2.4 if is_critical else 1.55) * (1.0 + float(evo_tier) * 0.14), 0.26, Vector3.UP, PARCHMENT_CORE_COLOR, 2.5 + seq_factor * 0.6)

	_start_hit_stop(FINISHER_HITSTOP_SEC if is_critical else 0.055)
	if AudioManager.instance != null:
		AudioManager.instance.play_sfx_3d("parry", position, -0.5 if is_critical else -2.0, 0.06, 52.0)
	else:
		_start_impact_sound(strength)

func trigger_shield_shatter_feedback(position: Vector3, scale_mult: float = 1.0) -> void:
	var evo_tier := get_evolution_vfx_tier()
	var seq_factor := float(10 - _get_sequence_rank()) / 10.0
	var eff_scale := clampf(scale_mult, 0.6, 2.2) * (1.0 + float(evo_tier) * 0.14)

	if player != null and is_instance_valid(player):
		if player.camera_shake_enabled:
			player.trigger_camera_shake(0.85 * clampf(eff_scale, 0.8, 1.5), 0.18)
		player.pad_rumble(0.75, 0.55, 0.18)

	if world != null and is_instance_valid(world):
		var contact_dir := _get_contact_normal(position)
		world.spawn_vfx_burst(position, SHATTER_CYAN_COLOR, 1.55 * eff_scale, true, contact_dir, false)
		world.spawn_directional_sparks(position, contact_dir, SHATTER_CYAN_COLOR, SHATTER_VIOLET_COLOR, 6 + evo_tier, 0.42, 8.8, true)
		world.spawn_shockwave_ring(position, SHATTER_VIOLET_COLOR, 2.6 * eff_scale, 0.30, Vector3.UP, SHATTER_CYAN_COLOR, 2.4 + seq_factor * 0.6)

	_start_hit_stop(HEAVY_HITSTOP_SEC if evo_tier < 2 else FINISHER_HITSTOP_SEC)
	if AudioManager.instance != null:
		AudioManager.instance.play_sfx_3d("shield_shatter", position, -0.5, 0.06, 56.0)
	else:
		_start_impact_sound(1.05)

func _start_hit_stop(duration: float) -> void:
	var target_until := Time.get_ticks_msec() + maxi(1, int(duration * 1000.0))
	if _hit_stop_until_ms > 0:
		_hit_stop_until_ms = maxi(_hit_stop_until_ms, target_until)
		return
	_hit_stop_previous_scale = Engine.time_scale
	Engine.time_scale = 0.18
	_hit_stop_until_ms = target_until

func _start_impact_sound(strength: float) -> void:
	if _impact_player == null or not _impact_player.is_inside_tree():
		return
	_impact_remaining = clampf(0.10 + strength * 0.05, 0.10, 0.18)
	_impact_phase = 0.0
	if not _impact_player.playing:
		_impact_player.play()
		_impact_playback = _impact_player.get_stream_playback()

