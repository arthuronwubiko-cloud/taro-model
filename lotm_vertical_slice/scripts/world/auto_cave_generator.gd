class_name AutoCaveGenerator
extends RefCounted

## Deterministic 3D Auto-Generating Cave Network (Cheese + Spaghetti + Noodle density fields).
## Automatically carves underground caverns, cliff-breaching tunnel entrances, geological strata
## (topsoil -> stone -> deep_slate -> basalt), local water aquifers, deep magma lakes, stalactites,
## bioluminescent fungal pockets, rich ore veins, monster lairs, and hidden Devil Fruit pedestals
## across infinite streamed chunks (8 GB RAM friendly via per-chunk caching & unloading).

const CHEESE_THRESHOLD: float = 0.44
const SPAGHETTI_BAND: float = 0.085
const NOODLE_BAND: float = 0.048

var world_seed: int = 1337
var _cheese_noise: FastNoiseLite
var _spaghetti_a: FastNoiseLite
var _spaghetti_b: FastNoiseLite
var _noodle_noise: FastNoiseLite
var _biome_noise: FastNoiseLite
var _generated_chunks: Dictionary = {} # Vector2i -> Array[Dictionary]


func _init(seed_val: int = 1337) -> void:
	configure(seed_val)


func configure(seed_val: int) -> void:
	world_seed = seed_val
	_generated_chunks.clear()

	_cheese_noise = FastNoiseLite.new()
	_cheese_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	_cheese_noise.seed = seed_val + 1103
	_cheese_noise.frequency = 0.022
	_cheese_noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB

	_spaghetti_a = FastNoiseLite.new()
	_spaghetti_a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_spaghetti_a.seed = seed_val + 2207
	_spaghetti_a.frequency = 0.028
	_spaghetti_a.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_spaghetti_a.fractal_octaves = 2

	_spaghetti_b = FastNoiseLite.new()
	_spaghetti_b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_spaghetti_b.seed = seed_val + 3313
	_spaghetti_b.frequency = 0.031
	_spaghetti_b.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_spaghetti_b.fractal_octaves = 2

	_noodle_noise = FastNoiseLite.new()
	_noodle_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noodle_noise.seed = seed_val + 4421
	_noodle_noise.frequency = 0.055

	_biome_noise = FastNoiseLite.new()
	_biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome_noise.seed = seed_val + 5501
	_biome_noise.frequency = 0.008


## Evaluates combined 3D Cheese + Spaghetti + Noodle cave density at world coordinates (x, y, z).
## Returns > 0.0 when carved air (cave chamber or tunnel), <= 0.0 when solid rock.
func sample_cave_density(pos: Vector3, surface_y: float) -> float:
	var depth: float = surface_y - pos.y
	if depth < 1.5:
		return -1.0
	var cheese: float = _cheese_noise.get_noise_3d(pos.x, pos.y * 1.35, pos.z)
	if cheese > CHEESE_THRESHOLD and depth > 4.0:
		return cheese - CHEESE_THRESHOLD
	var sa: float = absf(_spaghetti_a.get_noise_3d(pos.x, pos.y * 1.15, pos.z))
	var sb: float = absf(_spaghetti_b.get_noise_3d(pos.x + 137.0, pos.y * 1.15, pos.z - 91.0))
	var spag: float = maxf(sa, sb)
	if spag < SPAGHETTI_BAND:
		return SPAGHETTI_BAND - spag
	var nd: float = absf(_noodle_noise.get_noise_3d(pos.x, pos.y * 1.4, pos.z))
	if nd < NOODLE_BAND and depth > 6.0:
		return NOODLE_BAND - nd
	return -0.25


## Classifies geological rock stratum by depth below surface.
func get_stratum_at_depth(depth_m: float) -> String:
	if depth_m < 3.0:
		return "topsoil"
	if depth_m < 18.0:
		return "stone"
	if depth_m < 38.0:
		return "deep_slate"
	return "basalt"


## Deterministically auto-generates cave chambers, entrances, strata, aquifers/magma, ores, fungi,
## and hidden Devil Fruit pedestals for a streamed world chunk.
func generate_caves_for_chunk(cx: int, cz: int, chunk_size: float, height_fn: Callable, biome_name: String = "Emerald Whisperwoods") -> Array[Dictionary]:
	var key := Vector2i(cx, cz)
	if _generated_chunks.has(key):
		return _generated_chunks[key] as Array[Dictionary]

	var caves: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cx, cz, world_seed ^ 0x5A3C))

	# Never auto-spawn caves inside the central Dawnlight Hub safe plaza
	var center_x: float = (float(cx) + 0.5) * chunk_size
	var center_z: float = (float(cz) + 0.5) * chunk_size
	if Vector2(center_x, center_z).length() < 48.0:
		_generated_chunks[key] = caves
		return caves

	var surf_y: float = float(height_fn.call(center_x, center_z)) if height_fn.is_valid() else 2.0
	if surf_y < 1.2:
		_generated_chunks[key] = caves
		return caves

	# Evaluate 3D density across candidate depths in this chunk
	var sample_y: float = surf_y - rng.randf_range(5.0, 14.0)
	var density: float = sample_cave_density(Vector3(center_x, sample_y, center_z), surf_y)
	var should_carve: bool = (density > 0.0) or (rng.randf() < 0.28)
	if not should_carve:
		_generated_chunks[key] = caves
		return caves

	var cave_type: String = "cheese_cavern" if (density > 0.08 or rng.randf() < 0.45) else ("spaghetti_tunnel" if rng.randf() < 0.72 else "noodle_passage")
	var depth_m: float = surf_y - sample_y
	var stratum: String = get_stratum_at_depth(depth_m)
	var has_aquifer: bool = (depth_m >= 8.0 and depth_m < 24.0 and rng.randf() < 0.42)
	var has_magma_lake: bool = (depth_m >= 24.0 or (biome_name.contains("Ash") or biome_name.contains("Volcan"))) and rng.randf() < 0.45
	var has_biolum_fungi: bool = rng.randf() < 0.65
	var has_fruit_pedestal: bool = rng.randf() < 0.30
	var radius: float = rng.randf_range(5.5, 11.5) if cave_type == "cheese_cavern" else rng.randf_range(3.2, 6.2)

	var ores: Array[String] = ["Iron Ore", "Spirit Crystal"]
	if stratum == "deep_slate":
		ores.append("Astral Geode")
	elif stratum == "basalt":
		ores.append("Obsidian")
		ores.append("Sun-Gold")

	var cave_def: Dictionary = {
		"id": "auto_cave_%d_%d" % [cx, cz],
		"name": "%s %s" % [biome_name.split(" ")[0], "Cavern" if cave_type == "cheese_cavern" else "Tunnel"],
		"chunk": key,
		"cave_type": cave_type,
		"biome": biome_name,
		"stratum": stratum,
		"position": Vector3(center_x, surf_y, center_z),
		"chamber_y": sample_y,
		"depth_m": depth_m,
		"radius": radius,
		"stalactite_count": rng.randi_range(4, 14),
		"has_aquifer": has_aquifer,
		"has_magma_lake": has_magma_lake,
		"has_biolum_fungi": has_biolum_fungi,
		"has_fruit_pedestal": has_fruit_pedestal,
		"ores": ores,
		"ore_tier": ores[ores.size() - 1],
	}
	caves.append(cave_def)
	_generated_chunks[key] = caves
	return caves


## Frees cached cave metadata for unloaded distant chunks (8 GB RAM budget).
func unload_chunk(cx: int, cz: int) -> void:
	_generated_chunks.erase(Vector2i(cx, cz))


func get_cached_chunk_count() -> int:
	return _generated_chunks.size()
