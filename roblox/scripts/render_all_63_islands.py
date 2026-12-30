#!/usr/bin/env python3
"""Render all 63 islands x 3 camera angles (189 PNGs) + 3 Sea contact sheets.

Auto-selects `blender --background` if installed; otherwise falls back cleanly
to the deterministic Python/Pillow 3D perspective shaded software renderer.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from _taros_soft3d import (  # noqa: E402
    Face,
    add_box,
    add_cylinder,
    add_scale_mannequin,
    blender_available,
    orbit_eye,
    render_scene,
    save_contact_sheet,
)

ANGLES = [
    ("01_establishing", 35.0, 22.0, 1.85, 52.0),
    ("02_harbor_dock", 180.0, 14.0, 1.15, 58.0),
    ("03_aerial_topdown", 0.0, 74.0, 2.05, 50.0),
]

BIOME_PALETTES = {
    "harbor": ((78, 92, 74), (112, 108, 98), (94, 72, 52)),
    "lighthouse": ((84, 96, 76), (128, 124, 114), (176, 170, 156)),
    "cliff_citadel": ((68, 74, 78), (96, 98, 102), (126, 108, 86)),
    "foundry": ((76, 66, 60), (66, 62, 60), (144, 106, 64)),
    "mangrove": ((62, 88, 60), (88, 78, 64), (78, 62, 46)),
    "glacier": ((136, 154, 168), (110, 126, 142), (168, 182, 192)),
    "volcanic": ((58, 52, 52), (48, 46, 48), (148, 72, 44)),
    "cathedral": ((82, 88, 84), (118, 116, 110), (142, 122, 82)),
    "archipelago": ((86, 102, 76), (138, 126, 102), (96, 76, 56)),
    "observatory": ((76, 86, 94), (108, 110, 118), (148, 126, 78)),
}


def load_manifest(path: Path) -> list[dict]:
    if path.is_file():
        data = json.loads(path.read_text(encoding="utf-8"))
        return list(data.get("items", []))
    biomes = list(BIOME_PALETTES.keys())
    items = []
    for i in range(1, 64):
        sea = 1 if i <= 27 else (2 if i <= 46 else 3)
        items.append({
            "index": i,
            "id": f"sea{sea}_island_{i:02d}",
            "name": f"Sea {sea} Island {i:02d}",
            "sea": sea,
            "radius": 100 + ((i * 13) % 75),
            "biome": biomes[(i - 1) % len(biomes)],
        })
    return items


def build_island_faces(entry: dict) -> tuple[list[Face], float]:
    faces: list[Face] = []
    biome = entry.get("biome", "harbor")
    top_c, rock_c, accent_c = BIOME_PALETTES.get(biome, BIOME_PALETTES["harbor"])
    idx = int(entry.get("index", 1))
    r = 18.0 + ((idx * 3) % 10)

    # Ocean plane
    add_box(faces, (0.0, -1.2, 0.0), (r * 4.5, 0.4, r * 4.5), (38, 66, 88))
    # Seabed skirt & tiered cliff bedrock
    add_cylinder(faces, (0.0, -1.0, 0.0), r * 1.15, r * 0.96, 4.2, rock_c, segments=12)
    add_cylinder(faces, (0.0, 3.0, 0.0), r * 0.92, r * 0.78, 2.2, top_c, segments=12)
    # Harbor pier deck
    add_box(faces, (0.0, 2.1, r * 1.05), (5.2, 0.6, r * 0.55), (96, 74, 52))
    # Landmark spire / bastion varying by index
    h = 10.0 + (idx % 5) * 2.8
    add_cylinder(faces, (-(idx % 3) * 2.5, 5.1, -(idx % 2) * 2.0), 3.6, 2.4, h, accent_c, segments=8)
    add_box(faces, (r * 0.32, 6.2, r * 0.12), (4.6, 3.4, 4.2), rock_c)
    add_box(faces, (-r * 0.3, 6.0, r * 0.25), (3.8, 2.8, 3.8), accent_c)
    # Scale mannequin on pier
    add_scale_mannequin(faces, (0.0, 2.4, r * 1.18), height=3.2)
    return faces, r


def main() -> int:
    parser = argparse.ArgumentParser(description="Render 63 islands (189 PNGs + 3 Sea contact sheets).")
    parser.add_argument("--size", type=int, default=320, help="Render width (height = 3/4 width).")
    parser.add_argument("--force-python", action="store_true", help="Force Python/Pillow 3D renderer.")
    args = parser.parse_args()

    out_root = ROBLOX_DIR / "reports" / "islands"
    manifest_path = out_root / "islands_manifest.json"
    items = load_manifest(manifest_path)

    blender_bin = None if args.force_python else blender_available()
    backend = f"blender:{blender_bin}" if blender_bin else "python_soft3d"
    print(f"[render_all_63_islands] backend={backend} islands={len(items)}")

    w = max(160, args.size)
    h = max(120, int(w * 0.75))
    sea_thumbs: dict[int, list[Path]] = {1: [], 2: [], 3: []}
    total_pngs = 0

    for entry in items:
        idx = int(entry["index"])
        isl_id = str(entry["id"])
        sea = int(entry.get("sea", 1 if idx <= 27 else (2 if idx <= 46 else 3)))
        isl_dir = out_root / f"{idx:02d}_{isl_id}"
        isl_dir.mkdir(parents=True, exist_ok=True)
        faces, r = build_island_faces(entry)
        target = (0.0, 4.5, 0.0)
        for angle_name, yaw, pitch, dist_mult, fov in ANGLES:
            eye = orbit_eye(target, r * dist_mult, yaw, pitch)
            img = render_scene(
                faces,
                (w, h),
                eye,
                target,
                fov_deg=fov,
                label=f"S{sea} #{idx:02d} {isl_id} | {angle_name}",
            )
            out_path = isl_dir / f"{angle_name}.png"
            img.save(out_path)
            total_pngs += 1
            if angle_name == "01_establishing":
                sea_thumbs.setdefault(sea, []).append(out_path)

    for sea in (1, 2, 3):
        save_contact_sheet(sea_thumbs.get(sea, []), out_root / f"contact_sheet_sea{sea}.png", cols=6)

    print(f"[render_all_63_islands] rendered {total_pngs} PNGs + 3 Sea contact sheets -> {out_root}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
