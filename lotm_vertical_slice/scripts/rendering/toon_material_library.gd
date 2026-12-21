class_name ToonMaterialLibrary
extends RefCounted

## Unified Anime / Stylized Toon Rendering Library for Legends of the Taros.
## Unifies procedural meshes, Studio GLBs, and third-party GLBs (Quaternius/Kenney/Poly Haven)
## into one cohesive cel-shaded anime art style with colored shadows, Fresnel rim lighting,
## anisotropic hair highlights, smoothed anime face shading, and distance-compensated
## inverted-hull outlines. Compatible with Forward+ and GL Compatibility (opengl3),
## scales down cleanly on the 8 GB / Low Power profile, and is headless-safe.
##
## Quick Usage:
##   ToonMaterialLibrary.apply_to(node, "character")   # auto-detects skin/face/hair/eye/cloth/metal
##   ToonMaterialLibrary.apply_to(node, "creature")    # organic cel ramp + silhouette rim + outline
##   ToonMaterialLibrary.apply_to(node, "building")    # stylized architecture + detail smoothing
##   ToonMaterialLibrary.apply_to(node, "metal", {"tint": Color.GOLD, "tint_strength": 0.4})
##   ToonMaterialLibrary.apply_weapon_toon(weapon_node, rarity_enum)
##   ToonMaterialLibrary.apply_environment_preset(world_env.environment, "balanced")

const TOON_SHADER := preload("res://assets/shaders/anime_toon.gdshader")
const TOON_CUTOUT_SHADER := preload("res://assets/shaders/anime_toon_cutout.gdshader")
const OUTLINE_SHADER := preload("res://assets/shaders/anime_toon_outline.gdshader")
const PORTAL_SHADER := preload("res://assets/shaders/anime_portal.gdshader")

const ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0) # #12141A

const PRESETS := {
	"skin": {
		"shadow_threshold": 0.04,
		"midtone_threshold": 0.46,
		"shadow_softness": 0.09,
		"shadow_tint": Color(0.84, 0.54, 0.50),
		"midtone_tint": Color(0.95, 0.85, 0.80),
		"shadow_brightness": 0.14,
		"midtone_brightness": 0.32,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.65,
		"terminator_color": Color(0.96, 0.42, 0.30),
		"rim_strength": 0.20,
		"rim_threshold": 0.68,
		"rim_softness": 0.14,
		"rim_color": Color(1.0, 0.90, 0.84),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.35,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.65,
		"normal_strength": 0.10,
		"roughness": 0.68,
		"metallic": 0.0,
		"specular_amount": 0.10,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0046,
		"outline_color": Color(0.24, 0.13, 0.11),
		"corner_smooth_bias": 0.0,
	},
	"face": {
		"shadow_threshold": 0.02,
		"midtone_threshold": 0.48,
		"shadow_softness": 0.14,
		"shadow_tint": Color(0.86, 0.56, 0.52),
		"midtone_tint": Color(0.96, 0.87, 0.82),
		"shadow_brightness": 0.15,
		"midtone_brightness": 0.34,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.72,
		"terminator_color": Color(0.98, 0.44, 0.32),
		"rim_strength": 0.16,
		"rim_threshold": 0.70,
		"rim_softness": 0.16,
		"rim_color": Color(1.0, 0.92, 0.86),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.76,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.72,
		"normal_strength": 0.08,
		"roughness": 0.70,
		"metallic": 0.0,
		"specular_amount": 0.08,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0044,
		"outline_color": Color(0.25, 0.14, 0.12),
		"corner_smooth_bias": 0.0,
	},
	"hair": {
		"shadow_threshold": 0.08,
		"midtone_threshold": 0.45,
		"shadow_softness": 0.045,
		"shadow_tint": Color(0.54, 0.50, 0.76),
		"midtone_tint": Color(0.84, 0.84, 0.94),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.28,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.10,
		"terminator_color": Color(0.92, 0.62, 0.72),
		"rim_strength": 0.36,
		"rim_threshold": 0.64,
		"rim_softness": 0.10,
		"rim_color": Color(0.96, 0.96, 1.0),
		"hair_specular_strength": 0.62,
		"hair_specular_width": 0.14,
		"hair_specular_color": Color(1.0, 0.97, 0.94),
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.45,
		"normal_strength": 0.16,
		"roughness": 0.38,
		"metallic": 0.0,
		"specular_amount": 0.35,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0050,
		"outline_color": Color(0.11, 0.09, 0.15),
		"corner_smooth_bias": 0.0,
	},
	"eye": {
		"shadow_threshold": -0.15,
		"midtone_threshold": 0.32,
		"shadow_softness": 0.18,
		"shadow_tint": Color(0.80, 0.82, 0.90),
		"midtone_tint": Color(0.92, 0.94, 0.98),
		"shadow_brightness": 0.24,
		"midtone_brightness": 0.36,
		"lit_brightness": 0.46,
		"terminator_warmth": 0.0,
		"rim_strength": 0.0,
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.50,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.0,
		"normal_strength": 0.0,
		"roughness": 0.32,
		"metallic": 0.0,
		"specular_amount": 0.20,
		"unshaded_boost": 0.08,
		"outline": false,
		"outline_width": 0.0,
		"outline_color": Color(0.10, 0.10, 0.14),
		"corner_smooth_bias": 0.0,
	},
	"cloth": {
		"shadow_threshold": 0.06,
		"midtone_threshold": 0.42,
		"shadow_softness": 0.05,
		"shadow_tint": Color(0.48, 0.54, 0.78),
		"midtone_tint": Color(0.82, 0.85, 0.94),
		"shadow_brightness": 0.09,
		"midtone_brightness": 0.28,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.05,
		"rim_strength": 0.26,
		"rim_threshold": 0.64,
		"rim_softness": 0.14,
		"rim_color": Color(0.94, 0.96, 1.0),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.38,
		"normal_strength": 0.22,
		"roughness": 0.82,
		"metallic": 0.0,
		"specular_amount": 0.08,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0058,
		"outline_color": Color(0.10, 0.09, 0.14),
		"corner_smooth_bias": 0.05,
	},
	"leather": {
		"shadow_threshold": 0.05,
		"midtone_threshold": 0.40,
		"shadow_softness": 0.06,
		"shadow_tint": Color(0.56, 0.46, 0.54),
		"midtone_tint": Color(0.86, 0.82, 0.84),
		"shadow_brightness": 0.09,
		"midtone_brightness": 0.28,
		"lit_brightness": 0.47,
		"terminator_warmth": 0.10,
		"rim_strength": 0.30,
		"rim_threshold": 0.64,
		"rim_softness": 0.12,
		"rim_color": Color(0.98, 0.92, 0.86),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.34,
		"normal_strength": 0.28,
		"roughness": 0.42,
		"metallic": 0.02,
		"specular_amount": 0.30,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0056,
		"outline_color": Color(0.13, 0.09, 0.09),
		"corner_smooth_bias": 0.05,
	},
	"metal": {
		"shadow_threshold": 0.04,
		"midtone_threshold": 0.36,
		"shadow_softness": 0.035,
		"shadow_tint": Color(0.38, 0.45, 0.68),
		"midtone_tint": Color(0.74, 0.80, 0.94),
		"shadow_brightness": 0.08,
		"midtone_brightness": 0.26,
		"lit_brightness": 0.44,
		"terminator_warmth": 0.0,
		"rim_strength": 0.44,
		"rim_threshold": 0.60,
		"rim_softness": 0.10,
		"rim_color": Color(0.95, 0.97, 1.0),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.78,
		"specular_cel_size": 0.18,
		"sky_reflect_tint": Color(0.74, 0.86, 1.0),
		"ground_reflect_tint": Color(0.24, 0.26, 0.34),
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.30,
		"normal_strength": 0.20,
		"roughness": 0.28,
		"metallic": 0.74,
		"specular_amount": 0.58,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0060,
		"outline_color": Color(0.09, 0.10, 0.14),
		"corner_smooth_bias": 0.12,
	},
	"creature": {
		"shadow_threshold": 0.05,
		"midtone_threshold": 0.40,
		"shadow_softness": 0.055,
		"shadow_tint": Color(0.46, 0.52, 0.76),
		"midtone_tint": Color(0.82, 0.86, 0.94),
		"shadow_brightness": 0.09,
		"midtone_brightness": 0.28,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.18,
		"terminator_color": Color(0.94, 0.48, 0.32),
		"rim_strength": 0.36,
		"rim_threshold": 0.62,
		"rim_softness": 0.12,
		"rim_color": Color(0.96, 0.97, 1.0),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.36,
		"normal_strength": 0.28,
		"roughness": 0.68,
		"metallic": 0.0,
		"specular_amount": 0.12,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0072,
		"outline_color": Color(0.09, 0.09, 0.13),
		"corner_smooth_bias": 0.05,
	},
	"scales": {
		"shadow_threshold": 0.05,
		"midtone_threshold": 0.38,
		"shadow_softness": 0.04,
		"shadow_tint": Color(0.40, 0.48, 0.72),
		"midtone_tint": Color(0.80, 0.86, 0.94),
		"shadow_brightness": 0.09,
		"midtone_brightness": 0.28,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.14,
		"rim_strength": 0.42,
		"rim_threshold": 0.60,
		"rim_softness": 0.10,
		"rim_color": Color(0.94, 0.98, 1.0),
		"hair_specular_strength": 0.0,
		"metal_highlight_strength": 0.18,
		"specular_cel_size": 0.16,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.32,
		"normal_strength": 0.34,
		"roughness": 0.38,
		"metallic": 0.08,
		"specular_amount": 0.42,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0072,
		"outline_color": Color(0.08, 0.09, 0.13),
		"corner_smooth_bias": 0.06,
	},
	"fur": {
		"shadow_threshold": 0.04,
		"midtone_threshold": 0.44,
		"shadow_softness": 0.10,
		"shadow_tint": Color(0.52, 0.50, 0.72),
		"midtone_tint": Color(0.86, 0.86, 0.92),
		"shadow_brightness": 0.11,
		"midtone_brightness": 0.30,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.18,
		"rim_strength": 0.34,
		"rim_threshold": 0.58,
		"rim_softness": 0.18,
		"rim_color": Color(1.0, 0.96, 0.88),
		"hair_specular_strength": 0.18,
		"hair_specular_width": 0.18,
		"metal_highlight_strength": 0.0,
		"face_shading_strength": 0.0,
		"foliage_translucency": 0.0,
		"wind_sway_strength": 0.0,
		"detail_smoothing": 0.44,
		"normal_strength": 0.26,
		"roughness": 0.86,
		"metallic": 0.0,
		"specular_amount": 0.08,
		"unshaded_boost": 0.0,
		"outline": true,
		"outline_width": 0.0068,
		"outline_color": Color(0.11, 0.10, 0.13),
		"corner_smooth_bias": 0.05,
	},
	"bone": {
		"shadow_threshold": 0.06,
		"midtone_threshold": 0.42,
		"shadow_softness": 0.05,
		"shadow_tint": Color(0.56, 0.56, 0.72),
		"midtone_tint": Color(0.88, 0.88, 0.92),
		"shadow_brightness": 0.11,
		"midtone_brightness": 0.30,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.06,
		"rim_strength": 0.28,
		"rim_threshold": 0.64,
		"rim_softness": 0.12,
		"rim_color": Color(1.0, 0.98, 0.92),
		"detail_smoothing": 0.34,
		"normal_strength": 0.28,
		"roughness": 0.58,
		"metallic": 0.0,
		"specular_amount": 0.20,
		"outline": true,
		"outline_width": 0.0062,
		"outline_color": Color(0.14, 0.12, 0.14),
		"corner_smooth_bias": 0.08,
	},
	"building": {
		"shadow_threshold": 0.06,
		"midtone_threshold": 0.44,
		"shadow_softness": 0.045,
		"shadow_tint": Color(0.48, 0.54, 0.74),
		"midtone_tint": Color(0.84, 0.87, 0.94),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.29,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.0,
		"rim_strength": 0.14,
		"rim_threshold": 0.72,
		"rim_softness": 0.14,
		"rim_color": Color(0.92, 0.95, 1.0),
		"detail_smoothing": 0.44,
		"normal_strength": 0.22,
		"roughness": 0.88,
		"metallic": 0.0,
		"specular_amount": 0.06,
		"outline": true,
		"outline_width": 0.0080,
		"outline_color": Color(0.11, 0.11, 0.15),
		"corner_smooth_bias": 0.20,
	},
	"stone": {
		"shadow_threshold": 0.06,
		"midtone_threshold": 0.44,
		"shadow_softness": 0.045,
		"shadow_tint": Color(0.46, 0.52, 0.74),
		"midtone_tint": Color(0.82, 0.85, 0.92),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.29,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.0,
		"rim_strength": 0.14,
		"rim_threshold": 0.70,
		"rim_softness": 0.14,
		"rim_color": Color(0.90, 0.94, 1.0),
		"detail_smoothing": 0.40,
		"normal_strength": 0.28,
		"roughness": 0.88,
		"metallic": 0.0,
		"specular_amount": 0.06,
		"outline": true,
		"outline_width": 0.0080,
		"outline_color": Color(0.10, 0.11, 0.15),
		"corner_smooth_bias": 0.18,
	},
	"wood": {
		"shadow_threshold": 0.05,
		"midtone_threshold": 0.42,
		"shadow_softness": 0.055,
		"shadow_tint": Color(0.54, 0.46, 0.64),
		"midtone_tint": Color(0.86, 0.82, 0.86),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.29,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.05,
		"rim_strength": 0.14,
		"rim_threshold": 0.70,
		"rim_softness": 0.14,
		"rim_color": Color(0.96, 0.92, 0.86),
		"detail_smoothing": 0.44,
		"normal_strength": 0.22,
		"roughness": 0.82,
		"metallic": 0.0,
		"specular_amount": 0.08,
		"outline": true,
		"outline_width": 0.0072,
		"outline_color": Color(0.13, 0.09, 0.09),
		"corner_smooth_bias": 0.16,
	},
	"prop": {
		"shadow_threshold": 0.05,
		"midtone_threshold": 0.42,
		"shadow_softness": 0.05,
		"shadow_tint": Color(0.50, 0.54, 0.74),
		"midtone_tint": Color(0.84, 0.87, 0.94),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.29,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.0,
		"rim_strength": 0.18,
		"rim_threshold": 0.68,
		"rim_softness": 0.14,
		"rim_color": Color(0.94, 0.96, 1.0),
		"detail_smoothing": 0.40,
		"normal_strength": 0.24,
		"roughness": 0.74,
		"metallic": 0.04,
		"specular_amount": 0.14,
		"outline": true,
		"outline_width": 0.0068,
		"outline_color": Color(0.10, 0.10, 0.14),
		"corner_smooth_bias": 0.14,
	},
	"foliage": {
		"shadow_threshold": -0.02,
		"midtone_threshold": 0.38,
		"shadow_softness": 0.085,
		"shadow_tint": Color(0.38, 0.58, 0.66),
		"midtone_tint": Color(0.80, 0.90, 0.82),
		"shadow_brightness": 0.13,
		"midtone_brightness": 0.32,
		"lit_brightness": 0.48,
		"terminator_warmth": 0.20,
		"terminator_color": Color(0.72, 0.92, 0.35),
		"rim_strength": 0.24,
		"rim_threshold": 0.60,
		"rim_softness": 0.16,
		"rim_color": Color(0.88, 1.0, 0.76),
		"foliage_translucency": 0.40,
		"wind_sway_strength": 0.04,
		"detail_smoothing": 0.48,
		"normal_strength": 0.16,
		"roughness": 0.84,
		"metallic": 0.0,
		"specular_amount": 0.08,
		"outline": true,
		"outline_width": 0.0070,
		"outline_color": Color(0.08, 0.15, 0.11),
		"corner_smooth_bias": 0.15,
	},
	"bark": {
		"shadow_threshold": 0.06,
		"midtone_threshold": 0.44,
		"shadow_softness": 0.055,
		"shadow_tint": Color(0.48, 0.44, 0.62),
		"midtone_tint": Color(0.84, 0.80, 0.84),
		"shadow_brightness": 0.10,
		"midtone_brightness": 0.29,
		"lit_brightness": 0.47,
		"rim_strength": 0.14,
		"rim_threshold": 0.68,
		"rim_softness": 0.14,
		"detail_smoothing": 0.40,
		"normal_strength": 0.28,
		"roughness": 0.88,
		"metallic": 0.0,
		"specular_amount": 0.06,
		"outline": true,
		"outline_width": 0.0075,
		"outline_color": Color(0.11, 0.09, 0.09),
		"corner_smooth_bias": 0.10,
	},
	"crystal": {
		"shadow_threshold": 0.02,
		"midtone_threshold": 0.35,
		"shadow_softness": 0.03,
		"shadow_tint": Color(0.44, 0.56, 0.86),
		"midtone_tint": Color(0.80, 0.88, 1.0),
		"shadow_brightness": 0.14,
		"midtone_brightness": 0.34,
		"lit_brightness": 0.50,
		"rim_strength": 0.58,
		"rim_threshold": 0.52,
		"rim_softness": 0.10,
		"rim_color": Color(0.88, 0.96, 1.0),
		"metal_highlight_strength": 0.42,
		"specular_cel_size": 0.22,
		"detail_smoothing": 0.20,
		"normal_strength": 0.20,
		"roughness": 0.18,
		"metallic": 0.16,
		"specular_amount": 0.65,
		"unshaded_boost": 0.12,
		"outline": true,
		"outline_width": 0.0062,
		"outline_color": Color(0.10, 0.14, 0.24),
		"corner_smooth_bias": 0.18,
	},
	"emissive": {
		"shadow_threshold": 0.0,
		"midtone_threshold": 0.40,
		"shadow_softness": 0.12,
		"shadow_tint": Color(0.75, 0.78, 0.90),
		"midtone_tint": Color(0.92, 0.94, 1.0),
		"shadow_brightness": 0.24,
		"midtone_brightness": 0.38,
		"lit_brightness": 0.48,
		"rim_strength": 0.18,
		"detail_smoothing": 0.20,
		"roughness": 0.35,
		"metallic": 0.0,
		"specular_amount": 0.24,
		"unshaded_boost": 0.22,
		"emission_energy": 0.78,
		"outline": false,
		"outline_width": 0.0,
		"outline_color": Color(0.12, 0.12, 0.18),
		"corner_smooth_bias": 0.0,
	},
}

const PRESET_ALIASES := {
	"steel": "metal",
	"iron": "metal",
	"brass": "metal",
	"gold": "metal",
	"obsidian": "metal",
	"chitin": "scales",
	"sclera": "eye",
	"iris": "eye",
	"eyes": "eye",
	"glass": "crystal",
	"armor": "metal",
	"robe": "cloth",
	"cape": "cloth",
	"shirt": "cloth",
	"pants": "cloth",
	"boot": "leather",
	"boots": "leather",
	"belt": "leather",
	"leaf": "foliage",
	"leaves": "foliage",
	"tree": "foliage",
	"grass": "foliage",
	"rock": "stone",
	"brick": "stone",
	"plaster": "building",
	"roof": "building",
	"wall": "building",
	"timber": "wood",
	"plank": "wood",
}

const RARITY_COLORS: Array[Color] = [
	Color(0.68, 0.72, 0.78), # 0 Common
	Color(0.28, 0.68, 0.98), # 1 Rare
	Color(0.68, 0.42, 0.98), # 2 Epic
	Color(0.98, 0.76, 0.24), # 3 Legendary
	Color(0.98, 0.34, 0.56), # 4 Mythic
]

static var _material_cache: Dictionary = {}
static var _outline_cache: Dictionary = {}
static var _live_wind_materials: Array[WeakRef] = []

static var _quality_tier: String = "balanced"
static var _outlines_enabled: bool = true
static var _outline_scale: float = 1.0
static var _outline_fade_start: float = 26.0
static var _outline_fade_end: float = 48.0
static var _wind_enabled: bool = true


static func clear_cache() -> void:
	_material_cache.clear()
	_outline_cache.clear()
	_live_wind_materials.clear()


static func get_supported_presets() -> PackedStringArray:
	var out := PackedStringArray()
	for k in PRESETS.keys():
		out.append(String(k))
	out.append("portal")
	out.append("character")
	out.append("weapon")
	out.append("auto")
	return out


static func resolve_preset_name(preset: String) -> String:
	var p := preset.to_lower().strip_edges()
	if PRESETS.has(p) or p == "portal":
		return p
	if PRESET_ALIASES.has(p):
		return String(PRESET_ALIASES[p])
	return "prop"


static func set_quality_profile(tier: String, outlines_override: int = -1) -> void:
	var t := tier.to_lower().strip_edges()
	match t:
		"low_power", "low power", "low power mode", "low":
			_quality_tier = "low_power"
			_outlines_enabled = false
			_outline_scale = 0.0
			_outline_fade_start = 10.0
			_outline_fade_end = 18.0
			_wind_enabled = false
		"high", "effect", "effect mode", "high_res", "high-res", "high_res_effects":
			_quality_tier = "high"
			_outlines_enabled = true
			_outline_scale = 1.08
			_outline_fade_start = 36.0
			_outline_fade_end = 68.0
			_wind_enabled = true
		"ultra":
			_quality_tier = "ultra"
			_outlines_enabled = true
			_outline_scale = 1.12
			_outline_fade_start = 48.0
			_outline_fade_end = 88.0
			_wind_enabled = true
		_:
			_quality_tier = "balanced"
			_outlines_enabled = true
			_outline_scale = 1.0
			_outline_fade_start = 26.0
			_outline_fade_end = 48.0
			_wind_enabled = true

	if outlines_override == 0:
		_outlines_enabled = false
		_outline_scale = 0.0
	elif outlines_override > 0:
		_outlines_enabled = true
		if _outline_scale <= 0.01:
			_outline_scale = 0.85

	_sync_live_materials()


static func get_quality_profile() -> Dictionary:
	return {
		"tier": _quality_tier,
		"outlines_enabled": _outlines_enabled,
		"outline_scale": _outline_scale,
		"outline_fade_start": _outline_fade_start,
		"outline_fade_end": _outline_fade_end,
		"wind_enabled": _wind_enabled,
	}


static func _sync_live_materials() -> void:
	for key in _outline_cache.keys():
		var omat := _outline_cache[key] as ShaderMaterial
		if omat == null:
			continue
		var base_w: float = float(omat.get_meta("base_outline_width", 0.009))
		var eff_w: float = (base_w * _outline_scale) if _outlines_enabled else 0.0
		omat.set_shader_parameter("outline_width", eff_w)
		omat.set_shader_parameter("fade_start", _outline_fade_start)
		omat.set_shader_parameter("fade_end", _outline_fade_end)

	var kept: Array[WeakRef] = []
	for wr in _live_wind_materials:
		var mat := wr.get_ref() as ShaderMaterial
		if mat == null:
			continue
		kept.append(wr)
		var base_wind: float = float(mat.get_meta("base_wind_sway", 0.0))
		mat.set_shader_parameter("wind_sway_strength", base_wind if _wind_enabled else 0.0)
	_live_wind_materials = kept


static func _clamp_color_floor(c: Color) -> Color:
	return Color(
		maxf(c.r, ALBEDO_FLOOR.r),
		maxf(c.g, ALBEDO_FLOOR.g),
		maxf(c.b, ALBEDO_FLOOR.b),
		c.a
	)


static func _get_or_create_outline_material(color: Color, width: float, corner_bias: float) -> ShaderMaterial:
	var c := Color(color.r, color.g, color.b, 1.0)
	var key := "%s|%.4f|%.2f" % [c.to_html(false), width, corner_bias]
	if _outline_cache.has(key):
		var cached := _outline_cache[key] as ShaderMaterial
		if cached != null:
			return cached
	var omat := ShaderMaterial.new()
	omat.shader = OUTLINE_SHADER
	omat.set_meta("base_outline_width", width)
	omat.set_shader_parameter("outline_color", c)
	omat.set_shader_parameter("outline_width", (width * _outline_scale) if _outlines_enabled else 0.0)
	omat.set_shader_parameter("fade_start", _outline_fade_start)
	omat.set_shader_parameter("fade_end", _outline_fade_end)
	omat.set_shader_parameter("corner_smooth_bias", corner_bias)
	_outline_cache[key] = omat
	return omat


static func create_portal_material(
	outer_color: Color = Color(0.24, 0.52, 0.96),
	inner_color: Color = Color(0.62, 0.40, 0.98),
	glow_energy: float = 1.20
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PORTAL_SHADER
	mat.set_shader_parameter("outer_color", outer_color)
	mat.set_shader_parameter("inner_color", inner_color)
	mat.set_shader_parameter("core_color", Color(0.88, 0.95, 1.0))
	mat.set_shader_parameter("glow_energy", clampf(glow_energy, 0.4, 1.45))
	return mat


static func create_material(preset: String = "cloth", options: Dictionary = {}) -> ShaderMaterial:
	var p := resolve_preset_name(preset)
	if p == "portal":
		return create_portal_material(
			options.get("outer_color", Color(0.24, 0.52, 0.96)) as Color,
			options.get("inner_color", Color(0.62, 0.40, 0.98)) as Color,
			float(options.get("emission_energy", 1.20))
		)

	var cfg: Dictionary = PRESETS.get(p, PRESETS["prop"])
	var use_cutout: bool = bool(options.get("cutout", false))
	var albedo_col: Color = _clamp_color_floor(options.get("albedo_color", Color.WHITE) as Color)
	var albedo_tex: Texture2D = options.get("albedo_tex", null) as Texture2D
	var normal_tex: Texture2D = options.get("normal_tex", null) as Texture2D
	var orm_tex: Texture2D = options.get("orm_tex", null) as Texture2D
	var emission_tex: Texture2D = options.get("emission_tex", null) as Texture2D
	var emission_col: Color = options.get("emission_color", Color.BLACK) as Color
	var emission_energy: float = float(options.get("emission_energy", cfg.get("emission_energy", 0.0)))
	var want_outline: bool = bool(options.get("outline", cfg.get("outline", true)))
	var outline_w: float = float(options.get("outline_width", cfg.get("outline_width", 0.0085)))
	var default_outline_col: Color = cfg.get("outline_color", Color(0.10, 0.10, 0.14)) as Color
	var outline_col: Color = options.get("outline_color", _derive_outline_color(albedo_col, default_outline_col)) as Color
	var corner_bias: float = float(options.get("corner_smooth_bias", cfg.get("corner_smooth_bias", 0.0)))
	var uv_scale: Vector2 = options.get("uv_scale", Vector2.ONE) as Vector2
	var uv_offset: Vector2 = options.get("uv_offset", Vector2.ZERO) as Vector2

	var can_cache: bool = (
		albedo_tex == null
		and normal_tex == null
		and orm_tex == null
		and emission_tex == null
		and uv_scale == Vector2.ONE
		and uv_offset == Vector2.ZERO
		and not options.has("custom_cache_bypass")
	)
	var cache_key := ""
	if can_cache:
		cache_key = "%s|%s|%s|%.2f|%s|%.4f|%s" % [
			p,
			str(use_cutout),
			albedo_col.to_html(true),
			emission_energy,
			emission_col.to_html(false),
			outline_w if want_outline else -1.0,
			outline_col.to_html(false),
		]
		if _material_cache.has(cache_key):
			var cached := _material_cache[cache_key] as ShaderMaterial
			if cached != null:
				return cached

	var mat := ShaderMaterial.new()
	mat.shader = TOON_CUTOUT_SHADER if use_cutout else TOON_SHADER
	mat.set_meta("toon_preset", p)

	mat.set_shader_parameter("albedo_color", albedo_col)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("uv_offset", uv_offset)

	if albedo_tex != null:
		mat.set_shader_parameter("albedo_tex", albedo_tex)
		mat.set_shader_parameter("use_albedo_tex", 1.0)
	else:
		mat.set_shader_parameter("use_albedo_tex", 0.0)

	if not use_cutout:
		if normal_tex != null:
			mat.set_shader_parameter("normal_tex", normal_tex)
			mat.set_shader_parameter("use_normal_tex", 1.0)
			mat.set_shader_parameter("normal_strength", float(options.get("normal_strength", cfg.get("normal_strength", 0.30))))
		else:
			mat.set_shader_parameter("use_normal_tex", 0.0)

		if orm_tex != null:
			mat.set_shader_parameter("orm_tex", orm_tex)
			mat.set_shader_parameter("use_orm_tex", 1.0)
		else:
			mat.set_shader_parameter("use_orm_tex", 0.0)

		if emission_tex != null:
			mat.set_shader_parameter("emission_tex", emission_tex)
			mat.set_shader_parameter("use_emission_tex", 1.0)
		else:
			mat.set_shader_parameter("use_emission_tex", 0.0)

		mat.set_shader_parameter("metallic", float(options.get("metallic", cfg.get("metallic", 0.0))))
		mat.set_shader_parameter("specular_amount", float(options.get("specular_amount", cfg.get("specular_amount", 0.35))))
		mat.set_shader_parameter("terminator_warmth", float(options.get("terminator_warmth", cfg.get("terminator_warmth", 0.0))))
		if cfg.has("terminator_color"):
			mat.set_shader_parameter("terminator_color", cfg["terminator_color"])
		mat.set_shader_parameter("metal_highlight_strength", float(options.get("metal_highlight_strength", cfg.get("metal_highlight_strength", 0.0))))
		if cfg.has("specular_cel_size"):
			mat.set_shader_parameter("specular_cel_size", float(cfg["specular_cel_size"]))
		if cfg.has("sky_reflect_tint"):
			mat.set_shader_parameter("sky_reflect_tint", cfg["sky_reflect_tint"])
		if cfg.has("ground_reflect_tint"):
			mat.set_shader_parameter("ground_reflect_tint", cfg["ground_reflect_tint"])
		mat.set_shader_parameter("face_shading_strength", float(options.get("face_shading_strength", cfg.get("face_shading_strength", 0.0))))
		mat.set_shader_parameter("detail_smoothing", float(options.get("detail_smoothing", cfg.get("detail_smoothing", 0.30))))
		var default_micro: float = 0.16 if p in ["stone", "wood", "building", "bark", "prop", "leather"] else (0.09 if p in ["creature", "scales"] else 0.0)
		mat.set_shader_parameter("micro_detail_strength", float(options.get("micro_detail_strength", cfg.get("micro_detail_strength", default_micro))))
		mat.set_shader_parameter("unshaded_boost", float(options.get("unshaded_boost", cfg.get("unshaded_boost", 0.0))))
		mat.set_shader_parameter("emission_color", emission_col)
		mat.set_shader_parameter("emission_energy", minf(emission_energy, 2.2))

	mat.set_shader_parameter("roughness", float(options.get("roughness", cfg.get("roughness", 0.55))))
	mat.set_shader_parameter("shadow_threshold", float(options.get("shadow_threshold", cfg.get("shadow_threshold", 0.06))))
	mat.set_shader_parameter("midtone_threshold", float(options.get("midtone_threshold", cfg.get("midtone_threshold", 0.42))))
	mat.set_shader_parameter("shadow_softness", float(options.get("shadow_softness", cfg.get("shadow_softness", 0.055))))
	mat.set_shader_parameter("shadow_tint", options.get("shadow_tint", cfg.get("shadow_tint", Color(0.56, 0.58, 0.78))))
	mat.set_shader_parameter("midtone_tint", options.get("midtone_tint", cfg.get("midtone_tint", Color(0.84, 0.86, 0.94))))
	mat.set_shader_parameter("shadow_brightness", float(options.get("shadow_brightness", cfg.get("shadow_brightness", 0.15))))
	mat.set_shader_parameter("midtone_brightness", float(options.get("midtone_brightness", cfg.get("midtone_brightness", 0.42))))
	mat.set_shader_parameter("lit_brightness", float(options.get("lit_brightness", cfg.get("lit_brightness", 0.62))))
	mat.set_shader_parameter("rim_strength", float(options.get("rim_strength", cfg.get("rim_strength", 0.40))))
	mat.set_shader_parameter("rim_threshold", float(options.get("rim_threshold", cfg.get("rim_threshold", 0.62))))
	mat.set_shader_parameter("rim_softness", float(options.get("rim_softness", cfg.get("rim_softness", 0.12))))
	if cfg.has("rim_color"):
		mat.set_shader_parameter("rim_color", options.get("rim_color", cfg["rim_color"]))
	mat.set_shader_parameter("hair_specular_strength", float(options.get("hair_specular_strength", cfg.get("hair_specular_strength", 0.0))))
	if cfg.has("hair_specular_width") or options.has("hair_specular_width"):
		mat.set_shader_parameter("hair_specular_width", float(options.get("hair_specular_width", cfg.get("hair_specular_width", 0.14))))
	if cfg.has("hair_specular_color"):
		mat.set_shader_parameter("hair_specular_color", cfg["hair_specular_color"])
	mat.set_shader_parameter("foliage_translucency", float(options.get("foliage_translucency", cfg.get("foliage_translucency", 0.0))))

	var base_wind: float = float(options.get("wind_sway_strength", cfg.get("wind_sway_strength", 0.0)))
	mat.set_shader_parameter("wind_sway_strength", base_wind if _wind_enabled else 0.0)
	if base_wind > 0.001:
		mat.set_meta("base_wind_sway", base_wind)
		_live_wind_materials.append(weakref(mat))

	if want_outline and not use_cutout and outline_w > 0.0001:
		mat.next_pass = _get_or_create_outline_material(outline_col, outline_w, corner_bias)

	if can_cache and not cache_key.is_empty():
		_material_cache[cache_key] = mat
	return mat


static func _derive_outline_color(albedo: Color, fallback: Color) -> Color:
	# Tinted dark outlines look significantly warmer and more cohesive than flat #000000.
	if albedo.r > 0.92 and albedo.g > 0.92 and albedo.b > 0.92:
		return fallback
	var darkened := Color(
		clampf(albedo.r * 0.24, 0.07, 0.28),
		clampf(albedo.g * 0.20, 0.07, 0.22),
		clampf(albedo.b * 0.26, 0.09, 0.28),
		1.0
	)
	return darkened.lerp(fallback, 0.45)


static func _infer_surface_preset(mi: MeshInstance3D, mat: Material, root_preset: String, surface_idx: int) -> String:
	var rp := root_preset.to_lower().strip_edges()
	if rp != "auto" and rp != "character" and rp != "weapon" and rp != "building" and rp != "creature":
		return resolve_preset_name(rp)

	var mesh_name := mi.name.to_lower()
	var mat_name := mat.resource_name.to_lower() if mat != null else ""
	var combined := mesh_name + " " + mat_name

	# Check explicit eyes / emissives first
	if combined.contains("sclera") or combined.contains("iris") or combined.contains("eye") or combined.contains("pupil"):
		return "eye"
	if combined.contains("portal") or combined.contains("waygate_disc"):
		return "portal"
	if combined.contains("glow") or combined.contains("emissive") or combined.contains("lantern_glass") or combined.contains("lamp_glass") or combined.contains("window_pane") or combined.contains("rune"):
		return "emissive"

	# Check hair before head/face
	if combined.contains("hair") or combined.contains("bang") or combined.contains("ponytail") or combined.contains("mane"):
		return "hair"

	# Check explicit vegetation keywords before metal ("crown") so Tree_Crown resolves to foliage
	if combined.contains("leaf") or combined.contains("leaves") or combined.contains("foliage") or combined.contains("canopy") or combined.contains("bush") or combined.contains("shrub"):
		return "foliage"
	if combined.contains("tree") and combined.contains("crown"):
		return "foliage"

	# Check headgear/armor/clothing BEFORE "head" so Male_Noble_Head_Crown / Female_Ranger_Head_Hood
	# resolve to metal/cloth instead of face!
	if combined.contains("metal") or combined.contains("steel") or combined.contains("iron") or combined.contains("gold") or combined.contains("brass") or combined.contains("blade") or combined.contains("armor") or combined.contains("plate") or combined.contains("cuirass") or combined.contains("pauldron") or combined.contains("greave") or combined.contains("gauntlet") or combined.contains("guard") or combined.contains("buckle") or combined.contains("pommel") or combined.contains("helm") or combined.contains("crown") or combined.contains("emblem"):
		return "metal"
	if combined.contains("leather") or combined.contains("boot") or combined.contains("belt") or combined.contains("strap") or combined.contains("bracer") or combined.contains("grip") or combined.contains("sash"):
		return "leather"
	if combined.contains("cloth") or combined.contains("coat") or combined.contains("shirt") or combined.contains("tunic") or combined.contains("skirt") or combined.contains("pants") or combined.contains("trouser") or combined.contains("cape") or combined.contains("cloak") or combined.contains("robe") or combined.contains("bodice") or combined.contains("stocking") or combined.contains("undershort") or combined.contains("hood") or combined.contains("hat") or combined.contains("outfit"):
		return "cloth"

	# Check face / skin
	if combined.contains("face") or combined.contains("head") or combined.contains("brow") or combined.contains("nose") or combined.contains("cheek") or combined.contains("ear") or combined.contains("lips") or combined.contains("mouth"):
		return "face"
	if combined.contains("skin") or combined.contains("flesh") or combined.contains("hand") or combined.contains("neck"):
		return "skin"

	# Check organic creature zones
	if rp == "creature":
		if combined.contains("fur") or combined.contains("pelt") or combined.contains("wool"):
			return "fur"
		if combined.contains("scale") or combined.contains("chitin") or combined.contains("carapace") or combined.contains("wing"):
			return "scales"
		if combined.contains("horn") or combined.contains("fang") or combined.contains("tusk") or combined.contains("claw") or combined.contains("bone") or combined.contains("skull"):
			return "bone"
		return "creature"

	# Check vegetation & environment
	if combined.contains("crown"):
		return "foliage"
	if combined.contains("bark") or combined.contains("trunk") or combined.contains("branch"):
		return "bark"
	if combined.contains("crystal") or combined.contains("gem") or combined.contains("mana"):
		return "crystal"
	if combined.contains("stone") or combined.contains("rock") or combined.contains("cobble") or combined.contains("foundation") or combined.contains("chimney") or combined.contains("wall"):
		return "stone" if combined.contains("stone") or combined.contains("rock") else "building"
	if combined.contains("wood") or combined.contains("timber") or combined.contains("plank") or combined.contains("crate") or combined.contains("barrel") or combined.contains("door") or combined.contains("handle") or combined.contains("haft") or combined.contains("stock"):
		return "wood"

	# Fallback using material physical properties
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.emission_enabled and bm.emission_energy_multiplier > 0.35:
			return "emissive"
		if bm.metallic >= 0.45:
			return "metal"
		if bm.roughness <= 0.22 and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return "crystal"

	if rp == "character":
		return "skin" if surface_idx == 0 and combined.contains("body") else "cloth"
	if rp == "weapon":
		return "metal" if surface_idx == 0 else "leather"
	if rp == "building":
		return "building"
	return "prop"


static func apply_to(node: Node, preset: String = "auto", options: Dictionary = {}) -> void:
	if node == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var preserve_existing_toon: bool = bool(options.get("preserve_existing_toon", false))
	var use_override: bool = bool(options.get("use_surface_override", true))
	var rarity: int = int(options.get("rarity", -1))

	for mi in meshes:
		if mi == null or mi.mesh == null:
			continue
		var surf_cnt: int = mi.mesh.get_surface_count()
		for s in range(surf_cnt):
			var active_mat: Material = mi.get_active_material(s)
			if preserve_existing_toon and active_mat is ShaderMaterial:
				var sm_check := active_mat as ShaderMaterial
				if sm_check.shader == TOON_SHADER or sm_check.shader == TOON_CUTOUT_SHADER or sm_check.shader == PORTAL_SHADER:
					continue

			var sub_preset := _infer_surface_preset(mi, active_mat, preset, s)
			if sub_preset == "portal":
				var pmat := create_portal_material(
					options.get("outer_color", Color(0.24, 0.52, 0.96)) as Color,
					options.get("inner_color", Color(0.62, 0.40, 0.98)) as Color,
					float(options.get("emission_energy", 1.20))
				)
				_assign_surface_material(mi, s, pmat, use_override)
				continue

			# Preserve alpha-blended transparent glass cleanly without opaque cutoff
			if active_mat is BaseMaterial3D:
				var bm_trans := active_mat as BaseMaterial3D
				if bm_trans.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and bm_trans.albedo_color.a < 0.92 and not bool(options.get("force_opaque", false)):
					continue

			var surf_opts: Dictionary = options.duplicate()
			_populate_options_from_material(surf_opts, active_mat, sub_preset, s)
			_apply_character_color_overrides(surf_opts, sub_preset, options)
			if rarity >= 0:
				_apply_rarity_to_options(surf_opts, sub_preset, rarity, s)

			var toon_mat := create_material(sub_preset, surf_opts)
			_assign_surface_material(mi, s, toon_mat, use_override)


static func apply_character_toon(root: Node, options: Dictionary = {}) -> void:
	apply_to(root, "character", options)


static func apply_creature_toon(
	root: Node,
	primary: Color = Color.WHITE,
	accent: Color = Color.WHITE,
	tint_strength: float = 0.0,
	options: Dictionary = {}
) -> void:
	var opts := options.duplicate()
	if tint_strength > 0.001:
		opts["primary_tint"] = primary
		opts["accent_tint"] = accent
		opts["tint_strength"] = tint_strength
	apply_to(root, "creature", opts)


static func apply_weapon_toon(root: Node, rarity: int = 0, options: Dictionary = {}) -> void:
	var opts := options.duplicate()
	opts["rarity"] = clampi(rarity, 0, 4)
	apply_to(root, "weapon", opts)


static func apply_environment_preset(env: Environment, quality_tier: String = "balanced") -> void:
	if env == null:
		return
	var t := quality_tier.to_lower().strip_edges()
	var is_low := (t == "low_power" or t == "low power" or t == "low power mode" or t == "low")
	var is_ultra := (t == "ultra")
	var is_high := is_ultra or (t == "high" or t == "high_res" or t == "high-res" or t == "high_res_effects" or t == "effect")

	# ACES Filmic keeps highlights crisp and shadows richly saturated without blowing portals/cobblestone to #FFFFFF
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.93 if is_ultra else (0.90 if is_high else 0.86)
	env.tonemap_white = 1.82 if is_high else 1.65

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16 if is_ultra else (1.14 if is_high else (1.12 if not is_low else 1.06))
	env.adjustment_contrast = 1.08 if is_high else (1.06 if not is_low else 1.03)

	if is_low:
		env.glow_enabled = false
		env.glow_intensity = 0.0
	else:
		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_hdr_threshold = 1.28 if is_high else 1.45
		env.glow_hdr_scale = 1.32 if is_high else 1.18
		env.glow_bloom = 0.08 if is_ultra else (0.06 if is_high else 0.02)
		env.glow_intensity = 0.48 if is_ultra else (0.40 if is_high else 0.22)

	# Only enable SSAO on Forward+ / Mobile when explicitly High/Ultra tier (never in gl_compatibility/headless)
	var render_method := String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	var is_compat := render_method == "gl_compatibility" or DisplayServer.get_name() == "headless"
	if not is_compat and is_high:
		env.ssao_enabled = true
		env.ssao_radius = 0.95 if is_ultra else 0.85
		env.ssao_intensity = 1.20 if is_ultra else 1.05
	else:
		env.ssao_enabled = false


static func _assign_surface_material(mi: MeshInstance3D, surface_idx: int, mat: Material, use_override: bool) -> void:
	if use_override:
		mi.set_surface_override_material(surface_idx, mat)
	elif mi.mesh != null and surface_idx < mi.mesh.get_surface_count():
		mi.mesh.surface_set_material(surface_idx, mat)


static func _populate_options_from_material(opts: Dictionary, mat: Material, preset: String, surface_idx: int) -> void:
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		var col: Color = bm.albedo_color
		var mat_n_l := bm.resource_name.to_lower()
		if opts.has("tint") and float(opts.get("tint_strength", 0.0)) > 0.001:
			col = col.lerp(opts["tint"] as Color, clampf(float(opts["tint_strength"]), 0.0, 1.0))
		elif opts.has("primary_tint") and float(opts.get("tint_strength", 0.0)) > 0.001:
			var p_tint: Color = opts["primary_tint"] as Color
			var a_tint: Color = (opts["accent_tint"] as Color) if opts.has("accent_tint") else p_tint
			# Keep upper/dorsal ("top", "body", "main", "skin") surfaces on primary_tint even if surface_idx > 0
			# (e.g. q_fish_shark.glb puts Bottom at surface 0 and Top+dorsal fins at surface 1).
			var use_accent: bool = (
				mat_n_l.contains("bottom")
				or mat_n_l.contains("belly")
				or mat_n_l.contains("accent")
				or mat_n_l.contains("trim")
				or (surface_idx > 0 and not (mat_n_l == "top" or mat_n_l.contains("body") or mat_n_l.contains("main") or mat_n_l.contains("back") or mat_n_l.contains("dorsal")))
			)
			var target := a_tint if use_accent else p_tint
			col = col.lerp(target, clampf(float(opts["tint_strength"]), 0.0, 1.0))
		if not opts.has("albedo_color"):
			opts["albedo_color"] = _clamp_color_floor(col)

		if bm.albedo_texture != null and not opts.has("albedo_tex"):
			opts["albedo_tex"] = bm.albedo_texture
		if bm.normal_texture != null and not opts.has("normal_tex"):
			opts["normal_tex"] = bm.normal_texture
		if bm is ORMMaterial3D and (bm as ORMMaterial3D).orm_texture != null and not opts.has("orm_tex"):
			opts["orm_tex"] = (bm as ORMMaterial3D).orm_texture
		if bm.emission_texture != null and not opts.has("emission_tex"):
			opts["emission_tex"] = bm.emission_texture

		if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
			opts["cutout"] = true

		if bm.emission_enabled and not opts.has("emission_energy"):
			opts["emission_color"] = bm.emission
			# Cap excessive raw PBR emission (e.g. 5.0+ lamps/windows) to prevent blown-out white
			var cap := 0.68 if (preset == "building" or preset == "stone" or preset == "wood") else 1.15
			opts["emission_energy"] = minf(bm.emission_energy_multiplier, cap)

		if bm.uv1_scale != Vector3.ONE and not opts.has("uv_scale"):
			opts["uv_scale"] = Vector2(bm.uv1_scale.x, bm.uv1_scale.y)
		if bm.uv1_offset != Vector3.ZERO and not opts.has("uv_offset"):
			opts["uv_offset"] = Vector2(bm.uv1_offset.x, bm.uv1_offset.y)

		if preset == "prop":
			if not opts.has("metallic") and bm.metallic > 0.25:
				opts["metallic"] = bm.metallic
			if not opts.has("roughness"):
				opts["roughness"] = clampf(bm.roughness, 0.45, 0.92)
	elif mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var sc = sm.get_shader_parameter("albedo_color")
		if sc is Color and not opts.has("albedo_color"):
			opts["albedo_color"] = _clamp_color_floor(sc as Color)
		var st = sm.get_shader_parameter("albedo_tex")
		if st is Texture2D and not opts.has("albedo_tex"):
			opts["albedo_tex"] = st as Texture2D


static func _apply_character_color_overrides(opts: Dictionary, sub_preset: String, source_opts: Dictionary) -> void:
	match sub_preset:
		"skin", "face":
			if source_opts.has("skin_color"):
				var skin_col: Color = _clamp_color_floor(source_opts["skin_color"] as Color)
				if bool(source_opts.get("replace_skin_texture", false)):
					opts["albedo_color"] = skin_col
					opts["albedo_tex"] = null
				elif opts.get("albedo_tex", null) != null:
					# Softly tint painted face/skin textures so baked eyes, sclera, and lips stay crisp.
					opts["albedo_color"] = Color.WHITE.lerp(skin_col, 0.35)
				else:
					opts["albedo_color"] = skin_col
		"hair":
			if source_opts.has("hair_color"):
				opts["albedo_color"] = _clamp_color_floor(source_opts["hair_color"] as Color)
		"cloth":
			if source_opts.has("cloth_color"):
				var base := opts.get("albedo_color", Color.WHITE) as Color
				opts["albedo_color"] = _clamp_color_floor(base.lerp(source_opts["cloth_color"] as Color, 0.72))
		"metal":
			if source_opts.has("accent_color"):
				var base_m := opts.get("albedo_color", Color.WHITE) as Color
				opts["albedo_color"] = _clamp_color_floor(base_m.lerp(source_opts["accent_color"] as Color, 0.55))


static func _apply_rarity_to_options(opts: Dictionary, sub_preset: String, rarity: int, surface_idx: int) -> void:
	var r := clampi(rarity, 0, RARITY_COLORS.size() - 1)
	if r <= 0:
		return
	var rcol: Color = RARITY_COLORS[r]
	opts["rim_color"] = rcol
	opts["rim_strength"] = 0.55 + float(r) * 0.16
	if sub_preset == "crystal" or sub_preset == "emissive" or (surface_idx > 0 and r >= 2):
		opts["emission_color"] = rcol
		opts["emission_energy"] = 0.35 + float(r) * 0.22


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)
