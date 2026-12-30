# Legends of the Taros — Definitive Master Omni Execution Plan

> **Swarm Name:** `taros-remote-linux-690frame-omni-pipeline`  
> **Stage:** Stage 3 — `/plan` Master Blueprint & Approval Gate (DO NOT edit production `.luau` files before user says **Proceed**).  
> **Strict Isolation:** Only touch `roblox/**`, `.mcp.json`, `.github/workflows/roblox-ci.yml`, `.agent/skills/roblox-headless-oss-2026/SKILL.md`, and `.agent/skills/roblox-consensus-craft-2026/SKILL.md`. Leave `site/`, `vercel.json`, `lotm_vertical_slice/`, and `.agents/` untouched.

---

## 1. Host & Baseline Reality (`2026-12-30`)

| Dimension | Verified Live State |
| :--- | :--- |
| **Current Host** | `macOS` (`Darwin x86_64`, `8` CPUs, `16 GB` RAM). Scripts, paths, and `.project.json` descriptors remain cross-platform across `Linux`, `macOS`, and `Windows`/`WSL2`. |
| **Rokit & CLI Tools** | Installed: `rojo@7.8.1`, `luau-lsp@1.71.0`, `selene@0.33.0` (`arm64`-only on macOS; skipped on x86_64 macOS), `stylua@2.7.0`, `lune@0.11.2`, `asphalt@2.0.2`, `rbxoc@0.8.0`, `wally@0.3.2`, `node`, `npx`, `uvx`, `python3`. **Absent locally:** `blender` CLI, `ffmpeg` CLI. Renderers auto-select `blender --background` when present and fall back cleanly to headless Playwright/Three.js WebGL or deterministic Python 3D perspective software rendering + pure-Python WAV/PNG generation. |
| **Active MCPs & Secrets** | Native Antigravity MCPs available (`playwright`, `blender`, `Roblox_Studio`, `freesound`, `git`, `github`). `.mcp.json` and `roblox/.env` (`ASPHALT_API_KEY`, `RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID`) are **absent** (`0` cloud quota burned today). |
| **Process Freeze Guard (`#4995885`)** | `0` running `RobloxPlayer` processes; `0` running `rojo` processes. `sync_assets_dual.py` keeps the OS process check active for desktop Studio safety. |
| **Git & Codebase Baseline** | `main` @ `02047bf` + local edits: **`3`** `dev_tools/` fixes (`StudioSoakRunner`, `StudioSoakVisualChecks`, `StudioSoakHUD`) + **`WorldBuilder.luau:912`** Sea 2/3 Sea Map Boards fix (**already applied & verified:** `SeaMapBoardService.buildAllSeaPavilions`, `test_islands_and_mapboards.py` **`44/44`**, `test_studio_soak_diagnostics.py` **`39/39`**). |
| **Source Counts & Ceilings** | **`195`** `.luau` files (`192` `src/` + `3` `dev_tools/`), `0` files >= `1,200` LOC (max: `CombatStyleRegistry.luau` at **`1,157`** LOC). `luau-lsp@1.71.0` (`LuauSolverV2`) currently has **`866`** strict type errors to burn down to **`0`**. Current honest rating: **`83/100`** ([HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md)). |

---

## 2. Locked Q1–Q28 "Best-Mix" Decisions

| Q | Topic | Locked Best-Mix Decision |
| :---: | :--- | :--- |
| **Q1** | Asset Mastering & `asphalt` | Dual-mode headless CC0 mastering (`8–10` `.wav`/`.ogg` `PlaybackRegion` audio-sprite masters, `49` `.rbxmx` clips, `512×512` 5-map PBR trim sheets, alpha-bled 2D UI + VFX flipbook atlases; `licence = "cc0"`, `0` vocals, `RGB <= 217`, `LightEmission = 0`). Update `asphalt.toml` with `[creator] type = "user", id = 3696431759`, `[inputs.ui]`, and non-clobbering `asphalt_*` basenames + lazy `pcall(require, ...)` wrapper merges in `GeneratedAssets/*.luau`. Auto-run `asphalt sync cloud` if `ASPHALT_API_KEY` is present, else `--dry-run` (`0` cloud quota). |
| **Q2** | `5/5` `.rbxl` & `OCALE` | Compile all `5` `.rbxl` places (`default`, `sea1`, `sea2`, `sea3`, `dev` with `StudioSoakRunner`, `StudioSoakVisualChecks`, `StudioAutoCaptureRig` for all 4 visual pillars, and `TargetSeaId = 1/2/3` switcher). Run at most **ONE (1)** UTF-8-sanitized batched `.rbxl` `OCALE` task if staging `.env` credentials exist, else `headless_ocale_soak.py --dry-run` (`0` `dmaas` quota). |
| **Q3** | FTUE, Secrets & Dialogue DAG | Upgrade `#1 North Docks -> #2 Seagull Lighthouse` (`R`-Parry/Uptilt drill -> `150 V|` -> `100 V|` Grapple -> *Sealed Tarot Manifest* Map-Board voyage). Add disconnect-safe client-instanced 3-bit `IslandSecretsMask` (`#1–#20` + hubs). Deploy server-validated Dialogue DAG (`DialogueDagTypes`, `DialogueDagEngine`, `DialogueService`, `"Nevermind"` `serverActionId = nil`) + tag-safe `utf8.graphemes` `DialogueTypewriter` (`{p=0.35}`, `0` vocals), bound to NPC `ProximityPrompt`s. |
| **Q4** | Tier 1–3 Promo Recalibration | Partition promo codes: **Tier 1** (`Lv >= 1`: `<= 450 V|` = `3.0x` Q1 + `45m` `2x EXP/Mastery` + `1` Free Stat Refund), **Tier 2** (`Lv >= 55`: `+5,000 V|` + `75 Tarots` + `2x` S1 Phials + `1` Race Reroll), **Tier 3** (`Lv >= 350`: `+29,550 V|` + `700 Tarots` + `25,000 Aura` + Tarot Salts) with UI level-gate pills. |
| **Q5** | Heat, Codex & Grab Cutscenes | Add `0–100` `Contraband Convergence Heat` dynamically vectoring humanoid-only Order Inquisitor Skiffs. Add PvP-neutral Codex milestones (`+1%..+4%` Verit/Luck + Titles at `50/150/300/420`). Deploy 3-Phase Synchronized Grab/Boss Cutscene Protocol (`CutsceneStagePart`, `CutsceneToolLock = true`, `85%` PvP / `100%` PvE external DR, matte white shield HP bar, `PreRender` Bézier camera + `Trove` teardown). |
| **Q6** | 63-Island Landmass Hybrid | Cavity-free bedrock/terrain ground planes + GPU-instanced modular `MeshPart` cliffs, `4–8`-stud flared plinths, 2-tier boulder/scree aprons, weathering decals, and `-85`-stud `"SeabedSkirt"` across all `63` islands (`S1=27` incl. `#21–#26` Phenomena, `S2=19`, `S3=17`). Sea 2/3 hub Map Boards already fixed (`buildAllSeaPavilions`). |
| **Q7** | 3-Tier Bridson Poisson | `43.2x` density (`35%` unobstructed combat arena / `65%` `70-20-10` dressed perimeter: Tier-1 `r=36` st macro, Tier-2 meso, Tier-3 client-only micro + Catmull-Rom curbs/pilings + `WindShake` canopies + `BulkMoveTo` Humanoid-less harbor citizens). Dynamically scaled `220 -> 90` st by `ThermalFpsGovernor` and `pcall`-guarded `ClientMemoryPressureChanged`. |
| **Q8** | Harbor Damping & Swash | `0.22x` radial harbor Gerstner damping below `PIER_DECK_Y = +6.5` (incl. `#21–#26` Phenomena) + 3-zone Wet (`Y<=+1.4`, `-28%`, `R=0.36`) / Moist (`+1.4..+2.8`, `-14%`, `R=0.52`) / Dry (`>+2.8`, `R=0.78`) coastal collar + `PreRender` UV-scrolling matte `Beam` foam (`LightEmission = 0`). Keep `LevelOfDetail.SLIM` strictly OFF repeated foliage; bind `Add/RemoveReplicationFocus` strictly to active portals and `3–5s` pre-teleport dock slabs. |
| **Q9** | Tarot UI Styling V2 | Keep zero-VDOM `Tabs/*` architecture; upgrade `TarosStyleSheet.luau` to 3-sheet `StyleDerive` (`CoreTokensSheet -> VictorianTarotGold / HighContrastPvP -> TarosDesignSheet`), `StyleQuery` (`@ViewportDisplaySizeSmall`, `@PreferredInputTouch/Gamepad`, `@ReducedMotionEnabled`), `:Hover`/`:Press` `0.12s` transitions, `ResetPropertyToDefault` / `GetStyled`, `0` inline consumer leaks, and tokenized `else` fallback writes. |
| **Q10** | Atlases, IAS & Threat Arcs | Alpha-bled 9-slice brass filigree + 2D sprite atlases (`atlas_herbs.png` auto-packed from `114` 3D pod turntables, `60` Accessories, `39` Weapons; `<= 3` live `ViewportFrame`s; zero scrolling `CanvasGroup`s). All 4 IAS fixes (`#4100260`, `#4110680`, `#3890979`, `#5038226`), `InputActionLabel`, matte white i-frame HP bar, `3.5s` OOC fade, Slot-4 `[POTION READY!]` pulse, and `140 px` off-screen threat arcs (`AmberParryCue` / `CrimsonDanger`). |
| **Q11** | `P01–P16` Move De-Templating | Implement all `16` `SkillPhaseExecutor` primitives (`P01–P16`) + per-target `StatusTagLedger` (*Shatter*, *Ignition*, *Foresight-Drain*, *Posture-Tax*) across all `936` specs (`678` Herbs, `180` Pathways, `78` Weapons) + `60` Style moves. |
| **Q12** | Damage Curve & PvP Caps | 3-band piecewise stat curve (`1.00/0.72/0.48` across `800/2,000/4,650`, `+24.0%` `CounterweightGrip` hybrid bonus), `60/25/15%` split progression scalar, Gaussian sweet-spot hold (`1.571x` @ `1.34s`), `0.68^(k-6)` bombardment decay, `0.45` passive DR cap (`64.2%` active max), `65%` single-hit PvP cap + `3.5s` `85%` burst dampener + Hit-13 `0.72^k` stun decay (`0.20s` floor) + `3%` DoT cap + moving firearm decay (`100->66->33%`) + dual-height `hasLineOfEffect` + damage-charged `Q` Evade combo-breaker (`35s` CD, disabled in safe zones/cutscenes). |
| **Q13** | Hybrid NPC Architecture | State-stripped pooled/sleep-anchored R15 `Humanoid`s for `15–40` active island combatants/bosses (`SetStateEnabled` false on unused states) + `100%` Humanoid-less client-only `AnimationController` `BulkMoveTo` rigs for ambient harbor citizens. |
| **Q14** | 2-Token Crowd AI & Steering | `CrowdCombatDirector` (`maxTokens = 2` default with Sea-scaled cap hook, `360 ms` global telegraph stagger, anti-starvation priority, single-hook release, front-crescent windup gating), 16-slot `ContextSteeringSolver` (`8.5 / 15.5 / 34.0` st), dual-threshold patrol hysteresis (`55/68`, `42/95`), Tier-3/4 reactive `F`-Guard, `10.0s` guard-break ICD, 4 non-overlapping Boss classes. |
| **Q15** | WAL 2PC Trade & Fencing | Coordinator WAL (`TarosTradeWal_v1` + uncached `TarosTradeEscrow_v1` + `5.0s` `OfferStateVersion` lock + `maxUnlockedSeaId` gate + `BoundUntradeable`), `ProfileStore` `LastSavedData` receipt waits, 4-second `MemoryStore` crash-snapshot fencing (`KeepBlox` pattern), `24s` parallel `BindToClose`, `SeaRouterService` `TeleportInitFailed` lock re-acquisition, `91.5M V|` repeatable Sea 2/3 sinks, `2.5M` zero-sum `Aura` floor. |
| **Q16** | SDF / 114 Pods / 32 VFX | Extend `SdfDetailPrimitives` + `FrozenMeshArchetypeCache` (no duplicate bakery!). Add **`SpiritHerbPodMeshBuilder.luau`** (`114` silhouette-distinct `< 450`-tri pods, `0` anime swirls) and **`CombatVfxMeshBuilder.luau`** (`32` layered 3D VFX suites, `LightEmission = 0`, `sRGB <= 217`, `0` `Neon`, pooled via `BulkMoveTo`). Startup bake with immediate `em:Destroy()`, `StudioLazyBake` in Studio, direct bake for skinned meshes. |
| **Q17** | Feb 2027 AJU & Ragdolls | Extend `JointAdapter.luau` for both AJU R15 (`AnimationConstraint` + `BallSocketConstraint` + post-`Workspace` `AccessoryRigidConstraint`) and legacy `Motor6D`, guarding `IKControl` limbs (`LookAt Weight = 0.999`, root-space `Pole`s), plus force-limited physical knockback ragdolls (`BreakJointsOnDeath = false`, `IsKinematic = false`, `AngularStrength = 18/60`, `AngularDamping = 1.15`, `MaxTorque = 450`). |
| **Q18** | 21 Beasts, Mounts & Cloth | Dual-meter `AmberMeter` (Hybrid >= `80%`) + `CrimsonFury` (Full Beast `100%`, `0%/s` time decay, `2x` head-hurtbox drain) across `21` bespoke morph silhouettes in 4 rig families (Colossal `9`, Serpentine `4`, Digitigrade `4`, Raptor `4`), exact `HipHeight` + drown planes + floor-extended M1s, 4-ally Middle-Man `WeldModel` dorsal mounts (`0` `Seat`s, live `ProximityPrompt`/remote calling `mountAllyOnBeast`), `+0.035..+0.105` armor shell offsets, `SmartBone-2` (`MAX_ACTORS = 4`). |
| **Q19** | Hitboxes & Anim Graphs | Add **`ExactHitboxSolvers.luau`** (`t=0` `GetPartBounds` + swept `Blockcast`/`Spherecast`, `R=22` st `75`-deg cones, `H=3.2` st jumpable annular rings, `<=1,000`-st chained beams, reused `OverlapParams`). Add **`CombatAnimGraphBuilder.luau`** (`v750` `CompositeNode` -> `MaskNode` -> `AddNode` graphs, `<= 256`-track `Animator` cache). |
| **Q20** | Lighting, Caves & 3D LUT | `LightingStyle = Realistic`, `AmbientOcclusionIntensity = 0.65–0.85`, `Brightness = 1.75`, `Exposure = -0.12`, `BloomEffect.Threshold = 1.85..2.40`, `Atmosphere.StartDistance = 180–320` st, `>= 6.5`-st solid cave light-blockers (`>= 12`-st dogleg, indoor `EnvironmentSpecularScale = 0.18`), offset `Attachment` lights, audit/fix the `7` residual `LightEmission`/`Brightness` sites, `TweenPlus` `Oklab`, and new **`RuntimeFilmicLut.luau`** (`1024×32` `EditableImage` 3D LUT). |
| **Q21** | Camera, Shake & Hit-Stop | `PreRender` `CombatCameraController` (`k = 9.5/5.5`, 5-ray whisker, `+1.65`-st shoulder offset, `14.0 -> 26.6 -> 29.0`-st Boss/Beast frustum boom), optional PC Z-lock toggle (`MiddleMouse` / `LeftAlt`), Eiserloh 3D rotational Perlin `trauma^2` shake, Sakurai asymmetric hit-stop, `0` `PostSimulation` visual hooks, `ServerSimClock` negative-margin watchdog. |
| **Q22** | Audio Sprites & Single Reverb | `SpatialAudioPool` slicing `8–10` `.wav`/`.ogg` sprite masters across `64` non-vocal cues via `PlaybackRegion` (`CharacterSoundsUseNewApi = true`, `SetDistanceAttenuation` `0` @ `200` st, `1` shared indoor `AudioReverb` bus, `Lowpass12dB` occlusion, `HapticEffect`). |
| **Q23** | Actors & `<= 900 B` Net | Mount `src/server/ParallelActorTemplate` (already exists!) across all `5` `*.project.json` descriptors (`4–16` server / `8` client `Actor`s, `SharedTableRegistry` + `buffer` vectors, `@native` SIMD fallback) and chunk all `4` `UnreliableRemoteEvent` channels at `<= 900 B`. |
| **Q24** | `LuauSolverV2` `866 -> 0` | Burn all **`866`** `luau-lsp@1.71.0` (`LuauSolverV2`) strict type errors down to **`0`** (`read` covariance, `keyof<T>`, `setmetatable<T, MT>`, `if local` bindings, `0` `any` blankets) and keep `stylua --check` `rc = 0`. |
| **Q25** | Admin Auto-Mastery | Preserve `OWNER_USER_IDS = { [3696431759] = true }`, `CreatorType.User`, `GetRolesInGroupAsync`, Studio `UserId <= 0` / `StudioGrantAllAdminLoadout == true` (strictly excluding mock `UserId` `101`/`201`!), `600` Mastery + Slot `[2]`/`[4]` auto-equip + `Rank V (*)` enabled on spawn/respawn/swap, auto-strip tampered non-admin saves (`0.0%` public/trade leakage). (`GROUP_ID` / `LEAD_DEV_USER_IDS` configurable via env/Attribute or edit anytime.) |
| **Q26** | 63 Islands (`189` PNGs) | Fetch clean *Blox Fruits*, *King Legacy*, *Haze Seas* island vistas into `refs/islands/*`, export all `63` islands via `lune`, render `3` angles each (`189` PNGs + `3` Sea contact sheets), grade into `ENVIRONMENT_VISUAL_RATING.md` (`<= 88/100` proxy cap), loop up to `2` self-fixes for any `< 78/100`. |
| **Q27** | 114 Fruits (`342` PNGs) | Fetch clean 3D fruit refs into `refs/fruits/*`, export all `114` pods via `lune`, render `3` `1024×1024` angles each (`342` PNGs + `4` rarity contact sheets, auto-packing `01_pedestal_turntable` into `roblox/assets/ui/atlas_herbs.png`), grade into `FRUIT_VISUAL_RATING.md` (`<= 88/100` cap), loop up to `2` self-fixes for any `< 80/100`. |
| **Q28** | 32 VFX (`96`) + 21 Morphs (`63`) | Fetch refs into `refs/effects/*` & `refs/transformations/*`, export & render all `32` VFX suites (`96` PNGs + `2` contact sheets) and all `21` Beast morphs (`63` PNGs + `4` rig-family contact sheets = **`690` total PNGs**), grade into `EFFECTS_VISUAL_RATING.md` & `TRANSFORMATION_VISUAL_RATING.md` (`<= 88/100` cap), loop up to `2` self-fixes for any `< 80/100`. |

---

## 3. Exact Module Strategy & `< 1,200`-LOC Headroom Plan

### Near-Ceiling Existing Files (DO NOT Grow Past `1,200` LOC — Place New Logic in Companion Modules!)
- `src/shared/CombatStyleRegistry.luau` (**`1,157`** LOC — only `43` lines headroom)
- `src/server/CombatService.luau` (**`1,135`** LOC — only `65` lines headroom)
- `src/server/EnemyAIServer.luau` (**`1,123`** LOC — only `77` lines headroom)
- `src/shared/IslandCoordinateAtlas.luau` (**`1,079`** LOC)
- `src/shared/Herbs/Herbs_Common_Uncommon.luau` (**`1,067`** LOC)
- `src/server/EconomyAndShopService.luau` (**`1,064`** LOC)
- `src/server/Main.server.luau` (**`1,034`** LOC)
- `src/client/Tabs/HotbarAndBarsUI.luau` (**`1,020`** LOC)
- `src/server/PlayerDataPersistence.luau` (**`1,016`** LOC)
- `src/server/WorldBuilder.luau` (**`1,002`** LOC)

### Reuse / Extend Existing Modules (No Duplicates!)
- `FrozenMeshArchetypeCache.luau` (extend with `StudioLazyBake` + `SpiritHerbPod` + `CombatVfx` archetype hooks)
- `JointAdapter.luau` (extend with Feb-2027 AJU `AnimationConstraint` + `BallSocketConstraint` + knockback ragdolls)
- `ParallelActorTemplate/` (already exists — verify mounted across all `5` `*.project.json` descriptors)
- `IslandPoissonPlanner.luau`, `ShorelineSwashBuilder.luau`, `ClientIslandDressingController.client.luau`
- `ThreatArcHUDController.client.luau`, `SkillPhaseSpatialDispatch.luau`, `CrowdCombatDirector.luau`, `ContextSteeringSolver.luau`
- `SdfDetailPrimitives.luau`, `LightingCalibrationController.client.luau`, `InteriorLightBlockerBuilder.luau`, `CombatCameraController.client.luau`, `SpatialAudioPool.luau`
- `BeastRigGeometry.luau` (add 4-ally `ProximityPrompt` / remote trigger calling `mountAllyOnBeast` + 21 unique crest geometries)

### Create New Companion Modules (`< 750` LOC each, `--!strict`)
1. `src/shared/DialogueDagTypes.luau` & `src/shared/DialogueDagEngine.luau`
2. `src/client/DialogueTypewriter.luau` & `src/server/DialogueService.luau`
3. `src/server/SynchronizedCutsceneService.luau` & `src/client/CutsceneController.client.luau`
4. `src/server/Combat/ExactHitboxSolvers.luau`
5. `src/shared/Herbs/SpiritHerbPodMeshBuilder.luau` (`< 750` LOC, `114` distinct pods)
6. `src/shared/Combat/CombatVfxMeshBuilder.luau` (`< 700` LOC, `32` 3D VFX suites)
7. `src/shared/Animation/CombatAnimGraphBuilder.luau` (`v750` `CompositeNode` graphs)
8. `src/client/Lighting/RuntimeFilmicLut.luau` (`1024×32` `EditableImage` 3D LUT)
9. `dev_tools/StudioAutoCaptureRig.luau` (`< 500` LOC, 4-pillar Studio GPU capture iterator)
10. `roblox/scripts/export_all_63_islands_json.luau`, `render_all_63_islands.py`, `export_all_114_fruits_json.luau`, `render_all_114_fruits.py`, `export_all_32_vfx_suites_json.luau`, `render_all_32_vfx_suites.py`, `export_all_21_transformations_json.luau`, `render_all_21_transformations.py`
11. `roblox/tests/test_definitive_omni_craft.py` & `roblox/tests/test_admin_spawn_loadout.py`

---

## 4. Disjoint Tiered `/swarm` Ownership Matrix

### Wave 1 — Parallel Builders (`0` Overlapping Files)
| Agent | Model | Exclusive Owned Files |
| :--- | :--- | :--- |
| **`@w1-narrative-dag`** | `gemini-helium-medium` | `src/shared/DialogueDagTypes.luau`, `src/shared/DialogueDagEngine.luau`, `src/client/DialogueTypewriter.luau`, `src/server/DialogueService.luau`, `src/server/SynchronizedCutsceneService.luau`, `src/client/CutsceneController.client.luau`, `src/shared/QuestGiverAtlas*.luau`, `src/server/QuestService.luau`, `src/shared/DiscoveryCodexConfig.luau` |
| **`@w2-env-naval`** | `gemini-helium-medium` | `src/shared/IslandPoissonPlanner.luau`, `src/server/World/ShorelineSwashBuilder.luau`, `src/client/ClientIslandDressingController.client.luau`, `src/server/WorldBuilder.luau`, `src/server/World/{NatureProp,Harbor,Foundry,IslandLandmarks,Sea2Landmarks,Sea3Landmarks,Phenomena}Builder.luau`, `src/server/{IslandSpawn,SpawnStreamGuard,WildHerbTree,PhenomenaClock,SeaDanger,Boat,BoatBoardingAndCombat,NavalCargoAndScroll}Service.luau`, `src/shared/{PhenomenaClockSchema,GerstnerWaveField,QuickBvhZone}.luau` |
| **`@w3-ui-ias`** | `gemini-helium-medium` | `src/client/TarosStyleSheet.luau`, `src/client/ThreatArcHUDController.client.luau`, `src/client/HudAndMenus.luau`, `src/client/Tabs/*`, `src/client/{CooldownHUD,QuestAndApothecaryUI,SocialAndCodexUI,ItemTooltipComponent,UiBurstFx,WorldPulseWidget,CombatRecapWidget,ChatAndOverheadTitleController,StarterSeaMapBoardController.client,SeaMapBoardMarkers,NavalTurretHUD,EasyGamepadController,EasyGamepadUINavigator}.luau`, `src/shared/TarosInputRegistry.luau`, `scripts/generate_ui_atlases.py` |
| **`@w4-combat-math`** | `gemini-4-neon-medium` | `src/shared/SkillPhaseExecutor.luau`, `src/server/SkillPhaseSpatialDispatch.luau`, `src/server/Combat/ExactHitboxSolvers.luau`, `src/shared/Herbs/SpiritHerbRegistry*.luau`, `src/shared/Herbs/Herbs_*.luau`, `src/shared/Pathways/*`, `src/shared/{WeaponsCatalog,WeaponSkillSpecs,CombatStyleRegistry,RaceRegistry,MoveAwakeningConfig}.luau`, `src/server/{CombatService,CombatDamagePipeline,CombatLineOfEffect,MeleeDepthService,MarqueeSetPieceService,MarqueeSetPieceHandlers,HerbPodAndAwakeningService,AbilityCooldownService,GrappleService}.luau` |
| **`@w5-crowd-net`** | `gemini-helium-medium` | `src/server/{CrowdCombatDirector,ParallelWorkerPool,EnemyAIServer,EnemyAIBehaviors,ServerFlashpointService}.luau`, `src/shared/{ContextSteeringSolver,BossArchetypeConfig,BinaryPacketCodec,RemoteSanitizer}.luau`, `src/server/ParallelActorTemplate/**`, `roblox/{default,dev,sea1,sea2,sea3}.project.json` |
| **`@w6-sdf-pods-beasts`** | `gemini-4-neon-medium` | `src/shared/{SdfDetailPrimitives,FrozenMeshArchetypeCache,JointAdapter,HeadlessPoseSolver,PoseClips_Combat,PoseClips_BeastAndNav,AnimationRegistry,ProceduralShipBuilder}.luau`, `src/shared/Herbs/SpiritHerbPodMeshBuilder.luau`, `src/shared/Combat/CombatVfxMeshBuilder.luau`, `src/shared/Animation/CombatAnimGraphBuilder.luau`, `src/server/{BeastRigBuilder,BeastRigGeometry,NpcRigBuilder,NpcRigAccessories,SeaMapBoardService}.luau`, `src/client/{ProceduralIkHook,HeldHerbPodController.client}.luau` |
| **`@w7-lighting-admin`** | `gemini-helium-medium` | `src/client/{LightingCalibrationController.client,CombatCameraController.client,SpatialAudioPool,AnimationController,ViewportCraterStencil,VfxController,VfxParticlePools,MarqueeSetPieceVfx,GamepadSmartAssist,PbrMaterialInit.client,Main.client,MainClientInputBindings}.luau`, `src/client/Lighting/RuntimeFilmicLut.luau`, `src/server/World/{InteriorLightBlockerBuilder,LighthouseSanctumBuilder}.luau`, `src/shared/{PbrPalette,AudioCatalog,ProfileSchema,LegacyIdMigrationService,StatConfig,FoundryScrollConfig,EquipmentStatAggregator,DevArsenalConfig}.luau`, `src/server/{MaterialRegistryService,LagCompService,PlayerDataService,PlayerDataPersistence,TradingService,SeaRouterService,DisconnectGraceService,SparringAndPresetsService,TrialCitadelConfig,TrialCitadelService,SocialCodexService,AllyService,StatService,EconomyAndShopService,PotionAlchemyService,PotionDropResolver,PathwayDivinerService,AdminWhitelist,AdminRBACService,DeveloperArsenalService,LoadoutExclusivityService}.luau` |
| **`@w8-toolchain-render`** | `gemini-helium-medium` | `.mcp.json`, `roblox/{rokit,asphalt,selene}.toml`, `roblox/.luaurc`, `roblox/scripts/*`, `roblox/assets/**`, `src/shared/GeneratedAssets/**`, `dev_tools/{StudioSoakRunner.server,StudioSoakVisualChecks,StudioAutoCaptureRig,StudioSoakHUD.client}.luau`, `roblox/tests/{test_definitive_omni_craft,test_admin_spawn_loadout}.py`, `roblox/tests/hackathon_sandbox/s1..s4.py`, `.github/workflows/roblox-ci.yml`, `.agent/skills/roblox-*-2026/SKILL.md` |

### Wave 2 — Integration
- **`@w9-main-integrator` (`gemini-helium-medium`):** Waits for `[API_READY]` from `@w1..@w8`. Wires `Main.server.luau` (`< 1,100` LOC), burns remaining cross-module `luau-lsp@1.71.0` (`LuauSolverV2`) errors to **`0`**, runs `stylua roblox/src roblox/dev_tools`, and posts `[INTEGRATION_READY]`.

### Wave 3 & 3.5 — Verification, 690-Frame Visual Benchmark, Critique & Catalog
- **`@verifier-full-gates` (`gemini-helium-medium`):** Runs `headless_check.py`, `run_all_tests.py`, `test_wave4_forensic.py`, `test_definitive_omni_craft.py`, `test_admin_spawn_loadout.py` (`S1–S5`), `ip_cleanroom_audit.py` (`20/20`), `sandbox_runtime_audit.py` (`49/49`), `s1..s4`, `asphalt sync cloud --dry-run`, `headless_ocale_soak.py --dry-run`.
- **`@vision-omni-judge` (`gemini-4-neon-medium`):** Executes 4-pillar web reference caching, `lune` exports, `690`-frame headless rendering (`63` islands = `189`, `114` fruits = `342` + `atlas_herbs.png`, `32` VFX = `96`, `21` morphs = `63` + contact sheets), multimodal rating into the 4 `*_VISUAL_RATING.md` dossiers, and up to `2` self-fix iterations.
- **`@judge-critic` (`gemini-4-neon-medium`):** Read-only; updates `HACKATHON_CRITIQUE.md` & `HACKATHON_JUDGE_RATING.md` with strict anti-inflation caps (`<= 86/100` if `0` native Studio GPU / live `OCALE` captures in this run).
- **`@feature-cataloger` (`gemini-helium-medium`):** Read-only; updates separate neutral `ROBLOX_FEATURES_LIST.md`.

---

## 5. Verification Gates & Honest Anti-Inflation Exit Criteria

1. `luau-lsp@1.71.0` (`LuauSolverV2`): **`0` TypeErrors** across `src/` + `dev_tools/`.
2. `stylua --check`: **`rc = 0`**; `selene`: **`0` errors/warnings** on supported arch (skip gracefully with note on Intel macOS).
3. `rojo@7.8.1`: **`5/5` `.rbxl` builds** (`default`, `sea1`, `sea2`, `sea3`, `dev`).
4. `0` files `>= 1,200` LOC; `0` circular requires; `0` `Neon`; `0` `RGB > 217`; `0` legacy `Sound`; `0` `InvokeClient`; `0` branching progression graphs; `20/20` IP clean-room; `49/49` runtime safety; `0/46` `TarosStyleSheet` consumer leaks.
5. `19/19+` automated test suites PASS (incl. `test_admin_spawn_loadout.py` `S1–S5` and `test_definitive_omni_craft.py`).
6. `690` rendered visual benchmark frames across 4 contact-sheet sets + 4 visual rating dossiers (`<= 88/100` headless proxy cap).
7. Anti-inflation judge cap: **`<= 86/100`** overall until live native Studio `Future`-lighting GPU captures + Open Cloud `rbxassetid://` uploads + live `OCALE` staging soak are verified.
