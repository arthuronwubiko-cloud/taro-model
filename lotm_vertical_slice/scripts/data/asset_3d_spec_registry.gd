class_name Asset3DSpecRegistry
extends RefCounted

const MANIFEST_PATH := "res://tools/asset_3d_manifest.json"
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
	var spec = assets.get(asset_id, {})
	return spec if spec is Dictionary else {}

static func get_spec(asset_id: String) -> Dictionary:
	return get_asset(asset_id)

static func get_mob_spec_by_species(species_name: String) -> Dictionary:
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("species_name", spec.get("name", ""))) == species_name:
			return spec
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
	for asset_id in load_manifest().keys():
		var spec := get_asset(String(asset_id))
		if String(spec.get("source_name", spec.get("name", ""))) == source_name:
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
		if not ResourceLoader.exists(String(spec.get("glb_path", ""))):
			continue
	return {"ok": failures.is_empty(), "asset_count": assets.size(), "failures": failures}