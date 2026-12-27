# Wave 5 Naval Architecture, Secret Orders, Titles, RBAC & Telemetry Audit (`w5_naval_social.md`)

**Agent:** `@naval-social-rbac` | **Swarm:** `first-sea-sandbox-ui-audit`  
**Harness:** `roblox/tests/sandbox/w5_naval_social_sandbox.luau` (executed via `run_all_sandboxes.py` in headless Luau VM `/tmp/luau_bin/luau`)  
**Scope:** Non-destructive read-only audit of `roblox/src/` (0 source edits, 0 DataStore writes).

---

## 1. Executive Summary

| Metric | Result |
|---|---|
| Headless Luau VM execution | **160 PASSED \| 0 FAILED \| 4 AUDIT FINDINGS** (+6 extra `KeyboardCode` crash sites found via repo-wide grep = **8 total**) |
| DataStore writes | **0 (PASS)** |
| Locked code defaults | `156` Titles (`#001–#153` + 3 Admin) and `AdminWhitelist.luau` (`CreatorId` + Studio solo fallback) — **PASSED** |

---

## 2. Suite-by-Suite Matrix

| Section | Coverage | Result |
|---|---|---|
| **1. Naval Architecture & `ProceduralShipBuilder`** | `14` bespoke niche vessels (`9` Sea 1 + `3` Sea 2 + `2` Sea 3; `5` Unarmed + `9` Armed; RGB `<=217`; `0 V|` recall/repair), `7` turret archetypes, `3` free ammo modes (`Iron/Chain/Grape`), `Motor6D` kinetics, non-glowing `HullHpBillboard` | **PASS** (**CRITICAL `[P0]`**: `ProximityPrompt.KeyboardCode`!) |
| **2. Weather, `GerstnerWaveField`, `BoatService`, `SeaDangerService`** | `5` weather cells, `450`-stud Safe-Harbor shield, `6`-point Gerstner + `#16` 90° vertical waterfall spline, `5%` armor mitigation, Chain `4s` rudder slow, Hornacis `2.5s` Phase-Slip immunity, `0 HP` sinking + `+4,500` Sea-3 Aura + `15s` dock respawn cooldown, Danger 5 vortex current | **PASS** |
| **3. Secret Orders, Mercy Shield, Bounty, `#0` Dummy & Codex** | `5,000 V|` Order fee, `30`-member cap, `8` Heraldry colors (`RGB <=217`), live `OrderHeraldryPanel` tinting, auto-ally friendly-fire immunity, `900s` Mercy Shield, `10%` Aura Bounty (`+1,800 V|`), `3` Dummy modes, `8`-Tab Codex (`25/50/75/100%` milestones) | **PASS** (**CRITICAL `[P0]`** + **`[P1]`** `codex_100` & Dummy title hook) |
| **4. 156-Title Registry & `TitleService`** | `156` unique titles, Safe-Zone equip gate, feature unlock hooks | **PASS** |
| **5. Zero-Trust RBAC, Dev Arsenal & `TelemetryService`** | `DevFruit_Shinmei`, Pathway `#31`, `Seq 0` (`2.00x`, `30s` stun), `[C]` profile-safe kick (cancel trade + save + audit + kick), creator self-ban guard, spoof auto-strip, `0` public pool leaks, `6/6` Telemetry event emitters | **PASS** |

---

## 3. Verified Findings & Implementation Blueprints

### `[P0 CRASH]`
1. **W5-P0-1 — Invalid `ProximityPrompt.KeyboardCode` Property (8 Runtime Crash Sites Across 5 Files):**
   - **Evidence:** Roblox's `ProximityPrompt` property is **`KeyboardKeyCode`**, NOT `KeyboardCode`. Assigning `prompt.KeyboardCode` throws a fatal runtime error in live Roblox Studio on ship spawn, dummy spawn, wild fruit spawn, island prompt build, and phenomenon altars:
     1. `roblox/src/shared/ProceduralShipBuilder.luau:334` (`Enum.KeyCode.F`)
     2. `roblox/src/shared/ProceduralShipBuilder.luau:773` (`Enum.KeyCode.G`)
     3. `roblox/src/server/SocialCodexService.luau:339` (`Enum.KeyCode.E`)
     4. `roblox/src/server/PhenomenaClockService.luau:203` (`Enum.KeyCode.E`)
     5. `roblox/src/server/WorldBuilder.luau:172` (`Enum.KeyCode.E`)
     6. `roblox/src/server/WorldBuilder.luau:1129` (`Enum.KeyCode.E`)
     7. `roblox/src/server/WorldBuilder.luau:1279` (`Enum.KeyCode.E`)
     8. `roblox/src/server/WildFruitTreeService.luau:81` (`Enum.KeyCode.E`)
   - **Blueprint:** Global surgical rename `KeyboardCode` -> `KeyboardKeyCode` across all 8 lines, plus add a static regression check in `sandbox_runtime_audit.py` asserting `0` hits for `\.KeyboardCode\b`.

### `[P1 SPEC DRIFT]`
1. **W5-P1-1 — `codex_100` (`+1,200 Tarots`) & Title `#144` Unreachable for Non-Admins (`DiscoveryCodexConfig.luau:146`):**
   - **Evidence:** Line `146` sets `local totalTitles = #(TitleRegistry.LIST or {})` (`156`, comment still says `-- 153`), counting the `3` `adminOnly` titles (`#000`, `#A01`, `#A02`). Normal players cap at `418 / 421` (`99.3%`), permanently blocking `codex_100` and Title `#144`.
   - **Blueprint:** Filter out `def.adminOnly == true` when computing `totalTitles` and `unlockedTitles` in `DiscoveryCodexConfig.luau:146-149` so public Codex completion is `418 / 418` (`153` public titles).
2. **W5-P1-2 — `#0` DPS Dummy Title Hook Unwired (`SocialCodexService.luau:356-416`):**
   - **Evidence:** `damageDummyInRadius` increments `dummyComboTotal` without calling `TitleService.checkFeatureUnlocks({ dummyComboTotal = dummyComboTotal })`, leaving Titles `#138` (*Sanctuary Sparring Master*) and `#139` (*Ten-Thousand-DPS Breaker*) unreachable.
   - **Blueprint:** Inside `SocialCodexService.damageDummyInRadius` right after updating `dummyComboTotal` (line `401`), call `TitleService.checkFeatureUnlocks(attacker, attackerSession.profile, { dummyComboTotal = dummyComboTotal })`.
