class_name EpicFightMotionSystem
extends Node

## Epic Fight-Inspired Full-Body Combat Motion System.
## Built strictly for full-body Quaternius + Vault Models humanoid skeletons.
##
## Features:
## - Dual Stances: STANCE_EXPLORATION <-> STANCE_COMBAT (grounded ready stance:
##   knees bent, hips lowered, torso angled 22 deg, weapon raised forward) with
##   smooth decay back to Exploration after calm idle.
## - Distinct multi-phase Weapon-Class Motion Profiles (windup, active, recovery,
##   hitstop, root-motion lunge, arc, torso twist, shoulder swing, knee drop) across
##   all 5 weapon archetypes (Sword/Katana/Saber, Spear/Halberd/Scythe,
##   Greatsword/Warhammer/Battleaxe, Dagger/Claws/Gauntlets, Bow/Firearm/Staff).
## - Tactical Mobility & Defense: directional Step-Dodge in Combat Stance vs
##   Acrobatic Roll in Exploration/Sprint, plus Guard Stance & timed Perfect Parry.
## - Full-body procedural skeletal pose deltas for HumanoidAnimator.

signal stance_changed(new_stance: String)
signal attack_profile_started(profile: Dictionary)
signal dodge_performed(dodge_result: Dictionary)
signal parry_evaluated(parry_result: Dictionary)

const STANCE_EXPLORATION: String = "exploration"
const STANCE_COMBAT: String = "combat"

const COMBAT_TORSO_ANGLE_DEG: float = 22.0
const COMBAT_IDLE_DECAY_SEC: float = 6.5
const PERFECT_PARRY_WINDOW_SEC: float = 0.22
const STEP_DODGE_DURATION_SEC: float = 0.26
const STEP_DODGE_IFRAME_SEC: float = 0.22
const STEP_DODGE_SPEED: float = 15.5
const STEP_DODGE_STAMINA: float = 14.0
const ACROBATIC_ROLL_DURATION_SEC: float = 0.42
const ACROBATIC_ROLL_IFRAME_SEC: float = 0.34
const ACROBATIC_ROLL_SPEED: float = 18.5
const ACROBATIC_ROLL_STAMINA: float = 18.0

const ARCHETYPE_SWORD: String = "sword"
const ARCHETYPE_SPEAR: String = "spear"
const ARCHETYPE_GREATSWORD: String = "greatsword"
const ARCHETYPE_DAGGER: String = "dagger"
const ARCHETYPE_RANGED_ARCANE: String = "ranged_arcane"

const WEAPON_CATEGORY_ALIASES: Dictionary = {
	# Sword / Katana / Saber
	"sword": ARCHETYPE_SWORD,
	"katana": ARCHETYPE_SWORD,
	"saber": ARCHETYPE_SWORD,
	"longsword": ARCHETYPE_SWORD,
	"shortsword": ARCHETYPE_SWORD,
	"iron shortsword": ARCHETYPE_SWORD,
	"blade": ARCHETYPE_SWORD,
	"rapier": ARCHETYPE_SWORD,
	"scimitar": ARCHETYPE_SWORD,
	# Spear / Halberd / Scythe
	"spear": ARCHETYPE_SPEAR,
	"halberd": ARCHETYPE_SPEAR,
	"scythe": ARCHETYPE_SPEAR,
	"pike": ARCHETYPE_SPEAR,
	"lance": ARCHETYPE_SPEAR,
	"polearm": ARCHETYPE_SPEAR,
	"glaive": ARCHETYPE_SPEAR,
	"trident": ARCHETYPE_SPEAR,
	# Greatsword / Warhammer / Battleaxe
	"greatsword": ARCHETYPE_GREATSWORD,
	"warhammer": ARCHETYPE_GREATSWORD,
	"battleaxe": ARCHETYPE_GREATSWORD,
	"claymore": ARCHETYPE_GREATSWORD,
	"greataxe": ARCHETYPE_GREATSWORD,
	"maul": ARCHETYPE_GREATSWORD,
	"heavy_blade": ARCHETYPE_GREATSWORD,
	"heavy_blunt": ARCHETYPE_GREATSWORD,
	"hammer": ARCHETYPE_GREATSWORD,
	"axe": ARCHETYPE_GREATSWORD,
	# Dagger / Claws / Gauntlets
	"dagger": ARCHETYPE_DAGGER,
	"parrying dagger": ARCHETYPE_DAGGER,
	"claws": ARCHETYPE_DAGGER,
	"claw": ARCHETYPE_DAGGER,
	"gauntlets": ARCHETYPE_DAGGER,
	"gauntlet": ARCHETYPE_DAGGER,
	"fists": ARCHETYPE_DAGGER,
	"unarmed": ARCHETYPE_DAGGER,
	"quick_blade": ARCHETYPE_DAGGER,
	"knuckles": ARCHETYPE_DAGGER,
	# Bow / Firearm / Staff
	"bow": ARCHETYPE_RANGED_ARCANE,
	"crossbow": ARCHETYPE_RANGED_ARCANE,
	"firearm": ARCHETYPE_RANGED_ARCANE,
	"pistol": ARCHETYPE_RANGED_ARCANE,
	"rifle": ARCHETYPE_RANGED_ARCANE,
	"musket": ARCHETYPE_RANGED_ARCANE,
	"staff": ARCHETYPE_RANGED_ARCANE,
	"wand": ARCHETYPE_RANGED_ARCANE,
	"arcane": ARCHETYPE_RANGED_ARCANE,
	"ranged_arcane": ARCHETYPE_RANGED_ARCANE,
	"grimoire": ARCHETYPE_RANGED_ARCANE,
}

## Multi-phase motion profiles per archetype and combo step (1..3).
const ATTACK_PROFILES: Dictionary = {
	ARCHETYPE_SWORD: {
		1: {
			"move_name": "Diagonal Cross-Slash I",
			"windup_sec": 0.14,
			"active_sec": 0.11,
			"recovery_sec": 0.14,
			"hitstop_sec": 0.036,
			"root_motion_lunge": 1.25,
			"lunge_speed": 5.2,
			"arc_deg": 130.0,
			"torso_twist_deg": 42.0,
			"shoulder_swing_deg": 115.0,
			"knee_drop": 0.12,
			"squash_scale": Vector3(1.05, 0.95, 1.05),
			"damage_mult": 1.0,
			"stagger_power": 1.0,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		2: {
			"move_name": "Reverse Sweeping Slash II",
			"windup_sec": 0.13,
			"active_sec": 0.11,
			"recovery_sec": 0.15,
			"hitstop_sec": 0.042,
			"root_motion_lunge": 1.45,
			"lunge_speed": 6.0,
			"arc_deg": 145.0,
			"torso_twist_deg": -52.0,
			"shoulder_swing_deg": 128.0,
			"knee_drop": 0.15,
			"squash_scale": Vector3(1.07, 0.93, 1.07),
			"damage_mult": 1.22,
			"stagger_power": 1.25,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		3: {
			"move_name": "Spinning Crescent Thrust Finisher",
			"windup_sec": 0.18,
			"active_sec": 0.14,
			"recovery_sec": 0.22,
			"hitstop_sec": 0.056,
			"root_motion_lunge": 1.85,
			"lunge_speed": 7.8,
			"arc_deg": 285.0,
			"torso_twist_deg": 125.0,
			"shoulder_swing_deg": 152.0,
			"knee_drop": 0.20,
			"squash_scale": Vector3(0.94, 1.08, 1.08),
			"damage_mult": 1.65,
			"stagger_power": 1.85,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
	},
	ARCHETYPE_SPEAR: {
		1: {
			"move_name": "Forward Piercing Lunge",
			"windup_sec": 0.16,
			"active_sec": 0.10,
			"recovery_sec": 0.16,
			"hitstop_sec": 0.038,
			"root_motion_lunge": 2.15,
			"lunge_speed": 8.6,
			"arc_deg": 38.0,
			"torso_twist_deg": 28.0,
			"shoulder_swing_deg": 88.0,
			"knee_drop": 0.16,
			"squash_scale": Vector3(0.92, 0.96, 1.14),
			"damage_mult": 1.05,
			"stagger_power": 1.15,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		2: {
			"move_name": "Wide Sweeping Cleave",
			"windup_sec": 0.20,
			"active_sec": 0.13,
			"recovery_sec": 0.19,
			"hitstop_sec": 0.046,
			"root_motion_lunge": 1.35,
			"lunge_speed": 5.8,
			"arc_deg": 175.0,
			"torso_twist_deg": -64.0,
			"shoulder_swing_deg": 135.0,
			"knee_drop": 0.14,
			"squash_scale": Vector3(1.07, 0.94, 1.05),
			"damage_mult": 1.28,
			"stagger_power": 1.45,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		3: {
			"move_name": "Overhead Polearm Arc",
			"windup_sec": 0.24,
			"active_sec": 0.14,
			"recovery_sec": 0.24,
			"hitstop_sec": 0.058,
			"root_motion_lunge": 1.75,
			"lunge_speed": 7.2,
			"arc_deg": 115.0,
			"torso_twist_deg": 48.0,
			"shoulder_swing_deg": 162.0,
			"knee_drop": 0.22,
			"squash_scale": Vector3(0.95, 1.09, 1.04),
			"damage_mult": 1.68,
			"stagger_power": 1.95,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
	},
	ARCHETYPE_GREATSWORD: {
		1: {
			"move_name": "Heavy Overhead Cleave",
			"windup_sec": 0.32,
			"active_sec": 0.16,
			"recovery_sec": 0.34,
			"hitstop_sec": 0.075,
			"root_motion_lunge": 1.40,
			"lunge_speed": 4.8,
			"arc_deg": 155.0,
			"torso_twist_deg": 72.0,
			"shoulder_swing_deg": 148.0,
			"knee_drop": 0.24,
			"squash_scale": Vector3(1.10, 0.88, 1.10),
			"damage_mult": 1.35,
			"stagger_power": 2.20,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		2: {
			"move_name": "Torso-Twisted Ground Slam",
			"windup_sec": 0.36,
			"active_sec": 0.18,
			"recovery_sec": 0.38,
			"hitstop_sec": 0.075,
			"root_motion_lunge": 1.65,
			"lunge_speed": 5.6,
			"arc_deg": 125.0,
			"torso_twist_deg": -78.0,
			"shoulder_swing_deg": 172.0,
			"knee_drop": 0.30,
			"squash_scale": Vector3(1.13, 0.85, 1.13),
			"damage_mult": 1.65,
			"stagger_power": 2.65,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		3: {
			"move_name": "Shoulder-Rest Sundering Finisher",
			"windup_sec": 0.40,
			"active_sec": 0.19,
			"recovery_sec": 0.42,
			"hitstop_sec": 0.075,
			"root_motion_lunge": 1.95,
			"lunge_speed": 6.8,
			"arc_deg": 210.0,
			"torso_twist_deg": 96.0,
			"shoulder_swing_deg": 178.0,
			"knee_drop": 0.32,
			"squash_scale": Vector3(1.15, 0.84, 1.15),
			"damage_mult": 2.05,
			"stagger_power": 3.10,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
	},
	ARCHETYPE_DAGGER: {
		1: {
			"move_name": "Dual-Arm Flurry I",
			"windup_sec": 0.07,
			"active_sec": 0.08,
			"recovery_sec": 0.09,
			"hitstop_sec": 0.022,
			"root_motion_lunge": 1.05,
			"lunge_speed": 5.0,
			"arc_deg": 85.0,
			"torso_twist_deg": 32.0,
			"shoulder_swing_deg": 94.0,
			"knee_drop": 0.14,
			"squash_scale": Vector3(1.04, 0.96, 1.06),
			"damage_mult": 0.78,
			"stagger_power": 0.75,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		2: {
			"move_name": "Dual-Arm Cross Flurry II",
			"windup_sec": 0.07,
			"active_sec": 0.09,
			"recovery_sec": 0.09,
			"hitstop_sec": 0.024,
			"root_motion_lunge": 1.25,
			"lunge_speed": 5.8,
			"arc_deg": 95.0,
			"torso_twist_deg": -38.0,
			"shoulder_swing_deg": 102.0,
			"knee_drop": 0.16,
			"squash_scale": Vector3(1.05, 0.95, 1.07),
			"damage_mult": 0.88,
			"stagger_power": 0.85,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
		3: {
			"move_name": "Low Dash Strike",
			"windup_sec": 0.09,
			"active_sec": 0.10,
			"recovery_sec": 0.13,
			"hitstop_sec": 0.034,
			"root_motion_lunge": 2.35,
			"lunge_speed": 9.2,
			"arc_deg": 110.0,
			"torso_twist_deg": 54.0,
			"shoulder_swing_deg": 118.0,
			"knee_drop": 0.26,
			"squash_scale": Vector3(0.93, 0.94, 1.15),
			"damage_mult": 1.38,
			"stagger_power": 1.35,
			"channel_float": 0.0,
			"recoil_kickback": 0.0,
		},
	},
	ARCHETYPE_RANGED_ARCANE: {
		1: {
			"move_name": "Draw-Hold-Release Recoil",
			"windup_sec": 0.16,
			"active_sec": 0.08,
			"recovery_sec": 0.14,
			"hitstop_sec": 0.018,
			"root_motion_lunge": -0.25,
			"lunge_speed": -1.4,
			"arc_deg": 24.0,
			"torso_twist_deg": 42.0,
			"shoulder_swing_deg": 82.0,
			"knee_drop": 0.08,
			"squash_scale": Vector3(1.04, 0.96, 0.94),
			"damage_mult": 1.0,
			"stagger_power": 0.90,
			"channel_float": 0.14,
			"recoil_kickback": 0.35,
		},
		2: {
			"move_name": "Recoil Snap Volley",
			"windup_sec": 0.14,
			"active_sec": 0.08,
			"recovery_sec": 0.15,
			"hitstop_sec": 0.022,
			"root_motion_lunge": -0.35,
			"lunge_speed": -1.8,
			"arc_deg": 30.0,
			"torso_twist_deg": 46.0,
			"shoulder_swing_deg": 90.0,
			"knee_drop": 0.10,
			"squash_scale": Vector3(1.05, 0.95, 0.92),
			"damage_mult": 1.15,
			"stagger_power": 1.05,
			"channel_float": 0.18,
			"recoil_kickback": 0.45,
		},
		3: {
			"move_name": "Arcane Channel Surge",
			"windup_sec": 0.22,
			"active_sec": 0.12,
			"recovery_sec": 0.20,
			"hitstop_sec": 0.036,
			"root_motion_lunge": -0.45,
			"lunge_speed": -2.2,
			"arc_deg": 48.0,
			"torso_twist_deg": 36.0,
			"shoulder_swing_deg": 112.0,
			"knee_drop": 0.05,
			"squash_scale": Vector3(1.06, 0.94, 0.90),
			"damage_mult": 1.50,
			"stagger_power": 1.55,
			"channel_float": 0.24,
			"recoil_kickback": 0.55,
		},
	},
}

var current_stance: String = STANCE_EXPLORATION
var stance_blend: float = 0.0 # 0.0 = Exploration, 1.0 = Combat
var time_since_combat_action: float = 0.0
var combat_idle_timeout_sec: float = COMBAT_IDLE_DECAY_SEC
var auto_decay_to_exploration: bool = true

var active_weapon_category: String = ARCHETYPE_SWORD
var active_combo_step: int = 1
var active_attack_profile: Dictionary = {}
var attack_elapsed_sec: float = 0.0
var attack_active: bool = false
var hitstop_remaining_sec: float = 0.0

var dodge_active: bool = false
var dodge_type: String = ""
var dodge_direction_label: String = ""
var dodge_dir: Vector3 = Vector3.ZERO
var dodge_elapsed_sec: float = 0.0
var dodge_duration_sec: float = 0.0
var dodge_iframe_remaining_sec: float = 0.0

var is_guarding: bool = false
var guard_start_time: float = -1.0
var parry_counter_timer: float = 0.0
var _sim_clock_sec: float = 0.0


static func resolve_weapon_category(raw_category: String) -> String:
	var key := raw_category.strip_edges().to_lower()
	if WEAPON_CATEGORY_ALIASES.has(key):
		return String(WEAPON_CATEGORY_ALIASES[key])
	if key.contains("greatsword") or key.contains("claymore") or key.contains("warhammer") or key.contains("hammer") or key.contains("battleaxe") or key.contains("greataxe") or key.contains("maul"):
		return ARCHETYPE_GREATSWORD
	if key.contains("spear") or key.contains("halberd") or key.contains("scythe") or key.contains("pike") or key.contains("lance") or key.contains("glaive") or key.contains("polearm"):
		return ARCHETYPE_SPEAR
	if key.contains("dagger") or key.contains("claw") or key.contains("gauntlet") or key.contains("knuckle") or key.contains("fist"):
		return ARCHETYPE_DAGGER
	if key.contains("bow") or key.contains("firearm") or key.contains("pistol") or key.contains("rifle") or key.contains("staff") or key.contains("wand") or key.contains("arcane") or key.contains("musket"):
		return ARCHETYPE_RANGED_ARCANE
	return ARCHETYPE_SWORD


static func get_attack_profile(weapon_category: String, combo_step: int = 1) -> Dictionary:
	var archetype := resolve_weapon_category(weapon_category)
	var step := clampi(combo_step, 1, 3)
	var archetype_table: Dictionary = ATTACK_PROFILES.get(archetype, ATTACK_PROFILES[ARCHETYPE_SWORD]) as Dictionary
	var base: Dictionary = (archetype_table.get(step, archetype_table[1]) as Dictionary).duplicate(true)
	if weapon_category.strip_edges().to_lower().contains("scythe"):
		base["move_name"] = "Wide Reaping Arc %d" % step
		base["arc_deg"] = maxf(float(base.get("arc_deg", 195.0)), 195.0 + float(step - 1) * 20.0)
		base["torso_twist_deg"] = 78.0 if step == 1 else (-86.0 if step == 2 else 112.0)
		base["lunge_speed"] = 5.6 if step == 1 else (6.4 if step == 2 else 7.8)
		base["squash_scale"] = Vector3(1.08, 0.92, 1.08)
	base["archetype"] = archetype
	base["weapon_category"] = weapon_category
	base["combo_step"] = step
	base["total_duration_sec"] = float(base["windup_sec"]) + float(base["active_sec"]) + float(base["recovery_sec"])
	return base


func is_combat_stance() -> bool:
	return current_stance == STANCE_COMBAT


func toggle_combat_stance() -> String:
	if current_stance == STANCE_EXPLORATION:
		enter_combat_stance()
	else:
		enter_exploration_stance()
	return current_stance


func enter_combat_stance() -> void:
	time_since_combat_action = 0.0
	if current_stance != STANCE_COMBAT:
		current_stance = STANCE_COMBAT
		stance_changed.emit(current_stance)


func enter_exploration_stance() -> void:
	is_guarding = false
	if current_stance != STANCE_EXPLORATION:
		current_stance = STANCE_EXPLORATION
		stance_changed.emit(current_stance)


func begin_attack(weapon_category: String, combo_step: int = 1) -> Dictionary:
	enter_combat_stance()
	active_weapon_category = resolve_weapon_category(weapon_category)
	active_combo_step = clampi(combo_step, 1, 3)
	active_attack_profile = get_attack_profile(weapon_category, active_combo_step)
	attack_elapsed_sec = 0.0
	attack_active = true
	time_since_combat_action = 0.0
	attack_profile_started.emit(active_attack_profile)
	return active_attack_profile


func trigger_hitstop(duration_sec: float = -1.0) -> float:
	var dur := duration_sec
	if dur < 0.0:
		dur = float(active_attack_profile.get("hitstop_sec", 0.04))
	hitstop_remaining_sec = maxf(hitstop_remaining_sec, maxf(0.0, dur))
	return hitstop_remaining_sec


func perform_dodge(input_dir: Vector3, is_sprinting: bool = false) -> Dictionary:
	var flat_dir := Vector3(input_dir.x, 0.0, input_dir.z)
	if flat_dir.length_squared() > 1e-4:
		flat_dir = flat_dir.normalized()
	else:
		flat_dir = Vector3(0.0, 0.0, -1.0)

	var use_step_dodge := (current_stance == STANCE_COMBAT) and not is_sprinting
	var d_type := "step_dodge" if use_step_dodge else "acrobatic_roll"
	var dur := STEP_DODGE_DURATION_SEC if use_step_dodge else ACROBATIC_ROLL_DURATION_SEC
	var iframes := STEP_DODGE_IFRAME_SEC if use_step_dodge else ACROBATIC_ROLL_IFRAME_SEC
	var spd := STEP_DODGE_SPEED if use_step_dodge else ACROBATIC_ROLL_SPEED
	var stam := STEP_DODGE_STAMINA if use_step_dodge else ACROBATIC_ROLL_STAMINA

	var dir_label := "forward"
	if absf(flat_dir.x) >= absf(flat_dir.z):
		dir_label = "sidestep_right" if flat_dir.x > 0.0 else "sidestep_left"
	elif flat_dir.z > 0.0:
		dir_label = "backstep"
	else:
		dir_label = "forward_step" if use_step_dodge else "forward_roll"

	dodge_active = true
	dodge_type = d_type
	dodge_direction_label = dir_label
	dodge_dir = flat_dir
	dodge_elapsed_sec = 0.0
	dodge_duration_sec = dur
	dodge_iframe_remaining_sec = iframes
	if use_step_dodge:
		time_since_combat_action = 0.0

	var result := {
		"type": d_type,
		"is_step_dodge": use_step_dodge,
		"is_roll": not use_step_dodge,
		"direction": flat_dir,
		"direction_label": dir_label,
		"duration_sec": dur,
		"iframe_sec": iframes,
		"speed": spd,
		"stamina_cost": stam,
		"stance": current_stance,
	}
	dodge_performed.emit(result)
	return result


func start_guard(now_sec: float = -1.0) -> void:
	enter_combat_stance()
	is_guarding = true
	guard_start_time = _sim_clock_sec if now_sec < 0.0 else now_sec
	time_since_combat_action = 0.0


func stop_guard() -> void:
	is_guarding = false


func evaluate_guard_parry(incoming_time: float) -> Dictionary:
	if not is_guarding:
		var miss := {
			"result": "none",
			"is_perfect_parry": false,
			"is_guard_block": false,
			"delta_sec": -1.0,
			"hitstop_sec": 0.0,
			"stagger_impulse": 0.0,
			"damage_mult": 1.0,
			"counter_ready": false,
		}
		parry_evaluated.emit(miss)
		return miss

	var delta_t := incoming_time - guard_start_time
	time_since_combat_action = 0.0
	if delta_t >= 0.0 and delta_t <= PERFECT_PARRY_WINDOW_SEC:
		parry_counter_timer = 1.25
		trigger_hitstop(0.085)
		var perfect := {
			"result": "perfect_parry",
			"is_perfect_parry": true,
			"is_guard_block": false,
			"delta_sec": delta_t,
			"hitstop_sec": 0.085,
			"stagger_impulse": 14.0,
			"damage_mult": 0.0,
			"counter_ready": true,
		}
		parry_evaluated.emit(perfect)
		return perfect

	if delta_t > PERFECT_PARRY_WINDOW_SEC:
		trigger_hitstop(0.03)
		var blocked := {
			"result": "guard_block",
			"is_perfect_parry": false,
			"is_guard_block": true,
			"delta_sec": delta_t,
			"hitstop_sec": 0.03,
			"stagger_impulse": 4.0,
			"damage_mult": 0.25,
			"counter_ready": false,
		}
		parry_evaluated.emit(blocked)
		return blocked

	var early := {
		"result": "none",
		"is_perfect_parry": false,
		"is_guard_block": false,
		"delta_sec": delta_t,
		"hitstop_sec": 0.0,
		"stagger_impulse": 0.0,
		"damage_mult": 1.0,
		"counter_ready": false,
	}
	parry_evaluated.emit(early)
	return early


func tick(delta: float, is_in_combat_activity: bool = false) -> void:
	if delta <= 0.0:
		return
	_sim_clock_sec += delta

	if hitstop_remaining_sec > 0.0:
		hitstop_remaining_sec = maxf(0.0, hitstop_remaining_sec - delta)
	if parry_counter_timer > 0.0:
		parry_counter_timer = maxf(0.0, parry_counter_timer - delta)
	if dodge_iframe_remaining_sec > 0.0:
		dodge_iframe_remaining_sec = maxf(0.0, dodge_iframe_remaining_sec - delta)

	if dodge_active:
		dodge_elapsed_sec += delta
		if dodge_elapsed_sec >= dodge_duration_sec:
			dodge_active = false

	if attack_active:
		var step_dt := delta * (0.15 if hitstop_remaining_sec > 0.0 else 1.0)
		attack_elapsed_sec += step_dt
		var total_dur := float(active_attack_profile.get("total_duration_sec", 0.36))
		if attack_elapsed_sec >= total_dur:
			attack_active = false

	if current_stance == STANCE_COMBAT:
		if is_in_combat_activity or attack_active or is_guarding or dodge_active:
			time_since_combat_action = 0.0
		elif auto_decay_to_exploration:
			time_since_combat_action += delta
			if time_since_combat_action >= combat_idle_timeout_sec:
				enter_exploration_stance()

	var target_blend := 1.0 if current_stance == STANCE_COMBAT else 0.0
	stance_blend = lerpf(stance_blend, target_blend, clampf(delta * 8.0, 0.0, 1.0))


func get_active_pose_state() -> Dictionary:
	var action := "idle"
	var norm_t := _sim_clock_sec
	if dodge_active:
		action = dodge_type
		norm_t = clampf(dodge_elapsed_sec / maxf(dodge_duration_sec, 0.001), 0.0, 1.0)
	elif attack_active and not active_attack_profile.is_empty():
		action = "attack"
		var total_dur := float(active_attack_profile.get("total_duration_sec", 0.36))
		norm_t = clampf(attack_elapsed_sec / maxf(total_dur, 0.001), 0.0, 1.0)
	elif parry_counter_timer > 0.95:
		action = "parry"
		norm_t = clampf((1.25 - parry_counter_timer) / 0.30, 0.0, 1.0)
	elif is_guarding:
		action = "guard"
		norm_t = 0.5
	return {
		"stance": current_stance,
		"action": action,
		"weapon_category": active_weapon_category,
		"combo_step": active_combo_step,
		"dodge_dir": dodge_dir,
		"t": norm_t,
	}


## Computes full-body procedural skeletal pose deltas for HumanoidAnimator.
## Always returns: hips_y, spine_yaw, chest_pitch, r_arm_pitch, r_arm_yaw,
## l_arm_pitch, knee_bend (plus phase / stance metadata).
func compute_joint_pose_offsets(state: Dictionary, t: float) -> Dictionary:
	var stance: String = String(state.get("stance", current_stance))
	var action: String = String(state.get("action", "idle"))
	var weapon_cat: String = resolve_weapon_category(String(state.get("weapon_category", active_weapon_category)))
	var combo_step: int = clampi(int(state.get("combo_step", active_combo_step)), 1, 3)

	var hips_y: float = 0.0
	var spine_yaw: float = 0.0
	var chest_pitch: float = 0.0
	var r_arm_pitch: float = 0.04
	var r_arm_yaw: float = 0.0
	var l_arm_pitch: float = 0.04
	var knee_bend: float = 0.04
	var phase_label: String = "idle"

	if stance == STANCE_COMBAT:
		# Grounded ready stance: knees bent, hips lowered, torso angled 22 deg, weapon raised forward
		var breath := sin(t * 2.6) * 0.012
		hips_y = -0.085 + breath
		spine_yaw = deg_to_rad(COMBAT_TORSO_ANGLE_DEG)
		chest_pitch = -0.10
		r_arm_pitch = 0.72
		r_arm_yaw = -0.22
		l_arm_pitch = 0.48
		knee_bend = 0.34
		if weapon_cat == ARCHETYPE_GREATSWORD:
			r_arm_pitch = 0.96
			l_arm_pitch = 0.76
			knee_bend = 0.40
			hips_y = -0.10 + breath
		elif weapon_cat == ARCHETYPE_SPEAR:
			r_arm_pitch = 0.62
			l_arm_pitch = 0.84
			spine_yaw = deg_to_rad(26.0)
		elif weapon_cat == ARCHETYPE_DAGGER:
			hips_y = -0.11 + breath
			knee_bend = 0.42
			r_arm_pitch = 0.66
			l_arm_pitch = 0.66
		elif weapon_cat == ARCHETYPE_RANGED_ARCANE:
			spine_yaw = deg_to_rad(32.0)
			r_arm_pitch = 0.88
			l_arm_pitch = 0.92
	else:
		# Relaxed natural exploration carry/stride
		var breath_e := sin(t * 1.8) * 0.006
		hips_y = breath_e
		spine_yaw = 0.0
		chest_pitch = 0.0
		r_arm_pitch = 0.04
		r_arm_yaw = 0.0
		l_arm_pitch = 0.04
		knee_bend = 0.04

	var u := clampf(t, 0.0, 1.0)
	if action == "attack":
		var prof: Dictionary = get_attack_profile(weapon_cat, combo_step)
		var total: float = maxf(0.001, float(prof["total_duration_sec"]))
		var w_end: float = float(prof["windup_sec"]) / total
		var a_end: float = (float(prof["windup_sec"]) + float(prof["active_sec"])) / total
		var twist_rad: float = deg_to_rad(float(prof["torso_twist_deg"]))
		var swing_rad: float = deg_to_rad(float(prof["shoulder_swing_deg"]))
		var k_drop: float = float(prof["knee_drop"])
		var c_float: float = float(prof["channel_float"])
		var recoil: float = float(prof["recoil_kickback"])

		if u < w_end:
			phase_label = "windup"
			var p := clampf(u / maxf(w_end, 0.001), 0.0, 1.0)
			var ease_p := p * p
			hips_y = -k_drop * 0.65 * ease_p + c_float * 0.6 * ease_p
			spine_yaw = lerpf(spine_yaw, -twist_rad * 0.65, ease_p)
			chest_pitch = lerpf(chest_pitch, 0.16 * ease_p, ease_p)
			r_arm_pitch = lerpf(r_arm_pitch, swing_rad * 0.88, ease_p)
			r_arm_yaw = lerpf(r_arm_yaw, -twist_rad * 0.48, ease_p)
			l_arm_pitch = lerpf(l_arm_pitch, 0.65 if weapon_cat == ARCHETYPE_GREATSWORD or weapon_cat == ARCHETYPE_DAGGER else 0.42, ease_p)
			knee_bend = lerpf(knee_bend, 0.36 + k_drop * 1.4, ease_p)
		elif u < a_end:
			phase_label = "active"
			var p := clampf((u - w_end) / maxf(a_end - w_end, 0.001), 0.0, 1.0)
			var snap := 1.0 - pow(1.0 - p, 3.0)
			hips_y = -k_drop * (0.65 + 0.35 * snap) + c_float * (0.6 + 0.4 * snap)
			spine_yaw = lerpf(-twist_rad * 0.65, twist_rad, snap)
			chest_pitch = lerpf(0.16, -0.24 - recoil * 0.35, snap)
			r_arm_pitch = lerpf(swing_rad * 0.88, 0.42 + swing_rad * 0.42, snap)
			r_arm_yaw = lerpf(-twist_rad * 0.48, twist_rad * 0.65, snap)
			l_arm_pitch = lerpf(0.65, 1.05 if weapon_cat == ARCHETYPE_DAGGER else 0.30, snap)
			knee_bend = 0.40 + k_drop * 1.85 * snap
		else:
			phase_label = "recovery"
			var p := clampf((u - a_end) / maxf(1.0 - a_end, 0.001), 0.0, 1.0)
			var settle := 1.0 - pow(1.0 - p, 2.0)
			hips_y = lerpf(-k_drop + c_float, -0.085, settle)
			spine_yaw = lerpf(twist_rad, deg_to_rad(COMBAT_TORSO_ANGLE_DEG), settle)
			chest_pitch = lerpf(-0.24 - recoil * 0.35, -0.10, settle)
			r_arm_pitch = lerpf(0.42 + swing_rad * 0.42, 0.72, settle)
			r_arm_yaw = lerpf(twist_rad * 0.65, -0.22, settle)
			l_arm_pitch = lerpf(0.30, 0.48, settle)
			knee_bend = lerpf(0.40 + k_drop * 1.85, 0.34, settle)
	elif action == "step_dodge":
		phase_label = "dodge"
		var arc := sin(u * PI)
		var dvec: Vector3 = state.get("dodge_dir", dodge_dir) as Vector3
		hips_y = -0.15 * arc
		spine_yaw = clampf(dvec.x, -1.0, 1.0) * 0.42 * arc
		chest_pitch = -0.26 * arc
		r_arm_pitch = 0.58 + 0.25 * arc
		r_arm_yaw = -0.30 * arc
		l_arm_pitch = 0.62 + 0.20 * arc
		knee_bend = 0.34 + 0.36 * arc
	elif action == "acrobatic_roll":
		phase_label = "dodge"
		var arc := sin(u * PI)
		hips_y = -0.34 * arc
		spine_yaw = 0.24 * arc
		chest_pitch = -0.82 * arc
		r_arm_pitch = 1.08 * arc
		r_arm_yaw = 0.32 * arc
		l_arm_pitch = 1.12 * arc
		knee_bend = 0.20 + 1.15 * arc
	elif action == "guard":
		phase_label = "guard"
		hips_y = -0.11
		spine_yaw = deg_to_rad(28.0)
		chest_pitch = -0.12
		r_arm_pitch = 1.18
		r_arm_yaw = -0.45
		l_arm_pitch = 0.98
		knee_bend = 0.44
	elif action == "parry":
		phase_label = "parry"
		var snap := sin(u * PI)
		hips_y = -0.12
		spine_yaw = deg_to_rad(28.0) - 0.58 * snap
		chest_pitch = -0.06 + 0.16 * snap
		r_arm_pitch = 1.18 + 0.42 * snap
		r_arm_yaw = -0.45 + 0.92 * snap
		l_arm_pitch = 0.98 - 0.35 * snap
		knee_bend = 0.46

	return {
		"hips_y": hips_y,
		"spine_yaw": spine_yaw,
		"chest_pitch": chest_pitch,
		"r_arm_pitch": r_arm_pitch,
		"r_arm_yaw": r_arm_yaw,
		"l_arm_pitch": l_arm_pitch,
		"knee_bend": knee_bend,
		"stance": stance,
		"phase": phase_label,
		"weapon_category": weapon_cat,
	}
