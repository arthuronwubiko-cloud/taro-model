class_name CombatMotionProfiles
extends RefCounted

## Each weapon has a distinct motion identity. Values are authored as joint-space
## poses; the player controller supplies timing and applies the sampled pose.
const PROFILES := {
	"Iron Shortsword":
	{
		"id": "shortsword",
		"style": "blade",
		"duration": 0.34,
		"windup_end": 0.34,
		"impact": 0.62,
		"reach": 1.0,
		"windup": Vector3(-0.95, 0.62, -0.18),
		"strike": Vector3(-1.58, -0.72, 0.38),
		"recovery": Vector3(-0.34, 0.08, 0.12),
		"off_arm": Vector3(-0.16, 0.14, 0.06),
		"torso": Vector3(0.10, -0.24, 0.10),
		"head": Vector3(0.02, 0.12, 0.0),
		"weapon_roll": -0.12,
		"leg_swing": 0.15,
		"lunge": 0.16
	},
	"Longsword":
	{
		"id": "longsword",
		"style": "blade",
		"duration": 0.40,
		"windup_end": 0.36,
		"impact": 0.64,
		"reach": 1.15,
		"windup": Vector3(-1.18, 0.78, -0.24),
		"strike": Vector3(-1.72, -0.58, 0.48),
		"recovery": Vector3(-0.28, 0.12, 0.08),
		"off_arm": Vector3(-0.24, 0.22, 0.10),
		"torso": Vector3(0.12, -0.30, 0.12),
		"head": Vector3(0.02, 0.14, 0.0),
		"weapon_roll": -0.18,
		"leg_swing": 0.18,
		"lunge": 0.20
	},
	"Katana":
	{
		"id": "katana",
		"style": "blade",
		"duration": 0.37,
		"windup_end": 0.30,
		"impact": 0.58,
		"reach": 1.12,
		"windup": Vector3(-0.82, 0.92, -0.28),
		"strike": Vector3(-1.46, -0.82, 0.68),
		"recovery": Vector3(-0.22, 0.18, -0.04),
		"off_arm": Vector3(-0.36, 0.28, 0.04),
		"torso": Vector3(0.08, -0.34, 0.18),
		"head": Vector3(0.04, 0.16, 0.02),
		"weapon_roll": -0.08,
		"leg_swing": 0.16,
		"lunge": 0.24
	},
	"Saber":
	{
		"id": "saber",
		"style": "blade",
		"duration": 0.36,
		"windup_end": 0.28,
		"impact": 0.56,
		"reach": 1.08,
		"windup": Vector3(-0.72, 0.72, -0.40),
		"strike": Vector3(-1.34, -0.44, 0.76),
		"recovery": Vector3(-0.18, 0.10, 0.16),
		"off_arm": Vector3(-0.18, 0.18, 0.12),
		"torso": Vector3(0.06, -0.26, 0.22),
		"head": Vector3(0.03, 0.12, 0.03),
		"weapon_roll": -0.16,
		"leg_swing": 0.18,
		"lunge": 0.20
	},
	"Rapier":
	{
		"id": "rapier",
		"style": "thrust",
		"duration": 0.30,
		"windup_end": 0.40,
		"impact": 0.66,
		"reach": 1.26,
		"windup": Vector3(-0.42, 0.34, -0.12),
		"strike": Vector3(-1.18, -0.08, 0.14),
		"recovery": Vector3(-0.20, 0.06, 0.02),
		"off_arm": Vector3(-0.34, 0.12, -0.16),
		"torso": Vector3(0.04, -0.12, 0.04),
		"head": Vector3(0.01, 0.08, 0.0),
		"weapon_roll": 0.02,
		"leg_swing": 0.22,
		"lunge": 0.36
	},
	"Greatsword":
	{
		"id": "greatsword",
		"style": "heavy_blade",
		"duration": 0.52,
		"windup_end": 0.42,
		"impact": 0.68,
		"reach": 1.32,
		"windup": Vector3(-1.42, 0.92, -0.34),
		"strike": Vector3(-1.92, -0.72, 0.54),
		"recovery": Vector3(-0.38, 0.16, 0.14),
		"off_arm": Vector3(-0.62, 0.42, 0.12),
		"torso": Vector3(0.18, -0.42, 0.16),
		"head": Vector3(0.04, 0.18, 0.0),
		"weapon_roll": -0.22,
		"leg_swing": 0.22,
		"lunge": 0.26
	},
	"Claymore":
	{
		"id": "claymore",
		"style": "heavy_blade",
		"duration": 0.55,
		"windup_end": 0.44,
		"impact": 0.70,
		"reach": 1.36,
		"windup": Vector3(-1.30, 1.02, -0.42),
		"strike": Vector3(-1.84, -0.82, 0.62),
		"recovery": Vector3(-0.42, 0.18, 0.10),
		"off_arm": Vector3(-0.68, 0.46, 0.08),
		"torso": Vector3(0.20, -0.44, 0.18),
		"head": Vector3(0.05, 0.20, 0.0),
		"weapon_roll": -0.26,
		"leg_swing": 0.24,
		"lunge": 0.28
	},
	"Dagger":
	{
		"id": "dagger",
		"style": "quick_blade",
		"duration": 0.24,
		"windup_end": 0.24,
		"impact": 0.54,
		"reach": 0.76,
		"windup": Vector3(-0.62, 0.30, -0.20),
		"strike": Vector3(-1.08, -0.22, 0.32),
		"recovery": Vector3(-0.16, 0.04, 0.04),
		"off_arm": Vector3(-0.12, 0.10, 0.08),
		"torso": Vector3(0.04, -0.14, 0.12),
		"head": Vector3(0.01, 0.06, 0.02),
		"weapon_roll": -0.10,
		"leg_swing": 0.12,
		"lunge": 0.18
	},
	"Parrying Dagger":
	{
		"id": "parrying_dagger",
		"style": "quick_blade",
		"duration": 0.27,
		"windup_end": 0.28,
		"impact": 0.58,
		"reach": 0.82,
		"windup": Vector3(-0.54, 0.38, -0.28),
		"strike": Vector3(-1.12, -0.18, 0.38),
		"recovery": Vector3(-0.14, 0.06, 0.10),
		"off_arm": Vector3(-0.52, 0.28, -0.12),
		"torso": Vector3(0.04, -0.16, 0.14),
		"head": Vector3(0.01, 0.08, 0.02),
		"weapon_roll": -0.08,
		"leg_swing": 0.13,
		"lunge": 0.18
	},
	"Battleaxe":
	{
		"id": "battleaxe",
		"style": "heavy_blade",
		"duration": 0.48,
		"windup_end": 0.40,
		"impact": 0.66,
		"reach": 1.18,
		"windup": Vector3(-1.36, 0.82, -0.38),
		"strike": Vector3(-1.88, -0.64, 0.46),
		"recovery": Vector3(-0.40, 0.14, 0.12),
		"off_arm": Vector3(-0.58, 0.38, 0.10),
		"torso": Vector3(0.16, -0.38, 0.14),
		"head": Vector3(0.04, 0.18, 0.0),
		"weapon_roll": -0.28,
		"leg_swing": 0.20,
		"lunge": 0.24
	},
	"Halberd":
	{
		"id": "halberd",
		"style": "polearm",
		"duration": 0.50,
		"windup_end": 0.38,
		"impact": 0.66,
		"reach": 1.62,
		"windup": Vector3(-1.02, 0.66, -0.30),
		"strike": Vector3(-1.66, -0.48, 0.54),
		"recovery": Vector3(-0.34, 0.12, 0.10),
		"off_arm": Vector3(-0.48, 0.34, 0.16),
		"torso": Vector3(0.14, -0.34, 0.14),
		"head": Vector3(0.03, 0.16, 0.0),
		"weapon_roll": -0.18,
		"leg_swing": 0.22,
		"lunge": 0.26
	},
	"Pike":
	{
		"id": "pike",
		"style": "thrust",
		"duration": 0.43,
		"windup_end": 0.42,
		"impact": 0.70,
		"reach": 1.78,
		"windup": Vector3(-0.48, 0.42, -0.16),
		"strike": Vector3(-1.26, -0.10, 0.18),
		"recovery": Vector3(-0.22, 0.08, 0.02),
		"off_arm": Vector3(-0.44, 0.24, 0.10),
		"torso": Vector3(0.06, -0.16, 0.04),
		"head": Vector3(0.01, 0.10, 0.0),
		"weapon_roll": 0.04,
		"leg_swing": 0.24,
		"lunge": 0.38
	},
	"Lance":
	{
		"id": "lance",
		"style": "thrust",
		"duration": 0.46,
		"windup_end": 0.46,
		"impact": 0.72,
		"reach": 1.86,
		"windup": Vector3(-0.56, 0.48, -0.18),
		"strike": Vector3(-1.40, -0.08, 0.20),
		"recovery": Vector3(-0.26, 0.10, 0.02),
		"off_arm": Vector3(-0.48, 0.26, 0.10),
		"torso": Vector3(0.08, -0.18, 0.04),
		"head": Vector3(0.02, 0.12, 0.0),
		"weapon_roll": 0.02,
		"leg_swing": 0.26,
		"lunge": 0.42
	},
	"Warhammer":
	{
		"id": "warhammer",
		"style": "heavy_blunt",
		"duration": 0.58,
		"windup_end": 0.46,
		"impact": 0.72,
		"reach": 1.22,
		"windup": Vector3(-1.48, 1.08, -0.40),
		"strike": Vector3(-1.96, -0.88, 0.48),
		"recovery": Vector3(-0.44, 0.18, 0.12),
		"off_arm": Vector3(-0.70, 0.48, 0.08),
		"torso": Vector3(0.22, -0.48, 0.14),
		"head": Vector3(0.05, 0.22, 0.0),
		"weapon_roll": -0.32,
		"leg_swing": 0.24,
		"lunge": 0.22
	},
	"Flanged Mace":
	{
		"id": "flanged_mace",
		"style": "heavy_blunt",
		"duration": 0.45,
		"windup_end": 0.40,
		"impact": 0.68,
		"reach": 1.08,
		"windup": Vector3(-1.20, 0.76, -0.32),
		"strike": Vector3(-1.72, -0.62, 0.42),
		"recovery": Vector3(-0.36, 0.12, 0.10),
		"off_arm": Vector3(-0.48, 0.32, 0.08),
		"torso": Vector3(0.14, -0.34, 0.12),
		"head": Vector3(0.03, 0.16, 0.0),
		"weapon_roll": -0.24,
		"leg_swing": 0.20,
		"lunge": 0.20
	},
	"Morningstar":
	{
		"id": "morningstar",
		"style": "chain_blunt",
		"duration": 0.49,
		"windup_end": 0.42,
		"impact": 0.70,
		"reach": 1.28,
		"windup": Vector3(-1.26, 0.88, -0.46),
		"strike": Vector3(-1.78, -0.72, 0.58),
		"recovery": Vector3(-0.40, 0.16, 0.14),
		"off_arm": Vector3(-0.44, 0.30, 0.12),
		"torso": Vector3(0.16, -0.38, 0.18),
		"head": Vector3(0.04, 0.18, 0.02),
		"weapon_roll": -0.38,
		"leg_swing": 0.22,
		"lunge": 0.24
	},
	"Quarterstaff":
	{
		"id": "quarterstaff",
		"style": "staff",
		"duration": 0.38,
		"windup_end": 0.34,
		"impact": 0.62,
		"reach": 1.42,
		"windup": Vector3(-0.88, 0.56, -0.34),
		"strike": Vector3(-1.46, -0.42, 0.62),
		"recovery": Vector3(-0.30, 0.10, 0.12),
		"off_arm": Vector3(-0.58, 0.34, 0.16),
		"torso": Vector3(0.10, -0.28, 0.18),
		"head": Vector3(0.02, 0.14, 0.02),
		"weapon_roll": -0.14,
		"leg_swing": 0.22,
		"lunge": 0.26
	},
	"Glaive":
	{
		"id": "glaive",
		"style": "polearm",
		"duration": 0.47,
		"windup_end": 0.36,
		"impact": 0.64,
		"reach": 1.68,
		"windup": Vector3(-1.12, 0.72, -0.36),
		"strike": Vector3(-1.72, -0.54, 0.60),
		"recovery": Vector3(-0.36, 0.14, 0.12),
		"off_arm": Vector3(-0.54, 0.36, 0.18),
		"torso": Vector3(0.14, -0.36, 0.16),
		"head": Vector3(0.03, 0.16, 0.02),
		"weapon_roll": -0.20,
		"leg_swing": 0.22,
		"lunge": 0.28
	},
	"Scythe":
	{
		"id": "scythe",
		"style": "reaping",
		"duration": 0.54,
		"windup_end": 0.40,
		"impact": 0.68,
		"reach": 1.70,
		"windup": Vector3(-1.30, 0.78, -0.48),
		"strike": Vector3(-1.82, -0.58, 0.72),
		"recovery": Vector3(-0.42, 0.16, 0.18),
		"off_arm": Vector3(-0.62, 0.40, 0.18),
		"torso": Vector3(0.18, -0.40, 0.22),
		"head": Vector3(0.04, 0.18, 0.03),
		"weapon_roll": -0.30,
		"leg_swing": 0.24,
		"lunge": 0.26
	},
	"Kukri":
	{
		"id": "kukri",
		"style": "quick_blade",
		"duration": 0.29,
		"windup_end": 0.26,
		"impact": 0.56,
		"reach": 0.88,
		"windup": Vector3(-0.68, 0.38, -0.24),
		"strike": Vector3(-1.22, -0.28, 0.42),
		"recovery": Vector3(-0.18, 0.06, 0.08),
		"off_arm": Vector3(-0.14, 0.12, 0.08),
		"torso": Vector3(0.05, -0.18, 0.14),
		"head": Vector3(0.01, 0.08, 0.02),
		"weapon_roll": -0.16,
		"leg_swing": 0.14,
		"lunge": 0.20
	},
	"Machete":
	{
		"id": "machete",
		"style": "blade",
		"duration": 0.32,
		"windup_end": 0.30,
		"impact": 0.58,
		"reach": 0.96,
		"windup": Vector3(-0.78, 0.48, -0.28),
		"strike": Vector3(-1.38, -0.46, 0.48),
		"recovery": Vector3(-0.20, 0.08, 0.10),
		"off_arm": Vector3(-0.18, 0.16, 0.10),
		"torso": Vector3(0.06, -0.20, 0.14),
		"head": Vector3(0.02, 0.10, 0.02),
		"weapon_roll": -0.14,
		"leg_swing": 0.16,
		"lunge": 0.20
	},
	"Nguni Assegai Spear":
	{
		"id": "assegai",
		"style": "thrust",
		"duration": 0.39,
		"windup_end": 0.36,
		"impact": 0.64,
		"reach": 1.62,
		"windup": Vector3(-0.52, 0.46, -0.22),
		"strike": Vector3(-1.30, -0.12, 0.24),
		"recovery": Vector3(-0.24, 0.08, 0.04),
		"off_arm": Vector3(-0.46, 0.28, 0.12),
		"torso": Vector3(0.07, -0.18, 0.06),
		"head": Vector3(0.02, 0.10, 0.0),
		"weapon_roll": 0.06,
		"leg_swing": 0.24,
		"lunge": 0.34
	},
	"Yoruba Ida Sword":
	{
		"id": "ida",
		"style": "blade",
		"duration": 0.35,
		"windup_end": 0.31,
		"impact": 0.59,
		"reach": 1.10,
		"windup": Vector3(-0.86, 0.68, -0.32),
		"strike": Vector3(-1.52, -0.56, 0.58),
		"recovery": Vector3(-0.22, 0.10, 0.12),
		"off_arm": Vector3(-0.26, 0.20, 0.12),
		"torso": Vector3(0.08, -0.26, 0.18),
		"head": Vector3(0.02, 0.12, 0.02),
		"weapon_roll": -0.12,
		"leg_swing": 0.18,
		"lunge": 0.22
	},
	"Segmented Whip-Sword":
	{
		"id": "whip_sword",
		"style": "whip",
		"duration": 0.44,
		"windup_end": 0.34,
		"impact": 0.64,
		"reach": 1.52,
		"windup": Vector3(-0.82, 0.88, -0.52),
		"strike": Vector3(-1.54, -0.40, 0.82),
		"recovery": Vector3(-0.28, 0.14, 0.22),
		"off_arm": Vector3(-0.28, 0.24, 0.18),
		"torso": Vector3(0.10, -0.30, 0.26),
		"head": Vector3(0.03, 0.16, 0.04),
		"weapon_roll": -0.48,
		"leg_swing": 0.20,
		"lunge": 0.22
	},
	"Twin Hook-Swords":
	{
		"id": "hook_swords",
		"style": "dual",
		"duration": 0.38,
		"windup_end": 0.30,
		"impact": 0.60,
		"reach": 1.08,
		"windup": Vector3(-0.74, 0.72, -0.38),
		"strike": Vector3(-1.44, -0.48, 0.64),
		"recovery": Vector3(-0.24, 0.12, 0.16),
		"off_arm": Vector3(-0.72, 0.66, -0.28),
		"torso": Vector3(0.08, -0.28, 0.22),
		"head": Vector3(0.02, 0.14, 0.03),
		"weapon_roll": -0.22,
		"leg_swing": 0.20,
		"lunge": 0.24
	},
	"Meteor Hammer":
	{
		"id": "meteor_hammer",
		"style": "chain_blunt",
		"duration": 0.62,
		"windup_end": 0.48,
		"impact": 0.74,
		"reach": 1.62,
		"windup": Vector3(-1.36, 1.04, -0.58),
		"strike": Vector3(-1.86, -0.78, 0.76),
		"recovery": Vector3(-0.46, 0.20, 0.20),
		"off_arm": Vector3(-0.52, 0.36, 0.16),
		"torso": Vector3(0.20, -0.46, 0.28),
		"head": Vector3(0.05, 0.20, 0.04),
		"weapon_roll": -0.58,
		"leg_swing": 0.26,
		"lunge": 0.26
	},
	"Flintlock Pistol":
	{
		"id": "flintlock",
		"style": "pistol",
		"duration": 0.30,
		"windup_end": 0.20,
		"impact": 0.48,
		"reach": 0.0,
		"windup": Vector3(-0.38, 0.18, -0.10),
		"strike": Vector3(-0.62, -0.12, 0.10),
		"recovery": Vector3(-0.12, 0.04, 0.02),
		"off_arm": Vector3(-0.18, 0.12, -0.06),
		"torso": Vector3(0.03, -0.08, 0.04),
		"head": Vector3(0.01, 0.04, 0.0),
		"weapon_roll": -0.12,
		"leg_swing": 0.06,
		"lunge": 0.04
	},
	"Six-Chamber Revolver":
	{
		"id": "revolver",
		"style": "pistol",
		"duration": 0.28,
		"windup_end": 0.18,
		"impact": 0.46,
		"reach": 0.0,
		"windup": Vector3(-0.34, 0.16, -0.08),
		"strike": Vector3(-0.58, -0.10, 0.08),
		"recovery": Vector3(-0.10, 0.03, 0.02),
		"off_arm": Vector3(-0.20, 0.14, -0.08),
		"torso": Vector3(0.03, -0.07, 0.03),
		"head": Vector3(0.01, 0.04, 0.0),
		"weapon_roll": -0.10,
		"leg_swing": 0.05,
		"lunge": 0.04
	},
	"Silver-Lined Revolver":
	{
		"id": "silver_revolver",
		"style": "pistol",
		"duration": 0.29,
		"windup_end": 0.20,
		"impact": 0.47,
		"reach": 0.0,
		"windup": Vector3(-0.36, 0.18, -0.10),
		"strike": Vector3(-0.60, -0.12, 0.10),
		"recovery": Vector3(-0.11, 0.04, 0.02),
		"off_arm": Vector3(-0.22, 0.14, -0.08),
		"torso": Vector3(0.03, -0.08, 0.04),
		"head": Vector3(0.01, 0.04, 0.0),
		"weapon_roll": -0.12,
		"leg_swing": 0.06,
		"lunge": 0.05
	},
	"Coach Shotgun":
	{
		"id": "coach_shotgun",
		"style": "long_firearm",
		"duration": 0.42,
		"windup_end": 0.26,
		"impact": 0.52,
		"reach": 0.0,
		"windup": Vector3(-0.58, 0.24, -0.14),
		"strike": Vector3(-0.92, -0.18, 0.16),
		"recovery": Vector3(-0.18, 0.06, 0.04),
		"off_arm": Vector3(-0.46, 0.24, -0.10),
		"torso": Vector3(0.06, -0.14, 0.06),
		"head": Vector3(0.02, 0.08, 0.0),
		"weapon_roll": -0.16,
		"leg_swing": 0.08,
		"lunge": 0.08
	},
	"Lever Carbine":
	{
		"id": "lever_carbine",
		"style": "long_firearm",
		"duration": 0.34,
		"windup_end": 0.22,
		"impact": 0.50,
		"reach": 0.0,
		"windup": Vector3(-0.48, 0.20, -0.12),
		"strike": Vector3(-0.78, -0.14, 0.12),
		"recovery": Vector3(-0.14, 0.05, 0.03),
		"off_arm": Vector3(-0.40, 0.22, -0.08),
		"torso": Vector3(0.04, -0.11, 0.05),
		"head": Vector3(0.01, 0.06, 0.0),
		"weapon_roll": -0.12,
		"leg_swing": 0.07,
		"lunge": 0.06
	},
	"Bolt-Action Rifle":
	{
		"id": "bolt_rifle",
		"style": "long_firearm",
		"duration": 0.46,
		"windup_end": 0.26,
		"impact": 0.54,
		"reach": 0.0,
		"windup": Vector3(-0.52, 0.22, -0.14),
		"strike": Vector3(-0.84, -0.16, 0.14),
		"recovery": Vector3(-0.16, 0.06, 0.04),
		"off_arm": Vector3(-0.44, 0.24, -0.10),
		"torso": Vector3(0.05, -0.12, 0.06),
		"head": Vector3(0.02, 0.07, 0.0),
		"weapon_roll": -0.14,
		"leg_swing": 0.08,
		"lunge": 0.07
	},
	"Spirit-Scope Marksman":
	{
		"id": "spirit_marksman",
		"style": "long_firearm",
		"duration": 0.50,
		"windup_end": 0.30,
		"impact": 0.56,
		"reach": 0.0,
		"windup": Vector3(-0.46, 0.18, -0.10),
		"strike": Vector3(-0.76, -0.12, 0.10),
		"recovery": Vector3(-0.14, 0.04, 0.03),
		"off_arm": Vector3(-0.40, 0.20, -0.08),
		"torso": Vector3(0.04, -0.10, 0.04),
		"head": Vector3(0.01, 0.06, 0.0),
		"weapon_roll": -0.10,
		"leg_swing": 0.06,
		"lunge": 0.05
	},
	"Clockwork SMG":
	{
		"id": "clockwork_smg",
		"style": "pistol",
		"duration": 0.20,
		"windup_end": 0.16,
		"impact": 0.42,
		"reach": 0.0,
		"windup": Vector3(-0.30, 0.14, -0.08),
		"strike": Vector3(-0.52, -0.10, 0.08),
		"recovery": Vector3(-0.08, 0.03, 0.02),
		"off_arm": Vector3(-0.28, 0.16, -0.08),
		"torso": Vector3(0.03, -0.06, 0.03),
		"head": Vector3(0.01, 0.03, 0.0),
		"weapon_roll": -0.08,
		"leg_swing": 0.04,
		"lunge": 0.03
	},
	"Gatling Crank Gun":
	{
		"id": "gatling",
		"style": "heavy_firearm",
		"duration": 0.55,
		"windup_end": 0.34,
		"impact": 0.58,
		"reach": 0.0,
		"windup": Vector3(-0.72, 0.32, -0.18),
		"strike": Vector3(-1.06, -0.22, 0.18),
		"recovery": Vector3(-0.22, 0.08, 0.05),
		"off_arm": Vector3(-0.62, 0.34, -0.12),
		"torso": Vector3(0.08, -0.18, 0.08),
		"head": Vector3(0.02, 0.10, 0.0),
		"weapon_roll": -0.18,
		"leg_swing": 0.10,
		"lunge": 0.08
	},
	"Steam Blunderbuss":
	{
		"id": "blunderbuss",
		"style": "heavy_firearm",
		"duration": 0.48,
		"windup_end": 0.28,
		"impact": 0.54,
		"reach": 0.0,
		"windup": Vector3(-0.66, 0.28, -0.16),
		"strike": Vector3(-1.02, -0.20, 0.16),
		"recovery": Vector3(-0.20, 0.07, 0.04),
		"off_arm": Vector3(-0.54, 0.30, -0.12),
		"torso": Vector3(0.07, -0.16, 0.07),
		"head": Vector3(0.02, 0.09, 0.0),
		"weapon_roll": -0.16,
		"leg_swing": 0.09,
		"lunge": 0.07
	},
	"Shortbow":
	{
		"id": "shortbow",
		"style": "bow",
		"duration": 0.36,
		"windup_end": 0.44,
		"impact": 0.68,
		"reach": 0.0,
		"windup": Vector3(-0.52, 0.28, -0.18),
		"strike": Vector3(-0.76, -0.12, 0.18),
		"recovery": Vector3(-0.14, 0.04, 0.04),
		"off_arm": Vector3(-0.58, 0.32, -0.18),
		"torso": Vector3(0.04, -0.12, 0.08),
		"head": Vector3(0.02, 0.06, 0.0),
		"weapon_roll": -0.14,
		"leg_swing": 0.08,
		"lunge": 0.06
	},
	"Longbow":
	{
		"id": "longbow",
		"style": "bow",
		"duration": 0.48,
		"windup_end": 0.48,
		"impact": 0.72,
		"reach": 0.0,
		"windup": Vector3(-0.58, 0.30, -0.20),
		"strike": Vector3(-0.82, -0.14, 0.20),
		"recovery": Vector3(-0.16, 0.05, 0.05),
		"off_arm": Vector3(-0.66, 0.36, -0.22),
		"torso": Vector3(0.05, -0.14, 0.10),
		"head": Vector3(0.02, 0.08, 0.0),
		"weapon_roll": -0.16,
		"leg_swing": 0.09,
		"lunge": 0.07
	},
	"Hand Crossbow":
	{
		"id": "hand_crossbow",
		"style": "crossbow",
		"duration": 0.30,
		"windup_end": 0.24,
		"impact": 0.52,
		"reach": 0.0,
		"windup": Vector3(-0.42, 0.18, -0.10),
		"strike": Vector3(-0.68, -0.12, 0.12),
		"recovery": Vector3(-0.12, 0.04, 0.03),
		"off_arm": Vector3(-0.28, 0.18, -0.10),
		"torso": Vector3(0.04, -0.09, 0.05),
		"head": Vector3(0.01, 0.05, 0.0),
		"weapon_roll": -0.10,
		"leg_swing": 0.06,
		"lunge": 0.05
	},
	"Siege Arbalest":
	{
		"id": "arbalest",
		"style": "crossbow",
		"duration": 0.54,
		"windup_end": 0.34,
		"impact": 0.58,
		"reach": 0.0,
		"windup": Vector3(-0.56, 0.24, -0.14),
		"strike": Vector3(-0.88, -0.16, 0.14),
		"recovery": Vector3(-0.17, 0.06, 0.04),
		"off_arm": Vector3(-0.48, 0.28, -0.14),
		"torso": Vector3(0.06, -0.14, 0.07),
		"head": Vector3(0.02, 0.08, 0.0),
		"weapon_roll": -0.14,
		"leg_swing": 0.08,
		"lunge": 0.07
	},
	"Grappling Crossbow":
	{
		"id": "grappling_crossbow",
		"style": "crossbow",
		"duration": 0.42,
		"windup_end": 0.30,
		"impact": 0.56,
		"reach": 0.0,
		"windup": Vector3(-0.48, 0.22, -0.12),
		"strike": Vector3(-0.76, -0.14, 0.14),
		"recovery": Vector3(-0.14, 0.05, 0.04),
		"off_arm": Vector3(-0.42, 0.24, -0.12),
		"torso": Vector3(0.05, -0.12, 0.06),
		"head": Vector3(0.01, 0.07, 0.0),
		"weapon_roll": -0.12,
		"leg_swing": 0.07,
		"lunge": 0.06
	},
	"Spirit Wand":
	{
		"id": "spirit_wand",
		"style": "arcane",
		"duration": 0.34,
		"windup_end": 0.38,
		"impact": 0.64,
		"reach": 0.0,
		"windup": Vector3(-0.48, 0.36, -0.18),
		"strike": Vector3(-0.82, -0.28, 0.24),
		"recovery": Vector3(-0.16, 0.08, 0.06),
		"off_arm": Vector3(-0.22, 0.18, -0.10),
		"torso": Vector3(0.04, -0.10, 0.08),
		"head": Vector3(0.02, 0.07, 0.02),
		"weapon_roll": -0.18,
		"leg_swing": 0.08,
		"lunge": 0.08
	},
	"Runic Staff":
	{
		"id": "runic_staff",
		"style": "arcane_staff",
		"duration": 0.46,
		"windup_end": 0.40,
		"impact": 0.66,
		"reach": 1.24,
		"windup": Vector3(-0.78, 0.58, -0.28),
		"strike": Vector3(-1.34, -0.42, 0.48),
		"recovery": Vector3(-0.28, 0.12, 0.10),
		"off_arm": Vector3(-0.48, 0.30, 0.10),
		"torso": Vector3(0.10, -0.24, 0.14),
		"head": Vector3(0.03, 0.12, 0.02),
		"weapon_roll": -0.20,
		"leg_swing": 0.18,
		"lunge": 0.18
	},
	"Crystal Focus Orb":
	{
		"id": "focus_orb",
		"style": "arcane",
		"duration": 0.40,
		"windup_end": 0.42,
		"impact": 0.68,
		"reach": 0.0,
		"windup": Vector3(-0.42, 0.42, -0.22),
		"strike": Vector3(-0.74, -0.32, 0.28),
		"recovery": Vector3(-0.14, 0.10, 0.08),
		"off_arm": Vector3(-0.26, 0.22, -0.14),
		"torso": Vector3(0.05, -0.12, 0.10),
		"head": Vector3(0.02, 0.08, 0.03),
		"weapon_roll": -0.22,
		"leg_swing": 0.08,
		"lunge": 0.06
	},
	"Sun-Emblem Scepter":
	{
		"id": "sun_scepter",
		"style": "arcane_staff",
		"duration": 0.43,
		"windup_end": 0.36,
		"impact": 0.62,
		"reach": 1.06,
		"windup": Vector3(-0.66, 0.52, -0.24),
		"strike": Vector3(-1.22, -0.36, 0.42),
		"recovery": Vector3(-0.24, 0.10, 0.08),
		"off_arm": Vector3(-0.42, 0.28, 0.08),
		"torso": Vector3(0.08, -0.20, 0.12),
		"head": Vector3(0.02, 0.11, 0.02),
		"weapon_roll": -0.16,
		"leg_swing": 0.16,
		"lunge": 0.16
	},
	"Dragonsteel Astral Blade":
	{
		"id": "astral_blade",
		"style": "arcane_blade",
		"duration": 0.50,
		"windup_end": 0.38,
		"impact": 0.64,
		"reach": 1.42,
		"windup": Vector3(-1.16, 0.88, -0.42),
		"strike": Vector3(-1.76, -0.68, 0.68),
		"recovery": Vector3(-0.34, 0.16, 0.16),
		"off_arm": Vector3(-0.56, 0.38, 0.12),
		"torso": Vector3(0.16, -0.38, 0.20),
		"head": Vector3(0.04, 0.18, 0.03),
		"weapon_roll": -0.24,
		"leg_swing": 0.22,
		"lunge": 0.28
	},
	"Iron Knuckle Gauntlets":
	{
		"id": "iron_knuckles",
		"style": "brawler",
		"duration": 0.30,
		"windup_end": 0.30,
		"impact": 0.58,
		"reach": 0.72,
		"windup": Vector3(-0.58, 0.18, -0.12),
		"strike": Vector3(-1.18, -0.12, 0.20),
		"recovery": Vector3(-0.18, 0.04, 0.04),
		"off_arm": Vector3(-0.54, 0.22, -0.12),
		"torso": Vector3(0.06, -0.16, 0.12),
		"head": Vector3(0.01, 0.08, 0.02),
		"weapon_roll": -0.08,
		"leg_swing": 0.16,
		"lunge": 0.20
	},
	"Brass Steam-Fist Gauntlets":
	{
		"id": "steam_fists",
		"style": "brawler",
		"duration": 0.36,
		"windup_end": 0.34,
		"impact": 0.62,
		"reach": 0.78,
		"windup": Vector3(-0.68, 0.22, -0.16),
		"strike": Vector3(-1.30, -0.16, 0.24),
		"recovery": Vector3(-0.20, 0.06, 0.06),
		"off_arm": Vector3(-0.62, 0.26, -0.14),
		"torso": Vector3(0.08, -0.18, 0.14),
		"head": Vector3(0.02, 0.09, 0.02),
		"weapon_roll": -0.10,
		"leg_swing": 0.18,
		"lunge": 0.22
	},
	"Dragonscale Cestus Gauntlets":
	{
		"id": "dragon_cestus",
		"style": "brawler",
		"duration": 0.39,
		"windup_end": 0.36,
		"impact": 0.64,
		"reach": 0.82,
		"windup": Vector3(-0.72, 0.26, -0.18),
		"strike": Vector3(-1.36, -0.18, 0.26),
		"recovery": Vector3(-0.22, 0.06, 0.06),
		"off_arm": Vector3(-0.66, 0.28, -0.16),
		"torso": Vector3(0.09, -0.20, 0.16),
		"head": Vector3(0.02, 0.10, 0.02),
		"weapon_roll": -0.12,
		"leg_swing": 0.19,
		"lunge": 0.24
	},
	"Obsidian Oni-Brawler Gauntlets":
	{
		"id": "oni_gauntlets",
		"style": "brawler",
		"duration": 0.44,
		"windup_end": 0.40,
		"impact": 0.68,
		"reach": 0.86,
		"windup": Vector3(-0.80, 0.30, -0.20),
		"strike": Vector3(-1.46, -0.22, 0.28),
		"recovery": Vector3(-0.24, 0.08, 0.08),
		"off_arm": Vector3(-0.72, 0.32, -0.18),
		"torso": Vector3(0.11, -0.24, 0.18),
		"head": Vector3(0.03, 0.12, 0.02),
		"weapon_roll": -0.14,
		"leg_swing": 0.20,
		"lunge": 0.26
	},
	"Steel Tiger Claws":
	{
		"id": "tiger_claws",
		"style": "claw",
		"duration": 0.28,
		"windup_end": 0.26,
		"impact": 0.56,
		"reach": 0.82,
		"windup": Vector3(-0.62, 0.24, -0.24),
		"strike": Vector3(-1.16, -0.18, 0.34),
		"recovery": Vector3(-0.16, 0.05, 0.08),
		"off_arm": Vector3(-0.58, 0.26, -0.20),
		"torso": Vector3(0.06, -0.16, 0.18),
		"head": Vector3(0.01, 0.08, 0.03),
		"weapon_roll": -0.12,
		"leg_swing": 0.16,
		"lunge": 0.22
	},
	"Raptor-Talon Fighting Claws":
	{
		"id": "raptor_claws",
		"style": "claw",
		"duration": 0.32,
		"windup_end": 0.28,
		"impact": 0.58,
		"reach": 0.88,
		"windup": Vector3(-0.68, 0.28, -0.28),
		"strike": Vector3(-1.24, -0.20, 0.38),
		"recovery": Vector3(-0.18, 0.06, 0.09),
		"off_arm": Vector3(-0.64, 0.28, -0.24),
		"torso": Vector3(0.07, -0.18, 0.20),
		"head": Vector3(0.02, 0.09, 0.03),
		"weapon_roll": -0.14,
		"leg_swing": 0.18,
		"lunge": 0.24
	},
	"Mermen Coral-Fang Claws":
	{
		"id": "coral_claws",
		"style": "claw",
		"duration": 0.35,
		"windup_end": 0.30,
		"impact": 0.60,
		"reach": 0.92,
		"windup": Vector3(-0.72, 0.30, -0.30),
		"strike": Vector3(-1.30, -0.22, 0.40),
		"recovery": Vector3(-0.19, 0.06, 0.10),
		"off_arm": Vector3(-0.68, 0.30, -0.26),
		"torso": Vector3(0.08, -0.20, 0.22),
		"head": Vector3(0.02, 0.10, 0.04),
		"weapon_roll": -0.16,
		"leg_swing": 0.18,
		"lunge": 0.26
	},
	"Astral Shadow-Reaper Claws":
	{
		"id": "shadow_reaper_claws",
		"style": "claw",
		"duration": 0.38,
		"windup_end": 0.32,
		"impact": 0.62,
		"reach": 0.96,
		"windup": Vector3(-0.76, 0.34, -0.34),
		"strike": Vector3(-1.38, -0.24, 0.44),
		"recovery": Vector3(-0.20, 0.07, 0.11),
		"off_arm": Vector3(-0.72, 0.34, -0.28),
		"torso": Vector3(0.09, -0.22, 0.24),
		"head": Vector3(0.02, 0.11, 0.04),
		"weapon_roll": -0.18,
		"leg_swing": 0.20,
		"lunge": 0.28
	}
}


static func get_profile(weapon_name: String, weapon_type: String = "melee") -> Dictionary:
	var profile: Dictionary = PROFILES.get(weapon_name, {})
	if profile.is_empty():
		return {
			"id": weapon_type + "_fallback",
			"style": weapon_type,
			"duration": 0.36,
			"windup_end": 0.34,
			"impact": 0.62,
			"reach": 1.0,
			"windup": Vector3(-0.9, 0.55, -0.20),
			"strike": Vector3(-1.5, -0.45, 0.40),
			"recovery": Vector3(-0.24, 0.08, 0.08),
			"off_arm": Vector3(-0.22, 0.18, 0.08),
			"torso": Vector3(0.08, -0.24, 0.12),
			"head": Vector3(0.02, 0.10, 0.0),
			"weapon_roll": -0.12,
			"leg_swing": 0.16,
			"lunge": 0.20
		}
	return profile


static func sample_pose(profile: Dictionary, phase: float, combo_step: int) -> Dictionary:
	var p := clampf(phase, 0.0, 1.0)
	var windup_end := clampf(float(profile.get("windup_end", 0.34)), 0.05, 0.75)
	var impact := clampf(float(profile.get("impact", 0.62)), windup_end + 0.05, 0.92)
	var right_pose := Vector3.ZERO
	var left_pose := Vector3.ZERO
	var torso_pose := Vector3.ZERO
	var head_pose := Vector3.ZERO
	var root_lunge := 0.0
	var leg_swing := 0.0

	if p < windup_end:
		var t := _smooth_step(p / windup_end)
		right_pose = (profile["windup"] as Vector3) * t
		left_pose = (profile["off_arm"] as Vector3) * t * 0.45
		torso_pose = (profile["torso"] as Vector3) * t * 0.35
		head_pose = (profile["head"] as Vector3) * t * 0.35
	elif p < impact:
		var t := _smooth_step((p - windup_end) / maxf(impact - windup_end, 0.001))
		right_pose = (profile["windup"] as Vector3).lerp(profile["strike"] as Vector3, t)
		left_pose = (profile["off_arm"] as Vector3) * (0.45 + t * 0.55)
		torso_pose = (profile["torso"] as Vector3) * (0.35 + t * 0.65)
		head_pose = (profile["head"] as Vector3) * (0.35 + t * 0.65)
		root_lunge = float(profile.get("lunge", 0.0)) * sin(t * PI)
	else:
		var t := _smooth_step((p - impact) / maxf(1.0 - impact, 0.001))
		right_pose = (profile["strike"] as Vector3).lerp(profile["recovery"] as Vector3, t)
		left_pose = (profile["off_arm"] as Vector3) * (1.0 - t * 0.65)
		torso_pose = (profile["torso"] as Vector3) * (1.0 - t)
		head_pose = (profile["head"] as Vector3) * (1.0 - t)

	var combo_sign := 1.0 if combo_step != 2 else -1.0
	var combo_lift := 0.08 * float(combo_step - 1)
	right_pose.y += combo_lift
	right_pose.z *= combo_sign
	left_pose.z *= combo_sign
	torso_pose.y *= combo_sign
	head_pose.y *= combo_sign
	leg_swing = float(profile.get("leg_swing", 0.0)) * sin(p * PI) * combo_sign

	return {
		"right_shoulder": right_pose,
		"left_shoulder": left_pose,
		"torso": torso_pose,
		"head": head_pose,
		"weapon_roll": float(profile.get("weapon_roll", 0.0)) * sin(p * PI),
		"root_lunge": root_lunge,
		"leg_swing": leg_swing,
		"reach": float(profile.get("reach", 1.0))
	}


static func get_weapon_dimensions(weapon_name: String, weapon_type: String) -> Vector3:
	var profile_id := String(get_profile(weapon_name, weapon_type).get("id", weapon_type))
	match profile_id:
		"dagger", "parrying_dagger", "kukri", "flintlock", "revolver", "silver_revolver", "hand_crossbow":
			return Vector3(0.09, 0.10, 0.48)
		"shortsword", "saber", "machete", "ida", "tiger_claws", "raptor_claws", "coral_claws", "shadow_reaper_claws":
			return Vector3(0.11, 0.12, 0.82)
		"katana", "rapier", "longsword", "whip_sword", "hook_swords", "astral_blade":
			return Vector3(0.10, 0.11, 1.08)
		"greatsword", "claymore", "battleaxe", "warhammer", "flanged_mace", "morningstar", "meteor_hammer":
			return Vector3(0.18, 0.19, 1.28)
		"halberd", "glaive", "scythe", "pike", "lance", "assegai", "quarterstaff", "runic_staff":
			return Vector3(0.10, 0.11, 1.72)
		"coach_shotgun", "lever_carbine", "bolt_rifle", "spirit_marksman", "blunderbuss":
			return Vector3(0.12, 0.14, 1.18)
		"clockwork_smg", "gatling":
			return Vector3(0.18, 0.18, 0.88)
		"shortbow", "longbow":
			return Vector3(0.10, 0.18, 1.12)
		"arbalest", "grappling_crossbow":
			return Vector3(0.13, 0.16, 1.02)
		"spirit_wand", "focus_orb", "sun_scepter":
			return Vector3(0.10, 0.11, 0.76)
		"iron_knuckles", "steam_fists", "dragon_cestus", "oni_gauntlets":
			return Vector3(0.22, 0.16, 0.28)
	return Vector3(0.11, 0.13, 1.05)


static func _smooth_step(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
