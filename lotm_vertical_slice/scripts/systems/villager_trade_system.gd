class_name VillagerTradeSystem
extends Node

## Workstation-driven NPC Villager Professions & Trading System for Legends of the Taros.
## Cohesive stylized fantasy economy — ZERO blocky visuals, ZERO banned IP tokens.
## Scans nearby JobCraftingSystem workstations, assigns/switches/locks 6 professions,
## handles theft reputation penalties & reactions, 5 Minecraft-inspired trade tiers,
## XP progression, stock caps with daily workstation restocking, and price modifiers.

signal villager_registered(npc_id: String, profile: Dictionary)
signal profession_changed(npc_id: String, old_profession: String, new_profession: String)
signal trade_completed(npc_id: String, offer_id: String, result: Dictionary)
signal villager_tier_up(npc_id: String, new_tier: int, tier_name: String)
signal reputation_changed(npc_id: String, new_reputation: int, delta: int, reason: String)
signal villager_theft_reacted(npc_id: String, workstation_id: String, reaction_text: String)
signal villagers_restocked(restocked_count: int)
signal fruit_purchased(fruit_id: String, npc_id: String)
signal blueprint_purchased(blueprint_id: String, npc_id: String)
signal boat_upgrade_purchased(upgrade_id: String, npc_id: String)
signal profession_xp_awarded(profession: String, xp_gain: int, npc_id: String)
signal villager_foreshadowing_line(npc_id: String, speaker: String, target_volume: int, character_name: String, line: String)

const PROFESSION_LEVELUP_ITEMS := {
	"blacksmith": ["raw_iron_ore", "coal_coke_fuel", "smelted_iron_ingot", "tempered_whetstone", "forged_rivets", "smith_tongs"],
	"mason": ["quarry_stone", "mortar_clay", "masonry_chisel", "dressed_ashlar_block", "polished_marble_trim", "keystone_slab"],
	"alchemist": ["wild_herbs", "crystal_dust", "distilled_phial", "alchemical_catalyst", "essence_tincture", "philosopher_salt"],
	"shipwright": ["seasoned_timber", "tar_pitch", "canvas_bolt", "brass_compass", "oak_ship_ribs", "rigging_rope"],
	"tailor": ["flax_fiber", "woven_cloth", "dyed_silk_thread", "bone_needle", "leather_trim", "fine_mantle_bolt"],
	"arcanist": ["spirit_crystal_shard", "runic_ink", "parchment_scroll", "resonance_prism", "astral_wax", "leystone_focus"],
}

const WORKSTATION_SCAN_RADIUS: float = 18.0
const THEFT_REPUTATION_PENALTY: int = -25
const TRADE_REPUTATION_GAIN: int = 2
const MAX_REPUTATION: int = 100
const MIN_REPUTATION: int = -100
const MAX_RESTOCKS_PER_DAY: int = 2

const WORKSTATION_TO_PROFESSION := {
	"iron_forge": "blacksmith",
	"masonry_wheel": "mason",
	"alchemy_alembic": "alchemist",
	"shipwright_bench": "shipwright",
	"weaver_loom": "tailor",
	"runic_table": "arcanist",
}

const PROFESSION_META := {
	"unemployed": {
		"label": "Villager",
		"workstation": "",
		"color": Color("#9B9280"),
		"icon": "person",
	},
	"blacksmith": {
		"label": "Blacksmith",
		"workstation": "iron_forge",
		"color": Color("#D97A42"),
		"icon": "sword",
	},
	"mason": {
		"label": "Mason",
		"workstation": "masonry_wheel",
		"color": Color("#B8AE99"),
		"icon": "shield",
	},
	"alchemist": {
		"label": "Alchemist",
		"workstation": "alchemy_alembic",
		"color": Color("#47B89B"),
		"icon": "potion",
	},
	"shipwright": {
		"label": "Shipwright",
		"workstation": "shipwright_bench",
		"color": Color("#56C8E8"),
		"icon": "compass",
	},
	"tailor": {
		"label": "Tailor",
		"workstation": "weaver_loom",
		"color": Color("#C77BD9"),
		"icon": "bag",
	},
	"arcanist": {
		"label": "Arcanist",
		"workstation": "runic_table",
		"color": Color("#9E66FA"),
		"icon": "star",
	},
}

## 5 Minecraft-inspired profession tiers with cumulative XP thresholds.
const PROFESSION_TIERS: Array[Dictionary] = [
	{"tier": 1, "name": "Novice", "min_xp": 0},
	{"tier": 2, "name": "Apprentice", "min_xp": 10},
	{"tier": 3, "name": "Journeyman", "min_xp": 70},
	{"tier": 4, "name": "Expert", "min_xp": 150},
	{"tier": 5, "name": "Master", "min_xp": 250},
]

# External system references (optional, duck-typed safely for unit tests)
var progression: Node = null
var combat_and_crafting: Node = null
var fruit_system: Node = null
var job_crafting_system: Node = null
var dialogue_system: Node = null
var lore_chronicle: LoreChronicleSystem = null
var harvest_food_system: Node = null

# Village-wide reputation [-100, +100]
var village_reputation: int = 0
var _restocks_today: int = 0
var _current_day: int = 0

# Keyed by npc_id -> villager state Dictionary
var _villagers: Dictionary = {}

# Keyed by workstation_instance_id -> Dictionary {instance_id, id/type, pos, owner, claimed_by}
var _workstations: Dictionary = {}

# Trade catalog cache: profession -> Array[Dictionary]
var _catalog: Dictionary = {}

# Optional local fallback wallet/inventory when progression/combat_and_crafting are null
var _fallback_gold: int = 200
var _fallback_materials: Dictionary = {}

# Bound signal tracking to prevent duplicate connections
var _bound_jcs_id: int = 0


func _ready() -> void:
	_build_trade_catalog()


func _ensure_catalog() -> void:
	if _catalog.is_empty():
		_build_trade_catalog()


func get_lore_chronicle() -> LoreChronicleSystem:
	if lore_chronicle != null and is_instance_valid(lore_chronicle):
		return lore_chronicle
	if dialogue_system != null and dialogue_system.has_method("get_lore_chronicle"):
		lore_chronicle = dialogue_system.call("get_lore_chronicle") as LoreChronicleSystem
		if lore_chronicle != null and is_instance_valid(lore_chronicle):
			return lore_chronicle
	lore_chronicle = LoreChronicleSystem.new()
	lore_chronicle.name = "LoreChronicleSystem"
	add_child(lore_chronicle)
	return lore_chronicle


func get_villager_greeting_with_foreshadowing(npc_id: String, current_volume: int = 1) -> Dictionary:
	## Interaction-only brief foreshadowing line for a villager/trader (zero ambient chatter).
	var prof := "unemployed"
	var display_name := npc_id
	if _villagers.has(npc_id):
		var v: Dictionary = _villagers[npc_id] as Dictionary
		prof = String(v.get("profession", "unemployed"))
		display_name = String(v.get("name", npc_id))
	var clue := get_lore_chronicle().get_npc_foreshadowing_line(npc_id, current_volume, prof)
	if clue.is_empty():
		return {}
	clue["profession"] = prof
	if not display_name.is_empty() and String(clue.get("speaker", "")).begins_with("Village "):
		clue["speaker"] = display_name
	if _villagers.has(npc_id):
		(_villagers[npc_id] as Dictionary)["last_foreshadowing_line"] = String(clue.get("line", ""))
	emit_signal(
		"villager_foreshadowing_line",
		npc_id,
		String(clue.get("speaker", display_name)),
		int(clue.get("target_volume", 0)),
		String(clue.get("character_name", "")),
		String(clue.get("line", ""))
	)
	return clue


func bind_systems(p_progression: Node = null, p_combat: Node = null, p_fruit: Node = null, p_dialogue: Node = null) -> void:
	if p_progression != null:
		progression = p_progression
	if p_combat != null:
		combat_and_crafting = p_combat
	if p_fruit != null:
		fruit_system = p_fruit
	if p_dialogue != null:
		dialogue_system = p_dialogue
		if dialogue_system.has_method("get_lore_chronicle"):
			lore_chronicle = dialogue_system.call("get_lore_chronicle") as LoreChronicleSystem


func bind_job_crafting_system(jcs: Node) -> void:
	if jcs == null:
		return
	var obj_id: int = jcs.get_instance_id()
	if _bound_jcs_id == obj_id:
		return
	job_crafting_system = jcs
	_bound_jcs_id = obj_id
	if jcs.has_signal("workstation_placed") and not jcs.is_connected("workstation_placed", Callable(self, "_on_jcs_workstation_placed")):
		jcs.connect("workstation_placed", Callable(self, "_on_jcs_workstation_placed"))
	if jcs.has_signal("workstation_lifted") and not jcs.is_connected("workstation_lifted", Callable(self, "_on_jcs_workstation_lifted")):
		jcs.connect("workstation_lifted", Callable(self, "_on_jcs_workstation_lifted"))
	rescan_workstations()


func bind_harvest_food_system(hfs: Node) -> void:
	harvest_food_system = hfs


func get_perfume_affinity_bonus(npc_id: String) -> float:
	if harvest_food_system == null or not harvest_food_system.has_method("get_npc_affinity_bonus"):
		return 0.0
	var prof: String = ""
	if _villagers.has(npc_id):
		prof = String((_villagers[npc_id] as Dictionary).get("profession", ""))
	return float(harvest_food_system.call("get_npc_affinity_bonus", npc_id, prof))


func get_perfume_trade_multiplier(npc_id: String) -> float:
	if harvest_food_system == null or not harvest_food_system.has_method("get_trade_yield_multiplier"):
		return 1.0
	var prof: String = ""
	if _villagers.has(npc_id):
		prof = String((_villagers[npc_id] as Dictionary).get("profession", ""))
	return float(harvest_food_system.call("get_trade_yield_multiplier", npc_id, prof))


func _on_jcs_workstation_placed(ws_data: Dictionary) -> void:
	on_workstation_placed(ws_data)


func _on_jcs_workstation_lifted(ws_data: Dictionary) -> void:
	on_workstation_lifted(ws_data)


# ---------------------------------------------------------------------------
# Workstation Registration & Theft / Relocation Logic
# ---------------------------------------------------------------------------

func register_workstation(instance_id: String, workstation_type: String, world_pos: Vector3, village_owned: bool = true) -> void:
	var ws_type: String = workstation_type.to_lower().strip_edges()
	var ws_data := {
		"instance_id": instance_id,
		"workstation_id": ws_type,
		"pos": world_pos,
		"village_owned": village_owned,
		"claimed_by": "",
	}
	on_workstation_placed(ws_data)


func _extract_ws_id(ws_data: Dictionary) -> String:
	for k in ["workstation_id", "station_id", "job_station_id", "type", "id"]:
		if ws_data.has(k) and not String(ws_data[k]).is_empty():
			return String(ws_data[k]).to_lower().strip_edges()
	return ""


func _extract_ws_instance_id(ws_data: Dictionary, fallback_type: String) -> String:
	for k in ["instance_id", "uid", "guid"]:
		if ws_data.has(k) and not String(ws_data[k]).is_empty():
			return String(ws_data[k])
	var pos_val: Vector3 = _extract_ws_pos(ws_data)
	return "%s_%.1f_%.1f_%.1f" % [fallback_type, pos_val.x, pos_val.y, pos_val.z]


func _extract_ws_pos(ws_data: Dictionary) -> Vector3:
	for k in ["pos", "position", "world_pos", "global_position"]:
		if ws_data.has(k):
			var v: Variant = ws_data[k]
			if v is Vector3:
				return v as Vector3
	return Vector3.ZERO


func _extract_ws_village_owned(ws_data: Dictionary) -> bool:
	if ws_data.has("stolen") and bool(ws_data["stolen"]):
		return true
	if ws_data.has("village_owned"):
		return bool(ws_data["village_owned"])
	if ws_data.has("owner"):
		var owner_str: String = String(ws_data["owner"]).to_lower()
		return owner_str != "player"
	return true


func rescan_workstations() -> void:
	if job_crafting_system == null or not job_crafting_system.has_method("get_workstations"):
		_assign_unclaimed_workstations()
		return
	var raw_list: Variant = job_crafting_system.call("get_workstations")
	if raw_list is Array:
		var seen: Dictionary = {}
		for entry in raw_list:
			if entry is Dictionary:
				var ws_d: Dictionary = entry as Dictionary
				var ws_type: String = _extract_ws_id(ws_d)
				if ws_type.is_empty() or not WORKSTATION_TO_PROFESSION.has(ws_type):
					continue
				var inst_id: String = _extract_ws_instance_id(ws_d, ws_type)
				seen[inst_id] = true
				if not _workstations.has(inst_id):
					_workstations[inst_id] = {
						"instance_id": inst_id,
						"workstation_id": ws_type,
						"pos": _extract_ws_pos(ws_d),
						"village_owned": _extract_ws_village_owned(ws_d),
						"claimed_by": "",
					}
				else:
					_workstations[inst_id]["pos"] = _extract_ws_pos(ws_d)
		# Drop stations that disappeared externally
		var to_remove: Array[String] = []
		for existing_id in _workstations.keys():
			if not seen.has(existing_id):
				to_remove.append(String(existing_id))
		for rid in to_remove:
			var removed_ws: Dictionary = _workstations[rid]
			_workstations.erase(rid)
			var owner_npc: String = String(removed_ws.get("claimed_by", ""))
			if not owner_npc.is_empty() and _villagers.has(owner_npc):
				_detach_workstation_from_villager(owner_npc, String(removed_ws.get("workstation_id", "")), false)
	_assign_unclaimed_workstations()


func on_workstation_placed(ws_data: Dictionary) -> void:
	_ensure_catalog()
	var ws_type: String = _extract_ws_id(ws_data)
	if ws_type.is_empty() or not WORKSTATION_TO_PROFESSION.has(ws_type):
		return
	var inst_id: String = _extract_ws_instance_id(ws_data, ws_type)
	var ws_pos: Vector3 = _extract_ws_pos(ws_data)
	var entry := {
		"instance_id": inst_id,
		"workstation_id": ws_type,
		"pos": ws_pos,
		"village_owned": _extract_ws_village_owned(ws_data),
		"claimed_by": "",
	}
	_workstations[inst_id] = entry
	_assign_unclaimed_workstations()


func on_workstation_lifted(ws_data: Dictionary) -> Dictionary:
	_ensure_catalog()
	var ws_type: String = _extract_ws_id(ws_data)
	var inst_id: String = _extract_ws_instance_id(ws_data, ws_type)
	var ws_pos: Vector3 = _extract_ws_pos(ws_data)
	var is_village_owned: bool = _extract_ws_village_owned(ws_data)

	# Locate matching tracked workstation by instance_id first, then nearest of same type.
	var found_key: String = ""
	if _workstations.has(inst_id):
		found_key = inst_id
	elif not ws_type.is_empty():
		var best_dist: float = 999999.0
		for k in _workstations.keys():
			var d: Dictionary = _workstations[k]
			if String(d.get("workstation_id", "")) == ws_type:
				var dist: float = (d.get("pos", Vector3.ZERO) as Vector3).distance_to(ws_pos)
				if dist < best_dist:
					best_dist = dist
					found_key = String(k)

	var affected_npc_id: String = ""
	var reaction_text: String = ""
	if not found_key.is_empty():
		var ws_entry: Dictionary = _workstations[found_key]
		is_village_owned = is_village_owned or bool(ws_entry.get("village_owned", false))
		affected_npc_id = String(ws_entry.get("claimed_by", ""))
		if ws_type.is_empty():
			ws_type = String(ws_entry.get("workstation_id", ""))
		_workstations.erase(found_key)

	# Fallback: nearest villager within scan radius if workstation had no explicit owner
	if affected_npc_id.is_empty() and not ws_type.is_empty():
		var target_prof: String = String(WORKSTATION_TO_PROFESSION.get(ws_type, ""))
		var nearest_d: float = WORKSTATION_SCAN_RADIUS
		for vid in _villagers.keys():
			var v: Dictionary = _villagers[vid]
			var d_m: float = (v.get("pos", Vector3.ZERO) as Vector3).distance_to(ws_pos)
			if d_m <= nearest_d and (String(v.get("profession", "")) == target_prof or affected_npc_id.is_empty()):
				nearest_d = d_m
				affected_npc_id = String(vid)

	if is_village_owned:
		var reason: String = "Stole village %s" % ws_type.replace("_", " ").capitalize()
		adjust_reputation(affected_npc_id, THEFT_REPUTATION_PENALTY, reason)

	if not affected_npc_id.is_empty() and _villagers.has(affected_npc_id):
		if is_village_owned:
			var v_prof: Dictionary = _villagers[affected_npc_id]
			v_prof["grudge"] = clampi(int(v_prof.get("grudge", 0)) + 25, 0, 100)
			var npc_name: String = String(v_prof.get("name", affected_npc_id))
			var pretty_ws: String = ws_type.replace("_", " ").capitalize()
			reaction_text = "%s: \"Hey! Put that %s back! Prices just went up until you earn back our trust.\"" % [npc_name, pretty_ws]
			v_prof["last_reaction"] = reaction_text
			emit_signal("villager_theft_reacted", affected_npc_id, ws_type, reaction_text)
			if dialogue_system != null and dialogue_system.has_method("show_bark"):
				dialogue_system.call("show_bark", affected_npc_id, reaction_text)
		_detach_workstation_from_villager(affected_npc_id, ws_type, true)

	return {
		"ok": true,
		"workstation_id": ws_type,
		"affected_npc_id": affected_npc_id,
		"village_owned": is_village_owned,
		"reaction": reaction_text,
		"reputation": village_reputation,
	}


func _detach_workstation_from_villager(npc_id: String, _ws_type: String, try_reassign: bool) -> void:
	if not _villagers.has(npc_id):
		return
	var v: Dictionary = _villagers[npc_id]
	v["workstation_instance_id"] = ""
	if bool(v.get("profession_locked", false)):
		# Locked by completed trade XP -> keep profession & tier, mark workstation missing
		v["needs_workstation"] = true
	else:
		var old_prof: String = String(v.get("profession", "unemployed"))
		v["profession"] = "unemployed"
		v["needs_workstation"] = false
		_reset_offers_for_villager(npc_id)
		if old_prof != "unemployed":
			emit_signal("profession_changed", npc_id, old_prof, "unemployed")
	if try_reassign:
		_assign_unclaimed_workstations()


func _assign_unclaimed_workstations() -> void:
	# First pass: let locked villagers missing their workstation reclaim a matching nearby station
	for vid in _villagers.keys():
		var v: Dictionary = _villagers[vid]
		if not bool(v.get("profession_locked", false)) or not bool(v.get("needs_workstation", false)):
			continue
		var want_prof: String = String(v.get("profession", ""))
		var best_ws_id: String = _find_nearest_unclaimed_ws(v.get("pos", Vector3.ZERO) as Vector3, want_prof)
		if not best_ws_id.is_empty():
			_workstations[best_ws_id]["claimed_by"] = String(vid)
			v["workstation_instance_id"] = best_ws_id
			v["needs_workstation"] = false

	# Second pass: let unemployed villagers claim nearest unclaimed workstation within radius
	for ws_id in _workstations.keys():
		var ws: Dictionary = _workstations[ws_id]
		if not String(ws.get("claimed_by", "")).is_empty():
			continue
		var ws_type: String = String(ws.get("workstation_id", ""))
		var new_prof: String = String(WORKSTATION_TO_PROFESSION.get(ws_type, ""))
		if new_prof.is_empty():
			continue
		var ws_pos: Vector3 = ws.get("pos", Vector3.ZERO) as Vector3
		var best_vid: String = ""
		var best_dist: float = WORKSTATION_SCAN_RADIUS
		for vid in _villagers.keys():
			var v: Dictionary = _villagers[vid]
			if bool(v.get("profession_locked", false)):
				continue
			if String(v.get("profession", "unemployed")) != "unemployed":
				continue
			var d: float = (v.get("pos", Vector3.ZERO) as Vector3).distance_to(ws_pos)
			if d <= best_dist:
				best_dist = d
				best_vid = String(vid)
		if not best_vid.is_empty():
			ws["claimed_by"] = best_vid
			var v_target: Dictionary = _villagers[best_vid]
			var old_prof: String = String(v_target.get("profession", "unemployed"))
			v_target["profession"] = new_prof
			v_target["workstation_instance_id"] = String(ws_id)
			v_target["needs_workstation"] = false
			_reset_offers_for_villager(best_vid)
			if old_prof != new_prof:
				emit_signal("profession_changed", best_vid, old_prof, new_prof)


func _find_nearest_unclaimed_ws(pos: Vector3, profession: String) -> String:
	var best_id: String = ""
	var best_dist: float = WORKSTATION_SCAN_RADIUS
	for ws_id in _workstations.keys():
		var ws: Dictionary = _workstations[ws_id]
		if not String(ws.get("claimed_by", "")).is_empty():
			continue
		var ws_type: String = String(ws.get("workstation_id", ""))
		if String(WORKSTATION_TO_PROFESSION.get(ws_type, "")) != profession:
			continue
		var d: float = (ws.get("pos", Vector3.ZERO) as Vector3).distance_to(pos)
		if d <= best_dist:
			best_dist = d
			best_id = String(ws_id)
	return best_id


# ---------------------------------------------------------------------------
# Villager Registration & World Sync
# ---------------------------------------------------------------------------

func register_villager(npc_id: String, npc_name: String, world_pos: Vector3, initial_profession: String = "") -> Dictionary:
	_ensure_catalog()
	var prof: String = initial_profession.to_lower().strip_edges()
	if prof.is_empty() or not PROFESSION_META.has(prof):
		prof = "unemployed"
	var profile := {
		"id": npc_id,
		"name": npc_name,
		"pos": world_pos,
		"profession": prof,
		"trade_xp": 0,
		"tier": 1,
		"profession_locked": false,
		"workstation_instance_id": "",
		"needs_workstation": false,
		"grudge": 0,
		"last_reaction": "",
		"offer_stocks": {},
	}
	_villagers[npc_id] = profile
	_reset_offers_for_villager(npc_id)
	_assign_unclaimed_workstations()
	emit_signal("villager_registered", npc_id, _villagers[npc_id])
	return _villagers[npc_id]


func sync_villagers_from_world(world_npcs: Array) -> void:
	_ensure_catalog()
	for entry in world_npcs:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var nid: String = String(d.get("id", ""))
		if nid.is_empty():
			continue
		var nname: String = String(d.get("name", nid))
		var npos: Vector3 = d.get("pos", Vector3.ZERO) as Vector3
		if _villagers.has(nid):
			_villagers[nid]["name"] = nname
			_villagers[nid]["pos"] = npos
			continue
		var default_prof: String = _infer_default_profession(nid, nname)
		register_villager(nid, nname, npos, default_prof)
		# Seed a matching village workstation right near each default professional NPC
		# if no workstation of that type is already registered near them.
		if default_prof != "unemployed":
			var ws_type: String = String(PROFESSION_META[default_prof]["workstation"])
			if _find_nearest_unclaimed_ws(npos, default_prof).is_empty() and String(_villagers[nid].get("workstation_instance_id", "")).is_empty():
				register_workstation("village_%s_%s" % [ws_type, nid], ws_type, npos + Vector3(1.8, 0.0, 0.6), true)


func _infer_default_profession(npc_id: String, npc_name: String) -> String:
	var key: String = (npc_id + " " + npc_name).to_lower()
	if key.contains("forgemaster") or key.contains("blacksmith") or key.contains("kaelen"):
		return "blacksmith"
	if key.contains("alchemist") or key.contains("vesper") or key.contains("barkeep"):
		return "alchemist"
	if key.contains("captain") or key.contains("shipwright") or key.contains("quartermaster") or key.contains("navigator") or key.contains("isolde"):
		return "shipwright"
	if key.contains("mason") or key.contains("machinist") or key.contains("clocksmith") or key.contains("constable"):
		return "mason"
	if key.contains("merchant") or key.contains("tailor") or key.contains("amara"):
		return "tailor"
	if key.contains("archivist") or key.contains("oracle") or key.contains("inventor") or key.contains("seer") or key.contains("arcanist"):
		return "arcanist"
	return "unemployed"


func get_villager(npc_id: String) -> Dictionary:
	return _villagers.get(npc_id, {}) as Dictionary


func get_all_villagers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in _villagers.keys():
		out.append(_villagers[k] as Dictionary)
	return out


func get_profession_meta(profession: String) -> Dictionary:
	return PROFESSION_META.get(profession, PROFESSION_META["unemployed"]) as Dictionary


# ---------------------------------------------------------------------------
# Tier, XP & Reputation Calculations
# ---------------------------------------------------------------------------

func get_tier_info(xp: int) -> Dictionary:
	var clamped_xp: int = maxi(0, xp)
	var current_tier: int = 1
	var current_name: String = "Novice"
	var current_min: int = 0
	var next_min: int = 10
	for i in range(PROFESSION_TIERS.size()):
		var t: Dictionary = PROFESSION_TIERS[i]
		if clamped_xp >= int(t["min_xp"]):
			current_tier = int(t["tier"])
			current_name = String(t["name"])
			current_min = int(t["min_xp"])
			if i + 1 < PROFESSION_TIERS.size():
				next_min = int(PROFESSION_TIERS[i + 1]["min_xp"])
			else:
				next_min = current_min
	var is_max: bool = current_tier >= PROFESSION_TIERS.size()
	var progress: float = 1.0 if is_max else clampf(float(clamped_xp - current_min) / float(maxi(1, next_min - current_min)), 0.0, 1.0)
	return {
		"tier": current_tier,
		"name": current_name,
		"xp": clamped_xp,
		"min_xp": current_min,
		"next_min_xp": next_min,
		"progress": progress,
		"is_max": is_max,
	}


func get_reputation(npc_id: String = "") -> int:
	if npc_id.is_empty() or not _villagers.has(npc_id):
		return village_reputation
	var grudge: int = int((_villagers[npc_id] as Dictionary).get("grudge", 0))
	return clampi(village_reputation - int(round(float(grudge) * 0.5)), MIN_REPUTATION, MAX_REPUTATION)


func adjust_reputation(npc_id: String, delta: int, reason: String = "") -> int:
	village_reputation = clampi(village_reputation + delta, MIN_REPUTATION, MAX_REPUTATION)
	emit_signal("reputation_changed", npc_id, village_reputation, delta, reason)
	return village_reputation


func get_price_multiplier(npc_id: String = "") -> float:
	var eff_rep: int = get_reputation(npc_id)
	var mult: float = 1.0
	if eff_rep > 0:
		mult = 1.0 - (float(eff_rep) / 100.0) * 0.40
	elif eff_rep < 0:
		mult = 1.0 + (float(absi(eff_rep)) / 100.0) * 0.80
	return clampf(snappedf(mult, 0.01), 0.50, 2.50)


func get_reputation_modifier_label(npc_id: String = "") -> String:
	var mult: float = get_price_multiplier(npc_id)
	var pct: int = int(round((mult - 1.0) * 100.0))
	if pct < 0:
		return "%d%% Discount" % pct
	elif pct > 0:
		return "+%d%% Penalty" % pct
	return "Standard Prices"


func get_effective_price(npc_id: String, offer: Dictionary) -> int:
	var base_gold: int = int(offer.get("gold_cost", 0))
	if base_gold <= 0:
		return 0
	var mode: String = String(offer.get("mode", "buy"))
	if mode == "sell":
		# Selling payout never increases from negative reputation penalty.
		return base_gold
	var mult: float = get_price_multiplier(npc_id)
	var perfume_aff: float = get_perfume_affinity_bonus(npc_id)
	if perfume_aff > 0.0:
		mult *= (1.0 - perfume_aff)
	return maxi(1, int(round(float(base_gold) * mult)))


# ---------------------------------------------------------------------------
# Offers, Trading & Daily Restocking
# ---------------------------------------------------------------------------

func _reset_offers_for_villager(npc_id: String) -> void:
	if not _villagers.has(npc_id):
		return
	var v: Dictionary = _villagers[npc_id]
	var prof: String = String(v.get("profession", "unemployed"))
	var offers: Array = _catalog.get(prof, [])
	var stock_map: Dictionary = {}
	for o in offers:
		var od: Dictionary = o as Dictionary
		stock_map[String(od["id"])] = int(od.get("max_stock", 6))
	v["offer_stocks"] = stock_map


func get_offers_for_villager(npc_id: String, include_locked_tiers: bool = false) -> Array[Dictionary]:
	_ensure_catalog()
	var out: Array[Dictionary] = []
	if not _villagers.has(npc_id):
		return out
	var v: Dictionary = _villagers[npc_id]
	var prof: String = String(v.get("profession", "unemployed"))
	if prof == "unemployed" or not _catalog.has(prof):
		return out
	var v_tier: int = int(v.get("tier", 1))
	var stocks: Dictionary = v.get("offer_stocks", {})
	var raw_offers: Array = _catalog[prof]
	for o in raw_offers:
		var od: Dictionary = (o as Dictionary).duplicate(true)
		var req_tier: int = int(od.get("tier", 1))
		var locked: bool = req_tier > v_tier
		if locked and not include_locked_tiers:
			continue
		var oid: String = String(od["id"])
		var max_st: int = int(od.get("max_stock", 6))
		od["remaining_stock"] = int(stocks.get(oid, max_st))
		od["locked"] = locked
		od["effective_gold_cost"] = get_effective_price(npc_id, od)
		out.append(od)
	return out


func can_afford_offer(npc_id: String, offer: Dictionary) -> Dictionary:
	var mode: String = String(offer.get("mode", "buy"))
	var eff_gold: int = get_effective_price(npc_id, offer)
	if mode == "buy" and eff_gold > 0 and _get_gold() < eff_gold:
		return {"ok": false, "reason": "Need %d Gold Pounds" % eff_gold}
	var req_mats: Dictionary = offer.get("input_materials", {})
	for mat_name in req_mats.keys():
		var need_qty: int = int(req_mats[mat_name])
		if _get_material(String(mat_name)) < need_qty:
			return {"ok": false, "reason": "Need %dx %s" % [need_qty, String(mat_name)]}
	return {"ok": true, "reason": ""}


func execute_trade(npc_id: String, offer_id: String) -> Dictionary:
	_ensure_catalog()
	if not _villagers.has(npc_id):
		return {"ok": false, "reason": "Unknown villager"}
	var v: Dictionary = _villagers[npc_id]
	var prof: String = String(v.get("profession", "unemployed"))
	if prof == "unemployed":
		return {"ok": false, "reason": "Villager has no profession"}
	var offers: Array = _catalog.get(prof, [])
	var target: Dictionary = {}
	for o in offers:
		var od: Dictionary = o as Dictionary
		if String(od.get("id", "")) == offer_id:
			target = od
			break
	if target.is_empty():
		return {"ok": false, "reason": "Offer not found"}

	var req_tier: int = int(target.get("tier", 1))
	var cur_tier: int = int(v.get("tier", 1))
	if req_tier > cur_tier:
		return {"ok": false, "reason": "Unlocks at Tier %d" % req_tier}

	var stocks: Dictionary = v.get("offer_stocks", {})
	var max_st: int = int(target.get("max_stock", 6))
	var cur_st: int = int(stocks.get(offer_id, max_st))
	if cur_st <= 0:
		return {"ok": false, "reason": "Out of stock — restocks daily at workstation"}

	var afford: Dictionary = can_afford_offer(npc_id, target)
	if not bool(afford.get("ok", false)):
		return afford

	# Deduct costs
	var mode: String = String(target.get("mode", "buy"))
	var eff_gold: int = get_effective_price(npc_id, target)
	if mode == "buy" and eff_gold > 0:
		_add_gold(-eff_gold)
	var req_mats: Dictionary = target.get("input_materials", {})
	for mat_name in req_mats.keys():
		_consume_material(String(mat_name), int(req_mats[mat_name]))

	# Grant outputs (with subtle +5% matching NPC perfume trade yield boost)
	var base_gold_reward: int = int(target.get("gold_reward", 0))
	var perfume_mult: float = get_perfume_trade_multiplier(npc_id)
	var perfume_aff: float = get_perfume_affinity_bonus(npc_id)
	var gold_reward: int = base_gold_reward
	var perfume_bonus_gold: int = 0
	if base_gold_reward > 0 and perfume_mult > 1.0:
		gold_reward = maxi(base_gold_reward + 1, int(round(float(base_gold_reward) * perfume_mult)))
		perfume_bonus_gold = gold_reward - base_gold_reward
	if gold_reward > 0:
		_add_gold(gold_reward)
	var out_mats: Dictionary = target.get("output_materials", {})
	for mat_name in out_mats.keys():
		_add_material(String(mat_name), int(out_mats[mat_name]))

	var fruit_id: String = String(target.get("fruit_id", ""))
	if not fruit_id.is_empty():
		if fruit_system != null and fruit_system.has_method("add_fruit_to_inventory"):
			fruit_system.call("add_fruit_to_inventory", fruit_id)
		emit_signal("fruit_purchased", fruit_id, npc_id)

	var blueprint_id: String = String(target.get("blueprint_id", ""))
	if not blueprint_id.is_empty():
		emit_signal("blueprint_purchased", blueprint_id, npc_id)

	var boat_upgrade: String = String(target.get("boat_upgrade", ""))
	if not boat_upgrade.is_empty():
		emit_signal("boat_upgrade_purchased", boat_upgrade, npc_id)

	# Decrement stock
	stocks[offer_id] = cur_st - 1
	v["offer_stocks"] = stocks

	# Lock profession & grant trade XP
	v["profession_locked"] = true
	var xp_gain: int = int(target.get("xp_gain", 4))
	var old_tier: int = cur_tier
	v["trade_xp"] = int(v.get("trade_xp", 0)) + xp_gain
	var t_info: Dictionary = get_tier_info(int(v["trade_xp"]))
	var new_tier: int = int(t_info["tier"])
	v["tier"] = new_tier

	# Gentle reputation recovery from honest trading
	if int(v.get("grudge", 0)) > 0:
		v["grudge"] = maxi(0, int(v["grudge"]) - 5)
	adjust_reputation(npc_id, TRADE_REPUTATION_GAIN, "Completed trade with %s" % String(v.get("name", npc_id)))

	# Award Profession XP to JobCraftingSystem (duck-typed safely) + emit signal
	var prof_xp_gain: int = maxi(5, int(xp_gain * 2))
	if job_crafting_system != null:
		if job_crafting_system.has_method("grant_profession_xp"):
			job_crafting_system.call("grant_profession_xp", prof, prof_xp_gain)
		elif job_crafting_system.has_method("add_profession_xp"):
			job_crafting_system.call("add_profession_xp", prof, prof_xp_gain)
		elif job_crafting_system.has_method("add_crafting_xp"):
			job_crafting_system.call("add_crafting_xp", prof_xp_gain, prof)
	emit_signal("profession_xp_awarded", prof, prof_xp_gain, npc_id)

	var leveled_up: bool = new_tier > old_tier
	if leveled_up:
		emit_signal("villager_tier_up", npc_id, new_tier, String(t_info["name"]))

	var foreshadowing := get_villager_greeting_with_foreshadowing(npc_id, 1)
	var res := {
		"ok": true,
		"npc_id": npc_id,
		"offer_id": offer_id,
		"title": String(target.get("title", offer_id)),
		"mode": mode,
		"gold_spent": eff_gold if mode == "buy" else 0,
		"gold_earned": gold_reward,
		"perfume_yield_multiplier": perfume_mult,
		"perfume_affinity_bonus": perfume_aff,
		"perfume_bonus_gold": perfume_bonus_gold,
		"remaining_stock": cur_st - 1,
		"xp_gained": xp_gain,
		"profession_xp_gained": prof_xp_gain,
		"trade_xp": int(v["trade_xp"]),
		"tier": new_tier,
		"tier_name": String(t_info["name"]),
		"leveled_up": leveled_up,
		"profession_locked": true,
		"foreshadowing": foreshadowing,
	}
	emit_signal("trade_completed", npc_id, offer_id, res)
	return res


func on_day_changed(new_day: int) -> int:
	if new_day != _current_day:
		_current_day = new_day
		_restocks_today = 0
	return restock_all_villagers(true)


func restock_all_villagers(force: bool = false) -> int:
	if not force and _restocks_today >= MAX_RESTOCKS_PER_DAY:
		return 0
	_ensure_catalog()
	var count: int = 0
	for vid in _villagers.keys():
		var v: Dictionary = _villagers[vid]
		var prof: String = String(v.get("profession", "unemployed"))
		if prof == "unemployed":
			continue
		# Villagers whose workstation was stolen cannot restock until it is replaced.
		if bool(v.get("needs_workstation", false)):
			continue
		_reset_offers_for_villager(String(vid))
		count += 1
	_restocks_today += 1
	emit_signal("villagers_restocked", count)
	return count


# ---------------------------------------------------------------------------
# Economy Helpers (Duck-Typed for Seamless Game & Unit-Test Compatibility)
# ---------------------------------------------------------------------------

func _get_gold() -> int:
	if progression != null and "gold_pounds" in progression:
		return int(progression.get("gold_pounds"))
	return _fallback_gold


func get_player_gold() -> int:
	return _get_gold()


func _add_gold(delta: int) -> void:
	if progression != null and "gold_pounds" in progression:
		progression.set("gold_pounds", maxi(0, int(progression.get("gold_pounds")) + delta))
	else:
		_fallback_gold = maxi(0, _fallback_gold + delta)


func _get_material(item_name: String) -> int:
	if combat_and_crafting != null and combat_and_crafting.has_method("get_material"):
		return int(combat_and_crafting.call("get_material", item_name))
	return int(_fallback_materials.get(item_name, 0))


func _add_material(item_name: String, qty: int) -> void:
	if qty <= 0:
		return
	if combat_and_crafting != null and combat_and_crafting.has_method("add_material"):
		combat_and_crafting.call("add_material", item_name, qty)
	else:
		_fallback_materials[item_name] = int(_fallback_materials.get(item_name, 0)) + qty


func _consume_material(item_name: String, qty: int) -> bool:
	if qty <= 0:
		return true
	if combat_and_crafting != null and combat_and_crafting.has_method("consume_material"):
		return bool(combat_and_crafting.call("consume_material", item_name, qty))
	var cur: int = int(_fallback_materials.get(item_name, 0))
	if cur < qty:
		return false
	_fallback_materials[item_name] = cur - qty
	return true


# ---------------------------------------------------------------------------
# Save / Load Serialization
# ---------------------------------------------------------------------------

func to_save_dict() -> Dictionary:
	var v_save: Dictionary = {}
	for vid in _villagers.keys():
		var v: Dictionary = _villagers[vid]
		v_save[String(vid)] = {
			"profession": String(v.get("profession", "unemployed")),
			"trade_xp": int(v.get("trade_xp", 0)),
			"tier": int(v.get("tier", 1)),
			"profession_locked": bool(v.get("profession_locked", false)),
			"needs_workstation": bool(v.get("needs_workstation", false)),
			"grudge": int(v.get("grudge", 0)),
			"offer_stocks": (v.get("offer_stocks", {}) as Dictionary).duplicate(true),
		}
	return {
		"village_reputation": village_reputation,
		"current_day": _current_day,
		"restocks_today": _restocks_today,
		"villagers": v_save,
	}


func from_save_dict(data: Dictionary) -> void:
	village_reputation = clampi(int(data.get("village_reputation", 0)), MIN_REPUTATION, MAX_REPUTATION)
	_current_day = int(data.get("current_day", 0))
	_restocks_today = int(data.get("restocks_today", 0))
	var v_save: Dictionary = data.get("villagers", {})
	for vid in v_save.keys():
		var s: Dictionary = v_save[vid]
		if _villagers.has(vid):
			var v: Dictionary = _villagers[vid]
			v["profession"] = String(s.get("profession", v["profession"]))
			v["trade_xp"] = int(s.get("trade_xp", 0))
			v["tier"] = int(s.get("tier", 1))
			v["profession_locked"] = bool(s.get("profession_locked", false))
			v["needs_workstation"] = bool(s.get("needs_workstation", false))
			v["grudge"] = int(s.get("grudge", 0))
			v["offer_stocks"] = (s.get("offer_stocks", {}) as Dictionary).duplicate(true)


# ---------------------------------------------------------------------------
# 6-Profession × 5-Tier Trade Offer Catalog
# ---------------------------------------------------------------------------

func get_profession_levelup_items(profession: String) -> Array:
	return PROFESSION_LEVELUP_ITEMS.get(profession, []) as Array


func _build_trade_catalog() -> void:
	_catalog = {
		"blacksmith": [
			{"id": "bs_sell_iron", "tier": 1, "mode": "sell", "title": "Sell Iron Ingots", "desc": "2× Iron Ingot → 24 Gold", "input_materials": {"Iron Ingot": 2}, "gold_reward": 24, "max_stock": 10, "xp_gain": 4},
			{"id": "bs_buy_raw_iron", "tier": 1, "mode": "buy", "title": "Raw Iron Ore & Coal Coke", "desc": "Blacksmith level-up stock", "gold_cost": 16, "output_materials": {"raw_iron_ore": 4, "coal_coke_fuel": 3, "Iron Ingot": 2}, "max_stock": 8, "xp_gain": 4},
			{"id": "bs_buy_smelted_ingot", "tier": 2, "mode": "buy", "title": "Smelted Ingot & Whetstone", "desc": "Profession mastery materials", "gold_cost": 36, "output_materials": {"smelted_iron_ingot": 3, "tempered_whetstone": 2}, "max_stock": 6, "xp_gain": 9},
			{"id": "bs_buy_pickaxe", "tier": 2, "mode": "buy", "title": "Artisan Miner's Pickaxe", "desc": "Sturdy harvesting tool", "gold_cost": 45, "output_materials": {"Miner's Pickaxe": 1, "forged_rivets": 4}, "max_stock": 4, "xp_gain": 10},
			{"id": "bs_buy_armor_plate", "tier": 3, "mode": "buy", "title": "Smith Tongs & Armor Plate", "desc": "Blacksmith tool + forging plate", "gold_cost": 75, "input_materials": {"Iron Ingot": 1}, "output_materials": {"smith_tongs": 1, "Armor Plate": 2}, "max_stock": 4, "xp_gain": 14},
			{"id": "bs_buy_forge_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Forge House", "desc": "Signature Blacksmith Job House", "gold_cost": 140, "output_materials": {"Blueprint: Forge House": 1}, "blueprint_id": "job_house_blacksmith", "max_stock": 2, "xp_gain": 22},
			{"id": "bs_buy_relic_blade", "tier": 5, "mode": "buy", "title": "Sun-Forged Relic Blade", "desc": "Masterwork weapon blank", "gold_cost": 260, "input_materials": {"Spirit Crystal": 1}, "output_materials": {"Sun-Forged Relic Blade": 1}, "max_stock": 1, "xp_gain": 35},
		],
		"mason": [
			{"id": "ms_sell_stone", "tier": 1, "mode": "sell", "title": "Sell Stone Blocks", "desc": "4× Stone Block → 22 Gold", "input_materials": {"Stone Block": 4}, "gold_reward": 22, "max_stock": 10, "xp_gain": 4},
			{"id": "ms_buy_stone", "tier": 1, "mode": "buy", "title": "Quarry Stone & Mortar Clay", "desc": "Mason level-up stock", "gold_cost": 14, "output_materials": {"quarry_stone": 4, "mortar_clay": 3, "Stone Block": 4}, "max_stock": 10, "xp_gain": 4},
			{"id": "ms_buy_bed", "tier": 2, "mode": "buy", "title": "Stylized Canopy Bed", "desc": "Placeable bed (sets respawn)", "gold_cost": 40, "output_materials": {"Canopy Bed": 1}, "max_stock": 4, "xp_gain": 10},
			{"id": "ms_buy_ashlar", "tier": 2, "mode": "buy", "title": "Masonry Chisel & Ashlar", "desc": "Profession tool + dressed stone", "gold_cost": 36, "output_materials": {"masonry_chisel": 1, "dressed_ashlar_block": 3}, "max_stock": 6, "xp_gain": 9},
			{"id": "ms_buy_marble_trim", "tier": 3, "mode": "buy", "title": "Polished Marble Trim Kit", "desc": "High-tier stonework finish", "gold_cost": 70, "output_materials": {"polished_marble_trim": 3, "keystone_slab": 1}, "max_stock": 3, "xp_gain": 15},
			{"id": "ms_buy_mason_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Stone Villa", "desc": "Signature Mason Job House", "gold_cost": 135, "output_materials": {"Blueprint: Stone Villa": 1}, "blueprint_id": "job_house_mason", "max_stock": 2, "xp_gain": 22},
			{"id": "ms_buy_keystone", "tier": 5, "mode": "buy", "title": "Obsidian Citadel Keystone", "desc": "Mythic fortification core", "gold_cost": 240, "input_materials": {"Stone Block": 4}, "output_materials": {"Obsidian Keystone": 1, "keystone_slab": 2}, "max_stock": 1, "xp_gain": 32},
		],
		"alchemist": [
			{"id": "al_sell_herb", "tier": 1, "mode": "sell", "title": "Sell Moonlight Herbs", "desc": "2× Moonlight Herb → 26 Gold", "input_materials": {"Moonlight Herb": 2}, "gold_reward": 26, "max_stock": 10, "xp_gain": 4},
			{"id": "al_buy_herbs", "tier": 1, "mode": "buy", "title": "Wild Herbs & Crystal Dust", "desc": "Alchemist level-up stock", "gold_cost": 16, "output_materials": {"wild_herbs": 4, "crystal_dust": 3, "Healing Tonic": 1}, "max_stock": 8, "xp_gain": 4},
			{"id": "al_buy_phial", "tier": 2, "mode": "buy", "title": "Distilled Phials & Catalyst", "desc": "Profession mastery reagents", "gold_cost": 38, "output_materials": {"distilled_phial": 3, "alchemical_catalyst": 2}, "max_stock": 6, "xp_gain": 10},
			{"id": "al_buy_crystal", "tier": 2, "mode": "buy", "title": "Refined Spirit Crystal", "desc": "Alchemical reagent ×2", "gold_cost": 42, "output_materials": {"Spirit Crystal": 2, "essence_tincture": 1}, "max_stock": 6, "xp_gain": 9},
			{"id": "al_buy_shard", "tier": 3, "mode": "buy", "title": "Philosopher Salt & Shard", "desc": "Boosts crafting quality tier", "gold_cost": 80, "input_materials": {"Moonlight Herb": 1}, "output_materials": {"philosopher_salt": 2, "Runic Resonance Shard": 1}, "max_stock": 4, "xp_gain": 15},
			{"id": "al_buy_alch_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Apothecary Cottage", "desc": "Signature Alchemist Job House", "gold_cost": 145, "output_materials": {"Blueprint: Apothecary Cottage": 1}, "blueprint_id": "job_house_alchemist", "max_stock": 2, "xp_gain": 22},
			{"id": "al_buy_mystic_fruit", "tier": 5, "mode": "buy", "title": "Rare Mystic Fruit: Ember", "desc": "Grants elemental fruit power", "gold_cost": 320, "input_materials": {"Spirit Crystal": 2}, "fruit_id": "ember_fruit", "output_materials": {"Mystic Fruit (Ember)": 1}, "max_stock": 1, "xp_gain": 40},
		],
		"shipwright": [
			{"id": "sw_sell_wood", "tier": 1, "mode": "sell", "title": "Sell Hardwood Planks", "desc": "3× Hardwood → 22 Gold", "input_materials": {"Hardwood": 3}, "gold_reward": 22, "max_stock": 10, "xp_gain": 4},
			{"id": "sw_buy_wood", "tier": 1, "mode": "buy", "title": "Seasoned Timber & Tar Pitch", "desc": "Shipwright level-up stock", "gold_cost": 15, "output_materials": {"seasoned_timber": 4, "tar_pitch": 3, "Hardwood": 2}, "max_stock": 10, "xp_gain": 4},
			{"id": "sw_buy_hull_up", "tier": 2, "mode": "buy", "title": "Boat Upgrade: Reinforced Hull", "desc": "+25% ship durability", "gold_cost": 65, "boat_upgrade": "hull", "output_materials": {"Boat Hull Upgrade": 1, "oak_ship_ribs": 2}, "max_stock": 2, "xp_gain": 12},
			{"id": "sw_buy_canvas", "tier": 2, "mode": "buy", "title": "Canvas Bolt & Rigging Rope", "desc": "Sail & rigging mastery pack", "gold_cost": 34, "output_materials": {"canvas_bolt": 2, "rigging_rope": 3, "brass_compass": 1}, "max_stock": 6, "xp_gain": 9},
			{"id": "sw_buy_sail_up", "tier": 3, "mode": "buy", "title": "Boat Upgrade: Gale Sail Rig", "desc": "+20% ocean sailing speed", "gold_cost": 95, "input_materials": {"Hardwood": 2}, "boat_upgrade": "sail", "output_materials": {"Gale Sail Rig": 1}, "max_stock": 2, "xp_gain": 16},
			{"id": "sw_buy_sw_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Harbor Boathouse", "desc": "Signature Shipwright Job House", "gold_cost": 150, "output_materials": {"Blueprint: Harbor Boathouse": 1}, "blueprint_id": "job_house_shipwright", "max_stock": 2, "xp_gain": 22},
			{"id": "sw_buy_burst_up", "tier": 5, "mode": "buy", "title": "Boat Upgrade: Wind Burst Core", "desc": "Faster surge cooldown at sea", "gold_cost": 220, "input_materials": {"Spirit Crystal": 1}, "boat_upgrade": "burst", "output_materials": {"Wind Burst Core": 1}, "max_stock": 1, "xp_gain": 32},
		],
		"tailor": [
			{"id": "tl_sell_wood", "tier": 1, "mode": "sell", "title": "Sell Hardwood Spools", "desc": "2× Hardwood → 18 Gold", "input_materials": {"Hardwood": 2}, "gold_reward": 18, "max_stock": 10, "xp_gain": 4},
			{"id": "tl_buy_linen", "tier": 1, "mode": "buy", "title": "Flax Fiber & Woven Cloth", "desc": "Tailor level-up stock", "gold_cost": 14, "output_materials": {"flax_fiber": 4, "woven_cloth": 3}, "max_stock": 10, "xp_gain": 4},
			{"id": "tl_buy_cloak", "tier": 2, "mode": "buy", "title": "Silk Thread & Bone Needle", "desc": "Profession mastery kit", "gold_cost": 42, "output_materials": {"dyed_silk_thread": 3, "bone_needle": 1, "leather_trim": 2}, "max_stock": 4, "xp_gain": 10},
			{"id": "tl_buy_royal_bed", "tier": 3, "mode": "buy", "title": "Royal Silk Canopy Bed", "desc": "Luxurious placeable bed", "gold_cost": 85, "input_materials": {"Hardwood": 1}, "output_materials": {"Canopy Bed": 1, "fine_mantle_bolt": 1}, "max_stock": 2, "xp_gain": 15},
			{"id": "tl_buy_tl_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Weaver's Atelier", "desc": "Signature Tailor Job House", "gold_cost": 140, "output_materials": {"Blueprint: Weaver's Atelier": 1}, "blueprint_id": "job_house_tailor", "max_stock": 2, "xp_gain": 22},
			{"id": "tl_buy_astral_mantle", "tier": 5, "mode": "buy", "title": "Astral Ward Mantle", "desc": "Mythic enchanted garment", "gold_cost": 250, "input_materials": {"Astral Essence": 1}, "output_materials": {"Astral Ward Mantle": 1}, "max_stock": 1, "xp_gain": 34},
		],
		"arcanist": [
			{"id": "ar_sell_crystal", "tier": 1, "mode": "sell", "title": "Sell Spirit Crystals", "desc": "1× Spirit Crystal → 28 Gold", "input_materials": {"Spirit Crystal": 1}, "gold_reward": 28, "max_stock": 8, "xp_gain": 5},
			{"id": "ar_buy_scroll", "tier": 1, "mode": "buy", "title": "Crystal Shard & Runic Ink", "desc": "Arcanist level-up stock", "gold_cost": 20, "output_materials": {"spirit_crystal_shard": 3, "runic_ink": 2, "parchment_scroll": 2}, "max_stock": 8, "xp_gain": 4},
			{"id": "ar_buy_shard", "tier": 2, "mode": "buy", "title": "Resonance Prism & Wax", "desc": "Catalyst for Masterwork gear", "gold_cost": 48, "output_materials": {"resonance_prism": 1, "astral_wax": 2, "Runic Resonance Shard": 1}, "max_stock": 5, "xp_gain": 11},
			{"id": "ar_buy_essence", "tier": 3, "mode": "buy", "title": "Leystone Focus & Essence", "desc": "Rare arcane mastery catalyst", "gold_cost": 90, "input_materials": {"Spirit Crystal": 1}, "output_materials": {"leystone_focus": 1, "Astral Essence": 1}, "max_stock": 3, "xp_gain": 16},
			{"id": "ar_buy_ar_bp", "tier": 4, "mode": "buy", "title": "Blueprint: Arcanist Sanctum", "desc": "Signature Arcanist Job House", "gold_cost": 160, "output_materials": {"Blueprint: Arcanist Sanctum": 1}, "blueprint_id": "job_house_arcanist", "max_stock": 2, "xp_gain": 24},
			{"id": "ar_buy_mystic_fruit", "tier": 5, "mode": "buy", "title": "Rare Mystic Fruit: Tide", "desc": "Grants mythic ocean fruit power", "gold_cost": 350, "input_materials": {"Astral Essence": 1}, "fruit_id": "tide_fruit", "output_materials": {"Mystic Fruit (Tide)": 1}, "max_stock": 1, "xp_gain": 42},
		],
	}
