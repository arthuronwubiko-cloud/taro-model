class_name OnlineCrossplayAndMobileSystem
extends Node

## Adaptive Mobile Touch Controls & Online Cross-Play Multiplayer System.

signal online_session_started(mode: String, room_code: String)
signal player_joined_world(peer_id: int, display_name: String)
signal player_left_world(peer_id: int)
signal roster_changed()
signal mobile_touch_input_updated(move_vec: Vector2, look_delta: Vector2)
signal mobile_action_pressed(action_name: String)
signal authoritative_player_state(peer_id: int, state: Dictionary)
signal authorized_combat_action(peer_id: int, action_name: String, target_position: Vector3, nonce: int)
signal authorized_world_edit(peer_id: int, edit_type: String, position: Vector3, nonce: int)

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
var muted_peers: Dictionary = {}
var blocked_peers: Dictionary = {}
var moderation_reports: Array[Dictionary] = []
var join_policy: String = "Room Code Only"
var pending_join_peers: Dictionary = {}
var sync_accumulator: float = 0.0
var _authoritative_states: Dictionary = {}
var _last_authoritative_positions: Dictionary = {}
var _combat_cooldowns: Dictionary = {}
var _world_edit_cooldowns: Dictionary = {}
var _world_edit_nonces: Dictionary = {}
var _local_sequence: int = 0
var _join_display_name: String = "Traveler"
var virtual_move_axis: Vector2 = Vector2.ZERO
var virtual_look_axis: Vector2 = Vector2.ZERO
var replicated_players_root: Node3D = null
var player_spawner: MultiplayerSpawner = null
var _peer_proxies: Dictionary = {}

func _ready() -> void:
	detect_runtime_hardware_platform()
	_ensure_replication_nodes()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _ensure_replication_nodes() -> void:
	if replicated_players_root == null:
		replicated_players_root = Node3D.new()
		replicated_players_root.name = "ReplicatedPlayers"
		add_child(replicated_players_root)
	if player_spawner == null:
		player_spawner = MultiplayerSpawner.new()
		player_spawner.name = "PlayerSpawner"
		player_spawner.spawn_path = NodePath("../ReplicatedPlayers")
		player_spawner.spawn_function = Callable(self, "_spawn_networked_player_proxy")
		add_child(player_spawner)


func _spawn_networked_player_proxy(data: Variant) -> Node:
	var d: Dictionary = data as Dictionary if data is Dictionary else {}
	var pid: int = int(d.get("peer_id", 1))
	var pname: String = String(d.get("display_name", "Traveler"))
	var pos: Vector3 = d.get("position", Vector3.ZERO) as Vector3
	var proxy := NetworkedPlayerProxy.new()
	proxy.configure_for_peer(pid, pname, pos)
	_peer_proxies[pid] = proxy
	return proxy


func spawn_replicated_peer(peer_id: int, display_name: String = "Traveler", initial_pos: Vector3 = Vector3.ZERO) -> NetworkedPlayerProxy:
	_ensure_replication_nodes()
	if _peer_proxies.has(peer_id) and is_instance_valid(_peer_proxies[peer_id]):
		return _peer_proxies[peer_id] as NetworkedPlayerProxy
	var payload := {"peer_id": peer_id, "display_name": display_name, "position": initial_pos}
	var spawned: Node = null
	if player_spawner != null and is_inside_tree() and multiplayer.multiplayer_peer != null:
		spawned = player_spawner.spawn(payload)
	else:
		spawned = _spawn_networked_player_proxy(payload)
		if replicated_players_root != null and spawned.get_parent() == null:
			replicated_players_root.add_child(spawned)
	return spawned as NetworkedPlayerProxy


func despawn_replicated_peer(peer_id: int) -> void:
	if _peer_proxies.has(peer_id):
		var proxy: Node = _peer_proxies[peer_id] as Node
		_peer_proxies.erase(peer_id)
		if proxy != null and is_instance_valid(proxy):
			proxy.queue_free()


func get_replicated_peer(peer_id: int) -> NetworkedPlayerProxy:
	if _peer_proxies.has(peer_id) and is_instance_valid(_peer_proxies[peer_id]):
		return _peer_proxies[peer_id] as NetworkedPlayerProxy
	return null


func _sync_proxy_state(peer_id: int, state: Dictionary) -> void:
	var proxy := get_replicated_peer(peer_id)
	if proxy == null:
		proxy = spawn_replicated_peer(peer_id, String(connected_peers.get(peer_id, "Peer_%d" % peer_id)))
	if proxy != null:
		var pos_v: Vector3 = state.get("position", Vector3.ZERO) as Vector3
		var yaw_f: float = float(state.get("yaw", 0.0))
		var anim_s: String = String(state.get("anim_state", "idle"))
		proxy.apply_authoritative_state(pos_v, yaw_f, anim_s)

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
		if ws_peer.create_server(port, "127.0.0.1") != OK:
			return "ERROR_PORT_IN_USE"
		multiplayer.multiplayer_peer = ws_peer
	else:
		var enet_peer := ENetMultiplayerPeer.new()
		enet_peer.set_bind_ip("127.0.0.1")
		if enet_peer.create_server(port, 16) != OK:
			return "ERROR_PORT_IN_USE"
		multiplayer.multiplayer_peer = enet_peer

	network_mode = "ONLINE_HOST"
	active_room_code = "TAROS-" + Crypto.new().generate_random_bytes(12).hex_encode().to_upper()
	pending_join_peers.clear()
	online_session_started.emit(network_mode, active_room_code)
	roster_changed.emit()
	return active_room_code

func join_online_crossplay_session(
	server_url: String,
	room_code: String,
	display_name: String = "Traveler",
	port: int = DEFAULT_ONLINE_PORT,
	use_websocket_for_mobile: bool = true
) -> bool:
	var normalized_url := server_url.strip_edges()
	var normalized_code := room_code.strip_edges()
	if normalized_url.is_empty() or normalized_code.is_empty():
		return false
	if use_websocket_for_mobile:
		var is_local := _is_local_server_url(normalized_url)
		if not normalized_url.begins_with("wss://") and not is_local:
			return false
	else:
		if not _is_local_server_url(normalized_url):
			return false
	if use_websocket_for_mobile:
		var ws_peer := WebSocketMultiplayerPeer.new()
		var full_url := normalized_url if normalized_url.begins_with("ws://") or normalized_url.begins_with("wss://") else "wss://%s:%d" % [normalized_url, port]
		if ws_peer.create_client(full_url) != OK:
			return false
		multiplayer.multiplayer_peer = ws_peer
	else:
		var enet_peer := ENetMultiplayerPeer.new()
		if enet_peer.create_client(normalized_url, port) != OK:
			return false
		multiplayer.multiplayer_peer = enet_peer

	network_mode = "ONLINE_CLIENT"
	active_room_code = normalized_code
	_join_display_name = display_name.left(32)
	online_session_started.emit(network_mode, normalized_url)
	roster_changed.emit()
	return true

func _is_local_server_url(server_url: String) -> bool:
	var host := server_url
	if host.begins_with("ws://"):
		host = host.substr(5)
	elif host.begins_with("wss://"):
		host = host.substr(6)
	host = host.split("/", true, 1)[0].split(":", true, 1)[0].to_lower()
	return host in ["localhost", "127.0.0.1", "::1"]

func disconnect_session() -> void:
	if multiplayer != null and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	connected_peers.clear()
	muted_peers.clear()
	pending_join_peers.clear()
	_authoritative_states.clear()
	_last_authoritative_positions.clear()
	_combat_cooldowns.clear()
	_world_edit_cooldowns.clear()
	_world_edit_nonces.clear()
	network_mode = "OFFLINE_SOLO"
	active_room_code = ""
	roster_changed.emit()

func toggle_mute_peer(peer_id: int) -> bool:
	if muted_peers.has(peer_id):
		muted_peers.erase(peer_id)
	else:
		muted_peers[peer_id] = true
	roster_changed.emit()
	return muted_peers.has(peer_id)

func is_peer_muted(peer_id: int) -> bool:
	return muted_peers.has(peer_id)

func toggle_block_peer(peer_id: int) -> bool:
	if blocked_peers.has(peer_id):
		blocked_peers.erase(peer_id)
	else:
		blocked_peers[peer_id] = true
		muted_peers[peer_id] = true
	roster_changed.emit()
	return blocked_peers.has(peer_id)

func is_peer_blocked(peer_id: int) -> bool:
	return blocked_peers.has(peer_id)

func kick_peer(peer_id: int) -> bool:
	if network_mode != "ONLINE_HOST" or not connected_peers.has(peer_id):
		return false
	if multiplayer != null and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
	connected_peers.erase(peer_id)
	player_left_world.emit(peer_id)
	roster_changed.emit()
	return true

func submit_moderation_report(target_label: String, reason: String, details: String, log_path: String = "user://moderation_reports.log") -> Dictionary:
	var entry := {
		"timestamp": Time.get_datetime_string_from_system(true),
		"mode": network_mode,
		"room_code": active_room_code,
		"target": target_label.strip_edges().left(64),
		"reason": reason.strip_edges().left(64),
		"details": details.strip_edges().left(320)
	}
	moderation_reports.append(entry)
	var line := JSON.stringify(entry)
	var file: FileAccess
	if FileAccess.file_exists(log_path):
		file = FileAccess.open(log_path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
			file.store_line(line)
			file.close()
	else:
		file = FileAccess.open(log_path, FileAccess.WRITE)
		if file != null:
			file.store_line(line)
			file.close()
	return {"ok": true, "entry": entry}

func broadcast_local_player_state(delta: float, player_state: Dictionary) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	var target_hz := MOBILE_SYNC_TICK_HZ if is_mobile_device else DESKTOP_SYNC_TICK_HZ
	sync_accumulator += delta
	if sync_accumulator >= (1.0 / target_hz):
		sync_accumulator = 0.0
		_local_sequence += 1
		var request := player_state.duplicate(true)
		request["sequence"] = _local_sequence
		if network_mode == "ONLINE_HOST":
			_accept_authoritative_player_state(multiplayer.get_unique_id(), request)
		else:
			rpc_id(1, "request_authoritative_player_state", multiplayer.get_unique_id(), request)

@rpc("any_peer", "unreliable_ordered")
func request_authoritative_player_state(peer_id: int, snapshot: Dictionary) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	if network_mode != "ONLINE_HOST":
		return
	if blocked_peers.has(peer_id):
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0 or sender_id != peer_id:
		return
	_accept_authoritative_player_state(peer_id, snapshot)

func _accept_authoritative_player_state(peer_id: int, snapshot: Dictionary) -> void:
	if peer_id != multiplayer.get_unique_id() and not connected_peers.has(peer_id):
		return
	if snapshot.size() > 20:
		return
	var safe := _sanitize_authoritative_snapshot(peer_id, snapshot)
	if safe.is_empty():
		return
	_authoritative_states[peer_id] = safe
	_sync_proxy_state(peer_id, safe)
	authoritative_player_state.emit(peer_id, safe)
	for remote_peer in connected_peers.keys():
		if int(remote_peer) != peer_id:
			rpc_id(int(remote_peer), "receive_authoritative_player_snapshot", peer_id, safe)

@rpc("authority", "reliable")
func receive_authoritative_player_snapshot(peer_id: int, snapshot: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1 or snapshot.size() > 20:
		return
	var safe := _sanitize_authoritative_snapshot(peer_id, snapshot)
	if safe.is_empty():
		return
	_authoritative_states[peer_id] = safe
	_sync_proxy_state(peer_id, safe)
	authoritative_player_state.emit(peer_id, safe)

func _sanitize_authoritative_snapshot(peer_id: int, snapshot: Dictionary) -> Dictionary:
	var sequence := int(snapshot.get("sequence", 0))
	var previous := _authoritative_states.get(peer_id, {}) as Dictionary
	if sequence > 0 and int(previous.get("sequence", 0)) >= sequence:
		return {}
	var safe := {
		"name": String(snapshot.get("name", "Traveler_%d" % peer_id)).left(32),
		"rot_y": clampf(float(snapshot.get("rot_y", 0.0)), -TAU * 2.0, TAU * 2.0),
		"race": String(snapshot.get("race", "Human")).left(24),
		"sequence": sequence
	}
	var raw_pos = snapshot.get("pos", Vector3.ZERO)
	if raw_pos is Vector3:
		var vp: Vector3 = raw_pos
		safe["pos"] = Vector3(clampf(vp.x, -1000.0, 1000.0), clampf(vp.y, -100.0, 100.0), clampf(vp.z, -1000.0, 1000.0))
	elif raw_pos is Array and (raw_pos as Array).size() == 3:
		var ap: Array = raw_pos
		safe["pos"] = [clampf(float(ap[0]), -1000.0, 1000.0), clampf(float(ap[1]), -100.0, 100.0), clampf(float(ap[2]), -1000.0, 1000.0)]
	else:
		return {}
	var candidate: Variant = safe["pos"]
	var candidate_pos: Vector3 = candidate if candidate is Vector3 else Vector3(float((candidate as Array)[0]), float((candidate as Array)[1]), float((candidate as Array)[2]))
	var previous_pos_raw: Variant = previous.get("pos", candidate_pos)
	var previous_pos: Vector3 = previous_pos_raw if previous_pos_raw is Vector3 else Vector3(float((previous_pos_raw as Array)[0]), float((previous_pos_raw as Array)[1]), float((previous_pos_raw as Array)[2]))
	var displacement: Vector3 = candidate_pos - previous_pos
	var max_step := 24.0
	if displacement.length() > max_step:
		candidate_pos = previous_pos + displacement.normalized() * max_step
		safe["pos"] = candidate_pos
		safe["corrected"] = true
	_last_authoritative_positions[peer_id] = candidate_pos
	_authoritative_states[peer_id] = safe
	return safe

func submit_authoritative_combat_action(action_name: String, target_position: Vector3, nonce: int) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	if network_mode == "ONLINE_HOST":
		_authorize_combat_action(multiplayer.get_unique_id(), action_name, target_position, nonce)
	else:
		rpc_id(1, "request_authoritative_combat_action", multiplayer.get_unique_id(), action_name, target_position, nonce)

@rpc("any_peer", "reliable")
func request_authoritative_combat_action(peer_id: int, action_name: String, target_position: Vector3, nonce: int) -> void:
	if network_mode != "ONLINE_HOST" or multiplayer.multiplayer_peer == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0 or sender_id != peer_id:
		return
	_authorize_combat_action(peer_id, action_name, target_position, nonce)

func _authorize_combat_action(peer_id: int, action_name: String, target_position: Vector3, nonce: int) -> void:
	if peer_id != multiplayer.get_unique_id() and not connected_peers.has(peer_id):
		return
	var action := action_name.to_lower().strip_edges()
	if action not in ["attack", "skill_z", "skill_x", "skill_c", "parry", "dodge"]:
		return
	var now := Time.get_ticks_msec()
	var cooldown := 180 if action == "attack" else 450
	if now - int(_combat_cooldowns.get(peer_id, 0)) < cooldown:
		return
	var state := _authoritative_states.get(peer_id, {}) as Dictionary
	var raw_pos: Variant = state.get("pos", Vector3.ZERO)
	var origin: Vector3 = raw_pos if raw_pos is Vector3 else Vector3(float((raw_pos as Array)[0]), float((raw_pos as Array)[1]), float((raw_pos as Array)[2]))
	if origin.distance_to(target_position) > 60.0:
		return
	_combat_cooldowns[peer_id] = now
	authorized_combat_action.emit(peer_id, action, target_position, clampi(nonce, 0, 2147483647))

func submit_authoritative_world_edit(edit_type: String, position: Vector3, nonce: int) -> void:
	if network_mode == "OFFLINE_SOLO" or multiplayer.multiplayer_peer == null:
		return
	if network_mode == "ONLINE_HOST":
		_authorize_world_edit(multiplayer.get_unique_id(), edit_type, position, nonce)
	else:
		rpc_id(1, "request_authoritative_world_edit", multiplayer.get_unique_id(), edit_type, position, nonce)

@rpc("any_peer", "reliable")
func request_authoritative_world_edit(peer_id: int, edit_type: String, position: Vector3, nonce: int) -> void:
	if network_mode != "ONLINE_HOST" or multiplayer.multiplayer_peer == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0 or sender_id != peer_id:
		return
	_authorize_world_edit(peer_id, edit_type, position, nonce)

func _authorize_world_edit(peer_id: int, edit_type: String, position: Vector3, nonce: int) -> void:
	if peer_id != multiplayer.get_unique_id() and not connected_peers.has(peer_id):
		return
	if not _is_world_edit_authorized(peer_id, edit_type, position, nonce):
		return
	var edit := edit_type.to_lower().strip_edges()
	var now := Time.get_ticks_msec()
	_world_edit_nonces[peer_id] = nonce
	_world_edit_cooldowns[peer_id] = now
	authorized_world_edit.emit(peer_id, edit, position, clampi(nonce, 0, 2147483647))

func _is_world_edit_authorized(peer_id: int, edit_type: String, position: Vector3, nonce: int) -> bool:
	var edit := edit_type.to_lower().strip_edges()
	if edit not in ["place", "mine", "terraform", "dismantle"]:
		return false
	if position.x != position.x or position.y != position.y or position.z != position.z:
		return false
	var previous_nonce := int(_world_edit_nonces.get(peer_id, 0))
	if nonce <= previous_nonce:
		return false
	var state := _authoritative_states.get(peer_id, {}) as Dictionary
	var raw_pos: Variant = state.get("pos", Vector3.ZERO)
	var origin: Vector3 = raw_pos if raw_pos is Vector3 else Vector3(float((raw_pos as Array)[0]), float((raw_pos as Array)[1]), float((raw_pos as Array)[2]))
	var interaction_radius := 6.0 if edit == "dismantle" else 7.5
	if origin.distance_to(position) > interaction_radius:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_world_edit_cooldowns.get(peer_id, 0)) < 120:
		return false
	if position.length() > 1000.0:
		return false
	return true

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
	if network_mode == "ONLINE_CLIENT":
		if peer_id == 1:
			rpc_id(1, "submit_room_join_request", active_room_code, _join_display_name)
		return
	if join_policy == "Solo Locked" and network_mode == "ONLINE_HOST" and multiplayer != null and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	if blocked_peers.has(peer_id) and network_mode == "ONLINE_HOST" and multiplayer != null and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	pending_join_peers[peer_id] = true

@rpc("any_peer", "reliable")
func submit_room_join_request(room_code: String, display_name: String) -> void:
	if network_mode != "ONLINE_HOST" or multiplayer.multiplayer_peer == null:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 0 or not pending_join_peers.has(peer_id):
		return
	if room_code.strip_edges() != active_room_code:
		pending_join_peers.erase(peer_id)
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	if join_policy == "Solo Locked" or blocked_peers.has(peer_id):
		pending_join_peers.erase(peer_id)
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	pending_join_peers.erase(peer_id)
	var safe_name := display_name.strip_edges().left(32)
	if safe_name.is_empty():
		safe_name = "Traveler_%d" % peer_id
	connected_peers[peer_id] = {"name": safe_name}
	player_joined_world.emit(peer_id, safe_name)
	roster_changed.emit()

func _on_peer_disconnected(peer_id: int) -> void:
	despawn_replicated_peer(peer_id)
	pending_join_peers.erase(peer_id)
	connected_peers.erase(peer_id)
	_authoritative_states.erase(peer_id)
	_last_authoritative_positions.erase(peer_id)
	_combat_cooldowns.erase(peer_id)
	_world_edit_cooldowns.erase(peer_id)
	_world_edit_nonces.erase(peer_id)
	player_left_world.emit(peer_id)
	roster_changed.emit()
