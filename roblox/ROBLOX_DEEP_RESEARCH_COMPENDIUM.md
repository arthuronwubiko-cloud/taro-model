# Legends of the Taros — First Sea Deep Research Engineering Compendium

> **Baseline Commit:** `586ea56` (`arthuronwubiko-cloud/taro-model/roblox/`)  
> **Scope:** Unified First Sea (`Lv 1–1,850`), **41 `.luau` modules** (`5` client · `17` server · `19` shared) · **Rojo `7.8.1`** · **Wally v2.1.0**  
> **Verification Status:** Read-only engineering audit & deep research synthesis of 5 independently verified reports (`#29`, `#30`, `#31`, `#32`, `#35`), audited and cross-checked in `#36`. Zero `.luau` files modified during research compilation.  
> **Related Docs:** [`README.md`](README.md) · [`ROBLOX_MECHANICS_TEARDOWN.md`](ROBLOX_MECHANICS_TEARDOWN.md) · [`default.project.json`](default.project.json) · [`wally.toml`](wally.toml) · [`rokit.toml`](rokit.toml)

---

## Table of Contents

1. [Executive Summary & Cross-Pillar Engineering Architecture](#1-executive-summary--cross-pillar-engineering-architecture)
   - [1.1 Project Guardrails & Non-Negotiable Invariants](#11-project-guardrails--non-negotiable-invariants)
   - [1.2 Module Inventory (41 `.luau` Files) & Wally Stack](#12-module-inventory-41-luau-files--wally-stack)
   - [1.3 Cross-Pillar Consistency Rulings](#13-cross-pillar-consistency-rulings)
   - [1.4 Master Defect Ledger (P0 / P1 / P2)](#14-master-defect-ledger-p0--p1--p2)
   - [1.5 Zero-Collision Integration Plan (Tracks A–E)](#15-zero-collision-integration-plan-tracks-ae)
2. [Deep Dive 1 — World, 6 Island Shapes, 8GB-RAM Budgets, Boats, Naval Physics, Sea Danger `0–6` & Grapple](#2-deep-dive-1--world-6-island-shapes-8gb-ram-budgets-boats-naval-physics-sea-danger-06--grapple)
   - [2.1 Island Terrain, 6 Shapes & Biome Foliage Engineering](#21-island-terrain-6-shapes--biome-foliage-engineering)
   - [2.2 Exact Memory, Part, Draw-Call & Light Budgets](#22-exact-memory-part-draw-call--light-budgets)
   - [2.3 3D Procedural Boat Models & Naval Physics](#23-3d-procedural-boat-models--naval-physics)
   - [2.4 Ocean, Sea Danger Zones (`0–6`), Full Moon & 20-Day Phenomena](#24-ocean-sea-danger-zones-06-full-moon--20-day-phenomena)
   - [2.5 Tingen Harbor Grapple (`100 V|`) Physics & Traversal Triangle](#25-tingen-harbor-grapple-100-v-physics--traversal-triangle)
   - [2.6 Deep Dive 1 Defect & Upgrade Checklist](#26-deep-dive-1-defect--upgrade-checklist)
3. [Deep Dive 2 — Frame-by-Frame Combat State Machine, Hitboxes, Lag Compensation, Haki/Logia & Boss AI](#3-deep-dive-2--frame-by-frame-combat-state-machine-hitboxes-lag-compensation-hakilogia--boss-ai)
   - [3.1 Genre Combat Reference Teardown](#31-genre-combat-reference-teardown)
   - [3.2 Target 60 Hz Finite State Machine & Frame Data](#32-target-60-hz-finite-state-machine--frame-data)
   - [3.3 Progressive Hitstun Decay & Buffered Stun](#33-progressive-hitstun-decay--buffered-stun)
   - [3.4 Hitboxes, `FastCast2` Guns, Lag Compensation & Networking](#34-hitboxes-fastcast2-guns-lag-compensation--networking)
   - [3.5 Haki Systems & Logia Reflex Balance Matrix](#35-haki-systems--logia-reflex-balance-matrix)
   - [3.6 100% Humanoid Boss & Mob AI Architecture](#36-100-humanoid-boss--mob-ai-architecture)
   - [3.7 `PathfindingService` & `PathfindingLink` Plan Across 6 Island Shapes](#37-pathfindingservice--pathfindinglink-plan-across-6-island-shapes)
4. [Deep Dive 3 — Blender-Free Procedural 3D Modeling, PBR Calibration, 20 Bosses, 21 Zoans, 11 Logias, Haki & 25 Weapons](#4-deep-dive-3--blender-free-procedural-3d-modeling-pbr-calibration-20-bosses-21-zoans-11-logias-haki--25-weapons)
   - [4.1 Blender-Free Procedural 3D Pipeline Comparison](#41-blender-free-procedural-3d-pipeline-comparison)
   - [4.2 `Future`-Lighting PBR Calibration & Highlight Policy](#42-future-lighting-pbr-calibration--highlight-policy)
   - [4.3 All 20 Iconic 100% Humanoid Boss Visual Matrix](#43-all-20-iconic-100-humanoid-boss-visual-matrix)
   - [4.4 All 21 Core Zoan Hybrid & Full Beast Articulation Matrix](#44-all-21-core-zoan-hybrid--full-beast-articulation-matrix)
   - [4.5 11 Core Logia Limbs, Busoshoku Stages 1–5 & Pathway Auras](#45-11-core-logia-limbs-busoshoku-stages-15--pathway-auras)
   - [4.6 25 Weapons & Procedural `Motor6D` Animation Curves](#46-25-weapons--procedural-motor6d-animation-curves)
5. [Deep Dive 4 — 108+5 Devil Fruits, 10-Archetype Skill Engine, 30 Pathways, Duo Graph, Acting Method, 10-Stat TTK & V1–V3 Lineages](#5-deep-dive-4--1085-devil-fruits-10-archetype-skill-engine-30-pathways-duo-graph-acting-method-10-stat-ttk--v1v3-lineages)
   - [5.1 108 Playable + 5 Second-Sea Preview Devil Fruits](#51-108-playable--5-second-sea-preview-devil-fruits)
   - [5.2 Mobility Curves, 10-Archetype `SkillBehaviorType` Engine & Balance](#52-mobility-curves-10-archetype-skillbehaviortype-engine--balance)
   - [5.3 All 30 Pathways (`Seq 9 -> Seq 1`), `duoPathways` Graph Audit & Acting Method](#53-all-30-pathways-seq-9---seq-1-duopathways-graph-audit--acting-method)
   - [5.4 10-Stat Allocation & `Lv 1,850` TTK Blowup Audit](#54-10-stat-allocation--lv-1850-ttk-blowup-audit)
   - [5.5 Boss Accessories, 8 Rollable Passives & V1–V3 Lineages](#55-boss-accessories-8-rollable-passives--v1v3-lineages)
6. [Deep Dive 5 — Mobile Thumb-Zone Ergonomics, VFX/Audio Budgets, Economy Faucet/Sink Math & Anti-Dupe Security](#6-deep-dive-5--mobile-thumb-zone-ergonomics-vfxaudio-budgets-economy-faucetsink-math--anti-dupe-security)
   - [6.1 `844×390` Mobile Thumb-Zone & Desktop HUD Ergonomics](#61-844390-mobile-thumb-zone--desktop-hud-ergonomics)
   - [6.2 `HudAndMenus.luau` Line Defects, Modal Upgrades & `TextChatService` Titles](#62-hudandmenusluau-line-defects-modal-upgrades--textchatservice-titles)
   - [6.3 Combat VFX Budgets, 6-Archetype Skill Recipes & Zero-Voice Spatial Audio](#63-combat-vfx-budgets-6-archetype-skill-recipes--zero-voice-spatial-audio)
   - [6.4 Economy Faucet vs. Sink Math (`Lv 1 -> Lv 1,850`)](#64-economy-faucet-vs-sink-math-lv-1---lv-1850)
   - [6.5 Persistence, Trading Anti-Dupe, `ProcessReceipt` & 27-Remote Security Checklist](#65-persistence-trading-anti-dupe-processreceipt--27-remote-security-checklist)
7. [Consolidated Verified Sources & Reference Index](#7-consolidated-verified-sources--reference-index)

---

## 1. Executive Summary & Cross-Pillar Engineering Architecture

*Legends of the Taros: First Sea* is a Roblox Studio (`Luau`/`Rojo`) open-sea action-RPG targeting **8 GB RAM desktops (60 FPS, `16.6 ms`/frame, `<= 1 GB` client RAM)** and **mobile landscape phones (`844×390`, 30 FPS, `33.3 ms`/frame, `<= 500 MB` client RAM)**. Players progress from `Lv 1` to `Lv 1,850` across **21 persistent islands** (`#0` Hub + `#1..#20`) and **6 rotating 20-Day Phenomenon slots** (`#21..#26`), combining a **108 playable + 5 Second-Sea preview Devil Fruit** catalog, **30 Beyonder-inspired Pathways** (`Seq 9 -> Seq 1`), **25 Slot-3 weapons & tools** (including the `100 V|` Tingen Harbor Grapple), **6 procedural boat tiers**, and **3 Haki systems**.

This compendium consolidates five independent deep-research audits (`#29`, `#30`, `#31`, `#32`, `#35`) verified directly against commit `586ea56` (`#36`). Every line reference, formula, defect, part budget, and external reference cited below has been audited against the codebase and primary engine documentation.

### 1.1 Project Guardrails & Non-Negotiable Invariants

All five deep-dive audits verified the following hard constraints against `586ea56`:

| Guardrail | Status @ `586ea56` | Architectural Rule |
|---|---|---|
| **Engine & Toolchain** | PASS | Roblox Studio (`Luau`/`Rojo 7.8.1`) only. Zero Blender runtime dependencies; zero external engine ports. |
| **Dual Currencies** | PASS | **`Verits (V|)`** & **`Tarots`** only. Legacy `carrots` exists strictly in migration comment/fallback at [`src/server/PlayerDataService.luau:3,182-183`](src/server/PlayerDataService.luau#L182-L183) and is purged on load. |
| **Zero Raids** | PASS | All V2/V3 Lineages, Seq 4 Demigod Rituals, and `Tarots` sinks use open-world bosses, Phenomena, chests, and skill trials. |
| **100% Humanoid NPCs / Bosses** | PASS | ZERO creatures, wild animals, sea monsters, or beasts across all 20 bosses, island mobs, and outer-sea encounters. (Zoan transformations apply strictly to player avatars.) |
| **Zero Farming / Benches** | PASS | ZERO farming loops, crafting benches, or resource-gathering minigames. |
| **Zero Normal-Player `/` Commands** | PASS | All gameplay, titles, trades, and navigation run through HUD modals/hotkeys. |
| **Zero Human Voice Tracks** | PASS | Procedural multi-layer non-vocal Foley (`AudioPlayer` -> `Wire` -> `AudioReverb` -> `AudioEmitter`) only. |
| **Zero Glowing Text / Borders-Only `UIStroke`** | PASS | All `3/3` `UIStroke` instances (`HudAndMenus.luau:98`, `ChatAndOverheadTitleController.luau:183`, `BoatBuilder.luau:74`) set `ApplyStrokeMode = Enum.ApplyStrokeMode.Border`. |
| **No Runtime `Lighting.Technology` Writes** | PASS | `Technology: "Future"` is declared statically in [`default.project.json`](default.project.json). |
| **No `Rock`/`Mud` on `BasePart`s** | PASS | `Enum.Material.Rock` appears only in Smooth Terrain `terrain:FillBall` at [`src/server/WorldBuilder.luau:1505-1506`](src/server/WorldBuilder.luau#L1505-L1506); crater debris uses `Enum.Material.Slate`. |
| **Loadout Exclusivity & Synergy** | PASS* | Strictly **1 active Fruit** (even `#70 dark`) + **1 active Pathway** (4-slot hotbar, NO Slot 5). Mutual Ally system grants **strictly self-only `+4%` Two-Pathway Synergy** within `180` studs (zero outgoing party aura sharing). *See [Section 5.3](#53-all-30-pathways-seq-9---seq-1-duopathways-graph-audit--acting-method) for `duoPathways` symmetry fix.* |

### 1.2 Module Inventory (41 `.luau` Files) & Wally Stack

```mermaid
flowchart LR
    subgraph Client["src/client (5 .luau)"]
        MC["Main.client.luau"]
        HM["HudAndMenus.luau"]
        VC["VfxController.luau"]
        GC["GrappleController.luau"]
        CT["ChatAndOverheadTitleController.luau"]
    end
    subgraph Shared["src/shared (19 .luau)"]
        CC["CombatConfig / StatConfig / MobScalingFormula"]
        FR["Fruits/ (5 files: 108+5 Fruits)"]
        PW["Pathways/ (4 files: 30 Pathways)"]
        WP["Islands / WaveMath / WeaponsCatalog / TingenHarborGrapple"]
        RG["Remotes / TitleRegistry / AccessoriesAndPassives"]
    end
    subgraph Server["src/server (17 .luau)"]
        MS["Main.server.luau"]
        AI["EnemyAIServer.luau"]
        WD["WorldBuilder / BoatBuilder / BoatService"]
        OC["SeaDangerService / PhenomenaClockService / WildFruitTreeService"]
        GR["GrappleService / StatService / LoadoutExclusivityService"]
        PD["PlayerDataService / TradingService / AllyService / TitleService"]
        RIG["NpcRigBuilder / ZoanRigBuilder"]
    end
    Client <--> Shared
    Server <--> Shared
    Client <-->|"27 Remotes -> Blink/ByteNet + UnreliableRemoteEvent"| Server
```

**Verified Wally Dependencies ([`wally.toml`](wally.toml)):**
- Shared: `ShapecastHitbox@0.2.9`, `TopbarPlus@3.5.0`, `SmartBone2@0.5.2`, `FastCast2@0.1.7`, `Shake@1.1.0`
- Server: `ProfileStore@1.0.3`
- Recommended additions from deep dives: `1Axen/blink` (or `ffrostfall/ByteNet`), `osyrisrblx/t`, `azavier-a/Shatterbox`, `SamyBlue/Lightning-Beams`, `grayzcale/simplepath` (or `elcapykkzxd/NavPathX`), `datlass/Rbx-CCDIK`, optional `Ukendio/jecs`.

### 1.3 Cross-Pillar Consistency Rulings

Per verifier synthesis (`#36`), the following canonical rulings override any minor phrasing discrepancies across individual research notes:

1. **Canonical Parry Key = `R`:** [`src/shared/CombatConfig.luau:25`](src/shared/CombatConfig.luau#L25), [`src/client/HudAndMenus.luau:1821`](src/client/HudAndMenus.luau#L1821), Deep Dive 2 (`#29`), and Deep Dive 5 (`#32`) all standardize on **`R`** (`F` is reserved for Slot-2 Flight / Domain AoE Burst). Deep Dive 3's incidental `(F)` mention for Parry is superseded by **`R`**.
2. **Single Priority `Highlight` Per Character & `<= 24` Client-Wide Cap:** Although Roblox raised the DataModel `Highlight` limit to `255` (Nov 2025), mobile/OpenGL ES fill-rate limits demand a strict client pool of **`<= 24` visible `Highlight`s** (`<= 12` players/bosses Buso/Zoan, `<= 8` nearest `FakeWall`s, `<= 4` transient hit flashes) and **at most 1 `Highlight` per character**.
3. **Gun 3D Model Branch Location:** The missing `category == "Gun"` branch in `attachSlot3Model()` belongs in [`src/server/PlayerDataService.luau`](src/server/PlayerDataService.luau) (Track C), while Gun damage scaling (`derived.gunMult`) belongs in [`src/server/Main.server.luau`](src/server/Main.server.luau) (Track A).
4. **Clock Domain Uniformity:** `GrappleGraceUntil` must be written and read exclusively in `Workspace:GetServerTimeNow()` epoch seconds — never compared against `os.clock()`.

### 1.4 Master Defect Ledger (P0 / P1 / P2)

| Sev | Domain | File & Line (`586ea56`) | Defect Summary | Required Fix |
|---|---|---|---|---|
| **P0** | Combat / Stats | `src/server/Main.server.luau:353,496` | Slot `[3]` Guns multiply by `derived.swordMult`, never `derived.gunMult` (0% return on `Gun` investment). | Switch Gun multiplier branch to `derived.gunMult`. |
| **P0** | Economy / TTK | `src/shared/StatConfig.luau`, `src/server/Main.server.luau:372-374,517` | Uncapped multiplicative stacking + `+5 HP/pt` yields **`0.92s–1.13s` raw TTK** (`14.8k–15.0k` 1-shot potential w/ `Seq 1` + `sefirah_crown`). | Capped additive bonus bucket (`<= +0.85`) + `+12 HP/pt` (`30,088` HP) or `0.38×` PvP damage damping (`4.0s–6.5s` TTK). |
| **P0** | Security / Anti-Dupe | `src/server/TradingService.luau:219-253` | **LIVE DUPE:** `executeAtomicSwap` never checks `sesA.loadFailed` or `sesB.loadFailed` before swapping fruits. | Block trades if either session has `loadFailed == true`; WAL `tradeId` + immediate `savePlayer` + `BindToClose` flush. |
| **P0** | Monetization | `roblox/src/` (0 matches) | `MarketplaceService.ProcessReceipt` completely missing despite `BuyPerm` in `Remotes.luau:18`. | Single server `ProcessReceipt` with persisted `processedReceipts[receiptId]`; return `PurchaseGranted` post-save only. |
| **P0** | World / Grapple | `src/client/Main.client.luau:400` | `os.clock() < graceUntil` compares monotonic uptime against epoch `GetServerTimeNow()` (`~1.76e9`), permanently disabling swimming/water-walking after 1st grapple! | Remove `or os.clock() < graceUntil`; use `GetServerTimeNow()` strictly. |
| **P0** | Economy / Currency | `src/server/Main.server.luau:587-613` | `PathwayAction:RollGacha` deducts `Verits`/`Tarots` (`L594,601`) **before** `setActivePathway`; failed call destroys currency silently. | Validate & call `setActivePathway` (or refund atomically) before committing deduction. |
| **P0** | UI / Mobile | `src/client/HudAndMenus.luau:1685,1816,1823` | On `844×390` phones: `skillStackFrame` collides with `mobileCluster` by **190 px**; `bottomCenter` collides by **44 px**; `questCard` clips **64 px** off-screen. | Apply thumb-zone geometry in [Section 6.1](#61-844390-mobile-thumb-zone--desktop-hud-ergonomics). |
| **P1** | Combat | `src/shared/CombatConfig.luau:23,47`, `Main.server.luau:1013-1083` | `COMBO_STAMINA_COST = 8` and `AURA_SPIRIT_DRAIN_PER_SEC = 4.0` are dead constants (never deducted/drained). | Wire stamina deduction on M1 and `4.0/s` energy drain (halved at Buso Stage 5). |
| **P1** | Boss AI | `src/server/EnemyAIServer.luau:193,427-431` | 1-damage poke grants full Quest/XP/Mastery/35% drop credit; leash reset fails to heal HP, reset `phase = 1`, or wipe `contributors`. | Damage-share map with `>= 8%` credit gate (or killer blow); full reset on leash. |
| **P1** | Naval Physics | `src/server/BoatService.luau:188,252,467` | Missing `* dt` on steering (`L467`), missing `v_hull` inheritance (`L188`), `break` exits blast radius after 1st target (`L252`). | Multiply yaw rate by `dt`, add `v_hull`, remove `break`, add `SetNetworkOwner(driver)` + deck carry. |
| **P1** | Streaming / Perf | `default.project.json:8`, `src/server/WorldBuilder.luau:1451,1475` | `StreamingEnabled: false` contradicts `ModelStreamingMode.Persistent` on all 21 islands; `CastShadow = true` leaks on small trim props. | Enable `StreamingEnabled` (`256/1024`), keep `Persistent` on `#0`, `#1`, active boats only; disable `CastShadow` on trim. |
| **P1** | Passives / Pathway | `src/server/Main.server.luau:227,374,517`, `LoadoutExclusivityService.luau:104` | `last_stand` (`+28%`) applies unconditionally at 100% HP; `setActivePathway` bypasses `demigodUnlocked` Seq 5 cap. | Gate `last_stand` on `hp/maxHp <= 0.20`; call `PathwayRegistry.getSequenceFromMastery`. |
| **P1** | Fruit Runtime | `src/server/Main.server.luau:457-525` | All `Z–G` skills hardcoded; ignores `MASTERY_UNLOCKS`, 6-hit combos, per-fruit CDs/costs, and `Z–F` crit rolls. | Implement 10-archetype `SkillBehaviorType` engine ([Section 5.2](#52-mobility-curves-10-archetype-skillbehaviortype-engine--balance)). |
| **P1** | Security | `src/server/Main.server.luau:730,752,778-783` | `WarpIsland` lacks combat-tag/level/cost gate; `QuestAction:Accept` & `SetHomePoint` lack NPC proximity; zero `t` schemas on 27 remotes. | Add `t.strictInterface` + token-bucket rate limiters + server proximity/combat-tag gates. |
| **P1** | Rigging / Models | `src/server/PlayerDataService.luau:506`, `src/server/ZoanRigBuilder.luau` | Missing `Gun` branch in `attachSlot3Model`; `form` omitted in `applyTransformation`; triple `Highlight` stacking; 0 `Motor6D` joints on bosses. | Dedicated Gun geometry, pass `form`, 1 `Highlight`/char, `Motor6D` sway/weapon/halo pivots. |
| **P1** | Economy | `src/shared/StatConfig.luau`, `src/shared/MobScalingFormula.luau` | `Lv 1->1,850` totals `7.92B` XP (`569` Island `#20` mob quests for final level alone, emitting `24M V|`); all 20 bosses once = only `2,050 Tarots`. | Lower XP exponent `1.72 -> 1.42` (or boost XP curve); raise Boss `Tarots` `40..320` + Phenomenon `150–450`. |
| **P2** | Networking / VFX | `src/server/Main.server.luau:446,534`, `src/client/VfxController.luau` | Global `FireAllClients` across 21 islands; zero `PartCache` pooling; 1 shared Foley asset; uncapped `FakeWall` highlights; unbounded chat `UIGradient` list. | Spatial-culled `220`/`120` st broadcasts, `Blink`/`ByteNet`, `PartCache`, 3-layer `AudioPlayer`, `40`-item shimmer ring buffer. |
| **P2** | World / Data | `PhenomenaClockService.luau:71`, `Pathways_*.luau`, `DevilFruit*.luau` | Full Moon never restores `Lighting.FogColor`; `tempest_sovereign` & `abyssal_maw` have `duoPathways` in-degree `0`; headers say `"112"` instead of `108+5 (113)`. | Save/restore baseline `FogColor`; symmetrize 20 one-way `duoPathways` edges; update comments to `113`. |

### 1.5 Zero-Collision Integration Plan (Tracks A–E)

Each implementation track owns an exclusive, non-overlapping file set (`#36`):

- **Track A (`combat-ai`):** `src/shared/CombatConfig.luau`, `src/server/EnemyAIServer.luau`, `src/server/Main.server.luau`
- **Track B (`world-sea`):** `default.project.json`, `src/server/WorldBuilder.luau`, `src/server/BoatBuilder.luau`, `src/server/BoatService.luau`, `src/server/SeaDangerService.luau`, `src/server/PhenomenaClockService.luau`, `src/server/WildFruitTreeService.luau`, `src/server/GrappleService.luau`, `src/client/GrappleController.luau`, `src/client/Main.client.luau`
- **Track C (`models-forms`):** `src/server/NpcRigBuilder.luau`, `src/server/ZoanRigBuilder.luau`, `src/server/PlayerDataService.luau`
- **Track D (`fruits-pathways-econ`):** `src/shared/StatConfig.luau`, `src/shared/MobScalingFormula.luau`, `src/shared/Fruits/DevilFruitTypes.luau`, `src/shared/Fruits/DevilFruitRegistry.luau`, `src/shared/Pathways/PathwayRegistry.luau`, `src/shared/Pathways/Pathways_01_10.luau`, `src/shared/Pathways/Pathways_11_20.luau`, `src/shared/Pathways/Pathways_21_30.luau`, `src/shared/AccessoriesAndPassives.luau`, `src/server/LoadoutExclusivityService.luau`, `src/server/AllyService.luau`, `src/server/TradingService.luau`
- **Track E (`ui-vfx-titles`):** `src/client/HudAndMenus.luau`, `src/client/VfxController.luau`, `src/client/ChatAndOverheadTitleController.luau`

---

## 2. Deep Dive 1 — World, 6 Island Shapes, 8GB-RAM Budgets, Boats, Naval Physics, Sea Danger `0–6` & Grapple

*Synthesized from verified report `#30` (`deep-world-sea`), auditing 11 files plus `default.project.json`, `Main.client.luau`, and `VfxController.luau` at `586ea56`.*

### 2.1 Island Terrain, 6 Shapes & Biome Foliage Engineering

| Dimension | Our First Sea (`586ea56`) | *Blox Fruits* | *Arcane Odyssey* | *Deepwoken* | *King Legacy* |
|---|---|---|---|---|---|
| **Permanent Islands** | **21** (`#0` Hub + `#1..#20`, Lv `1–1,850`) | ~13–15 per sea, distinct silhouettes | Dense clusters, vertical cliffs, arches | Multi-tier vertical islands + Depths | ~12–14 compact grind arenas |
| **Terrain Pipeline** | Hybrid: Smooth Terrain (`\|X\|,\|Z\| < 15000`) + `Part`/`Cylinder` lobes | Terrain + bespoke sculpted meshes | Heightmap Smooth Terrain + Rock meshes | Hand-sculpted rock/cliff modularity | Part/Wedge/Mesh terraces |
| **Shape Diversity** | **6 `IslandShape` layouts:** `CrescentLagoon`, `ChainedIslets`, `JaggedPeninsula`, `SplitGorge`, `RingAtoll`, `FloatingArchipelago` | Iconic skyline landmarks (Colosseum, Fountain, Skylands) | High-contrast coastal landmarks & ruins | Tall sea-stacks, lighthouses, choke arches | Simple rings & flat plazas |
| **Biome Foliage** | **5 custom templates:** Palm (`#7`), Frost Pine (`#14`), Sakura (`#18`), Spore (`#13`/`#19`), Temperate + shrubs/outcrops | Broad canopy + fruit spawn spots | Layered grass/bushes/trees | Sparse wind-swept trees & hanging moss | Minimal blocky trees |
| **Secret Discovery** | **7 selective caves** (`#5,#7,#11,#13,#14,#15,#19`) + `FakeWall`-tagged chambers w/ Instinct shimmer (`180` st) | Breakable/hidden walls + flash-step rooms | Underwater structures + cave shrines | Dark caves requiring lantern/Night Seek | Hidden vendor alcoves |

**Smooth Terrain Cutoff Gap (`src/server/WorldBuilder.luau:1480`):** Because Smooth Terrain generation stops at `|X|, |Z| < 15000`, the 6 outermost islands render exclusively as stacked `Cylinder` `BasePart`s with zero Smooth Terrain:
- `#15 (-20200, -5700)` · `#16 (-16300, 13600)` · `#17 (5700, 20200)` · `#18 (21100, 7000)` · `#19 (18000, -15000)` · `#20 (0, -23800)`.  
*Remediation:* Convert outer-ring terrain rims to low-poly `MeshPart` hulls (`CollisionFidelity = Default` / `Box` for non-walkable skirts) or pull outer ring coordinates inside voxel range with a clean ocean-zone transition.

### 2.2 Exact Memory, Part, Draw-Call & Light Budgets

Grounded in [Roblox Performance Optimization](https://create.roblox.com/docs/performance-optimization/improve): **Desktop 60 FPS (`16.6 ms`/frame, `<= 1 GB` client RAM)**, **Mobile 30 FPS (`33.3 ms`/frame, `<= 500 MB` RAM)**, **`< 10,000` visible scene parts**, **`<= 500` parts per model**.

| Asset Category | Current Est. (`586ea56`) | Target Budget | Concrete Optimizations |
|---|---:|---:|---|
| **Static Island Terrain & Lobes (`#0..#20`)** | ~70–110 `BasePart`s/island (~1,800 total) | `<= 65` parts/island (~1,365 total) | Consolidate stacked shore/turf cylinders; low-poly `MeshPart` hulls for `#15..#20` skirts. |
| **Buildings, Stalls, Towers, Docks** | ~55–70 parts/island (~1,250 total) | `<= 45` parts/island | Flip `CastShadow = false` on small trim (`Door`, `WindowFront/Side`, `HarborCrate`, `LampPost`, `Pillar`, `PierPiling`, `Boulder`, `CaveStalagmite`) — recovers **`1.5–3.0 ms`/frame** in `Future` Lighting shadow pass; share single trim sheet/palette. |
| **Trees, Vines, Shrubs & Outcrops** | ~45–60 parts/island (~1,050 total) | `<= 40` parts/island | Keep `CastShadow = false` on canopies/vines; client distance LOD: `> 450` st hides shrubs/outcrops/vines; `> 1,100` st hides `LampBulb` glows. |
| **`PointLight`s** | `MAX_ISLAND_LIGHTS = 4`/island (`84` total) | `<= 24` active in frustum | Client light culler enables `PointLight.Enabled` only within `220` st; force `Shadows = false` on decorative lamps. |
| **Total Static Parts (`TarosWorld`)** | **~3,400–3,800 parts** | **`<= 3,000` active near client** | Safe under `10k` cap **once Streaming is enabled**. |

**Streaming Contradiction Fix:** [`default.project.json:8`](default.project.json#L8) sets `"StreamingEnabled": false` while [`src/server/WorldBuilder.luau:1451,1475`](src/server/WorldBuilder.luau#L1451-L1475) forces `ModelStreamingMode.Persistent` on `TarosWorld` and every island. Flip to:
- `StreamingEnabled = true`, `StreamingMinRadius = 256`, `StreamingTargetRadius = 1024`, `StreamingIntegrityMode = Enum.StreamingIntegrityMode.PauseOutsideLoadedArea`.
- Remove `Persistent` from `#2..#20`; retain `Persistent` strictly on `#0` Hub, `#1` starter island, and active `SpawnedBoats` hulls → **50–70% mobile join-time and RAM reduction**.

**Caves & Long-Range Landmarks:** Upgrade the 4-slab shore caves (`WorldBuilder.luau:936-997`) to recessed cliff-flank entrances with stepped thresholds, `ZonePlus` `ColorCorrection`/`Atmosphere` tinting, and `FakeWall` cues (`180` st Instinct shimmer). Pair `SkyBeacon` (`BillboardGui.MaxDistance = 1600`, `WorldBuilder.luau:1638`) with distant lighthouse/spire silhouettes (`4,000–7,000` st inter-island gaps).

### 2.3 3D Procedural Boat Models & Naval Physics

- **Hull Pipeline (`Part`/`WedgePart` vs. `EditableMesh`):** Roblox [`EditableMesh`](https://create.roblox.com/docs/reference/engine/classes/EditableMesh) hard limits are **60,000 vertices / 20,000 triangles**, non-replicated, with 2025–2026 dynamic CPU spikes (`4.8–195 ms` in `DynamicGeometryManager::prepareMeshUpdates`). **Verdict:** Keep procedural `Part` + `WedgePart` + `Cylinder` assemblies in `BoatBuilder.luau` for runtime ships (add extra `WedgePart` bow/transom ribs); reserve `EditableMesh` strictly for baked static hulls converted via `AssetService:CreateDataModelContentAsync()` + `Destroy()`.
- **Sails:** For current `Part` sails (`BoatBuilder.luau:460-469`), drive client-side CFrame/Scale billow sway inside a single [`BulkMoveTo`](https://create.roblox.com/docs/reference/engine/classes/WorldRoot/BulkMoveTo)`(..., Enum.BulkMoveMode.FireCFrameChanged)` loop at `<= 30 Hz` (culled `> 400` st): zero bones, zero replication, **`< 0.1 ms` CPU for 14 boats**. Reserve [`SmartBone-2`](https://github.com/smartbone-org/SmartBone-2) for future skinned `MeshPart` sails.
- **4-Point Gerstner Buoyancy (`src/shared/WaveMath.luau`):** 3 pre-normalized octaves with trochoidal sharpening (`sin(arg) + 0.18 * cos(2 * arg)`), `sqrt`-free harbor damping `[0.12, 1.0]`, and 4-point `sampleHullPlane` (`avgY, pitch, roll`). Cost: `4 × 3 = 12` trig pairs ≈ **`< 0.01 ms`/boat** (`< 0.15 ms` for 14 boats).
- **Moving-Deck Walkability & Passenger Carry (fixes sliding/jitter):** Keep hulls unanchored & constraint-driven, call `hull:SetNetworkOwner(driver)` when seated (returning to server when empty), and run a client-side `PreSimulation` relative-frame carry step for standing passengers (avoid `WeldConstraint` and `PlatformStand = true`):
  ```luau
  -- Track lastDeckCF per frame on grounded passenger:
  local relCF = lastDeckCF:Inverse() * hrp.CFrame
  local nextCF = currentDeckCF * relCF
  -- Preserve jump momentum when leaving deck:
  local deckPointVel = hull:GetVelocityAtPosition(hrp.Position)
  -- On jump/freefall exit: hrp.AssemblyLinearVelocity += deckPointVel
  ```
- **Broadside Ballistics (`FastCast2` + Velocity Inheritance):** Replace per-ball `Instance.new("Part")` + per-ball `Heartbeat` (`BoatService.luau:175-256`) with pooled `FastCast2` projectiles inheriting hull velocity so shots never trail behind a `145` st/s `sentinel_speedboat`:
  $$v_{\text{ball}} = v_{\text{hull}} + \hat{d} \cdot v_{\text{cannon}} + (0,\, v_{\text{arc}},\, 0)$$
- **Sky-Trench Crystal Tiers (`cannon_galleon`, `sentinel_speedboat`):** Retain `±3°` tilt clamp, `+2.5` hover offset, and `100%` current/whirlpool immunity; add cyan plasma bow-wake trail + non-vocal hover hum. Add `[E]` / Grapple `M1` **boarding hooks** onto enemy gunwales/masts.

### 2.4 Ocean, Sea Danger Zones (`0–6`), Full Moon & 20-Day Phenomena

| Game | Outer-Sea Danger System | Navigation Hazards | Reward / Event Hook | First Sea Adaptation (100% Humanoid) |
|---|---|---|---|---|
| *Blox Fruits* | [Sea Danger `0–6`](https://blox-fruits.fandom.com/wiki/Sea_Danger_Levels) via compass | Rough waves, lightning, fog | [Mirage Island](https://blox-fruits.fandom.com/wiki/Mirage_Island), Full Moon (`2.5×` luck) | Danger `0–6` HUD badge, Full Moon `2.5×` Wild Fruit luck, dynamic weather tint |
| *Arcane Odyssey* | [Dark Sea Ranges `1–5`](https://arcaneodyssey.miraheze.org/wiki/Dark_Sea) | Giant waves, Magic Whirlpools, Tornadoes | Atlantean brigs, Siren Rocks | Layered storms, Rankine-vortex whirlpools, looted wrecks |
| *Deepwoken* | Voidsea & Depths border | Massive whirlpools, ship vs ship | Frigate/Ironclad fleet battles | Multi-ship humanoid fleet ambushes & boarding duels |
| *Grand Piece Online* | Bounty-triggered [NPC Ships](https://grand-piece-online.fandom.com/wiki/NPC_Ships) | Cannon barrages | Caravel (`750 HP`), Galleon (`2,000 HP`, 11 NPCs, 2% fruit) | **100% humanoid** Corsair boats & Ghost Ships with Captains + Cannoneers |

**3 Escalating Humanoid Naval Archetypes (replacing anchored boxes in `SeaDangerService.luau:85,96,107,122,132`):**
1. **Corsair Skiff (Danger 1–2):** `450 HP` — 1 Captain + 2 Riflemen; rams & circles.
2. **Corsair Gunboat / Brig (Danger 3–4):** `1,100 HP` — 1 Captain + 3 Cannoneers + 2 Cutlass Crew; broadside cannons + boarding deck.
3. **Ghost Ship Man-o'-War (Danger 5–6 & Full Moon):** `2,400 HP` — semi-transparent cyan `Neon`/`Slate` hull, Phantom Captain (Player-Parity boss AI), spectral cannon volley, guaranteed `Tarot` chest drop.

**Deterministic Rankine-Vortex Whirlpool Math** (replaces 1 Hz random-angle nudge at `SeaDangerService.luau:208-211`; synced via `Workspace:GetServerTimeNow()`):
For whirlpool center $C$, core radius $R_c \in [35, 65]$ st, outer radius $R_o \in [160, 240]$ st, and planar distance $r = \|(p - C)_{xz}\|$:
$$v_\theta(r) = \begin{cases} v_{\max} \cdot \dfrac{r}{R_c} & r < R_c \\ v_{\max} \cdot \dfrac{R_c}{r} & R_c \le r < R_o \end{cases} \qquad v_r(r) = -k_{\text{pull}}\left(1 - \frac{r}{R_o}\right)^2$$
Apply zero force when `boat:GetAttribute("HasSkyTrenchCrystal") == true`; apply full vortex to non-crystal boats and swimming players.

**Seawater DoT vs. Water-Walkers:** When `ActiveDevilFruitId` is set, NOT in `WATER_WALK_FRUITS` (`magma`, `ice`, `dark`, `snow`, `ocean`), NOT seated, and past `GrappleGraceUntil` (checked strictly via `Workspace:GetServerTimeNow()`): drain `4% maxHP/s` (floor `1 HP` or drown) with `50%` swim speed penalty. Water-Walkers glide at `OCEAN_Y + 2.8` with element-colored ripple rings.

**20-Day Phenomenon Pacing (`20 × 40-min days = 13h 20m` cycle):** `#21` Bazaar (`Days 0,5,10,15`) · `#22` Calderon (`Day 2`) · `#23` Boiling Salt-Flats (`Day 7`) · `#24` Leviathan Carcass (`Day 12`) · `#25` Aurora Ice-Ribbon (`Day 17`) · `#26` Grand Clock (`Days 4,9,14,19`, rotating 48h slot).

### 2.5 Tingen Harbor Grapple (`100 V|`) Physics & Traversal Triangle

- **Hybrid Swing Solver** (balancing [`polr-roblox`](https://github.com/cyanidesayonara/polr-roblox) Verlet fidelity with Roblox Humanoid stability):
  - *Physics core (`PreSimulation`, fixed `dt = 1/120`, max 4 substeps):* Velocity projection + radial spring damping so Humanoid controllers never fling:
    - If `dist >= ropeLength` and `v · n̂ < 0`: `v = v - (v · n̂) n̂ - k_d * (dist - ropeLength) * n̂`
    - Camera-tangent swing pump: `a_pump = (L̂ - (L̂ · n̂) n̂) * 42`
  - *Visual cable (`RenderStepped`):* 7-segment pooled cylinders driven by an 8-node Verlet chain (catenary sag decays smoothly to `0` as `dist -> ropeLength`), updated in **1** `Workspace:BulkMoveTo(..., FireCFrameChanged)` call.
- **`3.5`-Stud [`Spherecast`](https://create.roblox.com/docs/reference/engine/classes/WorldRoot/Spherecast) Ledge Magnetism** (Roblox limits: max radius `256`, max distance `1024`): Try exact center `Raycast` first for narrow gaps, then fallback to `Workspace:Spherecast(cam.CFrame.Position, 3.5, cam.CFrame.LookVector * 240, params)` so ledges, masts, NPCs, and boss arenas latch cleanly (currently `GrappleController.luau:117-147` snaps only to `Players`).
- **Slingshot Apex Impulse Curve (`135–155` st/s):** Let `dot = math.clamp(vel.Unit:Dot(Vector3.yAxis), -1, 1)`:
  - `speed = math.clamp(curVel.Magnitude * 1.18, 135, 155)`
  - `lift = 0.16 + 0.22 * (1 - math.abs(dot))` (rewards releasing along ascending/bottom arc)
  - Grant `0.6s` `GrappleGraceUntil = Workspace:GetServerTimeNow() + 0.6`.

```mermaid
flowchart TD
    B["BOATS (6-Tier, 55-145 st/s)<br/>Ocean crossing, Danger 0-6, broadsides, crew carry"]
    G["GRAPPLE (100 V|, 240 st)<br/>Arc momentum, 0-EN swing, 0.6s rescue grace"]
    F["GEPPO (Space x6) + FLASH-STEP (T)<br/>Vertical reset, instant dodge, air-stall aiming"]
    B -->|"Sea-to-Mast Boarding"| G
    G -->|"Harbor Launch & Escape"| B
    G <-->|"Swing -> Air-Stall -> Re-latch"| F
```

*Core rhythm:* Sail close → Grapple enemy mast or cliffside → Slingshot (`135–155` st/s) → chain `Space` Geppo → `T` Flash-Step through danger → `[X]` Whiplash Sky-Slam onto deck.

### 2.6 Deep Dive 1 Defect & Upgrade Checklist

1. `src/client/Main.client.luau:400` — Delete `or os.clock() < graceUntil` (**P0** permanent swim/water-walk lock).
2. `src/server/BoatService.luau:467` — Fix `nextYaw = yaw + steer * 0.025` → multiply by `turnRateRadPerSec * dt`.
3. `src/server/BoatBuilder.luau:540` — Replace fixed `LinearVelocity.MaxForce = 320000` with `math.max(320000, hull.AssemblyMass * 120)` (16× volume gap between `dinghy` and `cannon_galleon`).
4. `src/server/BoatService.luau:188,241,252` — Add `v_hull` velocity inheritance; replace `PrimaryPart` mag + `14` with raycast/OBB distance; remove `break` so cannon blasts damage all humanoids in the 10-stud radius.
5. `src/server/PhenomenaClockService.luau:71,138-162` — Restore `Lighting.FogColor` after Full Moon ends; spawn emergency `Dinghy` or return warp portal when evacuating phenomena at `±35,000–44,000` st.
6. `src/server/WorldBuilder.luau:1378` — Upgrade `#26 Grand Clock of Chronos` from a single `36×360×36` box into a sculpted 1,200-stud rising clocktower.
7. `src/server/WildFruitTreeService.luau:91` — Move unclaimed fruit bob/spin animation from server `Heartbeat` to client `CollectionService` tag loop.
8. `src/server/GrappleService.luau:185-188` — Add ownership/equip check, server LoS `Raycast` (`±6` st tolerance), Energy deduction (`[Z]` `18` EN, `[X]` `28` EN), and delay `[Z]` `34` dmg until arrival (`<= 14` st or `dist / 175`).
9. `src/client/GrappleController.luau:39` — Replace single `remoteCable` slot with `{ [number]: ActiveCable }` + per-caster pooled segment slice.

---

## 3. Deep Dive 2 — Frame-by-Frame Combat State Machine, Hitboxes, Lag Compensation, Haki/Logia & Boss AI

*Synthesized from verified report `#29` (`deep-combat-ai`), read-only audit at `586ea56`.*

### 3.1 Genre Combat Reference Teardown

*(Evidence marked per `game-teardown-studio` convention: **Documented** vs. **Inferred**.)*

- **Deepwoken** (*Documented*, [Combat Mechanics](https://deepwoken.fandom.com/wiki/Combat_Mechanics)): Shared parry/hold-block input (posture fills instead of HP); zero endlag on block release; parry interrupts physical M1s/mantras; **Feint (`M2`)** has a forced `200ms` buffer from M1 start (mantra feints have none); **Greycasting** cancels M1 recovery/startup into a skill to cut endlag.
- **Grand Piece Online** (*Documented*, [Logia Type](https://grand-piece-online.fandom.com/wiki/Category:Logia_Type), [Kenbunshoku](https://grand-piece-online.fandom.com/wiki/Kenbunshoku)): Logia uses a **20-hit bar** against non-Haki hits (not infinite immunity); Perfect Block breaks pressure & trains Kenbunshoku; 4-M1 + Space uptilt launches air combos (*Inferred* exact ms).
- **Type Soul** (*Inferred*): Multi-hit parry cancel window prevents instant stunlock on rapid strings; tiered Flashstep rewards spacing/resource discipline.
- **Blox Fruits** (*Documented*, [Instinct](https://blox-fruits.fandom.com/wiki/Instinct), [Instinct/Break](https://blox-fruits.fandom.com/wiki/Instinct/Break)): **Ken-Tricking** keeps Instinct OFF during combo openers and toggles ON mid-string during dodgeable ticks; moves carry 3 tags: *Instinctable*, *Breaks-on-Startup/Ground*, and *Untrickable*.
- **King Legacy** (*Documented*, [Conqueror's Haki](https://king-legacy.fandom.com/wiki/Conqueror%E2%80%99s_Haki), [Armament Haki](https://king-legacy.fandom.com/wiki/Armament_Haki)): Conqueror gates PvP stun by **bounty comparison** (`~6s` AoE stun); Buso V2 scales visually across 6 stages (`0`–`40,000` punches, `+1%` dmg/def per stage).

### 3.2 Target 60 Hz Finite State Machine & Frame Data

Tick interval: **`16.67 ms`/frame (60 Hz)**. Note canonical Parry key is **`R`** (see [Section 1.3](#13-cross-pillar-consistency-rulings)).

| State | Startup (ms) | Active (ms) | Recovery (ms) | Cancel / Transition Rules |
|---|---:|---:|---:|---|
| `Idle` | — | — | — | Any combat input, `Move`, `Jump` |
| `M1Startup` (Hits 1–4) | 115–150 | — | — | `Feint (M2)` after `200ms` (slow weapons); Greycast-locked |
| `M1Active` (Hits 1–4) | — | 85–100 | — | Swept `ShapecastHitbox`; on hit → `M1Recovery` cancel into next M1/Skill |
| `M1Recovery` (Hits 1–4) | — | — | 160–200 | Next M1 @ `80ms`; `Skill` (Greycast) @ `65ms`; `Q` Dash @ `100ms` |
| `PowerBomb` (Hit 5) | 220 | 120 | 320 | Unfeintable; knockback `48`; breaks low posture; `Q` cancel @ `240ms` |
| `HoldBlock` | 50 | Hold | 80 | Posture `100`; chip `0–10%`; Guard Break → `Staggered (1.4s)` |
| `ParryActive` (`R` tap) | 0 | **240** *(down from 380)* | — | Parryable hit → reflect `0.65×`, stagger attacker `1.8s`, reset CD `0.35s` |
| `ParryWhiff` | — | — | **420** | Missed `R` or parried a Feint: `1.2×` posture dmg taken; cannot re-parry |
| `Staggered` | — | 600–2,200 | — | From Parry/GuardBreak/Conqueror; `1.35×` incoming dmg; no actions |
| `BufferedStun` | — | **1,750** | — | Hard cap post-heavy-combo; **frame-1 input queue** fires `Q`/`R`/Skill on frame `106` (`0ms` dead air) |
| `AirCombo` (`Space`+M1) | 130 | 90 | 170 | Matches launcher `vy`; ends on Hit 5 spike |
| `SkillChannel` (`Z–G`) | 120–380 | 100–450 | 180–340 | Hyper-armor on `G` only; interruptible by `Unblockable` |

### 3.3 Progressive Hitstun Decay & Buffered Stun

Tracks consecutive unescaped hits $h$ inside a `2.5s` reset window:
- $h \in [1, 12]$: $\text{stunMult} = 1.00$
- $h \ge 13$: $\text{stunMult} = \max(0.20,\ 1.00 - 0.10 \cdot (h - 12))$ (reaches `0.20` floor at hit `20`)
- At **$h = 16$** or elapsed combo time **`>= 4.5s`**: force transition to **`BufferedStun` (`1.75s`)** granting knockback immunity and frame-1 counter input queue (`Q`/`R`/Skill), resetting $h = 0$ on escape.

### 3.4 Hitboxes, `FastCast2` Guns, Lag Compensation & Networking

- **Melee Hitboxes:** Replace `findEnemiesInRadius(hrp + look*5.5, 10)` O(N) sphere scan (`Main.server.luau:155-166,417-420`) with [`TeamSwordphin/ShapecastHitbox`](https://github.com/TeamSwordphin/ShapecastHitbox) (`Blockcast`/`Spherecast` swept between weapon `Attachment`/Bone nodes).
- **Client-Predicted Hit-Confirm + Server `250ms` Rollback:**
  - Client sends `{ seq, clientTime, hitEntityIds, muzzleOrBladePos }`.
  - Server clamps `Δt = math.clamp(serverNow - clientTime, 0, 0.25)` (blocks fake-timestamp exploits) and maintains a circular **20-snapshot ring buffer** (`333ms` @ 60 Hz) of `{ pos, vel }` per humanoid.
  - **Anti-Reach Exploit Check** (plus single `Workspace:Raycast` LoS check excluding characters):
    $$\text{dist}(\text{attackerPos}_{\text{rewound}},\, \text{targetPos}_{\text{rewound}}) \le \text{weaponReach} + (v_{\text{attacker}} + v_{\text{target}}) \cdot \frac{\text{RTT}}{2} + \text{margin}$$
    where `RTT = math.clamp(player:GetNetworkPing() * 2, 0, 0.30)` and `margin = 2.5` st (`5.0` st for `Zoan` FullBeast).
- **5 First Sea Guns (`FastCast2`, pin tested commit or vendor slim Luau stepper due to inactive upstream thread):** Replace instant hitscan (`Main.server.luau:376-414`) and unused `magazineSize`/`fireRate` fields in `WeaponsCatalog.luau` with ballistic drop/velocity/pierce:
  - `flintlock`: `1`-mag, fast drop, `180` st
  - `musket`: `1`-mag, high velocity, `280` st
  - `tingen_revolver`: `6`-mag, `0.65s` cadence, ricochet `X`
  - `harbor_blunderbuss`: `2`-mag, `6`-pellet cone, `guardChip = true`
  - `astral_rifle`: `4`-mag, piercing (`Pierce` behavior), `340` st
  - **P0 Fix:** Multiply Guns by `derived.gunMult` at `Main.server.luau:353,496`.
- **Bandwidth & Serialization (`Blink` / `ByteNet` / optional `jecs`):**
  - Replace global `CombatFeedback:FireAllClients` (`Main.server.luau:446,534`, `EnemyAIServer.luau:201,215,289`) with **spatial-culled broadcast**: **`220` st** radius for VFX, **`120` st** for damage numbers.
  - Migrate high-frequency packets (`CombatAction`, `CombatFeedback`, `BossState`, `ProjectileSpawn`) from raw `RemoteEvent` tables (`~80–140 B`) to buffer-serialized [`1Axen/blink`](https://github.com/1Axen/blink) (IDL compiler, input validation, RemoteSpy obfuscation) or [`ffrostfall/ByteNet`](https://github.com/ffrostfall/ByteNet) (**`~10–18 B`/packet**: `u8` opcode, `u16` entityId, `f16` pos delta, `u8` comboStep/skillKey). Keep `StateSync`, `TradeSync`, `TitleAction` on standard remotes. Optional [`Ukendio/jecs`](https://github.com/Ukendio/jecs) archetype SoA ECS for projectiles, statuses, and hitstun timers.

### 3.5 Haki Systems & Logia Reflex Balance Matrix

| System | `586ea56` State | Balance Problem | Recommended Tuning |
|---|---|---|---|
| **Busoshoku (`J`)** | Stages `1..5` (`150` hits/stage = `600` max); `+12% + 4%/stage` dmg, `15% + 0.5*hakiCoatingBonus` DR (cap `65%`). **Spirit drain dead.** | Zero upkeep → always-on toggle; maxes in ~5 min | Re-enable `4.0/s` energy drain (halved at Stage 5); keep `1.12 + 0.04*s` PvE; cap PvP bonus at `+18%` dmg / `28%` DR; allow blade coating + Logia bypass. |
| **Instinct (`K`)** | `4` dodges; `Unblockable` breaks & deals `0.85×` dmg; `180`-st fake-wall shimmer. | Static `4` dodges; no Ken-Trick grace or skill tag granularity | Tag every move `Instinctable`, `BreaksOnStartup`, `BreaksOnGround`, or `Untrickable`. Add **`180ms` Ken-Trick grace** on toggle-ON during `Instinctable` multi-hits; regen `1` dodge / `6.0s` (only while OFF). PvP `Unblockable` break locks Instinct for `4.0s`. |
| **Conqueror (`H`)** | `Lv 50` gate, `65`-st AoE, `3.0s` stagger, `28 + lv * 1.4` dmg, `18s` CD. | Flat dmg falls off massively at Lv 500–1,850; stuns Bosses full `3.0s` | Scale dmg `(45 + level*2.1) * derived.hakiArmorPierce * resMult`. Gate PvP stun by **Aura Ratio** (`attacker.aura >= target.aura * 0.85`). Bosses take `0.35×` stagger (`1.05s`) + `30s` per-boss CC immunity ICD. |
| **Logia Reflex** | `player.lv >= enemy.lv` & `!enemy.hasAutoHaki` → infinite free dodges. | Zero risk vs. mobs; parity break vs. PvP/bosses | **10-charge Logia Bar** (scales to `20` via Haki/Fruit mastery), regen `1 / 1.2s` out of hitstun. Bosses & Haki elites pierce directly; mobs chip `1` charge/hit. |

### 3.6 100% Humanoid Boss & Mob AI Architecture

**`Boss(N-5)` Progression Audit (`src/shared/MobScalingFormula.luau`):**

| Island `N` | `BossAttack(N)` (`24·1.24^(N-1)`) | `BossHp(N)` (`1800·1.28^(N-1)`) | `MobAttack(N)` | `MobHp(N)` (`BossHp / 20`) |
|---:|---:|---:|---:|---:|
| `#1` | 24 | 1,800 | 8 | 90 |
| `#6` | 70 | 6,184 | 24 *(= Boss #1)* | 309 |
| `#10` | 166 | 16,603 | 57 *(= Boss #5)* | 830 |
| `#15` | 488 | 57,044 | 166 *(= Boss #10)* | 2,852 |
| `#20` | 1,430 | 195,980 | 488 *(= Boss #15)* | 9,799 |

*(Note: minor float rounding yields `195,980` vs `196,003` depending on per-step vs. closed-form exponentiation; see [Section 6.4](#64-economy-faucet-vs-sink-math-lv-1---lv-1850).)*

**Target Non-Blocking Behavior Tree / Utility AI (10 Hz tick, zero `task.wait()` blocking inside loop):**

```mermaid
flowchart TD
    Root["Selector (10 Hz, non-blocking timers)"]
    G1["HP <= 0 or Dead -> DeathCleanup + Respawn (18s Boss / 8s Mob)"]
    G2["OutOfLeash (>90st or Y<-2) -> PivotTo home, HP=100%, phase=1, wipe contributors"]
    G3["Staggered / BufferedStun -> HoldPosition + PauseTelegraph"]
    G4["Phase2 (HP <= 50%) -> UnblockableRoarBurst (1.1s), Phase=2, +20% atk, speed x1.12"]
    S1["BreatherWindow (after 2-3 moves) -> 2.2-3.5s low-guard strafe (punish window)"]
    U1["Utility SelectAttack (dist, CD, phase, playerCount)"]
    A1["DashCleave (14-45st, Parryable)"]
    A2["RadialBurst (<=16st, P1 Parryable / P2 Unblockable)"]
    A3["Phase2Barrage (P2, 3x Unblockable rings)"]
    A4["PathwaySignature (1 unique move/boss pathway)"]
    T1["TacticalMove: Strafe @ 10-18st OR PathfindingService Chase"]
    Root --> G1
    Root --> G2
    Root --> G3
    Root --> G4
    Root --> S1
    Root --> U1
    U1 --> A1
    U1 --> A2
    U1 --> A3
    U1 --> A4
    Root --> T1
```

- *Sample PathwaySignature Moves:* **Seer of Fog** (*Blink-Mirror Decoy*), **Ash Nomad** (*Ember-Cone Sweep*), **Forge Savant** (*Steam-Vent Leap Slam*), **Verdant Matron** (*Briar-Snare Ring*), **Ivory Scholar** (*Astrolabe Beam Cross*), **Gilded Miser** (*Coin-Volley Fan*).
- **Multiplayer Boss Scaling & 8% Contribution Credit Gate:**
  - `contributors: { [Player]: { dmg: number, masteryKey: string } }`
  - `scaledMaxHp = baseBossHp * (1 + 0.45 * math.clamp(activeAttackers - 1, 0, 5))` (caps at **`3.25×`** for 6+ players; attack scales `1 + 0.06 * extra`).
  - Award Quest credit, `18` Mastery, and the `35%` Accessory drop roll **only if `playerDmg / totalDmg >= 0.08` (8%)** or killer blow (fixes `EnemyAIServer.luau:193` 1-damage exploit).

### 3.7 `PathfindingService` & `PathfindingLink` Plan Across 6 Island Shapes

Replace raw `humanoid:MoveTo(targetRoot.Position)` (`EnemyAIServer.luau:458,494`) with [`grayzcale/simplepath`](https://github.com/grayzcale/simplepath) or [`elcapykkzxd/NavPathX`](https://github.com/elcapykkzxd/NavPathX) wrapping [`PathfindingService`](https://create.roblox.com/docs/characters/pathfinding):
- Agent params (sized for `1.85×` Boss rigs): `{ AgentRadius = 3.2, AgentHeight = 8.5, AgentCanJump = true, Costs = { Water = math.huge, Hazard = 50, Bridge = 1 } }`.
- Recompute throttle: `0.45s` interval or `Path.Blocked` event.
- **`PathfindingLink` connectors:** Span **SplitGorge** bridges, **ChainedIslets** causeways, and **FloatingArchipelago** floating stairs (`Label = "LeapLink"` → scripted parabolic jump between attachments).
- **[`PathfindingModifier`](https://create.roblox.com/docs/reference/engine/classes/PathfindingModifier) borders:** Place `Label = "OceanEdge"`, `Cost = math.huge` along **CrescentLagoon**, **RingAtoll**, and **JaggedPeninsula** shorelines to prevent cliff/water walk-offs.

---

## 4. Deep Dive 3 — Blender-Free Procedural 3D Modeling, PBR Calibration, 20 Bosses, 21 Zoans, 11 Logias, Haki & 25 Weapons

*Synthesized from verified report `#35` (`deep-models-forms-2`), read-only audit at `586ea56`.*

### 4.1 Blender-Free Procedural 3D Pipeline Comparison

| Approach | Runtime Cost & Device Safety | Geometry Quality & Rigging | Best Fit in First Sea |
|---|---|---|---|
| **A. Multi-part sculptural (`Part`/`WedgePart`/`Cylinder`/`CornerWedgePart` + `WeldConstraint`/`Motor6D`)** | Very low draw overhead when instanced; zero `EditableMesh` memory budget risk; works on **all** published places without Security toggle. | Crisp anime/Victorian hard-surface silhouettes, instant `Material`/`Color`/Haki swaps; organic curves look blocky above ~40 parts. | **Primary runtime standard** for `NpcRigBuilder` (bosses/mobs), weapons, `ZoanRigBuilder` armor/horns/halos, Logia weapon limbs. |
| **B. Runtime [`AssetService:CreateEditableMesh()`](https://create.roblox.com/docs/reference/engine/classes/AssetService/CreateEditableMesh) + `CreateMeshPartAsync()`** ([`sdf-procedural-toolkit`](https://github.com/MrChickenRocket/sdf-procedural-toolkit), [`geometry3luau`](https://github.com/gradientspace/geometry3luau/blob/main/CLAUDE.md)) | Returns `nil` when device memory budget exhausts; requires **Allow Mesh / Image APIs** enabled; collision rebuild requires `CreateMeshPartAsync()` + `ApplyMesh()`. | Smooth organic SDF/Surface-Nets + QEM-simplified meshes (`<= 2,500 tris`/asset) with vertex colors & UVs. | **Studio-only bake / cached prototypes** for organic Zoan skulls, curved tusks, dragon crests, fluted blades — bake once, reuse `Content` IDs. |
| **C. Hybrid Procedural Base + `MaterialVariant` / `SurfaceAppearance` PBR** | Lowest runtime memory + consistent `Future` shading; `MaterialVariant` applies cleanly with zero per-part `SurfaceAppearance` bloat. | High-craft texel response (normal, roughness, metalness) on crisp low-part silhouettes (`20–42` parts/boss, `18–36` parts/Zoan overlay). | **Recommended production tier:** sculpted Luau primitives + `MaterialVariant` library (brushed brass, blued steel, gilded bronze, woven wool, dragonscale, obsidian) + `SurfaceAppearance` only on hero weapons/crowns. |

### 4.2 `Future`-Lighting PBR Calibration & Highlight Policy

*Static `Technology: "Future"` in `default.project.json`; ZERO `Rock`/`Mud` on `BasePart`s; ZERO runtime `Lighting.Technology` writes.*

| Material Class | `Metalness` | Albedo (`Color3` RGB / sRGB) | `Roughness` | Roblox Fallback (`Reflectance` / `Material`) |
|---|---|---|---|---|
| **Dielectric — Skin / Cloth / Leather** | `0.00` | `0.04–0.85` (`10–217`) | `0.78–0.95` | `0.00`, `SmoothPlastic` / `Fabric` |
| **Dielectric — Bone / Ivory / Marble** | `0.00` | `0.62–0.85` (`158–217`) | `0.65–0.82` | `0.00–0.05`, `SmoothPlastic` / `Marble` |
| **Dielectric — Obsidian / Dark Slate** | `0.00` | `0.04–0.16` (`10–41`) | `0.55–0.78` | `0.05–0.12`, `Slate` / `Basalt` |
| **Conductor — Wrought Iron / Gunmetal** | `0.85–0.92` | `0.28–0.52` (`72–133`) | `0.28–0.35` | `0.20–0.25`, `Metal` |
| **Conductor — Folded Steel / Chrome** | `0.92–0.98` | `0.70–0.88` (`179–224`) | `0.18–0.26` | `0.28–0.35`, `Metal` |
| **Conductor — Brass / Aged Gold** | `0.92–1.00` | `0.78–0.95` gold tint | `0.18–0.28` | `0.25–0.35`, `Metal` |
| **Emissive Accent (Eye Visors / Runes / Core)** | N/A | Saturated accent | N/A | `Neon` (`Transparency = 0.0–0.38`, sparse trim only) |

**Single-`Highlight` Per-Character Policy (Client Cap `<= 24` Visible):**
Roblox's [Nov 2025 Highlight expansion](https://devforum.roblox.com/t/lights-camera-more-highlights/4061534) raised the DataModel cap to `255`, but mobile/OpenGL ES fill-rate remains severe. At `586ea56`, a single transformed Stage-5 Buso player stacks **3 `Highlight`s** (`TarosHakiHighlight` in `PlayerDataService.updateVisuals()` + `TarosBusoStage5Rim` in `ZoanRigBuilder.applyBusoCoating()` + `ZoanHighlight`), blowing the 24-screen cap in an 8-player brawl. Consolidate to **1 priority `Highlight` per character**, culled `> 110` st:
- Priority order: `local player Buso/Zoan` > `active boss` > `nearby Duel/PvP players` > `mob rims`.
- Pool split: `<= 12` players/bosses, `<= 8` nearest `FakeWall`s, `<= 4` transient hit flashes (`<= 24` total).

### 4.3 All 20 Iconic 100% Humanoid Boss Visual Matrix

*Part budget target: **`26–42` parts/boss** (R6 base 7 + armor/gorget/tassets/pauldrons 10 + 3-strip coat 6 + headgear 3–13 + weapon 5–7 + ground rune 1). `586ea56` gaps: `pickArchetype()` hashes `cfg.name` (no guaranteed unique gear), coat/weapon/halo use rigid `WeldConstraint` instead of `Motor6D`, and `setBossPhase2Visuals()` only recolors eyes/visor/rune.*

| # | Boss Name (`Islands.luau`) | Pathway | Archetype | Headgear | Coat | Oversized Weapon (`ws`) | Phase 2 Visual Shift (`<= 50%` HP) |
|---:|---|---|---|---|---|---|---|
| 1 | Gray Fog Diviner | Seer of Fog | `Magister` | `Hood` + monocle rim | `Trenchcoat` | `Staff` (`1.75×`, lantern orb) | Eyes `#FF2838`, fog-gray rune expands `1.2×`, lantern flickers |
| 2 | Cinder Gale Raider | Ash Nomad | `Duelist` | `ConicalHat` | `SplitCape` | `Katana` (`1.85×`, ember fuller) | Blade fuller flares `#FF5522`, cape hems glow ash-orange |
| 3 | Foundry Savant Overseer | Forge Savant | `Sentinel` | `VisorHelm` (brass crest) | `AdmiralCoat` | `Halberd` (`1.95×`, boiler axe) | Pauldron neon trims pulse amber, steam trail thickens |
| 4 | Briar Matron | Verdant Matron | `Magister` | `Halo` (thorn segments) | `Mantle` | `Scepter` (`1.75×`, emerald orb) | Thorn halo tilts `+25°` & spins `2×`, emerald→crimson rune |
| 5 | Grand Astrolabe Magister | Ivory Scholar | `Magister` | `Halo` (twin brass rings) | `Mantle` | `Staff` (`1.85×`, astrolabe head) | Dual halos counter-rotate, eyes `#FF2838` |
| 6 | Auric Buccaneer Baron | Gilded Miser | `Monarch` | `Tricorne` (gold band) | `AdmiralCoat` | `TwinBlade` (`1.80×`, gilded cutlass pair) | Gold trim shifts molten crimson-gold, coin trail spawns |
| 7 | Fata Morgana Queen | Mirage Dancer | `Duelist` | `Crown` (slender desert spikes) | `SplitCape` | `TwinBlade` (`1.85×`, curved sabers) | Semi-transparent mirage afterimage trail, `#FF2838` eyes |
| 8 | High Disciplinary Paladin | Law Arbiter | `Sentinel` | `VisorHelm` (tall plume) | `AdmiralCoat` | `Greatsword` (`2.00×`, balance guard) | Gorget & chest emblem strobe judgment gold→red |
| 9 | Iron-Rose Flagellant | Thorn Penitent | `Colossus` | `Hood` (spiked iron rim) | `Trenchcoat` | `Halberd` (`2.10×`, rose-hook blade) | Crimson petal trail + pauldron edge glow intensifies |
| 10 | Quicksilver Conductor | Fate Spinner | `Duelist` | `Tricorne` (silver band) | `SplitCape` | `Scepter` (`1.80×`, baton-lance) | Silver fuller shifts mercury-white + double trail ribbon |
| 11 | Constellation Sage | Arcane Hermit | `Magister` | `ConicalHat` (star rim) | `Mantle` | `Staff` (`1.90×`, cyan star orb) | Halo segments pulse cyan→magenta, rune disc rotates |
| 12 | Leodero Storm Prelate | Tempest Sovereign | `Sentinel` | `Crown` (lightning spikes) | `AdmiralCoat` | `Halberd` (`2.05×`, storm trident) | Weapon tip arcs electric blue→red, visor `#FF2838` |
| 13 | Iron-Blooded War Marshal | War Marshal | `Colossus` | `VisorHelm` (horned crest) | `AdmiralCoat` | `Greatsword` (`2.20×`, caldera slab) | Basalt armor cracks emit orange-red fuller glow |
| 14 | Lucid Glacier Architect | Waking Dreamer | `Magister` | `Halo` (prism ice ring) | `Mantle` | `Scepter` (`1.80×`, frost crystal) | Halo doubles brightness, frost rune turns pale crimson |
| 15 | Scarlet Moon Sovereign | Crimson Lunar | `Monarch` | `Crown` (crescent spikes) | `SplitCape` | `Katana` (`2.00×`, blood odachi) | Full blood-red outline + crescent trail widens |
| 16 | Horizon Planeswalker | Rift Walker | `Duelist` | `Hood` (rift visor slit) | `SplitCape` | `TwinBlade` (`1.90×`, teal rift blades) | Teal blades fracture into neon edge trails, `#FF2838` visor |
| 17 | Grand Contract Warden | Soul Broker | `Colossus` | `Tricorne` (iron warden band) | `Trenchcoat` | `Halberd` (`2.10×`, executioner glaive) | Chain-gold tasset trim flares teal→red, rune widens |
| 18 | Silver-Dusk Giant King | Dusk Colossus | `Colossus` | `Crown` (heavy forged band) | `AdmiralCoat` | `Greatsword` (`2.20×`, twin-fuller slab) | Dusk orange armor trim erupts bright crimson-gold |
| 19 | True Umbral Monarch | Shadow Sovereign | `Monarch` | `VisorHelm` + `Halo` | `Mantle` | `Greatsword` (`2.15×`, void claymore) | Void purple silhouette deepens, outline spikes `#E0AAFF` |
| 20 | Chronos & Star Magistrate | Star Magistrate | `Monarch` | `Crown` + dual tilted `Halo` | `AdmiralCoat` | `Scepter` (`2.10×`, clockwork star) | Counter-rotating gold/violet halos accelerate `3×`, `#FF2838` eyes |

### 4.4 All 21 Core Zoan Hybrid & Full Beast Articulation Matrix

*`586ea56` gaps: Only `8` of `21` Zoans have `ZOAN_PROFILES`, only `7` have bespoke silhouettes, all overlay parts use static `WeldConstraint`, and `PlayerDataService.luau:506` omits `form` (`"Hybrid"` vs `"FullBeast"`). Part budget: **`18–36` overlay parts/Zoan**.*

- **Hitbox Desync Fix:** Lock authoritative server hurtbox to a capped capsule (`max radius <= 6.5` st, `height <= 14` st) centered on `HumanoidRootPart`; set `CanCollide = false` on all overlay parts (prevents `3.2×` `buddha` wall-clipping / giant hurtbox exploits).
- **Secondary Motion & Foot-Planting:** Client-only [`SmartBone-2`](https://github.com/smartbone-org/SmartBone-2) (`< 95` st, frustum-culled, Parallel Luau) on tails/ears/manes/whiskers; native `IKControl` (R15) or [`Rbx-CCDIK`](https://github.com/datlass) (R6) downward-raycast foot planting on massive forms (`scale >= 1.6`).
- **FuryMeter Pacing:** Hybrid toggles at `>= 20%` Fury (`1.2/s` drain). Full Beast requires `100%` Fury (M1 `+4`, Skill `+9`, Parry `+12`), drains `3.5–5.0/s` (Mythicals slightly slower), auto-reverts to Base at `0%` with clean scale + `OrigColor` restore.

*(Core Zoans: 10 Common/Uncommon + 2 Rare + 9 Legendary/Mythical = **21**; plus 2 locked Second-Sea previews: `#107 leviathan_zoan_preview`, `#108 kitsune_preview`.)*

| # | Fruit ID (Tier / Style) | Hybrid / Beast Scale | Bespoke Hybrid Silhouette | Bespoke Full Beast Addition | Key `Motor6D` Articulation |
|---:|---|---|---|---|---|
| 1 | `rabbit` (C / Paw) | `1.08 / 1.45` | Long swept ears, cheek tufts, fluffy tail puff | Hunched haunches, oversized hind spring legs | `EarL`, `EarR`, `TailPuff` (SmartBone-2) |
| 2 | `lion` (U / Claw) | `1.18 / 1.65` | 8-wedge radial mane, tufted tail | Broader shoulder chest wedge, heavier jaw visor | `Jaw`, `TailBase->Tip`, `ManeRing` |
| 3 | `falcon` (U / Claw, Fly `152`) | `1.14 / 1.60` | Swept brow beak visor, 2-seg primary wings | 4-seg feathered wingspan (`5.6`), tail fan | `WingL1->L2`, `WingR1->R2`, `TailFan` |
| 4 | `mole` (U / Claw) | `1.12 / 1.55` | Broad spade-claw gauntlets, nose-drill wedge | Squat armored back ridge, oversized digger mitts | `ClawMountL/R`, `Snout` |
| 5 | `turtle` (U / Paw) | `1.20 / 1.75` | Hexagonal domed back carapace, arm scutes | Full domed shell + tucked rim skirt (+DR) | `ShellMount` (rigid), `TailStub` |
| 6 | `axolotl` (U / Paw) | `1.10 / 1.48` | 6 radial feathered neon gill-fronds on head | Translucent dorsal crest fin + long paddle tail | `GillL/R[1..3]` (SmartBone-2), `TailBase->Tip` |
| 7 | `bison` (U / Paw) | `1.25 / 2.00` | Shoulder hump, curved side horns, shaggy chest | Massive hunched front hump + hooves | `HeadNeck`, `HornL/R` (rigid), `TailTuft` |
| 8 | `giraffe` (U / Paw) | `1.24 / 2.15` | Tall neck collar + ossicone horns + patterned chest | Extended 2-seg articulated neck, long leg greaves | `Neck1->Neck2`, `TailBase->Tip` |
| 9 | `rhino` (U / Paw) | `1.26 / 2.05` | Dual nasal horn wedges, thick shoulder armor | Plated flank slabs, oversized front ram horn | `HeadTilt`, `TailStub` |
| 10 | `elephant` (U / Paw) | `1.32 / 2.25` | 2-seg trunk, flared ear slabs, curved ivory tusks | Columnar leg wraps, 3-seg trunk, wide fan ears | `Trunk1->2->3`, `EarFlapL/R` |
| 11 | `serpent` (R / Claw) | `1.16 / 1.80` | Hooded cobra collar + twin fang visor | Elongated 4-seg serpentine lower tail coil | `Coil1->2->3->4`, `Jaw`, `HoodFlare` |
| 12 | `hatching` (R / Claw) | `1.15 / 1.70` | Cracked golden shell pauldrons, sharp crest beak | Gilded plume crown + jagged wing-bud blades | `CrestPlume`, `WingBudL/R`, `TailFeather` |
| 13 | `human` (L / Paw) | `1.22 / 2.15` | Enlightened muscular plate overlay + aura sash | Towering Monster-Point silhouette, spiked antlers | `AntlerL/R` (rigid), `SashStrip` (SmartBone-2) |
| 14 | `buddha` (L / Paw) | `1.65 / 3.20` | Metallic gold skin/chest + floating 10-seg halo | Massive golden statue frame + 3-ring shockwave halo | `HaloPivot` (spin), `IKControl` feet, **capped server hitbox** |
| 15 | `phoenix` (L / Claw, Fly `188`) | `1.15 / 1.90` | Blue-flame crest plume, 2-seg neon wings | 4-seg ember wingspan (`6.0`), triple tail plumes | `WingL1->L2`, `WingR1->R2`, `TailPlume[1..3]` |
| 16 | `allosaurus` (L / Claw) | `1.22 / 2.10` | Horned brow crest, steel jaw visor, dorsal ridges | Heavy counter-balance 3-seg tail, jagged back spines | `Jaw`, `Tail1->2->3`, `Spine[1..4]` |
| 17 | `pteranodon` (L / Claw, Fly `178`) | `1.18 / 1.95` | Long rear cranial crest, beak visor, leather wings | Swept 4-seg aerodynamic wingspan (`6.2`) | `WingL1->L2`, `WingR1->R2`, `HeadCrest` |
| 18 | `brachiosaurus` (L / Paw) | `1.34 / 2.65` | Elevated shoulder mantle + domed head crest | 3-seg towering neck + pillar legs + long counter-tail | `Neck1->2->3`, `Tail1->2->3`, `IKControl` feet |
| 19 | `mammoth` (M / Paw) | `1.30 / 2.35` | Shaggy brown mantle, 2-seg trunk, ivory tusks | Massive curved dual-sweep tusks, 3-seg trunk, flank coat | `Trunk1->2->3`, `EarL/R`, `IKControl` feet |
| 20 | `leopard` (M / Claw) | `1.18 / 1.55` | Sleek spotted armor pads, swept ears, long whip tail | Athletic predator crouch stance, oversized claw gauntlets | `Tail1->2->3`, `EarL/R`, `Jaw` |
| 21 | `azure_dragon` (M / Claw, Fly `185`) | `1.25 / 2.60` | Antler horns, neon dorsal spikes, dragon whiskers | Serpentine 4-seg cloud-trailing tail, wide flame wings | `WhiskerL/R` (SmartBone-2), `WingL/R`, `Tail1->4` |

### 4.5 11 Core Logia Limbs, Busoshoku Stages 1–5 & Pathway Auras

- **11 Core Logia Elemental Weapon Limbs (`ZoanRigBuilder.applyLogiaWeaponLimb`):**
  - `LogiaSword` (4): `ice`, `snow`, `light`, `gas` — core `Neon` blade + translucent sheath + wedge tip (`0.16–0.28` thick).
  - `LogiaSpear` (4): `smoke`, `sand`, `lightning`, `woods` — `6.2`-st `Neon` shaft + `1.65`-st wedge tip.
  - `LogiaBigFist` (3): `fire`, `dark`, `magma` — `2.1`-st `Neon` spheres on both hands + wrist cylinder ring + `ParticleEmitter` (`Rate = 8`).
  - *(+1 locked preview: `void_monarch_preview`, `LogiaBigFist`.)*
  - **Fix:** Allow Buso coating to darken `TarosLogiaWeaponLimb` outer shell to `#161220` + aura outline while keeping the glowing inner core.
- **Busoshoku Stages 1–5 (`getBusoLimbNames`):** `1` Hands → `2` Forearms/Upper Arms/Lower Legs/Feet → `3` Upper Legs → `4` Torso → `5` Head + single priority rim `Highlight`. Fix `savedBusoParts` restoration for `Accessory` handles, `MeshPart` `TextureID`, and Zoan overlays when `clearTransformation()` runs before `applyBusoCoating(0)`.
- **Pathway Seq 4 Demigod & Seq 1 Arch-Sequence Auras (`applyPathwayAura`):**
  - Seq 4: `1` tilted 12-seg `Neon` ring (`r = 1.95`) + `ParticleEmitter` (`Rate = 6`).
  - Seq 1: `3` nested tilted rings (`r = 1.65, 2.35, 3.05`) + shoulder `Trail` ribbons + `PointLight(Brightness = 0.9, Range = 14)`.
  - **Camera Sightline Fix:** Offset halo pivots `+0.65` st Y and `+1.15–1.55` st Z behind `UpperTorso`; clamp outer rings (`rIdx >= 2`) to `Transparency >= 0.35`, fading toward `0.85` when camera distance `< 6.5` st.

### 4.6 25 Weapons & Procedural `Motor6D` Animation Curves

- **Catalog Breakdown (`src/shared/WeaponsCatalog.luau`):** `19` Swords/Melee (`9` originals + `10` seller blades/polearms/gauntlets) + `5` Guns (`flintlock`, `musket`, `tingen_revolver`, `harbor_blunderbuss`, `astral_rifle`) + `1` `TingenHarborGrapple` (`100 V|`) = **`25` total**.
- **Missing Gun Model Branch (`src/server/PlayerDataService.luau`):** `attachSlot3Model()` currently falls through to the generic Sword branch, rendering all 5 guns as blades! Add a dedicated `category == "Gun"` branch: wooden stock `Part`, iron/brass barrel `Cylinder`, trigger guard, flared cone (`harbor_blunderbuss`), glowing crystal chamber (`astral_rifle`).
- **Blender-Free Procedural `Motor6D.Transform` Animation Curves** (`PreSimulation` client-driven, [`ProceduralAnimator`](https://github.com/RAMPAGELLC/ProceduralAnimator)-style wave/burst tweens, zero uploaded asset dependencies):
  - **M1 5–6 Hit Combos:** `RightShoulder` + `Waist` yaw twist + `RightWrist` roll + `WeaponGrip` flip (`0.10s` windup / `0.08s` active / `0.18s` recovery).
  - **Parry (`R`):** Cross-guard raise + torso lean (`-18°`), `0.24s` active hold + snap recoil on clash.
  - **Guns:** Two-hand aim (`IKControl` off-hand support on rifles), vertical recoil kick on `RightShoulder` (`+14°` decaying over `0.14s`), bolt/hammer spin on `Motor6D`.
  - **Skills (`Z/X/C/V/G`):** Full-body anticipation (`0.15–0.28s`) layered with weapon/halo sub-part sweeps.

---

## 5. Deep Dive 4 — 108+5 Devil Fruits, 10-Archetype Skill Engine, 30 Pathways, Duo Graph, Acting Method, 10-Stat TTK & V1–V3 Lineages

*Synthesized from verified report `#31` (`deep-fruits-pathways`), read-only audit at `586ea56`.*

### 5.1 108 Playable + 5 Second-Sea Preview Devil Fruits

**Verified Roster (`113` total, 0 duplicate IDs/nums, 0 broken refs):**
- **Playable (`108`):** `76 Paramecia` · `21 Zoan` · `11 Logia` | **Mobility:** `78 None` · `22 Flight` · `5 WaterWalk` · `3 DomainTeleport` | **M1 Styles:** `76 Martial` · `11 ZoanPaw` · `10 ZoanClaw` · `4 LogiaSpear` · `4 LogiaSword` · `3 LogiaBigFist` | **Combo Hits:** `61 × 5-hit`, `47 × 6-hit`.
- **Second-Sea Previews (`5`, all Mythical):** `#97 chronos_fruit_preview` (`8.5M V|`), `#99 celestial_preview` (`8.8M V|`, flight `195`), `#107 leviathan_zoan_preview` (`9.2M V|`, water-walk), `#108 kitsune_preview` (`9.6M V|`, water-walk), `#109 void_monarch_preview` (`10.0M V|`, flight `190`). *(Update stale `"112"` headers in `DevilFruitRegistry.luau:2` and `DevilFruitTypes.luau:2`.)*

| Rarity | Count | Gacha % | M1 Bonus | Verit Range (`V\|`) | Robux (`R$`) |
|---|---:|---:|---:|---:|---:|
| **Common** | 18 | 55.3% | `+0.35` | `5,000 – 45,000` | `50 – 150` |
| **Uncommon** | 26 | 27.0% | `+0.45` | `65,000 – 240,000` | `200 – 550` |
| **Rare** | 30 | 14.0% | `+0.60` | `280,000 – 920,000` | `650 – 1,350` |
| **Legendary** | 22 | 3.2% | `+0.75` | `1,000,000 – 2,400,000` | `1,500 – 2,250` |
| **Mythical** | 12 | 0.5% | `+0.90` | `5,000,000 – 10,000,000` | `2,500 – 5,000` |

### 5.2 Mobility Curves, 10-Archetype `SkillBehaviorType` Engine & Balance

- **Top Flyers (`22` playable):** `#71 light` (`210`) > `#68 lightning` (`198`) > `#16 phoenix` (`188`) > `#17 azure_dragon` (`185`) > `#3 pteranodon` (`178`) > `#110 soul` (`174`) … `#19 chop` (`115`).
- **Low-HP Flight Speed Scaling (anti-flee PvP balance):**
  $$\text{effSpeed} = \text{flightSpeed} \cdot \left(0.65 + 0.35 \cdot \text{clamp}\left(\frac{\text{hp}}{\text{maxHp}}, 0, 1\right)\right)$$
  *(e.g., `light` scales `210 -> 136.5` st/s near `0%` HP).*
- **Water-Walkers (`5` playable):** `#69 ice`, `#70 dark`, `#73 snow`, `#72 magma`, `#100 ocean`.
- **Domain Teleports (`3` playable):** `#96 mirror` (`130` st, 2-step target hop w/ `0.15s` glass flash), `#32 door` (`130` st, Quantum Leap portal, `3.5s` pocket CD), `#40 scalpel` (`260` st, `ROOM` dome Chain-Shambles). *Guardrail:* Cannot cross Safe Zone barriers or escape `15s` combat tag into a Safe Zone.

**Data-Driven 10-Archetype Skill Engine (replaces 648 bespoke scripts & fixes hardcoded `Main.server.luau:457-525`):**  
Extend `DevilFruitDef` with `skillSpecs: { [key]: { behavior, energy, cd, dmgMult, range, radius, duration?, windup?, guardBreak?, vfxPreset } }`:

| # | `SkillBehaviorType` | Default Slot | Runtime Mechanism |
|---:|---|---|---|
| 1 | `Projectile` | `Z` | `FastCast2` ray/arc bolt with muzzle ring & tapered trail |
| 2 | `PiercingBeam` | `C` | Continuous cylinder/raycast sweep + `Lightning-Beams` arc |
| 3 | `LinearDash` | `X` | `LinearVelocity` gap-close + hit corridor + pooled afterimages |
| 4 | `GrabSlam` | `V` | `0.35s` weld-lock → downward impulse + radial crack AoE |
| 5 | `ZoneDomain` | `F` / `C` | Persistent cylindrical/sphere domain ticking slow/DoT/`ROOM` tag |
| 6 | `SureHitTeleport` | `Door`/`Mirror`/`Scalpel` | Range-clamped LoS/domain blink + delayed cut |
| 7 | `ToggleTransform` | `V` | Zoan `Base -> Hybrid -> FullBeast` gated by Fury (`20%` / `100%`) |
| 8 | `FlightChannel` | `F` (Flyers) | Sustained air velocity scaled by Low-HP curve |
| 9 | `CounterShield` | Utility | `0.5s–0.9s` stance reflecting partial hit + stagger (`Slip`/`Barrier`/`Calm`) |
| 10 | `GiantFinisher` | `G` | `0.6s` windup, radial `Shatterbox` voxel crater + knockback |

- **Common/Uncommon Viability:** Current Mythical/Common M1 ratio is `1.90 / 1.35 = 1.41×`. Balance by giving Common/Uncommon fruits **`0.85×` cooldowns**, **`0.80×` Energy costs**, and **`Standard` mastery unlocks** (`G` at `110` vs. `Apex` `120`).
- **Strict 1-Fruit Exclusivity (`LoadoutExclusivityService.luau`):** `#70 dark` strictly = `1` active fruit; `COMBAT_TAG_DURATION_SEC = 15`, `PERM_SWAP_COOLDOWN_SEC = 10`; Mastery Archive retains `"fruit:" .. fruitId` across swaps/erases.

### 5.3 All 30 Pathways (`Seq 9 -> Seq 1`), `duoPathways` Graph Audit & Acting Method

- **Verified Completeness:** `30/30` Pathways have full `Seq 9 -> Seq 1` ladders (`+50` Mastery/step; `Seq 4` Demigod Ritual gated on `demigodUnlocked` + `Tarots`). `0` broken `duoPathways` IDs, `0` self-loops, `0` broken `synergyFruits` IDs, `0` preview-only `synergyFruits` (`6–10` fruits/Pathway).
- **`duoPathways` Directed Graph Audit (`60` directed edges):**
  - **`20` Symmetric Bidirectional Pairs** (`40` edges) — both mutual allies get self-only `+4%` within `180` st.
  - **`20` One-Way Asymmetric Edges** — only the listing side receives `+4%`.
  - **Out-degree:** `seer_of_fog = 3`, `arcane_hermit = 1`, all other `28 = 2`.
  - **In-degree = `0` (`2` unreciprocated Pathways):** **`tempest_sovereign`** and **`abyssal_maw`** can *receive* `+4%` from their targets but **never grant `+4%` to any ally**.
  - **In-degree = `1` (`8` Pathways):** `seer_of_fog`, `solar_herald`, `penitent_shade`, `arcane_hermit`, `verdant_matron`, `bound_wraith`, `law_arbiter`, `ash_nomad`.
  - **In-degree = `4` Hubs (`4` Pathways):** `nocturne_veil`, `dusk_colossus`, `waking_dreamer`, `star_magistrate`.
  - *Fix:* Symmetrize the `20` one-way edges (or add reciprocal targets for `tempest_sovereign` & `abyssal_maw`) while preserving **strictly self-only evaluation** in `AllyService.hasSelfOnlyDuoResonance` (zero outgoing party aura sharing).
- **LOTM-Inspired Acting Method Micro-Goals ([ref](https://rpg-game.blog/sequence-9-seer-powers-in-lord-of-mysteries/)):** Give each Sequence 1 passive in-world **Acting Principle** (e.g., *Seer Seq 9:* trigger 3 Parry/Dodge counters before hitting back; *Chronos Weaver Seq 9:* land 5 skills within `1.5s` of CD reset; *Rift Walker Seq 9:* close `50+` st via Dash/Flash-Step before M1; *Solar Herald Seq 8:* land 3 Power Bombs vs. night/shadow targets). Completion awards **`+10` Bonus Pathway Mastery** (`+20%` of a Sequence step) with silver chime + floating `"DIGESTION +10"` tag — zero grind menus, zero extra currency.

### 5.4 10-Stat Allocation & `Lv 1,850` TTK Blowup Audit

Python-verified against `StatConfig.luau` + `Main.server.luau:372-374,517`. At `Lv 1,850`: `(1850 - 1) * 9 = 16,641` allocatable points (`~6.66` maxed stats at `STAT_CAP = 2,500`; `statMult = 1 + 2499 * 0.012 = 30.99×`; `maxHP = 100 + 2499 * 5 = 12,595` HP).

| Archetype (`16,641` pts exact) | maxHP / maxEN | Main `statMult` | M1 norm / crit / PB | `G` Skill (`586ea56`) | 5-Hit Combo (Time) | Raw TTK vs `12,595` HP (Buso 15% DR) | w/ `Seq 1` (`1.5×`) × `Acc` (`1.24×`) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **1. Pure Fruit Glass Cannon** | `5,095 / 8,310` | `30.99×` | `2,897 / 5,214 / 8,082` | `7,970` | `22,914` (`1.43s`) | **`0.92s` (`0.65` combos)** | **PB `15,033` / G `14,824` (1-SHOT)** |
| **2. Hybrid Sword+Pathway** | `12,595 / 7,595` | `30.99×` | `2,633 / 4,266 / 6,612` | `7,970` | `18,648` (`1.41s`) | **`1.12s` (`0.79` combos)** | **PB `12,299` / G `14,824` (1-SHOT)** |
| **3. Tanky Buddha/Colossus** | `12,595 / 12,595` | `30.99×` | `2,897 / 4,562 / 7,071` | `7,970` | `19,991` (`1.53s`) | **`1.13s` (`0.74` combos)** | **PB `13,153` / G `14,824` (1-SHOT)** |
| **4. Crit-Haste Sniper Gunner** | `7,595 / 8,340` | `30.99×`* | `2,495 / 4,491 / 6,961` | `7,970` | `19,734` (`1.36s`) | **`1.02s` (`0.75` combos)** | **PB `12,947` / G `14,824` (1-SHOT)** |

*\*Intended `gunMult`; currently uses `swordMult` due to P0 Gun bug.*

**Recommended Fix (modeled on [Deepwoken Modifier Cap](https://deepwoken.fandom.com/wiki/Talents) & [Blox Fruits PvP Scaling](https://blox-fruits.fandom.com/wiki/Stats)):**
1. Replace unbounded multiplicative stacking with a **capped additive bonus bucket**:
   $$\text{dmg} = \text{baseDmg} \cdot \text{statMult} \cdot \bigl(1 + \min(0.85,\, b_{\text{haki}} + b_{\text{dualTag}} + b_{\text{duoSelf}} + b_{\text{seq}} + b_{\text{acc}} + b_{\text{passive}})\bigr) \cdot \text{critMult}$$
2. Raise `Defense` HP scaling from `+5 HP/pt` → **`+12 HP/pt`** (`30,088` max HP) **OR** apply **`0.38×` PvP damage damping** on player-vs-player hits → lands endgame TTK squarely in **`4.0s–6.5s`** (2–4 skill rotations).

### 5.5 Boss Accessories, 8 Rollable Passives & V1–V3 Lineages

- **Boss Accessories:** `6` currently defined (`#1, #2, #3, #6, #12, #20`). Add **`4–6` mid-game bridge drops** (`15%–25%` drop on `#5, #8, #10, #15, #18`; `3%–5%` pity/chase on Mythical `sefirah_crown` at `#20`).
- **8 Rollable Passives (`100 Tarots`):** `last_stand`, `swift`, `reflect_strike`, `nocturne`, `last_breath`, `tempest`, `stylish_heal`, `blasting`. **P1 Bug:** `last_stand` (`+28% dmgBonus`) applies unconditionally at 100% HP (`Main.server.luau:227,374,517`).
- **Unwired Runtime Modifiers (`P1`):** Wire `PathwayRegistry.getSequencePassiveMult`, `derived.pathwayM1Potency`, `derived.hakiArmorPierce`, `derived.knockbackResist`, `derived.debuffDurationMult`, Accessory `hpBonus`/`energyBonus`/`speedBonus`/`damageBonus`, and Lineage `speedMult`/`extraAirJumps`/`regenMult` (`PlayerDataService.luau:529-563`, `Main.server.luau:336-525`). Also fix `LoadoutExclusivityService.luau:104` to call `PathwayRegistry.getSequenceFromMastery` instead of bypassing `demigodUnlocked`.
- **V1 → V2 → V3 Lineages (`mortal_vanguard`, `tideborn`, `galekin`, `seraphic` — preserves player avatar, zero raids/creatures):**
  - **V1:** Default spawn lineage (rerollable with `Tarots`).
  - **V2 (`Lv 300+`):** Pay `50,000 V|` + defeat 3 named Island `#6–#10` bosses.
  - **V3 (`Lv 850+` Full Moon):** Activate during Full Moon (`PhenomenaClockService`) — `mortal_vanguard` (1 Player-Parity Boss without dying), `tideborn` (sail/swim `800` st in Sea Danger `2+`), `galekin` (chain `5` Flash-Step/Air-Walk combos), `seraphic` (stay `> 75%` HP / revive-heal during Full Moon boss).

---

## 6. Deep Dive 5 — Mobile Thumb-Zone Ergonomics, VFX/Audio Budgets, Economy Faucet/Sink Math & Anti-Dupe Security

*Synthesized from verified report `#32` (`deep-ui-vfx-econ`), read-only audit at `586ea56`.*

### 6.1 `844×390` Mobile Thumb-Zone & Desktop HUD Ergonomics

```text
+------------------------------------------------------------------------------+
| [TopbarPlus: V| | Tarots | Aura | Menu | Quest]       [J Buso][K Inst 4/4]   | y: 0..88
|                                                                              |
|                                                       [Skill 2x3 Grid: Z-G]  | y: 96..212
|                                                       (84x34px pills, >=18px |
|                                                        clear of thumb arc)   |
|                                                                              |
| +---------------+      [HP/EN/XP/Mast >= x+58px]      (   Thumb Arc r=108  ) | y: 196..390
| | Dynamic       |      <>Lv [1][2][3][4] (<=420px)    ( Jump58 R54 Q50 T48 ) |
| | Thumbstick    |       (Desktop max: 540px)          ( Sprint46 Zoan48 SL ) |
| | x: 0..176     |                                     (     x: 632..844    ) |
| +---------------+                                                            |
+------------------------------------------------------------------------------+
```

- **Bottom-Left Thumb Zone (`x: 0..176`, `y: 214..390`):** Clear for Roblox dynamic thumbstick on `TouchEnabled` screens.
- **Bottom-Center (`AnchorPoint 0.5,1`, `Pos (0.5,0,1,-8)`, max `420px` mobile / `540px` desktop):**
  - 4-Slot Isolated Hotbar (`[1] Melee`, `[2] 1 Fruit`, `[3] Weapon / 100 V| Grapple`, `[4] 1 Pathway`, NO Slot 5): `52px` tall mobile (`44dp+`), `62px` desktop.
  - Stacked bars (`gap 3px`, `x >= 58px` to clear rotated Diamond Level Badge diagonal `51–59px`): Green HP (`20px`), Single Blue Energy (`20px`), Purple XP (`13px`), Gold Mastery (`13px`).
  - Diamond Level Badge: `36×36` mobile / `42×42` desktop rotated `45°` (unrotated text inside).
- **Mid-Right Contextual Skill Stack (`y: 96..212`, `x: 1, -184px`):** Compact `2×3` pill grid (`84×34px`), **`>= 18px` clearance** above thumb arc. Bind `InputBegan`/`InputEnded` for **tap-hold charging (`0.0s–1.2s`)**. During `1.75s` `BufferedStun`, highlight queued pill with solid `#00E5FF` border (`ApplyStrokeMode.Border`) + `[COUNTER QUEUED]`.
- **Bottom-Right Thumb Arc (`x: 632..844`, `y: 196..390`, `r = 108px` @ `(1,-52,1,-52)`):** `Jump/Geppo (58)`, `Parry [R] (54)`, `Dash [Q] (50)`, `Flash-Step [T] (48)`, `Zoan Form (48, conditional)`, `Sprint (46)`, `Shift-Lock Green Crosshair (46 → 22px #44FF76 ring)`.
- **Top-Right Haki Pills (`y: 44..88`):** `[J] Buso (98×28)` + `[K] Instinct 4/4 (112×28)`. Top-left compact [`TopbarPlus`](https://github.com/1ForeverHD/TopbarPlus) cluster.

### 6.2 `HudAndMenus.luau` Line Defects, Modal Upgrades & `TextChatService` Titles

**Exact Defects at `586ea56`:**
1. `L1816` vs `L1823`: `skillStackFrame` (`y=144, h=240` → `384px`) overlaps `mobileCluster` (`y=194`) by **`190px`**.
2. `L1685` vs `L1823`: `bottomCenter` (`0.72*844=607` clamped to `540px`, `x: 152..692`) overlaps `mobileCluster` (`x: 648..844`) by **`44px`** and crowds the thumbstick.
3. `L1541,1646`: `leftCol` (`y=128`) + `questCard` (`y=278, h=48`) puts bottom at **`454px`** — clipped **`64px`** below `390px` phones.
4. `L1712-1720` vs `L1706-1709`: `42×42` rotated diamond extends to `57.7px` while `hpFill`/`xpFill` begin at `36px` (`MinSize`) — **`21px` overlap**.
5. `L1271,1844-1881`: Missing `Jump/Geppo` and `Shift-Lock Crosshair` buttons; `MouseButton1Click` only (no tap-hold charge, no `[COUNTER QUEUED]` flash).
6. `L1701,556`: Keep `[DUAL-TAG RESONANCE +5%]` and `SELF-ONLY +4% DUO RESONANCE` visually distinct so self-only `+4%` never reads as a party buff.

**Modal Upgrades & Craft:**
- **JourneyMap (`L488-548`):** Upgrade flat `ScrollingFrame` list → pan/zoom `ViewportCanvas` nautical chart plotting all 21 islands in XZ space, Danger tier rings, live ship arrow, pulsing Phenomenon pins (`secondsRemainingInDay`), confirm-before-sail dialog.
- **Safe-Zone Trading Table (`L745-921`):** Add incoming Invite/Accept screen + two-stage lock (`Ready -> 3s Locked Countdown`).
- **Locked Second-Sea Preview (`L1041-1055`):** Add lock icon + `Unlocks in Second Sea` sub-header.
- **Typography & WCAG AA:** `GothamBlack`/`GothamBold`, matte `#10121A` ink surface + `#E0AE30` brass accent (`#E8ECF4` on `#161822` ≈ **`13.5:1`** contrast), `TextStrokeTransparency = 1` on boxed surfaces, zero glowing text.
- **`TextChatService` Titles (`ChatAndOverheadTitleController.luau` + `TitleRegistry.luau`):** **`107` total titles** (`105` non-admin `#001–#105` + `2` admin `#A01–#A02`), **`46` animated `UIGradient` shimmer titles**. Parenting `UIGradient` inside [`OnChatWindowAdded`](https://create.roblox.com/docs/reference/engine/classes/TextChatService/OnChatWindowAdded) is officially supported (omitting `<font color>` when `gradHex2 ~= ""` avoids tint override). Overhead `BillboardGui`: `MaxDistance = 140`, `AlwaysOnTop = false`. **Memory fix (`L20,152,248-258`):** Cap `shimmerGradients` with a **`40`-entry ring buffer** and skip `BillboardGui` gradients `> 140` st.

### 6.3 Combat VFX Budgets, 6-Archetype Skill Recipes & Zero-Voice Spatial Audio

- **Budgets & Pooling (`src/client/VfxController.luau`):** `<= 400` particles/s desktop · `<= 100` particles/s mobile (`fastMode = true`: `<= 30`/s, disables `TarosImpactCC`, secondary rings, lightning jitter). Migrate from `Instance.new` + `Debris:AddItem` to **`PartCache` pools** (`Rings: 40`, `Orbs: 30`, `LightningSegs: 40`, `Rocks: 24`, `SlashArcs: 20`, `DamageBillboards: 16`). Enforce **`<= 24` global `Highlight` cap** (`<= 8` `FakeWall`, `<= 12` Buso/Zoan, `<= 4` transient hit flashes). Send VFX via **`UnreliableRemoteEvent`** (`< 1,000 B`/packet).

| Key | Archetype | Layers & Budget (Desktop / Mobile) | Timing & Feel |
|---|---|---|---|
| **Z** | Projectile | Tapered `Trail` + flipbook `ParticleEmitter` + muzzle ring (`18 / 6` p/s) | `0.16s` flight → `0.3s` burst, `0.25` trauma |
| **X** | Dash + Afterimages | Ribbon `Beam` + `3` (`1` mobile) ghost meshes + dust wake (`25 / 8` p/s) | `0.28–0.43s` fade, arrival ring |
| **C** | Dual Beam + Lightning | Dual `Beam` + [`Lightning-Beams`](https://github.com/SamyBlue/Lightning-Beams) Perlin bolts (`35 / 10` p/s) | `0.34s` sustain, `0.38` trauma, `BeamCrack` Foley |
| **V** | Grab / Slam + Cracks | Vertical shock-cone + wedge decals + `6` (`2` mobile) `Slate` chunks (`40 / 12` p/s) | `0.42s` ring, `0.48` trauma, `50ms` hitstop |
| **F** | AoE Burst Dome | Double expanding ring (desktop) + dome sphere + edge sparks (`50 / 14` p/s) | `0.06s` stagger, `0.38s` fade |
| **G** | Giant Heavy Finisher | Dual pillar + tilted ring + [`Shatterbox`](https://github.com/azavier-a/Shatterbox) voxel crater (`fastMode` → `4` pooled `Slate` chunks) (`80 / 20` p/s) | `65ms` hitstop + `TarosImpactCC` (`0.045s` B&W → `0.03s` `#CDE2FF`) + `0.85` trauma |

- **Zoan Power Bomb Cadence:** Hits `1..N-1` (`0.25s`): slash arc + micro-spark (`0.18` trauma, no hitstop/impact frame). Final `1.0s` finisher: full screen-edge claw/paw `ImageLabel` swipe vignette (`0.14s`, additive alpha) + `65ms` hitstop + `TarosImpactCC` + `0.85` trauma.
- **Zero-Voice Modern [Roblox Audio API](https://create.roblox.com/docs/audio) Graph** (replaces single `rbxassetid://9114222045` asset at `VfxController.luau:25`):
  ```text
  AudioPlayer (Sub / Transient / Tail) -> Wire -> AudioPitchShifter/AudioEqualizer
    -> Wire -> [Zone AudioReverb via ZonePlus] -> Wire -> AudioEmitter (pooled Attachment)
    -> World AudioListener (Camera) -> Wire -> AudioDeviceOutput
  ```
  - *SlashWhoosh:* High-pass air whip (`900 Hz`) + band-pass blade scrape + cloth snap.
  - *ParryClang:* Forged bell transient + harmonic shimmer (`1.65–1.88×`) + sub thud (`90 Hz`).
  - *PowerBombBoom:* Sub drop (`55 Hz`) + stone crackle + pressure-wave tail.
  - *Reverb Presets:* `hasCaves` islands → `Cave (2.2s)`; `#12 Cathedral` → `Cathedral (3.1s)`; Open Sea → `Bypass`.

### 6.4 Economy Faucet vs. Sink Math (`Lv 1 -> Lv 1,850`)

**Quest Faucets (`src/shared/MobScalingFormula.luau:62-67`):**

| Island `#` | Mob Q `V\|` | Boss Q `V\|` | Boss `Tarots` | Mob XP | Boss XP | Boss HP | Boss Atk |
|---:|---:|---:|---:|---:|---:|---:|---:|
| `#1` | `450` | `1,440` | `25` | `140` | `490` | `1,800` | `24` |
| `#5` | `1,171` | `3,747` | `58` | `400` | `1,400` | `4,832` | `57` |
| `#6` | `1,487` | `4,758` | `66` | `520` | `1,820` | `6,185` | `70` |
| `#10` | `3,868` | `12,378` | `98` | `1,485` | `5,198` | `16,602` | `166` |
| `#15` | `12,778` | `40,890` | `139` | `5,512` | `19,292` | `57,044` | `488` |
| `#20` | `42,217` | `135,094` | `180` | `20,467` | `71,635` | `196,003` | `1,430` |

**Major Sinks (`586ea56`):**
- **Boats (`Islands.luau`):** `Dinghy 0` · `Sloop 300` · `Brigantine 1,500` · `Grand Brigade 4,000` · `Cannon Galleon 5,000` · `Sentinel Speedboat 1,000,000 V|`.
- **Weapons (`WeaponsCatalog.luau`):** `24` weapons (`0`–`2,500,000 V|`, cumulative **`12,903,000 V|`**) + `100 V|` Grapple.
- **Gachas:** Fruit `25,000 + level * 150 V|` (`25,150` → `302,500 V|`) · Pathway `50,000 + level * 200 V|` (`50,200` → `420,000 V|`) OR `150 Tarots` · `2×` Mythical Shop (`5.0M–10.0M V|` | `2,500–5,000 R$`).
- **`Tarots` Sinks (Raid-free):** Stat Refund `2,500` · Pathway Reroll `150` · Passive/Lineage Reroll `100` · Tier-2 Hidden Styles `2,500–5,000` · `Seq 4` Ritual.

**Two Critical Economy Fixes:**
1. **XP Wall & `V|` Hyperinflation:** `getXpForNextLevel(lv) = floor(75 + lv^1.72 * 28)` totals **`7,924,729,447` XP**. At `Lv 1,849 -> 1,850`, one single level requires **`11,649,098` XP** = **`569.2` Island `#20` Mob Quests** (`2,846` kills) or **`162.6` Boss Quests**, emitting **`24.0M V|`** in a single level (`~770×` slower than `Lv 1->2`'s `0.74` quests). **Fix:** Lower XP exponent `1.72 -> 1.42` (or align `questXpMob` near `lv^1.55`) targeting `~12–25` quests/level at endgame and `~3–6M V|` earned across `#15–#20`.
2. **Tarots Drought:** One kill of every Boss `#1..#20` totals only **`2,050 Tarots`** (less than one `2,500` Stat Refund!). **Fix:** Raise Boss Bounty Tarots curve to **`40..320` (`#1..#20`)** and grant **`150–450 Tarots`** per Timed Phenomenon boss/chest clear.

### 6.5 Persistence, Trading Anti-Dupe, `ProcessReceipt` & 27-Remote Security Checklist

- **`PlayerDataService.luau` → [`ProfileStore`](https://madstudioroblox.github.io/ProfileStore/):** Clean legacy `carrots -> tarots` migration (`L183`) and `loadFailed` write-guard (`L784-787`) exist, but raw `UpdateAsync` uses a `600s` stale-lock timeout (`L115`) without retry/backoff or heartbeat renewal. Migrate to `lm-loleris/ProfileStore` for battle-tested session locking, auto-save, `MetaTags`, and mock-store tests.
- **`TradingService.luau` Anti-Dupe & Consent Fixes:**
  - **[P0]** Check `if sesA.loadFailed or sesB.loadFailed then return end` in `executeAtomicSwap` (`L219-253`), write shared `tradeId` write-ahead log (WAL), call immediate `savePlayer`, and flush dirty profiles in `BindToClose`.
  - Implement explicit `Invite -> AcceptInvite` (`Remotes.luau:31`) with `15s` expiry instead of auto-opening nearest player's modal within `25` st (`L292-348`).
  - Fix `40%` parity check (`L60-65`): reject empty `(0, 0)` trades and guard against `veritPrice == 0`.
- **[`MarketplaceService.ProcessReceipt`](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService/ProcessReceipt) (Missing — P0):** Add single server callback tracking `processedReceipts[receiptId]` inside `ProfileStore`/`UpdateAsync`; return `PurchaseGranted` **strictly after** save succeeds (`NotProcessedYet` on failure).
- **All 27 Remotes (`Remotes.luau:10-36`):** Add [`osyrisrblx/t`](https://github.com/osyrisrblx/t) `t.strictInterface(...)` schemas + per-player token-bucket rate limiters. Patch:
  - `HarborAction:WarpIsland` (`Main.server.luau:778-783`): add combat-tag, cooldown, cost, and unlocked-island/level gates.
  - `QuestAction:Accept` (`L730`) & `HarborAction:SetHomePoint` (`L752`): add NPC proximity & level gates.
  - `PathwayAction:RollGacha` (`L587-613`): deduct currency **only after** `setActivePathway` succeeds (or refund atomically) + NPC proximity check.
  - `FruitAction:RollGacha` (`L633-646`): add NPC proximity + debounce; implement `BuyStock`, `BuyPerm`, `EquipPerm`.

---

## 7. Consolidated Verified Sources & Reference Index

### Roblox Official Creator Hub & Engine Announcements
- Performance Optimization (`StreamingEnabled`, `CastShadow`, `PointLight`): https://create.roblox.com/docs/performance-optimization/improve
- `EditableMesh` Limits & `CreateDataModelContentAsync`: https://create.roblox.com/docs/reference/engine/classes/EditableMesh
- `AssetService:CreateEditableMesh`: https://create.roblox.com/docs/reference/engine/classes/AssetService/CreateEditableMesh
- `WorldRoot:Spherecast`: https://create.roblox.com/docs/reference/engine/classes/WorldRoot/Spherecast
- `WorldRoot:BulkMoveTo`: https://create.roblox.com/docs/reference/engine/classes/WorldRoot/BulkMoveTo
- Pathfinding Guides & `PathfindingModifier`: https://create.roblox.com/docs/characters/pathfinding · https://create.roblox.com/docs/reference/engine/classes/PathfindingModifier
- `TextChatService.OnChatWindowAdded` & Chat Window Customization: https://create.roblox.com/docs/reference/engine/classes/TextChatService/OnChatWindowAdded · https://create.roblox.com/docs/chat/chat-window
- Modern Spatial Audio API (`AudioPlayer`, `AudioEmitter`, `AudioListener`, `AudioReverb`): https://create.roblox.com/docs/audio
- `MarketplaceService.ProcessReceipt`: https://create.roblox.com/docs/reference/engine/classes/MarketplaceService/ProcessReceipt
- Highlight Limit Announcement (Nov 2025, 255 DataModel cap): https://devforum.roblox.com/t/lights-camera-more-highlights/4061534

### Open-Source Luau / Wally Libraries
- `TeamSwordphin/ShapecastHitbox` — https://github.com/TeamSwordphin/ShapecastHitbox
- `weenachuangkud/fastcast2` — https://github.com/weenachuangkud/fastcast2
- `1Axen/blink` — https://github.com/1Axen/blink
- `ffrostfall/ByteNet` — https://github.com/ffrostfall/ByteNet
- `Ukendio/jecs` — https://github.com/Ukendio/jecs
- `grayzcale/simplepath` — https://github.com/grayzcale/simplepath
- `elcapykkzxd/NavPathX` — https://github.com/elcapykkzxd/NavPathX
- `smartbone-org/SmartBone-2` — https://github.com/smartbone-org/SmartBone-2
- `cyanidesayonara/polr-roblox` — https://github.com/cyanidesayonara/polr-roblox
- `datlass/Rbx-CCDIK` — https://github.com/datlass
- `MrChickenRocket/sdf-procedural-toolkit` — https://github.com/MrChickenRocket/sdf-procedural-toolkit
- `gradientspace/geometry3luau` — https://github.com/gradientspace/geometry3luau/blob/main/CLAUDE.md
- `RAMPAGELLC/ProceduralAnimator` — https://github.com/RAMPAGELLC/ProceduralAnimator
- `lm-loleris/ProfileStore` — https://madstudioroblox.github.io/ProfileStore/
- `osyrisrblx/t` — https://github.com/osyrisrblx/t
- `1ForeverHD/TopbarPlus` — https://github.com/1ForeverHD/TopbarPlus
- `azavier-a/Shatterbox` — https://github.com/azavier-a/Shatterbox
- `SamyBlue/Lightning-Beams` — https://github.com/SamyBlue/Lightning-Beams
- `Sleitnick/RbxCameraShaker` — https://github.com/Sleitnick/RbxCameraShaker
- `zriptic/roclicks-skills` — https://github.com/zriptic/roclicks-skills

### Genre Reference Wikis & Teardown Sources
- Deepwoken — [Combat Mechanics](https://deepwoken.fandom.com/wiki/Combat_Mechanics) · [Talents / Modifier Cap](https://deepwoken.fandom.com/wiki/Talents)
- Grand Piece Online — [Logia Type](https://grand-piece-online.fandom.com/wiki/Category:Logia_Type) · [Kenbunshoku](https://grand-piece-online.fandom.com/wiki/Kenbunshoku) · [NPC Ships](https://grand-piece-online.fandom.com/wiki/NPC_Ships)
- Blox Fruits — [Instinct](https://blox-fruits.fandom.com/wiki/Instinct) · [Instinct/Break](https://blox-fruits.fandom.com/wiki/Instinct/Break) · [Sea Danger Levels](https://blox-fruits.fandom.com/wiki/Sea_Danger_Levels) · [Mirage Island](https://blox-fruits.fandom.com/wiki/Mirage_Island) · [Stats](https://blox-fruits.fandom.com/wiki/Stats) · [Tier List](https://beebom.com/roblox-blox-fruits-tier-list/) · [Builds & Accessories](https://games.gg/blox-fruits/guides/blox-fruits-stat-builds-accessories-god-human/)
- King Legacy — [Conqueror's Haki](https://king-legacy.fandom.com/wiki/Conqueror%E2%80%99s_Haki) · [Armament Haki](https://king-legacy.fandom.com/wiki/Armament_Haki)
- Arcane Odyssey — [Dark Sea](https://arcaneodyssey.miraheze.org/wiki/Dark_Sea)
- Fruit Battlegrounds — [Fruits Wiki](https://official-fruit-battlegrounds.fandom.com/wiki/Fruits) · [Tier List](https://www.pocketgamer.com/roblox/fruit-battlegrounds-tier-list/)
- Lord of the Mysteries — [Acting Method / Seer Sequence 9](https://rpg-game.blog/sequence-9-seer-powers-in-lord-of-mysteries/)
