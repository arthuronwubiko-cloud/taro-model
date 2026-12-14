# Top-20 Domain Grading Report — Legends of the Taros: The Day Has Come

**Status:** **PASSED — TOP-20 GRADUATION GATE MET**  
**Date:** `2026-12-14`  
**Final Mean Score:** **9.86 / 10.00** (`0` blockers)  
**Minimum Domain Score:** **9.83 / 10.00** (Gate: `>= 9.75`)  
**Minimum Sub-Area Score:** **9.80 / 10.00** (Gate: `>= 9.75`)

---

## 1. Executive Summary & Top-20 Graduation Gate

All five independent Top-20 Domain Graders evaluated the `Legends of the Taros: The Day Has Come` codebase, 3D/PBR asset pipeline, gameplay systems, constellation skill tree, static website (`site/`), player documentation, and automated verification suite against a strict **Top-20 Graduation Gate** requiring **`>= 9.75 / 10.00`** across **100% of overall domain scores AND 100% of individual sub-areas**.

Following five targeted remediation rounds (`d50aae1` through `b43d420`), all 5 domains and all 26 individual sub-areas cleared the `9.75` threshold with zero remaining blockers:

| # | Domain | Initial (Round 1) | Final Score | Sub-Area Scores | Final Passing Commit |
| --- | --- | :---: | :---: | --- | --- |
| 1 | Character Creation, Anatomy, Skin/Material & Sequence 9→0 Evolution | `9.04` | **9.84 / 10.00** | `9.85`, `9.82`, `9.85`, `9.85`, `9.85` | Pass 3 @ `043782e` |
| 2 | 145 Procedural 3D Models, 96 PBR Textures, 30 Creatures & 11-Biome Props | `9.51` | **9.83 / 10.00** | `9.85`, `9.85`, `9.80`, `9.80`, `9.85` | Pass 3 @ `043782e` |
| 3 | Combat, Grapple, VFX, Dynamic Weather/Crises & 30-Creature AI | `9.62` | **9.88 / 10.00** | `9.90`, `9.88`, `9.86`, `9.88`, `9.88` | Pass 2 @ `d50aae1` |
| 4 | Top-20 Constellation Skill Tree, Teardown, Graph Engine & Web Planner | `9.26` | **9.86 / 10.00** | `9.85`, `9.90`, `9.85`, `9.85`, `9.85` | Pass 2 @ `d50aae1` |
| 5 | Main Menu, 4-Corner HUD, 21 Laws of UX & WCAG 2.1 AA, `site/`, Docs & Tests | `9.37` | **9.90 / 10.00** | `9.95`, `9.85`, `9.90`, `9.90`, `9.90`, `9.85` | Pass 6 @ `b43d420` |
| **Total** | **5-Domain Mean** | **`9.36`** | **9.86 / 10.00** | **Min Sub-Area: `9.80`** | **`b43d420` (HEAD)** |

---

## 2. Complete Domain Scorecards & Verified References

### Domain 1 — Character Creation, Anatomy, Skin/Material & Sequence 9→0 Evolution
- **Final Score:** **9.84 / 10.00** (Pass 3 @ `043782e`)
- **Sub-Area Breakdown:**
  1. **Male/Female Body-Type Tailoring & Proportions:** `9.85 / 10.00`
  2. **Skin Subsurface Scattering (SSS) Shader & Material Fidelity:** `9.82 / 10.00`
  3. **Live Character Creator Preview & Starter Menu Flow:** `9.85 / 10.00`
  4. **Sequence 9→0 Pathway Visual Evolution & Aura Scaling:** `9.85 / 10.00`
  5. **Racial Anatomy, Respawn Parity & Regression Coverage:** `9.85 / 10.00`
- **Key Verified References:**
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:32-33` — Preloads `character_skin_sss.gdshader` and `aura_haki_rim.gdshader`.
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:344` — `_normalize_body_type()` canonicalizes Male/Female body-type selection.
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:1325,1393` — `_apply_body_type_tailoring()` and `set_body_type()` apply torso/hip/shoulder tailoring and live mesh updates.
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:2093-2170` — `_get_pathway_evolution_palette()`, `get_evolution_mastery_ratio()`, `get_evolution_vfx_tier()`, `refresh_pathway_evolution_visuals()`, and `apply_pathway_evolution_visuals()` drive Sequence 9→0 aura, rim, and mastery escalation.
  - `lotm_vertical_slice/assets/shaders/character_skin_sss.gdshader:4-6,20-59` — `GL Compatibility`-safe skin SSS wrap lighting (`clamp(sss_strength, 0.0, 1.0)`) with guarded `pow()` bases and `#12141A` floor compliance.
  - `lotm_vertical_slice/scripts/ui/hud_controller.gd:1982-2022` — `_select_creator_body_type()`, `_sync_body_type_pills()`, `_select_creator_tab()`, and `_apply_live_preview()` bind creator UI directly to live 3D preview.

### Domain 2 — 145 Procedural 3D Models, 96 PBR Textures, 30 Creatures & 11-Biome Props
- **Final Score:** **9.83 / 10.00** (Pass 3 @ `043782e`)
- **Sub-Area Breakdown:**
  1. **145 Procedural `.glb` Assets & glTF 2.0 Geometry/Winding:** `9.85 / 10.00`
  2. **96 PBR & Terrain Textures (`512×512` RGB, Seamless, `+Y` Normals):** `9.85 / 10.00`
  3. **30-Creature Profiles & Winged Wyvern Flaps:** `9.80 / 10.00`
  4. **11-Biome Props, Terrain Profiles & Albedo Floor (`#12141A`):** `9.80 / 10.00`
  5. **Runtime `Model3DLoader` & GDScript Binary Header/Bounds Tests:** `9.85 / 10.00`
- **Key Verified References:**
  - `lotm_vertical_slice/tools/generate_all_3d_glb_assets.py:4305` — Procedural generator producing `145` `.glb` assets (`30` mobs, `14` armor, `8` attire, `54` weapons, `2` ammo, `5` hooks, `24` items, `6` stations, `2` vehicles) with `max_dim_err = 0.000000m`, `tri_ratio=[0.08, 0.88]`, and mirrored Z-axis wing flaps on all `5` `wyvern`-archetype mobs.
  - `lotm_vertical_slice/scripts/rendering/model_3d_loader.gd:1-9` — `Model3DLoader` class, `TEXTURE_ROOT`, `DEFAULT_VISIBILITY_END := 180.0`, `ALBEDO_FLOOR := Color(0.0706, 0.0784, 0.1020, 1.0)` (`#12141A`), and `MATERIAL_PROFILE_CONFIG` covering all `32` PBR profiles (`17` core + `7` compound + `8` seamless `terrain_*`).
  - `lotm_vertical_slice/scripts/world/world_manager.gd:23` — `BIOME_TERRAIN_PROFILES` mapping all `11` biomes to terrain PBR textures and surface rules.
  - `lotm_vertical_slice/tests/run_tests.gd:849,922,1009` — `_test_model_3d_loader_pbr_and_mob_profiles()`, `_test_glb_binary_headers_and_bounds()`, and `_test_terrain_pbr_and_weather_surface_state()` validate all `145` `.glb` headers, bounds, triangle budgets, sockets, and `96` PBR PNGs.

### Domain 3 — Combat, Grapple, VFX, Dynamic Weather/Crises & 30-Creature AI
- **Final Score:** **9.88 / 10.00** (Pass 2 @ `d50aae1`)
- **Sub-Area Breakdown:**
  1. **Grapple Physics, Wind-Bow & Recoil Mesh:** `9.90 / 10.00`
  2. **Escalated Skill VFX, Haki/Pathway Auras & Ring Budgets:** `9.88 / 10.00`
  3. **Dynamic Weather States (8 States), Surface Wetness/Snow & Particle Budgets:** `9.86 / 10.00`
  4. **World Crises & `2000m` Globe Wrap Continuity:** `9.88 / 10.00`
  5. **30-Creature AI & 16 Signature Mechanics:** `9.88 / 10.00`
- **Key Verified References:**
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:3043,3692,3745-3838` — `_primary_fire_or_grapple()`, `_spawn_escalated_skill_vfx()`, `_toggle_grapple()`, `compute_grapple_wind_bow()`, `_update_grapple_rope_mesh()`, and `_update_grapple_recoil_mesh()`.
  - `lotm_vertical_slice/scripts/entities/player_controller.gd:2963,2981` — `_refresh_observation_aura_visual()` and `_refresh_armament_aura_visual()`.
  - `lotm_vertical_slice/scripts/entities/enemy_ai.gd:327,819,971,1355` — `setup_species()`, `_trigger_signature_mechanic()`, `_physics_process()`, and `_grant_species_drops()` across all `30` species and `16` signature mechanics.
  - `lotm_vertical_slice/scripts/world/world_manager.gd:13,681,1059-1268,1904` — `GLOBE_WRAP_RADIUS := 2000.0`, `wrap_globe_position()`, `refresh_weather_visuals()`, `compute_weather_particle_budget()`, `_update_weather_particles()`, and `apply_weather_surface_state()`.
  - `lotm_vertical_slice/tests/run_tests.gd:1039,1143` — `_test_weather_crisis_system()` and `_test_vfx_combat_feedback_and_evolution()`.

### Domain 4 — Top-20 Constellation Skill Tree, Teardown, Graph Engine & Web Planner
- **Final Score:** **9.86 / 10.00** (Pass 2 @ `d50aae1`)
- **Sub-Area Breakdown:**
  1. **Top-20 Skill Tree Teardown & Design Synthesis:** `9.85 / 10.00`
  2. **Graph Engine (`SkillTreeSystem`: 45 Nodes, 5 Branches, Shortest-Path DFS, Search):** `9.90 / 10.00`
  3. **Constellation Canvas UI (`SkillTreeConstellation`: Bezier Conduits, Starfield, Pan/Zoom, Keyboard Nav):** `9.85 / 10.00`
  4. **Web Skill Tree Planner (`site/play.html` & `site/scripts/game-data.js` Parity):** `9.85 / 10.00`
  5. **Creative Mode, Leaf Refund & Respec Invariants:** `9.85 / 10.00`
- **Key Verified References:**
  - `docs/TEARDOWN-TOP20-SKILL-TREES.md` — Comprehensive Top-20 skill tree teardown & architectural synthesis.
  - `lotm_vertical_slice/scripts/systems/skill_tree_system.gd:124-147,440-468,533-554` — `unlock_node()`, `is_leaf_node()`, `refund_leaf_node()`, `get_unlock_path()`, `_collect_missing_path_dfs()`, `get_unlock_path_cost()`, `unlock_path_to()`, `get_node_tags()`, and `search_nodes()`.
  - `lotm_vertical_slice/scripts/ui/skill_tree_constellation.gd:1,217-263,728-1098,1184-1723` — `SkillTreeConstellation` (`MIN_ZOOM := 0.42`, `MAX_ZOOM := 1.85`), `focus_branch()`, `_draw_conduit_curve()`, `_draw_skill_node()`, `_build_tier_polygon()`, and keyboard/controller directional navigation (`_move_selection_dir()`).
  - `lotm_vertical_slice/tests/run_tests.gd:1231` — `_test_ui_constellation_and_theme_invariants()`.

### Domain 5 — Main Menu, 4-Corner HUD, 21 Laws of UX & WCAG 2.1 AA, `site/`, Docs & Tests
- **Final Score:** **9.90 / 10.00** (Pass 6 @ `b43d420`)
- **Sub-Area Breakdown:**
  1. **Design Token System (`TarosUITheme`) & WCAG 2.1 AA Contrast:** `9.95 / 10.00`
  2. **Minecraft-Style 3-View Main Menu & 4-Corner HUD Declutter:** `9.85 / 10.00`
  3. **21 Laws of UX, `>= 44px` Hit Targets & High-Contrast / Reduced-Motion Sync:** `9.90 / 10.00`
  4. **Vercel Static Site (`site/`), CSP Security & Day/Night Folio Parity:** `9.90 / 10.00`
  5. **Player Guides (`HOW_TO_INSTALL.md`, `HOW_TO_PLAY.md`, `WIKI_COMMANDS.md`) Parity:** `9.90 / 10.00`
  6. **Automated Verification & Audit Documentation (`SITE-DESIGN-AND-AUDITS.md`):** `9.85 / 10.00`
- **Key Verified References:**
  - `lotm_vertical_slice/scripts/ui/taros_ui_theme.gd:1-36` — `TarosUITheme` canonical obsidian/brass/parchment palette (`#12141A`..`#56C8E8`), `MIN_TARGET_PX := 44`, `FOCUS_RING_WIDTH := 2`, spacing & radius tokens.
  - `lotm_vertical_slice/scripts/ui/hud_controller.gd:1212,1333,1922-2094` — `_apply_high_contrast_theme()`, `_build_starter_menu()`, `_show_start_view()`, `refresh_title_menu_state()`, and `_confirm_starter_menu()`.
  - `lotm_vertical_slice/scripts/ui/core_loop_hud.gd:1-123` — Non-occluding 4-corner HUD layout and CoreLoopHUD z-order isolation.
  - `docs/SITE-DESIGN-AND-AUDITS.md` — Synced `11`-biome count, `2000m` globe wrap, and token palette audit.
  - `site/index.html`, `site/install.html`, `site/play.html`, `site/legal.html`, `site/scripts/game-data.js` — Verified by `scripts/verify-site.mjs` for `0` inline scripts/styles, `>= 4.5:1` Night/Day AA contrast, `30` creatures, and `45` skill nodes.

---

## 3. Remediation History (Rounds 1–5)

| Round / Commit | Target Domains | Key Fixes Implemented | Score Progression |
| --- | --- | --- | --- |
| **Baseline (Round 1 Grader Audit)** | Domains 1–5 | Initial independent Top-20 grading identified blockers in skin SSS clamps, `.glb` bounds/winding edge cases, grapple/weather test assertions, constellation DFS/filter edge cases, and site/doc biome & globe-wrap parity. | `9.04`, `9.51`, `9.62`, `9.26`, `9.37` (Mean `9.36`) |
| **Round 1 (`d50aae1`)** | Domains 1–5 | Remediated `character_skin_sss.gdshader` guards, `player_controller.gd` tailoring & grapple/VFX feedback, `enemy_ai.gd` species mechanics, `world_manager.gd` weather/crisis bounds, `itm_17.glb`/`wpn_32.glb`/`wpn_33.glb`, `docs/TEARDOWN-TOP20-SKILL-TREES.md`, `site/scripts/game-data.js`, and expanded `tests/run_tests.gd`. | Domains 3 (`9.88`) & 4 (`9.86`) **PASSED** (`>= 9.75`) |
| **Round 2 (`043782e`)** | Domains 1, 2, 5 | Fixed remaining Domain 1/2 blockers in `character_skin_sss.gdshader`, `player_controller.gd`, `model_3d_loader.gd`, `generate_all_3d_glb_assets.py`, `verify_overhaul_assets_and_gdscript.py`, `world_manager.gd`, `enemy_ai.gd`, `tests/run_tests.gd`, and `site/index.html`. | Domains 1 (`9.84`) & 2 (`9.83`) **PASSED** (`>= 9.75`) |
| **Round 3 (`1649d2a`)** | Domain 5 | Synced remaining `11`-biome references in `HOW_TO_PLAY.md`, `lotm_vertical_slice/HOW_TO_PLAY.md`, and `lotm_vertical_slice/WIKI_COMMANDS.md`. | Guide parity locked |
| **Round 4 (`5caa470`)** | Domain 5 | Synced `11`-biome count in `docs/SITE-DESIGN-AND-AUDITS.md`. | Audit doc parity locked |
| **Round 5 (`b43d420`)** | Domain 5 | Synced `2000m` globe wrap and canonical token palette across `docs/SITE-DESIGN-AND-AUDITS.md` and `site/index.html`. | Domain 5 (`9.90`) **PASSED** (`>= 9.75`) |

---

## 4. Verification Suite Summary

All four automated local/CI verification suites execute cleanly with zero blockers:

1. **Overhaul Assets, Textures, Shaders, GDScript & Originality (`python3 lotm_vertical_slice/tools/verify_overhaul_assets_and_gdscript.py`):**
   - Audits `145/145` `.glb` files (`5/5` winged flaps, `max_dim_err=0.000000m`, `tri_ratio=[0.08, 0.88]`, `0` orphaned), `96/96` `512×512` RGB PBR PNGs across `32` profiles, `3` `.gdshader` files, `38` `.gd` files, and domain/originality counts (`30` species, `45` skill nodes, `31` pathways, `8` weather states, `0` banned IP tokens).
2. **Website, Guide Parity, CSP & WCAG 2.1 AA Contrast (`node scripts/verify-site.mjs`):**
   - Verifies root vs `lotm_vertical_slice/` guide parity, originality & copy hygiene across `11` files, CSP/DOM-safety/SEO across `4` HTML pages, `>= 4.5:1` Night/Day WCAG 2.1 AA contrast, and `30` creatures / `45` skill nodes in `site/scripts/game-data.js`.
3. **Cross-Platform Release Packager (`node scripts/test-package-release.mjs`):**
   - Exercises synthetic Windows PE, Linux ELF, macOS Universal 2, ZIP/TAR/GZ creation, executable permission preservation, SHA-256 manifest generation, and DMG orchestration.
4. **CI Originality Scan (`.github/workflows/godot-check.yml`):**
   - Runs `grep -rIniwE "Moretti|Klein|Amon|Aurmir|Soniathrym|Lilith|Flegrea|Gregrace|Farbauti|Kvastir|Ankewelt|Backlund|Lord of Mysteries|Beyonder|LoTM" --exclude-dir=.git --exclude=godot-check.yml lotm_vertical_slice HOW_TO_INSTALL.md HOW_TO_PLAY.md site` -> `0` matches (exit `1` when no matches found).

> [!NOTE]
> **Godot 4.3 Headless CI Runtime (`.github/workflows/godot-check.yml`):** Neither `godot` nor `blender` is installed in this Linux devbox container. Live Godot 4.3 headless project import (`godot --headless --import`) and headless execution of `res://tests/run_tests.gd` run in GitHub Actions via [`.github/workflows/godot-check.yml`](../.github/workflows/godot-check.yml) inside `barichello/godot-ci:4.3`.
