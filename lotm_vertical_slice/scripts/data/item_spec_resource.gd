class_name ItemSpecResource
extends Resource

## Typed Resource representation of an Asset3DSpecRegistry entry (U6).
## Replaces stringly-typed Dictionary lookups with statically typed inspector-editable data.

@export var asset_id: String = ""
@export var display_name: String = ""
@export var category: String = ""
@export var glb_path: String = ""
@export var dimensions_m: Vector3 = Vector3.ONE
@export var material_profile: String = "generic"


static func from_dict(id: String, raw: Dictionary) -> ItemSpecResource:
	var res := ItemSpecResource.new()
	res.asset_id = id
	res.display_name = String(raw.get("name", id))
	res.category = String(raw.get("category", ""))
	res.glb_path = String(raw.get("glb_path", raw.get("path", "")))
	res.material_profile = String(raw.get("material_profile", "generic"))
	var dims: Variant = raw.get("dimensions_m", null)
	if dims is Array and (dims as Array).size() >= 3:
		var arr: Array = dims as Array
		res.dimensions_m = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	elif dims is Dictionary:
		var dd: Dictionary = dims as Dictionary
		res.dimensions_m = Vector3(float(dd.get("w", 1.0)), float(dd.get("h", 1.0)), float(dd.get("d", 1.0)))
	return res
