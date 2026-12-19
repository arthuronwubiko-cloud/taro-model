"""Audit selected (or all) mesh objects against a budget. UNTESTED in Blender.
Usage: blender -b file.blend -P blender_mesh_audit.py -- [max_tris]"""
import sys, bpy, bmesh

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
max_tris = int(args[0]) if args else 5000

objs = [o for o in (bpy.context.selected_objects or bpy.context.scene.objects) if o.type == "MESH"]
total = 0
for o in objs:
    bm = bmesh.new()
    bm.from_mesh(o.data)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    ngons = sum(1 for f in bm.faces if len(f.verts) > 4)
    loose = sum(1 for v in bm.verts if not v.link_edges)
    bm.free()
    total += tris
    issues = []
    if tuple(round(s, 4) for s in o.scale) != (1.0, 1.0, 1.0):
        issues.append("unapplied scale")
    if not o.data.uv_layers:
        issues.append("no UVs")
    if ngons:
        issues.append(f"{ngons} n-gons")
    if loose:
        issues.append(f"{loose} loose verts")
    print(f"{o.name}: {tris} tris" + (" | " + ", ".join(issues) if issues else " | ok"))
print(f"TOTAL {total} tris (budget {max_tris}) -> {'OVER' if total > max_tris else 'within budget'}")
