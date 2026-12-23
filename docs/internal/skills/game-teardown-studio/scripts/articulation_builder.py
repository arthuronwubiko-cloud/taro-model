"""Studio articulation, deterministic skin weighting, morph target, and NLA animation builder.

Supports three rig engines invoked automatically by blender_plan_build.py:
  - ``human_studio``: 76-bone bare / 90+ bone full/hero anime humanoid armature with
    12 facial morph targets across face meshes, deterministic anatomical capsule +
    BVH clothing transfer weighting (1.0 single-bone locking on rigid hardware),
    hair/skirt secondary chains, weapon/shield sockets, and 3 playable NLA clips
    (``idle``, ``walk``, ``action_pose``).
  - ``creature_studio``: Data-driven skeletal + morph + NLA rig for creatures
    (``quadruped``, ``dragon``, ``serpent``, ``spider``, ``ogre``, ``goblin``)
    driven by ``plan["articulation"]``.
  - ``mechanical``: Data-driven rigid + flex rig for articulated weapons, bows,
    crossbows, staves, firearms, lanterns, fishing rods, and doors.
"""

from __future__ import annotations

import math
from collections import deque

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree


# ---------------------------------------------------------------------------
# Generic helpers (rigging, math, NLA, morphs, skin weight normalization)
# ---------------------------------------------------------------------------

def _collect_scene_meshes(col, objs):
    """Return deduplicated live MESH objects belonging to the build."""
    seen = set()
    out = []
    candidates = list(objs or []) + [o for o in col.objects if o.type == "MESH"]
    for obj in candidates:
        if obj is None or obj.type != "MESH" or obj.name in seen:
            continue
        seen.add(obj.name)
        out.append(obj)
    return out


def _ensure_armature_obj(name, col, root):
    arm_data = bpy.data.armatures.new(f"{name}_ArmatureData")
    arm_data.display_type = "OCTAHEDRAL"
    arm_data.show_names = False
    arm_obj = bpy.data.objects.new(f"{name}_Rig", arm_data)
    col.objects.link(arm_obj)
    if root is not None:
        arm_obj.parent = root
    arm_obj.matrix_local = Matrix.Identity(4)
    return arm_obj


def _enter_mode(obj, mode):
    if bpy.context.active_object is not None and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode=mode)


def _create_bones(arm_obj, bone_specs):
    """Create bones from a list of dicts and apply clean rolls."""
    _enter_mode(arm_obj, "EDIT")
    ebones = arm_obj.data.edit_bones
    created = {}
    for spec in bone_specs:
        bname = spec["name"]
        head = Vector(spec["head"])
        tail = Vector(spec["tail"])
        if (tail - head).length < 1e-4:
            tail = head + Vector((0.0, 0.0, 0.03))
        eb = ebones.new(bname)
        eb.head = head
        eb.tail = tail
        eb.use_deform = bool(spec.get("deform", True))
        if spec.get("roll_up") is not None:
            eb.align_roll(Vector(spec["roll_up"]))
        created[bname] = eb

    for spec in bone_specs:
        pname = spec.get("parent")
        if pname and pname in created:
            eb = created[spec["name"]]
            eb.parent = created[pname]
            eb.use_connect = bool(spec.get("connect", False)) and (
                (eb.head - created[pname].tail).length < 1e-4
            )
    bpy.ops.object.mode_set(mode="OBJECT")


def _world_axis_to_bone_quat(arm_obj, bone_name, world_axis, angle_rad):
    """Return local pose rotation Quaternion rotating bone around a rest-world axis."""
    if abs(angle_rad) < 1e-7:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    bone = arm_obj.data.bones.get(bone_name)
    if bone is None:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    w_vec = Vector(world_axis)
    if w_vec.length < 1e-7:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    local_axis = bone.matrix_local.to_3x3().inverted() @ w_vec.normalized()
    if local_axis.length < 1e-7:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    return Quaternion(local_axis.normalized(), angle_rad)


def _apply_multi_rotations(arm_obj, bone_name, axis_angle_pairs):
    """Compose sequential world-rest axis rotations cleanly into a bone Quaternion."""
    q = Quaternion((1.0, 0.0, 0.0, 0.0))
    for axis, ang in axis_angle_pairs:
        if abs(ang) > 1e-6:
            q = q @ _world_axis_to_bone_quat(arm_obj, bone_name, axis, ang)
    return q.normalized()


def _assign_normalized_weights(mesh_obj, vertex_weights):
    """Assign pruned (<= 4 influences, normalized sum=1.0) vertex groups to mesh_obj.

    Args:
        mesh_obj: Blender MESH object.
        vertex_weights: dict mapping bone_name -> dict/list of (v_idx, weight), OR
                        list of dicts per vertex index: v_idx -> {bone_name: w}.
    """
    mesh_obj.vertex_groups.clear()
    n_verts = len(mesh_obj.data.vertices)
    per_vert = [{} for _ in range(n_verts)]

    if isinstance(vertex_weights, dict):
        for bname, pairs in vertex_weights.items():
            for idx, w in pairs:
                if w > 1e-5 and 0 <= idx < n_verts:
                    per_vert[idx][bname] = per_vert[idx].get(bname, 0.0) + float(w)
    else:
        for idx, bdict in enumerate(vertex_weights):
            if idx < n_verts and bdict:
                for bname, w in bdict.items():
                    if w > 1e-5:
                        per_vert[idx][bname] = per_vert[idx].get(bname, 0.0) + float(w)

    used_bones = set()
    for idx in range(n_verts):
        items = sorted(per_vert[idx].items(), key=lambda kv: kv[1], reverse=True)[:4]
        tot = sum(w for _, w in items)
        if tot <= 1e-6:
            continue
        per_vert[idx] = {b: w / tot for b, w in items}
        used_bones.update(per_vert[idx].keys())

    vgroups = {bname: mesh_obj.vertex_groups.new(name=bname) for bname in sorted(used_bones)}
    # Batch by bone/weight when uniform or add cleanly
    for bname, vg in vgroups.items():
        # Group vertices with weight 1.0 first for speed
        ones = [i for i in range(n_verts) if per_vert[i].get(bname, 0.0) > 0.9999]
        if ones:
            vg.add(ones, 1.0, "REPLACE")
        for i in range(n_verts):
            w = per_vert[i].get(bname, 0.0)
            if 1e-5 < w <= 0.9999:
                vg.add((i,), w, "REPLACE")


def _attach_armature_modifier(mesh_obj, arm_obj):
    for m in list(mesh_obj.modifiers):
        if m.type == "ARMATURE":
            mesh_obj.modifiers.remove(m)
    mod = mesh_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj
    mod.use_vertex_groups = True
    mod.use_bone_envelopes = False
    mesh_obj.parent = arm_obj
    mesh_obj.matrix_parent_inverse = Matrix.Identity(4)


def _mesh_islands(mesh):
    """Return list of connected vertex-index lists via mesh edges."""
    n = len(mesh.vertices)
    if n == 0:
        return []
    adj = [[] for _ in range(n)]
    for e in mesh.edges:
        a, b = e.vertices[0], e.vertices[1]
        adj[a].append(b)
        adj[b].append(a)
    visited = bytearray(n)
    islands = []
    for start in range(n):
        if visited[start]:
            continue
        comp = []
        q = deque([start])
        visited[start] = 1
        while q:
            u = q.popleft()
            comp.append(u)
            for v in adj[u]:
                if not visited[v]:
                    visited[v] = 1
                    q.append(v)
        islands.append(comp)
    return islands


def _point_seg_dist_and_t(p, a, b):
    ab = b - a
    len_sq = ab.length_squared
    if len_sq < 1e-10:
        return (p - a).length, 0.0
    t = max(0.0, min(1.0, (p - a).dot(ab) / len_sq))
    proj = a + ab * t
    return (p - proj).length, t


def _reset_pose_rest(arm_obj, meshes=()):
    if arm_obj.animation_data:
        arm_obj.animation_data.action = None
        for tr in arm_obj.animation_data.nla_tracks:
            tr.mute = True
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.scale = (1.0, 1.0, 1.0)
    for mobj in meshes:
        sk = getattr(mobj.data, "shape_keys", None)
        if sk:
            for kb in sk.key_blocks:
                if kb.name != "Basis":
                    kb.value = 0.0
            if sk.animation_data:
                sk.animation_data.action = None
                for tr in sk.animation_data.nla_tracks:
                    tr.mute = True


def _push_nla_clip(arm_obj, clip_name, fps_frames, frame_bone_quats, frame_bone_locs=None,
                   shape_key_frames=None, shape_key_meshes=()):
    """Bake bone keyframes and optional synced shape-key keyframes into muted NLA tracks."""
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    action = bpy.data.actions.new(name=clip_name)
    arm_obj.animation_data.action = action
    frame_bone_locs = frame_bone_locs or {}

    sorted_frames = sorted(set(list(frame_bone_quats.keys()) + list(frame_bone_locs.keys())))
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"

    for fr in sorted_frames:
        bm = frame_bone_quats.get(fr, {})
        lm = frame_bone_locs.get(fr, {})
        for bname, quat in bm.items():
            pb = arm_obj.pose.bones.get(bname)
            if pb is None:
                continue
            pb.rotation_quaternion = Quaternion(quat).normalized()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=fr)
        for bname, loc in lm.items():
            pb = arm_obj.pose.bones.get(bname)
            if pb is None:
                continue
            pb.location = Vector(loc)
            pb.keyframe_insert(data_path="location", frame=fr)

    # Set smooth Bezier easing with auto-clamped handles so loops never overshoot
    for fc in action.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"

    track = arm_obj.animation_data.nla_tracks.new()
    track.name = clip_name
    strip = track.strips.new(clip_name, 1, action)
    strip.frame_start = 1
    strip.frame_end = float(fps_frames)
    track.mute = True
    arm_obj.animation_data.action = None

    # Optional shape key animation track sharing clip_name
    if shape_key_frames and shape_key_meshes:
        for mobj in shape_key_meshes:
            sk = getattr(mobj.data, "shape_keys", None)
            if not sk:
                continue
            valid_keys = [k for k in shape_key_frames if k in sk.key_blocks]
            if not valid_keys:
                continue
            if sk.animation_data is None:
                sk.animation_data_create()
            sk_act = bpy.data.actions.new(name=f"{clip_name}__{mobj.name}_sk")
            sk.animation_data.action = sk_act
            for kname in valid_keys:
                kb = sk.key_blocks[kname]
                for fr, val in shape_key_frames[kname].items():
                    kb.value = float(val)
                    kb.keyframe_insert(data_path="value", frame=fr)
            for fc in sk_act.fcurves:
                for kp in fc.keyframe_points:
                    kp.interpolation = "BEZIER"
                    kp.handle_left_type = "AUTO_CLAMPED"
                    kp.handle_right_type = "AUTO_CLAMPED"
            sk_tr = sk.animation_data.nla_tracks.new()
            sk_tr.name = clip_name
            sk_st = sk_tr.strips.new(clip_name, 1, sk_act)
            sk_st.frame_start = 1
            sk_st.frame_end = float(fps_frames)
            sk_tr.mute = True
            sk.animation_data.action = None
            for kb in sk.key_blocks:
                if kb.name != "Basis":
                    kb.value = 0.0

    # Reset all pose bones back to clean rest
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))


# ---------------------------------------------------------------------------
# Engine 1: Human Studio Rig + Morphs + Clothing Transfer + 3 NLA Clips
# ---------------------------------------------------------------------------

def _resolve_human_landmarks(plan, body_obj):
    import anime_body_builder
    import presets_extra

    rig_cfg = plan.get("rig") or {}
    hspec = rig_cfg.get("human_spec") or {}
    body_part = next(
        (pt for pt in (plan.get("parts") or [])
         if isinstance(pt, dict) and (pt.get("name") == "body" or pt.get("shape") in ("anime_body", "anime_human_body"))),
        {},
    )
    fem = body_part.get("female", hspec.get("fem"))
    if fem is None:
        fem = "female" in str(plan.get("name", "")).lower()

    build_raw = body_part.get("build", hspec.get("b", 1.0))
    if isinstance(build_raw, str):
        build_map = {"slim": 0.90, "average": 1.0, "athletic": 1.06, "heavy": 1.15, "muscular": 1.12}
        build = float(build_map.get(build_raw.lower(), 1.0))
    else:
        build = float(build_raw or 1.0)

    heads = body_part.get("heads", hspec.get("heads"))
    h = body_part.get("height", hspec.get("h"))
    T = body_part.get("proportions", hspec.get("T"))

    if T is None:
        key = "anime_female" if fem else "anime_male"
        T = presets_extra.PROPORTION_TABLES.get(key, presets_extra.PROPORTION_TABLES["anime_male"])
    if h is None:
        if body_obj is not None and len(body_obj.data.vertices) > 0:
            zs = [v.co.z for v in body_obj.data.vertices]
            h = max(1.2, max(zs) - min(zs))
        else:
            h = 1.72 if fem else 1.78
    h = float(h)
    if heads is None:
        heads = 7.45 if fem else 7.65
    heads = float(heads)

    lm = anime_body_builder.compute_human_skeleton_landmarks(T, fem, h, build, heads)
    return lm, T, fem, h, heads


def _build_human_bone_specs(lm, fem, h, hair_objs, cloth_objs):
    """Build 76-bone base + dynamic hair/skirt/cape/tasset chains (90+ for full/hero)."""
    # Detect forward sign reliably (+Y or -Y) from toe vs ankle and y_eye vs yc
    fwd_y = -1.0
    if (lm["toe.L"].y - lm["ankle.L"].y) > 0.02 or (lm["y_eye"] - lm["yc"]) > 0.01:
        fwd_y = 1.0
    else:
        fwd_y = -1.0
    fwd = Vector((0.0, fwd_y, 0.0))
    up = Vector((0.0, 0.0, 1.0))

    specs = [
        {"name": "root", "parent": None, "head": (0.0, 0.0, 0.0), "tail": (0.0, 0.0, 0.24),
         "deform": False, "roll_up": fwd},
        {"name": "hips", "parent": "root", "head": lm["hips"], "tail": lm["spine"],
         "connect": False, "roll_up": fwd},
        {"name": "spine", "parent": "hips", "head": lm["spine"], "tail": lm["chest"],
         "connect": True, "roll_up": fwd},
        {"name": "chest", "parent": "spine", "head": lm["chest"], "tail": lm["upper_chest"],
         "connect": True, "roll_up": fwd},
        {"name": "upper_chest", "parent": "chest", "head": lm["upper_chest"], "tail": lm["neck"],
         "connect": True, "roll_up": fwd},
        {"name": "neck", "parent": "upper_chest", "head": lm["neck"], "tail": lm["head_base"],
         "connect": True, "roll_up": fwd},
        {"name": "head", "parent": "neck", "head": lm["head_base"], "tail": lm["head_top"],
         "connect": True, "roll_up": fwd},
    ]

    # Scapula / Pectoral stabilizer pair (2 bones) + Facial rig (7 bones) -> 7 + 2 + 7 = 16
    for s in ("L", "R"):
        sh = Vector(lm[f"shoulder.{s}"])
        ch = Vector(lm["chest"])
        specs.append({
            "name": f"pec.{s}",
            "parent": "chest",
            "head": (ch.x + (sh.x - ch.x) * 0.22, ch.y + fwd_y * 0.05, lm["chest"].z + 0.02),
            "tail": (ch.x + (sh.x - ch.x) * 0.58, ch.y + fwd_y * (0.13 if fem else 0.10), lm["chest"].z + 0.01),
            "roll_up": fwd,
        })

    specs.append({
        "name": "jaw", "parent": "head",
        "head": lm["jaw_pivot"], "tail": lm["jaw_tip"],
        "roll_up": up,
    })
    for s in ("L", "R"):
        ec = Vector(lm[f"eye.{s}"])
        sgn_x = 1.0 if ec.x >= 0.0 else -1.0
        specs.append({
            "name": f"eye.{s}", "parent": "head",
            "head": (ec.x - sgn_x * 0.013, ec.y - fwd_y * 0.018, ec.z),
            "tail": ec + fwd * 0.024,
            "roll_up": up,
        })
        bc = Vector(lm[f"brow.{s}"])
        sgn = 1.0 if (bc.x - lm["hips"].x) >= 0.0 else -1.0
        specs.append({
            "name": f"brow.{s}", "parent": "head",
            "head": bc, "tail": bc + Vector((sgn * 0.022, 0.0, 0.005)),
            "roll_up": fwd,
        })
        earc = Vector(lm[f"ear.{s}"])
        specs.append({
            "name": f"ear.{s}", "parent": "head",
            "head": earc, "tail": earc + Vector((sgn * 0.022, -fwd_y * 0.012, 0.015)),
            "roll_up": fwd,
        })

    # Arms + Twists + Sockets (16 bones) + Fingers (30 bones) -> 16 + 16 + 30 = 62
    for s in ("L", "R"):
        clav = Vector(lm[f"clavicle.{s}"])
        sh = Vector(lm[f"shoulder.{s}"])
        el = Vector(lm[f"elbow.{s}"])
        wr = Vector(lm[f"wrist.{s}"])
        hd = Vector(lm[f"hand.{s}"])
        specs.extend([
            {"name": f"clavicle.{s}", "parent": "upper_chest", "head": clav, "tail": sh, "roll_up": up},
            {"name": f"upper_arm.{s}", "parent": f"clavicle.{s}", "head": sh, "tail": el, "connect": True, "roll_up": up},
            {"name": f"upper_arm_twist.{s}", "parent": f"upper_arm.{s}", "head": sh.lerp(el, 0.50), "tail": el, "roll_up": up},
            {"name": f"forearm.{s}", "parent": f"upper_arm.{s}", "head": el, "tail": wr, "connect": True, "roll_up": up},
            {"name": f"forearm_twist.{s}", "parent": f"forearm.{s}", "head": el.lerp(wr, 0.50), "tail": wr, "roll_up": up},
            {"name": f"hand.{s}", "parent": f"forearm.{s}", "head": wr, "tail": hd, "connect": True, "roll_up": up},
        ])
        for finger in ("thumb", "index", "middle", "ring", "pinky"):
            pts = lm[f"{finger}_chain.{s}"]
            specs.append({
                "name": f"{finger}_01.{s}", "parent": f"hand.{s}",
                "head": pts[0], "tail": pts[1], "roll_up": up,
            })
            specs.append({
                "name": f"{finger}_02.{s}", "parent": f"{finger}_01.{s}",
                "head": pts[1], "tail": pts[2], "connect": True, "roll_up": up,
            })
            specs.append({
                "name": f"{finger}_03.{s}", "parent": f"{finger}_02.{s}",
                "head": pts[2], "tail": pts[3], "connect": True, "roll_up": up,
            })

    # Weapon socket on R hand, Shield socket on L forearm
    r_hd = Vector(lm["hand.R"])
    specs.append({
        "name": "weapon_socket.R", "parent": "hand.R",
        "head": r_hd, "tail": r_hd + fwd * 0.08,
        "deform": False, "roll_up": up,
    })
    l_el = Vector(lm["elbow.L"])
    l_wr = Vector(lm["wrist.L"])
    sh_pos = l_el.lerp(l_wr, 0.60)
    sh_out = Vector((1.0 if l_el.x >= 0 else -1.0, 0.0, 0.0))
    specs.append({
        "name": "shield_socket.L", "parent": "forearm.L",
        "head": sh_pos + sh_out * 0.03, "tail": sh_pos + sh_out * 0.10,
        "deform": False, "roll_up": up,
    })

    # Legs + Twists + Heels (14 bones) -> 62 + 14 = 76 bones exact bare!
    for s in ("L", "R"):
        hp = Vector(lm[f"hip.{s}"])
        kn = Vector(lm[f"knee.{s}"])
        an = Vector(lm[f"ankle.{s}"])
        ft = Vector(lm[f"foot.{s}"])
        to = Vector(lm[f"toe.{s}"])
        hl = Vector(lm[f"heel_pivot.{s}"])
        specs.extend([
            {"name": f"thigh.{s}", "parent": "hips", "head": hp, "tail": kn, "roll_up": fwd},
            {"name": f"thigh_twist.{s}", "parent": f"thigh.{s}", "head": hp.lerp(kn, 0.50), "tail": kn, "roll_up": fwd},
            {"name": f"shin.{s}", "parent": f"thigh.{s}", "head": kn, "tail": an, "connect": True, "roll_up": fwd},
            {"name": f"shin_twist.{s}", "parent": f"shin.{s}", "head": kn.lerp(an, 0.50), "tail": an, "roll_up": fwd},
            {"name": f"foot.{s}", "parent": f"shin.{s}", "head": an, "tail": ft, "connect": True, "roll_up": up},
            {"name": f"toe.{s}", "parent": f"foot.{s}", "head": ft, "tail": to, "connect": True, "roll_up": up},
            {"name": f"heel.{s}", "parent": f"foot.{s}", "head": hl, "tail": an, "roll_up": fwd},
        ])

    # Dynamic secondary Hair + Cloth/Armor bones when full/hero style meshes exist
    hair_bones = []
    if hair_objs:
        hverts = [m.matrix_world @ v.co for m in hair_objs for v in m.data.vertices]
        if hverts:
            min_z = min(v.z for v in hverts)
            max_z = max(v.z for v in hverts)
            yc = lm["yc"]
            hw = lm["head_h"] * 0.42
            # 6 frontal bang / side lock bones
            specs.extend([
                {"name": "hair_bang_L", "parent": "head",
                 "head": (hw * 0.55, yc + fwd_y * hw * 0.72, lm["z_brow"] + 0.05),
                 "tail": (hw * 0.60, yc + fwd_y * hw * 0.85, lm["z_eye"] - 0.01), "roll_up": fwd},
                {"name": "hair_bang_R", "parent": "head",
                 "head": (-hw * 0.55, yc + fwd_y * hw * 0.72, lm["z_brow"] + 0.05),
                 "tail": (-hw * 0.60, yc + fwd_y * hw * 0.85, lm["z_eye"] - 0.01), "roll_up": fwd},
                {"name": "hair_side_L_01", "parent": "head",
                 "head": (hw * 0.96, yc + fwd_y * hw * 0.25, lm["z_eye"] + 0.03),
                 "tail": (hw * 1.05, yc + fwd_y * hw * 0.30, lm["chin_z"] + 0.02), "roll_up": fwd},
                {"name": "hair_side_L_02", "parent": "hair_side_L_01",
                 "head": (hw * 1.05, yc + fwd_y * hw * 0.30, lm["chin_z"] + 0.02),
                 "tail": (hw * 1.08, yc + fwd_y * hw * 0.32, lm["chin_z"] - 0.08), "connect": True, "roll_up": fwd},
                {"name": "hair_side_R_01", "parent": "head",
                 "head": (-hw * 0.96, yc + fwd_y * hw * 0.25, lm["z_eye"] + 0.03),
                 "tail": (-hw * 1.05, yc + fwd_y * hw * 0.30, lm["chin_z"] + 0.02), "roll_up": fwd},
                {"name": "hair_side_R_02", "parent": "hair_side_R_01",
                 "head": (-hw * 1.05, yc + fwd_y * hw * 0.30, lm["chin_z"] + 0.02),
                 "tail": (-hw * 1.08, yc + fwd_y * hw * 0.32, lm["chin_z"] - 0.08), "connect": True, "roll_up": fwd},
                {"name": "hair_ahoge_01", "parent": "head",
                 "head": (0.0, yc, max_z - 0.03),
                 "tail": (0.02, yc - fwd_y * 0.04, max_z + 0.06), "roll_up": fwd},
            ])
            hair_bones.extend(["hair_bang_L", "hair_bang_R", "hair_side_L_01", "hair_side_L_02",
                               "hair_side_R_01", "hair_side_R_02", "hair_ahoge_01"])
            # 3 back drape chains × 3 segments (9 bones -> total 16 hair bones)
            z0 = lm["head_base"].z + 0.05
            z_end = max(lm["chest"].z - 0.12, min_z)
            if fem and min_z > z_end:
                z_end = min_z
            for tag, bx in (("L", hw * 0.65), ("C", 0.0), ("R", -hw * 0.65)):
                by0 = yc - fwd_y * (hw * 0.95)
                by_end = by0 - fwd_y * 0.06
                zs = [z0, z0 + (z_end - z0) * 0.34, z0 + (z_end - z0) * 0.68, z_end]
                ys = [by0, by0 + (by_end - by0) * 0.35, by0 + (by_end - by0) * 0.72, by_end]
                prev_b = "head"
                for k in range(3):
                    bname = f"hair_back_{tag}_{k+1:02d}"
                    specs.append({
                        "name": bname, "parent": prev_b,
                        "head": (bx, ys[k], zs[k]),
                        "tail": (bx * 1.04, ys[k + 1], zs[k + 1]),
                        "connect": k > 0,
                        "roll_up": fwd,
                    })
                    hair_bones.append(bname)
                    prev_b = bname

    # Skirt / Coat-hem / Cape / Pauldron secondary bones when outfit exists
    skirt_bones = []
    if cloth_objs:
        has_cape_or_skirt = any(
            any(tok in m.name.lower() for tok in ("skirt", "cape", "tasset", "coat", "dress", "torso", "tunic"))
            for m in cloth_objs
        )
        has_hero_armor = any("pauldron" in m.name.lower() for m in cloth_objs)
        if has_cape_or_skirt or has_hero_armor:
            hip_z = lm["hips"].z
            knee_z = lm["knee.L"].z
            hem_z = hip_z * 0.45 + knee_z * 0.55
            rad = max(0.14, abs(lm["hip.L"].x) * 1.65)
            dirs = [
                ("F", 0.0, fwd_y), ("FL", 0.707, 0.707 * fwd_y),
                ("L", 1.0, 0.0), ("BL", 0.707, -0.707 * fwd_y),
                ("B", 0.0, -fwd_y), ("BR", -0.707, -0.707 * fwd_y),
                ("R", -1.0, 0.0), ("FR", -0.707, 0.707 * fwd_y),
            ]
            for tag, dx, dy in dirs:
                p0 = Vector((dx * rad * 0.85, dy * rad * 0.85, hip_z))
                p1 = Vector((dx * rad * 1.02, dy * rad * 1.02, (hip_z + hem_z) * 0.5))
                p2 = Vector((dx * rad * 1.15, dy * rad * 1.15, hem_z))
                b1 = f"skirt_{tag}_01"
                b2 = f"skirt_{tag}_02"
                specs.append({"name": b1, "parent": "hips", "head": p0, "tail": p1, "roll_up": fwd})
                specs.append({"name": b2, "parent": b1, "head": p1, "tail": p2, "connect": True, "roll_up": fwd})
                skirt_bones.extend([b1, b2])
            if has_hero_armor:
                for s in ("L", "R"):
                    sh = Vector(lm[f"shoulder.{s}"])
                    sgn = 1.0 if sh.x >= 0 else -1.0
                    specs.append({
                        "name": f"pauldron.{s}", "parent": f"clavicle.{s}",
                        "head": sh, "tail": sh + Vector((sgn * 0.09, 0.0, 0.04)),
                        "roll_up": up,
                    })

    return specs, fwd_y, hair_bones, skirt_bones


def _weight_human_body(body_obj, lm, fwd_y):
    """Deterministic anatomical zone + capsule skin weights for continuous body mesh."""
    verts = body_obj.data.vertices
    n_verts = len(verts)
    per_vert = [{} for _ in range(n_verts)]

    l_sign = 1.0 if lm["shoulder.L"].x >= 0.0 else -1.0
    sh_x = abs(lm["shoulder.L"].x)
    wr_x_abs = abs(lm["wrist.L"].x)
    wr_pos_L = Vector(lm["wrist.L"])
    wr_pos_R = Vector(lm["wrist.R"])
    sh_pos_L = Vector(lm["shoulder.L"])
    sh_pos_R = Vector(lm["shoulder.R"])
    arm_dir_L = (Vector(lm["elbow.L"]) - sh_pos_L).normalized()
    arm_dir_R = (Vector(lm["elbow.R"]) - sh_pos_R).normalized()
    hand_dir_L = (Vector(lm["hand.L"]) - wr_pos_L).normalized()
    hand_dir_R = (Vector(lm["hand.R"]) - wr_pos_R).normalized()

    hip_z = lm["hips"].z
    crotch_z = hip_z - 0.035 * (lm["head_top"].z - lm["hips"].z)
    spine_z = lm["spine"].z
    chest_z = lm["chest"].z
    uchest_z = lm["upper_chest"].z
    neck_z = lm["neck"].z
    head_z = lm["head_base"].z

    def _side(x):
        return "L" if (x * l_sign) >= 0.0 else "R"

    armpit_x = sh_x * 0.88
    hip_sep_x = max(abs(lm["hip.L"].x) * 2.18, sh_x * 1.48)
    armpit_z = lm["shoulder.L"].z - 0.035
    hand_floor_z = lm["hand.L"].z - 0.19

    for i, v in enumerate(verts):
        p = v.co
        s = _side(p.x)
        w = per_vert[i]

        # 1. Check Arms / Hands / Fingers first using exact sloped armpit-to-thigh separating plane
        sh_s = Vector(lm[f"shoulder.{s}"])
        el_s = Vector(lm[f"elbow.{s}"])
        wr_s = Vector(lm[f"wrist.{s}"])
        hd_s = Vector(lm[f"hand.{s}"])
        arm_d = (el_s - sh_s).normalized()
        arm_proj = (p - sh_s).dot(arm_d)
        t_cor = max(0.0, min(1.0, (armpit_z - p.z) / max(0.10, armpit_z - hand_floor_z)))
        x_sep = armpit_x + t_cor * (hip_sep_x - armpit_x)
        in_arm_corridor = (
            p.z > hand_floor_z and
            p.z < lm["neck"].z + 0.05 and
            abs(p.x) > x_sep and
            (arm_proj > -0.042)
        )
        if in_arm_corridor:
            # Check hand / separated fingers + thumb cleanly past wrist plane
            h_dir = (hd_s - wr_s).normalized()
            palm_len = max(0.04, (hd_s - wr_s).length)
            beyond_wrist = (p - wr_s).dot(h_dir)
            if beyond_wrist > -0.008:
                knuckle_offset = palm_len * 0.72
                # Check thumb proximity even along outer palm
                th_pts = lm[f"thumb_chain.{s}"]
                d_th = min(_point_seg_dist_and_t(p, Vector(th_pts[k]), Vector(th_pts[k + 1]))[0] for k in range(3))
                near_thumb = (beyond_wrist > palm_len * 0.22 and d_th < 0.022 and (p.y - wr_s.y) * fwd_y > 0.005)
                if beyond_wrist > knuckle_offset or near_thumb:
                    best_bone = f"hand.{s}"
                    best_d = 1e9
                    for finger in ("thumb", "index", "middle", "ring", "pinky"):
                        pts = lm[f"{finger}_chain.{s}"]
                        for ph in range(3):
                            d, _t = _point_seg_dist_and_t(p, Vector(pts[ph]), Vector(pts[ph + 1]))
                            if d < best_d:
                                best_d = d
                                best_bone = f"{finger}_{ph+1:02d}.{s}"
                    start_blend = palm_len * 0.22 if near_thumb else knuckle_offset
                    if beyond_wrist < start_blend + 0.012:
                        alpha = max(0.0, min(1.0, (beyond_wrist - start_blend) / 0.012))
                        w[best_bone] = alpha
                        w[f"hand.{s}"] = 1.0 - alpha
                    else:
                        w[best_bone] = 1.0
                else:
                    blend_w = max(0.0, min(1.0, (beyond_wrist + 0.008) / 0.022))
                    w[f"hand.{s}"] = blend_w
                    w[f"forearm_twist.{s}"] = (1.0 - blend_w) * 0.55
                    w[f"forearm.{s}"] = (1.0 - blend_w) * 0.45
                continue

            # Along arm segments: shoulder -> elbow -> wrist
            d_ua, t_ua = _point_seg_dist_and_t(p, sh_s, el_s)
            d_fa, t_fa = _point_seg_dist_and_t(p, el_s, wr_s)
            if d_ua <= d_fa:
                if arm_proj < 0.035:
                    # Shoulder-clavicle deltoid seam blend
                    blend = max(0.0, min(1.0, (arm_proj + 0.045) / 0.080))
                    w[f"upper_arm.{s}"] = blend
                    w[f"clavicle.{s}"] = (1.0 - blend) * 0.70
                    w["upper_chest"] = (1.0 - blend) * 0.30
                else:
                    tw = max(0.0, min(1.0, (t_ua - 0.35) / 0.55))
                    w[f"upper_arm.{s}"] = 1.0 - tw * 0.55
                    w[f"upper_arm_twist.{s}"] = tw * 0.55
                    if t_ua > 0.88:
                        eb = (t_ua - 0.88) / 0.12 * 0.42
                        w[f"forearm.{s}"] = eb
                        w[f"upper_arm.{s}"] *= (1.0 - eb)
                        w[f"upper_arm_twist.{s}"] *= (1.0 - eb)
            else:
                tw = max(0.0, min(1.0, (t_fa - 0.35) / 0.55))
                w[f"forearm.{s}"] = 1.0 - tw * 0.55
                w[f"forearm_twist.{s}"] = tw * 0.55
                if t_fa < 0.12:
                    eb = (0.12 - t_fa) / 0.12 * 0.42
                    w[f"upper_arm_twist.{s}"] = eb
                    w[f"forearm.{s}"] *= (1.0 - eb)
                    w[f"forearm_twist.{s}"] *= (1.0 - eb)
            continue

        # 2. Legs & Feet (strict side separation below pelvis crotch line)
        if p.z < hip_z + 0.035:
            hp_s = Vector(lm[f"hip.{s}"])
            kn_s = Vector(lm[f"knee.{s}"])
            an_s = Vector(lm[f"ankle.{s}"])
            ft_s = Vector(lm[f"foot.{s}"])
            to_s = Vector(lm[f"toe.{s}"])

            if p.z < an_s.z + 0.035:
                fwd_proj = (p.y - an_s.y) * fwd_y
                foot_len = max(0.05, abs(ft_s.y - an_s.y))
                if fwd_proj > foot_len * 0.82:
                    tb = max(0.0, min(1.0, (fwd_proj - foot_len * 0.82) / (foot_len * 0.28)))
                    w[f"toe.{s}"] = tb
                    w[f"foot.{s}"] = 1.0 - tb
                elif fwd_proj < -0.025 and p.z < an_s.z:
                    w[f"heel.{s}"] = 0.35
                    w[f"foot.{s}"] = 0.65
                else:
                    fb = max(0.0, min(1.0, (an_s.z + 0.035 - p.z) / 0.045))
                    w[f"foot.{s}"] = fb
                    w[f"shin_twist.{s}"] = (1.0 - fb) * 0.65
                    w[f"shin.{s}"] = (1.0 - fb) * 0.35
                continue

            if p.z < kn_s.z + 0.035 and p.z >= kn_s.z - 0.035:
                kb = max(0.0, min(1.0, (kn_s.z + 0.035 - p.z) / 0.070))
                w[f"shin.{s}"] = kb
                w[f"thigh.{s}"] = (1.0 - kb) * 0.65
                w[f"thigh_twist.{s}"] = (1.0 - kb) * 0.35
            elif p.z < kn_s.z:
                _, t_sh = _point_seg_dist_and_t(p, kn_s, an_s)
                tw = max(0.0, min(1.0, (t_sh - 0.40) / 0.55))
                w[f"shin.{s}"] = 1.0 - tw * 0.50
                w[f"shin_twist.{s}"] = tw * 0.50
            else:
                # Hip seam blend into pelvis
                _, t_th = _point_seg_dist_and_t(p, hp_s, kn_s)
                hb = max(0.0, min(1.0, (hip_z + 0.035 - p.z) / 0.095))
                if p.z > crotch_z:
                    # Midline pelvic blend prevents harsh thigh seam
                    w[f"thigh.{s}"] = hb * 0.80
                    w["hips"] = 1.0 - w[f"thigh.{s}"]
                else:
                    tw = max(0.0, min(1.0, (t_th - 0.40) / 0.55))
                    w[f"thigh.{s}"] = 1.0 - tw * 0.45
                    w[f"thigh_twist.{s}"] = tw * 0.45
            continue

        # 3. Torso / Neck / Head / Jaw
        if p.z >= head_z - 0.015:
            # Lower chin / jaw soft blend vs solid cranium
            jp = Vector(lm["jaw_pivot"])
            if p.z < lm["z_mouth"] + 0.008 and (p.y - jp.y) * fwd_y > 0.008:
                jb = max(0.0, min(1.0, (lm["z_mouth"] + 0.008 - p.z) / 0.045)) * 0.72
                w["jaw"] = jb
                w["head"] = 1.0 - jb
            elif p.z < head_z + 0.025:
                hb = max(0.0, min(1.0, (p.z - (head_z - 0.015)) / 0.040))
                w["head"] = hb
                w["neck"] = 1.0 - hb
            else:
                w["head"] = 1.0
        elif p.z >= neck_z - 0.02:
            nb = max(0.0, min(1.0, (p.z - (neck_z - 0.02)) / max(0.03, head_z - neck_z + 0.01)))
            w["neck"] = 0.35 + 0.65 * nb
            w["upper_chest"] = 1.0 - w["neck"]
        elif p.z >= uchest_z:
            ub = max(0.0, min(1.0, (p.z - uchest_z) / max(0.03, neck_z - uchest_z)))
            w["upper_chest"] = 0.60 + 0.40 * ub
            w["chest"] = 1.0 - w["upper_chest"]
        elif p.z >= chest_z:
            cb = max(0.0, min(1.0, (p.z - chest_z) / max(0.03, uchest_z - chest_z)))
            # Subtle pec weight on front upper chest
            front_amt = max(0.0, min(0.35, ((p.y - lm["hips"].y) * fwd_y - 0.05) * 4.0))
            w[f"pec.{s}"] = front_amt
            w["chest"] = (1.0 - front_amt) * (1.0 - cb * 0.5)
            w["upper_chest"] = (1.0 - front_amt) * (cb * 0.5)
        elif p.z >= spine_z:
            sb = max(0.0, min(1.0, (p.z - spine_z) / max(0.03, chest_z - spine_z)))
            w["chest"] = sb * 0.70
            w["spine"] = 1.0 - w["chest"]
        else:
            pb = max(0.0, min(1.0, (p.z - hip_z) / max(0.03, spine_z - hip_z)))
            w["spine"] = pb * 0.70
            w["hips"] = 1.0 - w["spine"]

    _assign_normalized_weights(body_obj, per_vert)


def _find_nearest_rig_bone(arm_obj, point, candidates=None):
    best_b = "chest"
    best_d = 1e9
    for b in arm_obj.data.bones:
        if not b.use_deform:
            continue
        if candidates and b.name not in candidates:
            continue
        d, _ = _point_seg_dist_and_t(point, b.head_local, b.tail_local)
        if d < best_d:
            best_d = d
            best_b = b.name
    return best_b


def _weight_human_style_object(mobj, body_obj, body_bvh, arm_obj, lm, fwd_y, hair_bones, skirt_bones):
    """Weight a single style/outfit/armor/hair/face object with BVH transfer & rigid locking."""
    name = mobj.name.lower()
    mat_name = str(mobj.get("plan_material", "")).lower()
    verts = mobj.data.vertices
    n_verts = len(verts)
    if n_verts == 0:
        return

    l_sign = 1.0 if lm["shoulder.L"].x >= 0.0 else -1.0

    def _side(x):
        return "L" if (x * l_sign) >= 0.0 else "R"

    # Explicit rigid_bone property
    explicit_rigid = mobj.get("rigid_bone")
    if explicit_rigid and explicit_rigid in arm_obj.data.bones:
        _assign_normalized_weights(mobj, {explicit_rigid: [(i, 1.0) for i in range(n_verts)]})
        return

    # 1. Facial geometry -> eye.L/R for iris, head for sclera/lashes/brows/lips/cavity
    if name in ("face_eye_iris",):
        vweights = [{} for _ in range(n_verts)]
        for i, v in enumerate(verts):
            s = _side(v.co.x)
            vweights[i][f"eye.{s}"] = 1.0
        _assign_normalized_weights(mobj, vweights)
        return
    if name.startswith("face_"):
        _assign_normalized_weights(mobj, {"head": [(i, 1.0) for i in range(n_verts)]})
        return

    # 2. Pauldrons / Knee guards (always 1.0 rigid per side island!)
    if "pauldron" in name:
        vweights = [{} for _ in range(n_verts)]
        for isl in _mesh_islands(mobj.data):
            cx = sum(verts[i].co.x for i in isl) / len(isl)
            s = _side(cx)
            bname = f"pauldron.{s}" if f"pauldron.{s}" in arm_obj.data.bones else f"upper_arm.{s}"
            for i in isl:
                vweights[i][bname] = 1.0
        _assign_normalized_weights(mobj, vweights)
        return

    if "knee" in name:
        vweights = [{} for _ in range(n_verts)]
        for isl in _mesh_islands(mobj.data):
            cx = sum(verts[i].co.x for i in isl) / len(isl)
            s = _side(cx)
            bname = f"shin.{s}"
            for i in isl:
                vweights[i][bname] = 1.0
        _assign_normalized_weights(mobj, vweights)
        return

    # 3. Hair meshes -> head scalp + dynamic bang/side/back chains per lock island
    if "hair" in name:
        vweights = [{} for _ in range(n_verts)]
        scalp_z = lm["z_eye"] + 0.06
        for isl in _mesh_islands(mobj.data):
            max_z = max(verts[i].co.z for i in isl)
            min_z = min(verts[i].co.z for i in isl)
            cx = sum(verts[i].co.x for i in isl) / len(isl)
            cy = sum(verts[i].co.y for i in isl) / len(isl)
            # Determine which hair chain belongs to this island
            chain = None
            if max_z > lm["head_top"].z - 0.02 and (max_z - min_z) < 0.14 and abs(cx) < 0.06:
                chain = ["hair_ahoge_01"] if "hair_ahoge_01" in arm_obj.data.bones else None
            elif (cy - lm["yc"]) * fwd_y > 0.015:
                chain = [f"hair_bang_{_side(cx)}"]
            elif abs(cx) > lm["head_h"] * 0.25 and (cy - lm["yc"]) * fwd_y > -0.02:
                s = _side(cx)
                chain = [b for b in (f"hair_side_{s}_01", f"hair_side_{s}_02") if b in arm_obj.data.bones]
            else:
                if cx * l_sign > 0.035:
                    tag = "L"
                elif cx * l_sign < -0.035:
                    tag = "R"
                else:
                    tag = "C"
                chain = [b for b in (f"hair_back_{tag}_01", f"hair_back_{tag}_02", f"hair_back_{tag}_03")
                         if b in arm_obj.data.bones]

            for i in isl:
                p = verts[i].co
                if not chain or p.z >= scalp_z:
                    vweights[i]["head"] = 1.0
                else:
                    best_b = "head"
                    best_d = 1e9
                    for bname in chain:
                        b = arm_obj.data.bones.get(bname)
                        if b:
                            d, _ = _point_seg_dist_and_t(p, b.head_local, b.tail_local)
                            if d < best_d:
                                best_d = d
                                best_b = bname
                    blend = max(0.0, min(1.0, (scalp_z - p.z) / 0.09))
                    vweights[i][best_b] = blend
                    if blend < 0.999:
                        vweights[i]["head"] = 1.0 - blend
        _assign_normalized_weights(mobj, vweights)
        return

    # 4. General outfits / armor / capes / boots / gloves:
    #    Only lock truly rigid ornaments (buckle/gem/emblem/badge/clasp/rivet) so cloth/piping transfers smoothly from body
    is_rigid_name = any(tok in name for tok in (
        "buckle", "gem", "button", "rivet", "stud", "brooch", "badge", "crown",
        "hardware", "emblem", "cape_clasp"
    ))
    rigid_cands = {"hips", "spine", "chest", "upper_chest", "neck", "head",
                   "forearm.L", "forearm.R", "shin.L", "shin.R",
                   "clavicle.L", "clavicle.R", "hand.L", "hand.R"}

    # Pre-read body vertex weights from body_obj vertex groups
    body_vweights = []
    if body_obj is not None:
        idx_to_name = {vg.index: vg.name for vg in body_obj.vertex_groups}
        for bv in body_obj.data.vertices:
            body_vweights.append({idx_to_name[g.group]: g.weight for g in bv.groups if g.group in idx_to_name and g.weight > 1e-5})

    body_polys = body_obj.data.polygons if body_obj is not None else ()
    vweights = [{} for _ in range(n_verts)]
    hip_z = lm["hips"].z

    for isl in _mesh_islands(mobj.data):
        xs = [verts[i].co.x for i in isl]
        ys = [verts[i].co.y for i in isl]
        zs = [verts[i].co.z for i in isl]
        center = Vector((sum(xs) / len(xs), sum(ys) / len(ys), sum(zs) / len(zs)))

        if is_rigid_name:
            # Strict 1.0 single-bone rigid island assignment!
            rbone = _find_nearest_rig_bone(arm_obj, center, rigid_cands)
            for i in isl:
                vweights[i][rbone] = 1.0
            continue

        # Fitted deforming cloth/boot/glove + skirt/cape/hem-trim flare override
        is_skirt_mesh = any(tok in name for tok in ("skirt", "cape", "tasset", "coat", "dress"))
        min_isl_r = min(math.hypot(verts[k].co.x, verts[k].co.y - lm["hips"].y) for k in isl)
        max_isl_z = max(zs)
        is_skirt_hem_island = (
            bool(skirt_bones)
            and (max_isl_z <= hip_z + 0.02)
            and min_isl_r > max(0.178, abs(lm["hip.L"].x) * 2.12)
        )
        for i in isl:
            p = verts[i].co
            if skirt_bones and (is_skirt_mesh or is_skirt_hem_island) and p.z <= hip_z + 0.02:
                best_sb = skirt_bones[0]
                best_d = 1e9
                for sb in skirt_bones:
                    b = arm_obj.data.bones.get(sb)
                    if b:
                        d, _ = _point_seg_dist_and_t(p, b.head_local, b.tail_local)
                        if d < best_d:
                            best_d = d
                            best_sb = sb
                if p.z > hip_z - 0.05:
                    alpha = max(0.0, min(1.0, (hip_z + 0.02 - p.z) / 0.07))
                    vweights[i][best_sb] = alpha
                    vweights[i]["hips"] = 1.0 - alpha
                else:
                    vweights[i][best_sb] = 1.0
                continue

            # Transfer nearest triangle vertex weights from body_obj via BVHTree
            if body_bvh is not None and body_vweights:
                loc, _nrm, f_idx, _dist = body_bvh.find_nearest(p)
                if f_idx is not None and 0 <= f_idx < len(body_polys):
                    poly = body_polys[f_idx]
                    d_sum = 0.0
                    acc = {}
                    for bvi in poly.vertices:
                        bv_co = body_obj.data.vertices[bvi].co
                        w_dist = 1.0 / max(1e-4, (p - bv_co).length)
                        d_sum += w_dist
                        for bname, bw in body_vweights[bvi].items():
                            acc[bname] = acc.get(bname, 0.0) + bw * w_dist
                    if d_sum > 1e-8 and acc:
                        vweights[i] = {b: val / d_sum for b, val in acc.items()}
                        continue
            # Fallback nearest rig bone
            nb = _find_nearest_rig_bone(arm_obj, p)
            vweights[i][nb] = 1.0

    _assign_normalized_weights(mobj, vweights)


def _add_human_morph_targets(face_meshes, lm, fwd_y):
    """Build 12 consistent facial morph targets across body + face meshes."""
    head_h = max(0.16, lm["head_h"])
    z_eye = lm["z_eye"]
    x_eye = abs(lm["x_eye"])
    y_eye = lm["y_eye"]
    yc = lm["yc"]
    z_brow = lm["z_brow"]
    z_mouth = lm["z_mouth"]
    chin_z = lm["chin_z"]
    jaw_pv = Vector(lm["jaw_pivot"])

    r_eye = head_h * 0.145
    r_brow = head_h * 0.155
    r_mouth = head_h * 0.165
    eye_arc_r = max(0.055, abs(y_eye - yc) * 1.15)
    l_sign = 1.0 if lm["eye.L"].x >= 0 else -1.0

    morph_names = [
        "blink_L", "blink_R", "happy_eyes", "brow_up",
        "brow_furrow", "smile_open", "frown", "mouth_open_A",
        "mouth_O", "smirk", "look_left", "look_right",
    ]

    has_iris_mesh = any(m.name.lower() == "face_eye_iris" for m in face_meshes)
    for mobj in face_meshes:
        if len(mobj.data.vertices) == 0:
            continue
        mname = mobj.name.lower()
        is_iris = (mname == "face_eye_iris")
        is_eye_dark = (mname == "face_eye_dark")
        is_sclera = (mname == "face_eye_white")
        is_lashes = (mname == "face_lashes")
        is_brows = (mname == "face_eyebrows")
        is_lips = (mname == "face_lips")
        is_cavity = (mname == "face_mouth_cavity")
        is_body = (mname == "body" or not mname.startswith("face_"))
        z_eye_brow_split = (z_eye + z_brow) * 0.55

        if mobj.data.shape_keys is None:
            mobj.shape_key_add(name="Basis", from_mix=False)
        sk = mobj.data.shape_keys
        sk.use_relative = True
        basis = sk.key_blocks["Basis"].data
        n = len(basis)

        blocks = {}
        for mn in morph_names:
            kb = sk.key_blocks.get(mn)
            if kb is None:
                kb = mobj.shape_key_add(name=mn, from_mix=False)
            kb.value = 0.0
            for i in range(n):
                kb.data[i].co = basis[i].co.copy()
            blocks[mn] = kb.data

        eye_cx_L = l_sign * x_eye
        eye_cx_R = -l_sign * x_eye

        for i in range(n):
            co = basis[i].co
            x, y, z = co.x, co.y, co.z

            # Compute smooth radial masks per facial landmark
            if (y - yc) * fwd_y < -0.015 * head_h and is_body:
                continue  # skip back of cranium/body vertices safely

            for side_key, ecx in (("L", eye_cx_L), ("R", eye_cx_R)):
                d_eye = math.hypot(x - ecx, z - z_eye) / r_eye
                in_front_eye = (y - yc) * fwd_y > 0.05 * head_h
                v_is_lash = is_lashes or (is_eye_dark and z < z_eye_brow_split)
                v_is_brow = is_brows or (is_eye_dark and z >= z_eye_brow_split)

                if d_eye < 1.35 and in_front_eye and (v_is_lash or is_sclera or is_body or is_iris):
                    w = max(0.0, 1.0 - (d_eye / 1.35) ** 2)
                    if is_iris:
                        # Fold upper half of iris subtly downward on blink so it never clips upper lid
                        if z > z_eye:
                            dz = z_eye - z
                            blocks[f"blink_{side_key}"][i].co.z += dz * 0.65 * w
                            blocks["happy_eyes"][i].co.z += dz * 0.30 * w
                    elif z >= z_eye - 0.004 * head_h or v_is_lash:
                        dz = (z_eye - 0.002 * head_h) - z
                        blocks[f"blink_{side_key}"][i].co.z += dz * (0.95 if v_is_lash else 0.72 * w)
                        blocks["happy_eyes"][i].co.z += (z_eye + 0.014 * head_h - z) * 0.45 * w
                        # Crescent arch: outer/inner lower, center higher
                        arch = max(0.0, 1.0 - (abs(x - ecx) / (r_eye * 0.9)) ** 2)
                        blocks["happy_eyes"][i].co.z += 0.012 * head_h * arch * w
                    else:
                        blocks[f"blink_{side_key}"][i].co.z += (z_eye - z) * 0.18 * w
                        blocks["happy_eyes"][i].co.z += 0.020 * head_h * w

                # Look Left / Look Right slides cleanly along angled cheek/eye slope (tangent Y follow)
                if (is_iris or (is_body and not has_iris_mesh)) and d_eye < 1.35 and (is_iris or in_front_eye):
                    gw = 1.0 if is_iris else max(0.15, 1.0 - (d_eye / 1.35) ** 2)
                    ang = 0.065
                    dx = ang * eye_arc_r * gw
                    dx_L = l_sign * dx
                    dx_R = -l_sign * dx
                    blocks["look_left"][i].co.x += dx_L
                    blocks["look_left"][i].co.y += fwd_y * (-0.55 * (abs(x + dx_L) - abs(x)) + 0.0005 * gw)
                    blocks["look_right"][i].co.x += dx_R
                    blocks["look_right"][i].co.y += fwd_y * (-0.55 * (abs(x + dx_R) - abs(x)) + 0.0005 * gw)

                # Eyebrows & brow skin
                d_br = math.hypot((x - ecx) * 0.85, z - z_brow) / r_brow
                if d_br < 1.35 and in_front_eye and (v_is_brow or is_body):
                    bw = (max(0.0, 1.0 - (d_br / 1.35) ** 2)) * (1.0 if v_is_brow else 0.55)
                    inner = max(0.0, 1.0 - abs(x) / (x_eye * 1.1))
                    blocks["brow_up"][i].co.z += 0.042 * head_h * bw
                    blocks["brow_furrow"][i].co.z -= 0.048 * head_h * bw * inner
                    blocks["brow_furrow"][i].co.x -= (1.0 if x >= 0 else -1.0) * 0.016 * head_h * bw
                    blocks["frown"][i].co.z += 0.022 * head_h * bw * inner
                    if side_key == "L":
                        blocks["smirk"][i].co.z += 0.025 * head_h * bw

            # Mouth / Lips / Cavity / Jaw morphs
            d_m = math.hypot(x * 0.85, z - z_mouth) / r_mouth
            in_front_mouth = (y - yc) * fwd_y > 0.06 * head_h
            if d_m < 1.35 and in_front_mouth and (is_lips or is_cavity or is_body):
                mw = max(0.0, 1.0 - (d_m / 1.35) ** 2) * (1.0 if (is_lips or is_cavity) else 0.65)
                corner = max(0.0, min(1.0, abs(x) / (head_h * 0.11)))
                is_lower = z < z_mouth + 0.003 * head_h

                # Smile open
                blocks["smile_open"][i].co.z += (0.042 * head_h * corner - (0.022 * head_h if is_lower else 0.0)) * mw
                blocks["smile_open"][i].co.x += (1.0 if x >= 0 else -1.0) * 0.020 * head_h * corner * mw
                # Frown
                blocks["frown"][i].co.z -= 0.038 * head_h * corner * mw
                # Mouth Open A (hinged jaw rotation for lower vertices)
                if is_lower and (y - jaw_pv.y) * fwd_y > 0.0:
                    arm_v = Vector((x, y, z)) - jaw_pv
                    jaw_axis = Vector((-fwd_y, 0.0, 0.0))
                    rot = Matrix.Rotation(-0.24 * mw, 3, jaw_axis) @ arm_v
                    delta = (jaw_pv + rot) - Vector((x, y, z))
                    blocks["mouth_open_A"][i].co += delta
                    blocks["mouth_O"][i].co.z -= 0.040 * head_h * mw
                else:
                    blocks["smile_open"][i].co.z += 0.010 * head_h * mw
                # Mouth O pucker
                blocks["mouth_O"][i].co.x *= (1.0 - 0.34 * mw)
                blocks["mouth_O"][i].co.y += fwd_y * 0.016 * head_h * mw
                # Smirk (right-biased asymmetric smile)
                if (x * (-l_sign)) > -0.02 * head_h:
                    blocks["smirk"][i].co.z += 0.036 * head_h * corner * mw
                    blocks["smirk"][i].co.x -= l_sign * 0.014 * head_h * mw


def _build_human_nla_animations(arm_obj, lm, fwd_y, face_meshes, hair_bones, skirt_bones):
    """Create 3 multi-keyframe cyclic/hero NLA clips: idle, walk, action_pose."""
    l_sign = 1.0 if lm["shoulder.L"].x >= 0.0 else -1.0
    fwd = Vector((0.0, fwd_y, 0.0))
    up = Vector((0.0, 0.0, 1.0))
    lat_X = Vector((-fwd_y, 0.0, 0.0))   # Right-hand rule: +angle pitches TOP forward / LEG forward!

    # Compute side-exact arm axes using rest cross products
    arm_dir_L = (Vector(lm["elbow.L"]) - Vector(lm["shoulder.L"])).normalized()
    arm_dir_R = (Vector(lm["elbow.R"]) - Vector(lm["shoulder.R"])).normalized()
    fa_dir_L = (Vector(lm["wrist.L"]) - Vector(lm["elbow.L"])).normalized()
    fa_dir_R = (Vector(lm["wrist.R"]) - Vector(lm["elbow.R"])).normalized()

    # Axis dropping arm downward toward body (-Z)
    drop_axis_L = arm_dir_L.cross(Vector((0.0, 0.0, -1.0))).normalized()
    drop_axis_R = arm_dir_R.cross(Vector((0.0, 0.0, -1.0))).normalized()
    # Axis swinging arm forward (toward fwd)
    swing_axis_L = arm_dir_L.cross(fwd).normalized()
    swing_axis_R = arm_dir_R.cross(fwd).normalized()
    # Elbow bend axis (flexes forearm toward chest/forward-up)
    elb_axis_L = fa_dir_L.cross((fwd + Vector((-l_sign * 0.35, 0.0, 0.35))).normalized()).normalized()
    elb_axis_R = fa_dir_R.cross((fwd + Vector((l_sign * 0.35, 0.0, 0.35))).normalized()).normalized()

    # Leg flexion axes (thigh forward / shin back / foot tilt)
    thigh_fwd_axis = Vector((0.0, 0.0, -1.0)).cross(fwd).normalized()   # +angle kicks leg forward
    knee_back_axis = Vector((0.0, 0.0, -1.0)).cross(-fwd).normalized()  # +angle bends shin backward

    # Finger curl helper (curls fingers toward palm inward normal cleanly)
    def _finger_curl_quats(side, curl_map):
        out = {}
        hd = Vector(lm[f"hand.{side}"])
        wr = Vector(lm[f"wrist.{side}"])
        # Palm inner normal points slightly forward & downward
        palm_in = (fwd * 0.45 + Vector((0.0, 0.0, -0.90))).normalized()
        for f, angs in curl_map.items():
            pts = lm[f"{f}_chain.{side}"]
            for ph in range(3):
                pdir = (Vector(pts[ph + 1]) - Vector(pts[ph])).normalized()
                in_target = palm_in if f != "thumb" else (Vector((-1.0 if pts[0].x >= 0 else 1.0, fwd_y * 0.6, -0.5)).normalized())
                axis = pdir.cross(in_target)
                if axis.length > 1e-4:
                    out[f"{f}_{ph+1:02d}.{side}"] = _world_axis_to_bone_quat(arm_obj, f"{f}_{ph+1:02d}.{side}", axis, angs[ph])
        return out

    relaxed_curl = {
        "thumb": (0.18, 0.22, 0.14),
        "index": (0.20, 0.28, 0.18),
        "middle": (0.24, 0.34, 0.22),
        "ring": (0.28, 0.38, 0.25),
        "pinky": (0.32, 0.42, 0.28),
    }
    weapon_grip_curl = {
        "thumb": (0.52, 0.68, 0.45),
        "index": (0.85, 1.15, 0.78),
        "middle": (0.95, 1.25, 0.85),
        "ring": (0.98, 1.28, 0.88),
        "pinky": (0.92, 1.22, 0.82),
    }

    # Pure forward-up elbow flexion (avoids crossing forearm into chest/belly)
    elb_fwd_L = fa_dir_L.cross((fwd + Vector((l_sign * 0.08, 0.0, 0.35))).normalized()).normalized()
    elb_fwd_R = fa_dir_R.cross((fwd + Vector((-l_sign * 0.08, 0.0, 0.35))).normalized()).normalized()

    def _skirt_flare_quat(sb_name, flare_rad):
        b = arm_obj.data.bones.get(sb_name)
        if b is None:
            return Quaternion((1.0, 0.0, 0.0, 0.0))
        out_xy = Vector((b.tail_local.x, b.tail_local.y, 0.0))
        if out_xy.length < 1e-4:
            return Quaternion((1.0, 0.0, 0.0, 0.0))
        out_xy.normalize()
        # Cross(down, outward) ALWAYS rotates downward bone radially outward for +flare_rad!
        f_ax = Vector((0.0, 0.0, -1.0)).cross(out_xy).normalized()
        return _world_axis_to_bone_quat(arm_obj, sb_name, f_ax, flare_rad)

    # Rest arm hangs ~0.38 rad from vertical -> drop 0.16 rad preserves 12deg natural hip clearance
    idle_base = {
        "upper_arm.L": _apply_multi_rotations(arm_obj, "upper_arm.L", [(drop_axis_L, 0.16), (swing_axis_L, 0.08)]),
        "upper_arm.R": _apply_multi_rotations(arm_obj, "upper_arm.R", [(drop_axis_R, 0.16), (swing_axis_R, 0.08)]),
        "forearm.L": _world_axis_to_bone_quat(arm_obj, "forearm.L", elb_fwd_L, 0.22),
        "forearm.R": _world_axis_to_bone_quat(arm_obj, "forearm.R", elb_fwd_R, 0.22),
        "hand.L": _world_axis_to_bone_quat(arm_obj, "hand.L", elb_fwd_L, -0.05),
        "hand.R": _world_axis_to_bone_quat(arm_obj, "hand.R", elb_fwd_R, -0.05),
    }
    idle_base.update(_finger_curl_quats("L", relaxed_curl))
    idle_base.update(_finger_curl_quats("R", relaxed_curl))

    idle_q = {}
    idle_l = {}
    for fr, ph in ((1, 0.0), (16, 1.0), (31, 0.0), (46, -1.0), (61, 0.0)):
        qf = dict(idle_base)
        qf["hips"] = _world_axis_to_bone_quat(arm_obj, "hips", up, 0.025 * ph)
        qf["chest"] = _world_axis_to_bone_quat(arm_obj, "chest", lat_X, -0.032 * ph)
        qf["upper_chest"] = _world_axis_to_bone_quat(arm_obj, "upper_chest", lat_X, -0.025 * ph)
        qf["head"] = _apply_multi_rotations(arm_obj, "head", [(up, -0.025 * ph), (lat_X, 0.02 * ph)])
        qf["upper_arm.L"] = _apply_multi_rotations(arm_obj, "upper_arm.L", [(drop_axis_L, 0.16 + 0.025 * ph), (swing_axis_L, 0.08 + 0.04 * ph)])
        qf["upper_arm.R"] = _apply_multi_rotations(arm_obj, "upper_arm.R", [(drop_axis_R, 0.16 + 0.025 * ph), (swing_axis_R, 0.08 - 0.04 * ph)])
        for hb in hair_bones:
            qf[hb] = _world_axis_to_bone_quat(arm_obj, hb, lat_X, 0.03 * ph)
        for sb in skirt_bones:
            qf[sb] = _skirt_flare_quat(sb, 0.04 + 0.02 * ph)
        idle_q[fr] = qf
        idle_l[fr] = {"hips": (0.0, 0.0, -0.004 * abs(ph))}

    idle_sk = {
        "blink_L": {1: 0.0, 36: 0.0, 40: 1.0, 45: 0.0, 61: 0.0},
        "blink_R": {1: 0.0, 36: 0.0, 40: 1.0, 45: 0.0, 61: 0.0},
        "happy_eyes": {1: 0.08, 31: 0.14, 61: 0.08},
    }
    _push_nla_clip(arm_obj, "idle", 61, idle_q, idle_l, idle_sk, face_meshes)

    # --- CLIP 2: walk (frames 1..33) ---
    walk_q = {}
    walk_l = {}
    walk_poses = [
        (1,  0.40, 0.08, -0.16, -0.32, 0.22, 0.28,  0.10, -0.010),
        (5,  0.24, 0.22,  0.02, -0.38, 0.46, 0.30,  0.07, -0.024),
        (9,  0.02, 0.08,  0.04,  0.08, 0.72, 0.14,  0.00,  0.008),
        (13, -0.22, 0.10, 0.14,  0.34, 0.38, -0.10, -0.06, 0.020),
        (17, -0.32, 0.22, 0.28,  0.40, 0.08, -0.16, -0.10, -0.010),
        (21, -0.38, 0.46, 0.30,  0.24, 0.22,  0.02, -0.07, -0.024),
        (25, 0.08, 0.72, 0.14,   0.02, 0.08,  0.04,  0.00,  0.008),
        (29, 0.34, 0.38, -0.10, -0.22, 0.10,  0.14,  0.06,  0.020),
        (33, 0.40, 0.08, -0.16, -0.32, 0.22,  0.28,  0.10, -0.010),
    ]
    for fr, lth, lkn, lft, rth, rkn, rft, tw, bz in walk_poses:
        qf = dict(idle_base)
        qf["hips"] = _apply_multi_rotations(arm_obj, "hips", [(up, tw), (lat_X, 0.04)])
        qf["spine"] = _world_axis_to_bone_quat(arm_obj, "spine", up, -tw * 0.45)
        qf["chest"] = _world_axis_to_bone_quat(arm_obj, "chest", up, -tw * 0.55)
        qf["upper_chest"] = _world_axis_to_bone_quat(arm_obj, "upper_chest", up, -tw * 0.35)
        qf["head"] = _apply_multi_rotations(arm_obj, "head", [(up, tw * 0.65), (lat_X, -0.03)])

        qf["thigh.L"] = _world_axis_to_bone_quat(arm_obj, "thigh.L", thigh_fwd_axis, lth)
        qf["shin.L"] = _world_axis_to_bone_quat(arm_obj, "shin.L", knee_back_axis, lkn)
        qf["foot.L"] = _world_axis_to_bone_quat(arm_obj, "foot.L", thigh_fwd_axis, lft)

        qf["thigh.R"] = _world_axis_to_bone_quat(arm_obj, "thigh.R", thigh_fwd_axis, rth)
        qf["shin.R"] = _world_axis_to_bone_quat(arm_obj, "shin.R", knee_back_axis, rkn)
        qf["foot.R"] = _world_axis_to_bone_quat(arm_obj, "foot.R", thigh_fwd_axis, rft)

        qf["upper_arm.L"] = _apply_multi_rotations(arm_obj, "upper_arm.L", [(drop_axis_L, 0.19), (swing_axis_L, -lth * 0.72)])
        qf["forearm.L"] = _world_axis_to_bone_quat(arm_obj, "forearm.L", elb_fwd_L, 0.28 + max(0.0, -lth) * 0.32)
        qf["upper_arm.R"] = _apply_multi_rotations(arm_obj, "upper_arm.R", [(drop_axis_R, 0.19), (swing_axis_R, -rth * 0.72)])
        qf["forearm.R"] = _world_axis_to_bone_quat(arm_obj, "forearm.R", elb_fwd_R, 0.28 + max(0.0, -rth) * 0.32)

        for hb in hair_bones:
            qf[hb] = _apply_multi_rotations(arm_obj, hb, [(lat_X, -0.08 - 0.03 * math.sin(fr * 0.39)), (up, -tw * 0.4)])
        for sb in skirt_bones:
            if "_F" in sb:
                qf[sb] = _skirt_flare_quat(sb, max(0.10, max(lth, rth) * 0.72))
            elif "_B" in sb:
                qf[sb] = _skirt_flare_quat(sb, max(0.08, max(-lth, -rth) * 0.60))
            else:
                qf[sb] = _skirt_flare_quat(sb, 0.12)

        walk_q[fr] = qf
        walk_l[fr] = {"hips": (0.0, 0.0, bz)}

    _push_nla_clip(arm_obj, "walk", 33, walk_q, walk_l, None, ())

    # --- CLIP 3: action_pose (frames 1..31, hero ready stance plateau at 20..31) ---
    hero_pose = {
        "hips": _apply_multi_rotations(arm_obj, "hips", [(up, l_sign * 0.20), (lat_X, 0.06)]),
        "spine": _world_axis_to_bone_quat(arm_obj, "spine", up, l_sign * 0.10),
        "chest": _apply_multi_rotations(arm_obj, "chest", [(up, l_sign * 0.14), (lat_X, -0.05)]),
        "upper_chest": _world_axis_to_bone_quat(arm_obj, "upper_chest", up, l_sign * 0.08),
        "neck": _world_axis_to_bone_quat(arm_obj, "neck", up, -l_sign * 0.14),
        "head": _apply_multi_rotations(arm_obj, "head", [(up, -l_sign * 0.28), (lat_X, -0.06)]),

        # Balanced dynamic lunge stance without excessive thigh-skirt penetration
        "thigh.L": _apply_multi_rotations(arm_obj, "thigh.L", [(thigh_fwd_axis, 0.28), (fwd, -l_sign * 0.08)]),
        "shin.L": _world_axis_to_bone_quat(arm_obj, "shin.L", knee_back_axis, 0.34),
        "foot.L": _world_axis_to_bone_quat(arm_obj, "foot.L", thigh_fwd_axis, -0.06),
        "thigh.R": _apply_multi_rotations(arm_obj, "thigh.R", [(thigh_fwd_axis, -0.22), (fwd, l_sign * 0.08)]),
        "shin.R": _world_axis_to_bone_quat(arm_obj, "shin.R", knee_back_axis, 0.20),
        "foot.R": _world_axis_to_bone_quat(arm_obj, "foot.R", thigh_fwd_axis, 0.06),

        # Open clear silhouette ready-guard arms (never intersecting torso/skirt)
        "clavicle.R": _world_axis_to_bone_quat(arm_obj, "clavicle.R", drop_axis_R, -0.08),
        "upper_arm.R": _apply_multi_rotations(arm_obj, "upper_arm.R", [(drop_axis_R, -0.06), (swing_axis_R, 0.42)]),
        "forearm.R": _world_axis_to_bone_quat(arm_obj, "forearm.R", elb_fwd_R, 0.78),
        "hand.R": _world_axis_to_bone_quat(arm_obj, "hand.R", elb_fwd_R, -0.08),

        "clavicle.L": _world_axis_to_bone_quat(arm_obj, "clavicle.L", drop_axis_L, -0.06),
        "upper_arm.L": _apply_multi_rotations(arm_obj, "upper_arm.L", [(drop_axis_L, 0.08), (swing_axis_L, 0.28)]),
        "forearm.L": _world_axis_to_bone_quat(arm_obj, "forearm.L", elb_fwd_L, 0.56),
        "hand.L": _world_axis_to_bone_quat(arm_obj, "hand.L", elb_fwd_L, 0.08),
    }
    for s, ang in (("L", -0.10), ("R", -0.14)):
        if f"pauldron.{s}" in arm_obj.data.bones:
            hero_pose[f"pauldron.{s}"] = _world_axis_to_bone_quat(
                arm_obj, f"pauldron.{s}", drop_axis_L if s == "L" else drop_axis_R, ang
            )

    hero_pose.update(_finger_curl_quats("R", weapon_grip_curl))
    hero_pose.update(_finger_curl_quats("L", relaxed_curl))

    for hb in hair_bones:
        hero_pose[hb] = _apply_multi_rotations(arm_obj, hb, [(lat_X, -0.18), (up, -l_sign * 0.12)])
    for sb in skirt_bones:
        if "_F" in sb or "_FL" in sb:
            hero_pose[sb] = _skirt_flare_quat(sb, 0.34)
        elif "_B" in sb or "_BR" in sb:
            hero_pose[sb] = _skirt_flare_quat(sb, 0.24)
        else:
            hero_pose[sb] = _skirt_flare_quat(sb, 0.18)

    act_q = {1: idle_base, 20: hero_pose, 31: hero_pose}
    act_l = {1: {"hips": (0.0, 0.0, 0.0)}, 20: {"hips": (0.0, 0.0, -0.032)}, 31: {"hips": (0.0, 0.0, -0.032)}}
    act_sk = {
        "brow_furrow": {1: 0.0, 20: 0.65, 31: 0.65},
        "smirk": {1: 0.0, 20: 0.48, 31: 0.48},
    }
    _push_nla_clip(arm_obj, "action_pose", 31, act_q, act_l, act_sk, face_meshes)


def _build_human_studio(plan, col, root, meshes):
    body_obj = next((m for m in meshes if m.name.lower() == "body"), None)
    if body_obj is None and meshes:
        body_obj = max(meshes, key=lambda o: len(o.data.vertices))

    lm, _T, fem, _h, _heads = _resolve_human_landmarks(plan, body_obj)

    hair_objs = [m for m in meshes if "hair" in m.name.lower()]
    face_objs = [m for m in meshes if m.name.lower().startswith("face_")]
    cloth_objs = [
        m for m in meshes
        if m is not body_obj and m not in hair_objs and m not in face_objs
    ]

    bone_specs, fwd_y, hair_bones, skirt_bones = _build_human_bone_specs(
        lm, fem, _h, hair_objs, cloth_objs
    )
    arm_obj = _ensure_armature_obj(plan.get("name", "human"), col, root)
    _create_bones(arm_obj, bone_specs)

    # 1. Body deterministic weights + BVH tree for outfit transfer
    body_bvh = None
    if body_obj is not None:
        _weight_human_body(body_obj, lm, fwd_y)
        dg = bpy.context.evaluated_depsgraph_get()
        body_bvh = BVHTree.FromObject(body_obj, dg)

    # 2. Style, hair, facial, armor, and rigid hardware objects
    for mobj in meshes:
        if mobj is not body_obj:
            _weight_human_style_object(
                mobj, body_obj, body_bvh, arm_obj, lm, fwd_y, hair_bones, skirt_bones
            )

    # 3. 12 Facial morph targets BEFORE ARMATURE modifiers so normals/morphs export clean
    morph_targets = []
    if body_obj is not None:
        morph_targets.append(body_obj)
    morph_targets.extend(face_objs)
    if morph_targets:
        _add_human_morph_targets(morph_targets, lm, fwd_y)

    # 4. Attach ARMATURE modifier cleanly to all human meshes
    for mobj in meshes:
        _attach_armature_modifier(mobj, arm_obj)

    # 5. Build idle, walk, action_pose NLA tracks
    _build_human_nla_animations(arm_obj, lm, fwd_y, morph_targets, hair_bones, skirt_bones)
    _reset_pose_rest(arm_obj, meshes)
    return arm_obj


# ---------------------------------------------------------------------------
# Engine 2 & 3: Data-Driven Creature Studio & Mechanical Rig Engines
# ---------------------------------------------------------------------------

def _weight_by_spec(mobj, arm_obj, art_spec):
    """Assign deterministic capsule/part/rigid weights for creature_studio & mechanical rigs."""
    verts = mobj.data.vertices
    n_verts = len(verts)
    if n_verts == 0:
        return

    name = mobj.name
    lname = name.lower()
    explicit_rigid = mobj.get("rigid_bone")
    rigid_map = art_spec.get("rigid_map") or {}
    if explicit_rigid and explicit_rigid in arm_obj.data.bones:
        _assign_normalized_weights(mobj, {explicit_rigid: [(i, 1.0) for i in range(n_verts)]})
        return
    if name in rigid_map and rigid_map[name] in arm_obj.data.bones:
        _assign_normalized_weights(mobj, {rigid_map[name]: [(i, 1.0) for i in range(n_verts)]})
        return

    mw = mobj.matrix_world.copy()

    # Optional flex gradient map: e.g. bow limb / fishing rod linear gradient across bones
    flex_map = art_spec.get("flex_map") or {}
    if name in flex_map:
        fcfg = flex_map[name]
        bnames = fcfg["bones"]
        base_pt = Vector(fcfg["origin"])
        axis_v = Vector(fcfg["axis"]).normalized()
        span = max(1e-4, float(fcfg["span"]))
        vweights = [{} for _ in range(n_verts)]
        nb = len(bnames)
        for i, v in enumerate(verts):
            pw = mw @ v.co
            t = max(0.0, min(1.0, (pw - base_pt).dot(axis_v) / span))
            pos = t * (nb - 1)
            k0 = min(nb - 1, int(math.floor(pos)))
            k1 = min(nb - 1, k0 + 1)
            frac = pos - k0
            if k0 == k1:
                vweights[i][bnames[k0]] = 1.0
            else:
                vweights[i][bnames[k0]] = 1.0 - frac
                vweights[i][bnames[k1]] = frac
        _assign_normalized_weights(mobj, vweights)
        return

    # Bone definitions may declare optional part_match, x_sign, y_range, z_range filters
    bone_defs = art_spec.get("bones") or []
    deform_specs = []
    for bs in bone_defs:
        if not bs.get("deform", True):
            continue
        bobj = arm_obj.data.bones.get(bs["name"])
        if bobj is None:
            continue
        pfilters = bs.get("part_match")
        if pfilters and not any(pf.lower() in lname for pf in pfilters):
            continue
        pexcl = bs.get("part_exclude")
        if pexcl and any(pe.lower() in lname for pe in pexcl):
            continue
        deform_specs.append(bs)

    if not deform_specs:
        deform_specs = [bs for bs in bone_defs if bs.get("deform", True) and bs["name"] in arm_obj.data.bones]

    # Small rigid sub-islands on rigid-marked parts or claws/eyes/teeth/plates stay 1.0 single-bone
    mat_name = str(mobj.get("plan_material", "")).lower()
    is_eye_or_rigid = (
        any(tok in lname for tok in ("eye", "fang", "claw", "horn", "saddle", "armor", "buckle", "jaw_tooth"))
        or mat_name in ("eye_beast", "eye_slit", "metal", "armor_steel", "brass", "gold", "gem")
    )

    vweights = [{} for _ in range(n_verts)]
    for isl in _mesh_islands(mobj.data):
        if is_eye_or_rigid:
            center = sum((mw @ verts[i].co for i in isl), Vector((0, 0, 0))) / len(isl)
            best_b = deform_specs[0]["name"]
            best_d = 1e9
            for bs in deform_specs:
                xs = bs.get("x_sign")
                if xs is not None and (center.x * xs) < -0.02:
                    continue
                bobj = arm_obj.data.bones[bs["name"]]
                d, _ = _point_seg_dist_and_t(center, bobj.head_local, bobj.tail_local)
                if d < best_d:
                    best_d = d
                    best_b = bs["name"]
            for i in isl:
                vweights[i][best_b] = 1.0
            continue

        # Smooth top-2/3 inverse-distance capsule weighting respecting x_sign & optional bounds
        for i in isl:
            p = mw @ verts[i].co
            cands = []
            for bs in deform_specs:
                xs = bs.get("x_sign")
                if xs is not None and (p.x * xs) < -0.015:
                    continue
                xr = bs.get("x_range")
                if xr and (p.x < xr[0] or p.x > xr[1]):
                    continue
                yr = bs.get("y_range")
                if yr and (p.y < yr[0] or p.y > yr[1]):
                    continue
                zr = bs.get("z_range")
                if zr and (p.z < zr[0] or p.z > zr[1]):
                    continue
                bobj = arm_obj.data.bones[bs["name"]]
                d, _ = _point_seg_dist_and_t(p, bobj.head_local, bobj.tail_local)
                bias = float(bs.get("weight_bias", 1.0))
                cands.append((d / max(0.1, bias), bs["name"]))

            if not cands:
                for bs in deform_specs:
                    bobj = arm_obj.data.bones[bs["name"]]
                    d, _ = _point_seg_dist_and_t(p, bobj.head_local, bobj.tail_local)
                    cands.append((d, bs["name"]))

            cands.sort(key=lambda t: t[0])
            d0 = cands[0][0]
            if d0 < 1e-5:
                vweights[i][cands[0][1]] = 1.0
                continue
            top = cands[:3]
            # Sharp falloff power=3 keeps joints crisp without mushy bleed
            w_raw = []
            for d_val, bn in top:
                if d_val <= d0 * 1.85 + 0.04:
                    w_raw.append((bn, 1.0 / (max(0.015, d_val) ** 3)))
            if not w_raw:
                vweights[i][cands[0][1]] = 1.0
            else:
                for bn, val in w_raw:
                    vweights[i][bn] = val

    _assign_normalized_weights(mobj, vweights)


def _apply_data_morphs(meshes, morph_specs):
    """Apply localized radial morph targets specified in plan['articulation']['morphs']."""
    if not morph_specs:
        return
    for mobj in meshes:
        if len(mobj.data.vertices) == 0:
            continue
        applicable = [
            ms for ms in morph_specs
            if not ms.get("meshes") or mobj.name in ms["meshes"] or any(t in mobj.name for t in ms["meshes"])
        ]
        if not applicable:
            continue
        mw = mobj.matrix_world.copy()
        mw_inv3 = mw.to_3x3().inverted()
        if mobj.data.shape_keys is None:
            mobj.shape_key_add(name="Basis", from_mix=False)
        sk = mobj.data.shape_keys
        sk.use_relative = True
        basis = sk.key_blocks["Basis"].data
        n = len(basis)
        for ms in applicable:
            kname = ms["name"]
            kb = sk.key_blocks.get(kname)
            if kb is None:
                kb = mobj.shape_key_add(name=kname, from_mix=False)
            kb.value = 0.0
            for i in range(n):
                kb.data[i].co = basis[i].co.copy()
            zones = ms.get("zones") or []
            for zcfg in zones:
                if zcfg.get("mesh") and zcfg["mesh"] != mobj.name and zcfg["mesh"] not in mobj.name:
                    continue
                ctr = Vector(zcfg["center"])
                rad = max(1e-4, float(zcfg["radius"]))
                delta = Vector(zcfg.get("delta", (0.0, 0.0, 0.0)))
                scale = Vector(zcfg.get("scale", (1.0, 1.0, 1.0)))
                rot_axis = zcfg.get("rot_axis")
                rot_ang = float(zcfg.get("rot_angle", 0.0))
                rot_mat = Matrix.Rotation(rot_ang, 3, Vector(rot_axis)) if rot_axis and abs(rot_ang) > 1e-6 else None
                for i in range(n):
                    p = mw @ basis[i].co
                    dist = (p - ctr).length
                    if dist >= rad:
                        continue
                    w = (1.0 - (dist / rad) ** 2) ** 1.5
                    rel = p - ctr
                    world_d = Vector((0.0, 0.0, 0.0))
                    if rot_mat is not None:
                        rel_r = rot_mat @ rel
                        world_d += (rel_r - rel) * w
                    if scale != Vector((1.0, 1.0, 1.0)):
                        rel_s = Vector((rel.x * scale.x, rel.y * scale.y, rel.z * scale.z))
                        world_d += (rel_s - rel) * w
                    world_d += delta * w
                    kb.data[i].co += mw_inv3 @ world_d


def _build_data_driven_rig(plan, col, root, meshes):
    """Build creature_studio or mechanical rig cleanly from plan['articulation']."""
    art_spec = plan.get("articulation") or {}
    bone_specs = art_spec.get("bones") or []
    if not bone_specs:
        return None

    arm_obj = _ensure_armature_obj(plan.get("name", "asset"), col, root)
    _create_bones(arm_obj, bone_specs)

    for mobj in meshes:
        _weight_by_spec(mobj, arm_obj, art_spec)

    morph_specs = art_spec.get("morphs") or []
    if morph_specs:
        _apply_data_morphs(meshes, morph_specs)

    for mobj in meshes:
        _attach_armature_modifier(mobj, arm_obj)

    clips = art_spec.get("clips") or {}
    for clip_name, cdata in clips.items():
        fps_frames = int(cdata.get("frames", 31))
        raw_frames = cdata.get("keyframes") or {}
        q_frames = {}
        l_frames = {}
        for fr_k, bmap in raw_frames.items():
            fr = int(fr_k)
            q_frames[fr] = {}
            l_frames[fr] = {}
            for bname, tfm in bmap.items():
                if "axis_angles" in tfm:
                    q_frames[fr][bname] = _apply_multi_rotations(
                        arm_obj, bname, [(aa[:3], float(aa[3])) for aa in tfm["axis_angles"]]
                    )
                elif "euler" in tfm:
                    q_frames[fr][bname] = Euler(tfm["euler"], "XYZ").to_quaternion()
                elif "quat" in tfm:
                    q_frames[fr][bname] = Quaternion(tfm["quat"]).normalized()
                if "loc" in tfm:
                    l_frames[fr][bname] = tuple(float(v) for v in tfm["loc"])
        sk_frames = cdata.get("shape_keys")
        _push_nla_clip(arm_obj, clip_name, fps_frames, q_frames, l_frames, sk_frames, meshes)

    _reset_pose_rest(arm_obj, meshes)
    return arm_obj


# ---------------------------------------------------------------------------
# Public Dispatcher Entrypoint
# ---------------------------------------------------------------------------

def build_articulation_and_animations(plan, col, root, objs):
    """Create skeletal armature, skin weights, morphs, and NLA animations for a plan."""
    meshes = _collect_scene_meshes(col, objs)
    if not meshes:
        return None
    rig_cfg = plan.get("rig") or {}
    rtype = str(rig_cfg.get("type", "")).lower()
    if rtype == "human_studio":
        return _build_human_studio(plan, col, root, meshes)
    if rtype in ("creature_studio", "mechanical") or plan.get("articulation"):
        return _build_data_driven_rig(plan, col, root, meshes)
    return None
