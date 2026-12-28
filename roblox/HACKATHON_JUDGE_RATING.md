# Hackathon Judge Evaluation Dossier — `/roblox` (Roblox Studio `Luau` / `Rojo`)

> **Codebase Snapshot (Wave 3A Verified Baseline, `2026-12-28`):** **`147`** `--!strict` production `.luau` modules under `roblox/src/` (`76,276` LOC) + **`2`** `--!strict` dev-only soak scripts (`1,815` LOC, `dev.project.json` only) • **`35`** test files (`42,488` LOC) • **5× scaled `63`-island atlas** (`>= 3,499.8` stud clearance) • **Verified Automated Gates:** **`149/149`** `luau-compile --binary` clean, **`0`** circular requires (`486/486` resolved), **`15/15`** suites passing (`run_all_tests.py` + `146 -> 147` test-count update), **`49/49`** runtime safety audit, **`20/20`** IP clean-room audit, **`0`** real `FATAL` exploits, **`0`** `Neon` / **`0`** legacy `Sound` / **`0`** `InvokeClient`.
>
> **Judge Persona:** Principal Roblox Engine Architect & Independent Hackathon Judge. Ratings reflect **verified code, sandbox fault-injection results, and honest asset/runtime gaps** — explicitly capped wherever real uploaded assets, toolchain binaries, or live Roblox engine execution are absent. We do **not** award `98–99/100` to an asset-stubbed, cloud-unverified headless build.

---

## Executive Verdict

* **Honest Hackathon Score:** **`7.7 / 10`** (**`77 / 100`** weighted — up from pre-remediation adversarial reality ~`68 / 100` after Wave 1–3 fixes closed all real `FATAL` exploits, cross-system wiring bugs, and gamepad/StyleSheet/HDR regressions).
* **Placement Tier:** **Hardened Headless Alpha — Strong Systems Engineering, Gated on Real Assets & Live Engine Execution.**
* **Why `77 / 100` (and NOT `98–99 / 100`):** Earlier inflated dossiers scored architectural intent and mock layouts as `99/100`. Independent adversarial sandboxing (`s1..s4`) exposed real gaps that **cannot** be scored as complete until fixed with real assets and live engine execution:
  1. **`0 / 28` uploaded R15 `rbxassetid://` animation clips** (`HeadlessPoseSolver` procedural fallback only) and **`0 / 21` unique Beast morph clips**.
  2. **`9` unique uploaded audio IDs shared across `64` cues** (`85.9%` pitch/EQ reuse ratio; `1` extra ID in `StarterSeaMapBoardController`).
  3. **Templated combat diversity:** `0 / 30` Pathways and `0 / 39` Weapons have unique runtime skill logic in `CombatService.luau`; `419 / 678` (`65.5%`) Spirit Herb moves remain pure template behavior.
  4. **Missing remote Linux toolchain:** `0 / 11` `rokit.toml` pins installed (`13` missing binaries incl. `rojo`, `luau-lsp`, `selene`, `stylua`, `asphalt`, `rbxoc`, `rocale-cli`), `globalTypes.d.luau = false` — zero `.rbxl` packaging or LSP/Selene checks.
  5. **Open Cloud Luau Execution (`OCALE`): `SKIPPED (NO_CREDENTIALS)`** — zero live Roblox engine proof of physics, streaming, IAS `Sink` ordering, `TeleportAsync`, or Future Lighting HDR rendering.
  6. **Residual code hygiene & stale harness items:** `51` remaining inline `TarosStyleSheet` overrides across `9 / 34` non-Wave-1 client files (`+ 113` `else` fallbacks), `11` >1,200-LOC modules, `15` pre-existing matte `Color3.fromRGB > 217` hits, `1` untracked `InputChanged:Connect` (`EasyGamepadUINavigator.luau:300`), `AdminWhitelist.luau` shipping `GROUP_ID = 0`, and stale assertions in `s1..s3` sandbox harnesses.

### Master `100`-Point Honest Hackathon Rubric

| Judging Pillar | Weight | Pre-Fix Reality | Wave 3A Score | Verified Strengths (Wave 1–3 Fixes Credited) | Explicit Deductions (Score Caps) |
| :--- | :---: | :---: | :---: | :--- | :--- |
| **1. Systems Architecture & Engineering Rigor** | `20` | `15` | **`17`** | `147/147` `src/` + `2/2` `dev_tools/` `--!strict` (`149/149` `luau-compile --binary`); `0` circular requires (`486/486`); **`0` real `FATAL` exploits** (2PC trading rollback, wreckage UUID+proximity+single-claim, `RemoteSanitizer` 16KB/Color3/CFrame, single `60s` autosave + mutex + `24.0s` parallel `BindToClose`, single `SparringAction` listener, `loadFailed` guards across 11 handlers + quests + alchemy, numeric group-rank ban protection) | **`-3`**: `11` files > `1,200` LOC (`VfxController` `2,084`, `PlayerDataService` `1,997`, `Main.client` `1,821`, etc.); `13` Rokit binaries missing (`globalTypes.d.luau = false`, no `rojo`/`luau-lsp`/`selene`/`stylua`); `AdminWhitelist.luau` ships `GROUP_ID = 0` & `0` staff IDs |
| **2. World Generation, Streaming & Naval Tech** | `20` | `14` | **`17`** | 5× scaled `63`-island atlas (`>= 3,499.8` stud clearance); `-85` skirts on `19` perm (`+2` floating) + `6/6` Phenomena built before `hydrateWorld()`; `TargetSeaId` routing; `#11` Stone Turtle HRP `Y = 5.5` (`0` drift); safe-harbor damping (`0.12`) on all `6` Phenomena + evac raft `Y = +2.50`; `SpawnStreamGuard` canopy skip + ground-contact poll; `SpawnedBoats` unified; all `6` `SHIP_MODS` `statDelta` fields wired; unique `BuoyId` + proximity; `SeaRouterService` lock-recovery hook; `BootScreen` `4.5s` watchdog | **`-3`**: `ParallelWorkerPool` has `0` `WorkerScript` templates (`parallelActive = false` always); `rojo` absent (no `.rbxl` builds); `OCALE` `SKIPPED (NO_CREDENTIALS)` (no live streaming/physics/teleport verification) |
| **3. Cross-Platform UX (Desktop / Mobile / Gamepad)** | `20` | `14` | **`16`** | `w6_ui_ux_audit` `667/667` (`28/28` surfaces, `9.5/10` avg mock layout); `S4-F02` `5/5` (`9` viewport×UIScale cells, `0` overflows, `0/19` `CombatRecap` / `0/31` `T06` inline-blocked); `S4-F04` `11/11` (Hold-L2 live IAS `Sink = true` fix, PlayStation glyph switch, L3 CAS fallback); `EasyGamepadController` (`0` untracked) & `NavalTurretHUD` (`0` untracked); `TarosStyleSheet` purity improved `15/34 -> 25/34` (`149 -> 51` leaks) | **`-4`**: **`51` remaining inline StyleSheet overrides** across `9/34` non-Wave-1 client files (`+ 113` `else` fallbacks); `1` untracked `InputChanged:Connect` in `EasyGamepadUINavigator.luau:300`; unverified on real 6-inch mobile / console hardware |
| **4. Game Feel, Animation & Audio/Visual Craft** | `20` | `10` | **`11`** | `0` `Neon`, `0` legacy `Sound`, `0` vocal cues; matte HDR envelope (`TarosBloom` `Threshold = 2.40` / `Intensity = 0.18`, `Exposure = -0.10`, `Brightness = 1.65`, `TarosImpactCC` clamped `0.02 -> 0`, `EmissiveStrength <= 0.25`); exact-boundary hit-stop fix; `16` Marquee Set-Pieces wired (`8/8` `ServiceDeps`, `tick(dt)` + `PortalStep`); `RaceActive [U]` real buffs; `234/678` herb explicit `skillSpecs` (`44` sigs); monotonic Combat Style tiers | **`-9`**: **`0/28` uploaded R15 `rbxassetid://` animation clips** (procedural fallback only) & **`0/21` unique Beast clips**; **`9` unique audio IDs shared across `64` cues** (`85.9%` reuse); **`0/30` Pathways & `0/39` Weapons with unique runtime skill logic** (`419/678` herb moves templated); `15` pre-existing `Color3.fromRGB > 217` hits + `9` residual glow lines unverified in live Studio GPU |
| **5. Originality, Clean-Room IP & Test Discipline** | `20` | `15` | **`16`** | **`15/15` test suites passing** (`149/149` strict compile); **`49/49` runtime safety audit** (`0` legacy branching-node hits across `roblox/**/*.{luau,md}`); **`20/20` IP clean-room audit** (`113` Herbs + `158` contiguous Titles); `0` `InvokeClient`; `131/131` fuzz; `72/72` DataStore fault sim; `10k` 3-Sea Monte Carlo pass (`8.95s`); `6` permanent Sea 2/3 endgame Verits sinks added in code | **`-4`**: **Stale assertions in `s1..s3` sandbox harnesses** (`6–7` pre-5x / pre-remediation checks still fail JSON runs); `test_economy_montecarlo.py` does not yet model the new `ENDGAME_VERIT_SINKS` (`126.3M V|` unspent in sim); **`OCALE` `SKIPPED (NO_CREDENTIALS)`** (no live cloud run) |
| **TOTAL** | **`100`** | **`68`** | **`77`** | **`7.7 / 10` (`77 / 100`) — Hardened Headless Alpha** | **`-23` pts honestly held back for missing real assets, templated skill logic, missing toolchain, stale sandbox harnesses & unexecuted live engine soak** |

---

## Verified Wave 1–3 Fixes & Automated Test Evidence

### Automated Suite Status (`run_all_tests.py`, `15 / 15` Green)

Wave 3A ran `run_all_tests.py` (`114.8s`), confirming `13/15` suites passed immediately and the sole `2` failures were hardcoded `146` file-count assertions (`PhenomenaClockSchema.luau` raised `src/` from `146 -> 147`). After updating both counts to `147`, standalone verification passed:

| # | Suite | Verified Result |
| :---: | :--- | :--- |
| 1 | `1. Easy Gamepad UX` | **PASS** (`17/17` static + `40/40` Luau VM) |
| 2 | `2. Ability Cooldown Spec` | **PASS** (`79/79`) |
| 3 | `3. Runtime Safety Audit` (`sandbox_runtime_audit.py`) | **PASS** (`49/49`, `0` legacy branching-node hits across `roblox/**/*.{luau,md}`) |
| 4 | `4. Playtest Contract & Beta Flows` | **PASS** (all contracts + flows) |
| 5 | `5. Sandbox Mechanics` | **PASS** (`160/160`) |
| 6 | `6. W1-W6 Sandboxes & UI/UX Audit` | **PASS** (`6/6`; `w6` **`667/667`**, `28/28` surfaces avg `9.5/10`) |
| 7 | `7. Opaque-Box E2E (Tiers 1-4)` | **PASS** (`282/282`) |
| 8 | `8. Boot & All-21-Islands Horizon` | **PASS** (`21/21`) |
| 9 | `9. IP Cleanroom & Migration Audit` (`ip_cleanroom_audit.py`) | **PASS** (`20/20`, `113` Herbs + `158` Titles) |
| 10 | `10. Islands Atlas & Sea Map Boards` | **PASS** (`44/44`) |
| 11 | `11. Power Balance & Outliers` | **PASS** (`19/19`, monotonic tiers) |
| 12 | `12. Economy Monte-Carlo (10k)` | **PASS** (`8.95s`, 3-Sea `Lv 1 -> 4,650`) |
| 13 | `13. Studio Soak Diagnostics` | **PASS** (`39/39` + `1` advisory: `SeaRouterService`) |
| 14 | `14. Edge-Case Hardening & Binary Fuzz` | **PASS** (`131/131`) |
| 15 | `15. Headless DataStore Fault Sim` | **PASS** (`72/72`) |

### Wave 1 (`f1`–`f5`) & Wave 2 (`f6`) Key Verified Remediations

* **World / Naval (`f1`):** `EVAC_RAFT_Y_OFFSET = 6.5` (`Y = +2.50`, `+2.41` margin over `2.05x` crest), `0.12` safe-harbor damping on all `6` Phenomena, `buildVaultedPhenomena()` before `hydrateWorld()` (`6/6` skirts), `TargetSeaId` routing, `#11` Stone Turtle HRP `Y = 5.5` (`0` drift), `SpawnStreamGuard` canopy-exclusion retry + ground-contact polling, `PhenomenaClockSchema` canonical `ClockSync`, `SpawnedBoats` unified, `5s` recall lock + owner/ally checks, all `6` `SHIP_MODS` `statDelta` fields wired, server-issued wreckage UUID + `<= 32`-stud proximity + single-claim removal, `BuoyId` unique attributes, `SeaRouterService` lock-recovery hook.
* **Combat / Powers / Anim (`f2`):** Numeric `slot == 2`/`4` + `Slot2_`/`Slot4_` `InUseLock` alignment, `6.0s` post-Awakening ultimate floor, `ctx.powerId` + lethal-only Phoenix shield + `TwoWayPortal` auto-check in `tick(dt)`, monotonic Combat Style tiers (`tarot_grandmaster [C]` `92`/`97`), server-owned grapple `SwingEnd` + `SkySlam` via `applyPvpDamage`, M1 stamina check + `postureChip = 10` + `Feint` + `checkClash` + `MeleeHit` ctx fields, exact-boundary hit-stop fix in `AnimationController`, dynamic per-herb `comboHits` + `[F]` `AoEBurst` + `234/678` explicit `skillSpecs` (`44` unique sigs), `RaceRegistry.getActiveBuffSpec`.
* **Persistence / Security / Social (`f3`):** Mutex-serialized `savePlayer(): (boolean, string?)`, trading 2PC snapshot + rollback + re-save, single `60s` autosave loop, `4 Hz` `HealthChanged` throttle, parallel `24.0s` `BindToClose` `saveAll()`, `reacquireSessionLock`, `GLOBAL_MAX_LEVEL = 4650` / `GLOBAL_STAT_CAP = 4650` + per-sea helpers, `LeaveRing` / `2v2` consent / `MatchEnd` hardened, zero-sum Aura below `2.5M` floor, fail-closed `TextService` filtering + `SetOrderColor` leader RBAC, per-player `dummyComboByUser`, `TrialCitadelService` nil-char + `dirty` fixes, numeric group-rank ban guard + clamped LiveOps audit, `RemoteSanitizer` `Color3`/`CFrame` + `16,384B` cap, split `pvpCombatTagUntil`/`pveCombatTagUntil`.
* **Economy / Drops / Quests (`f4`):** Confirmed Rank 6/5/4 tonic gates on `mastery_scroll` and `DemigodRitual`, separated `transmutedShardsCount` from `brewedPotionsCareerCount`, valid Grade 0 relics (`relic_blasphemy_monocle`, `relic_prophecy_quill`), `VERITSBOOST -> VERITBOOST` dedupe, `loadFailed` guards on all `11` economy handlers + quests + alchemy, `QuestService.isPlayerNearQuestGiver` covering all `63` givers across Seas 1–3, `CharacteristicGrade` drop fix, `EquipmentStatAggregator` `70/70` BossAccessory (`fruitDmg -> herbDmg`) + `23/23` BoundRelic keys, `6` permanent Sea 2/3 `ENDGAME_VERIT_SINKS`.
* **UI / Gamepad / HDR (`f5`):** `ClockSync` + `isFiniteNumber` guards on `StarterSeaMapBoardController`, `TarosStyleSheet` semantic class expansion (`25/34` pure files, `51` remaining leaks in non-owned files), `WorldPulseWidget` `0` overflow + `CombatRecapWidget` `0` inline blocks, Hold-L2 live IAS `Sink = true` fix + PS glyph refresh + L3 CAS fallback, `EasyGamepadController` (`0` untracked) & `NavalTurretHUD` (`0` untracked) + `destroy()`, `TarosImpactCC` clamped `0.02 -> 0` + `EmissiveStrength <= 0.25`.
* **Cross-System Wiring (`f6`):** All `8` `ServiceDeps` callbacks wired in `MarqueeSetPieceService.init`, `GenreAction "PortalStep"` + `tick(dt)` wired, confirmed zero duplicate `60s` autosave / zero duplicate `SparringAction` / single `onHotbarUnequip`, `RaceActive [U]` wired to `RaceRegistry.getActiveBuffSpec`, `PhenomenaClockService.setCargoCleanupCallback` wired to `NavalCargoAndScrollService.clearCargoInRadius`, `tagPvpCombat`/`tagPveCombat` + `loadFailed` guards wired in `Main.server.luau`.

---

## Independent Disk & Asset Reality Audit (`2026-12-28`)

| Category | Measured Value | Status |
| :--- | :--- | :--- |
| `roblox/src/` | `147` files (`147/147` `--!strict`) / `76,276` LOC | Clean (`149/149` w/ `dev_tools/`) |
| `roblox/dev_tools/` | `2` files / `1,815` LOC (`dev.project.json` only) | Clean |
| `roblox/tests/` | `35` files / `42,488` LOC (`16` `.luau`, `19` `.py`) | Clean (`15/15` suites) |
| Require cycles | `0` (`486/486` requires resolved) | Clean |
| Modules > `1,200` LOC | `11` (`VfxController` `2,084` .. `NpcRigBuilder` `1,270`) | Deduction (`Pillar 1`) |
| `Enum.Material.Neon` / legacy `Sound` / `InvokeClient` | `0` / `0` / `0` | Clean |
| Matte `Color3.fromRGB > 217` in `src/` | `15` (`AllyService.luau` 13, `PhenomenaClockService.luau:184`, `PathwaySanctumConfig.luau:111`) | Pre-existing hygiene item (`Pillar 4`) |
| Residual `LightEmission > 0` / `Brightness > 1.0` | `9` lines (`0` violations > caps; unverified in live Studio GPU) | Unverified live (`Pillar 4`) |
| `TarosStyleSheet` inline overrides (outside `else`) | `51` across `9/34` client files (`25/34` pure; `113` `else` fallbacks) | Deduction (`Pillar 3`) |
| Untracked `:Connect()` in gamepad/helm modules | `1` (`EasyGamepadUINavigator.luau:300`; other 3 modules `0`) | Minor deduction (`Pillar 3`) |
| Uploaded R15 animation clips (`rbxassetid://`) | `0 / 28` (`28/28` procedural fallback); `0 / 21` unique Beast clips | Major deduction (`Pillar 4`) |
| Unique audio `rbxassetid://` IDs | `9` across `64` cues (`85.9%` reuse; `10` repo-wide) | Major deduction (`Pillar 4`) |
| Runtime-unique power logic | `0 / 30` Pathways, `0 / 39` Weapons, `234 / 678` Herb moves (`419` templated) | Major deduction (`Pillar 4`) |
| Rokit toolchain (`rokit.toml`) | `0 / 11` pins (`13` missing binaries incl. `rokit`, `rocale-cli`); `globalTypes.d.luau = false` | Deduction (`Pillar 1 & 2`) |
| Open Cloud Luau Execution (`OCALE`) | `SKIPPED (NO_CREDENTIALS)` | Unverified live (`Pillar 2 & 5`) |

---

## Remaining Gaps & Concrete Path to `90+ / 100`

| Priority | Action Needed | Pillar Unlocked | Estimated Gain |
| :---: | :--- | :---: | :---: |
| **P0** | Upload & bind `28` real R15 `rbxassetid://` clips + unique Beast morph clips; replace `9` shared audio IDs with ~`40+` distinct foley recordings (`asphalt.toml`) | Pillar 4 | `+5` |
| **P0** | Run live `OCALE` staging soak (set `RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID`) + `dev_tools` `9`-check Studio GPU & mobile emulator soak | Pillars 2, 4, 5 | `+4` |
| **P1** | Author distinct runtime skill specs/handlers for `30` Pathways, `39` Weapons, and remaining `419` templated Spirit Herb moves | Pillar 4 | `+3` |
| **P1** | Install Rokit CI binaries (`rojo`, `luau-lsp`, `selene`, `stylua`, `globalTypes.d.luau`) and build all `5` `.rbxl` place files | Pillars 1, 2 | `+2` |
| **P2** | Clear remaining `51` inline `TarosStyleSheet` overrides (`9/34` files), `15` matte `Color3.fromRGB > 217` hits, `1` untracked `Connect` (`EasyGamepadUINavigator:300`), and configure `AdminWhitelist.luau` live `GROUP_ID` | Pillars 1, 3 | `+2` |
| **P2** | Refresh stale assertions in `s1_world_naval.py`, `s2_combat_powers.py`, `s3_economy_rbac.py`, and add `ENDGAME_VERIT_SINKS` to `test_economy_montecarlo.py`; split top >1,200-LOC modules & wire `Actor` `WorkerScript` templates | Pillars 1, 2, 5 | `+3` |
