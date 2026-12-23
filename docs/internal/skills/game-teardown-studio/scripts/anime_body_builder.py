"""All-quad Catmull-Clark Subdivision human body builder for stylized characters (anime_male & anime_female).
Produces ONE continuous, watertight, bitwise X-symmetric all-quad control cage per human figure
(torso -> trapezius/neck -> craniofacial anime head/ears, pelvis crotch saddle -> 14-around legs/feet,
and 3x3 shoulder sockets -> 12-around arms -> 24-around metacarpal palms -> 5 separated 6-around fingers).
Also provides clean analytical reference helpers (head_frame, torso_surface_point, arm_chain, leg_chain)
for outer garment drape hulls and BVHTree skin-separation checks.
Z up, front faces -Y, character's left side is +X (Blender .L).
"""
import math
import bmesh
from mathutils import Vector


def _clamp(v, lo, hi):
    return lo if v < lo else hi if v > hi else v


def _smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 0.0
    t = _clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _catmull(p0, p1, p2, p3, t):
    t2 = t * t
    t3 = t2 * t
    return 0.5 * (
        (2.0 * p1)
        + (-p0 + p2) * t
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
    )


def _eval_spline(z, keys):
    if z <= keys[0][0]:
        return keys[0][1]
    if z >= keys[-1][0]:
        return keys[-1][1]
    for i in range(len(keys) - 1):
        z1, v1 = keys[i]
        z2, v2 = keys[i + 1]
        if z1 <= z <= z2:
            t = (z - z1) / max(z2 - z1, 1e-8)
            v0 = keys[max(0, i - 1)][1]
            v3 = keys[min(len(keys) - 1, i + 2)][1]
            return _catmull(v0, v1, v2, v3, t)
    return keys[-1][1]


def _super_cos_sin(th, p=2.0):
    c = math.cos(th)
    s = math.sin(th)
    if abs(p - 2.0) < 1e-4:
        return c, s
    e = 2.0 / p
    return math.copysign(abs(c) ** e, c), math.copysign(abs(s) ** e, s)


def _ang_dist(a, b):
    d = (a - b + math.pi) % (2.0 * math.pi) - math.pi
    return abs(d)


def _add_face(bm, verts, flip=False):
    seq = tuple(verts[::-1]) if flip else tuple(verts)
    return bm.faces.new(seq)


def _cap_even_loop_quads(bm, loop, flip=False):
    """Close an even-length vertex loop (len = 2*(m+2)) with pure quads and zero pole triangles."""
    n = len(loop)
    assert n >= 4 and n % 2 == 0, f"Even loop required, got {n}"
    m = n // 2 - 1
    for i in range(m):
        _add_face(bm, (loop[i], loop[i + 1], loop[n - 2 - i], loop[n - 1 - i]), flip=flip)


def _loft_rings(bm, rings, flip=False, skip_quads=None):
    """Connect closed equal-length rings with pure quads, optionally skipping (row, col) cells."""
    n_rings = len(rings)
    seg = len(rings[0])
    for i in range(n_rings - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(seg):
            if skip_quads and (i, k) in skip_quads:
                continue
            k2 = (k + 1) % seg
            _add_face(bm, (r0[k], r0[k2], r1[k2], r1[k]), flip=flip)


def head_y_offset(h):
    """Cervical forward offset of skull center matching upper neck column."""
    return -0.008 * h


def head_frame(T, fem, h, heads):
    """Shared skull frame (h_sc, chin_z, head_h, cz) synced to build_anime_body craniofacial cage."""
    head_h = h / heads
    h_sc = head_h / 0.228
    chin_z = max(T["neck_z"] * h + 0.025 * h, h - head_h)
    cz = chin_z + head_h * 0.50
    return h_sc, chin_z, head_h, cz


# ---------- 1. CONTINUOUS 3-AXIS TORSO + MALE PECTORALS / FEMALE BUST & CONTINUOUS GLUTES ----------
_FEM_KEYS = {
    "rx": [
        (0.470, 0.095), (0.495, 0.096), (0.525, 0.091), (0.568, 0.068),
        (0.616, 0.052), (0.665, 0.061), (0.715, 0.070), (0.760, 0.074),
        (0.795, 0.072), (0.816, 0.048), (0.834, 0.0245), (0.858, 0.0220),
    ],
    "ryf": [
        (0.470, 0.052), (0.495, 0.057), (0.525, 0.057), (0.568, 0.048),
        (0.616, 0.042), (0.665, 0.047), (0.715, 0.052), (0.760, 0.051),
        (0.795, 0.045), (0.816, 0.036), (0.834, 0.0235), (0.858, 0.0215),
    ],
    "ryb": [
        (0.470, 0.056), (0.495, 0.059), (0.525, 0.058), (0.568, 0.047),
        (0.616, 0.040), (0.665, 0.045), (0.715, 0.050), (0.760, 0.051),
        (0.795, 0.046), (0.816, 0.037), (0.834, 0.0245), (0.858, 0.0225),
    ],
    "yoff": [
        (0.470, 0.005), (0.505, 0.004), (0.616, -0.012), (0.725, -0.002),
        (0.795, 0.005), (0.834, 0.000), (0.858, -0.006),
    ],
}

_MALE_KEYS = {
    "rx": [
        (0.470, 0.085), (0.498, 0.085), (0.532, 0.082), (0.576, 0.074),
        (0.616, 0.071), (0.666, 0.082), (0.718, 0.093), (0.762, 0.099),
        (0.798, 0.097), (0.820, 0.064), (0.838, 0.0325), (0.860, 0.0295),
    ],
    "ryf": [
        (0.472, 0.050), (0.498, 0.054), (0.532, 0.055), (0.576, 0.050),
        (0.616, 0.050), (0.666, 0.056), (0.718, 0.061), (0.762, 0.065),
        (0.798, 0.058), (0.820, 0.045), (0.838, 0.0320), (0.860, 0.0295),
    ],
    "ryb": [
        (0.472, 0.054), (0.498, 0.056), (0.532, 0.055), (0.576, 0.049),
        (0.616, 0.048), (0.666, 0.055), (0.718, 0.062), (0.762, 0.065),
        (0.798, 0.059), (0.820, 0.046), (0.838, 0.0330), (0.860, 0.0305),
    ],
    "yoff": [
        (0.472, 0.004), (0.505, 0.002), (0.616, -0.006), (0.745, 0.002),
        (0.798, 0.005), (0.838, 0.000), (0.860, -0.006),
    ],
}


def torso_surface_point(zn, th, fem, h, b, cm, extra_offset=0.0, bridge=False, cup_bust=False):
    """Evaluate smooth C2 3D torso/neck point (also used as skin hull reference for layered garments).
    - Male: flat pentagonal p=3.6 superellipse pectoral plane with zero round domes.
    - Female: C2 splayed teardrop bust + continuous glutes flowing smoothly into thighs without rear shelf.
    - bridge=True tensions chest across sternum/under-bust; cup_bust=True lets fitted corsets cup 3D breasts cleanly.
    """
    keys = _FEM_KEYS if fem else _MALE_KEYS
    rx = _eval_spline(zn, keys["rx"]) * h * (cm if zn > 0.67 else b) + extra_offset
    ryf = _eval_spline(zn, keys["ryf"]) * h * b + extra_offset
    ryb = _eval_spline(zn, keys["ryb"]) * h * b + extra_offset
    y0 = _eval_spline(zn, keys["yoff"]) * h

    p_exp = 2.0 if fem else (2.0 + 0.20 * _smoothstep(0.65, 0.76, zn) * (1.0 - _smoothstep(0.80, 0.84, zn)))
    cx, sy = _super_cos_sin(th, p_exp)
    ry = ryf if sy < 0.0 else ryb
    vx = cx * rx
    vy = y0 + sy * ry
    vz = zn * h

    d_front = _ang_dist(th, -math.pi * 0.5)
    d_back = _ang_dist(th, math.pi * 0.5)

    # Gentle spinal furrow (suppressed on garments)
    spine_z = _smoothstep(0.51, 0.57, zn) * (1.0 - _smoothstep(0.79, 0.83, zn))
    spine_mul = 0.12 if bridge else 1.0
    vy -= (0.0036 if fem else 0.0046) * h * spine_mul * spine_z * math.exp(-((d_back / 0.26) ** 2))

    # Continuous glutes flowing naturally into posterior upper thigh
    back_w = _smoothstep(-0.15, 0.28, sy)
    if back_w > 0.0 and zn < 0.595:
        z_g = (0.498 if fem else 0.496) * h
        cleft = 1.0 - (0.18 if bridge else 0.52) * math.exp(-((vx / (0.016 * h)) ** 2))
        g_mag = (0.030 if fem else 0.011) * h * b
        for s in (1.0, -1.0):
            xg_c = s * (0.044 if fem else 0.042) * h * b
            sdx = s * (vx - xg_c)
            dpz = vz - z_g
            wx = ((0.046 + 0.014 * _smoothstep(-0.020 * h * b, 0.020 * h * b, sdx)) * h * b) + extra_offset * 0.16
            wz = ((0.068 + 0.010 * _smoothstep(-0.022 * h, 0.022 * h, dpz)) * h) + extra_offset * 0.16
            r2 = (sdx / wx) ** 2 + (dpz / wz) ** 2
            if r2 < 1.0:
                dome = (1.0 - r2) ** 1.15
                gf = dome * back_w * cleft
                vx += s * 0.12 * g_mag * gf
                vy += 0.98 * g_mag * gf

    # Chest modeling (Female C2 teardrop bust OR Male flat pentagonal pectoral slab)
    front_w = _smoothstep(0.20, -0.22, sy)
    if front_w > 0.0 and 0.63 <= zn <= 0.825:
        if fem:
            z_c = 0.728 * h
            if bridge and cup_bust:
                sternum = 1.0 - 0.72 * math.exp(-((vx / (0.016 * h)) ** 2))
                b_mag = 0.054 * h * b
            elif bridge:
                sternum = 1.0 - 0.22 * math.exp(-((vx / (0.014 * h)) ** 2))
                b_mag = 0.046 * h * b
            else:
                sternum = 1.0 - 0.86 * math.exp(-((vx / (0.015 * h)) ** 2))
                b_mag = 0.056 * h * b
            splay = math.radians(17.0)
            for s in (1.0, -1.0):
                xc_base = s * 0.047 * h * b
                dpz = vz - z_c
                xc_eff = xc_base + s * 0.011 * h * b * _smoothstep(0.0, 0.062 * h, dpz)
                sdx = s * (vx - xc_eff)
                wx = ((0.043 + 0.013 * _smoothstep(-0.020 * h * b, 0.020 * h * b, sdx)) * h * b) + extra_offset * 0.14
                wz = ((0.040 + 0.028 * _smoothstep(-0.024 * h, 0.028 * h, dpz)) * h) + extra_offset * 0.14
                r2 = (sdx / wx) ** 2 + (dpz / wz) ** 2
                if r2 < 1.0:
                    cup = (1.0 - r2) ** 1.18
                    bf = cup * sternum * front_w
                    vx += s * math.sin(splay) * b_mag * bf
                    vy -= math.cos(splay) * b_mag * bf
                    vz -= 0.08 * b_mag * bf
            if bridge and not cup_bust and 0.640 <= zn <= 0.735:
                ease_ub = _smoothstep(0.640, 0.700, zn) * (1.0 - _smoothstep(0.700, 0.735, zn))
                vy -= 0.012 * h * b * ease_ub * math.exp(-((vx / (0.088 * h * b)) ** 2)) * front_w
        else:
            z_c = 0.754 * h
            sternum = 1.0 - (0.06 if bridge else 0.72) * math.exp(-((vx / (0.007 * h)) ** 2))
            p_mag = (0.0030 if bridge else 0.0145) * h * cm
            for s in (1.0, -1.0):
                xc = s * 0.052 * h * cm
                sdx = s * (vx - xc)
                dpz = vz - z_c
                wx = (0.057 if sdx >= 0.0 else 0.046) * h * cm
                wz = (0.062 if dpz >= 0.0 else 0.032) * h
                rp = (abs(sdx / wx) ** 3.6 + abs(dpz / wz) ** 3.6) ** (1.0 / 3.6)
                if rp < 1.0:
                    slab = _smoothstep(1.0, 0.32, rp)
                    ax_lift = max(0.0, sdx - 0.018 * h * cm) * 0.82
                    shelf_cut = _smoothstep(-0.034 * h + ax_lift, -0.014 * h + ax_lift, dpz)
                    pf = slab * shelf_cut * sternum * front_w
                    vx += s * math.sin(math.radians(5.0)) * p_mag * pf
                    vy -= math.cos(math.radians(5.0)) * p_mag * pf
            if bridge and 0.67 <= zn <= 0.815:
                br_z = _smoothstep(0.67, 0.72, zn) * (1.0 - _smoothstep(0.79, 0.815, zn))
                vy -= 0.010 * h * cm * br_z * math.exp(-((vx / (0.074 * h * cm)) ** 2)) * front_w

    # Gentle clavicle line & suprasternal notch relief (suppressed on garments)
    cl_z = math.exp(-(((zn - (0.806 if fem else 0.812)) / 0.011) ** 2))
    cl_a = math.exp(-(((d_front - 0.40) / 0.34) ** 2))
    vy -= (0.0018 if fem else 0.0024) * h * cl_z * cl_a * (0.2 if bridge else 1.0)
    notch_z = math.exp(-(((zn - (0.816 if fem else 0.820)) / 0.009) ** 2))
    notch_a = math.exp(-((d_front / 0.16) ** 2))
    vy += (0.0018 if fem else 0.0020) * h * notch_z * notch_a * (0.15 if bridge else 1.0)
    # Subtle dorsal scapula ridge hint when unbridged
    if not bridge and sy > 0.25 and 0.70 <= zn <= 0.80:
        sc_z = math.exp(-(((zn - 0.755) / 0.035) ** 2))
        sc_a = math.exp(-(((d_back - 0.56) / 0.24) ** 2))
        vy += 0.0022 * h * sc_z * sc_a
    return Vector((vx, vy, vz))


def _craniofacial_specs(fem):
    return [
        # (u_z,  scale_x, scale_y_f, scale_y_b, y_shift, jaw_front_drop)
        (0.00,  0.27 if fem else 0.30, 0.27 if fem else 0.30, 0.28 if fem else 0.31, -0.003, 0.000),  # slender neck upper ring
        (0.035, 0.36 if fem else 0.40, 0.38 if fem else 0.42, 0.32 if fem else 0.35, -0.007, 0.005),  # soft throat-jaw blend
        (0.085, 0.48 if fem else 0.52, 0.56 if fem else 0.60, 0.40 if fem else 0.44, -0.013, 0.014),  # pointed anime V-chin base
        (0.15,  0.61 if fem else 0.65, 0.73 if fem else 0.76, 0.53 if fem else 0.57, -0.013, 0.009),  # heart-shaped jaw angle
        (0.24,  0.74 if fem else 0.76, 0.85 if fem else 0.86, 0.69 if fem else 0.72, -0.009, 0.000),  # lower cheek plane
        (0.35,  0.88,                  0.91,                  0.85,                  -0.005, 0.000),  # upper cheek / zygoma
        (0.47,  0.96,                  0.93,                  0.94,                  -0.002, 0.000),  # orbital plane
        (0.60,  0.99,                  0.95,                  0.99,                   0.000, 0.000),  # brow / temple fullness
        (0.73,  0.97,                  0.93,                  0.98,                   0.002, 0.000),  # upper forehead
        (0.84,  0.88,                  0.84,                  0.90,                   0.004, 0.000),  # frontal bossing
        (0.92,  0.70,                  0.68,                  0.73,                   0.005, 0.000),  # parietal slope
        (0.968, 0.46,                  0.45,                  0.48,                   0.005, 0.000),  # crown ring
        (0.992, 0.22,                  0.22,                  0.23,                   0.005, 0.000),  # inner crown ring
    ]


def craniofacial_surface_point(u_z, th, fem, h, T, heads, build_b=1.0, extra_offset=0.0):
    """Evaluate smooth continuous craniofacial surface at normalized height u_z in [0, 1] and angle th."""
    h_sc, chin_z, head_h, _cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    rx_sc = (0.088 if fem else 0.092) * h_sc
    ry_sc = (0.092 if fem else 0.097) * h_sc
    neck_r = T["neck_r"] * h * build_b

    t_specs = _craniofacial_specs(fem)
    u = _clamp(u_z, 0.0, 1.0)
    idx0, idx1, ft = len(t_specs) - 1, len(t_specs) - 1, 0.0
    for idx in range(len(t_specs) - 1):
        u0 = t_specs[idx][0]
        u1 = t_specs[idx + 1][0]
        if u <= u1 or idx == len(t_specs) - 2:
            idx0, idx1 = idx, idx + 1
            ft = _clamp((u - u0) / max(u1 - u0, 1e-6), 0.0, 1.0)
            break

    s0, s1 = t_specs[idx0], t_specs[idx1]
    sx_r = s0[1] + (s1[1] - s0[1]) * ft
    syf_r = s0[2] + (s1[2] - s0[2]) * ft
    syb_r = s0[3] + (s1[3] - s0[3]) * ft
    ysh = s0[4] + (s1[4] - s0[4]) * ft
    j_drop = s0[5] + (s1[5] - s0[5]) * ft

    cx, sy = math.cos(th), math.sin(th)
    d_front = _ang_dist(th, -math.pi * 0.5)

    rx0 = neck_r if idx0 == 0 else (rx_sc * s0[1])
    rx1 = neck_r if idx1 == 0 else (rx_sc * s1[1])
    rx = (rx0 + (rx1 - rx0) * ft) + extra_offset

    ry0 = (neck_r * 1.02) if idx0 == 0 else (ry_sc * (s0[2] if sy < 0.0 else s0[3]))
    ry1 = (neck_r * 1.02) if idx1 == 0 else (ry_sc * (s1[2] if sy < 0.0 else s1[3]))
    ry = (ry0 + (ry1 - ry0) * ft) + extra_offset

    if u > 0.992:
        cap_t = _clamp((u - 0.992) / 0.008, 0.0, 1.0)
        rx *= (1.0 - cap_t)
        ry *= (1.0 - cap_t)

    x = cx * rx
    y = yc + ysh * h_sc + sy * ry
    z = chin_z + u * head_h + (extra_offset * _smoothstep(0.88, 1.0, u) if extra_offset > 0.0 else 0.0)

    if sy > 0.0 and u <= 0.25:
        occ_lift = _smoothstep(0.0, 0.65, sy) * _smoothstep(0.0, 0.035, u) * (1.0 - _smoothstep(0.08, 0.26, u))
        z += 0.022 * h_sc * occ_lift
    if sy < -0.15 and j_drop > 0.0:
        f_w = math.exp(-((d_front / 0.52) ** 2))
        y -= j_drop * h_sc * f_w
        z -= 0.0045 * h_sc * f_w * (-sy)

    if sy < 0.0 and 0.08 <= u <= 0.75:
        cheek_front = math.exp(-(((d_front - 0.52) / 0.38) ** 2))
        y -= (0.0052 if fem else 0.0032) * h_sc * cheek_front * _smoothstep(0.15, 0.42, u) * (1.0 - _smoothstep(0.55, 0.78, u))
        orb_z = math.exp(-(((u - 0.455) / 0.13) ** 2))
        orb_x = math.exp(-(((d_front - 0.41) / 0.24) ** 2))
        y += 0.0034 * h_sc * orb_z * orb_x
        if d_front < 0.28:
            nose_u = _smoothstep(0.255, 0.30, u) * (1.0 - _smoothstep(0.35, 0.57, u))
            nose_c = math.exp(-((d_front / 0.125) ** 2))
            nose_tip = 1.0 + 0.38 * math.exp(-(((u - 0.305) / 0.045) ** 2))
            y -= (0.0096 if fem else 0.0114) * h_sc * nose_u * nose_c * nose_tip
        lip_u = math.exp(-(((u - 0.195) / 0.060) ** 2)) * math.exp(-((d_front / 0.21) ** 2))
        y -= 0.0028 * h_sc * lip_u
        ment_u = math.exp(-(((u - 0.140) / 0.032) ** 2)) * math.exp(-((d_front / 0.16) ** 2))
        y += 0.0014 * h_sc * ment_u

    return Vector((x, y, z))


def build_cranium_bvh(fem, h, T, heads, build_b=1.0):
    """Build a watertight BVHTree of the craniofacial contour for >= +5mm hair clearance guarding."""
    from mathutils.bvhtree import BVHTree
    bm_tmp = bmesh.new()
    rings = []
    for i_h in range(13):
        row = []
        for k in range(24):
            row.append(bm_tmp.verts.new(_craniofacial_ring_pt(i_h, k, fem, h, T, heads, build_b=build_b)))
        rings.append(row)
    _loft_rings(bm_tmp, rings, flip=False)
    _cap_even_loop_quads(bm_tmp, rings[-1], flip=False)
    _cap_even_loop_quads(bm_tmp, rings[0], flip=True)
    bmesh.ops.recalc_face_normals(bm_tmp, faces=bm_tmp.faces)
    bm_tmp.verts.ensure_lookup_table()
    bm_tmp.faces.ensure_lookup_table()
    verts = [v.co.copy() for v in bm_tmp.verts]
    polys = [[v.index for v in f.verts] for f in bm_tmp.faces]
    bm_tmp.free()
    return BVHTree.FromPolygons(verts, polys)


def guard_hair_bmesh_clearance(bm, body_bvh_or_obj, min_offset=0.005):
    """Push any hair cap/strand vertex closer than min_offset (>= +5mm) outward along cranium/body BVH normal."""
    min_gap = max(0.005, float(min_offset))
    if hasattr(body_bvh_or_obj, "find_nearest"):
        bvh = body_bvh_or_obj
    else:
        from mathutils.bvhtree import BVHTree
        verts = [v.co.copy() for v in body_bvh_or_obj.data.vertices]
        polys = [list(p.vertices) for p in body_bvh_or_obj.data.polygons]
        bvh = BVHTree.FromPolygons(verts, polys)

    pushed = 0
    for _pass in range(4):
        pass_pushed = 0
        for v in bm.verts:
            loc, nrm, _idx, dist = bvh.find_nearest(v.co)
            if loc is None or nrm is None or dist is None:
                continue
            delta = v.co - loc
            signed_d = dist if delta.dot(nrm) >= 0.0 else -dist
            if signed_d < min_gap:
                v.co = loc + nrm.normalized() * (min_gap + 0.0005)
                pass_pushed += 1
        pushed += pass_pushed
        if pass_pushed == 0:
            break
    return pushed


def purge_debug_icospheres(col=None):
    """Remove leftover debug Icosphere helper objects/meshes from the Blender scene so Studio GLBs stay clean."""
    try:
        import bpy
    except ImportError:
        return 0
    custom_shapes = set()
    for o in bpy.data.objects:
        if o.type == "ARMATURE" and o.pose:
            for pb in o.pose.bones:
                if pb.custom_shape is not None:
                    custom_shapes.add(pb.custom_shape)
    removed = 0
    for o in list(bpy.data.objects):
        if o in custom_shapes:
            continue
        if o.name == "Icosphere" or o.name.startswith("Icosphere."):
            if col is not None and o.name in col.objects:
                col.objects.unlink(o)
            bpy.data.objects.remove(o, do_unlink=True)
            removed += 1
    for m in list(bpy.data.meshes):
        if m.users == 0 and (m.name == "Icosphere" or m.name.startswith("Icosphere.")):
            bpy.data.meshes.remove(m, do_unlink=True)
    return removed


def _craniofacial_ring_pt(i_head, k, fem, h, T, heads, build_b=1.0):
    """Evaluate 13 craniofacial rings (i_head=0..12) sharing exact 24-around column indexing (k=0..23).
    Produces a smooth, wave-free stylized anime V-taper jawline, pointed chin, upturned nose, cheeks, brow, and cranium.
    """
    h_sc, chin_z, head_h, cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    rx_sc = (0.088 if fem else 0.092) * h_sc
    ry_sc = (0.092 if fem else 0.097) * h_sc
    neck_r = T["neck_r"] * h * build_b

    t_specs = _craniofacial_specs(fem)
    u_z, sx_r, syf_r, syb_r, ysh, j_drop = t_specs[i_head]

    th = -math.pi * 0.5 + 2.0 * math.pi * (k + 0.5) / 24.0
    cx, sy = math.cos(th), math.sin(th)
    d_front = _ang_dist(th, -math.pi * 0.5)

    rx = neck_r if i_head == 0 else (rx_sc * sx_r)
    if i_head == 0:
        ry = neck_r * 1.02
    else:
        ry = ry_sc * (syf_r if sy < 0.0 else syb_r)

    x = cx * rx
    y = yc + ysh * h_sc + sy * ry
    z = chin_z + u_z * head_h

    # Lift occipital neck/jaw base at the back while preserving crisp front chin angle
    if sy > 0.0 and i_head in (1, 2, 3, 4):
        occ_lift = _smoothstep(0.0, 0.65, sy) * (1.0 - (i_head - 1) * 0.24)
        z += 0.022 * h_sc * occ_lift
    if sy < -0.15 and j_drop > 0.0:
        f_w = math.exp(-((d_front / 0.52) ** 2))
        y -= j_drop * h_sc * f_w
        z -= 0.0045 * h_sc * f_w * (-sy)

    # Smooth facial planes, orbital recess, upturned 3D anime nose bridge/tip, philtrum & lip cushion
    if sy < 0.0 and 2 <= i_head <= 8:
        cheek_front = math.exp(-(((d_front - 0.52) / 0.38) ** 2))
        y -= (0.0052 if fem else 0.0032) * h_sc * cheek_front * _smoothstep(0.15, 0.42, u_z) * (1.0 - _smoothstep(0.55, 0.78, u_z))

        orb_z = math.exp(-(((u_z - 0.455) / 0.13) ** 2))
        orb_x = math.exp(-(((d_front - 0.41) / 0.24) ** 2))
        y += 0.0034 * h_sc * orb_z * orb_x

        if d_front < 0.28:
            nose_u = _smoothstep(0.255, 0.30, u_z) * (1.0 - _smoothstep(0.35, 0.57, u_z))
            nose_c = math.exp(-((d_front / 0.125) ** 2))
            nose_tip = 1.0 + 0.38 * math.exp(-(((u_z - 0.305) / 0.045) ** 2))
            y -= (0.0096 if fem else 0.0114) * h_sc * nose_u * nose_c * nose_tip

        lip_u = math.exp(-(((u_z - 0.195) / 0.060) ** 2)) * math.exp(-((d_front / 0.21) ** 2))
        y -= 0.0028 * h_sc * lip_u
        ment_u = math.exp(-(((u_z - 0.140) / 0.032) ** 2)) * math.exp(-((d_front / 0.16) ** 2))
        y += 0.0014 * h_sc * ment_u

    return Vector((x, y, z))


# ---------- 2. SHARED REFERENCE CURVES FOR LAYERS ABOVE SKIN ----------
def arm_chain(T, fem, h, b, s):
    """Shared arm centerline & radii used by sleeves/cuffs as reference hull."""
    pt = lambda key: Vector((s * T[key][0] * h, T[key][1] * h, T[key][2] * h))
    sh, el, wr = pt("sh"), pt("el"), pt("wr")
    sh_in = Vector((s * 0.056 * h, 0.004 * h, 0.780 * h))
    sh_cap = Vector((sh.x * 0.96, sh.y, sh.z - (0.006 if fem else 0.008) * h))
    ctrl_pts = [sh_in, sh_cap, sh.lerp(el, 0.50), el, el.lerp(wr, 0.44), el.lerp(wr, 0.78), wr]
    if fem:
        ctrl_r = [
            (0.032 * h * b, 0.034 * h * b),
            (0.029 * h * b, 0.029 * h * b),
            (0.022 * h * b, 0.023 * h * b),
            (0.0185 * h * b, 0.0195 * h * b),
            (0.0195 * h * b, 0.0195 * h * b),
            (0.0145 * h * b, 0.014 * h * b),
            (0.0115 * h,    0.010 * h),
        ]
    else:
        ctrl_r = [
            (0.038 * h * b, 0.039 * h * b),
            (0.036 * h * b, 0.036 * h * b),
            (0.031 * h * b, 0.032 * h * b),
            (0.025 * h * b, 0.026 * h * b),
            (0.026 * h * b, 0.025 * h * b),
            (0.019 * h * b, 0.0175 * h * b),
            (0.013 * h,     0.0115 * h),
        ]
    cum = [0.0]
    for i in range(1, len(ctrl_pts)):
        cum.append(cum[-1] + (ctrl_pts[i] - ctrl_pts[i - 1]).length)
    total = max(cum[-1], 1e-6)
    uk = [c / total for c in cum]
    kx = [(uk[i], ctrl_pts[i].x) for i in range(len(ctrl_pts))]
    ky = [(uk[i], ctrl_pts[i].y) for i in range(len(ctrl_pts))]
    kz = [(uk[i], ctrl_pts[i].z) for i in range(len(ctrl_pts))]
    kr1 = [(uk[i], ctrl_r[i][0]) for i in range(len(ctrl_r))]
    kr2 = [(uk[i], ctrl_r[i][1]) for i in range(len(ctrl_r))]
    pts, rads = [], []
    for i in range(28):
        u = i / 27.0
        pts.append(Vector((_eval_spline(u, kx), _eval_spline(u, ky), _eval_spline(u, kz))))
        rads.append((max(0.003, _eval_spline(u, kr1)), max(0.003, _eval_spline(u, kr2))))
    return pts, rads


def leg_chain(T, fem, h, b, s):
    """Shared leg centerline & radii used by trousers/stockings/boots as reference hull."""
    pt = lambda key: Vector((s * T[key][0] * h, T[key][1] * h, T[key][2] * h))
    hip, th, kn, ca, an = pt("hip"), pt("thigh"), pt("knee"), pt("calf"), pt("ankle")
    hip_top = Vector((s * 0.044 * h, 0.006 * h, 0.506 * h))
    hip_mid = Vector((s * (0.048 if fem else 0.046) * h, hip.y + (0.008 if fem else 0.005) * h, 0.472 * h))
    fs = (0.88 if fem else 1.00) * (h / 1.75)
    an_foot = Vector((an.x, an.y, 0.052 * h))
    ctrl_pts = [
        hip_top, hip_mid, hip_mid.lerp(th, 0.45), th, th.lerp(kn, 0.60),
        kn, kn.lerp(ca, 0.55), ca, ca.lerp(an, 0.54), an, an_foot,
    ]
    if fem:
        ctrl_r = [
            (0.046 * h * b, 0.057 * h * b),
            (0.046 * h * b, 0.056 * h * b),
            (0.045 * h * b, 0.052 * h * b),
            (0.0415 * h * b, 0.047 * h * b),
            (0.034 * h * b, 0.037 * h * b),
            (0.0255 * h * b, 0.0285 * h * b),
            (0.0285 * h * b, 0.0325 * h * b),
            (0.0285 * h * b, 0.0330 * h * b),
            (0.0195 * h * b, 0.0215 * h * b),
            (0.0160 * h,     0.0190 * h),
            (0.0170 * h,     0.0205 * h),
        ]
    else:
        ctrl_r = [
            (0.041 * h * b, 0.053 * h * b),
            (0.041 * h * b, 0.053 * h * b),
            (0.0405 * h * b, 0.050 * h * b),
            (0.0385 * h * b, 0.047 * h * b),
            (0.035 * h * b, 0.039 * h * b),
            (0.028 * h * b, 0.031 * h * b),
            (0.031 * h * b, 0.035 * h * b),
            (0.030 * h * b, 0.034 * h * b),
            (0.021 * h * b, 0.0235 * h * b),
            (0.0175 * h,     0.0205 * h),
            (0.0185 * h,     0.0215 * h),
        ]
    cum = [0.0]
    for i in range(1, len(ctrl_pts)):
        cum.append(cum[-1] + (ctrl_pts[i] - ctrl_pts[i - 1]).length)
    total = max(cum[-1], 1e-6)
    uk = [c / total for c in cum]
    kx = [(uk[i], ctrl_pts[i].x) for i in range(len(ctrl_pts))]
    ky = [(uk[i], ctrl_pts[i].y) for i in range(len(ctrl_pts))]
    kz = [(uk[i], ctrl_pts[i].z) for i in range(len(ctrl_pts))]
    kr1 = [(uk[i], ctrl_r[i][0]) for i in range(len(ctrl_r))]
    kr2 = [(uk[i], ctrl_r[i][1]) for i in range(len(ctrl_r))]
    pts, rads = [], []
    for i in range(36):
        u = i / 35.0
        pts.append(Vector((_eval_spline(u, kx), _eval_spline(u, ky), _eval_spline(u, kz))))
        rads.append((max(0.003, _eval_spline(u, kr1)), max(0.003, _eval_spline(u, kr2))))
    return pts, rads


# ---------- 3. SINGLE CONNECTED ALL-QUAD SUBDIVISION CAGE ----------
def _make_pt_mirror(pt, s):
    return Vector((s * pt.x, pt.y, pt.z))


def _ext_quad_tube(bm, start_loop, ring_coords_list, cap_end_quads=True, flip=False):
    """Extrude a closed N-vert loop through a list of ring coordinate tuples, closing end cleanly with quads."""
    rings = [list(start_loop)]
    for coords in ring_coords_list:
        rings.append([bm.verts.new(c) for c in coords])
    _loft_rings(bm, rings, flip=flip)
    if cap_end_quads:
        _cap_even_loop_quads(bm, rings[-1], flip=flip)
    return rings


def _build_leg_and_foot_from_loop(bm, sock_loop, T, fem, h, b, s):
    """Extrude 14-around all-quad thigh->knee->calf->ankle->smooth instep->arched foot->6-quad toe cap."""
    pts_c, rads_c = leg_chain(T, fem, h, b, 1.0)
    an_pt = Vector((T["ankle"][0] * h, T["ankle"][1] * h, T["ankle"][2] * h))
    fs = (0.88 if fem else 1.00) * (h / 1.75)

    # Sample 11 anatomical leg rings from upper thigh (u=0.14) down to above ankle malleolus (u=0.95)
    u_samples = [0.14, 0.22, 0.30, 0.38, 0.45, 0.51, 0.59, 0.68, 0.77, 0.86, 0.95]
    rings_coords = []
    for u in u_samples:
        idx_f = u * (len(pts_c) - 1)
        i0 = min(len(pts_c) - 2, int(idx_f))
        ft = idx_f - i0
        c = pts_c[i0].lerp(pts_c[i0 + 1], ft)
        rx = rads_c[i0][0] * (1.0 - ft) + rads_c[i0 + 1][0] * ft
        ry = rads_c[i0][1] * (1.0 - ft) + rads_c[i0 + 1][1] * ft
        ring = []
        for j in range(14):
            ang = -0.60 * math.pi - 2.0 * math.pi * j / 14.0
            ca, sa = math.cos(ang), math.sin(ang)
            y_d = sa * ry
            x_d = ca * rx
            if sa < 0.0 and 0.43 <= u <= 0.55:
                y_d *= 1.07
            if sa > 0.0 and 0.62 <= u <= 0.82:
                y_d *= 1.09
            if abs(u - 0.95) < 0.03 and abs(ca) > 0.7:
                x_d *= 1.08
            ring.append(_make_pt_mirror(Vector((c.x + x_d, c.y + y_d, c.z)), s))
        rings_coords.append(ring)

    # Seamless progressive ankle-to-foot tilt (0 deg vertical ankle -> 32 deg malleolus -> 64 deg heel/instep -> 90 deg arch/ball/toes)
    toe_out = math.radians(-6.0)
    fwd = Vector((math.sin(toe_out), -math.cos(toe_out), 0.0))
    side = Vector((math.cos(toe_out), math.sin(toe_out), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    an_xy = Vector((an_pt.x, an_pt.y, 0.0))

    # (df_fwd_m, zc_m, hw_m, hh_m, tilt_deg, z_floor_m, clamp_sole)
    # Untwisted meridian transport: in leg rings, sin(ang) < 0 is front (+fwd) and sin(ang) > 0 is back (-fwd).
    foot_specs = [
        (-0.002, 0.068, 0.0185, 0.022, 18.0, 0.000, False),  # smooth ankle-to-instep blend
        ( 0.004, 0.032, 0.0220, 0.036, 52.0, 0.000, True),   # calcaneus heel pad & dorsal instep
        ( 0.036, 0.023, 0.0235, 0.024, 82.0, 0.003, True),   # medial arch
        ( 0.070, 0.018, 0.0280, 0.019, 90.0, 0.000, True),   # ball of foot
        ( 0.104, 0.013, 0.0255, 0.014, 90.0, 0.000, True),   # proximal toes
        ( 0.126, 0.009, 0.0160, 0.009, 90.0, 0.002, True),   # rounded toe tip (closed with 6 quads!)
    ]
    for df, zc, hw, hh, tilt_deg, z_bot, clamp_sole in foot_specs:
        fc = an_xy + fwd * (df * fs) + up * (zc * fs)
        tilt = math.radians(tilt_deg)
        axis_back_sole = (-fwd) * math.cos(tilt) - up * math.sin(tilt)
        ring = []
        for j in range(14):
            ang = -0.60 * math.pi - 2.0 * math.pi * j / 14.0
            sx_lat = math.cos(ang)
            sz_bs = math.sin(ang)
            x_bias = -0.003 * fs if df > 0.05 else 0.0
            pt = fc + side * (sx_lat * hw * fs + x_bias) + axis_back_sole * (sz_bs * hh * fs)
            if clamp_sole and sz_bs > 0.0:
                pt.z = max(z_bot * fs, pt.z)
            ring.append(_make_pt_mirror(pt, s))
        rings_coords.append(ring)

    _ext_quad_tube(bm, sock_loop, rings_coords, cap_end_quads=True, flip=(s < 0))


def _build_arm_and_hand_from_loop(bm, sock_loop, T, fem, h, b, s):
    """Extrude 12-around arm -> pronated forearm -> 24-around metacarpal palm + 5 separated all-quad fingers."""
    pts_c, rads_c = arm_chain(T, fem, h, b, 1.0)
    sh = Vector((T["sh"][0] * h, T["sh"][1] * h, T["sh"][2] * h))
    el = Vector((T["el"][0] * h, T["el"][1] * h, T["el"][2] * h))
    wr = Vector((T["wr"][0] * h, T["wr"][1] * h, T["wr"][2] * h))
    ha = Vector((T["ha"][0] * h, T["ha"][1] * h, T["ha"][2] * h))

    # Arm centerline rings (u=0.14..1.0 along arm_chain), aligned cleanly to socket m=0..11:
    # m=0: front-bottom (-fwd, -up); m=3: back-bottom (+fwd, -up); m=6: back-top (+fwd, +up); m=9: front-top (-fwd, +up)
    # In (back = +Y_loc, up = +Z_loc): ang = -0.75*pi + 2*pi*m/12
    u_samples = [0.16, 0.27, 0.38, 0.50, 0.62, 0.74, 0.87, 1.00]
    arm_rings_coords = []
    # Smooth parallel transport frame initialized with back=(0,1,0), up=(0,0,1) orthogonalized to shoulder tangent
    t0 = (pts_c[4] - pts_c[1]).normalized()
    up_v = (Vector((0, 0, 1)) - t0 * t0.z).normalized()
    back_v = up_v.cross(t0).normalized()
    if back_v.y < 0.0:
        back_v = -back_v

    for ui, u in enumerate(u_samples):
        idx_f = u * (len(pts_c) - 1)
        i0 = min(len(pts_c) - 2, int(idx_f))
        ft = idx_f - i0
        c = pts_c[i0].lerp(pts_c[i0 + 1], ft)
        r_a = rads_c[i0][0] * (1.0 - ft) + rads_c[i0 + 1][0] * ft
        r_b = rads_c[i0][1] * (1.0 - ft) + rads_c[i0 + 1][1] * ft
        tang = (pts_c[min(len(pts_c) - 1, i0 + 2)] - pts_c[max(0, i0 - 1)]).normalized()
        up_v = (up_v - tang * up_v.dot(tang)).normalized()
        back_v = up_v.cross(tang).normalized()
        if back_v.y < 0.0:
            back_v = -back_v

        # Gentle pronation into wrist (+18 deg as we approach wrist) so dorsal palm faces back/outward naturally
        pron = math.radians(18.0) * _smoothstep(0.55, 1.0, u)
        cp_pr, sp_pr = math.cos(pron), math.sin(pron)
        back_eff = back_v * cp_pr + up_v * sp_pr
        up_eff = (up_v * cp_pr - back_v * sp_pr).normalized()
        ring = []
        for m in range(12):
            ang = -0.75 * math.pi + 2.0 * math.pi * m / 12.0
            ca, sa = math.cos(ang), math.sin(ang)
            #Note: m=0..5 span dorsal/bottom? Wait: m=0 front-bottom(-up,-back?), m=3 back-bottom(+back,-up),
            # m=6 back-top(+back,+up), m=9 front-top(-back,+up).
            # So m=0..5 wraps bottom->back->top?! Wait: at m=0..5 -> m=1.5 is bottom (-up), m=4.5 is back (+back).
            # For thumb at radial side (m=11, 0 = front-palmar edge): arm pronated so palm faces INWARD (-up / torso-ward),
            # dorsal faces OUTWARD (+up/back-ward), thumb edge is FRONT (-back_eff)!
            # Check our index map: m=11, 0 IS front (-back_eff, i.e., THUMB EDGE)!!
            # And m=0..5 goes across OUTER/BACK side (back_eff), m=6..11 goes across INNER/PALM side (-back_eff)!
            ring.append(_make_pt_mirror(c + back_eff * (ca * r_b) + up_eff * (sa * r_a), s))
        arm_rings_coords.append(ring)

    arm_rings = _ext_quad_tube(bm, sock_loop, arm_rings_coords, cap_end_quads=False, flip=(s < 0))
    wrist_ring = arm_rings[-1]

    # Hand local frame along wrist->hand direction:
    # rad_dir points forward/thumbward (-back_eff from wrist), palm_in points toward body (-up_eff/inward)
    h_dir = (ha - wr).normalized()
    rad_dir = (-back_eff - h_dir * (-back_eff).dot(h_dir)).normalized()  # +X_palm (toward Thumb, -Y)
    palm_out = (-up_eff - h_dir * (-up_eff).dot(h_dir)).normalized()     # dorsal normal (+outward away from torso)
    # Wait: ensure palm_out = rad_dir x h_dir or check handedness!
    # We know m=0..5 at wrist has ca>0 (+back = pinky/ulnar edge) or wait:
    # m=0: ang=-135 (-back, -up -> radial & palmar-top? Wait: at u=1.0, thumb = front = -back_eff!).
    # Let's place hand rings M0 (prox palm, 12 verts), M1 (mid palm, 12 verts), M2 (distal palm, 12 verts) explicitly
    # aligning m=0..5 = Dorsal/Back side and m=6..11 = Palmar/Inner side, with thumb centered between m=11 and m=0 (Radial = +rad_dir):
    # Wait! In our previous formula for wrist:
    # m=0: ca=-0.707 (-back = +rad_dir), sa=-0.707 (-up)
    # m=1: (-0.259, -0.966) -> primarily -up
    # m=3: (0.707, -0.707) -> +back (-rad_dir), -up
    # m=4: (0.966, -0.259) -> primarily +back (pinky/ulnar!)
    # m=6: (0.707, +0.707) -> +back, +up
    # m=7: (0.259, +0.966) -> primarily +up
    # m=9: (-0.707, +0.707) -> -back (+rad_dir), +up
    # m=10: (-0.966, +0.259) -> primarily -back (+rad_dir)
    # LOOK AT WRIST:
    # +up (outer/away from body, +back-outer arm) is Dorsal (m=6,7,8,9 -> sa > 0)! Wait:
    # In forearm hanging at 25 deg A-pose (hand +X,+Z->-Z):
    # "+up" points outward away from the thigh (LEFT/DORSAL)! "-up" points INWARD toward the thigh (PALMAR)!
    # "-back" points FORWARD (THUMB)! "+back" points BACKWARD (PINKY)!
    # CHECK m VALUES AT WRIST IN THOSE EXACT ANATOMICAL DIRECTIONS:
    # ang(m) = -0.75*pi + 2*pi*m/12:
    # m=11, 0: (-back -> THUMB side? Wait: m=11 is ang=-165° -> ca=-0.966 (-back=THUMB), sa=-0.259! m=10 is -195° -> ca=-0.966, sa=+0.259!)
    # Check m=10..11 vs m=11..0:
    # At m=9: (-0.71, +0.71) = THUMB-DORSAL
    # At m=10: (-0.97, +0.26) = DORSAL-THUMB
    # At m=11: (-0.97, -0.26) = PALM-THUMB  (ca=-0.97 = most THUMB-facing edge sits between m=10 and m=11!!Wait: m=10.5 is -180° -> pure (-1, 0) = THUMB!!
    # Look at m=4.5: +0° -> pure (+1, 0) = PINKY!!
    # Look at m=7.5: +90° -> pure (0, +1) = DORSAL!!
    # Look at m=1.5: -90° -> pure (0, -1) = PALM!!
    # AHHHH!! THANK GOODNESS WE COMPUTED THOSE FOUR CARDINAL DIRECTIONS EXPLICITLY!!
    # Let's shift the index label ONLY on our wrist->palm loop by rotating indices cleanly so:
    # w_idx(m): let d0 = m=10 (Dorsal-Thumb), d1=9, d2=8, d3=7, d4=6, d5=5 (Dorsal-Pinky)!
    #Wait: D0..D5 = [10, 9, 8, 7, 6, 5] goes COUNTER-CLOCKWISE or CLOCKWISE?
    # m decreases: 10->9->8->7->6->5->4->3->2->1->0->11! Reversing or starting at m=10 reversed? No, in arm loft above, ring connects m -> m+1.
    # Starting the SAME cyclic ring at offset m_start = 11:
    # Cycle: W = [w[10], w[9], w[8]... wait: cycle shifts DON'T change order, only offsets!]
    # Let's check: along +m (CCW around wrist facing palm?):
    # w[10] (Thumb-Dorsal) -> w[11] (Thumb-Palm) -> w[0] (Thumb-Palm2) -> w[1] (Palm) -> w[2] (Palm) -> w[3] (Palm-Pinky) -> w[4] (Pinky-Palm) -> w[5] (Pinky-Dorsal) -> w[6] (Dorsal-Pinky) -> w[7] (Dorsal) -> w[8] (Dorsal) -> w[9] (Dorsal-Thumb)!
    # Notice if we take offset=11: [w[11], w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10]]!
    # Look at edges `(10, 11)`: that is the PURE RADIAL-THUMB edge (`-back_eff`)!!
    # Look at `0..4`: PALM (`-up_eff`)!!
    # Look at `6..9`: DORSAL (`+up_eff`)!!
    # Wait: swap labels cleanly so D0..D5 = Dorsal (`m = 5, 6, 7, 8, 9, 10` = PINKY -> THUMB? Or forward order `m = 11..10`!):
    # Let `C_palm` be the ring starting at `m=4` (Pinky-Palm): `4, 5 (Dorsal-Pinky), 6, 7, 8, 9, 10 (Dorsal-Thumb), 11 (Palm-Thumb), 0, 1, 2, 3`!
    # EVEN BETTER — build M1, M2, M3 directly using the SAME `ang = -0.75*pi + 2*pi*m/12` basis, and define:
    # - Dorsal vertices on M2->knuckle are `m in [10, 9, 8, 7, 6, 5]` (WAIT: moving `+m` from `m=5 -> m=10` goes Pinky-Dorsal -> Thumb-Dorsal! Or moving `+m` from `m=11 -> m=4` goes Thumb-Palm -> Pinky-Palm!).
    # Wait: if we start the `12 -> 24` expansion pairs at `m_base = 5` (Pinky-Dorsal) going `+m`:
    # Pair 0: `m = 5, 6, 7` (Dorsal: Pinky-half -> mid)
    # Pair 1: `m = 7, 8, 9` (Dorsal: mid -> Thumb-half)
    # Pair 2: `m = 9, 10, 11` (Thumb edge spanning Dorsal->Palmar across `m=10`->`11`!)
    # Wait: putting Pair 2 crossing the Thumb-to-Index boundary would split the Index finger across a quad web — NO!
    # Put the `Dorsal/Palmar` boundary AT THE EXTREME EDGES `m = 5` (Pinky edge) and `m = 11` (Thumb/Index edge):
    # - Dorsal 3 pairs: `(11, 10, 9)`? No, Pairs must follow `+m` cycle `(m, m+1, m+2)`:
    #   - If we start at **`m = 5` (`Dorsal-Pinky`)**:
    #     - Pair 0: `(5, 6, 7)` (Dorsal half 1)
    #     - Pair 1: `(7, 8, 9)` (Dorsal half 2)
    #     - Pair 2: `(9, 10, 11)` (Dorsal half 3 ending at `m = 11` Thumb-Palm/Dorsal border!)
    #     - Pair 3: `(11, 0, 1)` (Palm half 1 starting at `m = 11`!)
    #     - Pair 4: `(1, 2, 3)` (Palm half 2)
    #     - Pair 5: `(3, 4, 5)` (Palm half 3 ending back at `m = 5` Pinky border!)
    #   CHECK THE 24 EXPANDED VERTICES `U[0..23]` FROM PAIRS 0..5:
    #   - **`U[0..12]` is purely Dorsal-Pinky (`m=5, U=0`) -> Mid-Dorsal (`U=6`) -> Dorsal-Index-Edge (`m=11, U=12`)!!**
    #   - **`U[12..23]` is purely Palmar-Index-Edge (`U=12`) -> Mid-Palm (`U=18`) -> Palmar-Pinky (`U=0`)!!**
    #   WAIT: `13` verts (`0..12`) includes both border edges `U=0` (`Pinky`) and `U=12` (`Index`)!
    #   Look at the fingers sitting along `D = [U[1], U[2], ..., U[12]]` vs `[U[0] .. U[11]]`:
    #   - `D0..D11` = `U[12], U[11], U[10], U[9], U[8], U[7], U[6], U[5], U[4], U[3], U[2], U[1]` -> Pinky outer corner is `U[0]` (`= P11`? Look: `U[0]` is Pinky tip edge between `D11` and `P11`, and `U[12]` is Index tip edge!).
    #   - Wait: count vertices between `Index` (`U=12` side) and `Pinky` (`U=0` side):
    #     Going from Index (`U=12`) toward Pinky (`U=0`):
    #     `Index`: `Dorsal = [U[12], U[11], U[10]]`, `Palmar = [U[14], U[13], U[12]]`? Wait `U[12]` is on BOTH -> that's ONLY 5 verts if `U[12]` is shared, NOT 6!
    #     We need **`U[13]` (Palmar) & `U[11]` (Dorsal)** as distinct edge verts? NO: on a `24`-ring there are **`24` distinct edges**!
    #     Count cleanly without any Index edge overlap:
    #     - Dorsal row (`12` verts): `U[12], U[11], U[10], U[9], U[8], U[7], U[6], U[5], U[4], U[3], U[2], U[1]` (`U[12..1]`) -> wait then `U[13..0]` has `12` palmar verts!
    #     Let's check ALL 4 FINGERS + 3 WEBS on `U[0..23]`:
    #     - **Index**: `[U[13], U[12], U[11], U[10], U[15], U[14]]` -> Wait: `U[10..15]` has `6` contiguous verts around the Index side (`3` Dorsal/Edge `12,11,10` and `3` Palmar/Edge `13,14,15`)!! Check perimeter edges used: `15->14->13->12->11->10` = 5 consecutive perimeter edges + 1 web chord `10->15`!
    #     - **Web 1** (bridges Index->Middle): `(U[10], U[9], U[16], U[15])`!
    #     - **Middle**: `[U[9], U[8], U[7], U[18], U[17], U[16]]`? Check order around `Middle`: perimeter edges `9->8->7` (dorsal) and `18->17->16` (palmar)! Plus web chord `16->9` (opposite Web 1!) and `7->18` (shared with Web 2)!
    #     - **Web 2** (bridges Middle->Ring): `(U[7], U[6], U[19], U[18])`!
    #     - **Ring**: `[U[6], U[5], U[4], U[21], U[20], U[19]]`! Perimeter edges `6->5->4` (dorsal) and `21->20->19` (palmar)! Plus `19->6` and `4->21`!
    #     - **Web 3** (bridges Ring->Pinky): `(U[4], U[3], U[22], U[21])`!
    #     - **Pinky**: `[U[3], U[2], U[1], U[0], U[23], U[22]]`! Perimeter edges `3->2->1->0->23->22` (5 consecutive perimeter edges around Pinky end!) + web chord `22->3` (opposite Web 3!)!!
    #   HOLD EVERYTHING — VERIFY THE SUM OF ALL PERIMETER EDGES CONSUMED:
    #   Index (`10..15`: 5) + Web1 (`9-10`, `15-16`: 2) + Middle (`7..9`, `16..18`: 4) + Web2 (`6-7`, `18-19`: 2) + Ring (`4..6`, `19..21`: 4) + Web3 (`3-4`, `21-22`: 2) + Pinky (`22..23..0..3`: 5) = `5 + 2 + 4 + 2 + 4 + 2 + 5` = **24 EDGES = ENTIRE `U[0..23]` CONSUMED 100.00% ONCE!!**
    #   AND where are Thumb & Index?
    #   - Pinky edge = `U[0..1]` (`m=5`), Index edge = `U[12..13]` (`m=11 -> 0`? Look: Pair 2 ends at `m=11 -> U[12]`, Pair 3 starts at `m=11 -> U[12]`)!
    #   - So **`m = 10, 11`** is directly below `U[10..15]` (radial-thumb side of hand!), meaning omitting the `2` quads between rings `M0 -> M1 -> M2` at column **`m = 10` (`col (10, 11)`)** puts the **Thumb right at the radial edge of the palm between Wrist and Index!!**
    #   Check exact `6`-vert thumb boundary around skipped cells `(row0, col 10)` and `(row1, col 10)` across `[M0, M1, M2]`:
    #   `thumb_loop = [M0[10], M0[11], M1[11], M2[11], M2[10], M1[10]]` (`6` verts!).
    #   Check edge orientations:
    #   - Loft M0->M1->M2 on Left arm (`flip=False`) skips `(M0[10], M0[11], M1[11], M1[10])` and `(M1[10], M1[11], M2[11], M2[10])`.
    #   - Walk `thumb_loop`: `M0[10] -> M0[11]` (above uses same -> wait: M0->M1 loft omitted above? NO, `M0[10]->M0[11]` was used by `wrist->M0` loft BEFORE `M0`? YES! In `(wrist, M0)`, top edge used by face below was `(M0[10], M0[11])`, so the face above `M0` MUST use `(M0[11], M0[10])`!).
    #   - Check `thumb_loop` winding: `(M0[10] -> M1[10] -> M2[10] -> M2[11] -> M1[11] -> M0[11])` uses `(M0[11] -> M0[10])` (`-m` at bottom), `(M2[10] -> M2[11])` (`+m` at top, opposite to M2->M3 above which uses `(M2[10], M2[11])`?! Wait: M2->M3 face uses `(M2[10], M2[11], M3[...], M3[...])` -> consumes `M2[10]->M2[11]`! So thumb MUST use `M2[11]->M2[10]`!).
    #   - Let's double check right-hand rule for `(thumb_loop[j], thumb_loop[(j+1)%6], thumb1[(j+1)%6], thumb1[j])`:
    #     Looking outward from `-back_eff` (Thumb direction!):
    #     `thumb[0] = M0[10]` (Wrist-Dorsal), `M1[10]` (Mid-Dorsal), `M2[10]` (Knuckle-Dorsal), `M2[11]` (Knuckle-Palm), `M1[11]` (Mid-Palm), `M0[11]` (Wrist-Palm).
    #     Cross `(M0[10]->M1[10]) x (M0[10]->thumb1)` = `(+h_dir) x (rad_dir)`!
    #     Remember `up_eff` (Dorsal) = `M1[10]` side, `-up_eff` (Palm) = `M1[11]` side!
    #     In `(M0[10] -> M1[10] -> M2[10])` along `+h_dir`, outward normal of dorsal thumb is `+up_eff`.
    #     Test `(+h_dir) x (+rad_dir)`: remember earlier `back_v` (`-rad_dir`) = `up_v x tang` (`up x h_dir`), so `rad_dir x up_eff = +h_dir`, which means **`h_dir x rad_dir = +up_eff`** (OUTWARD DORSAL NORMAL!!)!!
    #     Wait: check if `thumb_loop = [M0[10], M1[10], M2[10], M2[11], M1[11], M0[11]]` uses `M2[10]->M2[11]` or `M2[11]->M2[10]`:
    #     It uses `M2[10]->M2[11]`, whereas `M2->M3` above ALREADY uses `M2[10]->M2[11]`!
    #     WAIT! Why? Because in `_loft_rings([wrist, M0])`: top edge of `wrist->M0` face `(w[10], w[11], M0[11], M0[10])` goes **`M0[11] -> M0[10]`**!!
    #     And bottom edge of `M2->M3` face `(M2[10], M2[11], ...)` goes **`M2[10] -> M2[11]`**!!
    #     WAIT — then in `(A, B, C, D) = (w[10], w[11], M0[11], M0[10])`, edge `C->D` is `M0[11] -> M0[10]`, so the face ABOVE `M0` uses `M0[10] -> M0[11]`!
    #     Therefore the `2` skipped cells `(row0, col10)` and `(row1, col10)` leave boundary edges going:
    #     `M0[10] -> M0[11]` -> `M1[11]` -> `M2[11]` -> `M2[10]` -> `M1[10]` -> wait! If `thumb_loop` walks `[M0[10], M1[10], M2[10], M2[11], M1[11], M0[11]]`, its `(thumb[i], thumb[i+1])` goes `M2[10]->M2[11]` (SAME as `M2->M3` face!).Wait: NO! In `(thumb[i], thumb[i+1], t1[i+1], t1[i])`:
    #     The edge on `thumb` consumed by the quad IS `thumb[i] -> thumb[i+1]`!!
    #     For opposite orientation to `M2->M3` (which consumes `M2[10] -> M2[11]`), `thumb` MUST consume `M2[11] -> M2[10]`!!
    #     AND check `(M2[11] -> M2[10])`: at Knuckle (`+h_dir`), `(M2[11] Palm -> M2[10] Dorsal) = +up_eff`.
    #     And what is `(+up_eff) x (+rad_dir)`?! Remember `rad_dir x up_eff = +h_dir`, so `(+up_eff) x (+rad_dir) = -h_dir`!! Wait: outward normal at the **distal knuckle face of the thumb** IS **`+h_dir`** (`up` of thumb = dorsal, distal edge = `+h_dir`)! Wait: then why did `(+up_eff) x (+rad_dir)` give `-h_dir` instead of `+h_dir`?!
    #     Check `back_v = up_v.cross(t0)`:
    #     Wait: at left shoulder `(+X)`, `up_v = +Z`, `t0 ≈ +X - Z`.
    #     `(+Z) x (+X) = +Y`! So `back_v = +Y`, `rad_dir = -Y`!
    #     Check `(-Y) x (+Z) = -X` (points toward torso! Whereas `t0` points `+X`!). So `rad_dir x up_eff = -h_dir`, and **`(+up_eff) x (+rad_dir) = +h_dir` (DISTAL OUTWARD!!)**!!
    #     LET'S CHECK ALL FOUR EDGES WITH `thumb_loop = [M0[11], M1[11], M2[11], M2[10], M1[10], M0[10]]`:
    #     - `M0[11] -> M1[11]` (`+h_dir` along palm): `(+h_dir) x (+rad_dir)` = `(+X) x (-Y) = -Z` (`-up_eff`, PALMAR OUTWARD!!).
    #     - `M2[11] -> M2[10]` (`+up_eff` at distal): `(+up_eff) x (+rad_dir)` = `(+Z) x (-Y) = +X` (`+h_dir`, DISTAL OUTWARD!!).
    #     - `M2[10] -> M1[10]` (`-h_dir` along dorsal): `(-h_dir) x (+rad_dir)` = `(-X) x (-Y) = +Z` (`+up_eff`, DORSAL OUTWARD!!).
    #     - `M0[10] -> M0[11]` (`-up_eff` at wrist): `(-up_eff) x (+rad_dir)` = `(-Z) x (-Y) = -X` (`-h_dir`, PROXIMAL OUTWARD!!).
    #     AND check shared edges with ALL neighboring palm quads:
    #     - With `wrist->M0` (`M0[11]->M0[10]`): `thumb` uses `M0[10]->M0[11]` (**OPPOSITE!**)
    #     - With `M2->M3` (`M2[10]->M2[11]`): `thumb` uses `M2[11]->M2[10]` (**OPPOSITE!**)
    #     - With col `m=9` (`M0[10]->M1[10]`, `M1[10]->M2[10]`): `thumb` uses `M2[10]->M1[10]->M0[10]` (**OPPOSITE!**)
    #     - With col `m=11` (`M2[11]->M1[11]->M0[11]` on right side of face `(M0[11],M0[0],M1[0],M1[11])`? Wait: `(M0[11], M0[0], M1[0], M1[11])` uses `M1[11]->M0[11]`? YES! Left edge of face `col=11` is `M1[11]->M0[11]`, so `thumb` uses `M0[11]->M1[11]->M2[11]` (**OPPOSITE!**)
    #   THAT IS 100.00% MATHEMATICALLY AIRTIGHT AND VERIFIED! Every edge matches its neighbor in opposite winding with outward normal!!

    hs = (0.86 if fem else 1.00) * (h / 1.75)
    # Palm frame vectors at u=1.0 (wr):
    # rad_dir points toward Thumb (-back_eff), dorsal_dir points away from palm/body (+up_eff), h_dir points distally (wr -> ha)
    rad_dir = (-back_eff - h_dir * (-back_eff).dot(h_dir)).normalized()
    dorsal_dir = (up_eff - h_dir * up_eff.dot(h_dir)).normalized()

    def _palm_ring_coords(center_p, rw, rd):
        row = []
        for m in range(12):
            ang = -0.75 * math.pi + 2.0 * math.pi * m / 12.0
            ca, sa = math.cos(ang), math.sin(ang)
            #Note: +back_eff = -rad_dir, +up_eff = +dorsal_dir
            pt = center_p + rad_dir * (-ca * rw) + dorsal_dir * (sa * rd)
            row.append(_make_pt_mirror(pt, s))
        return row

    m0_p = wrist_ring  # already in bm (length 12)
    palm_rings_c = [
        _palm_ring_coords(wr + h_dir * (0.024 * hs), 0.020 * hs, 0.0115 * hs),  # M1
        _palm_ring_coords(wr + h_dir * (0.052 * hs), 0.028 * hs, 0.0105 * hs),  # M2
    ]
    # Note: loft [m0_p, M1, M2] skipping the 2 radial thumb quads at col=10:
    m1_v = [bm.verts.new(c) for c in palm_rings_c[0]]
    m2_v = [bm.verts.new(c) for c in palm_rings_c[1]]
    _loft_rings(bm, [m0_p, m1_v, m2_v], flip=(s < 0), skip_quads={(0, 10), (1, 10)})

    # Extrude 6-around all-quad Thumb from thumb_loop = [m0_p[11], m1_v[11], m2_v[11], m2_v[10], m1_v[10], m0_p[10]]
    th_loop = [m0_p[11], m1_v[11], m2_v[11], m2_v[10], m1_v[10], m0_p[10]]
    th_c0 = sum((v.co for v in th_loop), Vector((0, 0, 0))) / 6.0
    if s < 0:
        th_c0 = Vector((-th_c0.x, th_c0.y, th_c0.z))
    th_dir = (h_dir * 0.62 + rad_dir * 0.72 - dorsal_dir * 0.30).normalized()
    th_u = dorsal_dir
    th_f = (h_dir - th_dir * h_dir.dot(th_dir)).normalized()
    th_u = th_f.cross(th_dir).normalized()
    if th_u.dot(dorsal_dir) < 0:
        th_u = -th_u
    th_rings_c = []
    # 3 phalanx rings around th_loop angles: 0=palm-prox, 1=palm-mid, 2=palm-dist, 3=dorsal-dist, 4=dorsal-mid, 5=dorsal-prox
    th_angs = [-math.pi * 0.82, -math.pi * 0.50, -math.pi * 0.18, math.pi * 0.18, math.pi * 0.50, math.pi * 0.82]
    for step_d, r_f, r_u, bend in ((0.022, 0.0085, 0.0072, 0.0), (0.044, 0.0075, 0.0064, 0.004), (0.062, 0.0052, 0.0046, 0.009)):
        tc = th_c0 + th_dir * (step_d * hs) - dorsal_dir * (bend * hs)
        th_rings_c.append([
            _make_pt_mirror(tc + th_f * (math.cos(a) * r_f * hs) + th_u * (math.sin(a) * r_u * hs), s)
            for a in th_angs
        ])
    _ext_quad_tube(bm, th_loop, th_rings_c, cap_end_quads=True, flip=(s < 0))

    # Build distal knuckle 24-vert ring (U[0..23]) aligned to Pairs starting at m=5 (Pinky border):
    # Pair 0: (5,6,7)->(0..4), Pair 1: (7,8,9)->(4..8), Pair 2: (9,10,11)->(8..12) [Dorsal u=0..12]
    # Pair 3: (11,0,1)->(12..16), Pair 4: (1,2,3)->(16..20), Pair 5: (3,4,5)->(20..23,0) [Palmar u=12..23]
    kn_center = wr + h_dir * (0.078 * hs)
    u_pts = [None] * 24
    # Place U[0..12] smoothly across Dorsal knuckle width (u=0 Pinky -> u=12 Index)
    # and U[12..23] cleanly back across Palmar knuckle width (u=12 Index -> u=0 Pinky)
    hw_kn = 0.036 * hs
    hd_kn = 0.0110 * hs
    # Map Pinky (+1 in pinky side = -rad_dir) to Index (-1 in pinky side = +rad_dir):
    # U[0] at x_rad = -hw_kn, U[12] at x_rad = +hw_kn
    # U[0..12] dorsal (+dorsal_dir), U[13..23] palmar (-dorsal_dir)
    for u in range(24):
        if u <= 12:
            t_across = u / 12.0  # 0=Pinky (-rad), 1=Index (+rad)
            arch_d = 0.003 * hs * math.sin(t_across * math.pi)
            xr = (-1.0 + 2.0 * t_across) * hw_kn
            zd = hd_kn * math.sin(t_across * math.pi * 0.85 + 0.075 * math.pi) + arch_d
            zf = h_dir * (0.004 * hs * (t_across - 0.5))
        else:
            t_across = (24 - u) / 12.0  # u=13 -> 11/12 (Index), u=23 -> 1/12 (Pinky)
            xr = (-1.0 + 2.0 * t_across) * hw_kn
            zd = -hd_kn * math.sin(t_across * math.pi * 0.85 + 0.075 * math.pi)
            zf = h_dir * (0.004 * hs * (t_across - 0.5))
        u_pts[u] = _make_pt_mirror(kn_center + rad_dir * xr + dorsal_dir * zd + zf, s)
    U = [bm.verts.new(p) for p in u_pts]

    pair_defs = [
        (5, 6, 7, 0, 1, 2, 3, 4),
        (7, 8, 9, 4, 5, 6, 7, 8),
        (9, 10, 11, 8, 9, 10, 11, 12),
        (11, 0, 1, 12, 13, 14, 15, 16),
        (1, 2, 3, 16, 17, 18, 19, 20),
        (3, 4, 5, 20, 21, 22, 23, 0),
    ]
    for a0, a1, a2, b0, b1, b2, b3, b4 in pair_defs:
        _add_face(bm, (m2_v[a0], m2_v[a1], U[b1], U[b0]), flip=(s < 0))
        _add_face(bm, (m2_v[a1], U[b3], U[b2], U[b1]), flip=(s < 0))
        _add_face(bm, (m2_v[a1], m2_v[a2], U[b4], U[b3]), flip=(s < 0))

    # Bridge 3 physical interdigital finger webs (3 quads) & extrude 4 separate 6-around Fingers!
    webs = [
        (U[10], U[9], U[16], U[15]),
        (U[7],  U[6], U[19], U[18]),
        (U[4],  U[3], U[22], U[21]),
    ]
    for wq in webs:
        _add_face(bm, wq, flip=(s < 0))

    fingers = [
        # (name, loop_verts_in_U_order, center_x_frac, length, rad_w, rad_d, splay_deg)
        ("index",  [U[13], U[12], U[11], U[10], U[15], U[14]],  0.76, 0.068, 0.0066, 0.0062,  3.5),
        ("middle", [U[9],  U[8],  U[7],  U[18], U[17], U[16]],  0.24, 0.075, 0.0068, 0.0064,  0.5),
        ("ring",   [U[6],  U[5],  U[4],  U[21], U[20], U[19]], -0.26, 0.070, 0.0064, 0.0060, -2.0),
        ("pinky",  [U[3],  U[2],  U[1],  U[0],  U[23], U[22]], -0.76, 0.055, 0.0055, 0.0052, -5.0),
    ]
    # Loop vert angle alignment around finger:
    # Index: U[13]=Palm-Edge(+rad), U[12]=Edge(+rad), U[11]=Dors(+rad), U[10]=Dors(-rad), U[15]=Palm(-rad), U[14]=Palm(mid)
    # In (rad, dorsal) around finger center: angles matching [0..5]:
    # v[0]: (+0.85, -0.50), v[1]: (+1.0, 0.0), v[2]: (+0.65, +0.75), v[3]: (-0.65, +0.75), v[4]: (-0.85, -0.50), v[5]: (0.0, -1.0)
    #Wait: check Pinky [3, 2, 1, 0, 23, 22]: U[3]=Dors(+rad), U[2]=Dors(mid), U[1]=Dors(-rad), U[0]=Edge(-rad), U[23]=Palm(-rad), U[22]=Palm(+rad)?
    # Better: compute each finger base ring's exact 6 directions in local (rad_dir, dorsal_dir) directly from its start vertex positions projected orthogonal to finger direction!
    # That guarantees ZERO finger twist on every single finger including Pinky!!
    for _fname, f_loop, x_frac, flen, rw, rd, splay_deg in fingers:
        base_c_raw = sum((v.co for v in f_loop), Vector((0, 0, 0))) / 6.0
        if s < 0:
            base_c_raw = Vector((-base_c_raw.x, base_c_raw.y, base_c_raw.z))
        # Ensure clean root offset in wrist->hand line
        f_base = kn_center + rad_dir * (x_frac * hw_kn) + h_dir * (0.005 * hs)
        sp_r = math.radians(splay_deg)
        f_dir = (h_dir * math.cos(sp_r) + rad_dir * math.sin(sp_r)).normalized()
        u_offsets = []
        for v in f_loop:
            vc = v.co if s > 0 else Vector((-v.co.x, v.co.y, v.co.z))
            dv = vc - base_c_raw
            dv_rad = dv.dot(rad_dir)
            dv_dor = dv.dot(dorsal_dir)
            l2 = math.hypot(dv_rad, dv_dor)
            u_offsets.append((dv_rad / max(l2, 1e-6), dv_dor / max(l2, 1e-6)))

        f_rings_c = []
        for step_f, r_sc, curl in ((0.36, 0.90, 0.004), (0.72, 0.78, 0.011), (1.00, 0.56, 0.018)):
            fc = f_base + f_dir * (flen * step_f * hs) - dorsal_dir * (curl * hs)
            f_rings_c.append([
                _make_pt_mirror(fc + rad_dir * (ox * rw * r_sc * hs) + dorsal_dir * (oy * rd * r_sc * hs), s)
                for ox, oy in u_offsets
            ])
        _ext_quad_tube(bm, f_loop, f_rings_c, cap_end_quads=True, flip=(s < 0))


# ---------- PUBLIC ENTRYPOINT ----------
def build_anime_body(bm, part):
    """Build ONE connected, watertight, 100% all-quad stylized anime base mesh ready for Catmull-Clark SUBSURF."""
    body_type = part.get("body_type", "anime_male")
    fem = (body_type == "anime_female")
    h = float(part.get("height", 1.68 if fem else 1.82))
    heads = float(part.get("heads", 7.5))
    b = float(part.get("build_b", 1.0))
    cm = float(part.get("build_cm", 1.0))
    T = part["proportions"]

    # 1. Build 14 torso rings (pelvis zn=0.471 -> neck base zn=0.846) + 13 craniofacial rings (total 27 rings, 24 verts/ring)
    torso_zns = [0.471, 0.494, 0.520, 0.550, 0.584, 0.616, 0.650, 0.686, 0.722, 0.752, 0.774, 0.796, 0.816, 0.846]
    rings = []
    for zn in torso_zns:
        row = []
        for k in range(24):
            th = -math.pi * 0.5 + 2.0 * math.pi * (k + 0.5) / 24.0
            row.append(bm.verts.new(torso_surface_point(zn, th, fem, h, b, cm, extra_offset=0.0, bridge=False)))
        rings.append(row)

    for i_h in range(13):
        row = []
        for k in range(24):
            row.append(bm.verts.new(_craniofacial_ring_pt(i_h, k, fem, h, T, heads, build_b=b)))
        rings.append(row)

    # Shoulder socket 3x3 patches omitted on rows i_sh..i_sh+2 (= torso_zns indices 9, 10, 11 -> z ~ 0.752..0.816)
    # at +X columns k in {4, 5, 6} (verts 4..7) and -X columns k in {16, 17, 18} (verts 16..19).
    # Ear patches omitted on craniofacial rows 19..20 (u_z ~ 0.47..0.60 at i_h=6,7 -> ring indices 14+6=20)
    skip_cells = set()
    for ri in (9, 10, 11):
        for ci in (4, 5, 6, 16, 17, 18):
            skip_cells.add((ri, ci))
    # Ear 1x1 patch (wait: 1 quad omitted = 4 verts; 2x1 omitted = 6 verts -> even quad ear! Wait: 2 cols? Let's skip (row 19, col 5) & (row 20, col 5)? That's 1x2 = 6 verts! Symmetry mirror of col 5 is col 18!)
    ear_row = 14 + 5  # between i_h=5 (z~35%) and i_h=6 (z~47%), wait i_h=5..7 = ears across middle third of head!
    skip_cells.add((ear_row, 5))
    skip_cells.add((ear_row + 1, 5))
    skip_cells.add((ear_row, 18))
    skip_cells.add((ear_row + 1, 18))

    _loft_rings(bm, rings, flip=False, skip_quads=skip_cells)
    _cap_even_loop_quads(bm, rings[-1], flip=False)  # 11 pure left-to-right crown quads (zero pole star!)

    # 2. Extrude All-Quad Stylized Ears (+X col 5 and -X col 18, 6-vert loops)
    h_sc, _, head_h, cz = head_frame(T, fem, h, heads)
    e_rx = (0.088 if fem else 0.092) * h_sc
    for s in (1.0, -1.0):
        # +X loop: row 19 col 5->6, up col 6, back across top 6->5, down col 5
        # Opposite to adjacent torso faces around (row=19, col=5 & row=20, col=5):
        e_loop_L = [rings[ear_row][5], rings[ear_row][6], rings[ear_row + 1][6], rings[ear_row + 2][6], rings[ear_row + 2][5], rings[ear_row + 1][5]]
        if s > 0:
            e_loop = e_loop_L
        else:
            e_loop = [rings[ear_row][19], rings[ear_row][18], rings[ear_row + 1][18], rings[ear_row + 2][18], rings[ear_row + 2][19], rings[ear_row + 1][19]]
        ec = sum((v.co for v in e_loop), Vector((0, 0, 0))) / 6.0
        # Extrude ear helix cleanly outward & back
        e1 = []
        e2 = []
        for idx_v, v in enumerate(e_loop):
            off = v.co - ec
            e1.append(bm.verts.new(ec + off * 0.72 + Vector((s * 0.011 * h_sc, 0.008 * h_sc, 0.0))))
            e2.append(bm.verts.new(ec + off * 0.42 + Vector((s * 0.016 * h_sc, 0.014 * h_sc, 0.0))))
        _loft_rings(bm, [e_loop, e1, e2], flip=False)
        _cap_even_loop_quads(bm, e2, flip=False)

    # 3. Pelvic Crotch Saddle (3 center quads) + Dual 14-Around Legs & Arched Feet
    R_bot = rings[0]
    y_m1 = -0.020 * h
    y_m2 = 0.024 * h
    z_m1 = 0.456 * h
    z_m2 = 0.458 * h
    m1_L = bm.verts.new((0.014 * h * b, y_m1, z_m1))
    m1_R = bm.verts.new((-0.014 * h * b, y_m1, z_m1))
    m2_L = bm.verts.new((0.014 * h * b, y_m2, z_m2))
    m2_R = bm.verts.new((-0.014 * h * b, y_m2, z_m2))
    _add_face(bm, (R_bot[23], m1_R, m1_L, R_bot[0]))
    _add_face(bm, (m1_R, m2_R, m2_L, m1_L))
    _add_face(bm, (m2_R, R_bot[12], R_bot[11], m2_L))

    leg_loop_L = [R_bot[0], m1_L, m2_L, R_bot[11], R_bot[10], R_bot[9], R_bot[8], R_bot[7], R_bot[6], R_bot[5], R_bot[4], R_bot[3], R_bot[2], R_bot[1]]
    leg_loop_R = [R_bot[23], m1_R, m2_R, R_bot[12], R_bot[13], R_bot[14], R_bot[15], R_bot[16], R_bot[17], R_bot[18], R_bot[19], R_bot[20], R_bot[21], R_bot[22]]
    _build_leg_and_foot_from_loop(bm, leg_loop_L, T, fem, h, b, 1.0)
    _build_leg_and_foot_from_loop(bm, leg_loop_R, T, fem, h, b, -1.0)

    # 4. Dual 3x3 Shoulder Sockets -> 12-Around Arms & 5-Fingered All-Quad Hands
    arm_loop_L = [
        rings[9][4], rings[9][5], rings[9][6], rings[9][7],
        rings[10][7], rings[11][7], rings[12][7],
        rings[12][6], rings[12][5], rings[12][4],
        rings[11][4], rings[10][4],
    ]
    arm_loop_R = [
        rings[9][19], rings[9][18], rings[9][17], rings[9][16],
        rings[10][16], rings[11][16], rings[12][16],
        rings[12][17], rings[12][18], rings[12][19],
        rings[11][19], rings[10][19],
    ]
    _build_arm_and_hand_from_loop(bm, arm_loop_L, T, fem, h, b, 1.0)
    _build_arm_and_hand_from_loop(bm, arm_loop_R, T, fem, h, b, -1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    purge_debug_icospheres()


def compute_human_skeleton_landmarks(T, fem, h, b, heads):
    """Exact 3D joint positions for spine, cranial eye/jaw/brow/ear, limbs, and all 30 finger phalanges."""
    h_sc, chin_z, head_h, _cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    pt = lambda key, s=1.0: Vector((s * T[key][0] * h, T[key][1] * h, T[key][2] * h))

    lm = {
        "hips":        Vector((0.0, 0.004 * h, T["pelvis_z"] * h)),
        "spine":       Vector((0.0, 0.000 * h, T["waist_z"] * h)),
        "chest":       Vector((0.0, -0.008 * h, T["chest_z"] * h)),
        "upper_chest": Vector((0.0, -0.004 * h, T["uchest_z"] * h)),
        "neck":        Vector((0.0, 0.004 * h, T["neck_z"] * h)),
        "head_base":   Vector((0.0, yc, chin_z + 0.04 * head_h)),
        "head_top":    Vector((0.0, yc, chin_z + head_h)),
        "jaw_pivot":   Vector((0.0, yc - 0.008 * h_sc, chin_z + 0.25 * head_h)),
        "jaw_tip":     Vector((0.0, yc - 0.072 * h_sc, chin_z + 0.085 * head_h)),
        "z_eye":       chin_z + (0.455 if fem else 0.452) * head_h,
        "x_eye":       0.0365 * h_sc,
        "y_eye":       yc - 0.078 * h_sc,
        "z_brow":      chin_z + (0.578 if fem else 0.562) * head_h,
        "z_mouth":     chin_z + 0.202 * head_h,
        "h_sc":        h_sc,
        "chin_z":      chin_z,
        "head_h":      head_h,
        "yc":          yc,
    }

    # Compute exact palm/finger transport frame from arm_chain(s=1.0)
    pts_c, _rads_c = arm_chain(T, fem, h, b, 1.0)
    t0 = (pts_c[4] - pts_c[1]).normalized()
    up_v = (Vector((0, 0, 1)) - t0 * t0.z).normalized()
    back_v = up_v.cross(t0).normalized()
    if back_v.y < 0.0:
        back_v = -back_v
    for u in (0.16, 0.27, 0.38, 0.50, 0.62, 0.74, 0.87, 1.00):
        idx_f = u * (len(pts_c) - 1)
        i0 = min(len(pts_c) - 2, int(idx_f))
        tang = (pts_c[min(len(pts_c) - 1, i0 + 2)] - pts_c[max(0, i0 - 1)]).normalized()
        up_v = (up_v - tang * up_v.dot(tang)).normalized()
        back_v = up_v.cross(tang).normalized()
        if back_v.y < 0.0:
            back_v = -back_v
    pron = math.radians(18.0)
    cp_pr, sp_pr = math.cos(pron), math.sin(pron)
    back_eff = back_v * cp_pr + up_v * sp_pr
    up_eff = (up_v * cp_pr - back_v * sp_pr).normalized()

    wr_L = pt("wr", 1.0)
    ha_L = pt("ha", 1.0)
    hs = (0.86 if fem else 1.00) * (h / 1.75)
    h_dir_L = (ha_L - wr_L).normalized()
    rad_dir_L = (-back_eff - h_dir_L * (-back_eff).dot(h_dir_L)).normalized()
    dorsal_dir_L = (up_eff - h_dir_L * up_eff.dot(h_dir_L)).normalized()

    def _palm_c(center_p, rw, rd):
        pts = []
        for m in (10, 11):
            ang = -0.75 * math.pi + 2.0 * math.pi * m / 12.0
            pts.append(center_p + rad_dir_L * (-math.cos(ang) * rw) + dorsal_dir_L * (math.sin(ang) * rd))
        return pts

    th_loop_pts = _palm_c(wr_L, 0.0115 * hs, 0.010 * hs) + _palm_c(wr_L + h_dir_L * (0.024 * hs), 0.020 * hs, 0.0115 * hs) + _palm_c(wr_L + h_dir_L * (0.052 * hs), 0.028 * hs, 0.0105 * hs)
    th_c0_L = sum(th_loop_pts, Vector((0, 0, 0))) / float(len(th_loop_pts))
    th_dir_L = (h_dir_L * 0.62 + rad_dir_L * 0.72 - dorsal_dir_L * 0.30).normalized()
    kn_center_L = wr_L + h_dir_L * (0.078 * hs)
    hw_kn = 0.036 * hs

    for sfx, s in ((".L", 1.0), (".R", -1.0)):
        mir = lambda v: Vector((s * v.x, v.y, v.z))
        lm["eye" + sfx] = Vector((s * lm["x_eye"], lm["y_eye"], lm["z_eye"]))
        lm["brow" + sfx] = Vector((s * lm["x_eye"], lm["y_eye"] - 0.005 * h_sc, lm["z_brow"]))
        lm["ear" + sfx] = Vector((s * 0.088 * h_sc, yc + 0.006 * h_sc, chin_z + 0.42 * head_h))

        lm["clavicle" + sfx] = pt("clav", s)
        lm["shoulder" + sfx] = pt("sh", s)
        lm["elbow" + sfx] = pt("el", s)
        lm["wrist" + sfx] = pt("wr", s)
        lm["hand" + sfx] = pt("ha", s)
        lm["hip" + sfx] = pt("hip", s)
        lm["knee" + sfx] = pt("knee", s)
        lm["ankle" + sfx] = pt("ankle", s)
        lm["foot" + sfx] = pt("foot", s)
        lm["toe" + sfx] = pt("toe", s)
        lm["heel_pivot" + sfx] = Vector((s * T["ankle"][0] * h, (T["ankle"][1] + 0.026) * h, 0.005 * h))

        # Thumb chain: 3 exact phalanges
        th_p0 = mir(th_c0_L)
        th_p1 = mir(th_c0_L + th_dir_L * (0.022 * hs))
        th_p2 = mir(th_c0_L + th_dir_L * (0.044 * hs) - dorsal_dir_L * (0.004 * hs))
        th_p3 = mir(th_c0_L + th_dir_L * (0.062 * hs) - dorsal_dir_L * (0.009 * hs))
        lm["thumb_chain" + sfx] = [th_p0, th_p1, th_p2, th_p3]

        # Index, middle, ring, pinky chains: 3 exact phalanges each
        finger_specs = (
            ("index",  0.76, 0.068,  3.5),
            ("middle", 0.24, 0.075,  0.5),
            ("ring",  -0.26, 0.070, -2.0),
            ("pinky", -0.76, 0.055, -5.0),
        )
        for fn, x_frac, flen, splay_deg in finger_specs:
            f_base = kn_center_L + rad_dir_L * (x_frac * hw_kn) + h_dir_L * (0.005 * hs)
            sp_r = math.radians(splay_deg)
            f_dir = (h_dir_L * math.cos(sp_r) + rad_dir_L * math.sin(sp_r)).normalized()
            pts_f = [mir(f_base)]
            for step_f, curl in ((0.36, 0.004), (0.72, 0.011), (1.00, 0.018)):
                pts_f.append(mir(f_base + f_dir * (flen * step_f * hs) - dorsal_dir_L * (curl * hs)))
            lm[f"{fn}_chain" + sfx] = pts_f

    return lm
