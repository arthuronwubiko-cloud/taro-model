# Legends of the Taros (Roblox / Luau / Rojo) — Local Project Handoff

> **Scope:** Strictly the **Roblox Studio (`Luau` / `Rojo`)** game under `roblox/` (**First Sea: `Lv 1–1,850`**, plus forward wiring for Seas 2 & 3).
> Leave `site/`, `vercel.json`, `lotm_vertical_slice/`, `.agents/`, and `roblox/src/shared/AccessoriesAndPassives.luau` untouched.
> **Start here first:** Read this file (`roblox/HANDOFF.md`) and [COMMERCIAL_9_8_UPGRADE_PLAN.md](COMMERCIAL_9_8_UPGRADE_PLAN.md).

---

## 0. Current State — Headless 3-Sea & Non-Branching Upgrade (`146` Modules, `14/14` Baseline CI Suites)

- **Codebase Scale:** **`146`** `--!strict` `.luau` modules under `roblox/src/` (expanded from the verified `140`-module / `67,185` LOC baseline by `+6` new modules: `HeadlessPoseSolver`, `ViewportCraterStencil`, `QuickBvhZone`, `FoundryScrollConfig`, `TrialCitadelConfig`, `TrialCitadelService`; `PathwayRankTabUI` replaces the legacy tab) + `2` `--!strict` dev-only soak scripts (`dev.project.json` only). Zero branching progression systems anywhere.
- **Headless Linux OCALE Toolchain (Zero `.ROBLOSECURITY` Cookies):**
  - `roblox/rokit.toml` upgraded to Late-2026 pins + `[trust]` allow-list (`rojo@7.8.1`, `luau-lsp@1.71.0`, `selene@0.33.0`, `StyLua@2.7.0`, `lune@0.11.2`, `wally@0.3.2`, `wally-package-types@1.7.0`, `asphalt@2.0.2`, `rbxoc@0.8.0`, `jest-roblox-cli@0.3.0`, `bedrock@0.2.0`).
  - `roblox/asphalt.toml` (`style = "nested"`, `bleed = true`) + `roblox/assets/{audio,pbr,animations}/.gitkeep` (outside `src/`).
  - `roblox/bedrock.config.luau` (`--!strict`, 3-Sea topology + `ProcessReceipt` + badges via `BEDROCK_API_KEY`).
  - `roblox/scripts/headless_check.py` (single-JSON CI runner with graceful `fallback_luau_compile` mode when `rojo` is absent), `roblox/scripts/headless_ocale_soak.py` (bounded `.env`, `--dry-run`, `300s`/`4 MB` Open Cloud v2 guardrails, exit `2` without creds), and `roblox/tests/headless_datastore_fault_sim.luau` (runnable via `luau` & Lune).
- **Zero-`Animator` Pose Solver & VFX Stencil:**
  - `HeadlessPoseSolver.luau` (`@native`, all `28` `AnimationRegistry` clips, `0.0s` immediate hit-stop freezes `40–65ms`, loop-safe markers) wired into `AnimationController.luau` and `LagCompService.luau` limb-offset rewind ring buffer; `ProceduralIkHook.luau` clamps `LookAt` `Weight <= 0.999`.
  - `ViewportCraterStencil.luau` (normal-aligned `ViewportFrame`/`SurfaceGui` craters, `8s` recycle, matte `Brightness = 1.0`, `LightInfluence = 0.30`, `RGB <= 217`, `0` `Neon`, zero server geometry mutation) + `Workspace:BulkMoveTo` batch pool in `VfxController.luau` & `MarqueeSetPieceVfx.luau`.
- **Matte HDR / Bloom Envelope:** `Light.Brightness <= 1.15`, `LightEmission <= 0.25`, `SurfaceGui`/`BillboardGui.Brightness <= 1.0`, `LightInfluence >= 0.25`, `Highlight.FillTransparency >= 0.85`, `Color3.fromRGB <= 217`, `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`, `0` `Enum.Material.Neon`.
- **5 Non-Branching Genre Upgrades (Strictly Linear Progression):**
  1. **`QuickBvhZone` Sea Danger Bands `0→6` + Deckhand Plank-Patching** (`QuickBvhZone.luau`, `SeaDangerService.luau`, `BoatService.luau`, 100% Humanoid-only encounters).
  2. **Foundry Temper Scrolls & Keystones** (`FoundryScrollConfig.luau`, `EconomyAndShopService.luau`, `profile.weaponInscriptions`, capped inside `<= 0.28` CDR / `<= 0.45` DR / `<= +4` Foresight dodges).
  3. **Timed `S→C` Humanoid Trial Citadels** (`TrialCitadelConfig.luau`, `TrialCitadelService.luau`: `#8 Iron Bastion`, `Sea2_08 Mirage Colosseum`, `Sea3_06 Obsidian Abyss`; `25 stud` exit + `"ReadyCitadel"` gate; over-level Tarot clamp).
  4. **Protected `2.5M` Aura Floor + `72h` `3/3` Anti-Boost + Defense-Weighted PvP Buffs** (`SocialCodexService.luau`, `EquipmentStatAggregator.luau`, `profile.auraTransferLedger`, `+12%` Def / `+7%` Dmg at `10M Aura`).
  5. **Per-Move `[* AWAKENED] ↔ [BASE]` Toggle + AoE Wall-Occlusion** (`PathwayRankTabUI.luau` `T06`, `HerbPodAndAwakeningService.luau`, `CombatService.luau`, `SparringAndPresetsService.luau`, `profile.awakenedMoveToggles`).
- **Automated CI & Verification (`14/14` Baseline Suites):**
  - GitHub Actions workflow: [`.github/workflows/roblox-ci.yml`](../.github/workflows/roblox-ci.yml) runs `headless_check.py` on `push`/`pull_request` under `roblox/**` plus a secret-gated `workflow_dispatch` OCALE staging soak job (`concurrency: { group: ocale-staging-${{ vars.STAGING_PLACE_ID }}, cancel-in-progress: false }`).
  - Baseline verified gate: **`14/14` suites PASS in `96.3s`** (`282/282` sharded E2E in `66.1s`, `655/655` W6 UI/UX across `28/28` surfaces `9.50/10`, `20/20` IP cleanroom, `13/13` 3-Sea 10k MC, `35/35` 9-check Studio Soak diagnostics, `93/93` B1–B10 fuzz). Re-run `headless_check.py` once all Wave 1–4 edits land.
- **Multi-Place Rojo Descriptors (`roblox/`):**
  - `default.project.json` (Sea 1 default), `sea1.project.json` (`TargetSeaId = 1`), `sea2.project.json` (`TargetSeaId = 2`), `sea3.project.json` (`TargetSeaId = 3`), `dev.project.json` (`TargetSeaId = 1`, dev flags enabled).
  - All 5 descriptors set `StreamingEnabled = true`, `RejectCharacterDeletions = "Enabled"`, and `PlayerScriptsUseInputActionSystem = "Enabled"`. OSS stack & license policy documented in `.agent/skills/roblox-headless-oss-2026/SKILL.md` (`GPL-3.0` `ui-labs` banned → `MIT` `flipbook@2.7.0`; `MIT` attribution for `satset@0.6.0`).

### Live Roblox Studio Soak Checklist
- [ ] Sync `rojo serve sea1.project.json` (or `default.project.json` / `dev.project.json`) into Studio and confirm `BootScreen` `PreloadAsync` completes with zero 403/voice asset warnings.
- [ ] Traverse **`#1 North Docks -> #2 Seagull Lighthouse -> #11 Stone Turtle Isle (`HasMotionRig`) -> #16 Skyfall Trench (`WaterfallClimbVolume`)`**; confirm ground-snapping, `SpawnStreamGuard` recovery, and `Harbor Grapple` (`100 V|`) swing feel.
- [ ] Inspect **`SeaMapBoard`** (`16x10`, `48 px/stud`) on an **`800x360`** mobile viewport; verify skippable dolly tween, live ally ship dots, and `25m` flashpoint pin.
- [ ] Verify **`TextChatService`** RichText bold title prefixes, **`CombatRecapWidget`**, **`HeldHerbPod`** Safe-Zone card, **`WorldPulseWidget`** countdowns, and `EndSession` rapid server-hop / `DisconnectGraceService` recovery.
- [ ] Before live public release: configure `GROUP_ID` / `OWNER_USER_IDS` in `AdminWhitelist.luau` to clear the live boot warning, and follow up on advisories printed by `python3 roblox/tests/test_studio_soak_diagnostics.py`.

#### 1-Click Automated Studio Soak (`dev.project.json` Only)
1. Start the dev Rojo server: `rojo serve roblox/dev.project.json` (mounts `roblox/dev_tools/StudioSoakRunner.server.luau` and `StudioSoakHUD.client.luau`; zero footprint in `roblox/src/` or production descriptors).
2. Connect Roblox Studio via Rojo and press **Play**.
3. Click **`[RUN 1-CLICK STUDIO SOAK]`** in the top-right matte HUD pill (auto-gated to `RunService:IsStudio()` AND `Workspace.DevTestingMode == true`).
4. Copy the JSON line prefixed with **`[STUDIO_SOAK_RESULT]`** from Studio Output (includes `passed`, `failed`, per-check details, client FPS/`ThermalFpsGovernor` snapshot, viewport resolution, and `avgFrameBudgetNote`).

### Documentation Index (Current vs. Archived Reference)
- **Active / Read First:** `HANDOFF.md`, [COMMERCIAL_9_8_UPGRADE_PLAN.md](COMMERCIAL_9_8_UPGRADE_PLAN.md), [ROBLOX_FEATURES_LIST.md](ROBLOX_FEATURES_LIST.md), [STUDIO_READINESS.md](STUDIO_READINESS.md).
- **Archived Reference (historical context only — may describe pre-split module names or superseded counts):**
  - `ROBLOX_DEEP_RESEARCH_COMPENDIUM.md` — **Archived Reference**
  - `SANDBOX_AND_VISUAL_AUDIT_REPORT.md` — **Archived Reference**
  - `ROBLOX_MECHANICS_TEARDOWN.md` — **Archived Reference**

---

## 1. Quick-Start Prompt (Copy-Paste Into Your Local Agent)

```text
Read roblox/HANDOFF.md and roblox/COMMERCIAL_9_8_UPGRADE_PLAN.md first. We are continuing work strictly inside roblox/ (Luau / Rojo).
Do NOT touch site/, vercel.json, lotm_vertical_slice/, .agents/, or roblox/src/shared/AccessoriesAndPassives.luau.
Do NOT push to main (vercel.json deploys site/ on main pushes).
Use my local terminal to run `python3 roblox/tests/run_all_tests.py` (plus `test_economy_montecarlo.py` and `test_studio_soak_diagnostics.py`),
then sync via `rojo serve default.project.json` (in roblox/) and work through the Live Roblox Studio Soak Checklist above.
```

---

## 2. CRITICAL: Syncing These Unpushed Commits to Your Local Machine

All Roblox progress lives on branch **`main`** inside the remote VM — **NONE of these 18 commits have been pushed to GitHub yet**.
Because `vercel.json` builds and deploys `site/` (`node scripts/verify-site.mjs`, `outputDirectory: "site"`), **push to a separate branch instead of `main`** so you do not trigger a production site deploy:

1. **Ask the remote VM session** to run:
   ```bash
   git push -u origin main:roblox-first-sea
   ```
2. **On your local machine** (inside your existing `taro-model` clone):
   ```bash
   git fetch origin
   git checkout roblox-first-sea
   ```
   *(If you later want your local commits back on a PR or branch, push to `roblox-first-sea` — never merge/push to `main` unless you explicitly intend to deploy the website too.)*

### Commit History Ahead of `origin/main` (17 Prior + 1 Handoff Commit = 18 Total)
| Commit | Milestone |
|---|---|
| `5fa1b8e` | Checkpoint 1 & 1B foundation (`ProfileSchema_v2`, `SeaRouterService`, RBAC, `TelemetryService`, `TarosStyleSheet`) |
| `ffa5cb5` | Checkpoint 2 — Universal sea caps, 20 combat styles, Blacksmith star-tempering, LagComp & spatial audio/haptics |
| `5a8553e` | Checkpoint 2B — 63-Island Three-Sea Quest Atlas, `#1` onboarding, `#2` Pathway & Apothecary Sanctum, Potion Alchemy |
| `4520134` | Checkpoint 2C — Developer Arsenal (`DevFruit_Shinmei`, Pathway `#31`, `Sequence 0` RBAC lock) |
| `7d3faa2` | Checkpoint 3 — 8 equal-odds Races, Tri-Tag Oklab resonance, 135-stud suppression, 12 Sealed Artifacts, 6 Boss Archetypes |
| `726ce1d` | Checkpoint 3B — 155-item Compendium, `0.5x` recalibrated drops, `EquipmentStatAggregator` caps, `ItemTooltipComponent` |
| `ef73f9b` | Checkpoint 4 — 14 niche naval vessels, 7 turrets, Gerstner 6-pt buoyancy, weather & humanoid fleets |
| `febb507` | Checkpoint 5 — Secret Orders, 15m PvP Mercy Shield, Aura Bounties, `#0` DPS Dummy & 8-Tab Discovery Codex |
| `292c7a0` | Checkpoint 6 — 156 Titles, unlock hooks, `EditableMesh` Zoan/VFX fallback, 5 PBR overlays & `STUDIO_READINESS.md` |
| `0b2d85a` | Batch 1 — P0 `KeyboardKeyCode` fixes, Codex modal, Zero-Glow & title unlocks |
| `81d19cf` | Batch 2 — Mobile `800x360` SafeArea, `>=44px` touch targets, Desktop Zoan `[Y]` & `19/19` UI tabs `>= 9.0/10` |
| `1f00501` | Batch 3 — LagComp spoof reject, `0.28s` Parry, `3->8` Instinct, `1.75s` Power Bomb, Geppo/FlashStep gates, Grapple & Blacksmith |
| `dfc2fa1` | M3B — Server-Authoritative Post-Use Ability Cooldown System (`0.0s` dev exempt) |
| `184fb3f` | M4 Batch 4 — ZoanRig `EditableMesh`, Boss parity, Quest/Potion/Sea3, `10/30/120` Fruit Pity, matte `StyleSheet` & flat `InputContext`s |
| `2a6c39b` | M5 — Victorian Tarot `BootScreen`, All-21-Islands Horizon, `lastIslandId`/`SeaRouter` & E2E parity fixes |
| `ac51370` | M6 — Opaque-box 282-test E2E suite (100% PASS across Tiers 1–4) |
| `60b68ca` | Easy-to-Use Controller/Gamepad UX — IAS Diamond/Radial skills, Smart Assist, Naval Cruise & 1-press NPC menus |
| *(this commit)* | `docs(roblox): add HANDOFF.md and portable local-terminal test runner (8/8 suites)` |

---

## 3. Local Machine Prerequisites & Terminal Test Commands

### Prerequisites
- **Python 3.10+** (`python3 --version` or `python --version` on Windows)
- **Rojo `7.8.1`** (pinned in [rokit.toml](rokit.toml): `rojo = "rojo-rbx/rojo@7.8.1"`)
- **Luau CLI (`luau` & `luau-compile`)** from <https://github.com/luau-lang/luau/releases>
  - **macOS (Homebrew):** `brew install luau`
  - **Linux:** download `luau-ubuntu.zip`, extract `luau` and `luau-compile` to `/usr/local/bin` (or `/tmp/luau_bin`) and `chmod +x`
  - **Windows (PowerShell):** extract `luau-windows.zip`, put it on `PATH` **or** set env vars:
    ```powershell
    $env:LUAU_BIN = "C:\tools\luau\luau.exe"
    $env:LUAU_COMPILE_BIN = "C:\tools\luau\luau-compile.exe"
    ```
  - All 8 Python test runners auto-resolve binaries in order: **env var (`LUAU_BIN` / `LUAU_COMPILE_BIN`) -> system `PATH` -> `/tmp/luau_bin/...`**.
- **Roblox Studio** + **Rojo plugin** (connected to `localhost:34872`)

### Run All 8 Automated Suites (From Repo Root)
```bash
# Full run (all 8 suites)
python3 roblox/tests/run_all_tests.py

# Fast run (7 suites; skips duplicate run_e2e inside test_boot_and_all_islands.py)
python3 roblox/tests/run_all_tests.py --fast
```

### Run Individual Suites
```bash
python3 roblox/tests/test_easy_gamepad_ux.py      # 17 static + 40 Luau VM (Gamepad/IAS/Cruise/UINav)
python3 roblox/tests/run_cooldown_spec.py         # 77/77 (Post-use cooldowns & 0.0s dev exempt)
python3 roblox/tests/sandbox_runtime_audit.py     # 37/37 (93/93 compile, 321/321 requires, 43 remotes, guardrails)
python3 roblox/tests/sandbox_playtest_sim.py      # 164/164 contracts (0 warnings) + 26/26 beta flows
python3 roblox/tests/run_sandbox_mechanics.py     # 139/139 headless Luau mechanics & balance
python3 roblox/tests/sandbox/run_all_sandboxes.py # W1-W6 (w6: 496/496, 19/19 tabs avg 9.50/10)
python3 roblox/tests/test_boot_and_all_islands.py # 20/20 (BootScreen, Horizon, SeaRouter, F29-F34)
python3 roblox/tests/e2e/run_e2e.py --all         # 282/282 (T1 112, T2 112, T3 42, T4 16)
```

### Sync Into Roblox Studio
```bash
cd roblox
rojo serve default.project.json
```
*(In Roblox Studio: **Plugins -> Rojo -> Connect** on `localhost:34872`.)*
Zero-dependency out of the box: `roblox/wally.toml` lists verified packages (`ShapecastHitbox`, `TopbarPlus`, `SmartBone2`, `FastCast2`, `Shake`, `ProfileStore`), but all scripts under `roblox/src/` run via `rojo serve` without requiring `wally install`.

---

## 4. Complete Architecture & What Is Already Done (93 `.luau` Modules)

### Project Configuration (`roblox/default.project.json`)
- `Workspace.StreamingEnabled = false`
- `Workspace.PlayerScriptsUseInputActionSystem = "Enabled"` (must stay in project JSON; `RobloxScriptSecurity` at runtime)
- `StarterGui.VirtualCursorMode = "Enabled"`
- `Lighting.Technology = "Future"`, `FogEnd = 18000`
- Mounts `ReplicatedFirst` -> `src/replicatedFirst`, `ReplicatedStorage.Shared` -> `src/shared`, `ServerScriptService.Server` -> `src/server`, `StarterPlayer.StarterPlayerScripts.Client` -> `src/client`.

### Implemented Systems by Area
1. **World, Boot-Up Screen & All-21-Islands Horizon**
   - `src/replicatedFirst/BootScreen.client.luau`: Victorian Tarot boot screen (`RemoveDefaultLoadingScreen()`, `DeviceSafeInsets`, matte `RGB <= 217`, zero glow).
   - `src/server/WorldBuilder.luau`, `src/shared/Islands.luau`, `src/server/PhenomenaClockService.luau`: 21 organic First Sea islands (`#0 Sanctuary of the Tarot` + `#1–#20`), 6 vaulted 20-day timed phenomena (`#21–#26`), `SkyBeaconPillar` + non-Neon `SkyBeaconGui` (`MaxDistance = 4500`), `Atmosphere.Density = 0.14`, `FogEnd = 18000`, `WorldIslandsBuilt` / `WorldReady`, persistent dockside Home Anchors & Boat Dealers.
2. **Economy, 4-Slot Hotbar & Progression**
   - Currencies: **`Verits (V|)`**, **`Tarots (𝕋)`**, **`Aura`** (zero `"Carrots"` outside legacy migration fallback in `PlayerDataService.luau`).
   - Strict 4-slot hotbar: `[1]` Combat Style (`20` styles; `6` First-Sea Tier-1 + starter active), `[2]` 1 Active Devil Fruit, `[3]` Weapon / Gun / **`100 V|` Tingen Harbor Grapple**, `[4]` 1 Active Pathway.
   - `src/server/StatService.luau`, `src/shared/StatConfig.luau`, `src/shared/MobScalingFormula.luau`: `9` stat points/level, segmented soft-caps (`800` / `2000`), `Boss(N - 5)` scaling.
   - `src/shared/ProfileSchema_v2.luau`, `src/server/PlayerDataService.luau`, `src/server/SeaRouterService.luau`: `lastIslandId` persistence, Sea 2/3 Ferryman Gate eligibility & `TeleportAsync` routing (Studio fallback when `Sea2PlaceId`/`Sea3PlaceId == 0`).
3. **108+ Devil Fruits, 30 Pathways, 63-Island Atlas & Alchemy**
   - `src/shared/Fruits/` (`DevilFruitRegistry`, `Fruits_Common_Uncommon`, `Fruits_Rare`, `Fruits_Legendary_Mythical`), `src/server/WildFruitTreeService.luau`: `10/30/120` Gacha Pity, 4-hour rotating stock, wild fruit trees.
   - `src/shared/Pathways/` (`PathwayRegistry`, `Pathways_01_10`, `Pathways_11_20`, `Pathways_21_30`), `src/shared/PathwaySanctumConfig.luau`, `src/server/PathwayDivinerService.luau`: 30 pathways (`Seq 9 -> 1`, Sea 1 cap `Seq 7 / Mas. 180`, Sea 2 cap `Seq 4 / Mas. 450`, Sea 3 cap `Seq 1 / Mas. 600`).
   - `src/shared/QuestGiverAtlas.luau`, `src/server/QuestService.luau`, `src/shared/PotionRegistry.luau`, `src/server/PotionAlchemyService.luau`, `src/server/PotionDropResolver.luau`, `src/client/QuestAndApothecaryUI.luau`: `#1` Sergeant Dunn Smith onboarding (`Q1–Q5`), `#2 Gull-Cry Lighthouse` consolidated sanctum (Madame Daly **`5,000 V|` initiation**, Master Apothecary Old Neil Cauldron & `3:1` transmutation), 63-island atlas (`315+` quests).
4. **Races, Boss Archetypes, Item Compendium & `0.5x` Loot**
   - `src/shared/RaceRegistry.luau`: 8 equal-odds Races (`150 Tarots`), Oklab Tri-Tag Sovereign Resonance (`+3% / +5% / +8%`).
   - `src/server/PresenceSuppressionService.luau` (135-stud same-pathway higher-sequence suppression), `src/shared/BossArchetypeConfig.luau` (6 boss archetypes).
   - `src/shared/BossAccessoryRegistry.luau` (60 items: `26+17+17`), `src/shared/SealedRelicRegistry.luau` (12 relics, doubled pity), `src/shared/ItemEffectCatalog.luau`, `src/shared/EquipmentStatAggregator.luau` (CDR/DR/dodge safety caps), `src/client/ItemTooltipComponent.luau`.
5. **14 Bespoke Niche Vessels, Gerstner Physics & Naval Combat**
   - `src/shared/NavalVesselRegistry.luau` (`5` unarmed, `9` armed, `7` turret archetypes, `Iron`/`Chain`/`Grape`), `src/shared/GerstnerWaveField.luau` (6-pt buoyancy + `#16` 90° vertical waterfall spline), `src/shared/SeaWeatherConfig.luau` (5 weather cells), `src/shared/ProceduralShipBuilder.luau` (`EditableMesh` + primitive fallback), `src/server/BoatBuilder.luau`, `src/server/BoatService.luau`, `src/server/SeaDangerService.luau`, `src/client/NavalTurretHUD.luau`.
   - `SetCruiseMode` (`1.0 / 0.5 / 0.0`, reverse/dismount auto-cancel), `CruiseBadge`, camera-smart `sideFilter` (`Bow`/`Port`/`Starboard`), permanent account unlock with `0 V|` recall & OOC deck repair.
6. **Combat, LagComp, Post-Use Cooldowns & Dev RBAC**
   - `src/server/LagCompService.luau` (`200ms` rewind, `>220ms` spoof reject), `src/server/GrappleService.luau`, `src/client/GrappleController.luau`, `src/server/EnemyAIServer.luau`, `src/server/ZoanRigBuilder.luau`, `src/server/NpcRigBuilder.luau`, `src/server/LoadoutExclusivityService.luau`.
   - `src/shared/CooldownConfig.luau`, `src/shared/CooldownCalculator.luau`, `src/server/AbilityCooldownService.luau`, `src/client/CooldownHUDController.luau` (primary `SkillStackFrame` + secondary Diamond/Radial sweep coexistence, `0.0s` dev exempt + `dev_cd_sim`).
   - `src/server/AdminWhitelist.luau`, `src/server/AdminRBACService.luau`, `src/shared/DevArsenalConfig.luau`, `src/server/DeveloperArsenalService.luau`, `src/server/TelemetryService.luau` (`DevFruit_Shinmei`, Pathway `#31`, `Sequence 0` strictly RBAC-locked).
7. **Social, Codex, 156 Titles, PBR & VFX**
   - `src/shared/SecretOrderConfig.luau` (`5,000 V|` Orders, `15m` PvP Mercy Shield, `10%` Aura Bounty, `#0` DPS Dummy), `src/shared/DiscoveryCodexConfig.luau` (8 tabs, `421` entries), `src/server/SocialCodexService.luau`, `src/client/SocialAndCodexUI.luau`.
   - `src/server/AllyService.luau` (Mutual Allies, `+6%` self / `+3%` radiated duo-synergy), `src/server/TradingService.luau` (Safe-Zone trade parity/invite/`loadFailed` guards).
   - `src/shared/TitleRegistry.luau` (156 titles), `src/server/TitleService.luau`, `src/client/ChatAndOverheadTitleController.luau` (single unified `TextChatService` hook + overhead `BillboardGui`).
   - `src/shared/PbrPalette.luau`, `src/server/MaterialRegistryService.luau`, `src/client/PbrMaterialInit.client.luau`, `src/client/VfxController.luau`, `src/client/TarosStyleSheet.luau`.
8. **Pick-Up-and-Play Controller / Gamepad UX (`60b68ca`)**
   - `src/shared/GamepadComfortConfig.luau` (`0.14` deadzone, auto-sprint `0.78`/`0.45`, cruise cycle, camera-smart `Bow`/`Port`/`Starboard`, 6-slice radial resolver, sanitizers).
   - `src/shared/TarosInputRegistry.luau`: 5 flat sibling `InputContext`s (`CoreHudInputContext 1000`, `CoreCombatInputContext 2000`, `SkillPaletteContext 2200`, `MenuInputContext 3000`, `StasisInputContext 5000`), isolated `KeyboardBinding`/`GamepadBinding` leaves (no `ButtonStart`/`ButtonSelect`), `InputActionLabel` -> `GetImageForKeyCode` -> matte `TextLabel` fallback; `GamepadKeyCode = Enum.KeyCode.ButtonY` across all 8 `ProximityPrompt` sites.
   - `src/client/EasyGamepadController.luau`: auto `PreferredInput` detection, one-shot `5.0s` matte `WelcomeStrip`, `Thumbstick1` auto-sprint, `R2` hold-to-combo `M1` & smart Grapple latch, `X` Tap-Parry / Hold-Block, `Y` Hold Ship Repair, `L1/R1` `1–4` wrap, `L3` Flash-Step, `R3` Lock-On, D-Pad combos (**Tap `DPadUp` = Buso, Hold `DPadUp` = Zoan Form**; `DPadRight` = Instinct/Race; `DPadLeft` = RepeatQuest/Menu; `DPadDown` = JourneyMap), `Hold L2` **Diamond (`1.10x` `UIScale`)** or **6-Slice Radial Wheel** with cyan `[COUNTER]` stun highlights.
   - `src/client/GamepadSmartAssist.luau` + `GrappleController` smart helpers (`findSmartTarget`, `triggerGamepadSmartLatch`, `releaseGamepadSwing`).
   - `src/client/EasyGamepadUINavigator.luau`, `QuestAndApothecaryUI.luau`, `HudAndMenus.luau`: `GamepadPrimaryAction` tags (`AcceptRecommendedBtn`, `AwakenPathwayBtn`, `BrewPotionBtn`/`DrinkPotionBtn`, `SpawnLastOwnedBoatBtn`, `RollFruitBtn`), Close-button fallback skip, Virtual Cursor strictly on `JourneyMap`/`TradingTable` (always disabled on close), **3-Row Controller Comfort Settings** (`Skill Cast Style`, `Camera & Lock-On Assist`, `Haptic Vibration Strength` `0%–100%`), `mobileCluster` auto-hide on Gamepad, `SaveSettings` persistence.
   - `VfxController.setHapticStrength(0..1)` scales `HeavyImpact` radius & `Parry` waveform keys (`0` suppresses haptics).

### Complete Source File Index
- `src/replicatedFirst/`: `BootScreen.client.luau`
- `src/shared/` (32 files + `Fruits/` 5 + `Pathways/` 4): `AccessoriesAndPassives.luau` *(protected — do not edit)*, `BossAccessoryRegistry.luau`, `BossArchetypeConfig.luau`, `CombatConfig.luau`, `CombatStyleRegistry.luau`, `CooldownCalculator.luau`, `CooldownConfig.luau`, `DevArsenalConfig.luau`, `DiscoveryCodexConfig.luau`, `EquipmentStatAggregator.luau`, `GamepadComfortConfig.luau`, `GerstnerWaveField.luau`, `Islands.luau`, `ItemEffectCatalog.luau`, `MasteryConfig.luau`, `MobScalingFormula.luau`, `NavalTypes.luau`, `NavalVesselRegistry.luau`, `PathwaySanctumConfig.luau`, `PbrPalette.luau`, `PotionRegistry.luau`, `ProceduralShipBuilder.luau`, `ProfileSchema_v2.luau`, `QuestAndAlchemyTypes.luau`, `QuestGiverAtlas.luau`, `RaceRegistry.luau`, `Remotes.luau`, `SeaWeatherConfig.luau`, `SealedArtifactRegistry.luau`, `SealedRelicRegistry.luau`, `SecretOrderConfig.luau`, `StatConfig.luau`, `TarosInputRegistry.luau`, `TingenHarborGrapple.luau`, `TitleRegistry.luau`, `WaveMath.luau`, `WeaponsCatalog.luau`
- `src/server/` (31 files): `AbilityCooldownService.luau`, `AdminRBACService.luau`, `AdminWhitelist.luau`, `AllyService.luau`, `BoatBuilder.luau`, `BoatService.luau`, `DeveloperArsenalService.luau`, `EnemyAIServer.luau`, `GrappleService.luau`, `LagCompService.luau`, `LoadoutExclusivityService.luau`, `Main.server.luau`, `MaterialRegistryService.luau`, `NpcRigBuilder.luau`, `PathwayDivinerService.luau`, `PhenomenaClockService.luau`, `PlayerDataService.luau`, `PotionAlchemyService.luau`, `PotionDropResolver.luau`, `PresenceSuppressionService.luau`, `QuestService.luau`, `SeaDangerService.luau`, `SeaRouterService.luau`, `SocialCodexService.luau`, `StatService.luau`, `TelemetryService.luau`, `TitleService.luau`, `TradingService.luau`, `WildFruitTreeService.luau`, `WorldBuilder.luau`, `ZoanRigBuilder.luau`
- `src/client/` (15 files): `ChatAndOverheadTitleController.luau`, `CooldownHUDController.luau`, `EasyGamepadController.luau`, `EasyGamepadUINavigator.luau`, `GamepadSmartAssist.luau`, `GrappleController.luau`, `HudAndMenus.luau`, `ItemTooltipComponent.luau`, `Main.client.luau`, `NavalTurretHUD.luau`, `PbrMaterialInit.client.luau`, `QuestAndApothecaryUI.luau`, `SocialAndCodexUI.luau`, `TarosStyleSheet.luau`, `VfxController.luau`

---

## 5. Everything Yet To Do (Prioritized Local Roadmap)

All automated headless tests pass 8/8, **but nothing has been visually or physically playtested inside live Roblox Studio yet.**

### P0 — Live Roblox Studio Playtest & Visual / Input QA
- [ ] Sync via `cd roblox && rojo serve default.project.json`, connect Rojo plugin, enable **Game Settings -> Security -> Studio Access to API Services**.
- [ ] Verify **BootScreen** transitions smoothly into `#1 Tethered Docks of Tingen` facing **Sergeant Dunn Smith**, and confirm **all 21 islands** render on the horizon (`FogEnd = 18000`, `StreamingEnabled = false`, `SkyBeaconPillar` visible, no blank water spawn).
- [ ] Walk through First-Sea loop: `#1` Quest 1 -> buy `100 V|` Tingen Grapple (`Slot [3]`) -> swing & seawater rescue -> `#2 Gull-Cry Lighthouse` Madame Daly (`5,000 V|` initiation) + Old Neil alchemy & `3:1` transmutation.
- [ ] Spawn and sail several of the **14 niche vessels** (`0 V|` recall), test `Iron`/`Chain`/`Grape`, `NavalTurretHUD`, `CruiseThrottle`, camera-smart `Bow`/`Port`/`Starboard` salvos, and **`#16 Shattered Sky-Trench` 90° vertical waterfall climb**.
- [ ] Verify **Zoan transformations** (`Base -> Hybrid -> FullBeast`) and **EditableMesh** fallback (both with EditableMesh enabled and disabled).
- [ ] Test with a **physical Xbox / DualSense controller**: verify `PreferredInput` auto-detection, `5.0s` WelcomeStrip, `Hold L2` Diamond & Radial modes, `R2` hold-combo & smart Grapple, `DPadUp` tap Buso / hold Zoan, `R3` lock-on, `ButtonY` prompts, `JourneyMap`/`TradingTable` Virtual Cursor & clean `DisableGamepadCursor()` on close, and Controller Comfort Settings persistence.
- [ ] Test **Roblox Studio Device Emulator** at `800x360` and `712x324` (`0.75x–1.25x` UI scale) plus `TextChatService` title prefix gradients and overhead `BillboardGui`.
- [ ] Check real **Studio Output console** for any `RobloxScriptSecurity` warnings, `AssetId` load failures, or physics/network ownership hiccups (headless VM mocks cannot catch 100% of live Studio engine behaviors).

### P1 — Production Place & LiveOps Configuration
- [ ] Populate real creator/dev `UserId`s, `LEAD_DEV_USER_IDS`, and `GROUP_ID` in [src/server/AdminWhitelist.luau](src/server/AdminWhitelist.luau) (and consider toggling `STUDIO_LOCAL_OWNER_FALLBACK` before live release if desired).
- [ ] Verify real `DataStoreService` / `ProfileStore` save/load, session-lock anti-dupe trading, and legacy `"Carrots"` -> `"Tarots"` migration against a real test place.
- [ ] Replace any placeholder sound/texture/emissive IDs with uploaded **non-vocal** Roblox audio/PBR assets (strictly 3-layer spatial foley `AudioPlayer -> Wire -> AudioEmitter -> AudioListener`; zero spoken lines/grunts).
- [ ] Wire live Roblox `DeveloperProduct` / `GamePass` IDs for Permanent Devil Fruits (`MarketplaceService.ProcessReceipt` idempotency via `processedReceipts`).
- [ ] Create and publish Universe sub-places and set `Sea1PlaceId`, `Sea2PlaceId`, `Sea3PlaceId` attributes on `Workspace` / place config so `SeaRouterService` executes real `TeleportAsync` instead of Studio fallback.
- [ ] Optional: run `wally install` if you want to adopt the optional packages in `roblox/wally.toml` (`Iris`, `Conch`, `Promise`, `JestLua`).

### P2 — Sea 2 & Sea 3 Expansion Content
- [ ] Build physical world geometry, docks, caves, and NPC placements for **Second Sea (19 islands)** and **Third Sea (17 islands)** (`QuestGiverAtlas.luau` already holds their quests!).
- [ ] Implement full move kits for the **13 currently stubbed (`moves = {}`) Sea 2/3 Combat Styles** in `src/shared/CombatStyleRegistry.luau` (reported as `Sea 2/3 Horizon styles with stub moves={}: 13/13` in `w2_combat_sandbox`).
- [ ] Build instanced **Pocket-Arena Trial Crucibles** for Sea 2/3 Fruit Awakenings, Race `V2`–`V4` evolutions, and `Sequence 6 -> 1` demigod/arch-sequence rituals (keep **zero** 5-island microchip raids).

### P3 — Repo Hygiene (Optional)
- [ ] Untracked artifacts currently sit on the remote VM only (`roblox/SANDBOX_AND_UI_AUDIT_REPORT.md`, `roblox/reports/`, `.agents/`, `__pycache__/`). They are NOT included in git commits; decide locally whether to add `__pycache__/` to `.gitignore` or leave untouched.
- [ ] Update stale counts inside `roblox/STUDIO_READINESS.md` (`83/83` -> `93/93`, `41` -> `43` remotes, `274` -> `321` requires) if you want both docs aligned.

---

## 6. Non-Negotiable Guardrails & Known Pitfalls

- **Strict Isolation:** Modify ONLY `roblox/`. NEVER touch `roblox/src/shared/AccessoriesAndPassives.luau`, `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.
- **Hard Gameplay Exclusions:** Humanoid-only hostiles (no creatures/animals/sea monsters), zero 5-island microchip raids, zero spoken/vocal audio, zero taming/farming/crafting, zero `/` chat commands for normal players, max **1 Active Devil Fruit** + **1 Active Pathway**.
- **UI & Input Laws (enforced by `sandbox_runtime_audit.py` + `w6_ui_ux_audit.luau` + `test_easy_gamepad_ux.py`):**
  - Zero glow: set `TextStrokeTransparency = 1` explicitly on every `TextLabel`/`TextButton`.
  - Every `UIStroke` must set `ApplyStrokeMode = Enum.ApplyStrokeMode.Border`.
  - Matte palette: `Color3.fromRGB(...)` channels `<= 217`; interactive touch/button height `>= 44px`.
  - Flat sibling `InputContext`s only (zero nesting); never mix `KeyCode` and `UIButton` on one `InputBinding`; never bind `ButtonStart` or `ButtonSelect`.
  - Never use `.KeyboardCode` on `ProximityPrompt` (use `KeyboardKeyCode` / `GamepadKeyCode`).
  - Never write `Lighting.Technology` or `Workspace.PlayerScriptsUseInputActionSystem` at runtime.
  - Keep `<= 64` Player attributes (`32` currently) and zero undefined `player.Character` leaks in `src/client/`.
- **Luau & Test-Harness Gotchas:**
  - Avoid leading `(` type-cast statements (e.g., `(ic :: any).Enabled = true` after a non-semicolon line causes ambiguous-syntax parse errors; assign `local icAny: any = ic` instead).
  - Use **inline table literals** in `:FireServer({ action = "...", ... })` so `sandbox_playtest_sim.py` resolves all client->server contracts statically with `0` warnings.
  - When adding a new `src/shared/*.luau` module required by `ProfileSchema_v2` or other shared modules, also add it to the hardcoded bundle lists in:
    - `roblox/tests/sandbox_playtest_sim.py`
    - `roblox/tests/run_sandbox_mechanics.py`
    - `roblox/tests/sandbox/w3_powers_sandbox.luau`
  - Keep new runtime modules directly inside `src/shared/`, `src/server/`, `src/client/`, or `src/replicatedFirst/` (since `run_e2e.py` and `run_all_sandboxes.py` bundle those flat folders).
