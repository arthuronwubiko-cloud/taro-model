class_name WorldVfxPool
extends RefCounted

## Manages pooled shader slash-arc / shockwave quads, spark particles, and holographic pings for WorldManager.

const SLASH_ARC_SHADER := preload("res://assets/shaders/vfx_slash_arc.gdshader")
const MAX_SHADER_VFX_NODES := 16
const MAX_SHADER_VFX_NODES_8GB := 8

var _world: WorldManager
var _vfx_pool_root: Node3D = null
var _shader_vfx_quad: QuadMesh = null
var _shader_vfx_cursor: int = 0

func _init(world_ref: WorldManager) -> void:
	_world = world_ref

func ensure_shader_vfx_pool() -> void:
	if _world == null or not _world._shader_vfx_pool.is_empty():
		return
	_vfx_pool_root = Node3D.new()
	_vfx_pool_root.name = "PooledShaderVFX"
	_world.add_child(_vfx_pool_root)
	_world._vfx_pool_root = _vfx_pool_root
	_shader_vfx_quad = QuadMesh.new()
	_shader_vfx_quad.size = Vector2.ONE
	_world._shader_vfx_quad = _shader_vfx_quad
	var cap: int = MAX_SHADER_VFX_NODES_8GB if (_world.optimizer != null and _world.optimizer.is_8gb_hdd_profile_active) else MAX_SHADER_VFX_NODES
	for i in range(cap):
		var mi := MeshInstance3D.new()
		mi.name = "PooledShaderVFX_%d" % i
		mi.mesh = _shader_vfx_quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = SLASH_ARC_SHADER
		mi.material_override = mat
		mi.visible = false
		_vfx_pool_root.add_child(mi)
		_world._shader_vfx_pool.append({
			"node": mi,
			"mat": mat,
			"timer": 0.0,
			"duration": 0.20,
			"start_scale": 1.0,
			"end_scale": 1.0
		})

func acquire_shader_vfx_entry() -> Dictionary:
	ensure_shader_vfx_pool()
	for entry in _world._shader_vfx_pool:
		if float(entry["timer"]) <= 0.0:
			return entry
	var fallback: Dictionary = _world._shader_vfx_pool[_shader_vfx_cursor]
	_shader_vfx_cursor = (_shader_vfx_cursor + 1) % _world._shader_vfx_pool.size()
	return fallback

func update_active_vfx(delta: float) -> void:
	if _world == null:
		return
	if _world._active_shader_vfx_count > 0:
		var active_now := 0
		for entry in _world._shader_vfx_pool:
			var timer: float = float(entry["timer"])
			if timer <= 0.0:
				continue
			timer = maxf(0.0, timer - delta)
			entry["timer"] = timer
			var mi: MeshInstance3D = entry["node"] as MeshInstance3D
			var mat: ShaderMaterial = entry["mat"] as ShaderMaterial
			if timer <= 0.0:
				if is_instance_valid(mi):
					mi.visible = false
			else:
				active_now += 1
				var dur: float = maxf(float(entry["duration"]), 0.001)
				var progress: float = clampf(1.0 - (timer / dur), 0.0, 1.0)
				if mat != null:
					mat.set_shader_parameter("sweep_progress", clampf(progress * 1.15, 0.0, 1.0))
					mat.set_shader_parameter("dissolve_amount", clampf((progress - 0.28) / 0.72, 0.0, 1.0))
				if is_instance_valid(mi):
					var s: float = lerpf(float(entry["start_scale"]), float(entry["end_scale"]), progress)
					mi.scale = Vector3.ONE * s
		_world._active_shader_vfx_count = active_now

	for i in range(_world._spark_particles.size() - 1, -1, -1):
		var sp: Dictionary = _world._spark_particles[i]
		var mi: MeshInstance3D = sp["node"] as MeshInstance3D
		var t_rem: float = float(sp["timer"]) - delta
		if t_rem <= 0.0 or not is_instance_valid(mi) or not mi.visible:
			_world._spark_particles.remove_at(i)
			continue
		sp["timer"] = t_rem
		var vel: Vector3 = sp["vel"] as Vector3
		vel.y -= 9.5 * delta
		sp["vel"] = vel
		if mi.is_inside_tree():
			mi.global_position += vel * delta
		else:
			mi.position += vel * delta

static func align_basis_to_normal(normal: Vector3) -> Basis:
	var up: Vector3 = normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.92 else Vector3.UP
	var x_axis: Vector3 = ref.cross(up).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis)

func spawn_vfx_burst(
	world_pos: Vector3,
	tint: Color,
	radius: float = 0.65,
	is_major: bool = false,
	contact_normal: Vector3 = Vector3.UP,
	include_extras: bool = true
) -> void:
	if _world == null or _world.optimizer == null:
		return
	var settings_sys: SettingsSystem = _world.settings_system
	if settings_sys and not settings_sys.should_spawn_vfx(is_major):
		return
	var fx_scale: float = settings_sys.get_vfx_scale_multiplier() if settings_sys else 1.0
	var fx_emit: float = settings_sys.get_vfx_emission_multiplier() if settings_sys else 2.2
	if fx_scale <= 0.01 or fx_emit <= 0.01:
		return
	_world.optimizer.activate_pooled_vfx(world_pos, tint, radius * fx_scale, fx_emit, 0.24 if is_major else 0.18)
	if is_major and include_extras and (settings_sys == null or settings_sys.effects_mode != "Low Spark"):
		spawn_directional_sparks(world_pos, contact_normal, tint, Color(0.918, 0.878, 0.800, 0.92), 3, clampf(radius * 0.26, 0.18, 0.42), 6.0, true)
		spawn_shockwave_ring(world_pos, tint, maxf(1.25, radius * 1.45), 0.26, contact_normal)

func spawn_directional_sparks(
	world_pos: Vector3,
	dir_normal: Vector3,
	primary_tint: Color,
	secondary_tint: Color,
	count: int = 4,
	radius: float = 0.34,
	speed: float = 7.2,
	is_major: bool = false
) -> void:
	if _world == null or _world.optimizer == null:
		return
	var settings_sys: SettingsSystem = _world.settings_system
	if settings_sys and not settings_sys.should_spawn_vfx(is_major):
		return
	var fx_scale: float = settings_sys.get_vfx_scale_multiplier() if settings_sys else 1.0
	var fx_emit: float = settings_sys.get_vfx_emission_multiplier() if settings_sys else 2.2
	if fx_scale <= 0.01 or fx_emit <= 0.01:
		return
	var low_profile: bool = _world.optimizer.is_8gb_hdd_profile_active or (settings_sys != null and (settings_sys.effects_mode == "Low Spark" or settings_sys.particles_mode in ["Decreased", "Minimal"]))
	var max_sparks: int = 4 if low_profile else 8
	var spawn_count: int = mini(maxi(count, 1), max_sparks)
	var n: Vector3 = dir_normal.normalized() if dir_normal.length_squared() > 0.0001 else Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(n.y) > 0.92 else Vector3.UP
	var tangent: Vector3 = ref.cross(n).normalized()
	var bitangent: Vector3 = n.cross(tangent).normalized()
	var motion_mult: float = 0.35 if (settings_sys != null and settings_sys.reduced_motion) else 1.0
	for k in range(spawn_count):
		var angle: float = float(k) * 2.39996 + randf_range(-0.25, 0.25)
		var spread: float = randf_range(0.35, 0.85)
		var vel_dir: Vector3 = (n * (1.0 - spread * 0.45) + (tangent * cos(angle) + bitangent * sin(angle)) * spread).normalized()
		var sp_col: Color = primary_tint if k % 2 == 0 else secondary_tint
		var sp_radius: float = clampf(radius * fx_scale * randf_range(0.75, 1.15), 0.12, 0.65)
		var sp_emit: float = maxf(fx_emit, 1.18) if fx_emit >= 1.0 else fx_emit
		var marker: MeshInstance3D = _world.optimizer.activate_pooled_vfx(world_pos + vel_dir * 0.14, sp_col, sp_radius, sp_emit, 0.22)
		if marker != null:
			_world._spark_particles.append({
				"node": marker,
				"vel": vel_dir * speed * motion_mult * randf_range(0.72, 1.22),
				"timer": 0.22
			})
			if _world._spark_particles.size() > LowSpecMemoryAndHDDOptimizer.MAX_POOLED_VFX_NODES:
				_world._spark_particles.pop_front()

func spawn_slash_arc_vfx(
	origin: Vector3,
	basis_rot: Basis,
	core_col: Color,
	trail_col: Color,
	arc_radius: float = 2.0,
	thickness: float = 0.28,
	arc_angle_rad: float = 2.45,
	duration: float = 0.18,
	flip_sweep: bool = false,
	hdr_glow: float = 2.2
) -> void:
	if _world == null:
		return
	var settings_sys: SettingsSystem = _world.settings_system
	if settings_sys and not settings_sys.should_spawn_vfx(true):
		return
	var fx_scale: float = settings_sys.get_vfx_scale_multiplier() if settings_sys else 1.0
	var fx_emit: float = settings_sys.get_vfx_emission_multiplier() if settings_sys else 2.2
	if fx_scale <= 0.01 or fx_emit <= 0.01:
		return
	var entry: Dictionary = acquire_shader_vfx_entry()
	var mi: MeshInstance3D = entry["node"] as MeshInstance3D
	var mat: ShaderMaterial = entry["mat"] as ShaderMaterial
	if not is_instance_valid(mi) or mat == null:
		return
	var eff_dur: float = maxf(0.08, duration)
	var min_glow: float = 1.18 if fx_emit >= 1.0 else 0.72
	var eff_glow: float = clampf(hdr_glow * (fx_emit / 2.2), min_glow, 4.5)
	var is_low_spark: bool = settings_sys != null and settings_sys.effects_mode == "Low Spark"
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("trail_color", trail_col)
	mat.set_shader_parameter("hdr_glow", eff_glow)
	mat.set_shader_parameter("sweep_progress", 0.05)
	mat.set_shader_parameter("dissolve_amount", 0.0)
	mat.set_shader_parameter("arc_thickness", clampf(thickness, 0.08, 0.78))
	mat.set_shader_parameter("arc_angle_rad", clampf(arc_angle_rad, 0.6, 5.8))
	mat.set_shader_parameter("ring_mode", 0.0)
	mat.set_shader_parameter("flip_sweep", 1.0 if flip_sweep else 0.0)
	mat.set_shader_parameter("opacity", 0.90)
	mat.set_shader_parameter("low_spark_mode", 1.0 if is_low_spark else 0.0)

	var quad_basis: Basis = basis_rot.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5)
	if mi.is_inside_tree():
		mi.global_transform = Transform3D(quad_basis, origin)
	else:
		mi.transform = Transform3D(quad_basis, origin)
	var start_s: float = maxf(0.45, arc_radius * fx_scale * 0.90)
	var end_s: float = maxf(start_s, arc_radius * fx_scale * 1.22)
	mi.scale = Vector3.ONE * start_s
	mi.visible = true
	entry["duration"] = eff_dur
	entry["timer"] = eff_dur
	entry["start_scale"] = start_s
	entry["end_scale"] = end_s
	_world._active_shader_vfx_count += 1

func spawn_shockwave_ring(
	world_pos: Vector3,
	tint: Color,
	max_radius: float = 2.6,
	duration: float = 0.26,
	normal: Vector3 = Vector3.UP,
	core_col: Color = Color(0.918, 0.878, 0.800),
	hdr_glow: float = 2.3
) -> void:
	if _world == null:
		return
	var settings_sys: SettingsSystem = _world.settings_system
	if settings_sys and not settings_sys.should_spawn_vfx(true):
		return
	var fx_scale: float = settings_sys.get_vfx_scale_multiplier() if settings_sys else 1.0
	var fx_emit: float = settings_sys.get_vfx_emission_multiplier() if settings_sys else 2.2
	if fx_scale <= 0.01 or fx_emit <= 0.01:
		return
	var entry: Dictionary = acquire_shader_vfx_entry()
	var mi: MeshInstance3D = entry["node"] as MeshInstance3D
	var mat: ShaderMaterial = entry["mat"] as ShaderMaterial
	if not is_instance_valid(mi) or mat == null:
		return
	var eff_dur: float = maxf(0.10, duration)
	var min_glow: float = 1.18 if fx_emit >= 1.0 else 0.72
	var eff_glow: float = clampf(hdr_glow * (fx_emit / 2.2), min_glow, 4.5)
	var is_low_spark: bool = settings_sys != null and settings_sys.effects_mode == "Low Spark"
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("trail_color", tint)
	mat.set_shader_parameter("hdr_glow", eff_glow)
	mat.set_shader_parameter("sweep_progress", 0.06)
	mat.set_shader_parameter("dissolve_amount", 0.0)
	mat.set_shader_parameter("arc_thickness", 0.26)
	mat.set_shader_parameter("arc_angle_rad", 6.28)
	mat.set_shader_parameter("ring_mode", 1.0)
	mat.set_shader_parameter("flip_sweep", 0.0)
	mat.set_shader_parameter("opacity", 0.86)
	mat.set_shader_parameter("low_spark_mode", 1.0 if is_low_spark else 0.0)

	var ring_basis: Basis = align_basis_to_normal(normal) * Basis(Vector3.RIGHT, -PI * 0.5)
	if mi.is_inside_tree():
		mi.global_transform = Transform3D(ring_basis, world_pos)
	else:
		mi.transform = Transform3D(ring_basis, world_pos)
	var start_s: float = maxf(0.40, max_radius * 0.45 * fx_scale)
	var end_s: float = maxf(0.85, max_radius * 1.90 * fx_scale)
	mi.scale = Vector3.ONE * start_s
	mi.visible = true
	entry["duration"] = eff_dur
	entry["timer"] = eff_dur
	entry["start_scale"] = start_s
	entry["end_scale"] = end_s
	_world._active_shader_vfx_count += 1

func spawn_holographic_ping(world_pos: Vector3, label_text: String = "PING") -> void:
	if _world == null:
		return
	var marker := Node3D.new()
	marker.position = world_pos + Vector3(0, 0.2, 0)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.25
	cyl.height = 14.0
	beam.mesh = cyl
	beam.position.y = 7.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.9, 1.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.92, 1.0)
	mat.emission_energy_multiplier = 2.0
	beam.material_override = mat
	marker.add_child(beam)

	var lbl: Label3D = BillboardLabelHelper.create_label(label_text, Vector3(0.0, 4.2, 0.0), "ping", Color(0.5, 0.98, 1.0))
	marker.add_child(lbl)

	_world.add_child(marker)
	_world.active_pings.append({"node": marker, "pos": world_pos, "label": label_text})
	if _world.active_pings.size() > 6:
		var old: Dictionary = _world.active_pings.pop_front()
		if is_instance_valid(old["node"]):
			if _world != null and _world.has_method("_clear_meshes_recursive"):
				_world._clear_meshes_recursive(old["node"] as Node)
			(old["node"] as Node).queue_free()
	if _world.is_inside_tree():
		BillboardLabelHelper.update_visibility_budget(_world._get_label_camera_pos(), _world._is_cutscene_or_creator_active(), _world.get_tree())
