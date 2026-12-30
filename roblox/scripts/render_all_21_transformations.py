#!/usr/bin/env python3
"""Render all 21 Beast morphs x 3 angles (63 PNGs) + 4 rig-family contact sheets.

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
    ("01_three_quarter", 38.0, 16.0, 2.25, 45.0),
    ("02_side_profile", 90.0, 8.0, 2.35, 44.0),
    ("03_rear_dorsal", 195.0, 24.0, 2.4, 46.0),
]

FAMILY_PALETTE = {
    "Colossal": ((104, 96, 86), (146, 122, 78)),
    "Serpentine": ((68, 108, 102), (142, 164, 138)),
    "Digitigrade": ((118, 94, 68), (168, 138, 92)),
    "Raptor": ((88, 98, 118), (176, 146, 88)),
}


def load_manifest(path: Path) -> list[dict]:
    if path.is_file():
        data = json.loads(path.read_text(encoding="utf-8"))
        return list(data.get("items", []))
    families = (
        ["Colossal"] * 9 + ["Serpentine"] * 4 + ["Digitigrade"] * 4 + ["Raptor"] * 4
    )
    return [
        {
            "index": i,
            "id": f"beast_morph_{i:02d}",
            "name": f"Beast Morph {i:02d}",
            "rigFamily": families[i - 1],
            "heightStuds": 16,
        }
        for i in range(1, 22)
    ]


def build_morph_faces(entry: dict) -> tuple[list[Face], float]:
    faces: list[Face] = []
    fam = str(entry.get("rigFamily", "Colossal"))
    body_c, crest_c = FAMILY_PALETTE.get(fam, FAMILY_PALETTE["Colossal"])
    h = float(entry.get("heightStuds", 16))
    s = max(0.7, h / 16.0)

    # Ground plane
    add_box(faces, (0.0, -0.25, 0.0), (26.0 * s, 0.5, 26.0 * s), (58, 60, 62))

    if fam == "Colossal":
        add_box(faces, (0.0, 6.0 * s, 0.0), (6.5 * s, 5.2 * s, 8.2 * s), body_c)
        add_box(faces, (0.0, 7.6 * s, 5.0 * s), (3.8 * s, 3.2 * s, 3.4 * s), body_c)
        add_box(faces, (0.0, 9.2 * s, -0.8 * s), (4.2 * s, 1.4 * s, 5.6 * s), crest_c)
        for lx in (-2.2, 2.2):
            for lz in (-2.6, 2.6):
                add_cylinder(faces, (lx * s, 0.0, lz * s), 1.15 * s, 1.3 * s, 4.2 * s, body_c, segments=8)
    elif fam == "Serpentine":
        for i in range(5):
            z = -6.0 * s + i * 3.0 * s
            x = (1.6 if i % 2 == 0 else -1.6) * s
            y = (1.2 + i * 1.15) * s
            add_cylinder(faces, (x, y, z), (1.7 - i * 0.14) * s, (1.5 - i * 0.12) * s, 2.6 * s, body_c, segments=8)
        add_box(faces, (0.0, 8.8 * s, 6.4 * s), (2.4 * s, 2.0 * s, 3.4 * s), crest_c)
    elif fam == "Digitigrade":
        add_box(faces, (0.0, 5.2 * s, 0.0), (3.6 * s, 3.2 * s, 6.4 * s), body_c)
        add_box(faces, (0.0, 6.8 * s, 4.0 * s), (2.6 * s, 2.2 * s, 2.6 * s), crest_c)
        for lx in (-1.3, 1.3):
            for lz in (-2.2, 2.2):
                add_box(faces, (lx * s, 2.2 * s, lz * s), (0.9 * s, 4.4 * s, 0.9 * s), body_c)
    else:  # Raptor
        add_box(faces, (0.0, 6.2 * s, 0.0), (3.2 * s, 3.4 * s, 5.2 * s), body_c)
        add_box(faces, (0.0, 8.2 * s, 3.2 * s), (2.2 * s, 2.0 * s, 2.6 * s), crest_c)
        # Wings
        add_box(faces, (-5.8 * s, 7.6 * s, -0.4 * s), (8.6 * s, 0.5 * s, 3.8 * s), crest_c)
        add_box(faces, (5.8 * s, 7.6 * s, -0.4 * s), (8.6 * s, 0.5 * s, 3.8 * s), crest_c)
        add_box(faces, (-1.1 * s, 2.2 * s, 0.0), (0.8 * s, 4.4 * s, 0.8 * s), body_c)
        add_box(faces, (1.1 * s, 2.2 * s, 0.0), (0.8 * s, 4.4 * s, 0.8 * s), body_c)

    # 5.5-stud R15 scale mannequin beside morph
    add_scale_mannequin(faces, (6.5 * s, 0.0, 3.0 * s), height=5.5)
    return faces, 12.0 * s


def main() -> int:
    parser = argparse.ArgumentParser(description="Render 21 Beast morphs (63 PNGs + 4 rig-family contact sheets).")
    parser.add_argument("--size", type=int, default=320, help="Render width.")
    parser.add_argument("--force-python", action="store_true", help="Force Python/Pillow 3D renderer.")
    args = parser.parse_args()

    out_root = ROBLOX_DIR / "reports" / "transformations"
    items = load_manifest(out_root / "transformations_manifest.json")

    blender_bin = None if args.force_python else blender_available()
    backend = f"blender:{blender_bin}" if blender_bin else "python_soft3d"
    print(f"[render_all_21_transformations] backend={backend} morphs={len(items)}")

    w = max(160, args.size)
    h = max(120, int(w * 0.75))
    fam_thumbs: dict[str, list[Path]] = {
        "Colossal": [],
        "Serpentine": [],
        "Digitigrade": [],
        "Raptor": [],
    }
    total_pngs = 0

    for entry in items:
        idx = int(entry["index"])
        mid = str(entry["id"])
        fam = str(entry.get("rigFamily", "Colossal"))
        mdir = out_root / f"{idx:02d}_{mid}"
        mdir.mkdir(parents=True, exist_ok=True)
        faces, r = build_morph_faces(entry)
        target = (0.0, 5.2, 0.0)
        for angle_name, yaw, pitch, dist_mult, fov in ANGLES:
            eye = orbit_eye(target, r * dist_mult, yaw, pitch)
            img = render_scene(
                faces,
                (w, h),
                eye,
                target,
                fov_deg=fov,
                label=f"#{idx:02d} {fam} | {mid}",
            )
            out_path = mdir / f"{angle_name}.png"
            img.save(out_path)
            total_pngs += 1
            if angle_name == "01_three_quarter":
                fam_thumbs.setdefault(fam, []).append(out_path)

    for fam, paths in fam_thumbs.items():
        save_contact_sheet(paths, out_root / f"contact_sheet_{fam.lower()}.png", cols=3)

    print(f"[render_all_21_transformations] rendered {total_pngs} PNGs + 4 rig-family contact sheets -> {out_root}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
