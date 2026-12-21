class_name WorldWeatherFx
extends RefCounted

## Manages weather particle budgets, precipitation/wind emitter nodes, and weather terrain surface states.

var _world: WorldManager

func _init(world_ref: WorldManager) -> void:
	_world = world_ref

func compute_weather_particle_budget(base_count: int) -> int:
	if base_count <= 0:
		return 0
	var scale: float = 1.0
	var settings_sys: SettingsSystem = _world.settings_system if _world != null else null
	if settings_sys != null:
		match settings_sys.particles_mode:
			"Off":
				return 0
			"Minimal":
				scale *= 0.25
			"Decreased":
				scale *= 0.55
			_:
				scale *= 1.0
		if settings_sys.power_mode == "Low Power Mode":
			scale *= 0.55
		if settings_sys.reduced_motion:
			scale *= 0.50
	if _world != null and _world.optimizer != null and _world.optimizer.is_8gb_hdd_profile_active:
		scale *= 0.45
	return clampi(int(round(float(base_count) * scale)), mini(6, base_count), base_count)

func get_weather_particle_budget() -> Dictionary:
	if _world == null or _world.weather_system == null:
		return {"precip": 0, "wind": 0, "precip_active": false, "wind_active": false}
	var atmos: Dictionary = _world.weather_system.get_atmosphere_state()
	var kind: String = String(atmos.get("precip_kind", "none"))
	var intensity: float = clampf(float(atmos.get("precip_intensity", 0.0)), 0.0, 1.0)
	var wind_vec: Vector3 = atmos.get("wind_vector", Vector3.ZERO) as Vector3
	var precip_base: int = 0
	match kind:
		"rain": precip_base = 140
		"blood_rain": precip_base = 160
		"snow": precip_base = 120
		"ash": precip_base = 135
		"astral": precip_base = 125
		_: precip_base = 0
	var precip_budget: int = compute_weather_particle_budget(int(round(float(precip_base) * intensity)))
	var wind_base: int = 56 if (wind_vec.length() >= 10.0 or kind in ["wind", "blood_rain", "ash", "astral"]) else 0
	var wind_budget: int = compute_weather_particle_budget(wind_base)
	return {
		"precip": precip_budget,
		"wind": wind_budget,
		"precip_active": precip_budget > 0,
		"wind_active": wind_budget > 0
	}

func ensure_weather_particle_nodes() -> void:
	if _world == null:
		return
	if _world._weather_fx_root != null and is_instance_valid(_world._weather_fx_root):
		return
	var root := Node3D.new()
	root.name = "WeatherAtmosphereFX"
	_world.add_child(root)
	_world._weather_fx_root = root

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var soft_tex := GradientTexture2D.new()
	soft_tex.width = 32
	soft_tex.height = 32
	soft_tex.gradient = grad
	soft_tex.fill = GradientTexture2D.FILL_RADIAL
	soft_tex.fill_from = Vector2(0.5, 0.5)
	soft_tex.fill_to = Vector2(0.5, 1.0)
	_world._precip_soft_tex = soft_tex

	_world._precip_streak_mat = _make_particle_mat(null)
	_world._precip_flake_mat = _make_particle_mat(soft_tex)
	_world._wind_streak_mat = _make_particle_mat(null)

	_world._precip_streak_mesh = _make_particle_quad(Vector2(0.045, 0.72), _world._precip_streak_mat)
	_world._precip_flake_mesh = _make_particle_quad(Vector2(0.16, 0.16), _world._precip_flake_mat)
	_world._wind_streak_mesh = _make_particle_quad(Vector2(0.68, 0.045), _world._wind_streak_mat)

	var precip := CPUParticles3D.new()
	precip.name = "WeatherPrecipParticles"
	precip.local_coords = false
	precip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	precip.emission_box_extents = Vector3(16.0, 2.5, 16.0)
	precip.position = Vector3(0.0, 11.0, 0.0)
	precip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	precip.visibility_range_end = 48.0
	precip.mesh = _world._precip_streak_mesh
	precip.material_override = _world._precip_streak_mat
	precip.amount = 16
	precip.emitting = false
	precip.visible = false
	root.add_child(precip)
	_world._precip_particles = precip

	var wind := CPUParticles3D.new()
	wind.name = "WeatherWindParticles"
	wind.local_coords = false
	wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind.emission_box_extents = Vector3(14.0, 4.0, 14.0)
	wind.position = Vector3(0.0, 3.0, 0.0)
	wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind.visibility_range_end = 48.0
	wind.mesh = _world._wind_streak_mesh
	wind.material_override = _world._wind_streak_mat
	wind.amount = 12
	wind.emitting = false
	wind.visible = false
	root.add_child(wind)
	_world._wind_particles = wind

func _make_particle_mat(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	if tex != null:
		mat.albedo_texture = tex
	return mat

func _make_particle_quad(sz: Vector2, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = sz
	q.material = mat
	return q

func resolve_weather_anchor_position() -> Vector3:
	if _world == null:
		return Vector3.ZERO
	if _world.is_inside_tree() and _world.get_viewport() != null:
		var cam: Camera3D = _world.get_viewport().get_camera_3d()
		if cam != null and is_instance_valid(cam):
			var fwd: Vector3 = -cam.global_transform.basis.z
			fwd.y = 0.0
			if fwd.length_squared() > 0.001:
				fwd = fwd.normalized()
			return cam.global_position + fwd * 8.0
	if _world.weather_system != null and _world.weather_system.player != null and is_instance_valid(_world.weather_system.player):
		var ply: PlayerController = _world.weather_system.player
		return ply.global_position if ply.is_inside_tree() else ply.position
	return Vector3.ZERO

func update_weather_particles(_delta: float) -> void:
	if _world == null:
		return
	if _world.weather_system == null:
		_disable_emitters()
		return

	ensure_weather_particle_nodes()
	var anchor: Vector3 = resolve_weather_anchor_position()
	if _world._weather_fx_root.is_inside_tree():
		_world._weather_fx_root.global_position = anchor
	else:
		_world._weather_fx_root.position = anchor

	var atmos: Dictionary = _world.weather_system.get_atmosphere_state()
	var kind: String = String(atmos.get("precip_kind", "none"))
	var wind_vec: Vector3 = atmos.get("wind_vector", Vector3.ZERO) as Vector3
	var budgets: Dictionary = get_weather_particle_budget()
	var precip_budget: int = int(budgets.get("precip", 0))
	var wind_budget: int = int(budgets.get("wind", 0))
	var reduced_motion_on: bool = _world.settings_system != null and _world.settings_system.reduced_motion
	var speed_mult: float = 0.55 if reduced_motion_on else 1.0

	_update_precip_emitter(kind, wind_vec, precip_budget, reduced_motion_on, speed_mult)
	_update_wind_emitter(kind, wind_vec, wind_budget, reduced_motion_on)

func _disable_emitters() -> void:
	if _world._precip_particles != null and is_instance_valid(_world._precip_particles):
		_world._precip_particles.emitting = false
		_world._precip_particles.visible = false
	if _world._wind_particles != null and is_instance_valid(_world._wind_particles):
		_world._wind_particles.emitting = false
		_world._wind_particles.visible = false

func _update_precip_emitter(kind: String, wind_vec: Vector3, precip_budget: int, reduced_motion_on: bool, speed_mult: float) -> void:
	var pp: CPUParticles3D = _world._precip_particles
	if pp == null or not is_instance_valid(pp):
		return
	pp.speed_scale = 0.0 if _world.is_paused else 1.0
	if precip_budget <= 0:
		pp.emitting = false
		pp.visible = false
		return
	if pp.amount != precip_budget:
		pp.amount = precip_budget
	var use_flake: bool = kind in ["snow", "ash", "astral"]
	var target_mesh: Mesh = _world._precip_flake_mesh if use_flake else _world._precip_streak_mesh
	var target_mat: Material = _world._precip_flake_mat if use_flake else _world._precip_streak_mat
	if pp.mesh != target_mesh:
		pp.mesh = target_mesh
	if pp.material_override != target_mat:
		pp.material_override = target_mat
	_apply_precip_style(pp, kind, wind_vec, reduced_motion_on, speed_mult)
	pp.visible = true
	pp.emitting = _world.is_inside_tree() and pp.is_inside_tree()

func _apply_precip_style(pp: CPUParticles3D, kind: String, wind_vec: Vector3, reduced_motion_on: bool, speed_mult: float) -> void:
	match kind:
		"rain":
			pp.color = Color(0.68, 0.80, 0.94, 0.58)
			pp.lifetime = 0.95
			pp.direction = Vector3(wind_vec.x * 0.25, -1.0, wind_vec.z * 0.25).normalized()
			pp.spread = 4.0 if reduced_motion_on else 10.0
			pp.gravity = Vector3(wind_vec.x * 0.45, -24.0, wind_vec.z * 0.45) * speed_mult
			pp.initial_velocity_min = 10.0 * speed_mult
			pp.initial_velocity_max = 15.0 * speed_mult
			pp.scale_amount_min = 0.80
			pp.scale_amount_max = 1.25
		"blood_rain":
			pp.color = Color(0.86, 0.20, 0.28, 0.72)
			pp.lifetime = 0.85
			pp.direction = Vector3(wind_vec.x * 0.35, -1.0, wind_vec.z * 0.35).normalized()
			pp.spread = 5.0 if reduced_motion_on else 14.0
			pp.gravity = Vector3(wind_vec.x * 0.60, -28.0, wind_vec.z * 0.60) * speed_mult
			pp.initial_velocity_min = 12.0 * speed_mult
			pp.initial_velocity_max = 18.0 * speed_mult
			pp.scale_amount_min = 0.90
			pp.scale_amount_max = 1.40
		"snow":
			pp.color = Color(0.92, 0.96, 1.0, 0.82)
			pp.lifetime = 3.2
			pp.direction = Vector3(wind_vec.x * 0.20, -1.0, wind_vec.z * 0.20).normalized()
			pp.spread = 8.0 if reduced_motion_on else 24.0
			pp.gravity = Vector3(wind_vec.x * 0.35, -3.2, wind_vec.z * 0.35) * speed_mult
			pp.initial_velocity_min = 1.8 * speed_mult
			pp.initial_velocity_max = 3.6 * speed_mult
			pp.scale_amount_min = 0.65
			pp.scale_amount_max = 1.35
		"ash":
			pp.color = Color(0.86, 0.48, 0.28, 0.78)
			pp.lifetime = 2.6
			pp.direction = Vector3(wind_vec.x * 0.32, -0.85, wind_vec.z * 0.32).normalized()
			pp.spread = 8.0 if reduced_motion_on else 28.0
			pp.gravity = Vector3(wind_vec.x * 0.55, -4.5, wind_vec.z * 0.55) * speed_mult
			pp.initial_velocity_min = 2.6 * speed_mult
			pp.initial_velocity_max = 5.2 * speed_mult
			pp.scale_amount_min = 0.60
			pp.scale_amount_max = 1.40
		"astral":
			pp.color = Color(0.66, 0.46, 1.0, 0.86)
			pp.lifetime = 3.8
			pp.direction = Vector3(wind_vec.x * 0.28, -0.75, wind_vec.z * 0.28).normalized()
			pp.spread = 10.0 if reduced_motion_on else 34.0
			pp.gravity = Vector3(wind_vec.x * 0.40, -1.8, wind_vec.z * 0.40) * speed_mult
			pp.initial_velocity_min = 2.0 * speed_mult
			pp.initial_velocity_max = 4.6 * speed_mult
			pp.scale_amount_min = 0.70
			pp.scale_amount_max = 1.50

func _update_wind_emitter(kind: String, wind_vec: Vector3, wind_budget: int, reduced_motion_on: bool) -> void:
	var wp: CPUParticles3D = _world._wind_particles
	if wp == null or not is_instance_valid(wp):
		return
	wp.speed_scale = 0.0 if _world.is_paused else 1.0
	if wind_budget <= 0 or wind_vec.length_squared() < 0.01:
		wp.emitting = false
		wp.visible = false
		return
	if wp.amount != wind_budget:
		wp.amount = wind_budget
	var wdir: Vector3 = wind_vec.normalized()
	var wmag: float = wind_vec.length()
	wp.direction = wdir
	wp.spread = 4.0 if reduced_motion_on else 12.0
	wp.gravity = Vector3(0.0, -0.35, 0.0)
	wp.initial_velocity_min = wmag * (0.45 if reduced_motion_on else 0.85)
	wp.initial_velocity_max = wmag * (0.65 if reduced_motion_on else 1.25)
	wp.lifetime = 1.15
	wp.scale_amount_min = 0.8
	wp.scale_amount_max = 1.4
	match kind:
		"blood_rain":
			wp.color = Color(0.86, 0.24, 0.32, 0.52)
		"ash":
			wp.color = Color(0.92, 0.58, 0.34, 0.56)
		"astral":
			wp.color = Color(0.62, 0.40, 0.98, 0.62)
		_:
			wp.color = Color(0.82, 0.78, 0.68, 0.48)
	wp.visible = true
	wp.emitting = _world.is_inside_tree() and wp.is_inside_tree()

func apply_weather_surface_state(wetness: float, snow_cover: float) -> void:
	if _world == null:
		return
	if _world._biome_terrain_mats.is_empty():
		_world._ensure_shared_chunk_resources()
	var w: float = clampf(wetness, 0.0, 1.0)
	var s: float = clampf(snow_cover, 0.0, 1.0)
	_world._weather_wetness = w
	_world._weather_snow_cover = s

	var snow_albedo_tex: Texture2D = _world._load_terrain_texture("%s/terrain_snow_albedo.png" % WorldManager.TERRAIN_TEXTURE_ROOT)
	var snow_normal_tex: Texture2D = _world._load_terrain_texture("%s/terrain_snow_normal.png" % WorldManager.TERRAIN_TEXTURE_ROOT)
	var snow_orm_tex: Texture2D = _world._load_terrain_texture("%s/terrain_snow_orm.png" % WorldManager.TERRAIN_TEXTURE_ROOT)
	var snow_tint := Color(0.76, 0.82, 0.88)
	var frost_dict: Dictionary = WorldManager.BIOME_TERRAIN_PROFILES.get("Frostpeak Tundra", {}) as Dictionary
	var frost_profile: BiomeTerrainProfile = BiomeTerrainProfile.from_dict(frost_dict)
	var snow_orm_r: float = maxf(frost_profile.orm_r, 0.08)

	for bname_var in _world._biome_terrain_mats.keys():
		var bname: String = String(bname_var)
		var bm: StandardMaterial3D = _world._biome_terrain_mats[bname] as StandardMaterial3D
		if bm == null or not _world._biome_terrain_base_state.has(bname):
			continue
		var base: Dictionary = _world._biome_terrain_base_state[bname] as Dictionary
		var base_col: Color = base["albedo_color"] as Color
		var base_target_rough: float = float(base["target_roughness"])
		var base_spec: float = float(base["specular"])
		var base_metallic: float = float(base["metallic"])
		var base_norm_scale: float = float(base["normal_scale"])
		var base_detail_albedo: Texture2D = base.get("detail_albedo", null) as Texture2D
		var base_detail_normal: Texture2D = base.get("detail_normal", null) as Texture2D
		var base_orm_tex: Texture2D = base.get("orm_tex", null) as Texture2D
		var base_orm_r: float = float(base["orm_r"])

		var wet_col: Color = _world._clamp_terrain_albedo(base_col.darkened(0.26 * w))
		bm.albedo_color = _world._clamp_terrain_albedo(wet_col.lerp(snow_tint, s * 0.84))

		var wet_spec: float = lerpf(base_spec, 0.86, w)
		bm.metallic_specular = lerpf(wet_spec, 0.56, s * 0.75)
		bm.metallic = lerpf(base_metallic, 0.02, s * 0.90)

		var wet_norm: float = lerpf(base_norm_scale, base_norm_scale * 0.90, w)
		bm.normal_scale = lerpf(wet_norm, 0.34, s * 0.80)

		var use_snow_detail: bool = (s >= 0.50 and snow_albedo_tex != null and snow_normal_tex != null)
		var active_orm_tex: Texture2D = snow_orm_tex if (use_snow_detail and snow_orm_tex != null) else base_orm_tex
		var active_orm_r: float = snow_orm_r if (use_snow_detail and snow_orm_tex != null) else base_orm_r

		bm.detail_albedo = snow_albedo_tex if use_snow_detail else base_detail_albedo
		bm.detail_normal = snow_normal_tex if use_snow_detail else base_detail_normal
		bm.detail_enabled = (bm.detail_albedo != null or bm.detail_normal != null)

		var wet_target_rough: float = lerpf(base_target_rough, minf(base_target_rough, 0.22), w)
		var eff_target_rough: float = lerpf(wet_target_rough, 0.48, s)
		if active_orm_tex != null:
			bm.ao_texture = active_orm_tex
			bm.roughness_texture = active_orm_tex
			if bm.metallic_texture != null:
				bm.metallic_texture = active_orm_tex
			bm.roughness = clampf(eff_target_rough / maxf(active_orm_r, 0.08), 0.05, 1.0)
		else:
			bm.roughness = clampf(eff_target_rough, 0.05, 1.0)

	var storm_dark: float = clampf(w * 0.25, 0.0, 0.45)
	if _world._terrain_shader_mat != null:
		_world._terrain_shader_mat.set_shader_parameter("weather_wetness", w)
		_world._terrain_shader_mat.set_shader_parameter("weather_snow_cover", s)
		_world._terrain_shader_mat.set_shader_parameter("storm_darkening", storm_dark)
	for bname_var in _world._biome_terrain_shader_mats.keys():
		var sm: ShaderMaterial = _world._biome_terrain_shader_mats[bname_var] as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("weather_wetness", w)
			sm.set_shader_parameter("weather_snow_cover", s)
			sm.set_shader_parameter("storm_darkening", storm_dark)
