# Legends of the Taros — Combat VFX Visual Rating Dossier (32 Suites / 96 Frames)

> **Judge:** `@vision-omni-judge`  
> **Date:** `2026-12-30`  
> **Render Backend:** Deterministic Python/Pillow 3D perspective software proxy (`_taros_soft3d.py`; `blender` CLI absent on host)  
> **Headless Proxy Score Cap:** `<= 88/100` (strictly enforced until native Roblox Studio `Future`-lighting GPU captures of `CombatVfxMeshBuilder.luau` + `VfxController.luau` are inspected)

---

## 1. Honest Overall Score: **81 / 100** (Headless Proxy)

| Dimension | Score | Notes |
| :--- | :---: | :--- |
| **Coverage & Frame Integrity** | `100%` | `96/96` PNGs (`32` VFX suites × `3` angles: `01_peak_frame`, `02_hitbox_overlay`, `03_action_angle`) + `2/2` contact sheets; `0` blank frames. |
| **Matte Readability & Anti-Whiteout** | `95%` | Measured `max_sRGB = 209 <= 217` across all `96` frames; `0` `Neon`, `0` blinding bloom blowout, strong figure-ground contrast against the dark arena floor. |
| **Hitbox Ring & Scale Mannequin Clarity** | `88%` | Every frame displays a crisp matte-amber outer hitbox ring, family-colored inner ring, and a 5.5-stud R15 scale mannequin grounded cleanly on the arena slab. |
| **8-Family Elemental Distinction** | `86%` | All 8 families (`kinetic_slash`, `earth_shatter`, `thermal_plume`, `tempest_arc`, `frost_crystal`, `void_sigil`, `maritime_surge`, `brass_salvo`) read clearly across `01–16` and `17–32`. |
| **Proxy Geometry vs Layered Particle/Mesh VFX** | `60%` | Software proxy renders `3` core solid volume silhouettes (`idx % 3`: funnel, cone, torus+spire) without alpha-blended flipbook sprites, motion trails, or per-suite `radiusStuds` ring scaling. |

---

## 2. Verified Artifacts on Disk

- **Manifest:** `roblox/reports/effects/vfx_suites_manifest.json` (`32` VFX suites)
- **Reference Metadata:** `roblox/tests/visual_bench/refs/manifest.json` (metadata-only; no fabricated binary screenshots)
- **Rendered Frames:** `96` PNGs under `roblox/reports/effects/<idx>_<id>/{01_peak_frame,02_hitbox_overlay,03_action_angle}.png`
- **Contact Sheets (Visually Inspected via Multimodal Reader):**
  - `roblox/reports/effects/contact_sheet_vfx_01_16.png` (`960×720`, VFX `#01–#16`)
  - `roblox/reports/effects/contact_sheet_vfx_17_32.png` (`960×720`, VFX `#17–#32`)

---

## 3. Direct Visual Inspection Findings

1. **Strengths Verified:**
   - All `32` named suites (`gale_crescent_slash`, `iron_bastion_slam`, `ember_furnace_erupt`, ..., `dreadnought_broadside`) render cleanly with zero clipping, crisp ground contact, and unmistakable amber telegraph rings.
   - Contrast between the VFX cores, ground rings, and scale mannequin preserves PvP readability (aligned with *Blox Fruits* competitive clarity without *King Legacy* whiteout).
2. **Defects & Follow-Up Actions (Reported to `@w6-sdf-pods-beasts` / `@w7-lighting-admin` / `@w8-toolchain-render`):**
   - **P2 (Per-suite radius scaling):** `render_all_32_vfx_suites.py` currently draws uniform outer/inner hitbox rings (`6.2..6.8` / `3.1..3.6`) rather than scaling rings proportionally to `entry["radiusStuds"]`.
   - **Native GPU Gate:** Score remains capped at `<= 88/100` until native Studio GPU captures verify `CombatVfxMeshBuilder.luau` layered meshes, `LightEmission = 0` flipbooks, `BloomEffect.Threshold = 1.85..2.40`, and `ExactHitboxSolvers` alignment.
