--!strict
-- Core Combat & Resource Baseline (100-HP Baseline, 5-Hit Combo, R Parry, Q Dash, J/K/H Haki, T Flash-Step, Z/X/C/V/F/G Skills)

local CombatConfig = {
	BASE_MAX_HP = 100,
	BASE_MAX_STAMINA = 100,
	BASE_MAX_SPIRIT = 100,
	BASE_WALK_SPEED = 18,
	SPRINT_SPEED_MULT = 1.55,
	SPRINT_STAMINA_DRAIN_PER_SEC = 14,
	SPRINT_MIN_STAMINA = 8,
	GEPPO_ENERGY_COST = 8,

	STAMINA_REGEN_PER_SEC = 18,
	SPIRIT_REGEN_PER_SEC = 10,

	-- 5-Hit Melee Combo (Step 5 = Power Bomb finisher)
	COMBO_HITS = 5,
	POWER_BOMB_STEP = 5,
	COMBO_WINDOW_SEC = 1.15,
	COMBO_COOLDOWN_SEC = 0.34,
	COMBO_RANGE_STUDS = 10.5,
	COMBO_MULTIPLIERS = { 1.0, 1.12, 1.24, 1.36, 1.55 },
	COMBO_STAMINA_COST = 8,

	-- Critical Parry [R] & HoldBlock Posture
	PARRY_KEY = "R",
	PARRY_ACTIVE_SEC = 0.24,
	PARRY_WHIFF_SEC = 0.42,
	PARRY_WINDOW_SEC = 0.24,
	PARRY_COOLDOWN_SEC = 1.25,
	PARRY_RESET_COOLDOWN_SEC = 0.35,
	PARRY_REFLECT_RATIO = 0.65,
	PARRY_STAGGER_SEC = 1.8,
	HOLD_BLOCK_POSTURE_MAX = 100,
	GUARD_BREAK_STAGGER_SEC = 1.4,

	-- Anti-Infinite-Stun & Buffered Counter Queue
	BUFFERED_STUN_SEC = 1.75,
	HITSTUN_DECAY_START = 13,
	HITSTUN_FLOOR = 0.20,
	HITSTUN_RESET_WINDOW_SEC = 2.5,
	HITSTUN_BUFFERED_HIT_CAP = 16,

	-- Additive Damage Bonus Bucket Cap
	ADDITIVE_BONUS_CAP = 0.85,

	-- Logia Elemental Reflex Charge Bar
	LOGIA_BAR_MAX = 10,
	LOGIA_BAR_MAX_SCALED = 20,
	LOGIA_BAR_REGEN_SEC = 1.2,

	-- Spatial Broadcast Culling Radii (studs)
	SPATIAL_VFX_RADIUS = 220,
	SPATIAL_DMG_RADIUS = 120,

	-- Multiplayer Boss Scaling & Contribution Credit
	BOSS_CREDIT_MIN_SHARE = 0.08,
	BOSS_HP_SCALE_PER_PLAYER = 0.45,
	BOSS_HP_SCALE_MAX_EXTRA = 5,

	-- Dodge Roll [Q]
	DODGE_IFRAME_SEC = 0.42,
	DODGE_COOLDOWN_SEC = 0.95,
	DODGE_STAMINA_COST = 22,
	DODGE_SPEED = 52,
	DODGE_DURATION_SEC = 0.24,

	-- Flash-Step / Soru [T]
	FLASH_STEP_ENERGY_COST = 12,
	FLASH_STEP_COOLDOWN_SEC = 5.5,
	FLASH_STEP_MAX_RANGE = 78,

	-- Busoshoku Armament Haki [J]
	AURA_BASE_DAMAGE_BONUS = 0.12,
	AURA_STAGE_BONUS = 0.04,
	AURA_BASE_DR = 0.15,
	AURA_SPIRIT_DRAIN_PER_SEC = 4.0,

	-- Observation Haki / Instinct [K]
	INSTINCT_MAX_DODGES = 4,
	INSTINCT_WALL_SHIMMER_RANGE = 180,
	KEN_TRICK_GRACE_SEC = 0.18,
	INSTINCT_REGEN_SEC = 6.0,

	-- Conqueror's Aura Burst [H]
	CONQUEROR_UNLOCK_LEVEL = 50,
	CONQUEROR_ENERGY_COST = 25,
	CONQUEROR_COOLDOWN_SEC = 18.0,
	CONQUEROR_RADIUS = 65,
	CONQUEROR_STAGGER_SEC = 3.0,
	CONQUEROR_BOSS_STAGGER_MULT = 0.35,
	CONQUEROR_BOSS_CC_ICD_SEC = 30.0,

	-- Active Hotbar Skills [Z] / [X] / [C] / [V] / [F] / [G]
	SKILLS = {
		Z = {
			name = "Projectile",
			archetype = "Projectile",
			spiritCost = 16,
			cooldown = 2.5,
			baseDamage = 32,
			range = 32,
			radius = 12,
		},
		X = {
			name = "Linear Dash",
			archetype = "LinearDash",
			spiritCost = 24,
			cooldown = 4.5,
			baseDamage = 46,
			range = 20,
			radius = 12,
		},
		C = {
			name = "Dual Beam",
			archetype = "Beam",
			spiritCost = 32,
			cooldown = 6.5,
			baseDamage = 60,
			range = 28,
			radius = 18,
		},
		V = {
			name = "Grab / Slam",
			archetype = "Slam",
			spiritCost = 40,
			cooldown = 9.0,
			baseDamage = 78,
			range = 14,
			radius = 18,
		},
		F = {
			name = "AoE Burst",
			archetype = "AoEBurst",
			spiritCost = 18,
			cooldown = 4.0,
			baseDamage = 24,
			range = 10,
			radius = 16,
		},
		G = {
			name = "Giant Heavy Finisher",
			archetype = "HeavyFinisher",
			spiritCost = 52,
			cooldown = 13.0,
			baseDamage = 115,
			range = 14,
			radius = 26,
		},
	},
}

return CombatConfig
