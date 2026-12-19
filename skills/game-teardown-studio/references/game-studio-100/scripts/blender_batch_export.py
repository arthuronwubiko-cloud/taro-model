"""Export each top-level collection as its own .glb. UNTESTED across all Blender versions.
Usage: blender -b file.blend -P blender_batch_export.py -- /output/dir
Run on a copy of your file."""
import sys, os, bpy

argv = sys.argv
out_dir = argv[argv.index("--") + 1] if "--" in argv else os.path.join(os.path.dirname(bpy.data.filepath), "export")
os.makedirs(out_dir, exist_ok=True)

for col in bpy.context.scene.collection.children:
    meshes = [o for o in col.all_objects if o.type == "MESH"]
    if not meshes:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    path = os.path.join(out_dir, f"{col.name}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    print("Exported", path)
