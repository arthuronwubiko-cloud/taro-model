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
	"forged_steel_blade": {"uv_scale": 1.0, "normal_scale": 0.95, "triplanar": false, "orm_r": 0.253, "orm_m": 0.948},
	"gunmetal_and_walnut": {"uv_scale": 1.0, "normal_scale": 1.0, "triplanar": false, "orm_r": 0.388, "orm_m": 0.832},
	"arcane_crystal_and_gold": {"uv_scale": 1.0, "normal_scale": 1.05, "triplanar": false, "orm_r": 0.203, "orm_m": 0.868},
	"timber_leather_and_bone": {"uv_scale": 1.0, "normal_scale": 1.15, "triplanar": false, "orm_r": 0.673, "orm_m": 0.072},
	"cultural_armor_trim_sheet": {"uv_scale": 1.0, "normal_scale": 1.05, "triplanar": false, "orm_r": 0.594, "orm_m": 0.385},
	"abyssal_biolum_scales": {"uv_scale": 1.0, "normal_scale": 1.25, "triplanar": false, "orm_r": 0.255, "orm_m": 0.522},
	"oni_obsidian_lacquer": {"uv_scale": 1.0, "normal_scale": 1.05, "triplanar": false, "orm_r": 0.253, "orm_m": 0.661},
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
			_build_humanoid(root, spec, String(spec.get("body_type", "male")))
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
	var zones := _build_material_zones(spec)
	for node in root.get_children():
		_apply_material_zones_recursive(node, zones)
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

static func _apply_material_zones_recursive(node: Node, zones: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		var mesh_res: Mesh = mesh_inst.mesh
		var surf_count := mesh_res.get_surface_count() if mesh_res != null else 0
		if surf_count > 1:
			mesh_inst.material_override = null
			for surf_idx in range(surf_count):
				var surf_mat: Material = mesh_res.surface_get_material(surf_idx)
				var mat_name := surf_mat.resource_name if surf_mat != null else ""
				var zone := _classify_material_zone(mat_name, mesh_inst.name)
				mesh_inst.set_surface_override_material(surf_idx, zones[zone] as Material)
		else:
			var surf_mat_name := ""
			if surf_count == 1:
				var sm: Material = mesh_res.surface_get_material(0)
				if sm != null:
					surf_mat_name = sm.resource_name
			var zone := _classify_material_zone(surf_mat_name, mesh_inst.name)
			mesh_inst.material_override = zones[zone] as Material
	for child in node.get_children():
		_apply_material_zones_recursive(child, zones)

static func _classify_material_zone(mat_name: String, node_name: String) -> String:
	var ml := mat_name.strip_edges().to_lower()
	if not ml.is_empty():
		if ml.contains("glass"):
			return "glass"
		if ml.contains("emissive") or ml.contains("eye") or ml.contains("liquid"):
			return "emissive"
		if ml.contains("trim"):
			return "trim"
		if ml.contains("secondary") or ml.contains("accent"):
			return "secondary"
		if ml.contains("primary"):
			return "primary"
	var nl := node_name.strip_edges().to_lower()
	if nl.contains("glass") or nl.contains("windshield"):
		return "glass"
	for kw in ["emissive", "eye", "liquid", "flame", "core", "ember", "coal", "brew", "vortex", "crystal", "pearl", "orb", "sigil", "lantern", "headlamp", "gauge", "sight", "rune", "heart", "prism", "needle", "dial", "spore", "telson", "furnace", "sucker", "polyp", "biolum", "throat", "eyespot", "halo"]:
		if nl.contains(kw):
			return "emissive"
	for kw in ["trim", "guard", "tsuba", "habaki", "ricasso", "pommel", "collar", "ferrule", "buckle", "rim", "crest", "brass", "gold", "ring", "trigger", "bolt", "gear", "valve", "rivet", "crown", "stirrup", "hoop", "anvil", "scale", "bow", "clasp", "nock", "stud", "crane", "lockplate", "fluke", "cannon", "rudder", "balcony", "pipe", "horn", "tusk", "fang", "claw", "talon", "antler", "stinger", "beak", "mandible", "hoof", "kanabo", "scythe"]:
		if nl.contains(kw):
			return "trim"
	for kw in ["secondary", "grip", "handle", "haft", "shaft", "stock", "leather", "strap", "wood", "walnut", "sail", "cloth", "fur", "boot", "glove", "thigh", "skirt", "lapel", "tasset", "bellows", "stump", "barrel", "crate", "rope", "string", "tiller", "quiver", "arrow", "coach", "trunk", "spoke", "tunic", "pack", "step", "dais", "buttress", "foundation", "fuller", "forend", "pump", "parchment", "ribbon", "seal", "carapace", "shell", "wing", "mane", "hood", "flipper", "tentacle", "abdomen", "tail", "boiler", "shroud", "sode"]:
		if nl.contains(kw):
			return "secondary"
	return "primary"

static func _build_material_zones(spec: Dictionary) -> Dictionary:
	var cat := String(spec.get("category", "items"))
	var profile := String(spec.get("material_profile", "")).to_upper()
	var pri_hex := String(spec.get("primary_hex", "#8E9AA5"))
	var sec_hex := String(spec.get("secondary_hex", spec.get("accent_hex", "")))
	var trim_hex := String(spec.get("trim_hex", spec.get("accent_hex", "#C89B3C")))
	var em_hex := String(spec.get("emission_hex", spec.get("eye_hex", "")))
	var em_energy := float(spec.get("emission_energy", spec.get("eye_emission_energy", 0.0)))
	var aid := String(spec.get("id", ""))
	var name_l := String(spec.get("name", "")).to_lower()

	var pri_spec := spec.duplicate()
	var sec_spec := spec.duplicate()
	var trim_spec := spec.duplicate()
	var glass_spec := spec.duplicate()
	var em_spec := spec.duplicate()

	if cat in ["weapons", "ammo", "hooks"]:
		pri_spec["emission_energy"] = 0.0
		pri_spec["is_refractive_glass"] = false
		pri_spec["uv1_triplanar"] = false
		pri_spec["uv_scale"] = 1.0
		if profile.contains("TIMBER"):
			sec_spec["primary_hex"] = sec_hex if not sec_hex.is_empty() else "#5C3D28"
			sec_spec["material_profile"] = "wood"
			sec_spec["metallic"] = 0.06
			sec_spec["roughness"] = 0.68
		elif profile.contains("GUNMETAL"):
			sec_spec["primary_hex"] = "#5C3822"
			sec_spec["material_profile"] = "wood"
			sec_spec["metallic"] = 0.05
			sec_spec["roughness"] = 0.62
		elif profile.contains("ARCANE"):
			sec_spec["primary_hex"] = "#362645"
			sec_spec["material_profile"] = "leather"
			sec_spec["metallic"] = 0.20
			sec_spec["roughness"] = 0.52
		else:
			sec_spec["primary_hex"] = "#4E3423"
			sec_spec["material_profile"] = "leather"
			sec_spec["metallic"] = 0.08
			sec_spec["roughness"] = 0.68
		sec_spec["emission_energy"] = 0.0
		sec_spec["uv1_triplanar"] = false
		sec_spec["uv_scale"] = 1.0
		trim_spec["primary_hex"] = trim_hex if (not trim_hex.is_empty() and trim_hex != pri_hex) else "#C89B3C"
		trim_spec["material_profile"] = "brass"
		trim_spec["metallic"] = 0.86
		trim_spec["roughness"] = 0.26
		trim_spec["emission_energy"] = 0.0
		trim_spec["uv1_triplanar"] = false
		trim_spec["uv_scale"] = 1.0
		var wpn_em := em_hex if (not em_hex.is_empty() and em_hex != "#000000") else (sec_hex if not sec_hex.is_empty() else "#FFB84D")
		em_spec["primary_hex"] = wpn_em
		em_spec["emission_hex"] = wpn_em
		em_spec["emission_energy"] = maxf(em_energy, 1.6)
		em_spec["material_profile"] = "crystal"
		em_spec["uv1_triplanar"] = false
	elif cat in ["armor", "attire"]:
		pri_spec["emission_energy"] = 0.0
		pri_spec["uv1_triplanar"] = false
		pri_spec["uv_scale"] = 1.0
		sec_spec["primary_hex"] = sec_hex if not sec_hex.is_empty() else "#3A2C24"
		sec_spec["metallic"] = float(spec.get("metallic", 0.2)) * 0.45
		sec_spec["roughness"] = minf(0.85, float(spec.get("roughness", 0.5)) + 0.15)
		sec_spec["emission_energy"] = 0.0
		sec_spec["uv1_triplanar"] = false
		sec_spec["uv_scale"] = 1.0
		trim_spec["primary_hex"] = trim_hex if not trim_hex.is_empty() else "#C89B3C"
		trim_spec["material_profile"] = "brass" if cat == "armor" else "gold"
		trim_spec["metallic"] = maxf(0.65, float(spec.get("metallic", 0.4)))
		trim_spec["roughness"] = maxf(0.20, float(spec.get("roughness", 0.4)) - 0.12)
		trim_spec["emission_energy"] = 0.0
		trim_spec["uv1_triplanar"] = false
		trim_spec["uv_scale"] = 1.0
		em_spec["primary_hex"] = trim_hex if not trim_hex.is_empty() else "#47CCF5"
		em_spec["emission_hex"] = String(em_spec["primary_hex"])
		em_spec["emission_energy"] = maxf(em_energy, 1.4)
		em_spec["material_profile"] = "crystal"
		em_spec["uv1_triplanar"] = false
	elif cat == "items":
		pri_spec["emission_energy"] = 0.0
		pri_spec["is_refractive_glass"] = false
		if bool(spec.get("is_refractive_glass", false)):
			pri_spec["primary_hex"] = "#C8A75A"
			pri_spec["material_profile"] = "brass"
			pri_spec["metallic"] = 0.82
			pri_spec["roughness"] = 0.28
		elif name_l.contains("obsidian") or name_l.contains("magma") or name_l.contains("beast core"):
			pri_spec["primary_hex"] = "#26222E"
			pri_spec["material_profile"] = "obsidian"
			pri_spec["metallic"] = 0.25
			pri_spec["roughness"] = 0.48
		elif name_l.contains("scroll") or name_l.contains("tarot"):
			pri_spec["primary_hex"] = "#E2D5BA"
			pri_spec["material_profile"] = "cloth"
			pri_spec["metallic"] = 0.04
			pri_spec["roughness"] = 0.80
		elif name_l.contains("scale"):
			pri_spec["primary_hex"] = "#185978"
			pri_spec["material_profile"] = "scales"
			pri_spec["metallic"] = 0.45
			pri_spec["roughness"] = 0.25
		elif name_l.contains("frost"):
			pri_spec["primary_hex"] = "#7EB5DB"
			pri_spec["material_profile"] = "crystal"
			pri_spec["metallic"] = 0.20
			pri_spec["roughness"] = 0.16
		else:
			pri_spec["material_profile"] = "brass"
			pri_spec["metallic"] = 0.78
			pri_spec["roughness"] = 0.30
		sec_spec["primary_hex"] = "#5A3D28"
		sec_spec["material_profile"] = "leather"
		sec_spec["metallic"] = 0.08
		sec_spec["roughness"] = 0.68
		sec_spec["emission_energy"] = 0.0
		sec_spec["is_refractive_glass"] = false
		trim_spec["primary_hex"] = "#D6AD42"
		trim_spec["material_profile"] = "gold"
		trim_spec["metallic"] = 0.86
		trim_spec["roughness"] = 0.24
		trim_spec["emission_energy"] = 0.0
		trim_spec["is_refractive_glass"] = false
		var item_em := em_hex if not em_hex.is_empty() else "#9E66FA"
		em_spec["primary_hex"] = item_em
		em_spec["emission_hex"] = item_em
		em_spec["emission_energy"] = em_energy
		em_spec["is_refractive_glass"] = false
		em_spec["material_profile"] = "crystal"
	elif cat in ["stations", "vehicles"]:
		pri_spec["emission_energy"] = 0.0
		pri_spec["is_refractive_glass"] = false
		sec_spec["emission_energy"] = 0.0
		sec_spec["is_refractive_glass"] = false
		trim_spec["emission_energy"] = 0.0
		trim_spec["is_refractive_glass"] = false
		match aid:
			"prop_01":
				pri_spec["primary_hex"] = "#4A464C"; pri_spec["material_profile"] = "stone"; pri_spec["metallic"] = 0.12; pri_spec["roughness"] = 0.82
				sec_spec["primary_hex"] = "#5C3D28"; sec_spec["material_profile"] = "wood"; sec_spec["metallic"] = 0.08; sec_spec["roughness"] = 0.72
				trim_spec["primary_hex"] = "#3A3F47"; trim_spec["material_profile"] = "iron"; trim_spec["metallic"] = 0.88; trim_spec["roughness"] = 0.34
			"prop_02":
				pri_spec["primary_hex"] = "#6B4E35"; pri_spec["material_profile"] = "brass"; pri_spec["metallic"] = 0.76; pri_spec["roughness"] = 0.34
				sec_spec["primary_hex"] = "#333840"; sec_spec["material_profile"] = "iron"; sec_spec["metallic"] = 0.82; sec_spec["roughness"] = 0.42
				trim_spec["primary_hex"] = "#C89B3C"; trim_spec["material_profile"] = "gold"; trim_spec["metallic"] = 0.86; trim_spec["roughness"] = 0.26
			"prop_03":
				pri_spec["primary_hex"] = "#6E4A2E"; pri_spec["material_profile"] = "wood"; pri_spec["metallic"] = 0.05; pri_spec["roughness"] = 0.72
				sec_spec["primary_hex"] = "#8B2635"; sec_spec["material_profile"] = "cloth"; sec_spec["metallic"] = 0.04; sec_spec["roughness"] = 0.78
				trim_spec["primary_hex"] = "#C89B3C"; trim_spec["material_profile"] = "brass"; trim_spec["metallic"] = 0.84; trim_spec["roughness"] = 0.28
			"prop_04":
				pri_spec["primary_hex"] = "#2B263B"; pri_spec["material_profile"] = "obsidian"; pri_spec["metallic"] = 0.22; pri_spec["roughness"] = 0.62
				sec_spec["primary_hex"] = "#424652"; sec_spec["material_profile"] = "stone"; sec_spec["metallic"] = 0.08; sec_spec["roughness"] = 0.80
				trim_spec["primary_hex"] = "#C89B3C"; trim_spec["material_profile"] = "gold"; trim_spec["metallic"] = 0.85; trim_spec["roughness"] = 0.26
			"prop_05":
				pri_spec["primary_hex"] = "#9E7538"; pri_spec["material_profile"] = "brass"; pri_spec["metallic"] = 0.86; pri_spec["roughness"] = 0.30
				sec_spec["primary_hex"] = "#3F454F"; sec_spec["material_profile"] = "iron"; sec_spec["metallic"] = 0.88; sec_spec["roughness"] = 0.34
				trim_spec["primary_hex"] = "#D6AD42"; trim_spec["material_profile"] = "gold"; trim_spec["metallic"] = 0.90; trim_spec["roughness"] = 0.24
			"prop_06":
				pri_spec["primary_hex"] = "#3E4550"; pri_spec["material_profile"] = "iron"; pri_spec["metallic"] = 0.86; pri_spec["roughness"] = 0.32
				sec_spec["primary_hex"] = "#5E3B23"; sec_spec["material_profile"] = "wood"; sec_spec["metallic"] = 0.06; sec_spec["roughness"] = 0.60
				trim_spec["primary_hex"] = "#C89B3C"; trim_spec["material_profile"] = "brass"; trim_spec["metallic"] = 0.88; trim_spec["roughness"] = 0.25
			"prop_07":
				pri_spec["primary_hex"] = "#634027"; pri_spec["material_profile"] = "wood"; pri_spec["metallic"] = 0.05; pri_spec["roughness"] = 0.74
				sec_spec["primary_hex"] = "#E6DEC8"; sec_spec["material_profile"] = "cloth"; sec_spec["metallic"] = 0.02; sec_spec["roughness"] = 0.84
				trim_spec["primary_hex"] = "#C89B3C"; trim_spec["material_profile"] = "brass"; trim_spec["metallic"] = 0.84; trim_spec["roughness"] = 0.28
			_:
				pri_spec["primary_hex"] = "#323542"; pri_spec["material_profile"] = "stone"; pri_spec["metallic"] = 0.14; pri_spec["roughness"] = 0.76
				sec_spec["primary_hex"] = "#4B4E5C"; sec_spec["material_profile"] = "stone"; sec_spec["metallic"] = 0.10; sec_spec["roughness"] = 0.80
				trim_spec["primary_hex"] = "#D6AD42"; trim_spec["material_profile"] = "gold"; trim_spec["metallic"] = 0.88; trim_spec["roughness"] = 0.24
		var prop_em := em_hex if not em_hex.is_empty() else "#47CCF5"
		em_spec["primary_hex"] = prop_em
		em_spec["emission_hex"] = prop_em
		em_spec["emission_energy"] = em_energy
		em_spec["material_profile"] = "crystal"
	else:
		# Mobs: organic/construct 60/30/10 zoning + glowing eye/weak-point core
		var mob_cls := String(spec.get("class", "")).to_lower()
		var mob_rig := String(spec.get("rig_archetype", "")).to_lower()
		var mob_metal := float(spec.get("metallic", 0.15))
		var mob_rough := float(spec.get("roughness", 0.65))
		var acc_hex := String(spec.get("accent_hex", pri_hex))

		pri_spec["emission_energy"] = 0.0
		pri_spec["material_profile"] = resolve_material_profile(spec)
		pri_spec["uv1_triplanar"] = false
		pri_spec["uv_scale"] = 1.0

		sec_spec["primary_hex"] = acc_hex
		sec_spec["emission_energy"] = 0.0
		sec_spec["metallic"] = maxf(0.02, mob_metal * 0.75)
		sec_spec["roughness"] = minf(0.92, mob_rough + 0.08)
		sec_spec["material_profile"] = _resolve_mob_organic_profile(spec, "secondary")
		sec_spec["uv1_triplanar"] = false
		sec_spec["uv_scale"] = 1.0

		trim_spec["emission_energy"] = 0.0
		trim_spec["material_profile"] = _resolve_mob_organic_profile(spec, "trim")
		trim_spec["uv1_triplanar"] = false
		trim_spec["uv_scale"] = 1.0
		if mob_cls.contains("construct") and mob_metal >= 0.5:
			trim_spec["primary_hex"] = "#E0AD3D"
			trim_spec["metallic"] = 0.88
			trim_spec["roughness"] = 0.26
		elif mob_cls.contains("oni") or mob_rig == "oni":
			trim_spec["primary_hex"] = acc_hex
			trim_spec["metallic"] = maxf(0.45, mob_metal)
			trim_spec["roughness"] = maxf(0.22, mob_rough - 0.06)
		elif mob_cls.contains("insect"):
			trim_spec["primary_hex"] = acc_hex
			trim_spec["metallic"] = maxf(0.25, mob_metal * 0.85)
			trim_spec["roughness"] = maxf(0.22, mob_rough - 0.10)
		elif mob_cls.contains("spirit"):
			trim_spec["primary_hex"] = acc_hex
			trim_spec["metallic"] = 0.18
			trim_spec["roughness"] = 0.30
		elif name_l.contains("alpha") or name_l.contains("taros"):
			trim_spec["primary_hex"] = "#E8C458"
			trim_spec["metallic"] = 0.52
			trim_spec["roughness"] = 0.32
		elif mob_cls.contains("construct"):
			trim_spec["primary_hex"] = "#7B828E"
			trim_spec["metallic"] = 0.18
			trim_spec["roughness"] = 0.65
		else:
			trim_spec["primary_hex"] = "#D8CEB8"
			trim_spec["metallic"] = 0.06
			trim_spec["roughness"] = 0.44

		var mob_em := em_hex if not em_hex.is_empty() else "#FFFFFF"
		em_spec["primary_hex"] = mob_em
		em_spec["emission_hex"] = mob_em
		em_spec["emission_energy"] = maxf(em_energy, 1.8)
		em_spec["material_profile"] = "crystal"

	glass_spec["primary_hex"] = "#E0F0FF"
	glass_spec["material_profile"] = "glass"
	glass_spec["roughness"] = 0.08
	glass_spec["metallic"] = 0.10
	glass_spec["emission_energy"] = 0.0
	glass_spec["is_refractive_glass"] = true

	return {
		"primary": build_material(pri_spec),
		"secondary": build_material(sec_spec),
		"trim": build_material(trim_spec),
		"glass": build_material(glass_spec),
		"emissive": build_material(em_spec),
	}

static func _resolve_mob_organic_profile(spec: Dictionary, zone: String = "primary") -> String:
	var sp := String(spec.get("species_name", spec.get("name", ""))).to_lower()
	var cls_l := String(spec.get("class", "")).to_lower()
	var rig_l := String(spec.get("rig_archetype", "")).to_lower()
	var metallic_val := float(spec.get("metallic", 0.1))

	if zone == "trim":
		if cls_l.contains("construct") and metallic_val >= 0.5:
			return "gold"
		if cls_l.contains("oni") or rig_l == "oni":
			return "oni_obsidian_lacquer"
		if cls_l.contains("insect"):
			return "chitin"
		if sp.contains("gargoyle") or sp.contains("magma"):
			return "obsidian"
		if sp.contains("alpha") or sp.contains("taros"):
			return "gold"
		return "bone"

	if zone == "secondary":
		if sp.contains("mossback") or sp.contains("gargoyle") or sp.contains("magma"):
			return "stone"
		if sp.contains("clockwork") or sp.contains("steam"):
			return "iron"
		if cls_l.contains("aquatic"):
			return "abyssal_biolum_scales"
		if cls_l.contains("oni") or rig_l == "oni":
			return "oni_obsidian_lacquer"
		if cls_l.contains("insect") and not sp.contains("moth"):
			return "chitin"
		if cls_l.contains("dragon") or cls_l.contains("reptile") or rig_l in ["raptor", "alpha_rex", "wyvern", "serpent"]:
			return "scales"
		return "fur"

	# Primary zone organic resolution (overrides inherited FORGED_STEEL_BLADE on mobs)
	if cls_l.contains("construct"):
		return "brass" if metallic_val >= 0.5 else "stone"
	if sp.contains("cinder_moth") or sp.contains("cinder moth"):
		return "fur"
	if cls_l.contains("insect"):
		return "chitin"
	if cls_l.contains("aquatic"):
		return "abyssal_biolum_scales"
	if cls_l.contains("oni") or rig_l == "oni":
		return "oni_obsidian_lacquer"
	if cls_l.contains("dragon") or cls_l.contains("reptile") or rig_l in ["raptor", "alpha_rex", "wyvern", "serpent"]:
		return "scales"
	return "fur"

static func resolve_material_profile(spec: Dictionary) -> String:
	var profile := String(spec.get("material_profile", "")).strip_edges().to_lower()
	if String(spec.get("category", "")) == "mobs" and (profile.is_empty() or profile == "forged_steel_blade"):
		return _resolve_mob_organic_profile(spec, "primary")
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
	var w := dimensions.x
	var h := dimensions.y
	var d := dimensions.z
	var zones := _build_material_zones(spec)
	var primary: Material = zones["primary"] as Material
	var secondary: Material = zones["secondary"] as Material
	var trim: Material = zones["trim"] as Material
	var emissive: Material = zones["emissive"] as Material

	var skeleton := Skeleton3D.new()
	skeleton.name = "CreatureSkeleton"
	root.add_child(skeleton)
	var archetype := String(spec.get("rig_archetype", "quadruped"))
	var species := String(spec.get("species_name", spec.get("name", "")))
	var bone_names := _creature_bones(archetype)
	for index in range(bone_names.size()):
		skeleton.add_bone(bone_names[index])
		skeleton.set_bone_rest(index, Transform3D(Basis(), Vector3(0.0, float(index) * 0.12, 0.0)))

	var sock_name := String(spec.get("vfx_socket_name", "VFX_Origin"))
	var sock_pos := Vector3(0.0, h * 0.55, 0.0)

	if archetype == "serpent":
		for si in range(6):
			var t := float(si) / 5.0
			var sz := lerpf(-0.28 * d, 0.44 * d, t)
			var sx := sin(t * TAU * 1.3) * 0.24 * w
			var sy := lerpf(0.55 * h, 0.14 * h, minf(t * 2.2, 1.0))
			var rad := w * lerpf(0.16, 0.05, t)
			root.add_child(_mesh_sphere("Coil_%d" % si, Vector3(rad, rad * 0.9, d * 0.13), Vector3(sx, sy, sz), primary))
		root.add_child(_mesh_box("Cranium", Vector3(w * 0.28, h * 0.16, d * 0.15), Vector3(0.0, h * 0.78, -d * 0.34), primary))
		root.add_child(_mesh_box("Snout_Wedge", Vector3(w * 0.18, h * 0.10, d * 0.14), Vector3(0.0, h * 0.75, -d * 0.44), secondary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.04, h * 0.035, d * 0.03), Vector3(side * w * 0.11, h * 0.81, -d * 0.41), emissive))
			if species == "Mirage_Serpent":
				root.add_child(_mesh_box("Hood_%s" % side, Vector3(w * 0.32, h * 0.24, d * 0.06), Vector3(side * w * 0.24, h * 0.60, -d * 0.26), secondary, Vector3(0.18, side * 0.25, 0.0)))
			elif species in ["Sea_Serpent", "Reef_Leviathan"]:
				root.add_child(_mesh_box("Flipper_%s" % side, Vector3(w * 0.36, h * 0.05, d * 0.18), Vector3(side * w * 0.28, h * 0.32, -d * 0.14), secondary, Vector3(0.0, -side * 0.3, 0.0)))
		if species == "Solar_Basilisk":
			for fi in range(5):
				var ang := -0.9 + float(fi) * 0.45
				root.add_child(_mesh_tapered_cylinder("Frill_%d" % fi, 0.01, w * 0.05, h * 0.24, Vector3(sin(ang) * w * 0.28, h * 0.86, -d * 0.30), emissive if fi % 2 == 0 else trim, Vector3(0.0, 0.0, -ang), 5))
		elif species == "Reef_Leviathan":
			for ci in range(4):
				root.add_child(_mesh_tapered_cylinder("Coral_%d" % ci, 0.02, w * 0.06, h * 0.30, Vector3(0.0, h * 0.48, (-0.1 + float(ci) * 0.14) * d), emissive if ci % 2 == 0 else secondary, Vector3.ZERO, 5))
		sock_pos = Vector3(0.0, h * 0.74, -d * 0.45) if species != "Reef_Leviathan" else Vector3(0.0, h * 0.65, 0.0)
	elif archetype == "arachnid":
		var is_mantis := (species == "Emerald_Mantis")
		var is_scorp := (species == "Sunscale_Scorpion")
		var y_body := h * (0.48 if is_mantis else 0.38)
		root.add_child(_mesh_sphere("Thorax", Vector3(w * 0.22, h * 0.16, d * 0.20), Vector3(0.0, y_body, -d * 0.06), primary))
		root.add_child(_mesh_sphere("Abdomen", Vector3(w * 0.25, h * 0.19, d * 0.24), Vector3(0.0, y_body + h * 0.04, d * 0.18), secondary))
		var head_pos := Vector3(0.0, h * 0.80 if is_mantis else y_body + h * 0.06, -d * (0.30 if is_mantis else 0.25))
		root.add_child(_mesh_box("Cranium", Vector3(w * 0.22, h * 0.14, d * 0.14), head_pos, primary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.05, h * 0.05, d * 0.05), head_pos + Vector3(side * w * 0.10, h * 0.02, -d * 0.06), emissive))
			if is_mantis:
				root.add_child(_mesh_tapered_cylinder("Scythe_%s" % side, 0.01, w * 0.045, h * 0.44, Vector3(side * w * 0.18, h * 0.50, -d * 0.36), trim, Vector3(0.55, 0.0, 0.0), 6))
			elif is_scorp:
				root.add_child(_mesh_box("Pincer_%s" % side, Vector3(w * 0.13, h * 0.10, d * 0.18), Vector3(side * w * 0.28, y_body, -d * 0.38), secondary))
		var leg_rows := 2 if is_mantis else 3
		for li in range(leg_rows):
			var lz := (float(li) - float(leg_rows - 1) * 0.5) * d * 0.15
			for side in [-1.0, 1.0]:
				root.add_child(_mesh_tapered_cylinder("Leg_%d_%s" % [li, side], w * 0.025, w * 0.042, w * 0.36, Vector3(side * w * 0.34, y_body * 0.52, lz), primary, Vector3(0.0, 0.0, side * 0.85), 6))
		if is_scorp:
			root.add_child(_mesh_cylinder("Scorpion_Tail", w * 0.07, h * 0.56, Vector3(0.0, h * 0.68, d * 0.30), secondary, Vector3(-0.45, 0.0, 0.0), 8))
			root.add_child(_mesh_sphere("Stinger_Bulb", Vector3(w * 0.06, h * 0.07, d * 0.07), Vector3(0.0, h * 0.92, -d * 0.04), emissive))
			sock_pos = Vector3(0.0, h * 0.85, -d * 0.14)
		elif is_mantis:
			sock_pos = Vector3(0.0, h * 0.40, -d * 0.44)
	elif archetype in ["wyvern", "raptor", "alpha_rex"]:
		var is_wyvern := (archetype == "wyvern")
		var is_moth := (species == "Cinder_Moth")
		var y_chest := h * 0.50
		root.add_child(_mesh_sphere("Ribcage", Vector3(w * (0.18 if is_wyvern else 0.25), h * 0.20, d * 0.24), Vector3(0.0, y_chest, -d * 0.06), primary))
		root.add_child(_mesh_sphere("Haunches", Vector3(w * (0.16 if is_wyvern else 0.23), h * 0.17, d * 0.16), Vector3(0.0, h * 0.43, d * 0.10), primary))
		var head_pos := Vector3(0.0, h * (0.48 if is_moth else 0.80), -d * 0.30)
		root.add_child(_mesh_box("Cranium", Vector3(w * (0.16 if is_wyvern else 0.34), h * 0.18, d * 0.16), head_pos, primary))
		root.add_child(_mesh_box("Snout_Wedge", Vector3(w * (0.11 if is_wyvern else 0.22), h * 0.10, d * 0.16), head_pos + Vector3(0.0, -h * 0.02, -d * 0.13), secondary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.035, h * 0.035, d * 0.035), head_pos + Vector3(side * w * 0.08, h * 0.03, -d * 0.08), emissive))
			if is_wyvern:
				var wing_y := h * (0.60 if is_moth else 0.72)
				var wing_z := -d * 0.02 if is_moth else 0.0
				root.add_child(_mesh_box("Wing_%s" % side, Vector3(w * 0.42, h * 0.05, d * 0.34), Vector3(side * w * 0.28, wing_y, wing_z), secondary, Vector3(0.0, 0.0, side * 0.28)))
			else:
				root.add_child(_mesh_tapered_cylinder("Arm_%s" % side, w * 0.03, w * 0.045, h * 0.22, Vector3(side * w * 0.25, y_chest - h * 0.12, -d * 0.16), trim, Vector3(0.6, 0.0, 0.0), 6))
			if not is_moth:
				root.add_child(_mesh_tapered_cylinder("Leg_%s" % side, w * 0.06, w * 0.10, h * 0.44, Vector3(side * w * (0.17 if is_wyvern else 0.32), h * 0.22, d * 0.04), primary, Vector3.ZERO, 8))
		root.add_child(_mesh_tapered_cylinder("Tail", 0.02, w * 0.10, d * 0.40, Vector3(0.0, h * 0.46, d * 0.30), secondary, Vector3(-PI * 0.48, 0.0, 0.0), 8))
		sock_pos = Vector3(0.0, h * 0.60, -d * 0.02) if is_moth else (head_pos + Vector3(0.0, -h * 0.05, -d * 0.18))
	elif archetype in ["oni", "golem", "titan"] and species != "Glacial_Mammoth" and species != "Abyssal_Kraken":
		root.add_child(_mesh_tapered_cylinder("Torso", w * 0.24, w * 0.17, h * 0.32, Vector3(0.0, h * 0.62, 0.0), primary, Vector3.ZERO, 12))
		root.add_child(_mesh_sphere("Chest_Core", Vector3(w * 0.10, h * 0.09, d * 0.08), Vector3(0.0, h * 0.65, -d * 0.22), emissive))
		root.add_child(_mesh_box("Cranium", Vector3(w * 0.24, h * 0.16, d * 0.22), Vector3(0.0, h * 0.86, -d * 0.06), primary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.035, h * 0.03, d * 0.03), Vector3(side * w * 0.07, h * 0.86, -d * 0.18), emissive))
			root.add_child(_mesh_box("Pauldron_%s" % side, Vector3(w * 0.20, h * 0.12, d * 0.30), Vector3(side * w * 0.33, h * 0.74, 0.0), secondary, Vector3(0.0, 0.0, -side * 0.22)))
			root.add_child(_mesh_tapered_cylinder("Arm_%s" % side, w * 0.06, w * 0.08, h * 0.36, Vector3(side * w * 0.36, h * 0.50, -d * 0.14), secondary, Vector3(0.45, 0.0, 0.0), 8))
			root.add_child(_mesh_tapered_cylinder("Leg_%s" % side, w * 0.08, w * 0.10, h * 0.42, Vector3(side * w * 0.17, h * 0.21, 0.0), primary, Vector3.ZERO, 8))
			if archetype == "oni":
				root.add_child(_mesh_tapered_cylinder("Horn_%s" % side, 0.01, w * 0.03, h * 0.15, Vector3(side * w * 0.11, h * 0.96, -d * 0.06), trim, Vector3(-0.2, 0.0, -side * 0.3), 6))
		sock_pos = Vector3(0.0, h * 0.65, -d * 0.24)
	elif species == "Abyssal_Kraken":
		root.add_child(_mesh_sphere("Kraken_Mantle", Vector3(w * 0.24, h * 0.30, d * 0.24), Vector3(0.0, h * 0.70, 0.0), primary))
		root.add_child(_mesh_sphere("Kraken_Head", Vector3(w * 0.19, h * 0.16, d * 0.19), Vector3(0.0, h * 0.40, 0.0), primary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.05, h * 0.04, d * 0.04), Vector3(side * w * 0.13, h * 0.44, -d * 0.17), emissive))
		for ti in range(8):
			var ang := float(ti) * TAU / 8.0
			root.add_child(_mesh_tapered_cylinder("Tentacle_%02d" % (ti + 1), w * 0.02, w * 0.06, w * 0.44, Vector3(cos(ang) * w * 0.30, h * 0.16, sin(ang) * d * 0.30), secondary if ti % 2 == 1 else primary, Vector3(sin(ang) * 1.1, 0.0, -cos(ang) * 1.1), 8))
		sock_pos = Vector3(0.0, h * 0.32, -d * 0.45)
	else:
		# Quadrupeds + Glacial_Mammoth
		var is_mammoth := (species == "Glacial_Mammoth")
		var y_b := h * 0.44
		root.add_child(_mesh_sphere("Ribcage", Vector3(w * 0.30, h * 0.24, d * 0.28), Vector3(0.0, y_b + h * 0.06, -d * 0.06), primary))
		root.add_child(_mesh_sphere("Haunches", Vector3(w * 0.26, h * 0.20, d * 0.20), Vector3(0.0, y_b + h * 0.04, d * 0.18), primary))
		var head_pos := Vector3(0.0, h * (0.74 if species == "Glimmer_Stag" else 0.64), -d * 0.33)
		root.add_child(_mesh_box("Cranium", Vector3(w * 0.26, h * 0.20, d * 0.18), head_pos, primary))
		root.add_child(_mesh_box("Snout_Wedge", Vector3(w * 0.18, h * 0.13, d * 0.14), head_pos + Vector3(0.0, -h * 0.03, -d * 0.12), secondary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_sphere("Eye_%s" % side, Vector3(w * 0.04, h * 0.04, d * 0.04), head_pos + Vector3(side * w * 0.11, h * 0.03, -d * 0.08), emissive))
			if species == "Glimmer_Stag":
				root.add_child(_mesh_tapered_cylinder("Antler_%s" % side, 0.01, w * 0.04, h * 0.32, head_pos + Vector3(side * w * 0.22, h * 0.20, d * 0.02), emissive, Vector3(0.0, 0.0, -side * 0.45), 6))
			elif is_mammoth:
				root.add_child(_mesh_tapered_cylinder("Tusk_%s" % side, 0.015, w * 0.05, d * 0.36, head_pos + Vector3(side * w * 0.22, -h * 0.10, -d * 0.12), trim, Vector3(PI * 0.32, -side * 0.25, 0.0), 8))
		if species in ["Mossback_Strider", "Dune_Carapace", "Tide_Snapper"]:
			root.add_child(_mesh_sphere("Carapace_Shell", Vector3(w * 0.44, h * 0.22, d * 0.32), Vector3(0.0, y_b + h * 0.26, d * 0.02), secondary))
			if species == "Mossback_Strider":
				root.add_child(_mesh_tapered_cylinder("Spore_Pod", 0.01, w * 0.06, h * 0.20, Vector3(0.0, h * 0.86, d * 0.02), emissive, Vector3.ZERO, 6))
		if is_mammoth:
			root.add_child(_mesh_tapered_cylinder("Trunk", w * 0.035, w * 0.07, h * 0.46, head_pos + Vector3(0.0, -h * 0.20, -d * 0.14), primary, Vector3(-0.2, 0.0, 0.0), 8))
		for index in range(4):
			var side := -1.0 if index % 2 == 0 else 1.0
			var z_off := (-0.16 if index < 2 else 0.18) * d
			root.add_child(_mesh_tapered_cylinder("Leg_%d" % index, w * 0.07, w * 0.10, h * 0.44, Vector3(side * w * 0.28, h * 0.22, z_off), primary, Vector3.ZERO, 8))
		root.add_child(_mesh_tapered_cylinder("Tail", 0.015, w * 0.05, d * 0.28, Vector3(0.0, y_b + h * 0.04, d * 0.36), secondary, Vector3(-PI * 0.45, 0.0, 0.0), 6))
		sock_pos = Vector3(0.0, h * 0.90, 0.0) if species == "Mossback_Strider" else head_pos + Vector3(0.0, 0.0, -d * 0.16)

	_add_named_socket(root, sock_name, sock_pos, spec)
	_add_named_socket(root, "VFX_Origin", Vector3(0.0, h * 0.55, 0.0), spec)

static func _build_humanoid(root: Node3D, spec: Dictionary, body_type: String = "male") -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var w := dimensions.x
	var h := dimensions.y
	var d := dimensions.z

	var zones := _build_material_zones(spec)
	var primary: Material = zones["primary"] as Material
	var secondary: Material = zones["secondary"] as Material
	var trim: Material = zones["trim"] as Material
	var emissive: Material = zones["emissive"] as Material
	var category := String(spec.get("category", "armor"))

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

	var is_female := (body_type == "female")
	var shoulder_w := w * (0.90 if is_female else 1.0)
	var waist_w := w * (0.86 if is_female else 1.0)

	# 1. Core Torso + Tension-Bridged Breastplate / Tunic + Standing Collar + Coat Lapels
	var torso := _mesh_tapered_cylinder("Torso", shoulder_w * 0.21, waist_w * 0.17, h * 0.27, Vector3(0.0, h * 0.67, 0.0), primary, Vector3.ZERO, 16)
	torso.scale = Vector3(1.0, 1.0, clampf(d / maxf(w * 0.42, 0.1) * 0.64, 0.48, 0.72))
	root.add_child(torso)

	var torso_z_scale := clampf(d / maxf(w * 0.42, 0.1) * 0.64, 0.48, 0.72)
	var plate_z_scale := clampf(d / maxf(w * 0.42, 0.1) * 0.56, 0.44, 0.68)
	var chest_upper := _mesh_tapered_cylinder("Breastplate" if is_armor else "Under_Tunic", shoulder_w * 0.22, waist_w * 0.19, h * 0.13, Vector3(0.0, h * 0.725, -d * 0.06), primary if is_armor else secondary, Vector3.ZERO, 14)
	chest_upper.scale = Vector3(1.0, 1.0, plate_z_scale)
	root.add_child(chest_upper)
	var chest_plackart := _mesh_tapered_cylinder("Breastplate_Plackart" if is_armor else "Tunic_Mid", waist_w * 0.195, waist_w * 0.175, h * 0.09, Vector3(0.0, h * 0.635, -d * 0.055), secondary if is_armor else primary, Vector3.ZERO, 14)
	chest_plackart.scale = Vector3(1.0, 1.0, plate_z_scale)
	root.add_child(chest_plackart)
	if is_armor:
		var chest_rim := _mesh_tapered_cylinder("Breastplate_Rim", shoulder_w * 0.225, shoulder_w * 0.215, h * 0.022, Vector3(0.0, h * 0.78, -d * 0.06), trim, Vector3.ZERO, 14)
		chest_rim.scale = Vector3(1.0, 1.0, plate_z_scale)
		root.add_child(chest_rim)
		root.add_child(_mesh_box("Sternal_Keel", Vector3(shoulder_w * 0.055, h * 0.18, d * 0.10), Vector3(0.0, h * 0.69, -d * 0.28), emissive if is_exotic else trim))
	root.add_child(_mesh_tapered_cylinder("Gorget_Collar", shoulder_w * 0.115, shoulder_w * 0.135, h * 0.055, Vector3(0.0, h * 0.805, 0.0), trim if is_armor else secondary, Vector3.ZERO, 14))

	for side in [-1.0, 1.0]:
		var lapel := _mesh_box("Coat_Lapel_%s" % side, Vector3(shoulder_w * 0.075, h * 0.22, d * 0.10), Vector3(side * shoulder_w * 0.095, h * 0.69, -d * 0.26), secondary if is_armor else primary, Vector3(0.0, 0.0, -side * 0.22))
		root.add_child(lapel)
		root.add_child(_mesh_box("Lapel_Trim_%s" % side, Vector3(shoulder_w * 0.022, h * 0.21, d * 0.05), Vector3(side * shoulder_w * 0.075, h * 0.69, -d * 0.30), trim, Vector3(0.0, 0.0, -side * 0.22)))

	# Coat Skirt / Armored Hip Tassets
	var skirt_h := h * (0.34 if is_robe else (0.28 if not is_heavy else 0.20))
	var skirt_y := h * (0.41 if is_robe else (0.44 if not is_heavy else 0.48))
	root.add_child(_mesh_box("Coat_Skirt_Back", Vector3(waist_w * (0.44 if is_robe else 0.38), skirt_h, d * 0.16), Vector3(0.0, skirt_y, d * 0.20), primary, Vector3(0.14, 0.0, 0.0)))
	for side in [-1.0, 1.0]:
		var tasset := _mesh_box("Tasset_Skirt_%s" % side, Vector3(waist_w * 0.14, skirt_h * 0.86, d * 0.34), Vector3(side * waist_w * 0.21, skirt_y + h * 0.02, 0.02), secondary if is_heavy else primary, Vector3(0.0, 0.0, side * 0.16))
		root.add_child(tasset)

	# 2. Layered Pauldrons (armor) / Ceremonial Shoulder Mantle (attire)
	for side in [-1.0, 1.0]:
		var pauldron_w := shoulder_w * (0.22 if is_robe else (0.20 if is_heavy else 0.17))
		var pauldron_d := d * (0.58 if is_robe else 0.48)
		root.add_child(_mesh_box("Pauldron_Upper_%s" % side, Vector3(pauldron_w, h * 0.065, pauldron_d), Vector3(side * shoulder_w * 0.28, h * 0.785, 0.0), primary if is_armor else secondary, Vector3(0.0, 0.0, -side * 0.24)))
		root.add_child(_mesh_box("Pauldron_Lower_%s" % side, Vector3(pauldron_w * 0.92, h * 0.055, pauldron_d * 0.94), Vector3(side * shoulder_w * 0.32, h * 0.742, 0.0), secondary if is_armor else primary, Vector3(0.0, 0.0, -side * 0.34)))
		root.add_child(_mesh_box("Pauldron_Rim_%s" % side, Vector3(pauldron_w * 0.98, h * 0.020, pauldron_d * 0.98), Vector3(side * shoulder_w * 0.325, h * 0.720, 0.0), trim, Vector3(0.0, 0.0, -side * 0.34)))
		if is_exotic:
			root.add_child(_mesh_box("Pauldron_Crest_%s" % side, Vector3(shoulder_w * 0.05, h * 0.11, d * 0.22), Vector3(side * shoulder_w * 0.33, h * 0.835, 0.02), emissive, Vector3(0.0, 0.0, -side * 0.42)))

	if subcat == "Steampunk":
		root.add_child(_mesh_box("Steam_Pack", Vector3(shoulder_w * 0.26, h * 0.18, d * 0.28), Vector3(0.0, h * 0.69, d * 0.28), secondary))
		for side in [-1.0, 1.0]:
			root.add_child(_mesh_cylinder("Steam_Valve_%s" % side, shoulder_w * 0.032, h * 0.16, Vector3(side * shoulder_w * 0.09, h * 0.76, d * 0.32), emissive))

	# 3. Belt, Sash & Clasp Cinch
	root.add_child(_mesh_box("Trim_Belt", Vector3(waist_w * 0.41, h * 0.052, d * 0.56), Vector3(0.0, h * 0.555, 0.0), secondary))
	root.add_child(_mesh_box("Belt_Trim_Band", Vector3(waist_w * 0.425, h * 0.020, d * 0.58), Vector3(0.0, h * 0.555, 0.0), trim))
	root.add_child(_mesh_box("Belt_Buckle", Vector3(waist_w * 0.085, h * 0.055, d * 0.09), Vector3(0.0, h * 0.555, -d * 0.29), trim))
	root.add_child(_mesh_box("Sash_Diagonal", Vector3(waist_w * 0.065, h * 0.30, d * 0.56), Vector3(0.0, h * 0.68, 0.0), trim, Vector3(0.0, 0.0, 0.68)))

	# 4. Articulated Upper Arms, Forearm Gauntlets / Cuffs & Gloves
	for side in [-1.0, 1.0]:
		root.add_child(_mesh_tapered_cylinder("UpperArm_%s" % side, shoulder_w * 0.072, shoulder_w * 0.060, h * 0.15, Vector3(side * shoulder_w * 0.31, h * 0.66, 0.0), primary))
		root.add_child(_mesh_tapered_cylinder("Forearm_Gauntlet_%s" % side, shoulder_w * 0.058, shoulder_w * 0.068, h * 0.145, Vector3(side * shoulder_w * 0.32, h * 0.515, -d * 0.05), secondary if is_armor else primary, Vector3(0.14, 0.0, 0.0)))
		root.add_child(_mesh_tapered_cylinder("Cuff_Lip_%s" % side, shoulder_w * 0.072, shoulder_w * 0.075, h * 0.026, Vector3(side * shoulder_w * 0.32, h * 0.455, -d * 0.07), trim, Vector3(0.14, 0.0, 0.0)))
		root.add_child(_mesh_box("Glove_Hand_%s" % side, Vector3(shoulder_w * 0.070, h * 0.055, d * 0.16), Vector3(side * shoulder_w * 0.32, h * 0.415, -d * 0.09), secondary))

	# 5. Thighs, Greaves, Knee Cops & Grounded Boots
	for side in [-1.0, 1.0]:
		root.add_child(_mesh_tapered_cylinder("Thigh_%s" % side, waist_w * 0.090, waist_w * 0.070, h * 0.22, Vector3(side * waist_w * 0.145, h * 0.39, 0.0), secondary))
		root.add_child(_mesh_tapered_cylinder("Greave_%s" % side, waist_w * 0.074, waist_w * 0.055, h * 0.20, Vector3(side * waist_w * 0.145, h * 0.185, 0.01), primary if is_armor else secondary))
		root.add_child(_mesh_box("KneeCop_%s" % side, Vector3(waist_w * 0.105, h * 0.048, d * 0.22), Vector3(side * waist_w * 0.145, h * 0.285, -d * 0.09), trim))
		root.add_child(_mesh_box("Foot_%s" % side, Vector3(waist_w * 0.125, h * 0.062, d * 0.48), Vector3(side * waist_w * 0.145, h * 0.055, -d * 0.10), secondary))
		root.add_child(_mesh_box("BootSole_%s" % side, Vector3(waist_w * 0.132, h * 0.024, d * 0.50), Vector3(side * waist_w * 0.145, h * 0.018, -d * 0.10), trim if is_armor else secondary))

static func _build_weapon(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var length := float(spec.get("length_m", dimensions.z))
	var w := dimensions.x
	var h := dimensions.y
	var zones := _build_material_zones(spec)
	var primary: Material = zones["primary"] as Material
	var secondary: Material = zones["secondary"] as Material
	var trim: Material = zones["trim"] as Material
	var emissive: Material = zones["emissive"] as Material
	var asset_id := String(spec.get("id", "wpn_01"))
	var category := String(spec.get("category", "weapons"))

	if category == "hooks":
		root.add_child(_mesh_tapered_cylinder("Winch_Housing", 0.028, 0.024, length * 0.54, Vector3(0.0, 0.0, length * 0.08), primary, Vector3(PI * 0.5, 0.0, 0.0), 10))
		root.add_child(_mesh_torus("Tether_Eye", 0.024, 0.006, Vector3(0.0, 0.0, length * 0.34), trim))
		root.add_child(_mesh_cylinder("Anchor_Collar", 0.036, 0.06, Vector3(0.0, 0.0, -length * 0.18), trim, Vector3(PI * 0.5, 0.0, 0.0), 10))
		root.add_child(_mesh_tapered_cylinder("Central_Spire", 0.004, 0.020, length * 0.44, Vector3(0.0, 0.0, -length * 0.42), primary, Vector3(PI * 0.5, 0.0, 0.0), 6))
		if asset_id in ["hook_03", "hook_04", "hook_05"]:
			root.add_child(_mesh_sphere("Hook_Core", Vector3(0.028, 0.028, 0.032), Vector3.ZERO, emissive))
		var talon_cnt := 3 if asset_id in ["hook_01", "hook_03"] else 4
		for ti in range(talon_cnt):
			var ang := float(ti) * TAU / float(talon_cnt)
			var rx := cos(ang) * (w * 0.34)
			var ry := sin(ang) * (h * 0.34)
			root.add_child(_mesh_box("Talon_%d" % ti, Vector3(0.016, 0.016, length * 0.34), Vector3(rx, ry, -length * 0.24), trim, Vector3(0.35 * sin(ang), -0.35 * cos(ang), 0.0)))
	elif asset_id == "ammo_01":
		root.add_child(_mesh_tapered_cylinder("Quiver_Body", w * 0.50, w * 0.42, length * 0.64, Vector3(0.0, 0.0, length * 0.10), primary, Vector3(PI * 0.5, 0.0, 0.0), 12))
		root.add_child(_mesh_cylinder("Quiver_Rim", w * 0.52, 0.04, Vector3(0.0, 0.0, -length * 0.22), trim, Vector3(PI * 0.5, 0.0, 0.0), 12))
		root.add_child(_mesh_box("Buckle_Strap", Vector3(w * 1.02, h * 1.02, 0.06), Vector3(0.0, 0.0, length * 0.10), secondary))
		for ai in range(4):
			var aang := float(ai) * TAU / 4.0
			root.add_child(_mesh_cylinder("Arrow_%d" % ai, 0.005, length * 0.46, Vector3(cos(aang) * w * 0.20, sin(aang) * h * 0.20, -length * 0.34), secondary, Vector3(PI * 0.5, 0.0, 0.0), 6))
	elif asset_id == "ammo_02":
		root.add_child(_mesh_cylinder("Bundle_Strap", w * 0.46, 0.09, Vector3(0.0, 0.0, length * 0.08), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
		for bi in range(3):
			var bang := float(bi) * TAU / 3.0
			var bx := cos(bang) * 0.036
			var by := sin(bang) * 0.036
			root.add_child(_mesh_cylinder("Bolt_Shaft_%d" % bi, 0.008, length * 0.78, Vector3(bx, by, -length * 0.06), secondary, Vector3(PI * 0.5, 0.0, 0.0), 6))
			root.add_child(_mesh_tapered_cylinder("Broadhead_%d" % bi, 0.003, 0.022, length * 0.22, Vector3(bx, by, -length * 0.52), primary, Vector3(PI * 0.5, 0.0, 0.0), 4))
	else:
		var id_parts := asset_id.split("_")
		var num := int(id_parts[1]) if id_parts.size() > 1 else 1
		if num <= 10:
			# Swords, Katanas, Sabers, Rapier, Cane-Sword, Daggers
			root.add_child(_mesh_cylinder("Grip", 0.015, length * 0.22, Vector3(0.0, 0.0, length * 0.05), secondary, Vector3(PI * 0.5, 0.0, 0.0), 10))
			root.add_child(_mesh_cylinder("Pommel", 0.022, 0.035, Vector3(0.0, 0.0, length * 0.18), trim, Vector3(PI * 0.5, 0.0, 0.0), 10))
			if num in [2, 6, 7]:
				root.add_child(_mesh_box("Habaki_Collar", Vector3(0.038, 0.018, 0.032), Vector3(0.0, 0.0, -length * 0.085), trim))
				root.add_child(_mesh_cylinder("Tsuba_Guard", w * 0.52, 0.016, Vector3(0.0, 0.0, -length * 0.06), trim, Vector3(PI * 0.5, 0.0, 0.0), 12))
				root.add_child(_mesh_torus("Knuckle_Bow", h * 0.48, 0.007, Vector3(0.0, -h * 0.14, length * 0.05), trim, Vector3(0.0, 0.0, PI * 0.5)))
			else:
				root.add_child(_mesh_box("Ricasso_Collar", Vector3(0.036, 0.022, 0.036), Vector3(0.0, 0.0, -length * 0.08), trim))
				root.add_child(_mesh_box("Crossguard", Vector3(w, 0.024, 0.024), Vector3(0.0, 0.0, -length * 0.06), trim))
				root.add_child(_mesh_torus("Hilt_Side_Ring", h * 0.44, 0.008, Vector3(0.0, 0.0, -length * 0.06), trim, Vector3(0.0, 0.0, PI * 0.5)))
			if num in [2, 6, 7]:
				var saber_inst := MeshInstance3D.new()
				saber_inst.name = "Curved_Blade"
				saber_inst.mesh = _build_lofted_blade_mesh(length * 0.70, 0.044, 0.011, 0.048, false)
				saber_inst.position = Vector3(0.0, 0.0, -length * 0.09)
				saber_inst.material_override = primary
				root.add_child(saber_inst)
			else:
				var blade_inst := MeshInstance3D.new()
				blade_inst.name = "Blade"
				blade_inst.mesh = _build_lofted_blade_mesh(length * 0.70, 0.048, 0.012, 0.0, true)
				blade_inst.position = Vector3(0.0, 0.0, -length * 0.09)
				blade_inst.material_override = primary
				root.add_child(blade_inst)
		elif num <= 16:
			# Axes & Warhammers
			root.add_child(_mesh_cylinder("Haft", 0.018, length, Vector3(0.0, 0.0, -length * 0.24), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
			root.add_child(_mesh_box("Eye_Socket_Collar", Vector3(0.044, 0.056, 0.14), Vector3(0.0, 0.0, -length * 0.68), trim))
			if num >= 14:
				root.add_child(_mesh_box("Hammer_Head", Vector3(0.072, h * 0.50, 0.11), Vector3(0.0, h * 0.16, -length * 0.68), primary))
				root.add_child(_mesh_tapered_cylinder("Back_Spike", 0.004, 0.018, h * 0.45, Vector3(0.0, -h * 0.25, -length * 0.68), trim, Vector3(PI, 0.0, 0.0), 6))
			else:
				var axe_inst := MeshInstance3D.new()
				axe_inst.name = "Axe_Blade"
				axe_inst.mesh = _build_lofted_blade_mesh(0.22, h * 0.46, 0.018, 0.025, false)
				axe_inst.position = Vector3(0.0, h * 0.04, -length * 0.68)
				axe_inst.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				axe_inst.material_override = primary
				root.add_child(axe_inst)
				if num == 13:
					root.add_child(_mesh_torus("Gear_Blade", h * 0.32, 0.012, Vector3(0.0, h * 0.20, -length * 0.68), trim, Vector3(0.0, 0.0, PI * 0.5)))
				else:
					root.add_child(_mesh_tapered_cylinder("Rear_Spike", 0.004, 0.016, h * 0.38, Vector3(0.0, -h * 0.22, -length * 0.68), trim, Vector3(PI, 0.0, 0.0), 6))
			root.add_child(_mesh_tapered_cylinder("Top_Point", 0.003, 0.018, 0.14, Vector3(0.0, 0.0, -length * 0.78), primary, Vector3(PI * 0.5, 0.0, 0.0), 4))
		elif num <= 23:
			# Polearms, Spears, Quarterstaff, Naginata, Trident
			root.add_child(_mesh_cylinder("Shaft", 0.016, length * 0.80, Vector3(0.0, 0.0, -length * 0.14), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
			root.add_child(_mesh_cylinder("Ferrule_Collar", 0.022, 0.08, Vector3(0.0, 0.0, -length * 0.54), trim, Vector3(PI * 0.5, 0.0, 0.0), 10))
			if num == 21:
				root.add_child(_mesh_cylinder("Leather_Wrap", 0.021, length * 0.26, Vector3.ZERO, secondary, Vector3(PI * 0.5, 0.0, 0.0), 10))
				root.add_child(_mesh_torus("Stop_Ring", w * 0.42, 0.007, Vector3(0.0, 0.0, -length * 0.54), trim))
			elif num == 23:
				root.add_child(_mesh_box("Trident_Bridge", Vector3(w * 0.92, h * 0.82, 0.032), Vector3(0.0, 0.0, -length * 0.56), trim))
				root.add_child(_mesh_sphere("Abyssal_Pearl", Vector3(0.024, 0.024, 0.024), Vector3(0.0, 0.0, -length * 0.57), emissive))
				root.add_child(_mesh_tapered_cylinder("Center_Prong", 0.003, 0.016, length * 0.22, Vector3(0.0, 0.0, -length * 0.68), primary, Vector3(PI * 0.5, 0.0, 0.0), 4))
			else:
				root.add_child(_mesh_box("Cross_Wings", Vector3(w, 0.022, 0.032), Vector3(0.0, 0.0, -length * 0.54), trim))
				root.add_child(_mesh_tapered_cylinder("Spearhead", 0.003, w * 0.36, length * 0.22, Vector3(0.0, 0.0, -length * 0.66), primary, Vector3(PI * 0.5, 0.0, 0.0), 4))
		elif num <= 31:
			# Gauntlets, Knuckles, Tonfas, Claws
			if num == 24:
				root.add_child(_mesh_cylinder("Palm_Grip", 0.018, w * 0.88, Vector3(0.0, -0.02, 0.04), secondary, Vector3(0.0, 0.0, PI * 0.5), 8))
				for fi in range(4):
					root.add_child(_mesh_torus("Finger_Ring_%d" % fi, 0.020, 0.007, Vector3((-0.32 + float(fi) * 0.215) * w, 0.01, -0.02), primary))
			else:
				root.add_child(_mesh_cylinder("Forearm_Bracer", w * 0.42, length * 0.62, Vector3(0.0, 0.0, length * 0.14), primary, Vector3(PI * 0.5, 0.0, 0.0), 10))
				root.add_child(_mesh_cylinder("Cuff_Lip", w * 0.48, 0.036, Vector3(0.0, 0.0, length * 0.44), trim, Vector3(PI * 0.5, 0.0, 0.0), 10))
				root.add_child(_mesh_box("Knuckle_Guard", Vector3(w * 0.90, h * 0.62, 0.055), Vector3(0.0, 0.01, -length * 0.18), trim))
				if num in [27, 28, 29]:
					for ci in [-1, 0, 1]:
						root.add_child(_mesh_tapered_cylinder("Talon_%d" % ci, 0.002, 0.012, length * 0.36, Vector3(float(ci) * 0.040, 0.01, -length * 0.36), trim, Vector3(PI * 0.5, 0.0, 0.0), 6))
				elif num == 31:
					root.add_child(_mesh_torus("Aura_Halo", w * 0.40, 0.008, Vector3(0.0, 0.02, -length * 0.26), trim))
					root.add_child(_mesh_tapered_cylinder("Aura_Crystal", 0.004, 0.026, length * 0.28, Vector3(0.0, 0.02, -length * 0.36), emissive, Vector3(PI * 0.5, 0.0, 0.0), 6))
		elif num <= 41:
			# Pistols, Revolvers, Shotguns, Rifles, SMG, Gatling, Cannon
			if num <= 33:
				root.add_child(_mesh_cylinder("Grip", 0.020, 0.12, Vector3(0.0, -0.055, 0.035), secondary, Vector3(-0.32, 0.0, 0.0), 8))
				root.add_child(_mesh_box("Frame", Vector3(0.038, 0.048, length * 0.42), Vector3(0.0, 0.022, -length * 0.10), primary))
				root.add_child(_mesh_cylinder("Cylinder" if num == 32 else "Barrel", 0.026 if num == 32 else 0.018, length * 0.55, Vector3(0.0, 0.036, -length * 0.42), trim if num == 32 else primary, Vector3(PI * 0.5, 0.0, 0.0), 10))
				root.add_child(_mesh_box("Side_Wings", Vector3(w, 0.024, 0.040), Vector3(0.0, 0.028, -length * 0.12), trim))
			else:
				root.add_child(_mesh_box("Buttstock", Vector3(0.044, 0.11, length * 0.30), Vector3(0.0, -0.028, length * 0.20), secondary, Vector3(0.08, 0.0, 0.0)))
				root.add_child(_mesh_box("Receiver", Vector3(0.052, 0.068, length * 0.28), Vector3(0.0, 0.022, -length * 0.10), primary))
				if num == 40:
					for bi in range(6):
						var bang2 := float(bi) * TAU / 6.0
						root.add_child(_mesh_cylinder("Gatling_Barrel_%d" % bi, 0.010, length * 0.46, Vector3(cos(bang2) * 0.032, 0.030 + sin(bang2) * 0.032, -length * 0.44), primary, Vector3(PI * 0.5, 0.0, 0.0), 6))
					root.add_child(_mesh_cylinder("Ammo_Hopper", 0.032, 0.08, Vector3(0.0, 0.062, -length * 0.10), trim, Vector3(PI * 0.5, 0.0, 0.0), 8))
				else:
					root.add_child(_mesh_cylinder("Barrel", 0.016, length * 0.46, Vector3(0.0, 0.036, -length * 0.44), primary, Vector3(PI * 0.5, 0.0, 0.0), 8))
					root.add_child(_mesh_box("Forend", Vector3(0.042, 0.034, length * 0.26), Vector3(0.0, 0.012, -length * 0.32), secondary))
					if num == 38:
						root.add_child(_mesh_cylinder("Scope", 0.020, length * 0.24, Vector3(0.0, 0.082, -length * 0.14), trim, Vector3(PI * 0.5, 0.0, 0.0), 10))
					elif num == 39:
						root.add_child(_mesh_cylinder("Drum_Mag", 0.042, 0.065, Vector3(-w * 0.36, 0.020, -length * 0.16), trim, Vector3(0.0, 0.0, PI * 0.5), 10))
		elif num <= 46:
			# Arcane Catalysts (Staves, Scepter, Wand, Grimoire, Chakram)
			if num == 45:
				root.add_child(_mesh_box("Spine", Vector3(0.032, 0.026, length), Vector3(0.0, -0.04, 0.0), trim))
				for s in [-1.0, 1.0]:
					root.add_child(_mesh_box("Cover_%s" % s, Vector3(w * 0.46, 0.014, length * 0.96), Vector3(s * w * 0.28, -0.01, 0.0), primary, Vector3(0.0, 0.0, s * 0.35)))
					root.add_child(_mesh_box("Pages_%s" % s, Vector3(w * 0.40, 0.022, length * 0.88), Vector3(s * w * 0.25, 0.008, 0.0), secondary, Vector3(0.0, 0.0, s * 0.35)))
				root.add_child(_mesh_tapered_cylinder("Floating_Sigil", 0.003, 0.028, h * 0.44, Vector3(0.0, 0.055, 0.0), emissive, Vector3.ZERO, 6))
			elif num == 46:
				root.add_child(_mesh_cylinder("Arc_Handle", 0.015, length * 0.34, Vector3(0.0, 0.0, length * 0.30), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
				root.add_child(_mesh_torus("Chakram_Head", w * 0.44, 0.014, Vector3(0.0, 0.0, -length * 0.14), primary, Vector3(0.0, 0.0, PI * 0.5)))
				root.add_child(_mesh_torus("Gimbal_Ring", w * 0.32, 0.008, Vector3(0.0, 0.0, -length * 0.14), trim))
				root.add_child(_mesh_sphere("Star_Core", Vector3(0.030, 0.030, 0.030), Vector3(0.0, 0.0, -length * 0.14), emissive))
			else:
				root.add_child(_mesh_cylinder("Shaft", 0.016, length * 0.78, Vector3(0.0, 0.0, -length * 0.13), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
				root.add_child(_mesh_torus("Finial_Ring", w * 0.42, 0.008, Vector3(0.0, 0.0, -length * 0.58), trim, Vector3(PI * 0.5, 0.0, 0.0)))
				root.add_child(_mesh_sphere("Focus_Core", Vector3(0.036, 0.036, 0.044), Vector3(0.0, 0.0, -length * 0.62), emissive))
		else:
			# Bows & Crossbows
			if num <= 50:
				root.add_child(_mesh_cylinder("Riser_Grip", 0.018, length * 0.28, Vector3(0.0, h * 0.35, 0.0), secondary, Vector3(PI * 0.5, 0.0, 0.0), 8))
				for s in [-1.0, 1.0]:
					root.add_child(_mesh_box("Limb_%s" % s, Vector3(0.030, 0.022, length * 0.42), Vector3(0.0, 0.0, s * length * 0.30), primary, Vector3(-s * 0.38, 0.0, 0.0)))
				root.add_child(_mesh_cylinder("Bowstring", 0.003, length * 0.96, Vector3(0.0, -h * 0.42, 0.0), trim, Vector3(PI * 0.5, 0.0, 0.0), 6))
			else:
				root.add_child(_mesh_box("Tiller_Stock", Vector3(0.044, 0.056, length * 0.78), Vector3(0.0, 0.01, -length * 0.10), secondary))
				root.add_child(_mesh_box("Steel_Prod", Vector3(w * 0.96, 0.024, 0.036), Vector3(0.0, 0.036, -length * 0.54), primary))
				root.add_child(_mesh_torus("Foot_Stirrup", 0.040, 0.007, Vector3(0.0, 0.036, -length * 0.64), trim, Vector3(PI * 0.5, 0.0, 0.0)))
				root.add_child(_mesh_cylinder("Loaded_Bolt", 0.007, length * 0.55, Vector3(0.0, 0.050, -length * 0.35), trim, Vector3(PI * 0.5, 0.0, 0.0), 6))

	_add_weapon_sockets(root, spec, length)

static func _add_weapon_sockets(root: Node3D, spec: Dictionary, length: float) -> void:
	_add_named_socket(root, "Grip_Socket", Vector3.ZERO, spec)
	var asset_id := String(spec.get("id", ""))
	var category := String(spec.get("category", ""))
	if category == "hooks":
		_add_named_socket(root, "Tether_Origin_Socket", Vector3(0.0, 0.0, length * 0.36), spec)
		_add_named_socket(root, "Claw_Tip_Socket", Vector3(0.0, 0.0, -length * 0.64), spec)
		return
	if asset_id == "ammo_01":
		_add_named_socket(root, "Quiver_Top", Vector3(0.0, 0.0, -length * 0.58), spec)
		return
	if asset_id == "ammo_02":
		_add_named_socket(root, "Tip_Socket", Vector3(0.0, 0.0, -length * 0.64), spec)
		return
	var id_parts := asset_id.split("_")
	var numeric_id := int(id_parts[1]) if id_parts.size() > 1 else 1
	if numeric_id <= 31:
		_add_named_socket(root, "Base_Edge_Socket", Vector3(0.0, 0.0, -length * 0.08), spec)
		_add_named_socket(root, "Tip_Socket", Vector3(0.0, 0.0, -length * 0.78), spec)
	elif numeric_id <= 41 or numeric_id >= 47:
		_add_named_socket(root, "Muzzle_Socket", Vector3(0.0, 0.03, -length * 0.66), spec)
		if numeric_id in [35, 36, 37, 38, 39, 40, 41, 48, 49, 50, 52, 53, 54]:
			_add_named_socket(root, "Offhand_Grip_Socket", Vector3(0.0, -0.02, -length * 0.22), spec)
	else:
		_add_named_socket(root, "Catalyst_Core_Socket", Vector3(0.0, 0.0, -length * 0.54), spec)

static func _build_item(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var w := dimensions.x
	var h := dimensions.y
	var d := dimensions.z
	var zones := _build_material_zones(spec)
	var primary: Material = zones["primary"] as Material
	var secondary: Material = zones["secondary"] as Material
	var trim: Material = zones["trim"] as Material
	var glass: Material = zones["glass"] as Material
	var emissive: Material = zones["emissive"] as Material
	var aid := String(spec.get("id", ""))

	if bool(spec.get("is_refractive_glass", false)):
		if aid == "itm_10":
			root.add_child(_mesh_tapered_cylinder("Needle_Tip", 0.004, 0.008, h * 0.18, Vector3(0.0, h * 0.09, 0.0), trim, Vector3.ZERO, 6))
			root.add_child(_mesh_cylinder("Outer_Glass", w * 0.40, h * 0.54, Vector3(0.0, h * 0.45, 0.0), glass, Vector3.ZERO, 12))
			root.add_child(_mesh_cylinder("Inner_Liquid", w * 0.30, h * 0.34, Vector3(0.0, h * 0.39, 0.0), emissive, Vector3.ZERO, 10))
			root.add_child(_mesh_box("Finger_Flange", Vector3(w, 0.016, d * 0.85), Vector3(0.0, h * 0.73, 0.0), trim))
			root.add_child(_mesh_cylinder("Plunger_Rod", w * 0.14, h * 0.24, Vector3(0.0, h * 0.86, 0.0), primary, Vector3.ZERO, 8))
		else:
			var segs := 6 if aid == "itm_06" else (8 if aid in ["itm_01", "itm_08"] else 14)
			root.add_child(_mesh_tapered_cylinder("Outer_Glass", w * 0.22, w * 0.48, h * 0.76, Vector3(0.0, h * 0.38, 0.0), glass, Vector3.ZERO, segs))
			root.add_child(_mesh_tapered_cylinder("Inner_Liquid", w * 0.26, w * 0.38, h * 0.44, Vector3(0.0, h * 0.28, 0.0), emissive, Vector3.ZERO, maxi(8, segs)))
			root.add_child(_mesh_cylinder("Neck_Collar", w * 0.22, h * 0.10, Vector3(0.0, h * 0.75, 0.0), trim, Vector3.ZERO, 10))
			root.add_child(_mesh_tapered_cylinder("Stopper", w * 0.14, w * 0.20, h * 0.18, Vector3(0.0, h * 0.90, 0.0), primary, Vector3.ZERO, 10))
			if aid == "itm_04":
				for s in [-1.0, 1.0]:
					root.add_child(_mesh_box("Chalice_Wing_%s" % s, Vector3(w * 0.28, h * 0.22, 0.016), Vector3(s * w * 0.36, h * 0.64, 0.0), trim, Vector3(0.0, 0.0, -s * 0.42)))
			elif aid == "itm_05":
				root.add_child(_mesh_cylinder("Leather_Wrap", w * 0.49, h * 0.28, Vector3(0.0, h * 0.28, 0.0), secondary, Vector3.ZERO, 10))
	elif aid == "itm_11":
		root.add_child(_mesh_box("Cardstock", Vector3(w, h, d * 0.80), Vector3(0.0, h * 0.5, 0.0), primary))
		root.add_child(_mesh_box("Foil_Rim", Vector3(w * 0.88, h * 0.88, d), Vector3(0.0, h * 0.5, 0.0), trim))
		root.add_child(_mesh_sphere("Fool_Sigil", Vector3(w * 0.22, h * 0.22, d * 0.55), Vector3(0.0, h * 0.5, 0.0), emissive))
	elif aid == "itm_12":
		root.add_child(_mesh_cylinder("Medallion_Disc", w * 0.48, d * 0.85, Vector3(0.0, h * 0.5, 0.0), primary, Vector3(PI * 0.5, 0.0, 0.0), 14))
		root.add_child(_mesh_torus("Token_Rim", w * 0.44, d * 0.25, Vector3(0.0, h * 0.5, 0.0), trim, Vector3(PI * 0.5, 0.0, 0.0)))
		root.add_child(_mesh_sphere("Vertical_Eye", Vector3(w * 0.14, h * 0.26, d * 0.52), Vector3(0.0, h * 0.5, 0.0), emissive))
	elif aid in ["itm_13", "itm_23"]:
		root.add_child(_mesh_cylinder("Basal_Matrix", w * 0.44, h * 0.22, Vector3(0.0, h * 0.11, 0.0), secondary, Vector3.ZERO, 8))
		root.add_child(_mesh_tapered_cylinder("Main_Crystal", 0.004, w * 0.24, h * 0.88, Vector3(0.0, h * 0.55, 0.0), emissive, Vector3.ZERO, 6))
		root.add_child(_mesh_tapered_cylinder("Side_Shard_L", 0.004, w * 0.16, h * 0.56, Vector3(-w * 0.22, h * 0.40, 0.04), primary, Vector3(0.0, 0.0, 0.35), 6))
		root.add_child(_mesh_tapered_cylinder("Side_Shard_R", 0.004, w * 0.16, h * 0.60, Vector3(w * 0.22, h * 0.42, -0.04), primary, Vector3(0.0, 0.0, -0.35), 6))
	elif aid == "itm_14":
		root.add_child(_mesh_cylinder("Parchment_Roll", w * 0.48, d * 0.85, Vector3(0.0, h * 0.5, 0.0), primary, Vector3(PI * 0.5, 0.0, 0.0), 12))
		root.add_child(_mesh_cylinder("Roller_Rod", w * 0.16, d, Vector3(0.0, h * 0.5, 0.0), trim, Vector3(PI * 0.5, 0.0, 0.0), 8))
		root.add_child(_mesh_cylinder("Crimson_Ribbon", w * 0.51, 0.06, Vector3(0.0, h * 0.5, 0.0), secondary, Vector3(PI * 0.5, 0.0, 0.0), 12))
		root.add_child(_mesh_sphere("Wax_Seal", Vector3(w * 0.24, h * 0.12, w * 0.24), Vector3(0.0, h * 0.94, 0.0), secondary))
	elif aid == "itm_17":
		root.add_child(_mesh_cylinder("Lantern_Base", w * 0.46, h * 0.16, Vector3(0.0, h * 0.08, 0.0), primary, Vector3.ZERO, 8))
		root.add_child(_mesh_cylinder("Glass_Chimney", w * 0.34, h * 0.52, Vector3(0.0, h * 0.42, 0.0), glass, Vector3.ZERO, 8))
		root.add_child(_mesh_tapered_cylinder("Spirit_Flame", 0.004, w * 0.16, h * 0.38, Vector3(0.0, h * 0.39, 0.0), emissive, Vector3.ZERO, 6))
		root.add_child(_mesh_tapered_cylinder("Chimney_Cap", w * 0.16, w * 0.46, h * 0.22, Vector3(0.0, h * 0.78, 0.0), trim, Vector3.ZERO, 8))
		root.add_child(_mesh_torus("Bail_Ring", w * 0.16, 0.006, Vector3(0.0, h * 0.92, 0.0), trim, Vector3(PI * 0.5, 0.0, 0.0)))
	elif aid == "itm_18":
		for s in [-1.0, 1.0]:
			root.add_child(_mesh_cylinder("Eyecup_%s" % s, w * 0.20, d * 0.30, Vector3(s * w * 0.22, h * 0.5, -d * 0.32), primary, Vector3(PI * 0.5, 0.0, 0.0), 12))
			root.add_child(_mesh_cylinder("Lens_%s" % s, w * 0.15, 0.012, Vector3(s * w * 0.22, h * 0.5, -d * 0.47), emissive, Vector3(PI * 0.5, 0.0, 0.0), 12))
		root.add_child(_mesh_torus("Leather_Strap", w * 0.46, 0.012, Vector3(0.0, h * 0.5, 0.04), secondary))
	elif aid in ["itm_19", "itm_24"]:
		root.add_child(_mesh_sphere("Glowing_Heart", Vector3(w * 0.38, h * 0.42, d * 0.38), Vector3(0.0, h * 0.5, 0.0), emissive))
		for pi in range(4):
			var pang := float(pi) * TAU / 4.0
			root.add_child(_mesh_box("Armor_Plate_%d" % pi, Vector3(w * 0.32, h * 0.36, d * 0.24), Vector3(cos(pang) * w * 0.30, h * 0.5, sin(pang) * d * 0.30), primary, Vector3(0.2, pang, 0.2)))
	else:
		# Pocket watch, compass, scale, rune charm, solar amulet
		var is_flat_disc := d < minf(w, h)
		var relic_r := minf(w, h) * 0.38 if is_flat_disc else minf(w, d) * 0.42
		var relic_h := d * 0.72 if is_flat_disc else h * 0.65
		var relic_rot := Vector3(PI * 0.5, 0.0, 0.0) if is_flat_disc else Vector3.ZERO
		var ring_r := minf(w, h) * 0.42 if is_flat_disc else minf(w, d) * 0.44
		var ring_rot := Vector3(PI * 0.5, 0.0, 0.0) if is_flat_disc else Vector3.ZERO
		root.add_child(_mesh_cylinder("Relic_Body", relic_r, relic_h, Vector3(0.0, h * 0.48, 0.0), primary, relic_rot, 12))
		root.add_child(_mesh_torus("Relic_Ring", ring_r, 0.008, Vector3(0.0, h * 0.48, 0.0), trim, ring_rot))
		root.add_child(_mesh_sphere("Relic_Core", Vector3(w * 0.16, h * 0.18, d * 0.35), Vector3(0.0, h * 0.48, 0.0), emissive))

static func _build_station(root: Node3D, spec: Dictionary) -> void:
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	var w := dimensions.x
	var h := dimensions.y
	var d := dimensions.z
	var zones := _build_material_zones(spec)
	var primary: Material = zones["primary"] as Material
	var secondary: Material = zones["secondary"] as Material
	var trim: Material = zones["trim"] as Material
	var glass: Material = zones["glass"] as Material
	var emissive: Material = zones["emissive"] as Material
	var aid := String(spec.get("id", ""))

	match aid:
		"prop_01":
			root.add_child(_mesh_box("Plinth_Base", Vector3(w, h * 0.24, d), Vector3(0.0, h * 0.12, 0.0), primary))
			root.add_child(_mesh_box("Hearth_Body", Vector3(w * 0.56, h * 0.48, d * 0.58), Vector3(-w * 0.18, h * 0.46, d * 0.12), primary))
			root.add_child(_mesh_tapered_cylinder("Chimney", w * 0.14, w * 0.20, h * 0.32, Vector3(-w * 0.18, h * 0.84, d * 0.16), primary, Vector3.ZERO, 8))
			root.add_child(_mesh_sphere("Molten_Coals", Vector3(w * 0.18, h * 0.12, d * 0.16), Vector3(-w * 0.18, h * 0.38, -d * 0.06), emissive))
			root.add_child(_mesh_cylinder("Anvil_Stump", w * 0.14, h * 0.24, Vector3(w * 0.28, h * 0.32, -d * 0.22), secondary, Vector3.ZERO, 10))
			root.add_child(_mesh_box("Anvil_Body", Vector3(w * 0.32, h * 0.16, d * 0.18), Vector3(w * 0.28, h * 0.52, -d * 0.22), trim))
		"prop_02":
			for li in range(3):
				var lang := float(li) * TAU / 3.0
				root.add_child(_mesh_cylinder("Tripod_Leg_%d" % li, 0.04, h * 0.96, Vector3(cos(lang) * w * 0.32, h * 0.48, sin(lang) * d * 0.32), secondary, Vector3(sin(lang) * 0.28, 0.0, -cos(lang) * 0.28), 8))
			root.add_child(_mesh_sphere("Cauldron_Pot", Vector3(w * 0.44, h * 0.30, d * 0.44), Vector3(0.0, h * 0.44, 0.0), primary))
			root.add_child(_mesh_torus("Rune_Band", w * 0.43, 0.025, Vector3(0.0, h * 0.46, 0.0), trim))
			root.add_child(_mesh_cylinder("Ritual_Brew", w * 0.31, 0.08, Vector3(0.0, h * 0.64, 0.0), emissive, Vector3.ZERO, 14))
		"prop_03":
			root.add_child(_mesh_box("Counter_Base", Vector3(w * 0.92, h * 0.40, d * 0.64), Vector3(0.0, h * 0.20, d * 0.08), primary))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					root.add_child(_mesh_cylinder("Post_%s_%s" % [sx, sz], 0.065, h * 0.84, Vector3(sx * w * 0.44, h * 0.42, sz * d * 0.38), primary, Vector3.ZERO, 8))
			root.add_child(_mesh_box("Awning", Vector3(w, h * 0.14, d), Vector3(0.0, h * 0.88, 0.0), secondary, Vector3(0.20, 0.0, 0.0)))
			root.add_child(_mesh_sphere("Shop_Lantern", Vector3(0.12, 0.18, 0.12), Vector3(-w * 0.34, h * 0.68, -d * 0.36), emissive))
		"prop_04":
			root.add_child(_mesh_cylinder("Step_Base", w * 0.50, h * 0.14, Vector3(0.0, h * 0.07, 0.0), secondary, Vector3.ZERO, 8))
			root.add_child(_mesh_tapered_cylinder("Obelisk_Pillar", w * 0.16, w * 0.24, h * 0.52, Vector3(0.0, h * 0.40, 0.0), primary, Vector3.ZERO, 8))
			root.add_child(_mesh_torus("Sigil_Ring", w * 0.25, 0.035, Vector3(0.0, h * 0.42, 0.0), emissive))
			root.add_child(_mesh_tapered_cylinder("Amethyst_Crystal", 0.01, w * 0.14, h * 0.30, Vector3(0.0, h * 0.85, 0.0), emissive, Vector3.ZERO, 6))
		"prop_05":
			root.add_child(_mesh_tapered_cylinder("Tower_Foundation", w * 0.42, w * 0.50, h * 0.18, Vector3(0.0, h * 0.09, 0.0), secondary, Vector3.ZERO, 8))
			root.add_child(_mesh_tapered_cylinder("Tower_Shaft", w * 0.22, w * 0.34, h * 0.58, Vector3(0.0, h * 0.47, 0.0), primary, Vector3.ZERO, 12))
			root.add_child(_mesh_torus("Gear_Collar", w * 0.44, 0.18, Vector3(0.0, h * 0.42, 0.0), trim))
			root.add_child(_mesh_cylinder("Arcane_Condenser", w * 0.25, h * 0.14, Vector3(0.0, h * 0.71, 0.0), emissive, Vector3.ZERO, 14))
			root.add_child(_mesh_tapered_cylinder("Spire", 0.04, w * 0.22, h * 0.22, Vector3(0.0, h * 0.89, 0.0), trim, Vector3.ZERO, 8))
		"prop_06":
			var rw := 0.36
			for sx in [-1.0, 1.0]:
				for wz in [-d * 0.32, d * 0.32]:
					root.add_child(_mesh_torus("Wheel_%s_%s" % [sx, wz], rw * 0.84, rw * 0.18, Vector3(sx * (w * 0.5 - 0.11), rw, wz), primary, Vector3(0.0, 0.0, PI * 0.5)))
					root.add_child(_mesh_cylinder("Hub_%s_%s" % [sx, wz], 0.09, 0.16, Vector3(sx * (w * 0.5 - 0.11), rw, wz), trim, Vector3(0.0, 0.0, PI * 0.5), 8))
			root.add_child(_mesh_box("Chassis", Vector3(w * 0.80, 0.24, d * 0.96), Vector3(0.0, rw + 0.08, 0.0), primary))
			root.add_child(_mesh_cylinder("Steam_Boiler", 0.42, d * 0.40, Vector3(0.0, rw + 0.38, -d * 0.24), trim, Vector3(PI * 0.5, 0.0, 0.0), 12))
			root.add_child(_mesh_box("Coach_Body", Vector3(w * 0.78, 0.56, d * 0.40), Vector3(0.0, rw + 0.46, d * 0.16), secondary))
			root.add_child(_mesh_box("Windshield", Vector3(w * 0.68, 0.46, 0.04), Vector3(0.0, rw + 0.88, -d * 0.02), glass))
			for sx in [-1.0, 1.0]:
				root.add_child(_mesh_sphere("Headlamp_%s" % sx, Vector3(0.10, 0.10, 0.05), Vector3(sx * 0.46, rw + 0.36, -d * 0.49), emissive))
		"prop_07":
			root.add_child(_mesh_box("Hull", Vector3(w * 0.88, h * 0.24, d * 0.88), Vector3(0.0, h * 0.14, 0.0), primary))
			root.add_child(_mesh_box("Quarterdeck", Vector3(w * 0.68, h * 0.14, d * 0.26), Vector3(0.0, h * 0.32, d * 0.34), primary))
			root.add_child(_mesh_cylinder("Bowsprit", 0.14, d * 0.24, Vector3(0.0, h * 0.30, -d * 0.42), secondary, Vector3(PI * 0.40, 0.0, 0.0), 8))
			root.add_child(_mesh_cylinder("Mast_Main", 0.20, h * 0.80, Vector3(0.0, h * 0.60, d * 0.04), primary, Vector3.ZERO, 10))
			root.add_child(_mesh_box("Sail_Main", Vector3(w * 0.90, h * 0.44, 0.22), Vector3(0.0, h * 0.56, -d * 0.02), secondary))
			root.add_child(_mesh_cylinder("Mast_Fore", 0.16, h * 0.64, Vector3(0.0, h * 0.52, -d * 0.22), primary, Vector3.ZERO, 10))
			root.add_child(_mesh_box("Sail_Fore", Vector3(w * 0.72, h * 0.34, 0.20), Vector3(0.0, h * 0.46, -d * 0.26), secondary))
			for sx in [-1.0, 1.0]:
				root.add_child(_mesh_sphere("Stern_Lantern_%s" % sx, Vector3(0.20, 0.28, 0.20), Vector3(sx * w * 0.22, h * 0.42, d * 0.46), emissive))
		_:
			# prop_08 Astral Waygate Portal Anchor
			root.add_child(_mesh_box("Dais_Base", Vector3(w, h * 0.14, d), Vector3(0.0, h * 0.07, 0.0), secondary))
			var arch_r := minf(w * 0.42, h * 0.42)
			var arch_y := h * 0.15 + arch_r
			root.add_child(_mesh_torus("Portal_Arch", arch_r, 0.32, Vector3(0.0, arch_y, 0.0), primary, Vector3(PI * 0.5, 0.0, 0.0)))
			root.add_child(_mesh_torus("Gold_Rune_Ring", arch_r * 0.86, 0.08, Vector3(0.0, arch_y, 0.0), trim, Vector3(PI * 0.5, 0.0, 0.0)))
			root.add_child(_mesh_cylinder("Vortex_Core", arch_r * 0.78, 0.10, Vector3(0.0, arch_y, 0.0), emissive, Vector3(PI * 0.5, 0.0, 0.0), 18))

	_add_named_socket(root, "VFX_Origin", Vector3(0.0, h * 0.55, 0.0), spec)

static func _build_generic(root: Node3D, spec: Dictionary) -> void:
	root.add_child(_mesh_box("Body", Asset3DSpecRegistry.get_dimensions(spec), Vector3.ZERO, build_material(spec)))

static func _add_socket(root: Node3D, spec: Dictionary) -> void:
	var socket_name := String(spec.get("socket_marker", spec.get("vfx_socket_name", "VFX_Origin")))
	if root.get_node_or_null(socket_name) != null:
		return
	var socket := Node3D.new()
	socket.name = socket_name
	var dimensions := Asset3DSpecRegistry.get_dimensions(spec)
	socket.position = Vector3(0.0, 0.0, -dimensions.z * 0.5)
	root.add_child(socket)

static func _add_named_socket(root: Node3D, socket_name: String, position: Vector3, spec: Dictionary) -> void:
	if root.get_node_or_null(socket_name) != null:
		return
	var socket := Node3D.new()
	socket.name = socket_name
	socket.position = position
	socket.set_meta("attach_bone", String(spec.get("attach_bone", "Root")))
	root.add_child(socket)

static func _build_lofted_blade_mesh(length: float, base_width: float, thickness: float, curve_y: float = 0.0, double_edged: bool = true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var stations := 9
	var ring_pts := 6
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in range(stations):
		var t := float(r) / float(stations - 1)
		var z := -t * length
		var y_off := t * t * curve_y
		var w_taper := lerpf(1.0, 0.08, pow(t, 1.35))
		var th_taper := lerpf(1.0, 0.22, t)
		var hw := base_width * 0.5 * w_taper
		var ht := thickness * 0.5 * th_taper
		var spine_x := -hw * 0.28 if not double_edged else 0.0
		var profile: Array[Vector3] = [
			Vector3(-hw, y_off, z),
			Vector3(spine_x, y_off + ht, z),
			Vector3(hw, y_off, z),
			Vector3(spine_x, y_off - ht, z),
			Vector3(-hw * 0.55, y_off - ht * 0.55, z),
			Vector3(-hw * 0.55, y_off + ht * 0.55, z),
		]
		if double_edged:
			profile = [
				Vector3(-hw, y_off, z),
				Vector3(-hw * 0.35, y_off + ht, z),
				Vector3(hw * 0.35, y_off + ht, z),
				Vector3(hw, y_off, z),
				Vector3(hw * 0.35, y_off - ht, z),
				Vector3(-hw * 0.35, y_off - ht, z),
			]
		for s in range(ring_pts):
			verts.append(profile[s])
			uvs.append(Vector2(float(s) / float(ring_pts), t))
	for r in range(stations - 1):
		var row0 := r * ring_pts
		var row1 := (r + 1) * ring_pts
		for s in range(ring_pts):
			var sn := (s + 1) % ring_pts
			var i00 := row0 + s
			var i10 := row0 + sn
			var i01 := row1 + s
			var i11 := row1 + sn
			indices.append(i00); indices.append(i11); indices.append(i01)
			indices.append(i00); indices.append(i10); indices.append(i11)
	var tip_idx := verts.size()
	verts.append(Vector3(0.0, curve_y * 1.06, -length - 0.025))
	uvs.append(Vector2(0.5, 1.0))
	var top_row := (stations - 1) * ring_pts
	for s in range(ring_pts):
		var sn := (s + 1) % ring_pts
		indices.append(tip_idx); indices.append(top_row + s); indices.append(top_row + sn)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for i in range(norms.size()):
		norms[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var ia := indices[ti]
		var ib := indices[ti + 1]
		var ic := indices[ti + 2]
		var fn := (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		norms[ia] += fn; norms[ib] += fn; norms[ic] += fn
	for i in range(norms.size()):
		var n := norms[i]
		norms[i] = n.normalized() if n.length_squared() > 0.000001 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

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

static func _mesh_torus(mesh_name: String, major_radius: float, minor_radius: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(0.002, major_radius - minor_radius)
	mesh.outer_radius = maxf(mesh.inner_radius + 0.002, major_radius + minor_radius)
	mesh.rings = 16
	mesh.ring_segments = 8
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