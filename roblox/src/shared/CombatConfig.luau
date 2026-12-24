--!strict
-- Core Combat & Resource Baseline (100-HP Baseline, 3-Hit Combo, Parry, Dodge i-Frames)

local CombatConfig = {
	BASE_MAX_HP = 100,
	BASE_MAX_STAMINA = 100,
	BASE_MAX_SPIRIT = 100,
	BASE_WALK_SPEED = 18,
	SPRINT_SPEED_MULT = 1.55,
	SPRINT_STAMINA_DRAIN_PER_SEC = 14,
	SPRINT_MIN_STAMINA = 8,

	STAMINA_REGEN_PER_SEC = 18,
	SPIRIT_REGEN_PER_SEC = 10,

	-- 3-Hit Melee Combo
	COMBO_WINDOW_SEC = 1.15,
	COMBO_COOLDOWN_SEC = 0.34,
	COMBO_RANGE_STUDS = 10.5,
	COMBO_MULTIPLIERS = { 1.0, 1.18, 1.55 },
	COMBO_STAMINA_COST = 8,

	-- Critical Parry [F]
	PARRY_WINDOW_SEC = 0.38,
	PARRY_COOLDOWN_SEC = 1.25,
	PARRY_REFLECT_RATIO = 0.65,
	PARRY_STAGGER_SEC = 2.2,

	-- Dodge Roll [Q]
	DODGE_IFRAME_SEC = 0.42,
	DODGE_COOLDOWN_SEC = 0.95,
	DODGE_STAMINA_COST = 22,
	DODGE_SPEED = 52,
	DODGE_DURATION_SEC = 0.24,

	-- Armament Aura [H]
	AURA_BASE_DAMAGE_BONUS = 0.20,
	AURA_BASE_DR = 0.15,
	AURA_SPIRIT_DRAIN_PER_SEC = 4.0,

	-- Pathway Skills [Z] / [X] / [C]
	SKILLS = {
		Z = {
			name = "Pathway Bolt",
			spiritCost = 18,
			cooldown = 2.5,
			baseDamage = 28,
			range = 42,
			radius = 7,
		},
		X = {
			name = "Pathway Distortion",
			spiritCost = 30,
			cooldown = 5.5,
			baseDamage = 42,
			range = 18,
			radius = 16,
		},
		C = {
			name = "Pathway Domain Burst",
			spiritCost = 48,
			cooldown = 10.0,
			baseDamage = 68,
			range = 24,
			radius = 22,
		},
	},
}

return CombatConfig
