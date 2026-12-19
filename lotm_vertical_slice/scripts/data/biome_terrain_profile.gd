class_name BiomeTerrainProfile
extends Resource

## Typed terrain material & procedural noise profile replacing untyped BIOME_TERRAIN_PROFILES Dictionary .get() access.

@export var profile_name: String = "terrain_stone"
@export var albedo: Color = Color(0.5, 0.5, 0.5)
@export var ramp: Array[Color] = []
@export var noise_kind: String = "simplex"
@export var fractal_kind: String = "fbm"
@export var freq: float = 0.04
@export var octaves: int = 4
@export var macro_bump: float = 2.0
@export var normal_scale: float = 0.42
@export var roughness: float = 0.80
@export var metallic: float = 0.0
@export var specular: float = 0.50
@export var orm_r: float = 0.78
@export var orm_m: float = 0.02

static func from_dict(cfg: Dictionary) -> BiomeTerrainProfile:
	var p := BiomeTerrainProfile.new()
	p.profile_name = String(cfg.get("profile", "terrain_stone"))
	p.albedo = cfg.get("albedo", Color(0.5, 0.5, 0.5)) as Color
	var raw_ramp: Array = cfg.get("ramp", []) as Array
	for c in raw_ramp:
		p.ramp.append(c as Color)
	p.noise_kind = String(cfg.get("noise_kind", "simplex"))
	p.fractal_kind = String(cfg.get("fractal_kind", "fbm"))
	p.freq = float(cfg.get("freq", 0.04))
	p.octaves = int(cfg.get("octaves", 4))
	p.macro_bump = float(cfg.get("macro_bump", 2.0))
	p.normal_scale = float(cfg.get("normal_scale", 0.42))
	p.roughness = clampf(float(cfg.get("roughness", 0.80)), 0.08, 1.0)
	p.metallic = clampf(float(cfg.get("metallic", 0.0)), 0.0, 1.0)
	p.specular = clampf(float(cfg.get("specular", 0.50)), 0.0, 1.0)
	p.orm_r = maxf(float(cfg.get("orm_r", 0.78)), 0.08)
	p.orm_m = float(cfg.get("orm_m", 0.02))
	return p
