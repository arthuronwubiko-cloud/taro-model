"""Headless Cycles UV-atlas baking + De-AI numpy PBR texture synthesis for anime character GLBs.
Bakes 3D raytraced Ambient Occlusion (R), Micro-Roughness (G), Metallic (B), OpenGL (+Y) Sobel Normal maps,
and rich non-chalk De-AI sRGB BaseColor textures packed directly inside the exported glTF 2.0 binary.
"""
import math
import os
import bpy
import numpy as np
from mathutils import Vector

from anime_body_builder import head_frame, head_y_offset


STYLE_MAT_ORDER = [
    "skin_fem",      # 1
    "skin_male",     # 2
    "hair_fem",      # 3
    "hair_male",     # 4
    "eye_white",     # 5
    "eye_iris_f",    # 6
    "eye_iris_m",    # 7
    "eye_dark",      # 8
    "lip_fem",       # 9
    "lip_male",      # 10
    "cloth_navy",    # 11
    "cloth_ivory",   # 12
    "cloth_crimson", # 13
    "cloth_slate",   # 14
    "cloth_dark",    # 15
    "choker_dark",   # 16
    "leather_dark",  # 17
    "gold_trim",     # 18
    "gem_crimson",   # 19
    "mouth_cavity",  # 20
    "armor_steel",   # 21
    "cloth_tan",     # 22
]
STYLE_MAT_TO_ID = {name: i + 1 for i, name in enumerate(STYLE_MAT_ORDER)}


def _linear_to_srgb(arr):
    c = np.clip(arr, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * (np.power(np.maximum(c, 1e-7), 1.0 / 2.4)) - 0.055)


def _hash_noise_2d(u, v, freq, seed=0.0):
    """Smooth continuous value noise on 2D coordinates (avoiding raw Python loops)."""
    x = u * freq + seed * 17.31
    y = v * freq + seed * 31.73
    ix = np.floor(x)
    iy = np.floor(y)
    fx = x - ix
    fy = y - iy
    wx = fx * fx * (3.0 - 2.0 * fx)
    wy = fy * fy * (3.0 - 2.0 * fy)

    def _h(a, b):
        val = np.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453
        return val - np.floor(val)

    n00 = _h(ix, iy)
    n10 = _h(ix + 1.0, iy)
    n01 = _h(ix, iy + 1.0)
    n11 = _h(ix + 1.0, iy + 1.0)
    nx0 = n00 * (1.0 - wx) + n10 * wx
    nx1 = n01 * (1.0 - wx) + n11 * wx
    return nx0 * (1.0 - wy) + nx1 * wy


def _dilate_mask(rgb_or_gray, mask, iters=3):
    """Fill pixels outside UV islands from nearest valid neighbors to eliminate mipmap seam halos."""
    out = rgb_or_gray.copy()
    valid = mask.copy()
    is_2d = (out.ndim == 2)
    for _ in range(iters):
        if np.all(valid):
            break
        fill_mask = ~valid
        acc = np.zeros_like(out)
        cnt = np.zeros(valid.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sv = np.roll(np.roll(valid, dy, axis=0), dx, axis=1)
            so = np.roll(np.roll(out, dy, axis=0), dx, axis=1)
            w = sv.astype(np.float32)
            cnt += w
            acc += so if is_2d else so * w[..., None]
        if not is_2d:
            cnt_b = cnt[..., None]
            upd = fill_mask & (cnt > 0)
            out[upd] = (acc / np.maximum(cnt_b, 1.0))[upd]
        else:
            upd = fill_mask & (cnt > 0)
            out[upd] = (acc / np.maximum(cnt, 1.0))[upd]
        valid = valid | (cnt > 0)
    return out


def _get_or_create_uv(mesh):
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active
    return uv_layer


def _pack_character_uvs(mesh_objs, is_bare=False):
    """Pack non-iris character meshes via smart_project while keeping custom_iris_uv corner clean."""
    project_objs = [o for o in mesh_objs if not o.get("custom_iris_uv") and len(o.data.polygons) > 0]
    if not project_objs:
        return

    for o in project_objs:
        _get_or_create_uv(o.data)

    bpy.ops.object.select_all(action="DESELECT")
    for o in project_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = project_objs[0]

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=math.radians(66.0),
        island_margin=0.015,
        area_weight=0.0,
        correct_aspect=True,
        scale_to_bounds=True,
    )
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")

    # Reserve bottom-left [0.00, 0.25]^2 for analytical iris artwork when clothed; use full padded [0.01, 0.99]^2 when bare
    v_min = 0.008 if is_bare else 0.258
    v_span = 0.984 if is_bare else 0.734
    u_min = 0.006
    u_span = 0.988
    for o in project_objs:
        uv_layer = o.data.uv_layers.active
        n_loops = len(uv_layer.data)
        if n_loops == 0:
            continue
        buf = np.empty(n_loops * 2, dtype=np.float32)
        uv_layer.data.foreach_get("uv", buf)
        uvs = buf.reshape((-1, 2))
        uvs[:, 0] = u_min + uvs[:, 0] * u_span
        uvs[:, 1] = v_min + uvs[:, 1] * v_span
        uv_layer.data.foreach_set("uv", buf)


def _create_tmp_emit_mat(name, bake_img, id_val=None, bb_min=None, inv_span=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bake_img
    tex.select = True
    nt.nodes.active = tex
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])

    if id_val is not None:
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        cmb = nt.nodes.new("ShaderNodeCombineXYZ")
        cmb.inputs["X"].default_value = float(id_val) / 32.0
        nt.links.new(geo.outputs["Pointiness"], cmb.inputs["Y"])
        cmb.inputs["Z"].default_value = 0.0
        nt.links.new(cmb.outputs["Vector"], emit.inputs["Color"])
    elif bb_min is not None and inv_span is not None:
        geom = nt.nodes.new("ShaderNodeNewGeometry")
        sub = nt.nodes.new("ShaderNodeVectorMath")
        sub.operation = "SUBTRACT"
        sub.inputs[1].default_value = (float(bb_min.x), float(bb_min.y), float(bb_min.z))
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = (float(inv_span.x), float(inv_span.y), float(inv_span.z))
        nt.links.new(geom.outputs["Position"], sub.inputs[0])
        nt.links.new(sub.outputs["Vector"], mul.inputs[0])
        nt.links.new(mul.outputs["Vector"], emit.inputs["Color"])
    return mat


def _bake_proxy_passes(mesh_objs, tex_size, fem, col):
    """Join character duplicates into temporary proxy and bake Material ID, World Position & 3D AO."""
    all_pts = []
    dup_objs = []
    tmp_mats = {}
    tmp_meshes = []

    for o in mesh_objs:
        if o.type != "MESH" or len(o.data.polygons) == 0:
            continue
        mw = o.matrix_world
        for v in o.data.vertices:
            all_pts.append(mw @ v.co)

    bb_min = Vector((min(p.x for p in all_pts), min(p.y for p in all_pts), min(p.z for p in all_pts)))
    bb_max = Vector((max(p.x for p in all_pts), max(p.y for p in all_pts), max(p.z for p in all_pts)))
    span = Vector((max(bb_max.x - bb_min.x, 1e-4), max(bb_max.y - bb_min.y, 1e-4), max(bb_max.z - bb_min.z, 1e-4)))
    inv_span = Vector((1.0 / span.x, 1.0 / span.y, 1.0 / span.z))

    def _resolve_mat_key(o):
        k = o.get("style_mat_key")
        if k in STYLE_MAT_TO_ID:
            return k
        if o.data.materials and o.data.materials[0] is not None:
            mk = o.data.materials[0].get("style_mat_key") or o.data.materials[0].name
            if mk in STYLE_MAT_TO_ID:
                return mk
        return "skin_fem" if fem else "skin_male"

    # Images for the 3 headless Cycles bakes
    bake_id = bpy.data.images.new("_tmp_bake_id", tex_size, tex_size, alpha=True, float_buffer=True)
    bake_id.colorspace_settings.name = "Non-Color"
    bake_pos = bpy.data.images.new("_tmp_bake_pos", tex_size, tex_size, alpha=True, float_buffer=True)
    bake_pos.colorspace_settings.name = "Non-Color"
    bake_ao = bpy.data.images.new("_tmp_bake_ao", tex_size, tex_size, alpha=True, float_buffer=False)
    bake_ao.colorspace_settings.name = "Non-Color"
    bake_ao.pixels.foreach_set(np.ones(tex_size * tex_size * 4, dtype=np.float32))

    # Build temporary emit materials keyed by style_mat_key
    for o in mesh_objs:
        if o.type != "MESH" or len(o.data.polygons) == 0:
            continue
        k = _resolve_mat_key(o)
        if k not in tmp_mats:
            tmp_mats[k] = _create_tmp_emit_mat(f"_tmp_bake_mat_{k}", bake_id, id_val=STYLE_MAT_TO_ID[k])
        mc = o.data.copy()
        tmp_meshes.append(mc)
        mc.materials.clear()
        mc.materials.append(tmp_mats[k])
        for p in mc.polygons:
            p.material_index = 0
        dup = bpy.data.objects.new(f"_tmp_dup_{o.name}", mc)
        dup.matrix_world = o.matrix_world.copy()
        col.objects.link(dup)
        dup_objs.append(dup)

    bpy.ops.object.select_all(action="DESELECT")
    for d in dup_objs:
        d.select_set(True)
    bpy.context.view_layer.objects.active = dup_objs[0]
    bpy.ops.object.join()
    proxy = bpy.context.active_object

    sc = bpy.context.scene
    orig_engine = sc.render.engine
    orig_dev = sc.cycles.device
    orig_samples = sc.cycles.samples
    orig_denoise = sc.cycles.use_denoising
    orig_clear = sc.render.bake.use_clear
    orig_margin = sc.render.bake.margin

    try:
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.use_denoising = False
        sc.cycles.use_adaptive_sampling = False
        sc.render.bake.margin = 4

        # Pass 1: Semantic Material ID (1 sample EMIT)
        sc.cycles.samples = 1
        sc.render.bake.use_clear = True
        bpy.ops.object.bake(type="EMIT", margin=4, use_clear=True)
        raw_id = np.empty(tex_size * tex_size * 4, dtype=np.float32)
        bake_id.pixels.foreach_get(raw_id)
        id_img = raw_id.reshape((tex_size, tex_size, 4))

        # Pass 2: Normalized 3D World Position (1 sample EMIT)
        for k, mat in tmp_mats.items():
            nt = mat.node_tree
            nt.nodes.clear()
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            emit = nt.nodes.new("ShaderNodeEmission")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bake_pos
            tex.select = True
            nt.nodes.active = tex
            geom = nt.nodes.new("ShaderNodeNewGeometry")
            sub = nt.nodes.new("ShaderNodeVectorMath")
            sub.operation = "SUBTRACT"
            sub.inputs[1].default_value = (float(bb_min.x), float(bb_min.y), float(bb_min.z))
            mul = nt.nodes.new("ShaderNodeVectorMath")
            mul.operation = "MULTIPLY"
            mul.inputs[1].default_value = (float(inv_span.x), float(inv_span.y), float(inv_span.z))
            nt.links.new(geom.outputs["Position"], sub.inputs[0])
            nt.links.new(sub.outputs["Vector"], mul.inputs[0])
            nt.links.new(mul.outputs["Vector"], emit.inputs["Color"])
            nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])

        bpy.ops.object.bake(type="EMIT", margin=4, use_clear=True)
        raw_pos = np.empty(tex_size * tex_size * 4, dtype=np.float32)
        bake_pos.pixels.foreach_get(raw_pos)
        pos_img = raw_pos.reshape((tex_size, tex_size, 4))

        # Pass 3: Raytraced 3D Ambient Occlusion (must use use_clear=False and pre-filled 1.0 buffer!)
        for k, mat in tmp_mats.items():
            nt = mat.node_tree
            nt.nodes.clear()
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bake_ao
            tex.select = True
            nt.nodes.active = tex
            nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        sc.cycles.samples = 14
        sc.cycles.use_denoising = False
        sc.render.bake.use_clear = False
        bpy.ops.object.bake(type="AO", margin=4, use_clear=False)
        raw_ao = np.empty(tex_size * tex_size * 4, dtype=np.float32)
        bake_ao.pixels.foreach_get(raw_ao)
        ao_img = raw_ao.reshape((tex_size, tex_size, 4))[..., 0].copy()
        print(f"BAKE_AO_STATS: min={ao_img.min():.3f} max={ao_img.max():.3f} mean={ao_img.mean():.3f}")
    finally:
        sc.render.engine = orig_engine
        sc.cycles.device = orig_dev
        sc.cycles.samples = orig_samples
        sc.cycles.use_denoising = orig_denoise
        sc.render.bake.use_clear = orig_clear
        sc.render.bake.margin = orig_margin

        bpy.data.objects.remove(proxy, do_unlink=True)
        for m in tmp_meshes:
            if m.users == 0:
                bpy.data.meshes.remove(m)
        for m in tmp_mats.values():
            bpy.data.materials.remove(m, do_unlink=True)
        for img in (bake_id, bake_pos, bake_ao):
            bpy.data.images.remove(img, do_unlink=True)

    return id_img, pos_img, ao_img, bb_min, span


def _synthesize_de_ai_pbr(tex_size, id_img, pos_img, ao_img, bb_min, span, T, fem, h, heads, is_bare):
    """Synthesize De-AI warm peach subsurface skin, twill weave, hair striations, worn leather, brushed gold & jewel iris."""
    W = H = tex_size
    u_1d = (np.arange(W, dtype=np.float32) + 0.5) / W
    v_1d = (np.arange(H, dtype=np.float32) + 0.5) / H
    u_grid, v_grid = np.meshgrid(u_1d, v_1d)

    mat_id = np.rint(id_img[..., 0] * 32.0).astype(np.int32)
    valid = (id_img[..., 3] > 0.25) & (mat_id > 0)

    wx = pos_img[..., 0] * span.x + bb_min.x
    wy = pos_img[..., 1] * span.y + bb_min.y
    wz = pos_img[..., 2] * span.z + bb_min.z
    zn = wz / max(h, 1e-4)

    ao = np.clip(ao_img, 0.0, 1.0)
    base_lin = np.full((H, W, 3), 0.18, dtype=np.float32)
    rough = np.full((H, W), 0.72, dtype=np.float32)
    metal = np.zeros((H, W), dtype=np.float32)
    height = np.zeros((H, W), dtype=np.float32)

    # Precompute multi-scale noise & fabric grain fields
    n_micro = _hash_noise_2d(u_grid, v_grid, 380.0, seed=1.1) - 0.5
    n_mid = _hash_noise_2d(u_grid, v_grid, 95.0, seed=2.7) - 0.5
    n_pebble = _hash_noise_2d(u_grid, v_grid, 220.0, seed=4.3)
    n_pebble2 = _hash_noise_2d(u_grid, v_grid, 440.0, seed=7.9)
    pebble = (np.abs(n_pebble - 0.5) * 2.0) * 0.65 + n_pebble2 * 0.35

    # 4x4 diagonal twill cloth weave + orthogonal warp/weft grain
    px = u_grid * float(W)
    py = v_grid * float(H)
    twill_diag = np.sin(2.0 * math.pi * (px + py) / 4.0)
    weft_grid = np.sin(2.0 * math.pi * px / 2.6) * 0.5 + np.sin(2.0 * math.pi * py / 2.6) * 0.5
    cloth_grain = np.clip(0.65 * twill_diag + 0.35 * weft_grid, -1.0, 1.0)

    # Pointiness 3D curvature mask baked in id_img Green channel
    pt_raw = id_img[..., 1]
    pt_c = np.where(pt_raw > 0.05, pt_raw, 0.5)
    edge_wear_pt = np.clip((pt_c - 0.506) * 28.0, 0.0, 1.0)

    # 1. Warm Anime Peach Skin + 3D World-Space Subsurface Cheek/Nose/Ear/Elbow/Knee Blush + Warm Sienna AO
    h_sc, chin_z, head_h, cz = head_frame(T, fem, h, heads)
    yc = head_y_offset(h)
    z_cheek = chin_z + 0.335 * head_h
    z_nose = chin_z + 0.295 * head_h
    z_ear = chin_z + 0.42 * head_h
    d_cheek_L = np.sqrt(((wx - 0.041 * h_sc) / (0.026 * h_sc)) ** 2 + ((wz - z_cheek) / (0.017 * h_sc)) ** 2 + ((wy - (yc - 0.068 * h_sc)) / (0.036 * h_sc)) ** 2)
    d_cheek_R = np.sqrt(((wx + 0.041 * h_sc) / (0.026 * h_sc)) ** 2 + ((wz - z_cheek) / (0.017 * h_sc)) ** 2 + ((wy - (yc - 0.068 * h_sc)) / (0.036 * h_sc)) ** 2)
    d_nose = np.sqrt((wx / (0.012 * h_sc)) ** 2 + ((wz - z_nose) / (0.014 * h_sc)) ** 2 + ((wy - (yc - 0.095 * h_sc)) / (0.025 * h_sc)) ** 2)
    d_ear = np.sqrt(((np.abs(wx) - 0.092 * h_sc) / (0.022 * h_sc)) ** 2 + ((wz - z_ear) / (0.026 * h_sc)) ** 2 + ((wy - yc) / (0.026 * h_sc)) ** 2)
    d_elbow = np.sqrt(((np.abs(wx) - 0.145 * h) / (0.032 * h)) ** 2 + ((zn - 0.652) / 0.026) ** 2 + (wy / (0.040 * h)) ** 2)
    d_knee = np.sqrt(((np.abs(wx) - 0.068 * h) / (0.040 * h)) ** 2 + ((zn - 0.295) / 0.028) ** 2 + (wy / (0.055 * h)) ** 2)

    blush_mask = np.maximum(np.exp(-d_cheek_L ** 2), np.exp(-d_cheek_R ** 2))
    nose_blush = 0.65 * np.exp(-d_nose ** 2)
    ear_blush = 0.70 * np.exp(-d_ear ** 2)
    elbow_blush = 0.48 * np.exp(-d_elbow ** 2)
    knee_blush = 0.55 * np.exp(-d_knee ** 2)
    subsurf_warm = np.clip(blush_mask * 0.85 + nose_blush + ear_blush + elbow_blush + knee_blush, 0.0, 1.0)

    for mk, skin_lin, r_skin in (
        ("skin_fem",  np.array([0.89, 0.58, 0.46], dtype=np.float32), 0.44),
        ("skin_male", np.array([0.81, 0.50, 0.39], dtype=np.float32), 0.46),
    ):
        m = valid & (mat_id == STYLE_MAT_TO_ID[mk])
        if np.any(m):
            coral = np.array([0.92, 0.38, 0.32], dtype=np.float32)
            col = skin_lin[None, None, :] * (1.0 - 0.24 * subsurf_warm[..., None]) + coral[None, None, :] * (0.24 * subsurf_warm[..., None])
            ao_warm = np.array([0.68, 0.32, 0.23], dtype=np.float32)
            shadow_blend = np.clip((1.0 - ao) * 0.72, 0.0, 0.58)[..., None]
            col = col * (1.0 - shadow_blend) + (col * ao_warm[None, None, :]) * shadow_blend
            col += n_mid[..., None] * 0.002
            base_lin[m] = col[m]
            rough[m] = (r_skin + 0.04 * (1.0 - ao))[m]
            height[m] = 0.0

    # 2. Directional Strand Hair + Crown Specular Band
    ang_h = np.arctan2(wy - yc, wx)
    hair_strands = np.sin(ang_h * 96.0 + n_mid * 4.5) * 0.55 + np.sin((wx + wy) * 260.0) * 0.45
    z_crown = cz + head_h * 0.23
    crown_band = np.exp(-(((wz - z_crown) / (0.042 * h_sc)) ** 2)) * np.clip((ao - 0.35) / 0.65, 0.0, 1.0)
    for mk, h_lin, h_hi, r_hair in (
        ("hair_fem",  np.array([0.055, 0.098, 0.31], dtype=np.float32), np.array([0.16, 0.30, 0.68], dtype=np.float32), 0.36),
        ("hair_male", np.array([0.055, 0.068, 0.115], dtype=np.float32), np.array([0.15, 0.19, 0.30], dtype=np.float32), 0.38),
    ):
        m = valid & (mat_id == STYLE_MAT_TO_ID[mk])
        if np.any(m):
            ao_h = (0.40 + 0.60 * ao)[..., None]
            col = h_lin[None, None, :] * ao_h * (1.0 + 0.12 * hair_strands[..., None] + 0.05 * n_mid[..., None])
            col = col + h_hi[None, None, :] * (0.42 * crown_band[..., None])
            base_lin[m] = col[m]
            rough[m] = (r_hair - 0.06 * crown_band + 0.04 * (1.0 - ao))[m]
            metal[m] = 0.05
            height[m] = (0.028 * hair_strands)[m]

    # 3. Woven De-AI Fabric Materials (4x4 twill + curvature piping highlights + AO seam depth)
    cloth_palette = {
        "cloth_navy":    (np.array([0.065, 0.118, 0.285], dtype=np.float32), 0.84),
        "cloth_ivory":   (np.array([0.845, 0.765, 0.655], dtype=np.float32), 0.85),
        "cloth_crimson": (np.array([0.540, 0.062, 0.108], dtype=np.float32), 0.81),
        "cloth_slate":   (np.array([0.120, 0.178, 0.320], dtype=np.float32), 0.84),
        "cloth_dark":    (np.array([0.045, 0.052, 0.088], dtype=np.float32), 0.86),
        "choker_dark":   (np.array([0.032, 0.028, 0.052], dtype=np.float32), 0.80),
        "cloth_tan":     (np.array([0.460, 0.310, 0.175], dtype=np.float32), 0.84),
    }
    for mk, (c_lin, r_c) in cloth_palette.items():
        m = valid & (mat_id == STYLE_MAT_TO_ID[mk])
        if np.any(m):
            ao_c = (0.44 + 0.56 * ao)[..., None]
            seam_hi = np.clip(c_lin * 1.24, 0.0, 1.0)
            col = c_lin[None, None, :] * ao_c * (1.0 + 0.055 * cloth_grain[..., None] + 0.035 * n_mid[..., None])
            col = col * (1.0 - 0.18 * edge_wear_pt[..., None]) + seam_hi[None, None, :] * (0.18 * edge_wear_pt[..., None])
            base_lin[m] = col[m]
            rough[m] = np.clip(r_c + 0.04 * (1.0 - ao) + 0.03 * cloth_grain, 0.76, 0.92)[m]
            height[m] = (0.018 * cloth_grain + 0.006 * n_mid)[m]

    # 4. Pebbled Boot/Belt Leather + Pointiness Edge Wear + Outsole Rubber Grounding
    m_lth = valid & (mat_id == STYLE_MAT_TO_ID["leather_dark"])
    if np.any(m_lth):
        lth_lin = np.array([0.145, 0.068, 0.042], dtype=np.float32)
        edge_tan = np.array([0.275, 0.148, 0.088], dtype=np.float32)
        wear = np.clip(edge_wear_pt * 0.72 + np.clip((ao - 0.80) / 0.20, 0.0, 1.0) * 0.28 * np.clip(pebble, 0.0, 1.0), 0.0, 1.0)
        sole_mask = np.clip((0.013 - zn) / 0.008, 0.0, 1.0)
        col = lth_lin[None, None, :] * (0.40 + 0.60 * ao)[..., None] * (0.90 + 0.20 * pebble[..., None])
        col = col * (1.0 - 0.45 * wear[..., None]) + edge_tan[None, None, :] * (0.45 * wear[..., None])
        col = col * (1.0 - 0.65 * sole_mask[..., None]) + np.array([0.03, 0.03, 0.035], dtype=np.float32)[None, None, :] * (0.65 * sole_mask[..., None])
        base_lin[m_lth] = col[m_lth]
        rough[m_lth] = np.clip(0.42 + 0.14 * pebble + 0.28 * sole_mask - 0.08 * edge_wear_pt, 0.34, 0.85)[m_lth]
        metal[m_lth] = (0.05 * (1.0 - sole_mask))[m_lth]
        height[m_lth] = (0.026 * pebble + 0.012 * np.sin(wz * 220.0) * sole_mask)[m_lth]

    # 5. Brushed Forged Gold Trim & Buckle Frames + Burnished Steel Hero Armor
    m_gold = valid & (mat_id == STYLE_MAT_TO_ID["gold_trim"])
    if np.any(m_gold):
        gold_lin = np.array([0.92, 0.65, 0.18], dtype=np.float32)
        patina = np.array([0.28, 0.18, 0.06], dtype=np.float32)
        brush = np.sin(py * 1.4 + n_mid * 3.0) * 0.5 + n_micro * 0.5
        crevice = np.clip((0.72 - ao) / 0.42, 0.0, 1.0)
        col = gold_lin[None, None, :] * (1.0 + 0.06 * brush[..., None] + 0.10 * edge_wear_pt[..., None])
        col = col * (1.0 - 0.55 * crevice[..., None]) + patina[None, None, :] * (0.55 * crevice[..., None])
        base_lin[m_gold] = np.clip(col, 0.0, 1.0)[m_gold]
        rough[m_gold] = np.clip(0.24 + 0.10 * crevice - 0.05 * edge_wear_pt + 0.04 * brush, 0.16, 0.48)[m_gold]
        metal[m_gold] = 0.88
        height[m_gold] = (0.014 * brush)[m_gold]

    m_stl = valid & (mat_id == STYLE_MAT_TO_ID["armor_steel"])
    if np.any(m_stl):
        stl_lin = np.array([0.52, 0.57, 0.66], dtype=np.float32)
        stl_hi = np.array([0.86, 0.90, 0.96], dtype=np.float32)
        stl_pat = np.array([0.16, 0.18, 0.24], dtype=np.float32)
        brush = np.sin(py * 1.2 + px * 0.5 + n_mid * 4.0) * 0.5 + n_micro * 0.5
        crevice = np.clip((0.76 - ao) / 0.46, 0.0, 1.0)
        col = stl_lin[None, None, :] * (1.0 + 0.08 * brush[..., None])
        col = col * (1.0 - 0.52 * crevice[..., None]) + stl_pat[None, None, :] * (0.52 * crevice[..., None])
        col = col * (1.0 - 0.48 * edge_wear_pt[..., None]) + stl_hi[None, None, :] * (0.48 * edge_wear_pt[..., None])
        base_lin[m_stl] = np.clip(col, 0.0, 1.0)[m_stl]
        rough[m_stl] = np.clip(0.24 + 0.14 * crevice - 0.08 * edge_wear_pt + 0.04 * brush, 0.14, 0.52)[m_stl]
        metal[m_stl] = 0.88
        height[m_stl] = (0.014 * brush)[m_stl]

    # 6. Faceted Gem Accents
    m_gem = valid & (mat_id == STYLE_MAT_TO_ID["gem_crimson"])
    if np.any(m_gem):
        gem_lin = np.array([0.78, 0.05, 0.14], dtype=np.float32)
        fire = np.array([0.98, 0.28, 0.36], dtype=np.float32)
        rim = np.clip(ao, 0.3, 1.0)
        base_lin[m_gem] = (gem_lin[None, None, :] * 0.65 + fire[None, None, :] * 0.35 * rim[..., None])[m_gem]
        rough[m_gem] = 0.14
        metal[m_gem] = 0.10

    # 7. Sclera Upper-Lid Drop Shadow & Natural Crevice Shading
    m_wht = valid & (mat_id == STYLE_MAT_TO_ID["eye_white"])
    if np.any(m_wht):
        lid_shade = np.exp(-np.maximum(0.0, (wz - (chin_z + 0.472 * head_h)) / (0.008 * h_sc)))
        sclera_shad = np.clip((wz - (chin_z + 0.456 * head_h)) / (0.012 * h_sc), 0.0, 1.0)
        col = np.array([0.96, 0.96, 0.98], dtype=np.float32)[None, None, :] * (1.0 - 0.18 * sclera_shad[..., None])
        col += np.array([0.82, 0.84, 0.93], dtype=np.float32)[None, None, :] * (0.18 * sclera_shad[..., None]) - 0.02 * lid_shade[..., None]
        base_lin[m_wht] = np.clip(col, 0.65, 0.99)[m_wht]
        rough[m_wht] = 0.15
        ao[m_wht] = 1.0

    # 8. Eyelashes / Brows, Sculpted Lips & Oral Cavity (with upper tooth strip)
    m_drk = valid & (mat_id == STYLE_MAT_TO_ID["eye_dark"])
    if np.any(m_drk):
        base_lin[m_drk] = np.array([0.022, 0.024, 0.038], dtype=np.float32)
        rough[m_drk] = 0.24
        ao[m_drk] = 1.0

    m_cav = valid & (mat_id == STYLE_MAT_TO_ID["mouth_cavity"])
    if np.any(m_cav):
        teeth_w = np.clip((wz - (chin_z + 0.203 * head_h)) / (0.004 * h_sc), 0.0, 1.0)
        cav_dark = np.array([0.16, 0.028, 0.042], dtype=np.float32)
        teeth_iv = np.array([0.90, 0.86, 0.82], dtype=np.float32)
        base_lin[m_cav] = (cav_dark[None, None, :] * (1.0 - teeth_w[..., None]) + teeth_iv[None, None, :] * teeth_w[..., None])[m_cav]
        rough[m_cav] = np.where(teeth_w > 0.5, 0.18, 0.45)[m_cav]

    for mk, l_col, l_r in (
        ("lip_fem",  np.array([0.80, 0.28, 0.32], dtype=np.float32), 0.30),
        ("lip_male", np.array([0.64, 0.32, 0.27], dtype=np.float32), 0.42),
    ):
        m = valid & (mat_id == STYLE_MAT_TO_ID[mk])
        if np.any(m):
            base_lin[m] = (l_col[None, None, :] * (0.72 + 0.28 * ao[..., None]))[m]
            rough[m] = l_r

    # 9. Hand-Painted Radial Jewel Iris directly in dedicated UV Corner [0.00, 0.25]^2
    if not is_bare:
        in_iris_box = (u_grid >= 0.005) & (u_grid <= 0.245) & (v_grid >= 0.005) & (v_grid <= 0.245)
        du = (u_grid - 0.125) / 0.110
        dv = (v_grid - 0.125) / 0.110
        r_ir = np.sqrt(du * du + dv * dv)
        ang_ir = np.arctan2(dv, du)
        spokes = 0.5 + 0.5 * np.sin(44.0 * ang_ir + 6.0 * r_ir)

        if fem:
            col_top = np.array([0.025, 0.075, 0.26], dtype=np.float32)
            col_mid = np.array([0.070, 0.320, 0.80], dtype=np.float32)
            col_bot = np.array([0.240, 0.720, 0.98], dtype=np.float32)
            col_lim = np.array([0.015, 0.032, 0.12], dtype=np.float32)
        else:
            col_top = np.array([0.220, 0.085, 0.02], dtype=np.float32)
            col_mid = np.array([0.740, 0.360, 0.06], dtype=np.float32)
            col_bot = np.array([0.960, 0.720, 0.18], dtype=np.float32)
            col_lim = np.array([0.080, 0.035, 0.01], dtype=np.float32)

        t_vert = np.clip((0.8 - dv) / 1.6, 0.0, 1.0)
        iris_col = col_top[None, None, :] * (1.0 - t_vert[..., None]) + col_mid[None, None, :] * t_vert[..., None]
        crescent = np.clip((-dv - 0.12) / 0.72, 0.0, 1.0) * (1.0 - np.abs(du) * 0.45)
        iris_col = iris_col * (1.0 - crescent[..., None]) + col_bot[None, None, :] * crescent[..., None]
        iris_col *= (0.86 + 0.26 * spokes[..., None])

        # Deepen upper-lash cast shadow across top of iris + crisp dark limbal ring + pupil
        upper_lash_shad = 1.0 - 0.45 * np.clip((dv - 0.25) / 0.55, 0.0, 1.0)
        iris_col *= upper_lash_shad[..., None]

        lim_w = np.clip((r_ir - 0.80) / 0.10, 0.0, 1.0)
        iris_col = iris_col * (1.0 - lim_w[..., None]) + col_lim[None, None, :] * lim_w[..., None]
        pup_w = 1.0 - np.clip((r_ir - 0.36) / 0.06, 0.0, 1.0)
        pup_col = np.array([0.015, 0.018, 0.032], dtype=np.float32)
        iris_col = iris_col * (1.0 - pup_w[..., None]) + pup_col[None, None, :] * pup_w[..., None]
        ring_glint = np.exp(-(((r_ir - 0.56) / 0.08) ** 2)) * np.clip(-dv, 0.0, 1.0)
        iris_col += col_bot[None, None, :] * (0.25 * ring_glint[..., None])

        # Dual crisp bright white anime catchlights (upper primary + lower secondary pinpoint)
        r_c1 = np.sqrt((du - 0.32) ** 2 + (dv - 0.34) ** 2)
        r_c2 = np.sqrt((du + 0.30) ** 2 + (dv + 0.34) ** 2)
        c1 = 1.0 - np.clip((r_c1 - 0.16) / 0.03, 0.0, 1.0)
        c2 = 1.0 - np.clip((r_c2 - 0.08) / 0.025, 0.0, 1.0)
        catch_w = np.clip(np.maximum(c1, c2), 0.0, 1.0)
        catch_col = np.array([0.99, 0.99, 1.0], dtype=np.float32)
        iris_col = iris_col * (1.0 - catch_w[..., None]) + catch_col[None, None, :] * catch_w[..., None]

        base_lin[in_iris_box] = iris_col[in_iris_box]
        rough[in_iris_box] = 0.12
        metal[in_iris_box] = 0.04
        ao[in_iris_box] = 1.0
        height[in_iris_box] = 0.0

    # Keep AO 1.0 on eyes/hair-tip edges if needed and dilate boundaries so mipmaps never bleed black
    ao_dil = _dilate_mask(ao, valid, iters=3)
    rough_dil = _dilate_mask(rough, valid, iters=3)
    metal_dil = _dilate_mask(metal, valid, iters=3)
    base_dil = _dilate_mask(base_lin, valid, iters=3)
    if not is_bare:
        base_dil[in_iris_box] = np.clip(base_lin[in_iris_box], 0.0, 1.0)
        ao_dil[in_iris_box] = 1.0

    # OpenGL Tangent-Space (+Y up) Normal Map computed from heightfield inside same-ID islands
    hx_p = np.roll(height, -1, axis=1)
    hx_m = np.roll(height, 1, axis=1)
    hy_p = np.roll(height, -1, axis=0)
    hy_m = np.roll(height, 1, axis=0)
    same_x = valid & (np.roll(mat_id, -1, axis=1) == mat_id) & (np.roll(mat_id, 1, axis=1) == mat_id)
    same_y = valid & (np.roll(mat_id, -1, axis=0) == mat_id) & (np.roll(mat_id, 1, axis=0) == mat_id)
    dh_dx = np.where(same_x, (hx_p - hx_m) * 1.4, 0.0)
    dh_dy = np.where(same_y, (hy_p - hy_m) * 1.4, 0.0)
    nx = -dh_dx
    ny = -dh_dy
    nz = np.ones_like(nx)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm_rgb = np.stack((nx / nlen * 0.5 + 0.5, ny / nlen * 0.5 + 0.5, nz / nlen * 0.5 + 0.5), axis=-1)
    if not is_bare:
        nrm_rgb[in_iris_box] = np.array([0.5, 0.5, 1.0], dtype=np.float32)

    # Convert linear BaseColor -> sRGB for PNG storage inside Blender Image
    base_srgb = _linear_to_srgb(base_dil)
    orm_rgb = np.stack((np.clip(ao_dil, 0.0, 1.0), np.clip(rough_dil, 0.04, 1.0), np.clip(metal_dil, 0.0, 1.0)), axis=-1)
    return base_srgb, orm_rgb, np.clip(nrm_rgb, 0.0, 1.0)


def _numpy_to_packed_image(name, rgb, colorspace="sRGB", save_path=None):
    H, W = rgb.shape[:2]
    rgba = np.empty((H, W, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    rgba[..., 3] = 1.0
    img = bpy.data.images.new(name, width=W, height=H, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.file_format = "PNG"
    img.pixels.foreach_set(rgba.ravel())
    if save_path:
        os.makedirs(os.path.dirname(save_path), exist_ok=True)
        img.filepath_raw = save_path
        img.save()
    img.pack()
    return img


def _build_shared_gltf_pbr_material(model_name, img_base, img_orm, img_nrm):
    """Build single glTF 2.0 compliant PBR shader node tree (BaseColor, Normal, ORM Rough/Metal + glTF Occlusion)."""
    mat = bpy.data.materials.new(f"{model_name}_pbr_atlas")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Texture coordinates (explicit active UVMap)
    uv_node = nt.nodes.new("ShaderNodeTexCoord")

    t_base = nt.nodes.new("ShaderNodeTexImage")
    t_base.image = img_base
    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = img_orm
    t_nrm = nt.nodes.new("ShaderNodeTexImage")
    t_nrm.image = img_nrm

    for t in (t_base, t_orm, t_nrm):
        nt.links.new(uv_node.outputs["UV"], t.inputs["Vector"])

    # BaseColor
    nt.links.new(t_base.outputs["Color"], bsdf.inputs["Base Color"])

    # ORM -> R (glTF Occlusion), G (Roughness), B (Metallic)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.mode = "RGB"
    nt.links.new(t_orm.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    gltf_group = bpy.data.node_groups.get("glTF Material Output")
    if gltf_group is None:
        gltf_group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        gltf_group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gltf_out = nt.nodes.new("ShaderNodeGroup")
    gltf_out.node_tree = gltf_group
    nt.links.new(sep.outputs["Red"], gltf_out.inputs["Occlusion"])

    # OpenGL Tangent Normal Map
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 0.85
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def bake_and_apply_character_pbr(objs, body_obj, fem, h, heads, T, out_dir, model_name, is_bare=False):
    """UV-pack, Cycles-bake (ID/Pos/AO), synthesize De-AI PBR maps, pack into GLB-ready shared material."""
    mesh_objs = [o for o in objs if o is not None and o.type == "MESH" and len(o.data.polygons) > 0]
    if not mesh_objs or body_obj is None:
        return None

    col = body_obj.users_collection[0] if body_obj.users_collection else bpy.context.scene.collection
    if "style_mat_key" not in body_obj:
        body_obj["style_mat_key"] = "skin_fem" if fem else "skin_male"

    tex_size = 2048  # 12 GB minimum studio spec: 2K PBR maps for all humans
    _pack_character_uvs(mesh_objs, is_bare=is_bare)
    id_img, pos_img, ao_img, bb_min, span = _bake_proxy_passes(mesh_objs, tex_size, fem, col)
    base_srgb, orm_rgb, nrm_rgb = _synthesize_de_ai_pbr(
        tex_size, id_img, pos_img, ao_img, bb_min, span, T, fem, h, heads, is_bare=is_bare
    )

    tex_dir = os.path.join(out_dir, "textures") if out_dir else None
    img_base = _numpy_to_packed_image(
        f"{model_name}_basecolor", base_srgb, "sRGB",
        os.path.join(tex_dir, f"{model_name}_basecolor.png") if tex_dir else None,
    )
    img_orm = _numpy_to_packed_image(
        f"{model_name}_orm", orm_rgb, "Non-Color",
        os.path.join(tex_dir, f"{model_name}_orm.png") if tex_dir else None,
    )
    img_nrm = _numpy_to_packed_image(
        f"{model_name}_normal", nrm_rgb, "Non-Color",
        os.path.join(tex_dir, f"{model_name}_normal.png") if tex_dir else None,
    )

    shared_mat = _build_shared_gltf_pbr_material(model_name, img_base, img_orm, img_nrm)
    for o in mesh_objs:
        o.data.materials.clear()
        o.data.materials.append(shared_mat)
        for p in o.data.polygons:
            p.material_index = 0

    print(f"PBR_ATLAS_APPLIED: model={model_name} size={tex_size}x{tex_size} meshes={len(mesh_objs)}")
    return shared_mat
