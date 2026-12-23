class_name Asset3DSpecRegistry
extends RefCounted

const MANIFEST_PATH := "res://data/asset_3d_manifest.json"
const ASSET_COUNT := 145

static var ASSETS: Dictionary = {}
static var _loaded: bool = false

static func load_manifest() -> Dictionary:
	if _loaded:
		return ASSETS
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_error("Asset3DSpecRegistry: cannot read %s" % MANIFEST_PATH)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("Asset3DSpecRegistry: manifest is not a JSON object")
		return {}
	var manifest := parsed as Dictionary
	var raw_assets = manifest.get("assets", {})
	if not raw_assets is Dictionary:
		push_error("Asset3DSpecRegistry: manifest assets are missing")
		return {}
	ASSETS = (raw_assets as Dictionary).duplicate(true)
	_loaded = true
	if int(manifest.get("asset_count", 0)) != ASSET_COUNT or ASSETS.size() != ASSET_COUNT:
		push_error("Asset3DSpecRegistry: manifest asset count mismatch")
	return ASSETS

static func get_asset(asset_id: String) -> Dictionary:
	var assets := load_manifest()
	if assets.has(asset_id):
		var spec = assets.get(asset_id, {})
		return spec if spec is Dictionary else {}
	if asset_id.begins_with("studio/"):
		var studio_key: String = asset_id.trim_prefix("studio/")
		if GlbAssetLibrary.MODEL_PATHS.has(studio_key):
			return {
				"id": asset_id,
				"category": "studio",
				"name": studio_key,
				"glb_path": String(GlbAssetLibrary.MODEL_PATHS[studio_key])
			}
	return {}

static func get_spec(asset_id: String) -> Dictionary:
	return get_asset(asset_id)

static func get_mob_spec_by_species(species_name: String) -> Dictionary:
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("species_name", spec.get("name", ""))) == species_name:
			return spec
	if CreatureAssetLibrary.SPECIES_MODELS.has(species_name):
		return {
			"id": "cc0/" + species_name,
			"category": "mobs",
			"name": species_name,
			"species_name": species_name,
			"glb_path": String(CreatureAssetLibrary.SPECIES_MODELS[species_name]),
		}
	return {}

static func export_manifest_json(output_path: String = MANIFEST_PATH) -> bool:
	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"asset_count": ASSET_COUNT, "schema_version": 2, "assets": load_manifest()}, "\t"))
	file.close()
	return true

static func get_all_assets() -> Dictionary:
	return load_manifest().duplicate(true)

static func get_assets_by_category(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("category", "")) == category:
			result.append(spec)
	return result

static func find_asset_id_by_source_name(source_name: String) -> String:
	var wpn_id: String = GameCatalog.get_weapon_asset_id(source_name)
	if not wpn_id.is_empty():
		return wpn_id
	var arm_id: String = GameCatalog.get_armor_asset_id(source_name)
	if not arm_id.is_empty():
		return arm_id
	var hook_id: String = GameCatalog.get_hook_asset_id(source_name)
	if not hook_id.is_empty():
		return hook_id
	var shield_id: String = GameCatalog.get_shield_asset_id(source_name)
	if not shield_id.is_empty():
		return shield_id
	var race_id: String = GameCatalog.get_race_asset_id(source_name)
	if not race_id.is_empty():
		return race_id
	var attire_id: String = GameCatalog.get_attire_asset_id(source_name)
	if not attire_id.is_empty():
		return attire_id
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if (
			String(spec.get("source_name", spec.get("name", ""))) == source_name
			or String(spec.get("name", "")) == source_name
			or String(spec.get("species_name", "")) == source_name
		):
			return String(asset_id)
	return ""

static func get_category_asset_id(category: String, index: int) -> String:
	var ids: Array[String] = []
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("category", "")) == category:
			ids.append(String(asset_id))
	ids.sort()
	if ids.is_empty():
		return ""
	return ids[clampi(index, 0, ids.size() - 1)]

static func get_dimensions(spec: Dictionary) -> Vector3:
	var raw := String(spec.get("dimensions_m", "(1,1,1)"))
	var cleaned := raw.strip_edges().trim_prefix("(").trim_suffix(")")
	var parts := cleaned.split(",")
	if parts.size() != 3:
		return Vector3.ONE
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))

static func get_bounds(spec: Dictionary) -> Vector3:
	return get_dimensions(spec)

static func _has_glb(glb_path: String) -> bool:
	if glb_path.is_empty():
		return false
	return ResourceLoader.exists(glb_path) or FileAccess.file_exists(glb_path)

static func _parse_species_catalog_names() -> Array[String]:
	var out: Array[String] = []
	var f := FileAccess.open("res://scripts/entities/enemy_ai.gd", FileAccess.READ)
	if f == null:
		return out
	var in_cat := false
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.begins_with("const SPECIES_CATALOG"):
			in_cat = true
			continue
		if in_cat:
			if line.begins_with("}"):
				break
			var stripped: String = line.strip_edges()
			if stripped.begins_with("\"") and stripped.contains(": {"):
				var end_q: int = stripped.find("\"", 1)
				if end_q > 1:
					out.append(stripped.substr(1, end_q - 1))
	f.close()
	return out

static func validate() -> Dictionary:
	var assets := load_manifest()
	var failures: Array[String] = []
	var expected := {
		"mobs": 30,
		"armor": 14,
		"attire": 8,
		"weapons": 54,
		"ammo": 2,
		"hooks": 5,
		"items": 24,
		"stations": 6,
		"vehicles": 2
	}
	for category in expected.keys():
		var count := get_assets_by_category(String(category)).size()
		if count != int(expected[category]):
			failures.append("%s expected %d, found %d" % [category, expected[category], count])
	for asset_id in assets.keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("id", "")) != String(asset_id):
			failures.append("%s id mismatch" % asset_id)
		var glb_path := String(spec.get("glb_path", ""))
		if glb_path.is_empty():
			failures.append("%s missing glb_path" % asset_id)
		elif not _has_glb(glb_path):
			failures.append("%s missing GLB: %s" % [asset_id, glb_path])
	return {"ok": failures.is_empty(), "asset_count": assets.size(), "failures": failures}

static func validate_studio_and_catalog() -> Dictionary:
	var manifest_val: Dictionary = validate()
	var failures: Array[String] = []
	for f in manifest_val.get("failures", []):
		failures.append(String(f))

	# 40 Studio GLBs
	var studio_count: int = 0
	for studio_key in GlbAssetLibrary.MODEL_PATHS.keys():
		var studio_path: String = String(GlbAssetLibrary.MODEL_PATHS[studio_key])
		if _has_glb(studio_path):
			studio_count += 1
		else:
			failures.append("studio/%s missing GLB: %s" % [studio_key, studio_path])
	var studio_key_total: int = 0
	for k in GlbAssetLibrary.MODEL_PATHS.keys():
		var ks: String = String(k)
		if not (ks.begins_with("char_") or ks == "ual_animations"):
			studio_key_total += 1
	if studio_key_total != 40:
		failures.append("studio expected 40 keys (excluding third-party character keys), found %d" % studio_key_total)

	# 136 Core Catalog mappings (54 weapons + 23 shields + 5 hooks + 14 armors + 30 species + 10 races)
	var catalog_count: int = 0

	for w in GameCatalog.WEAPONS:
		catalog_count += 1
		var wname: String = String(w.get("name", ""))
		var wtype: String = String(w.get("type", ""))
		var aid: String = GameCatalog.get_weapon_asset_id(wname)
		var spec: Dictionary = get_asset(aid)
		var gp: String = String(spec.get("glb_path", ""))
		if aid.is_empty() or spec.is_empty() or not _has_glb(gp):
			failures.append("catalog weapon unmapped or missing GLB: %s -> %s" % [wname, aid])
		var sock: Dictionary = GameCatalog.get_weapon_socket_profile(wname)
		var sock_list: Array = sock.get("sockets", [])
		if not ("Grip_Socket" in sock_list):
			failures.append("catalog weapon missing Grip_Socket profile: %s" % wname)
		if wname in ["Shortbow", "Longbow"] and (wtype != "bow" or String(sock.get("flex_rig", "")) != "bow"):
			failures.append("catalog bow type/flex_rig invalid: %s (type=%s)" % [wname, wtype])
		if wtype == "crossbow" and String(sock.get("flex_rig", "")) != "crossbow":
			failures.append("catalog crossbow flex_rig invalid: %s" % wname)

	for sname in GameCatalog.SHIELDS:
		catalog_count += 1
		var aid: String = GameCatalog.get_shield_asset_id(sname)
		var spec: Dictionary = get_asset(aid)
		var gp: String = String(spec.get("glb_path", ""))
		if aid.is_empty() or spec.is_empty() or not _has_glb(gp):
			failures.append("catalog shield unmapped or missing GLB: %s -> %s" % [sname, aid])

	for hk in GameCatalog.GRAPPLING_HOOK_SPECS.keys():
		catalog_count += 1
		var hname: String = String(GameCatalog.GRAPPLING_HOOK_SPECS[hk].get("name", ""))
		var aid: String = GameCatalog.get_hook_asset_id(hname)
		var spec: Dictionary = get_asset(aid)
		var gp: String = String(spec.get("glb_path", ""))
		if aid.is_empty() or spec.is_empty() or not _has_glb(gp):
			failures.append("catalog hook unmapped or missing GLB: %s -> %s" % [hname, aid])

	for arm in GameCatalog.ARMORS:
		catalog_count += 1
		var aname: String = String(arm.get("name", ""))
		var aid: String = GameCatalog.get_armor_asset_id(aname)
		var spec: Dictionary = get_asset(aid)
		var gp: String = String(spec.get("glb_path", ""))
		if aid.is_empty() or spec.is_empty() or not _has_glb(gp):
			failures.append("catalog armor unmapped or missing GLB: %s -> %s" % [aname, aid])

	var species_names: Array[String] = _parse_species_catalog_names()
	if species_names.size() < 30:
		failures.append("species catalog expected >= 30, found %d" % species_names.size())
	for sp in species_names:
		catalog_count += 1
		var spec: Dictionary = get_mob_spec_by_species(sp)
		var gp: String = String(spec.get("glb_path", ""))
		if spec.is_empty() or not _has_glb(gp):
			failures.append("catalog species unmapped or missing GLB: %s" % sp)

	for r in GameCatalog.RACE_WEIGHTS:
		catalog_count += 1
		var rname: String = String(r.get("name", ""))
		var aid: String = GameCatalog.get_race_asset_id(rname)
		var spec: Dictionary = get_asset(aid)
		var gp: String = String(spec.get("glb_path", ""))
		if aid.is_empty() or spec.is_empty() or not _has_glb(gp):
			failures.append("catalog race unmapped or missing GLB: %s -> %s" % [rname, aid])

	return {
		"ok": failures.is_empty(),
		"manifest_count": int(manifest_val.get("asset_count", 0)),
		"studio_count": studio_count,
		"catalog_count": catalog_count,
		"failures": failures
	}

## Returns a statically typed ItemSpecResource for the given asset ID (U6).
static func get_spec_resource(asset_id: String) -> ItemSpecResource:
	var raw: Dictionary = get_spec(asset_id)
	if raw.is_empty():
		return null
	return ItemSpecResource.from_dict(asset_id, raw)
