class_name MeditationCultivationSystem
extends Node

## Meditation & Pathway Cultivation System for Legends of the Taros.
##
## Design invariants:
## - Constant real-life cultivation time: 5400.0s (1 hour 30 minutes) across EVERY
##   Sequence advancement (9->8, 8->7, 7->6, 6->5, 5->4, 4->3, 3->2, 2->1, 1->0).
##   Required meditation duration never scales up with level or sequence rank.
## - Exponential 5x XP sacrifice per Sequence:
##   Seq 9->8 = 20,000 XP, Seq 8->7 = 100,000 XP, Seq 7->6 = 500,000 XP,
##   Seq 6->5 = 2,500,000 XP, ..., Seq 1->0 = 7,812,500,000 XP.
## - Non-proportional, deviating & stagnating XP reward curve vs continuously
##   escalating difficulty & stat demand across all 3 XP sources:
##   "combat_mob", "crafting_weapon", and "mission_quest".

signal meditation_started()
signal meditation_stopped(reason: String, accumulated_sec: float)
signal meditation_progressed(accumulated_sec: float, required_sec: float)
signal pathway_breakthrough(old_seq: int, new_seq: int, xp_sacrificed: int, stat_surge: Dictionary)

const CULTIVATION_TIME_REQUIRED_SEC: float = 5400.0 # Constant 1h 30m real-life time across all Sequences
const BASE_XP_SACRIFICE_SEQ9_TO_8: int = 20000      # 20,000 XP for Seq 9 -> Seq 8
const XP_SACRIFICE_MULTIPLIER: float = 5.0          # Exact 5x multiplier every Sequence step

const MIN_SEQUENCE: int = 0
const MAX_SEQUENCE: int = 9

const XP_DEVIATION_DIFFICULTY: float = 10.0   # XP stops scaling proportionally past difficulty 10
const XP_STAGNATION_DIFFICULTY: float = 40.0  # XP hits hard stagnation plateau at difficulty 40+
const XP_CONCAVE_EXPONENT: float = 2.2

## Per-source XP tuning:
## Slope at d=10+ is tail_budget * 2.2 / 30.0 = 0.66 * base (< base), guaranteeing
## strict sublinear lag below proportional (base * d) for every 10 < d < 40 and a
## flat plateau ceiling for all d >= 40.
const XP_SOURCE_CONFIG := {
	"combat_mob": {
		"base": 40.0,
		"tail_budget": 360.0,
	},
	"crafting_weapon": {
		"base": 60.0,
		"tail_budget": 540.0,
	},
	"mission_quest": {
		"base": 120.0,
		"tail_budget": 1080.0,
	},
}

var is_meditating: bool = false
var cultivation_seconds_accumulated: float = 0.0
var total_breakthroughs_completed: int = 0
var total_xp_sacrificed: int = 0
var last_stop_reason: String = ""
var aura_pulse_phase: float = 0.0


static func get_required_cultivation_seconds(_from_sequence: int) -> float:
	## Always returns 5400.0s (1 hour 30 minutes real-life time) for every Sequence.
	return CULTIVATION_TIME_REQUIRED_SEC


static func get_required_xp_sacrifice(from_sequence: int) -> int:
	## Exact 5x exponential XP sacrifice:
	## 9->8: 20,000 | 8->7: 100,000 | 7->6: 500,000 | 6->5: 2,500,000 | ... | 1->0: 7,812,500,000
	var steps: int = clampi(MAX_SEQUENCE - from_sequence, 0, 8)
	var factor: int = 1
	var mult_int: int = int(XP_SACRIFICE_MULTIPLIER)
	for _i in range(steps):
		factor *= mult_int
	return BASE_XP_SACRIFICE_SEQ9_TO_8 * factor


static func compute_xp_reward(source_type: String, difficulty: float) -> int:
	## Non-proportional, deviating & stagnating XP reward curve across all 3 sources:
	## - difficulty <= 10.0: near-linear proportional scaling (base * difficulty)
	## - 10.0 < difficulty < 40.0: strictly sublinear concave lag
	##   base * 10.0 + tail_budget * (1.0 - pow(1.0 - t, 2.2)), t = (difficulty - 10.0) / 30.0
	## - difficulty >= 40.0: hard stagnation ceiling (constant plateau)
	if difficulty <= 0.0:
		return 0
	var cfg: Dictionary = XP_SOURCE_CONFIG.get(source_type, XP_SOURCE_CONFIG["combat_mob"]) as Dictionary
	var base: float = float(cfg.get("base", 40.0))
	var tail_budget: float = float(cfg.get("tail_budget", 360.0))

	if difficulty <= XP_DEVIATION_DIFFICULTY:
		return int(round(base * difficulty))

	if difficulty < XP_STAGNATION_DIFFICULTY:
		var span: float = XP_STAGNATION_DIFFICULTY - XP_DEVIATION_DIFFICULTY
		var t: float = clampf((difficulty - XP_DEVIATION_DIFFICULTY) / span, 0.0, 1.0)
		var concave_gain: float = tail_budget * (1.0 - pow(1.0 - t, XP_CONCAVE_EXPONENT))
		return int(round(base * XP_DEVIATION_DIFFICULTY + concave_gain))

	return int(round(base * XP_DEVIATION_DIFFICULTY + tail_budget))


static func compute_difficulty_stat_demand(difficulty: float) -> float:
	## Continuously escalating difficulty & stat demand well beyond the XP stagnation
	## ceiling (d = 40, 80, 150, 200+).
	var d: float = maxf(0.0, difficulty)
	return 1.0 + 0.22 * d + 0.004 * d * d


static func format_duration_hms(seconds: float) -> String:
	var clamped: int = maxi(0, int(floor(seconds)))
	var hours: int = clamped / 3600
	var minutes: int = (clamped % 3600) / 60
	var secs: int = clamped % 60
	return "%02d:%02d:%02d" % [hours, minutes, secs]


static func format_xp_compact(amount: int) -> String:
	var negative: bool = amount < 0
	var raw: String = str(absi(amount))
	var parts: PackedStringArray = PackedStringArray()
	var idx: int = raw.length()
	while idx > 0:
		var start: int = maxi(0, idx - 3)
		parts.insert(0, raw.substr(start, idx - start))
		idx = start
	var joined: String = ",".join(parts)
	return "-" + joined if negative else joined


func start_meditation() -> bool:
	if is_meditating:
		return false
	is_meditating = true
	last_stop_reason = ""
	meditation_started.emit()
	return true


func stop_meditation(reason: String = "manual") -> bool:
	if not is_meditating:
		return false
	is_meditating = false
	last_stop_reason = reason
	meditation_stopped.emit(reason, cultivation_seconds_accumulated)
	return true


func toggle_meditation() -> bool:
	if is_meditating:
		stop_meditation("manual")
		return false
	start_meditation()
	return true


func interrupt_on_combat_or_movement(reason: String = "interrupted") -> bool:
	## Cleanly cancels meditation stance whenever the player moves or takes combat damage.
	if not is_meditating:
		return false
	return stop_meditation(reason)


func tick_meditation(real_delta_sec: float) -> float:
	## Accumulates real-life meditation time while in meditation stance.
	if not is_meditating or real_delta_sec <= 0.0:
		return cultivation_seconds_accumulated
	aura_pulse_phase = fmod(aura_pulse_phase + real_delta_sec * 2.4, TAU)
	cultivation_seconds_accumulated = minf(
		CULTIVATION_TIME_REQUIRED_SEC,
		cultivation_seconds_accumulated + real_delta_sec
	)
	meditation_progressed.emit(cultivation_seconds_accumulated, CULTIVATION_TIME_REQUIRED_SEC)
	return cultivation_seconds_accumulated


func format_timer() -> String:
	return "%s / %s" % [
		format_duration_hms(cultivation_seconds_accumulated),
		format_duration_hms(CULTIVATION_TIME_REQUIRED_SEC),
	]


func can_advance(current_sequence: int, available_xp: int) -> Dictionary:
	var required_sec: float = get_required_cultivation_seconds(current_sequence)
	var remaining_sec: float = maxf(0.0, required_sec - cultivation_seconds_accumulated)
	var timer_str: String = format_timer()

	if current_sequence <= MIN_SEQUENCE:
		return {
			"ready": false,
			"time_ready": false,
			"xp_ready": false,
			"at_max_sequence": true,
			"current_sequence": current_sequence,
			"target_sequence": MIN_SEQUENCE,
			"accumulated_seconds": cultivation_seconds_accumulated,
			"required_seconds": required_sec,
			"remaining_seconds": remaining_sec,
			"xp_required": 0,
			"available_xp": available_xp,
			"xp_deficit": 0,
			"formatted_timer": timer_str,
			"reason": "max_sequence_reached",
		}

	if current_sequence > MAX_SEQUENCE:
		return {
			"ready": false,
			"time_ready": cultivation_seconds_accumulated >= required_sec - 0.0001,
			"xp_ready": available_xp >= BASE_XP_SACRIFICE_SEQ9_TO_8,
			"at_max_sequence": false,
			"current_sequence": current_sequence,
			"target_sequence": MAX_SEQUENCE,
			"accumulated_seconds": cultivation_seconds_accumulated,
			"required_seconds": required_sec,
			"remaining_seconds": remaining_sec,
			"xp_required": BASE_XP_SACRIFICE_SEQ9_TO_8,
			"available_xp": available_xp,
			"xp_deficit": maxi(0, BASE_XP_SACRIFICE_SEQ9_TO_8 - available_xp),
			"formatted_timer": timer_str,
			"reason": "unawakened",
		}

	var xp_required: int = get_required_xp_sacrifice(current_sequence)
	var xp_deficit: int = maxi(0, xp_required - available_xp)
	var time_ready: bool = cultivation_seconds_accumulated >= required_sec - 0.0001
	var xp_ready: bool = available_xp >= xp_required
	var ready: bool = time_ready and xp_ready
	var reason: String = "ready"
	if not time_ready and not xp_ready:
		reason = "insufficient_time_and_xp"
	elif not time_ready:
		reason = "insufficient_time"
	elif not xp_ready:
		reason = "insufficient_xp"

	return {
		"ready": ready,
		"time_ready": time_ready,
		"xp_ready": xp_ready,
		"at_max_sequence": false,
		"current_sequence": current_sequence,
		"target_sequence": current_sequence - 1,
		"accumulated_seconds": cultivation_seconds_accumulated,
		"required_seconds": required_sec,
		"remaining_seconds": remaining_sec,
		"xp_required": xp_required,
		"available_xp": available_xp,
		"xp_deficit": xp_deficit,
		"formatted_timer": timer_str,
		"reason": reason,
	}


static func compute_breakthrough_stat_surge(new_sequence: int) -> Dictionary:
	## Permanent Pathway stat surge awarded upon completing a Sequence breakthrough.
	var tier: int = clampi(MAX_SEQUENCE - new_sequence, 1, 9)
	return {
		"new_sequence": new_sequence,
		"hp_bonus": 150.0 * float(tier) + 40.0 * float(tier * tier),
		"mp_bonus": 120.0 * float(tier) + 35.0 * float(tier * tier),
		"all_attributes_bonus": 8 * tier + 3 * tier * tier,
	}


func attempt_pathway_breakthrough(current_sequence: int, available_xp: int) -> Dictionary:
	## Verifies both 1h 30m real-life cultivation time and exact 5x XP sacrifice,
	## deducts exact required XP, resets cultivation timer to 0.0, advances sequence,
	## emits pathway_breakthrough, and returns the permanent stat surge.
	var status: Dictionary = can_advance(current_sequence, available_xp)
	if not bool(status.get("ready", false)):
		return {
			"ok": false,
			"reason": String(status.get("reason", "not_ready")),
			"old_sequence": current_sequence,
			"new_sequence": current_sequence,
			"xp_sacrificed": 0,
			"remaining_xp": available_xp,
			"remaining_seconds": float(status.get("remaining_seconds", CULTIVATION_TIME_REQUIRED_SEC)),
			"xp_deficit": int(status.get("xp_deficit", 0)),
			"stat_surge": {},
		}

	var xp_sacrificed: int = int(status.get("xp_required", 0))
	var remaining_xp: int = available_xp - xp_sacrificed
	var new_seq: int = current_sequence - 1
	var stat_surge: Dictionary = compute_breakthrough_stat_surge(new_seq)

	cultivation_seconds_accumulated = 0.0
	is_meditating = false
	last_stop_reason = "breakthrough"
	total_breakthroughs_completed += 1
	total_xp_sacrificed += xp_sacrificed

	pathway_breakthrough.emit(current_sequence, new_seq, xp_sacrificed, stat_surge)
	return {
		"ok": true,
		"reason": "breakthrough_complete",
		"old_sequence": current_sequence,
		"new_sequence": new_seq,
		"xp_sacrificed": xp_sacrificed,
		"remaining_xp": remaining_xp,
		"hp_bonus": float(stat_surge["hp_bonus"]),
		"mp_bonus": float(stat_surge["mp_bonus"]),
		"all_attributes_bonus": int(stat_surge["all_attributes_bonus"]),
		"stat_surge": stat_surge,
	}


func apply_breakthrough_to_progression(prog: Node) -> Dictionary:
	## Live gameplay bridge: attempts a breakthrough against a ProgressionSystem node,
	## deducts XP, updates sequence_rank, and applies permanent stat & pool surges.
	if prog == null:
		return {"ok": false, "reason": "no_progression"}
	var cur_seq: int = int(prog.get("sequence_rank"))
	var avail_xp: int = int(prog.get("xp"))
	var res: Dictionary = attempt_pathway_breakthrough(cur_seq, avail_xp)
	if not bool(res.get("ok", false)):
		return res
	prog.set("xp", int(res["remaining_xp"]))
	prog.set("sequence_rank", int(res["new_sequence"]))
	var hp_bonus: float = float(res["hp_bonus"])
	var mp_bonus: float = float(res["mp_bonus"])
	var attr_bonus: int = int(res["all_attributes_bonus"])
	if prog.get("breakthrough_hp_bonus") != null:
		prog.set("breakthrough_hp_bonus", float(prog.get("breakthrough_hp_bonus")) + hp_bonus)
	elif prog.get("skill_hp_bonus") != null:
		prog.set("skill_hp_bonus", float(prog.get("skill_hp_bonus")) + hp_bonus)
	if prog.get("breakthrough_spirit_bonus") != null:
		prog.set("breakthrough_spirit_bonus", float(prog.get("breakthrough_spirit_bonus")) + mp_bonus)
	elif prog.get("skill_spirit_bonus") != null:
		prog.set("skill_spirit_bonus", float(prog.get("skill_spirit_bonus")) + mp_bonus)
	var stats_dict: Variant = prog.get("stats")
	if stats_dict is Dictionary:
		for k in (stats_dict as Dictionary).keys():
			(stats_dict as Dictionary)[k] = int((stats_dict as Dictionary)[k]) + attr_bonus
	if prog.has_method("recompute_derived_pools"):
		prog.call("recompute_derived_pools")
	if prog.has_signal("stats_changed"):
		prog.emit_signal("stats_changed")
	return res


func format_cultivation_hud_line(current_sequence: int, available_xp: int) -> String:
	## Clean telemetry string for HUD & SYSTEM // INTERFACE v4.2.
	if current_sequence <= MIN_SEQUENCE:
		return "CULTIVATION: 01:30:00 / 01:30:00 · SEQ 0 APEX"
	var status: Dictionary = can_advance(current_sequence, available_xp)
	var req_xp: int = int(status.get("xp_required", BASE_XP_SACRIFICE_SEQ9_TO_8))
	var state_tag: String = "IDLE"
	if bool(status.get("ready", false)):
		state_tag = "READY"
	elif is_meditating:
		state_tag = "MEDITATING"
	return "CULTIVATION: %s · SACRIFICE: %s XP [%s]" % [
		String(status.get("formatted_timer", format_timer())),
		format_xp_compact(req_xp),
		state_tag,
	]


func to_dict() -> Dictionary:
	return {
		"cultivation_seconds_accumulated": cultivation_seconds_accumulated,
		"total_breakthroughs_completed": total_breakthroughs_completed,
		"total_xp_sacrificed": total_xp_sacrificed,
		"last_stop_reason": last_stop_reason,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	cultivation_seconds_accumulated = clampf(
		float(data.get("cultivation_seconds_accumulated", 0.0)),
		0.0,
		CULTIVATION_TIME_REQUIRED_SEC
	)
	total_breakthroughs_completed = maxi(0, int(data.get("total_breakthroughs_completed", 0)))
	total_xp_sacrificed = maxi(0, int(data.get("total_xp_sacrificed", 0)))
	last_stop_reason = String(data.get("last_stop_reason", ""))
	is_meditating = false
