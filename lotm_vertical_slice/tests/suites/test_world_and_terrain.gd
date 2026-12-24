extends TarosTestSuite

const WorldScript := preload("res://scripts/world/world_manager.gd")
const RegionStoreScript := preload("res://scripts/world/chunk_region_store.gd")
const OptimizerScript := preload("res://scripts/core/low_spec_optimizer.gd")


func suite_name() -> String:
	return "world_and_terrain"


func _vertex_map_from_chunk(chunk_node: Node) -> Dictionary:
	var out: Dictionary = {}
	if chunk_node == null:
		return out
	for ch in chunk_node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if mi.mesh is ArrayMesh:
				var arrs: Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)
				var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var norms: PackedVector3Array = arrs[Mesh.ARRAY_NORMAL] as PackedVector3Array
				for i in range(verts.size()):
					var v: Vector3 = verts[i]
					var key: String = "%.2f,%.2f" % [v.x, v.z]
					out[key] = [v.y, norms[i]]
				break
	return out


func test_world_seed_determinism_and_hub_flatness() -> void:
	var w1: Node = track_child(WorldScript.new())
	w1.world_seed = 11111
	w1._init_noise_generators(11111)
	w1._ensure_shared_chunk_resources()

	var w2: Node = track_node(WorldScript.new())
	w2._init_noise_generators(11111)

	assert_approx(w1.get_terrain_height(420.0, -310.0), w2.get_terrain_height(420.0, -310.0), 0.001, "identical seeds produce identical outer terrain height")
	assert_eq(w1.get_biome_at(420.0, -310.0), w2.get_biome_at(420.0, -310.0), "identical seeds produce identical outer biome")

	w2._init_noise_generators(99999)
	assert_gt(absf(w1.get_terrain_height(420.0, -310.0) - w2.get_terrain_height(420.0, -310.0)), 0.05, "different seeds produce distinct outer terrain height")
	assert_approx(w1.get_terrain_height(10.0, 5.0), 0.0, 0.001, "Dawnlight Hub Plaza stays flat on seed 11111")
	assert_approx(w2.get_terrain_height(10.0, 5.0), 0.0, 0.001, "Dawnlight Hub Plaza stays flat on seed 99999")


func test_chunk_lod_tiers_and_seamless_border_stitching() -> void:
	var test_dir: String = track_user_path("user://test_chunk_lod_stitch")
	var opt: Node = track_child(OptimizerScript.new())
	var wld: Node = track_child(WorldScript.new())
	wld.world_seed = 11111
	wld.optimizer = opt
	wld.region_store = RegionStoreScript.new()
	wld.region_store.configure(11111, "test", test_dir)
	wld._init_noise_generators(11111)
	wld._ensure_shared_chunk_resources()
	wld.last_player_chunk = Vector2i.ZERO

	# Behavioral LOD ordering: near >= mid >= far resolution
	var lod_near: int = wld.get_chunk_lod_level(Vector2i(1, 0))
	var lod_mid: int = wld.get_chunk_lod_level(Vector2i(3, 0))
	var lod_far: int = wld.get_chunk_lod_level(Vector2i(5, 0))
	var res_near: int = wld.get_chunk_grid_resolution(Vector2i(1, 0))
	var res_mid: int = wld.get_chunk_grid_resolution(Vector2i(3, 0))
	var res_far: int = wld.get_chunk_grid_resolution(Vector2i(5, 0))
	assert_true(lod_near < lod_mid and lod_mid < lod_far, "chunk LOD tier increases monotonically with distance")
	assert_true(res_near > res_mid and res_mid > res_far and res_far >= 4, "chunk grid resolution decreases with LOD distance")

	# Unmodified chunk boundary stitching & explicit tangent generation
	wld._build_chunk_mesh(Vector2i(11, 1))
	wld._build_chunk_mesh(Vector2i(12, 1))
	wld._build_chunk_mesh(Vector2i(11, 2))
	var c_node: Node = wld.chunk_nodes.get(Vector2i(11, 1)) as Node
	var has_tangents: bool = false
	if c_node != null:
		for ch in c_node.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is ArrayMesh:
				var c_arrs: Array = ((ch as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
				if c_arrs.size() > Mesh.ARRAY_TANGENT and not (c_arrs[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty():
					has_tangents = true
				break
	assert_true(has_tangents, "chunk terrain generates explicit tangent arrays for normal mapping")

	var m_left: Dictionary = _vertex_map_from_chunk(wld.chunk_nodes.get(Vector2i(11, 1)) as Node)
	var m_right: Dictionary = _vertex_map_from_chunk(wld.chunk_nodes.get(Vector2i(12, 1)) as Node)
	var m_south: Dictionary = _vertex_map_from_chunk(wld.chunk_nodes.get(Vector2i(11, 2)) as Node)
	var shared_east: int = 0
	var shared_south: int = 0
	var seam_ok: bool = true
	for k_raw in m_left.keys():
		var k: String = String(k_raw)
		if m_right.has(k):
			shared_east += 1
			var a: Array = m_left[k] as Array
			var b: Array = m_right[k] as Array
			if absf(float(a[0]) - float(b[0])) > 0.001 or (a[1] as Vector3).dot(b[1] as Vector3) <= 0.999:
				seam_ok = false
		if m_south.has(k):
			shared_south += 1
			var a2: Array = m_left[k] as Array
			var b2: Array = m_south[k] as Array
			if absf(float(a2[0]) - float(b2[0])) > 0.001 or (a2[1] as Vector3).dot(b2[1] as Vector3) <= 0.999:
				seam_ok = false
	assert_true(shared_east > 0 and shared_south > 0 and seam_ok, "adjacent chunk borders match elevation and analytic normals (dot > 0.999)")

	# Sculpted cross-border continuity
	var border_h_before: float = float(wld.get_terrain_height(288.0, 36.0))
	var affected: Array = wld.sculpt_terrain(Vector3(288.0, 0.0, 36.0), 6.0, -3.0)
	assert_true(affected.has(Vector2i(11, 1)) and affected.has(Vector2i(12, 1)), "sculpting on boundary invalidates both neighbor chunks")
	assert_lt(float(wld.get_terrain_height(288.0, 36.0)), border_h_before - 2.0, "sculpt brush lowers boundary terrain height")

	m_left = _vertex_map_from_chunk(wld.chunk_nodes.get(Vector2i(11, 1)) as Node)
	m_right = _vertex_map_from_chunk(wld.chunk_nodes.get(Vector2i(12, 1)) as Node)
	var sculpted_ok: bool = m_left.has("288.00,36.00") and m_right.has("288.00,36.00")
	if sculpted_ok:
		var va: Array = m_left["288.00,36.00"] as Array
		var vb: Array = m_right["288.00,36.00"] as Array
		sculpted_ok = absf(float(va[0]) - float(vb[0])) < 0.001 and (va[1] as Vector3).dot(vb[1] as Vector3) > 0.9999
	assert_true(sculpted_ok, "sculpted boundary vertices maintain exact height and normal continuity")


func test_priority_chunk_queue_lru_eviction_and_warm_cache() -> void:
	var test_dir: String = track_user_path("user://test_chunk_queue_warm")
	var opt: Node = track_child(OptimizerScript.new())
	var wld: Node = track_child(WorldScript.new())
	wld.world_seed = 22222
	wld.optimizer = opt
	wld.region_store = RegionStoreScript.new()
	wld.region_store.configure(22222, "test", test_dir)
	wld._init_noise_generators(22222)
	wld._ensure_shared_chunk_resources()

	opt.is_8gb_hdd_profile_active = true
	opt.max_chunk_builds_per_frame = 1
	opt.custom_max_chunks = 9
	var cands: Array[Vector2i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			cands.append(Vector2i(dx, dz))
	opt.active_chunk_ring.clear()
	opt.queue_chunks_prioritized(cands, Vector2i(0, 0), Vector2(1.0, 0.0))
	assert_eq(opt.pending_chunk_queue[0], Vector2i(0, 0), "priority queue places under-player chunk first")
	assert_lt(float(opt.pending_chunk_queue.find(Vector2i(2, 0))), float(opt.pending_chunk_queue.find(Vector2i(-2, 0))), "camera-forward chunks rank ahead of rear chunks")

	var built_coords: Array[Vector2i] = []
	opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	assert_eq(built_coords.size(), 1, "8GB HDD throttle builds 1 chunk per frame")

	for _step in range(15):
		opt.process_hdd_budgeted_chunk_queue(func(c: Vector2i): built_coords.append(c))
	assert_true(opt.active_chunk_ring.size() <= 9, "LRU eviction caps active chunk ring to memory budget (<= 9)")
	assert_true(opt.active_chunk_ring.has(Vector2i(0, 0)), "LRU eviction retains player focus chunk")

	var clean_coord: Vector2i = Vector2i(20, 20)
	wld._build_chunk_mesh(clean_coord)
	var clean_key: String = "%d,%d|%d|%d" % [clean_coord.x, clean_coord.y, wld.get_chunk_grid_resolution(clean_coord), wld._get_chunk_border_lod_signature(clean_coord)]
	var cached_before: Dictionary = wld._warm_mesh_cache.get(clean_key, {}) as Dictionary
	var mesh_before: Variant = cached_before.get("mesh")
	if wld.chunk_nodes.has(clean_coord):
		var old_chunk: Node = wld.chunk_nodes[clean_coord] as Node
		clear_mesh_refs_recursive(old_chunk)
		old_chunk.free()
		wld.chunk_nodes.erase(clean_coord)
	wld._build_chunk_mesh(clean_coord)
	var rebuilt_mesh: ArrayMesh = null
	for ch in (wld.chunk_nodes[clean_coord] as Node).get_children():
		if ch is MeshInstance3D:
			rebuilt_mesh = (ch as MeshInstance3D).mesh as ArrayMesh
			break
	assert_true(mesh_before != null and rebuilt_mesh == mesh_before, "revisiting clean chunk reuses cached ArrayMesh")


func test_region_store_zstd_persistence_round_trip() -> void:
	var test_dir: String = track_user_path("user://test_region_store_rt")
	var rs1: RefCounted = RegionStoreScript.new()
	rs1.configure(777, "default", test_dir)
	assert_eq(rs1.region_of(Vector2i(17, -1)), Vector2i(1, -1), "region_of batches 16x16 regions including negative coordinates")

	rs1.mark_chunk_visited(Vector2i(2, 3), Color(0.2, 0.6, 0.4))
	rs1.mark_prop_cleared(Vector2i(2, 3), 1)
	rs1.add_placed_object(Vector2i(2, 3), {"id": "torch_1", "type": "torch", "pos": [52.0, 2.0, 76.0], "rot_y": 0.0, "label": "Torch"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "bed_1", "type": "bed", "pos": [54.0, 2.0, 78.0], "rot_y": 0.0, "label": "Bed"})
	rs1.add_placed_object(Vector2i(2, 3), {"id": "portal_1", "type": "portal", "pos": [56.0, 2.0, 80.0], "rot_y": 0.0, "label": "Portal"})
	rs1.apply_height_brush(Vector3(52.0, 0.0, 76.0), 6.0, -2.0, 24.0)
	assert_gt(float(rs1.get_dirty_region_count()), 0.0, "ChunkRegionStore tracks dirty regions")
	var flushed: int = int(rs1.flush_all_dirty())
	assert_true(flushed >= 1 and FileAccess.file_exists(rs1.get_region_file_path(Vector2i(0, 0))), "ZSTD region file flushes to disk")

	var rs2: RefCounted = RegionStoreScript.new()
	rs2.configure(777, "default", test_dir)
	assert_true(rs2.is_chunk_visited(Vector2i(2, 3)), "reloaded region store restores visited chunk")
	assert_approx(rs2.get_explored_color(Vector2i(2, 3)).g, 0.6, 0.02, "reloaded explored map color matches")
	assert_true(rs2.is_prop_cleared(Vector2i(2, 3), 1) and not rs2.is_prop_cleared(Vector2i(2, 3), 2), "reloaded chunk preserves cleared prop indices")
	assert_eq(rs2.get_placed_objects(Vector2i(2, 3)).size(), 3, "reloaded chunk restores placed objects")
	assert_true(rs2.get_all_placed_of_type("bed").size() == 1 and rs2.get_all_placed_of_type("portal").size() == 1, "fog index exposes unloaded beds and portals")
	assert_approx(rs2.sample_height_delta(52.0, 76.0), rs1.sample_height_delta(52.0, 76.0), 0.001, "reloaded region store restores sculpted height delta")
	assert_true(not rs2.is_chunk_visited(Vector2i(40, -19)) and rs2.get_chunk_record(Vector2i(40, -19)).is_empty(), "unvisited chunk starts clean")


func test_terrain_pbr_materials_weather_surface_state_and_hub_geometry() -> void:
	var wld: Node = track_child(WorldScript.new())
	wld._init_noise_generators(4242)
	wld._ensure_shared_chunk_resources()

	assert_true(wld._terrain_shader_mat is ShaderMaterial, "WorldManager initializes continuous terrain ShaderMaterial")
	assert_gt(float(wld._biome_terrain_mats.size()), 0.0, "WorldManager builds biome terrain materials")
	assert_true(wld._biome_terrain_mats.has("Emerald Whisperwoods"), "Emerald Whisperwoods biome material exists")

	var bad_mats: Array[String] = []
	for bname_var in wld._biome_terrain_mats.keys():
		var bname: String = String(bname_var)
		var mat: StandardMaterial3D = wld._biome_terrain_mats[bname] as StandardMaterial3D
		if mat == null:
			bad_mats.append(bname + ":null")
			continue
		if not (mat.albedo_texture is NoiseTexture2D) or not (mat.normal_texture is NoiseTexture2D) or not mat.normal_enabled:
			bad_mats.append(bname + ":missing_textures")
		if not mat.uv1_triplanar or not mat.uv1_world_triplanar:
			bad_mats.append(bname + ":no_world_triplanar")
		if not mat.detail_enabled or mat.detail_blend_mode != BaseMaterial3D.BLEND_MODE_MUL or mat.detail_albedo == null or mat.detail_normal == null:
			bad_mats.append(bname + ":missing_detail")
		if not mat.ao_enabled or mat.ao_texture == null or mat.roughness_texture == null:
			bad_mats.append(bname + ":missing_orm")
		if mat.albedo_color.r < WorldScript.TERRAIN_ALBEDO_FLOOR.r - 0.001:
			bad_mats.append(bname + ":below_floor")
	assert_true(bad_mats.is_empty(), "all biome terrain materials bind PBR textures, triplanar UVs, ORM, and albedo floor: " + ", ".join(PackedStringArray(bad_mats)))

	var ash_mat: StandardMaterial3D = wld._biome_terrain_mats.get("Obsidian Ashlands") as StandardMaterial3D
	var dry_base_dict: Dictionary = wld._biome_terrain_base_state.get("Obsidian Ashlands", {}) as Dictionary
	var dry_col: Color = dry_base_dict.get("albedo_color", Color.BLACK) as Color
	var dry_rough: float = ash_mat.roughness
	var dry_spec: float = ash_mat.metallic_specular
	var dry_detail: Texture2D = ash_mat.detail_albedo

	wld.apply_weather_surface_state(1.0, 0.0)
	assert_true(ash_mat.albedo_color.r >= WorldScript.TERRAIN_ALBEDO_FLOOR.r - 0.001 and ash_mat.metallic_specular > dry_spec and ash_mat.roughness < dry_rough, "wet weather lowers roughness and raises specular above floor")

	wld.apply_weather_surface_state(0.0, 0.85)
	var frost_mat: StandardMaterial3D = wld._biome_terrain_mats.get("Frostpeak Tundra") as StandardMaterial3D
	assert_true(ash_mat.detail_albedo == frost_mat.detail_albedo and ash_mat.albedo_color.b > dry_col.b, "heavy snow accumulation layers Frostpeak snow detail")

	wld.apply_weather_surface_state(0.0, 0.0)
	assert_true(ash_mat.detail_albedo == dry_detail and is_equal_approx(ash_mat.roughness, dry_rough) and is_equal_approx(ash_mat.metallic_specular, dry_spec), "clearing weather restores dry baseline idempotently")

	var frost_prof: Dictionary = WorldScript.BIOME_TERRAIN_PROFILES.get("Frostpeak Tundra", {}) as Dictionary
	var frost_alb: Color = frost_prof.get("albedo", Color.WHITE) as Color
	var frost_lum: float = 0.2126 * frost_alb.r + 0.7152 * frost_alb.g + 0.0722 * frost_alb.b
	assert_true(frost_lum <= 0.85, "Frostpeak Tundra albedo luminance stays <= 0.85")

	var kit_mat: StandardMaterial3D = wld._get_prop_kit_mat("crystal_probe", Color(0.23, 0.55, 0.77), 0.16, true)
	assert_true(kit_mat != null and kit_mat.emission_energy_multiplier <= 0.35, "Frostpeak crystal emission energy stays capped <= 0.35")

	wld._build_hub_landmarks()
	var hub_meshes: Array[MeshInstance3D] = []
	collect_mesh_instances_recursive(wld, hub_meshes)
	var non_box_hub: int = 0
	for hmi in hub_meshes:
		if hmi.mesh != null and not (hmi.mesh is BoxMesh):
			non_box_hub += 1
	assert_gt(float(non_box_hub), 0.0, "Dawnlight Hub landmarks use sculpted/GLB non-BoxMesh geometry")


func _extract_border_samples(chunk_node: Node, axis: String, coord_val: float) -> Array[Vector2]:
	var pts: Dictionary = {}
	if chunk_node == null:
		return []
	for ch in chunk_node.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is ArrayMesh:
			var arrs: Array = ((ch as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
			var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for v in verts:
				if axis == "x" and absf(v.x - coord_val) < 0.005:
					var key: int = roundi(v.z * 1000.0)
					pts[key] = Vector2(v.z, v.y)
				elif axis == "z" and absf(v.z - coord_val) < 0.005:
					var key: int = roundi(v.x * 1000.0)
					pts[key] = Vector2(v.x, v.y)
			break
	var out: Array[Vector2] = []
	for v in pts.values():
		out.append(v as Vector2)
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	return out


func _max_seam_gap(fine_pts: Array[Vector2], coarse_pts: Array[Vector2]) -> float:
	if fine_pts.is_empty() or coarse_pts.size() < 2:
		return 999.0
	var max_err: float = 0.0
	for fp in fine_pts:
		var t: float = fp.x
		var y_fine: float = fp.y
		var y_edge: float = coarse_pts[0].y
		var matched := false
		for i in range(coarse_pts.size() - 1):
			var c0: Vector2 = coarse_pts[i]
			var c1: Vector2 = coarse_pts[i + 1]
			if t >= c0.x - 0.001 and t <= c1.x + 0.001:
				var span: float = maxf(0.0001, c1.x - c0.x)
				var alpha: float = clampf((t - c0.x) / span, 0.0, 1.0)
				y_edge = lerpf(c0.y, c1.y, alpha)
				matched = true
				break
		if not matched:
			return 999.0
		max_err = maxf(max_err, absf(y_fine - y_edge))
	return max_err


func test_lod_seam_continuity_across_all_grid_resolutions() -> void:
	const SettingsScript := preload("res://scripts/systems/settings_system.gd")
	var opt: Node = track_child(OptimizerScript.new())
	var wld: Node = track_child(WorldScript.new())
	wld.world_seed = 424242
	wld.optimizer = opt
	wld._init_noise_generators(424242)
	wld._ensure_shared_chunk_resources()
	wld.last_player_chunk = Vector2i(10, 10)

	var seam_failures: Array[String] = []
	for base_res: int in [24, 12, 8]:
		wld.chunk_mesh_grid_res = base_res
		wld.chunk_lod_levels.clear()
		wld._chunk_border_sigs.clear()
		for k in wld.chunk_nodes.keys():
			var old_n: Node = wld.chunk_nodes[k] as Node
			if old_n != null and is_instance_valid(old_n):
				if old_n.get_parent() == wld:
					wld.remove_child(old_n)
				clear_mesh_refs_recursive(old_n)
				old_n.free()
		wld.chunk_nodes.clear()

		# Build chunks spanning LOD 0->1 (12,10 vs 13,10) and LOD 1->2 (14,10 vs 15,10) + Z axis (10,12 vs 10,13 and 10,14 vs 10,15)
		var coords: Array[Vector2i] = [
			Vector2i(12, 10), Vector2i(13, 10), Vector2i(14, 10), Vector2i(15, 10),
			Vector2i(10, 12), Vector2i(10, 13), Vector2i(10, 14), Vector2i(10, 15)
		]
		for c in coords:
			wld._build_chunk_mesh(c)

		# Verify expected LOD transitions and zero geometric T-junction gaps on surface 0
		var pairs: Array[Array] = [
			[Vector2i(12, 10), Vector2i(13, 10), "x", 13.0 * WorldScript.CHUNK_SIZE],
			[Vector2i(14, 10), Vector2i(15, 10), "x", 15.0 * WorldScript.CHUNK_SIZE],
			[Vector2i(10, 12), Vector2i(10, 13), "z", 13.0 * WorldScript.CHUNK_SIZE],
			[Vector2i(10, 14), Vector2i(10, 15), "z", 15.0 * WorldScript.CHUNK_SIZE]
		]
		for p in pairs:
			var c_fine: Vector2i = p[0] as Vector2i
			var c_coarse: Vector2i = p[1] as Vector2i
			var axis: String = String(p[2])
			var boundary: float = float(p[3])
			var g_fine: int = wld.get_chunk_grid_resolution(c_fine)
			var g_coarse: int = wld.get_chunk_grid_resolution(c_coarse)
			var pts_fine: Array[Vector2] = _extract_border_samples(wld.chunk_nodes.get(c_fine) as Node, axis, boundary)
			var pts_coarse: Array[Vector2] = _extract_border_samples(wld.chunk_nodes.get(c_coarse) as Node, axis, boundary)
			var gap: float = _max_seam_gap(pts_fine, pts_coarse)
			if pts_coarse.size() != g_coarse + 1:
				seam_failures.append("res=%d %s->%s coarse_pts=%d!=%d" % [base_res, str(c_fine), str(c_coarse), pts_coarse.size(), g_coarse + 1])
			if gap > 0.0005:
				seam_failures.append("res=%d %s(%d)->%s(%d) gap=%.5fm" % [base_res, str(c_fine), g_fine, str(c_coarse), g_coarse, gap])

	assert_true(seam_failures.is_empty(), "terrain LOD seams have zero T-junction cracks across 24/12/6, 12/8/6, and 8/8/6: " + ", ".join(PackedStringArray(seam_failures)))

	# Also verify SettingsSystem power mode toggle updates chunk_mesh_grid_res cleanly
	var settings: Node = track_node(SettingsScript.new())
	settings.power_mode = "Balanced"
	settings.apply_all(null, wld, opt, null)
	assert_eq(wld.chunk_mesh_grid_res, 12, "Balanced power mode sets chunk_mesh_grid_res to 12")
	settings.power_mode = "Low Power Mode"
	settings.apply_all(null, wld, opt, null)
	assert_eq(wld.chunk_mesh_grid_res, 8, "Low Power Mode switches chunk_mesh_grid_res to 8")


func test_spatial_shrine_lookup_matches_brute_force_and_proximity() -> void:
	var wld: Node = track_child(WorldScript.new())
	wld._init_noise_generators(12345)
	wld._ensure_shared_chunk_resources()
	wld._landmarks_root = track_child(Node3D.new(), wld)
	wld._build_pathway_shrines()
	assert_gt(float(wld.pathway_shrines.size()), 10.0, "pathway shrines populated including far shrines")

	var probes: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(-34.0, 0.0, -18.0),
		Vector3(125.0, 0.0, 385.0),
		Vector3(-490.0, 0.0, 200.0),
		Vector3(750.0, 0.0, 750.0),
		Vector3(-1100.0, 0.0, 150.0),
		Vector3(3000.0, 0.0, -2500.0),
		Vector3(-2400.0, 0.0, -2400.0)
	]
	var mismatches: Array[String] = []
	for pos in probes:
		var best_bf: Dictionary = {}
		var best_d_sq: float = INF
		for sh_var in wld.pathway_shrines:
			var sh: Dictionary = sh_var as Dictionary
			var d_sq: float = pos.distance_squared_to(sh["pos"] as Vector3)
			if d_sq < best_d_sq:
				best_d_sq = d_sq
				best_bf = sh
		var got: Dictionary = wld.find_nearest_shrine(pos)
		if String(got.get("label", "")) != String(best_bf.get("label", "")):
			mismatches.append("pos=%s got=%s expected=%s" % [str(pos), String(got.get("label", "")), String(best_bf.get("label", ""))])

	assert_true(mismatches.is_empty(), "spatial shrine lookup matches brute-force nearest shrine across all probes: " + ", ".join(PackedStringArray(mismatches)))

	var first_shrine: Dictionary = wld.pathway_shrines[0] as Dictionary
	var sh_pos: Vector3 = first_shrine["pos"] as Vector3
	var near_res: Dictionary = wld.find_nearest_shrine(sh_pos + Vector3(1.5, 0.0, 0.0), 5.5)
	var far_res: Dictionary = wld.find_nearest_shrine(sh_pos + Vector3(12.0, 0.0, 0.0), 5.5)
	assert_eq(String(near_res.get("label", "")), String(first_shrine["label"]), "bounded spatial shrine lookup finds shrine within interact range")
	assert_true(far_res.is_empty(), "bounded spatial shrine lookup returns empty beyond interact range")
	assert_contains(wld.get_nearest_shrine_hint(sh_pos), String(first_shrine["label"]), "get_nearest_shrine_hint formats nearest shrine label")


func test_natural_caves_deterministic_with_entrances_and_ores() -> void:
	var wld: Node = track_child(WorldScript.new())
	wld._init_noise_generators(55123)
	wld.world_seed = 55123
	wld._landmarks_root = track_child(Node3D.new(), wld)
	wld._build_natural_caves()

	var caves: Array[Dictionary] = wld.get_natural_caves()
	assert_true(caves.size() >= 6, "deterministic world spawns at least 6 natural/auto-generated explorable caves")
	var first_pos: Vector3 = caves[0]["position"] as Vector3
	assert_true(wld.is_position_in_cave(first_pos), "is_position_in_cave returns true inside cave center")
	assert_true(not wld.is_position_in_cave(Vector3.ZERO), "is_position_in_cave returns false at hub plaza")

	var odyssey_pos: Vector3 = wld.get_odyssey_sanctuary_position()
	assert_gt(odyssey_pos.x, 200.0, "Odyssey_Sanctuary island lies east across the sea from Harbor of Dawn")

	# Confirm determinism across rebuilds with same seed
	var wld2: Node = track_child(WorldScript.new())
	wld2._init_noise_generators(55123)
	wld2.world_seed = 55123
	wld2._landmarks_root = track_child(Node3D.new(), wld2)
	wld2._build_natural_caves()
	var caves2: Array[Dictionary] = wld2.get_natural_caves()
	assert_eq(caves2.size(), caves.size(), "same seed yields identical cave count")
	assert_approx((caves2[0]["position"] as Vector3).distance_to(first_pos), 0.0, 0.001, "same seed yields identical cave coordinates")
	assert_true(not String(caves[0].get("ore_tier", "")).is_empty(), "cave entry carries ore_tier metadata for JourneyMap & mining")


