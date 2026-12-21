class_name CreatureSpawningSystem
extends Node

## Dynamic Sandbox Creature Spawning System
## backed by our 34 full-body rigged creatures, 4 Shiny! variants, and 3 Bosses
## from CreatureAssetLibrary & EnemyEntity.
##
## Rules:
## - Player Exclusion Sphere: MIN_PLAYER_SPAWN_DIST = 24.0m
## - Active Spawn Shell: 24.0m .. 128.0m (MAX_SPAWN_DIST = 128.0m)
## - Despawn Rules: soft despawn > 32.0m (unengaged non-persistent),
##   instant despawn > 128.0m; Bosses, Tamed, Named, and Shiny! are persistent
##   and NEVER despawn.
## - Town / Academy Safe Zone: NEVER spawns hostile creatures inside 50.0m of (0,0,0).
## - Light-Level (0..15): Sunlight from time_of_day_sec + artificial light sources
##   (torches/lanterns/campfires/streetlamps); caves default <= 4.
##   Hostile requires light_level <= 7; Passive requires light_level >= 9.
## - Biome-Weighted Pack Spawning across 8 biomes (1-4 creatures per pack).
## - Separate Mob Caps (Hostile/Passive/Aquatic/Ambient) + SleepAndInsomniaSystem
##   exact 1.0 + 0.5 * floor(days_without_sleep / 3) hostile multiplier.

signal pack_spawn_planned(pack: Dictionary)
signal creature_despawned(mob_id: String, reason: String)

const MIN_PLAYER_SPAWN_DIST: float = 24.0
const SOFT_DESPAWN_DIST: float = 32.0
const MAX_SPAWN_DIST: float = 128.0
const INSTANT_DESPAWN_DIST: float = 128.0

const TOWN_SAFE_ZONE_CENTER: Vector3 = Vector3.ZERO
const TOWN_SAFE_ZONE_RADIUS: float = 50.0

const HOSTILE_MAX_LIGHT: int = 7
const PASSIVE_MIN_LIGHT: int = 9
const CAVE_DEFAULT_LIGHT: int = 3

const CATEGORY_HOSTILE: String = "hostile"
const CATEGORY_PASSIVE: String = "passive"
const CATEGORY_AQUATIC: String = "aquatic"
const CATEGORY_AMBIENT: String = "ambient"

## Canonical category mob caps
const CANONICAL_MOB_CAPS: Dictionary = {
	CATEGORY_HOSTILE: 70,
	CATEGORY_PASSIVE: 15,
	CATEGORY_AQUATIC: 12,
	CATEGORY_AMBIENT: 10,
}

## Smooth 8 GB runtime caps (preserving canonical ratios)
const RUNTIME_MOB_CAPS: Dictionary = {
	CATEGORY_HOSTILE: 24,
	CATEGORY_PASSIVE: 10,
	CATEGORY_AQUATIC: 8,
	CATEGORY_AMBIENT: 6,
}

const BOSS_SPECIES: Array[String] = [
	"Alpha_Taros_Rex",
	"Abyssal_Kraken",
	"Taros_Element_Titan",
]

const SHINY_VARIANTS: Array[String] = [
	"Solar-Gilded",
	"Abyssal-Prism",
	"Astral-Flame",
	"Frost-Crystal",
]

const SHINY_CHANCE: float = 0.06
const BASE_SPAWN_TICK_SEC: float = 4.5
const SOFT_DESPAWN_IDLE_SEC: float = 30.0
const SOFT_DESPAWN_CHANCE: float = 0.08

const BIOME_ALIASES: Dictionary = {
	"dawnlight wilderness": "Dawnlight Wilderness",
	"verdant heartlands": "Dawnlight Wilderness",
	"dawnlight town": "Dawnlight Wilderness",
	"dawnlight hub plaza": "Dawnlight Wilderness",
	"emerald whisperwoods": "Emerald Whisperwoods",
	"sunscorch desert": "Sunscorch Desert",
	"crimson canyons": "Sunscorch Desert",
	"frostpeak tundra": "Frostpeak Tundra",
	"skyreach peaks": "Frostpeak Tundra",
	"tinkertown": "Tinkertown",
	"tinkertown clockwork district": "Tinkertown",
	"ironspire metropolis": "Tinkertown",
	"harbor / ocean": "Harbor / Ocean",
	"harbor of dawn": "Harbor / Ocean",
	"azure coast & sea": "Harbor / Ocean",
	"mirrorlake marshes": "Harbor / Ocean",
	"obsidian ashlands": "Obsidian Ashlands",
	"starfall plateau": "Obsidian Ashlands",
	"natural caves": "Natural Caves",
}

## Biome-weighted pack spawn tables using exclusively our 34 real CreatureAssetLibrary species.
const BIOME_SPAWN_TABLES: Dictionary = {
	"Dawnlight Wilderness": [
		{"species": "Mossback_Strider", "category": CATEGORY_PASSIVE, "weight": 34, "pack_min": 2, "pack_max": 4},
		{"species": "Glimmer_Stag", "category": CATEGORY_PASSIVE, "weight": 30, "pack_min": 2, "pack_max": 4},
		{"species": "Thorn_Raptor", "category": CATEGORY_HOSTILE, "weight": 26, "pack_min": 2, "pack_max": 4},
		{"species": "Canopy_Stalker", "category": CATEGORY_HOSTILE, "weight": 18, "pack_min": 1, "pack_max": 3},
		{"species": "Cinder_Moth", "category": CATEGORY_AMBIENT, "weight": 12, "pack_min": 1, "pack_max": 2},
	],
	"Emerald Whisperwoods": [
		{"species": "Glimmer_Stag", "category": CATEGORY_PASSIVE, "weight": 28, "pack_min": 2, "pack_max": 4},
		{"species": "Mossback_Strider", "category": CATEGORY_PASSIVE, "weight": 24, "pack_min": 1, "pack_max": 3},
		{"species": "Thorn_Raptor", "category": CATEGORY_HOSTILE, "weight": 30, "pack_min": 2, "pack_max": 4},
		{"species": "Canopy_Stalker", "category": CATEGORY_HOSTILE, "weight": 22, "pack_min": 1, "pack_max": 3},
		{"species": "Emerald_Mantis", "category": CATEGORY_HOSTILE, "weight": 20, "pack_min": 1, "pack_max": 2},
		{"species": "Forest_Wyrm", "category": CATEGORY_HOSTILE, "weight": 10, "pack_min": 1, "pack_max": 1},
		{"species": "Cinder_Moth", "category": CATEGORY_AMBIENT, "weight": 10, "pack_min": 1, "pack_max": 2},
	],
	"Sunscorch Desert": [
		{"species": "Dune_Carapace", "category": CATEGORY_PASSIVE, "weight": 26, "pack_min": 1, "pack_max": 3},
		{"species": "Sandstorm_Scarab", "category": CATEGORY_AMBIENT, "weight": 22, "pack_min": 2, "pack_max": 4},
		{"species": "Sunscale_Scorpion", "category": CATEGORY_HOSTILE, "weight": 32, "pack_min": 2, "pack_max": 4},
		{"species": "Mirage_Serpent", "category": CATEGORY_HOSTILE, "weight": 20, "pack_min": 1, "pack_max": 2},
		{"species": "Solar_Basilisk", "category": CATEGORY_HOSTILE, "weight": 14, "pack_min": 1, "pack_max": 2},
	],
	"Frostpeak Tundra": [
		{"species": "Glacial_Mammoth", "category": CATEGORY_PASSIVE, "weight": 24, "pack_min": 1, "pack_max": 3},
		{"species": "Permafrost_Beetle", "category": CATEGORY_AMBIENT, "weight": 18, "pack_min": 2, "pack_max": 3},
		{"species": "Frost_Direwolf", "category": CATEGORY_HOSTILE, "weight": 36, "pack_min": 2, "pack_max": 4},
		{"species": "Cryo_Wraith", "category": CATEGORY_HOSTILE, "weight": 22, "pack_min": 1, "pack_max": 3},
		{"species": "Rime_Drake", "category": CATEGORY_HOSTILE, "weight": 12, "pack_min": 1, "pack_max": 1},
	],
	"Tinkertown": [
		{"species": "Oni_Tennen_Suit", "category": CATEGORY_PASSIVE, "weight": 16, "pack_min": 1, "pack_max": 2},
		{"species": "Alley_Gargoyle", "category": CATEGORY_HOSTILE, "weight": 30, "pack_min": 2, "pack_max": 3},
		{"species": "Clockwork_Stalker", "category": CATEGORY_HOSTILE, "weight": 26, "pack_min": 1, "pack_max": 3},
		{"species": "Steam_Sentinel", "category": CATEGORY_HOSTILE, "weight": 18, "pack_min": 1, "pack_max": 2},
		{"species": "Oni_Hanpon", "category": CATEGORY_HOSTILE, "weight": 14, "pack_min": 1, "pack_max": 2},
	],
	"Harbor / Ocean": [
		{"species": "Ancient_Sea_Tortoise", "category": CATEGORY_PASSIVE, "weight": 24, "pack_min": 1, "pack_max": 2},
		{"species": "Tide_Snapper", "category": CATEGORY_AQUATIC, "weight": 32, "pack_min": 2, "pack_max": 4},
		{"species": "Sea_Serpent", "category": CATEGORY_AQUATIC, "weight": 24, "pack_min": 1, "pack_max": 2},
		{"species": "Reef_Leviathan", "category": CATEGORY_AQUATIC, "weight": 18, "pack_min": 1, "pack_max": 2},
		{"species": "River_Leviathan_Croc", "category": CATEGORY_HOSTILE, "weight": 18, "pack_min": 1, "pack_max": 2},
		{"species": "Abyssal_Kraken", "category": CATEGORY_AQUATIC, "weight": 4, "pack_min": 1, "pack_max": 1, "is_boss": true},
	],
	"Obsidian Ashlands": [
		{"species": "Cinder_Moth", "category": CATEGORY_AMBIENT, "weight": 22, "pack_min": 2, "pack_max": 4},
		{"species": "Ash_Wyvern", "category": CATEGORY_HOSTILE, "weight": 26, "pack_min": 1, "pack_max": 2},
		{"species": "Magma_Golem", "category": CATEGORY_HOSTILE, "weight": 24, "pack_min": 1, "pack_max": 2},
		{"species": "Obsidian_Oni", "category": CATEGORY_HOSTILE, "weight": 22, "pack_min": 1, "pack_max": 2},
		{"species": "Apex_Spine_Saurian", "category": CATEGORY_HOSTILE, "weight": 16, "pack_min": 1, "pack_max": 2},
		{"species": "Alpha_Taros_Rex", "category": CATEGORY_HOSTILE, "weight": 5, "pack_min": 1, "pack_max": 1, "is_boss": true},
		{"species": "Taros_Element_Titan", "category": CATEGORY_HOSTILE, "weight": 4, "pack_min": 1, "pack_max": 1, "is_boss": true},
	],
	"Natural Caves": [
		{"species": "Alley_Gargoyle", "category": CATEGORY_AMBIENT, "weight": 26, "pack_min": 2, "pack_max": 4},
		{"species": "Emerald_Mantis", "category": CATEGORY_HOSTILE, "weight": 24, "pack_min": 1, "pack_max": 3},
		{"species": "Cryo_Wraith", "category": CATEGORY_HOSTILE, "weight": 22, "pack_min": 1, "pack_max": 2},
		{"species": "Obsidian_Oni", "category": CATEGORY_HOSTILE, "weight": 18, "pack_min": 1, "pack_max": 2},
		{"species": "Magma_Golem", "category": CATEGORY_HOSTILE, "weight": 14, "pack_min": 1, "pack_max": 1},
	],
}

var sleep_system: SleepAndInsomniaSystem = null
var use_runtime_8gb_caps: bool = true
var enabled: bool = true

## Light emitters: id -> { "pos": Vector3, "level": int (0..15), "radius": float, "kind": String }
var _light_sources: Dictionary = {}
## Tracked active mob records: mob_id -> Dictionary
var _tracked_mobs: Dictionary = {}
var _spawn_accum_sec: float = 0.0
var _next_mob_seq: int = 1


static func normalize_biome_name(biome: String) -> String:
	var key := biome.strip_edges().to_lower()
	if BIOME_ALIASES.has(key):
		return String(BIOME_ALIASES[key])
	if BIOME_SPAWN_TABLES.has(biome):
		return biome
	return "Dawnlight Wilderness"


static func get_canonical_mob_cap(category: String) -> int:
	return int(CANONICAL_MOB_CAPS.get(category.to_lower(), CANONICAL_MOB_CAPS[CATEGORY_HOSTILE]))


static func get_runtime_mob_cap(category: String) -> int:
	return int(RUNTIME_MOB_CAPS.get(category.to_lower(), RUNTIME_MOB_CAPS[CATEGORY_HOSTILE]))


func get_insomnia_hostile_multiplier() -> float:
	if sleep_system != null and is_instance_valid(sleep_system):
		return sleep_system.get_mob_spawn_rate_multiplier()
	return SleepAndInsomniaSystem.BASE_SPAWN_RATE


func get_effective_hostile_spawn_rate(base_rate: float = 1.0) -> float:
	return maxf(0.0, base_rate) * get_insomnia_hostile_multiplier()


func get_effective_mob_cap(category: String, canonical: bool = false) -> int:
	var cat := category.to_lower()
	var base_cap := get_canonical_mob_cap(cat) if canonical else (get_runtime_mob_cap(cat) if use_runtime_8gb_caps else get_canonical_mob_cap(cat))
	if cat == CATEGORY_HOSTILE:
		var mult := get_insomnia_hostile_multiplier()
		var scaled := int(round(float(base_cap) * mult))
		if use_runtime_8gb_caps and not canonical:
			return mini(scaled, CANONICAL_MOB_CAPS[CATEGORY_HOSTILE])
		return scaled
	return base_cap


func register_light_source(light_id: String, world_pos: Vector3, light_level: int = 14, radius: float = 28.0, kind: String = "torch") -> void:
	_light_sources[light_id] = {
		"id": light_id,
		"pos": world_pos,
		"level": clampi(light_level, 0, 15),
		"radius": maxf(2.0, radius),
		"kind": kind,
	}


func unregister_light_source(light_id: String) -> bool:
	return _light_sources.erase(light_id)


func clear_light_sources() -> void:
	_light_sources.clear()


func register_town_streetlamps() -> void:
	var ring_r := 18.0
	for i in range(6):
		var ang := float(i) * TAU / 6.0
		register_light_source(
			"town_lamp_%d" % i,
			Vector3(cos(ang) * ring_r, 3.2, sin(ang) * ring_r),
			15,
			30.0,
			"streetlamp"
		)


## Computes sandbox-style local light level (0..15) from sunlight + nearby emitters.
## Caves block sky light and default to <= 4 unless lit by a torch/lantern/campfire.
func compute_light_level(world_pos: Vector3, time_of_day_sec: float, is_cave: bool = false) -> int:
	var sky_light: int = 0
	if is_cave:
		sky_light = CAVE_DEFAULT_LIGHT
	else:
		var phase := SleepAndInsomniaSystem.get_day_phase(time_of_day_sec)
		match phase:
			"day":
				sky_light = 15
			"dusk":
				var shifted := fposmod(time_of_day_sec - SleepAndInsomniaSystem.DAWN_TIME_SEC, SleepAndInsomniaSystem.DAY_CYCLE_DURATION_SEC)
				var u := clampf((shifted - SleepAndInsomniaSystem.DAYTIME_DURATION_SEC) / SleepAndInsomniaSystem.DUSK_DURATION_SEC, 0.0, 1.0)
				sky_light = int(round(lerpf(12.0, 4.0, u)))
			"night":
				sky_light = 4
			"dawn":
				var shifted := fposmod(time_of_day_sec - SleepAndInsomniaSystem.DAWN_TIME_SEC, SleepAndInsomniaSystem.DAY_CYCLE_DURATION_SEC)
				var dawn_start := SleepAndInsomniaSystem.DAYTIME_DURATION_SEC + SleepAndInsomniaSystem.DUSK_DURATION_SEC + SleepAndInsomniaSystem.NIGHT_DURATION_SEC
				var u := clampf((shifted - dawn_start) / SleepAndInsomniaSystem.DAWN_DURATION_SEC, 0.0, 1.0)
				sky_light = int(round(lerpf(4.0, 12.0, u)))
			_:
				sky_light = 12

	var block_light: int = 0
	for key in _light_sources.keys():
		var src: Dictionary = _light_sources[key] as Dictionary
		var spos: Vector3 = src.get("pos", Vector3.ZERO) as Vector3
		var srad: float = float(src.get("radius", 28.0))
		var dist := world_pos.distance_to(spos)
		if dist < srad:
			var slevel: int = int(src.get("level", 14))
			var falloff := int(floor((dist / srad) * float(slevel)))
			block_light = maxi(block_light, maxi(0, slevel - falloff))

	return clampi(maxi(sky_light, block_light), 0, 15)


func is_inside_town_safe_zone(world_pos: Vector3) -> bool:
	var dx := world_pos.x - TOWN_SAFE_ZONE_CENTER.x
	var dz := world_pos.z - TOWN_SAFE_ZONE_CENTER.z
	return sqrt(dx * dx + dz * dz) < TOWN_SAFE_ZONE_RADIUS


## Validates a candidate spawn coordinate against all active shell, light, and Safe Zone rules.
func is_valid_spawn_position(spawn_pos: Vector3, player_pos: Vector3, category: String, light_level: int, _is_cave: bool = false) -> Dictionary:
	var cat := category.to_lower()
	var dist := spawn_pos.distance_to(player_pos)
	if dist < MIN_PLAYER_SPAWN_DIST:
		return {"valid": false, "reason": "too_close_to_player", "distance": dist}
	if dist > MAX_SPAWN_DIST:
		return {"valid": false, "reason": "outside_spawn_shell", "distance": dist}
	if cat == CATEGORY_HOSTILE and is_inside_town_safe_zone(spawn_pos):
		return {"valid": false, "reason": "inside_town_safe_zone", "distance": dist}
	if cat == CATEGORY_HOSTILE and light_level > HOSTILE_MAX_LIGHT:
		return {"valid": false, "reason": "light_too_bright_for_hostile", "light_level": light_level}
	if cat == CATEGORY_PASSIVE and light_level < PASSIVE_MIN_LIGHT:
		return {"valid": false, "reason": "light_too_dark_for_passive", "light_level": light_level}
	return {"valid": true, "reason": "ok", "distance": dist, "light_level": light_level}


static func is_persistent_mob(mob_record: Dictionary) -> bool:
	if bool(mob_record.get("persistent", false)):
		return true
	if bool(mob_record.get("is_boss", false)) or String(mob_record.get("tier", "")) == "Boss":
		return true
	if String(mob_record.get("species", "")) in BOSS_SPECIES:
		return true
	if bool(mob_record.get("is_tamed", false)) or bool(mob_record.get("tamed", false)):
		return true
	if bool(mob_record.get("is_shiny", false)):
		return true
	if not String(mob_record.get("custom_name", "")).strip_edges().is_empty():
		return true
	return false


func evaluate_despawn(mob_record: Dictionary, player_pos: Vector3, rng_roll: float = 0.5) -> String:
	if is_persistent_mob(mob_record):
		return "keep"
	var mpos: Vector3 = mob_record.get("pos", Vector3.ZERO) as Vector3
	var dist := mpos.distance_to(player_pos)
	if dist > INSTANT_DESPAWN_DIST:
		return "instant_despawn"
	if dist > SOFT_DESPAWN_DIST:
		var engaged := bool(mob_record.get("engaged", false))
		var idle_sec := float(mob_record.get("idle_sec", 0.0))
		if not engaged and (idle_sec >= SOFT_DESPAWN_IDLE_SEC or rng_roll < SOFT_DESPAWN_CHANCE):
			return "soft_despawn"
	return "keep"


func get_biome_entries(biome: String, category_filter: String = "") -> Array[Dictionary]:
	var norm := normalize_biome_name(biome)
	var raw_list: Array = BIOME_SPAWN_TABLES.get(norm, BIOME_SPAWN_TABLES["Dawnlight Wilderness"]) as Array
	var out: Array[Dictionary] = []
	for item in raw_list:
		var entry: Dictionary = item as Dictionary
		if not category_filter.is_empty() and String(entry.get("category", "")) != category_filter:
			continue
		if CreatureAssetLibrary.has_species(String(entry.get("species", ""))):
			out.append(entry)
	return out


func roll_biome_pack(biome: String, light_level: int, category_filter: String = "", rng_seed: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()

	var norm := normalize_biome_name(biome)
	var candidates: Array[Dictionary] = []
	var total_weight: int = 0
	for entry in get_biome_entries(norm, category_filter):
		var cat := String(entry.get("category", CATEGORY_HOSTILE))
		if cat == CATEGORY_HOSTILE and light_level > HOSTILE_MAX_LIGHT:
			continue
		if cat == CATEGORY_PASSIVE and light_level < PASSIVE_MIN_LIGHT:
			continue
		candidates.append(entry)
		total_weight += int(entry.get("weight", 1))

	if candidates.is_empty() or total_weight <= 0:
		return {}

	var roll := rng.randi_range(1, total_weight)
	var accum := 0
	var chosen: Dictionary = candidates[0]
	for entry in candidates:
		accum += int(entry.get("weight", 1))
		if roll <= accum:
			chosen = entry
			break

	var sp := String(chosen.get("species", "Thorn_Raptor"))
	var cat := String(chosen.get("category", CATEGORY_HOSTILE))
	var pmin := maxi(1, int(chosen.get("pack_min", 1)))
	var pmax := maxi(pmin, int(chosen.get("pack_max", pmin)))
	var pack_size := rng.randi_range(pmin, pmax)
	var is_boss := bool(chosen.get("is_boss", false)) or (sp in BOSS_SPECIES)

	var members: Array[Dictionary] = []
	for i in range(pack_size):
		var ang := (float(i) / float(maxi(1, pack_size))) * TAU + rng.randf_range(-0.35, 0.35)
		var rad := 0.0 if i == 0 else rng.randf_range(2.2, 5.8)
		var is_shiny := (not is_boss) and (rng.randf() < SHINY_CHANCE)
		var shiny_var := ""
		if is_shiny:
			shiny_var = SHINY_VARIANTS[rng.randi() % SHINY_VARIANTS.size()]
		var persistent := is_boss or is_shiny
		members.append({
			"species": sp,
			"category": cat,
			"offset": Vector3(cos(ang) * rad, 0.0, sin(ang) * rad),
			"is_shiny": is_shiny,
			"shiny_variant": shiny_var,
			"is_boss": is_boss,
			"persistent": persistent,
		})

	var pack := {
		"biome": norm,
		"species": sp,
		"category": cat,
		"light_level": light_level,
		"pack_size": pack_size,
		"members": members,
	}
	pack_spawn_planned.emit(pack)
	return pack


func register_tracked_mob(mob_data: Dictionary) -> String:
	var mob_id := String(mob_data.get("id", ""))
	if mob_id.is_empty():
		mob_id = "mob_%d" % _next_mob_seq
		_next_mob_seq += 1
	var rec := mob_data.duplicate(true)
	rec["id"] = mob_id
	rec["persistent"] = is_persistent_mob(rec)
	_tracked_mobs[mob_id] = rec
	return mob_id


func unregister_tracked_mob(mob_id: String) -> bool:
	return _tracked_mobs.erase(mob_id)


func clear_tracked_mobs() -> void:
	_tracked_mobs.clear()


func get_tracked_mob_count(category: String = "") -> int:
	if category.is_empty():
		return _tracked_mobs.size()
	var cat := category.to_lower()
	var count := 0
	for k in _tracked_mobs.keys():
		var rec: Dictionary = _tracked_mobs[k] as Dictionary
		if String(rec.get("category", "")).to_lower() == cat:
			count += 1
	return count


func sweep_despawns(player_pos: Vector3, delta: float = 0.0, rng_roll: float = 0.5) -> Array[String]:
	var removed: Array[String] = []
	for mob_id in _tracked_mobs.keys():
		var rec: Dictionary = _tracked_mobs[mob_id] as Dictionary
		if not bool(rec.get("engaged", false)):
			rec["idle_sec"] = float(rec.get("idle_sec", 0.0)) + maxf(0.0, delta)
		var decision := evaluate_despawn(rec, player_pos, rng_roll)
		if decision != "keep":
			removed.append(String(mob_id))
			creature_despawned.emit(String(mob_id), decision)
	for rid in removed:
		_tracked_mobs.erase(rid)
	return removed


func tick_spawner(delta: float, player_pos: Vector3, time_of_day_sec: float, is_menu_or_paused: bool, biome_name: String = "Dawnlight Wilderness", is_cave: bool = false) -> Dictionary:
	if not enabled or is_menu_or_paused or delta <= 0.0:
		return {"spawned": false, "despawned": []}

	var despawned := sweep_despawns(player_pos, delta)
	var rate_mult := get_insomnia_hostile_multiplier()
	_spawn_accum_sec += delta * rate_mult
	if _spawn_accum_sec < BASE_SPAWN_TICK_SEC:
		return {"spawned": false, "despawned": despawned}
	_spawn_accum_sec = 0.0

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ang := rng.randf_range(0.0, TAU)
	var dist := rng.randf_range(MIN_PLAYER_SPAWN_DIST + 2.0, minf(MAX_SPAWN_DIST - 8.0, 76.0))
	var cand_pos := player_pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	var light_lvl := compute_light_level(cand_pos, time_of_day_sec, is_cave)
	var desired_cat := CATEGORY_HOSTILE if light_lvl <= HOSTILE_MAX_LIGHT else CATEGORY_PASSIVE
	if get_tracked_mob_count(desired_cat) >= get_effective_mob_cap(desired_cat):
		return {"spawned": false, "despawned": despawned}

	var check := is_valid_spawn_position(cand_pos, player_pos, desired_cat, light_lvl, is_cave)
	if not bool(check.get("valid", false)):
		return {"spawned": false, "despawned": despawned, "rejected_reason": String(check.get("reason", ""))}

	var pack := roll_biome_pack(biome_name, light_lvl, desired_cat)
	if pack.is_empty():
		return {"spawned": false, "despawned": despawned}

	for m in pack.get("members", []):
		var mdict: Dictionary = m as Dictionary
		var mpos := cand_pos + (mdict.get("offset", Vector3.ZERO) as Vector3)
		register_tracked_mob({
			"species": String(mdict.get("species", "")),
			"category": String(mdict.get("category", desired_cat)),
			"pos": mpos,
			"is_shiny": bool(mdict.get("is_shiny", false)),
			"shiny_variant": String(mdict.get("shiny_variant", "")),
			"is_boss": bool(mdict.get("is_boss", false)),
			"persistent": bool(mdict.get("persistent", false)),
			"engaged": false,
			"idle_sec": 0.0,
		})
	pack["anchor_pos"] = cand_pos
	return {"spawned": true, "pack": pack, "despawned": despawned}
