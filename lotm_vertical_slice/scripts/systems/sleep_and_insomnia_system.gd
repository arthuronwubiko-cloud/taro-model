class_name SleepAndInsomniaSystem
extends Node

## Beds, Sleeping & Exact Insomnia Mob-Spawn Escalation System.
##
## Day/Night Cycle matches Minecraft's exact 20-minute real-time cycle:
##   DAY_CYCLE_DURATION_SEC = 1200.0 (24,000 ticks)
##     - Daytime:     600.0s (10.0 min)
##     - Sunset/Dusk:  90.0s ( 1.5 min)
##     - Night:       420.0s ( 7.0 min)
##     - Sunrise/Dawn: 90.0s ( 1.5 min)
##
## Exact Insomnia Spawn Escalation Formula:
##   get_mob_spawn_rate_multiplier() = 1.0 + 0.5 * float(int(days_without_sleep / 3))
##   Days 0..2 => 1.0x | Days 3..5 => 1.5x | Days 6..8 => 2.0x | Days 9..11 => 2.5x | Days 12..14 => 3.0x

signal player_slept(bed_id: String, respawn_pos: Vector3)
signal insomnia_changed(days_without_sleep: int, spawn_multiplier: float)
signal day_elapsed(day_number: int, days_without_sleep: int)
signal bed_registered(bed_id: String, world_pos: Vector3)

const DAY_CYCLE_DURATION_SEC: float = 1200.0
const DAYTIME_DURATION_SEC: float = 600.0
const DUSK_DURATION_SEC: float = 90.0
const NIGHT_DURATION_SEC: float = 420.0
const DAWN_DURATION_SEC: float = 90.0
const MINECRAFT_TICKS_PER_DAY: int = 24000

const DAWN_TIME_SEC: float = DAY_CYCLE_DURATION_SEC * 0.25 # 06:00 Dawn (300.0s)

const BASE_SPAWN_RATE: float = 1.0
const INSOMNIA_STEP_DAYS: int = 3
const INSOMNIA_RATE_STEP: float = 0.5
const BASE_ENEMY_SPAWN_CAP: int = 12
const BASE_SPAWN_INTERVAL_SEC: float = 18.0

var day_number: int = 1
var days_without_sleep: int = 0
var _day_elapsed_accum_sec: float = 0.0
var respawn_bed_id: String = ""
var respawn_position: Vector3 = Vector3(0.0, 2.0, 4.0)
var has_respawn_bed: bool = false

## Registered bed entries keyed by bed_id: { "id", "pos", "style", "name" }
var _beds: Dictionary = {}


func tick_day_cycle(delta_sec: float) -> int:
	if delta_sec <= 0.0:
		return 0
	return advance_time(delta_sec)


## Advances elapsed day tracking by `seconds` (also exposed for tests & fast-forward).
## Returns the number of full 1200.0s days crossed.
func advance_time(seconds: float) -> int:
	if seconds <= 0.0:
		return 0
	_day_elapsed_accum_sec += seconds
	var crossed: int = 0
	while _day_elapsed_accum_sec >= DAY_CYCLE_DURATION_SEC:
		_day_elapsed_accum_sec -= DAY_CYCLE_DURATION_SEC
		day_number += 1
		days_without_sleep += 1
		crossed += 1
		day_elapsed.emit(day_number, days_without_sleep)
		insomnia_changed.emit(days_without_sleep, get_mob_spawn_rate_multiplier())
	return crossed


func advance_days(days: int) -> void:
	if days <= 0:
		return
	advance_time(float(days) * DAY_CYCLE_DURATION_SEC)


func set_days_without_sleep(days: int) -> void:
	var clamped: int = maxi(0, days)
	if clamped == days_without_sleep:
		return
	days_without_sleep = clamped
	insomnia_changed.emit(days_without_sleep, get_mob_spawn_rate_multiplier())


func get_mob_spawn_rate_multiplier() -> float:
	return BASE_SPAWN_RATE + INSOMNIA_RATE_STEP * float(int(days_without_sleep / INSOMNIA_STEP_DAYS))


func get_scaled_mob_cap(base_cap: int = BASE_ENEMY_SPAWN_CAP) -> int:
	return maxi(1, int(round(float(base_cap) * get_mob_spawn_rate_multiplier())))


func get_scaled_spawn_interval(base_interval: float = BASE_SPAWN_INTERVAL_SEC) -> float:
	return maxf(2.0, base_interval / get_mob_spawn_rate_multiplier())


func get_insomnia_tier() -> int:
	return int(days_without_sleep / INSOMNIA_STEP_DAYS)


func is_insomnia_active() -> bool:
	return days_without_sleep >= INSOMNIA_STEP_DAYS


func get_insomnia_hud_text() -> String:
	if not is_insomnia_active():
		return ""
	return "Restless: Day %d — Mob Spawns %.1fx, find a Bed!" % [
		days_without_sleep,
		get_mob_spawn_rate_multiplier(),
	]


func get_hud_summary() -> Dictionary:
	var mult: float = get_mob_spawn_rate_multiplier()
	return {
		"day_number": day_number,
		"days_without_sleep": days_without_sleep,
		"spawn_multiplier": mult,
		"insomnia_tier": get_insomnia_tier(),
		"insomnia_active": is_insomnia_active(),
		"scaled_mob_cap": get_scaled_mob_cap(),
		"scaled_spawn_interval": get_scaled_spawn_interval(),
		"warning_text": get_insomnia_hud_text(),
		"respawn_bed_id": respawn_bed_id,
		"has_respawn_bed": has_respawn_bed,
	}


## Maps `time_of_day_sec` (where 0.25 * 1200 = 300.0s is 06:00 Dawn start) to exact phase name.
static func get_day_phase(time_of_day_sec: float) -> String:
	var shifted: float = fposmod(time_of_day_sec - DAWN_TIME_SEC, DAY_CYCLE_DURATION_SEC)
	if shifted < DAYTIME_DURATION_SEC:
		return "day"
	if shifted < DAYTIME_DURATION_SEC + DUSK_DURATION_SEC:
		return "dusk"
	if shifted < DAYTIME_DURATION_SEC + DUSK_DURATION_SEC + NIGHT_DURATION_SEC:
		return "night"
	return "dawn"


static func get_phase_duration(phase: String) -> float:
	match phase.to_lower():
		"day", "daytime":
			return DAYTIME_DURATION_SEC
		"dusk", "sunset":
			return DUSK_DURATION_SEC
		"night", "nighttime":
			return NIGHT_DURATION_SEC
		"dawn", "sunrise":
			return DAWN_DURATION_SEC
		_:
			return 0.0


static func is_night_or_dusk(time_of_day_sec: float) -> bool:
	var phase: String = get_day_phase(time_of_day_sec)
	return phase == "dusk" or phase == "night"


static func get_minecraft_ticks(time_of_day_sec: float) -> int:
	var shifted: float = fposmod(time_of_day_sec - DAWN_TIME_SEC, DAY_CYCLE_DURATION_SEC)
	var frac: float = shifted / DAY_CYCLE_DURATION_SEC
	return int(floor(frac * float(MINECRAFT_TICKS_PER_DAY))) % MINECRAFT_TICKS_PER_DAY


func register_bed(bed_id: String, world_pos: Vector3, bed_style: String = "village_canopy", display_name: String = "Fantasy Canopy Bed") -> Dictionary:
	var entry: Dictionary = {
		"id": bed_id,
		"pos": world_pos,
		"style": bed_style,
		"name": display_name,
	}
	_beds[bed_id] = entry
	bed_registered.emit(bed_id, world_pos)
	return entry


func unregister_bed(bed_id: String) -> bool:
	return _beds.erase(bed_id)


func clear_beds() -> void:
	_beds.clear()


func get_registered_beds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in _beds.keys():
		out.append(_beds[key] as Dictionary)
	return out


func find_nearest_bed(world_pos: Vector3, max_dist: float = 4.5) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for key in _beds.keys():
		var entry: Dictionary = _beds[key] as Dictionary
		var bpos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var d: float = world_pos.distance_to(bpos)
		if d <= best_d:
			best_d = d
			best = entry
	return best


func sleep_at_bed(
	bed_id: String,
	bed_pos: Vector3,
	player: Node = null,
	progression: Node = null,
	world: Node = null
) -> Dictionary:
	var prev_days: int = days_without_sleep
	respawn_bed_id = bed_id
	respawn_position = bed_pos + Vector3(0.0, 1.5, 0.0)
	has_respawn_bed = true

	if player != null and "respawn_position" in player:
		player.set("respawn_position", respawn_position)

	if progression != null:
		if "max_hp" in progression and "hp" in progression:
			progression.set("hp", progression.get("max_hp"))
		if "max_stamina" in progression and "stamina" in progression:
			progression.set("stamina", progression.get("max_stamina"))
		if "max_spirituality" in progression and "spirituality" in progression:
			progression.set("spirituality", progression.get("max_spirituality"))
		if progression.has_signal("stats_changed"):
			progression.emit_signal("stats_changed")

	var advanced_to_dawn: bool = false
	if world != null and "time_of_day_sec" in world:
		var t_now: float = float(world.get("time_of_day_sec"))
		var phase_now: String = get_day_phase(t_now)
		if phase_now == "dusk" or phase_now == "night" or phase_now == "dawn":
			world.set("time_of_day_sec", DAWN_TIME_SEC)
			advanced_to_dawn = true
			if world.has_method("refresh_weather_visuals"):
				world.call("refresh_weather_visuals")
		if world.has_method("spawn_vfx_burst"):
			world.call("spawn_vfx_burst", bed_pos + Vector3(0.0, 0.9, 0.0), Color(0.45, 1.0, 0.65, 0.9), 1.0)

	days_without_sleep = 0
	_day_elapsed_accum_sec = 0.0

	if prev_days != 0:
		insomnia_changed.emit(0, get_mob_spawn_rate_multiplier())
	player_slept.emit(bed_id, respawn_position)

	var msg: String = "Rested at Bed! Full HP/Stamina/Spirit, Respawn set & Insomnia cleared."
	if advanced_to_dawn:
		msg = "Slept until Dawn! Full HP/Stamina/Spirit, Respawn set & Insomnia cleared."

	return {
		"ok": true,
		"bed_id": bed_id,
		"respawn_position": respawn_position,
		"days_without_sleep": days_without_sleep,
		"spawn_multiplier": get_mob_spawn_rate_multiplier(),
		"advanced_to_dawn": advanced_to_dawn,
		"message": msg,
	}


func to_save_dict() -> Dictionary:
	return {
		"day_number": day_number,
		"days_without_sleep": days_without_sleep,
		"day_elapsed_accum_sec": _day_elapsed_accum_sec,
		"respawn_bed_id": respawn_bed_id,
		"has_respawn_bed": has_respawn_bed,
		"respawn_position": [respawn_position.x, respawn_position.y, respawn_position.z],
	}


func from_save_dict(data: Dictionary) -> void:
	day_number = maxi(1, int(data.get("day_number", 1)))
	days_without_sleep = maxi(0, int(data.get("days_without_sleep", 0)))
	_day_elapsed_accum_sec = clampf(float(data.get("day_elapsed_accum_sec", 0.0)), 0.0, DAY_CYCLE_DURATION_SEC)
	respawn_bed_id = String(data.get("respawn_bed_id", ""))
	has_respawn_bed = bool(data.get("has_respawn_bed", false))
	var rp: Variant = data.get("respawn_position", null)
	if rp is Array and (rp as Array).size() >= 3:
		var arr: Array = rp as Array
		respawn_position = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	insomnia_changed.emit(days_without_sleep, get_mob_spawn_rate_multiplier())


## Builds a stylized Victorian-fantasy wooden or canopy bed (zero blocky Minecraft look).
static func build_stylized_bed_node(
	bed_style: String = "camp_wooden",
	bed_label: String = "FANTASY BED [E to Rest & Set Respawn]",
	bed_id: String = ""
) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "Bed_%s" % (bed_id if not bed_id.is_empty() else bed_style)
	root.set_meta("bed_id", bed_id)
	root.set_meta("bed_style", bed_style)

	var is_canopy: bool = (bed_style == "village_canopy" or bed_style == "noble_canopy")

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.32, 0.20, 0.12) if not is_canopy else Color(0.24, 0.14, 0.09)
	wood_mat.roughness = 0.68

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.84, 0.68, 0.30)
	brass_mat.metallic = 0.72
	brass_mat.roughness = 0.28

	var linen_mat := StandardMaterial3D.new()
	linen_mat.albedo_color = Color(0.92, 0.89, 0.82)
	linen_mat.roughness = 0.85

	var quilt_mat := StandardMaterial3D.new()
	if is_canopy:
		quilt_mat.albedo_color = Color(0.22, 0.26, 0.56) # Royal twilight indigo
	else:
		quilt_mat.albedo_color = Color(0.64, 0.19, 0.21) # Warm crimson wool
	quilt_mat.roughness = 0.82

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.82, 0.64, 0.28)
	trim_mat.roughness = 0.52
	trim_mat.metallic = 0.35

	# Side frame base (carved timber plinth)
	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(1.36, 0.18, 2.24)
	base.mesh = base_box
	base.position = Vector3(0.0, 0.34, 0.0)
	base.material_override = wood_mat
	root.add_child(base)

	# 4 turned wooden legs + finials
	var leg_offsets: Array[Vector2] = [
		Vector2(-0.62, -1.04),
		Vector2(0.62, -1.04),
		Vector2(-0.62, 1.04),
		Vector2(0.62, 1.04),
	]
	for idx in range(leg_offsets.size()):
		var lo: Vector2 = leg_offsets[idx]
		var is_head: bool = lo.y < 0.0
		var post_h: float = 2.15 if is_canopy else (1.08 if is_head else 0.72)
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.048
		cyl.bottom_radius = 0.064
		cyl.height = post_h
		cyl.radial_segments = 10
		post.mesh = cyl
		post.position = Vector3(lo.x, post_h * 0.5, lo.y)
		post.material_override = wood_mat
		root.add_child(post)

		var finial := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.072
		sph.height = 0.144
		sph.radial_segments = 10
		sph.rings = 6
		finial.mesh = sph
		finial.position = Vector3(lo.x, post_h + 0.05, lo.y)
		finial.material_override = brass_mat
		root.add_child(finial)

	# Arched headboard & low footboard
	var hb := MeshInstance3D.new()
	var hb_box := BoxMesh.new()
	hb_box.size = Vector3(1.24, 0.68, 0.09)
	hb.mesh = hb_box
	hb.position = Vector3(0.0, 0.68, -1.04)
	hb.material_override = wood_mat
	root.add_child(hb)

	var hb_arch := MeshInstance3D.new()
	var hb_cyl := CylinderMesh.new()
	hb_cyl.top_radius = 0.56
	hb_cyl.bottom_radius = 0.56
	hb_cyl.height = 0.09
	hb_cyl.radial_segments = 16
	hb_arch.mesh = hb_cyl
	hb_arch.scale = Vector3(1.0, 1.0, 0.36)
	hb_arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hb_arch.position = Vector3(0.0, 1.0, -1.04)
	hb_arch.material_override = wood_mat
	root.add_child(hb_arch)

	var fb := MeshInstance3D.new()
	var fb_box := BoxMesh.new()
	fb_box.size = Vector3(1.24, 0.36, 0.08)
	fb.mesh = fb_box
	fb.position = Vector3(0.0, 0.52, 1.04)
	fb.material_override = wood_mat
	root.add_child(fb)

	# Soft linen mattress (rounded pillowed silhouette)
	var mattress := MeshInstance3D.new()
	var mat_box := BoxMesh.new()
	mat_box.size = Vector3(1.22, 0.22, 2.02)
	mattress.mesh = mat_box
	mattress.position = Vector3(0.0, 0.52, 0.0)
	mattress.material_override = linen_mat
	root.add_child(mattress)

	# Quilted blanket + gold trim band
	var quilt := MeshInstance3D.new()
	var q_box := BoxMesh.new()
	q_box.size = Vector3(1.26, 0.14, 1.38)
	quilt.mesh = q_box
	quilt.position = Vector3(0.0, 0.61, 0.34)
	quilt.material_override = quilt_mat
	root.add_child(quilt)

	var trim := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(1.28, 0.05, 0.12)
	trim.mesh = t_box
	trim.position = Vector3(0.0, 0.66, -0.28)
	trim.material_override = trim_mat
	root.add_child(trim)

	# Two plump angled pillows
	for side_x in [-0.30, 0.30]:
		var pillow := MeshInstance3D.new()
		var p_sph := SphereMesh.new()
		p_sph.radius = 0.26
		p_sph.height = 0.52
		p_sph.radial_segments = 12
		p_sph.rings = 8
		pillow.mesh = p_sph
		pillow.scale = Vector3(1.05, 0.36, 0.72)
		pillow.position = Vector3(float(side_x), 0.70, -0.68)
		pillow.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		pillow.material_override = linen_mat
		root.add_child(pillow)

	# Canopy rails + fabric valance for village/noble canopy beds
	if is_canopy:
		var canopy_y: float = 2.08
		for rx in [-0.62, 0.62]:
			var side_rail := MeshInstance3D.new()
			var sr_box := BoxMesh.new()
			sr_box.size = Vector3(0.08, 0.10, 2.16)
			side_rail.mesh = sr_box
			side_rail.position = Vector3(float(rx), canopy_y, 0.0)
			side_rail.material_override = wood_mat
			root.add_child(side_rail)
		for rz in [-1.04, 1.04]:
			var end_rail := MeshInstance3D.new()
			var er_box := BoxMesh.new()
			er_box.size = Vector3(1.32, 0.10, 0.08)
			end_rail.mesh = er_box
			end_rail.position = Vector3(0.0, canopy_y, float(rz))
			end_rail.material_override = wood_mat
			root.add_child(end_rail)
		var drape_mat := StandardMaterial3D.new()
		drape_mat.albedo_color = Color(0.24, 0.26, 0.48, 0.88)
		drape_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drape_mat.roughness = 0.90
		var canopy_top := MeshInstance3D.new()
		var ct_box := BoxMesh.new()
		ct_box.size = Vector3(1.34, 0.04, 2.16)
		canopy_top.mesh = ct_box
		canopy_top.position = Vector3(0.0, canopy_y + 0.06, 0.0)
		canopy_top.material_override = drape_mat
		root.add_child(canopy_top)

		var valance_s := MeshInstance3D.new()
		var vs_box := BoxMesh.new()
		vs_box.size = Vector3(1.36, 0.22, 2.18)
		valance_s.mesh = vs_box
		valance_s.position = Vector3(0.0, canopy_y - 0.06, 0.0)
		valance_s.material_override = drape_mat
		root.add_child(valance_s)

	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.38, 0.72, 2.28)
	cs.shape = bx
	cs.position = Vector3(0.0, 0.36, 0.0)
	root.add_child(cs)

	var lbl: Label3D = BillboardLabelHelper.create_label(
		bed_label,
		Vector3(0.0, 2.45 if is_canopy else 1.45, 0.0),
		"bed",
		Color(0.58, 1.0, 0.72)
	)
	root.add_child(lbl)

	return root
