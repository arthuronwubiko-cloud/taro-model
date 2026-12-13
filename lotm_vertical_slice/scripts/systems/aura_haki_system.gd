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

func get_sequence_escalation_factor(sequence_rank: int = 10) -> float:
	var seq := clampi(sequence_rank, 0, 10)
	return float(10 - seq) / 10.0

func get_evolution_vfx_tier(sequence_rank: int = 10, mastery_ratio: float = 0.0) -> int:
	var seq := clampi(sequence_rank, 0, 10)
	var m := clampf(mastery_ratio, 0.0, 1.0)
	if seq <= 3 or m >= 0.85:
		return 3
	if seq <= 6 or m >= 0.55:
		return 2
	if seq <= 9 or m >= 0.25:
		return 1
	return 0

func get_armament_vfx_color(sequence_rank: int = 10) -> Color:
	var seq_factor := get_sequence_escalation_factor(sequence_rank)
	if armament_stage >= 5:
		return Color(0.784, 0.608, 0.235).lerp(Color(0.98, 0.84, 0.34), seq_factor * 0.65)
	var base_col := Color(0.620, 0.400, 0.980) if armament_stage >= 2 else Color(0.50, 0.24, 0.88)
	return base_col.lerp(Color(0.784, 0.608, 0.235), seq_factor * 0.45)

func get_observation_vfx_color(sequence_rank: int = 10) -> Color:
	var seq_factor := get_sequence_escalation_factor(sequence_rank)
	return Color(0.240, 0.880, 0.980).lerp(Color(0.620, 0.400, 0.980), seq_factor * 0.35)

func get_armament_shader_params(
	sequence_rank: int = 10,
	mastery_ratio: float = 0.0,
	reduced_motion: bool = false,
	pathway_accent: Color = Color(0.784, 0.608, 0.235)
) -> Dictionary:
	var seq := clampi(sequence_rank, 0, 10)
	var seq_factor := get_sequence_escalation_factor(seq)
	var m_ratio := clampf(mastery_ratio, 0.0, 1.0)
	var evo_factor := maxf(seq_factor, m_ratio)
	var stage_f := float(clampi(armament_stage, 0, 5))
	var stage_norm := stage_f / 5.0

	var rim_col := get_armament_vfx_color(seq)
	var vein_col := Color(0.784, 0.608, 0.235).lerp(pathway_accent, evo_factor * 0.55)
	if armament_stage >= 5:
		vein_col = Color(0.96, 0.84, 0.38).lerp(pathway_accent, seq_factor * 0.35)

	var arm_strength := (1.0 + stage_norm * 0.30 + evo_factor * 0.25) if (armament_unlocked and armament_active) else 0.0
	var obs_strength := (0.95 + evo_factor * 0.30) if (observation_unlocked and observation_active) else 0.0
	var rim_pow := clampf(3.0 - stage_norm * 0.65 - evo_factor * 0.35, 1.2, 3.2)
	var emit_energy := 1.25 + stage_norm * 0.85 + evo_factor * 0.65
	var pulse_spd := 0.55 if reduced_motion else (2.1 + stage_norm * 1.15 + evo_factor * 0.95)

	return {
		"base_obsidian_color": Color(0.0706, 0.0784, 0.1020, 1.0),
		"rim_color": rim_col,
		"vein_color": vein_col,
		"observation_color": Color(0.240, 0.880, 0.980, 1.0),
		"observation_secondary_color": Color(0.620, 0.400, 0.980, 1.0),
		"armament_strength": arm_strength,
		"observation_strength": obs_strength,
		"aura_stage": stage_f,
		"sequence_rank": float(seq),
		"mastery_ratio": m_ratio,
		"rim_power": rim_pow,
		"emission_energy": emit_energy,
		"pulse_speed": pulse_spd
	}

func get_observation_shader_params(
	sequence_rank: int = 10,
	mastery_ratio: float = 0.0,
	reduced_motion: bool = false
) -> Dictionary:
	var seq := clampi(sequence_rank, 0, 10)
	var seq_factor := get_sequence_escalation_factor(seq)
	var m_ratio := clampf(mastery_ratio, 0.0, 1.0)
	var evo_factor := maxf(seq_factor, m_ratio)
	var obs_xp_factor := clampf(float(observation_xp) / 150.0, 0.0, 1.0)
	var obs_strength := (1.05 + obs_xp_factor * 0.35 + evo_factor * 0.35) if (observation_unlocked and observation_active) else 0.0
	var pulse_spd := 0.50 if reduced_motion else (2.4 + obs_xp_factor * 0.85 + evo_factor * 0.85)
	return {
		"base_obsidian_color": Color(0.090, 0.115, 0.195, 1.0),
		"rim_color": Color(0.240, 0.880, 0.980, 1.0),
		"vein_color": Color(0.620, 0.400, 0.980, 1.0),
		"observation_color": Color(0.240, 0.880, 0.980, 1.0),
		"observation_secondary_color": Color(0.620, 0.400, 0.980, 1.0),
		"armament_strength": 0.0,
		"observation_strength": obs_strength,
		"aura_stage": float(clampi(armament_stage, 0, 5)),
		"sequence_rank": float(seq),
		"mastery_ratio": m_ratio,
		"rim_power": clampf(2.2 - evo_factor * 0.35, 1.2, 2.6),
		"emission_energy": 1.35 + obs_xp_factor * 0.45 + evo_factor * 0.55,
		"pulse_speed": pulse_spd
	}

