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

static func _add_street_lamp(pos: Vector3, yaw_deg: float, add_cb: Callable) -> void:
	var lamp := _spawn_prop_glb("%s/ph_street_lamp.glb" % PROP_ROOT, pos, yaw_deg, 1.0, "prop")
	if lamp == null:
		return
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 3.45, 0.0)
	light.light_color = Color(1.0, 0.78, 0.42)
	light.light_energy = 1.85
	light.omni_range = 15.0
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED
	lamp.add_child(light)
	add_cb.call(lamp)

static func build_dawnlight_plaza(world: Node3D, add_cb: Callable) -> void:
	var cobble_mat := get_pbr_toon_material("cobblestone", 12.0, "stone", Color(0.86, 0.85, 0.84))
	var curb_mat := get_pbr_toon_material("stone_wall", 4.5, "stone", Color(0.76, 0.74, 0.72))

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
		walk_mi.material_override = get_pbr_toon_material("cobblestone", 8.0, "stone", Color(0.82, 0.80, 0.78))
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
	f_light.light_energy = 1.45
	f_light.omni_range = 10.5
	f_light.shadow_enabled = false
	f_light.light_bake_mode = Light3D.BAKE_DISABLED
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
	pbox.size = Vector3(5.2, 6.0, 5.2)
	plinth.mesh = pbox
	plinth.position.y = -2.2
	plinth.material_override = get_pbr_toon_material("stone_wall", 2.5, "stone")
	tower.add_child(plinth)

	# Real medieval watchtower GLB (alternating stone & fortified timber watchtowers)
	var model_path := "%s/q_watchtower_stone.glb" % ENV_ROOT if (idx % 2 == 0) else "%s/q_watchtower_wood.glb" % ENV_ROOT
	var glb := Model3DLoader.load_third_party_glb(model_path)
	if glb != null:
		glb.position.y = 0.65
		glb.rotation_degrees.y = float(idx) * 45.0
		ToonMaterialLibrary.apply_to(glb, "building", {"outline": false})
		tower.add_child(glb)

	# Brass grapple anchor ring + beacon brazier at tower crest (~17.5m)
	var anchor := MeshInstance3D.new()
	var ator := TorusMesh.new()
	ator.inner_radius = 1.45
	ator.outer_radius = 1.75
	anchor.mesh = ator
	anchor.position.y = 17.6
	anchor.material_override = ToonMaterialLibrary.create_material("metal", {"albedo_color": Color(0.86, 0.68, 0.24), "outline": false})
	tower.add_child(anchor)

	var beacon := OmniLight3D.new()
	beacon.position.y = 18.4
	beacon.light_color = Color(1.0, 0.72, 0.30)
	beacon.light_energy = 2.2
	beacon.omni_range = 24.0
	beacon.shadow_enabled = false
	beacon.light_bake_mode = Light3D.BAKE_DISABLED
	tower.add_child(beacon)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.2, 22.0, 4.2)
	col.shape = shape
	col.position.y = 11.0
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

	var port_glb := _spawn_prop_glb("%s/q_port.glb" % ENV_ROOT, Vector3(-11.0, 0.3, -4.5), 90.0, 1.15, "building")
	if port_glb != null:
		pier.add_child(port_glb)
	var dock_glb := _spawn_prop_glb("%s/q_dock.glb" % ENV_ROOT, Vector3(8.5, 0.25, 4.2), 0.0, 1.0, "prop")
	if dock_glb != null:
		pier.add_child(dock_glb)
	for cx in [-6.0, 6.0]:
		var cannon := _spawn_prop_glb("%s/q_cannon.glb" % PROP_ROOT, Vector3(cx, 0.3, -2.8), 180.0, 1.0, "prop")
		if cannon != null:
			pier.add_child(cannon)
	var anchor := _spawn_prop_glb("%s/q_anchor.glb" % PROP_ROOT, Vector3(11.5, 0.3, -2.2), 25.0, 1.0, "prop")
	if anchor != null:
		pier.add_child(anchor)
	var barrels := _spawn_prop_glb("%s/ph_barrels.glb" % PROP_ROOT, Vector3(-4.0, 0.3, 2.2), 45.0, 1.0, "prop")
	if barrels != null:
		pier.add_child(barrels)
	var lamp := _spawn_prop_glb("%s/ph_street_lamp.glb" % PROP_ROOT, Vector3(0.0, 0.3, -3.2), 0.0, 1.0, "prop")
	if lamp != null:
		var pl := OmniLight3D.new()
		pl.position = Vector3(0.0, 3.4, 0.0)
		pl.light_color = Color(1.0, 0.80, 0.45)
		pl.light_energy = 2.2
		pl.omni_range = 18.0
		pl.shadow_enabled = false
		pl.light_bake_mode = Light3D.BAKE_DISABLED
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

	var ltower := _spawn_prop_glb("%s/q_watchtower_stone.glb" % ENV_ROOT, Vector3(0.0, 2.1, 0.0), 0.0, 1.05, "building")
	if ltower != null:
		lh.add_child(ltower)

	var lantern_orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.85
	orb_mesh.height = 1.7
	lantern_orb.mesh = orb_mesh
	lantern_orb.position.y = 19.8
	lantern_orb.material_override = ToonMaterialLibrary.create_material("emissive", {
		"albedo_color": Color(1.0, 0.88, 0.52),
		"emission_color": Color(1.0, 0.82, 0.38),
		"emission_energy": 1.3,
		"outline": false,
	})
	lh.add_child(lantern_orb)

	var beacon := OmniLight3D.new()
	beacon.position.y = 20.0
	beacon.light_color = Color(1.0, 0.85, 0.45)
	beacon.light_energy = 4.0
	beacon.omni_range = 42.0
	beacon.shadow_enabled = false
	beacon.light_bake_mode = Light3D.BAKE_DISABLED
	lh.add_child(beacon)

	var lcol := CollisionShape3D.new()
	var lshape := CylinderShape3D.new()
	lshape.radius = 2.4
	lshape.height = 18.0
	lcol.shape = lshape
	lcol.position.y = 9.0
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
	lamp.light_color = Color(1.0, 0.72, 0.25)
	lamp.light_energy = 3.4
	lamp.omni_range = 32.0
	lamp.shadow_enabled = false
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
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
			inst.free()
			return found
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
		var gy := float(world.call("get_terrain_height", gx, gz))
		if gy < -0.5:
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
