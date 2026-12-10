class_name BalanceSimulator
extends RefCounted

const BASE_HP := 100.0
const MAX_RECOMMENDED_WEAPON_DAMAGE := 100.0

static func validate_catalog(weapons: Array[Dictionary], rarity_multipliers: Dictionary) -> Dictionary:
	var issues: Array[String] = []
	var names := {}
	for weapon in weapons:
		var name := String(weapon.get("name", ""))
		var damage := float(weapon.get("dmg", 0.0))
		var level := int(weapon.get("lvl", 0))
		if name.is_empty() or names.has(name):
			issues.append("Duplicate or empty weapon name: %s" % name)
		names[name] = true
		if damage <= 0.0 or damage > MAX_RECOMMENDED_WEAPON_DAMAGE:
			issues.append("%s has invalid base damage %.1f" % [name, damage])
		if level < 1 or level > 150:
			issues.append("%s has invalid level %d" % [name, level])
	var last := 0.0
	for rarity in [0, 1, 2, 3, 4]:
		var value := float(rarity_multipliers.get(rarity, 0.0))
		if value <= last:
			issues.append("Rarity multiplier %d is not strictly increasing" % rarity)
		last = value
	return {"ok": issues.is_empty(), "issues": issues, "weapon_count": weapons.size()}

static func simulate_combat_damage(base_damage: float, rarity_multiplier: float, level: int, combo_step: int) -> float:
	var stat_multiplier := 1.0 + float(maxi(1, level) - 1) * 0.012
	var combo_multiplier := 1.0 if combo_step == 1 else (1.25 if combo_step == 2 else 1.70)
	return base_damage * rarity_multiplier * stat_multiplier * combo_multiplier

static func simulate_reward(level: int, enemy_tier: String) -> Dictionary:
	var tier_base := {
		"Weak": {"xp": 30, "gold": 18},
		"Small": {"xp": 45, "gold": 28},
		"Medium": {"xp": 72, "gold": 42},
		"Hard": {"xp": 110, "gold": 68},
		"Boss": {"xp": 250, "gold": 180}
	}
	var base: Dictionary = tier_base.get(enemy_tier, tier_base["Weak"])
	var level_scale := 1.0 + float(clampi(level, 1, 150) - 1) * 0.006
	return {
		"xp": int(round(float(base["xp"]) * level_scale)),
		"gold": int(round(float(base["gold"]) * level_scale))
	}

static func validate_player_pool(level: int, strength: int, stamina: int, armor_hp_bonus: float) -> Dictionary:
	var safe_level := clampi(level, 1, 150)
	var max_hp := BASE_HP + float(safe_level - 1) * 5.0 + float(maxi(0, strength)) + float(maxi(0, stamina)) * 0.5 + armor_hp_bonus
	return {
		"ok": max_hp >= BASE_HP and max_hp <= 2500.0,
		"max_hp": max_hp
	}
