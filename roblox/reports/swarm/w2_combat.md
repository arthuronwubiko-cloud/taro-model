# Wave 2 Combat, Scaling, LagComp, Grapple & VFX Sandbox Audit (`w2_combat.md`)

**Agent:** `@combat-scaling-sandbox`  
**Swarm:** `first-sea-sandbox-ui-audit`  
**Execution Environment:** Headless Luau VM (`/tmp/luau_bin/luau` + `/tmp/luau_bin/luau-compile`) with mocked Roblox services & **0 DataStore writes**.  
**Owned Sandbox Test:** `roblox/tests/sandbox/w2_combat_sandbox.luau`  
**Scope:** Non-destructive read-only audit of `roblox/src/` (0 source files modified).

---

## 1. Executive Summary & Verification Matrix

| Check | Tool / Command | Result |
|---|---|---|
| Bytecode compilation of all 10 target `src/` files | `/tmp/luau_bin/luau-compile --binary` | **10 / 10 PASS** |
| Bytecode compilation of `tests/sandbox/w2_combat_sandbox.luau` | `/tmp/luau_bin/luau-compile --binary` | **PASS** |
| Headless Luau VM live execution (17 live `src/` modules bundled with mocks) | `/tmp/luau_bin/luau` | **70 PASS \| 0 FAIL \| 7 LIVE SPEC DRIFTS** |
| DataStore write invariant | `DataStoreServiceMock` guard | **PASS (0 writes)** |
| Locked `/grill-me` Override (`StatConfig.POINTS_PER_LEVEL == 9`) | `src/shared/StatConfig.luau:62` | **PASSED (intentional override)** |

### Compiled Target Files (10/10 PASS)
- `src/shared/CombatConfig.luau`
- `src/shared/MasteryConfig.luau`
- `src/shared/StatConfig.luau`
- `src/shared/CombatStyleRegistry.luau`
- `src/shared/WeaponsCatalog.luau`
- `src/shared/TingenHarborGrapple.luau`
- `src/server/LagCompService.luau`
- `src/server/GrappleService.luau`
- `src/server/Main.server.luau`
- `src/client/VfxController.luau`

---

## 2. Suite-by-Suite Sandbox Results

| Suite | Coverage | Result | Key Notes |
|---|---|---|---|
| **1. M1 Strings, 1.75s Hit-Stun & `[COUNTER QUEUED]`** | 5-hit combo, `POWER_BOMB_STEP=5`, `BUFFERED_STUN_SEC=1.75`, hit-stun decay (13 -> 0.20 floor, cap 16), Frame-1 counter replay | **PASS (config/queue) / P1 DRIFT (Power Bomb stun)** | `Main.server.luau:930-956` replays queued Dodge/Parry/Skill on Frame 1 at `stunUntil`; however Power Bomb (`Main.server.luau:1252,638`) applies `0.65s` guard-break stun instead of `1.75s` `BUFFERED_STUN_SEC`. |
| **2. `LagCompService` (200ms 12-Tick Rewind & >220ms Spoof)** | Live `LagCompService.init()`, 15-tick ring-buffer fill, 100ms interpolation, 18-stud anti-teleport clamp, 600ms RTT (300ms one-way) spoof probe | **PASS (rewind/clamp) / P1 DRIFT (>220ms spoof)** | Ring-buffer interpolation and 18-stud clamp pass cleanly; `LagCompService.luau:196` clamps `ping*0.5` to `0.20s` instead of rejecting `>0.22s` spoofed latency. |
| **3. Defensive & Movement Grammar** | F Posture Block, 0.28s R-Parry, Q Dash, Space Geppo (10k V\|), T Flash-Step (100k V\|), Buso Haki (J) Logia bypass, Instinct (K) 3->8 dodges | **PASS (Q/Buso/Logia) / P1 DRIFT (Block/Parry/Geppo/FlashStep/Instinct)** | See findings **P1-2, P1-3, P1-5, P1-6** below. |
| **4. 100 V\| Tingen Harbor Grapple (Slot `[3]`)** | Live `GrappleService.init()`, 240-stud swing + 260-stud reject, 0.6s `GrappleGraceUntil`, `[Z]` Zip-Blitz (34 dmg + 15% Forge Savant), `[X]` 110-stud Anti-Air Yank (-88 Y vel, 52 dmg, 35% guard chip, 130-stud reject) | **PASS (physics/range/grace) / P1 DRIFT (Mastery/scaling/double-cast)** | Live `GrappleService` passes all range, velocity, grace, energy, and guard-chip checks; misses `xMove.masteryUnlock=15`, stat/split scaling, `inheritsPathwayM1`, and double-fires with `Main.client.luau` `[Z]`/`[X]`. |
| **5. 4-Pillar 3-Layer Split Scaling & Segmented Soft-Caps** | `POINTS_PER_LEVEL=9` (PASSED), soft-caps 800/2000 (`eff(1)=0`, `eff(801)=800`, `eff(2001)=1664`, `eff(2500)=1903.52`), `StatService.allocate`/`refundAll`, Mastery 1..600 (+14%/+24%/+32%), Proficiency (+12% dmg / -8% CD), PvP `0.85` cap vs PvE overflow | **PASS (math/caps) / P1 DRIFT (Blacksmith +3 cap & bonus mismatch)** | See finding **P1-1** below. |
| **6. All 20 Combat Styles & All 39 Weapons/Guns & #3 Blacksmith** | 20 styles (1 starter + 6 Sea-1 0-Tarot + 13 Horizon), 39 weapons/guns (9 preserved, 10 guns with `fireRate`/`magazineSize`/`range`), `+1..+5` temper recipes | **PASS (catalogs) / P1 DRIFT (2 weapons xMastery > 180)** | `dragonsteel_astral_blade` (`xMastery=200`) and `mythical_wano_triblade` (`xMastery=250`) exceed `SEA_MASTERY_CAPS[1]=180`. |
| **7. `VfxController` Live Load & Pools** | Live module load, M1/PowerBomb/Parry/Dodge/Z-G/DamageNumber/Foley feedback, FakeWall shimmer strict `<=8` cap (12 placed -> 8 highlighted, 0 on OFF) | **PASS (runtime) / P0 TYPE BUG** | Runtime `pcall` masks `playHaptic("GameplayExplosion")` invalid literal at `VfxController.luau:1150`. |

---

## 3. Detailed Findings & Implementation Blueprints

### `[P0 CRASH / TYPE BUG]`

#### P0-1: Invalid `playHaptic("GameplayExplosion")` Literal in `VfxController`
- **Citation:** `src/client/VfxController.luau:242` (union type `"LightHit" | "HeavyImpact" | "Parry" | "PowerBomb" | "UIClick"`) vs `src/client/VfxController.luau:1150` (`playHaptic("GameplayExplosion")`).
- **Impact:** Fails `--!strict` Luau typechecking and silently falls through the `else` branch at line 261 (`Enum.HapticEffectType.GameplayCollision`) instead of firing `GameplayExplosion` haptics on `ShinmeiErasure`.
- **Blueprint:** Replace line 1150 `playHaptic("GameplayExplosion")` with `playHaptic("HeavyImpact")` (which maps to `Enum.HapticEffectType.GameplayExplosion` with `Radius = 18` at lines 247–249).

---

### `[P1 SPEC DRIFT]`

#### P1-1: `#3` Blacksmith `+3 Masterwork` Mastery Deadlock (`200 > 180`), Unchecked `masteryReq`, & Temper Damage Formula Conflict
- **Citations:**
  - `src/shared/MasteryConfig.luau:30` (`SEA_MASTERY_CAPS[1] = 180`) vs `src/shared/MasteryConfig.luau:65` (`TEMPER_RECIPES[3] = { masteryReq = 200, seaReq = 1, bonusPct = 9 }`).
  - `src/shared/MasteryConfig.luau:63-67` (`bonusPct = 3, 6, 9, 11, 13`) vs `src/shared/MasteryConfig.luau:125` (`temperBonus = stars * 0.06` -> `+6%, +12%, +18%, +24%, +30%`).
  - `src/server/Main.server.luau:2519-2540` (`BlacksmithAction.TemperWeapon` never validates `recipe.masteryReq` and prints `recipe.bonusPct`, while `computeSplitScalingBonus` applies `stars * 0.06`).
  - `src/shared/WeaponsCatalog.luau:270,482` (`dragonsteel_astral_blade.xMastery = 200`, `mythical_wano_triblade.xMastery = 250` — both exceed Sea 1 cap `180`).
- **Blueprint:**
  1. Lower `TEMPER_RECIPES[3].masteryReq` from `200` to `150` (reachable under `SEA_MASTERY_CAPS[1] = 180`).
  2. Enforce `local curMas = session.profile.masteryArchive["weapon:" .. wid] or 1; if curMas < recipe.masteryReq then ... return end` in `Main.server.luau:2520`.
  3. Unify `computeSplitScalingBonus` to read `(MasteryConfig.TEMPER_RECIPES[stars].bonusPct or 0) / 100` (or update `TEMPER_RECIPES.bonusPct` to `{6, 12, 18, 24, 30}` if +6%/star is authoritative).
  4. Clamp `dragonsteel_astral_blade.xMastery` and `mythical_wano_triblade.xMastery` to `<= 180` for First Sea parity.

#### P1-2: `LagCompService` Missing `> 220ms` Spoof Rejection
- **Citation:** `src/server/LagCompService.luau:137` & `src/server/LagCompService.luau:192-204`.
- **Impact:** `validateHitSphere` computes `local lat = math.clamp(ping * 0.5, 0, MAX_WINDOW_SEC)`. A client spoofing `600ms` RTT (`300ms` one-way, `>220ms`) is silently clamped to `200ms` and **accepted** (`validateHitSphere == true` in live VM test) instead of rejected.
- **Blueprint:**
  1. Add `LAG_COMP_SPOOF_REJECT_SEC = 0.22` to `CombatConfig.luau`.
  2. In `LagCompService.validateHitSphere` (line 196): compute `local rawLat = ping * 0.5; if rawLat > CombatConfig.LAG_COMP_SPOOF_REJECT_SEC then return false end` before clamping to `MAX_WINDOW_SEC` (`0.20`).
  3. Optionally accept an optional `clientTimestamp: number?` parameter and reject if `math.abs(Workspace:GetServerTimeNow() - clientTimestamp) > 0.22`.

#### P1-3: R-Parry Active Window is `0.24s` Instead of `0.28s`
- **Citation:** `src/shared/CombatConfig.luau:28,30` (`PARRY_ACTIVE_SEC = 0.24`, `PARRY_WINDOW_SEC = 0.24`).
- **Blueprint:** Update `PARRY_ACTIVE_SEC = 0.28` and `PARRY_WINDOW_SEC = 0.28` in `CombatConfig.luau` (and update comment in `EnemyAIServer.luau:498`).

#### P1-4: Power Bomb (Step 5) Does Not Trigger `1.75s` `BUFFERED_STUN_SEC` Hit-Stun
- **Citation:** `src/server/Main.server.luau:1252` passes `isPowerBomb` as `isGuardBreak` into `applyPvpDamage`, which only sets `session.stunUntil = now + 0.65` (`Main.server.luau:638`). `CombatConfig.BUFFERED_STUN_SEC` (`1.75s`) is only triggered in `EnemyAIServer.luau:566` on 16-hit combo cap.
- **Blueprint:** Pass `isPowerBomb: boolean?` explicitly into `applyPvpDamage` (or add a dedicated branch when `label == "POWER BOMB!"`) to set `tSession.stunUntil = math.max(tSession.stunUntil or 0, now + CombatConfig.BUFFERED_STUN_SEC)` and broadcast `{ kind = "BufferedStun", position = tHrp.Position, duration = CombatConfig.BUFFERED_STUN_SEC, reason = "PowerBomb" }`.

#### P1-5: Keybind Drift — Posture Block Bound to `[B]` Instead of `[F]`
- **Citation:** `src/client/Main.client.luau:335-339,455-456` (`Enum.KeyCode.B` -> `BlockStart`/`BlockStop`) while `src/client/Main.client.luau:376-377` binds `Enum.KeyCode.F` to `Skill` `"F"` (`AoE Burst`).
- **Blueprint:** Resolve the `[F]` collision by binding `[F]` hold to `BlockStart`/`BlockStop` (matching spec `F Posture Block`) and remapping the 6th active skill key (or keeping `[F]` as Block when tapped/held and moving AoE Burst to `[G]`/`[E]` per final HUD legend).

#### P1-6: Geppo (10k V\|) & Flash-Step (100k V\|) Unlocked Free by Default & Unverified Server-Side
- **Citations:**
  - `src/server/PlayerDataService.luau:234-235` sets `airJumpUnlocked = true, flashStepUnlocked = true` on every new profile.
  - `src/client/Main.client.luau:428-450` never checks `airJumpUnlocked` and only subtracts client `localEnergy` (server never deducts energy or verifies unlock).
  - `src/server/Main.server.luau:2142-2170` (`FlashStep`) never checks `session.profile.flashStepUnlocked`, and no `LearnFlashStep` / `BuyFlashStep` (`100,000 V|`) remote handler exists in `src/server/`.
- **Blueprint:**
  1. Default `airJumpUnlocked = false` and `flashStepUnlocked = false` in `PlayerDataService.luau:234-235` (and sync both booleans to client attributes).
  2. Gate `Main.client.luau:428` (`JumpRequest`) on `player:GetAttribute("AirJumpUnlocked") == true` and fire a lightweight `CombatAction { action = "Geppo" }` remote so server deducts `GEPPO_ENERGY_COST` (8).
  3. Gate `Main.server.luau:2142` (`FlashStep`) on `session.profile.flashStepUnlocked == true` and add `FeatureAction { action = "LearnFlashStep" }` costing `100,000 V|` near Island `#3` Fake Boiler Wall.

#### P1-7: Observation Haki / Instinct (K) Base Dodges is `4` (`4 -> 8`) Instead of `3 -> 8`
- **Citations:** `src/shared/CombatConfig.luau:81` (`INSTINCT_MAX_DODGES = 4`), `src/server/PlayerDataService.luau:1401` (`instinctDodges = 4`), `src/shared/EquipmentStatAggregator.luau:73` (`GLOBAL_BONUS_INSTINCT_DODGES_CAP = 4`), and `src/server/EnemyAIServer.luau:495` (displays `CombatConfig.INSTINCT_MAX_DODGES` instead of `base + bonusInstinctDodges`).
- **Blueprint:** Set `CombatConfig.INSTINCT_MAX_DODGES = 3`, `PlayerDataService.luau:1401` to `CombatConfig.INSTINCT_MAX_DODGES`, `EquipmentStatAggregator.GLOBAL_BONUS_INSTINCT_DODGES_CAP = 5` (for `3 -> 8` dodges), and use `tMaxDodges = CombatConfig.INSTINCT_MAX_DODGES + agg.bonusInstinctDodges` in `EnemyAIServer.luau:495`.

#### P1-8: `GrappleService` Skips `[X]` Mastery Lv 15 Gate, Stat/Split Scaling, `inheritsPathwayM1`, & Double-Fires with `Main.client.luau`
- **Citations:**
  - `src/server/GrappleService.luau:233-312` never checks `GrappleConfig.xMove.masteryUnlock` (`15`), never applies `StatConfig.computeDerived(...).swordMult` or `MasteryConfig.computeSplitScalingBonus`, and ignores `inheritsPathwayM1 = true` (`TingenHarborGrapple.luau:110,123`).
  - `src/client/GrappleController.luau:407-411` and `src/client/Main.client.luau:368-371` BOTH listen to `KeyCode.Z` / `KeyCode.X` without suppressing `CombatAction.Skill` when Slot `[3]` Grapple is equipped -> double-casts!
- **Blueprint:**
  1. In `GrappleService.luau:289` (`SkySlam`), check `(session.profile.masteryArchive["weapon:tingen_harbor_grapple"] or 1) >= GrappleConfig.xMove.masteryUnlock`.
  2. Multiply `dmg` by `derived.swordMult` and `MasteryConfig.computeSplitScalingBonus(...)` (and apply Pathway M1 modifier if `activePathwayId` is set).
  3. In `Main.client.luau:368-371`, early-return for `Z`/`X` when `grappleControllerRef and grappleControllerRef.isEquipped()`.

---

### `[P2 POLISH]`

1. **M1 Combo Multipliers Unused for Hits 1–4 (`src/server/Main.server.luau:1175`):** Uses `(if isPowerBomb then 1.55 else 1.0)` instead of `CombatConfig.COMBO_MULTIPLIERS[session.comboStep] or 1.0`, flattening hits 2–4 (`1.12 / 1.24 / 1.36`) to `1.0x`.
2. **Slot `[3]` Weapon/Gun `zMastery` & `xMastery` Not Enforced (`src/server/Main.server.luau:1347-1359`):** Unlike Slots 1, 2, and 4, Slot 3 never checks `wpn.zMastery` / `wpn.xMastery` before casting `[Z]`/`[X]`.
3. **13 Sea 2/3 Horizon Combat Styles Have Empty `moves = {}` Stubs (`src/shared/CombatStyleRegistry.luau:202-214`):** Safe in Sea 1 because `lockedInSea1 = true` is enforced at `Main.server.luau:2439`, but must be populated before Sea 2 launch.
4. **Unused `temperDamageBonusPct` in `EquipmentStatAggregator` (`src/shared/EquipmentStatAggregator.luau:249,300`):** Computed from `TEMPER_RECIPES.bonusPct` and returned, but never consumed by `Main.server.luau` (which uses `MasteryConfig.computeSplitScalingBonus`).
