extends TarosTestSuite

const PadScript := preload("res://scripts/systems/controller_config.gd")
const CrossplayScript := preload("res://scripts/core/online_crossplay.gd")


func suite_name() -> String:
	return "networking_and_controller"


func test_controller_deadzone_curves_and_remapping() -> void:
	assert_eq(PadScript.apply_radial_deadzone(Vector2(0.05, 0.0), 0.1, 0.95), Vector2.ZERO, "stick inside deadzone reads zero")
	assert_approx(PadScript.apply_radial_deadzone(Vector2(1.0, 0.0), 0.1, 0.95).length(), 1.0, 0.001, "full tilt reaches 1.0 past outer deadzone")
	assert_lt(PadScript.apply_radial_deadzone(Vector2(0.11, 0.0), 0.1, 0.95).length(), 0.02, "deadzone exit rescales smoothly without jump")
	assert_lt(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Exponential").length(), 0.3, "exponential curve softens small inputs")
	assert_approx(PadScript.apply_response_curve(Vector2(0.3, 0.0), "Linear").length(), 0.3, 0.001, "linear curve is 1:1")

	var b: Dictionary = PadScript.default_bindings()
	assert_true(int(b.get("jump", -1)) == int(JOY_BUTTON_A) and int(b.get("interact", -1)) == int(JOY_BUTTON_X), "default layout binds A=jump, X=interact")
	var swapped: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_X))
	assert_true(int(swapped.get("jump", -1)) == int(JOY_BUTTON_X) and int(swapped.get("interact", -1)) == int(JOY_BUTTON_A), "rebinding to an occupied button swaps actions")
	var reserved: Dictionary = PadScript.rebind(b, "jump", int(JOY_BUTTON_START))
	assert_eq(int(reserved.get("jump", -1)), int(JOY_BUTTON_A), "Start button remains reserved")
	assert_eq(int((PadScript.preset_bindings("Tactical") as Dictionary).get("crouch", -1)), int(JOY_BUTTON_RIGHT_STICK), "Tactical preset puts crouch on R3")
	assert_eq(int((PadScript.preset_bindings("Souls-like") as Dictionary).get("dash", -1)), int(JOY_BUTTON_B), "Souls-like preset rolls on B/Circle")

	var clean: Dictionary = PadScript.sanitize_bindings({"jump": int(JOY_BUTTON_START), "bogus": 3})
	assert_true(int(clean.get("jump", -99)) == PadScript.UNBOUND and not clean.has("bogus") and clean.size() == PadScript.ACTIONS.size(), "sanitize_bindings strips invalid keys and reserved buttons")
	assert_eq(PadScript.detect_prompt_style("DualSense Wireless Controller"), "PlayStation", "DualSense maps to PlayStation prompts")
	assert_eq(PadScript.detect_prompt_style("Nintendo Switch Pro Controller"), "Nintendo", "Switch Pro maps to Nintendo prompts")
	assert_eq(PadScript.button_name(int(JOY_BUTTON_A), "PlayStation"), "Cross", "PlayStation prompt renders A as Cross")


func test_crossplay_snapshot_clamping_and_world_edit_authorization() -> void:
	var network: Node = track_node(CrossplayScript.new())
	assert_true(network._is_local_server_url("ws://127.0.0.1:9050"), "loopback WebSocket URLs allowed for local dev")
	assert_false(network._is_local_server_url("wss://game.example.com:9050"), "remote URLs are not treated as local")
	assert_false(network.join_online_crossplay_session("ws://game.example.com", "TAROS-ROOM", "Traveler"), "remote plaintext ws:// joins rejected")
	assert_false(network.join_online_crossplay_session("wss://game.example.com", "", "Traveler"), "empty room code rejected")

	var first: Dictionary = network._sanitize_authoritative_snapshot(7, {
		"sequence": 1,
		"pos": Vector3(0.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human",
	})
	assert_true(first.get("pos") is Vector3, "authoritative snapshot accepts valid initial position")

	var corrected: Dictionary = network._sanitize_authoritative_snapshot(7, {
		"sequence": 2,
		"pos": Vector3(1000.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human",
	})
	var corrected_pos: Vector3 = corrected.get("pos", Vector3.INF) as Vector3
	assert_true(bool(corrected.get("corrected", false)) and corrected_pos.distance_to(Vector3.ZERO) <= 24.1, "authoritative snapshot clamps teleport-like movement")

	var stale: Dictionary = network._sanitize_authoritative_snapshot(7, {
		"sequence": 2,
		"pos": Vector3(1.0, 1.0, 0.0),
		"rot_y": 0.0,
		"name": "Traveler",
		"race": "Human",
	})
	assert_true(stale.is_empty(), "stale sequence snapshots are dropped")

	network._authoritative_states[7] = {"pos": Vector3(0.0, 1.0, 0.0), "sequence": 1}
	var near_allowed: bool = network._is_world_edit_authorized(7, "place", Vector3(4.0, 1.0, 0.0), 1)
	network._world_edit_nonces[7] = 1
	var replay_allowed: bool = network._is_world_edit_authorized(7, "place", Vector3(4.0, 1.0, 0.0), 1)
	var distant_allowed: bool = network._is_world_edit_authorized(7, "place", Vector3(200.0, 1.0, 0.0), 2)
	assert_true(near_allowed, "nearby world edit authorized")
	assert_false(replay_allowed, "replayed world edit nonce rejected")
	assert_false(distant_allowed, "out-of-range world edit rejected")
