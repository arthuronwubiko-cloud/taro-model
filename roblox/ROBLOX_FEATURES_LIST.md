# Taros (`roblox/`) Engineering Feature Inventory

Neutral, factual engineering catalog generated from live disk inspection, build outputs, `headless_check.py` / `run_all_tests.py` (`19/19` suites), post-fix board verification message `#369` (`[ALL_FIX_GATES_VERIFIED]`), and fresh adversarial sandbox receipts (`roblox/tests/hackathon_sandbox/results/s1..s4.json`, timestamps `2026-12-30T14:53:06Z`–`2026-12-30T14:53:24Z`).

Scope is strictly `roblox/`. Zero production source, dev-tool, or test files were modified to produce this document.

---

## 1. Repository & Toolchain Summary

| Metric | Measured Value | Source |
| :--- | :--- | :--- |
| Production `roblox/src/` modules | `201` `.luau` files / `97,923` LOC | `s4_ui_perf_static.json`, `#369` |
| Subtree split (`src/`) | `client=48 / 23,871`, `replicatedFirst=1 / 483`, `server=72 / 37,806`, `shared=80 / 35,763` | `s4_ui_perf_static.json` |
| Nested module groups (`src/`) | `client/Tabs=11 / 4,473`, `server/World=10 / 2,595`, `shared/Herbs=6 / 3,703`, `shared/Pathways=4 / 1,459` | `s4_ui_perf_static.json` |
| `roblox/dev_tools/` | `3` `.luau` files / `1,870` LOC (`StudioSoakVisualChecks` mounted in `dev.project.json`) | `s4_ui_perf_static.json`, `#369` |
| Total production + dev-tool `.luau` | `204` files / `99,793` LOC | `#369` |
| Test files (`roblox/tests/`) | `39` files / `44,422` LOC (`16` `.luau` / `22,982` LOC; `23` `.py` / `21,440` LOC) | `s4_ui_perf_static.json` |
| `--!strict` coverage | `204 / 204` (`100%`) | `#369` |
| Files `>= 1,200` LOC | `0` (largest: `roblox/src/server/CombatService.luau` at `1,193` LOC) | `s4_ui_perf_static.json`, `#369` |
| Circular `require` cycles | `0` | `s4_ui_perf_static.json` |
| Rojo `.project.json` descriptors | `5` (`default.project.json`, `dev.project.json`, `sea1.project.json`, `sea2.project.json`, `sea3.project.json`) | `ls roblox/*.project.json` |
| Built `.rbxl` artifacts (`roblox/build/`) | `5 / 5` built (`default.rbxl`: `1,429,087` B; `dev.rbxl`: `1,459,946` B; `sea1.rbxl`: `1,429,165` B; `sea2.rbxl`: `1,429,165` B; `sea3.rbxl`: `1,429,165` B) | `ls -l roblox/build/`, `#369` |
| Remotes declared | `53` Reliable (incl. `DialogueSync`) + `4` Unreliable (`TurretAimUnreliable`, `LagCompUnreliable`, `CooldownSyncUnreliable`, `VfxPulseUnreliable`); `224` `getEvent` / `7` `getUnreliableEvent` call sites | `s4_ui_perf_static.json`, `s3_economy_rbac.json` |
| Local CC0 `.wav` audio sheets | `8` unique `.wav` sprite sheets (`64` cues); `0` uploaded `rbxassetid://` in `GeneratedAssets/audio.luau` | `roblox/assets/audio/`, `s4_ui_perf_static.json` |
| Legacy fallback audio IDs (`AudioCatalog.luau`) | `9` unique `rbxassetid://` IDs across `64` cues (`85.9%` reuse; `103` layer refs; `1` extra ID `9114488953` in `StarterSeaMapBoardController.client.luau:129`) | `s4_ui_perf_static.json` |
| Local `.rbxmx` animation clips | `49` (`28` R15 + `21` Beast morphs); `0` uploaded `rbxassetid://` in `GeneratedAssets/animations.luau` | `roblox/assets/animations/`, `s2_combat_powers.json` |
| Local PBR trim-sheet assets | `5` PNG maps (`albedo`, `ao`, `metalness`, `normal`, `roughness`) + `trim_sheet_manifest.json`; `0` uploaded `rbxassetid://` in `GeneratedAssets/pbr.luau` | `roblox/assets/pbr/`, `GeneratedAssets/pbr.luau` |
| Local UI PNG atlases / 9-slice frames | `5` PNGs (`atlas_accessories.png`, `atlas_herbs.png`, `atlas_weapons.png`, `brass_frame_9slice.png`, `parchment_frame_9slice.png`); `0` uploaded `rbxassetid://` in `GeneratedAssets/ui_atlases.luau` | `roblox/assets/ui/`, `GeneratedAssets/ui_atlases.luau` |
| `Enum.Material.Neon` in `src/` | `0` | `s4_ui_perf_static.json`, `#369` |
| Legacy `Instance.new("Sound")` in `src/` | `0` | `s4_ui_perf_static.json`, `#369` |
| `StyleSheet` inline leaks outside `else` | `0 / 46` client files (`79` inside `else` fallback branches: `40` `BackgroundColor3`, `29` `TextColor3`, `10` `Font`) | `s4_ui_perf_static.json`, `#369` |
| Legacy branching-node-graph regex hits (non-guardrail) | `0` (`10` guardrail lines in test scripts excluded) | `s4_ui_perf_static.json`, `#369` |
| IP clean-room audit | `20 / 20` PASS (`0` failures across `113` Herbs + `158` Titles = `271` names) | `s4_ui_perf_static.json` |
| `luau-lsp 1.71.0` (`LuauSolverV2`) | `PASS` (`0` TypeErrors across `src/` + `dev_tools/`) | `#369` |
| `selene 0.33.0` | `PASS` (`0` errors, `0` warnings) | `#369` |
| `stylua 2.7.0 --check` | `PASS` (`rc=0`) | `#369` |
| `rokit.toml` pinned binaries installed | `7 / 11` (`rojo 7.8.1`, `luau-lsp 1.71.0`, `selene 0.33.0`, `stylua 2.7.0`, `lune 0.11.2`, `asphalt 2.0.2`, `rbxoc 0.8.0`); `globalTypes.d.luau` present | `s4_ui_perf_static.json` |
| `headless_check.py` | `PASS` (`ok: true`, `errors: []`, `146.417s`) | `#369` |
| `run_all_tests.py` | `PASS` (`19 / 19` suites, `0` failed, `116.41s`) | `#369` |
| `sync_assets_dual.py --cloud-dry-run --json` | `PASS` (`ok: true`, `cloud_quota_used: 0`, `pending_sync_count: 67`, `candidate_count: 67`: `audio/wav: 8`, `model/x-rbxm: 49`, `image/png: 10`) | `#369`, `asphalt.toml` |
| `headless_ocale_soak.py --dry-run` | `PASS` (`status: "dry_run"`, `delegated_cli: /home/antigravity/.rokit/bin/rbxoc`, `credentials_configured: false`, `0` quota) | `s4_ui_perf_static.json`, `#369` |
| Live `RobloxStudio` GPU & live `OCALE` DataModel | `NOT_EXECUTED_ON_LINUX_VM` (`0` Studio GPU runs, `0` live `OCALE` executions) | `#369`, `s4_ui_perf_static.json` |

### Adversarial Sandbox Receipts Summary (`2026-12-30` Post-Fix `#369`)

| Sandbox | Exit | Status Counts | Findings by Severity | Timestamp |
| :--- | ---: | :--- | :--- | :--- |
| `s1_world_naval.json` | `0` | `16` `SIMULATED_PASS` / `0` `SIMULATED_FAIL` (`16` total) | `0 FATAL / 0 HIGH / 0 MED / 0 LOW` (`0` findings) | `2026-12-30T14:53:06Z` |
| `s2_combat_powers.json` | `0` | `4 / 4` feature groups (`54 / 54` assertions) | `0 FATAL / 0 HIGH / 0 MED / 0 LOW` (`0` findings) | `2026-12-30T14:53:09Z` |
| `s3_economy_rbac.json` | `0` | `4 / 4` domain groups | `0 FATAL / 0 HIGH / 1 MED / 0 LOW` (`MED:rbac_config`) | `2026-12-30T14:53:24Z` |
| `s4_ui_perf_static.json` | `0` | `6` `SIMULATED_PASS` / `1` `SIMULATED_FAIL` / `2` `PARTIAL_STUB` / `1` `MOCK_ONLY_LIMIT` (`10` total) | `0 FATAL / 1 HIGH / 2 MED / 1 LOW` | `2026-12-30T14:53:24Z` |

---

## 2. Status Tag Definitions

| Tag | Meaning |
| :--- | :--- |
| `SIMULATED_PASS` | Implemented in `roblox/src/` and verified passing in headless Luau/Python suites or adversarial sandboxes without a failing primary assertion. |
| `SIMULATED_FAIL` | Verified failing an assertion, live contract, or open defect in `s1..s4.json`. |
| `OCALE_VERIFIED` | Verified executing inside a live Roblox Open Cloud Luau Execution (`OCALE`) staging DataModel. (`0` features currently hold this tag.) |
| `STUDIO_VERIFIED` | Verified executing inside live Roblox Studio with GPU rendering / hardware input. (`0` features currently hold this tag.) |
| `PARTIAL_STUB` | Core module exists and compiles/passes static gates, but part of the target pipeline, cloud asset upload, or configuration is incomplete or unverified on live engine hardware. |
| `MOCK_ONLY_LIMIT` | Headless fallback passes, but real runtime execution is blocked by absent cloud credentials, live engine hardware, or unconfigured runtime count/state. |
| `MISSING` | Required production configuration values or asset IDs do not exist on disk yet. |

---

## 3. Feature Status Summary Table (All 7 Domains)

| Domain | Total | `SIMULATED_PASS` | `SIMULATED_FAIL` | `OCALE_VERIFIED` | `STUDIO_VERIFIED` | `PARTIAL_STUB` | `MOCK_ONLY_LIMIT` | `MISSING` |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1. World, Islands & Atmospheric Systems | 9 | 8 | 0 | 0 | 0 | 1 | 0 | 0 |
| 2. Naval Fleet, Ocean Physics & Maritime | 7 | 6 | 0 | 0 | 0 | 1 | 0 | 0 |
| 3. Narrative, FTUE, Quests & Codex | 8 | 8 | 0 | 0 | 0 | 0 | 0 | 0 |
| 4. Combat, Powers & AI | 12 | 11 | 0 | 0 | 0 | 0 | 1 | 0 |
| 5. 3D Modeling, Rigging & Animation | 6 | 5 | 0 | 0 | 0 | 1 | 0 | 0 |
| 6. UI/UX, Input, Lighting & Audio | 9 | 5 | 1 | 0 | 0 | 3 | 0 | 0 |
| 7. Economy, RBAC, Security, Tooling & Cloud QA | 11 | 7 | 0 | 0 | 0 | 2 | 1 | 1 |
| **TOTAL** | **62** | **50** | **1** | **0** | **0** | **8** | **2** | **1** |

---

## 4. Detailed Feature Inventory by Domain

### Domain 1 — World, Islands & Atmospheric Systems

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D01-F01` | 63-Island Coordinate Atlas & `5×` Scaling | `shared/IslandCoordinateAtlas.luau` (`1,079` LOC), `shared/Islands.luau` | `63` islands across Seas 1–3 (`S1=27`, `S2=19`, `S3=17`); `ISLAND_SIZE_MULTIPLIER = 5`; min edge gap `3,499.8` st; `SEABED_SKIRT_DEPTH = 85`; `PIER_DECK_Y = 6.5` | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F01`: `5/5`); `#369` |
| `D01-F02` | `WorldBuilder` Boot Hydration & 20 Hero Landmarks | `server/WorldBuilder.luau`, `server/IslandSpawnService.luau`, `server/World/IslandLandmarksBuilder.luau` | `21` permanent islands, `20` hero landmarks, `19` perm skirts (`+2` `FloatingArchipelago` skipped), `6` phenomenon skirts, `0` `Neon` | `PARTIAL_STUB` | `s1_world_naval.json` (`S1-F03`: `4/4`, `metrics.heroLandmarks=20`, `phenomSkirts=6`); `TargetSeaId=2` build scoping note remains in `S1-F03` |
| `D01-F03` | 3-Tier Bridson Poisson Dressing & `24` Citizen Patrol Routes | `shared/IslandPoissonPlanner.luau`, `client/ClientIslandDressingController.client.luau` | `MASK_CELL_SIZE = 4.0` st; Tier-1 `r = 36.0` st (cap `220`/isl); Tier-2 `3.2`/anchor; Tier-3 `7.5`/anchor; `NPC_HALO_RADIUS = 14.0` st; `MIN_PIER_CLEARANCE = 45.0` st; `BRIDSON_K = 24`; `24` citizen patrol routes | `SIMULATED_PASS` | `19/19` suites (`#369`); `BulkMoveTo` at `ClientIslandDressingController.client.luau:400` |
| `D01-F04` | 3-Zone Shoreline Swash, Flared Plinths & Scree Aprons | `server/World/ShorelineSwashBuilder.luau` | Wet `Y <= +1.4` (`-28%` albedo, Rough `0.36`); Moist `+1.4 < Y <= +2.8` (`-14%`, Rough `0.52`); Dry `Y > +2.8` (Rough `0.78`); plinth `4.0–8.0` st; scree `10` talus + `14` apron parts | `SIMULATED_PASS` | `19/19` suites (`#369`); `0` `Neon` |
| `D01-F05` | #11 Stone Turtle Spline & Welded NPC | `server/WorldBuilder.luau`, `server/NpcRigBuilder.luau`, `server/Main.server.luau` | `1,000`-tick welded offset drift `0.000000` st; Y range `[5.10, 6.30]` | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F04`: `2/2`) |
| `D01-F06` | #16 Skyfall Trench Waterfall Climb & Exit Reset | `shared/GerstnerWaveField.luau`, `server/BoatService.luau`, `server/IslandSpawnService.luau` | Boat climb pitch `68°->50°` (`tanY=0.963`, `74.4°`); player `TrussPart` `90°`; `AlignOrientation` exit reset | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F05`: `2/2`) |
| `D01-F07` | `SpawnStreamGuard` Streaming Timeout & Mid-Anchor Safety | `server/SpawnStreamGuard.luau` | `40`-miss / `3.0s` timeout guaranteed unanchor; death/leave cleanup; fallback pad destroys at `10s` | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F06`: `4/4`) |
| `D01-F08` | 20-Day Phenomena Clock & Wild Herb Trees | `server/PhenomenaClockService.luau`, `server/WildHerbTreeService.luau` | `CYCLE_DAYS = 20` (`800` real min); `6` rotating phenomena + Full Moon (`12/100` days); `3` wild herb tree spawns/day, `1,200s` despawn, `0` leaked slots | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F08`: `6/6`, `S1-F09`: `1/1`) |
| `D01-F09` | Starter-Island Sea Map Boards & Client Controller | `server/SeaMapBoardService.luau` (`622` LOC), `client/StarterSeaMapBoardController.client.luau` | Viewer levels `1–4,000`; dolly cancel, arrival auto-clear, zero teleports, ally cap/`NaN` guard; `buildAllSeaPavilions` hook in `WorldBuilder.luau` | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F10`: `9/9` assertions, `0` findings); `#369` |

### Domain 2 — Naval Fleet, Ocean Physics & Maritime Systems

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D02-F01` | `PIER_DECK_Y` vs `GerstnerWaveField` / `WaveMath` Peak Crests | `shared/GerstnerWaveField.luau`, `shared/WaveMath.luau`, `shared/SeaWeatherConfig.luau` | `PIER_DECK_Y = 6.5`; `2.05×` Maelstrom permanent dock peaks `-3.11` / `-3.61` (dry); open-sea `2.05×` peak `-0.17` vs `evacRaftY = 1.70`; all `6` phenomena report `inHarbor=true, swell=1.00` | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F02`: `3/3`, `0` findings); `#369` |
| `D02-F02` | `14` Vessels, Gerstner 6-Point Buoyancy & `120 Hz` Pendulum Rig | `shared/NavalVesselRegistry.luau`, `shared/ProceduralShipBuilder.luau`, `server/BoatService.luau` (`994` LOC), `server/BoatBuilder.luau` | `14` hulls (`5` unarmed + `9` armed; `9/3/2` seas); `7` guns; `3` free ammo modes; `+25%` gunner haste; cruise control + brake cancel; 6-point buoyancy; `120 Hz` pendulum rig | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F11`: `8/8`); prior `s3` `LOW` finding on `FireCannon` non-finite `aimDir` resolved (`0 LOW` in `s3_economy_rbac.json`) |
| `D02-F03` | Contraband Convergence Heat (`0–100`) & Humanoid Inquisitor Skiffs | `shared/NavalCargoAndModsConfig.luau`, `server/NavalCargoAndScrollService.luau`, `shared/FoundryScrollConfig.luau` | Heat range `0–100`; `4` cargo crates (`250 / 650 / 1,200 / 2,400 V|`), HP `120 / 100 / 85 / 75`; `12` Riddle Scrolls; Humanoid Inquisitor Skiff escalation (`0` sea monsters) | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F12`: `7/7`, `0` findings) |
| `D02-F04` | Sea Danger Bands `0–6` (`QuickBvhZone`), 5 Weather Cells & Vortex | `server/SeaDangerService.luau` (`1,099` LOC), `shared/QuickBvhZone.luau`, `shared/SeaWeatherConfig.luau` | Bands `B0–B6`; vortex cell `760` st, core `35–65` st, outer `160–240` st; `MAX_WRECKAGE_BUOYS = 8`, TTL `180s`; `0` sea monsters | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F13`: `4/4`) |
| `D02-F05` | Deckhand Hull Patching | `server/BoatService.luau` (`994` LOC) | Cooldown `2.5s`, range `48` st, `5`-kit cap | `SIMULATED_PASS` | `s1_world_naval.json` (`S1-F14`: `3/3`) |
| `D02-F06` | Harbor Grapple | `shared/HarborGrappleConfig.luau`, `server/GrappleService.luau`, `client/GrappleController.luau` | Price `100 V|`, Slot `[3]`; client range `240` st (`serverMaxRange = 245` st); cooldowns `1.2s` / `4.0s` / `7.5s` (`antiAirYankRange = 110` st) | `SIMULATED_PASS` | `s2_combat_powers.json` (`s2-registries-grapple-setpieces-pods`) |
| `D02-F07` | Cross-Sea Teleport Router (`SeaRouterService`) | `server/SeaRouterService.luau`, `shared/ProfileSchema.luau` | Sea 1 `Lv 1–1,850` (Rank `<=7`, Mast `180`); Sea 2 `Lv 1,850–3,250` (Rank `<=4`, Mast `450`, Boss `#20`); Sea 3 `Lv 3,250–4,650` (Rank `<=1`, Mast `600`) | `PARTIAL_STUB` | Live multi-place `Sea1PlaceId` / `Sea2PlaceId` / `Sea3PlaceId` Workspace attributes require published production places |

### Domain 3 — Narrative, FTUE, Quests & Codex

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D03-F01` | `DialogueDagTypes` | `shared/DialogueDagTypes.luau` (`99` LOC) | Typed DAG node, choice, predicate, and side-effect contracts | `SIMULATED_PASS` | `luau-lsp 1.71.0` `0` V2 errors (`#369`) |
| `D03-F02` | `DialogueDagEngine` | `shared/DialogueDagEngine.luau` (`448` LOC) | Stateless/deterministic DAG traversal and branch evaluation | `SIMULATED_PASS` | `luau-lsp 1.71.0` `0` V2 errors; `19/19` suites (`#369`) |
| `D03-F03` | `DialogueTypewriter` | `client/DialogueTypewriter.luau` (`311` LOC), `client/QuestAndApothecaryUI.luau` (`753` LOC) | Client typewriter pacing, skip/advance handling, accessibility-safe display; wired in `QuestAndApothecaryUI.luau` | `SIMULATED_PASS` | `luau-lsp 1.71.0` `0` V2 errors; `0/46` StyleSheet leaks (`s4_ui_perf_static.json`) |
| `D03-F04` | `DialogueService` | `server/DialogueService.luau` (`431` LOC), `shared/Remotes.luau` | Server-authoritative dialogue session tracking, validated choice transitions, and `DialogueSync` remote (`53` reliable remotes) | `SIMULATED_PASS` | `s3_economy_rbac.json` (`reliableEventNames` includes `DialogueSync`); `19/19` suites (`#369`) |
| `D03-F05` | `SynchronizedCutsceneService` | `server/SynchronizedCutsceneService.luau` (`543` LOC) | Server-synchronized cutscene state, immunity/white-shield coordination, cleanup on leave/timeout | `SIMULATED_PASS` | `19/19` suites (`#369`) |
| `D03-F06` | `CutsceneController.client` | `client/CutsceneController.client.luau` (`251` LOC) | Client camera/UI cutscene driver synced with `SynchronizedCutsceneService` | `SIMULATED_PASS` | `19/19` suites (`#369`); `0` live Studio GPU captures |
| `D03-F07` | `63`-Island `QuestGiverAtlas` & 3-Bit `IslandSecretsMask` | `shared/QuestGiverAtlas.luau` (`1,070` LOC), `shared/QuestGiverAtlas_Sea23.luau`, `server/QuestService.luau`, `shared/ProfileSchema.luau` | `63` NPCs (`S1=27`, `S2=19`, `S3=17`), `273` quests; `IslandSecretsMask` 3-bit mask per island in `ProfileSchema` & `QuestService` | `SIMULATED_PASS` | `s3_economy_rbac.json` (`0 FATAL / 0 HIGH`); `IslandSecretsMask` verified on disk |
| `D03-F08` | `DiscoveryCodexConfig` (`420`-Entry Milestones) | `shared/DiscoveryCodexConfig.luau` (`297` LOC) | `8` tabs: Islands (`21`), Bosses (`20`), Accessories (`60`), Relics (`12`), Herbs (`108`), Pathways (`30`), Ships (`14`), Titles (`155`); `420` entries (`50 / 150 / 300 / 420` PvE/QoL milestones, `0%` PvP distortion) | `SIMULATED_PASS` | Verified on disk |

### Domain 4 — Combat, Powers & AI

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D04-F01` | `ExactHitboxSolvers` | `server/Combat/ExactHitboxSolvers.luau` (`490` LOC) | Persistent `OverlapParams`/`RaycastParams`; `querySweptBox`, `queryFrontalCone` (`R=22.0` st, `37.5°` half-angle), `queryAnnularRing` (`H=3.2` st, `v=65.0` st/s), `queryChainedBeam` (`<=1,000`-st segments bypassing `1,024`-st shapecast limit) | `SIMULATED_PASS` | Referenced by `SkillPhaseSpatialDispatch.luau` & `CombatService.luau`; `luau-lsp 1.71.0` `0` V2 errors (`#369`) |
| `D04-F02` | `936/936` Move Catalog (`P01–P16`) & `SkillPhaseSpatialDispatch` | `shared/SkillPhaseExecutor.luau`, `server/SkillPhaseSpatialDispatch.luau` (`1,068` LOC), `shared/Pathways/PathwayRegistry.luau`, `shared/WeaponsCatalog.luau`, `shared/Herbs/SpiritHerbRegistry.luau` | `936` moves (`180` Pathway + `78` Weapon + `678` Herb) across `P01–P16`; `30` unique Pathways, `39` unique Weapons, `112/113` Spirit Herbs; `SPATIAL_VFX_RADIUS = 220` | `SIMULATED_PASS` | `s2_combat_powers.json` (`54/54` assertions, `0` findings); `#369` |
| `D04-F03` | `CombatService` Pathway Runtime Dispatch (`30` + `1` Dev) | `server/CombatService.luau` (`1,193` LOC), `server/CombatDamagePipeline.luau` | `180/180` `SkillPhaseExecutor` plans built across `30` playable Pathways (`30` unique 6-move plan signatures, `+1` Dev); routed via `CombatService` & `CombatDamagePipeline` | `SIMULATED_PASS` | `s2_combat_powers.json` (`power_diversity.pathways`, `0` findings); `#369` |
| `D04-F04` | `CombatService` Weapon Runtime Dispatch (`39` Weapons) | `server/CombatService.luau` (`1,193` LOC), `shared/WeaponSkillSpecs.luau` (`300` LOC) | `78/78` `SkillPhaseExecutor` plans built across `39` weapons (`29` melee + `10` guns; `28` unique Z/X plan signatures); wired via `WeaponSkillSpecs` & `CombatService` | `SIMULATED_PASS` | `s2_combat_powers.json` (`power_diversity.weapons`, `0` findings); `#369` |
| `D04-F05` | Spirit Herb Registry (`113` Herbs) & `60 Hz` Frame-Data Combat | `shared/Herbs/SpiritHerbRegistry.luau`, `shared/CombatConfig.luau`, `server/MeleeDepthService.luau` | `113` total (`108` playable + `5` Sea 2 previews); `678` moves (`44` unique 6-move signatures); `60 Hz` frame budgets; `COMBO_HITS = 5`, Parry `[R]` `0.28s` active, Dodge i-frame `0.42s`, Guard Break `1.4s`; `Gaussian` hold + `0.68^(k-6)` multi-hit decay + `60/25/15%` split scalar | `SIMULATED_PASS` | `s2_combat_powers.json` (`s2-combat-frame-data`: `22/22`, `0` findings) |
| `D04-F06` | `18` Rank V `*` Awakening Trials & 4 Mechanical Predicates | `server/HerbPodAndAwakeningService.luau`, `shared/MoveAwakeningConfig.luau` | `18` Rank V `*` Awakening Trials, `4` mechanical predicates, `5` pod auto-vault guards | `SIMULATED_PASS` | `s2_combat_powers.json` (`s2-registries-grapple-setpieces-pods`: `17/17`) |
| `D04-F07` | Cooldowns, Anti-Swap, CDR Cap & `LagCompService` | `server/AbilityCooldownService.luau`, `shared/CooldownCalculator.luau`, `server/LagCompService.luau` | `GLOBAL_CDR_CAP = 0.28`, `MIN_COOLDOWN_FLOOR_RATIO = 0.55`, `MAX_IN_USE_LOCK_SEC = 12.0`, `200ms`/`250ms` rewind validation | `SIMULATED_PASS` | `s2_combat_powers.json` (`s2-cooldowns-rbac`: `8/8`, `s2-lagcomp-anim-ik`: `7/7`) |
| `D04-F08` | `CrowdCombatDirector` (2-Token & Frustum Gate) | `server/CrowdCombatDirector.luau` (`406` LOC) | `maxTokens = 2` (`light=1`, `heavy=2`); `360ms` telegraph stagger; `100ms` anti-starvation queue; timeout `3.2s`; frustum `dot >= 0.38` within `55.0` st; off-screen `ThreatArcSync` `>= 450ms` early | `SIMULATED_PASS` | `19/19` suites (`#369`) |
| `D04-F09` | `ContextSteeringSolver` (16-Slot `--!native`) | `shared/ContextSteeringSolver.luau` (`283` LOC) | `16` radial bins (`22.5°` step); rings `8.5` Melee / `15.5` Polearm / `34.0` Rifleman; `0.70 / 0.30` hysteresis | `SIMULATED_PASS` | `19/19` suites (`#369`) |
| `D04-F10` | `ParallelWorkerPool` (`4–16` Rojo `Actor`s) | `server/ParallelWorkerPool.luau` (`606` LOC), `server/ParallelActorTemplate/WorkerScript.server.luau` | `MIN_WORKERS = 4`, `MAX_WORKERS = 16`, `DEFAULT_WORKER_COUNT = 4` (`TarosParallelActors`); `TarosSteeringBatch` & `TarosBuoyancyBatch`; sync `--!native` fallback | `MOCK_ONLY_LIMIT` | `s1_world_naval.json` (`S1-F15`: `1/1`): sync fallback passes; real parallel Actor VM execution requires live Roblox engine |
| `D04-F11` | `EnemyAIServer` & 4 Non-Overlapping Boss Telegraph Classes | `server/EnemyAIServer.luau` (`1,186` LOC), `server/MarqueeSetPieceService.luau` | `4` non-overlapping Boss telegraph classes; `16` marquee set-pieces | `SIMULATED_PASS` | `s2_combat_powers.json`; `luau-lsp 1.71.0` `0` V2 errors (`#369`) |
| `D04-F12` | `BinaryPacketCodec` (Compact Buffer + `Vec3` Fallback) | `shared/BinaryPacketCodec.luau` (`375` LOC) | Compact binary packet encoding/decoding with `Vector3` fallback; rejects truncated/`NaN`/malformed buffers | `SIMULATED_PASS` | `s3_economy_rbac.json` (`4_remote_and_binary_fuzz`) |

### Domain 5 — 3D Modeling, Rigging & Animation

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D05-F01` | `CombatAnimGraphBuilder` (`v750` `CompositeNode` + `256`-Track LRU) | `shared/Animation/CombatAnimGraphBuilder.luau` (`366` LOC), `client/AnimationController.luau` (`787` LOC) | `Blend1DNode`, `StateMachineNode`, `CompositeNode -> MaskNode -> AddNode` upper-body combat overlay (`Action2_M1`, `Action3_Skills`, `Action4_ParryUlt`); `MAX_TRACKS_PER_ANIMATOR = 256` LRU cap | `SIMULATED_PASS` | `luau-lsp 1.71.0` `0` V2 errors (`#369`); `0` live Studio playback captures |
| `D05-F02` | Dual-Meter Beast Evolution & 4-Ally `WeldModel` Dorsal Mounts | `server/BeastRigBuilder.luau` (`992` LOC), `server/BeastRigGeometry.luau` (`1,169` LOC) | `4` rig families across `21` Beast morphs (`ColossalHumanoid=9`, `SerpentineSpline=4`, `DigitigradePredator=4`, `WingedRaptor=4`); `AmberMeter` / `CrimsonFury` dual meters; `4`-ally `WeldModel` dorsal mounts (`0` `Seat` instances) | `SIMULATED_PASS` | `s2_combat_powers.json` (`s2-lagcomp-anim-ik`: `7/7`) |
| `D05-F03` | `JointAdapter` (Feb-2027 AJU Force-Limited KO) | `shared/JointAdapter.luau` (`399` LOC) | `CubicV2` easing normalization; `MARKER_END_MARGIN_SEC = 0.016s`; frozen `virtualTime` hit-stop; `MAX_LOOKAT_WEIGHT = 0.999`; `BreakJointsOnDeath = false`, force-limited powered KO | `SIMULATED_PASS` | `19/19` suites (`#369`); zero live Studio physics verification |
| `D05-F04` | `SdfDetailPrimitives` (CCW Winding & Triplanar UVs) | `shared/SdfDetailPrimitives.luau` (`819` LOC) | `v1` Surface Nets, `v2/v3` sharp-feature QEM (`MAX_QEM_TRIS = 800`), crease split `38.0°`, CCW winding, triplanar / `512x512` 5-map trim UVs | `SIMULATED_PASS` | `19/19` suites (`#369`); pure `--!native` Luau |
| `D05-F05` | `FrozenMeshArchetypeCache` (Direct Skinned Bake) | `shared/FrozenMeshArchetypeCache.luau` (`443` LOC) | `59+` static archetypes; direct skinned bake; `StudioLazyBake` in Studio (`emCreated == 0` at boot); destroys `EditableMesh` post-bake; `:Clone()` reuse; primitive fallback | `SIMULATED_PASS` | `19/19` suites (`#369`) |
| `D05-F06` | Local `.rbxmx` Animation Pack vs Open Cloud `rbxassetid://` | `shared/GeneratedAssets/animations.luau`, `shared/AnimationRegistry.luau`, `client/AnimationController.luau` | `49` local `.rbxmx` clips (`28` R15 + `21` Beast morphs) synced via `rbxasset://taros_animations/` | `PARTIAL_STUB` | `s2_combat_powers.json` (`asset_reality`): `0/28` R15 `rbxassetid://` published (`28/28` procedural fallback); `0/21` unique Beast clips published (`4` shared IDs) |

### Domain 6 — UI/UX, Input, Lighting & Audio

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D06-F01` | `TarosStyleSheet` (`0/46` Leaks) & `28` UI Surfaces | `client/TarosStyleSheet.luau`, `client/HudAndMenus.luau`, `client/Tabs/*.luau` (`11` tabs) | 3-sheet `StyleDerive` hierarchy; `StyleQuery` responsive rules; `2` themes (incl. `HighContrastPvP`); `0 / 46` client files leak inline overrides outside `else` (`79` inside `else`); `9`-cell viewport/scale stress matrix (`0` overflows) | `SIMULATED_PASS` | `s4_ui_perf_static.json` (`S4-F01`: `667/667`, avg `9.5/10`; `S4-F02`: `5/5`; `S4-F03`: `46/46`) |
| `D06-F02` | Easy Gamepad / Controller IAS (4 Mitigations) | `client/EasyGamepadController.luau`, `client/EasyGamepadUINavigator.luau`, `client/GamepadSmartAssist.luau`, `client/NavalTurretHUD.luau` | `5` flat `InputContext`s (`CoreHud` `1000`, `CoreCombat` `2000`, `SkillPalette` `2200` sink, `Menu` `3000` sink, `Stasis` `5000` sink); `4` IAS mitigations (`0` nested, `0` mixed, `0` reserved Start/Select, untracked connect hygiene); Hold-L2 diamond; PS glyphs; L3 cruise | `SIMULATED_PASS` | `s4_ui_perf_static.json` (`S4-F04`: `11/11`); physical Xbox/DualSense untested |
| `D06-F03` | Cutscene White-Shield HP Bar & `ThreatArcHUDController` | `client/CutsceneController.client.luau`, `client/ThreatArcHUDController.client.luau`, `client/CombatRecapWidget.luau` | White-shield immunity HP state during synchronized cutscenes; `RETICLE_RADIUS_PX = 140` off-screen threat arcs; `4.0s` post-death breakdown pill | `SIMULATED_PASS` | `#369`; mock/headless only |
| `D06-F04` | Local UI PNG Atlases & 9-Slice Frames | `shared/GeneratedAssets/ui_atlases.luau`, `roblox/assets/ui/` | `5` PNG files (`atlas_herbs.png`, `atlas_accessories.png`, `atlas_weapons.png`, `brass_frame_9slice.png`, `parchment_frame_9slice.png`) | `PARTIAL_STUB` | `0` uploaded `rbxassetid://` IDs |
| `D06-F05` | `RuntimeFilmicLut` (`1024×32` LUT) | `client/Lighting/RuntimeFilmicLut.luau` (`218` LOC) | `LUT_SIZE = 32`, `LUT_WIDTH = 1024`, `LUT_HEIGHT = 32`, `131,072` B RGBA8 strip LUT (`x = b*32+r, y = g`); Prussian-slate shadows / warm-parchment roll-off; pcall-guarded for headless/non-`EditableImage` | `SIMULATED_PASS` | Verified on disk; live GPU render unverified (`0` Studio GPU runs) |
| `D06-F06` | `LightingCalibrationController` & Matte Envelope | `client/LightingCalibrationController.client.luau`, `default.project.json`, `server/World/InteriorLightBlockerBuilder.luau` | `5` presets (`day`, `dusk`, `night`, `storm`, `cave`); Oklab interpolation; `0` `Neon`; `7` residual `LightEmission > 0` (`0.22–0.25`) / `Brightness > 1.0` (`1.05–1.15`) lines | `PARTIAL_STUB` | `s4_ui_perf_static.json` (`S4-F06`: `3/4`, `MED` finding); stale comment in `PbrPalette.luau:21` cites `Brightness=2.4` |
| `D06-F07` | `PbrMaterialInit` & `512×512` 5-Map Trim Sheet | `client/PbrMaterialInit.client.luau`, `shared/PbrPalette.luau`, `shared/GeneratedAssets/pbr.luau` | `5` local PNG maps (`albedo`, `ao`, `metalness`, `normal`, `roughness`); `EmissiveStrength` clamped `0..0.25` | `PARTIAL_STUB` | `0 / 5` uploaded `rbxassetid://` IDs |
| `D06-F08` | `SpatialAudioPool` (`v751` `Cancel()` / `GetWorldCFrame()`) | `client/SpatialAudioPool.luau` (`624` LOC) | `SLOT_COUNT = 24`; `AudioPlayer -> Wire -> AudioEqualizer -> Wire -> AudioEmitter`; `TarosIndoorReverbBus`; per-squad `Lowpass12dB`; `GetWorldCFrame()` & `Cancel()` `v751` guards; `0` legacy `Sound` | `SIMULATED_PASS` | `s4_ui_perf_static.json` (`legacy_instance_new_sound_in_src = []`); `0` `Neon` |
| `D06-F09` | `AudioCatalog` (`64` Cues) & Local CC0 `.wav` Sprite Sheets | `shared/AudioCatalog.luau`, `shared/GeneratedAssets/audio.luau` | `8` local `.wav` sprite sheets (`64` cues, `0` vocals, `0` uploaded `rbxassetid://`); legacy fallback uses `9` IDs across `64` cues (`85.9%` reuse, `103` layer refs) | `SIMULATED_FAIL` | `s4_ui_perf_static.json` (`S4-F05`: `2/3`, `HIGH` finding): `unique_id_diversity=false` until `8` `.wav` sheets are published to Open Cloud |

### Domain 7 — Economy, RBAC, Security, Tooling & Cloud QA

| ID | Feature | Primary File(s) | Specs / Caps / Radii / Rates | Status | Evidence & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D07-F01` | Stats, 3-Sea Economy, Alchemy, Foundry & Black Market | `server/StatService.luau`, `server/EconomyAndShopService.luau` (`1,133` LOC), `server/EndgameVeritSinkService.luau`, `server/PotionAlchemyService.luau`, `server/PotionDropResolver.luau`, `shared/FoundryScrollConfig.luau` | `statCap = 2,500`, `maxLevel = 4,650`, `9` pts/level; `6` repeatable endgame Verit sinks; Ranks `8->1` drop rates `22.5% -> 6.0%`; `Iron-Press` / `Aether` / `Sovereign-Seal` scrolls | `SIMULATED_PASS` | `s3_economy_rbac.json` (`0 FATAL / 0 HIGH / 1 MED / 0 LOW`) |
| `D07-F02` | Tier 1–3 Promo Codes (`Lv 1 / 55 / 350`) | `server/EconomyAndShopService.luau` | `8` codes across Tier 1 (`minLevel=1`), Tier 2 (`minLevel=55`), Tier 3 (`minLevel=350`); alias `VERITSBOOST -> VERITBOOST` | `SIMULATED_PASS` | `s3_economy_rbac.json` (`promoCodeTotalDay1Loot`) |
| `D07-F03` | Safe-Zone Trading (2PC WAL + Escrow), Sparring & Social Codex | `server/TradingService.luau`, `server/TradingWalCoordinator.luau`, `server/SparringAndPresetsService.luau`, `server/SocialCodexService.luau` | `TarosTradeWal_v1` + `TarosTradeEscrow_v1` (`UseCache=false`); `STAGE2_LOCK_SECONDS = 5.0s`; `3` Citadels; `3` preset slots; `10M` Aura cap (`+7%` dmg / `+12%` def) | `SIMULATED_PASS` | `s3_economy_rbac.json` (`0` duplicated items in fault injection); `19/19` suites (`#369`) |
| `D07-F04` | `PlayerDataService` Persistence & `DisconnectGraceService` | `server/PlayerDataService.luau`, `server/PlayerDataPersistence.luau`, `server/DisconnectGraceService.luau` | `60s` autosave; `BindToClose`; `90s` PvE disconnect grace | `SIMULATED_PASS` | `s3_economy_rbac.json` (`disconnectGrace`); unverified on live DataStoreService |
| `D07-F05` | `AdminWhitelist` (Owner `3696431759`) & `AdminRBACService` | `server/AdminWhitelist.luau` (`23` LOC), `server/AdminRBACService.luau` | `OWNER_USER_IDS = { [3696431759] = true }`; `LEAD_DEV_USER_IDS = {}`; `ROLE_BY_USER_ID = {}`; `GROUP_ID = 0`; thresholds `255 / 240 / 200 / 150`; `STUDIO_LOCAL_OWNER_FALLBACK = true` | `PARTIAL_STUB` | `s3_economy_rbac.json` (`MED` `rbac_config`): live staff coverage is Owner + `game.CreatorId` until `GROUP_ID` / `LEAD_DEV_USER_IDS` are populated |
| `D07-F06` | `ensureAdminFullMasteryAndEquip` | `server/DeveloperArsenalService.luau` (`768` LOC), `server/Main.server.luau`, `server/PlayerDataService.luau` | Eligible Admins spawn with `DevFruit_Shinmei` / `DevPathway_SkyCrown` @ Rank `0` (or preserve chosen public Herb/Pathway), `600` mastery, Rank V `*` awakenings; strips tampered IDs from non-admins | `SIMULATED_PASS` | `19/19` suites (`#369`) |
| `D07-F07` | IP Clean-Room & Zero Legacy Branching-Graph Compliance | `tests/ip_cleanroom_audit.py`, `tests/sandbox_runtime_audit.py` | `271` checked display names (`113` Herbs + `158` Titles); `0` trademark/reduplication hits; `0` non-guardrail branching-node-graph hits | `SIMULATED_PASS` | `s4_ui_perf_static.json` (`S4-F09`: `21/21`, `IP=20/20`) |
| `D07-F08` | Monetization (`DeveloperProduct` / `GamePass` IDs) | `server/EconomyAndShopService.luau` | `ProcessReceipt` handler exists; `0` nonzero `devProductId` literals in `roblox/src/` | `MISSING` | Verified via repo scan (`nonzero devProductId literals: 0`) |
| `D07-F09` | Build Pipeline, `luau-lsp 1.71.0`, `selene`, `stylua` & `19/19` Suites | `default.project.json`, `dev.project.json`, `sea{1,2,3}.project.json`, `roblox/tests/run_all_tests.py` | `5/5` `.rbxl` builds; `luau-lsp` `0` V2 errors; `selene` `0/0`; `stylua` `rc=0`; `0` files `>= 1,200` LOC; `19/19` suites (`headless_check.py` `ok: true`) | `SIMULATED_PASS` | `#369` |
| `D07-F10` | `rokit.toml` Toolchain & Dual-Sync Asset Tooling | `roblox/rokit.toml`, `roblox/asphalt.toml` (`39` LOC), `roblox/scripts/sync_assets_dual.py` | `7 / 11` pinned binaries installed (`rojo`, `luau-lsp`, `selene`, `stylua`, `lune`, `asphalt 2.0.2`, `rbxoc 0.8.0`); `asphalt.toml` `[inputs.ui]` + non-clobbering `asphalt_*` basenames; `--cloud-dry-run` `ok: true`, `67` pending assets, `0` quota used | `PARTIAL_STUB` | `s4_ui_perf_static.json` (`S4-F08`: `10/16`, `LOW` finding): missing `rokit`, `wally`, `wally-package-types`, `rocale-cli`, `jest-roblox-cli`, `bedrock`; `roblox/.env` absent |
| `D07-F11` | `OCALE` Staging Soak & Live `RobloxStudio` QA | `roblox/scripts/headless_ocale_soak.py`, `dev_tools/StudioSoakVisualChecks.luau` | `--dry-run` `rc=0`, `credentials_configured: false`; `0` live `OCALE` runs; `0` live Studio GPU captures | `MOCK_ONLY_LIMIT` | `s4_ui_perf_static.json` (`S4-F10`: `1/1`, `MED` finding); `#369` |

---

## 5. Open Cloud / Hardware Verification Pending List

The following items were **not** executed on the headless Linux VM and remain open before production release:

1. **Open Cloud Asset Uploads (`67` pending via `asphalt 2.0.2` / `sync_assets_dual.py`, `asphalt_*` output basenames)**
   - `8` local CC0 `.wav` sprite sheets (`64` cues in `roblox/assets/audio/`) -> `GeneratedAssets/asphalt_audio.luau`.
   - `49` local `.rbxmx` animation clips (`28` R15 + `21` Beast morphs in `roblox/assets/animations/`) -> `GeneratedAssets/asphalt_animations.luau`.
   - `5` local `512×512` PBR trim-sheet PNG maps (`roblox/assets/pbr/`) -> `GeneratedAssets/asphalt_pbr.luau`.
   - `5` local UI PNG atlases / 9-slice frames (`roblox/assets/ui/`) -> `GeneratedAssets/asphalt_ui.luau`.
2. **Live `OCALE` Staging DataModel Execution (`rbxoc 0.8.0`)**
   - Provision `RBXOC_API_KEY` (or `ROBLOX_API_KEY`), `STAGING_UNIVERSE_ID`, and `STAGING_PLACE_ID` to execute `roblox/scripts/headless_ocale_soak.py` against a live staging DataModel.
3. **Live `RobloxStudio` GPU & Device Emulator Soak**
   - Open `roblox/build/dev.rbxl` (`DevTestingMode = true`) and run `StudioSoakRunner.server.luau` (incl. `StudioSoakVisualChecks.luau`) across `TargetSeaId = 1, 2, 3` and `800×360` Device Emulator. Inspect `RuntimeFilmicLut`, the `7` residual `LightEmission`/`Brightness` lines, `FrozenMeshArchetypeCache` meshes, and `CombatAnimGraphBuilder` playback.
4. **Production IDs & RBAC**
   - Populate `GROUP_ID` and `LEAD_DEV_USER_IDS` / `ROLE_BY_USER_ID` in `roblox/src/server/AdminWhitelist.luau`.
   - Publish and configure `Sea1PlaceId`, `Sea2PlaceId`, and `Sea3PlaceId` Workspace attributes.
   - Create and configure nonzero `devProductId` values for `EconomyAndShopService.ProcessReceipt`.
5. **Physical Controller Hardware Testing**
   - Validate `EasyGamepadController`, `EasyGamepadUINavigator`, `GamepadSmartAssist`, and `NavalTurretHUD` on physical Xbox and DualSense hardware.
