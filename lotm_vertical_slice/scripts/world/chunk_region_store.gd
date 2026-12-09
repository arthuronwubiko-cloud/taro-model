class_name ChunkRegionStore
extends RefCounted

## Batched ZSTD-compressed Region Store for Endless Procedural Chunks (Legends of the Taros).
## - Groups 16x16 chunks (256 chunks = 384x384m) into a single r.<rx>.<rz>.zstd file
##   so mechanical HDDs avoid thousands of tiny file seeks.
## - Stores per-chunk visited fog-of-war flags, cleared prop/ore indices,
##   4m global-lattice terrain height deltas, and player-placed structures (blocks, walls,
##   torches, beds, portals) in compact Variant dictionaries.
## - Also maintains fog_index.zstd containing explored chunk RGB colors and lightweight
##   markers for distant player-built beds and portals so JourneyMap & TeleportSystem stay accurate
##   even when those chunks are unloaded.

const REGION_DIM := 16
const HEIGHT_LATTICE_STEP := 4.0
const FORMAT_VERSION := 1
const AUTO_FLUSH_INTERVAL_SEC := 6.0

var world_seed: int = 20261209
var storage_namespace: String = "default"
var base_dir_override: String = ""

var _loaded_regions: Dictionary = {} # Vector2i -> {"v": int, "chunks": Dictionary}
var _dirty_regions: Dictionary = {}  # Vector2i -> bool
var _chunk_revisions: Dictionary = {} # Vector2i -> int
var _height_revisions: Dictionary = {} # Vector2i -> int
var explored_chunks: Dictionary = {} # Vector2i -> int (packed RGB8)
var _special_objects: Dictionary = {} # String obj_id -> {"id": String, "type": String, "pos": [x,y,z], "rot_y": float, "label": String, "coord": [cx,cz]}
var _flush_accum: float = 0.0
var _chunk_size_hint: float = 24.0

func configure(seed_val: int, namespace_tag: String = "default", dir_override: String = "") -> void:
	world_seed = seed_val
	storage_namespace = namespace_tag if not namespace_tag.is_empty() else "default"
	base_dir_override = dir_override
	_loaded_regions.clear()
	_dirty_regions.clear()
	_chunk_revisions.clear()
	_height_revisions.clear()
	explored_chunks.clear()
	_special_objects.clear()
	_flush_accum = 0.0
	var storage_dir := get_storage_dir()
	DirAccess.make_dir_recursive_absolute(storage_dir)
	_load_fog_index()

func get_storage_dir() -> String:
	if not base_dir_override.is_empty():
		return base_dir_override
	return "user://worlds/seed_%d_%s" % [world_seed, storage_namespace]

func region_of(coord: Vector2i) -> Vector2i:
	return Vector2i(floori(float(coord.x) / float(REGION_DIM)), floori(float(coord.y) / float(REGION_DIM)))

func chunk_key(coord: Vector2i) -> String:
	return "%d,%d" % [coord.x, coord.y]

func get_region_file_path(reg: Vector2i) -> String:
	return "%s/r.%d.%d.zstd" % [get_storage_dir(), reg.x, reg.y]

func _get_fog_index_path() -> String:
	return "%s/fog_index.zstd" % get_storage_dir()

func _load_fog_index() -> void:
	var p := _get_fog_index_path()
	if not FileAccess.file_exists(p):
		return
	var file := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return
	var raw = file.get_var(false)
	file.close()
	if not (raw is Dictionary):
		return
	var d: Dictionary = raw as Dictionary
	var raw_exp = d.get("explored", {})
	if raw_exp is Dictionary:
		var ed: Dictionary = raw_exp as Dictionary
		for ks in ed.keys():
			var parts := String(ks).split(",")
			if parts.size() == 2:
				explored_chunks[Vector2i(int(parts[0]), int(parts[1]))] = int(ed[ks])
	var raw_spec = d.get("special", {})
	if raw_spec is Dictionary:
		_special_objects = (raw_spec as Dictionary).duplicate(true)

func _save_fog_index() -> bool:
	var storage_dir := get_storage_dir()
	DirAccess.make_dir_recursive_absolute(storage_dir)
	var exp_ser: Dictionary = {}
	for k in explored_chunks.keys():
		var c: Vector2i = k
		exp_ser[chunk_key(c)] = int(explored_chunks[k])
	var payload := {
		"v": FORMAT_VERSION,
		"seed": world_seed,
		"explored": exp_ser,
		"special": _special_objects
	}
	var file := FileAccess.open_compressed(_get_fog_index_path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return false
	file.store_var(payload, false)
	file.close()
	return true

func _ensure_region_loaded(reg: Vector2i) -> Dictionary:
	if _loaded_regions.has(reg):
		return _loaded_regions[reg] as Dictionary
	var reg_data: Dictionary = {"v": FORMAT_VERSION, "chunks": {}}
	var p := get_region_file_path(reg)
	if FileAccess.file_exists(p):
		var file := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file != null:
			var raw = file.get_var(false)
			file.close()
			if raw is Dictionary and (raw as Dictionary).get("chunks") is Dictionary:
				reg_data = raw as Dictionary
	_loaded_regions[reg] = reg_data
	return reg_data

func get_chunk_record(coord: Vector2i) -> Dictionary:
	var reg := region_of(coord)
	var reg_data := _ensure_region_loaded(reg)
	var chunks: Dictionary = reg_data["chunks"] as Dictionary
	var key := chunk_key(coord)
	if chunks.has(key) and chunks[key] is Dictionary:
		return chunks[key] as Dictionary
	return {}

func _get_or_create_chunk_record(coord: Vector2i) -> Dictionary:
	var reg := region_of(coord)
	var reg_data := _ensure_region_loaded(reg)
	var chunks: Dictionary = reg_data["chunks"] as Dictionary
	var key := chunk_key(coord)
	if not chunks.has(key) or not (chunks[key] is Dictionary):
		chunks[key] = {}
	_dirty_regions[reg] = true
	return chunks[key] as Dictionary

func mark_chunk_visited(coord: Vector2i, map_color: Color) -> bool:
	var r := clampi(int(round(map_color.r * 255.0)), 0, 255)
	var g := clampi(int(round(map_color.g * 255.0)), 0, 255)
	var b := clampi(int(round(map_color.b * 255.0)), 0, 255)
	var packed := (r << 16) | (g << 8) | b
	var newly := not explored_chunks.has(coord)
	explored_chunks[coord] = packed
	if newly:
		var rec := _get_or_create_chunk_record(coord)
		rec["v"] = true
	return newly

func is_chunk_visited(coord: Vector2i) -> bool:
	if explored_chunks.has(coord):
		return true
	var rec := get_chunk_record(coord)
	return bool(rec.get("v", false))

func get_explored_color(coord: Vector2i) -> Color:
	var packed := int(explored_chunks.get(coord, 0))
	var r := float((packed >> 16) & 0xFF) / 255.0
	var g := float((packed >> 8) & 0xFF) / 255.0
	var b := float(packed & 0xFF) / 255.0
	return Color(r, g, b)

func is_prop_cleared(coord: Vector2i, prop_idx: int) -> bool:
	var rec := get_chunk_record(coord)
	if rec.is_empty():
		return false
	var cleared = rec.get("c", [])
	if cleared is PackedInt32Array:
		return (cleared as PackedInt32Array).has(prop_idx)
	if cleared is Array:
		return (cleared as Array).has(prop_idx)
	return false

func mark_prop_cleared(coord: Vector2i, prop_idx: int) -> void:
	var rec := _get_or_create_chunk_record(coord)
	var arr: PackedInt32Array = PackedInt32Array()
	var existing = rec.get("c")
	if existing is PackedInt32Array:
		arr = existing as PackedInt32Array
	elif existing is Array:
		for item in (existing as Array):
			arr.append(int(item))
	if not arr.has(prop_idx):
		arr.append(prop_idx)
		rec["c"] = arr
		_bump_revision(coord)

func get_placed_objects(coord: Vector2i) -> Array:
	var rec := get_chunk_record(coord)
	if rec.is_empty():
		return []
	var raw = rec.get("p", [])
	return raw as Array if raw is Array else []

func add_placed_object(coord: Vector2i, obj: Dictionary) -> void:
	var rec := _get_or_create_chunk_record(coord)
	var arr: Array = []
	if rec.get("p") is Array:
		arr = rec["p"] as Array
	var clean_obj := obj.duplicate(true)
	arr.append(clean_obj)
	rec["p"] = arr
	_bump_revision(coord)
	var stype := String(clean_obj.get("type", ""))
	if stype in ["bed", "portal"]:
		var oid := String(clean_obj.get("id", ""))
		if not oid.is_empty():
			var spec := clean_obj.duplicate(true)
			spec["coord"] = [coord.x, coord.y]
			_special_objects[oid] = spec

func remove_placed_object(coord: Vector2i, obj_id: String) -> Dictionary:
	var rec := get_chunk_record(coord)
	if rec.is_empty() or not (rec.get("p") is Array):
		return {}
	var arr: Array = rec["p"] as Array
	for i in range(arr.size()):
		if arr[i] is Dictionary:
			var d: Dictionary = arr[i] as Dictionary
			if String(d.get("id", "")) == obj_id:
				var removed := d.duplicate(true)
				arr.remove_at(i)
				_dirty_regions[region_of(coord)] = true
				_bump_revision(coord)
				if _special_objects.has(obj_id):
					_special_objects.erase(obj_id)
				return removed
	return {}

func get_all_placed_of_type(obj_type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in _special_objects.keys():
		var item = _special_objects[k]
		if item is Dictionary and String((item as Dictionary).get("type", "")) == obj_type:
			out.append((item as Dictionary).duplicate(true))
	return out

func get_height_delta_at_lattice(gx: int, gz: int) -> float:
	var wx := float(gx) * HEIGHT_LATTICE_STEP
	var wz := float(gz) * HEIGHT_LATTICE_STEP
	var coord := Vector2i(floori(wx / _chunk_size_hint), floori(wz / _chunk_size_hint))
	var rec := get_chunk_record(coord)
	if rec.is_empty():
		return 0.0
	var hmap = rec.get("h")
	if not (hmap is Dictionary):
		return 0.0
	var k := "%d,%d" % [gx, gz]
	return float((hmap as Dictionary).get(k, 0.0))

func sample_height_delta(x: float, z: float) -> float:
	var fx := x / HEIGHT_LATTICE_STEP
	var fz := z / HEIGHT_LATTICE_STEP
	var gx0 := floori(fx)
	var gz0 := floori(fz)
	var tx := fx - float(gx0)
	var tz := fz - float(gz0)
	var d00 := get_height_delta_at_lattice(gx0, gz0)
	var d10 := get_height_delta_at_lattice(gx0 + 1, gz0)
	var d01 := get_height_delta_at_lattice(gx0, gz0 + 1)
	var d11 := get_height_delta_at_lattice(gx0 + 1, gz0 + 1)
	if absf(d00) < 0.0001 and absf(d10) < 0.0001 and absf(d01) < 0.0001 and absf(d11) < 0.0001:
		return 0.0
	var a := lerpf(d00, d10, tx)
	var b := lerpf(d01, d11, tx)
	return lerpf(a, b, tz)

func apply_height_brush(world_pos: Vector3, radius: float, delta_y: float, chunk_size: float = 24.0) -> Array[Vector2i]:
	_chunk_size_hint = chunk_size
	var touched_map: Dictionary = {}
	var r := maxf(HEIGHT_LATTICE_STEP, radius)
	var min_gx := floori((world_pos.x - r) / HEIGHT_LATTICE_STEP)
	var max_gx := ceili((world_pos.x + r) / HEIGHT_LATTICE_STEP)
	var min_gz := floori((world_pos.z - r) / HEIGHT_LATTICE_STEP)
	var max_gz := ceili((world_pos.z + r) / HEIGHT_LATTICE_STEP)

	for gx in range(min_gx, max_gx + 1):
		var wx := float(gx) * HEIGHT_LATTICE_STEP
		for gz in range(min_gz, max_gz + 1):
			var wz := float(gz) * HEIGHT_LATTICE_STEP
			var dist := Vector2(wx - world_pos.x, wz - world_pos.z).length()
			if dist > r:
				continue
			var falloff := 0.5 * (1.0 + cos(PI * dist / r))
			var owner := Vector2i(floori(wx / chunk_size), floori(wz / chunk_size))
			var rec := _get_or_create_chunk_record(owner)
			var hmap: Dictionary = {}
			if rec.get("h") is Dictionary:
				hmap = rec["h"] as Dictionary
			else:
				rec["h"] = hmap
			var lkey := "%d,%d" % [gx, gz]
			var prev_d := float(hmap.get(lkey, 0.0))
			var next_d := clampf(prev_d + delta_y * falloff, -14.0, 18.0)
			hmap[lkey] = next_d
			# Any chunk within one lattice step (including border vertices) depends on (gx, gz)
			var cx_min := floori((wx - HEIGHT_LATTICE_STEP - 0.1) / chunk_size)
			var cx_max := floori((wx + HEIGHT_LATTICE_STEP + 0.1) / chunk_size)
			var cz_min := floori((wz - HEIGHT_LATTICE_STEP - 0.1) / chunk_size)
			var cz_max := floori((wz + HEIGHT_LATTICE_STEP + 0.1) / chunk_size)
			for cx in range(cx_min, cx_max + 1):
				for cz in range(cz_min, cz_max + 1):
					var tc := Vector2i(cx, cz)
					if not touched_map.has(tc):
						touched_map[tc] = true
						_bump_revision(tc)
						_height_revisions[tc] = int(_height_revisions.get(tc, 0)) + 1

	var out: Array[Vector2i] = []
	for k in touched_map.keys():
		out.append(k as Vector2i)
	return out

func _bump_revision(coord: Vector2i) -> void:
	_chunk_revisions[coord] = int(_chunk_revisions.get(coord, 0)) + 1

func get_chunk_revision(coord: Vector2i) -> int:
	return int(_chunk_revisions.get(coord, 0))

func get_height_revision(coord: Vector2i) -> int:
	return int(_height_revisions.get(coord, 0))

func save_region(reg: Vector2i) -> bool:
	if not _loaded_regions.has(reg):
		_dirty_regions.erase(reg)
		return true
	DirAccess.make_dir_recursive_absolute(get_storage_dir())
	var file := FileAccess.open_compressed(get_region_file_path(reg), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return false
	file.store_var(_loaded_regions[reg], false)
	file.close()
	_dirty_regions.erase(reg)
	return true

func flush_one_dirty_region() -> bool:
	if _dirty_regions.is_empty():
		return false
	var first_reg: Vector2i
	for k in _dirty_regions.keys():
		first_reg = k as Vector2i
		break
	return save_region(first_reg)

func flush_all_dirty() -> int:
	var regs: Array[Vector2i] = []
	for k in _dirty_regions.keys():
		regs.append(k as Vector2i)
	var saved := 0
	for reg in regs:
		if save_region(reg):
			saved += 1
	_save_fog_index()
	return saved

func tick_auto_flush(delta: float) -> void:
	if _dirty_regions.is_empty():
		_flush_accum = 0.0
		return
	_flush_accum += delta
	if _flush_accum >= AUTO_FLUSH_INTERVAL_SEC:
		_flush_accum = 0.0
		flush_one_dirty_region()

func get_dirty_region_count() -> int:
	return _dirty_regions.size()

func get_loaded_region_count() -> int:
	return _loaded_regions.size()

func evict_clean_regions(keep_chunk: Vector2i, keep_region_radius: int = 2) -> void:
	var keep_reg := region_of(keep_chunk)
	var to_erase: Array[Vector2i] = []
	for k in _loaded_regions.keys():
		var reg := k as Vector2i
		if _dirty_regions.has(reg):
			continue
		if absi(reg.x - keep_reg.x) > keep_region_radius or absi(reg.y - keep_reg.y) > keep_region_radius:
			to_erase.append(reg)
	for reg in to_erase:
		_loaded_regions.erase(reg)

func copy_to_namespace(target_namespace: String) -> void:
	if target_namespace.is_empty() or target_namespace == storage_namespace:
		return
	if not base_dir_override.is_empty():
		storage_namespace = target_namespace
		return
	flush_all_dirty()
	var src_dir := get_storage_dir()
	var dst_dir := "user://worlds/seed_%d_%s" % [world_seed, target_namespace]
	DirAccess.make_dir_recursive_absolute(dst_dir)
	var dst_da := DirAccess.open(dst_dir)
	if dst_da != null:
		dst_da.list_dir_begin()
		var old_name := dst_da.get_next()
		while not old_name.is_empty():
			if not dst_da.current_is_dir() and old_name.ends_with(".zstd"):
				dst_da.remove(old_name)
			old_name = dst_da.get_next()
		dst_da.list_dir_end()
	var da := DirAccess.open(src_dir)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if not da.current_is_dir() and fname.ends_with(".zstd"):
				da.copy(src_dir + "/" + fname, dst_dir + "/" + fname)
			fname = da.get_next()
		da.list_dir_end()
	storage_namespace = target_namespace
	_save_fog_index()
