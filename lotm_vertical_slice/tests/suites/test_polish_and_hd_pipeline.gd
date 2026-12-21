extends TarosTestSuite

const SettingsScript := preload("res://scripts/systems/settings_system.gd")
const ToonLib := preload("res://scripts/rendering/toon_material_library.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")
const ModelLoaderScript := preload("res://scripts/rendering/model_3d_loader.gd")
const CreatureLibScript := preload("res://scripts/rendering/creature_asset_library.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const HumanoidRigScript := preload("res://scripts/entities/humanoid_rig.gd")
const HumanoidAnimScript := preload("res://scripts/entities/humanoid_animator.gd")


func suite_name() -> String:
	return "polish_and_hd_pipeline"


func test_reef_leviathan_dorsal_ocean_palette_not_pink() -> void:
	var cfg: Dictionary = EnemyScript.SPECIES_CATALOG.get("Reef_Leviathan", {}) as Dictionary
	var accent: Color = cfg.get("accent", Color.MAGENTA) as Color
	assert_lt(accent.r, 0.30, "Reef_Leviathan accent red channel is ocean-teal/slate, never pink")
	assert_gt(accent.b, accent.r, "Reef_Leviathan accent is cool ocean-blue/teal dominant")

	var levi: Node3D = track_child(EnemyScript.new()) as Node3D
	levi.setup_species("Reef_Leviathan", 98, Vector3.ZERO, null, null)
	var meshes: Array[MeshInstance3D] = []
	collect_mesh_instances_recursive(levi.model_root, meshes)
	assert_gt(float(meshes.size()), 0.0, "Reef_Leviathan loads 3D shark meshes")
	var pink_surfaces: int = 0
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat is ShaderMaterial:
				var col: Variant = (mat as ShaderMaterial).get_shader_parameter("albedo_color")
				if col is Color:
					var c: Color = col as Color
					if c.r > c.b + 0.12 and c.r > 0.35:
						pink_surfaces += 1
	assert_eq(pink_surfaces, 0, "Reef_Leviathan dorsal and belly surfaces have zero pink/magenta tint")


func test_all_54_weapons_and_5_hooks_map_to_real_third_party_glbs_and_scythe_grip() -> void:
	assert_eq(CatalogScript.WEAPONS.size(), 54, "GameCatalog defines 54 weapons")
	var unmapped: Array[String] = []
	var missing_files: Array[String] = []
	for w_var in CatalogScript.WEAPONS:
		var w: Dictionary = w_var as Dictionary
		var wname: String = String(w.get("name", ""))
		var aid: String = CatalogScript.get_weapon_asset_id(wname)
		if aid.is_empty() or not ModelLoaderScript.THIRD_PARTY_ASSET_OVERRIDES.has(aid):
			unmapped.append("%s(%s)" % [wname, aid])
			continue
		var tp_path: String = String(ModelLoaderScript.THIRD_PARTY_ASSET_OVERRIDES[aid])
		if not tp_path.begins_with("res://assets/third_party/"):
			unmapped.append("%s:not_third_party(%s)" % [wname, tp_path])
		elif not FileAccess.file_exists(tp_path) and not FileAccess.file_exists(ProjectSettings.globalize_path(tp_path)):
			missing_files.append("%s:%s" % [aid, tp_path])
	assert_true(unmapped.is_empty(), "all 54/54 weapons map to assets/third_party/ GLBs: " + ", ".join(PackedStringArray(unmapped)))
	assert_true(missing_files.is_empty(), "all 54/54 third-party weapon GLBs exist on disk: " + ", ".join(PackedStringArray(missing_files)))

	# Verify 5/5 grappling hooks also resolve to third-party GLBs
	var hook_ok: bool = true
	for h_idx in range(1, 6):
		var hid: String = "hook_%02d" % h_idx
		if not ModelLoaderScript.THIRD_PARTY_ASSET_OVERRIDES.has(hid):
			hook_ok = false
	assert_true(hook_ok, "all 5/5 grappling hooks map to third-party GLBs")

	# BUG-020: Scythe resolves semantically to wpn_12 -> q_scythe.glb with Grip_Socket & MeleeHandPivot
	var scythe_id: String = CatalogScript.get_weapon_asset_id("Scythe")
	assert_eq(scythe_id, "wpn_12", "Scythe maps to wpn_12")
	assert_eq(String(ModelLoaderScript.THIRD_PARTY_ASSET_OVERRIDES.get(scythe_id, "")), "res://assets/third_party/weapons/q_scythe.glb", "wpn_12 loads real q_scythe.glb")
	var scythe_node: Node3D = track_node(ModelLoaderScript.load_weapon_asset(scythe_id, 0)) as Node3D
	assert_not_null(scythe_node, "Model3DLoader.load_weapon_asset loads q_scythe.glb cleanly")
	if scythe_node != null:
		assert_not_null(scythe_node.get_node_or_null("Grip_Socket"), "Scythe exposes Grip_Socket")
		assert_not_null(scythe_node.get_node_or_null("MeleeHandPivot"), "Scythe uses MeleeHandPivot outward tilt")


func test_vault_models_retargeting_keeps_arms_unfolded_outside_torso() -> void:
	for key in ["char_vm_masked_jester", "char_vm_blacksmith", "char_vm_straw_hat_farmer", "char_vm_forest_elf"]:
		var holder: Node3D = track_child(Node3D.new()) as Node3D
		var rig: Node3D = HumanoidRigScript.new() as Node3D
		holder.add_child(rig)
		assert_true(rig.adopt_character_key(key), "%s adopts external Vault Model GLB" % key)
		var anim: Node = HumanoidAnimScript.new()
		holder.add_child(anim)
		anim.bind(rig)
		await await_frames(1)
		anim.update(0.05, {"vel_local": Vector3.ZERO, "on_floor": true})
		anim.update(0.05, {"vel_local": Vector3.ZERO, "on_floor": true})
		var lh_idx: int = rig.resolve_bone_index("LeftHand")
		var rh_idx: int = rig.resolve_bone_index("RightHand")
		assert_true(lh_idx >= 0 and rh_idx >= 0, "%s resolves LeftHand and RightHand bones" % key)
		if lh_idx >= 0 and rh_idx >= 0:
			var lh_pos: Vector3 = rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(lh_idx).origin
			var rh_pos: Vector3 = rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(rh_idx).origin
			assert_lt(lh_pos.x, -0.14, "%s LeftHand stays cleanly on left side (-X), not folded into torso" % key)
			assert_gt(rh_pos.x, 0.14, "%s RightHand stays cleanly on right side (+X), not folded into torso" % key)


func test_hd_graphics_pipeline_presets_and_shaders() -> void:
	var settings: Node = track_node(SettingsScript.new())
	var sun: DirectionalLight3D = track_child(DirectionalLight3D.new()) as DirectionalLight3D
	var env := Environment.new()
	var vp: SubViewport = track_child(SubViewport.new()) as SubViewport

	# Low Power keeps 8GB/battery lightweight (0x MSAA, 1024 atlas, glow off)
	settings.apply_preset("low_power")
	var low_res: Dictionary = settings.apply_hd_graphics_pipeline(vp, sun, env)
	assert_eq(String(low_res.get("tier", "")), "low", "low_power resolves to low tier")
	assert_eq(int(low_res.get("shadow_atlas_size", 0)), 1024, "low tier uses 1024 shadow atlas")
	assert_eq(vp.msaa_3d, Viewport.MSAA_DISABLED, "low tier disables MSAA")
	assert_false(env.glow_enabled, "low tier disables glow")

	# Balanced keeps 8GB smooth (2048 atlas, FXAA, 0x MSAA)
	settings.apply_preset("balanced")
	var bal_res: Dictionary = settings.apply_hd_graphics_pipeline(vp, sun, env)
	assert_eq(String(bal_res.get("tier", "")), "balanced", "balanced resolves to balanced tier")
	assert_eq(int(bal_res.get("shadow_atlas_size", 0)), 2048, "balanced tier uses 2048 shadow atlas")
	assert_eq(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_FXAA, "balanced tier enables FXAA")

	# High enables MSAA 2x + FXAA, 16x Aniso, 4096 PCF13 shadows, ACES + HDR bloom + aerial fog
	settings.apply_preset("high")
	var hi_res: Dictionary = settings.apply_hd_graphics_pipeline(vp, sun, env)
	assert_eq(String(hi_res.get("tier", "")), "high", "high resolves to high tier")
	assert_eq(vp.msaa_3d, Viewport.MSAA_2X, "high tier enables MSAA 2x")
	assert_eq(int(hi_res.get("anisotropic_enum", 0)), 4, "high tier enables 16x anisotropic filtering")
	assert_eq(int(hi_res.get("shadow_atlas_size", 0)), 4096, "high tier uses 4096 shadow atlas")
	assert_true(sun.directional_shadow_blend_splits, "high tier blends 4 shadow cascades")
	assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_ACES, "high tier uses ACES Filmic tonemapping")
	assert_true(env.glow_enabled and env.glow_hdr_threshold >= 1.2, "high tier enables calibrated HDR bloom")

	# Ultra enables MSAA 4x + FXAA, 4096 shadows, 275m shadow distance
	settings.apply_preset("ultra")
	var ult_res: Dictionary = settings.apply_hd_graphics_pipeline(vp, sun, env)
	assert_eq(String(ult_res.get("tier", "")), "ultra", "ultra resolves to ultra tier")
	assert_eq(vp.msaa_3d, Viewport.MSAA_4X, "ultra tier enables MSAA 4x")
	assert_gt(sun.directional_shadow_max_distance, 260.0, "ultra tier extends shadow distance to 275m")

	# Verify Pillar 2 upgraded shaders compile and expose expected uniforms
	var ocean_shader: Shader = load("res://assets/shaders/ocean_water.gdshader") as Shader
	var terrain_shader: Shader = load("res://assets/shaders/terrain.gdshader") as Shader
	var toon_shader: Shader = load("res://assets/shaders/anime_toon.gdshader") as Shader
	assert_true(ocean_shader != null and ocean_shader.code.contains("eval_ocean_analytic_normal"), "ocean_water.gdshader computes analytical per-pixel Gerstner normals")
	assert_true(terrain_shader != null and terrain_shader.code.contains("sand_uv_macro") and terrain_shader.code.contains("micro_grain"), "terrain.gdshader includes anti-moire sand macro blend and micro-grain")
	assert_true(toon_shader != null and toon_shader.code.contains("micro_detail_strength") and toon_shader.code.contains("tinted_sheen"), "anime_toon.gdshader includes HD micro-detail and albedo-tinted hair luster")

	# Verify Ritual Cauldron (prop_02) is waist-scale (~0.89m)
	var cauldron: Node3D = track_node(ModelLoaderScript.load_asset("prop_02")) as Node3D
	assert_not_null(cauldron, "Ritual Cauldron (prop_02) loads cleanly")
	if cauldron != null:
		var cbox: AABB = ModelLoaderScript.get_model_aabb(cauldron)
		var world_h: float = cbox.size.y * cauldron.scale.y
		assert_in_range(world_h, 0.72, 1.05, "Ritual Cauldron height is waist-scale (~0.89m)")
