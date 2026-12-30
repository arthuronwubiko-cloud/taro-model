# Legends of the Taros — Environment Visual Rating Dossier (63 Islands / 189 Frames)

> **Judge:** `@vision-omni-judge`  
> **Date:** `2026-12-30`  
> **Render Backend:** Deterministic Python/Pillow 3D perspective software proxy (`_taros_soft3d.py`; `blender` CLI absent on host)  
> **Headless Proxy Score Cap:** `<= 88/100` (strictly enforced until native Roblox Studio `Future`-lighting GPU captures via `StudioAutoCaptureRig` are inspected)

---

## 1. Honest Overall Score: **79 / 100** (Headless Proxy)

| Dimension | Score | Notes |
| :--- | :---: | :--- |
| **Coverage & Frame Integrity** | `100%` | `189/189` PNGs (`63` islands × `3` angles) + `3/3` Sea contact sheets; `0` blank frames. |
| **Matte Palette & Anti-Neon Compliance** | `95%` | Measured `max_sRGB = 209 <= 217` across all `189` frames; `0` blown-out or `Neon` pixels. |
| **Biome Separation & Harbor Readability** | `82%` | 10 distinct biome color palettes (harbor, lighthouse, cliff citadel, foundry, mangrove, glacier, volcanic, cathedral, archipelago, observatory) with tiered seabed skirt, bedrock cliff, plateau, pier deck, and R15 scale mannequin. |
| **Proxy Geometry Fidelity vs Studio Target** | `64%` | Software proxy renders simplified cylindrical/box blockouts rather than full `WorldBuilder.luau` Bridson Poisson foliage, shoreline swash beams, and bespoke Sea 1–3 landmarks. |
| **Naming & Sea 2/3 Manifest Metadata** | `72%` | Sea 1 (`#01–#27`) carries named landmarks (`tarot_sanctuary`, `north_docks`, `seagull_lighthouse`, etc.); Sea 2 (`#28–#46`) and Sea 3 (`#47–#63`) currently emit generic `sea2_island_28..46` / `sea3_island_47..63` IDs in `islands_manifest.json`. |

---

## 2. Verified Artifacts on Disk

- **Manifest:** `roblox/reports/islands/islands_manifest.json` (`63` islands)
- **Reference Metadata:** `roblox/tests/visual_bench/refs/manifest.json` (metadata-only; no fabricated binary screenshots)
- **Rendered Frames:** `189` PNGs under `roblox/reports/islands/<idx>_<id>/{01_establishing,02_harbor_dock,03_aerial_topdown}.png`
- **Contact Sheets (Visually Inspected via Multimodal Reader):**
  - `roblox/reports/islands/contact_sheet_sea1.png` (`1440×900`, Sea 1 `#01–#27`)
  - `roblox/reports/islands/contact_sheet_sea2.png` (`1440×720`, Sea 2 `#28–#46`)
  - `roblox/reports/islands/contact_sheet_sea3.png` (`1440×540`, Sea 3 `#47–#63`)

---

## 3. Direct Visual Inspection Findings

1. **Strengths Verified:**
   - Every tile across all 3 Sea contact sheets is non-blank, properly centered, and readable with clear pier-to-ocean elevation and seabed-skirt grounding.
   - Lighting contrast in the matte Victorian/maritime palette stays strictly below `sRGB 217` (`209` max), preventing washed-out glare.
   - Biome transitions (glacial blue-grey `#06/#16/#26/#36/#46/#56`, volcanic basalt-ember `#07/#17/#27/#37/#47/#57`, mangrove/archipelago moss) read immediately at thumbnail scale.
2. **Defects & Follow-Up Actions (Reported to `@w2-env-naval` / `@w8-toolchain-render`):**
   - **P2 (Exporter metadata):** `export_all_63_islands_json.luau` should pull exact named Sea 2/3 island titles from `IslandCoordinateAtlas.luau` instead of `sea2_island_XX` / `sea3_island_XX`.
   - **P2 (Proxy geometry depth):** Upgrade `render_all_63_islands.py` (or run Blender/Studio `StudioAutoCaptureRig`) to capture actual bespoke landmark silhouettes (`Sea2LandmarksBuilder`, `Sea3LandmarksBuilder`), 3-tier Bridson Poisson perimeter dressing, and coastal swash foam beams.
   - **Native GPU Gate:** Score remains capped at `<= 88/100` until live Studio `Future`-lighting GPU captures verify PBR roughness (`0.36/0.52/0.78` coastal collar), `AmbientOcclusionIntensity`, and `Atmosphere.StartDistance`.
