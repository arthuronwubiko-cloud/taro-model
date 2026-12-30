"""Shared deterministic pure-Python / Pillow 3D perspective shaded renderer.

Used as the cross-OS fallback whenever `blender --background` is unavailable.
Enforces matte PBR albedo clamping (sRGB <= 217) and produces clean geometry
silhouettes, directional lighting, ground/water planes, hitbox rings, and
scale mannequins.
"""

from __future__ import annotations

import math
import shutil
from pathlib import Path
from typing import Iterable, Sequence

from PIL import Image, ImageDraw

Vec3 = tuple[float, float, float]
RGB = tuple[int, int, int]
Face = tuple[list[Vec3], RGB]

MAX_SRGB = 217


def clamp_matte(color: RGB, min_val: int = 24, max_val: int = MAX_SRGB) -> RGB:
    return (
        max(min_val, min(max_val, int(color[0]))),
        max(min_val, min(max_val, int(color[1]))),
        max(min_val, min(max_val, int(color[2]))),
    )


def blender_available() -> str | None:
    return shutil.which("blender")


def _sub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross(a: Vec3, b: Vec3) -> Vec3:
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def _dot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _norm(v: Vec3) -> Vec3:
    ln = math.sqrt(_dot(v, v))
    if ln < 1e-8:
        return (0.0, 1.0, 0.0)
    return (v[0] / ln, v[1] / ln, v[2] / ln)


def make_camera(eye: Vec3, target: Vec3, fov_deg: float = 48.0):
    fwd = _norm(_sub(target, eye))
    world_up = (0.0, 1.0, 0.0)
    right = _cross(fwd, world_up)
    if _dot(right, right) < 1e-6:
        right = (1.0, 0.0, 0.0)
    else:
        right = _norm(right)
    up = _norm(_cross(right, fwd))
    fov_scale = 1.0 / math.tan(math.radians(max(20.0, min(95.0, fov_deg))) * 0.5)
    return eye, fwd, right, up, fov_scale


def add_box(faces: list[Face], center: Vec3, size: Vec3, color: RGB) -> None:
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    v = [
        (cx - hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz),
        (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz),
        (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz),
        (cx - hx, cy + hy, cz + hz),
    ]
    quads = [
        [v[0], v[1], v[2], v[3]],
        [v[5], v[4], v[7], v[6]],
        [v[4], v[0], v[3], v[7]],
        [v[1], v[5], v[6], v[2]],
        [v[3], v[2], v[6], v[7]],
        [v[4], v[5], v[1], v[0]],
    ]
    c = clamp_matte(color)
    for q in quads:
        faces.append((q, c))


def add_cylinder(
    faces: list[Face],
    base_center: Vec3,
    radius_bottom: float,
    radius_top: float,
    height: float,
    color: RGB,
    segments: int = 10,
) -> None:
    bx, by, bz = base_center
    c = clamp_matte(color)
    bot: list[Vec3] = []
    top: list[Vec3] = []
    for i in range(segments):
        a = (2.0 * math.pi * i) / segments
        ca, sa = math.cos(a), math.sin(a)
        bot.append((bx + ca * radius_bottom, by, bz + sa * radius_bottom))
        top.append((bx + ca * radius_top, by + height, bz + sa * radius_top))
    for i in range(segments):
        j = (i + 1) % segments
        faces.append(([bot[i], bot[j], top[j], top[i]], c))
    if radius_top > 0.01:
        faces.append((top, c))
    if radius_bottom > 0.01:
        faces.append((list(reversed(bot)), c))


def add_ring(
    faces: list[Face],
    center: Vec3,
    inner_r: float,
    outer_r: float,
    thickness: float,
    color: RGB,
    segments: int = 18,
) -> None:
    cx, cy, cz = center
    c = clamp_matte(color)
    y0, y1 = cy, cy + thickness
    for i in range(segments):
        a0 = (2.0 * math.pi * i) / segments
        a1 = (2.0 * math.pi * (i + 1)) / segments
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        p_in0 = (cx + c0 * inner_r, y1, cz + s0 * inner_r)
        p_out0 = (cx + c0 * outer_r, y1, cz + s0 * outer_r)
        p_out1 = (cx + c1 * outer_r, y1, cz + s1 * outer_r)
        p_in1 = (cx + c1 * inner_r, y1, cz + s1 * inner_r)
        faces.append(([p_in0, p_out0, p_out1, p_in1], c))
        if thickness > 0.05:
            q_out0 = (cx + c0 * outer_r, y0, cz + s0 * outer_r)
            q_out1 = (cx + c1 * outer_r, y0, cz + s1 * outer_r)
            faces.append(([q_out0, q_out1, p_out1, p_out0], c))


def add_scale_mannequin(faces: list[Face], pos: Vec3, height: float = 5.5) -> None:
    """R15 silhouette reference mannequin (5.5 studs tall)."""
    x, y, z = pos
    s = height / 5.5
    suit = (176, 172, 162)
    accent = (120, 96, 62)
    add_box(faces, (x - 0.55 * s, y + 1.0 * s, z), (0.8 * s, 2.0 * s, 0.8 * s), suit)
    add_box(faces, (x + 0.55 * s, y + 1.0 * s, z), (0.8 * s, 2.0 * s, 0.8 * s), suit)
    add_box(faces, (x, y + 3.0 * s, z), (1.9 * s, 2.0 * s, 1.0 * s), accent)
    add_box(faces, (x - 1.35 * s, y + 3.0 * s, z), (0.75 * s, 1.9 * s, 0.75 * s), suit)
    add_box(faces, (x + 1.35 * s, y + 3.0 * s, z), (0.75 * s, 1.9 * s, 0.75 * s), suit)
    add_box(faces, (x, y + 4.65 * s, z), (1.15 * s, 1.15 * s, 1.15 * s), suit)


def render_scene(
    faces: Sequence[Face],
    size: tuple[int, int],
    eye: Vec3,
    target: Vec3,
    fov_deg: float = 48.0,
    sky_top: RGB = (36, 48, 66),
    sky_bot: RGB = (108, 126, 148),
    key_dir: Vec3 = (0.58, 0.72, 0.38),
    label: str = "",
) -> Image.Image:
    w, h = size
    img = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(img)

    # Vertical sky gradient (matte sRGB <= 217)
    st = clamp_matte(sky_top, 10, MAX_SRGB)
    sb = clamp_matte(sky_bot, 10, MAX_SRGB)
    for row in range(h):
        t = row / max(1, h - 1)
        col = (
            int(st[0] + (sb[0] - st[0]) * t),
            int(st[1] + (sb[1] - st[1]) * t),
            int(st[2] + (sb[2] - st[2]) * t),
        )
        draw.line([(0, row), (w, row)], fill=col)

    cam_eye, fwd, right, up, fov_scale = make_camera(eye, target, fov_deg)
    k_dir = _norm(key_dir)
    half_w, half_h = w * 0.5, h * 0.5
    aspect = min(w, h) * 0.5 * fov_scale

    projected: list[tuple[float, list[tuple[float, float]], RGB, RGB]] = []
    for verts, base_col in faces:
        if len(verts) < 3:
            continue
        pts_2d: list[tuple[float, float]] = []
        depth_sum = 0.0
        clipped = False
        for v in verts:
            rel = _sub(v, cam_eye)
            z = _dot(rel, fwd)
            if z < 0.25:
                clipped = True
                break
            x = _dot(rel, right)
            y = _dot(rel, up)
            sx = half_w + (x / z) * aspect
            sy = half_h - (y / z) * aspect
            pts_2d.append((sx, sy))
            depth_sum += z
        if clipped:
            continue

        e1 = _sub(verts[1], verts[0])
        e2 = _sub(verts[2], verts[0])
        n = _norm(_cross(e1, e2))
        ndotl = abs(_dot(n, k_dir))
        hemi = 0.5 + 0.5 * abs(n[1])
        shade = 0.34 + 0.50 * ndotl + 0.16 * hemi
        lit = clamp_matte(
            (base_col[0] * shade, base_col[1] * shade, base_col[2] * shade),
            12,
            MAX_SRGB,
        )
        outline = clamp_matte((lit[0] * 0.72, lit[1] * 0.72, lit[2] * 0.72), 8, MAX_SRGB)
        projected.append((depth_sum / len(verts), pts_2d, lit, outline))

    projected.sort(key=lambda item: item[0], reverse=True)
    for _, pts_2d, lit, outline in projected:
        draw.polygon(pts_2d, fill=lit, outline=outline)

    if label:
        draw.rectangle([(6, 6), (min(w - 6, 12 + len(label) * 6), 24)], fill=(20, 22, 28))
        draw.text((10, 10), label, fill=(210, 198, 168))

    return img


def orbit_eye(target: Vec3, radius: float, yaw_deg: float, pitch_deg: float) -> Vec3:
    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    cp = math.cos(pitch)
    return (
        target[0] + math.sin(yaw) * cp * radius,
        target[1] + math.sin(pitch) * radius,
        target[2] + math.cos(yaw) * cp * radius,
    )


def save_contact_sheet(
    image_paths: Iterable[Path],
    out_path: Path,
    cols: int = 6,
    thumb_size: tuple[int, int] = (240, 180),
) -> None:
    paths = [p for p in image_paths if p.is_file()]
    if not paths:
        return
    rows = max(1, math.ceil(len(paths) / cols))
    tw, th = thumb_size
    sheet = Image.new("RGB", (cols * tw, rows * th), (24, 26, 32))
    for i, p in enumerate(paths):
        r, c = divmod(i, cols)
        with Image.open(p) as im:
            thumb = im.convert("RGB").resize((tw - 4, th - 4), Image.Resampling.BILINEAR)
            sheet.paste(thumb, (c * tw + 2, r * th + 2))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
