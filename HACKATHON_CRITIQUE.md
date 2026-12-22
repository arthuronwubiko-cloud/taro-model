# Legends of the Taros — Hackathon Judge Critique (v1.7.3)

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
![Camera clipping into geometry — no SpringArm3D collision; player embedded in wall](docs/critique/p_3.jpg)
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
- Regressions caught only by the user: limbo pose, lost mouse-look, missing arrow keys. In my run the camera entered walls and the player embedded into geometry.
- **Improve:** `SpringArm3D` with collision mask for the camera; coyote time + input buffering on jump/attack; add input-simulation scene tests (see §6 Fix F4) for WASD, arrows, mouse-look, jump, attack.

### 7. Visual Art — 5.5
- Menu composition is attractive. In-world: mismatched fidelity (blocky houses vs photoreal cobbles), translucent tutorial gate with tiled yellow squares that fills the screen, saturated flat ground planes.
- **Improve:** pick one art direction (stylised toon is the best fit for the existing toon material library); unify texel density; add fog, colour grading (`Environment` adjustments) and baked/ SDFGI-free lightmaps (`LightmapGI` works in Compatibility).

### 8. Animation — 4.0
- Purely procedural motion produces robotic idles and generic swings; no anticipation/follow-through.
- **Improve:** retarget a base locomotion + combat set (Mixamo / Quaternius Universal Animation Library, CC0) via Godot's `BoneMap`/`SkeletonProfileHumanoid`, drive with an `AnimationTree` blend space, and keep procedural layers (look-at, foot IK, hit reactions) **on top** rather than instead.

### 9. UI / HUD — 6.0
- Issues seen: compass distance labels overlapping each other; F3 debug overlay drawn over the player card; minimap empty (solid blue); tutorial panel occluding the crosshair area; ~14 HUD widgets visible at once.
- **Improve:** a HUD layout grid with safe areas; auto-hide secondary widgets out of combat; collision-avoid compass markers; move F3 to its own `CanvasLayer` at top-right.

### 10. Onboarding — 6.5
- Proving Grounds is a strong idea with clear key hints `[WASD / Arrows]`.
- In my run the "Look around (0/25)" objective did not advance while the mouse moved (may be a synthetic-input artefact, but worth verifying with relative motion).
- "Singleplayer" with zero saves shows an empty list — route first-time players straight into Create World.

### 11. Audio — 6.0
- Large library; unverifiable here. `Parameter "synth" is null` when no audio device exists.
- **Improve:** guard procedural synth creation; add audio buses with ducking (music under dialogue/combat); add per-bus sliders (check present in Settings).

### 12. World Design — 5.5
- Code-built architecture is consistent but boxy; lacks silhouettes/landmarks for navigation.
- **Improve:** hand-place a hub in the editor; use Terrain3D for real terrain; apply "weenie" landmark principle (tall unique structure per biome).

### 13. Narrative & Quests — 7.0
- Volume is impressive (80 main + 20 side). Risk: fetch-quest padding.
- **Improve:** ship 5 excellent quests with voiced/animated beats rather than 100 text quests for the demo.

### 14. Progression — 7.0
- Rich systems. Risk of overwhelming new players (10 stat points available at Lvl 1 immediately).
- **Improve:** gate system unlocks over the first hour (progressive disclosure).

### 15. Testing & QA — 6.0
- 47 suites / 269 tests / 7,324 assertions — excellent unit coverage.
- But the shipped binary emits ~650 engine errors in 3 minutes, and three feel-breaking regressions passed CI.
- **Improve:** see Fixes F1–F4.

### 16. CI/CD — 8.5
- Parallel export, race-safe staging, manifest hashing, version parity, site sync. Outstanding.
- **Improve:** add an exported-build smoke test (Xvfb, 90 s, gate on `ERROR` count) — proven feasible in this review; add code signing; publish to itch.io via butler.

### 17. Documentation — 7.0
- Comprehensive but long, marketing-heavy, and drifting (README says `v1.7.1`, current is `v1.7.3`).
- **Improve:** generate the version/verification block from `release-manifest.json` in CI; move AI-skill docs out of the game repo; put a GIF + 3 bullets at the top.

### 18. Website — 7.5
- Strict security headers and WCAG checks are exemplary.
- **Improve:** downloads must work publicly (see F0); add screenshots/trailer; add an "Is it safe?" note about unsigned builds until signing exists.

### 19. Distribution — 2.5
- `https://github.com/arthuronwubiko-cloud/taro-model/releases/latest` → **404** unauthenticated. Every download button on `taro-model.vercel.app/install` points at that private repo.
- **Improve:** see F0.

### 20. Accessibility — 6.0
- **Improve:** run through the Game Accessibility Guidelines "Basic" list: subtitle size/background, colour-blind filters, camera shake toggle, hold-vs-toggle options, UI scale, FOV slider, VR comfort (vignette, snap turn).

### 21. Performance — 5.0
- 655 MB single binary; no profiling evidence; no visibility ranges/LOD evidence for open world.
- **Improve:** use Godot Profiler + Monitors; set `visibility_range_end` on props; compress textures (VRAM compressed/ETC2-ASTC); target a ≤250 MB download.

### 22. VR — 4.5
- **Improve:** adopt Godot XR Tools for locomotion/comfort; verify on Quest Link/SteamVR; record a 30-second VR clip for the pitch.

### 23. Multiplayer — 3.5
- **Improve:** rebuild on `MultiplayerSpawner` + `MultiplayerSynchronizer`; test two instances in CI with `--headless` server + client; or drop from the pitch until proven.

### 24. Security & Legal — 7.5
- **Improve:** Windows signing via Azure Artifact Signing; macOS Developer ID + notarization; publish SBOM of third-party assets.

### 25. Repo Hygiene — 5.0
- **Improve:** migrate `*.glb, *.png, *.ogg` to Git LFS (or a separate asset repo/submodule); keep game repo focused.

### 26. Pitch — 5.0
- **Improve:** 60-second trailer, 3 GIFs (combat, transformation, VR), one-sentence hook, "Play in browser" Web export if feasible (Compatibility renderer supports Web).

---

## 5. Changes That Need To Be **Fixed** (prioritised)

| ID | Priority | Problem | How to fix |
| :-: | :-: | :--- | :--- |
| **F0** | P0 | Public downloads 404 (private repo). | Either make the repo public, **or** create a public `taro-model-releases` repo and have `release.yml` publish assets there, **or** upload release assets to Vercel Blob / itch.io and point `site/install.html` at those URLs. |
| **F1** | P0 | `res://tools/asset_3d_manifest.json` excluded from export → 96 errors + empty item cards. | Move the manifest to `res://data/asset_3d_manifest.json` (and update `MANIFEST_PATH` in `scripts/data/asset_3d_spec_registry.gd`), or narrow the exclude to `tools/*.py,tools/*.mjs`. Add a test that every `res://` path referenced by runtime code exists under the export filters. |
| **F2** | P0 | ~550 `skeleton_updated` connect/disconnect errors from `BoneAttachment3D`. | In `humanoid_rig.gd`, create each attachment once, `add_child()` it under the `Skeleton3D` **before** setting `bone_name`, and never re-assign `bone_name`/`set_external_skeleton` on an already-bound attachment; when re-binding is needed, `queue_free()` and recreate. Guard any manual reparent with `if att.get_parent() != skel`. |
| **F3** | P0 | CI ERROR gate doesn't cover the exported game. | Add a `smoke-linux` job: download the Linux artifact, `Xvfb :99 &`, run the binary 90 s with `--rendering-driver opengl3`, parse `ERROR:` lines with `check_godot_errors.py` against a separate baseline. (This exact procedure worked in this review.) |
| **F4** | P1 | Feel regressions (mouse-look, arrows, limbo) not caught. | Add GdUnit4 `SceneRunner` tests: simulate `ui_up`/`move_forward`, arrow keys, `InputEventMouseMotion`; assert player position/yaw changes and bone poses stay within rest-pose bounds after 300 frames. |
| **F5** | P1 | Camera clips into walls; player embeds in geometry near gate. | Put the camera on a `SpringArm3D` (collision mask = world), add margin 0.2; check gate collision shapes match visuals. |
| **F6** | P1 | `Dictionary is in read-only state`. | Find `const` dictionaries mutated at runtime (`grep -n "^const .*= {"` then search for writes); use `.duplicate(true)` before mutation or make them `var`. |
| **F7** | P1 | `Parameter "synth" is null` on Dummy audio driver. | Null-check the generator/playback before use in `audio_manager.gd`. |
| **F8** | P1 | HUD overlaps: F3 overlay over player card; compass labels stacked; blank minimap. | Move F3 to its own `CanvasLayer` anchored top-right; de-overlap compass markers (hide distance text when markers within N px); render minimap from a top-down `SubViewport` or hide until it has data. |
| **F9** | P1 | Singleplayer with no saves dead-ends. | If `worlds.is_empty()`, open Create World directly. |
| **F10** | P2 | README/docs stale (`v1.7.1`). | Generate the README version block from `release-manifest.json` in the release workflow (`site:sync-release` already exists — extend it to README). |
| **F11** | P2 | Unsigned binaries. | Windows: Azure Artifact Signing action; macOS: Developer ID + `notarytool` (secrets already gated by `RELEASE_SIGNING_REQUIRED`). |
| **F12** | P2 | God-object scripts. | Component split plan in §4.3; enforce max 1,000 lines via gdlint in CI. |
| **F13** | P2 | Repo size 450 MB pack, no LFS. | `git lfs migrate import --include="*.glb,*.png,*.ogg,*.jpg"` on a new branch; coordinate with collaborators. |

---

## 6. Changes That Can Be **Upgraded**

| ID | Area | Upgrade | Why |
| :-: | :--- | :--- | :--- |
| U1 | Animation | Retargeted mocap base layer (Mixamo / Quaternius UAL) in `AnimationTree` + procedural overlays. | Biggest single visual-quality jump; fixes "stiff" complaint permanently. |
| U2 | Engine | Upgrade to Godot 4.4/4.5+ for `LookAtModifier3D`, `SpringBoneSimulator3D`, and (4.6) the new IK modifier stack (Two-Bone, FABRIK, CCD). | Replaces hand-rolled IK with engine-native, faster solvers. |
| U3 | VR | Godot XR Tools (comfort vignette, snap turn, hands) + full-body IK template. | Industry-standard comfort and hand presence. |
| U4 | Game feel | Hit-stop, screen shake (toggleable), particles on hit, damage numbers easing, sound layering. | "Juice it or lose it" — cheapest way to make combat feel good. |
| U5 | Terrain | Terrain3D GDExtension for sculpted terrain with LOD. | Replaces boxy code-built ground; better open-world performance. |
| U6 | Data | Move catalogs to typed `Resource`s editable in the inspector. | Type safety, designer workflow, smaller scripts. |
| U7 | Testing | GdUnit4 with JUnit XML output in CI + coverage of input/scene flows; screenshot golden tests on key screens. | Catches feel/UI regressions automatically. |
| U8 | Distribution | itch.io via butler (`setup-butler` action) + Web export demo. | One-click play for judges; delta patching. |
| U9 | Multiplayer | `MultiplayerSpawner`/`Synchronizer`, dedicated headless server build. | Robust replication instead of custom sync. |
| U10 | Pitch | Trailer + GIFs at README top; press-kit page on the site. | Judges decide in seconds. |
| U11 | Accessibility | GAG Basic checklist + Xbox Accessibility Guidelines review. | Low effort, high judging goodwill. |
| U12 | Performance | Visibility ranges, MultiMesh for props, VRAM-compressed textures, occlusion culling. | Shrinks download and raises FPS on low-spec. |
| U13 | Art | Unify to the existing toon pipeline; colour grading LUT; fog; `LightmapGI`. | Cohesion beats asset count. |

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

## 10. 48-Hour Action Plan (to jump from 5.8 → ~7.5)

1. **F0** public downloads (biggest score gain: Distribution 2.5 → 8).
2. **F1 + F2 + F6 + F7** — zero-error exported build; **F3** smoke gate so it stays that way.
3. **F5 + F8 + F9** — camera collision, HUD de-clutter, first-run flow.
4. **U1** — retarget one idle/walk/run/attack set; keep procedural overlays.
5. **U10** — 60-second trailer + GIFs in README; update README to `v1.7.3` (F10).
