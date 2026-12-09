class_name AuraHakiSystem
extends Node

## Blox Fruits-Inspired Armament Aura & Observation (Instinct) Aura System:
## - Armament Aura [H]: Learned from Master Kenji (Aura Tutor). Levels up on every melee/gauntlet/claw/sword
##   hit while active across 6 Blox Fruits visual stages (Stage 0 Hands -> Stage 5 Full-Body Obsidian-Gold Aura).
## - Observation Aura [K]: Learned from Seer Kora (Instinct Tutor). Grants rechargeable automatic Instinct Dodges
##   (2 up to 8 charges) and levels up every time you evade a hit while active.

signal aura_event(msg: String)
signal armament_stage_changed(stage: int)
signal observation_changed()

const ARMAMENT_STAGE_THRESHOLDS: Array[int] = [0, 15, 45, 95, 175, 300]
const ARMAMENT_STAGE_NAMES: Array[String] = [
	"Stage 0 · Knuckles",
	"Stage 1 · Forearms",
	"Stage 2 · Full Arms",
	"Stage 3 · Arms & Torso",
	"Stage 4 · Upper & Legs",
	"Stage 5 · Full-Body Sovereign Aura"
]

# Armament Aura state
var armament_unlocked: bool = false
var armament_active: bool = false
var armament_xp: int = 0
var armament_stage: int = 0 # 0..5

# Observation (Instinct) Aura state
var observation_unlocked: bool = false
var observation_active: bool = false
var observation_xp: int = 0
var observation_dodges: int = 2
var observation_recharge_timer: float = 0.0
var skill_tree: SkillTreeSystem = null

func _process(delta: float) -> void:
	if observation_unlocked:
		var max_d := get_max_observation_dodges()
		if observation_dodges < max_d:
			var interval := 6.5 * (skill_tree.get_obs_recharge_mult() if skill_tree else 1.0)
			observation_recharge_timer += delta
			if observation_recharge_timer >= interval:
				observation_recharge_timer = 0.0
				observation_dodges += 1

func unlock_armament(progression: ProgressionSystem, free_unlock: bool = false) -> Dictionary:
	if armament_unlocked:
		return {"ok": true, "message": "Armament Aura already learned (%s, %d XP)." % [ARMAMENT_STAGE_NAMES[armament_stage], armament_xp]}
	if not free_unlock and progression and progression.gold_pounds < 75:
		return {"ok": false, "message": "Master Kenji requires 75g to teach Armament Aura [H]."}
	if not free_unlock and progression:
		progression.gold_pounds -= 75
		progression.stats_changed.emit()
	armament_unlocked = true
	armament_active = true
	armament_stage_changed.emit(armament_stage)
	return {"ok": true, "message": "LEARNED ARMAMENT AURA [H]! Land melee/gauntlet/claw/sword hits while active to reach Stage 5 Full-Body!"}

func unlock_observation(progression: ProgressionSystem, free_unlock: bool = false) -> Dictionary:
	if observation_unlocked:
		observation_changed.emit()
		return {"ok": true, "message": "Observation Aura already learned (XP: %d, Max Dodges: %d)." % [observation_xp, get_max_observation_dodges()]}
	if not free_unlock and progression and progression.gold_pounds < 100:
		return {"ok": false, "message": "Seer Kora requires 100g to awaken Observation Aura [K]."}
	if not free_unlock and progression:
		progression.gold_pounds -= 100
		progression.stats_changed.emit()
	observation_unlocked = true
	observation_active = true
	observation_dodges = get_max_observation_dodges()
	observation_changed.emit()
	return {"ok": true, "message": "AWAKENED OBSERVATION AURA [K]! Auto-dodge enemy strikes to level Instinct up to 8+ Dodge Charges!"}

func toggle_armament() -> String:
	if not armament_unlocked:
		return "Find Master Kenji (Aura Tutor, east of Hub at x=34, z=18) to learn Armament Aura [H]!"
	armament_active = not armament_active
	armament_stage_changed.emit(armament_stage)
	return "Armament Aura [H]: %s (%s)" % ["ACTIVE" if armament_active else "OFF", ARMAMENT_STAGE_NAMES[armament_stage]]

func toggle_observation() -> String:
	if not observation_unlocked:
		return "Find Seer Kora (Instinct Tutor, Whisperwoods Ridge at x=-28, z=-34) to learn Observation Aura [K]!"
	observation_active = not observation_active
	observation_changed.emit()
	return "Observation Aura [K]: %s (%d/%d Dodges)" % ["ACTIVE" if observation_active else "OFF", observation_dodges, get_max_observation_dodges()]

func record_armament_hit(xp_gain: int = 1) -> void:
	if not armament_unlocked or not armament_active:
		return
	var gain := skill_tree.get_haki_xp_gain(xp_gain) if skill_tree else xp_gain
	armament_xp += gain
	var new_stage := armament_stage
	for i in range(ARMAMENT_STAGE_THRESHOLDS.size()):
		if armament_xp >= ARMAMENT_STAGE_THRESHOLDS[i]:
			new_stage = i
	if new_stage > armament_stage:
		armament_stage = new_stage
		armament_stage_changed.emit(armament_stage)
		aura_event.emit("★ ARMAMENT AURA EVOLVED -> %s!" % ARMAMENT_STAGE_NAMES[armament_stage])

func get_armament_damage_mult() -> float:
	if not armament_unlocked or not armament_active:
		return 1.0
	return 1.12 + float(armament_stage) * 0.055 # 1.12x (Stage 0) -> 1.40x (Stage 5)

func get_armament_defense_mult() -> float:
	if not armament_unlocked or not armament_active:
		return 1.0
	return 0.90 - float(armament_stage) * 0.04 # 10% DR -> 30% DR at Stage 5

func get_max_observation_dodges() -> int:
	if not observation_unlocked:
		return 0
	var bonus := skill_tree.get_obs_bonus_dodges() if skill_tree else 0
	return mini(11, 2 + int(observation_xp / 25) + bonus)

func try_observation_dodge() -> bool:
	if not observation_unlocked or not observation_active or observation_dodges <= 0:
		return false
	observation_dodges -= 1
	observation_xp += skill_tree.get_haki_xp_gain(1) if skill_tree else 1
	var max_d := get_max_observation_dodges()
	observation_changed.emit()
	aura_event.emit("OBSERVATION DODGE! (%d/%d Dodges | Instinct XP: %d)" % [observation_dodges, max_d, observation_xp])
	return true
