extends TarosTestSuite

const PlayerScript := preload("res://scripts/entities/player_controller.gd")
const EnemyScript := preload("res://scripts/entities/enemy_ai.gd")
const HumanoidRigScript := preload("res://scripts/entities/humanoid_rig.gd")
const CreatureRigScript := preload("res://scripts/entities/creature_rig.gd")
const CatalogScript := preload("res://scripts/data/game_catalog.gd")
const AssetRegistryScript := preload("res://scripts/data/asset_3d_spec_registry.gd")
const ModelLoaderScript := preload("res://scripts/rendering/model_3d_loader.gd")
const GlbLibScript := preload("res://scripts/core/glb_asset_library.gd")
const BillboardHelperScript := preload("res://scripts/rendering/billboard_label_helper.gd")


func suite_name() -> String:
	return "rigs_and_creatures"


func test_player_and_raptor_rigs_expose_and_animate_joints() -> void:
	var player: Node = track_node(PlayerScript.new())
	player._build_player_visuals_and_camera()
	assert_true(player.left_shoulder != null and player.right_shoulder != null and player.left_hip != null and player.right_hip != null, "player rig exposes shoulder and hip joints")
	assert_true(player.head_joint != null and player.weapon_joint != null, "player rig exposes head and weapon joints")

	var enemy: Node = track_node(EnemyScript.new())
	enemy.setup_species("Thorn_Raptor", 12, Vector3.ZERO, null, null)
	assert_true(enemy.head_joint != null and enemy.leg_pivots.size() == 2, "raptor rig exposes head and two leg pivots")
	enemy.is_winding_up = true
	enemy.windup_timer = 0.25
	enemy._animate_creature(1.0 / 60.0)
	if is_instance_valid(enemy.creature_rig):
		if enemy.creature_rig._external_model_loaded and enemy.creature_rig._external_anim_player != null:
			assert_true(enemy.creature_rig._external_anim_player.is_playing() and not enemy.creature_rig._external_anim_player.current_animation.is_empty(), "enemy windup animation plays external GLB attack clip")
		else:
			assert_gt(enemy.creature_rig._windup_blend, 0.001, "enemy windup animation drives CreatureRig pose blend")
	else:
		assert_gt(absf(enemy.head_joint.rotation.x), 0.001, "enemy windup animation articulates head joint")


func test_cinder_moth_wings_kraken_silhouette_and_scorpion_tail() -> void:
	# Cinder_Moth Wing_Center symmetry in Model3DLoader fallback
	var moth_spec: Dictionary = AssetRegistryScript.get_spec("mob_24")
	var moth_dims: Vector3 = AssetRegistryScript.get_dimensions(moth_spec)
	var moth_fb: Node = track_node(ModelLoaderScript.build_fallback("mob_24", moth_spec))
	var wings: Array[MeshInstance3D] = []
	for ch in moth_fb.get_children():
		if ch is MeshInstance3D and String(ch.name).begins_with("Wing_"):
			wings.append(ch as MeshInstance3D)
	var wing_center: Node3D = moth_fb.get_node_or_null("Wing_Center") as Node3D
	assert_true(wings.size() == 2 and wing_center != null, "Cinder_Moth fallback builds two wings and Wing_Center socket")
	if wings.size() == 2 and wing_center != null:
		var wing_l: MeshInstance3D = wings[0]
		var wing_r: MeshInstance3D = wings[1]
		assert_true(absf(wing_l.position.x + wing_r.position.x) < 0.001 and absf(wing_l.position.x) > 0.1 and is_equal_approx(wing_l.position.y, wing_r.position.y) and is_equal_approx(wing_l.position.z, wing_r.position.z), "Cinder_Moth wings are mirror-symmetrical across X=0")
		assert_true(absf(wing_center.position.x) < 0.001 and absf(wing_center.position.y - moth_dims.y * 0.60) < 0.05, "Wing_Center sits centered between wings")

	# Abyssal_Kraken silhouette
	var kraken: Node = track_node(EnemyScript.new())
	kraken.setup_species("Abyssal_Kraken", 136, Vector3.ZERO, null, null)
	assert_null(kraken.model_root.get_node_or_null("Tail"), "Abyssal_Kraken omits generic reptile tail")
	assert_true(kraken.head_joint != null and kraken.head_joint.get_node_or_null("Snout_Wedge") == null and kraken.head_joint.get_node_or_null("Kraken_Head") != null, "Abyssal_Kraken uses cephalopod Kraken_Head without Snout_Wedge")

	# Sunscale_Scorpion tail windup & idle reset
	var scorp: Node = track_node(EnemyScript.new())
	scorp.setup_species("Sunscale_Scorpion", 54, Vector3.ZERO, null, null)
	assert_not_null(scorp.tail_mesh, "Sunscale_Scorpion builds articulated tail_mesh")
	if scorp.tail_mesh != null:
		scorp.is_winding_up = true
		scorp.windup_timer = 0.25
		for _i in range(10):
			scorp._animate_creature(0.05)
		var raised_x: float = scorp.tail_mesh.rotation_degrees.x
		scorp.is_winding_up = false
		scorp.windup_timer = 0.0
		scorp.attack_recovery_timer = 0.0
		for _j in range(18):
			scorp._animate_creature(0.05)
		var idle_x: float = scorp.tail_mesh.rotation_degrees.x
		assert_true(raised_x > 75.0 and absf(idle_x - 48.0) < 1.5, "scorpion tail strikes >75 deg and resets to ~48 deg idle")


func test_humanoid_rig_sss_skin_floor_and_recessed_eyes() -> void:
	var rig: Node3D = track_child(HumanoidRigScript.new()) as Node3D
	var shader_code: String = HumanoidRigScript.SKIN_SSS_SHADER.code
	assert_true(shader_code.contains("OUTPUT_IS_SRGB") and (shader_code.contains("INV_PI") or shader_code.contains("/ PI")), "skin SSS shader normalizes diffuse lobe and checks OUTPUT_IS_SRGB")

	var skin_keys: Array = CatalogScript.ARK_ANIME_SKIN_TONES.keys()
	var bad_tones: Array[String] = []
	for sk_var in skin_keys:
		var sk: String = String(sk_var)
		var base_c: Color = CatalogScript.ARK_ANIME_SKIN_TONES[sk] as Color
		rig.set_surface_materials(base_c, Color(0.18, 0.22, 0.28), Color(0.75, 0.60, 0.26), Color(0.95, 0.78, 0.28), false)
		var skin_mat: ShaderMaterial = rig.body_mesh_instance.get_surface_override_material(HumanoidRigScript.SURF_SKIN) as ShaderMaterial
		if skin_mat == null:
			bad_tones.append(sk + ":null_mat")
			continue
		var alb: Color = skin_mat.get_shader_parameter("albedo_color") as Color
		if alb.r < 0.070 or alb.g < 0.078 or alb.b < 0.101:
			bad_tones.append(sk + ":below_floor")
	assert_true(bad_tones.is_empty(), "all skin tones enforce #12141A floor on SURF_SKIN: " + ", ".join(PackedStringArray(bad_tones)))

	var body_mesh: ArrayMesh = rig.body_mesh_instance.mesh as ArrayMesh
	var sclera_arrs: Array = body_mesh.surface_get_arrays(HumanoidRigScript.SURF_SCLERA)
	var sclera_verts: PackedVector3Array = sclera_arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var min_sclera_z: float = 999.0
	for sv in sclera_verts:
		if sv.z < min_sclera_z:
			min_sclera_z = sv.z
	var brow_rim_z: float = rig._eval_head_surface_point(0.58, -PI * 0.5).z
	assert_gt(min_sclera_z, brow_rim_z, "HumanoidRig eyes sit recessed behind brow rim")


func test_humanoid_rig_hair_headgear_clearance_and_dragonborn_wings() -> void:
	var rig: Node3D = track_child(HumanoidRigScript.new()) as Node3D
	var hair_mat := StandardMaterial3D.new()

	var hair_failures: Array[String] = []
	for hs_var in CatalogScript.HAIR_STYLES:
		var hs: String = String(hs_var)
		rig._rebuild_hair(hs, hair_mat)
		if rig.hair_root.get_child_count() == 0:
			hair_failures.append(hs + ":empty")
			continue
		var h_mi: MeshInstance3D = rig.hair_root.get_child(rig.hair_root.get_child_count() - 1) as MeshInstance3D
		if h_mi == null or h_mi.mesh == null:
			hair_failures.append(hs + ":null_mesh")
			continue
		for s_idx in range(h_mi.mesh.get_surface_count()):
			var harrs: Array = h_mi.mesh.surface_get_arrays(s_idx)
			var hverts: PackedVector3Array = harrs[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for hv in hverts:
				var wpt: Vector3 = hv + Vector3(0.0, HumanoidRigScript.HEAD_BONE_Y, 0.0)
				if wpt.y >= HumanoidRigScript.HEAD_CROWN_Y - 0.002 and Vector2(wpt.x, wpt.z - HumanoidRigScript.HEAD_ZC).length() < 0.050:
					if wpt.y < HumanoidRigScript.HEAD_CROWN_Y + 0.004:
						hair_failures.append(hs + ":crown_clip")
						break
	assert_true(hair_failures.is_empty(), "all hair styles clear skull crown without clipping: " + ", ".join(PackedStringArray(hair_failures)))

	var gear_failures: Array[String] = []
	for hg_var in CatalogScript.STARTER_HEADGEAR:
		var hg: String = String(hg_var)
		rig._rebuild_headgear(hg, hair_mat, hair_mat)
		if hg != "None" and rig.headgear_root.get_child_count() == 0:
			gear_failures.append(hg)
	assert_true(gear_failures.is_empty(), "all starter headgear styles build geometry: " + ", ".join(PackedStringArray(gear_failures)))

	rig.apply_appearance({"race": "Dragonborn", "skin": Color(0.42, 0.27, 0.18)}, null, null, 0)
	var rig_wing_mi: MeshInstance3D = null
	for ch in rig.attach_chest.get_children():
		if ch is MeshInstance3D and String(ch.name) == "RaceTrait_Wing":
			rig_wing_mi = ch as MeshInstance3D
			break
	assert_true(rig_wing_mi != null and not (rig_wing_mi.mesh is BoxMesh) and rig_wing_mi.mesh is ArrayMesh and rig_wing_mi.mesh.get_surface_count() == 2, "Dragonborn wing uses 2-surface sculpted ArrayMesh")
	assert_eq(count_degenerate_tris(rig_wing_mi.mesh if rig_wing_mi != null else null), 0, "Dragonborn wing has zero degenerate triangles")


func test_creator_preview_camera_right_framing_and_player_wings() -> void:
	for vp_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		var vp: SubViewport = track_child(SubViewport.new()) as SubViewport
		vp.size = vp_size
		vp.own_world_3d = true

		var ply: Node = track_child(PlayerScript.new(), vp)
		ply._build_player_visuals_and_camera()
		ply.set_preview_mode(true)
		await await_frames(2)

		assert_true(ply.preview_camera != null and ply.preview_camera.current, "preview_camera active at %dx%d" % [vp_size.x, vp_size.y])
		if ply.preview_camera != null:
			var chest_world: Vector3 = ply.global_position + Vector3(0.0, 1.15, 0.0)
			assert_false(ply.preview_camera.is_position_behind(chest_world), "character chest in front of preview_camera at %dx%d" % [vp_size.x, vp_size.y])
			var screen_pt: Vector2 = ply.preview_camera.unproject_position(chest_world)
			var uv_x: float = screen_pt.x / float(vp_size.x)
			assert_in_range(uv_x, 0.55, 0.78, "Creator avatar unprojects onto right side at %dx%d" % [vp_size.x, vp_size.y])

		if vp_size == Vector2i(1280, 720):
			ply.apply_appearance_by_keys({"race": "Dragonborn"})
			await await_frames(1)
			var all_meshes: Array[MeshInstance3D] = []
			collect_mesh_instances_recursive(ply.avatar_root, all_meshes)
			var found_wing: MeshInstance3D = null
			for mi in all_meshes:
				if String(mi.name).to_lower().contains("wing") and mi.mesh is ArrayMesh and mi.mesh.get_surface_count() >= 2:
					found_wing = mi
					break
			assert_true(found_wing != null and not (found_wing.mesh is BoxMesh) and count_degenerate_tris(found_wing.mesh) == 0, "PlayerController Dragonborn wings use sculpted 2-surface ArrayMesh")


func test_creature_rig_quadruped_and_arachnid_skinning() -> void:
	var q_rig: Node3D = track_child(CreatureRigScript.new()) as Node3D
	q_rig.build("quadruped", Color(0.55, 0.62, 0.70), Color(0.35, 0.42, 0.50), Color(0.95, 0.78, 0.25))
	assert_eq(q_rig.leg_pivots.size(), 4, "quadruped exposes 4 leg pivots")
	assert_true(q_rig._bone_map.has("FL_Upper") and q_rig._bone_map.has("RL_Upper"), "quadruped binds FL_Upper & RL_Upper chains")

	var a_rig: Node3D = track_child(CreatureRigScript.new()) as Node3D
	a_rig.build("arachnid", Color(0.75, 0.42, 0.16), Color(0.92, 0.68, 0.18), Color(1.0, 0.35, 0.15))
	var has_tibia_bone: bool = a_rig._bone_map.has("L0_Tibia")
	var tibia_weighted: bool = false
	if has_tibia_bone and a_rig.body_mesh_instance != null and a_rig.body_mesh_instance.mesh != null:
		var b_tibia: int = int(a_rig._bone_map["L0_Tibia"])
		var arrs: Array = a_rig.body_mesh_instance.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = arrs[Mesh.ARRAY_BONES] as PackedInt32Array
		var weights: PackedFloat32Array = arrs[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
		for i in range(mini(bones.size(), weights.size())):
			if bones[i] == b_tibia and weights[i] > 0.01:
				tibia_weighted = true
				break
	assert_true(has_tibia_bone and tibia_weighted, "arachnid weights distal L0_Tibia vertices")


func test_enemy_nameplate_visibility_shield_overlay_and_uv0_preservation() -> void:
	var wolf: Node3D = track_child(EnemyScript.new()) as Node3D
	wolf.setup_species("Frost_Direwolf", 24, Vector3.ZERO, null, null)
	assert_true(wolf.label_3d != null and wolf.label_3d.visibility_range_end > 0.0 and not wolf.label_3d.no_depth_test, "enemy nameplate enforces finite draw range and depth testing")
	assert_true(wolf.label_3d != null and wolf.label_3d.is_in_group("taros_billboard_label"), "enemy nameplate registers in taros_billboard_label group")

	wolf.shield_hp = 50.0
	wolf._update_visual_telegraph()
	var wolf_meshes: Array[MeshInstance3D] = []
	collect_mesh_instances_recursive(wolf.model_root, wolf_meshes)
	var overlay_ok: bool = not wolf_meshes.is_empty()
	var preserved_base_tex: bool = false
	for wmi in wolf_meshes:
		if not (wmi.material_overlay is ShaderMaterial):
			overlay_ok = false
		var bm: Material = wmi.get_active_material(0)
		if bm is BaseMaterial3D and (bm as BaseMaterial3D).albedo_texture != null:
			preserved_base_tex = true
		elif bm is ShaderMaterial and (bm as ShaderMaterial).get_shader_parameter("albedo_tex") != null:
			preserved_base_tex = true
		elif bm is ShaderMaterial and (bm as ShaderMaterial).get_shader_parameter("albedo_color") is Color:
			# Quaternius CC0 creatures are authored with flat per-material colours (no albedo texture); the toon shader must keep that colour.
			preserved_base_tex = true
	assert_true(overlay_ok, "shield telegraph applies ShaderMaterial via material_overlay")
	assert_true(preserved_base_tex, "base albedo (texture or authored colour) remains intact under shield overlay")

	var studio_quad: Node3D = track_node(GlbLibScript.instantiate("quadruped")) as Node3D
	assert_not_null(studio_quad, "GlbAssetLibrary instantiates Studio quadruped GLB")
	if studio_quad != null:
		GlbLibScript.apply_pbr_tint(studio_quad, Color(0.01, 0.01, 0.01), Color(0.25, 0.35, 0.55), Color.BLACK, 0.0, 0.85)
		var q_meshes: Array[MeshInstance3D] = []
		collect_mesh_instances_recursive(studio_quad, q_meshes)
		var studio_pbr_ok: bool = not q_meshes.is_empty()
		for smi in q_meshes:
			var smat: Material = smi.get_active_material(0)
			if smat is BaseMaterial3D:
				var sbm: BaseMaterial3D = smat as BaseMaterial3D
				if sbm.uv1_triplanar or sbm.albedo_color.r < 0.070 or sbm.albedo_color.g < 0.078 or sbm.albedo_color.b < 0.101:
					studio_pbr_ok = false
		assert_true(studio_pbr_ok, "apply_pbr_tint preserves UV0 without triplanar and enforces #12141A floor")

	var mob_inst: Node3D = track_node(ModelLoaderScript.load_asset("mob_12")) as Node3D
	assert_not_null(mob_inst, "Model3DLoader loads mob_12")
	if mob_inst != null:
		var m_meshes: Array[MeshInstance3D] = []
		collect_mesh_instances_recursive(mob_inst, m_meshes)
		var no_skinned_triplanar: bool = not m_meshes.is_empty()
		for mmi in m_meshes:
			var mat0: Material = mmi.get_active_material(0)
			if mat0 is BaseMaterial3D and (mat0 as BaseMaterial3D).uv1_triplanar:
				no_skinned_triplanar = false
		assert_true(no_skinned_triplanar, "Model3DLoader disables uv1_triplanar on skinned mob meshes")


func test_billboard_label_helper_visibility_cap_and_cutscene_suppression() -> void:
	BillboardHelperScript.clear_registry()
	var test_labels: Array[Label3D] = []
	for li in range(12):
		var lbl: Label3D = track_child(BillboardHelperScript.create_label("Marker %d" % li, Vector3(float(li), 1.0, 0.0), "interact", Color.WHITE)) as Label3D
		test_labels.append(lbl)

	assert_true(not test_labels[0].no_depth_test and test_labels[0].visibility_range_end > 0.0, "BillboardLabelHelper enforces depth test and draw range")
	BillboardHelperScript.update_visibility_budget(Vector3.ZERO, false, tree)
	var vis_normal: int = 0
	for lbl in test_labels:
		if lbl.visible:
			vis_normal += 1
	assert_true(vis_normal > 0 and vis_normal <= BillboardHelperScript.MAX_VISIBLE_LABELS, "BillboardLabelHelper caps visible labels to <= %d" % BillboardHelperScript.MAX_VISIBLE_LABELS)

	BillboardHelperScript.update_visibility_budget(Vector3.ZERO, true, tree)
	var vis_cutscene: int = 0
	for lbl in test_labels:
		if lbl.visible:
			vis_cutscene += 1
	assert_eq(vis_cutscene, 0, "BillboardLabelHelper hides all world labels during cutscenes")
