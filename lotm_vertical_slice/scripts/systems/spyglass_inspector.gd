class_name SpyglassInspector
extends Node

## Awesome SpyGlass!-inspired "Arcane Spyglass" live inspector system.
## Toggleable with a conflict-free hotkey ([F4] or [.] — intentionally avoiding
## [V] which triggers racial abilities and [T] which toggles the torch in player_controller.gd).
## Raycasts under the crosshair and extracts structured live stats for Creatures (EnemyEntity),
## Eggs, Taros Soul Orbs, Boats (BoatController), Workstations / Shelters, and Ore Veins.

signal toggled(active: bool)
signal target_inspected(info: Dictionary)
signal target_cleared()

const DEFAULT_TOGGLE_KEY: int = KEY_F4
const ALT_TOGGLE_KEY: int = KEY_PERIOD

const ZOOM_FOV_DELTA: float = -18.0
const MIN_ZOOM_FOV: float = 42.0
const DEFAULT_BASE_FOV: float = 75.0
const MAX_INSPECT_DISTANCE: float = 120.0

const TAMING_METHOD_LABELS: Dictionary = {
	"passive_offering": "Passive Offering",
	"torpor_knockout": "Torpor Knockout",
	"duel_shield_break": "Duel Shield-Break",
	"sky_bait_lure": "Sky-Bait Lure",
}

const TAMING_METHOD_HINTS: Dictionary = {
	"passive_offering": "Approach gently and offer favored food while calm.",
	"torpor_knockout": "Raise torpor to 100% with tranquilizing strikes to tame.",
	"duel_shield_break": "Break guard shield in honorable duel to earn allegiance.",
	"sky_bait_lure": "Deploy elevated sky-bait lure to draw down & bind.",
}

const FALLBACK_SHARED_DROPS_BY_CLASS: Dictionary = {
	"Beast": ["Monster Hide", "Raw Prime Meat"],
	"Dragon": ["Dragon Scale", "Ember Gland"],
	"Insect": ["Chitin Plate", "Venom Sac"],
	"Aquatic": ["Sea Pearl", "Abyssal Fin"],
	"Spirit": ["Spirit Essence", "Astral Dust"],
	"Construct": ["Brass Gear", "Steam Core"],
	"Oni / Yokai": ["Oni Horn", "Cursed Talisman"],
	"Reptile": ["Sun-Baked Scale", "Fang Shard"],
}

const FALLBACK_WEAKNESS_BY_CLASS: Dictionary = {
	"Beast": "Fire / Bleed",
	"Dragon": "Frost / Piercing",
	"Insect": "Fire / Gale",
	"Aquatic": "Storm / Lightning",
	"Spirit": "Arcane / Sunfire",
	"Construct": "Lightning / Impact",
	"Oni / Yokai": "Radiant / Silver",
	"Reptile": "Frost / Impact",
}

const FALLBACK_TAMING_BY_SPECIES: Dictionary = {
	"Mossback_Strider": "passive_offering",
	"Glimmer_Stag": "passive_offering",
	"Dune_Carapace": "passive_offering",
	"Glacial_Mammoth": "passive_offering",
	"Tide_Snapper": "passive_offering",
	"Clockwork_Stalker": "duel_shield_break",
	"Steam_Sentinel": "duel_shield_break",
	"Oni_Hanpon": "duel_shield_break",
	"Oni_Tennen_Suit": "duel_shield_break",
	"Magma_Golem": "duel_shield_break",
	"Obsidian_Oni": "duel_shield_break",
	"Alpha_Taros_Rex": "duel_shield_break",
	"Abyssal_Kraken": "duel_shield_break",
	"Forest_Wyrm": "sky_bait_lure",
	"Sandstorm_Scarab": "sky_bait_lure",
	"Rime_Drake": "sky_bait_lure",
	"Cryo_Wraith": "sky_bait_lure",
	"Permafrost_Beetle": "sky_bait_lure",
	"Alley_Gargoyle": "sky_bait_lure",
	"Ash_Wyvern": "sky_bait_lure",
	"Cinder_Moth": "sky_bait_lure",
}

var is_active: bool = false
var current_target: Node = null
var current_info: Dictionary = {}
var inspect_distance: float = MAX_INSPECT_DISTANCE
var creature_storage: Node = null
var job_crafting: Node = null

var _base_fov: float = DEFAULT_BASE_FOV
var _camera_ref: Camera3D = null
var _fov_applied: bool = false


static func is_spyglass_key(keycode: int) -> bool:
	return keycode == DEFAULT_TOGGLE_KEY or keycode == ALT_TOGGLE_KEY


static func get_hotkey_label() -> String:
	return "F4 / ."


static func format_taming_method(method_id: String) -> String:
	var key := method_id.strip_edges().to_lower()
	if TAMING_METHOD_LABELS.has(key):
		return String(TAMING_METHOD_LABELS[key])
	return "Torpor Knockout"


static func get_taming_hint(method_id: String) -> String:
	var key := method_id.strip_edges().to_lower()
	if TAMING_METHOD_HINTS.has(key):
		return String(TAMING_METHOD_HINTS[key])
	return String(TAMING_METHOD_HINTS["torpor_knockout"])


static func compute_target_fov(base_fov: float, active: bool) -> float:
	if not active:
		return base_fov
	return clampf(base_fov + ZOOM_FOV_DELTA, MIN_ZOOM_FOV, base_fov)


func toggle(camera: Camera3D = null) -> bool:
	return set_active(not is_active, camera)


func set_active(active: bool, camera: Camera3D = null) -> bool:
	var changed := (is_active != active)
	is_active = active
	var cam := camera if camera != null else _camera_ref
	if cam != null and is_instance_valid(cam):
		apply_camera_zoom(cam, is_active)
	if not is_active:
		clear_target()
	if changed:
		toggled.emit(is_active)
	return is_active


func apply_camera_zoom(camera: Camera3D, active: bool) -> float:
	if camera == null or not is_instance_valid(camera):
		return _base_fov
	_camera_ref = camera
	if active:
		if not _fov_applied:
			_base_fov = camera.fov
			_fov_applied = true
		camera.fov = compute_target_fov(_base_fov, true)
	else:
		if _fov_applied:
			camera.fov = _base_fov
			_fov_applied = false
	return camera.fov


func clear_target() -> void:
	if current_target == null and current_info.is_empty():
		return
	current_target = null
	current_info = {}
	target_cleared.emit()


func inspect_from_camera(camera: Camera3D, exclude_rids: Array = []) -> Dictionary:
	if camera == null or not is_instance_valid(camera) or not camera.is_inside_tree():
		clear_target()
		return {}
	_camera_ref = camera
	var world_3d := camera.get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		clear_target()
		return {}
	var vp := camera.get_viewport()
	var screen_center := Vector2.ZERO
	if vp != null:
		screen_center = vp.get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(screen_center)
	var dir := camera.project_ray_normal(screen_center)
	var target_pos := origin + dir * inspect_distance

	var query := PhysicsRayQueryParameters3D.create(origin, target_pos)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	if not exclude_rids.is_empty():
		var typed_rids: Array[RID] = []
		for r in exclude_rids:
			if r is RID:
				typed_rids.append(r as RID)
		query.exclude = typed_rids

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.has("collider"):
		clear_target()
		return {}

	var collider: Object = hit["collider"]
	var node := collider as Node
	if node == null:
		clear_target()
		return {}
	var resolved := _resolve_inspectable_node(node)
	if resolved == null:
		clear_target()
		return {}
	return inspect_node(resolved)


func inspect_node(target: Node) -> Dictionary:
	if target == null or not is_instance_valid(target):
		clear_target()
		return {}
	var info := _extract_info(target)
	if info.is_empty():
		clear_target()
		return {}
	current_target = target
	current_info = info
	target_inspected.emit(info.duplicate(true))
	return info


func inspect_dict(data: Dictionary) -> Dictionary:
	if data.is_empty():
		clear_target()
		return {}
	var info := _normalize_dict_info(data)
	if info.is_empty():
		clear_target()
		return {}
	current_target = null
	current_info = info
	target_inspected.emit(info.duplicate(true))
	return info


func _resolve_inspectable_node(node: Node) -> Node:
	var cur := node
	var depth := 0
	while cur != null and depth < 5:
		if _is_inspectable_candidate(cur):
			return cur
		cur = cur.get_parent()
		depth += 1
	return node if not node.name.begins_with("TerrainChunk") else null


func _is_inspectable_candidate(node: Node) -> bool:
	if node.has_method("get_spyglass_stats") or node.has_method("get_egg_spyglass_info") or node.has_method("get_orb_spyglass_info"):
		return true
	if node.has_meta("spyglass_info") or node.has_meta("egg_id") or node.has_meta("orb_id"):
		return true
	if node.has_meta("station_uid") or node.has_meta("workstation_id") or node.has_meta("shelter_id"):
		return true
	if node.has_meta("ore_type") or node.has_meta("harvestable_type"):
		return true
	if node.is_in_group("enemies") or node.is_in_group("tamed_mounts") or node.is_in_group("boats"):
		return true
	if node.is_in_group("workstations") or node.is_in_group("shelters") or node.is_in_group("ore_veins") or node.is_in_group("harvestables"):
		return true
	if node.is_in_group("eggs") or node.is_in_group("soul_orbs"):
		return true
	if "species_name" in node and "max_hp" in node:
		return true
	if "tier_id" in node and "sail_tier" in node:
		return true
	return false


func _extract_info(target: Node) -> Dictionary:
	# 1. Explicit spyglass stats hook (EnemyEntity from @creatures-polish or custom props)
	if target.has_method("get_spyglass_stats"):
		var raw: Variant = target.call("get_spyglass_stats")
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			return _normalize_dict_info(raw as Dictionary, target)

	# 2. Eggs & Soul Orbs
	if target.has_method("get_egg_spyglass_info"):
		var eraw: Variant = target.call("get_egg_spyglass_info")
		if eraw is Dictionary and not (eraw as Dictionary).is_empty():
			return _normalize_dict_info(eraw as Dictionary, target)
	if target.has_meta("egg_id"):
		var egg_id := String(target.get_meta("egg_id"))
		if creature_storage != null and creature_storage.has_method("get_egg_spyglass_info"):
			var einfo: Variant = creature_storage.call("get_egg_spyglass_info", egg_id)
			if einfo is Dictionary and not (einfo as Dictionary).is_empty():
				return _normalize_dict_info(einfo as Dictionary, target)
	if target.has_method("get_orb_spyglass_info"):
		var oraw: Variant = target.call("get_orb_spyglass_info")
		if oraw is Dictionary and not (oraw as Dictionary).is_empty():
			return _normalize_dict_info(oraw as Dictionary, target)
	if target.has_meta("orb_id"):
		var orb_id := String(target.get_meta("orb_id"))
		if creature_storage != null and creature_storage.has_method("get_orb_spyglass_info"):
			var oinfo: Variant = creature_storage.call("get_orb_spyglass_info", orb_id)
			if oinfo is Dictionary and not (oinfo as Dictionary).is_empty():
				return _normalize_dict_info(oinfo as Dictionary, target)

	# 3. Direct metadata dictionary
	if target.has_meta("spyglass_info"):
		var mraw: Variant = target.get_meta("spyglass_info")
		if mraw is Dictionary and not (mraw as Dictionary).is_empty():
			return _normalize_dict_info(mraw as Dictionary, target)

	# 4. Creature fallback (EnemyEntity or compatible mock)
	if target.is_in_group("enemies") or target.is_in_group("tamed_mounts") or ("species_name" in target and "max_hp" in target):
		return _extract_creature_info(target)

	# 5. Boat (BoatController or compatible mock)
	if target.is_in_group("boats") or ("tier_id" in target and "sail_tier" in target):
		return _extract_boat_info(target)

	# 6. Workstation / Shelter
	if target.is_in_group("workstations") or target.is_in_group("shelters") or target.has_meta("station_uid") or target.has_meta("workstation_id") or target.has_meta("shelter_id"):
		return _extract_structure_info(target)

	# 7. Ore Vein / Harvestable
	if target.is_in_group("ore_veins") or target.is_in_group("harvestables") or target.has_meta("ore_type") or target.has_meta("harvestable_type"):
		return _extract_harvestable_info(target)

	# Name heuristic for world ore/harvestable props without metadata
	var lower_name := target.name.to_lower()
	if lower_name.contains("ore") or lower_name.contains("vein") or lower_name.contains("crystal") or lower_name.contains("herb") or lower_name.contains("timber"):
		return _extract_harvestable_info(target)

	return {}


func _extract_creature_info(node: Node) -> Dictionary:
	var sp := String(_prop(node, "species_name", node.name))
	var lvl := maxi(1, int(_prop(node, "wild_level", 1)))
	var cls := String(_prop(node, "creature_class", "Beast"))
	var tier := String(_prop(node, "tier", "Small"))
	var archetype := String(_prop(node, "archetype", "quadruped")).capitalize()
	var temperament := String(_prop(node, "temperament", "Neutral"))
	var hp_val := float(_prop(node, "hp", 100.0))
	var max_hp_val := maxf(1.0, float(_prop(node, "max_hp", 100.0)))
	var sh_val := float(_prop(node, "shield_hp", 0.0))
	var max_sh_val := maxf(0.0, float(_prop(node, "max_shield", 0.0)))
	var torpor_val := float(_prop(node, "torpor", 0.0))
	var max_torpor_val := maxf(1.0, float(_prop(node, "max_torpor", 100.0)))
	var dmg_val := float(_prop(node, "attack_damage", 10.0))
	var spd_val := float(_prop(node, "move_speed", 5.0))
	var tamed := bool(_prop(node, "is_tamed", false)) or bool(_prop(node, "tamed", false))
	var boss_phase := int(_prop(node, "boss_phase", 1))
	var is_boss := (tier.to_lower() == "boss" or tier.to_lower() == "alpha" or sp.begins_with("Alpha_") or sp.contains("Kraken"))

	var method_id := ""
	if node.has_method("get_taming_method"):
		method_id = String(node.call("get_taming_method"))
	elif "taming_method" in node and not String(node.get("taming_method")).is_empty():
		method_id = String(node.get("taming_method"))
	else:
		method_id = String(FALLBACK_TAMING_BY_SPECIES.get(sp, "torpor_knockout"))

	var stats: Dictionary = {}
	if "stat_points" in node and node.get("stat_points") is Dictionary:
		stats = (node.get("stat_points") as Dictionary).duplicate()
	if stats.is_empty():
		stats = {
			"hp": maxi(1, int(round(max_hp_val / 28.0))),
			"atk": maxi(1, int(round(dmg_val * 0.75 + float(lvl) * 0.2))),
			"def": maxi(1, int(round(float(lvl) * 0.35 + (4.0 if max_sh_val > 0.0 else 1.0)))),
			"spd": maxi(1, int(round(spd_val * 1.4))),
		}

	var drops: Array = []
	var shared: Array = FALLBACK_SHARED_DROPS_BY_CLASS.get(cls, ["Monster Hide"])
	for d in shared:
		drops.append(String(d))
	var spec_drop := String(_prop(node, "special_drop", ""))
	if not spec_drop.is_empty() and not drops.has(spec_drop):
		drops.append(spec_drop)

	var traits: Array = []
	if "traits" in node and node.get("traits") is Array:
		traits = (node.get("traits") as Array).duplicate()

	var is_shiny := bool(_prop(node, "is_shiny", false))
	var shiny_variant := String(_prop(node, "shiny_variant", ""))
	var color_regions: Dictionary = {}
	if "color_regions" in node and node.get("color_regions") is Dictionary:
		color_regions = (node.get("color_regions") as Dictionary).duplicate(true)

	return {
		"kind": "creature",
		"name": sp.replace("_", " "),
		"species_name": sp,
		"level": lvl,
		"creature_class": cls,
		"tier": tier,
		"archetype": archetype,
		"temperament": temperament,
		"is_boss": is_boss,
		"boss_phase": boss_phase,
		"is_tamed": tamed,
		"is_shiny": is_shiny,
		"shiny_variant": shiny_variant,
		"color_regions": color_regions,
		"hp": hp_val,
		"max_hp": max_hp_val,
		"shield_hp": sh_val,
		"max_shield": max_sh_val,
		"torpor": torpor_val,
		"max_torpor": max_torpor_val,
		"torpor_pct": clampf((torpor_val / max_torpor_val) * 100.0, 0.0, 100.0),
		"tame_pct": 100.0 if tamed else clampf((torpor_val / max_torpor_val) * 100.0, 0.0, 100.0),
		"taming_method": method_id,
		"taming_method_label": format_taming_method(method_id),
		"taming_hint": get_taming_hint(method_id),
		"stat_points": stats,
		"elemental_weakness": String(FALLBACK_WEAKNESS_BY_CLASS.get(cls, "Arcane")),
		"drops": drops,
		"traits": traits,
	}


func _extract_boat_info(node: Node) -> Dictionary:
	var bname := String(_prop(node, "display_name", node.name))
	var tier_id := String(_prop(node, "tier_id", "skiff"))
	var hp_val := float(_prop(node, "hp", 100.0))
	var max_hp_val := 100.0
	if node.has_method("get_max_hp"):
		max_hp_val = maxf(1.0, float(node.call("get_max_hp")))
	elif "max_hp" in node:
		max_hp_val = maxf(1.0, float(node.get("max_hp")))
	else:
		match tier_id.to_lower():
			"sloop":
				max_hp_val = 180.0
			"brigantine":
				max_hp_val = 320.0
			"galleon":
				max_hp_val = 520.0
			_:
				max_hp_val = 100.0
	var sail_t := int(_prop(node, "sail_tier", 0))
	var hull_t := int(_prop(node, "hull_tier", 0))
	var cargo_t := int(_prop(node, "cargo_tier", 0))
	var burst_t := int(_prop(node, "burst_tier", 0))
	var owner := String(_meta(node, "owner", "Harbor Fleet"))
	var is_locked := bool(_meta(node, "is_locked", false))
	var storage_cnt := int(_meta(node, "storage_count", 0))

	return {
		"kind": "boat",
		"name": bname,
		"tier": tier_id.capitalize(),
		"owner": owner,
		"is_locked": is_locked,
		"hp": hp_val,
		"max_hp": max_hp_val,
		"storage_count": storage_cnt,
		"upgrades_summary": "Sails T%d • Hull T%d • Cargo T%d • Burst T%d" % [sail_t, hull_t, cargo_t, burst_t],
		"is_piloted": bool(_prop(node, "is_piloted", false)),
	}


func _extract_structure_info(node: Node) -> Dictionary:
	var uid := String(_meta(node, "station_uid", ""))
	var is_shelter := node.is_in_group("shelters") or node.has_meta("shelter_id")
	var display_name := String(_meta(node, "display_name", node.name.replace("_", " ")))
	var tier_label := String(_meta(node, "tier", "Tier I"))
	var owner := String(_meta(node, "owner", "Player"))
	var is_locked := bool(_meta(node, "is_locked", false))
	var storage_cnt := int(_meta(node, "storage_count", 0))
	var dur := float(_meta(node, "durability", 100.0))
	var max_dur := maxf(1.0, float(_meta(node, "max_durability", 100.0)))
	var auto_open := bool(_meta(node, "auto_open", false))

	if not uid.is_empty() and job_crafting != null:
		if "placed_workstations" in job_crafting:
			var placed: Dictionary = job_crafting.get("placed_workstations") as Dictionary
			if placed.has(uid):
				var ws: Dictionary = placed[uid] as Dictionary
				display_name = String(ws.get("name", display_name))
				owner = String(ws.get("owner", owner))
				is_locked = bool(ws.get("is_locked", is_locked))
				tier_label = String(ws.get("tier", tier_label))
				dur = float(ws.get("durability", dur))
				max_dur = maxf(1.0, float(ws.get("max_durability", max_dur)))
				var inv: Dictionary = ws.get("station_inventory", {}) as Dictionary
				var total := 0
				for k in inv.keys():
					total += int(inv[k])
				storage_cnt = total
		elif job_crafting.has_method("get_station_inventory"):
			var inv2: Variant = job_crafting.call("get_station_inventory", uid)
			if inv2 is Dictionary:
				var total2 := 0
				for k in (inv2 as Dictionary).keys():
					total2 += int((inv2 as Dictionary)[k])
				storage_cnt = total2

	return {
		"kind": "shelter" if is_shelter else "workstation",
		"name": display_name,
		"uid": uid,
		"tier": tier_label,
		"owner": owner,
		"is_locked": is_locked,
		"auto_open": auto_open,
		"storage_count": storage_cnt,
		"durability": dur,
		"max_durability": max_dur,
	}


func _extract_harvestable_info(node: Node) -> Dictionary:
	var rname := String(_meta(node, "resource_name", _meta(node, "ore_type", node.name.replace("_", " "))))
	var tier_label := String(_meta(node, "tier", "Common"))
	var yield_min := int(_meta(node, "yield_min", 2))
	var yield_max := int(_meta(node, "yield_max", 5))
	var profession := String(_meta(node, "profession", "Mining / Gathering"))
	var xp_hint := int(_meta(node, "xp_hint", 18))
	var dur := float(_meta(node, "durability", 100.0))
	var max_dur := maxf(1.0, float(_meta(node, "max_durability", 100.0)))
	return {
		"kind": "ore_vein",
		"name": rname,
		"tier": tier_label,
		"yield_text": "%d–%d× %s" % [yield_min, yield_max, rname],
		"profession": profession,
		"xp_hint": xp_hint,
		"durability": dur,
		"max_durability": max_dur,
	}


func _normalize_dict_info(raw: Dictionary, node: Node = null) -> Dictionary:
	var out := raw.duplicate(true)
	var kind := String(out.get("kind", "generic")).to_lower()
	out["kind"] = kind
	if kind == "creature":
		var sp := String(out.get("species_name", out.get("name", "Unknown Creature")))
		if not out.has("name"):
			out["name"] = sp.replace("_", " ")
		var cls := String(out.get("creature_class", "Beast"))
		var method_id := String(out.get("taming_method", FALLBACK_TAMING_BY_SPECIES.get(sp, "torpor_knockout")))
		out["taming_method"] = method_id
		out["taming_method_label"] = String(out.get("taming_method_label", format_taming_method(method_id)))
		out["taming_hint"] = String(out.get("taming_hint", get_taming_hint(method_id)))
		if not out.has("elemental_weakness"):
			out["elemental_weakness"] = String(FALLBACK_WEAKNESS_BY_CLASS.get(cls, "Arcane"))
		var max_t := maxf(1.0, float(out.get("max_torpor", 100.0)))
		var t_val := float(out.get("torpor", 0.0))
		if not out.has("torpor_pct"):
			out["torpor_pct"] = clampf((t_val / max_t) * 100.0, 0.0, 100.0)
		if not out.has("tame_pct"):
			out["tame_pct"] = 100.0 if bool(out.get("is_tamed", false)) else float(out["torpor_pct"])
		if not out.has("drops"):
			var drops: Array = []
			for d in FALLBACK_SHARED_DROPS_BY_CLASS.get(cls, ["Monster Hide"]):
				drops.append(String(d))
			if out.has("special_drop") and not String(out["special_drop"]).is_empty():
				drops.append(String(out["special_drop"]))
			out["drops"] = drops
		if not out.has("is_boss"):
			var tier_l := String(out.get("tier", "")).to_lower()
			out["is_boss"] = (tier_l == "boss" or tier_l == "alpha" or sp.begins_with("Alpha_") or sp.contains("Kraken"))
	elif kind == "egg":
		var esp := String(out.get("species_name", "Unknown Species"))
		if not out.has("name"):
			out["name"] = "%s Egg" % esp.replace("_", " ")
		if not out.has("parent_species"):
			out["parent_species"] = esp.replace("_", " ")
		if not out.has("incubation_pct"):
			var dur := maxf(1.0, float(out.get("incubation_duration", 180.0)))
			var rem := maxf(0.0, float(out.get("incubation_remaining", 0.0)))
			out["incubation_pct"] = clampf((1.0 - rem / dur) * 100.0, 0.0, 100.0)
	elif kind == "soul_orb":
		if not out.has("name"):
			out["name"] = String(out.get("custom_name", out.get("species_name", "Soul Orb"))).replace("_", " ")
		if not out.has("cryo_sickness"):
			out["cryo_sickness"] = 0.0
	elif node != null and not out.has("name"):
		out["name"] = node.name.replace("_", " ")
	return out


func _prop(node: Node, prop_name: String, default_val: Variant) -> Variant:
	if prop_name in node:
		return node.get(prop_name)
	return default_val


func _meta(node: Node, meta_name: String, default_val: Variant) -> Variant:
	if node.has_meta(meta_name):
		return node.get_meta(meta_name)
	return default_val
