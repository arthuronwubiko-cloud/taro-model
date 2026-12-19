class_name LowSpecMemoryAndHDDOptimizer
extends Node

## 8GB RAM & Mechanical HDD (No-SSD) anti-stutter ring-buffer & ZSTD save optimizer.

const TARGET_MAX_RAM_MB := 2048
const HDD_MAX_CHUNK_BUILDS_PER_FRAME := 1
const STANDARD_MAX_CHUNK_BUILDS_PER_FRAME := 2
const MAX_ACTIVE_CHUNKS_8GB_MODE := 49
const MAX_ACTIVE_CHUNKS_STANDARD := 81
const MAX_POOLED_VFX_NODES := 32
const MAX_POOLED_VFX_LIGHTS := 8

signal chunk_evicted(chunk_coord: Vector2i)

var is_8gb_hdd_profile_active: bool = true
var high_res_vfx_enabled: bool = false
var active_chunk_ring: Dictionary = {}
var pending_chunk_queue: Array[Vector2i] = []
var vfx_node_pool: Array[MeshInstance3D] = []
var vfx_timers: Array[float] = []
var vfx_durations: Array[float] = []
var vfx_materials: Array[StandardMaterial3D] = []
var vfx_rings: Array[MeshInstance3D] = []
var vfx_ring_materials: Array[StandardMaterial3D] = []
var vfx_lights: Array[OmniLight3D] = []
var _vfx_light_timers: Array[float] = []
var _vfx_light_cursor: int = 0
var vfx_glow_texture: GradientTexture2D
var custom_max_chunks: int = 0 # Set from Settings (/chunks); 0 = auto by RAM profile
var max_chunk_builds_per_frame: int = 1
var frame_budget_ms: float = 16.67
var performance_tier: String = "Balanced"
var _focus_chunk: Vector2i = Vector2i.ZERO
var _focus_forward: Vector2 = Vector2(0.0, -1.0)
var _frame_samples_ms: Array[float] = []
var _frame_sample_sum: float = 0.0
var _frame_sample_cursor: int = 0
var _active_vfx_remaining: int = 0
var _vfx_cursor: int = 0

func _ready() -> void:
	detect_system_ram_and_storage_profile()
	prewarm_sequential_cache_to_avoid_hdd_seeks()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for node in vfx_node_pool:
			if is_instance_valid(node):
				node.mesh = null
		for ring in vfx_rings:
			if is_instance_valid(ring):
				ring.mesh = null

func _process(delta: float) -> void:
	var sample_ms := delta * 1000.0
	if _frame_samples_ms.size() < 120:
		_frame_samples_ms.append(sample_ms)
		_frame_sample_sum += sample_ms
	else:
		_frame_sample_sum += sample_ms - _frame_samples_ms[_frame_sample_cursor]
		_frame_samples_ms[_frame_sample_cursor] = sample_ms
		_frame_sample_cursor = (_frame_sample_cursor + 1) % 120
	var average_ms := get_average_frame_ms()
	if average_ms > frame_budget_ms * 1.15:
		performance_tier = "Low"
	elif average_ms < frame_budget_ms * 0.85:
		performance_tier = "High"
	else:
		performance_tier = "Balanced"
	if _active_vfx_remaining <= 0:
		return
	var active_now := 0
	for i in range(vfx_timers.size()):
		if vfx_timers[i] > 0.0:
			vfx_timers[i] -= delta
			if vfx_timers[i] <= 0.0:
				vfx_timers[i] = 0.0
				if i < vfx_node_pool.size() and is_instance_valid(vfx_node_pool[i]):
					vfx_node_pool[i].visible = false
				if i < vfx_rings.size() and is_instance_valid(vfx_rings[i]):
					vfx_rings[i].visible = false
			else:
				active_now += 1
				if i < vfx_rings.size() and is_instance_valid(vfx_rings[i]) and vfx_rings[i].visible:
					var dur: float = maxf(0.05, vfx_durations[i] if i < vfx_durations.size() else 0.22)
					var p: float = clampf(1.0 - (vfx_timers[i] / dur), 0.0, 1.0)
					vfx_rings[i].scale = Vector3(1.0 + p * 0.95, 0.35, 1.0 + p * 0.95)
					if i < vfx_ring_materials.size():
						vfx_ring_materials[i].albedo_color.a = (1.0 - p) * 0.85
	for j in range(_vfx_light_timers.size()):
		if _vfx_light_timers[j] > 0.0:
			_vfx_light_timers[j] -= delta
			if _vfx_light_timers[j] <= 0.0:
				_vfx_light_timers[j] = 0.0
				if j < vfx_lights.size() and is_instance_valid(vfx_lights[j]):
					vfx_lights[j].visible = false
			else:
				active_now += 1
	_active_vfx_remaining = active_now

func set_high_res_vfx_enabled(enabled: bool) -> void:
	high_res_vfx_enabled = enabled
	if not enabled:
		for ring in vfx_rings:
			if is_instance_valid(ring):
				ring.visible = false
		for j in range(vfx_lights.size()):
			if is_instance_valid(vfx_lights[j]):
				vfx_lights[j].visible = false
			if j < _vfx_light_timers.size():
				_vfx_light_timers[j] = 0.0

func detect_system_ram_and_storage_profile() -> void:
	var mem_info := OS.get_memory_info()
	var physical_ram_bytes: int = int(mem_info.get("physical", 8589934592))
	var physical_ram_gb: float = float(physical_ram_bytes) / (1024.0 * 1024.0 * 1024.0)
	is_8gb_hdd_profile_active = physical_ram_gb <= 9.0 or OS.has_feature("mobile")
	max_chunk_builds_per_frame = HDD_MAX_CHUNK_BUILDS_PER_FRAME if is_8gb_hdd_profile_active else STANDARD_MAX_CHUNK_BUILDS_PER_FRAME
	if is_8gb_hdd_profile_active:
		Engine.max_fps = 60

func get_max_active_chunks() -> int:
	if custom_max_chunks > 0:
		return custom_max_chunks
	return MAX_ACTIVE_CHUNKS_8GB_MODE if is_8gb_hdd_profile_active else MAX_ACTIVE_CHUNKS_STANDARD

func get_average_frame_ms() -> float:
	if _frame_samples_ms.is_empty():
		return 0.0
	if _frame_samples_ms.size() < 120 and _frame_sample_sum <= 0.0:
		var total := 0.0
		for sample in _frame_samples_ms:
			total += sample
		return total / float(_frame_samples_ms.size())
	return _frame_sample_sum / float(_frame_samples_ms.size())

func get_performance_metrics() -> Dictionary:
	return {
		"tier": performance_tier,
		"average_frame_ms": get_average_frame_ms(),
		"frame_budget_ms": frame_budget_ms,
		"active_chunks": active_chunk_ring.size(),
		"pending_chunks": pending_chunk_queue.size(),
		"max_active_chunks": get_max_active_chunks()
	}

func prewarm_sequential_cache_to_avoid_hdd_seeks() -> void:
	if vfx_node_pool.size() == MAX_POOLED_VFX_NODES and vfx_rings.size() == MAX_POOLED_VFX_NODES and vfx_lights.size() == MAX_POOLED_VFX_LIGHTS:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 1.05
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 16

	var glow_gradient := Gradient.new()
	glow_gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	glow_gradient.offsets = PackedFloat32Array([0.0, 1.0])
	vfx_glow_texture = GradientTexture2D.new()
	vfx_glow_texture.width = 64
	vfx_glow_texture.height = 64
	vfx_glow_texture.gradient = glow_gradient
	vfx_glow_texture.fill = GradientTexture2D.FILL_RADIAL
	vfx_glow_texture.fill_from = Vector2(0.5, 0.5)
	vfx_glow_texture.fill_to = Vector2(0.5, 1.0)

	for i in range(MAX_POOLED_VFX_NODES):
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = vfx_glow_texture
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.72, 0.25)
		mat.emission_energy_multiplier = 2.0
		var marker := MeshInstance3D.new()
		marker.name = "PooledVFX_%d" % i
		marker.mesh = quad
		marker.material_override = mat
		marker.visible = false
		add_child(marker)

		var rmat := StandardMaterial3D.new()
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmat.emission_enabled = true
		rmat.emission = Color(0.95, 0.72, 0.25)
		rmat.emission_energy_multiplier = 2.5
		var ring_node := MeshInstance3D.new()
		ring_node.name = "ShockRing_%d" % i
		ring_node.mesh = ring_mesh
		ring_node.material_override = rmat
		ring_node.visible = false
		marker.add_child(ring_node)

		vfx_node_pool.append(marker)
		vfx_materials.append(mat)
		vfx_rings.append(ring_node)
		vfx_ring_materials.append(rmat)
		vfx_timers.append(0.0)
		vfx_durations.append(0.22)

	for j in range(MAX_POOLED_VFX_LIGHTS):
		var light := OmniLight3D.new()
		light.name = "VFXLight_%d" % j
		light.shadow_enabled = false
		light.light_bake_mode = Light3D.BAKE_DISABLED
		light.omni_range = 6.0
		light.light_energy = 1.8
		light.visible = false
		add_child(light)
		vfx_lights.append(light)
		_vfx_light_timers.append(0.0)

func activate_pooled_vfx(world_pos: Vector3, tint: Color, world_radius: float, emission_energy: float, duration: float = 0.22, hi_res: bool = false) -> MeshInstance3D:
	if vfx_node_pool.is_empty():
		return null
	var idx := -1
	for i in range(vfx_node_pool.size()):
		if not vfx_node_pool[i].visible:
			idx = i
			break
	if idx == -1:
		idx = _vfx_cursor
		_vfx_cursor = (_vfx_cursor + 1) % vfx_node_pool.size()
	var marker := vfx_node_pool[idx]
	var mat := vfx_materials[idx]
	mat.albedo_color = tint
	mat.emission_enabled = emission_energy > 0.1
	mat.emission = tint
	mat.emission_energy_multiplier = emission_energy
	marker.scale = Vector3.ONE * maxf(0.05, world_radius)
	if marker.is_inside_tree():
		marker.global_position = world_pos
	else:
		marker.position = world_pos
	marker.visible = true
	var dur: float = maxf(0.05, duration)
	vfx_timers[idx] = dur
	vfx_durations[idx] = dur
	_active_vfx_remaining += 1

	var use_hi_res: bool = hi_res or high_res_vfx_enabled
	if idx < vfx_rings.size() and is_instance_valid(vfx_rings[idx]):
		vfx_rings[idx].visible = use_hi_res
		if use_hi_res:
			var rmat := vfx_ring_materials[idx]
			rmat.albedo_color = Color(tint.r, tint.g, tint.b, 0.85)
			rmat.emission_enabled = emission_energy > 0.1
			rmat.emission = tint
			rmat.emission_energy_multiplier = emission_energy * 1.25
			vfx_rings[idx].scale = Vector3(1.0, 0.35, 1.0)
	if use_hi_res and not vfx_lights.is_empty():
		var lidx: int = -1
		for j in range(vfx_lights.size()):
			if is_instance_valid(vfx_lights[j]) and not vfx_lights[j].visible:
				lidx = j
				break
		if lidx == -1:
			lidx = _vfx_light_cursor
			_vfx_light_cursor = (_vfx_light_cursor + 1) % vfx_lights.size()
		var light: OmniLight3D = vfx_lights[lidx]
		if is_instance_valid(light):
			if light.is_inside_tree():
				light.global_position = world_pos
			else:
				light.position = world_pos
			light.light_color = tint
			light.omni_range = clampf(world_radius * 4.5, 3.5, 12.0)
			light.light_energy = clampf(emission_energy * 0.85, 0.8, 3.2)
			light.visible = true
			_vfx_light_timers[lidx] = dur
			_active_vfx_remaining += 1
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
		var idx: int = vfx_node_pool.find(node)
		if idx >= 0:
			if idx < vfx_timers.size():
				vfx_timers[idx] = 0.0
			if idx < vfx_rings.size() and is_instance_valid(vfx_rings[idx]):
				vfx_rings[idx].visible = false

func queue_chunk_for_hdd_safe_build(chunk_coord: Vector2i) -> void:
	if not active_chunk_ring.has(chunk_coord) and not pending_chunk_queue.has(chunk_coord):
		pending_chunk_queue.append(chunk_coord)

func _chunk_priority_score(c: Vector2i) -> float:
	if c == _focus_chunk:
		return -1000.0
	var rel := Vector2(float(c.x - _focus_chunk.x), float(c.y - _focus_chunk.y))
	var dist_sq := rel.length_squared()
	var fwd_dot := rel.normalized().dot(_focus_forward) if (_focus_forward.length_squared() > 0.001 and dist_sq > 0.0) else 0.0
	return dist_sq - fwd_dot * 2.5

func queue_chunks_prioritized(candidates: Array[Vector2i], focus_chunk: Vector2i, forward_xz: Vector2) -> void:
	_focus_chunk = focus_chunk
	_focus_forward = forward_xz.normalized() if forward_xz.length_squared() > 0.001 else Vector2.ZERO
	var wanted: Dictionary = {}
	for c in candidates:
		wanted[c] = true
		if active_chunk_ring.has(c):
			touch_chunk(c)
	var next_queue: Array[Vector2i] = []
	for q in pending_chunk_queue:
		if wanted.has(q) and not active_chunk_ring.has(q):
			next_queue.append(q)
	for c in candidates:
		if not active_chunk_ring.has(c) and not next_queue.has(c):
			next_queue.append(c)
	next_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _chunk_priority_score(a) < _chunk_priority_score(b)
	)
	pending_chunk_queue = next_queue

func build_chunk_immediate(coord: Vector2i, build_callable: Callable) -> void:
	if active_chunk_ring.has(coord):
		touch_chunk(coord)
		return
	var q_idx := pending_chunk_queue.find(coord)
	if q_idx >= 0:
		pending_chunk_queue.remove_at(q_idx)
	build_callable.call(coord)
	active_chunk_ring[coord] = Time.get_ticks_msec()
	enforce_8gb_ram_chunk_eviction()

func process_hdd_budgeted_chunk_queue(build_callable: Callable) -> void:
	var built_this_frame := 0
	var limit := maxi(1, max_chunk_builds_per_frame)
	while not pending_chunk_queue.is_empty() and built_this_frame < limit:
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
	var max_chunks := get_max_active_chunks()
	while active_chunk_ring.size() > max_chunks:
		var evict_coord: Vector2i
		var worst_score := -1.0
		var worst_ticks := 9223372036854775807
		for k in active_chunk_ring.keys():
			var coord: Vector2i = k
			var dx := float(coord.x - _focus_chunk.x)
			var dz := float(coord.y - _focus_chunk.y)
			var dist_sq := dx * dx + dz * dz
			var ticks := int(active_chunk_ring[k])
			if dist_sq > worst_score + 0.01 or (absf(dist_sq - worst_score) <= 0.01 and ticks < worst_ticks):
				worst_score = dist_sq
				worst_ticks = ticks
				evict_coord = coord
		active_chunk_ring.erase(evict_coord)
		chunk_evicted.emit(evict_coord)

func save_game_hdd_compressed(save_path: String, payload: Dictionary) -> bool:
	var temp_path := save_path + ".tmp"
	var backup_path := save_path + ".bak"
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(temp_path)
	var file := FileAccess.open_compressed(temp_path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return false
	file.store_var(payload, false)
	file.close()
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		if DirAccess.rename_absolute(save_path, backup_path) != OK:
			DirAccess.remove_absolute(temp_path)
			return false
	if DirAccess.rename_absolute(temp_path, save_path) != OK:
		if FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_path, save_path)
		return false
	return true

func load_game_hdd_compressed(save_path: String) -> Dictionary:
	for candidate in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open_compressed(candidate, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file == null:
			continue
		var data = file.get_var(false)
		file.close()
		if data is Dictionary:
			return data as Dictionary
	return {}
