extends TarosTestSuite

## Automated verification suite for the Godot 4 Omni-Surface PBR, Hybrid Voxel & VFX Architecture:
## 1. Master solid/organic shader & companion fluid/energy shader load cleanly (GL Compatibility safe)
## 2. All 27 presets exist across all 6 domain matrices (Characters, Creatures, Nature, Architecture, Machinery, VFX/Fluid)
## 3. Section 2 PBR calibration bounds: dielectric albedo luminance [0.04, 0.85], metallic discipline, rig-locked UVs on animated entities
## 4. Native ORM channel packing (R=AO, G=Roughness, B=Metallic) & procedural seamless NoiseTexture2D synthesis
## 5. Preset caching, custom override isolation, dynamic state setters (wetness, mud_grime, dissolve, vein_glow) & apply_preset

const _OmniLib := preload("res://scripts/rendering/omni_surface_library.gd")


func suite_name() -> String:
	return "omni_surface_architecture"


func before_each() -> void:
	_OmniLib.clear_caches()


func test_shaders_load_and_gl_compat_clean() -> void:
	assert_not_null(_OmniLib.OMNI_SOLID_SHADER, "omni_surface_master.gdshader loaded")
	assert_not_null(_OmniLib.OMNI_FLUID_SHADER, "omni_fluid_energy.gdshader loaded")

	var solid_code: String = _OmniLib.OMNI_SOLID_SHADER.code
	var fluid_code: String = _OmniLib.OMNI_FLUID_SHADER.code

	assert_false(solid_code.contains("hint_depth_texture"), "solid shader avoids Forward+-only hint_depth_texture")
	assert_false(fluid_code.contains("hint_depth_texture"), "fluid shader avoids Forward+-only hint_depth_texture")
	assert_false(solid_code.contains("instance uniform"), "solid shader uses standard uniforms for GL Compatibility safety")
	assert_true(solid_code.contains("texel_grid_density"), "solid shader exposes hybrid voxel texel_grid_density")
	assert_true(solid_code.contains("state_dissolve"), "solid shader exposes dynamic dissolve state")
	assert_true(solid_code.contains("state_vein_glow"), "solid shader exposes dynamic vein/rune glow state")
	assert_true(fluid_code.contains("fresnel_power"), "fluid shader exposes Fresnel optical control")


func test_all_domain_presets_and_pbr_calibration() -> void:
	var presets: Array[String] = _OmniLib.list_presets()
	assert_eq(presets.size(), 27, "all 27 domain presets registered across 6 matrices")

	var domains_seen: Dictionary = {}
	for pname in presets:
		var spec: Dictionary = _OmniLib.get_preset_spec(pname)
		var dom: String = String(spec.get("domain", ""))
		assert_false(dom.is_empty(), "%s declares domain" % pname)
		domains_seen[dom] = true

		if not _OmniLib.is_fluid_preset(pname):
			var col: Color = spec.get("primary_albedo", Color.GRAY) as Color
			var lum: float = col.r * 0.2126 + col.g * 0.7152 + col.b * 0.0722
			var met: float = float(spec.get("metallic_base", 0.0))
			if met < 0.5:
				assert_true(lum >= 0.04 and lum <= 0.85, "%s dielectric albedo luminance %.3f within [0.04, 0.85]" % [pname, lum])
			if dom == _OmniLib.DOMAIN_CHARACTERS or dom == _OmniLib.DOMAIN_CREATURES:
				assert_false(bool(spec.get("use_world_triplanar", false)), "%s locks to UVs/rig space (no swimming)" % pname)
			if pname == "voxel_terrain":
				var density: float = float(spec.get("texel_grid_density", 0.0))
				assert_true(density >= 16.0 and density <= 64.0, "voxel_terrain uses crisp hybrid voxel density (16..64)")
			if pname == "machined_steel" or pname == "cast_iron":
				assert_true(met >= 0.85, "%s uses bare conductor metallic >= 0.85" % pname)

	assert_eq(domains_seen.size(), 6, "all 6 domain matrices represented")


func test_orm_packing_and_procedural_noise_textures() -> void:
	var orm_img: Image = _OmniLib.pack_orm_image(0.80, 0.40, 0.90, 8)
	var px: Color = orm_img.get_pixel(2, 2)
	assert_approx(px.r, 0.80, 0.015, "ORM R channel packs Ambient Occlusion")
	assert_approx(px.g, 0.40, 0.015, "ORM G channel packs Roughness Multiplier")
	assert_approx(px.b, 0.90, 0.015, "ORM B channel packs Metallic/Thickness")

	var n_tex: NoiseTexture2D = _OmniLib.get_procedural_noise_texture("skin_pores", true, 64)
	assert_not_null(n_tex, "procedural normal NoiseTexture2D created")
	assert_true(n_tex.seamless, "procedural noise texture is seamless")
	assert_true(n_tex.as_normal_map, "normal noise texture sets as_normal_map = true")
	assert_eq(n_tex.width, 64, "noise texture respects modest width budget")
	assert_eq(n_tex, _OmniLib.get_procedural_noise_texture("skin_pores", true, 64), "procedural noise textures are cached")


func test_preset_caching_overrides_state_and_apply() -> void:
	var shared_a: ShaderMaterial = _OmniLib.get_preset_material("character_skin")
	var shared_b: ShaderMaterial = _OmniLib.get_preset_material("character_skin")
	assert_eq(shared_a, shared_b, "default preset material reuses cached instance")

	var custom: ShaderMaterial = _OmniLib.get_preset_material("character_skin", {"base_roughness": 0.25})
	assert_ne(custom, shared_a, "override opts produce distinct ShaderMaterial copy")
	assert_approx(float(custom.get_shader_parameter("base_roughness")), 0.25, 0.001, "override applied cleanly")

	_OmniLib.apply_state(custom, 0.85, 0.35, 0.50, 0.90)
	assert_approx(float(custom.get_shader_parameter("state_wetness")), 0.85, 0.001, "state_wetness updated")
	assert_approx(float(custom.get_shader_parameter("state_mud_grime")), 0.35, 0.001, "state_mud_grime updated")
	assert_approx(float(custom.get_shader_parameter("state_dissolve")), 0.50, 0.001, "state_dissolve updated")
	assert_approx(float(custom.get_shader_parameter("state_vein_glow")), 0.90, 0.001, "state_vein_glow updated")

	var host := track_child(Node3D.new()) as Node3D
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	host.add_child(mi)
	var applied_count: int = _OmniLib.apply_preset(host, "fluid_molten_metal")
	assert_eq(applied_count, 1, "apply_preset configures descendant MeshInstance3D")
	assert_true(mi.material_override is ShaderMaterial, "applied material is a ShaderMaterial")
	assert_eq((mi.material_override as ShaderMaterial).shader, _OmniLib.OMNI_FLUID_SHADER, "fluid preset binds companion fluid shader")
