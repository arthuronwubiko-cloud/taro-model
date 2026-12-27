# Taro Model (Roblox First Sea) — Comprehensive Mechanics Teardown & Upgrade Roadmap

> **Scope:** `roblox/` (`arthuronwubiko-cloud/taro-model`) — Roblox Studio / Luau / Rojo codebase
> **Progression Band:** Unified First Sea (`Level 1 – 1,850`), 33 `.luau` modules (18 Shared, 11 Server, 4 Client)
> **Currencies:** **Verits (`V|`)** (primary soft currency) & **Tarots** (premium/special currency)
> **Strict First Sea Design Invariants:** Zero Raids, zero creatures/animals (100% humanoid NPCs & bosses), zero farming/crafting benches, zero normal-player `/` commands, and zero human voice tracks.

---

## 1. Executive Overview & Architecture Map

The `roblox/` implementation of **Taro Model** is a single-place, Rojo-managed Roblox Studio action-RPG combining One Piece–style archipelago exploration, Devil Fruit loadouts, and *Lord of the Mysteries*–inspired 30-Pathway Sequence progression. Every world island, enemy rig, fruit catalog, pathway rank ledger, and HUD modal is defined declaratively in Luau under `src/`.

### 1.1 Module Architecture Map (33 `.luau` Files)

| Layer | Count | Modules |
| :--- | :---: | :--- |
| **Shared Configs & Registries** (`src/shared/`) | **18** | [`Islands.luau`](src/shared/Islands.luau), [`CombatConfig.luau`](src/shared/CombatConfig.luau), [`MobScalingFormula.luau`](src/shared/MobScalingFormula.luau), [`TingenHarborGrapple.luau`](src/shared/TingenHarborGrapple.luau), [`StatConfig.luau`](src/shared/StatConfig.luau), [`WeaponsCatalog.luau`](src/shared/WeaponsCatalog.luau), [`AccessoriesAndPassives.luau`](src/shared/AccessoriesAndPassives.luau), [`TitleRegistry.luau`](src/shared/TitleRegistry.luau), [`Remotes.luau`](src/shared/Remotes.luau), [`Fruits/DevilFruitTypes.luau`](src/shared/Fruits/DevilFruitTypes.luau), [`Fruits/DevilFruitRegistry.luau`](src/shared/Fruits/DevilFruitRegistry.luau), [`Fruits/Fruits_Common_Uncommon.luau`](src/shared/Fruits/Fruits_Common_Uncommon.luau), [`Fruits/Fruits_Rare.luau`](src/shared/Fruits/Fruits_Rare.luau), [`Fruits/Fruits_Legendary_Mythical.luau`](src/shared/Fruits/Fruits_Legendary_Mythical.luau), [`Pathways/PathwayRegistry.luau`](src/shared/Pathways/PathwayRegistry.luau), [`Pathways/Pathways_01_10.luau`](src/shared/Pathways/Pathways_01_10.luau), [`Pathways/Pathways_11_20.luau`](src/shared/Pathways/Pathways_11_20.luau), [`Pathways/Pathways_21_30.luau`](src/shared/Pathways/Pathways_21_30.luau) |
| **Server Services** (`src/server/`) | **11** | [`Main.server.luau`](src/server/Main.server.luau), [`WorldBuilder.luau`](src/server/WorldBuilder.luau), [`PhenomenaClockService.luau`](src/server/PhenomenaClockService.luau), [`WildFruitTreeService.luau`](src/server/WildFruitTreeService.luau), [`EnemyAIServer.luau`](src/server/EnemyAIServer.luau), [`NpcRigBuilder.luau`](src/server/NpcRigBuilder.luau), [`ZoanRigBuilder.luau`](src/server/ZoanRigBuilder.luau), [`LoadoutExclusivityService.luau`](src/server/LoadoutExclusivityService.luau), [`StatService.luau`](src/server/StatService.luau), [`PlayerDataService.luau`](src/server/PlayerDataService.luau), [`TitleService.luau`](src/server/TitleService.luau) |
| **Client Controllers** (`src/client/`) | **4** | [`Main.client.luau`](src/client/Main.client.luau), [`VfxController.luau`](src/client/VfxController.luau), [`HudAndMenus.luau`](src/client/HudAndMenus.luau), [`ChatAndOverheadTitleController.luau`](src/client/ChatAndOverheadTitleController.luau) |

### 1.2 High-Level Implementation Scorecard

| Status | Count | Representative Systems |
| :--- | :---: | :--- |
| **Implemented & Live** | **Core Loop** | 21-island persistent archipelago, client-snapped ocean & swimming, 6-tier boats, 40 wild fruit trees, 20-day Phenomena clock, 108 playable fruits + 30 Pathways, 5-hit M1 + 6-key skills, humanoid Mob/Boss AI with Logia/Instinct/Parry/Buso priority, 10-stat allocator, 107 titles (`TextChatService` + overhead), 12 HUD modals, 4-slot mobile-friendly hotbar. |
| **Data-Defined / Partial** | **14+** | `IslandShape` variants (4/6 unbranched), `gravityMult`, `swimBonus`, `hasSkyTrenchCrystal`, `isFullMoon` triggers, Tingen Harbor Grapple rope/swing physics, `CombatConfig` legacy tables, Zoan Hybrid vs. Beast forms & scale multipliers, passive numeric hooks, 0 Guns in `WeaponsCatalog`, Trading Table UI (`#069`/`#070`), Settings persistence. |
| **Critical Bugs Found** | **8** | `sanitizeProfile` dropping 6 fields on rejoin; raw `GetAsync`/`SetAsync` without session locking; `HudAndMenus.luau:492` out-of-scope `player.Character`; `Main.server.luau:253` vs `VfxController.luau:76,148` breaking Power Bomb VFX; `HealthChanged` spamming full `StateSync`; mobile `modalFrame` `780x490` clipping; 649-pt `STAT_CAP` dead zone on 4 utility stats; asymmetric `duoPathways` pairs. |

---

## 2. Pillar 1: World, Archipelago, Ocean, Boats, Portals, Chests, Caves, Fake Walls, 20-Day Clock, Wild Trees & Grapple

### 2.1 Current Implementation Inventory

| Subsystem | Source Files | Exact Constants & Implemented Behavior |
| :--- | :--- | :--- |
| **Archipelago & Island Geometry** | [`src/shared/Islands.luau`](src/shared/Islands.luau), [`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau) | **21 permanent islands**: `#0` *Sanctuary of the Tarot* at `(0, 0, 0)` (radius `135`, Safe Hub); `#1` *Tethered Docks of Tingen* at `(-7500, 0, 4000)` (`Lv 1–25`, true player spawn); `#2–#20` spiraling outward to `#20` *Sefirah Astral Throne* at `(0, 0, -23800)` (`Lv 1,705–1,850`). `ModelStreamingMode.Persistent` is set on `TarosWorld` and every `Island_XX_*` model. `sculptOrganicLobe` generates 14-segment `math.noise` sandy shores + elevated turf around `CorePlateau` (`Y = +2.3`), `BossRidgeTerrace` (`+10` studs), 7-step stairs, flanking cliffs, 8 boulders, `TownPlaza`, 3 buildings (`TownHall`, `HarborTavern`, `GuildOutpost`), `Watchtower`, 2 `MarketStall` kiosks, 4 lamps, 4 crates, 10 scenic trees + 2 `FruitSpawnTree`s, 6 mob spawns, 1 boss spawn, and a `SkyBeacon` (`MaxDistance = 1600`). |
| **Ocean & Swimming** | [`src/shared/Islands.luau`](src/shared/Islands.luau), [`src/client/Main.client.luau`](src/client/Main.client.luau) | `OCEAN_Y = -4`. Client snaps a `2048×2048` `ClientOceanFloor`, `ClientOceanVisual` (`12×12` mesh), and `ClientSeabed` in `512`-stud grid increments around the player. Passive Water-Walkers (`magma`, `ice`, `dark`, `snow`) glide at `OCEAN_Y + 2.8` with a `SwimRippleRing`. Non-walkers swim at `24` studs/s with bobbing, procedural R15/R6 `Motor6D.Transform` strokes, and jump-out impulse (`vy = 48`). |
| **Boats & Docks** | [`src/shared/Islands.luau`](src/shared/Islands.luau), [`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau) | Every island `#0–#20` includes a `WoodenPier`, `HomePointAnchor`, and `Boat Dealer`. **6 boat tiers** (14-boat server cap, 4-part welded hull, `AlignOrientation` yaw steering): `dinghy` (`0 V|`, `55` spd, `12` len), `sloop` (`300 V|`, `70`, `16`), `brigantine` (`1,500 V|`, `85`, `22`), `grand_brigade` (`4,000 V|`, `95`, `28`), `cannon_galleon` (`5,000 V|`, `102`, `34`, `hasSkyTrenchCrystal = true`), `sentinel_speedboat` (`1,000,000 V|`, `145`, `24`, `hasSkyTrenchCrystal = true`). |
| **Portals & Home Point** | [`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau), [`src/client/HudAndMenus.luau`](src/client/HudAndMenus.luau) | `AstralGate` placed on `#1`, `#6`, `#12`, and `#20` opens `JourneyMap` (also bound to `M`). `HomePointAnchor` on `#0–#20` sets respawn location. |
| **Treasure Chests** | [`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau), [`src/server/Main.server.luau`](src/server/Main.server.luau) | 3 chests per island `#1–#20` (server-shared cooldowns): **Bronze** (`400 + idx*180 V|`, `0` Tarots, `90s`), **Silver** (`900 + idx*360 V|`, `5` Tarots, `150s`), **Gold** (`2000 + idx*720 V|`, `18` Tarots, `240s`). |
| **Selective Caves & Fake Walls** | [`src/shared/Islands.luau`](src/shared/Islands.luau), [`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau) | **7 islands** (`#5, #7, #11, #13, #14, #15, #19`) generate a 4-part rock arch + neon `CaveCrystal`. **18 islands** feature a `FakeWall` (`CanCollide = false`, tagged `"FakeWall"`) concealing Awakener Sanctuaries I–X or Secret Masters. |
| **20-Day Clock & 6 Vaulted Phenomena** | [`src/server/PhenomenaClockService.luau`](src/server/PhenomenaClockService.luau) | `WORLD_EPOCH_UTC = 1767225600`, `DAY_LENGTH_SEC = 2400` (40 min: 20m day / 20m night), `CYCLE_DAYS = 20`, 8-phase lunar cycle (`isFullMoon = isNight and moonIdx == 5`). 6 phenomena stored in `ServerStorage.VaultedPhenomena`: `#21` (Days `0, 5, 10, 15`), `#22` (Day `2`, Pathway Eraser), `#23` (Day `7`), `#24` (Day `12`, Fruit Eraser), `#25` (Day `17`), `#26` (Quiet Days `4, 9, 14, 19`, rotating every 48h). Despawning phenomena safely evacuate stranded players onto an `EvacuationDriftwoodRaft` (`45s` lifetime). |
| **Wild Fruit Trees** | [`src/server/WildFruitTreeService.luau`](src/server/WildFruitTreeService.luau) | **40 trees** (2 per island `#1–#20`), max `3` spawns/day (`800s` interval), max `1` fruit per tree, `1200s` (20 min) despawn timer, plus `1` immediate spawn on server boot. |
| **Tingen Harbor Grapple** | [`src/shared/TingenHarborGrapple.luau`](src/shared/TingenHarborGrapple.luau) | Single `100 V|` auxiliary tool equipped in Slot `[3]`. Spec defines **M1** *Harbor Talon Swing* (`240` range, `320` claw speed, `3.5` magnet radius, `135–155` slingshot velocity, `7` pooled cable segments, `0.6s` seawater rescue grace), **`[Z]`** *Pneumatic Zip-Blitz* (Mas `1`, `4s` CD, `18` energy, `175` zip speed, `34` dmg, `+15%` Forge Savant bonus), and **`[X]`** *Whiplash Sky-Slam* (Mas `15`, `7.5s` CD, `28` energy, `110` anti-air yank, `52` dmg). |

### 2.2 Cross-Game Benchmarks (World & Traversal)

* **Blox Fruits:** Tiered boats up to high-speed luxury vessels (*Sentinel*), Sea Danger Levels 1–6 escalating hazards with distance, Full Moon / Blue Moon gating *Mirage Island* and Race trials, Cursed Chests with risk/reward spawns, seawater damage for fruit users mitigated by Shark race, and secret hidden rooms behind illusory walls.
* **Grand Piece Online (GPO):** Fruit-boosted ships (e.g., Mera/Goro propulsion), roaming NPC ships for sea combat, and the *All Seeing Eye* for wild fruit spawn tracking.
* **Arcane Odyssey:** Modular ship parts & crews, *Dark Sea* outer-ring expeditions, underwater diving structures, and Dark/Nimbus Sealed Chests requiring unloading at shipwrights.
* **Deepwoken:** Multi-passenger ships, *Voidsea* danger zones, whirlpools as transitions, gliders for verticality, and 30-minute rotating World Events.
* **King Legacy:** Timed wild fruit tree spawns with notifier chimes and Ghost Ship sea events.

### 2.3 Unused-Config Gaps & Concrete Upgrade Ideas

1. **Unused Island & Ocean Attributes:**
   * Only `SplitGorge` and `ChainedIslets` branch inside `WorldBuilder.luau`; the remaining 4 `IslandShape` enum values fall back to a single lobe.
   * `gravityMult` (`0.78–1.20`) is defined per island but never applied to `Workspace.Gravity` or local character physics.
   * Smooth Terrain generation is skipped for `|X| >= 15000` or `|Z| >= 15000`, leaving islands `#15–#20` purely Part-based.
   * `swimBonus` is unread; fruit users currently suffer zero seawater penalty/DoT; no diving or whirlpool hazards exist.
2. **Boats & Sea Gameplay:**
   * `hasSkyTrenchCrystal` on `cannon_galleon` and `sentinel_speedboat` has no runtime effect yet.
   * Boats lack hull HP, working cannons, passenger seats, and wave-bobbing buoyancy.
3. **Portals, Chests, Caves & Fake Walls:**
   * Gate `JourneyMap` instant warps to discovered islands (or require standing at an `AstralGate` with a `1.5s` combat-interruptible channel) to preserve ship travel value.
   * Switch chests to per-player cooldowns or randomized spawn slots, and introduce a rare *Tarot-Sealed / Cursed Chest* that spawns a humanoid guardian ambush.
   * Populate the 7 scenic caves with hidden chests or secret mini-bosses, and add an Observation/Instinct shimmer tell on the 18 `FakeWall` barriers.
4. **20-Day Clock, Wild Trees & Grapple:**
   * Wire `isFullMoon` to live lunar events (e.g., boosted Mythical wild fruit chance, Lineage V3 awakening window, or spectral sea fog), add 5-minute pre-spawn/despawn server announcements, and give `#23–#25` distinct physical geometry.
   * Add a subtle server-wide chime + *Divination Compass* directional ping and bobbing swirl VFX for wild fruits.
   * Implement the runtime physics for [`TingenHarborGrapple.luau`](src/shared/TingenHarborGrapple.luau) (7-segment pooled cable, pendulum swing, `0.6s` seawater rescue grace, and `[Z]`/`[X]` active skills).

---

## 3. Pillar 2: Combat, Movement, Haki, VFX & Enemy/Boss AI

### 3.1 Current Implementation Inventory

| Subsystem | Source Files | Exact Constants & Implemented Behavior |
| :--- | :--- | :--- |
| **Core Combat Constants** | [`src/shared/CombatConfig.luau`](src/shared/CombatConfig.luau) | `BASE_MAX_HP = 100`, `BASE_MAX_STAMINA = 100`, `BASE_MAX_SPIRIT = 100`, `BASE_WALK_SPEED = 18`, `SPRINT_SPEED_MULT = 1.55`, `SPRINT_STAMINA_DRAIN_PER_SEC = 14`, `STAMINA_REGEN_PER_SEC = 18`, `PARRY_WINDOW_SEC = 0.38`, `PARRY_COOLDOWN_SEC = 1.25`, `PARRY_REFLECT_RATIO = 0.65`, `PARRY_STAGGER_SEC = 2.2`, `DODGE_IFRAME_SEC = 0.42`, `DODGE_COOLDOWN_SEC = 0.95`, `DODGE_STAMINA_COST = 22`, `DODGE_SPEED = 52`. *(Note: Legacy `[F]` Parry, `[H]` Aura, `COMBO_MULTIPLIERS`, and `SKILLS` Z/X/C tables are drifted/unused by `Main.server.luau`.)* |
| **Mob & Boss Scaling** | [`src/shared/MobScalingFormula.luau`](src/shared/MobScalingFormula.luau) | **Boss Atk:** `round(24 * 1.24^(n-1))` (`24 → 1,434`). **Boss HP:** `round(1800 * 1.28^(n-1))` (`1,800 → 195,976`). **Mob Atk:** `Boss(N-5)` for `n >= 6` (and `{0.32, 0.35, 0.52, 0.68, 0.85}` × Boss 1 for `n = 1..5`). **Mob HP:** `max(85, round(bossHp / 20))`. `bossHasAutoHaki = true`. Quest Verits, XP, and Aura scale exponentially; Quest Tarots scale linearly (`25 → 180`). |
| **Server Combat Execution** | [`src/server/Main.server.luau`](src/server/Main.server.luau) | 4-slot hotbar. **5-hit M1:** `0.34s * m1RecoveryMult`, `0` energy; Hit 5 triggers **`POWER BOMB!`** (`1.55×` guaranteed crit, `13`-stud sphere vs. `10`-stud normal hits). **Buso Haki** evolves `min(5, 1 + floor(hits / 150))`. **6-key generic Skills (`Z/X/C/V/F/G`):** Energy `16 / 24 / 32 / 40 / 18 / 52`, CD `2.5 / 4.5 / 6.5 / 9.0 / 4.0 / 13.0s`, Base Dmg `32 / 46 / 60 / 78 / 24 / 115`, Radius `12 / 12 / 18 / 18 / 12 / 26`. **Conqueror Burst (`H`):** `65`-stud `3s` stagger, `18s` CD. **Flash Step (`T`):** `78`-stud clamped blink, `5.5s` CD. |
| **Enemy & Boss AI** | [`src/server/EnemyAIServer.luau`](src/server/EnemyAIServer.luau), [`src/server/NpcRigBuilder.luau`](src/server/NpcRigBuilder.luau) | **100% humanoid rigs.** Mobs: scale `1.08`, aggro `55`, attack CD `2.0s`, respawn `8s`. Bosses: scale `1.85`, aggro `75`, attack CD `2.2s`, respawn `18s`; **Phase 2 (`<= 50%` HP):** `+20%` dmg, `0.72s` telegraph. Anti-kite leash (`> 90` studs or `Y < -2`) teleports enemy home without resetting HP. **Defense Resolution Priority:** (1) **Logia Reflex** (`family == "Logia"` & not `hasAutoHaki` & `player.level >= enemy.level`), (2) **Instinct** (`4` dodges; `35%` random Boss Instinct Break deals `0.75×` and wipes remaining dodges), (3) **Parry (`R`)** (`2.2s` stagger + `1.35×` vulnerability + `65%` reflect), (4) **Dash i-frames (`Q`)**, (5) **Buso DR** (`min(0.15 + hakiCoatingBonus * 0.5, 0.65)`) + `reflect_strike` (`12%`). |
| **Client Movement & VFX** | [`src/client/Main.client.luau`](src/client/Main.client.luau), [`src/client/VfxController.luau`](src/client/VfxController.luau) | Client `LinearVelocity` dash (can desync if server energy is depleted); client-only Geppo (`6` air jumps, `0` energy, no unlock gate). `VfxController` renders slash arcs, rings, beams, and pillars based on server `VfxEvent` payloads. |

### 3.2 Cross-Game Combat Comparison Matrix

| Feature | Taro Model (Current) | Blox Fruits | King Legacy | Grand Piece Online (GPO) | Deepwoken | Type Soul |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **M1 Cadence** | 5-hit (`0.34s`), Hit 5 `1.55×` Power Bomb | 4-hit + knockback ender | 4–5 hit | 4 M1 + Space uptilt aerials | Weapon-weighted swing + M2 Feints | 5-hit with aerial/downslam variants |
| **Block / Parry** | Tap Parry (`R`, `0.38s` window, `65%` reflect); no Hold Block | Instinct dodges; no tap parry | Ken/Observation dodges | Hold Block + Perfect Block (`F`) | Tap Parry / Hold Block + Posture bar | Parry cancels multi-hit strings |
| **Skill Archetypes** | Single instant sphere AoE (`Z/X/C/V/F/G`) | Projectiles, beams, grabs, dashes, holds | AoE + beams + dashes | Projectiles, guard breaks, grabs | Mantras + Greycasting (hybrid) | Guard breaks, counters, Flashstep tiers |
| **Mobility / Geppo** | 6 free client air jumps; `78`-stud Flash Step (`T`) | Skyjump (energy cost, unlocked) + Flash Step | Geppo + Soru | 5-jump PvP Geppo cap | Wall-jump, glider, dash-cancel | Tiered Flashstep + air dashes |
| **Logia / Reflex** | Level-gated (`player.lv >= enemy.lv`) vs non-Haki | Level-gated immunity | Level-gated immunity | 20-hit rechargeable Logia bar | N/A (Parry/Dodge-centric) | N/A |
| **Hit Feel / Juice** | No SFX, hitstop, knockback, or combat anims | Screen shake, knockback, SFX | Impact bursts + SFX | Hitstun, guard-break cracks, SFX | Crisp parry clangs, posture spark, hitstop | Anime impact frames + flash VFX |

### 3.3 Critical Bugs & Combat-Feel Upgrade Roadmap

* **Critical VFX Bug (`Main.server.luau:253` vs. `VfxController.luau:76,148`):** `Main.server.luau` sends `comboStep = if isPowerBomb then 3 else 1`, while `VfxController.luau` checks `step >= 5`. As a result, the **Power Bomb finisher slash arc and ring never fire**.
* **Collapsed Skill VFX (`Main.server.luau:315`):** Keys `Z/C/F` collapse into `"Z"` (beam) and `V/G` collapse into `"C"` (pillar), erasing visual identity across skills.
* **Geppo Reset & Gate Bugs (`Main.client.luau`):** `airJumpsUsed` only resets on grounded `JumpRequest` rather than `Humanoid.StateChanged` (`Landed`), has `0` energy cost, and no unlock check.
* **Ungated Conqueror & Unchecked Flash Step (`Main.server.luau`):** `ConquerorBurst` (`H`) has no level/unlock requirement; `FlashStep` (`T`) lacks wall raycasting (allowing wall-clipping) and water surface checks; Buso Haki currently does not buff skill damage.
* **Combat-Feel Roadmap:**
  1. **Fix `comboStep` (`5` on Power Bomb)** and wire distinct skill archetypes (projectile, linear dash, beam, grab, AoE) with per-skill VFX & procedural SFX.
  2. **Add RoClicks-grade Hit Feel:** `0.04–0.07s` local hitstop on Power Bomb/Parry, subtle camera shake, knockback impulses, and combat animation tracks.
  3. **Posture & Hold-Block:** Pair `[R]` Tap Parry with Hold Block + Posture gauge so bosses can telegraph guard-breaks (`red flash`) vs. parryables (`gold glint`).
  4. **Boss Skill Variety:** Expand `EnemyAIServer.luau` beyond its single ground AoE to 2–3 telegraphed patterns (dash cleave, radial burst, Phase 2 barrage) and optional parrying AI on endgame bosses.

---

## 4. Pillar 3: Devil Fruits, Zoan Rigs & Loadout Exclusivity

### 4.1 Current Implementation Inventory

| Subsystem | Source Files | Exact Counts, Rules & Implemented Behavior |
| :--- | :--- | :--- |
| **Fruit Catalog & Rarity Curve** | [`src/shared/Fruits/DevilFruitTypes.luau`](src/shared/Fruits/DevilFruitTypes.luau), [`src/shared/Fruits/DevilFruitRegistry.luau`](src/shared/Fruits/DevilFruitRegistry.luau), [`src/shared/Fruits/Fruits_Common_Uncommon.luau`](src/shared/Fruits/Fruits_Common_Uncommon.luau), [`src/shared/Fruits/Fruits_Rare.luau`](src/shared/Fruits/Fruits_Rare.luau), [`src/shared/Fruits/Fruits_Legendary_Mythical.luau`](src/shared/Fruits/Fruits_Legendary_Mythical.luau) | **108 playable First Sea fruits** + **5 locked Second-Sea Mythical previews** = **113 total entries**. **Rarity distribution (playable):** 18 Common (`55.3%`), 26 Uncommon (`27.0%`), 30 Rare (`14.0%`), 22 Legendary (`3.2%`), 12 Mythical (`0.5%`). **Family split:** **76 Paramecia**, **21 Zoan** (`10` Claw / `11` Paw combat rigs), **11 Logia** (`4` Sword, `4` Spear, `3` BigFist elemental weapon rigs). |
| **Traversal & Utility Traits** | [`src/shared/Fruits/DevilFruitRegistry.luau`](src/shared/Fruits/DevilFruitRegistry.luau) | **22 Flyers** led by *Light* (`210`), *Lightning* (`198`), *Phoenix* (`188`), and *Azure Dragon* (`185`). **5 Water-Walkers** (`ice`, `dark`, `snow`, `magma`, `ocean` — note `Main.client.luau` currently checks 4 of 5, omitting `ocean`). **3 Domain Teleports:** `mirror` (`130` studs), `door` (`130` studs), `scalpel` (`260` studs). |
| **Zoan Transformation Rigs** | [`src/server/ZoanRigBuilder.luau`](src/server/ZoanRigBuilder.luau) | Builds procedural humanoid-compatible Zoan overlays (Claw vs. Paw profiles) while keeping the character rig functional for M1s and skills. |
| **Loadout Exclusivity** | [`src/server/LoadoutExclusivityService.luau`](src/server/LoadoutExclusivityService.luau) | Enforces **strict 1-Fruit and 1-Pathway exclusivity** per player, a **`15s` combat tag** blocking swaps during fights, a **`10s` Permanent Fruit swap cooldown**, and a **4-slot channel lock**. |

### 4.2 Cross-Game Benchmarks (Fruits & Transformations)

* **Blox Fruits:** Distinct M1s on top Logias/Mythicals, **Fury / Transformation Meter** for Zoans (*Dragon*, *Kitsune*, *Leopard*), Hybrid vs. Full Beast toggles, massive scale multipliers (*Buddha*, *Mammoth*), and low-HP flight speed tapering to prevent infinite PvP stalling.
* **Grand Piece Online (GPO):** Strict 1-fruit commitment with Dark Root resets, elemental M1 infusions, and flight stamina drain.
* **King Legacy:** Awakening tiers for legacy fruits and passive elemental immunities.
* **Fruit Battlegrounds:** Deep fruit-specific combo routes, transformation cutscenes/auras, and distinct visual silhouettes per rarity.

### 4.3 Bugs, Drift & Upgrade Recommendations

1. **Documentation & Schema Drift:**
   * Header comments claim `"112 playable"` fruits, whereas the registry actually contains **108 playable** + **5 Second-Sea previews** = **113 total**.
   * [`Fruits_Legendary_Mythical.luau:23`](src/shared/Fruits/Fruits_Legendary_Mythical.luau) (`love`) includes an extraneous `tier = "Apex"` field not present on other entries.
   * [`LoadoutExclusivityService.luau:4`](src/server/LoadoutExclusivityService.luau) comment says `"5-Slot"` while the live implementation enforces **4 slots**.
   * Align `ocean` water-walking between [`DevilFruitRegistry.luau`](src/shared/Fruits/DevilFruitRegistry.luau) (5 entries) and [`Main.client.luau`](src/client/Main.client.luau) (4 checked).
2. **Zoan Rig & Flight Upgrades:**
   * Add **Hybrid vs. Full Beast** form toggles and per-fruit **scale multipliers** (e.g., *Buddha*, *Mammoth*) to [`ZoanRigBuilder.luau`](src/server/ZoanRigBuilder.luau).
   * Introduce a **Fury Meter** for Mythical/Legendary Zoans that charges via combat hits and drains while transformed.
   * Apply **low-HP flight speed scaling** (e.g., scaling down to `55%` speed below `30%` HP) so flyers cannot endlessly kite PvP or bosses.

---

## 5. Pillar 4: Pathways, Stats, Weapons, Accessories, Passives & Lineages

### 5.1 Current Implementation Inventory

| Subsystem | Source Files | Exact Constants & Implemented Behavior |
| :--- | :--- | :--- |
| **30 Pathways & Sequence Mastery** | [`src/shared/Pathways/PathwayRegistry.luau`](src/shared/Pathways/PathwayRegistry.luau), [`Pathways_01_10.luau`](src/shared/Pathways/Pathways_01_10.luau), [`Pathways_11_20.luau`](src/shared/Pathways/Pathways_11_20.luau), [`Pathways_21_30.luau`](src/shared/Pathways/Pathways_21_30.luau) | **All 30 Pathways** at equal **`1/30` roll odds** (`150` Tarots or `50,000 + Level * 200 V|`). **Mastery curve:** `+50` Mastery per Sequence from **`Seq 9 → Seq 1`**; **Seq 4 Demigod Ritual** progression gate; passive multiplier scales **`1.0× → 1.5×`**. **Synergy bonuses:** **`+5%` Dual-Tag Fruit–Pathway Resonance** and **`+4%` Party Duo Resonance** within `180` studs of a paired Pathway ally. |
| **10-Stat Allocation System** | [`src/shared/StatConfig.luau`](src/shared/StatConfig.luau), [`src/server/StatService.luau`](src/server/StatService.luau) | **10 Stats** receiving **`9` points/level** (`16,641` total points at `Lv 1,850`), hard per-stat cap **`STAT_CAP = 2,500`**, and full stat refund costing **`2,500 Tarots`**. |
| **Weapons Catalog** | [`src/shared/WeaponsCatalog.luau`](src/shared/WeaponsCatalog.luau) | **19 Weapons** total: `9` original Taro Model weapons + `10` Sword Seller blades inspired by Blox Fruits. **`0` Guns** currently defined. |
| **Accessories, Passives, Lineages & Stock** | [`src/shared/AccessoriesAndPassives.luau`](src/shared/AccessoriesAndPassives.luau) | **6 Boss Accessories**, **8 Rollable Passives**, **4 V1–V3 Lineages**, **6 Aura Colors**, **4-hour deterministic LCG Fruit Stock** rotation, and a **7-Day Daily Streak** reward table. |

### 5.2 Cross-Game Benchmarks (Builds & Progression)

* **Lord of the Mysteries (Lore Inspiration):** The *Acting Method* (digesting potions by fulfilling role-specific actions) and formal Sequence advancement rituals (especially the Sequence 4 Demigod qualitative leap).
* **Arcane Odyssey:** `50%`-damped hybrid imbuement (Magic/Fighting Style/Weapon) preventing runaway multiplicative stacking while rewarding dual-investment builds.
* **Deepwoken:** Dual-Attunement hybrid talents unlocking cross-element passives when two trees hit threshold breakpoints.
* **Blox Fruits:** Compact 5-stat cap (Melee, Defense, Sword, Gun, Blox Fruit) encouraging clear hybrid vs. pure archetypes.
* **King Legacy:** Rollable Passives and tiered Race evolutions (V1–V3) granting distinct combat utilities.

### 5.3 Bugs, Balance Gaps & Upgrade Recommendations

1. **649-Point `STAT_CAP` Dead Zone (`StatConfig.luau` / `StatService.luau`):** Four utility/unique stats clamp their scaling ratios at **`1,851` points** even though `STAT_CAP = 2,500`. Players can sink `649` points per stat with **zero mechanical return**. Either lower their cap to `1,851` or extend their scaling curve smoothly to `2,500`.
2. **Ally-Gated, Self-Only Two-Pathway Synergy (`AllyService` + `PathwayRegistry.luau`):**
   * **Blox-Fruits-Style Mutual Ally Gate:** Two-Pathway Duo Resonance (`+4%` within `180` studs) must **never** trigger from enemies or random unallied nearby players. Gate it strictly behind a server-authoritative mutual **Ally System** (`AllyService`: Invite / Accept / Unally, disabling friendly fire between mutual Allies just like *Blox Fruits*).
   * **Strict Self-Only Buff Application (No Outgoing Buff Sharing):** When `playerA` attacks, the server checks `for _, other in Players:GetPlayers()` for `AllyService.areAllies(playerA, other)`, distance `<= 180` studs, and `PathwayRegistry.hasPartyDuoResonance(playerA.activePathwayId, other.activePathwayId)`. If matched, **`+4%` applies strictly to `playerA` only** — it never radiates or grants a buff onto `other`. (`other` only receives a buff on their own attacks if *their* own Pathway independently matches an Ally within `180` studs.)
   * **Intentional Pair Audit:** Because evaluation is strictly self-only (`A`'s `duoPathways` checked only for `A`), audit asymmetric pairs in `Pathways_01_10..21_30.luau` to decide which pairs should be mutual vs. intentionally one-way.
3. **Passive Numeric Hooks Missing (`AccessoriesAndPassives.luau`):** The 8 rollable Passives store display metadata and descriptions without structured numeric modifier fields (e.g., `critBonus`, `cdMult`, `lifestealPct`), forcing ad-hoc string checks in server combat code.
4. **Empty Gun Archetype (`WeaponsCatalog.luau`):** With `0` Guns defined, any ranged-weapon stat or playstyle is unsupported. Add 4–6 First Sea firearms (Flintlock, Musket, Tingen Revolver, Astral Rifle) using shared projectile archetypes.
5. **Acting Method Micro-Quests:** Tie `+50` Sequence Mastery milestones to lightweight Pathway-themed actions (e.g., landing parries, opening chests, or defeating bosses with matching damage tags) rather than pure XP grinding.

---

## 6. Pillar 5: Economy, Persistence, Titles, Chat & Mobile/Desktop UI/UX

### 6.1 Current Implementation Inventory

| Subsystem | Source Files | Exact Constants & Implemented Behavior |
| :--- | :--- | :--- |
| **Data Persistence** | [`src/server/PlayerDataService.luau`](src/server/PlayerDataService.luau) | Uses `DataStoreService` store **`TarosFirstSea_v2`** with automatic legacy **`carrots → tarots`** currency migration. |
| **Titles System** | [`src/shared/TitleRegistry.luau`](src/shared/TitleRegistry.luau), [`src/server/TitleService.luau`](src/server/TitleService.luau) | **107 Titles** (`#001–#105` + `#A01/#A02`) across **8 categories**. Equipping/swapping titles is gated to **Safe-Zone Title Specialists** on islands **`#0` and `#6`** within **`35` studs**. |
| **Chat & Overhead Display** | [`src/client/ChatAndOverheadTitleController.luau`](src/client/ChatAndOverheadTitleController.luau) | Unified `TextChatService` prefix formatting + `OverheadTitleGui` (`MaxDistance = 140`) + non-vocal slide-in unlock banner (respecting the zero human voice track rule). |
| **Remotes & HUD/Menus** | [`src/shared/Remotes.luau`](src/shared/Remotes.luau), [`src/client/HudAndMenus.luau`](src/client/HudAndMenus.luau) | **19 `RemoteEvent`s**, **12 HUD modals** (Inventory, Stats, Shop/Stock, Journey Map, Titles, Pathways, Lineages, Daily Streak, Settings, etc.), and a custom **4-slot hotbar** bypassing Roblox's 3-slot mobile CoreGui cap. |

### 6.2 Cross-Game Benchmarks (Economy, Trading & UI)

* **Blox Fruits:** `40%` trade value-difference cap to prevent scamming/RMT, Café/Mansion Titles Specialist NPCs, and custom mobile Satchel overcoming the 3-slot CoreGui limit.
* **King Legacy:** Dual currency (Beli + Gems) with Gacha keys and clean mobile skill wheel toggles.
* **Grand Piece Online (GPO):** Level-gated Trade Hub server isolating trading from combat griefing.
* **Arcane Odyssey:** `2.5%` Auction House tax as a soft-currency sink and Paramount Bank storage.

### 6.3 Critical Persistence & UI/UX Bugs

| Severity | Location | Bug / Issue | Recommended Fix |
| :---: | :--- | :--- | :--- |
| **P0** | [`PlayerDataService.luau`](src/server/PlayerDataService.luau) | **Data Loss on Rejoin (`sanitizeProfile`):** Drops 6 newer profile fields (`equippedAccessoryId`, `activeAuraColorId`, `lineageId`, `activePassiveId`, `dailyStreak`, `lastDailyClaimDay`) during sanitization. | Whitelist and default-initialize all 6 fields inside `sanitizeProfile`. |
| **P0** | [`PlayerDataService.luau`](src/server/PlayerDataService.luau) | **No Session Locking:** Raw `GetAsync`/`SetAsync` allows item/currency duplication across rapid server hops and risks overwriting valid saves with defaults after a transient `GetAsync` error. | Migrate to `ProfileStore` (or `UpdateAsync` with a `sessionLockId` + `loadFailed` write-guard). |
| **P0** | [`HudAndMenus.luau:492`](src/client/HudAndMenus.luau) | **Runtime Crash (`renderJourneyMapModal`):** References out-of-scope `player.Character` instead of `Players.LocalPlayer.Character`. | Replace `player` with `Players.LocalPlayer`. |
| **P1** | [`Main.server.luau`](src/server/Main.server.luau) | **Network Bandwidth Spam:** `Humanoid.HealthChanged` fires a full `StateSync` payload on every HP tick. | Send lightweight HP/Energy delta packets or rely on Roblox's built-in `Humanoid.Health` replication. |
| **P1** | [`HudAndMenus.luau`](src/client/HudAndMenus.luau) | **Mobile Clipping & Missing Controls:** `modalFrame` is hardcoded to `780×490` (clipping on phones); mobile `SPRINT` lacks a proper toggle/release state; missing `Flash-Step [T]` touch button; `mobileUiScale` & `fastMode` settings are not persisted. | Switch `modalFrame` to `UDim2.fromScale` + `UIAspectRatioConstraint` / `UISizeConstraint`; add `Flash-Step` touch button & toggleable Sprint; save UI settings in profile. |
| **P2** | [`TitleRegistry.luau`](src/shared/TitleRegistry.luau), [`ChatAndOverheadTitleController.luau`](src/client/ChatAndOverheadTitleController.luau) | **Copy & Gradient Glitches:** Title `#021` references `"Slot 5"` instead of `"Slot 3"`; `<font color>` rich-text tags can tint over `UIGradient` in `OnIncomingMessage`; Titles `#069`/`#070` reference Trading, which has no Trading Table UI yet. | Fix `#021` text to `"Slot 3"`; strip conflicting `<font color>` when applying gradients; build a safe-zone Trading Table UI with a `40%` value-parity guard. |

---

## 7. Master Cross-Game Mechanics Teardown Matrix

Separating the reusable **Mechanism** (what creates player retention, skill expression, or economic stability) from **Expression** (the IP-specific theme or visual skin) across all benchmark titles:

| System | Reusable Mechanism | Taro Model Expression | Blox Fruits | King Legacy | GPO | Arcane Odyssey | Deepwoken | Fruit Battlegrounds / Type Soul |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **World Loop** | Distance-scaled archipelago + rotating timed world events | 21 First Sea islands + 20-day clock & 6 Vaulted Phenomena | 3 Seas + Sea Danger 1–6 + Mirage Island | Multi-sea islands + Ghost Ship | Island chains + NPC ships | Bronze/Nimbus Sea + Dark Sea | Luminants + Voidsea + 30m Events | Arena / Faction hubs |
| **Sea Traversal** | Tiered ships + mobility tools balancing warp convenience | 6 Boats + `AstralGate` + Tingen Grapple | Tiered Boats + Sentinel + Water/Shark | Ships + Skyjump | Fruit-boosted ships | Modular Ships + Crews + Diving | Ships + Gliders + Whirlpools | N/A |
| **Melee & Defense** | Layered defense (Reflex → Dodge → Parry → DR) with clear telegraphs | 5-hit M1 + Logia/Instinct/Parry/Buso priority | 4-hit M1 + Instinct + Buso | M1 + Ken + Buso | 4-hit + Uptilt + Perfect Block | Clash + Block/Parry | Tap Parry / Hold Block + Posture + Feints | Multi-hit Parry cancels + Impact frames |
| **Power Loadout** | Mutually exclusive core powers + build-defining passives | 108 Fruits (1-slot) + 30 Pathways (1-slot) + Resonance | 1 Fruit + 1 Fighting Style + Sword/Gun | 1 Fruit + Passives + Race | 1 Fruit + Fighting Style + Weapon | Magic/Style/Weapon Imbuement | Dual-Attunement + Talents | 1 Fruit slot + Awakening / Shikai–Bankai |
| **Progression & Stats** | Soft/hard caps forcing meaningful build trade-offs | 10 Stats (`9` pts/lv, `2,500` cap) + `Seq 9→1` Mastery | 5 Stats + Fruit Mastery | 4 Stats + Awakening | Stat points + Mastery | Hybrid stat breakpoints | Attributes + Power 1–20 | Fruit Level + Mastery |
| **Economy & Social** | Dual-currency sinks + safe-zone trading + prestige badges | `Verits (V\|)` + `Tarots` + 107 Titles (`#0/#6` Specialist) | Beli + Fragments + `40%` Trade Cap + Titles | Beli + Gems + Gacha Keys | Peli + Level-gated Trade Hub | Galleons + `2.5%` AH Tax + Bank | Notes + Guilds | Gems/Spins + Ranked Titles |

---

## 8. Consolidated Bug/Gap Audit & Prioritized Upgrade Roadmap

### P0 — Critical Bugs & Data-Loss Risks (Fix Immediately)

1. **Fix `sanitizeProfile` field loss** in [`src/server/PlayerDataService.luau`](src/server/PlayerDataService.luau): preserve `equippedAccessoryId`, `activeAuraColorId`, `lineageId`, `activePassiveId`, `dailyStreak`, and `lastDailyClaimDay`.
2. **Add DataStore session locking & load-failure write-guard** in [`src/server/PlayerDataService.luau`](src/server/PlayerDataService.luau) (`ProfileStore` or `UpdateAsync` lock) to prevent dupes and accidental profile wipes.
3. **Fix `HudAndMenus.luau:492` crash** in [`src/client/HudAndMenus.luau`](src/client/HudAndMenus.luau): change `player.Character` → `Players.LocalPlayer.Character` inside `renderJourneyMapModal`.
4. **Fix Power Bomb VFX mismatch** in [`src/server/Main.server.luau`](src/server/Main.server.luau) (`line 253`): send `comboStep = 5` (matching `VfxController.luau:76,148`) instead of `3`.
5. **Fix `STAT_CAP` 649-pt dead zone** in [`src/shared/StatConfig.luau`](src/shared/StatConfig.luau) / [`src/server/StatService.luau`](src/server/StatService.luau): extend the 4 clamped utility stats from `1,851` to `2,500` (or cap them cleanly at `1,851`).
6. **Stop `HealthChanged` full `StateSync` spam** in [`src/server/Main.server.luau`](src/server/Main.server.luau): throttle or replace with minimal delta updates.

### P1 — High-Impact Gameplay, Mobile UX & Feel Upgrades

1. **Responsive Mobile HUD & Controls** ([`src/client/HudAndMenus.luau`](src/client/HudAndMenus.luau), [`src/client/Main.client.luau`](src/client/Main.client.luau)): replace hardcoded `780×490` `modalFrame` with scaled constraints, add `Flash-Step [T]` touch button, make mobile `SPRINT` toggleable, and persist `mobileUiScale` / `fastMode`.
2. **Skill Archetypes, Hit Feel & Buso Scaling** ([`src/server/Main.server.luau`](src/server/Main.server.luau), [`src/client/VfxController.luau`](src/client/VfxController.luau)): un-collapse `Z/X/C/V/F/G` VFX, add projectiles/dashes/beams, apply Buso Haki bonus to skills, add hitstop + knockback + non-vocal SFX, gate `ConquerorBurst`, and raycast-clamp `FlashStep`.
3. **Wire Tingen Harbor Grapple Physics** ([`src/shared/TingenHarborGrapple.luau`](src/shared/TingenHarborGrapple.luau)): implement the 7-segment cable pool, pendulum swing, `0.6s` seawater rescue grace, and `[Z]`/`[X]` skills.
4. **Fix Geppo & Water-Walker Parity** ([`src/client/Main.client.luau`](src/client/Main.client.luau)): reset `airJumpsUsed` on `Humanoid.StateChanged` (`Landed`), add energy cost/unlock gate, and include `ocean` in the Water-Walker check.
5. **Implement Blox-Fruits-Style Mutual `AllyService` + Self-Only Duo-Pathway Synergy & Numeric Passive Hooks** ([`src/shared/Pathways/`](src/shared/Pathways/PathwayRegistry.luau), [`src/shared/AccessoriesAndPassives.luau`](src/shared/AccessoriesAndPassives.luau)): gate `+4%` Two-Pathway Duo Resonance strictly behind mutual Allies within `180` studs (never enemies/strangers) and apply the buff **strictly to yourself only** (never broadcasting buffs onto the Ally), audit `duoPathways` intentionality, and add structured numeric modifier fields to the 8 Passives.
6. **Boss AI Skill Variety & Hold-Block Posture** ([`src/server/EnemyAIServer.luau`](src/server/EnemyAIServer.luau)): add 2–3 telegraphed attacks per boss (guard-break vs. parryable) and Hold-Block + Posture bar.
7. **Clean Up Schema & Comment Drift:** fix `"112"` → `"108"` fruit count comments, remove `love.tier = "Apex"` in [`Fruits_Legendary_Mythical.luau:23`](src/shared/Fruits/Fruits_Legendary_Mythical.luau), fix `"5-Slot"` → `"4-Slot"` in [`LoadoutExclusivityService.luau:4`](src/server/LoadoutExclusivityService.luau), and fix Title `#021` (`"Slot 5"` → `"Slot 3"`) in [`TitleRegistry.luau`](src/shared/TitleRegistry.luau).

### P2 — Depth, Endgame & Polish

1. **Zoan Hybrid vs. Beast Forms, Scale Multipliers & Fury Meter** ([`src/server/ZoanRigBuilder.luau`](src/server/ZoanRigBuilder.luau)) + low-HP flight speed tapering.
2. **World & Sea Depth** ([`src/server/WorldBuilder.luau`](src/server/WorldBuilder.luau), [`src/server/PhenomenaClockService.luau`](src/server/PhenomenaClockService.luau)): branch all 6 `IslandShape` layouts, apply `gravityMult`, wire `isFullMoon` & `hasSkyTrenchCrystal`, add 5-minute Phenomena warnings, give `#23–#25` unique geometry, populate the 7 caves, add Observation shimmer on `FakeWall`s, and add *Divination Compass* pings for wild fruit trees.
3. **Safe-Zone Trading Tables & Gun Archetype:** build a Safe-Zone Trading Table UI with a `40%` value-parity guard (unlocking Titles `#069`/`#070`) and add 4–6 First Sea Guns to [`src/shared/WeaponsCatalog.luau`](src/shared/WeaponsCatalog.luau).
4. **Chat Gradient Polish:** resolve `<font color>` vs. `UIGradient` tinting in [`src/client/ChatAndOverheadTitleController.luau`](src/client/ChatAndOverheadTitleController.luau).

---

## 9. Sources & Reference Index

### Internal Codebase (Verified in `roblox/`)
* **Shared (`src/shared/`):** [`Islands.luau`](src/shared/Islands.luau), [`CombatConfig.luau`](src/shared/CombatConfig.luau), [`MobScalingFormula.luau`](src/shared/MobScalingFormula.luau), [`TingenHarborGrapple.luau`](src/shared/TingenHarborGrapple.luau), [`StatConfig.luau`](src/shared/StatConfig.luau), [`WeaponsCatalog.luau`](src/shared/WeaponsCatalog.luau), [`AccessoriesAndPassives.luau`](src/shared/AccessoriesAndPassives.luau), [`TitleRegistry.luau`](src/shared/TitleRegistry.luau), [`Remotes.luau`](src/shared/Remotes.luau), [`Fruits/DevilFruitRegistry.luau`](src/shared/Fruits/DevilFruitRegistry.luau), [`Fruits/DevilFruitTypes.luau`](src/shared/Fruits/DevilFruitTypes.luau), [`Fruits/Fruits_Common_Uncommon.luau`](src/shared/Fruits/Fruits_Common_Uncommon.luau), [`Fruits/Fruits_Rare.luau`](src/shared/Fruits/Fruits_Rare.luau), [`Fruits/Fruits_Legendary_Mythical.luau`](src/shared/Fruits/Fruits_Legendary_Mythical.luau), [`Pathways/PathwayRegistry.luau`](src/shared/Pathways/PathwayRegistry.luau), [`Pathways/Pathways_01_10.luau`](src/shared/Pathways/Pathways_01_10.luau), [`Pathways/Pathways_11_20.luau`](src/shared/Pathways/Pathways_11_20.luau), [`Pathways/Pathways_21_30.luau`](src/shared/Pathways/Pathways_21_30.luau)
* **Server (`src/server/`):** [`Main.server.luau`](src/server/Main.server.luau), [`WorldBuilder.luau`](src/server/WorldBuilder.luau), [`PhenomenaClockService.luau`](src/server/PhenomenaClockService.luau), [`WildFruitTreeService.luau`](src/server/WildFruitTreeService.luau), [`EnemyAIServer.luau`](src/server/EnemyAIServer.luau), [`NpcRigBuilder.luau`](src/server/NpcRigBuilder.luau), [`ZoanRigBuilder.luau`](src/server/ZoanRigBuilder.luau), [`LoadoutExclusivityService.luau`](src/server/LoadoutExclusivityService.luau), [`StatService.luau`](src/server/StatService.luau), [`PlayerDataService.luau`](src/server/PlayerDataService.luau), [`TitleService.luau`](src/server/TitleService.luau)
* **Client (`src/client/`):** [`Main.client.luau`](src/client/Main.client.luau), [`VfxController.luau`](src/client/VfxController.luau), [`HudAndMenus.luau`](src/client/HudAndMenus.luau), [`ChatAndOverheadTitleController.luau`](src/client/ChatAndOverheadTitleController.luau)

### External Game Design & Roblox Engineering Benchmarks
* **Blox Fruits Wiki:** https://blox-fruits.fandom.com/wiki/Blox_Fruits_Wiki (Boats/Sentinel, Sea Danger Levels 1–6, Full Moon & Mirage Island, Cursed Chests, Titles Specialist, Trading 40% Cap, Fury Meter, Satchel UI)
* **Grand Piece Online (GPO) Wiki:** https://grand-piece-online.fandom.com/wiki/Grand_Piece_Online_Wiki (Combat M1/Uptilt, Perfect Block, Geppo PvP Cap, Logia Bar, Ship Propulsion, Trade Hub, All Seeing Eye)
* **King Legacy Wiki:** https://king-legacy.fandom.com/wiki/King_Legacy_Wiki (Wild Fruit Spawns, Ghost Ship, Passives, Races V1–V3, Gems & Gacha Keys)
* **Arcane Odyssey Wiki:** https://roblox-arcane-odyssey.fandom.com/wiki/Arcane_Odyssey_Wiki (Ship Parts & Crews, Dark Sea, Underwater Structures, Sealed Chests, Imbuement Damping, Auction House 2.5% Tax, Paramount Bank)
* **Deepwoken Wiki:** https://deepwoken.fandom.com/wiki/Deepwoken_Wiki (Parry/Block/Posture, M2 Feints, Greycasting, Dual-Attunement Hybrids, Voidsea, Whirlpools, Gliders, World Events)
* **Fruit Battlegrounds Wiki:** https://fruitbattlegrounds.fandom.com/wiki/Fruit_Battlegrounds_Wiki (Fruit Rarity & Transformation Design)
* **Type Soul Wiki:** https://typesoulroblox.fandom.com/wiki/Type_Soul_Wiki (Multi-Hit Parry Cancels, Flashstep Tiers, Anime Impact Frames)
* **Lord of the Mysteries Wiki:** https://lordofthemysteries.fandom.com/wiki/Pathways (22+ Pathways, Sequence 9–1 Progression, Acting Method & Demigod Rituals)
* **Roblox Creator Documentation:** https://create.roblox.com/docs (`DataStoreService` / `UpdateAsync`, `TextChatService` `OnIncomingMessage`, `ModelStreamingMode.Persistent`, `LinearVelocity` & `AlignOrientation`)
* **ProfileStore (Loleris):** https://github.com/MadStudioRoblox/ProfileStore (Session-locked Roblox DataStore persistence)
