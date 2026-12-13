#!/usr/bin/env python3
"""Generate 3D glTF 2.0 (.glb) assets in the Legends of Taros manifest.

Supports two execution modes:
1. Pure-Python (numpy + struct, zero Blender/trimesh/pygltflib required):
   python3 lotm_vertical_slice/tools/generate_all_3d_glb_assets.py --categories weapons ammo hooks items stations vehicles armor attire
2. Blender 4.x (bpy):
   blender --background --python lotm_vertical_slice/tools/generate_all_3d_glb_assets.py
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
import json
import math
import os
import struct
import sys
from typing import Any

import numpy as np

try:
    import bpy  # type: ignore
    import bmesh  # type: ignore
    from mathutils import Vector  # type: ignore
    HAS_BLENDER = True
except ImportError:
    bpy = None
    bmesh = None
    Vector = None
    HAS_BLENDER = False

TAU = math.tau
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST_PATH = os.path.join(ROOT, "tools", "asset_3d_manifest.json")
OUTPUT_ROOT = os.path.join(ROOT, "assets", "models")

ASSET_CATEGORY_DIRS = {
    "mobs": "mobs",
    "armor": "armor",
    "attire": "attire",
    "weapons": "weapons",
    "ammo": "weapons",
    "hooks": "hooks",
    "items": "items",
    "stations": "stations",
    "vehicles": "vehicles",
}

NON_MOB_CATEGORIES = (
    "weapons",
    "ammo",
    "hooks",
    "items",
    "stations",
    "vehicles",
    "armor",
    "attire",
)

# DESIGN-PILLARS-TOP50.md: floor dark albedos at #12141A
ALBEDO_FLOOR = (18.0 / 255.0, 20.0 / 255.0, 26.0 / 255.0)


def parse_dimensions(value: Any) -> tuple[float, float, float]:
    if isinstance(value, (list, tuple)):
        return tuple(float(part) for part in value)  # type: ignore[return-value]
    cleaned = str(value).strip().strip("()")
    parts = [float(part.strip()) for part in cleaned.split(",")]
    if len(parts) != 3:
        raise ValueError(f"Expected 3 dimensions, got {value!r}")
    return (parts[0], parts[1], parts[2])


def hex_rgb(value: str) -> tuple[float, float, float]:
    s = str(value).strip().lstrip("#")
    if len(s) != 6:
        raise ValueError(f"Expected 6-digit hex color: {value!r}")
    r = int(s[0:2], 16) / 255.0
    g = int(s[2:4], 16) / 255.0
    b = int(s[4:6], 16) / 255.0
    return (
        max(r, ALBEDO_FLOOR[0]),
        max(g, ALBEDO_FLOOR[1]),
        max(b, ALBEDO_FLOOR[2]),
    )


def hex_rgb_raw(value: str) -> tuple[float, float, float]:
    s = str(value).strip().lstrip("#")
    if len(s) != 6:
        return (0.0, 0.0, 0.0)
    return (
        int(s[0:2], 16) / 255.0,
        int(s[2:4], 16) / 255.0,
        int(s[4:6], 16) / 255.0,
    )


def hex_rgba(value: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    r, g, b = hex_rgb(value)
    return (r, g, b, float(alpha))


def _clamp01(x: float) -> float:
    return max(0.0, min(1.0, float(x)))


def _euler_to_quat(rx: float, ry: float, rz: float) -> tuple[float, float, float, float]:
    cx, sx = math.cos(rx * 0.5), math.sin(rx * 0.5)
    cy, sy = math.cos(ry * 0.5), math.sin(ry * 0.5)
    cz, sz = math.cos(rz * 0.5), math.sin(rz * 0.5)
    qw = cx * cy * cz + sx * sy * sz
    qx = sx * cy * cz - cx * sy * sz
    qy = cx * sy * cz + sx * cy * sz
    qz = cx * cy * sz - sx * sy * cz
    return (qx, qy, qz, qw)


def _rot_matrix_euler(rx: float, ry: float, rz: float) -> np.ndarray:
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    mx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=np.float64)
    my = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=np.float64)
    mz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=np.float64)
    return mz @ my @ mx


# ---------------------------------------------------------------------------
# Pure-Python Scene & Mesh Data Model (Right-Handed glTF 2.0 Y-up, CCW)
# ---------------------------------------------------------------------------

@dataclass
class MaterialSpec:
    name: str
    role: str  # primary | secondary | trim | glass | emissive
    base_color: tuple[float, float, float, float]
    metallic: float = 0.0
    roughness: float = 0.5
    emissive_color: tuple[float, float, float] = (0.0, 0.0, 0.0)
    emissive_strength: float = 0.0
    alpha_mode: str = "OPAQUE"
    double_sided: bool = False


@dataclass
class MeshPart:
    name: str
    material_role: str
    vertices: np.ndarray        # (V, 3) float64
    triangles: np.ndarray       # (T, 3) int32 (CCW outward)
    uvs: np.ndarray             # (V, 2) float64 in [0, 1]
    normals: np.ndarray | None = None
    smooth_angle_deg: float = 42.0
    bone_name: str = "Root"
    is_collision_proxy: bool = False
    is_visual: bool = True

    def tri_count(self) -> int:
        return int(self.triangles.shape[0])


@dataclass
class SocketNode:
    name: str
    position: tuple[float, float, float]
    parent_name: str | None = None


@dataclass
class BoneSpec:
    name: str
    parent: str | None
    head: tuple[float, float, float]


@dataclass
class SceneAsset:
    asset_id: str
    spec: dict[str, Any]
    materials: dict[str, MaterialSpec] = field(default_factory=dict)
    parts: list[MeshPart] = field(default_factory=list)
    sockets: list[SocketNode] = field(default_factory=list)
    bones: list[BoneSpec] = field(default_factory=list)
    rig_name: str | None = None

    def total_tris(self) -> int:
        return sum(p.tri_count() for p in self.parts)


# ---------------------------------------------------------------------------
# Constructive Watertight CCW Mesh Generators
# ---------------------------------------------------------------------------

def _orthonormal_basis(tangent: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    t = tangent.astype(np.float64)
    n = np.linalg.norm(t)
    if n < 1e-9:
        t = np.array([0.0, 1.0, 0.0], dtype=np.float64)
    else:
        t = t / n
    up = np.array([0.0, 1.0, 0.0], dtype=np.float64)
    if abs(float(np.dot(t, up))) > 0.92:
        up = np.array([0.0, 0.0, -1.0], dtype=np.float64)
    u = np.cross(up, t)
    u /= max(float(np.linalg.norm(u)), 1e-9)
    v = np.cross(t, u)
    v /= max(float(np.linalg.norm(v)), 1e-9)
    return (u, v, t)


def _signed_volume(verts: np.ndarray, tris: np.ndarray) -> float:
    v0 = verts[tris[:, 0]]
    v1 = verts[tris[:, 1]]
    v2 = verts[tris[:, 2]]
    return float(np.sum(np.einsum("ij,ij->i", v0, np.cross(v1, v2))) / 6.0)


def _ensure_ccw_closed(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    if len(tris) == 0:
        return tris
    if _signed_volume(verts, tris) < 0.0:
        return tris[:, [0, 2, 1]].copy()
    return tris


def _box_uvs(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    """Compute clean [0, 1] UVs via normalized bounding-box planar/box projection."""
    vmin = verts.min(axis=0)
    vmax = verts.max(axis=0)
    span = np.maximum(vmax - vmin, 1e-5)
    norm_v = np.clip((verts - vmin) / span, 0.0, 1.0)
    # Use dominant spatial extent pair so thin elements stay non-collapsed
    order = np.argsort(span)
    u_ax, v_ax = int(order[2]), int(order[1])
    uvs = np.stack([norm_v[:, u_ax], norm_v[:, v_ax]], axis=1)
    return np.clip(uvs, 0.0, 1.0)


def _split_normals_and_clean(
    verts: np.ndarray,
    tris: np.ndarray,
    uvs: np.ndarray,
    smooth_angle_deg: float = 42.0,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Filter degenerate tris, split hard creases > smooth_angle_deg, return (pos, norm, uv, tris)."""
    if len(tris) == 0:
        return (
            np.zeros((0, 3), dtype=np.float32),
            np.zeros((0, 3), dtype=np.float32),
            np.zeros((0, 2), dtype=np.float32),
            np.zeros((0, 3), dtype=np.int32),
        )

    v0 = verts[tris[:, 0]]
    v1 = verts[tris[:, 1]]
    v2 = verts[tris[:, 2]]
    cross = np.cross(v1 - v0, v2 - v0)
    areas2 = np.linalg.norm(cross, axis=1)
    keep = areas2 > 1e-11
    tris = tris[keep]
    cross = cross[keep]
    areas2 = areas2[keep]
    if len(tris) == 0:
        return (
            np.zeros((0, 3), dtype=np.float32),
            np.zeros((0, 3), dtype=np.float32),
            np.zeros((0, 2), dtype=np.float32),
            np.zeros((0, 3), dtype=np.int32),
        )

    face_normals = cross / areas2[:, None]
    cos_thresh = math.cos(math.radians(smooth_angle_deg))

    # Build incident triangle list per vertex
    vert_tris: list[list[int]] = [[] for _ in range(len(verts))]
    for ti, tri in enumerate(tris):
        vert_tris[int(tri[0])].append(ti)
        vert_tris[int(tri[1])].append(ti)
        vert_tris[int(tri[2])].append(ti)

    out_pos: list[np.ndarray] = []
    out_norm: list[np.ndarray] = []
    out_uv: list[np.ndarray] = []
    corner_map: dict[tuple[int, int], int] = {}

    for vi, tlist in enumerate(vert_tris):
        if not tlist:
            continue
        if smooth_angle_deg <= 1.0:
            # Flat shading: one vertex per incident triangle
            for ti in tlist:
                idx = len(out_pos)
                out_pos.append(verts[vi])
                out_norm.append(face_normals[ti])
                out_uv.append(uvs[vi])
                corner_map[(ti, vi)] = idx
            continue

        # Connected-component clustering of incident face normals at vertex vi
        groups: list[list[int]] = []
        for ti in tlist:
            fn = face_normals[ti]
            placed = False
            for g in groups:
                # Compare against representative normal of group
                if float(np.dot(fn, face_normals[g[0]])) >= cos_thresh:
                    g.append(ti)
                    placed = True
                    break
            if not placed:
                groups.append([ti])

        for g in groups:
            n_sum = np.sum(cross[g], axis=0)
            n_len = float(np.linalg.norm(n_sum))
            n_unit = (n_sum / n_len) if n_len > 1e-10 else face_normals[g[0]]
            idx = len(out_pos)
            out_pos.append(verts[vi])
            out_norm.append(n_unit)
            out_uv.append(uvs[vi])
            for ti in g:
                corner_map[(ti, vi)] = idx

    new_tris = np.empty_like(tris, dtype=np.int32)
    for ti, tri in enumerate(tris):
        new_tris[ti, 0] = corner_map[(ti, int(tri[0]))]
        new_tris[ti, 1] = corner_map[(ti, int(tri[1]))]
        new_tris[ti, 2] = corner_map[(ti, int(tri[2]))]

    pos_arr = np.asarray(out_pos, dtype=np.float32)
    norm_arr = np.asarray(out_norm, dtype=np.float32)
    uv_arr = np.clip(np.asarray(out_uv, dtype=np.float32), 0.0, 1.0)
    return pos_arr, norm_arr, uv_arr, new_tris


def make_loft_part(
    name: str,
    material_role: str,
    rings: list[np.ndarray],
    close_bottom: bool = True,
    close_top: bool = True,
    smooth_angle_deg: float = 42.0,
    bone_name: str = "Root",
) -> MeshPart:
    """Loft closed rings [(S, 3), ...] into a watertight CCW MeshPart."""
    r_cnt = len(rings)
    segs = int(rings[0].shape[0])
    verts_list: list[np.ndarray] = []
    uvs_list: list[tuple[float, float]] = []
    tris_list: list[tuple[int, int, int]] = []

    for ri, ring in enumerate(rings):
        v_coord = ri / max(1, r_cnt - 1)
        for si in range(segs):
            verts_list.append(ring[si])
            uvs_list.append((si / max(1, segs), v_coord))

    for ri in range(r_cnt - 1):
        row0 = ri * segs
        row1 = (ri + 1) * segs
        for si in range(segs):
            sn = (si + 1) % segs
            i00 = row0 + si
            i10 = row0 + sn
            i01 = row1 + si
            i11 = row1 + sn
            tris_list.append((i00, i10, i11))
            tris_list.append((i00, i11, i01))

    if close_bottom:
        c_bot = np.mean(rings[0], axis=0)
        bot_idx = len(verts_list)
        verts_list.append(c_bot)
        uvs_list.append((0.5, 0.0))
        for si in range(segs):
            sn = (si + 1) % segs
            tris_list.append((bot_idx, sn, si))

    if close_top:
        c_top = np.mean(rings[-1], axis=0)
        top_idx = len(verts_list)
        verts_list.append(c_top)
        uvs_list.append((0.5, 1.0))
        top_row = (r_cnt - 1) * segs
        for si in range(segs):
            sn = (si + 1) % segs
            tris_list.append((top_idx, top_row + si, top_row + sn))

    verts = np.asarray(verts_list, dtype=np.float64)
    tris = np.asarray(tris_list, dtype=np.int32)
    uvs = np.asarray(uvs_list, dtype=np.float64)
    if close_bottom and close_top:
        tris = _ensure_ccw_closed(verts, tris)
    return MeshPart(
        name=name,
        material_role=material_role,
        vertices=verts,
        triangles=tris,
        uvs=uvs,
        smooth_angle_deg=smooth_angle_deg,
        bone_name=bone_name,
    )


def make_chamfered_box_part(
    name: str,
    material_role: str,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    bevel: float = 0.004,
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bone_name: str = "Root",
    is_collision_proxy: bool = False,
) -> MeshPart:
    """Create a chamfered box (or raw 12-tri box when bevel <= 0)."""
    sx, sy, sz = float(size[0]), float(size[1]), float(size[2])
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    b = min(float(bevel), hx * 0.35, hy * 0.35, hz * 0.35)
    if b <= 1e-6:
        verts = np.array([
            [-hx, -hy, -hz], [hx, -hy, -hz], [hx, hy, -hz], [-hx, hy, -hz],
            [-hx, -hy, hz], [hx, -hy, hz], [hx, hy, hz], [-hx, hy, hz],
        ], dtype=np.float64)
        tris = np.array([
            [0, 2, 1], [0, 3, 2],
            [4, 5, 6], [4, 6, 7],
            [0, 1, 5], [0, 5, 4],
            [2, 3, 7], [2, 7, 6],
            [0, 4, 7], [0, 7, 3],
            [1, 2, 6], [1, 6, 5],
        ], dtype=np.int32)
    else:
        # Build beveled rectangular prism via 4-ring loft along Y (bottom chamfer -> body -> top chamfer)
        def rect_oct(rx: float, rz: float, c_b: float) -> np.ndarray:
            cx = max(rx - c_b, rx * 0.45)
            cz = max(rz - c_b, rz * 0.45)
            return np.array([
                [cx, 0.0, -rz],
                [rx, 0.0, -cz],
                [rx, 0.0, cz],
                [cx, 0.0, rz],
                [-cx, 0.0, rz],
                [-rx, 0.0, cz],
                [-rx, 0.0, -cz],
                [-cx, 0.0, -rz],
            ], dtype=np.float64)

        rings = []
        for y_off, rx, rz in (
            (-hy, hx - b, hz - b),
            (-hy + b, hx, hz),
            (hy - b, hx, hz),
            (hy, hx - b, hz - b),
        ):
            r = rect_oct(rx, rz, b)
            r[:, 1] = y_off
            rings.append(r)
        part = make_loft_part(name, material_role, rings, True, True, 35.0, bone_name)
        verts, tris = part.vertices, part.triangles

    if rotation != (0.0, 0.0, 0.0):
        rm = _rot_matrix_euler(*rotation)
        verts = verts @ rm.T
    verts = verts + np.asarray(center, dtype=np.float64)[None, :]
    tris = _ensure_ccw_closed(verts, tris)
    uvs = _box_uvs(verts, tris)
    return MeshPart(
        name=name,
        material_role=material_role,
        vertices=verts,
        triangles=tris,
        uvs=uvs,
        smooth_angle_deg=35.0,
        bone_name=bone_name,
        is_collision_proxy=is_collision_proxy,
        is_visual=not is_collision_proxy,
    )


def make_tube_part(
    name: str,
    material_role: str,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    r0: tuple[float, float],
    r1: tuple[float, float],
    segs: int = 12,
    rotation_twist: float = 0.0,
    smooth_angle_deg: float = 45.0,
    bone_name: str = "Root",
    mid_bulge: float = 1.0,
) -> MeshPart:
    """Create a tapered elliptical/octagonal tube from p0 to p1 with optional palmswell bulge."""
    a = np.asarray(p0, dtype=np.float64)
    b = np.asarray(p1, dtype=np.float64)
    u, v, _ = _orthonormal_basis(b - a)
    t_vals = [0.0, 0.5, 1.0] if abs(mid_bulge - 1.0) > 1e-4 else [0.0, 1.0]
    rings: list[np.ndarray] = []
    for t in t_vals:
        center = a * (1.0 - t) + b * t
        bulge = mid_bulge if abs(t - 0.5) < 0.1 else 1.0
        rx = (r0[0] * (1.0 - t) + r1[0] * t) * bulge
        ry = (r0[1] * (1.0 - t) + r1[1] * t) * bulge
        pts = []
        for s in range(segs):
            ang = (s / segs) * TAU + rotation_twist
            pts.append(center + u * (math.cos(ang) * rx) + v * (math.sin(ang) * ry))
        rings.append(np.asarray(pts, dtype=np.float64))
    return make_loft_part(name, material_role, rings, True, True, smooth_angle_deg, bone_name)


def make_sweep_tube_part(
    name: str,
    material_role: str,
    points: list[tuple[float, float, float]],
    radii: list[tuple[float, float]],
    segs: int = 10,
    smooth_angle_deg: float = 52.0,
    bone_name: str = "Root",
    close_caps: bool = True,
) -> MeshPart:
    """Sweep an elliptical cross-section along a 3D polyline with parallel-transport frames."""
    pts = [np.asarray(p, dtype=np.float64) for p in points]
    n_pts = len(pts)
    tangents: list[np.ndarray] = []
    for i in range(n_pts):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == n_pts - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        ln = float(np.linalg.norm(t))
        tangents.append(t / ln if ln > 1e-9 else np.array([0.0, 1.0, 0.0]))

    u, v, t0 = _orthonormal_basis(tangents[0])
    rings: list[np.ndarray] = []
    prev_t = t0
    for i in range(n_pts):
        cur_t = tangents[i]
        if i > 0:
            axis = np.cross(prev_t, cur_t)
            ax_len = float(np.linalg.norm(axis))
            if ax_len > 1e-7:
                axis /= ax_len
                ang = math.atan2(ax_len, float(np.clip(np.dot(prev_t, cur_t), -1.0, 1.0)))
                # Rodrigues rotation on u, v
                ca, sa = math.cos(ang), math.sin(ang)
                u = u * ca + np.cross(axis, u) * sa + axis * float(np.dot(axis, u)) * (1.0 - ca)
                v = np.cross(cur_t, u)
                u /= max(float(np.linalg.norm(u)), 1e-9)
                v /= max(float(np.linalg.norm(v)), 1e-9)
            prev_t = cur_t

        rx, ry = radii[i]
        ring = []
        for s in range(segs):
            ang = (s / segs) * TAU
            ring.append(pts[i] + u * (math.cos(ang) * rx) + v * (math.sin(ang) * ry))
        rings.append(np.asarray(ring, dtype=np.float64))
    return make_loft_part(name, material_role, rings, close_caps, close_caps, smooth_angle_deg, bone_name)


def make_sphere_part(
    name: str,
    material_role: str,
    center: tuple[float, float, float],
    radii: tuple[float, float, float],
    segs: int = 12,
    rings_cnt: int = 8,
    bone_name: str = "Root",
) -> MeshPart:
    cx, cy, cz = center
    rx, ry, rz = radii
    rings: list[np.ndarray] = []
    for ri in range(1, rings_cnt):
        phi = -math.pi * 0.5 + math.pi * (ri / rings_cnt)
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for s in range(segs):
            th = (s / segs) * TAU
            ring.append([
                cx + math.cos(th) * cp * rx,
                cy + sp * ry,
                cz + math.sin(th) * cp * rz,
            ])
        rings.append(np.asarray(ring, dtype=np.float64))

    # Build manually with exact poles
    verts_list: list[np.ndarray] = [np.array([cx, cy - ry, cz], dtype=np.float64)]
    uvs_list: list[tuple[float, float]] = [(0.5, 0.0)]
    for ri, ring in enumerate(rings):
        v_c = (ri + 1) / rings_cnt
        for s in range(segs):
            verts_list.append(ring[s])
            uvs_list.append((s / segs, v_c))
    verts_list.append(np.array([cx, cy + ry, cz], dtype=np.float64))
    uvs_list.append((0.5, 1.0))

    tris: list[tuple[int, int, int]] = []
    # Bottom cap
    for s in range(segs):
        sn = (s + 1) % segs
        tris.append((0, 1 + sn, 1 + s))
    # Middle strips
    n_mid = len(rings)
    for ri in range(n_mid - 1):
        r0 = 1 + ri * segs
        r1 = 1 + (ri + 1) * segs
        for s in range(segs):
            sn = (s + 1) % segs
            tris.append((r0 + s, r0 + sn, r1 + sn))
            tris.append((r0 + s, r1 + sn, r1 + s))
    # Top cap
    top_idx = len(verts_list) - 1
    top_row = 1 + (n_mid - 1) * segs
    for s in range(segs):
        sn = (s + 1) % segs
        tris.append((top_idx, top_row + s, top_row + sn))

    verts = np.asarray(verts_list, dtype=np.float64)
    tris_arr = _ensure_ccw_closed(verts, np.asarray(tris, dtype=np.int32))
    uvs = np.asarray(uvs_list, dtype=np.float64)
    return MeshPart(name, material_role, verts, tris_arr, uvs, smooth_angle_deg=70.0, bone_name=bone_name)


def make_torus_part(
    name: str,
    material_role: str,
    center: tuple[float, float, float],
    major_r: float,
    minor_r: float,
    seg_u: int = 16,
    seg_v: int = 8,
    arc: float = TAU,
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bone_name: str = "Root",
) -> MeshPart:
    """Create a torus or open curved ring (capped when arc < TAU)."""
    is_closed = abs(arc - TAU) < 1e-4
    steps_u = seg_u if is_closed else seg_u + 1
    rings: list[np.ndarray] = []
    for iu in range(steps_u):
        u_ang = (iu / seg_u) * arc - arc * 0.5
        cu, su = math.cos(u_ang), math.sin(u_ang)
        ring = []
        for iv in range(seg_v):
            v_ang = (iv / seg_v) * TAU
            cv, sv = math.cos(v_ang), math.sin(v_ang)
            r = major_r + minor_r * cv
            ring.append([r * cu, minor_r * sv, r * su])
        rings.append(np.asarray(ring, dtype=np.float64))

    if is_closed:
        verts_list: list[np.ndarray] = []
        uvs_list: list[tuple[float, float]] = []
        tris_list: list[tuple[int, int, int]] = []
        for iu, ring in enumerate(rings):
            for iv in range(seg_v):
                verts_list.append(ring[iv])
                uvs_list.append((iu / seg_u, iv / seg_v))
        for iu in range(seg_u):
            nu = (iu + 1) % seg_u
            for iv in range(seg_v):
                nv = (iv + 1) % seg_v
                i00 = iu * seg_v + iv
                i10 = nu * seg_v + iv
                i01 = iu * seg_v + nv
                i11 = nu * seg_v + nv
                tris_list.append((i00, i10, i11))
                tris_list.append((i00, i11, i01))
        verts = np.asarray(verts_list, dtype=np.float64)
        tris = np.asarray(tris_list, dtype=np.int32)
        uvs = np.asarray(uvs_list, dtype=np.float64)
        part = MeshPart(name, material_role, verts, tris, uvs, smooth_angle_deg=65.0, bone_name=bone_name)
    else:
        part = make_loft_part(name, material_role, rings, True, True, 65.0, bone_name)

    if rotation != (0.0, 0.0, 0.0):
        rm = _rot_matrix_euler(*rotation)
        part.vertices = part.vertices @ rm.T
    part.vertices = part.vertices + np.asarray(center, dtype=np.float64)[None, :]
    part.triangles = _ensure_ccw_closed(part.vertices, part.triangles)
    return part


def make_lathe_part(
    name: str,
    material_role: str,
    profile_yr: list[tuple[float, float]],
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    segs: int = 16,
    smooth_angle_deg: float = 55.0,
    bone_name: str = "Root",
    sx: float = 1.0,
    sz: float = 1.0,
) -> MeshPart:
    """Revolve a [(y, radius), ...] profile around Y axis."""
    rings: list[np.ndarray] = []
    for y, r in profile_yr:
        rad = max(float(r), 1e-4)
        pts = []
        for s in range(segs):
            ang = (s / segs) * TAU
            pts.append([
                center[0] + math.cos(ang) * rad * sx,
                center[1] + y,
                center[2] + math.sin(ang) * rad * sz,
            ])
        rings.append(np.asarray(pts, dtype=np.float64))
    return make_loft_part(name, material_role, rings, True, True, smooth_angle_deg, bone_name)


def make_gear_part(
    name: str,
    material_role: str,
    center: tuple[float, float, float],
    outer_r: float,
    inner_r: float,
    thickness: float,
    teeth: int = 10,
    axis: str = "x",
    bone_name: str = "Root",
) -> MeshPart:
    """Build a toothed clockwork gear wheel."""
    steps = teeth * 4
    pts_2d: list[tuple[float, float]] = []
    root_r = outer_r * 0.80
    for i in range(steps):
        ang = (i / steps) * TAU
        phase = i % 4
        r = outer_r if phase in (1, 2) else root_r
        pts_2d.append((math.cos(ang) * r, math.sin(ang) * r))

    ht = thickness * 0.5
    # Build gear rim ring-to-hub using inner hole or solid extruded disc
    # Solid toothed wheel (inner hub boss + gear teeth rim) avoids non-manifold bridges
    verts_list: list[np.ndarray] = []
    uvs_list: list[tuple[float, float]] = []
    tris_list: list[tuple[int, int, int]] = []

    def to_3d(u: float, v: float, w: float) -> np.ndarray:
        if axis == "x":
            return np.array([center[0] + w, center[1] + v, center[2] + u], dtype=np.float64)
        if axis == "y":
            return np.array([center[0] + u, center[1] + w, center[2] + v], dtype=np.float64)
        return np.array([center[0] + u, center[1] + v, center[2] + w], dtype=np.float64)

    for w in (-ht, ht):
        for i, (px, py) in enumerate(pts_2d):
            verts_list.append(to_3d(px, py, w))
            uvs_list.append((i / steps, 0.0 if w < 0 else 1.0))

    c0 = len(verts_list)
    verts_list.append(to_3d(0.0, 0.0, -ht))
    uvs_list.append((0.5, 0.0))
    c1 = len(verts_list)
    verts_list.append(to_3d(0.0, 0.0, ht))
    uvs_list.append((0.5, 1.0))

    for i in range(steps):
        ni = (i + 1) % steps
        b0, b1 = i, ni
        t0, t1 = steps + i, steps + ni
        tris_list.append((b0, t1, b1))
        tris_list.append((b0, t0, t1))
        tris_list.append((c0, b0, b1))
        tris_list.append((c1, t1, t0))

    verts = np.asarray(verts_list, dtype=np.float64)
    tris = _ensure_ccw_closed(verts, np.asarray(tris_list, dtype=np.int32))
    uvs = np.asarray(uvs_list, dtype=np.float64)
    return MeshPart(name, material_role, verts, tris, uvs, smooth_angle_deg=25.0, bone_name=bone_name)


def make_crystal_spire_part(
    name: str,
    material_role: str,
    base_pos: tuple[float, float, float],
    tip_pos: tuple[float, float, float],
    radius: float,
    sides: int = 6,
    bone_name: str = "Root",
) -> MeshPart:
    """Create a faceted crystal prism tapering sharply to a pyramid point."""
    a = np.asarray(base_pos, dtype=np.float64)
    b = np.asarray(tip_pos, dtype=np.float64)
    u, v, t = _orthonormal_basis(b - a)
    shoulder = a + (b - a) * 0.72
    rings = []
    for center, r_scale in ((a, 0.85), (shoulder, 1.0), (b - (b - a) * 0.02, 0.04)):
        pts = []
        for s in range(sides):
            ang = (s / sides) * TAU
            pts.append(center + u * (math.cos(ang) * radius * r_scale) + v * (math.sin(ang) * radius * r_scale))
        rings.append(np.asarray(pts, dtype=np.float64))
    return make_loft_part(name, material_role, rings, True, True, 18.0, bone_name)


def make_blade_loft(
    name: str,
    material_role: str,
    stations: list[tuple[float, float, float, float, float]],
    section_type: str = "hex",
    bone_name: str = "Root",
) -> MeshPart:
    """Build a beveled multi-section blade along Z.

    Each station is (z, x_center, y_center, half_width_x, half_thick_y).
    section_type:
      - 'hex': flattened hexagonal blade with flat bevel edges & fuller ridge
      - 'diamond': sharp 4-edge diamond rapier/dagger blade
      - 'katana': single-edge shinogi-zukuri curved ridge profile
      - 'crescent': axe/halberd wedge from thick spine (+Y) to sharp bevel edge (-Y)
    """
    rings: list[np.ndarray] = []
    for z, xc, yc, hw, ht in stations:
        hw = max(hw, 0.0012)
        ht = max(ht, 0.0010)
        if section_type == "diamond":
            pts = [
                [xc + hw, yc, z],
                [xc, yc + ht, z],
                [xc - hw, yc, z],
                [xc, yc - ht, z],
            ]
        elif section_type == "katana":
            # Single-edge shinogi-zukuri: thicker spine at +X (or +Y), razor edge at -Y
            edge_flat = min(ht * 0.28, 0.0018)
            spine_w = max(ht * 0.85, 0.0025)
            pts = [
                [xc + spine_w, yc + hw, z],
                [xc + ht, yc + hw * 0.25, z],
                [xc + edge_flat, yc - hw, z],
                [xc - edge_flat, yc - hw, z],
                [xc - ht, yc + hw * 0.25, z],
                [xc - spine_w, yc + hw, z],
            ]
        elif section_type == "crescent":
            # Thick spine at inner (yc - hw), sharp beveled cutting edge at outer (yc + hw)
            edge_flat = min(ht * 0.28, 0.0020)
            pts = [
                [xc + edge_flat, yc + hw, z],
                [xc + ht * 0.85, yc, z],
                [xc + ht, yc - hw, z],
                [xc - ht, yc - hw, z],
                [xc - ht * 0.85, yc, z],
                [xc - edge_flat, yc + hw, z],
            ]
        elif section_type == "crescent_neg":
            # Mirrored double-bit back blade: thick spine at inner (yc + hw), sharp edge at outer (yc - hw)
            edge_flat = min(ht * 0.28, 0.0020)
            pts = [
                [xc + ht, yc + hw, z],
                [xc + ht * 0.85, yc, z],
                [xc + edge_flat, yc - hw, z],
                [xc - edge_flat, yc - hw, z],
                [xc - ht * 0.85, yc, z],
                [xc - ht, yc + hw, z],
            ]
        else:
            # Beveled hexagonal double-edge blade with crisp edge flats (1.5-4mm readability)
            edge_flat = min(ht * 0.34, 0.0022)
            flat_x = hw * 0.48
            pts = [
                [xc + hw, yc + edge_flat, z],
                [xc + flat_x, yc + ht, z],
                [xc - flat_x, yc + ht, z],
                [xc - hw, yc + edge_flat, z],
                [xc - hw, yc - edge_flat, z],
                [xc - flat_x, yc - ht, z],
                [xc + flat_x, yc - ht, z],
                [xc + hw, yc - edge_flat, z],
            ]
        rings.append(np.asarray(pts, dtype=np.float64))
    return make_loft_part(name, material_role, rings, True, True, 24.0, bone_name)


# ---------------------------------------------------------------------------
# 60 / 30 / 10 Material Palette Construction
# ---------------------------------------------------------------------------

def build_scene_materials(spec: dict[str, Any]) -> dict[str, MaterialSpec]:
    asset_id = str(spec["id"])
    cat = str(spec["category"])
    profile = str(spec.get("material_profile", "")).upper()
    pri_hex = str(spec.get("primary_hex", "#8E9AA5"))
    sec_hex = str(spec.get("secondary_hex", spec.get("accent_hex", "")))
    trim_hex = str(spec.get("trim_hex", spec.get("accent_hex", "#C89B3C")))
    em_hex = str(spec.get("emission_hex", ""))
    em_energy = float(spec.get("emission_energy", 0.0))
    metallic = float(spec.get("metallic", 0.35))
    roughness = float(spec.get("roughness", 0.45))

    # Smart 60/30/10 material zoning per asset category
    if cat in ("weapons", "ammo", "hooks"):
        if "TIMBER" in profile:
            sec_col = sec_hex or "#5C3D28"
            sec_m, sec_r = 0.08, 0.68
            trim_col = trim_hex or "#C89B3C"
            trim_m, trim_r = 0.82, 0.30
        elif "GUNMETAL" in profile:
            sec_col = "#5C3822"  # Oiled walnut stock/grip
            sec_m, sec_r = 0.05, 0.62
            trim_col = sec_hex if sec_hex not in ("", pri_hex) else "#C89B3C"
            trim_m, trim_r = 0.85, 0.28
        elif "ARCANE" in profile:
            sec_col = "#362645"
            sec_m, sec_r = 0.22, 0.52
            trim_col = sec_hex or "#47CCF5"
            trim_m, trim_r = 0.86, 0.24
        else:
            sec_col = "#4E3423"  # Leather grip wrap
            sec_m, sec_r = 0.08, 0.68
            trim_col = sec_hex if sec_hex not in ("", pri_hex) else "#C89B3C"
            trim_m, trim_r = 0.84, 0.28
        em_col_str = str(spec.get("emission_hex") or spec.get("accent_hex") or "#FFB84D")
        em_e = max(float(spec.get("emission_energy", 0.0)), 1.6)
    elif cat in ("armor", "attire"):
        sec_col = sec_hex or "#3A2C24"
        sec_m = metallic * 0.45
        sec_r = min(0.85, roughness + 0.15)
        trim_col = trim_hex or "#C89B3C"
        trim_m = max(0.65, metallic)
        trim_r = max(0.20, roughness - 0.12)
        em_col_str = trim_col
        em_e = 1.2 if cat == "armor" and str(spec.get("subcategory", "")) in ("Heavy Exotic", "Mythic Heavy", "Steampunk") else 0.0
    elif cat == "items":
        name_l = str(spec["name"]).lower()
        if bool(spec.get("is_refractive_glass", False)):
            pri_hex = "#C8A75A"
            metallic, roughness = 0.82, 0.28
            sec_col, sec_m, sec_r = "#5C3D28", 0.06, 0.68
            trim_col, trim_m, trim_r = "#D6AD42", 0.88, 0.24
        elif "obsidian" in name_l or "magma" in name_l or "beast core" in name_l:
            pri_hex = "#26222E"
            metallic, roughness = 0.28, 0.46
            sec_col, sec_m, sec_r = "#4D3326", 0.12, 0.68
            trim_col, trim_m, trim_r = "#C8A75A", 0.78, 0.30
        elif "scroll" in name_l or "tarot" in name_l:
            pri_hex = "#E2D5BA"
            metallic, roughness = 0.04, 0.82
            sec_col, sec_m, sec_r = "#8B2635", 0.05, 0.62
            trim_col, trim_m, trim_r = "#D6AD42", 0.86, 0.26
        elif "scale" in name_l:
            pri_hex = "#185978"
            metallic, roughness = 0.46, 0.24
            sec_col, sec_m, sec_r = "#243B5E", 0.32, 0.32
            trim_col, trim_m, trim_r = "#52F0D6", 0.50, 0.20
        elif "frost" in name_l:
            pri_hex = "#7EB5DB"
            metallic, roughness = 0.22, 0.16
            sec_col, sec_m, sec_r = "#485263", 0.08, 0.76
            trim_col, trim_m, trim_r = "#C7EAFF", 0.30, 0.14
        else:
            metallic, roughness = 0.78, 0.30
            sec_col, sec_m, sec_r = "#5A3D28", 0.08, 0.66
            trim_col, trim_m, trim_r = "#E0BD63", 0.88, 0.22
        em_col_str = em_hex or "#9E66FA"
        em_e = em_energy
    else:
        # Stations & Vehicles
        aid = asset_id
        if aid == "prop_01":  # Forge
            pri_hex, metallic, roughness = "#4A464C", 0.12, 0.82
            sec_col, sec_m, sec_r = "#5C3D28", 0.10, 0.70
            trim_col, trim_m, trim_r = "#3A3F47", 0.88, 0.34
        elif aid == "prop_02":  # Cauldron
            pri_hex, metallic, roughness = "#6B4E35", 0.76, 0.34
            sec_col, sec_m, sec_r = "#333840", 0.82, 0.42
            trim_col, trim_m, trim_r = "#C89B3C", 0.86, 0.26
        elif aid == "prop_03":  # Merchant Stall
            pri_hex, metallic, roughness = "#6E4A2E", 0.05, 0.72
            sec_col, sec_m, sec_r = "#8B2635", 0.04, 0.78
            trim_col, trim_m, trim_r = "#C89B3C", 0.84, 0.28
        elif aid == "prop_04":  # Amethyst Shrine
            pri_hex, metallic, roughness = "#2B263B", 0.22, 0.62
            sec_col, sec_m, sec_r = "#424652", 0.08, 0.80
            trim_col, trim_m, trim_r = "#C89B3C", 0.85, 0.26
        elif aid == "prop_05":  # Tinkertown Gear-Spire
            pri_hex, metallic, roughness = "#9E7538", 0.86, 0.30
            sec_col, sec_m, sec_r = "#3F454F", 0.88, 0.34
            trim_col, trim_m, trim_r = "#D6AD42", 0.90, 0.24
        elif aid == "prop_06":  # Steam-Car
            pri_hex, metallic, roughness = "#3E4550", 0.86, 0.32
            sec_col, sec_m, sec_r = "#5E3B23", 0.06, 0.60
            trim_col, trim_m, trim_r = "#C89B3C", 0.88, 0.25
        elif aid == "prop_07":  # Galleon
            pri_hex, metallic, roughness = "#634027", 0.05, 0.74
            sec_col, sec_m, sec_r = "#E6DEC8", 0.02, 0.84
            trim_col, trim_m, trim_r = "#C89B3C", 0.84, 0.28
        else:  # prop_08 Waygate
            pri_hex, metallic, roughness = "#323542", 0.14, 0.76
            sec_col, sec_m, sec_r = "#4B4E5C", 0.10, 0.80
            trim_col, trim_m, trim_r = "#D6AD42", 0.88, 0.24
        em_col_str = em_hex or "#47CCF5"
        em_e = em_energy

    mats: dict[str, MaterialSpec] = {
        "primary": MaterialSpec(
            name=f"{asset_id}_Primary",
            role="primary",
            base_color=hex_rgba(pri_hex, 1.0),
            metallic=metallic,
            roughness=roughness,
        ),
        "secondary": MaterialSpec(
            name=f"{asset_id}_Secondary",
            role="secondary",
            base_color=hex_rgba(sec_col, 1.0),
            metallic=sec_m,
            roughness=sec_r,
        ),
        "trim": MaterialSpec(
            name=f"{asset_id}_Trim",
            role="trim",
            base_color=hex_rgba(trim_col, 1.0),
            metallic=trim_m,
            roughness=trim_r,
        ),
        "glass": MaterialSpec(
            name=f"{asset_id}_Glass",
            role="glass",
            base_color=(0.878, 0.941, 1.0, 0.42),
            metallic=0.10,
            roughness=0.08,
            alpha_mode="BLEND",
            double_sided=True,
        ),
        "emissive": MaterialSpec(
            name=f"{asset_id}_Emissive",
            role="emissive",
            base_color=hex_rgba(em_col_str, 1.0),
            metallic=0.15,
            roughness=0.22,
            emissive_color=hex_rgb_raw(em_col_str) if em_e > 0.0 else (0.0, 0.0, 0.0),
            emissive_strength=em_e,
        ),
    }
    return mats


# ---------------------------------------------------------------------------
# Transform, Bounding Fit & LOD Safeguard
# ---------------------------------------------------------------------------

def fit_scene_to_dimensions(
    scene: SceneAsset,
    target_dims: tuple[float, float, float],
    grounded: bool = False,
) -> None:
    """Scale visual parts & sockets cleanly to match exact manifest dimensions_m."""
    visual_parts = [p for p in scene.parts if p.is_visual and len(p.vertices) > 0]
    if not visual_parts:
        return

    all_v = np.concatenate([p.vertices for p in visual_parts], axis=0)
    vmin = all_v.min(axis=0)
    vmax = all_v.max(axis=0)
    span = np.maximum(vmax - vmin, 1e-6)
    mid = (vmin + vmax) * 0.5

    tx, ty, tz = target_dims
    sx = tx / float(span[0])
    sy = ty / float(span[1])
    sz = tz / float(span[2])

    # Keep grip near (0,0,0) for held weapons/hooks, ground at Y=0 for props/armor/vehicles
    if grounded:
        pivot = np.array([float(mid[0]), float(vmin[1]), float(mid[2])], dtype=np.float64)
        offset = np.array([0.0, 0.0, 0.0], dtype=np.float64)
    else:
        pivot = np.array([float(mid[0]), 0.0, 0.0], dtype=np.float64)
        offset = np.array([0.0, 0.0, 0.0], dtype=np.float64)
        # Ensure Y & Z keep grip origin near 0 while hitting exact span
        # Wait: if Y is shifted, shifting mid_y maintains relative offset around grip!
        pivot[1] = float(mid[1])
        pivot[2] = float(mid[2])
        offset = np.array([0.0, float(mid[1]), float(mid[2])], dtype=np.float64)
        # Keep grip origin cleanly inside [min, max] if model already centered near 0
        if vmin[2] < -0.05 and vmax[2] > 0.02:
            pivot[2] = 0.0
            offset[2] = 0.0
        if vmin[1] < -0.02 and vmax[1] > 0.02:
            pivot[1] = 0.0
            offset[1] = 0.0

    scale_vec = np.array([sx, sy, sz], dtype=np.float64)
    for part in visual_parts:
        part.vertices = (part.vertices - pivot[None, :]) * scale_vec[None, :] + offset[None, :]

    for sock in scene.sockets:
        sp = np.asarray(sock.position, dtype=np.float64)
        sp_new = (sp - pivot) * scale_vec + offset
        sock.position = (float(sp_new[0]), float(sp_new[1]), float(sp_new[2]))

    if scene.bones:
        for bone in scene.bones:
            bp = np.asarray(bone.head, dtype=np.float64)
            bp_new = (bp - pivot) * scale_vec + offset
            bone.head = (float(bp_new[0]), float(bp_new[1]), float(bp_new[2]))

    # Recompute exact visual bounds for collision proxy
    all_v2 = np.concatenate([p.vertices for p in visual_parts], axis=0)
    vmin2 = all_v2.min(axis=0)
    vmax2 = all_v2.max(axis=0)
    center2 = (vmin2 + vmax2) * 0.5
    size2 = (vmax2 - vmin2) * 0.98

    suffix = str(scene.spec.get("collision_suffix", ""))
    if suffix == "-convcolonly":
        # Dedicated lightweight convex collision proxy keeps visual meshes visible in Godot!
        col_proxy = make_chamfered_box_part(
            name=f"Collider{suffix}",
            material_role="primary",
            center=(float(center2[0]), float(center2[1]), float(center2[2])),
            size=(float(size2[0]), float(size2[1]), float(size2[2])),
            bevel=0.0,
            is_collision_proxy=True,
        )
        scene.parts.append(col_proxy)
    elif suffix == "-col":
        # Primary largest visual mesh gets -col suffix (Godot keeps visual MeshInstance3D + adds collider)
        primary_part = max(
            (p for p in visual_parts if p.material_role == "primary"),
            key=lambda p: p.tri_count(),
            default=visual_parts[0],
        )
        if not primary_part.name.endswith(suffix):
            primary_part.name = f"{primary_part.name}{suffix}"


def enforce_lod_budget(scene: SceneAsset, budget: int) -> None:
    """Safeguard: ensure total triangles <= budget without breaking bounds."""
    if scene.total_tris() <= budget:
        return
    # Drop lowest-priority decorative detail parts if still slightly over, or sub-sample rings
    # Keep first/largest structural parts and collision proxy
    while scene.total_tris() > budget:
        candidates = [
            (i, p) for i, p in enumerate(scene.parts)
            if p.is_visual and not p.name.endswith("-col") and p.tri_count() > 24
        ]
        if not candidates:
            break
        # Decimate the highest-tri visual mesh via triangle striding / vertex clustering
        idx, part = max(candidates, key=lambda item: item[1].tri_count())
        verts = part.vertices
        tris = part.triangles
        # Keep bounding-box extreme vertices untouched, cluster interior vertices
        vmin = verts.min(axis=0)
        vmax = verts.max(axis=0)
        span = np.maximum(vmax - vmin, 1e-6)
        ratio = max(0.35, float(budget) / float(max(scene.total_tris(), 1)))
        grid_n = max(4, int(round(12 * math.sqrt(ratio))))
        q = np.floor((verts - vmin) / span * grid_n).astype(np.int32)
        # Preserve extreme boundary vertices
        is_ext = np.any((np.abs(verts - vmin) < 1e-5) | (np.abs(verts - vmax) < 1e-5), axis=1)
        rep_map: dict[tuple[int, int, int, int], int] = {}
        new_verts: list[np.ndarray] = []
        new_uvs: list[np.ndarray] = []
        v_remap = np.zeros(len(verts), dtype=np.int32)
        for vi in range(len(verts)):
            key = (int(q[vi, 0]), int(q[vi, 1]), int(q[vi, 2]), vi if is_ext[vi] else -1)
            if key not in rep_map:
                rep_map[key] = len(new_verts)
                new_verts.append(verts[vi])
                new_uvs.append(part.uvs[vi])
            v_remap[vi] = rep_map[key]
        remapped = v_remap[tris]
        valid = (remapped[:, 0] != remapped[:, 1]) & (remapped[:, 1] != remapped[:, 2]) & (remapped[:, 0] != remapped[:, 2])
        remapped = remapped[valid]
        if len(remapped) < 4 or len(remapped) >= len(tris):
            # Fallback: drop smallest secondary trim part if needed
            small = [i for i, p in enumerate(scene.parts) if p.is_visual and not p.name.endswith("-col") and p.material_role == "trim"]
            if small:
                scene.parts.pop(small[-1])
            else:
                break
        else:
            part.vertices = np.asarray(new_verts, dtype=np.float64)
            part.uvs = np.asarray(new_uvs, dtype=np.float64)
            part.triangles = remapped.astype(np.int32)


# ---------------------------------------------------------------------------
# Weapon & Hook Builders (54 Weapons + 2 Ammo + 5 Grappling Hooks)
# ---------------------------------------------------------------------------

def _add_weapon_sockets(scene: SceneAsset, length: float, muzzle_pos: tuple[float, float, float] | None = None) -> None:
    asset_id = str(scene.spec["id"])
    category = str(scene.spec["category"])
    z_tip = -length * 0.74
    z_back = length * 0.24
    # Measure actual tip/min_z from built geometry when available
    if scene.parts:
        all_v = np.concatenate([p.vertices for p in scene.parts if p.is_visual], axis=0)
        z_tip = float(all_v[:, 2].min())
        z_back = float(all_v[:, 2].max())

    # Always include Grip_Socket at primary hand hold origin
    scene.sockets.append(SocketNode("Grip_Socket", (0.0, 0.0, 0.0)))

    if category == "hooks":
        scene.sockets.append(SocketNode("Tether_Origin_Socket", (0.0, 0.0, z_back)))
        scene.sockets.append(SocketNode("Claw_Tip_Socket", (0.0, 0.0, z_tip)))
        return
    if asset_id == "ammo_01":
        scene.sockets.append(SocketNode("Quiver_Top", (0.0, 0.0, z_tip)))
        return
    if asset_id == "ammo_02":
        scene.sockets.append(SocketNode("Tip_Socket", (0.0, 0.0, z_tip)))
        return

    num = int(asset_id.split("_")[1])
    if 1 <= num <= 31:
        scene.sockets.append(SocketNode("Base_Edge_Socket", (0.0, 0.0, -length * 0.08)))
        scene.sockets.append(SocketNode("Tip_Socket", (0.0, 0.0, z_tip)))
    elif 32 <= num <= 41 or 47 <= num <= 54:
        mp = muzzle_pos if muzzle_pos is not None else (0.0, 0.0, z_tip)
        scene.sockets.append(SocketNode("Muzzle_Socket", mp))
        if num in (35, 36, 37, 38, 39, 40, 41, 48, 49, 50, 52, 53, 54):
            scene.sockets.append(SocketNode("Offhand_Grip_Socket", (0.0, -0.02, -length * 0.22)))
    elif 42 <= num <= 46:
        scene.sockets.append(SocketNode("Catalyst_Core_Socket", (0.0, 0.0, z_tip * 0.72)))


def _build_sword_like(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim
    # Grip centered near (0,0,0), pommel at +0.20*L, blade tip at -0.80*L
    z_pom = 0.20 * L
    z_grip_end = 0.14 * L
    z_guard = -0.06 * L
    z_tip = -0.80 * L

    is_curved = aid in ("wpn_02", "wpn_06", "wpn_07")
    is_rapier = aid == "wpn_04"
    is_cane = aid == "wpn_03"
    is_great = aid in ("wpn_05", "wpn_07")
    is_dagger = aid in ("wpn_08", "wpn_09", "wpn_10")

    if aid == "wpn_08":
        # Twin Kukri Daggers paired cleanly inside (0.16, 0.16, 0.48)
        for idx, (x_off, y_off, yaw) in enumerate(((-0.045, 0.022, 0.05), (0.045, -0.022, -0.05))):
            tag = "L" if idx == 0 else "R"
            scene.parts.append(make_tube_part(f"Grip_{tag}", "secondary", (x_off, y_off, z_grip_end), (x_off, y_off, z_guard), (0.011, 0.016), (0.013, 0.018), 8, mid_bulge=1.18))
            scene.parts.append(make_chamfered_box_part(f"Bolster_{tag}", "trim", (x_off, y_off, z_guard), (0.032, 0.038, 0.024), 0.004))
            scene.parts.append(make_tube_part(f"Pommel_{tag}", "trim", (x_off, y_off, z_pom), (x_off, y_off, z_grip_end), (0.018, 0.024), (0.013, 0.018), 8))
            # Forward-recurved kukri blade
            st = [
                (z_guard, x_off, y_off, 0.018, 0.0045),
                (-0.24 * L, x_off, y_off + 0.010, 0.021, 0.0045),
                (-0.52 * L, x_off, y_off - 0.018, 0.030, 0.0045),
                (-0.70 * L, x_off, y_off - 0.028, 0.024, 0.0038),
                (z_tip, x_off, y_off - 0.016, 0.003, 0.0020),
            ]
            scene.parts.append(make_blade_loft(f"Blade_{tag}", "primary", st, "katana"))
        return

    # Standard elliptical 1.45:1 grip aligned with blade width axis (Y for curved katana/saber, X for diamond/hex swords)
    g_minor, g_major = (0.012, 0.0175) if not is_great else (0.014, 0.0205)
    g_rx, g_ry = (g_minor, g_major) if is_curved else (g_major, g_minor)
    scene.parts.append(make_tube_part("Grip", "secondary", (0.0, 0.0, z_grip_end), (0.0, 0.0, z_guard), (g_rx, g_ry), (g_rx * 1.08, g_ry * 1.08), 10, mid_bulge=1.18))
    scene.parts.append(make_tube_part("Pommel", "trim", (0.0, 0.0, z_pom), (0.0, 0.0, z_grip_end), (g_rx * 1.4, g_ry * 1.4), (g_rx * 1.05, g_ry * 1.05), 10))
    if is_great:
        scene.parts.append(make_tube_part("Grip_Riser_Ring", "trim", (0.0, 0.0, 0.04 * L), (0.0, 0.0, 0.06 * L), (g_rx * 1.25, g_ry * 1.25), (g_rx * 1.25, g_ry * 1.25), 10))

    if is_curved:
        # Katana / Saber / Odachi: habaki collar + sculpted guard/knuckle-bow + curved blade
        scene.parts.append(make_chamfered_box_part("Habaki_Collar", "trim", (0.0, 0.0, z_guard - 0.015), (0.018, 0.036, 0.028), 0.003))
        if aid == "wpn_02":
            # Cavalry Saber D-shaped brass knuckle bow
            scene.parts.append(make_chamfered_box_part("Guard", "trim", (0.0, 0.0, z_guard), (w * 0.85, 0.068, 0.022), 0.004))
            bow_pts = [(0.0, 0.034, z_guard), (0.0, 0.072, z_guard + 0.04 * L), (0.0, 0.068, z_grip_end - 0.02 * L), (0.0, 0.015, z_grip_end)]
            scene.parts.append(make_sweep_tube_part("Knuckle_Bow", "trim", bow_pts, [(0.008, 0.010)] * 4, 8))
            scene.parts.append(make_chamfered_box_part("Side_Ring", "trim", (0.0, -0.045, z_guard), (w, 0.045, 0.018), 0.003))
        else:
            # Katana / Odachi Tsuba disc + decorative horn/ring
            scene.parts.append(make_tube_part("Tsuba_Guard", "trim", (0.0, 0.0, z_guard + 0.008), (0.0, 0.0, z_guard - 0.008), (w * 0.48, h * 0.48), (w * 0.48, h * 0.48), 14))
            if aid == "wpn_07":
                for s in (-1.0, 1.0):
                    scene.parts.append(make_crystal_spire_part(f"Oni_Horn_{s}", "emissive", (s * 0.04, 0.02, z_guard), (s * w * 0.50, h * 0.50, z_guard - 0.06), 0.014, 6))
        # Curved single-edged shinogi-zukuri blade
        st = []
        steps = 8
        for i in range(steps + 1):
            t = i / steps
            z = z_guard * (1.0 - t) + z_tip * t
            sori = math.sin(t * math.pi * 0.85) * 0.028
            bw = (0.022 if not is_great else 0.030) * (1.0 - 0.65 * (t ** 2.2))
            bt = 0.0055 if not is_great else 0.007
            if i == steps:
                bw, bt = 0.003, 0.0022
            st.append((z, 0.0, sori, bw, bt))
        scene.parts.append(make_blade_loft("Blade", "primary", st, "katana"))
        return

    if is_rapier:
        # Swept pierced cup-hilt + S-quillons + slim diamond thrusting blade
        scene.parts.append(make_chamfered_box_part("Ricasso_Collar", "trim", (0.0, 0.0, z_guard - 0.02), (0.022, 0.022, 0.035), 0.003))
        scene.parts.append(make_torus_part("Cup_Guard", "trim", (0.0, 0.0, z_guard + 0.02), w * 0.44, 0.009, 14, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        scene.parts.append(make_chamfered_box_part("Cross_Quillons", "trim", (0.0, 0.0, z_guard), (w, h * 0.24, 0.018), 0.003))
        knuckle = [(0.0, 0.018, z_guard), (0.0, h * 0.50, 0.03 * L), (0.0, 0.018, z_grip_end)]
        scene.parts.append(make_sweep_tube_part("Swept_Bow", "trim", knuckle, [(0.007, 0.009)] * 3, 8))
        st = [
            (z_guard, 0.0, 0.0, 0.014, 0.007),
            (-0.40 * L, 0.0, 0.0, 0.011, 0.006),
            (-0.72 * L, 0.0, 0.0, 0.007, 0.004),
            (z_tip, 0.0, 0.0, 0.002, 0.002),
        ]
        scene.parts.append(make_blade_loft("Blade", "primary", st, "diamond"))
        return

    if is_cane:
        # Spirit Cane-Sword: curved crook handle + violet arcane collar + sleek diamond blade
        crook = [(0.0, 0.0, z_grip_end - 0.02), (0.0, h * 0.45, z_pom * 0.85), (0.0, h * 0.50, z_pom), (0.0, -h * 0.45, z_pom * 0.90)]
        scene.parts.append(make_sweep_tube_part("Cane_Crook", "trim", crook, [(0.013, 0.015)] * 4, 8))
        scene.parts.append(make_tube_part("Arcane_Collar", "emissive", (0.0, 0.0, z_guard + 0.02), (0.0, 0.0, z_guard - 0.025), (0.020, 0.020), (0.022, 0.022), 10))
        scene.parts.append(make_torus_part("Guard_Ring", "trim", (0.0, 0.0, z_guard), w * 0.45, 0.008, 12, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        st = [(z_guard, 0.0, 0.0, 0.016, 0.006), (-0.45 * L, 0.0, 0.0, 0.013, 0.005), (z_tip, 0.0, 0.0, 0.0025, 0.002)]
        scene.parts.append(make_blade_loft("Blade", "primary", st, "diamond"))
        return

    if is_dagger:
        # wpn_09 Sun-Gold Ritual Dagger or wpn_10 Obsidian Fang Kris
        scene.parts.append(make_chamfered_box_part("Ricasso_Collar", "trim", (0.0, 0.0, z_guard - 0.014), (0.028, 0.018, 0.025), 0.003))
        scene.parts.append(make_torus_part("Ritual_Guard_Ring", "trim", (0.0, 0.0, z_guard), w * 0.44, 0.010, 14, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        scene.parts.append(make_sphere_part("Guard_Gem", "emissive", (0.0, 0.0, z_guard), (0.014, 0.014, 0.014), 8, 6))
        if aid == "wpn_10":
            # 5-wave sinuous Kris flame blade
            st = []
            for i in range(11):
                t = i / 10.0
                z = z_guard * (1.0 - t) + z_tip * t
                wave_x = math.sin(t * math.pi * 4.5) * 0.015 * (1.0 - 0.5 * t)
                bw = 0.022 * (1.0 - 0.78 * (t ** 2.0))
                st.append((z, wave_x, 0.0, max(bw, 0.003), 0.0045))
            scene.parts.append(make_blade_loft("Blade", "primary", st, "diamond"))
        else:
            st = [(z_guard, 0.0, 0.0, 0.026, 0.0055), (-0.45 * L, 0.0, 0.0, 0.020, 0.005), (z_tip, 0.0, 0.0, 0.003, 0.002)]
            scene.parts.append(make_blade_loft("Blade", "primary", st, "hex"))
        return

    # Standard Broadsword (wpn_01) & Zweihander Greatsword (wpn_05)
    bw_base = 0.026 if not is_great else 0.038
    bt_base = 0.0065 if not is_great else 0.0085
    scene.parts.append(make_chamfered_box_part("Ricasso_Collar", "trim", (0.0, 0.0, z_guard - 0.025), (bw_base * 1.8, bt_base * 2.6, 0.045), 0.003))
    scene.parts.append(make_chamfered_box_part("Crossguard", "trim", (0.0, 0.0, z_guard), (w, 0.024, 0.024), 0.004))
    # Side parrying ring stands in YZ plane matching envelope without fattening blade!
    scene.parts.append(make_torus_part("Hilt_Side_Ring", "trim", (0.0, 0.0, z_guard), h * 0.46, 0.008, 12, 6, TAU, (0.0, 0.0, math.pi * 0.5)))
    if is_great:
        for s in (-1.0, 1.0):
            scene.parts.append(make_chamfered_box_part(f"Parrierhaken_{s}", "trim", (s * 0.048, 0.0, z_guard - 0.14 * L), (0.036, 0.016, 0.016), 0.003))
    st = [
        (z_guard, 0.0, 0.0, bw_base, bt_base),
        (-0.35 * L, 0.0, 0.0, bw_base * 0.92, bt_base * 0.92),
        (-0.68 * L, 0.0, 0.0, bw_base * 0.72, bt_base * 0.78),
        (z_tip, 0.0, 0.0, 0.003, 0.0022),
    ]
    scene.parts.append(make_blade_loft("Blade", "primary", st, "hex"))
    # Fuller rib along blade center
    scene.parts.append(make_chamfered_box_part("Fuller_Rib", "secondary", (0.0, 0.0, -0.35 * L), (bw_base * 0.28, bt_base * 2.25, 0.52 * L), 0.002))


def _build_axe_or_hammer(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim
    z_butt = 0.24 * L
    z_head = -0.68 * L
    z_tip = -0.76 * L
    is_hammer = aid in ("wpn_14", "wpn_15", "wpn_16")
    is_gear_axe = aid == "wpn_13"

    # Octagonal 1.45:1 haft with palmswell & stop rings + riveted socket collar
    scene.parts.append(make_tube_part("Haft", "secondary", (0.0, 0.0, z_butt), (0.0, 0.0, z_tip + 0.02), (0.014, 0.020), (0.016, 0.022), 8, mid_bulge=1.12))
    scene.parts.append(make_tube_part("Butt_Ferrule", "trim", (0.0, 0.0, z_butt + 0.015), (0.0, 0.0, z_butt - 0.035), (0.018, 0.024), (0.016, 0.021), 8))
    scene.parts.append(make_chamfered_box_part("Eye_Socket_Collar", "trim", (0.0, 0.0, z_head), (0.044, 0.056, 0.14), 0.004))

    if is_gear_axe:
        # Tinkertown Gear-Cleaver: toothed clockwork gear blade + crescent shroud + amber core
        scene.parts.append(make_gear_part("Gear_Blade", "primary", (0.0, h * 0.20, z_head), h * 0.34, 0.02, 0.016, teeth=12, axis="x"))
        scene.parts.append(make_chamfered_box_part("Cleaver_Shroud", "trim", (0.0, -h * 0.18, z_head), (0.036, h * 0.30, 0.18), 0.004))
        scene.parts.append(make_sphere_part("Boiler_Valve", "emissive", (0.0, 0.0, z_head + 0.11), (0.026, 0.026, 0.026), 10, 6))
        scene.parts.append(make_chamfered_box_part("Cross_Guard_Bolts", "trim", (0.0, 0.0, z_head), (w, 0.026, 0.026), 0.003))
        return

    if is_hammer:
        # Chamfered anvil hammer block (4-8mm cheek bevels) + armor-piercing back-spike + top spike
        scene.parts.append(make_chamfered_box_part("Hammer_Head", "primary", (0.0, h * 0.16, z_head), (0.075, h * 0.52, 0.11), 0.008))
        scene.parts.append(make_chamfered_box_part("Strike_Face", "trim", (0.0, h * 0.44, z_head), (0.082, 0.024, 0.118), 0.005))
        scene.parts.append(make_crystal_spire_part("Back_Spike", "primary", (0.0, -0.02, z_head), (0.0, -h * 0.50, z_head + 0.04), 0.022, 6))
        scene.parts.append(make_crystal_spire_part("Top_Spike", "primary", (0.0, 0.0, z_head - 0.04), (0.0, 0.0, z_tip), 0.018, 4))
        scene.parts.append(make_chamfered_box_part("Cheek_Bolts", "trim", (0.0, 0.0, z_head), (w, 0.024, 0.024), 0.003))
        if aid in ("wpn_14", "wpn_16"):
            scene.parts.append(make_sphere_part("Elemental_Core", "emissive", (0.0, h * 0.16, z_head), (0.042, 0.030, 0.030), 10, 6))
        return

    # Battleaxe / Greataxe: chamfered crescent bearded blade sized inside [-h*0.48, +h*0.48]
    if aid == "wpn_12":
        crescent = [
            (z_head - 0.07, 0.0, 0.015, 0.022, 0.007),
            (z_head - 0.02, 0.0, h * 0.20, 0.034, 0.006),
            (z_head + 0.04, 0.0, h * 0.28, 0.034, 0.004),
        ]
        crescent2 = [
            (z_head - 0.07, 0.0, -0.015, 0.022, 0.007),
            (z_head - 0.02, 0.0, -h * 0.20, 0.034, 0.006),
            (z_head + 0.04, 0.0, -h * 0.28, 0.034, 0.004),
        ]
        scene.parts.append(make_blade_loft("Axe_Blade", "primary", crescent, "crescent"))
        scene.parts.append(make_blade_loft("Axe_Blade_Back", "primary", crescent2, "crescent_neg"))
    else:
        crescent = [
            (z_head - 0.06, 0.0, 0.01, 0.022, 0.007),
            (z_head - 0.02, 0.0, h * 0.22, 0.034, 0.006),
            (z_head + 0.03, 0.0, h * 0.44, 0.036, 0.004),
        ]
        scene.parts.append(make_blade_loft("Axe_Blade", "primary", crescent, "crescent"))
        scene.parts.append(make_crystal_spire_part("Rear_Poll_Spike", "trim", (0.0, -0.02, z_head), (0.0, -h * 0.46, z_head), 0.018, 6))
    scene.parts.append(make_crystal_spire_part("Top_Point", "primary", (0.0, 0.0, z_head - 0.04), (0.0, 0.0, z_tip), 0.016, 4))
    scene.parts.append(make_chamfered_box_part("Socket_Lugs", "trim", (0.0, 0.0, z_head), (w, 0.024, 0.024), 0.003))


def _build_polearm(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim
    z_butt = 0.28 * L
    z_neck = -0.54 * L
    z_tip = -0.72 * L

    # Octagonal polearm shaft + butt ferrule + ringed socket collar
    scene.parts.append(make_tube_part("Shaft", "secondary", (0.0, 0.0, z_butt), (0.0, 0.0, z_neck), (0.015, 0.019), (0.014, 0.018), 8))
    scene.parts.append(make_tube_part("Butt_Cap", "trim", (0.0, 0.0, z_butt + 0.02), (0.0, 0.0, z_butt - 0.06), (0.012, 0.014), (0.019, 0.022), 8))
    scene.parts.append(make_tube_part("Ferrule_Collar", "trim", (0.0, 0.0, z_neck + 0.04), (0.0, 0.0, z_neck - 0.04), (0.020, 0.024), (0.022, 0.026), 10))

    if aid == "wpn_21":
        # Hardwood Quarterstaff: central leather grip wrap + twin brass stop-rings + shod caps
        scene.parts.append(make_tube_part("Leather_Wrap", "secondary", (0.0, 0.0, 0.14 * L), (0.0, 0.0, -0.14 * L), (0.019, 0.023), (0.019, 0.023), 10))
        for z_ring in (0.15 * L, -0.15 * L, z_neck, z_tip + 0.06):
            scene.parts.append(make_torus_part(f"Stop_Ring_{z_ring:.2f}", "trim", (0.0, 0.0, z_ring), w * 0.44, 0.008, 12, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        scene.parts.append(make_tube_part("Staff_Tip", "trim", (0.0, 0.0, z_neck), (0.0, 0.0, z_tip), (0.018, 0.022), (0.014, 0.018), 8))
        return

    if aid == "wpn_23":
        # Abyssal Trident: sculpted shell-cradle crossguard + 3 barbed prongs + glowing cyan pearl
        scene.parts.append(make_chamfered_box_part("Trident_Bridge", "trim", (0.0, 0.0, z_neck - 0.02), (w * 0.92, h * 0.85, 0.032), 0.004))
        scene.parts.append(make_sphere_part("Abyssal_Pearl", "emissive", (0.0, 0.0, z_neck - 0.03), (0.026, 0.026, 0.026), 10, 6))
        scene.parts.append(make_blade_loft("Center_Prong", "primary", [(z_neck - 0.03, 0, 0, 0.016, 0.005), (z_tip, 0, 0, 0.0025, 0.002)], "diamond"))
        for s in (-1.0, 1.0):
            pts = [(s * 0.02, 0.0, z_neck - 0.02), (s * w * 0.45, 0.0, z_neck - 0.06), (s * w * 0.42, 0.0, z_tip + 0.05)]
            scene.parts.append(make_sweep_tube_part(f"Side_Prong_{s}", "primary", pts, [(0.010, 0.010), (0.009, 0.009), (0.003, 0.003)], 8))
        return

    # Grip wraps & langet bands along polearm shaft
    scene.parts.append(make_tube_part("Leather_Grip_Wrap", "secondary", (0.0, 0.0, 0.08 * L), (0.0, 0.0, -0.10 * L), (0.018, 0.022), (0.018, 0.022), 10))
    for z_lang in (z_neck + 0.12, z_neck + 0.24):
        scene.parts.append(make_torus_part(f"Langet_Band_{z_lang:.2f}", "trim", (0.0, 0.0, z_lang), 0.022, 0.005, 10, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))

    if aid == "wpn_17":
        # Iron Halberd: crescent axe + rear fluke + top spear spike
        scene.parts.append(make_blade_loft("Halberd_Blade", "primary", [(z_neck - 0.05, 0, 0.01, 0.020, 0.005), (z_neck - 0.02, 0, h * 0.42, 0.026, 0.0035)], "crescent"))
        scene.parts.append(make_crystal_spire_part("Halberd_Fluke", "trim", (0.0, -0.01, z_neck - 0.03), (0.0, -h * 0.46, z_neck - 0.01), 0.014, 4))
        scene.parts.append(make_chamfered_box_part("Halberd_Cross_Pin", "trim", (0.0, 0.0, z_neck), (w, 0.020, 0.024), 0.003))
    elif aid == "wpn_18":
        # Partisan Pike: sculpted cross-flukes + collar ring
        scene.parts.append(make_chamfered_box_part("Partisan_Cross_Lugs", "trim", (0.0, 0.0, z_neck - 0.02), (w, 0.024, 0.036), 0.003))
        scene.parts.append(make_torus_part("Partisan_Ring", "trim", (0.0, 0.0, z_neck), h * 0.46, 0.007, 12, 6, TAU, (0.0, 0.0, math.pi * 0.5)))
    elif aid == "wpn_19":
        # Winged War-Spear: twin side wings + perpendicular guard ring
        scene.parts.append(make_chamfered_box_part("Spear_Wings", "trim", (0.0, 0.0, z_neck - 0.02), (w, 0.022, 0.032), 0.003))
        scene.parts.append(make_torus_part("Spear_Collar_Ring", "trim", (0.0, 0.0, z_neck), h * 0.46, 0.007, 12, 6, TAU, (0.0, 0.0, math.pi * 0.5)))
    elif aid == "wpn_20":
        # Bone-Bound Hunting Spear: lashed cross-bones + vertical bone charm
        scene.parts.append(make_chamfered_box_part("Bone_Lashing", "trim", (0.0, 0.0, z_neck - 0.01), (w, h * 0.96, 0.028), 0.003))
    elif aid == "wpn_22":
        # Naginata Glaive: curved single-edge blade + crimson ring
        scene.parts.append(make_torus_part("Tassel_Ring", "trim", (0.0, 0.0, z_neck), w * 0.45, 0.008, 12, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        st = [(z_neck - 0.02, 0, 0, 0.022, 0.0045), (-0.64 * L, 0, 0.024, 0.024, 0.0045), (z_tip, 0, 0.018, 0.003, 0.002)]
        scene.parts.append(make_blade_loft("Naginata_Blade", "primary", st, "katana"))
        return

    # Leaf / partisan diamond spearhead
    st = [
        (z_neck - 0.02, 0.0, 0.0, w * 0.36, 0.006),
        (z_neck - 0.08, 0.0, 0.0, w * 0.46, 0.0065),
        (z_tip, 0.0, 0.0, 0.0025, 0.002),
    ]
    scene.parts.append(make_blade_loft("Spearhead", "primary", st, "diamond"))


def _build_gauntlet_or_claw(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim
    is_claw = aid in ("wpn_27", "wpn_28", "wpn_29")
    is_tonfa = aid == "wpn_28"
    is_duster = aid == "wpn_24"

    if is_duster:
        # Brass/Iron Knuckle Duster: 4 finger rings + oval palmswell bar + beveled studs
        scene.parts.append(make_tube_part("Palm_Grip", "secondary", (-w * 0.44, -0.02, 0.05), (w * 0.44, -0.02, 0.05), (0.015, 0.022), (0.015, 0.022), 8))
        for i in range(4):
            kx = (-0.32 + i * 0.215) * w
            scene.parts.append(make_torus_part(f"Finger_Ring_{i}", "primary", (kx, 0.01, -0.02), 0.020, 0.007, 10, 6))
            scene.parts.append(make_crystal_spire_part(f"Knuckle_Stud_{i}", "trim", (kx, 0.01, -0.045), (kx, 0.01, -0.085), 0.010, 4))
        scene.parts.append(make_chamfered_box_part("Wrist_Flange", "trim", (0.0, 0.0, 0.08), (w * 0.90, h * 0.92, 0.024), 0.004))
        return

    if is_tonfa:
        # Mantis Scythe-Tonfas: forearm chitin guard + cuff straps + elbow spur + perpendicular handle + serrated scythe blade
        scene.parts.append(make_tube_part("Forearm_Chitin", "primary", (0.0, 0.0, 0.26 * L), (0.0, 0.0, -0.10 * L), (w * 0.44, h * 0.40), (w * 0.36, h * 0.34), 10))
        scene.parts.append(make_tube_part("Cuff_Strap", "secondary", (0.0, 0.0, 0.22 * L), (0.0, 0.0, 0.16 * L), (w * 0.47, h * 0.43), (w * 0.45, h * 0.41), 10))
        scene.parts.append(make_crystal_spire_part("Elbow_Spur", "trim", (0.0, 0.02, 0.22 * L), (0.0, 0.05, 0.34 * L), 0.018, 6))
        scene.parts.append(make_tube_part("Tonfa_Handle", "secondary", (0.0, 0.0, -0.02), (0.0, -h * 0.44, -0.02), (0.014, 0.019), (0.014, 0.019), 8))
        scene.parts.append(make_chamfered_box_part("Knuckle_Shield", "trim", (0.0, 0.0, -0.10 * L), (w * 0.90, h * 0.58, 0.04), 0.004))
        st = [
            (-0.08 * L, 0.0, 0.02, 0.026, 0.006),
            (-0.42 * L, 0.0, 0.038, 0.032, 0.006),
            (-0.66 * L, 0.0, 0.010, 0.004, 0.0025),
        ]
        scene.parts.append(make_blade_loft("Mantis_Blade", "trim", st, "katana"))
        for ti in range(4):
            tz = (-0.22 - ti * 0.10) * L
            scene.parts.append(make_crystal_spire_part(f"Serration_{ti}", "primary", (0.0, 0.03, tz), (0.0, 0.072, tz + 0.02), 0.008, 4))
        return

    # Articulated forearm bracer + cuff lip + wrist strap + knuckle lames + optional talons/crystal
    z_cuff = 0.45 * L
    z_knuckle = -0.18 * L
    scene.parts.append(make_tube_part("Forearm_Bracer", "primary", (0.0, 0.0, z_cuff), (0.0, 0.0, z_knuckle), (w * 0.46, h * 0.44), (w * 0.38, h * 0.36), 10))
    scene.parts.append(make_tube_part("Cuff_Lip", "trim", (0.0, 0.0, z_cuff + 0.015), (0.0, 0.0, z_cuff - 0.025), (w * 0.50, h * 0.48), (w * 0.47, h * 0.45), 10))
    scene.parts.append(make_chamfered_box_part("Wrist_Strap", "secondary", (0.0, 0.0, 0.12 * L), (w * 0.85, h * 0.82, 0.035), 0.004))
    scene.parts.append(make_chamfered_box_part("Knuckle_Guard", "trim", (0.0, 0.02, z_knuckle), (w * 0.92, h * 0.65, 0.055), 0.005))

    if aid == "wpn_26":
        # Steam-Piston Brawlers: twin piston rods + glowing cyan boiler gauge
        for s in (-1.0, 1.0):
            scene.parts.append(make_tube_part(f"Piston_{s}", "trim", (s * 0.045, 0.055, z_cuff * 0.7), (s * 0.045, 0.045, z_knuckle), (0.013, 0.013), (0.011, 0.011), 8))
        scene.parts.append(make_sphere_part("Boiler_Gauge", "emissive", (0.0, 0.068, 0.08 * L), (0.024, 0.018, 0.024), 10, 6))
        scene.parts.append(make_chamfered_box_part("Impact_Ram", "primary", (0.0, 0.0, z_knuckle - 0.16 * L), (w * 0.85, h * 0.72, 0.14 * L), 0.006))
    elif aid == "wpn_30":
        # Oni Demon Bracers: horned Oni mask plate + spiked brass knuckles
        for s in (-1.0, 1.0):
            scene.parts.append(make_crystal_spire_part(f"Oni_Horn_{s}", "emissive", (s * 0.03, 0.05, 0.02), (s * 0.06, 0.09, -0.08), 0.013, 6))
        scene.parts.append(make_chamfered_box_part("Oni_Knuckle_Ram", "trim", (0.0, 0.0, z_knuckle - 0.12 * L), (w * 0.88, h * 0.70, 0.12 * L), 0.005))
    elif aid == "wpn_31":
        # Sovereign Aura Gauntlets: floating violet focus crystal + gold knuckle halo
        scene.parts.append(make_torus_part("Aura_Halo", "trim", (0.0, 0.03, -0.25 * L), w * 0.42, 0.008, 12, 6))
        scene.parts.append(make_crystal_spire_part("Aura_Crystal", "emissive", (0.0, 0.02, -0.20 * L), (0.0, 0.04, -0.52 * L), 0.026, 6))
    elif is_claw:
        # 3 long swept fighting talons projecting toward -Z
        for i in (-1, 0, 1):
            cx = i * 0.042
            pts = [
                (cx, 0.02, z_knuckle),
                (cx, 0.028, z_knuckle - 0.18 * L),
                (cx * 0.85, -0.015, z_knuckle - 0.36 * L),
            ]
            scene.parts.append(make_sweep_tube_part(f"Talon_{i}", "trim" if aid == "wpn_29" else "primary", pts, [(0.012, 0.014), (0.009, 0.012), (0.002, 0.003)], 8))
    else:
        # Cestus knuckle lames
        scene.parts.append(make_chamfered_box_part("Knuckle_Lames", "primary", (0.0, 0.0, z_knuckle - 0.10 * L), (w * 0.88, h * 0.68, 0.10 * L), 0.006))


def _build_firearm(scene: SceneAsset, dim: tuple[float, float, float]) -> tuple[float, float, float]:
    aid = scene.asset_id
    w, h, L = dim
    is_pistol = aid in ("wpn_32", "wpn_33")
    is_gatling = aid == "wpn_40"
    is_cannon = aid == "wpn_41"
    is_smg = aid == "wpn_39"
    is_shotgun = aid in ("wpn_34", "wpn_35")

    if is_pistol:
        # Pistols: 108° raked walnut grip centered at (0,0,0), barrel/frame forward to -0.75*L
        z_muz = -0.75 * L
        z_rear = 0.25 * L
        y_barrel = 0.032
        # Raked 108-deg ergonomic oval grip
        scene.parts.append(make_tube_part("Grip", "secondary", (0.012, -0.105, 0.055), (0.0, 0.005, 0.010), (0.016, 0.024), (0.017, 0.025), 8))
        scene.parts.append(make_chamfered_box_part("Butt_Cap", "trim", (0.0, -0.112, 0.058), (0.036, 0.016, 0.046), 0.003))
        scene.parts.append(make_chamfered_box_part("Frame_Receiver", "primary", (0.0, y_barrel - 0.01, -0.10 * L), (0.038, 0.048, 0.42 * L), 0.004))
        scene.parts.append(make_torus_part("Trigger_Guard", "trim", (0.0, -0.018, -0.14 * L), 0.022, 0.005, 10, 6, TAU, (0.0, math.pi * 0.5, 0.0)))
        if aid == "wpn_32":
            # Service Revolver: 6-chamber cylinder + octagonal barrel + side spirit-pressure manifold
            scene.parts.append(make_tube_part("Cylinder", "trim", (0.0, y_barrel, 0.02 * L), (0.0, y_barrel, -0.22 * L), (0.028, 0.028), (0.028, 0.028), 12))
            scene.parts.append(make_tube_part("Barrel", "primary", (0.0, y_barrel + 0.006, -0.22 * L), (0.0, y_barrel + 0.006, z_muz), (0.016, 0.019), (0.014, 0.016), 8))
            scene.parts.append(make_chamfered_box_part("Muzzle_Collar", "trim", (0.0, y_barrel + 0.006, z_muz + 0.014), (0.034, 0.040, 0.024), 0.003))
            scene.parts.append(make_chamfered_box_part("Top_Sight", "trim", (0.0, y_barrel + 0.042, z_muz + 0.03), (0.010, 0.020, 0.026), 0.002))
            # Side-mounted spirit pressure coil/crane spans width X cleanly without fattening barrel
            scene.parts.append(make_chamfered_box_part("Side_Pressure_Crane", "trim", (0.0, y_barrel - 0.005, -0.12 * L), (w, 0.028, 0.045), 0.004))
            scene.parts.append(make_sphere_part("Spirit_Gauge", "emissive", (w * 0.42, y_barrel - 0.005, -0.12 * L), (0.016, 0.016, 0.016), 8, 6))
        else:
            # Duelist Flintlock Pistol: tapered flared barrel + brass lockplate/cock + cyan sight + ornate side guard
            scene.parts.append(make_tube_part("Barrel", "primary", (0.0, y_barrel + 0.008, -0.05 * L), (0.0, y_barrel + 0.008, z_muz), (0.018, 0.018), (0.024, 0.024), 8))
            scene.parts.append(make_chamfered_box_part("Lockplate_Cock", "trim", (0.032, y_barrel, -0.04 * L), (0.024, 0.046, 0.075), 0.004))
            scene.parts.append(make_chamfered_box_part("Flintlock_Pan_Wings", "trim", (0.0, y_barrel, -0.06 * L), (w, 0.022, 0.035), 0.003))
            scene.parts.append(make_chamfered_box_part("Arcane_Sightline", "emissive", (0.0, y_barrel + 0.032, -0.35 * L), (0.010, 0.012, 0.45 * L), 0.002))
        # Rear hammer spur for exact rear Z extent
        scene.parts.append(make_chamfered_box_part("Hammer_Spur", "trim", (0.0, y_barrel + 0.024, z_rear - 0.015), (0.018, 0.032, 0.030), 0.003))
        return (0.0, y_barrel + 0.006, z_muz)

    # Long guns: stock (+0.34*L) + receiver (around 0) + barrel/shroud (-0.66*L)
    z_stock = 0.34 * L
    z_muz = -0.66 * L
    y_b = 0.030
    # 1. Raked buttstock + grip
    scene.parts.append(make_chamfered_box_part("Buttstock", "secondary", (0.0, -0.028, z_stock * 0.62), (0.044, 0.115, 0.30 * L), 0.006, (0.08, 0.0, 0.0)))
    scene.parts.append(make_chamfered_box_part("Buttplate", "trim", (0.0, -0.036, z_stock - 0.012), (0.048, 0.125, 0.022), 0.004))
    scene.parts.append(make_tube_part("Pistol_Grip", "secondary", (0.0, -0.085, 0.04 * L), (0.0, -0.005, -0.01 * L), (0.016, 0.023), (0.017, 0.024), 8))
    # 2. Lock / Steam Receiver + Trigger Guard
    scene.parts.append(make_chamfered_box_part("Receiver", "primary", (0.0, y_b - 0.008, -0.10 * L), (0.052, 0.068, 0.28 * L), 0.005))
    scene.parts.append(make_torus_part("Trigger_Guard", "trim", (0.0, -0.024, -0.05 * L), 0.022, 0.005, 10, 6, TAU, (0.0, math.pi * 0.5, 0.0)))

    if is_gatling:
        # 6-Barrel Steam Gatling + perforated brass collar plates + side crank + amber boiler
        for bi in range(6):
            ang = bi * TAU / 6.0
            bx, by = math.cos(ang) * 0.032, y_b + math.sin(ang) * 0.032
            scene.parts.append(make_tube_part(f"Gatling_Barrel_{bi}", "primary", (bx, by, -0.22 * L), (bx, by, z_muz), (0.010, 0.010), (0.010, 0.010), 6))
        for z_col in (-0.34 * L, z_muz + 0.04):
            scene.parts.append(make_tube_part(f"Barrel_Collar_{z_col:.2f}", "trim", (0.0, y_b, z_col + 0.014), (0.0, y_b, z_col - 0.014), (0.052, 0.052), (0.052, 0.052), 12))
        scene.parts.append(make_tube_part("Crank_Arm", "trim", (0.04, y_b, -0.08 * L), (w * 0.48, y_b, -0.08 * L), (0.010, 0.010), (0.010, 0.010), 8))
        scene.parts.append(make_tube_part("Steam_Boiler_Side", "emissive", (-w * 0.40, y_b, -0.02 * L), (-w * 0.40, y_b, -0.24 * L), (0.024, 0.024), (0.024, 0.024), 10))
        scene.parts.append(make_chamfered_box_part("Ammo_Hopper", "trim", (0.0, y_b + 0.032, -0.10 * L), (0.052, 0.040, 0.12), 0.004))
    elif is_cannon:
        # Spirit-Vent Arcane Cannon: flared blunderbuss barrel + glowing cyan chamber + side manifold
        scene.parts.append(make_tube_part("Cannon_Barrel", "primary", (0.0, y_b, -0.20 * L), (0.0, y_b, z_muz), (0.028, 0.028), (0.048, 0.048), 10))
        scene.parts.append(make_tube_part("Muzzle_Flare", "trim", (0.0, y_b, z_muz + 0.05), (0.0, y_b, z_muz), (0.052, 0.052), (0.064, 0.064), 10))
        scene.parts.append(make_sphere_part("Spirit_Chamber", "emissive", (0.0, y_b + 0.02, -0.10 * L), (0.042, 0.042, 0.075), 10, 6))
        scene.parts.append(make_chamfered_box_part("Side_Manifolds", "trim", (0.0, y_b, -0.14 * L), (w, 0.032, 0.18), 0.004))
    elif is_smg:
        # Clockwork SMG: barrel shroud + side clockwork gear + drum magazine
        scene.parts.append(make_tube_part("Shroud_Barrel", "primary", (0.0, y_b, -0.22 * L), (0.0, y_b, z_muz), (0.022, 0.022), (0.018, 0.018), 8))
        scene.parts.append(make_gear_part("Mainspring_Gear", "trim", (0.042, y_b, -0.10 * L), 0.045, 0.010, 0.018, teeth=10, axis="x"))
        scene.parts.append(make_tube_part("Drum_Mag", "trim", (-w * 0.44, y_b - 0.01, -0.16 * L), (0.0, y_b - 0.01, -0.16 * L), (0.042, 0.042), (0.042, 0.042), 12))
        scene.parts.append(make_sphere_part("Aether_Sight", "emissive", (0.0, y_b + 0.052, -0.10 * L), (0.016, 0.016, 0.032), 8, 6))
    elif is_shotgun:
        # Side-by-side Coach Shotgun (wpn_34) or Pump Trench Shotgun (wpn_35)
        if aid == "wpn_34":
            for s in (-1.0, 1.0):
                scene.parts.append(make_tube_part(f"Barrel_{s}", "primary", (s * 0.017, y_b + 0.005, -0.20 * L), (s * 0.017, y_b + 0.005, z_muz), (0.015, 0.015), (0.015, 0.015), 8))
        else:
            scene.parts.append(make_tube_part("Main_Barrel", "primary", (0.0, y_b + 0.014, -0.22 * L), (0.0, y_b + 0.014, z_muz), (0.016, 0.016), (0.015, 0.015), 8))
            scene.parts.append(make_tube_part("Mag_Tube", "trim", (0.0, y_b - 0.016, -0.22 * L), (0.0, y_b - 0.016, z_muz + 0.05), (0.013, 0.013), (0.013, 0.013), 8))
            scene.parts.append(make_tube_part("Pump_Forend", "secondary", (0.0, y_b - 0.016, -0.24 * L), (0.0, y_b - 0.016, -0.42 * L), (0.022, 0.022), (0.022, 0.022), 8))
        scene.parts.append(make_chamfered_box_part("Forend_Trim", "trim", (0.0, y_b - 0.018, -0.28 * L), (w, 0.028, 0.040), 0.004))
    else:
        # Rifles (wpn_36 Lever Carbine, wpn_37 Bolt Rifle, wpn_38 Marksman Sniper)
        scene.parts.append(make_tube_part("Barrel", "primary", (0.0, y_b + 0.008, -0.22 * L), (0.0, y_b + 0.008, z_muz), (0.015, 0.015), (0.013, 0.013), 8))
        scene.parts.append(make_chamfered_box_part("Forend_Stock", "secondary", (0.0, y_b - 0.018, -0.32 * L), (0.042, 0.034, 0.28 * L), 0.005))
        scene.parts.append(make_chamfered_box_part("Muzzle_Collar", "trim", (0.0, y_b + 0.008, z_muz + 0.020), (0.034, 0.034, 0.036), 0.003))
        if aid == "wpn_38":
            # Spirit-optic scope + bipod wings
            scene.parts.append(make_tube_part("Scope_Tube", "trim", (0.0, y_b + 0.056, -0.02 * L), (0.0, y_b + 0.056, -0.26 * L), (0.018, 0.018), (0.022, 0.022), 10))
            scene.parts.append(make_sphere_part("Scope_Lens", "emissive", (0.0, y_b + 0.056, -0.26 * L), (0.018, 0.018, 0.010), 8, 6))
            scene.parts.append(make_chamfered_box_part("Bipod_Fold", "trim", (0.0, y_b - 0.024, -0.46 * L), (w, 0.024, 0.035), 0.004))
        elif aid == "wpn_37":
            # Angled bolt handle & sling lug
            scene.parts.append(make_tube_part("Bolt_Handle", "trim", (0.02, y_b + 0.01, -0.08 * L), (w * 0.50, y_b - 0.02, -0.06 * L), (0.009, 0.009), (0.012, 0.012), 8))
            scene.parts.append(make_chamfered_box_part("Sling_Swivel", "trim", (-w * 0.45, y_b - 0.01, -0.22 * L), (0.020, 0.024, 0.032), 0.003))
        else:
            # Lever-action finger loop + saddle ring
            scene.parts.append(make_torus_part("Lever_Loop", "trim", (0.0, -0.035, 0.02 * L), 0.036, 0.006, 12, 6, TAU, (0.0, math.pi * 0.5, 0.0)))
            scene.parts.append(make_chamfered_box_part("Saddle_Ring_Lug", "trim", (0.0, y_b, -0.10 * L), (w, 0.024, 0.030), 0.003))

    return (0.0, y_b + 0.008, z_muz)


def _build_arcane_catalyst(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim

    if aid == "wpn_45":
        # Floating Grimoire Catalyst: open hinged spellbook + splayed page blocks + brass clasps + floating crystal
        scene.parts.append(make_chamfered_box_part("Spine", "trim", (0.0, -0.04, 0.0), (0.032, 0.026, L), 0.003))
        for s in (-1.0, 1.0):
            tilt = s * 0.36
            scene.parts.append(make_chamfered_box_part(f"Cover_{s}", "primary", (s * w * 0.28, -0.01, 0.0), (w * 0.48, 0.014, L * 0.98), 0.003, (0.0, 0.0, tilt)))
            scene.parts.append(make_chamfered_box_part(f"Pages_{s}", "secondary", (s * w * 0.25, 0.008, 0.0), (w * 0.42, 0.022, L * 0.90), 0.002, (0.0, 0.0, tilt)))
            scene.parts.append(make_chamfered_box_part(f"Clasp_{s}", "trim", (s * w * 0.48, 0.02, 0.0), (0.018, 0.024, 0.055), 0.002, (0.0, 0.0, tilt)))
        scene.parts.append(make_crystal_spire_part("Floating_Sigil", "emissive", (0.0, 0.035, 0.0), (0.0, h * 0.48, -0.04), 0.030, 6))
        return

    if aid == "wpn_46":
        # Celestial Astrolabe Chakram: dual circular gimbal rings (r<=0.08) mounted along an arc-blade carrier (L=0.48)
        scene.parts.append(make_tube_part("Arc_Handle", "secondary", (0.0, 0.0, 0.48 * L), (0.0, 0.0, 0.16 * L), (0.014, 0.018), (0.012, 0.015), 8))
        scene.parts.append(make_torus_part("Chakram_Head_Ring", "primary", (0.0, 0.0, -0.14 * L), w * 0.44, 0.014, 20, 6, TAU, (0.0, 0.0, math.pi * 0.5)))
        scene.parts.append(make_torus_part("Gimbal_Ring_A", "trim", (0.0, 0.0, -0.14 * L), w * 0.34, 0.009, 16, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))
        scene.parts.append(make_torus_part("Gimbal_Ring_B", "trim", (0.0, 0.0, -0.14 * L), w * 0.24, 0.008, 14, 6, TAU, (0.35, 0.0, 0.0)))
        scene.parts.append(make_sphere_part("Star_Core", "emissive", (0.0, 0.0, -0.14 * L), (0.030, 0.030, 0.030), 10, 6))
        scene.parts.append(make_crystal_spire_part("Astrolabe_Tip", "primary", (0.0, 0.0, -0.24 * L), (0.0, 0.0, -0.52 * L), 0.016, 4))
        return

    # Staves & Wands (wpn_42 Starfall Staff, wpn_43 Fool Scepter, wpn_44 Crystal Wand)
    z_butt = 0.26 * L
    z_finial = -0.52 * L
    z_tip = -0.74 * L
    scene.parts.append(make_tube_part("Shaft", "secondary", (0.0, 0.0, z_butt), (0.0, 0.0, z_finial), (0.014, 0.017), (0.012, 0.015), 8))
    scene.parts.append(make_tube_part("Butt_Ferrule", "trim", (0.0, 0.0, z_butt + 0.015), (0.0, 0.0, z_butt - 0.04), (0.017, 0.020), (0.014, 0.017), 8))
    for z_f in (0.05 * L, -0.25 * L, z_finial):
        scene.parts.append(make_torus_part(f"Ferrule_{z_f:.2f}", "trim", (0.0, 0.0, z_f), 0.022, 0.007, 12, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))

    # 4-pronged cradle claw physically seating faceted crystal/orb
    z_core = (z_finial + z_tip) * 0.5
    prongs = 4 if aid != "wpn_44" else 3
    for i in range(prongs):
        ang = i * TAU / prongs
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [
            (ca * 0.018, sa * 0.018, z_finial),
            (ca * (w * 0.48), sa * (h * 0.48), z_core),
            (ca * 0.026, sa * 0.026, z_tip + 0.03),
        ]
        scene.parts.append(make_sweep_tube_part(f"Cradle_Prong_{i}", "trim", pts, [(0.008, 0.008), (0.007, 0.007), (0.003, 0.003)], 6))

    if aid == "wpn_43":
        scene.parts.append(make_sphere_part("Fool_Orb", "emissive", (0.0, 0.0, z_core), (0.042, 0.042, 0.050), 12, 8))
        scene.parts.append(make_torus_part("Scepter_Orbit", "trim", (0.0, 0.0, z_core), w * 0.48, 0.007, 14, 6, TAU, (0.35, 0.0, 0.0)))
    else:
        scene.parts.append(make_crystal_spire_part("Focus_Crystal", "emissive", (0.0, 0.0, z_finial - 0.01), (0.0, 0.0, z_tip), 0.030, 6))
        if aid == "wpn_42":
            scene.parts.append(make_torus_part("Astrolabe_Ring", "trim", (0.0, 0.0, z_core), w * 0.46, 0.007, 14, 6, TAU, (0.5, 0.3, 0.0)))


def _build_bow_or_crossbow(scene: SceneAsset, dim: tuple[float, float, float]) -> tuple[float, float, float]:
    aid = scene.asset_id
    w, h, L = dim
    is_bow = aid in ("wpn_47", "wpn_48", "wpn_49", "wpn_50")

    if is_bow:
        # Bow limbs span Z (-0.50*L to +0.50*L), riser grip at (0, +0.06, 0), brace depth along Y = h
        z_top = -0.50 * L
        z_bot = 0.50 * L
        y_riser = h * 0.35
        y_nock = -h * 0.45
        scene.parts.append(make_tube_part("Riser_Grip", "secondary", (0.0, y_riser, 0.14 * L), (0.0, y_riser, -0.14 * L), (0.016, 0.022), (0.016, 0.022), 8, mid_bulge=1.15))
        scene.parts.append(make_chamfered_box_part("Arrow_Shelf", "trim", (0.0, y_riser + 0.015, -0.02 * L), (w, 0.024, 0.055), 0.003))
        # Swept recurve upper and lower limbs
        for tag, s_z in (("Upper", -1.0), ("Lower", 1.0)):
            pts = [
                (0.0, y_riser, s_z * 0.13 * L),
                (0.0, y_riser * 0.72, s_z * 0.28 * L),
                (0.0, -h * 0.28, s_z * 0.42 * L),
                (0.0, y_nock, s_z * 0.50 * L),
            ]
            rads = [(0.022, 0.012), (0.018, 0.010), (0.013, 0.008), (0.008, 0.007)]
            scene.parts.append(make_sweep_tube_part(f"Limb_{tag}", "primary", pts, rads, 8))
            scene.parts.append(make_chamfered_box_part(f"Nock_{tag}", "trim", (0.0, y_nock, s_z * 0.49 * L), (0.022, 0.020, 0.026), 0.003))
        scene.parts.append(make_tube_part("Bowstring", "trim", (0.0, y_nock, z_bot * 0.97), (0.0, y_nock, z_top * 0.97), (0.003, 0.003), (0.003, 0.003), 6))
        return (0.0, y_riser + 0.02, -0.06 * L)

    # Crossbows & Ballista (wpn_51..54)
    z_butt = 0.34 * L
    z_muz = -0.66 * L
    y_rail = 0.036
    scene.parts.append(make_chamfered_box_part("Tiller_Stock", "secondary", (0.0, 0.01, -0.10 * L), (0.044, 0.056, 0.78 * L), 0.005))
    scene.parts.append(make_tube_part("Pistol_Grip", "secondary", (0.0, -h * 0.48, 0.18 * L), (0.0, -0.010, 0.12 * L), (0.015, 0.022), (0.016, 0.023), 8))
    scene.parts.append(make_chamfered_box_part("Top_Sight_Rail", "trim", (0.0, h * 0.44, 0.02 * L), (0.022, 0.024, 0.12 * L), 0.003))
    scene.parts.append(make_chamfered_box_part("Buttplate", "trim", (0.0, -0.015, z_butt - 0.012), (0.046, 0.11, 0.024), 0.004))
    # Horizontal steel prod sweeping along X
    prod_pts = [
        (-w * 0.48, y_rail, z_muz + 0.14 * L),
        (-w * 0.25, y_rail, z_muz + 0.08 * L),
        (0.0, y_rail, z_muz + 0.05 * L),
        (w * 0.25, y_rail, z_muz + 0.08 * L),
        (w * 0.48, y_rail, z_muz + 0.14 * L),
    ]
    scene.parts.append(make_sweep_tube_part("Steel_Prod", "primary", prod_pts, [(0.008, 0.012), (0.011, 0.016), (0.014, 0.018), (0.011, 0.016), (0.008, 0.012)], 8))
    scene.parts.append(make_tube_part("String_L", "trim", (-w * 0.48, y_rail, z_muz + 0.14 * L), (0.0, y_rail, -0.05 * L), (0.003, 0.003), (0.003, 0.003), 6))
    scene.parts.append(make_tube_part("String_R", "trim", (w * 0.48, y_rail, z_muz + 0.14 * L), (0.0, y_rail, -0.05 * L), (0.003, 0.003), (0.003, 0.003), 6))
    scene.parts.append(make_torus_part("Foot_Stirrup", "trim", (0.0, y_rail, z_muz + 0.025), 0.042, 0.007, 12, 6, TAU, (0.0, 0.0, 0.0)))
    if aid == "wpn_53":
        scene.parts.append(make_chamfered_box_part("Repeater_Magazine", "trim", (0.0, y_rail + 0.058, -0.15 * L), (0.046, 0.058, 0.28 * L), 0.004))
        scene.parts.append(make_gear_part("Windlass_Gear", "trim", (0.036, y_rail, 0.05 * L), 0.035, 0.010, 0.015, teeth=8, axis="x"))
    else:
        # Loaded bolt / harpoon tip
        scene.parts.append(make_tube_part("Loaded_Bolt", "trim", (0.0, y_rail + 0.015, -0.05 * L), (0.0, y_rail + 0.015, z_muz + 0.01), (0.007, 0.007), (0.006, 0.006), 6))
        scene.parts.append(make_blade_loft("Bolt_Broadhead", "primary", [(z_muz + 0.05, 0, y_rail + 0.015, 0.018, 0.004), (z_muz, 0, y_rail + 0.015, 0.002, 0.002)], "diamond"))
    return (0.0, y_rail, z_muz)


def _build_ammo_or_hook(scene: SceneAsset, dim: tuple[float, float, float]) -> None:
    aid = scene.asset_id
    w, h, L = dim
    if aid == "ammo_01":
        # Stitched Leather Arrow Quiver: oval quiver tube + brass buckle strap + 5 protruding fletched arrows
        scene.parts.append(make_tube_part("Quiver_Body", "primary", (0.0, 0.0, 0.42 * L), (0.0, 0.0, -0.22 * L), (w * 0.42, h * 0.42), (w * 0.50, h * 0.50), 12))
        scene.parts.append(make_tube_part("Quiver_Rim", "trim", (0.0, 0.0, -0.20 * L), (0.0, 0.0, -0.24 * L), (w * 0.52, h * 0.52), (w * 0.52, h * 0.52), 12))
        scene.parts.append(make_chamfered_box_part("Buckle_Strap", "secondary", (0.0, 0.0, 0.10 * L), (w * 1.02, h * 1.02, 0.06), 0.004))
        for i in range(5):
            ang = i * TAU / 5.0
            ax, ay = math.cos(ang) * (w * 0.22), math.sin(ang) * (h * 0.22)
            scene.parts.append(make_tube_part(f"Arrow_{i}", "secondary", (ax, ay, -0.10 * L), (ax * 1.2, ay * 1.2, -0.58 * L), (0.005, 0.005), (0.005, 0.005), 6))
            scene.parts.append(make_chamfered_box_part(f"Fletch_{i}", "trim", (ax * 1.15, ay * 1.15, -0.52 * L), (0.018, 0.018, 0.065), 0.002))
        return

    if aid == "ammo_02":
        # Forged Broadhead Bolt Bundle (<= 320 tris!): 3 bolts with diamond broadheads + collar band
        scene.parts.append(make_tube_part("Bundle_Strap", "secondary", (0.0, 0.0, 0.14 * L), (0.0, 0.0, 0.04 * L), (w * 0.48, h * 0.48), (w * 0.48, h * 0.48), 8))
        offsets = [(-0.045, -0.025), (0.045, -0.025), (0.0, 0.048)]
        for idx, (bx, by) in enumerate(offsets):
            scene.parts.append(make_tube_part(f"Bolt_Shaft_{idx}", "secondary", (bx, by, 0.35 * L), (bx, by, -0.45 * L), (0.008, 0.008), (0.008, 0.008), 6))
            scene.parts.append(make_blade_loft(f"Broadhead_{idx}", "primary", [(-0.42 * L, bx, by, 0.026, 0.008), (-0.65 * L, bx, by, 0.003, 0.003)], "diamond"))
        return

    # Grappling Hooks (hook_01..05): winch drum + collared shank + 3-4 barbed talons
    z_rear = 0.36 * L
    z_collar = -0.18 * L
    z_tip = -0.64 * L
    num_talons = 3 if aid in ("hook_01", "hook_03") else 4
    scene.parts.append(make_tube_part("Winch_Housing", "primary", (0.0, 0.0, z_rear - 0.05), (0.0, 0.0, z_collar), (0.028, 0.028), (0.024, 0.024), 10))
    scene.parts.append(make_torus_part("Tether_Eye", "trim", (0.0, 0.0, z_rear - 0.02), 0.024, 0.006, 12, 6))
    scene.parts.append(make_tube_part("Anchor_Collar", "trim", (0.0, 0.0, z_collar + 0.025), (0.0, 0.0, z_collar - 0.045), (0.034, 0.034), (0.036, 0.036), 10))
    scene.parts.append(make_crystal_spire_part("Central_Spire", "primary", (0.0, 0.0, z_collar - 0.02), (0.0, 0.0, z_tip), 0.018, 6))

    if aid == "hook_02":
        scene.parts.append(make_gear_part("Winch_Gear", "trim", (0.032, 0.0, 0.06 * L), 0.040, 0.010, 0.016, teeth=10, axis="x"))
    elif aid in ("hook_03", "hook_04", "hook_05"):
        scene.parts.append(make_sphere_part("Hook_Core", "emissive", (0.0, 0.0, 0.0), (0.032, 0.032, 0.036), 10, 6))
        if aid == "hook_05":
            scene.parts.append(make_torus_part("Astral_Ring", "emissive", (0.0, 0.0, z_collar - 0.04), w * 0.44, 0.007, 14, 6, TAU, (math.pi * 0.5, 0.0, 0.0)))

    for i in range(num_talons):
        ang = i * TAU / num_talons
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [
            (ca * 0.022, sa * 0.022, z_collar - 0.04),
            (ca * (w * 0.48), sa * (h * 0.48), z_collar - 0.14 * L),
            (ca * (w * 0.42), sa * (h * 0.42), z_collar + 0.08 * L),
        ]
        role = "emissive" if aid == "hook_04" else "trim"
        scene.parts.append(make_sweep_tube_part(f"Talon_{i}", role, pts, [(0.012, 0.012), (0.010, 0.010), (0.003, 0.003)], 8))


def build_weapon_scene(spec: dict[str, Any]) -> SceneAsset:
    scene = SceneAsset(spec["id"], spec, materials=build_scene_materials(spec))
    dim = parse_dimensions(spec["dimensions_m"])
    L = float(spec.get("length_m", dim[2]))
    aid = str(spec["id"])
    cat = str(spec["category"])
    muzzle_pos = None

    if cat in ("ammo", "hooks"):
        _build_ammo_or_hook(scene, dim)
    else:
        num = int(aid.split("_")[1])
        if 1 <= num <= 10:
            _build_sword_like(scene, dim)
        elif 11 <= num <= 16:
            _build_axe_or_hammer(scene, dim)
        elif 17 <= num <= 23:
            _build_polearm(scene, dim)
        elif 24 <= num <= 31:
            _build_gauntlet_or_claw(scene, dim)
        elif 32 <= num <= 41:
            muzzle_pos = _build_firearm(scene, dim)
        elif 42 <= num <= 46:
            _build_arcane_catalyst(scene, dim)
        else:
            muzzle_pos = _build_bow_or_crossbow(scene, dim)

    _add_weapon_sockets(scene, L, muzzle_pos)
    fit_scene_to_dimensions(scene, dim, grounded=False)
    enforce_lod_budget(scene, int(spec.get("lod0_tris", 1200)))
    return scene


# ---------------------------------------------------------------------------
# Items Builder (24 Items: itm_01..itm_24)
# ---------------------------------------------------------------------------

def build_item_scene(spec: dict[str, Any]) -> SceneAsset:
    scene = SceneAsset(spec["id"], spec, materials=build_scene_materials(spec))
    w, h, d = parse_dimensions(spec["dimensions_m"])
    aid = str(spec["id"])

    if bool(spec.get("is_refractive_glass", False)):
        rx, rz = w * 0.5, d * 0.5
        if aid == "itm_02":  # Round Magician Flask
            profile = [(0.0, 0.25), (0.12 * h, 0.85), (0.36 * h, 1.0), (0.62 * h, 0.72), (0.74 * h, 0.26), (0.88 * h, 0.28)]
            scene.parts.append(make_lathe_part("Outer_Glass", "glass", profile, (0, 0, 0), 14, sx=rx, sz=rz))
            liq_prof = [(0.06 * h, 0.25), (0.18 * h, 0.78), (0.36 * h, 0.84), (0.50 * h, 0.55)]
            scene.parts.append(make_lathe_part("Inner_Liquid", "emissive", liq_prof, (0, 0, 0), 12, sx=rx, sz=rz))
        elif aid == "itm_04":  # Apotheosis Elixir: Winged Gold Chalice Vial
            profile = [(0.0, 0.65), (0.08 * h, 0.25), (0.26 * h, 0.20), (0.34 * h, 0.72), (0.65 * h, 0.86), (0.78 * h, 0.30), (0.86 * h, 0.34)]
            scene.parts.append(make_lathe_part("Outer_Glass", "glass", profile, (0, 0, 0), 14, sx=rx, sz=rz))
            liq_prof = [(0.36 * h, 0.60), (0.56 * h, 0.70), (0.66 * h, 0.32)]
            scene.parts.append(make_lathe_part("Inner_Liquid", "emissive", liq_prof, (0, 0, 0), 12, sx=rx, sz=rz))
            for s in (-1.0, 1.0):
                scene.parts.append(make_chamfered_box_part(f"Chalice_Wing_{s}", "trim", (s * rx * 0.72, 0.64 * h, 0.0), (rx * 0.56, 0.24 * h, 0.016), 0.003, (0.0, 0.0, -s * 0.42)))
        elif aid == "itm_10":  # Crimson Bloodline Ampoule (Syringe)
            scene.parts.append(make_tube_part("Needle_Tip", "trim", (0, 0, 0), (0, 0.18 * h, 0), (0.004, 0.004), (0.009, 0.009), 6))
            scene.parts.append(make_tube_part("Outer_Glass", "glass", (0, 0.18 * h, 0), (0, 0.72 * h, 0), (rx * 0.80, rz * 0.80), (rx * 0.80, rz * 0.80), 12))
            scene.parts.append(make_tube_part("Inner_Liquid", "emissive", (0, 0.22 * h, 0), (0, 0.56 * h, 0), (rx * 0.60, rz * 0.60), (rx * 0.60, rz * 0.60), 10))
            scene.parts.append(make_tube_part("Brass_Cap_Bot", "primary", (0, 0.16 * h, 0), (0, 0.21 * h, 0), (rx * 0.95, rz * 0.95), (rx * 0.95, rz * 0.95), 10))
            scene.parts.append(make_chamfered_box_part("Finger_Flange", "trim", (0, 0.73 * h, 0), (w, 0.016, d * 0.85), 0.003))
            scene.parts.append(make_tube_part("Plunger_Rod", "trim", (0, 0.73 * h, 0), (0, 0.96 * h, 0), (rx * 0.28, rz * 0.28), (rx * 0.28, rz * 0.28), 8))
            scene.parts.append(make_tube_part("Plunger_Thumb", "primary", (0, 0.95 * h, 0), (0, h, 0), (rx * 0.65, rz * 0.65), (rx * 0.65, rz * 0.65), 10))
            fit_scene_to_dimensions(scene, (w, h, d), grounded=True)
            enforce_lod_budget(scene, int(spec.get("lod0_tris", 800)))
            return scene
        else:
            # Faceted / Hexagonal / Decanter Potions (itm_01, 03, 05, 06, 07, 08, 09)
            segs = 6 if aid == "itm_06" else (8 if aid in ("itm_01", "itm_08") else 12)
            profile = [(0.0, 0.72), (0.16 * h, 0.96), (0.52 * h, 0.92), (0.68 * h, 0.34), (0.84 * h, 0.36)]
            scene.parts.append(make_lathe_part("Outer_Glass", "glass", profile, (0, 0, 0), segs, smooth_angle_deg=25.0 if segs <= 8 else 55.0, sx=rx, sz=rz))
            liq_prof = [(0.08 * h, 0.58), (0.20 * h, 0.78), (0.48 * h, 0.74)]
            scene.parts.append(make_lathe_part("Inner_Liquid", "emissive", liq_prof, (0, 0, 0), max(8, segs), sx=rx, sz=rz))
            if aid in ("itm_03", "itm_09"):
                # Silver/Gold filigree meridian cage straps
                for ang_y in (0.0, math.pi * 0.5):
                    scene.parts.append(make_torus_part(f"Filigree_Cage_{ang_y:.1f}", "trim", (0, 0.34 * h, 0), rx * 0.96, 0.006, 14, 6, TAU, (math.pi * 0.5, ang_y, 0.0)))
            if aid == "itm_05":
                scene.parts.append(make_tube_part("Leather_Wrap", "secondary", (0, 0.14 * h, 0), (0, 0.44 * h, 0), (rx * 0.99, rz * 0.99), (rx * 0.99, rz * 0.99), 10))
            if aid == "itm_07":
                scene.parts.append(make_tube_part("Sun_Medallion", "trim", (0, 0.35 * h, -rz * 0.90), (0, 0.35 * h, rz * 0.90), (rx * 0.48, rx * 0.48), (rx * 0.48, rx * 0.48), 10))

        # Common neck collar & stopper for glass flasks
        scene.parts.append(make_tube_part("Neck_Collar", "trim", (0, 0.70 * h, 0), (0, 0.80 * h, 0), (rx * 0.42, rz * 0.42), (rx * 0.45, rz * 0.45), 10))
        scene.parts.append(make_lathe_part("Stopper", "primary", [(0.78 * h, 0.28), (0.90 * h, 0.42), (h, 0.22)], (0, 0, 0), 10, sx=rx, sz=rz))
    elif aid == "itm_11":  # Tarot Card
        scene.parts.append(make_chamfered_box_part("Cardstock", "primary", (0, h * 0.5, 0), (w, h, d * 0.78), 0.001))
        scene.parts.append(make_chamfered_box_part("Foil_Rim", "trim", (0, h * 0.5, 0), (w * 0.88, h * 0.88, d * 0.90), 0.001))
        scene.parts.append(make_crystal_spire_part("Fool_Sigil", "emissive", (0, h * 0.32, 0), (0, h * 0.68, 0), d * 0.48, 4))
    elif aid == "itm_12":  # Tarot Club Bronze Token
        scene.parts.append(make_tube_part("Medallion_Disc", "primary", (0, h * 0.5, -d * 0.42), (0, h * 0.5, d * 0.42), (w * 0.5, h * 0.5), (w * 0.5, h * 0.5), 16))
        scene.parts.append(make_torus_part("Token_Rim", "trim", (0, h * 0.5, 0), w * 0.44, d * 0.25, 16, 6, TAU, (math.pi * 0.5, 0, 0)))
        scene.parts.append(make_sphere_part("Vertical_Eye", "emissive", (0, h * 0.5, 0), (w * 0.14, h * 0.26, d * 0.52), 8, 6))
    elif aid in ("itm_13", "itm_23"):  # Multi-Prong Crystal / Frost Shard
        scene.parts.append(make_tube_part("Basal_Matrix", "secondary", (0, 0, 0), (0, 0.22 * h, 0), (w * 0.48, d * 0.48), (w * 0.38, d * 0.38), 8))
        spires = [(0, 0.12 * h, 0, 0, h, 0, 0.28 * w), (-0.18 * w, 0.10 * h, 0.10 * d, -0.45 * w, 0.72 * h, 0.22 * d, 0.18 * w),
                  (0.20 * w, 0.10 * h, -0.08 * d, 0.46 * w, 0.78 * h, -0.20 * d, 0.18 * w), (0.04 * w, 0.10 * h, 0.20 * d, 0.12 * w, 0.64 * h, 0.45 * d, 0.16 * w)]
        for i, (x0, y0, z0, x1, y1, z1, r) in enumerate(spires):
            scene.parts.append(make_crystal_spire_part(f"Crystal_Prong_{i}", "emissive" if i == 0 or aid == "itm_13" else "primary", (x0, y0, z0), (x1, y1, z1), r, 6))
    elif aid == "itm_14":  # Potion Formula Scroll
        scene.parts.append(make_tube_part("Parchment_Roll", "primary", (0, h * 0.5, -d * 0.42), (0, h * 0.5, d * 0.42), (w * 0.48, h * 0.48), (w * 0.48, h * 0.48), 12))
        scene.parts.append(make_tube_part("Roller_Rod", "trim", (0, h * 0.5, -d * 0.5), (0, h * 0.5, d * 0.5), (w * 0.16, h * 0.16), (w * 0.16, h * 0.16), 8))
        scene.parts.append(make_tube_part("Crimson_Ribbon", "secondary", (0, h * 0.5, -0.03), (0, h * 0.5, 0.03), (w * 0.51, h * 0.51), (w * 0.51, h * 0.51), 12))
        scene.parts.append(make_sphere_part("Wax_Seal", "secondary", (0, h * 0.96, 0), (w * 0.26, h * 0.12, w * 0.26), 10, 6))
    elif aid == "itm_15":  # Brass Pocket Watch
        scene.parts.append(make_tube_part("Watch_Case", "primary", (0, h * 0.45, -d * 0.45), (0, h * 0.45, d * 0.45), (w * 0.48, w * 0.48), (w * 0.48, w * 0.48), 16))
        scene.parts.append(make_gear_part("Clockwork_Gear", "trim", (0, h * 0.45, d * 0.22), w * 0.34, 0.005, d * 0.30, teeth=10, axis="z"))
        scene.parts.append(make_torus_part("Crown_Bow", "trim", (0, h * 0.88, 0), w * 0.16, 0.006, 10, 6))
        scene.parts.append(make_sphere_part("Dial_Core", "emissive", (0, h * 0.45, -d * 0.30), (w * 0.16, w * 0.16, d * 0.22), 8, 6))
    elif aid == "itm_16":  # Astral Compass
        scene.parts.append(make_tube_part("Compass_Base", "primary", (0, 0, 0), (0, h * 0.55, 0), (w * 0.48, d * 0.48), (w * 0.50, d * 0.50), 8))
        scene.parts.append(make_torus_part("Astrolabe_Ring_1", "trim", (0, h * 0.65, 0), w * 0.40, 0.005, 16, 6))
        scene.parts.append(make_torus_part("Astrolabe_Ring_2", "trim", (0, h * 0.72, 0), w * 0.28, 0.004, 14, 6, TAU, (0.28, 0.0, 0.0)))
        scene.parts.append(make_blade_loft("Compass_Needle", "emissive", [(-d * 0.32, 0, h * 0.78, 0.004, 0.003), (0, 0, h * 0.78, 0.012, 0.005), (d * 0.32, 0, h * 0.78, 0.004, 0.003)], "diamond"))
    elif aid == "itm_17":  # Spirit Lantern
        scene.parts.append(make_tube_part("Lantern_Base", "primary", (0, 0, 0), (0, 0.16 * h, 0), (w * 0.48, d * 0.48), (w * 0.42, d * 0.42), 8))
        scene.parts.append(make_tube_part("Glass_Chimney", "glass", (0, 0.16 * h, 0), (0, 0.68 * h, 0), (w * 0.36, d * 0.36), (w * 0.32, d * 0.32), 8))
        scene.parts.append(make_crystal_spire_part("Spirit_Flame", "emissive", (0, 0.20 * h, 0), (0, 0.58 * h, 0), w * 0.16, 6))
        for i in range(4):
            ang = i * TAU / 4.0 + math.pi * 0.25
            px, pz = math.cos(ang) * (w * 0.42), math.sin(ang) * (d * 0.42)
            scene.parts.append(make_tube_part(f"Strut_{i}", "trim", (px, 0.14 * h, pz), (px * 0.85, 0.70 * h, pz * 0.85), (0.008, 0.008), (0.008, 0.008), 6))
        scene.parts.append(make_lathe_part("Chimney_Cap", "primary", [(0.68 * h, 0.88), (0.84 * h, 0.42), (0.90 * h, 0.18)], (0, 0, 0), 8, sx=w * 0.5, sz=d * 0.5))
        scene.parts.append(make_torus_part("Bail_Ring", "trim", (0, 0.92 * h, 0), w * 0.16, 0.006, 10, 6))
    elif aid == "itm_18":  # Steampunk Brass Goggles
        for s in (-1.0, 1.0):
            scene.parts.append(make_tube_part(f"Eyecup_{s}", "primary", (s * w * 0.22, h * 0.5, -d * 0.18), (s * w * 0.22, h * 0.5, -d * 0.48), (w * 0.20, h * 0.46), (w * 0.18, h * 0.42), 12))
            scene.parts.append(make_tube_part(f"Lens_{s}", "emissive", (s * w * 0.22, h * 0.5, -d * 0.44), (s * w * 0.22, h * 0.5, -d * 0.49), (w * 0.15, h * 0.36), (w * 0.15, h * 0.36), 12))
        scene.parts.append(make_chamfered_box_part("Nose_Bridge", "trim", (0, h * 0.55, -d * 0.32), (w * 0.16, h * 0.24, 0.024), 0.003))
        scene.parts.append(make_torus_part("Leather_Strap", "secondary", (0, h * 0.5, 0.04), w * 0.46, 0.012, 14, 6, math.pi * 1.35))
    elif aid in ("itm_19", "itm_24"):  # Eldritch Beast Core / Molten Magma Heart
        scene.parts.append(make_sphere_part("Glowing_Heart", "emissive", (0, h * 0.5, 0), (w * 0.38, h * 0.42, d * 0.38), 12, 8))
        for i in range(6):
            ang = i * TAU / 6.0
            ca, sa = math.cos(ang), math.sin(ang)
            scene.parts.append(make_chamfered_box_part(f"Armor_Plate_{i}", "primary", (ca * w * 0.30, h * (0.35 + (i % 2) * 0.26), sa * d * 0.30), (w * 0.34, h * 0.38, d * 0.26), 0.006, (0.2, ang, 0.2)))
    elif aid == "itm_20":  # Leviathan Abyssal Scale
        for i in range(3):
            scene.parts.append(make_chamfered_box_part(f"Scale_Layer_{i}", "primary" if i != 1 else "secondary", (0, h * (0.34 + i * 0.18), (i - 1) * d * 0.22), (w * (0.95 - i * 0.12), h * 0.52, d * 0.42), 0.006))
        scene.parts.append(make_crystal_spire_part("Biolum_Ridge", "emissive", (0, 0.15 * h, -d * 0.25), (0, 0.88 * h, 0.0), w * 0.14, 4))
    elif aid == "itm_21":  # Obsidian Rune Charm
        scene.parts.append(make_chamfered_box_part("Basalt_Slab", "primary", (0, h * 0.46, 0), (w, h * 0.86, d * 0.86), 0.004))
        scene.parts.append(make_crystal_spire_part("Etched_Rune", "emissive", (0, h * 0.22, -d * 0.22), (0, h * 0.72, -d * 0.22), d * 0.24, 4))
        scene.parts.append(make_torus_part("Cord_Ring", "trim", (0, h * 0.92, 0), w * 0.16, d * 0.22, 10, 6, TAU, (math.pi * 0.5, 0, 0)))
    else:  # itm_22 Solar Gold Amulet
        scene.parts.append(make_tube_part("Sun_Disc", "primary", (0, h * 0.46, -d * 0.35), (0, h * 0.46, d * 0.35), (w * 0.38, w * 0.38), (w * 0.38, w * 0.38), 14))
        for i in range(8):
            ang = i * TAU / 8.0
            scene.parts.append(make_crystal_spire_part(f"Ray_{i}", "trim", (math.cos(ang) * w * 0.34, h * 0.46 + math.sin(ang) * w * 0.34, 0), (math.cos(ang) * w * 0.50, h * 0.46 + math.sin(ang) * w * 0.50, 0), d * 0.30, 4))
        scene.parts.append(make_sphere_part("Solar_Gem", "emissive", (0, h * 0.46, 0), (w * 0.18, w * 0.18, d * 0.48), 10, 6))
        scene.parts.append(make_torus_part("Bail_Loop", "trim", (0, h * 0.90, 0), w * 0.12, d * 0.22, 10, 6, TAU, (math.pi * 0.5, 0, 0)))

    fit_scene_to_dimensions(scene, (w, h, d), grounded=True)
    enforce_lod_budget(scene, int(spec.get("lod0_tris", 800)))
    return scene


# ---------------------------------------------------------------------------
# Stations (6) & Vehicles (2) Builder (prop_01..prop_08)
# ---------------------------------------------------------------------------

def build_station_or_vehicle_scene(spec: dict[str, Any]) -> SceneAsset:
    scene = SceneAsset(spec["id"], spec, materials=build_scene_materials(spec))
    w, h, d = parse_dimensions(spec["dimensions_m"])
    aid = str(spec["id"])

    if aid == "prop_01":  # Realistic Molten Forge
        # Stone plinth + vaulted soot-brick hearth + arched firebox + chimney + glowing coal bed + bellows + quench barrel + anvil
        scene.parts.append(make_chamfered_box_part("Plinth_Base", "primary", (0, 0.12 * h, 0), (w, 0.24 * h, d), 0.03))
        scene.parts.append(make_chamfered_box_part("Hearth_Body", "primary", (-0.18 * w, 0.46 * h, 0.12 * d), (0.56 * w, 0.48 * h, 0.58 * d), 0.03))
        scene.parts.append(make_torus_part("Firebox_Arch", "trim", (-0.18 * w, 0.40 * h, -0.16 * d), 0.14 * w, 0.06, 12, 6, math.pi, (math.pi * 0.5, 0, 0)))
        scene.parts.append(make_tube_part("Chimney_Stack", "primary", (-0.18 * w, 0.68 * h, 0.16 * d), (-0.18 * w, 0.96 * h, 0.16 * d), (0.20 * w, 0.20 * d), (0.14 * w, 0.14 * d), 8))
        scene.parts.append(make_chamfered_box_part("Chimney_Cap", "trim", (-0.18 * w, 0.97 * h, 0.16 * d), (0.34 * w, 0.06 * h, 0.34 * d), 0.02))
        scene.parts.append(make_sphere_part("Molten_Coals", "emissive", (-0.18 * w, 0.38 * h, -0.06 * d), (0.18 * w, 0.12 * h, 0.16 * d), 10, 6))
        scene.parts.append(make_chamfered_box_part("Bellows_Paddle", "secondary", (-0.42 * w, 0.40 * h, -0.10 * d), (0.16 * w, 0.22 * h, 0.28 * d), 0.02, (0, 0, 0.28)))
        scene.parts.append(make_tube_part("Quench_Barrel", "secondary", (0.34 * w, 0.24 * h, 0.24 * d), (0.34 * w, 0.50 * h, 0.24 * d), (0.12 * w, 0.12 * w), (0.11 * w, 0.11 * w), 12))
        scene.parts.append(make_torus_part("Barrel_Hoop", "trim", (0.34 * w, 0.42 * h, 0.24 * d), 0.12 * w, 0.018, 12, 6))
        scene.parts.append(make_tube_part("Anvil_Stump", "secondary", (0.28 * w, 0.24 * h, -0.22 * d), (0.28 * w, 0.44 * h, -0.22 * d), (0.14 * w, 0.14 * w), (0.13 * w, 0.13 * w), 10))
        scene.parts.append(make_chamfered_box_part("Anvil_Body", "trim", (0.28 * w, 0.54 * h, -0.22 * d), (0.32 * w, 0.16 * h, 0.18 * d), 0.02))
        scene.parts.append(make_crystal_spire_part("Anvil_Horn", "trim", (0.38 * w, 0.56 * h, -0.22 * d), (0.49 * w, 0.58 * h, -0.22 * d), 0.05 * w, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (-0.18 * w, 0.45 * h, -0.06 * d)))

    elif aid == "prop_02":  # Arcane Ritual Cauldron
        for i in range(3):
            ang = i * TAU / 3.0
            ca, sa = math.cos(ang), math.sin(ang)
            scene.parts.append(make_tube_part(f"Tripod_Leg_{i}", "secondary", (ca * w * 0.46, 0.0, sa * d * 0.46), (ca * w * 0.20, h * 0.96, sa * d * 0.20), (0.045, 0.045), (0.032, 0.032), 8))
        scene.parts.append(make_tube_part("Tripod_Crown", "trim", (0, h * 0.92, 0), (0, h, 0), (w * 0.22, d * 0.22), (w * 0.18, d * 0.18), 10))
        pot_prof = [(0.18 * h, 0.18), (0.28 * h, 0.40), (0.44 * h, 0.44), (0.64 * h, 0.34), (0.72 * h, 0.39)]
        scene.parts.append(make_lathe_part("Cauldron_Pot", "primary", pot_prof, (0, 0, 0), 16, sx=w, sz=d))
        scene.parts.append(make_torus_part("Rune_Band", "trim", (0, 0.46 * h, 0), w * 0.43, 0.025, 16, 6))
        scene.parts.append(make_tube_part("Ritual_Brew", "emissive", (0, 0.62 * h, 0), (0, 0.68 * h, 0), (w * 0.31, d * 0.31), (w * 0.31, d * 0.31), 14))
        scene.parts.append(make_sphere_part("Ember_Hearth", "emissive", (0, 0.08 * h, 0), (w * 0.22, 0.08 * h, d * 0.22), 10, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, 0.72 * h, 0.0)))

    elif aid == "prop_03":  # Gilded Merchant Stall
        scene.parts.append(make_chamfered_box_part("Counter_Base", "primary", (0, 0.20 * h, 0.08 * d), (w * 0.92, 0.40 * h, d * 0.64), 0.03))
        scene.parts.append(make_chamfered_box_part("Counter_Top", "trim", (0, 0.41 * h, 0.06 * d), (w * 0.96, 0.04 * h, d * 0.70), 0.02))
        for sx in (-1.0, 1.0):
            for sz in (-1.0, 1.0):
                scene.parts.append(make_tube_part(f"Post_{sx}_{sz}", "primary", (sx * w * 0.44, 0, sz * d * 0.38), (sx * w * 0.44, 0.84 * h, sz * d * 0.38), (0.07, 0.07), (0.06, 0.06), 8))
        stripes = 5
        sw = w / stripes
        for i in range(stripes):
            cx = -w * 0.5 + (i + 0.5) * sw
            role = "secondary" if i % 2 == 0 else "primary"
            scene.parts.append(make_chamfered_box_part(f"Awning_Stripe_{i}", role, (cx, 0.88 * h, 0.0), (sw * 0.98, 0.14 * h, d), 0.02, (0.22, 0.0, 0.0)))
        scene.parts.append(make_sphere_part("Shop_Lantern", "emissive", (-w * 0.34, 0.68 * h, -d * 0.36), (0.12, 0.18, 0.12), 10, 6))
        scene.parts.append(make_chamfered_box_part("Display_Crate", "secondary", (w * 0.24, 0.49 * h, 0.06 * d), (0.45, 0.22, 0.38), 0.02))
        scene.parts.append(make_tube_part("Brass_Scale", "trim", (-w * 0.20, 0.43 * h, 0.0), (-w * 0.20, 0.58 * h, 0.0), (0.02, 0.02), (0.015, 0.015), 8))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, 0.58 * h, 0.0)))

    elif aid == "prop_04":  # Pathway Amethyst Shrine
        scene.parts.append(make_tube_part("Step_Lower", "secondary", (0, 0, 0), (0, 0.08 * h, 0), (w * 0.50, d * 0.50), (w * 0.48, d * 0.48), 8))
        scene.parts.append(make_tube_part("Step_Upper", "secondary", (0, 0.08 * h, 0), (0, 0.15 * h, 0), (w * 0.36, d * 0.36), (w * 0.34, d * 0.34), 8))
        scene.parts.append(make_tube_part("Obelisk_Pillar", "primary", (0, 0.15 * h, 0), (0, 0.66 * h, 0), (w * 0.24, d * 0.24), (w * 0.16, d * 0.16), 8))
        scene.parts.append(make_torus_part("Sigil_Ring", "emissive", (0, 0.42 * h, 0), w * 0.25, 0.035, 16, 6))
        scene.parts.append(make_torus_part("Altar_Rune_Halo", "trim", (0, 0.17 * h, 0), w * 0.32, 0.025, 16, 6))
        for i in range(4):
            ang = i * TAU / 4.0 + math.pi * 0.25
            ca, sa = math.cos(ang), math.sin(ang)
            pts = [(ca * w * 0.16, 0.64 * h, sa * d * 0.16), (ca * w * 0.28, 0.78 * h, sa * d * 0.28), (ca * w * 0.10, 0.90 * h, sa * d * 0.10)]
            scene.parts.append(make_sweep_tube_part(f"Cradle_Claw_{i}", "trim", pts, [(0.06, 0.06), (0.05, 0.05), (0.025, 0.025)], 6))
            scene.parts.append(make_crystal_spire_part(f"Corner_Rune_Shard_{i}", "emissive", (ca * w * 0.40, 0.08 * h, sa * d * 0.40), (ca * w * 0.42, 0.26 * h, sa * d * 0.42), 0.08, 4))
        scene.parts.append(make_crystal_spire_part("Amethyst_Crystal", "emissive", (0, 0.70 * h, 0), (0, h, 0), w * 0.14, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, 0.84 * h, 0.0)))

    elif aid == "prop_05":  # Tinkertown Grand Gear-Spire
        scene.parts.append(make_tube_part("Tower_Foundation", "secondary", (0, 0, 0), (0, 0.18 * h, 0), (w * 0.50, d * 0.50), (w * 0.42, d * 0.42), 8))
        scene.parts.append(make_tube_part("Tower_Shaft", "primary", (0, 0.18 * h, 0), (0, 0.76 * h, 0), (w * 0.34, d * 0.34), (w * 0.22, d * 0.22), 12))
        scene.parts.append(make_torus_part("Gallery_Balcony", "trim", (0, 0.62 * h, 0), w * 0.36, 0.18, 18, 6))
        for i in range(6):
            ang = i * TAU / 6.0
            ca, sa = math.cos(ang), math.sin(ang)
            scene.parts.append(make_chamfered_box_part(f"Buttress_{i}", "secondary", (ca * w * 0.34, 0.28 * h, sa * d * 0.34), (0.55, 0.36 * h, 0.55), 0.04))
            scene.parts.append(make_tube_part(f"Steam_Pipe_{i}", "trim", (ca * w * 0.28, 0.18 * h, sa * d * 0.28), (ca * w * 0.22, 0.64 * h, sa * d * 0.22), (0.10, 0.10), (0.08, 0.08), 8))
        for i, (cx, cy, cz, ax) in enumerate(((0, 0.42 * h, 0, "y"), (-w * 0.32, 0.52 * h, 0, "x"), (w * 0.32, 0.52 * h, 0, "x"), (0, 0.52 * h, -d * 0.32, "z"))):
            scene.parts.append(make_gear_part(f"Gear_{i}", "trim", (cx, cy, cz), w * (0.44 if ax == "y" else 0.20), 0.2, 0.35, teeth=12, axis=ax))
        scene.parts.append(make_tube_part("Arcane_Condenser", "emissive", (0, 0.64 * h, 0), (0, 0.78 * h, 0), (w * 0.25, d * 0.25), (w * 0.25, d * 0.25), 14))
        scene.parts.append(make_lathe_part("Copper_Dome", "primary", [(0.76 * h, 0.24), (0.86 * h, 0.18), (0.91 * h, 0.05)], (0, 0, 0), 12, sx=w, sz=d))
        scene.parts.append(make_crystal_spire_part("Lightning_Spire", "emissive", (0, 0.89 * h, 0), (0, h, 0), w * 0.05, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, 0.74 * h, 0.0)))

    elif aid == "prop_08":  # Astral Waygate Portal Anchor
        scene.parts.append(make_chamfered_box_part("Dais_Lower", "secondary", (0, 0.05 * h, 0), (w, 0.10 * h, d), 0.04))
        scene.parts.append(make_chamfered_box_part("Dais_Upper", "secondary", (0, 0.12 * h, 0), (w * 0.82, 0.06 * h, d * 0.76), 0.03))
        arch_r = min(w * 0.42, h * 0.42)
        arch_y = 0.15 * h + arch_r
        scene.parts.append(make_torus_part("Portal_Arch", "primary", (0, arch_y, 0), arch_r, 0.32, 20, 8, TAU, (math.pi * 0.5, 0, 0)))
        scene.parts.append(make_torus_part("Gold_Rune_Ring", "trim", (0, arch_y, 0), arch_r * 0.86, 0.08, 20, 6, TAU, (math.pi * 0.5, 0, 0)))
        for i in range(8):
            ang = i * TAU / 8.0
            scene.parts.append(make_chamfered_box_part(f"Keystone_{i}", "trim", (math.cos(ang) * arch_r, arch_y + math.sin(ang) * arch_r, 0), (0.28, 0.28, d * 0.56), 0.03))
        scene.parts.append(make_tube_part("Vortex_Core", "emissive", (0, arch_y, -0.05), (0, arch_y, 0.05), (arch_r * 0.78, arch_r * 0.78), (arch_r * 0.78, arch_r * 0.78), 18))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, arch_y, 0.0)))

    elif aid == "prop_06":  # Victorian Clockwork Steam-Car
        r_w = 0.36
        for tag, sx in (("L", -1.0), ("R", 1.0)):
            for ax_tag, wz in (("F", -0.32 * d), ("R", 0.32 * d)):
                wx = sx * (w * 0.5 - 0.11)
                scene.parts.append(make_torus_part(f"Tire_{ax_tag}_{tag}", "primary", (wx, r_w, wz), r_w * 0.84, r_w * 0.18, 16, 8, TAU, (0, 0, math.pi * 0.5)))
                scene.parts.append(make_tube_part(f"Wheel_Hub_{ax_tag}_{tag}", "trim", (wx - 0.08, r_w, wz), (wx + 0.08, r_w, wz), (0.09, 0.09), (0.09, 0.09), 8))
                for sp in range(4):
                    ang = sp * math.pi / 4.0
                    dy, dz = math.cos(ang) * r_w * 0.74, math.sin(ang) * r_w * 0.74
                    scene.parts.append(make_tube_part(f"Spoke_{ax_tag}_{tag}_{sp}", "secondary", (wx, r_w - dy, wz - dz), (wx, r_w + dy, wz + dz), (0.022, 0.022), (0.022, 0.022), 6))
        scene.parts.append(make_chamfered_box_part("Chassis", "primary", (0, r_w + 0.08, 0), (w * 0.80, 0.24, d * 0.96), 0.03))
        for sx in (-1.0, 1.0):
            scene.parts.append(make_chamfered_box_part(f"Running_Board_{sx}", "trim", (sx * w * 0.42, r_w + 0.04, 0), (0.22, 0.08, d * 0.46), 0.015))
        scene.parts.append(make_tube_part("Steam_Boiler", "trim", (0, r_w + 0.38, -0.04 * d), (0, r_w + 0.38, -0.44 * d), (0.44, 0.40), (0.42, 0.38), 14))
        scene.parts.append(make_tube_part("Boiler_Stack", "primary", (0, r_w + 0.70, -0.34 * d), (0, h, -0.34 * d), (0.11, 0.11), (0.14, 0.14), 10))
        scene.parts.append(make_chamfered_box_part("Coach_Body", "secondary", (0, r_w + 0.46, 0.16 * d), (w * 0.78, 0.56, 0.40 * d), 0.03))
        scene.parts.append(make_chamfered_box_part("Cab_Roof", "primary", (0, h - 0.12, 0.18 * d), (w * 0.80, 0.12, 0.38 * d), 0.02))
        scene.parts.append(make_chamfered_box_part("Windshield", "glass", (0, r_w + 0.88, -0.02 * d), (w * 0.68, 0.46, 0.04), 0.005))
        scene.parts.append(make_chamfered_box_part("Rear_Trunk", "secondary", (0, r_w + 0.36, 0.40 * d), (w * 0.68, 0.36, 0.18 * d), 0.03))
        for sx in (-1.0, 1.0):
            scene.parts.append(make_tube_part(f"Lamp_Housing_{sx}", "trim", (sx * 0.46, r_w + 0.36, -0.42 * d), (sx * 0.46, r_w + 0.36, -0.49 * d), (0.11, 0.11), (0.13, 0.13), 10))
            scene.parts.append(make_sphere_part(f"Headlamp_{sx}", "emissive", (sx * 0.46, r_w + 0.36, -0.49 * d), (0.10, 0.10, 0.05), 8, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, h, -0.34 * d)))

    else:  # prop_07 Azure Coast Armed Galleon
        hull_stations = [
            (-0.46 * d, 0.04 * w, 0.18 * h, 0.05 * w, 0.24 * h),
            (-0.32 * d, 0.32 * w, 0.14 * h, 0.10 * w, 0.22 * h),
            (-0.10 * d, 0.48 * w, 0.13 * h, 0.16 * w, 0.22 * h),
            (0.16 * d, 0.46 * w, 0.14 * h, 0.18 * w, 0.23 * h),
            (0.42 * d, 0.34 * w, 0.18 * h, 0.16 * w, 0.28 * h),
        ]
        rings = []
        for z, hw, y_deck, y_keel, y_gun in hull_stations:
            rings.append(np.array([
                [0.0, 0.0, z],
                [hw * 0.65, y_keel * 0.45, z],
                [hw, y_deck, z],
                [hw * 0.96, y_gun, z],
                [-hw * 0.96, y_gun, z],
                [-hw, y_deck, z],
                [-hw * 0.65, y_keel * 0.45, z],
            ], dtype=np.float64))
        scene.parts.append(make_loft_part("Hull", "primary", rings, True, True, 38.0))
        scene.parts.append(make_chamfered_box_part("Main_Deck", "secondary", (0, 0.20 * h, 0.02 * d), (w * 0.72, 0.04 * h, d * 0.64), 0.03))
        scene.parts.append(make_chamfered_box_part("Quarterdeck_Cabin", "primary", (0, 0.32 * h, 0.34 * d), (w * 0.68, 0.14 * h, d * 0.26), 0.04))
        scene.parts.append(make_chamfered_box_part("Forecastle_Deck", "primary", (0, 0.28 * h, -0.32 * d), (w * 0.46, 0.08 * h, d * 0.18), 0.03))
        scene.parts.append(make_chamfered_box_part("Rudder_Blade", "trim", (0, 0.10 * h, 0.46 * d), (0.26, 0.16 * h, 1.10), 0.02))
        scene.parts.append(make_tube_part("Bowsprit", "secondary", (0, 0.24 * h, -0.34 * d), (0, 0.36 * h, -0.50 * d), (0.16, 0.16), (0.07, 0.07), 8))
        # Main & Fore Masts + Yardarms + Curved Billowing Lofted Canvas Sails + Crow's Nest
        for tag, mz, mh, sw, sh in (("Main", 0.04 * d, h, w * 0.96, h * 0.44), ("Fore", -0.22 * d, 0.84 * h, w * 0.76, h * 0.34)):
            scene.parts.append(make_tube_part(f"Mast_{tag}", "primary", (0, 0.20 * h, mz), (0, mh, mz), (0.24, 0.24), (0.11, 0.11), 10))
            scene.parts.append(make_tube_part(f"Yard_{tag}", "trim", (-sw * 0.5, mh * 0.78, mz - 0.15), (sw * 0.5, mh * 0.78, mz - 0.15), (0.09, 0.09), (0.09, 0.09), 8))
            scene.parts.append(make_tube_part(f"Crows_Nest_{tag}", "trim", (0, mh * 0.82, mz), (0, mh * 0.88, mz), (0.48, 0.48), (0.58, 0.58), 10))
            # Billowing 3D curved canvas sail
            sail_rings = []
            for ri in range(5):
                vt = ri / 4.0
                sy = mh * (0.34 + 0.44 * vt)
                belly = -math.sin(vt * math.pi) * 0.95
                hw_s = sw * (0.48 - 0.05 * vt)
                sail_rings.append(np.array([
                    [-hw_s, sy, mz - 0.22 + belly * 0.55],
                    [0.0, sy, mz - 0.26 + belly],
                    [hw_s, sy, mz - 0.22 + belly * 0.55],
                    [hw_s, sy, mz - 0.12 + belly * 0.55],
                    [0.0, sy, mz - 0.16 + belly],
                    [-hw_s, sy, mz - 0.12 + belly * 0.55],
                ], dtype=np.float64))
            scene.parts.append(make_loft_part(f"Sail_{tag}", "secondary", sail_rings, True, True, 45.0))
        for sx in (-1.0, 1.0):
            for ci in range(4):
                cz = (-0.14 + ci * 0.10) * d
                scene.parts.append(make_tube_part(f"Cannon_{sx}_{ci}", "trim", (sx * w * 0.36, 0.23 * h, cz), (sx * w * 0.50, 0.23 * h, cz), (0.11, 0.11), (0.08, 0.08), 8))
            scene.parts.append(make_sphere_part(f"Stern_Lantern_{sx}", "emissive", (sx * w * 0.22, 0.42 * h, 0.46 * d), (0.20, 0.28, 0.20), 8, 6))
        scene.sockets.append(SocketNode("VFX_Origin", (0.0, 0.42 * h, 0.46 * d)))

    fit_scene_to_dimensions(scene, (w, h, d), grounded=True)
    enforce_lod_budget(scene, int(spec.get("lod0_tris", 4000)))
    return scene


# ---------------------------------------------------------------------------
# Armor (14) & Attire (8) Humanoid Layered Builders + 52-Bone Rig
# ---------------------------------------------------------------------------

def _humanoid_bones(h: float) -> list[BoneSpec]:
    specs: list[tuple[str, str | None, tuple[float, float, float]]] = [
        ("Root", None, (0.0, 0.0, 0.0)),
        ("Pelvis", "Root", (0.0, 0.49 * h, 0.0)),
        ("Spine_Lower", "Pelvis", (0.0, 0.56 * h, 0.0)),
        ("Spine_Middle", "Spine_Lower", (0.0, 0.64 * h, 0.0)),
        ("Spine_Upper", "Spine_Middle", (0.0, 0.72 * h, 0.0)),
        ("Chest", "Spine_Upper", (0.0, 0.78 * h, 0.0)),
        ("Neck", "Chest", (0.0, 0.84 * h, 0.0)),
        ("Head", "Neck", (0.0, 0.91 * h, 0.0)),
        ("Jaw", "Head", (0.0, 0.88 * h, -0.05)),
    ]
    for side, sx in (("L", -1.0), ("R", 1.0)):
        specs.extend([
            (f"Clavicle_{side}", "Chest", (sx * 0.10, 0.80 * h, 0.0)),
            (f"UpperArm_{side}", f"Clavicle_{side}", (sx * 0.28, 0.77 * h, 0.0)),
            (f"Forearm_{side}", f"UpperArm_{side}", (sx * 0.34, 0.61 * h, 0.0)),
            (f"Hand_{side}", f"Forearm_{side}", (sx * 0.36, 0.46 * h, -0.04)),
            (f"Thumb_{side}", f"Hand_{side}", (sx * 0.35, 0.44 * h, -0.08)),
            (f"Thigh_{side}", "Pelvis", (sx * 0.14, 0.48 * h, 0.0)),
            (f"Shin_{side}", f"Thigh_{side}", (sx * 0.14, 0.27 * h, 0.0)),
            (f"Foot_{side}", f"Shin_{side}", (sx * 0.14, 0.06 * h, 0.0)),
            (f"Toe_{side}", f"Foot_{side}", (sx * 0.14, 0.02 * h, -0.14)),
        ])
    specs.extend([
        ("Hem_Front", "Pelvis", (0.0, 0.34 * h, -0.14)),
        ("Hem_Back", "Pelvis", (0.0, 0.34 * h, 0.16)),
        ("Hem_L", "Pelvis", (-0.20, 0.34 * h, 0.0)),
        ("Hem_R", "Pelvis", (0.20, 0.34 * h, 0.0)),
        ("Robe_Front", "Pelvis", (0.0, 0.42 * h, -0.12)),
        ("Robe_Back", "Pelvis", (0.0, 0.42 * h, 0.14)),
        ("Weapon_R", "Hand_R", (0.36, 0.46 * h, -0.06)),
        ("Weapon_L", "Hand_L", (-0.36, 0.46 * h, -0.06)),
        ("Headgear", "Head", (0.0, 0.94 * h, 0.0)),
        ("Chest_Armor", "Chest", (0.0, 0.72 * h, -0.04)),
        ("Glove_L", "Hand_L", (-0.36, 0.46 * h, -0.04)),
        ("Glove_R", "Hand_R", (0.36, 0.46 * h, -0.04)),
    ])
    while len(specs) < 52:
        specs.append((f"Aux_{len(specs):02d}", "Root", (0.0, 0.50 * h, 0.0)))
    return [BoneSpec(n, p, pos) for n, p, pos in specs]


def _superellipse_ring(y: float, rx: float, rz: float, p: float = 2.6, segs: int = 16, front_flat: float = 0.0) -> np.ndarray:
    exp_p = 2.0 / max(1.0, p)
    pts = []
    for s in range(segs):
        th = (s / segs) * TAU
        ca, sa = math.cos(th), math.sin(th)
        sx = math.copysign(abs(ca) ** exp_p, ca) * rx
        sz = math.copysign(abs(sa) ** exp_p, sa) * rz
        if sa < 0.0 and front_flat > 0.0:
            sz = sz * (1.0 - 0.20 * front_flat * (abs(sa) ** 1.6))
        pts.append([sx, y, sz])
    return np.asarray(pts, dtype=np.float64)


def build_humanoid_scene(spec: dict[str, Any]) -> SceneAsset:
    scene = SceneAsset(spec["id"], spec, materials=build_scene_materials(spec))
    w, h, d = parse_dimensions(spec["dimensions_m"])
    cat = str(spec["category"])
    subcat = str(spec.get("subcategory", ""))
    name_l = str(spec["name"]).lower()
    is_armor = cat == "armor"
    is_heavy = is_armor and ("heavy" in subcat.lower() or "steampunk" in subcat.lower() or "medium" in subcat.lower())
    is_exotic = is_armor and ("exotic" in subcat.lower() or "mythic" in subcat.lower())
    is_robe = (not is_armor) and any(k in name_l for k in ("agbada", "babban", "kanzu", "scholar"))

    scene.rig_name = "Humanoid_52Bone_Rig"
    scene.bones = _humanoid_bones(h)

    # 1. Core Torso + Planar Superellipse Pectoral / Breastplate + Gorget Collar + Lapels
    torso_rings = [
        _superellipse_ring(0.50 * h, 0.165 * w, 0.25 * d, 2.4, 16),
        _superellipse_ring(0.60 * h, 0.185 * w, 0.27 * d, 2.8, 16, 0.35),
        _superellipse_ring(0.71 * h, 0.225 * w, 0.30 * d, 3.6, 16, 0.72),
        _superellipse_ring(0.79 * h, 0.240 * w, 0.31 * d, 3.6, 16, 0.78),
        _superellipse_ring(0.84 * h, 0.155 * w, 0.23 * d, 2.3, 16),
    ]
    scene.parts.append(make_loft_part("Torso", "primary", torso_rings, True, True, 55.0, "Chest"))
    scene.parts.append(make_chamfered_box_part("Chest_Plate" if is_armor else "Under_Tunic", "primary" if is_armor else "secondary", (0, 0.70 * h, -0.14 * d), (0.38 * w, 0.19 * h, 0.28 * d), 0.015, bone_name="Chest_Armor"))
    if is_armor:
        scene.parts.append(make_chamfered_box_part("Sternal_Keel", "trim", (0, 0.70 * h, -0.28 * d), (0.055 * w, 0.18 * h, 0.08 * d), 0.008, bone_name="Chest_Armor"))
    scene.parts.append(make_tube_part("Gorget_Collar", "trim" if is_armor else "secondary", (0, 0.82 * h, 0), (0, 0.87 * h, 0), (0.115 * w, 0.22 * d), (0.130 * w, 0.24 * d), 14, bone_name="Neck"))

    for tag, sx in (("L", -1.0), ("R", 1.0)):
        scene.parts.append(make_chamfered_box_part(f"Coat_Lapel_{tag}", "secondary" if is_armor else "primary", (sx * 0.10 * w, 0.70 * h, -0.24 * d), (0.075 * w, 0.21 * h, 0.08 * d), 0.008, (0, 0, -sx * 0.20), "Chest"))
        scene.parts.append(make_chamfered_box_part(f"Lapel_Trim_{tag}", "trim", (sx * 0.08 * w, 0.70 * h, -0.27 * d), (0.022 * w, 0.20 * h, 0.04 * d), 0.004, (0, 0, -sx * 0.20), "Chest"))

    # 2. Headgear / Helm Silhouette (reaches exact Y=h=1.82 / 1.80)
    if is_armor:
        scene.parts.append(make_sphere_part("Helm_Crown", "primary", (0, 0.94 * h, 0), (0.105 * w, 0.060 * h, 0.22 * d), 12, 8, "Headgear"))
        scene.parts.append(make_chamfered_box_part("Helm_Visor", "trim", (0, 0.92 * h, -0.18 * d), (0.14 * w, 0.045 * h, 0.14 * d), 0.006, bone_name="Headgear"))
        if is_exotic or "oni" in name_l or "dragon" in name_l or "archon" in name_l:
            for tag, sx in (("L", -1.0), ("R", 1.0)):
                scene.parts.append(make_crystal_spire_part(f"Helm_Crest_{tag}", "trim", (sx * 0.08 * w, 0.95 * h, 0), (sx * 0.16 * w, h, -0.04), 0.024, 4, "Headgear"))
    else:
        # Cultural Headgear (Fila / Top Hat / Scholar Crown) reaching Y=h
        if "trenchcoat" in name_l:
            scene.parts.append(make_tube_part("TopHat_Brim", "primary", (0, 0.92 * h, 0), (0, 0.935 * h, 0), (0.16 * w, 0.34 * d), (0.16 * w, 0.34 * d), 14, bone_name="Headgear"))
            scene.parts.append(make_tube_part("TopHat_Crown", "primary", (0, 0.93 * h, 0), (0, h, 0), (0.105 * w, 0.22 * d), (0.115 * w, 0.24 * d), 14, bone_name="Headgear"))
            scene.parts.append(make_tube_part("TopHat_Band", "trim", (0, 0.935 * h, 0), (0, 0.955 * h, 0), (0.112 * w, 0.23 * d), (0.112 * w, 0.23 * d), 14, bone_name="Headgear"))
        else:
            scene.parts.append(make_tube_part("Cultural_Cap", "trim", (0, 0.92 * h, 0), (0, h, 0), (0.115 * w, 0.24 * d), (0.105 * w, 0.22 * d), 12, bone_name="Headgear"))

    # 3. Layered Pauldrons (spanning exact width W) + Steampunk Pack / Flowing Cloak
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        pw = (0.22 if is_robe else (0.20 if is_heavy else 0.17)) * w
        pd = (0.56 if is_robe else 0.46) * d
        scene.parts.append(make_chamfered_box_part(f"Pauldron_Upper_{tag}", "primary" if is_armor else "secondary", (sx * 0.30 * w, 0.79 * h, 0), (pw, 0.062 * h, pd), 0.012, (0, 0, -sx * 0.22), f"UpperArm_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"Pauldron_Lower_{tag}", "secondary" if is_armor else "primary", (sx * 0.36 * w, 0.745 * h, 0), (pw * 0.92, 0.052 * h, pd * 0.92), 0.010, (0, 0, -sx * 0.32), f"UpperArm_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"Pauldron_Rim_{tag}", "trim", (sx * 0.44 * w, 0.72 * h, 0), (0.12 * w, 0.022 * h, pd * 0.96), 0.005, (0, 0, -sx * 0.32), f"UpperArm_{tag}"))

    if "steampunk" in subcat.lower():
        scene.parts.append(make_chamfered_box_part("Steam_Pack", "secondary", (0, 0.69 * h, 0.34 * d), (0.26 * w, 0.18 * h, 0.32 * d), 0.02, bone_name="Chest"))
        for tag, sx in (("L", -1.0), ("R", 1.0)):
            scene.parts.append(make_tube_part(f"Steam_Valve_{tag}", "trim", (sx * 0.09 * w, 0.68 * h, 0.40 * d), (sx * 0.09 * w, 0.84 * h, 0.40 * d), (0.030, 0.030), (0.026, 0.026), 8, bone_name="Chest"))

    # 4. Belt, Sash & Skirt / Tassets / Flowing Rear Mantle (reaches +0.50*d back)
    scene.parts.append(make_chamfered_box_part("Belt", "secondary", (0, 0.56 * h, 0), (0.40 * w, 0.05 * h, 0.56 * d), 0.008, bone_name="Pelvis"))
    scene.parts.append(make_chamfered_box_part("Belt_Buckle", "trim", (0, 0.56 * h, -0.29 * d), (0.08 * w, 0.055 * h, 0.08 * d), 0.006, bone_name="Pelvis"))
    scene.parts.append(make_chamfered_box_part("Sash_Diagonal", "trim", (0, 0.68 * h, -0.02 * d), (0.065 * w, 0.28 * h, 0.56 * d), 0.006, (0, 0, 0.68), "Spine_Middle"))
    skirt_h = h * (0.34 if is_robe else (0.27 if not is_heavy else 0.19))
    skirt_y = h * (0.41 if is_robe else (0.44 if not is_heavy else 0.48))
    scene.parts.append(make_chamfered_box_part("Coat_Skirt_Back", "primary", (0, skirt_y, 0.28 * d), (0.42 * w, skirt_h, 0.22 * d), 0.012, (0.28, 0, 0), "Hem_Back"))
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        scene.parts.append(make_chamfered_box_part(f"Tasset_Skirt_{tag}", "secondary" if is_heavy else "primary", (sx * 0.20 * w, skirt_y + 0.02 * h, 0.02), (0.14 * w, skirt_h * 0.86, 0.36 * d), 0.010, (0, 0, sx * 0.14), f"Hem_{tag}"))

    # 5. Articulated Arms, Gauntlets/Cuffs, Legs, Knee Cops & Grounded Boots (Y=0.0, toe reaches -0.50*d)
    for tag, sx in (("L", -1.0), ("R", 1.0)):
        scene.parts.append(make_tube_part(f"UpperArm_{tag}", "primary", (sx * 0.30 * w, 0.73 * h, 0), (sx * 0.32 * w, 0.59 * h, 0), (0.068 * w, 0.14 * d), (0.058 * w, 0.12 * d), 10, bone_name=f"UpperArm_{tag}"))
        scene.parts.append(make_tube_part(f"Forearm_Gauntlet_{tag}", "secondary" if is_armor else "primary", (sx * 0.32 * w, 0.59 * h, 0), (sx * 0.33 * w, 0.45 * h, -0.05 * d), (0.056 * w, 0.12 * d), (0.066 * w, 0.14 * d), 10, bone_name=f"Forearm_{tag}"))
        scene.parts.append(make_tube_part(f"Cuff_Lip_{tag}", "trim", (sx * 0.33 * w, 0.46 * h, -0.04 * d), (sx * 0.33 * w, 0.44 * h, -0.06 * d), (0.072 * w, 0.15 * d), (0.072 * w, 0.15 * d), 10, bone_name=f"Glove_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"Glove_{tag}", "secondary", (sx * 0.33 * w, 0.41 * h, -0.08 * d), (0.068 * w, 0.055 * h, 0.14 * d), 0.008, bone_name=f"Glove_{tag}"))

        scene.parts.append(make_tube_part(f"Thigh_{tag}", "secondary", (sx * 0.145 * w, 0.48 * h, 0), (sx * 0.145 * w, 0.28 * h, 0), (0.088 * w, 0.18 * d), (0.068 * w, 0.14 * d), 10, bone_name=f"Thigh_{tag}"))
        scene.parts.append(make_tube_part(f"Greave_{tag}", "primary" if is_armor else "secondary", (sx * 0.145 * w, 0.28 * h, 0), (sx * 0.145 * w, 0.08 * h, 0.01), (0.072 * w, 0.15 * d), (0.054 * w, 0.12 * d), 10, bone_name=f"Shin_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"KneeCop_{tag}", "trim", (sx * 0.145 * w, 0.285 * h, -0.09 * d), (0.105 * w, 0.048 * h, 0.20 * d), 0.008, bone_name=f"Shin_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"Boot_{tag}", "secondary", (sx * 0.145 * w, 0.05 * h, -0.18 * d), (0.125 * w, 0.060 * h, 0.56 * d), 0.010, bone_name=f"Foot_{tag}"))
        scene.parts.append(make_chamfered_box_part(f"BootSole_{tag}", "trim" if is_armor else "secondary", (sx * 0.145 * w, 0.012 * h, -0.18 * d), (0.132 * w, 0.024 * h, 0.58 * d), 0.005, bone_name=f"Foot_{tag}"))

    fit_scene_to_dimensions(scene, (w, h, d), grounded=True)
    enforce_lod_budget(scene, int(spec.get("lod0_tris", 7000)))
    return scene


def _sync_emissive_material(scene: SceneAsset) -> None:
    """Ensure any scene containing emissive mesh parts has active non-zero emission matching spec."""
    has_emissive_part = any(p.material_role == "emissive" for p in scene.parts)
    em_mat = scene.materials.get("emissive")
    if em_mat is None:
        return
    spec = scene.spec
    spec_energy = float(spec.get("emission_energy", 0.0))
    if has_emissive_part or spec_energy > 0.0:
        raw_em = str(spec.get("emission_hex") or spec.get("accent_hex") or spec.get("trim_hex") or "#FFB84D")
        em_mat.base_color = hex_rgba(raw_em, 1.0)
        em_mat.emissive_color = hex_rgb_raw(raw_em)
        em_mat.emissive_strength = spec_energy if spec_energy > 0.0 else max(em_mat.emissive_strength, 1.6)


def build_pure_scene(spec: dict[str, Any]) -> SceneAsset:
    category = str(spec["category"])
    if category in ("weapons", "ammo", "hooks"):
        scene = build_weapon_scene(spec)
    elif category == "items":
        scene = build_item_scene(spec)
    elif category in ("stations", "vehicles"):
        scene = build_station_or_vehicle_scene(spec)
    elif category in ("armor", "attire"):
        scene = build_humanoid_scene(spec)
    else:
        raise ValueError(f"Unsupported pure-Python category: {category}")
    _sync_emissive_material(scene)
    return scene


# ---------------------------------------------------------------------------
# Pure-Python glTF 2.0 Binary (.glb) Writer (numpy + struct)
# ---------------------------------------------------------------------------

def _pad4(data: bytes, pad_byte: bytes = b"\x00") -> bytes:
    rem = len(data) % 4
    if rem:
        return data + pad_byte * (4 - rem)
    return data


def write_glb(scene: SceneAsset, output_path: str) -> None:
    buf = bytearray()
    buffer_views: list[dict[str, Any]] = []
    accessors: list[dict[str, Any]] = []
    materials: list[dict[str, Any]] = []
    meshes: list[dict[str, Any]] = []
    nodes: list[dict[str, Any]] = []
    skins: list[dict[str, Any]] = []
    animations: list[dict[str, Any]] = []
    root_node_indices: list[int] = []

    def append_buffer_view(raw: bytes, target: int | None = None) -> int:
        while len(buf) % 4 != 0:
            buf.append(0)
        offset = len(buf)
        buf.extend(raw)
        bv: dict[str, Any] = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw)}
        if target is not None:
            bv["target"] = target
        while len(buf) % 4 != 0:
            buf.append(0)
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    def add_accessor(
        arr: np.ndarray,
        component_type: int,
        acc_type: str,
        target: int | None = None,
        with_minmax: bool = False,
    ) -> int:
        raw = arr.tobytes()
        bv_idx = append_buffer_view(raw, target=target)
        acc: dict[str, Any] = {
            "bufferView": bv_idx,
            "byteOffset": 0,
            "componentType": component_type,
            "count": int(arr.shape[0]),
            "type": acc_type,
        }
        if with_minmax:
            if arr.ndim == 1:
                acc["min"] = [float(arr.min())]
                acc["max"] = [float(arr.max())]
            else:
                amin = arr.min(axis=0).tolist()
                amax = arr.max(axis=0).tolist()
                acc["min"] = [float(x) for x in amin]
                acc["max"] = [float(x) for x in amax]
        idx = len(accessors)
        accessors.append(acc)
        return idx

    # 1. Emit Materials (only those actually referenced by parts)
    used_roles = {p.material_role for p in scene.parts}
    role_to_mat_idx: dict[str, int] = {}
    used_extensions: set[str] = set()
    for role, mat in scene.materials.items():
        if role not in used_roles:
            continue
        m_dict: dict[str, Any] = {
            "name": mat.name,
            "pbrMetallicRoughness": {
                "baseColorFactor": [round(c, 6) for c in mat.base_color],
                "metallicFactor": round(mat.metallic, 4),
                "roughnessFactor": round(mat.roughness, 4),
            },
        }
        if mat.alpha_mode != "OPAQUE":
            m_dict["alphaMode"] = mat.alpha_mode
        if mat.double_sided:
            m_dict["doubleSided"] = True
        if mat.emissive_strength > 0.0:
            m_dict["emissiveFactor"] = [round(c, 6) for c in mat.emissive_color]
            m_dict["extensions"] = {
                "KHR_materials_emissive_strength": {
                    "emissiveStrength": round(mat.emissive_strength, 4)
                }
            }
            used_extensions.add("KHR_materials_emissive_strength")
        role_to_mat_idx[role] = len(materials)
        materials.append(m_dict)

    # 2. Optional Skeleton & Skin (for Armor & Attire)
    bone_name_to_joint_idx: dict[str, int] = {}
    skin_idx: int | None = None
    if scene.bones and scene.rig_name:
        bone_name_to_node: dict[str, int] = {}
        bone_by_name = {b.name: b for b in scene.bones}
        children_by_parent: dict[str | None, list[BoneSpec]] = {}
        for b in scene.bones:
            children_by_parent.setdefault(b.parent, []).append(b)

        # Allocate bone node indices first
        for b in scene.bones:
            bone_name_to_node[b.name] = len(nodes)
            nodes.append({"name": b.name})

        for b in scene.bones:
            ni = bone_name_to_node[b.name]
            if b.parent and b.parent in bone_name_to_node:
                p_head = bone_by_name[b.parent].head
                rel = [
                    round(b.head[0] - p_head[0], 6),
                    round(b.head[1] - p_head[1], 6),
                    round(b.head[2] - p_head[2], 6),
                ]
            else:
                rel = [round(b.head[0], 6), round(b.head[1], 6), round(b.head[2], 6)]
            if any(abs(v) > 1e-6 for v in rel):
                nodes[ni]["translation"] = rel
            kids = children_by_parent.get(b.name, [])
            if kids:
                nodes[ni]["children"] = [bone_name_to_node[k.name] for k in kids]

        rig_node_idx = len(nodes)
        root_bone = bone_name_to_node[scene.bones[0].name]
        nodes.append({"name": scene.rig_name, "children": [root_bone]})
        root_node_indices.append(rig_node_idx)

        joint_node_indices = [bone_name_to_node[b.name] for b in scene.bones]
        for ji, b in enumerate(scene.bones):
            bone_name_to_joint_idx[b.name] = ji

        inv_mats = np.zeros((len(scene.bones), 4, 4), dtype=np.float32)
        for ji, b in enumerate(scene.bones):
            m = np.eye(4, dtype=np.float32)
            m[0, 3] = -float(b.head[0])
            m[1, 3] = -float(b.head[1])
            m[2, 3] = -float(b.head[2])
            # glTF stores MAT4 in column-major order
            inv_mats[ji] = m.T
        ibm_acc = add_accessor(inv_mats.reshape((-1, 4, 4)), 5126, "MAT4")
        skin_idx = len(skins)
        skins.append({
            "name": scene.rig_name,
            "inverseBindMatrices": ibm_acc,
            "joints": joint_node_indices,
            "skeleton": root_bone,
        })

        # 3 Animation tracks: Idle_loop, Walk_loop, Attack_01 (t=0 is exact bind pose)
        for anim_name, amp in (("Idle_loop", 0.025), ("Walk_loop", 0.12), ("Attack_01", 0.28)):
            times = np.array([0.0, 0.25, 0.50, 0.75, 1.0], dtype=np.float32)
            t_acc = add_accessor(times, 5126, "SCALAR", with_minmax=True)
            channels: list[dict[str, Any]] = []
            samplers: list[dict[str, Any]] = []
            for anim_bone, phase_sign in (
                ("Chest", 1.0),
                ("UpperArm_L", 1.0),
                ("UpperArm_R", -1.0),
                ("Thigh_L", -1.0),
                ("Thigh_R", 1.0),
            ):
                if anim_bone not in bone_name_to_node:
                    continue
                quats = np.array([
                    _euler_to_quat(0.0, 0.0, 0.0),
                    _euler_to_quat(amp * phase_sign, 0.0, 0.0),
                    _euler_to_quat(0.0, 0.0, 0.0),
                    _euler_to_quat(-amp * phase_sign, 0.0, 0.0),
                    _euler_to_quat(0.0, 0.0, 0.0),
                ], dtype=np.float32)
                q_acc = add_accessor(quats, 5126, "VEC4")
                s_idx = len(samplers)
                samplers.append({"input": t_acc, "interpolation": "LINEAR", "output": q_acc})
                channels.append({
                    "sampler": s_idx,
                    "target": {"node": bone_name_to_node[anim_bone], "path": "rotation"},
                })
            animations.append({"name": anim_name, "channels": channels, "samplers": samplers})

    # 3. Emit Mesh Parts
    for part in scene.parts:
        pos, norm, uv, tris = _split_normals_and_clean(
            part.vertices, part.triangles, part.uvs, part.smooth_angle_deg
        )
        if len(pos) == 0 or len(tris) == 0:
            continue
        pos_acc = add_accessor(pos, 5126, "VEC3", target=34962, with_minmax=True)
        norm_acc = add_accessor(norm, 5126, "VEC3", target=34962)
        uv_acc = add_accessor(uv, 5126, "VEC2", target=34962)

        flat_idx = tris.reshape((-1,))
        if len(pos) < 65535:
            idx_acc = add_accessor(flat_idx.astype(np.uint16), 5123, "SCALAR", target=34963)
        else:
            idx_acc = add_accessor(flat_idx.astype(np.uint32), 5125, "SCALAR", target=34963)

        attrs: dict[str, int] = {
            "POSITION": pos_acc,
            "NORMAL": norm_acc,
            "TEXCOORD_0": uv_acc,
        }

        use_skin = skin_idx is not None and not part.is_collision_proxy and part.bone_name in bone_name_to_joint_idx
        if use_skin:
            ji = bone_name_to_joint_idx[part.bone_name]
            v_cnt = len(pos)
            joints_arr = np.zeros((v_cnt, 4), dtype=np.uint8)
            joints_arr[:, 0] = ji
            weights_arr = np.zeros((v_cnt, 4), dtype=np.float32)
            weights_arr[:, 0] = 1.0
            attrs["JOINTS_0"] = add_accessor(joints_arr, 5121, "VEC4", target=34962)
            attrs["WEIGHTS_0"] = add_accessor(weights_arr, 5126, "VEC4", target=34962)

        mesh_idx = len(meshes)
        meshes.append({
            "name": part.name,
            "primitives": [{
                "attributes": attrs,
                "indices": idx_acc,
                "material": role_to_mat_idx[part.material_role],
                "mode": 4,
            }],
        })
        node_dict: dict[str, Any] = {"name": part.name, "mesh": mesh_idx}
        if use_skin and skin_idx is not None:
            node_dict["skin"] = skin_idx
        node_idx = len(nodes)
        nodes.append(node_dict)
        root_node_indices.append(node_idx)

    # 4. Emit Named Empty Socket Nodes
    seen_sockets: set[str] = set()
    for sock in scene.sockets:
        if sock.name in seen_sockets:
            continue
        seen_sockets.add(sock.name)
        s_node: dict[str, Any] = {"name": sock.name}
        if any(abs(v) > 1e-6 for v in sock.position):
            s_node["translation"] = [round(float(v), 6) for v in sock.position]
        s_idx = len(nodes)
        nodes.append(s_node)
        root_node_indices.append(s_idx)

    gltf: dict[str, Any] = {
        "asset": {
            "version": "2.0",
            "generator": "Legends of Taros Pure-Python GLB Pipeline",
        },
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": root_node_indices}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(buf)}],
    }
    if skins:
        gltf["skins"] = skins
    if animations:
        gltf["animations"] = animations
    if used_extensions:
        gltf["extensionsUsed"] = sorted(used_extensions)

    json_bytes = _pad4(json.dumps(gltf, separators=(",", ":"), ensure_ascii=True).encode("utf-8"), b" ")
    bin_bytes = _pad4(bytes(buf), b"\x00")
    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)

    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total_len))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_bytes), 0x004E4942))
        f.write(bin_bytes)


# ---------------------------------------------------------------------------
# Blender 4.x (bpy) Fallback / Bridge
# ---------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.armatures,
        bpy.data.actions,
        bpy.data.materials,
        bpy.data.cameras,
        bpy.data.lights,
    ):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def make_material(name: str, spec: dict[str, Any], role: str = "primary") -> Any:
    material = bpy.data.materials.new(name=name)
    material.use_nodes = True
    color_rgba = hex_rgba(spec.get(f"{role}_hex", spec.get("primary_hex", "#FFFFFF")))
    material.diffuse_color = color_rgba
    nodes = material.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = color_rgba
    principled.inputs["Metallic"].default_value = float(spec.get("metallic", 0.0))
    principled.inputs["Roughness"].default_value = float(spec.get("roughness", 0.5))
    emission_hex = spec.get("emission_hex", spec.get("eye_hex", "#000000"))
    emission_energy = float(spec.get("emission_energy", spec.get("eye_emission_energy", 0.0)))
    if emission_energy > 0.0:
        principled.inputs["Emission Color"].default_value = hex_rgba(emission_hex)
        principled.inputs["Emission Strength"].default_value = emission_energy
    material.blend_method = "BLEND" if spec.get("is_refractive_glass", False) else "OPAQUE"
    material.use_screen_refraction = spec.get("is_refractive_glass", False)
    material.show_transparent_back = not spec.get("is_refractive_glass", False)
    material.use_backface_culling = not spec.get("is_refractive_glass", False)
    material["godot_normal_texture"] = f"res://assets/textures/{str(spec.get('material_profile', 'generic')).lower()}_normal.png"
    material["godot_orm_texture"] = f"res://assets/textures/{str(spec.get('material_profile', 'generic')).lower()}_orm.png"
    return material


def add_bevel(obj: Any, width: float = 0.035, segments: int = 2) -> Any:
    modifier = obj.modifiers.new(name="Bevel", type="BEVEL")
    modifier.width = width
    modifier.segments = segments
    modifier.affect = "EDGES"
    modifier.limit_method = "ANGLE"
    modifier.angle_limit = math.radians(30.0)
    return modifier


def add_cube(name: str, location: tuple[float, float, float], scale: tuple[float, float, float], material: Any, bevel: float = 0.035) -> Any:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    add_bevel(obj, bevel)
    return obj


def add_cylinder(name: str, location: tuple[float, float, float], radius: float, depth: float, material: Any, vertices: int = 16, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> Any:
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    if material:
        obj.data.materials.append(material)
    add_bevel(obj, min(0.025, radius * 0.18))
    return obj


def add_uv_sphere(name: str, location: tuple[float, float, float], scale: tuple[float, float, float], material: Any, segments: int = 16, rings: int = 8) -> Any:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    return obj


def add_empty(name: str, location: tuple[float, float, float], parent: Any = None) -> Any:
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=location)
    obj = bpy.context.object
    obj.name = name
    obj.empty_display_size = 0.06
    if parent:
        obj.parent = parent
    return obj


def make_armature(name: str, bones: list[BoneSpec] | list[str]) -> Any:
    bpy.ops.object.armature_add(enter_editmode=True)
    armature = bpy.context.object
    armature.name = name
    armature.data.name = name + "_Rig"
    edit_bones = armature.data.edit_bones
    if bones and isinstance(bones[0], BoneSpec):
        bone_specs: list[BoneSpec] = bones  # type: ignore[assignment]
        created: dict[str, Any] = {}
        first = bone_specs[0]
        root = edit_bones[0]
        root.name = first.name
        h0 = _gltf_yup_to_blender(first.head)
        root.head = h0
        root.tail = (h0[0], h0[1], h0[2] + 0.08)
        created[first.name] = root
        for bspec in bone_specs[1:]:
            eb = edit_bones.new(bspec.name)
            hb = _gltf_yup_to_blender(bspec.head)
            eb.head = hb
            eb.tail = (hb[0], hb[1], hb[2] + 0.08)
            created[bspec.name] = eb
        for bspec in bone_specs[1:]:
            if bspec.parent and bspec.parent in created:
                created[bspec.name].parent = created[bspec.parent]
    else:
        bone_names: list[str] = bones  # type: ignore[assignment]
        root = edit_bones[0]
        root.name = bone_names[0]
        root.head = (0.0, 0.0, 0.0)
        root.tail = (0.0, 0.0, 0.18)
        for index, bone_name in enumerate(bone_names[1:], start=1):
            bone = edit_bones.new(bone_name)
            bone.head = (0.0, 0.0, 0.15 + index * 0.015)
            bone.tail = (0.0, 0.0, 0.20 + index * 0.015)
            bone.parent = root
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def create_creature_rig(archetype: str) -> Any:
    skeletons = {
        "quadruped": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck", "Head", "Jaw", "Leg_FL_01", "Leg_FL_02", "Leg_FL_03", "Leg_FR_01", "Leg_FR_02", "Leg_FR_03", "Leg_BL_01", "Leg_BL_02", "Leg_BL_03", "Leg_BR_01", "Leg_BR_02", "Leg_BR_03", "Tail_01", "Tail_02"],
        "raptor": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Neck", "Head", "Jaw", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Tail_01", "Tail_02", "Tail_03", "Claw_R"],
        "arachnid": ["Root", "Thorax", "Abdomen", "Head", "Mandible_L", "Mandible_R", "Claw_L", "Claw_R", "Leg_L1_01", "Leg_L1_02", "Leg_L2_01", "Leg_L2_02", "Leg_L3_01", "Leg_L3_02", "Leg_L4_01", "Leg_L4_02", "Leg_R1_01", "Leg_R1_02", "Leg_R2_01", "Leg_R2_02", "Leg_R3_01", "Leg_R3_02", "Leg_R4_01", "Leg_R4_02", "Stinger_01", "Stinger_02"],
        "wyvern": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Neck_01", "Neck_02", "Head", "Jaw", "Wing_L_01", "Wing_L_02", "Wing_L_03", "Wing_L_04", "Wing_R_01", "Wing_R_02", "Wing_R_03", "Wing_R_04", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Tail_01", "Tail_02", "Tail_03", "VFX_Origin"],
        "serpent": ["Root", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Spine_05", "Spine_06", "Spine_07", "Spine_08", "Spine_09", "Spine_10", "Spine_11", "Spine_12", "Spine_13", "Spine_14", "Neck", "Head", "Jaw"],
        "titan": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Chest", "Neck", "Head", "Jaw", "Arm_L_01", "Arm_L_02", "Arm_L_03", "Hand_L", "Arm_R_01", "Arm_R_02", "Arm_R_03", "Hand_R", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Ground_IK"],
        "oni": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Chest", "Neck", "Head", "Jaw", "Clavicle_L", "UpperArm_L", "Forearm_L", "Hand_L", "Clavicle_R", "UpperArm_R", "Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R", "Horn_L", "Horn_R", "Tasset_L", "Tasset_R", "Weapon_L", "Weapon_R", "VFX_Origin", "Cape_01", "Cape_02"],
        "golem": ["Root", "Pelvis", "Spine_01", "Spine_02", "Chest", "Gear_Chest", "Neck", "Head", "Arm_L_01", "Arm_L_02", "Hand_L", "Arm_R_01", "Arm_R_02", "Hand_R", "Leg_L_01", "Leg_L_02", "Foot_L", "Leg_R_01", "Leg_R_02", "Foot_R", "Shoulder_Gear_L", "Shoulder_Gear_R", "Chest_Gear", "VFX_Origin"],
        "alpha_rex": ["Root", "Pelvis", "Spine_01", "Spine_02", "Spine_03", "Spine_04", "Chest", "Neck_01", "Neck_02", "Head", "Jaw", "Leg_L_01", "Leg_L_02", "Leg_L_03", "Foot_L", "Toe_L", "Leg_R_01", "Leg_R_02", "Leg_R_03", "Foot_R", "Toe_R", "Tail_01", "Tail_02", "Tail_03", "Tail_04", "Crown_01", "Crown_02", "Crown_03", "Crown_04", "Maw_Socket", "Foot_L_Socket", "Foot_R_Socket", "VFX_Origin", "Ground_IK"],
    }
    return make_armature(f"{archetype.title()}_Rig", skeletons.get(archetype, skeletons["quadruped"]))


def create_action(armature: Any, name: str, amplitude: float, frames: int = 24) -> Any:
    armature.animation_data_create()
    action = bpy.data.actions.new(name=name)
    armature.animation_data.action = action
    for frame in range(1, frames + 1):
        phase = (frame - 1) / float(frames)
        for bone in armature.pose.bones:
            bone.rotation_euler[0] = math.sin(phase * math.tau) * amplitude
            bone.rotation_euler[1] = math.cos(phase * math.tau) * amplitude * 0.35
            bone.keyframe_insert(data_path="rotation_euler", frame=frame)
    action.use_fake_user = True
    armature.animation_data.action = None
    return action


def stash_actions(armature: Any) -> None:
    armature.animation_data_create()
    for name, amplitude in (("Idle_loop", 0.025), ("Walk_loop", 0.12), ("Attack_01", 0.28)):
        action = create_action(armature, name, amplitude)
        track = armature.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(action.frame_range[0]), action)
        strip.name = name
        strip.action_frame_start = action.frame_range[0]
        strip.action_frame_end = action.frame_range[1]
        strip.repeat = 1.0
        strip.extrapolation = "NOTHING"
    armature.animation_data.action = None


def bind_mesh_to_armature(mesh: Any, armature: Any, bone_name: str | None = None) -> None:
    modifier = mesh.modifiers.new(name="Armature", type="ARMATURE")
    modifier.object = armature
    modifier.use_deform_preserve_volume = True
    target_bone = bone_name if (bone_name and bone_name in armature.data.bones) else armature.data.bones[0].name
    vertex_group = mesh.vertex_groups.new(name=target_bone)
    for vertex in mesh.data.vertices:
        vertex_group.add([vertex.index], 1.0, "REPLACE")


def apply_lod_budget(spec: dict[str, Any]) -> None:
    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    for obj in mesh_objects:
        for modifier in list(obj.modifiers):
            if modifier.type == "ARMATURE":
                continue
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier=modifier.name)
            obj.select_set(False)
    total_triangles = sum(len(obj.data.polygons) for obj in mesh_objects)
    budget = int(spec.get("lod0_tris", 1000))
    if total_triangles <= budget or total_triangles == 0:
        return
    ratio = max(0.05, float(budget) / float(total_triangles))
    for obj in mesh_objects:
        modifier = obj.modifiers.new(name="LOD0_Decimate", type="DECIMATE")
        modifier.ratio = ratio
        modifier.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(False)


def apply_collision_suffix(root_objects: list[Any], suffix: str) -> None:
    if not suffix:
        return
    for obj in root_objects:
        if obj.type == "MESH" and not obj.name.endswith(suffix):
            obj.name = f"{obj.name}{suffix}"


def build_mob_bpy(spec: dict[str, Any]) -> Any:
    dimensions = parse_dimensions(spec["dimensions_m"])
    primary = make_material(spec["id"] + "_Primary", spec, "primary")
    accent = make_material(spec["id"] + "_Accent", spec, "accent")
    eye = make_material(spec["id"] + "_Eye", spec, "eye")
    body = add_cube("Body", (0.0, dimensions[1] * 0.48, 0.0), (dimensions[0] * 0.58, dimensions[1] * 0.48, dimensions[2] * 0.58), primary, 0.08)
    head = add_cube("Head", (0.0, dimensions[1] * 0.82, -dimensions[2] * 0.28), (dimensions[0] * 0.36, dimensions[1] * 0.24, dimensions[2] * 0.30), accent, 0.07)
    for side in (-1.0, 1.0):
        add_uv_sphere(f"Eye_{side}", (side * dimensions[0] * 0.10, dimensions[1] * 0.86, -dimensions[2] * 0.44), (0.045, 0.045, 0.025), eye, 12, 6)
    archetype = spec["rig_archetype"]
    if archetype in ("quadruped", "raptor", "alpha_rex"):
        for side in (-1.0, 1.0):
            for z in (-0.28, 0.28):
                add_cylinder(f"Leg_{side}_{z}", (side * dimensions[0] * 0.22, dimensions[1] * 0.20, dimensions[2] * z), dimensions[0] * 0.07, dimensions[1] * 0.40, primary, 12)
    elif archetype == "arachnid":
        for index in range(6):
            side = -1.0 if index < 3 else 1.0
            add_cylinder(f"Leg_{index}", (side * dimensions[0] * 0.32, dimensions[1] * 0.35, (index % 3 - 1) * dimensions[2] * 0.18), dimensions[0] * 0.055, dimensions[2] * 0.42, accent, 10, (0.0, 0.0, math.radians(70.0)))
    elif archetype in ("wyvern", "serpent"):
        for side in (-1.0, 1.0):
            add_cube(f"Wing_{side}", (side * dimensions[0] * 0.34, dimensions[1] * 0.58, 0.0), (dimensions[0] * 0.55, dimensions[1] * 0.06, dimensions[2] * 0.30), accent, 0.03)
    else:
        for side in (-1.0, 1.0):
            add_cylinder(f"Arm_{side}", (side * dimensions[0] * 0.36, dimensions[1] * 0.50, 0.0), dimensions[0] * 0.08, dimensions[1] * 0.48, primary, 12)
            add_cylinder(f"Leg_{side}", (side * dimensions[0] * 0.18, dimensions[1] * 0.17, 0.0), dimensions[0] * 0.10, dimensions[1] * 0.36, primary, 12)
    armature = create_creature_rig(archetype)
    for obj in (body, head):
        bind_mesh_to_armature(obj, armature)
    add_empty(spec["vfx_socket_name"], (0.0, dimensions[1] * 0.55, 0.0), armature)
    return armature


def _gltf_yup_to_blender(pt: tuple[float, float, float]) -> tuple[float, float, float]:
    # Inverse of Blender glTF export_yup: (X, Y_up, Z_fwd) -> (X, -Z, Y)
    return (float(pt[0]), -float(pt[2]), float(pt[1]))


def export_pure_scene_via_bpy(scene: SceneAsset, output_path: str) -> None:
    """Populate a Blender scene from our pure SceneAsset and export via Blender glTF."""
    reset_scene()
    bpy_mats: dict[str, Any] = {}
    for role, mspec in scene.materials.items():
        mat = bpy.data.materials.new(name=mspec.name)
        mat.use_nodes = True
        mat.diffuse_color = mspec.base_color
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = mspec.base_color
        bsdf.inputs["Metallic"].default_value = mspec.metallic
        bsdf.inputs["Roughness"].default_value = mspec.roughness
        if mspec.emissive_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (*mspec.emissive_color, 1.0)
            bsdf.inputs["Emission Strength"].default_value = mspec.emissive_strength
        mat.blend_method = "BLEND" if mspec.alpha_mode == "BLEND" else "OPAQUE"
        mat.use_backface_culling = not mspec.double_sided
        bpy_mats[role] = mat

    armature_obj = None
    if scene.bones and scene.rig_name:
        armature_obj = make_armature(scene.rig_name, scene.bones)

    for part in scene.parts:
        verts_bl = [_gltf_yup_to_blender(tuple(v)) for v in part.vertices]
        faces = [tuple(int(i) for i in tri) for tri in part.triangles]
        mesh = bpy.data.meshes.new(part.name)
        mesh.from_pydata(verts_bl, [], faces)
        if len(part.uvs) == len(part.vertices) and len(mesh.polygons) > 0:
            uv_layer = mesh.uv_layers.new(name="UVMap")
            for poly in mesh.polygons:
                for loop_idx in poly.loop_indices:
                    v_idx = mesh.loops[loop_idx].vertex_index
                    uv_layer.data[loop_idx].uv = (float(part.uvs[v_idx, 0]), float(part.uvs[v_idx, 1]))
        mesh.update()
        obj = bpy.data.objects.new(part.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(bpy_mats[part.material_role])
        if armature_obj and not part.is_collision_proxy:
            bind_mesh_to_armature(obj, armature_obj, part.bone_name)

    for sock in scene.sockets:
        add_empty(sock.name, _gltf_yup_to_blender(sock.position))

    if armature_obj:
        stash_actions(armature_obj)

    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_cameras=False,
        export_lights=False,
    )


def export_asset(asset_id: str, spec: dict[str, Any], output_root: str = OUTPUT_ROOT) -> str:
    category = str(spec["category"])
    category_dir = ASSET_CATEGORY_DIRS[category]
    output_dir = os.path.join(output_root, category_dir)
    os.makedirs(output_dir, exist_ok=True)
    output_path = os.path.join(output_dir, f"{asset_id}.glb")

    if category == "mobs":
        if not HAS_BLENDER:
            raise RuntimeError(
                "Mob generation in pure-Python mode is reserved for Task 5; run with --categories excluding mobs or inside Blender."
            )
        reset_scene()
        root = build_mob_bpy(spec)
        objects = [obj for obj in bpy.context.scene.objects if obj.type in ("MESH", "EMPTY", "ARMATURE")]
        apply_lod_budget(spec)
        apply_collision_suffix(objects, str(spec.get("collision_suffix", "-col")))
        if root and root.type == "ARMATURE":
            stash_actions(root)
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = root
        bpy.ops.export_scene.gltf(
            filepath=output_path,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_animations=True,
            export_nla_strips=True,
            export_skins=True,
            export_cameras=False,
            export_lights=False,
        )
        return output_path

    scene = build_pure_scene(spec)
    if HAS_BLENDER:
        export_pure_scene_via_bpy(scene, output_path)
    else:
        write_glb(scene, output_path)
    return output_path


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    # When launched inside Blender (`blender --background --python script.py -- ...`)
    if argv is None:
        raw = sys.argv[1:]
        if "--" in raw:
            raw = raw[raw.index("--") + 1 :]
    else:
        raw = argv
    parser = argparse.ArgumentParser(description="Generate 3D .glb assets from asset_3d_manifest.json")
    parser.add_argument(
        "--categories",
        nargs="+",
        default=None,
        help="Categories to generate (e.g. weapons ammo hooks items stations vehicles armor attire)",
    )
    parser.add_argument(
        "--ids",
        nargs="+",
        default=None,
        help="Specific asset IDs to generate (e.g. wpn_01 prop_06)",
    )
    parser.add_argument("--manifest", default=MANIFEST_PATH, help="Path to asset_3d_manifest.json")
    parser.add_argument("--output-root", default=OUTPUT_ROOT, help="Output directory for .glb assets")
    return parser.parse_args(raw)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    with open(args.manifest, "r", encoding="utf-8") as manifest_file:
        manifest = json.load(manifest_file)
    assets: dict[str, Any] = manifest["assets"]
    if len(assets) != 145:
        raise ValueError(f"Expected 145 assets, found {len(assets)}")

    selected_categories: set[str] | None = None
    if args.categories:
        selected_categories = set()
        for item in args.categories:
            for part in item.split(","):
                cleaned = part.strip().lower()
                if cleaned:
                    selected_categories.add(cleaned)
    elif not HAS_BLENDER:
        # Pure-Python mode defaults to all non-mob categories (mobs handled in Task 5 / Blender)
        selected_categories = set(NON_MOB_CATEGORIES)

    env_ids = os.environ.get("ASSET_3D_IDS", "").strip()
    selected_ids: set[str] = {item.strip() for item in env_ids.split(",") if item.strip()}
    if args.ids:
        for item in args.ids:
            for part in item.split(","):
                if part.strip():
                    selected_ids.add(part.strip())

    generated = 0
    for asset_id, spec in assets.items():
        if selected_ids and asset_id not in selected_ids:
            continue
        if selected_categories is not None and str(spec["category"]).lower() not in selected_categories:
            continue
        out_path = export_asset(asset_id, spec, output_root=args.output_root)
        generated += 1
        print(f"Generated {out_path}")

    print(f"Done: generated {generated} GLB assets (blender={HAS_BLENDER}).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())