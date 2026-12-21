class_name CreatureStorageSystem
extends Node

## Dino Storage v2 ("Taros Soul Orb") & Breeding / Terminal Management System.
## Features:
## - Instant Pokeball-style capture & release of tamed creatures with ZERO cryo-sickness penalty.
## - Preserves species, level, HP/max_HP, ATK/DEF/SPD/HP stat points, custom name, traits, & taming method.
## - Creature Terminal storage with passive XP trickle while stored and quick recall.
## - Breeding & Egg incubation with inherited stat points and mutation/trait rolls.

signal orb_captured(orb_id: String, record: Dictionary)
signal orb_released(orb_id: String, record: Dictionary)
signal egg_laid(egg_id: String, egg: Dictionary)
signal egg_hatched(egg_id: String, new_orb_id: String, record: Dictionary)
signal creature_leveled_up(orb_id: String, new_level: int)

const MAX_CARRIED_ORBS: int = 12
const MAX_TERMINAL_SLOTS: int = 64
const TERMINAL_XP_PER_SECOND: float = 0.65
const XP_PER_LEVEL_BASE: float = 100.0
const DEFAULT_INCUBATION_SEC: float = 180.0
const CRYO_SICKNESS_DURATION: float = 0.0 # Explicitly zero cryo-sickness penalty

const TRAIT_POOL: Array[String] = [
	"Ironclad",
	"Swiftfoot",
	"Ferocious",
	"Resilient",
	"Arcane-Touched",
	"Stormborne",
	"Sun-Blessed",
	"Tide-Walker",
]

var soul_orbs: Dictionary = {} # orb_id -> Dictionary (carried or in terminal)
var eggs: Dictionary = {} # egg_id -> Dictionary
var _next_orb_seq: int = 1
var _next_egg_seq: int = 1


func _process(delta: float) -> void:
	if delta > 0.0:
		tick_terminal(delta)
		tick_eggs(delta)


func capture_tamed_creature(enemy: Node, custom_name: String = "") -> Dictionary:
	if enemy == null or not is_instance_valid(enemy):
		return {"ok": false, "reason": "invalid_creature"}
	var is_tamed := bool(enemy.get("tamed")) if "tamed" in enemy else false
	if not is_tamed:
		return {"ok": false, "reason": "not_tamed"}
	if get_carried_orbs().size() >= MAX_CARRIED_ORBS:
		return {"ok": false, "reason": "carried_orbs_full"}

	var orb_id := "orb_%04d" % _next_orb_seq
	_next_orb_seq += 1
	var sp := String(enemy.get("species_name")) if "species_name" in enemy else "Thorn_Raptor"
	var lvl := int(enemy.get("wild_level")) if "wild_level" in enemy else 1
	var hp_val := float(enemy.get("hp")) if "hp" in enemy else 100.0
	var max_hp_val := float(enemy.get("max_hp")) if "max_hp" in enemy else 100.0
	var dmg_val := float(enemy.get("attack_damage")) if "attack_damage" in enemy else 10.0
	var spd_val := float(enemy.get("move_speed")) if "move_speed" in enemy else 5.0
	var cls_val := String(enemy.get("creature_class")) if "creature_class" in enemy else "Beast"
	var tier_val := String(enemy.get("tier")) if "tier" in enemy else "Small"
	var temp_val := String(enemy.get("temperament")) if "temperament" in enemy else "Neutral"
	var method_val := String(enemy.call("get_taming_method")) if enemy.has_method("get_taming_method") else "torpor_knockout"

	var stats: Dictionary = _derive_stat_points(enemy, lvl, max_hp_val, dmg_val, spd_val)
	var traits: Array = []
	if "traits" in enemy and enemy.get("traits") is Array:
		traits = (enemy.get("traits") as Array).duplicate()
	if traits.is_empty():
		traits.append(TRAIT_POOL[absi(sp.hash() + lvl) % TRAIT_POOL.size()])

	var record := {
		"orb_id": orb_id,
		"species_name": sp,
		"custom_name": custom_name.strip_edges() if not custom_name.strip_edges().is_empty() else sp.replace("_", " "),
		"creature_class": cls_val,
		"tier": tier_val,
		"temperament": temp_val,
		"taming_method": method_val,
		"level": maxi(1, lvl),
		"xp": 0.0,
		"hp": maxf(1.0, hp_val),
		"max_hp": maxf(1.0, max_hp_val),
		"stat_points": stats,
		"traits": traits,
		"is_shiny": bool(enemy.get("is_shiny")) if "is_shiny" in enemy else false,
		"shiny_variant": String(enemy.get("shiny_variant")) if "shiny_variant" in enemy else "",
		"location": "carried",
		"cryo_sickness": CRYO_SICKNESS_DURATION,
		"release_ready": true,
	}
	soul_orbs[orb_id] = record
	orb_captured.emit(orb_id, record.duplicate(true))
	return {"ok": true, "orb_id": orb_id, "record": record.duplicate(true), "cryo_sickness": CRYO_SICKNESS_DURATION}


func release_tamed_creature(orb_id: String, world_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	if not soul_orbs.has(orb_id):
		return {"ok": false, "reason": "orb_not_found"}
	var record: Dictionary = soul_orbs[orb_id] as Dictionary
	soul_orbs.erase(orb_id)
	record["cryo_sickness"] = 0.0
	record["release_ready"] = true
	record["spawn_position"] = world_pos
	orb_released.emit(orb_id, record.duplicate(true))
	return {"ok": true, "orb_id": orb_id, "record": record, "cryo_sickness": 0.0}


func get_orb(orb_id: String) -> Dictionary:
	if not soul_orbs.has(orb_id):
		return {}
	return (soul_orbs[orb_id] as Dictionary).duplicate(true)


func get_carried_orbs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in soul_orbs.keys():
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if String(rec.get("location", "carried")) == "carried":
			out.append(rec.duplicate(true))
	return out


func get_terminal_orbs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in soul_orbs.keys():
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if String(rec.get("location", "carried")) == "terminal":
			out.append(rec.duplicate(true))
	return out


func store_in_terminal(orb_id: String) -> bool:
	if not soul_orbs.has(orb_id):
		return false
	if get_terminal_orbs().size() >= MAX_TERMINAL_SLOTS:
		return false
	var rec: Dictionary = soul_orbs[orb_id] as Dictionary
	rec["location"] = "terminal"
	return true


func recall_from_terminal(orb_id: String) -> bool:
	if not soul_orbs.has(orb_id):
		return false
	var rec: Dictionary = soul_orbs[orb_id] as Dictionary
	if String(rec.get("location", "")) != "terminal":
		return false
	if get_carried_orbs().size() >= MAX_CARRIED_ORBS:
		return false
	rec["location"] = "carried"
	return true


func bulk_store_all_carried() -> int:
	var moved := 0
	var term_count := get_terminal_orbs().size()
	for k in soul_orbs.keys():
		if term_count >= MAX_TERMINAL_SLOTS:
			break
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if String(rec.get("location", "carried")) == "carried":
			rec["location"] = "terminal"
			moved += 1
			term_count += 1
	return moved


func bulk_recall_all(max_count: int = MAX_CARRIED_ORBS) -> int:
	var moved := 0
	var carried_count := get_carried_orbs().size()
	var cap := mini(max_count, MAX_CARRIED_ORBS)
	for k in soul_orbs.keys():
		if carried_count >= cap:
			break
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if String(rec.get("location", "")) == "terminal":
			rec["location"] = "carried"
			moved += 1
			carried_count += 1
	return moved


func list_terminal_sorted(sort_by: String = "level_desc") -> Array[Dictionary]:
	var items: Array[Dictionary] = get_terminal_orbs()
	match sort_by:
		"level_asc":
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("level", 1)) < int(b.get("level", 1)))
		"species":
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("species_name", "")) < String(b.get("species_name", "")))
		"name":
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.get("custom_name", "")) < String(b.get("custom_name", "")))
		"shiny_first":
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var sa := 1 if bool(a.get("is_shiny", false)) else 0
				var sb := 1 if bool(b.get("is_shiny", false)) else 0
				if sa != sb:
					return sa > sb
				return int(a.get("level", 1)) > int(b.get("level", 1))
			)
		_:
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("level", 1)) > int(b.get("level", 1)))
	return items


func tick_hatchery(delta: float, speed_mult: float = 2.0) -> Array[String]:
	if delta <= 0.0:
		return []
	tick_eggs(delta * maxf(1.0, speed_mult))
	var ready_ids: Array[String] = []
	for k in eggs.keys():
		if bool((eggs[k] as Dictionary).get("ready", false)):
			ready_ids.append(String(k))
	return ready_ids


func tick_nanny_imprint(delta: float, imprint_per_sec: float = 1.5) -> int:
	if delta <= 0.0:
		return 0
	var boosted := 0
	for k in soul_orbs.keys():
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if not bool(rec.get("is_juvenile", false)):
			continue
		var cur := float(rec.get("imprint_pct", 0.0))
		if cur < 100.0:
			rec["imprint_pct"] = minf(100.0, cur + imprint_per_sec * delta)
			rec["hunger_pct"] = 100.0
			boosted += 1
	return boosted


func tick_terminal(delta: float) -> void:
	if delta <= 0.0:
		return
	var xp_gain := TERMINAL_XP_PER_SECOND * delta
	for k in soul_orbs.keys():
		var rec: Dictionary = soul_orbs[k] as Dictionary
		if String(rec.get("location", "")) != "terminal":
			continue
		var xp := float(rec.get("xp", 0.0)) + xp_gain
		var lvl := int(rec.get("level", 1))
		var req := XP_PER_LEVEL_BASE * (1.0 + float(lvl - 1) * 0.25)
		while xp >= req and lvl < 200:
			xp -= req
			lvl += 1
			rec["level"] = lvl
			var sp: Dictionary = rec.get("stat_points", {}) as Dictionary
			sp["hp"] = int(sp.get("hp", 1)) + 1
			sp["atk"] = int(sp.get("atk", 1)) + (1 if lvl % 2 == 0 else 0)
			rec["stat_points"] = sp
			rec["max_hp"] = float(rec.get("max_hp", 100.0)) + 12.0
			rec["hp"] = float(rec.get("max_hp", 100.0))
			creature_leveled_up.emit(String(k), lvl)
			req = XP_PER_LEVEL_BASE * (1.0 + float(lvl - 1) * 0.25)
		rec["xp"] = xp


func pair_for_breeding(orb_a_id: String, orb_b_id: String, incubation_sec: float = DEFAULT_INCUBATION_SEC) -> Dictionary:
	if orb_a_id == orb_b_id:
		return {"ok": false, "reason": "same_parent"}
	if not soul_orbs.has(orb_a_id) or not soul_orbs.has(orb_b_id):
		return {"ok": false, "reason": "parent_not_found"}
	var pa: Dictionary = soul_orbs[orb_a_id] as Dictionary
	var pb: Dictionary = soul_orbs[orb_b_id] as Dictionary
	if String(pa.get("species_name", "")) != String(pb.get("species_name", "")):
		return {"ok": false, "reason": "species_mismatch"}

	var egg_id := "egg_%04d" % _next_egg_seq
	_next_egg_seq += 1
	var sp_a: Dictionary = pa.get("stat_points", {}) as Dictionary
	var sp_b: Dictionary = pb.get("stat_points", {}) as Dictionary
	var inherited := {
		"hp": maxi(int(sp_a.get("hp", 1)), int(sp_b.get("hp", 1))),
		"atk": maxi(int(sp_a.get("atk", 1)), int(sp_b.get("atk", 1))),
		"def": maxi(int(sp_a.get("def", 1)), int(sp_b.get("def", 1))),
		"spd": maxi(int(sp_a.get("spd", 1)), int(sp_b.get("spd", 1))),
	}
	var mutation := (randf() < 0.20)
	if mutation:
		var m_keys := ["hp", "atk", "def", "spd"]
		var m_key: String = m_keys[randi() % m_keys.size()]
		inherited[m_key] = int(inherited[m_key]) + 2

	var traits: Array = []
	for t in (pa.get("traits", []) as Array):
		if not traits.has(t):
			traits.append(t)
	if mutation:
		var bonus_trait := TRAIT_POOL[randi() % TRAIT_POOL.size()]
		if not traits.has(bonus_trait):
			traits.append(bonus_trait)

	var dur := maxf(1.0, incubation_sec)
	var egg := {
		"egg_id": egg_id,
		"species_name": String(pa.get("species_name", "")),
		"creature_class": String(pa.get("creature_class", "Beast")),
		"tier": String(pa.get("tier", "Small")),
		"taming_method": String(pa.get("taming_method", "torpor_knockout")),
		"parent_a": orb_a_id,
		"parent_b": orb_b_id,
		"level": maxi(1, int(round((float(pa.get("level", 1)) + float(pb.get("level", 1))) * 0.5))),
		"inherited_stats": inherited,
		"traits": traits,
		"mutation": mutation,
		"incubation_duration": dur,
		"incubation_remaining": dur,
		"ready": false,
	}
	eggs[egg_id] = egg
	egg_laid.emit(egg_id, egg.duplicate(true))
	return {"ok": true, "egg_id": egg_id, "egg": egg.duplicate(true)}


func tick_eggs(delta: float) -> void:
	if delta <= 0.0:
		return
	for k in eggs.keys():
		var egg: Dictionary = eggs[k] as Dictionary
		if bool(egg.get("ready", false)):
			continue
		var rem := maxf(0.0, float(egg.get("incubation_remaining", 0.0)) - delta)
		egg["incubation_remaining"] = rem
		if rem <= 0.001:
			egg["ready"] = true


func hatch_egg(egg_id: String, custom_name: String = "") -> Dictionary:
	if not eggs.has(egg_id):
		return {"ok": false, "reason": "egg_not_found"}
	var egg: Dictionary = eggs[egg_id] as Dictionary
	if not bool(egg.get("ready", false)):
		return {"ok": false, "reason": "still_incubating", "remaining": float(egg.get("incubation_remaining", 0.0))}
	var orb_id := "orb_%04d" % _next_orb_seq
	_next_orb_seq += 1
	var sp := String(egg.get("species_name", "Thorn_Raptor"))
	var istats: Dictionary = (egg.get("inherited_stats", {}) as Dictionary).duplicate()
	var max_hp_val := 90.0 + float(istats.get("hp", 1)) * 18.0
	var record := {
		"orb_id": orb_id,
		"species_name": sp,
		"custom_name": custom_name.strip_edges() if not custom_name.strip_edges().is_empty() else "%s Hatchling" % sp.replace("_", " "),
		"creature_class": String(egg.get("creature_class", "Beast")),
		"tier": String(egg.get("tier", "Small")),
		"temperament": "Neutral",
		"taming_method": String(egg.get("taming_method", "torpor_knockout")),
		"level": maxi(1, int(egg.get("level", 1))),
		"xp": 0.0,
		"hp": max_hp_val,
		"max_hp": max_hp_val,
		"stat_points": istats,
		"traits": (egg.get("traits", []) as Array).duplicate(),
		"mutation": bool(egg.get("mutation", false)),
		"location": "carried" if get_carried_orbs().size() < MAX_CARRIED_ORBS else "terminal",
		"cryo_sickness": CRYO_SICKNESS_DURATION,
		"release_ready": true,
	}
	eggs.erase(egg_id)
	soul_orbs[orb_id] = record
	egg_hatched.emit(egg_id, orb_id, record.duplicate(true))
	return {"ok": true, "orb_id": orb_id, "record": record.duplicate(true)}


func get_egg_spyglass_info(egg_id: String) -> Dictionary:
	if not eggs.has(egg_id):
		return {}
	var egg: Dictionary = eggs[egg_id] as Dictionary
	var dur := maxf(1.0, float(egg.get("incubation_duration", DEFAULT_INCUBATION_SEC)))
	var rem := maxf(0.0, float(egg.get("incubation_remaining", 0.0)))
	return {
		"kind": "egg",
		"egg_id": egg_id,
		"species_name": String(egg.get("species_name", "")),
		"incubation_pct": clampf((1.0 - rem / dur) * 100.0, 0.0, 100.0),
		"incubation_remaining": rem,
		"ready": bool(egg.get("ready", false)),
		"inherited_stats": (egg.get("inherited_stats", {}) as Dictionary).duplicate(),
		"traits": (egg.get("traits", []) as Array).duplicate(),
		"mutation": bool(egg.get("mutation", false)),
	}


func get_orb_spyglass_info(orb_id: String) -> Dictionary:
	if not soul_orbs.has(orb_id):
		return {}
	var rec: Dictionary = soul_orbs[orb_id] as Dictionary
	return {
		"kind": "soul_orb",
		"orb_id": orb_id,
		"name": String(rec.get("custom_name", rec.get("species_name", ""))),
		"species_name": String(rec.get("species_name", "")),
		"level": int(rec.get("level", 1)),
		"hp": float(rec.get("hp", 0.0)),
		"max_hp": float(rec.get("max_hp", 1.0)),
		"stat_points": (rec.get("stat_points", {}) as Dictionary).duplicate(),
		"traits": (rec.get("traits", []) as Array).duplicate(),
		"location": String(rec.get("location", "carried")),
		"cryo_sickness": 0.0,
	}


func _derive_stat_points(enemy: Node, lvl: int, max_hp_val: float, dmg_val: float, spd_val: float) -> Dictionary:
	if "stat_points" in enemy and enemy.get("stat_points") is Dictionary:
		var raw: Dictionary = enemy.get("stat_points") as Dictionary
		if raw.has("atk") and raw.has("def") and raw.has("spd"):
			return raw.duplicate()
	return {
		"hp": maxi(1, int(round(max_hp_val / 28.0))),
		"atk": maxi(1, int(round(dmg_val * 0.75 + float(lvl) * 0.2))),
		"def": maxi(1, int(round(float(lvl) * 0.35 + (4.0 if "shield" in enemy and float(enemy.get("shield")) > 0.0 else 1.0)))),
		"spd": maxi(1, int(round(spd_val * 1.4))),
	}


func to_save_dict() -> Dictionary:
	return {
		"soul_orbs": soul_orbs.duplicate(true),
		"eggs": eggs.duplicate(true),
		"next_orb_seq": _next_orb_seq,
		"next_egg_seq": _next_egg_seq,
	}


func from_save_dict(data: Dictionary) -> void:
	soul_orbs = (data.get("soul_orbs", {}) as Dictionary).duplicate(true)
	eggs = (data.get("eggs", {}) as Dictionary).duplicate(true)
	_next_orb_seq = maxi(1, int(data.get("next_orb_seq", 1)))
	_next_egg_seq = maxi(1, int(data.get("next_egg_seq", 1)))
