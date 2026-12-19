"""Universal Headless Cycles Smart-Material UV-Atlas Baker & De-AI PBR Synthesizer.
Works across all asset classes: animals & creatures, melee/ranged/arcane/sci-fi weapons, shields,
tools, containers, tavern furniture, trees, rocks, and buildings — preserving Apex rarity &
creature colorway palettes automatically.

Performs:
1. UV smart-project + island packing across all mesh parts of a model.
2. 3-pass headless Cycles CPU bake (with use_denoising=False):
   - Pass 1 (EMIT): Material ID (R), 3D Curvature Pointiness (G), Sky Normal.Z (B)
   - Pass 2 (EMIT): Normalized 3D World Position (for seamless across-seam wood, scale, fur, rock)
   - Pass 3 (AO): Raytraced 3D Ambient Occlusion across all touching parts
3. De-AI numpy PBR synthesis for _basecolor (sRGB), _orm (R=AO, G=Roughness, B=Metallic),
   _normal (OpenGL +Y tangent normal), and optional _emissive (sRGB).
"""
import math
import os
import bpy
import numpy as np
from mathutils import Vector


def _srgb_to_lin_scalar(x):
    return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4


def _srgb_vec_to_lin(rgb, is_linear=False):
    arr = [float(rgb[0]), float(rgb[1]), float(rgb[2])]
    if is_linear:
        return np.array(arr, dtype=np.float32)
    return np.array([_srgb_to_lin_scalar(v) for v in arr], dtype=np.float32)


def _linear_to_srgb(arr):
    c = np.clip(arr, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * (np.power(np.maximum(c, 1e-7), 1.0 / 2.4)) - 0.055)


def _hash_noise_2d(u, v, freq, seed=0.0):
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


def _hash_noise_3d(x, y, z, freq, seed=0.0):
    """Seamless 3D lattice value noise evaluated directly in World Position space."""
    px = x * freq + seed * 13.7
    py = y * freq + seed * 29.3
    pz = z * freq + seed * 47.9
    ix = np.floor(px)
    iy = np.floor(py)
    iz = np.floor(pz)
    fx = px - ix
    fy = py - iy
    fz = pz - iz
    wx = fx * fx * (3.0 - 2.0 * fx)
    wy = fy * fy * (3.0 - 2.0 * fy)
    wz = fz * fz * (3.0 - 2.0 * fz)

    def _h(a, b, c):
        val = np.sin(a * 127.1 + b * 311.7 + c * 74.7 + seed * 19.1) * 43758.5453
        return val - np.floor(val)

    c000 = _h(ix, iy, iz)
    c100 = _h(ix + 1.0, iy, iz)
    c010 = _h(ix, iy + 1.0, iz)
    c110 = _h(ix + 1.0, iy + 1.0, iz)
    c001 = _h(ix, iy, iz + 1.0)
    c101 = _h(ix + 1.0, iy, iz + 1.0)
    c011 = _h(ix, iy + 1.0, iz + 1.0)
    c111 = _h(ix + 1.0, iy + 1.0, iz + 1.0)

    x00 = c000 * (1.0 - wx) + c100 * wx
    x10 = c010 * (1.0 - wx) + c110 * wx
    x01 = c001 * (1.0 - wx) + c101 * wx
    x11 = c011 * (1.0 - wx) + c111 * wx
    y0 = x00 * (1.0 - wy) + x10 * wy
    y1 = x01 * (1.0 - wy) + x11 * wy
    return y0 * (1.0 - wz) + y1 * wz


def _dilate_mask(rgb_or_gray, mask, iters=4):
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
    return mesh.uv_layers.active


def _pack_universal_uvs(mesh_objs):
    """Smart-project & pack all non-custom-UV meshes cleanly into [0.008, 0.992]^2."""
    project_objs = [o for o in mesh_objs if not o.get("preserve_uv") and len(o.data.polygons) > 0]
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
        angle_limit=math.radians(58.0),
        island_margin=0.014,
        area_weight=0.0,
        correct_aspect=True,
        scale_to_bounds=True,
    )
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="DESELECT")

    for o in project_objs:
        uv_layer = o.data.uv_layers.active
        n_loops = len(uv_layer.data)
        if n_loops == 0:
            continue
        buf = np.empty(n_loops * 2, dtype=np.float32)
        uv_layer.data.foreach_get("uv", buf)
        uvs = buf.reshape((-1, 2))
        uvs[:, 0] = 0.008 + uvs[:, 0] * 0.984
        uvs[:, 1] = 0.008 + uvs[:, 1] * 0.984
        uv_layer.data.foreach_set("uv", buf)


def _resolve_part_mat_key(obj, plan):
    k = obj.get("style_mat_key") or obj.get("plan_material")
    if k:
        return str(k)
    if obj.data.materials and obj.data.materials[0] is not None:
        m = obj.data.materials[0]
        return str(m.get("style_mat_key") or m.name)
    for p in plan.get("parts", []):
        if p.get("name") == obj.name and p.get("material"):
            return str(p["material"])
    mats = list(plan.get("materials", {}).keys())
    return mats[0] if mats else "iron"


def _bake_universal_passes(mesh_objs, plan, tex_size, col):
    """Bake Material ID + Pointiness Curvature + Normal.Z, 3D WorldPos, and 3D AO via Cycles CPU."""
    all_pts = []
    for o in mesh_objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            all_pts.append(mw @ v.co)
    if not all_pts:
        return None

    bb_min = Vector((min(p.x for p in all_pts), min(p.y for p in all_pts), min(p.z for p in all_pts)))
    bb_max = Vector((max(p.x for p in all_pts), max(p.y for p in all_pts), max(p.z for p in all_pts)))
    span = Vector((max(bb_max.x - bb_min.x, 1e-4), max(bb_max.y - bb_min.y, 1e-4), max(bb_max.z - bb_min.z, 1e-4)))
    inv_span = Vector((1.0 / span.x, 1.0 / span.y, 1.0 / span.z))

    # Build ordered palette keys present on this model
    mat_keys = []
    key_to_id = {}
    obj_mat_key = {}
    for o in mesh_objs:
        mk = _resolve_part_mat_key(o, plan)
        obj_mat_key[o.name] = mk
        if mk not in key_to_id:
            mat_keys.append(mk)
            key_to_id[mk] = len(mat_keys)

    bake_meta = bpy.data.images.new("_tmp_univ_meta", tex_size, tex_size, alpha=True, float_buffer=True)
    bake_meta.colorspace_settings.name = "Non-Color"
    bake_pos = bpy.data.images.new("_tmp_univ_pos", tex_size, tex_size, alpha=True, float_buffer=True)
    bake_pos.colorspace_settings.name = "Non-Color"
    bake_ao = bpy.data.images.new("_tmp_univ_ao", tex_size, tex_size, alpha=True, float_buffer=False)
    bake_ao.colorspace_settings.name = "Non-Color"
    bake_ao.pixels.foreach_set(np.ones(tex_size * tex_size * 4, dtype=np.float32))

    tmp_mats = {}
    tmp_meshes = []
    dup_objs = []

    # Pass 1 material: CombineXYZ(R=id/64, G=Pointiness, B=0.5*Normal.Z+0.5)
    for k, idx_val in key_to_id.items():
        mat = bpy.data.materials.new(f"_tmp_univ_m_{idx_val}")
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        cmb = nt.nodes.new("ShaderNodeCombineXYZ")
        ma = nt.nodes.new("ShaderNodeMath")
        ma.operation = "MULTIPLY_ADD"
        ma.inputs[1].default_value = 0.5
        ma.inputs[2].default_value = 0.5
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bake_meta
        tex.select = True
        nt.nodes.active = tex
        cmb.inputs["X"].default_value = float(idx_val) / 64.0
        nt.links.new(geo.outputs["Pointiness"], cmb.inputs["Y"])
        nt.links.new(geo.outputs["Normal"], sep.inputs["Vector"])
        nt.links.new(sep.outputs["Z"], ma.inputs[0])
        nt.links.new(ma.outputs["Value"], cmb.inputs["Z"])
        nt.links.new(cmb.outputs["Vector"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
        tmp_mats[k] = mat

    for o in mesh_objs:
        k = obj_mat_key[o.name]
        mc = o.data.copy()
        tmp_meshes.append(mc)
        mc.materials.clear()
        mc.materials.append(tmp_mats[k])
        for p in mc.polygons:
            p.material_index = 0
        dup = bpy.data.objects.new(f"_tmp_univ_d_{o.name}", mc)
        dup.matrix_world = o.matrix_world.copy()
        col.objects.link(dup)
        dup_objs.append(dup)

    bpy.ops.object.select_all(action="DESELECT")
    for d in dup_objs:
        d.select_set(True)
    bpy.context.view_layer.objects.active = dup_objs[0]
    if len(dup_objs) > 1:
        bpy.ops.object.join()
    proxy = bpy.context.active_object

    sc = bpy.context.scene
    orig_engine = sc.render.engine
    orig_dev = sc.cycles.device
    orig_samples = sc.cycles.samples
    orig_denoise = sc.cycles.use_denoising
    orig_adapt = sc.cycles.use_adaptive_sampling
    orig_clear = sc.render.bake.use_clear
    orig_margin = sc.render.bake.margin

    try:
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.use_denoising = False
        sc.cycles.use_adaptive_sampling = False
        sc.render.bake.margin = 4

        # Pass 1: Material ID + Curvature + Normal.Z
        sc.cycles.samples = 1
        sc.render.bake.use_clear = True
        bpy.ops.object.bake(type="EMIT", margin=4, use_clear=True)
        raw_meta = np.empty(tex_size * tex_size * 4, dtype=np.float32)
        bake_meta.pixels.foreach_get(raw_meta)
        meta_img = raw_meta.reshape((tex_size, tex_size, 4))

        # Pass 2: Normalized 3D World Position
        for mat in tmp_mats.values():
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

        # Pass 3: Raytraced 3D AO
        for mat in tmp_mats.values():
            nt = mat.node_tree
            nt.nodes.clear()
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bake_ao
            tex.select = True
            nt.nodes.active = tex
            nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

        sc.cycles.samples = 10
        sc.cycles.use_denoising = False
        sc.render.bake.use_clear = False
        bpy.ops.object.bake(type="AO", margin=4, use_clear=False)
        raw_ao = np.empty(tex_size * tex_size * 4, dtype=np.float32)
        bake_ao.pixels.foreach_get(raw_ao)
        ao_img = raw_ao.reshape((tex_size, tex_size, 4))[..., 0].copy()
        print(f"UNIV_BAKE_AO_STATS: model={plan.get('name')} min={ao_img.min():.3f} max={ao_img.max():.3f} mean={ao_img.mean():.3f}")
    finally:
        sc.render.engine = orig_engine
        sc.cycles.device = orig_dev
        sc.cycles.samples = orig_samples
        sc.cycles.use_denoising = orig_denoise
        sc.cycles.use_adaptive_sampling = orig_adapt
        sc.render.bake.use_clear = orig_clear
        sc.render.bake.margin = orig_margin

        bpy.data.objects.remove(proxy, do_unlink=True)
        for m in tmp_meshes:
            if m.users == 0:
                bpy.data.meshes.remove(m)
        for m in tmp_mats.values():
            bpy.data.materials.remove(m, do_unlink=True)
        for img in (bake_meta, bake_pos, bake_ao):
            bpy.data.images.remove(img, do_unlink=True)

    return meta_img, pos_img, ao_img, bb_min, span, key_to_id


def _classify_material_family(mat_key):
    mk = mat_key.lower()
    if any(k in mk for k in ("eye_slit", "eye_beast")):
        return "eye_beast"
    if "flame" in mk or "glass_warm" in mk:
        return "emissive_warm"
    if any(k in mk for k in ("steel", "iron", "gold", "brass")):
        return "metal"
    if "wood" in mk:
        return "wood"
    if "leather" in mk:
        return "leather"
    if "rope" in mk:
        return "rope"
    if "scale" in mk:
        return "scale"
    if "fur" in mk:
        return "fur"
    if "chitin" in mk:
        return "chitin"
    if "skin" in mk:
        return "skin_monster"
    if "bone" in mk:
        return "bone"
    if "stone" in mk:
        return "stone"
    if "plaster" in mk:
        return "plaster"
    if "roof" in mk:
        return "roof"
    if "leaf" in mk:
        return "leaf"
    if "cloth" in mk:
        return "cloth"
    return "stone"


def _synthesize_universal_pbr(tex_size, meta_img, pos_img, ao_img, bb_min, span, key_to_id, plan):
    """Synthesize De-AI domain-authentic PBR maps driven by baked 3D Curvature, AO, Normal.Z & WorldPos."""
    W = H = tex_size
    u_1d = (np.arange(W, dtype=np.float32) + 0.5) / W
    v_1d = (np.arange(H, dtype=np.float32) + 0.5) / H
    u_grid, v_grid = np.meshgrid(u_1d, v_1d)

    mat_id = np.rint(meta_img[..., 0] * 64.0).astype(np.int32)
    valid = (meta_img[..., 3] > 0.25) & (mat_id > 0)
    pt_raw = meta_img[..., 1]
    pt = np.where(pt_raw > 0.05, pt_raw, 0.5)
    nrm_z = np.clip((meta_img[..., 2] - 0.5) * 2.0, -1.0, 1.0)
    top_fac = np.clip(nrm_z * 0.5 + 0.5, 0.0, 1.0)

    wx = pos_img[..., 0] * span.x + bb_min.x
    wy = pos_img[..., 1] * span.y + bb_min.y
    wz = pos_img[..., 2] * span.z + bb_min.z
    zn = np.clip(pos_img[..., 2], 0.0, 1.0)

    ao = np.clip(ao_img, 0.0, 1.0)
    base_lin = np.full((H, W, 3), 0.18, dtype=np.float32)
    rough = np.full((H, W), 0.65, dtype=np.float32)
    metal = np.zeros((H, W), dtype=np.float32)
    height = np.zeros((H, W), dtype=np.float32)
    emis_lin = np.zeros((H, W, 3), dtype=np.float32)
    has_emissive = False

    # Precomputed seamless 3D world-space & 2D UV micro-fields
    scale_ref = max(span.x, span.y, span.z, 0.25)
    n3_macro = _hash_noise_3d(wx, wy, wz, 4.5 / scale_ref, seed=1.3) - 0.5
    n3_mid = _hash_noise_3d(wx, wy, wz, 18.0 / scale_ref, seed=3.1) - 0.5
    n3_fine = _hash_noise_3d(wx, wy, wz, 56.0 / scale_ref, seed=6.7) - 0.5
    n2_micro = _hash_noise_2d(u_grid, v_grid, 340.0, seed=2.4) - 0.5
    pebble = (np.abs(n3_fine * 2.0) * 0.65 + (n2_micro + 0.5) * 0.35)

    px = u_grid * float(W)
    py = v_grid * float(H)
    cloth_twill = np.clip(0.65 * np.sin(2.0 * math.pi * (px + py) / 4.0) + 0.35 * np.sin(2.0 * math.pi * px / 2.6), -1.0, 1.0)

    # Wood grain along dominant height axis
    w_ring = np.sqrt((wx * 1.15 + n3_macro * 0.14 * scale_ref) ** 2 + (wy * 1.15 + n3_mid * 0.08 * scale_ref) ** 2)
    wood_grain = np.sin(w_ring * (85.0 / max(scale_ref, 0.35)) + n3_mid * 3.8 + wz * (8.0 / scale_ref))

    # Hexagonal/diamond reptile scales & staggered fur strokes
    sx = (wx + wy) * (78.0 / max(scale_ref, 0.45))
    sy = wz * (92.0 / max(scale_ref, 0.45))
    scale_pat = np.sin(sx + 0.6 * np.sin(sy)) * np.cos(sy * 0.5 + 0.4 * n3_mid)
    fur_dir = np.sin((wx + wy * 0.8) * (120.0 / max(scale_ref, 0.45)) + np.sin(wz * (28.0 / scale_ref)) * 2.4 + n3_mid * 3.2)
    tile_wave = np.sin((wx + wy) * (24.0 / max(scale_ref, 0.5))) * 0.55 + np.cos(wz * (38.0 / max(scale_ref, 0.5))) * 0.45

    mats_spec = plan.get("materials", {})

    for mk, mid in key_to_id.items():
        m = valid & (mat_id == mid)
        if not np.any(m):
            continue
        spec = mats_spec.get(mk, {"color": [0.55, 0.55, 0.58], "metallic": 0.0, "roughness": 0.6})
        c_base = _srgb_vec_to_lin(spec.get("color", [0.6, 0.6, 0.6]), is_linear=bool(spec.get("linear", False)))
        m_val = float(spec.get("metallic", 0.0))
        r_val = float(spec.get("roughness", 0.55))
        e_rgb = spec.get("emission")
        e_str = float(spec.get("emission_strength", 0.0))

        # Per-material calibrated curvature edge wear & cavity mask
        pt_m = pt[m]
        p_med = float(np.median(pt_m)) if pt_m.size else 0.5
        p_hi = max(p_med + 0.010, float(np.percentile(pt_m, 80)) if pt_m.size > 16 else p_med + 0.015)
        edge_wear = np.clip((pt - p_med) / max(p_hi - p_med, 0.012), 0.0, 1.0)
        cavity = np.clip(1.0 - (ao * 0.72 + np.clip((pt - (p_med - 0.025)) / 0.030, 0.0, 1.0) * 0.28), 0.0, 1.0)

        fam = _classify_material_family(mk)
        grad_z = (0.88 + 0.24 * zn)[..., None]

        if fam == "metal":
            # Brushed/forged metal with crisp specular edge wear and dark recessed oil patina
            brush = 0.55 * np.sin((px * 0.35 + py * 0.85) + n3_mid * 5.0) + 0.45 * n3_fine
            edge_tint = np.clip(c_base * 1.42 + np.array([0.16, 0.16, 0.18], dtype=np.float32), 0.0, 1.0)
            patina = c_base * np.array([0.28, 0.30, 0.34], dtype=np.float32)
            col = c_base[None, None, :] * grad_z * (1.0 + 0.07 * brush[..., None] + 0.05 * top_fac[..., None])
            col = col * (1.0 - 0.55 * cavity[..., None]) + patina[None, None, :] * (0.55 * cavity[..., None])
            col = col * (1.0 - 0.48 * edge_wear[..., None]) + edge_tint[None, None, :] * (0.48 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.10 * edge_wear + 0.18 * cavity + 0.055 * brush, 0.12, 0.78)[m]
            metal[m] = np.clip(m_val * (1.0 - 0.14 * cavity), 0.0, 1.0)[m]
            height[m] = (0.016 * brush + 0.010 * edge_wear)[m]

        elif fam == "wood":
            warm_hi = np.clip(c_base * 1.38 + np.array([0.08, 0.05, 0.02], dtype=np.float32), 0.0, 1.0)
            dark_gr = c_base * np.array([0.48, 0.40, 0.34], dtype=np.float32)
            g_t = np.clip(0.5 + 0.5 * wood_grain + 0.25 * n3_fine, 0.0, 1.0)[..., None]
            col = dark_gr[None, None, :] * (1.0 - g_t) + warm_hi[None, None, :] * g_t
            col *= (0.45 + 0.55 * ao[..., None]) * (0.90 + 0.20 * zn[..., None])
            col = col * (1.0 - 0.35 * edge_wear[..., None]) + warm_hi[None, None, :] * (0.35 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val + 0.10 * cavity - 0.08 * edge_wear + 0.06 * wood_grain, 0.42, 0.94)[m]
            metal[m] = m_val
            height[m] = (0.022 * wood_grain + 0.008 * n3_fine)[m]

        elif fam in ("leather", "rope"):
            pat = pebble if fam == "leather" else np.sin((wx * 90.0 + wy * 90.0 + wz * 180.0) / max(scale_ref, 0.35))
            tan_hi = np.clip(c_base * 1.48 + np.array([0.08, 0.04, 0.01], dtype=np.float32), 0.0, 1.0)
            col = c_base[None, None, :] * (0.44 + 0.56 * ao[..., None]) * (0.90 + 0.20 * pat[..., None]) * grad_z
            col = col * (1.0 - 0.42 * edge_wear[..., None]) + tan_hi[None, None, :] * (0.42 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val + 0.12 * pat + 0.10 * cavity - 0.12 * edge_wear, 0.32, 0.94)[m]
            metal[m] = m_val
            height[m] = (0.026 * pat)[m]

        elif fam == "scale":
            belly = np.clip(c_base * 1.35 + np.array([0.22, 0.20, 0.12], dtype=np.float32), 0.0, 1.0)
            ventral = np.clip((0.52 - nrm_z) / 0.85, 0.0, 1.0)[..., None]
            s_mask = np.clip(0.5 + 0.5 * scale_pat, 0.0, 1.0)[..., None]
            col = (c_base[None, None, :] * (1.0 - 0.45 * ventral) + belly[None, None, :] * (0.45 * ventral))
            col *= (0.82 + 0.28 * s_mask) * (0.42 + 0.58 * ao[..., None])
            col = col * (1.0 - 0.26 * edge_wear[..., None]) + belly[None, None, :] * (0.26 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.08 * np.abs(scale_pat) + 0.14 * cavity, 0.28, 0.78)[m]
            metal[m] = m_val
            height[m] = (0.032 * scale_pat + 0.008 * n3_fine)[m]

        elif fam == "fur":
            hi_fur = np.clip(c_base * 1.38 + np.array([0.12, 0.11, 0.09], dtype=np.float32), 0.0, 1.0)
            dark_spine = c_base * np.array([0.48, 0.45, 0.45], dtype=np.float32)
            ventral = np.clip((0.40 - nrm_z) / 0.90, 0.0, 1.0)[..., None]
            f_t = np.clip(0.5 + 0.5 * fur_dir, 0.0, 1.0)[..., None]
            col = c_base[None, None, :] * (0.80 + 0.36 * f_t) * (1.0 - 0.38 * top_fac[..., None]) + dark_spine[None, None, :] * (0.25 * top_fac[..., None])
            col = col * (1.0 - 0.32 * ventral) + hi_fur[None, None, :] * (0.32 * ventral)
            col *= (0.42 + 0.58 * ao[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.08 * fur_dir + 0.06 * n3_mid, 0.64, 0.98)[m]
            metal[m] = m_val
            height[m] = (0.030 * fur_dir + 0.010 * n3_fine)[m]

        elif fam == "chitin":
            irid = np.clip(c_base * 1.3 + np.array([0.08, 0.04, 0.16], dtype=np.float32), 0.0, 1.0)
            col = c_base[None, None, :] * (0.45 + 0.55 * ao[..., None]) * (0.90 + 0.22 * pebble[..., None])
            col = col * (1.0 - 0.38 * edge_wear[..., None]) + irid[None, None, :] * (0.38 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.12 * edge_wear + 0.14 * cavity + 0.04 * pebble, 0.18, 0.65)[m]
            metal[m] = np.clip(m_val + 0.08 * edge_wear, 0.0, 1.0)[m]
            height[m] = (0.022 * pebble)[m]

        elif fam == "skin_monster":
            warm_sub = np.clip(c_base * np.array([1.22, 0.90, 0.72], dtype=np.float32), 0.0, 1.0)
            crease = c_base * np.array([0.45, 0.42, 0.35], dtype=np.float32)
            col = c_base[None, None, :] * (1.0 + 0.16 * n3_macro[..., None]) * grad_z
            col = col * (1.0 - 0.52 * cavity[..., None]) + crease[None, None, :] * (0.52 * cavity[..., None])
            col = col * (1.0 - 0.28 * edge_wear[..., None]) + warm_sub[None, None, :] * (0.28 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.08 * edge_wear + 0.10 * cavity + 0.04 * pebble, 0.38, 0.85)[m]
            metal[m] = m_val
            height[m] = (0.015 * pebble + 0.008 * n3_mid)[m]

        elif fam == "bone":
            root_col = c_base * np.array([0.36, 0.30, 0.22], dtype=np.float32)
            tip_col = np.clip(c_base * 1.18 + np.array([0.08, 0.08, 0.06], dtype=np.float32), 0.0, 1.0)
            stri = np.sin((wx + wy) * (150.0 / max(scale_ref, 0.4)) + n3_mid * 3.0)
            col = root_col[None, None, :] * cavity[..., None] + (c_base[None, None, :] * (1.0 - 0.35 * edge_wear[..., None]) + tip_col[None, None, :] * (0.35 * edge_wear[..., None])) * (1.0 - cavity[..., None])
            col *= (0.94 + 0.08 * stri[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val - 0.12 * edge_wear + 0.16 * cavity + 0.04 * stri, 0.34, 0.86)[m]
            metal[m] = m_val
            height[m] = (0.018 * stri)[m]

        elif fam == "stone":
            moss = np.array([0.16, 0.24, 0.10], dtype=np.float32)
            hi_stone = np.clip(c_base * 1.42, 0.0, 1.0)
            m_mask = np.clip((nrm_z - 0.58) / 0.32, 0.0, 1.0) * np.clip(0.5 + 0.8 * n3_macro, 0.0, 1.0)
            col = c_base[None, None, :] * (0.42 + 0.58 * ao[..., None]) * (0.86 + 0.28 * n3_mid[..., None])
            col = col * (1.0 - 0.36 * edge_wear[..., None]) + hi_stone[None, None, :] * (0.36 * edge_wear[..., None])
            col = col * (1.0 - 0.35 * m_mask[..., None]) + moss[None, None, :] * (0.35 * m_mask[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val + 0.08 * n3_mid - 0.10 * edge_wear, 0.65, 0.98)[m]
            metal[m] = m_val
            height[m] = (0.032 * n3_mid + 0.015 * n3_fine)[m]

        elif fam in ("plaster", "roof", "leaf", "cloth"):
            pat = n3_mid if fam == "plaster" else tile_wave if fam == "roof" else (0.5 * n3_macro + 0.5 * n3_mid) if fam == "leaf" else cloth_twill
            hi = np.clip(c_base * 1.32, 0.0, 1.0)
            col = c_base[None, None, :] * (0.44 + 0.56 * ao[..., None]) * (0.90 + 0.22 * pat[..., None]) * grad_z
            col = col * (1.0 - 0.24 * edge_wear[..., None]) + hi[None, None, :] * (0.24 * edge_wear[..., None])
            base_lin[m] = np.clip(col, 0.0, 1.0)[m]
            rough[m] = np.clip(r_val + 0.06 * pat + 0.06 * cavity, 0.58, 0.96)[m]
            metal[m] = m_val
            height[m] = (0.024 * pat)[m]

        elif fam in ("eye_beast", "emissive_warm"):
            # Crisp glowing creature eyes / lanterns / arcane crystal / flames
            base_lin[m] = np.clip(c_base, 0.0, 1.0)[None, None, :][0]
            rough[m] = r_val
            metal[m] = m_val
            height[m] = 0.0
            e_col = _srgb_vec_to_lin(e_rgb, is_linear=bool(spec.get("linear", False))) if e_rgb is not None else np.clip(c_base * 1.25, 0.0, 1.0)
            e_gain = max(e_str, 1.0) if fam in ("eye_beast", "emissive_warm") else e_str
            # Vertical slit pupil darkening on eye_slit, warm radiant core on flame/glass_warm
            if "slit" in mk:
                slit = np.clip(1.0 - np.abs(n3_fine) * 0.25, 0.4, 1.0)
                emis_lin[m] = np.clip(e_col[None, None, :] * (0.75 + 0.25 * slit[..., None]) * min(e_gain, 1.0), 0.0, 1.0)[m]
            else:
                emis_lin[m] = np.clip(e_col[None, None, :] * (0.85 + 0.15 * ao[..., None]), 0.0, 1.0)[m]
            has_emissive = True

        # General emissive support for any Apex rarity or glowing creature variant part
        if e_rgb is not None and e_str > 0.0 and fam not in ("eye_beast", "emissive_warm"):
            e_col = _srgb_vec_to_lin(e_rgb, is_linear=bool(spec.get("linear", False)))
            # Edge/groove runic accent glow modulated by curvature or ao
            mask_runic = np.clip(0.35 + 0.65 * edge_wear, 0.0, 1.0)[..., None]
            emis_lin[m] = np.clip(e_col[None, None, :] * mask_runic * min(e_str / 1.8, 1.0), 0.0, 1.0)[m]
            has_emissive = True

    ao_dil = _dilate_mask(ao, valid, iters=4)
    rough_dil = _dilate_mask(rough, valid, iters=4)
    metal_dil = _dilate_mask(metal, valid, iters=4)
    base_dil = _dilate_mask(base_lin, valid, iters=4)
    emis_dil = _dilate_mask(emis_lin, valid, iters=4) if has_emissive else None

    # OpenGL Tangent-Space (+Y up) Normal Map strictly inside uniform-material pixels
    hx_p = np.roll(height, -1, axis=1)
    hx_m = np.roll(height, 1, axis=1)
    hy_p = np.roll(height, -1, axis=0)
    hy_m = np.roll(height, 1, axis=0)
    same_x = valid & (np.roll(mat_id, -1, axis=1) == mat_id) & (np.roll(mat_id, 1, axis=1) == mat_id)
    same_y = valid & (np.roll(mat_id, -1, axis=0) == mat_id) & (np.roll(mat_id, 1, axis=0) == mat_id)
    dh_dx = np.where(same_x, (hx_p - hx_m) * 1.6, 0.0)
    dh_dy = np.where(same_y, (hy_p - hy_m) * 1.6, 0.0)
    nx, ny, nz = -dh_dx, -dh_dy, np.ones_like(dh_dx)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm_rgb = np.stack((nx / nlen * 0.5 + 0.5, ny / nlen * 0.5 + 0.5, nz / nlen * 0.5 + 0.5), axis=-1)

    base_srgb = _linear_to_srgb(base_dil)
    orm_rgb = np.stack((np.clip(ao_dil, 0.0, 1.0), np.clip(rough_dil, 0.05, 1.0), np.clip(metal_dil, 0.0, 1.0)), axis=-1)
    emis_srgb = _linear_to_srgb(emis_dil) if emis_dil is not None else None
    return base_srgb, orm_rgb, np.clip(nrm_rgb, 0.0, 1.0), emis_srgb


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


def _build_universal_gltf_pbr_material(model_name, img_base, img_orm, img_nrm, img_emis=None):
    mat = bpy.data.materials.new(f"{model_name}_pbr_atlas")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    uv_node = nt.nodes.new("ShaderNodeTexCoord")

    t_base = nt.nodes.new("ShaderNodeTexImage")
    t_base.image = img_base
    t_orm = nt.nodes.new("ShaderNodeTexImage")
    t_orm.image = img_orm
    t_nrm = nt.nodes.new("ShaderNodeTexImage")
    t_nrm.image = img_nrm

    for t in (t_base, t_orm, t_nrm):
        nt.links.new(uv_node.outputs["UV"], t.inputs["Vector"])

    nt.links.new(t_base.outputs["Color"], bsdf.inputs["Base Color"])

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

    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 0.85
    nt.links.new(t_nrm.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    if img_emis is not None:
        t_emis = nt.nodes.new("ShaderNodeTexImage")
        t_emis.image = img_emis
        nt.links.new(uv_node.outputs["UV"], t_emis.inputs["Vector"])
        for sock in ("Emission Color", "Emission"):
            if sock in bsdf.inputs:
                nt.links.new(t_emis.outputs["Color"], bsdf.inputs[sock])
                break
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 1.6

    return mat


def bake_and_apply_universal_pbr(plan, objs, out_dir, model_name, tex_size=None):
    """UV-pack, bake Curvature+WorldPos+AO in Cycles CPU, synthesize PBR maps & pack into GLB."""
    mesh_objs = [o for o in objs if o is not None and o.type == "MESH" and len(o.data.polygons) > 0]
    if not mesh_objs:
        return None

    # Default texture resolution per asset tier (12 GB minimum studio spec)
    if tex_size is None:
        if plan.get("tex_size"):
            tex_size = int(plan["tex_size"])
        elif model_name in ("dragon", "ogre", "goblin", "quadruped", "spider", "serpent", "house_basic"):
            tex_size = 2048
        else:
            tex_size = 1024

    col = mesh_objs[0].users_collection[0] if mesh_objs[0].users_collection else bpy.context.scene.collection
    _pack_universal_uvs(mesh_objs)
    res = _bake_universal_passes(mesh_objs, plan, tex_size, col)
    if res is None:
        return None
    meta_img, pos_img, ao_img, bb_min, span, key_to_id = res
    base_srgb, orm_rgb, nrm_rgb, emis_srgb = _synthesize_universal_pbr(
        tex_size, meta_img, pos_img, ao_img, bb_min, span, key_to_id, plan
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
    img_emis = None
    if emis_srgb is not None:
        img_emis = _numpy_to_packed_image(
            f"{model_name}_emissive", emis_srgb, "sRGB",
            os.path.join(tex_dir, f"{model_name}_emissive.png") if tex_dir else None,
        )

    shared_mat = _build_universal_gltf_pbr_material(model_name, img_base, img_orm, img_nrm, img_emis)
    for o in mesh_objs:
        o.data.materials.clear()
        o.data.materials.append(shared_mat)
        for p in o.data.polygons:
            p.material_index = 0

    print(f"UNIV_PBR_APPLIED: model={model_name} size={tex_size}x{tex_size} meshes={len(mesh_objs)} emis={img_emis is not None}")
    return shared_mat
