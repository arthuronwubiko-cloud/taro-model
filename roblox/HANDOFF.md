# Legends of the Taros (Roblox / Luau / Rojo) — Local Project Handoff

> **Scope:** Strictly the **Roblox Studio (`Luau` / `Rojo`)** game under `roblox/` (**First Sea `Lv 1–1,850`**, **Second Sea `Lv 1,850–3,250`**, and **Third Sea `Lv 3,250–4,650`**).
> **Strict Isolation:** Do **NOT** touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.
> **Start here first:** Read this file ([HANDOFF.md](HANDOFF.md)), [HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md), and [ROBLOX_FEATURES_LIST.md](ROBLOX_FEATURES_LIST.md).

---

## 1. Current Verified State (`origin/main` @ `87fb034`)

Everything below is committed and pushed to **`origin/main`** (`87fb034`):

| Metric | Verified Value |
|---|---|
| **Git HEAD (`origin/main`)** | `87fb034` (`fix(roblox): complete Wave 1-3 sandbox remediation, Main wiring, and honest docs`) |
| **Luau Source Modules** | **`147`** `--!strict` modules in `roblox/src/` (`76,276` LOC) + **`2`** dev-only soak modules in `roblox/dev_tools/` (`1,815` LOC) = **`149/149`** compile cleanly (`0` errors, `0` warnings) |
| **Require Graph & Remotes** | **`486/486`** `require()` resolved, **`0`** circular dependencies, **`49`** remotes (`4` `UnreliableRemoteEvent`s), **`49/64`** Player attributes |
| **Automated Test Runner** | **`15/15` suites PASS** (`run_all_tests.py`: `49/49` runtime safety, `20/20` IP cleanroom, `282/282` Opaque-Box E2E, `6/6` W1–W6 sandboxes [`w6`: `667/667`, avg `9.5/10`], `44/44` Islands & Map Boards, `19/19` Power Balance, `39/39` Studio Soak Diagnostics, `131/131` Edge-Case/Fuzz, `72/72` DataStore Fault Sim, 10k 3-Sea Monte Carlo) |
| **Island Scale (All 3 Seas)** | **`63` islands scaled `5×` radius** (`550–800` studs radius / `1,100–1,600` studs diameter = **`25×` surface area**); zero overlap (`>= 3,499.8` studs min sea clearance); seabed skirts clamped `<= 2,048` studs |
| **Locked Invariants** | `0` `Enum.Material.Neon`, `0` legacy `Instance.new("Sound")`, `0` `InvokeClient`, `0` forbidden IP leaks (`20/20`), `0` non-linear branching progression terms, matte HDR envelope (`TarosBloom` `Threshold=2.40`, `Intensity=0.18`, `Brightness=1.65`, `ExposureCompensation=-0.10`), `100%` humanoid hostiles, clean 4-slot hotbar |
| **Honest Rating** | **`7.7 / 10` (`77 / 100`) — Hardened Headless Alpha** ([HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md)). Honest score caps retained for missing real uploaded assets, unverified live Studio physics/rendering, and missing cloud credentials. |

### Recent Pushed Milestones on `origin/main`
| Commit | Summary |
|---|---|
| `87fb034` | Wave 1–3 sandbox remediation (`f1`–`f6`), `Main.server.luau` cross-system wiring (`MarqueeSetPieceService` 8 `ServiceDeps`, `PortalStep`, real `RaceActive [U]`, Phenomena cargo cleanup, PvP/PvE combat tags), `PhenomenaClockSchema.luau`, `147`-module audit sync, and honest doc refresh (`7.7/10`) |
| `5cc3074` | Phase 1 P0/P1 adversarial sandbox blocker fixes (all `7` FATAL exploits patched) + **`5×` island scaling** across all `63` islands + `roblox/tests/hackathon_sandbox/` (`s1`–`s4`) |
| `fa2d1c2` | Headless 3-Sea upgrade, `HeadlessPoseSolver`, `ViewportCraterStencil`, `BulkMoveTo` VFX pool, 5 linear genre upgrades (`QuickBvhZone` Sea Danger `0→6`, Foundry Temper Scrolls, `S→C` Trial Citadels, Protected `2.5M` Aura Floor, per-move `[* AWAKENED]` toggle + wall occlusion), `PathwayRankTabUI`, `rokit.toml` pins, `headless_check.py`, `headless_ocale_soak.py`, Suite 15 DataStore Fault Sim |
| `4d3d15e` | Full-scene HDR / bloom glow fix (deduplicated Baseplate post-effects in `Lighting` & `CurrentCamera`, clamped local lights / VFX / SurfaceGuis / PBR emissives) |
| `eeb5a7c` | Master release pass (`28` UI surfaces, Boss matte telegraphs, `21`-Beast retargets, 3-Sea 10k Monte Carlo, sharded E2E, 9-check Studio soak) |

---

## 2. Quick-Start Prompt (Copy-Paste Into Your Local Agent)

```text
Read roblox/HANDOFF.md, roblox/HACKATHON_JUDGE_RATING.md, and roblox/ROBLOX_FEATURES_LIST.md first.
We are continuing work strictly inside roblox/ (Roblox Studio / Luau / Rojo).
Do NOT touch site/, vercel.json, lotm_vertical_slice/, or .agents/.
Use my local terminal to run `python3 roblox/tests/run_all_tests.py` (15/15 suites), then start `rojo serve roblox/dev.project.json` so I can connect Roblox Studio and run the 1-Click Live Studio Soak and visual/gameplay QA checklist in roblox/HANDOFF.md.
```

---

## 3. Syncing & Running Locally

### Pull Latest `origin/main`
```bash
git pull origin main
```

### Local Prerequisites
- **Python 3.10+** (`python3` / `python`)
- **Rojo `7.8.1`** (pinned in [rokit.toml](rokit.toml) alongside `luau-lsp`, `selene`, `StyLua`, `lune`, `wally`, `asphalt`, `rbxoc`, `bedrock`)
- **Luau CLI (`luau` & `luau-compile`)** from <https://github.com/luau-lang/luau/releases>
  - **macOS:** `brew install luau`
  - **Windows (PowerShell):** put `luau.exe` & `luau-compile.exe` on `PATH` or set:
    ```powershell
    $env:LUAU_BIN = "C:\tools\luau\luau.exe"
    $env:LUAU_COMPILE_BIN = "C:\tools\luau\luau-compile.exe"
    ```
- **Roblox Studio** + **Rojo plugin** (`localhost:34872`)

### Run All 15 Automated Suites (From Repo Root)
```bash
# Full 15/15 verification (~95s)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/run_all_tests.py

# Single-JSON CI check (also runs in .github/workflows/roblox-ci.yml)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_check.py
```

### Run Individual Suites & Adversarial Sandboxes
```bash
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/sandbox_runtime_audit.py       # 49/49 static & runtime safety
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/ip_cleanroom_audit.py          # 20/20 IP cleanroom & migration
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_islands_and_mapboards.py  # 44/44 5x islands & Sea Map Boards
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_studio_soak_diagnostics.py # 39/39 HDR/bloom & soak checks
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_power_balance_outliers.py # 19/19 balance & awakenings
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_economy_montecarlo.py     # 3-Sea 10k-player Monte Carlo
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_edge_cases_and_fuzz.py    # 131/131 edge-case & binary fuzz
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/test_easy_gamepad_ux.py        # 17 static + 40 Luau VM gamepad
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/e2e/run_e2e.py --all           # 282/282 Opaque-Box E2E
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/sandbox/run_all_sandboxes.py   # W1-W6 (w6: 667/667)

# Adversarial sandboxes (write fresh JSON to roblox/tests/hackathon_sandbox/results/)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s1_world_naval.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s2_combat_powers.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s3_economy_rbac.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s4_ui_perf_static.py
```

### Sync Into Roblox Studio & Run 1-Click Live Soak
```bash
# Dev build (mounts roblox/dev_tools/StudioSoakRunner & StudioSoakHUD; zero footprint in prod)
rojo serve roblox/dev.project.json

# Production place descriptors (StreamingEnabled=true, RejectCharacterDeletions=Enabled, IAS=Enabled)
rojo serve roblox/sea1.project.json   # Sea 1 (TargetSeaId = 1, same as default.project.json)
rojo serve roblox/sea2.project.json   # Sea 2 (TargetSeaId = 2)
rojo serve roblox/sea3.project.json   # Sea 3 (TargetSeaId = 3)
```
1. In Roblox Studio: **Plugins -> Rojo -> Connect** (`localhost:34872`) and enable **Game Settings -> Security -> Studio Access to API Services**.
2. Press **Play** and click **`[RUN 1-CLICK STUDIO SOAK]`** in the top-right HUD pill (auto-gated to `RunService:IsStudio()` + `Workspace.DevTestingMode == true`).
3. Copy the **`[STUDIO_SOAK_RESULT]`** JSON line from Studio Output for verification.

---

## 4. What Is Already Built & Verified (`147` Modules)

1. **Multi-Place 63-Island World (`5×` Scaled), Streaming & Sea Map Boards**
   - `IslandCoordinateAtlas.luau` + `Islands.luau` (`ISLAND_SIZE_MULTIPLIER = 5`: `27` Sea 1 `#0–#26`, `19` Sea 2, `17` Sea 3; `550–800` stud radii; `>= 3,499.8` stud min sea clearance).
   - Modular `WorldBuilder.luau` (`756` LOC) + 6 `src/server/World/*` builders, `IslandSpawnService.luau` (`PIER_DECK_Y = SeaLevelY + 6.5`, `-85` stud seabed skirts clamped `<= 2,048` studs), `SpawnStreamGuard.luau` (canopy-filtering raycast + verified-ground safety pad teardown), `PhenomenaClockSchema.luau` + `PhenomenaClockService.luau` (40m 20-day cycle + evac raft above 2.05× Maelstrom + cargo cleanup), `SeaMapBoardService.luau` & `StarterSeaMapBoardController.client.luau` (physical `16x10` dockside Sea Map Boards, zero fast-travel, live ally dots, 25m flashpoint pins).
   - `BootScreen.client.luau` (Victorian Tarot boot screen with `PreloadAsync` and `RemoveDefaultLoadingScreen()`).
2. **Combat, Cooldowns, Powers & Zero-Animator Poses**
   - Clean 4-slot hotbar (`[1]` 20 Combat Styles, `[2]` 113 Spirit Herbs [max 1 active], `[3]` Weapons/Firearms/`100 V|` Harbor Grapple, `[4]` 30 Pathways [max 1 active]).
   - `CombatService.luau`, `MeleeDepthService.luau` (Feint, Clash, `0.28s` Parry, Foresight `K`, wall-occluded AoEs/Beams, PvP hitstun decay), `AbilityCooldownService.luau` (post-use `InUseLock`, `0.0s` dev exempt + `dev_cd_sim`), `LagCompService.luau` (`200ms` rewind), `MarqueeSetPieceService.luau` (all 8 `ServiceDeps` wired + `PortalStep`), `HerbPodAndAwakeningService.luau` (per-move `[* AWAKENED]` toggle + `InUseLock` guard), `GrappleService.luau`.
   - `HeadlessPoseSolver.luau` (`@native`, 28 clips, exact-boundary `40–65ms` hit-stop) + `AnimationController.luau` + `ProceduralIkHook.luau`.
   - `RaceRegistry.luau` (8 equal-odds Races + real server-authoritative `RaceActive [U]` buffs in `Main.server.luau`).
3. **Progression, Alchemy, Economy & Loot (`0.5×` Drops)**
   - Currencies: **`Verits (V|)`**, **`Tarots (𝕋)`**, **`Aura`** (zero legacy `"Carrots"` outside `LegacyIdMigrationService.luau`).
   - `StatConfig.luau` (`GLOBAL_MAX_LEVEL = 4650`, per-sea caps `1850/3250/4650`), `QuestGiverAtlas.luau` + `QuestService.luau` (63-island dockside quest givers, `#1` onboarding, `#2` consolidated Pathway & Apothecary Sanctum at `5,000 V|` initiation), `PotionAlchemyService.luau`, `PotionDropResolver.luau` (reads `CharacteristicGrade`).
   - `BossAccessoryRegistry.luau` (60 items), `BoundRelicRegistry.luau` (12 relics), `EquipmentStatAggregator.luau` (`70/70` accessory + `23/23` relic keys mapped; hard caps `<= 0.28` CDR, `<= 0.45` DR, `<= +4` bonus dodges).
   - `EconomyAndShopService.luau` (`loadFailed` guards on all 11 handlers, `VERITSBOOST` dedupe, Foundry Temper Scrolls, repeatable Sea 2/3 `ENDGAME_VERIT_SINKS`).
4. **14 Niche Vessels, Gerstner Buoyancy & Sea Danger `0→6`**
   - `NavalVesselRegistry.luau` (`5` unarmed + `9` armed bespoke vessels, `0 V|` recall/repair, `7` turret archetypes, `Iron`/`Chain`/`Grape`), `GerstnerWaveField.luau` (6-pt buoyancy + `#16` 90° vertical waterfall climb + safe-harbor damping on all 6 Phenomena), `ProceduralShipBuilder.luau`, `BoatService.luau` (`SpawnedBoats` unified, 5s combat-repair lock, all 4 ship mod `statDelta`s wired), `NavalCargoAndScrollService.luau` (server-issued wreckage UUID + 32-stud proximity + hop/HP validation), `SeaDangerService.luau` (`QuickBvhZone` bands `0→6`, unique `BuoyId`).
5. **Persistence, Security, Social, RBAC & UI/Gamepad**
   - `PlayerDataService.luau` (mutex-serialized `savePlayer`, parallel `< 25s` `BindToClose`, split `pvpCombatTagUntil`/`pveCombatTagUntil`, 4 Hz throttled `HealthChanged`), `TradingService.luau` (atomic snapshot + rollback on any save failure), `DisconnectGraceService.luau`, `RemoteSanitizer.luau` (`CFrame`/`Color3` finiteness + 16 KB UTF-8 cap).
   - `AdminRBACService.luau` & `DeveloperArsenalService.luau` (`DevFruit_Shinmei`, Pathway `#31`, `Rank 0` RBAC-locked, group-rank ban hierarchy).
   - `SocialCodexService.luau` (Secret Orders, zero-sum `2.5M` protected `Aura` floor, `72h` `3/3` ledger, per-player `#0` DPS dummy, fail-closed `TextService`), `SparringAndPresetsService.luau` (server-authoritative `MatchEnd`, 2v2 consent, `LeaveRing` duel check), `TrialCitadelService.luau`, `TitleRegistry.luau` (158 contiguous titles).
   - `TarosStyleSheet.luau`, `EasyGamepadController.luau` (`0` untracked conns, IAS `Hold-L2` Diamond/Radial, `L3` CAS fallback, Xbox/PS glyph swap), `NavalTurretHUD.luau` (`0` untracked conns + `destroy()`), `WorldPulseWidget.luau`, `CombatRecapWidget.luau`, `ViewportCraterStencil.luau`, `VfxController.luau`.

---

## 5. Remaining Work (Prioritized Local Roadmap)

All `15/15` headless test suites pass, **but live Roblox Studio visual/physics verification and production asset uploads remain** (which is why [HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md) honestly caps the build at **`7.7 / 10`**):

### P0 — Live Roblox Studio Playtest & Visual QA (First Thing to Do Locally)
- [ ] Run `rojo serve roblox/dev.project.json`, connect Roblox Studio, and run **`[RUN 1-CLICK STUDIO SOAK]`** to capture real Studio FPS, lighting, streaming, and physics output.
- [ ] Visually inspect the **`5×` scaled islands** (`#0`, `#1 North Docks`, `#2 Seagull Lighthouse`, `#11 Stone Turtle Isle`, `#16 Skyfall Trench`) — check walking distances, dock pier heights (`SeaLevelY + 6.5`), NPC ground-snapping, and horizon visibility.
- [ ] Confirm **matte HDR lighting** in live Studio (no blown-out white glow on water/plazas/NPCs; single `TarosBloom` active).
- [ ] Sail multiple niche vessels (`0 V|` recall), test `NavalTurretHUD`, `CruiseThrottle`, `Iron`/`Chain`/`Grape` salvos, and `#16` 90° waterfall climb.
- [ ] Test with a **physical Xbox / DualSense controller** (auto-detection, `Hold L2` Diamond/Radial, `R2` hold-combo & smart Grapple, `ButtonY` prompts, Virtual Cursor cleanup) and on Studio **Device Emulator `800×360`**.

### P1 — Real Assets & Production LiveOps Config (Raises Rating Past `8.5+ / 10`)
- [ ] Upload and wire real R15 **`rbxassetid://` animation clips** (`0/28` currently uploaded; `HeadlessPoseSolver` procedural fallback is active) + `21` unique Beast form clips.
- [ ] Expand **non-vocal spatial audio** library (`9` unique IDs currently shared across `64` cues; upload via `roblox/asphalt.toml` + `roblox/assets/audio/`).
- [ ] Populate real **`GROUP_ID`**, **`OWNER_USER_IDS`**, and **`LEAD_DEV_USER_IDS`** in [src/server/AdminWhitelist.luau](src/server/AdminWhitelist.luau).
- [ ] Publish Sea 1 / Sea 2 / Sea 3 Universe sub-places and configure `Sea1PlaceId`, `Sea2PlaceId`, `Sea3PlaceId` + live `DeveloperProduct` IDs in `bedrock.config.luau` / Place settings.
- [ ] Optional: configure Open Cloud secrets (`RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID`) to run `roblox/scripts/headless_ocale_soak.py` against a live Roblox staging DataModel.

### P2 — Code Polish & Test Maintenance (Remaining Deductions From `7.7/10`)
- [ ] Strip remaining **`51` inline StyleSheet overrides** across the `9/34` non-Wave-1 client files (`25/34` are already pure).
- [ ] Clamp `15` pre-existing `Color3.fromRGB > 217` matte hits (`AllyService.luau`, `PhenomenaClockService.luau:184`, `PathwaySanctumConfig.luau:111`) and track the `1` untracked `InputChanged:Connect` in `EasyGamepadUINavigator.luau:300`.
- [ ] Wire `PlayerDataService.tagPvpCombat` / `tagPveCombat` directly inside `CombatService.applyPvpDamage` and `EnemyAIServer.damageEnemy` (currently wired in `Main.server.luau`).
- [ ] Give unique runtime skill logic to more of the `30` Pathways, `39` Weapons, and `419` templated Spirit Herb moves.
- [ ] Update the `7` stale pre-`5×` / pre-remediation assertions in `roblox/tests/hackathon_sandbox/s1..s3` and model the new Sea 2/3 `ENDGAME_VERIT_SINKS` inside `test_economy_montecarlo.py`.
- [ ] Optionally install local Rokit toolchain (`rokit install` in `roblox/`) to run `luau-lsp`, `selene`, and `StyLua` locally.

---

## 6. Non-Negotiable Guardrails

- **Strict Isolation:** Edit **ONLY** under `roblox/`. Never touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.
- **Core Exclusions:** `100%` humanoid hostiles (no creatures/sea monsters), zero 5-island microchip raids, zero vocal/spoken audio (3-layer non-vocal `AudioPlayer -> Wire -> AudioEmitter -> AudioListener` only), zero normal-player `/` chat commands, max 1 Active Spirit Herb + 1 Active Pathway.
- **Clean-Room & Visual Laws:** `100%` `--!strict`, `0` `Neon`, `0` legacy `Sound`, `0` `InvokeClient`, `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`, matte `RGB <= 217`, flat sibling `InputContext`s only, never bind `ButtonStart`/`ButtonSelect`, and keep `20/20` IP cleanroom + `49/49` runtime safety green.
