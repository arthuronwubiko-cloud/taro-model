class_name LowSpecMemoryAndHDDOptimizer
extends Node

## 8GB RAM & Mechanical HDD (No-SSD) anti-stutter ring-buffer & ZSTD save optimizer.

const TARGET_MAX_RAM_MB := 2048
const HDD_MAX_CHUNK_BUILDS_PER_FRAME := 1
const MAX_ACTIVE_CHUNKS_8GB_MODE := 25
const MAX_POOLED_VFX_NODES := 32

signal chunk_evicted(chunk_coord: Vector2i)

var is_8gb_hdd_profile_active: bool = true
var active_chunk_ring: Dictionary = {}
var pending_chunk_queue: Array[Vector2i] = []
var vfx_node_pool: Array[MeshInstance3D] = []
var vfx_timers: Array[float] = []
var vfx_materials: Array[StandardMaterial3D] = []
var custom_max_chunks: int = 0 # Set from Settings (/chunks); 0 = auto by RAM profile

func _ready() -> void:
	detect_system_ram_and_storage_profile()
	prewarm_sequential_cache_to_avoid_hdd_seeks()

func _process(delta: float) -> void:
	for i in range(vfx_timers.size()):
		if vfx_timers[i] > 0.0:
			vfx_timers[i] -= delta
			if vfx_timers[i] <= 0.0:
				vfx_timers[i] = 0.0
				if i < vfx_node_pool.size() and is_instance_valid(vfx_node_pool[i]):
					vfx_node_pool[i].visible = false

func detect_system_ram_and_storage_profile() -> void:
	var mem_info := OS.get_memory_info()
	var physical_ram_bytes: int = int(mem_info.get("physical", 8589934592))
	var physical_ram_gb: float = float(physical_ram_bytes) / (1024.0 * 1024.0 * 1024.0)
	is_8gb_hdd_profile_active = physical_ram_gb <= 8.5 or OS.has_feature("mobile")
	if is_8gb_hdd_profile_active:
		Engine.max_fps = 60

func prewarm_sequential_cache_to_avoid_hdd_seeks() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0

	for i in range(MAX_POOLED_VFX_NODES):
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.72, 0.25)
		mat.emission_energy_multiplier = 2.0
		var marker := MeshInstance3D.new()
		marker.name = "PooledVFX_%d" % i
		marker.mesh = sphere
		marker.material_override = mat
		marker.visible = false
		add_child(marker)
		vfx_node_pool.append(marker)
		vfx_materials.append(mat)
		vfx_timers.append(0.0)

func activate_pooled_vfx(world_pos: Vector3, tint: Color, world_radius: float, emission_energy: float, duration: float = 0.22) -> MeshInstance3D:
	if vfx_node_pool.is_empty():
		return null
	var idx := 0
	for i in range(vfx_node_pool.size()):
		if not vfx_node_pool[i].visible:
			idx = i
			break
	var marker := vfx_node_pool[idx]
	var mat := vfx_materials[idx]
	mat.albedo_color = tint
	mat.emission_enabled = emission_energy > 0.1
	mat.emission = tint
	mat.emission_energy_multiplier = emission_energy
	marker.scale = Vector3.ONE * maxf(0.05, world_radius)
	marker.global_position = world_pos
	marker.visible = true
	vfx_timers[idx] = maxf(0.05, duration)
	return marker

func acquire_pooled_vfx() -> MeshInstance3D:
	for node in vfx_node_pool:
		if not node.visible:
			node.visible = true
			return node
	return vfx_node_pool[0]

func recycle_pooled_vfx(node: MeshInstance3D) -> void:
	if node:
		node.visible = false

func queue_chunk_for_hdd_safe_build(chunk_coord: Vector2i) -> void:
	if not active_chunk_ring.has(chunk_coord) and not pending_chunk_queue.has(chunk_coord):
		pending_chunk_queue.append(chunk_coord)

func process_hdd_budgeted_chunk_queue(build_callable: Callable) -> void:
	var built_this_frame := 0
	while not pending_chunk_queue.is_empty() and built_this_frame < HDD_MAX_CHUNK_BUILDS_PER_FRAME:
		var next_coord: Vector2i = pending_chunk_queue.pop_front()
		if not active_chunk_ring.has(next_coord):
			build_callable.call(next_coord)
			active_chunk_ring[next_coord] = Time.get_ticks_msec()
			built_this_frame += 1
	enforce_8gb_ram_chunk_eviction()

func touch_chunk(chunk_coord: Vector2i) -> void:
	# Re-insert so the dictionary's insertion order doubles as LRU order (oldest first).
	if active_chunk_ring.has(chunk_coord):
		active_chunk_ring.erase(chunk_coord)
		active_chunk_ring[chunk_coord] = Time.get_ticks_msec()

func enforce_8gb_ram_chunk_eviction() -> void:
	var max_chunks := custom_max_chunks if custom_max_chunks > 0 else (MAX_ACTIVE_CHUNKS_8GB_MODE if is_8gb_hdd_profile_active else 49)
	while active_chunk_ring.size() > max_chunks:
		var oldest_coord: Vector2i
		for coord in active_chunk_ring:
			oldest_coord = coord
			break
		active_chunk_ring.erase(oldest_coord)
		chunk_evicted.emit(oldest_coord)

func save_game_hdd_compressed(save_path: String, payload: Dictionary) -> bool:
	var file := FileAccess.open_compressed(save_path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return false
	file.store_var(payload, false)
	file.close()
	return true

func load_game_hdd_compressed(save_path: String) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file := FileAccess.open_compressed(save_path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return {}
	var data = file.get_var(false)
	file.close()
	return data if data is Dictionary else {}
