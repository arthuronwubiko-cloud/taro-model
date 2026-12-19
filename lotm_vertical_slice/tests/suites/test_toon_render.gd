extends TarosTestSuite

const ToonLib := preload("res://scripts/rendering/toon_material_library.gd")


func suite_name() -> String:
	return "toon_render"


func after_each() -> void:
	ToonLib.set_quality_profile("balanced")


func _make_box_mesh_node(node_name: String, mat: Material = null) -> MeshInstance3D:
	var mi: MeshInstance3D = track_node(MeshInstance3D.new()) as MeshInstance3D
	mi.name = node_name
	mi.mesh = BoxMesh.new()
	if mat != null:
		mi.material_override = mat
	return mi


func test_all_presets_create_valid_toon_materials_and_cache() -> void:
	ToonLib.clear_cache()
	ToonLib.set_quality_profile("balanced")
	var presets: PackedStringArray = ToonLib.get_supported_presets()
	assert_gt(presets.size(), 15, "exposes full preset library")

	for p in ["skin", "face", "hair", "eye", "cloth", "leather", "metal", "creature", "scales", "fur", "bone", "building", "stone", "wood", "prop", "foliage", "bark", "crystal", "emissive", "portal"]:
		var mat: ShaderMaterial = ToonLib.create_material(p)
		assert_not_null(mat, "create_material('%s') returns ShaderMaterial" % p)
		assert_not_null(mat.shader, "preset '%s' has non-null shader" % p)

	var c1: ShaderMaterial = ToonLib.create_material("cloth", {"albedo_color": Color(0.4, 0.5, 0.8)})
	var c2: ShaderMaterial = ToonLib.create_material("cloth", {"albedo_color": Color(0.4, 0.5, 0.8)})
	assert_eq(c1, c2, "identical untextured preset calls reuse cached ShaderMaterial")


func test_character_auto_detection_headgear_and_skin_texture_preservation() -> void:
	var char_root: Node3D = track_child(Node3D.new()) as Node3D
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var atlas_mat := StandardMaterial3D.new()
	atlas_mat.albedo_texture = tex
	atlas_mat.albedo_color = Color.WHITE

	var m_body := _make_box_mesh_node("body", atlas_mat)
	var m_hair := _make_box_mesh_node("hair_main", atlas_mat)
	var m_eye := _make_box_mesh_node("face_eye_iris", atlas_mat)
	var m_hood := _make_box_mesh_node("Female_Ranger_Head_Hood", atlas_mat)
	var m_crown := _make_box_mesh_node("Male_Noble_Head_Crown", atlas_mat)
	var m_cuirass := _make_box_mesh_node("outfit_cuirass", atlas_mat)
	for child_mi in [m_body, m_hair, m_eye, m_hood, m_crown, m_cuirass]:
		char_root.add_child(child_mi)

	ToonLib.apply_character_toon(char_root, {
		"skin_color": Color(0.84, 0.62, 0.50),
		"hair_color": Color(0.22, 0.34, 0.78),
	})

	var sm_body := m_body.get_surface_override_material(0) as ShaderMaterial
	var sm_hair := m_hair.get_surface_override_material(0) as ShaderMaterial
	var sm_eye := m_eye.get_surface_override_material(0) as ShaderMaterial
	var sm_hood := m_hood.get_surface_override_material(0) as ShaderMaterial
	var sm_crown := m_crown.get_surface_override_material(0) as ShaderMaterial
	var sm_cuirass := m_cuirass.get_surface_override_material(0) as ShaderMaterial

	assert_not_null(sm_body, "body gets ShaderMaterial")
	assert_eq(sm_body.get_meta("toon_preset", ""), "skin", "body resolves to skin preset")
	assert_not_null(sm_body.get_shader_parameter("albedo_tex"), "skin color override preserves painted atlas texture")
	assert_not_null(sm_body.next_pass, "skin gets outline next_pass")

	assert_eq(sm_hair.get_meta("toon_preset", ""), "hair", "hair_main resolves to hair preset")
	assert_gt(float(sm_hair.get_shader_parameter("hair_specular_strength")), 0.4, "hair preset enables angel-ring specular")

	assert_eq(sm_eye.get_meta("toon_preset", ""), "eye", "face_eye_iris resolves to eye preset")
	assert_null(sm_eye.next_pass, "eye preset disables outline pass")

	assert_eq(sm_hood.get_meta("toon_preset", ""), "cloth", "Female_Ranger_Head_Hood resolves to cloth, not face")
	assert_eq(sm_crown.get_meta("toon_preset", ""), "metal", "Male_Noble_Head_Crown resolves to metal, not face")
	assert_eq(sm_cuirass.get_meta("toon_preset", ""), "metal", "outfit_cuirass resolves to metal")


func test_quality_profile_scales_8gb_low_power_outlines_and_wind() -> void:
	ToonLib.set_quality_profile("balanced")
	var cloth_mat: ShaderMaterial = ToonLib.create_material("cloth", {"albedo_color": Color(0.3, 0.4, 0.7)})
	var leaf_mat: ShaderMaterial = ToonLib.create_material("foliage", {"albedo_color": Color(0.25, 0.65, 0.30)})
	var outline_pass := cloth_mat.next_pass as ShaderMaterial
	assert_not_null(outline_pass, "balanced profile attaches outline next_pass")
	assert_gt(float(outline_pass.get_shader_parameter("outline_width")), 0.001, "balanced profile has non-zero outline width")
	assert_gt(float(leaf_mat.get_shader_parameter("wind_sway_strength")), 0.001, "balanced profile enables subtle foliage wind")

	ToonLib.set_quality_profile("low_power")
	var prof := ToonLib.get_quality_profile()
	assert_false(bool(prof["outlines_enabled"]), "low_power disables outlines")
	assert_approx(float(outline_pass.get_shader_parameter("outline_width")), 0.0, 0.00001, "live outline material scales to 0 on low_power")
	assert_approx(float(leaf_mat.get_shader_parameter("wind_sway_strength")), 0.0, 0.00001, "live foliage wind disables on low_power")

	ToonLib.set_quality_profile("high")
	assert_true(bool(ToonLib.get_quality_profile()["outlines_enabled"]), "high profile re-enables outlines")
	assert_gt(float(outline_pass.get_shader_parameter("outline_width")), 0.001, "high profile restores live outline width")


func test_environment_preset_and_weapon_rarity_and_headless_safety() -> void:
	var env := Environment.new()
	ToonLib.apply_environment_preset(env, "balanced")
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES, "uses ACES tonemapping to avoid blown-out whites")
	assert_true(env.adjustment_enabled and env.adjustment_saturation > 1.05, "enables vibrant stylized saturation")
	assert_true(env.glow_enabled and env.glow_hdr_threshold >= 1.2, "glow threshold guards normal lit surfaces from white bloom")
	assert_false(env.ssao_enabled, "SSAO disabled in gl_compatibility/headless")

	ToonLib.apply_environment_preset(env, "low_power")
	assert_false(env.glow_enabled, "low_power disables glow")

	var wpn := track_child(Node3D.new()) as Node3D
	var blade := _make_box_mesh_node("blade")
	var gem := _make_box_mesh_node("mana_gem")
	wpn.add_child(blade)
	wpn.add_child(gem)
	ToonLib.apply_weapon_toon(wpn, 3)
	var gem_mat := gem.get_surface_override_material(0) as ShaderMaterial
	assert_not_null(gem_mat, "weapon gem gets ShaderMaterial")
	assert_gt(float(gem_mat.get_shader_parameter("emission_energy")), 0.5, "legendary rarity adds gem/trim emission")

	var portal_mi := _make_box_mesh_node("waygate_disc")
	ToonLib.apply_to(portal_mi, "auto")
	var portal_mat := portal_mi.get_surface_override_material(0) as ShaderMaterial
	assert_eq(portal_mat.shader, ToonLib.PORTAL_SHADER, "waygate_disc uses bloom-safe anime portal shader")

	# Null mesh safety
	var empty_mi := track_node(MeshInstance3D.new()) as MeshInstance3D
	ToonLib.apply_to(empty_mi, "prop")
	assert_null(empty_mi.mesh, "null mesh is handled safely without errors")


func test_settings_system_drives_toon_quality_and_outline_mode() -> void:
	var settings := track_node(SettingsSystem.new()) as SettingsSystem
	settings.power_mode = "Balanced"
	settings.effects_mode = "Balanced"
	settings.toon_outline_mode = "Auto"
	settings.apply_all(null, null, null, null, null)
	assert_eq(String(ToonLib.get_quality_profile()["tier"]), "balanced", "Balanced settings set balanced toon tier")
	assert_true(bool(ToonLib.get_quality_profile()["outlines_enabled"]), "Balanced Auto enables outlines")

	settings.power_mode = "Low Power Mode"
	settings.apply_all(null, null, null, null, null)
	assert_eq(String(ToonLib.get_quality_profile()["tier"]), "low_power", "Low Power Mode scales down toon tier")
	assert_false(bool(ToonLib.get_quality_profile()["outlines_enabled"]), "Low Power Mode disables outlines")

	settings.power_mode = "Balanced"
	settings.toon_outline_mode = "Off"
	settings.apply_all(null, null, null, null, null)
	assert_false(bool(ToonLib.get_quality_profile()["outlines_enabled"]), "toon_outline_mode='Off' overrides Auto")

	var cfg_path := track_user_path("user://test_toon_settings.cfg")
	settings.save_settings(cfg_path)
	var loaded := track_node(SettingsSystem.new()) as SettingsSystem
	loaded.load_settings(cfg_path)
	assert_eq(loaded.toon_outline_mode, "Off", "toon_outline_mode persists across save/load")
	loaded.reset_all_defaults()
	assert_eq(loaded.toon_outline_mode, "Auto", "reset_all_defaults restores toon_outline_mode='Auto'")
