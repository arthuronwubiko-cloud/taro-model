# Legends of the Taros — Roblox Studio Readiness Checklist (First Sea + Sea 2/3 Horizon)

All 6 Checkpoints (`CP1` -> `CP6`) are implemented strictly inside `roblox/` (`Luau` / `Rojo`), verified with `--!strict` bytecode compilation (`83/83` files), zero require cycles (`274/274` resolved), zero missing remotes (`41/41` declared), and `0` guardrail violations.

---

## 1. Quick-Start Rojo Sync into Roblox Studio

1. Open a terminal in `roblox/`:
   ```bash
   rojo serve default.project.json
   ```
2. Open your Roblox Studio place, click **Plugins -> Rojo -> Connect** (`localhost:34872`).
3. Verify `default.project.json` synced cleanly:
   - `ReplicatedStorage.Shared` (shared registries, types, `GerstnerWaveField`, `ProceduralShipBuilder`, `PbrPalette`, `TitleRegistry` 156 titles, `DiscoveryCodexConfig` 421 entries)
   - `ServerScriptService` (`Main.server.luau` + all server services)
   - `StarterPlayer.StarterPlayerScripts` (`Main.client.luau`, `PbrMaterialInit.client.luau`, `HudAndMenus`, `VfxController`, `NavalTurretHUD`, `QuestAndApothecaryUI`, `SocialAndCodexUI`, `ChatAndOverheadTitleController`, `GrappleController`)

---

## 2. Recommended Roblox Studio Place Settings

- **Workspace.StreamingEnabled:** `false` (enforced in `default.project.json` for deterministic island & Gerstner ship rendering).
- **TextChatService.ChatVersion:** `TextChatService` (single unified `OnIncomingMessage` + `OnChatWindowAdded` controller in `ChatAndOverheadTitleController.luau`).
- **Game Settings -> Security:**
  - Enable **Studio Access to API Services** (for `DataStoreService` / `ProfileStore` persistence & `AnalyticsService` telemetry).
  - Optional: Enable **EditableMesh / EditableImage APIs** in Creator Dashboard for published places. When disabled or on 8GB-RAM devices, `ProceduralShipBuilder`, `ZoanRigBuilder`, `VfxController`, and `PbrMaterialInit` automatically fall back to pooled primitive geometry with zero errors.
- **Admin Whitelist:** Add your creator/developer `UserId`s in `roblox/src/server/AdminWhitelist.luau` (`Owner` / `LeadDev`) to unlock `DevFruit_Shinmei`, Developer Pathway `#31`, `Sequence 0`, and `AdminRBACService` controls.

---

## 3. First-Playtest Verification Flow (In Studio)

1. **Island `#1 Tethered Docks of Tingen` Onboarding:**
   - Brand-new `Lv 1` profile spawns at the Tingen Pier Safe Plaza facing **Sergeant Dunn Smith**.
   - Complete Starter Quest 1 (`+150 V|`), buy the **`100 V|` Tingen Harbor Grapple** (`Slot [3]`), and verify clean 4-slot hotbar (`[1]` Combat Style, `[2]` Devil Fruit, `[3]` Weapon/Gun/Grapple, `[4]` Pathway).
2. **Island `#2 Gull-Cry Lighthouse` Sanctum:**
   - Speak to **Madame Daly** (`5,000 V|` First-Time Pathway Initiation) and **Master Apothecary Old Neil** (Sequence 8 -> 7 Cauldron Alchemy & `3:1` Transmutation).
3. **Naval & Sea Combat:**
   - Launch any of the **14 bespoke niche vessels** (`0 V|` free launch/recall once unlocked) from a dockside Boat Dealer; test `Iron / Chain / Grape` ammo modes, `NavalTurretHUD` aiming, `GerstnerWaveField` 6-point buoyancy, `#16` 90-degree vertical waterfall sailing, and moving Sea Weather cells.
4. **Social, PvP, `#0` DPS Dummy & Codex:**
   - Visit `#0 Sanctuary of the Tarot` to test the **Indestructible DPS Training Dummy** (`0% DR` / `30% Boss Armor` / `Blocking Posture`), **Aura Contract & Order Broker** (`5,000 V|` Secret Order with Heraldry ship tint + auto-ally, `10%` Aura Bounty Contract, `15m` PvP Mercy Shield), **Title Specialist** (`156` titles `#001–#153` + 3 Admin), and **8-Tab Discovery Codex** (`421` entries, `25/50/75/100%` Tarot milestones).

---

## 4. Automated Verification Suites (Run Anytime)

From the repository root:
```bash
python3 roblox/tests/sandbox_runtime_audit.py   # 35/35 checks (83/83 compile, 274/274 requires, 41 remotes, guardrails)
python3 roblox/tests/sandbox_playtest_sim.py    # 139/139 static client->server contracts + 26/26 Luau VM Beta Flows
python3 roblox/tests/run_sandbox_mechanics.py   # 139/139 headless Luau mechanics & balance assertions
```

---

## 5. Enforced Project Guardrails (Verified 0 Violations)

- **Strict Platform Isolation:** Only `roblox/` modified; non-Roblox folders untouched.
- **Humanoid-Only World:** Zero creatures, animals, or sea monsters.
- **No Raids:** Zero Microchip Raid dungeons; progression via open-world Acting Principles & Pocket-Arena Crucibles.
- **Non-Vocal Audio:** 3-layer spatial procedural foley (`AudioPlayer -> Wire -> AudioEmitter -> AudioListener`) + `HapticEffect` waveforms only.
- **Currencies:** `Verits (V|)`, `Tarots (𝕋)`, and `Aura` (zero `"Carrots"`).
- **Visual Craft:** Zero glowing text (`TextStrokeTransparency = 1`), all `UIStroke` borders use `ApplyStrokeMode.Border`, PBR albedo clamped `RGB <= 217`, 5 cached `64x64` procedural overlays (`~80 KB` VRAM).
