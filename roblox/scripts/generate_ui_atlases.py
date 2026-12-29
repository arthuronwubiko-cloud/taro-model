#!/usr/bin/env python3
"""Generate matte 9-slice Victorian Tarot UI borders and 2D PNG icon sprite atlases.

Pure Python stdlib (struct + zlib + math + re + hashlib + pathlib) — zero PIL dependency.
Outputs:
  - roblox/assets/ui/brass_frame_9slice.png        (64x64 oxidized-brass 9-slice border, alpha-bled)
  - roblox/assets/ui/parchment_frame_9slice.png    (64x64 deckle-parchment 9-slice border, alpha-bled)
  - roblox/assets/ui/atlas_herbs.png               (113 Spirit Herb icons, 12x10 x 32px = 384x320)
  - roblox/assets/ui/atlas_accessories.png         (60 Boss Accessory icons, 10x6 x 32px = 320x192)
  - roblox/assets/ui/atlas_weapons.png             (39 Weapon icons, 8x5 x 32px = 256x160)
  - roblox/src/shared/GeneratedAssets/ui_atlases.luau (--!strict ImageRectOffset/Size manifest)
"""

from __future__ import annotations

import hashlib
import math
import re
import struct
import zlib
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
OUT_IMG_DIR = REPO_ROOT / "assets" / "ui"
OUT_LUAU_FILE = REPO_ROOT / "src" / "shared" / "GeneratedAssets" / "ui_atlases.luau"

MAX_MATTE = 217
CELL_SIZE = 32


def clamp_byte(v: float, lo: int = 0, hi: int = MAX_MATTE) -> int:
    return max(lo, min(hi, int(round(v))))


def write_png_rgba(path: Path, width: int, height: int, pixels: bytearray) -> None:
    """Write an 8-bit RGBA PNG using only struct + zlib."""
    assert len(pixels) == width * height * 4
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # Filter type 0 (None)
        start = y * stride
        raw.extend(pixels[start : start + stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def alpha_bleed(pixels: bytearray, width: int, height: int, passes: int = 3) -> None:
    """Bleed RGB color of opaque edge pixels into adjacent alpha==0 pixels to prevent dark fringes."""
    for _ in range(passes):
        updates: list[tuple[int, int, int, int]] = []
        for y in range(height):
            for x in range(width):
                idx = (y * width + x) * 4
                if pixels[idx + 3] > 0:
                    continue
                sr = sg = sb = cnt = 0
                for dy in (-1, 0, 1):
                    ny = y + dy
                    if ny < 0 or ny >= height:
                        continue
                    for dx in (-1, 0, 1):
                        nx = x + dx
                        if nx < 0 or nx >= width or (dx == 0 and dy == 0):
                            continue
                        nidx = (ny * width + nx) * 4
                        if pixels[nidx + 3] > 0:
                            sr += pixels[nidx]
                            sg += pixels[nidx + 1]
                            sb += pixels[nidx + 2]
                            cnt += 1
                if cnt > 0:
                    updates.append((idx, clamp_byte(sr / cnt), clamp_byte(sg / cnt), clamp_byte(sb / cnt)))
        for idx, r, g, b in updates:
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            # Keep alpha strictly 0 so pixel stays transparent while sampling clean RGB


def set_px(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, a: int) -> None:
    if 0 <= x < w and 0 <= y < h:
        idx = (y * w + x) * 4
        buf[idx] = clamp_byte(r)
        buf[idx + 1] = clamp_byte(g)
        buf[idx + 2] = clamp_byte(b)
        buf[idx + 3] = max(0, min(255, int(a)))


def blend_px(buf: bytearray, w: int, h: int, x: int, y: int, r: int, g: int, b: int, a: int) -> None:
    if 0 <= x < w and 0 <= y < h and a > 0:
        idx = (y * w + x) * 4
        sa = max(0.0, min(1.0, a / 255.0))
        da = buf[idx + 3] / 255.0
        oa = sa + da * (1.0 - sa)
        if oa > 0:
            buf[idx] = clamp_byte((clamp_byte(r) * sa + buf[idx] * da * (1.0 - sa)) / oa)
            buf[idx + 1] = clamp_byte((clamp_byte(g) * sa + buf[idx + 1] * da * (1.0 - sa)) / oa)
            buf[idx + 2] = clamp_byte((clamp_byte(b) * sa + buf[idx + 2] * da * (1.0 - sa)) / oa)
            buf[idx + 3] = max(0, min(255, int(round(oa * 255.0))))


def make_brass_9slice(size: int = 64) -> bytearray:
    buf = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            dx = min(x, size - 1 - x)
            dy = min(y, size - 1 - y)
            d = min(dx, dy)
            corner_dist = math.hypot(dx, dy)

            # Outer oxidized brass trim + recessed slate channel + inner gold pinstripe
            if d < 1:
                continue
            elif d == 1 or d == 2:
                # Chamfered outer bezel (clip 1px corner notch for antique frame silhouette)
                if dx + dy < 4:
                    continue
                sh = 1.0 - 0.14 * ((x + y) / (2 * size))
                set_px(buf, size, size, x, y, int(138 * sh), int(112 * sh), int(58 * sh), 255)
            elif d == 3:
                set_px(buf, size, size, x, y, 64, 52, 34, 255)
            elif d == 4 or d == 5:
                # Brushed brass body
                grain = math.sin((x * 0.7 if dy < dx else y * 0.7) * 1.1) * 10
                set_px(buf, size, size, x, y, int(168 + grain), int(136 + grain), int(64 + grain * 0.5), 255)
            elif d == 6:
                set_px(buf, size, size, x, y, 42, 38, 44, 255)
            elif d == 7:
                # Fine inner filigree hairline
                set_px(buf, size, size, x, y, 128, 108, 62, 215)
            else:
                # Semi-translucent dark-slate interior fill
                set_px(buf, size, size, x, y, 26, 24, 31, 18)

            # Corner rosette studs inside 9-slice margin
            if dx <= 11 and dy <= 11 and abs(corner_dist - 8.5) <= 2.2:
                if dx >= 4 and dy >= 4:
                    set_px(buf, size, size, x, y, 198, 168, 86, 255)
            elif dx <= 12 and dy <= 12 and corner_dist <= 6.2 and dx >= 3 and dy >= 3:
                set_px(buf, size, size, x, y, 184, 152, 74, 255)

            # Tiny edge diamond rivets at midpoints
            mid = size // 2
            if d in (4, 5) and (abs(x - mid) <= 1 and dy <= 6 or abs(y - mid) <= 1 and dx <= 6):
                set_px(buf, size, size, x, y, 204, 176, 94, 255)

    alpha_bleed(buf, size, size, passes=3)
    return buf


def make_parchment_9slice(size: int = 64) -> bytearray:
    buf = bytearray(size * size * 4)
    for y in range(size):
        for x in range(size):
            dx = min(x, size - 1 - x)
            dy = min(y, size - 1 - y)
            d = min(dx, dy)
            # Subtle deterministic deckle jitter along the outer 3px edge
            wave = math.sin(x * 0.45 + y * 0.31) * 0.8 + math.cos(x * 0.9 - y * 0.7) * 0.5
            edge = d + wave
            if edge < 1.8:
                continue
            fiber = math.sin(x * 0.6) * math.cos(y * 0.5) * 6.0
            if edge < 3.6:
                # Deckled burnt-sepia edge
                set_px(buf, size, size, x, y, int(134 + fiber), int(112 + fiber), int(82 + fiber), 240)
            elif edge < 6.0:
                set_px(buf, size, size, x, y, int(186 + fiber), int(168 + fiber), int(132 + fiber), 255)
            elif edge < 7.2:
                # Hairline sepia border ink
                set_px(buf, size, size, x, y, 92, 74, 52, 220)
            else:
                set_px(buf, size, size, x, y, int(198 + fiber * 0.6), int(184 + fiber * 0.6), int(148 + fiber * 0.6), 215)

    alpha_bleed(buf, size, size, passes=3)
    return buf


def deterministic_palette(seed_id: str, family: str) -> tuple[tuple[int, int, int], tuple[int, int, int]]:
    h = hashlib.sha256(f"{family}:{seed_id}".encode("utf-8")).digest()
    if family == "herb":
        # Rich botanical / alchemical matte hues
        hue_presets = [
            (74, 168, 108),
            (168, 86, 134),
            (78, 144, 192),
            (196, 146, 58),
            (132, 92, 184),
            (178, 78, 68),
            (68, 164, 158),
            (142, 174, 72),
        ]
    elif family == "accessory":
        hue_presets = [
            (184, 150, 68),
            (142, 148, 166),
            (174, 76, 84),
            (86, 136, 178),
            (144, 98, 168),
            (126, 158, 128),
        ]
    else:
        hue_presets = [
            (166, 172, 184),
            (176, 142, 68),
            (128, 146, 172),
            (158, 92, 74),
            (116, 138, 132),
            (162, 118, 164),
        ]
    base = hue_presets[h[0] % len(hue_presets)]
    jit = ((h[1] % 27) - 13, (h[2] % 27) - 13, (h[3] % 27) - 13)
    primary = (clamp_byte(base[0] + jit[0], 36, 208), clamp_byte(base[1] + jit[1], 36, 208), clamp_byte(base[2] + jit[2], 36, 208))
    accent = (clamp_byte(primary[0] + 24, 52, MAX_MATTE), clamp_byte(primary[1] + 22, 52, MAX_MATTE), clamp_byte(primary[2] + 18, 52, MAX_MATTE))
    return primary, accent


def draw_herb_icon(buf: bytearray, atlas_w: int, atlas_h: int, ox: int, oy: int, herb_id: str) -> None:
    col, hi = deterministic_palette(herb_id, "herb")
    variant = hashlib.sha256(herb_id.encode("utf-8")).digest()[4] % 4
    cx, cy = 15.5, 16.0
    for ly in range(CELL_SIZE):
        for lx in range(CELL_SIZE):
            dx = (lx - cx) / 11.0
            dy = (ly - cy) / 11.5
            r = math.hypot(dx, dy)
            # Subtle circular brass seal backing
            if 0.86 <= r <= 0.98:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 124, 102, 58, 220)
                continue
            if r < 0.86:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 24, 22, 30, 175)

            in_shape = False
            is_hi = False
            if variant == 0:
                # Dual botanical leaf
                a = math.atan2(dy, dx)
                leaf = (dx * dx * 1.4 + (dy + 0.1) ** 2 < 0.52) and (abs(dx) < 0.58 - abs(dy) * 0.25)
                stem = abs(dx) < 0.08 and dy > 0.15 and dy < 0.78
                in_shape = leaf or stem
                is_hi = leaf and (dx < -0.05 and dy < 0.05) and r < 0.65
                if stem and not leaf:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 118, 96, 62, 255)
                    continue
                _ = a
            elif variant == 1:
                # Apothecary teardrop fruit / bulb
                bulb = ((dx) ** 2 + (dy - 0.12) ** 2 < 0.42) or (abs(dx) < 0.22 * (1.0 - max(0.0, -dy)) and -0.68 <= dy <= 0.0)
                crown = abs(dx) < 0.34 and -0.78 <= dy <= -0.58
                in_shape = bulb
                is_hi = bulb and (dx + dy) < -0.15 and r < 0.56
                if crown:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 168, 138, 66, 255)
                    continue
            elif variant == 2:
                # Faceted crystal herb pod
                diamond = abs(dx) * 1.35 + abs(dy) * 0.95 < 0.78
                in_shape = diamond
                is_hi = diamond and (dx < 0.0 and dy < 0.15)
            else:
                # Blossom / lotus calyx
                a = math.atan2(dy, dx)
                petal_r = 0.46 + 0.24 * math.cos(5.0 * a)
                in_shape = r < petal_r
                is_hi = r < 0.24

            if in_shape:
                c = hi if is_hi else col
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, c[0], c[1], c[2], 255)


def draw_accessory_icon(buf: bytearray, atlas_w: int, atlas_h: int, ox: int, oy: int, acc_id: str) -> None:
    col, hi = deterministic_palette(acc_id, "accessory")
    variant = hashlib.sha256(acc_id.encode("utf-8")).digest()[5] % 4
    cx, cy = 15.5, 15.5
    for ly in range(CELL_SIZE):
        for lx in range(CELL_SIZE):
            dx = (lx - cx) / 11.5
            dy = (ly - cy) / 11.5
            r = math.hypot(dx, dy)
            if r < 0.88:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 26, 24, 32, 165)

            in_main = False
            in_gem = False
            if variant == 0:
                # Signet ring
                in_main = (0.34 <= r <= 0.62) and dy > -0.45
                in_gem = math.hypot(dx, dy + 0.42) < 0.25
            elif variant == 1:
                # Heraldic crown
                band = abs(dx) < 0.68 and 0.15 <= dy <= 0.56
                spike = abs(dx) < 0.66 and dy >= -0.48 and dy < 0.15 and ((abs(dx) < 0.18) or (abs(abs(dx) - 0.52) < 0.16))
                in_main = band or spike
                in_gem = math.hypot(dx, dy - 0.34) < 0.14
            elif variant == 2:
                # Victorian cloak clasp / medallion
                in_main = 0.46 <= r <= 0.72
                in_gem = r < 0.34 and (abs(dx) + abs(dy) < 0.46)
            else:
                # Talisman shield badge
                shield = abs(dx) < (0.64 - max(0.0, dy) * 0.55) and -0.62 <= dy <= 0.68
                in_main = shield
                in_gem = abs(dx) < 0.16 and -0.30 <= dy <= 0.34 or (abs(dy) < 0.14 and -0.32 <= dx <= 0.32)

            if in_gem:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, hi[0], hi[1], hi[2], 255)
            elif in_main:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, col[0], col[1], col[2], 255)


def draw_weapon_icon(buf: bytearray, atlas_w: int, atlas_h: int, ox: int, oy: int, wpn_id: str) -> None:
    col, hi = deterministic_palette(wpn_id, "weapon")
    variant = hashlib.sha256(wpn_id.encode("utf-8")).digest()[6] % 4
    cx, cy = 15.5, 15.5
    for ly in range(CELL_SIZE):
        for lx in range(CELL_SIZE):
            dx = (lx - cx) / 11.5
            dy = (ly - cy) / 11.5
            # Diagonal coordinate frame for weapons
            u = (dx - dy) * 0.7071
            v = (dx + dy) * 0.7071
            r = math.hypot(dx, dy)
            if 0.88 <= r <= 0.96:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 84, 72, 54, 180)
                continue
            if r < 0.88:
                blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 22, 20, 28, 175)

            if variant == 0:
                # Saber / rapier blade
                blade = abs(v) < (0.14 - u * 0.06) and -0.18 <= u <= 0.78
                guard = abs(v) < 0.34 and -0.26 <= u <= -0.14
                hilt = abs(v) < 0.09 and -0.68 <= u <= -0.26
                if blade:
                    c = hi if v < 0 else col
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, c[0], c[1], c[2], 255)
                elif guard:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 168, 134, 62, 255)
                elif hilt:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 92, 66, 46, 255)
            elif variant == 1:
                # Halberd / polearm
                shaft = abs(v) < 0.06 and -0.78 <= u <= 0.72
                head = u >= 0.32 and u <= 0.78 and (abs(v) < 0.14 or (v > 0 and v < 0.44 and abs(u - 0.50) < 0.18))
                if head:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, hi[0], hi[1], hi[2], 255)
                elif shaft:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 118, 92, 62, 255)
            elif variant == 2:
                # Victorian flintlock pistol
                barrel = -0.12 <= dx <= 0.74 and -0.32 <= dy <= -0.10
                stock = -0.68 <= dx <= 0.14 and -0.26 <= dy <= 0.06
                grip = -0.66 <= dx <= -0.32 and -0.02 <= dy <= 0.52 and (dx + dy * 0.4 < -0.24)
                if barrel:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, col[0], col[1], col[2], 255)
                elif stock or grip:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 134, 96, 56, 255)
            else:
                # Heavy greatsword / anchor blade
                blade = abs(v) < 0.22 and -0.10 <= u <= 0.76
                guard = abs(v) < 0.42 and -0.24 <= u <= -0.10
                hilt = abs(v) < 0.10 and -0.72 <= u <= -0.24
                if blade:
                    c = hi if abs(v) < 0.07 else col
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, c[0], c[1], c[2], 255)
                elif guard:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 178, 144, 68, 255)
                elif hilt:
                    blend_px(buf, atlas_w, atlas_h, ox + lx, oy + ly, 84, 64, 48, 255)


def extract_ids_from_files(paths: list[Path], target_count: int, prefix: str) -> list[str]:
    seen: list[str] = []
    seen_set: set[str] = set()
    id_re = re.compile(r'\bid\s*=\s*"([^"]+)"')
    for p in paths:
        if not p.exists():
            continue
        text = p.read_text(encoding="utf-8")
        for m in id_re.finditer(text):
            val = m.group(1).strip()
            if val and val not in seen_set and len(val) <= 64:
                seen_set.add(val)
                seen.append(val)
    if len(seen) > target_count:
        seen = seen[:target_count]
    i = 1
    while len(seen) < target_count:
        cand = f"{prefix}_{i:03d}"
        if cand not in seen_set:
            seen_set.add(cand)
            seen.append(cand)
        i += 1
    return seen


def build_atlas(
    ids: list[str],
    cols: int,
    rows: int,
    family: str,
    draw_fn,
) -> tuple[bytearray, int, int, list[tuple[str, int, int]]]:
    w = cols * CELL_SIZE
    h = rows * CELL_SIZE
    buf = bytearray(w * h * 4)
    entries: list[tuple[str, int, int]] = []
    for idx, item_id in enumerate(ids):
        col = idx % cols
        row = idx // cols
        ox = col * CELL_SIZE
        oy = row * CELL_SIZE
        draw_fn(buf, w, h, ox, oy, item_id)
        entries.append((item_id, ox, oy))
    alpha_bleed(buf, w, h, passes=2)
    return buf, w, h, entries


def emit_luau_manifest(
    herb_entries: list[tuple[str, int, int]],
    acc_entries: list[tuple[str, int, int]],
    wpn_entries: list[tuple[str, int, int]],
) -> None:
    lines: list[str] = [
        "--!strict",
        "-- AUTO-GENERATED by roblox/scripts/generate_ui_atlases.py (pure stdlib PNG pipeline).",
        "-- 9-slice oxidized-brass & deckle-parchment borders + 2D sprite atlas ImageRect tables.",
        "-- Replace rbxasset:// local preview URIs with published rbxassetid:// after Asphalt sync.",
        "",
        "export type SpriteRect = {",
        "\timage: string,",
        "\toffset: Vector2,",
        "\tsize: Vector2,",
        "}",
        "",
        "export type NineSliceDef = {",
        "\timage: string,",
        "\timageSize: Vector2,",
        "\tsliceCenter: Rect,",
        "\tsliceScale: number,",
        "}",
        "",
        "local UIAtlases = {}",
        "",
        'local HERB_ATLAS_URI = "rbxasset://taros_ui/atlas_herbs.png"',
        'local ACC_ATLAS_URI = "rbxasset://taros_ui/atlas_accessories.png"',
        'local WPN_ATLAS_URI = "rbxasset://taros_ui/atlas_weapons.png"',
        "",
        "UIAtlases.CELL_SIZE = 32",
        "UIAtlases.MAX_LIVE_VIEWPORT_FRAMES = 3",
        "",
        "UIAtlases.NINE_SLICE = {",
        "\tBrassFrame = {",
        '\t\timage = "rbxasset://taros_ui/brass_frame_9slice.png",',
        "\t\timageSize = Vector2.new(64, 64),",
        "\t\tsliceCenter = Rect.new(14, 14, 50, 50),",
        "\t\tsliceScale = 1,",
        "\t} :: NineSliceDef,",
        "\tParchmentFrame = {",
        '\t\timage = "rbxasset://taros_ui/parchment_frame_9slice.png",',
        "\t\timageSize = Vector2.new(64, 64),",
        "\t\tsliceCenter = Rect.new(10, 10, 54, 54),",
        "\t\tsliceScale = 1,",
        "\t} :: NineSliceDef,",
        "}",
        "",
        "UIAtlases.ATLAS_META = {",
        "\therbs = { uri = HERB_ATLAS_URI, width = 384, height = 320, cols = 12, rows = 10, count = " + str(len(herb_entries)) + " },",
        "\taccessories = { uri = ACC_ATLAS_URI, width = 320, height = 192, cols = 10, rows = 6, count = " + str(len(acc_entries)) + " },",
        "\tweapons = { uri = WPN_ATLAS_URI, width = 256, height = 160, cols = 8, rows = 5, count = " + str(len(wpn_entries)) + " },",
        "}",
        "",
    ]

    def append_map(name: str, uri_const: str, entries: list[tuple[str, int, int]]) -> None:
        lines.append(f"UIAtlases.{name} = {{")
        for item_id, ox, oy in entries:
            safe_key = item_id.replace("\\", "\\\\").replace('"', '\\"')
            lines.append(f'\t["{safe_key}"] = {{ image = {uri_const}, offset = Vector2.new({ox}, {oy}), size = Vector2.new(32, 32) }},')
        lines.append("} :: { [string]: SpriteRect }")
        lines.append("")

    append_map("HERB_ICONS", "HERB_ATLAS_URI", herb_entries)
    append_map("ACCESSORY_ICONS", "ACC_ATLAS_URI", acc_entries)
    append_map("WEAPON_ICONS", "WPN_ATLAS_URI", wpn_entries)

    lines.extend([
        "function UIAtlases.getHerbIcon(herbId: string): SpriteRect?",
        "\treturn UIAtlases.HERB_ICONS[herbId]",
        "end",
        "",
        "function UIAtlases.getAccessoryIcon(accessoryId: string): SpriteRect?",
        "\treturn UIAtlases.ACCESSORY_ICONS[accessoryId]",
        "end",
        "",
        "function UIAtlases.getWeaponIcon(weaponId: string): SpriteRect?",
        "\treturn UIAtlases.WEAPON_ICONS[weaponId]",
        "end",
        "",
        "function UIAtlases.applySprite(img: ImageLabel, rect: SpriteRect?): boolean",
        "\tif not rect then",
        "\t\treturn false",
        "\tend",
        "\timg.Image = rect.image",
        "\timg.ImageRectOffset = rect.offset",
        "\timg.ImageRectSize = rect.size",
        "\treturn true",
        "end",
        "",
        "return UIAtlases",
        "",
    ])

    OUT_LUAU_FILE.parent.mkdir(parents=True, exist_ok=True)
    OUT_LUAU_FILE.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    OUT_IMG_DIR.mkdir(parents=True, exist_ok=True)

    brass = make_brass_9slice(64)
    write_png_rgba(OUT_IMG_DIR / "brass_frame_9slice.png", 64, 64, brass)

    parchment = make_parchment_9slice(64)
    write_png_rgba(OUT_IMG_DIR / "parchment_frame_9slice.png", 64, 64, parchment)

    herb_files = [
        REPO_ROOT / "src" / "shared" / "Herbs" / "Herbs_Common_Uncommon.luau",
        REPO_ROOT / "src" / "shared" / "Herbs" / "Herbs_Rare.luau",
        REPO_ROOT / "src" / "shared" / "Herbs" / "Herbs_Legendary_Mythical.luau",
        REPO_ROOT / "src" / "shared" / "SpiritHerbRegistry.luau",
    ]
    herb_ids = extract_ids_from_files(herb_files, 113, "herb")
    herb_buf, hw, hh, herb_entries = build_atlas(herb_ids, 12, 10, "herb", draw_herb_icon)
    write_png_rgba(OUT_IMG_DIR / "atlas_herbs.png", hw, hh, herb_buf)

    acc_ids = extract_ids_from_files([REPO_ROOT / "src" / "shared" / "BossAccessoryRegistry.luau"], 60, "boss_acc")
    acc_buf, aw, ah, acc_entries = build_atlas(acc_ids, 10, 6, "accessory", draw_accessory_icon)
    write_png_rgba(OUT_IMG_DIR / "atlas_accessories.png", aw, ah, acc_buf)

    wpn_ids = extract_ids_from_files([REPO_ROOT / "src" / "shared" / "WeaponsCatalog.luau"], 39, "weapon")
    wpn_buf, ww, wh, wpn_entries = build_atlas(wpn_ids, 8, 5, "weapon", draw_weapon_icon)
    write_png_rgba(OUT_IMG_DIR / "atlas_weapons.png", ww, wh, wpn_buf)

    emit_luau_manifest(herb_entries, acc_entries, wpn_entries)

    print(
        f"[ui_atlases] Generated 5 PNGs + manifest: "
        f"herbs={len(herb_entries)} ({hw}x{hh}), "
        f"accessories={len(acc_entries)} ({aw}x{ah}), "
        f"weapons={len(wpn_entries)} ({ww}x{wh}), "
        f"9slice=brass+parchment (64x64)"
    )


if __name__ == "__main__":
    main()
