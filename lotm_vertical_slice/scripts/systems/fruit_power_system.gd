class_name FruitPowerSystem
extends Node

## Mystic Taros Fruits System (Mine Piece-inspired original adaptation):
## - 3 Categories: elemental (phase evasion vs non-Aura hits), beast_form (timed transformation buffs),
##   arcane (exotic force/gravity/tremor strikes).
## - 5 Rarities: common, rare, epic, legendary, mythical.
## - Eating a fruit grants a dedicated 3-skill moveset unlocked by Mastery Level (Lv 1 / Lv 5 / Lv 12).
## - Ascension Tiers 0..5 boost damage (+15%/tier) and reduce cooldowns (-6%/tier).
## - Passive Deep-Sea Water Weakness: fruit users submerged in deep ocean (not on a boat, rain exempt)
##   suffer movement slow, gentle sink pull, HP drain, and locked fruit skills — making boats essential.
## - Unused fruits convert to Mastery XP, and reset_active_fruit() restores normal swimming.

signal fruit_event(message: String)
signal fruit_changed(fruit_id: String)
signal mastery_changed(level: int, xp: int, next_xp: int)
signal skill_cast(slot_index: int, skill_data: Dictionary, damage_dealt: float)
signal sea_weakness_changed(active: bool)
signal form_state_changed(active: bool, remaining: float)
signal pickup_collected(fruit_id: String, pickup_label: String)

const CATALOG_PATH: String = "res://data/fruits_catalog.json"

const CAT_ELEMENTAL: String = "elemental"
const CAT_BEAST_FORM: String = "beast_form"
const CAT_ARCANE: String = "arcane"

const MAX_MASTERY_LEVEL: int = 50
const MAX_ASCENSION_TIER: int = 5

const SEA_SUBMERGE_OFFSET: float = 0.6
const SEA_MIN_DEPTH: float = 0.9
const SEA_WEAKNESS_SPEED_MULT: float = 0.42
const SEA_WEAKNESS_DRAIN_PER_SEC: float = 6.0
const SEA_WEAKNESS_SINK_SPEED: float = 2.6

var catalog_loaded: bool = false
var rarities: Dictionary = {}
var categories: Dictionary = {}
var fruits_by_id: Dictionary = {}
var fruit_order: Array[String] = []
var default_world_spawns: Array[Dictionary] = []

# Player fruit state
var owned_fruits: Dictionary = {} # fruit_id -> count (int)
var active_fruit_id: String = ""
var active_fruit_level: int = 1
var active_fruit_xp: int = 0
var ascension_tier: int = 0
var skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var secondary_fruit_id: String = "" # Unlocked when active fruit has allows_dual_fruit (e.g. #70 yami_yami_dark)

# Elemental phase evasion state
var elemental_evade_cooldown: float = 0.0

# Beast-form transformation state
var active_form_remaining: float = 0.0
var active_form_duration: float = 0.0

# Passive sea-water weakness state
var sea_weakness_active: bool = false
var sea_weakness_depth: float = 0.0

# Active world pickup nodes
var world_pickups: Array[Node3D] = []
var _pickup_anim_time: float = 0.0

# Optional external links
var aura_haki: AuraHakiSystem = null
var audio_manager: Node = null


func _ready() -> void:
	if not catalog_loaded:
		load_catalog()


func _process(delta: float) -> void:
	for i: int in range(skill_cooldowns.size()):
		if skill_cooldowns[i] > 0.0:
			skill_cooldowns[i] = maxf(0.0, skill_cooldowns[i] - delta)

	if elemental_evade_cooldown > 0.0:
		elemental_evade_cooldown = maxf(0.0, elemental_evade_cooldown - delta)

	if active_form_remaining > 0.0:
		active_form_remaining = maxf(0.0, active_form_remaining - delta)
		if active_form_remaining <= 0.0:
			form_state_changed.emit(false, 0.0)
			fruit_event.emit("Beast transformation faded.")

	_animate_world_pickups(delta)


func load_catalog(path: String = CATALOG_PATH) -> bool:
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null:
			var raw: String = f.get_as_text()
			f.close()
			parsed = JSON.parse_string(raw)

	if typeof(parsed) != TYPE_DICTIONARY:
		_load_fallback_catalog()
		catalog_loaded = true
		return false

	var root: Dictionary = parsed as Dictionary
	rarities = root.get("rarities", {}) as Dictionary
	categories = root.get("categories", {}) as Dictionary
	fruits_by_id.clear()
	fruit_order.clear()
	default_world_spawns.clear()

	var fruit_arr: Array = root.get("fruits", []) as Array
	for entry_v: Variant in fruit_arr:
		if typeof(entry_v) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_v as Dictionary
		var fid: String = String(entry.get("id", ""))
		if fid.is_empty():
			continue
		fruits_by_id[fid] = entry
		fruit_order.append(fid)

	var spawn_arr: Array = root.get("default_world_spawns", []) as Array
	for sp_v: Variant in spawn_arr:
		if typeof(sp_v) == TYPE_DICTIONARY:
			default_world_spawns.append(sp_v as Dictionary)

	catalog_loaded = not fruits_by_id.is_empty()
	if not catalog_loaded:
		_load_fallback_catalog()
		catalog_loaded = true
	return catalog_loaded


func _load_fallback_catalog() -> void:
	rarities = {
		"common": {"label": "Common", "color": "#B8C0CC", "convert_xp": 1200, "spawn_weight": 42},
		"rare": {"label": "Rare", "color": "#4CC9F0", "convert_xp": 2400, "spawn_weight": 28},
		"epic": {"label": "Epic", "color": "#C77DFF", "convert_xp": 3600, "spawn_weight": 17},
		"legendary": {"label": "Legendary", "color": "#FFE066", "convert_xp": 75000, "spawn_weight": 9},
		"mythical": {"label": "Mythical", "color": "#FF4D8D", "convert_xp": 450000, "spawn_weight": 4},
	}
	categories = {
		CAT_ELEMENTAL: {"label": "Elemental", "short_label": "ELEM"},
		CAT_BEAST_FORM: {"label": "Beast-Form", "short_label": "BEAST"},
		CAT_ARCANE: {"label": "Arcane", "short_label": "ARCANE"},
	}
	fruits_by_id = {
		"ember_seed": {
			"id": "ember_seed",
			"name": "Ember-Heart Fruit",
			"category": CAT_ELEMENTAL,
			"rarity": "common",
			"shape": "spiky_orb",
			"accent_hex": "#FF6B35",
			"secondary_hex": "#FFD166",
			"elemental_evade_chance": 0.30,
			"skills": [
				{"slot": 0, "id": "cinder_bolt", "name": "Cinder Bolt", "unlock_level": 1, "energy_cost": 12.0, "cooldown": 2.4, "base_damage": 26.0, "range": 14.0, "radius": 2.0, "vfx_type": "fire_projectile", "sfx_key": "fire_cast"},
				{"slot": 1, "id": "ash_dash", "name": "Ash Dash", "unlock_level": 5, "energy_cost": 18.0, "cooldown": 5.5, "base_damage": 32.0, "range": 10.0, "radius": 3.0, "vfx_type": "fire_dash", "sfx_key": "dash"},
				{"slot": 2, "id": "solar_flare_ring", "name": "Solar Flare Ring", "unlock_level": 12, "energy_cost": 30.0, "cooldown": 9.5, "base_damage": 64.0, "range": 6.5, "radius": 6.5, "vfx_type": "fire_nova", "sfx_key": "explosion"},
			],
		}
	}
	fruit_order = ["ember_seed"]


func get_fruit_data(fruit_id: String) -> Dictionary:
	if not catalog_loaded:
		load_catalog()
	var fid: String = fruit_id if not fruit_id.is_empty() else active_fruit_id
	if not fruits_by_id.has(fid):
		return {}
	return fruits_by_id[fid] as Dictionary


func get_all_fruit_ids() -> Array[String]:
	if not catalog_loaded:
		load_catalog()
	return fruit_order.duplicate()


func has_active_fruit() -> bool:
	return not active_fruit_id.is_empty() and fruits_by_id.has(active_fruit_id)


func get_active_fruit_name() -> String:
	var data: Dictionary = get_fruit_data(active_fruit_id)
	return String(data.get("name", "None"))


func get_active_category() -> String:
	var data: Dictionary = get_fruit_data(active_fruit_id)
	return String(data.get("category", ""))


func get_category_short_label(cat: String = "") -> String:
	var key: String = cat if not cat.is_empty() else get_active_category()
	if categories.has(key):
		var cdict: Dictionary = categories[key] as Dictionary
		return String(cdict.get("short_label", key.to_upper()))
	return key.to_upper()


func get_rarity_color(rarity_key: String) -> Color:
	if rarities.has(rarity_key):
		var rdict: Dictionary = rarities[rarity_key] as Dictionary
		return Color.from_string(String(rdict.get("color", "#FFFFFF")), Color.WHITE)
	return Color.WHITE


func add_fruit_to_inventory(fruit_id: String, qty: int = 1) -> bool:
	if not catalog_loaded:
		load_catalog()
	if qty <= 0 or not fruits_by_id.has(fruit_id):
		return false
	var prev: int = int(owned_fruits.get(fruit_id, 0))
	owned_fruits[fruit_id] = prev + qty
	var fdata: Dictionary = fruits_by_id[fruit_id] as Dictionary
	fruit_event.emit("Obtained %s (x%d)." % [String(fdata.get("name", fruit_id)), prev + qty])
	return true


func get_fruit_count(fruit_id: String) -> int:
	return int(owned_fruits.get(fruit_id, 0))


func eat_fruit(fruit_id: String, replace_existing: bool = true) -> Dictionary:
	if not catalog_loaded:
		load_catalog()
	if not fruits_by_id.has(fruit_id):
		return {"ok": false, "message": "Unknown Mystic Fruit: %s" % fruit_id}
	if get_fruit_count(fruit_id) <= 0:
		return {"ok": false, "message": "You do not possess that Mystic Fruit."}
	if has_active_fruit() and not replace_existing:
		return {"ok": false, "needs_confirm": true, "message": "Eating this will replace %s." % get_active_fruit_name()}

	var prev_count: int = int(owned_fruits.get(fruit_id, 0))
	if prev_count <= 1:
		owned_fruits.erase(fruit_id)
	else:
		owned_fruits[fruit_id] = prev_count - 1

	active_fruit_id = fruit_id
	active_fruit_level = 1
	active_fruit_xp = 0
	ascension_tier = 0
	skill_cooldowns = [0.0, 0.0, 0.0, 0.0]
	active_form_remaining = 0.0
	active_form_duration = 0.0
	elemental_evade_cooldown = 0.0

	var fdata: Dictionary = fruits_by_id[fruit_id] as Dictionary
	var fname: String = String(fdata.get("name", fruit_id))
	var cat_label: String = get_category_short_label(String(fdata.get("category", "")))
	fruit_changed.emit(active_fruit_id)
	mastery_changed.emit(active_fruit_level, active_fruit_xp, get_xp_for_next_level())
	fruit_event.emit("Consumed %s [%s]! Beware deep sea water — board a boat to travel safely." % [fname, cat_label])
	_play_sfx("fruit_eat")
	return {"ok": true, "fruit_id": fruit_id, "message": "Awakened %s [%s]!" % [fname, cat_label]}


func reset_active_fruit() -> Dictionary:
	if not has_active_fruit():
		return {"ok": false, "message": "No Mystic Fruit power is currently active."}
	var old_name: String = get_active_fruit_name()
	active_fruit_id = ""
	active_fruit_level = 1
	active_fruit_xp = 0
	ascension_tier = 0
	skill_cooldowns = [0.0, 0.0, 0.0, 0.0]
	active_form_remaining = 0.0
	active_form_duration = 0.0
	elemental_evade_cooldown = 0.0
	var was_weak: bool = sea_weakness_active
	sea_weakness_active = false
	sea_weakness_depth = 0.0
	if was_weak:
		sea_weakness_changed.emit(false)
	fruit_changed.emit("")
	mastery_changed.emit(1, 0, get_xp_for_next_level())
	fruit_event.emit("Cleansed %s. You may now swim safely again." % old_name)
	return {"ok": true, "message": "Reset %s. Sea-water weakness lifted." % old_name}


func get_xp_for_next_level(level: int = -1) -> int:
	var lv: int = active_fruit_level if level < 0 else level
	return 100 + (lv - 1) * 75


func gain_mastery_xp(amount: int) -> Dictionary:
	if not has_active_fruit() or amount <= 0:
		return {"ok": false, "leveled_up": false, "levels_gained": 0}
	if active_fruit_level >= MAX_MASTERY_LEVEL:
		return {"ok": true, "leveled_up": false, "levels_gained": 0}

	active_fruit_xp += amount
	var levels_gained: int = 0
	while active_fruit_level < MAX_MASTERY_LEVEL:
		var needed: int = get_xp_for_next_level(active_fruit_level)
		if active_fruit_xp < needed:
			break
		active_fruit_xp -= needed
		active_fruit_level += 1
		levels_gained += 1
		_announce_unlocks_for_level(active_fruit_level)

	if active_fruit_level >= MAX_MASTERY_LEVEL:
		active_fruit_xp = 0

	mastery_changed.emit(active_fruit_level, active_fruit_xp, get_xp_for_next_level())
	return {"ok": true, "leveled_up": levels_gained > 0, "levels_gained": levels_gained, "level": active_fruit_level}


func _announce_unlocks_for_level(level: int) -> void:
	var skills: Array = get_active_skills()
	for s_v: Variant in skills:
		if typeof(s_v) != TYPE_DICTIONARY:
			continue
		var s: Dictionary = s_v as Dictionary
		if int(s.get("unlock_level", 1)) == level:
			fruit_event.emit("Mystic Fruit Mastery Lv.%d unlocked: %s!" % [level, String(s.get("name", "Skill"))])


func get_ascension_required_level(next_tier: int = -1) -> int:
	var tier: int = (ascension_tier + 1) if next_tier < 0 else next_tier
	return clampi(tier * 8, 8, MAX_MASTERY_LEVEL)


func get_ascension_gold_cost(next_tier: int = -1) -> int:
	var tier: int = (ascension_tier + 1) if next_tier < 0 else next_tier
	return tier * 150


func can_ascend(progression: ProgressionSystem = null) -> bool:
	if not has_active_fruit() or ascension_tier >= MAX_ASCENSION_TIER:
		return false
	if active_fruit_level < get_ascension_required_level():
		return false
	if progression != null and progression.gold_pounds < get_ascension_gold_cost():
		return false
	return true


func ascend_active_fruit(progression: ProgressionSystem = null) -> Dictionary:
	if not has_active_fruit():
		return {"ok": false, "message": "No active Mystic Fruit to ascend."}
	if ascension_tier >= MAX_ASCENSION_TIER:
		return {"ok": false, "message": "Already at maximum Ascension Tier (%d)." % MAX_ASCENSION_TIER}
	var req_lv: int = get_ascension_required_level()
	if active_fruit_level < req_lv:
		return {"ok": false, "message": "Reach Mastery Lv.%d to ascend (currently Lv.%d)." % [req_lv, active_fruit_level]}
	var cost: int = get_ascension_gold_cost()
	if progression != null and progression.gold_pounds < cost:
		return {"ok": false, "message": "Need %dg to ascend %s." % [cost, get_active_fruit_name()]}
	if progression != null:
		progression.gold_pounds -= cost
		progression.stats_changed.emit()

	ascension_tier += 1
	fruit_changed.emit(active_fruit_id)
	fruit_event.emit("★ %s ascended to Tier %d! (+%d%% DMG, -%d%% CD)" % [
		get_active_fruit_name(),
		ascension_tier,
		ascension_tier * 15,
		ascension_tier * 6,
	])
	return {"ok": true, "ascension_tier": ascension_tier}


func get_convert_xp_for_rarity(rarity_key: String) -> int:
	if rarities.has(rarity_key):
		var rdict: Dictionary = rarities[rarity_key] as Dictionary
		return int(rdict.get("convert_xp", 1200))
	return 1200


func convert_fruit_to_xp(fruit_id: String, xp_scale: float = 1.0) -> Dictionary:
	if not has_active_fruit():
		return {"ok": false, "message": "Eat a Mystic Fruit first before converting spares into XP."}
	if get_fruit_count(fruit_id) <= 0:
		return {"ok": false, "message": "You do not own a spare %s to convert." % fruit_id}
	var fdata: Dictionary = get_fruit_data(fruit_id)
	if fdata.is_empty():
		return {"ok": false, "message": "Unknown Mystic Fruit."}

	var prev_count: int = int(owned_fruits.get(fruit_id, 0))
	if prev_count <= 1:
		owned_fruits.erase(fruit_id)
	else:
		owned_fruits[fruit_id] = prev_count - 1

	var rkey: String = String(fdata.get("rarity", "common"))
	var xp_gain: int = maxi(1, int(round(float(get_convert_xp_for_rarity(rkey)) * xp_scale)))
	var res: Dictionary = gain_mastery_xp(xp_gain)
	fruit_event.emit("Converted %s into +%d Fruit Mastery XP." % [String(fdata.get("name", fruit_id)), xp_gain])
	res["xp_gained"] = xp_gain
	return res


func get_active_skills() -> Array:
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	if fdata.is_empty():
		return []
	return fdata.get("skills", []) as Array


func get_skill(slot_index: int) -> Dictionary:
	var skills: Array = get_active_skills()
	if slot_index < 0 or slot_index >= skills.size():
		return {}
	return skills[slot_index] as Dictionary


func is_skill_unlocked(slot_index: int) -> bool:
	var skill: Dictionary = get_skill(slot_index)
	if skill.is_empty():
		return false
	return active_fruit_level >= int(skill.get("unlock_level", 1))


func get_scaled_skill_damage(slot_index: int, progression: ProgressionSystem = null) -> float:
	var skill: Dictionary = get_skill(slot_index)
	if skill.is_empty():
		return 0.0
	var base_dmg: float = float(skill.get("base_damage", 0.0))
	if base_dmg <= 0.0:
		return 0.0
	var mastery_mult: float = 1.0 + float(active_fruit_level - 1) * 0.03
	var asc_mult: float = 1.0 + float(ascension_tier) * 0.15
	var form_mult: float = get_form_damage_mult()
	var power_mult: float = 1.0
	if progression != null:
		power_mult = 1.0 + float(progression.level - 1) * 0.04
	return base_dmg * mastery_mult * asc_mult * form_mult * power_mult


func get_scaled_skill_cooldown(slot_index: int) -> float:
	var skill: Dictionary = get_skill(slot_index)
	if skill.is_empty():
		return 0.0
	var base_cd: float = float(skill.get("cooldown", 2.0))
	var asc_cd_mult: float = maxf(0.55, 1.0 - float(ascension_tier) * 0.06)
	return base_cd * asc_cd_mult


func can_cast_skill(slot_index: int, current_energy: float = 999.0) -> Dictionary:
	if not has_active_fruit():
		return {"ok": false, "reason": "No Mystic Fruit eaten."}
	if sea_weakness_active:
		return {"ok": false, "reason": "Sea-weakened! Board a boat to use Mystic Fruit skills."}
	if slot_index < 0 or slot_index >= skill_cooldowns.size():
		return {"ok": false, "reason": "Invalid skill slot."}
	var skill: Dictionary = get_skill(slot_index)
	if skill.is_empty():
		return {"ok": false, "reason": "Skill missing."}
	var req_lv: int = int(skill.get("unlock_level", 1))
	if active_fruit_level < req_lv:
		return {"ok": false, "reason": "%s unlocks at Mastery Lv.%d." % [String(skill.get("name", "Skill")), req_lv]}
	if skill_cooldowns[slot_index] > 0.0:
		return {"ok": false, "reason": "%s recharging (%.1fs)." % [String(skill.get("name", "Skill")), skill_cooldowns[slot_index]]}
	var e_cost: float = float(skill.get("energy_cost", 0.0))
	if current_energy < e_cost:
		return {"ok": false, "reason": "Not enough spirit energy (%.0f needed)." % e_cost}
	return {"ok": true, "skill": skill, "energy_cost": e_cost}


func cast_fruit_skill(slot_index: int, player: Node3D = null, world: Node = null, progression: ProgressionSystem = null) -> Dictionary:
	var avail_energy: float = progression.spirituality if progression != null else 999.0
	var check: Dictionary = can_cast_skill(slot_index, avail_energy)
	if not bool(check.get("ok", false)):
		return check

	var skill: Dictionary = check["skill"] as Dictionary
	var e_cost: float = float(check.get("energy_cost", 0.0))
	if progression != null:
		progression.spirituality = maxf(0.0, progression.spirituality - e_cost)
		progression.stats_changed.emit()

	var cd: float = get_scaled_skill_cooldown(slot_index)
	skill_cooldowns[slot_index] = cd

	# Beast-form transformation skill
	var form_dur: float = float(skill.get("form_duration", 0.0))
	if form_dur > 0.0:
		active_form_duration = form_dur
		active_form_remaining = form_dur
		form_state_changed.emit(true, form_dur)
		gain_mastery_xp(25)
		fruit_event.emit("Transformed: %s (%.0fs)!" % [String(skill.get("name", "Form")), form_dur])

	var dmg: float = get_scaled_skill_damage(slot_index, progression)
	var hits: int = 0
	var total_dmg: float = 0.0
	if player != null and player.is_inside_tree() and dmg > 0.0:
		var radius: float = float(skill.get("radius", 3.5))
		var fwd: Vector3 = -player.global_transform.basis.z.normalized()
		var center: Vector3 = player.global_position + fwd * minf(float(skill.get("range", 8.0)) * 0.45, 5.0)
		var res_hit: Dictionary = _apply_skill_damage_in_radius(player.get_tree(), center, radius, dmg, fwd)
		hits = int(res_hit.get("hits", 0))
		total_dmg = float(res_hit.get("damage", 0.0))
		if hits > 0:
			gain_mastery_xp(20 * hits)
		else:
			gain_mastery_xp(8)
		_spawn_skill_vfx(player.get_parent() if player.get_parent() != null else world, center, skill)
	elif dmg > 0.0:
		# Headless/unit test cast still grants modest mastery XP
		gain_mastery_xp(10)

	_play_sfx(String(skill.get("sfx_key", "arcane_blast")))
	skill_cast.emit(slot_index, skill, total_dmg)
	return {
		"ok": true,
		"skill_id": String(skill.get("id", "")),
		"skill_name": String(skill.get("name", "")),
		"damage": dmg,
		"total_damage_dealt": total_dmg,
		"hits": hits,
		"cooldown": cd,
		"form_active": is_form_active(),
	}


func _apply_skill_damage_in_radius(tree: SceneTree, center: Vector3, radius: float, dmg: float, knock_dir: Vector3) -> Dictionary:
	var hits: int = 0
	var total: float = 0.0
	if tree == null:
		return {"hits": 0, "damage": 0.0}
	var enemies: Array[Node] = tree.get_nodes_in_group("enemies")
	for node: Node in enemies:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var enemy_3d: Node3D = node as Node3D
		if not enemy_3d.is_inside_tree():
			continue
		var d: float = enemy_3d.global_position.distance_to(center)
		if d > radius:
			continue
		if enemy_3d.has_method("take_damage"):
			var dir: Vector3 = enemy_3d.global_position - center
			dir.y = 0.0
			if dir.length_squared() < 0.001:
				dir = knock_dir
			enemy_3d.call("take_damage", dmg, dir.normalized() * 6.5)
			hits += 1
			total += dmg
	return {"hits": hits, "damage": total}


func _spawn_skill_vfx(parent: Node, center: Vector3, skill: Dictionary) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	var accent: Color = Color.from_string(String(fdata.get("accent_hex", "#4CC9F0")), Color(0.3, 0.8, 1.0))
	var radius: float = clampf(float(skill.get("radius", 3.0)), 1.5, 10.0)
	var vfx_type: String = String(skill.get("vfx_type", "arcane_blast"))

	var root := Node3D.new()
	root.name = "FruitSkillVFX_%s" % String(skill.get("id", "fx"))
	parent.add_child(root)
	root.global_position = center + Vector3(0.0, 0.6, 0.0)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.72)
	mat.emission_enabled = true
	mat.emission = accent
	mat.emission_energy_multiplier = 2.6

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.25, radius * 0.65)
	torus.outer_radius = radius
	ring.mesh = torus
	ring.material_override = mat
	ring.scale = Vector3(0.25, 0.25, 0.25)
	root.add_child(ring)

	if vfx_type.contains("pillar") or vfx_type.contains("eruption") or vfx_type.contains("vortex"):
		var col := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius * 0.28
		cyl.bottom_radius = radius * 0.48
		cyl.height = 8.5
		col.mesh = cyl
		col.material_override = mat
		col.position = Vector3(0.0, 4.2, 0.0)
		root.add_child(col)

	var tw: Tween = root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.15, 0.55, 1.15), 0.42)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.48)
	tw.chain().tween_callback(root.queue_free)


## Elemental phase evasion: elemental fruit users can slip through normal attacks,
## but Armament Aura (H) completely bypasses this immunity.
func try_elemental_evade(attacker_has_armament_aura: bool = false, force_roll: float = -1.0) -> bool:
	if not has_active_fruit() or get_active_category() != CAT_ELEMENTAL:
		return false
	if sea_weakness_active or attacker_has_armament_aura:
		return false
	if elemental_evade_cooldown > 0.0:
		return false
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	var chance: float = float(fdata.get("elemental_evade_chance", 0.30))
	var roll: float = randf() if force_roll < 0.0 else force_roll
	if roll <= chance:
		elemental_evade_cooldown = 2.5
		fruit_event.emit("Elemental Phase! Evaded strike.")
		return true
	return false


func is_form_active() -> bool:
	return active_form_remaining > 0.0 and get_active_category() == CAT_BEAST_FORM


func get_form_speed_mult() -> float:
	if not is_form_active():
		return 1.0
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	return float(fdata.get("form_speed_mult", 1.25))


func get_form_damage_mult() -> float:
	if not is_form_active():
		return 1.0
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	return float(fdata.get("form_damage_mult", 1.22))


func get_form_regen_per_sec() -> float:
	if not is_form_active():
		return 0.0
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	return float(fdata.get("form_regen_per_sec", 2.0))


## Pure check for deep-sea water weakness (rain exempt, boat exempt, shallow beach wading exempt).
func evaluate_sea_weakness(player_y: float, terrain_y: float, ocean_y: float, is_riding_boat: bool = false, is_raining: bool = false) -> bool:
	if not has_active_fruit():
		return false
	if is_riding_boat:
		return false
	# Rain/precipitation is explicitly exempt — only actual deep ocean submersion triggers weakness.
	if is_raining and player_y >= ocean_y - SEA_SUBMERGE_OFFSET:
		return false
	var depth_below_surface: float = ocean_y - player_y
	var ocean_floor_depth: float = ocean_y - terrain_y
	return depth_below_surface >= SEA_SUBMERGE_OFFSET and ocean_floor_depth >= SEA_MIN_DEPTH


func update_water_weakness(delta: float, player_y: float, terrain_y: float, ocean_y: float, is_riding_boat: bool, is_raining: bool, progression: ProgressionSystem = null) -> Dictionary:
	var cur_spec: Dictionary = fruits_by_id.get(active_fruit_id, {}) as Dictionary
	if bool(cur_spec.get("sea_weakness_exempt", false)):
		sea_weakness_active = false
		sea_weakness_depth = 0.0
		return {"weakened": false, "sink_speed": 0.0, "depth": 0.0}
	var should_weaken: bool = evaluate_sea_weakness(player_y, terrain_y, ocean_y, is_riding_boat, is_raining)
	var changed: bool = (should_weaken != sea_weakness_active)
	sea_weakness_active = should_weaken
	sea_weakness_depth = maxf(0.0, ocean_y - player_y) if should_weaken else 0.0

	if changed:
		sea_weakness_changed.emit(sea_weakness_active)
		if sea_weakness_active:
			fruit_event.emit("SEA-WEAKENED! Mystic Fruit users sink in deep ocean — board a boat!")
		else:
			fruit_event.emit("Recovered from sea weakness.")

	var hp_drained: float = 0.0
	if sea_weakness_active and progression != null:
		hp_drained = SEA_WEAKNESS_DRAIN_PER_SEC * delta
		progression.hp = maxf(1.0, progression.hp - hp_drained)
		progression.stats_changed.emit()

	return {
		"weakened": sea_weakness_active,
		"speed_mult": SEA_WEAKNESS_SPEED_MULT if sea_weakness_active else 1.0,
		"sink_speed": SEA_WEAKNESS_SINK_SPEED if sea_weakness_active else 0.0,
		"hp_drained": hp_drained,
	}


func get_speed_multiplier() -> float:
	var mult: float = get_form_speed_mult()
	if sea_weakness_active:
		mult *= SEA_WEAKNESS_SPEED_MULT
	return mult


## Build a glowing stylized 3D Mystic Fruit pickup mesh (with swirl crown + rarity ring).
func build_fruit_pickup_mesh(fruit_id: String, pickup_label: String = "") -> Node3D:
	var fdata: Dictionary = get_fruit_data(fruit_id)
	var fname: String = String(fdata.get("name", fruit_id))
	var rkey: String = String(fdata.get("rarity", "common"))
	var shape: String = String(fdata.get("shape", "apple"))
	var accent: Color = Color.from_string(String(fdata.get("accent_hex", "#FF6B35")), Color(1.0, 0.45, 0.2))
	var secondary: Color = Color.from_string(String(fdata.get("secondary_hex", "#FFD166")), Color(1.0, 0.85, 0.4))
	var rarity_col: Color = get_rarity_color(rkey)

	var root := Node3D.new()
	root.name = "MysticFruitPickup_%s" % fruit_id
	root.set_meta("fruit_id", fruit_id)
	root.set_meta("fruit_name", fname)
	root.set_meta("pickup_label", pickup_label)
	root.set_meta("interact_type", "mystic_fruit")
	root.set_meta("interact_prompt", "[E] Harvest %s" % fname)
	root.add_to_group("mystic_fruit_pickups")

	var body_pivot := Node3D.new()
	body_pivot.name = "FruitBodyPivot"
	root.add_child(body_pivot)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = accent
	body_mat.roughness = 0.28
	body_mat.metallic = 0.12
	body_mat.emission_enabled = true
	body_mat.emission = accent
	body_mat.emission_energy_multiplier = 0.85

	var core_mesh := MeshInstance3D.new()
	core_mesh.name = "FruitCore"
	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.72 if shape == "pear" or shape == "gourd" else 0.64
	sphere.radial_segments = 16
	sphere.rings = 10
	core_mesh.mesh = sphere
	core_mesh.material_override = body_mat
	if shape == "pear":
		core_mesh.scale = Vector3(0.92, 1.18, 0.92)
	elif shape == "gourd":
		core_mesh.scale = Vector3(0.85, 1.25, 0.85)
	body_pivot.add_child(core_mesh)

	# Stylized stem + leaf crown so the fruit reads clearly from gameplay distance
	var stem := MeshInstance3D.new()
	stem.name = "FruitStem"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.055
	cyl.height = 0.24
	stem.mesh = cyl
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = secondary
	stem_mat.roughness = 0.5
	stem.material_override = stem_mat
	stem.position = Vector3(0.0, 0.42, 0.0)
	stem.rotation = Vector3(0.18, 0.0, 0.12)
	body_pivot.add_child(stem)

	# Rarity aura halo ring
	var halo := MeshInstance3D.new()
	halo.name = "RarityHalo"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.50
	torus.outer_radius = 0.58
	halo.mesh = torus
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.albedo_color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.85)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.material_override = halo_mat
	halo.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	body_pivot.add_child(halo)

	var light := OmniLight3D.new()
	light.light_color = accent
	light.light_energy = 1.6
	light.omni_range = 4.8
	light.shadow_enabled = false
	body_pivot.add_child(light)

	return root


func spawn_world_fruit_pickups(parent: Node3D, world: Node = null) -> Array[Node3D]:
	clear_world_pickups()
	if parent == null:
		return world_pickups
	if not catalog_loaded:
		load_catalog()

	for sp: Dictionary in default_world_spawns:
		var fid: String = String(sp.get("fruit_id", "ember_seed"))
		var pos_arr: Array = sp.get("pos", [0.0, 0.0, 0.0]) as Array
		if pos_arr.size() < 3:
			continue
		var wx: float = float(pos_arr[0])
		var wy: float = float(pos_arr[1])
		var wz: float = float(pos_arr[2])
		if world != null and world.has_method("get_terrain_height"):
			wy = float(world.call("get_terrain_height", wx, wz))
		var lbl: String = String(sp.get("label", "Mystic Fruit"))
		var node: Node3D = build_fruit_pickup_mesh(fid, lbl)
		parent.add_child(node)
		node.position = Vector3(wx, wy + 1.15, wz)
		node.set_meta("base_y", wy + 1.15)
		world_pickups.append(node)
	return world_pickups


func clear_world_pickups() -> void:
	for p: Node3D in world_pickups:
		if is_instance_valid(p):
			p.queue_free()
	world_pickups.clear()


func collect_pickup(pickup_node: Node3D, auto_eat_if_empty: bool = true) -> Dictionary:
	if pickup_node == null or not is_instance_valid(pickup_node):
		return {"ok": false, "message": "Invalid pickup."}
	var fid: String = String(pickup_node.get_meta("fruit_id", ""))
	var lbl: String = String(pickup_node.get_meta("pickup_label", ""))
	if fid.is_empty():
		return {"ok": false, "message": "Pickup has no fruit_id."}

	add_fruit_to_inventory(fid, 1)
	var ate: bool = false
	if auto_eat_if_empty and not has_active_fruit():
		var eat_res: Dictionary = eat_fruit(fid, false)
		ate = bool(eat_res.get("ok", false))

	world_pickups.erase(pickup_node)
	pickup_node.queue_free()
	pickup_collected.emit(fid, lbl)
	return {"ok": true, "fruit_id": fid, "label": lbl, "auto_ate": ate}


func find_nearest_pickup(world_pos: Vector3, max_dist: float = 3.6) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_dist
	for p: Node3D in world_pickups:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var d: float = p.global_position.distance_to(world_pos)
		if d <= best_d:
			best_d = d
			best = p
	return best


func _animate_world_pickups(delta: float) -> void:
	if world_pickups.is_empty():
		return
	_pickup_anim_time += delta
	var i: int = world_pickups.size() - 1
	while i >= 0:
		var p: Node3D = world_pickups[i]
		if not is_instance_valid(p):
			world_pickups.remove_at(i)
			i -= 1
			continue
		var base_y: float = float(p.get_meta("base_y", p.position.y))
		p.position.y = base_y + sin(_pickup_anim_time * 2.2 + float(i) * 1.1) * 0.22
		p.rotation.y += delta * 1.25
		i -= 1


func get_hud_summary() -> Dictionary:
	if not has_active_fruit():
		return {
			"active": false,
			"name": "No Fruit",
			"category": "",
			"category_short": "",
			"rarity": "",
			"level": 0,
			"xp": 0,
			"next_xp": 100,
			"ascension": 0,
			"sea_weakness": false,
			"form_active": false,
			"accent_hex": "#B8C0CC",
			"skills": [],
		}
	var fdata: Dictionary = get_fruit_data(active_fruit_id)
	var skills_out: Array[Dictionary] = []
	var skills: Array = get_active_skills()
	for idx: int in range(skills.size()):
		var s: Dictionary = skills[idx] as Dictionary
		skills_out.append({
			"slot": idx,
			"name": String(s.get("name", "Skill")),
			"unlocked": is_skill_unlocked(idx),
			"unlock_level": int(s.get("unlock_level", 1)),
			"cooldown": skill_cooldowns[idx] if idx < skill_cooldowns.size() else 0.0,
		})
	return {
		"active": true,
		"fruit_id": active_fruit_id,
		"name": String(fdata.get("name", active_fruit_id)),
		"category": String(fdata.get("category", "")),
		"category_short": get_category_short_label(String(fdata.get("category", ""))),
		"rarity": String(fdata.get("rarity", "common")),
		"level": active_fruit_level,
		"xp": active_fruit_xp,
		"next_xp": get_xp_for_next_level(),
		"ascension": ascension_tier,
		"sea_weakness": sea_weakness_active,
		"form_active": is_form_active(),
		"accent_hex": String(fdata.get("accent_hex", "#4CC9F0")),
		"skills": skills_out,
	}


func to_save_dict() -> Dictionary:
	return {
		"active_fruit_id": active_fruit_id,
		"active_fruit_level": active_fruit_level,
		"active_fruit_xp": active_fruit_xp,
		"ascension_tier": ascension_tier,
		"owned_fruits": owned_fruits.duplicate(true),
	}


func from_save_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	active_fruit_id = String(data.get("active_fruit_id", ""))
	active_fruit_level = maxi(1, int(data.get("active_fruit_level", 1)))
	active_fruit_xp = maxi(0, int(data.get("active_fruit_xp", 0)))
	ascension_tier = clampi(int(data.get("ascension_tier", 0)), 0, MAX_ASCENSION_TIER)
	var owned_v: Variant = data.get("owned_fruits", {})
	owned_fruits = (owned_v as Dictionary).duplicate(true) if typeof(owned_v) == TYPE_DICTIONARY else {}
	sea_weakness_active = false
	fruit_changed.emit(active_fruit_id)
	mastery_changed.emit(active_fruit_level, active_fruit_xp, get_xp_for_next_level())


func _play_sfx(sfx_key: String) -> void:
	if audio_manager == null or not is_instance_valid(audio_manager) or sfx_key.is_empty():
		return
	if audio_manager.has_method("play_sfx"):
		audio_manager.call("play_sfx", sfx_key)



## Returns true when the active fruit unlocks a 2nd Devil Fruit slot (#70 Yami Yami no Mi).
func can_equip_secondary_fruit() -> bool:
	var spec: Dictionary = fruits_by_id.get(active_fruit_id, {}) as Dictionary
	return bool(spec.get("allows_dual_fruit", false))


## Equips a second Devil Fruit when the primary fruit allows dual-fruit mastery (Yami Dark Fruit).
func equip_secondary_fruit(fruit_id: String) -> Dictionary:
	if not can_equip_secondary_fruit():
		return {"ok": false, "reason": "Requires Yami Yami no Mi (Dark Fruit) as primary fruit to hold a 2nd fruit."}
	if not fruits_by_id.has(fruit_id):
		return {"ok": false, "reason": "Unknown fruit: %s" % fruit_id}
	if fruit_id == active_fruit_id:
		return {"ok": false, "reason": "Cannot equip the same fruit in both slots."}
	if get_fruit_count(fruit_id) <= 0:
		return {"ok": false, "reason": "You do not own %s." % fruit_id}
	owned_fruits[fruit_id] = maxi(0, int(owned_fruits.get(fruit_id, 0)) - 1)
	secondary_fruit_id = fruit_id
	fruit_event.emit("Dual-Fruit Vessel: bound %s in secondary slot!" % String((fruits_by_id[fruit_id] as Dictionary).get("name", fruit_id)))
	return {"ok": true, "secondary_fruit_id": secondary_fruit_id}


## Applies a MinePiece EXP Book (pocket_book +1000, ancient_book +5000, enchanted_book +20000).
func apply_exp_book(book_id: String) -> Dictionary:
	if active_fruit_id.is_empty():
		return {"ok": false, "reason": "No active fruit equipped."}
	var xp_map: Dictionary = {"pocket_book": 1000, "ancient_book": 5000, "enchanted_book": 20000}
	if not xp_map.has(book_id):
		return {"ok": false, "reason": "Unknown EXP book: %s" % book_id}
	var gain: int = int(xp_map[book_id])
	if has_method("add_mastery_xp"):
		call("add_mastery_xp", gain)
	else:
		active_fruit_xp += gain
		mastery_changed.emit(active_fruit_level, active_fruit_xp, active_fruit_level * 1200)
	return {"ok": true, "book_id": book_id, "xp_gained": gain}


## Deterministic infinite-world Devil Fruit drop roller for chests (wood/iron/gold), canopies, and caves.
func roll_world_fruit_drop(source: String = "wood_chest", rng: RandomNumberGenerator = null) -> String:
	if not catalog_loaded:
		load_catalog()
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var tables: Dictionary = {
		"wood_chest": {"chance": 0.22, "rarities": ["common", "rare"]},
		"iron_chest": {"chance": 0.45, "rarities": ["rare", "epic"]},
		"gold_chest": {"chance": 0.78, "rarities": ["epic", "legendary", "mythical"]},
		"canopy_drop": {"chance": 0.14, "rarities": ["common", "rare", "epic", "legendary"]},
		"cave_pedestal": {"chance": 0.85, "rarities": ["rare", "epic", "legendary", "mythical"]},
	}
	var tbl: Dictionary = tables.get(source, tables["wood_chest"]) as Dictionary
	if r.randf() > float(tbl.get("chance", 0.25)):
		return ""
	var allowed: Array = tbl.get("rarities", ["common"]) as Array
	var pool: Array[String] = []
	for fid: String in fruit_order:
		var spec: Dictionary = fruits_by_id.get(fid, {}) as Dictionary
		if String(spec.get("rarity", "common")) in allowed:
			pool.append(fid)
	if pool.is_empty():
		return ""
	return pool[r.randi() % pool.size()]
