class_name SessionTelemetrySummary
extends Node

## Phase 4: 100% Offline Local "Hero Report Card" Telemetry.
## Tracks combat mastery metrics locally (zero network calls) by listening to
## TarosEventBus and produces a graded session summary for milestone screens.

signal milestone_recorded(metric_name: String, new_value: Variant)

var parries_landed: int = 0
var posture_breaks: int = 0
var ripostes_landed: int = 0
var total_riposte_damage: float = 0.0
var boss_phases_triggered: int = 0
var enemies_defeated: int = 0
var acoustic_zones_visited: Dictionary = {}
var session_start_ms: int = 0
var _bus_bound: bool = false


func _init() -> void:
	session_start_ms = Time.get_ticks_msec()


func bind_event_bus() -> void:
	if _bus_bound:
		return
	_bus_bound = true
	var bus := TarosEventBus.get_bus()
	bus.player_perfect_parry.connect(func(_attacker: Node3D, _pos: Vector3):
		parries_landed += 1
		milestone_recorded.emit("parries_landed", parries_landed)
	)
	bus.enemy_posture_broken.connect(func(_enemy: Node3D, _sp: String, _pos: Vector3):
		posture_breaks += 1
		milestone_recorded.emit("posture_breaks", posture_breaks)
	)
	bus.enemy_riposte_landed.connect(func(_enemy: Node3D, dmg: float, _pos: Vector3):
		ripostes_landed += 1
		total_riposte_damage += maxf(0.0, dmg)
		milestone_recorded.emit("ripostes_landed", ripostes_landed)
	)
	bus.boss_phase_changed.connect(func(_boss: Node3D, _sp: String, _phase: int):
		boss_phases_triggered += 1
		milestone_recorded.emit("boss_phases_triggered", boss_phases_triggered)
	)
	bus.acoustic_zone_changed.connect(func(_prev_z: String, next_z: String):
		acoustic_zones_visited[next_z] = true
	)


func record_enemy_defeated() -> void:
	enemies_defeated += 1
	milestone_recorded.emit("enemies_defeated", enemies_defeated)


func compute_mastery_grade() -> String:
	var score: int = (
		parries_landed * 15
		+ posture_breaks * 20
		+ ripostes_landed * 15
		+ boss_phases_triggered * 25
		+ enemies_defeated * 8
	)
	if score >= 120:
		return "S"
	if score >= 70:
		return "A"
	if score >= 30:
		return "B"
	return "C"


func get_report_card() -> Dictionary:
	var elapsed_sec: float = maxf(0.0, float(Time.get_ticks_msec() - session_start_ms) * 0.001)
	return {
		"grade": compute_mastery_grade(),
		"parries_landed": parries_landed,
		"posture_breaks": posture_breaks,
		"ripostes_landed": ripostes_landed,
		"total_riposte_damage": snappedf(total_riposte_damage, 0.1),
		"boss_phases_triggered": boss_phases_triggered,
		"enemies_defeated": enemies_defeated,
		"acoustic_zones_explored": acoustic_zones_visited.size(),
		"session_duration_sec": snappedf(elapsed_sec, 0.1),
	}
