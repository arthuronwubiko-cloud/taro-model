class_name TutorialModeSystem
extends Node

## Strict 5-Stage Gated Interactive Tutorial Mode (Valorant & Apex Legends inspired).
## Players MUST physically perform each required action before advancing to the next
## stage or unlocking the main world, unless they explicitly invoke `skip_tutorial()`.

signal tutorial_started()
signal stage_changed(stage_idx: int, stage_id: String)
signal step_completed(stage_idx: int, step_id: String)
signal barrier_unlocked(barrier_idx: int)
signal tutorial_graduated(skipped: bool)
signal instructor_voiced(line_text: String, ok: bool)
signal feedback_requested(cue_id: String)

const STAGE_IDS: Array[String] = [
	"movement",
	"mobility",
	"combat",
	"powers",
	"world_craft",
	"graduated",
]

const NUM_PLAYABLE_STAGES: int = 5
const LOOK_THRESHOLD_DEG: float = 25.0
const MELEE_HITS_REQUIRED: int = 3
const SPRINT_DISTANCE_REQUIRED: float = 1.0

const INSTRUCTOR_NPC_ID: String = "npc_tutorial_instructor"
const INSTRUCTOR_GREETING_LINE: String = "Eyes sharp, initiate. Clear each arcane gate in order, and the city opens before you."

const STAGE_DEFINITIONS: Array[Dictionary] = [
	{
		"id": "movement",
		"title": "MOVEMENT BASICS",
		"subtitle": "Orient your view and traverse the illuminated waypoint rings.",
		"steps": [
			{"id": "look_around", "label": "Look around (25°+)", "action": "look", "target": 25},
			{"id": "move_forward", "label": "Move Forward through ring", "action": "move", "target": 1},
			{"id": "move_back", "label": "Move Backward through ring", "action": "move", "target": 1},
			{"id": "move_strafe", "label": "Strafe Left / Right through ring", "action": "move", "target": 1},
		],
	},
	{
		"id": "mobility",
		"title": "MOBILITY & EVASION",
		"subtitle": "Master rapid traversal across the Proving Courtyard.",
		"steps": [
			{"id": "sprint", "label": "Sprint across the lane", "action": "sprint", "target": 1},
			{"id": "jump_vault", "label": "Jump over the stone vault ledge", "action": "jump", "target": 1},
			{"id": "dodge_roll", "label": "Perform a Dodge Roll", "action": "dodge", "target": 1},
		],
	},
	{
		"id": "combat",
		"title": "COMBAT & PARRY",
		"subtitle": "Engage the Training Dummy, target rings, and timed guard.",
		"steps": [
			{"id": "equip_weapon", "label": "Equip a weapon", "action": "attack", "target": 1},
			{"id": "melee_combo_3", "label": "Land 3-hit melee combo on Dummy", "action": "attack", "target": 3},
			{"id": "ranged_target_hit", "label": "Hit a ranged target ring", "action": "aim", "target": 1},
			{"id": "timed_parry", "label": "Land a timed Parry", "action": "parry", "target": 1},
		],
	},
	{
		"id": "powers",
		"title": "POWERS & GRAPPLE",
		"subtitle": "Channel vertical mobility and arcane techniques.",
		"steps": [
			{"id": "grapple_hook", "label": "Fire 3D Grappling Hook", "action": "grapple", "target": 1},
			{"id": "cast_active_skill", "label": "Cast Pathway or Mystic Fruit skill", "action": "skill_1", "target": 1},
		],
	},
	{
		"id": "world_craft",
		"title": "WORLD & CRAFTING",
		"subtitle": "Consult the Instructor, gather ore, and craft starter gear.",
		"steps": [
			{"id": "instructor_talk", "label": "Speak with Tutorial Instructor", "action": "interact", "target": 1},
			{"id": "harvest_ore", "label": "Harvest Crystal Ore vein", "action": "interact", "target": 1},
			{"id": "craft_starter_item", "label": "Open Workshop & craft 1 item", "action": "workshop", "target": 1},
		],
	},
]

var settings_system: Node = null
var dialogue_system: Node = null
var audio_manager: Node = null

var _active: bool = false
var _graduated: bool = false
var _skipped: bool = false
var _current_stage_idx: int = 0
var _step_progress: Dictionary = {}
var _barrier_states: Array[bool] = [true, true, true, true, true]
var _look_accum_deg: float = 0.0
var _workshop_opened: bool = false
var _last_instructor_line: String = ""
var _last_instructor_voiced_ok: bool = false


func _ready() -> void:
	_reset_internal_progress()


func setup(settings_ref: Node = null, dialogue_ref: Node = null, audio_ref: Node = null) -> void:
	settings_system = settings_ref
	dialogue_system = dialogue_ref
	audio_manager = audio_ref


func _reset_internal_progress() -> void:
	_current_stage_idx = 0
	_graduated = false
	_skipped = false
	_look_accum_deg = 0.0
	_workshop_opened = false
	_last_instructor_line = ""
	_last_instructor_voiced_ok = false
	_barrier_states = [true, true, true, true, true]
	_step_progress.clear()
	for s_idx in range(STAGE_DEFINITIONS.size()):
		var steps: Array = STAGE_DEFINITIONS[s_idx]["steps"]
		for st_var in steps:
			var st: Dictionary = st_var as Dictionary
			var step_id: String = String(st["id"])
			_step_progress[step_id] = {
				"current": 0,
				"target": int(st["target"]),
				"done": false,
				"stage_idx": s_idx,
			}


func start_tutorial(reset_progress: bool = true) -> void:
	if reset_progress:
		_reset_internal_progress()
	_active = true
	tutorial_started.emit()
	stage_changed.emit(_current_stage_idx, get_current_stage_id())
	feedback_requested.emit("tutorial_start")


func replay_tutorial() -> void:
	start_tutorial(true)


func skip_tutorial(persist: bool = true) -> void:
	if _graduated and _skipped:
		return
	_skipped = true
	_graduated = true
	_active = false
	_current_stage_idx = NUM_PLAYABLE_STAGES
	for i in range(_barrier_states.size()):
		if _barrier_states[i]:
			_barrier_states[i] = false
			barrier_unlocked.emit(i)
	if persist:
		_persist_tutorial_completed(true)
	feedback_requested.emit("barrier_unlock")
	stage_changed.emit(_current_stage_idx, "graduated")
	tutorial_graduated.emit(true)


func is_active() -> bool:
	return _active


func is_graduated() -> bool:
	return _graduated


func was_skipped() -> bool:
	return _skipped


func get_current_stage_index() -> int:
	return _current_stage_idx


func get_current_stage_id() -> String:
	if _current_stage_idx >= 0 and _current_stage_idx < STAGE_IDS.size():
		return STAGE_IDS[_current_stage_idx]
	return "graduated"


func get_stage_count() -> int:
	return NUM_PLAYABLE_STAGES


func get_all_stages() -> Array[Dictionary]:
	return STAGE_DEFINITIONS.duplicate(true)


func get_stage_info(stage_idx: int) -> Dictionary:
	if stage_idx >= 0 and stage_idx < STAGE_DEFINITIONS.size():
		return STAGE_DEFINITIONS[stage_idx].duplicate(true)
	return {
		"id": "graduated",
		"title": "PROVEN INITIATE",
		"subtitle": "Golden Graduation Gate lowered. The world awaits.",
		"steps": [],
	}


func get_stage_steps(stage_idx: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if stage_idx < 0 or stage_idx >= STAGE_DEFINITIONS.size():
		return out
	var defs: Array = STAGE_DEFINITIONS[stage_idx]["steps"]
	for st_var in defs:
		var st: Dictionary = st_var as Dictionary
		var sid: String = String(st["id"])
		var prog: Dictionary = _step_progress.get(sid, {"current": 0, "target": int(st["target"]), "done": false})
		out.append({
			"id": sid,
			"label": String(st["label"]),
			"action": String(st["action"]),
			"current": int(prog.get("current", 0)),
			"target": int(prog.get("target", 1)),
			"done": bool(prog.get("done", false)),
		})
	return out


func get_step_progress(step_id: String) -> Dictionary:
	if _step_progress.has(step_id):
		return (_step_progress[step_id] as Dictionary).duplicate(true)
	return {"current": 0, "target": 1, "done": false, "stage_idx": -1}


func is_step_complete(stage_idx: int, step_id: String) -> bool:
	if not _step_progress.has(step_id):
		return false
	var prog: Dictionary = _step_progress[step_id]
	return int(prog.get("stage_idx", -1)) == stage_idx and bool(prog.get("done", false))


func is_stage_complete(stage_idx: int) -> bool:
	if stage_idx < 0 or stage_idx >= STAGE_DEFINITIONS.size():
		return false
	var defs: Array = STAGE_DEFINITIONS[stage_idx]["steps"]
	for st_var in defs:
		var st: Dictionary = st_var as Dictionary
		if not is_step_complete(stage_idx, String(st["id"])):
			return false
	return true


func can_enter_stage(idx: int) -> bool:
	if idx < 0 or idx > NUM_PLAYABLE_STAGES:
		return false
	if _skipped or _graduated:
		return true
	if idx == 0:
		return true
	for prev in range(idx):
		if not is_stage_complete(prev):
			return false
	return true


func is_barrier_locked(barrier_idx: int) -> bool:
	if barrier_idx < 0 or barrier_idx >= _barrier_states.size():
		return false
	if _skipped or _graduated:
		return false
	if not _active:
		return _barrier_states[barrier_idx]
	return _barrier_states[barrier_idx]


func can_enter_main_world() -> bool:
	if _skipped or _graduated:
		return true
	if not _active:
		return has_completed_before()
	for s_idx in range(NUM_PLAYABLE_STAGES):
		if not is_stage_complete(s_idx):
			return false
	return true


func has_completed_before() -> bool:
	if _graduated:
		return true
	if settings_system == null:
		return false
	var val: Variant = settings_system.get("tutorial_completed")
	return bool(val) if val != null else false


func is_workshop_opened() -> bool:
	return _workshop_opened


func get_last_instructor_line() -> String:
	return _last_instructor_line


func was_instructor_voiced_ok() -> bool:
	return _last_instructor_voiced_ok


func try_advance_stage() -> bool:
	if not _active or _graduated:
		return false
	if not is_stage_complete(_current_stage_idx):
		return false
	var unlocked_barrier: int = _current_stage_idx
	if unlocked_barrier >= 0 and unlocked_barrier < _barrier_states.size():
		if _barrier_states[unlocked_barrier]:
			_barrier_states[unlocked_barrier] = false
			barrier_unlocked.emit(unlocked_barrier)
			feedback_requested.emit("barrier_unlock")
			_play_sfx_cue("barrier_unlock")
	if _current_stage_idx + 1 >= NUM_PLAYABLE_STAGES:
		return try_graduate()
	_current_stage_idx += 1
	stage_changed.emit(_current_stage_idx, get_current_stage_id())
	return true


func try_graduate() -> bool:
	if _graduated:
		return true
	for s_idx in range(NUM_PLAYABLE_STAGES):
		if not is_stage_complete(s_idx):
			return false
	_graduated = true
	_skipped = false
	_active = false
	_current_stage_idx = NUM_PLAYABLE_STAGES
	if _barrier_states[NUM_PLAYABLE_STAGES - 1]:
		_barrier_states[NUM_PLAYABLE_STAGES - 1] = false
		barrier_unlocked.emit(NUM_PLAYABLE_STAGES - 1)
	_persist_tutorial_completed(true)
	feedback_requested.emit("tutorial_graduated")
	_play_sfx_cue("tutorial_graduated")
	stage_changed.emit(_current_stage_idx, "graduated")
	tutorial_graduated.emit(false)
	return true


func _can_accept_for_stage(target_stage_idx: int) -> bool:
	if not _active or _graduated:
		return false
	return _current_stage_idx == target_stage_idx


func _advance_step(step_id: String, amount: int = 1) -> bool:
	if not _step_progress.has(step_id):
		return false
	var prog: Dictionary = _step_progress[step_id]
	var s_idx: int = int(prog.get("stage_idx", -1))
	if not _can_accept_for_stage(s_idx):
		return false
	if bool(prog.get("done", false)):
		return false
	var target: int = int(prog.get("target", 1))
	var next_val: int = mini(target, int(prog.get("current", 0)) + maxi(1, amount))
	prog["current"] = next_val
	_step_progress[step_id] = prog
	if next_val >= target:
		prog["done"] = true
		_step_progress[step_id] = prog
		step_completed.emit(s_idx, step_id)
		feedback_requested.emit("step_complete")
		_play_sfx_cue("step_complete")
		if is_stage_complete(s_idx):
			try_advance_stage()
		return true
	return false


# --- Stage 1: Movement ---
func record_look_delta(degrees: float) -> bool:
	if not _can_accept_for_stage(0):
		return false
	if degrees <= 0.0:
		return false
	_look_accum_deg += degrees
	var prog: Dictionary = _step_progress["look_around"]
	if bool(prog.get("done", false)):
		return false
	var cur_deg: int = mini(int(LOOK_THRESHOLD_DEG), int(round(_look_accum_deg)))
	prog["current"] = cur_deg
	_step_progress["look_around"] = prog
	if _look_accum_deg >= LOOK_THRESHOLD_DEG:
		prog["current"] = int(LOOK_THRESHOLD_DEG)
		prog["done"] = true
		_step_progress["look_around"] = prog
		step_completed.emit(0, "look_around")
		feedback_requested.emit("step_complete")
		_play_sfx_cue("step_complete")
		if is_stage_complete(0):
			try_advance_stage()
		return true
	return false


func record_movement(direction: String) -> bool:
	if not _can_accept_for_stage(0):
		return false
	var d: String = direction.to_lower().strip_edges()
	match d:
		"forward", "w", "up":
			return _advance_step("move_forward", 1)
		"back", "backward", "s", "down":
			return _advance_step("move_back", 1)
		"left", "right", "strafe", "a", "d":
			return _advance_step("move_strafe", 1)
	return false


func record_waypoint_reached(waypoint_id: String) -> bool:
	var wid: String = waypoint_id.to_lower()
	if wid.contains("forward"):
		return record_movement("forward")
	if wid.contains("back"):
		return record_movement("back")
	if wid.contains("strafe") or wid.contains("left") or wid.contains("right"):
		return record_movement("strafe")
	return false


# --- Stage 2: Mobility ---
func record_sprint(distance_or_done: float = SPRINT_DISTANCE_REQUIRED) -> bool:
	if distance_or_done <= 0.0:
		return false
	return _advance_step("sprint", 1)


func record_jump_vault() -> bool:
	return _advance_step("jump_vault", 1)


func record_dodge_roll() -> bool:
	return _advance_step("dodge_roll", 1)


# --- Stage 3: Combat ---
func record_weapon_equipped() -> bool:
	return _advance_step("equip_weapon", 1)


func record_melee_hit(_combo_step: int = -1) -> bool:
	if not _can_accept_for_stage(2):
		return false
	return _advance_step("melee_combo_3", 1)


func record_ranged_target_hit() -> bool:
	return _advance_step("ranged_target_hit", 1)


func record_timed_parry() -> bool:
	return _advance_step("timed_parry", 1)


# --- Stage 4: Powers ---
func record_grapple_hook() -> bool:
	return _advance_step("grapple_hook", 1)


func record_active_skill_cast(_key_or_skill: String = "") -> bool:
	return _advance_step("cast_active_skill", 1)


# --- Stage 5: World & Crafting ---
func record_instructor_interact() -> bool:
	if not _can_accept_for_stage(4):
		return false
	_trigger_instructor_voice()
	return _advance_step("instructor_talk", 1)


func record_ore_harvested() -> bool:
	return _advance_step("harvest_ore", 1)


func record_workshop_opened() -> void:
	if _can_accept_for_stage(4):
		_workshop_opened = true


func record_item_crafted(_item_name: String = "") -> bool:
	if not _can_accept_for_stage(4):
		return false
	_workshop_opened = true
	return _advance_step("craft_starter_item", 1)


func record_action(action_id: String, payload: Variant = null) -> bool:
	match action_id.to_lower().strip_edges():
		"look", "look_around":
			return record_look_delta(float(payload) if payload != null else LOOK_THRESHOLD_DEG)
		"move", "movement":
			return record_movement(String(payload) if payload != null else "forward")
		"sprint":
			return record_sprint(float(payload) if payload != null else 1.0)
		"jump", "jump_vault", "vault":
			return record_jump_vault()
		"dodge", "dodge_roll", "roll":
			return record_dodge_roll()
		"equip", "equip_weapon":
			return record_weapon_equipped()
		"melee", "melee_hit", "melee_combo_3":
			return record_melee_hit()
		"ranged", "ranged_target_hit":
			return record_ranged_target_hit()
		"parry", "timed_parry":
			return record_timed_parry()
		"grapple", "grapple_hook":
			return record_grapple_hook()
		"skill", "cast_active_skill", "fruit_skill":
			return record_active_skill_cast(String(payload) if payload != null else "")
		"instructor", "instructor_talk":
			return record_instructor_interact()
		"ore", "harvest_ore":
			return record_ore_harvested()
		"workshop_open":
			record_workshop_opened()
			return _workshop_opened
		"craft", "craft_starter_item":
			return record_item_crafted(String(payload) if payload != null else "")
	return false


func _trigger_instructor_voice() -> void:
	_last_instructor_line = INSTRUCTOR_GREETING_LINE
	var voiced_ok: bool = false
	if dialogue_system != null:
		if dialogue_system.has_method("play_npc_interaction_voice"):
			var res: Variant = dialogue_system.call("play_npc_interaction_voice", INSTRUCTOR_NPC_ID, "instructor", "greet")
			voiced_ok = bool(res) if typeof(res) == TYPE_BOOL else (res != null)
		elif dialogue_system.has_method("play_line"):
			dialogue_system.call("play_line", INSTRUCTOR_NPC_ID, INSTRUCTOR_GREETING_LINE, true)
			voiced_ok = true
	_last_instructor_voiced_ok = voiced_ok
	instructor_voiced.emit(INSTRUCTOR_GREETING_LINE, voiced_ok)


func _persist_tutorial_completed(value: bool) -> void:
	if settings_system == null:
		return
	var props: Array = settings_system.get_property_list()
	var has_prop: bool = false
	for p_var in props:
		var p: Dictionary = p_var as Dictionary
		if String(p.get("name", "")) == "tutorial_completed":
			has_prop = true
			break
	if has_prop:
		settings_system.set("tutorial_completed", value)
		if settings_system.has_method("save_settings"):
			settings_system.call("save_settings")


func _play_sfx_cue(cue_id: String) -> void:
	if audio_manager == null:
		return
	if audio_manager.has_method("play_ui_sfx"):
		match cue_id:
			"barrier_unlock":
				audio_manager.call("play_ui_sfx", "unlock")
			"tutorial_graduated":
				audio_manager.call("play_ui_sfx", "victory")
			"step_complete":
				audio_manager.call("play_ui_sfx", "confirm")


func get_debug_state() -> Dictionary:
	return {
		"active": _active,
		"graduated": _graduated,
		"skipped": _skipped,
		"current_stage_idx": _current_stage_idx,
		"current_stage_id": get_current_stage_id(),
		"barriers_locked": _barrier_states.duplicate(),
		"look_accum_deg": _look_accum_deg,
		"workshop_opened": _workshop_opened,
		"can_enter_main_world": can_enter_main_world(),
	}
