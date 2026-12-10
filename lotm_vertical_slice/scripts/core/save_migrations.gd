class_name SaveMigration
extends RefCounted

const CURRENT_VERSION := 4

static func migrate(payload: Dictionary) -> Dictionary:
	if payload.is_empty():
		return {"ok": false, "message": "Save payload is empty.", "payload": {}}
	var source_version := clampi(int(payload.get("version", 1)), 1, CURRENT_VERSION)
	var migrated := payload.duplicate(true)

	if source_version < 2:
		migrated["progression"] = _dictionary_or_empty(migrated.get("progression"))
		migrated["combat"] = _dictionary_or_empty(migrated.get("combat"))
	if source_version < 3:
		migrated["story"] = _dictionary_or_empty(migrated.get("story"))
		migrated["skill_tree"] = _dictionary_or_empty(migrated.get("skill_tree"))
	if source_version < 4:
		var story_data := _dictionary_or_empty(migrated.get("story"))
		var quest_stats := _dictionary_or_empty(story_data.get("stats", story_data.get("quest_stats", {})))
		var has_shrine := int(quest_stats.get("shrine", 0)) >= 1
		var combat_data := _dictionary_or_empty(migrated.get("combat"))
		var raw_weapons = combat_data.get("weapons", [])
		var has_weapon := raw_weapons is Array and (raw_weapons as Array).size() > 0
		migrated["core_loop"] = {
			"active": not has_shrine or has_weapon,
			"completed": false,
			"stage": 2 if has_shrine and has_weapon else (1 if has_shrine else 0),
			"attack_count": 0,
			"elapsed_seconds": 0.0
		}

	migrated["version"] = CURRENT_VERSION
	var progression_data := _dictionary_or_empty(migrated.get("progression"))
	if progression_data.is_empty():
		return {"ok": false, "message": "Save payload has no progression data.", "payload": {}}
	return {
		"ok": true,
		"message": "Save migrated from v%d to v%d." % [source_version, CURRENT_VERSION],
		"from_version": source_version,
		"payload": migrated
	}

static func _dictionary_or_empty(value) -> Dictionary:
	return value if value is Dictionary else {}
