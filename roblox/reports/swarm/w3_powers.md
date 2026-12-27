# Wave 3 Powers, Exclusivity, Pathways, Presence Suppression & Lineages Audit (`w3_powers.md`)

**Agent:** `@powers-lineages-sandbox` | **Swarm:** `first-sea-sandbox-ui-audit`  
**Harness:** `roblox/tests/sandbox/w3_powers_sandbox.luau` (executed via `run_all_sandboxes.py` in headless Luau VM `/tmp/luau_bin/luau`)  
**Scope:** Non-destructive read-only audit of `roblox/src/` (0 source edits, 0 DataStore writes).

---

## 1. Executive Summary

| Metric | Result |
|---|---|
| Headless Luau VM execution | **135 PASSED \| 1 REAL FINDING (`em=2 mp=2`) \| 2 INFO NOTES** |
| DataStore writes | **0 (PASS)** |
| Locked `/grill-me` overrides | `108` playable + `5` Sea-2 preview = **`113` Fruits**, `30k V|/150T` Pathway reroll, Day-2 `#22` Eraser — **PASSED** |

---

## 2. Suite-by-Suite Matrix

| Suite | Coverage | Result |
|---|---|---|
| **1. `LoadoutExclusivityService`** | Strict 1-Fruit & 1-Pathway max (incl. Dark `Yami`), Mastery archiving, `erasePathway` -> `UnawakenedMortal` | **PASS** |
| **2. `DevilFruitRegistry`** | `108` playable (`Paramecia=76`, `Zoan=21`, `Logia=11`) + `5` `#20` previews, Domain Sure-Hits, 4h UTC Stock rotation | **PASS** (1 `[P1]` info note: no Gacha Pity API) |
| **3. `ZoanRigBuilder`** | All 21 Zoans Hybrid/FullBeast, hurtbox caps (`<=6.5` rad / `<=14.0` hgt), `<=1` Highlight, 8GB-RAM `nil`-budget primitive fallback, 11 Logia weapon limbs | **PASS** (1 `[P2]` finding: `DorsalFin` template unused, `em=2 mp=2`) |
| **4. `WildFruitTreeService`** | Initial spawn, 3/day cap, max 1 fruit per `"FruitSpawnTree"`, claim frees slot, 20m despawn | **PASS** |
| **5. `TradingService`** | `loadFailed` write-guard on Invite/Accept, `Invite`/`DeclineInvite`/`AcceptInvite`, empty `(0,0)` reject, `>40%` parity reject (`fire` vs `kilo`), `<=40%` accept (`fire` vs `ice`), atomic swap, immediate `savePlayer`, Title `#069` | **PASS** |
| **6. `PathwayRegistry` & Per-Sea Caps** | All 30 Pathways, Sea 1 `<=Seq 7 / Mas 180`, Sea 2 `<=Seq 4 / Mas 450`, Sea 3 `<=Seq 1 / Mas 600` (incl. Demigod Ritual gate) | **PASS** |
| **7. `PresenceSuppressionService` & `AllyService`** | 135-stud same-Pathway rival suppression (Gap 1 `-10%/-15%`, Gap 2 `-15%/-22%`, `136` st `0%`), Mutual Ally `0%` suppression & friendly-fire block, Duo Resonance `+6%` self / `+3%` radiated (`+9%` total, `0%` unallied, `0%` at `185` st) | **PASS** |
| **8. `RaceRegistry` & Oklab Tri-Tag** | All 8 Races (`150` Tarots reroll), Tri-Tag `+3%/+5%/+8%`, Oklab colors strictly `[0.06, 0.85]`, `ProfileSchema_v2` `raceVersion` clamp `1..4` | **PASS** |

---

## 3. Verified Findings & Implementation Blueprints

### `[P1 SPEC DRIFT]`
1. **W3-P1-1 — Missing Devil Fruit `10/30/120` Gacha Pity API:**
   - **Evidence:** `DevilFruitRegistry` and `ProfileSchema_v2.createDefaultHorizonFields()` have zero `fruitGachaPity` / `GACHA_HARD_PITY` / `rollGachaWithPity` API (`rg -in "gachaPity|GACHA_HARD_PITY|fruitGacha" roblox/src/` returned 0 hits).
   - **Blueprint:** Add `fruitGachaPity = { rare = 0, legendary = 0, mythical = 0 }` to `ProfileSchema_v2`, add `GACHA_PITY = { Rare = 10, Legendary = 30, Mythical = 120 }` + `rollGachaWithPity(pityState)` to `DevilFruitRegistry`, and route `#0` Fruit Gacha through it (keeping `DevFruit_Shinmei` strictly excluded).

### `[P2 POLISH]`
1. **W3-P2-1 — Unused `DorsalFin` `EditableMesh` Template (`ZoanRigBuilder.luau:202,280-281`):**
   - **Evidence:** Headless run logged `em=2 mp=2` (only `Horn` and `WingPlate` were instantiated). Zero Zoan overlay part names contain `"Crest"`, `"Fin"`, or `"Spine"`, so `DorsalFin` is dead code.
   - **Blueprint:** Rename dorsal crest/ridge parts on aquatic/draconic Zoans (e.g., `azure_dragon`, `allosaurus`, `spinosaurus`/`turtle`) to include `"Crest"` / `"Spine"` / `"Fin"`, or remove the unused branch to simplify maintenance.
