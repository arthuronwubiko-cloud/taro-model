"""Wave-free BVHTree-fitted 3D anime face, sculpted overlapping Subsurf hair, and tailored stand-off clothing layers.
All clothing objects remain strictly separate layers physically floating above (never merged into or shrinkwrapped onto) the skin mesh.
Z up, front faces -Y, character's left side is +X (Blender .L).
"""
import math
import bpy
import bmesh
from mathutils import Vector, Euler
from mathutils.bvhtree import BVHTree

from anime_body_builder import (
    _clamp, _smoothstep, _add_face, _loft_rings,
    head_frame, head_y_offset,
    torso_surface_point, arm_chain, leg_chain,
)


STYLE_MATERIALS = {
    "skin_fem":      {"color": [0.95, 0.77, 0.67], "roughness": 0.46, "metallic": 0.0},
    "skin_male":     {"color": [0.90, 0.71, 0.60], "roughness": 0.50, "metallic": 0.0},
    "hair_fem":      {"color": [0.13, 0.19, 0.42], "roughness": 0.36, "metallic": 0.05},
    "hair_male":     {"color": [0.13, 0.15, 0.21], "roughness": 0.38, "metallic": 0.05},
    "eye_white":     {"color": [0.98, 0.98, 0.99], "roughness": 0.16, "metallic": 0.0},
    "eye_iris_f":    {"color": [0.14, 0.48, 0.90], "roughness": 0.14, "metallic": 0.04},
    "eye_iris_m":    {"color": [0.88, 0.54, 0.14], "roughness": 0.14, "metallic": 0.04},
    "eye_dark":      {"color": [0.071, 0.079, 0.104], "roughness": 0.22, "metallic": 0.0},
    "lip_fem":       {"color": [0.85, 0.45, 0.48], "roughness": 0.34, "metallic": 0.0},
    "lip_male":      {"color": [0.74, 0.49, 0.43], "roughness": 0.44, "metallic": 0.0},
    "cloth_navy":    {"color": [0.12, 0.19, 0.37], "roughness": 0.84, "metallic": 0.0},
    "cloth_ivory":   {"color": [0.93, 0.88, 0.80], "roughness": 0.84, "metallic": 0.0},
    "cloth_crimson": {"color": [0.70, 0.13, 0.20], "roughness": 0.80, "metallic": 0.0},
    "cloth_slate":   {"color": [0.19, 0.26, 0.40], "roughness": 0.84, "metallic": 0.0},
    "cloth_dark":    {"color": [0.10, 0.11, 0.16], "roughness": 0.86, "metallic": 0.0},
    "choker_dark":   {"color": [0.09, 0.08, 0.12], "roughness": 0.82, "metallic": 0.0},
    "leather_dark":  {"color": [0.24, 0.14, 0.105], "roughness": 0.44, "metallic": 0.05},
    "gold_trim":     {"color": [0.94, 0.74, 0.28], "roughness": 0.26, "metallic": 0.88},
    "gem_crimson":   {"color": [0.84, 0.12, 0.24], "roughness": 0.14, "metallic": 0.10},
    "mouth_cavity":  {"color": [0.24, 0.079, 0.104], "roughness": 0.42, "metallic": 0.0},
    "armor_steel":   {"color": [0.70, 0.74, 0.80], "roughness": 0.25, "metallic": 0.88},
    "cloth_tan":     {"color": [0.56, 0.42, 0.28], "roughness": 0.84, "metallic": 0.0},
}

CULTURAL_STYLE_PRESETS = {
    "victorian": {
        "label": "Victorian Trenchcoat",
        "cultures": ["European", "Victorian"],
        "primary_mat": "cloth_slate",
        "trim_mat": "cloth_crimson",
        "accent_mat": "gold_trim",
        "silhouette": "longcoat_lapels",
    },
    "agbada": {
        "label": "Woven Agbada & Fila",
        "cultures": ["Yoruba", "Hausa"],
        "primary_mat": "cloth_navy",
        "trim_mat": "gold_trim",
        "accent_mat": "cloth_ivory",
        "silhouette": "wide_drape_mantle",
    },
    "isiagu": {
        "label": "Isiagu Lion-Head Tunic",
        "cultures": ["Igbo", "Zulu", "Swahili", "Fulani"],
        "primary_mat": "cloth_crimson",
        "trim_mat": "gold_trim",
        "accent_mat": "cloth_dark",
        "silhouette": "stand_collar_tunic",
    },
    "haori": {
        "label": "Silk Haori & Obi",
        "cultures": ["Asian", "Japanese", "Haori"],
        "primary_mat": "cloth_navy",
        "trim_mat": "cloth_crimson",
        "accent_mat": "gold_trim",
        "silhouette": "wide_sleeve_obi",
    },
}


def resolve_style_variant(plan):
    """Normalize cultural/style variant from build plan into canonical preset keys."""
    if not isinstance(plan, dict):
        return "full"
    raw = " ".join(
        str(plan.get(k, "") or "")
        for k in ("style_variant", "full_character_style", "culture", "attire")
    ).lower()
    if "hero" in raw:
        return "hero"
    if any(tok in raw for tok in ("agbada", "babban", "yoruba", "hausa", "fila")):
        return "agbada"
    if any(tok in raw for tok in ("isiagu", "igbo", "nguni", "zulu", "kanzu", "swahili", "fulani")):
        return "isiagu"
    if any(tok in raw for tok in ("haori", "kimono", "silk", "asian", "japanese")):
        return "haori"
    if "victorian" in raw or "european" in raw:
        return "victorian"
    return "full"


def apply_anime_face_normals(body_obj, T, fem, h, heads):
    """Blend anterior face vertex normals toward a soft ellipsoid proxy (HoYoverse/ArcSys cheek shading)."""
    if body_obj is None or not body_obj.data or len(body_obj.data.vertices) == 0:
        return False
    h_sc, chin_z, head_h, _cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    z_nose = chin_z + 0.305 * head_h
    c_face = Vector((0.0, yc + 0.042 * h_sc, chin_z + 0.44 * head_h))
    me = body_obj.data
    try:
        me.use_auto_smooth = True
    except AttributeError:
        pass
    if hasattr(me, "calc_normals"):
        me.calc_normals()
    else:
        me.update()
    v_normals = []
    for v in me.vertices:
        n_orig = v.normal.copy()
        w_y = _smoothstep(-0.014 * h_sc, -0.056 * h_sc, v.co.y - yc)
        w_z = _smoothstep(chin_z + 0.03 * head_h, chin_z + 0.17 * head_h, v.co.z) * (1.0 - _smoothstep(chin_z + 0.66 * head_h, chin_z + 0.88 * head_h, v.co.z))
        w = w_y * w_z
        if w > 0.005:
            dv = v.co - c_face
            n_sph = Vector((dv.x / (0.105 * h_sc), dv.y / (0.115 * h_sc), dv.z / (0.135 * h_sc))).normalized()
            if abs(v.co.x) < 0.015 * h_sc and abs(v.co.z - z_nose) < 0.14 * head_h:
                w *= 0.42
            n_mix = n_orig.lerp(n_sph, 0.78 * w).normalized()
            v_normals.append(n_mix)
        else:
            v_normals.append(n_orig)
    me.normals_split_custom_set_from_vertices(v_normals)
    me.update()
    return True


def _bake_object(obj):
    deps = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    obj.modifiers.clear()
    old = obj.data
    obj.data = new
    for p in new.polygons:
        p.use_smooth = True
    bpy.data.meshes.remove(old, do_unlink=True)


def _new_mesh_obj(name, bm, mat, col, root, solidify=0.0, subdiv=0, bevel=0.0, mat_key=None):
    if bm.faces:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.parent = root
    if mat is not None:
        mesh.materials.append(mat)
    resolved_key = mat_key or (mat.get("style_mat_key") if mat is not None else "") or (mat.name if mat is not None else "")
    if resolved_key:
        obj["style_mat_key"] = str(resolved_key)
    for p in mesh.polygons:
        p.use_smooth = True
    if subdiv > 0:
        ss = obj.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = ss.render_levels = int(subdiv)
    if solidify > 0.0:
        sol = obj.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = solidify
        sol.offset = 1.0
        sol.use_even_offset = False
        sol.use_rim = True
    if bevel > 0.0:
        bv = obj.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 1
        bv.limit_method = "ANGLE"
        bv.use_clamp_overlap = True
    if len(obj.modifiers) > 0:
        _bake_object(obj)
    return obj


def _add_beveled_frame(bm, center, half_w, half_h, depth, rim_w, rot_euler=(0.0, 0.0, 0.0)):
    """Hard-surface beveled octagonal metallic buckle frame (replacing flat oval lumps)."""
    c = Vector(center)
    rot = Euler(rot_euler, "XYZ").to_matrix()
    oct_pts = []
    chamf = 0.28
    # 8-point octagonal outer and inner loops in X-Z local plane
    for rx_s, rz_s in (
        (-1.0 + chamf, -1.0), (1.0 - chamf, -1.0),
        (1.0, -1.0 + chamf),  (1.0, 1.0 - chamf),
        (1.0 - chamf, 1.0),   (-1.0 + chamf, 1.0),
        (-1.0, 1.0 - chamf),  (-1.0, -1.0 + chamf),
    ):
        oct_pts.append((rx_s, rz_s))
    hw_in = max(0.002, half_w - rim_w)
    hh_in = max(0.002, half_h - rim_w)
    loops = []
    for rad_x, rad_z, y_off in (
        (half_w, half_h, 0.0),
        (half_w * 0.96, half_h * 0.96, -depth * 0.72),
        (half_w * 0.88 + hw_in * 0.12, half_h * 0.88 + hh_in * 0.12, -depth),
        (hw_in, hh_in, -depth * 0.75),
        (hw_in, hh_in, 0.0),
    ):
        ring = [bm.verts.new(c + rot @ Vector((px * rad_x, y_off, pz * rad_z))) for px, pz in oct_pts]
        loops.append(ring)
    n = len(oct_pts)
    for i in range(len(loops)):
        i2 = (i + 1) % len(loops)
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((loops[i][k], loops[i][k2], loops[i2][k2], loops[i2][k]))


def _add_faceted_gem(bm, center, rx, ry, rz, sides=6, rot_euler=(0.0, 0.0, 0.0)):
    """Low-poly cut crystal/diamond pendant or brooch gem protruding crisp highlights."""
    c = Vector(center)
    rot = Euler(rot_euler, "XYZ").to_matrix()
    girdle = []
    table = []
    for k in range(sides):
        ang = 2.0 * math.pi * k / sides + math.pi / sides
        gx, gz = math.cos(ang) * rx, math.sin(ang) * rz
        girdle.append(bm.verts.new(c + rot @ Vector((gx, 0.0, gz))))
        table.append(bm.verts.new(c + rot @ Vector((gx * 0.56, -ry, gz * 0.56))))
    back = bm.verts.new(c + rot @ Vector((0.0, ry * 0.45, 0.0)))
    front = bm.verts.new(c + rot @ Vector((0.0, -ry, 0.0)))
    for k in range(sides):
        k2 = (k + 1) % sides
        bm.faces.new((girdle[k], girdle[k2], table[k2], table[k]))
        bm.faces.new((table[k], table[k2], front))
        bm.faces.new((girdle[k2], girdle[k], back))


def _add_box_pouch(bm, center, sx, sy, sz, rot_euler=(0.0, 0.0, 0.0)):
    """Structured beveled hip pouch with folded flap for RPG silhouette asymmetry."""
    c = Vector(center)
    rot = Euler(rot_euler, "XYZ").to_matrix()
    z_levels = (-0.5, -0.35, 0.15, 0.42, 0.5)
    tapers = (0.78, 0.98, 1.0, 1.02, 0.86)
    rings = []
    for zt, sc in zip(z_levels, tapers):
        hx, hy, z = sx * 0.5 * sc, sy * 0.5 * sc, sz * zt
        ring = [
            bm.verts.new(c + rot @ Vector((-hx, -hy, z))),
            bm.verts.new(c + rot @ Vector(( hx, -hy, z))),
            bm.verts.new(c + rot @ Vector(( hx,  hy, z))),
            bm.verts.new(c + rot @ Vector((-hx,  hy, z))),
        ]
        rings.append(ring)
    _loft_rings(bm, rings, flip=False)
    for loop, flip in ((rings[0], True), (rings[-1], False)):
        bm.faces.new(loop[::-1] if flip else loop)


def _add_profile_tube(bm, pts, radii_xy, seg=14, front_hint=Vector((0, -1, 0))):
    n = len(pts)
    rings = []
    prev_side = None
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]) if i == 0 else (pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1])
        t.normalize()
        fb = front_hint - t * front_hint.dot(t)
        if fb.length < 1e-4:
            fb = Vector((1, 0, 0)) - t * t.x
        fb.normalize()
        side = t.cross(fb).normalized()
        if prev_side is not None and side.dot(prev_side) < 0:
            side = -side
        fb = side.cross(t).normalized()
        prev_side = side
        rs, rfb = radii_xy[i]
        rings.append([
            bm.verts.new(p + side * (math.cos(2.0 * math.pi * k / seg) * rs) + fb * (math.sin(2.0 * math.pi * k / seg) * rfb))
            for k in range(seg)
        ])
    _loft_rings(bm, rings, flip=False)
    return rings


# ---------- 1. WAVE-FREE BVH-FITTED 3D ANIME FACE ----------
def _solve_linear(A, b):
    n = len(b)
    M = [A[i][:] + [b[i]] for i in range(n)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(M[r][col]))
        M[col], M[piv] = M[piv], M[col]
        if abs(M[col][col]) < 1e-12:
            continue
        for r in range(col + 1, n):
            f = M[r][col] / M[col][col]
            for c in range(col, n + 1):
                M[r][c] -= f * M[col][c]
    x = [0.0] * n
    for i in range(n - 1, -1, -1):
        denom = M[i][i] if abs(M[i][i]) > 1e-12 else 1.0
        x[i] = (M[i][n] - sum(M[i][j] * x[j] for j in range(i + 1, n))) / denom
    return x


def _fit_poly2_surface(bvh, x0, z0, hx, hz):
    """Fit smooth degree-2 polynomial y(dx, dz) to anterior skin rays so face patches have zero waviness."""
    samples = []
    for ix in range(7):
        dx = -1.0 + 2.0 * (ix / 6.0)
        for iz in range(7):
            dz = -1.0 + 2.0 * (iz / 6.0)
            origin = Vector((x0 + dx * hx, -0.45, z0 + dz * hz))
            loc, _nrm, _idx, _dist = bvh.ray_cast(origin, Vector((0.0, 1.0, 0.0)), 0.80)
            if loc is not None and loc.y < 0.05:
                samples.append((dx, dz, loc.y))
    if len(samples) < 6:
        loc, _nrm, _idx, _dist = bvh.ray_cast(Vector((x0, -0.45, z0)), Vector((0.0, 1.0, 0.0)), 0.80)
        y_base = loc.y if loc is not None else -0.09
        return lambda x, z, bias=0.0: Vector((x, y_base - bias, z))

    ATA = [[0.0] * 6 for _ in range(6)]
    ATb = [0.0] * 6
    for dx, dz, y_val in samples:
        row = [1.0, dx, dz, dx * dx, dx * dz, dz * dz]
        for r in range(6):
            ATb[r] += row[r] * y_val
            for c in range(6):
                ATA[r][c] += row[r] * row[c]
    for d in range(6):
        ATA[d][d] += 1e-5
    coeffs = _solve_linear(ATA, ATb)

    def _eval(x, z, bias=0.0):
        dx = (x - x0) / max(hx, 1e-5)
        dz = (z - z0) / max(hz, 1e-5)
        y = (
            coeffs[0]
            + coeffs[1] * dx
            + coeffs[2] * dz
            + coeffs[3] * dx * dx
            + coeffs[4] * dx * dz
            + coeffs[5] * dz * dz
        )
        return Vector((x, y - bias, z))

    return _eval


def _add_fitted_oval(bm, surf_fn, xc, zc, rx, rz, bias, nu=6, nv=8, arch_upper=0.0, flat_top=0.0):
    grid = []
    for iu in range(nu):
        su = -1.0 + 2.0 * (iu / (nu - 1))
        row = []
        for iv in range(nv):
            sv = -1.0 + 2.0 * (iv / (nv - 1))
            r_box = max(abs(su), abs(sv))
            d_circ = math.hypot(su, sv)
            sc = (r_box / d_circ) if d_circ > 1e-6 else 1.0
            sx, sz = su * sc, sv * sc
            x = xc + sx * rx
            z_off = sz * rz
            if flat_top > 0.0 and sz > 0.0:
                z_off *= (1.0 - flat_top * (1.0 - sx * sx))
            if arch_upper != 0.0:
                z_off += arch_upper * (1.0 - sx * sx) * max(0.0, sz)
            row.append(bm.verts.new(surf_fn(x, zc + z_off, bias)))
        grid.append(row)
    for iu in range(nu - 1):
        for iv in range(nv - 1):
            bm.faces.new((grid[iu][iv], grid[iu + 1][iv], grid[iu + 1][iv + 1], grid[iu][iv + 1]))


def _add_fitted_iris_patch(bm, uv_layer, surf_fn, xc, zc, rx, rz, bias, h_sc, nu=7, nv=8):
    """Build single combined jewel iris oval with subtle concave parallax dish & analytical disc UV [0.015, 0.235]^2."""
    grid = []
    uv_coords = []
    for iu in range(nu):
        su = -1.0 + 2.0 * (iu / (nu - 1))
        row = []
        uv_row = []
        for iv in range(nv):
            sv = -1.0 + 2.0 * (iv / (nv - 1))
            r_box = max(abs(su), abs(sv))
            d_circ = math.hypot(su, sv)
            sc = (r_box / d_circ) if d_circ > 1e-6 else 1.0
            sx, sz = su * sc, sv * sc
            # Concave -0.35mm optical dish depth toward pupil center while preserving >1mm sclera clearance
            r2 = min(1.0, sx * sx + sz * sz)
            dish = -0.00035 * h_sc * (1.0 - r2)
            row.append(bm.verts.new(surf_fn(xc + sx * rx, zc + sz * rz, bias + dish)))
            u = 0.125 + 0.110 * sx
            v = 0.125 + 0.110 * sz
            uv_row.append((u, v))
        grid.append(row)
        uv_coords.append(uv_row)
    for iu in range(nu - 1):
        for iv in range(nv - 1):
            f = bm.faces.new((grid[iu][iv], grid[iu + 1][iv], grid[iu + 1][iv + 1], grid[iu][iv + 1]))
            pts_uv = (
                uv_coords[iu][iv],
                uv_coords[iu + 1][iv],
                uv_coords[iu + 1][iv + 1],
                uv_coords[iu][iv + 1],
            )
            for loop, uv in zip(f.loops, pts_uv):
                loop[uv_layer].uv = uv


def _add_fitted_ribbon(bm, pts_xz, widths, surf_fn, bias, depth=0.0012):
    rows = []
    n = len(pts_xz)
    for i in range(n):
        x, z = pts_xz[i]
        dx, dz = (pts_xz[1][0] - pts_xz[0][0], pts_xz[1][1] - pts_xz[0][1]) if i == 0 else \
                 (pts_xz[-1][0] - pts_xz[-2][0], pts_xz[-1][1] - pts_xz[-2][1]) if i == n - 1 else \
                 (pts_xz[i + 1][0] - pts_xz[i - 1][0], pts_xz[i + 1][1] - pts_xz[i - 1][1])
        ll = max(math.hypot(dx, dz), 1e-6)
        nx, nz = -dz / ll, dx / ll
        hw = widths[i] * 0.5
        p_bot = surf_fn(x - nx * hw, z - nz * hw, bias * 0.85)
        p_mid = surf_fn(x, z, bias + depth)
        p_top = surf_fn(x + nx * hw, z + nz * hw, bias * 0.85)
        rows.append([bm.verts.new(p_bot), bm.verts.new(p_mid), bm.verts.new(p_top)])
    for i in range(n - 1):
        bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
        bm.faces.new((rows[i][1], rows[i + 1][1], rows[i + 1][2], rows[i][2]))


def _build_face_parts(body_obj, T, fem, h, heads, col, root, mats):
    h_sc, chin_z, head_h, _cz = head_frame(T, fem, h, heads)
    verts = [v.co.copy() for v in body_obj.data.vertices]
    polys = [list(p.vertices) for p in body_obj.data.polygons]
    bvh = BVHTree.FromPolygons(verts, polys)

    z_eye = chin_z + (0.455 if fem else 0.452) * head_h
    x_eye = 0.0365 * h_sc
    z_mouth = chin_z + 0.202 * head_h

    bm_white = bmesh.new()
    bm_iris = bmesh.new()
    iris_uv = bm_iris.loops.layers.uv.new("UVMap")
    bm_dark = bmesh.new()
    bm_lips = bmesh.new()
    bm_cavity = bmesh.new()

    for s in (1.0, -1.0):
        xc = s * x_eye
        surf_eye = _fit_poly2_surface(bvh, xc, z_eye, 0.030 * h_sc, 0.030 * h_sc)
        surf_brow = _fit_poly2_surface(bvh, xc, chin_z + 0.578 * head_h, 0.030 * h_sc, 0.018 * h_sc)

        ew = (0.0208 if fem else 0.0192) * h_sc
        eh = (0.0148 if fem else 0.0110) * h_sc

        # 1. Almond sclera patch hooded under upper lash
        _add_fitted_oval(
            bm_white, surf_eye, xc, z_eye, ew, eh, bias=0.0007 * h_sc,
            nu=7, nv=8, flat_top=0.18, arch_upper=0.0012 * h_sc,
        )

        # 2. Combined analytical-UV parallax jewel iris
        ir_w = 0.0114 * h_sc
        ir_h = (0.0132 if fem else 0.0108) * h_sc
        ix_c = xc - s * 0.0012 * h_sc
        iz_c = z_eye - 0.0005 * h_sc
        _add_fitted_iris_patch(bm_iris, iris_uv, surf_eye, ix_c, iz_c, ir_w, ir_h, bias=0.0016 * h_sc, h_sc=h_sc, nu=7, nv=8)

        # 3. Bold 16-pt winged upper eyelash arch + outer corner lash spikes + double-eyelid crease + lower lash accent
        up_pts, up_w = [], []
        for i in range(16):
            t = i / 15.0
            ang = math.pi * (1.0 - t)
            wing_x = (0.0066 if fem else 0.0034) * h_sc * max(0.0, t - 0.72) * 3.6
            wing_z = (0.0028 if fem else 0.0015) * h_sc * max(0.0, t - 0.76) * 4.2
            xp = xc + s * (-math.cos(ang) * ew * 1.12 + wing_x)
            zp = z_eye + math.sin(ang) * eh * (0.94 if t < 0.86 else 0.72) + wing_z
            up_pts.append((xp, zp))
            up_w.append(((0.0042 if fem else 0.0033) * (0.35 + 0.78 * math.sin(math.pi * (t ** 0.90)))) * h_sc)
        if s < 0:
            up_pts, up_w = up_pts[::-1], up_w[::-1]
        _add_fitted_ribbon(bm_dark, up_pts, up_w, surf_eye, bias=0.0022 * h_sc, depth=0.0014 * h_sc)

        # Individual outer corner lash flicks for close-up anime definition
        for l_idx, (tx, tz, ldx, ldz) in enumerate(((0.88, 0.42, 0.0046, 0.0032), (0.97, 0.16, 0.0056, 0.0018))):
            xb0 = xc + s * ew * tx
            zb0 = z_eye + eh * tz
            f_pts = [(xb0, zb0), (xb0 + s * ldx * 0.55 * h_sc, zb0 + ldz * 0.55 * h_sc), (xb0 + s * ldx * h_sc, zb0 + ldz * h_sc)]
            f_w = [0.0016 * h_sc, 0.0011 * h_sc, 0.0003 * h_sc]
            if s < 0:
                f_pts, f_w = f_pts[::-1], f_w[::-1]
            _add_fitted_ribbon(bm_dark, f_pts, f_w, surf_eye, bias=0.0021 * h_sc, depth=0.0010 * h_sc)

        # Expressive double-eyelid crease floating just above upper lash
        cr_pts, cr_w = [], []
        for i in range(10):
            t = i / 9.0
            ang = math.pi * (0.92 - 0.84 * t)
            xp = xc + s * (-math.cos(ang) * ew * 1.04)
            zp = z_eye + math.sin(ang) * eh * 1.24 + 0.0026 * h_sc
            cr_pts.append((xp, zp))
            cr_w.append(0.00085 * h_sc * (0.4 + 0.6 * math.sin(math.pi * t)))
        if s < 0:
            cr_pts, cr_w = cr_pts[::-1], cr_w[::-1]
        _add_fitted_ribbon(bm_dark, cr_pts, cr_w, surf_eye, bias=0.0013 * h_sc, depth=0.0006 * h_sc)

        low_pts, low_w = [], []
        for i in range(9):
            t = i / 8.0
            xp = xc + s * (-0.72 + 1.48 * t) * ew
            zp = z_eye - eh * (0.86 + 0.22 * math.sin(math.pi * t))
            low_pts.append((xp, zp))
            low_w.append(0.0012 * h_sc * (0.4 + 0.6 * math.sin(math.pi * t)))
        if s < 0:
            low_pts, low_w = low_pts[::-1], low_w[::-1]
        _add_fitted_ribbon(bm_dark, low_pts, low_w, surf_eye, bias=0.0017 * h_sc, depth=0.0007 * h_sc)

        # 5. Smooth 12-pt arched Bezier eyebrow
        brow_pts, brow_w = [], []
        z_br = chin_z + (0.578 if fem else 0.562) * head_h
        for i in range(12):
            t = i / 11.0
            xp = xc + s * (-0.98 + 2.02 * t) * ew
            zp = z_br + (0.0052 if fem else 0.0032) * h_sc * math.sin(math.pi * (t ** 0.85))
            brow_pts.append((xp, zp))
            brow_w.append(((0.0022 if fem else 0.0036) * (1.0 - 0.55 * t)) * h_sc)
        if s < 0:
            brow_pts, brow_w = brow_pts[::-1], brow_w[::-1]
        _add_fitted_ribbon(bm_dark, brow_pts, brow_w, surf_brow, bias=0.0014 * h_sc, depth=0.0009 * h_sc)

    # 6. Sculpted cupid's-bow lips, natural smile line & recessed oral cavity behind lip seam
    surf_mouth = _fit_poly2_surface(bvh, 0.0, z_mouth, 0.028 * h_sc, 0.020 * h_sc)
    hw_m = (0.0155 if fem else 0.0168) * h_sc
    _add_fitted_oval(bm_cavity, surf_mouth, 0.0, z_mouth - 0.0006 * h_sc, hw_m * 0.78, 0.0042 * h_sc, bias=0.00015 * h_sc, nu=6, nv=5)

    m_pts, m_w = [], []
    for i in range(13):
        t = -1.0 + 2.0 * (i / 12.0)
        xp = t * hw_m
        zp = z_mouth + 0.0026 * h_sc * (t * t) - (0.0006 * h_sc * (1.0 - abs(t)) if abs(t) < 0.35 else 0.0)
        m_pts.append((xp, zp))
        m_w.append(0.0011 * h_sc * (0.45 + 0.65 * (1.0 - t * t)))
    _add_fitted_ribbon(bm_dark, m_pts, m_w, surf_mouth, bias=0.0012 * h_sc, depth=0.0005 * h_sc)
    _add_fitted_oval(bm_lips, surf_mouth, 0.0, z_mouth - 0.0022 * h_sc, hw_m * 0.72, 0.0028 * h_sc, bias=0.00085 * h_sc, nu=5, nv=6)
    if fem:
        _add_fitted_oval(bm_lips, surf_mouth, 0.0, z_mouth + 0.0016 * h_sc, hw_m * 0.66, 0.0020 * h_sc, bias=0.00075 * h_sc, nu=5, nv=4)

    iris_mat = mats["eye_iris_f" if fem else "eye_iris_m"]
    lip_mat = mats["lip_fem" if fem else "lip_male"]
    white_obj = _new_mesh_obj("face_eye_white", bm_white, mats["eye_white"], col, root, subdiv=1)
    iris_obj = _new_mesh_obj("face_eye_iris", bm_iris, iris_mat, col, root, subdiv=1)
    iris_obj["custom_iris_uv"] = True
    dark_obj = _new_mesh_obj("face_eye_dark", bm_dark, mats["eye_dark"], col, root, subdiv=1)
    lip_obj = _new_mesh_obj("face_lips", bm_lips, lip_mat, col, root, subdiv=1)
    cav_obj = _new_mesh_obj("face_mouth_cavity", bm_cavity, mats["mouth_cavity"], col, root, subdiv=1)
    return [white_obj, iris_obj, dark_obj, lip_obj, cav_obj]


# ---------- 2. ORGANIC SCULPTED OVERLAPPING SUBSURF HAIR ----------
def _add_hair_ribbon(bm, pts, widths, depths, front_hint=Vector((0, -1, 0))):
    """Create a 6-sided creased-ridge diamond ribbon clump smoothed cleanly via Catmull-Clark SUBSURF."""
    n = len(pts)
    rings = []
    prev_side = None
    for i in range(n):
        p = pts[i]
        t = (pts[1] - pts[0]) if i == 0 else (pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1])
        t.normalize()
        fb = front_hint - t * front_hint.dot(t)
        if fb.length < 1e-4:
            fb = Vector((1, 0, 0)) - t * t.x
        fb.normalize()
        side = t.cross(fb).normalized()
        if prev_side is not None and side.dot(prev_side) < 0:
            side = -side
        fb = side.cross(t).normalized()
        prev_side = side
        w, d = widths[i], depths[i]
        ring_coords = [
            p + fb * (d * 1.28),
            p + side * (w * 0.90) + fb * (d * 0.18),
            p + side * (w * 0.62) - fb * (d * 0.30),
            p - fb * (d * 0.65),
            p - side * (w * 0.62) - fb * (d * 0.30),
            p - side * (w * 0.90) + fb * (d * 0.18),
        ]
        rings.append([bm.verts.new(c) for c in ring_coords])
    _loft_rings(bm, rings, flip=False)
    for loop, flip in ((rings[0], True), (rings[-1], False)):
        c = sum((v.co for v in loop), Vector((0, 0, 0))) / 6.0
        vc = bm.verts.new(c)
        for k in range(6):
            k2 = (k + 1) % 6
            bm.faces.new((loop[k2], loop[k], vc) if flip else (loop[k], loop[k2], vc))


def _build_hair(T, fem, h, heads, col, root, mats):
    h_sc, chin_z, head_h, cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    rx = (0.095 if fem else 0.099) * h_sc
    ry = (0.102 if fem else 0.106) * h_sc
    rz = head_h * 0.565

    bm = bmesh.new()

    # 1. Raised anterior cranial hair cap (hidden cleanly behind bangs -> zero forehead shelf band)
    n_lat, n_lon = 8, 18
    cap_rings = []
    for i in range(n_lat):
        t = i / (n_lat - 1)
        ring = []
        for k in range(n_lon):
            th = 2.0 * math.pi * k / n_lon
            cx, sy = math.cos(th), math.sin(th)
            front_mask = _smoothstep(-0.15, -0.75, sy)
            back_mask = _smoothstep(-0.10, 0.65, sy)
            phi_lo = -0.44 + (0.68 - 0.22 * (cx * cx)) * front_mask - 0.22 * back_mask
            phi = phi_lo + t * (math.pi * 0.5 - 0.02 - phi_lo)
            sp, cp = math.sin(phi), math.cos(phi)
            z_lift = 0.008 * h_sc + 0.015 * h_sc * max(0.0, -sy) * (1.0 - t)
            r_tuck = 1.0 - 0.12 * _smoothstep(-0.28, -0.60, phi) if phi < -0.28 else 1.0
            r_boost = (1.05 + 0.05 * (1.0 - t)) * r_tuck
            ring.append(bm.verts.new((cp * cx * rx * r_boost, yc + cp * sy * ry * r_boost + 0.006 * h_sc, cz + sp * rz + z_lift)))
        cap_rings.append(ring)
    _loft_rings(bm, cap_rings, flip=False)
    top_center = sum((v.co for v in cap_rings[-1]), Vector((0, 0, 0))) / n_lon
    vt = bm.verts.new(top_center)
    for k in range(n_lon):
        bm.faces.new((cap_rings[-1][k], cap_rings[-1][(k + 1) % n_lon], vt))

    # 2. Asymmetric S-wave off-center parted bangs (framing brows without occluding irises) + wispy flyaway strands
    x_part = (0.022 if fem else -0.018) * h_sc
    bang_specs = [
        (-0.74, -0.028, 0.92, 1.32),
        (-0.46, -0.024, 0.80, 1.48),
        (-0.22, -0.014, 0.62, 1.20),
        ( 0.02, -0.022, 0.72, 1.42),
        ( 0.28,  0.016, 0.66, 1.34),
        ( 0.52,  0.026, 0.82, 1.38),
        ( 0.78,  0.030, 0.94, 1.18),
    ]
    for ang, sweep, dip, wmul in bang_specs:
        sa, ca = math.sin(ang), math.cos(ang)
        p0 = Vector((x_part * 0.65 + sa * rx * 0.24, yc - ca * ry * 0.26, cz + rz * 0.96))
        p1 = Vector((sa * rx * 0.86 + sweep * 0.30 * h_sc, yc - ca * ry * 0.97, cz + rz * 0.66))
        p2 = Vector((sa * rx * 1.03 + sweep * 0.84 * h_sc, yc - ca * ry * 1.10, cz + rz * 0.32))
        p3 = Vector((sa * rx * 0.96 + sweep * 1.14 * h_sc, yc - ca * ry * 0.99, cz + rz * (0.28 - 0.50 * dip)))
        w = (0.023 if fem else 0.020) * wmul * h_sc
        _add_hair_ribbon(bm, [p0, p1, p2, p3], [w * 0.74, w, w * 0.68, w * 0.08], [w * 0.24, w * 0.38, w * 0.26, w * 0.06], front_hint=Vector((0, -1, 0)))

    # Crown flyaway sprig (ahoge) + companion wisp for handcrafted anime character silhouette
    ah_s = 1.0 if fem else -1.0
    p_a0 = Vector((x_part * 0.4, yc - 0.008 * h_sc, cz + rz * 0.99))
    p_a1 = Vector((ah_s * 0.018 * h_sc, yc - 0.002 * h_sc, cz + rz * 1.18))
    p_a2 = Vector((ah_s * 0.056 * h_sc, yc + 0.012 * h_sc, cz + rz * 1.24))
    p_a3 = Vector((ah_s * 0.088 * h_sc, yc + 0.024 * h_sc, cz + rz * 1.10))
    _add_hair_ribbon(bm, [p_a0, p_a1, p_a2, p_a3], [0.008 * h_sc, 0.011 * h_sc, 0.007 * h_sc, 0.0015 * h_sc], [0.004 * h_sc, 0.005 * h_sc, 0.003 * h_sc, 0.001 * h_sc], front_hint=Vector((0, -1, 0)))

    # 3. Sleek cheek-hugging side framing locks (staggered lengths & slight inward S-curl)
    for s in (1.0, -1.0):
        for y_k, l_mul, w_mul in ((0.40, 1.04 if s > 0 else 0.96, 1.15), (0.14, 0.84, 1.08), (-0.12, 0.68, 1.02)):
            lock_len = (0.21 if fem else 0.092) * l_mul * h_sc
            p0 = Vector((s * rx * 0.88, yc - ry * y_k, cz + rz * 0.50))
            p1 = Vector((s * rx * 1.04, yc - ry * (y_k + 0.08), cz + rz * 0.04))
            p2 = Vector((s * rx * 0.97, yc - ry * (y_k + 0.16), cz - rz * 0.42 - lock_len * 0.46))
            p3 = Vector((s * rx * 0.83, yc - ry * (y_k + 0.22), cz - rz * 0.46 - lock_len))
            w = (0.023 if fem else 0.019) * w_mul * h_sc
            _add_hair_ribbon(bm, [p0, p1, p2, p3], [w * 0.78, w, w * 0.68, w * 0.08], [w * 0.34, w * 0.40, w * 0.28, w * 0.06], front_hint=Vector((0, -1, 0)))

    # 4. Cohesive back hair canopy + staggered sculpted outer clumps
    if fem:
        sheet_in, sheet_out = [], []
        n_sr, n_sc = 6, 15
        for ir in range(n_sr):
            u = ir / (n_sr - 1)
            row_in, row_out = [], []
            thick = (0.002 + 0.012 * math.sin(math.pi * (u ** 0.72))) * h_sc
            for ic in range(n_sc):
                tc = -1.0 + 2.0 * (ic / (n_sc - 1))
                ang = tc * 1.22
                sa, ca = math.sin(ang), math.cos(ang)
                w_wave = 0.007 * h_sc * math.cos(tc * math.pi * 3.5) * u
                spread = 0.96 + 0.30 * (u ** 0.75) - 0.10 * (u ** 2.2)
                hemi_dip = (0.34 - 0.065 * abs(tc) + 0.016 * math.cos(tc * math.pi * 3.0)) * h_sc
                px = sa * rx * spread
                py = yc + ca * ry * (0.94 + 0.34 * (u ** 0.8)) + 0.015 * h_sc + w_wave
                pz = cz + rz * 0.52 - u * (rz * 0.52 + hemi_dip)
                if u > 0.22:
                    zn_h = _clamp(pz / h, 0.65, 0.86)
                    th_h = math.atan2(max(0.04, py), px)
                    b_ref = torso_surface_point(zn_h, th_h, True, h, 1.0, 1.0, extra_offset=0.036, bridge=True)
                    py = max(py, b_ref.y + 0.008)
                t_edge = 1.0 - 0.55 * (abs(tc) ** 4.0)
                row_in.append(bm.verts.new((px, py, pz)))
                row_out.append(bm.verts.new((px, py + thick * t_edge, pz)))
            sheet_in.append(row_in)
            sheet_out.append(row_out)

        for ir in range(n_sr - 1):
            for ic in range(n_sc - 1):
                bm.faces.new((sheet_out[ir][ic], sheet_out[ir][ic + 1], sheet_out[ir + 1][ic + 1], sheet_out[ir + 1][ic]))
                bm.faces.new((sheet_in[ir][ic + 1], sheet_in[ir][ic], sheet_in[ir + 1][ic], sheet_in[ir + 1][ic + 1]))
        for ic in range(n_sc - 1):
            bm.faces.new((sheet_in[0][ic], sheet_in[0][ic + 1], sheet_out[0][ic + 1], sheet_out[0][ic]))
            bm.faces.new((sheet_out[-1][ic], sheet_out[-1][ic + 1], sheet_in[-1][ic + 1], sheet_in[-1][ic]))
        for ir in range(n_sr - 1):
            bm.faces.new((sheet_in[ir][0], sheet_out[ir][0], sheet_out[ir + 1][0], sheet_in[ir + 1][0]))
            bm.faces.new((sheet_out[ir][-1], sheet_in[ir][-1], sheet_in[ir + 1][-1], sheet_out[ir + 1][-1]))

        # 5 staggered layered back S-wave locks breaking silhouette symmetry cleanly
        back_locks = ((-0.88, -0.015), (-0.42, 0.012), (0.04, 0.022), (0.46, 0.005), (0.90, -0.018))
        for idx, (ang, d_extra) in enumerate(back_locks):
            sa, ca = math.sin(ang), math.cos(ang)
            drop = (0.35 - 0.03 * abs(ang) + d_extra) * h_sc
            y_push = (0.068 if abs(ang) < 0.5 else 0.058) * h_sc
            sway = (0.010 if idx % 2 == 0 else -0.008) * h_sc
            p0 = Vector((sa * rx * 0.66, yc + ca * ry * 0.72, cz + rz * 0.36))
            p1 = Vector((sa * rx * 1.12 + sway * 0.4, yc + ca * ry * 1.14 + 0.024 * h_sc, cz - rz * 0.02))
            p2 = Vector((sa * rx * 1.26 + sway, yc + ca * ry * 1.24 + y_push, cz - drop * 0.52))
            p3 = Vector((sa * rx * 1.12 - sway * 0.3, yc + ca * ry * 1.16 + y_push + 0.008 * h_sc, cz - drop))
            for pt_h in (p2, p3):
                zn_h = _clamp(pt_h.z / h, 0.64, 0.86)
                th_h = math.atan2(max(0.04, pt_h.y), pt_h.x)
                b_ref = torso_surface_point(zn_h, th_h, True, h, 1.0, 1.0, extra_offset=0.048, bridge=True)
                pt_h.y = max(pt_h.y, b_ref.y + 0.016)
            w = (0.048 if abs(ang) < 0.5 else 0.042) * h_sc
            _add_hair_ribbon(bm, [p0, p1, p2, p3], [w * 0.82, w * 1.06, w * 0.82, w * 0.12], [w * 0.16, w * 0.22, w * 0.15, w * 0.05], front_hint=Vector((0, 1, 0)))
    else:
        back_angs = [-1.18, -0.82, -0.48, -0.14, 0.18, 0.52, 0.86, 1.18]
        for idx, ang in enumerate(back_angs):
            sa, ca = math.sin(ang), math.cos(ang)
            s_drop = rz * (0.94 + (0.14 if idx % 2 == 0 else -0.04))
            y_push = (0.028 if idx % 2 == 0 else 0.018) * h_sc
            p0 = Vector((sa * rx * 0.62, yc + ca * ry * 0.64, cz + rz * 0.44))
            p1 = Vector((sa * rx * 1.06, yc + ca * ry * 1.06 + y_push * 0.5, cz + rz * 0.04))
            p2 = Vector((sa * rx * 1.00, yc + ca * ry * 1.00 + y_push, cz - rz * 0.56))
            p3 = Vector((sa * rx * 0.80, yc + ca * ry * 0.88 + y_push * 1.1, cz - s_drop))
            for pt_h in (p2, p3):
                zn_h = _clamp(pt_h.z / h, 0.74, 0.86)
                th_h = math.atan2(max(0.04, pt_h.y), pt_h.x)
                b_ref = torso_surface_point(zn_h, th_h, False, h, 1.0, 1.0, extra_offset=0.030, bridge=True)
                pt_h.y = max(pt_h.y, b_ref.y + 0.008)
            w = 0.038 * h_sc
            _add_hair_ribbon(bm, [p0, p1, p2, p3], [w * 0.78, w, w * 0.72, w * 0.12], [w * 0.18, w * 0.24, w * 0.16, w * 0.05], front_hint=Vector((0, 1, 0)))

    return [_new_mesh_obj("hair_main", bm, mats["hair_fem" if fem else "hair_male"], col, root, subdiv=1)]


# ---------- 3. TRUE STAND-OFF ARCHITECTURAL CLOTHING LAYERS ABOVE SKIN ----------
def _build_body_bvhs(body_obj, h):
    """Build core (torso/legs without lowered arms/hands) and full BVHTrees for clean pre-solidify standoff."""
    verts = [v.co.copy() for v in body_obj.data.vertices]
    all_polys = []
    core_polys = []
    for p in body_obj.data.polygons:
        vs = list(p.vertices)
        all_polys.append(vs)
        cx = sum(verts[i].x for i in vs) / len(vs)
        cz = sum(verts[i].z for i in vs) / len(vs)
        if not (abs(cx) > 0.135 * h and cz < 0.64 * h):
            core_polys.append(vs)
    return BVHTree.FromPolygons(verts, core_polys), BVHTree.FromPolygons(verts, all_polys)


def _push_bmesh_standoff(bm, bvh, min_gap):
    """Push any garment control-cage vertex closer than min_gap outward BEFORE Subsurf/Solidify."""
    if min_gap <= 0.0:
        return 0
    pushed = 0
    for v in bm.verts:
        loc, nrm, _idx, dist = bvh.find_nearest(v.co)
        if loc is None or dist is None:
            continue
        delta = v.co - loc
        signed_d = dist if delta.dot(nrm) >= 0.0 else -dist
        if signed_d < min_gap:
            v.co = loc + nrm * min_gap
            pushed += 1
    return pushed


def _build_torso_garment(bm, z_lo, z_hi, fem, h, b, cm, off_lo, off_hi,
                         bridge=True, z_hi_fn=None, z_lo_fn=None, n_rings=10, seg=24,
                         underbust_bridge=False, cup_bust=False, fold_amp=0.0, fold_z=0.625):
    """Build a structured stand-off torso shell with independent offset taper, cupped bust, and waist gather folds."""
    rings = []
    for i in range(n_rings):
        u = i / (n_rings - 1)
        off = off_lo + (off_hi - off_lo) * u
        ring = []
        for k in range(seg):
            th = 2.0 * math.pi * k / seg
            z0 = z_lo_fn(th) if z_lo_fn else z_lo
            z1 = z_hi_fn(th) if z_hi_fn else z_hi
            zn = _clamp(z0 + u * (z1 - z0), 0.466, 0.870)
            fold = fold_amp * math.exp(-(((zn - fold_z) / 0.026) ** 2)) * (0.55 * math.cos(14.0 * th) + 0.45 * math.sin(22.0 * th + u * 2.1)) if fold_amp > 0.0 else 0.0
            pt = torso_surface_point(zn, th, fem, h, b, cm, extra_offset=off + fold, bridge=bridge, cup_bust=cup_bust)
            if underbust_bridge and not cup_bust and fem and 0.618 <= zn <= 0.724 and math.sin(th) < -0.02:
                w_ub = _smoothstep(-0.02, -0.48, math.sin(th))
                tw = (zn - 0.618) / (0.724 - 0.618)
                p_w = torso_surface_point(0.618, th, True, h, b, cm, extra_offset=off_lo, bridge=True)
                p_b = torso_surface_point(0.724, th, True, h, b, cm, extra_offset=off_hi, bridge=True)
                y_chord = p_w.y + tw * (p_b.y - p_w.y)
                pt.y = pt.y * (1.0 - w_ub) + min(pt.y, y_chord) * w_ub
            ring.append(bm.verts.new(pt))
        rings.append(ring)
    _loft_rings(bm, rings, flip=False)


def _build_open_coat_with_lapels(bm, z_lo, z_hi, fem, h, b, cm, half_gap_fn, off_lo, off_hi,
                                 lapel_from_u=0.45, lapel_fold_m=0.014, n_rings=10, seg_u=18):
    """Build an open-front outer coat/bolero with true 3D folded outward lapels standing cleanly above inner layers."""
    rows = []
    for i in range(n_rings):
        u = i / (n_rings - 1)
        zn = _clamp(z_lo + u * (z_hi - z_lo), 0.470, 0.872)
        gap = max(0.06, half_gap_fn(u))
        off = off_lo + (off_hi - off_lo) * (1.0 - (1.0 - u) ** 1.4) if off_lo < off_hi else off_lo + (off_hi - off_lo) * u
        th_start = -math.pi * 0.5 + gap
        th_end = 1.5 * math.pi - gap

        lap = lapel_fold_m * _smoothstep(lapel_from_u, min(0.95, lapel_from_u + 0.35), u) * (1.0 - 0.3 * _smoothstep(0.88, 1.0, u))
        row = []
        p_s = torso_surface_point(zn, th_start, fem, h, b, cm, extra_offset=off, bridge=True)
        row.append(bm.verts.new(p_s + Vector((lap * 0.90, -lap * 0.55, 0.0))))
        for k in range(seg_u):
            th = th_start + (k / (seg_u - 1)) * (th_end - th_start)
            row.append(bm.verts.new(torso_surface_point(zn, th, fem, h, b, cm, extra_offset=off, bridge=True)))
        p_e = torso_surface_point(zn, th_end, fem, h, b, cm, extra_offset=off, bridge=True)
        row.append(bm.verts.new(p_e + Vector((-lap * 0.90, -lap * 0.55, 0.0))))
        rows.append(row)

    for i in range(n_rings - 1):
        for k in range(len(rows[i]) - 1):
            bm.faces.new((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]))


def _build_tailored_male_trousers(bm, T, h, b, cm):
    """Build bifurcated relaxed-fit all-quad trousers ending cleanly tucked inside upper boot shafts."""
    pts_c, rads_c = leg_chain(T, False, h, b, 1.0)
    seg_w = 20

    waist_zns = [0.476, 0.516, 0.558, 0.602]
    torso_rings = []
    for zi, zn in enumerate(waist_zns):
        off = 0.0185 - 0.0045 * (zi / 3.0)
        row = []
        for k in range(seg_w):
            th = -math.pi * 0.5 + 2.0 * math.pi * (k + 0.5) / seg_w
            pt = torso_surface_point(zn, th, False, h, b, cm, extra_offset=off, bridge=True)
            row.append(bm.verts.new(pt))
        torso_rings.append(row)
    _loft_rings(bm, torso_rings, flip=False)

    R_bot = torso_rings[0]
    m1_L = bm.verts.new((0.016 * h * b, -0.024 * h, 0.436 * h))
    m1_R = bm.verts.new((-0.016 * h * b, -0.024 * h, 0.436 * h))
    m2_L = bm.verts.new((0.016 * h * b,  0.026 * h, 0.438 * h))
    m2_R = bm.verts.new((-0.016 * h * b,  0.026 * h, 0.438 * h))
    _add_face(bm, (R_bot[19], m1_R, m1_L, R_bot[0]))
    _add_face(bm, (m1_R, m2_R, m2_L, m1_L))
    _add_face(bm, (m2_R, R_bot[10], R_bot[9], m2_L))

    leg_loop_L = [R_bot[0], m1_L, m2_L] + [R_bot[k] for k in range(9, 0, -1)]
    leg_loop_R = [R_bot[19], m1_R, m2_R] + [R_bot[k] for k in range(10, 19)]

    u_leg = [0.16, 0.30, 0.45, 0.58, 0.64]
    for s, sock_loop in ((1.0, leg_loop_L), (-1.0, leg_loop_R)):
        rings = [list(sock_loop)]
        for ui, u in enumerate(u_leg):
            idx_f = u * (len(pts_c) - 1)
            i0 = min(len(pts_c) - 2, int(idx_f))
            ft = idx_f - i0
            c = pts_c[i0].lerp(pts_c[i0 + 1], ft)
            rx_s = rads_c[i0][0] * (1.0 - ft) + rads_c[i0 + 1][0] * ft
            ry_s = rads_c[i0][1] * (1.0 - ft) + rads_c[i0 + 1][1] * ft
            if ui <= 2:
                ease_x = 0.019 - 0.002 * (ui / 2.0)
                ease_y = 0.020 - 0.002 * (ui / 2.0)
                rx = max(rx_s, 0.030 * h) + ease_x
                ry = max(ry_s, 0.032 * h) + ease_y
            elif ui == 3:
                rx = rx_s + 0.011
                ry = ry_s + 0.011
            else:
                rx = rx_s + 0.007
                ry = ry_s + 0.007
            row = []
            for j in range(12):
                ang = -0.60 * math.pi - 2.0 * math.pi * j / 12.0
                ca, sa = math.cos(ang), math.sin(ang)
                crease = 0.0028 * math.exp(-(((abs(ca) * 3.0)) ** 2)) if (sa < -0.5 and ui <= 2) else 0.0
                pt = Vector((s * (c.x + ca * rx), c.y + sa * ry - crease, c.z))
                row.append(bm.verts.new(pt))
            rings.append(row)
        _loft_rings(bm, rings, flip=(s < 0))


def _build_free_pleated_skirt(bm, z_lo, z_hi, h, b, cm, pleats=14, pleat_amp=0.0044,
                              waist_clear=0.0145, u_slice=(0.0, 1.0), n_rings=4, seg=56, extra_rad=0.0):
    """Build a crisp, tailored 14-panel box/knife-pleated A-line skirt with posterior glute clearance."""
    rings = []
    for i in range(n_rings):
        u = u_slice[0] + (i / (n_rings - 1)) * (u_slice[1] - u_slice[0])
        zn = z_lo + u * (z_hi - z_lo)
        z = zn * h
        t = 1.0 - u
        ease_bell = (t ** 0.72)
        pl = pleat_amp * h * (0.18 + 0.82 * (t ** 0.85))
        ring = []
        for k in range(seg):
            th = 2.0 * math.pi * k / seg
            cx, sy = math.cos(th), math.sin(th)
            w_pt = torso_surface_point(z_hi, th, True, h, b, cm, extra_offset=waist_clear, bridge=True)
            hem_x = cx * (0.146 * h * b)
            hem_y = -0.003 * h + sy * ((0.122 if sy < 0.0 else 0.174) * h * b)
            p_ang = pleats * th
            wave = pl * (math.sin(p_ang) + 0.28 * math.sin(3.0 * p_ang))
            ax = w_pt.x + (hem_x - w_pt.x) * ease_bell + cx * (wave + extra_rad)
            ay = w_pt.y + (hem_y - w_pt.y) * ease_bell + sy * (wave + extra_rad)
            g_ref = torso_surface_point(max(zn, 0.488), th, True, h, b, cm, extra_offset=waist_clear + 0.009, bridge=True)
            r_cur = math.hypot(ax, ay)
            r_g = math.hypot(g_ref.x, g_ref.y) + wave + extra_rad
            if r_cur < r_g and r_cur > 1e-6:
                sc_g = r_g / r_cur
                ax *= sc_g
                ay *= sc_g
            ring.append(bm.verts.new((ax, ay, z)))
        rings.append(ring)
    _loft_rings(bm, rings, flip=False)


def _build_limb_garment(bm, T, fem, h, b, s, kind, u_start, u_end,
                        off_start=0.014, off_end=0.016, seg=14, n_out=5,
                        tailored_straight=False, shoulder_puff_m=0.0, cuff_bell_m=0.0,
                        elbow_flare_m=0.0, ankle_drop_z=None):
    """Build an open-ended anatomically tapered sleeve, epaulette cap, forearm bracer, stocking, or cuff."""
    pts, rads = arm_chain(T, fem, h, b, s) if kind == "arm" else leg_chain(T, fem, h, b, s)
    i0 = max(0, int(round(u_start * (len(pts) - 1))))
    i1 = min(len(pts) - 1, max(i0 + 2, int(round(u_end * (len(pts) - 1)))))
    sub_pts = []
    sub_r = []
    r_avg_0 = max(rads[i0][0], rads[i1][0])
    for step in range(n_out):
        t = step / (n_out - 1)
        idx_f = i0 + t * (i1 - i0)
        ia = min(len(pts) - 2, int(idx_f))
        ft = idx_f - ia
        p = pts[ia].lerp(pts[ia + 1], ft)
        r1 = rads[ia][0] * (1.0 - ft) + rads[ia + 1][0] * ft
        r2 = rads[ia][1] * (1.0 - ft) + rads[ia + 1][1] * ft
        if tailored_straight:
            r1 = max(r1, r_avg_0 * 0.72)
            r2 = max(r2, r_avg_0 * 0.72)
        off = off_start + (off_end - off_start) * t
        if shoulder_puff_m > 0.0:
            off += shoulder_puff_m * math.exp(-((t / 0.35) ** 2))
        if cuff_bell_m > 0.0 and t > 0.65:
            off += cuff_bell_m * _smoothstep(0.65, 1.0, t)
        if elbow_flare_m > 0.0 and t < 0.35:
            off += elbow_flare_m * _smoothstep(0.35, 0.0, t)
        sub_pts.append(p)
        sub_r.append((r1 + off, r2 + off))
    if ankle_drop_z is not None:
        sub_pts.append(Vector((sub_pts[-1].x, sub_pts[-1].y, ankle_drop_z)))
        sub_r.append(sub_r[-1])
    _add_profile_tube(bm, sub_pts, sub_r, seg=seg, front_hint=Vector((0, -1, 0)))


def _build_sculpted_boot(bm_leather, bm_trim, T, fem, h, b, s, leg_u_top=0.61):
    """Unified one-piece sculpted boot in mirrored bare-foot local frame with zero toe or sole poke-through."""
    pts_u, rads_u = leg_chain(T, fem, h, b, 1.0)
    an_pt = Vector((T["ankle"][0] * h, T["ankle"][1] * h, T["ankle"][2] * h))
    fs = (0.88 if fem else 1.00) * (h / 1.75)
    toe_out = math.radians(-6.0)
    fwd_u = Vector((math.sin(toe_out), -math.cos(toe_out), 0.0))
    side_u = Vector((math.cos(toe_out), math.sin(toe_out), 0.0))
    up_u = Vector((0.0, 0.0, 1.0))
    an_xy = Vector((an_pt.x, an_pt.y, 0.0))

    def _mir(v):
        return Vector((s * v.x, v.y, v.z))

    # 1. Unified 14-around shaft + tilted ankle-to-toe vamp matching bare foot meridian
    seg_s = 14
    u_steps = (leg_u_top, leg_u_top + 0.11, leg_u_top + 0.22, 0.95)
    offsets = (0.0155, 0.0135, 0.0110, 0.0095) if fem else (0.0195, 0.0155, 0.0125, 0.0105)
    shaft_rings = []
    for step_i, (u, off) in enumerate(zip(u_steps, offsets)):
        idx_f = u * (len(pts_u) - 1)
        ia = min(len(pts_u) - 2, int(idx_f))
        ft = idx_f - ia
        c = pts_u[ia].lerp(pts_u[ia + 1], ft)
        r1 = rads_u[ia][0] * (1.0 - ft) + rads_u[ia + 1][0] * ft + off
        r2 = rads_u[ia][1] * (1.0 - ft) + rads_u[ia + 1][1] * ft + off
        ring = []
        for j in range(seg_s):
            ang = -0.60 * math.pi - 2.0 * math.pi * j / seg_s
            ca, sa = math.cos(ang), math.sin(ang)
            v_crest = 0.013 * h * max(0.0, -sa) ** 1.4 if step_i == 0 else 0.0
            y_d = sa * r2
            if sa < 0.0 and 0.43 <= u <= 0.55:
                y_d *= 1.07
            if sa > 0.0 and 0.62 <= u <= 0.82:
                y_d *= 1.09
            pt = _mir(Vector((c.x + ca * r1, c.y + y_d, c.z + v_crest)))
            ring.append(bm_leather.verts.new(pt))
        shaft_rings.append(ring)

    # Enclosing tilted boot vamp & toe cap cross-sections (+8..12mm over bare foot, +20mm toe room)
    foot_specs = [
        (-0.004, 0.068, 0.0275, 0.031, 18.0, -0.002),
        ( 0.002, 0.034, 0.0315, 0.046, 52.0, -0.004),
        ( 0.036, 0.026, 0.0330, 0.033, 82.0, -0.004),
        ( 0.072, 0.022, 0.0375, 0.028, 90.0, -0.004),
        ( 0.110, 0.018, 0.0355, 0.023, 90.0, -0.004),
        ( 0.138, 0.014, 0.0270, 0.018, 90.0, -0.003),
        ( 0.152, 0.011, 0.0165, 0.012, 90.0, -0.001),
    ]
    for df, zc, hw, hh, tilt_deg, z_bot in foot_specs:
        fc = an_xy + fwd_u * (df * fs) + up_u * (zc * fs)
        tilt = math.radians(tilt_deg)
        axis_bs = (-fwd_u) * math.cos(tilt) - up_u * math.sin(tilt)
        ring = []
        for j in range(seg_s):
            ang = -0.60 * math.pi - 2.0 * math.pi * j / seg_s
            sx_lat, sz_bs = math.cos(ang), math.sin(ang)
            x_bias = -0.003 * fs if df > 0.04 else 0.0
            pt = fc + side_u * (sx_lat * hw * fs + x_bias) + axis_bs * (sz_bs * hh * fs)
            if sz_bs > 0.0:
                pt.z = max(z_bot * fs, pt.z)
            ring.append(bm_leather.verts.new(_mir(pt)))
        shaft_rings.append(ring)

    _loft_rings(bm_leather, shaft_rings, flip=(s < 0))
    sole_ring = shaft_rings[-1]
    vc_sole = bm_leather.verts.new(_mir(an_xy + fwd_u * (0.158 * fs) + side_u * (-0.003 * fs) + up_u * (0.010 * fs)))
    for k in range(seg_s):
        k2 = (k + 1) % seg_s
        bm_leather.faces.new((sole_ring[k2], sole_ring[k], vc_sole) if (s > 0) else (sole_ring[k], sole_ring[k2], vc_sole))

    # 2. Welted lugged outsole & raised block heel cleanly grounded below bare foot sole
    sole_pts = [(-0.038, 0.030), (0.008, 0.037), (0.072, 0.039), (0.116, 0.036), (0.146, 0.027), (0.156, 0.018)]
    sole_loops = []
    for z_lvl, w_add in ((-0.011 * fs, 0.001), (0.003 * fs, 0.002)):
        ring_u = []
        for df, hw in sole_pts:
            x_b = -0.003 * fs if df > 0.04 else 0.0
            ring_u.append(an_xy + fwd_u * (df * fs) + side_u * (hw * fs + x_b + w_add) + up_u * z_lvl)
        for df, hw in reversed(sole_pts):
            x_b = -0.003 * fs if df > 0.04 else 0.0
            ring_u.append(an_xy + fwd_u * (df * fs) - side_u * (hw * fs - x_b + w_add) + up_u * z_lvl)
        sole_loops.append([bm_leather.verts.new(_mir(p)) for p in ring_u])
    _loft_rings(bm_leather, sole_loops, flip=(s < 0))
    n_sl = len(sole_loops[0])
    for loop, bot in ((sole_loops[0], True), (sole_loops[1], False)):
        cs = sum((v.co for v in loop), Vector((0, 0, 0))) / n_sl
        vcs = bm_leather.verts.new(cs)
        flip_cap = bot ^ (s < 0)
        for k in range(n_sl):
            k2 = (k + 1) % n_sl
            bm_leather.faces.new((loop[k2], loop[k], vcs) if flip_cap else (loop[k], loop[k2], vcs))

    heel_z_bot = (-0.018 if fem else -0.014) * fs
    heel_rect = ((-0.042, 0.031), (0.004, 0.032))
    h_bot_u = [an_xy + fwd_u * (df * fs) + side_u * (sx * hw * fs) + up_u * heel_z_bot for df, hw in heel_rect for sx in (1.0, -1.0)]
    h_top_u = [an_xy + fwd_u * (df * fs) + side_u * (sx * hw * 1.04 * fs) + up_u * (0.004 * fs) for df, hw in heel_rect for sx in (1.0, -1.0)]
    h_bot = [bm_leather.verts.new(_mir(p)) for p in (h_bot_u[0], h_bot_u[1], h_bot_u[3], h_bot_u[2])]
    h_top = [bm_leather.verts.new(_mir(p)) for p in (h_top_u[0], h_top_u[1], h_top_u[3], h_top_u[2])]
    _loft_rings(bm_leather, [h_bot, h_top], flip=(s < 0))
    bm_leather.faces.new(h_bot[::-1] if s > 0 else h_bot)
    bm_leather.faces.new(h_top if s > 0 else h_top[::-1])

    # 3. Snug ankle strap & gold top-cuff piping + lateral ankle buckle
    _build_limb_garment(bm_leather, T, fem, h, b, s, "leg", 0.90, 0.94, off_start=0.0145, off_end=0.0145, seg=14, n_out=2)
    if bm_trim is not None:
        idx_f = leg_u_top * (len(pts_u) - 1)
        ia = min(len(pts_u) - 2, int(idx_f))
        ft = idx_f - ia
        c_top = pts_u[ia].lerp(pts_u[ia + 1], ft)
        r1 = rads_u[ia][0] * (1.0 - ft) + rads_u[ia + 1][0] * ft + (0.0160 if fem else 0.0200)
        r2 = rads_u[ia][1] * (1.0 - ft) + rads_u[ia + 1][1] * ft + (0.0160 if fem else 0.0200)
        t_rings = []
        for dz_r, dr in ((-0.003 * h, 0.0), (0.003 * h, 0.0025)):
            ring = []
            for j in range(seg_s):
                ang = -0.60 * math.pi - 2.0 * math.pi * j / seg_s
                ca, sa = math.cos(ang), math.sin(ang)
                v_crest = 0.013 * h * max(0.0, -sa) ** 1.4
                ring.append(bm_trim.verts.new(_mir(Vector((c_top.x + ca * (r1 + dr), c_top.y + sa * (r2 + dr), c_top.z + v_crest + dz_r)))))
            t_rings.append(ring)
        _loft_rings(bm_trim, t_rings, flip=(s < 0))
        an_ring_pt = _mir(pts_u[-3])
        an_r1 = rads_u[-3][0] + 0.0145
        an_buck = Vector((an_ring_pt.x + s * an_r1, an_ring_pt.y - 0.002 * h, an_ring_pt.z))
        _add_beveled_frame(bm_trim, an_buck, 0.006 * h, 0.008 * h, 0.005 * h, 0.0022 * h, rot_euler=(0.0, 0.0, math.radians(-s * 90.0)))


def _add_chest_baldric(bm, h, b, cm):
    """Cross-chest leather baldric floating strictly above tunic (+14.5mm) and well below outer jacket (+24mm+)."""
    seg = 24
    rings = []
    for k in range(seg):
        th = -math.pi * 0.5 + 2.0 * math.pi * k / seg
        zn = _clamp(0.692 + 0.094 * math.cos(th - 0.15), 0.585, 0.788)
        p_in_lo = torso_surface_point(zn - 0.014, th, False, h, b, cm, extra_offset=0.0145, bridge=True)
        p_out_lo = torso_surface_point(zn - 0.014, th, False, h, b, cm, extra_offset=0.0185, bridge=True)
        p_out_hi = torso_surface_point(zn + 0.014, th, False, h, b, cm, extra_offset=0.0185, bridge=True)
        p_in_hi = torso_surface_point(zn + 0.014, th, False, h, b, cm, extra_offset=0.0145, bridge=True)
        rings.append([bm.verts.new(p) for p in (p_in_lo, p_out_lo, p_out_hi, p_in_hi)])
    for k in range(seg):
        k2 = (k + 1) % seg
        r0, r1 = rings[k], rings[k2]
        for q in range(4):
            q2 = (q + 1) % 4
            bm.faces.new((r0[q], r0[q2], r1[q2], r1[q]))


def _verify_and_guard_standoff(bvh_core, bvh_full, cloth_specs):
    """Verify strictly positive post-bake skin stand-off and guard only deep intrusions (< 1.5 mm)."""
    for obj, min_gap, use_core in cloth_specs:
        if obj is None or not obj.data or min_gap <= 0.0:
            continue
        bvh = bvh_core if use_core else bvh_full
        min_found = 9.999
        post_pushed = 0
        for v in obj.data.vertices:
            loc, nrm, _idx, dist = bvh.find_nearest(v.co)
            if loc is None or dist is None:
                continue
            delta = v.co - loc
            signed_d = dist if delta.dot(nrm) >= 0.0 else -dist
            min_found = min(min_found, signed_d)
            if signed_d < 0.0015:
                v.co = loc + nrm * 0.0015
                post_pushed += 1
        if post_pushed > 0:
            obj.data.update()
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bm.normal_update()
            bm.to_mesh(obj.data)
            bm.free()
        obj.data.update()
        obs = max(min_found, 0.0015 if post_pushed else min_found)
        print(f"STANDOFF_{obj.name}: req_mm={min_gap*1000:.1f} min_obs_mm={obs*1000:.1f} post_pushed={post_pushed}")


def _add_sculpted_pauldron(bm, side_sign, shoulder_pos, h):
    """Multi-lame beveled shoulder pauldron hovering cleanly above deltoid/clavicle."""
    c = Vector(shoulder_pos) + Vector((side_sign * 0.012 * h, 0.0, 0.014 * h))
    for lame_i, (dz_l, dx_l, rw, rd, tilt_y) in enumerate(((0.014, 0.008, 0.048, 0.056, -14.0), (-0.012, 0.022, 0.044, 0.050, -32.0))):
        rot = Euler((0.0, math.radians(side_sign * tilt_y), 0.0), "XYZ").to_matrix()
        lc = c + Vector((side_sign * dx_l * h, 0.0, dz_l * h))
        rings = []
        for s_arc in range(5):
            u = -1.0 + 2.0 * (s_arc / 4.0)
            row = []
            for v_ang in range(6):
                tv = -1.0 + 2.0 * (v_ang / 5.0)
                ang = tv * 1.15
                px = math.sin(abs(ang) * 0.5) * 0.004 * h * side_sign
                py = math.sin(ang) * rd * h
                pz = -0.024 * h * (1.0 - math.cos(ang)) + 0.012 * h * (1.0 - u * u)
                vx = side_sign * u * rw * h * 0.52 + px
                row.append(bm.verts.new(lc + rot @ Vector((vx, py, pz))))
            rings.append(row)
        for i in range(4):
            for k in range(5):
                f_verts = (rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1])
                bm.faces.new(f_verts if side_sign > 0 else f_verts[::-1])


def _add_knee_guard(bm, side_sign, knee_pos, h):
    """Hard-surface beveled articulated knee poleyn cup."""
    c = Vector(knee_pos) + Vector((0.0, -0.042 * h, 0.0))
    rings = []
    for iz, (zc, w, d) in enumerate(((-0.032, 0.024, 0.010), (0.0, 0.034, 0.022), (0.034, 0.028, 0.012))):
        ring = [
            bm.verts.new(c + Vector((-w * h, 0.008 * h, zc * h))),
            bm.verts.new(c + Vector((-w * 0.6 * h, -d * h, zc * h))),
            bm.verts.new(c + Vector((0.0, -d * 1.25 * h, zc * h))),
            bm.verts.new(c + Vector((w * 0.6 * h, -d * h, zc * h))),
            bm.verts.new(c + Vector((w * h, 0.008 * h, zc * h))),
        ]
        rings.append(ring)
    for i in range(2):
        for k in range(4):
            bm.faces.new((rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]))


def _build_clothes_parts(body_obj, T, fem, h, b, cm, col, root, mats, style_variant="full"):
    """Build multi-layered Subsurf clothing/armor hulls with pre-solidify BVH stand-off strictly above skin."""
    bvh_core, bvh_full = _build_body_bvhs(body_obj, h)
    cloth_specs = []  # (object, minimum required air-gap clearance from skin in meters, use_core_bvh)

    if style_variant == "hero":
        # Stylized Adventurer Armor Set (Male & Female) with rigid steel plates + tactical cloth/leather base
        if fem:
            bm_stock = bmesh.new()
            for s in (1.0, -1.0):
                _build_limb_garment(bm_stock, T, True, h, b, s, "leg", 0.27, 0.74, off_start=0.0068, off_end=0.0065, seg=14, n_out=10)
            _push_bmesh_standoff(bm_stock, bvh_core, 0.0058 + 0.0020)
            stock_obj = _new_mesh_obj("outfit_stockings", bm_stock, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0028)
            cloth_specs.append((stock_obj, 0.0058, True))

            bm_shorts = bmesh.new()
            _build_torso_garment(bm_shorts, 0.482, 0.618, True, h, b, cm, 0.0052, 0.0062, bridge=True, n_rings=6, seg=20, fold_amp=0.0010, fold_z=0.59)
            _push_bmesh_standoff(bm_shorts, bvh_core, 0.0042 + 0.0018)
            shorts_obj = _new_mesh_obj("outfit_undershorts", bm_shorts, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0028)
            cloth_specs.append((shorts_obj, 0.0042, True))
            bvh_shorts = BVHTree.FromPolygons([v.co.copy() for v in shorts_obj.data.vertices], [list(p.vertices) for p in shorts_obj.data.polygons])

            def _armor_z_hi(th):
                ang = abs(((th + math.pi * 0.5 + math.pi) % (2.0 * math.pi)) - math.pi)
                d_front = max(0.0, -math.sin(th))
                peak = 0.014 * math.exp(-(((ang - 0.42) / 0.28) ** 2))
                return _clamp(0.750 + (0.012 + peak - 0.022 * math.exp(-((ang / 0.24) ** 2))) * d_front, 0.725, 0.785)

            bm_tunic = bmesh.new()
            _build_torso_garment(bm_tunic, 0.605, 0.842, True, h, b, cm, 0.0072, 0.0085, bridge=True, n_rings=7, seg=22, fold_amp=0.0014, fold_z=0.63)
            _push_bmesh_standoff(bm_tunic, bvh_core, 0.0062 + 0.0018)
            tunic_obj = _new_mesh_obj("outfit_bodice", bm_tunic, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0032)
            cloth_specs.append((tunic_obj, 0.0062, True))

            bm_cuir = bmesh.new()
            _build_torso_garment(bm_cuir, 0.618, 0.778, True, h, b, cm, 0.0135, 0.0175, bridge=True, z_hi_fn=_armor_z_hi, n_rings=6, seg=24, cup_bust=True)
            _push_bmesh_standoff(bm_cuir, bvh_core, 0.0115 + 0.0022)
            cuir_obj = _new_mesh_obj("outfit_cuirass", bm_cuir, mats["armor_steel"], col, root, subdiv=1, solidify=0.0046, bevel=0.0006)
            cloth_specs.append((cuir_obj, 0.0115, True))

            bm_tas = bmesh.new()
            _build_free_pleated_skirt(bm_tas, 0.418, 0.612, h, b, cm, pleats=8, pleat_amp=0.0032, waist_clear=0.0165, n_rings=4, seg=48)
            _push_bmesh_standoff(bm_tas, bvh_shorts, 0.0055)
            _push_bmesh_standoff(bm_tas, bvh_core, 0.0135 + 0.0022)
            tas_obj = _new_mesh_obj("outfit_skirt", bm_tas, mats["cloth_crimson"], col, root, subdiv=1, solidify=0.0038, bevel=0.0005)
            cloth_specs.append((tas_obj, 0.0135, True))

            bm_sash = bmesh.new()
            _build_torso_garment(bm_sash, 0.592, 0.626, True, h, b, cm, 0.0235, 0.0240, bridge=True, n_rings=3, seg=22)
            _push_bmesh_standoff(bm_sash, bvh_core, 0.0205 + 0.0020)
            sash_obj = _new_mesh_obj("outfit_waist_sash", bm_sash, mats["leather_dark"], col, root, subdiv=1, solidify=0.0042)
            cloth_specs.append((sash_obj, 0.0205, True))

            bm_brac = bmesh.new()
            for s in (1.0, -1.0):
                _build_limb_garment(bm_brac, T, True, h, b, s, "arm", 0.58, 0.94, off_start=0.0085, off_end=0.0058, seg=12, n_out=4, elbow_flare_m=0.0030)
            _push_bmesh_standoff(bm_brac, bvh_full, 0.0052 + 0.0018)
            brac_obj = _new_mesh_obj("outfit_bracers", bm_brac, mats["armor_steel"], col, root, subdiv=1, solidify=0.0032, bevel=0.0005)
            cloth_specs.append((brac_obj, 0.0052, False))

            bm_paul = bmesh.new()
            _add_sculpted_pauldron(bm_paul, 1.0, (T["sh"][0] * h, T["sh"][1] * h, T["sh"][2] * h), h)
            _push_bmesh_standoff(bm_paul, bvh_full, 0.0120)
            paul_obj = _new_mesh_obj("outfit_pauldron", bm_paul, mats["armor_steel"], col, root, subdiv=1, solidify=0.0040)
            paul_obj["rigid_bone"] = "shoulder.L"
            cloth_specs.append((paul_obj, 0.0120, False))

            bm_kn = bmesh.new()
            for s in (1.0, -1.0):
                _add_knee_guard(bm_kn, s, (s * T["knee"][0] * h, T["knee"][1] * h, T["knee"][2] * h), h)
            _push_bmesh_standoff(bm_kn, bvh_core, 0.0065)
            kn_obj = _new_mesh_obj("outfit_knee_guards", bm_kn, mats["armor_steel"], col, root, subdiv=1, solidify=0.0034)
            cloth_specs.append((kn_obj, 0.0065, True))

            bm_boot = bmesh.new()
            bm_gold = bmesh.new()
            for s in (1.0, -1.0):
                _build_sculpted_boot(bm_boot, bm_gold, T, True, h, b, s, leg_u_top=0.61)
            _push_bmesh_standoff(bm_boot, bvh_core, 0.0055 + 0.0020)
            boot_obj = _new_mesh_obj("outfit_boots_fem", bm_boot, mats["leather_dark"], col, root, subdiv=1, bevel=0.0004)
            cloth_specs.append((boot_obj, 0.0055, True))

            _build_free_pleated_skirt(bm_gold, 0.418, 0.612, h, b, cm, pleats=8, pleat_amp=0.0032, waist_clear=0.0165, u_slice=(0.0, 0.045), n_rings=2, seg=48, extra_rad=0.0045)
            _push_bmesh_standoff(bm_gold, bvh_core, 0.0055 + 0.0018)
            gold_obj = _new_mesh_obj("outfit_gold_trim", bm_gold, mats["gold_trim"], col, root, solidify=0.0020)
            cloth_specs.append((gold_obj, 0.0055, True))

            bm_emb = bmesh.new()
            bpt = torso_surface_point(0.606, -math.pi * 0.5, True, h, b, cm, extra_offset=0.034, bridge=True)
            _add_beveled_frame(bm_emb, bpt, 0.016 * h, 0.013 * h, 0.006 * h, 0.0045 * h, rot_euler=(math.radians(-12.0), 0.0, 0.0))
            _push_bmesh_standoff(bm_emb, bvh_core, 0.0080)
            emb_obj = _new_mesh_obj("outfit_gold_emblem", bm_emb, mats["gold_trim"], col, root)
            cloth_specs.append((emb_obj, 0.0080, True))

            bm_gem = bmesh.new()
            _add_faceted_gem(bm_gem, bpt + Vector((0, -0.002 * h, 0)), 0.0085 * h, 0.0055 * h, 0.0075 * h, rot_euler=(math.radians(-12.0), 0.0, 0.0))
            _push_bmesh_standoff(bm_gem, bvh_core, 0.0080)
            gem_obj = _new_mesh_obj("outfit_gems", bm_gem, mats["gem_crimson"], col, root)
            cloth_specs.append((gem_obj, 0.0080, True))
        else:
            bm_shirt = bmesh.new()
            _build_torso_garment(bm_shirt, 0.550, 0.858, False, h, b, cm, 0.0090, 0.0095, bridge=True, n_rings=7, seg=20, fold_amp=0.0015, fold_z=0.61)
            for s in (1.0, -1.0):
                _build_limb_garment(bm_shirt, T, False, h, b, s, "arm", 0.0, 0.74, off_start=0.010, off_end=0.011, seg=12, n_out=5)
            _push_bmesh_standoff(bm_shirt, bvh_full, 0.0082 + 0.0020)
            shirt_obj = _new_mesh_obj("outfit_undershirt", bm_shirt, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0032)
            cloth_specs.append((shirt_obj, 0.0082, False))

            bm_pants = bmesh.new()
            _build_tailored_male_trousers(bm_pants, T, h, b, cm)
            _push_bmesh_standoff(bm_pants, bvh_core, 0.0060 + 0.0020)
            pants_obj = _new_mesh_obj("outfit_trousers", bm_pants, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0040, bevel=0.0005)
            cloth_specs.append((pants_obj, 0.0060, True))

            bm_cuir = bmesh.new()
            _build_torso_garment(bm_cuir, 0.615, 0.822, False, h, b, cm, 0.0155, 0.0195, bridge=True, n_rings=7, seg=24)
            _push_bmesh_standoff(bm_cuir, bvh_core, 0.0135 + 0.0022)
            cuir_obj = _new_mesh_obj("outfit_cuirass", bm_cuir, mats["armor_steel"], col, root, subdiv=1, solidify=0.0052, bevel=0.0007)
            cloth_specs.append((cuir_obj, 0.0135, True))

            bm_cape = bmesh.new()
            _build_open_coat_with_lapels(bm_cape, 0.660, 0.858, False, h, b, cm, half_gap_fn=lambda u: 0.42 + 0.25 * u, off_lo=0.032, off_hi=0.026, lapel_from_u=0.4, lapel_fold_m=0.014, n_rings=7, seg_u=14)
            _push_bmesh_standoff(bm_cape, bvh_core, 0.0200 + 0.0020)
            cape_obj = _new_mesh_obj("outfit_crimson_trim", bm_cape, mats["cloth_crimson"], col, root, subdiv=1, solidify=0.0042)
            cloth_specs.append((cape_obj, 0.0200, True))

            bm_paul = bmesh.new()
            for s in (1.0, -1.0):
                _add_sculpted_pauldron(bm_paul, s, (s * T["sh"][0] * h, T["sh"][1] * h, T["sh"][2] * h), h)
            _push_bmesh_standoff(bm_paul, bvh_full, 0.0130)
            paul_obj = _new_mesh_obj("outfit_pauldron", bm_paul, mats["armor_steel"], col, root, subdiv=1, solidify=0.0045)
            cloth_specs.append((paul_obj, 0.0130, False))

            bm_kn = bmesh.new()
            for s in (1.0, -1.0):
                _add_knee_guard(bm_kn, s, (s * T["knee"][0] * h, T["knee"][1] * h, T["knee"][2] * h), h)
            _push_bmesh_standoff(bm_kn, bvh_core, 0.0075)
            kn_obj = _new_mesh_obj("outfit_knee_guards", bm_kn, mats["armor_steel"], col, root, subdiv=1, solidify=0.0038)
            cloth_specs.append((kn_obj, 0.0075, True))

            bm_lth_sh = bmesh.new()
            _build_torso_garment(bm_lth_sh, 0.576, 0.614, False, h, b, cm, 0.0205, 0.0205, bridge=True, n_rings=3, seg=20)
            _push_bmesh_standoff(bm_lth_sh, bvh_core, 0.0160 + 0.0020)
            for s in (1.0, -1.0):
                _build_limb_garment(bm_lth_sh, T, False, h, b, s, "arm", 0.66, 0.99, off_start=0.0145, off_end=0.0130, seg=14, n_out=6)
            _push_bmesh_standoff(bm_lth_sh, bvh_full, 0.0122 + 0.0020)
            lth_sh_obj = _new_mesh_obj("outfit_leather_shells", bm_lth_sh, mats["leather_dark"], col, root, subdiv=1, solidify=0.0038)
            cloth_specs.append((lth_sh_obj, 0.0120, False))

            bm_lth_so = bmesh.new()
            bm_gold = bmesh.new()
            _add_chest_baldric(bm_lth_so, h, b, cm)
            pouch_pt = torso_surface_point(0.558, -0.18, False, h, b, cm, extra_offset=0.044, bridge=True)
            _add_box_pouch(bm_lth_so, pouch_pt, 0.024 * h, 0.018 * h, 0.038 * h, rot_euler=(0.0, 0.0, math.radians(78.0)))
            for s in (1.0, -1.0):
                _build_sculpted_boot(bm_lth_so, bm_gold, T, False, h, b, s, leg_u_top=0.61)
            _push_bmesh_standoff(bm_lth_so, bvh_core, 0.0055 + 0.0018)
            lth_so_obj = _new_mesh_obj("outfit_leather_solid", bm_lth_so, mats["leather_dark"], col, root, subdiv=1, bevel=0.0004)
            cloth_specs.append((lth_so_obj, 0.0055, True))

            _push_bmesh_standoff(bm_gold, bvh_core, 0.0160)
            gold_obj = _new_mesh_obj("outfit_gold_straps", bm_gold, mats["gold_trim"], col, root, solidify=0.0024)
            cloth_specs.append((gold_obj, 0.0160, True))

            bm_buck = bmesh.new()
            bpt = torso_surface_point(0.594, -math.pi * 0.5, False, h, b, cm, extra_offset=0.0265, bridge=True)
            _add_beveled_frame(bm_buck, bpt, 0.021 * h, 0.014 * h, 0.007 * h, 0.005 * h)
            cpt = torso_surface_point(0.692, -math.pi * 0.5, False, h, b, cm, extra_offset=0.0245, bridge=True)
            _add_beveled_frame(bm_buck, cpt, 0.013 * h, 0.016 * h, 0.006 * h, 0.004 * h, rot_euler=(0.0, math.radians(15.0), 0.0))
            _push_bmesh_standoff(bm_buck, bvh_core, 0.0170)
            buck_obj = _new_mesh_obj("outfit_gold_buckles", bm_buck, mats["gold_trim"], col, root)
            cloth_specs.append((buck_obj, 0.0170, True))

            bm_gem = bmesh.new()
            _add_faceted_gem(bm_gem, cpt + Vector((0, -0.002 * h, 0)), 0.0065 * h, 0.0045 * h, 0.0085 * h, sides=4)
            _push_bmesh_standoff(bm_gem, bvh_core, 0.0170)
            gem_obj = _new_mesh_obj("outfit_gems", bm_gem, mats["gem_crimson"], col, root)
            cloth_specs.append((gem_obj, 0.0170, True))

        _verify_and_guard_standoff(bvh_core, bvh_full, cloth_specs)
        return [obj for obj, _gap, _core in cloth_specs]

    if style_variant in ("agbada", "isiagu", "haori"):
        # Cultural Attire Presets (Yoruba Agbada & Fila, Igbo Isiagu, Japanese Haori & Obi)
        preset = CULTURAL_STYLE_PRESETS[style_variant]
        pri_mat = mats[preset["primary_mat"]]
        trim_mat = mats[preset["trim_mat"]]
        acc_mat = mats[preset["accent_mat"]]

        bm_base = bmesh.new()
        _build_torso_garment(bm_base, 0.548, 0.858, fem, h, b, cm, 0.0095, 0.0110, bridge=True, n_rings=7, seg=22, fold_amp=0.0012 * h, fold_z=0.61)
        _push_bmesh_standoff(bm_base, bvh_core, 0.0085 + 0.0020)
        base_obj = _new_mesh_obj(f"outfit_{style_variant}_tunic", bm_base, pri_mat, col, root, subdiv=1, solidify=0.0036)
        cloth_specs.append((base_obj, 0.0085, True))

        bm_pants = bmesh.new()
        _build_tailored_male_trousers(bm_pants, T, h, b, cm)
        _push_bmesh_standoff(bm_pants, bvh_core, 0.0060 + 0.0020)
        pants_obj = _new_mesh_obj(f"outfit_{style_variant}_trousers", bm_pants, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0040, bevel=0.0005)
        cloth_specs.append((pants_obj, 0.0060, True))
        bvh_pants = BVHTree.FromPolygons([v.co.copy() for v in pants_obj.data.vertices], [list(p.vertices) for p in pants_obj.data.polygons])

        if style_variant == "agbada":
            bm_agbada = bmesh.new()
            _build_open_coat_with_lapels(
                bm_agbada, 0.440, 0.855, fem, h, b, cm,
                half_gap_fn=lambda u: 0.14 + 0.22 * _smoothstep(0.55, 1.0, u),
                off_lo=0.048, off_hi=0.026, lapel_from_u=0.35, lapel_fold_m=0.018, n_rings=9, seg_u=16,
            )
            _push_bmesh_standoff(bm_agbada, bvh_pants, 0.0065)
            for s in (1.0, -1.0):
                _build_limb_garment(
                    bm_agbada, T, fem, h, b, s, "arm", 0.00, 0.84,
                    off_start=0.020, off_end=0.036, seg=14, n_out=6,
                    tailored_straight=False, shoulder_puff_m=0.012, cuff_bell_m=0.022,
                )
            _push_bmesh_standoff(bm_agbada, bvh_full, 0.0140 + 0.0022)
            agb_obj = _new_mesh_obj("outfit_agbada_robe", bm_agbada, pri_mat, col, root, subdiv=1, solidify=0.0048, bevel=0.0005)
            cloth_specs.append((agb_obj, 0.0140, False))

            bm_placket = bmesh.new()
            _build_open_coat_with_lapels(
                bm_placket, 0.640, 0.855, fem, h, b, cm,
                half_gap_fn=lambda u: 0.16 + 0.14 * u,
                off_lo=0.032, off_hi=0.030, lapel_from_u=0.0, lapel_fold_m=0.012, n_rings=4, seg_u=12,
            )
            _push_bmesh_standoff(bm_placket, bvh_core, 0.0180)
            plk_obj = _new_mesh_obj("outfit_agbada_embroidery", bm_placket, trim_mat, col, root, subdiv=1, solidify=0.0030)
            cloth_specs.append((plk_obj, 0.0180, True))
        elif style_variant == "isiagu":
            bm_tun = bmesh.new()
            _build_torso_garment(bm_tun, 0.485, 0.865, fem, h, b, cm, 0.0160, 0.0185, bridge=True, n_rings=8, seg=24)
            _push_bmesh_standoff(bm_tun, bvh_pants, 0.0055)
            for s in (1.0, -1.0):
                _build_limb_garment(bm_tun, T, fem, h, b, s, "arm", 0.00, 0.82, off_start=0.0120, off_end=0.0135, seg=12, n_out=5)
            _push_bmesh_standoff(bm_tun, bvh_full, 0.0110 + 0.0020)
            tun_obj = _new_mesh_obj("outfit_isiagu_tunic", bm_tun, pri_mat, col, root, subdiv=1, solidify=0.0044)
            cloth_specs.append((tun_obj, 0.0110, False))

            bm_med = bmesh.new()
            for z_med in (0.635, 0.705, 0.775):
                mpt = torso_surface_point(z_med, -math.pi * 0.5, fem, h, b, cm, extra_offset=0.0255, bridge=True)
                _add_beveled_frame(bm_med, mpt, 0.015 * h, 0.015 * h, 0.005 * h, 0.004 * h)
            _push_bmesh_standoff(bm_med, bvh_core, 0.0170)
            med_obj = _new_mesh_obj("outfit_isiagu_medallions", bm_med, trim_mat, col, root)
            cloth_specs.append((med_obj, 0.0170, True))
        else:  # haori
            bm_haori = bmesh.new()
            _build_open_coat_with_lapels(
                bm_haori, 0.465, 0.848, fem, h, b, cm,
                half_gap_fn=lambda u: 0.22 + 0.12 * u,
                off_lo=0.036, off_hi=0.023, lapel_from_u=0.20, lapel_fold_m=0.014, n_rings=9, seg_u=16,
            )
            _push_bmesh_standoff(bm_haori, bvh_pants, 0.0060)
            for s in (1.0, -1.0):
                _build_limb_garment(
                    bm_haori, T, fem, h, b, s, "arm", 0.00, 0.78,
                    off_start=0.018, off_end=0.034, seg=12, n_out=6,
                    tailored_straight=False, cuff_bell_m=0.020,
                )
            _push_bmesh_standoff(bm_haori, bvh_full, 0.0125 + 0.0020)
            haori_obj = _new_mesh_obj("outfit_haori_coat", bm_haori, pri_mat, col, root, subdiv=1, solidify=0.0044)
            cloth_specs.append((haori_obj, 0.0125, False))

            bm_obi = bmesh.new()
            _build_torso_garment(bm_obi, 0.568, 0.642, fem, h, b, cm, 0.0225, 0.0235, bridge=True, n_rings=4, seg=22)
            _push_bmesh_standoff(bm_obi, bvh_core, 0.0190 + 0.0020)
            obi_obj = _new_mesh_obj("outfit_haori_obi", bm_obi, trim_mat, col, root, subdiv=1, solidify=0.0042)
            cloth_specs.append((obi_obj, 0.0190, True))

        bm_boot = bmesh.new()
        bm_gold = bmesh.new()
        for s in (1.0, -1.0):
            _build_sculpted_boot(bm_boot, bm_gold, T, fem, h, b, s, leg_u_top=0.61)
        _push_bmesh_standoff(bm_boot, bvh_core, 0.0055 + 0.0018)
        boot_obj = _new_mesh_obj(f"outfit_{style_variant}_boots", bm_boot, mats["leather_dark"], col, root, subdiv=1, bevel=0.0004)
        cloth_specs.append((boot_obj, 0.0055, True))
        _push_bmesh_standoff(bm_gold, bvh_core, 0.0160)
        gold_obj = _new_mesh_obj(f"outfit_{style_variant}_trim", bm_gold, acc_mat, col, root, solidify=0.0022)
        cloth_specs.append((gold_obj, 0.0160, True))
    elif fem:
        def _sweetheart_z_hi(th):
            ang = abs(((th + math.pi * 0.5 + math.pi) % (2.0 * math.pi)) - math.pi)
            d_front = max(0.0, -math.sin(th))
            peak = 0.011 * math.exp(-(((ang - 0.42) / 0.28) ** 2))
            center_dip = -0.026 * math.exp(-((ang / 0.25) ** 2))
            return _clamp(0.742 + (0.014 + peak + center_dip) * d_front, 0.720, 0.768)

        # Layer 1a: Snug Velvet Neck Choker (+4.2mm standoff)
        bm_chok = bmesh.new()
        _build_torso_garment(bm_chok, 0.836, 0.852, True, h, b, cm, 0.0042, 0.0045, bridge=True, n_rings=3, seg=22)
        _push_bmesh_standoff(bm_chok, bvh_core, 0.0038 + 0.0018)
        chok_obj = _new_mesh_obj("outfit_choker", bm_chok, mats["choker_dark"], col, root, solidify=0.0026)
        cloth_specs.append((chok_obj, 0.0038, True))

        # Layer 1b: Thigh-high stockings (subdivided + 6.5mm knee clearance)
        bm_stock = bmesh.new()
        for s in (1.0, -1.0):
            _build_limb_garment(bm_stock, T, True, h, b, s, "leg", 0.27, 0.74, off_start=0.0068, off_end=0.0065, seg=14, n_out=10)
        _push_bmesh_standoff(bm_stock, bvh_core, 0.0058 + 0.0020)
        stock_obj = _new_mesh_obj("outfit_stockings", bm_stock, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0028)
        cloth_specs.append((stock_obj, 0.0058, True))

        # Layer 1c: Slim inner undershorts tightly beneath skirt (+4.5mm standoff, 2.0mm thickness)
        bm_shorts = bmesh.new()
        _build_torso_garment(bm_shorts, 0.484, 0.574, True, h, b, cm, 0.0045, 0.0048, bridge=True, n_rings=5, seg=18)
        _push_bmesh_standoff(bm_shorts, bvh_core, 0.0038 + 0.0016)
        shorts_obj = _new_mesh_obj("outfit_undershorts", bm_shorts, mats["cloth_dark"], col, root, solidify=0.0020)
        cloth_specs.append((shorts_obj, 0.0038, True))
        bvh_shorts = BVHTree.FromPolygons([v.co.copy() for v in shorts_obj.data.vertices], [list(p.vertices) for p in shorts_obj.data.polygons])

        # Layer 2: Cupped Subsurf Sweetheart Corset Bodice + subtle waist-cinch gather ripples
        bm_bod = bmesh.new()
        _build_torso_garment(
            bm_bod, 0.614, 0.770, True, h, b, cm, 0.0108, 0.0142,
            bridge=True, z_hi_fn=_sweetheart_z_hi, n_rings=7, seg=24,
            underbust_bridge=False, cup_bust=True, fold_amp=0.0011 * h, fold_z=0.635,
        )
        _push_bmesh_standoff(bm_bod, bvh_core, 0.0095 + 0.0022)
        bod_obj = _new_mesh_obj("outfit_bodice", bm_bod, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0040, bevel=0.0005)
        cloth_specs.append((bod_obj, 0.0095, True))

        # Layer 3a: Trim 14-Panel Box-Pleated A-Line Skirt (pushed off BOTH bvh_shorts and bvh_core!)
        bm_skirt = bmesh.new()
        _build_free_pleated_skirt(bm_skirt, 0.408, 0.610, h, b, cm, pleats=14, pleat_amp=0.0044, waist_clear=0.0145, n_rings=4, seg=56)
        _push_bmesh_standoff(bm_skirt, bvh_shorts, 0.0055)
        _push_bmesh_standoff(bm_skirt, bvh_core, 0.0125 + 0.0022)
        skirt_obj = _new_mesh_obj("outfit_skirt", bm_skirt, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0038, bevel=0.0004)
        cloth_specs.append((skirt_obj, 0.0125, True))

        # Layer 3b: V-Dipped Tailored Crimson Belt (proud of skirt!) + Short Sleeve Cuff Rings
        bm_sash = bmesh.new()
        def _belt_z_lo(th):
            d_f = max(0.0, -math.sin(th))
            return 0.594 - 0.014 * (d_f ** 2.0)
        def _belt_z_hi(th):
            d_f = max(0.0, -math.sin(th))
            return 0.626 - 0.012 * (d_f ** 2.0)
        _build_torso_garment(bm_sash, 0.594, 0.626, True, h, b, cm, 0.0220, 0.0222,
                             bridge=True, z_lo_fn=_belt_z_lo, z_hi_fn=_belt_z_hi, n_rings=3, seg=22)
        _push_bmesh_standoff(bm_sash, bvh_core, 0.0200 + 0.0020)
        bm_cuff_sash = bmesh.new()
        for s in (1.0, -1.0):
            _build_limb_garment(bm_cuff_sash, T, True, h, b, s, "arm", 0.32, 0.37, off_start=0.0195, off_end=0.0205, seg=12, n_out=3, tailored_straight=False)
        _push_bmesh_standoff(bm_cuff_sash, bvh_full, 0.0170 + 0.0020)
        for f in bm_cuff_sash.faces:
            bm_sash.faces.new([bm_sash.verts.new(v.co) for v in f.verts])
        bm_cuff_sash.free()
        bmesh.ops.remove_doubles(bm_sash, verts=bm_sash.verts, dist=1e-5)
        sash_obj = _new_mesh_obj("outfit_waist_sash", bm_sash, mats["cloth_crimson"], col, root, subdiv=1, solidify=0.0040, bevel=0.0005)
        cloth_specs.append((sash_obj, 0.0200, True))

        # Layer 4a: Outer Cropped Ivory Bolero + Sculpted Shoulder Epaulette Sleeves
        bm_bol = bmesh.new()
        _build_open_coat_with_lapels(
            bm_bol, 0.772, 0.852, True, h, b, cm,
            half_gap_fn=lambda u: 0.76 - 0.28 * _smoothstep(0.0, 0.85, u),
            off_lo=0.0195, off_hi=0.0215, lapel_from_u=0.25, lapel_fold_m=0.011, n_rings=6, seg_u=14,
        )
        for s in (1.0, -1.0):
            _build_limb_garment(bm_bol, T, True, h, b, s, "arm", 0.00, 0.35, off_start=0.0115, off_end=0.0165,
                                seg=12, n_out=5, tailored_straight=False, shoulder_puff_m=0.0085)
        _push_bmesh_standoff(bm_bol, bvh_full, 0.0082 + 0.0020)
        bol_obj = _new_mesh_obj("outfit_bolero", bm_bol, mats["cloth_ivory"], col, root, subdiv=1, solidify=0.0042, bevel=0.0005)
        cloth_specs.append((bol_obj, 0.0082, False))

        # Layer 4b: Sleek Fitted Forearm Bracers hugging wrist taper
        bm_bracers = bmesh.new()
        for s in (1.0, -1.0):
            _build_limb_garment(bm_bracers, T, True, h, b, s, "arm", 0.60, 0.93, off_start=0.0075, off_end=0.0052,
                                seg=12, n_out=4, tailored_straight=False, elbow_flare_m=0.0022)
        _push_bmesh_standoff(bm_bracers, bvh_full, 0.0045 + 0.0018)
        brac_obj = _new_mesh_obj("outfit_bracers", bm_bracers, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0028, bevel=0.0004)
        cloth_specs.append((brac_obj, 0.0045, False))

        # Layer 5a: Hard-surface Unified One-Piece Sculpted Boots & Crisp Gold Trim
        bm_boot = bmesh.new()
        bm_gold = bmesh.new()
        _build_torso_garment(
            bm_gold, 0.614, 0.770, True, h, b, cm, 0.0176, 0.0180, bridge=True,
            z_lo_fn=lambda th: max(0.718, _sweetheart_z_hi(th) - 0.0065), z_hi_fn=_sweetheart_z_hi,
            n_rings=3, seg=36, cup_bust=True,
        )
        _build_free_pleated_skirt(
            bm_gold, 0.408, 0.610, h, b, cm, pleats=14, pleat_amp=0.0044,
            waist_clear=0.0145, u_slice=(0.0, 0.045), n_rings=2, seg=56, extra_rad=0.0045,
        )
        for s in (1.0, -1.0):
            _build_limb_garment(bm_gold, T, True, h, b, s, "leg", 0.268, 0.285, off_start=0.0062, off_end=0.0062, seg=14, n_out=2)
            _build_sculpted_boot(bm_boot, bm_gold, T, True, h, b, s, leg_u_top=0.61)
        _push_bmesh_standoff(bm_boot, bvh_core, 0.0055 + 0.0020)
        boot_obj = _new_mesh_obj("outfit_boots_fem", bm_boot, mats["leather_dark"], col, root, subdiv=1, bevel=0.0004)
        cloth_specs.append((boot_obj, 0.0055, True))

        _push_bmesh_standoff(bm_gold, bvh_core, 0.0055 + 0.0018)
        bm_arm_gold = bmesh.new()
        for s in (1.0, -1.0):
            _build_limb_garment(bm_arm_gold, T, True, h, b, s, "arm", 0.60, 0.63, off_start=0.0110, off_end=0.0110, seg=14, n_out=2)
        _push_bmesh_standoff(bm_arm_gold, bvh_full, 0.0085)
        for f in bm_arm_gold.faces:
            bm_gold.faces.new([bm_gold.verts.new(v.co) for v in f.verts])
        bm_arm_gold.free()
        bmesh.ops.remove_doubles(bm_gold, verts=bm_gold.verts, dist=1e-5)
        gold_obj = _new_mesh_obj("outfit_gold_trim", bm_gold, mats["gold_trim"], col, root, solidify=0.0020)
        cloth_specs.append((gold_obj, 0.0055, True))

        # Layer 5b: Beveled Octagonal Waist Buckle Frame & Faceted Choker/Belt Crimson Gems
        bm_emblem = bmesh.new()
        buckle_pt = torso_surface_point(0.605, -math.pi * 0.5, True, h, b, cm, extra_offset=0.0325, bridge=True)
        _add_beveled_frame(bm_emblem, buckle_pt, 0.016 * h, 0.013 * h, 0.006 * h, 0.0045 * h, rot_euler=(math.radians(-14.0), 0.0, 0.0))
        chok_pt = torso_surface_point(0.838, -math.pi * 0.5, True, h, b, cm, extra_offset=0.0095, bridge=True)
        _add_beveled_frame(bm_emblem, chok_pt, 0.0075 * h, 0.0075 * h, 0.0035 * h, 0.0025 * h, rot_euler=(0.0, math.radians(45.0), 0.0))
        _push_bmesh_standoff(bm_emblem, bvh_core, 0.0070)
        emb_obj = _new_mesh_obj("outfit_gold_emblem", bm_emblem, mats["gold_trim"], col, root)
        cloth_specs.append((emb_obj, 0.0070, True))

        bm_gems = bmesh.new()
        _add_faceted_gem(bm_gems, buckle_pt + Vector((0, -0.002 * h, 0)), 0.0085 * h, 0.0055 * h, 0.0075 * h, rot_euler=(math.radians(-14.0), 0.0, 0.0))
        _add_faceted_gem(bm_gems, chok_pt + Vector((0, -0.0020 * h, -0.003 * h)), 0.0050 * h, 0.0040 * h, 0.0065 * h, sides=4)
        _push_bmesh_standoff(bm_gems, bvh_core, 0.0060)
        gem_obj = _new_mesh_obj("outfit_gems", bm_gems, mats["gem_crimson"], col, root)
        cloth_specs.append((gem_obj, 0.0060, True))
    else:
        # Layer 1: Inner Tunic Shirt with Raised Open Stand Collar & waist gather folds
        bm_shirt = bmesh.new()
        _build_torso_garment(bm_shirt, 0.548, 0.858, False, h, b, cm, 0.0120, 0.0125, bridge=True, n_rings=7, seg=20, fold_amp=0.0010 * h, fold_z=0.61)
        _push_bmesh_standoff(bm_shirt, bvh_core, 0.0105 + 0.0022)
        shirt_obj = _new_mesh_obj("outfit_undershirt", bm_shirt, mats["cloth_dark"], col, root, subdiv=1, solidify=0.0035)
        cloth_specs.append((shirt_obj, 0.0105, True))

        # Layer 2: Tailored Subsurf All-Quad Navy Trousers tucked inside boot shafts
        bm_pants = bmesh.new()
        _build_tailored_male_trousers(bm_pants, T, h, b, cm)
        _push_bmesh_standoff(bm_pants, bvh_core, 0.0060 + 0.0020)
        pants_obj = _new_mesh_obj("outfit_trousers", bm_pants, mats["cloth_navy"], col, root, subdiv=1, solidify=0.0040, bevel=0.0005)
        cloth_specs.append((pants_obj, 0.0060, True))
        bvh_pants = BVHTree.FromPolygons([v.co.copy() for v in pants_obj.data.vertices], [list(p.vertices) for p in pants_obj.data.polygons])

        # Layer 3: Belt (core BVH), Tapered Fingerless Gloves (full BVH) & Unified Sculpted Combat Boots
        bm_lth_shells = bmesh.new()
        _build_torso_garment(bm_lth_shells, 0.576, 0.610, False, h, b, cm, 0.0185, 0.0185, bridge=True, n_rings=3, seg=18)
        _push_bmesh_standoff(bm_lth_shells, bvh_core, 0.0140 + 0.0020)
        bm_gloves = bmesh.new()
        for s in (1.0, -1.0):
            _build_limb_garment(bm_gloves, T, False, h, b, s, "arm", 0.78, 0.99, off_start=0.0105, off_end=0.0060, seg=10, n_out=4, tailored_straight=False)
        _push_bmesh_standoff(bm_gloves, bvh_full, 0.0055 + 0.0020)
        for f in bm_gloves.faces:
            bm_lth_shells.faces.new([bm_lth_shells.verts.new(v.co) for v in f.verts])
        bm_gloves.free()
        bmesh.ops.remove_doubles(bm_lth_shells, verts=bm_lth_shells.verts, dist=1e-5)
        lth_sh_obj = _new_mesh_obj("outfit_leather_shells", bm_lth_shells, mats["leather_dark"], col, root, subdiv=1, solidify=0.0036, bevel=0.0005)
        cloth_specs.append((lth_sh_obj, 0.0055, False))

        bm_lth_solid = bmesh.new()
        bm_gold = bmesh.new()
        _add_chest_baldric(bm_lth_solid, h, b, cm)
        pouch_pt = torso_surface_point(0.558, -0.18, False, h, b, cm, extra_offset=0.048, bridge=True)
        _add_box_pouch(bm_lth_solid, pouch_pt, 0.024 * h, 0.018 * h, 0.038 * h, rot_euler=(0.0, 0.0, math.radians(78.0)))
        for s in (1.0, -1.0):
            _build_sculpted_boot(bm_lth_solid, bm_gold, T, False, h, b, s, leg_u_top=0.61)
        _push_bmesh_standoff(bm_lth_solid, bvh_core, 0.0050 + 0.0018)
        lth_so_obj = _new_mesh_obj("outfit_leather_solid", bm_lth_solid, mats["leather_dark"], col, root, subdiv=1, bevel=0.0004)
        cloth_specs.append((lth_so_obj, 0.0050, True))

        # Layer 4: Smooth Subsurf Outer Open Heroic Longcoat (+24.5..42mm torso stand-off & shoulder caps!)
        bm_jkt = bmesh.new()
        _build_open_coat_with_lapels(
            bm_jkt, 0.478, 0.838, False, h, b, cm,
            half_gap_fn=lambda u: 0.25 + 0.17 * _smoothstep(0.60, 1.0, u),
            off_lo=0.042, off_hi=0.0245, lapel_from_u=0.45, lapel_fold_m=0.016, n_rings=10, seg_u=16,
        )
        _push_bmesh_standoff(bm_jkt, bvh_pants, 0.0060)
        for s in (1.0, -1.0):
            _build_limb_garment(
                bm_jkt, T, False, h, b, s, "arm", 0.00, 0.77,
                off_start=0.0135, off_end=0.0155, seg=12, n_out=6,
                tailored_straight=False, shoulder_puff_m=0.0075, cuff_bell_m=0.0035,
            )
        _push_bmesh_standoff(bm_jkt, bvh_full, 0.0125 + 0.0022)
        jkt_obj = _new_mesh_obj("outfit_jacket", bm_jkt, mats["cloth_slate"], col, root, subdiv=1, solidify=0.0048, bevel=0.0006)
        cloth_specs.append((jkt_obj, 0.0125, False))

        # Raised Stand Coat Collar & Wide Folded Open Sleeve Cuffs (crimson trim!)
        bm_crim = bmesh.new()
        _build_open_coat_with_lapels(
            bm_crim, 0.818, 0.860, False, h, b, cm,
            half_gap_fn=lambda u: 0.42,
            off_lo=0.0315, off_hi=0.0295, lapel_from_u=0.0, lapel_fold_m=0.011, n_rings=3, seg_u=14,
        )
        for s in (1.0, -1.0):
            _build_limb_garment(bm_crim, T, False, h, b, s, "arm", 0.71, 0.79, off_start=0.0205, off_end=0.0235, seg=12, n_out=3, tailored_straight=False)
        _push_bmesh_standoff(bm_crim, bvh_full, 0.0185 + 0.0020)
        crim_obj = _new_mesh_obj("outfit_crimson_trim", bm_crim, mats["cloth_crimson"], col, root, subdiv=1, solidify=0.0036)
        cloth_specs.append((crim_obj, 0.0185, False))

        # Gold Boot Trim & Hard-surface Beveled Belt/Baldric Buckle Frames
        _push_bmesh_standoff(bm_gold, bvh_core, 0.0180)
        gold_obj = _new_mesh_obj("outfit_gold_straps", bm_gold, mats["gold_trim"], col, root, solidify=0.0024)
        cloth_specs.append((gold_obj, 0.0180, True))

        bm_buckles = bmesh.new()
        buckle_pt = torso_surface_point(0.593, -math.pi * 0.5, False, h, b, cm, extra_offset=0.0245, bridge=True)
        _add_beveled_frame(bm_buckles, buckle_pt, 0.021 * h, 0.014 * h, 0.007 * h, 0.005 * h)
        clasp_pt = torso_surface_point(0.692, -math.pi * 0.5, False, h, b, cm, extra_offset=0.0215, bridge=True)
        _add_beveled_frame(bm_buckles, clasp_pt, 0.013 * h, 0.016 * h, 0.006 * h, 0.004 * h, rot_euler=(0.0, math.radians(15.0), 0.0))
        _push_bmesh_standoff(bm_buckles, bvh_core, 0.0170)
        buck_obj = _new_mesh_obj("outfit_gold_buckles", bm_buckles, mats["gold_trim"], col, root)
        cloth_specs.append((buck_obj, 0.0170, True))

        bm_gems = bmesh.new()
        _add_faceted_gem(bm_gems, clasp_pt + Vector((0, -0.002 * h, 0)), 0.0065 * h, 0.0045 * h, 0.0085 * h, sides=4)
        _push_bmesh_standoff(bm_gems, bvh_core, 0.0170)
        gem_obj = _new_mesh_obj("outfit_gems", bm_gems, mats["gem_crimson"], col, root)
        cloth_specs.append((gem_obj, 0.0170, True))

    # Verify strictly positive post-bake air gaps across every garment layer without deforming hems/belts
    _verify_and_guard_standoff(bvh_core, bvh_full, cloth_specs)
    return [obj for obj, _gap, _core in cloth_specs]


def build_full_character_style(plan, body_part, col, root, make_material_fn):
    """Build wave-free BVH-fitted anime face, organic Subsurf hair, and standalone stand-off clothing/armor layers."""
    T = body_part["proportions"]
    fem = (body_part.get("body_type") == "anime_female")
    h = float(body_part.get("height", 1.68 if fem else 1.82))
    heads = float(body_part.get("heads", 7.65 if fem else 7.55))
    b = float(body_part.get("build_b", 1.0))
    cm = float(body_part.get("build_cm", 1.0))

    mats = {}
    for k, v in STYLE_MATERIALS.items():
        m = make_material_fn(k, v)
        m["style_mat_key"] = k
        mats[k] = m

    body_obj = next((o for o in col.objects if o.name == "body"), None)
    if body_obj and body_obj.data:
        skin_key = "skin_fem" if fem else "skin_male"
        body_obj.data.materials.clear()
        body_obj.data.materials.append(mats[skin_key])
        body_obj["style_mat_key"] = skin_key

    style_variant = resolve_style_variant(plan)
    created = []
    created += _build_face_parts(body_obj, T, fem, h, heads, col, root, mats)
    created += _build_hair(T, fem, h, heads, col, root, mats)
    created += _build_clothes_parts(body_obj, T, fem, h, b, cm, col, root, mats, style_variant=style_variant)
    return created
