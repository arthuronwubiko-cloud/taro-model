class_name WorldDressingHelper
extends RefCounted

## Modular World Dressing, Architecture, Vegetation & HDRI Sky Builder.
## Uses curated CC0 assets (Quaternius Medieval Village, Fantasy RTS, Ruins,
## Ultimate Nature, Pirate Kit, Cars + Poly Haven HDRIs, PBR textures & props)
## unified through ToonMaterialLibrary.

const SKY_SHADER := preload("res://assets/shaders/taros_sky_hdri.gdshader")
const TEX_ROOT := "res://assets/third_party/textures"
const ENV_ROOT := "res://assets/third_party/environment"
const PROP_ROOT := "res://assets/third_party/props"

static var _pbr_mat_cache: Dictionary = {}
static var _extracted_mesh_cache: Dictionary = {}
static var _grass_shader_mat: ShaderMaterial = null

static func clear_cache() -> void:
	_pbr_mat_cache.clear()
	_extracted_mesh_cache.clear()
	_grass_shader_mat = null

static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) or FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func get_pbr_toon_material(tex_prefix: String, uv_scale: float = 6.0, preset: String = "stone", tint: Color = Color.WHITE) -> Material:
	var key := "%s|%.2f|%s|%s" % [tex_prefix, uv_scale, preset, tint.to_html(false)]
	if _pbr_mat_cache.has(key):
		return _pbr_mat_cache[key] as Material
	var opts: Dictionary = {
		"uv_scale": Vector2(uv_scale, uv_scale),
		"outline": false,
		"detail_smoothing": 0.18,
		"normal_strength": 0.42,
	}
	if tint != Color.WHITE:
		opts["albedo_color"] = tint
	var alb := _load_tex("%s/%s_albedo.jpg" % [TEX_ROOT, tex_prefix])
	var nrm := _load_tex("%s/%s_normal.jpg" % [TEX_ROOT, tex_prefix])
	if alb != null:
		opts["albedo_tex"] = alb
	if nrm != null:
		opts["normal_tex"] = nrm
	var mat: ShaderMaterial = ToonMaterialLibrary.create_material(preset, opts)
	_pbr_mat_cache[key] = mat
	return mat

static func build_hdri_sky_material() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SKY_SHADER
	var day_tex := _load_tex("%s/sky_day.hdr" % ENV_ROOT)
	var dawn_tex := _load_tex("%s/sky_dawn.hdr" % ENV_ROOT)
	var night_tex := _load_tex("%s/sky_night.hdr" % ENV_ROOT)
	if day_tex != null:
		sm.set_shader_parameter("sky_day_tex", day_tex)
	if dawn_tex != null:
		sm.set_shader_parameter("sky_dawn_tex", dawn_tex)
	if night_tex != null:
		sm.set_shader_parameter("sky_night_tex", night_tex)
	return sm

static func update_hdri_sky(
	sky_mat: ShaderMaterial,
	daylight: float,
	dawn_factor: float,
	storm_blend: float,
	lightning_flash: float,
	sun_dir: Vector3,
	horizon_col: Color
) -> void:
	if sky_mat == null:
		return
	sky_mat.set_shader_parameter("daylight", clampf(daylight, 0.0, 1.0))
	sky_mat.set_shader_parameter("dawn_factor", clampf(dawn_factor, 0.0, 1.0))
	sky_mat.set_shader_parameter("storm_blend", clampf(storm_blend, 0.0, 1.0))
	sky_mat.set_shader_parameter("lightning_flash", clampf(lightning_flash, 0.0, 1.0))
	sky_mat.set_shader_parameter("sun_dir", sun_dir.normalized() if sun_dir.length_squared() > 0.001 else Vector3(0.3, 0.8, -0.5))
	sky_mat.set_shader_parameter("horizon_tint", horizon_col)

static func _spawn_prop_glb(
	res_path: String,
	pos: Vector3,
	yaw_deg: float,
	scale_mul: float = 1.0,
	preset: String = "building",
	add_box_col: Vector3 = Vector3.ZERO
) -> Node3D:
	var inst := Model3DLoader.load_third_party_glb(res_path)
	if inst == null:
		return null
	ToonMaterialLibrary.apply_to(inst, preset, {"outline": false})
	if add_box_col != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.position = pos
		body.rotation_degrees.y = yaw_deg
		inst.scale = Vector3.ONE * scale_mul
		body.add_child(inst)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = add_box_col
		cs.shape = bx
		cs.position.y = add_box_col.y * 0.5
		body.add_child(cs)
		return body
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scale_mul
	return inst

static func _tag_practical_light(light: OmniLight3D, base_energy: float) -> void:
	if light == null:
		return
	light.light_energy = base_energy
	light.set_meta("base_energy", base_energy)
	light.add_to_group("taros_practical_light")

static func _add_street_lamp(pos: Vector3, yaw_deg: float, add_cb: Callable) -> void:
	var lamp := _spawn_prop_glb("%s/ph_street_lamp.glb" % PROP_ROOT, pos, yaw_deg, 1.0, "prop")
	if lamp == null:
		return
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 3.45, 0.0)
	light.light_color = Color(1.0, 0.84, 0.56)
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(light, 1.55)
	lamp.add_child(light)
	add_cb.call(lamp)

static func build_dawnlight_plaza(world: Node3D, add_cb: Callable) -> void:
	var cobble_mat: Material = OmniSurfaceLibrary.get_preset_material("cobblestone_road", {"primary_albedo": Color(0.50, 0.48, 0.45, 1.0), "uv_or_world_scale": 0.45})
	var curb_mat: Material = OmniSurfaceLibrary.get_preset_material("masonry_stone", {"primary_albedo": Color(0.58, 0.56, 0.52, 1.0), "uv_or_world_scale": 0.36, "state_mud_grime": 0.38})

	# 1. Main Cobblestone Courtyard Disc (flush at Y=0.03 across flat hub radius 17.5m)
	var plaza_body := StaticBody3D.new()
	plaza_body.name = "DawnlightCobblePlaza"
	var disc_mi := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 17.6
	disc_mesh.bottom_radius = 18.0
	disc_mesh.height = 0.24
	disc_mesh.radial_segments = 24
	disc_mi.mesh = disc_mesh
	disc_mi.position.y = -0.09
	disc_mi.material_override = cobble_mat
	plaza_body.add_child(disc_mi)

	# Carved Stone Curb Ring around Plaza Perimeter
	var curb_mi := MeshInstance3D.new()
	var curb_tor := TorusMesh.new()
	curb_tor.inner_radius = 17.2
	curb_tor.outer_radius = 18.0
	curb_tor.rings = 24
	curb_tor.ring_segments = 8
	curb_mi.mesh = curb_tor
	curb_mi.scale = Vector3(1.0, 0.45, 1.0)
	curb_mi.position.y = 0.04
	curb_mi.material_override = curb_mat
	plaza_body.add_child(curb_mi)

	# 4 Radial Cobblestone Walkways extending N/S/E/W to 23.5m
	for rot_y in [0.0, 90.0]:
		var walk_mi := MeshInstance3D.new()
		var walk_box := BoxMesh.new()
		walk_box.size = Vector3(3.8, 0.16, 47.0)
		walk_mi.mesh = walk_box
		walk_mi.position.y = -0.055
		walk_mi.rotation_degrees.y = rot_y
		walk_mi.material_override = get_pbr_toon_material("cobblestone", 8.0, "stone", Color(0.72, 0.70, 0.69))
		plaza_body.add_child(walk_mi)

	var p_col := CollisionShape3D.new()
	var p_cyl := CylinderShape3D.new()
	p_cyl.radius = 18.0
	p_cyl.height = 0.24
	p_col.shape = p_cyl
	p_col.position.y = -0.09
	plaza_body.add_child(p_col)
	add_cb.call(plaza_body)

	# 2. Central Plaza Fountain & Stag Monument at (0, 0, 0)
	var fountain := StaticBody3D.new()
	fountain.name = "DawnlightFountain"
	var rim := MeshInstance3D.new()
	var rtor := TorusMesh.new()
	rtor.inner_radius = 2.05
	rtor.outer_radius = 2.65
	rtor.rings = 16
	rtor.ring_segments = 8
	rim.mesh = rtor
	rim.scale = Vector3(1.0, 0.95, 1.0)
	rim.position.y = 0.34
	rim.material_override = curb_mat
	fountain.add_child(rim)

	var basin_base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 2.45
	bcyl.bottom_radius = 2.65
	bcyl.height = 0.34
	bcyl.radial_segments = 16
	basin_base.mesh = bcyl
	basin_base.position.y = 0.17
	basin_base.material_override = curb_mat
	fountain.add_child(basin_base)

	var water := MeshInstance3D.new()
	var wdisc := CylinderMesh.new()
	wdisc.top_radius = 2.18
	wdisc.bottom_radius = 2.18
	wdisc.height = 0.06
	water.mesh = wdisc
	water.position.y = 0.36
	water.material_override = ToonMaterialLibrary.create_portal_material(Color(0.14, 0.56, 0.86), Color(0.32, 0.82, 0.96), 0.72)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fountain.add_child(water)

	var plinth := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.78
	pcyl.bottom_radius = 0.96
	pcyl.height = 0.95
	plinth.mesh = pcyl
	plinth.position.y = 0.48
	plinth.material_override = curb_mat
	fountain.add_child(plinth)

	var stag := Model3DLoader.load_third_party_glb("%s/q_statue_stag.glb" % ENV_ROOT)
	if stag != null:
		stag.position.y = 0.92
		stag.scale = Vector3.ONE * 0.68
		ToonMaterialLibrary.apply_to(stag, "stone", {"albedo_color": Color(0.76, 0.75, 0.72), "outline": false})
		fountain.add_child(stag)

	var f_light := OmniLight3D.new()
	f_light.position = Vector3(0.0, 2.2, 0.0)
	f_light.light_color = Color(0.45, 0.82, 1.0)
	f_light.omni_range = 10.0
	f_light.shadow_enabled = false
	f_light.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(f_light, 1.15)
	fountain.add_child(f_light)

	var f_col := CollisionShape3D.new()
	var f_cyl := CylinderShape3D.new()
	f_cyl.radius = 2.6
	f_cyl.height = 1.6
	f_col.shape = f_cyl
	f_col.position.y = 0.8
	fountain.add_child(f_col)
	add_cb.call(fountain)

	# 3. Hub Architecture framing the Plaza (Tavern, Archive Tower, Houses, Bell Tower, South Arch)
	var buildings := [
		["%s/q_inn.glb" % ENV_ROOT, Vector3(20.5, 0.0, -3.5), -90.0, 1.0, Vector3(5.6, 5.0, 5.6)],
		["%s/q_tower_house.glb" % ENV_ROOT, Vector3(-16.5, 0.0, 7.5), 110.0, 1.0, Vector3(4.5, 6.0, 4.5)],
		["%s/q_house_2.glb" % ENV_ROOT, Vector3(14.5, 0.0, -14.5), -135.0, 1.0, Vector3(4.6, 5.0, 5.4)],
		["%s/q_house_1.glb" % ENV_ROOT, Vector3(-15.5, 0.0, -14.5), 45.0, 1.0, Vector3(4.4, 5.0, 4.8)],
		["%s/q_bell_tower.glb" % ENV_ROOT, Vector3(-20.0, 0.0, -2.5), 90.0, 1.0, Vector3(3.6, 9.0, 3.6)],
		["%s/q_arch_gothic.glb" % ENV_ROOT, Vector3(0.0, 0.0, 19.2), 0.0, 1.05, Vector3.ZERO],
	]
	for b in buildings:
		var bp: Vector3 = b[1] as Vector3
		bp.y = world.call("get_terrain_height", bp.x, bp.z)
		var bnode := _spawn_prop_glb(String(b[0]), bp, float(b[2]), float(b[3]), "building", b[4] as Vector3)
		if bnode != null:
			add_cb.call(bnode)

	# 4. Market Row & Courtyard Dressing (stalls, cart, benches, crates, barrels, fire pit, flowers)
	var props := [
		["%s/q_market_stand_2.glb" % PROP_ROOT, Vector3(12.2, 0.0, 1.8), -90.0, 1.0, Vector3(1.4, 2.6, 2.6)],
		["%s/q_cart.glb" % PROP_ROOT, Vector3(14.2, 0.0, 10.5), -35.0, 1.0, Vector3(1.4, 1.5, 2.2)],
		["%s/ph_table_chairs.glb" % PROP_ROOT, Vector3(15.2, 0.0, -4.5), 15.0, 1.0, Vector3.ZERO],
		["%s/ph_barrels.glb" % PROP_ROOT, Vector3(16.0, 0.0, -0.5), 35.0, 1.0, Vector3.ZERO],
		["%s/ph_treasure_chest.glb" % PROP_ROOT, Vector3(10.0, 0.0, 8.2), -145.0, 1.0, Vector3.ZERO],
		["%s/ph_crate.glb" % PROP_ROOT, Vector3(9.2, 0.0, 8.8), 22.0, 1.0, Vector3.ZERO],
		["%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(-6.8, 0.0, -10.8), 0.0, 1.0, Vector3.ZERO],
		["%s/q_bench.glb" % PROP_ROOT, Vector3(-4.2, 0.0, 4.2), 45.0, 1.0, Vector3.ZERO],
		["%s/q_bench.glb" % PROP_ROOT, Vector3(4.2, 0.0, 4.2), -45.0, 1.0, Vector3.ZERO],
		["%s/q_bench.glb" % PROP_ROOT, Vector3(-4.2, 0.0, -4.2), 135.0, 1.0, Vector3.ZERO],
		["%s/q_bench.glb" % PROP_ROOT, Vector3(4.2, 0.0, -4.2), -135.0, 1.0, Vector3.ZERO],
		["%s/q_well.glb" % ENV_ROOT, Vector3(-11.5, 0.0, 10.2), 20.0, 1.0, Vector3(1.6, 2.2, 1.6)],
		["%s/q_bush_berries.glb" % ENV_ROOT, Vector3(-3.8, 0.0, 17.5), 10.0, 0.95, Vector3.ZERO],
		["%s/q_bush_berries.glb" % ENV_ROOT, Vector3(3.8, 0.0, 17.5), 80.0, 0.95, Vector3.ZERO],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(-3.0, 0.0, 2.8), 0.0, 1.2, Vector3.ZERO],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(3.0, 0.0, 2.8), 75.0, 1.2, Vector3.ZERO],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(-3.0, 0.0, -2.8), 140.0, 1.2, Vector3.ZERO],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(3.0, 0.0, -2.8), 210.0, 1.2, Vector3.ZERO],
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(-2.6, 0.0, 18.0), 15.0, 0.72, Vector3.ZERO],
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(2.6, 0.0, 18.0), -25.0, 0.72, Vector3.ZERO],
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(11.6, 0.0, 4.2), 60.0, 0.62, Vector3.ZERO],
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(-13.2, 0.0, 8.2), -45.0, 0.62, Vector3.ZERO],
		["%s/ph_lantern.glb" % PROP_ROOT, Vector3(-1.8, 0.0, 16.4), 0.0, 0.9, Vector3.ZERO],
		["%s/ph_lantern.glb" % PROP_ROOT, Vector3(1.8, 0.0, 16.4), 180.0, 0.9, Vector3.ZERO],
	]
	for p in props:
		var pp: Vector3 = p[1] as Vector3
		pp.y = world.call("get_terrain_height", pp.x, pp.z)
		var pnode := _spawn_prop_glb(String(p[0]), pp, float(p[2]), float(p[3]), "prop", p[4] as Vector3)
		if pnode != null:
			add_cb.call(pnode)

	# 5. Street Lamps framing Plaza & South Road
	var lamp_spots := [
		[Vector3(-9.5, 0.0, 12.0), 45.0],
		[Vector3(9.5, 0.0, 12.0), -45.0],
		[Vector3(-12.5, 0.0, -1.5), 90.0],
		[Vector3(12.5, 0.0, -10.5), -135.0],
		[Vector3(-3.2, 0.0, 21.5), 90.0],
		[Vector3(3.2, 0.0, 21.5), -90.0],
	]
	for ls_item in lamp_spots:
		var lp: Vector3 = ls_item[0] as Vector3
		lp.y = world.call("get_terrain_height", lp.x, lp.z)
		_add_street_lamp(lp, float(ls_item[1]), add_cb)

static func build_grapple_watchtower(idx: int, terrain_y: float, pos_xz: Vector2) -> StaticBody3D:
	var tower := StaticBody3D.new()
	tower.name = "GrappleSpire_%d" % idx
	var base_y := maxf(terrain_y, -2.2)
	tower.position = Vector3(pos_xz.x, base_y, pos_xz.y)

	# Stone masonry foundation plinth extending below water/terrain slopes
	var plinth := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(3.8, 4.4, 3.8)
	plinth.mesh = pbox
	plinth.position.y = -1.5
	plinth.material_override = get_pbr_toon_material("stone_wall", 2.5, "stone", Color(0.70, 0.69, 0.68))
	tower.add_child(plinth)

	# Real medieval watchtower GLB — preserve authentic stone/wood/crimson GLB material colors!
	var model_path := "%s/q_watchtower_stone.glb" % ENV_ROOT if (idx % 2 == 0) else "%s/q_watchtower_wood.glb" % ENV_ROOT
	var glb := Model3DLoader.load_third_party_glb(model_path)
	if glb != null:
		glb.position.y = 0.45
		glb.scale = Vector3.ONE * 0.72
		glb.rotation_degrees.y = float(idx) * 45.0
		ToonMaterialLibrary.apply_to(glb, "building", {"outline": false})
		tower.add_child(glb)

	# Soft warm lantern beacon seated inside the tower battlements (~11.4m)
	var beacon := OmniLight3D.new()
	beacon.position.y = 11.4
	beacon.light_color = Color(0.95, 0.84, 0.62)
	beacon.omni_range = 16.0
	beacon.shadow_enabled = false
	beacon.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(beacon, 0.95)
	tower.add_child(beacon)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 14.5, 3.2)
	col.shape = shape
	col.position.y = 7.25
	tower.add_child(col)
	return tower

static func build_harbor_pier_and_lighthouse(world: Node3D, add_cb: Callable) -> void:
	var plank_mat := get_pbr_toon_material("wood_planks", 6.0, "wood")
	var stone_mat := get_pbr_toon_material("stone_wall", 3.5, "stone")

	# Timber Pier with textured wood planks, pilings & harbor props
	var pier := StaticBody3D.new()
	pier.name = "HarborOfDawnPier"
	pier.position = Vector3(138.0, -1.1, 0.0)
	var pmi := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(28.0, 0.6, 8.0)
	pmi.mesh = pbox
	pmi.material_override = plank_mat
	pier.add_child(pmi)

	for px in [-12.0, -4.0, 4.0, 12.0]:
		for pz in [-3.4, 3.4]:
			var piling := MeshInstance3D.new()
			var pcyl := CylinderMesh.new()
			pcyl.top_radius = 0.28
			pcyl.bottom_radius = 0.32
			pcyl.height = 4.6
			piling.mesh = pcyl
			piling.position = Vector3(px, -1.4, pz)
			piling.material_override = plank_mat
			pier.add_child(piling)

	# Timber approach causeway bridging shoreline (x=114) to pier west end (x=125)
	var causeway_mi := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(12.0, 0.5, 6.4)
	causeway_mi.mesh = cbox
	causeway_mi.position = Vector3(-19.5, -0.05, 0.0)
	causeway_mi.material_override = plank_mat
	pier.add_child(causeway_mi)
	for cx_p in [-24.0, -18.0]:
		for cz_p in [-2.6, 2.6]:
			var cpiling := MeshInstance3D.new()
			var cpcyl := CylinderMesh.new()
			cpcyl.top_radius = 0.24
			cpcyl.bottom_radius = 0.28
			cpcyl.height = 4.6
			cpiling.mesh = cpcyl
			cpiling.position = Vector3(cx_p, -1.4, cz_p)
			cpiling.material_override = plank_mat
			pier.add_child(cpiling)
	var ccol := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(12.0, 0.5, 6.4)
	ccol.shape = cs
	ccol.position = Vector3(-19.5, -0.05, 0.0)
	pier.add_child(ccol)

	# Pier pergola & dock crane posts aligned 100% squarely onto the 28m x 8m deck (Y=0.30, X in [-13.5,13.5], Z in [-3.4,3.4])
	var port_glb := _spawn_prop_glb("%s/q_port.glb" % ENV_ROOT, Vector3(-9.2, 0.30, -0.15), 90.0, 0.56, "building")
	if port_glb != null:
		pier.add_child(port_glb)
	var dock_glb := _spawn_prop_glb("%s/q_dock.glb" % ENV_ROOT, Vector3(8.2, 0.30, 0.0), 0.0, 0.85, "prop")
	if dock_glb != null:
		pier.add_child(dock_glb)
	for cx in [-2.4, 4.2]:
		var cannon := _spawn_prop_glb("%s/q_cannon.glb" % PROP_ROOT, Vector3(cx, 0.30, -2.8), 180.0, 1.0, "prop")
		if cannon != null:
			pier.add_child(cannon)
	var anchor := _spawn_prop_glb("%s/q_anchor.glb" % PROP_ROOT, Vector3(11.5, 0.30, -2.2), 25.0, 1.0, "prop")
	if anchor != null:
		pier.add_child(anchor)
	var barrels := _spawn_prop_glb("%s/ph_barrels.glb" % PROP_ROOT, Vector3(-4.0, 0.3, 2.2), 45.0, 1.0, "prop")
	if barrels != null:
		pier.add_child(barrels)
	var lamp := _spawn_prop_glb("%s/ph_street_lamp.glb" % PROP_ROOT, Vector3(0.0, 0.3, -3.2), 0.0, 1.0, "prop")
	if lamp != null:
		var pl := OmniLight3D.new()
		pl.position = Vector3(0.0, 3.4, 0.0)
		pl.light_color = Color(1.0, 0.84, 0.56)
		pl.omni_range = 16.0
		pl.shadow_enabled = false
		pl.light_bake_mode = Light3D.BAKE_DISABLED
		_tag_practical_light(pl, 1.6)
		lamp.add_child(pl)
		pier.add_child(lamp)

	var pcol := CollisionShape3D.new()
	var ps := BoxShape3D.new()
	ps.size = Vector3(28.0, 0.6, 8.0)
	pcol.shape = ps
	pier.add_child(pcol)
	add_cb.call(pier)

	# Coastal Lighthouse Beacon (stone plinth + watchtower + glowing lantern cupola)
	var lh := StaticBody3D.new()
	lh.name = "HarborLighthouse"
	var lhy := float(world.call("get_terrain_height", 122.0, -14.0))
	lh.position = Vector3(122.0, lhy, -14.0)
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 2.6
	bcyl.bottom_radius = 3.2
	bcyl.height = 3.0
	base.mesh = bcyl
	base.position.y = 0.8
	base.material_override = stone_mat
	lh.add_child(base)

	var ltower := _spawn_prop_glb("%s/q_watchtower_stone.glb" % ENV_ROOT, Vector3(0.0, 2.1, 0.0), 0.0, 0.92, "building")
	if ltower != null:
		lh.add_child(ltower)

	var lantern_orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.72
	orb_mesh.height = 1.44
	lantern_orb.mesh = orb_mesh
	lantern_orb.position.y = 17.6
	lantern_orb.material_override = ToonMaterialLibrary.create_material("emissive", {
		"albedo_color": Color(0.98, 0.90, 0.68),
		"emission_color": Color(0.96, 0.86, 0.56),
		"emission_energy": 1.05,
		"outline": false,
	})
	lh.add_child(lantern_orb)

	var beacon := OmniLight3D.new()
	beacon.position.y = 17.8
	beacon.light_color = Color(0.96, 0.88, 0.68)
	beacon.omni_range = 34.0
	beacon.shadow_enabled = false
	beacon.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(beacon, 2.4)
	lh.add_child(beacon)

	var lcol := CollisionShape3D.new()
	var lshape := CylinderShape3D.new()
	lshape.radius = 2.2
	lshape.height = 16.5
	lcol.shape = lshape
	lcol.position.y = 8.25
	lh.add_child(lcol)
	add_cb.call(lh)

static func build_tinkertown_district(world: Node3D, add_cb: Callable) -> void:
	var center_x := 68.0
	var center_z := 54.0
	var y := float(world.call("get_terrain_height", center_x, center_z))

	var spire := StaticBody3D.new()
	spire.name = "TinkertownGrandGearSpire"
	spire.position = Vector3(center_x, y, center_z)

	var mill := _spawn_prop_glb("%s/q_windmill.glb" % ENV_ROOT, Vector3.ZERO, -35.0, 1.35, "building")
	if mill != null:
		spire.add_child(mill)
	var gear_ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 3.2
	tor.outer_radius = 3.9
	gear_ring.mesh = tor
	gear_ring.position.y = 11.5
	gear_ring.material_override = ToonMaterialLibrary.create_material("metal", {"albedo_color": Color(0.84, 0.64, 0.24), "outline": false})
	spire.add_child(gear_ring)

	var scol := CollisionShape3D.new()
	var scyl := CylinderShape3D.new()
	scyl.radius = 2.8
	scyl.height = 16.0
	scol.shape = scyl
	scol.position.y = 8.0
	spire.add_child(scol)

	var lamp := OmniLight3D.new()
	lamp.position.y = 15.5
	lamp.light_color = Color(0.98, 0.80, 0.45)
	lamp.omni_range = 28.0
	lamp.shadow_enabled = false
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(lamp, 2.2)
	spire.add_child(lamp)

	var lbl: Label3D = BillboardLabelHelper.create_label("TINKERTOWN — GRAND GEAR-SPIRE (ACT II)", Vector3(0.0, 18.8, 0.0), "landmark", Color(1.0, 0.86, 0.42))
	spire.add_child(lbl)
	add_cb.call(spire)

	# Dress Tinkertown plaza with workshop houses & clockwork props
	var tt_props := [
		["%s/q_house_3.glb" % ENV_ROOT, Vector3(58.0, 0.0, 56.0), 70.0, 1.0, Vector3(4.0, 4.5, 4.0)],
		["%s/q_house_4.glb" % ENV_ROOT, Vector3(76.5, 0.0, 58.0), -110.0, 1.0, Vector3(3.8, 4.0, 4.0)],
		["%s/q_cart.glb" % PROP_ROOT, Vector3(64.5, 0.0, 48.0), 40.0, 1.0, Vector3.ZERO],
	]
	for tp in tt_props:
		var pos: Vector3 = tp[1] as Vector3
		pos.y = float(world.call("get_terrain_height", pos.x, pos.z))
		var node := _spawn_prop_glb(String(tp[0]), pos, float(tp[2]), float(tp[3]), "building", tp[4] as Vector3)
		if node != null:
			add_cb.call(node)
	_add_street_lamp(Vector3(62.0, float(world.call("get_terrain_height", 62.0, 52.0)), 52.0), 0.0, add_cb)
	_add_street_lamp(Vector3(73.0, float(world.call("get_terrain_height", 73.0, 56.0)), 56.0), 180.0, add_cb)

static func spawn_nature_prop(kind: String, pos: Vector3, sc: float, yaw: float, frosted: bool = false) -> Node3D:
	var path := ""
	var preset := "foliage"
	var scale_mul := sc
	match kind:
		"pine":
			path = "%s/q_tree_pine_snow_1.glb" % ENV_ROOT if frosted else ("%s/q_tree_pine_1.glb" % ENV_ROOT if int(absf(pos.x + pos.z)) % 2 == 0 else "%s/q_tree_pine_3.glb" % ENV_ROOT)
			scale_mul = sc * 0.95
		"oak":
			var pick := int(absf(pos.x * 3.0 + pos.z)) % 3
			path = "%s/q_tree_common_1.glb" % ENV_ROOT if pick == 0 else ("%s/q_tree_common_3.glb" % ENV_ROOT if pick == 1 else "%s/q_tree_birch_1.glb" % ENV_ROOT)
			scale_mul = sc * 0.92
		"palm":
			path = "%s/q_tree_palm_1.glb" % ENV_ROOT
		"cactus":
			path = "%s/q_cactus_1.glb" % ENV_ROOT
		"bush":
			path = "%s/q_bush_berries.glb" % ENV_ROOT if int(absf(pos.x)) % 2 == 0 else "%s/q_bush_1.glb" % ENV_ROOT
		"rock":
			path = "%s/q_rock_moss_1.glb" % ENV_ROOT if int(absf(pos.x + pos.z)) % 2 == 0 else "%s/q_rock_1.glb" % ENV_ROOT
			preset = "stone"
	if path.is_empty():
		return null
	var node := Model3DLoader.load_third_party_glb(path)
	if node == null:
		return null
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_mul
	ToonMaterialLibrary.apply_to(node, preset, {"outline": false})
	return node

static func build_ore_vein_node(pos: Vector3, ore_idx: int, sc: float, col: Color, emit: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = float(ore_idx) * 0.9
	root.scale = Vector3.ONE * sc

	var rock := Model3DLoader.load_third_party_glb("%s/q_rock_1.glb" % ENV_ROOT)
	if rock != null:
		rock.scale = Vector3(0.85, 0.65, 0.85)
		ToonMaterialLibrary.apply_to(rock, "stone", {"outline": false})
		root.add_child(rock)

	var shard_mat := ToonMaterialLibrary.create_material("crystal", {
		"albedo_color": col,
		"emission_color": emit,
		"emission_energy": 0.68,
		"outline": false,
	})
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.32, 0.95, 0.32)
	var offsets := [
		[Vector3(0.0, 0.72, 0.0), Vector3(0.08, 0.2, -0.05), 1.0],
		[Vector3(0.28, 0.56, 0.16), Vector3(0.35, 1.1, -0.25), 0.72],
		[Vector3(-0.24, 0.52, -0.18), Vector3(-0.30, 2.2, 0.28), 0.68],
	]
	for sp in offsets:
		var sh := MeshInstance3D.new()
		sh.mesh = shard_mesh
		sh.position = sp[0] as Vector3
		sh.rotation = sp[1] as Vector3
		sh.scale = Vector3.ONE * float(sp[2])
		sh.material_override = shard_mat
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sh)
	return root

static func _get_extracted_mesh(glb_path: String) -> Mesh:
	if _extracted_mesh_cache.has(glb_path):
		return _extracted_mesh_cache[glb_path] as Mesh
	var inst := Model3DLoader.load_third_party_glb(glb_path)
	if inst != null:
		var found := _find_first_mesh(inst)
		if found != null:
			_extracted_mesh_cache[glb_path] = found
			NodeUtils.clear_meshes_recursive(inst)
			inst.free()
			return found
		NodeUtils.clear_meshes_recursive(inst)
		inst.free()
	return null

static func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for c in node.get_children():
		var m := _find_first_mesh(c)
		if m != null:
			return m
	return null

static func _get_grass_shader_mat() -> ShaderMaterial:
	if _grass_shader_mat != null:
		return _grass_shader_mat
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.12;
uniform float fade_start : hint_range(10.0, 60.0) = 32.0;
uniform float fade_end : hint_range(15.0, 80.0) = 50.0;
varying vec3 v_world_pos;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_factor = clamp(VERTEX.y, 0.0, 1.0);
	float sway = sin(TIME * 2.1 + wpos.x * 0.65 + wpos.z * 0.52) * wind_strength * h_factor;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float alpha = 1.0 - smoothstep(fade_start, fade_end, dist);
	if (alpha < 0.06) {
		discard;
	}
	ALBEDO = max(COLOR.rgb, vec3(0.0706, 0.0784, 0.1020));
	ROUGHNESS = 0.82;
	ALPHA = alpha;
}"""
	_grass_shader_mat = ShaderMaterial.new()
	_grass_shader_mat.shader = sh
	return _grass_shader_mat

static func add_multimesh_ground_cover(
	world: Node,
	chunk_root: Node3D,
	coord: Vector2i,
	origin_x: float,
	origin_z: float,
	center_x: float,
	center_z: float,
	chunk_size: float,
	lod: int,
	is_8gb: bool,
	biome: String,
	base_col: Color,
	fallback_grass_mesh: Mesh,
	fallback_pebble_mesh: Mesh
) -> void:
	if lod >= 2 or Vector2(center_x, center_z).length() < 25.0:
		return
	var use_pebbles := biome in ["Sunscorch Desert", "Crimson Canyons", "Obsidian Ashlands", "Skyreach Peaks", "Frostpeak Tundra", "Starfall Plateau"]
	var target_count: int = 38 if (is_8gb or lod == 1) else 88

	var grass_mesh: Mesh = _get_extracted_mesh("%s/q_grass.glb" % ENV_ROOT)
	var flower_mesh: Mesh = _get_extracted_mesh("%s/q_flowers.glb" % ENV_ROOT)
	var main_mesh: Mesh = fallback_pebble_mesh if use_pebbles else (grass_mesh if grass_mesh != null else fallback_grass_mesh)
	if main_mesh == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int((int(world.get("world_seed")) * 1103515245) ^ (coord.x * 19349663) ^ (coord.y * 83492791))
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var flower_transforms: Array[Transform3D] = []
	var flower_colors: Array[Color] = []
	var has_flowers := (not use_pebbles) and (flower_mesh != null) and (lod == 0) and biome in ["Verdant Heartlands", "Emerald Whisperwoods", "Azure Coast & Sea"]

	for _i in range(target_count):
		var gx := origin_x + rng.randf_range(0.6, chunk_size - 0.6)
		var gz := origin_z + rng.randf_range(0.6, chunk_size - 0.6)
		if Vector2(gx, gz).length() < 25.0:
			continue
		if gx >= 10.0 and gx <= 33.0 and gz >= 40.0 and gz <= 56.0:
			continue
		var gy := float(world.call("get_terrain_height", gx, gz))
		if gy < -0.5:
			continue
		if world.has_method("is_position_inside_building"):
			var bhit: Dictionary = world.call("is_position_inside_building", Vector3(gx, gy + 1.0, gz), 4.5) as Dictionary
			if not bhit.is_empty():
				continue
		var n: Vector3 = world.call("get_terrain_normal", gx, gz)
		if n.y < 0.72:
			continue
		var sc := rng.randf_range(0.75, 1.35)
		if biome == "Mirrorlake Marshes":
			sc *= 1.3
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc))
		if has_flowers and rng.randf() < 0.18:
			flower_transforms.append(Transform3D(b, Vector3(gx, gy, gz)))
			var fpal := [Color(0.95, 0.85, 0.35), Color(0.92, 0.52, 0.68), Color(0.68, 0.78, 0.98)]
			flower_colors.append(fpal[rng.randi() % fpal.size()])
		else:
			transforms.append(Transform3D(b, Vector3(gx, gy, gz)))
			var tint := base_col.lightened(rng.randf_range(0.06, 0.22)) if not use_pebbles else base_col.darkened(rng.randf_range(0.05, 0.18))
			colors.append(Color(maxf(tint.r, 0.0706), maxf(tint.g, 0.0784), maxf(tint.b, 0.1020), 1.0))

	var gc_mat := _get_grass_shader_mat()
	if not transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = main_mesh
		mm.instance_count = transforms.size()
		for idx in range(transforms.size()):
			mm.set_instance_transform(idx, transforms[idx])
			mm.set_instance_color(idx, colors[idx])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = gc_mat
		mmi.visibility_range_end = 52.0
		mmi.visibility_range_end_margin = 8.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_root.add_child(mmi)

	if not flower_transforms.is_empty() and flower_mesh != null:
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_colors = false
		fmm.mesh = flower_mesh
		fmm.instance_count = flower_transforms.size()
		for idx in range(flower_transforms.size()):
			fmm.set_instance_transform(idx, flower_transforms[idx])
		var fmmi := MultiMeshInstance3D.new()
		fmmi.multimesh = fmm
		fmmi.visibility_range_end = 44.0
		fmmi.visibility_range_end_margin = 6.0
		fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_root.add_child(fmmi)

static func build_odyssey_sanctuary(world: Node3D, add_cb: Callable, origin: Vector3 = Vector3(240.0, 0.0, -90.0)) -> StaticBody3D:
	# Mythic Odyssey Expansion Island — terraced marble temple ruins & ancient guardian statue
	# built strictly from already-recorded CC0 assets (zero extra unrecorded files).
	var island := StaticBody3D.new()
	island.name = "Odyssey_Sanctuary"
	island.position = origin

	var stone_base_mat := get_pbr_toon_material("stone_wall", 4.5, "stone", Color(0.62, 0.64, 0.66))
	var marble_mat := get_pbr_toon_material("stone_wall", 3.5, "stone", Color(0.88, 0.86, 0.81))
	var trim_marble_mat := get_pbr_toon_material("cobblestone", 5.0, "stone", Color(0.84, 0.82, 0.77))

	# 1. Natural coastal bedrock shelf anchored below ocean floor
	var base := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 25.0
	base_cyl.bottom_radius = 29.5
	base_cyl.height = 6.0
	base_cyl.radial_segments = 24
	base.mesh = base_cyl
	base.position.y = -2.2
	base.material_override = stone_base_mat
	island.add_child(base)

	var base_col := CollisionShape3D.new()
	var base_shape := CylinderShape3D.new()
	base_shape.radius = 25.0
	base_shape.height = 6.0
	base_col.shape = base_shape
	base_col.position.y = -2.2
	island.add_child(base_col)

	# 2. Stepped ivory-marble temple dais
	var dais := MeshInstance3D.new()
	var dais_cyl := CylinderMesh.new()
	dais_cyl.top_radius = 16.5
	dais_cyl.bottom_radius = 18.0
	dais_cyl.height = 1.6
	dais_cyl.radial_segments = 24
	dais.mesh = dais_cyl
	dais.position.y = 1.2
	dais.material_override = trim_marble_mat
	island.add_child(dais)

	var dais_col := CollisionShape3D.new()
	var dais_shape := CylinderShape3D.new()
	dais_shape.radius = 16.5
	dais_shape.height = 1.6
	dais_col.shape = dais_shape
	dais_col.position.y = 1.2
	island.add_child(dais_col)

	# West-facing marble entry staircase leading up from boat mooring side
	for si in range(3):
		var step := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(2.4 + float(2 - si) * 1.1, 0.45, 6.2)
		step.mesh = sbox
		step.position = Vector3(-16.8 - float(2 - si) * 0.9, 0.8 + float(si) * 0.42, 0.0)
		step.material_override = marble_mat
		island.add_child(step)

	# 3. Peristyle marble colonnade (10 round columns with subtle ancient ruin variation)
	for ci in range(10):
		var ang := float(ci) * TAU / 10.0
		# Leave west entry sightline open
		if absf(wrapf(ang - PI, -PI, PI)) < 0.38:
			continue
		var col_pos := Vector3(cos(ang) * 13.6, 2.0, sin(ang) * 13.6)
		var col_h := 1.15 if (ci % 4 != 2) else 0.72
		var col_glb := _spawn_prop_glb("%s/q_column_round.glb" % ENV_ROOT, col_pos, rad_to_deg(ang), col_h, "building")
		if col_glb != null:
			island.add_child(col_glb)

	# 4. Central sanctuary pavilion + ancient stag guardian statue on pedestal
	var gazebo := _spawn_prop_glb("%s/q_gazebo.glb" % ENV_ROOT, Vector3(0.0, 2.0, 0.0), 0.0, 1.35, "building")
	if gazebo != null:
		island.add_child(gazebo)

	var ped := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 1.65
	pcyl.bottom_radius = 2.0
	pcyl.height = 1.1
	ped.mesh = pcyl
	ped.position = Vector3(0.0, 2.55, 0.0)
	ped.material_override = marble_mat
	island.add_child(ped)

	var guardian := _spawn_prop_glb("%s/q_statue_stag.glb" % ENV_ROOT, Vector3(0.0, 3.1, 0.0), -90.0, 1.25, "building")
	if guardian != null:
		island.add_child(guardian)

	# 5. Eastern temple arch portal overlook with swirling anime portal vortex
	var arch := _spawn_prop_glb("%s/q_arch_gothic.glb" % ENV_ROOT, Vector3(11.2, 2.0, 0.0), 90.0, 1.35, "building")
	if arch != null:
		island.add_child(arch)
	var vortex := MeshInstance3D.new()
	vortex.name = "OdysseyPortalVortex"
	var qm := QuadMesh.new()
	qm.size = Vector2(3.6, 5.2)
	vortex.mesh = qm
	vortex.position = Vector3(11.2, 4.9, 0.0)
	vortex.rotation_degrees.y = -90.0
	vortex.material_override = ToonMaterialLibrary.create_portal_material(Color(0.18, 0.62, 0.96), Color(0.76, 0.56, 1.0), 1.05)
	island.add_child(vortex)

	# 6. Classical amphora vases, coastal palms, mossy boulders & warm braziers
	var dressings := [
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(-14.6, 2.0, -4.2), 18.0, 0.95, "prop"],
		["%s/pm_vase_large.glb" % PROP_ROOT, Vector3(-14.6, 2.0, 4.2), -24.0, 0.95, "prop"],
		["%s/q_tree_palm_1.glb" % ENV_ROOT, Vector3(-12.5, 0.8, -17.5), 25.0, 1.15, "foliage"],
		["%s/q_tree_palm_1.glb" % ENV_ROOT, Vector3(14.5, 0.8, -15.5), 140.0, 1.25, "foliage"],
		["%s/q_tree_palm_1.glb" % ENV_ROOT, Vector3(12.0, 0.8, 17.0), -60.0, 1.10, "foliage"],
		["%s/q_tree_palm_1.glb" % ENV_ROOT, Vector3(-10.5, 0.8, 18.2), 75.0, 1.20, "foliage"],
		["%s/q_rock_moss_1.glb" % ENV_ROOT, Vector3(-19.5, 0.6, -12.0), 40.0, 1.55, "rock"],
		["%s/q_rock_moss_1.glb" % ENV_ROOT, Vector3(18.5, 0.6, 10.5), 120.0, 1.45, "rock"],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(-5.0, 2.0, -4.8), 10.0, 1.35, "foliage"],
		["%s/q_flowers.glb" % ENV_ROOT, Vector3(-5.0, 2.0, 4.8), 95.0, 1.35, "foliage"],
	]
	for d in dressings:
		var dnode := _spawn_prop_glb(String(d[0]), d[1] as Vector3, float(d[2]), float(d[3]), String(d[4]))
		if dnode != null:
			island.add_child(dnode)

	for bz in [-5.8, 5.8]:
		var brazier := _spawn_prop_glb("%s/ph_fire_pit.glb" % PROP_ROOT, Vector3(-9.5, 2.0, bz), 0.0, 1.1, "prop")
		if brazier != null:
			var bl := OmniLight3D.new()
			bl.position = Vector3(0.0, 1.6, 0.0)
			bl.light_color = Color(1.0, 0.82, 0.48)
			bl.omni_range = 18.0
			bl.shadow_enabled = false
			bl.light_bake_mode = Light3D.BAKE_DISABLED
			_tag_practical_light(bl, 1.65)
			brazier.add_child(bl)
			island.add_child(brazier)

	var lbl: Label3D = BillboardLabelHelper.create_label("ODYSSEY SANCTUARY — ANCIENT TEMPLE RUINS", Vector3(0.0, 10.2, 0.0), "landmark", Color(0.95, 0.90, 0.72))
	island.add_child(lbl)

	add_cb.call(island)
	return island

static func build_natural_cave(cave_def: Dictionary, add_cb: Callable) -> StaticBody3D:
	var cave_id := String(cave_def.get("id", "cave_0"))
	var cave_name := String(cave_def.get("name", "Crystal Grotto"))
	var origin: Vector3 = cave_def.get("position", Vector3.ZERO) as Vector3
	var radius := clampf(float(cave_def.get("radius", 9.0)), 6.0, 14.0)
	var ore_tier := String(cave_def.get("ore_tier", "Spirit Crystal"))
	var yaw_rad := float(cave_def.get("yaw_rad", 0.0))

	var cave := StaticBody3D.new()
	cave.name = "NaturalCave_%s" % cave_id
	cave.position = origin
	cave.rotation.y = yaw_rad

	var rock_mat: Material = OmniSurfaceLibrary.get_preset_material("biome_cliff_moss", {"primary_albedo": Color(0.40, 0.42, 0.46, 1.0), "state_wetness": 0.42})
	var dark_rock_mat: Material = OmniSurfaceLibrary.get_preset_material("biome_ash", {"primary_albedo": Color(0.26, 0.28, 0.32, 1.0), "state_wetness": 0.55})

	# 1. Grounded natural rock floor disc with 6m deep bedrock skirt (zero floating on slopes)
	var floor_mi := MeshInstance3D.new()
	var fcyl := CylinderMesh.new()
	fcyl.top_radius = radius
	fcyl.bottom_radius = radius + 3.2
	fcyl.height = 6.0
	fcyl.radial_segments = 16
	floor_mi.mesh = fcyl
	floor_mi.position = Vector3(0.0, -2.95, 0.0)
	floor_mi.material_override = dark_rock_mat
	cave.add_child(floor_mi)

	var fcol := CollisionShape3D.new()
	var fshape := CylinderShape3D.new()
	fshape.radius = radius
	fshape.height = 6.0
	fcol.shape = fshape
	fcol.position = Vector3(0.0, -2.95, 0.0)
	cave.add_child(fcol)

	# 2. Vaulted organic rock arch dome surrounding chamber (open front entrance facing -Z)
	var arch_segments := 7
	for si in range(arch_segments):
		var t := float(si) / float(arch_segments - 1)
		var ang := lerpf(0.32, PI - 0.32, t)
		var pillar_x := cos(ang) * (radius * 0.92)
		var pillar_z := sin(ang) * (radius * 0.85)
		var rib := MeshInstance3D.new()
		var rcaps := SphereMesh.new()
		rcaps.radius = radius * 0.48
		rcaps.height = radius * 0.96
		rcaps.radial_segments = 10
		rcaps.rings = 6
		rib.mesh = rcaps
		rib.position = Vector3(pillar_x, radius * 0.24, pillar_z)
		rib.scale = Vector3(1.18, 1.02, 1.08)
		rib.material_override = rock_mat if (si % 2 == 0) else dark_rock_mat
		cave.add_child(rib)

	# Overhead cavern roof cap leaving front doorway open
	var roof := MeshInstance3D.new()
	var rmesh := SphereMesh.new()
	rmesh.radius = radius * 0.98
	rmesh.height = radius * 0.96
	rmesh.radial_segments = 12
	rmesh.rings = 6
	roof.mesh = rmesh
	roof.position = Vector3(0.0, radius * 0.62, radius * 0.18)
	roof.scale = Vector3(1.08, 0.48, 0.95)
	roof.material_override = dark_rock_mat
	cave.add_child(roof)

	# 3. Natural rock archway boulders framing the entrance + hillside blend
	for side in [-1.0, 1.0]:
		var bglb := _spawn_prop_glb("%s/q_rock_moss_1.glb" % ENV_ROOT, Vector3(side * (radius * 0.62), 0.0, -radius * 0.62), side * 42.0, 1.65, "rock")
		if bglb != null:
			cave.add_child(bglb)
		var bcol := _spawn_prop_glb("%s/q_rock_1.glb" % ENV_ROOT, Vector3(side * (radius * 0.78), 0.0, -radius * 0.15), side * 120.0, 1.45, "rock")
		if bcol != null:
			cave.add_child(bcol)

	# 4. Stalactites hanging from vault ceiling & stalagmites on edges
	for st in range(5):
		var st_ang := float(st) * 1.25 + 0.4
		var st_r := radius * 0.48
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.04
		cm.height = 1.6 + float(st % 3) * 0.45
		cm.radial_segments = 6
		cone.mesh = cm
		cone.position = Vector3(cos(st_ang) * st_r, radius * 0.68 - cm.height * 0.3, sin(st_ang) * st_r * 0.8 + 0.8)
		cone.material_override = rock_mat
		cave.add_child(cone)

	# 5. Glowing crystal ore veins grounded inside the cavern floor
	var ore_tint := Color(0.28, 0.88, 1.0)
	var ore_glb_path := "%s/ores/pm-crystal-crossroads__Crystal_Cluster.glb" % PROP_ROOT
	if ore_tier == "Astral Geode":
		ore_tint = Color(0.72, 0.40, 1.0)
		ore_glb_path = "%s/ores/pm-crystal-crossroads__Crystal_ClusterSurrounded.glb" % PROP_ROOT
	elif ore_tier == "Obsidian":
		ore_tint = Color(0.92, 0.38, 0.16)
		ore_glb_path = "%s/ores/pm-crystal-crossroads__Crystal_Small_02.glb" % PROP_ROOT
	elif ore_tier == "Sun-Gold":
		ore_tint = Color(1.0, 0.82, 0.26)
		ore_glb_path = "%s/ores/pm-crystal-crossroads__Crystal_Small_01.glb" % PROP_ROOT

	var ore_mat := ToonMaterialLibrary.create_material("crystal", {
		"albedo_color": ore_tint,
		"emission_color": ore_tint,
		"emission_energy": 0.92,
		"outline": false,
	})

	var ore_positions := [
		Vector3(-radius * 0.46, 0.0, radius * 0.24),
		Vector3(radius * 0.44, 0.0, radius * 0.28),
		Vector3(0.0, 0.0, radius * 0.58),
	]
	for oi in range(ore_positions.size()):
		var oglb := Model3DLoader.load_third_party_glb(ore_glb_path)
		if oglb != null:
			var raw_box := Model3DLoader.get_model_aabb(oglb)
			var target_h := 1.52 if oi == 2 else 1.28
			var norm_s := target_h / maxf(raw_box.size.y, 0.25)
			oglb.scale = Vector3.ONE * norm_s
			oglb.rotation_degrees.y = float(oi) * 95.0
			var center_xz := Vector3(raw_box.get_center().x, raw_box.position.y, raw_box.get_center().z)
			oglb.position = ore_positions[oi] - (oglb.basis * center_xz) - Vector3(0.0, 0.06, 0.0)
			for child in oglb.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				mi.material_override = ore_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cave.add_child(oglb)

	# 6. Treasure chest tucked at the back of the cave
	var chest := _spawn_prop_glb("%s/ph_treasure_chest.glb" % PROP_ROOT, Vector3(0.0, 0.05, radius * 0.34), 180.0, 1.0, "prop")
	if chest != null:
		cave.add_child(chest)

	# 7. Dim atmospheric interior light (shadow_enabled = false for 8GB perf budget)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, radius * 0.42, radius * 0.12)
	light.light_color = ore_tint.lerp(Color(0.95, 0.88, 0.76), 0.35)
	light.light_energy = 1.45
	light.omni_range = radius * 1.85
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED
	_tag_practical_light(light, 1.45)
	cave.add_child(light)

	var lbl: Label3D = BillboardLabelHelper.create_label("%s (%s)" % [cave_name, ore_tier], Vector3(0.0, radius * 0.85, -radius * 0.55), "landmark", ore_tint.lightened(0.2))
	cave.add_child(lbl)

	add_cb.call(cave)
	return cave


static func _lm_std_mat(albedo: Color, rough: float = 0.80, metal: float = 0.0, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	if emit_energy > 0.001:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	return mat


static func _lm_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _lm_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, segs: int = 10, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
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


static func _lm_col_box(parent: StaticBody3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	parent.add_child(cs)
	return cs


static func build_biome_landmark(
	kind: String,
	pos: Vector3,
	yaw_rad: float,
	accent: Color,
	add_cb: Callable
) -> Node3D:
	var norm_kind: String = kind.strip_edges().to_lower()
	if norm_kind != "ruin_arch" and norm_kind != "rune_monolith" and norm_kind != "trail_waymarker":
		norm_kind = "trail_waymarker"

	var landmark := StaticBody3D.new()
	landmark.name = "BiomeLandmark_%s" % norm_kind
	landmark.position = pos
	landmark.rotation.y = yaw_rad
	landmark.set_meta("landmark_kind", norm_kind)
	landmark.set_meta("world_pos", pos)

	var stone_mat: Material = OmniSurfaceLibrary.get_preset_material("masonry_stone", {"primary_albedo": Color(0.62, 0.59, 0.54, 1.0), "state_mud_grime": 0.42})
	var dark_stone_mat: Material = OmniSurfaceLibrary.get_preset_material("arcane_rune_corrupted" if norm_kind == "rune_monolith" else "biome_cliff_moss", {"primary_albedo": Color(0.36, 0.35, 0.38, 1.0), "edge_or_vein_emission": accent.lightened(0.20), "state_vein_glow": 0.75 if norm_kind == "rune_monolith" else 0.0})
	var moss_mat: Material = OmniSurfaceLibrary.get_preset_material("biome_grass", {"primary_albedo": Color(0.28, 0.46, 0.24, 1.0)})
	var oak_mat: Material = OmniSurfaceLibrary.get_preset_material("tree_bark", {"primary_albedo": Color(0.42, 0.29, 0.18, 1.0)})
	var iron_mat: Material = OmniSurfaceLibrary.get_preset_material("cast_iron", {"primary_albedo": Color(0.28, 0.29, 0.32, 1.0)})
	var brass_mat: Material = OmniSurfaceLibrary.get_preset_material("brass_clockwork", {"primary_albedo": Color(0.86, 0.68, 0.30, 1.0)})
	var lantern_glow := _lm_std_mat(Color(1.0, 0.86, 0.48), 0.18, 0.0, Color(1.0, 0.78, 0.36), 1.55)
	var accent_glow: Material = OmniSurfaceLibrary.get_preset_material("arcane_crystal_gold", {"primary_albedo": accent.lightened(0.25), "edge_or_vein_emission": accent.lightened(0.18), "emission_hdr_energy": 2.8, "state_vein_glow": 0.88})
	var cloth_mat: Material = OmniSurfaceLibrary.get_preset_material("character_cloth", {"primary_albedo": accent.lerp(Color(0.68, 0.18, 0.20), 0.35)})

	match norm_kind:
		"ruin_arch":
			# Twin moss-draped stone pillars grounded deeply into terrain + broken carved stone lintel + hanging lantern
			for side in [-1.0, 1.0]:
				var px: float = side * 2.45
				var tag: String = "L" if side < 0.0 else "R"
				_lm_box(landmark, "RuinPlinth_%s" % tag, Vector3(1.55, 3.6, 1.55), Vector3(px, -1.35, 0.0), dark_stone_mat)
				_lm_cyl(landmark, "RuinPillar_%s" % tag, 0.46, 0.56, 5.2, Vector3(px, 3.05, 0.0), stone_mat, 10)
				_lm_box(landmark, "RuinCapital_%s" % tag, Vector3(1.42, 0.42, 1.42), Vector3(px, 5.75, 0.0), stone_mat)
				_lm_col_box(landmark, Vector3(1.25, 5.8, 1.25), Vector3(px, 2.9, 0.0))
				# Moss drapes cascading along weathered masonry
				_lm_box(landmark, "MossDrape_%s_Top" % tag, Vector3(0.88, 0.48, 1.48), Vector3(px, 5.45, 0.0), moss_mat, Vector3(0.0, 0.0, side * 8.0))
				_lm_box(landmark, "MossDrape_%s_Side" % tag, Vector3(0.24, 1.65, 0.62), Vector3(px + side * 0.48, 3.85, 0.18), moss_mat)
			# Broken stone lintel spanning left-to-center + weathered fractured right shoulder
			_lm_box(landmark, "BrokenLintel", Vector3(4.3, 0.68, 1.15), Vector3(-0.65, 6.26, 0.0), stone_mat, Vector3(0.0, 0.0, -4.0))
			_lm_box(landmark, "BrokenVoussoirR", Vector3(1.85, 0.62, 1.10), Vector3(2.05, 6.18, 0.0), stone_mat, Vector3(0.0, 0.0, 14.0))
			_lm_box(landmark, "MossDrape_Lintel", Vector3(2.2, 0.24, 1.18), Vector3(-0.9, 6.62, 0.0), moss_mat)
			# Hanging brass chain lantern suspended cleanly under lintel
			var lantern := Node3D.new()
			lantern.name = "HangingLantern"
			lantern.position = Vector3(-0.15, 5.15, 0.0)
			landmark.add_child(lantern)
			_lm_cyl(lantern, "LanternChain", 0.035, 0.035, 0.85, Vector3(0.0, 0.42, 0.0), iron_mat, 6)
			_lm_cyl(lantern, "LanternCap", 0.06, 0.24, 0.18, Vector3(0.0, -0.02, 0.0), brass_mat, 6)
			_lm_cyl(lantern, "LanternGlass", 0.16, 0.14, 0.34, Vector3(0.0, -0.26, 0.0), lantern_glow, 6)
			_lm_cyl(lantern, "LanternBase", 0.18, 0.12, 0.08, Vector3(0.0, -0.46, 0.0), brass_mat, 6)
			var arch_light := OmniLight3D.new()
			arch_light.position = Vector3(0.0, -0.35, 0.0)
			arch_light.light_color = Color(1.0, 0.82, 0.46)
			arch_light.omni_range = 13.0
			arch_light.shadow_enabled = false
			arch_light.light_bake_mode = Light3D.BAKE_DISABLED
			_tag_practical_light(arch_light, 1.35)
			lantern.add_child(arch_light)

		"rune_monolith":
			# Stepped stone altar dais grounded -3.0m into slopes + tall carved central obelisk + 4 standing rune stones
			_lm_cyl(landmark, "BaseAltarSkirt", 3.4, 4.1, 3.4, Vector3(0.0, -1.45, 0.0), dark_stone_mat, 12)
			_lm_cyl(landmark, "BaseAltar", 2.6, 2.9, 0.48, Vector3(0.0, 0.48, 0.0), stone_mat, 12)
			_lm_col_box(landmark, Vector3(2.2, 6.2, 2.2), Vector3(0.0, 3.1, 0.0))

			# Central carved obelisk with glowing sigil bands & tapered crown
			_lm_cyl(landmark, "CentralObelisk", 0.48, 0.84, 5.8, Vector3(0.0, 3.55, 0.0), dark_stone_mat, 6)
			_lm_cyl(landmark, "ObeliskPyramidion", 0.04, 0.48, 0.95, Vector3(0.0, 6.90, 0.0), stone_mat, 6)
			for bi in range(3):
				var by: float = 2.0 + float(bi) * 1.45
				var rad: float = lerpf(0.76, 0.56, float(bi) / 2.0)
				_lm_cyl(landmark, "RuneSigilBand_%d" % bi, rad, rad, 0.16, Vector3(0.0, by, 0.0), accent_glow, 6)

			# Ring of 4 angled outer monolith stones encircling the altar
			for mi in range(4):
				var ang: float = float(mi) * TAU / 4.0 + 0.42
				var mx: float = cos(ang) * 2.55
				var mz: float = sin(ang) * 2.55
				var mh: float = 2.8 + float(mi % 2) * 0.75
				_lm_box(landmark, "MonolithStone_%d" % mi, Vector3(0.62, mh, 0.46), Vector3(mx, mh * 0.5 + 0.25, mz), stone_mat, Vector3(6.0, rad_to_deg(-ang), -5.0))
				_lm_box(landmark, "MonolithSigil_%d" % mi, Vector3(0.68, 0.18, 0.52), Vector3(mx, mh * 0.65 + 0.25, mz), accent_glow, Vector3(6.0, rad_to_deg(-ang), -5.0))

			var mono_light := OmniLight3D.new()
			mono_light.position = Vector3(0.0, 4.2, 0.0)
			mono_light.light_color = accent.lightened(0.25)
			mono_light.omni_range = 15.0
			mono_light.shadow_enabled = false
			mono_light.light_bake_mode = Light3D.BAKE_DISABLED
			_tag_practical_light(mono_light, 1.45)
			landmark.add_child(mono_light)

		_: # "trail_waymarker"
			# Grounded stacked stone cairn base + tall oak signpost + directional arrows + warm trail lantern + cloth pennant
			_lm_cyl(landmark, "StoneCairnBase", 1.15, 1.55, 2.8, Vector3(0.0, -1.05, 0.0), dark_stone_mat, 10)
			_lm_cyl(landmark, "StoneCairnTier", 0.78, 1.05, 0.55, Vector3(0.0, 0.62, 0.0), stone_mat, 8)
			_lm_box(landmark, "WaymarkerPost", Vector3(0.24, 4.4, 0.24), Vector3(0.0, 2.75, 0.0), oak_mat)
			_lm_col_box(landmark, Vector3(0.95, 4.6, 0.95), Vector3(0.0, 2.3, 0.0))
			# Directional wooden sign arrow boards
			_lm_box(landmark, "SignArrow_0", Vector3(1.38, 0.28, 0.08), Vector3(0.56, 3.65, 0.12), oak_mat, Vector3(0.0, 14.0, 0.0))
			_lm_box(landmark, "SignArrow_1", Vector3(1.24, 0.26, 0.08), Vector3(-0.48, 3.22, -0.10), oak_mat, Vector3(0.0, -24.0, 0.0))
			# Iron bracket & glowing trail lantern
			_lm_box(landmark, "LanternBracket", Vector3(0.75, 0.07, 0.07), Vector3(0.38, 4.35, 0.0), iron_mat)
			var t_lantern := Node3D.new()
			t_lantern.name = "TrailLantern"
			t_lantern.position = Vector3(0.72, 3.98, 0.0)
			landmark.add_child(t_lantern)
			_lm_cyl(t_lantern, "TrailLanternGlass", 0.13, 0.11, 0.28, Vector3.ZERO, lantern_glow, 6)
			_lm_cyl(t_lantern, "TrailLanternCap", 0.04, 0.18, 0.14, Vector3(0.0, 0.20, 0.0), brass_mat, 6)
			# Fluttering cloth pennant tied near post crown
			_lm_box(landmark, "PennantRod", Vector3(0.92, 0.05, 0.05), Vector3(-0.46, 4.62, 0.0), brass_mat)
			_lm_box(landmark, "ClothPennant", Vector3(0.86, 0.42, 0.04), Vector3(-0.48, 4.36, 0.06), cloth_mat, Vector3(10.0, 8.0, -6.0))
			var trail_light := OmniLight3D.new()
			trail_light.position = Vector3(0.72, 4.0, 0.0)
			trail_light.light_color = Color(1.0, 0.84, 0.48)
			trail_light.omni_range = 12.5
			trail_light.shadow_enabled = false
			trail_light.light_bake_mode = Light3D.BAKE_DISABLED
			_tag_practical_light(trail_light, 1.30)
			landmark.add_child(trail_light)

	if add_cb.is_valid():
		add_cb.call(landmark)
	return landmark



