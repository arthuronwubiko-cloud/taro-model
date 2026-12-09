class_name WorldManager
extends Node3D

## Open-World Free-Roam WorldManager (Legends of the Taros: The Day Has Come):
## - 5x5 ring-buffered terrain chunks driven by LowSpecMemoryAndHDDOptimizer (1 chunk/frame)
## - Procedural free-roam props per chunk: stylized Pine Trees, Mossy Boulders & Road Lanterns
## - Named Regions with discovery rewards
## - 6 Discoverable Astral Waygates registered with TeleportSystem
## - 5 Hidden Unknown Pathway Shrines
## - Boardable Victorian Steam-Cars (land) + Boardable Sailing Galleon Ships (ocean with wave buoyancy)
## - Harbor of Dawn Dock & Lighthouse + 40-minute Day/Night cycle

const CHUNK_SIZE := 48.0
const GLOBE_WRAP_RADIUS := 480.0
const DAY_CYCLE_SECONDS := 2400.0

var optimizer: LowSpecMemoryAndHDDOptimizer
var teleport_system: TeleportSystem
var settings_system: SettingsSystem
var chunk_load_radius: int = 2
var chunk_nodes: Dictionary = {} # Vector2i -> Node3D
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var ocean_mesh: MeshInstance3D

var vehicles: Array[Dictionary] = [] # [{id, name, type: "car"|"ship", node}]
var npcs: Array[Dictionary] = []     # [{id, name, pos, node}]
var active_pings: Array[Dictionary] = []
var pathway_shrines: Array[Dictionary] = []
var discovered_regions: Dictionary = {}

var time_of_day_sec: float = 420.0
var wave_time: float = 0.0
var is_paused: bool = false
var last_player_chunk := Vector2i(99999, 99999)
var _biome_terrain_mats: Dictionary = {}
var _pillar_mats: Dictionary = {}
var _unit_pillar_mesh: CylinderMesh
var _pine_trunk_mesh: CylinderMesh
var _pine_crown_mesh: CylinderMesh
var _pine_trunk_mat: StandardMaterial3D
var _pine_crown_mat: StandardMaterial3D
var _unit_boulder_mesh: SphereMesh
var _boulder_mat: StandardMaterial3D

func setup(low_spec_optimizer: LowSpecMemoryAndHDDOptimizer, tp_sys: TeleportSystem = null, set_sys: SettingsSystem = null) -> void:
	optimizer = low_spec_optimizer
	teleport_system = tp_sys
	settings_system = set_sys
	if settings_system:
		chunk_load_radius = clampi(settings_system.chunk_load_radius, 1, 4)
	_ensure_shared_chunk_resources()
	_build_environment_and_sun()
	_build_ocean()
	_build_hub_landmarks()
	_build_harbor_dock_and_lighthouse()
	_build_tinkertown_district()
	_build_grapple_spires()
	_build_pathway_shrines()
	_build_astral_waygates()
	_build_boardable_cars_and_ships()
	_build_voiced_npcs()
	update_chunks_around(Vector3.ZERO)

func _process(delta: float) -> void:
	if not is_paused:
		wave_time += delta
		time_of_day_sec = fmod(time_of_day_sec + delta, DAY_CYCLE_SECONDS)
		_update_day_night_lighting()
		_update_moored_ships_buoyancy()
	if optimizer:
		optimizer.process_hdd_budgeted_chunk_queue(_build_chunk_mesh)
		_prune_evicted_chunk_nodes()

func get_time_string() -> String:
	var frac := time_of_day_sec / DAY_CYCLE_SECONDS
	var hours := int(frac * 24.0)
	var mins := int(fmod(frac * 24.0 * 60.0, 60.0))
	var phase := "Day" if (hours >= 6 and hours < 18) else "Night"
	return "%02d:%02d (%s)" % [hours, mins, phase]

func get_biome_at(x: float, z: float) -> String:
	var dist := Vector2(x, z).length()
	if dist > 140.0:
		return "Azure Coast & Sea"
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
	return "Azure Coast & Sea"

func get_region_name(pos: Vector3) -> String:
	var dist := Vector2(pos.x, pos.z).length()
	if dist < 28.0:
		return "Dawnlight Hub Plaza"
	if dist > 158.0:
		return "The Endless Sea"
	if Vector2(pos.x - 68.0, pos.z - 54.0).length() < 30.0:
		return "Tinkertown Clockwork District"
	if pos.x > 95.0 and absf(pos.z) < 65.0:
		return "Harbor of Dawn"
	return get_biome_at(pos.x, pos.z)

func get_terrain_height(x: float, z: float) -> float:
	var dist := Vector2(x, z).length()
	if dist < 24.0:
		return 0.0
	var hill := sin(x * 0.035) * cos(z * 0.035) * 6.5 + sin(x * 0.09 + z * 0.07) * 1.8
	# River channel along x ~ 36
	var river_dist := absf(x - 36.0 - sin(z * 0.04) * 8.0)
	if river_dist < 8.0:
		hill -= (8.0 - river_dist) * 0.55
	# Smooth slope down to Harbor & Endless Sea beyond 132m
	if dist > 132.0:
		hill -= (dist - 132.0) * 0.16
	var blend := clampf((dist - 24.0) / 18.0, 0.0, 1.0)
	return hill * blend

func get_ocean_wave_height(x: float, z: float) -> float:
	return -2.2 + sin(x * 0.12 + wave_time * 1.6) * 0.35 + cos(z * 0.10 + wave_time * 1.2) * 0.28

func wrap_globe_position(pos: Vector3) -> Vector3:
	var wrapped := pos
	if absf(wrapped.x) > GLOBE_WRAP_RADIUS:
		wrapped.x = -signf(wrapped.x) * (GLOBE_WRAP_RADIUS - 4.0)
	if absf(wrapped.z) > GLOBE_WRAP_RADIUS:
		wrapped.z = -signf(wrapped.z) * (GLOBE_WRAP_RADIUS - 4.0)
	return wrapped

func update_chunks_around(player_pos: Vector3) -> void:
	if optimizer == null:
		return
	var cx := int(floor(player_pos.x / CHUNK_SIZE))
	var cz := int(floor(player_pos.z / CHUNK_SIZE))
	var center := Vector2i(cx, cz)
	if center == last_player_chunk:
		return
	last_player_chunk = center
	var r := clampi(chunk_load_radius, 1, 4)
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			optimizer.queue_chunk_for_hdd_safe_build(Vector2i(cx + dx, cz + dz))

func get_nearest_shrine_hint(from_pos: Vector3) -> String:
	if pathway_shrines.is_empty():
		return ""
	var best_dist := 99999.0
	var best_name := ""
	for sh in pathway_shrines:
		var d := from_pos.distance_to(sh["pos"])
		if d < best_dist:
			best_dist = d
			best_name = String(sh["label"])
	return "Nearest Shrine: %s (%.0fm)" % [best_name, best_dist]

func spawn_vfx_burst(world_pos: Vector3, tint: Color, radius: float = 0.65, is_major: bool = false) -> void:
	if optimizer == null:
		return
	if settings_system and not settings_system.should_spawn_vfx(is_major):
		return
	var fx_scale := settings_system.get_vfx_scale_multiplier() if settings_system else 1.0
	var fx_emit := settings_system.get_vfx_emission_multiplier() if settings_system else 2.2
	if fx_scale <= 0.01:
		return
	optimizer.activate_pooled_vfx(world_pos, tint, radius * fx_scale, fx_emit, 0.22)

func spawn_holographic_ping(world_pos: Vector3, label_text: String = "PING") -> void:
	var marker := Node3D.new()
	marker.position = world_pos + Vector3(0, 0.2, 0)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.25
	cyl.height = 14.0
	beam.mesh = cyl
	beam.position.y = 7.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.9, 1.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.92, 1.0)
	mat.emission_energy_multiplier = 2.0
	beam.material_override = mat
	marker.add_child(beam)

	var lbl := Label3D.new()
	lbl.text = label_text
	lbl.position.y = 4.2
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.5, 0.98, 1.0)
	marker.add_child(lbl)

	add_child(marker)
	active_pings.append({"node": marker, "pos": world_pos, "label": label_text})
	if active_pings.size() > 6:
		var old: Dictionary = active_pings.pop_front()
		if is_instance_valid(old["node"]):
			old["node"].queue_free()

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
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.26, 0.44)
	sky_mat.sky_horizon_color = Color(0.68, 0.58, 0.48)
	sky_mat.ground_bottom_color = Color(0.12, 0.14, 0.16)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.58, 0.62, 0.68)
	env.fog_density = 0.0025
	world_env.environment = env
	add_child(world_env)

func _update_day_night_lighting() -> void:
	if sun_light == null:
		return
	var frac := time_of_day_sec / DAY_CYCLE_SECONDS
	var angle := frac * TAU - PI * 0.5
	sun_light.rotation.x = -clampf(sin(angle), -0.25, 1.0) * 1.35 - 0.15
	sun_light.rotation.y = frac * TAU
	var daylight := clampf(sin(angle) * 1.4, 0.0, 1.0)
	sun_light.light_energy = lerpf(0.24, 1.35, daylight)
	sun_light.light_color = Color(0.45, 0.55, 0.85).lerp(Color(1.0, 0.94, 0.82), daylight)

func _build_ocean() -> void:
	ocean_mesh = MeshInstance3D.new()
	ocean_mesh.name = "SeamlessGlobeOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400.0, 1400.0)
	ocean_mesh.mesh = plane
	ocean_mesh.position.y = -2.2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.24, 0.38, 0.88)
	mat.roughness = 0.16
	mat.metallic = 0.14
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ocean_mesh.material_override = mat
	add_child(ocean_mesh)

func _build_chunk_mesh(coord: Vector2i) -> void:
	if chunk_nodes.has(coord):
		return
	var chunk_root := StaticBody3D.new()
	chunk_root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	var origin_x := float(coord.x) * CHUNK_SIZE
	var origin_z := float(coord.y) * CHUNK_SIZE

	var grid := 8
	var step := CHUNK_SIZE / float(grid)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ix in range(grid):
		for iz in range(grid):
			var x0 := origin_x + float(ix) * step
			var z0 := origin_z + float(iz) * step
			var x1 := x0 + step
			var z1 := z0 + step

			var p00 := Vector3(x0, get_terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, get_terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, get_terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, get_terrain_height(x1, z1), z1)

			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)

			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)

	st.generate_normals()
	var arr_mesh := st.commit()

	var center_x := origin_x + CHUNK_SIZE * 0.5
	var center_z := origin_z + CHUNK_SIZE * 0.5
	var biome := get_biome_at(center_x, center_z)

	var mi := MeshInstance3D.new()
	mi.mesh = arr_mesh
	mi.material_override = _biome_terrain_mats.get(biome, _biome_terrain_mats.get("default"))
	chunk_root.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	chunk_root.add_child(col)

	# Deterministic Biome-Specific Free-Roam Props (zero disk reads)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(coord.x * 73856093) ^ int(coord.y * 19349663)
	for i in range(6):
		var px := origin_x + rng.randf_range(4.0, CHUNK_SIZE - 4.0)
		var pz := origin_z + rng.randf_range(4.0, CHUNK_SIZE - 4.0)
		var dist_hub := Vector2(px, pz).length()
		var py := get_terrain_height(px, pz)
		if dist_hub < 26.0 or py < -1.0:
			continue
		var prop_biome := get_biome_at(px, pz)
		var sc := rng.randf_range(0.8, 1.45)
		match prop_biome:
			"Sunscorch Desert":
				_add_biome_pillar(chunk_root, Vector3(px, py, pz), sc, Color(0.22, 0.52, 0.24) if i < 4 else Color(0.68, 0.38, 0.22), false)
			"Frostpeak Tundra":
				_add_biome_pillar(chunk_root, Vector3(px, py, pz), sc, Color(0.68, 0.88, 1.0), true)
			"Obsidian Ashlands":
				_add_biome_pillar(chunk_root, Vector3(px, py, pz), sc, Color(0.95, 0.30, 0.10) if i < 2 else Color(0.12, 0.11, 0.14), i < 2)
			_:
				if i < 4:
					_add_pine_tree(chunk_root, Vector3(px, py, pz), sc)
				else:
					_add_boulder(chunk_root, Vector3(px, py, pz), sc)

	add_child(chunk_root)
	chunk_nodes[coord] = chunk_root

func _ensure_shared_chunk_resources() -> void:
	if _unit_pillar_mesh != null:
		return
	var biome_cols := {
		"Sunscorch Desert": Color(0.76, 0.56, 0.34),
		"Frostpeak Tundra": Color(0.84, 0.90, 0.96),
		"Obsidian Ashlands": Color(0.16, 0.14, 0.17),
		"Azure Coast & Sea": Color(0.68, 0.62, 0.44),
		"Ironspire Metropolis": Color(0.26, 0.31, 0.24),
		"default": Color(0.20, 0.36, 0.20)
	}
	for bname in biome_cols.keys():
		var bm := StandardMaterial3D.new()
		bm.albedo_color = biome_cols[bname]
		bm.roughness = 0.88
		_biome_terrain_mats[bname] = bm

	_unit_pillar_mesh = CylinderMesh.new()
	_unit_pillar_mesh.top_radius = 0.22
	_unit_pillar_mesh.bottom_radius = 0.65
	_unit_pillar_mesh.height = 3.6

	_pine_trunk_mesh = CylinderMesh.new()
	_pine_trunk_mesh.top_radius = 0.16
	_pine_trunk_mesh.bottom_radius = 0.26
	_pine_trunk_mesh.height = 2.8
	_pine_trunk_mat = StandardMaterial3D.new()
	_pine_trunk_mat.albedo_color = Color(0.28, 0.19, 0.12)
	_pine_trunk_mat.roughness = 0.9

	_pine_crown_mesh = CylinderMesh.new()
	_pine_crown_mesh.top_radius = 0.05
	_pine_crown_mesh.bottom_radius = 1.45
	_pine_crown_mesh.height = 4.2
	_pine_crown_mat = StandardMaterial3D.new()
	_pine_crown_mat.albedo_color = Color(0.11, 0.26, 0.15)
	_pine_crown_mat.roughness = 0.85

	_unit_boulder_mesh = SphereMesh.new()
	_unit_boulder_mesh.radius = 0.9
	_unit_boulder_mesh.height = 1.3
	_boulder_mat = StandardMaterial3D.new()
	_boulder_mat.albedo_color = Color(0.32, 0.34, 0.33)
	_boulder_mat.roughness = 0.92

func _add_biome_pillar(parent: Node3D, pos: Vector3, sc: float, col: Color, emissive: bool) -> void:
	_ensure_shared_chunk_resources()
	var m := MeshInstance3D.new()
	m.mesh = _unit_pillar_mesh
	m.scale = Vector3.ONE * sc
	m.position = pos + Vector3(0, 1.8 * sc, 0)
	var mkey := "%s_%s" % [col.to_html(false), "E" if emissive else "N"]
	if not _pillar_mats.has(mkey):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.65
		if emissive:
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 1.4
		_pillar_mats[mkey] = mat
	m.material_override = _pillar_mats[mkey]
	parent.add_child(m)

func _add_pine_tree(parent: Node3D, pos: Vector3, sc: float) -> void:
	_ensure_shared_chunk_resources()
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc

	var trunk := MeshInstance3D.new()
	trunk.mesh = _pine_trunk_mesh
	trunk.position.y = 1.4
	trunk.material_override = _pine_trunk_mat
	tree.add_child(trunk)

	var crown := MeshInstance3D.new()
	crown.mesh = _pine_crown_mesh
	crown.position.y = 4.2
	crown.material_override = _pine_crown_mat
	tree.add_child(crown)

	parent.add_child(tree)

func _add_boulder(parent: Node3D, pos: Vector3, sc: float) -> void:
	_ensure_shared_chunk_resources()
	var rock := MeshInstance3D.new()
	rock.mesh = _unit_boulder_mesh
	rock.scale = Vector3.ONE * sc
	rock.position = pos + Vector3(0, 0.35 * sc, 0)
	rock.material_override = _boulder_mat
	parent.add_child(rock)

func _prune_evicted_chunk_nodes() -> void:
	if optimizer == null:
		return
	for coord in chunk_nodes.keys():
		if not optimizer.active_chunk_ring.has(coord):
			var node: Node = chunk_nodes[coord]
			if is_instance_valid(node):
				node.queue_free()
			chunk_nodes.erase(coord)

func _build_hub_landmarks() -> void:
	_make_station("RealisticForge", Vector3(-8, 0.6, -6), Vector3(2.2, 1.2, 1.4), Color(0.85, 0.35, 0.12), "REALISTIC FORGE [E]")
	_make_station("RitualCauldron", Vector3(8, 0.7, -6), Vector3(1.6, 1.4, 1.6), Color(0.32, 0.78, 0.92), "RITUAL CAULDRON [E]")
	_make_station("MerchantStall", Vector3(11, 1.2, 6), Vector3(3.0, 2.4, 2.0), Color(0.75, 0.56, 0.22), "MERCHANT SHOP [E]")
	for tpos in [Vector3(-5, 0, -5), Vector3(5, 0, -5), Vector3(-5, 0, 5), Vector3(5, 0, 5)]:
		_make_standing_torch(tpos)

func _build_harbor_dock_and_lighthouse() -> void:
	# Wooden Pier extending from Harbor of Dawn out to the Endless Sea
	var pier := StaticBody3D.new()
	pier.name = "HarborOfDawnPier"
	pier.position = Vector3(138.0, -1.1, 0.0)
	var pmi := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(28.0, 0.6, 8.0)
	pmi.mesh = pbox
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.34, 0.23, 0.14)
	pmat.roughness = 0.86
	pmi.material_override = pmat
	pier.add_child(pmi)
	var pcol := CollisionShape3D.new()
	var ps := BoxShape3D.new()
	ps.size = Vector3(28.0, 0.6, 8.0)
	pcol.shape = ps
	pier.add_child(pcol)
	add_child(pier)

	# Coastal Lighthouse Beacon
	var lh := StaticBody3D.new()
	lh.name = "HarborLighthouse"
	var lhy := get_terrain_height(122.0, -14.0)
	lh.position = Vector3(122.0, lhy + 9.0, -14.0)
	var lmi := MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.top_radius = 1.6
	lcyl.bottom_radius = 2.4
	lcyl.height = 18.0
	lmi.mesh = lcyl
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.84, 0.82, 0.76)
	lmat.roughness = 0.72
	lmi.material_override = lmat
	lh.add_child(lmi)
	var beacon := OmniLight3D.new()
	beacon.position.y = 9.5
	beacon.light_color = Color(1.0, 0.85, 0.45)
	beacon.light_energy = 4.0
	beacon.omni_range = 42.0
	lh.add_child(beacon)
	add_child(lh)

func _make_station(station_name: String, pos: Vector3, size: Vector3, glow_color: Color, label_text: String) -> void:
	var body := StaticBody3D.new()
	body.name = station_name
	body.position = pos
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow_color.darkened(0.35)
	mat.metallic = 0.55
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission = glow_color
	mat.emission_energy_multiplier = 0.75
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var lbl := Label3D.new()
	lbl.text = label_text
	lbl.position.y = size.y * 0.75 + 0.6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.add_child(lbl)
	add_child(body)

func _make_standing_torch(pos: Vector3) -> void:
	var torch := Node3D.new()
	torch.position = pos
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 2.6
	post.mesh = cyl
	post.position.y = 1.3
	torch.add_child(post)
	var flame := OmniLight3D.new()
	flame.position.y = 2.75
	flame.light_color = Color(1.0, 0.68, 0.28)
	flame.light_energy = 2.2
	flame.omni_range = 14.0
	torch.add_child(flame)
	add_child(torch)

func _build_grapple_spires() -> void:
	var spire_positions := [
		Vector3(0, 0, -28), Vector3(-24, 0, -22), Vector3(24, 0, -22),
		Vector3(-28, 0, 12), Vector3(28, 0, 12), Vector3(0, 0, 32),
		Vector3(-44, 0, -40), Vector3(44, 0, -40)
	]
	for i in range(spire_positions.size()):
		var p: Vector3 = spire_positions[i]
		var h := get_terrain_height(p.x, p.z)
		var tower := StaticBody3D.new()
		tower.name = "GrappleSpire_%d" % i
		tower.position = Vector3(p.x, h + 11.0, p.z)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.2, 22.0, 4.2)
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.21, 0.24)
		mat.roughness = 0.78
		mi.material_override = mat
		tower.add_child(mi)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(4.2, 22.0, 4.2)
		col.shape = shape
		tower.add_child(col)
		add_child(tower)

func _build_pathway_shrines() -> void:
	pathway_shrines.clear()
	var shrine_coords := [
		{"name": "Misty Hill Shrine", "pos": Vector3(-34, 0, -18)},
		{"name": "Riverbend Altar", "pos": Vector3(36, 0, 18)},
		{"name": "Forgotten Spire Relic", "pos": Vector3(0, 0, -52)},
		{"name": "Western Fog Monolith", "pos": Vector3(-48, 0, 34)},
		{"name": "Coastal Sea-Mist Shrine", "pos": Vector3(58, 0, -32)}
	]
	for i in range(shrine_coords.size()):
		var sc: Dictionary = shrine_coords[i]
		var base_p: Vector3 = sc["pos"]
		var y := get_terrain_height(base_p.x, base_p.z)
		var world_p := Vector3(base_p.x, y + 1.2, base_p.z)
		var shrine := StaticBody3D.new()
		shrine.name = "PathwayShrine_%d" % i
		shrine.position = world_p
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.85
		cyl.height = 2.6
		pillar.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.28, 0.14, 0.42)
		mat.metallic = 0.4
		mat.roughness = 0.35
		mat.emission_enabled = true
		mat.emission = Color(0.66, 0.32, 0.96)
		mat.emission_energy_multiplier = 1.4
		pillar.material_override = mat
		shrine.add_child(pillar)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.85
		shape.height = 2.6
		col.shape = shape
		shrine.add_child(col)
		var light := OmniLight3D.new()
		light.position.y = 1.8
		light.light_color = Color(0.72, 0.38, 1.0)
		light.light_energy = 2.5
		light.omni_range = 16.0
		shrine.add_child(light)
		var lbl := Label3D.new()
		lbl.text = "UNKNOWN PATHWAY SHRINE [E]"
		lbl.position.y = 2.2
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.88, 0.72, 1.0)
		shrine.add_child(lbl)
		add_child(shrine)
		pathway_shrines.append({"id": "shrine", "label": String(sc["name"]), "pos": world_p, "range": 5.5})

func _build_tinkertown_district() -> void:
	# Act II Story Continuation: Tinkertown Clockwork District (SE at x=68, z=54)
	var center_x := 68.0
	var center_z := 54.0
	var y := get_terrain_height(center_x, center_z)
	var spire := StaticBody3D.new()
	spire.name = "TinkertownGrandGearSpire"
	spire.position = Vector3(center_x, y + 7.5, center_z)

	var tower_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.0
	cyl.bottom_radius = 3.2
	cyl.height = 15.0
	tower_mi.mesh = cyl
	tower_mi.material_override = GameCatalog.build_pbr_material("ARCANE_CRYSTAL_AND_GOLD", GameCatalog.LootRarity.RARE)
	spire.add_child(tower_mi)

	var gear_ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 3.6
	tor.outer_radius = 4.4
	gear_ring.mesh = tor
	gear_ring.position.y = 3.5
	gear_ring.material_override = GameCatalog.build_pbr_material("GUNMETAL_AND_WALNUT", GameCatalog.LootRarity.EPIC)
	spire.add_child(gear_ring)

	var lamp := OmniLight3D.new()
	lamp.position.y = 8.2
	lamp.light_color = Color(1.0, 0.72, 0.25)
	lamp.light_energy = 3.8
	lamp.omni_range = 32.0
	spire.add_child(lamp)

	var lbl := Label3D.new()
	lbl.text = "TINKERTOWN — GRAND GEAR-SPIRE (ACT II)"
	lbl.position.y = 9.0
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.86, 0.42)
	spire.add_child(lbl)

	add_child(spire)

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
		# Harbor of Dawn (3 NPCs)
		{"id": "npc_captain",     "name": "Captain Thorne",     "pos": Vector3(128.0, 0, -3.5), "color": Color(0.18, 0.30, 0.52)},
		{"id": "npc_rell",        "name": "Quartermaster Rell", "pos": Vector3(118.0, 0, 6.0),  "color": Color(0.46, 0.38, 0.26)},
		{"id": "npc_isolde",      "name": "Navigator Isolde",   "pos": Vector3(135.0, 0, -14.0),"color": Color(0.22, 0.48, 0.58)},
		# Biome Outpost Guides (3 NPCs)
		{"id": "npc_sylva",       "name": "Ranger Sylva (Whisperwoods)", "pos": Vector3(-42.0, 0, -24.0), "color": Color(0.20, 0.50, 0.26)},
		{"id": "npc_tariq",       "name": "Nomad Tariq (Desert)",        "pos": Vector3(52.0, 0, -34.0),  "color": Color(0.82, 0.62, 0.32)},
		{"id": "npc_bjorn",       "name": "Frostwarden Bjorn (Tundra)",  "pos": Vector3(-52.0, 0, 36.0),  "color": Color(0.68, 0.80, 0.90)},
		# Blox Fruits-Style Voiced Aura (Haki) Tutors (2 NPCs)
		{"id": "npc_armament_tutor",    "name": "Master Kenji (Armament Aura Tutor)",     "pos": Vector3(34.0, 0, 18.0),   "color": Color(0.14, 0.12, 0.18)},
		{"id": "npc_observation_tutor", "name": "Seer Kora (Observation Instinct Tutor)", "pos": Vector3(-28.0, 0, -34.0), "color": Color(0.26, 0.52, 0.78)}
	]
	for d in defs:
		var bp: Vector3 = d["pos"]
		var gy := get_terrain_height(bp.x, bp.z)
		var wp := Vector3(bp.x, gy, bp.z)
		var npc := Node3D.new()
		npc.name = String(d["id"])
		npc.position = wp

		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.36
		cap.height = 1.45
		body.mesh = cap
		body.position.y = 0.78
		var mat := StandardMaterial3D.new()
		mat.albedo_color = d["color"]
		mat.roughness = 0.62
		body.material_override = mat
		npc.add_child(body)

		var head := MeshInstance3D.new()
		var hsph := SphereMesh.new()
		hsph.radius = 0.21
		hsph.height = 0.42
		head.mesh = hsph
		head.position.y = 1.68
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.54, 0.36, 0.25)
		head.material_override = hmat
		npc.add_child(head)

		var lbl := Label3D.new()
		lbl.text = "%s [E to Talk]" % d["name"]
		lbl.position.y = 2.15
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(1.0, 0.94, 0.75)
		npc.add_child(lbl)

		add_child(npc)
		npcs.append({"id": String(d["id"]), "name": String(d["name"]), "pos": wp, "node": npc})

func _build_astral_waygates() -> void:
	if teleport_system == null:
		return
	var gate_defs := [
		{"id": "hub", "name": "Dawnlight Hub Waygate", "pos": Vector3(0, 0, -14), "unlocked": true},
		{"id": "tinkertown", "name": "Tinkertown Clockwork Gate", "pos": Vector3(62, 0, 46), "unlocked": false},
		{"id": "harbor", "name": "Harbor of Dawn Pier", "pos": Vector3(124, 0, 2), "unlocked": false},
		{"id": "highland", "name": "Misty Highland Ridge", "pos": Vector3(-56, 0, -26), "unlocked": false},
		{"id": "spires", "name": "Sunken Spire Valley", "pos": Vector3(6, 0, -76), "unlocked": false},
		{"id": "embercliff", "name": "Embercliff Coast", "pos": Vector3(72, 0, 48), "unlocked": false},
		{"id": "north_ruins", "name": "Northern Ruins Watch", "pos": Vector3(-18, 0, 74), "unlocked": false}
	]
	for gd in gate_defs:
		var bp: Vector3 = gd["pos"]
		var y := get_terrain_height(bp.x, bp.z)
		var wp := Vector3(bp.x, y, bp.z)
		var gate := Node3D.new()
		gate.name = "Waygate_%s" % gd["id"]
		gate.position = wp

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
		mat.emission_energy_multiplier = 1.6
		arch.material_override = mat
		gate.add_child(arch)

		var lbl := Label3D.new()
		lbl.text = "ASTRAL WAYGATE: %s [E]" % gd["name"]
		lbl.position.y = 4.2
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.45, 0.95, 1.0)
		gate.add_child(lbl)

		add_child(gate)
		teleport_system.register_waygate(String(gd["id"]), String(gd["name"]), wp, bool(gd["unlocked"]), gate)

func _build_boardable_cars_and_ships() -> void:
	vehicles.clear()
	_spawn_steam_car("car_hub", "Victorian Steam-Car", Vector3(-12, 0.75, 8))
	_spawn_steam_car("car_harbor", "Harbor Roadster", Vector3(114, get_terrain_height(114, 6) + 0.75, 6))
	_spawn_sailing_ship("ship_dawn", "HMS Dawnbreaker Galleon", Vector3(156, -1.6, 8))
	_spawn_sailing_ship("ship_west", "Crimson Horizon Frigate", Vector3(-156, -1.6, -10))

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

	var lbl := Label3D.new()
	lbl.text = "%s [E to Board]" % vname
	lbl.position.y = 1.9
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car.add_child(lbl)

	add_child(car)
	vehicles.append({"id": vid, "name": vname, "type": "car", "node": car})

func _spawn_sailing_ship(vid: String, vname: String, pos: Vector3) -> void:
	var ship := StaticBody3D.new()
	ship.name = vid
	ship.position = pos

	var hull := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(4.8, 1.8, 11.5)
	hull.mesh = hbox
	hull.material_override = GameCatalog.build_pbr_material("TIMBER_LEATHER_AND_BONE", GameCatalog.LootRarity.RARE)
	ship.add_child(hull)

	var mast := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.14
	mcyl.bottom_radius = 0.24
	mcyl.height = 9.5
	mast.mesh = mcyl
	mast.position = Vector3(0, 5.2, -0.5)
	ship.add_child(mast)

	var sail := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(5.6, 5.8, 0.18)
	sail.mesh = sbox
	sail.position = Vector3(0, 6.0, -0.85)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.94, 0.90, 0.80)
	smat.roughness = 0.8
	sail.material_override = smat
	ship.add_child(sail)

	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 2.5, 5.2)
	lantern.light_color = Color(1.0, 0.78, 0.35)
	lantern.light_energy = 2.6
	lantern.omni_range = 18.0
	ship.add_child(lantern)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.8, 2.0, 11.5)
	col.shape = shape
	ship.add_child(col)

	var lbl := Label3D.new()
	lbl.text = "%s [E to Board Ship]" % vname
	lbl.position.y = 3.2
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ship.add_child(lbl)

	add_child(ship)
	vehicles.append({"id": vid, "name": vname, "type": "ship", "node": ship})

func _update_moored_ships_buoyancy() -> void:
	for v in vehicles:
		if String(v["type"]) == "ship" and is_instance_valid(v["node"]):
			var n: Node3D = v["node"]
			var sea_y := get_ocean_wave_height(n.global_position.x, n.global_position.z)
			n.global_position.y = lerpf(n.global_position.y, sea_y + 0.45, 0.12)
			n.rotation.x = sin(wave_time * 1.4 + n.global_position.x * 0.05) * 0.04
			n.rotation.z = cos(wave_time * 1.1 + n.global_position.z * 0.05) * 0.05
