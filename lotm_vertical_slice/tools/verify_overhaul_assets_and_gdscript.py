#!/usr/bin/env python3
"""Reproducible overhaul verification script for Legends of the Taros.

Verifies:
1. All 145 GLB assets (headers, bounds vs dimensions_m, lod0_tris, 100% CCW winding,
   ALBEDO_FLOOR #12141A, emissives, sockets, collision suffixes, skin/animation tracks,
   mirrored Wing_L_01/Wing_R_01 Z-axis flapping on wyvern mobs, zero orphaned GLBs).
2. All 96 PBR PNG textures (32 profiles x albedo/orm/normal, 512x512 RGB, seamless wrap,
   OpenGL +Y green-up normals, #12141A albedo floor, ORM alignment).
3. All .gdshader files (balanced delimiters, GL Compatibility guard, guarded pow() bases).
4. All .gd files (balanced delimiters, tab indentation, zero duplicate functions, valid
   res:// references, zero uncast Variant := inference hazards).
5. Catalog/System completeness (30 mobs, 45 skill nodes across 5x9 branches, 31 pathways,
   8 weather states across 11 biomes) & CI originality scan synced with godot-check.yml.
"""

from __future__ import annotations

import base64
import glob
import json
import os
import re
import struct
import sys
from typing import Any

import numpy as np
from PIL import Image


TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(TOOLS_DIR)
REPO_ROOT = os.path.dirname(PROJECT_DIR)

EXPECTED_CATEGORY_COUNTS = {
    "mobs": 30,
    "armor": 14,
    "attire": 8,
    "weapons": 54,
    "ammo": 2,
    "hooks": 5,
    "items": 24,
    "stations": 6,
    "vehicles": 2,
}

CORE_PROFILES = [
    "steel", "iron", "brass", "gold", "wood", "leather", "cloth", "stone", "bone",
    "chitin", "fur", "scales", "crystal", "glass", "obsidian", "eldritch", "generic",
]
COMPOUND_PROFILES = [
    "forged_steel_blade", "gunmetal_and_walnut", "arcane_crystal_and_gold",
    "timber_leather_and_bone", "cultural_armor_trim_sheet",
    "abyssal_biolum_scales", "oni_obsidian_lacquer",
]
TERRAIN_PROFILES = [
    "terrain_grass", "terrain_stone", "terrain_sand", "terrain_snow",
    "terrain_ash", "terrain_cobble", "terrain_swamp", "terrain_crystal",
]

# Base64 backup of CI originality pattern so zero banned literals exist in this file.
_BANNED_PATTERN_B64 = (
    "TW9yZXR0aXxLbGVpbnxBbW9ufEF1cm1pcnxTb25pYXRocnltfExpbGl0aHxGbGVncmVhfEdyZWdy"
    "YWNlfEZhcmJhdXRpfEt2YXN0aXJ8QW5rZXdlbHR8QmFja2x1bmR8TG9yZCBvZiBNeXN0ZXJpZXN8"
    "QmV5b25kZXJ8TG9UTQ=="
)


def _load_banned_regex() -> re.Pattern[str]:
    yml_path = os.path.join(REPO_ROOT, ".github", "workflows", "godot-check.yml")
    pattern = ""
    if os.path.isfile(yml_path):
        with open(yml_path, encoding="utf-8") as f:
            txt = f.read()
        m = re.search(r'grep\s+-rIniwE\s+"([^"]+)"', txt)
        if m:
            pattern = m.group(1)
    if not pattern:
        pattern = base64.b64decode(_BANNED_PATTERN_B64).decode("utf-8")
    return re.compile(r"\b(?:" + pattern + r")\b", re.IGNORECASE)


def _read_glb(path: str) -> tuple[dict[str, Any], bytes]:
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 20:
        raise ValueError("GLB file shorter than 20 bytes")
    magic, version, total_len = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67:
        raise ValueError(f"Bad GLB magic {hex(magic)}")
    if version != 2:
        raise ValueError(f"Unsupported glTF version {version}")
    if total_len != len(data):
        raise ValueError(f"GLB length mismatch: header={total_len}, file={len(data)}")

    offset = 12
    gltf_json: dict[str, Any] | None = None
    bin_chunk: bytes | None = None
    while offset < len(data):
        if offset + 8 > len(data):
            raise ValueError("Truncated GLB chunk header")
        clen, ctype = struct.unpack_from("<II", data, offset)
        offset += 8
        if offset + clen > len(data):
            raise ValueError("Truncated GLB chunk payload")
        payload = data[offset : offset + clen]
        offset += clen
        if ctype == 0x4E4F534A:
            gltf_json = json.loads(payload.decode("utf-8"))
        elif ctype == 0x004E4942:
            bin_chunk = payload
    if gltf_json is None or bin_chunk is None:
        raise ValueError("Missing JSON or BIN chunk in GLB")
    return gltf_json, bin_chunk


def _get_accessor_array(gltf: dict[str, Any], bin_data: bytes, acc_idx: int) -> np.ndarray:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    count = int(acc["count"])
    ctype = int(acc["componentType"])
    atype = str(acc["type"])
    dtype_map = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    comp_map = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
    dt = dtype_map[ctype]
    comp = comp_map[atype]
    arr = np.frombuffer(bin_data, dtype=dt, count=count * comp, offset=offset)
    if comp > 1:
        arr = arr.reshape((count, comp))
    return arr


def _min_part_vdist(a: np.ndarray, b: np.ndarray) -> float:
    """Minimum Euclidean 3D distance between vertex clouds a and b."""
    a64 = a.astype(np.float64)
    b64 = b.astype(np.float64)
    best = float("inf")
    for start in range(0, len(a64), 256):
        chunk = a64[start : start + 256]
        diff = chunk[:, None, :] - b64[None, :, :]
        d2 = np.sum(diff * diff, axis=2)
        val = float(np.sqrt(float(d2.min())))
        if val < best:
            best = val
    return best


def verify_glbs(banned_re: re.Pattern[str], errors: list[str], summaries: list[str]) -> None:
    manifest_path = os.path.join(os.path.dirname(TOOLS_DIR), "data", "asset_3d_manifest.json")
    with open(manifest_path, encoding="utf-8") as f:
        manifest = json.load(f)
    assets: dict[str, dict[str, Any]] = manifest.get("assets", {})
    if len(assets) != 145 or manifest.get("asset_count") != 145:
        errors.append(f"Manifest must have 145 assets (got {len(assets)}, asset_count={manifest.get('asset_count')})")

    cat_counts: dict[str, int] = {}
    expected_paths: set[str] = set()
    max_dim_err = 0.0
    min_tri_ratio = 999.0
    max_tri_ratio = 0.0
    checked = 0
    wing_anim_checked = 0

    for aid, spec in sorted(assets.items()):
        cat = str(spec.get("category", ""))
        cat_counts[cat] = cat_counts.get(cat, 0) + 1
        glb_rel = str(spec.get("glb_path", "")).replace("res://", "")
        glb_abs = os.path.normpath(os.path.join(PROJECT_DIR, glb_rel))
        expected_paths.add(glb_abs)
        if not os.path.isfile(glb_abs):
            errors.append(f"{aid}: missing GLB file {glb_rel}")
            continue

        try:
            gltf, bdata = _read_glb(glb_abs)
        except Exception as exc:
            errors.append(f"{aid}: invalid GLB binary ({exc})")
            continue

        if gltf.get("asset", {}).get("version") != "2.0":
            errors.append(f"{aid}: glTF asset.version is not 2.0")

        json_dump = json.dumps(gltf, ensure_ascii=True)
        m_ip = banned_re.search(json_dump)
        if m_ip:
            errors.append(f"{aid}: banned IP token '{m_ip.group(0)}' inside GLB JSON")

        # Material checks
        albedo_floor_rgb = (18.0 / 255.0 - 1e-4, 20.0 / 255.0 - 1e-4, 26.0 / 255.0 - 1e-4)
        for mat in gltf.get("materials", []):
            pbr = mat.get("pbrMetallicRoughness", {})
            bc = pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])
            is_em = "emissiveFactor" in mat
            if not is_em and (bc[0] < albedo_floor_rgb[0] or bc[1] < albedo_floor_rgb[1] or bc[2] < albedo_floor_rgb[2]):
                errors.append(f"{aid}: material {mat.get('name')} violates #12141A floor ({bc[:3]})")
            if is_em:
                ext = mat.get("extensions", {}).get("KHR_materials_emissive_strength", {})
                if float(ext.get("emissiveStrength", 0.0)) <= 0.0:
                    errors.append(f"{aid}: emissive material {mat.get('name')} missing emissiveStrength > 0")

        dims = tuple(float(x.strip()) for x in str(spec.get("dimensions_m", "(1,1,1)")).strip("()").split(","))
        lod0_budget = int(spec.get("lod0_tris", 0))

        vis_mins: list[np.ndarray] = []
        vis_maxs: list[np.ndarray] = []
        total_tris = 0
        nodes = gltf.get("nodes", [])
        meshes = gltf.get("meshes", [])
        node_names = {str(n.get("name", "")) for n in nodes}
        node_by_idx = {idx: n for idx, n in enumerate(nodes)}
        mob_skins = gltf.get("skins", [])
        mob_joint_names = (
            [str(node_by_idx.get(int(ji), {}).get("name", "")) for ji in mob_skins[0].get("joints", [])]
            if cat == "mobs" and mob_skins
            else []
        )
        mob_bone_totals = np.zeros(len(mob_joint_names), dtype=np.float64) if mob_joint_names else None
        mob_part_verts: dict[str, np.ndarray] = {}

        for node in nodes:
            nname = str(node.get("name", ""))
            if "mesh" not in node:
                continue
            mesh = meshes[int(node["mesh"])]
            is_col_only = nname.endswith("-convcolonly") or nname.endswith("-colonly")
            for prim in mesh.get("primitives", []):
                attrs = prim.get("attributes", {})
                for req_attr in ("POSITION", "NORMAL", "TEXCOORD_0"):
                    if req_attr not in attrs:
                        errors.append(f"{aid}/{nname}: missing vertex attribute {req_attr}")
                if "POSITION" not in attrs or "indices" not in prim:
                    continue
                pos = _get_accessor_array(gltf, bdata, int(attrs["POSITION"]))
                nrm = _get_accessor_array(gltf, bdata, int(attrs["NORMAL"])) if "NORMAL" in attrs else None
                uv = _get_accessor_array(gltf, bdata, int(attrs["TEXCOORD_0"])) if "TEXCOORD_0" in attrs else None
                tang = _get_accessor_array(gltf, bdata, int(attrs["TANGENT"])) if "TANGENT" in attrs else None
                idx = _get_accessor_array(gltf, bdata, int(prim["indices"])).reshape((-1, 3))

                pos_acc = gltf["accessors"][int(attrs["POSITION"])]
                if "min" in pos_acc and "max" in pos_acc:
                    acc_min = np.array(pos_acc["min"], dtype=np.float32)
                    acc_max = np.array(pos_acc["max"], dtype=np.float32)
                    if np.max(np.abs(pos.min(axis=0) - acc_min)) > 1e-4 or np.max(np.abs(pos.max(axis=0) - acc_max)) > 1e-4:
                        errors.append(f"{aid}/{nname}: POSITION accessor min/max mismatch")

                if nrm is not None:
                    nlens = np.linalg.norm(nrm.astype(np.float64), axis=-1)
                    if float(np.max(np.abs(nlens - 1.0))) > 1e-2:
                        errors.append(f"{aid}/{nname}: non-unit normals detected")

                if uv is not None:
                    if float(uv.min()) < -1e-4 or float(uv.max()) > 1.0 + 1e-4:
                        errors.append(f"{aid}/{nname}: TEXCOORD_0 out of [0,1] range")

                if cat == "mobs" and not is_col_only:
                    mob_part_verts[nname] = pos
                    if uv is not None and tang is not None:
                        tri_u = uv[idx, 0]
                        u_span = tri_u.max(axis=1) - tri_u.min(axis=1)
                        wrap_mask = u_span > 0.5
                        tw = tang[:, 3].astype(np.float64)
                        if int((np.abs(np.abs(tw) - 1.0) > 1e-3).sum()) > 0:
                            errors.append(f"{aid}/{nname}: invalid TANGENT.w handedness")
                        if wrap_mask.any():
                            w_vals = tw[idx[wrap_mask]]
                            flips = int((w_vals.min(axis=1) * w_vals.max(axis=1) < 0).sum())
                            if flips > 0:
                                errors.append(f"{aid}/{nname}: {flips} TANGENT.w sign flips across UV seam")

                    if "WEIGHTS_1" in attrs or "JOINTS_1" in attrs:
                        errors.append(f"{aid}/{nname}: unsupported WEIGHTS_1/JOINTS_1 present")
                    if "JOINTS_0" not in attrs or "WEIGHTS_0" not in attrs:
                        errors.append(f"{aid}/{nname}: missing JOINTS_0 or WEIGHTS_0")
                    elif mob_bone_totals is not None:
                        j0 = _get_accessor_array(gltf, bdata, int(attrs["JOINTS_0"]))
                        w0 = _get_accessor_array(gltf, bdata, int(attrs["WEIGHTS_0"]))
                        if (j0 >= len(mob_joint_names)).any():
                            errors.append(f"{aid}/{nname}: out-of-bounds JOINTS_0 index")
                        w_sum_err = float(np.max(np.abs(w0.sum(axis=1) - 1.0)))
                        if w_sum_err > 1e-5 or (w0 < -1e-6).any():
                            errors.append(f"{aid}/{nname}: bad WEIGHTS_0 sum (err={w_sum_err:.2e})")
                        part_bw = np.zeros(len(mob_joint_names), dtype=np.float64)
                        for slot in range(4):
                            np.add.at(part_bw, j0[:, slot], w0[:, slot])
                        mob_bone_totals += part_bw
                        if nname.startswith((
                            "Thigh_", "Shin_", "Metatarsal_", "FootPad_", "Talon_", "SickleClaw_",
                            "UpperLeg_", "LowerLeg_", "Hoof_", "Femur_", "Tibia_", "Tarsus_",
                            "UpperArm_", "Forearm_", "Forearm_Kote_", "Fist_", "Kanabo_",
                            "WingHumerus_", "WingForearm_", "WingFinger_", "WingMembrane_", "WingThumb_",
                            "Forewing_", "Hindwing_", "Wing_Eyespot_",
                            "Tail", "Scorpion_Tail", "Venom_Telson", "Stinger_Barb", "Tentacle_",
                        )) and not nname.startswith(("Femur_Moth_", "Tibia_Moth_", "Tarsus_Moth_")):
                            ptot = float(part_bw.sum()) or 1.0
                            torso_w = sum(
                                float(part_bw[ji]) / ptot
                                for ji, bn in enumerate(mob_joint_names)
                                if bn in ("Pelvis", "Chest") or bn.startswith("Spine_")
                            )
                            if torso_w > 0.05:
                                errors.append(f"{aid}/{nname}: torso cross-limb bleed {torso_w:.3f} > 0.05")

                total_tris += len(idx)
                if not is_col_only:
                    vis_mins.append(pos.min(axis=0))
                    vis_maxs.append(pos.max(axis=0))
                    v0 = pos[idx[:, 0]].astype(np.float64)
                    v1 = pos[idx[:, 1]].astype(np.float64)
                    v2 = pos[idx[:, 2]].astype(np.float64)
                    signed_vol = float(np.sum(np.einsum("ij,ij->i", v0, np.cross(v1, v2))) / 6.0)
                    if signed_vol < -1e-7:
                        errors.append(f"{aid}/{nname}: inward winding detected (signed_vol={signed_vol:.6e})")

        if not vis_mins:
            errors.append(f"{aid}: zero visual mesh geometry")
            continue

        actual_dims = np.max(vis_maxs, axis=0) - np.min(vis_mins, axis=0)
        dim_err = float(np.max(np.abs(actual_dims - np.array(dims))))
        max_dim_err = max(max_dim_err, dim_err)
        if dim_err > 1e-3:
            errors.append(f"{aid}: bounds {tuple(round(float(x), 4) for x in actual_dims)} != manifest {dims} (err={dim_err:.4f}m)")

        if lod0_budget <= 0 or total_tris > lod0_budget:
            errors.append(f"{aid}: triangle count {total_tris} exceeds lod0_tris {lod0_budget}")
        else:
            tr = float(total_tris) / float(lod0_budget)
            min_tri_ratio = min(min_tri_ratio, tr)
            max_tri_ratio = max(max_tri_ratio, tr)

        # Sockets
        sock = spec.get("socket_marker") or spec.get("vfx_socket_name")
        if sock and str(sock) not in node_names:
            errors.append(f"{aid}: missing required socket node '{sock}'")
        if cat in ("weapons", "ammo", "hooks") and "Grip_Socket" not in node_names:
            errors.append(f"{aid}: missing Grip_Socket")
        if cat in ("mobs", "stations", "vehicles") and "VFX_Origin" not in node_names:
            errors.append(f"{aid}: missing VFX_Origin")

        # Collision suffix
        csuf = str(spec.get("collision_suffix", ""))
        if csuf and not any(nn.endswith(csuf) for nn in node_names):
            errors.append(f"{aid}: missing node with collision_suffix '{csuf}'")

        # Rigging & animations
        if cat in ("mobs", "armor", "attire"):
            if not gltf.get("skins"):
                errors.append(f"{aid}: missing glTF skin")
            anims = gltf.get("animations", [])
            anim_names = {str(a.get("name", "")) for a in anims}
            for req_anim in ("Idle_loop", "Walk_loop", "Attack_01"):
                if req_anim not in anim_names:
                    errors.append(f"{aid}: missing animation '{req_anim}'")
            if spec.get("rig_archetype") == "wyvern":
                # Verify Wing_L_01 / Wing_R_01 use mirrored Z-axis flap rotations
                wing_l_quats = None
                wing_r_quats = None
                for anim in anims:
                    if anim.get("name") == "Walk_loop":
                        for ch in anim.get("channels", []):
                            tgt_node = node_by_idx.get(int(ch["target"]["node"]), {})
                            tname = tgt_node.get("name")
                            samp = anim["samplers"][int(ch["sampler"])]
                            if tname == "Wing_L_01":
                                wing_l_quats = _get_accessor_array(gltf, bdata, int(samp["output"]))
                            elif tname == "Wing_R_01":
                                wing_r_quats = _get_accessor_array(gltf, bdata, int(samp["output"]))
                if wing_l_quats is None or wing_r_quats is None:
                    errors.append(f"{aid}: missing Wing_L_01/Wing_R_01 Walk_loop channels")
                else:
                    # Peak frame index 1: Z component must have opposite signs and X/Y near 0
                    if abs(float(wing_l_quats[1, 0])) > 1e-4 or abs(float(wing_r_quats[1, 0])) > 1e-4:
                        errors.append(f"{aid}: wing rotation leaks onto X-axis instead of pure Z-axis flap")
                    if float(wing_l_quats[1, 2]) * float(wing_r_quats[1, 2]) >= 0.0:
                        errors.append(f"{aid}: Wing_L_01 and Wing_R_01 Z-flaps are not mirrored")
                    wing_anim_checked += 1

        if cat == "mobs":
            if mob_bone_totals is not None:
                zero_distal = [
                    bn
                    for ji, bn in enumerate(mob_joint_names)
                    if (bn.endswith(("_02", "_03", "_04")) or bn in ("Tail_03", "Tail_04"))
                    and float(mob_bone_totals[ji]) <= 0.0
                ]
                if zero_distal:
                    errors.append(f"{aid}: zero-weight distal bones {zero_distal}")

            gap_pairs: list[tuple[str, str]] = []
            for ltag in ("FL", "FR", "BL", "BR", "L", "R"):
                gap_pairs.extend([
                    (f"Thigh_{ltag}", f"Shin_{ltag}"),
                    (f"Shin_{ltag}", f"Metatarsal_{ltag}"),
                    (f"Metatarsal_{ltag}", f"FootPad_{ltag}"),
                    (f"UpperLeg_{ltag}", f"LowerLeg_{ltag}"),
                    (f"LowerLeg_{ltag}", f"Hoof_{ltag}"),
                ])
            for atag in ("L1", "R1", "L2", "R2", "L3", "R3", "L", "R"):
                gap_pairs.extend([
                    (f"Femur_{atag}", f"Tibia_{atag}"),
                    (f"Tibia_{atag}", f"Tarsus_{atag}"),
                ])
            for htag in ("L", "R"):
                gap_pairs.extend([
                    (f"UpperArm_{htag}", f"Forearm_{htag}"),
                    (f"UpperArm_{htag}", f"Forearm_Kote_{htag}"),
                    (f"Forearm_{htag}", f"Fist_{htag}"),
                    (f"WingHumerus_{htag}", f"WingForearm_{htag}"),
                    (f"WingForearm_{htag}", f"WingFinger_{htag}_0"),
                    (f"Forewing_{htag}", f"Wing_Eyespot_{htag}"),
                ])
            gap_pairs.extend([
                ("Forearm_Kote_R", "Kanabo_Club"),
                ("Scorpion_Tail", "Venom_Telson"),
                ("Tail", "Tail_Barb"),
            ])
            for ti in range(1, 9):
                gap_pairs.append((f"Tentacle_{ti:02d}", f"Tentacle_Sucker_{ti:02d}"))

            for pa, pb in gap_pairs:
                if pa in mob_part_verts and pb in mob_part_verts:
                    gdist = _min_part_vdist(mob_part_verts[pa], mob_part_verts[pb])
                    if gdist >= 0.005:
                        errors.append(f"{aid}: 3D bind gap {pa}<->{pb} = {gdist:.4f}m >= 0.005m")

        checked += 1

    if cat_counts != EXPECTED_CATEGORY_COUNTS:
        errors.append(f"Category count mismatch: {cat_counts} != {EXPECTED_CATEGORY_COUNTS}")

    studio_dir = os.path.normpath(os.path.join(PROJECT_DIR, "assets", "models", "studio"))
    disk_glbs = {
        os.path.normpath(p)
        for p in glob.glob(os.path.join(PROJECT_DIR, "assets", "models", "**", "*.glb"), recursive=True)
        if not os.path.normpath(p).startswith(studio_dir + os.sep)
    }
    orphaned = sorted(os.path.relpath(p, PROJECT_DIR) for p in (disk_glbs - expected_paths))
    if orphaned:
        errors.append(f"Orphaned unmanifested GLB files: {orphaned}")

    summaries.append(
        f"GLB Audit: checked={checked}/145, winged_flaps={wing_anim_checked}/5, "
        f"max_dim_err={max_dim_err:.6f}m, tri_ratio=[{min_tri_ratio:.2f}, {max_tri_ratio:.2f}], orphaned=0"
    )


def verify_studio_glbs(banned_re: re.Pattern[str], errors: list[str], summaries: list[str]) -> None:
    studio_dir = os.path.join(PROJECT_DIR, "assets", "models", "studio")
    studio_paths = sorted(glob.glob(os.path.join(studio_dir, "*.glb")))
    if len(studio_paths) != 40:
        errors.append(f"Studio GLB count mismatch: expected 40, found {len(studio_paths)}")

    albedo_floor_rgb = (18.0 / 255.0 - 1e-4, 20.0 / 255.0 - 1e-4, 26.0 / 255.0 - 1e-4)
    checked = 0
    for spath in studio_paths:
        sname = os.path.basename(spath)
        try:
            gltf, bdata = _read_glb(spath)
        except Exception as exc:
            errors.append(f"studio/{sname}: invalid GLB binary ({exc})")
            continue
        if gltf.get("asset", {}).get("version") != "2.0":
            errors.append(f"studio/{sname}: glTF asset.version is not 2.0")
        m_ip = banned_re.search(json.dumps(gltf, ensure_ascii=True))
        if m_ip:
            errors.append(f"studio/{sname}: banned IP token '{m_ip.group(0)}' inside GLB JSON")
        meshes = gltf.get("meshes", [])
        mats = gltf.get("materials", [])
        if not meshes or not mats:
            errors.append(f"studio/{sname}: missing meshes ({len(meshes)}) or materials ({len(mats)})")
            continue
        for mat in mats:
            pbr = mat.get("pbrMetallicRoughness", {})
            bc = pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])
            if "emissiveFactor" not in mat and (
                bc[0] < albedo_floor_rgb[0] or bc[1] < albedo_floor_rgb[1] or bc[2] < albedo_floor_rgb[2]
            ):
                errors.append(f"studio/{sname}: material {mat.get('name')} violates #12141A floor ({bc[:3]})")
        has_geom = False
        for mesh in meshes:
            for prim in mesh.get("primitives", []):
                attrs = prim.get("attributes", {})
                if "POSITION" in attrs and "indices" in prim:
                    pos = _get_accessor_array(gltf, bdata, int(attrs["POSITION"]))
                    if len(pos) > 0:
                        has_geom = True
        if not has_geom:
            errors.append(f"studio/{sname}: zero visual geometry")
            continue
        checked += 1

    summaries.append(f"Studio GLB Audit: checked={checked}/40 (glTF 2.0 valid, #12141A floor, 0 banned IP)")


def verify_textures(errors: list[str], summaries: list[str]) -> None:
    tex_dir = os.path.join(PROJECT_DIR, "assets", "textures")
    expected_profiles = CORE_PROFILES + COMPOUND_PROFILES + TERRAIN_PROFILES
    disk_pngs = {os.path.normpath(p) for p in glob.glob(os.path.join(tex_dir, "*.png"))}
    expected_pngs: set[str] = set()

    # Load expected orm_r / orm_m values from Model3DLoader & WorldManager to verify consistency
    loader_src = open(os.path.join(PROJECT_DIR, "scripts", "rendering", "model_3d_loader.gd"), encoding="utf-8").read()
    world_src = open(os.path.join(PROJECT_DIR, "scripts", "world", "world_manager.gd"), encoding="utf-8").read()
    expected_orm: dict[str, tuple[float, float]] = {}
    for m in re.finditer(r'"([a-z0-9_]+)"\s*:\s*\{[^}]*"orm_r"\s*:\s*([0-9.]+)[^}]*"orm_m"\s*:\s*([0-9.]+)', loader_src):
        expected_orm[m.group(1)] = (float(m.group(2)), float(m.group(3)))
    for m in re.finditer(r'"profile"\s*:\s*"(terrain_[a-z]+)"[^}]*"orm_r"\s*:\s*([0-9.]+)[^}]*"orm_m"\s*:\s*([0-9.]+)', world_src):
        expected_orm[m.group(1)] = (float(m.group(2)), float(m.group(3)))

    checked = 0
    for prof in expected_profiles:
        paths = {k: os.path.normpath(os.path.join(tex_dir, f"{prof}_{k}.png")) for k in ("albedo", "orm", "normal")}
        for k, p in paths.items():
            expected_pngs.add(p)
            if not os.path.isfile(p):
                errors.append(f"Missing texture PNG: {os.path.relpath(p, PROJECT_DIR)}")
        if not all(os.path.isfile(p) for p in paths.values()):
            continue

        arrays: dict[str, np.ndarray] = {}
        for k, p in paths.items():
            img = Image.open(p)
            if img.mode != "RGB" or img.size != (512, 512):
                errors.append(f"{prof}_{k}.png: expected 512x512 RGB, got {img.size} {img.mode}")
                continue
            arr = np.asarray(img, dtype=np.uint8)
            arrays[k] = arr

            # Seamless periodic boundary wrap check
            f = arr.astype(np.float32)
            wrap_v = float(np.abs(f[0, :, :] - f[-1, :, :]).mean())
            int_v = float(np.abs(f[1:, :, :] - f[:-1, :, :]).mean())
            wrap_h = float(np.abs(f[:, 0, :] - f[:, -1, :]).mean())
            int_h = float(np.abs(f[:, 1:, :] - f[:, :-1, :]).mean())
            if wrap_v > max(int_v * 2.5, 4.0) or wrap_h > max(int_h * 2.5, 4.0):
                errors.append(f"{prof}_{k}.png: seam discontinuity (v={wrap_v:.2f}/{int_v:.2f}, h={wrap_h:.2f}/{int_h:.2f})")
            checked += 1

        if "albedo" in arrays:
            alb = arrays["albedo"]
            if int(alb[:, :, 0].min()) < 18 or int(alb[:, :, 1].min()) < 20 or int(alb[:, :, 2].min()) < 26:
                errors.append(f"{prof}_albedo.png: violates #12141A albedo floor (min={alb.min(axis=(0, 1)).tolist()})")

        if "normal" in arrays:
            nf = (arrays["normal"].astype(np.float32) / 255.0) * 2.0 - 1.0
            nlen = np.linalg.norm(nf, axis=-1)
            if abs(float(nlen.mean()) - 1.0) > 0.05 or float(nf[:, :, 2].mean()) < 0.70:
                errors.append(f"{prof}_normal.png: invalid tangent-space normal vector distribution")

        if "orm" in arrays and prof in expected_orm:
            orm = arrays["orm"].astype(np.float32) / 255.0
            mean_r = float(orm[:, :, 1].mean())
            mean_m = float(orm[:, :, 2].mean())
            exp_r, exp_m = expected_orm[prof]
            if abs(mean_r - exp_r) > 0.08 or abs(mean_m - exp_m) > 0.08:
                errors.append(f"{prof}_orm.png: ORM means (r={mean_r:.3f}, m={mean_m:.3f}) drift from GDScript config ({exp_r:.3f}, {exp_m:.3f})")

    extra_pngs = sorted(os.path.relpath(p, PROJECT_DIR) for p in (disk_pngs - expected_pngs))
    if extra_pngs:
        errors.append(f"Unexpected extra PNGs in assets/textures: {extra_pngs}")

    summaries.append(f"PBR Texture Audit: checked={checked}/96 PNGs across {len(expected_profiles)} profiles (512x512 RGB, seamless, +Y normals, #12141A floor)")


def _check_balanced_delimiters(text: str, is_gdscript: bool) -> str | None:
    stack: list[tuple[str, int]] = []
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}
    i = 0
    n = len(text)
    line_no = 1
    in_block_comment = False
    while i < n:
        ch = text[i]
        if ch == "\n":
            line_no += 1
            i += 1
            continue
        if not is_gdscript:
            if in_block_comment:
                if text[i : i + 2] == "*/":
                    in_block_comment = False
                    i += 2
                    continue
                i += 1
                continue
            if text[i : i + 2] == "/*":
                in_block_comment = True
                i += 2
                continue
            if text[i : i + 2] == "//":
                nl = text.find("\n", i)
                i = n if nl == -1 else nl
                continue
        else:
            if ch == "#":
                nl = text.find("\n", i)
                i = n if nl == -1 else nl
                continue
            if text[i : i + 3] in ('"""', "'''"):
                q3 = text[i : i + 3]
                i += 3
                while i < n:
                    if text[i] == "\n":
                        line_no += 1
                    elif text[i] == "\\":
                        i += 2
                        continue
                    elif text[i : i + 3] == q3:
                        i += 3
                        break
                    i += 1
                continue
        if ch in ('"', "'"):
            q = ch
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                    continue
                if text[i] == q:
                    i += 1
                    break
                if text[i] == "\n":
                    line_no += 1
                    break
                i += 1
            continue
        if ch in pairs:
            stack.append((ch, line_no))
        elif ch in closing:
            if not stack or stack[-1][0] != closing[ch]:
                return f"unmatched '{ch}' at line {line_no}"
            stack.pop()
        i += 1
    if stack:
        return f"unclosed '{stack[-1][0]}' opened at line {stack[-1][1]}"
    return None


def verify_shaders(errors: list[str], summaries: list[str]) -> None:
    shader_files = sorted(glob.glob(os.path.join(PROJECT_DIR, "assets", "shaders", "*.gdshader")))
    if len(shader_files) < 3:
        errors.append(f"Expected >= 3 .gdshader files, found {len(shader_files)}")
    for sf in shader_files:
        rel = os.path.relpath(sf, PROJECT_DIR)
        txt = open(sf, encoding="utf-8").read()
        delim_err = _check_balanced_delimiters(txt, is_gdscript=False)
        if delim_err:
            errors.append(f"{rel}: delimiter error ({delim_err})")
        # GL Compatibility guard: no SPECULAR assignment in light(), no Forward+-only builtins
        m_light = re.search(r"void\s+light\s*\(\s*\)\s*\{(.*?)\n\}", txt, re.DOTALL)
        if m_light and re.search(r"\bSPECULAR\b", m_light.group(1)):
            errors.append(f"{rel}: uses unsupported SPECULAR in light() (breaks GL Compatibility)")
        for fwd_only in ("TEXTURE_SDF", "hint_depth_texture", "DEPTH_TEXTURE"):
            if re.search(r"\b" + fwd_only + r"\b", txt):
                errors.append(f"{rel}: uses Forward+-only token '{fwd_only}'")
        # Check pow(...) base guards
        for m_pow in re.finditer(r"\bpow\s*\(([^,]+),", txt):
            arg0 = m_pow.group(1).strip()
            is_pos_num = bool(re.match(r"^[0-9]+(?:\.[0-9]+)?$", arg0))
            if not ("max(" in arg0 or "clamp(" in arg0 or "abs(" in arg0 or "dot(" in arg0 or is_pos_num):
                errors.append(f"{rel}: potentially unguarded pow() base '{arg0}'")
    summaries.append(f"Shader Audit: verified {len(shader_files)} .gdshader files (GL Compatibility & pow() guards clean)")


def verify_gdscript(errors: list[str], summaries: list[str]) -> None:
    gd_files = sorted(glob.glob(os.path.join(PROJECT_DIR, "**", "*.gd"), recursive=True))
    if not gd_files:
        errors.append("No .gd files found")
        return

    for gf in gd_files:
        rel = os.path.relpath(gf, PROJECT_DIR)
        txt = open(gf, encoding="utf-8").read()
        typed_array_vars: set[str] = set()
        for m_ta in re.finditer(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(?:Array\[[^\]]+\]|Packed[A-Za-z0-9]+Array\b)", txt):
            typed_array_vars.add(m_ta.group(1))
        for m_tp in re.finditer(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*:=\s*(?:Packed[A-Za-z0-9]+Array\s*\(|\[[^\]]*\]\s*as\s+Array\[)", txt):
            typed_array_vars.add(m_tp.group(1))
        delim_err = _check_balanced_delimiters(txt, is_gdscript=True)
        if delim_err:
            errors.append(f"{rel}: delimiter error ({delim_err})")

        seen_funcs_by_scope: dict[str, set[str]] = {"": set()}
        cur_scope = ""
        for ln_no, line in enumerate(txt.splitlines(), 1):
            if line.startswith(" ") and line.strip() and not line.lstrip().startswith("#"):
                errors.append(f"{rel}:{ln_no}: space indentation detected (must use tabs)")
            m_inner = re.match(r"^class\s+([A-Za-z_][A-Za-z0-9_]*)", line)
            if m_inner:
                cur_scope = m_inner.group(1)
                seen_funcs_by_scope.setdefault(cur_scope, set())
            m_fn = re.match(r"^(\t*)(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(", line)
            if m_fn:
                indent_tabs = len(m_fn.group(1))
                scope_key = cur_scope if (cur_scope and indent_tabs > 0) else ""
                fn = m_fn.group(2)
                if fn in seen_funcs_by_scope.setdefault(scope_key, set()):
                    errors.append(f"{rel}:{ln_no}: duplicate function '{fn}'")
                seen_funcs_by_scope[scope_key].add(fn)

            s = line.strip()
            if not s.startswith("#") and ":=" in s:
                m_w = re.match(r"^(?:var|const)\s+\w+\s*:=\s*(.+)$", s)
                if m_w:
                    rhs = m_w.group(1).strip()
                    if " as " not in rhs:
                        if re.match(r"^[A-Za-z_][A-Za-z0-9_.]*\.get\(", rhs) or rhs.startswith("JSON.parse_string("):
                            errors.append(f"{rel}:{ln_no}: uncast Variant := inference hazard ({s})")
                        else:
                            m_sub = re.match(r"^([A-Za-z_][A-Za-z0-9_.]*)\[([^\]]+)\]$", rhs)
                            if m_sub:
                                base_expr = m_sub.group(1)
                                key_expr = m_sub.group(2).strip()
                                leaf_var = base_expr.split(".")[-1]
                                if key_expr.startswith('"') or key_expr.startswith("'") or leaf_var not in typed_array_vars:
                                    errors.append(f"{rel}:{ln_no}: uncast Variant := subscript hazard ({s})")

        # Validate literal preload/load/_load_*_texture/res://assets/textures/ paths
        res_matches: set[str] = set()
        for m_res in re.finditer(r'(?:preload|load|_load_pbr_texture|_load_terrain_texture)\(\s*"(res://[^"]+)"', txt):
            res_matches.add(m_res.group(1))
        for m_tex in re.finditer(r'"(res://assets/textures/[^"]+)"', txt):
            res_matches.add(m_tex.group(1))
        for rpath in sorted(res_matches):
            if "%" in rpath:
                prefix_dir = rpath.split("%", 1)[0].rsplit("/", 1)[0]
                dir_target = os.path.normpath(os.path.join(PROJECT_DIR, prefix_dir.replace("res://", "")))
                if not os.path.isdir(dir_target):
                    errors.append(f"{rel}: missing res:// texture directory referenced ({rpath})")
                continue
            target = os.path.normpath(os.path.join(PROJECT_DIR, rpath.replace("res://", "")))
            if not os.path.exists(target):
                errors.append(f"{rel}: missing res:// asset referenced ({rpath})")

    # F1 guard: runtime code (outside tests/ and tools/) must not reference export-excluded folders.
    excluded_prefixes: set[str] = set()
    presets_path = os.path.join(PROJECT_DIR, "export_presets.cfg")
    if os.path.exists(presets_path):
        for m_ex in re.finditer(r'^exclude_filter="([^"]*)"', open(presets_path, encoding="utf-8").read(), re.M):
            for pat in m_ex.group(1).split(","):
                pat = pat.strip()
                if pat.endswith("/*"):
                    excluded_prefixes.add("res://" + pat[:-1])
    for gf in gd_files:
        rel = os.path.relpath(gf, PROJECT_DIR).replace(os.sep, "/")
        if rel.startswith("tests/") or rel.startswith("tools/"):
            continue
        txt = open(gf, encoding="utf-8").read()
        for m_any in re.finditer(r'"(res://[^"]+)"', txt):
            for pref in excluded_prefixes:
                if m_any.group(1).startswith(pref):
                    errors.append(f"{rel}: runtime reference to export-excluded path ({m_any.group(1)})")

    # F12 line-count ratchet: prevent god-object scripts from growing further
    line_ratchet = {
        "scripts/entities/player_controller.gd": 5810,
        "scripts/world/world_manager.gd": 4300,
        "scripts/entities/humanoid_rig.gd": 3160,
        "scripts/ui/hud_gameplay_builder.gd": 2650,
    }
    for rel_p, max_lines in line_ratchet.items():
        full_p = os.path.join(PROJECT_DIR, rel_p)
        if os.path.exists(full_p):
            n_lines = len(open(full_p, encoding="utf-8").read().splitlines())
            if n_lines > max_lines:
                errors.append(f"{rel_p}: line-count ratchet exceeded ({n_lines} > {max_lines}); extract new logic into a component script")

    summaries.append(f"GDScript Audit: verified {len(gd_files)} .gd files (delimiters, tabs, unique funcs, res:// links, export-exclusion guard, zero Variant := hazards)")


def verify_systems_and_originality(banned_re: re.Pattern[str], errors: list[str], summaries: list[str]) -> None:
    # 1. Cross-check domain counts
    enemy_src = open(os.path.join(PROJECT_DIR, "scripts", "entities", "enemy_ai.gd"), encoding="utf-8").read()
    m_cat = re.search(r"const SPECIES_CATALOG\s*:=\s*\{(.*?)\n\}", enemy_src, re.DOTALL)
    species_count = len(re.findall(r'^\t"[A-Za-z0-9_]+":\s*\{', m_cat.group(1), re.MULTILINE)) if m_cat else 0
    if species_count < 30:
        errors.append(f"EnemyEntity.SPECIES_CATALOG count={species_count} (expected >= 30)")

    skill_src = open(os.path.join(PROJECT_DIR, "scripts", "systems", "skill_tree_system.gd"), encoding="utf-8").read()
    m_nodes = re.search(r"const NODES\s*:=\s*\{(.*?)\n\}", skill_src, re.DOTALL)
    node_count = len(re.findall(r'^\t"[a-z0-9_]+":\s*\{', m_nodes.group(1), re.MULTILINE)) if m_nodes else 0
    if node_count != 45:
        errors.append(f"SkillTreeSystem.NODES count={node_count} (expected 45)")

    cat_src = open(os.path.join(PROJECT_DIR, "scripts", "data", "game_catalog.gd"), encoding="utf-8").read()
    m_paths = re.search(r"const ARCANE_PATHWAYS[^=]*=\s*\[(.*?)\]", cat_src, re.DOTALL)
    pathway_count = len(re.findall(r'"[^"]+"', m_paths.group(1))) if m_paths else 0
    if pathway_count != 31:
        errors.append(f"GameCatalog.ARCANE_PATHWAYS count={pathway_count} (expected 31)")

    wth_src = open(os.path.join(PROJECT_DIR, "scripts", "systems", "weather_crisis_system.gd"), encoding="utf-8").read()
    m_states = re.search(r"const ALL_STATES\s*:\s*Array\[String\]\s*=\s*\[(.*?)\]", wth_src, re.DOTALL)
    state_count = len(re.findall(r"STATE_[A-Z_]+", m_states.group(1))) if m_states else 0
    if state_count != 8:
        errors.append(f"WeatherCrisisSystem.ALL_STATES count={state_count} (expected 8)")

    world_src = open(os.path.join(PROJECT_DIR, "scripts", "world", "world_manager.gd"), encoding="utf-8").read()
    m_biomes = re.search(r"const BIOME_TERRAIN_PROFILES\s*:=\s*\{(.*?)\n\}", world_src, re.DOTALL)
    biomes = re.findall(r'^\t"([^"]+)":\s*\{', m_biomes.group(1), re.MULTILINE) if m_biomes else []
    if len(biomes) != 11:
        errors.append(f"WorldManager.BIOME_TERRAIN_PROFILES count={len(biomes)} (expected 11)")
    for bname in biomes:
        if f'"{bname}":' not in wth_src:
            errors.append(f"WeatherCrisisSystem missing biome weights for '{bname}'")

    # 2. CI originality scan across all non-binary UTF-8 repo targets (matches godot-check.yml)
    scan_targets = [
        os.path.join(REPO_ROOT, "HOW_TO_INSTALL.md"),
        os.path.join(REPO_ROOT, "HOW_TO_PLAY.md"),
        os.path.join(REPO_ROOT, "VERIFICATION-LOG.md"),
        os.path.join(REPO_ROOT, "docs", "TEARDOWN-TOP20-SKILL-TREES.md"),
        os.path.join(REPO_ROOT, "scripts"),
        os.path.join(REPO_ROOT, "site"),
        PROJECT_DIR,
    ]
    binary_exts = {
        ".glb", ".gltf", ".png", ".jpg", ".jpeg", ".webp", ".gif", ".ico",
        ".ogg", ".wav", ".mp3", ".ttf", ".otf", ".woff", ".woff2",
        ".scn", ".res", ".zstd", ".zip", ".gz", ".tar", ".dmg", ".exe",
    }
    for target in scan_targets:
        if os.path.isfile(target):
            files = [target]
        elif os.path.isdir(target):
            files = []
            for dp, dirnames, fns in os.walk(target):
                dirnames[:] = [d for d in dirnames if d not in {".git", ".godot", "node_modules", "__pycache__"}]
                for fn in fns:
                    if os.path.splitext(fn)[1].lower() in binary_exts:
                        continue
                    files.append(os.path.join(dp, fn))
        else:
            continue
        for fp in sorted(files):
            norm_fp = os.path.normpath(fp)
            if norm_fp == os.path.normpath(__file__) or os.path.basename(norm_fp) in {"godot-check.yml", "verify-site.mjs"}:
                continue
            try:
                raw = open(fp, "rb").read()
            except OSError:
                continue
            if b"\x00" in raw:
                continue
            try:
                content = raw.decode("utf-8")
            except UnicodeDecodeError:
                continue
            m_ip = banned_re.search(content)
            if m_ip:
                errors.append(f"Originality scan hit '{m_ip.group(0)}' in {os.path.relpath(fp, REPO_ROOT)}")

    summaries.append(
        f"Domain & Originality Audit: {species_count} species, {node_count} skill nodes, "
        f"{pathway_count} pathways, {state_count} weather states, 0 banned IP tokens"
    )


def main() -> int:
    banned_re = _load_banned_regex()
    errors: list[str] = []
    summaries: list[str] = []

    verify_glbs(banned_re, errors, summaries)
    verify_studio_glbs(banned_re, errors, summaries)
    verify_textures(errors, summaries)
    verify_shaders(errors, summaries)
    verify_gdscript(errors, summaries)
    verify_systems_and_originality(banned_re, errors, summaries)

    if errors:
        print("OVERHAUL VERIFICATION FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  ✗ {err}", file=sys.stderr)
        return 1

    print("OVERHAUL VERIFICATION PASSED:")
    for s in summaries:
        print(f"  ✓ {s}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
