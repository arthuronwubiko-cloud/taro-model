#!/usr/bin/env python3
"""Procedural seamless 512x512 PBR texture suite generator for Legends of the Taros.

Generates <profile>_albedo.png, <profile>_orm.png (R=AO, G=Roughness, B=Metallic),
and <profile>_normal.png (tangent-space) in lotm_vertical_slice/assets/textures/.

Material recipes are data-driven via MATERIAL_PROFILES so downstream tasks (e.g.
terrain_* profiles) can register new profiles without duplicating generator logic.
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

TEXTURE_SIZE = 512
# DESIGN-PILLARS-TOP50.md: No Pure #000000 Albedo; floor dark surfaces at #12141A.
ALBEDO_FLOOR_RGB = np.array([18.0, 20.0, 26.0], dtype=np.float32) / 255.0

DEFAULT_OUTPUT_DIR = (
    Path(__file__).resolve().parent.parent / "assets" / "textures"
)


# ---------------------------------------------------------------------------
# Seamless 2D Procedural Primitives (strictly periodic on [0, size) x [0, size))
# ---------------------------------------------------------------------------

def _smoothstep(t: np.ndarray) -> np.ndarray:
    return t * t * (3.0 - 2.0 * t)


def periodic_value_noise(size: int, grid_res: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    grid = rng.random((grid_res, grid_res), dtype=np.float32)

    coords = np.linspace(0.0, float(grid_res), size, endpoint=False, dtype=np.float32)
    ix0 = np.floor(coords).astype(np.int32) % grid_res
    ix1 = (ix0 + 1) % grid_res
    fx = _smoothstep(coords - np.floor(coords))

    fy = fx[:, None]
    fx = fx[None, :]

    c00 = grid[ix0[:, None], ix0[None, :]]
    c10 = grid[ix0[:, None], ix1[None, :]]
    c01 = grid[ix1[:, None], ix0[None, :]]
    c11 = grid[ix1[:, None], ix1[None, :]]

    nx0 = c00 * (1.0 - fx) + c10 * fx
    nx1 = c01 * (1.0 - fx) + c11 * fx
    return nx0 * (1.0 - fy) + nx1 * fy


def periodic_fbm(
    size: int,
    base_res: int = 8,
    octaves: int = 5,
    persistence: float = 0.5,
    lacunarity: float = 2.0,
    seed: int = 100,
) -> np.ndarray:
    total = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    amp_sum = 0.0
    res = float(base_res)
    max_grid = max(4, size // 2)
    for idx in range(octaves):
        grid_res = min(max_grid, max(2, int(round(res))))
        total += amp * periodic_value_noise(size, grid_res, seed + idx * 97)
        amp_sum += amp
        amp *= persistence
        res *= lacunarity
    return np.clip(total / max(amp_sum, 1e-6), 0.0, 1.0)


def periodic_anisotropic_streaks(
    size: int,
    u_res: int = 4,
    v_res: int = 64,
    octaves: int = 4,
    seed: int = 200,
) -> np.ndarray:
    total = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    amp_sum = 0.0
    max_grid = max(4, size // 2)
    for idx in range(octaves):
        ru = min(max_grid, max(2, u_res * (1 << idx)))
        rv = min(max_grid, max(4, v_res * (1 << idx)))
        rng = np.random.default_rng(seed + idx * 131)
        grid = rng.random((rv, ru), dtype=np.float32)

        cu = np.linspace(0.0, float(ru), size, endpoint=False, dtype=np.float32)
        cv = np.linspace(0.0, float(rv), size, endpoint=False, dtype=np.float32)

        iu0 = np.floor(cu).astype(np.int32) % ru
        iu1 = (iu0 + 1) % ru
        fu = _smoothstep(cu - np.floor(cu))[None, :]

        iv0 = np.floor(cv).astype(np.int32) % rv
        iv1 = (iv0 + 1) % rv
        fv = _smoothstep(cv - np.floor(cv))[:, None]

        c00 = grid[iv0[:, None], iu0[None, :]]
        c10 = grid[iv0[:, None], iu1[None, :]]
        c01 = grid[iv1[:, None], iu0[None, :]]
        c11 = grid[iv1[:, None], iu1[None, :]]

        nx0 = c00 * (1.0 - fu) + c10 * fu
        nx1 = c01 * (1.0 - fu) + c11 * fu
        total += amp * (nx0 * (1.0 - fv) + nx1 * fv)
        amp_sum += amp
        amp *= 0.55
    return np.clip(total / max(amp_sum, 1e-6), 0.0, 1.0)


def periodic_voronoi(
    size: int,
    grid_cells: int = 10,
    jitter: float = 0.85,
    seed: int = 300,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Return (f1, f2_minus_f1, cell_hash) over a seamless toroidal grid."""
    rng = np.random.default_rng(seed)
    pts_x = ((np.arange(grid_cells)[None, :] + 0.5 + (rng.random((grid_cells, grid_cells)) - 0.5) * jitter) / grid_cells).astype(np.float32)
    pts_y = ((np.arange(grid_cells)[:, None] + 0.5 + (rng.random((grid_cells, grid_cells)) - 0.5) * jitter) / grid_cells).astype(np.float32)
    cell_vals = rng.random((grid_cells, grid_cells), dtype=np.float32)

    px = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
    py = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]

    f1 = np.full((size, size), 1e9, dtype=np.float32)
    f2 = np.full((size, size), 1e9, dtype=np.float32)
    best_val = np.zeros((size, size), dtype=np.float32)

    # Evaluate using 3x3 neighborhood around each pixel's cell for O(N^2) speed.
    gx = (np.floor(px * grid_cells).astype(np.int32)) % grid_cells
    gy = (np.floor(py * grid_cells).astype(np.int32)) % grid_cells

    for dy in (-1, 0, 1):
        ny = (gy + dy) % grid_cells
        for dx in (-1, 0, 1):
            nx = (gx + dx) % grid_cells
            cx = pts_x[ny, nx]
            cy = pts_y[ny, nx]

            ddx = np.abs(px - cx)
            ddx = np.minimum(ddx, 1.0 - ddx)
            ddy = np.abs(py - cy)
            ddy = np.minimum(ddy, 1.0 - ddy)
            dist = np.sqrt(ddx * ddx + ddy * ddy) * grid_cells

            closer1 = dist < f1
            f2 = np.where(closer1, f1, np.minimum(f2, dist))
            best_val = np.where(closer1, cell_vals[ny, nx], best_val)
            f1 = np.where(closer1, dist, f1)

    return np.clip(f1, 0.0, 1.5), np.clip(f2 - f1, 0.0, 1.5), best_val


def _scharr_grad(h: np.ndarray, step: int = 1) -> tuple[np.ndarray, np.ndarray]:
    """Periodic 3x3 Scharr gradient at a given pixel step."""
    tl = np.roll(np.roll(h, step, axis=0), step, axis=1)
    tc = np.roll(h, step, axis=0)
    tr = np.roll(np.roll(h, step, axis=0), -step, axis=1)
    ml = np.roll(h, step, axis=1)
    mr = np.roll(h, -step, axis=1)
    bl = np.roll(np.roll(h, -step, axis=0), step, axis=1)
    bc = np.roll(h, -step, axis=0)
    br = np.roll(np.roll(h, -step, axis=0), -step, axis=1)

    # Scharr weights (3, 10, 3) normalized to match Sobel's 8x scale (32/4 = 8 -> /4.0)
    dx = ((3.0 * tr + 10.0 * mr + 3.0 * br) - (3.0 * tl + 10.0 * ml + 3.0 * bl)) * np.float32(0.25)
    dy = ((3.0 * bl + 10.0 * bc + 3.0 * br) - (3.0 * tl + 10.0 * tc + 3.0 * tr)) * np.float32(0.25)
    return dx, dy


def _periodic_box_blur(h: np.ndarray, radius: int) -> np.ndarray:
    """Fast separable periodic box blur for multi-scale normal/cavity filtering."""
    if radius <= 0:
        return h
    acc = h.copy()
    for s in range(1, radius + 1):
        acc = acc + np.roll(h, s, axis=1) + np.roll(h, -s, axis=1)
    hx = acc / np.float32(2 * radius + 1)
    acc = hx.copy()
    for s in range(1, radius + 1):
        acc = acc + np.roll(hx, s, axis=0) + np.roll(hx, -s, axis=0)
    return acc / np.float32(2 * radius + 1)


def height_to_normal(height: np.ndarray, strength: float = 2.5) -> np.ndarray:
    """Seamless OpenGL (+Y Green-Up) tangent-space normal map via resolution-scaled multi-scale Scharr filter."""
    h = height.astype(np.float32)
    size = int(h.shape[0])
    res_scale = max(1.0, float(size) / 512.0)

    step_micro = max(1, int(round(1 * res_scale)))
    blur_meso = max(1, int(round(1 * res_scale)))
    step_meso = max(1, int(round(2 * res_scale)))
    blur_macro = max(1, int(round(3 * res_scale)))
    step_macro = max(1, int(round(4 * res_scale)))

    dx_micro, dy_micro = _scharr_grad(h, step=step_micro)
    h_meso = _periodic_box_blur(h, radius=blur_meso)
    dx_meso, dy_meso = _scharr_grad(h_meso, step=step_meso)
    h_macro = _periodic_box_blur(h, radius=blur_macro)
    dx_macro, dy_macro = _scharr_grad(h_macro, step=step_macro)

    dx = np.float32(0.52) * dx_micro + np.float32(0.30) * (dx_meso * np.float32(0.5)) + np.float32(0.18) * (dx_macro * np.float32(0.25))
    dy = np.float32(0.52) * dy_micro + np.float32(0.30) * (dy_meso * np.float32(0.5)) + np.float32(0.18) * (dy_macro * np.float32(0.25))

    s_f32 = np.float32(strength)
    nx = -dx * s_f32
    # Row index increases downward, so positive dy = height rising downward = top slope facing +Y (OpenGL Green-Up).
    ny = dy * s_f32
    nz = np.ones_like(h, dtype=np.float32)

    inv_len = np.float32(1.0) / np.sqrt(nx * nx + ny * ny + nz * nz + np.float32(1e-8))
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    rgb = np.stack([nx * np.float32(0.5) + np.float32(0.5), ny * np.float32(0.5) + np.float32(0.5), nz * np.float32(0.5) + np.float32(0.5)], axis=-1)
    return np.clip(np.round(rgb * np.float32(255.0)), 0, 255).astype(np.uint8)


def _compute_multi_radius_cavity(height: np.ndarray) -> np.ndarray:
    """Periodic multi-radius horizon/cavity occlusion in [0, 1], scaled by size / 512.0."""
    h = height.astype(np.float32)
    size = int(h.shape[0])
    res_scale = max(1.0, float(size) / 512.0)
    cavity = np.zeros_like(h, dtype=np.float32)
    for base_radius, weight in ((2, 0.48), (5, 0.32), (11, 0.20)):
        radius = max(1, int(round(base_radius * res_scale)))
        n_sum = (
            np.roll(h, radius, axis=0)
            + np.roll(h, -radius, axis=0)
            + np.roll(h, radius, axis=1)
            + np.roll(h, -radius, axis=1)
            + np.roll(np.roll(h, radius, axis=0), radius, axis=1)
            + np.roll(np.roll(h, radius, axis=0), -radius, axis=1)
            + np.roll(np.roll(h, -radius, axis=0), radius, axis=1)
            + np.roll(np.roll(h, -radius, axis=0), -radius, axis=1)
        ) * np.float32(0.125)
        cavity += np.float32(weight) * np.maximum(np.float32(0.0), n_sum - h)
    blur_radius = max(1, int(round(1 * res_scale)))
    return _periodic_box_blur(np.clip(cavity * np.float32(2.2), 0.0, 1.0), radius=blur_radius)


# ---------------------------------------------------------------------------
# Pattern Synthesis Engines (shared across all profiles)
# ---------------------------------------------------------------------------

def _synthesize_pattern(
    size: int,
    pattern: str,
    seed: int,
    params: dict[str, Any],
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Return (height [0..1], detail_mask [0..1], wear_mask [0..1])."""
    base_noise = periodic_fbm(size, base_res=6, octaves=5, seed=seed)
    fine_noise = periodic_fbm(size, base_res=24, octaves=4, seed=seed + 17)

    if pattern == "brushed_metal":
        streaks = periodic_anisotropic_streaks(
            size,
            u_res=int(params.get("u_res", 3)),
            v_res=int(params.get("v_res", 64)),
            seed=seed + 31,
        )
        scratches = np.power(
            1.0 - np.abs(2.0 * periodic_fbm(size, base_res=10, octaves=4, seed=seed + 53) - 1.0),
            6.0,
        )
        height = np.clip(0.55 * streaks + 0.30 * fine_noise + 0.15 * base_noise - 0.18 * scratches, 0.0, 1.0)
        detail = np.clip(0.65 * streaks + 0.35 * fine_noise, 0.0, 1.0)
        wear = np.clip(scratches * 0.8 + (1.0 - base_noise) * 0.2, 0.0, 1.0)
        return height, detail, wear

    if pattern == "hammered_metal":
        f1, edge, _ = periodic_voronoi(size, grid_cells=int(params.get("cells", 12)), jitter=0.9, seed=seed + 41)
        dimples = _smoothstep(np.clip(1.0 - f1 * 0.85, 0.0, 1.0))
        height = np.clip(0.55 * dimples + 0.30 * base_noise + 0.15 * fine_noise, 0.0, 1.0)
        detail = np.clip(0.5 * edge + 0.5 * fine_noise, 0.0, 1.0)
        wear = np.clip(1.0 - dimples, 0.0, 1.0)
        return height, detail, wear

    if pattern == "wood_grain":
        ring_freq = float(params.get("ring_freq", 10.0))
        # Integer ring_freq required so sin(u * ring_freq * 2*pi + ...) wraps seamlessly on [0, 1).
        assert ring_freq >= 1.0 and ring_freq.is_integer(), f"wood_grain requires integer ring_freq >= 1, got {ring_freq}"
        warp = periodic_fbm(size, base_res=4, octaves=4, seed=seed + 19)
        u = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]
        rings = 0.5 + 0.5 * np.sin((u * ring_freq + warp * 2.4 + np.sin(v * 2.0 * np.pi) * 0.25) * 2.0 * np.pi)
        fibers = periodic_anisotropic_streaks(size, u_res=48, v_res=4, seed=seed + 71)
        height = np.clip(0.45 * rings + 0.40 * fibers + 0.15 * fine_noise, 0.0, 1.0)
        detail = np.clip(0.6 * rings + 0.4 * fibers, 0.0, 1.0)
        wear = np.clip(1.0 - rings, 0.0, 1.0) * 0.5
        return height, detail, wear

    if pattern == "leather_pebble":
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=int(params.get("cells", 18)), jitter=0.9, seed=seed + 23)
        pebble = _smoothstep(np.clip(1.0 - f1 * 0.85, 0.0, 1.0))
        creases = _smoothstep(np.clip(1.0 - edge * 3.0, 0.0, 1.0))
        smooth_cell = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 4.5, 0.0, 1.0))
        height = np.clip(0.55 * pebble + 0.25 * fine_noise + 0.20 * base_noise - 0.22 * creases, 0.0, 1.0)
        detail = np.clip(0.5 * pebble + 0.25 * smooth_cell + 0.25 * fine_noise, 0.0, 1.0)
        wear = creases
        return height, detail, wear

    if pattern == "woven_cloth":
        threads = float(params.get("threads", 32.0))
        # Even integer threads required so cos(u * 0.5) and cos(v * 0.5) wrap seamlessly at 2*pi multiples.
        assert threads >= 2.0 and threads.is_integer() and int(threads) % 2 == 0, f"woven_cloth requires even integer threads >= 2, got {threads}"
        u = np.linspace(0.0, threads * 2.0 * np.pi, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, threads * 2.0 * np.pi, size, endpoint=False, dtype=np.float32)[:, None]
        warp_t = np.sin(u) * np.cos(v * 0.5)
        weft_t = np.sin(v) * np.cos(u * 0.5)
        weave = 0.5 + 0.25 * (warp_t + weft_t)
        height = np.clip(0.58 * weave + 0.25 * fine_noise + 0.17 * base_noise, 0.0, 1.0)
        detail = np.clip(weave, 0.0, 1.0)
        wear = np.clip(1.0 - weave, 0.0, 1.0) * 0.65
        return height, detail, wear

    if pattern in ("scales", "chitin"):
        cells = int(params.get("cells", 12 if pattern == "scales" else 9))
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=cells, jitter=0.65, seed=seed + 61)
        dome = _smoothstep(np.clip(1.0 - f1 * 0.78, 0.0, 1.0))
        seam = _smoothstep(np.clip(1.0 - edge * 3.2, 0.0, 1.0))
        smooth_cell = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 5.0, 0.0, 1.0))
        height = np.clip(0.60 * dome + 0.20 * fine_noise + 0.20 * base_noise - 0.28 * seam, 0.0, 1.0)
        detail = np.clip(0.55 * dome + 0.25 * smooth_cell + 0.20 * fine_noise, 0.0, 1.0)
        wear = seam
        return height, detail, wear

    if pattern == "stone":
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=int(params.get("cells", 7)), jitter=0.95, seed=seed + 37)
        cracks = _smoothstep(np.clip(1.0 - edge * 4.0, 0.0, 1.0))
        smooth_cell = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 6.5, 0.0, 1.0))
        height = np.clip(0.45 * base_noise + 0.35 * fine_noise + 0.20 * smooth_cell - 0.30 * cracks, 0.0, 1.0)
        detail = np.clip(0.5 * base_noise + 0.5 * fine_noise, 0.0, 1.0)
        wear = cracks
        return height, detail, wear

    if pattern == "bone":
        streaks = periodic_anisotropic_streaks(size, u_res=4, v_res=40, seed=seed + 83)
        pores = np.power(fine_noise, 2.2)
        height = np.clip(0.45 * base_noise + 0.35 * streaks + 0.20 * (1.0 - pores), 0.0, 1.0)
        detail = np.clip(0.6 * streaks + 0.4 * base_noise, 0.0, 1.0)
        wear = pores
        return height, detail, wear

    if pattern == "fur":
        strands = periodic_anisotropic_streaks(size, u_res=6, v_res=64, seed=seed + 91)
        clumps = periodic_fbm(size, base_res=8, octaves=4, seed=seed + 93)
        height = np.clip(0.62 * strands + 0.28 * clumps + 0.10 * fine_noise, 0.0, 1.0)
        detail = np.clip(0.75 * strands + 0.25 * clumps, 0.0, 1.0)
        wear = np.clip(1.0 - clumps, 0.0, 1.0) * 0.55
        return height, detail, wear

    if pattern in ("crystal", "glass"):
        cells = int(params.get("cells", 8 if pattern == "crystal" else 5))
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=cells, jitter=0.95, seed=seed + 101)
        smooth_cell = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 7.5, 0.0, 1.0))
        facets = smooth_cell * 0.7 + _smoothstep(1.0 - np.clip(f1, 0.0, 1.0)) * 0.3
        ridges = _smoothstep(np.clip(1.0 - edge * 4.5, 0.0, 1.0))
        if pattern == "glass":
            height = np.clip(0.25 * facets + 0.35 * fine_noise + 0.40 * base_noise, 0.0, 1.0)
        else:
            height = np.clip(0.65 * facets + 0.20 * fine_noise + 0.15 * ridges, 0.0, 1.0)
        detail = np.clip(facets, 0.0, 1.0)
        wear = ridges * 0.4
        return height, detail, wear

    if pattern in ("obsidian", "eldritch"):
        veins = np.power(1.0 - np.abs(2.0 * periodic_fbm(size, base_res=6, octaves=5, seed=seed + 109) - 1.0), 4.0)
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=6, jitter=0.9, seed=seed + 113)
        smooth_cell = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 6.5, 0.0, 1.0))
        fractures = _smoothstep(np.clip(1.0 - edge * 4.5, 0.0, 1.0))
        if pattern == "eldritch":
            height = np.clip(0.45 * veins + 0.35 * base_noise + 0.20 * fine_noise, 0.0, 1.0)
            detail = np.clip(0.65 * veins + 0.35 * base_noise, 0.0, 1.0)
            wear = fractures * 0.5
        else:
            height = np.clip(0.40 * smooth_cell + 0.35 * base_noise + 0.25 * fine_noise - 0.28 * fractures, 0.0, 1.0)
            detail = np.clip(0.55 * smooth_cell + 0.45 * veins, 0.0, 1.0)
            wear = fractures
        return height, detail, wear

    if pattern == "hybrid_trim":
        # Composite ornate trim sheet: woven cloth with stitching, chamfered metal bands, rivets, filigree, and edge wear.
        threads = float(params.get("threads", 28.0))
        # Even integer threads required so cos(u * 0.5) and cos(v * 0.5) wrap seamlessly at 2*pi multiples.
        assert threads >= 2.0 and threads.is_integer() and int(threads) % 2 == 0, f"hybrid_trim requires even integer threads >= 2, got {threads}"
        u = np.linspace(0.0, threads * 2.0 * np.pi, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, threads * 2.0 * np.pi, size, endpoint=False, dtype=np.float32)[:, None]
        weave = 0.5 + 0.25 * (np.sin(u) * np.cos(v * 0.5) + np.sin(v) * np.cos(u * 0.5))
        streaks = periodic_anisotropic_streaks(size, u_res=4, v_res=56, seed=seed + 127)

        u_norm = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
        v_norm = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]
        dv = np.abs(v_norm - 0.5)  # 0 at center, 0.5 at top/bottom seam

        # Chamfered metal band: outer bevel [0.22..0.26], raised rail [0.15..0.22], recessed filigree channel [0.0..0.15]
        band_mask = _smoothstep(np.clip((0.26 - dv) / 0.025, 0.0, 1.0))
        rail_bevel = _smoothstep(np.clip((0.25 - dv) / 0.035, 0.0, 1.0)) * (1.0 - 0.35 * _smoothstep(np.clip((0.15 - dv) / 0.025, 0.0, 1.0)))
        edge_bevel_wear = np.exp(-((dv - 0.235) / 0.015) ** 2) + 0.7 * np.exp(-((dv - 0.145) / 0.012) ** 2)

        # Periodic domed rivets along both rails (8 rivets across U)
        n_rivets = 8.0
        ru = np.abs(((u_norm * n_rivets) % 1.0) - 0.5) / n_rivets
        rivet_d1 = np.sqrt(ru * ru + (dv - 0.195) ** 2)
        rivet_domes = _smoothstep(np.clip(1.0 - rivet_d1 / 0.022, 0.0, 1.0)) * 0.42
        rivet_collar = np.exp(-((rivet_d1 - 0.023) / 0.005) ** 2) * 0.22

        # Ornate filigree scroll inside central channel (dv < 0.13)
        channel_mask = _smoothstep(np.clip((0.135 - dv) / 0.02, 0.0, 1.0))
        scroll_a = np.cos(u_norm * 4.0 * 2.0 * np.pi) * np.cos(dv * 18.0 * np.pi)
        scroll_b = np.sin(u_norm * 8.0 * 2.0 * np.pi + np.sin(dv * 24.0 * np.pi))
        filigree = channel_mask * _smoothstep(np.clip((0.55 * scroll_a + 0.45 * scroll_b + 0.15) * 1.4, 0.0, 1.0)) * 0.30

        # Double-row stitching in cloth just outside the metal band (dv ~ 0.295)
        stitch_band = np.exp(-((dv - 0.295) / 0.010) ** 2)
        stitch_dashes = _smoothstep(np.clip(np.sin(u_norm * 18.0 * 2.0 * np.pi) * 2.0, 0.0, 1.0))
        stitching = stitch_band * stitch_dashes * 0.28
        stitch_holes = stitch_band * (1.0 - stitch_dashes) * 0.14

        cloth_h = np.clip(0.68 * weave + 0.20 * fine_noise + 0.12 * base_noise + stitching - stitch_holes, 0.0, 1.0)
        metal_h = np.clip(0.38 * rail_bevel + 0.22 * streaks + 0.12 * fine_noise + rivet_domes + filigree - rivet_collar, 0.0, 1.0)
        height = np.clip((1.0 - band_mask) * cloth_h + band_mask * metal_h, 0.0, 1.0)
        detail = np.clip(
            (1.0 - band_mask) * (0.6 * weave + 0.4 * stitching)
            + band_mask * (0.45 * rail_bevel + 0.30 * streaks + 0.25 * (rivet_domes + filigree)),
            0.0,
            1.0,
        )
        wear = np.clip(
            (1.0 - band_mask) * (0.45 + 0.30 * (1.0 - weave) + stitch_holes)
            + band_mask * (0.35 * edge_bevel_wear + rivet_collar + 0.20 * (1.0 - streaks)),
            0.0,
            1.0,
        )
        return height, detail, wear

    if pattern == "terrain_grass":
        patch = _smoothstep(periodic_fbm(size, base_res=7, octaves=4, seed=seed + 13))
        blades_v = periodic_anisotropic_streaks(size, u_res=64, v_res=8, octaves=4, seed=seed + 29)
        blades_h = periodic_anisotropic_streaks(size, u_res=8, v_res=64, octaves=4, seed=seed + 43)
        blades = blades_v * (1.0 - patch) + blades_h * patch
        blade_tips = np.power(blades, 1.45)
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=16, jitter=0.88, seed=seed + 61)
        clover_patch = _smoothstep(np.clip((cell_h - 0.58) * 3.2, 0.0, 1.0))
        leaf_dome = (
            _smoothstep(np.clip(1.0 - f1 * 2.35, 0.0, 1.0))
            * _smoothstep(np.clip(edge * 6.0, 0.0, 1.0))
            * clover_patch
        )
        soil = np.clip(1.0 - patch * 1.15, 0.0, 1.0) * 0.42
        height = np.clip(0.46 * blade_tips + 0.24 * base_noise + 0.16 * leaf_dome + 0.14 * fine_noise - 0.16 * soil, 0.0, 1.0)
        detail = np.clip(0.55 * blade_tips + 0.22 * leaf_dome + 0.23 * fine_noise, 0.0, 1.0)
        wear = np.clip(soil * 1.15 + (1.0 - blades) * 0.25, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_stone":
        _f1, edge, cell_h = periodic_voronoi(size, grid_cells=int(params.get("cells", 7)), jitter=0.92, seed=seed + 37)
        _f1_sub, edge_sub, _cell_sub = periodic_voronoi(size, grid_cells=16, jitter=0.90, seed=seed + 59)
        smooth_slab = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 6.0, 0.0, 1.0))
        cracks = _smoothstep(np.clip(1.0 - edge * 4.5, 0.0, 1.0))
        hairline = _smoothstep(np.clip(1.0 - edge_sub * 6.5, 0.0, 1.0)) * 0.45
        strata = periodic_anisotropic_streaks(size, u_res=6, v_res=28, octaves=4, seed=seed + 73)
        height = np.clip(0.38 * smooth_slab + 0.30 * base_noise + 0.18 * fine_noise + 0.14 * strata - 0.34 * cracks - 0.14 * hairline, 0.0, 1.0)
        detail = np.clip(0.45 * smooth_slab + 0.30 * strata + 0.25 * fine_noise, 0.0, 1.0)
        wear = np.clip(cracks * 0.85 + hairline * 0.45, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_sand":
        u = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]
        warp = periodic_fbm(size, base_res=4, octaves=4, seed=seed + 19)
        # Integer (ru, rv) ripple frequencies guarantee seamless periodic wrap on [0, 1).
        phase = (u * 14.0 + v * 5.0 + warp * 1.15) * 2.0 * np.pi
        ripples = 0.5 + 0.5 * np.sin(phase + 0.38 * np.sin(phase))
        cross_phase = (u * 6.0 - v * 9.0 + warp * 0.80) * 2.0 * np.pi
        cross = 0.5 + 0.5 * np.sin(cross_phase)
        grains = periodic_value_noise(size, 128, seed=seed + 89)
        height = np.clip(0.50 * ripples + 0.16 * cross + 0.22 * base_noise + 0.12 * grains, 0.0, 1.0)
        detail = np.clip(0.55 * ripples + 0.25 * base_noise + 0.20 * grains, 0.0, 1.0)
        wear = np.clip((1.0 - ripples) * 0.70 + (1.0 - base_noise) * 0.30, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_snow":
        u = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]
        warp = periodic_fbm(size, base_res=3, octaves=4, seed=seed + 23)
        phase = (u * 6.0 + v * 2.0 + warp * 1.40) * 2.0 * np.pi
        drifts = 0.5 + 0.5 * np.sin(phase + 0.25 * np.sin(phase))
        powder = periodic_anisotropic_streaks(size, u_res=4, v_res=24, octaves=3, seed=seed + 47)
        sparkle_raw = periodic_value_noise(size, 160, seed=seed + 67)
        glints = _smoothstep(np.clip((sparkle_raw - 0.62) * 3.2, 0.0, 1.0))
        height = np.clip(0.44 * drifts + 0.32 * base_noise + 0.16 * powder + 0.08 * fine_noise, 0.0, 1.0)
        detail = np.clip(0.45 * drifts + 0.25 * base_noise + 0.20 * glints + 0.10 * powder, 0.0, 1.0)
        wear = np.clip((1.0 - drifts) * 0.55 + (1.0 - base_noise) * 0.30, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_ash":
        _f1, edge, cell_h = periodic_voronoi(size, grid_cells=9, jitter=0.92, seed=seed + 41)
        smooth_crust = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 6.0, 0.0, 1.0))
        fissures = _smoothstep(np.clip(1.0 - edge * 4.2, 0.0, 1.0))
        ash_drifts = periodic_anisotropic_streaks(size, u_res=6, v_res=28, octaves=4, seed=seed + 79)
        pumice_pits = np.power(fine_noise, 2.2)
        cinder_grit = periodic_value_noise(size, 128, seed=seed + 97)
        drift_mask = _smoothstep(base_noise)
        height = np.clip(
            0.36 * smooth_crust + 0.26 * ash_drifts + 0.22 * (1.0 - pumice_pits) + 0.16 * cinder_grit
            - 0.30 * fissures * (1.0 - 0.45 * drift_mask),
            0.0,
            1.0,
        )
        detail = np.clip(0.38 * smooth_crust + 0.32 * ash_drifts + 0.30 * cinder_grit, 0.0, 1.0)
        wear = np.clip(fissures * 0.75 + pumice_pits * 0.35, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_cobble":
        rows = int(params.get("rows", 12))
        cols = int(params.get("cols", 8))
        assert rows >= 2 and rows % 2 == 0, f"terrain_cobble requires even integer rows >= 2, got {rows}"
        assert cols >= 2, f"terrain_cobble requires integer cols >= 2, got {cols}"
        u = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[None, :]
        v = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)[:, None]
        warp_u = (periodic_fbm(size, base_res=10, octaves=3, seed=seed + 11) - 0.5) * 0.16
        warp_v = (periodic_fbm(size, base_res=10, octaves=3, seed=seed + 23) - 0.5) * 0.14
        vv = np.mod(v * float(rows) + warp_v, float(rows))
        row_idx = np.floor(vv).astype(np.int32) % rows
        row_frac = vv - np.floor(vv)
        stagger = np.where((row_idx % 2) == 1, 0.5, 0.0)
        uu = np.mod(u * float(cols) + stagger + warp_u, float(cols))
        col_idx = np.floor(uu).astype(np.int32) % cols
        col_frac = uu - np.floor(uu)

        rng = np.random.default_rng(seed + 51)
        stone_grid = rng.random((rows, cols), dtype=np.float32)
        stone_h = stone_grid[row_idx, col_idx]
        edge_dist = np.minimum(
            np.minimum(col_frac, 1.0 - col_frac) * 1.35,
            np.minimum(row_frac, 1.0 - row_frac),
        )
        stone_mask = _smoothstep(np.clip((edge_dist - 0.08) / 0.14, 0.0, 1.0))
        crown = stone_mask * (0.65 + 0.35 * _smoothstep(np.clip(edge_dist * 2.4, 0.0, 1.0)))
        smooth_stone = 0.5 + (stone_h - 0.5) * stone_mask
        mortar = 1.0 - stone_mask
        height = np.clip(0.56 * crown + 0.16 * smooth_stone + 0.16 * fine_noise + 0.12 * base_noise - 0.32 * mortar, 0.0, 1.0)
        detail = np.clip(0.45 * crown + 0.30 * smooth_stone + 0.25 * fine_noise, 0.0, 1.0)
        wear = np.clip(mortar * 0.90 + (1.0 - base_noise) * 0.15, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_swamp":
        mud_warp = periodic_fbm(size, base_res=5, octaves=4, seed=seed + 17)
        ripple_field = periodic_fbm(size, base_res=8, octaves=4, seed=seed + 31)
        ripples = 0.5 + 0.5 * np.sin((mud_warp * 5.0 + ripple_field * 2.0) * 2.0 * np.pi)
        puddles = _smoothstep(np.clip((0.48 - base_noise) * 3.0, 0.0, 1.0))
        peat = periodic_anisotropic_streaks(size, u_res=10, v_res=32, octaves=3, seed=seed + 61)
        height = np.clip((1.0 - 0.65 * puddles) * (0.45 * base_noise + 0.30 * ripples + 0.25 * peat) + 0.15 * fine_noise * (1.0 - puddles), 0.0, 1.0)
        detail = np.clip(0.45 * ripples + 0.30 * puddles + 0.25 * peat, 0.0, 1.0)
        wear = np.clip((1.0 - puddles) * 0.70 + (1.0 - ripples) * 0.30, 0.0, 1.0)
        return height, detail, wear

    if pattern == "terrain_crystal":
        f1, edge, cell_h = periodic_voronoi(size, grid_cells=9, jitter=0.92, seed=seed + 101)
        _f1_s, edge_s, cell_s = periodic_voronoi(size, grid_cells=20, jitter=0.90, seed=seed + 113)
        smooth_facet = 0.5 + (cell_h - 0.5) * _smoothstep(np.clip(edge * 7.5, 0.0, 1.0))
        shard_facet = 0.5 + (cell_s - 0.5) * _smoothstep(np.clip(edge_s * 7.5, 0.0, 1.0))
        prism = _smoothstep(1.0 - np.clip(f1, 0.0, 1.0))
        ridges = _smoothstep(np.clip(1.0 - edge * 4.8, 0.0, 1.0))
        veins = np.power(1.0 - np.abs(2.0 * periodic_fbm(size, base_res=7, octaves=4, seed=seed + 127) - 1.0), 5.0)
        height = np.clip(0.45 * smooth_facet + 0.25 * prism + 0.18 * shard_facet + 0.12 * veins - 0.18 * ridges, 0.0, 1.0)
        detail = np.clip(0.55 * smooth_facet + 0.25 * prism + 0.20 * veins, 0.0, 1.0)
        wear = np.clip(ridges * 0.70 + (1.0 - prism) * 0.25, 0.0, 1.0)
        return height, detail, wear

    # "generic" fallback
    height = np.clip(0.60 * base_noise + 0.40 * fine_noise, 0.0, 1.0)
    return height, base_noise, fine_noise * 0.3


# ---------------------------------------------------------------------------
# Data-Driven Material Profile Registry
# (Add terrain_* or biome_* profiles here in downstream tasks without
#  duplicating any generation or PNG export logic.)
# Note: _albedo.png maps are calibrated as high-value neutral/subtly-tinted
# detail maps (mean luminance ~0.75-0.93, floored >= #12141A) so Godot's
# ORMMaterial3D multiplication (albedo_color * albedo_texture) preserves tint
# fidelity without crushing dark surfaces.
# ---------------------------------------------------------------------------

MATERIAL_PROFILES: dict[str, dict[str, Any]] = {
    # --- 17 Core Material Profiles ---
    "steel": {
        "pattern": "brushed_metal",
        "base_rgb": (0.85, 0.87, 0.90),
        "highlight_rgb": (0.97, 0.98, 1.00),
        "crevice_rgb": (0.66, 0.68, 0.72),
        "roughness_range": (0.20, 0.38),
        "metallic_range": (0.86, 0.96),
        "ao_strength": 0.28,
        "normal_strength": 1.6,
        "seed": 1001,
    },
    "iron": {
        "pattern": "hammered_metal",
        "base_rgb": (0.78, 0.79, 0.82),
        "highlight_rgb": (0.92, 0.93, 0.95),
        "crevice_rgb": (0.58, 0.59, 0.62),
        "roughness_range": (0.36, 0.62),
        "metallic_range": (0.76, 0.90),
        "ao_strength": 0.40,
        "normal_strength": 2.2,
        "seed": 1002,
    },
    "brass": {
        "pattern": "brushed_metal",
        "base_rgb": (0.88, 0.85, 0.76),
        "highlight_rgb": (0.98, 0.96, 0.88),
        "crevice_rgb": (0.68, 0.64, 0.54),
        "roughness_range": (0.22, 0.40),
        "metallic_range": (0.84, 0.94),
        "ao_strength": 0.32,
        "normal_strength": 1.5,
        "seed": 1003,
    },
    "gold": {
        "pattern": "brushed_metal",
        "base_rgb": (0.92, 0.89, 0.78),
        "highlight_rgb": (1.00, 0.98, 0.90),
        "crevice_rgb": (0.74, 0.69, 0.56),
        "roughness_range": (0.14, 0.30),
        "metallic_range": (0.90, 0.98),
        "ao_strength": 0.24,
        "normal_strength": 1.2,
        "seed": 1004,
    },
    "wood": {
        "pattern": "wood_grain",
        "base_rgb": (0.82, 0.78, 0.73),
        "highlight_rgb": (0.94, 0.90, 0.85),
        "crevice_rgb": (0.60, 0.56, 0.50),
        "roughness_range": (0.62, 0.84),
        "metallic_range": (0.00, 0.03),
        "ao_strength": 0.40,
        "normal_strength": 2.4,
        "seed": 1005,
    },
    "leather": {
        "pattern": "leather_pebble",
        "base_rgb": (0.81, 0.77, 0.73),
        "highlight_rgb": (0.93, 0.90, 0.86),
        "crevice_rgb": (0.58, 0.54, 0.50),
        "roughness_range": (0.55, 0.78),
        "metallic_range": (0.00, 0.04),
        "ao_strength": 0.42,
        "normal_strength": 2.4,
        "seed": 1006,
    },
    "cloth": {
        "pattern": "woven_cloth",
        "base_rgb": (0.85, 0.84, 0.82),
        "highlight_rgb": (0.96, 0.95, 0.93),
        "crevice_rgb": (0.64, 0.63, 0.61),
        "roughness_range": (0.72, 0.92),
        "metallic_range": (0.00, 0.02),
        "ao_strength": 0.42,
        "normal_strength": 2.2,
        "seed": 1007,
    },
    "stone": {
        "pattern": "stone",
        "base_rgb": (0.80, 0.81, 0.83),
        "highlight_rgb": (0.93, 0.94, 0.95),
        "crevice_rgb": (0.58, 0.59, 0.62),
        "roughness_range": (0.72, 0.94),
        "metallic_range": (0.00, 0.04),
        "ao_strength": 0.48,
        "normal_strength": 2.6,
        "seed": 1008,
    },
    "bone": {
        "pattern": "bone",
        "base_rgb": (0.89, 0.87, 0.82),
        "highlight_rgb": (0.98, 0.97, 0.93),
        "crevice_rgb": (0.70, 0.67, 0.61),
        "roughness_range": (0.48, 0.72),
        "metallic_range": (0.00, 0.03),
        "ao_strength": 0.38,
        "normal_strength": 2.1,
        "seed": 1009,
    },
    "chitin": {
        "pattern": "chitin",
        "base_rgb": (0.78, 0.77, 0.81),
        "highlight_rgb": (0.92, 0.91, 0.95),
        "crevice_rgb": (0.56, 0.55, 0.60),
        "roughness_range": (0.28, 0.52),
        "metallic_range": (0.10, 0.25),
        "ao_strength": 0.44,
        "normal_strength": 2.5,
        "seed": 1010,
    },
    "fur": {
        "pattern": "fur",
        "base_rgb": (0.82, 0.80, 0.78),
        "highlight_rgb": (0.94, 0.92, 0.90),
        "crevice_rgb": (0.60, 0.58, 0.56),
        "roughness_range": (0.78, 0.95),
        "metallic_range": (0.00, 0.02),
        "ao_strength": 0.48,
        "normal_strength": 2.4,
        "seed": 1011,
    },
    "scales": {
        "pattern": "scales",
        "base_rgb": (0.80, 0.84, 0.83),
        "highlight_rgb": (0.93, 0.96, 0.95),
        "crevice_rgb": (0.58, 0.62, 0.62),
        "roughness_range": (0.24, 0.46),
        "metallic_range": (0.18, 0.38),
        "ao_strength": 0.44,
        "normal_strength": 2.5,
        "seed": 1012,
    },
    "crystal": {
        "pattern": "crystal",
        "base_rgb": (0.86, 0.89, 0.94),
        "highlight_rgb": (0.97, 0.99, 1.00),
        "crevice_rgb": (0.68, 0.72, 0.80),
        "roughness_range": (0.08, 0.24),
        "metallic_range": (0.08, 0.22),
        "ao_strength": 0.22,
        "normal_strength": 2.2,
        "seed": 1013,
    },
    "glass": {
        "pattern": "glass",
        "base_rgb": (0.90, 0.94, 0.97),
        "highlight_rgb": (0.98, 1.00, 1.00),
        "crevice_rgb": (0.78, 0.84, 0.89),
        "roughness_range": (0.04, 0.14),
        "metallic_range": (0.04, 0.12),
        "ao_strength": 0.12,
        "normal_strength": 0.9,
        "seed": 1014,
    },
    "obsidian": {
        "pattern": "obsidian",
        "base_rgb": (0.76, 0.77, 0.81),
        "highlight_rgb": (0.91, 0.92, 0.96),
        "crevice_rgb": (0.54, 0.55, 0.60),
        "roughness_range": (0.12, 0.32),
        "metallic_range": (0.18, 0.38),
        "ao_strength": 0.36,
        "normal_strength": 2.2,
        "seed": 1015,
    },
    "eldritch": {
        "pattern": "eldritch",
        "base_rgb": (0.81, 0.78, 0.89),
        "highlight_rgb": (0.94, 0.91, 1.00),
        "crevice_rgb": (0.60, 0.56, 0.70),
        "roughness_range": (0.22, 0.54),
        "metallic_range": (0.24, 0.52),
        "ao_strength": 0.36,
        "normal_strength": 2.2,
        "seed": 1016,
    },
    "generic": {
        "pattern": "generic",
        "base_rgb": (0.84, 0.85, 0.86),
        "highlight_rgb": (0.95, 0.96, 0.97),
        "crevice_rgb": (0.66, 0.67, 0.69),
        "roughness_range": (0.45, 0.68),
        "metallic_range": (0.05, 0.15),
        "ao_strength": 0.30,
        "normal_strength": 1.6,
        "seed": 1017,
    },
    # --- 7 Asset Manifest Compound Profiles ---
    "forged_steel_blade": {
        "pattern": "brushed_metal",
        "base_rgb": (0.86, 0.87, 0.89),
        "highlight_rgb": (0.97, 0.98, 1.00),
        "crevice_rgb": (0.66, 0.67, 0.70),
        "roughness_range": (0.18, 0.34),
        "metallic_range": (0.88, 0.96),
        "ao_strength": 0.26,
        "normal_strength": 1.8,
        "seed": 2001,
    },
    "gunmetal_and_walnut": {
        "pattern": "brushed_metal",
        "base_rgb": (0.83, 0.83, 0.84),
        "highlight_rgb": (0.95, 0.95, 0.96),
        "crevice_rgb": (0.60, 0.59, 0.58),
        "roughness_range": (0.28, 0.52),
        "metallic_range": (0.65, 0.86),
        "ao_strength": 0.34,
        "normal_strength": 2.0,
        "seed": 2002,
    },
    "arcane_crystal_and_gold": {
        "pattern": "crystal",
        "base_rgb": (0.88, 0.88, 0.86),
        "highlight_rgb": (0.98, 0.98, 0.96),
        "crevice_rgb": (0.68, 0.67, 0.72),
        "roughness_range": (0.14, 0.32),
        "metallic_range": (0.62, 0.88),
        "ao_strength": 0.26,
        "normal_strength": 2.1,
        "seed": 2003,
    },
    "timber_leather_and_bone": {
        "pattern": "leather_pebble",
        "base_rgb": (0.84, 0.81, 0.77),
        "highlight_rgb": (0.95, 0.93, 0.89),
        "crevice_rgb": (0.60, 0.56, 0.52),
        "roughness_range": (0.58, 0.82),
        "metallic_range": (0.02, 0.08),
        "ao_strength": 0.40,
        "normal_strength": 2.3,
        "seed": 2004,
    },
    "cultural_armor_trim_sheet": {
        "pattern": "hybrid_trim",
        "base_rgb": (0.85, 0.84, 0.82),
        "highlight_rgb": (0.96, 0.95, 0.93),
        "crevice_rgb": (0.64, 0.62, 0.60),
        "roughness_range": (0.42, 0.76),
        "metallic_range": (0.10, 0.45),
        "ao_strength": 0.38,
        "normal_strength": 2.1,
        "seed": 2005,
    },
    "abyssal_biolum_scales": {
        "pattern": "scales",
        "base_rgb": (0.82, 0.87, 0.89),
        "highlight_rgb": (0.94, 0.98, 1.00),
        "crevice_rgb": (0.58, 0.65, 0.70),
        "roughness_range": (0.18, 0.40),
        "metallic_range": (0.30, 0.55),
        "ao_strength": 0.40,
        "normal_strength": 2.5,
        "seed": 2006,
    },
    "oni_obsidian_lacquer": {
        "pattern": "obsidian",
        "base_rgb": (0.82, 0.82, 0.85),
        "highlight_rgb": (0.95, 0.95, 0.98),
        "crevice_rgb": (0.58, 0.58, 0.64),
        "roughness_range": (0.18, 0.36),
        "metallic_range": (0.48, 0.68),
        "ao_strength": 0.32,
        "normal_strength": 2.0,
        "seed": 2007,
    },
    # --- 8 Biome Ground Terrain Profiles ---
    "terrain_grass": {
        "pattern": "terrain_grass",
        "base_rgb": (0.83, 0.87, 0.79),
        "highlight_rgb": (0.95, 0.98, 0.90),
        "crevice_rgb": (0.62, 0.64, 0.56),
        "roughness_range": (0.68, 0.92),
        "metallic_range": (0.00, 0.02),
        "ao_strength": 0.42,
        "normal_strength": 2.4,
        "seed": 3001,
    },
    "terrain_stone": {
        "pattern": "terrain_stone",
        "base_rgb": (0.82, 0.82, 0.83),
        "highlight_rgb": (0.94, 0.94, 0.95),
        "crevice_rgb": (0.59, 0.59, 0.62),
        "roughness_range": (0.70, 0.92),
        "metallic_range": (0.00, 0.04),
        "ao_strength": 0.48,
        "normal_strength": 2.6,
        "seed": 3002,
    },
    "terrain_sand": {
        "pattern": "terrain_sand",
        "base_rgb": (0.88, 0.85, 0.79),
        "highlight_rgb": (0.98, 0.96, 0.90),
        "crevice_rgb": (0.72, 0.67, 0.59),
        "roughness_range": (0.74, 0.94),
        "metallic_range": (0.00, 0.02),
        "ao_strength": 0.28,
        "normal_strength": 1.9,
        "seed": 3003,
    },
    "terrain_snow": {
        "pattern": "terrain_snow",
        "base_rgb": (0.91, 0.93, 0.97),
        "highlight_rgb": (0.98, 0.99, 1.00),
        "crevice_rgb": (0.78, 0.83, 0.90),
        "roughness_range": (0.40, 0.68),
        "metallic_range": (0.00, 0.04),
        "ao_strength": 0.22,
        "normal_strength": 1.5,
        "seed": 3004,
    },
    "terrain_ash": {
        "pattern": "terrain_ash",
        "base_rgb": (0.81, 0.81, 0.84),
        "highlight_rgb": (0.94, 0.93, 0.92),
        "crevice_rgb": (0.64, 0.63, 0.67),
        "roughness_range": (0.68, 0.92),
        "metallic_range": (0.02, 0.10),
        "ao_strength": 0.45,
        "normal_strength": 2.4,
        "seed": 3005,
    },
    "terrain_cobble": {
        "pattern": "terrain_cobble",
        "base_rgb": (0.82, 0.83, 0.84),
        "highlight_rgb": (0.94, 0.95, 0.95),
        "crevice_rgb": (0.57, 0.58, 0.60),
        "roughness_range": (0.58, 0.88),
        "metallic_range": (0.00, 0.05),
        "ao_strength": 0.50,
        "normal_strength": 2.7,
        "seed": 3006,
    },
    "terrain_swamp": {
        "pattern": "terrain_swamp",
        "base_rgb": (0.80, 0.85, 0.81),
        "highlight_rgb": (0.93, 0.96, 0.93),
        "crevice_rgb": (0.58, 0.63, 0.59),
        "roughness_range": (0.38, 0.78),
        "metallic_range": (0.00, 0.04),
        "ao_strength": 0.38,
        "normal_strength": 2.0,
        "seed": 3007,
    },
    "terrain_crystal": {
        "pattern": "terrain_crystal",
        "base_rgb": (0.86, 0.87, 0.94),
        "highlight_rgb": (0.97, 0.98, 1.00),
        "crevice_rgb": (0.67, 0.69, 0.80),
        "roughness_range": (0.18, 0.44),
        "metallic_range": (0.10, 0.24),
        "ao_strength": 0.26,
        "normal_strength": 2.4,
        "seed": 3008,
    },
}


def generate_profile_maps(
    profile_name: str,
    spec: dict[str, Any],
    size: int = TEXTURE_SIZE,
) -> tuple[Image.Image, Image.Image, Image.Image]:
    """Generate (albedo_img, orm_img, normal_img) for a single material profile."""
    height, detail, wear = _synthesize_pattern(
        size=size,
        pattern=str(spec.get("pattern", "generic")),
        seed=int(spec.get("seed", 1017)),
        params=spec,
    )

    base = np.array(spec["base_rgb"], dtype=np.float32)
    hi = np.array(spec["highlight_rgb"], dtype=np.float32)
    crev = np.array(spec["crevice_rgb"], dtype=np.float32)

    t_hi = np.clip((detail - 0.5) * 2.0, 0.0, 1.0)[..., None]
    t_cr = np.clip((0.5 - detail) * 1.4 + wear * 0.45, 0.0, 0.70)[..., None]

    albedo = base[None, None, :] * (1.0 - t_hi) + hi[None, None, :] * t_hi
    albedo = albedo * (1.0 - t_cr) + crev[None, None, :] * t_cr
    albedo = np.maximum(albedo, ALBEDO_FLOOR_RGB[None, None, :])
    albedo_u8 = np.clip(np.round(albedo * 255.0), 0, 255).astype(np.uint8)

    ao_strength = float(spec.get("ao_strength", 0.35))
    cavity = _compute_multi_radius_cavity(height)
    ao = np.clip(1.0 - ao_strength * (0.55 * (1.0 - height) + 0.95 * cavity + 0.35 * wear), 0.35, 1.0)

    r_min, r_max = spec.get("roughness_range", (0.4, 0.7))
    roughness = np.clip(r_min + (r_max - r_min) * (0.65 * (1.0 - detail) + 0.35 * wear), 0.04, 1.0)

    m_min, m_max = spec.get("metallic_range", (0.0, 0.1))
    metallic = np.clip(m_min + (m_max - m_min) * (1.0 - 0.35 * wear), 0.0, 1.0)

    orm = np.stack([ao, roughness, metallic], axis=-1)
    orm_u8 = np.clip(np.round(orm * 255.0), 0, 255).astype(np.uint8)

    normal_u8 = height_to_normal(height, strength=float(spec.get("normal_strength", 2.0)))

    return (
        Image.fromarray(albedo_u8, mode="RGB"),
        Image.fromarray(orm_u8, mode="RGB"),
        Image.fromarray(normal_u8, mode="RGB"),
    )


def generate_all(output_dir: Path = DEFAULT_OUTPUT_DIR, size: int = TEXTURE_SIZE) -> list[Path]:
    output_dir.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []
    for profile_name, spec in sorted(MATERIAL_PROFILES.items()):
        albedo_img, orm_img, normal_img = generate_profile_maps(profile_name, spec, size=size)
        for suffix, img in (
            ("albedo", albedo_img),
            ("orm", orm_img),
            ("normal", normal_img),
        ):
            out_path = output_dir / f"{profile_name}_{suffix}.png"
            img.save(out_path, format="PNG", optimize=True)
            written.append(out_path)
    return written


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate procedural PBR texture suite.")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUTPUT_DIR, help="Output directory")
    parser.add_argument("--size", type=int, default=TEXTURE_SIZE, help="Square texture resolution")
    args = parser.parse_args()

    written = generate_all(output_dir=args.out, size=args.size)
    print(f"Generated {len(written)} PNGs across {len(MATERIAL_PROFILES)} profiles in {args.out}")


if __name__ == "__main__":
    main()
