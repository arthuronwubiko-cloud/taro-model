extends TarosTestSuite

const NodeUtilsScript := preload("res://scripts/core/node_utils.gd")
const LoftUtilsScript := preload("res://scripts/core/loft_mesh_utils.gd")
const EvoUtilsScript := preload("res://scripts/core/evolution_vfx_utils.gd")
const AppearanceConfigScript := preload("res://scripts/data/player_appearance_config.gd")
const BiomeProfileScript := preload("res://scripts/data/biome_terrain_profile.gd")
const AuraHakiScript := preload("res://scripts/systems/aura_haki_system.gd")
const WorldManagerScript := preload("res://scripts/world/world_manager.gd")


func suite_name() -> String:
	return "architecture"


func test_node_utils_recursive_lookups() -> void:
	var root := Node3D.new()
	root.name = "Root"
	var child := Node3D.new()
	child.name = "ChildContainer"
	root.add_child(child)

	var skel := Skeleton3D.new()
	skel.name = "HeroSkeleton"
	child.add_child(skel)

	var ap := AnimationPlayer.new()
	ap.name = "HeroAnim"
	child.add_child(ap)

	var m1 := MeshInstance3D.new()
	m1.name = "BodyMesh"
	var m2 := MeshInstance3D.new()
	m2.name = "Grip_Socket"
	child.add_child(m1)
	skel.add_child(m2)

	assert_eq(NodeUtilsScript.find_skeleton_recursive(root), skel, "finds nested Skeleton3D")
	assert_eq(NodeUtilsScript.find_anim_player_recursive(root), ap, "finds nested AnimationPlayer")
	assert_eq(NodeUtilsScript.find_node_by_name_recursive(root, "Grip_Socket"), m2, "finds nested named node")
	assert_eq(NodeUtilsScript.find_node_by_name_any(root, ["Missing", "Grip_Socket"]), m2, "finds first matching name")
	assert_null(NodeUtilsScript.find_skeleton_recursive(null), "handles null root safely")

	var meshes: Array[MeshInstance3D] = []
	NodeUtilsScript.collect_meshes_recursive(root, meshes)
	assert_eq(meshes.size(), 2, "collects all MeshInstance3D nodes recursively")
	root.free()


func test_loft_mesh_utils_ring_and_pack_weights() -> void:
	var rg: Dictionary = LoftUtilsScript.ring(Vector3(0.0, 1.0, 0.0), 0.2, 0.15, 0.18, [[1, 0.5], [2, 0.5]])
	assert_eq(rg["center"], Vector3(0.0, 1.0, 0.0), "ring preserves center")
	assert_approx(float(rg["rx"]), 0.2, 0.0001, "ring preserves rx")

	var packed: Dictionary = LoftUtilsScript.pack_weights([[0, 0.1], [3, 0.6], [1, 0.2], [2, 0.4], [4, 0.7]])
	var bones: Array = packed["b"] as Array
	var weights: Array = packed["w"] as Array
	assert_eq(bones.size(), 4, "pack_weights caps at 4 bone influences")
	assert_eq(int(bones[0]), 4, "highest weight bone sorted first")
	var sum_w: float = float(weights[0]) + float(weights[1]) + float(weights[2]) + float(weights[3])
	assert_approx(sum_w, 1.0, 0.0001, "packed weights normalize to 1.0")

	var zero_packed: Dictionary = LoftUtilsScript.pack_weights([])
	var zero_w: Array = zero_packed["w"] as Array
	assert_approx(float(zero_w[0]), 1.0, 0.0001, "empty weight list defaults weight 0 to 1.0")
	assert_approx(LoftUtilsScript.smoothstep(0.0, 1.0, 0.5), 0.5, 0.0001, "smoothstep midpoint is 0.5")


func test_evolution_vfx_utils_and_aura_haki_consistency() -> void:
	var aura: AuraHakiSystem = AuraHakiScript.new()
	assert_eq(EvoUtilsScript.compute_tier(10, 0.0), 0, "Seq 10 mastery 0 -> tier 0")
	assert_eq(EvoUtilsScript.compute_tier(8, 0.25), 1, "Seq 8 mastery 0.25 -> tier 1")
	assert_eq(EvoUtilsScript.compute_tier(5, 0.55), 2, "Seq 5 mastery 0.55 -> tier 2")
	assert_eq(EvoUtilsScript.compute_tier(1, 0.90), 3, "Seq 1 mastery 0.90 -> tier 3")
	for seq in range(0, 11):
		for m in [0.0, 0.25, 0.55, 0.85]:
			assert_eq(
				aura.get_evolution_vfx_tier(seq, m),
				EvoUtilsScript.compute_tier(seq, m),
				"AuraHakiSystem delegates tier calculation consistently"
			)
	var colors: Dictionary = EvoUtilsScript.get_active_pathway_vfx_colors("Seer of Fog", 3)
	assert_true(colors.has("primary") and colors.has("accent") and colors.has("emissive") and colors.has("core"), "pathway colors expose all 4 channels")
	aura.free()


func test_typed_appearance_and_biome_profiles() -> void:
	var cfg: PlayerAppearanceConfig = AppearanceConfigScript.from_keys_dict({
		"body_type": "FEMALE",
		"race": "Dragonborn",
		"hair_style": "Long Mystic",
		"culture": "Loenese",
		"attire": "Victorian Trenchcoat"
	})
	assert_eq(cfg.body_type, "female", "body_type normalizes to female")
	assert_eq(cfg.race, "Dragonborn", "race preserved")
	var rt: Dictionary = cfg.to_state_dict()
	assert_eq(String(rt["body_type"]), "female", "to_state_dict preserves body_type")
	assert_eq(String(rt["culture"]), "Loenese", "to_state_dict preserves culture")

	var raw_prof: Dictionary = WorldManagerScript.BIOME_TERRAIN_PROFILES["Sunscorch Desert"] as Dictionary
	var prof: BiomeTerrainProfile = BiomeProfileScript.from_dict(raw_prof)
	assert_eq(prof.profile_name, "terrain_sand", "BiomeTerrainProfile parses profile name")
	assert_eq(prof.ramp.size(), 3, "BiomeTerrainProfile parses 3-stop ramp")
	assert_in_range(prof.roughness, 0.08, 1.0, "BiomeTerrainProfile clamps roughness")
