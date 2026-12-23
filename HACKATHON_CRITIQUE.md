# Legends of the Taros — Hackathon Judge Critique (v1.7.3 → Resolved in v1.8.0 / v1.8.1)

> [!NOTE]
> **v1.8.0 Remediation Update (`2026-12-23`):** All P0/P1 fixes and approved upgrades from this critique have been implemented and verified for release **v1.8.0**:
> - **F0 (Public Distribution):** Repository made **PUBLIC** (`arthuronwubiko-cloud/taro-model`, verified HTTP 200 unauthenticated downloads) + post-publish unauthenticated `curl -sfIL` gate added to `release.yml`.
> - **F1 (Missing Manifest):** Moved `asset_3d_manifest.json` → `res://data/asset_3d_manifest.json` + automated export-exclusion guard in `verify_overhaul_assets_and_gdscript.py` (96 errors → 0).
> - **F2 (`BoneAttachment3D` Spam):** Fixed reparenting/rebinding in `humanoid_rig.gd` and `enemy_ai.gd` (~546 `skeleton_updated` errors → 0).
> - **F3 (Exported Binary Smoke Gate):** Added `smoke_autoplay.gd`, `tests/runtime_error_baseline.json` (`max_total: 0`), and `smoke-linux` Xvfb job in `release.yml`.
> - **F4 / U7 (Feel & Regression Tests):** Added `tests/suites/test_v180_critique_fixes.gd` covering manifest, attachments, camera `SpringArm3D`, coyote/jump buffer, read-only dict, audio/TTS guard, HUD/F3 isolation, F9 onboarding, 300-frame pose drift, 34 creatures, multiplayer, accessibility, and barrier shader.
> - **F5 (Camera Clipping) & U4 (Feel):** Added `SphereShape3D (r=0.25)`, `collision_mask = 1`, self-exclusion, and shoulder-offset wall raycast clamping in `player_controller.gd`, plus `0.12 s` coyote time, `0.15 s` jump buffer, and `camera_shake_scale`.
> - **F6 (Read-Only Dict):** Replaced `active_motion_profile.clear()` with `active_motion_profile = {}` in `player_controller.gd` (2+ errors → 0).
> - **F7 (Null Synth / Dummy Audio):** Guarded `AudioServer` Dummy driver and Linux `libspeechd.so.2` in `audio_manager.gd`, `dialogue_and_voice_system.gd`, and `settings_system.gd` (2 errors → 0).
> - **F8 (HUD Overlaps & Blank Minimap):** Moved F3 `perf_stats_panel` to its own top-right `CanvasLayer`, added 56 px priority de-overlap in `compass_bar_widget.gd`, and added a Proving Grounds arena schematic in `minimap_widget.gd`.
> - **F9 (First-Run Dead End):** Routed Singleplayer with zero saves directly to Create World (`HUDStarterMenu.singleplayer_entry_view`).
> - **F10 / U10 (README Sync & Hero):** Extended `sync-site-release.mjs` + `verify-site.mjs` for `README.md` parity and added a hero screenshot + 1-sentence hook at the top of `README.md`.
> - **F11 (Signing):** Kept existing macOS Developer ID + `notarytool` workflow and added a dormant Windows Azure Artifact Signing step in `release.yml` (activates once secrets are provisioned).
> - **F13 (Repo Hygiene):** Moved internal AI-skill docs (`ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, `skills/`) into `docs/internal/` (no history rewrite).
> - **Models, Animation & Art (`U1`, `U13`, Creature Audit):** Natural 3.6 s relaxed breathing idle (`humanoid_animator.gd`); translucent Fresnel + scrolling-noise barrier shader and triplanar cobble/stone materials (`tutorial_proving_grounds.gd`); biological scales (`1.50 m`–`4.60 m`), `180°` Quaternius forward yaw fixes, and randomized idle phase across all 34 creatures (`creature_asset_library.gd`, `enemy_ai.gd`, `docs/CREATURE_AUDIT.md`).
> - **Engine & Multiplayer (`U2`, `U9`, `U11`):** Upgraded Godot `4.3` → `4.6.3`; added `MultiplayerSpawner` + `NetworkedPlayerProxy` (`MultiplayerSynchronizer`) + `docs/MULTIPLAYER.md`; added `camera_shake_scale`, `ui_scale_factor`, and `ACCESSIBILITY_CHECKLIST.md`.
> - **v1.8.1 Follow-up (`2026-12-23`):** Visually verified Godot 4.6.3 live render (`docs/critique/v181_proving_grounds.jpg`) — fixed Godot 4.6 GLB empty `MeshInstance3D.skeleton` skinning T-pose across all humanoids & 34 creatures, added explicit 12-triangle runtime `BlendSpace2D` triangulation, compacted `TutorialHudOverlay` to top-left, added plain-language stat tooltips + tutorial stat-badge deferral, added `PlayerCameraHelper` + `RigAttachmentHelper` + `.editorconfig` + line-count ratchet (`F12`), added typed `ItemSpecResource` / `CreatureSpeciesResource` (`U6`), added `AudioManager.toggle_master_mute()` & `VR (Experimental)` label, generated `docs/legal/third-party-sbom.json` (177 assets), added `tools/audit_asset_footprint.py`, and expanded tests to **48/48 suites (282/282 tests)** with **0 runtime ERRORs**.
> - **Not done / requires external credentials or GPU hardware:** Real GPU 60s video trailer recording, itch.io `butler` deploy (needs itch API key), live code-signing execution (needs Azure/Apple secrets), full god-object split of all 5,800-line scripts (kept surgical to protect stability), and Git LFS history rewrite (explicitly excluded).


> **Judge:** Leo (Antigravity) · **Date:** 2026-12-21 · **Build reviewed:** `v1.7.3` (`main` @ `ae9d330`)
> **Method:** full repo inspection + metrics, live website checks, web research on comparable projects, and **an actual run of the shipped Linux release binary** (`LegendsOfTheTaros-v1.7.3-Linux-x86_64`) under Xvfb with software OpenGL (llvmpipe), driven with simulated mouse/keyboard input and screenshotted.

> [!NOTE]
> Software rendering runs at ~4 FPS, so **performance, frame pacing, and "feel" could not be judged fairly** from the sandbox run. Visuals, UI layout, flow, and runtime error logs are reliable.

---

## 1. Overall Verdict

| | |
| :--- | :--- |
| **Overall weighted score** | **5.8 / 10** |
| **One-line verdict** | Enormously ambitious and impressively engineered *around* the game (CI, release pipeline, license audit, docs), but the *game itself* is wide, not deep: dozens of systems, little polish, runtime errors in the shipped build, and **nobody outside the owner can download it**. |
| **Would it place?** | Likely an honourable mention for "Most Ambitious" / "Best DevOps". It would lose to smaller entries that have one polished, juicy, 5-minute loop and a public download link. |

### Weighting used (standard Devpost/MLH-style game hackathon rubric)

| Category | Weight | Score | Weighted |
| :--- | :---: | :---: | :---: |
| Technical Execution (complexity, architecture, testing, CI, performance) | 30% | 6.5 | 1.95 |
| Innovation / Originality | 15% | 7.0 | 1.05 |
| Design & UX (gameplay, feel, art, animation, UI) | 20% | 5.0 | 1.00 |
| Completeness / Working Demo | 20% | 5.0 | 1.00 |
| Presentation (docs, site, distribution, pitch) | 15% | 5.5 | 0.83 |
| **Total** | 100% | | **5.8** |

---

## 2. What I Saw In-Game (v1.7.3 Linux release binary)

````carousel
![Main menu — strong first impression, cohesive gold/navy theme](docs/critique/s_75.jpg)
<!-- slide -->
![Select World with zero saves — dead end; character in stiff fists-clenched idle](docs/critique/g_1.jpg)
<!-- slide -->
![Proving Grounds tutorial — clear objectives, but panel covers the top-centre of the screen](docs/critique/p_1.jpg)
<!-- slide -->
![Walking toward the gate — translucent wall with tiled yellow squares fills the screen](docs/critique/p_2.jpg)
<!-- slide -->
![Camera clipping into geometry — SpringArm3D exists but lacks shape/mask/exclusion and offsets laterally into walls](docs/critique/p_3.jpg)
<!-- slide -->
![F3 overlay drawn on top of the player card; compass distance labels overlap](docs/critique/p_6.jpg)
````

### Runtime log from 3 minutes of play (654 `ERROR` lines)

| Count | Error | Meaning |
| ---: | :--- | :--- |
| 363 | `Attempt to disconnect a nonexistent connection ... Signal: 'skeleton_updated'` | `BoneAttachment3D` nodes are being re-bound/re-parented repeatedly (racial attachments / equipment sockets in `humanoid_rig.gd`). |
| 183 | `Signal 'skeleton_updated' is already connected` | Same root cause — attachments re-assigned `bone_name`/external skeleton while already bound. |
| 96 | `Asset3DSpecRegistry: cannot read res://tools/asset_3d_manifest.json` | **Shipping bug.** `export_presets.cfg` has `exclude_filter="tests/*,tools/*,docs/*"`, so the manifest the runtime depends on is **not in the exported .pck**. |
| 5 | `Item3DViewportCard: unknown asset wpn_01 / itm_11 / hook_01` | Knock-on effect of the missing manifest → hotbar 3D item cards render empty. |
| 2 | `Dictionary is in read-only state` | A `const` Dictionary (or a read-only copy) is being mutated at runtime. |
| 2 | `Parameter "synth" is null` | Audio generator path not guarded when the audio driver falls back to Dummy. |

> [!IMPORTANT]
> The CI "Engine ERROR gate" passes at 4/4 because it only covers the **headless unit-test run**, never the **main scene in an exported build**. All of the errors above ship to players.

---

## 3. Scorecard — Every Aspect

| # | Aspect | Score | Headline |
| :-: | :--- | :---: | :--- |
| 1 | Innovation / Originality | **7.0** | Original "Taros" mythos + pathway system; genre mash-up is bold but derivative in parts. |
| 2 | Technical Ambition / Complexity | **8.5** | 96k lines of GDScript, 40+ systems, VR, co-op, procedural rig — genuinely huge. |
| 3 | Code Architecture & Maintainability | **4.5** | God objects (5,787-line `player_controller.gd`, 4,282-line `world_manager.gd`), **one** `.tscn` for the whole game, 184 `has_method` duck-type calls. |
| 4 | Code Style / Typing / Conventions | **6.0** | Mostly typed, consistent tabs and `class_name`s; but stringly-typed dictionaries everywhere. |
| 5 | Core Gameplay Loop / Fun | **5.0** | Breadth over depth: no single loop feels finished or rewarding in the first 5 minutes. |
| 6 | Controls & Game Feel | **4.5** | Three control regressions reached the user (limbo pose, lost mouse-look, no arrow keys); camera clips through walls. |
| 7 | Visual Art Direction | **5.5** | Strong menu; in-world mixes low-poly blocks, photoreal PBR stone and stylised characters; over-tiled textures. |
| 8 | Character Models & Animation | **4.0** | Fully procedural animation, no authored clips; stiff idle; attachments only recently made to stick. |
| 9 | UI / HUD | **6.0** | Cohesive theme and icons, but HUD clutter, overlapping labels, blank minimap, F3 overlap. |
| 10 | Onboarding / Tutorial | **6.5** | Proving Grounds with checklists is good; Singleplayer with zero worlds dead-ends. |
| 11 | Audio | **6.0** | 313 OGG files across music/SFX/ambient/voice; could not audition (no audio in sandbox). Null-synth error. |
| 12 | World & Level Design | **5.5** | Biomes, academy, hub plaza exist; layout is boxy and generated-in-code, lacking landmarks and composition. |
| 13 | Narrative & Quests | **7.0** | 27-volume saga bible, 100 quests — impressive volume; quality/pacing unproven in play. |
| 14 | Progression Systems | **7.0** | 45-node skill tree, 31 pathways, 140 achievements, crafting, forging — deep on paper. |
| 15 | Testing & QA | **6.0** | 269 tests / 7,324 assertions is excellent for logic; zero scene/input/visual tests, so feel bugs slip. |
| 16 | CI/CD & Release Engineering | **8.5** | Parallel 8-minute releases, SHA-256 manifests, version parity, originality scan — best-in-class for a jam. |
| 17 | Documentation | **7.0** | Extensive, but sprawling and **stale** (root README still advertises `v1.7.1`). |
| 18 | Website | **7.5** | Fast static site, strict CSP + HSTS + `X-Frame-Options`, WCAG AA contrast; but download buttons 404 for the public. |
| 19 | Distribution / Access | **2.5** | Repo is **PRIVATE** → `releases/latest` and every download link return **404** for judges and players. |
| 20 | Accessibility | **6.0** | Accessibility button, full remapping, arrow keys; no evidence of subtitles sizing, colour-blind modes, or motion options in-game audit. |
| 21 | Performance & Footprint | **5.0** | 655 MB binary, ~600 MB download; no profiling data; no LOD/occlusion evidence. Couldn't measure FPS fairly. |
| 22 | VR (OpenXR) | **4.5** | Action map + IK code exist; no hardware verification, no comfort options evidence (vignette, snap-turn). |
| 23 | Multiplayer / Co-op | **3.5** | 453-line custom system; no `MultiplayerSpawner`/`MultiplayerSynchronizer`; untested across machines. |
| 24 | Security, Legal & Licensing | **7.5** | 177-asset license register with automated audit is exceptional; binaries unsigned (SmartScreen/Gatekeeper warnings). |
| 25 | Repo Hygiene | **5.0** | 450 MB git pack with no Git LFS; unrelated AI-skill docs at repo root (`ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, `skills/`). |
| 26 | Pitch / Demo-ability | **5.0** | No GIF/trailer/screenshot at the top of README; feature-count marketing instead of a 30-second hook. |

---

## 4. Per-Aspect Critique (where it hurts and how to improve)

### 1. Innovation / Originality — 7.0
- **Good:** original setting, pathway/sequence progression, word-boundary originality scan in CI to avoid IP leakage.
- **Weak:** reads as "Minecraft creative + ARK anatomy + One Piece fruits + Genshin HUD + VR". Judges reward a *single sharp hook*.
- **Improve:** pick one signature mechanic (e.g. pathway transformations changing traversal) and build the whole demo around showing it off in 60 seconds.

### 2. Technical Ambition — 8.5
- **Good:** procedural humanoid rig, PBR library, weather, chunk store, VR, co-op, crafting, skill tree, all in GL Compatibility.
- **Weak:** ambition outpaces verification; many systems are "present" rather than "proven".
- **Improve:** freeze features; spend the next cycle proving the top 5 systems end-to-end with scene tests.

### 3. Code Architecture — 4.5
- **Problems:** `player_controller.gd` (5,787 lines), `world_manager.gd` (4,282), `humanoid_rig.gd` (3,152), `hud_gameplay_builder.gd` (2,621). Everything constructed in code from a single `main.tscn`, so nothing is inspectable in the editor. 184 `has_method()` checks signal missing interfaces.
- **Improve:**
  1. Split `player_controller.gd` into components: `PlayerMovement`, `PlayerCamera`, `PlayerCombat`, `PlayerInteraction`, `PlayerInventoryBridge`, each a child node with its own script (≤600 lines).
  2. Convert generated rigs/HUD panels into saved `.tscn` scenes (`PackedScene` + `instantiate()`), so designers can tweak in the editor.
  3. Replace duck typing with typed references or signals; add an `EventBus` autoload for cross-system events.
  4. Add `gdlint`/`gdformat` (gdtoolkit) to CI with a max-file-length rule.

### 4. Code Style — 6.0
- Typed vars and `class_name` are used widely. Heavy use of `Dictionary` for structured data (items, quests, specs) loses type safety.
- **Improve:** move catalog data to `Resource` subclasses (`ItemData.tres`, `QuestData.tres`) — editor-editable and type-checked.

### 5. Gameplay Loop — 5.0
- In the first minutes the player sees menus, a tutorial checklist and a lot of HUD, but no "moment" (big hit, transformation, discovery).
- **Improve:** design a 5-minute golden path: spawn → first fight with juicy feedback → first pathway power → small boss → reward screen. Cut or hide everything not on that path for the demo build.

### 6. Controls & Feel — 4.5
- **Good:** Arrow keys and Minecraft-preset bindings exist (`SettingsSystem`), mouse-look step was restored in `v1.7.3`, and `player_controller.gd:1923–1926` already mounts `camera` on a `SpringArm3D` (`spring_arm.margin = 0.25`).
- **Weak:** Three control regressions reached the user (limbo pose, lost mouse-look, missing arrow keys). In my run the camera clipped into geometry because `spring_arm` leaves `collision_mask` at default `1`, leaves `shape = null` (zero-thickness raycast), never calls `add_excluded_object(get_rid())`, and shifts its origin laterally (`Vector3(camera_shoulder_offset, 0.2, 0.0)`), letting the ray origin start inside right-hand walls.
- **How to improve:**
  1. Attach a `SphereShape3D` (`radius = 0.25`) to `spring_arm.shape`, explicitly assign `spring_arm.collision_mask` to the world geometry layer(s), call `spring_arm.add_excluded_object(get_rid())`, and do a secondary raycast from `cam_pivot` to the shoulder offset before positioning `spring_arm`.
  2. Add coyote time (~0.12 s) and jump/attack input buffering (~0.15 s).
  3. Add automated input-simulation scene tests (see §5.1 Fix **F4**) covering WASD, arrows, relative mouse motion, jump, attack, and 300-frame pose-drift bounds.

### 7. Visual Art — 5.5
- **Good:** Main menu composition (`s_75.jpg`) has strong brass/navy hierarchy and good framing.
- **Weak:** In-world mixes mismatched fidelity (blocky walls vs photoreal cobbles), the tutorial barrier gate fills the screen with repeating yellow rectangles, and flat ground planes look saturated and untextured.
- **How to improve:**
  1. Commit to **one** cohesive style — stylised toon matches the existing `toon_material_library.gd` best.
  2. Standardise texel density across buildings, terrain, and props; break up repeating cobbles with world-space triplanar detail or macro noise.
  3. Replace the tiled yellow rectangles on `tutorial_proving_grounds.gd:323` barrier gates with a subtle Fresnel + soft scrolling-noise shader so players can read the arena beyond.
  4. Add atmospheric depth fog, ACES/filmic tonemapping, subtle colour grading (`Environment` adjustments), and `LightmapGI` (supported in GL Compatibility) for the hub plaza.

### 8. Animation — 4.0
- **Good:** Full procedural rig with 22 `SkeletonProfileHumanoid`-aligned bones (`humanoid_rig.gd:8–15`) and runtime snapshots to prevent bone accumulation.
- **Weak:** Purely procedural motion yields robotic fists-clenched idles (`g_1.jpg`) and lacks anticipation, arcs, and follow-through.
- **How to improve:**
  1. Import a CC0 base clip set (Quaternius Universal Animation Library or Mixamo) retargeted via `BoneMap` + `SkeletonProfileHumanoid`.
  2. Drive locomotion/combat states with an `AnimationTree` (`StateMachine` + `BlendSpace1D`/`2D`).
  3. Keep procedural code purely as **additive overlays** (head/torso look-at, foot IK, hit flinch, breathing, VR hand tracking).

### 9. UI / HUD — 6.0
- **Good:** Cohesive brass/navy theme, crisp hotbar icons, and accessibility-aware palette helper in `minimap_widget.gd`.
- **Weak:** Seen directly in `p_1.jpg` and `p_6.jpg`:
  - `hud_gameplay_builder.gd:676–682` mounts `hud.perf_stats_panel` directly inside `hud._tl_cluster`, so F3 stretches across and overlaps the player card.
  - `compass_bar_widget.gd:175–201` draws every marker's `"%dm"` distance label unconditionally with no horizontal collision avoidance, stacking text on top of text.
  - The minimap displays solid blue in the Proving Grounds (`Chunk 66,66 · Azure Coast & Sea` sits over water with no terrain baked into `_terrain_tex`).
  - The tutorial objective card occupies top-center right above the crosshair, and ~14 widgets stay visible simultaneously.
- **How to improve:**
  1. Reparent `hud.perf_stats_panel` onto its own dedicated `CanvasLayer` anchored top-right (or stacked multi-line top-left/top-right with a translucent backdrop, Minecraft-style).
  2. Sort compass markers by priority/distance in `compass_bar_widget.gd` and suppress or stagger distance labels within `56 px` of an already-placed label.
  3. Render a local geometry overlay (platforms, rings, gates, dummy) on the minimap inside Proving Grounds, or fall back to a clean stylized arena schematic when `_terrain_tex` is uniform water.
  4. Compact the tutorial panel to a narrow top-right or left-side checklist card during active play, and auto-fade non-combat HUD strips when idle.

### 10. Onboarding — 6.5
- **Good:** Proving Grounds gives clear step-by-step checklists and key hints (`[WASD / Arrows]`).
- **Weak:** `hud_starter_menu.gd:392–394` unconditionally calls `open_worlds_view(hud, "select")` even with zero saved worlds, dropping new players onto an empty dead-end screen (`g_1.jpg`). Also, the "Look around (0/25)" check didn't advance with synthetic cursor motion in Xvfb (needs verification with relative mouse deltas).
- **How to improve:**
  1. In `hud_starter_menu.gd`, check `SaveManager` world count on Singleplayer click; if `0`, route straight to `open_worlds_view(hud, "create")` (or offer a 1-click "Quick Start").
  2. Verify the "Look around" objective reads `InputEventMouseMotion.relative` (not global cursor position) and works cleanly with right-drag look as well as captured mouse.
  3. Add a brief visual pulse/arrow pointing to the first ring and a skip confirmation modal only once.

### 11. Audio — 6.0
- **Good:** 313 OGG files across `ambient/`, `music/`, `sfx/`, and `voice/`; pooled 2D/3D players with anti-repeat jitter and music ducking for dialogue (`audio_manager.gd:6–9`).
- **Weak:** Couldn't audition sound in the sandbox. `audio_manager.gd:319–320` defines `is_headless_audio()` using only `DisplayServer.get_name() == "headless" or OS.has_feature("headless")`, missing `AudioServer.get_driver_name() == "Dummy"` (which triggers on real displays without an audio device and accompanies `Parameter "synth" is null`).
- **How to improve:**
  1. Expand `is_headless_audio()` to include `AudioServer.get_driver_name() == "Dummy"` and null-check any generator/synth playback object before invoking it.
  2. Smoke-test audio bus levels and voice-over ducking on a real machine; add a master mute hotkey and ambient cross-fade check to QA.

### 12. World Design — 5.5
- **Good:** Multiple biomes, Academy plaza, and chunk store (`chunk_region_store.gd`) are wired up.
- **Weak:** Code-generated geometry reads boxy and uniform; weak silhouettes make orientation hard without the compass.
- **How to improve:**
  1. Hand-author the hub plaza and tutorial arena as `.tscn` scenes in the Godot editor for deliberate lighting, sightlines, and prop storytelling.
  2. Adopt **Terrain3D** for sculpted macro terrain with hardware LODs instead of flat generated slabs.
  3. Place one tall, unmistakable silhouette landmark per biome ("weenie" principle) visible from spawn.

### 13. Narrative & Quests — 7.0
- **Good:** Deep saga bible (27 volumes planned), 100 quests (80 main + 20 side), dialogue/voice hooks.
- **Weak:** Breadth invites fetch-quest padding; quality and pacing are unproven in real play.
- **How to improve:**
  1. Curate a flagship 5-quest vertical-slice arc for demos/judges where every quest introduces a distinct mechanic, landmark, or boss beat.
  2. Trim dialogue to punchy 1–2 line cards with optional codex expansion so players stay in motion.

### 14. Progression — 7.0
- **Good:** 45-node constellation skill tree, 31 pathways, 140 achievements, crafting, smeltery/forging, taming.
- **Weak:** Dumping 10 stat points on a level-1 player immediately overwhelms newcomers before they know what stats do.
- **How to improve:**
  1. Use progressive disclosure: unlock stat allocation after the first level-up, skill tree after the first pathway choice, and crafting stations via quest breadcrumbs.
  2. Add plain-language tooltip previews ("+10 HP, +2% stagger resist") next to each stat button.

### 15. Testing & QA — 6.0
- **Good:** 47 suites / 269 tests / 7,324 assertions in headless CI is far stronger than typical hackathon repos.
- **Weak:** Zero scene/input/export tests — so **654 engine ERROR lines** and three player-facing control bugs shipped cleanly past CI.
- **How to improve:**
  1. Add the exported-binary Xvfb smoke test (**F3**) to `.github/workflows/release.yml` and gate releases on `ERROR` count.
  2. Add GdUnit4 `SceneRunner` input/feel regression tests (**F4**) and an automated `res://` export-filter coverage check (**F1**).
  3. Add a lightweight screenshot diff check on main menu, tutorial start, and F3 HUD after UI changes.

### 16. CI/CD — 8.5
- **Good:** Parallel 8m10s releases, race-safe staging, SHA-256 manifests, version parity, originality scan, macOS signing/notarization hooks already wired into `.github/workflows/release.yml:329–355`.
- **Weak:** No exported-build smoke test on Linux, no Windows code-signing step, no public distribution target beyond the private GitHub Release.
- **How to improve:**
  1. Add a `smoke-linux` job after Linux export running the packaged binary for 90 s under `xvfb-run` + `LIBGL_ALWAYS_SOFTWARE=1`.
  2. Add Windows Authenticode signing (Azure Artifact Signing) mirroring the existing macOS secret pattern.
  3. Add an `itch.io` deploy job via `butler push` for delta-patched public updates.

### 17. Documentation — 7.0
- **Good:** Thorough coverage (`HOW_TO_PLAY.md`, `HOW_TO_INSTALL.md`, `WIKI_COMMANDS.md`, `CHANGELOG.md`, `VERIFICATION-LOG.md`, legal register).
- **Weak:** Drifting versions (`README.md` still shows `v1.7.1` on `v1.7.3`) because `scripts/sync-site-release.mjs` only updates `site/index.html`, `site/install.html`, and `site/scripts/release-meta.js`. Root also mixes unrelated AI-skill docs (`ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, `skills/`).
- **How to improve:**
  1. Extend `scripts/sync-site-release.mjs` to update the version badge and verification block in root `README.md` from `release-manifest.json`.
  2. Put a 10-second GIF + 3-bullet pitch + single download button above the fold in `README.md`.
  3. Move `ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, and `skills/` into a dedicated branch/repo or `docs/internal/`.

### 18. Website — 7.5
- **Good:** Fast static HTML/CSS/JS, strict CSP + HSTS + `X-Frame-Options: DENY`, WCAG AA verification script (`npm run verify:site`).
- **Weak:** Every download button on `taro-model.vercel.app/install` returns 404 for unauthenticated visitors because it links to the private GitHub repo; no in-game screenshots/video on the landing page.
- **How to improve:**
  1. Repoint `site/scripts/release-meta.js` and `site/install.html` to a public release endpoint (see **F0**).
  2. Embed curated screenshots (`docs/critique/` style, after polish!) and a 60-second trailer preview.
  3. Add an "Unsigned build? Here's why & SHA-256 verification" callout until **F11** signing is live.

### 19. Distribution / Access — 2.5
- **Good:** Versioned filenames (`LegendsOfTheTaros-v1.7.3-*`), SHA-256 manifest, cross-platform archives (Windows `.exe`/`.zip`, macOS Universal `.dmg`/`.zip`, Linux `.tar.gz`).
- **Weak:** `arthuronwubiko-cloud/taro-model` is **PRIVATE**, so `https://github.com/arthuronwubiko-cloud/taro-model/releases/latest` and every download button on the live website return **404** to anyone without repo credentials.
- **How to improve:**
  1. **Fastest (5 min):** publish binaries to a **public** companion repo (`taro-model-releases`) from `.github/workflows/release.yml`, keeping source private — or make this repo public.
  2. **Best player UX:** push builds to **itch.io** via `butler` (supports delta patches + public page + optional browser embed).
  3. **CI guardrail:** add a `curl -sfIL` check on every published download URL inside `release.yml` (unauthenticated) so a 404 can never pass silently again.

### 20. Accessibility — 6.0
- **Good:** Dedicated accessibility button on the title screen, WCAG AA site checks, full key remapping, arrow-key movement, colour-blind helper referenced in `minimap_widget.gd`.
- **Weak:** Missing systematic audit against Game Accessibility Guidelines "Basic" tier (subtitle sizing/background opacity, camera shake toggle, hold-vs-toggle sprint/aim, UI scale slider, FOV slider, VR comfort vignette/snap-turn).
- **How to improve:**
  1. Create an `ACCESSIBILITY_CHECKLIST.md` mapped directly to the Game Accessibility Guidelines "Basic" items and wire each missing toggle into `SettingsSystem`.
  2. Add a global UI scale factor (`ProjectSettings` / `get_tree().root.content_scale_factor`) and a camera-shake multiplier (`0.0–1.0`).
  3. Ensure every spoken/dialogue cue displays high-contrast, resizable subtitles with speaker labels.

### 21. Performance & Footprint — 5.0
- **Good:** Uses GL Compatibility renderer (widest hardware reach) and includes `hardware_scaler.gd` + `low_spec_optimizer.gd` + chunk ring caps.
- **Weak:** Single Linux binary is **655 MB** (~597 MB compressed download), with no published GPU profiling baseline, no verified LOD/occlusion setup, and uncompressed/large assets inflating load times. (Software OpenGL ran at ~4 FPS, so real GPU FPS wasn't measured.)
- **How to improve:**
  1. Audit the `.pck` contents by byte size (`--export-pack` + script listing top 30 files) to see what drives the 655 MB footprint (likely 96 PBR PNGs, 313 OGGs, and 185 GLBs).
  2. Switch textures to VRAM-compressed formats (S3TC/BPTC desktop, ETC2/ASTC mobile), cap non-hero textures at 512–1024px, re-encode oversized music OGGs at 96–128 kbps VBR. Target **≤ 250 MB** download.
  3. Profile a 5-minute run in Godot's Profiler/Monitors on real hardware; record draw calls, VRAM, and frame-time p95 in `VERIFICATION-LOG.md`.
  4. Apply `visibility_range_end` + fade margins on props and `MultiMeshInstance3D` for repeated foliage/rocks.

### 22. VR (OpenXR) — 4.5
- **Good:** `openxr_action_map.tres`, `vr_xr_manager.gd`, and procedural VR IK plumbing are already in place.
- **Weak:** Zero hardware-verified recordings or playtest notes; no documented comfort suite (snap-turn, teleport/vignette, seated-height calibration).
- **How to improve:**
  1. Integrate **Godot XR Tools** for tested locomotion, snap/smooth turn, comfort vignette, and trigger/grip-responsive rigged hands.
  2. Run a real headset smoke pass (Quest Link or SteamVR) verifying scale, IPD comfort, UI legibility, and frame pacing (≥ 72 Hz).
  3. Capture a 30-second headset clip; if untested before a hackathon deadline, label VR as **Experimental** so judges don't dock completeness for it.

### 23. Multiplayer / Co-op — 3.5
- **Good:** `online_crossplay.gd` (453 lines) already models room codes, join policies, mute/block/report moderation, cooldowns, and nonces.
- **Weak:** Hand-rolled state sync instead of Godot 4's `MultiplayerSpawner` / `MultiplayerSynchronizer`; no automated 2-peer integration test; unverified across real networks/NAT.
- **How to improve:**
  1. Migrate entity/player replication to `MultiplayerSpawner` + `MultiplayerSynchronizer` (authority-validated actions, interpolation buffer).
  2. Add a CI job that launches 1 headless server + 2 headless clients, joins a room code, moves/attacks, and asserts synced state.
  3. Add relay/UPnP or clear LAN/port-forward instructions, or temporarily hide Co-op behind an "Alpha" flag for judging.

### 24. Security, Legal & Licensing — 7.5
- **Good:** 177 third-party assets tracked and SHA-256 verified by `verify_third_party_licenses.py`; originality word-boundary grep in CI; strict web CSP/HSTS; release manifest checksums.
- **Weak:** Unsigned Windows `.exe` (SmartScreen warning) and ad-hoc signed macOS `.dmg` (Gatekeeper block) unless secrets are configured (`release.yml:329–355`).
- **How to improve:**
  1. Configure **Azure Artifact Signing** (Windows) via OIDC in GitHub Actions so players don't hit SmartScreen blocks.
  2. Provision Apple Developer ID certificate + `notarytool` secrets so the existing macOS signing/notarization path runs on every release.
  3. Publish a machine-readable SBOM/attribution JSON alongside each release.

### 25. Repo Hygiene — 5.0
- **Good:** Clean git history, `.github/workflows` well-separated, consistent folder hierarchy under `lotm_vertical_slice/`.
- **Weak:** **450.52 MiB** packfile with no Git LFS (slow clones, bloated diffs), plus unrelated AI-agent skill inventories sitting at the repo root (`ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, `skills/`).
- **How to improve:**
  1. Adopt **Git LFS** for `*.glb`, `*.png`, `*.jpg`, `*.ogg`, `*.wav` (coordinate a one-time `git lfs migrate` or track going forward via `.gitattributes` to avoid rewriting shared history).
  2. Move agent-workflow docs (`ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, `skills/`) out of the repo root into `.github/` or a separate tooling repo.
  3. Add a lightweight `.editorconfig` and `gdformat`/`gdlint` config (`gdtoolkit`) to enforce file-length limits and formatting.

### 26. Pitch / Demo-ability — 5.0
- **Good:** Website portal exists, strong title screen visual, deep feature inventory.
- **Weak:** README opens with text metrics (`45/45 suites`, `177 assets`) instead of showing the game in motion; no 60-second trailer, no GIFs, no single-sentence hook, no browser-playable demo.
- **How to improve:**
  1. Write a sharp 1-sentence hook (who you are, the core verb, the twist).
  2. Record a tight **60-second trailer** (10s hook → 20s movement/combat → 15s pathway transformation → 10s boss/world → 5s download CTA) and put 3 short GIFs at the top of `README.md`.
  3. Test exporting a trimmed **Web (HTML5/WASM)** vertical slice (GL Compatibility supports Web!) so hackathon judges can click "Play" in-browser with zero download friction.

---

## 5. Changes That Need To Be **Fixed** (prioritised)

| ID | Priority | Effort | Problem | Summary Fix |
| :-: | :-: | :-: | :--- | :--- |
| **F0** | P0 | 15–30 min | Public downloads 404 (private repo). | Publish release binaries to a public repo/itch.io/Vercel Blob and add an unauthenticated `curl -sfIL` gate. |
| **F1** | P0 | 15 min | `res://tools/asset_3d_manifest.json` excluded from export (`export_presets.cfg:9,32,68,91`) → 96 errors + empty item cards. | Move manifest to `res://data/asset_3d_manifest.json` and update `asset_3d_spec_registry.gd:4`; add export-filter test. |
| **F2** | P0 | 1–2 hr | ~546 `skeleton_updated` connect/disconnect errors in `humanoid_rig.gd:804–815,875–881`. | Recreate or safely unbind `BoneAttachment3D` without double-assigning `bone_name` + `bone_idx` after re-parenting. |
| **F3** | P0 | 1 hr | CI ERROR gate doesn't cover the exported game binary. | Add a `smoke-linux` job running the packaged binary 90 s under Xvfb and gating on `ERROR:` count. |
| **F4** | P1 | 1–2 days | Feel regressions (mouse-look, arrows, limbo) not caught. | Add GdUnit4 `SceneRunner` tests for WASD, arrows, relative mouse motion, and 300-frame pose-drift bounds. |
| **F5** | P1 | 1 hr | Camera clips into walls despite `SpringArm3D` (`player_controller.gd:1923–1926`). | Set `spring_arm.shape` (`SphereShape3D`), explicit `collision_mask`, `add_excluded_object(get_rid())`, and guard shoulder offset. |
| **F6** | P1 | 30 min | `Dictionary is in read-only state` (2 runtime errors). | Locate the mutated `const` Dictionary at runtime with stack traces / `var` or `.duplicate(true)`. |
| **F7** | P1 | 15 min | `Parameter "synth" is null` on Dummy audio driver. | Check `AudioServer.get_driver_name() == "Dummy"` in `audio_manager.gd:319–320` and null-guard synth playback. |
| **F8** | P1 | 2–3 hr | HUD overlaps: F3 over player card (`hud_gameplay_builder.gd:676–682`), stacked compass labels (`compass_bar_widget.gd:175–201`), blank water minimap. | Move F3 to its own top-right `CanvasLayer`, de-overlap compass distance labels, draw Proving Grounds arena schematic on minimap. |
| **F9** | P1 | 15 min | Singleplayer with zero saves dead-ends (`hud_starter_menu.gd:392–394`). | Route to `open_worlds_view(hud, "create")` when no saved worlds exist. |
| **F10** | P2 | 30 min | `README.md` drifted to `v1.7.1`. | Extend `scripts/sync-site-release.mjs` to update `README.md` version and verification snapshot from `release-manifest.json`. |
| **F11** | P2 | 0.5–1 day | Unsigned Windows `.exe`; ad-hoc macOS `.dmg` without secrets. | Add Azure Artifact Signing (Windows) and populate Apple Developer ID + `notarytool` secrets for `release.yml:329–355`. |
| **F12** | P2 | 3–5 days | God-object scripts (`player_controller.gd` 5,787 lines, `world_manager.gd` 4,282). | Split into focused child-node components (≤ 600 lines each) and enforce via `gdlint` in CI. |
| **F13** | P2 | 2 hr | 450.52 MiB git pack with no Git LFS. | Track `*.glb, *.png, *.jpg, *.ogg, *.wav` in Git LFS (coordinate before rewriting history). |

### 5.1 Step-by-Step Fix Implementation Guides

- **F0 — Fix 404 Public Downloads (P0 · Score impact: Distribution 2.5 → 8.5)**
  1. Choose one hosting path:
     - **Option A (fastest, keeps code private):** create a public repo `arthuronwubiko-cloud/taro-model-releases` and change `release.yml` publish job to upload binaries + `release-manifest.json` there via a fine-grained PAT (`RELEASES_REPO_TOKEN`).
     - **Option B (simplest):** make `taro-model` public (note: audit history for secrets first).
     - **Option C (best player experience):** push binaries via `itch.io butler` (`butler push ...`) and update `site/scripts/release-meta.js` + `site/install.html`.
  2. Add an unauthenticated URL smoke check at the end of `release.yml`:
     ```bash
     for url in $(jq -r '.assets[].url' dist/release-manifest.json); do
       curl -sfIL "$url" >/dev/null || { echo "::error::Download 404/unreachable: $url"; exit 1; }
     done
     ```
  3. **Verify:** open `https://taro-model.vercel.app/install` in an incognito browser and confirm every button starts downloading without login.

- **F1 — Include `asset_3d_manifest.json` in Exported Builds (P0 · Fixes 96 errors + empty item cards)**
  1. Move `lotm_vertical_slice/tools/asset_3d_manifest.json` → `lotm_vertical_slice/data/asset_3d_manifest.json` (and update any Python/Node tools that generate or verify it).
  2. Update `lotm_vertical_slice/scripts/data/asset_3d_spec_registry.gd:4`:
     ```gdscript
     const MANIFEST_PATH := "res://data/asset_3d_manifest.json"
     ```
  3. Add a unit test in `lotm_vertical_slice/tests/` (and check in `verify_overhaul_assets_and_gdscript.py`) that parses `export_presets.cfg` `exclude_filter` and fails if any `res://` literal in runtime `scripts/` matches an excluded folder.
  4. **Verify:** run the exported binary and confirm `grep -c "Asset3DSpecRegistry\|unknown asset" /tmp/game.log` returns `0` and hotbar cards render 3D meshes (`wpn_01`, `itm_11`, `hook_01`).

- **F2 — Eliminate `skeleton_updated` Signal Errors (P0 · Fixes ~546 errors)**
  1. Look at `lotm_vertical_slice/scripts/entities/humanoid_rig.gd:804–815` and `875–881`:
     - `_make_attachment()` assigns `att.bone_name` and `att.bone_idx` *before* `skeleton.add_child(att)`.
     - `_rebind_attachments_to_skeleton()` removes and re-adds each `BoneAttachment3D` while it is already bound, toggles `att.use_external_skeleton = false`, and writes **both** `att.bone_name` and `att.bone_idx`.
  2. Fix both sites:
     - In `_make_attachment()`: call `skeleton.add_child(att)` first, then assign **only** `att.bone_name = bone_name` (Godot resolves `bone_idx` internally).
     - In `_rebind_attachments_to_skeleton()`: if `att.get_parent() != target_skel`, clear `att.bone_name = ""` before `remove_child(att)`, reparent to `target_skel`, ensure `use_external_skeleton = false`, then set `att.bone_name = resolved_name` once — **or** `queue_free()` and instantiate a fresh `BoneAttachment3D` on `target_skel` moving only its child nodes across.
  3. **Verify:** run the exported build for 60 s and switch races/models; confirm `skeleton_updated` errors drop from `546` to `0`.

- **F3 — Exported-Build Smoke Test in CI (P0 · Prevents future silent regressions)**
  1. Add a `smoke-linux` job to `.github/workflows/release.yml` depending on `export-windows-linux`:
     - Install `xvfb`, `libgl1-mesa-dri`, `mesa-utils`.
     - Extract `LegendsOfTheTaros-*-Linux-x86_64.tar.gz`.
     - Run `xvfb-run -a -s "-screen 0 1280x720x24" env LIBGL_ALWAYS_SOFTWARE=1 timeout 90 ./LegendsOfTheTaros.x86_64 --rendering-driver opengl3 > game.log 2>&1 || true`.
     - Feed `game.log` into `lotm_vertical_slice/tools/check_godot_errors.py` with a dedicated `runtime_error_baseline.json` (start at `0` once F1/F2/F6/F7 are fixed).
  2. Optionally capture a screenshot with `import -window root` and upload it as a workflow artifact for fast visual PR checks.

- **F4 — Automated Input & Feel Regression Tests (P1)**
  1. Install **GdUnit4** under `addons/gdUnit4/` (excluded from release exports via `export_presets.cfg`).
  2. Write scene tests using `scene_runner("res://scenes/main.tscn")`:
     - **Movement:** hold `move_forward`, `ui_up`, `ui_left`, `ui_right`; assert horizontal displacement > threshold.
     - **Camera look:** inject `InputEventMouseMotion` with `relative = Vector2(120, -40)`; assert camera yaw/pitch changed in the expected direction and the tutorial "Look around" counter increments.
     - **Anti-limbo pose:** run 300 physics frames with alternating movement/idle/jump; assert spine/hips/limb rotations stay within documented rest-pose clamps (no unbounded accumulation).
  3. Run GdUnit4 in `godot-check.yml` and publish its JUnit XML report.

- **F5 — Fix `SpringArm3D` Camera Clipping (P1)**
  1. In `lotm_vertical_slice/scripts/entities/player_controller.gd:1923–1926`, configure collision properly:
     ```gdscript
     var cam_shape := SphereShape3D.new()
     cam_shape.radius = 0.25
     spring_arm.shape = cam_shape
     spring_arm.collision_mask = 1 # verify all walls/gates share layer 1
     spring_arm.add_excluded_object(get_rid())
     ```
  2. Before shifting `spring_arm.position.x = camera_shoulder_offset`, sweep/raycast from `cam_pivot.global_position` toward the shoulder offset and clamp `x` when a wall sits beside the player's right shoulder.
  3. Verify `tutorial_proving_grounds.gd` walls and barrier gate pillars have `StaticBody3D` shapes on layer `1` matching their visible meshes.

- **F6 — Fix Read-Only Dictionary Mutation (P1)**
  1. Run with `--debug` / verbose stack traces in the exported/editor run to capture the exact script & line throwing `Dictionary is in read-only state` (two occurrences in `game3.log`).
  2. Replace in-place mutation of any `const` Dictionary (or frozen resource dict) with `.duplicate(true)` prior to editing, or convert to `var` if intentionally mutable.
  3. **Verify:** `grep -c "read-only state" game.log` equals `0`.

- **F7 — Guard Dummy Audio Driver / Null Synth (P1)**
  1. In `lotm_vertical_slice/scripts/systems/audio_manager.gd:319–320`:
     ```gdscript
     static func is_headless_audio() -> bool:
     	return DisplayServer.get_name() == "headless" or OS.has_feature("headless") or AudioServer.get_driver_name() == "Dummy"
     ```
  2. Guard any procedural stream/synth playback setup when `is_headless_audio()` is true or the playback object is `null`.
  3. **Verify:** `grep -c 'Parameter "synth" is null' game.log` equals `0` under Xvfb without ALSA.

- **F8 — Fix HUD Overlaps & Blank Minimap (P1)**
  1. **F3 panel (`hud_gameplay_builder.gd:676–682`):** remove `hud.perf_stats_panel` from `hud._tl_cluster`, mount it on a dedicated `CanvasLayer` (`layer = 20`) anchored `PRESET_TOP_RIGHT` (or `PRESET_TOP_LEFT` below the player card with line breaks, max width `420 px`).
  2. **Compass bar (`compass_bar_widget.gd:175–201`):** track occupied horizontal label ranges (`Array[Vector2]`) sorted by priority (`death` → `quest` → nearest POI) and skip or vertically stagger `"%dm"` labels that collide within `56 px`.
  3. **Minimap:** when in Proving Grounds (or when `_terrain_tex` samples uniform water), draw the arena footprint, active waypoint rings, barrier gates, and dummy marker directly on the minimap canvas.
  4. **Verify:** inspect fresh screenshots of `p_1` and `p_6` — zero overlapping text.

- **F9 — Fix First-Time Singleplayer Dead End (P1)**
  1. In `lotm_vertical_slice/scripts/ui/hud_starter_menu.gd:392–394`, change the `Singleplayer / Play World` handler to inspect saved worlds first:
     ```gdscript
     var has_saves: bool = hud.save_manager != null and not hud.save_manager.list_world_slots().is_empty()
     open_worlds_view(hud, "select" if has_saves else "create")
     ```
  2. **Verify:** on a clean user data directory, clicking Singleplayer opens Create World directly.

- **F10 — Automate README Version Sync (P2)**
  1. Extend `scripts/sync-site-release.mjs` (133 lines) to replace the version badge and verification snapshot block in `README.md` using the same release metadata JSON it already writes to `site/scripts/release-meta.js`.
  2. Add a check in `scripts/verify-site.mjs` asserting `README.md`'s displayed version matches `lotm_vertical_slice/project.godot`.

- **F11 — Code Signing & Notarization (P2)**
  1. **Windows:** add `Azure/artifact-signing-action` to the `export-windows-linux` job in `release.yml`, authenticating via GitHub OIDC (`id-token: write`) to sign both `.exe` files before zipping/manifesting.
  2. **macOS:** provision `MACOS_SIGNING_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, and `APPLE_APP_SPECIFIC_PASSWORD` repo secrets — the signing/notarization logic in `release.yml:329–355` is already implemented!

- **F12 — Incremental God-Object Split (P2)**
  1. Extract without rewriting everything at once (strangler pattern):
     - `player_controller.gd` (5,787 lines) → `PlayerMovement`, `PlayerCamera`, `PlayerCombat`, `PlayerInput`, `PlayerInteraction` child nodes (each ≤ 600 lines).
     - `humanoid_rig.gd` (3,152 lines) → `RigSkeletonBuilder`, `RigAttachments`, `RigExternalLoader`, `RigRaceTraits`.
     - `world_manager.gd` (4,282 lines) → `BiomeDirector`, `ChunkStreamer`, `SpawnCoordinator`.
  2. Convert the title screen, HUD clusters, and player rig into `.tscn` scenes so layouts are tweakable in the editor.
  3. Add `gdtoolkit` (`gdlint`) in CI with a ratchet rule preventing any file from growing past its current line count.

- **F13 — Git LFS & Repo Hygiene (P2)**
  1. Enable Git LFS for binary assets (`git lfs track "*.glb" "*.png" "*.jpg" "*.ogg" "*.wav"`), stopping future repo bloat immediately; schedule a one-time `git lfs migrate` only when collaborators can re-clone cleanly.
  2. Move `ALL-SKILLS.md`, `SKILLS-INVENTORY.md`, and `skills/` out of the game repo root (into `.github/internal/` or a separate tooling repo).

---

## 6. Changes That Can Be **Upgraded**

| ID | Area | Impact | Effort | Upgrade | Why |
| :-: | :--- | :---: | :---: | :--- | :--- |
| **U1** | Animation | High | 2–3 days | Retargeted mocap base layer (Mixamo / Quaternius UAL) in `AnimationTree` + procedural overlays. | Biggest single visual-quality jump; fixes "stiff" complaint permanently. |
| **U2** | Engine | Med-High | 1–2 days | Upgrade to Godot 4.4/4.5+ for `LookAtModifier3D`, `SpringBoneSimulator3D`, and (4.6) the new IK modifier stack. | Replaces hand-rolled IK with engine-native, faster solvers. |
| **U3** | VR | Medium | 2–3 days | Godot XR Tools (comfort vignette, snap turn, hands) + full-body IK template. | Industry-standard comfort and hand presence. |
| **U4** | Game feel | High | 1–2 days | Hit-stop, screen shake (toggleable), particles on hit, damage numbers easing, sound layering. | "Juice it or lose it" — cheapest way to make combat feel great. |
| **U5** | Terrain | Med-High | 3–5 days | Terrain3D GDExtension for sculpted terrain with LOD. | Replaces boxy code-built ground; better open-world performance. |
| **U6** | Data | Medium | 2–4 days | Move catalogs from `const` Dictionaries to typed `Resource`s (`.tres`) editable in the inspector. | Type safety, designer workflow, smaller scripts. |
| **U7** | Testing | High | 2–3 days | GdUnit4 with JUnit XML output in CI + input/scene flows + screenshot golden tests. | Catches feel/UI regressions automatically. |
| **U8** | Distribution | High | 0.5 day | itch.io via `butler` (`setup-butler` action) + trimmed Web (WASM) demo export. | One-click play for judges; delta patching. |
| **U9** | Multiplayer | Medium | 1 week | `MultiplayerSpawner` / `MultiplayerSynchronizer`, dedicated headless server build + 2-client CI test. | Robust replication instead of custom sync. |
| **U10** | Pitch | High | 0.5–1 day | 60-second trailer + 3 GIFs at README top; press-kit page on the site. | Judges decide in seconds. |
| **U11** | Accessibility | Medium | 1 day | GAG Basic checklist + Xbox Accessibility Guidelines review. | Low effort, high judging goodwill. |
| **U12** | Performance | Med-High | 2–3 days | Visibility ranges, MultiMesh for props, VRAM-compressed textures, OGG re-encoding, occlusion culling. | Shrinks 655 MB binary and raises FPS on low-spec. |
| **U13** | Art | High | 2–4 days | Unify to the existing toon pipeline; colour grading LUT; fog; `LightmapGI`. | Cohesion beats asset count. |

### 6.1 Concrete Upgrade Playbooks

- **U1 — Hybrid Animation (`4.0 → ~7.5`)**
  1. Start with just **6 clips** from Quaternius Universal Animation Library (CC0) or Mixamo: `Idle`, `Walk`, `Run`, `Jump`, `Attack_Light`, `Hit_React`.
  2. Import with `BoneMap` mapped to `SkeletonProfileHumanoid` as an `AnimationLibrary`.
  3. Wire a `StateMachine` inside `AnimationTree` (`Locomotion` `BlendSpace1D` fed by horizontal speed + one-shot attack/hit nodes).
  4. Keep `humanoid_animator.gd` strictly for additive layers (head look-at, torso twist, foot grounding, breathing, VR hand tracking).

- **U2 — Godot 4.4–4.6 Upgrade Path (`4.0/4.5 → ~7.0`)**
  1. Branch `chore/godot-upgrade`, bump `GODOT_VERSION` in `godot-check.yml` and `release.yml`, fix any deprecation warnings.
  2. Replace manual head-aim math with `LookAtModifier3D`, cloth/hair/tail bounce with `SpringBoneSimulator3D`, and (on 4.6) swap custom limb IK for native Two-Bone / FABRIK / CCD modifiers.

- **U3 — VR Comfort Upgrade (`4.5 → ~7.0`)**
  1. Add `godot-xr-tools` addon; adopt `MovementDirect` + `MovementTurn` (snap turn default, smooth optional) + `MovementVignette`.
  2. Replace unverified hand poses with XR Tools rigged hands driven by `openxr_action_map.tres` trigger/grip floats.

- **U4 — Combat "Juice" Sprint (`5.0 → ~7.5`)**
  1. Add a 40–60 ms hit-stop (`Engine.time_scale = 0.05` via real-time timer, never blocking UI) on heavy/crit hits.
  2. Add trauma-based decaying camera shake multiplied by a Settings accessibility slider (`0.0–1.0`).
  3. Spawn a pooled spark/slash decal + directional knockback + eased floating damage number + 2-layer pitch-varied impact SFX on every strike.

- **U5 — Terrain3D Migration (`5.5 → ~7.5`)**
  1. Prototype one biome (e.g. hub coast + forest edge) with `Terrain3D` GDExtension in GL Compatibility, keeping `chunk_region_store.gd` for dynamic props/structures.
  2. Verify Linux/Windows/macOS export templates bundle the GDExtension binaries cleanly.

- **U6 — Typed `Resource` Catalogs (`6.0 → ~8.0`)**
  1. Define `@export`-driven `ItemData`, `CreatureSpeciesData`, `QuestData`, and `PathwayData` subclasses of `Resource`.
  2. Write a one-off Python/GDScript converter to export existing `const` dictionary catalogs (`game_catalog.gd`, `enemy_ai.gd`) to `.tres` files, eliminating read-only dictionary bugs (**F6**) structurally.

- **U8 — Frictionless Judge Demo (`2.5 → ~9.0` combined with F0)**
  1. Create an `itch.io` project page with screenshots + trailer.
  2. Add `butler push` jobs to `release.yml` for `windows`, `macos`, `linux`, and (if size allows) a trimmed `html5` vertical-slice build (< 100 MB) containing only the Proving Grounds + 1 boss arena.

- **U10 — Pitch & Visual Proof (`5.0 → ~8.0`)**
  1. Record three 5-second MP4/GIF loops (combat combo, pathway transformation, hub vista) from a real GPU run.
  2. Rewrite the top 15 lines of `README.md`: Title → 1-sentence hook → Hero GIF → "Download / Play in Browser" buttons → 3 key pillars. Move test-count badges and verification tables below the fold.

- **U12 — Binary Size & FPS Budget (`5.0 → ~7.5`)**
  1. Run a `.pck` size breakdown script in CI printing the top 25 largest files and category totals (GLBs / PNGs / OGGs / scripts).
  2. Re-encode ambient/music OGGs to 96–128 kbps VBR, enable VRAM compression on textures, strip unused studio-only GLBs from exported builds via `export_presets.cfg`, and add `visibility_range_end` LOD fades on world props. Target **≤ 250 MB** compressed download.

- **U13 — Visual Cohesion Pass (`5.5 → ~7.5`)**
  1. Audit textures in the hub & Proving Grounds; tint/stylize photoreal cobbles toward the toon palette and replace the repeating yellow-square barrier texture (`tutorial_proving_grounds.gd:323`).
  2. Add a shared `Environment` resource with subtle height/depth fog, filmic tonemapping, and gentle warm/cool split-toning. Bake `LightmapGI` for the static plaza.

---

## 7. References for the **Fixes**

| Fix | Reference |
| :-: | :--- |
| F0 | GitHub — About releases: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases |
| F0/U8 | itch.io butler — pushing builds: https://itch.io/docs/butler/pushing.html · CI integrations: https://itch.io/docs/butler/integration.html |
| F1 | Godot — Exporting projects (resource filters / non-resource files): https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html |
| F2 | Godot — `BoneAttachment3D` class: https://docs.godotengine.org/en/stable/classes/class_boneattachment3d.html |
| F3 | abarichello/godot-ci (Docker export + CI templates): https://github.com/abarichello/godot-ci · GameCI FAQ: https://game.ci/docs/faq/ |
| F4/U7 | GdUnit4 (scene runner, input simulation, JUnit XML): https://github.com/godot-gdunit-labs/gdUnit4 · Scene runner docs: https://github.com/godot-gdunit-labs/gdunit4/blob/master/documentation/doc/_advanced_testing/sceneRunner.md · Simulating input in GUT/GdUnit4: https://ziva.sh/blogs/godot-gut-gdunit4-simulate-input · Automated playtesting bots: https://ziva.sh/blogs/godot-automated-playtesting |
| F5 | Godot — `SpringArm3D`: https://docs.godotengine.org/en/stable/classes/class_springarm3d.html |
| F11 | Azure Artifact Signing: https://azure.microsoft.com/en-us/products/artifact-signing · GitHub Action: https://github.com/Azure/artifact-signing-action · Hanselman walkthrough: https://www.hanselman.com/blog/automatically-signing-a-windows-exe-with-azure-trusted-signing-dotnet-sign-and-github-actions · Apple notarization: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution · Godot macOS signing in CI: https://github.com/appsinacup/action_export_godot_game |
| F12 | Godot — Scene organization: https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html · GDScript style guide: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html |
| F13 | Git LFS: https://git-lfs.com · Godot forum — LFS best practices: https://forum.godotengine.org/t/best-practices-for-setting-up-git-lfs/75357 |

## 8. References for the **Upgrades**

| Upgrade | Reference |
| :-: | :--- |
| U1 | Godot — Retargeting 3D skeletons: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html · AnimationTree: https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html · Mixamo: https://www.mixamo.com · Retarget walkthrough video: https://www.youtube.com/watch?v=zCvCHO6sk3Y |
| U2 | `SkeletonModifier3D`: https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html · Design of SkeletonModifier3D: https://godotengine.org/article/design-of-the-skeleton-modifier-3d/ · Godot 4.6 IK guide: https://www.strayspark.studio/blog/godot-46-inverse-kinematics-procedural-animation · Godot 4.6 IK video: https://www.youtube.com/watch?v=MbaPDWfbNLo |
| U3 | Godot XR docs: https://docs.godotengine.org/en/stable/tutorials/xr/index.html · Godot XR Tools: https://godotvr.github.io/godot-xr-tools/ · Full-body IK VR template (Wild Ox): https://www.youtube.com/watch?v=19ZRMwZQY5o · Avatar system discussion: https://github.com/GodotVR/godot-xr-development-kit/issues/66 |
| U4 | "Juice it or lose it" (Jonasson & Purho): https://www.youtube.com/watch?v=Fy0aCDmgnxg · "Secrets of Game Feel and Juice": https://www.youtube.com/watch?v=216_5nu4aVQ |
| U5 | Terrain3D: https://github.com/TokisanGames/Terrain3D |
| U9 | Godot high-level multiplayer: https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html · `MultiplayerSynchronizer`: https://docs.godotengine.org/en/stable/classes/class_multiplayersynchronizer.html |
| U11 | Game Accessibility Guidelines (full list): https://gameaccessibilityguidelines.com/full-list/ · Xbox Accessibility Guidelines: https://learn.microsoft.com/en-us/xbox/accessibility/guidelines |
| U12 | Godot performance docs: https://docs.godotengine.org/en/stable/tutorials/performance/index.html |
| Rubric | Game-jam weighted rubric: https://hackathonhost.com/articles/game-jam-judging-criteria · Hackathon criteria overview: https://scorejudge.com/judging-software-for-hackathons/ |

---

## 9. Competitors & Similar Projects That Do It Better

### 9.1 Veloren — open-source multiplayer voxel action RPG (Rust)
- **Links:** https://veloren.net · https://github.com/veloren/veloren
- **What it does better:** a *real* multiplayer open world with procedural erosion terrain, economy simulation, procedural towns/dungeons, and a large contributor base. Combat uses authored, readable animations with clear wind-ups.
- **Lesson for Taros:** Veloren proves you win players with **one coherent art style** (voxels) and **a working server** before adding systems. Its public weekly builds and devblog are the distribution/pitch model Taros lacks.

### 9.2 Luanti (formerly Minetest) — open-source voxel game platform
- **Links:** https://www.luanti.org/en/ · https://github.com/luanti-org/luanti
- **What it does better:** the Minecraft-style creative/building loop Taros imitates, but with a stable modding API and a content distribution platform.
- **Lesson:** if Creative mode and Minecraft keybinds matter, study Luanti's inventory UX, block placement feedback and mod/data separation (game logic vs content packs), which maps to Taros moving catalogs into Resources (U6).

### 9.3 Godot Third-Person Shooter Demo (official)
- **Link:** https://github.com/godotengine/tps-demo
- **What it does better:** a small scope with high-quality assets, lighting and an `AnimationTree`-driven character with authored blend spaces. Shows how good Godot can look with consistent art direction.
- **Lesson:** this is the bar for "character feel" in Godot — authored locomotion + aim blending, not purely procedural.

### 9.4 GDQuest "RoboBlast" 3D Third-Person Controller (Godot 4)
- **Links:** https://github.com/gdquest-demos/godot-4-3d-third-person-controller · https://gdquest-demos.github.io/godot-4-3d-third-person-controller/
- **What it does better:** clean, componentised controller with `SpringArm3D` camera, juicy feedback, and readable code — the opposite of a 5,787-line controller.
- **Lesson:** use it as a structural template for splitting `player_controller.gd` (F12) and fixing camera clipping (F5).

### 9.5 Road to Vostok — commercial 3D survival FPS in Godot
- **Link:** https://roadtovostok.com
- **What it does better:** proves Godot can ship AAA-adjacent 3D visuals by obsessing over lighting, audio and a narrow, polished loop; developer ported mid-project and still shipped public demos.
- **Lesson:** fewer systems, more polish; zone-based loading instead of a seamless world when scope demands.

### 9.6 Cassette Beasts — commercially successful open-world monster RPG in Godot
- **Link:** https://godotengine.org/article/godot-showcase-cassette-beasts/
- **What it does better:** creature collecting + open world + transformation (very close to Taros' creatures/pathway fantasy) with a **distinct, unified art style** (2D sprites in 3D) and tight onboarding.
- **Lesson:** a strong stylistic constraint makes a small team look big. Taros' 34 creatures would read better in one cohesive style.

### 9.7 GDQuest Open RPG (Godot 4)
- **Link:** https://github.com/gdquest-demos/godot-open-rpg
- **What it does better:** exemplary architecture for RPG systems (combat, dialogue, inventory) using scenes, Resources and signals; heavily documented for learning.
- **Lesson:** a reference for Resource-based data (U6) and decoupled systems.

### 9.8 Godot XR Tools & Wild Ox VR Template
- **Links:** https://godotvr.github.io/godot-xr-tools/ · https://www.youtube.com/watch?v=19ZRMwZQY5o
- **What they do better:** comfort-first locomotion, physics hands, and full-body IK avatars that have been tested on real headsets.
- **Lesson:** adopt rather than reinvent (U3); VR judges test comfort first.

### 9.9 Commercial design references the user named
- **Minecraft** — Creative inventory tabs, search, and instant hotbar assignment; F3 overlay that never overlaps other HUD.
- **Roblox** — camera Shift-Lock, collision-aware camera zoom (the fix for F5), arrow-key movement by default.
- **Genshin Impact** — hit-stop, elemental VFX and authored animation layered with procedural look-at; HUD that hides non-essential widgets out of combat.
- **ARK** — anatomy and creature taming systems Taros borrows; ARK also shows the cost of feature sprawl (performance and bugs), which Taros should avoid.

---

## 10. Phased Improvement Roadmap (5.8 → ~8.8)

### Phase 1 — 48-Hour Hackathon Rescue (5.8 → ~7.0)
Focus: unblock judges, ship a zero-error exported build, fix visible HUD/camera issues, and prove the pitch in 60 seconds.

| Step | Items | Est. Effort | Exit Criteria |
| :-: | :--- | :---: | :--- |
| 1 | **F0** (public download links) + URL check | 30 min | Incognito `curl -sfIL` returns `200` for every download link on `taro-model.vercel.app/install`. |
| 2 | **F1** (move manifest) + **F2** (`BoneAttachment3D`) + **F6** (read-only dict) + **F7** (Dummy audio guard) | 3 hr | Exported Linux binary runs 90 s with **0** `ERROR:` lines; hotbar 3D item cards render. |
| 3 | **F3** (`smoke-linux` CI job) | 1 hr | Release workflow blocks automatically if exported runtime logs any unallowlisted `ERROR:`. |
| 4 | **F5** (`SpringArm3D` shape/mask/exclusion) + **F8** (F3 layer, compass de-overlap, minimap) + **F9** (0-save Singleplayer flow) | 4 hr | Camera never clips into Proving Grounds walls; zero overlapping HUD text; Singleplayer opens Create World with 0 saves. |
| 5 | **F10** (`README.md` auto-sync) + **U10** (60 s trailer + 3 GIFs) | 4–6 hr | `README.md` matches `project.godot` version automatically and shows gameplay above the fold. |

### Phase 2 — 2-Week Quality & Feel Sprint (~7.0 → ~8.0)
Focus: elevate the actual player experience from "wide prototype" to "memorable game".

| Step | Items | Est. Effort | Exit Criteria |
| :-: | :--- | :---: | :--- |
| 1 | **U1** (6 retargeted mocap clips + `AnimationTree`) | 2–3 days | Player transitions smoothly through Idle/Walk/Run/Jump/Attack/Hit with procedural overlays on top. |
| 2 | **U4** (combat juice: hit-stop, shake slider, particles, SFX layers) | 1–2 days | Combat encounter feels punchy; 5-minute golden path plays smoothly start-to-finish. |
| 3 | **U13** (visual cohesion + barrier gate shader + `Environment` fog/grading) | 2–4 days | Consistent stylised palette in hub & Proving Grounds; readable barrier gate. |
| 4 | **F4 / U7** (GdUnit4 `SceneRunner` input & anti-limbo tests) | 2–3 days | Automated tests cover WASD, arrows, relative mouse-look, and 300-frame bone drift. |
| 5 | **U8** (itch.io via `butler` + optional Web vertical slice) + **U11** (GAG Basic checklist) | 1.5 days | One-click public install/play; accessibility checklist documented and wired. |

### Phase 3 — Post-Hackathon Architecture & Production (~8.0 → ~8.8)
Focus: long-term maintainability, performance, and platform trust.

| Step | Items | Est. Effort | Exit Criteria |
| :-: | :--- | :---: | :--- |
| 1 | **F12** (split god objects + `.tscn` scenes + `gdlint` ratchet) | 3–5 days | No newly split component > 600 lines; UI/rig inspectable in Godot editor. |
| 2 | **U6** (typed `Resource` catalogs) + **F13** (Git LFS + root hygiene) | 3–4 days | Catalogs editable as `.tres`; new binaries tracked in LFS; agent docs moved out of root. |
| 3 | **U12** (`.pck` audit, texture/OGG compression, LODs) | 2–3 days | Download size **≤ 250 MB**; real-GPU frame-time p95 recorded in `VERIFICATION-LOG.md`. |
| 4 | **F11** (Windows Azure Artifact Signing + macOS notarization) | 0.5–1 day | Zero SmartScreen/Gatekeeper warnings on fresh Windows/macOS machines. |
| 5 | **U2** (Godot 4.4–4.6 upgrade) + **U3** (Godot XR Tools verified on headset) + **U9** (`MultiplayerSynchronizer` + 2-client CI) | 1–2 weeks | Native IK modifiers, hardware-verified VR clip, automated 2-peer multiplayer test passing. |

### Projected Score Lift by Phase

| Category | Weight | Current (`v1.7.3`) | After Phase 1 | After Phase 2 | After Phase 3 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Technical Execution | 30% | 6.5 | 7.3 | 8.0 | 9.0 |
| Innovation / Originality | 15% | 7.0 | 7.2 | 7.8 | 8.2 |
| Design & UX | 20% | 5.0 | 5.8 | 7.6 | 8.4 |
| Completeness / Working Demo | 20% | 5.0 | 7.0 | 8.2 | 9.0 |
| Presentation | 15% | 5.5 | 8.0 | 8.5 | 9.0 |
| **Weighted Total** | 100% | **5.8** | **~7.0** | **~8.0** | **~8.8** |

---

## 11. How This Critique Itself Can Be Improved

To keep this audit honest and make future passes even sharper:

1. **No real GPU benchmarking:** the sandbox ran software OpenGL (`llvmpipe`) at ~4 FPS, so frame pacing, draw-call bottlenecks, shader cost, and true input responsiveness were not measured. *Upgrade:* add a 5-minute GPU run capturing Godot's Monitors (FPS p95/p99, VRAM, draw calls, physics time).
2. **No audio auditioning:** all 313 OGG files went unlistened because Xvfb has no sound device. *Upgrade:* do a human listening pass checking music loops, volume balance, spatial attenuation, and voice-over ducking.
3. **Partial gameplay coverage:** only the title screen, empty world selector, and Stage 1 of the Proving Grounds were exercised. Combat, crafting, skill tree, biomes, bosses, VR, and co-op were judged from code and docs rather than live play. *Upgrade:* script or record a 10-minute playthrough spanning combat, a pathway transformation, a biome transition, and a boss fight.
4. **No external human playtesters:** a single AI judge catches engineering and layout bugs well, but misses "is it fun?" friction. *Upgrade:* run a 3-player blind playtest (first 10 minutes, no coaching) and fold their drop-off timestamps into §4.5 and §4.10.
5. **No automated code-metric baseline:** `gdlint`, cyclomatic complexity, dead-code scan, and `.pck` size breakdown weren't run because Godot/gdtoolkit aren't installed locally. *Upgrade:* run `gdlint` and a `.pck` size report in CI so future critiques track objective trend lines.
