# Legends of the Taros (Roblox / Luau / Rojo) — Local Project Handoff

> **Scope:** Strictly the **Roblox Studio (`Luau` / `Rojo`)** game under `roblox/` (**First Sea `Lv 1–1,850`**, **Second Sea `Lv 1,850–3,250`**, **Third Sea `Lv 3,250–4,650`**).  
> **Strict Isolation:** Do **NOT** touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.  
> **Git State:** Wave 4–5 edits are **local / uncommitted / unpushed** on top of `b5a1105` (`origin/main`) — **do NOT push until the user explicitly says `"push"`**.  
> **Start here first:** [HANDOFF.md](HANDOFF.md) • [HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md) • [HACKATHON_CRITIQUE.md](HACKATHON_CRITIQUE.md) • [ROBLOX_FEATURES_LIST.md](ROBLOX_FEATURES_LIST.md).

---

## 1. Current Verified Local State (`#315`, `2026-12-29`)

| Metric | Verified Value |
| :--- | :--- |
| **Base Commit (`origin/main`)** | `b5a1105` (Wave 4–5 changes sit in the **local working tree**, unpushed until user says `"push"`) |
| **Luau Source Files** | **`192`** `--!strict` `src/` (`90,352` LOC: `client=45/22,607`, `replicatedFirst=1/475`, `server=69/33,834`, `shared=77/33,436`) + **`3`** `--!strict` `dev_tools/` (`1,864` LOC) = **`195` files / `92,216` LOC** |
| **File Size Cap (`< 1,200` LOC)** | **PASS — `0` offenders across `195` files** (max: `src/shared/CombatStyleRegistry.luau` at `1,157` LOC) |
| **Lint / Format / Build** | **`selene`:** `0` errors, `0` warnings, `0` parse (`rc=0`) • **`stylua`:** `rc=0` • **`rojo 7.8.1`:** **`5/5` `.rbxl` built** (`default`, `sea1`, `sea2`, `sea3`, `dev`) + `roblox/sourcemap.json` |
| **Strict-V2 Typing (`luau-lsp 1.71.0`)** | Honest baseline: **`rc=1` (`lines=1507, type_errors=866, syntax_errors=0, parse_errors=0`)** |
| **Automated Tests (`run_all_tests.py`)** | **`18/18` suites PASS** (`0` failed, `125.99s`) — `38` test files (`43,375` LOC) |
| **Owner Whitelist** | **`OWNER_USER_IDS = { [3696431759] = true }`** ([AdminWhitelist.luau](src/server/AdminWhitelist.luau#L7)); `GROUP_ID = 0` & `LEAD_DEV_USER_IDS = {}` pending prod setup |
| **Local CC0 Asset Packs** | `8` `.wav` sprite sheets (`64` cues), `49` CubicV2 `.rbxmx` clips (`28` combat/nav + `21` Beast), `5` PBR PNGs (`512×512` OpenGL `+Y`), `5` UI PNGs (3 atlases + 2 9-slice frames). **`local_preview` only** (`assetId = ""`; `0` uploaded to Open Cloud yet) |
| **Locked Invariants** | `100%` `--!strict` (`195/195`) • `0` cycles • `0` `Neon` • `0` `RGB>217` • `0` legacy `Sound` • `0` `InvokeClient` • `0` creatures/voices • `0` forbidden legacy branching-graph terms • `0` client `PostSimulation` visual hooks • `0/43` `TarosStyleSheet` consumer leaks (`78` `else` fallbacks) • `20/20` IP clean-room • `49/49` safety • `ISLAND_SIZE_MULTIPLIER = 5` |
| **Honest Hackathon Rating** | **`8.3 / 10` (`83 / 100`) — Hardened Headless Alpha** ([HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md), capped `<= 86/100` / Pillar 4 `12/20` until live Studio GPU + `OCALE` + Open Cloud assets land) |

---

## 2. Quick-Start Prompt (Copy-Paste Into Your Local Agent)

```text
Read roblox/HANDOFF.md, roblox/HACKATHON_JUDGE_RATING.md, and roblox/HACKATHON_CRITIQUE.md first.
We are continuing strictly inside roblox/ (do NOT touch site/, vercel.json, lotm_vertical_slice/, or .agents/).
Do NOT push unless I explicitly say "push".
Install local CC0 preview content with `python3 roblox/scripts/sync_assets_dual.py --install-studio-content`, run `python3 roblox/tests/run_all_tests.py` (18/18 suites), then start `rojo serve roblox/dev.project.json` so I can connect Roblox Studio and run the 14-check Studio soak and multi-Sea TargetSeaId (1/2/3) switcher.
```

---

## 3. Exact Local Terminal Commands (From Repo Root)

### A. Full Verification & CI Gates
```bash
# All 18 automated test suites (~126s)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/run_all_tests.py

# Single-JSON CI check (rojo 5/5 .rbxl, max_loc_1200, selene, stylua, tests, luau-lsp baseline)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_check.py

# Build all 5 .rbxl place files directly (default, sea1, sea2, sea3, dev)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/build_all_places.py

# Adversarial sandboxes (fresh JSON -> roblox/tests/hackathon_sandbox/results/)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s1_world_naval.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s2_combat_powers.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s3_economy_rbac.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s4_ui_perf_static.py

# Dry-run Open Cloud staging soak (0 quota burned without RBXOC_API_KEY)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_ocale_soak.py --dry-run
```

### B. Local CC0 Preview Assets & `#4995885` `RobloxPlayer` Warning
```bash
# Preview/install generated CC0 assets into local Roblox Studio Content folder:
#   audio/*      -> <StudioContent>/taros_audio/
#   animations/* -> <StudioContent>/taros_animations/
#   pbr/*        -> <StudioContent>/taros_pbr/
python3 roblox/scripts/sync_assets_dual.py --install-studio-content --dry-run
python3 roblox/scripts/sync_assets_dual.py --install-studio-content

# Windows copy fallback if symlinks are blocked:
python3 roblox/scripts/sync_assets_dual.py --install-studio-content --copy

# Open Cloud rbxassetid:// upload (requires ASPHALT_API_KEY):
python3 roblox/scripts/sync_assets_dual.py --publish --dry-run
```
> [!WARNING]
> **Roblox Bug `#4995885` Guard:** Close any standalone **`RobloxPlayer` / `RobloxPlayerBeta`** process before running `sync_assets_dual.py --install-studio-content` or local Studio soaks. The script automatically detects running players (`detect_running_roblox_player()`) and prints a warning; pass `--ignore-player-warning` only if you intentionally override it. Note that `rbxasset://taros_*` URIs resolve **only in local Studio**—live published servers require Open Cloud `rbxassetid://` uploads via `--publish` / `asphalt`.

### C. Sync Into Roblox Studio — `14`-Check Soak & Multi-Sea `TargetSeaId` Switcher
```bash
# Dev build (mounts dev_tools/StudioSoakRunner, StudioSoakHUD & StudioSoakVisualChecks Checks 10–14)
rojo serve roblox/dev.project.json

# Production place descriptors (StreamingEnabled=true, RejectCharacterDeletions=Enabled, IAS=Enabled)
rojo serve roblox/sea1.project.json   # Sea 1 (TargetSeaId = 1, matches default.project.json)
rojo serve roblox/sea2.project.json   # Sea 2 (TargetSeaId = 2)
rojo serve roblox/sea3.project.json   # Sea 3 (TargetSeaId = 3)
```
1. In Roblox Studio: **Plugins → Rojo → Connect** (`localhost:34872`) and enable **Game Settings → Security → Studio Access to API Services**.
2. Press **Play** and click **`[RUN 1-CLICK STUDIO SOAK]`** in the top-right HUD pill (`RunService:IsStudio()` + `Workspace.DevTestingMode == true`) to run **all `14` checks** (Checks 1–9 core + Checks 10–14 in [StudioSoakVisualChecks.luau](dev_tools/StudioSoakVisualChecks.luau): Poisson density/plinths/swash, camera/audio/AJU/AI, matte HDR lighting, and `800×360` mobile HUD).
3. Use the Studio-only **`TargetSeaId` (`1` / `2` / `3`) switcher** in `StudioSoakHUD` to rapidly inspect Seas 1, 2, and 3 without rebuilding places.
4. Copy the **`[STUDIO_SOAK_RESULT]`** JSON line from Studio Output.

---

## 4. Major Wave 4–5 Additions Built Locally (`195` Files)

* **Combat & AI:** `SkillPhaseExecutor.luau` + `SkillPhaseSpatialDispatch.luau` + `WeaponSkillSpecs.luau` (`936/936` moves, `14` primitives, symmetric `StatusTagLedger` reactions), `CrowdCombatDirector.luau` (`2`-token + `360ms` stagger + `450ms` off-screen `ThreatArcSync`), `CombatDamagePipeline.luau`, `CombatLineOfEffect.luau`, `EnemyAIBehaviors.luau`, `MarqueeSetPieceHandlers.luau`.
* **Camera, Audio, Anim & Lighting:** `CombatCameraController.client.luau` (`PreRender` only, `5`-ray whisker, trauma² shake, clock-margin watchdog), `SpatialAudioPool.luau` (`24`-slot new Audio API + `AudioEqualizer` + indoor `AudioReverb` bus + `HapticEffect`), `JointAdapter.luau` (Feb-2027 AJU guards), `LightingCalibrationController.client.luau` (Oklab + `QuickBvhZone` indoor spec `0.18`, `Bloom 2.40`, `Exposure -0.12`), `ThreatArcHUDController.client.luau`, `VfxParticlePools.luau`, `TarosStyleRuleDefs.luau` (`0/43` consumer leaks).
* **World, Meshes & Persistence:** `IslandPoissonPlanner.luau` (Bridson 2D `4×4`-st mask, `5×` preserved), `FrozenMeshArchetypeCache.luau` (`59+` archetypes + `StudioLazyBake`), `SdfDetailPrimitives.luau`, `ShorelineSwashBuilder.luau`, `InteriorLightBlockerBuilder.luau`, `Sea2LandmarksBuilder.luau` / `Sea3LandmarksBuilder.luau`, `ParallelActorTemplate/WorkerScript.server.luau`, `TradingWalCoordinator.luau`, `PlayerDataPersistence.luau`, `EndgameVeritSinkService.luau` (`Standard p50` final Verits `25.2M` = `9.9%` unspent), `AdminWhitelist.luau` (`OWNER_USER_IDS = { [3696431759] = true }`).
* **Local Asset & Build Tooling:** `scripts/generate_cc0_assets.py`, `scripts/generate_ui_atlases.py`, `scripts/sync_assets_dual.py`, `scripts/build_all_places.py`, `selene.toml`, `stylua.toml`, `GeneratedAssets/*.luau`, `assets/{audio,animations,pbr,ui}/*`.

---

## 5. Honest Remaining Roadmap (P0 → P2)

### P0 — Break the `<= 86 / 100` Cap (Live Studio + Open Cloud Assets)
- [ ] Run `sync_assets_dual.py --install-studio-content` (close standalone `RobloxPlayer` first for `#4995885`), then run the **`14`-check Studio soak** across `TargetSeaId = 1/2/3` and capture real GPU screenshots (`#0`, `#1`, `#2`, `#11`, `#16`, `7` residual `LightEmission`/`Brightness` lines).
- [ ] Test with a **physical Xbox / DualSense controller** (`Hold L2` Diamond/Radial, `R2` auto-combo, PS glyph swap, `L3` cruise, Virtual Cursor cleanup) and Studio **Device Emulator `800×360`**.
- [ ] Publish CC0 asset packs (`8` `.wav` sheets, `49` `.rbxmx` clips, `5` PBR PNGs, `5` UI PNGs) via `sync_assets_dual.py --publish` / `asphalt` to populate all `assetId = "rbxassetid://..."` fields.

### P1 — Live Cloud Soak, RBAC & Strict-V2 Typing
- [ ] Configure `RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID` and run `roblox/scripts/headless_ocale_soak.py` against a real staging place.
- [ ] Populate production **`GROUP_ID`** and **`LEAD_DEV_USER_IDS`** in [src/server/AdminWhitelist.luau](src/server/AdminWhitelist.luau#L8-L10) (Owner `3696431759` is already seeded); configure Sea 1/2/3 place IDs & live `DeveloperProduct` IDs.
- [ ] Burn **`luau-lsp 1.71.0`** strict-V2 baseline from **`866 → 0` type errors**.

### P2 — Move Diversity, Hygiene & Harness Cleanup
- [ ] De-template `30` Pathways (`6` shared sigs in `SkillPhaseExecutor.luau:360-420`), `39` Weapons (`4` category buckets in `WeaponSkillSpecs.luau:141-205`), and the `50/113` default-loadout Spirit Herbs.
- [ ] Replace stale hardcoded assertions in `s1_world_naval.py`, `s2_combat_powers.py`, and `s3_economy_rbac.py` with live dynamic checks (removing the misleading `s3` `summary.headline` & `11 HIGH` pre-fix findings).
- [ ] Trim Day-1 launch promo loot (`35,000 V|`, `775 T`, `25,000 Aura` in `EconomyAndShopService.luau:413-453`); convert remaining `78` `else`-fallback style writes to token refs; install optional Rokit tools (`rokit`, `asphalt`, `rbxoc`, `rocale-cli`).

---

## 6. Non-Negotiable Guardrails

- **Strict Isolation:** Edit **ONLY** under `roblox/`. Never touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.
- **Git Policy:** Keep Wave 4–5 changes **local** until the user explicitly says `"push"`.
- **Invariants:** `100%` `--!strict`, `< 1,200` LOC per file, `0` `Neon`, `0` `RGB > 217`, `0` legacy `Sound`, `0` `InvokeClient`, `0` creatures/voices, `0` forbidden legacy branching-graph terms, flat sibling `InputContext`s, never bind `ButtonStart`/`ButtonSelect`, and keep `18/18` suites + `selene 0/0` + `stylua rc=0` green.
