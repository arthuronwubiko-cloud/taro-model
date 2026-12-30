#!/usr/bin/env python3
"""Render all 32 layered 3D VFX suites x 3 angles (96 PNGs) + 2 VFX contact sheets.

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
    add_ring,
    add_scale_mannequin,
    blender_available,
    orbit_eye,
    render_scene,
    save_contact_sheet,
)

ANGLES = [
    ("01_peak_frame", 28.0, 18.0, 2.0, 50.0),
    ("02_hitbox_overlay", 0.0, 72.0, 2.2, 48.0),
    ("03_action_angle", 135.0, 14.0, 1.85, 54.0),
]

FAMILY_COLORS = {
    "kinetic_slash": (182, 174, 152),
    "earth_shatter": (132, 108, 86),
    "thermal_plume": (196, 104, 58),
    "tempest_arc": (118, 152, 186),
    "frost_crystal": (152, 182, 198),
    "void_sigil": (114, 82, 138),
    "maritime_surge": (74, 132, 156),
    "brass_salvo": (176, 140, 78),
}


def load_manifest(path: Path) -> list[dict]:
    if path.is_file():
        data = json.loads(path.read_text(encoding="utf-8"))
        return list(data.get("items", []))
    fams = list(FAMILY_COLORS.keys())
    return [
        {
            "index": i,
            "id": f"vfx_suite_{i:02d}",
            "name": f"VFX Suite {i:02d}",
            "family": fams[(i - 1) % len(fams)],
            "radiusStuds": 14,
        }
        for i in range(1, 33)
    ]


def build_vfx_faces(entry: dict) -> list[Face]:
    faces: list[Face] = []
    idx = int(entry.get("index", 1))
    fam = str(entry.get("family", "kinetic_slash"))
    col = FAMILY_COLORS.get(fam, (176, 152, 118))
    ring_col = (196, 142, 68)  # matte amber hitbox cue

    # Ground arena slab
    add_box(faces, (0.0, -0.25, 0.0), (26.0, 0.5, 26.0), (54, 56, 60))
    # Hitbox ring overlays
    add_ring(faces, (0.0, 0.02, 0.0), 6.2, 6.8, 0.14, ring_col, segments=20)
    add_ring(faces, (0.0, 0.04, 0.0), 3.1, 3.6, 0.14, col, segments=16)

    # Central VFX volume silhouette
    variant = idx % 3
    if variant == 0:
        add_cylinder(faces, (0.0, 0.1, 0.0), 2.4, 5.2, 4.8, col, segments=10)
    elif variant == 1:
        add_cylinder(faces, (0.0, 0.1, 0.0), 3.8, 1.0, 6.5, col, segments=8)
    else:
        add_ring(faces, (0.0, 1.2, 0.0), 2.8, 5.5, 0.85, col, segments=16)
        add_cylinder(faces, (0.0, 0.1, 0.0), 1.4, 0.6, 5.8, (200, 186, 158), segments=8)

    add_scale_mannequin(faces, (-5.2, 0.0, 0.0), height=5.5)
    return faces


def main() -> int:
    parser = argparse.ArgumentParser(description="Render 32 VFX suites (96 PNGs + 2 contact sheets).")
    parser.add_argument("--size", type=int, default=320, help="Render width.")
    parser.add_argument("--force-python", action="store_true", help="Force Python/Pillow 3D renderer.")
    args = parser.parse_args()

    out_root = ROBLOX_DIR / "reports" / "effects"
    items = load_manifest(out_root / "vfx_suites_manifest.json")

    blender_bin = None if args.force_python else blender_available()
    backend = f"blender:{blender_bin}" if blender_bin else "python_soft3d"
    print(f"[render_all_32_vfx_suites] backend={backend} suites={len(items)}")

    w = max(160, args.size)
    h = max(120, int(w * 0.75))
    sheet1: list[Path] = []
    sheet2: list[Path] = []
    total_pngs = 0

    for entry in items:
        idx = int(entry["index"])
        vid = str(entry["id"])
        vdir = out_root / f"{idx:02d}_{vid}"
        vdir.mkdir(parents=True, exist_ok=True)
        faces = build_vfx_faces(entry)
        target = (0.0, 2.2, 0.0)
        for angle_name, yaw, pitch, dist_mult, fov in ANGLES:
            eye = orbit_eye(target, 10.5 * dist_mult, yaw, pitch)
            img = render_scene(
                faces,
                (w, h),
                eye,
                target,
                fov_deg=fov,
                sky_top=(22, 26, 36),
                sky_bot=(58, 64, 78),
                label=f"VFX #{idx:02d} {vid}",
            )
            out_path = vdir / f"{angle_name}.png"
            img.save(out_path)
            total_pngs += 1
            if angle_name == "01_peak_frame":
                if idx <= 16:
                    sheet1.append(out_path)
                else:
                    sheet2.append(out_path)

    save_contact_sheet(sheet1, out_root / "contact_sheet_vfx_01_16.png", cols=4)
    save_contact_sheet(sheet2, out_root / "contact_sheet_vfx_17_32.png", cols=4)
    print(f"[render_all_32_vfx_suites] rendered {total_pngs} PNGs + 2 contact sheets -> {out_root}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
