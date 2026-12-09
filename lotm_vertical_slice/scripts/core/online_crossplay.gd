class_name OnlineCrossplayAndMobileSystem
extends Node

## Adaptive Mobile Touch Controls & Online Cross-Play Multiplayer System.

signal online_session_started(mode: String, room_code: String)
signal player_joined_world(peer_id: int, display_name: String)
signal player_left_world(peer_id: int)
signal mobile_touch_input_updated(move_vec: Vector2, look_delta: Vector2)
signal mobile_action_pressed(action_name: String)

const DEFAULT_ONLINE_PORT := 9050
const MOBILE_SYNC_TICK_HZ := 15.0
const DESKTOP_SYNC_TICK_HZ := 30.0

var is_mobile_device: bool = false
var is_apple_silicon: bool = false
var is_mac_intel: bool = false
var is_windows_desktop: bool = false

var active_room_code: String = ""
var network_mode: String = "OFFLINE_SOLO"
var connected_peers: Dictionary = {}
var sync_accumulator: float = 0.0
var virtual_move_axis: Vector2 = Vector2.ZERO
var virtual_look_axis: Vector2 = Vector2.ZERO

func _ready() -> void:
	detect_runtime_hardware_platform()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func detect_runtime_hardware_platform() -> Dictionary:
	var os_name := OS.get_name()
	var arch_name := Engine.get_architecture_name()
	is_mobile_device = os_name in ["Android", "iOS"] or DisplayServer.is_touchscreen_available()
	is_windows_desktop = os_name == "Windows"
	is_apple_silicon = os_name == "macOS" and arch_name == "arm64"
	is_mac_intel = os_name == "macOS" and arch_name == "x86_64"
	return {
		"os": os_name,
		"architecture": arch_name,
		"is_mobile_touch": is_mobile_device,
		"is_windows": is_windows_desktop,
		"is_mac_apple_silicon": is_apple_silicon,
		"is_mac_intel": is_mac_intel
	}

func host_online_crossplay_session(port: int = DEFAULT_ONLINE_PORT, use_websocket_for_mobile: bool = true) -> String:
	if use_websocket_for_mobile:
		var ws_peer := WebSocketMultiplayerPeer.new()
		if ws_peer.create_server(port) != OK:
			return "ERROR_PORT_IN_USE"
		multiplayer.multiplayer_peer = ws_peer
	else:
		var enet_peer := ENetMultiplayerPeer.new()
		if enet_peer.create_server(port, 16) != OK:
			return "ERROR_PORT_IN_USE"
		multiplayer.multiplayer_peer = enet_peer

	network_mode = "ONLINE_HOST"
	active_room_code = "TAROS-" + str(randi_range(100000, 999999))
	online_session_started.emit(network_mode, active_room_code)
	return active_room_code

func join_online_crossplay_session(server_url: String, port: int = DEFAULT_ONLINE_PORT, use_websocket_for_mobile: bool = true) -> bool:
	if use_websocket_for_mobile:
		var ws_peer := WebSocketMultiplayerPeer.new()
		var full_url := server_url if server_url.begins_with("ws://") or server_url.begins_with("wss://") else "ws://%s:%d" % [server_url, port]
		if ws_peer.create_client(full_url) != OK:
			return false
		multiplayer.multiplayer_peer = ws_peer
	else:
		var enet_peer := ENetMultiplayerPeer.new()
		if enet_peer.create_client(server_url, port) != OK:
			return false
		multiplayer.multiplayer_peer = enet_peer

	network_mode = "ONLINE_CLIENT"
	online_session_started.emit(network_mode, server_url)
	return true

func broadcast_local_player_state(delta: float, player_state: Dictionary) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	var target_hz := MOBILE_SYNC_TICK_HZ if is_mobile_device else DESKTOP_SYNC_TICK_HZ
	sync_accumulator += delta
	if sync_accumulator >= (1.0 / target_hz):
		sync_accumulator = 0.0
		rpc("receive_remote_player_snapshot", multiplayer.get_unique_id(), player_state)

@rpc("any_peer", "unreliable_ordered")
func receive_remote_player_snapshot(peer_id: int, snapshot: Dictionary) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0 or sender_id != peer_id or peer_id == multiplayer.get_unique_id():
		return
	if not connected_peers.has(peer_id) or snapshot.size() > 16:
		return
	var safe := {
		"name": String(snapshot.get("name", "Traveler_%d" % peer_id)).left(32),
		"rot_y": clampf(float(snapshot.get("rot_y", 0.0)), -TAU * 2.0, TAU * 2.0),
		"race": String(snapshot.get("race", "Human")).left(24)
	}
	var raw_pos = snapshot.get("pos", Vector3.ZERO)
	if raw_pos is Vector3:
		var vp: Vector3 = raw_pos
		safe["pos"] = Vector3(clampf(vp.x, -1000.0, 1000.0), clampf(vp.y, -100.0, 1000.0), clampf(vp.z, -1000.0, 1000.0))
	elif raw_pos is Array and (raw_pos as Array).size() == 3:
		var ap: Array = raw_pos
		safe["pos"] = [clampf(float(ap[0]), -1000.0, 1000.0), clampf(float(ap[1]), -100.0, 1000.0), clampf(float(ap[2]), -1000.0, 1000.0)]
	connected_peers[peer_id] = safe

func set_mobile_virtual_stick(move_axis: Vector2, look_axis: Vector2) -> void:
	virtual_move_axis = move_axis.limit_length(1.0)
	virtual_look_axis = look_axis
	mobile_touch_input_updated.emit(virtual_move_axis, virtual_look_axis)

func build_mobile_touch_hud_overlay() -> Control:
	var overlay := Control.new()
	overlay.name = "MobileTouchHUD"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = is_mobile_device

	var action_labels := [
		{"name": "BtnInteract", "text": "INTERACT [E]", "action": "interact", "pos": Vector2(-315, -210)},
		{"name": "BtnGrapple", "text": "SWING", "action": "grapple", "pos": Vector2(-210, -180)},
		{"name": "BtnJump", "text": "JUMP", "action": "jump", "pos": Vector2(-115, -135)},
		{"name": "BtnAttack", "text": "STRIKE / FIRE", "action": "attack", "pos": Vector2(-225, -95)},
		{"name": "BtnParry", "text": "PARRY", "action": "parry", "pos": Vector2(-315, -135)},
		{"name": "BtnMapPing", "text": "MAP / PING", "action": "ping", "pos": Vector2(-130, -255)}
	]
	for item in action_labels:
		var btn := Button.new()
		btn.name = item["name"]
		btn.text = item["text"]
		btn.custom_minimum_size = Vector2(88, 54)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.position = item["pos"]
		var act_name: String = item["action"]
		btn.pressed.connect(func(): mobile_action_pressed.emit(act_name))
		overlay.add_child(btn)
	return overlay

func _on_peer_connected(peer_id: int) -> void:
	connected_peers[peer_id] = {"name": "Traveler_%d" % peer_id}
	player_joined_world.emit(peer_id, "Traveler_%d" % peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	connected_peers.erase(peer_id)
	player_left_world.emit(peer_id)
