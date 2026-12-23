class_name CombatEntitySpec
extends Resource

## Typed Godot Resource schema for creatures and combat archetypes.
## Enables editor-inspectable balancing and eliminates stringly-typed dictionary bugs.

@export var species_id: String = ""
@export var display_name: String = ""
@export var creature_class: String = "Beast"
@export_enum("Weak", "Small", "Medium", "Hard", "Boss") var tier: String = "Small"
@export var biome: String = "Whispering Wilds"
@export_enum("Passive", "Neutral", "Aggressive", "Alpha") var temperament: String = "Aggressive"
@export var archetype: String = "quadruped"
@export var signature_mechanic: String = "PACK_HOWL"
@export var special_drop: String = ""

@export_group("Combat Tuning")
@export var base_hp: float = 100.0
@export var max_shield: float = 0.0
@export var max_posture: float = 80.0
@export var base_damage: float = 12.0
@export var move_speed: float = 5.0
@export var model_scale: float = 1.0

@export_group("Palette")
@export var primary_color: Color = Color(0.35, 0.35, 0.35)
@export var accent_color: Color = Color(0.85, 0.65, 0.25)
@export var eye_color: Color = Color(1.0, 0.85, 0.25)


static func from_species_dict(id: String, raw: Dictionary) -> CombatEntitySpec:
	var spec := CombatEntitySpec.new()
	spec.species_id = id
	spec.display_name = id.replace("_", " ")
	spec.creature_class = String(raw.get("class", "Beast"))
	spec.tier = String(raw.get("tier", "Small"))
	spec.biome = String(raw.get("biome", "Whispering Wilds"))
	spec.temperament = String(raw.get("temperament", "Aggressive"))
	spec.archetype = String(raw.get("archetype", "quadruped"))
	spec.signature_mechanic = String(raw.get("mechanic", "PACK_HOWL"))
	spec.special_drop = String(raw.get("special_drop", ""))
	spec.base_hp = float(raw.get("base_hp", 100.0))
	spec.max_shield = float(raw.get("shield", 0.0))
	spec.max_posture = float(raw.get("posture", maxf(45.0, spec.base_hp * 0.45)))
	spec.base_damage = float(raw.get("dmg", 12.0))
	spec.move_speed = float(raw.get("speed", 5.0))
	spec.model_scale = float(raw.get("scale", 1.0))
	spec.primary_color = raw.get("primary", spec.primary_color) as Color
	spec.accent_color = raw.get("accent", spec.accent_color) as Color
	spec.eye_color = raw.get("eye", spec.eye_color) as Color
	return spec
