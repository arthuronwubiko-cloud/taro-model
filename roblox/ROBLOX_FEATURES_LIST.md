# Taros (`roblox/`) Engineering Feature Inventory

Neutral, opinion-free engineering catalog compiled from live disk inspection, build outputs, `run_all_tests.py`, board receipts `#114` (`vision-omni-judge`) and `#123` (`verifier-full-gates`), visual benchmark manifests (`roblox/reports/*`), and adversarial sandbox outputs (`roblox/tests/hackathon_sandbox/results/s1..s4.json`).

Scope is strictly `roblox/`. No production source files, dev-tool files, or test scripts were modified.

---

## 1. Live Disk Metrics & Gate Baseline

| Metric | Measured Value | Source |
| :--- | :--- | :--- |
| Total `.luau` (`src/` + `dev_tools/`) | `207` files / `97,763` LOC | Live disk scan, `#123` |
| `roblox/src/` | `203` files / `95,531` LOC | Live disk scan, `#123` |
| `src/` subtree split | `client=48 / 23,347`, `replicatedFirst=1 / 475`, `server=72 / 35,766`, `shared=82 / 35,943` | Live disk scan |
| `roblox/dev_tools/` | `4` files / `2,232` LOC (`StudioAutoCaptureRig`, `StudioSoakHUD`, `StudioSoakRunner`, `StudioSoakVisualChecks`) | Live disk scan, `#123` |
| `roblox/tests/` | `39` files / `43,519` LOC (`16` `.luau` / `22,982` LOC; `23` `.py` / `20,537` LOC) | Live disk scan |
| `--!strict` coverage | `207 / 207` (`100%`) | Live disk scan |
| Files `>= 1,200` LOC | `0` (max: `CombatStyleRegistry.luau` at `1,157` LOC) | Live disk scan, `#123` |
| `require` graph | `621 / 621` resolved, `0` circular cycles | `#123` |
| Built `.rbxl` artifacts | `5 / 5` (`default.rbxl` `1,372,432` B; `dev.rbxl` `1,404,693` B; `sea1.rbxl` `1,372,510` B; `sea2.rbxl` `1,372,510` B; `sea3.rbxl` `1,372,510` B; `0.47s`, `RC=0`) | `roblox/build/`, `#123` |
| `stylua` | `rc=0` | `#123` |
| `luau-lsp@1.71.0` (`LuauSolverV2`) | `839` `TypeError:` lines across `src/` + `dev_tools/` (`Main.server.luau` = `0`, `Remotes.luau` = `0`) | `#123` |
| `selene` | Skipped on Intel macOS (`Bad CPU type in executable (os error 86)` — `arm64`-only binary) | `#123` |
| Static invariants (`src/` + `dev_tools/`) | `0` `Neon`, `0` `Color3.fromRGB > 217`, `0` legacy `Sound`, `0` `InvokeClient`, `0` branching progression graph terms in `src/` | `#123` |
| `StyleSheet` consumer purity | `0 / 46` consumer files leak inline styles outside `else` (`else` fallbacks: `78`) | `s4_ui_perf_static.py`, `#123` |
| Cloud dry-runs (`0` quota) | `sync_assets_dual.py --dry-run --json` `RC=0` (`62` candidates: `8` wav / `49` rbxmx / `5` png); `headless_ocale_soak.py --dry-run` `RC=0` (`credentials_configured: false`, `21,429` B) | `#123` |
| `run_all_tests.py` | `13 / 18` PASS (`97.1s`); `5 / 18` harness/env mismatches (`#3` `47/49`, `#4` `158/159`, `#5` missing `IslandCoordinateAtlas` in VM bundler, `#9` `19/20`, `#16` `18/19` under `python3.12`) | `#123` |
| Standalone Omni test | `test_definitive_omni_craft.py`: `26 / 26` PASS (`RC=0`) | `#123` |
| Adversarial sandboxes (`RC=0` all 4) | `s1` `14/16` (`0F/0H/1M`); `s2` `54/54` (`0F/2H/0M/1L`); `s3` (`0F/11H/8M/7L`); `s4` `6` `SIMULATED_PASS` / `2` FAIL / `1` `PARTIAL_STUB` / `1` `MOCK_ONLY_LIMIT` (`0F/2H/1M/1L`) | `#123`, `results/s1..s4.json` |
| Remotes declared | `50` Reliable + `4` Unreliable (`TurretAimUnreliable`, `LagCompUnreliable`, `CooldownSyncUnreliable`, `VfxPulseUnreliable`) | `Remotes.luau`, `s3`/`s4` |
| Unreliable chunk framing | `<= 900` B per chunk across all `4` unreliable channels | `BinaryPacketCodec.luau` |
| Local CC0 audio sheets | `8` `.wav` sprite sheets (`64` cues, `0` uploaded `rbxassetid://`); legacy fallback: `9` unique `rbxassetid://` IDs across `64` cues (`85.9%` reuse) | `assets/audio/`, `s4_ui_perf_static.json` |
| Local `.rbxmx` animation clips | `49` (`28` R15 + `21` Beast morphs); `0` uploaded `rbxassetid://` | `assets/animations/`, `s2_combat_powers.json` |
| Local PBR trim-sheet maps | `5` PNG maps (`albedo`, `ao`, `metalness`, `normal`, `roughness`) + `trim_sheet_manifest.json`; `0` uploaded `rbxassetid://` | `assets/pbr/`, `GeneratedAssets/pbr.luau` |
| Local UI PNG assets | `5` PNGs incl. `atlas_herbs.png` (`384×320` RGBA, `114` tiles); `0` uploaded `rbxassetid://` | `assets/ui/`, `#114` |
| `OCALE` staging DataModel | Not executed (`credentials_configured: false`) | `#123` |
| Live `RobloxStudio` execution | Not executed on this host | `#114`, `#123` |

---

## 2. Visual Benchmark Receipts (`690 / 690` PNGs)

Backend: Python/Pillow 3D software proxy (`blender` CLI absent). All `690` frames are non-blank with `max_sRGB = 209 <= 217`. Reference metadata recorded in `roblox/tests/visual_bench/refs/manifest.json` (`imageCached: false`, `metadata_only_no_binary_scrape`).

| Pillar | Frame Count | Contact Sheets / Atlas | Manifest / Dossier | Tag |
| :--- | ---: | :--- | :--- | :--- |
| Islands (`63` × `3` angles) | `189 / 189` | `3 / 3`: `roblox/reports/islands/contact_sheet_sea{1,2,3}.png` | `roblox/reports/islands/islands_manifest.json`, `roblox/ENVIRONMENT_VISUAL_RATING.md` | `HEADLESS_3D_RENDERED` |
| Fruits / Spirit Herb Pods (`114` × `3` angles) | `342 / 342` | `4 / 4`: `roblox/reports/fruits/contact_sheet_{common_uncommon,rare,legendary,mythical}.png` + `roblox/assets/ui/atlas_herbs.png` (`384×320` RGBA, `114` tiles) | `roblox/reports/fruits/fruits_manifest.json`, `roblox/FRUIT_VISUAL_RATING.md` | `HEADLESS_3D_RENDERED` |
| Combat VFX (`32` suites × `3` angles) | `96 / 96` | `2 / 2`: `roblox/reports/effects/contact_sheet_vfx_{01_16,17_32}.png` | `roblox/reports/effects/vfx_suites_manifest.json`, `roblox/EFFECTS_VISUAL_RATING.md` | `HEADLESS_3D_RENDERED` |
| Beast Transformations (`21` morphs × `3` angles) | `63 / 63` | `4 / 4`: `roblox/reports/transformations/contact_sheet_{colossal,serpentine,digitigrade,raptor}.png` | `roblox/reports/transformations/transformations_manifest.json`, `roblox/TRANSFORMATION_VISUAL_RATING.md` | `HEADLESS_3D_RENDERED` |
| **Total** | **`690 / 690`** | **`13 / 13` sheets + `atlas_herbs.png`** | **4 manifests + 4 dossiers** | **`HEADLESS_3D_RENDERED`** |

Proxy limitations logged in manifests/dossiers:
- Islands: Sea 2/3 manifest IDs use generic `sea2_island_28..46` / `sea3_island_47..63` labels.
- Fruits: proxy cycles `4` base silhouette templates (`idx % 4`); slot `#114` labeled `spirit_herb_114`.
- VFX: proxy draws uniform outer/inner hitbox rings (`6.2..6.8` / `3.1..3.6`).
- Transformations: intra-family crests reuse family blockouts; serpentine coil segments are separated in proxy geometry.

---

## 3. Status Tag Definitions

| Tag | Definition |
| :--- | :--- |
| `SIMULATED_PASS` | Verified in headless Luau/Python tests or static/runtime audits without a failing assertion for the primary contract. Open secondary defects are listed inline. |
| `HEADLESS_3D_RENDERED` | Exported and rendered via the Python/Pillow 3D software proxy backend with non-blank PNG outputs verified on disk. Not captured in native Roblox Studio GPU rendering. |
| `OCALE_VERIFIED` | Executed and verified on a live Roblox Open Cloud Luau Execution (`OCALE`) staging DataModel. (`0` subsystems currently carry this tag.) |
| `STUDIO_VERIFIED` | Executed and verified in native Roblox Studio with live GPU rendering / physics. (`0` subsystems currently carry this tag.) |
| `PARTIAL_STUB` | Implemented structurally, but missing part of the target pipeline, cloud IDs, runtime wiring, or containing a known contract failure recorded in `s1..s4.json`. |
| `MOCK_ONLY_LIMIT` | Headless fallback executes, but live behavior is gated by absent credentials, hardware, or template count. |
| `MISSING` | Required production identifiers or assets are not populated (`0` nonzero literals). |

---

## 4. Feature Status Summary by Domain

| Domain | Total | `SIMULATED_PASS` | `HEADLESS_3D_RENDERED` | `OCALE_VERIFIED` | `STUDIO_VERIFIED` | `PARTIAL_STUB` | `MOCK_ONLY_LIMIT` | `MISSING` |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1. World Geography, Islands, Dressing & Clock | 10 | 7 | 1 | 0 | 0 | 2 | 0 | 0 |
| 2. Naval Fleet, Ocean Physics & Maritime | 7 | 5 | 0 | 0 | 0 | 2 | 0 | 0 |
| 3. Combat Frame Data, Spatial Dispatch & AI | 8 | 6 | 1 | 0 | 0 | 0 | 1 | 0 |
| 4. Powers, Content Catalogs & Registries | 8 | 4 | 1 | 0 | 0 | 3 | 0 | 0 |
| 5. 3D Geometry, Rigging, Animation & Beasts | 5 | 3 | 1 | 0 | 0 | 1 | 0 | 0 |
| 6. Rendering, Lighting, Camera, PBR & Audio | 7 | 4 | 0 | 0 | 0 | 3 | 0 | 0 |
| 7. UI/UX, StyleSheet, Accessibility & Gamepad | 8 | 7 | 0 | 0 | 0 | 1 | 0 | 0 |
| 8. Economy, Progression, Alchemy, Foundry & Social | 8 | 5 | 0 | 0 | 0 | 3 | 0 | 0 |
| 9. Networking, Persistence, Security & RBAC | 8 | 5 | 0 | 0 | 0 | 2 | 0 | 1 |
| 10. Build Pipeline, Tooling, Gates & Cloud QA | 7 | 4 | 0 | 0 | 0 | 2 | 1 | 0 |
| **TOTAL** | **76** | **50** | **4** | **0** | **0** | **19** | **2** | **1** |

---

## 5. Detailed Feature Inventory by Domain

### Domain 1 — World Geography, Islands, Dressing & Atmospheric Clock

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D01-F01` | 63-Island Coordinate Atlas & `5x` Scaling | `shared/IslandCoordinateAtlas.luau`, `shared/Islands.luau` | `63` islands (`S1=27`, `S2=19`, `S3=17`); `ISLAND_SIZE_MULTIPLIER = 5`; min edge gap `3,499.8` st; `SEABED_SKIRT_DEPTH = 85`; `PIER_DECK_Y = 6.5`; `189/189` PNGs + `3` contact sheets | `HEADLESS_3D_RENDERED` | Suite #10 (`44/44`); `s1` (`S1-F01`: `5/5`); `#114`; `#123` |
| `D01-F02` | `WorldBuilder` Hydration, `-85` st Skirts & 20 Landmarks | `server/WorldBuilder.luau`, `server/IslandSpawnService.luau`, `server/World/IslandLandmarksBuilder.luau` | `21` permanent islands built, `20` hero landmarks, `19` skirts (`+2` `FloatingArchipelago` skipped), `0` `Neon` | `PARTIAL_STUB` | Suite #8 (`21/21`); `s1` (`S1-F03`: `4/4`); Phenomena `#21–#26` built post-`hydrateWorld()` (`0/6` skirts); `TargetSeaId=2` builds Sea 1 islands |
| `D01-F03` | 3-Tier Bridson Poisson Density & Patrol Routes | `shared/IslandPoissonPlanner.luau` | `MASK_CELL_SIZE = 4.0` st; `35%` exclusions / `65%` dressed; Tier-1 `r = 36.0` st (cap `220`/isl); Tier-2 `3.2`/anchor (`35%` server / `65%` client); Tier-3 `7.5`/anchor; `NPC_HALO_RADIUS = 14.0` st; `MIN_PIER_CLEARANCE = 45.0` st; `BRIDSON_K = 24`; `24` routes | `SIMULATED_PASS` | Suite #17 (`8/8`); `#123` |
| `D01-F04` | 3-Zone Shoreline Swash, Plinths & Scree Aprons | `server/World/ShorelineSwashBuilder.luau` | Wet `Y <= +1.4` (`-28%` albedo, Rough `0.36`); Moist `+1.4 < Y <= +2.8` (`-14%`, Rough `0.52`); Dry `Y > +2.8` (Rough `0.78`); plinth `4.0–8.0` st; scree `10` talus + `14` apron parts | `SIMULATED_PASS` | Suite #17 (`8/8`); `0` `Neon` / `RGB <= 217` (`#123`) |
| `D01-F05` | `#11` Stone Turtle Spline & Welded NPC | `server/WorldBuilder.luau`, `server/NpcRigBuilder.luau`, `server/Main.server.luau` | `1,000`-tick welded offset drift `0.000000` st; Y range `[5.10, 6.30]` | `SIMULATED_PASS` | `s1` (`S1-F04`: `2/2`); note: `origin=qPos` (`Y=2.5` vs standing HRP `Y=5.50`) |
| `D01-F06` | `#16` Skyfall Trench Waterfall Climb | `shared/GerstnerWaveField.luau`, `server/BoatService.luau`, `server/IslandSpawnService.luau` | Boat climb pitch `68°->50°` (`tanY=0.963`, `74.4°`); player `TrussPart` `90°`; `AlignOrientation` exit reset | `SIMULATED_PASS` | `s1` (`S1-F05`: `2/2`) |
| `D01-F07` | `SpawnStreamGuard` Timeout & Fallback | `server/SpawnStreamGuard.luau` | `40`-miss / `3.0s` unanchor timeout; fallback pad destroys at `10s` | `SIMULATED_PASS` | `s1` (`S1-F06`: `4/4`); note: `+24Y` raycast hits overhead roofs (`spawnedY=31.5` vs `10.0`) |
| `D01-F08` | 20-Day Phenomena Clock & Evacuation | `server/PhenomenaClockService.luau`, `server/Main.server.luau` | `CYCLE_DAYS = 20` (`800` min / `13h 20m`); per 100 cycles: `floating_market=20`, `sunken_graveyard=5`, `boiling_salt_flats=5`, `sunken_sea_ribs=5`, `northern_ice_ribbon=5`, `grand_clock_isle=2`, Full Moon `12/100` | `SIMULATED_PASS` | `s1` (`S1-F08`: `6/6`); notes: `releaseBoatConstraintsAndWelds` removes `BuoyancyAlign` without removing boat; `ClockSync` key mismatch |
| `D01-F09` | Wild Herb Trees | `server/WildHerbTreeService.luau` | `3` spawns/day; `1,200s` despawn timer; `300` virtual spawns (`100` days), `0` leaked slots | `SIMULATED_PASS` | `s1` (`S1-F09`: `1/1`) |
| `D01-F10` | Starter-Island Sea Map Boards | `server/SeaMapBoardService.luau`, `client/StarterSeaMapBoardController.client.luau` | Viewer levels `1–4,000`; dolly cancel, arrival auto-clear, zero teleports | `PARTIAL_STUB` | `s1` (`S1-F10`: `8/9`, `map_board_6_defs` in `#123`): `ClockSync` radar at Day `0`, cross-sea `PinWaypoint` allowed, `setFlashpoint` accepts `NaN` |

### Domain 2 — Naval Fleet, Ocean Physics & Maritime Systems

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D02-F01` | `PIER_DECK_Y` vs `GerstnerWaveField` / `WaveMath` | `shared/GerstnerWaveField.luau`, `shared/WaveMath.luau`, `shared/SeaWeatherConfig.luau` | `PIER_DECK_Y = 6.5`; `2.05x` Maelstrom dock peaks `-3.11` / `-3.61`; open-sea `4.0` peak `+3.48`; open-sea `2.05x` peak `-0.17` vs `evacRaftY = -1.50` | `PARTIAL_STUB` | `s1` (`S1-F02`: `2/3`, `1 MED`, `phenom_raft_dry_at_maelstrom_205` in `#123`): evac raft below Maelstrom crests |
| `D02-F02` | 14 Vessels, 7 Turrets, 3 Free Ammo Modes | `shared/NavalVesselRegistry.luau`, `shared/ProceduralShipBuilder.luau`, `server/BoatService.luau`, `server/BoatBuilder.luau` | `14` hulls (`5` unarmed + `9` armed; `9/3/2` seas); `7` guns; `3` free ammo modes; `+25%` gunner haste | `SIMULATED_PASS` | Suite #6 (`w5_naval_social_sandbox` PASS, `#123`); `s1` (`S1-F11`: `8/8`) |
| `D02-F03` | Harbor Cargo, Contraband Heat (`0–100`) & 12 Riddle Scrolls | `shared/NavalCargoAndModsConfig.luau`, `server/NavalCargoAndScrollService.luau`, `server/SeaDangerService.luau` | `MAX_CONTRABAND_HEAT = 100` (`-15` on delivery, `+10` storm salvage); crates `250 / 650 / 1,200 / 2,400 V|`, `ClockworkContraband = 1,100 V|`, HP `120 / 100 / 85 / 75`, max hop `2.6x–3.0x`; `12` Riddle Scrolls | `SIMULATED_PASS` | `s1` (`S1-F12`: `7/7`); notes: `CollectWreckage` currency exploit, zero-distance Buy/Deliver, `3/4` ship mod deltas unused |
| `D02-F04` | Sea Danger Bands `0–6` & Weather Cells | `server/SeaDangerService.luau`, `shared/QuickBvhZone.luau`, `shared/SeaWeatherConfig.luau` | Bands `B0–B6`; Band `1` edge `900` st; vortex cell `760` st, core `35–65` st, outer `160–240` st; `MAX_WRECKAGE_BUOYS = 8`, TTL `180s`; `0` sea monsters | `SIMULATED_PASS` | `s1` (`S1-F13`: `4/4`); note: `BuoyId` attribute `nil` on spawned buoys |
| `D02-F05` | Deckhand Hull Patching | `server/BoatService.luau` | Cooldown `2.5s`, range `48` st, `5`-kit cap | `SIMULATED_PASS` | `s1` (`S1-F14`: `3/3`); notes: `claimTimberPatchKit` lacks Boat Dealer check; `deckhandPatchPlank` allows `Health=0` |
| `D02-F06` | Harbor Grapple | `shared/HarborGrappleConfig.luau`, `server/GrappleService.luau`, `client/GrappleController.luau` | Price `100 V|`, Slot `[3]`; client range `240` st (`serverMaxRange = 245` st); CDs `1.2s` / `4.0s` / `7.5s` (`antiAirYankRange = 110` st) | `SIMULATED_PASS` | `s2` (`s2-registries-grapple-setpieces-pods`: `17/17`) |
| `D02-F07` | Cross-Sea Teleport Router (`SeaRouterService`) | `server/SeaRouterService.luau`, `shared/ProfileSchema.luau` | Sea 1 `Lv 1–1,850` (Rank `<=7`, Mast `180`); Sea 2 `Lv 1,850–3,250` (Rank `<=4`, Mast `450`, Boss `#20`); Sea 3 `Lv 3,250–4,650` (Rank `<=1`, Mast `600`) | `PARTIAL_STUB` | `s3` `HIGH` (`SeaRouterService.luau:257-278`): lock released before `TeleportAsync`; `Sea1/2/3PlaceId` Workspace attributes unset |

### Domain 3 — Combat Frame Data, Spatial Dispatch & AI Tactics

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D03-F01` | Frame-Data M1, Parry, Dodge & `Q`-Evade Breaker | `server/CombatService.luau`, `server/CombatDamagePipeline.luau`, `server/MeleeDepthService.luau`, `shared/CombatConfig.luau` | `COMBO_HITS = 5`; Parry `[R]` active `0.28s`, whiff `0.42s`, CD `2.8s` (reset `0.85s`), reflect `0.65`, stagger `1.8s`; Guard Break `1.4s`; Dodge i-frame `0.42s`, CD `0.95s`, stamina `22`, speed `52`, dur `0.24s`; `Q_EVADE_BREAKER_COOLDOWN_SEC = 35.0` (disabled in safe zones/cutscenes); `INSTINCT_WALL_SHIMMER_RANGE = 180` | `SIMULATED_PASS` | `s2` (`s2-combat-frame-data`: `22/22`); `s2` `LOW`: `50/113` herbs declare `comboHits ~= 5` |
| `D03-F02` | `SkillPhaseExecutor` (`P01–P16`) & `SkillPhaseSpatialDispatch` | `shared/SkillPhaseExecutor.luau`, `server/SkillPhaseSpatialDispatch.luau` | `16` primitives (`P01–P16`); `996` moves (`180` Pathway + `78` Weapon + `678` Herb + `60` Style); `SPATIAL_VFX_RADIUS = 220`; `4` `StatusTagLedger` reactions (`Shatter`, `Ignition`, `Foresight-Drain`, `Posture-Tax`) | `SIMULATED_PASS` | `test_definitive_omni_craft.py` (`26/26`); Suite #17 (`8/8`); `#123` |
| `D03-F03` | Post-Use Cooldowns, Anti-Swap & Suppression | `server/AbilityCooldownService.luau`, `shared/CooldownConfig.luau`, `shared/CooldownCalculator.luau`, `server/PresenceSuppressionService.luau` | `INTERRUPT_GRACE_MAX_SEC = 1.5` (`0.25` frac); `MIN_COOLDOWN_FLOOR_RATIO = 0.55`; `GLOBAL_CDR_CAP = 0.28`; `MAX_FLAT_REDUCTION_SEC = 3.0`; `MAX_SUPPRESSION_CD_PENALTY = 0.25`; `MAX_IN_USE_LOCK_SEC = 12.0`; `LOCK_TICK_DEBOUNCE_SEC = 0.35`; `135`-st Presence Suppression | `SIMULATED_PASS` | Suite #2 (`79/79`, `#123`); `s2` (`s2-cooldowns-rbac`: `8/8`) |
| `D03-F04` | `LagCompService` Rewind Validation | `server/LagCompService.luau` | `200ms` / `250ms` rewind check | `SIMULATED_PASS` | `s2` (`s2-lagcomp-anim-ik`: `7/7`) |
| `D03-F05` | 2-Token `CrowdCombatDirector` & Frustum Gate | `server/CrowdCombatDirector.luau` | `maxTokens = 2` (`light=1`, `heavy=2`); `360ms` telegraph stagger; `100ms` anti-starvation queue; timeout `3.2s`; frustum `dot >= 0.38` within `55.0` st; off-screen `ThreatArcSync` `>= 450ms` early | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D03-F06` | 16-Slot `ContextSteeringSolver` | `shared/ContextSteeringSolver.luau` | `16` radial bins (`22.5°` step); rings `8.5` Melee / `15.5` Polearm / `34.0` Rifleman (band half-width `2.25`); `0.70 / 0.30` hysteresis; `--!native` | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D03-F07` | `ParallelWorkerPool` & Actor VMs | `server/ParallelWorkerPool.luau`, `server/ParallelActorTemplate/WorkerScript.server.luau` | Target `4–8` workers (`TarosParallelActors`, `TarosParallelPool_v1`); sync `--!native` fallback (`14` boats, `60` mobs); `WorkerScript` template count = `2` | `MOCK_ONLY_LIMIT` | `s1` (`S1-F15`: `1/1`); `parallelActive=false` until template count/check is updated |
| `D03-F08` | 32 Combat VFX Suites & Marquee Set-Pieces | `shared/Combat/CombatVfxMeshBuilder.luau`, `server/MarqueeSetPieceService.luau`, `server/HerbPodAndAwakeningService.luau` | `32` VFX suites (`96/96` PNGs + `2` contact sheets); `8` elemental families; `16` set-pieces; `18` Rank V awakening trials | `HEADLESS_3D_RENDERED` | `#114`; `s2` (`17/17`); `EFFECTS_VISUAL_RATING.md` |

### Domain 4 — Powers, Content Catalogs & Registries

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D04-F01` | Spirit Herb Pods (`114` Pods: `113` Public + `1` Dev) | `shared/Herbs/SpiritHerbRegistry.luau`, `shared/Herbs/SpiritHerbPodMeshBuilder.luau` | `114` pods (`108` playable + `5` Sea 2 previews + `1` Dev); `678` Z/X/C/V/F/G moves; `342/342` PNGs + `4` contact sheets + `atlas_herbs.png` (`384×320`, `114` tiles) | `HEADLESS_3D_RENDERED` | `#114`; `s2` (`power_diversity.spirit_herbs`); `0` dev leakage (`s3`) |
| `D04-F02` | Pathway Registry (`30` + `1` Dev) | `shared/Pathways/PathwayRegistry.luau`, `server/CombatService.luau` | `30` playable + `1` Dev (`DevPathway_SkyCrown`); `180` Z/X/C/V/F/G skills | `PARTIAL_STUB` | `s2` `HIGH` (`CombatService.luau:898-900,963-978,1022-1036`): legacy `CombatService` path uses `Z=32/X=46/C=60/V=78/F=24/G=115` |
| `D04-F03` | Weapons Catalog (`39` Weapons) | `shared/WeaponsCatalog.luau`, `shared/WeaponSkillSpecs.luau`, `server/CombatService.luau` | `29` melee (`66.4–413.1` DPS, `6.22x` ratio) + `10` guns (`8.5–55.2` DPS, `6.53x` ratio); `78` Z/X moves | `PARTIAL_STUB` | `s2` `HIGH` (`CombatService.luau:952-962,1022-1036`): legacy `CombatService` path uses shared `Z=32/X=46` |
| `D04-F04` | Combat Style Registry (`20` Styles) | `shared/CombatStyleRegistry.luau` | `20` styles, `60` Z/X/C moves (`1,157` LOC — largest file in repo); `6` declared archetypes | `SIMULATED_PASS` | `s2` (`power_diversity.combat_styles`); note: `CombatService.luau:1156` routes `AoEBurst` into `Projectile` branch |
| `D04-F05` | Races, Bound Relics, Special Items & Reagents | `shared/RaceRegistry.luau`, `shared/BoundRelicRegistry.luau` | `8` races; `12` Bound Relics (`4.35` mean kills, `24.1%` pity trigger); `7` special items; `15` reagent types | `SIMULATED_PASS` | `s3` (`itemsAndCaps`, `dropMonteCarlo10k`); `0` dev leakage |
| `D04-F06` | Boss Accessories & `EquipmentStatAggregator` | `shared/BossAccessoryRegistry.luau`, `shared/BossAccessoryRegistry_Sea23.luau`, `shared/EquipmentStatAggregator.luau` | `60` Boss Accessories (`S1=26`, `S2=17`, `S3=17`; hard pity `20`) + `11` legacy; `5,760` combos tested | `PARTIAL_STUB` | `s3` `HIGH` (`EquipmentStatAggregator.luau:253`): `66/205` effect instances (`36/70` keys) unmapped, incl. `13/13` `fruitDmg` vs `herbDmg` |
| `D04-F07` | Titles Vault (`158` Titles) | `shared/TitleRegistry.luau`, `shared/TitleRegistry_Part2.luau`, `server/TitleService.luau` | `158` contiguous titles (`155` public + `3` admin) | `SIMULATED_PASS` | `s3` (`titles`); open `MED`: global `dummyComboTotal` Title `#139`; `LOW`: transmutation counts toward Title `#149` |
| `D04-F08` | Quest Giver Atlas (`63` Givers, `273` Quests) | `shared/QuestGiverAtlas.luau`, `shared/QuestGiverAtlas_Sea23.luau`, `server/QuestService.luau` | `63` NPCs (`S1=27`, `S2=19`, `S3=17`), `273` quests; `63/63` define `CharacteristicGrade` (`0/63` define `ShardGrade`) | `SIMULATED_PASS` | `s3` (`quests`); open `HIGH` (`QuestService.luau:465-472`): proximity check skipped when `islIdx == nil` |

### Domain 5 — 3D Geometry, Rigging, Animation & Beast Morphs

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D05-F01` | `SdfDetailPrimitives` (SDF & QEM) | `shared/SdfDetailPrimitives.luau` | `v1` Surface Nets, `v2/v3` sharp-feature QEM (`MAX_QEM_TRIS = 800`), crease split `38.0°`; `512×512` 5-map trim UV | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`); `--!native` Luau |
| `D05-F02` | `FrozenMeshArchetypeCache` | `shared/FrozenMeshArchetypeCache.luau` | `59+` static archetypes; eager live / `StudioLazyBake` in Studio; destroys `EditableMesh` post-bake; `:Clone()` only | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D05-F03` | `JointAdapter` | `shared/JointAdapter.luau` | `CubicV2` normalization; `MARKER_END_MARGIN_SEC = 0.016s`; frozen `virtualTime` hit-stop; `MAX_LOOKAT_WEIGHT = 0.999`; `2.0s` constraint wait; `BreakJointsOnDeath = false` | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D05-F04` | `BeastRigBuilder` & `21` Beast Morphs | `server/BeastRigBuilder.luau`, `server/BeastRigGeometry.luau` | `4` families (`ColossalHumanoid` `9`, `SerpentineSpline` `4`, `DigitigradePredator` `4`, `WingedRaptor` `4`); `63/63` PNGs + `4` contact sheets | `HEADLESS_3D_RENDERED` | `#114`; `s2` (`7/7`); `TRANSFORMATION_VISUAL_RATING.md`; `21/21` share `4` clip IDs |
| `D05-F05` | Local `.rbxmx` Animation Pack vs Cloud IDs | `shared/GeneratedAssets/animations.luau`, `shared/AnimationRegistry.luau`, `client/AnimationController.luau` | `49` local `.rbxmx` files (`28` R15 + `21` Beast morphs) via `rbxasset://taros_animations/` | `PARTIAL_STUB` | `s2` (`asset_reality`): `0/28` R15 & `0/21` unique Beast `rbxassetid://` published |

### Domain 6 — Rendering, Lighting, Camera, PBR & Audio

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D06-F01` | `LightingCalibrationController` & `RuntimeFilmicLut` | `client/LightingCalibrationController.client.luau`, `client/Lighting/RuntimeFilmicLut.luau`, `default.project.json` | `5` presets (`day`, `dusk`, `night`, `storm`, `cave`); Oklab blend; `Brightness = 1.75`, `Exposure = -0.12`, `Bloom Threshold = 2.40`, `Intensity = 0.18`, `Size = 16`, `AO = 0.65`, outdoor spec `0.55` / indoor `0.18` | `PARTIAL_STUB` | `s4` (`S4-F06`: `3/4`, `MED`): `0` `Neon` / `RGB <= 217`; `7` residual `LightEmission > 0` / `Brightness > 1.0` lines unverified in native Studio |
| `D06-F02` | `InteriorLightBlockerBuilder` | `server/World/InteriorLightBlockerBuilder.luau` | Walls `>= 6.5–7.0` st thick; dogleg corridor `>= 12.0` st; offset lights `Range <= 20`, `Brightness <= 1.15`; `TarosIndoorZone` -> `0.18` spec | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D06-F03` | `PbrMaterialInit` & `512×512` 5-Map Trim Sheet | `client/PbrMaterialInit.client.luau`, `shared/PbrPalette.luau`, `shared/GeneratedAssets/pbr.luau` | `5` local PNGs (`trim_{albedo,ao,metalness,normal,roughness}.png`); `EmissiveStrength` clamped `0..0.25` | `PARTIAL_STUB` | `GeneratedAssets/pbr.luau`: `5` `rbxasset://` entries, `0/5` uploaded `rbxassetid://` |
| `D06-F04` | `CombatCameraController` | `client/CombatCameraController.client.luau` | `PreRender`-only; `k=10.0` combat / `5.5` explore / `7.0` boom recover; pitch `5..80°`; shoulder `+1.65` st; boom `14.0 -> 26.6–29.0` st; FOV `72 / 78 / 82°`; teleport break `> 45` st | `SIMULATED_PASS` | Suite #17 (`8/8`, `#123`) |
| `D06-F05` | `ViewportCraterStencil` & `VfxParticlePools` | `client/ViewportCraterStencil.luau`, `client/VfxParticlePools.luau` | `ViewportCraterStencil` `386` LOC; `10` `BulkMoveTo` call sites | `SIMULATED_PASS` | `s4` (`perf_primitives`) |
| `D06-F06` | `SpatialAudioPool` (Audio API Ring) | `client/SpatialAudioPool.luau` | `SLOT_COUNT = 24`; `AudioPlayer -> Wire -> AudioEqualizer -> Wire -> AudioEmitter`; `1` shared `TarosIndoorReverbBus`; `Lowpass12dB` (`500Hz` / `22,000Hz`); `0` legacy `Sound` | `SIMULATED_PASS` | `s4` (`legacy_instance_new_sound_in_src = []`); `#123` |
| `D06-F07` | `AudioCatalog` (`64` Cues) & CC0 `.wav` Sheets | `shared/AudioCatalog.luau`, `shared/GeneratedAssets/audio.luau` | `8` local `.wav` sheets (`64` cues, `0` vocals, `0` uploaded `rbxassetid://`); legacy fallback: `9` IDs across `64` cues (`85.9%` reuse, `103` layer refs) | `PARTIAL_STUB` | `s4` (`S4-F05`: `HIGH`, `9` unique audio IDs / `64` cues, `#123`) |

### Domain 7 — UI/UX, StyleSheet, Accessibility & Input/Gamepad

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D07-F01` | `TarosStyleSheet` (`46 / 46` Consumer Purity) | `client/TarosStyleSheet.luau`, `client/TarosStyleRuleDefs.luau` | 3-sheet `StyleDerive` hierarchy; `StyleQuery` rules; `2` themes (incl. `HighContrastPvP`, `118` rules); `0 / 46` leaks outside `else` (`78` `else` fallbacks) | `SIMULATED_PASS` | `s4_ui_perf_static.py` (`#123`) |
| `D07-F02` | `ThreatArcHUDController` | `client/ThreatArcHUDController.client.luau` | `RETICLE_RADIUS_PX = 140` (root `328×328`); consumes `ThreatArcSync` | `SIMULATED_PASS` | `s3` remote list; Suite #17 (`8/8`) |
| `D07-F03` | Core HUD & `28` UI Surfaces (`T01–T28`) | `client/HudAndMenus.luau`, `client/Tabs/*.luau` (`11` tabs) | `28` surfaces (`T01–T28`); `667/667` layout assertions on mock engine | `SIMULATED_PASS` | `s4` (`S4-F01`: `667/667`) |
| `D07-F04` | Multi-Viewport & Scale Matrix | `client/Tabs/PathwayRankTabUI.luau`, `client/WorldPulseWidget.luau`, `client/CombatRecapWidget.luau` | `3` viewports (`1920×1080`, `1024×768`, `800×360`) × `3` scales (`0.75`, `1.0`, `1.25`) = `9` cells; `0` overflows | `SIMULATED_PASS` | `s4` (`S4-F02`: `5/5`, `matrix_runs=9`, `overflow_hits=0`) |
| `D07-F05` | Local UI PNG Atlases & 9-Slice Frames | `shared/GeneratedAssets/ui_atlases.luau`, `roblox/assets/ui/` | `5` PNG files incl. `atlas_herbs.png` (`384×320`, `114` tiles); `6` `rbxasset://` entries | `PARTIAL_STUB` | `GeneratedAssets/ui_atlases.luau`: `0` uploaded `rbxassetid://` |
| `D07-F06` | Easy Gamepad / IAS & Naval Helm | `client/EasyGamepadController.luau`, `client/EasyGamepadUINavigator.luau`, `client/GamepadSmartAssist.luau`, `client/NavalTurretHUD.luau` | `5` flat `InputContext`s (`1000`, `2000`, `2200`, `3000`, `5000`); L3 cruise `0.0->1.0->0.5->0.0` | `SIMULATED_PASS` | Suite #1 (`40/40` + `17/17`, `#123`); physical Xbox/DualSense untested |
| `D07-F07` | `BootScreen` (`ReplicatedFirst`) | `replicatedFirst/BootScreen.client.luau` | `475` LOC; `PreloadAsync` timeout `4.5s`, batch size `12` | `SIMULATED_PASS` | `s4` (`S4-F07`) |
| `D07-F08` | `ThermalFpsGovernor`, `CooldownHUD`, `WorldPulse`, `CombatRecap` | `client/ThermalFpsGovernor.luau`, `client/CooldownHUDController.luau`, `client/WorldPulseWidget.luau`, `client/CombatRecapWidget.luau` | Dual-wedge cooldown sweeps; `4h` stock/weather pill; `4.0s` post-death breakdown pill | `SIMULATED_PASS` | `s4` (`T21`, `T23`, `T24`) |

### Domain 8 — Economy, Progression, Alchemy, Foundry & Social

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D08-F01` | Stats Allocation & Refund | `server/StatService.luau`, `shared/StatConfig.luau` | `9` pts/level; `statCap = 2,500`; `maxLevel = 4,650`; `maxSpendableStatPoints = 24,990`; refund `2,500 T` | `SIMULATED_PASS` | Suite #11 (`19/19`, `#123`); `s3` (`stats`); `LOW`: fractional `2.9` floors to `2` |
| `D08-F02` | 3-Sea Economy, `3-Tier` Promo Gates & `91.5M V|` Sinks | `server/EndgameVeritSinkService.luau`, `shared/FoundryScrollConfig.luau`, `server/EconomyAndShopService.luau`, `client/Tabs/CodesAndSettingsTabUI.luau` | `3-tier` starter promo gates: Tier 1 `Lv 1`, Tier 2 `Lv 55`, Tier 3 `Lv 350`; `ENDGAME_VERIT_SINKS` target `91,500,000 V|`; live sink exchanges `27,700,000 V|` (`950k`–`12M V|`); `10k` MC p50 `25.22M V|` unspent | `SIMULATED_PASS` | Suite #12 (`#123`); `s3` (`economy10k`); note: duplicate `VERITBOOST` / `VERITSBOOST` codes |
| `D08-F03` | Potion Alchemy, Rank Gates & `PotionDropResolver` | `server/PotionAlchemyService.luau`, `server/PotionDropResolver.luau`, `server/PathwayDivinerService.luau`, `server/EconomyAndShopService.luau` | Ranks `8->1` drop rates `22.5% -> 6.0%` (soft pity `4..12`, hard pity `6..18`); `3:1` transmutation `25 T`; Arcana fallback S1 `75–200` / S2 `250–450` / S3 `500–900 T` | `PARTIAL_STUB` | `s3` `3 HIGH`: (1) `ShardGrade` (`0/63`) vs `CharacteristicGrade` (`63/63`); (2) `mastery_scroll` tonic bypass; (3) `DemigodRitual` Rank 6/5/4 tonic bypass |
| `D08-F04` | Foundry Scrolls & Star-Tempering | `shared/FoundryScrollConfig.luau`, `server/EndgameVeritSinkService.luau` | `Iron-Press` `18,000 V|` (`2` contraband); `Aether` `65,000 V|` + `35 T` (`3` contraband, `10` Iron-Press req); `Sovereign-Seal` `185,000 V|` + `120 T` (`4` contraband); `+0..+5` Stars | `SIMULATED_PASS` | `s3` (`foundryScrolls`) |
| `D08-F05` | Black Market (`#21` Floating Market) Catalog | `server/EconomyAndShopService.luau`, `shared/BoundRelicRegistry.luau` | Open Days `0/5/10/15`; `tarot_bundle` `250,000 V|` -> `120 T` | `PARTIAL_STUB` | `s3` `HIGH` (`EconomyAndShopService.luau:566-567`): references missing IDs `relic_truth_monocle` / `relic_scribe_quill` |
| `D08-F06` | Safe-Zone Trading (`2PC WAL`) | `server/TradingService.luau`, `server/TradingWalCoordinator.luau` | `TarosTradeWal_v1` + uncached `TarosTradeEscrow_v1`; `STAGE2_LOCK_SECONDS = 5.0s` | `SIMULATED_PASS` | Suite #15 (`72/72`, `#123`); `s3` (`totalItemADuplicatedInDS=1`) |
| `D08-F07` | Sparring Rings, Build Presets (`3`) & Trial Citadels (`3`) | `server/SparringAndPresetsService.luau`, `server/Main.server.luau` | `3` Citadels (grades `C–S`, exit `25` st); `0` Aura/Mercy loss; `3` preset slots | `SIMULATED_PASS` | `s3` (`trialCitadels`, `sparringAndPresets`); open `HIGH` (`Main.server.luau:371-377`): duplicate `SparringAction` binding |
| `D08-F08` | Social Codex, Aura Bounty & Secret Orders | `server/SocialCodexService.luau` | `10M` Aura cap (`+7%` dmg / `+12%` def); `2.5M` floor `+0%`; pair quota `3` / `72h` | `PARTIAL_STUB` | `s3` `2 HIGH`: `filterOrderText` fails open on `TextService` error; `SetOrderColor` lacks `leaderUserId` check |

### Domain 9 — Networking, Persistence, Security & RBAC

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D09-F01` | Remotes Registry & `<= 900 B` Unreliable Chunks | `shared/Remotes.luau`, `shared/BinaryPacketCodec.luau` | `50` Reliable + `4` Unreliable; `CHANNEL_MAX_PACKETS_900B` (`<= 900 B`/chunk); `500`-packet flood test | `SIMULATED_PASS` | Suite #14 (`131/131`, `#123`); `s3` (`4_remote_and_binary_fuzz`) |
| `D09-F02` | `RemoteSanitizer` Input Validation | `shared/RemoteSanitizer.luau`, `server/BoatService.luau`, `server/Main.server.luau` | Rejects `NaN`/`Inf`, functions, deep/cyclic tables, spoofed Instances; string cap `64` | `SIMULATED_PASS` | Suite #14 (`131/131`, `#123`); `s3` `MED`: `Color3`/`CFrame` userdata lacks finiteness check |
| `D09-F03` | `PlayerDataPersistence` (`4s` Crash-Snapshot Fencing) | `server/PlayerDataService.luau`, `server/PlayerDataPersistence.luau` | `TarosCrashFence_v1`, `CRASH_FENCE_TTL_SEC = 4` (`crash_snapshot_fenced_4s`); `24s` parallel `BindToClose`; per-player save mutex; `60s` autosave | `PARTIAL_STUB` | Suite #15 (`72/72`, `#123`); `s3` notes on `EconomyAndShopService` `loadFailed` checks & `HealthChanged` full sync |
| `D09-F04` | `DisconnectGraceService` (`90s` PvE Grace) | `server/DisconnectGraceService.luau`, `server/PlayerDataService.luau` | `TarosDisconnectGrace_v1`, `GRACE_TTL_SEC = 90` | `SIMULATED_PASS` | `s3` (`disconnectGrace`); `LOW`: `unloadPlayer()` conflates PvE `combatTagUntil` with PvP |
| `D09-F05` | `AdminWhitelist` & `AdminRBACService` | `server/AdminWhitelist.luau`, `server/AdminRBACService.luau` | `OWNER_USER_IDS = { [3696431759] = true }`; `GROUP_ID = 0`; thresholds `255 / 240 / 200 / 150`; `STUDIO_LOCAL_OWNER_FALLBACK = true` | `PARTIAL_STUB` | `s3` (`MED`: `GROUP_ID` / `LEAD_DEV_USER_IDS` empty) |
| `D09-F06` | `ensureAdminFullMasteryAndEquip` (Q21 Spawn Loadout) | `server/DeveloperArsenalService.luau`, `server/Main.server.luau`, `server/PlayerDataService.luau` | Slot `[2]` `DevFruit_Shinmei` & Slot `[4]` `DevPathway_SkyCrown` @ Rank `0` (or chosen public @ Rank `1`), **`600` Mastery**, all Rank V `*` awakenings | `SIMULATED_PASS` | Suite #18 (`8/8`, `#123`) |
| `D09-F07` | IP Clean-Room Audit | `tests/ip_cleanroom_audit.py`, `tests/sandbox_runtime_audit.py` | `0` IP leaks across `203` `src/` files | `SIMULATED_PASS` | Suite #9 (`19/20`, only stale `203 vs 192` module count, `#123`) |
| `D09-F08` | Monetization (`DeveloperProduct` / `GamePass` IDs) | `server/EconomyAndShopService.luau` | `ProcessReceipt` handler exists (`lines 117–136`); `0` nonzero `devProductId` literals | `MISSING` | Static scan of `roblox/src/` |

### Domain 10 — Build Pipeline, Tooling, Static Gates & Cloud QA

| ID | Feature | Primary File(s) | Specs / Caps / Cooldowns / Prices | Status | Proof & Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `D10-F01` | Multi-Place Rojo Builds & `sourcemap.json` | `default.project.json`, `dev.project.json`, `sea{1,2,3}.project.json` | `5 / 5` `.rbxl` (`1.37–1.40 MB`, `0.47s`, `RC=0`) | `SIMULATED_PASS` | `build_all_places.py` (`#123`) |
| `D10-F02` | Size Cap, Require Graph & `--!strict` | `roblox/src/`, `roblox/dev_tools/` | `207 / 207` `--!strict`; `0` `>= 1,200` LOC (max `1,157`); `621/621` resolved requires / `0` cycles | `SIMULATED_PASS` | `headless_check.py --skip-tests` (`#123`) |
| `D10-F03` | `stylua` & `selene` Gates | `roblox/stylua.toml`, `roblox/selene.toml` | `stylua rc=0`; `selene` skipped on Intel macOS (`arm64` binary, `os error 86`) | `PARTIAL_STUB` | `#123` |
| `D10-F04` | `luau-lsp@1.71.0` (`LuauSolverV2`) | `roblox/sourcemap.json`, `roblox/.cache/types/globalTypes.d.luau` | `839` `TypeError:` lines (`Main.server.luau = 0`, `Remotes.luau = 0`) | `PARTIAL_STUB` | `#123` |
| `D10-F05` | Unified Test Harness & Sandboxes | `roblox/tests/run_all_tests.py`, `roblox/tests/hackathon_sandbox/` | `13/18` PASS (`97.1s`) + `5/18` harness/env mismatches; `test_definitive_omni_craft.py` `26/26` PASS; `s1..s4` `RC=0` | `SIMULATED_PASS` | `#123` |
| `D10-F06` | `test_wave4_forensic.py` & `python3.12` | `roblox/tests/test_wave4_forensic.py` | Default `python3` (`3.9.6`) lacks `tomllib`; under `python3.12`: `18/19` PASS | `SIMULATED_PASS` | `#123` (1 literal match in `DEFINITIVE_OMNI_EXECUTION_PLAN.md:125`) |
| `D10-F07` | `OCALE` Staging Soak & Studio Soak Runner | `roblox/scripts/headless_ocale_soak.py`, `dev_tools/StudioSoakRunner.server.luau` | Dry-run `RC=0` (`credentials_configured: false`, `21,429` B); `StudioAutoCaptureRig.luau` present | `MOCK_ONLY_LIMIT` | `#123` (`OCALE` & live Studio unexecuted) |

---

## 6. Unverified / Remaining Deployment Inputs

1. **Open Cloud `rbxassetid://` Uploads:** `8` `.wav` audio sheets (`64` cues), `49` `.rbxmx` animation clips (`28` R15 + `21` Beast morphs), `5` `512×512` PBR trim-sheet PNGs, `5` UI PNG atlases / 9-slice frames (`0` uploaded IDs populated in `GeneratedAssets/*.luau`).
2. **`OCALE` Staging Run:** Provision `RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID` and run `roblox/scripts/headless_ocale_soak.py`.
3. **Native Roblox Studio GPU Run:** Open `roblox/build/dev.rbxl`, run `StudioSoakRunner.server.luau` and `StudioAutoCaptureRig.luau` across `TargetSeaId = 1, 2, 3` and `800×360` viewport to capture GPU screenshots for all 4 visual pillars.
4. **Production Deployment IDs:** Populate `GROUP_ID` / `LEAD_DEV_USER_IDS` in `AdminWhitelist.luau`, `Sea1/2/3PlaceId` Workspace attributes for `SeaRouterService`, and nonzero `devProductId` literals in `EconomyAndShopService.luau`.
5. **Harness Updates (Non-Production):** Update hardcoded `192` -> `203` module count in `#3` `sandbox_runtime_audit.py` and `#9` `ip_cleanroom_audit.py`; add `DialogueService` to `_collect_server_handlers` in `#4` `sandbox_playtest_sim.py`; add `IslandCoordinateAtlas` to VM bundlers in `#4` and `#5`.
