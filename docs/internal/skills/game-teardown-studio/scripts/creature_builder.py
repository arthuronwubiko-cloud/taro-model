"""Procedural all-quad & articulated anatomy builder for all 6 game creatures.

Pure-Python coordinate / skeleton landmark definitions at module scope (zero top-level
``bpy`` or ``bmesh`` imports) paired with lazy-imported ``bmesh`` organic builders
invoked via ``blender_plan_build.make_part`` (``shape="procedural_mesh"``).

Supported creature presets:
  - ``quadruped`` (Dire Wolf, L=1.55m, shoulder height=0.92m)
  - ``dragon`` (Wyvern / Scaled Drake, L=3.40m, wingspan=4.60m)
  - ``serpent`` (Hooded Viper / Serpent, L=3.20m coiled strike stance)
  - ``spider`` (Giant Chitinous Arachnid, span=1.60m)
  - ``ogre`` (Heavy Brute, H=2.45m, barrel torso + tusks + pauldron + club fists)
  - ``goblin`` (Agile Trickster, H=1.22m, long swept ears + hooked nose + vest + 5-finger claws)
"""

from __future__ import annotations

import math


# ---------------------------------------------------------------------------
# Pure-Python Landmark & Skeleton Layout Helpers (Safe without Blender!)
# ---------------------------------------------------------------------------

def _vlerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def _vadd(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vscale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def _vlen(a):
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def _vnorm(a):
    l = _vlen(a)
    if l < 1e-8:
        return (0.0, 0.0, 1.0)
    return (a[0] / l, a[1] / l, a[2] / l)


def _vcross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def get_wolf_landmarks(s=1.0):
    """Exact landmarks for Dire Wolf facing -Y (front), resting on Z=0."""
    # Torso spline from rump (+Y) through ribcage to skull (-Y)
    spine_pts = [
        (0.0, 0.56 * s, 0.72 * s),   # pelvis
        (0.0, 0.28 * s, 0.74 * s),   # lumbar
        (0.0, -0.04 * s, 0.78 * s),  # chest/withers
        (0.0, -0.32 * s, 0.83 * s),  # upper chest / shoulder base
        (0.0, -0.50 * s, 0.96 * s),  # mid neck
        (0.0, -0.66 * s, 1.07 * s),  # head base
        (0.0, -0.94 * s, 1.02 * s),  # snout tip
    ]
    tail_pts = [
        (0.0, 0.62 * s, 0.72 * s),
        (0.0, 0.78 * s, 0.68 * s),
        (0.0, 0.94 * s, 0.56 * s),
        (0.0, 1.06 * s, 0.42 * s),
        (0.0, 1.15 * s, 0.30 * s),
        (0.0, 1.22 * s, 0.24 * s),
    ]
    legs = {}
    for side, sx in (("L", 1.0), ("R", -1.0)):
        # Foreleg (digitigrade carpal bounce)
        legs[f"fore_{side}"] = [
            (sx * 0.14 * s, -0.26 * s, 0.78 * s),  # scapula top
            (sx * 0.17 * s, -0.28 * s, 0.58 * s),  # shoulder
            (sx * 0.16 * s, -0.20 * s, 0.38 * s),  # elbow
            (sx * 0.16 * s, -0.26 * s, 0.17 * s),  # wrist/carpal
            (sx * 0.16 * s, -0.30 * s, 0.04 * s),  # paw
            (sx * 0.16 * s, -0.36 * s, 0.022 * s), # toe tip (grounded >= 0.0)
        ]
        # Hindleg (deep S-curve hock)
        legs[f"hind_{side}"] = [
            (sx * 0.13 * s, 0.50 * s, 0.72 * s),   # hip
            (sx * 0.17 * s, 0.44 * s, 0.50 * s),   # thigh/stifle
            (sx * 0.16 * s, 0.60 * s, 0.30 * s),   # knee/hock
            (sx * 0.16 * s, 0.52 * s, 0.13 * s),   # metatarsus
            (sx * 0.16 * s, 0.48 * s, 0.04 * s),   # paw
            (sx * 0.16 * s, 0.42 * s, 0.022 * s),  # toe tip (grounded >= 0.0)
        ]
    return {
        "spine": spine_pts,
        "tail": tail_pts,
        "legs": legs,
        "jaw_pivot": (0.0, -0.71 * s, 0.99 * s),
        "jaw_tip": (0.0, -0.92 * s, 0.97 * s),
        "eye_L": (0.072 * s, -0.77 * s, 1.095 * s),
        "eye_R": (-0.072 * s, -0.77 * s, 1.095 * s),
        "ear_L": ((0.068 * s, -0.64 * s, 1.16 * s), (0.115 * s, -0.58 * s, 1.31 * s)),
        "ear_R": ((-0.068 * s, -0.64 * s, 1.16 * s), (-0.115 * s, -0.58 * s, 1.31 * s)),
    }


def get_dragon_landmarks(s=1.0):
    """Exact landmarks for Scaled Dragon facing -Y, resting on Z=0, wingspan ~4.6m."""
    spine_pts = [
        (0.0, 0.58 * s, 0.88 * s),   # pelvis
        (0.0, 0.24 * s, 0.96 * s),   # lumbar
        (0.0, -0.14 * s, 1.08 * s),  # chest/wing_root
        (0.0, -0.44 * s, 1.18 * s),  # chest front
        (0.0, -0.68 * s, 1.44 * s),  # neck 1
        (0.0, -0.82 * s, 1.78 * s),  # neck 2
        (0.0, -0.96 * s, 2.04 * s),  # neck 3
        (0.0, -1.14 * s, 2.18 * s),  # head base
        (0.0, -1.56 * s, 2.12 * s),  # snout tip
    ]
    tail_pts = [
        (0.0, 0.62 * s, 0.87 * s),
        (0.0, 0.96 * s, 0.78 * s),
        (0.04 * s, 1.32 * s, 0.62 * s),
        (0.08 * s, 1.66 * s, 0.42 * s),
        (0.02 * s, 1.98 * s, 0.25 * s),
        (-0.06 * s, 2.26 * s, 0.14 * s),
        (-0.10 * s, 2.52 * s, 0.12 * s),
        (-0.12 * s, 2.74 * s, 0.14 * s),
    ]
    legs = {}
    wings = {}
    for side, sx in (("L", 1.0), ("R", -1.0)):
        legs[f"fore_{side}"] = [
            (sx * 0.26 * s, -0.34 * s, 0.98 * s),
            (sx * 0.34 * s, -0.26 * s, 0.60 * s),
            (sx * 0.34 * s, -0.34 * s, 0.28 * s),
            (sx * 0.35 * s, -0.40 * s, 0.058 * s),
            (sx * 0.35 * s, -0.52 * s, 0.036 * s),
        ]
        legs[f"hind_{side}"] = [
            (sx * 0.24 * s, 0.50 * s, 0.88 * s),
            (sx * 0.32 * s, 0.38 * s, 0.54 * s),
            (sx * 0.32 * s, 0.60 * s, 0.28 * s),
            (sx * 0.32 * s, 0.48 * s, 0.052 * s),
            (sx * 0.32 * s, 0.36 * s, 0.036 * s),
        ]
        sh = (sx * 0.26 * s, -0.22 * s, 1.24 * s)
        el = (sx * 0.74 * s, -0.02 * s, 1.54 * s)
        wr = (sx * 1.28 * s, -0.24 * s, 1.88 * s)
        th = (sx * 1.30 * s, -0.40 * s, 1.98 * s)
        f1a = (sx * 1.78 * s, -0.28 * s, 1.94 * s)
        f1b = (sx * 2.30 * s, -0.20 * s, 1.86 * s)
        f2a = (sx * 1.72 * s, -0.06 * s, 1.60 * s)
        f2b = (sx * 2.12 * s, 0.14 * s, 1.32 * s)
        f3a = (sx * 1.48 * s, 0.14 * s, 1.38 * s)
        f3b = (sx * 1.66 * s, 0.46 * s, 0.96 * s)
        wings[side] = {
            "sh": sh, "el": el, "wr": wr, "th": th,
            "f1a": f1a, "f1b": f1b, "f2a": f2a, "f2b": f2b, "f3a": f3a, "f3b": f3b,
            "flank": (sx * 0.24 * s, 0.34 * s, 0.92 * s),
        }
    return {
        "spine": spine_pts,
        "tail": tail_pts,
        "legs": legs,
        "wings": wings,
        "jaw_pivot": (0.0, -1.24 * s, 2.08 * s),
        "jaw_tip": (0.0, -1.54 * s, 2.04 * s),
        "eye_L": (0.115 * s, -1.28 * s, 2.22 * s),
        "eye_R": (-0.115 * s, -1.28 * s, 2.22 * s),
        "horn_L": ((0.10 * s, -1.14 * s, 2.29 * s), (0.24 * s, -0.82 * s, 2.52 * s)),
        "horn_R": ((-0.10 * s, -1.14 * s, 2.29 * s), (-0.24 * s, -0.82 * s, 2.52 * s)),
    }


def get_serpent_landmarks(s=1.0):
    """Coiled striking serpent spline (total arc length ~3.2m, elevated strike hood)."""
    # 21 Spine sample points: ground S-coil -> ascending S-neck -> raised viper head at -Y
    pts = []
    radii_rx = []
    radii_rz = []
    n = 21
    # Tail sits back in +Y coiled loop, rises cleanly in final 7 segments
    for i in range(n):
        t = i / (n - 1)  # 0 = tail tip, 1 = head base
        if t < 0.62:
            # Ground-resting sinuous S-coil along Z = max(0.015, radius)
            u = t / 0.62
            x = math.sin(u * math.pi * 2.15) * (0.42 * (1.0 - 0.35 * (1.0 - u))) * s
            y = (0.72 - u * 0.96) * s
            r_base = (0.014 + 0.056 * math.sin(min(1.0, u * 1.15) * math.pi * 0.5)) * s
            z = r_base
            rx = r_base * 1.08
            rz = r_base * 0.86
        else:
            # Raised cobra strike arc & flared hood
            u = (t - 0.62) / 0.38
            x = math.sin((1.0 - u) * 0.85) * 0.06 * s
            y = (-0.24 - math.sin(u * math.pi * 0.62) * 0.28 - u * 0.14) * s
            z = (0.065 + (u ** 0.82) * 0.88) * s
            hood_bulge = math.exp(-((u - 0.66) ** 2) / 0.045)
            rx = (0.060 - 0.014 * u + 0.072 * hood_bulge) * s
            rz = (0.052 - 0.010 * u) * s
        pts.append((x, y, z))
        radii_rx.append(rx)
        radii_rz.append(rz)
    head_base = pts[-1]
    head_tip = (0.0, head_base[1] - 0.24 * s, head_base[2] - 0.04 * s)
    jaw_pivot = (0.0, head_base[1] - 0.04 * s, head_base[2] - 0.025 * s)
    jaw_tip = (0.0, head_base[1] - 0.22 * s, head_base[2] - 0.060 * s)
    return {
        "spine": pts,
        "radii_rx": radii_rx,
        "radii_rz": radii_rz,
        "head_base": head_base,
        "head_tip": head_tip,
        "jaw_pivot": jaw_pivot,
        "jaw_tip": jaw_tip,
        "eye_L": (0.048 * s, head_base[1] - 0.11 * s, head_base[2] + 0.016 * s),
        "eye_R": (-0.048 * s, head_base[1] - 0.11 * s, head_base[2] + 0.016 * s),
        "tongue_base": (0.0, head_base[1] - 0.20 * s, head_base[2] - 0.042 * s),
        "tongue_tip": (0.0, head_base[1] - 0.34 * s, head_base[2] - 0.075 * s),
    }


def get_spider_landmarks(s=1.0):
    """Exact landmarks for giant arachnid facing -Y (span ~1.6m, Z>=0 ground contact)."""
    prosoma = (0.0, -0.14 * s, 0.28 * s)
    prosoma_front = (0.0, -0.36 * s, 0.26 * s)
    pedicel = (0.0, 0.06 * s, 0.25 * s)
    opistho_mid = (0.0, 0.34 * s, 0.34 * s)
    opistho_end = (0.0, 0.62 * s, 0.30 * s)

    # 8 legs (L1..L4 on +X, R1..R4 on -X), fanning realistically from prosoma
    leg_angles_deg = [52.0, 22.0, -10.0, -44.0]  # forwardmost to rearmost angle from X axis
    leg_spans = [0.76 * s, 0.72 * s, 0.70 * s, 0.78 * s]
    legs = {}
    for idx, (ang_d, span) in enumerate(zip(leg_angles_deg, leg_spans), start=1):
        ang = math.radians(ang_d)
        for side, sx in (("L", 1.0), ("R", -1.0)):
            dx = sx * math.cos(ang)
            dy = -math.sin(ang)  # +ang sweeps toward -Y front!
            p0 = (sx * 0.12 * s, (-0.26 + (idx - 1) * 0.075) * s, 0.24 * s)  # coxa root
            p1 = (p0[0] + dx * 0.14 * s, p0[1] + dy * 0.14 * s, 0.29 * s)     # trochanter/femur start
            p2 = (p0[0] + dx * span * 0.45, p0[1] + dy * span * 0.45, 0.56 * s)  # high arched femur peak
            p3 = (p0[0] + dx * span * 0.76, p0[1] + dy * span * 0.76, 0.26 * s)  # tibia mid
            p4 = (p0[0] + dx * span * 0.96, p0[1] + dy * span * 0.96, 0.015 * s) # tarsus claw tip on floor
            legs[f"leg_{side}{idx}"] = [p0, p1, p2, p3, p4]

    return {
        "prosoma": prosoma,
        "prosoma_front": prosoma_front,
        "pedicel": pedicel,
        "opistho_mid": opistho_mid,
        "opistho_end": opistho_end,
        "legs": legs,
    }


def get_ogre_goblin_landmarks(species="ogre", scale=1.0):
    """Proportional skeleton landmarks for Ogre (H=2.45m) and Goblin (H=1.22m) facing -Y."""
    is_ogre = (species == "ogre")
    H = (2.45 if is_ogre else 1.22) * scale
    # Ratios carefully calibrated to creature archetypes
    hip_x = (0.165 if is_ogre else 0.115) * H
    sh_x = (0.295 if is_ogre else 0.210) * H
    elbow_x = (0.435 if is_ogre else 0.355) * H
    wrist_x = (0.565 if is_ogre else 0.485) * H
    hand_x = (0.640 if is_ogre else 0.565) * H
    sh_z = (0.765 if is_ogre else 0.735) * H
    elb_z = (0.595 if is_ogre else 0.575) * H
    wr_z = (0.445 if is_ogre else 0.440) * H
    hd_z = (0.375 if is_ogre else 0.370) * H
    ear_z = (0.885 if is_ogre else 0.870) * H

    lm = {
        "H": H,
        "hips": (0.0, 0.0, 0.465 * H),
        "spine": (0.0, -0.01 * H if is_ogre else 0.01 * H, 0.56 * H),
        "chest": (0.0, -0.02 * H if is_ogre else -0.015 * H, 0.675 * H),
        "upper_chest": (0.0, -0.01 * H, 0.765 * H),
        "neck": (0.0, -0.01 * H, 0.810 * H),
        "head_base": (0.0, -0.02 * H, 0.845 * H),
        "head_top": (0.0, -0.02 * H, 0.995 * H),
        "jaw_pivot": (0.0, -0.03 * H, 0.880 * H),
        "jaw_tip": (0.0, (-0.115 if is_ogre else -0.135) * H, 0.840 * H),
    }
    for side, sx in (("L", 1.0), ("R", -1.0)):
        lm[f"eye.{side}"] = (sx * (0.038 if is_ogre else 0.044) * H, (-0.095 if is_ogre else -0.115) * H, 0.925 * H)
        lm[f"brow.{side}"] = (sx * (0.038 if is_ogre else 0.044) * H, (-0.100 if is_ogre else -0.118) * H, 0.946 * H)
        lm[f"ear.{side}"] = (sx * (0.072 if is_ogre else 0.088) * H, 0.0, ear_z)
        lm[f"ear_tip.{side}"] = (sx * (0.105 if is_ogre else 0.255) * H, (0.015 if is_ogre else 0.095) * H, (ear_z + 0.015 * H) if is_ogre else (ear_z + 0.065 * H))
        lm[f"clavicle.{side}"] = (sx * 0.06 * H, -0.01 * H, 0.77 * H)
        lm[f"shoulder.{side}"] = (sx * sh_x, -0.01 * H, sh_z)
        lm[f"elbow.{side}"] = (sx * elbow_x, 0.015 * H, elb_z)
        lm[f"wrist.{side}"] = (sx * wrist_x, -0.01 * H, wr_z)
        lm[f"hand.{side}"] = (sx * hand_x, -0.015 * H, hd_z)
        lm[f"hip.{side}"] = (sx * hip_x * 0.55, 0.0, 0.455 * H)
        lm[f"knee.{side}"] = (sx * hip_x * 0.56, -0.02 * H, 0.245 * H)
        lm[f"ankle.{side}"] = (sx * hip_x * 0.58, 0.01 * H, 0.055 * H)
        lm[f"foot.{side}"] = (sx * hip_x * 0.58, -0.075 * H, 0.025 * H)
        lm[f"toe.{side}"] = (sx * hip_x * 0.58, -0.135 * H, 0.015 * H)

        # 5-finger phalanx chains matching hand angle
        w_p = lm[f"wrist.{side}"]
        h_p = lm[f"hand.{side}"]
        hdir = _vnorm(_vsub(h_p, w_p))
        fwd_f = (0.0, -1.0, 0.0)
        up_f = (0.0, 0.0, 1.0)
        palm_len = _vlen(_vsub(h_p, w_p))
        f_len_base = (0.072 if is_ogre else 0.088) * H
        f_offsets = [
            ("thumb", 0.35, -0.042 * H, 0.020 * H, 0.72),
            ("index", 0.92, -0.032 * H, 0.010 * H, 0.95),
            ("middle", 1.02, -0.010 * H, 0.008 * H, 1.05),
            ("ring", 0.96, 0.012 * H, 0.006 * H, 0.96),
            ("pinky", 0.84, 0.032 * H, 0.004 * H, 0.80),
        ]
        for fname, dist_f, dy_f, dz_f, lscale in f_offsets:
            p0 = _vadd(w_p, _vadd(_vscale(hdir, palm_len * dist_f), (0.0, dy_f, dz_f)))
            fdir = _vnorm(_vadd(hdir, (0.0, -0.45 if fname == "thumb" else 0.0, -0.25)))
            fl = f_len_base * lscale
            lm[f"{fname}_chain.{side}"] = [
                p0,
                _vadd(p0, _vscale(fdir, fl * 0.42)),
                _vadd(p0, _vscale(fdir, fl * 0.76)),
                _vadd(p0, _vscale(fdir, fl)),
            ]
    return lm


# ---------------------------------------------------------------------------
# Lazy-Imported BMesh Organic Procedural Helpers (Called ONLY Inside Blender)
# ---------------------------------------------------------------------------

def _get_bm_tools():
    import bmesh
    from mathutils import Matrix, Vector
    return bmesh, Matrix, Vector


def _add_loft(bm, rings, cap_start=True, cap_end=True):
    """Loft a sequence of elliptical/custom rings cleanly into all-quad geometry.

    Each entry in ``rings`` is a list of ``Vector`` positions around the perimeter
    with constant vertex count ``seg``.
    """
    bmesh, _, _ = _get_bm_tools()
    if len(rings) < 2:
        return []
    loops = [[bm.verts.new(pt) for pt in r] for r in rings]
    faces = []
    seg = len(loops[0])
    for i in range(len(loops) - 1):
        r0, r1 = loops[i], loops[i + 1]
        for j in range(seg):
            jn = (j + 1) % seg
            faces.append(bm.faces.new((r0[j], r0[jn], r1[jn], r1[j])))
    if cap_start:
        c0 = sum((v.co for v in loops[0]), _get_bm_tools()[2]()) / seg
        prev_v = bm.verts.new(c0)
        for j in range(seg):
            jn = (j + 1) % seg
            faces.append(bm.faces.new((prev_v, loops[0][jn], loops[0][j])))
    if cap_end:
        c1 = sum((v.co for v in loops[-1]), _get_bm_tools()[2]()) / seg
        end_v = bm.verts.new(c1)
        for j in range(seg):
            jn = (j + 1) % seg
            faces.append(bm.faces.new((loops[-1][j], loops[-1][jn], end_v)))
    return faces


def _build_frame_ring(center, tangent, up_hint, rx, ry, seg=14, ridge_top=0.0, flat_bot=1.0,
                      hood_flare=0.0):
    """Construct a perimeter ring around ``center`` with dorsal/ventral organic sculpting."""
    _, _, Vector = _get_bm_tools()
    t = Vector(tangent).normalized()
    u = Vector(up_hint)
    if abs(t.dot(u.normalized())) > 0.96:
        u = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.9 else Vector((1.0, 0.0, 0.0))
    side = t.cross(u).normalized()
    up = side.cross(t).normalized()
    pts = []
    for k in range(seg):
        ang = (2.0 * math.pi * k) / seg
        cx = math.cos(ang)
        sz = math.sin(ang)
        lx = cx * rx * (1.0 + hood_flare * max(0.0, 1.0 - abs(sz) * 1.4))
        lz = sz * ry
        if sz > 0.35 and ridge_top > 0.0:
            lz += ridge_top * ((sz - 0.35) / 0.65) ** 2 * ry
        if sz < 0.0:
            lz *= flat_bot
        pts.append(Vector(center) + side * lx + up * lz)
    return pts


def _add_uv_dome(bm, center, rx, ry, rz, seg=12, rings=8, rot_deg=(0, 0, 0)):
    bmesh, Matrix, Vector = _get_bm_tools()
    mat = Matrix.Identity(4)
    rot = (
        Matrix.Rotation(math.radians(rot_deg[2]), 4, "Z")
        @ Matrix.Rotation(math.radians(rot_deg[1]), 4, "Y")
        @ Matrix.Rotation(math.radians(rot_deg[0]), 4, "X")
    )
    scl = Matrix.Diagonal((rx, ry, rz, 1.0))
    loc = Matrix.Translation(Vector(center))
    bmesh.ops.create_uvsphere(
        bm, u_segments=seg, v_segments=rings, radius=1.0, matrix=loc @ rot @ scl
    )


def _add_taper_tube(bm, pts, radii, seg=8, cap_tip=True):
    """Loft a smooth curved fang, horn, claw, ear, or tail along ``pts`` with ``radii``."""
    _, _, Vector = _get_bm_tools()
    rings = []
    n = len(pts)
    for i, (p, r) in enumerate(zip(pts, radii)):
        p_v = Vector(p)
        if i == 0:
            tang = Vector(pts[1]) - p_v
        elif i == n - 1:
            tang = p_v - Vector(pts[-2])
        else:
            tang = Vector(pts[i + 1]) - Vector(pts[i - 1])
        rx, ry = (r[0], r[1]) if isinstance(r, (tuple, list)) else (r, r)
        rings.append(_build_frame_ring(p_v, tang, (0.0, 0.0, 1.0), rx, ry, seg=seg))
    _add_loft(bm, rings, cap_start=True, cap_end=cap_tip)


def _add_limb_with_claws(bm, pts, radii, claws=3, claw_len=0.05, seg=10, include_claws=True):
    """Build articulated digitigrade/plantar limb + splayed toe pads (claws built cleanly)."""
    _, _, Vector = _get_bm_tools()
    rings = []
    n = len(pts)
    for i, (p, (rx, ry)) in enumerate(zip(pts, radii)):
        p_v = Vector(p)
        if i == 0:
            tang = Vector(pts[1]) - p_v
        elif i == n - 1:
            tang = p_v - Vector(pts[-2])
        else:
            tang = Vector(pts[i + 1]) - Vector(pts[i - 1])
        rings.append(_build_frame_ring(p_v, tang, (0.0, -1.0, 0.0), rx, ry, seg=seg))
    _add_loft(bm, rings, cap_start=True, cap_end=True)

    # Rounded splayed paw/foot dome at penultimate -> final toe joint
    paw_c = Vector(pts[-2]).lerp(Vector(pts[-1]), 0.55)
    paw_rx = radii[-1][0] * 1.35
    paw_ry = (Vector(pts[-1]) - Vector(pts[-2])).length * 0.75 + radii[-1][1]
    _add_uv_dome(bm, paw_c, paw_rx, paw_ry, radii[-1][1] * 0.95, seg=10, rings=6)


# ---------------------------------------------------------------------------
# Specific Creature Procedural Builders
# ---------------------------------------------------------------------------

def _build_wolf(bm, builder_name, scale=1.0):
    _, _, Vector = _get_bm_tools()
    lm = get_wolf_landmarks(scale)
    s = scale

    if builder_name == "creature_wolf_body":
        # Continuous smooth wolf torso -> deep chest ruff -> sculpted cranium -> tapered muzzle
        sp = lm["spine"]
        specs = [
            ((0.0, 0.62 * s, 0.71 * s), (0.0, -1.0, 0.02), 0.132 * s, 0.150 * s, 0.06, 0.90),
            (sp[0], (0.0, -1.0, 0.03), 0.152 * s, 0.168 * s, 0.06, 0.92),
            ((0.0, 0.40 * s, 0.72 * s), (0.0, -1.0, 0.04), 0.146 * s, 0.160 * s, 0.06, 0.90),
            (sp[1], (0.0, -1.0, 0.06), 0.142 * s, 0.158 * s, 0.06, 0.88),
            ((0.0, 0.12 * s, 0.75 * s), (0.0, -1.0, 0.10), 0.160 * s, 0.184 * s, 0.08, 0.90),
            (sp[2], (0.0, -1.0, 0.14), 0.174 * s, 0.205 * s, 0.10, 0.92),
            (sp[3], (0.0, -0.94, 0.28), 0.168 * s, 0.186 * s, 0.10, 0.92),
            (sp[4], (0.0, -0.82, 0.54), 0.132 * s, 0.140 * s, 0.08, 0.94),
            (sp[5], (0.0, -0.95, 0.22), 0.124 * s, 0.112 * s, 0.05, 0.94),
            ((0.0, -0.75 * s, 1.07 * s), (0.0, -0.98, -0.10), 0.114 * s, 0.098 * s, 0.04, 0.86),
            ((0.0, -0.84 * s, 1.045 * s), (0.0, -0.99, -0.12), 0.058 * s, 0.050 * s, 0.04, 0.72),
            (sp[6], (0.0, -0.99, -0.10), 0.036 * s, 0.032 * s, 0.02, 0.74),
        ]
        rings = [_build_frame_ring(p, t, (0, 0, 1), rx, ry, seg=14, ridge_top=rt, flat_bot=fb)
                 for p, t, rx, ry, rt, fb in specs]
        _add_loft(bm, rings, cap_start=True, cap_end=True)

        # Deeply rooted triangular ears + sleek swept cheek ruff + muscular digitigrade limbs inside torso
        for side, sx in (("L", 1.0), ("R", -1.0)):
            eb, et = lm[f"ear_{side}"]
            eb_in = (sx * 0.052 * s, eb[1] - 0.015 * s, eb[2] - 0.11 * s)
            mid_e = _vlerp(eb_in, et, 0.56)
            _add_taper_tube(
                bm, [eb_in, (eb[0] * 0.92, eb[1], eb[2] - 0.02 * s), mid_e, (et[0], et[1], et[2] - 0.02 * s)],
                [(0.044 * s, 0.028 * s), (0.040 * s, 0.024 * s), (0.030 * s, 0.017 * s), (0.007 * s, 0.005 * s)],
                seg=8,
            )
            # Swept cheek fur ruff emerging smoothly behind mandible
            _add_taper_tube(
                bm,
                [(sx * 0.075 * s, -0.71 * s, 1.03 * s), (sx * 0.128 * s, -0.63 * s, 1.015 * s), (sx * 0.105 * s, -0.56 * s, 1.00 * s)],
                [(0.028 * s, 0.032 * s), (0.022 * s, 0.026 * s), (0.006 * s, 0.006 * s)],
                seg=8,
            )
            f_pts = lm["legs"][f"fore_{side}"]
            f_in = (sx * 0.07 * s, f_pts[0][1], f_pts[0][2] + 0.02 * s)
            _add_limb_with_claws(
                bm,
                [f_in, f_pts[0], _vlerp(f_pts[0], f_pts[1], 0.55), f_pts[1], f_pts[2], f_pts[3], f_pts[4], f_pts[5]],
                [(0.100 * s, 0.125 * s), (0.098 * s, 0.120 * s), (0.080 * s, 0.095 * s),
                 (0.066 * s, 0.076 * s), (0.048 * s, 0.052 * s), (0.038 * s, 0.040 * s),
                 (0.048 * s, 0.034 * s), (0.034 * s, 0.022 * s)],
                seg=10,
            )
            h_pts = lm["legs"][f"hind_{side}"]
            h_in = (sx * 0.065 * s, h_pts[0][1], h_pts[0][2] + 0.02 * s)
            _add_limb_with_claws(
                bm,
                [h_in, h_pts[0], _vlerp(h_pts[0], h_pts[1], 0.55), h_pts[1], h_pts[2], h_pts[3], h_pts[4], h_pts[5]],
                [(0.115 * s, 0.145 * s), (0.112 * s, 0.140 * s), (0.090 * s, 0.108 * s),
                 (0.074 * s, 0.090 * s), (0.048 * s, 0.058 * s), (0.036 * s, 0.040 * s),
                 (0.048 * s, 0.034 * s), (0.034 * s, 0.022 * s)],
                seg=10,
            )

        # Bushy tapered wolf tail cleanly emerging from pelvis
        t_r = [(0.052 * s, 0.054 * s), (0.082 * s, 0.086 * s), (0.086 * s, 0.090 * s),
               (0.074 * s, 0.078 * s), (0.046 * s, 0.048 * s), (0.016 * s, 0.016 * s)]
        _add_taper_tube(bm, [(0.0, 0.54 * s, 0.72 * s)] + lm["tail"][1:], t_r, seg=10)
        for v in bm.verts:
            if v.co.z < 0.0:
                v.co.z = 0.0

    elif builder_name == "creature_wolf_jaw":
        jp = lm["jaw_pivot"]
        jt = lm["jaw_tip"]
        _add_taper_tube(
            bm,
            [jp, _vlerp(jp, jt, 0.45), jt],
            [(0.064 * s, 0.036 * s), (0.044 * s, 0.028 * s), (0.028 * s, 0.020 * s)],
            seg=10,
        )

    elif builder_name == "creature_wolf_eyes":
        for side in ("L", "R"):
            ep = lm[f"eye_{side}"]
            _add_uv_dome(bm, (ep[0] * 1.04, ep[1] - 0.006 * s, ep[2] + 0.003 * s), 0.023 * s, 0.023 * s, 0.023 * s, seg=12, rings=8)

    elif builder_name == "creature_wolf_fangs_claws":
        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm,
                [(sx * 0.026 * s, -0.89 * s, 1.00 * s), (sx * 0.026 * s, -0.895 * s, 0.968 * s)],
                [0.008 * s, 0.0018 * s], seg=6,
            )
            _add_taper_tube(
                bm,
                [(sx * 0.022 * s, -0.88 * s, 0.975 * s), (sx * 0.022 * s, -0.885 * s, 1.000 * s)],
                [0.007 * s, 0.0015 * s], seg=6,
            )
            for lkey in (f"fore_{'L' if sx > 0 else 'R'}", f"hind_{'L' if sx > 0 else 'R'}"):
                toe = lm["legs"][lkey][-1]
                for cx in (-0.026 * s, 0.0, 0.026 * s):
                    p0 = (toe[0] + cx, toe[1], toe[2] + 0.012 * s)
                    p1 = (toe[0] + cx * 1.1, toe[1] - 0.048 * s, 0.004 * s)
                    _add_taper_tube(bm, [p0, p1], [0.009 * s, 0.002 * s], seg=6)
        for v in bm.verts:
            if v.co.z < 0.0:
                v.co.z = 0.0


def _build_dragon(bm, builder_name, scale=1.0):
    _, _, Vector = _get_bm_tools()
    lm = get_dragon_landmarks(scale)
    s = scale

    if builder_name == "creature_dragon_body":
        sp = lm["spine"]
        torso_specs = [
            (sp[0], (0.0, -1.0, 0.15), 0.25 * s, 0.27 * s, 0.12, 0.88),
            (sp[1], (0.0, -1.0, 0.20), 0.24 * s, 0.26 * s, 0.12, 0.88),
            (sp[2], (0.0, -1.0, 0.28), 0.34 * s, 0.38 * s, 0.14, 0.92),
            (sp[3], (0.0, -0.85, 0.50), 0.29 * s, 0.32 * s, 0.14, 0.90),
            (sp[4], (0.0, -0.55, 0.84), 0.20 * s, 0.22 * s, 0.16, 0.88),
            (sp[5], (0.0, -0.42, 0.90), 0.165 * s, 0.19 * s, 0.16, 0.88),
            (sp[6], (0.0, -0.62, 0.78), 0.150 * s, 0.165 * s, 0.14, 0.88),
            (sp[7], (0.0, -0.96, 0.25), 0.162 * s, 0.148 * s, 0.12, 0.86),
            ((0.0, -1.34 * s, 2.15 * s), (0.0, -0.99, -0.10), 0.124 * s, 0.108 * s, 0.10, 0.74),
            (sp[8], (0.0, -0.99, -0.08), 0.068 * s, 0.056 * s, 0.08, 0.76),
        ]
        rings = [_build_frame_ring(p, t, (0, 0, 1), rx, ry, seg=14, ridge_top=rt, flat_bot=fb)
                 for p, t, rx, ry, rt, fb in torso_specs]
        _add_loft(bm, rings, cap_start=True, cap_end=True)

        # Flush brow ridges + Cheek horn spurs + Tail whip + Deeply-rooted 4 muscular limbs
        for side, sx in (("L", 1.0), ("R", -1.0)):
            _add_uv_dome(bm, (sx * 0.092 * s, -1.27 * s, 2.238 * s), 0.040 * s, 0.084 * s, 0.026 * s, seg=8, rings=6, rot_deg=(0, sx * -14, 0))
            _add_taper_tube(
                bm,
                [(sx * 0.115 * s, -1.14 * s, 2.16 * s), (sx * 0.225 * s, -1.04 * s, 2.18 * s)],
                [0.036 * s, 0.006 * s], seg=6,
            )
            fpts = lm["legs"][f"fore_{side}"]
            f_in = (sx * 0.11 * s, fpts[0][1], fpts[0][2] + 0.03 * s)
            _add_limb_with_claws(
                bm, [f_in] + fpts,
                [(0.168 * s, 0.195 * s), (0.155 * s, 0.180 * s), (0.108 * s, 0.122 * s),
                 (0.076 * s, 0.084 * s), (0.088 * s, 0.058 * s), (0.096 * s, 0.036 * s)],
                seg=10,
            )
            hpts = lm["legs"][f"hind_{side}"]
            h_in = (sx * 0.10 * s, hpts[0][1], hpts[0][2] + 0.03 * s)
            _add_limb_with_claws(
                bm, [h_in] + hpts,
                [(0.185 * s, 0.220 * s), (0.172 * s, 0.210 * s), (0.122 * s, 0.138 * s),
                 (0.082 * s, 0.092 * s), (0.086 * s, 0.052 * s), (0.095 * s, 0.036 * s)],
                seg=10,
            )

        t_pts = lm["tail"]
        t_rad = [(0.19 * s, 0.20 * s), (0.14 * s, 0.15 * s), (0.105 * s, 0.11 * s),
                 (0.078 * s, 0.080 * s), (0.054 * s, 0.056 * s), (0.038 * s, 0.035 * s),
                 (0.115 * s, 0.025 * s), (0.018 * s, 0.014 * s)]  # spade flare!
        _add_taper_tube(bm, t_pts, t_rad, seg=10)
        for v in bm.verts:
            if v.co.z < 0.0:
                v.co.z = 0.0

    elif builder_name == "creature_dragon_jaw":
        jp, jt = lm["jaw_pivot"], lm["jaw_tip"]
        _add_taper_tube(
            bm,
            [jp, _vlerp(jp, jt, 0.5), jt],
            [(0.110 * s, 0.062 * s), (0.076 * s, 0.046 * s), (0.048 * s, 0.032 * s)],
            seg=10,
        )

    elif builder_name in ("creature_dragon_wing_L", "creature_dragon_wing_R"):
        side = "L" if builder_name.endswith("_L") else "R"
        w = lm["wings"][side]
        # Arm spars (upper, forearm, wrist, 3 finger ribs)
        _add_taper_tube(bm, [w["sh"], w["el"], w["wr"]],
                        [0.072 * s, 0.052 * s, 0.042 * s], seg=8)
        for tip_a, tip_b in ((w["f1a"], w["f1b"]), (w["f2a"], w["f2b"]), (w["f3a"], w["f3b"])):
            _add_taper_tube(bm, [w["wr"], tip_a, tip_b], [0.034 * s, 0.022 * s, 0.008 * s], seg=8)

        # Solidified single-sheet scalloped quad wing membrane (0.007m thickness, zero shared-spar internal walls)
        spar_seqs = [
            [Vector(w["wr"]), Vector(w["f1a"]), Vector(w["f1b"])],
            [Vector(w["wr"]), Vector(w["f2a"]), Vector(w["f2b"])],
            [Vector(w["wr"]), Vector(w["f3a"]), Vector(w["f3b"])],
            [Vector(w["el"]), Vector(w["sh"]).lerp(Vector(w["flank"]), 0.45), Vector(w["flank"])],
        ]
        nrm_z = Vector((0.0, 0.0, 0.0035 * s))
        grid_top, grid_bot = [], []
        for u_i in range(4):
            u = 0.10 + 0.90 * (u_i / 3.0)
            spar_pts = [
                (sq[0].lerp(sq[1], u * 2.0) if u <= 0.5 else sq[1].lerp(sq[2], (u - 0.5) * 2.0))
                for sq in spar_seqs
            ]
            row_t, row_b = [], []
            for bay in range(3):
                pa, pb = spar_pts[bay], spar_pts[bay + 1]
                v_steps = (0, 1, 2) if bay < 2 else (0, 1, 2, 3)
                for v_i in v_steps:
                    v = v_i / 3.0
                    pt = pa.lerp(pb, v)
                    arch = math.sin(v * math.pi) * (0.04 * u * s)
                    pt_in = pt + Vector((0.0, -arch, arch * 0.4))
                    row_t.append(bm.verts.new(pt_in + nrm_z))
                    row_b.append(bm.verts.new(pt_in - nrm_z))
            grid_top.append(row_t)
            grid_bot.append(row_b)
        ncols = len(grid_top[0])  # 10
        for r in range(3):
            for c in range(ncols - 1):
                bm.faces.new((grid_top[r][c], grid_top[r + 1][c], grid_top[r + 1][c + 1], grid_top[r][c + 1]))
                bm.faces.new((grid_bot[r][c], grid_bot[r][c + 1], grid_bot[r + 1][c + 1], grid_bot[r + 1][c]))
        for c in range(ncols - 1):
            bm.faces.new((grid_top[3][c], grid_bot[3][c], grid_bot[3][c + 1], grid_top[3][c + 1]))
            bm.faces.new((grid_top[0][c + 1], grid_bot[0][c + 1], grid_bot[0][c], grid_top[0][c]))
        for r in range(3):
            bm.faces.new((grid_top[r][0], grid_top[r + 1][0], grid_bot[r + 1][0], grid_bot[r][0]))
            bm.faces.new((grid_bot[r][ncols - 1], grid_bot[r + 1][ncols - 1], grid_top[r + 1][ncols - 1], grid_top[r][ncols - 1]))
        _w_thumb = lm["wings"]["L" if builder_name.endswith("_L") else "R"]
        _add_taper_tube(bm, [_w_thumb["wr"], _w_thumb["th"]], [0.024 * s, 0.005 * s], seg=6)

    elif builder_name == "creature_dragon_horns_claws":
        # Deep-rooted curved horns + dorsal ridge spines + toe claws + fangs (wing thumb claw moved to wing mesh)
        for side, sx in (("L", 1.0), ("R", -1.0)):
            hb, ht = lm[f"horn_{side}"]
            hb_in = (hb[0] * 0.72, hb[1] - 0.04 * s, hb[2] - 0.08 * s)
            hm = _vlerp(hb_in, ht, 0.50)
            hm = (hm[0] * 0.90, hm[1] - 0.03 * s, hm[2] - 0.04 * s)
            _add_taper_tube(bm, [hb_in, hb, hm, ht], [0.064 * s, 0.052 * s, 0.034 * s, 0.007 * s], seg=8)
            for lkey in (f"fore_{side}", f"hind_{side}"):
                toe = lm["legs"][lkey][-1]
                for cx in (-0.048 * s, 0.0, 0.048 * s):
                    p0 = (toe[0] + cx, toe[1], toe[2] + 0.018 * s)
                    p1 = (toe[0] + cx * 1.1, toe[1] - 0.095 * s, 0.005 * s)
                    _add_taper_tube(bm, [p0, p1], [0.018 * s, 0.003 * s], seg=6)
            _add_taper_tube(bm, [(sx * 0.048 * s, -1.49 * s, 2.09 * s), (sx * 0.048 * s, -1.50 * s, 2.045 * s)], [0.014 * s, 0.002 * s], seg=6)
            _add_taper_tube(bm, [(sx * 0.036 * s, -1.47 * s, 2.045 * s), (sx * 0.036 * s, -1.48 * s, 2.082 * s)], [0.011 * s, 0.002 * s], seg=6)

        # Dorsal crest spines rooted cleanly into spine
        crest_pts = [lm["spine"][6], lm["spine"][5], lm["spine"][4], lm["spine"][3],
                     lm["spine"][2], lm["spine"][1], lm["spine"][0],
                     lm["tail"][1], lm["tail"][2], lm["tail"][3], lm["tail"][4]]
        for idx, cp in enumerate(crest_pts):
            h_sp = (0.14 - idx * 0.007) * s
            _add_taper_tube(
                bm,
                [(cp[0], cp[1], cp[2] + 0.07 * s), (cp[0], cp[1] + 0.08 * s, cp[2] + 0.09 * s + h_sp)],
                [0.034 * s, 0.005 * s], seg=6,
            )

    elif builder_name == "creature_dragon_eyes":
        for side in ("L", "R"):
            _add_uv_dome(bm, lm[f"eye_{side}"], 0.036 * s, 0.036 * s, 0.032 * s, seg=12, rings=8)


def _build_serpent(bm, builder_name, scale=1.0):
    _, _, Vector = _get_bm_tools()
    lm = get_serpent_landmarks(scale)
    s = scale
    if builder_name == "creature_serpent_body":
        pts = lm["spine"]
        rxs = lm["radii_rx"]
        rzs = lm["radii_rz"]
        hb = lm["head_base"]
        ht = lm["head_tip"]
        all_specs = []
        n = len(pts)
        for i, p in enumerate(pts):
            is_hood = (n - 6 <= i <= n - 2)
            all_specs.append((p, rxs[i], rzs[i], 0.08, 0.72, (0.48 if is_hood else 0.0)))
        all_specs.extend([
            (_vlerp(hb, ht, 0.30), 0.086 * s, 0.052 * s, 0.10, 0.74, 0.0),
            (_vlerp(hb, ht, 0.65), 0.062 * s, 0.038 * s, 0.08, 0.72, 0.0),
            (ht, 0.032 * s, 0.020 * s, 0.04, 0.74, 0.0),
        ])
        # Twist-free parallel-transport frame sequence along full coiled-to-vertical-to-head spline
        rings = []
        prev_up = Vector((0.0, 0.0, 1.0))
        m = len(all_specs)
        for i, (pos, rx, ry, rt, fb, hf) in enumerate(all_specs):
            p_v = Vector(pos)
            if i == 0:
                t_v = Vector(all_specs[1][0]) - p_v
            elif i == m - 1:
                t_v = p_v - Vector(all_specs[-2][0])
            else:
                t_v = Vector(all_specs[i + 1][0]) - Vector(all_specs[i - 1][0])
            t_v.normalize()
            up_v = prev_up - t_v * prev_up.dot(t_v)
            if up_v.length < 1e-4:
                up_v = Vector((0.0, -1.0, 0.0)) - t_v * t_v.y
            up_v.normalize()
            prev_up = up_v
            rings.append(_build_frame_ring(
                pos, t_v, up_v, rx, ry, seg=14,
                ridge_top=rt, flat_bot=fb, hood_flare=hf,
            ))
        _add_loft(bm, rings, cap_start=True, cap_end=True)

        # Flush supraocular brow plates nestled cleanly into cranium without protruding bumps
        for sx in (1.0, -1.0):
            _add_uv_dome(bm, (sx * 0.038 * s, hb[1] - 0.11 * s, hb[2] + 0.014 * s), 0.016 * s, 0.038 * s, 0.010 * s, seg=8, rings=6)

    elif builder_name == "creature_serpent_jaw":
        jp, jt = lm["jaw_pivot"], lm["jaw_tip"]
        _add_taper_tube(
            bm, [jp, _vlerp(jp, jt, 0.5), jt],
            [(0.062 * s, 0.024 * s), (0.044 * s, 0.018 * s), (0.024 * s, 0.012 * s)], seg=10,
        )

    elif builder_name == "creature_serpent_eyes":
        for side in ("L", "R"):
            ep = lm[f"eye_{side}"]
            _add_uv_dome(bm, (ep[0] * 1.06, ep[1] - 0.006 * s, ep[2] + 0.004 * s), 0.018 * s, 0.020 * s, 0.017 * s, seg=12, rings=8)

    elif builder_name == "creature_serpent_fangs_tongue":
        hb, ht = lm["head_base"], lm["head_tip"]
        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm,
                [(sx * 0.018 * s, ht[1] + 0.045 * s, ht[2] + 0.002 * s),
                 (sx * 0.018 * s, ht[1] + 0.048 * s, ht[2] - 0.020 * s)],
                [0.0055 * s, 0.0012 * s], seg=6,
            )
        # Compact forked tongue emerging smoothly between closed jaws
        jp, jt = lm["jaw_pivot"], lm["jaw_tip"]
        tb = (0.0, jt[1] + 0.04 * s, jt[2] + 0.006 * s)
        tt = (0.0, jt[1] - 0.075 * s, jt[2] - 0.018 * s)
        tm = _vlerp(tb, tt, 0.65)
        _add_taper_tube(bm, [tb, tm], [0.006 * s, 0.004 * s], seg=6)
        for sx in (1.0, -1.0):
            _add_taper_tube(bm, [tm, (tm[0] + sx * 0.018 * s, tt[1], tt[2])], [0.0035 * s, 0.0012 * s], seg=6)


def _build_spider(bm, builder_name, scale=1.0):
    lm = get_spider_landmarks(scale)
    s = scale
    if builder_name == "creature_spider_body":
        p_specs = [
            ((0.0, -0.35 * s, 0.25 * s), (0, 1, 0), 0.11 * s, 0.08 * s),
            ((0.0, -0.22 * s, 0.29 * s), (0, 1, 0), 0.18 * s, 0.12 * s),
            ((0.0, -0.06 * s, 0.27 * s), (0, 1, 0), 0.15 * s, 0.10 * s),
            (lm["pedicel"], (0, 1, 0.15), 0.055 * s, 0.048 * s),
            ((0.0, 0.16 * s, 0.31 * s), (0, 1, 0.2), 0.18 * s, 0.15 * s),
            ((0.0, 0.32 * s, 0.36 * s), (0, 1, 0), 0.27 * s, 0.22 * s),
            ((0.0, 0.50 * s, 0.34 * s), (0, 1, -0.15), 0.22 * s, 0.18 * s),
            (lm["opistho_end"], (0, 1, -0.25), 0.095 * s, 0.080 * s),
        ]
        rings = [_build_frame_ring(p, t, (0, 0, 1), rx, ry, seg=16, ridge_top=0.08, flat_bot=0.82)
                 for p, t, rx, ry in p_specs]
        _add_loft(bm, rings, cap_start=True, cap_end=True)

        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm, [(sx * 0.035 * s, 0.58 * s, 0.28 * s), (sx * 0.052 * s, 0.72 * s, 0.26 * s)],
                [0.022 * s, 0.008 * s], seg=8,
            )
            _add_taper_tube(
                bm, [(sx * 0.08 * s, -0.32 * s, 0.23 * s),
                     (sx * 0.13 * s, -0.44 * s, 0.25 * s),
                     (sx * 0.11 * s, -0.52 * s, 0.19 * s)],
                [0.024 * s, 0.020 * s, 0.012 * s], seg=8,
            )

    elif builder_name == "creature_spider_legs":
        # Continuous 8-ring arched leg lofts with integrated coxa root & crisp patella knee peak (zero floating spheres!)
        leg_radii = [
            (0.044 * s, 0.044 * s), (0.042 * s, 0.044 * s), (0.044 * s, 0.048 * s),
            (0.042 * s, 0.044 * s), (0.046 * s, 0.048 * s), (0.034 * s, 0.036 * s),
            (0.022 * s, 0.024 * s), (0.006 * s, 0.006 * s),
        ]
        for lkey, lpts in lm["legs"].items():
            p0, p1, p2, p3, p4 = lpts
            p0_in = (p0[0] * 0.62, p0[1], p0[2] + 0.015 * s)
            p2_pre = _vlerp(p1, p2, 0.82)
            p2_post = _vlerp(p2, p3, 0.18)
            full_pts = [p0_in, p0, p1, p2_pre, p2, p2_post, p3, p4]
            _add_taper_tube(bm, full_pts, leg_radii, seg=10)

    elif builder_name == "creature_spider_chelicerae":
        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm,
                [(sx * 0.038 * s, -0.33 * s, 0.24 * s), (sx * 0.044 * s, -0.43 * s, 0.21 * s)],
                [0.034 * s, 0.026 * s], seg=10,
            )

    elif builder_name == "creature_spider_fangs":
        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm,
                [(sx * 0.042 * s, -0.42 * s, 0.20 * s),
                 (sx * 0.032 * s, -0.47 * s, 0.15 * s),
                 (sx * 0.015 * s, -0.46 * s, 0.11 * s)],
                [0.015 * s, 0.009 * s, 0.002 * s], seg=8,
            )

    elif builder_name == "creature_spider_eyes":
        eye_defs = [
            (0.028 * s, -0.365 * s, 0.285 * s, 0.020 * s),
            (-0.028 * s, -0.365 * s, 0.285 * s, 0.020 * s),
            (0.058 * s, -0.355 * s, 0.295 * s, 0.012 * s),
            (-0.058 * s, -0.355 * s, 0.295 * s, 0.012 * s),
            (0.072 * s, -0.338 * s, 0.305 * s, 0.010 * s),
            (-0.072 * s, -0.338 * s, 0.305 * s, 0.010 * s),
            (0.045 * s, -0.342 * s, 0.312 * s, 0.011 * s),
            (-0.045 * s, -0.342 * s, 0.312 * s, 0.011 * s),
        ]
        for ex, ey, ez, er in eye_defs:
            _add_uv_dome(bm, (ex, ey, ez), er, er, er, seg=10, rings=6)


def _build_ogre_or_goblin(bm, species, builder_name, scale=1.0):
    lm = get_ogre_goblin_landmarks(species, scale)
    H = lm["H"]
    is_ogre = (species == "ogre")

    if builder_name.endswith("_body"):
        # Continuous lofted brute / trickster trunk + skull
        if is_ogre:
            t_specs = [
                ((0.0, 0.01 * H, 0.420 * H), (0, 0, 1), 0.182 * H, 0.132 * H),
                (lm["hips"], (0, 0, 1), 0.205 * H, 0.155 * H),
                (lm["spine"], (0, 0, 1), 0.222 * H, 0.190 * H),
                (lm["chest"], (0, 0, 1), 0.265 * H, 0.188 * H),
                (lm["upper_chest"], (0, 0, 1), 0.258 * H, 0.165 * H),
                (lm["neck"], (0, -0.05, 1), 0.118 * H, 0.108 * H),
                (lm["head_base"], (0, -0.05, 1), 0.095 * H, 0.100 * H),
                ((0.0, -0.025 * H, 0.905 * H), (0, 0, 1), 0.096 * H, 0.106 * H),
                ((0.0, -0.020 * H, 0.955 * H), (0, 0, 1), 0.086 * H, 0.096 * H),
                (lm["head_top"], (0, 0, 1), 0.044 * H, 0.048 * H),
            ]
        else:
            t_specs = [
                ((0.0, 0.01 * H, 0.420 * H), (0, 0, 1), 0.122 * H, 0.092 * H),
                (lm["hips"], (0, 0, 1), 0.132 * H, 0.098 * H),
                (lm["spine"], (0, 0, 1), 0.112 * H, 0.088 * H),
                (lm["chest"], (0, 0, 1), 0.150 * H, 0.114 * H),
                (lm["upper_chest"], (0, 0, 1), 0.162 * H, 0.108 * H),
                (lm["neck"], (0, -0.1, 1), 0.068 * H, 0.070 * H),
                (lm["head_base"], (0, -0.08, 1), 0.096 * H, 0.105 * H),
                ((0.0, -0.028 * H, 0.905 * H), (0, 0, 1), 0.110 * H, 0.124 * H),
                ((0.0, -0.024 * H, 0.955 * H), (0, 0, 1), 0.096 * H, 0.110 * H),
                (lm["head_top"], (0, 0, 1), 0.046 * H, 0.052 * H),
            ]
        rings = [_build_frame_ring(p, t, (0, -1, 0), rx, ry, seg=16) for p, t, rx, ry in t_specs]
        _add_loft(bm, rings, cap_start=True, cap_end=True)

        # Heavy brow ridge & hooked nose
        _add_uv_dome(bm, (0.0, (-0.102 if is_ogre else -0.124) * H, 0.942 * H),
                     (0.066 if is_ogre else 0.080) * H, 0.025 * H, 0.018 * H, seg=10, rings=6)
        _add_taper_tube(
            bm,
            [(0.0, (-0.092 if is_ogre else -0.114) * H, 0.935 * H),
             (0.0, (-0.124 if is_ogre else -0.184) * H, (0.905 if is_ogre else 0.892) * H)],
            [(0.022 if is_ogre else 0.018) * H, (0.012 if is_ogre else 0.006) * H], seg=8,
        )

        # Muscular arms (rooted inside upper_chest!), legs (rooted inside pelvis!), 5 fingers & rooted ears
        for side, sx in (("L", 1.0), ("R", -1.0)):
            ear_root = (sx * (0.052 if is_ogre else 0.062) * H, 0.0, (0.885 if is_ogre else 0.870) * H)
            _add_taper_tube(
                bm, [ear_root, _vlerp(ear_root, lm[f"ear_tip.{side}"], 0.52), lm[f"ear_tip.{side}"]],
                [(0.026 if is_ogre else 0.032) * H, (0.017 if is_ogre else 0.020) * H, 0.005 * H], seg=8,
            )
            sh_p = lm[f"shoulder.{side}"]
            el_p = lm[f"elbow.{side}"]
            wr_p = lm[f"wrist.{side}"]
            ha_p = lm[f"hand.{side}"]
            arm_anchor = (sx * (0.145 if is_ogre else 0.088) * H, -0.012 * H, sh_p[2] + (0.012 if is_ogre else 0.010) * H)
            arm_pts = [
                arm_anchor,
                (sh_p[0] * 0.84, sh_p[1], sh_p[2]),
                _vlerp(sh_p, el_p, 0.45),
                el_p,
                _vlerp(el_p, wr_p, 0.42),
                wr_p,
                ha_p,
            ]
            if is_ogre:
                arm_r = [0.096 * H, 0.102 * H, 0.090 * H, 0.072 * H, 0.076 * H, 0.054 * H, 0.060 * H]
                leg_r = [(0.110 * H, 0.115 * H), (0.125 * H, 0.132 * H), (0.116 * H, 0.122 * H),
                         (0.084 * H, 0.090 * H), (0.092 * H, 0.098 * H), (0.064 * H, 0.070 * H),
                         (0.078 * H, 0.092 * H), (0.054 * H, 0.062 * H)]
            else:
                arm_r = [0.052 * H, 0.055 * H, 0.048 * H, 0.038 * H, 0.042 * H, 0.030 * H, 0.038 * H]
                leg_r = [(0.062 * H, 0.066 * H), (0.072 * H, 0.076 * H), (0.066 * H, 0.072 * H),
                         (0.045 * H, 0.050 * H), (0.054 * H, 0.058 * H), (0.034 * H, 0.040 * H),
                         (0.048 * H, 0.058 * H), (0.036 * H, 0.044 * H)]
            _add_taper_tube(bm, arm_pts, arm_r, seg=10)
            for fn in ("thumb", "index", "middle", "ring", "pinky"):
                fpts = lm[f"{fn}_chain.{side}"]
                fr = 0.017 * H if is_ogre else 0.010 * H
                _add_taper_tube(bm, fpts, [fr, fr * 0.85, fr * 0.72, fr * 0.35], seg=6)
            hp_p = lm[f"hip.{side}"]
            kn_p = lm[f"knee.{side}"]
            an_p = lm[f"ankle.{side}"]
            ft_p = lm[f"foot.{side}"]
            to_p = lm[f"toe.{side}"]
            leg_pts = [
                (hp_p[0] * 0.70, hp_p[1], hp_p[2] + 0.025 * H),
                hp_p,
                _vlerp(hp_p, kn_p, 0.45),
                kn_p,
                _vlerp(kn_p, an_p, 0.36),
                an_p,
                ft_p,
                to_p,
            ]
            _add_limb_with_claws(bm, leg_pts, leg_r, seg=10)
        for v in bm.verts:
            if v.co.z < 0.002 * H:
                v.co.z = 0.002 * H

    elif builder_name.endswith("_eyes"):
        for side in ("L", "R"):
            er = (0.016 if is_ogre else 0.020) * H
            _add_uv_dome(bm, lm[f"eye.{side}"], er, er, er * 0.85, seg=10, rings=6)

    elif builder_name.endswith("_fangs_claws"):
        jt = lm["jaw_tip"]
        for sx in (1.0, -1.0):
            _add_taper_tube(
                bm,
                [(sx * 0.032 * H, jt[1] + 0.015 * H, jt[2] + 0.015 * H),
                 (sx * 0.034 * H, jt[1] - 0.008 * H, jt[2] + (0.068 if is_ogre else 0.042) * H)],
                [0.014 * H, 0.003 * H], seg=6,
            )

    elif builder_name == "creature_ogre_gear":
        # Fitted war-belt + buckle + splayed thigh tasset plates (no donut tube) + spiked shoulder pauldron
        b_rings = [
            _build_frame_ring((0.0, -0.004 * H, 0.515 * H), (0, 0, 1), (0, -1, 0), 0.238 * H, 0.190 * H, seg=16),
            _build_frame_ring((0.0, -0.004 * H, 0.455 * H), (0, 0, 1), (0, -1, 0), 0.232 * H, 0.178 * H, seg=16),
            _build_frame_ring((0.0, -0.004 * H, 0.410 * H), (0, 0, 1), (0, -1, 0), 0.228 * H, 0.172 * H, seg=16),
        ]
        _add_loft(bm, b_rings, cap_start=True, cap_end=True)
        # Front & back overlapping armored war-kilt tasset flaps hanging smoothly over thighs
        for fy, ang in ((-0.175 * H, -0.06), (0.175 * H, 0.06)):
            t_rings = [
                _build_frame_ring((0.0, fy, 0.425 * H), (0, ang, -1), (0, -1, 0), 0.135 * H, 0.022 * H, seg=10),
                _build_frame_ring((0.0, fy * 1.06, 0.345 * H), (0, ang, -1), (0, -1, 0), 0.155 * H, 0.020 * H, seg=10),
                _build_frame_ring((0.0, fy * 1.12, 0.265 * H), (0, ang, -1), (0, -1, 0), 0.145 * H, 0.018 * H, seg=10),
            ]
            _add_loft(bm, t_rings, cap_start=True, cap_end=True)
        _add_uv_dome(bm, (0.0, -0.185 * H, 0.460 * H), 0.055 * H, 0.025 * H, 0.048 * H, seg=10, rings=6)
        sh_L = lm["shoulder.L"]
        p_c = (sh_L[0] * 0.90, sh_L[1], sh_L[2] + 0.045 * H)
        _add_uv_dome(bm, p_c, 0.132 * H, 0.136 * H, 0.072 * H, seg=12, rings=8, rot_deg=(0, 16, 0))
        for sp_d in (-0.055 * H, 0.0, 0.055 * H):
            _add_taper_tube(
                bm,
                [(p_c[0] + 0.03 * H, p_c[1] + sp_d, p_c[2] + 0.04 * H),
                 (p_c[0] + 0.13 * H, p_c[1] + sp_d * 1.25, p_c[2] + 0.145 * H)],
                [0.024 * H, 0.004 * H], seg=6,
            )

    elif builder_name == "creature_goblin_gear":
        # Full contoured leather vest with generous +0.026*H clearance outside goblin chest + belt + pouch
        rings = [
            _build_frame_ring((0.0, -0.010 * H, 0.495 * H), (0, 0, 1), (0, -1, 0), 0.152 * H, 0.122 * H, seg=16),
            _build_frame_ring(lm["spine"], (0, 0, 1), (0, -1, 0), 0.145 * H, 0.118 * H, seg=16),
            _build_frame_ring(lm["chest"], (0, 0, 1), (0, -1, 0), 0.182 * H, 0.142 * H, seg=16),
            _build_frame_ring((0.0, -0.012 * H, 0.752 * H), (0, 0, 1), (0, -1, 0), 0.196 * H, 0.146 * H, seg=16),
        ]
        _add_loft(bm, rings, cap_start=True, cap_end=True)
        # Utility hip belt + buckle + side satchel
        belt_r = [
            _build_frame_ring((0.0, -0.005 * H, 0.505 * H), (0, 0, 1), (0, -1, 0), 0.160 * H, 0.128 * H, seg=16),
            _build_frame_ring((0.0, -0.005 * H, 0.460 * H), (0, 0, 1), (0, -1, 0), 0.162 * H, 0.130 * H, seg=16),
        ]
        _add_loft(bm, belt_r, cap_start=True, cap_end=True)
        _add_uv_dome(bm, (0.0, -0.130 * H, 0.482 * H), 0.032 * H, 0.015 * H, 0.026 * H, seg=8, rings=4)
        _add_uv_dome(bm, (0.168 * H, -0.01 * H, 0.480 * H), 0.044 * H, 0.056 * H, 0.054 * H, seg=10, rings=6)


# ---------------------------------------------------------------------------
# Pure-Python Creature Articulation Spec Builders (Matching Landmarks)
# ---------------------------------------------------------------------------

def _bone(name, parent, head, tail, deform=True, connect=False, roll_up=None,
          part_match=None, part_exclude=None, x_sign=None, x_range=None, y_range=None, z_range=None,
          weight_bias=1.0):
    d = {
        "name": name, "parent": parent,
        "head": [float(v) for v in head], "tail": [float(v) for v in tail],
        "deform": deform, "connect": connect,
    }
    if roll_up is not None:
        d["roll_up"] = [float(v) for v in roll_up]
    if part_match:
        d["part_match"] = list(part_match)
    if part_exclude:
        d["part_exclude"] = list(part_exclude)
    if x_sign is not None:
        d["x_sign"] = float(x_sign)
    if x_range is not None:
        d["x_range"] = [float(x_range[0]), float(x_range[1])]
    if y_range is not None:
        d["y_range"] = [float(y_range[0]), float(y_range[1])]
    if z_range is not None:
        d["z_range"] = [float(z_range[0]), float(z_range[1])]
    if weight_bias != 1.0:
        d["weight_bias"] = float(weight_bias)
    return d


def _wolf_articulation(scale=1.0):
    lm = get_wolf_landmarks(scale)
    s = scale
    sp = lm["spine"]
    tl = lm["tail"]
    up = (0.0, 0.0, 1.0)
    fwd = (0.0, -1.0, 0.0)
    bones = [
        _bone("root", None, (0, 0, 0), (0, 0, 0.22 * s), deform=False, roll_up=up),
        _bone("pelvis", "root", sp[0], sp[1], roll_up=up, part_exclude=["jaw"], x_range=(-0.155 * s, 0.155 * s), y_range=(0.24 * s, 0.66 * s), z_range=(0.52 * s, 1.05 * s)),
        _bone("spine_01", "pelvis", sp[1], sp[2], connect=True, roll_up=up, part_exclude=["jaw"], x_range=(-0.165 * s, 0.165 * s), y_range=(-0.10 * s, 0.34 * s), z_range=(0.52 * s, 1.05 * s)),
        _bone("chest", "spine_01", sp[2], sp[3], connect=True, roll_up=up, part_exclude=["jaw"], x_range=(-0.175 * s, 0.175 * s), y_range=(-0.42 * s, 0.02 * s), z_range=(0.54 * s, 1.10 * s)),
        _bone("neck_01", "chest", sp[3], sp[4], connect=True, roll_up=up, part_exclude=["jaw"]),
        _bone("neck_02", "neck_01", sp[4], sp[5], connect=True, roll_up=up, part_exclude=["jaw"]),
        _bone("head", "neck_02", sp[5], _vlerp(sp[5], sp[6], 0.55), connect=True, roll_up=up, part_exclude=["jaw"]),
        _bone("snout", "head", _vlerp(sp[5], sp[6], 0.55), sp[6], connect=True, roll_up=up, part_exclude=["jaw"]),
        _bone("jaw", "head", lm["jaw_pivot"], lm["jaw_tip"], roll_up=up),
        _bone("eye.L", "head", _vadd(lm["eye_L"], (0, 0.015 * s, 0)), _vadd(lm["eye_L"], (0, -0.025 * s, 0)), roll_up=up),
        _bone("eye.R", "head", _vadd(lm["eye_R"], (0, 0.015 * s, 0)), _vadd(lm["eye_R"], (0, -0.025 * s, 0)), roll_up=up),
        _bone("ear.L", "head", lm["ear_L"][0], lm["ear_L"][1], roll_up=fwd),
        _bone("ear.R", "head", lm["ear_R"][0], lm["ear_R"][1], roll_up=fwd),
        _bone("cheek_ruff.L", "head", (0.075 * s, -0.71 * s, 1.03 * s), (0.125 * s, -0.60 * s, 1.00 * s), roll_up=up),
        _bone("cheek_ruff.R", "head", (-0.075 * s, -0.71 * s, 1.03 * s), (-0.125 * s, -0.60 * s, 1.00 * s), roll_up=up),
    ]
    prev_t = "pelvis"
    for k in range(len(tl) - 1):
        bn = f"tail_{k+1:02d}"
        bones.append(_bone(bn, prev_t, tl[k], tl[k + 1], connect=(k > 0), roll_up=up, y_range=(0.56 * s, 2.0 * s)))
        prev_t = bn
    # 4 legs × 6 segments = 24 bones -> 13 + 5 + 24 + 2 = 44 bones!
    for side, sx in (("L", 1.0), ("R", -1.0)):
        leg_xr = (0.06 * s, 0.45 * s) if sx > 0 else (-0.45 * s, -0.06 * s)
        fpts = lm["legs"][f"fore_{side}"]
        fnames = [f"scapula.{side}", f"fore_upper.{side}", f"fore_lower.{side}", f"fore_carpal.{side}", f"fore_paw.{side}", f"fore_toe.{side}"]
        prev = "chest"
        for idx in range(len(fpts) - 1):
            bones.append(_bone(fnames[idx], prev, fpts[idx], fpts[idx + 1], connect=(idx > 0), roll_up=fwd, x_sign=sx, x_range=leg_xr, y_range=(-0.60 * s, 0.05 * s), z_range=(-0.05 * s, 0.85 * s)))
            prev = fnames[idx]
        bones.append(_bone(fnames[-1], prev, fpts[-1], _vadd(fpts[-1], (0, -0.04 * s, 0)), connect=True, roll_up=up, x_sign=sx, x_range=leg_xr, y_range=(-0.60 * s, 0.05 * s), z_range=(-0.05 * s, 0.85 * s)))

        hpts = lm["legs"][f"hind_{side}"]
        hnames = [f"hip.{side}", f"hind_thigh.{side}", f"hind_shin.{side}", f"hind_hock.{side}", f"hind_paw.{side}", f"hind_toe.{side}"]
        prev = "pelvis"
        for idx in range(len(hpts) - 1):
            bones.append(_bone(hnames[idx], prev, hpts[idx], hpts[idx + 1], connect=(idx > 0), roll_up=fwd, x_sign=sx, x_range=leg_xr, y_range=(0.15 * s, 0.90 * s), z_range=(-0.05 * s, 0.85 * s)))
            prev = hnames[idx]
        bones.append(_bone(hnames[-1], prev, hpts[-1], _vadd(hpts[-1], (0, -0.04 * s, 0)), connect=True, roll_up=up, x_sign=sx, x_range=leg_xr, y_range=(0.15 * s, 0.90 * s), z_range=(-0.05 * s, 0.85 * s)))

    morphs = [
        {"name": "jaw_snarl", "meshes": ["wolf_body", "wolf_jaw", "wolf_fangs_claws"], "zones": [
            {"center": lm["jaw_tip"], "radius": 0.22 * s, "rot_axis": [1, 0, 0], "rot_angle": 0.28},
            {"center": sp[6], "radius": 0.14 * s, "delta": [0, 0.012 * s, 0.018 * s]},
        ]},
        {"name": "blink", "meshes": ["wolf_body", "wolf_eyes"], "zones": [
            {"center": lm["eye_L"], "radius": 0.065 * s, "scale": [1.0, 1.0, 0.12]},
            {"center": lm["eye_R"], "radius": 0.065 * s, "scale": [1.0, 1.0, 0.12]},
        ]},
        {"name": "ear_back", "meshes": ["wolf_body"], "zones": [
            {"center": lm["ear_L"][1], "radius": 0.18 * s, "delta": [0.02 * s, 0.06 * s, -0.04 * s]},
            {"center": lm["ear_R"][1], "radius": 0.18 * s, "delta": [-0.02 * s, 0.06 * s, -0.04 * s]},
        ]},
    ]
    trot_kf_a = {
        "pelvis": {"loc": [0, 0, 0.015 * s]},
        "fore_upper.L": {"axis_angles": [[-1, 0, 0, 0.42]]}, "fore_lower.L": {"axis_angles": [[1, 0, 0, 0.24]]},
        "fore_carpal.L": {"axis_angles": [[1, 0, 0, 0.28]]}, "fore_paw.L": {"axis_angles": [[-1, 0, 0, -0.10]]},
        "hind_thigh.R": {"axis_angles": [[-1, 0, 0, 0.36]]}, "hind_shin.R": {"axis_angles": [[1, 0, 0, 0.32]]},
        "hind_hock.R": {"axis_angles": [[-1, 0, 0, 0.24]]}, "hind_paw.R": {"axis_angles": [[1, 0, 0, 0.16]]},
        "fore_upper.R": {"axis_angles": [[-1, 0, 0, -0.35]]}, "fore_lower.R": {"axis_angles": [[1, 0, 0, -0.14]]},
        "fore_carpal.R": {"axis_angles": [[-1, 0, 0, 0.35]]}, "fore_paw.R": {"axis_angles": [[1, 0, 0, -0.14]]},
        "hind_thigh.L": {"axis_angles": [[-1, 0, 0, -0.35]]}, "hind_shin.L": {"axis_angles": [[1, 0, 0, -0.12]]},
        "hind_hock.L": {"axis_angles": [[-1, 0, 0, 0.28]]}, "hind_paw.L": {"axis_angles": [[1, 0, 0, -0.10]]},
        "tail_01": {"axis_angles": [[-1, 0, 0, 0.14]]},
    }
    trot_kf_b = {
        "pelvis": {"loc": [0, 0, 0.015 * s]},
        "fore_upper.R": {"axis_angles": [[-1, 0, 0, 0.42]]}, "fore_lower.R": {"axis_angles": [[1, 0, 0, 0.24]]},
        "fore_carpal.R": {"axis_angles": [[1, 0, 0, 0.28]]}, "fore_paw.R": {"axis_angles": [[-1, 0, 0, -0.10]]},
        "hind_thigh.L": {"axis_angles": [[-1, 0, 0, 0.36]]}, "hind_shin.L": {"axis_angles": [[1, 0, 0, 0.32]]},
        "hind_hock.L": {"axis_angles": [[-1, 0, 0, 0.24]]}, "hind_paw.L": {"axis_angles": [[1, 0, 0, 0.16]]},
        "fore_upper.L": {"axis_angles": [[-1, 0, 0, -0.35]]}, "fore_lower.L": {"axis_angles": [[1, 0, 0, -0.14]]},
        "fore_carpal.L": {"axis_angles": [[-1, 0, 0, 0.35]]}, "fore_paw.L": {"axis_angles": [[1, 0, 0, -0.14]]},
        "hind_thigh.R": {"axis_angles": [[-1, 0, 0, -0.35]]}, "hind_shin.R": {"axis_angles": [[1, 0, 0, -0.12]]},
        "hind_hock.R": {"axis_angles": [[-1, 0, 0, 0.28]]}, "hind_paw.R": {"axis_angles": [[1, 0, 0, -0.10]]},
        "tail_01": {"axis_angles": [[-1, 0, 0, 0.22]]},
    }
    clips = {
        "idle": {"frames": 49, "keyframes": {
            1: {"chest": {"axis_angles": [[-1, 0, 0, 0.0]]}, "tail_01": {"axis_angles": [[0, 0, 1, 0.10]]}, "tail_02": {"axis_angles": [[0, 0, 1, 0.12]]}},
            25: {"chest": {"axis_angles": [[-1, 0, 0, 0.035]]}, "neck_02": {"axis_angles": [[-1, 0, 0, -0.04]]}, "tail_01": {"axis_angles": [[0, 0, 1, -0.10]]}, "tail_02": {"axis_angles": [[0, 0, 1, -0.14]]}},
            49: {"chest": {"axis_angles": [[-1, 0, 0, 0.0]]}, "tail_01": {"axis_angles": [[0, 0, 1, 0.10]]}, "tail_02": {"axis_angles": [[0, 0, 1, 0.12]]}},
        }, "shape_keys": {"blink": {1: 0.0, 30: 0.0, 34: 1.0, 38: 0.0, 49: 0.0}}},
        "trot": {"frames": 25, "keyframes": {
            1: trot_kf_a,
            13: trot_kf_b,
            25: dict(trot_kf_a),
        }},
        "attack_pose": {"frames": 31, "keyframes": {
            1: {"pelvis": {"loc": [0, 0, 0]}},
            20: {"pelvis": {"loc": [0, 0, -0.04 * s], "axis_angles": [[1, 0, 0, 0.14]]}, "spine_01": {"axis_angles": [[-1, 0, 0, 0.12]]}, "chest": {"axis_angles": [[-1, 0, 0, 0.14]]},
                 "neck_01": {"axis_angles": [[1, 0, 0, 0.18]]}, "head": {"axis_angles": [[-1, 0, 0, 0.16], [0, 0, 1, -0.18]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.38]]},
                 "ear.L": {"axis_angles": [[1, 0, 0, 0.26]]}, "ear.R": {"axis_angles": [[1, 0, 0, 0.26]]},
                 "fore_upper.L": {"axis_angles": [[-1, 0, 0, 0.48], [0, 1, 0, 0.12]]}, "fore_lower.L": {"axis_angles": [[-1, 0, 0, -0.35]]},
                 "fore_upper.R": {"axis_angles": [[-1, 0, 0, -0.22]]}, "hind_thigh.L": {"axis_angles": [[-1, 0, 0, -0.20]]}, "hind_thigh.R": {"axis_angles": [[-1, 0, 0, 0.18]]},
                 "tail_01": {"axis_angles": [[-1, 0, 0, 0.32]]}, "tail_02": {"axis_angles": [[-1, 0, 0, 0.24]]}},
            31: {"pelvis": {"loc": [0, 0, -0.04 * s], "axis_angles": [[1, 0, 0, 0.14]]}, "spine_01": {"axis_angles": [[-1, 0, 0, 0.12]]}, "chest": {"axis_angles": [[-1, 0, 0, 0.14]]},
                 "neck_01": {"axis_angles": [[1, 0, 0, 0.18]]}, "head": {"axis_angles": [[-1, 0, 0, 0.16], [0, 0, 1, -0.18]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.38]]},
                 "fore_upper.L": {"axis_angles": [[-1, 0, 0, 0.48], [0, 1, 0, 0.12]]}, "tail_01": {"axis_angles": [[-1, 0, 0, 0.32]]}},
        }, "shape_keys": {"jaw_snarl": {1: 0.0, 20: 0.90, 31: 0.90}, "ear_back": {1: 0.0, 20: 0.70, 31: 0.70}}},
    }
    return {"bones": bones, "morphs": morphs, "clips": clips, "rigid_map": {"wolf_jaw": "jaw"}}


def _dragon_articulation(scale=1.0):
    lm = get_dragon_landmarks(scale)
    s = scale
    sp = lm["spine"]
    tl = lm["tail"]
    up = (0.0, 0.0, 1.0)
    fwd = (0.0, -1.0, 0.0)
    bones = [
        _bone("root", None, (0, 0, 0), (0, 0, 0.35 * s), deform=False, roll_up=up),
        _bone("pelvis", "root", sp[0], sp[1], roll_up=up, part_exclude=["wing", "jaw"], x_range=(-0.26 * s, 0.26 * s), y_range=(0.20 * s, 0.68 * s), z_range=(0.56 * s, 1.35 * s)),
        _bone("spine_01", "pelvis", sp[1], sp[2], connect=True, roll_up=up, part_exclude=["wing", "jaw"], x_range=(-0.34 * s, 0.34 * s), y_range=(-0.20 * s, 0.30 * s), z_range=(0.62 * s, 1.55 * s)),
        _bone("chest", "spine_01", sp[2], sp[3], connect=True, roll_up=up, part_exclude=["wing", "jaw"], x_range=(-0.35 * s, 0.35 * s), y_range=(-0.54 * s, -0.08 * s), z_range=(0.72 * s, 1.65 * s)),
        _bone("neck_01", "chest", sp[3], sp[4], connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("neck_02", "neck_01", sp[4], sp[5], connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("neck_03", "neck_02", sp[5], sp[6], connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("neck_04", "neck_03", sp[6], sp[7], connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("head", "neck_04", sp[7], _vlerp(sp[7], sp[8], 0.55), connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("snout", "head", _vlerp(sp[7], sp[8], 0.55), sp[8], connect=True, roll_up=up, part_exclude=["wing", "jaw"]),
        _bone("jaw", "head", lm["jaw_pivot"], lm["jaw_tip"], roll_up=up),
        _bone("eye.L", "head", _vadd(lm["eye_L"], (0, 0.02 * s, 0)), _vadd(lm["eye_L"], (0, -0.04 * s, 0)), roll_up=up),
        _bone("eye.R", "head", _vadd(lm["eye_R"], (0, 0.02 * s, 0)), _vadd(lm["eye_R"], (0, -0.04 * s, 0)), roll_up=up),
        _bone("horn.L", "head", lm["horn_L"][0], lm["horn_L"][1], roll_up=up, part_exclude=["wing"]),
        _bone("horn.R", "head", lm["horn_R"][0], lm["horn_R"][1], roll_up=up, part_exclude=["wing"]),
    ]
    prev_t = "pelvis"
    for k in range(len(tl) - 1):
        bn = f"tail_{k+1:02d}"
        bones.append(_bone(bn, prev_t, tl[k], tl[k + 1], connect=(k > 0), roll_up=up, part_exclude=["wing"], y_range=(0.58 * s, 4.0 * s)))
        prev_t = bn
    # 4 legs × 5 bones = 20 bones
    for side, sx in (("L", 1.0), ("R", -1.0)):
        leg_xr = (0.12 * s, 0.65 * s) if sx > 0 else (-0.65 * s, -0.12 * s)
        fpts = lm["legs"][f"fore_{side}"]
        prev = "chest"
        for idx in range(len(fpts) - 1):
            bn = f"fore_{idx+1:02d}.{side}"
            bones.append(_bone(bn, prev, fpts[idx], fpts[idx + 1], connect=(idx > 0), roll_up=fwd, x_sign=sx, part_exclude=["wing"], x_range=leg_xr, y_range=(-0.9 * s, 0.1 * s), z_range=(-0.05 * s, 1.15 * s)))
            prev = bn
        bones.append(_bone(f"fore_toe.{side}", prev, fpts[-1], _vadd(fpts[-1], (0, -0.06 * s, 0)), connect=True, roll_up=up, x_sign=sx, part_exclude=["wing"], x_range=leg_xr, y_range=(-0.9 * s, 0.1 * s), z_range=(-0.05 * s, 1.15 * s)))

        hpts = lm["legs"][f"hind_{side}"]
        prev = "pelvis"
        for idx in range(len(hpts) - 1):
            bn = f"hind_{idx+1:02d}.{side}"
            bones.append(_bone(bn, prev, hpts[idx], hpts[idx + 1], connect=(idx > 0), roll_up=fwd, x_sign=sx, part_exclude=["wing"], x_range=leg_xr, y_range=(0.15 * s, 1.0 * s), z_range=(-0.05 * s, 1.15 * s)))
            prev = bn
        bones.append(_bone(f"hind_toe.{side}", prev, hpts[-1], _vadd(hpts[-1], (0, -0.06 * s, 0)), connect=True, roll_up=up, x_sign=sx, part_exclude=["wing"], x_range=leg_xr, y_range=(0.15 * s, 1.0 * s), z_range=(-0.05 * s, 1.15 * s)))

    # 2 wings × 11 bones = 22 bones -> 15 + 7 + 20 + 22 = 64 bones!
    for side in ("L", "R"):
        w = lm["wings"][side]
        pm = [f"wing_{side}"]
        bones.extend([
            _bone(f"wing_clav.{side}", "chest", sp[2], w["sh"], roll_up=up, part_match=pm),
            _bone(f"wing_upper.{side}", f"wing_clav.{side}", w["sh"], w["el"], connect=True, roll_up=up, part_match=pm),
            _bone(f"wing_forearm.{side}", f"wing_upper.{side}", w["el"], w["wr"], connect=True, roll_up=up, part_match=pm),
            _bone(f"wing_wrist.{side}", f"wing_forearm.{side}", w["wr"], _vlerp(w["wr"], w["f1a"], 0.35), connect=True, roll_up=up, part_match=pm),
            _bone(f"wing_thumb.{side}", f"wing_wrist.{side}", w["wr"], w["th"], roll_up=up, part_match=pm),
            _bone(f"wing_f1_01.{side}", f"wing_wrist.{side}", w["wr"], w["f1a"], roll_up=up, part_match=pm),
            _bone(f"wing_f1_02.{side}", f"wing_f1_01.{side}", w["f1a"], w["f1b"], connect=True, roll_up=up, part_match=pm),
            _bone(f"wing_f2_01.{side}", f"wing_wrist.{side}", w["wr"], w["f2a"], roll_up=up, part_match=pm),
            _bone(f"wing_f2_02.{side}", f"wing_f2_01.{side}", w["f2a"], w["f2b"], connect=True, roll_up=up, part_match=pm),
            _bone(f"wing_f3_01.{side}", f"wing_wrist.{side}", w["wr"], w["f3a"], roll_up=up, part_match=pm),
            _bone(f"wing_f3_02.{side}", f"wing_f3_01.{side}", w["f3a"], w["f3b"], connect=True, roll_up=up, part_match=pm),
        ])

    morphs = [
        {"name": "roar_wide", "meshes": ["dragon_body", "dragon_jaw", "dragon_horns_claws"], "zones": [
            {"center": lm["jaw_tip"], "radius": 0.32 * s, "rot_axis": [1, 0, 0], "rot_angle": 0.36},
            {"center": sp[8], "radius": 0.22 * s, "delta": [0, 0.02 * s, 0.03 * s]},
        ]},
        {"name": "blink", "meshes": ["dragon_body", "dragon_eyes"], "zones": [
            {"center": lm["eye_L"], "radius": 0.09 * s, "scale": [1.0, 1.0, 0.15]},
            {"center": lm["eye_R"], "radius": 0.09 * s, "scale": [1.0, 1.0, 0.15]},
        ]},
        {"name": "nostril_flare", "meshes": ["dragon_body"], "zones": [
            {"center": sp[8], "radius": 0.14 * s, "scale": [1.22, 1.0, 1.15]},
        ]},
    ]
    clips = {
        "idle": {"frames": 49, "keyframes": {
            1: {"chest": {"axis_angles": [[-1, 0, 0, 0.0]]}, "wing_upper.L": {"axis_angles": [[0, -1, 0, 0.05]]}, "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.05]]}, "tail_01": {"axis_angles": [[0, 0, 1, 0.08]]}},
            25: {"chest": {"axis_angles": [[-1, 0, 0, 0.04]]}, "neck_03": {"axis_angles": [[1, 0, 0, 0.05]]}, "wing_upper.L": {"axis_angles": [[0, -1, 0, -0.06]]}, "wing_upper.R": {"axis_angles": [[0, 1, 0, -0.06]]}, "tail_01": {"axis_angles": [[0, 0, 1, -0.08]]}},
            49: {"chest": {"axis_angles": [[-1, 0, 0, 0.0]]}, "wing_upper.L": {"axis_angles": [[0, -1, 0, 0.05]]}, "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.05]]}, "tail_01": {"axis_angles": [[0, 0, 1, 0.08]]}},
        }},
        "wing_beat": {"frames": 29, "keyframes": {
            1: {"wing_upper.L": {"axis_angles": [[0, -1, 0, 0.42]]}, "wing_forearm.L": {"axis_angles": [[0, -1, 0, 0.25]]},
                "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.42]]}, "wing_forearm.R": {"axis_angles": [[0, 1, 0, 0.25]]}, "pelvis": {"loc": [0, 0, 0.08 * s]}},
            15: {"wing_upper.L": {"axis_angles": [[0, -1, 0, -0.38]]}, "wing_forearm.L": {"axis_angles": [[0, -1, 0, -0.22]]},
                 "wing_upper.R": {"axis_angles": [[0, 1, 0, -0.38]]}, "wing_forearm.R": {"axis_angles": [[0, 1, 0, -0.22]]}, "pelvis": {"loc": [0, 0, -0.04 * s]}},
            29: {"wing_upper.L": {"axis_angles": [[0, -1, 0, 0.42]]}, "wing_forearm.L": {"axis_angles": [[0, -1, 0, 0.25]]},
                 "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.42]]}, "wing_forearm.R": {"axis_angles": [[0, 1, 0, 0.25]]}, "pelvis": {"loc": [0, 0, 0.08 * s]}},
        }},
        "roar_pose": {"frames": 31, "keyframes": {
            1: {"pelvis": {"loc": [0, 0, 0]}},
            20: {"chest": {"axis_angles": [[-1, 0, 0, 0.20]]}, "neck_01": {"axis_angles": [[-1, 0, 0, 0.14]]}, "neck_02": {"axis_angles": [[-1, 0, 0, 0.12]]},
                 "head": {"axis_angles": [[-1, 0, 0, 0.22], [0, 0, 1, -0.18]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.48]]},
                 "wing_upper.L": {"axis_angles": [[0, -1, 0, 0.46], [0, 0, 1, -0.20]]}, "wing_forearm.L": {"axis_angles": [[0, -1, 0, 0.18]]},
                 "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.46], [0, 0, 1, 0.20]]}, "wing_forearm.R": {"axis_angles": [[0, 1, 0, 0.18]]},
                 "tail_02": {"axis_angles": [[0, 0, 1, 0.24]]}, "tail_04": {"axis_angles": [[0, 0, 1, -0.28]]}},
            31: {"chest": {"axis_angles": [[-1, 0, 0, 0.20]]}, "neck_01": {"axis_angles": [[-1, 0, 0, 0.14]]}, "neck_02": {"axis_angles": [[-1, 0, 0, 0.12]]},
                 "head": {"axis_angles": [[-1, 0, 0, 0.22], [0, 0, 1, -0.18]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.48]]},
                 "wing_upper.L": {"axis_angles": [[0, -1, 0, 0.46], [0, 0, 1, -0.20]]}, "wing_upper.R": {"axis_angles": [[0, 1, 0, 0.46], [0, 0, 1, 0.20]]}},
        }, "shape_keys": {"roar_wide": {1: 0.0, 20: 0.85, 31: 0.85}, "nostril_flare": {1: 0.0, 20: 1.0, 31: 1.0}}},
    }
    return {"bones": bones, "morphs": morphs, "clips": clips, "rigid_map": {"dragon_jaw": "jaw"}}


def _serpent_articulation(scale=1.0):
    lm = get_serpent_landmarks(scale)
    s = scale
    sp = lm["spine"]
    up = (0.0, 0.0, 1.0)
    bones = [_bone("root", None, (0, 0, 0), (0, 0, 0.20 * s), deform=False, roll_up=up)]
    prev = "root"
    for k in range(len(sp) - 1):
        bn = f"spine_{k+1:02d}"
        bones.append(_bone(bn, prev, sp[k], sp[k + 1], connect=(k > 0), roll_up=up, part_exclude=["jaw"]))
        prev = bn
    hb = lm["head_base"]
    ht = lm["head_tip"]
    bones.extend([
        _bone("head", prev, hb, ht, connect=True, roll_up=up, part_exclude=["jaw"]),
        _bone("jaw", "head", lm["jaw_pivot"], lm["jaw_tip"], roll_up=up),
        _bone("hood.L", "spine_18", _vadd(sp[17], (0.03 * s, 0, 0)), _vadd(sp[17], (0.14 * s, 0, 0)), roll_up=up),
        _bone("hood.R", "spine_18", _vadd(sp[17], (-0.03 * s, 0, 0)), _vadd(sp[17], (-0.14 * s, 0, 0)), roll_up=up),
        _bone("eye.L", "head", _vadd(lm["eye_L"], (0, 0.015 * s, 0)), _vadd(lm["eye_L"], (0, -0.02 * s, 0)), roll_up=up),
        _bone("eye.R", "head", _vadd(lm["eye_R"], (0, 0.015 * s, 0)), _vadd(lm["eye_R"], (0, -0.02 * s, 0)), roll_up=up),
        _bone("tongue_01", "jaw", lm["tongue_base"], lm["tongue_tip"], roll_up=up),
    ])
    # 1 + 20 + 7 = 28 bones!
    morphs = [
        {"name": "strike_gape", "meshes": ["serpent_body", "serpent_jaw", "serpent_fangs_tongue"], "zones": [
            {"center": lm["jaw_tip"], "radius": 0.16 * s, "rot_axis": [1, 0, 0], "rot_angle": 0.45},
        ]},
        {"name": "hood_flare", "meshes": ["serpent_body"], "zones": [
            {"center": sp[17], "radius": 0.25 * s, "scale": [1.35, 1.0, 0.92]},
        ]},
        {"name": "blink", "meshes": ["serpent_body", "serpent_eyes"], "zones": [
            {"center": lm["eye_L"], "radius": 0.05 * s, "scale": [1.0, 1.0, 0.2]},
            {"center": lm["eye_R"], "radius": 0.05 * s, "scale": [1.0, 1.0, 0.2]},
        ]},
    ]
    clips = {
        "idle_coil": {"frames": 49, "keyframes": {
            1: {"spine_16": {"axis_angles": [[0, 0, 1, 0.08]]}, "head": {"axis_angles": [[0, 0, 1, -0.08]]}},
            25: {"spine_16": {"axis_angles": [[0, 0, 1, -0.08]]}, "head": {"axis_angles": [[0, 0, 1, 0.08]]}},
            49: {"spine_16": {"axis_angles": [[0, 0, 1, 0.08]]}, "head": {"axis_angles": [[0, 0, 1, -0.08]]}},
        }},
        "slither": {"frames": 25, "keyframes": {
            1: {"spine_04": {"axis_angles": [[0, 0, 1, 0.30]]}, "spine_08": {"axis_angles": [[0, 0, 1, -0.32]]}, "spine_12": {"axis_angles": [[0, 0, 1, 0.28]]}},
            13: {"spine_04": {"axis_angles": [[0, 0, 1, -0.30]]}, "spine_08": {"axis_angles": [[0, 0, 1, 0.32]]}, "spine_12": {"axis_angles": [[0, 0, 1, -0.28]]}},
            25: {"spine_04": {"axis_angles": [[0, 0, 1, 0.30]]}, "spine_08": {"axis_angles": [[0, 0, 1, -0.32]]}, "spine_12": {"axis_angles": [[0, 0, 1, 0.28]]}},
        }},
        "strike_pose": {"frames": 31, "keyframes": {
            1: {"spine_15": {"axis_angles": [[1, 0, 0, 0.0]]}},
            20: {"spine_14": {"axis_angles": [[-1, 0, 0, 0.16]]}, "spine_17": {"axis_angles": [[1, 0, 0, 0.20]]},
                 "head": {"axis_angles": [[1, 0, 0, 0.10]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.52]]},
                 "hood.L": {"axis_angles": [[0, 0, 1, -0.18]]}, "hood.R": {"axis_angles": [[0, 0, 1, 0.18]]}},
            31: {"spine_14": {"axis_angles": [[-1, 0, 0, 0.16]]}, "spine_17": {"axis_angles": [[1, 0, 0, 0.20]]},
                 "head": {"axis_angles": [[1, 0, 0, 0.10]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.52]]}},
        }, "shape_keys": {"strike_gape": {1: 0.0, 20: 0.90, 31: 0.90}, "hood_flare": {1: 0.0, 20: 1.0, 31: 1.0}}},
    }
    return {"bones": bones, "morphs": morphs, "clips": clips, "rigid_map": {"serpent_jaw": "jaw"}}


def _spider_articulation(scale=1.0):
    lm = get_spider_landmarks(scale)
    s = scale
    up = (0.0, 0.0, 1.0)
    bones = [
        _bone("root", None, (0, 0, 0), (0, 0, 0.20 * s), deform=False, roll_up=up),
        _bone("prosoma", "root", lm["prosoma"], lm["prosoma_front"], roll_up=up, part_exclude=["leg", "chelicera", "fang"]),
        _bone("opisthosoma_01", "prosoma", lm["pedicel"], lm["opistho_mid"], roll_up=up, part_exclude=["leg"]),
        _bone("opisthosoma_02", "opisthosoma_01", lm["opistho_mid"], lm["opistho_end"], connect=True, roll_up=up, part_exclude=["leg"]),
        _bone("spinneret.L", "opisthosoma_02", (0.035 * s, 0.61 * s, 0.28 * s), (0.052 * s, 0.72 * s, 0.26 * s), roll_up=up, part_exclude=["leg"]),
        _bone("spinneret.R", "opisthosoma_02", (-0.035 * s, 0.61 * s, 0.28 * s), (-0.052 * s, 0.72 * s, 0.26 * s), roll_up=up, part_exclude=["leg"]),
        _bone("chelicera.L", "prosoma", (0.038 * s, -0.35 * s, 0.24 * s), (0.044 * s, -0.43 * s, 0.21 * s), roll_up=up, part_exclude=["leg"]),
        _bone("chelicera.R", "prosoma", (-0.038 * s, -0.35 * s, 0.24 * s), (-0.044 * s, -0.43 * s, 0.21 * s), roll_up=up, part_exclude=["leg"]),
        _bone("fang.L", "chelicera.L", (0.042 * s, -0.43 * s, 0.20 * s), (0.015 * s, -0.46 * s, 0.11 * s), roll_up=up, part_exclude=["leg"]),
        _bone("fang.R", "chelicera.R", (-0.042 * s, -0.43 * s, 0.20 * s), (-0.015 * s, -0.46 * s, 0.11 * s), roll_up=up, part_exclude=["leg"]),
        _bone("pedipalp.L", "prosoma", (0.08 * s, -0.34 * s, 0.23 * s), (0.11 * s, -0.52 * s, 0.19 * s), roll_up=up, part_exclude=["leg"]),
        _bone("pedipalp.R", "prosoma", (-0.08 * s, -0.34 * s, 0.23 * s), (-0.11 * s, -0.52 * s, 0.19 * s), roll_up=up, part_exclude=["leg"]),
    ]
    # 8 legs × 4 bones = 32 bones -> 12 + 32 = 44 bones!
    seg_names = ("coxa", "femur", "tibia", "tarsus")
    for idx in range(1, 5):
        for side, sx in (("L", 1.0), ("R", -1.0)):
            pts = lm["legs"][f"leg_{side}{idx}"]
            prev = "prosoma"
            for j in range(4):
                bn = f"leg_{side}{idx}_{seg_names[j]}"
                bones.append(_bone(bn, prev, pts[j], pts[j + 1], connect=(j > 0), roll_up=up, x_sign=sx, part_match=["leg"]))
                prev = bn

    morphs = [
        {"name": "fang_spread", "meshes": ["spider_chelicerae", "spider_fangs"], "zones": [
            {"center": (0.04 * s, -0.44 * s, 0.18 * s), "radius": 0.14 * s, "delta": [0.024 * s, -0.015 * s, 0.025 * s]},
            {"center": (-0.04 * s, -0.44 * s, 0.18 * s), "radius": 0.14 * s, "delta": [-0.024 * s, -0.015 * s, 0.025 * s]},
        ]},
        {"name": "abdomen_pulse", "meshes": ["spider_body"], "zones": [
            {"center": lm["opistho_mid"], "radius": 0.35 * s, "scale": [1.14, 1.08, 1.12]},
        ]},
        {"name": "eye_glint", "meshes": ["spider_eyes"], "zones": [
            {"center": (0.0, -0.37 * s, 0.29 * s), "radius": 0.12 * s, "scale": [1.15, 1.15, 1.15]},
        ]},
    ]
    # Tripod gait alternating L1/R2/L3/R4 vs R1/L2/R3/L4!
    def _tripod(a_up, b_up):
        kf = {"opisthosoma_01": {"axis_angles": [[-1, 0, 0, 0.06 if a_up > 0 else -0.04]]}}
        for idx, side, sx in ((1, "L", 1), (2, "R", -1), (3, "L", 1), (4, "R", -1)):
            kf[f"leg_{side}{idx}_femur"] = {"axis_angles": [[0, -sx, 0, a_up * 0.22], [0, 0, -sx, a_up * 0.16]]}
        for idx, side, sx in ((1, "R", -1), (2, "L", 1), (3, "R", -1), (4, "L", 1)):
            kf[f"leg_{side}{idx}_femur"] = {"axis_angles": [[0, -sx, 0, b_up * 0.22], [0, 0, -sx, b_up * 0.16]]}
        return kf

    clips = {
        "idle": {"frames": 49, "keyframes": {
            1: {"opisthosoma_01": {"axis_angles": [[-1, 0, 0, 0.0]]}, "pedipalp.L": {"axis_angles": [[1, 0, 0, 0.08]]}, "pedipalp.R": {"axis_angles": [[1, 0, 0, 0.08]]}},
            25: {"opisthosoma_01": {"axis_angles": [[-1, 0, 0, 0.08]]}, "pedipalp.L": {"axis_angles": [[1, 0, 0, -0.08]]}, "pedipalp.R": {"axis_angles": [[1, 0, 0, -0.08]]}},
            49: {"opisthosoma_01": {"axis_angles": [[-1, 0, 0, 0.0]]}, "pedipalp.L": {"axis_angles": [[1, 0, 0, 0.08]]}, "pedipalp.R": {"axis_angles": [[1, 0, 0, 0.08]]}},
        }, "shape_keys": {"abdomen_pulse": {1: 0.0, 25: 0.75, 49: 0.0}}},
        "skitter": {"frames": 25, "keyframes": {1: _tripod(1.0, -0.5), 13: _tripod(-0.5, 1.0), 25: _tripod(1.0, -0.5)}},
        "threat_pose": {"frames": 31, "keyframes": {
            1: {"prosoma": {"axis_angles": [[1, 0, 0, 0.0]]}},
            20: {"prosoma": {"axis_angles": [[-1, 0, 0, 0.24]]}, "opisthosoma_01": {"axis_angles": [[-1, 0, 0, 0.14]]},
                 "leg_L1_femur": {"axis_angles": [[0, -1, 0, 0.58], [0, 0, -1, 0.25]]},
                 "leg_R1_femur": {"axis_angles": [[0, 1, 0, 0.58], [0, 0, 1, 0.25]]},
                 "leg_L2_femur": {"axis_angles": [[0, -1, 0, 0.34]]},
                 "leg_R2_femur": {"axis_angles": [[0, 1, 0, 0.34]]},
                 "chelicera.L": {"axis_angles": [[1, 0, 0, 0.28], [0, 0, 1, 0.20]]},
                 "chelicera.R": {"axis_angles": [[1, 0, 0, 0.28], [0, 0, 1, -0.20]]}},
            31: {"prosoma": {"axis_angles": [[-1, 0, 0, 0.24]]}, "leg_L1_femur": {"axis_angles": [[0, -1, 0, 0.58], [0, 0, -1, 0.25]]},
                 "leg_R1_femur": {"axis_angles": [[0, 1, 0, 0.58], [0, 0, 1, 0.25]]}},
        }, "shape_keys": {"fang_spread": {1: 0.0, 20: 1.0, 31: 1.0}}},
    }
    return {"bones": bones, "morphs": morphs, "clips": clips, "rigid_map": {"spider_chelicerae": "prosoma"}}


def _ogre_goblin_articulation(species="ogre", scale=1.0):
    lm = get_ogre_goblin_landmarks(species, scale)
    H = lm["H"]
    is_ogre = (species == "ogre")
    up = (0.0, 0.0, 1.0)
    fwd = (0.0, -1.0, 0.0)
    tor_lim = 0.265 * H if is_ogre else 0.175 * H

    bones = [
        _bone("root", None, (0, 0, 0), (0, 0, 0.16 * H), deform=False, roll_up=fwd),
        _bone("hips", "root", lm["hips"], lm["spine"], roll_up=fwd, x_range=(-tor_lim, tor_lim), z_range=(0.40 * H, 0.58 * H)),
        _bone("spine", "hips", lm["spine"], lm["chest"], connect=True, roll_up=fwd, x_range=(-tor_lim, tor_lim)),
        _bone("chest", "spine", lm["chest"], lm["upper_chest"], connect=True, roll_up=fwd, x_range=(-tor_lim, tor_lim)),
        _bone("upper_chest", "chest", lm["upper_chest"], lm["neck"], connect=True, roll_up=fwd, x_range=(-tor_lim, tor_lim)),
        _bone("neck", "upper_chest", lm["neck"], lm["head_base"], connect=True, roll_up=fwd, x_range=(-tor_lim, tor_lim)),
        _bone("head", "neck", lm["head_base"], lm["head_top"], connect=True, roll_up=fwd, x_range=(-tor_lim, tor_lim)),
        _bone("jaw", "head", lm["jaw_pivot"], lm["jaw_tip"], roll_up=up, x_range=(-tor_lim, tor_lim)),
    ]
    for side, sx in (("L", 1.0), ("R", -1.0)):
        arm_xr = (0.19 * H, 1.5 * H) if sx > 0 else (-1.5 * H, -0.19 * H)
        bones.extend([
            _bone(f"pec.{side}", "chest", (sx * 0.05 * H, -0.02 * H, 0.68 * H), (sx * 0.14 * H, -0.10 * H, 0.68 * H), roll_up=fwd, x_sign=sx, x_range=(-tor_lim, tor_lim)),
            _bone(f"eye.{side}", "head", _vadd(lm[f"eye.{side}"], (0, 0.02 * H, 0)), _vadd(lm[f"eye.{side}"], (0, -0.02 * H, 0)), roll_up=up, x_sign=sx),
            _bone(f"brow.{side}", "head", lm[f"brow.{side}"], _vadd(lm[f"brow.{side}"], (sx * 0.02 * H, 0, 0)), roll_up=fwd, x_sign=sx),
            _bone(f"ear.{side}", "head", lm[f"ear.{side}"], lm[f"ear_tip.{side}"], roll_up=fwd, x_sign=sx),
            _bone(f"ear_tip.{side}", f"ear.{side}", lm[f"ear_tip.{side}"], _vadd(lm[f"ear_tip.{side}"], (sx * 0.03 * H, 0.01 * H, 0.01 * H)), connect=True, roll_up=fwd, x_sign=sx),

            _bone(f"clavicle.{side}", "upper_chest", lm[f"clavicle.{side}"], lm[f"shoulder.{side}"], roll_up=up, x_sign=sx),
            _bone(f"upper_arm.{side}", f"clavicle.{side}", lm[f"shoulder.{side}"], lm[f"elbow.{side}"], connect=True, roll_up=up, x_sign=sx, x_range=arm_xr),
            _bone(f"upper_arm_twist.{side}", f"upper_arm.{side}", _vlerp(lm[f"shoulder.{side}"], lm[f"elbow.{side}"], 0.5), lm[f"elbow.{side}"], roll_up=up, x_sign=sx, x_range=arm_xr),
            _bone(f"forearm.{side}", f"upper_arm.{side}", lm[f"elbow.{side}"], lm[f"wrist.{side}"], connect=True, roll_up=up, x_sign=sx, x_range=arm_xr),
            _bone(f"forearm_twist.{side}", f"forearm.{side}", _vlerp(lm[f"elbow.{side}"], lm[f"wrist.{side}"], 0.5), lm[f"wrist.{side}"], roll_up=up, x_sign=sx, x_range=arm_xr),
            _bone(f"hand.{side}", f"forearm.{side}", lm[f"wrist.{side}"], lm[f"hand.{side}"], connect=True, roll_up=up, x_sign=sx, x_range=arm_xr),

            _bone(f"thigh.{side}", "hips", lm[f"hip.{side}"], lm[f"knee.{side}"], roll_up=fwd, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"thigh_twist.{side}", f"thigh.{side}", _vlerp(lm[f"hip.{side}"], lm[f"knee.{side}"], 0.5), lm[f"knee.{side}"], roll_up=fwd, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"shin.{side}", f"thigh.{side}", lm[f"knee.{side}"], lm[f"ankle.{side}"], connect=True, roll_up=fwd, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"shin_twist.{side}", f"shin.{side}", _vlerp(lm[f"knee.{side}"], lm[f"ankle.{side}"], 0.5), lm[f"ankle.{side}"], roll_up=fwd, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"foot.{side}", f"shin.{side}", lm[f"ankle.{side}"], lm[f"foot.{side}"], connect=True, roll_up=up, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"toe.{side}", f"foot.{side}", lm[f"foot.{side}"], lm[f"toe.{side}"], connect=True, roll_up=up, x_sign=sx, z_range=(-0.1 * H, 0.47 * H)),
            _bone(f"heel.{side}", f"foot.{side}", _vadd(lm[f"ankle.{side}"], (0, 0.03 * H, -0.04 * H)), lm[f"ankle.{side}"], roll_up=fwd, x_sign=sx),
        ])
        for fn in ("thumb", "index", "middle", "ring", "pinky"):
            pts = lm[f"{fn}_chain.{side}"]
            bones.extend([
                _bone(f"{fn}_01.{side}", f"hand.{side}", pts[0], pts[1], roll_up=up, x_sign=sx, x_range=arm_xr),
                _bone(f"{fn}_02.{side}", f"{fn}_01.{side}", pts[1], pts[2], connect=True, roll_up=up, x_sign=sx, x_range=arm_xr),
                _bone(f"{fn}_03.{side}", f"{fn}_02.{side}", pts[2], pts[3], connect=True, roll_up=up, x_sign=sx, x_range=arm_xr),
            ])
    bones.extend([
        _bone("weapon_socket.R", "hand.R", lm["hand.R"], _vadd(lm["hand.R"], (0, -0.08 * H, 0)), deform=False, roll_up=up),
        _bone("shield_socket.L", "forearm.L", lm["elbow.L"], lm["wrist.L"], deform=False, roll_up=up),
    ])
    # 8 + 2*(18 + 15) + 2 = 76 bones!
    head_c = (0.0, -0.06 * H, 0.90 * H)
    morphs = [
        {"name": "roar_snarl", "meshes": [f"{species}_body", f"{species}_fangs_claws"], "zones": [
            {"center": lm["jaw_tip"], "radius": 0.12 * H, "rot_axis": [1, 0, 0], "rot_angle": 0.32},
        ]},
        {"name": "blink", "meshes": [f"{species}_body", f"{species}_eyes"], "zones": [
            {"center": lm["eye.L"], "radius": 0.032 * H, "scale": [1.0, 1.0, 0.14]},
            {"center": lm["eye.R"], "radius": 0.032 * H, "scale": [1.0, 1.0, 0.14]},
        ]},
        {"name": "brow_angry", "meshes": [f"{species}_body"], "zones": [
            {"center": lm["brow.L"], "radius": 0.04 * H, "delta": [-0.01 * H, 0, -0.018 * H]},
            {"center": lm["brow.R"], "radius": 0.04 * H, "delta": [0.01 * H, 0, -0.018 * H]},
        ]},
        {"name": "smirk", "meshes": [f"{species}_body"], "zones": [
            {"center": (0.04 * H, head_c[1] - 0.04 * H, 0.865 * H), "radius": 0.045 * H, "delta": [0.008 * H, 0, 0.015 * H]},
        ]},
    ]
    arm_drop = 0.25 if is_ogre else 0.18
    clips = {
        "idle": {"frames": 49, "keyframes": {
            1: {"upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop]]}, "upper_arm.R": {"axis_angles": [[0, -1, 0, arm_drop]]},
                "forearm.L": {"axis_angles": [[-1, 0, 0, 0.22]]}, "forearm.R": {"axis_angles": [[-1, 0, 0, 0.22]]}},
            25: {"chest": {"axis_angles": [[-1, 0, 0, 0.04]]}, "upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop + 0.04]]}, "upper_arm.R": {"axis_angles": [[0, -1, 0, arm_drop + 0.04]]}},
            49: {"upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop]]}, "upper_arm.R": {"axis_angles": [[0, -1, 0, arm_drop]]}},
        }, "shape_keys": {"blink": {1: 0.0, 30: 0.0, 34: 1.0, 38: 0.0, 49: 0.0}}},
        "walk": {"frames": 33, "keyframes": {
            1: {"hips": {"axis_angles": [[0, 0, 1, 0.12]]}, "thigh.L": {"axis_angles": [[-1, 0, 0, 0.42]]}, "shin.L": {"axis_angles": [[1, 0, 0, 0.16]]},
                "thigh.R": {"axis_angles": [[-1, 0, 0, -0.34]]}, "shin.R": {"axis_angles": [[1, 0, 0, 0.28]]},
                "upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop], [-1, 0, 0, -0.28]]}, "upper_arm.R": {"axis_angles": [[0, -1, 0, arm_drop], [-1, 0, 0, 0.28]]}},
            17: {"hips": {"axis_angles": [[0, 0, 1, -0.12]]}, "thigh.R": {"axis_angles": [[-1, 0, 0, 0.42]]}, "shin.R": {"axis_angles": [[1, 0, 0, 0.16]]},
                 "thigh.L": {"axis_angles": [[-1, 0, 0, -0.34]]}, "shin.L": {"axis_angles": [[1, 0, 0, 0.28]]},
                 "upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop], [-1, 0, 0, 0.28]]}, "upper_arm.R": {"axis_angles": [[0, -1, 0, arm_drop], [-1, 0, 0, -0.28]]}},
            33: {"hips": {"axis_angles": [[0, 0, 1, 0.12]]}, "thigh.L": {"axis_angles": [[-1, 0, 0, 0.42]]}, "thigh.R": {"axis_angles": [[-1, 0, 0, -0.34]]}},
        }},
        "attack_pose": {"frames": 31, "keyframes": {
            1: {"hips": {"axis_angles": [[0, 0, 1, 0.0]]}},
            20: {"hips": {"axis_angles": [[0, 0, 1, -0.22], [1, 0, 0, 0.08]]}, "chest": {"axis_angles": [[0, 0, 1, -0.16], [1, 0, 0, 0.10]]},
                 "head": {"axis_angles": [[0, 0, 1, 0.30], [-1, 0, 0, 0.06]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.30]]},
                 "thigh.L": {"axis_angles": [[-1, 0, 0, 0.32]]}, "shin.L": {"axis_angles": [[1, 0, 0, 0.38]]},
                 "thigh.R": {"axis_angles": [[-1, 0, 0, -0.24]]}, "shin.R": {"axis_angles": [[1, 0, 0, 0.20]]},
                 "upper_arm.R": {"axis_angles": [[0, -1, 0, -0.25], [-1, 0, 0, 0.55]]}, "forearm.R": {"axis_angles": [[-1, 0, 0, 0.65]]},
                 "upper_arm.L": {"axis_angles": [[0, 1, 0, arm_drop], [-1, 0, 0, 0.32]]}, "forearm.L": {"axis_angles": [[-1, 0, 0, 0.48]]}},
            31: {"hips": {"axis_angles": [[0, 0, 1, -0.22], [1, 0, 0, 0.08]]}, "chest": {"axis_angles": [[0, 0, 1, -0.16], [1, 0, 0, 0.10]]},
                 "head": {"axis_angles": [[0, 0, 1, 0.30], [-1, 0, 0, 0.06]]}, "jaw": {"axis_angles": [[1, 0, 0, 0.30]]},
                 "upper_arm.R": {"axis_angles": [[0, -1, 0, -0.25], [-1, 0, 0, 0.55]]}, "forearm.R": {"axis_angles": [[-1, 0, 0, 0.65]]}},
        }, "shape_keys": {"roar_snarl": {1: 0.0, 20: 0.85, 31: 0.85}, "brow_angry": {1: 0.0, 20: 1.0, 31: 1.0}}},
    }
    return {"bones": bones, "morphs": morphs, "clips": clips, "rigid_map": {}}


def get_creature_articulation(species, scale=1.0):
    """Return pure-Python articulation dict for the requested creature preset."""
    if species == "quadruped":
        return _wolf_articulation(scale)
    if species == "dragon":
        return _dragon_articulation(scale)
    if species == "serpent":
        return _serpent_articulation(scale)
    if species == "spider":
        return _spider_articulation(scale)
    if species in ("ogre", "goblin"):
        return _ogre_goblin_articulation(species, scale)
    raise ValueError(f"Unknown creature species for articulation: {species!r}")


# ---------------------------------------------------------------------------
# Dispatcher Entrypoint Called by blender_plan_build.py
# ---------------------------------------------------------------------------

def build_procedural_part(bm, part):
    """Populate ``bm`` cleanly according to ``part['builder']``."""
    bname = str(part.get("builder", ""))
    scale = float(part.get("builder_scale", 1.0))

    if bname.startswith("creature_wolf_"):
        _build_wolf(bm, bname, scale=scale)
    elif bname.startswith("creature_dragon_"):
        _build_dragon(bm, bname, scale=scale)
    elif bname.startswith("creature_serpent_"):
        _build_serpent(bm, bname, scale=scale)
    elif bname.startswith("creature_spider_"):
        _build_spider(bm, bname, scale=scale)
    elif bname.startswith("creature_ogre_"):
        _build_ogre_or_goblin(bm, "ogre", bname, scale=scale)
    elif bname.startswith("creature_goblin_"):
        _build_ogre_or_goblin(bm, "goblin", bname, scale=scale)
    else:
        raise ValueError(f"Unknown creature procedural builder: {bname!r}")
