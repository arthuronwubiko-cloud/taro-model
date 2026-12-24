class_name MaterialFactory
extends RefCounted

## Procedural PBR Material & Seamless NoiseTexture2D Generator (8 GB RAM / GL Compatibility safe).
## Generates cached 256x256 seamless albedo, normal, and ORM textures via FastNoiseLite so zero
## missing file errors occur and no block, crop, Devil Fruit, grapple part, or stick uses flat colors.

static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func make_noise_texture(
	cache_key: String,
	seed_val: int,
	freq: float,
	as_normal: bool = false,
	noise_type: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
	size_px: int = 256,
	grad_colors: PackedColorArray = PackedColorArray()
) -> NoiseTexture2D:
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key] as NoiseTexture2D
	var fnl := FastNoiseLite.new()
	fnl.seed = seed_val
	fnl.frequency = freq
	fnl.noise_type = noise_type
	fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
	fnl.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = size_px
	tex.height = size_px
	tex.seamless = true
	tex.as_normal_map = as_normal
	tex.bump_strength = 6.5 if as_normal else 1.0
	tex.noise = fnl
	if not as_normal and grad_colors.size() >= 2:
		var g := Gradient.new()
		g.colors = grad_colors
		var offsets := PackedFloat32Array()
		for i in range(grad_colors.size()):
			offsets.append(float(i) / float(maxi(1, grad_colors.size() - 1)))
		g.offsets = offsets
		tex.color_ramp = g
	_tex_cache[cache_key] = tex
	return tex


static func make_pbr_metal(key: String, base_col: Color, rough: float, metal: float = 0.92, freq: float = 0.06, clearcoat: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = base_col
	m.roughness = clampf(rough, 0.04, 0.96)
	m.metallic = clampf(metal, 0.0, 1.0)
	m.normal_enabled = true
	m.normal_texture = make_noise_texture(key + "_nrm", hash(key), freq, true, FastNoiseLite.TYPE_PERLIN, 256)
	m.normal_scale = 0.65
	if clearcoat > 0.01:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.12
	_mat_cache[key] = m
	return m


static func make_braided_steel_rope_material() -> StandardMaterial3D:
	var key := "pbr_braided_steel_rope"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.34, 0.38)
	m.metallic = 0.88
	m.roughness = 0.36
	m.normal_enabled = true
	m.normal_texture = make_noise_texture(key + "_nrm", 7019, 0.18, true, FastNoiseLite.TYPE_CELLULAR, 256)
	m.normal_scale = 1.25
	m.uv1_scale = Vector3(2.0, 14.0, 1.0)
	_mat_cache[key] = m
	return m


static func make_swirled_fruit_material(fruit_id: String, primary: Color, secondary: Color) -> StandardMaterial3D:
	var key := "pbr_fruit_" + fruit_id
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = make_noise_texture(
		key + "_alb", hash(fruit_id), 0.075, false, FastNoiseLite.TYPE_CELLULAR, 256,
		PackedColorArray([primary.darkened(0.22), primary, secondary])
	)
	m.normal_enabled = true
	m.normal_texture = make_noise_texture(key + "_nrm", hash(fruit_id) + 17, 0.09, true, FastNoiseLite.TYPE_CELLULAR, 256)
	m.normal_scale = 1.1
	m.roughness = 0.34
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = 0.38
	m.rim_tint = 0.65
	m.backlight_enabled = true
	m.backlight = primary.lerp(secondary, 0.45) * 0.42
	_mat_cache[key] = m
	return m


static func make_harvest_foliage_material(key: String, base_col: Color, backlight_col: Color) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = base_col
	m.roughness = 0.72
	m.metallic = 0.0
	m.normal_enabled = true
	m.normal_texture = make_noise_texture(key + "_nrm", hash(key), 0.11, true, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 256)
	m.normal_scale = 0.55
	m.backlight_enabled = true
	m.backlight = backlight_col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = m
	return m


static func make_soft_touch_rubber_material(key: String, base_col: Color, rough: float = 0.62) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = base_col
	m.roughness = rough
	m.metallic = 0.0
	m.normal_enabled = true
	m.normal_texture = make_noise_texture(key + "_stipple", hash(key), 0.24, true, FastNoiseLite.TYPE_CELLULAR, 256)
	m.normal_scale = 0.75
	m.rim_enabled = true
	m.rim = 0.18
	_mat_cache[key] = m
	return m
