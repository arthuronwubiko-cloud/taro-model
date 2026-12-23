class_name TarosEventBus
extends RefCounted

## Typed global EventBus for decoupled AAA cross-system signaling.
## Replaces fragile `has_method()` duck-typing across combat, audio, AI, and HUD.

signal enemy_posture_broken(enemy: Node3D, species_name: String, world_pos: Vector3)
signal enemy_riposte_landed(enemy: Node3D, damage: float, world_pos: Vector3)
signal player_perfect_parry(attacker: Node3D, world_pos: Vector3)
signal combat_intensity_changed(intensity: float, active_attacker_count: int)
signal acoustic_zone_changed(previous_zone: String, current_zone: String)
signal boss_phase_changed(boss: Node3D, species_name: String, phase: int)

static var _instance: TarosEventBus = null


static func get_bus() -> TarosEventBus:
	if _instance == null:
		_instance = TarosEventBus.new()
	return _instance


static func reset_for_tests() -> void:
	_instance = TarosEventBus.new()


static func clear_for_shutdown() -> void:
	_instance = null
