"""Prepare organic base meshes for sculpting: bake modifiers, optional voxel remesh, smooth shading,
add a Multires modifier. UNTESTED in Blender. Run on a copy.
Usage inside Blender with objects selected, or:
  blender -b file.blend -P blender_organic_finish.py -- [voxel_size_m] [multires_levels]
voxel_size 0 skips remesh (e.g. 0.01 = 1 cm voxels)."""
import sys, bpy

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
voxel = float(args[0]) if args else 0.0
levels = int(args[1]) if len(args) > 1 else 2

for o in list(bpy.context.selected_objects or bpy.context.scene.objects):
    if o.type != "MESH":
        continue
    deps = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(o.evaluated_get(deps))
    o.modifiers.clear()
    o.data = new
    for p in new.polygons:
        p.use_smooth = True
    if voxel > 0:
        o.data.remesh_voxel_size = voxel
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.voxel_remesh()
    mr = o.modifiers.new("Multires", "MULTIRES")
    bpy.context.view_layer.objects.active = o
    for _ in range(levels):
        bpy.ops.object.multires_subdivide(modifier=mr.name, mode="CATMULL_CLARK")
    print("Sculpt-ready:", o.name, "verts:", len(o.data.vertices))
