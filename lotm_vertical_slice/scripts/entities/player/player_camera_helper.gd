class_name PlayerCameraHelper
extends RefCounted

## Extracted SpringArm3D camera rig setup & wall-safe shoulder clamping (F5 + F12 strangler split).
## Coordinate-space contract: raycasts run in World Space on collision layer 1, excluding the player RID.

const DEFAULT_SPHERE_RADIUS: float = 0.25
const DEFAULT_COLLISION_MASK: int = 1


static func configure_spring_arm(arm: SpringArm3D, owner_rid: RID, distance: float, shoulder_offset: float) -> void:
	if arm == null:
		return
	var cam_sphere := SphereShape3D.new()
	cam_sphere.radius = DEFAULT_SPHERE_RADIUS
	arm.shape = cam_sphere
	arm.collision_mask = DEFAULT_COLLISION_MASK
	if owner_rid.is_valid():
		arm.add_excluded_object(owner_rid)
	arm.spring_length = distance
	arm.margin = DEFAULT_SPHERE_RADIUS
	arm.position = Vector3(shoulder_offset, 0.2, 0.0)


static func resolve_wall_safe_shoulder_x(
	owner_node: Node3D,
	cam_pivot: Node3D,
	owner_rid: RID,
	target_arm_x: float
) -> float:
	if absf(target_arm_x) <= 0.02 or owner_node == null or cam_pivot == null:
		return target_arm_x
	if not owner_node.is_inside_tree() or owner_node.get_world_3d() == null:
		return target_arm_x
	var space_state := owner_node.get_world_3d().direct_space_state
	if space_state == null:
		return target_arm_x
	var ray_from := cam_pivot.global_position + Vector3(0.0, 0.2, 0.0)
	var side_dir := cam_pivot.global_transform.basis.x * signf(target_arm_x)
	var ray_to := ray_from + side_dir * (absf(target_arm_x) + DEFAULT_SPHERE_RADIUS)
	var q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, DEFAULT_COLLISION_MASK, [owner_rid])
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit.is_empty():
		return target_arm_x
	var hit_pos: Vector3 = hit.get("position", ray_to) as Vector3
	var safe_dist := maxf(0.0, ray_from.distance_to(hit_pos) - DEFAULT_SPHERE_RADIUS)
	return signf(target_arm_x) * minf(absf(target_arm_x), safe_dist)
