extends TarosTestSuite

const BOAT_SCRIPT := preload("res://scripts/entities/boat_controller.gd")


class MockOceanWorld:
	extends Node
	var wave_time: float = 0.0
	var sea_level: float = -2.2
	var land_x_threshold: float = 1000.0

	func get_ocean_wave_height(x: float, z: float) -> float:
		return sea_level + sin(x * 0.08 + wave_time) * 0.35 + cos(z * 0.06) * 0.2

	func get_terrain_height(x: float, _z: float) -> float:
		if x >= land_x_threshold:
			return 2.5
		return -8.0


func suite_name() -> String:
	return "boats_and_fruits"


func test_boat_tiers_and_glb_assets_exist() -> void:
	var tiers: Array[String] = BOAT_SCRIPT.get_tier_ids()
	assert_eq(tiers.size(), 4, "Exactly 4 boat tiers defined")
	var prev_speed := 0.0
	var prev_hp := 0
	for tier_id in tiers:
		var def: Dictionary = BOAT_SCRIPT.get_tier_def(tier_id)
		assert_eq(String(def.get("id", "")), tier_id, "Tier id matches key: %s" % tier_id)
		assert_gt(String(def.get("name", "")).length(), 0, "Tier %s has display name" % tier_id)
		var mesh_path: String = String(def.get("mesh_path", ""))
		assert_true(ResourceLoader.exists(mesh_path), "GLB exists for tier %s: %s" % [tier_id, mesh_path])
		var spd: float = float(def.get("max_speed", 0.0))
		var hp_val: int = int(def.get("max_hp", 0))
		assert_gt(spd, prev_speed, "Tier %s max_speed increases over previous" % tier_id)
		assert_gt(hp_val, prev_hp, "Tier %s max_hp increases over previous" % tier_id)
		prev_speed = spd
		prev_hp = hp_val


func test_boat_creation_upgrades_and_unlock_rules() -> void:
	assert_true(BOAT_SCRIPT.is_tier_unlocked("skiff", 1, 0), "Starter skiff is unlocked at Lv.1 / 0g")
	assert_false(BOAT_SCRIPT.is_tier_unlocked("sloop", 1, 0), "Sloop locked at Lv.1 / 0g")
	assert_true(BOAT_SCRIPT.is_tier_unlocked("sloop", 5, 0), "Sloop unlocks at Lv.5")
	assert_true(BOAT_SCRIPT.is_tier_unlocked("brigantine", 1, 800), "Brigantine unlocks at 800g")
	assert_true(BOAT_SCRIPT.is_tier_unlocked("galleon", 20, 0), "Galleon unlocks at Lv.20")

	var boat: Node3D = BOAT_SCRIPT.create_boat("test_sloop", "Test Gale Sloop", "sloop", Vector3(0.0, -2.0, 0.0))
	assert_true(boat.using_glb_mesh, "BoatController loads real 3D GLB mesh")
	var vdict: Dictionary = boat.to_vehicle_dict()
	assert_eq(String(vdict.get("type", "")), "ship", "Vehicle dict reports type ship")
	assert_eq(String(vdict.get("tier", "")), "sloop", "Vehicle dict reports tier sloop")

	var base_speed: float = boat.get_effective_max_speed()
	var base_hp: int = boat.get_effective_max_hp()
	var base_cargo: int = boat.get_effective_cargo_rows()
	var base_burst: float = boat.get_effective_burst_distance()

	assert_true(boat.upgrade_boat("sail", 4), "Sail upgrade succeeds")
	assert_true(boat.upgrade_boat("hull", 3), "Hull upgrade succeeds")
	assert_true(boat.upgrade_boat("cargo", 2), "Cargo upgrade succeeds")
	assert_true(boat.upgrade_boat("burst", 2), "Burst upgrade succeeds")
	assert_false(boat.upgrade_boat("invalid_slot", 1), "Unknown upgrade slot rejected")

	assert_gt(boat.get_effective_max_speed(), base_speed * 1.9, "Max sail upgrade doubles speed")
	assert_eq(boat.get_effective_max_hp(), base_hp + 120, "Max hull upgrade adds 120 HP")
	assert_eq(boat.get_effective_cargo_rows(), base_cargo + 2, "Cargo tier 2 adds 2 rows")
	assert_gt(boat.get_effective_burst_distance(), base_burst, "Max burst upgrade increases dash distance")
	boat._clear_visuals()
	boat.free()


func test_boat_buoyancy_steering_wind_burst_and_ground_clamp() -> void:
	var mock_world := MockOceanWorld.new()
	var boat: Node3D = BOAT_SCRIPT.create_boat("test_skiff", "Test Skiff", "skiff", Vector3(0.0, -2.2, 0.0))

	# Verify wind multiplier bounds.
	var wind_mult: float = boat.get_wind_speed_multiplier()
	assert_true(wind_mult >= 1.0 and wind_mult <= 1.251, "Wind multiplier stays in [1.0, 1.25]")

	# Verify buoyancy aligns to wave surface.
	mock_world.sea_level = -2.2
	boat.position = Vector3(10.0, -6.0, 5.0)
	for _i in range(25):
		boat.sample_wave_buoyancy(mock_world, 0.1, 1.0)
	var expected_y: float = mock_world.get_ocean_wave_height(10.0, 5.0) + 0.15
	assert_true(absf(boat.position.y - expected_y) < 0.65, "Buoyancy converges to ocean surface")

	# Verify piloted forward sailing, wake activation, and rudder turning.
	boat.set_piloted(true)
	var start_pos: Vector3 = boat.position
	var start_yaw: float = boat.rotation.y
	for _i in range(15):
		boat.step_sailing(0.1, 1.0, 0.6, false, mock_world)
	assert_gt(boat.position.distance_to(start_pos), 2.0, "Boat travels forward under throttle")
	assert_true(absf(boat.rotation.y - start_yaw) > 0.1, "Boat turns under rudder input")
	assert_true(boat.wake_active, "Wake VFX activates above 2.0 m/s")
	assert_gt(boat.get_current_knots(), 1.0, "Current knots reports positive speed")

	# Verify Wind Burst triggers and respects cooldown.
	assert_true(boat.trigger_wind_burst(), "First Wind Burst triggers")
	assert_false(boat.trigger_wind_burst(), "Wind Burst blocked during cooldown")

	# Verify shallow terrain clamping prevents beaching through land.
	mock_world.land_x_threshold = 5.0
	boat.position = Vector3(4.2, -2.0, 0.0)
	boat.rotation = Vector3(0.0, -PI * 0.5, 0.0) # Face +X toward shore
	boat.current_speed = 12.0
	boat.step_sailing(0.1, 1.0, 0.0, false, mock_world)
	assert_true(boat.position.x < 5.0, "Boat clamped outside shallow land terrain")

	# Verify safe disembark prefers dry land when shore is within reach.
	var disembark_pos: Vector3 = boat.get_safe_disembark_position(mock_world)
	assert_true(disembark_pos.x >= 5.0 and disembark_pos.y > 2.5, "Safe disembark lands on nearby dry shore")

	boat._clear_visuals()
	boat.free()
	mock_world.free()
