# `COMMERCIAL_9_8_UPGRADE_PLAN.md` — `judge-dossier-and-genre-upgrader` (`8.9/10 → 9.8+/10`)

> **Swarm Name:** `judge-dossier-and-genre-upgrader`
> **Mandatory Model Policy:** All workers and verifiers pinned strictly to **`gemini-helium-high`** (no downgrades).
> **Workspace Isolation:** Strictly `roblox/` + `.github/workflows/roblox-ci.yml`. Zero edits to `site/`, `vercel.json`, `lotm_vertical_slice/`, or `.agents/`.

## 1. Locked `/grill-me` Decisions
- **Q1 — R15 Animation Pipeline:** 3-Layer Hybrid (`28` clips + `HitFrame`/`ParryWindow`/`Footstep` markers): (1) `ASSET_ID_OVERRIDES` (`rbxassetid://`) → (2) procedural `KeyframeSequence` + `AnimationClipProvider:RegisterAnimationClip` + `Animator:LoadAnimation` → (3) `Motor6D` pose + timer fallback for R6/headless.
- **Q2 — Genre-Benchmark Scope:** All 5 Genre-Benchmark Pillars shipped in clean modular Wave 2 services plugging into Wave 1's split architecture.
- **Q3 — Marquee Set-Pieces (`15` Powers):** `9` Spirit Herbs (`surge_field`, `gate`, `golden_giant`, `blue_dragon`, `quake`, `gravity`, `dough`, `leopard`, `phoenix`) + `6` Pathways (`chronos_weaver`, `rift_walker`, `shadow_sovereign`, `star_magistrate`, `tempest_sovereign`, `solar_herald`) + `seer_of_fog` mist-decoy swap hook.
- **Q4 — Monolith Split & `TarosStyleSheet`:** Thin façade entrypoints (`< 1,200` LOC each) delegating to `src/client/Tabs/*`, `CombatService.luau`, `EconomyAndShopService.luau`, `src/server/World/*`; clean renames (`ProfileSchema_v2.luau` → `ProfileSchema.luau`, `WildFruitTreeService.luau` → `WildHerbTreeService.luau`, retire `BoundArtifactRegistry.luau`); pure `TarosStyleSheet` chrome + semantic tokens.
- **Q5 — Multi-Place, CI & RBAC:** `default.project.json` = Sea 1 + `sea1/sea2/sea3/dev.project.json`; live `.github/workflows/roblox-ci.yml` (`roblox/**`); hardened `AdminWhitelist.luau` (`game.CreatorId` auto-Owner + live-server warning when `GROUP_ID == 0` & `OWNER_USER_IDS` empty).

## 2. Three-Wave `gemini-helium-high` Architecture
- **Wave 1 (6 Parallel Builders):** `p1-anim-audio-pbr`, `p2-server-split-sec`, `p3-world-split-places`, `p4-parallel-unreliable`, `p5-hud-split-styles`, `p6-shared-ref-align`.
- **Wave 2 (5 Parallel Builders):** `g1-marquee-setpieces`, `g2-melee-depth`, `g3-cargo-scrolls-mods`, `g4-pods-awakening`, `g5-flashpoints-qol`.
- **Wave 3 (3 Parallel Verifiers):** `v1-cleanroom-balance`, `v2-economy-soak-ci`, `v3-full-regression-ui`.

## 3. Shared Interface Contracts
- **Reliable Remotes Added:** `"GenreAction"`, `"WorldPulseSync"`, `"SparringAction"`, `"CombatRecapSync"`.
- **Unreliable Remotes Added:** `"TurretAimUnreliable"`, `"LagCompUnreliable"`, `"CooldownSyncUnreliable"`, `"VfxPulseUnreliable"` via `Remotes.getUnreliableEvent(name)`.
- **`RemoteSanitizer`:** `assertBinaryBuffer(buf, maxBytes)` + unreliable channel rate limits.
- **`ProfileSchema` Fields Added:** `buildPresets` (`"PvP"`, `"Boss Farm"`, `"Naval"`), `awakenedMoves`, `shipMods`, `activeRiddleScroll`, `cargoRunsCompleted`. Unique `Player:SetAttribute` keys strictly `<= 64`.
- **Guardrails:** `--!strict`, `0` IP hits, `0` `Instance.new("Sound")`, `0` `InvokeClient`, `0` `.KeyboardCode`, `0` `Enum.Material.Neon`, `RGB <= 217`, `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`, `>= 44px` targets, `DeviceSafeInsets`, flat sibling `InputContext`s + isolated `InputBinding` leaves, `100%` humanoid hostiles, `0` 5-island microchip raids, clean 4-slot hotbar.
