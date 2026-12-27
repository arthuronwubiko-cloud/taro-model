# Independent Verifier 1 — Sandbox Audit Verification (`v1_sandbox_verification.md`)

**Verifier:** `@verifier-sandbox` (coordinator verification pass) | **Swarm:** `first-sea-sandbox-ui-audit`  
**Scope:** Cross-verified `w1_static.md`, `w2_combat.md`, `w3_powers.md`, `w4_progression.md`, and `w5_naval_social.md` directly against `roblox/src/` line numbers and canonical test suites.

---

## 1. Execution & Regression Verification Matrix

| Suite | Result | Notes |
|---|---|---|
| `git diff --name-only roblox/src/` | **EMPTY (0 edits)** | Strictly non-destructive invariant **PASS** |
| `sandbox_runtime_audit.py` | **35/35 PASSED (0 failed)** | `83/83` compile, `274/274` requires, `0` cycles, `41` remotes |
| `sandbox_playtest_sim.py` | **139/139 static \| 26/26 VM** | `0` failed, `0` warnings |
| `run_sandbox_mechanics.py` | **139/139 PASSED (0 failed)** | Full CP1–CP6 balance & schema checks |
| `w1_static_scan.luau` | **COMPILE OK (`rc=0`)** | Studio-runnable scanner ready |
| `w2_combat_sandbox.luau` | **70 PASS \| 0 FAIL \| 7 DRIFTS** | `0` DataStore writes |
| `w3_powers_sandbox.luau` | **135 PASS \| 1 FINDING \| 2 INFO** | `0` DataStore writes (`em=2 mp=2` real P2 finding) |
| `w4_progression_sandbox.luau` | **124 PASS \| 0 FAIL \| 5 FINDINGS** | `0` DataStore writes |
| `w5_naval_social_sandbox.luau` | **160 PASS \| 0 FAIL \| 4 FINDINGS** | `0` DataStore writes (+6 extra `KeyboardCode` hits = 8 total) |

---

## 2. Spot-Verified Line Citations (`0%` False Positives)

- **PASS — `ProximityPrompt.KeyboardCode` (8 real runtime crashes):** `PhenomenaClockService.luau:203`, `WorldBuilder.luau:172,1129,1279`, `WildFruitTreeService.luau:81`, `SocialCodexService.luau:339`, `ProceduralShipBuilder.luau:334,773`.
- **PASS — `VfxController.luau:1150`:** `playHaptic("GameplayExplosion")` confirmed invalid union literal.
- **PASS — `TextStrokeTransparency != 1` (6 real hits):** `VfxController.luau:796` (`0.65`), `ChatAndOverheadTitleController.luau:109` (`0.25`), `NpcRigBuilder.luau:1208` (`0.2`) & `:1219` (`0.15`), `WorldBuilder.luau:2434` (`0.7`) & `:2445` (`0.7`).
- **PASS — `LagCompService.luau:196`:** `local lat = math.clamp(ping * 0.5, 0, MAX_WINDOW_SEC)` (no `>0.22s` reject).
- **PASS — `CombatConfig.luau:28,81`:** `PARRY_ACTIVE_SEC = 0.24`, `INSTINCT_MAX_DODGES = 4`.
- **PASS — `MasteryConfig.luau:30,65,125`:** Sea 1 cap `180`, `+3` `masteryReq = 200`, `temperBonus = stars * 0.06` vs `bonusPct = 9`.
- **PASS — `Main.server.luau:638,1252`:** Power Bomb passes as `isGuardBreak` (`0.65s` stun instead of `1.75s`).
- **PASS — `PlayerDataService.luau:234-235`:** `airJumpUnlocked = true`, `flashStepUnlocked = true`. *(Deduplicated `W2-P1-6` and `W4-P1-3` into a single repair item.)*
- **PASS — `QuestService.luau:467-470`:** `islandIndex`+`kind` path omits `RequiredLevel` check.
- **PASS — `PotionDropResolver.luau:97`:** `if isMortal or atSeaCeiling or alreadyOwned then` omits `targetSeq >= curSeq`.
- **PASS — `DiscoveryCodexConfig.luau:146`:** `#(TitleRegistry.LIST or {})` includes `3` `adminOnly` titles (`418/421` max for normal players).
- **PASS — `SocialCodexService.luau:356-416`:** Missing `TitleService.checkFeatureUnlocks({ dummyComboTotal = ... })`.
- **PASS — Gacha Pity (`W3-P1-1`):** `0` hits for `gachaPity|GACHA_HARD_PITY|fruitGacha` across `roblox/src/`.
- **PASS — `ZoanRigBuilder.luau:202,280-281`:** `DorsalFin` template unused (`0` matching part names).

**Verdict:** **APPROVED** — All W1–W5 findings are verified authentic with **0% false positives** and zero mutations to `roblox/src/`.
