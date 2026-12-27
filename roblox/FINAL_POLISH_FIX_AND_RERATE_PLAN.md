# Final Polish, Edge-Case Bug-Fix, 1-Click Studio Soak & Principal-Judge Re-Rating Plan

> **Swarm Name:** `final-10-polish-fixer-and-judge`  
> **Mandatory Worker/Verifier Tier:** **100% `gemini-helium-high`** (no downgrades)  
> **Strict Isolation:** ONLY `roblox/` (plus `.github/workflows/roblox-ci.yml` if needed). Zero edits to `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.  
> **Production Module Count Preserved:** `140` `--!strict` `.luau` modules in `roblox/src/`; 1-click Studio Soak Runner lives in `roblox/dev_tools/` mounted exclusively by `roblox/dev.project.json`.

---

## Locked `/grill-me` Decisions
1. **Live Studio Soak Strategy:** Ship a **1-click in-Studio Live Soak Runner** (`roblox/dev_tools/StudioSoakRunner.server.luau` + `StudioSoakHUD.client.luau` mounted exclusively in `roblox/dev.project.json`, zero prod footprint) + full headless edge-case & binary fuzz suites (`roblox/tests/test_edge_cases_and_fuzz.py`), and keep the Principal-Judge re-rating strictly honest based on verified shipped evidence.
2. **Developer Authorization (`AdminWhitelist.luau`):** Keep `game.CreatorId` auto-Owner + empty `OWNER_USER_IDS` / `GROUP_ID = 0` with the live-server startup warning.
3. **Audio & Animation Assets:** Keep the 3-layer hybrid (`ASSET_ID_OVERRIDES` + procedural `KeyframeSequence` + `64`-cue non-vocal `AudioCatalog` + `BootScreen` `PreloadAsync`) ready for future custom `rbxassetid://` uploads.

---

## Forensic Bugs Discovered in Step 1 (All Targeted for Fix)

| # | Severity | File(s) | Root Cause Found | Planned Fix |
| :---: | :---: | :--- | :--- | :--- |
| **B1** | **P1** | `Main.server.luau:454` vs `HerbPodAndAwakeningService.luau:892` | `Main.server` passes `leaving.UserId` (`number`), but `HerbPodAndAwakeningService.clearPlayer(player: Player)` reads `player.UserId` (errors/skips vaulting on leave) | Fix `Main.server` to pass `leaving` (`Player`) AND harden `clearPlayer` to accept `Player \| number` safely |
| **B2** | **P1** | `SparringAndPresetsService.luau:627` | `(sess.combatTagUntil or 0) > nowFn()` compares `os.clock()` against `os.time()` (`~1.7e9`) — always `false`, allowing mid-combat preset swaps | Compare `combatTagUntil` against `os.clock()` (matching `CombatService` & `LoadoutExclusivityService`) |
| **B3** | **P1** | `SparringAndPresetsService.luau` + `CombatService.luau` | `CombatService` lacks `isInSparringMatch` / `areSparringOpponents` checks (no `#0` Safe-Zone duel exemption, no third-party damage block); `restoreParticipantVitals` misses `AbilityCooldownService` reset; `endMatch` misses `MarqueeSetPieceService.clearPlayer` | Wire sparring opponent allow + third-party damage block + zero Aura/Mercy/DisconnectGrace side-effects in `CombatService`; reset `AbilityCooldownService` & despawn duel set-pieces on match end/ring exit/disconnect |
| **B4** | **P1** | `SparringAndPresetsService.luau:641-718` | Preset loader needs strict re-validation against both `ownedBossAccessories` & `ownedAccessories`, reject stale non-perm herbs/weapons/relics/styles after trades, and enforce `StatConfig` budget cap | Re-validate every equipped field against live profile ownership maps & `StatConfig` cap; clear/skip traded-away items cleanly |
| **B5** | **P1** | `HerbPodAndAwakeningService.luau` + `Main.server.luau` / `BoatService.luau` / `GrappleService.luau` | Held 3D Herb Pods only auto-vault on `Died`/`PlayerRemoving` — NOT on leaving Safe Zone, entering combat, grappling, or seating in a boat | Add `enforceSafeZonePodGuard` + auto-vault hooks on Safe-Zone exit, combat tag, grapple cast, and boat seat entry (zero hotbar-4 collision) |
| **B6** | **P1** | `NavalCargoAndScrollService.luau` + `BoatService.luau` + `PhenomenaClockService.luau` | Deck cargo crates clear on `PlayerRemoving`, but NOT on boat sink, `0 V|` boat recall/despawn, or `40:00` Event Island evacuation | Add `onBoatDestroyedOrRecalled(userId, boatModel, reason)` & wire into `BoatService` sink/recall and `PhenomenaClockService` evacuation |
| **B7** | **P1** | `MarqueeSetPieceService.luau` + `SeaRouterService.luau` | Active domes (`surge_field`), portals (`gate`), temporal anchors (`chronos_weaver`), `blue_dragon` flight, `phoenix` ash-shield, and `seer_of_fog` decoys do not auto-clear on Safe-Zone entry or Cross-Sea `TeleportAsync` | Add `clearPlayerOnSafeZoneOrTransit(userId)` and hook into Safe-Zone entry & `SeaRouterService` before `TeleportAsync` |
| **B8** | **P1** | `MeleeDepthService.luau` + `AbilityCooldownService.luau` | Verify `M1` Feints (`0.16s`), Hit-3 Uptilt + Air-Slam, and `90ms` Heavy Clashes never leave orphan `InUseLock` states or desync `1.75s` stun counter-buffers | Add explicit `InUseLock` release & `stunUntil` guard hooks on feint cancel / clash reset / death |
| **B9** | **P1** | `BinaryPacketCodec.luau` + `RemoteSanitizer.luau` | Unpacked `f32` fields (`serverTime`, `x/y/z`, `aimX/Y/Z`, `endTime`) lack `isFinite` (`NaN`/`±inf`) checks, version-tag checks (`0x01`), and exact-length checks (`buffer.len == EXPECTED`) | Harden all 3 unpackers to reject `NaN`/`±inf`, bad version tags, and truncated/oversized buffers; tighten `assertBinaryBuffer` |
| **B10** | **P2** | `TitleRegistry.luau:80,86,88,210-211` | Display numbering jumps `#153 → #157` at `t154`; `t040`, `t046`, `t048` flagged as close-inspiration epithets in `ip_cleanroom_audit.py` | Renumber `t154 → #154`, `t155 → #155` (contiguous `#001..#155` + 3 admin titles = `158` total, keys `t001..t158` preserved); rename `t040` (*Warden of Bad Omen*), `t046` (*Grand Archivist*), `t048` (*Quicksilver Oracle*) so `ip_cleanroom_audit.py` reports **0 advisories** |

---

## Non-Colliding `Helium High` Swarm Execution Plan

### Wave 1 — Parallel Fixes & 1-Click Studio Soak Runner (`4` `gemini-helium-high` Workers, Zero File Overlap)

1. **`f1-titles-binary-security`** (`gemini-helium-high`):
   - **Owns:** `roblox/src/shared/TitleRegistry.luau`, `roblox/src/shared/BinaryPacketCodec.luau`, `roblox/src/shared/RemoteSanitizer.luau`.
   - **Tasks:** Fix **B10** (contiguous `#001..#155` display numbers + rename `t040`, `t046`, `t048` for 0 IP/tonal advisories) and **B9** (strict `NaN`/`±inf` float validation, version-tag validation, exact packet size checks in `BinaryPacketCodec`, plus `assertBinaryBuffer` min/max support in `RemoteSanitizer`).
   - **Verify:** `luau-compile` + `ip_cleanroom_audit.py` (`20/20`, `0` tonal/numbering advisories).

2. **`f2-sparring-combat-melee`** (`gemini-helium-high`):
   - **Owns:** `roblox/src/server/SparringAndPresetsService.luau`, `roblox/src/server/CombatService.luau`, `roblox/src/server/MeleeDepthService.luau`, `roblox/src/server/AbilityCooldownService.luau`.
   - **Tasks:** Fix **B2** (`os.clock()` combat-tag comparison), **B3** (Sparring Ring Safe-Zone exemption, third-party damage block, zero Aura/Mercy/DisconnectGrace mutation, full `AbilityCooldownService` & duel set-piece reset on match end/ring exit/disconnect), **B4** (strict preset ownership re-validation against `ownedAccessories`, `ownedBossAccessories`, `ownedPermHerbs`, `ownedWeapons`, `ownedRelics`, `ownedCombatStyles`, and `StatConfig` budget), and **B8** (Feint/Uptilt/Clash `InUseLock` & `1.75s` stun buffer parity).
   - **Verify:** `luau-compile` + `run_cooldown_spec.py` (`79/79`) + `w2_combat_sandbox`.

3. **`f3-teardowns-pods-cargo`** (`gemini-helium-high`):
   - **Owns:** `roblox/src/server/Main.server.luau`, `roblox/src/server/MarqueeSetPieceService.luau`, `roblox/src/server/HerbPodAndAwakeningService.luau`, `roblox/src/server/NavalCargoAndScrollService.luau`, `roblox/src/server/BoatService.luau`, `roblox/src/server/PhenomenaClockService.luau`, `roblox/src/server/SeaRouterService.luau`, `roblox/src/server/GrappleService.luau`.
   - **Tasks:** Fix **B1** (`Main.server:454` `leaving` + `clearPlayer` dual `Player | number` guard), **B5** (Safe-Zone exit, combat-tag, grapple, and boat-seat auto-vault for Held 3D Herb Pods), **B6** (Cargo crate teardown/settlement on boat sink, `0 V|` recall, and `40:00` Event evacuation), and **B7** (Marquee set-piece cleanup on Safe-Zone entry and Cross-Sea `TeleportAsync`). Keep `Main.server.luau < 850` LOC.
   - **Verify:** `luau-compile` on all 8 files + `sandbox_runtime_audit.py` (`48/48`).

4. **`f4-studio-soak-runner`** (`gemini-helium-high`):
   - **Owns:** `roblox/dev_tools/StudioSoakRunner.server.luau` (NEW), `roblox/dev_tools/StudioSoakHUD.client.luau` (NEW), `roblox/dev.project.json`, `roblox/HANDOFF.md`.
   - **Tasks:** Build a clean, zero-prod-footprint **1-Click Live Studio Soak Runner** (`--!strict`, matte `RGB <= 217`, `TextStrokeTransparency = 1`, `0` Neon, `0` legacy Sound) mounted ONLY in `dev.project.json` that runs an automated in-Studio checklist: `#1 North Docks` spawn → `#2 Seagull Lighthouse` → `#11 Stone Turtle Isle` (Catmull-Rom + `HasMotionRig` grapple) → `#16 Skyfall Trench` waterfall climb → `SeaMapBoard` dolly + `800×360` legibility check → Sparring Ring + Build Preset + Held Pod auto-vault → exports structured `[STUDIO_SOAK_PASS/FAIL]` JSON summary to Studio Output. Update `roblox/HANDOFF.md` with 1-click launch instructions.
   - **Verify:** `luau-compile` on both `dev_tools/*.luau` + valid JSON on `dev.project.json` + `test_studio_soak_diagnostics.py`.

### Wave 2 — Edge-Case/Fuzz Test Suite & Full 14/14 Verification (`1` `gemini-helium-high` Verifier)

5. **`v1-edge-fuzz-regression`** (`gemini-helium-high`):
   - **Owns:** `roblox/tests/test_edge_cases_and_fuzz.py` (NEW), `roblox/tests/run_all_tests.py` (wire Suite #14), `roblox/tests/test_studio_soak_diagnostics.py` (add `dev_tools` & `dev.project.json` soak-runner check).
   - **Tasks:**
     - Author `test_edge_cases_and_fuzz.py` executing headless Luau VM tests for **B1–B10**: malformed/NaN/Inf/truncated/oversized/bad-version binary buffers on all 3 `BinaryPacketCodec` unpackers + `assertBinaryBuffer`, preset load after trading away items + mid-combat preset rejection, Sparring Ring third-party damage block + cooldown/set-piece cleanup + zero Mercy Shield/Aura mutation, Held Pod auto-vault on Safe-Zone exit/grapple/boat/leave, Cargo crate teardown on sink/recall/evacuation, Marquee set-piece cleanup on Safe-Zone/TeleportAsync, MeleeDepth `InUseLock` parity, and `TitleRegistry` contiguous `#001..#155` + `0` tonal advisories.
     - Run full **`python3 roblox/tests/run_all_tests.py`** (**`14/14` suites PASS 100%**, `0` errors, `0` warnings, `0` advisories).

### Wave 3 — Independent Principal-Judge Re-Rating (`1` `gemini-helium-high` Judge)

6. **`v2-principal-judge-rater`** (`gemini-helium-high`):
   - **Owns:** `roblox/HACKATHON_JUDGE_RATING.md`, `roblox/ROBLOX_FEATURES_LIST.md`.
   - **Tasks:** Independently audit shipped code + `14/14` test outputs, regenerate `roblox/HACKATHON_JUDGE_RATING.md` and `roblox/ROBLOX_FEATURES_LIST.md` strictly from verified evidence (honestly scoring headless vs. pending live Studio GPU soak), and report final scorecard. Coordinator syncs user-facing artifact copies, confirms `git status --short` isolation, kills all 6 workers cleanly, and delivers final report (no git push unless requested).

---

## Approval Gate
Click **Proceed** (or reply `proceed`) to launch Wave 1 across the 4 parallel **`gemini-helium-high`** builders.
