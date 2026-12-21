class_name OmniSurfaceLibrary
extends RefCounted

## Principal Technical Artist Material Preset Library & Procedural ORM/Noise Synthesizer.
## Implements the Godot 4 Omni-Surface PBR, Hybrid Voxel & VFX Architecture Specification:
## - Shared cached ShaderMaterial presets across all 6 domain matrices (Characters, Creatures,
##   Forests/Voxels, Architecture, Machinery/Weapons, Fluids/Energy/VFX).
## - Procedural-first fallback using seamless NoiseTexture2D + FastNoiseLite (zero missing deps)
##   and native ORM channel packing (R = AO, G = Roughness Multiplier, B = Metallic/Thickness).
## - Strict PBR calibration: dielectric albedo luminance [0.04, 0.85], metallic discipline,
##   rig-locked UVs on animated entities, world triplanar on terrain/voxels/architecture,
##   and hybrid voxel snapping (texel_grid_density 16..64).
## - GL Compatibility safe (standard uniforms, guarded pow bases, zero depth-texture dependency).

const OMNI_SOLID_SHADER := preload("res://assets/shaders/omni_surface_master.gdshader")
const OMNI_FLUID_SHADER := preload("res://assets/shaders/omni_fluid_energy.gdshader")

const DOMAIN_CHARACTERS := "characters"
const DOMAIN_CREATURES := "creatures"
const DOMAIN_NATURE := "nature"
const DOMAIN_ARCHITECTURE := "architecture"
const DOMAIN_MACHINERY := "machinery"
const DOMAIN_VFX_FLUID := "vfx_fluid"

# Modest texture sizes for 8GB RAM / modest GPU discipline
const DEFAULT_NOISE_SIZE := 128
const VOXEL_NOISE_SIZE := 64

static var _preset_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _orm_cache: Dictionary = {}


const SOLID_PRESETS: Dictionary = {
	# --- A. Characters (use_world_triplanar = false; rig-locked UVs) ---
	"character_skin": {
		"domain": DOMAIN_CHARACTERS,
		"use_world_triplanar": false,
		"uv_or_world_scale": 1.0,
		"texel_grid_density": 0.0,
		"primary_albedo": Color(0.76, 0.56, 0.44, 1.0),
		"base_roughness": 0.42,
		"metallic_base": 0.0,
		"normal_depth": 0.55,
		"micro_uv_multiplier": 18.0,
		"micro_normal_depth": 0.35,
		"enable_countershading": true,
		"zone_or_belly_tint": Color(0.68, 0.42, 0.36, 1.0),
		"subsurface_tint": Color(0.78, 0.14, 0.07, 1.0),
		"subsurface_weight": 0.55,
		"rim_fuzz_strength": 0.22,
		"rim_fuzz_tint": 0.72,
		"anisotropy_strength": 0.0,
		"clearcoat_base": 0.08,
		"noise_profile": "skin_pores",
	},
	"character_eye": {
		"domain": DOMAIN_CHARACTERS,
		"use_world_triplanar": false,
		"uv_or_world_scale": 1.0,
		"texel_grid_density": 0.0,
		"primary_albedo": Color(0.80, 0.80, 0.78, 1.0),
		"base_roughness": 0.03,
		"metallic_base": 0.0,
		"normal_depth": 0.25,
		"micro_uv_multiplier": 12.0,
		"micro_normal_depth": 0.20,
		"clearcoat_base": 1.0,
		"clearcoat_roughness": 0.02,
		"noise_profile": "iris_radial",
	},
	"character_hair": {
		"domain": DOMAIN_CHARACTERS,
		"use_world_triplanar": false,
		"use_alpha_cutout": true,
		"alpha_cutout_threshold": 0.45,
		"primary_albedo": Color(0.24, 0.18, 0.14, 1.0),
		"base_roughness": 0.36,
		"metallic_base": 0.0,
		"normal_depth": 0.70,
		"micro_uv_multiplier": 22.0,
		"micro_normal_depth": 0.55,
		"anisotropy_strength": 0.75,
		"rim_fuzz_strength": 0.30,
		"noise_profile": "hair_strands",
	},
	"character_cloth": {
		"domain": DOMAIN_CHARACTERS,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.32, 0.34, 0.44, 1.0),
		"base_roughness": 0.88,
		"metallic_base": 0.0,
		"normal_depth": 0.65,
		"micro_uv_multiplier": 24.0,
		"micro_normal_depth": 0.50,
		"rim_fuzz_strength": 0.55,
		"rim_fuzz_tint": 0.50,
		"noise_profile": "fabric_weave",
	},
	"character_leather": {
		"domain": DOMAIN_CHARACTERS,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.28, 0.19, 0.12, 1.0),
		"base_roughness": 0.42,
		"metallic_base": 0.0,
		"normal_depth": 0.75,
		"micro_uv_multiplier": 16.0,
		"micro_normal_depth": 0.40,
		"clearcoat_base": 0.18,
		"noise_profile": "leather_grain",
	},

	# --- B. Animals, Wildlife & Creatures (use_world_triplanar = false; breathing life) ---
	"creature_fur": {
		"domain": DOMAIN_CREATURES,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.38, 0.28, 0.20, 1.0),
		"base_roughness": 0.84,
		"metallic_base": 0.0,
		"normal_depth": 0.90,
		"micro_uv_multiplier": 20.0,
		"micro_normal_depth": 0.62,
		"enable_countershading": true,
		"zone_or_belly_tint": Color(0.70, 0.62, 0.50, 1.0),
		"anisotropy_strength": 0.65,
		"rim_fuzz_strength": 0.50,
		"breathing_amplitude": 0.012,
		"noise_profile": "fur_flow",
	},
	"creature_feather_iridescent": {
		"domain": DOMAIN_CREATURES,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.10, 0.12, 0.16, 1.0),
		"base_roughness": 0.34,
		"metallic_base": 0.20,
		"normal_depth": 0.85,
		"micro_uv_multiplier": 18.0,
		"micro_normal_depth": 0.55,
		"anisotropy_strength": 0.80,
		"iridescence_strength": 0.48,
		"iridescence_tint": Color(0.12, 0.68, 0.56, 1.0),
		"breathing_amplitude": 0.010,
		"noise_profile": "feather_barbs",
	},
	"creature_scales": {
		"domain": DOMAIN_CREATURES,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.22, 0.36, 0.24, 1.0),
		"base_roughness": 0.30,
		"metallic_base": 0.0,
		"normal_depth": 1.25,
		"micro_uv_multiplier": 14.0,
		"micro_normal_depth": 0.65,
		"enable_countershading": true,
		"zone_or_belly_tint": Color(0.54, 0.58, 0.40, 1.0),
		"clearcoat_base": 0.38,
		"breathing_amplitude": 0.014,
		"noise_profile": "reptile_scales",
	},
	"creature_wet_snout": {
		"domain": DOMAIN_CREATURES,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.12, 0.10, 0.10, 1.0),
		"base_roughness": 0.14,
		"metallic_base": 0.0,
		"normal_depth": 0.80,
		"micro_uv_multiplier": 26.0,
		"micro_normal_depth": 0.50,
		"clearcoat_base": 0.90,
		"clearcoat_roughness": 0.06,
		"noise_profile": "skin_pores",
	},
	"creature_horn_claw": {
		"domain": DOMAIN_CREATURES,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.46, 0.39, 0.30, 1.0),
		"base_roughness": 0.32,
		"metallic_base": 0.0,
		"normal_depth": 0.72,
		"micro_uv_multiplier": 12.0,
		"micro_normal_depth": 0.38,
		"clearcoat_base": 0.22,
		"noise_profile": "bark_ridged",
	},

	# --- C. Forests, Voxel Biomes & Organic Nature ---
	"voxel_terrain": {
		"domain": DOMAIN_NATURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.5,
		"texel_grid_density": 32.0,
		"primary_albedo": Color(0.38, 0.52, 0.26, 1.0),
		"base_roughness": 0.86,
		"metallic_base": 0.0,
		"normal_depth": 1.15,
		"micro_uv_multiplier": 4.0,
		"micro_normal_depth": 0.45,
		"enable_directional_overlay": true,
		"overlay_color": Color(0.24, 0.38, 0.15, 1.0),
		"overlay_roughness": 0.92,
		"overlay_up_bias": 0.45,
		"noise_profile": "stone_coarse",
	},
	"biome_cliff_moss": {
		"domain": DOMAIN_NATURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.28,
		"texel_grid_density": 0.0,
		"primary_albedo": Color(0.40, 0.39, 0.37, 1.0),
		"base_roughness": 0.88,
		"metallic_base": 0.0,
		"normal_depth": 1.40,
		"micro_uv_multiplier": 8.0,
		"micro_normal_depth": 0.55,
		"ao_light_affect": 0.80,
		"enable_directional_overlay": true,
		"overlay_color": Color(0.18, 0.30, 0.12, 1.0),
		"overlay_roughness": 0.90,
		"overlay_up_bias": 0.42,
		"noise_profile": "stone_coarse",
	},
	"canopy_foliage": {
		"domain": DOMAIN_NATURE,
		"use_world_triplanar": false,
		"use_alpha_cutout": true,
		"alpha_cutout_threshold": 0.50,
		"primary_albedo": Color(0.30, 0.42, 0.20, 1.0),
		"base_roughness": 0.68,
		"metallic_base": 0.0,
		"normal_depth": 0.65,
		"micro_uv_multiplier": 10.0,
		"micro_normal_depth": 0.35,
		"subsurface_tint": Color(0.68, 0.82, 0.22, 1.0),
		"subsurface_weight": 0.65,
		"wind_sway_strength": 0.38,
		"wind_speed": 1.9,
		"noise_profile": "foliage_cells",
	},
	"tree_bark": {
		"domain": DOMAIN_NATURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.65,
		"primary_albedo": Color(0.30, 0.21, 0.14, 1.0),
		"base_roughness": 0.90,
		"metallic_base": 0.0,
		"normal_depth": 1.55,
		"micro_uv_multiplier": 6.0,
		"micro_normal_depth": 0.55,
		"ao_light_affect": 0.80,
		"enable_directional_overlay": true,
		"overlay_color": Color(0.18, 0.28, 0.12, 1.0),
		"overlay_roughness": 0.90,
		"overlay_up_bias": 0.45,
		"noise_profile": "bark_ridged",
	},

	# --- D. Houses, Ruins & Architectural Structures ---
	"masonry_stone": {
		"domain": DOMAIN_ARCHITECTURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.42,
		"primary_albedo": Color(0.68, 0.64, 0.56, 1.0),
		"base_roughness": 0.88,
		"metallic_base": 0.0,
		"normal_depth": 1.35,
		"micro_uv_multiplier": 8.0,
		"micro_normal_depth": 0.45,
		"state_mud_grime": 0.45,
		"grime_height_limit": 0.80,
		"noise_profile": "stone_coarse",
	},
	"weathered_timber": {
		"domain": DOMAIN_ARCHITECTURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.55,
		"primary_albedo": Color(0.38, 0.27, 0.17, 1.0),
		"base_roughness": 0.85,
		"metallic_base": 0.0,
		"normal_depth": 1.05,
		"micro_uv_multiplier": 8.0,
		"micro_normal_depth": 0.42,
		"state_mud_grime": 0.30,
		"grime_height_limit": 0.65,
		"noise_profile": "bark_ridged",
	},
	"interior_floorboard": {
		"domain": DOMAIN_ARCHITECTURE,
		"use_world_triplanar": true,
		"uv_or_world_scale": 0.65,
		"primary_albedo": Color(0.34, 0.23, 0.14, 1.0),
		"base_roughness": 0.46,
		"metallic_base": 0.0,
		"normal_depth": 0.60,
		"micro_uv_multiplier": 10.0,
		"micro_normal_depth": 0.25,
		"clearcoat_base": 0.45,
		"clearcoat_roughness": 0.16,
		"noise_profile": "bark_ridged",
	},

	# --- E. Engines, Heavy Machinery & Weapons ---
	"cast_iron": {
		"domain": DOMAIN_MACHINERY,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.24, 0.24, 0.26, 1.0),
		"base_roughness": 0.62,
		"metallic_base": 0.85,
		"normal_depth": 0.90,
		"micro_uv_multiplier": 18.0,
		"micro_normal_depth": 0.48,
		"noise_profile": "cast_grain",
	},
	"machined_steel": {
		"domain": DOMAIN_MACHINERY,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.76, 0.78, 0.82, 1.0),
		"base_roughness": 0.22,
		"metallic_base": 1.0,
		"normal_depth": 0.42,
		"micro_uv_multiplier": 28.0,
		"micro_normal_depth": 0.30,
		"anisotropy_strength": 0.75,
		"noise_profile": "hair_strands",
	},
	"rusted_engine": {
		"domain": DOMAIN_MACHINERY,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.30, 0.28, 0.26, 1.0),
		"base_roughness": 0.62,
		"metallic_base": 0.85,
		"normal_depth": 1.05,
		"micro_uv_multiplier": 16.0,
		"micro_normal_depth": 0.55,
		"enable_directional_overlay": true,
		"overlay_color": Color(0.42, 0.20, 0.10, 1.0),
		"overlay_roughness": 0.92,
		"overlay_metallic": 0.0,
		"overlay_up_bias": 0.20,
		"noise_profile": "cast_grain",
	},
	"oil_slick_metal": {
		"domain": DOMAIN_MACHINERY,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.18, 0.20, 0.22, 1.0),
		"base_roughness": 0.08,
		"metallic_base": 0.90,
		"normal_depth": 0.45,
		"micro_uv_multiplier": 14.0,
		"micro_normal_depth": 0.25,
		"iridescence_strength": 0.28,
		"iridescence_tint": Color(0.24, 0.54, 0.72, 1.0),
		"clearcoat_base": 0.85,
		"noise_profile": "cast_grain",
	},

	# --- F. Supernatural Combat, Corruption, Runes & Phasing VFX ---
	"arcane_rune_corrupted": {
		"domain": DOMAIN_VFX_FLUID,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.16, 0.14, 0.22, 1.0),
		"base_roughness": 0.48,
		"metallic_base": 0.25,
		"normal_depth": 1.15,
		"micro_uv_multiplier": 12.0,
		"micro_normal_depth": 0.45,
		"edge_or_vein_emission": Color(0.32, 0.86, 1.0, 1.0),
		"emission_hdr_energy": 4.2,
		"state_vein_glow": 0.85,
		"noise_profile": "stone_coarse",
	},
	"shadow_dissolve": {
		"domain": DOMAIN_VFX_FLUID,
		"use_world_triplanar": false,
		"primary_albedo": Color(0.14, 0.12, 0.18, 1.0),
		"base_roughness": 0.55,
		"metallic_base": 0.15,
		"normal_depth": 0.95,
		"edge_or_vein_emission": Color(1.0, 0.36, 0.08, 1.0),
		"emission_hdr_energy": 4.8,
		"dissolve_edge_width": 0.09,
		"state_dissolve": 0.42,
		"noise_profile": "stone_coarse",
	},
}

const FLUID_PRESETS: Dictionary = {
	"fluid_water": {
		"domain": DOMAIN_VFX_FLUID,
		"shallow_color": Color(0.16, 0.64, 0.82, 0.72),
		"deep_color": Color(0.05, 0.22, 0.38, 0.90),
		"foam_or_crest_color": Color(0.86, 0.96, 1.0, 0.92),
		"emission_energy": 0.0,
		"uv_scale": 1.8,
		"flow_speed": 0.95,
		"wave_amplitude": 0.025,
		"base_roughness": 0.06,
		"metallic_base": 0.0,
		"base_alpha": 0.74,
		"foam_threshold": 0.66,
	},
	"fluid_molten_metal": {
		"domain": DOMAIN_VFX_FLUID,
		"shallow_color": Color(1.0, 0.56, 0.12, 1.0),
		"deep_color": Color(0.45, 0.09, 0.02, 1.0),
		"foam_or_crest_color": Color(1.0, 0.92, 0.42, 1.0),
		"emission_tint": Color(1.0, 0.44, 0.06, 1.0),
		"emission_energy": 3.8,
		"uv_scale": 1.5,
		"flow_speed": 0.55,
		"wave_amplitude": 0.012,
		"base_roughness": 0.22,
		"metallic_base": 0.18,
		"base_alpha": 0.98,
		"foam_threshold": 0.54,
	},
	"window_glass": {
		"domain": DOMAIN_ARCHITECTURE,
		"shallow_color": Color(0.62, 0.78, 0.88, 0.32),
		"deep_color": Color(0.20, 0.30, 0.42, 0.45),
		"foam_or_crest_color": Color(0.92, 0.96, 1.0, 0.55),
		"emission_energy": 0.0,
		"uv_scale": 1.0,
		"flow_speed": 0.0,
		"wave_amplitude": 0.0,
		"base_roughness": 0.04,
		"metallic_base": 0.15,
		"fresnel_power": 3.0,
		"fresnel_boost": 0.75,
		"base_alpha": 0.34,
		"foam_threshold": 0.92,
		"rim_pulse_speed": 0.0,
	},
	"energy_barrier": {
		"domain": DOMAIN_VFX_FLUID,
		"shallow_color": Color(0.22, 0.82, 1.0, 0.35),
		"deep_color": Color(0.08, 0.26, 0.65, 0.28),
		"foam_or_crest_color": Color(0.75, 0.97, 1.0, 0.90),
		"emission_tint": Color(0.22, 0.84, 1.0, 1.0),
		"emission_energy": 2.4,
		"uv_scale": 2.4,
		"flow_speed": 1.35,
		"wave_amplitude": 0.015,
		"base_roughness": 0.08,
		"metallic_base": 0.0,
		"fresnel_power": 2.4,
		"fresnel_boost": 0.90,
		"base_alpha": 0.36,
		"foam_threshold": 0.72,
	},
}


static func list_presets() -> Array[String]:
	var names: Array[String] = []
	for k in SOLID_PRESETS.keys():
		names.append(String(k))
	for k in FLUID_PRESETS.keys():
		names.append(String(k))
	names.sort()
	return names


static func has_preset(preset_name: String) -> bool:
	return SOLID_PRESETS.has(preset_name) or FLUID_PRESETS.has(preset_name)


static func is_fluid_preset(preset_name: String) -> bool:
	return FLUID_PRESETS.has(preset_name)


static func get_preset_spec(preset_name: String) -> Dictionary:
	if SOLID_PRESETS.has(preset_name):
		return (SOLID_PRESETS[preset_name] as Dictionary).duplicate(true)
	if FLUID_PRESETS.has(preset_name):
		return (FLUID_PRESETS[preset_name] as Dictionary).duplicate(true)
	return {}


## Packs R = Ambient Occlusion, G = Roughness Multiplier, B = Metallic/Thickness into a single ORM image.
static func pack_orm_image(ao_val: float, rough_val: float, metal_val: float, size: int = 8) -> Image:
	var s := clampi(size, 4, 256)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var col := Color(clampf(ao_val, 0.0, 1.0), clampf(rough_val, 0.0, 1.0), clampf(metal_val, 0.0, 1.0), 1.0)
	img.fill(col)
	return img


static func get_packed_orm_texture(ao_val: float, rough_val: float, metal_val: float) -> ImageTexture:
	var key := "%.2f_%.2f_%.2f" % [ao_val, rough_val, metal_val]
	if _orm_cache.has(key):
		return _orm_cache[key] as ImageTexture
	var tex := ImageTexture.create_from_image(pack_orm_image(ao_val, rough_val, metal_val, 8))
	_orm_cache[key] = tex
	return tex


static func get_procedural_noise_texture(profile: String, as_normal: bool = false, size: int = DEFAULT_NOISE_SIZE) -> NoiseTexture2D:
	var key := "%s_%s_%d" % [profile, "n" if as_normal else "r", size]
	if _tex_cache.has(key):
		return _tex_cache[key] as NoiseTexture2D

	var noise := FastNoiseLite.new()
	noise.seed = profile.hash() & 0x7FFFFFFF
	noise.fractal_octaves = 3
	match profile:
		"skin_pores", "cast_grain", "foliage_cells":
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
			noise.frequency = 0.09 if profile == "skin_pores" else 0.06
		"bark_ridged", "hair_strands", "fur_flow":
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.frequency = 0.055
			noise.domain_warp_enabled = true
			noise.domain_warp_amplitude = 6.0
		"reptile_scales", "feather_barbs", "fabric_weave":
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
			noise.cellular_distance_function = FastNoiseLite.DISTANCE_MANHATTAN if profile == "fabric_weave" else FastNoiseLite.DISTANCE_EUCLIDEAN
			noise.frequency = 0.08
		_:
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.frequency = 0.045

	var tex := NoiseTexture2D.new()
	tex.width = clampi(size, 32, 256)
	tex.height = clampi(size, 32, 256)
	tex.seamless = true
	tex.as_normal_map = as_normal
	if as_normal:
		tex.bump_strength = 4.5
	tex.noise = noise
	_tex_cache[key] = tex
	return tex


static func _get_neutral_white_texture() -> ImageTexture:
	var key := "_neutral_white"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## Returns a cached shared ShaderMaterial for the requested preset (pass opts for a unique override copy).
static func get_preset_material(preset_name: String, opts: Dictionary = {}) -> ShaderMaterial:
	var use_cache := opts.is_empty()
	if use_cache and _preset_cache.has(preset_name):
		return _preset_cache[preset_name] as ShaderMaterial

	var mat := ShaderMaterial.new()
	if FLUID_PRESETS.has(preset_name):
		mat.shader = OMNI_FLUID_SHADER
		var spec: Dictionary = FLUID_PRESETS[preset_name] as Dictionary
		mat.set_shader_parameter("normal_tex_a", get_procedural_noise_texture("fluid_a", true, DEFAULT_NOISE_SIZE))
		mat.set_shader_parameter("normal_tex_b", get_procedural_noise_texture("fluid_b", true, DEFAULT_NOISE_SIZE))
		mat.set_shader_parameter("noise_tex", get_procedural_noise_texture("fluid_mask", false, DEFAULT_NOISE_SIZE))
		for k in spec.keys():
			var ks := String(k)
			if ks != "domain":
				mat.set_shader_parameter(ks, spec[k])
		for k in opts.keys():
			mat.set_shader_parameter(String(k), opts[k])
	else:
		mat.shader = OMNI_SOLID_SHADER
		var spec_key := preset_name if SOLID_PRESETS.has(preset_name) else "masonry_stone"
		var spec: Dictionary = SOLID_PRESETS[spec_key] as Dictionary
		var prof := String(spec.get("noise_profile", "stone_coarse"))
		var tex_sz := VOXEL_NOISE_SIZE if float(spec.get("texel_grid_density", 0.0)) >= 16.0 else DEFAULT_NOISE_SIZE
		var base_metal := float(spec.get("metallic_base", 0.0))

		mat.set_shader_parameter("albedo_tex", _get_neutral_white_texture())
		mat.set_shader_parameter("normal_tex", get_procedural_noise_texture(prof, true, tex_sz))
		mat.set_shader_parameter("micro_normal_tex", get_procedural_noise_texture(prof + "_micro", true, tex_sz))
		mat.set_shader_parameter("macro_noise_tex", get_procedural_noise_texture("macro_" + prof, false, DEFAULT_NOISE_SIZE))
		mat.set_shader_parameter("orm_tex", get_packed_orm_texture(0.92, 0.50, 1.0 if base_metal > 0.01 else 0.75))

		for k in spec.keys():
			var ks := String(k)
			if ks != "domain" and ks != "noise_profile":
				mat.set_shader_parameter(ks, spec[k])
		for k in opts.keys():
			mat.set_shader_parameter(String(k), opts[k])

	if use_cache:
		_preset_cache[preset_name] = mat
	return mat


## Drives live combat/weather states cleanly on any omni_surface_master ShaderMaterial.
static func apply_state(
	mat: ShaderMaterial,
	wetness: float = -1.0,
	mud_grime: float = -1.0,
	dissolve: float = -1.0,
	vein_glow: float = -1.0
) -> void:
	if mat == null or mat.shader != OMNI_SOLID_SHADER:
		return
	if wetness >= 0.0:
		mat.set_shader_parameter("state_wetness", clampf(wetness, 0.0, 1.0))
	if mud_grime >= 0.0:
		mat.set_shader_parameter("state_mud_grime", clampf(mud_grime, 0.0, 1.0))
	if dissolve >= 0.0:
		mat.set_shader_parameter("state_dissolve", clampf(dissolve, 0.0, 1.0))
	if vein_glow >= 0.0:
		mat.set_shader_parameter("state_vein_glow", clampf(vein_glow, 0.0, 1.0))


## Recursively applies an OmniSurfaceLibrary preset onto all MeshInstance3D descendants of `node`.
static func apply_preset(node: Node, preset_name: String, opts: Dictionary = {}) -> int:
	if node == null or not has_preset(preset_name):
		return 0
	var mat := get_preset_material(preset_name, opts)
	var applied := 0
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
		applied += 1
	for child in node.get_children():
		applied += apply_preset(child, preset_name, opts)
	return applied


static func clear_caches() -> void:
	_preset_cache.clear()
	_tex_cache.clear()
	_orm_cache.clear()
