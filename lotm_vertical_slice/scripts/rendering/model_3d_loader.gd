class_name Model3DLoader
extends RefCounted

const TEXTURE_ROOT := "res://assets/textures"
const DEFAULT_VISIBILITY_BEGIN := 0.0
const DEFAULT_VISIBILITY_END := 180.0
const ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0) # #12141A

const MATERIAL_PROFILE_CONFIG := {
	"steel": {"uv_scale": 2.0, "normal_scale": 0.9, "triplanar": true, "orm_r": 0.283, "orm_m": 0.945},
	"iron": {"uv_scale": 2.0, "normal_scale": 1.15, "triplanar": true, "orm_r": 0.492, "orm_m": 0.884},
	"brass": {"uv_scale": 2.0, "normal_scale": 0.85, "triplanar": true, "orm_r": 0.300, "orm_m": 0.926},
	"gold": {"uv_scale": 2.0, "normal_scale": 0.75, "triplanar": true, "orm_r": 0.212, "orm_m": 0.968},
	"wood": {"uv_scale": 1.6, "normal_scale": 1.1, "triplanar": true, "orm_r": 0.711, "orm_m": 0.027},
	"leather": {"uv_scale": 2.2, "normal_scale": 1.2, "triplanar": true, "orm_r": 0.640, "orm_m": 0.035},
	"cloth": {"uv_scale": 2.5, "normal_scale": 1.0, "triplanar": true, "orm_r": 0.807, "orm_m": 0.018},
	"stone": {"uv_scale": 1.4, "normal_scale": 1.25, "triplanar": true, "orm_r": 0.813, "orm_m": 0.036},
	"bone": {"uv_scale": 1.8, "normal_scale": 1.0, "triplanar": true, "orm_r": 0.578, "orm_m": 0.027},
	"chitin": {"uv_scale": 2.0, "normal_scale": 1.25, "triplanar": true, "orm_r": 0.362, "orm_m": 0.233},
	"fur": {"uv_scale": 2.4, "normal_scale": 1.15, "triplanar": true, "orm_r": 0.851, "orm_m": 0.019},
	"scales": {"uv_scale": 2.2, "normal_scale": 1.25, "triplanar": true, "orm_r": 0.315, "orm_m": 0.358},
	"crystal": {"uv_scale": 1.6, "normal_scale": 1.1, "triplanar": true, "orm_r": 0.135, "orm_m": 0.214},
	"glass": {"uv_scale": 1.0, "normal_scale": 0.45, "triplanar": true, "orm_r": 0.074, "orm_m": 0.118},
	"obsidian": {"uv_scale": 1.6, "normal_scale": 1.15, "triplanar": true, "orm_r": 0.207, "orm_m": 0.363},
	"eldritch": {"uv_scale": 1.8, "normal_scale": 1.1, "triplanar": true, "orm_r": 0.340, "orm_m": 0.510},
	"generic": {"uv_scale": 1.5, "normal_scale": 0.9, "triplanar": true, "orm_r": 0.534, "orm_m": 0.144},
	"forged_steel_blade": {"uv_scale": 2.0, "normal_scale": 0.95, "triplanar": true, "orm_r": 0.253, "orm_m": 0.948},
	"gunmetal_and_walnut": {"uv_scale": 1.8, "normal_scale": 1.0, "triplanar": true, "orm_r": 0.388, "orm_m": 0.832},
	"arcane_crystal_and_gold": {"uv_scale": 1.8, "normal_scale": 1.05, "triplanar": true, "orm_r": 0.203, "orm_m": 0.868},
	"timber_leather_and_bone": {"uv_scale": 2.0, "normal_scale": 1.15, "triplanar": true, "orm_r": 0.673, "orm_m": 0.072},
	"cultural_armor_trim_sheet": {"uv_scale": 2.2, "normal_scale": 1.05, "triplanar": true, "orm_r": 0.594, "orm_m": 0.385},
	"abyssal_biolum_scales": {"uv_scale": 2.2, "normal_scale": 1.25, "triplanar": true, "orm_r": 0.255, "orm_m": 0.522},
	"oni_obsidian_lacquer": {"uv_scale": 1.8, "normal_scale": 1.05, "triplanar": true, "orm_r": 0.253, "orm_m": 0.661},
}

static func load_asset(asset_id: String, optimizer: LowSpecMemoryAndHDDOptimizer = null) -> Node3D:
	var spec := Asset3DSpecRegistry.get_asset(asset_id)
	if spec.is_empty():
		push_error("Model3DLoader: unknown asset id %s" % asset_id)
		return null
	var glb_path := String(spec.get("glb_path", ""))
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var instance := packed.instantiate() as Node3D
			if instance != null:
				_apply_loaded_model(instance, spec, optimizer)
				return instance
		push_warning("Model3DLoader: failed to instantiate %s; using procedural fallback" % glb_path)
	return build_fallback(asset_id, spec)

static func instantiate_asset(asset_id: String, low_spec_mode: bool = false) -> Node3D:
	if low_spec_mode:
		var optimizer := LowSpecMemoryAndHDDOptimizer.new()
		optimizer.is_8gb_hdd_profile_active = true
		return load_asset(asset_id, optimizer)
	return load_asset(asset_id)

static func build_fallback(asset_id: String, spec: Dictionary = {}) -> Node3D:
	if spec.is_empty():
		spec = Asset3DSpecRegistry.get_asset(asset_id)
	if spec.is_empty():
		return null
	var root := Node3D.new()
	root.name = asset_id
	var category := String(spec.get("category", "items"))
	match category:
		"mobs":
			_build_mob(root, spec)
		"armor", "attire":
			_build_humanoid(root, spec)
		"weapons", "ammo", "hooks":
			_build_weapon(root, spec)
		"items":
			_build_item(root, spec)
		"stations", "vehicles":
			_build_station(root, spec)
		_:
			_build_generic(root, spec)
	_add_socket(root, spec)
	return root

static func _apply_loaded_model(root: Node3D, spec: Dictionary, optimizer: LowSpecMemoryAndHDDOptimizer) -> void:
	var material := build_material(spec)
	for node in root.get_children():
		_apply_material_recursive(node, material)
	var distance_scale := 1.0
	if optimizer != null and optimizer.is_8gb_hdd_profile_active:
		distance_scale = 0.82
	_apply_visibility_range(root, distance_scale)

static func _apply_visibility_range(node: Node, distance_scale: float) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.visibility_range_begin = DEFAULT_VISIBILITY_BEGIN
		geometry.visibility_range_end = DEFAULT_VISIBILITY_END * distance_scale
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		geometry.visibility_range_begin_margin = 2.0
		geometry.visibility_range_end_margin = 8.0
	for child in node.get_children():
		_apply_visibility_range(child, distance_scale)

static func _apply_material_recursive(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child in node.get_children():
		_apply_material_recursive(child, material)

static func resolve_material_profile(spec: Dictionary) -> String:
	var profile := String(spec.get("material_profile", "")).strip_edges().to_lower()
	if profile.is_empty():
		if bool(spec.get("is_refractive_glass", false)):
			return "glass"
		return "generic"
	if MATERIAL_PROFILE_CONFIG.has(profile):
		return profile
	var candidate := "%s/%s_albedo.png" % [TEXTURE_ROOT, profile]
	if ResourceLoader.exists(candidate):
		return profile
	return "generic"

static func build_material(spec: Dictionary) -> Material:
	var color := _hex_color(String(spec.get("primary_hex", "#8E9AA5")))
	var secondary_tint := String(spec.get("secondary_tint_hex", "")).strip_edges()
	if not secondary_tint.is_empty():
		color = color.lerp(_hex_color(secondary_tint), 0.25)
	color.r = maxf(color.r, ALBEDO_FLOOR.r)
	color.g = maxf(color.g, ALBEDO_FLOOR.g)
	color.b = maxf(color.b, ALBEDO_FLOOR.b)

	var profile := resolve_material_profile(spec)
	var cfg: Dictionary = MATERIAL_PROFILE_CONFIG.get(profile, MATERIAL_PROFILE_CONFIG["generic"])
	var has_profile_cfg := MATERIAL_PROFILE_CONFIG.has(profile)

	var has_spec_metallic := spec.has("metallic")
	var has_spec_roughness := spec.has("roughness")
	var default_metallic := float(cfg.get("orm_m", 0.0)) if has_profile_cfg else 0.0
	var default_roughness := float(cfg.get("orm_r", 0.5)) if has_profile_cfg else 0.5
	var target_metallic := clampf(float(spec.get("metallic", default_metallic)), 0.0, 1.0)
	var target_roughness := clampf(float(spec.get("roughness", default_roughness)), 0.0, 1.0)

	var material := ORMMaterial3D.new()
	material.albedo_color = color
	material.metallic = target_metallic
	material.roughness = target_roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var emission_hex := String(spec.get("emission_hex", spec.get("eye_hex", "#000000")))
	var emission_energy := float(spec.get("emission_energy", spec.get("eye_emission_energy", 0.0)))
	if emission_energy > 0.01:
		material.emission_enabled = true
		material.emission = _hex_color(emission_hex)
		material.emission_energy_multiplier = emission_energy
	if bool(spec.get("is_refractive_glass", false)):
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 0.42
		material.refraction_enabled = true
		material.refraction_scale = 0.06
		material.cull_mode = BaseMaterial3D.CULL_DISABLED

	var uv_scale := float(spec.get("uv_scale", cfg.get("uv_scale", 1.5)))
	material.uv1_triplanar = bool(spec.get("uv1_triplanar", cfg.get("triplanar", true)))
	material.uv1_world_triplanar = false
	material.uv1_triplanar_sharpness = 4.0
	material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)

	var albedo_path := "%s/%s_albedo.png" % [TEXTURE_ROOT, profile]
	var orm_path := "%s/%s_orm.png" % [TEXTURE_ROOT, profile]
	var normal_path := "%s/%s_normal.png" % [TEXTURE_ROOT, profile]
	if ResourceLoader.exists(albedo_path):
		material.albedo_texture = load(albedo_path)
	if ResourceLoader.exists(orm_path):
		material.orm_texture = load(orm_path)
		material.ao_enabled = true
		material.ao_light_affect = 0.25
		if has_profile_cfg:
			var orm_r := maxf(float(cfg.get("orm_r", 0.5)), 0.05)
			var orm_m := float(cfg.get("orm_m", 0.0))
			material.roughness = clampf(target_roughness / orm_r, 0.05, 1.0)
			if orm_m > 0.05:
				material.metallic = clampf(target_metallic / orm_m, 0.0, 1.0)
		else:
			if not has_spec_roughness:
				material.roughness = 1.0
			if not has_spec_metallic:
				material.metallic = 1.0
	if ResourceLoader.exists(normal_path):
		material.normal_texture = load(normal_path)
		material.normal_enabled = true
		material.normal_scale = float(spec.get("normal_scale", cfg.get("normal_scale", 1.0)))
	return material

static func _hex_color(hex: String) -> Color:
	var value := hex.strip_edges().trim_prefix("#")
	if value.length() != 6:
		return Color.MAGENTA
	return Color(
		float(value.substr(0, 2).hex_to_int()) / 255.0,
		float(value.substr(2, 2).hex_to_int()) / 255.0,
		float(value.substr(4, 2).hex_to_int()) / 255.0,
		1.0
	)

static func _build_mob(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var primary := build_material(spec)
	var accent_spec := spec.duplicate()
	accent_spec["primary_hex"] = spec.get("accent_hex", spec.get("primary_hex", "#FFFFFF"))
	var accent := build_material(accent_spec)
	var eye_spec := spec.duplicate()
	eye_spec["primary_hex"] = spec.get("eye_hex", "#FFFFFF")
	eye_spec["emission_hex"] = spec.get("eye_hex", "#FFFFFF")
	eye_spec["emission_energy"] = spec.get("eye_emission_energy", 1.8)
	var eye := build_material(eye_spec)
	var skeleton := Skeleton3D.new()
	skeleton.name = "CreatureSkeleton"
	root.add_child(skeleton)
	var bone_names := _creature_bones(String(spec.get("rig_archetype", "quadruped")))
	for index in range(bone_names.size()):
		skeleton.add_bone(bone_names[index])
		skeleton.set_bone_rest(index, Transform3D(Basis(), Vector3(0.0, float(index) * 0.12, 0.0)))
	var body := _mesh_box("Body", dimensions * Vector3(0.58, 0.48, 0.62), Vector3(0.0, dimensions.y * 0.50, 0.0), primary)
	root.add_child(body)
	var head := _mesh_box("Head", dimensions * Vector3(0.34, 0.24, 0.30), Vector3(0.0, dimensions.y * 0.82, -dimensions.z * 0.31), accent)
	root.add_child(head)
	for side in [-1.0, 1.0]:
		var eye_mesh := _mesh_sphere("Eye_%s" % side, Vector3(0.055, 0.055, 0.025), Vector3(side * dimensions.x * 0.10, dimensions.y * 0.86, -dimensions.z * 0.47), eye)
		root.add_child(eye_mesh)
	var archetype := String(spec.get("rig_archetype", "quadruped"))
	var leg_count := 6 if archetype == "arachnid" else 4
	if archetype in ["serpent", "wyvern"]:
		leg_count = 2
	for index in range(leg_count):
		var side := -1.0 if index % 2 == 0 else 1.0
		var z_offset := (float(index / 2) - 0.5) * dimensions.z * 0.28
		var leg := _mesh_cylinder("Leg_%d" % index, dimensions.x * 0.075, dimensions.y * 0.42, Vector3(side * dimensions.x * 0.23, dimensions.y * 0.18, z_offset), primary)
		root.add_child(leg)
	var tail := _mesh_box("Tail", dimensions * Vector3(0.12, 0.12, 0.55), Vector3(0.0, dimensions.y * 0.55, dimensions.z * 0.48), accent)
	root.add_child(tail)

static func _build_humanoid(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var w := dimensions.x
	var h := dimensions.y
	var d := dimensions.z

	var primary := build_material(spec)
	var secondary_spec := spec.duplicate()
	secondary_spec["primary_hex"] = spec.get("secondary_hex", spec.get("primary_hex", "#FFFFFF"))
	var secondary := build_material(secondary_spec)
	var trim_spec := spec.duplicate()
	trim_spec["primary_hex"] = spec.get("trim_hex", spec.get("primary_hex", "#FFFFFF"))
	var category := String(spec.get("category", "armor"))
	if category == "armor":
		trim_spec["metallic"] = maxf(float(spec.get("metallic", 0.40)), 0.58)
		trim_spec["roughness"] = minf(float(spec.get("roughness", 0.40)), 0.36)
	else:
		trim_spec["metallic"] = maxf(float(spec.get("metallic", 0.10)), 0.36)
		trim_spec["roughness"] = minf(float(spec.get("roughness", 0.70)), 0.44)
	var trim := build_material(trim_spec)

	var skeleton := Skeleton3D.new()
	skeleton.name = "Humanoid52BoneRig"
	root.add_child(skeleton)
	var bones := _humanoid_bones()
	for index in range(bones.size()):
		skeleton.add_bone(bones[index])
		skeleton.set_bone_rest(index, Transform3D(Basis(), Vector3(0.0, float(index) * 0.035, 0.0)))

	var subcat := String(spec.get("subcategory", ""))
	var asset_name := String(spec.get("name", ""))
	var is_armor := (category == "armor")
	var is_heavy := is_armor and (subcat.contains("Heavy") or subcat == "Steampunk" or subcat == "Medium Armor")
	var is_exotic := is_armor and (subcat == "Heavy Exotic" or subcat == "Mythic Heavy")
	var is_robe := (not is_armor) and (asset_name.contains("Agbada") or asset_name.contains("Babban") or asset_name.contains("Kanzu") or asset_name.contains("Scholar"))

	# 1. Core Torso + Tension-Bridged Breastplate / Tunic + Standing Collar + Coat Lapels
	var torso := _mesh_tapered_cylinder("Torso", w * 0.21, w * 0.17, h * 0.27, Vector3(0.0, h * 0.67, 0.0), primary, Vector3.ZERO, 16)
	torso.scale = Vector3(1.0, 1.0, clampf(d / maxf(w * 0.42, 0.1) * 0.64, 0.48, 0.72))
	root.add_child(torso)

	var chest_plate := _mesh_box("Breastplate" if is_armor else "Under_Tunic", Vector3(w * 0.37, h * 0.19, d * 0.34), Vector3(0.0, h * 0.69, -d * 0.11), primary if is_armor else secondary)
	root.add_child(chest_plate)
	if is_armor:
		root.add_child(_mesh_box("Sternal_Keel", Vector3(w * 0.055, h * 0.18, d * 0.10), Vector3(0.0, h * 0.69, -d * 0.28), trim))
	root.add_child(_mesh_tapered_cylinder("Gorget_Collar", w * 0.115, w * 0.135, h * 0.055, Vector3(0.0, h * 0.805, 0.0), trim if is_armor else secondary, Vector3.ZERO, 14))

	for side in [-1.0, 1.0]:
		var lapel := _mesh_box("Coat_Lapel_%s" % side, Vector3(w * 0.075, h * 0.22, d * 0.10), Vector3(side * w * 0.095, h * 0.69, -d * 0.26), secondary if is_armor else primary, Vector3(0.0, 0.0, -side * 0.22))
		root.add_child(lapel)
		root.add_child(_mesh_box("Lapel_Trim_%s" % side, Vector3(w * 0.022, h * 0.21, d * 0.05), Vector3(side * w * 0.075, h * 0.69, -d * 0.30), trim, Vector3(0.0, 0.0, -side * 0.22)))

	# Coat Skirt / Armored Hip Tassets
	var skirt_h := h * (0.34 if is_robe else (0.28 if not is_heavy else 0.20))
	var skirt_y := h * (0.41 if is_robe else (0.44 if not is_heavy else 0.48))
	root.add_child(_mesh_box("Coat_Skirt_Back", Vector3(w * (0.44 if is_robe else 0.38), skirt_h, d * 0.16), Vector3(0.0, skirt_y, d * 0.20), primary, Vector3(0.14, 0.0, 0.0)))
	for side in [-1.0, 1.0]:
		var tasset := _mesh_box("Tasset_Skirt_%s" % side, Vector3(w * 0.14, skirt_h * 0.86, d * 0.34), Vector3(side * w * 0.21, skirt_y + h * 0.02, 0.02), secondary if is_heavy else primary, Vector3(0.0, 0.0, side * 0.16))
		root.add_child(tasset)

	# 2. Layered Pauldrons (armor) / Ceremonial Shoulder Mantle (attire)
	for side in [-1.0, 1.0]:
		var pauldron_w := w * (0.22 if is_robe else (0.20 if is_heavy else 0.17))
		var pauldron_d := d * (0.58 if is_robe else 0.48)
		root.add_child(_mesh_box("Pauldron_Upper_%s" % side, Vector3(pauldron_w, h * 0.065, pauldron_d), Vector3(side * w * 0.28, h * 0.785, 0.0), primary if is_armor else secondary, Vector3(0.0, 0.0, -side * 0.24)))
		root.add_child(_mesh_box("Pauldron_Lower_%s" % side, Vector3(pauldron_w * 0.92, h * 0.055, pauldron_d * 0.94), Vector3(side * w * 0.32, h * 0.742, 0.0), secondary if is_armor else primary, Vector3(0.0, 0.0, -side * 0.34)))
		root.add_child(_mesh_box("Pauldron_Rim_%s" % side, Vector3(pauldron_w * 0.98, h * 0.020, pauldron_d * 0.98), Vector3(side * w * 0.325, h * 0.720, 0.0), trim, Vector3(0.0, 0.0, -side * 0.34)))
		if is_exotic:
			root.add_child(_mesh_box("Pauldron_Crest_%s" % side, Vector3(w * 0.05, h * 0.11, d * 0.22), Vector3(side * w * 0.33, h * 0.835, 0.02), trim, Vector3(0.0, 0.0, -side * 0.42)))

	if subcat == "Steampunk":
		root.add_child(_mesh_box("Steam_Pack", Vector3(w * 0.26, h * 0.18, d * 0.28), Vector3(0.0, h * 0.69, d * 0.28), secondary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_cylinder("Steam_Valve_%s" % side, w * 0.032, h * 0.16, Vector3(side * w * 0.09, h * 0.76, d * 0.32), trim))

	# 3. Belt, Sash & Clasp Cinch
	root.add_child(_mesh_box("Trim_Belt", Vector3(w * 0.41, h * 0.052, d * 0.56), Vector3(0.0, h * 0.555, 0.0), secondary))
	root.add_child(_mesh_box("Belt_Trim_Band", Vector3(w * 0.425, h * 0.020, d * 0.58), Vector3(0.0, h * 0.555, 0.0), trim))
	root.add_child(_mesh_box("Belt_Buckle", Vector3(w * 0.085, h * 0.055, d * 0.09), Vector3(0.0, h * 0.555, -d * 0.29), trim))
	root.add_child(_mesh_box("Sash_Diagonal", Vector3(w * 0.065, h * 0.30, d * 0.56), Vector3(0.0, h * 0.68, 0.0), trim, Vector3(0.0, 0.0, 0.68)))

	# 4. Articulated Upper Arms, Forearm Gauntlets / Cuffs & Gloves
	for side in [-1.0, 1.0]:
		root.add_child(_mesh_tapered_cylinder("UpperArm_%s" % side, w * 0.072, w * 0.060, h * 0.15, Vector3(side * w * 0.31, h * 0.66, 0.0), primary))
		root.add_child(_mesh_tapered_cylinder("Forearm_Gauntlet_%s" % side, w * 0.058, w * 0.068, h * 0.145, Vector3(side * w * 0.32, h * 0.515, -d * 0.05), secondary if is_armor else primary, Vector3(0.14, 0.0, 0.0)))
		root.add_child(_mesh_tapered_cylinder("Cuff_Lip_%s" % side, w * 0.072, w * 0.075, h * 0.026, Vector3(side * w * 0.32, h * 0.455, -d * 0.07), trim, Vector3(0.14, 0.0, 0.0)))
		root.add_child(_mesh_box("Glove_Hand_%s" % side, Vector3(w * 0.070, h * 0.055, d * 0.16), Vector3(side * w * 0.32, h * 0.415, -d * 0.09), secondary))

	# 5. Thighs, Greaves, Knee Cops & Grounded Boots
	for side in [-1.0, 1.0]:
		root.add_child(_mesh_tapered_cylinder("Thigh_%s" % side, w * 0.090, w * 0.070, h * 0.22, Vector3(side * w * 0.145, h * 0.39, 0.0), secondary))
		root.add_child(_mesh_tapered_cylinder("Greave_%s" % side, w * 0.074, w * 0.055, h * 0.20, Vector3(side * w * 0.145, h * 0.185, 0.01), primary if is_armor else secondary))
		root.add_child(_mesh_box("KneeCop_%s" % side, Vector3(w * 0.105, h * 0.048, d * 0.22), Vector3(side * w * 0.145, h * 0.285, -d * 0.09), trim))
		root.add_child(_mesh_box("Foot_%s" % side, Vector3(w * 0.125, h * 0.062, d * 0.48), Vector3(side * w * 0.145, h * 0.055, -d * 0.10), secondary))
		root.add_child(_mesh_box("BootSole_%s" % side, Vector3(w * 0.132, h * 0.024, d * 0.50), Vector3(side * w * 0.145, h * 0.018, -d * 0.10), trim if is_armor else secondary))

static func _build_weapon(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var length := float(spec.get("length_m", dimensions.z))
	var primary := build_material(spec)
	var accent_spec := spec.duplicate()
	accent_spec["primary_hex"] = spec.get("accent_hex", spec.get("primary_hex", "#FFFFFF"))
	var accent := build_material(accent_spec)
	var name := String(spec.get("name", ""))
	if String(spec.get("category", "")) in ["ammo", "hooks"]:
		root.add_child(_mesh_cylinder("Handle", dimensions.x * 0.30, length, Vector3.ZERO, primary))
		root.add_child(_mesh_box("Hook", dimensions * Vector3(1.0, 1.0, 0.48), Vector3(0.0, 0.0, -length * 0.45), accent))
	elif name in ["Gatling Crank Gun"]:
		root.add_child(_mesh_box("Receiver", Vector3(dimensions.x, dimensions.y, length * 0.62), Vector3.ZERO, primary))
		for index in range(6):
			var angle := float(index) * TAU / 6.0
			root.add_child(_mesh_cylinder("Barrel_%d" % index, 0.025, length * 0.55, Vector3(cos(angle) * 0.10, sin(angle) * 0.10, -length * 0.42), accent, Vector3(PI * 0.5, 0.0, 0.0)))
	elif name in ["Six-Chamber Revolver", "Silver-Lined Revolver", "Flintlock Pistol"]:
		root.add_child(_mesh_box("Frame", Vector3(dimensions.x, dimensions.y, length * 0.48), Vector3.ZERO, primary))
		root.add_child(_mesh_cylinder("Cylinder", dimensions.x * 0.42, dimensions.y * 0.55, Vector3(0.0, 0.0, -length * 0.10), accent, Vector3(PI * 0.5, 0.0, 0.0)))
	elif name in ["Shortbow", "Longbow", "Hand Crossbow", "Siege Arbalest", "Grappling Crossbow"]:
		root.add_child(_mesh_box("Stock", dimensions, Vector3.ZERO, primary))
		root.add_child(_mesh_cylinder("String", 0.012, length * 0.70, Vector3(0.0, dimensions.y * 0.55, -length * 0.20), accent))
	elif name in ["Spirit Wand", "Runic Staff", "Crystal Focus Orb", "Sun-Emblem Scepter", "Dragonsteel Astral Blade"]:
		root.add_child(_mesh_cylinder("Shaft", dimensions.x * 0.28, length, Vector3.ZERO, primary))
		root.add_child(_mesh_sphere("Focus", Vector3(dimensions.x * 0.65, dimensions.y * 0.65, dimensions.z * 0.35), Vector3(0.0, 0.0, -length * 0.52), accent))
	else:
		root.add_child(_mesh_cylinder("Grip", dimensions.x * 0.30, length * 0.28, Vector3(0.0, 0.0, length * 0.22), accent))
		root.add_child(_mesh_box("Blade", Vector3(dimensions.x, dimensions.y, length * 0.72), Vector3(0.0, 0.0, -length * 0.22), primary))
		root.add_child(_mesh_box("Fuller", Vector3(dimensions.x * 0.16, 0.012, length * 0.58), Vector3(0.0, dimensions.y * 0.52, -length * 0.22), accent))
		root.add_child(_mesh_box("Guard", Vector3(dimensions.x * 2.2, dimensions.y, dimensions.z * 0.16), Vector3(0.0, 0.0, length * 0.08), accent))
	_add_weapon_sockets(root, spec, length)

static func _add_weapon_sockets(root: Node3D, spec: Dictionary, length: float) -> void:
	var asset_id := String(spec.get("id", ""))
	var category := String(spec.get("category", ""))
	if category == "hooks":
		_add_named_socket(root, "Tether_Origin_Socket", Vector3(0.0, 0.0, length * 0.20), spec)
		_add_named_socket(root, "Claw_Tip_Socket", Vector3(0.0, 0.0, -length * 0.54), spec)
		return
	if asset_id == "ammo_01":
		_add_named_socket(root, "Quiver_Top", Vector3(0.0, 0.0, length * 0.45), spec)
		return
	if asset_id == "ammo_02":
		_add_named_socket(root, "Tip_Socket", Vector3(0.0, 0.0, -length * 0.54), spec)
		return
	var numeric_id := int(asset_id.split("_")[1])
	if numeric_id <= 31:
		_add_named_socket(root, "Base_Edge_Socket", Vector3(0.0, 0.0, length * 0.08), spec)
		_add_named_socket(root, "Tip_Socket", Vector3(0.0, 0.0, -length * 0.54), spec)
	elif numeric_id <= 41 or numeric_id >= 47:
		_add_named_socket(root, "Muzzle_Socket", Vector3(0.0, 0.0, -length * 0.54), spec)
		if numeric_id in [35, 36, 37, 38, 39, 40, 41, 48, 49, 50, 52, 53, 54]:
			_add_named_socket(root, "Offhand_Grip_Socket", Vector3(0.0, 0.0, length * 0.12), spec)
	else:
		_add_named_socket(root, "Catalyst_Core_Socket", Vector3(0.0, 0.0, -length * 0.24), spec)

static func _build_item(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var primary := build_material(spec)
	if bool(spec.get("is_refractive_glass", false)):
		var glass_spec := spec.duplicate()
		glass_spec["primary_hex"] = "#E0F0FF"
		glass_spec["roughness"] = 0.08
		glass_spec["metallic"] = 0.10
		glass_spec["is_refractive_glass"] = true
		var glass := build_material(glass_spec)
		var liquid_spec := spec.duplicate()
		liquid_spec["primary_hex"] = spec.get("emission_hex", "#FFFFFF")
		liquid_spec["emission_hex"] = spec.get("emission_hex", "#FFFFFF")
		liquid_spec["emission_energy"] = spec.get("emission_energy", 1.0)
		liquid_spec["is_refractive_glass"] = false
		var liquid := build_material(liquid_spec)
		root.add_child(_mesh_cylinder("Outer_Glass", dimensions.x * 0.46, dimensions.y, Vector3.ZERO, glass, Vector3.ZERO, 24))
		root.add_child(_mesh_cylinder("Inner_Liquid", dimensions.x * 0.36, dimensions.y * 0.45, Vector3(0.0, 0.0, -dimensions.y * 0.10), liquid, Vector3.ZERO, 24))
		root.add_child(_mesh_cylinder("Stopper_And_Trim", dimensions.x * 0.18, dimensions.y * 0.22, Vector3(0.0, 0.0, dimensions.y * 0.55), primary, Vector3.ZERO, 16))
	else:
		root.add_child(_mesh_box("ItemBody", dimensions, Vector3.ZERO, primary))

static func _build_station(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var primary := build_material(spec)
	var accent_spec := spec.duplicate()
	accent_spec["primary_hex"] = spec.get("accent_hex", spec.get("primary_hex", "#FFFFFF"))
	var accent := build_material(accent_spec)
	root.add_child(_mesh_box("Base", Vector3(dimensions.x, dimensions.y * 0.24, dimensions.z), Vector3(0.0, dimensions.y * 0.12, 0.0), primary))
	root.add_child(_mesh_box("Structure", dimensions * Vector3(0.72, 0.72, 0.72), Vector3(0.0, dimensions.y * 0.55, 0.0), accent))

static func _build_generic(root: Node3D, spec: Dictionary) -> void:
	root.add_child(_mesh_box("Body", Asset3DSpecRegistry.get_dimensions(spec), Vector3.ZERO, build_material(spec)))

static func _add_socket(root: Node3D, spec: Dictionary) -> void:
	var socket_name := String(spec.get("socket_marker", spec.get("vfx_socket_name", "VFX_Origin")))
	var socket := Node3D.new()
	socket.name = socket_name
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	socket.position = Vector3(0.0, 0.0, -dimensions.z * 0.5)
	root.add_child(socket)

static func _add_named_socket(root: Node3D, socket_name: String, position: Vector3, spec: Dictionary) -> void:
	var socket := Node3D.new()
	socket.name = socket_name
	socket.position = position
	socket.set_meta("attach_bone", String(spec.get("attach_bone", "Root")))
	root.add_child(socket)

static func _mesh_box(mesh_name: String, size: Vector3, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = position
	instance.rotation = rotation
	instance.material_override = material
	return instance

static func _mesh_cylinder(mesh_name: String, radius: float, height: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO, vertices: int = 16) -> MeshInstance3D:
	return _mesh_tapered_cylinder(mesh_name, radius, radius, height, position, material, rotation, vertices)

static func _mesh_tapered_cylinder(mesh_name: String, top_radius: float, bottom_radius: float, height: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO, vertices: int = 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = vertices
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = position
	instance.rotation = rotation
	instance.material_override = material
	return instance

static func _mesh_sphere(mesh_name: String, scale: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.scale = scale
	instance.position = position
	instance.material_override = material
	return instance

static func _creature_bones(archetype: String) -> Array[String]:
	match archetype:
		"arachnid":
			return ["Root", "Thorax", "Head", "Leg_L1", "Leg_L2", "Leg_L3", "Leg_R1", "Leg_R2", "Leg_R3", "Mandible_L", "Mandible_R"]
		"wyvern":
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Wing_L", "Wing_R", "Leg_L", "Leg_R", "Tail"]
		"serpent":
			return ["Root", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Neck", "Head", "Jaw"]
		"titan", "golem":
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R"]
		"oni":
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R", "Horn_L", "Horn_R"]
		"alpha_rex":
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Leg_L", "Leg_R", "Tail", "Jaw"]
		"raptor":
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Leg_L", "Leg_R", "Tail", "Jaw"]
		_:
			return ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head", "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR", "Tail"]

static func _humanoid_bones() -> Array[String]:
	var bones: Array[String] = ["Root", "Pelvis", "Spine", "Chest", "Neck", "Head"]
	for side in ["L", "R"]:
		bones.append_array(["Clavicle_%s" % side, "UpperArm_%s" % side, "Forearm_%s" % side, "Hand_%s" % side])
		bones.append_array(["Thigh_%s" % side, "Shin_%s" % side, "Foot_%s" % side, "Toe_%s" % side])
	while bones.size() < 52:
		bones.append("Aux_%02d" % bones.size())
	return bones

static func get_model_aabb(root: Node3D) -> AABB:
	var bounds := AABB()
	var found := false
	for node in root.get_children():
		if node is MeshInstance3D:
			var mesh_node := node as MeshInstance3D
			var mesh_aabb := mesh_node.get_aabb()
			var transformed := AABB(
				mesh_node.position + mesh_aabb.position * mesh_node.scale,
				mesh_aabb.size * mesh_node.scale
			)
			bounds = transformed if not found else bounds.merge(transformed)
			found = true
		elif node is Node3D:
			var child_bounds := get_model_aabb(node as Node3D)
			if child_bounds.size.length_squared() > 0.0001:
				bounds = child_bounds if not found else bounds.merge(child_bounds)
				found = true
	return bounds