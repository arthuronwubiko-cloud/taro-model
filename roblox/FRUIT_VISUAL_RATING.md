# Legends of the Taros — Spirit Herb / Fruit Visual Rating Dossier (114 Pods / 342 Frames)

> **Judge:** `@vision-omni-judge`  
> **Date:** `2026-12-30`  
> **Render Backend:** Deterministic Python/Pillow 3D perspective software proxy (`_taros_soft3d.py`; `blender` CLI absent on host)  
> **Headless Proxy Score Cap:** `<= 88/100` (strictly enforced until native Roblox Studio `Future`-lighting GPU captures of `SpiritHerbPodMeshBuilder.luau` are inspected)

---

## 1. Honest Overall Score: **82 / 100** (Headless Proxy)

| Dimension | Score | Notes |
| :--- | :---: | :--- |
| **Coverage & Frame Integrity** | `100%` | `342/342` PNGs (`114` pods × `3` angles) + `4/4` rarity contact sheets + `roblox/assets/ui/atlas_herbs.png`; `0` blank frames. |
| **Matte Palette & IP Clean-Room** | `96%` | Measured `max_sRGB = 209 <= 217` across all `342` frames; `0` anime swirls, `0` `Neon`, clean botanical stem/calyx + brass-rimmed pedestal framing. |
| **Rarity Color-Tier Legibility** | `90%` | Distinct 5-tier visual hierarchy: Common (sage), Uncommon (forest), Rare (cerulean), Legendary (antique brass), Mythical (deep plum/magenta). |
| **UI Sprite Atlas Packing (`atlas_herbs.png`)** | `84%` | `384×320` RGBA (12×10 grid of `32×32` icons) packs all `114` turntable renders cleanly; minor deduction because top-left debug label bars from `01_pedestal_turntable.png` are baked into the `32×32` tiles. |
| **Per-Pod Silhouette Uniqueness in Proxy** | `62%` | Software proxy cycles `4` base silhouette templates (`idx % 4`: lantern, hourglass, brass-belted cube, pear) rather than rendering all `114` distinct SDF meshes from `SpiritHerbPodMeshBuilder.luau`. |

---

## 2. Verified Artifacts on Disk

- **Manifest:** `roblox/reports/fruits/fruits_manifest.json` (`114` Spirit Herb pods)
- **Reference Metadata:** `roblox/tests/visual_bench/refs/manifest.json` (metadata-only; no fabricated binary screenshots)
- **Rendered Frames:** `342` PNGs under `roblox/reports/fruits/<idx>_<id>/{01_pedestal_turntable,02_rear_silhouette,03_hero_closeup}.png`
- **Packed UI Atlas:** `roblox/assets/ui/atlas_herbs.png` (`384×320`, `RGBA`, `114` tiles)
- **Contact Sheets (Visually Inspected via Multimodal Reader):**
  - `roblox/reports/fruits/contact_sheet_common_uncommon.png` (`1152×1536`)
  - `roblox/reports/fruits/contact_sheet_rare.png` (`1152×960`)
  - `roblox/reports/fruits/contact_sheet_legendary.png` (`1152×576`)
  - `roblox/reports/fruits/contact_sheet_mythical.png` (`1152×960`)

---

## 3. Direct Visual Inspection Findings

1. **Strengths Verified:**
   - All `114` pods sit cleanly on dark brass-rimmed stone pedestals with crisp 3/4 framing, dark slate studio backdrop, and clear green calyx leaves + wooden stems.
   - Rarity contact sheets (`legendary`, `mythical`, `rare`, `common_uncommon`) and `atlas_herbs.png` show immediate tier grouping and zero clipping/blank slots.
2. **Defects & Follow-Up Actions (Reported to `@w6-sdf-pods-beasts` / `@w8-toolchain-render`):**
   - **P1 (Atlas polish):** Strip the dark top-left debug text label from `01_pedestal_turntable.png` (or render an unlabeled pass for `pack_herb_atlas`) before final `asphalt` upload of `roblox/assets/ui/atlas_herbs.png`.
   - **P2 (Slot #114 naming):** `#114` appears as `spirit_herb_114` in `contact_sheet_legendary.png`; verify exact canonical herb ID in `export_all_114_fruits_json.luau`.
   - **Native GPU Gate:** Score remains capped at `<= 88/100` until native Studio GPU captures verify all `114` bespoke `< 450`-tri SDF meshes from `SpiritHerbPodMeshBuilder.luau` with PBR surface roughness and `StudioAutoCaptureRig`.
