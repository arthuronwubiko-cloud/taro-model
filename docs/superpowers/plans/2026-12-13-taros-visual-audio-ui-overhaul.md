# Legends of Taros: Complete Visual, Asset, VFX, Character, and UI/UX Overhaul Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Overhaul all character skins, character design, 145 3D models (54 weapons, 30 animals/creatures, 5 grappling hooks, 14 armors, 8 attires, 24 items, 6 stations, 2 vehicles, 2 ammo), PBR object & ground textures, dynamic weather & weather crises (rain, wind, snow, storms/cataclysms), special effects (VFX/shaders), **Sequence 9 → Sequence 0 / Top-of-Mastery Pathway Evolution** (progressive character design, ability scaling, and VFX escalation), and **maximum-quality UI/UX (including Minecraft-style Main Menu, Male/Female Character Creator, Constellation Skill Tree, In-Game HUD, and Companion Web Hub)**—reaching the visual, mechanical, and UX benchmark of the **top 50 games in the world** before stopping.

**Architecture:** We keep `lotm_vertical_slice/tools/asset_3d_manifest.json` (145 assets) and `Asset3DSpecRegistry` as the single source of truth so all existing gameplay, save, and test invariants remain intact. We combine **GDScript (`.gd`) procedural modeling/rigging**, **Godot 4 shaders**, **Python GLB/PBR texture generation**, and **web/Sketchfab reference research** (`sketchfab_refs.py` / web search) to replace primitive geometry with articulated multi-part silhouettes and `512×512` PBR texture sets. `ProgressionSystem` (`sequence_rank` 10→0) and `SkillTreeSystem` (45 nodes across 5 branches) drive progressive character design transformations, scaled ability VFX, and a top-tier constellation Skill Tree UI. We also align the companion `site/` web hub using available skills and MCP servers (`vercel-plugin`).

**Tech Stack:** Godot 4.3+ (GDScript procedural modeling, `StandardMaterial3D` / `ORMMaterial3D` / `ShaderMaterial`, `GPUParticles3D` / pooled `MeshInstance3D` VFX), Python 3.12 (`numpy`, `Pillow`, `trimesh`/`pygltflib` or Blender 4.x `bpy` via `generate_all_3d_glb_assets.py`), HTML/CSS/JS (`site/`), MCP (`vercel-plugin`).

**Spec, Skills & Tooling Mandate:**
- **Skills:** `game-teardown-studio` (Modes A–E + `sketchfab_refs.py` web reference lookup), `human-made-design`, `design-system`, `accessibility-review`, `ux-copy`, `gsap-lenis-reactbits`, `verification-before-completion`, `subagent-driven-development`.
- **MCP & Web:** Use `vercel-plugin` MCP tools where applicable for companion web verification/deployment checks, and web search / Sketchfab reference metadata for authentic 3D proportions and silhouettes (zero copyrighted asset copying).
- **GDScript Modeling:** Leverage Godot 4 GDScript procedural mesh/rig builders (`PlayerController`, `EnemyEntity`, `Model3DLoader`) alongside `.glb` assets and `.gdshader` effects.

## Global Constraints

- **Top-50 Quality Gate:** Do not stop or declare completion until character design, Pathway Evolution (Seq 9 → Seq 0), Skill Tree UI/UX, 145 models, textures, weather, VFX, and Main Menu/HUD all meet the Top-50 benchmark in `docs/DESIGN-PILLARS-TOP50.md` and pass all verification gates.
- **21 Laws of UX (`lawsofux.com`) Mandate:** Every UI screen (Main Menu, Character Creator, Constellation Skill Tree, In-Game HUD, Modals, `site/`) must satisfy Fitts's Law (`>= 44×44 px` interactive targets), Hick's & Miller's Laws (`<= 5` primary title choices, 3 creator tabs, 4 corner HUD anchors, 5 9-node skill constellations), Jakob's Law, Doherty Threshold (`< 400 ms` preview/inspector updates), Gestalt Common Region/Proximity/Similarity/Uniform Connectedness/Prägnanz (no info by color alone), Von Restorff + Goal-Gradient bars, Tesler's + Postel's Laws (zero dead links on unimplemented multiplayer modes), Peak-End Rule, and Aesthetic-Usability Effect.
- **Preserve all 145 manifest entries** in `lotm_vertical_slice/tools/asset_3d_manifest.json` (`mobs: 30`, `armor: 14`, `attire: 8`, `weapons: 54`, `ammo: 2`, `hooks: 5`, `items: 24`, `stations: 6`, `vehicles: 2`) and exact `id`, `species_name`, `socket_marker`, `vfx_socket_name`, `collision_suffix`, `dimensions_m`, and `lod0_tris` budgets.
- **Preserve all `run_tests.gd` & CI contracts:**
  - `WorldManager._biome_terrain_mats` has `11` entries where `albedo_texture is NoiseTexture2D` and `normal_texture is NoiseTexture2D` (`normal_enabled = true`).
  - `EnemyEntity` (`"Thorn_Raptor"`) has `head_joint != null` and `leg_pivots.size() == 2` (place forelimbs in `arm_pivots`, not `leg_pivots`); `_make_mat()` sets `albedo_texture` and `normal_texture` to `NoiseTexture2D`.
  - `LowSpecMemoryAndHDDOptimizer.vfx_node_pool` remains capped at `MAX_POOLED_VFX_NODES` with `vfx_node_pool[0].mesh is QuadMesh` and `vfx_glow_texture is GradientTexture2D`.
  - `Item3DViewportCard.viewport.size == Vector2i(256, 256)` with `transparent_bg == true` and `own_world_3d == true`.
  - Originality scan (`.github/workflows/godot-check.yml` & `scripts/verify-site.mjs`): ZERO occurrences (case-insensitive word match) of `Moretti|Klein|Amon|Aurmir|Soniathrym|Lilith|Flegrea|Gregrace|Farbauti|Kvastir|Ankewelt|Backlund|Lord of Mysteries|Beyonder|LoTM`.
  - `HOW_TO_INSTALL.md` == `lotm_vertical_slice/HOW_TO_INSTALL.md` and `HOW_TO_PLAY.md` == `lotm_vertical_slice/HOW_TO_PLAY.md`.
- **Maintain 100-HP starting balance** and **low-spec / 8GB HDD performance budgets** (`LowSpecMemoryAndHDDOptimizer` pooled VFX caps, `visibility_range_end = 180.0`, `256x256` SubViewport item cards, capped weather particle counts on 8GB/Iris Plus).
- **Note on local tools:** `blender` and `godot` binaries are not pre-installed in this Linux VM (`python3` with `numpy`+`PIL` and `node` are available; `trimesh`/`pygltflib` are not installed). Python scripts will generate/validate `.glb` binaries via a pure-Python `numpy` + `struct` glTF 2.0 builder (keeping `bpy` support) and PBR `.png` textures directly, while Godot `.gd` changes are verified via static/syntax checks and `run_tests.gd` updates (CI runs Godot 4.3 headless).

## Review Focus

1. **Missing PBR texture files at runtime:** `Model3DLoader.build_material()` looks up `res://assets/textures/<profile>_{albedo,orm,normal}.png`; every material profile in `asset_3d_manifest.json` + base profiles must have generated `512×512` PNGs and neutral/high-value detail albedo so tint multiplication never crushes colors.
2. **Socket alignment on redesigned weapons/hooks/mobs:** Changing weapon or creature geometry without preserving `Grip_Socket`, `Muzzle_Socket`, `Back_Socket`, and `dimensions_m` bounds breaks hand attachment and hitboxes—verified by `verify_overhaul_assets_and_gdscript.py`.
3. **Low-spec VRAM & draw-call regression:** Cap textures at `512×512`, keep `QuadMesh` + `GradientTexture2D` pool invariants, and cap weather particles for 8GB/Iris Plus.
4. **HUD clutter & controller navigation breakage:** Preserve all keyboard (`1-4`, `Z/X/C/V/F/Q/E/J/M/N/H/K/Tab/O/Esc`) and gamepad bindings plus mobile touch controls, and leave zero dead/unlinked buttons in Multiplayer.
5. **Save-file & test suite compatibility:** `body_type` (`"male"`/`"female"`), Pathway Evolution, and Weather fields must remain backwards-compatible with `save_migrations.gd` and pass every check in `tests/run_tests.gd`.

---

### Task 1: Top-50 Reference Teardown & Visual/UX Design Pillar Matrix (Mode A + B)

**Files:**
- Create: `docs/DESIGN-PILLARS-TOP50.md`

**Interfaces:**
- Produces: Concrete visual, silhouette, combat-feel, grappling, storytelling, and UI/UX rules referenced by Tasks 2–9.

- [x] **Step 1: Synthesize the Top-50 Reference Matrix across 5 pillars**
- [x] **Step 2: Define the Taros Visual & UI Token Spec**

---

### Task 2: Finish, Verify & Review Procedural PBR Object Texture Suite (`assets/textures/`)

**Files:**
- Verify/Complete: `lotm_vertical_slice/tools/generate_pbr_textures.py`
- Verify/Complete: `lotm_vertical_slice/assets/textures/*_{albedo,orm,normal}.png`
- Verify/Complete: `lotm_vertical_slice/scripts/rendering/model_3d_loader.gd`

**Interfaces:**
- Consumes: `material_profile` values from `lotm_vertical_slice/tools/asset_3d_manifest.json` (`abyssal_biolum_scales`, `arcane_crystal_and_gold`, `cultural_armor_trim_sheet`, `forged_steel_blade`, `gunmetal_and_walnut`, `oni_obsidian_lacquer`, `timber_leather_and_bone`, `generic`).
- Produces: Seamless tileable `512x512` `_albedo.png` (neutral/high-value detail maps floored >= `#12141A` so `albedo_color * albedo_texture` does not crush dark tints), `_orm.png` (R=AO, G=Roughness, B=Metallic), and tangent-space `_normal.png` maps for all 8 manifest profiles AND base material profiles (`steel`, `iron`, `brass`, `gold`, `wood`, `leather`, `cloth`, `stone`, `bone`, `chitin`, `fur`, `scales`, `crystal`, `glass`, `obsidian`, `eldritch`).

- [ ] **Step 1: Inspect the existing uncommitted `generate_pbr_textures.py`, `assets/textures/`, and `model_3d_loader.gd`**
  Verify every profile has seamless periodic generation, albedo detail luminance does not darken tinted `ORMMaterial3D` materials excessively, and `Model3DLoader.build_material()` resolves all profiles cleanly.

- [ ] **Step 2: Re-run generator if amended and verify all texture triplets**
  Run: `python3 lotm_vertical_slice/tools/generate_pbr_textures.py`
  Verify all expected `512x512` PNGs exist, have valid RGB channels, and `model_3d_loader.gd` has clean syntax.

---

### Task 3: Character Design, Male/Female Selection, Pathway Evolution (Seq 9 → 0), Anatomical Rig & SSS Skin Shader

**Files:**
- Create: `lotm_vertical_slice/assets/shaders/character_skin_sss.gdshader`
- Modify: `lotm_vertical_slice/scripts/entities/player_controller.gd`
- Modify: `lotm_vertical_slice/scripts/systems/save_manager.gd`
- Modify: `lotm_vertical_slice/scripts/rendering/model_3d_loader.gd` (`_build_humanoid`)

**Interfaces:**
- Consumes: Existing 14 face presets, 10 facial features, 14 melanin skin tones, 12 hairstyles, 8 builds, 10 outfit palettes, 8 headgear, 10 bloodline races, `ProgressionSystem.pathway_awakened`, and `SkillTreeSystem.skill_tree_changed`.
- Produces:
  1. `character_skin_sss.gdshader`: Godot 4 `shader_type spatial;` with `albedo_color`, `roughness` (`0.48–0.60`), warm hemoglobin wrap-lighting SSS (`sss_strength`, `sss_tint`), rim separation, and `sequence_glow_strength` / `sequence_glow_color`.
  2. Selectable **Male / Female** (`var body_type: String = "male"`, `set_body_type(new_type: String) -> void`) in `player_controller.gd` and persisted in `appearance_state["body_type"]` & `save_manager.gd` (safe default `"male"` on old saves).
     - Preserves all test-checked joint/mesh fields (`left_shoulder`, `right_shoulder`, `left_hip`, `right_hip`, `head_joint`, `weapon_joint`, `head_mesh`, `jaw_mesh`, `brow_mesh`, `eye_meshes`, `hair_mesh`, `torso_mesh`, `coat_mesh`, `sash_mesh`, `left_arm`, `right_arm`, `left_leg`, `right_leg`).
     - Upgrades to 7.5-head proportions with articulated forearm/gauntlet, shin/boot tops with return lips, sculpted nose bridge, cheekbones, ears, collar/lapels, belt cinch:
       - `"male"`: broader shoulder offset (`±0.40`), planar superellipse pectoral plate (`W:Z ≈ 1.75:1`, crisp horizontal costal shelf, tension-bridged coat chest — never round domes), squared jaw (`1.04, 1.0, 1.02`).
       - `"female"`: narrower shoulder offset (`±0.34`), waist cinch (`0.86x`), hip/coat flare (`1.10x`), outward-splayed (`16°`) teardrop bust relief under tailored coat lapels, softer tapered jaw (`0.90, 0.92, 0.94`), poised stance.
     - Applies `character_skin_sss.gdshader` to skin meshes across all 14 melanin tones while keeping `_pre_haki_materials` compatible with Armament Aura.
  3. **Sequence 9 → Sequence 0 / Mastery Evolution Visuals** (`evolution_visual_root: Node3D`, `apply_pathway_evolution_visuals(pathway_name: String, seq_rank: int, mastery_ratio: float = 0.0) -> void`):
     - `seq_rank == 10`: clean mortal Victorian attire (plus subtle martial brass crest if `mastery_ratio > 0.25`).
     - `seq_rank 9..7`: pathway-tinted iris luminescence (`1.1x–1.6x`), glowing arcane cuff/sash trim, 2 floating spirit motes.
     - `seq_rank 6..4`: skin rune-vein luminescence (`sequence_glow_strength`), floating dorsal sigil crest behind shoulders, elevated coat collar & ethereal hem shimmer.
     - `seq_rank 3..0` or `mastery_ratio >= 0.85`: rotating multi-ring astral halo/crown behind `head_joint`, orbiting sequence rings, full pathway-tinted mantle transformation & radiant eyes (`2.4x–3.2x`), animated smoothly in `_process(delta)`.
  4. `Model3DLoader._build_humanoid()`: layered pauldrons, breastplate/coat lapels, belt/sash, greaves for `armor_01..14` and `attire_01..08`.

- [ ] **Step 1: Create `character_skin_sss.gdshader`**
- [ ] **Step 2: Add Male/Female `body_type`, Pathway Evolution visuals (`apply_pathway_evolution_visuals`), 7.5-head sculpted geometry, and SSS skin integration in `player_controller.gd` + `save_manager.gd`**
- [ ] **Step 3: Upgrade `Model3DLoader._build_humanoid()`**

---

### Task 4: Weapons (54), Grappling Hooks (5), Ammo (2), Armor/Attire (22), Items (24), Stations (6) & Vehicles (2) Overhaul

**Files:**
- Modify: `lotm_vertical_slice/tools/generate_all_3d_glb_assets.py` (add pure-Python `numpy` + `struct` glTF 2.0 `.glb` binary exporter alongside existing `bpy` path, plus archetype-specific multi-part builders)
- Modify: `lotm_vertical_slice/scripts/rendering/model_3d_loader.gd` (`_build_weapon`, `_build_item`, `_build_station`)
- Regenerate: `lotm_vertical_slice/assets/models/{weapons,hooks,items,stations,vehicles,armor,attire}/*.glb` (115 GLBs)

**Interfaces:**
- Consumes: `asset_3d_manifest.json` dimensions, `socket_marker` (`Grip_Socket`, `Muzzle_Socket`), `collision_suffix` (`-col`), primary/secondary/emission hex palettes, `lod0_tris` budgets.
- Produces: Valid glTF 2.0 `.glb` files (`0x46546C67` magic, `POSITION`/`NORMAL`/`TEXCOORD_0`, indexed triangles, `60/30/10` PBR material zoning, exact socket child node) matching `dimensions_m` bounds and `<= lod0_tris`:
  - *Swords/Katanas/Daggers/Greatswords*: beveled diamond/hexagonal blade + fuller groove, `habaki`/ricasso collar, sculpted crossguard quillons, elliptical/octagonal grip (`1.45:1` ratio) with palmswell, counterweight pommel.
  - *Axes/Hammers/Polearms*: octagonal haft, riveted wrap-around collar/ferrule, chamfered crescent beard-axe or beveled warhammer cheeks + back-spike.
  - *Firearms/Bows*: 3-mass breakup (octagonal barrel + muzzle collar, lock/steam receiver, raked `108°` walnut grip/stock + trigger guard); recurve limbs + contoured riser + string.
  - *Gauntlets/Claws*: articulated forearm bracer, knuckle lames, curved talons.
  - *Arcane Staves/Wands*: twisted shaft, ferrule rings, 4-pronged cradle claw holding faceted crystal/orb.
  - *Grappling Hooks (5)*: winch drum housing, collared shank, 3–4 curved barbed talons.
  - *Armor/Attire (22), Items (24), Stations (6), Vehicles (2)*: layered multi-part Victorian-occult geometry (Steam-Car with boiler/chassis/4 spoked wheels/brass lamps; Ship with stepped hull/deckhouse/mast/sails; Forge anvil/hearth/bellows; Cauldron/tripod/runes).

- [ ] **Step 1: Add pure-Python glTF 2.0 binary `.glb` writer & multi-part weapon/hook/prop/armor/station/vehicle builders to `generate_all_3d_glb_assets.py`**
- [ ] **Step 2: Upgrade `Model3DLoader._build_weapon()`, `_build_item()`, and `_build_station()`**
- [ ] **Step 3: Regenerate all 115 non-mob GLBs and verify glTF 2.0 headers, socket nodes, dimensions, and `lod0_tris` budgets**

---

### Task 5: Animals & Creatures (30 Mobs) Overhaul

**Files:**
- Modify: `lotm_vertical_slice/tools/generate_all_3d_glb_assets.py` (multi-part biomechanical creature-family builders)
- Modify: `lotm_vertical_slice/scripts/entities/enemy_ai.gd` (upgraded creature anatomy, glowing weak-point/eye materials, Phase II enrage visual shift at `<= 50%` HP, archetype joint animation)
- Modify: `lotm_vertical_slice/scripts/rendering/model_3d_loader.gd` (`_build_mob()`)
- Regenerate: `lotm_vertical_slice/assets/models/mobs/*.glb` (30 GLBs)

**Interfaces:**
- Consumes: All 30 mob specs (`mob_01`..`mob_30`) including `Mossback_Strider`, `vfx_socket_name`, `eye_hex`, `eye_emission_energy`, `dimensions_m`, `lod0_tris`.
- Produces: Biomechanical silhouettes per creature family (`quadruped`, `raptor`, `wyvern`, `serpent`, `arachnid`, `golem`, `titan`, `oni`, `aquatic`) with deep-narrow ribcage barrel (`Z:X ≈ 1.45:1`), abdominal tuck-up, muscular haunches, 2-block cranium + snout + brow + glowing eyes, species horns/antlers/wings/carapace, and exact `Back_Socket` / `vfx_socket_name`.
- **Test invariants in `enemy_ai.gd`:** Keep `head_joint != null`, keep `leg_pivots.size() == 2` for `"raptor"` (`Thorn_Raptor` — put raptor forelimbs in `var arm_pivots: Array[Node3D] = []`), and keep `_make_mat()` returning `StandardMaterial3D` with `albedo_texture is NoiseTexture2D` and `normal_texture is NoiseTexture2D`.

- [ ] **Step 1: Add creature-family mesh builders to `generate_all_3d_glb_assets.py`**
- [ ] **Step 2: Regenerate `assets/models/mobs/mob_01..30.glb` and verify bounds (`Mossback_Strider` `(1.8, 1.5, 2.6)`) & sockets**
- [ ] **Step 3: Upgrade `enemy_ai.gd` creature rig articulation & Phase II visual shift + `Model3DLoader._build_mob()`**

---

### Task 6: Special Effects (VFX), Pathway Evolution Scaling (Seq 9 → 0), Grapple Tether & Aura Shaders

**Files:**
- Create: `lotm_vertical_slice/assets/shaders/aura_haki_rim.gdshader`
- Create: `lotm_vertical_slice/assets/shaders/vfx_slash_arc.gdshader`
- Modify: `lotm_vertical_slice/scripts/systems/combat_feedback_system.gd`
- Modify: `lotm_vertical_slice/scripts/systems/aura_haki_system.gd`
- Modify: `lotm_vertical_slice/scripts/world/world_manager.gd` (`spawn_vfx_burst()`)
- Modify: `lotm_vertical_slice/scripts/entities/player_controller.gd` (taut glowing grapple tether, hook latch sparks, weapon trail ribbon, Sequence `9 → 0` scaled `Z`/`X`/`C`/`V` skill VFX)

**Interfaces:**
- Consumes: `LowSpecMemoryAndHDDOptimizer.vfx_node_pool` (preserve `MAX_POOLED_VFX_NODES`, `QuadMesh`, and `GradientTexture2D`), `ProgressionSystem.sequence_rank` (10→0), `SkillTreeSystem` mastery count.
- Produces:
  - `aura_haki_rim.gdshader` (Armament obsidian-metallic + Fresnel rim lightning scaled by stage & sequence rank; Observation cyan/violet pulse) and `vfx_slash_arc.gdshader` (crescent blade/spell arc with soft dissolve & HDR glow).
  - Sequence `9 → 0` & Mastery scaling on hitstop, parry shockwave rings, shield-shatter bursts, weapon trails, and `Z`/`X`/`C`/`V` abilities.
  - `CombatFeedbackSystem.register_hit()` emits `impact_triggered` once per call and handles null `player`/`world`.

- [ ] **Step 1: Create `aura_haki_rim.gdshader` and `vfx_slash_arc.gdshader`**
- [ ] **Step 2: Upgrade `aura_haki_system.gd` and `combat_feedback_system.gd` with Sequence 9 → 0 scaling**
- [ ] **Step 3: Upgrade `world_manager.gd` `spawn_vfx_burst()` and `player_controller.gd` grapple tether, weapon trails & escalated skill VFX**

---

### Task 7: Ground Texture Overhaul Across All 11 Biomes

**Files:**
- Modify: `lotm_vertical_slice/tools/generate_pbr_textures.py` (add 8 seamless `512×512` ground profiles: `terrain_grass`, `terrain_stone`, `terrain_sand`, `terrain_snow`, `terrain_ash`, `terrain_cobble`, `terrain_swamp`, `terrain_crystal`)
- Create: `lotm_vertical_slice/assets/textures/terrain_*_{albedo,orm,normal}.png`
- Modify: `lotm_vertical_slice/scripts/world/world_manager.gd` (`_ensure_shared_chunk_resources()` + `apply_weather_surface_state(wetness: float, snow_cover: float)`)

**Interfaces:**
- Consumes: 11 biome keys in `WorldManager._biome_terrain_mats` and `assets/textures/terrain_*.png`.
- **Critical Test Invariant:** All 11 materials in `_biome_terrain_mats` MUST remain `StandardMaterial3D` with `albedo_texture is NoiseTexture2D` AND `normal_texture is NoiseTexture2D` (`normal_enabled = true`). Layer the `512×512` PBR ground PNGs via `detail_enabled = true`, `detail_albedo`, `detail_normal`, `uv1_triplanar = true`, `uv1_world_triplanar = true` (`uv1_scale = Vector3(0.14, 0.14, 0.14)`).

- [ ] **Step 1: Add 8 ground/biome PBR texture profiles to `generate_pbr_textures.py` and generate PNGs**
- [ ] **Step 2: Upgrade `_ensure_shared_chunk_resources()` and add `apply_weather_surface_state()` in `world_manager.gd`**

---

### Task 8: Dynamic Weather & Weather Crisis System (Rain, Wind, Snow & Cataclysms)

**Files:**
- Create: `lotm_vertical_slice/scripts/systems/weather_crisis_system.gd` (`class_name WeatherCrisisSystem`)
- Modify: `lotm_vertical_slice/scripts/world/world_manager.gd` (camera-anchored low-spec precipitation particles, sky/fog/sun/lightning response, ground wetness/frost hook)
- Modify: `lotm_vertical_slice/scripts/entities/player_controller.gd` (wind drift, grapple wind-bow, snow chill mitigated by Torch `[T]` / Aura `[H]`)
- Modify: `lotm_vertical_slice/scripts/systems/command_system.gd` (`/weather <clear|overcast|rain|wind|snow|blood_tempest|ash_blizzard|astral_maelstrom|crisis|status>`)
- Modify: `lotm_vertical_slice/scripts/systems/save_manager.gd` (optional world weather persistence with safe fallback)
- Modify: `lotm_vertical_slice/scripts/main.gd` (wire `WeatherCrisisSystem`)

**Interfaces:**
- Produces: `WeatherCrisisSystem` with normal states (`CLEAR`, `OVERCAST`, `RAIN`, `WIND_GALE`, `SNOW`) and crisis states (`BLOOD_TEMPEST`, `ASH_BLIZZARD`, `ASTRAL_MAELSTROM`), biome-weighted transitions, `set_weather(state_name: String, duration_sec: float = 180.0) -> Dictionary`, `get_wind_vector() -> Vector3`, `get_status_summary() -> Dictionary`.
- Low-spec safe: scales particle amounts down automatically under `LowSpecMemoryAndHDDOptimizer.is_8gb_hdd_profile_active`.

- [ ] **Step 1: Implement `weather_crisis_system.gd`**
- [ ] **Step 2: Add camera-anchored Rain, Wind, Snow & Lightning VFX + ground/sky response in `world_manager.gd`**
- [ ] **Step 3: Wire wind/chill hooks in `player_controller.gd`, `/weather` in `command_system.gd`, save persistence in `save_manager.gd`, and setup in `main.gd`**

---

### Task 9: Top-20 Skill Tree Teardown & Maximum-Quality UI/UX "Deslop" Overhaul (Laws of UX, Main Menu, Male/Female Creator, Constellation Skill Tree, HUD & Companion Web Hub)

**Files:**
- Create: `docs/TEARDOWN-TOP20-SKILL-TREES.md` (Mode A + Mode B teardown across Top 20 Skill Tree RPGs: Path of Exile 1/2, FFX Expert Sphere Grid, Skyrim, Cyberpunk 2077 2.0, Witcher 3, Sekiro, Borderlands 3, Diablo II/IV, Divinity: OS II, Hades Mirror of Night, Ghost of Tsushima, Horizon Forbidden West, God of War Ragnarök, Clair Obscur / Persona 5 / Metaphor, Monster Hunter Wilds/World, Salt & Sanctuary, Grim Dawn Devotion Constellations, AC Valhalla, Baldur's Gate 3 / Dragon Age, Nioh 2 — separating reusable mechanisms from copyrighted expression with Fit scores and evidence labels)
- Modify: `lotm_vertical_slice/scripts/systems/skill_tree_system.gd` (preserve all 45 `NODES`, costs `LEAF_REFUND_GOLD=15`/`FULL_RESPEC_GOLD=50`, and existing methods; add `get_unlock_path(target_node_id)`, `get_unlock_path_cost(target_node_id)`, `unlock_path_to(target_node_id, progression)`, `get_node_tags(node_id)`, `search_nodes(query, branch_filter)`, `get_branch_mastery_progress(branch)`, and `get_build_summary()`)
- Create: `lotm_vertical_slice/scripts/ui/taros_ui_theme.gd` (`class_name TarosUITheme`)
- Create: `lotm_vertical_slice/scripts/ui/skill_tree_constellation.gd` (`class_name SkillTreeConstellation`)
- Modify: `lotm_vertical_slice/scripts/ui/item_3d_viewport_card.gd`
- Modify: `lotm_vertical_slice/scripts/ui/core_loop_hud.gd`
- Modify: `lotm_vertical_slice/scripts/ui/hud_controller.gd`
- Modify: `site/styles/tokens.css`, `site/styles/main.css`, `site/index.html`, `site/play.html`, `site/scripts/app.js`

**Interfaces:**
- Consumes: `HUDController` signals, input bindings (`1-4`, `Z/X/C/V/F/Q/E/J/M/N/H/K/Tab/O/Esc`), `PlayerController.set_body_type()`, `ProgressionSystem.sequence_rank`, `SkillTreeSystem` (45 nodes across 5 branches), `OnlineCrossplayAndMobileSystem`, `WeatherCrisisSystem`, and `Item3DViewportCard` `256x256` contract.
- Produces:
  1. `docs/TEARDOWN-TOP20-SKILL-TREES.md`: Top-20 Skill Tree breakdown & Taros integration design.
  2. `SkillTreeSystem` Top-20 mechanics (`get_unlock_path`, `get_unlock_path_cost`, `unlock_path_to`, `get_node_tags`, `search_nodes`, `get_branch_mastery_progress`, `get_build_summary`).
  3. `TarosUITheme`: Victorian-occult tokens (`#12141A`, `#1B1F2A`, `#C89B3C`, `#EAE0CC`, `#B8AE99`, `#9B9280` `>= 4.5:1` disabled text, `#8B2635`, `#9E66FA`), `>= 44px` interactive controls, `2px #EAE0CC` keyboard/gamepad focus ring.
  4. `SkillTreeConstellation`: Interactive 5-branch DAG canvas (`_draw()` astral backdrop + illuminating branch emblem on 9/9 mastery, Bezier energy conduits with Locked / Available / **Planned Route Highlight** / Unlocked pulsing states, Search & tactical Tag filter bar, Goal-Gradient branch mastery & Seq `9→0` synergy bar, right-side Tactical Inspector with 1-click Unlock Node / **Unlock Full Path**, Undo Leaf, 2-click inline confirmed Full Respec, and Live Active Build Summary drawer; full mouse + keyboard + gamepad D-pad & `L1`/`R1` navigation).
  3. **Minecraft-Style Main Menu (`hud_controller.gd`):**
     - *View A — Title Hub:* **Continue Journey** (enabled only if `save_manager` has a slot), **New Journey / Character Creator**, **Multiplayer (Room Code)**, **Settings** (opens `settings_panel` directly from Title Hub with Back to Title), **Quit Game**.
     - *View B — Character Creator:* Top **[ Male ] [ Female ]** segmented selector calling `player.set_body_type()`, 3 grouped tabs (`Identity & Bloodline`, `Face, Skin & Hair`, `Build & Attire`), turntable rotation, seed, **Back to Title**, **ENTER WORLD**.
     - *View C — Multiplayer Hub (Zero Dead Links):* Wired ONLY to `host_online_crossplay_session` and `join_online_crossplay_session`; unimplemented modes (*Public Matchmaking*, *Cloud Realms*, *Server Browser*) are `disabled = true`, `focus_mode = Control.FOCUS_NONE`, with `"Not in Local Build — Use Direct Room Code"` badge.
  4. **In-Game HUD, `Item3DViewportCard` & `CoreLoopHUD`:** Clean 4-corner anchors + top-left Weather/Crisis pill + Sequence Rank badge; preserve `256x256` `transparent_bg` `own_world_3d` `msaa_3d in [MSAA_DISABLED, MSAA_2X]` on `Item3DViewportCard`.
  5. **Companion Website (`site/`):** Sync visual design & showcase new features while passing every check in `node scripts/verify-site.mjs`, plus check Vercel deployment context via `vercel-plugin` MCP.

- [ ] **Step 1: Author `docs/TEARDOWN-TOP20-SKILL-TREES.md` & add Top-20 route-planner/search/build-summary APIs to `skill_tree_system.gd`**
- [ ] **Step 2: Create `taros_ui_theme.gd` and `skill_tree_constellation.gd`**
- [ ] **Step 3: Upgrade `item_3d_viewport_card.gd` & `core_loop_hud.gd`**
- [ ] **Step 4: Redesign Main Menu (Title Hub, Male/Female Character Creator, Front-Page Settings, strictly-wired Multiplayer), integrate `SkillTreeConstellation`, and declutter HUD in `hud_controller.gd`**
- [ ] **Step 5: Align `site/` companion web UI/UX, run `node scripts/verify-site.mjs`, and check Vercel MCP alignment**

---

### Task 10: Comprehensive Verification, Pre-Existing Originality Cleanup & Whole-Branch SDD Review

**Files:**
- Modify: `lotm_vertical_slice/tools/asset_3d_manifest.json` (`itm_13` `"name"` and `"source_name"` renamed to `"Arcane Characteristic"` — preserving ID `itm_13`, dimensions, sockets, and 145 count — and regenerate `itm_13.glb` so CI `.github/workflows/godot-check.yml` `originality-scan` passes with 0 matches)
- Create: `lotm_vertical_slice/tools/verify_overhaul_assets_and_gdscript.py`
- Modify: `lotm_vertical_slice/tests/run_tests.gd` (add tests for PBR & ground textures, GLB glTF 2.0 headers/bounds, `set_body_type("male"|"female")`, `apply_pathway_evolution_visuals`, `WeatherCrisisSystem`, `SkillTreeSystem` Top-20 route-planner/search/build-summary APIs, and `TarosUITheme` / `SkillTreeConstellation`)
- Modify: `VERIFICATION-LOG.md`

- [ ] **Step 1: Fix `itm_13` originality scan label & regenerate `itm_13.glb`; implement `verify_overhaul_assets_and_gdscript.py` and expand `tests/run_tests.gd`**
- [ ] **Step 2: Run all verification suites (`verify_overhaul_assets_and_gdscript.py`, `node scripts/verify-site.mjs`, `node scripts/test-package-release.mjs`, CI originality grep) and update `VERIFICATION-LOG.md`**
- [ ] **Step 3: Run SDD Final Whole-Branch Review (`9479406..HEAD`) and resolve any findings**

---

### Task 11: Separate 5-Agent Independent Top-20 Grading Panel & `>= 9.75 / 10.00` Remediation Loop

**Files:**
- Create: `docs/TOP20-GRADING-REPORT.md`
- Modify: Any files flagged `< 9.75 / 10.00` during remediation rounds + update `VERIFICATION-LOG.md`

- [ ] **Step 1: Define read-only `top20-domain-grader` subagent and dispatch 5 independent grading agents concurrently across:**
  1. Character Design, Male/Female Anatomy, SSS Skin Shader & Pathway Evolution (`Seq 9 -> 0`)
  2. 145 3D Models & 96 PBR Object/Ground Textures
  3. Combat Feedback, VFX Shaders, Grappling Hook Traversal & Dynamic Weather/Crisis System
  4. Top-20 Constellation Skill Tree System, Route Planner, Search, Build Synergies & Graph UX
  5. Main Menu, 4-Corner HUD, Companion Web Hub (`site/`), 21 Laws of UX, WCAG 2.1 AA Accessibility & Test/Verification Suite
- [ ] **Step 2: While ANY overall domain or individual sub-area/functionality score is `< 9.75 / 10.00`, dispatch `sdd-implementer` to remediate every deduction, re-verify, commit, and re-grade with fresh `top20-domain-grader` agents until 100% of scores are `>= 9.75 / 10.00`**
- [ ] **Step 3: Record final verified scores and commits in `docs/TOP20-GRADING-REPORT.md` & `VERIFICATION-LOG.md` and clean up SDD scratch workspace**

