# Legends of the Taros — Non-Destructive Sandbox Gameplay Audit, UI/UX Tab Ratings & Repair Plan (`first-sea-sandbox-ui-audit`)

> **Strictly Non-Destructive:** `0` files modified under `roblox/src/` (`git diff --name-only roblox/src/` is empty), `0` DataStore writes, `0` commits/pushes.  
> **Locked `/grill-me` Overrides Respected (PASSED):** `StatConfig.POINTS_PER_LEVEL = 9`, `108 + 5 = 113` Devil Fruits, `156` Titles (`#001–#153` + 3 Admin), `30,000 V| / 150 Tarots` escalated Pathway rerolls, `Tarots + Phial` duplicate Boss Accessory auto-salvage, Day-2 `#22` Pathway Eraser, `AdminWhitelist.luau` (`game.CreatorId` + Studio solo fallback).

---

## 1. Executive Health Scorecard

| Suite / Audit | Status | Key Result | Report |
|---|---|---|---|
| `sandbox_runtime_audit.py` | **PASS** | `35/35` checks (`83/83` compile, `274/274` requires, `0` cycles, `41` remotes) | canonical |
| `sandbox_playtest_sim.py` | **PASS** | `139/139` static contracts (`0` warn) + `26/26` VM beta flows | canonical |
| `run_sandbox_mechanics.py` | **PASS** | `139/139` headless Luau mechanics assertions | canonical |
| **W1** Static Engine & Stub Scan | **PASS** | `w1_static_scan.luau` compiles OK; `0` empty callbacks / `TODO`s; `6` Zero-Glow, `2` `TouchEnabled`, `0` `UnreliableRemoteEvent` | [w1_static.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w1_static.md) |
| **W2** Combat, Scaling, LagComp & Grapple | **PASS** | `70 PASS \| 0 FAIL \| 7 SPEC DRIFTS` (`1` P0 type bug, `8` P1, `4` P2) | [w2_combat.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w2_combat.md) |
| **W3** Powers, Exclusivity, Pathways & Races | **PASS** | `135 PASS \| 1 FINDING \| 2 INFO` (`1` P1 missing Gacha Pity, `1` P2 unused `DorsalFin`) | [w3_powers.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w3_powers.md) |
| **W4** Quests, `#2` Sanctum, Alchemy & `0.5x` Loot | **PASS** | `124 PASS \| 0 FAIL \| 5 FINDINGS` (`3` P1 incl. shared `airJumpUnlocked`, `2` P2) | [w4_progression.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w4_progression.md) |
| **W5** Naval, Orders, Codex, Titles & RBAC | **PASS** | `160 PASS \| 0 FAIL \| 4 FINDINGS` (**8 total `KeyboardCode` P0 crashes**, `2` P1) | [w5_naval_social.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w5_naval_social.md) |
| **W6** Tab-by-Tab UI/UX Ratings (`0–10`) | **PASS** | `19` tabs, **`7.21/10` avg** (`16` `< 8.0` **MANDATORY REPAIR**, `3` `8.0–9.9` **POLISH**) | [w6_ui_ux_ratings.md](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/w6_ui_ux_ratings.md) |
| **V1 / V2** Independent Verification | **APPROVED** | `0%` false positives across spot-checked `src/` citations & arithmetic | [v1](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/v1_sandbox_verification.md) / [v2](file:///home/antigravity/arthuronwubiko-cloud/taro-model/roblox/reports/swarm/v2_ui_verification.md) |

---

## 2. Full 19-Tab UI/UX Rating Table (Mobile `800x360` Tie-Breaker, `< 8.0` = Mandatory Repair)

| ID | Tab / Surface | Score | Gate | Mobile | Desktop | 2026 | Primary Source |
| :--- | :--- | :---: | :--- | :---: | :---: | :---: | :--- |
| **T01** | Core 4-Slot Hotbar & Status Bars | **7.6** | **MANDATORY REPAIR** | 7.2 | 8.8 | 6.8 | `HudAndMenus.luau:3255-3259,3706,4165` |
| **T02** | Mobile Skill Stack, Crosshair, Thumb Arc, Haki Pills & `mobileZoanBtn` | **6.4** | **MANDATORY REPAIR** | 5.8 | 6.5 | 6.9 | `HudAndMenus.luau:212,3116,3305-3306,4364-4367,4513` |
| **T03** | Left-Side Collapsible Menu Drawer & Currency/Quest Tracker | **6.6** | **MANDATORY REPAIR** | 5.5 | 8.2 | 6.1 | `HudAndMenus.luau:2995,3247,3978-3984,4083` |
| **T04** | Stats Tab (`9 pts/lv`) | **7.4** | **MANDATORY REPAIR** | 6.5 | 8.6 | 7.1 | `HudAndMenus.luau:310,325,3564` |
| **T05** | Items / Bag & `ItemTooltipComponent` | **6.8** | **MANDATORY REPAIR** | 5.8 | 7.8 | 6.8 | `HudAndMenus.luau:505,575,620`; `ItemTooltipComponent.luau:96,108,122` |
| **T06** | Pathway Ranks & Elixir Ledger (`Rank 9→1`) | **7.8** | **MANDATORY REPAIR** | 7.4 | 8.4 | 7.6 | `HudAndMenus.luau:712-739` |
| **T07** | Titles Tab (`156` Titles Vault) | **6.5** | **MANDATORY REPAIR** | 5.8 | 7.4 | 6.3 | `HudAndMenus.luau:761-762,3566` |
| **T08** | Shop Tab (Perm Fruits, 4H Stock & Gacha) | **7.3** | **MANDATORY REPAIR** | 6.6 | 8.2 | 7.1 | `HudAndMenus.luau:1747-1958` |
| **T09** | Party / Mutual Allies Tab | **7.1** | **MANDATORY REPAIR** | 6.0 | 8.2 | 7.1 | `HudAndMenus.luau:962-1172` |
| **T10** | Codes Tab (Promo Redemption) | **8.2** | **POLISH UPGRADE** | 8.0 | 8.6 | 8.0 | `HudAndMenus.luau:848-882` |
| **T11** | JourneyMap Tab (21-Island Chart) | **6.9** | **MANDATORY REPAIR** | 5.8 | 8.0 | 6.9 | `HudAndMenus.luau:885-959` |
| **T12** | Settings Tab (UI Scale `75–125%`, Theme, Fast Mode) | **7.9** | **MANDATORY REPAIR** | 7.6 | 8.4 | 7.7 | `HudAndMenus.luau:2718-2803`; `TarosStyleSheet.luau:245` |
| **T13** | Quest Giver Dialog (63-Island Atlas) | **8.1** | **POLISH UPGRADE** | 7.6 | 8.8 | 7.9 | `QuestAndApothecaryUI.luau:197-274` |
| **T14** | `#2` Sanctum & Apothecary Cauldron UI | **7.4** | **MANDATORY REPAIR** | 6.6 | 8.5 | 7.1 | `QuestAndApothecaryUI.luau:277-555` |
| **T15** | Naval Boat Dealer Showroom (14 Vessels) | **8.4** | **POLISH UPGRADE** | 8.2 | 8.8 | 8.2 | `HudAndMenus.luau:1616-1693` |
| **T16** | `NavalTurretHUD` (`InputContext` 2500 & Aiming Arc) | **6.7** | **MANDATORY REPAIR** | 5.2 | 8.4 | 6.5 | `NavalTurretHUD.luau:178-213,263-264,335-346` |
| **T17** | Secret Order / Aura Bounty / `#0` Dummy Modal | **6.9** | **MANDATORY REPAIR** | 6.2 | 7.8 | 6.7 | `SocialAndCodexUI.luau:94-223`; `Main.client.luau:203-205` |
| **T18** | 8-Tab Discovery Codex Modal *(lowest)* | **5.8** | **MANDATORY REPAIR** | 5.6 | 6.2 | 5.6 | `HudAndMenus.luau:1699-1701,2828-2831`; `SocialAndCodexUI.luau:260-285` |
| **T19** | Overhead Titles & `TextChatService` Prefix UI | **7.2** | **MANDATORY REPAIR** | 6.6 | 8.6 | 6.4 | `ChatAndOverheadTitleController.luau:109,208-217` |
| — | **OVERALL AVERAGE (19 Surfaces)** | **7.21** | **16 REPAIR / 3 POLISH** | **6.47** | **8.11** | **6.93** | — |

---

## 3. Deduplicated Master Findings Register

### `[P0 CRASH / CRITICAL]`
1. **Invalid `ProximityPrompt.KeyboardCode` (8 runtime crash sites across 5 files):** `ProceduralShipBuilder.luau:334,773`, `SocialCodexService.luau:339`, `PhenomenaClockService.luau:203`, `WorldBuilder.luau:172,1129,1279`, `WildFruitTreeService.luau:81` — must be `KeyboardKeyCode`.
2. **Codex Tab-Click Closes Modal (`T18`):** `HudAndMenus.luau:1699-1701` calls `HudAndMenus.openModal("Codex")`, hitting the toggle-close guard at `:2828-2831`. Also `SocialAndCodexUI.luau:270-285` never renders individual entries of the selected category.
3. **Invalid `playHaptic("GameplayExplosion")` Literal:** `VfxController.luau:1150` fails strict union check and silently degrades to `GameplayCollision` (should be `"HeavyImpact"`).

### `[P1 SPEC DRIFT / MANDATORY UI REPAIR]`
1. **Zero-Glow Law (`6` hits):** `TextStrokeTransparency < 1` at `ChatAndOverheadTitleController.luau:109` (`0.25`), `VfxController.luau:796` (`0.65`), `NpcRigBuilder.luau:1208` (`0.2`) & `:1219` (`0.15`), `WorldBuilder.luau:2434` (`0.7`) & `:2445` (`0.7`).
2. **Codex `100%` Unreachable for Non-Admins:** `DiscoveryCodexConfig.luau:146` counts `3` `adminOnly` titles (`418/421` max -> blocks `codex_100` & `#144`).
3. **`#0` DPS Dummy Title Hook Unwired:** `SocialCodexService.luau:356-416` never calls `TitleService.checkFeatureUnlocks({ dummyComboTotal = ... })` (`#138/#139` unreachable).
4. **Mobile `800x360` Collisions & Touch Targets (`20` overlaps/clips, `29/42` buttons `< 44px`):** `skillStackFrame` vs `mobileCluster` (`46px` SafeArea overlap), `NavalTurretHUD` `HelmPanel` seated collision + dual-fire + missing `[Z]` `InputAction`, `menuDrawer` vs thumbstick, `Race/Relics` `ornBtn` right-edge clip, missing `DeviceSafeInsets`, `StateSync` scroll-reset, `SocialCodexSync` no live modal refresh, no Desktop Zoan toggle keybind (`[Y]`).
5. **Combat & Scaling Drifts (W2):** `LagCompService.luau:196` missing `>220ms` spoof reject; `CombatConfig.luau:28,81` (`PARRY_ACTIVE_SEC=0.24`, `INSTINCT_MAX_DODGES=4`); `Main.server.luau:638,1252` (Power Bomb `0.65s` vs `1.75s` stun); `[B]` vs `[F]` Posture Block keybind; `PlayerDataService.luau:234-235` (`airJumpUnlocked`/`flashStepUnlocked` default `true`, blocking `LearnGeppo` `10k V|` & `LearnFlashStep` `100k V|`); `GrappleService.luau:289-312` skips `[X]` Mastery `15`, scaling & double-casts with `Main.client`; `MasteryConfig.luau:65,125` (`+3` `masteryReq=200 > 180`, unchecked server-side, `bonusPct` vs `stars*6%`) & `WeaponsCatalog.luau:270,482` (`xMastery > 180`).
6. **Progression & Powers Drifts (W3/W4):** `QuestService.luau:467-482` skips `RequiredLevel` on `islandIndex` Boss accept; `PotionDropResolver.luau:97` drops unusable duplicate `Seq 8` potion (needs `targetSeq >= curSeq` check); missing Devil Fruit `10/30/120` Gacha Pity API (`DevilFruitRegistry` / `ProfileSchema_v2`).
7. **2026 Modernization Drifts (W1/W6):** Legacy `UserInputService.TouchEnabled` (`HudAndMenus.luau:212,4367`); `TarosStyleSheet.luau:245` unconditional `applyFallbackColors`; core combat/HUD/grapple missing flat sibling `InputContext` containers.

### `[P2 POLISH]`
- `M1` combo multipliers (`1.12/1.24/1.36`) flattened to `1.0` (`Main.server.luau:1175`); Slot `[3]` `zMastery`/`xMastery` unchecked (`Main.server.luau:1347-1359`); `13` Sea 2/3 Horizon styles have `moves = {}` (`CombatStyleRegistry.luau:202-214`, safely gated); `ZoanRigBuilder.luau:202,280-281` unused `DorsalFin` template; `BossArchetypeConfig` vs `QuestGiverAtlas` drop-family alignment (`11/20` Sea-1 islands); `SeaRouterService.luau:193-197` Sea 3 toast copy; stale `"105+"` Titles modal header (`HudAndMenus.luau:761-762`); `0` `UnreliableRemoteEvent` adoption; `ItemEffectCatalog` / `EquipmentStatAggregator.temperDamageBonusPct` unused return.

---

## 4. 4-Batch Reviewable Repair Roadmap

Approve any or all batches before production edits begin in `roblox/src/`:

1. **Batch 1 — P0 Crashes, Critical Bugs & Zero-Glow Law** *(Highest ROI, ~11 files)*
   - Fix all 8 `ProximityPrompt.KeyboardCode -> KeyboardKeyCode` sites + add static regression check.
   - Fix `HudAndMenus.luau:1699-1701` Codex tab-click closing modal + render entries in `SocialAndCodexUI.luau`.
   - Fix `VfxController.luau:1150` (`"HeavyImpact"`), all 6 `TextStrokeTransparency = 1` hits, `DiscoveryCodexConfig.luau:146` (`153` public titles), and `SocialCodexService.luau` dummy title hook (`#138/#139`).
2. **Batch 2 — Mobile `800x360` SafeArea, `>= 44px` Touch Targets & Modal UX (`T01–T19`)**
   - Resolve `skillStackFrame`/`mobileCluster`, `NavalTurretHUD` `HelmPanel` (plus dual-fire & `[Z]` `InputAction`), `menuDrawer`/thumbstick, and `Race/Relics` `ornBtn` clip; add `DeviceSafeInsets`; add Desktop Zoan `[Y]` toggle; raise `<44px` controls to `>=44px`; add Bag sub-tabs & Tooltip `TextSize >= 11`; preserve `CanvasPosition` on `StateSync`; refresh `SecretOrder`/`Codex` on `SocialCodexSync`; update Titles `"105+"` -> dynamic `156`.
3. **Batch 3 — Combat, LagComp, Movement, Grapple & Blacksmith P1 Spec Drifts**
   - `LagCompService` `>220ms` spoof reject; `CombatConfig` `PARRY_ACTIVE_SEC=0.28`, `INSTINCT_MAX_DODGES=3` (`3->8`); Power Bomb `1.75s` stun; `[F]` Posture Block alignment; `airJumpUnlocked`/`flashStepUnlocked = false` + server gates (`10k`/`100k V|`); `GrappleService` `[X]` Mastery 15 + scaling + double-cast fix; `#3 Blacksmith` `+3` `masteryReq=150`, server check, unified `bonusPct`, and Sea 1 `xMastery <= 180`.
4. **Batch 4 — Progression, Gacha Pity & 2026 Engine Modernization**
   - `QuestService` `RequiredLevel` check on `islandIndex` Boss accept; `PotionDropResolver` `targetSeq >= curSeq` guard; `SeaRouterService` Sea 3 toast copy; Devil Fruit `10/30/120` Gacha Pity API; `PreferredInput == Enum.PreferredInput.Touch`; gate `TarosStyleSheet.applyFallbackColors`; flat sibling `InputContext` migration for core combat/HUD/grapple; optional `UnreliableRemoteEvent` VFX relay.
