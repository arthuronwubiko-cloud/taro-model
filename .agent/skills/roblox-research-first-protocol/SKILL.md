---
name: roblox-research-first-protocol
description: Mandatory 4-step research-before-building protocol, authoritative 5-Pillar Technical Lexicon, and verified 2026 Roblox Studio (Luau/Rojo) engine constraints for the Unified First Sea (+ Sea 2/3 Horizon) action-RPG. Load before every Checkpoint or code-generation pass.
---
# Mandatory Research-Before-Building Protocol & 5-Pillar Technical Lexicon (`roblox-research-first-protocol`)

Enforce this protocol across every module, Checkpoint, and Roblox Studio (`Luau` / `Rojo`) code-generation pass in the Unified First Sea (`+ Sea 2/3 Horizon`) action-RPG.

## 1A. 4-Step Pre-Build Research Gate

1. **Studio MCP & Official Docs Lookup:** When connected to Roblox Studio's built-in MCP Server, call `http_get` against official Roblox Creator Hub docs (`https://create.roblox.com/docs/...`) and `search_game_tree` / `inspect_instance` / `script_read` to verify live Studio hierarchy, method signatures, and rate/memory caps.
2. **OSS Export & Type Signature Check:** Inspect GitHub `wally.toml` / `init.luau` or local `Packages/_Index` exports before writing `require(...)` statements.
3. **Pre-Build Research Brief:** Before writing code at any Checkpoint, output:
   - *(1) Workspace Audit Findings*
   - *(2) Live APIs & Repos Verified*
   - *(3) Architecture & Tuning Confirmation Questions*
   Then **pause for explicit user approval**.
4. **Post-Build Verification:** Validate clean diagnostics via `luau-compile`, `luau-lsp`, `selene`, `jest-lua` unit specs (for damage/scaling/economy math), sandbox test suites, or Studio MCP console checks. Remind the user to check `Workspace.UseNewLuauTypeSolver` in Studio Explorer Properties when using `--!strict`.

---

## 1B. Authoritative 5-Pillar Technical Lexicon & Verified 2026 Engine Rules

### Pillar I — Game, Combat & Systems Design Taxonomy
- **Combat Frame-Data & Neutral Footsies:** Explicitly parameterize every skill and M1 string with:
  - `StartupFrames` (windup telegraph)
  - `ActiveFrames` (swept-volume hitbox window)
  - `RecoveryFrames` (punishable endlag; `2.2s–3.5s` mandatory Boss breathers)
  - `HitStopDuration` (micro-impact freeze)
  - `HitStunDecay` (anti-infinite combo scaling)
  - `HyperArmorPoise` (interrupt threshold)
  - `PostureGuardChip` (block break meter)
  - `IFrames` / `UnitPhaseFrames`
  - **Frame-1 Input Buffering** (`1.75s` Power Bomb stun counter-queue)
- **Lag-Compensated Hit Validation:** Pair client-predicted `ShapecastHitbox` swept volumes and `FastCast2` ballistic/ray trajectories with a server-authoritative **`200ms` (`12-tick`) `HumanoidRootPart` CFrame Ring-Buffer Rewind** validator (clamped against ping spoofing).
  - **Verified 2026 Engine Note:** `RunService:BindToSimulation()` (and `BindToSimulationParallel`) is **only available when `Workspace.UseFixedSimulation` is enabled** and enforces pure synchronized reads/writes (storing rollback-synced state in Attributes updated in `PostSimulation`/`RenderStepped`). Feature-detect `BindToSimulation` with a clean `Heartbeat` / `PreSimulation` fallback!
- **Progression & Macro-Economy Design:** Balance `Verits (V|)` and `Tarots (𝕋)` **Faucet-to-Sink Velocity**, **Piecewise Diminishing-Return Stat Soft-Caps** (`1–800: 1.00x`, `801–2,000: 0.72x`, `2,001+: 0.48x`), **Compound Polynomial-Exponential Mastery Curves** (`Mastery 1 -> 600`), **Level-Delta Anti-AFK EXP Decay**, **Deterministic Seeded PRNG** (`Random.new(utcFourHourBlock)` for cross-server vendor stock parity), and transparent **Soft/Hard Gacha Pity Ceilings**.
- **Spatial Level Topology:** Construct islands with **Radial Archipelago Ring Progression**, **Sightline Landmarks ("Weenies")**, **Diegetic Environmental Signposting** (subtle mortar seams/draft particles on flush `CanCollide = false` fake walls), **Vertical Grapple/Geppo Sightlines**, and **Terrain Occlusion Blockers**.

### Pillar II — Procedural 3D Modeling, Topology & Kinematics Taxonomy
- **SDF & Iso-Surface Mesh Synthesis:** Build Blender-free 3D Zoan anatomy, horns, jaws, armor plates, and elemental Logia weapons using **Signed Distance Fields (`SDF` Smooth Boolean CSG Unions/Subtractions)**, **Surface Nets / Dual Contouring Iso-Surface Extraction**, and **Quadric Error Metric (`QEM`) Mesh Decimation** (`MrChickenRocket/sdf-procedural-toolkit` & `gradientspace/geometry3luau`).
- **2026 `EditableMesh` Batching & Topology Rules:**
  - Avoid `Instance.new("EditableMesh")`. Instantiate via `AssetService:CreateEditableMesh()` or `AssetService:CreateEditableMeshAsync(Content.fromUri(...), { FixedSize = false })` inside `pcall` and materialize via `AssetService:CreateMeshPartAsync()` or `MeshPart:ApplyMesh()`.
  - Published places require **Allow Mesh / Image APIs** enabled under Security in Studio Experience Settings (or Creator Dashboard -> Configure -> Settings).
  - Hard limits: **`< 20,000` triangles / `< 60,000` vertices** (each quad counts as 2 triangles). Because client-side editable memory is bounded and returns `nil` when exhausted, **always fall back gracefully to pooled primitive `Part` / `MeshPart` rigs on 8GB-RAM devices**.
  - Once geometry stops changing, freeze via `AssetService:CreateDataModelContentAsync()` and call `Destroy()` on the editable copy to free client budget.
  - Populate bulk geometry via **`BatchAdd(Enum.MeshAttribute.Vertex | Normal | UV | Color | Face, data)`**, **`BatchSetValues(ids, values)`** (single ID type per call, equal-length parallel arrays), **`BatchRemove`**, and parallel-safe **`BatchGetValues` / `BatchGetFaceAttributes` / `BatchGetVertexAttributes`** (calling `task.synchronize()` prior to serial mutations). Remember stable IDs may have holes—iterate `GetVertices()` / `GetFaces()`.
  - Enforce **Counter-Clockwise (`CCW`) Face Winding Order**, **Watertight Manifold Topology**, explicit **Hard-Edge Crease Normals (`SetFaceNormals`)**, `CollisionFidelity.Hull` (or `Box` on VFX meshes; `PreciseConvexDecomposition` only on walkable hollow hulls), and `RenderFidelity.Automatic` LODs.
- **Rigging, Inverse Kinematics & Physics Solvers:**
  - Hierarchical `Motor6D` `C0/C1` joint transforms, **Cyclic Coordinate Descent IK (`CCDIK`)**, native **`IKControl`** end-effectors with pole-vector knee/elbow constraints and quadruped/biped step-arc gait planners (`AnimIK.luau`).
  - **Frustum-Culled Spring-Bone Secondary Motion** (`SmartBone-2` for wings, tails, manes, cloaks).
  - **Arc-Length Parameterized Cubic-Bézier & Centripetal Catmull-Rom Splines** (serpentine *Azure Dragon* coils & non-square island coastlines).
  - Selective **`--!native` (or `@native`) + SIMD `vector.create(x, y, z)`** strictly on heavy math loops (120 Hz 3D Verlet grapple rope in `polr-roblox`, SDF Zoan meshing, `FastCast2` stepping, `Octree` `135-stud` Presence Suppression checks)—never on UI controllers.
  - **Octree / KD-Tree Voxel Fracturing** (`Shatterbox` craters).

### Pillar III — 5-Map PBR Texturing, Material Variants & Shader Aesthetics Taxonomy
- **5-Map Roblox PBR Pipeline (`SurfaceAppearance` & `CreateSurfaceAppearanceAsync`):**
  - Author resolution-matched **Unlit Albedo `ColorMap`** (zero baked lighting/shadows), **OpenGL (`+Y`) Tangent-Space `NormalMap`** (paired with valid mesh tangent vectors), single-channel 8-bit grayscale **`RoughnessMap`** (microsurface gloss-to-matte scatter) and **`MetalnessMap`** (`0.0` dielectric vs `1.0` metallic conductor), plus 2026 **`EmissiveMaskContent`** (`EmissiveStrength` clamped `0–40` + `EmissiveTint` for localized HDR rune/eye/blade glow without Neon bloom washout).
  - **Verified 2026 Engine Security Rule:** `SurfaceAppearance` and `MaterialVariant` map properties (`ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`, `EmissiveMaskContent`) are **`PluginSecurity`** and **cannot be directly assigned at runtime**. Create runtime `SurfaceAppearance` instances via `AssetService:CreateSurfaceAppearanceAsync({ ColorMap, NormalMap, RoughnessMap, MetalnessMap, EmissiveMask })` (note the dictionary key is **`EmissiveMask`**, maps are immutable post-creation, and **`EditableImage` maps do NOT replicate server-to-client**—showing a checkerboard if set on the server! Generate dynamic `EditableImage` maps client-side or reference uploaded `rbxassetid://` Content).
- **Alpha Modes, Runtime Tinting & `MaterialVariant` Tiling:**
  - Leverage **`Enum.AlphaMode.TintMask`** + runtime **`SurfaceAppearance.Color`** multiplier tinting on near-white grayscale base maps to generate dozens of Pathway/Haki/Faction colorways with minimal extra VRAM.
  - Use `Enum.AlphaMode.Transparency` (`MeshPart.Transparency = 0` for depth-occluded hard alpha cutouts like foliage/tatters; `>= 0.02` for soft translucent spirits/domains).
  - Register world materials inside `MaterialService` via **`MaterialVariant`** (`StudsPerTile`, **`MaterialPattern.Organic`** anti-tiling randomization, `CustomPhysicalProperties`, and **`TerrainDetail`** cliff/shoreline blends). Never stack `MaterialVariant` and `SurfaceAppearance` on the same `MeshPart`.
  - **Hard Material Safety Bans:** Never write `Lighting.Technology` at runtime (`PluginSecurity`; configure in `default.project.json`). Never assign Terrain-only materials (`Enum.Material.Rock`, `Mud`, `Ground`, `Water`) to `BasePart`s. Never write `MaterialService.Use2022MaterialsXml` (removed v726) or `Use2022Materials` (`RobloxScriptSecurity`); `EditableImage` is unsupported on `MaterialVariant`.
- **Texel Density, Trim Sheets & Perceptual Color Science:** Enforce object-scaled **Texel Density Budgets** (`256x256` for `<= 5-stud` props, `512x512` for `10-stud` weapons/relics, `1024x1024` for `20-stud` hero Zoan/architectural trim sheets), **UV Trim-Sheet Atlasing**, **Perceptual Oklab Color-Space Interpolation** (`TweenPlus` `ColorSequence` blending for Tri-Tag Resonance & Domain domes), **Fresnel Rim-Lighting** (`Highlight` / beam rim falloff), and **Procedural Flipbook Sprite Atlases** (`ParticleEmitter.FlipbookLayout` for `1.0s` Zoan claw slashes).

### Pillar IV — Reactive UI, Ergonomic Mobile UX & Styling Engine Taxonomy
- **Token-Driven `StyleSheet` Architecture:** Centralize visual tokens (`$ColorTarotGold`, `$ColorAbyssSurface`, `$CornerRadiusMd`, `$StrokeThicknessThin`) as Attributes on a root **`StyleSheet`** linked via a **single `StyleLink` per `ScreenGui` tree**, using **`StyleRule`** class/tag/name/`GuiState` selectors, **Phantom Pseudo-Instances (`::UICorner`, `::UIStroke`, `::UIGradient`, `::UIPadding`)**, **`StyleDerive`** for instant theme swapping (*Victorian Tarot Gold* vs *High-Contrast PvP*), and **`@` `StyleQuery`** selectors for responsive viewport/input breakpoints.
- **Safe-Area Ergonomics & Input Action System (IAS):**
  - Anchor HUD containers with normalized **`UDim2.fromScale`** + `UIAspectRatioConstraint` + **`UIScale` DPI Multiplier** (`75%–125%`), `ScreenGui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension`, and `GuiService:GetGuiInset()` notch/home-bar safe margins.
  - Drive cross-platform inputs through **`InputContext`** priority stacks (`GameplayContext.Priority = 2000`, `MenuContext.Priority = 3000` with `Sink = true`) and **Hardware-Isolated `InputBinding` leaves**—create **separate child `InputBinding` instances** for Keyboard (`KeyCode`), Gamepad (`KeyCode`), and Mobile Touch (`UIButton`) (combining `KeyCode` + `UIButton` on one `InputBinding` causes the engine to ignore the `UIButton`). React live to `PreferredInput` and `ViewportDisplaySize`.
- **Mobile *Blox Fruits* UX, Haptics & Chat:**
  - Apply **Fitts's Law Thumb-Zone Arc Clustering** around Jump/Geppo, **Dynamic Floating Deadzone Virtual Thumbsticks** (62-keyword modular analog controller), **Radial Cooldown Sweep Masks**, **Shift-Lock Center-Reticle Spherecast Magnetism**, **Spatial `HapticEffect` Waveforms** (`GameplayExplosion`, `GameplayCollision`, `UIClick`, and custom `HapticEffect:SetWaveformKeys()` with `FloatCurveKey` `{timeMs, intensity, KeyInterpolationMode}`), fine-grained non-rerendering reactive bindings (`Fusion` / `Vide` / `React-Luau`), and **Greedy-Meshed `ViewportCanvas` Rasterization** (`JourneyMap`).
  - Handle `TextChatService.OnIncomingMessage` + `OnChatWindowAdded` (`ChatWindowMessageProperties` + `UIGradient`) in **one consolidated idempotent client script** (omit inline `<font color>` when applying `UIGradient`).
  - **No Glowing/Halo Text:** Always set `UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border` and `TextStrokeTransparency = 1` on HUD cards and labels.

### Pillar V — Server Administration, Zero-Trust RBAC, Anti-Exploit & LiveOps Telemetry Taxonomy
- **Zero-Trust RBAC & Console Isolation:** Enforce server-authoritative **Role-Based Access Control (`RBAC`)** via an immutable server module (`AdminWhitelist` `UserId` + Group Rank tiers: `Owner`, `LeadDev`, `GameModerator`, `QA`). Block `/` chat commands and developer UI for normal players while exposing **`Conch` / `Cmdr`** structured commands and **`SirMallard/Iris`** immediate-mode debug overlays (hitbox wireframes, rewind capsules, `Octree` suppression rings, Boss AI state machines, frame-time profiler) strictly to authenticated admins.
- **Universe Ban API & Moderation Ledger (`Players:BanAsync`):**
  - Integrate **`Players:BanAsync(BanConfigType)`** (`UserIds` array `<= 50`, `ApplyToUniverse = true`, `ExcludeAltAccounts = false`, `ApplyDeviceBlock = true` [24h device block liftable only via `Players:UnbanAsync()`], `Duration` in seconds or `-1` permanent [`0` invalid], filtered `DisplayReason <= 400` chars, unshared `PrivateReason <= 1000` chars with incident telemetry hash).
  - Wrap **`Players:GetBanHistoryAsync()`** inside `pcall` (note: succeeds on **production servers only**, not Studio/client!). Note **`Players.BanningEnabled`** is `PluginOrOpenCloud` (toggle in Studio Properties—never assign from Luau!).
  - Always enforce a **Creator/Admin Self-Ban Guard (`targetUserId ~= game.CreatorId and not AdminWhitelist[targetUserId]`)**.
- **Data Integrity, Escrow & Anti-Cheat Heuristics:**
  - **`ProfileStore` Session-Locked Atomic Commits**, **Two-Phase Commit (`2PC`) Safe-Zone Trade Escrow** (`Lyra` `txAsync` + `<= 40%` valuation delta).
  - **Cross-Sea `TeleportService:TeleportAsync` Exclusively** (avoid deprecated `Teleport`, `TeleportPartyAsync`, `TeleportToPlaceAsync`). Use `HttpService:GenerateGUID(false)` for `TeleportOptions.ReservedServerId`. Release session locks (`Profile:EndSession()` / `savePlayer(player, true)`) and write `45s` **`MemoryStoreService`** transit tickets; never put currency/inventory data in `SetTeleportData()`.
  - Keep `Instance` Attributes under the **64-attribute cap** and **`<= 50` chars** per name/string value; sync deep tables via `Replica` or batched `StateSync`.
  - **`osyrisrblx/t`** runtime remote payload sanitizers, **`< 1,000-byte` `UnreliableRemoteEvent`** packet budgets, **Server-Authoritative Velocity / Flight / Teleport Rubberband Clamping** (allowing legitimate Grapple/Flash-Step/Door-Door impulses), and **Idempotent `MarketplaceService.ProcessReceipt` Grant Ledger** persisted atomically in profile before returning `PurchaseGranted`.
- **LiveOps, `AnalyticsService` Telemetry & Spatial Audio:**
  - **`MessagingService` Global Pub/Sub Topics** for cross-server UTC Trader Mythical alerts, graceful **Maintenance Server-Drain Warnings** (flushing all sessions before shutdown), and hot-swappable **LiveOps Feature Flags / Balance Multipliers** (`MemoryStore` + `DataStore`).
  - **`AnalyticsService`** using modern **`LogEconomyEvent`** (`Enum.AnalyticsEconomyFlowType.Source / Sink` for `Verits V|` & `Tarots 𝕋`), **`LogProgressionStartEvent` / `LogProgressionCompleteEvent`**, **`LogFunnelStepEvent`**, **`LogJourneyEvent`**, and **`LogCustomEvent`** (never deprecated `Fire*` methods; keep `Enum.AnalyticsCustomFieldKeys` `<= 8,000` unique combinations) + Immutable Server Moderation & Economy Audit Log.
  - Enable **`SoundService.AcousticSimulationEnabled = true`** + `AudioEmitter`/`AudioListener.AcousticSimulationEnabled` (Engine v727 independent Occlusion/Reverb) for the 7 `[HAS CAVES]` islands (`#5, #7, #11, #13, #14, #15, #19`), isolating Pocket-Arena Trial Domes via `AudioEmitter.AudioInteractionGroup`.