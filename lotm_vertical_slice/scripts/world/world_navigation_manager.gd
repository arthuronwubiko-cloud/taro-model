class_name WorldNavigationManager
extends Node3D

## Builds and manages a walkable NavigationRegion3D + NavigationMesh over the
## terrain heightmap so EnemyEntity NavigationAgent3D nodes pathfind cleanly
## around steep slopes, water, and hub boundaries with RVO avoidance.

const MAX_WALKABLE_SLOPE_Y := 2.4
const MIN_WALKABLE_WATER_Y := 0.25

var nav_region: NavigationRegion3D = null
var nav_mesh: NavigationMesh = null
var built_half_extent: float = 0.0
var built_cell_size: float = 6.0
var built_polygon_count: int = 0


func build_region_from_height_callable(
	height_fn: Callable,
	center: Vector3 = Vector3.ZERO,
	half_extent: float = 72.0,
	cell_size: float = 6.0
) -> int:
	if nav_region == null or not is_instance_valid(nav_region):
		nav_region = NavigationRegion3D.new()
		nav_region.name = "WorldNavigationRegion3D"
		add_child(nav_region)

	var steps: int = maxi(2, int(round((half_extent * 2.0) / maxf(2.0, cell_size))))
	var actual_cell: float = (half_extent * 2.0) / float(steps)
	var verts := PackedVector3Array()
	var grid_stride: int = steps + 1
	verts.resize(grid_stride * grid_stride)

	for gz in range(grid_stride):
		var wz: float = center.z - half_extent + float(gz) * actual_cell
		for gx in range(grid_stride):
			var wx: float = center.x - half_extent + float(gx) * actual_cell
			var wy: float = float(height_fn.call(wx, wz)) if height_fn.is_valid() else 0.0
			verts[gz * grid_stride + gx] = Vector3(wx, wy, wz)

	nav_mesh = NavigationMesh.new()
	nav_mesh.set_vertices(verts)
	built_polygon_count = 0

	for gz in range(steps):
		for gx in range(steps):
			var i00: int = gz * grid_stride + gx
			var i10: int = i00 + 1
			var i01: int = (gz + 1) * grid_stride + gx
			var i11: int = i01 + 1
			var y00: float = verts[i00].y
			var y10: float = verts[i10].y
			var y01: float = verts[i01].y
			var y11: float = verts[i11].y
			var min_y: float = minf(minf(y00, y10), minf(y01, y11))
			var max_y: float = maxf(maxf(y00, y10), maxf(y01, y11))
			if min_y < MIN_WALKABLE_WATER_Y:
				continue
			if (max_y - min_y) > MAX_WALKABLE_SLOPE_Y:
				continue
			nav_mesh.add_polygon(PackedInt32Array([i00, i10, i11, i01]))
			built_polygon_count += 1

	nav_region.navigation_mesh = nav_mesh
	built_half_extent = half_extent
	built_cell_size = actual_cell
	return built_polygon_count


func build_region_from_world(world_ref: WorldManager, half_extent: float = 72.0, cell_size: float = 6.0) -> int:
	if world_ref == null:
		return build_region_from_height_callable(func(_x: float, _z: float) -> float: return 1.5, Vector3.ZERO, half_extent, cell_size)
	return build_region_from_height_callable(
		func(x: float, z: float) -> float: return world_ref.get_terrain_height(x, z),
		Vector3.ZERO,
		half_extent,
		cell_size
	)


func get_polygon_count() -> int:
	return built_polygon_count


func compute_path(from_pos: Vector3, to_pos: Vector3) -> PackedVector3Array:
	if not is_inside_tree() or get_world_3d() == null:
		return PackedVector3Array()
	var nav_map: RID = get_world_3d().navigation_map
	if not nav_map.is_valid():
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(nav_map, from_pos, to_pos, true)
