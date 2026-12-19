extends TarosTestSuite

const AssetRegistryScript := preload("res://scripts/data/asset_3d_spec_registry.gd")
const ModelLoaderScript := preload("res://scripts/rendering/model_3d_loader.gd")
const Item3DCardScript := preload("res://scripts/ui/item_3d_viewport_card.gd")
const GlbLibScript := preload("res://scripts/core/glb_asset_library.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")


func suite_name() -> String:
	return "assets_and_models"


func after_each() -> void:
	AssetRegistryScript.ASSETS.erase("wpn_test_missing")


func test_asset_registry_validation_and_missing_glb_detection() -> void:
	var validation: Dictionary = AssetRegistryScript.validate()
	assert_true(bool(validation.get("ok", false)), "3D asset registry validates cleanly")
	assert_gt(int(validation.get("asset_count", 0)), 0, "asset registry loads non-zero manifest entries")

	var mob: Dictionary = AssetRegistryScript.get_mob_spec_by_species("Mossback_Strider")
	assert_true(String(mob.get("id", "")) == "mob_01" and String(mob.get("vfx_socket_name", "")) == "Back_Socket", "species Mossback_Strider maps to mob_01 Back_Socket")
	assert_eq(AssetRegistryScript.get_dimensions(mob), Vector3(1.8, 1.5, 2.6), "mob spec preserves manifest dimensions")
	assert_eq(String(AssetRegistryScript.get_spec("wpn_01").get("name", "")), "Iron Broadsword", "weapon spec preserves master name")
	assert_eq(String(AssetRegistryScript.get_spec("wpn_32").get("socket_marker", "")), "Muzzle_Socket", "firearm spec exposes Muzzle_Socket")
	assert_eq(String(AssetRegistryScript.get_spec("itm_01").get("emission_hex", "")), "#9E66FA", "item spec preserves emissive palette")
	assert_eq(String(AssetRegistryScript.get_spec("itm_13").get("name", "")), "Arcane Characteristic", "itm_13 keeps original naming")
	assert_eq(String(AssetRegistryScript.get_spec("prop_08").get("collision_suffix", "")), "-col", "station spec preserves collision suffix")

	# Missing GLB must fail loudly
	AssetRegistryScript.load_manifest()
	AssetRegistryScript.ASSETS["wpn_test_missing"] = {
		"id": "wpn_test_missing",
		"name": "Missing Probe Blade",
		"category": "weapons",
		"glb_path": "res://assets/models/weapons/does_not_exist_999.glb",
	}
	var bad_val: Dictionary = AssetRegistryScript.validate()
	var bad_failures: Array = bad_val.get("failures", []) as Array
	AssetRegistryScript.ASSETS.erase("wpn_test_missing")
	assert_true(not bool(bad_val.get("ok", true)) and not bad_failures.is_empty(), "Asset3DSpecRegistry.validate() fails loudly on missing GLB")


func test_all_manifest_assets_build_non_empty_fallbacks() -> void:
	var all_assets: Dictionary = AssetRegistryScript.get_all_assets()
	assert_gt(float(all_assets.size()), 0.0, "manifest exposes assets")

	var bad_fallbacks: Array[String] = []
	for aid_var in all_assets.keys():
		var aid: String = String(aid_var)
		var spec: Dictionary = AssetRegistryScript.get_asset(aid)
		if String(spec.get("id", "")) != aid or String(spec.get("glb_path", "")).is_empty():
			bad_fallbacks.append(aid + ":bad_spec")
			continue
		var fallback: Node = ModelLoaderScript.build_fallback(aid, spec)
		if fallback == null or fallback.get_child_count() == 0:
			bad_fallbacks.append(aid + ":empty_fallback")
		else:
			var bounds: AABB = ModelLoaderScript.get_model_aabb(fallback)
			if bounds.size.length_squared() <= 0.0001:
				bad_fallbacks.append(aid + ":zero_aabb")
		if fallback != null:
			clear_mesh_refs_recursive(fallback)
			fallback.free()

	assert_true(bad_fallbacks.is_empty(), "all manifest assets build valid non-empty procedural fallbacks: " + ", ".join(PackedStringArray(bad_fallbacks)))


func test_all_manifest_glbs_valid_binary_bounds_and_sockets() -> void:
	var assets: Dictionary = AssetRegistryScript.get_all_assets()
	var bad_glbs: Array[String] = []

	for aid_var in assets.keys():
		var aid: String = String(aid_var)
		var spec: Dictionary = assets[aid] as Dictionary
		var glb_path: String = String(spec.get("glb_path", ""))
		var f: FileAccess = FileAccess.open(glb_path, FileAccess.READ)
		if f == null:
			bad_glbs.append(aid + ":unreadable")
			continue
		f.big_endian = false
		var magic: int = f.get_32()
		var ver: int = f.get_32()
		var total_len: int = f.get_32()
		var json_len: int = f.get_32()
		var json_type: int = f.get_32()
		var header_ok: bool = (magic == 0x46546C67 and ver == 2 and total_len == f.get_length())
		var json_ok: bool = (json_type == 0x4E4F534A and json_len > 0 and json_len <= f.get_length() - 20)
		if not header_ok or not json_ok:
			f.close()
			bad_glbs.append(aid + ":bad_header")
			continue
		var raw_gltf: Variant = JSON.parse_string(f.get_buffer(json_len).get_string_from_utf8())
		f.close()
		var gltf: Dictionary = raw_gltf as Dictionary if raw_gltf is Dictionary else {}
		var asset_meta: Dictionary = gltf.get("asset", {}) as Dictionary
		if String(asset_meta.get("version", "")) != "2.0":
			bad_glbs.append(aid + ":not_gltf_2_0")
			continue

		var nodes: Array = gltf.get("nodes", []) as Array
		var meshes: Array = gltf.get("meshes", []) as Array
		var accessors: Array = gltf.get("accessors", []) as Array
		var node_names: Dictionary = {}
		var has_bounds: bool = false
		var min_v: Vector3 = Vector3.ZERO
		var max_v: Vector3 = Vector3.ZERO
		var total_tris: int = 0

		for n_var in nodes:
			var node_d: Dictionary = n_var as Dictionary
			var nname: String = String(node_d.get("name", ""))
			node_names[nname] = true
			if not node_d.has("mesh"):
				continue
			var is_col_only: bool = nname.ends_with("-convcolonly") or nname.ends_with("-colonly")
			var mesh_idx: int = int(node_d.get("mesh", -1))
			if mesh_idx < 0 or mesh_idx >= meshes.size():
				continue
			var mesh_d: Dictionary = meshes[mesh_idx] as Dictionary
			var prims: Array = mesh_d.get("primitives", []) as Array
			for p_var in prims:
				var prim_d: Dictionary = p_var as Dictionary
				if prim_d.has("indices"):
					var idx_acc_i: int = int(prim_d.get("indices", -1))
					if idx_acc_i >= 0 and idx_acc_i < accessors.size():
						var idx_acc: Dictionary = accessors[idx_acc_i] as Dictionary
						total_tris += int(idx_acc.get("count", 0)) / 3
				if is_col_only:
					continue
				var attrs: Dictionary = prim_d.get("attributes", {}) as Dictionary
				if attrs.has("POSITION"):
					var pos_acc_i: int = int(attrs.get("POSITION", -1))
					if pos_acc_i >= 0 and pos_acc_i < accessors.size():
						var pos_acc: Dictionary = accessors[pos_acc_i] as Dictionary
						var amin: Array = pos_acc.get("min", []) as Array
						var amax: Array = pos_acc.get("max", []) as Array
						if amin.size() == 3 and amax.size() == 3:
							var pmin: Vector3 = Vector3(float(amin[0]), float(amin[1]), float(amin[2]))
							var pmax: Vector3 = Vector3(float(amax[0]), float(amax[1]), float(amax[2]))
							if not has_bounds:
								min_v = pmin
								max_v = pmax
								has_bounds = true
							else:
								min_v = Vector3(minf(min_v.x, pmin.x), minf(min_v.y, pmin.y), minf(min_v.z, pmin.z))
								max_v = Vector3(maxf(max_v.x, pmax.x), maxf(max_v.y, pmax.y), maxf(max_v.z, pmax.z))

		var expected_dims: Vector3 = AssetRegistryScript.get_dimensions(spec)
		if not has_bounds or (max_v - min_v).distance_to(expected_dims) >= 0.01:
			bad_glbs.append(aid + ":bounds_mismatch")
		if total_tris <= 0 or total_tris > int(spec.get("lod0_tris", 0)):
			bad_glbs.append(aid + ":tri_budget")
		var req_sock: String = String(spec.get("socket_marker", ""))
		if req_sock.is_empty():
			req_sock = String(spec.get("vfx_socket_name", ""))
		if not req_sock.is_empty() and not node_names.has(req_sock):
			bad_glbs.append(aid + ":missing_socket_" + req_sock)

	assert_true(bad_glbs.is_empty(), "all manifest GLBs pass binary, bounds, triangle budget, and socket checks: " + ", ".join(PackedStringArray(bad_glbs)))


func test_studio_and_catalog_asset_parity_and_semantic_resolution() -> void:
	var bad_studio: Array[String] = []
	for skey_var in GlbLibScript.MODEL_PATHS.keys():
		var skey: String = String(skey_var)
		var spath: String = String(GlbLibScript.MODEL_PATHS[skey])
		var sf: FileAccess = FileAccess.open(spath, FileAccess.READ)
		var magic_ok: bool = false
		if sf != null:
			sf.big_endian = false
			magic_ok = sf.get_32() == 0x46546C67 and sf.get_32() == 2
			sf.close()
		if not magic_ok:
			bad_studio.append(skey)
	assert_true(bad_studio.is_empty(), "all Studio GLBs exist with glTF 2.0 binary headers: " + ", ".join(PackedStringArray(bad_studio)))

	var full_val: Dictionary = AssetRegistryScript.validate_studio_and_catalog()
	assert_true(bool(full_val.get("ok", false)), "validate_studio_and_catalog() passes cleanly")

	# Bow vs Crossbow semantic asset resolution
	var shortbow_type: String = ""
	var longbow_type: String = ""
	var crossbow_types_ok: bool = true
	for w_var in CatalogScript.WEAPONS:
		var w: Dictionary = w_var as Dictionary
		var wname: String = String(w.get("name", ""))
		var wtype: String = String(w.get("type", ""))
		if wname == "Shortbow":
			shortbow_type = wtype
		elif wname == "Longbow":
			longbow_type = wtype
		elif wname in ["Hand Crossbow", "Siege Arbalest", "Grappling Crossbow"] and wtype != "crossbow":
			crossbow_types_ok = false
	assert_true(shortbow_type == "bow" and longbow_type == "bow" and crossbow_types_ok, "Shortbow/Longbow resolve to 'bow' while crossbows retain 'crossbow'")
	assert_eq(String(CatalogScript.get_weapon_asset_id("Shortbow")), "wpn_47", "Shortbow resolves semantically to wpn_47")
	assert_eq(String(AssetRegistryScript.find_asset_id_by_source_name("Shortbow")), "wpn_47", "registry resolves Shortbow to wpn_47")
	assert_eq(String(AssetRegistryScript.find_asset_id_by_source_name("Longbow")), "wpn_48", "registry resolves Longbow to wpn_48")
	assert_false(String(CatalogScript.get_armor_asset_id("Steel Knight Cuirass")).is_empty(), "armor semantic lookup returns ID")
	assert_false(String(CatalogScript.get_hook_asset_id("Iron Claw Hook")).is_empty(), "hook semantic lookup returns ID")
	assert_false(String(CatalogScript.get_shield_asset_id("Kite Shield")).is_empty(), "shield semantic lookup returns ID")
	assert_false(String(CatalogScript.get_race_asset_id("Dragonborn")).is_empty(), "race semantic lookup returns ID")
	assert_eq(int(CatalogScript.parse_rarity("Mythic")), int(CatalogScript.LootRarity.MYTHIC), "parse_rarity maps Mythic cleanly")
	assert_false((CatalogScript.get_item_rarity_palette(Color.WHITE, CatalogScript.LootRarity.LEGENDARY) as Dictionary).is_empty(), "rarity palette resolves")


func test_item_3d_viewport_card_creates_isolated_subviewport() -> void:
	var card: Node = track_child(Item3DCardScript.new())
	card.set_asset("wpn_01")
	assert_true(card.viewport != null and card.viewport.size == Vector2i(256, 256), "3D item card creates 256x256 pooled SubViewport")
	assert_true(card.viewport.transparent_bg and card.viewport.own_world_3d, "3D item card isolates SubViewport with own_world_3d and transparency")
	assert_true(card.viewport.msaa_3d in [Viewport.MSAA_DISABLED, Viewport.MSAA_2X], "3D item card selects supported MSAA mode")


func test_model_3d_loader_pbr_textures_albedo_floor_and_glass_refraction() -> void:
	var all_profiles: Array[String] = []
	for k in ModelLoaderScript.MATERIAL_PROFILE_CONFIG.keys():
		all_profiles.append(String(k))
	for tp in ["terrain_grass", "terrain_stone", "terrain_sand", "terrain_snow", "terrain_ash", "terrain_cobble", "terrain_swamp", "terrain_crystal"]:
		all_profiles.append(tp)

	var missing_tex: Array[String] = []
	for prof in all_profiles:
		for suffix in ["albedo", "orm", "normal"]:
			var p: String = "%s/%s_%s.png" % [ModelLoaderScript.TEXTURE_ROOT, prof, suffix]
			if not FileAccess.file_exists(p) and not FileAccess.file_exists(ProjectSettings.globalize_path(p)):
				missing_tex.append("%s_%s" % [prof, suffix])
	assert_true(missing_tex.is_empty(), "all material and terrain PBR textures exist: " + ", ".join(PackedStringArray(missing_tex)))

	var steel_mat: ORMMaterial3D = ModelLoaderScript.build_material({"primary_hex": "#000000", "material_profile": "steel"}) as ORMMaterial3D
	assert_true(steel_mat != null and steel_mat.albedo_color.r >= ModelLoaderScript.ALBEDO_FLOOR.r - 0.001, "build_material enforces #12141A albedo floor on pure black")
	assert_true(steel_mat != null and steel_mat.uv1_triplanar and steel_mat.normal_enabled, "build_material enables triplanar ORM and normal mapping")

	var glass_mat: ORMMaterial3D = ModelLoaderScript.build_material({"primary_hex": "#E0F0FF", "material_profile": "glass", "is_refractive_glass": true}) as ORMMaterial3D
	assert_true(glass_mat != null and glass_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and glass_mat.refraction_enabled and glass_mat.cull_mode == BaseMaterial3D.CULL_DISABLED, "refractive glass configures alpha, refraction, and double-sided culling")


func test_all_mobs_use_organic_pbr_profiles_never_forged_steel() -> void:
	var mob_specs: Array = AssetRegistryScript.get_assets_by_category("mobs")
	assert_gt(float(mob_specs.size()), 0.0, "mob specs exist")
	var bad_mobs: Array[String] = []
	for m_var in mob_specs:
		var mspec: Dictionary = m_var as Dictionary
		var resolved: String = ModelLoaderScript.resolve_material_profile(mspec)
		if resolved == "forged_steel_blade" or not ModelLoaderScript.MATERIAL_PROFILE_CONFIG.has(resolved):
			bad_mobs.append("%s:%s" % [String(mspec.get("id", "")), resolved])
	assert_true(bad_mobs.is_empty(), "all mobs resolve to valid organic/construct PBR profiles: " + ", ".join(PackedStringArray(bad_mobs)))
