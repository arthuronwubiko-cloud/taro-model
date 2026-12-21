class_name LoreChronicleSystem
extends Node

## Runtime 27-Volume Taros Saga Lore, Foreshadowing & Memorial System.
## - Loads res://data/taros_saga_lore.json (Volumes I-VI playable; VII, VIII, XI primary foreshadow targets).
## - Maps all 80 Main Quests cleanly across Volumes 1..6.
## - Tracks discovered foreshadowing clues from interaction-only NPC & villager conversations.
## - Tracks mandatory Seinen character deaths & Dawnspire Memorial Alcove keepsakes (fallen_characters).

signal foreshadowing_clue_discovered(clue_id: String, target_volume: int, character_name: String, line: String)
signal character_fallen(char_id: String, volume: int, cause: String, keepsake: String)

const LORE_DATA_PATH := "res://data/taros_saga_lore.json"

const NPC_ID_ALIASES := {
	"npc_kaelen_vance": "npc_student_kaelen",
	"npc_jaemin": "npc_student_kaelen",
	"kaelen_vance": "npc_student_kaelen",
	"npc_sera_lin": "npc_student_sera",
	"sera_lin": "npc_student_sera",
	"npc_rowan_halstead": "npc_prof_rowan",
	"rowan_halstead": "npc_prof_rowan",
	"npc_vex_marrow": "npc_rival_vex",
	"vex_marrow": "npc_rival_vex",
	"npc_veteran_elena": "npc_elena_cross",
	"elena_cross": "npc_elena_cross",
	"guildmaster_voss": "npc_guildmaster_voss",
	"guild_receptionist": "npc_guild_receptionist",
}

var _data: Dictionary = {}
var _loaded: bool = false
var _clue_index: Dictionary = {} # clue_id -> Dictionary metadata
var _bond_by_id: Dictionary = {} # char_id -> Dictionary
var _bond_alias_map: Dictionary = {} # alias -> char_id

var discovered_clues: Dictionary = {} # clue_id -> true
var fallen_characters: Dictionary = {} # char_id -> memorial Dictionary


func _ready() -> void:
	_ensure_loaded()


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(LORE_DATA_PATH):
		return
	var f := FileAccess.open(LORE_DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_data = parsed as Dictionary
		_build_indexes()


func _build_indexes() -> void:
	_clue_index.clear()
	_bond_by_id.clear()
	_bond_alias_map.clear()

	var convs: Dictionary = _data.get("npc_brief_conversations", {}) as Dictionary
	for nid_var in convs.keys():
		var nid := String(nid_var)
		var entry: Dictionary = convs[nid] as Dictionary
		var spk := String(entry.get("speaker", nid))
		var clues: Array = entry.get("clues", []) as Array
		for c_var in clues:
			if c_var is Dictionary:
				var c := (c_var as Dictionary).duplicate(true)
				var cid := String(c.get("clue_id", ""))
				if not cid.is_empty():
					c["npc_id"] = nid
					c["speaker"] = spk
					_clue_index[cid] = c

	var bonds: Array = _data.get("academy_bonds_and_fallen", []) as Array
	for b_var in bonds:
		if b_var is Dictionary:
			var b := b_var as Dictionary
			var ch_id := String(b.get("char_id", ""))
			if ch_id.is_empty():
				continue
			_bond_by_id[ch_id] = b
			_bond_alias_map[ch_id] = ch_id
			var npc_id := String(b.get("npc_id", ""))
			if not npc_id.is_empty():
				_bond_alias_map[npc_id] = ch_id
			for al in (b.get("aliases", []) as Array):
				_bond_alias_map[String(al)] = ch_id


func get_saga_overview() -> Dictionary:
	_ensure_loaded()
	return (_data.get("saga_overview", {}) as Dictionary).duplicate(true)


func get_saga_volume_list() -> Array:
	_ensure_loaded()
	var ov: Dictionary = _data.get("saga_overview", {}) as Dictionary
	return (ov.get("volumes_catalog", []) as Array).duplicate(true)


func get_playable_volumes() -> Array:
	_ensure_loaded()
	return (_data.get("playable_volumes", []) as Array).duplicate(true)


func get_acting_method_tenets() -> Array:
	_ensure_loaded()
	var ov: Dictionary = _data.get("saga_overview", {}) as Dictionary
	return (ov.get("acting_method_tenets", []) as Array).duplicate(true)


func get_volume_for_quest(quest_id: String) -> int:
	var qid := quest_id.strip_edges().to_lower()
	if qid.begins_with("act1_"):
		var num := int(qid.substr(5))
		if num <= 12:
			return 1
		if num <= 24:
			return 2
		return 3
	if qid.begins_with("act2_"):
		var num := int(qid.substr(5))
		if num <= 14:
			return 4
		if num <= 28:
			return 5
		return 6
	return 1


func get_volume_metadata(vol: int) -> Dictionary:
	_ensure_loaded()
	var out: Dictionary = {}
	var catalog: Array = (_data.get("saga_overview", {}) as Dictionary).get("volumes_catalog", []) as Array
	for v_var in catalog:
		if v_var is Dictionary and int((v_var as Dictionary).get("volume", 0)) == vol:
			out = (v_var as Dictionary).duplicate(true)
			break
	var playable: Array = _data.get("playable_volumes", []) as Array
	for pv_var in playable:
		if pv_var is Dictionary and int((pv_var as Dictionary).get("volume", 0)) == vol:
			var pv := pv_var as Dictionary
			for k in pv.keys():
				out[k] = pv[k]
			break
	return out


func get_foreshadowed_characters(target_volume: int = 0) -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	var chars: Array = _data.get("foreshadowed_characters", []) as Array
	for ch_var in chars:
		if ch_var is Dictionary:
			var ch := ch_var as Dictionary
			if target_volume <= 0 or int(ch.get("target_volume", 0)) == target_volume:
				out.append(ch.duplicate(true))
	return out


func get_academy_bonds() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	var bonds: Array = _data.get("academy_bonds_and_fallen", []) as Array
	for b_var in bonds:
		if b_var is Dictionary:
			out.append((b_var as Dictionary).duplicate(true))
	return out


func _resolve_npc_conversation_key(npc_id: String, profession: String = "") -> String:
	_ensure_loaded()
	var convs: Dictionary = _data.get("npc_brief_conversations", {}) as Dictionary
	var cleaned := npc_id.strip_edges().to_lower()
	if NPC_ID_ALIASES.has(cleaned):
		cleaned = String(NPC_ID_ALIASES[cleaned])
	if convs.has(cleaned):
		return cleaned
	var prof_clean := profession.strip_edges().to_lower()
	if not prof_clean.is_empty():
		var pkey := "profession_" + prof_clean
		if convs.has(pkey):
			return pkey
	# Heuristic fallback for dynamically named villager traders (e.g., "trader_blacksmith")
	for p in ["blacksmith", "mason", "alchemist", "shipwright", "tailor", "arcanist"]:
		if cleaned.contains(p) and convs.has("profession_" + p):
			return "profession_" + p
	if convs.has("townsfolk"):
		return "townsfolk"
	return ""


func get_npc_foreshadowing_line(npc_id: String, current_volume: int = 1, profession: String = "") -> Dictionary:
	_ensure_loaded()
	var key := _resolve_npc_conversation_key(npc_id, profession)
	if key.is_empty():
		return {}
	var convs: Dictionary = _data.get("npc_brief_conversations", {}) as Dictionary
	var entry: Dictionary = convs.get(key, {}) as Dictionary
	var clues: Array = entry.get("clues", []) as Array
	if clues.is_empty():
		return {}

	var eligible: Array[Dictionary] = []
	for c_var in clues:
		if c_var is Dictionary:
			var c := c_var as Dictionary
			if int(c.get("min_volume", 1)) <= maxi(1, current_volume):
				eligible.append(c)
	if eligible.is_empty():
		eligible.append(clues[0] as Dictionary)

	# Prefer an undiscovered clue first so players naturally uncover all foreshadowing threads
	var chosen: Dictionary = eligible[0]
	for cand in eligible:
		var cand_id := String(cand.get("clue_id", ""))
		if not cand_id.is_empty() and not discovered_clues.has(cand_id):
			chosen = cand
			break

	var clue_id := String(chosen.get("clue_id", ""))
	var target_vol := int(chosen.get("target_volume", 7))
	var char_id := String(chosen.get("character_id", ""))
	var char_name := String(chosen.get("character_name", ""))
	var line_text := String(chosen.get("line", ""))
	var speaker := String(entry.get("speaker", npc_id))

	# Check for fallen-classmate / mentor memorial dialogue reaction when applicable
	var memorial_line := ""
	var overrides: Dictionary = entry.get("memorial_overrides", {}) as Dictionary
	for fallen_id in overrides.keys():
		if is_character_fallen(String(fallen_id)):
			memorial_line = String(overrides[fallen_id])
			break

	var newly_discovered := false
	if not clue_id.is_empty() and not discovered_clues.has(clue_id):
		discovered_clues[clue_id] = true
		newly_discovered = true
		foreshadowing_clue_discovered.emit(clue_id, target_vol, char_name, line_text)

	return {
		"clue_id": clue_id,
		"npc_id": key,
		"speaker": speaker,
		"target_volume": target_vol,
		"character_id": char_id,
		"character_name": char_name,
		"line": line_text,
		"memorial_line": memorial_line,
		"newly_discovered": newly_discovered,
	}


func get_discovered_foreshadowing_summary() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for cid_var in discovered_clues.keys():
		var cid := String(cid_var)
		if _clue_index.has(cid):
			out.append((_clue_index[cid] as Dictionary).duplicate(true))
		else:
			out.append({"clue_id": cid})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va := int(a.get("target_volume", 0))
		var vb := int(b.get("target_volume", 0))
		if va != vb:
			return va < vb
		return String(a.get("clue_id", "")) < String(b.get("clue_id", ""))
	)
	return out


func resolve_character_id(char_id: String) -> String:
	_ensure_loaded()
	var cleaned := char_id.strip_edges().to_lower()
	if _bond_alias_map.has(cleaned):
		return String(_bond_alias_map[cleaned])
	return cleaned


func record_character_death(char_id: String, volume: int, cause: String, keepsake: String = "") -> Dictionary:
	_ensure_loaded()
	var canonical := resolve_character_id(char_id)
	if canonical.is_empty():
		return {}
	var bond: Dictionary = _bond_by_id.get(canonical, {}) as Dictionary
	var final_vol := volume if volume > 0 else int(bond.get("death_volume", 1))
	var final_cause := cause if not cause.is_empty() else String(bond.get("cause", "Fell in the line of duty."))
	var final_keepsake := keepsake if not keepsake.is_empty() else String(bond.get("keepsake", "Cracked Brass Crest"))
	var entry := {
		"char_id": canonical,
		"npc_id": String(bond.get("npc_id", "")),
		"name": String(bond.get("name", canonical.replace("_", " ").capitalize())),
		"role": String(bond.get("role", "Dawnspire Ally")),
		"volume": final_vol,
		"death_quest_id": String(bond.get("death_quest_id", "")),
		"fate_type": String(bond.get("fate_type", "sacrifice")),
		"cause": final_cause,
		"keepsake": final_keepsake,
		"memorial_epitaph": String(bond.get("memorial_epitaph", "%s — Remembered in Dawnspire's Memorial Alcove." % String(bond.get("name", canonical)))),
	}
	var is_new := not fallen_characters.has(canonical)
	fallen_characters[canonical] = entry
	if is_new:
		character_fallen.emit(canonical, final_vol, final_cause, final_keepsake)
	return entry


func is_character_fallen(char_id: String) -> bool:
	var canonical := resolve_character_id(char_id)
	return fallen_characters.has(canonical)


func get_memorial_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in fallen_characters.keys():
		if fallen_characters[k] is Dictionary:
			out.append((fallen_characters[k] as Dictionary).duplicate(true))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va := int(a.get("volume", 0))
		var vb := int(b.get("volume", 0))
		if va != vb:
			return va < vb
		return String(a.get("name", "")) < String(b.get("name", ""))
	)
	return out


func check_quest_character_fall(quest_id: String) -> Dictionary:
	## Automatically records canonical fallen-character consequences when their climactic quest completes.
	_ensure_loaded()
	for ch_id in _bond_by_id.keys():
		var b: Dictionary = _bond_by_id[ch_id] as Dictionary
		if String(b.get("death_quest_id", "")) == quest_id and not fallen_characters.has(ch_id):
			return record_character_death(
				ch_id,
				int(b.get("death_volume", 1)),
				String(b.get("cause", "")),
				String(b.get("keepsake", ""))
			)
	return {}


func to_save_dict() -> Dictionary:
	return {
		"discovered_clues": discovered_clues.duplicate(true),
		"fallen_characters": fallen_characters.duplicate(true),
	}


func from_save_dict(d: Dictionary) -> void:
	discovered_clues = {}
	if d.has("discovered_clues") and d["discovered_clues"] is Dictionary:
		discovered_clues = (d["discovered_clues"] as Dictionary).duplicate(true)
	fallen_characters = {}
	if d.has("fallen_characters") and d["fallen_characters"] is Dictionary:
		fallen_characters = (d["fallen_characters"] as Dictionary).duplicate(true)
