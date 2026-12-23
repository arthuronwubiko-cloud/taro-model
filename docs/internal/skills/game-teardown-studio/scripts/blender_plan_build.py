"""Build a 3D model in Blender from a plan.json (see references/plan-schema.md).
UNTESTED in Blender (written against Blender 3.x/4.x API concepts). Run on a copy of your work.

Usage:  blender -b -P blender_plan_build.py -- plan.json out_dir
Outputs in out_dir: <name>.blend, <name>.glb (or .fbx), <name>_report.json, <name>_<view>.png previews.
Inside a live Blender (e.g. via a Blender MCP server), set sys.argv = ["blender", "--", "plan.json", "out_dir"] first.
"""
import sys, os, json, math
import bpy, bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import plan_tools


# ---------- geometry builders (bmesh, no bpy.ops context needed) ----------
def _create_cone(bm, segments, r1, r2, depth):
    try:
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=r1, radius2=r2, depth=depth)
    except TypeError:  # older Blender used diameter1/diameter2
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, diameter1=r1, diameter2=r2, depth=depth)


def _create_sphere(bm, segments, rings, radius):
    try:
        bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    except TypeError:
        bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, diameter=radius)


def _prism(bm, points, depth, plane):
    h = depth / 2.0

    def v(p, s):
        a, b = p
        if plane == "xz":
            return (a, s * h, b)
        if plane == "xy":
            return (a, b, s * h)
        return (s * h, a, b)  # "yz"

    front = [bm.verts.new(v(p, -1)) for p in points]
    back = [bm.verts.new(v(p, 1)) for p in points]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))


def _lathe(bm, profile, segments):
    verts = [bm.verts.new((r, 0.0, z)) for r, z in profile]
    edges = [bm.edges.new((verts[i], verts[i + 1])) for i in range(len(verts) - 1)]
    bmesh.ops.spin(bm, geom=verts + edges, cent=(0, 0, 0), axis=(0, 0, 1),
                   angle=2 * math.pi, steps=segments, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)


def _radius(r):
    return (r, r) if isinstance(r, (int, float)) else (r[0], r[1])


def _loft(bm, part):
    from mathutils import Vector
    secs, seg = part["sections"], int(part.get("segments", 8))
    pts = [Vector(s["pos"]) for s in secs]
    n, rings = len(pts), []
    for i, s in enumerate(secs):
        t = (pts[1] - pts[0]) if i == 0 else (pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1])
        t.normalize()
        ref = Vector((0, 0, 1)) if abs(t.dot(Vector((0, 0, 1)))) < 0.95 else Vector((1, 0, 0))
        side = t.cross(ref).normalized()
        up = side.cross(t).normalized()
        rx, ry = _radius(s["radius"])
        rings.append([bm.verts.new(pts[i] + side * (math.cos(2 * math.pi * k / seg) * rx) + up * (math.sin(2 * math.pi * k / seg) * ry))
                      for k in range(seg)])
    for i in range(n - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if part.get("caps", True):
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])


def _skin(bm, part):
    layer = bm.verts.layers.skin.verify()
    vmap = {}
    for nd in part["nodes"]:
        v = bm.verts.new(nd["pos"])
        rx, ry = _radius(nd["radius"])
        v[layer].radius = (rx, ry)
        vmap[nd["id"]] = v
    for a, b in part["edges"]:
        bm.edges.new((vmap[a], vmap[b]))
    vmap[part.get("root", part["nodes"][0]["id"])][layer].use_root = True


def _jitter(bm, spec):
    import random
    rnd = random.Random(spec.get("seed", 0))
    amt = spec.get("amount", 0.01)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * rnd.uniform(-amt, amt)


def make_bmesh(part):
    bm = bmesh.new()
    sh = part["shape"]
    seg = int(part.get("segments", 16))
    if sh == "box":
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=tuple(part["size"]), verts=bm.verts)
    elif sh == "cylinder":
        _create_cone(bm, seg, part["radius"], part["radius"], part["depth"])
    elif sh == "cone":
        _create_cone(bm, seg, part["radius1"], part.get("radius2", 0.0), part["depth"])
    elif sh == "sphere":
        _create_sphere(bm, seg, int(part.get("rings", 8)), part["radius"])
    elif sh == "prism":
        _prism(bm, part["points"], part["depth"], part.get("plane", "xz"))
    elif sh == "lathe":
        _lathe(bm, part["profile"], seg)
    elif sh == "loft":
        _loft(bm, part)
    elif sh == "skin":
        _skin(bm, part)
    elif sh == "anime_body":
        import anime_body_builder
        anime_body_builder.build_anime_body(bm, part)
    elif sh == "procedural_mesh":
        bname = part["builder"]
        if bname.startswith("creature_"):
            import creature_builder
            creature_builder.build_procedural_part(bm, part)
        else:
            import weapon_prop_builder
            weapon_prop_builder.build_procedural_part(bm, part)
    if part.get("jitter"):
        _jitter(bm, part["jitter"])
    if bm.faces:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


# ---------- scene helpers ----------
def _srgb_to_lin(x):
    return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4


def make_material(name, spec):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    raw_c = list(spec.get("color", [0.8, 0.8, 0.8]))[:3]
    if spec.get("linear"):
        c = raw_c + [1.0]
    else:
        c = [_srgb_to_lin(v) for v in raw_c] + [1.0]
    if bsdf:
        bsdf.inputs["Base Color"].default_value = c
        bsdf.inputs["Metallic"].default_value = spec.get("metallic", 0.0)
        bsdf.inputs["Roughness"].default_value = spec.get("roughness", 0.6)
        em = spec.get("emission")
        if em is not None:
            raw_em = list(em)[:3]
            if spec.get("linear"):
                em_c = raw_em + [1.0]
            else:
                em_c = [_srgb_to_lin(v) for v in raw_em] + [1.0]
            for sock in ("Emission Color", "Emission"):
                if sock in bsdf.inputs:
                    bsdf.inputs[sock].default_value = em_c
                    break
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = float(spec.get("emission_strength", 1.0))
    mat.diffuse_color = c
    return mat


def add_modifiers(obj, part, shading):
    if part["shape"] == "skin":
        sk = obj.modifiers.new("Skin", "SKIN")
        sk.use_smooth_shade = True
        sk.use_x_symmetry = True
        sk.branch_smoothing = part.get("smooth", 0.5)
        ss = obj.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = ss.render_levels = int(part.get("subdiv", 2))
        return
    if part["shape"] == "anime_body":
        ss = obj.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = ss.render_levels = int(part.get("subdiv", 1))
        return
    if part["shape"] == "procedural_mesh":
        sub = int(part.get("subdiv", 0))
        if sub > 0:
            ss = obj.modifiers.new("Subsurf", "SUBSURF")
            ss.levels = ss.render_levels = sub
        if part.get("bevel"):
            m = obj.modifiers.new("Bevel", "BEVEL")
            m.width = part["bevel"]
            m.segments = int(part.get("bevel_segments", 2))
            m.limit_method = "ANGLE"
        if shading == "smooth":
            obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        return
    if part.get("mirror"):
        m = obj.modifiers.new("Mirror", "MIRROR")
        for i, ax in enumerate("xyz"):
            m.use_axis[i] = ax in part["mirror"]
    if part.get("array"):
        a = part["array"]
        m = obj.modifiers.new("Array", "ARRAY")
        m.count = int(a.get("count", 2))
        m.use_relative_offset = False
        m.use_constant_offset = True
        m.constant_offset_displace = a.get("offset", (0.1, 0, 0))
    if part.get("bevel"):
        m = obj.modifiers.new("Bevel", "BEVEL")
        m.width = part["bevel"]
        m.segments = int(part.get("bevel_segments", 2))
        m.limit_method = "ANGLE"
    if shading == "smooth":
        obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")


def make_part(part, col, root, mats, shading):
    bm = make_bmesh(part)
    mesh = bpy.data.meshes.new(part["name"])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(part["name"], mesh)
    col.objects.link(obj)
    obj.location = part.get("location", (0, 0, 0))
    obj.rotation_euler = [math.radians(a) for a in part.get("rotation_deg", (0, 0, 0))]
    if "scale" in part:
        obj.scale = part["scale"]
    obj.parent = root
    if part.get("material"):
        obj["plan_material"] = str(part["material"])
        if part["material"] in mats:
            mesh.materials.append(mats[part["material"]])
    if part.get("rigid_bone"):
        obj["rigid_bone"] = str(part["rigid_bone"])
    if part.get("preserve_uv"):
        obj["preserve_uv"] = True
    for poly in mesh.polygons:
        poly.use_smooth = shading == "smooth"
    if shading == "smooth":
        try:
            mesh.use_auto_smooth = True  # needed before Blender 4.1 for Weighted Normal
        except AttributeError:
            pass
    add_modifiers(obj, part, shading)
    return obj


def bake_modifiers(obj):
    """Replace the object's mesh with its evaluated result and drop modifiers (needed before auto-weights)."""
    deps = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    obj.modifiers.clear()
    old = obj.data
    obj.data = new
    for poly in new.polygons:
        poly.use_smooth = True
    return old


def apply_sculpt_remesh(plan, objs):
    """Fuse listed anatomical blockout parts into one seamless, watertight mesh via Voxel Remesh + Smooth + JointBlend + Decimate."""
    cfg = plan.get("sculpt_remesh")
    if not cfg:
        return objs
    by_name = {o.name: o for o in objs}
    target = by_name.get(cfg.get("target", "body"))
    merge_names = [n for n in cfg.get("merge", []) if n in by_name]
    if target is None or len(merge_names) < 1:
        return objs
    merge_objs = [by_name[n] for n in merge_names]
    removed = set(merge_names) - {target.name}
    kept = [o for o in objs if o.name not in removed]
    for o in merge_objs:
        bake_modifiers(o)
    if len(merge_objs) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in merge_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = target
        bpy.ops.object.join()

    rm = target.modifiers.new("SculptRemesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = float(cfg.get("voxel_size", 0.012))
    rm.use_smooth_shade = True
    sm = target.modifiers.new("SculptSmooth", "SMOOTH")
    sm.factor = float(cfg.get("smooth_factor", 0.5))
    sm.iterations = int(cfg.get("smooth_iterations", 6))
    bake_modifiers(target)

    # Targeted joint-zone smoothing (shoulders, pelvic saddle, ankles) shielding sculpted face & hands
    joint_iters = int(cfg.get("joint_smooth_iterations", 0))
    if joint_iters > 0:
        import anime_body_builder
        body_part = next((p for p in plan.get("parts", []) if p.get("name") == target.name), {})
        fem = (body_part.get("body_type") == "anime_female")
        h = float(body_part.get("height", 1.68 if fem else 1.82))
        vg = target.vertex_groups.get("joint_blend") or target.vertex_groups.new(name="joint_blend")
        for v in target.data.vertices:
            w = anime_body_builder.compute_joint_blend_weight(v.co, fem, h)
            if w > 0.005:
                vg.add([v.index], w, "REPLACE")
        js = target.modifiers.new("JointSmooth", "SMOOTH")
        js.factor = float(cfg.get("joint_smooth_factor", 0.85))
        js.iterations = joint_iters
        js.vertex_group = vg.name
        bake_modifiers(target)
        if "joint_blend" in target.vertex_groups:
            target.vertex_groups.remove(target.vertex_groups["joint_blend"])

    # Decimate to target triangle budget while keeping clean silhouettes
    target_tris = int(cfg.get("target_tris", 0))
    cur_tris = sum(len(p.vertices) - 2 for p in target.data.polygons)
    if target_tris > 0 and cur_tris > target_tris:
        dec = target.modifiers.new("SculptDecimate", "DECIMATE")
        dec.ratio = max(0.05, min(1.0, float(target_tris) / float(cur_tris)))
        bake_modifiers(target)

    target.data.validate(clean_customdata=False)
    return kept


def _transfer_weights_kdtree(src_obj, dst_obj, limit=4):
    """Transfer normalized vertex group weights from src_obj to dst_obj using inverse-distance 4-NN KDTree."""
    from mathutils.kdtree import KDTree
    src_verts = src_obj.data.vertices
    n_src = len(src_verts)
    if n_src == 0 or not src_obj.vertex_groups:
        return False
    kd = KDTree(n_src)
    for idx, v in enumerate(src_verts):
        kd.insert(v.co, idx)
    kd.balance()

    vg_names = [vg.name for vg in src_obj.vertex_groups]
    dst_vgs = {}
    for gname in vg_names:
        dst_vgs[gname] = dst_obj.vertex_groups.get(gname) or dst_obj.vertex_groups.new(name=gname)

    src_group_lookup = {vg.index: vg.name for vg in src_obj.vertex_groups}
    for v in dst_obj.data.vertices:
        nearest = kd.find_n(v.co, 4)
        accum = {}
        for _co, s_idx, dist in nearest:
            inv_w = 1.0 / max(dist * dist, 1e-8)
            for g in src_verts[s_idx].groups:
                gname = src_group_lookup.get(g.group)
                if gname:
                    accum[gname] = accum.get(gname, 0.0) + g.weight * inv_w
        if not accum:
            continue
        top = sorted(accum.items(), key=lambda kv: kv[1], reverse=True)[:limit]
        tot = sum(w for _n, w in top)
        if tot > 0.0:
            for gname, w in top:
                dst_vgs[gname].add([v.index], w / tot, "REPLACE")
    return True


def build_rig(plan, col, objs_by_name):
    """Create an armature from the plan's skin graph, auto-weight the body, and transfer/bind hair, face & layered clothes."""
    rig = plan.get("rig")
    if not rig or rig.get("type") != "from_skin":
        return None
    src = next(p for p in plan["parts"] if p["name"] == rig["source"])
    bones = plan_tools.bones_from_skin(src)
    arm_data = bpy.data.armatures.new(plan["name"] + "_armature")
    arm = bpy.data.objects.new(plan["name"] + "_rig", arm_data)
    col.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for b in bones:
        e = arm_data.edit_bones.new(b["name"])
        e.head, e.tail = b["head"], b["tail"]
        eb[b["name"]] = e
    for b in bones:
        if b["parent"]:
            eb[b["name"]].use_connect = False
            eb[b["name"]].parent = eb[b["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    body = objs_by_name[rig["source"]]
    bake_modifiers(body)
    rigid_map = rig.get("rigid", {})
    try:
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        arm.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
        bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    except Exception as exc:
        print(f"WARN: auto weights failed on {body.name}:", exc)

    if rig.get("weight_all"):
        head_bone = "head_base" if "head_base" in arm_data.bones else ("neck" if "neck" in arm_data.bones else bones[0]["name"])
        for name, o in objs_by_name.items():
            if o is body or name in rigid_map or o.type != "MESH":
                continue
            bake_modifiers(o)
            mw = o.matrix_world.copy()
            if name.startswith("face_") or name.startswith("hair_"):
                vg = o.vertex_groups.get(head_bone) or o.vertex_groups.new(name=head_bone)
                if len(o.data.vertices) > 0:
                    vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
            else:
                _transfer_weights_kdtree(body, o, limit=4)
            o.parent = arm
            o.matrix_world = mw
            arm_mod = o.modifiers.new("Armature", "ARMATURE")
            arm_mod.object = arm

    for part_name, bone_name in rigid_map.items():
        o = objs_by_name.get(part_name)
        if o is not None and bone_name in arm_data.bones:
            mw = o.matrix_world.copy()
            o.parent, o.parent_type, o.parent_bone = arm, "BONE", bone_name
            o.matrix_world = mw
    return arm


def count_tris(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    total, per = 0, {}
    for o in objs:
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        t = sum(len(p.vertices) - 2 for p in me.polygons)
        eo.to_mesh_clear()
        per[o.name] = t
        total += t
    return total, per


def render_previews(plan, objs, out_dir):
    from mathutils import Vector
    pv = plan.get("preview")
    if not pv:
        return []
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    center = (mn + mx) / 2.0
    h_span = max(mx.z - mn.z, 0.05)
    w_span = max(mx.x - mn.x, mx.y - mn.y, 0.05)
    span = max(h_span, w_span)

    scene = bpy.context.scene
    res = int(pv.get("res", 768))
    scene.render.resolution_x = scene.render.resolution_y = res
    scene.render.image_settings.file_format = "PNG"

    target = bpy.data.objects.new("PreviewTarget", None)
    target.location = center
    scene.collection.objects.link(target)
    cam_data = bpy.data.cameras.new("PreviewCam")

    if pv.get("engine") == "CYCLES":
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        has_oidn = bool(getattr(bpy.app.build_options, "openimagedenoise", False))
        scene.cycles.samples = int(pv.get("samples", 24))
        scene.cycles.use_adaptive_sampling = True
        scene.cycles.adaptive_threshold = 0.035
        scene.cycles.max_bounces = 3
        scene.cycles.diffuse_bounces = 1
        scene.cycles.glossy_bounces = 2
        scene.cycles.transmission_bounces = 1
        scene.cycles.volume_bounces = 0
        scene.cycles.sample_clamp_indirect = 3.0
        try:
            scene.cycles.use_denoising = has_oidn
            if has_oidn:
                scene.cycles.denoiser = "OPENIMAGEDENOISE"
        except Exception:
            pass
        if not scene.world:
            scene.world = bpy.data.worlds.new("StudioWorld")
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.035, 0.039, 0.048, 1.0)
            bg.inputs["Strength"].default_value = 0.75

        light_specs = [
            ("StudioKey",  (-1.15 * span, -1.65 * span, center.z + 0.85 * span), (1.0, 0.96, 0.90), 72.0 * span * span, 1.35 * span),
            ("StudioFill", ( 1.45 * span, -1.30 * span, center.z + 0.30 * span), (0.76, 0.86, 1.0), 30.0 * span * span, 1.80 * span),
            ("StudioRim",  ( 0.25 * span,  1.65 * span, center.z + 0.90 * span), (0.94, 0.97, 1.0), 54.0 * span * span, 1.20 * span),
        ]
        for lname, lpos, lcol, lpow, lsize in light_specs:
            ld = bpy.data.lights.new(lname, type="AREA")
            ld.energy = lpow
            ld.color = lcol
            ld.size = lsize
            lo = bpy.data.objects.new(lname, ld)
            lo.location = lpos
            scene.collection.objects.link(lo)
            ltrk = lo.constraints.new("TRACK_TO")
            ltrk.target, ltrk.track_axis, ltrk.up_axis = target, "TRACK_NEGATIVE_Z", "UP_Y"

        cam_data.lens = 85.0
        cam_data.sensor_width = 36.0
        cam_dist = max(h_span, w_span * 1.05) * (85.0 / 36.0) * 1.14
    else:
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.color_type = "MATERIAL"
        try:
            scene.display.shading.show_cavity = True
            scene.display.shading.cavity_type = "BOTH"
            scene.display.shading.cavity_ridge_factor = 1.2
            scene.display.shading.cavity_valley_factor = 1.2
        except AttributeError:
            pass
        cam_data.lens = 50.0
        cam_dist = max((mx - mn).length, 0.05) * 1.65

    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    trk = cam.constraints.new("TRACK_TO")
    trk.target, trk.track_axis, trk.up_axis = target, "TRACK_NEGATIVE_Z", "UP_Y"
    dirs = {"front": (0, -1, 0.04), "side": (1, 0, 0.04), "back": (0, 1, 0.04),
            "top": (0, -0.01, 1), "three_quarter": (0.72, -1, 0.12),
            "closeup": (0.32, -1.0, 0.08), "viewer_high": (0.28, -0.82, 0.72),
            "posed": (0.74, -1.0, 0.16)}
    orig_target = target.location.copy()
    is_humanoid = any(p.get("shape") == "anime_body" for p in plan.get("parts", [])) or plan.get("name", "") in ("ogre", "goblin")
    if is_humanoid:
        cu_target = Vector((center.x, center.y, mn.z + 0.79 * h_span))
    else:
        cu_target = Vector((center.x, mn.y + 0.28 * (mx.y - mn.y), mn.z + 0.62 * h_span))
    vh_target = Vector((center.x, center.y, mn.z + 0.56 * h_span))
    lens_scale = (cam_data.lens / cam_data.sensor_width) * 1.14 if pv.get("engine") == "CYCLES" else 1.65
    cu_dist = max(0.46 * h_span, w_span * 0.56) * lens_scale
    written = []
    arm = next((o for o in scene.objects if o.type == "ARMATURE" and o.parent is not None), None)
    if arm is not None:
        if arm.animation_data is not None:
            arm.animation_data.action = None
            for nla_trk in arm.animation_data.nla_tracks:
                nla_trk.mute = True
        for pb in arm.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)
    for o in scene.objects:
        if o.type == "MESH" and o.data and getattr(o.data, "shape_keys", None):
            sk = o.data.shape_keys
            if sk.animation_data:
                sk.animation_data.action = None
                for sk_tr in sk.animation_data.nla_tracks:
                    sk_tr.mute = True
            for kb in sk.key_blocks:
                if kb.name != "Basis":
                    kb.value = 0.0
    scene.frame_set(1)
    bpy.context.view_layer.update()

    for view in pv.get("views", ["front", "three_quarter", "side"]):
        d = Vector(dirs.get(view, dirs["three_quarter"])).normalized()
        pose_action = None
        unmuted_sk_tracks = []
        if view == "posed" and arm is not None and arm.animation_data is not None:
            preferred = (
                "hero_pose", "attack_pose", "roar_pose", "strike_pose", "threat_pose",
                "draw_hold", "cock_load", "cast_spin", "cock_aim", "charge_open",
                "swing_stride", "reel_fight", "door_open", "pose",
            )
            for tok in preferred:
                for nla_trk in arm.animation_data.nla_tracks:
                    for st in nla_trk.strips:
                        if st.action and tok in st.action.name.lower():
                            pose_action = st.action
                            break
                    if pose_action is not None:
                        break
                if pose_action is not None:
                    break
            if pose_action is None and arm.animation_data.nla_tracks:
                last_trk = arm.animation_data.nla_tracks[-1]
                if last_trk.strips:
                    pose_action = last_trk.strips[0].action
            if pose_action is not None:
                arm.animation_data.action = pose_action
                f0, f1 = pose_action.frame_range
                target_f = int(round(f0 + 0.65 * (f1 - f0)))
                for o in scene.objects:
                    if o.type == "MESH" and o.data and getattr(o.data, "shape_keys", None):
                        sk = o.data.shape_keys
                        if sk.animation_data:
                            for sk_tr in sk.animation_data.nla_tracks:
                                if sk_tr.name == pose_action.name and sk_tr.mute:
                                    sk_tr.mute = False
                                    unmuted_sk_tracks.append((sk, sk_tr))
                scene.frame_set(target_f)
        if view == "closeup":
            target.location = cu_target
            cam.location = cu_target + d * cu_dist
        elif view == "viewer_high":
            target.location = vh_target
            cam.location = vh_target + d * (0.84 * cam_dist)
        elif view == "posed":
            target.location = orig_target
            cam.location = orig_target + d * (1.06 * cam_dist)
        else:
            target.location = orig_target
            cam.location = orig_target + d * cam_dist
        bpy.context.view_layer.update()
        path = os.path.join(out_dir, f"{plan['name']}_{view}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        written.append(path)
        if pose_action is not None and arm is not None:
            for sk, sk_tr in unmuted_sk_tracks:
                sk_tr.mute = True
                for kb in sk.key_blocks:
                    if kb.name != "Basis":
                        kb.value = 0.0
            arm.animation_data.action = None
            for pb in arm.pose.bones:
                pb.location = (0.0, 0.0, 0.0)
                pb.rotation_euler = (0.0, 0.0, 0.0)
                pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
                pb.scale = (1.0, 1.0, 1.0)
            scene.frame_set(1)
            bpy.context.view_layer.update()
    return written


def purge_scene_and_orphans():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col, do_unlink=True)
    for store in (
        bpy.data.meshes, bpy.data.materials, bpy.data.images,
        bpy.data.armatures, bpy.data.actions, bpy.data.cameras,
        bpy.data.lights, bpy.data.worlds,
    ):
        for item in list(store):
            if item.users == 0:
                store.remove(item)


def build_plan(plan, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    errs, warns = plan_tools.validate(plan)
    for w in warns:
        print("WARN:", w)
    if errs:
        for e in errs:
            print("ERROR:", e)
        raise ValueError(f"Plan invalid for {plan.get('name')}: {errs}")

    if plan.get("clean_scene", True):
        purge_scene_and_orphans()
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    name = plan["name"]
    col = bpy.data.collections.new(name)
    scene.collection.children.link(col)
    root = bpy.data.objects.new(name + "_root", None)
    col.objects.link(root)
    mats = {k: make_material(k, v) for k, v in plan.get("materials", {}).items()}
    shading = plan.get("shading", "smooth")
    objs = [make_part(p, col, root, mats, shading) for p in plan["parts"]]
    objs = apply_sculpt_remesh(plan, objs)

    for o in objs:
        if o.modifiers:
            old_mesh = bake_modifiers(o)
            bpy.data.meshes.remove(old_mesh, do_unlink=True)
        if tuple(round(sv, 4) for sv in o.scale) != (1.0, 1.0, 1.0):
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            bpy.ops.object.select_all(action="DESELECT")

    body_part = next((p for p in plan["parts"] if p.get("shape") == "anime_body"), None)
    if plan.get("full_character_style") and body_part is not None:
        import anime_character_style
        objs += anime_character_style.build_full_character_style(plan, body_part, col, root, make_material)

    for o in objs:
        if o.type == "MESH" and o.data and len(o.data.polygons) > 0:
            bm_c = bmesh.new()
            bm_c.from_mesh(o.data)
            bmesh.ops.dissolve_degenerate(bm_c, dist=1e-5, edges=bm_c.edges[:])
            tiny_f = [f for f in bm_c.faces if f.calc_area() < 1e-9]
            if tiny_f:
                bmesh.ops.delete(bm_c, geom=tiny_f, context="FACES_ONLY")
            bm_c.to_mesh(o.data)
            bm_c.free()
            o.data.update()

    if body_part is not None and (plan.get("full_character_style") or name.startswith("human_anime_")):
        import anime_pbr_baker
        fem_p = (body_part.get("body_type") == "anime_female")
        h_p = float(body_part.get("height", 1.68 if fem_p else 1.82))
        heads_p = float(body_part.get("heads", 7.65 if fem_p else 7.55))
        body_obj = next((o for o in objs if o.name == body_part["name"]), None)
        if not plan.get("skip_pbr"):
            anime_pbr_baker.bake_and_apply_character_pbr(
                objs, body_obj, fem_p, h_p, heads_p, body_part["proportions"],
                out_dir, name, is_bare=not bool(plan.get("full_character_style")),
            )
        import anime_character_style
        if hasattr(anime_character_style, "apply_anime_face_normals") and body_obj is not None:
            anime_character_style.apply_anime_face_normals(body_obj, body_part["proportions"], fem_p, h_p, heads_p)
    elif not plan.get("skip_pbr"):
        import universal_pbr_baker
        universal_pbr_baker.bake_and_apply_universal_pbr(plan, objs, out_dir, name)

    rig_cfg = plan.get("rig") or {}
    if rig_cfg.get("type") in ("human_studio", "creature_studio", "mechanical") or plan.get("articulation"):
        import articulation_builder
        arm = articulation_builder.build_articulation_and_animations(plan, col, root, objs)
    else:
        arm = build_rig(plan, col, {o.name: o for o in objs})
    if arm:
        arm.parent = root

    total, per = count_tris(objs)
    budget = plan.get("budget_tris")
    files = []
    blend_path = os.path.join(out_dir, name + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    files.append(blend_path)

    exp = plan.get("export", {"format": "glb"})
    fmt = exp.get("format", "glb")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs + [root] + ([arm] if arm else []):
        o.select_set(True)
    if fmt == "glb":
        path = os.path.join(out_dir, name + ".glb")
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_selection=True,
            export_apply=False,
            export_skins=True,
            export_morph=True,
            export_morph_normal=True,
            export_normals=True,
            export_animations=True,
            export_animation_mode="NLA_TRACKS",
        )
        files.append(path)
    elif fmt == "fbx":
        path = os.path.join(out_dir, name + ".fbx")
        bpy.ops.export_scene.fbx(filepath=path, use_selection=True)
        files.append(path)

    if not plan.get("skip_previews"):
        files += render_previews(plan, objs, out_dir)
    report = {"name": name, "parts": len(objs), "triangles": total, "per_part": per,
              "budget": budget, "within_budget": (budget is None or total <= budget), "files": files}
    with open(os.path.join(out_dir, name + "_report.json"), "w") as f:
        json.dump(report, f, indent=2)
    print(json.dumps(report, indent=2))
    return report


def main():
    argv = sys.argv
    args = argv[argv.index("--") + 1:] if "--" in argv else []
    if len(args) < 2:
        print("Usage: blender -b -P blender_plan_build.py -- plan.json out_dir")
        return 2
    plan_path, out_dir = args[0], args[1]
    plan = json.load(open(plan_path))
    try:
        build_plan(plan, out_dir)
    except ValueError:
        return 1
    return 0


if __name__ == "__main__":
    code = main()
    if code:
        sys.exit(code)
