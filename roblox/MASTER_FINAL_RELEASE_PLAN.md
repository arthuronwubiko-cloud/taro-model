# Master Final Release Plan — `/roblox` (`taro-master-all-in-one-finisher`)

> **Swarm Name:** `taro-master-all-in-one-finisher`  
> **Mandatory Agent Tier:** **100% `gemini-helium-high`** (all builders, verifier, and independent principal judge; zero downgrades)  
> **Strict Isolation:** ONLY `roblox/` and `.github/workflows/roblox-ci.yml`. Zero edits to `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.  
> **Production Module Count Preserved:** Exact `140` `--!strict` `.luau` modules in `roblox/src/`; `2` dev-only scripts in `roblox/dev_tools/` mounted exclusively in `roblox/dev.project.json`.

---

## Locked `/grill-me` Decisions
1. **3-Sea Economy Monte-Carlo (`Lv 1 → 4,650`):** Keep First Sea (`Lv 1–1,850`) locked; tune ONLY Sea 2/3 quest XP or sink curves (`QuestGiverAtlas.luau` Sea 2/3) if any Sea 2/3 band drifts outside `1.25x–3.50x` faucet/sink or flat actions/level.
2. **Boss Ground Telegraphs & `AdminWhitelist.luau`:** Use matte **Amber Border Ring** (`ParryWindow` — `0.28s` `R`-Parryable) vs. matte **Crimson Directional Wedge/Ring** (`GuardBreak` — unparryable Dash/Air-Step evade), matte `SmoothPlastic` (`RGB <= 217`, `0` `Neon`); keep `AdminWhitelist.luau` on `game.CreatorId` auto-Owner + live-server startup warning.
3. **Live Studio Soak Execution:** Roblox Studio MCP is not connected to this remote Linux VM; upgrade `roblox/dev_tools/StudioSoakRunner.server.luau` + `StudioSoakHUD.client.luau` + `test_studio_soak_diagnostics.py` to cover `T25–T28`, Boss telegraphs, and `21`-Beast tracks, and keep the Principal-Judge score strictly honest on shipped evidence.

---

## Non-Colliding `Helium High` Swarm Topology

### Wave 1 — 3 Parallel `gemini-helium-high` Builders (Zero File Overlap)

1. **`w1-ui-28-mapboard-mob`** (`gemini-helium-high`)
   - **Owns:**
     * `roblox/tests/sandbox/w6_ui_ux_audit.luau`
     * `roblox/src/client/StarterSeaMapBoardController.client.luau`
     * `roblox/src/server/SeaMapBoardService.luau`
     * `roblox/src/replicatedFirst/BootScreen.client.luau`
   - **Tasks:**
     * Expand `w6_ui_ux_audit.luau` from `24` to **`28` audited UI surfaces (`T01–T28`)**, adding:
       - `T25`: `SparringRingChallengeAndDuelHUD`
       - `T26`: `BuildPresetsQuickSwapStrip` (`3`-Slot Safe-Zone Presets)
       - `T27`: `HarborCargoAndRiddleScrollHUD`
       - `T28`: `MoveAwakeningTrialAndHeldPodPrompt`
       Verify Desktop (`1920×1080`), Tablet (`1024×768`), and Compact Notch Mobile (`800×360` `DeviceSafeInsets`) at `75%`/`100%`/`125%` `UIScale`, `0` collisions/OOB/clips/`<44px`/glow/stroke/matte violations, live `TarosStyleSheet` theme swap, and `EasyGamepadUINavigator` `ButtonA` default focus across all `28/28`.
     * Enhance `SeaMapBoardService.luau` & `StarterSeaMapBoardController.client.luau` for `800×360` mobile legibility: distance-LOD label decluttering on the `16×10` `48 px/stud` `SurfaceGui` + crisp bottom-docked **Selected Island Summary Strip** (*Island Name · Level Bracket · Distance & Bearing · Boss/Event Status · `[Pin 3D Waypoint]`*) during zoomed inspection.
     * Wrap `BootScreen.client.luau`'s `ContentProvider:PreloadAsync` batch in a per-batch `pcall` + bounded **`4.5s` `task.delay` timeout watchdog** so slow/offline mobile CDNs never hang the loading bar.
   - **Verify:** `luau-compile` on all 3 `.luau` source files + `w6_ui_ux_audit.luau` (`28/28` PASS) + `test_islands_and_mapboards.py` (`44/44` PASS).

2. **`w2-boss-telegraph-audio`** (`gemini-helium-high`)
   - **Owns:**
     * `roblox/src/server/EnemyAIServer.luau`
     * `roblox/src/client/VfxController.luau`
     * `roblox/src/shared/AudioCatalog.luau`
     * `roblox/src/server/BeastRigBuilder.luau`
     * `roblox/src/client/AnimationController.luau`
   - **Tasks:**
     * Wire marker-driven matte `SmoothPlastic` (`RGB <= 217`, `0` `Neon`) Boss ground telegraphs in `EnemyAIServer.luau` + `VfxController.luau` across all `6` Boss Archetypes:
       - `ParryWindow` marker → **Matte Amber Border Ring** (`0.28s` `R`-Parryable)
       - `GuardBreak` / Heavy Slam windup → **Matte Crimson Directional Wedge / Impact Ring** (unparryable Dash/Air-Step evade)
     * Add a `21`-Beast Morph Joint & `HipHeight` Retarget Audit helper (`BeastRigBuilder.verifyAllMorphJointRetargets()` + `AnimationController` clip binding check) confirming every procedural 3D Beast morph plays its `AnimationRegistry` idle, sprint, roar, and claw-slash clips with valid `HipHeight` and safe R6/headless fallback.
     * Enhance `AudioCatalog.luau` & `VfxController.luau` (`64` non-vocal cues) with **`±0.05` `PlaybackSpeed` micro-jitter** on rapid-fire cues (`M1`, footsteps, rotary `GatlingRivet`, water hull slap) and lightweight `AudioEqualizer` tone profiles (crisp metallic parry ring vs. low-pass submerged hull thud).
   - **Verify:** `luau-compile` on all 5 files + `0` `Neon`, `0` legacy `Sound`, `0` vocal hits + `sandbox_runtime_audit.py` (`48/48`).

3. **`w3-3sea-mc-ci-shard`** (`gemini-helium-high`)
   - **Owns:**
     * `roblox/tests/test_economy_montecarlo.py`
     * `roblox/src/shared/QuestGiverAtlas.luau` *(Sea 2/3 tuning ONLY if needed; Sea 1 locked!)*
     * `roblox/tests/e2e/run_e2e.py`
     * `.github/workflows/roblox-ci.yml`
     * `roblox/dev_tools/StudioSoakRunner.server.luau`
     * `roblox/dev_tools/StudioSoakHUD.client.luau`
     * `roblox/tests/test_studio_soak_diagnostics.py`
   - **Tasks:**
     * Extend `test_economy_montecarlo.py` across **all 3 Seas (`Lv 1 → 4,650`, `10,000` players)**: Sea 1 (`#1–#20`), Sea 2 (`Sea2_01–14`, `Lv 1,850–3,250`), Sea 3 (`Sea3_01–12`, `Lv 3,250–4,650`), modeling Rank `6→1` Potion cauldron sinks, `+4/+5` Star-Tempering, `80k–280k V|` Sea 2/3 Flagships, Harbor Cargo, `25m` Flashpoints, and Rank V Awakening costs. Keep Sea 1 locked; tune Sea 2/3 in `QuestGiverAtlas.luau` ONLY if needed so all 3 Seas hold `1.25x–3.50x` faucet/sink, flat actions/level, and `0` `NaN`/`inf`/negative balances.
     * Upgrade `roblox/tests/e2e/run_e2e.py` to shard Tiers 1–4 concurrently via Python `ProcessPoolExecutor` (with `--workers` CLI flag, deterministic ordered output, and merged `--results-json` compatible with `test_boot_and_all_islands.py`), cutting total `run_all_tests.py` wall-clock from `231.9s` down to `~60–90s` while preserving all **`282/282`** assertions! Update `.github/workflows/roblox-ci.yml` to pass `--workers 4` cleanly if needed.
     * Upgrade `dev_tools/StudioSoakRunner.server.luau`, `StudioSoakHUD.client.luau`, and `test_studio_soak_diagnostics.py` to also verify `T25–T28` UI mounting, Boss matte Amber/Crimson telegraph rings, `21`-Beast morph joint/HipHeight retargets, and `BootScreen` `4.5s` preload watchdog.
   - **Verify:** `luau-compile` on `QuestGiverAtlas.luau` + `dev_tools/*.luau`, `test_economy_montecarlo.py` (3-Sea PASS), `e2e/run_e2e.py --all` (`282/282` sharded PASS), `test_studio_soak_diagnostics.py` (`0` advisories).

### Wave 2 — Full Sharded Verification Gate (`1` `gemini-helium-high` Verifier)
4. **`verifier-full-suite`** (`gemini-helium-high`)
   - Runs `python3 roblox/tests/run_all_tests.py` end-to-end across all **`14/14` suites** (plus `luau-compile` on all `140` prod + `2` dev scripts), confirming **`0` errors, `0` warnings, `0` IP hits (`20/20`), `0` soak advisories, `28/28` UI surfaces PASS, `282/282` sharded E2E PASS, 3-Sea Monte-Carlo PASS, `93/93` B1–B10 fuzz PASS**, and fast sharded wall-clock time.

### Wave 3 — Independent Principal-Judge Re-Rating (`1` `gemini-helium-high` Read-Only Judge)
5. **`principal-judge-rater`** (`gemini-helium-high`)
   - Dispatched ONLY after `verifier-full-suite` posts `[VERIFIED]`.
   - Independently verifies exact LOC/module counts, `14/14` sharded timings, `T01–T28` UI table, 3-Sea Monte-Carlo percentiles, Boss telegraphs & `21`-Beast retargets, and regenerates `roblox/HACKATHON_JUDGE_RATING.md` and `roblox/ROBLOX_FEATURES_LIST.md` strictly from shipped code evidence (preserving honest attribution for unexecuted live Studio GPU capture).
   - Coordinator syncs user-facing artifact copies, confirms strict `git status --short` isolation, kills all 5 workers cleanly, and delivers final report (no git push unless requested).

---

## Approval Gate
Click **Proceed** (or reply `proceed`) to launch Wave 1 across the 3 parallel **`gemini-helium-high`** builders.
