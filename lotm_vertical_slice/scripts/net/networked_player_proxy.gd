class_name NetworkedPlayerProxy
extends Node3D

## Replicated remote/local player proxy driven by Godot 4's MultiplayerSynchronizer (U9).
## Remote peers smoothly interpolate toward the latest authoritative `synced_position` and `synced_yaw`.

@export var peer_id: int = 1
@export var display_name: String = "Traveler"
@export var synced_position: Vector3 = Vector3.ZERO
@export var synced_yaw: float = 0.0
@export var synced_anim_state: String = "idle"

var synchronizer: MultiplayerSynchronizer = null
var _interp_speed: float = 14.0


func _init() -> void:
	synchronizer = MultiplayerSynchronizer.new()
	synchronizer.name = "MultiplayerSynchronizer"
	var cfg := SceneReplicationConfig.new()
	for prop_path: NodePath in [
		NodePath(".:synced_position"),
		NodePath(".:synced_yaw"),
		NodePath(".:synced_anim_state"),
		NodePath(".:display_name"),
	]:
		cfg.add_property(prop_path)
		cfg.property_set_replication_mode(prop_path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	synchronizer.replication_config = cfg
	add_child(synchronizer)


func configure_for_peer(id: int, p_name: String, initial_pos: Vector3 = Vector3.ZERO) -> void:
	peer_id = id
	name = "Peer_%d" % id
	display_name = p_name
	synced_position = initial_pos
	position = initial_pos
	# Server (peer 1) retains authority over replicated state so clients cannot spoof positions.
	set_multiplayer_authority(1)


func apply_authoritative_state(pos: Vector3, yaw: float, anim_state: String) -> void:
	synced_position = pos
	synced_yaw = yaw
	synced_anim_state = anim_state


func _process(delta: float) -> void:
	position = position.lerp(synced_position, clampf(delta * _interp_speed, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, synced_yaw, clampf(delta * _interp_speed, 0.0, 1.0))
