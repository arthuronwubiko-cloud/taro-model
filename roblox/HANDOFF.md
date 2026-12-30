# Legends of the Taros (Roblox / Luau / Rojo) — Developer Project Handoff

> **Scope:** Strictly the **Roblox Studio (`Luau` / `Rojo`)** codebase under `roblox/` (**First Sea `Lv 1–1,850`**, **Second Sea `Lv 1,850–3,250`**, **Third Sea `Lv 3,250–4,650`**).  
> **Strict Isolation:** Do **NOT** touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.  
> **Git State:** Post-fix Omni changes sit **local / uncommitted / unpushed** on top of `02047bf` (`origin/main`) — **do NOT commit or push until explicitly instructed**.  
> **Read These 4 Files First:** [HANDOFF.md](HANDOFF.md) • [HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md) • [HACKATHON_CRITIQUE.md](HACKATHON_CRITIQUE.md) • [ROBLOX_FEATURES_LIST.md](ROBLOX_FEATURES_LIST.md).

---

## 1. Current Verified Local State (`2026-12-30`, Post-Fix Verification `#369`)

| Metric | Verified Value |
| :--- | :--- |
| **Base Commit (`origin/main`)** | `02047bf` (all Omni + post-fix wiring edits sit in the local working tree, unpushed) |
| **Luau Source Footprint** | **`201`** `--!strict` `src/` (`97,923` LOC: `client=48/23,871`, `replicatedFirst=1/483`, `server=72/37,806`, `shared=80/35,763`) + **`3`** `--!strict` `dev_tools/` (`1,870` LOC) = **`204` `--!strict` `.luau` files / `99,793` LOC** |
| **File Size Cap (`< 1,200` LOC)** | **PASS — `0` offenders across `204` files** (max: `CombatService.luau` at **`1,193` LOC**, `EnemyAIServer.luau` at **`1,186` LOC**, `BeastRigGeometry.luau` at `1,169` LOC — note tight `7`/`14`-line headroom on top 2!) |
| **Strict-V2 Typing (`luau-lsp 1.71.0`)** | **PASS — `0` TypeErrors across `src/` + `dev_tools/`** (`LuauSolverV2`, `globalTypes.d.luau` + `sourcemap.json`) |
| **Lint / Format / Build** | **`selene 0.33.0`:** `0` errors / `0` warnings • **`stylua 2.7.0 --check`:** `rc=0` • **`rojo 7.8.1`:** **`5/5` `.rbxl` built** (`default`, `sea1`, `sea2`, `sea3`, `dev`) + `roblox/sourcemap.json` |
| **Automated Test Suites** | **`19/19` suites PASS** (`0` failed, `116.41s`, `39` test files / `44,422` LOC) — incl. Suite #3 `sandbox_runtime_audit.py` (`49/49`), Suite #4 `sandbox_playtest_sim.py` (`161/161` static contracts, `26/26` VM beta flows), Suite #9 `ip_cleanroom_audit.py` (`20/20`), `test_islands_and_mapboards.py` (`44/44`), Suite #19 `test_definitive_omni_craft.py` (`22/22`); `headless_check.py` **`ok: true`** (`146.42s`) |
| **Remotes & StyleSheet Purity** | **`53` reliable + `4` unreliable remotes** (`Remotes.luau`, incl. `"DialogueSync"` & `"CutsceneSync"`) • **`0/46` `TarosStyleSheet` consumer leaks** (`100%` file purity; `79` `else`-fallback writes remain) |
| **Installed Toolchain (`rokit.toml`)** | **`7/11`** pinned binaries in `~/.rokit/bin`: `rojo 7.8.1`, `luau-lsp 1.71.0`, `selene 0.33.0`, `stylua 2.7.0`, `lune 0.11.2`, **`asphalt 2.0.2`**, **`rbxoc 0.8.0`** (+ `.cache/types/globalTypes.d.luau`); `6` optional binaries absent (`rokit`, `wally`, `wally-package-types`, `rocale-cli`, `jest-roblox-cli`, `bedrock`) |
| **Cloud Dry-Runs (`0` Quota)** | `sync_assets_dual.py --cloud-dry-run --json`: **`ok: true`, `pending_sync_count: 67`, `cloud_quota_used: 0`** (`8` `.wav`, `49` `.rbxmx`, `10` `.png`; non-clobbering `asphalt_*` basenames) • `headless_ocale_soak.py --dry-run`: `status: "dry_run"`, `delegated_cli: ~/.rokit/bin/rbxoc`, `credentials_configured: false` (`roblox/.env` absent) |
| **Owner Whitelist & Auto-Mastery** | **`OWNER_USER_IDS = { [3696431759] = true }`** ([AdminWhitelist.luau:7](src/server/AdminWhitelist.luau#L7)); `DeveloperArsenalService.ensureAdminFullMasteryAndEquip` wired in [PlayerDataService.luau:675,747](src/server/PlayerDataService.luau#L675) & [LoadoutExclusivityService.luau](src/server/LoadoutExclusivityService.luau) (`GROUP_ID = 0` & `LEAD_DEV_USER_IDS = {}` pending prod staff setup) |
| **Adversarial Sandboxes (`s1..s4`)** | **`0 FATAL` across all 4:** `s1` **`16/16` `SIMULATED_PASS` (`0` findings)** • `s2` **`54/54` (`0` findings)** • `s3` **`0 FATAL / 0 HIGH / 1 MED / 0 LOW`** (`MED: rbac_config`) • `s4` **`0 FATAL / 1 HIGH / 2 MED / 1 LOW`** (`9` SFX IDs, `OCALE`, `7` glow lines, `rokit` `7/11`) |
| **Honest Hackathon Rating** | **`85 / 100` (`8.5 / 10`) — Near-Ceiling Hardened Headless Alpha** ([HACKATHON_JUDGE_RATING.md](HACKATHON_JUDGE_RATING.md), strictly capped `<= 86/100` & Pillar 4 `12/20 <= 13/20` until Studio GPU + Open Cloud `67/67` assets + live `OCALE` land) |

---

## 2. Quick-Start Prompt (Copy-Paste Into Your Local Desktop Agent)

```text
Read roblox/HANDOFF.md, roblox/HACKATHON_JUDGE_RATING.md, and roblox/HACKATHON_CRITIQUE.md first.
Stay strictly inside roblox/ (do NOT touch site/, vercel.json, lotm_vertical_slice/, or .agents/).
Do NOT commit or push unless I explicitly say "push".
1. Close the 3 small pre-publish hooks in roblox/HANDOFF.md Section 5 (P1): make GeneratedAssets/{audio,pbr,animations,ui_atlases}.luau lazily merge asphalt_*.luau outputs so live `asphalt sync cloud` IDs activate automatically, bind NPC prompts to trigger DialogueAction("Start") / DialogueService.startDialogue, and add an ally mount trigger calling BeastRigBuilder.mountAllyOnBeast (keep every file < 1,200 LOC!).
2. Run `PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_check.py` (confirming ok: true, 0 luau-lsp V2 errors, 19/19 suites).
3. Close standalone RobloxPlayer (#4995885), install local CC0 preview content with `python3 roblox/scripts/sync_assets_dual.py --install-studio-content`, and start `rojo serve roblox/dev.project.json` so I can run the 14-check Studio soak across TargetSeaId 1/2/3 and capture GPU screenshots.
```

---

## 3. Exact Terminal Commands (Run From Repo Root)

### A. Master Headless CI & Adversarial Sandbox Gates
```bash
# Master single-JSON CI gate (rojo 5/5 .rbxl, luau-lsp 0 V2 errors, selene 0/0, stylua rc=0, max_loc_1200, 19/19 suites)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_check.py

# All 19 automated test suites directly (~116s)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/run_all_tests.py

# Fast runtime-safety & clean-text guardrail audit (49/49 checks)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/sandbox_runtime_audit.py

# All 4 adversarial sandboxes (writes fresh JSON to roblox/tests/hackathon_sandbox/results/)
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s1_world_naval.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s2_combat_powers.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s3_economy_rbac.py
PYTHONDONTWRITEBYTECODE=1 python3 roblox/tests/hackathon_sandbox/s4_ui_perf_static.py
```

### B. Desktop Roblox Studio Sync (`rojo serve dev.project.json` + `StudioSoakRunner`)
```bash
# 1. Install all 67 local CC0 preview assets into Studio Content (CLOSE RobloxPlayer / RobloxPlayerBeta first — Bug #4995885!)
python3 roblox/scripts/sync_assets_dual.py --install-studio-content --dry-run
python3 roblox/scripts/sync_assets_dual.py --install-studio-content
# Windows copy fallback if symlinks are blocked:
python3 roblox/scripts/sync_assets_dual.py --install-studio-content --copy

# 2. Serve the Dev place (mounts dev_tools/StudioSoakRunner, StudioSoakHUD & StudioSoakVisualChecks Checks 10-14)
rojo serve roblox/dev.project.json

# Production place descriptors (StreamingEnabled=true, RejectCharacterDeletions=Enabled, IAS=Enabled):
rojo serve roblox/sea1.project.json   # Sea 1 (TargetSeaId = 1, matches default.project.json)
rojo serve roblox/sea2.project.json   # Sea 2 (TargetSeaId = 2)
rojo serve roblox/sea3.project.json   # Sea 3 (TargetSeaId = 3)
```
1. In **Roblox Studio**: open an empty place → **Plugins → Rojo → Connect** (`localhost:34872`).
2. Enable **Game Settings → Security → Enable Studio Access to API Services**.
3. Press **Play** (Studio playtest auto-authorizes Owner `3696431759` / `STUDIO_LOCAL_OWNER_FALLBACK = true`, triggering `ensureAdminFullMasteryAndEquip`).
4. Click **`[RUN 1-CLICK STUDIO SOAK]`** in the top-right `StudioSoakHUD` pill (`RunService:IsStudio()` + `Workspace.DevTestingMode == true`) to execute all **`14` checks** (Checks 1–9 core + Checks 10–14 visual/Poisson/camera/audio/AJU/matte-HDR/`800×360` HUD).
5. Use the `StudioSoakHUD` **`TargetSeaId` (`1` / `2` / `3`)** switcher to re-run across Seas 1–3 and copy the **`[STUDIO_SOAK_RESULT]`** JSON line from Studio Output.
6. Visually inspect `#0 Tarot Sanctuary`, `#1 North Docks`, `#2 Seagull Lighthouse`, `#11 Stone Turtle`, and `#16 Skyfall Trench` for `RuntimeFilmicLut`, `Future` lighting (`Bloom 2.40`), SDF meshes, evac raft wave clearance, and the `7` residual `LightEmission`/`Brightness` lines.
7. Test **Device Emulator (`800×360`)** and a **physical Xbox / DualSense controller** (`Hold L2` IAS `Sink`, `R2` auto-combo, PS glyph swap, `L3` cruise, Virtual Cursor cleanup).

### C. Open Cloud Asset Sync (`asphalt`) & `OCALE` Staging Soak
> [!NOTE]
> `roblox/asphalt.toml` now safely covers all **`67`** CC0 assets (`[inputs.audio]`, `[inputs.pbr]`, `[inputs.animations]`, `[inputs.ui]`) and writes to separate `GeneratedAssets/asphalt_{audio,pbr,animations,ui}.luau` basenames so it will **not** clobber the hand-typed wrapper modules. Before running a live publish, add a lazy `pcall(require, script.Parent:FindFirstChild("asphalt_*"))` merge inside `GeneratedAssets/{audio,pbr,animations,ui_atlases}.luau` so runtime code immediately adopts the published `rbxassetid://` IDs!

```bash
# Create roblox/.env locally (gitignored — NEVER commit secrets!):
#   ASPHALT_API_KEY=<Open Cloud Assets Write key for Creator 3696431759>
#   RBXOC_API_KEY=<Open Cloud Luau Execution key>
#   STAGING_UNIVERSE_ID=<staging universe id>
#   STAGING_PLACE_ID=<staging place id>

# Zero-quota dry-runs (safe without .env):
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/sync_assets_dual.py --cloud-dry-run --json
PYTHONDONTWRITEBYTECODE=1 python3 roblox/scripts/headless_ocale_soak.py --dry-run

# Live Open Cloud publish (after adding ASPHALT_API_KEY & wrapper merge):
(cd roblox && asphalt sync cloud)
# Note: pure-Python `sync_assets_dual.py --publish` uploads assets but does not write back LRO asset IDs; prefer `asphalt sync cloud`.

# Live OCALE staging DataModel soak (after populating RBXOC_API_KEY + STAGING_* IDs):
python3 roblox/scripts/headless_ocale_soak.py
```

---

## 4. Owner `3696431759` & RBAC Deployment Notes

* **Seeded Owner:** [AdminWhitelist.luau:7](src/server/AdminWhitelist.luau#L7) locks `OWNER_USER_IDS = { [3696431759] = true }` and [asphalt.toml:7-9](asphalt.toml#L7-L9) targets `[creator] type = "user", id = 3696431759`. `game.CreatorId` is also auto-authorized in `AdminRBACService`.
* **Automatic Admin Mastery & Equip:** [DeveloperArsenalService.luau:77-155](src/server/DeveloperArsenalService.luau#L77-L155) (`ensureAdminFullMasteryAndEquip`) runs on profile load ([PlayerDataService.luau:675](src/server/PlayerDataService.luau#L675)), respawn (`L747`), and loadout swap, granting eligible admins `600` Mastery on Slot `[2]` (`DevFruit_Shinmei` or chosen Herb) and Slot `[4]` (`DevPathway_SkyCrown` @ Rank `0` or chosen Pathway @ Rank `1`) + Rank V `*` awakenings while strictly stripping tampered dev IDs from public players and excluding FTUE mock UserIds `101`/`201`.
* **Pre-Launch Staff Config Still Required:** Populate real `GROUP_ID` and `LEAD_DEV_USER_IDS` in [AdminWhitelist.luau:8-10](src/server/AdminWhitelist.luau#L8-L10) before scaling public servers (currently `GROUP_ID = 0`, flagged by `s3` `MED: rbac_config`).

---

## 5. Prioritized Remaining Backlog (Post-Fix `#369` Reality)

> **Completed in `#362–#369`:** PvP spatial dispatch (`cone`/`tether`/`debuff`/`knockback`/`P14`), `9/9` `ExactHitboxSolvers` result consumption + jumpable `H = 3.2` rings, `addBuff` + `P05`/`P12`/`P13`/`P16`, `WeaponSkillSpecs` + closed-form `CombatDamagePipeline` + Dual-Meter `BeastRigBuilder`, declared `"DialogueSync"` + `DialogueTypewriter` + `CombatAnimGraphBuilder` + Boss intro cutscenes, `s1` `16/16` (`6/6` map pavilions + `+1.87` st Maelstrom evac raft + Phenomenon damping), `s2` `54/54` (`0` findings), `ParallelWorkerPool` Actor double-buffer swap, `BoatService:824-831` `FireCannon` finite check, and `asphalt.toml` `67/67` non-clobbering basenames.

### P0 — Required to Lift Hard Caps (`85 -> 92+ / 100`)
- [ ] **Desktop Studio `14`-Check Soak & GPU Visual Captures:** Run `StudioSoakRunner` (`TargetSeaId = 1, 2, 3`), capture 60 FPS Studio GPU evidence (`RuntimeFilmicLut`, `Future` lighting `Bloom 2.40`, SDF meshes, evac raft height, and all `7` residual `LightEmission`/`Brightness` lines: `QuestAndApothecaryUI:144`, `BeastRigBuilder:754`, `BeastRigGeometry:920`, `NpcRigBuilder:768`, `WildHerbTreeService:106,127`, `ProceduralShipBuilder:695`), and test physical Xbox/DualSense + `800×360` Device Emulator.
- [ ] **Publish All `67` CC0 Assets to Open Cloud `rbxassetid://`:** Wire the `asphalt_*.luau` consumer merge in `GeneratedAssets/{audio,pbr,animations,ui_atlases}.luau` (see P1 below), add `ASPHALT_API_KEY` to local `roblox/.env`, and run `(cd roblox && asphalt sync cloud)` to eliminate `0/28` R15, `0/21` Beast, `0/5` UI, and `9`-ID (`85.9%` reuse) audio fallbacks.
- [ ] **Live `OCALE` Staging Soak:** Populate `roblox/.env` (`RBXOC_API_KEY`, `STAGING_UNIVERSE_ID`, `STAGING_PLACE_ID`) and pass `python3 roblox/scripts/headless_ocale_soak.py` against a real staging place.

### P1 — Final Pre-Publish Wiring & Ops Gaps
- [ ] **Merge `asphalt_*.luau` Into `GeneratedAssets/*.luau` Wrappers:** Add lazy `pcall(require, script.Parent:FindFirstChild("asphalt_*"))` overrides inside `GeneratedAssets/{audio,pbr,animations,ui_atlases}.luau` so live `asphalt sync cloud` IDs automatically populate runtime `assetId` / `uri` fields.
- [ ] **Bind Live Entrypoints for Dialogue DAG & 4-Ally Beast Mounts:** Trigger `DialogueService.startDialogue` / `DialogueAction { action = "Start" }` from NPC prompts (or Quest modal "Talk" button), and add a mutual-ally `ProximityPrompt` / remote calling `BeastRigBuilder.mountAllyOnBeast` ([BeastRigGeometry.luau:1074](src/server/BeastRigGeometry.luau#L1074)).
- [ ] **Production RBAC (`s3` `MED: rbac_config`):** Set real `GROUP_ID` and `LEAD_DEV_USER_IDS` in [AdminWhitelist.luau:8-10](src/server/AdminWhitelist.luau#L8-L10) (preserving Owner `3696431759`).

### P2 — Hygiene, Headroom & Harness Polish
- [ ] **LOC Ceiling Headroom:** `CombatService.luau` (`1,193` LOC) and `EnemyAIServer.luau` (`1,186` LOC) sit within `7–14` lines of the `1,200` LOC cap — extract a small helper before adding new features to either file.
- [ ] **UI Fallbacks & `s4` Diagnostics (`s4` `LOW`):** Tokenize the remaining `79` `else`-fallback inline style writes (`HotbarAndBarsUI: 18`, `EasyGamepadController: 13`, `CombatRecapWidget: 11`, `WorldPulseWidget: 8`); remove the stale `PbrPalette (Brightness=2.4)` / `1.65` hardcoded string in [s4_ui_perf_static.py:716](tests/hackathon_sandbox/s4_ui_perf_static.py#L716) and fix `-1.0px` `smallest_rank_pill_w` in [s4_ui_perf_static.luau:1171](tests/hackathon_sandbox/s4_ui_perf_static.luau#L1171); optionally install the `6` absent Rokit binaries or offload `ParallelWorkerPool.runBatchTargetScan`.

---

## 6. Non-Negotiable Guardrails

- **Strict Isolation:** Edit **ONLY** under `roblox/` (never touch `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`).
- **Git Policy:** Keep changes local until the user explicitly requests a commit or push.
- **Locked Invariants:** `100%` `--!strict`, `< 1,200` LOC per file, `luau-lsp 1.71.0` `0` V2 TypeErrors, `selene 0/0`, `stylua rc=0`, `0` `Neon`, `0` `RGB > 217`, `0` legacy `Sound`, `0` `InvokeClient`, `0` creatures/voices, `0` forbidden branching-graph terms across `roblox/**/*.{luau,md}`, flat sibling `InputContext`s, never bind `ButtonStart`/`ButtonSelect`, and keep `19/19` suites + `49/49` runtime safety + `20/20` IP clean-room green.
