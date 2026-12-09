class_name RacialAbilityController
extends Node

## Balanced grounded Racial Signature Abilities (Update 20 — no innate Dragon flight).

signal racial_ability_activated(race_id: String, ability_name: String)

const RACE_SIGNATURE_ABILITIES := {
	"HUMAN": {
		"ability_name": "Indomitable Adaptability",
		"cooldown": 22.0,
		"description": "Triggers a surge of mortal willpower: +25% XP & Weapon Mastery gain, clears mild Sanity tremor, and resets dodge stamina."
	},
	"SYLVAN_ELF": {
		"ability_name": "Gale-Step & Keen Sight",
		"cooldown": 16.0,
		"description": "Enhances sprint/parkour velocity by +30% for 8s and widens Critical Parry & Bow weakpoint precision windows."
	},
	"IRONFORGE_DWARF": {
		"ability_name": "Runic Stone-Skin",
		"cooldown": 25.0,
		"description": "Hardens body like tempered anvil steel for 8s (+45% physical/knockback resistance and +20% Forge heat sweet-spot margin)."
	},
	"SPIRIT_KIN": {
		"ability_name": "Astral Veil Phase",
		"cooldown": 18.0,
		"description": "Briefly shifts half-way into the Spirit World for 3.5s, turning semi-translucent to evade aggro sensors and slip past melee strikes."
	},
	"DRAGONBORN": {
		"ability_name": "Draconic Ember Breath & Scale Roar",
		"cooldown": 20.0,
		"description": "Grounded ancient bloodline power: exhales a forward cone of scorching draconic flame (applies Burning & knockback) and hardens scales (+25% armor) without aerial flight."
	},
	"ABYSSAL_FIEND": {
		"ability_name": "Crimson Blood-Siphon",
		"cooldown": 20.0,
		"description": "Unleashes a dark aura pulse that leeches HP from nearby bleeding/wounded foes while trading a small amount of Sanity."
	},
	"MERMEN": {
		"ability_name": "Tidal Surge & Ocean Grace",
		"cooldown": 18.0,
		"description": "Unleashes a high-pressure ocean wave that knocks foes back and boosts swimming & sprint velocity by +35% for 8s."
	}
}

const DISPLAY_RACE_TO_ID := {
	"Human": "HUMAN",
	"Highlander": "HUMAN",
	"Elf-Descendant": "SYLVAN_ELF",
	"Giant-Kin": "IRONFORGE_DWARF",
	"Ironforge Dwarf": "IRONFORGE_DWARF",
	"Spirit-Touched": "SPIRIT_KIN",
	"Dragonborn": "DRAGONBORN",
	"Mermen": "MERMEN",
	"Sanguine": "ABYSSAL_FIEND",
	"Abyss-Blood": "ABYSSAL_FIEND",
	"Abyssal": "ABYSSAL_FIEND"
}

var active_race: String = "HUMAN"
var cooldown_remaining: float = 0.0
var buff_remaining: float = 0.0
var skill_tree: SkillTreeSystem = null

func _process(delta: float) -> void:
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if buff_remaining > 0.0:
		buff_remaining = maxf(0.0, buff_remaining - delta)

func set_character_race(race_name_or_id: String) -> void:
	if DISPLAY_RACE_TO_ID.has(race_name_or_id):
		active_race = DISPLAY_RACE_TO_ID[race_name_or_id]
	else:
		var upper := race_name_or_id.to_upper()
		active_race = upper if RACE_SIGNATURE_ABILITIES.has(upper) else "HUMAN"

func get_active_ability_spec() -> Dictionary:
	return RACE_SIGNATURE_ABILITIES.get(active_race, RACE_SIGNATURE_ABILITIES["HUMAN"])

func activate_racial_signature_ability(player_node: Node3D) -> Dictionary:
	if cooldown_remaining > 0.0:
		return {"activated": false, "reason": "Cooldown: %.1fs" % cooldown_remaining}

	var spec: Dictionary = get_active_ability_spec()
	var cd_mult := skill_tree.get_racial_cooldown_mult() if skill_tree else 1.0
	var pot_mult := skill_tree.get_racial_potency_mult() if skill_tree else 1.0
	cooldown_remaining = float(spec["cooldown"]) * cd_mult
	buff_remaining = 8.0 * pot_mult
	racial_ability_activated.emit(active_race, spec["ability_name"])

	var effect_payload := {
		"activated": true,
		"race": active_race,
		"ability_name": spec["ability_name"],
		"allows_flight": false
	}

	match active_race:
		"HUMAN":
			effect_payload["xp_multiplier"] = 1.25 * pot_mult
			effect_payload["stamina_reset"] = true
			effect_payload["sanity_restore"] = 15.0 * pot_mult
		"SYLVAN_ELF":
			effect_payload["move_speed_mult"] = 1.30
			effect_payload["parry_window_bonus"] = 0.08 * pot_mult
		"IRONFORGE_DWARF":
			effect_payload["damage_reduction"] = 0.45
			effect_payload["knockback_resist"] = 0.80
		"SPIRIT_KIN":
			buff_remaining = 3.5 * pot_mult
			effect_payload["stealth_aggro_mult"] = 0.15
			effect_payload["phase_evasion"] = true
		"DRAGONBORN":
			effect_payload["cone_flame_damage"] = 55.0 * pot_mult
			effect_payload["applies_status"] = "BURNING"
			effect_payload["cone_knockback"] = 14.0
			effect_payload["scale_armor_bonus"] = 0.25
			if player_node:
				effect_payload["origin"] = player_node.global_position
				effect_payload["forward"] = -player_node.global_transform.basis.z
		"ABYSSAL_FIEND":
			effect_payload["lifesteal_pulse_damage"] = 40.0 * pot_mult
			effect_payload["heal_amount"] = 30.0 * pot_mult
			effect_payload["sanity_cost"] = 8.0
		"MERMEN":
			effect_payload["cone_flame_damage"] = 48.0 * pot_mult
			effect_payload["move_speed_mult"] = 1.35
			effect_payload["cone_knockback"] = 16.0

	return effect_payload
