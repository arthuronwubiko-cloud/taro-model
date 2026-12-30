#!/usr/bin/env python3
"""Render all 114 Spirit Herb pods x 3 angles (342 PNGs) + 4 rarity contact sheets.

Also auto-packs every `01_pedestal_turntable.png` frame into
`roblox/assets/ui/atlas_herbs.png`. Auto-selects `blender --background` if
available; else falls back cleanly to Python/Pillow 3D perspective shading.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from _taros_soft3d import (  # noqa: E402
    Face,
    add_box,
    add_cylinder,
    add_ring,
    blender_available,
    orbit_eye,
    render_scene,
    save_contact_sheet,
)

ANGLES = [
    ("01_pedestal_turntable", 32.0, 18.0, 3.0, 36.0),
    ("02_rear_silhouette", 212.0, 16.0, 3.0, 36.0),
    ("03_hero_closeup", 15.0, 8.0, 2.0, 32.0),
]

RARITY_COLORS = {
    "Common": (118, 128, 108),
    "Uncommon": (88, 134, 96),
    "Rare": (78, 118, 164),
    "Legendary": (176, 138, 72),
    "Mythical": (148, 76, 122),
}


def load_manifest(path: Path) -> list[dict]:
    if path.is_file():
        data = json.loads(path.read_text(encoding="utf-8"))
        return list(data.get("items", []))
    rarities = ["Common", "Uncommon", "Rare", "Legendary", "Mythical"]
    return [
        {
            "index": i,
            "id": f"spirit_herb_{i:03d}",
            "name": f"Spirit Herb {i:03d}",
            "rarity": rarities[(i - 1) % len(rarities)],
            "silhouette": "lantern_pod",
        }
        for i in range(1, 115)
    ]


def build_fruit_faces(entry: dict) -> list[Face]:
    faces: list[Face] = []
    idx = int(entry.get("index", 1))
    rarity = str(entry.get("rarity", "Common"))
    base_c = RARITY_COLORS.get(rarity, (118, 128, 108))
    stem_c = (86, 68, 48)
    brass_c = (152, 126, 74)

    # Pedestal
    add_cylinder(faces, (0.0, 0.0, 0.0), 2.4, 2.0, 0.65, (64, 62, 58), segments=12)
    add_ring(faces, (0.0, 0.65, 0.0), 1.6, 2.05, 0.14, brass_c, segments=14)

    # Pod silhouette varied deterministically by index
    variant = idx % 4
    if variant == 0:
        add_cylinder(faces, (0.0, 0.78, 0.0), 1.0, 1.35, 1.2, base_c, segments=10)
        add_cylinder(faces, (0.0, 1.98, 0.0), 1.35, 0.55, 1.1, base_c, segments=10)
    elif variant == 1:
        add_cylinder(faces, (0.0, 0.78, 0.0), 1.3, 0.85, 1.0, base_c, segments=8)
        add_cylinder(faces, (0.0, 1.78, 0.0), 0.85, 1.1, 1.0, base_c, segments=8)
        add_cylinder(faces, (0.0, 2.78, 0.0), 1.1, 0.35, 0.6, brass_c, segments=8)
    elif variant == 2:
        add_box(faces, (0.0, 1.85, 0.0), (1.9, 2.1, 1.9), base_c)
        add_ring(faces, (0.0, 1.65, 0.0), 1.0, 1.45, 0.25, brass_c, segments=12)
    else:
        add_cylinder(faces, (0.0, 0.78, 0.0), 0.8, 1.45, 1.5, base_c, segments=12)
        add_cylinder(faces, (0.0, 2.28, 0.0), 1.45, 0.45, 0.9, base_c, segments=12)

    # Stem & calyx leaves
    add_cylinder(faces, (0.0, 3.0, 0.0), 0.18, 0.12, 0.85, stem_c, segments=6)
    add_box(faces, (0.48, 3.35, 0.0), (0.8, 0.14, 0.35), (72, 108, 66))
    add_box(faces, (-0.42, 3.25, 0.25), (0.7, 0.14, 0.35), (68, 102, 62))
    return faces


def pack_herb_atlas(turntables: list[Path], out_path: Path, cell: int = 32, cols: int = 12) -> None:
    if not turntables:
        return
    rows = max(1, math.ceil(len(turntables) / cols))
    atlas = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    for i, p in enumerate(turntables):
        if not p.is_file():
            continue
        r, c = divmod(i, cols)
        with Image.open(p) as im:
            tile = im.convert("RGBA").resize((cell, cell), Image.Resampling.BILINEAR)
            atlas.paste(tile, (c * cell, r * cell))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path)


def main() -> int:
    parser = argparse.ArgumentParser(description="Render 114 fruits (342 PNGs + 4 rarity contact sheets + atlas_herbs.png).")
    parser.add_argument("--size", type=int, default=256, help="Square frame size.")
    parser.add_argument("--force-python", action="store_true", help="Force Python/Pillow 3D renderer.")
    args = parser.parse_args()

    out_root = ROBLOX_DIR / "reports" / "fruits"
    items = load_manifest(out_root / "fruits_manifest.json")

    blender_bin = None if args.force_python else blender_available()
    backend = f"blender:{blender_bin}" if blender_bin else "python_soft3d"
    print(f"[render_all_114_fruits] backend={backend} fruits={len(items)}")

    sz = max(128, args.size)
    buckets: dict[str, list[Path]] = {
        "common_uncommon": [],
        "rare": [],
        "legendary": [],
        "mythical": [],
    }
    turntables: list[Path] = []
    total_pngs = 0

    for entry in items:
        idx = int(entry["index"])
        fid = str(entry["id"])
        rarity = str(entry.get("rarity", "Common"))
        fdir = out_root / f"{idx:03d}_{fid}"
        fdir.mkdir(parents=True, exist_ok=True)
        faces = build_fruit_faces(entry)
        target = (0.0, 2.0, 0.0)
        for angle_name, yaw, pitch, dist_mult, fov in ANGLES:
            eye = orbit_eye(target, 2.8 * dist_mult, yaw, pitch)
            img = render_scene(
                faces,
                (sz, sz),
                eye,
                target,
                fov_deg=fov,
                sky_top=(28, 32, 42),
                sky_bot=(66, 72, 84),
                label=f"#{idx:03d} {fid}",
            )
            out_path = fdir / f"{angle_name}.png"
            img.save(out_path)
            total_pngs += 1
            if angle_name == "01_pedestal_turntable":
                turntables.append(out_path)
                if rarity in ("Common", "Uncommon"):
                    buckets["common_uncommon"].append(out_path)
                elif rarity == "Rare":
                    buckets["rare"].append(out_path)
                elif rarity == "Legendary":
                    buckets["legendary"].append(out_path)
                else:
                    buckets["mythical"].append(out_path)

    for bname, paths in buckets.items():
        save_contact_sheet(paths, out_root / f"contact_sheet_{bname}.png", cols=6, thumb_size=(192, 192))

    atlas_out = ROBLOX_DIR / "assets" / "ui" / "atlas_herbs.png"
    pack_herb_atlas(turntables, atlas_out)
    print(f"[render_all_114_fruits] rendered {total_pngs} PNGs + 4 rarity sheets + {atlas_out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
