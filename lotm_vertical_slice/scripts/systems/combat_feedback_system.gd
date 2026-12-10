class_name CombatFeedbackSystem
extends Node

signal impact_triggered(amount: float, heavy: bool)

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
	_impact_player.volume_db = -7.0
	add_child(_impact_player)

func _process(_delta: float) -> void:
	if _hit_stop_until_ms > 0 and Time.get_ticks_msec() >= _hit_stop_until_ms:
		Engine.time_scale = _hit_stop_previous_scale
		_hit_stop_until_ms = 0
	if _impact_remaining > 0.0 and _impact_player and _impact_player.playing:
		_impact_remaining = maxf(0.0, _impact_remaining - _delta)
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

func register_hit(amount: float, position: Vector3, heavy: bool = false) -> void:
	var strength := clampf(amount / 45.0, 0.20, 1.20)
	if player:
		if player.camera_shake_enabled:
			player.trigger_camera_shake(strength * (1.35 if heavy else 1.0), 0.18 if heavy else 0.11)
		player.pad_rumble(0.45 + strength * 0.25, 0.20 + strength * 0.45, 0.14 if heavy else 0.09)
	if world:
		world.spawn_vfx_burst(position, Color(1.0, 0.68, 0.20, 0.92) if heavy else Color(0.78, 0.90, 1.0, 0.86), 1.35 if heavy else 0.75, heavy)
	_start_hit_stop(0.075 if heavy else 0.035)
	_start_impact_sound(strength)
	impact_triggered.emit(amount, heavy)

func _start_hit_stop(duration: float) -> void:
	if _hit_stop_until_ms > 0:
		return
	_hit_stop_previous_scale = Engine.time_scale
	Engine.time_scale = 0.18
	_hit_stop_until_ms = Time.get_ticks_msec() + maxi(1, int(duration * 1000.0))

func _start_impact_sound(strength: float) -> void:
	if _impact_player == null:
		return
	_impact_remaining = clampf(0.10 + strength * 0.05, 0.10, 0.18)
	_impact_phase = 0.0
	if not _impact_player.playing:
		_impact_player.play()
		_impact_playback = _impact_player.get_stream_playback()
