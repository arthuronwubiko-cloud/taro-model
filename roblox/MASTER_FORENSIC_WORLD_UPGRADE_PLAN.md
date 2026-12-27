# `MASTER_FORENSIC_WORLD_UPGRADE_PLAN.md` — `helium-high-forensic-world-upgrader`

> **Swarm Name:** `helium-high-forensic-world-upgrader`
> **Mandatory Worker Model Policy:** Every spawned `@worker` and `@verifier` runs strictly as **`Helium High`** (no downgrades).
> **Strict Workspace Isolation:** Modify **ONLY** `roblox/` (`Luau` / `Rojo`). Leave `site/`, `vercel.json`, `lotm_vertical_slice/`, and `.agents/` untouched.

## 1. Locked `/grill-me` Decisions

| Domain | Locked Choice |
| :--- | :--- |
| **Domain 1 — Island Spawning & Streaming** | Enable `StreamingEnabled = true` in `roblox/default.project.json`; `ModelStreamingMode.Persistent` on Hubs (`#0`) & Starter Islands (`#1`, `Sea2_01`, `Sea3_01`) + persistent server collision floor slabs under all spawns/docks; `Atomic` on outer islands; 63-island `IslandCoordinateAtlas` (`>= 1,500` stud sailing clearance, `0` overlaps); `PierDeckY = SeaLevelY + 6.5`, `-85 stud` tapered seabed skirts; 2-phase hydration (`PostSimulation:Wait()` + downward ground-snap `Raycast`); `SpawnStreamGuard` (`RequestStreamAroundAsync` + temporary anchor lock). |
| **Domain 2 — Starter-Island Sea Map Boards** | *Blox Fruits* × *King Legacy* Hybrid Dockside Chart Pavilion on `#1 North Docks`, `#0 Tarot Sanctuary` (hub mirror), `Sea2_01 Grand Port Pier`, and `Sea3_01 Star Harbor Pier`. Selecting an island pin sets a **3D Sailing Waypoint Beacon only** (HUD compass bearing pill + distance + subtle horizon light-column auto-clearing on harbor entry with a non-vocal brass bell chime + Instance Streaming sea-lane pre-fetching). |
| **Domain 3 & 4 — Security, Foresight, Grace & Stubs** | Centralized `RemoteSanitizer` (`NaN`/`±inf`/UTF-8/cycles/rate limits); atomic per-player `TOCTOU` mutexes; Stasis/`InUseLock`/waterfall/`40:00` soft-lock teardowns; 6 server table memory-leak fixes; zero legacy `Sound` instances; **Hybrid `BindToSimulation` Server Authority** (`200ms` rewind fallback); `+4` bonus Foresight dodge cap + **Blox-Fruits-style Foresight** (auto-dodge non-breakers, `3.5s` guard-break crack, smooth dodge regen, HUD pips); `90s` PvE Disconnect Grace Ledger (no PvP combat-log shield); duplicate Boss Accessories auto-salvage into `Tarots (𝕋)` + `2x` Phials; full `Z/X/C` moves for all `13` Sea 2/3 Combat Styles; `158` Titles. |
| **Domain 5 & 6 — Late-2026 Performance & Best-Pick Upgrades** | Function-level `@native` + `vector` SIMD, `EditableMesh:BatchAdd` + `CreateDataModelContentAsync` freeze w/ `pcall` primitive fallback, `BinaryPacketCodec` (`< 64B` `buffer` packets), `StyleLink` + `20`-row `ScrollingFrame` virtualization, `ThermalFpsGovernor` (`> 28ms` EMA), 2026 5-arg `AnalyticsService:LogJourneyEvent` (incl. Map Board pin→arrival), `TextService` Order filter, `RejectCharacterDeletions = "Enabled"`, `OrderedDataStore:BatchGetAsync`, `UiBurstFx` (`ParticleEmitter2D` w/ matte fallback), and lightweight R15 `ProceduralIkHook`. |
| **Domain 7 — Plain-English Rebrand (`0` IP Hits)** | Full rebrand across display text, internal IDs, and 9 IP-bearing filenames + `LegacyIdMigrationService.luau` (`SCHEMA_VERSION = 3`) + unlock & clean `AccessoriesAndPassives.luau` + `ip_cleanroom_audit.py`. **Core Terms:** `Spirit Herbs` (`Special` / `Elemental` / `Beast` / `Prime Beast` / `Mythic Beast`, faceted/ribbed herb pods — zero swirls), `Rank 9..0` (`Rank 0` Dev-only), `Path Mastery` & `Tuning`, `Aura` & `Foresight`, `Air Step`, `Flash Step`, `Flame Step`, `Bound Relics`. **Preserved:** `Verits (V|)`, `Tarots (𝕋)`, `Aura`, `Shinmei Fruit` (`DevFruit_Shinmei`). |

## 2. Nine File Renames
- `roblox/src/shared/Fruits/DevilFruitTypes.luau` → `roblox/src/shared/Herbs/SpiritHerbTypes.luau`
- `roblox/src/shared/Fruits/DevilFruitRegistry.luau` → `roblox/src/shared/Herbs/SpiritHerbRegistry.luau`
- `roblox/src/shared/Fruits/Fruits_Common_Uncommon.luau` → `roblox/src/shared/Herbs/Herbs_Common_Uncommon.luau`
- `roblox/src/shared/Fruits/Fruits_Rare.luau` → `roblox/src/shared/Herbs/Herbs_Rare.luau`
- `roblox/src/shared/Fruits/Fruits_Legendary_Mythical.luau` → `roblox/src/shared/Herbs/Herbs_Legendary_Mythical.luau`
- `roblox/src/server/ZoanRigBuilder.luau` → `roblox/src/server/BeastRigBuilder.luau`
- `roblox/src/shared/TingenHarborGrapple.luau` → `roblox/src/shared/HarborGrappleConfig.luau`
- `roblox/src/shared/SealedRelicRegistry.luau` → `roblox/src/shared/BoundRelicRegistry.luau`
- `roblox/src/shared/SealedArtifactRegistry.luau` → `roblox/src/shared/BoundArtifactRegistry.luau`

## 3. Canonical Disjoint `Helium High` Swarm Ownership

| Wave | Worker | Scope |
| :---: | :--- | :--- |
| 1 | `w1-island-spawn-and-mapboards` | New `IslandCoordinateAtlas`, `IslandSpawnService`, `SpawnStreamGuard`, `SeaMapBoardService`, `StarterSeaMapBoardController.client`; edits `WorldBuilder`, `NpcRigBuilder`, `WildFruitTreeService` |
| 1 | `w2-normal-names-and-migration` | New `LegacyIdMigrationService`; renames/edits `Herbs/*`, `HarborGrappleConfig`, `BoundRelicRegistry`, `BoundArtifactRegistry`, and all shared registries + `BootScreen.client` (`AccessoriesAndPassives`, 13 Sea 2/3 styles, 158 titles, `Remotes`, `ProfileSchema_v2`) |
| 1 | `w3-security-persistence-rbac` | New `RemoteSanitizer`, `DisconnectGraceService`; edits `Main.server`, `PlayerDataService`, `AdminRBACService`, `AdminWhitelist`, `AllyService`, `TradingService`, `PathwayDivinerService`, `PotionAlchemyService`, `PotionDropResolver`, `QuestService`, `SeaRouterService`, `SocialCodexService`, `StatService`, `TelemetryService`, `TitleService`, `LoadoutExclusivityService`, `roblox/default.project.json` |
| 1 | `w4-combat-cooldowns-and-fixes` | `DeveloperArsenalService`, `AbilityCooldownService`, `LagCompService`, `EquipmentStatAggregator`, `EnemyAIServer`, `SeaDangerService`, `PhenomenaClockService`, `PresenceSuppressionService`, `GrappleService`, `CooldownConfig`, `CooldownCalculator` |
| 1 | `w5-luau-native-slim-optimizer` | New `BinaryPacketCodec`; renames `ZoanRigBuilder` → `BeastRigBuilder`; edits `GerstnerWaveField`, `WaveMath`, `ProceduralShipBuilder`, `BoatBuilder`, `BoatService`, `GrappleController`, `PbrMaterialInit.client`, `MaterialRegistryService`, `VfxController` |
| 1 | `w6-easy-controller-ui-upgrades` | New `ThermalFpsGovernor`, `UiBurstFx`, `ProceduralIkHook`; edits `TarosStyleSheet`, `HudAndMenus`, `ChatAndOverheadTitleController`, `Main.client`, `QuestAndApothecaryUI`, `SocialAndCodexUI`, `NavalTurretHUD`, `ItemTooltipComponent`, `CooldownHUDController`, `EasyGamepadController`, `EasyGamepadUINavigator`, `GamepadSmartAssist` |
| 2 | `verifier-world-and-cleanroom` | New `roblox/tests/ip_cleanroom_audit.py` & `roblox/tests/test_islands_and_mapboards.py` |
| 2 | `verifier-security-perf-ui` | Updates all 8 existing suites (unlocks `AccessoriesAndPassives.luau` in `sandbox_runtime_audit.py`), adds security/codec/grace/Foresight/UI tests, runs `python3 roblox/tests/run_all_tests.py` (10/10 green) |
