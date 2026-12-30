# Legends of the Taros — Beast Transformation Visual Rating Dossier (21 Morphs / 63 Frames)

> **Judge:** `@vision-omni-judge`  
> **Date:** `2026-12-30`  
> **Render Backend:** Deterministic Python/Pillow 3D perspective software proxy (`_taros_soft3d.py`; `blender` CLI absent on host)  
> **Headless Proxy Score Cap:** `<= 88/100` (strictly enforced until native Roblox Studio `Future`-lighting GPU captures of `BeastRigGeometry.luau` + `JointAdapter.luau` are inspected)

---

## 1. Honest Overall Score: **80 / 100** (Headless Proxy)

| Dimension | Score | Notes |
| :--- | :---: | :--- |
| **Coverage & Frame Integrity** | `100%` | `63/63` PNGs (`21` Beast morphs × `3` angles: `01_three_quarter`, `02_side_profile`, `03_rear_dorsal`) + `4/4` rig-family contact sheets; `0` blank frames. |
| **Matte Palette & Anti-Neon Compliance** | `95%` | Measured `max_sRGB = 209 <= 217` across all `63` frames; earthy bronze/slate/teal/ochre matte surfaces with `0` `Neon`. |
| **4-Family Macro Silhouette Separation** | `88%` | Clear structural separation between Colossal (`9` heavy quadrupeds with brass dorsal mount crest), Serpentine (`4` multi-segment coiled sea/sky serpents), Digitigrade (`4` sleek quadruped hunters), and Raptor (`4` wide-winged aerial predators). |
| **Scale Mannequin Contrast** | `86%` | Every morph is framed beside a grounded 5.5-stud R15 scale mannequin, clearly conveying colossal vs agile silhouette scale. |
| **Intra-Family Differentiation in Proxy** | `58%` | Within each rig family, the Python soft-3D proxy reuses the same family blockout geometry (varying primarily by `heightStuds`) rather than rendering per-morph horns, tusks, shells, tails, or feather crests from `BeastRigGeometry.luau`. |

---

## 2. Verified Artifacts on Disk

- **Manifest:** `roblox/reports/transformations/transformations_manifest.json` (`21` Beast morphs)
- **Reference Metadata:** `roblox/tests/visual_bench/refs/manifest.json` (metadata-only; no fabricated binary screenshots)
- **Rendered Frames:** `63` PNGs under `roblox/reports/transformations/<idx>_<id>/{01_three_quarter,02_side_profile,03_rear_dorsal}.png`
- **Contact Sheets (Visually Inspected via Multimodal Reader):**
  - `roblox/reports/transformations/contact_sheet_colossal.png` (`720×540`, `#01–#09` Colossal)
  - `roblox/reports/transformations/contact_sheet_serpentine.png` (`720×360`, `#10–#13` Serpentine)
  - `roblox/reports/transformations/contact_sheet_digitigrade.png` (`720×360`, `#14–#17` Digitigrade)
  - `roblox/reports/transformations/contact_sheet_raptor.png` (`720×360`, `#18–#21` Raptor)

---

## 3. Direct Visual Inspection Findings

1. **Strengths Verified:**
   - All `21` named morphs (`behemoth`, `mammoth`, `bison`, ..., `storm_albatross`) render cleanly on the arena slab with legible dorsal mount platforms (Colossal) and wide wingspans (Raptor).
   - Ground contact of limbs and scale mannequins is consistent across Colossal, Digitigrade, and Raptor contact sheets.
2. **Defects & Follow-Up Actions (Reported to `@w6-sdf-pods-beasts` / `@w8-toolchain-render`):**
   - **P2 (Serpentine segment continuity in proxy):** In `contact_sheet_serpentine.png`, the 5 coiled cylinder segments read as slightly separated pillars in the low-poly proxy; add connecting spine/neck bridges in `render_all_21_transformations.py` and verify continuous skinned/articulated coils in Studio.
   - **P2 (Intra-family crest geometry in proxy):** Expose per-morph crest/horn/tusk/tail descriptors from `BeastRigGeometry.luau` in `transformations_manifest.json` so headless proxy renders visually distinguish e.g. `mammoth` vs `turtle` vs `giraffe_warden`.
   - **Native GPU Gate:** Score remains capped at `<= 88/100` until native Studio GPU captures verify `BeastRigGeometry.luau` bespoke crests, Feb-2027 AJU `AnimationConstraint` joints, exact `HipHeight`, 4-ally dorsal `WeldModel` mounts, and `SmartBone-2` cloth/manes.
