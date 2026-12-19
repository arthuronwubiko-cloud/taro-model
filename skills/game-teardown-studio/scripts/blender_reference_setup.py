"""Set up a metric scene with REFERENCE collection and front/side image planes.
UNTESTED in Blender. Usage: blender -P blender_reference_setup.py -- front.png side.png [height_m]"""
import sys, math, bpy

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
front = args[0] if len(args) > 0 else None
side = args[1] if len(args) > 1 else None
height = float(args[2]) if len(args) > 2 else 2.0

scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0

for name in ("REFERENCE", "HIGH", "LOW", "EXPORT"):
    if name not in bpy.data.collections:
        col = bpy.data.collections.new(name)
        scene.collection.children.link(col)
ref_col = bpy.data.collections["REFERENCE"]

def add_plane(path, name, rot, loc):
    img = bpy.data.images.load(path)
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "IMAGE"
    obj.data = img
    obj.empty_display_size = height
    obj.rotation_euler = rot
    obj.location = loc
    obj.color = (1, 1, 1, 0.5)
    obj.show_in_front = False
    obj.hide_select = True
    ref_col.objects.link(obj)

if front:
    add_plane(front, "REF_front", (math.radians(90), 0, 0), (0, height, height / 2))
if side:
    add_plane(side, "REF_side", (math.radians(90), 0, math.radians(90)), (height, 0, height / 2))
print("Reference setup done. Adjust size/offset to match real dimensions.")
