class_name BoatController
extends StaticBody3D

## Mine Piece-inspired multi-tier Sailing Boat controller for Legends of the Taros.
## Supports 4 real 3D GLB boat tiers (Harbor Skiff, Gale Sloop, Tidecutter Brigantine,
## Azure Sovereign Galleon), 4-point Gerstner ocean buoyancy, WASD rudder steering,
## prevailing wind tailwind bonuses, cooldown Wind Burst propulsion, upgrade slots
## (sails/hull/cargo/burst), stern wake VFX, and sailing audio hooks.

signal burst_triggered(tier_id: String, boost_distance: float)
signal hull_scraped(impact_speed: float)
signal pilot_state_changed(piloted: bool)

const BOAT_TIERS: Dictionary = {
	"skiff": {
		"id": "skiff",
		"name": "Harbor Skiff",
		"mesh_path": "res://assets/third_party/environment/q_ship_small.glb",
		"scale": 0.85,
		"model_yaw_deg": 0.0,
		"model_y_offset": 0.0,
		"max_speed": 10.5,
		"turn_rate": 2.1,
		"accel": 7.5,
		"drag": 2.4,
		"max_hp": 100,
		"cargo_rows": 1,
		"burst_distance": 10.0,
		"deck_y_offset": 1.05,
		"buoyancy_y_offset": 0.15,
		"sample_length": 2.2,
		"sample_width": 1.5,
		"col_size": Vector3(3.6, 1.8, 5.2),
		"label_y": 3.4,
		"lantern_offset": Vector3(0.0, 1.9, 2.0),
		"wake_offset": Vector3(0.0, 0.15, 2.6),
		"cost_gold": 0,
		"unlock_level": 1,
	},
	"sloop": {
		"id": "sloop",
		"name": "Gale Sloop",
		"mesh_path": "res://assets/third_party/environment/q_ship_small.glb",
		"scale": 1.35,
		"model_yaw_deg": 0.0,
		"model_y_offset": 0.0,
		"max_speed": 14.5,
		"turn_rate": 1.7,
		"accel": 9.0,
		"drag": 2.1,
		"max_hp": 180,
		"cargo_rows": 2,
		"burst_distance": 18.0,
		"deck_y_offset": 1.35,
		"buoyancy_y_offset": 0.25,
		"sample_length": 3.4,
		"sample_width": 2.2,
		"col_size": Vector3(5.2, 2.2, 7.6),
		"label_y": 4.4,
		"lantern_offset": Vector3(0.0, 2.6, 3.2),
		"wake_offset": Vector3(0.0, 0.15, 4.0),
		"cost_gold": 250,
		"unlock_level": 5,
	},
	"brigantine": {
		"id": "brigantine",
		"name": "Tidecutter Brigantine",
		"mesh_path": "res://assets/third_party/environment/q_ship_large.glb",
		"scale": 1.00,
		"model_yaw_deg": 0.0,
		"model_y_offset": 0.0,
		"max_speed": 18.5,
		"turn_rate": 1.25,
		"accel": 10.5,
		"drag": 1.85,
		"max_hp": 320,
		"cargo_rows": 3,
		"burst_distance": 28.0,
		"deck_y_offset": 1.85,
		"buoyancy_y_offset": 0.55,
		"sample_length": 6.4,
		"sample_width": 2.8,
		"col_size": Vector3(5.6, 3.2, 15.2),
		"label_y": 7.4,
		"lantern_offset": Vector3(0.0, 3.4, 5.8),
		"wake_offset": Vector3(0.0, 0.15, 7.6),
		"cost_gold": 800,
		"unlock_level": 12,
	},
	"galleon": {
		"id": "galleon",
		"name": "Azure Sovereign Galleon",
		"mesh_path": "res://assets/third_party/environment/q_ship_large.glb",
		"scale": 1.35,
		"model_yaw_deg": 0.0,
		"model_y_offset": 0.0,
		"royal_tint": Color(0.76, 0.86, 1.0),
		"max_speed": 22.0,
		"turn_rate": 0.95,
		"accel": 11.5,
		"drag": 1.65,
		"max_hp": 520,
		"cargo_rows": 4,
		"burst_distance": 45.0,
		"deck_y_offset": 2.35,
		"buoyancy_y_offset": 0.65,
		"sample_length": 8.6,
		"sample_width": 3.5,
		"col_size": Vector3(7.4, 4.2, 20.5),
		"label_y": 9.8,
		"lantern_offset": Vector3(0.0, 4.6, 7.8),
		"wake_offset": Vector3(0.0, 0.2, 10.2),
		"cost_gold": 2000,
		"unlock_level": 20,
	},
}

const SAIL_SPEED_MULTS: Array[float] = [1.0, 1.10, 1.30, 1.60, 2.00]
const HULL_HP_BONUS: Array[int] = [0, 25, 60, 120]
const CARGO_ROW_BONUS: Array[int] = [0, 1, 2, 3]
const BURST_DIST_BY_TIER: Array[float] = [10.0, 25.0, 45.0]
const BURST_DURATION: float = 0.75
const BURST_COOLDOWN: float = 3.2
const PREVAILING_WIND_DIR: Vector2 = Vector2(0.82, 0.57)

@export var boat_id: String = "boat_skiff"
@export var display_name: String = "Harbor Skiff"
@export var tier_id: String = "skiff"

var sail_tier: int = 0
var hull_tier: int = 0
var cargo_tier: int = 0
var burst_tier: int = 0

var hp: int = 100
var is_piloted: bool = false
var current_speed: float = 0.0
var angular_velocity_y: float = 0.0
var burst_timer: float = 0.0
var burst_cooldown_timer: float = 0.0
var wake_active: bool = false
var using_glb_mesh: bool = false

var _model_root: Node3D = null
var _lantern: OmniLight3D = null
var _wake_particles: GPUParticles3D = null
var _label: Label3D = null
var _col_shape: CollisionShape3D = null
var _bob_phase: float = 0.0
var _wake_audio_cd: float = 0.0
var _scrape_audio_cd: float = 0.0
var _built_visuals: bool = false


static func get_tier_ids() -> Array[String]:
	return ["skiff", "sloop", "brigantine", "galleon"]


static func get_tier_def(tier: String) -> Dictionary:
	var key := tier.strip_edges().to_lower()
	if BOAT_TIERS.has(key):
		return (BOAT_TIERS[key] as Dictionary).duplicate(true)
	return (BOAT_TIERS["skiff"] as Dictionary).duplicate(true)


static func is_tier_unlocked(tier: String, player_level: int, gold: int) -> bool:
	var def := get_tier_def(tier)
	var req_lvl: int = int(def.get("unlock_level", 1))
	var req_gold: int = int(def.get("cost_gold", 0))
	return req_gold <= 0 or player_level >= req_lvl or gold >= req_gold


static func create_boat(vid: String, vname: String, tier: String, spawn_pos: Vector3) -> BoatController:
	var boat := BoatController.new()
	boat.configure(vid, vname, tier)
	boat.position = spawn_pos
	boat.build_visuals()
	return boat


func _ready() -> void:
	add_to_group("boats")
	if not _built_visuals:
		build_visuals()


func configure(vid: String, vname: String, tier: String) -> void:
	var def := get_tier_def(tier)
	boat_id = vid
	tier_id = String(def.get("id", "skiff"))
	name = vid
	display_name = vname if not vname.is_empty() else String(def.get("name", "Harbor Skiff"))
	hp = get_effective_max_hp()
	_bob_phase = float(abs(vid.hash()) % 628) * 0.01


func upgrade_boat(slot: String, tier: int) -> bool:
	var key := slot.strip_edges().to_lower()
	match key:
		"sail", "sails":
			sail_tier = clampi(tier, 0, SAIL_SPEED_MULTS.size() - 1)
			return true
		"hull":
			hull_tier = clampi(tier, 0, HULL_HP_BONUS.size() - 1)
			hp = get_effective_max_hp()
			return true
		"cargo":
			cargo_tier = clampi(tier, 0, CARGO_ROW_BONUS.size() - 1)
			return true
		"burst":
			burst_tier = clampi(tier, 0, BURST_DIST_BY_TIER.size() - 1)
			return true
	return false


func get_effective_max_speed() -> float:
	var def := get_tier_def(tier_id)
	var base_spd: float = float(def.get("max_speed", 10.5))
	var mult: float = SAIL_SPEED_MULTS[clampi(sail_tier, 0, SAIL_SPEED_MULTS.size() - 1)]
	return base_spd * mult


func get_effective_max_hp() -> int:
	var def := get_tier_def(tier_id)
	var base_hp: int = int(def.get("max_hp", 100))
	var bonus: int = HULL_HP_BONUS[clampi(hull_tier, 0, HULL_HP_BONUS.size() - 1)]
	return base_hp + bonus


func get_effective_cargo_rows() -> int:
	var def := get_tier_def(tier_id)
	var base_rows: int = int(def.get("cargo_rows", 1))
	var bonus: int = CARGO_ROW_BONUS[clampi(cargo_tier, 0, CARGO_ROW_BONUS.size() - 1)]
	return base_rows + bonus


func get_effective_burst_distance() -> float:
	var def := get_tier_def(tier_id)
	var base_dist: float = float(def.get("burst_distance", 10.0))
	var tier_dist: float = BURST_DIST_BY_TIER[clampi(burst_tier, 0, BURST_DIST_BY_TIER.size() - 1)]
	return maxf(base_dist, tier_dist)


func get_deck_height_offset() -> float:
	var def := get_tier_def(tier_id)
	return float(def.get("deck_y_offset", 1.25))


func get_current_knots() -> float:
	return absf(current_speed) * 1.94384


func get_heading_degrees() -> float:
	var deg: float = fposmod(rad_to_deg(-rotation.y), 360.0)
	return deg


func get_wind_speed_multiplier() -> float:
	var fwd := Vector2(-sin(rotation.y), -cos(rotation.y)).normalized()
	var align: float = fwd.dot(PREVAILING_WIND_DIR.normalized())
	# Tailwind yields +10% to +25%; headwind stays responsive at 1.0x minimum.
	return 1.0 + clampf(align, 0.0, 1.0) * 0.25


func get_boat_info() -> Dictionary:
	return {
		"id": boat_id,
		"name": display_name,
		"tier": tier_id,
		"hp": hp,
		"max_hp": get_effective_max_hp(),
		"max_speed": get_effective_max_speed(),
		"knots": get_current_knots(),
		"heading_deg": get_heading_degrees(),
		"cargo_rows": get_effective_cargo_rows(),
		"burst_distance": get_effective_burst_distance(),
		"sail_tier": sail_tier,
		"hull_tier": hull_tier,
		"cargo_tier": cargo_tier,
		"burst_tier": burst_tier,
		"using_glb_mesh": using_glb_mesh,
		"piloted": is_piloted,
		"wake_active": wake_active,
	}


func to_vehicle_dict() -> Dictionary:
	return {
		"id": boat_id,
		"name": display_name,
		"type": "ship",
		"tier": tier_id,
		"node": self,
		"controller": self,
	}


func set_piloted(piloted: bool) -> void:
	if is_piloted == piloted:
		return
	is_piloted = piloted
	if _label != null and is_instance_valid(_label):
		_label.visible = not is_piloted
	if is_piloted:
		_emit_sail_audio("pickup", -5.0)
	else:
		wake_active = false
		if _wake_particles != null and is_instance_valid(_wake_particles):
			_wake_particles.emitting = false
	pilot_state_changed.emit(is_piloted)


func trigger_wind_burst() -> bool:
	if burst_cooldown_timer > 0.0:
		return false
	burst_timer = BURST_DURATION
	burst_cooldown_timer = BURST_COOLDOWN
	var boost_dist: float = get_effective_burst_distance()
	current_speed = maxf(current_speed, get_effective_max_speed() + (boost_dist / BURST_DURATION) * 0.45)
	_emit_sail_audio("dash", -2.0)
	burst_triggered.emit(tier_id, boost_dist)
	return true


func build_visuals() -> void:
	_clear_visuals()
	var def := get_tier_def(tier_id)
	var mesh_path: String = String(def.get("mesh_path", "res://assets/third_party/environment/q_ship_small.glb"))
	var sc: float = float(def.get("scale", 1.0))
	var yaw_deg: float = float(def.get("model_yaw_deg", 0.0))
	var y_off: float = float(def.get("model_y_offset", 0.0))

	_model_root = Node3D.new()
	_model_root.name = "BoatMeshRoot"
	_model_root.scale = Vector3(sc, sc, sc)
	_model_root.rotation_degrees.y = yaw_deg
	_model_root.position.y = y_off
	add_child(_model_root)

	using_glb_mesh = false
	if ResourceLoader.exists(mesh_path):
		var packed: Resource = ResourceLoader.load(mesh_path)
		if packed is PackedScene:
			var inst: Node = (packed as PackedScene).instantiate()
			if inst != null:
				_model_root.add_child(inst)
				using_glb_mesh = true

	if not using_glb_mesh:
		_build_fallback_hull(def)

	_lantern = OmniLight3D.new()
	_lantern.name = "BoatLantern"
	_lantern.position = def.get("lantern_offset", Vector3(0.0, 2.5, 4.0)) as Vector3
	_lantern.light_color = Color(1.0, 0.78, 0.36)
	_lantern.light_energy = 2.2
	_lantern.omni_range = 16.0
	_lantern.shadow_enabled = false
	_lantern.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(_lantern)

	_col_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = def.get("col_size", Vector3(4.2, 2.0, 8.0)) as Vector3
	_col_shape.shape = box
	_col_shape.position.y = box.size.y * 0.45
	add_child(_col_shape)

	_build_wake_particles(def.get("wake_offset", Vector3(0.0, 0.15, 4.0)) as Vector3)

	var label_y: float = float(def.get("label_y", 4.0))
	_label = BillboardLabelHelper.create_label("%s [E to Board]" % display_name, Vector3(0.0, label_y, 0.0), "vehicle", Color.WHITE)
	add_child(_label)
	_built_visuals = true


func _build_fallback_hull(def: Dictionary) -> void:
	var csize: Vector3 = def.get("col_size", Vector3(4.0, 1.8, 8.0)) as Vector3
	var hull := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(csize.x * 0.85, csize.y * 0.65, csize.z * 0.9)
	hull.mesh = hbox
	hull.material_override = GameCatalog.build_pbr_material("TIMBER_LEATHER_AND_BONE", GameCatalog.LootRarity.RARE)
	_model_root.add_child(hull)


func _build_wake_particles(wake_pos: Vector3) -> void:
	_wake_particles = GPUParticles3D.new()
	_wake_particles.name = "SternWakeVFX"
	_wake_particles.position = wake_pos
	_wake_particles.amount = 24
	_wake_particles.lifetime = 0.9
	_wake_particles.emitting = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.1, 0.1, 0.3)
	mat.direction = Vector3(0.0, 0.3, 1.0)
	mat.spread = 35.0
	mat.initial_velocity_min = 1.2
	mat.initial_velocity_max = 3.2
	mat.gravity = Vector3(0.0, -2.5, 0.0)
	mat.scale_min = 0.25
	mat.scale_max = 0.65
	_wake_particles.process_material = mat
	var quad := SphereMesh.new()
	quad.radius = 0.24
	quad.height = 0.3
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(0.86, 0.95, 1.0, 0.72)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.roughness = 0.35
	quad.material = qmat
	_wake_particles.draw_pass_1 = quad
	add_child(_wake_particles)


func _clear_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_model_root = null
	_lantern = null
	_wake_particles = null
	_label = null
	_col_shape = null
	_built_visuals = false


func sample_wave_buoyancy(world: Node, delta: float, time_sec: float = 0.0) -> void:
	if world == null or not world.has_method("get_ocean_wave_height"):
		return
	var def := get_tier_def(tier_id)
	var half_l: float = float(def.get("sample_length", 3.2))
	var half_w: float = float(def.get("sample_width", 1.8))
	var y_bias: float = float(def.get("buoyancy_y_offset", 0.2))
	var p: Vector3 = global_position if is_inside_tree() else position
	var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	var right := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))

	var bow_p := p + fwd * half_l
	var stern_p := p - fwd * half_l
	var port_p := p - right * half_w
	var stbd_p := p + right * half_w

	var h_bow: float = float(world.call("get_ocean_wave_height", bow_p.x, bow_p.z))
	var h_stern: float = float(world.call("get_ocean_wave_height", stern_p.x, stern_p.z))
	var h_port: float = float(world.call("get_ocean_wave_height", port_p.x, port_p.z))
	var h_stbd: float = float(world.call("get_ocean_wave_height", stbd_p.x, stbd_p.z))

	var target_y: float = (h_bow + h_stern + h_port + h_stbd) * 0.25 + y_bias
	var pitch_target: float = clampf(atan2(h_bow - h_stern, maxf(half_l * 2.0, 0.5)), -0.18, 0.18)
	var roll_target: float = clampf(atan2(h_port - h_stbd, maxf(half_w * 2.0, 0.5)), -0.18, 0.18)

	# Subtle idle swell bobbing so moored boats feel alive on the water.
	var t := time_sec if time_sec > 0.0 else float(world.get("wave_time")) if world.get("wave_time") != null else 0.0
	pitch_target += sin(t * 1.35 + _bob_phase) * 0.025
	roll_target += cos(t * 1.05 + _bob_phase) * 0.032

	var blend: float = clampf(delta * 6.0, 0.05, 0.35)
	if is_inside_tree():
		global_position.y = lerpf(global_position.y, target_y, blend)
	else:
		position.y = lerpf(position.y, target_y, blend)
	rotation.x = lerpf(rotation.x, pitch_target, blend)
	rotation.z = lerpf(rotation.z, roll_target, blend)


func step_sailing(delta: float, throttle: float, steer: float, boost_pressed: bool, world: Node) -> void:
	if burst_cooldown_timer > 0.0:
		burst_cooldown_timer = maxf(0.0, burst_cooldown_timer - delta)
	if burst_timer > 0.0:
		burst_timer = maxf(0.0, burst_timer - delta)
	if _wake_audio_cd > 0.0:
		_wake_audio_cd = maxf(0.0, _wake_audio_cd - delta)
	if _scrape_audio_cd > 0.0:
		_scrape_audio_cd = maxf(0.0, _scrape_audio_cd - delta)

	if boost_pressed and is_piloted:
		trigger_wind_burst()

	var def := get_tier_def(tier_id)
	var max_spd: float = get_effective_max_speed() * get_wind_speed_multiplier()
	if burst_timer > 0.0:
		max_spd += (get_effective_burst_distance() / BURST_DURATION) * 0.55
	var accel: float = float(def.get("accel", 8.0))
	var drag: float = float(def.get("drag", 2.0))
	var turn_rate: float = float(def.get("turn_rate", 1.5))

	if is_piloted and absf(throttle) > 0.01:
		var target_spd: float = throttle * max_spd
		if throttle < 0.0:
			target_spd = throttle * max_spd * 0.42
		current_speed = move_toward(current_speed, target_spd, accel * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, drag * delta)

	# Rudder authority scales with forward speed plus a gentle low-speed pivot.
	var speed_factor: float = clampf(absf(current_speed) / maxf(get_effective_max_speed() * 0.35, 1.0), 0.38, 1.0)
	var steer_dir: float = 1.0 if current_speed >= -0.25 else -1.0
	var target_ang: float = (-steer * steer_dir) * turn_rate * speed_factor if is_piloted else 0.0
	angular_velocity_y = lerpf(angular_velocity_y, target_ang, clampf(delta * 6.5, 0.05, 1.0))
	rotation.y += angular_velocity_y * delta

	var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	var cur_pos: Vector3 = global_position if is_inside_tree() else position
	var next_pos: Vector3 = cur_pos + fwd * (current_speed * delta)

	if world != null and world.has_method("get_terrain_height") and world.has_method("get_ocean_wave_height"):
		var ground_y: float = float(world.call("get_terrain_height", next_pos.x, next_pos.z))
		var sea_y: float = float(world.call("get_ocean_wave_height", next_pos.x, next_pos.z))
		if ground_y > sea_y + 0.25:
			# Prevent beaching into land geometry; soft rebound with scrape cue.
			var impact: float = absf(current_speed)
			current_speed = -signf(current_speed) * maxf(impact * 0.22, 0.6)
			if impact > 2.5 and _scrape_audio_cd <= 0.0:
				_scrape_audio_cd = 1.2
				_emit_sail_audio("footstep_wood", -3.0)
				hull_scraped.emit(impact)
		else:
			if is_inside_tree():
				global_position.x = next_pos.x
				global_position.z = next_pos.z
			else:
				position.x = next_pos.x
				position.z = next_pos.z
	else:
		if is_inside_tree():
			global_position.x = next_pos.x
			global_position.z = next_pos.z
		else:
			position.x = next_pos.x
			position.z = next_pos.z

	if world != null:
		sample_wave_buoyancy(world, delta)

	wake_active = absf(current_speed) > 2.0
	if _wake_particles != null and is_instance_valid(_wake_particles):
		_wake_particles.emitting = wake_active
	if wake_active and is_piloted and _wake_audio_cd <= 0.0:
		_wake_audio_cd = 1.65
		_emit_sail_audio("footstep_wood", -12.0)


func get_safe_disembark_position(world: Node) -> Vector3:
	var p: Vector3 = global_position if is_inside_tree() else position
	var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	var right := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
	if world != null and world.has_method("get_terrain_height") and world.has_method("get_ocean_wave_height"):
		for dist in [4.0, 7.0, 10.0]:
			for side in [right, -right, fwd, -fwd]:
				var cand: Vector3 = p + side * float(dist)
				var gh: float = float(world.call("get_terrain_height", cand.x, cand.z))
				var sy: float = float(world.call("get_ocean_wave_height", cand.x, cand.z))
				if gh > sy + 0.35:
					return Vector3(cand.x, gh + 1.1, cand.z)
	return p + right * 3.0 + Vector3(0.0, get_deck_height_offset() + 0.4, 0.0)


func _emit_sail_audio(cue: String, vol_db: float) -> void:
	if not is_inside_tree():
		return
	var am: Node = get_tree().root.get_node_or_null("AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", cue, vol_db, 0.08)
