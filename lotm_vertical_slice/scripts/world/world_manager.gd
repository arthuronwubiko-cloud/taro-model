class_name WorldManager
extends Node3D

## Open-World Endless-Chunk WorldManager (Legends of the Taros: The Day Has Come):
## - Seeded continent-scale world (FastNoiseLite, 11 biomes, 12 far towns, ruins, shrines & waygates)
## - Endless 24x24m chunk streaming around player/mount/vehicle with velocity + camera priority queue
## - Rolling hills, terraced cliff ledges, winding riverbeds & water strips, cavern pockets, ore veins
## - Seamless edge stitching: shared global noise, central-difference normals, 4m sculpted height deltas
## - 16x16 batched ZSTD RegionStore persistence + 2-tier Warm Mesh Cache for 8GB/HDD laptops
## - Harbor of Dawn Dock & Lighthouse + 40-minute Day/Night cycle

const CHUNK_SIZE := 24.0
const GLOBE_WRAP_RADIUS := 2000.0
const COAST_BASE_RADIUS := 1750.0
const DEFAULT_WORLD_SEED := 20261209
const MAX_WARM_MESH_CACHE_8GB := 32
const MAX_WARM_MESH_CACHE_STD := 64
const SLASH_ARC_SHADER := preload("res://assets/shaders/vfx_slash_arc.gdshader")
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const OCEAN_WATER_SHADER := preload("res://assets/shaders/ocean_water.gdshader")
const BOAT_CONTROLLER_SCRIPT := preload("res://scripts/entities/boat_controller.gd")
const HARBOR_SHIPWRIGHT_POS := Vector3(143.0, -0.8, 3.0)
const HARBOR_BOAT_SPAWN_POS := Vector3(154.0, -1.6, 10.0)
const MAX_SHADER_VFX_NODES := 16
const MAX_SHADER_VFX_NODES_8GB := 8
const TERRAIN_TEXTURE_ROOT := "res://assets/textures"
const TERRAIN_ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0) # #12141A
const BIOME_TERRAIN_PROFILES := {
	"Sunscorch Desert": {
		"profile": "terrain_sand",
		"albedo": Color(0.76, 0.56, 0.34),
		"ramp": [Color(0.76, 0.70, 0.62), Color(0.92, 0.88, 0.80), Color(1.00, 0.97, 0.90)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.026,
		"octaves": 3,
		"macro_bump": 1.8,
		"normal_scale": 0.38,
		"roughness": 0.80,
		"metallic": 0.0,
		"specular": 0.44,
		"orm_r": 0.841,
		"orm_m": 0.017
	},
	"Frostpeak Tundra": {
		"profile": "terrain_snow",
		"albedo": Color(0.76, 0.82, 0.88),
		"ramp": [Color(0.76, 0.82, 0.88), Color(0.80, 0.85, 0.90), Color(0.84, 0.88, 0.92)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.028,
		"octaves": 4,
		"macro_bump": 1.7,
		"normal_scale": 0.36,
		"roughness": 0.52,
		"metallic": 0.02,
		"specular": 0.56,
		"orm_r": 0.543,
		"orm_m": 0.034
	},
	"Obsidian Ashlands": {
		"profile": "terrain_ash",
		"albedo": Color(0.18, 0.16, 0.20),
		"ramp": [Color(0.72, 0.70, 0.76), Color(0.86, 0.83, 0.88), Color(1.00, 0.89, 0.83)],
		"noise_kind": "simplex",
		"fractal_kind": "ridged",
		"freq": 0.045,
		"octaves": 4,
		"macro_bump": 2.6,
		"normal_scale": 0.50,
		"roughness": 0.75,
		"metallic": 0.06,
		"specular": 0.50,
		"orm_r": 0.782,
		"orm_m": 0.092
	},
	"Azure Coast & Sea": {
		"profile": "terrain_sand",
		"albedo": Color(0.68, 0.62, 0.44),
		"ramp": [Color(0.74, 0.74, 0.70), Color(0.90, 0.89, 0.84), Color(1.00, 0.98, 0.92)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.030,
		"octaves": 3,
		"macro_bump": 1.8,
		"normal_scale": 0.38,
		"roughness": 0.74,
		"metallic": 0.0,
		"specular": 0.52,
		"orm_r": 0.841,
		"orm_m": 0.017
	},
	"Ironspire Metropolis": {
		"profile": "terrain_cobble",
		"albedo": Color(0.32, 0.34, 0.33),
		"ramp": [Color(0.74, 0.74, 0.76), Color(0.88, 0.88, 0.86), Color(0.98, 0.95, 0.88)],
		"noise_kind": "perlin",
		"fractal_kind": "fbm",
		"freq": 0.048,
		"octaves": 4,
		"macro_bump": 2.4,
		"normal_scale": 0.48,
		"roughness": 0.70,
		"metallic": 0.03,
		"specular": 0.52,
		"orm_r": 0.730,
		"orm_m": 0.041
	},
	"Verdant Heartlands": {
		"profile": "terrain_grass",
		"albedo": Color(0.32, 0.52, 0.24),
		"ramp": [Color(0.76, 0.80, 0.68), Color(0.90, 0.94, 0.82), Color(1.00, 0.98, 0.86)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.032,
		"octaves": 4,
		"macro_bump": 2.0,
		"normal_scale": 0.42,
		"roughness": 0.76,
		"metallic": 0.0,
		"specular": 0.46,
		"orm_r": 0.814,
		"orm_m": 0.017
	},
	"Mirrorlake Marshes": {
		"profile": "terrain_swamp",
		"albedo": Color(0.24, 0.40, 0.35),
		"ramp": [Color(0.70, 0.76, 0.72), Color(0.86, 0.92, 0.88), Color(0.98, 0.99, 0.94)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.038,
		"octaves": 4,
		"macro_bump": 2.0,
		"normal_scale": 0.40,
		"roughness": 0.58,
		"metallic": 0.02,
		"specular": 0.58,
		"orm_r": 0.642,
		"orm_m": 0.030
	},
	"Crimson Canyons": {
		"profile": "terrain_stone",
		"albedo": Color(0.62, 0.30, 0.20),
		"ramp": [Color(0.72, 0.65, 0.62), Color(0.88, 0.82, 0.78), Color(1.00, 0.93, 0.86)],
		"noise_kind": "simplex",
		"fractal_kind": "ridged",
		"freq": 0.044,
		"octaves": 4,
		"macro_bump": 2.8,
		"normal_scale": 0.52,
		"roughness": 0.76,
		"metallic": 0.02,
		"specular": 0.48,
		"orm_r": 0.794,
		"orm_m": 0.036
	},
	"Skyreach Peaks": {
		"profile": "terrain_stone",
		"albedo": Color(0.58, 0.60, 0.66),
		"ramp": [Color(0.72, 0.74, 0.78), Color(0.88, 0.90, 0.92), Color(0.99, 1.00, 1.00)],
		"noise_kind": "simplex",
		"fractal_kind": "ridged",
		"freq": 0.042,
		"octaves": 5,
		"macro_bump": 2.8,
		"normal_scale": 0.52,
		"roughness": 0.74,
		"metallic": 0.03,
		"specular": 0.50,
		"orm_r": 0.794,
		"orm_m": 0.036
	},
	"Starfall Plateau": {
		"profile": "terrain_crystal",
		"albedo": Color(0.36, 0.30, 0.54),
		"ramp": [Color(0.72, 0.70, 0.84), Color(0.88, 0.86, 0.96), Color(0.99, 0.96, 1.00)],
		"noise_kind": "cellular",
		"fractal_kind": "fbm",
		"freq": 0.052,
		"octaves": 3,
		"macro_bump": 2.5,
		"normal_scale": 0.48,
		"roughness": 0.28,
		"metallic": 0.18,
		"specular": 0.66,
		"orm_r": 0.290,
		"orm_m": 0.227
	},
	"Emerald Whisperwoods": {
		"profile": "terrain_grass",
		"albedo": Color(0.22, 0.39, 0.22),
		"ramp": [Color(0.72, 0.78, 0.68), Color(0.88, 0.92, 0.84), Color(1.00, 0.98, 0.88)],
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.036,
		"octaves": 4,
		"macro_bump": 2.2,
		"normal_scale": 0.44,
		"roughness": 0.77,
		"metallic": 0.0,
		"specular": 0.45,
		"orm_r": 0.814,
		"orm_m": 0.017
	}
}
const TOWN_DEFS := [
	{"id": "greenhollow", "name": "Greenhollow", "pos": Vector2(0, 520), "car": true},
	{"id": "mirrormoor", "name": "Mirrormoor", "pos": Vector2(-640, 20), "car": false},
	{"id": "whispers_end", "name": "Whisper's End", "pos": Vector2(-520, -520), "car": false},
	{"id": "cindergate", "name": "Cindergate", "pos": Vector2(20, -640), "car": false},
	{"id": "dunerest", "name": "Dunerest", "pos": Vector2(560, -520), "car": true},
	{"id": "cragmoor", "name": "Cragmoor", "pos": Vector2(520, 560), "car": true},
	{"id": "frosthaven", "name": "Frosthaven", "pos": Vector2(-540, 540), "car": true},
	{"id": "skyreach_hold", "name": "Skyreach Hold", "pos": Vector2(-1250, -30), "car": false},
	{"id": "starfall_rest", "name": "Starfall Rest", "pos": Vector2(880, 880), "car": false},
	{"id": "ashen_bastion", "name": "Ashen Bastion", "pos": Vector2(0, -1250), "car": false},
	{"id": "saltwind_cove", "name": "Saltwind Cove", "pos": Vector2(0, 1250), "car": false},
	{"id": "gulfside_landing", "name": "Gulfside Landing", "pos": Vector2(480, -260), "car": false}
]
const FAR_SHRINES := [
	{"name": "Greenhollow Standing Stone", "pos": Vector2(120, 380)},
	{"name": "Mirrormoor Reflection Altar", "pos": Vector2(-480, 210)},
	{"name": "Hollow Oak Monolith", "pos": Vector2(-380, -330)},
	{"name": "Cinderfall Obelisk", "pos": Vector2(-190, -520)},
	{"name": "Mirage Well Relic", "pos": Vector2(410, -380)},
	{"name": "Redstone Arch Shrine", "pos": Vector2(360, 420)},
	{"name": "Frostbound Cairn", "pos": Vector2(-410, 430)},
	{"name": "Skyreach Prayer Spire", "pos": Vector2(-1080, 120)},
	{"name": "Starfall Crater Shrine", "pos": Vector2(760, 760)},
	{"name": "Ashen Throne Fragment", "pos": Vector2(180, -1100)}
]
const ORE_DEFS := [
	{"kind": "Iron Ore Vein",       "material": "Iron Ingot",     "qty": 2, "gold": 8,  "color": Color(0.56, 0.59, 0.66), "emit": Color(0.28, 0.34, 0.44), "metallic": 0.78, "roughness": 0.38, "glow": 0.35, "target_height": 1.35, "glb": "res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Base.glb"},
	{"kind": "Spirit Crystal Node", "material": "Spirit Crystal", "qty": 1, "gold": 12, "color": Color(0.24, 0.84, 0.98), "emit": Color(0.26, 0.90, 1.0),  "metallic": 0.18, "roughness": 0.18, "glow": 1.15, "target_height": 1.65, "glb": "res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Cluster.glb"},
	{"kind": "Astral Geode",        "material": "Astral Essence", "qty": 1, "gold": 18, "color": Color(0.66, 0.34, 0.98), "emit": Color(0.72, 0.40, 1.0),  "metallic": 0.25, "roughness": 0.20, "glow": 1.25, "target_height": 1.75, "glb": "res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_ClusterSurrounded.glb"},
	{"kind": "Obsidian Deposit",    "material": "Stone Block",    "qty": 3, "gold": 10, "color": Color(0.16, 0.13, 0.22), "emit": Color(0.92, 0.38, 0.14), "metallic": 0.45, "roughness": 0.22, "glow": 0.95, "target_height": 1.45, "glb": "res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Small_02.glb"},
	{"kind": "Sun-Gold Ore Vein",   "material": "Iron Ingot",     "qty": 1, "gold": 28, "color": Color(0.96, 0.78, 0.22), "emit": Color(1.0, 0.82, 0.26),  "metallic": 0.88, "roughness": 0.24, "glow": 0.75, "target_height": 1.50, "glb": "res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Small_01.glb"}
]
const ORE_SATELLITE_GLBS := [
	"res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Small_03.glb",
	"res://assets/third_party/props/ores/pm-crystal-crossroads__Crystal_Small_04.glb"
]
const DAY_CYCLE_DURATION_SEC := 1200.0
const DAY_CYCLE_SECONDS := DAY_CYCLE_DURATION_SEC

signal chunk_built(coord: Vector2i, center: Vector3, biome: String)
signal chunk_explored(coord: Vector2i, color: Color)
signal world_seed_changed(new_seed: int)
signal placed_portal_changed()

var optimizer: LowSpecMemoryAndHDDOptimizer
var teleport_system: TeleportSystem
var settings_system: SettingsSystem
var weather_system: WeatherCrisisSystem = null
var sleep_system: SleepAndInsomniaSystem = null:
	set(value):
		sleep_system = value
		if sleep_system != null:
			AcademyAndArchitectureBuilder.register_dorm_beds_with_sleep_system(sleep_system)
		if creature_spawner != null and is_instance_valid(creature_spawner):
			creature_spawner.sleep_system = sleep_system
var creature_spawner: CreatureSpawningSystem = null
var world_seed: int = DEFAULT_WORLD_SEED
var region_store: ChunkRegionStore = null
var chunk_load_radius: int = 3
var chunk_mesh_grid_res: int = 24
var chunk_nodes: Dictionary = {} # Vector2i -> StaticBody3D
var chunk_lod_levels: Dictionary = {} # Vector2i -> int (0 near, 1 mid, 2 far)
var _chunk_border_sigs: Dictionary = {} # Vector2i -> int
var _pending_lod_upgrades: Array[Vector2i] = []
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var ocean_mesh: MeshInstance3D

var vehicles: Array[Dictionary] = [] # [{id, name, type: "car"|"ship", node}]
var npcs: Array[Dictionary] = []     # [{id, name, pos, node}]
var towns: Array[Dictionary] = []    # [{id, name, pos}]

const SHRINE_CELL_SIZE := 128.0

var active_pings: Array[Dictionary] = []
var pathway_shrines: Array[Dictionary] = []
var _shrine_grid: Dictionary = {} # Vector2i -> Array[Dictionary]
var _shrine_kd_idx: PackedInt32Array = PackedInt32Array()
var _shrine_kd_left: PackedInt32Array = PackedInt32Array()
var _shrine_kd_right: PackedInt32Array = PackedInt32Array()
var _shrine_kd_axis: PackedInt32Array = PackedInt32Array()
var _shrine_kd_px: PackedFloat32Array = PackedFloat32Array()
var _shrine_kd_py: PackedFloat32Array = PackedFloat32Array()
var _shrine_kd_pz: PackedFloat32Array = PackedFloat32Array()
var _shrine_kd_root: int = -1
var _label_budget_accum: float = 0.0
var _evicted_chunk_coords: Array[Vector2i] = []
var _active_shader_vfx_count: int = 0
var _vfx_pool: WorldVfxPool = null
var _weather_fx: WorldWeatherFx = null
var discovered_regions: Dictionary = {}

func _get_vfx_pool() -> WorldVfxPool:
	if _vfx_pool == null:
		_vfx_pool = WorldVfxPool.new(self)
	return _vfx_pool

func _get_weather_fx() -> WorldWeatherFx:
	if _weather_fx == null:
		_weather_fx = WorldWeatherFx.new(self)
	return _weather_fx

var time_of_day_sec: float = DAY_CYCLE_SECONDS * (9.5 / 24.0)
var wave_time: float = 0.0
var is_paused: bool = false
var last_player_chunk := Vector2i(99999, 99999)
var last_player_pos: Vector3 = Vector3.ZERO
var _last_focus_chunk := Vector2i(99999, 99999)
var _last_look_dir := Vector2.ZERO
var _suppress_chunk_built_signal: bool = false

var _warm_mesh_cache: Dictionary = {} # Variant key -> {"mesh": ArrayMesh, "shape": Shape3D, "rev": int, "res": int, "sig": int}
var _warm_cache_order: Array[Variant] = []
var _chunk_props: Dictionary = {} # Vector2i -> Array[Dictionary]
var _chunk_placed_nodes: Dictionary = {} # Vector2i -> Dictionary (obj_id -> Node3D)

var _terrain_shared_mat: StandardMaterial3D
var _terrain_shader_mat: ShaderMaterial = null
var _river_water_mat: StandardMaterial3D
var _ocean_shader_mat: ShaderMaterial = null
var _river_water_shader_mat: ShaderMaterial = null
var _biome_terrain_mats: Dictionary = {}
var _biome_terrain_shader_mats: Dictionary = {}
var _biome_terrain_base_state: Dictionary = {}
var _terrain_texture_cache: Dictionary = {}
var _weather_wetness: float = 0.0
var _weather_snow_cover: float = 0.0
var _pillar_mats: Dictionary = {}
var _ore_mats: Dictionary = {}
var _ore_packed_scenes: Dictionary = {}
var _ore_mesh: PrismMesh
var _unit_pillar_mesh: CylinderMesh
var _pine_trunk_mesh: CylinderMesh
var _pine_crown_mesh: CylinderMesh
var _pine_trunk_mat: StandardMaterial3D
var _pine_crown_mat: StandardMaterial3D
var _oak_canopy_mesh: SphereMesh
var _oak_canopy_mat: StandardMaterial3D
var _cactus_arm_mesh: CylinderMesh
var _cactus_cap_mesh: SphereMesh
var _basalt_hex_mesh: CylinderMesh
var _crystal_shard_mesh: CylinderMesh
var _reed_stalk_mesh: CylinderMesh
var _reed_head_mesh: CylinderMesh
var _boulder_chip_mesh: SphereMesh
var _prop_kit_mats: Dictionary = {}
var _ground_grass_mesh: ArrayMesh = null
var _ground_pebble_mesh: ArrayMesh = null
var _ground_cover_mat: ShaderMaterial = null
var _unit_boulder_mesh: SphereMesh
var _boulder_mat: StandardMaterial3D
var _block_mesh: BoxMesh
var _wall_mesh: BoxMesh
var _bed_mesh: BoxMesh
var _portal_mesh: TorusMesh
var _placed_mats: Dictionary = {}

var _continent_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _river_noise: FastNoiseLite
var _cavern_noise: FastNoiseLite
var _biome_warp_noise: FastNoiseLite
var _landmarks_root: Node3D = null
var _vfx_pool_root: Node3D = null
var _shader_vfx_pool: Array[Dictionary] = []
var _shader_vfx_quad: QuadMesh = null
var _shader_vfx_cursor: int = 0
var _spark_particles: Array[Dictionary] = []
var _weather_fx_root: Node3D = null
var _precip_particles: CPUParticles3D = null
var _wind_particles: CPUParticles3D = null
var _precip_streak_mesh: QuadMesh = null
var _precip_flake_mesh: QuadMesh = null
var _wind_streak_mesh: QuadMesh = null
var _precip_streak_mat: StandardMaterial3D = null
var _precip_flake_mat: StandardMaterial3D = null
var _wind_streak_mat: StandardMaterial3D = null
var _precip_soft_tex: GradientTexture2D = null

static func _clear_meshes_recursive(n: Node) -> void:
	NodeUtils.clear_meshes_recursive(n)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_meshes_recursive(self)

func _init() -> void:
	_ensure_creature_spawner()

func _enter_tree() -> void:
	_ensure_creature_spawner()

func _ready() -> void:
	_ensure_creature_spawner()

func _ensure_creature_spawner() -> CreatureSpawningSystem:
	if creature_spawner != null and is_instance_valid(creature_spawner):
		return creature_spawner
	creature_spawner = CreatureSpawningSystem.new()
	creature_spawner.name = "CreatureSpawningSystem"
	creature_spawner.sleep_system = sleep_system
	creature_spawner.register_town_streetlamps()
	add_child(creature_spawner)
	return creature_spawner

func setup(low_spec_optimizer: LowSpecMemoryAndHDDOptimizer, tp_sys: TeleportSystem = null, set_sys: SettingsSystem = null) -> void:
	_ensure_creature_spawner()
	optimizer = low_spec_optimizer
	if optimizer != null and not optimizer.chunk_evicted.is_connected(_on_optimizer_chunk_evicted):
		optimizer.chunk_evicted.connect(_on_optimizer_chunk_evicted)
	teleport_system = tp_sys
	settings_system = set_sys
	if settings_system:
		chunk_load_radius = clampi(settings_system.chunk_load_radius, 1, 6)
		if not settings_system.settings_changed.is_connected(refresh_weather_visuals):
			settings_system.settings_changed.connect(refresh_weather_visuals)
	region_store = ChunkRegionStore.new()
	region_store.configure(world_seed, "default")
	_init_noise_generators(world_seed)
	_ensure_shared_chunk_resources()
	_build_environment_and_sun()
	_build_ocean()
	_ensure_weather_particle_nodes()
	_landmarks_root = Node3D.new()
	_landmarks_root.name = "WorldLandmarks"
	add_child(_landmarks_root)
	_rebuild_landmarks()
	update_chunks_around(Vector3.ZERO)
	if is_inside_tree():
		BillboardLabelHelper.update_visibility_budget(_get_label_camera_pos(), _is_cutscene_or_creator_active(), get_tree())

func _exit_tree() -> void:
	if region_store != null:
		region_store.flush_all_dirty()

func _init_noise_generators(seed_val: int) -> void:
	_continent_noise = FastNoiseLite.new()
	_continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continent_noise.seed = seed_val
	_continent_noise.frequency = 0.0018
	_continent_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_continent_noise.fractal_octaves = 4

	_detail_noise = FastNoiseLite.new()
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.seed = seed_val + 1013
	_detail_noise.frequency = 0.016
	_detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_detail_noise.fractal_octaves = 3

	_river_noise = FastNoiseLite.new()
	_river_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_river_noise.seed = seed_val + 2027
	_river_noise.frequency = 0.0022
	_river_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_river_noise.fractal_octaves = 2

	_cavern_noise = FastNoiseLite.new()
	_cavern_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cavern_noise.seed = seed_val + 3049
	_cavern_noise.frequency = 0.014
	_cavern_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_cavern_noise.fractal_octaves = 2

	_biome_warp_noise = FastNoiseLite.new()
	_biome_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome_warp_noise.seed = seed_val + 4099
	_biome_warp_noise.frequency = 0.0025
	_biome_warp_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_biome_warp_noise.fractal_octaves = 2

const ODYSSEY_SANCTUARY_POS := Vector3(240.0, 0.0, -90.0)
var natural_caves: Array[Dictionary] = []
var auto_cave_generator: AutoCaveGenerator = null

func get_odyssey_sanctuary_position() -> Vector3:
	return ODYSSEY_SANCTUARY_POS + Vector3(0.0, 2.0, 0.0)

func get_natural_caves() -> Array[Dictionary]:
	return natural_caves

func is_position_in_cave(pos: Vector3) -> bool:
	for c_var in natural_caves:
		var c: Dictionary = c_var as Dictionary
		var cp: Vector3 = c.get("position", Vector3.ZERO) as Vector3
		var r: float = float(c.get("radius", 9.0))
		var dx := pos.x - cp.x
		var dz := pos.z - cp.z
		if (dx * dx + dz * dz) <= (r * r) and absf(pos.y - cp.y) <= r:
			return true
	return false

func _build_natural_caves() -> void:
	natural_caves.clear()
	auto_cave_generator = AutoCaveGenerator.new(world_seed)
	var templates := [
		{"id": "cave_emerald", "name": "Mossy Grotto", "biome": "Emerald Whisperwoods", "ore_tier": "Spirit Crystal", "dist": 98.0, "ang": 0.65, "radius": 8.5},
		{"id": "cave_obsidian", "name": "Ashen Vent Cavern", "biome": "Obsidian Ashlands", "ore_tier": "Obsidian", "dist": 106.0, "ang": 2.10, "radius": 9.5},
		{"id": "cave_astral", "name": "Astral Geode Hollow", "biome": "Mistvale Highlands", "ore_tier": "Astral Geode", "dist": 112.0, "ang": 3.45, "radius": 9.0},
		{"id": "cave_sungold", "name": "Sun-Gold Quarry", "biome": "Sunscorched Dunes", "ore_tier": "Sun-Gold", "dist": 100.0, "ang": 4.65, "radius": 8.0},
		{"id": "cave_frost", "name": "Glacier Crystal Cave", "biome": "Frostpeak Tundra", "ore_tier": "Spirit Crystal", "dist": 124.0, "ang": 5.55, "radius": 10.0},
		{"id": "cave_coastal", "name": "Tidecarved Sea Cave", "biome": "Amber Coast", "ore_tier": "Astral Geode", "dist": 108.0, "ang": 1.25, "radius": 8.5},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 7919
	for t_var in templates:
		var t: Dictionary = t_var as Dictionary
		var ang := float(t["ang"]) + rng.randf_range(-0.22, 0.22)
		var dist := float(t["dist"]) + rng.randf_range(-4.0, 10.0)
		var cx := cos(ang) * dist
		var cz := sin(ang) * dist
		var cy := get_terrain_height(cx, cz)
		var in_town_or_blocked := Vector2(cx, cz).length() < 92.0 or (cx >= 4.0 and cx <= 42.0 and cz >= 34.0 and cz <= 64.0) or not is_position_inside_building(Vector3(cx, cy + 1.0, cz), 14.0).is_empty()
		# Guarantee caves anchor on dry wilderness land outside Dawnlight Town & buildings (never over ocean or town mill!)
		if cy < 1.5 or in_town_or_blocked:
			var found_dry := false
			for probe_dist in [96.0, 108.0, 120.0, 134.0, 148.0, 162.0]:
				for ang_off in [0.0, 0.28, -0.28, 0.56, -0.56]:
					var pa := ang + float(ang_off)
					var px := cos(pa) * float(probe_dist)
					var pz := sin(pa) * float(probe_dist)
					var py := get_terrain_height(px, pz)
					if py >= 1.5 and Vector2(px, pz).length() >= 92.0 and is_position_inside_building(Vector3(px, py + 1.0, pz), 14.0).is_empty():
						if not (px >= 4.0 and px <= 42.0 and pz >= 34.0 and pz <= 64.0):
							cx = px
							cz = pz
							cy = py
							found_dry = true
							break
				if found_dry:
					break
			if not found_dry:
				cy = maxf(cy, 1.5)
		var cave_def := {
			"id": String(t["id"]),
			"name": String(t["name"]),
			"biome": String(t["biome"]),
			"ore_tier": String(t["ore_tier"]),
			"position": Vector3(cx, cy, cz),
			"radius": float(t["radius"]),
			"yaw_rad": ang + PI,
		}
		natural_caves.append(cave_def)
		WorldDressingHelper.build_natural_cave(cave_def, Callable(self, "_add_landmark_child"))
	# Auto-generate procedural 3D caves across surrounding infinite chunks
	for r_cx in range(-4, 5):
		for r_cz in range(-4, 5):
			stream_auto_caves_for_chunk(r_cx, r_cz)


func stream_auto_caves_for_chunk(cx: int, cz: int) -> Array[Dictionary]:
	if auto_cave_generator == null:
		auto_cave_generator = AutoCaveGenerator.new(world_seed)
	var bname: String = get_biome_at(float(cx) * CHUNK_SIZE, float(cz) * CHUNK_SIZE)
	var spawned: Array[Dictionary] = auto_cave_generator.generate_caves_for_chunk(cx, cz, CHUNK_SIZE, Callable(self, "get_terrain_height"), bname)
	for cd: Dictionary in spawned:
		natural_caves.append(cd)
	return spawned

var wilderness_landmarks: Array[Dictionary] = []

func get_wilderness_landmarks() -> Array[Dictionary]:
	return wilderness_landmarks

func _is_clear_for_wilderness_landmark(px: float, pz: float, py: float, placed: Array[Dictionary]) -> bool:
	if py < 1.4 or py > 34.0:
		return false
	if Vector2(px, pz).length() < 82.0:
		return false
	if not is_position_inside_building(Vector3(px, py + 1.0, pz), 12.0).is_empty():
		return false
	for cave_var in natural_caves:
		var cave: Dictionary = cave_var as Dictionary
		var cp: Vector3 = cave.get("position", Vector3.ZERO) as Vector3
		var cr: float = float(cave.get("radius", 9.0)) + 14.0
		if Vector2(px - cp.x, pz - cp.z).length() < cr:
			return false
	for lm in placed:
		var lp: Vector3 = lm.get("position", Vector3.ZERO) as Vector3
		if Vector2(px - lp.x, pz - lp.z).length() < 20.0:
			return false
	return true

func _build_wilderness_landmarks() -> void:
	wilderness_landmarks.clear()
	var templates := [
		{"id": "lm_whisper_arch",    "kind": "ruin_arch",       "dist": 92.0,  "ang": -2.35, "accent": Color(0.32, 0.86, 0.56)},
		{"id": "lm_heartland_marker","kind": "trail_waymarker", "dist": 88.0,  "ang": -1.55, "accent": Color(0.96, 0.78, 0.32)},
		{"id": "lm_sunscorch_mono",  "kind": "rune_monolith",   "dist": 106.0, "ang": -0.78, "accent": Color(1.00, 0.68, 0.24)},
		{"id": "lm_eastern_marker",  "kind": "trail_waymarker", "dist": 96.0,  "ang": -0.22, "accent": Color(0.36, 0.80, 0.96)},
		{"id": "lm_coast_arch",      "kind": "ruin_arch",       "dist": 102.0, "ang": 0.35,  "accent": Color(0.30, 0.76, 0.94)},
		{"id": "lm_canyon_mono",     "kind": "rune_monolith",   "dist": 114.0, "ang": 0.92,  "accent": Color(0.94, 0.42, 0.24)},
		{"id": "lm_south_marker",    "kind": "trail_waymarker", "dist": 90.0,  "ang": 1.62,  "accent": Color(0.92, 0.74, 0.34)},
		{"id": "lm_frost_arch",      "kind": "ruin_arch",       "dist": 112.0, "ang": 2.28,  "accent": Color(0.54, 0.86, 1.00)},
		{"id": "lm_marsh_mono",      "kind": "rune_monolith",   "dist": 104.0, "ang": 2.95,  "accent": Color(0.44, 0.92, 0.76)},
		{"id": "lm_west_marker",     "kind": "trail_waymarker", "dist": 94.0,  "ang": -2.85, "accent": Color(0.86, 0.34, 0.38)},
		{"id": "lm_ashland_mono",    "kind": "rune_monolith",   "dist": 134.0, "ang": -1.92, "accent": Color(0.84, 0.36, 0.98)},
		{"id": "lm_starfall_arch",   "kind": "ruin_arch",       "dist": 146.0, "ang": 1.24,  "accent": Color(0.72, 0.48, 1.00)},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 13337
	for t_var in templates:
		var t: Dictionary = t_var as Dictionary
		var kind: String = String(t["kind"])
		var accent: Color = t["accent"] as Color
		var base_ang: float = float(t["ang"]) + rng.randf_range(-0.14, 0.14)
		var base_dist: float = float(t["dist"]) + rng.randf_range(-4.0, 10.0)
		var chosen_x: float = cos(base_ang) * base_dist
		var chosen_z: float = sin(base_ang) * base_dist
		var chosen_y: float = get_terrain_height(chosen_x, chosen_z)
		var found: bool = _is_clear_for_wilderness_landmark(chosen_x, chosen_z, chosen_y, wilderness_landmarks)
		if not found:
			for probe_dist in [86.0, 98.0, 112.0, 128.0, 146.0, 166.0, 188.0]:
				for ang_off in [0.0, 0.18, -0.18, 0.38, -0.38, 0.62, -0.62, 0.90, -0.90]:
					var pa: float = base_ang + float(ang_off)
					var px: float = cos(pa) * float(probe_dist)
					var pz: float = sin(pa) * float(probe_dist)
					var py: float = get_terrain_height(px, pz)
					if _is_clear_for_wilderness_landmark(px, pz, py, wilderness_landmarks):
						chosen_x = px
						chosen_z = pz
						chosen_y = py
						found = true
						break
				if found:
					break
		if not found:
			continue
		var pos := Vector3(chosen_x, chosen_y, chosen_z)
		var yaw: float = atan2(-chosen_x, -chosen_z) + rng.randf_range(-0.35, 0.35)
		var node: Node3D = WorldDressingHelper.build_biome_landmark(kind, pos, yaw, accent, Callable(self, "_add_landmark_child"))
		wilderness_landmarks.append({
			"id": String(t["id"]),
			"kind": kind,
			"biome": get_biome_at(chosen_x, chosen_z),
			"position": pos,
			"yaw_rad": yaw,
			"accent": accent,
			"node": node,
		})

func _rebuild_landmarks() -> void:
	_build_hub_landmarks()
	WorldDressingHelper.build_dawnlight_plaza(self, Callable(self, "_add_landmark_child"))
	AcademyAndArchitectureBuilder.build_all(self, Callable(self, "_add_landmark_child"), sleep_system)
	WorldDressingHelper.build_harbor_pier_and_lighthouse(self, Callable(self, "_add_landmark_child"))
	WorldDressingHelper.build_tinkertown_district(self, Callable(self, "_add_landmark_child"))
	WorldDressingHelper.build_odyssey_sanctuary(self, Callable(self, "_add_landmark_child"), ODYSSEY_SANCTUARY_POS)
	_build_natural_caves()
	_build_wilderness_landmarks()
	_build_grapple_spires()
	_build_pathway_shrines()
	_build_astral_waygates()
	_build_boardable_cars_and_ships()
	_build_voiced_npcs()
	_build_far_towns()
	_register_stored_portals()

func get_accessible_buildings() -> Array[Dictionary]:
	return AcademyAndArchitectureBuilder.get_accessible_buildings()

func get_accessible_building(building_id: String) -> Dictionary:
	return AcademyAndArchitectureBuilder.get_accessible_building(building_id)

const WILD_CREATURE_TOWN_EXCLUSION_RADIUS: float = 76.0

func get_height_at(x: float, z: float) -> float:
	return get_terrain_height(x, z)

func enforce_wild_spawn_clearance(pos: Vector3, min_radius: float = WILD_CREATURE_TOWN_EXCLUSION_RADIUS) -> Vector3:
	var xz := Vector2(pos.x, pos.z)
	if xz.length() >= min_radius:
		return pos
	var dir: Vector2 = xz.normalized() if xz.length() > 0.01 else Vector2(-0.7071, -0.7071)
	var pushed: Vector2 = dir * min_radius
	return Vector3(pushed.x, pos.y, pushed.y)

func is_position_inside_building(world_pos: Vector3, margin: float = 0.0) -> Dictionary:
	return AcademyAndArchitectureBuilder.is_position_inside_building(world_pos, margin)

func _add_landmark_child(n: Node) -> void:
	if _landmarks_root != null and is_instance_valid(_landmarks_root):
		_landmarks_root.add_child(n)
	else:
		add_child(n)

func _register_stored_portals() -> void:
	if region_store == null or teleport_system == null:
		return
	for p in region_store.get_all_placed_of_type("portal"):
		var oid := String(p.get("id", ""))
		var pos_arr = p.get("pos", [])
		if not oid.is_empty() and pos_arr is Array and (pos_arr as Array).size() == 3:
			var a := pos_arr as Array
			var wp := Vector3(float(a[0]), float(a[1]), float(a[2]))
			var lbl := String(p.get("label", "Astral Portal (%s)" % get_region_name(wp)))
			teleport_system.register_waygate("portal_" + oid, lbl, wp, true, null)

func set_world_seed(new_seed: int, namespace_tag: String = "") -> void:
	if region_store != null:
		region_store.flush_all_dirty()
	world_seed = new_seed
	_init_noise_generators(world_seed)
	var ns := namespace_tag if not namespace_tag.is_empty() else (region_store.storage_namespace if region_store != null else "default")
	var custom_dir := region_store.base_dir_override if region_store != null else ""
	if region_store == null:
		region_store = ChunkRegionStore.new()
	region_store.configure(world_seed, ns, custom_dir)

	for coord in chunk_nodes.keys():
		var cnode: Node = chunk_nodes[coord]
		if is_instance_valid(cnode):
			_clear_meshes_recursive(cnode)
			cnode.queue_free()
	chunk_nodes.clear()
	chunk_lod_levels.clear()
	_chunk_border_sigs.clear()
	_pending_lod_upgrades.clear()
	_evicted_chunk_coords.clear()
	_warm_mesh_cache.clear()
	_warm_cache_order.clear()
	_chunk_props.clear()
	_chunk_placed_nodes.clear()
	if optimizer != null:
		optimizer.active_chunk_ring.clear()
		optimizer.pending_chunk_queue.clear()

	if teleport_system != null:
		var portal_ids: Array[String] = []
		for g in teleport_system.waygates:
			var gid := String(g["id"])
			if gid.begins_with("portal_"):
				portal_ids.append(gid)
		for pid in portal_ids:
			teleport_system.unregister_waygate(pid)

	if _landmarks_root != null and is_instance_valid(_landmarks_root):
		_clear_meshes_recursive(_landmarks_root)
		_landmarks_root.free()
	_landmarks_root = Node3D.new()
	_landmarks_root.name = "WorldLandmarks"
	add_child(_landmarks_root)
	_rebuild_landmarks()

	last_player_chunk = Vector2i(99999, 99999)
	_last_focus_chunk = Vector2i(99999, 99999)
	_last_look_dir = Vector2.ZERO
	update_chunks_around(Vector3.ZERO)
	if is_inside_tree():
		BillboardLabelHelper.update_visibility_budget(_get_label_camera_pos(), _is_cutscene_or_creator_active(), get_tree())
	world_seed_changed.emit(world_seed)
	placed_portal_changed.emit()

func _get_label_camera_pos() -> Vector3:
	if is_inside_tree() and get_viewport() != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and is_instance_valid(cam):
			return cam.global_position
	return last_player_pos + Vector3(0.0, 1.8, 0.0)

func _is_title_menu_active() -> bool:
	var p: Node = get_parent()
	if p != null:
		var hud = p.get("hud")
		if hud == null:
			hud = p.get_node_or_null("HUD")
		if hud != null and is_instance_valid(hud) and hud.get("game_started") != null:
			return not bool(hud.get("game_started"))
	return false

func _is_cutscene_or_creator_active() -> bool:
	if BillboardLabelHelper.is_global_suppressed():
		return true
	if _is_title_menu_active():
		return true
	var p: Node = get_parent()
	if p != null:
		var dlg = p.get("dialogue_system")
		if dlg != null and is_instance_valid(dlg) and bool(dlg.get("is_cutscene_active")):
			return true
		var ply = p.get("player")
		if ply != null and is_instance_valid(ply):
			var pcam = ply.get("preview_camera")
			if pcam is Camera3D and (pcam as Camera3D).current:
				return true
	return false

func _process_pending_lod_upgrades() -> void:
	if _pending_lod_upgrades.is_empty():
		return
	var coord: Vector2i = _pending_lod_upgrades.pop_front()
	if chunk_nodes.has(coord):
		_build_chunk_mesh(coord)

func _process(delta: float) -> void:
	if not is_paused:
		wave_time += delta
		if _is_title_menu_active():
			# Bright sunlit golden-morning panorama (~09:30 AM) while on Title/Menu/Creator/Loading
			time_of_day_sec = DAY_CYCLE_SECONDS * (9.5 / 24.0)
		else:
			time_of_day_sec = fmod(time_of_day_sec + delta, DAY_CYCLE_SECONDS)
			if sleep_system != null:
				sleep_system.tick_day_cycle(delta)
			if creature_spawner != null and is_instance_valid(creature_spawner):
				var sp_pos := _get_label_camera_pos()
				var sp_biome := get_biome_at(sp_pos.x, sp_pos.z)
				creature_spawner.tick_spawner(delta, sp_pos, time_of_day_sec, false, sp_biome)
		_update_day_night_lighting()
		_update_weather_particles(delta)
		_update_moored_ships_buoyancy()
		_update_npcs_articulation(delta)
	else:
		if _precip_particles != null and is_instance_valid(_precip_particles):
			_precip_particles.speed_scale = 0.0
		if _wind_particles != null and is_instance_valid(_wind_particles):
			_wind_particles.speed_scale = 0.0
	_update_active_vfx(delta)
	if optimizer != null:
		optimizer.process_hdd_budgeted_chunk_queue(_build_chunk_mesh)
		_process_pending_lod_upgrades()
		_prune_evicted_chunk_nodes()
	if is_inside_tree():
		_label_budget_accum += delta
		if _label_budget_accum >= 0.10:
			_label_budget_accum = 0.0
			BillboardLabelHelper.update_visibility_budget(_get_label_camera_pos(), _is_cutscene_or_creator_active(), get_tree())
	if region_store != null:
		region_store.tick_auto_flush(delta)

func get_time_string() -> String:
	var frac := time_of_day_sec / DAY_CYCLE_SECONDS
	var hours := int(frac * 24.0)
	var mins := int(fmod(frac * 24.0 * 60.0, 60.0))
	var phase := "Day" if (hours >= 6 and hours < 18) else "Night"
	return "%02d:%02d (%s)" % [hours, mins, phase]

func get_day_phase() -> String:
	return SleepAndInsomniaSystem.get_day_phase(time_of_day_sec)

func get_mob_spawn_rate_multiplier() -> float:
	if sleep_system != null:
		return sleep_system.get_mob_spawn_rate_multiplier()
	return SleepAndInsomniaSystem.BASE_SPAWN_RATE

func get_scaled_enemy_spawn_cap(base_cap: int = SleepAndInsomniaSystem.BASE_ENEMY_SPAWN_CAP) -> int:
	if sleep_system != null:
		return sleep_system.get_scaled_mob_cap(base_cap)
	return base_cap

func get_scaled_spawn_interval(base_interval: float = SleepAndInsomniaSystem.BASE_SPAWN_INTERVAL_SEC) -> float:
	if sleep_system != null:
		return sleep_system.get_scaled_spawn_interval(base_interval)
	return base_interval

func find_nearest_bed(world_pos: Vector3, max_dist: float = 4.5) -> Dictionary:
	if sleep_system != null:
		var reg_bed: Dictionary = sleep_system.find_nearest_bed(world_pos, max_dist)
		if not reg_bed.is_empty():
			return reg_bed
	for dbed in AcademyAndArchitectureBuilder.get_dorm_beds():
		var bpos: Vector3 = dbed.get("pos", Vector3.ZERO) as Vector3
		if world_pos.distance_to(bpos) <= max_dist:
			return dbed
	return find_nearest_placed_of_type(world_pos, "bed", max_dist)

func _coast_radius(angle: float) -> float:
	var n := _biome_warp_noise.get_noise_2d(cos(angle) * 420.0, sin(angle) * 420.0) if _biome_warp_noise != null else 0.0
	return COAST_BASE_RADIUS + sin(angle * 3.0 + 0.7) * 110.0 + cos(angle * 5.0 + 2.1) * 60.0 + n * 120.0

func _sector_index(x: float, z: float) -> int:
	var a := atan2(z, x)
	return int(floor((a + PI + PI / 8.0) / (PI / 4.0))) % 8

func get_biome_at(x: float, z: float) -> String:
	var dist := Vector2(x, z).length()
	if dist > _coast_radius(atan2(z, x)) - 90.0:
		return "Azure Coast & Sea"
	if x > 132.0 and absf(z) < 110.0:
		return "Azure Coast & Sea"
	if dist < 300.0:
		if dist < 34.0 or Vector2(x - 68.0, z - 54.0).length() < 32.0:
			return "Ironspire Metropolis"
		if z < -82.0:
			return "Obsidian Ashlands"
		if x > 32.0 and z < -12.0:
			return "Sunscorch Desert"
		if x < -28.0 and z > 18.0:
			return "Frostpeak Tundra"
		if x < 18.0 and z <= 18.0:
			return "Emerald Whisperwoods"
		return "Verdant Heartlands" if dist > 140.0 else "Azure Coast & Sea"
	var wx := x
	var wz := z
	if _biome_warp_noise != null:
		var warp_w := clampf((dist - 280.0) / 120.0, 0.0, 1.0)
		wx += _biome_warp_noise.get_noise_2d(x, z) * 95.0 * warp_w
		wz += _biome_warp_noise.get_noise_2d(x + 713.0, z - 419.0) * 95.0 * warp_w
	var sector := _sector_index(wx, wz)
	if Vector2(wx, wz).length() > 1350.0:
		return "Skyreach Peaks" if sector % 2 == 0 else "Starfall Plateau"
	match sector:
		0: return "Mirrorlake Marshes"
		1: return "Emerald Whisperwoods"
		2: return "Obsidian Ashlands"
		3: return "Sunscorch Desert"
		4: return "Crimson Canyons"
		5: return "Crimson Canyons"
		6: return "Verdant Heartlands"
		_: return "Frostpeak Tundra"

func get_region_name(pos: Vector3) -> String:
	var dist_sq := pos.x * pos.x + pos.z * pos.z
	if dist_sq < 784.0:
		return "Dawnlight Hub Plaza"
	if dist_sq > pow(_coast_radius(atan2(pos.z, pos.x)) + 20.0, 2.0):
		return "The Endless Sea"
	var dx_tt := pos.x - 68.0
	var dz_tt := pos.z - 54.0
	if dx_tt * dx_tt + dz_tt * dz_tt < 900.0:
		return "Tinkertown Clockwork District"
	if pos.x > 95.0 and absf(pos.z) < 65.0:
		return "Harbor of Dawn"
	for t in towns:
		var tp: Vector3 = t["pos"]
		var dx := pos.x - tp.x
		var dz := pos.z - tp.z
		if dx * dx + dz * dz < 1764.0:
			return String(t["name"])
	return get_biome_at(pos.x, pos.z)

func get_river_factor(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	var w := 0.0
	var river_dist := absf(x - 36.0 - sin(z * 0.04) * 8.0)
	if river_dist < 8.0 and dist < 700.0:
		w = maxf(w, clampf((8.0 - river_dist) / 8.0, 0.0, 1.0) * clampf((700.0 - dist) / 200.0, 0.0, 1.0))
	if _river_noise != null and dist > 90.0:
		var rn := absf(_river_noise.get_noise_2d(x, z))
		if rn < 0.055:
			var nr := clampf(1.0 - rn / 0.055, 0.0, 1.0) * clampf((dist - 90.0) / 80.0, 0.0, 1.0)
			w = maxf(w, nr)
	return w

func get_cavern_factor(x: float, z: float) -> float:
	if _cavern_noise == null:
		return 0.0
	var dist := Vector2(x, z).length()
	if dist < 60.0:
		return 0.0
	var cv := _cavern_noise.get_noise_2d(x, z)
	if cv <= 0.44:
		return 0.0
	return clampf((cv - 0.44) / 0.24, 0.0, 1.0) * clampf((dist - 60.0) / 40.0, 0.0, 1.0)

func _smoothstep01(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

func get_terrain_height(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	if dist < 24.0:
		return 0.0
	var hill := sin(x * 0.035) * cos(z * 0.035) * 6.5 + sin(x * 0.09 + z * 0.07) * 1.8
	# Gulf of the Harbor of Dawn: open water channel running east from the hub
	var gulf_w := clampf((x - 120.0) / 20.0, 0.0, 1.0) * clampf(1.0 - (absf(z) - 70.0) / 60.0, 0.0, 1.0)
	# Seeded continent-scale hills, cliff ledges, lakes & mountains
	var far_w := clampf((dist - 120.0) / 140.0, 0.0, 1.0)
	if far_w > 0.0:
		var cont := _continent_noise.get_noise_2d(x, z) if _continent_noise != null else 0.0
		var det := _detail_noise.get_noise_2d(x, z) if _detail_noise != null else 0.0
		var big := 8.5 + cont * 16.0 + det * 4.5
		# Smooth cliff ledges in outer highland/canyon/plateau bands
		if dist > 320.0:
			var step_h := 5.5
			var terraced := floorf(big / step_h) * step_h + _smoothstep01(fposmod(big, step_h) / step_h) * step_h
			var terrace_w := 0.55 if dist > 1100.0 else 0.28
			big = lerpf(big, terraced, terrace_w)
		# Ridged mountains near the outer continent rim
		if dist > 950.0:
			var ridge := 1.0 - absf(sin(x * 0.0063 - z * 0.0049) + cont * 0.45)
			big += ridge * ridge * 26.0 * clampf((dist - 950.0) / 320.0, 0.0, 1.0)
		hill += big * far_w * (1.0 - gulf_w)

	# Winding river valleys & cavernous ore pockets
	var river_w := get_river_factor(x, z)
	if river_w > 0.0:
		hill -= river_w * 4.4
	var cav_w := get_cavern_factor(x, z)
	if cav_w > 0.0 and river_w < 0.25 and gulf_w < 0.2:
		hill -= cav_w * 7.8

	if gulf_w > 0.0:
		hill -= gulf_w * clampf((dist - 132.0) * 0.16, 0.0, 14.0)
	# Coastline: smooth beach down into the Endless Sea bathymetry
	var cr := _coast_radius(atan2(z, x))
	var t := clampf((dist - (cr - 170.0)) / 170.0, 0.0, 1.0)
	if t > 0.0:
		hill = hill * (1.0 - t) - t * 18.0

	# Dawnlight Town & Dawnspire Academy dry stone-terrace plateau (radius 24m..66m, >= +1.6m dry ground)
	# Smoothly rises from 0.0m hub plaza (r=24m) to ~+1.75m campus terrace, then tapers into outer hills (r=66..86m).
	var rise_t := _smoothstep01((dist - 24.0) / 7.0)
	var terrace_h := (1.75 + clampf(hill * 0.05, -0.12, 0.22)) * rise_t
	var outer_t := _smoothstep01((dist - 66.0) / 20.0)
	var base_h := lerpf(terrace_h, hill, outer_t)
	if region_store != null:
		base_h += region_store.sample_height_delta(x, z)
	return base_h

func get_terrain_normal(x: float, z: float) -> Vector3:
	var eps := 1.0
	var hl := get_terrain_height(x - eps, z)
	var hr := get_terrain_height(x + eps, z)
	var hd := get_terrain_height(x, z - eps)
	var hu := get_terrain_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()

func get_terrain_vertex_color(x: float, y: float, z: float, normal: Vector3) -> Color:
	var biome := get_biome_at(x, z)
	var col := _biome_base_color(biome) * 0.40
	col += _biome_base_color(get_biome_at(x + 10.0, z)) * 0.15
	col += _biome_base_color(get_biome_at(x - 10.0, z)) * 0.15
	col += _biome_base_color(get_biome_at(x, z + 10.0)) * 0.15
	col += _biome_base_color(get_biome_at(x, z - 10.0)) * 0.15
	if _detail_noise != null:
		col = col.lightened(clampf(_detail_noise.get_noise_2d(x * 1.4, z * 1.4) * 0.08, 0.0, 0.08))
	if y < -0.2 or get_river_factor(x, z) > 0.48:
		col = col.lerp(Color(0.54, 0.50, 0.36), 0.72)
	elif get_cavern_factor(x, z) > 0.28:
		col = col.lerp(Color(0.20, 0.22, 0.25), 0.70)
	elif normal.y < 0.78:
		var rock := Color(0.42, 0.40, 0.38)
		if biome == "Sunscorch Desert" or biome == "Crimson Canyons":
			rock = Color(0.56, 0.30, 0.20)
		elif biome == "Obsidian Ashlands":
			rock = Color(0.14, 0.12, 0.16)
		col = col.lerp(rock, clampf((0.78 - normal.y) * 2.6, 0.0, 0.85))
	if y > 24.0:
		col = col.lerp(Color(0.76, 0.82, 0.88), clampf((y - 24.0) / 10.0, 0.0, 0.85))
	return col

func _biome_weight_vec(biome: String) -> Color:
	match biome:
		"Verdant Heartlands", "Emerald Whisperwoods", "Mirrorlake Marshes":
			return Color(1.0, 0.0, 0.0, 0.0)
		"Sunscorch Desert", "Azure Coast & Sea":
			return Color(0.0, 1.0, 0.0, 0.0)
		"Frostpeak Tundra":
			return Color(0.0, 0.0, 0.0, 1.0)
		_:
			return Color(0.0, 0.0, 1.0, 0.0)

func get_terrain_biome_weights(x: float, y: float, z: float) -> Color:
	var w: Color = _biome_weight_vec(get_biome_at(x, z)) * 0.40
	w += _biome_weight_vec(get_biome_at(x + 10.0, z)) * 0.15
	w += _biome_weight_vec(get_biome_at(x - 10.0, z)) * 0.15
	w += _biome_weight_vec(get_biome_at(x, z + 10.0)) * 0.15
	w += _biome_weight_vec(get_biome_at(x, z - 10.0)) * 0.15
	if y < -0.2 or get_river_factor(x, z) > 0.48:
		w = w.lerp(Color(0.0, 1.0, 0.0, 0.0), 0.72)
	elif get_cavern_factor(x, z) > 0.28:
		w = w.lerp(Color(0.0, 0.0, 1.0, 0.0), 0.70)
	if y > 24.0:
		w = w.lerp(Color(0.0, 0.0, 0.0, 1.0), clampf((y - 24.0) / 10.0, 0.0, 0.85))
	var sum: float = maxf(w.r + w.g + w.b + w.a, 0.0001)
	return Color(w.r / sum, w.g / sum, w.b / sum, w.a / sum)

func _sample_terrain_vertex_attrs(x: float, y: float, z: float, normal: Vector3) -> Dictionary:
	var b0 := get_biome_at(x, z)
	var b1 := get_biome_at(x + 10.0, z)
	var b2 := get_biome_at(x - 10.0, z)
	var b3 := get_biome_at(x, z + 10.0)
	var b4 := get_biome_at(x, z - 10.0)
	var col := _biome_base_color(b0) * 0.40 + _biome_base_color(b1) * 0.15 + _biome_base_color(b2) * 0.15 + _biome_base_color(b3) * 0.15 + _biome_base_color(b4) * 0.15
	var w: Color = _biome_weight_vec(b0) * 0.40 + _biome_weight_vec(b1) * 0.15 + _biome_weight_vec(b2) * 0.15 + _biome_weight_vec(b3) * 0.15 + _biome_weight_vec(b4) * 0.15
	if _detail_noise != null:
		col = col.lightened(clampf(_detail_noise.get_noise_2d(x * 1.4, z * 1.4) * 0.08, 0.0, 0.08))
	var is_water_bed := y < -0.2 or get_river_factor(x, z) > 0.48
	var is_cavern := false
	if not is_water_bed:
		is_cavern = get_cavern_factor(x, z) > 0.28
	if is_water_bed:
		col = col.lerp(Color(0.54, 0.50, 0.36), 0.72)
		w = w.lerp(Color(0.0, 1.0, 0.0, 0.0), 0.72)
	elif is_cavern:
		col = col.lerp(Color(0.20, 0.22, 0.25), 0.70)
		w = w.lerp(Color(0.0, 0.0, 1.0, 0.0), 0.70)
	elif normal.y < 0.78:
		var rock := Color(0.42, 0.40, 0.38)
		if b0 == "Sunscorch Desert" or b0 == "Crimson Canyons":
			rock = Color(0.56, 0.30, 0.20)
		elif b0 == "Obsidian Ashlands":
			rock = Color(0.14, 0.12, 0.16)
		col = col.lerp(rock, clampf((0.78 - normal.y) * 2.6, 0.0, 0.85))
	if y > 24.0:
		var snow_t := clampf((y - 24.0) / 10.0, 0.0, 0.85)
		col = col.lerp(Color(0.76, 0.82, 0.88), snow_t)
		w = w.lerp(Color(0.0, 0.0, 0.0, 1.0), snow_t)
	var sum: float = maxf(w.r + w.g + w.b + w.a, 0.0001)
	return {"color": col, "weights": Color(w.r / sum, w.g / sum, w.b / sum, w.a / sum)}

func _biome_base_color(biome: String) -> Color:
	match biome:
		"Sunscorch Desert": return Color(0.76, 0.56, 0.34)
		"Frostpeak Tundra": return Color(0.76, 0.82, 0.88)
		"Obsidian Ashlands": return Color(0.16, 0.14, 0.17)
		"Azure Coast & Sea": return Color(0.68, 0.62, 0.44)
		"Ironspire Metropolis": return Color(0.26, 0.31, 0.24)
		"Verdant Heartlands": return Color(0.30, 0.50, 0.22)
		"Mirrorlake Marshes": return Color(0.22, 0.38, 0.34)
		"Crimson Canyons": return Color(0.62, 0.30, 0.20)
		"Skyreach Peaks": return Color(0.58, 0.60, 0.66)
		"Starfall Plateau": return Color(0.34, 0.28, 0.50)
		_: return Color(0.20, 0.36, 0.20)

func sample_chunk_map_color(coord: Vector2i) -> Color:
	var cx := (float(coord.x) + 0.5) * CHUNK_SIZE
	var cz := (float(coord.y) + 0.5) * CHUNK_SIZE
	var h := get_terrain_height(cx, cz)
	if h < -1.8:
		return Color(0.08, 0.26, 0.46)
	var c := _biome_base_color(get_biome_at(cx, cz))
	if get_river_factor(cx, cz) > 0.5:
		return Color(0.16, 0.46, 0.68)
	var shade := clampf(h / 45.0, -0.18, 0.22)
	return c.lightened(shade) if shade >= 0.0 else c.darkened(-shade)

func world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK_SIZE), floori(pos.z / CHUNK_SIZE))

func _eval_gerstner_y(x: float, z: float, dir: Vector2, steep: float, wl: float, speed: float, t: float) -> float:
	var k: float = TAU / maxf(wl, 0.1)
	var c: float = sqrt(9.8 / k) * speed
	var d: Vector2 = dir.normalized()
	var f: float = k * (d.x * x + d.y * z - c * t)
	return (steep / k) * sin(f)

func get_ocean_wave_height(x: float, z: float) -> float:
	var amp: float = 0.38
	var y_off: float = 0.0
	y_off += _eval_gerstner_y(x, z, Vector2(0.86, 0.50), 0.015 * amp, 145.0, 0.95, wave_time)
	y_off += _eval_gerstner_y(x, z, Vector2(-0.55, 0.83), 0.008 * amp, 185.0, 1.15, wave_time)
	y_off += _eval_gerstner_y(x, z, Vector2(0.28, -0.96), 0.004 * amp, 240.0, 1.35, wave_time)
	return -2.2 + y_off

func wrap_globe_position(pos: Vector3) -> Vector3:
	var wrapped := pos
	if absf(wrapped.x) > GLOBE_WRAP_RADIUS:
		wrapped.x = -signf(wrapped.x) * (GLOBE_WRAP_RADIUS - 4.0)
	if absf(wrapped.z) > GLOBE_WRAP_RADIUS:
		wrapped.z = -signf(wrapped.z) * (GLOBE_WRAP_RADIUS - 4.0)
	return wrapped

func update_chunks_around(player_pos: Vector3, forward_xz: Vector2 = Vector2.ZERO, velocity_xz: Vector2 = Vector2.ZERO) -> void:
	last_player_pos = player_pos
	if optimizer == null:
		return
	if ocean_mesh != null:
		ocean_mesh.position.x = floorf(player_pos.x / 200.0) * 200.0
		ocean_mesh.position.z = floorf(player_pos.z / 200.0) * 200.0

	var force_refresh := (last_player_chunk.x == 99999)
	if force_refresh:
		_last_focus_chunk = Vector2i(99999, 99999)

	var player_chunk := world_to_chunk(player_pos)
	var player_chunk_changed := player_chunk != last_player_chunk
	var look_dir := forward_xz.normalized() if forward_xz.length_squared() > 0.001 else Vector2.ZERO
	var focus_chunk := player_chunk
	if velocity_xz.length() > 10.0:
		look_dir = velocity_xz.normalized()
		focus_chunk += Vector2i(int(round(look_dir.x)), int(round(look_dir.y)))

	# Ensure the chunk directly under the player/mount/vehicle is always present immediately
	if not chunk_nodes.has(player_chunk):
		last_player_chunk = player_chunk
		optimizer.build_chunk_immediate(player_chunk, _build_chunk_mesh)

	if player_chunk_changed:
		if region_store != null:
			for vx in range(-1, 2):
				for vz in range(-1, 2):
					var vc := Vector2i(player_chunk.x + vx, player_chunk.y + vz)
					var map_c := sample_chunk_map_color(vc)
					if region_store.mark_chunk_visited(vc, map_c):
						chunk_explored.emit(vc, map_c)
		last_player_chunk = player_chunk
		# Rebuild current chunk if LOD increased, and queue stale-LOD neighbors
		_build_chunk_mesh(player_chunk)
		for c_var in chunk_nodes.keys():
			var c_coord: Vector2i = c_var as Vector2i
			if int(chunk_lod_levels.get(c_coord, -1)) != get_chunk_lod_level(c_coord) or int(_chunk_border_sigs.get(c_coord, -1)) != _get_chunk_border_lod_signature(c_coord):
				if not _pending_lod_upgrades.has(c_coord):
					_pending_lod_upgrades.append(c_coord)

	var turned_while_pending := (not optimizer.pending_chunk_queue.is_empty() and look_dir.length_squared() > 0.01 and look_dir.dot(_last_look_dir) < 0.80)
	var need_requeue := force_refresh or (focus_chunk != _last_focus_chunk) or turned_while_pending
	if not need_requeue:
		var r_check := clampi(chunk_load_radius, 1, 6)
		var expected := mini((r_check * 2 + 1) * (r_check * 2 + 1), optimizer.get_max_active_chunks())
		if optimizer.pending_chunk_queue.is_empty() and optimizer.active_chunk_ring.size() < expected:
			need_requeue = true
	if not need_requeue:
		return

	_last_focus_chunk = focus_chunk
	_last_look_dir = look_dir

	var r := clampi(chunk_load_radius, 1, 6)
	var candidates: Array[Vector2i] = []
	candidates.append(player_chunk)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var c := Vector2i(focus_chunk.x + dx, focus_chunk.y + dz)
			if c != player_chunk:
				candidates.append(c)
	optimizer.queue_chunks_prioritized(candidates, focus_chunk, look_dir)

func _shrine_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(floori(world_pos.x / SHRINE_CELL_SIZE), floori(world_pos.z / SHRINE_CELL_SIZE))

func _build_shrine_kd_recursive(indices: Array[int], depth: int) -> int:
	if indices.is_empty():
		return -1
	var axis := depth & 1
	indices.sort_custom(func(a: int, b: int) -> bool:
		var pa: Vector3 = (pathway_shrines[a] as Dictionary)["pos"] as Vector3
		var pb: Vector3 = (pathway_shrines[b] as Dictionary)["pos"] as Vector3
		return (pa.x < pb.x) if axis == 0 else (pa.z < pb.z)
	)
	var mid := indices.size() >> 1
	var sidx := indices[mid]
	var sp: Vector3 = (pathway_shrines[sidx] as Dictionary)["pos"] as Vector3
	var node_id := _shrine_kd_idx.size()
	_shrine_kd_idx.append(sidx)
	_shrine_kd_axis.append(axis)
	_shrine_kd_px.append(sp.x)
	_shrine_kd_py.append(sp.y)
	_shrine_kd_pz.append(sp.z)
	_shrine_kd_left.append(-1)
	_shrine_kd_right.append(-1)
	var left_slice: Array[int] = indices.slice(0, mid)
	var right_slice: Array[int] = indices.slice(mid + 1)
	_shrine_kd_left[node_id] = _build_shrine_kd_recursive(left_slice, depth + 1)
	_shrine_kd_right[node_id] = _build_shrine_kd_recursive(right_slice, depth + 1)
	return node_id

func _rebuild_shrine_spatial_grid() -> void:
	_shrine_grid.clear()
	_shrine_kd_idx.clear()
	_shrine_kd_left.clear()
	_shrine_kd_right.clear()
	_shrine_kd_axis.clear()
	_shrine_kd_px.clear()
	_shrine_kd_py.clear()
	_shrine_kd_pz.clear()
	_shrine_kd_root = -1
	var indices: Array[int] = []
	for i in range(pathway_shrines.size()):
		var sh = pathway_shrines[i]
		if not (sh is Dictionary):
			continue
		indices.append(i)
		var sp: Vector3 = (sh as Dictionary).get("pos", Vector3.ZERO) as Vector3
		var cell := _shrine_cell(sp)
		if not _shrine_grid.has(cell):
			_shrine_grid[cell] = []
		(_shrine_grid[cell] as Array).append(sh)
	if not indices.is_empty():
		_shrine_kd_root = _build_shrine_kd_recursive(indices, 0)

func find_nearest_shrine(from_pos: Vector3, max_dist: float = INF) -> Dictionary:
	if pathway_shrines.is_empty():
		return {}
	if _shrine_kd_root < 0:
		_rebuild_shrine_spatial_grid()
	if _shrine_kd_root < 0:
		return {}
	var best_sq := INF if is_inf(max_dist) else (max_dist * max_dist)
	var best_sidx := -1
	var fx := from_pos.x
	var fy := from_pos.y
	var fz := from_pos.z
	var stack: Array[int] = [_shrine_kd_root]
	while not stack.is_empty():
		var nid: int = stack.pop_back()
		var dx := fx - _shrine_kd_px[nid]
		var dy := fy - _shrine_kd_py[nid]
		var dz := fz - _shrine_kd_pz[nid]
		var d_sq := dx * dx + dy * dy + dz * dz
		if d_sq < best_sq:
			best_sq = d_sq
			best_sidx = _shrine_kd_idx[nid]
		var axis := _shrine_kd_axis[nid]
		var diff := dx if axis == 0 else dz
		var near_c := _shrine_kd_left[nid] if diff < 0.0 else _shrine_kd_right[nid]
		var far_c := _shrine_kd_right[nid] if diff < 0.0 else _shrine_kd_left[nid]
		if far_c >= 0 and diff * diff < best_sq:
			stack.append(far_c)
		if near_c >= 0:
			stack.append(near_c)
	if best_sidx < 0:
		return {}
	var out: Dictionary = pathway_shrines[best_sidx] as Dictionary
	if not is_inf(max_dist) and max_dist <= 6.0:
		if sqrt(best_sq) > float(out.get("range", max_dist)):
			return {}
	return out

func get_nearest_shrine_hint(from_pos: Vector3) -> String:
	var best := find_nearest_shrine(from_pos)
	if best.is_empty():
		return ""
	var best_dist := from_pos.distance_to(best["pos"] as Vector3)
	return "Nearest Shrine: %s (%.0fm)" % [String(best["label"]), best_dist]

func _ensure_shader_vfx_pool() -> void:
	_get_vfx_pool().ensure_shader_vfx_pool()

func _acquire_shader_vfx_entry() -> Dictionary:
	return _get_vfx_pool().acquire_shader_vfx_entry()

func _update_active_vfx(delta: float) -> void:
	_get_vfx_pool().update_active_vfx(delta)

func _align_basis_to_normal(normal: Vector3) -> Basis:
	return WorldVfxPool.align_basis_to_normal(normal)

func spawn_vfx_burst(world_pos: Vector3, tint: Color, radius: float = 0.65, is_major: bool = false, contact_normal: Vector3 = Vector3.UP, include_extras: bool = true) -> void:
	_get_vfx_pool().spawn_vfx_burst(world_pos, tint, radius, is_major, contact_normal, include_extras)

func spawn_directional_sparks(
	world_pos: Vector3,
	dir_normal: Vector3,
	primary_tint: Color,
	secondary_tint: Color,
	count: int = 4,
	radius: float = 0.34,
	speed: float = 7.2,
	is_major: bool = false
) -> void:
	_get_vfx_pool().spawn_directional_sparks(world_pos, dir_normal, primary_tint, secondary_tint, count, radius, speed, is_major)

func spawn_slash_arc_vfx(
	origin: Vector3,
	basis_rot: Basis,
	core_col: Color,
	trail_col: Color,
	arc_radius: float = 2.0,
	thickness: float = 0.28,
	arc_angle_rad: float = 2.45,
	duration: float = 0.18,
	flip_sweep: bool = false,
	hdr_glow: float = 2.2
) -> void:
	_get_vfx_pool().spawn_slash_arc_vfx(origin, basis_rot, core_col, trail_col, arc_radius, thickness, arc_angle_rad, duration, flip_sweep, hdr_glow)

func spawn_shockwave_ring(
	world_pos: Vector3,
	tint: Color,
	max_radius: float = 2.6,
	duration: float = 0.26,
	normal: Vector3 = Vector3.UP,
	core_col: Color = Color(0.918, 0.878, 0.800),
	hdr_glow: float = 2.3
) -> void:
	_get_vfx_pool().spawn_shockwave_ring(world_pos, tint, max_radius, duration, normal, core_col, hdr_glow)

func spawn_holographic_ping(world_pos: Vector3, label_text: String = "PING") -> void:
	_get_vfx_pool().spawn_holographic_ping(world_pos, label_text)

func _build_environment_and_sun() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.shadow_enabled = true
	sun_light.light_energy = 1.25
	add_child(sun_light)

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var hdri_sky_mat: ShaderMaterial = WorldDressingHelper.build_hdri_sky_material()
	if hdri_sky_mat != null:
		sky.sky_material = hdri_sky_mat
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.16, 0.26, 0.44)
		sky_mat.sky_horizon_color = Color(0.68, 0.58, 0.48)
		sky_mat.ground_bottom_color = Color(0.12, 0.14, 0.16)
		sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.74, 0.68)
	env.fog_density = 0.0019
	env.fog_sky_affect = 0.35
	ToonMaterialLibrary.apply_environment_preset(env, "balanced")
	world_env.environment = env
	add_child(world_env)

func refresh_weather_visuals() -> void:
	_update_day_night_lighting()
	_update_weather_particles(0.0)

func _update_day_night_lighting() -> void:
	if sun_light == null:
		return
	var frac: float = time_of_day_sec / DAY_CYCLE_SECONDS
	var angle: float = frac * TAU - PI * 0.5
	sun_light.rotation.x = -clampf(sin(angle), -0.25, 1.0) * 1.35 - 0.15
	sun_light.rotation.y = frac * TAU
	var daylight: float = clampf(sin(angle) * 1.4, 0.0, 1.0)
	var dawn_factor: float = clampf(1.0 - absf(daylight - 0.32) * 3.2, 0.0, 1.0)
	var base_sun_energy: float = lerpf(0.24, 1.38, daylight)
	var base_sun_color: Color = Color(0.45, 0.55, 0.85).lerp(Color(1.0, 0.95, 0.84), daylight)
	var base_sky_top: Color = Color(0.05, 0.07, 0.14).lerp(Color(0.18, 0.30, 0.48), daylight)
	var base_sky_horizon: Color = Color(0.14, 0.15, 0.24).lerp(Color(0.74, 0.64, 0.52), daylight)
	# Subtle warm sunlit atmospheric horizon mist in daytime & golden hour (GL Compatibility safe)
	var day_mist_col: Color = Color(0.76, 0.74, 0.68).lerp(Color(0.84, 0.72, 0.58), dawn_factor * 0.55)
	var base_fog_color: Color = Color(0.13, 0.16, 0.25).lerp(day_mist_col, daylight)
	var base_fog_density: float = clampf(1.55 / maxf(settings_system.render_distance, 150.0), 0.0008, 0.008) if settings_system != null else 0.0019

	var sun_energy_mult: float = 1.0
	var sun_tint: Color = base_sun_color
	var sun_tint_blend: float = 0.0
	var sky_top_tint: Color = base_sky_top
	var sky_horizon_tint: Color = base_sky_horizon
	var sky_blend: float = 0.0
	var w_fog_color: Color = base_fog_color
	var w_fog_blend: float = 0.0
	var w_fog_density_mult: float = 1.0
	var flash: float = 0.0
	var flash_col: Color = Color(0.85, 0.92, 1.0)

	if weather_system != null and not _is_title_menu_active():
		var atmos: Dictionary = weather_system.get_atmosphere_state()
		sun_energy_mult = float(atmos.get("sun_energy_mult", 1.0))
		sun_tint = atmos.get("sun_color_tint", base_sun_color) as Color
		sun_tint_blend = clampf(float(atmos.get("sun_tint_blend", 0.0)), 0.0, 1.0)
		sky_top_tint = atmos.get("sky_top_tint", base_sky_top) as Color
		sky_horizon_tint = atmos.get("sky_horizon_tint", base_sky_horizon) as Color
		sky_blend = clampf(float(atmos.get("sky_blend", 0.0)), 0.0, 1.0)
		w_fog_color = atmos.get("fog_color", base_fog_color) as Color
		w_fog_blend = clampf(float(atmos.get("fog_blend", 0.0)), 0.0, 1.0)
		w_fog_density_mult = maxf(0.1, float(atmos.get("fog_density_mult", 1.0)))
		flash_col = atmos.get("lightning_color", flash_col) as Color
		var reduced_motion_on: bool = settings_system != null and settings_system.reduced_motion
		if not reduced_motion_on:
			flash = clampf(float(atmos.get("lightning_flash", 0.0)), 0.0, 1.0)

	sun_light.light_energy = base_sun_energy * sun_energy_mult + flash * 1.45
	sun_light.light_color = base_sun_color.lerp(sun_tint, sun_tint_blend).lerp(flash_col, clampf(flash * 0.75, 0.0, 0.85))

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		var eff_horizon: Color = base_sky_horizon.lerp(sky_horizon_tint, sky_blend).lerp(flash_col, clampf(flash * 0.55, 0.0, 0.60))
		if env.sky != null and env.sky.sky_material is ShaderMaterial:
			var sun_dir: Vector3 = sun_light.global_transform.basis.z if sun_light.is_inside_tree() else Vector3(cos(angle), sin(angle), -0.35).normalized()
			WorldDressingHelper.update_hdri_sky(
				env.sky.sky_material as ShaderMaterial,
				daylight,
				dawn_factor,
				sky_blend,
				flash,
				sun_dir,
				eff_horizon
			)
		elif env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = base_sky_top.lerp(sky_top_tint, sky_blend).lerp(flash_col, clampf(flash * 0.45, 0.0, 0.50))
			sky_mat.sky_horizon_color = eff_horizon
		env.ambient_light_energy = lerpf(0.48, 0.34, sky_blend * 0.55) + flash * 0.25
		var allow_fog: bool = (settings_system == null) or (settings_system.fog_enabled and settings_system.power_mode != "Low Power Mode")
		env.fog_enabled = allow_fog
		if allow_fog:
			env.fog_light_color = base_fog_color.lerp(w_fog_color, w_fog_blend).lerp(flash_col, clampf(flash * 0.40, 0.0, 0.45))
			env.fog_density = clampf(base_fog_density * w_fog_density_mult, 0.0008, 0.035)
			env.fog_sky_affect = lerpf(0.35, 0.62, sky_blend)
	if is_inside_tree() and get_tree() != null:
		var practical_mul: float = lerpf(1.25, 0.45, daylight)
		for pl_node in get_tree().get_nodes_in_group("taros_practical_light"):
			if pl_node is OmniLight3D and is_instance_valid(pl_node):
				var pl: OmniLight3D = pl_node as OmniLight3D
				var base_e: float = float(pl.get_meta("base_energy", pl.light_energy))
				pl.light_energy = base_e * practical_mul
	var sky_refl: Color = base_sky_horizon.lerp(sky_horizon_tint, sky_blend).lerp(flash_col, clampf(flash * 0.45, 0.0, 0.55))
	if _ocean_shader_mat != null:
		_ocean_shader_mat.set_shader_parameter("sky_reflect_color", sky_refl)
	if _river_water_shader_mat != null:
		_river_water_shader_mat.set_shader_parameter("sky_reflect_color", sky_refl)

func compute_weather_particle_budget(base_count: int) -> int:
	return _get_weather_fx().compute_weather_particle_budget(base_count)

func get_weather_particle_budget() -> Dictionary:
	return _get_weather_fx().get_weather_particle_budget()

func _ensure_weather_particle_nodes() -> void:
	_get_weather_fx().ensure_weather_particle_nodes()

func _resolve_weather_anchor_position() -> Vector3:
	return _get_weather_fx().resolve_weather_anchor_position()

func _update_weather_particles(delta: float) -> void:
	_get_weather_fx().update_weather_particles(delta)

func _build_ocean() -> void:
	_ensure_shared_chunk_resources()
	ocean_mesh = MeshInstance3D.new()
	ocean_mesh.name = "SeamlessGlobeOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000.0, 6000.0)
	var subdiv: int = 96 if (optimizer != null and optimizer.is_8gb_hdd_profile_active) else 144
	plane.subdivide_width = subdiv
	plane.subdivide_depth = subdiv
	ocean_mesh.mesh = plane
	ocean_mesh.position.y = -2.2
	ocean_mesh.material_override = _ocean_shader_mat
	add_child(ocean_mesh)

func _get_chunk_border_neighbor_grids(coord: Vector2i) -> Array[int]:
	var g_left: int = get_chunk_grid_resolution(coord + Vector2i(-1, 0))
	var g_right: int = get_chunk_grid_resolution(coord + Vector2i(1, 0))
	var g_top: int = get_chunk_grid_resolution(coord + Vector2i(0, -1))
	var g_bottom: int = get_chunk_grid_resolution(coord + Vector2i(0, 1))
	return [g_left, g_right, g_top, g_bottom]

func _get_chunk_border_ratios(coord: Vector2i, grid: int) -> Array[int]:
	var nbs: Array[int] = _get_chunk_border_neighbor_grids(coord)
	var r_left: int = (grid / nbs[0]) if (nbs[0] < grid and grid % nbs[0] == 0) else 1
	var r_right: int = (grid / nbs[1]) if (nbs[1] < grid and grid % nbs[1] == 0) else 1
	var r_top: int = (grid / nbs[2]) if (nbs[2] < grid and grid % nbs[2] == 0) else 1
	var r_bottom: int = (grid / nbs[3]) if (nbs[3] < grid and grid % nbs[3] == 0) else 1
	return [r_left, r_right, r_top, r_bottom]

func _get_chunk_border_lod_signature(coord: Vector2i) -> int:
	var grid: int = get_chunk_grid_resolution(coord)
	var nbs: Array[int] = _get_chunk_border_neighbor_grids(coord)
	var b_left: int = mini(grid, nbs[0])
	var b_right: int = mini(grid, nbs[1])
	var b_top: int = mini(grid, nbs[2])
	var b_bottom: int = mini(grid, nbs[3])
	return b_left | (b_right << 5) | (b_top << 10) | (b_bottom << 15)

func _get_cached_chunk_geometry(coord: Vector2i, res: int, border_sig: int) -> Dictionary:
	var h_rev := region_store.get_height_revision(coord) if region_store != null else 0
	var key := "%d,%d|%d|%d" % [coord.x, coord.y, res, border_sig]
	if _warm_mesh_cache.has(key):
		var entry: Dictionary = _warm_mesh_cache[key] as Dictionary
		if int(entry["rev"]) == h_rev and int(entry["res"]) == res:
			_warm_cache_order.erase(key)
			_warm_cache_order.append(key)
			return entry
	return {}

func _store_cached_chunk_geometry(coord: Vector2i, arr_mesh: ArrayMesh, shape: Shape3D, res: int, border_sig: int) -> void:
	var h_rev := region_store.get_height_revision(coord) if region_store != null else 0
	var key := "%d,%d|%d|%d" % [coord.x, coord.y, res, border_sig]
	_warm_mesh_cache[key] = {"mesh": arr_mesh, "shape": shape, "rev": h_rev, "res": res, "sig": border_sig}
	_warm_cache_order.erase(key)
	_warm_cache_order.append(key)
	var cap := MAX_WARM_MESH_CACHE_8GB if (optimizer != null and optimizer.is_8gb_hdd_profile_active) else MAX_WARM_MESH_CACHE_STD
	while _warm_cache_order.size() > cap:
		var oldest = _warm_cache_order.pop_front()
		_warm_mesh_cache.erase(oldest)

func _build_edge_coarse_samples(start_x: float, start_z: float, span_x: float, span_z: float, coarse_grid: int) -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	var inv_g := 1.0 / float(maxi(1, coarse_grid))
	for j in range(coarse_grid + 1):
		var t := float(j) * inv_g
		var wx := start_x + span_x * t
		var wz := start_z + span_z * t
		var wy := get_terrain_height(wx, wz)
		var wn := get_terrain_normal(wx, wz)
		var attrs := _sample_terrain_vertex_attrs(wx, wy, wz, wn)
		samples.append({
			"y": wy,
			"n": wn,
			"c": attrs["color"],
			"wb": attrs["weights"]
		})
	return samples

func _eval_snapped_edge_sample(samples: Array[Dictionary], k: int, fine_grid: int, coarse_grid: int) -> Dictionary:
	if k <= 0:
		return samples[0]
	if k >= fine_grid:
		return samples[coarse_grid]
	var f := (float(k) / float(fine_grid)) * float(coarse_grid)
	var j0 := mini(coarse_grid - 1, int(floor(f)))
	var alpha := f - float(j0)
	if alpha <= 0.00001:
		return samples[j0]
	if alpha >= 0.99999:
		return samples[j0 + 1]
	var s0: Dictionary = samples[j0]
	var s1: Dictionary = samples[j0 + 1]
	return {
		"y": lerpf(float(s0["y"]), float(s1["y"]), alpha),
		"n": (s0["n"] as Vector3).lerp(s1["n"] as Vector3, alpha).normalized(),
		"c": (s0["c"] as Color).lerp(s1["c"] as Color, alpha),
		"wb": (s0["wb"] as Color).lerp(s1["wb"] as Color, alpha)
	}

func _build_chunk_mesh(coord: Vector2i) -> void:
	_ensure_shared_chunk_resources()
	var target_lod: int = get_chunk_lod_level(coord)
	var border_sig: int = _get_chunk_border_lod_signature(coord)
	if chunk_nodes.has(coord):
		if int(chunk_lod_levels.get(coord, -1)) == target_lod and int(_chunk_border_sigs.get(coord, -1)) == border_sig:
			return
		var old_chunk: Node = chunk_nodes[coord] as Node
		chunk_nodes.erase(coord)
		chunk_lod_levels.erase(coord)
		_chunk_border_sigs.erase(coord)
		_chunk_props.erase(coord)
		_chunk_placed_nodes.erase(coord)
		if old_chunk != null and is_instance_valid(old_chunk):
			if old_chunk.get_parent() == self:
				remove_child(old_chunk)
			_clear_meshes_recursive(old_chunk)
			old_chunk.queue_free()

	var chunk_root := StaticBody3D.new()
	chunk_root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	var origin_x := float(coord.x) * CHUNK_SIZE
	var origin_z := float(coord.y) * CHUNK_SIZE
	var grid := get_chunk_grid_resolution(coord)
	var nb_grids: Array[int] = _get_chunk_border_neighbor_grids(coord)
	var g_left: int = nb_grids[0]
	var g_right: int = nb_grids[1]
	var g_top: int = nb_grids[2]
	var g_bottom: int = nb_grids[3]
	var ratios: Array[int] = _get_chunk_border_ratios(coord, grid)
	var r_left: int = ratios[0]
	var r_right: int = ratios[1]
	var r_top: int = ratios[2]
	var r_bottom: int = ratios[3]

	var arr_mesh: ArrayMesh = null
	var col_shape: Shape3D = null
	var cached := _get_cached_chunk_geometry(coord, grid, border_sig)
	if not cached.is_empty():
		arr_mesh = cached["mesh"] as ArrayMesh
		col_shape = cached["shape"] as Shape3D
	else:
		var snap_left := g_left < grid and (grid % g_left) != 0
		var snap_right := g_right < grid and (grid % g_right) != 0
		var snap_top := g_top < grid and (grid % g_top) != 0
		var snap_bottom := g_bottom < grid and (grid % g_bottom) != 0
		var left_samples: Array[Dictionary] = _build_edge_coarse_samples(origin_x, origin_z, 0.0, CHUNK_SIZE, g_left) if snap_left else ([] as Array[Dictionary])
		var right_samples: Array[Dictionary] = _build_edge_coarse_samples(origin_x + CHUNK_SIZE, origin_z, 0.0, CHUNK_SIZE, g_right) if snap_right else ([] as Array[Dictionary])
		var top_samples: Array[Dictionary] = _build_edge_coarse_samples(origin_x, origin_z, CHUNK_SIZE, 0.0, g_top) if snap_top else ([] as Array[Dictionary])
		var bottom_samples: Array[Dictionary] = _build_edge_coarse_samples(origin_x, origin_z + CHUNK_SIZE, CHUNK_SIZE, 0.0, g_bottom) if snap_bottom else ([] as Array[Dictionary])

		var step := CHUNK_SIZE / float(grid)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		var stride := grid + 1
		var vert_map := PackedInt32Array()
		vert_map.resize(stride * stride)
		vert_map.fill(-1)
		var border_top: Dictionary = {}
		var border_bottom: Dictionary = {}
		var border_left: Dictionary = {}
		var border_right: Dictionary = {}
		var next_v := 0
		for iz in range(stride):
			var wz := origin_z + float(iz) * step
			for ix in range(stride):
				if ix == 0 and r_left > 1 and (iz % r_left) != 0:
					continue
				if ix == grid and r_right > 1 and (iz % r_right) != 0:
					continue
				if iz == 0 and r_top > 1 and (ix % r_top) != 0:
					continue
				if iz == grid and r_bottom > 1 and (ix % r_bottom) != 0:
					continue
				var wx := origin_x + float(ix) * step
				var wy: float
				var wn: Vector3
				var wc: Color
				var wb: Color
				var snapped: Dictionary = {}
				if ix == 0 and snap_left:
					snapped = _eval_snapped_edge_sample(left_samples, iz, grid, g_left)
				elif ix == grid and snap_right:
					snapped = _eval_snapped_edge_sample(right_samples, iz, grid, g_right)
				elif iz == 0 and snap_top:
					snapped = _eval_snapped_edge_sample(top_samples, ix, grid, g_top)
				elif iz == grid and snap_bottom:
					snapped = _eval_snapped_edge_sample(bottom_samples, ix, grid, g_bottom)
				if not snapped.is_empty():
					wy = float(snapped["y"])
					wn = snapped["n"] as Vector3
					wc = snapped["c"] as Color
					wb = snapped["wb"] as Color
				else:
					wy = get_terrain_height(wx, wz)
					wn = get_terrain_normal(wx, wz)
					var attrs := _sample_terrain_vertex_attrs(wx, wy, wz, wn)
					wc = attrs["color"] as Color
					wb = attrs["weights"] as Color
				st.set_normal(wn)
				st.set_color(wc)
				st.set_uv(Vector2(wx * 0.12, wz * 0.12))
				st.set_custom(0, wb)
				st.add_vertex(Vector3(wx, wy, wz))
				vert_map[iz * stride + ix] = next_v
				next_v += 1
				if iz == 0 or iz == grid or ix == 0 or ix == grid:
					var bdata := {"x": wx, "y": wy, "z": wz, "n": wn, "c": wc, "wb": wb}
					if iz == 0:
						border_top[ix] = bdata
					if iz == grid:
						border_bottom[ix] = bdata
					if ix == 0:
						border_left[iz] = bdata
					if ix == grid:
						border_right[iz] = bdata

		var add_tri := func(ax: int, az: int, bx: int, bz: int, cx: int, cz: int) -> void:
			var ia: int = vert_map[az * stride + ax]
			var ib: int = vert_map[bz * stride + bx]
			var ic: int = vert_map[cz * stride + cx]
			if ia >= 0 and ib >= 0 and ic >= 0:
				st.add_index(ia)
				st.add_index(ib)
				st.add_index(ic)

		# Interior grid [1 .. grid-2] x [1 .. grid-2]
		for iz in range(1, grid - 1):
			for ix in range(1, grid - 1):
				add_tri.call(ix, iz, ix + 1, iz, ix + 1, iz + 1)
				add_tri.call(ix, iz, ix + 1, iz + 1, ix, iz + 1)

		# Top border strip (iz = 0 -> 1)
		var x_pos := 0
		while x_pos < grid:
			var x1: int = x_pos + r_top
			if x_pos == 0:
				add_tri.call(0, 0, x1, 0, 1, 1)
				for xk in range(1, x1):
					add_tri.call(xk, 1, x1, 0, xk + 1, 1)
			elif x1 == grid:
				for xk in range(x_pos, grid - 1):
					add_tri.call(xk, 1, x_pos, 0, xk + 1, 1)
				add_tri.call(grid - 1, 1, x_pos, 0, grid, 0)
			elif r_top == 1:
				add_tri.call(x_pos, 0, x1, 0, x1, 1)
				add_tri.call(x_pos, 0, x1, 1, x_pos, 1)
			else:
				var x_mid: int = x_pos + r_top / 2
				for xk in range(x_pos, x_mid):
					add_tri.call(xk, 1, x_pos, 0, xk + 1, 1)
				add_tri.call(x_mid, 1, x_pos, 0, x1, 0)
				for xk in range(x_mid, x1):
					add_tri.call(xk, 1, x1, 0, xk + 1, 1)
			x_pos = x1

		# Bottom border strip (iz = grid-1 -> grid)
		x_pos = 0
		while x_pos < grid:
			var x1: int = x_pos + r_bottom
			if x_pos == 0:
				add_tri.call(0, grid, 1, grid - 1, x1, grid)
				for xk in range(1, x1):
					add_tri.call(xk, grid - 1, xk + 1, grid - 1, x1, grid)
			elif x1 == grid:
				for xk in range(x_pos, grid - 1):
					add_tri.call(xk, grid - 1, xk + 1, grid - 1, x_pos, grid)
				add_tri.call(grid - 1, grid - 1, grid, grid, x_pos, grid)
			elif r_bottom == 1:
				add_tri.call(x_pos, grid - 1, x1, grid - 1, x1, grid)
				add_tri.call(x_pos, grid - 1, x1, grid, x_pos, grid)
			else:
				var x_mid: int = x_pos + r_bottom / 2
				for xk in range(x_pos, x_mid):
					add_tri.call(xk, grid - 1, xk + 1, grid - 1, x_pos, grid)
				add_tri.call(x_mid, grid - 1, x1, grid, x_pos, grid)
				for xk in range(x_mid, x1):
					add_tri.call(xk, grid - 1, xk + 1, grid - 1, x1, grid)
			x_pos = x1

		# Left border strip (ix = 0 -> 1)
		var z_pos := 0
		while z_pos < grid:
			var z1: int = z_pos + r_left
			if z_pos == 0:
				add_tri.call(0, 0, 1, 1, 0, z1)
				for zk in range(1, z1):
					add_tri.call(1, zk, 1, zk + 1, 0, z1)
			elif z1 == grid:
				for zk in range(z_pos, grid - 1):
					add_tri.call(1, zk, 1, zk + 1, 0, z_pos)
				add_tri.call(1, grid - 1, 0, grid, 0, z_pos)
			elif r_left == 1:
				add_tri.call(0, z_pos, 1, z_pos, 1, z1)
				add_tri.call(0, z_pos, 1, z1, 0, z1)
			else:
				var z_mid: int = z_pos + r_left / 2
				for zk in range(z_pos, z_mid):
					add_tri.call(1, zk, 1, zk + 1, 0, z_pos)
				add_tri.call(1, z_mid, 0, z1, 0, z_pos)
				for zk in range(z_mid, z1):
					add_tri.call(1, zk, 1, zk + 1, 0, z1)
			z_pos = z1

		# Right border strip (ix = grid-1 -> grid)
		z_pos = 0
		while z_pos < grid:
			var z1: int = z_pos + r_right
			if z_pos == 0:
				add_tri.call(grid, 0, grid, z1, grid - 1, 1)
				for zk in range(1, z1):
					add_tri.call(grid - 1, zk, grid, z1, grid - 1, zk + 1)
			elif z1 == grid:
				for zk in range(z_pos, grid - 1):
					add_tri.call(grid - 1, zk, grid, z_pos, grid - 1, zk + 1)
				add_tri.call(grid - 1, grid - 1, grid, z_pos, grid, grid)
			elif r_right == 1:
				add_tri.call(grid - 1, z_pos, grid, z_pos, grid, z1)
				add_tri.call(grid - 1, z_pos, grid, z1, grid - 1, z1)
			else:
				var z_mid: int = z_pos + r_right / 2
				for zk in range(z_pos, z_mid):
					add_tri.call(grid - 1, zk, grid, z_pos, grid - 1, zk + 1)
				add_tri.call(grid - 1, z_mid, grid, z_pos, grid, z1)
				for zk in range(z_mid, z1):
					add_tri.call(grid - 1, zk, grid, z1, grid - 1, zk + 1)
			z_pos = z1

		st.generate_tangents()
		arr_mesh = st.commit()
		col_shape = arr_mesh.create_trimesh_shape()
		_add_chunk_skirt_surface(arr_mesh, origin_x, origin_z, grid, step, ratios, {
			"top": border_top,
			"bottom": border_bottom,
			"left": border_left,
			"right": border_right
		})
		_store_cached_chunk_geometry(coord, arr_mesh, col_shape, grid, border_sig)

	var center_x := origin_x + CHUNK_SIZE * 0.5
	var center_z := origin_z + CHUNK_SIZE * 0.5
	var biome := get_biome_at(center_x, center_z)

	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	var terrain_mat: Material = _terrain_shader_mat if _terrain_shader_mat != null else (_biome_terrain_mats.get(biome, _terrain_shared_mat) as Material)
	mi.material_override = terrain_mat
	chunk_root.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = col_shape
	chunk_root.add_child(col)

	# Contoured river water strip following terrain slope when a seeded winding river crosses highland chunks
	var river_mesh := _build_contoured_river_mesh(origin_x, origin_z)
	if river_mesh != null:
		var rstrip := MeshInstance3D.new()
		rstrip.mesh = river_mesh
		rstrip.material_override = _river_water_shader_mat if _river_water_shader_mat != null else _river_water_mat
		chunk_root.add_child(rstrip)

	# Deterministic Seeded Props + Mineable Ore Veins (respects cleared_props in RegionStore)
	var props_list: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int((world_seed * 2654435761) ^ (coord.x * 73856093) ^ (coord.y * 19349663))

	for i in range(5):
		var px := origin_x + rng.randf_range(2.5, CHUNK_SIZE - 2.5)
		var pz := origin_z + rng.randf_range(2.5, CHUNK_SIZE - 2.5)
		var dist_hub := Vector2(px, pz).length()
		var py := get_terrain_height(px, pz)
		if dist_hub < 26.0 or py < -1.0:
			continue
		if region_store != null and region_store.is_prop_cleared(coord, i):
			continue
		var ppos := Vector3(px, py, pz)
		if not is_position_inside_building(ppos, 5.0).is_empty():
			continue
		if px >= 10.0 and px <= 33.0 and pz >= 40.0 and pz <= 56.0:
			continue
		var prop_biome := get_biome_at(px, pz)
		var sc := rng.randf_range(0.8, 1.4)
		var yaw := rng.randf_range(0.0, TAU)
		var pnode: Node3D = null
		var kind := "Boulder"
		var mat_name := "Stone Block"
		match prop_biome:
			"Sunscorch Desert":
				if i < 3:
					pnode = _add_desert_saguaro(chunk_root, ppos, sc, yaw)
					kind = "Cactus Pillar"
					mat_name = "Moonlight Herb"
				else:
					pnode = _add_sandstone_butte(chunk_root, ppos, sc, Color(0.68, 0.42, 0.24), yaw)
					kind = "Sandstone Spire"
			"Frostpeak Tundra":
				if i < 2:
					pnode = _add_pine_tree(chunk_root, ppos, sc, true)
					kind = "Pine Tree"
					mat_name = "Hardwood"
				else:
					pnode = _add_crystal_cluster(chunk_root, ppos, sc, Color(0.231, 0.549, 0.769), true, yaw)
					kind = "Glacial Crystal"
					mat_name = "Spirit Crystal"
			"Obsidian Ashlands":
				pnode = _add_basalt_columns(chunk_root, ppos, sc, i < 2, Color(0.14, 0.13, 0.17), yaw)
				kind = "Basalt Spire"
				mat_name = "Stone Block"
			"Mirrorlake Marshes":
				if i < 4:
					pnode = _add_marsh_reeds(chunk_root, ppos, sc, yaw)
					kind = "Marsh Reed Cluster"
					mat_name = "Hardwood"
				else:
					pnode = _add_boulder(chunk_root, ppos, sc)
			"Crimson Canyons":
				pnode = _add_sandstone_butte(chunk_root, ppos, sc * 1.4, Color(0.68, 0.30, 0.18) if i < 4 else Color(0.50, 0.24, 0.16), yaw)
				kind = "Redstone Butte"
			"Skyreach Peaks":
				if i < 2:
					pnode = _add_basalt_columns(chunk_root, ppos, sc * 1.35, false, Color(0.78, 0.82, 0.88), yaw)
					kind = "Peak Monolith"
				else:
					pnode = _add_boulder(chunk_root, ppos, sc * 1.4)
			"Starfall Plateau":
				pnode = _add_crystal_cluster(chunk_root, ppos, sc, Color(0.64, 0.40, 0.98), i < 3, yaw)
				kind = "Starfall Shard"
				mat_name = "Astral Essence"
			_:
				if i < 2:
					pnode = _add_pine_tree(chunk_root, ppos, sc, false)
					kind = "Pine Tree"
					mat_name = "Hardwood"
				elif i == 2:
					pnode = _add_oak_tree(chunk_root, ppos, sc, yaw)
					kind = "Heartwood Oak"
					mat_name = "Hardwood"
				else:
					pnode = _add_boulder(chunk_root, ppos, sc)
		if pnode != null:
			props_list.append({"idx": i, "node": pnode, "pos": ppos, "kind": kind, "material": mat_name, "qty": 2, "gold": 4})

	# Mineable Ore Veins (concentrated in cavern grottos, canyon cliffs, ashlands & peaks)
	var cav_here := get_cavern_factor(center_x, center_z)
	var ore_count := 3 if cav_here > 0.35 else (2 if rng.randf() < 0.45 else 1)
	for oi in range(ore_count):
		var prop_idx := 100 + oi
		if region_store != null and region_store.is_prop_cleared(coord, prop_idx):
			continue
		var ox := origin_x + rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		var oz := origin_z + rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		if Vector2(ox, oz).length() < 28.0:
			continue
		var oy := get_terrain_height(ox, oz)
		if oy < -0.6:
			continue
		var opos := Vector3(ox, oy, oz)
		if not is_position_inside_building(opos, 5.0).is_empty():
			continue
		if ox >= 10.0 and ox <= 33.0 and oz >= 40.0 and oz <= 56.0:
			continue
		var ore_pick := rng.randi() % ORE_DEFS.size()
		var odef: Dictionary = ORE_DEFS[ore_pick] as Dictionary
		var onode := _add_ore_vein(chunk_root, opos, ore_pick, rng.randf_range(0.9, 1.35))
		props_list.append({
			"idx": prop_idx, "node": onode, "pos": opos,
			"kind": String(odef["kind"]), "material": String(odef["material"]),
			"qty": int(odef["qty"]), "gold": int(odef["gold"])
		})
	_chunk_props[coord] = props_list

	# GPU-Instanced Ground Cover (grass / reeds / pebbles) with distance fade & wind sway
	_add_chunk_ground_cover(chunk_root, coord, origin_x, origin_z, center_x, center_z)

	# Cavern Grotto Archways or Ancient Ruin Rings
	if cav_here > 0.45 and get_terrain_height(center_x, center_z) > -1.0:
		for ak in range(4):
			var ang := float(ak) * PI * 0.5 + 0.4
			var ax := center_x + cos(ang) * 4.5
			var az := center_z + sin(ang) * 4.5
			var apos := Vector3(ax, get_terrain_height(ax, az), az)
			if is_position_inside_building(apos, 5.0).is_empty():
				_add_biome_pillar(chunk_root, apos, 1.35, Color(0.26, 0.28, 0.32), false)
	elif Vector2(center_x, center_z).length() > 200.0 and rng.randf() < 0.12:
		var rx := center_x
		var rz := center_z
		var ry := get_terrain_height(rx, rz)
		if ry > -0.5 and is_position_inside_building(Vector3(rx, ry, rz), 8.0).is_empty():
			for k in range(6):
				var ang := float(k) * TAU / 6.0
				var qx := rx + cos(ang) * 5.5
				var qz := rz + sin(ang) * 5.5
				_add_biome_pillar(chunk_root, Vector3(qx, get_terrain_height(qx, qz), qz), 1.15, Color(0.52, 0.52, 0.50), false)
			_add_biome_pillar(chunk_root, Vector3(rx, ry, rz), 0.85, Color(0.40, 0.90, 0.98), true)

	# Restore persisted player-placed structures (blocks, walls, torches, beds, portals)
	var placed_map: Dictionary = {}
	if region_store != null:
		for obj in region_store.get_placed_objects(coord):
			if obj is Dictionary:
				var od: Dictionary = obj as Dictionary
				var oid := String(od.get("id", ""))
				var onode := _spawn_placed_object_node(chunk_root, od)
				if onode != null and not oid.is_empty():
					placed_map[oid] = onode
	_chunk_placed_nodes[coord] = placed_map

	add_child(chunk_root)
	chunk_nodes[coord] = chunk_root
	chunk_lod_levels[coord] = target_lod
	_chunk_border_sigs[coord] = border_sig
	if not _suppress_chunk_built_signal:
		chunk_built.emit(coord, Vector3(center_x, get_terrain_height(center_x, center_z), center_z), biome)

func get_chunk_lod_level(coord: Vector2i) -> int:
	var distance := Vector2(
		float(coord.x - last_player_chunk.x),
		float(coord.y - last_player_chunk.y)
	).length()
	if distance <= 2.0:
		return 0
	if distance <= 4.0:
		return 1
	return 2

func get_chunk_grid_resolution(coord: Vector2i) -> int:
	var base := clampi(chunk_mesh_grid_res, 8, 24)
	var lod := get_chunk_lod_level(coord)
	if lod == 1:
		return maxi(4, base / 2)
	if lod == 2:
		var half := maxi(4, base / 2)
		var quarter := maxi(4, base / 4)
		return quarter if (half % quarter == 0 and base % quarter == 0) else half
	return base

func _ensure_shared_chunk_resources() -> void:
	if _unit_pillar_mesh != null:
		return
	_terrain_shared_mat = StandardMaterial3D.new()
	_terrain_shared_mat.vertex_color_use_as_albedo = true
	_terrain_shared_mat.roughness = 0.88

	_river_water_mat = StandardMaterial3D.new()
	_river_water_mat.albedo_color = Color(0.14, 0.52, 0.68, 0.72)
	_river_water_mat.roughness = 0.14
	_river_water_mat.metallic = 0.18
	_river_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_biome_terrain_mats.clear()
	_biome_terrain_shader_mats.clear()
	_biome_terrain_base_state.clear()
	var macro_tex_size: int = 128 if (optimizer != null and optimizer.is_8gb_hdd_profile_active) else 256
	var grass_albedo_tex: Texture2D = _load_terrain_texture("%s/terrain_grass_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var grass_normal_tex: Texture2D = _load_terrain_texture("%s/terrain_grass_normal.png" % TERRAIN_TEXTURE_ROOT)
	var grass_orm_tex: Texture2D = _load_terrain_texture("%s/terrain_grass_orm.png" % TERRAIN_TEXTURE_ROOT)
	var sand_albedo_tex: Texture2D = _load_terrain_texture("%s/terrain_sand_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var sand_normal_tex: Texture2D = _load_terrain_texture("%s/terrain_sand_normal.png" % TERRAIN_TEXTURE_ROOT)
	var sand_orm_tex: Texture2D = _load_terrain_texture("%s/terrain_sand_orm.png" % TERRAIN_TEXTURE_ROOT)
	var cliff_albedo_tex: Texture2D = _load_terrain_texture("%s/terrain_stone_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var cliff_normal_tex: Texture2D = _load_terrain_texture("%s/terrain_stone_normal.png" % TERRAIN_TEXTURE_ROOT)
	var cliff_orm_tex: Texture2D = _load_terrain_texture("%s/terrain_stone_orm.png" % TERRAIN_TEXTURE_ROOT)
	var snow_albedo_tex: Texture2D = _load_terrain_texture("%s/terrain_snow_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var snow_normal_tex: Texture2D = _load_terrain_texture("%s/terrain_snow_normal.png" % TERRAIN_TEXTURE_ROOT)
	var snow_orm_tex: Texture2D = _load_terrain_texture("%s/terrain_snow_orm.png" % TERRAIN_TEXTURE_ROOT)
	var water_normal_tex: Texture2D = GameCatalog.build_noise_texture(9203, 0.025, 3, true, 128)

	_ocean_shader_mat = ShaderMaterial.new()
	_ocean_shader_mat.shader = OCEAN_WATER_SHADER
	_ocean_shader_mat.set_shader_parameter("normal_tex", water_normal_tex)
	_ocean_shader_mat.set_shader_parameter("is_river", 0.0)
	_ocean_shader_mat.set_shader_parameter("coast_radius_approx", COAST_BASE_RADIUS)

	_river_water_shader_mat = ShaderMaterial.new()
	_river_water_shader_mat.shader = OCEAN_WATER_SHADER
	_river_water_shader_mat.set_shader_parameter("normal_tex", water_normal_tex)
	_river_water_shader_mat.set_shader_parameter("is_river", 1.0)
	_river_water_shader_mat.set_shader_parameter("deep_color", Color(0.08, 0.34, 0.46, 0.84))
	_river_water_shader_mat.set_shader_parameter("shallow_color", Color(0.16, 0.54, 0.68, 0.72))
	_river_water_shader_mat.set_shader_parameter("ripple_scale", 0.14)
	_river_water_shader_mat.set_shader_parameter("wave_time_scale", 1.35)

	var neutral_macro_cfg: Dictionary = {
		"noise_kind": "simplex",
		"fractal_kind": "fbm",
		"freq": 0.032,
		"octaves": 4,
		"macro_bump": 2.0,
		"ramp": [Color(0.80, 0.80, 0.80), Color(0.92, 0.92, 0.92), Color(1.0, 1.0, 1.0)]
	}
	var unified_macro_alb: NoiseTexture2D = _build_biome_macro_noise_texture(7109, neutral_macro_cfg, false, macro_tex_size)
	var unified_macro_nrm: NoiseTexture2D = _build_biome_macro_noise_texture(8111, neutral_macro_cfg, true, macro_tex_size)

	_terrain_shader_mat = ShaderMaterial.new()
	_terrain_shader_mat.shader = TERRAIN_SHADER
	_terrain_shader_mat.set_shader_parameter("biome_albedo", Color(1.0, 1.0, 1.0, 1.0))
	_terrain_shader_mat.set_shader_parameter("base_roughness", 0.76)
	_terrain_shader_mat.set_shader_parameter("base_metallic", 0.02)
	_terrain_shader_mat.set_shader_parameter("base_specular", 0.48)
	_terrain_shader_mat.set_shader_parameter("normal_strength", 0.44)
	_terrain_shader_mat.set_shader_parameter("macro_noise_tex", unified_macro_alb)
	_terrain_shader_mat.set_shader_parameter("macro_normal_tex", unified_macro_nrm)
	if grass_albedo_tex != null:
		_terrain_shader_mat.set_shader_parameter("detail_albedo_tex", grass_albedo_tex)
	if grass_normal_tex != null:
		_terrain_shader_mat.set_shader_parameter("detail_normal_tex", grass_normal_tex)
	if grass_orm_tex != null:
		_terrain_shader_mat.set_shader_parameter("detail_orm_tex", grass_orm_tex)
	if sand_albedo_tex != null:
		_terrain_shader_mat.set_shader_parameter("sand_albedo_tex", sand_albedo_tex)
	if sand_normal_tex != null:
		_terrain_shader_mat.set_shader_parameter("sand_normal_tex", sand_normal_tex)
	if sand_orm_tex != null:
		_terrain_shader_mat.set_shader_parameter("sand_orm_tex", sand_orm_tex)
	if cliff_albedo_tex != null:
		_terrain_shader_mat.set_shader_parameter("cliff_albedo_tex", cliff_albedo_tex)
	if cliff_normal_tex != null:
		_terrain_shader_mat.set_shader_parameter("cliff_normal_tex", cliff_normal_tex)
	if cliff_orm_tex != null:
		_terrain_shader_mat.set_shader_parameter("cliff_orm_tex", cliff_orm_tex)
	if snow_albedo_tex != null:
		_terrain_shader_mat.set_shader_parameter("snow_albedo_tex", snow_albedo_tex)
	if snow_normal_tex != null:
		_terrain_shader_mat.set_shader_parameter("snow_normal_tex", snow_normal_tex)
	if snow_orm_tex != null:
		_terrain_shader_mat.set_shader_parameter("snow_orm_tex", snow_orm_tex)

	var biome_index := 0
	for bname_var in BIOME_TERRAIN_PROFILES.keys():
		var bname: String = String(bname_var)
		var cfg: Dictionary = BIOME_TERRAIN_PROFILES[bname] as Dictionary
		var profile_name: String = String(cfg.get("profile", "terrain_stone"))
		var base_col: Color = _clamp_terrain_albedo(cfg.get("albedo", Color(0.5, 0.5, 0.5)) as Color)
		var base_target_rough: float = clampf(float(cfg.get("roughness", 0.80)), 0.08, 1.0)
		var base_spec: float = clampf(float(cfg.get("specular", 0.50)), 0.0, 1.0)
		var base_metallic: float = clampf(float(cfg.get("metallic", 0.0)), 0.0, 1.0)
		var base_norm_scale: float = float(cfg.get("normal_scale", 0.42))
		var orm_r: float = maxf(float(cfg.get("orm_r", 0.78)), 0.08)
		var orm_m: float = float(cfg.get("orm_m", 0.02))

		var macro_alb_tex: NoiseTexture2D = _build_biome_macro_noise_texture(7301 + biome_index * 97, cfg, false, macro_tex_size)
		var macro_nrm_tex: NoiseTexture2D = _build_biome_macro_noise_texture(8101 + biome_index * 113, cfg, true, macro_tex_size)

		var bm := StandardMaterial3D.new()
		bm.albedo_color = base_col
		bm.albedo_texture = macro_alb_tex
		bm.normal_enabled = true
		bm.normal_texture = macro_nrm_tex
		bm.normal_scale = base_norm_scale
		bm.uv1_triplanar = true
		bm.uv1_world_triplanar = true
		bm.uv1_triplanar_sharpness = 4.0
		bm.uv1_scale = Vector3(0.14, 0.14, 0.14)
		bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bm.metallic_specular = base_spec

		var detail_albedo_tex := _load_terrain_texture("%s/%s_albedo.png" % [TERRAIN_TEXTURE_ROOT, profile_name])
		var detail_normal_tex := _load_terrain_texture("%s/%s_normal.png" % [TERRAIN_TEXTURE_ROOT, profile_name])
		var orm_tex := _load_terrain_texture("%s/%s_orm.png" % [TERRAIN_TEXTURE_ROOT, profile_name])

		bm.detail_enabled = (detail_albedo_tex != null or detail_normal_tex != null)
		bm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		bm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		if detail_albedo_tex != null:
			bm.detail_albedo = detail_albedo_tex
		if detail_normal_tex != null:
			bm.detail_normal = detail_normal_tex

		var eff_rough: float = base_target_rough
		if orm_tex != null:
			bm.ao_enabled = true
			bm.ao_texture = orm_tex
			bm.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			bm.ao_light_affect = 0.28
			bm.roughness_texture = orm_tex
			bm.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			eff_rough = clampf(base_target_rough / orm_r, 0.05, 1.0)
			if base_metallic > 0.04 and orm_m > 0.05:
				bm.metallic_texture = orm_tex
				bm.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
				bm.metallic = clampf(base_metallic / orm_m, 0.0, 1.0)
			else:
				bm.metallic = base_metallic
		else:
			bm.metallic = base_metallic
		bm.roughness = eff_rough

		var sm := ShaderMaterial.new()
		sm.shader = TERRAIN_SHADER
		sm.set_shader_parameter("biome_albedo", base_col)
		sm.set_shader_parameter("base_roughness", base_target_rough)
		sm.set_shader_parameter("base_metallic", base_metallic)
		sm.set_shader_parameter("base_specular", base_spec)
		sm.set_shader_parameter("normal_strength", base_norm_scale)
		sm.set_shader_parameter("macro_noise_tex", macro_alb_tex)
		sm.set_shader_parameter("macro_normal_tex", macro_nrm_tex)
		if detail_albedo_tex != null:
			sm.set_shader_parameter("detail_albedo_tex", detail_albedo_tex)
		if detail_normal_tex != null:
			sm.set_shader_parameter("detail_normal_tex", detail_normal_tex)
		if orm_tex != null:
			sm.set_shader_parameter("detail_orm_tex", orm_tex)
		if sand_albedo_tex != null:
			sm.set_shader_parameter("sand_albedo_tex", sand_albedo_tex)
		if sand_normal_tex != null:
			sm.set_shader_parameter("sand_normal_tex", sand_normal_tex)
		if sand_orm_tex != null:
			sm.set_shader_parameter("sand_orm_tex", sand_orm_tex)
		if cliff_albedo_tex != null:
			sm.set_shader_parameter("cliff_albedo_tex", cliff_albedo_tex)
		if cliff_normal_tex != null:
			sm.set_shader_parameter("cliff_normal_tex", cliff_normal_tex)
		if cliff_orm_tex != null:
			sm.set_shader_parameter("cliff_orm_tex", cliff_orm_tex)
		if snow_albedo_tex != null:
			sm.set_shader_parameter("snow_albedo_tex", snow_albedo_tex)
		if snow_normal_tex != null:
			sm.set_shader_parameter("snow_normal_tex", snow_normal_tex)
		if snow_orm_tex != null:
			sm.set_shader_parameter("snow_orm_tex", snow_orm_tex)
		_biome_terrain_shader_mats[bname] = sm

		_biome_terrain_mats[bname] = bm
		_biome_terrain_base_state[bname] = {
			"albedo_color": base_col,
			"target_roughness": base_target_rough,
			"roughness": eff_rough,
			"specular": base_spec,
			"metallic": bm.metallic,
			"normal_scale": base_norm_scale,
			"detail_albedo": detail_albedo_tex,
			"detail_normal": detail_normal_tex,
			"orm_tex": orm_tex,
			"orm_r": orm_r
		}
		biome_index += 1

	if _weather_wetness > 0.001 or _weather_snow_cover > 0.001:
		apply_weather_surface_state(_weather_wetness, _weather_snow_cover)

	_unit_pillar_mesh = CylinderMesh.new()
	_unit_pillar_mesh.top_radius = 0.22
	_unit_pillar_mesh.bottom_radius = 0.65
	_unit_pillar_mesh.height = 3.6

	_pine_trunk_mesh = CylinderMesh.new()
	_pine_trunk_mesh.top_radius = 0.16
	_pine_trunk_mesh.bottom_radius = 0.26
	_pine_trunk_mesh.height = 2.8
	_pine_trunk_mat = StandardMaterial3D.new()
	_pine_trunk_mat.albedo_color = Color(0.55, 0.42, 0.30)
	_pine_trunk_mat.roughness = 0.88
	var trunk_albedo := _load_terrain_texture("%s/wood_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var trunk_normal := _load_terrain_texture("%s/wood_normal.png" % TERRAIN_TEXTURE_ROOT)
	if trunk_albedo != null:
		_pine_trunk_mat.albedo_texture = trunk_albedo
	if trunk_normal != null:
		_pine_trunk_mat.normal_enabled = true
		_pine_trunk_mat.normal_texture = trunk_normal
	_pine_trunk_mat.uv1_triplanar = true
	_pine_trunk_mat.uv1_world_triplanar = true

	_pine_crown_mesh = CylinderMesh.new()
	_pine_crown_mesh.top_radius = 0.05
	_pine_crown_mesh.bottom_radius = 1.45
	_pine_crown_mesh.height = 4.2
	_pine_crown_mat = StandardMaterial3D.new()
	_pine_crown_mat.albedo_color = Color(0.28, 0.48, 0.32)
	_pine_crown_mat.roughness = 0.84
	var crown_albedo := _load_terrain_texture("%s/terrain_grass_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var crown_normal := _load_terrain_texture("%s/terrain_grass_normal.png" % TERRAIN_TEXTURE_ROOT)
	if crown_albedo != null:
		_pine_crown_mat.albedo_texture = crown_albedo
	if crown_normal != null:
		_pine_crown_mat.normal_enabled = true
		_pine_crown_mat.normal_texture = crown_normal
	_pine_crown_mat.uv1_triplanar = true
	_pine_crown_mat.uv1_world_triplanar = true

	_unit_boulder_mesh = SphereMesh.new()
	_unit_boulder_mesh.radius = 0.9
	_unit_boulder_mesh.height = 1.3
	_boulder_mat = StandardMaterial3D.new()
	_boulder_mat.albedo_color = Color(0.56, 0.58, 0.57)
	_boulder_mat.roughness = 0.90
	var boulder_albedo := _load_terrain_texture("%s/stone_albedo.png" % TERRAIN_TEXTURE_ROOT)
	var boulder_normal := _load_terrain_texture("%s/stone_normal.png" % TERRAIN_TEXTURE_ROOT)
	if boulder_albedo != null:
		_boulder_mat.albedo_texture = boulder_albedo
	if boulder_normal != null:
		_boulder_mat.normal_enabled = true
		_boulder_mat.normal_texture = boulder_normal
	_boulder_mat.uv1_triplanar = true
	_boulder_mat.uv1_world_triplanar = true

	_ore_mesh = PrismMesh.new()
	_ore_mesh.size = Vector3(1.15, 1.65, 1.15)
	_ore_packed_scenes.clear()
	for oi in range(ORE_DEFS.size()):
		var od: Dictionary = ORE_DEFS[oi] as Dictionary
		var om := StandardMaterial3D.new()
		om.albedo_color = od["color"]
		om.metallic = float(od.get("metallic", 0.52))
		om.roughness = float(od.get("roughness", 0.30))
		om.emission_enabled = true
		om.emission = od["emit"]
		om.emission_energy_multiplier = float(od.get("glow", 0.9))
		_ore_mats[oi] = om
		var glb_path := String(od.get("glb", ""))
		if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
			var ps = load(glb_path)
			if ps is PackedScene:
				_ore_packed_scenes[oi] = ps
	for sat_i in range(ORE_SATELLITE_GLBS.size()):
		var sp := String(ORE_SATELLITE_GLBS[sat_i])
		if ResourceLoader.exists(sp):
			var sps = load(sp)
			if sps is PackedScene:
				_ore_packed_scenes["sat_%d" % sat_i] = sps

	_block_mesh = BoxMesh.new()
	_block_mesh.size = Vector3(2.0, 2.0, 2.0)
	_wall_mesh = BoxMesh.new()
	_wall_mesh.size = Vector3(2.2, 2.8, 0.45)
	_bed_mesh = BoxMesh.new()
	_bed_mesh.size = Vector3(1.3, 0.55, 2.3)
	_portal_mesh = TorusMesh.new()
	_portal_mesh.inner_radius = 1.05
	_portal_mesh.outer_radius = 1.35

	_oak_canopy_mesh = SphereMesh.new()
	_oak_canopy_mesh.radius = 1.35
	_oak_canopy_mesh.height = 1.9
	_oak_canopy_mesh.radial_segments = 10
	_oak_canopy_mesh.rings = 6
	_oak_canopy_mat = StandardMaterial3D.new()
	_oak_canopy_mat.albedo_color = Color(0.32, 0.54, 0.28)
	_oak_canopy_mat.roughness = 0.85
	if crown_albedo != null:
		_oak_canopy_mat.albedo_texture = crown_albedo
	if crown_normal != null:
		_oak_canopy_mat.normal_enabled = true
		_oak_canopy_mat.normal_texture = crown_normal
	_oak_canopy_mat.uv1_triplanar = true
	_oak_canopy_mat.uv1_world_triplanar = true

	_cactus_arm_mesh = CylinderMesh.new()
	_cactus_arm_mesh.top_radius = 0.22
	_cactus_arm_mesh.bottom_radius = 0.25
	_cactus_arm_mesh.height = 1.4
	_cactus_arm_mesh.radial_segments = 8
	_cactus_cap_mesh = SphereMesh.new()
	_cactus_cap_mesh.radius = 0.23
	_cactus_cap_mesh.height = 0.46
	_cactus_cap_mesh.radial_segments = 8
	_cactus_cap_mesh.rings = 4

	_basalt_hex_mesh = CylinderMesh.new()
	_basalt_hex_mesh.top_radius = 0.42
	_basalt_hex_mesh.bottom_radius = 0.52
	_basalt_hex_mesh.height = 3.2
	_basalt_hex_mesh.radial_segments = 6

	_crystal_shard_mesh = CylinderMesh.new()
	_crystal_shard_mesh.top_radius = 0.02
	_crystal_shard_mesh.bottom_radius = 0.36
	_crystal_shard_mesh.height = 2.6
	_crystal_shard_mesh.radial_segments = 5

	_reed_stalk_mesh = CylinderMesh.new()
	_reed_stalk_mesh.top_radius = 0.03
	_reed_stalk_mesh.bottom_radius = 0.05
	_reed_stalk_mesh.height = 1.8
	_reed_stalk_mesh.radial_segments = 6
	_reed_head_mesh = CylinderMesh.new()
	_reed_head_mesh.top_radius = 0.07
	_reed_head_mesh.bottom_radius = 0.07
	_reed_head_mesh.height = 0.32
	_reed_head_mesh.radial_segments = 6

	_boulder_chip_mesh = SphereMesh.new()
	_boulder_chip_mesh.radius = 0.45
	_boulder_chip_mesh.height = 0.65
	_boulder_chip_mesh.radial_segments = 7
	_boulder_chip_mesh.rings = 4

	_ground_grass_mesh = _build_crossed_grass_mesh()
	_ground_pebble_mesh = _build_pebble_mesh()
	var gc_shader := Shader.new()
	gc_shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.14;
uniform float fade_start : hint_range(10.0, 60.0) = 28.0;
uniform float fade_end : hint_range(15.0, 80.0) = 44.0;
varying vec3 v_world_pos;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 2.1 + wpos.x * 0.7 + wpos.z * 0.5) * wind_strength * UV.y;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float alpha = 1.0 - smoothstep(fade_start, fade_end, dist);
	if (alpha < 0.05) {
		discard;
	}
	ALBEDO = max(COLOR.rgb, vec3(0.0706, 0.0784, 0.1020));
	ROUGHNESS = 0.84;
	ALPHA = alpha;
}"""
	_ground_cover_mat = ShaderMaterial.new()
	_ground_cover_mat.shader = gc_shader

func _clamp_terrain_albedo(col: Color) -> Color:
	return Color(
		maxf(col.r, TERRAIN_ALBEDO_FLOOR.r),
		maxf(col.g, TERRAIN_ALBEDO_FLOOR.g),
		maxf(col.b, TERRAIN_ALBEDO_FLOOR.b),
		col.a
	)

func _load_terrain_texture(res_path: String) -> Texture2D:
	if _terrain_texture_cache.has(res_path):
		return _terrain_texture_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = null
		if FileAccess.file_exists(abs_path):
			img = Image.load_from_file(abs_path)
		elif FileAccess.file_exists(res_path) and res_path.to_lower().ends_with(".png"):
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
			if not buf.is_empty():
				img = Image.new()
				if img.load_png_from_buffer(buf) != OK:
					img = null
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_terrain_texture_cache[res_path] = tex
	return tex

func _build_biome_macro_noise_texture(
	seed_value: int,
	cfg: Dictionary,
	as_normal_map: bool,
	texture_size: int
) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	match String(cfg.get("noise_kind", "simplex")):
		"perlin":
			noise.noise_type = FastNoiseLite.TYPE_PERLIN
		"cellular":
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		_:
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	match String(cfg.get("fractal_kind", "fbm")):
		"ridged":
			noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		_:
			noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.frequency = float(cfg.get("freq", 0.04)) * (1.28 if as_normal_map else 1.0)
	noise.fractal_octaves = int(cfg.get("octaves", 4))
	noise.fractal_lacunarity = 2.05
	noise.fractal_gain = 0.50

	var texture := NoiseTexture2D.new()
	texture.width = texture_size
	texture.height = texture_size
	texture.seamless = true
	texture.as_normal_map = as_normal_map
	texture.bump_strength = float(cfg.get("macro_bump", 2.0)) if as_normal_map else 1.0
	if not as_normal_map:
		var ramp_arr: Array = cfg.get("ramp", []) as Array
		if ramp_arr.size() >= 3:
			var grad := Gradient.new()
			grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
			grad.colors = PackedColorArray([
				ramp_arr[0] as Color,
				ramp_arr[1] as Color,
				ramp_arr[2] as Color
			])
			texture.color_ramp = grad
	texture.noise = noise
	return texture

func apply_weather_surface_state(wetness: float, snow_cover: float) -> void:
	_get_weather_fx().apply_weather_surface_state(wetness, snow_cover)
	OmniSurfaceLibrary.set_global_wetness(wetness)

func _collect_local_aabb(node: Node, xform: Transform3D, state: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var aabb := xform * mi.mesh.get_aabb()
			if not bool(state["has"]):
				state["aabb"] = aabb
				state["has"] = true
			else:
				state["aabb"] = (state["aabb"] as AABB).merge(aabb)
	for c in node.get_children():
		var cx := xform
		if c is Node3D:
			cx = xform * (c as Node3D).transform
		_collect_local_aabb(c, cx, state)

func _apply_ore_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_ore_material_recursive(c, mat)

func _add_ore_vein(parent: Node3D, pos: Vector3, ore_idx: int, sc: float) -> Node3D:
	var root := Node3D.new()
	root.name = "OreVein_%d" % ore_idx
	var ground_y := get_terrain_height(pos.x, pos.z)
	root.position = Vector3(pos.x, ground_y, pos.z)

	# Align subtly to terrain slope so veins sit organically on hillsides without floating.
	var tn := get_terrain_normal(pos.x, pos.z)
	var up_blend := Vector3.UP.lerp(tn, 0.35).normalized()
	if up_blend.dot(Vector3.UP) < 0.9999:
		var axis := Vector3.UP.cross(up_blend).normalized()
		var angle := clampf(Vector3.UP.angle_to(up_blend), 0.0, 0.36)
		root.rotate(axis, angle)
	root.rotate_y(float(ore_idx) * 1.15 + pos.x * 0.37 + pos.z * 0.23)

	# Grounded bedrock base embeds 0.12m into the slope so crystals never float or detach.
	if _unit_boulder_mesh != null and _boulder_mat != null:
		var base := MeshInstance3D.new()
		base.mesh = _unit_boulder_mesh
		base.material_override = _boulder_mat
		base.scale = Vector3(0.72 * sc, 0.26 * sc, 0.68 * sc)
		base.position = Vector3(0.0, 0.02 * sc, 0.0)
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(base)

	var odef: Dictionary = ORE_DEFS[clampi(ore_idx, 0, ORE_DEFS.size() - 1)] as Dictionary
	var ore_mat: Material = _ore_mats.get(ore_idx) as Material
	var target_h := float(odef.get("target_height", 1.5)) * sc
	var ps: PackedScene = _ore_packed_scenes.get(ore_idx) as PackedScene
	if ps != null:
		var inst := ps.instantiate() as Node3D
		if inst != null:
			var aabb_state := {"has": false, "aabb": AABB()}
			_collect_local_aabb(inst, Transform3D.IDENTITY, aabb_state)
			if bool(aabb_state["has"]):
				var aabb: AABB = aabb_state["aabb"] as AABB
				var h := maxf(aabb.size.y, 0.05)
				var norm_s := clampf(target_h / h, 0.15, 6.0)
				inst.scale = Vector3.ONE * norm_s
				# Embed bottom 0.08m into ground/bedrock for watertight grounding.
				inst.position = Vector3(0.0, -aabb.position.y * norm_s - 0.08 * sc, 0.0)
			if ore_mat != null:
				_apply_ore_material_recursive(inst, ore_mat)
			root.add_child(inst)
			# Optional satellite crystal shard for richer silhouette on high-value nodes.
			if ore_idx >= 1:
				var sat_ps: PackedScene = _ore_packed_scenes.get("sat_%d" % (ore_idx % ORE_SATELLITE_GLBS.size())) as PackedScene
				if sat_ps != null:
					var sat := sat_ps.instantiate() as Node3D
					if sat != null:
						var sat_state := {"has": false, "aabb": AABB()}
						_collect_local_aabb(sat, Transform3D.IDENTITY, sat_state)
						var sat_s := 0.52 * sc
						var sat_y := -0.06 * sc
						if bool(sat_state["has"]):
							var sa: AABB = sat_state["aabb"] as AABB
							sat_s = clampf((target_h * 0.48) / maxf(sa.size.y, 0.05), 0.12, 4.0)
							sat_y = -sa.position.y * sat_s - 0.08 * sc
						sat.scale = Vector3.ONE * sat_s
						sat.position = Vector3(0.46 * sc, sat_y, 0.24 * sc)
						sat.rotation = Vector3(0.18, 1.4, -0.22)
						if ore_mat != null:
							_apply_ore_material_recursive(sat, ore_mat)
						root.add_child(sat)
	else:
		# Headless/fallback multi-shard crystal cluster (never a lone floating prism).
		for si in range(3):
			var shard := MeshInstance3D.new()
			shard.mesh = _ore_mesh
			var sh_s := (0.95 if si == 0 else 0.58) * sc
			shard.scale = Vector3(sh_s * 0.72, sh_s, sh_s * 0.72)
			var ang := float(si) * 2.1
			var rad := 0.0 if si == 0 else 0.34 * sc
			shard.position = Vector3(cos(ang) * rad, sh_s * 0.52 - 0.06 * sc, sin(ang) * rad)
			shard.rotation = Vector3(0.14 if si > 0 else 0.0, ang, -0.18 if si == 2 else (0.16 if si == 1 else 0.0))
			shard.material_override = ore_mat
			shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(shard)

	parent.add_child(root)
	return root

func _add_biome_pillar(parent: Node3D, pos: Vector3, sc: float, col: Color, emissive: bool) -> MeshInstance3D:
	_ensure_shared_chunk_resources()
	var m := MeshInstance3D.new()
	m.mesh = _unit_pillar_mesh
	m.scale = Vector3.ONE * sc
	m.position = pos + Vector3(0, 1.8 * sc, 0)
	var mkey := "%s_%s" % [col.to_html(false), "E" if emissive else "N"]
	if not _pillar_mats.has(mkey):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = _clamp_terrain_albedo(col)
		mat.roughness = 0.65
		if emissive:
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 0.85
		_pillar_mats[mkey] = mat
	m.material_override = _pillar_mats[mkey]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _tint_tree_crown(tree_root: Node3D, tint_col: Color, strength: float) -> void:
	if tree_root == null:
		return
	var crown: Node = tree_root.find_child("tree_crown", true, false)
	if crown != null:
		GlbAssetLibrary.apply_pbr_tint(crown, tint_col, tint_col, Color.BLACK, 0.0, strength)
	else:
		GlbAssetLibrary.apply_pbr_tint(tree_root, tint_col, tint_col, Color.BLACK, 0.0, strength * 0.65)

func _add_pine_tree(parent: Node3D, pos: Vector3, sc: float, frosted: bool = false) -> Node3D:
	_ensure_shared_chunk_resources()
	var q_pine: Node3D = WorldDressingHelper.spawn_nature_prop("pine", pos, sc, fmod(absf(pos.x * 0.37 + pos.z * 0.53), TAU), frosted)
	if q_pine != null:
		parent.add_child(q_pine)
		return q_pine
	var glb_tree: Node3D = GlbAssetLibrary.instantiate("tree_lowpoly", false)
	if glb_tree != null:
		glb_tree.position = pos
		glb_tree.scale = Vector3.ONE * (sc * 1.65)
		glb_tree.rotation.y = fmod(absf(pos.x * 0.37 + pos.z * 0.53), TAU)
		if frosted:
			_tint_tree_crown(glb_tree, Color(0.769, 0.847, 0.902), 0.62) # #C4D8E6 non-emissive frost
		else:
			_tint_tree_crown(glb_tree, Color(0.18, 0.40, 0.24), 0.35)
		parent.add_child(glb_tree)
		return glb_tree

	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc

	var trunk := MeshInstance3D.new()
	trunk.mesh = _pine_trunk_mesh
	trunk.position.y = 1.4
	trunk.material_override = _pine_trunk_mat
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.add_child(trunk)

	var crown_mat: StandardMaterial3D = _get_prop_kit_mat("frosted_pine_crown", Color(0.769, 0.847, 0.902), 0.78, false) if frosted else _pine_crown_mat
	for tier in range(3):
		var crown := MeshInstance3D.new()
		crown.mesh = _pine_crown_mesh
		var tier_scale: float = 1.0 - float(tier) * 0.24
		crown.scale = Vector3(tier_scale, 0.56, tier_scale)
		crown.position.y = 2.6 + float(tier) * 1.15
		crown.rotation.y = float(tier) * 0.85
		crown.material_override = crown_mat
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(crown)

	parent.add_child(tree)
	return tree

func _add_oak_tree(parent: Node3D, pos: Vector3, sc: float, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var q_oak: Node3D = WorldDressingHelper.spawn_nature_prop("oak", pos, sc, yaw)
	if q_oak != null:
		parent.add_child(q_oak)
		return q_oak
	var glb_tree: Node3D = GlbAssetLibrary.instantiate("tree_lowpoly", false)
	if glb_tree != null:
		glb_tree.position = pos
		glb_tree.scale = Vector3(sc * 1.95, sc * 1.55, sc * 1.95)
		glb_tree.rotation.y = yaw
		_tint_tree_crown(glb_tree, Color(0.24, 0.46, 0.24), 0.30)
		parent.add_child(glb_tree)
		return glb_tree

	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc
	tree.rotation.y = yaw

	var trunk := MeshInstance3D.new()
	trunk.mesh = _pine_trunk_mesh
	trunk.scale = Vector3(1.25, 0.95, 1.25)
	trunk.position.y = 1.25
	trunk.material_override = _pine_trunk_mat
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.add_child(trunk)

	var offsets: Array[Vector3] = [
		Vector3(0.0, 3.2, 0.0),
		Vector3(0.85, 2.75, 0.35),
		Vector3(-0.75, 2.85, -0.45),
		Vector3(0.15, 2.65, -0.80)
	]
	for idx in range(offsets.size()):
		var canopy := MeshInstance3D.new()
		canopy.mesh = _oak_canopy_mesh
		var csc: float = 1.05 if idx == 0 else 0.72
		canopy.scale = Vector3(csc, csc * 0.82, csc)
		canopy.position = offsets[idx]
		canopy.material_override = _oak_canopy_mat
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(canopy)

	parent.add_child(tree)
	return tree

func _add_desert_saguaro(parent: Node3D, pos: Vector3, sc: float, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var cactus := Node3D.new()
	cactus.position = pos
	cactus.scale = Vector3.ONE * sc
	cactus.rotation.y = yaw
	var mat := _get_prop_kit_mat("cactus", Color(0.24, 0.54, 0.26), 0.78, false)

	var stem := MeshInstance3D.new()
	stem.mesh = _cactus_arm_mesh
	stem.scale = Vector3(1.25, 2.3, 1.25)
	stem.position.y = 1.6
	stem.material_override = mat
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cactus.add_child(stem)

	var top_cap := MeshInstance3D.new()
	top_cap.mesh = _cactus_cap_mesh
	top_cap.scale = Vector3(1.25, 1.25, 1.25)
	top_cap.position.y = 3.2
	top_cap.material_override = mat
	top_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cactus.add_child(top_cap)

	for side in [-1.0, 1.0]:
		var arm_h: float = 1.75 if side > 0.0 else 1.35
		var horiz := MeshInstance3D.new()
		horiz.mesh = _cactus_arm_mesh
		horiz.scale = Vector3(0.82, 0.55, 0.82)
		horiz.rotation.z = PI * 0.5
		horiz.position = Vector3(side * 0.42, arm_h, 0.0)
		horiz.material_override = mat
		horiz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cactus.add_child(horiz)

		var vert := MeshInstance3D.new()
		vert.mesh = _cactus_arm_mesh
		vert.scale = Vector3(0.85, 0.85, 0.85)
		vert.position = Vector3(side * 0.78, arm_h + 0.58, 0.0)
		vert.material_override = mat
		vert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cactus.add_child(vert)

		var arm_cap := MeshInstance3D.new()
		arm_cap.mesh = _cactus_cap_mesh
		arm_cap.scale = Vector3(0.85, 0.85, 0.85)
		arm_cap.position = Vector3(side * 0.78, arm_h + 1.18, 0.0)
		arm_cap.material_override = mat
		arm_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cactus.add_child(arm_cap)

	parent.add_child(cactus)
	return cactus

func _add_sandstone_butte(parent: Node3D, pos: Vector3, sc: float, col: Color, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var butte := Node3D.new()
	butte.position = pos
	butte.scale = Vector3.ONE * sc
	butte.rotation.y = yaw
	var mat := _get_prop_kit_mat("butte_%s" % col.to_html(false), col, 0.88, false)

	var widths: Array[float] = [1.85, 1.30, 0.82]
	var heights: Array[float] = [0.45, 0.55, 0.65]
	var y_accum := 0.0
	for i in range(3):
		var tier := MeshInstance3D.new()
		tier.mesh = _basalt_hex_mesh
		var h_m: float = 3.2 * heights[i]
		tier.scale = Vector3(widths[i], heights[i], widths[i] * 0.85)
		tier.position = Vector3(float(i) * 0.12, y_accum + h_m * 0.5, float(i % 2) * 0.08)
		tier.rotation.y = float(i) * 0.55
		tier.material_override = mat
		tier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		butte.add_child(tier)
		y_accum += h_m * 0.88

	parent.add_child(butte)
	return butte

func _add_basalt_columns(parent: Node3D, pos: Vector3, sc: float, with_ember: bool, col: Color, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var cluster := Node3D.new()
	cluster.position = pos
	cluster.scale = Vector3.ONE * sc
	cluster.rotation.y = yaw
	var rock_mat := _get_prop_kit_mat("basalt_%s" % col.to_html(false), col, 0.78, false)
	var ember_mat := _get_prop_kit_mat("basalt_ember", Color(0.95, 0.34, 0.12), 0.45, true, 0.72)

	var specs: Array[Array] = [
		[Vector3(0.0, 0.0, 0.0), Vector3(1.0, 1.15, 1.0), Vector2(0.04, -0.03)],
		[Vector3(0.68, 0.0, 0.28), Vector3(0.76, 0.82, 0.76), Vector2(-0.08, 0.06)],
		[Vector3(-0.55, 0.0, 0.48), Vector3(0.68, 0.65, 0.68), Vector2(0.06, 0.09)],
		[Vector3(-0.22, 0.0, -0.62), Vector3(0.72, 0.92, 0.72), Vector2(-0.05, -0.07)]
	]
	for idx in range(specs.size()):
		var sp: Array = specs[idx]
		var ofs: Vector3 = sp[0] as Vector3
		var csc: Vector3 = sp[1] as Vector3
		var tilt: Vector2 = sp[2] as Vector2
		var col_node := MeshInstance3D.new()
		col_node.mesh = _basalt_hex_mesh
		col_node.scale = csc
		col_node.position = ofs + Vector3(0.0, 1.6 * csc.y, 0.0)
		col_node.rotation = Vector3(tilt.x, float(idx) * 0.6, tilt.y)
		col_node.material_override = ember_mat if (with_ember and idx == 1) else rock_mat
		col_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(col_node)

	parent.add_child(cluster)
	return cluster

func _add_crystal_cluster(parent: Node3D, pos: Vector3, sc: float, col: Color, emissive: bool, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var cluster := Node3D.new()
	cluster.position = pos
	cluster.scale = Vector3.ONE * sc
	cluster.rotation.y = yaw

	# Cool glacial #3B8CC4 tint when near-white/cyan, restrained emission <= 0.28
	var eff_col: Color = Color(0.231, 0.549, 0.769) if (col.r > 0.50 and col.b > 0.85) else col
	var mat := _get_prop_kit_mat("crystal_%s_%s" % [eff_col.to_html(false), "E" if emissive else "N"], eff_col, 0.22, emissive, 0.25)
	mat.metallic = 0.08

	# Textured stone pedestal so shards emerge from rock instead of piercing bare snow
	var pedestal := MeshInstance3D.new()
	pedestal.mesh = _unit_boulder_mesh
	pedestal.scale = Vector3(1.15, 0.50, 1.05)
	pedestal.position = Vector3(0.0, 0.20, 0.0)
	pedestal.material_override = _boulder_mat
	pedestal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cluster.add_child(pedestal)

	var chip := MeshInstance3D.new()
	chip.mesh = _boulder_chip_mesh
	chip.scale = Vector3(0.85, 0.65, 0.85)
	chip.position = Vector3(0.56, 0.14, -0.32)
	chip.rotation.y = 0.8
	chip.material_override = _boulder_mat
	chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cluster.add_child(chip)

	var shards: Array[Array] = [
		[Vector3(0.0, 0.28, 0.0), Vector3(1.05, 1.25, 1.05), Vector3(0.06, 0.0, -0.05)],
		[Vector3(0.36, 0.22, 0.22), Vector3(0.72, 0.92, 0.72), Vector3(0.28, 0.5, -0.22)],
		[Vector3(-0.32, 0.22, 0.26), Vector3(0.66, 0.82, 0.66), Vector3(0.24, 1.1, 0.30)],
		[Vector3(0.10, 0.22, -0.34), Vector3(0.60, 0.75, 0.60), Vector3(-0.32, 0.2, 0.14)]
	]
	for sp in shards:
		var ofs: Vector3 = sp[0] as Vector3
		var s_sc: Vector3 = sp[1] as Vector3
		var rot: Vector3 = sp[2] as Vector3
		var shard := MeshInstance3D.new()
		shard.mesh = _crystal_shard_mesh
		shard.scale = s_sc
		shard.position = ofs + Vector3(0.0, 1.05 * s_sc.y, 0.0)
		shard.rotation = rot
		shard.material_override = mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(shard)

	parent.add_child(cluster)
	return cluster

func _add_marsh_reeds(parent: Node3D, pos: Vector3, sc: float, yaw: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var tuft := Node3D.new()
	tuft.position = pos
	tuft.scale = Vector3.ONE * sc
	tuft.rotation.y = yaw
	var stalk_mat := _get_prop_kit_mat("reed_stalk", Color(0.26, 0.50, 0.32), 0.80, false)
	var head_mat := _get_prop_kit_mat("reed_head", Color(0.36, 0.22, 0.14), 0.86, false)

	for i in range(5):
		var ang: float = float(i) * TAU / 5.0
		var rad: float = 0.22
		var stalk := MeshInstance3D.new()
		stalk.mesh = _reed_stalk_mesh
		var h_sc: float = 0.85 + float(i % 3) * 0.18
		stalk.scale = Vector3(1.0, h_sc, 1.0)
		stalk.position = Vector3(cos(ang) * rad, 0.9 * h_sc, sin(ang) * rad)
		stalk.rotation = Vector3(sin(ang) * 0.14, 0.0, -cos(ang) * 0.14)
		stalk.material_override = stalk_mat
		stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tuft.add_child(stalk)

		if i % 2 == 0:
			var head := MeshInstance3D.new()
			head.mesh = _reed_head_mesh
			head.position = Vector3(cos(ang) * (rad + 0.12), 1.55 * h_sc, sin(ang) * (rad + 0.12))
			head.rotation = stalk.rotation
			head.material_override = head_mat
			head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tuft.add_child(head)

	parent.add_child(tuft)
	return tuft

func _add_boulder(parent: Node3D, pos: Vector3, sc: float) -> Node3D:
	_ensure_shared_chunk_resources()
	var glb_rock: Node3D = GlbAssetLibrary.instantiate("rock", false)
	if glb_rock != null:
		glb_rock.position = pos
		glb_rock.scale = Vector3.ONE * (sc * 1.45)
		glb_rock.rotation.y = fmod(absf(pos.x * 0.61 - pos.z * 0.43), TAU)
		parent.add_child(glb_rock)
		return glb_rock

	var cluster := Node3D.new()
	cluster.position = pos
	cluster.scale = Vector3.ONE * sc

	var rock := MeshInstance3D.new()
	rock.mesh = _unit_boulder_mesh
	rock.scale = Vector3(1.05, 0.88, 0.95)
	rock.position = Vector3(0.0, 0.38, 0.0)
	rock.material_override = _boulder_mat
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cluster.add_child(rock)

	var chip1 := MeshInstance3D.new()
	chip1.mesh = _boulder_chip_mesh
	chip1.position = Vector3(0.72, 0.22, 0.38)
	chip1.rotation.y = 0.7
	chip1.material_override = _boulder_mat
	chip1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cluster.add_child(chip1)

	var chip2 := MeshInstance3D.new()
	chip2.mesh = _boulder_chip_mesh
	chip2.scale = Vector3(0.75, 0.70, 0.80)
	chip2.position = Vector3(-0.62, 0.18, -0.45)
	chip2.material_override = _boulder_mat
	chip2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cluster.add_child(chip2)

	parent.add_child(cluster)
	return cluster

func _get_prop_kit_mat(key: String, col: Color, rough: float, emit: bool, emit_energy: float = 0.25) -> StandardMaterial3D:
	if _prop_kit_mats.has(key):
		return _prop_kit_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _clamp_terrain_albedo(col)
	mat.roughness = rough
	if emit:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = clampf(emit_energy, 0.0, 0.85)
	_prop_kit_mats[key] = mat
	return mat

func _add_chunk_skirt_surface(arr_mesh: ArrayMesh, origin_x: float, origin_z: float, grid: int, step: float, ratios: Array[int] = [1, 1, 1, 1], precomputed_edges: Dictionary = {}) -> void:
	var skirt_depth := 1.4
	var r_left: int = ratios[0] if ratios.size() >= 4 else 1
	var r_right: int = ratios[1] if ratios.size() >= 4 else 1
	var r_top: int = ratios[2] if ratios.size() >= 4 else 1
	var r_bottom: int = ratios[3] if ratios.size() >= 4 else 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var v_idx := 0
	var b_top: Dictionary = precomputed_edges.get("top", {}) as Dictionary
	var b_bottom: Dictionary = precomputed_edges.get("bottom", {}) as Dictionary
	var b_left: Dictionary = precomputed_edges.get("left", {}) as Dictionary
	var b_right: Dictionary = precomputed_edges.get("right", {}) as Dictionary

	var emit_skirt_seg := func(x0: float, z0: float, x1: float, z1: float, d0: Dictionary, d1: Dictionary) -> void:
		var y0: float
		var n0: Vector3
		var c0: Color
		var wb0: Color
		if not d0.is_empty():
			y0 = float(d0["y"])
			n0 = d0["n"] as Vector3
			c0 = d0["c"] as Color
			wb0 = d0["wb"] as Color
		else:
			y0 = get_terrain_height(x0, z0)
			n0 = get_terrain_normal(x0, z0)
			var a0 := _sample_terrain_vertex_attrs(x0, y0, z0, n0)
			c0 = a0["color"] as Color
			wb0 = a0["weights"] as Color
		var y1: float
		var n1: Vector3
		var c1: Color
		var wb1: Color
		if not d1.is_empty():
			y1 = float(d1["y"])
			n1 = d1["n"] as Vector3
			c1 = d1["c"] as Color
			wb1 = d1["wb"] as Color
		else:
			y1 = get_terrain_height(x1, z1)
			n1 = get_terrain_normal(x1, z1)
			var a1 := _sample_terrain_vertex_attrs(x1, y1, z1, n1)
			c1 = a1["color"] as Color
			wb1 = a1["weights"] as Color
		st.set_normal(n0)
		st.set_color(c0)
		st.set_uv(Vector2(x0 * 0.12, z0 * 0.12))
		st.set_custom(0, wb0)
		st.add_vertex(Vector3(x0, y0, z0))
		st.set_normal(n1)
		st.set_color(c1)
		st.set_uv(Vector2(x1 * 0.12, z1 * 0.12))
		st.set_custom(0, wb1)
		st.add_vertex(Vector3(x1, y1, z1))
		st.set_normal(n1)
		st.set_color(c1)
		st.set_uv(Vector2(x1 * 0.12, z1 * 0.12 + skirt_depth * 0.12))
		st.set_custom(0, wb1)
		st.add_vertex(Vector3(x1, y1 - skirt_depth, z1))
		st.set_normal(n0)
		st.set_color(c0)
		st.set_uv(Vector2(x0 * 0.12, z0 * 0.12 + skirt_depth * 0.12))
		st.set_custom(0, wb0)
		st.add_vertex(Vector3(x0, y0 - skirt_depth, z0))
		st.add_index(v_idx)
		st.add_index(v_idx + 1)
		st.add_index(v_idx + 2)
		st.add_index(v_idx)
		st.add_index(v_idx + 2)
		st.add_index(v_idx + 3)
		v_idx += 4

	for ix in range(0, grid, r_top):
		var ix1: int = mini(grid, ix + r_top)
		emit_skirt_seg.call(origin_x + float(ix) * step, origin_z, origin_x + float(ix1) * step, origin_z, b_top.get(ix, {}) as Dictionary, b_top.get(ix1, {}) as Dictionary)
	for ix in range(0, grid, r_bottom):
		var ix1: int = mini(grid, ix + r_bottom)
		emit_skirt_seg.call(origin_x + float(ix1) * step, origin_z + CHUNK_SIZE, origin_x + float(ix) * step, origin_z + CHUNK_SIZE, b_bottom.get(ix1, {}) as Dictionary, b_bottom.get(ix, {}) as Dictionary)
	for iz in range(0, grid, r_left):
		var iz1: int = mini(grid, iz + r_left)
		emit_skirt_seg.call(origin_x, origin_z + float(iz1) * step, origin_x, origin_z + float(iz) * step, b_left.get(iz1, {}) as Dictionary, b_left.get(iz, {}) as Dictionary)
	for iz in range(0, grid, r_right):
		var iz1: int = mini(grid, iz + r_right)
		emit_skirt_seg.call(origin_x + CHUNK_SIZE, origin_z + float(iz) * step, origin_x + CHUNK_SIZE, origin_z + float(iz1) * step, b_right.get(iz, {}) as Dictionary, b_right.get(iz1, {}) as Dictionary)
	st.generate_tangents()
	st.commit(arr_mesh)

func _build_contoured_river_mesh(origin_x: float, origin_z: float) -> ArrayMesh:
	var rgrid := 10
	var rstep := CHUNK_SIZE / float(rgrid)
	var stride := rgrid + 1
	var has_river := false
	var heights := PackedFloat32Array()
	var factors := PackedFloat32Array()
	heights.resize(stride * stride)
	factors.resize(stride * stride)
	for iz in range(stride):
		var wz := origin_z + float(iz) * rstep
		for ix in range(stride):
			var wx := origin_x + float(ix) * rstep
			var rf := get_river_factor(wx, wz)
			var th := get_terrain_height(wx, wz)
			var wy := maxf(-1.95, th + 0.55 * clampf(rf * 1.4, 0.0, 1.0))
			var idx := iz * stride + ix
			heights[idx] = wy
			factors[idx] = rf
			if rf > 0.36 and th > -1.3:
				has_river = true
	if not has_river:
		return null

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_count := 0
	for iz in range(rgrid):
		for ix in range(rgrid):
			var i00 := iz * stride + ix
			var i10 := i00 + 1
			var i01 := i00 + stride
			var i11 := i01 + 1
			var max_f := maxf(maxf(factors[i00], factors[i10]), maxf(factors[i01], factors[i11]))
			var max_y := maxf(maxf(heights[i00], heights[i10]), maxf(heights[i01], heights[i11]))
			if max_f < 0.24 or max_y <= -1.92:
				continue
			var coords: Array[Vector2i] = [
				Vector2i(ix, iz),
				Vector2i(ix + 1, iz),
				Vector2i(ix + 1, iz + 1),
				Vector2i(ix, iz + 1)
			]
			var indices: Array[int] = [i00, i10, i11, i01]
			for c_i in range(4):
				var gx := origin_x + float(coords[c_i].x) * rstep
				var gz := origin_z + float(coords[c_i].y) * rstep
				var gy := heights[indices[c_i]]
				var rf := factors[indices[c_i]]
				var bank := clampf(1.0 - rf, 0.0, 1.0)
				var alpha := clampf((rf - 0.20) * 2.2, 0.0, 0.90)
				st.set_normal(Vector3.UP)
				st.set_color(Color(bank, rf, 0.0, alpha))
				st.set_uv(Vector2(gx * 0.1, gz * 0.1))
				st.add_vertex(Vector3(gx, gy, gz))
			st.add_index(v_count)
			st.add_index(v_count + 1)
			st.add_index(v_count + 2)
			st.add_index(v_count)
			st.add_index(v_count + 2)
			st.add_index(v_count + 3)
			v_count += 4
	if v_count == 0:
		return null
	st.generate_tangents()
	return st.commit()

func _build_crossed_grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_i := 0
	for ang in [0.0, PI * 0.33, PI * 0.67]:
		var dx := cos(ang) * 0.24
		var dz := sin(ang) * 0.24
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.8, 1.0))
		st.add_vertex(Vector3(dx * 0.35, 0.62, dz * 0.35))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.2, 1.0))
		st.add_vertex(Vector3(-dx * 0.35, 0.62, -dz * 0.35))
		st.add_index(v_i)
		st.add_index(v_i + 1)
		st.add_index(v_i + 2)
		st.add_index(v_i)
		st.add_index(v_i + 2)
		st.add_index(v_i + 3)
		v_i += 4
	return st.commit()

func _build_pebble_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.14, 0.0)
	var ring: Array[Vector3] = [
		Vector3(0.16, 0.0, 0.0),
		Vector3(0.05, 0.0, 0.15),
		Vector3(-0.14, 0.0, 0.08),
		Vector3(-0.12, 0.0, -0.11),
		Vector3(0.08, 0.0, -0.14)
	]
	for i in range(ring.size()):
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := (b - a).cross(top - a).normalized()
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(a)
		st.set_normal(n)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(b)
		st.set_normal(n)
		st.set_uv(Vector2(0.5, 0.4))
		st.add_vertex(top)
	return st.commit()

func _add_chunk_ground_cover(chunk_root: Node3D, coord: Vector2i, origin_x: float, origin_z: float, center_x: float, center_z: float) -> void:
	var lod := get_chunk_lod_level(coord)
	if lod >= 2 or Vector2(center_x, center_z).length() < 26.0:
		return
	var is_8gb: bool = (optimizer != null and optimizer.is_8gb_hdd_profile_active)
	var target_count: int = 24 if (is_8gb or lod == 1) else 56
	var biome := get_biome_at(center_x, center_z)
	var use_pebbles := biome in ["Sunscorch Desert", "Crimson Canyons", "Obsidian Ashlands", "Skyreach Peaks", "Frostpeak Tundra", "Starfall Plateau"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _ground_pebble_mesh if use_pebbles else _ground_grass_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = int((world_seed * 1103515245) ^ (coord.x * 19349663) ^ (coord.y * 83492791))
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var base_col := _biome_base_color(biome)
	for _i in range(target_count):
		var gx := origin_x + rng.randf_range(0.6, CHUNK_SIZE - 0.6)
		var gz := origin_z + rng.randf_range(0.6, CHUNK_SIZE - 0.6)
		if Vector2(gx, gz).length() < 26.0:
			continue
		if gx >= 10.0 and gx <= 33.0 and gz >= 40.0 and gz <= 56.0:
			continue
		var gy := get_terrain_height(gx, gz)
		if gy < -0.6:
			continue
		if not is_position_inside_building(Vector3(gx, gy, gz), 4.5).is_empty():
			continue
		var n := get_terrain_normal(gx, gz)
		if n.y < 0.72:
			continue
		var sc := rng.randf_range(0.75, 1.45)
		if biome == "Mirrorlake Marshes":
			sc *= 1.35
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc))
		transforms.append(Transform3D(b, Vector3(gx, gy, gz)))
		var tint := base_col.lightened(rng.randf_range(0.04, 0.18)) if not use_pebbles else base_col.darkened(rng.randf_range(0.05, 0.18))
		colors.append(_clamp_terrain_albedo(tint))

	if transforms.is_empty():
		return
	mm.instance_count = transforms.size()
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])
		mm.set_instance_color(idx, colors[idx])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _ground_cover_mat
	mmi.visibility_range_end = 48.0
	mmi.visibility_range_end_margin = 6.0
	chunk_root.add_child(mmi)

func _get_placed_mat(key: String, col: Color, emit: bool = false) -> StandardMaterial3D:
	if _placed_mats.has(key):
		return _placed_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.65
	if emit:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.6
	_placed_mats[key] = mat
	return mat

func _spawn_placed_object_node(parent: Node3D, obj: Dictionary) -> Node3D:
	_ensure_shared_chunk_resources()
	var raw_pos = obj.get("pos", [0.0, 0.0, 0.0])
	if not (raw_pos is Array) or (raw_pos as Array).size() != 3:
		return null
	var pa := raw_pos as Array
	var wp := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	var stype := String(obj.get("type", "block"))
	var rot_y := float(obj.get("rot_y", 0.0))
	var root := StaticBody3D.new()
	root.name = String(obj.get("id", stype))
	root.position = wp
	root.rotation.y = rot_y

	match stype:
		"block":
			var mi := MeshInstance3D.new()
			mi.mesh = _block_mesh
			mi.position.y = 1.0
			mi.material_override = _get_placed_mat("block", Color(0.56, 0.56, 0.58))
			root.add_child(mi)
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(2.0, 2.0, 2.0)
			cs.shape = bx
			cs.position.y = 1.0
			root.add_child(cs)
		"wall":
			var mi := MeshInstance3D.new()
			mi.mesh = _wall_mesh
			mi.position.y = 1.4
			mi.material_override = _get_placed_mat("wall", Color(0.46, 0.30, 0.18))
			root.add_child(mi)
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(2.2, 2.8, 0.45)
			cs.shape = bx
			cs.position.y = 1.4
			root.add_child(cs)
		"torch":
			var glb_torch: Node3D = GlbAssetLibrary.instantiate("torch", false)
			if glb_torch != null:
				glb_torch.scale = Vector3.ONE * 2.4
				root.add_child(glb_torch)
			else:
				var post := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.07
				cyl.bottom_radius = 0.11
				cyl.height = 2.2
				post.mesh = cyl
				post.position.y = 1.1
				post.material_override = _get_placed_mat("torch_post", Color(0.32, 0.22, 0.12))
				root.add_child(post)
			var flame := OmniLight3D.new()
			flame.position.y = 2.35
			flame.light_color = Color(1.0, 0.72, 0.28)
			flame.light_energy = 2.4
			flame.omni_range = 16.0
			flame.shadow_enabled = false
			flame.light_bake_mode = Light3D.BAKE_DISABLED
			root.add_child(flame)
		"bed":
			var bid: String = String(obj.get("id", "placed_bed_%d_%d" % [int(obj.get("x", 0.0)), int(obj.get("z", 0.0))]))
			var styled_bed: StaticBody3D = SleepAndInsomniaSystem.build_stylized_bed_node(
				String(obj.get("style", "camp_wooden")),
				"CAMP BED [E to Rest & Set Respawn]",
				bid
			)
			root.add_child(styled_bed)
			if sleep_system != null:
				sleep_system.register_bed(
					bid,
					Vector3(float(obj.get("x", 0.0)), float(obj.get("y", 0.0)), float(obj.get("z", 0.0))),
					String(obj.get("style", "camp_wooden")),
					"Camp Bed"
				)
		"portal":
			var arch := MeshInstance3D.new()
			arch.mesh = _portal_mesh
			arch.position.y = 1.65
			arch.rotation_degrees.x = 90.0
			arch.material_override = _get_placed_mat("portal", Color(0.28, 0.92, 1.0), true)
			root.add_child(arch)
			var lbl: Label3D = BillboardLabelHelper.create_label(String(obj.get("label", "ASTRAL PORTAL [E]")), Vector3(0.0, 3.4, 0.0), "portal", Color(0.45, 0.96, 1.0))
			root.add_child(lbl)
	parent.add_child(root)
	return root

func _erase_warm_cache_for_coord(coord: Vector2i) -> void:
	var prefix := "%d,%d|" % [coord.x, coord.y]
	for k in _warm_mesh_cache.keys():
		if String(k).begins_with(prefix):
			_warm_mesh_cache.erase(k)
			_warm_cache_order.erase(k)

func rebuild_chunk_immediately(coord: Vector2i) -> void:
	_erase_warm_cache_for_coord(coord)
	if chunk_nodes.has(coord):
		var old_node: Node = chunk_nodes[coord]
		if is_instance_valid(old_node):
			if old_node.get_parent() == self:
				remove_child(old_node)
			_clear_meshes_recursive(old_node)
			old_node.free()
		chunk_nodes.erase(coord)
		chunk_lod_levels.erase(coord)
		_chunk_border_sigs.erase(coord)
	_chunk_props.erase(coord)
	_chunk_placed_nodes.erase(coord)
	_suppress_chunk_built_signal = true
	_build_chunk_mesh(coord)
	_suppress_chunk_built_signal = false

func find_nearest_mineable(world_pos: Vector3, max_dist: float = 5.2) -> Dictionary:
	var c := world_to_chunk(world_pos)
	var best: Dictionary = {}
	var best_d := max_dist
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cc := Vector2i(c.x + dx, c.y + dz)
			if not _chunk_props.has(cc):
				continue
			var list: Array = _chunk_props[cc] as Array
			for item in list:
				if item is Dictionary:
					var d_item: Dictionary = item as Dictionary
					var n = d_item.get("node")
					if n != null and is_instance_valid(n):
						var dist := world_pos.distance_to(d_item["pos"] as Vector3)
						if dist < best_d:
							best_d = dist
							best = d_item.duplicate()
							best["coord"] = cc
	return best

func harvest_prop(coord: Vector2i, prop_idx: int) -> Dictionary:
	var kind := "Resource Node"
	var mat_name := "Stone Block"
	var qty := 1
	var gold := 4
	var pos := Vector3.ZERO
	var burst_col := Color(0.42, 0.92, 1.0, 0.92)
	if _chunk_props.has(coord):
		var list: Array = _chunk_props[coord] as Array
		for i in range(list.size() - 1, -1, -1):
			var d_item: Dictionary = list[i] as Dictionary
			if int(d_item.get("idx", -1)) == prop_idx:
				kind = String(d_item.get("kind", kind))
				mat_name = String(d_item.get("material", mat_name))
				qty = int(d_item.get("qty", 1))
				gold = int(d_item.get("gold", 4))
				pos = d_item.get("pos", Vector3.ZERO) as Vector3
				var n = d_item.get("node")
				if n != null and is_instance_valid(n):
					_clear_meshes_recursive(n as Node)
					(n as Node).queue_free()
				list.remove_at(i)
				break
	for odef_var in ORE_DEFS:
		var odef: Dictionary = odef_var as Dictionary
		if String(odef.get("kind", "")) == kind:
			var ec: Color = odef.get("emit", Color(0.42, 0.92, 1.0)) as Color
			burst_col = Color(ec.r, ec.g, ec.b, 0.95)
			break
	if region_store != null:
		region_store.mark_prop_cleared(coord, prop_idx)
	if pos != Vector3.ZERO:
		spawn_vfx_burst(pos + Vector3(0.0, 0.85, 0.0), burst_col, 1.15, false)
	return {"ok": true, "kind": kind, "material": mat_name, "qty": qty, "gold": gold, "pos": pos, "emit": burst_col}

func sculpt_terrain(world_pos: Vector3, radius: float, delta_y: float) -> Array[Vector2i]:
	if Vector2(world_pos.x, world_pos.z).length() < 24.0:
		return []
	if region_store == null:
		return []
	var affected := region_store.apply_height_brush(world_pos, radius, delta_y, CHUNK_SIZE)
	for coord in affected:
		if chunk_nodes.has(coord):
			rebuild_chunk_immediately(coord)
		else:
			_erase_warm_cache_for_coord(coord)
	spawn_vfx_burst(world_pos + Vector3(0, 0.4, 0), Color(0.82, 0.68, 0.36, 0.85), 1.1, false)
	return affected

func place_structure(struct_type: String, world_pos: Vector3, rot_y: float) -> Dictionary:
	if region_store == null:
		return {"ok": false, "message": "Region store not ready."}
	var snap_pos := world_pos
	if struct_type in ["block", "wall"]:
		snap_pos.x = roundf(world_pos.x * 0.5) * 2.0
		snap_pos.z = roundf(world_pos.z * 0.5) * 2.0
		snap_pos.y = maxf(get_terrain_height(snap_pos.x, snap_pos.z), floorf(world_pos.y * 0.5) * 2.0)
	else:
		snap_pos.y = get_terrain_height(snap_pos.x, snap_pos.z)
	var coord := world_to_chunk(snap_pos)
	var oid := "%s_%d_%d" % [struct_type, Time.get_ticks_msec(), randi() % 10000]
	var lbl := "Astral Portal (%s)" % get_region_name(snap_pos) if struct_type == "portal" else struct_type.capitalize()
	var obj := {
		"id": oid,
		"type": struct_type,
		"pos": [snap_pos.x, snap_pos.y, snap_pos.z],
		"rot_y": rot_y,
		"label": lbl
	}
	region_store.add_placed_object(coord, obj)
	if chunk_nodes.has(coord):
		var cnode: StaticBody3D = chunk_nodes[coord] as StaticBody3D
		var pnode := _spawn_placed_object_node(cnode, obj)
		if pnode != null:
			if not _chunk_placed_nodes.has(coord):
				_chunk_placed_nodes[coord] = {}
			(_chunk_placed_nodes[coord] as Dictionary)[oid] = pnode
	if struct_type == "portal" and teleport_system != null:
		teleport_system.register_waygate("portal_" + oid, lbl, snap_pos, true, null)
		placed_portal_changed.emit()
	spawn_vfx_burst(snap_pos + Vector3(0, 0.9, 0), Color(0.36, 0.94, 1.0, 0.85), 0.9, false)
	return {"ok": true, "id": oid, "coord": coord, "pos": snap_pos, "type": struct_type}

func remove_nearest_placed_structure(world_pos: Vector3, max_dist: float = 5.5) -> Dictionary:
	if region_store == null:
		return {"ok": false}
	var c := world_to_chunk(world_pos)
	var best_dist := max_dist
	var best_coord := Vector2i.ZERO
	var best_id := ""
	var best_type := ""
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cc := Vector2i(c.x + dx, c.y + dz)
			for obj in region_store.get_placed_objects(cc):
				if obj is Dictionary:
					var od: Dictionary = obj as Dictionary
					var pa: Array = od.get("pos", [])
					if pa.size() == 3:
						var wp := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
						var dist := world_pos.distance_to(wp)
						if dist < best_dist:
							best_dist = dist
							best_coord = cc
							best_id = String(od.get("id", ""))
							best_type = String(od.get("type", ""))
	if best_id.is_empty():
		return {"ok": false}
	region_store.remove_placed_object(best_coord, best_id)
	if _chunk_placed_nodes.has(best_coord):
		var map: Dictionary = _chunk_placed_nodes[best_coord] as Dictionary
		if map.has(best_id):
			var n = map[best_id]
			if n != null and is_instance_valid(n):
				_clear_meshes_recursive(n as Node)
				(n as Node).queue_free()
			map.erase(best_id)
	if best_type == "portal" and teleport_system != null:
		teleport_system.unregister_waygate("portal_" + best_id)
		placed_portal_changed.emit()
	return {"ok": true, "id": best_id, "type": best_type}

func find_nearest_placed_of_type(world_pos: Vector3, struct_type: String, max_dist: float = 4.5) -> Dictionary:
	if region_store == null:
		return {}
	var c := world_to_chunk(world_pos)
	var best: Dictionary = {}
	var best_d := max_dist
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cc := Vector2i(c.x + dx, c.y + dz)
			for obj in region_store.get_placed_objects(cc):
				if obj is Dictionary and String((obj as Dictionary).get("type", "")) == struct_type:
					var od: Dictionary = obj as Dictionary
					var pa: Array = od.get("pos", [])
					if pa.size() == 3:
						var wp := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
						var dist := world_pos.distance_to(wp)
						if dist < best_d:
							best_d = dist
							best = {"id": String(od.get("id", "")), "type": struct_type, "pos": wp, "coord": cc}
	return best

func _on_optimizer_chunk_evicted(coord: Vector2i) -> void:
	if chunk_nodes.has(coord) and not _evicted_chunk_coords.has(coord):
		_evicted_chunk_coords.append(coord)

func _prune_evicted_chunk_nodes() -> void:
	if optimizer == null:
		return
	if not optimizer.chunk_evicted.is_connected(_on_optimizer_chunk_evicted):
		optimizer.chunk_evicted.connect(_on_optimizer_chunk_evicted)
		# Initial sync in case evictions occurred before signal connection
		for coord in chunk_nodes.keys():
			if not optimizer.active_chunk_ring.has(coord) and not _evicted_chunk_coords.has(coord):
				_evicted_chunk_coords.append(coord)
	if _evicted_chunk_coords.is_empty():
		return
	var evicted := false
	for coord in _evicted_chunk_coords:
		if optimizer.active_chunk_ring.has(coord):
			continue
		if chunk_nodes.has(coord):
			var node: Node = chunk_nodes[coord]
			if is_instance_valid(node):
				_clear_meshes_recursive(node)
				node.queue_free()
			chunk_nodes.erase(coord)
			chunk_lod_levels.erase(coord)
			_chunk_border_sigs.erase(coord)
			_chunk_props.erase(coord)
			_chunk_placed_nodes.erase(coord)
			evicted = true
	_evicted_chunk_coords.clear()
	if evicted and region_store != null:
		region_store.evict_clean_regions(last_player_chunk)

func _build_hub_landmarks() -> void:
	_make_station("RealisticForge", Vector3(-8, 0.0, -6), Vector3(3.2, 2.8, 2.6), Color(0.85, 0.35, 0.12), "REALISTIC FORGE [E]")
	_make_station("RitualCauldron", Vector3(8, 0.0, -6), Vector3(1.28, 0.92, 1.28), Color(0.32, 0.78, 0.92), "RITUAL CAULDRON [E]")
	_make_station("MerchantStall", Vector3(11, 0.0, 6), Vector3(3.6, 3.0, 2.4), Color(0.75, 0.56, 0.22), "MERCHANT SHOP [E]")
	for tpos in [Vector3(-5, 0, -5), Vector3(5, 0, -5), Vector3(-5, 0, 5), Vector3(5, 0, 5)]:
		_make_standing_torch(tpos)

func _make_station(station_name: String, pos: Vector3, size: Vector3, glow_color: Color, label_text: String) -> void:
	var body := StaticBody3D.new()
	body.name = station_name
	var ground_y: float = get_terrain_height(pos.x, pos.z)
	body.position = Vector3(pos.x, ground_y, pos.z)

	var asset_id: String = ""
	if station_name == "RealisticForge":
		asset_id = "prop_01"
	elif station_name == "RitualCauldron":
		asset_id = "prop_02"
	elif station_name == "MerchantStall":
		asset_id = "prop_03"

	var glb_node: Node3D = Model3DLoader.load_asset(asset_id, optimizer) if not asset_id.is_empty() else null
	if glb_node != null:
		body.add_child(glb_node)
		# Add subtle studio craft props around the station
		if station_name == "RealisticForge":
			var anvil_hammer: Node3D = GlbAssetLibrary.instantiate("hammer", false)
			if anvil_hammer != null:
				anvil_hammer.position = Vector3(1.05, 0.78, 0.45)
				anvil_hammer.rotation_degrees = Vector3(85.0, 22.0, 0.0)
				body.add_child(anvil_hammer)
		elif station_name == "MerchantStall":
			var crate: Node3D = GlbAssetLibrary.instantiate("crate", false)
			if crate != null:
				crate.position = Vector3(-1.45, 0.0, 0.65)
				body.add_child(crate)
			var barrel: Node3D = GlbAssetLibrary.instantiate("barrel", false)
			if barrel != null:
				barrel.position = Vector3(1.55, 0.0, 0.55)
				body.add_child(barrel)
	else:
		var table: Node3D = GlbAssetLibrary.instantiate("house_basic" if station_name == "MerchantStall" else "table", true)
		if table != null:
			body.add_child(table)
		var lantern: Node3D = GlbAssetLibrary.instantiate("lantern", false)
		if lantern != null:
			lantern.position = Vector3(0.35, 0.76, 0.15)
			body.add_child(lantern)

	var accent_light := OmniLight3D.new()
	accent_light.position = Vector3(0.0, maxf(1.2, size.y * 0.65), 0.35)
	accent_light.light_color = glow_color
	accent_light.omni_range = 8.0
	accent_light.shadow_enabled = false
	accent_light.light_bake_mode = Light3D.BAKE_DISABLED
	WorldDressingHelper._tag_practical_light(accent_light, 0.95)
	body.add_child(accent_light)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y * 0.5
	body.add_child(col)

	var lbl: Label3D = BillboardLabelHelper.create_label(label_text, Vector3(0.0, size.y + 0.9, 0.0), "station", Color.WHITE)
	body.add_child(lbl)
	_add_landmark_child(body)

func _make_standing_torch(pos: Vector3) -> void:
	var torch := Node3D.new()
	torch.position = Vector3(pos.x, get_terrain_height(pos.x, pos.z), pos.z)
	var lamp_glb: Node3D = GlbAssetLibrary.instantiate("lamp_post", true)
	if lamp_glb != null:
		torch.add_child(lamp_glb)
	else:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.12
		cyl.height = 2.6
		post.mesh = cyl
		post.position.y = 1.3
		torch.add_child(post)
	var flame := OmniLight3D.new()
	flame.position.y = 3.15 if lamp_glb != null else 2.75
	flame.light_color = Color(1.0, 0.74, 0.38)
	flame.omni_range = 12.5
	flame.shadow_enabled = false
	flame.light_bake_mode = Light3D.BAKE_DISABLED
	WorldDressingHelper._tag_practical_light(flame, 1.15)
	torch.add_child(flame)
	_add_landmark_child(torch)

func _build_grapple_spires() -> void:
	var spire_positions := [
		Vector3(0, 0, -28), Vector3(-24, 0, -22), Vector3(24, 0, -22),
		Vector3(-28, 0, 12), Vector3(28, 0, 12), Vector3(0, 0, 32),
		Vector3(-44, 0, -40), Vector3(44, 0, -40)
	]
	for i in range(spire_positions.size()):
		var p: Vector3 = spire_positions[i]
		_add_landmark_child(WorldDressingHelper.build_grapple_watchtower(i, get_terrain_height(p.x, p.z), Vector2(p.x, p.z)))

func _build_pathway_shrines() -> void:
	pathway_shrines.clear()
	var shrine_coords := [
		{"name": "Misty Hill Shrine", "pos": Vector3(-34, 0, -18)},
		{"name": "Riverbend Altar", "pos": Vector3(36, 0, 18)},
		{"name": "Forgotten Spire Relic", "pos": Vector3(0, 0, -52)},
		{"name": "Western Fog Monolith", "pos": Vector3(-48, 0, 34)},
		{"name": "Coastal Sea-Mist Shrine", "pos": Vector3(58, 0, -32)}
	]
	for fs in FAR_SHRINES:
		var fp: Vector2 = fs["pos"]
		shrine_coords.append({"name": String(fs["name"]), "pos": Vector3(fp.x, 0, fp.y)})
	for i in range(shrine_coords.size()):
		var sc: Dictionary = shrine_coords[i]
		var base_p: Vector3 = sc["pos"]
		var sx: float = base_p.x
		var sz: float = base_p.z
		var y := get_terrain_height(sx, sz)
		if y < 0.85:
			var dry := find_dry_land_xz(sx, sz, 0.90, 56.0, true)
			sx = dry.x
			sz = dry.y
			y = maxf(get_terrain_height(sx, sz), 0.85)
		var world_p := Vector3(sx, y, sz)
		var shrine := StaticBody3D.new()
		shrine.name = "PathwayShrine_%d" % i
		shrine.position = world_p
		var shrine_glb: Node3D = Model3DLoader.load_asset("prop_04", optimizer)
		if shrine_glb != null:
			shrine.add_child(shrine_glb)
		else:
			var pillar := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.55
			cyl.bottom_radius = 0.85
			cyl.height = 2.6
			pillar.mesh = cyl
			pillar.position.y = 1.3
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.28, 0.14, 0.42)
			mat.metallic = 0.4
			mat.roughness = 0.35
			mat.emission_enabled = true
			mat.emission = Color(0.66, 0.32, 0.96)
			mat.emission_energy_multiplier = 0.85
			pillar.material_override = mat
			shrine.add_child(pillar)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.95
		shape.height = 3.2
		col.shape = shape
		col.position.y = 1.6
		shrine.add_child(col)
		var light := OmniLight3D.new()
		light.position.y = 2.8
		light.light_color = Color(0.72, 0.38, 1.0)
		light.light_energy = 2.2
		light.omni_range = 16.0
		light.shadow_enabled = false
		light.light_bake_mode = Light3D.BAKE_DISABLED
		shrine.add_child(light)
		var lbl: Label3D = BillboardLabelHelper.create_label("UNKNOWN PATHWAY SHRINE [E]", Vector3(0.0, 4.5, 0.0), "shrine", Color(0.88, 0.72, 1.0))
		shrine.add_child(lbl)
		_add_landmark_child(shrine)
		pathway_shrines.append({"id": "shrine", "label": String(sc["name"]), "pos": Vector3(sx, y + 1.2, sz), "range": 5.5})
	_rebuild_shrine_spatial_grid()

func _build_voiced_npcs() -> void:
	npcs.clear()
	var defs := [
		# Dawnlight Hub Plaza (7 NPCs — Hogwarts Legacy-style living hub)
		{"id": "npc_forgemaster", "name": "Forgemaster Kaelen", "pos": Vector3(-6.2, 0, -6.0), "color": Color(0.68, 0.28, 0.16)},
		{"id": "npc_alchemist",   "name": "Alchemist Vesper",   "pos": Vector3(6.2, 0, -6.0),  "color": Color(0.24, 0.56, 0.72)},
		{"id": "npc_merchant",    "name": "Merchant Amara",     "pos": Vector3(9.2, 0, 6.0),   "color": Color(0.76, 0.58, 0.22)},
		{"id": "npc_archivist",   "name": "Archivist Maren",    "pos": Vector3(-11.0, 0, 5.5), "color": Color(0.32, 0.26, 0.54)},
		{"id": "npc_constable",   "name": "Constable Bram",     "pos": Vector3(0.0, 0, 14.5),  "color": Color(0.18, 0.26, 0.42)},
		{"id": "npc_oracle",      "name": "Oracle Sybil",       "pos": Vector3(-4.5, 0, 11.0), "color": Color(0.58, 0.22, 0.52)},
		{"id": "npc_barkeep",     "name": "Barkeep Doren",      "pos": Vector3(13.5, 0, -2.0), "color": Color(0.56, 0.34, 0.18)},
		# Tinkertown Clockwork District (3 NPCs)
		{"id": "npc_orin",        "name": "Machinist Orin (Tinkertown)", "pos": Vector3(63.0, 0, 50.0), "color": Color(0.84, 0.56, 0.18)},
		{"id": "npc_tilda",       "name": "Clocksmith Tilda",            "pos": Vector3(72.5, 0, 52.0), "color": Color(0.74, 0.44, 0.20)},
		{"id": "npc_vane",        "name": "Inventor Vane",               "pos": Vector3(66.0, 0, 60.5), "color": Color(0.32, 0.62, 0.76)},
		# Harbor of Dawn (3 NPCs — standing squarely on the timber Harbor Pier & Causeway deck)
		{"id": "npc_captain",     "name": "Captain Thorne",     "pos": Vector3(130.0, 0, -1.5), "color": Color(0.18, 0.30, 0.52)},
		{"id": "npc_rell",        "name": "Quartermaster Rell", "pos": Vector3(120.0, 0, 0.6),  "color": Color(0.46, 0.38, 0.26)},
		{"id": "npc_isolde",      "name": "Navigator Isolde",   "pos": Vector3(136.0, 0, 1.8),  "color": Color(0.22, 0.48, 0.58)},
		# Biome Outpost Guides (3 NPCs)
		{"id": "npc_sylva",       "name": "Ranger Sylva (Whisperwoods)", "pos": Vector3(-42.0, 0, -24.0), "color": Color(0.20, 0.50, 0.26)},
		{"id": "npc_tariq",       "name": "Nomad Tariq (Desert)",        "pos": Vector3(52.0, 0, -34.0),  "color": Color(0.82, 0.62, 0.32)},
		{"id": "npc_bjorn",       "name": "Frostwarden Bjorn (Tundra)",  "pos": Vector3(-52.0, 0, 36.0),  "color": Color(0.68, 0.80, 0.90)},
		# Blox Fruits-Style Voiced Aura (Haki) Tutors (2 NPCs)
		{"id": "npc_armament_tutor",    "name": "Master Kenji (Armament Aura Tutor)",     "pos": Vector3(34.0, 0, 18.0),   "color": Color(0.14, 0.12, 0.18)},
		{"id": "npc_observation_tutor", "name": "Seer Kora (Observation Instinct Tutor)", "pos": Vector3(-28.0, 0, -34.0), "color": Color(0.26, 0.52, 0.78)}
	]
	for d in defs:
		_spawn_npc(String(d["id"]), String(d["name"]), d["pos"], d["color"])
	AcademyAndArchitectureBuilder.spawn_academy_and_guild_npcs(self, Callable(self, "_add_landmark_child"), npcs)

func _spawn_npc(npc_id: String, npc_name: String, bp: Vector3, npc_color: Color) -> void:
	var px: float = bp.x
	var pz: float = bp.z
	var gy: float = get_terrain_height(px, pz)
	# Harbor Pier NPCs stand squarely on the timber pier/causeway deck (top y = -0.80, well above sea -2.2)
	if npc_id in ["npc_captain", "npc_rell", "npc_isolde"] and px >= 112.0 and px <= 152.0 and absf(pz) <= 3.8:
		gy = -0.80
	else:
		if Vector2(px, pz).length() >= 24.0 and gy < 0.85:
			var dry := find_dry_land_xz(px, pz, 0.90, 56.0)
			px = dry.x
			pz = dry.y
			gy = get_terrain_height(px, pz)
		var bhit: Dictionary = is_position_inside_building(Vector3(px, gy + 1.0, pz), 0.0)
		if not bhit.is_empty():
			gy = (bhit["center"] as Vector3).y
	var wp := Vector3(px, gy, pz)
	var npc := Node3D.new()
	npc.name = npc_id
	npc.position = wp
	var to_center := Vector3(-px, 0.0, -pz)
	if to_center.length_squared() > 1.0:
		npc.rotation.y = atan2(-to_center.x, -to_center.z)

	# Insert NPC into WorldLandmarks BEFORE binding/advancing AnimationTree so frame-0 pose applies in-tree!
	_add_landmark_child(npc)

	var rig := HumanoidRig.new()
	rig.name = "NpcHumanoidRig"
	if not rig.try_adopt_external_glb("res://assets/models/npcs/%s.glb" % npc_id):
		rig.try_adopt_external_glb("res://assets/models/npcs/npc_default.glb")
	npc.add_child(rig)

	var h := absi(npc_id.hash())
	var skins := GameCatalog.ARK_ANIME_SKIN_TONES.values()
	var hairs := GameCatalog.ARK_ANIME_HAIR_COLORS.values()
	var styles := GameCatalog.HAIR_STYLES
	var gear := "None"
	if npc_id == "npc_captain" or npc_id == "npc_isolde":
		gear = "Captain Tricorne"
	elif npc_id in ["npc_orin", "npc_tilda", "npc_vane"]:
		gear = "Brass Steam Goggles"
	elif npc_id == "npc_oracle" or npc_id == "npc_observation_tutor":
		gear = "Mystic Cowl"
	elif npc_id == "npc_archivist" or npc_id == "npc_constable":
		gear = "Victorian Top Hat"
	elif npc_id == "npc_armament_tutor":
		gear = "Silver Circlet"

	rig.apply_appearance({
		"skin": skins[h % skins.size()],
		"hair_color": hairs[(h / 3) % hairs.size()],
		"hair_style": styles[(h / 5) % styles.size()],
		"eye_color": Color(0.95, 0.78, 0.28),
		"build": Vector3.ONE,
		"palette": {"coat": npc_color, "accent": Color(0.84, 0.68, 0.28)},
		"headgear": gear,
		"facial_feature": "None",
		"race": "Human"
	})

	var anim := HumanoidAnimator.new()
	anim.name = "NpcAnimator"
	npc.add_child(anim)
	anim.bind(rig)
	var phase_seed := float(h % 19) * 0.11
	var posed_now := anim.is_ready()
	anim.update(0.05 + phase_seed, {
		"vel_local": Vector3.ZERO,
		"max_speed": 10.0,
		"on_floor": true,
		"is_flying": false,
		"is_crouching": false,
		"is_aiming": false,
		"is_seated": false,
		"is_grappling": false,
		"look_yaw": 0.0,
		"look_pitch": 0.0,
		"world": self
	})

	var lbl: Label3D = BillboardLabelHelper.create_label("%s [E to Talk]" % npc_name, Vector3(0.0, 2.18, 0.0), "npc", Color(1.0, 0.94, 0.75))
	npc.add_child(lbl)

	npcs.append({"id": npc_id, "name": npc_name, "pos": wp, "node": npc, "rig": rig, "anim": anim, "initial_posed": posed_now, "phase_seed": phase_seed})

func _update_npcs_articulation(delta: float) -> void:
	var focus_pos: Vector3 = _get_label_camera_pos()
	for entry in npcs:
		var npc_node := entry.get("node") as Node3D
		var anim := entry.get("anim") as HumanoidAnimator
		if npc_node == null or anim == null or not is_instance_valid(npc_node):
			continue
		var initial_posed: bool = bool(entry.get("initial_posed", false))
		if not initial_posed and anim.is_ready():
			# Guarantee 100% of NPCs leave T-pose on frame 0 regardless of distance (Chronicler intro cutscene safe!)
			anim.update(0.05 + float(entry.get("phase_seed", 0.0)), {
				"vel_local": Vector3.ZERO,
				"max_speed": 10.0,
				"on_floor": true,
				"is_flying": false,
				"is_crouching": false,
				"is_aiming": false,
				"is_seated": false,
				"is_grappling": false,
				"look_yaw": 0.0,
				"look_pitch": 0.0,
				"world": self
			})
			entry["initial_posed"] = true
			initial_posed = true
		var npc_gp: Vector3 = npc_node.global_position if npc_node.is_inside_tree() else npc_node.position
		var d2 := minf(npc_gp.distance_squared_to(last_player_pos), npc_gp.distance_squared_to(focus_pos))
		if d2 > 96.0 * 96.0:
			continue
		var look_yaw := 0.0
		var look_pitch := 0.0
		var d2_player := npc_gp.distance_squared_to(last_player_pos)
		if d2_player <= 12.0 * 12.0:
			var to_p := (last_player_pos + Vector3(0.0, 1.55, 0.0)) - (npc_gp + Vector3(0.0, 1.60, 0.0))
			var flat := Vector3(to_p.x, 0.0, to_p.z)
			if flat.length_squared() > 0.04:
				var desired_yaw := atan2(-flat.x, -flat.z)
				if d2_player <= 6.0 * 6.0:
					npc_node.rotation.y = lerp_angle(npc_node.rotation.y, desired_yaw, clampf(delta * 3.5, 0.0, 1.0))
				look_yaw = wrapf(desired_yaw - npc_node.rotation.y, -PI, PI)
				look_pitch = clampf(atan2(to_p.y, flat.length()), -0.45, 0.45)
		anim.update(delta, {
			"vel_local": Vector3.ZERO,
			"max_speed": 10.0,
			"on_floor": true,
			"is_flying": false,
			"is_crouching": false,
			"is_aiming": false,
			"is_seated": false,
			"is_grappling": false,
			"look_yaw": look_yaw,
			"look_pitch": look_pitch,
			"world": self
		})

func _build_astral_waygates() -> void:
	if teleport_system == null:
		return
	var gate_defs := [
		{"id": "hub", "name": "Dawnlight Hub Waygate", "pos": Vector3(0, 0, -14), "unlocked": true},
		{"id": "tinkertown", "name": "Tinkertown Clockwork Gate", "pos": Vector3(56.0, 0, 42.0), "unlocked": false},
		{"id": "harbor", "name": "Harbor of Dawn Pier", "pos": Vector3(124, 0, 2), "unlocked": false},
		{"id": "highland", "name": "Misty Highland Ridge", "pos": Vector3(-56, 0, -26), "unlocked": false},
		{"id": "spires", "name": "Sunken Spire Valley", "pos": Vector3(6, 0, -76), "unlocked": false},
		{"id": "embercliff", "name": "Embercliff Coast", "pos": Vector3(82.0, 0, 42.0), "unlocked": false},
		{"id": "north_ruins", "name": "Northern Ruins Watch", "pos": Vector3(-18, 0, 74), "unlocked": false}
	]
	for gd in gate_defs:
		var bp: Vector3 = gd["pos"]
		_spawn_waygate(String(gd["id"]), String(gd["name"]), bp, bool(gd["unlocked"]))

func _spawn_waygate(gate_id: String, gate_name: String, bp: Vector3, unlocked: bool) -> void:
	if teleport_system == null:
		return
	var gx: float = bp.x
	var gz: float = bp.z
	var y: float = get_terrain_height(gx, gz)
	if gate_id != "hub":
		if y < 0.85 or not is_position_inside_building(Vector3(gx, y + 1.0, gz), 3.0).is_empty():
			var dry := find_dry_land_xz(gx, gz, 0.90, 72.0, true)
			gx = dry.x
			gz = dry.y
			y = get_terrain_height(gx, gz)
		y = maxf(y, 0.85)
	var wp := Vector3(gx, y, gz)
	var gate := Node3D.new()
	gate.name = "Waygate_%s" % gate_id
	gate.position = wp

	# Grounded carved stone foundation plinth extending below terrain so waygates never float over slopes/water
	if gate_id != "hub":
		var plinth := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(3.6, 3.0, 2.8)
		plinth.mesh = pbox
		plinth.position = Vector3(0.0, -1.52, 0.0)
		plinth.material_override = WorldDressingHelper.get_pbr_toon_material("stone_wall", 2.5, "stone", Color(0.68, 0.67, 0.65))
		gate.add_child(plinth)

	var gate_glb: Node3D = Model3DLoader.load_asset("prop_08", optimizer)
	if gate_glb != null:
		gate.add_child(gate_glb)
	else:
		var arch := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.35
		torus.outer_radius = 1.7
		arch.mesh = torus
		arch.position.y = 2.0
		arch.rotation_degrees.x = 90.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.85, 0.96)
		mat.metallic = 0.7
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(0.24, 0.88, 1.0)
		mat.emission_energy_multiplier = 0.85
		arch.material_override = mat
		gate.add_child(arch)

	var lbl: Label3D = BillboardLabelHelper.create_label("ASTRAL WAYGATE: %s [E]" % gate_name, Vector3(0.0, 4.9, 0.0), "waygate", Color(0.45, 0.95, 1.0))
	gate.add_child(lbl)

	_add_landmark_child(gate)
	teleport_system.register_waygate(gate_id, gate_name, wp, unlocked, gate)

func find_dry_land_xz(desired_x: float, desired_z: float, min_y: float = 0.85, max_radius: float = 72.0, avoid_buildings: bool = false) -> Vector2:
	var h0 := get_terrain_height(desired_x, desired_z)
	if h0 >= min_y and get_river_factor(desired_x, desired_z) < 0.22:
		if not avoid_buildings or is_position_inside_building(Vector3(desired_x, h0 + 1.0, desired_z), 3.0).is_empty():
			return Vector2(desired_x, desired_z)
	var step := 4.0
	var max_rings := maxi(1, int(ceil(max_radius / step)))
	for ring in range(1, max_rings + 1):
		var r := float(ring) * step
		var steps := 12 + mini(ring * 2, 12)
		for k in range(steps):
			var ang := float(k) * TAU / float(steps) + float(ring) * 0.29
			var cx := desired_x + cos(ang) * r
			var cz := desired_z + sin(ang) * r
			var h := get_terrain_height(cx, cz)
			if h >= min_y and h < 22.0 and get_river_factor(cx, cz) < 0.22 and get_cavern_factor(cx, cz) < 0.15:
				if not avoid_buildings or is_position_inside_building(Vector3(cx, h + 1.0, cz), 3.0).is_empty():
					return Vector2(cx, cz)
	return Vector2(desired_x, desired_z)

func _find_dry_spot(x: float, z: float) -> Vector2:
	for ring in range(0, 40):
		var r := float(ring) * 14.0
		var steps := 1 if ring == 0 else 10
		for k in range(steps):
			var ang := float(k) * TAU / float(steps) + float(ring) * 0.37
			var cx := x + cos(ang) * r
			var cz := z + sin(ang) * r
			var h := get_terrain_height(cx, cz)
			if h > 1.0 and h < 18.0 and get_river_factor(cx, cz) < 0.15 and get_cavern_factor(cx, cz) < 0.1:
				return Vector2(cx, cz)
	return Vector2(x, z)

func _build_far_towns() -> void:
	towns.clear()
	var wall_cols := [Color(0.72, 0.62, 0.48), Color(0.58, 0.52, 0.46), Color(0.66, 0.46, 0.36)]
	var wall_mats: Array[StandardMaterial3D] = []
	for wc in wall_cols:
		var wm := StandardMaterial3D.new()
		wm.albedo_color = wc
		wm.roughness = 0.9
		wall_mats.append(wm)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.30, 0.17, 0.14)
	roof_mat.roughness = 0.85
	var plaza_mat := StandardMaterial3D.new()
	plaza_mat.albedo_color = Color(0.46, 0.46, 0.48)
	plaza_mat.roughness = 0.95
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.78, 0.35)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.72, 0.28)
	lamp_mat.emission_energy_multiplier = 0.85
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(4.0, 2.6, 4.0)
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(4.8, 1.6, 4.8)
	var plaza_mesh := CylinderMesh.new()
	plaza_mesh.top_radius = 9.0
	plaza_mesh.bottom_radius = 9.0
	plaza_mesh.height = 0.5
	var lamp_mesh := CylinderMesh.new()
	lamp_mesh.top_radius = 0.25
	lamp_mesh.bottom_radius = 0.4
	lamp_mesh.height = 6.0
	var hut_shape := BoxShape3D.new()
	hut_shape.size = Vector3(4.6, 4.0, 3.8)
	var plaza_shape := CylinderShape3D.new()
	plaza_shape.radius = 9.0
	plaza_shape.height = 0.5
	var npc_roles := [
		["Innkeeper", Color(0.62, 0.40, 0.22)],
		["Wayfarer", Color(0.26, 0.46, 0.58)]
	]
	for ti in range(TOWN_DEFS.size()):
		var td: Dictionary = TOWN_DEFS[ti]
		var tp2: Vector2 = td["pos"]
		var spot := _find_dry_spot(tp2.x, tp2.y)
		var base_y := get_terrain_height(spot.x, spot.y)
		var town_name := String(td["name"])
		var tid := String(td["id"])
		towns.append({"id": tid, "name": town_name, "pos": Vector3(spot.x, base_y, spot.y)})
		var root := Node3D.new()
		root.name = "Town_%s" % tid
		root.position = Vector3(spot.x, base_y, spot.y)
		_add_landmark_child(root)

		var plaza := StaticBody3D.new()
		plaza.position.y = 0.1
		var plaza_mi := MeshInstance3D.new()
		plaza_mi.mesh = plaza_mesh
		plaza_mi.material_override = plaza_mat
		plaza.add_child(plaza_mi)
		var plaza_col := CollisionShape3D.new()
		plaza_col.shape = plaza_shape
		plaza.add_child(plaza_col)
		root.add_child(plaza)

		var lamp_glb: Node3D = GlbAssetLibrary.instantiate("lamp_post", false)
		if lamp_glb != null:
			lamp_glb.scale = Vector3.ONE * 1.45
			root.add_child(lamp_glb)
		else:
			var lamp := MeshInstance3D.new()
			lamp.mesh = lamp_mesh
			lamp.material_override = lamp_mat
			lamp.position = Vector3(0, 3.2, 0)
			root.add_child(lamp)
		var sign_lbl: Label3D = BillboardLabelHelper.create_label(town_name.to_upper(), Vector3(0.0, 7.2, 0.0), "town", Color(1.0, 0.90, 0.55))
		sign_lbl.font_size = 64
		root.add_child(sign_lbl)

		for hi in range(7):
			var ang := float(hi) * TAU / 7.0 + float(ti) * 0.5
			var rad := 15.0 + float((hi * 5 + ti * 3) % 7)
			var hx := spot.x + cos(ang) * rad
			var hz := spot.y + sin(ang) * rad
			var hy := get_terrain_height(hx, hz)
			var hut := StaticBody3D.new()
			hut.position = Vector3(cos(ang) * rad, hy - base_y, sin(ang) * rad)
			hut.rotation.y = -ang
			var house_glb: Node3D = GlbAssetLibrary.instantiate("house_basic", false)
			if house_glb != null:
				GlbAssetLibrary.apply_pbr_tint(house_glb, wall_cols[(hi + ti) % wall_cols.size()], Color(0.30, 0.17, 0.14), Color.BLACK, 0.0, 0.22)
				hut.add_child(house_glb)
			else:
				var wi := MeshInstance3D.new()
				wi.mesh = wall_mesh
				wi.position.y = 1.3
				wi.material_override = wall_mats[(hi + ti) % wall_mats.size()]
				hut.add_child(wi)
				var ri := MeshInstance3D.new()
				ri.mesh = roof_mesh
				ri.material_override = roof_mat
				ri.position.y = 3.4
				hut.add_child(ri)
			var hc := CollisionShape3D.new()
			hc.shape = hut_shape
			hc.position.y = 2.0
			hut.add_child(hc)
			root.add_child(hut)

		var bed_lx: float = 4.2
		var bed_lz: float = 4.2
		var bed_wy: float = get_terrain_height(spot.x + bed_lx, spot.y + bed_lz)
		var vbed_id: String = "village_bed_%s" % tid
		var vbed: StaticBody3D = SleepAndInsomniaSystem.build_stylized_bed_node(
			"village_canopy",
			"%s CANOPY BED [E to Sleep & Set Respawn]" % town_name.to_upper(),
			vbed_id
		)
		vbed.position = Vector3(bed_lx, bed_wy - base_y, bed_lz)
		root.add_child(vbed)
		if sleep_system != null:
			sleep_system.register_bed(
				vbed_id,
				Vector3(spot.x + bed_lx, bed_wy, spot.y + bed_lz),
				"village_canopy",
				"%s Canopy Bed" % town_name
			)

		_spawn_waygate("town_%s" % tid, "%s Waygate" % town_name, Vector3(spot.x + 6.5, 0, spot.y - 6.5), false)
		for ni in range(npc_roles.size()):
			var role: Array = npc_roles[ni]
			var nx := spot.x - 4.0 + float(ni) * 8.0
			var nz := spot.y + 5.0
			_spawn_npc("npc_%s_%d" % [tid, ni], "%s %s" % [town_name, String(role[0])], Vector3(nx, 0, nz), role[1])
		if bool(td["car"]):
			var cx := spot.x - 11.0
			var cz := spot.y + 9.0
			_spawn_steam_car("car_%s" % tid, "%s Steam-Car" % town_name, Vector3(cx, get_terrain_height(cx, cz) + 0.75, cz))

func _build_boardable_cars_and_ships() -> void:
	vehicles.clear()
	_spawn_steam_car("car_hub", "Victorian Steam-Car", Vector3(-19.0, 0.75, 11.0))
	_spawn_steam_car("car_harbor", "Harbor Roadster", Vector3(114, get_terrain_height(114, 6) + 0.75, 6))
	_spawn_sailing_ship("ship_skiff", "Harbor Skiff", Vector3(148.0, -1.6, 12.0), "skiff")
	_spawn_sailing_ship("ship_sloop", "Gale Sloop", Vector3(162.0, -1.6, -12.0), "sloop")
	_spawn_sailing_ship("ship_dawn", "Tidecutter Brigantine", Vector3(178.0, -1.6, 14.0), "brigantine")
	_spawn_sailing_ship("ship_west", "Azure Sovereign Galleon", Vector3(204.0, -1.6, -22.0), "galleon")
	_build_shipwright_bell_marker()

func _spawn_steam_car(vid: String, vname: String, pos: Vector3) -> void:
	var car := StaticBody3D.new()
	car.name = vid
	car.position = pos

	var chassis := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 0.95, 4.6)
	chassis.mesh = box
	chassis.material_override = GameCatalog.build_pbr_material("GUNMETAL_AND_WALNUT", GameCatalog.LootRarity.RARE)
	car.add_child(chassis)

	var cabin := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(2.0, 0.85, 2.2)
	cabin.mesh = cbox
	cabin.position = Vector3(0, 0.82, 0.3)
	cabin.material_override = GameCatalog.build_pbr_material("FORGED_STEEL_BLADE", GameCatalog.LootRarity.COMMON)
	car.add_child(cabin)

	for wx in [-1.25, 1.25]:
		for wz in [-1.45, 1.45]:
			var wheel := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.45
			wc.bottom_radius = 0.45
			wc.height = 0.32
			wheel.mesh = wc
			wheel.position = Vector3(wx, -0.35, wz)
			wheel.rotation_degrees.z = 90.0
			car.add_child(wheel)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.4, 4.6)
	col.shape = shape
	car.add_child(col)

	var lbl: Label3D = BillboardLabelHelper.create_label("%s [E to Board]" % vname, Vector3(0.0, 1.9, 0.0), "vehicle", Color.WHITE)
	car.add_child(lbl)

	_add_landmark_child(car)
	vehicles.append({"id": vid, "name": vname, "type": "car", "node": car})

func _spawn_sailing_ship(vid: String, vname: String, pos: Vector3, tier_id: String = "brigantine") -> BoatController:
	var boat: BoatController = BOAT_CONTROLLER_SCRIPT.create_boat(vid, vname, tier_id, pos)
	_add_landmark_child(boat)
	vehicles.append(boat.to_vehicle_dict())
	return boat

func _build_shipwright_bell_marker() -> void:
	var marker := Node3D.new()
	marker.name = "HarborShipwrightMarker"
	marker.position = HARBOR_SHIPWRIGHT_POS
	var post := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.10
	pcyl.bottom_radius = 0.12
	pcyl.height = 2.0
	post.mesh = pcyl
	post.position = Vector3(0.0, 1.0, 0.0)
	post.material_override = GameCatalog.build_pbr_material("TIMBER_LEATHER_AND_BONE", GameCatalog.LootRarity.COMMON)
	marker.add_child(post)
	var bell := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.16
	bc.bottom_radius = 0.28
	bc.height = 0.34
	bell.mesh = bc
	bell.position = Vector3(0.0, 1.85, 0.32)
	bell.material_override = GameCatalog.build_pbr_material("ARCANE_CRYSTAL_AND_GOLD", GameCatalog.LootRarity.RARE)
	marker.add_child(bell)
	var lbl: Label3D = BillboardLabelHelper.create_label("Harbor Shipwright [E to Summon Boat]", Vector3(0.0, 2.7, 0.0), "station", Color(1.0, 0.90, 0.62))
	marker.add_child(lbl)
	_add_landmark_child(marker)

func get_shipwright_position() -> Vector3:
	return HARBOR_SHIPWRIGHT_POS

func get_boats() -> Array[BoatController]:
	var out: Array[BoatController] = []
	for v in vehicles:
		if String(v.get("type", "")) == "ship" and v.get("node") is BoatController and is_instance_valid(v["node"]):
			out.append(v["node"] as BoatController)
	return out

func summon_player_boat(tier_id: String = "skiff", player_level: int = 1, gold: int = 0) -> BoatController:
	var target_tier: String = tier_id.strip_edges().to_lower()
	if not BOAT_CONTROLLER_SCRIPT.is_tier_unlocked(target_tier, player_level, gold):
		target_tier = "skiff"
	var def: Dictionary = BOAT_CONTROLLER_SCRIPT.get_tier_def(target_tier)
	var desired_id: String = "ship_summoned"
	for i in range(vehicles.size() - 1, -1, -1):
		if String(vehicles[i].get("id", "")) == desired_id:
			var old_node: Node = vehicles[i].get("node") as Node
			if old_node != null and is_instance_valid(old_node):
				old_node.queue_free()
			vehicles.remove_at(i)
	var sea_y: float = get_ocean_wave_height(HARBOR_BOAT_SPAWN_POS.x, HARBOR_BOAT_SPAWN_POS.z)
	var spawn_p := Vector3(HARBOR_BOAT_SPAWN_POS.x, sea_y + float(def.get("buoyancy_y_offset", 0.2)), HARBOR_BOAT_SPAWN_POS.z)
	var boat: BoatController = _spawn_sailing_ship(desired_id, String(def.get("name", "Harbor Skiff")), spawn_p, target_tier)
	spawn_vfx_burst(spawn_p + Vector3(0.0, 0.8, 0.0), Color(0.55, 0.88, 1.0, 0.9), 1.4)
	return boat

func _update_moored_ships_buoyancy() -> void:
	for v in vehicles:
		if String(v["type"]) == "ship" and is_instance_valid(v["node"]):
			var n: Node3D = v["node"]
			if n is BoatController:
				var boat := n as BoatController
				if not boat.is_piloted:
					boat.sample_wave_buoyancy(self, 0.08, wave_time)
			else:
				var sea_y := get_ocean_wave_height(n.global_position.x, n.global_position.z)
				n.global_position.y = lerpf(n.global_position.y, sea_y + 0.45, 0.12)
				n.rotation.x = sin(wave_time * 1.4 + n.global_position.x * 0.05) * 0.04
				n.rotation.z = cos(wave_time * 1.1 + n.global_position.z * 0.05) * 0.05
