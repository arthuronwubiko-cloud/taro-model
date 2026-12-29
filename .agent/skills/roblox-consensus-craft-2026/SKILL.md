---
name: roblox-consensus-craft-2026
description: Verified 2026 consensus craft architecture for Legends of the Taros (Roblox / Luau / Rojo). Covers 3-tier Bridson Poisson island dressing, 3-zone coastal swash, 3-sheet StyleDerive UI, peripheral threat arcs, 2-token CrowdCombatDirector with 16-slot ContextSteeringSolver on Rojo Actors, SkillPhaseExecutor 936-move spatial VM, SDF/QEM FrozenMeshArchetypeCache, Feb-2027 AJU JointAdapter, Rogue Realistic lighting and cave shells, PreRender combat camera, PlaybackRegion non-vocal spatial audio, Q21 admin auto-mastery, and 18-suite headless verification.
---
# Roblox Consensus Craft Architecture (2026 — Legends of the Taros)

> **Scope:** Applies strictly to `roblox/` (`Luau` / `Rojo` / Open Cloud v2). All modules remain `100%` `--!strict`, **`< 1,200` LOC**, zero circular `require`s, matte PBR (`RGB <= 217`, `0` `Enum.Material.Neon`), non-vocal spatial audio (`AudioPlayer -> Wire -> AudioEmitter`), `0` legacy `Instance.new("Sound")`, `0` `InvokeClient`, and **Humanoid-only hostiles**. Progression is strictly flat (`9 pts/lv` 10-Stat allocation up to `GLOBAL_MAX_LEVEL = 4,650`, `1–600` Tool Mastery, linear `Rank 9 -> 1` Sequence Potions, Foundry Temper Scrolls, and `18` Rank V `*` Awakening Trials).

---

## 1. Environment, Density & Coastal Craft

- **3-Tier Bridson Poisson Density (`IslandPoissonPlanner.luau`):** Reserves `35%` unobstructed combat/hub/map-board negative space and dresses `65%` perimeter (`~220` Tier-1 server anchors, `~640` Tier-2 meso props, `~2,556` client-only micro-props, Catmull-Rom curbs/railings/ropes, `WindShake` canopies, and `24` Humanoid-less `BulkMoveTo` harbor citizens). Dynamically scales with `ThermalFpsGovernor`.
- **Solid Ground & Plinths:** Cavity-free bedrock/terrain planes + modular `MeshPart` cliffs + `4–8`-stud flared building plinths + cliff-base boulder/scree aprons + `-85`-stud seabed skirts.
- **3-Zone Coastal Swash (`ShorelineSwashBuilder.luau`):** Wet (`Y <= +1.4`, `-28%` albedo, `R = 0.36`), Moist Swash (`+1.4..+2.8`, `-14%`, `R = 0.52`), Dry Matte (`> +2.8`, `R = 0.78`), closed-loop UV-scrolling matte `Beam` foam ribbon (`LightEmission = 0`), `0.22x` radial harbor Gerstner damping, and dynamic `getEvacRaftY()` evacuation rafts.
- **Multi-Sea Landmarks & LODs:** `Sea2LandmarksBuilder.luau` & `Sea3LandmarksBuilder.luau` + `6` dockside Sea Map Boards (`2` per Sea across Seas `1/2/3`); `Model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM` strictly on `1–3` macro Hero Landmarks per island.

## 2. UI, Input & Peripheral Combat Readability

- **3-Sheet `StyleDerive` (`TarosStyleSheet.luau`):** `CoreTokensSheet -> VictorianTarotGold / HighContrastPvP -> TarosDesignSheet`, 4-tier dark-slate elevation (`Surface0..3`, `RGB <= 217`, `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`), `@ViewportDisplaySize*` / `@PreferredInput*` / `@ReducedMotionEnabled` `StyleQuery` rules, and `100%` pure consumer files (inline writes strictly inside `else` fallback blocks).
- **2D Atlases & Peripheral HUD:** Pre-baked 2D PNG sprite atlases (`ImageRectOffset`/`ImageRectSize`) + 9-slice brass filigree borders; `ThreatArcHUDController.client.luau` renders `140 px` directional off-screen threat arcs (`Amber` parryable vs `Crimson` guard-break), matte parchment-white i-frame bar, and `3.5s` OOC bar fade.
- **Device & Gamepad Resilience:** `DeviceSafeInsets`, `>= 44 px` tap targets, IAS `Pressed`/`Released` direct connections with `Sink = true`, PlayStation/Xbox glyph switching, and `L3` CAS fallback.

## 3. Tactical AI, Spatial Skill VM & Parallel Actors

- **2-Token `CrowdCombatDirector.luau`:** `maxTokens = 2` (`1` light / `2` heavy), `360 ms` global telegraph stagger, anti-starvation priority, single-hook release on parry/hitstun/leash/death, frustum windup gate, and `10.0s` NPC guard-break ICD.
- **16-Slot `ContextSteeringSolver.luau`:** Runs across `4–8` Rojo-mounted `ParallelActorTemplate` VMs (`SharedTableRegistry`, `parallelActive = true` in live/Studio, `@native` sync fallback in headless Luau).
- **Full `936`-Move Spatial VM (`SkillPhaseExecutor.luau` + `SkillPhaseSpatialDispatch.luau`):** Drives `14` spatial primitives across `180` Pathways, `78` Weapons, and `678` Herbs with `StatusTagLedger`, `castSeqId` feint cancels, `0.72^k` stun decay, `65% MaxHP` PvP single-hit cap, `3.5s` `85%` burst dampener, and dual-height `hasLineOfEffect` wall raycasts.

## 4. SDF/QEM Cache, Feb-2027 AJU Rigs & 4 Beast Families

- **`SdfDetailPrimitives.luau` + `FrozenMeshArchetypeCache.luau`:** Surface Nets `v1` + sharp-feature QEM `v2/v3` (`< 800` tris), split crease normals, `512x512` trim-sheet UVs, eager live boot bake (`StudioLazyBake` in Studio), and immediate `EditableMesh:Destroy()`.
- **`JointAdapter.luau` (Feb-2027 AJU Hardened):** `CubicV2` `Animator` clips under `UseFixedSimulation`, zero `.Transform` + `IKControl` collisions (`LookAt Weight = 0.999`), post-`Workspace` `AccessoryRigidConstraint` wait, and powered KO compliance (`BreakJointsOnDeath = false`, `IsKinematic = false`).
- **4 Anatomical Beast Families:** *Colossal Humanoids*, *Serpentine Spline Flyers*, *Digitigrade Predators*, and *Winged Raptors* across `21` morphs with exact R15 `HipHeight` restoration and `SmartBone-2` coat/cape secondary motion.

## 5. Rogue Lighting, PBR Trim Sheets, Persistence & Q21 Admin

- **`LightingCalibrationController.client.luau` + `InteriorLightBlockerBuilder.luau`:** `LightingStyle = Realistic`, `AmbientOcclusionIntensity = 0.65`, `Brightness = 1.75`, `Exposure = -0.12`, `Bloom.Threshold = 1.85`, `Atmosphere.StartDistance = 320`, `>= 6.5–7.0`-stud cave shells with `>= 12`-stud doglegs, and indoor `EnvironmentSpecularScale = 0.18`.
- **5-Map `512x512` OpenGL (`+Y`) PBR Trim Sheets:** Generated cleanly by `roblox/scripts/generate_cc0_assets.py` (albedo `35..217` sRGB, binary `0/255` metalness, dielectric roughness `>= 0.65`, metal `>= 0.36`).
- **Dual-Mode Asset Sync (`sync_assets_dual.py`):** Supports `--install-studio-content` (`0`-quota local Studio symlinks/copies + `#4995885` `RobloxPlayer` process guard) and automatic `ASPHALT_API_KEY` Open Cloud `rbxassetid://` upload (`model/x-rbxm` MIME).
- **Safe-Zone Trade WAL & Economy Sinks:** Coordinator WAL (`TarosTradeWal_v1` `PREPARED -> COMMITTED/ABORTED` + `TarosTradeEscrow_v1`), `3`-band piecewise stat DR (`4,650` cap), and `91.5M V|` repeatable Sea 2/3 `ENDGAME_VERIT_SINKS` (`~1.10x` p50 overall Verits E/S).
- **Q21 Admin Spawn Auto-Mastery:** Locked `AdminWhitelist.OWNER_USER_IDS = { [3696431759] = true }` (`LEAD_DEV_USER_IDS` & `ROLE_BY_USER_ID` empty, `STUDIO_LOCAL_OWNER_FALLBACK = true`). Verified admins auto-spawn/respawn/swap with `600` Mastery in Slot `[2]` (`DevFruit_Shinmei`) & Slot `[4]` (`DevPathway_SkyCrown` @ `Rank 0`), while mock FTUE `101`/`201` remain isolated and tampered non-admin saves are stripped (`0.0%` leak).

## 6. Headless Verification Toolchain (`~/.rokit/bin` + `18` Suites)

1. `rojo@7.8.1` — `python3 roblox/scripts/build_all_places.py` builds all `5` `.rbxl` places + `sourcemap.json`.
2. `luau-lsp@1.71.0` — analyzes `src` + `dev_tools` with `--definitions:@roblox=roblox/.cache/types/globalTypes.d.luau`.
3. `selene@0.33.0` (`roblox/selene.toml`, `std = "roblox"`), `stylua@2.7.0`, `lune@0.11.2`.
4. `python3 roblox/scripts/headless_check.py` — validates TOMLs, `< 1,200`-LOC cap, Rojo descriptors, linters, and `18` automated suites (`run_all_tests.py`).
5. `StudioSoakRunner.server.luau` (`< 850` LOC) + `StudioSoakVisualChecks.luau` (`< 550` LOC) + `StudioSoakHUD.client.luau` — `14` live Studio checks + `TargetSeaId` (`1/2/3`) switcher.
