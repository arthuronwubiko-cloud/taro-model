class_name CombatSquadDirector
extends RefCounted

## AAA Squad Combat Coordinator (Attack Token + Tactical Flanking Ring).
## Prevents simultaneous enemy dogpiling by limiting active melee attackers
## and assigning circling/flanking positions to waiting squad members.

const DEFAULT_MAX_TOKENS := 2
const TOKEN_LEASE_TTL_SEC := 2.6

static var _instance: CombatSquadDirector = null

var max_tokens: int = DEFAULT_MAX_TOKENS
var _active_tokens: Dictionary = {} # instance_id -> {"expiry": float, "weight": int}
var _flank_slots: Dictionary = {} # instance_id -> int (slot index)


static func get_director() -> CombatSquadDirector:
	if _instance == null:
		_instance = CombatSquadDirector.new()
	return _instance


static func reset_for_tests() -> void:
	_instance = CombatSquadDirector.new()


static func clear_for_shutdown() -> void:
	_instance = null


func _now_sec() -> float:
	return float(Time.get_ticks_msec()) * 0.001


func _prune_expired(now_s: float) -> void:
	var expired_ids: Array = []
	for eid in _active_tokens.keys():
		var rec: Dictionary = _active_tokens[eid] as Dictionary
		var expiry: float = float(rec.get("expiry", 0.0))
		if now_s >= expiry or not is_instance_id_valid(int(eid)):
			expired_ids.append(eid)
	for eid in expired_ids:
		_active_tokens.erase(eid)

	var dead_slots: Array = []
	for eid in _flank_slots.keys():
		if not is_instance_id_valid(int(eid)):
			dead_slots.append(eid)
	for eid in dead_slots:
		_flank_slots.erase(eid)


func get_used_token_weight() -> int:
	_prune_expired(_now_sec())
	var total: int = 0
	for rec_v in _active_tokens.values():
		var rec: Dictionary = rec_v as Dictionary
		total += int(rec.get("weight", 1))
	return total


func get_active_attacker_count() -> int:
	_prune_expired(_now_sec())
	return _active_tokens.size()


func request_attack_token(enemy: Object, is_boss: bool = false, lease_sec: float = TOKEN_LEASE_TTL_SEC) -> bool:
	if enemy == null:
		return false
	var eid: int = enemy.get_instance_id()
	var now_s: float = _now_sec()
	_prune_expired(now_s)

	if _active_tokens.has(eid):
		var cur: Dictionary = _active_tokens[eid] as Dictionary
		cur["expiry"] = now_s + maxf(0.5, lease_sec)
		_active_tokens[eid] = cur
		return true

	var weight: int = 2 if is_boss else 1
	var used: int = get_used_token_weight()
	# Bosses can always claim a token if no other boss holds one, ensuring boss fights never stall.
	if used + weight > max_tokens and not (is_boss and used < max_tokens):
		return false

	_active_tokens[eid] = {
		"expiry": now_s + maxf(0.5, lease_sec),
		"weight": weight,
	}
	_emit_intensity()
	return true


func has_attack_token(enemy: Object) -> bool:
	if enemy == null:
		return false
	_prune_expired(_now_sec())
	return _active_tokens.has(enemy.get_instance_id())


func release_attack_token(enemy: Object) -> void:
	if enemy == null:
		return
	var eid: int = enemy.get_instance_id()
	if _active_tokens.erase(eid):
		_emit_intensity()
	_flank_slots.erase(eid)


func get_flank_target_position(enemy: Node3D, target_pos: Vector3, orbit_radius: float = 5.2, time_sec: float = 0.0) -> Vector3:
	if enemy == null:
		return target_pos
	var eid: int = enemy.get_instance_id()
	if not _flank_slots.has(eid):
		_flank_slots[eid] = _flank_slots.size()
	var slot_idx: int = int(_flank_slots[eid])
	# Distribute waiting enemies around a readable flanking arc behind/beside the active attacker.
	var base_angle: float = float(slot_idx % 6) * (TAU / 6.0) + 0.52
	var drift: float = sin(time_sec * 0.55 + float(slot_idx)) * 0.35
	var angle: float = base_angle + drift
	return target_pos + Vector3(cos(angle) * orbit_radius, 0.0, sin(angle) * orbit_radius)


func _emit_intensity() -> void:
	var count: int = _active_tokens.size()
	var intensity: float = clampf(float(count) / float(maxi(1, max_tokens)), 0.0, 1.0)
	TarosEventBus.get_bus().combat_intensity_changed.emit(intensity, count)
