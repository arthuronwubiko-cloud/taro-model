# Hackathon Judge Evaluation Dossier — `/roblox` (Roblox Studio `Luau` / `Rojo`)

> **Codebase Snapshot (Wave 4–5 Verified Local Baseline, `2026-12-29`):** **`192`** `--!strict` `src/` modules (`90,352` LOC) + **`3`** `--!strict` `dev_tools/` scripts (`1,864` LOC) = **`195`** files (**`92,216` LOC**, **`0`** files ≥ `1,200` LOC, max `1,157`) • **`38`** test files (`43,375` LOC) • **5× scaled `63`-island atlas** (`>= 3,499.8` stud clearance) • **Verified Gates (`#315`):** **`18/18`** suites PASS (`125.99s`), **`selene 0/0`**, **`stylua rc=0`**, **`5/5`** `.rbxl` built (`rojo 7.8.1`), **`0`** require cycles, **`49/49`** runtime safety, **`20/20`** IP clean-room, **`0/43`** `TarosStyleSheet` consumer leaks, **`0`** `Neon`/`RGB>217`/legacy `Sound`/`InvokeClient`.  
> **Judge Persona:** Principal Roblox Engine Architect & Independent Hackathon Judge. Synced **1:1** with [HACKATHON_CRITIQUE.md](HACKATHON_CRITIQUE.md). Strictly capped **`<= 86 / 100`** (`Pillar 4 <= 13 / 20`) due to zero live Roblox Studio GPU or `OCALE` DataModel captures.

---

## Executive Verdict

* **Honest Hackathon Score:** **`8.3 / 10`** (**`83 / 100`** weighted — up from `51/100` pre-fix and `77/100` Wave 3A; prior self-claim was `99/100`).
* **Placement Tier:** **Strong Hardened Alpha — Conditional Finalist (Gated on Live Studio Proof, Open Cloud Asset Uploads & Strict-V2 LSP Cleanup).**
* **Why `83 / 100` (Strictly Capped `<= 86 / 100`):**
  1. **`0` live Roblox Studio GUI / GPU frames & `OCALE = SKIPPED (NO_CREDENTIALS)`** (`RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID` absent), plus **untested physical Xbox/DualSense & `800×360` mobile hardware**.
  2. **`local_preview` CC0 assets NOT published to Open Cloud `rbxassetid://`:** `8/8` `.wav` sprite sheets, `49/49` `.rbxmx` clips, `5/5` PBR PNGs, and `5/5` UI PNGs have empty `assetId = ""` / local `rbxasset://` URIs only → live fallback remains **`0/28` uploaded R15 + `0/21` unique Beast clips** and **`9` shared audio IDs across `64` cues (`85.9%` reuse)**.
  3. **`luau-lsp 1.71.0` strict-V2 fails (`rc=1`):** **`lines=1507, type_errors=866, syntax_errors=0, parse_errors=0`**.
  4. **Templated move overlap inside the `936` specs:** `30/30` Pathways share `6` `(statusTag, hasHeal)` runtime signatures; `39/39` Weapons collapse into `4` category phase buckets (`12` `(bucket, tag)` sigs); `50/113` Spirit Herbs share 1 default 6-move signature (`419/678` pure template).
  5. **Residual config, polish & harness drift:** `AdminWhitelist.luau:10` ships `GROUP_ID = 0` & empty `LEAD_DEV_USER_IDS` (while crediting Owner `UserId = 3696431759`!), `7` residual `LightEmission`/`Brightness > 1.0` lines unverified live, `78` `else`-fallback style writes, Day-1 promo codes (`35,000 V|`, `775 T`, `25,000 Aura`), `8` missing optional Rokit binaries, and stale hardcoded findings inside `s1..s3` JSON (`s3` reports `0 FATAL / 11 HIGH / 8 MED / 7 LOW` despite live `src/` fixing most entries!).

---

## Master `100`-Point Honest Hackathon Rubric (Synced 1:1 with `HACKATHON_CRITIQUE.md`)

| Judging Pillar | Max | Prior Claimed | Pre-Fix | Wave 3A | **Wave 4–5** | Explicit Deductions |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **1. Systems Architecture & Security** | `20` | `20` | `9` | `17` | **`18`** | **`-2`**: `luau-lsp` `866` type errors (`rc=1`); `GROUP_ID = 0` / empty `LEAD_DEV_USER_IDS` (Owner `3696431759` credited); `8` optional Rokit binaries missing. |
| **2. World, Naval, Streaming & Multi-Place** | `20` | `20` | `11` | `17` | **`17`** | **`-3`**: `0` live Studio streaming/buoyancy/waterfall/`TeleportAsync` runs; `s1` `1 MED` + `2 SIMULATED_FAIL`; `OCALE` `SKIPPED`. |
| **3. Cross-Platform UX (Desktop / Mobile / Gamepad)** | `20` | `20` | `12` | `16` | **`18`** | **`-2`**: `0` physical Xbox/DualSense or `800×360` phone tests; `78` `else`-fallback inline writes; `w6` `667/667` (`9.50` avg) is mock-only. |
| **4. Game Feel, Anim & Audio/Visual Craft** | `20` | `19` | `10` | `11` | **`12`** *(Cap ≤13)* | **`-8`**: `0` live GPU frames; `0` Open Cloud `rbxassetid://` uploads (`0/28` R15, `0/21` Beast, `9` audio IDs / `64` cues); templated `936`-move overlap; `7` residual glow lines unverified live. |
| **5. Originality, Economy, Clean-Room IP & Tests** | `20` | `20` | `9` | `16` | **`18`** | **`-2`**: `OCALE` `SKIPPED`; stale hardcoded `s1..s3` findings; Day-1 promo stack (`35,000 V|`). |
| **TOTAL** | **`100`** | **`99`** | **`51`** | **`77`** | **`83 / 100`** | **`-17` pts deducted honestly; hard ceiling `<= 86 / 100` enforced.** |

---

## Live Verified Metrics Table (`#315`, `2026-12-29`)

| Metric | Verified Value | Status |
| :--- | :--- | :--- |
| `roblox/src/` | `192` files (`90,352` LOC: `client=45/22,607`, `replicatedFirst=1/475`, `server=69/33,834`, `shared=77/33,436`) | `100%` `--!strict` |
| `roblox/dev_tools/` | `3` files (`1,864` LOC: `dev.project.json` only, `StudioSoakVisualChecks` mounted) | `100%` `--!strict` |
| Total production + dev Luau | **`195` files / `92,216` LOC** (`tests`: `38` files / `43,375` LOC) | Max file: `1,157` LOC (`0` ≥ `1,200`) |
| `rojo` builds (`rojo 7.8.1`) | `5/5` `.rbxl` (`default`, `sea1`, `sea2`, `sea3`, `dev`) + `sourcemap.json` | **PASS** (`error_count=0`) |
| `selene` / `stylua` | `selene`: **`0` errors, `0` warnings, `0` parse** • `stylua`: **`rc=0`** | **PASS** |
| `luau-lsp 1.71.0` (strict-V2) | `rc=1` — **`lines=1507, type_errors=866, syntax_errors=0, parse_errors=0`** | **DEBT (`P1`)** |
| `run_all_tests.py` | **`18/18` suites PASS** (`0` failed, `125.99s`) | **PASS** |
| `s1_world_naval.json` | `14 SIMULATED_PASS, 2 SIMULATED_FAIL`, `findings=1` (`1 MED`), `Bands 0→6` PASS | Re-test stale edges |
| `s2_combat_powers.json` | `4/4` PASS, `54/54` assertions, `findings=3` (`2 HIGH / 1 LOW`, pre-`SkillPhaseExecutor`), `0/28` R15, `0/21` Beast | Asset + diversity gap |
| `s3_economy_rbac.json` | `16.23s`, `findings=26` (`0 FATAL, 11 HIGH, 8 MED, 7 LOW` — **stale hardcoded entries; live `src/` fixed most**) | Harness staleness |
| `s4_ui_perf_static.json` | `6 PASS, 1 FAIL, 2 PARTIAL, 1 MOCK_ONLY`, `w6=667/667 avg=9.5`, `s4_vm=19/19`, `0/43` StyleSheet leaks (`78` `else`), `cycles=0`, `IP=20/20`, `9` audio IDs/`64` cues | Asset + OCALE gap |
| `sync_assets_dual.py --install-studio-content` | `rc=0` (`platform=Linux, ok=True, running_players=0`, `#4995885` guard active) | **Local preview only** |
| `headless_ocale_soak.py --dry-run` | `rc=0` (`status=dry_run, credentials_configured=false`, `0` cloud quota burned) | **`SKIPPED` live** |
| Locked Invariants | `0` `Neon` • `0` `RGB>217` • `0` legacy `Sound` • `0` `InvokeClient` • `0` creatures/voices • `0` forbidden legacy branching-graph terms • `0` client `PostSimulation` visual hooks • `49/49` safety • `ISLAND_SIZE_MULTIPLIER = 5` • `OWNER_USER_IDS = { [3696431759] = true }` | **CLEAN** |

---

## Wave 1–5 Credit Summary

* **Wave 1–3 (`f1`–`f6`):** Closed all `7` original `FATAL` exploits (2PC trading rollback, `LeaveRing`, wreckage UUID/proximity, zero-distance cargo, numeric `slot == 2/4` awakenings, `16` Marquee Set-Pieces wiring, `GLOBAL_MAX_LEVEL = 4650`), fixed `CharacteristicGrade` drops, Rank Tonic Gates, fail-closed `TextService`, leader-only `SetOrderColor`, `QuestService` 63-NPC proximity, `RemoteSanitizer` finiteness, `VERITSBOOST` alias, `0` `RGB>217` matte leaks, and `5×` island scaling (`63` islands).
* **Wave 4–5 (Architectural & Polish Upgrades):** Split all `11` >`1,200`-LOC god-files down to **`0` files ≥ `1,200` LOC** (`192` `src/` + `3` `dev_tools/`); reached **`0/43` `TarosStyleSheet` consumer leaks** & **`0` untracked `:Connect()`** across all `4` gamepad/helm modules; built **`SkillPhaseExecutor.luau` + `SkillPhaseSpatialDispatch.luau` + `WeaponSkillSpecs.luau`** (`936/936` moves, `14` primitives, `StatusTagLedger`), **`CrowdCombatDirector.luau`** (`2`-token + `360ms` stagger + `450ms` `ThreatArcSync`), **`CombatCameraController.client.luau`** (`PreRender` only, `5`-ray whisker, trauma² shake, clock-margin watchdog), **`SpatialAudioPool.luau`** (`24`-slot new Audio API), **`JointAdapter.luau`** (Feb-2027 AJU defense), **`FrozenMeshArchetypeCache.luau`** (`59+` archetypes + `StudioLazyBake`), **`IslandPoissonPlanner.luau`** (Bridson 2D `4×4`-st mask), **`LightingCalibrationController.client.luau`** (Oklab, `Bloom 2.40`), **`ParallelActorTemplate/WorkerScript.server.luau`**, **`EndgameVeritSinkService.luau`** (`Standard p50` final Verits `25.2M` = `9.9%` unspent), **`StudioSoakVisualChecks.luau`** (`14`-check soak + `TargetSeaId` switcher), local CC0 asset generator (`8` `.wav`, `49` `.rbxmx`, `5` PBR, `5` UI PNGs), **`selene 0/0`**, **`stylua rc=0`**, and **`5/5` `.rbxl` builds**.

---

## Ranked Path to `92+ / 100`

| Priority | Action | Est. Gain |
| :---: | :--- | :---: |
| **P0** | Run `rojo serve roblox/dev.project.json` → `14`-check live Studio soak (`TargetSeaId = 1/2/3`), capture Future Lighting GPU frames + `800×360` Device Emulator + physical Xbox/DualSense test | **`+4`** *(lifts cap)* |
| **P0** | Publish CC0 packs (`8` `.wav`, `49` `.rbxmx`, `5` PBR, `5` UI PNGs) via `sync_assets_dual.py --publish` / `asphalt` to replace empty `assetId = ""` strings | **`+3`** |
| **P1** | Run live `OCALE` staging soak (set `RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID`) & populate `GROUP_ID` / `LEAD_DEV_USER_IDS` in [AdminWhitelist.luau](src/server/AdminWhitelist.luau#L8-L10) | **`+2`** |
| **P1** | Clear **`luau-lsp 1.71.0`** strict-V2 (`866 → 0` type errors) | **`+1.5`** |
| **P2** | De-template `30` Pathways, `39` Weapons & `50/113` default Herbs; refresh stale `s1..s3` assertions; trim Day-1 promo stack (`35,000 V|`); convert `78` `else`-fallbacks to tokens | **`+2.5`** |
