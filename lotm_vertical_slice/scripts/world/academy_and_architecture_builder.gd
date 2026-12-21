class_name AcademyAndArchitectureBuilder
extends RefCounted

## Dawnspire Arcane Academy Campus, Dawnlight Town Walk-Through Avenue,
## Taros Adventurers' Guildhall & Volumes I-VI World Architecture Builder.
##
## Guarantees:
## - Every building has a genuinely hollow, walkable 3D interior (ZERO sealed solid boxes).
## - Every main doorway has >= 3.2m clear width x >= 4.0m clear height with zero blocking collision.
## - Interior headroom >= 5.4m so the third-person camera glides cleanly indoors without clipping.
## - Accessible building registry (`get_accessible_buildings()`) exposes exact centers,
##   door entry points, interior points, rear exits, bounds, and categories for JourneyMap,
##   compass markers, thermal shelter checks, and automated doorway-clearance verification.
## - Spawns 16 visible, animated Academy Students, Faculty, Guild Leaders & Veterans from the
##   26-model Quaternius + Vault Models internet character pool with frame-0 posing (0 T-poses).

const ENV_ROOT := "res://assets/third_party/environment"
const PROP_ROOT := "res://assets/third_party/props"

static var _accessible_buildings: Array[Dictionary] = []
static var _registered_dorm_beds: Array[Dictionary] = []
static var _spawned_student_npcs: Array[Dictionary] = []
static var _mat_cache: Dictionary = {}


static func clear_registry() -> void:
	_accessible_buildings.clear()
	_registered_dorm_beds.clear()
	_spawned_student_npcs.clear()


static func clear_cache() -> void:
	_mat_cache.clear()
	clear_registry()


static func get_accessible_buildings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _accessible_buildings:
		out.append(b.duplicate(false))
	return out


static func get_accessible_building(building_id: String) -> Dictionary:
	for b in _accessible_buildings:
		if String(b.get("id", "")) == building_id:
			return b.duplicate(false)
	return {}


static func get_dorm_beds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bed in _registered_dorm_beds:
		out.append(bed.duplicate(true))
	return out


static func get_spawned_student_npcs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _spawned_student_npcs:
		out.append(entry.duplicate(false))
	return out


static func register_dorm_beds_with_sleep_system(sleep_sys: SleepAndInsomniaSystem) -> int:
	if sleep_sys == null:
		return 0
	var count: int = 0
	for bed in _registered_dorm_beds:
		sleep_sys.register_bed(
			String(bed.get("id", "")),
			bed.get("pos", Vector3.ZERO) as Vector3,
			String(bed.get("style", "village_canopy")),
			String(bed.get("name", "Dawnspire Dorm Canopy Bed"))
		)
		count += 1
	return count


static func is_position_inside_building(world_pos: Vector3, margin: float = 0.0) -> Dictionary:
	for b in _accessible_buildings:
		if margin <= 0.0:
			var bounds: AABB = b.get("bounds", AABB()) as AABB
			if bounds.has_point(world_pos):
				return b.duplicate(false)
		else:
			var xf: Transform3D = b.get("transform", Transform3D.IDENTITY) as Transform3D
			var local_p: Vector3 = xf.affine_inverse() * world_pos
			var half_w: float = float(b.get("width", 12.0)) * 0.5 + margin
			var half_d: float = float(b.get("depth", 14.0)) * 0.5 + margin
			if absf(local_p.x) <= half_w and absf(local_p.z) <= half_d:
				return b.duplicate(false)
	return {}


static func _get_mat(key: String, col: Color, rough: float = 0.78, metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0, alpha: float = 1.0) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key] as Material
	var lk := key.to_lower()
	if emit_energy <= 0.001 and alpha < 0.99 and (lk.contains("glass") or lk.contains("window")):
		var glass_mat := OmniSurfaceLibrary.get_preset_material("window_glass", {
			"shallow_color": Color(maxf(col.r, 0.25), maxf(col.g, 0.30), maxf(col.b, 0.38), clampf(alpha, 0.28, 0.72)),
			"deep_color": Color(maxf(col.r * 0.45, 0.10), maxf(col.g * 0.48, 0.14), maxf(col.b * 0.55, 0.20), clampf(alpha + 0.14, 0.38, 0.84)),
			"base_roughness": clampf(rough, 0.03, 0.22),
		})
		_mat_cache[key] = glass_mat
		return glass_mat
	if emit_energy <= 0.001 and alpha >= 0.99:
		if lk.contains("iron") or lk.contains("mullion"):
			var iron_mat := OmniSurfaceLibrary.get_preset_material("cast_iron", {
				"primary_albedo": Color(maxf(col.r, 0.18), maxf(col.g, 0.18), maxf(col.b, 0.20), 1.0),
				"base_roughness": clampf(rough, 0.25, 0.82),
				"metallic_base": maxf(metal, 0.78),
			})
			_mat_cache[key] = iron_mat
			return iron_mat
		if lk.contains("tracery") or lk.contains("plinth"):
			var stone_mat := OmniSurfaceLibrary.get_preset_material("masonry_stone", {
				"primary_albedo": Color(maxf(col.r, 0.24), maxf(col.g, 0.24), maxf(col.b, 0.26), 1.0),
				"base_roughness": clampf(rough, 0.55, 0.94),
				"state_mud_grime": 0.42,
			})
			_mat_cache[key] = stone_mat
			return stone_mat
		if lk.contains("mahogany") or lk.contains("timber") or lk.contains("wood") or lk.contains("oak"):
			var wood_mat := OmniSurfaceLibrary.get_preset_material("weathered_timber", {
				"primary_albedo": Color(maxf(col.r, 0.20), maxf(col.g, 0.14), maxf(col.b, 0.10), 1.0),
				"base_roughness": clampf(rough, 0.38, 0.90),
			})
			_mat_cache[key] = wood_mat
			return wood_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(maxf(col.r, 0.072), maxf(col.g, 0.080), maxf(col.b, 0.104), alpha)
	mat.roughness = rough
	mat.metallic = metal
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	_mat_cache[key] = mat
	return mat


static func _get_pbr_stone(prefix: String, uv_scale: float, preset: String, tint: Color) -> Material:
	var key := "omni_pbr_%s_%.2f_%s_%s" % [prefix, uv_scale, preset, tint.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key] as Material
	# Lift dark tints slightly so shadowed Gothic walls read as sunlit limestone/ashlar, never pitch-black #111
	var lifted := Color(
		maxf(tint.r, 0.38 if preset == "stone" else 0.26),
		maxf(tint.g, 0.37 if preset == "stone" else 0.24),
		maxf(tint.b, 0.35 if preset == "stone" else 0.22),
		1.0
	)
	var tri_s: float = clampf(uv_scale * 0.085, 0.18, 0.65)
	var omni_preset := "masonry_stone"
	if prefix.contains("cobble"):
		omni_preset = "cobblestone_road"
	elif prefix.contains("floor") or prefix.contains("plank"):
		omni_preset = "interior_floorboard"
	elif preset != "stone" and (prefix.contains("wood") or prefix.contains("timber") or prefix.contains("bark")):
		omni_preset = "weathered_timber"
	var mat := OmniSurfaceLibrary.get_preset_material(omni_preset, {
		"primary_albedo": lifted,
		"uv_or_world_scale": tri_s,
		"base_roughness": 0.82 if preset == "stone" else 0.74,
		"state_mud_grime": 0.36 if omni_preset != "interior_floorboard" else 0.0,
	})
	_mat_cache[key] = mat
	return mat


static func _sample_ground_y(world: Node, x: float, z: float) -> float:
	if world != null and world.has_method("get_terrain_height"):
		return float(world.call("get_terrain_height", x, z))
	return 0.0


static func _overlaps_existing_building(cx: float, cz: float, my_radius: float) -> bool:
	for b in _accessible_buildings:
		var bc: Vector3 = b.get("center", Vector3.ZERO) as Vector3
		var bw: float = float(b.get("width", 12.0))
		var bd: float = float(b.get("depth", 14.0))
		var other_r: float = sqrt(bw * bw + bd * bd) * 0.5
		if Vector2(cx - bc.x, cz - bc.z).length() < (my_radius + other_r + 3.0):
			return true
	return false


static func _find_dry_land_pos(world: Node, desired_x: float, desired_z: float, min_y: float = 1.1, half_w: float = 6.5, half_d: float = 7.5) -> Vector2:
	var my_r: float = sqrt(half_w * half_w + half_d * half_d)
	var h0: float = _sample_ground_y(world, desired_x, desired_z)
	if h0 >= min_y and not _overlaps_existing_building(desired_x, desired_z, my_r):
		return Vector2(desired_x, desired_z)
	# Deterministic outward spiral search for nearest dry ground clear of existing buildings & hub plaza
	var step: float = 4.5
	for ring in range(1, 22):
		var r: float = float(ring) * step
		var steps: int = 16
		for k in range(steps):
			var ang: float = float(k) * TAU / float(steps) + float(ring) * 0.23
			var cx: float = desired_x + cos(ang) * r
			var cz: float = desired_z + sin(ang) * r
			if Vector2(cx, cz).length() < 26.0:
				continue
			var h: float = _sample_ground_y(world, cx, cz)
			if h < min_y or h > 22.0:
				continue
			if _overlaps_existing_building(cx, cz, my_r):
				continue
			return Vector2(cx, cz)
	return Vector2(desired_x, desired_z)


static func _compute_footprint_base_y(world: Node, center_xz: Vector2, half_w: float, half_d: float, yaw_rad: float, min_y: float = 1.2) -> float:
	var basis := Basis(Vector3.UP, yaw_rad)
	var probes: Array[Vector2] = [
		center_xz,
		_rot_xz(center_xz, basis, Vector3(-half_w, 0.0, -half_d)),
		_rot_xz(center_xz, basis, Vector3(half_w, 0.0, -half_d)),
		_rot_xz(center_xz, basis, Vector3(-half_w, 0.0, half_d)),
		_rot_xz(center_xz, basis, Vector3(half_w, 0.0, half_d)),
		_rot_xz(center_xz, basis, Vector3(0.0, 0.0, half_d + 1.5)),
	]
	var max_y: float = -999.0
	for p in probes:
		max_y = maxf(max_y, _sample_ground_y(world, p.x, p.y))
	if max_y < -500.0:
		max_y = 0.0
	return maxf(max_y + 0.14, min_y)


static func _rot_xz(origin_xz: Vector2, basis: Basis, local_off: Vector3) -> Vector2:
	var r: Vector3 = basis * local_off
	return Vector2(origin_xz.x + r.x, origin_xz.y + r.z)


static func _yaw_toward(from_xz: Vector2, target_xz: Vector2) -> float:
	var d: Vector2 = target_xz - from_xz
	if d.length_squared() < 0.0001:
		return 0.0
	# Local +Z front door points along (sin(yaw), 0, cos(yaw))
	return atan2(d.x, d.y)


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, segs: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 10
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_col_box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = pos
	col.rotation_degrees = rot_deg
	parent.add_child(col)
	return col


static func _add_interior_light(parent: Node3D, pos: Vector3, col: Color, energy: float = 1.65, range_m: float = 18.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.omni_range = range_m
	l.shadow_enabled = false
	l.light_bake_mode = Light3D.BAKE_DISABLED
	WorldDressingHelper._tag_practical_light(l, energy)
	parent.add_child(l)
	return l


static func _add_floating_chandelier(parent: Node3D, pos: Vector3, light_col: Color = Color(1.0, 0.86, 0.54), energy: float = 1.65) -> void:
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var wax := _get_mat("arch_wax", Color(0.92, 0.89, 0.80), 0.65)
	var flame := _get_mat("arch_candle_flame", Color(1.0, 0.90, 0.56), 0.25, 0.0, Color(1.0, 0.82, 0.38), 1.35)
	var ch := Node3D.new()
	ch.position = pos
	_add_cyl(ch, 0.05, 0.05, 1.4, Vector3(0.0, 0.70, 0.0), brass, 8)
	_add_torus(ch, 0.92, 1.04, Vector3(0.0, 0.0, 0.0), brass)
	for ci in range(6):
		var a := float(ci) * TAU / 6.0
		var cp := Vector3(cos(a) * 0.98, 0.18, sin(a) * 0.98)
		_add_cyl(ch, 0.055, 0.055, 0.32, cp, wax, 6)
		_add_cyl(ch, 0.03, 0.06, 0.14, cp + Vector3(0.0, 0.22, 0.0), flame, 6)
	_add_interior_light(ch, Vector3(0.0, -0.25, 0.0), light_col, energy, 20.0)
	parent.add_child(ch)


static func _try_prop_glb(parent: Node3D, res_path: String, pos: Vector3, yaw_deg: float = 0.0, scale_mul: float = 1.0, preset: String = "prop") -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var inst := Model3DLoader.load_third_party_glb(res_path)
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scale_mul
	ToonMaterialLibrary.apply_to(inst, preset, {"outline": false})
	parent.add_child(inst)
	return inst


## Builds all Dawnspire Arcane Academy Campus halls, Dawnlight Town walk-through avenue
## buildings (Cathedral of the Sleepless Star, Blackthorn Watch-House, Crimson Divination Parlor,
## Taros Adventurers' & Ascendants' Guildhall, Gatehouse, Village Smithy), and Volumes II-VI
## open-world landmark buildings.
static func build_all(world: Node3D, add_cb: Callable, sleep_sys: SleepAndInsomniaSystem = null) -> Array[Dictionary]:
	clear_registry()
	var root := Node3D.new()
	root.name = "DawnspireAcademyAndArchitecture"

	# 0. Dawnspire Grand Courtyard Framing (Colonades, Gothic Archways, Campus Lanterns right around Spawn!)
	_build_academy_courtyard_framing(world, root)

	# =========================================================================
	# GROUP A — DAWNLIGHT TOWN & DAWNSPIRE ARCANE ACADEMY (VOLUME I START TOWN)
	# =========================================================================

	# 1. Dawnspire Academy Great Hall & Atrium (walk straight in AND out rear cloister exit!)
	_build_academy_great_hall(world, root)

	# 2. Grand Astral Library & Archives (multi-tier bookshelves, spinning brass astrolabe, lore lecterns)
	_build_astral_library(world, root)

	# 3. Student Dormitory Wing & Common Room (hearth, alcoves, 2 functional sleepable canopy beds!)
	_build_dormitory_wing(world, root, sleep_sys)

	# 4. Arcane Dueling Cloister & Training Annex (open 4-sided stone colonnade + rune dueling ring)
	_build_dueling_cloister(world, root)

	# 5. Artificer & Alchemy Workshop Hall (walkable interior with Forge, Alchemy, Masonry & Runic benches)
	_build_artificer_workshop(world, root)

	# 6. Cathedral of the Sleepless Star (Nocturne Cathedral — twin black-granite belfries, rose window, pews, altar)
	_build_cathedral_sleepless_star(world, root)

	# 7. Blackthorn Watch-House & Sealed Relic Gate (reception, tactical briefing table, stairwell to Sealed Vault Gate)
	_build_blackthorn_watchhouse(world, root)

	# 8. The Crimson Divination Parlor & Club (mahogany gaslamp townhouse, brass astrolabe sign, velvet reading room)
	_build_crimson_divination_parlor(world, root)

	# 9. Taros Adventurers' & Ascendants' Guildhall (reception counter, Bounty Board, F->S Rank Banners, hearth)
	_build_taros_guildhall(world, root)

	# 10. Dawnlight Stone Gatehouse & Bridge Archway (walk-through tunnel arch + walkable stairs to lookout parapet!)
	_build_dawnlight_gatehouse(world, root)

	# 11. Dawnlight Village Smithy & Open-Door Cottage (near southeast market road)
	_build_village_smithy_cottage(world, root)

	# =========================================================================
	# GROUP B — VOLUMES II-VI OPEN-WORLD WALK-THROUGH LANDMARKS
	# =========================================================================

	# 12. The Red-Sand Solar Observatory (Sunscorch Desert — Vol. III)
	_build_red_sand_observatory(world, root)

	# 13. The Frostpeak Bell-Monastery (Frostpeak Tundra — Vol. III)
	_build_frostpeak_bell_monastery(world, root)

	# 14. Cathedral of the Brass & Steam (Ironspire / Tinkertown — Vol. IV)
	_build_cathedral_brass_steam(world, root)

	# 15. The Gilded Exchange & Noble Salon Hall (Ironspire / Tinkertown — Vol. IV)
	_build_gilded_exchange_salon(world, root)

	# 16. Ironspire Clockwork Foundry & Detective Annex (Ironspire / Tinkertown — Vol. IV)
	_build_ironspire_clockwork_foundry(world, root)

	# 17. Cathedral of the Tempest Tide (Harbor of Dawn — Vol. V)
	_build_cathedral_tempest_tide(world, root)

	# 18. The Admiralty Guildhall & Salt-Barrel Tavern (Harbor of Dawn — Vol. V)
	_build_admiralty_guildhall_tavern(world, root)

	# 19. The Sunken Astral Citadel & Chamber of the Twenty-Seven Seats (Obsidian Ashlands — Vol. VI)
	_build_sunken_astral_citadel(world, root)

	add_cb.call(root)
	return get_accessible_buildings()


# ---------------------------------------------------------------------------
# Courtyard Framing around Dawnlight Hub / Starting Spawn
# ---------------------------------------------------------------------------

static func _build_academy_courtyard_framing(world: Node, parent: Node3D) -> void:
	var courtyard := Node3D.new()
	courtyard.name = "DawnspireGrandCourtyard"
	parent.add_child(courtyard)

	var stone_mat := _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.76, 0.74, 0.70))
	var marble_mat := _get_mat("courtyard_marble", Color(0.86, 0.83, 0.77), 0.50)
	var brass_mat := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var slate_mat := _get_mat("courtyard_slate", Color(0.24, 0.29, 0.38), 0.72)
	var banner_crimson := _get_mat("banner_crimson", Color(0.62, 0.16, 0.20), 0.82)
	var banner_azure := _get_mat("banner_azure", Color(0.18, 0.34, 0.62), 0.82)
	var flame_mat := _get_mat("arch_candle_flame", Color(1.0, 0.90, 0.56), 0.25, 0.0, Color(1.0, 0.82, 0.38), 1.35)

	# North Academy Grand Welcome Archway at (0, 0, -21.0) framing the Campus Axis cleanly
	# (clear of Waygate at (0,-14) and Grapple Spire at (0,-28))
	var arch_y := _sample_ground_y(world, 0.0, -21.0)
	var north_arch := StaticBody3D.new()
	north_arch.name = "DawnspireCampusNorthArch"
	north_arch.position = Vector3(0.0, arch_y, -21.0)
	for sx in [-3.4, 3.4]:
		_add_box(north_arch, Vector3(1.15, 0.55, 1.35), Vector3(sx, 0.275, 0.0), stone_mat)
		_add_cyl(north_arch, 0.44, 0.50, 5.4, Vector3(sx, 3.25, 0.0), marble_mat)
		_add_box(north_arch, Vector3(1.22, 0.42, 1.35), Vector3(sx, 6.1, 0.0), stone_mat)
		_add_col_box(north_arch, Vector3(1.15, 6.4, 1.35), Vector3(sx, 3.2, 0.0))
		# Academy House Pennant hanging cleanly on outer pillar edge
		_add_box(north_arch, Vector3(0.75, 2.2, 0.08), Vector3(sx, 4.1, 0.72), banner_crimson if sx < 0.0 else banner_azure)
		_add_box(north_arch, Vector3(0.86, 0.12, 0.12), Vector3(sx, 5.25, 0.72), brass_mat)
		# Floating golden lantern finial
		_add_cyl(north_arch, 0.18, 0.24, 0.38, Vector3(sx, 6.65, 0.0), flame_mat, 8)
	var span_l := _add_box(north_arch, Vector3(3.6, 0.58, 1.1), Vector3(-1.55, 6.95, 0.0), stone_mat, Vector3(0.0, 0.0, 22.0))
	var span_r := _add_box(north_arch, Vector3(3.6, 0.58, 1.1), Vector3(1.55, 6.95, 0.0), stone_mat, Vector3(0.0, 0.0, -22.0))
	span_l.name = "ArchVoussoirL"
	span_r.name = "ArchVoussoirR"
	_add_torus(north_arch, 0.48, 0.64, Vector3(0.0, 7.65, 0.0), brass_mat, Vector3(90.0, 0.0, 0.0))
	_add_col_box(north_arch, Vector3(8.0, 0.85, 1.15), Vector3(0.0, 6.95, 0.0))
	_add_interior_light(north_arch, Vector3(0.0, 6.1, 0.0), Color(1.0, 0.86, 0.54), 1.4, 18.0)
	var arch_lbl: Label3D = BillboardLabelHelper.create_label("DAWNSPIRE ARCANE ACADEMY", Vector3(0.0, 8.9, 0.0), "landmark", Color(1.0, 0.90, 0.58))
	north_arch.add_child(arch_lbl)
	courtyard.add_child(north_arch)

	# Stylized Curved Colonnade Segments framing the Grand Courtyard (leaving all 4 cardinal roads 100% open!)
	var colonnade_angles := [-135.0, -45.0, 45.0, 135.0]
	for deg in colonnade_angles:
		var rad := deg_to_rad(deg)
		var cx := sin(rad) * 18.8
		var cz := cos(rad) * 18.8
		var cy := _sample_ground_y(world, cx, cz)
		var col_node := StaticBody3D.new()
		col_node.name = "CourtyardColonnade_%d" % int(deg)
		col_node.position = Vector3(cx, cy, cz)
		col_node.rotation.y = rad
		for px in [-2.6, 0.0, 2.6]:
			_add_box(col_node, Vector3(0.68, 0.32, 0.68), Vector3(px, 0.16, 0.0), stone_mat)
			_add_cyl(col_node, 0.24, 0.28, 3.8, Vector3(px, 2.22, 0.0), marble_mat, 10)
			_add_col_box(col_node, Vector3(0.62, 4.1, 0.62), Vector3(px, 2.05, 0.0))
		_add_box(col_node, Vector3(6.4, 0.42, 0.95), Vector3(0.0, 4.35, 0.0), stone_mat)
		_add_box(col_node, Vector3(6.6, 0.24, 1.25), Vector3(0.0, 4.68, 0.0), slate_mat)
		_add_box(col_node, Vector3(0.62, 1.65, 0.06), Vector3(0.0, 3.15, -0.46), banner_crimson if deg < 0.0 else banner_azure)
		courtyard.add_child(col_node)

	# Grand Paved Avenue Connecting Plaza -> Great Hall / Library / South Gatehouse
	var avenue_segments := [
		[Vector3(0.0, 0.0, -29.0), Vector3(7.5, 0.18, 16.0), 0.0],
		[Vector3(0.0, 0.0, 31.0), Vector3(7.5, 0.18, 20.0), 0.0],
		[Vector3(-24.0, 0.0, 6.0), Vector3(14.0, 0.18, 5.5), 0.0],
		[Vector3(24.0, 0.0, 6.0), Vector3(14.0, 0.18, 5.5), 0.0],
	]
	var cobble_mat := _get_pbr_stone("cobblestone", 8.0, "stone", Color(0.74, 0.72, 0.70))
	for idx in range(avenue_segments.size()):
		var seg: Array = avenue_segments[idx]
		var sp: Vector3 = seg[0] as Vector3
		var sz: Vector3 = seg[1] as Vector3
		var sy := _sample_ground_y(world, sp.x, sp.z)
		_add_box(courtyard, Vector3(sz.x, 0.42, sz.z), Vector3(sp.x, sy - 0.19, sp.z), cobble_mat)


# ---------------------------------------------------------------------------
# Generic Hollow, Walk-Through Architectural Building Shell Generator
# ---------------------------------------------------------------------------

static func _add_gable_triangle_wall(
	parent: Node3D,
	gable_name: String,
	width: float,
	wall_h: float,
	roof_rise: float,
	half_span: float,
	z_pos: float,
	thickness: float,
	wall_mat: Material,
	trim_mat: Material,
	accent_mat: Material
) -> MeshInstance3D:
	var half_w: float = width * 0.5
	var y_bot: float = wall_h - 0.08
	var y_eave: float = wall_h + roof_rise * (1.0 - half_w / maxf(half_span, half_w + 0.01)) + 0.02
	var y_peak: float = wall_h + roof_rise + 0.04
	var z_front: float = z_pos + thickness * 0.5
	var z_back: float = z_pos - thickness * 0.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 5-point gable silhouette matching exact pitched roof slope from wall-to-wall (zero sky-holes!)
	var p_bl := Vector2(-half_w, y_bot)
	var p_br := Vector2(half_w, y_bot)
	var p_er := Vector2(half_w, y_eave)
	var p_pk := Vector2(0.0, y_peak)
	var p_el := Vector2(-half_w, y_eave)

	var add_face_tri := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		st.set_normal(n)
		st.set_uv(Vector2(a.x * 0.25, a.y * 0.25))
		st.add_vertex(a)
		st.set_normal(n)
		st.set_uv(Vector2(b.x * 0.25, b.y * 0.25))
		st.add_vertex(b)
		st.set_normal(n)
		st.set_uv(Vector2(c.x * 0.25, c.y * 0.25))
		st.add_vertex(c)

	# +Z face (front normal = +Z, CCW from +Z)
	var f_bl := Vector3(p_bl.x, p_bl.y, z_front)
	var f_br := Vector3(p_br.x, p_br.y, z_front)
	var f_er := Vector3(p_er.x, p_er.y, z_front)
	var f_pk := Vector3(p_pk.x, p_pk.y, z_front)
	var f_el := Vector3(p_el.x, p_el.y, z_front)
	add_face_tri.call(f_bl, f_er, f_br, Vector3(0.0, 0.0, 1.0))
	add_face_tri.call(f_bl, f_el, f_er, Vector3(0.0, 0.0, 1.0))
	add_face_tri.call(f_el, f_pk, f_er, Vector3(0.0, 0.0, 1.0))

	# -Z face (back normal = -Z, CCW from -Z)
	var b_bl := Vector3(p_bl.x, p_bl.y, z_back)
	var b_br := Vector3(p_br.x, p_br.y, z_back)
	var b_er := Vector3(p_er.x, p_er.y, z_back)
	var b_pk := Vector3(p_pk.x, p_pk.y, z_back)
	var b_el := Vector3(p_el.x, p_el.y, z_back)
	add_face_tri.call(b_bl, b_br, b_er, Vector3(0.0, 0.0, -1.0))
	add_face_tri.call(b_bl, b_er, b_el, Vector3(0.0, 0.0, -1.0))
	add_face_tri.call(b_el, b_er, b_pk, Vector3(0.0, 0.0, -1.0))

	# Left sloped roof-contact cap & Right sloped roof-contact cap
	var n_left := Vector3(-(y_peak - y_eave), half_w, 0.0).normalized()
	add_face_tri.call(f_el, b_el, b_pk, n_left)
	add_face_tri.call(f_el, b_pk, f_pk, n_left)
	var n_right := Vector3(y_peak - y_eave, half_w, 0.0).normalized()
	add_face_tri.call(f_pk, b_pk, b_er, n_right)
	add_face_tri.call(f_pk, b_er, f_er, n_right)

	var arr_mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = gable_name
	mi.mesh = arr_mesh
	mi.material_override = wall_mat
	parent.add_child(mi)

	# Decorative stone/timber gable verge-board trim & central keystone oculus
	var verge_dx: float = half_w + 0.12
	var verge_dy: float = y_peak - y_eave
	var verge_len: float = sqrt(verge_dx * verge_dx + verge_dy * verge_dy)
	var verge_deg: float = rad_to_deg(atan2(verge_dy, verge_dx))
	var verge_y: float = (y_eave + y_peak) * 0.5 + 0.04
	_add_box(parent, Vector3(verge_len, 0.24, thickness + 0.22), Vector3(-half_w * 0.5, verge_y, z_pos), trim_mat, Vector3(0.0, 0.0, verge_deg))
	_add_box(parent, Vector3(verge_len, 0.24, thickness + 0.22), Vector3(half_w * 0.5, verge_y, z_pos), trim_mat, Vector3(0.0, 0.0, -verge_deg))
	if roof_rise >= 2.0:
		var oc_y: float = wall_h + roof_rise * 0.44
		_add_torus(parent, 0.34, 0.46, Vector3(0.0, oc_y, z_pos), accent_mat, Vector3(90.0, 0.0, 0.0))
	return mi


static func _add_framed_mullion_window(
	parent: Node3D,
	wx: float,
	wy: float,
	wz: float,
	wall_t: float,
	win_h: float,
	win_w: float,
	glass_mat: Material,
	trim_mat: Material
) -> void:
	var mullion_mat := _get_mat("window_iron_mullion", Color(0.15, 0.14, 0.17), 0.58, 0.36)
	# Recessed warm-tinted leaded glass pane (never protruding glaring neon block)
	_add_box(parent, Vector3(wall_t + 0.07, win_h - 0.16, win_w - 0.18), Vector3(wx, wy, wz), glass_mat)
	# Carved stone sill, lintel header & recessed left/right jamb moldings
	_add_box(parent, Vector3(wall_t + 0.30, 0.18, win_w + 0.32), Vector3(wx, wy - win_h * 0.5 - 0.04, wz), trim_mat)
	_add_box(parent, Vector3(wall_t + 0.28, 0.18, win_w + 0.26), Vector3(wx, wy + win_h * 0.5 + 0.04, wz), trim_mat)
	_add_box(parent, Vector3(wall_t + 0.24, win_h + 0.08, 0.16), Vector3(wx, wy, wz - win_w * 0.5 - 0.02), trim_mat)
	_add_box(parent, Vector3(wall_t + 0.24, win_h + 0.08, 0.16), Vector3(wx, wy, wz + win_w * 0.5 + 0.02), trim_mat)
	# Dark vertical center mullion + 2 horizontal transom muntin bars (6-pane leaded lattice)
	_add_box(parent, Vector3(wall_t + 0.15, win_h - 0.10, 0.075), Vector3(wx, wy, wz), mullion_mat)
	_add_box(parent, Vector3(wall_t + 0.15, 0.075, win_w - 0.12), Vector3(wx, wy - win_h * 0.18, wz), mullion_mat)
	_add_box(parent, Vector3(wall_t + 0.15, 0.075, win_w - 0.12), Vector3(wx, wy + win_h * 0.18, wz), mullion_mat)


static func _add_gothic_rose_window(
	parent: Node3D,
	pos: Vector3,
	radius: float,
	frame_mat: Material,
	glass_mat: Material
) -> Node3D:
	var rose := Node3D.new()
	rose.name = "GothicRoseWindow"
	rose.position = pos
	parent.add_child(rose)
	var tracery_mat := _get_mat("rose_stone_tracery", Color(0.18, 0.19, 0.24), 0.62, 0.25)
	# Outer stone/filigree frame ring & recessed stained-glass jewel disc
	_add_torus(rose, radius - 0.06, radius + 0.12, Vector3.ZERO, frame_mat, Vector3(90.0, 0.0, 0.0))
	_add_cyl(rose, radius - 0.04, radius - 0.04, 0.08, Vector3(0.0, 0.0, -0.02), glass_mat, 20, Vector3(90.0, 0.0, 0.0))
	# Inner concentric tracery ring + central boss
	_add_torus(rose, radius * 0.42, radius * 0.50, Vector3(0.0, 0.0, 0.02), tracery_mat, Vector3(90.0, 0.0, 0.0))
	_add_cyl(rose, radius * 0.14, radius * 0.14, 0.14, Vector3(0.0, 0.0, 0.02), frame_mat, 10, Vector3(90.0, 0.0, 0.0))
	# 8-spoke radial stone cross & diagonal mullions dividing the rose into jewel petals
	for deg in [0.0, 45.0, 90.0, 135.0]:
		_add_box(rose, Vector3(radius * 1.92, 0.085, 0.14), Vector3(0.0, 0.0, 0.03), tracery_mat, Vector3(0.0, 0.0, deg))
	return rose


static func _add_corner_stone_quoins(
	parent: Node3D,
	width: float,
	depth: float,
	wall_h: float,
	quoin_mat: Material
) -> void:
	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	var course_h: float = 0.44
	var step_y: float = 0.50
	var courses: int = maxi(4, int(floor((wall_h - 0.52) / step_y)))
	var quoin_idx: int = 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for ci in range(courses):
				var y_pos: float = 0.48 + float(ci) * step_y
				if y_pos + course_h * 0.5 > wall_h - 0.16:
					break
				var long_x: bool = (ci % 2 == 0)
				var bx: float = 0.68 if long_x else 0.40
				var bz: float = 0.40 if long_x else 0.68
				var px: float = sx * (half_w - bx * 0.5 + 0.11)
				var pz: float = sz * (half_d - bz * 0.5 + 0.11)
				var qm := _add_box(parent, Vector3(bx, course_h, bz), Vector3(px, y_pos, pz), quoin_mat)
				qm.name = "CornerQuoin_%d" % quoin_idx
				quoin_idx += 1


static func _add_sloped_exterior_buttress(
	parent: Node3D,
	buttress_name: String,
	side: float,
	wall_x: float,
	z_pos: float,
	wall_h: float,
	wall_t: float,
	stone_mat: Material,
	cap_mat: Material
) -> Node3D:
	var b := Node3D.new()
	b.name = buttress_name
	b.position = Vector3(wall_x + side * (wall_t * 0.5), 0.0, z_pos)
	parent.add_child(b)

	var lower_h: float = wall_h * 0.48
	var upper_h: float = maxf(1.2, wall_h * 0.40)
	# Heavy stepped lower pier anchored cleanly into plinth
	_add_box(b, Vector3(0.56, lower_h, 0.54), Vector3(side * 0.28, lower_h * 0.5, 0.0), stone_mat)
	# Sloped lower weathercap shedding rainwater outward
	_add_box(b, Vector3(0.62, 0.16, 0.60), Vector3(side * 0.30, lower_h + 0.08, 0.0), cap_mat, Vector3(0.0, 0.0, -side * 26.0))
	# Narrower upper buttress shaft rising toward the eave cornice
	_add_box(b, Vector3(0.36, upper_h, 0.42), Vector3(side * 0.18, lower_h + upper_h * 0.5, 0.0), stone_mat)
	# Upper sloped stone coping cap
	_add_box(b, Vector3(0.44, 0.14, 0.48), Vector3(side * 0.20, lower_h + upper_h + 0.06, 0.0), cap_mat, Vector3(0.0, 0.0, -side * 28.0))
	return b


static func _add_eave_corbel_brackets(
	parent: Node3D,
	width: float,
	depth: float,
	wall_h: float,
	wall_t: float,
	corbel_mat: Material
) -> void:
	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	var count: int = maxi(4, int(floor(depth / 2.2)))
	var c_idx: int = 0
	for side in [-1.0, 1.0]:
		var wall_outer_x: float = side * half_w
		for ci in range(count):
			var tz: float = lerpf(-half_d + 1.0, half_d - 1.0, float(ci) / maxf(1.0, float(count - 1)))
			var corbel := Node3D.new()
			corbel.name = "EaveCorbel_%d" % c_idx
			corbel.position = Vector3(wall_outer_x, wall_h - 0.18, tz)
			parent.add_child(corbel)
			# Upper stepped corbel ledge & angled timber/stone knee brace supporting overhang
			_add_box(corbel, Vector3(0.56, 0.16, 0.22), Vector3(side * 0.26, 0.06, 0.0), corbel_mat)
			_add_box(corbel, Vector3(0.46, 0.14, 0.18), Vector3(side * 0.16, -0.22, 0.0), corbel_mat, Vector3(0.0, 0.0, side * 42.0))
			c_idx += 1


static func _add_roof_ridge_crest_and_chimney(
	parent: Node3D,
	width: float,
	depth: float,
	wall_h: float,
	roof_rise: float,
	open_sides: bool,
	stone_mat: Material,
	trim_mat: Material,
	accent_mat: Material
) -> void:
	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	var ridge_y: float = wall_h + roof_rise + 0.34
	var crest_count: int = maxi(5, int(floor((depth + 0.8) / 1.55)))
	for ci in range(crest_count):
		var cz: float = lerpf(-half_d - 0.4, half_d + 0.4, float(ci) / maxf(1.0, float(crest_count - 1)))
		var is_finial: bool = (ci == 0 or ci == crest_count - 1 or ci % 2 == 0)
		var tile := _add_box(
			parent,
			Vector3(0.24, 0.34 if is_finial else 0.20, 0.44),
			Vector3(0.0, ridge_y + (0.06 if is_finial else 0.0), cz),
			accent_mat if is_finial else trim_mat
		)
		tile.name = "RoofRidgeCrest_%d" % ci

	if not open_sides:
		var chimney := Node3D.new()
		chimney.name = "ChimneyStack"
		var ch_x: float = -half_w * 0.54
		var ch_z: float = -half_d * 0.42
		var roof_slope_y: float = wall_h + roof_rise * 0.46
		var ch_h: float = roof_rise * 0.62 + 1.65
		chimney.position = Vector3(ch_x, roof_slope_y, ch_z)
		parent.add_child(chimney)

		var flue_dark := _get_mat("chimney_flue_soot", Color(0.14, 0.13, 0.14), 0.92)
		var ember_hint := _get_mat("chimney_warm_glow", Color(0.95, 0.52, 0.20), 0.55, 0.0, Color(0.95, 0.46, 0.14), 0.55)
		_add_box(chimney, Vector3(1.18, ch_h, 1.18), Vector3(0.0, ch_h * 0.5, 0.0), stone_mat)
		_add_box(chimney, Vector3(1.38, 0.22, 1.38), Vector3(0.0, ch_h - 0.12, 0.0), trim_mat)
		_add_box(chimney, Vector3(1.48, 0.20, 1.48), Vector3(0.0, ch_h + 0.08, 0.0), trim_mat)
		_add_cyl(chimney, 0.24, 0.28, 0.38, Vector3(-0.22, ch_h + 0.34, 0.0), flue_dark, 8)
		_add_cyl(chimney, 0.24, 0.28, 0.38, Vector3(0.22, ch_h + 0.34, 0.0), flue_dark, 8)
		_add_box(chimney, Vector3(0.64, 0.08, 0.64), Vector3(0.0, ch_h + 0.19, 0.0), ember_hint)


static func _add_grounded_base_plinth(
	parent: Node3D,
	width: float,
	depth: float,
	wall_t: float,
	door_w: float,
	open_rear: bool,
	open_sides: bool
) -> Node3D:
	var plinth := Node3D.new()
	plinth.name = "GroundedBasePlinth"
	parent.add_child(plinth)
	var basalt_mat := _get_mat("grounded_base_plinth_basalt", Color(0.21, 0.20, 0.22), 0.88, 0.04)
	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	var side_w: float = maxf(0.7, (width - door_w) * 0.5)
	var half_door: float = door_w * 0.5
	var pl_h: float = 0.48
	var pl_y: float = 0.18

	# Left & Right exterior contact-shadow base skirt
	if not open_sides:
		for sx in [-1.0, 1.0]:
			_add_box(plinth, Vector3(wall_t + 0.36, pl_h, depth + 0.36), Vector3(sx * (half_w - wall_t * 0.5), pl_y, 0.0), basalt_mat)
	# Front left/right wall base piers (leaving doorway 100% open!)
	for sx in [-1.0, 1.0]:
		var cx: float = sx * (half_door + side_w * 0.5)
		_add_box(plinth, Vector3(side_w + 0.18, pl_h, wall_t + 0.36), Vector3(cx, pl_y, half_d - wall_t * 0.5), basalt_mat)
		if open_rear:
			_add_box(plinth, Vector3(side_w + 0.18, pl_h, wall_t + 0.36), Vector3(cx, pl_y, -half_d + wall_t * 0.5), basalt_mat)
	if not open_rear:
		_add_box(plinth, Vector3(width + 0.36, pl_h, wall_t + 0.36), Vector3(0.0, pl_y, -half_d + wall_t * 0.5), basalt_mat)
	return plinth


static func _add_interior_storytelling_props(
	parent: Node3D,
	width: float,
	depth: float,
	wall_h: float,
	wall_t: float,
	door_w: float,
	open_sides: bool,
	category: String,
	accent_mat: Material
) -> void:
	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	var crimson := _get_mat("tapestry_crimson", Color(0.58, 0.15, 0.19), 0.86)
	var navy := _get_mat("tapestry_navy", Color(0.16, 0.25, 0.48), 0.86)
	var gold_trim := _get_mat("tapestry_gold_trim", Color(0.86, 0.68, 0.28), 0.42, 0.65)

	# 1. Warm woven ceremonial runner rug along central interior aisle (purely visual, flush at y = 0.022)
	var rug := Node3D.new()
	rug.name = "InteriorRunnerRug"
	parent.add_child(rug)
	var rug_w: float = clampf(door_w - 0.75, 2.0, 3.1)
	var rug_d: float = maxf(4.0, depth - 2.6)
	var rug_body_mat: Material = navy if (category == "academy") else crimson
	_add_box(rug, Vector3(rug_w, 0.016, rug_d), Vector3(0.0, 0.022, 0.0), rug_body_mat)
	for edge_x in [-rug_w * 0.45, rug_w * 0.45]:
		_add_box(rug, Vector3(0.12, 0.019, rug_d - 0.18), Vector3(edge_x, 0.024, 0.0), gold_trim)
	for end_z in [-rug_d * 0.48, rug_d * 0.48]:
		_add_box(rug, Vector3(rug_w - 0.06, 0.019, 0.16), Vector3(0.0, 0.024, end_z), gold_trim)

	# 2. Woven crimson & navy wall banners/tapestries hanging between interior windows
	if not open_sides:
		var win_count: int = maxi(2, int(floor(depth / 4.2)))
		var bay_span: float = (depth - 4.8) / maxf(1.0, float(win_count - 1))
		var b_idx: int = 0
		for side in [-1.0, 1.0]:
			var inner_x: float = side * (half_w - wall_t - 0.08)
			for wi in range(win_count - 1):
				var wz: float = lerpf(-half_d + 2.4, half_d - 2.4, float(wi) / maxf(1.0, float(win_count - 1))) + bay_span * 0.5
				var banner := Node3D.new()
				banner.name = "InteriorBanner_%d" % b_idx
				banner.position = Vector3(inner_x, minf(wall_h - 1.75, 4.35), wz)
				parent.add_child(banner)
				var cloth_mat: Material = crimson if (b_idx % 2 == 0) else navy
				_add_box(banner, Vector3(0.06, 2.05, 0.82), Vector3(0.0, 0.0, 0.0), cloth_mat)
				_add_box(banner, Vector3(0.075, 1.85, 0.16), Vector3(-side * 0.01, 0.0, 0.0), gold_trim)
				_add_box(banner, Vector3(0.10, 0.10, 0.98), Vector3(0.0, 1.06, 0.0), accent_mat)
				_add_box(banner, Vector3(0.08, 0.10, 0.84), Vector3(0.0, -1.04, 0.0), gold_trim)
				b_idx += 1


static func _add_carved_bookshelf(
	parent: Node3D,
	shelf_name: String,
	pos: Vector3,
	yaw_deg: float = 0.0,
	add_collision: bool = true
) -> Node3D:
	var shelf := Node3D.new()
	shelf.name = shelf_name
	shelf.position = pos
	shelf.rotation_degrees.y = yaw_deg
	parent.add_child(shelf)

	var mahogany := _get_mat("mahogany_shelf", Color(0.30, 0.16, 0.11), 0.74)
	var trim_wood := _get_mat("carved_mahogany_trim", Color(0.40, 0.23, 0.14), 0.68)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var book_mats: Array[Material] = [
		_get_mat("book_crimson", Color(0.62, 0.16, 0.18), 0.80),
		_get_mat("book_navy", Color(0.18, 0.26, 0.52), 0.80),
		_get_mat("book_emerald", Color(0.18, 0.46, 0.30), 0.80),
		_get_mat("book_ochre", Color(0.72, 0.54, 0.22), 0.80),
	]

	# Main carved mahogany cabinet + base kickplate + upper crown cornice
	_add_box(shelf, Vector3(0.82, 4.4, 2.7), Vector3(0.0, 2.2, 0.0), mahogany)
	_add_box(shelf, Vector3(0.94, 0.24, 2.86), Vector3(0.0, 4.44, 0.0), trim_wood)
	_add_box(shelf, Vector3(0.90, 0.22, 2.80), Vector3(0.0, 0.11, 0.0), trim_wood)
	for sz in [-1.28, 1.28]:
		_add_box(shelf, Vector3(0.88, 4.2, 0.16), Vector3(0.0, 2.2, sz), trim_wood)
	# 4 shelves of multi-colored leather-bound tomes facing local +X
	for si in range(4):
		var sy: float = 0.74 + float(si) * 0.96
		_add_box(shelf, Vector3(0.86, 0.08, 2.52), Vector3(0.04, sy - 0.30, 0.0), trim_wood)
		for seg in range(3):
			var bz: float = -0.80 + float(seg) * 0.80
			_add_box(shelf, Vector3(0.28, 0.48 + float((si + seg) % 2) * 0.08, 0.72), Vector3(0.34, sy, bz), book_mats[(si + seg) % book_mats.size()])
		_add_box(shelf, Vector3(0.16, 0.34, 0.06), Vector3(0.38, sy - 0.06, 1.18), brass)
	if add_collision and parent is StaticBody3D:
		var local_rot := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var col_sz: Vector3 = Vector3(0.86, 4.5, 2.76)
		var rotated_sz := Vector3(
			absf(local_rot.x.x) * col_sz.x + absf(local_rot.z.x) * col_sz.z,
			col_sz.y,
			absf(local_rot.x.z) * col_sz.x + absf(local_rot.z.z) * col_sz.z
		)
		_add_col_box(parent, rotated_sz, pos + Vector3(0.0, 2.25, 0.0))
	return shelf


static func _create_walkthrough_building(world: Node, parent: Node3D, spec: Dictionary) -> Dictionary:
	var bid: String = String(spec["id"])
	var bname: String = String(spec["name"])
	var category: String = String(spec.get("category", "academy"))
	var volume: int = int(spec.get("volume", 1))
	var raw_xz: Vector2 = spec["xz"] as Vector2
	var yaw_rad: float = float(spec.get("yaw_rad", 0.0))
	var width: float = maxf(8.0, float(spec.get("width", 12.0)))
	var depth: float = maxf(8.0, float(spec.get("depth", 14.0)))
	var wall_h: float = maxf(5.4, float(spec.get("wall_h", 6.4)))
	var door_w: float = maxf(3.2, float(spec.get("door_w", 3.6)))
	var door_h: float = maxf(4.0, float(spec.get("door_h", 4.6)))
	var open_rear: bool = bool(spec.get("open_rear", false))
	var open_sides: bool = bool(spec.get("open_sides", false))
	var wall_t: float = 0.65

	var half_w: float = width * 0.5
	var half_d: float = depth * 0.5
	# Guarantee 100% dry-land placement (center.y >= 1.50m) so ZERO buildings ever sit in the ocean!
	var xz: Vector2 = _find_dry_land_pos(world, raw_xz.x, raw_xz.y, 1.1, half_w, half_d)
	var base_y: float = _compute_footprint_base_y(world, xz, half_w, half_d, yaw_rad, 1.50)

	var body := StaticBody3D.new()
	body.name = "WalkthroughBuilding_%s" % bid
	body.position = Vector3(xz.x, base_y, xz.y)
	body.rotation.y = yaw_rad
	body.set_meta("building_id", bid)
	body.set_meta("building_name", bname)
	body.set_meta("walkthrough_building", true)
	parent.add_child(body)

	var wall_mat: Material = spec.get("wall_mat", _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.70, 0.66, 0.59))) as Material
	var trim_mat: Material = spec.get("trim_mat", _get_mat("trim_marble", Color(0.84, 0.81, 0.76), 0.52)) as Material
	var floor_mat: Material = spec.get("floor_mat", _get_pbr_stone("cobblestone", 6.0, "stone", Color(0.68, 0.66, 0.64))) as Material
	var floor_alt_mat: Material = spec.get("floor_alt_mat", _get_mat("floor_slate_tile", Color(0.30, 0.32, 0.37), 0.66)) as Material
	var roof_mat: Material = spec.get("roof_mat", _get_mat("roof_slate", Color(0.22, 0.26, 0.34), 0.74)) as Material
	var accent_mat: Material = spec.get("accent_mat", _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)) as Material
	var glass_mat: Material = spec.get("glass_mat", _get_mat("glass_leaded_warm", Color(0.46, 0.52, 0.58), 0.14, 0.18, Color(0.95, 0.80, 0.52), 0.22, 0.86)) as Material
	var light_col: Color = spec.get("light_color", Color(1.0, 0.86, 0.56)) as Color
	var label_col: Color = spec.get("label_color", Color(1.0, 0.92, 0.66)) as Color

	# 1. Deep Grounded Stone Foundation Plinth (extending -6.2m into terrain) + Flat Walkable Interior Floor Slab (top at local y = 0.0!)
	_add_box(body, Vector3(width + 1.2, 6.2, depth + 1.2), Vector3(0.0, -3.12, 0.0), wall_mat)
	_add_box(body, Vector3(width + 1.45, 0.28, depth + 1.45), Vector3(0.0, -0.26, 0.0), trim_mat)
	_add_box(body, Vector3(width + 0.3, 0.22, depth + 0.3), Vector3(0.0, -0.11, 0.0), floor_mat)
	_add_col_box(body, Vector3(width + 0.6, 0.50, depth + 0.6), Vector3(0.0, -0.25, 0.0))
	_add_grounded_base_plinth(body, width, depth, wall_t, door_w, open_rear, open_sides)

	# Checkered Central Walkway Runner Tiles (purely visual, flush at y = +0.012)
	var runner_steps: int = maxi(4, int(floor(depth / 2.2)))
	var tile_d: float = (depth - 1.4) / float(runner_steps)
	for ri in range(runner_steps):
		var tz: float = -half_d + 0.7 + (float(ri) + 0.5) * tile_d
		_add_box(body, Vector3(minf(door_w - 0.3, 3.6), 0.024, tile_d * 0.88), Vector3(0.0, 0.012, tz), floor_alt_mat if (ri % 2 == 0) else trim_mat)

	# 2. Smooth Walkable Entrance Apron & Steps (Front +Z, and Rear -Z if walk-through)
	_add_entrance_steps(body, half_d, 1.0, door_w + 1.4, wall_mat, trim_mat)
	if open_rear:
		_add_entrance_steps(body, -half_d, -1.0, door_w + 1.4, wall_mat, trim_mat)

	# 3. Front Wall (+Z) with TRUE Open Doorway (width = door_w, height = door_h)
	_add_wall_with_open_archway(body, half_d - wall_t * 0.5, width, wall_h, wall_t, door_w, door_h, wall_mat, trim_mat, accent_mat, 1.0)

	# 4. Rear Wall (-Z): either open walk-through exit OR solid wall with decorative Gothic rose window
	if open_rear:
		_add_wall_with_open_archway(body, -half_d + wall_t * 0.5, width, wall_h, wall_t, door_w, door_h, wall_mat, trim_mat, accent_mat, -1.0)
	else:
		_add_box(body, Vector3(width, wall_h, wall_t), Vector3(0.0, wall_h * 0.5, -half_d + wall_t * 0.5), wall_mat)
		_add_col_box(body, Vector3(width, wall_h, wall_t), Vector3(0.0, wall_h * 0.5, -half_d + wall_t * 0.5))
		_add_gothic_rose_window(body, Vector3(0.0, minf(wall_h - 1.5, 4.7), -half_d + wall_t + 0.04), 0.96, accent_mat, glass_mat)

	# 5. Left & Right Side Walls (either open colonnade piers OR solid stone walls with framed mullion windows, sloped buttresses & cornice trim)
	var buttress_idx: int = 0
	for side in [-1.0, 1.0]:
		var wx: float = side * (half_w - wall_t * 0.5)
		if open_sides:
			var bay_count: int = maxi(3, int(round(depth / 3.6)))
			for bi in range(bay_count + 1):
				var bz: float = lerpf(-half_d + 0.8, half_d - 0.8, float(bi) / float(bay_count))
				_add_box(body, Vector3(0.85, 0.42, 0.85), Vector3(wx, 0.21, bz), wall_mat)
				_add_cyl(body, 0.30, 0.34, wall_h - 0.8, Vector3(wx, (wall_h - 0.8) * 0.5 + 0.42, bz), trim_mat, 10)
				_add_col_box(body, Vector3(0.75, wall_h, 0.75), Vector3(wx, wall_h * 0.5, bz))
			_add_box(body, Vector3(wall_t + 0.25, 0.65, depth), Vector3(wx, wall_h - 0.32, 0.0), wall_mat)
			_add_col_box(body, Vector3(wall_t + 0.25, 0.65, depth), Vector3(wx, wall_h - 0.32, 0.0))
			_add_sloped_exterior_buttress(body, "Buttress_%d" % buttress_idx, side, wx, 0.0, wall_h, wall_t, wall_mat, trim_mat)
			buttress_idx += 1
		else:
			_add_box(body, Vector3(wall_t, wall_h, depth - wall_t * 2.0), Vector3(wx, wall_h * 0.5, 0.0), wall_mat)
			_add_col_box(body, Vector3(wall_t, wall_h, depth - wall_t * 2.0), Vector3(wx, wall_h * 0.5, 0.0))
			# Subtle horizontal limestone eave cornice
			_add_box(body, Vector3(wall_t + 0.24, 0.22, depth + 0.24), Vector3(wx, wall_h - 0.14, 0.0), trim_mat)
			# Sloped exterior stone wall buttresses + recessed stone-framed 6-pane mullion windows
			var win_count: int = maxi(2, int(floor(depth / 4.2)))
			var bay_span: float = (depth - 4.8) / maxf(1.0, float(win_count - 1))
			for wi in range(win_count):
				var wz: float = lerpf(-half_d + 2.4, half_d - 2.4, float(wi) / maxf(1.0, float(win_count - 1)))
				_add_framed_mullion_window(body, wx, wall_h * 0.52, wz, wall_t, 2.55, 1.35, glass_mat, trim_mat)
				if wi < win_count - 1:
					_add_sloped_exterior_buttress(body, "Buttress_%d" % buttress_idx, side, wx, wz + bay_span * 0.5, wall_h, wall_t, wall_mat, trim_mat)
					buttress_idx += 1

	# Alternating dressed limestone corner quoins + corbelled roof-eave brackets on every building!
	_add_corner_stone_quoins(body, width, depth, wall_h, trim_mat)
	_add_eave_corbel_brackets(body, width, depth, wall_h, wall_t, trim_mat)

	# 6. High Vaulted Pitched Roof & Ceiling Ribs (strictly >= wall_h so camera never clips!)
	var roof_rise: float = float(spec.get("roof_rise", 2.8))
	var half_span: float = half_w + 0.9
	var slope_len: float = sqrt(half_span * half_span + roof_rise * roof_rise)
	var slope_deg: float = rad_to_deg(atan2(roof_rise, half_span))
	var roof_mid_y: float = wall_h + roof_rise * 0.5
	_add_box(body, Vector3(slope_len, 0.34, depth + 1.4), Vector3(-half_span * 0.5, roof_mid_y, 0.0), roof_mat, Vector3(0.0, 0.0, slope_deg))
	_add_box(body, Vector3(slope_len, 0.34, depth + 1.4), Vector3(half_span * 0.5, roof_mid_y, 0.0), roof_mat, Vector3(0.0, 0.0, -slope_deg))
	_add_box(body, Vector3(0.45, 0.45, depth + 1.7), Vector3(0.0, wall_h + roof_rise + 0.08, 0.0), accent_mat)
	_add_roof_ridge_crest_and_chimney(body, width, depth, wall_h, roof_rise, open_sides, wall_mat, trim_mat, accent_mat)
	# Overhead roof collision well above player & camera
	_add_col_box(body, Vector3(width + 0.6, 0.45, depth + 0.6), Vector3(0.0, wall_h + 0.45, 0.0))

	# Front & Rear Solid Triangular Gable Pediment Walls (weather-seals BOTH roof ends, 0 sky-holes!)
	for gz_sign in [-1.0, 1.0]:
		var g_name: String = "GablePedimentWall_Front" if gz_sign > 0.0 else "GablePedimentWall_Rear"
		_add_gable_triangle_wall(
			body, g_name, width, wall_h, roof_rise, half_span,
			gz_sign * (half_d - wall_t * 0.5), wall_t, wall_mat, trim_mat, accent_mat
		)
		_add_box(body, Vector3(width + 0.4, 0.32, 0.72), Vector3(0.0, wall_h + 0.06, gz_sign * (half_d + 0.08)), trim_mat)

	# 7. Interior Storytelling Props (Woven Runner Rug + Crimson/Navy Wall Tapestries) & Interior Lighting
	_add_interior_storytelling_props(body, width, depth, wall_h, wall_t, door_w, open_sides, category, accent_mat)
	_add_floating_chandelier(body, Vector3(0.0, wall_h - 1.15, 0.0), light_col, 1.75)
	if depth >= 15.0:
		_add_floating_chandelier(body, Vector3(0.0, wall_h - 1.15, -half_d * 0.48), light_col, 1.35)
		_add_floating_chandelier(body, Vector3(0.0, wall_h - 1.15, half_d * 0.42), light_col, 1.35)

	var lbl: Label3D = BillboardLabelHelper.create_label(
		bname.to_upper(),
		Vector3(0.0, wall_h + roof_rise + 1.4, half_d * 0.35),
		"landmark",
		label_col
	)
	body.add_child(lbl)

	# 8. Compute Exact World-Space Navigation & Verification Metadata
	var xf := Transform3D(Basis(Vector3.UP, yaw_rad), body.position)
	var center_w: Vector3 = xf * Vector3(0.0, 0.0, 0.0)
	var door_entry_w: Vector3 = xf * Vector3(0.0, 1.0, half_d + 2.2)
	var interior_w: Vector3 = xf * Vector3(0.0, 1.0, 0.0)
	var rear_exit_w: Vector3 = xf * Vector3(0.0, 1.0, -(half_d + 2.2)) if open_rear else Vector3.ZERO

	# Axis-aligned world bounds encompassing the interior volume
	var corners: Array[Vector3] = [
		xf * Vector3(-half_w, 0.0, -half_d),
		xf * Vector3(half_w, 0.0, -half_d),
		xf * Vector3(-half_w, wall_h + roof_rise, half_d),
		xf * Vector3(half_w, wall_h + roof_rise, half_d),
		xf * Vector3(-half_w, wall_h + roof_rise, -half_d),
		xf * Vector3(half_w, 0.0, half_d),
	]
	var bmin: Vector3 = corners[0]
	var bmax: Vector3 = corners[0]
	for c in corners:
		bmin = Vector3(minf(bmin.x, c.x), minf(bmin.y, c.y), minf(bmin.z, c.z))
		bmax = Vector3(maxf(bmax.x, c.x), maxf(bmax.y, c.y), maxf(bmax.z, c.z))
	var world_bounds := AABB(bmin, bmax - bmin)

	var record := {
		"id": bid,
		"name": bname,
		"category": category,
		"volume": volume,
		"center": center_w,
		"desired_xz": raw_xz,
		"door_entry_pos": door_entry_w,
		"interior_pos": interior_w,
		"rear_exit_pos": rear_exit_w,
		"walk_through_rear": open_rear,
		"door_width": door_w,
		"door_height": door_h,
		"width": width,
		"depth": depth,
		"wall_height": wall_h,
		"bounds": world_bounds,
		"yaw_rad": yaw_rad,
		"has_bed": bool(spec.get("has_bed", false)),
		"has_workstations": bool(spec.get("has_workstations", false)),
		"node": body,
		"transform": xf,
	}
	_accessible_buildings.append(record)
	return record


static func _add_wall_with_open_archway(
	body: StaticBody3D,
	z_pos: float,
	width: float,
	wall_h: float,
	wall_t: float,
	door_w: float,
	door_h: float,
	wall_mat: Material,
	trim_mat: Material,
	accent_mat: Material,
	out_sign: float
) -> void:
	var side_w: float = maxf(0.8, (width - door_w) * 0.5)
	var half_door: float = door_w * 0.5
	var brass_mat := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var iron_mat := _get_mat("sconce_wrought_iron", Color(0.20, 0.19, 0.22), 0.52, 0.68)
	var sconce_glow := _get_mat("sconce_amber_glass", Color(1.0, 0.86, 0.48), 0.18, 0.0, Color(1.0, 0.76, 0.34), 1.45)
	var face_tag: String = "Front" if out_sign > 0.0 else "Rear"

	# Left & Right solid wall piers — leaving x in [-half_door, +half_door] 100% OPEN!
	for sx in [-1.0, 1.0]:
		var cx: float = sx * (half_door + side_w * 0.5)
		_add_box(body, Vector3(side_w, wall_h, wall_t), Vector3(cx, wall_h * 0.5, z_pos), wall_mat)
		_add_col_box(body, Vector3(side_w, wall_h, wall_t), Vector3(cx, wall_h * 0.5, z_pos))
		# Decorative doorway jamb pilaster strictly outside the clear doorway opening
		var jamb_x: float = sx * (half_door + 0.26)
		_add_box(body, Vector3(0.46, door_h + 0.35, wall_t + 0.34), Vector3(jamb_x, (door_h + 0.35) * 0.5, z_pos), trim_mat)
		# Handcrafted warm brass wall-sconce lantern flanking each doorway jamb (zero blocking collision!)
		var sconce := Node3D.new()
		sconce.name = "WallSconce_%s_%s" % [face_tag, "L" if sx < 0.0 else "R"]
		sconce.position = Vector3(jamb_x, 2.95, z_pos + out_sign * (wall_t * 0.5 + 0.18))
		body.add_child(sconce)
		_add_box(sconce, Vector3(0.18, 0.46, 0.06), Vector3(0.0, 0.0, 0.0), brass_mat)
		_add_box(sconce, Vector3(0.06, 0.06, 0.28), Vector3(0.0, 0.06, out_sign * 0.14), iron_mat)
		_add_box(sconce, Vector3(0.05, 0.22, 0.05), Vector3(0.0, -0.05, out_sign * 0.09), iron_mat, Vector3(out_sign * 38.0, 0.0, 0.0))
		_add_cyl(sconce, 0.12, 0.09, 0.30, Vector3(0.0, 0.18, out_sign * 0.26), sconce_glow, 6)
		_add_cyl(sconce, 0.03, 0.16, 0.14, Vector3(0.0, 0.38, out_sign * 0.26), brass_mat, 6)
		_add_cyl(sconce, 0.12, 0.08, 0.06, Vector3(0.0, 0.02, out_sign * 0.26), brass_mat, 6)

	# Upper lintel wall strictly ABOVE door_h (>= 4.0m)
	var lintel_h: float = maxf(0.65, wall_h - door_h)
	_add_box(body, Vector3(door_w + 0.5, lintel_h, wall_t), Vector3(0.0, door_h + lintel_h * 0.5, z_pos), wall_mat)
	_add_col_box(body, Vector3(door_w + 0.5, lintel_h, wall_t), Vector3(0.0, door_h + lintel_h * 0.5, z_pos))

	# Gothic pointed arch cornice & brass keystone emblem above doorway
	var arch_arm: float = half_door * 1.05
	_add_box(body, Vector3(arch_arm, 0.34, wall_t + 0.32), Vector3(-half_door * 0.5, door_h + 0.36, z_pos), trim_mat, Vector3(0.0, 0.0, 18.0))
	_add_box(body, Vector3(arch_arm, 0.34, wall_t + 0.32), Vector3(half_door * 0.5, door_h + 0.36, z_pos), trim_mat, Vector3(0.0, 0.0, -18.0))
	_add_box(body, Vector3(0.48, 0.62, wall_t + 0.42), Vector3(0.0, door_h + 0.68, z_pos), accent_mat)


static func _add_entrance_steps(body: StaticBody3D, edge_z: float, out_sign: float, step_w: float, step_mat: Material, trim_mat: Material) -> void:
	# Broad gentle 3-step entrance ramp descending cleanly below local_y = 0.0 to meet terrain
	for si in range(3):
		var y_top: float = -0.10 - float(si) * 0.22
		var z_c: float = edge_z + out_sign * (0.45 + float(si) * 0.62)
		_add_box(body, Vector3(step_w + float(si) * 0.4, 0.24, 0.68), Vector3(0.0, y_top - 0.12, z_c), trim_mat if si == 0 else step_mat)
		_add_col_box(body, Vector3(step_w + float(si) * 0.4, 0.24, 0.68), Vector3(0.0, y_top - 0.12, z_c))


# ---------------------------------------------------------------------------
# Group A: Dawnlight Town & Dawnspire Arcane Academy Walk-Through Buildings
# ---------------------------------------------------------------------------

static func _build_academy_great_hall(world: Node, parent: Node3D) -> void:
	var xz := Vector2(-14.0, -39.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, -14.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "academy_great_hall",
		"name": "Dawnspire Academy Great Hall & Atrium",
		"category": "academy",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 15.0,
		"depth": 18.0,
		"wall_h": 7.6,
		"door_w": 4.2,
		"door_h": 5.0,
		"open_rear": true,
		"roof_rise": 3.4,
		"wall_mat": _get_pbr_stone("stone_wall", 4.5, "stone", Color(0.73, 0.68, 0.59)),
		"trim_mat": _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48),
		"roof_mat": _get_mat("academy_slate", Color(0.22, 0.28, 0.40), 0.70),
		"glass_mat": _get_mat("glass_gold_azure", Color(0.42, 0.49, 0.56), 0.14, 0.18, Color(0.96, 0.82, 0.54), 0.24, 0.86),
		"light_color": Color(1.0, 0.88, 0.58),
		"label_color": Color(1.0, 0.92, 0.62),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var wood := _get_mat("oak_wood", Color(0.38, 0.24, 0.15), 0.78)
	var marble := _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var crimson := _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84)
	var flame := _get_mat("arch_candle_flame", Color(1.0, 0.90, 0.56), 0.25, 0.0, Color(1.0, 0.82, 0.38), 1.35)

	# Twin soaring Gothic front spires flanking the grand entrance
	var spire_stone := _get_pbr_stone("stone_wall", 4.5, "stone", Color(0.73, 0.68, 0.59))
	for sx in [-6.8, 6.8]:
		_add_box(body, Vector3(2.4, 12.2, 2.4), Vector3(sx, 6.1, 8.2), spire_stone)
		_add_cyl(body, 0.08, 1.55, 4.2, Vector3(sx, 14.2, 8.2), _get_mat("academy_slate", Color(0.20, 0.25, 0.36), 0.70), 8)
		_add_cyl(body, 0.16, 0.16, 0.9, Vector3(sx, 16.5, 8.2), brass, 8)

	# Interior Fluted Marble Columns lining both sides of the atrium (outside central 4.2m walkway)
	for sx in [-4.8, 4.8]:
		for cz in [-5.2, 0.0, 5.2]:
			_add_cyl(body, 0.34, 0.40, 7.2, Vector3(sx, 3.6, cz), marble, 12)
			_add_box(body, Vector3(0.96, 0.32, 0.96), Vector3(sx, 0.16, cz), brass)
			_add_col_box(body, Vector3(0.75, 7.2, 0.75), Vector3(sx, 3.6, cz))

	# Tall Carved Academy Archive Bookshelves tucked flush against the front flanking piers (clear of doorway & columns!)
	_add_carved_bookshelf(body, "CarvedBookshelf_HallW", Vector3(-4.8, 0.0, 7.82), 90.0, true)
	_add_carved_bookshelf(body, "CarvedBookshelf_HallE", Vector3(4.8, 0.0, 7.82), 90.0, true)

	# Long Mahogany Lecture / Dining Tables + Benches flanking the central aisle (|x| = 4.2..6.2)
	for sx in [-5.6, 5.6]:
		for tz in [-2.6, 2.8]:
			_add_box(body, Vector3(1.5, 0.14, 3.8), Vector3(sx, 0.84, tz), wood)
			_add_box(body, Vector3(1.2, 0.78, 0.22), Vector3(sx, 0.39, tz - 1.5), wood)
			_add_box(body, Vector3(1.2, 0.78, 0.22), Vector3(sx, 0.39, tz + 1.5), wood)
			_add_col_box(body, Vector3(1.5, 0.9, 3.8), Vector3(sx, 0.45, tz))
			# Tabletop candelabra
			_add_cyl(body, 0.06, 0.10, 0.34, Vector3(sx, 1.06, tz), brass, 8)
			_add_cyl(body, 0.04, 0.06, 0.14, Vector3(sx, 1.28, tz), flame, 6)

	# Elevated Headmaster Dais Alcove on East Flank (keeping central front-to-rear cloister axis 100% open!)
	_add_box(body, Vector3(2.4, 0.45, 4.4), Vector3(5.8, 0.225, -6.2), marble)
	_add_box(body, Vector3(1.9, 0.05, 3.8), Vector3(5.8, 0.47, -6.2), crimson)
	_add_box(body, Vector3(0.65, 1.15, 0.75), Vector3(5.1, 1.02, -6.2), brass)

	# Memorial Alcove on West Rear Flank (honoring fallen classmates & mentors of the 6-Volume Saga!)
	var mem := Node3D.new()
	mem.name = "MemorialAlcove"
	mem.position = Vector3(-5.6, 0.0, -6.4)
	body.add_child(mem)
	_add_box(mem, Vector3(2.6, 0.36, 2.2), Vector3(0.0, 0.18, 0.0), marble)
	_add_box(mem, Vector3(1.65, 2.6, 0.32), Vector3(0.0, 1.65, -0.65), _get_mat("memorial_obsidian", Color(0.18, 0.20, 0.26), 0.42))
	_add_torus(mem, 0.42, 0.52, Vector3(0.0, 2.1, -0.44), brass, Vector3(90.0, 0.0, 0.0))
	for cx in [-0.65, -0.25, 0.25, 0.65]:
		_add_cyl(mem, 0.05, 0.06, 0.28, Vector3(cx, 0.50, 0.25), marble, 6)
		_add_cyl(mem, 0.03, 0.05, 0.12, Vector3(cx, 0.70, 0.25), flame, 6)
	_add_interior_light(mem, Vector3(0.0, 1.8, 0.3), Color(0.86, 0.90, 1.0), 1.15, 10.0)
	var mem_lbl: Label3D = BillboardLabelHelper.create_label("MEMORIAL ALCOVE — FALLEN OF DAWNSPIRE", Vector3(0.0, 3.3, 0.0), "station", Color(0.90, 0.92, 1.0))
	mem.add_child(mem_lbl)


static func _build_astral_library(world: Node, parent: Node3D) -> void:
	var xz := Vector2(15.0, -37.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, -14.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "academy_astral_library",
		"name": "Grand Astral Library & Archives",
		"category": "academy",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 13.0,
		"depth": 14.0,
		"wall_h": 7.0,
		"door_w": 3.8,
		"door_h": 4.8,
		"open_rear": false,
		"roof_rise": 3.0,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.74, 0.71, 0.66)),
		"trim_mat": _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48),
		"roof_mat": _get_mat("library_dome_copper", Color(0.22, 0.42, 0.44), 0.56, 0.35),
		"glass_mat": _get_mat("glass_astral", Color(0.36, 0.44, 0.56), 0.14, 0.18, Color(0.86, 0.78, 0.58), 0.24, 0.86),
		"light_color": Color(0.96, 0.88, 0.64),
		"label_color": Color(0.74, 0.90, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var mahogany := _get_mat("mahogany_shelf", Color(0.30, 0.16, 0.11), 0.74)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var astral_core := _get_mat("astral_core", Color(0.38, 0.84, 1.0), 0.18, 0.2, Color(0.34, 0.82, 1.0), 1.35)

	# Tall Carved Multi-Tier Mahogany Bookshelves lining Left & Right Walls
	var shelf_idx: int = 0
	for sx in [-5.3, 5.3]:
		for bz in [-3.8, 0.0, 3.8]:
			_add_carved_bookshelf(body, "CarvedBookshelf_%d" % shelf_idx, Vector3(sx, 0.0, bz), 0.0 if sx < 0.0 else 180.0, true)
			shelf_idx += 1

	# Central Brass Astrolabe Monument at rear focal point (z = -3.8, keeping (0,0,0) interior_pos wide open!)
	var astro := Node3D.new()
	astro.name = "BrassAstrolabe"
	astro.position = Vector3(0.0, 0.0, -4.0)
	body.add_child(astro)
	_add_cyl(astro, 1.25, 1.45, 0.9, Vector3(0.0, 0.45, 0.0), _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48), 14)
	_add_torus(astro, 1.05, 1.16, Vector3(0.0, 2.45, 0.0), brass, Vector3(25.0, 0.0, 15.0))
	_add_torus(astro, 0.78, 0.88, Vector3(0.0, 2.45, 0.0), brass, Vector3(-35.0, 45.0, 20.0))
	_add_torus(astro, 0.50, 0.58, Vector3(0.0, 2.45, 0.0), brass, Vector3(65.0, 15.0, -30.0))
	_add_cyl(astro, 0.24, 0.24, 0.48, Vector3(0.0, 2.45, 0.0), astral_core, 10)
	_add_interior_light(astro, Vector3(0.0, 2.6, 0.0), Color(0.48, 0.82, 1.0), 1.45, 14.0)

	# Glowing Lore Lecterns flanking the Astral Chamber
	for lx in [-3.1, 3.1]:
		_add_box(body, Vector3(0.75, 1.18, 0.60), Vector3(lx, 0.59, -3.6), mahogany)
		_add_box(body, Vector3(0.68, 0.08, 0.52), Vector3(lx, 1.22, -3.55), astral_core, Vector3(18.0, 0.0, 0.0))


static func _build_dormitory_wing(world: Node, parent: Node3D, sleep_sys: SleepAndInsomniaSystem) -> void:
	var xz := Vector2(-38.0, -2.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "academy_dormitory_wing",
		"name": "Student Dormitory Wing & Common Room",
		"category": "academy",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 14.0,
		"wall_h": 6.2,
		"door_w": 3.6,
		"door_h": 4.4,
		"open_rear": false,
		"has_bed": true,
		"roof_rise": 2.8,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.72, 0.68, 0.63)),
		"floor_mat": _get_pbr_stone("wood_planks", 6.0, "wood", Color(0.54, 0.39, 0.26)),
		"floor_alt_mat": _get_mat("dorm_rug", Color(0.56, 0.16, 0.20), 0.90),
		"roof_mat": _get_mat("academy_slate", Color(0.20, 0.25, 0.36), 0.70),
		"light_color": Color(1.0, 0.78, 0.44),
		"label_color": Color(1.0, 0.88, 0.62),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var xf: Transform3D = rec["transform"] as Transform3D
	var stone := _get_pbr_stone("stone_wall", 3.0, "stone", Color(0.48, 0.46, 0.44))
	var embers := _get_mat("hearth_embers", Color(1.0, 0.48, 0.16), 0.40, 0.0, Color(1.0, 0.44, 0.12), 1.45)

	# Warm Common Room Stone Hearth at rear wall (z = -5.8)
	_add_box(body, Vector3(3.4, 3.6, 1.3), Vector3(0.0, 1.8, -5.9), stone)
	_add_box(body, Vector3(1.8, 0.35, 0.7), Vector3(0.0, 0.24, -5.2), embers)
	_add_interior_light(body, Vector3(0.0, 1.2, -4.8), Color(1.0, 0.62, 0.28), 1.5, 14.0)

	# Scholar study bookshelves flanking the common room alcoves
	_add_carved_bookshelf(body, "CarvedBookshelf_DormW", Vector3(-5.15, 0.0, 0.8), 0.0, true)
	_add_carved_bookshelf(body, "CarvedBookshelf_DormE", Vector3(5.15, 0.0, 0.8), 180.0, true)

	# Two Functional Sleepable Canopy Beds in Left & Right Dormitory Alcoves!
	var bed_configs := [
		{"id": "academy_dorm_bed_west", "local": Vector3(-3.9, 0.0, -2.4), "rot_y": 90.0, "label": "DAWNSPIRE DORM CANOPY BED [E to Sleep]"},
		{"id": "academy_dorm_bed_east", "local": Vector3(3.9, 0.0, -2.4), "rot_y": -90.0, "label": "DAWNSPIRE SCHOLAR CANOPY BED [E to Sleep]"},
	]
	for bcfg in bed_configs:
		var bid: String = String(bcfg["id"])
		var lpos: Vector3 = bcfg["local"] as Vector3
		var bnode: StaticBody3D = SleepAndInsomniaSystem.build_stylized_bed_node("village_canopy", String(bcfg["label"]), bid)
		bnode.position = lpos
		bnode.rotation_degrees.y = float(bcfg["rot_y"])
		body.add_child(bnode)
		var world_bed_pos: Vector3 = xf * lpos
		_registered_dorm_beds.append({
			"id": bid,
			"pos": world_bed_pos,
			"style": "village_canopy",
			"name": "Dawnspire Dormitory Canopy Bed",
			"building_id": "academy_dormitory_wing",
		})
		if sleep_sys != null:
			sleep_sys.register_bed(bid, world_bed_pos, "village_canopy", "Dawnspire Dormitory Canopy Bed")

	# Common room seating benches near front alcoves
	_try_prop_glb(body, "%s/q_bench.glb" % PROP_ROOT, Vector3(-3.8, 0.0, 2.8), 90.0, 1.0, "prop")
	_try_prop_glb(body, "%s/q_bench.glb" % PROP_ROOT, Vector3(3.8, 0.0, 2.8), -90.0, 1.0, "prop")


static func _build_dueling_cloister(world: Node, parent: Node3D) -> void:
	var xz := Vector2(-34.0, 40.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 12.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "academy_dueling_cloister",
		"name": "Arcane Dueling Cloister & Training Annex",
		"category": "academy",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 14.5,
		"depth": 14.5,
		"wall_h": 6.0,
		"door_w": 4.4,
		"door_h": 4.8,
		"open_rear": true,
		"open_sides": true,
		"roof_rise": 2.4,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.76, 0.74, 0.70)),
		"trim_mat": _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48),
		"roof_mat": _get_mat("academy_slate", Color(0.20, 0.25, 0.36), 0.70),
		"light_color": Color(0.78, 0.90, 1.0),
		"label_color": Color(0.76, 0.92, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var rune_mat := _get_mat("dueling_rune_gold", Color(0.94, 0.76, 0.32), 0.30, 0.4, Color(0.96, 0.76, 0.28), 0.95)
	var azure_rune := _get_mat("dueling_rune_azure", Color(0.32, 0.82, 1.0), 0.25, 0.2, Color(0.28, 0.80, 1.0), 0.95)

	# Flush Rune-Etched Circular Dueling Ring at center (0, 0, 0) — completely walkable!
	_add_torus(body, 3.65, 3.85, Vector3(0.0, 0.03, 0.0), rune_mat)
	_add_torus(body, 2.05, 2.18, Vector3(0.0, 0.03, 0.0), azure_rune)
	# Corner braziers outside the dueling ring
	for bx in [-5.2, 5.2]:
		for bz in [-5.2, 5.2]:
			_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(bx, 0.0, bz), 0.0, 0.85, "prop")


static func _build_artificer_workshop(world: Node, parent: Node3D) -> void:
	var xz := Vector2(41.0, -20.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "academy_artificer_workshop",
		"name": "Artificer & Alchemy Workshop Hall",
		"category": "academy",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 13.5,
		"depth": 12.5,
		"wall_h": 6.2,
		"door_w": 3.8,
		"door_h": 4.6,
		"open_rear": true,
		"has_workstations": true,
		"roof_rise": 2.6,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.66, 0.62, 0.58)),
		"roof_mat": _get_mat("workshop_copper", Color(0.34, 0.26, 0.22), 0.68, 0.22),
		"light_color": Color(1.0, 0.76, 0.42),
		"label_color": Color(1.0, 0.82, 0.48),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var crystal := _get_mat("astral_core", Color(0.38, 0.84, 1.0), 0.18, 0.2, Color(0.34, 0.82, 1.0), 1.2)

	# 4 Accessible Interior Workstations tucked neatly along Left & Right Bays (leaving central walkway clear!)
	# 1. Iron Forge (NW bay)
	_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(-4.5, 0.0, -3.2), 0.0, 1.15, "prop")
	_add_box(body, Vector3(1.4, 0.85, 0.85), Vector3(-4.5, 0.425, -1.6), _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82))
	# 2. Alchemy Table (NE bay)
	_try_prop_glb(body, "%s/q_cauldron.glb" % PROP_ROOT, Vector3(4.5, 0.0, -3.2), 0.0, 1.05, "prop")
	_try_prop_glb(body, "%s/pm_vase_large.glb" % PROP_ROOT, Vector3(4.8, 0.0, -1.5), 25.0, 0.65, "prop")
	# 3. Masonry Wheel (SW bay)
	_add_cyl(body, 0.85, 0.85, 0.22, Vector3(-4.4, 0.88, 2.8), _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48), 14)
	_add_cyl(body, 0.32, 0.42, 0.82, Vector3(-4.4, 0.41, 2.8), brass, 10)
	# 4. Runic / Enchanting Bench (SE bay)
	_add_box(body, Vector3(1.6, 0.92, 1.1), Vector3(4.4, 0.46, 2.8), _get_mat("oak_wood", Color(0.38, 0.24, 0.15), 0.78))
	_add_cyl(body, 0.20, 0.28, 0.56, Vector3(4.4, 1.22, 2.8), crystal, 8)
	_add_interior_light(body, Vector3(-4.2, 2.2, -2.6), Color(1.0, 0.56, 0.22), 1.35, 12.0)


static func _build_cathedral_sleepless_star(world: Node, parent: Node3D) -> void:
	var xz := Vector2(-14.0, 27.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 12.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "cathedral_sleepless_star",
		"name": "Cathedral of the Sleepless Star",
		"category": "cathedral",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 16.5,
		"wall_h": 8.4,
		"door_w": 3.8,
		"door_h": 5.0,
		"open_rear": false,
		"roof_rise": 3.6,
		"wall_mat": _get_pbr_stone("stone_wall", 4.5, "stone", Color(0.60, 0.59, 0.62)),
		"trim_mat": _get_mat("nocturne_silver_stone", Color(0.80, 0.78, 0.75), 0.50, 0.14),
		"floor_mat": _get_pbr_stone("cobblestone", 6.0, "stone", Color(0.48, 0.48, 0.52)),
		"floor_alt_mat": _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84),
		"roof_mat": _get_mat("nocturne_slate", Color(0.20, 0.24, 0.34), 0.68),
		"accent_mat": _get_mat("silver_filigree", Color(0.84, 0.88, 0.96), 0.24, 0.85),
		"glass_mat": _get_mat("glass_nocturne", Color(0.24, 0.20, 0.44), 0.14, 0.20, Color(0.48, 0.38, 0.78), 0.30, 0.88),
		"light_color": Color(0.92, 0.82, 1.0),
		"label_color": Color(0.86, 0.84, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var belfry_stone := _get_pbr_stone("stone_wall", 3.5, "stone", Color(0.56, 0.56, 0.60))
	var dark_oak := _get_mat("dark_oak", Color(0.22, 0.14, 0.11), 0.80)
	var silver := _get_mat("silver_filigree", Color(0.84, 0.88, 0.96), 0.24, 0.85)
	var crimson := _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84)
	var slate := _get_mat("nocturne_slate", Color(0.20, 0.24, 0.34), 0.68)

	# Soaring Twin Pale-Ashlar Belfries with Slate Spires flanking the portico
	for sx in [-5.4, 5.4]:
		_add_box(body, Vector3(2.3, 13.8, 2.3), Vector3(sx, 6.9, 7.6), belfry_stone)
		_add_cyl(body, 0.06, 1.45, 4.4, Vector3(sx, 15.8, 7.6), slate, 8)
		_add_torus(body, 0.26, 0.34, Vector3(sx, 18.2, 7.6), silver, Vector3(90.0, 0.0, 0.0))

	# Front Stained-Glass Rose Window raised cleanly above doorway arch (door_h=5.0 + arch/keystone=6.0 -> bottom at 6.37m!)
	var rose_jewel := _get_mat("glass_nocturne_jewel", Color(0.22, 0.18, 0.44), 0.14, 0.22, Color(0.42, 0.32, 0.74), 0.34, 0.90)
	_add_gothic_rose_window(body, Vector3(0.0, 7.45, 8.34), 0.96, silver, rose_jewel)

	# Dark Oak Pews flanking the wide 4.0m central nave aisle + Confessional Alcoves
	for sx in [-3.9, 3.9]:
		for pz in [-1.8, 0.4, 2.6, 4.8]:
			_add_box(body, Vector3(2.4, 0.48, 0.56), Vector3(sx, 0.24, pz), dark_oak)
			_add_box(body, Vector3(2.4, 0.58, 0.12), Vector3(sx, 0.72, pz + 0.22), dark_oak)
			_add_col_box(body, Vector3(2.4, 0.95, 0.62), Vector3(sx, 0.48, pz))

	# Crimson Velvet High Altar & Silver Star Emblem at the Rear Apse (z = -6.2)
	_add_box(body, Vector3(4.6, 0.42, 2.8), Vector3(0.0, 0.21, -6.2), belfry_stone)
	_add_box(body, Vector3(2.4, 1.05, 1.15), Vector3(0.0, 0.94, -6.4), crimson)
	_add_torus(body, 0.68, 0.82, Vector3(0.0, 2.65, -7.2), silver, Vector3(90.0, 0.0, 0.0))


static func _build_blackthorn_watchhouse(world: Node, parent: Node3D) -> void:
	var xz := Vector2(15.0, 26.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 12.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "blackthorn_watchhouse",
		"name": "Blackthorn Watch-House & Sealed Relic Gate",
		"category": "town",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 11.5,
		"depth": 14.5,
		"wall_h": 6.4,
		"door_w": 3.4,
		"door_h": 4.4,
		"open_rear": false,
		"roof_rise": 2.4,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.46, 0.36, 0.30)),
		"trim_mat": _get_mat("brownstone_trim", Color(0.58, 0.48, 0.40), 0.72),
		"floor_mat": _get_pbr_stone("wood_planks", 6.0, "wood", Color(0.36, 0.25, 0.18)),
		"roof_mat": _get_mat("nocturne_slate", Color(0.14, 0.16, 0.24), 0.68),
		"light_color": Color(1.0, 0.84, 0.54),
		"label_color": Color(0.96, 0.84, 0.62),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var oak := _get_mat("dark_oak", Color(0.22, 0.14, 0.11), 0.80)
	var iron := _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82)
	var parchment := _get_mat("case_map", Color(0.88, 0.82, 0.66), 0.84)
	var seal_glow := _get_mat("sealed_vault_rune", Color(0.64, 0.32, 0.96), 0.22, 0.3, Color(0.68, 0.34, 1.0), 1.25)

	# Reception Counter (left alcove) + Tactical Briefing Table with Case Maps (right alcove)
	_add_box(body, Vector3(1.1, 1.08, 3.2), Vector3(-3.8, 0.54, 2.2), oak)
	_add_col_box(body, Vector3(1.1, 1.08, 3.2), Vector3(-3.8, 0.54, 2.2))
	_add_box(body, Vector3(1.8, 0.88, 2.6), Vector3(3.6, 0.44, 1.6), oak)
	_add_box(body, Vector3(1.4, 0.04, 2.0), Vector3(3.6, 0.90, 1.6), parchment)
	_add_col_box(body, Vector3(1.8, 0.92, 2.6), Vector3(3.6, 0.46, 1.6))

	# Interior Descending Stone Stairwell Alcove & Rune-Engraved Sealed Vault Gate at Rear (-Z)
	var vault := Node3D.new()
	vault.name = "SealedRelicVaultGate"
	vault.position = Vector3(0.0, 0.0, -5.4)
	body.add_child(vault)
	for si in range(3):
		_add_box(vault, Vector3(3.4, 0.14, 0.55), Vector3(0.0, 0.08 - float(si) * 0.04, 1.4 - float(si) * 0.55), iron)
	_add_box(vault, Vector3(3.2, 3.8, 0.42), Vector3(0.0, 1.9, -1.05), iron)
	_add_torus(vault, 0.78, 0.96, Vector3(0.0, 2.0, -0.80), seal_glow, Vector3(90.0, 0.0, 0.0))
	_add_interior_light(vault, Vector3(0.0, 2.0, -0.2), Color(0.68, 0.38, 1.0), 1.35, 10.0)
	var vlbl: Label3D = BillboardLabelHelper.create_label("SEALED RELIC VAULT GATE", Vector3(0.0, 4.1, -0.6), "station", Color(0.84, 0.64, 1.0))
	vault.add_child(vlbl)


static func _build_crimson_divination_parlor(world: Node, parent: Node3D) -> void:
	var xz := Vector2(35.0, -2.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "crimson_divination_parlor",
		"name": "The Crimson Divination Parlor & Club",
		"category": "town",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 10.5,
		"depth": 11.5,
		"wall_h": 5.8,
		"door_w": 3.4,
		"door_h": 4.2,
		"open_rear": false,
		"roof_rise": 2.4,
		"wall_mat": _get_mat("mahogany_facade", Color(0.42, 0.18, 0.16), 0.74),
		"trim_mat": _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78),
		"floor_mat": _get_pbr_stone("wood_planks", 5.0, "wood", Color(0.36, 0.22, 0.16)),
		"floor_alt_mat": _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84),
		"roof_mat": _get_mat("academy_slate", Color(0.20, 0.25, 0.36), 0.70),
		"light_color": Color(1.0, 0.68, 0.48),
		"label_color": Color(1.0, 0.72, 0.66),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var crimson := _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84)
	var card_glow := _get_mat("taros_card_glow", Color(1.0, 0.84, 0.38), 0.20, 0.4, Color(1.0, 0.78, 0.28), 1.2)

	# Hanging Brass Astrolabe Sign above entrance
	_add_torus(body, 0.48, 0.58, Vector3(0.0, 4.95, 6.25), brass, Vector3(90.0, 0.0, 0.0))
	# Round Draped Reading Table + Crystal Orb + Taros Card Stand tucked at rear parlor (z = -3.0)
	_add_cyl(body, 1.25, 1.35, 0.88, Vector3(0.0, 0.44, -3.1), crimson, 16)
	_add_cyl(body, 0.24, 0.24, 0.34, Vector3(0.0, 1.08, -3.1), _get_mat("astral_core", Color(0.38, 0.84, 1.0), 0.18, 0.2, Color(0.34, 0.82, 1.0), 1.35), 10)
	_add_box(body, Vector3(1.1, 1.25, 0.42), Vector3(3.2, 0.625, -2.6), brass)
	_add_box(body, Vector3(0.82, 0.46, 0.12), Vector3(3.2, 1.48, -2.55), card_glow, Vector3(15.0, 0.0, 0.0))


static func _build_taros_guildhall(world: Node, parent: Node3D) -> void:
	var xz := Vector2(-42.0, 17.5)
	var yaw := _yaw_toward(xz, Vector2(0.0, 10.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "taros_guildhall",
		"name": "Taros Adventurers' & Ascendants' Guildhall",
		"category": "guild",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 13.5,
		"depth": 15.0,
		"wall_h": 6.8,
		"door_w": 4.0,
		"door_h": 4.6,
		"open_rear": false,
		"roof_rise": 3.0,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.74, 0.69, 0.60)),
		"trim_mat": _get_mat("oak_wood", Color(0.38, 0.24, 0.15), 0.78),
		"floor_mat": _get_pbr_stone("wood_planks", 6.0, "wood", Color(0.46, 0.33, 0.22)),
		"floor_alt_mat": _get_mat("guild_carpet", Color(0.20, 0.34, 0.56), 0.86),
		"roof_mat": _get_mat("guild_roof", Color(0.44, 0.20, 0.18), 0.76),
		"light_color": Color(1.0, 0.84, 0.50),
		"label_color": Color(1.0, 0.88, 0.44),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var oak := _get_mat("oak_wood", Color(0.38, 0.24, 0.15), 0.78)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var parchment := _get_mat("case_map", Color(0.88, 0.82, 0.66), 0.84)

	# Guild Reception Counter at rear-left (-Z)
	_add_box(body, Vector3(4.2, 1.12, 1.15), Vector3(-2.6, 0.56, -5.2), oak)
	_add_box(body, Vector3(4.4, 0.12, 1.32), Vector3(-2.6, 1.16, -5.2), brass)
	_add_col_box(body, Vector3(4.2, 1.2, 1.2), Vector3(-2.6, 0.6, -5.2))

	# Large Wooden Guild Bounty Board on East Interior Wall (x = +5.6)
	var board := Node3D.new()
	board.name = "GuildBountyBoard"
	board.position = Vector3(5.6, 0.0, -1.2)
	body.add_child(board)
	_add_box(board, Vector3(0.24, 2.4, 4.2), Vector3(0.0, 2.0, 0.0), oak)
	for bi in range(6):
		var bz := -1.4 + float(bi % 3) * 1.4
		var by := 2.45 if bi < 3 else 1.55
		_add_box(board, Vector3(0.06, 0.58, 0.44), Vector3(-0.14, by, bz), parchment)
	var blbl: Label3D = BillboardLabelHelper.create_label("GUILD BOUNTY BOARD (RANKS F -> S)", Vector3(-0.2, 3.6, 0.0), "station", Color(1.0, 0.90, 0.48))
	board.add_child(blbl)

	# 7 Guild Rank Banners (F, E, D, C, B, A, S) hanging along the rafters!
	var rank_colors: Array[Color] = [
		Color(0.55, 0.55, 0.58), # F
		Color(0.36, 0.66, 0.42), # E
		Color(0.28, 0.58, 0.82), # D
		Color(0.48, 0.36, 0.82), # C
		Color(0.84, 0.46, 0.22), # B
		Color(0.86, 0.22, 0.26), # A
		Color(0.98, 0.82, 0.28), # S
	]
	for ri in range(rank_colors.size()):
		var rz := -4.8 + float(ri) * 1.6
		var bmat := _get_mat("guild_rank_banner_%d" % ri, rank_colors[ri], 0.72)
		_add_box(body, Vector3(0.08, 1.85, 0.76), Vector3(-5.8, 4.4, rz), bmat)
		_add_box(body, Vector3(0.08, 1.85, 0.76), Vector3(5.8, 4.4, rz), bmat)

	# Tavern / Briefing Tables in front-left alcove + Hearth at rear-right
	_try_prop_glb(body, "%s/ph_table_chairs.glb" % PROP_ROOT, Vector3(-4.0, 0.0, 2.4), 15.0, 1.0, "prop")
	_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(3.8, 0.0, -5.2), 0.0, 1.0, "prop")


static func _build_dawnlight_gatehouse(world: Node, parent: Node3D) -> void:
	var xz := Vector2(0.0, 46.0)
	var yaw := 0.0 # Spans North-South Town Road cleanly (+Z south exit, -Z north into Dawnlight Town!)
	var rec := _create_walkthrough_building(world, parent, {
		"id": "dawnlight_gatehouse",
		"name": "Dawnlight Stone Gatehouse & Bridge Archway",
		"category": "town",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 14.5,
		"depth": 10.0,
		"wall_h": 6.6,
		"door_w": 5.0,
		"door_h": 5.0,
		"open_rear": true,
		"roof_rise": 1.6,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.68, 0.66, 0.63)),
		"trim_mat": _get_mat("academy_marble", Color(0.90, 0.87, 0.80), 0.48),
		"roof_mat": _get_mat("gatehouse_battlement", Color(0.56, 0.54, 0.51), 0.84),
		"light_color": Color(1.0, 0.82, 0.46),
		"label_color": Color(1.0, 0.90, 0.62),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var stone := _get_pbr_stone("stone_wall", 3.5, "stone", Color(0.66, 0.64, 0.60))
	var iron := _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82)

	# Twin Fortified Watch Towers & Crenellations
	for sx in [-6.8, 6.8]:
		_add_box(body, Vector3(3.2, 10.2, 4.2), Vector3(sx, 5.1, 0.0), stone)
		_add_col_box(body, Vector3(3.2, 10.2, 4.2), Vector3(sx, 5.1, 0.0))
		for mx in [-1.1, 0.0, 1.1]:
			_add_box(body, Vector3(0.68, 0.85, 0.68), Vector3(sx + mx, 10.6, 1.75), stone)
			_add_box(body, Vector3(0.68, 0.85, 0.68), Vector3(sx + mx, 10.6, -1.75), stone)

	# Raised Iron Portcullis Bars overhead (strictly above y = 4.6m so players pass cleanly beneath!)
	for px in [-2.0, -1.2, -0.4, 0.4, 1.2, 2.0]:
		_add_box(body, Vector3(0.10, 1.4, 0.10), Vector3(px, 5.2, 4.6), iron)

	# Walkable Exterior Stone Staircase on West Side climbing up to the Lookout Parapet!
	var stairs := Node3D.new()
	stairs.name = "ParapetStaircase"
	stairs.position = Vector3(-9.4, 0.0, 0.0)
	body.add_child(stairs)
	for si in range(12):
		var sy: float = float(si + 1) * 0.56
		var sz: float = 4.2 - float(si) * 0.72
		_add_box(stairs, Vector3(2.2, 0.56, 0.78), Vector3(0.0, sy - 0.28, sz), stone)
		_add_col_box(stairs, Vector3(2.2, 0.56, 0.78), Vector3(0.0, sy - 0.28, sz))


static func _build_village_smithy_cottage(world: Node, parent: Node3D) -> void:
	var xz := Vector2(34.0, 34.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 12.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "village_smithy_cottage",
		"name": "Dawnlight Village Smithy & Open-Door Cottage",
		"category": "town",
		"volume": 1,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 10.0,
		"depth": 10.5,
		"wall_h": 5.6,
		"door_w": 3.4,
		"door_h": 4.0,
		"open_rear": false,
		"has_workstations": true,
		"roof_rise": 2.4,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.76, 0.70, 0.62)),
		"floor_mat": _get_pbr_stone("wood_planks", 5.0, "wood", Color(0.44, 0.31, 0.21)),
		"roof_mat": _get_mat("cottage_roof", Color(0.46, 0.24, 0.16), 0.80),
		"light_color": Color(1.0, 0.72, 0.36),
		"label_color": Color(1.0, 0.86, 0.58),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(-3.0, 0.0, -3.0), 0.0, 1.0, "prop")
	_try_prop_glb(body, "%s/ph_barrels.glb" % PROP_ROOT, Vector3(3.2, 0.0, -2.8), 35.0, 0.95, "prop")
	_try_prop_glb(body, "%s/q_bench.glb" % PROP_ROOT, Vector3(3.1, 0.0, 1.5), -90.0, 1.0, "prop")


# ---------------------------------------------------------------------------
# Group B: Volumes II-VI Iconic Open-World Walk-Through Landmarks
# ---------------------------------------------------------------------------

static func _build_red_sand_observatory(world: Node, parent: Node3D) -> void:
	var xz := Vector2(78.0, -46.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "red_sand_observatory",
		"name": "The Red-Sand Solar Observatory",
		"category": "frontier",
		"volume": 3,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 12.5,
		"wall_h": 6.6,
		"door_w": 3.8,
		"door_h": 4.6,
		"open_rear": true,
		"open_sides": true,
		"roof_rise": 2.8,
		"wall_mat": _get_mat("sandstone_ochre", Color(0.82, 0.64, 0.40), 0.82),
		"trim_mat": _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78),
		"floor_mat": _get_mat("sandstone_floor", Color(0.76, 0.58, 0.36), 0.84),
		"roof_mat": _get_mat("solar_dome_gold", Color(0.74, 0.56, 0.24), 0.42, 0.62),
		"light_color": Color(1.0, 0.86, 0.48),
		"label_color": Color(1.0, 0.84, 0.44),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var sun_glow := _get_mat("solar_core", Color(1.0, 0.86, 0.36), 0.18, 0.3, Color(1.0, 0.82, 0.26), 1.35)
	_add_torus(body, 2.2, 2.38, Vector3(0.0, 0.04, 0.0), brass)
	_add_torus(body, 1.3, 1.44, Vector3(0.0, 4.6, 0.0), brass, Vector3(32.0, 0.0, 18.0))
	_add_cyl(body, 0.36, 0.36, 0.58, Vector3(0.0, 4.6, 0.0), sun_glow, 12)


static func _build_frostpeak_bell_monastery(world: Node, parent: Node3D) -> void:
	var xz := Vector2(-74.0, 54.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "frostpeak_bell_monastery",
		"name": "The Frostpeak Bell-Monastery",
		"category": "frontier",
		"volume": 3,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 14.5,
		"wall_h": 7.0,
		"door_w": 3.8,
		"door_h": 4.8,
		"open_rear": true,
		"roof_rise": 3.2,
		"wall_mat": _get_mat("frost_granite", Color(0.68, 0.74, 0.82), 0.74),
		"trim_mat": _get_mat("frost_ice_trim", Color(0.78, 0.88, 0.96), 0.36),
		"roof_mat": _get_mat("frost_slate", Color(0.32, 0.40, 0.52), 0.66),
		"glass_mat": _get_mat("glass_frost", Color(0.56, 0.84, 0.98), 0.16, 0.0, Color(0.46, 0.82, 1.0), 0.55, 0.78),
		"light_color": Color(0.76, 0.90, 1.0),
		"label_color": Color(0.80, 0.92, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var bronze := _get_mat("abbey_bronze", Color(0.72, 0.56, 0.30), 0.36, 0.76)
	# Resonant Bronze Abbey Bell suspended high in the bell archway (y = 5.4m, well above walk height!)
	_add_cyl(body, 0.42, 0.86, 1.15, Vector3(0.0, 5.45, 5.8), bronze, 14)


static func _build_cathedral_brass_steam(world: Node, parent: Node3D) -> void:
	var xz := Vector2(88.0, 42.0)
	var yaw := _yaw_toward(xz, Vector2(68.0, 54.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "cathedral_brass_steam",
		"name": "Cathedral of the Brass & Steam",
		"category": "ironspire",
		"volume": 4,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 13.5,
		"depth": 16.5,
		"wall_h": 8.2,
		"door_w": 4.0,
		"door_h": 5.0,
		"open_rear": false,
		"roof_rise": 3.4,
		"wall_mat": _get_mat("ironspire_copper_stone", Color(0.42, 0.36, 0.32), 0.68, 0.24),
		"trim_mat": _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78),
		"roof_mat": _get_mat("copper_rib_roof", Color(0.56, 0.34, 0.22), 0.46, 0.68),
		"glass_mat": _get_mat("glass_amber_steam", Color(0.96, 0.68, 0.26), 0.18, 0.0, Color(0.98, 0.64, 0.20), 0.62, 0.80),
		"light_color": Color(1.0, 0.76, 0.38),
		"label_color": Color(1.0, 0.82, 0.42),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var embers := _get_mat("hearth_embers", Color(1.0, 0.48, 0.16), 0.40, 0.0, Color(1.0, 0.44, 0.12), 1.45)

	# Monumental Brass-Gear Rose Window raised cleanly above doorway arch + Steam Conduits + Glowing Forge-Altar
	var amber_jewel := _get_mat("glass_amber_jewel", Color(0.68, 0.44, 0.16), 0.16, 0.22, Color(0.86, 0.56, 0.18), 0.34, 0.88)
	_add_gothic_rose_window(body, Vector3(0.0, 7.35, 8.34), 0.96, brass, amber_jewel)
	for sx in [-5.6, 5.6]:
		for cz in [-4.5, 0.0, 4.5]:
			_add_cyl(body, 0.22, 0.22, 7.8, Vector3(sx, 3.9, cz), brass, 10)
	_add_box(body, Vector3(3.4, 1.35, 1.8), Vector3(0.0, 0.68, -6.2), brass)
	_add_box(body, Vector3(2.4, 0.32, 1.2), Vector3(0.0, 1.48, -6.2), embers)


static func _build_gilded_exchange_salon(world: Node, parent: Node3D) -> void:
	var xz := Vector2(46.0, 68.0)
	var yaw := _yaw_toward(xz, Vector2(68.0, 54.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "gilded_exchange_salon",
		"name": "The Gilded Exchange & Noble Salon Hall",
		"category": "ironspire",
		"volume": 4,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 14.0,
		"depth": 14.5,
		"wall_h": 7.4,
		"door_w": 4.0,
		"door_h": 4.8,
		"open_rear": false,
		"roof_rise": 2.6,
		"wall_mat": _get_mat("cream_marble", Color(0.88, 0.85, 0.78), 0.48),
		"trim_mat": _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78),
		"floor_mat": _get_mat("salon_marble", Color(0.84, 0.80, 0.74), 0.42),
		"floor_alt_mat": _get_mat("velvet_crimson", Color(0.58, 0.14, 0.18), 0.84),
		"roof_mat": _get_mat("academy_slate", Color(0.20, 0.25, 0.36), 0.70),
		"light_color": Color(1.0, 0.90, 0.62),
		"label_color": Color(1.0, 0.90, 0.56),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var marble := _get_mat("cream_marble", Color(0.88, 0.85, 0.78), 0.48)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	# Neoclassical Fluted Portico Columns outside front facade (outside the 4m door!)
	for sx in [-5.2, -3.1, 3.1, 5.2]:
		_add_cyl(body, 0.36, 0.40, 6.8, Vector3(sx, 3.4, 8.2), marble, 12)
	# Interior Elevated Gallery Balcony Overlook along rear wall (high at y = 3.8m)
	_add_box(body, Vector3(12.2, 0.28, 2.6), Vector3(0.0, 3.8, -5.6), marble)
	_add_box(body, Vector3(12.2, 0.95, 0.16), Vector3(0.0, 4.35, -4.35), brass)


static func _build_ironspire_clockwork_foundry(world: Node, parent: Node3D) -> void:
	var xz := Vector2(84.0, 68.0)
	var yaw := _yaw_toward(xz, Vector2(68.0, 54.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "ironspire_clockwork_foundry",
		"name": "Ironspire Clockwork Foundry & Detective Annex",
		"category": "ironspire",
		"volume": 4,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 13.5,
		"wall_h": 6.8,
		"door_w": 3.8,
		"door_h": 4.6,
		"open_rear": true,
		"has_workstations": true,
		"roof_rise": 2.4,
		"wall_mat": _get_mat("foundry_brick", Color(0.52, 0.26, 0.22), 0.84),
		"trim_mat": _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82),
		"roof_mat": _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82),
		"light_color": Color(1.0, 0.72, 0.36),
		"label_color": Color(1.0, 0.78, 0.46),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var iron := _get_mat("anvil_iron", Color(0.24, 0.25, 0.28), 0.40, 0.82)
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	# Elevated Iron Catwalk along East side + Brass Gear Wall Emblem + Furnace Hearth
	_add_box(body, Vector3(2.2, 0.18, 10.5), Vector3(4.6, 3.4, 0.0), iron)
	_add_torus(body, 1.1, 1.36, Vector3(-5.5, 3.4, 0.0), brass, Vector3(0.0, 0.0, 90.0))
	_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(-4.2, 0.0, -3.2), 0.0, 1.15, "prop")


static func _build_cathedral_tempest_tide(world: Node, parent: Node3D) -> void:
	var xz := Vector2(106.0, -22.0)
	var yaw := _yaw_toward(xz, Vector2(124.0, 2.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "cathedral_tempest_tide",
		"name": "Cathedral of the Tempest Tide",
		"category": "harbor",
		"volume": 5,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 12.5,
		"depth": 15.0,
		"wall_h": 8.0,
		"door_w": 3.8,
		"door_h": 4.8,
		"open_rear": false,
		"roof_rise": 3.4,
		"wall_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.52, 0.58, 0.64)),
		"trim_mat": _get_mat("sea_stone_trim", Color(0.72, 0.78, 0.82), 0.62),
		"roof_mat": _get_mat("storm_slate", Color(0.16, 0.28, 0.38), 0.64),
		"glass_mat": _get_mat("glass_tempest", Color(0.20, 0.68, 0.96), 0.16, 0.0, Color(0.24, 0.72, 1.0), 0.68, 0.80),
		"light_color": Color(0.58, 0.86, 1.0),
		"label_color": Color(0.66, 0.92, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var brass := _get_mat("arch_brass", Color(0.84, 0.66, 0.28), 0.30, 0.78)
	var storm_orb := _get_mat("storm_lantern", Color(0.32, 0.84, 1.0), 0.18, 0.2, Color(0.28, 0.84, 1.0), 1.35)
	# Anchor Crest over Open Archway + Storm-Blue Altar
	_try_prop_glb(body, "%s/q_anchor.glb" % PROP_ROOT, Vector3(0.0, 5.4, 7.65), 0.0, 1.25, "prop")
	_add_box(body, Vector3(3.2, 1.1, 1.4), Vector3(0.0, 0.55, -5.8), brass)
	_add_cyl(body, 0.34, 0.34, 0.62, Vector3(0.0, 1.55, -5.8), storm_orb, 10)


static func _build_admiralty_guildhall_tavern(world: Node, parent: Node3D) -> void:
	var xz := Vector2(104.0, 18.0)
	var yaw := _yaw_toward(xz, Vector2(124.0, 2.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "admiralty_guildhall_tavern",
		"name": "The Admiralty Guildhall & Salt-Barrel Tavern",
		"category": "harbor",
		"volume": 5,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 13.0,
		"depth": 13.5,
		"wall_h": 6.2,
		"door_w": 3.8,
		"door_h": 4.4,
		"open_rear": true,
		"roof_rise": 2.6,
		"wall_mat": _get_pbr_stone("wood_planks", 5.0, "wood", Color(0.50, 0.38, 0.28)),
		"trim_mat": _get_pbr_stone("stone_wall", 4.0, "stone", Color(0.62, 0.60, 0.58)),
		"floor_mat": _get_pbr_stone("wood_planks", 6.0, "wood", Color(0.42, 0.30, 0.20)),
		"roof_mat": _get_mat("storm_slate", Color(0.16, 0.28, 0.38), 0.64),
		"light_color": Color(1.0, 0.80, 0.46),
		"label_color": Color(1.0, 0.88, 0.56),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var oak := _get_mat("oak_wood", Color(0.38, 0.24, 0.15), 0.78)
	var chart_mat := _get_mat("maritime_chart", Color(0.84, 0.78, 0.62), 0.84)
	# Tavern Bar Counter, Maritime Chart Table, Barrels & Warm Hearth along Left/Right Bays
	_add_box(body, Vector3(1.2, 1.08, 4.6), Vector3(-4.6, 0.54, -0.4), oak)
	_add_col_box(body, Vector3(1.2, 1.08, 4.6), Vector3(-4.6, 0.54, -0.4))
	_add_box(body, Vector3(1.8, 0.88, 2.8), Vector3(4.2, 0.44, -0.4), oak)
	_add_box(body, Vector3(1.4, 0.04, 2.2), Vector3(4.2, 0.90, -0.4), chart_mat)
	_try_prop_glb(body, "%s/ph_barrels.glb" % PROP_ROOT, Vector3(-4.6, 0.0, 3.6), 20.0, 1.0, "prop")
	_try_prop_glb(body, "%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(4.4, 0.0, 3.4), 0.0, 0.95, "prop")


static func _build_sunken_astral_citadel(world: Node, parent: Node3D) -> void:
	var xz := Vector2(22.0, -108.0)
	var yaw := _yaw_toward(xz, Vector2(0.0, 0.0))
	var rec := _create_walkthrough_building(world, parent, {
		"id": "sunken_astral_citadel",
		"name": "The Sunken Astral Citadel & Chamber of the Twenty-Seven Seats",
		"category": "citadel",
		"volume": 6,
		"xz": xz,
		"yaw_rad": yaw,
		"width": 16.5,
		"depth": 22.0,
		"wall_h": 9.6,
		"door_w": 4.8,
		"door_h": 5.8,
		"open_rear": false,
		"open_sides": true,
		"roof_rise": 3.8,
		"wall_mat": _get_mat("citadel_obsidian", Color(0.18, 0.17, 0.23), 0.58, 0.16),
		"trim_mat": _get_mat("citadel_marble", Color(0.76, 0.78, 0.84), 0.46),
		"floor_mat": _get_mat("citadel_floor", Color(0.24, 0.25, 0.32), 0.54),
		"floor_alt_mat": _get_mat("citadel_mist_inlay", Color(0.66, 0.72, 0.84), 0.36, 0.12, Color(0.56, 0.64, 0.86), 0.38),
		"roof_mat": _get_mat("citadel_obsidian", Color(0.18, 0.17, 0.23), 0.58, 0.16),
		"accent_mat": _get_mat("silver_filigree", Color(0.84, 0.88, 0.96), 0.24, 0.85),
		"glass_mat": _get_mat("glass_astral", Color(0.32, 0.52, 0.96), 0.16, 0.0, Color(0.34, 0.54, 1.0), 0.58, 0.78),
		"light_color": Color(0.82, 0.86, 1.0),
		"label_color": Color(0.90, 0.86, 1.0),
	})
	var body: StaticBody3D = rec["node"] as StaticBody3D
	var obsidian := _get_mat("citadel_obsidian", Color(0.18, 0.17, 0.23), 0.58, 0.16)
	var marble := _get_mat("citadel_marble", Color(0.76, 0.78, 0.84), 0.46)
	var silver := _get_mat("silver_filigree", Color(0.84, 0.88, 0.96), 0.24, 0.85)
	var mist_glow := _get_mat("citadel_mist_ring", Color(0.76, 0.82, 0.96), 0.28, 0.0, Color(0.68, 0.74, 0.96), 0.65, 0.62)

	# Long Ancient Mottled-Marble Council Table at rear half (z = -5.6..+0.8? Keep (0,0,0) center clear -> place table at z = -5.8 to -0.8!)
	# Actually: center (0,0,0) is interior_pos! Put the Council Table cleanly starting at z = -1.6 down to z = -9.2 so (0, 1.0, 0) & front-to-center path are 100% unobstructed!
	var table_root := Node3D.new()
	table_root.name = "TwentySevenSeatsCouncil"
	table_root.position = Vector3(0.0, 0.0, -5.6)
	body.add_child(table_root)

	_add_box(table_root, Vector3(2.2, 0.96, 7.6), Vector3(0.0, 0.48, 0.0), marble)
	_add_box(table_root, Vector3(2.4, 0.12, 7.8), Vector3(0.0, 0.98, 0.0), silver)
	_add_col_box(table_root, Vector3(2.3, 1.05, 7.7), Vector3(0.0, 0.52, 0.0))

	# 27 High-Backed Carved Thrones (13 on West, 13 on East, 1 Sovereign High Seat at North Head!)
	for ti in range(13):
		var tz: float = -3.6 + float(ti) * 0.60
		for sx in [-1.85, 1.85]:
			_add_box(table_root, Vector3(0.46, 0.48, 0.44), Vector3(sx, 0.24, tz), obsidian)
			_add_box(table_root, Vector3(0.12, 1.65, 0.44), Vector3(sx + signf(sx) * 0.20, 0.85, tz), obsidian)
			_add_box(table_root, Vector3(0.14, 0.16, 0.46), Vector3(sx + signf(sx) * 0.20, 1.70, tz), silver)
	# 27th Sovereign High Throne at the Head of the Table (z = -4.6)
	_add_box(table_root, Vector3(1.1, 0.62, 0.85), Vector3(0.0, 0.31, -4.55), obsidian)
	_add_box(table_root, Vector3(1.15, 2.65, 0.18), Vector3(0.0, 1.35, -4.92), obsidian)
	_add_torus(table_root, 0.42, 0.54, Vector3(0.0, 2.85, -4.85), silver, Vector3(90.0, 0.0, 0.0))

	# Luminous Silver Mist Ring around the Citadel Floor
	_add_torus(body, 6.8, 7.2, Vector3(0.0, 0.18, -2.5), mist_glow)


# ---------------------------------------------------------------------------
# 16 Visible Animated Academy Students, Faculty, Guild Leaders & Veterans
# ---------------------------------------------------------------------------

static func get_academy_npc_defs() -> Array[Dictionary]:
	return [
		# --- Grand Courtyard / Dawnspire Plaza (Immediately Visible at Spawn & Title Panorama!) ---
		{
			"id": "npc_student_kaelen",
			"name": "Student Kaelen \"Jae-Min\" Vance",
			"pos": Vector3(3.6, 0.0, -10.5),
			"color": Color(0.62, 0.18, 0.22),
			"variant_key": "char_noble_male_parted",
			"role": "student",
			"building_id": "",
			"stance": "fold_arms",
			"facing_target": Vector3(0.0, 0.0, 6.0),
		},
		{
			"id": "npc_student_sera",
			"name": "Student Sera Lin",
			"pos": Vector3(7.4, 0.0, -23.0),
			"color": Color(0.20, 0.36, 0.66),
			"variant_key": "char_wizard_female_long",
			"role": "student",
			"building_id": "",
			"stance": "idle",
			"facing_target": Vector3(0.0, 0.0, -14.0),
		},
		{
			"id": "npc_prof_rowan",
			"name": "Professor Rowan Halstead",
			"pos": Vector3(-5.2, 0.0, -21.5),
			"color": Color(0.20, 0.22, 0.30),
			"variant_key": "char_noble_male_buzzed",
			"role": "faculty",
			"building_id": "",
			"stance": "talking",
			"facing_target": Vector3(0.0, 0.0, -10.0),
		},
		{
			"id": "npc_rival_vex",
			"name": "Rival Vex Marrow",
			"pos": Vector3(-8.6, 0.0, 14.0),
			"color": Color(0.42, 0.20, 0.56),
			"variant_key": "char_vm_masked_jester",
			"role": "rival",
			"building_id": "",
			"stance": "fold_arms",
			"facing_target": Vector3(0.0, 0.0, 6.0),
		},
		{
			"id": "npc_academy_prefect",
			"name": "Academy Prefect Lyra",
			"pos": Vector3(4.4, 0.0, 15.2),
			"color": Color(0.78, 0.60, 0.22),
			"variant_key": "char_vm_elf_officer",
			"role": "prefect",
			"building_id": "",
			"stance": "talking",
			"facing_target": Vector3(0.0, 0.0, 6.0),
		},
		# --- Inside Academy Great Hall & Atrium ---
		{
			"id": "npc_student_corin",
			"name": "Student Corin Vale",
			"pos": Vector3(-11.4, 0.0, -37.2),
			"color": Color(0.62, 0.18, 0.22),
			"variant_key": "char_wizard_male_parted",
			"role": "student",
			"building_id": "academy_great_hall",
			"stance": "idle",
			"facing_target": Vector3(-14.0, 0.0, -39.0),
		},
		{
			"id": "npc_student_naomi",
			"name": "Student Naomi Kestrel",
			"pos": Vector3(-17.4, 0.0, -40.8),
			"color": Color(0.24, 0.44, 0.64),
			"variant_key": "char_noble_female_buns",
			"role": "student",
			"building_id": "academy_great_hall",
			"stance": "fold_arms",
			"facing_target": Vector3(-14.0, 0.0, -39.0),
		},
		# --- Inside Grand Astral Library ---
		{
			"id": "npc_library_scholar",
			"name": "Library Scholar Orpheus",
			"pos": Vector3(13.2, 0.0, -36.8),
			"color": Color(0.24, 0.34, 0.62),
			"variant_key": "char_wizard_male_buzzed",
			"role": "scholar",
			"building_id": "academy_astral_library",
			"stance": "talking",
			"facing_target": Vector3(15.0, 0.0, -37.0),
		},
		{
			"id": "npc_student_tomas",
			"name": "Student Tomas Reed",
			"pos": Vector3(17.2, 0.0, -35.8),
			"color": Color(0.26, 0.50, 0.42),
			"variant_key": "char_ranger_male_parted",
			"role": "student",
			"building_id": "academy_astral_library",
			"stance": "idle",
			"facing_target": Vector3(15.0, 0.0, -37.0),
		},
		# --- Inside Arcane Dueling Cloister ---
		{
			"id": "npc_cloister_duelist",
			"name": "Cloister Duelist Ren",
			"pos": Vector3(-32.2, 0.0, 40.0),
			"color": Color(0.68, 0.24, 0.20),
			"variant_key": "char_knight_male",
			"role": "duelist",
			"building_id": "academy_dueling_cloister",
			"stance": "duel",
			"facing_target": Vector3(-35.8, 0.0, 40.0),
		},
		{
			"id": "npc_student_mira",
			"name": "Student Mira Solis",
			"pos": Vector3(-35.8, 0.0, 40.0),
			"color": Color(0.26, 0.54, 0.78),
			"variant_key": "char_vm_forest_elf",
			"role": "duelist",
			"building_id": "academy_dueling_cloister",
			"stance": "duel",
			"facing_target": Vector3(-32.2, 0.0, 40.0),
		},
		# --- Inside Student Dormitory Wing & Artificer Workshop ---
		{
			"id": "npc_student_devon",
			"name": "Student Devon Ash",
			"pos": Vector3(-36.8, 0.0, -0.8),
			"color": Color(0.46, 0.34, 0.22),
			"variant_key": "char_peasant_male_parted",
			"role": "student",
			"building_id": "academy_dormitory_wing",
			"stance": "idle",
			"facing_target": Vector3(-38.0, 0.0, -2.0),
		},
		{
			"id": "npc_student_hannah",
			"name": "Artificer Apprentice Hannah",
			"pos": Vector3(39.8, 0.0, -19.6),
			"color": Color(0.76, 0.44, 0.20),
			"variant_key": "char_wizard_female_buns",
			"role": "student",
			"building_id": "academy_artificer_workshop",
			"stance": "talking",
			"facing_target": Vector3(41.0, 0.0, -20.0),
		},
		# --- Inside Taros Adventurers' & Ascendants' Guildhall ---
		{
			"id": "npc_guildmaster_voss",
			"name": "Guildmaster Voss",
			"pos": Vector3(-42.2, 0.0, 16.5),
			"color": Color(0.22, 0.34, 0.56),
			"variant_key": "char_vm_blacksmith",
			"role": "guild",
			"building_id": "taros_guildhall",
			"stance": "fold_arms",
			"facing_target": Vector3(0.0, 0.0, 10.0),
		},
		{
			"id": "npc_guild_receptionist",
			"name": "Guild Receptionist Clara",
			"pos": Vector3(-40.4, 0.0, 18.8),
			"color": Color(0.76, 0.58, 0.24),
			"variant_key": "char_vm_golden_oracle",
			"role": "guild",
			"building_id": "taros_guildhall",
			"stance": "talking",
			"facing_target": Vector3(0.0, 0.0, 10.0),
		},
		# --- Inside Harbor Admiralty Guildhall (Vol. V Dawnspire Veteran Ally) ---
		{
			"id": "npc_elena_cross",
			"name": "Quartermaster Elena Cross",
			"pos": Vector3(104.2, 0.0, 18.2),
			"color": Color(0.18, 0.36, 0.56),
			"variant_key": "char_knight_female",
			"role": "veteran",
			"building_id": "admiralty_guildhall_tavern",
			"stance": "fold_arms",
			"facing_target": Vector3(124.0, 0.0, 2.0),
		},
	]


static func spawn_academy_and_guild_npcs(world: Node3D, add_cb: Callable, npcs_array: Array[Dictionary]) -> Array[Dictionary]:
	_spawned_student_npcs.clear()
	var defs: Array[Dictionary] = get_academy_npc_defs()
	var existing_ids: Dictionary = {}
	for ex in npcs_array:
		existing_ids[String(ex.get("id", ""))] = true

	for d in defs:
		var npc_id: String = String(d["id"])
		if existing_ids.has(npc_id):
			continue
		var npc_name: String = String(d["name"])
		var bp: Vector3 = d["pos"] as Vector3
		var face_target: Vector3 = d.get("facing_target", Vector3.ZERO) as Vector3
		var bid: String = String(d.get("building_id", ""))
		var px: float = bp.x
		var pz: float = bp.z
		var gy: float = _sample_ground_y(world, px, pz)
		if not bid.is_empty():
			var binfo := get_accessible_building(bid)
			if not binfo.is_empty():
				var b_center: Vector3 = binfo["center"] as Vector3
				var desired_xz: Vector2 = binfo.get("desired_xz", Vector2(b_center.x, b_center.z)) as Vector2
				var delta_x: float = b_center.x - desired_xz.x
				var delta_z: float = b_center.z - desired_xz.y
				px += delta_x
				pz += delta_z
				face_target.x += delta_x
				face_target.z += delta_z
				gy = b_center.y
		else:
			if gy < 0.0 and Vector2(px, pz).length() >= 24.0:
				var dry_p: Vector2 = _find_dry_land_pos(world, px, pz, 0.85, 1.0, 1.0)
				px = dry_p.x
				pz = dry_p.y
				gy = _sample_ground_y(world, px, pz)
		var wp := Vector3(px, gy, pz)

		var npc := Node3D.new()
		npc.name = npc_id
		npc.position = wp
		var to_target := Vector3(face_target.x - wp.x, 0.0, face_target.z - wp.z)
		if to_target.length_squared() > 0.25:
			npc.rotation.y = atan2(-to_target.x, -to_target.z)

		# Insert into scene tree BEFORE HumanoidAnimator.bind(rig) so frame-0 pose applies cleanly (0 T-poses!)
		add_cb.call(npc)

		var rig := HumanoidRig.new()
		rig.name = "NpcHumanoidRig"
		var variant_key: String = String(d.get("variant_key", ""))
		var adopted: bool = false
		if not variant_key.is_empty():
			adopted = rig.adopt_character_key(variant_key)
		if not adopted:
			adopted = rig.try_adopt_external_glb("res://assets/models/npcs/%s.glb" % npc_id)
		npc.add_child(rig)

		var prof := HumanoidRig.build_randomized_character_profile(npc_id)
		var robe_col: Color = d.get("color", Color(0.28, 0.34, 0.56)) as Color
		rig.apply_appearance({
			"skin": prof.get("skin", Color(0.76, 0.58, 0.44)),
			"hair_color": prof.get("hair_color", Color(0.12, 0.10, 0.14)),
			"hair_style": String(prof.get("hair_style", "Long Mystic")),
			"eye_color": prof.get("eye_color", Color(0.92, 0.76, 0.28)),
			"build": Vector3.ONE,
			"palette": {"coat": robe_col, "accent": Color(0.86, 0.70, 0.30)},
			"headgear": "None",
			"facial_feature": String(prof.get("facial_feature", "None")),
			"race": "Human"
		})

		var anim := HumanoidAnimator.new()
		anim.name = "NpcAnimator"
		npc.add_child(anim)
		anim.bind(rig)

		var stance: String = String(d.get("stance", "idle"))
		var h := absi(npc_id.hash())
		var phase_seed := float(h % 23) * 0.13
		var posed_now: bool = anim.is_ready()
		anim.update(0.08 + phase_seed, {
			"vel_local": Vector3.ZERO,
			"max_speed": 10.0,
			"on_floor": true,
			"is_flying": false,
			"is_crouching": false,
			"is_aiming": stance == "duel",
			"is_seated": false,
			"is_grappling": false,
			"look_yaw": 0.0,
			"look_pitch": 0.0,
			"world": world
		})
		if stance == "duel" and anim.has_method("trigger_parry_guard"):
			anim.trigger_parry_guard()

		var lbl_col := Color(0.84, 0.94, 1.0) if String(d.get("role", "")) == "student" else Color(1.0, 0.92, 0.68)
		var lbl: Label3D = BillboardLabelHelper.create_label("%s [E to Talk]" % npc_name, Vector3(0.0, 2.18, 0.0), "npc", lbl_col)
		npc.add_child(lbl)

		var entry := {
			"id": npc_id,
			"name": npc_name,
			"pos": wp,
			"node": npc,
			"rig": rig,
			"anim": anim,
			"initial_posed": posed_now,
			"phase_seed": phase_seed,
			"role": String(d.get("role", "student")),
			"building_id": bid,
			"variant_key": variant_key,
			"external_model_loaded": rig.is_external_model_loaded(),
		}
		npcs_array.append(entry)
		_spawned_student_npcs.append(entry)
		existing_ids[npc_id] = true

	return get_spawned_student_npcs()


# ---------------------------------------------------------------------------
# Automated Walk-Through Doorway Clearance Verifier
# ---------------------------------------------------------------------------

## Verifies that the doorway-to-interior path (and rear exit if walk_through_rear)
## has ZERO blocking CollisionShape3D boxes across player walk height (y in [0.25, 2.25]m)
## and a clear doorway width >= 2.8m. Optionally also runs live PhysicsDirectSpaceState3D raycasts.
static func verify_doorway_clear(building: Dictionary, space_state: PhysicsDirectSpaceState3D = null) -> Dictionary:
	var bid: String = String(building.get("id", "unknown"))
	var body: Node3D = building.get("node", null) as Node3D
	if body == null or not is_instance_valid(body):
		return {"ok": false, "id": bid, "reason": "Building node missing"}

	var door_w: float = float(building.get("door_width", 0.0))
	var door_h: float = float(building.get("door_height", 0.0))
	var depth: float = float(building.get("depth", 10.0))
	var half_d: float = depth * 0.5
	var open_rear: bool = bool(building.get("walk_through_rear", false))

	if door_w < 2.8 or door_h < 3.6:
		return {"ok": false, "id": bid, "reason": "Doorway too narrow/low (%.2fm x %.2fm)" % [door_w, door_h]}

	# Analytical local-space corridor AABB check against EVERY CollisionShape3D in the building!
	# Player corridor: x in [-1.35, +1.35] (2.7m clear passage), y in [0.25, 2.25], z from front threshold (+half_d + 1.0) into center (0.0)
	var front_corridor := AABB(Vector3(-1.35, 0.25, -0.4), Vector3(2.70, 2.00, half_d + 1.4))
	var rear_corridor := AABB(Vector3(-1.35, 0.25, -(half_d + 1.0)), Vector3(2.70, 2.00, half_d + 1.4))
	var col_count: int = 0

	var stack: Array[Node] = [body]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			col_count += 1
			var cs := cur as CollisionShape3D
			if not cs.disabled and cs.shape is BoxShape3D:
				var bs := cs.shape as BoxShape3D
				# Compute local AABB relative to building root
				var rel_pos: Vector3 = _local_pos_in(cs, body)
				var half_sz: Vector3 = bs.size * 0.5
				var col_aabb := AABB(rel_pos - half_sz, bs.size)
				if col_aabb.intersects(front_corridor):
					return {
						"ok": false,
						"id": bid,
						"reason": "CollisionShape3D at %s blocks front doorway corridor %s" % [str(col_aabb), str(front_corridor)]
					}
				if open_rear and col_aabb.intersects(rear_corridor):
					return {
						"ok": false,
						"id": bid,
						"reason": "CollisionShape3D at %s blocks rear doorway corridor %s" % [str(col_aabb), str(rear_corridor)]
					}
		for ch in cur.get_children():
			stack.append(ch)

	if col_count < 4:
		return {"ok": false, "id": bid, "reason": "Too few CollisionShape3D walls/floor (%d)" % col_count}

	# Optional live physics raycast verification when physics server has synced
	if space_state != null:
		var p_entry: Vector3 = building.get("door_entry_pos", Vector3.ZERO) as Vector3
		var p_inside: Vector3 = building.get("interior_pos", Vector3.ZERO) as Vector3
		var ray_q := PhysicsRayQueryParameters3D.create(p_entry, p_inside)
		var hit: Dictionary = space_state.intersect_ray(ray_q)
		if not hit.is_empty():
			return {"ok": false, "id": bid, "reason": "Physics raycast obstructed between doorway and interior at %s" % str(hit.get("position", Vector3.ZERO))}

	return {"ok": true, "id": bid, "collider_count": col_count, "door_width": door_w, "door_height": door_h}


static func _local_pos_in(node: Node3D, ancestor: Node3D) -> Vector3:
	var p: Vector3 = Vector3.ZERO
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			p = (cur as Node3D).transform * p
		cur = cur.get_parent()
	return p
