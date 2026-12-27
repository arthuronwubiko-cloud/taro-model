# Wave 1 Static Engine, Registry, Stub & 2026 Compliance Audit (`w1_static.md`)

**Agent:** `@static-engine-auditor` | **Swarm:** `first-sea-sandbox-ui-audit`  
**Scanner:** `roblox/tests/sandbox/w1_static_scan.luau` (compiled cleanly with `/tmp/luau_bin/luau-compile --binary`)  
**Scope:** Non-destructive read-only scan of `roblox/src/` (0 source edits, 0 DataStore writes).

---

## 1. Executive Summary

| Check | Tool / Source | Result |
|---|---|---|
| Bytecode compilation (`roblox/src/**/*.luau`) | `/tmp/luau_bin/luau-compile --binary` | **83 / 83 PASS (0 FAIL)** |
| Type diagnostics (bare headless without Roblox typedefs) | `/tmp/luau_bin/luau-analyze` | **75 / 83 files emit expected global/require stubs** (9,246 lines — no `luau-lsp`/sourcemap in VM) |
| Studio-runnable scanner (`w1_static_scan.luau`) | `/tmp/luau_bin/luau-compile --binary` | **PASS** |
| Require graph, cycles & remotes | `sandbox_runtime_audit.py` | **274 / 274 resolved, 0 cycles, 41/41 remotes (0 missing)** |
| Locked `/grill-me` overrides | `StatConfig` (`9/lv`), `108+5` Fruits, `156` Titles, `30k V|/150T` reroll, Day-2 `#22` Eraser, `AdminWhitelist` fallback | **PASSED** |

---

## 2. 2026 Engine & UI Pitfall Scan

| Pitfall Check | Result | Exact Evidence |
|---|---|---|
| `Instance.new("EditableMesh" / "EditableImage")` | **PASS (0 hits)** | All calls use `AssetService:CreateEditableMesh()` / `CreateEditableImage()` inside `pcall` with primitive fallbacks |
| Legacy `HapticService` | **PASS (0 hits)** | Uses `Instance.new("HapticEffect")` (`VfxController.luau:245`) |
| Deprecated `VehicleSeat.Throttle` / `.Steer` | **PASS (0 hits)** | Uses `ThrottleFloat` / `SteerFloat` (`WorldBuilder.luau:1493`) |
| Deprecated `TeleportService:Teleport(` | **PASS (0 hits)** | Uses `TeleportAsync` only |
| `UIStroke` missing `ApplyStrokeMode.Border` | **PASS (0 hits)** | 100% of client `UIStroke` instances set `Enum.ApplyStrokeMode.Border` |
| Duplicate `StyleLink` / nested `InputContext` / mixed `KeyCode+UIButton` | **PASS (0 hits)** | Single `TarosStyleLink` (`TarosStyleSheet.luau:199`); `NavalHelmInputContext` uses separate child `InputBinding` leaves (`NavalTurretHUD.luau:165-208`) |
| Leftover `"Carrots"`, Raids, creatures/animals, vocal audio, normal-player `/` cmds | **PASS (0 hits)** | Verified clean across `roblox/src/` |
| **`TextStrokeTransparency != 1` (Zero-Glow Law)** | **6 HITS (`[P1 SPEC DRIFT]`)** | `VfxController.luau:796` (`0.65`), `ChatAndOverheadTitleController.luau:109` (`0.25`), `NpcRigBuilder.luau:1208` (`0.2`) & `:1219` (`0.15`), `WorldBuilder.luau:2434` (`0.7`) & `:2445` (`0.7`) |
| **Legacy `UserInputService.TouchEnabled`** | **2 HITS (`[P1 SPEC DRIFT]`)** | `HudAndMenus.luau:212` & `:4367` |
| **Inline `applyFallbackColors()` blocking `StyleRule`** | **1 HIT (`[P1 SPEC DRIFT]`)** | `TarosStyleSheet.luau:245` runs unconditionally even when `StyleLink` succeeds |
| **Core HUD/Combat missing `InputContext`** | **2 FILES (`[P1 SPEC DRIFT]`)** | `Main.client.luau:293` (raw `InputBegan`) & `:40,57` (`CAS`), `GrappleController.luau:394` (raw `InputBegan`) |
| **`UnreliableRemoteEvent` adoption** | **0 used (`[P2 POLISH]`)** | All 41 remotes use reliable `RemoteEvent` |

---

## 3. Silent-Stub & Registry Completeness Scan

- **0 empty callbacks** (`function() end`) and **0 `TODO`/`FIXME` stubs** in `roblox/src/`.
- **13 Horizon Combat Styles (`CombatStyleRegistry.luau:202-214`)** intentionally have `moves = {}` for Sea 2 / Sea 3 expansion — all are safely gated behind `lockedInSea1 = true` (`Main.server.luau:2439`). Note as `[P2 POLISH]` for Sea 2 launch.
- All First-Sea registries (`108+5=113` Fruits, `30` Pathways, `60` Boss Accessories, `12` Sealed Relics, `14` Niche Ships, `63` Islands in `QuestGiverAtlas`, `156` Titles) are populated and non-empty.

---

## 4. Severity-Tagged Findings & Blueprints

### `[P1 SPEC DRIFT]`
1. **W1-P1-1 — 6 Residual `TextStrokeTransparency < 1` Violations (Zero-Glow Law):**
   - `roblox/src/client/ChatAndOverheadTitleController.luau:109` (`0.25`), `roblox/src/client/VfxController.luau:796` (`0.65`), `roblox/src/server/NpcRigBuilder.luau:1208` (`0.2`) & `:1219` (`0.15`), `roblox/src/server/WorldBuilder.luau:2434` (`0.7`) & `:2445` (`0.7`).
   - **Blueprint:** Set all 6 to `1.0`; use subtle matte-dark pill backdrops (`BackgroundTransparency = 0.35`, `ApplyStrokeMode.Border`) where readability over bright skies is needed.
2. **W1-P1-2 — Legacy `UserInputService.TouchEnabled` Checks:**
   - `roblox/src/client/HudAndMenus.luau:212` and `:4367`.
   - **Blueprint:** Use `UserInputService.PreferredInput == Enum.PreferredInput.Touch` exclusively (with `pcall` fallback only on pre-2025 Studio builds), avoiding false mobile HUD on touchscreen laptops.
3. **W1-P1-3 — Missing `InputContext` on Core Combat & Grapple:**
   - `roblox/src/client/Main.client.luau:40,57,293` and `roblox/src/client/GrappleController.luau:394`.
   - **Blueprint:** Create flat sibling `InputContext` containers (`CoreCombatInputContext` `Priority = 2000`, `CoreHudInputContext` `Priority = 1000`, `MenuInputContext` `Priority = 3000` `Sink = true`) with separate Keyboard / Gamepad / Mobile `UIButton` child `InputBinding` leaves.
4. **W1-P1-4 — `TarosStyleSheet` Unconditionally Overrides `StyleRule`:**
   - `roblox/src/client/TarosStyleSheet.luau:245`.
   - **Blueprint:** Gate `applyFallbackColors(tokens)` on `not styleEngineAvailable` so Roblox 2026 `StyleRule` / `StyleDerive` selectors control surface colors when supported.

### `[P2 POLISH]`
1. **W1-P2-1 — Zero `UnreliableRemoteEvent` Adoption:** Consider moving high-frequency VFX broadcasts (`CombatFeedback`) and ship visual telemetry to `UnreliableRemoteEvent` (`< 1,000B` payload budget) for lower network jitter.
2. **W1-P2-2 — 13 Sea 2/3 Combat Styles Have `moves = {}` (`CombatStyleRegistry.luau:202-214`):** Populate movesets prior to opening Place 2 (`Sea2`).
3. **W1-P2-3 — No `luau-lsp` / `selene` CLI in Sandbox VM:** Recommend installing `luau-lsp` + `selene` via `rokit` locally for full Roblox-typedef `--!strict` checks (including catching the `playHaptic("GameplayExplosion")` literal bug found by W2).
