"""Bevel + weighted normals + smooth shading on selected meshes. UNTESTED in Blender.
Usage (inside Blender, objects selected): run script. Optional argv after --: bevel_width segments"""
import sys, bpy

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
width = float(args[0]) if args else 0.002
segments = int(args[1]) if len(args) > 1 else 2

for o in bpy.context.selected_objects:
    if o.type != "MESH":
        continue
    if "Pro_Bevel" not in o.modifiers:
        m = o.modifiers.new("Pro_Bevel", "BEVEL")
        m.width = width
        m.segments = segments
        m.limit_method = "ANGLE"
    if "Pro_WN" not in o.modifiers:
        o.modifiers.new("Pro_WN", "WEIGHTED_NORMAL")
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth()
    print("Finished", o.name)
