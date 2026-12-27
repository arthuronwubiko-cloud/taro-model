# Wave 4 Quests, `#2` Sanctum, Alchemy, `0.5x` Loot & Cross-Sea Audit (`w4_progression.md`)

**Agent:** `@quests-alchemy-loot` | **Swarm:** `first-sea-sandbox-ui-audit`  
**Harness:** `roblox/tests/sandbox/w4_progression_sandbox.luau` (executed via `run_all_sandboxes.py` in headless Luau VM `/tmp/luau_bin/luau`)  
**Scope:** Non-destructive read-only audit of `roblox/src/` (0 source edits, 0 DataStore writes).

---

## 1. Executive Summary

| Metric | Result |
|---|---|
| Headless Luau VM execution | **124 PASSED \| 0 FAILED \| 5 FINDINGS** |
| DataStore writes | **0 (PASS)** |
| Locked code defaults | `5,000 V|` Initiation, `30,000 V|/150T` Reroll, Day-2 `#22` Eraser, `Tarots+Phial` BossAcc auto-salvage — **PASSED** |

---

## 2. Suite-by-Suite Matrix

| Section | Coverage | Result |
|---|---|---|
| **0. Boot & Acyclic Load** | All 16 progression/loot/alchemy modules load cleanly | **PASS** |
| **1. `ProfileSchema_v2` & Receipts** | Legacy `"Carrots"` -> `"Tarots"` migration, `processedReceipts` idempotency, foreign session lock -> `loadFailed` write-guard | **PASS** |
| **2. First-Join `#1` Onboarding** | `Lv 1`, `0 V|`, `9` Stat Points (override PASS), Home = `tingen_docks` (never `#0`), `Unawakened Mortal`, `FirstJoinFocus` fired, Q1 -> `+150 V|` -> `100 V|` Grapple | **PASS** |
| **3. 63-Island Quest Atlas & `QuestService`** | Sea 1 (`27`), Sea 2 (`19`), Sea 3 (`17`) dockside givers; Boss Warrant accept/turn-in | **PASS** (1 `[P1]` finding: `RequiredLevel` bypass) |
| **4. `#2` Sanctum & Alchemy** | Madame Daly `5,000 V|` init, `30k V|/150T` reroll, Old Neil Cauldron & `3:1` Transmutation, 6 Order Mentors | **PASS** (1 `[P1]` finding: `airJumpUnlocked=true` blocks `LearnGeppo`) |
| **5. `0.5x` Drop Tables & Hard Pity** | `60` Boss Accessories (`26+17+17`), `12` Sealed Relics, Personalized Boss Full Potions + Cache fallback, Reagents | **PASS** (1 `[P1]` finding: Seq 8 duplicate potion) |
| **6. `EquipmentStatAggregator` & Catalog** | Global caps (`CDR <= 28%`, `DR <= 45%`, `BonusInstinctDodges <= 4`), `ItemEffectCatalog` (`163` entries) | **PASS** |
| **7. Boss Archetypes, 20-Day Clock & Sea Gate** | `6` Archetypes (`#1–#20`), Phenomena `#21–#26`, Day 4 Full Moon, Sea 2 4-item eligibility, `TeleportAsync` ticket hygiene, Sea 3 seal | **PASS** (2 `[P2]` findings) |

---

## 3. Verified Findings & Implementation Blueprints

### `[P1 SPEC DRIFT]`
1. **W4-P1-1 — Boss Warrant Level-Gate Bypass (`QuestService.luau:467-482`):**
   - **Evidence:** `handleAction({ action = "Accept", islandIndex = 20, kind = "Boss" })` skips `quest.RequiredLevel`, allowing a `Lv 1` player to accept the `Lv 1840` Boss Warrant (`Sea1_20_Q5B`). Contrast with the `questId` path at line `459`, which checks `RequiredLevel`.
   - **Blueprint:** Validate `if (session.profile.level or 1) < (quest.RequiredLevel or 1) then notify(...); return end` inside the `islandIndex`+`kind` branch at `QuestService.luau:467-482`.
2. **W4-P1-2 — Unusable Duplicate `Seq 8` Boss Potion (`PotionDropResolver.luau:84-126`):**
   - **Evidence:** A `Seq 8` player defeating an Early-Ring Boss (`#1–#7`, `islandGrade = 8`) receives an unusable duplicate `seer_of_fog_Seq8` potion instead of a Distilled Arcana Cache because line `97` omits a `targetSeq >= curSeq` check.
   - **Blueprint:** In `PotionDropResolver.luau:97`, when `curSeq ~= nil and targetSeq >= curSeq`, fall back directly to the Distilled Arcana Cache reward (or roll reagents/Tarots).
3. **W4-P1-3 — `LearnGeppo` (`10,000 V|`) Unreachable (`PlayerDataService.luau:234`):**
   - **Evidence:** `createDefaultProfile()` sets `airJumpUnlocked = true`, making `PathwayDivinerService.luau:141-160` (`LearnGeppo`, `10,000 V|`) unreachable for normal players. *(Cross-ref `W2-P1-6`.)*
   - **Blueprint:** Default `airJumpUnlocked = false` (and `flashStepUnlocked = false`) in `PlayerDataService.luau:234-235` and gate client/server usage.

### `[P2 POLISH]`
1. **W4-P2-1 — Boss Archetype vs Characteristic Drop Family Mismatch (`BossArchetypeConfig.luau:120-141` vs `QuestGiverAtlas.luau:259-278`):** 11/20 First-Sea islands differ (e.g., `#3 Smog-Foundry` is `Cataclysm` in `BossArchetypeConfig` vs `Bulwark` in `QuestGiverAtlas`). Align tables so boss fights telegraph their drop family.
2. **W4-P2-2 — Sea 3 Fallback Toast Copy (`SeaRouterService.luau:193-197`):** Studio fallback hardcodes `"Second Sea passage UNLOCKED! ... Sea2PlaceId"` even when `targetSeaId == 3`. Interpolate `targetSeaId` and `"Sea3PlaceId"`.
